import SwiftData
import SwiftUI

struct TodayView: View {
    /// Set to open the weigh-in for today.
    @Binding var weighIn: Bool
    let openWalk: () -> Void
    @Environment(HealthStore.self) private var health
    @Environment(ProfileStore.self) private var profile
    @Environment(\.scenePhase) private var phase
    @Environment(\.modelContext) private var context
    @State private var day = Calendar.current.startOfDay(for: .now)
    @State private var followsToday = true
    @State private var adding = false
    @State private var weighing = false

    private var isToday: Bool { Calendar.current.isDateInToday(day) }

    var body: some View {
        NavigationStack {
            DayList(day: day, adding: $adding, weighing: $weighing, openWalk: openWalk)
                .navigationTitle(title)
                .toolbar {
                    ToolbarItemGroup(placement: .topBarLeading) {
                        Button("Previous day", systemImage: "chevron.left") { move(-1) }
                        Button("Next day", systemImage: "chevron.right") { move(1) }.disabled(isToday)
                    }
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("Add food", systemImage: "plus") { adding = true }
                    }
                }
                .refreshable {
                    await ClaudeInbox.shared.check(context: context)
                    await health.load(last: day)
                }
        }
        .sheet(isPresented: $adding, onDismiss: openWeighIn) {
            AddFoodView(day: day)
            #if DEBUG
                .reportsDrawn()
            #endif
        }
        .task {
            #if DEBUG
            // Checks/screens.sh starts the app this way to see that Add food opens.
            if UserDefaults.standard.bool(forKey: "checkAddFood") {
                for n in 0..<30 {
                    context.insert(FoodEntry(name: "Food \(n % 12)", kcal: 100, eatenAt: .now, estimated: false, macros: Macros(10, 10, 5, 2)))
                }
                adding = true
                return
            }
            // The same as tapping the reminder.
            if UserDefaults.standard.bool(forKey: "checkWeighIn") {
                MorningReminder.shared.tapped = true
                return
            }
            #endif
            // Asked any earlier, iPhone may not show the permission sheet.
            while UIApplication.shared.applicationState != .active {
                do { try await Task.sleep(for: .milliseconds(200)) } catch { return }
            }
            await health.connect()
            profile.fillBlanks(from: await health.bodyDetails())
            await health.load(last: day)
            await health.loadWeights()
            await health.loadUsualActive()
            // After the Health question, so iPhone asks one thing at a time.
            await MorningReminder.shared.update(ask: true)
        }
        .onChange(of: weighIn, initial: true) { openWeighIn() }
        .onOpenURL { url in
            guard url.host() == "add" else { return }
            day = Calendar.current.startOfDay(for: .now)
            followsToday = true
            adding = true
        }
        .onChange(of: phase) { old, new in
            guard new == .active, old != .active else { return }
            // Left open overnight: move on to the new day.
            if followsToday { day = Calendar.current.startOfDay(for: .now) }
            Task {
                await health.load(last: day)
                await health.loadWeights()
                await health.loadUsualActive()
            }
            // Notices if notifications were allowed in iPhone's Settings meanwhile.
            Task { await MorningReminder.shared.update(ask: false) }
        }
    }

    /// Waits for Add food to close first, so nothing typed there is lost.
    private func openWeighIn() {
        guard weighIn, !adding else { return }
        weighIn = false
        day = Calendar.current.startOfDay(for: .now)
        followsToday = true
        weighing = true
    }

    private var title: String {
        if isToday { return "Today" }
        if Calendar.current.isDateInYesterday(day) { return "Yesterday" }
        return day.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated))
    }

    private func move(_ days: Int) {
        guard let next = Calendar.current.date(byAdding: .day, value: days, to: day) else { return }
        day = Calendar.current.startOfDay(for: next)
        followsToday = isToday
        Task { await health.load(last: day) }
    }
}

private struct DayList: View {
    let day: Date
    @Binding var adding: Bool
    @Binding var weighing: Bool
    let openWalk: () -> Void
    @Environment(HealthStore.self) private var health
    @Environment(ProfileStore.self) private var profile
    @Environment(AutoBackup.self) private var backups
    @Environment(\.modelContext) private var context
    @Query private var foods: [FoodEntry]
    @Query private var weighIns: [WeighIn]
    @AppStorage(Prefs.stepGoal) private var stepGoal = Prefs.defaultStepGoal
    @AppStorage(Prefs.companionName) private var companionName = Prefs.defaultCompanionName

    init(day: Date, adding: Binding<Bool>, weighing: Binding<Bool>, openWalk: @escaping () -> Void) {
        self.day = day
        self.openWalk = openWalk
        _adding = adding
        _weighing = weighing
        let end = Calendar.current.date(byAdding: .day, value: 1, to: day) ?? day
        _foods = Query(filter: #Predicate<FoodEntry> { $0.eatenAt >= day && $0.eatenAt < end },
                       sort: \FoodEntry.eatenAt)
        _weighIns = Query(filter: #Predicate<WeighIn> { $0.day >= day && $0.day < end })
    }

    private var burn: DayBurn { health.days[day] ?? DayBurn() }
    private var eaten: Double { foods.reduce(0) { $0 + $1.kcal } }
    private var resting: Double? {
        Calendar.current.dateInterval(of: .day, for: day)
            .flatMap { profile.value.resting(on: $0, now: .now) }
    }

    var body: some View {
        List {
            Section {
                BalanceView(eaten: eaten, resting: resting, burn: burn,
                            isToday: Calendar.current.isDateInToday(day))
                if let target {
                    LabeledContent {
                        Text(eaten <= target ? "\((target - eaten).kcalText) left" : "\((eaten - target).kcalText) over")
                            .monospacedDigit()
                    } label: {
                        Text("Daily target")
                        Text("\(target.kcalText) kcal")
                    }
                }
            } footer: {
                VStack(alignment: .leading, spacing: 8) {
                    if let message = health.message { Text(message) }
                    if let problem = backups.problem { Text(problem) }
                    if let claude = ClaudeInbox.shared.problem ?? ClaudeInbox.shared.news { Text(claude) }
                }
            }

            if health.needsAccess {
                Section {
                    Button("Allow Apple Health", systemImage: "heart.fill") { Task { await health.runCheck() } }
                } footer: {
                    Text("Needed for your steps, workouts and burned calories. Choose Turn On All, then Allow.")
                }
            }

            Section {
                let total = Macros.total(foods.map(\.macros))
                if let goal = profile.value.nutritionGoal {
                    let bars = NutritionBar.all(kcal: 0, target: nil, eaten: total, goal: goal)
                    ForEach(Macros.fields, id: \.label) { field in
                        if let bar = bars.first(where: { $0.label == field.label }) {
                            NutrientRow(bar: bar)
                        } else {
                            LabeledContent(field.label) { Text(total[keyPath: field.path].map { "\($0.kcalText) g" } ?? "–").monospacedDigit() }
                        }
                    }
                } else if !foods.isEmpty {
                    MacroTotals(macros: total)
                }
                NavigationLink(hasGoals ? "Change nutrition goals" : "Set nutrition goals") { NutritionGoalView() }
            } header: {
                Text("Nutrition")
            } footer: {
                let missing = foods.filter { !$0.macros.isComplete }.count
                if missing > 0 {
                    Text("\(missing) of \(foods.count) foods \(missing == 1 ? "has" : "have") nutrients missing, so the real totals are higher. Tap a food to fill them in.")
                }
            }

            Section {
                Button(action: openWalk) { StepsRow(steps: steps, goal: stepGoal, home: Home.reached(with: steps, goal: stepGoal), name: companionName) }
                Button { weighing = true } label: {
                    LabeledContent {
                        Text(weight.map { "\($0.kg.kgText) kg" } ?? "Add")
                            .monospacedDigit()
                            .foregroundStyle(weight == nil ? AnyShapeStyle(.tint) : AnyShapeStyle(.primary))
                    } label: {
                        Text("Morning weight")
                        if weight?.typed == false { Text("From Apple Health") }
                    }
                }
            }
            .foregroundStyle(.primary)

            if let project = ClaudeInbox.shared.project {
                Section { Link(destination: project) { Label("Open nutrition project", systemImage: "bubble.left.and.text.bubble.right") } }
            }

            Section("Eaten") {
                let photos = firstPhotos
                ForEach(foods) { food in
                    NavigationLink { FoodDetailView(food: food) } label: {
                        FoodRow(food: food, photos: photos[food.persistentModelID] ?? [])
                    }
                }
                .onDelete { rows in for food in rows.map({ foods[$0] }) { food.delete(in: context) } }
                Button("Add food", systemImage: "plus") { adding = true }
            }

            Section("Burned") {
                BurnRow(title: "Resting", note: resting == nil ? "Add your body details in Settings" : "Estimated from your body details",
                        kcal: resting, color: Theme.resting)
                ForEach(ActivityKind.allCases) { kind in
                    BurnRow(title: kind.label, note: note(kind), kcal: burn.kcal(kind), color: Theme.color(kind))
                }
            }

            if !burn.workouts.isEmpty {
                Section("Sessions") {
                    ForEach(burn.workouts) { w in
                        BurnRow(title: w.name,
                                note: "\(w.origin.label), \(Int(w.duration / 60)) min"
                                    + (w.kcal == nil ? ", no calories sent" : ""),
                                kcal: w.kcal, color: Theme.color(w.kind))
                    }
                }
            }
        }
        .sheet(isPresented: $weighing) {
            WeighInSheet(day: day, start: weight?.kg ?? profile.value.weightKg)
            #if DEBUG
                .reportsDrawn()
            #endif
        }
    }

    private func note(_ kind: ActivityKind) -> String {
        let count = burn.workouts.filter { $0.kind == kind }.count
        switch kind {
        case .workouts: return count == 0 ? "None recorded" : count == 1 ? "1 session" : "\(count) sessions"
        case .running: return count == 0 ? "None recorded" : count == 1 ? "1 run" : "\(count) runs"
        case .walking: return "Walks and everyday movement"
        }
    }

    private var hasGoals: Bool { profile.value.nutritionGoal != nil || profile.value.kcalGoal != nil }

    /// Your own number, or today only the weight goal's: that one follows your current weight, so it doesn't apply to past days.
    private var target: Double? {
        if let own = profile.value.kcalGoal, own > 0 { return own }
        guard Calendar.current.isDateInToday(day), health.usualActiveLoaded else { return nil }
        return WeightPlan.make(for: profile.value, active: health.usualActive, now: .now).target
    }
    private var steps: Int { health.steps[day] ?? 0 }
    private var weight: WeightPoint? {
        WeightMath.daily(typed: weighIns.map { ($0.day, $0.kg) }, health: health.weights).first { $0.day == day }
    }

    /// Foods saved together share photos, so each photo shows on the first of them only.
    private var firstPhotos: [PersistentIdentifier: [MealPhoto]] {
        var seen = Set<PersistentIdentifier>()
        var out: [PersistentIdentifier: [MealPhoto]] = [:]
        for food in foods {
            out[food.persistentModelID] = food.sortedPhotos.filter { seen.insert($0.persistentModelID).inserted }
        }
        return out
    }
}

private struct FoodRow: View {
    let food: FoodEntry
    let photos: [MealPhoto]

    var body: some View {
        HStack(spacing: 12) {
            if let first = photos.first {
                PhotoThumb(data: first.thumbnail, size: 48)
                    .overlay(alignment: .bottomTrailing) {
                        if photos.count > 1 {
                            Text("+\(photos.count - 1)")
                                .font(.caption2.bold())
                                .padding(.horizontal, 4)
                                .foregroundStyle(.white)
                                .background(.black.opacity(0.6), in: Capsule())
                                .padding(3)
                        }
                    }
            }
            LabeledContent {
                Text(food.kcal.kcalText).monospacedDigit()
            } label: {
                Text(food.name)
                Text(food.eatenAt.formatted(date: .omitted, time: .shortened)
                     + (food.estimated ? ", estimate" : ""))
                if !food.macros.isEmpty { Text(food.macros.text).font(.caption).foregroundStyle(.secondary) }
            }
        }
    }
}

private struct MacroTotals: View {
    let macros: Macros

    var body: some View {
        // Side by side, or stacked when the text is large.
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .firstTextBaseline) {
                ForEach(Macros.fields, id: \.label) { field in
                    VStack(spacing: 2) {
                        amount(field.path).font(.title3.weight(.semibold))
                        Text(field.label).font(.subheadline).foregroundStyle(.secondary)
                    }
                    .fixedSize()
                    .frame(maxWidth: .infinity)
                    .accessibilityElement(children: .combine)
                }
            }
            VStack {
                ForEach(Macros.fields, id: \.label) { field in
                    LabeledContent(field.label) { amount(field.path) }
                }
            }
        }
    }

    private func amount(_ path: WritableKeyPath<Macros, Double?>) -> some View {
        Text(macros[keyPath: path].map { "\($0.kcalText) g" } ?? "–").monospacedDigit()
    }
}

private struct StepsRow: View {
    let steps: Int
    let goal: Int
    let home: Home
    let name: String

    var body: some View {
        HStack(spacing: 12) {
            CompanionView(home: home, mood: Mood(steps: steps, goal: goal)).frame(width: 56, height: 56)
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("Steps")
                    Spacer()
                    Text("\(steps.formatted()) of \(goal.formatted())").monospacedDigit().foregroundStyle(.secondary)
                }
                ProgressView(value: min(1, Double(steps) / Double(max(goal, 1)))).tint(Theme.steps)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Steps: \(steps.formatted()) of \(goal.formatted())")
        .accessibilityHint("Opens \(name)'s page")
    }
}

private struct BurnRow: View {
    let title: String
    let note: String
    let kcal: Double?
    let color: Color

    var body: some View {
        LabeledContent {
            Text(kcal?.kcalText ?? "–").monospacedDigit()
        } label: {
            HStack(spacing: 10) {
                RoundedRectangle(cornerRadius: 2).fill(color).frame(width: 4, height: 32)
                VStack(alignment: .leading) {
                    Text(title)
                    Text(note).font(.subheadline).foregroundStyle(.secondary)
                }
            }
        }
    }
}

/// Eaten and burned on one shared scale, so the gap between the bars is the balance.
private struct BalanceView: View {
    let eaten: Double
    let resting: Double?
    let burn: DayBurn
    let isToday: Bool

    private var burned: Double { (resting ?? 0) + burn.active }
    private var scale: Double { max(eaten, burned, 1) }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            bar("Eaten", eaten, Theme.eaten, parts: [(eaten, Theme.eaten)])
            bar(isToday ? "Burned so far" : "Burned", burned, .primary, parts: [
                (resting ?? 0, Theme.resting),
            ] + ActivityKind.allCases.map { (burn.kcal($0), Theme.color($0)) })
            Text(summary).font(.callout).foregroundStyle(.secondary)
        }
        .padding(.vertical, 8)
        .accessibilityElement(children: .combine)
    }

    private var summary: String {
        guard resting != nil else { return "Add your body details in Settings to include resting calories." }
        let gap = eaten - burned
        if abs(gap) < 50 { return "Eaten and burned are about even." }
        return "Eaten is \(abs(gap).kcalText) kcal \(gap > 0 ? "above" : "below") burned."
    }

    private func bar(_ title: String, _ total: Double, _ color: Color, parts: [(Double, Color)]) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline) {
                Text(title).font(.headline)
                Spacer()
                Text(total.kcalText)
                    .font(.largeTitle.weight(.semibold)).fontWidth(.condensed).monospacedDigit()
                    .foregroundStyle(color)
                    .contentTransition(.numericText())
                Text("kcal").foregroundStyle(.secondary)
            }
            GeometryReader { geo in
                HStack(spacing: 0) {
                    ForEach(parts.indices, id: \.self) { i in
                        Rectangle().fill(parts[i].1).frame(width: geo.size.width * parts[i].0 / scale)
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: 4))
            }
            .frame(height: 18)
            .background(Color(.tertiarySystemFill), in: RoundedRectangle(cornerRadius: 4))
        }
        .animation(.snappy, value: total)
    }
}

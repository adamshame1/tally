import Charts
import SwiftUI

/// Weight training with the sets imported from Hevy, a summary of it, and a review.
struct TrainingView: View {
    enum Part: String, CaseIterable, Identifiable {
        case weights = "Weights", summary = "Summary", coach = "Coach"
        var id: String { rawValue }
    }

    @Environment(HealthStore.self) private var health
    @Environment(\.scenePhase) private var phase
    @AppStorage("trainingPart") private var part = Part.weights
    @State private var store = LiftStore.shared

    var body: some View {
        NavigationStack {
            List {
                Picker("Show", selection: $part) {
                    ForEach(Part.allCases) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets())

                switch part {
                case .weights: LiftSections(lifts: store.lifts, missing: LiftMath.missing(health.sessions, from: store.lifts))
                case .summary: SummarySections(lifts: store.lifts)
                case .coach: CoachSections(lifts: store.lifts, missing: LiftMath.missing(health.sessions, from: store.lifts))
                }
            }
            .navigationTitle("Training")
            .alert("Hevy import", isPresented: Binding(get: { store.result != nil }, set: { if !$0 { store.result = nil } })) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(store.result ?? "")
            }
            .task { await health.loadSessions() }
            .onChange(of: phase) { _, new in if new == .active { Task { await health.loadSessions() } } }
            .refreshable { await health.loadSessions() }
        }
    }
}

private struct LiftSections: View {
    let lifts: [Lift]
    let missing: [TrainingSession]

    var body: some View {
        if lifts.isEmpty || !missing.isEmpty { importer }

        if !lifts.isEmpty {
            WorkoutDays(lifts: lifts, limit: 3)
            if lifts.count > 3 {
                Section {
                    NavigationLink("All \(lifts.count) workouts") {
                        List { WorkoutDays(lifts: lifts, limit: nil) }
                            .navigationTitle("Workouts")
                            .navigationBarTitleDisplayMode(.inline)
                    }
                }
            }

            let weeks = TrainingMath.weeks(lifts, count: 8, now: .now) { $0.start }
            Section("Volume each week") {
                Chart(weeks) { week in
                    BarMark(x: .value("Week", week.start, unit: .weekOfYear), y: .value("kg", volume(week.value)))
                        .foregroundStyle(Theme.workout)
                }
                .chartYAxisLabel("kg")
                .frame(height: 190)
                .padding(.vertical, 8)
                LabeledContent("This week") {
                    let now = weeks.last?.value ?? []
                    Text("\(volume(now).kcalText) kg in \(now.count) \(now.count == 1 ? "workout" : "workouts")").monospacedDigit()
                }
            }

            Section("Progress by exercise") {
                let names = LiftMath.names(in: lifts)
                ForEach(names.prefix(5), id: \.self) { ExerciseRow(name: $0, lifts: lifts) }
                if names.count > 5 {
                    NavigationLink("All \(names.count) exercises") {
                        List(names, id: \.self) { ExerciseRow(name: $0, lifts: lifts) }
                            .navigationTitle("Exercises")
                            .navigationBarTitleDisplayMode(.inline)
                    }
                }
            }

            if missing.isEmpty { importer }
        }
    }

    private var importer: some View {
        HevyImport(note: missing.isEmpty ? nil : "\(missing.count) \(missing.count == 1 ? "workout" : "workouts") in Apple Health \(missing.count == 1 ? "has" : "have") no exercises here yet.")
    }

    private func volume(_ all: [Lift]) -> Double { all.reduce(0) { $0 + $1.volume } }
}

/// Workouts under the day they were done, newest first.
private struct WorkoutDays: View {
    let lifts: [Lift]
    /// How many workouts to show. nil shows them all.
    let limit: Int?

    var body: some View {
        let bests = LiftMath.bests(in: lifts)
        ForEach(LiftMath.days(lifts, limit: limit)) { day in
            Section(title(day.start)) {
                ForEach(day.value) { lift in
                    let best = bests[lift.start] ?? []
                    NavigationLink { LiftView(lift: lift, bests: best) } label: { card(lift, best.count) }
                }
            }
        }
    }

    private func card(_ lift: Lift, _ bests: Int) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(lift.title).font(.headline)
            HStack(alignment: .top, spacing: 24) {
                stat("Time") { Text(TrainingMath.timeText(lift.seconds)) }
                stat("Volume") { Text("\(lift.volume.kcalText) kg") }
                if bests > 0 {
                    stat(bests == 1 ? "New best" : "New bests") {
                        HStack(spacing: 4) { Image(systemName: "trophy.fill").foregroundStyle(Theme.running); Text("\(bests)") }
                    }
                }
            }
            Divider()
            ForEach(lift.exercises.prefix(3).indices, id: \.self) { i in
                let exercise = lift.exercises[i]
                HStack(spacing: 12) {
                    MuscleBadge(exercise: exercise.name)
                    Text("\(exercise.sets.count) \(exercise.sets.count == 1 ? "set" : "sets") \(exercise.name)")
                }
            }
            if lift.exercises.count > 3 {
                let more = lift.exercises.count - 3
                Text("See \(more) more \(more == 1 ? "exercise" : "exercises")").font(.subheadline).foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 6)
    }

    private func stat(_ name: String, @ViewBuilder _ value: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(name).font(.footnote).foregroundStyle(.secondary)
            value().monospacedDigit()
        }
        .accessibilityElement(children: .combine)
    }

    /// "Yesterday", "Fri 25 Dec", or with the year when it isn't this one.
    private func title(_ day: Date) -> String {
        let calendar = Calendar.current
        if calendar.isDateInToday(day) { return "Today" }
        if calendar.isDateInYesterday(day) { return "Yesterday" }
        let style = Date.FormatStyle.dateTime.weekday(.abbreviated).day().month(.abbreviated)
        return day.formatted(calendar.isDate(day, equalTo: .now, toGranularity: .year) ? style : style.year())
    }
}

private struct ExerciseRow: View {
    let name: String
    let lifts: [Lift]

    var body: some View {
        let points = LiftMath.history(of: name, in: lifts)
        NavigationLink { ExerciseView(name: name, points: points) } label: {
            LabeledContent {
                if let last = points.last { Text(last.text).monospacedDigit() }
            } label: {
                Text(name)
                if let change = change(points) { Text(change) }
            }
        }
    }

    private func change(_ points: [ExercisePoint]) -> String? {
        guard points.count > 1, let a = points.first?.kg, let b = points.last?.kg else { return nil }
        return abs(b - a) < 0.05 ? "Same as your first time" : "\(b > a ? "Up" : "Down") \(abs(b - a).kgText) kg since your first time"
    }
}

extension ExercisePoint {
    var text: String { kg.map { "\($0.kgText) kg × \(reps)" } ?? "\(reps) reps" }
}

extension Double {
    /// "1.41"
    var kmText: String { formatted(.number.precision(.fractionLength(0...2))) }
}

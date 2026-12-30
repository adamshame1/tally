import SwiftData
import SwiftUI

/// A food waiting to be checked before it's saved.
struct Draft: Identifiable {
    let id = UUID()
    var name: String
    /// Calories for one of whatever `quantity` counts.
    var kcalEach: Double?
    var macrosEach = Macros()
    var quantity: Double? = 1
    var note = ""
    var estimated = false

    var total: Double? {
        guard let kcalEach, let quantity, quantity > 0 else { return nil }
        return kcalEach * quantity
    }

    var isReady: Bool { total != nil && !name.trimmingCharacters(in: .whitespaces).isEmpty }
    var isBlank: Bool { name.isEmpty && kcalEach == nil && macrosEach.isEmpty }
}

struct AddFoodView: View {
    private enum Mode: String, CaseIterable, Identifiable {
        case manual = "Manual", describe = "Describe", search = "Search", scan = "Scan"
        var id: String { rawValue }
    }

    let day: Date
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    /// Opens on the way of adding used last time.
    @AppStorage("addFoodMode") private var mode = Mode.manual
    @State private var drafts: [Draft] = []
    @State private var typed = Draft(name: "")
    @State private var eatenAt: Date
    @State private var photos: [PreparedPhoto] = []
    @State private var loadingPhotos = false

    init(day: Date) {
        self.day = day
        let calendar = Calendar.current
        _eatenAt = State(initialValue: calendar.isDateInToday(day)
            ? .now : calendar.date(bySettingHour: 12, minute: 0, second: 0, of: day) ?? day)
    }

    /// Everything Save will log.
    private var pending: [Draft] { typed.isBlank ? drafts : drafts + [typed] }

    private var ready: Bool {
        !loadingPhotos && !pending.isEmpty && pending.allSatisfy(\.isReady)
    }

    var body: some View {
        NavigationStack {
            Form {
                Picker("How to add", selection: $mode) {
                    ForEach(Mode.allCases) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets())

                if !drafts.isEmpty { review }

                switch mode {
                case .describe: DescribeSection { drafts += $0 }
                case .search: SearchSection { drafts.append($0) }
                case .scan: ScanSection { drafts.append($0) }
                case .manual:
                    ManualSection(draft: $typed, addAnother: listTyped)
                    if drafts.isEmpty { Section { timePicker } }
                }

                Section {
                    if !photos.isEmpty { photoStrip }
                    AddPhotoButtons(loading: $loadingPhotos) { photos.append($0) }
                } header: {
                    Text("Photos")
                } footer: {
                    Text(pending.isEmpty && !photos.isEmpty
                         ? "Add at least one food above to save these photos."
                         : "Saved with this meal, on this phone only.")
                }
            }
            .onChange(of: mode) { listTyped() }
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle("Add food")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Save", action: save).disabled(!ready) }
            }
        }
    }

    /// Moves what was typed into the list, so changing tabs doesn't lose it.
    private func listTyped() {
        guard !typed.isBlank else { return }
        drafts.append(typed)
        typed = Draft(name: "")
    }

    private var timePicker: some View {
        DatePicker("Time", selection: $eatenAt, in: ...max(Date.now, eatenAt))
    }

    private var review: some View {
        Section {
            ForEach($drafts) { $draft in DraftRow(draft: $draft) }
                .onDelete { drafts.remove(atOffsets: $0) }
            timePicker
            LabeledContent("Total") {
                Text("\(pending.reduce(0) { $0 + ($1.total ?? 0) }.kcalText) kcal").bold().monospacedDigit()
            }
        } header: {
            Text("Check before saving")
        } footer: {
            if drafts.contains(where: { !$0.isReady }) {
                Text("Fill in the missing name or calories, or swipe left to remove that food.")
            }
        }
    }

    private var photoStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                ForEach(photos) { photo in
                    PhotoThumb(data: photo.thumbnail, size: 88)
                        .overlay(alignment: .topTrailing) {
                            Button { photos.removeAll { $0.id == photo.id } } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .symbolRenderingMode(.palette)
                                    .foregroundStyle(.white, .black.opacity(0.6))
                                    .font(.title3)
                                    .padding(4)
                            }
                            .buttonStyle(.borderless)
                            .accessibilityLabel("Remove photo")
                        }
                }
            }
        }
    }

    private func save() {
        let saved = photos.map { MealPhoto(image: $0.image, thumbnail: $0.thumbnail) }
        for photo in saved { context.insert(photo) }
        for d in pending {
            guard let total = d.total, let quantity = d.quantity else { continue }
            let count = quantity == 1 ? "" : " × \(quantity.formatted(.number.precision(.fractionLength(0...2))))"
            let food = FoodEntry(name: d.name + count, kcal: total, eatenAt: eatenAt, estimated: d.estimated,
                                 macros: d.macrosEach * quantity)
            context.insert(food)
            food.photos = saved
        }
        dismiss()
    }
}

private struct DraftRow: View {
    @Binding var draft: Draft

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            TextField("Food", text: $draft.name)
            if !draft.note.isEmpty { Text(draft.note).font(.subheadline).foregroundStyle(.secondary) }
            HStack {
                NumberField(title: "Amount", value: $draft.quantity)
                    .frame(width: 56)
                    .accessibilityLabel("Amount")
                Text("×").foregroundStyle(.secondary)
                NumberField(title: "kcal", value: $draft.kcalEach)
                    .frame(width: 72)
                    .accessibilityLabel("Calories each")
                Text("kcal").foregroundStyle(.secondary)
                Spacer()
                Text(draft.total?.kcalText ?? "–").monospacedDigit()
            }
            .textFieldStyle(.roundedBorder)
            DisclosureGroup {
                MacroFields(macros: $draft.macrosEach)
            } label: {
                Text(draft.macrosEach.isEmpty ? "Add protein, carbs, fat and sugar" : (draft.macrosEach * (draft.quantity ?? 1)).text)
                    .font(.subheadline).foregroundStyle(.secondary)
            }
        }
    }
}

/// One box per nutrient, in grams.
struct MacroFields: View {
    @Binding var macros: Macros

    var body: some View {
        ForEach(Macros.fields, id: \.label) { field in
            LabeledContent(field.label) {
                HStack {
                    NumberField(title: "–", value: Binding(
                        get: { macros[keyPath: field.path] }, set: { macros[keyPath: field.path] = $0 }))
                        .multilineTextAlignment(.trailing)
                        .accessibilityLabel(field.label)
                    Text("g").foregroundStyle(.secondary)
                }
            }
        }
    }
}

private struct DescribeSection: View {
    let add: ([Draft]) -> Void
    @State private var text = ""
    @State private var working = false
    @State private var pasteFailed = false

    var body: some View {
        Section {
            TextField("Chicken rice, 2 eggs and a kopi", text: $text, axis: .vertical).lineLimit(3...6)
            Button(working ? "Estimating…" : "Estimate calories") { Task { await estimate() } }
                .disabled(working || text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        } footer: {
            Text(OnDeviceEstimator.isAvailable
                 ? "Known foods use the built-in list. Your iPhone estimates the rest."
                 : "Known foods use the built-in list. You fill in the calories for anything else.")
        }

        Section {
            LabeledContent("Claude's answer") {
                PasteButton(payloadType: String.self) { copied in
                    DispatchQueue.main.async { paste(copied.joined(separator: "\n")) }
                }
            }
        } footer: {
            Text(pasteFailed
                 ? "No TALLY line found in what you copied. Give Claude the instructions from Settings > Claude, then copy its whole answer."
                 : "Copy Claude's answer, then paste it here to fill in the calories and nutrients.")
        }
    }

    private func paste(_ answer: String) {
        let foods = ClaudeText.foods(in: answer)
        pasteFailed = foods.isEmpty
        add(foods.map {
            Draft(name: $0.name, kcalEach: $0.kcal, macrosEach: $0.macros, note: "Estimated by Claude", estimated: true)
        })
    }

    private func estimate() async {
        working = true
        defer { working = false }
        var found: [Draft] = []
        for food in MealParser.parse(text, using: FoodTable.all) {
            if let match = food.match {
                found.append(Draft(name: match.name, kcalEach: match.kcal, macrosEach: match.macros, quantity: food.quantity,
                                   note: "Typical, per \(match.portion)", estimated: true))
            } else {
                let guess = await OnDeviceEstimator.estimate(food.name)
                found.append(Draft(name: food.name.capitalized, kcalEach: guess?.kcal, macrosEach: guess?.macros ?? Macros(),
                                   quantity: food.quantity,
                                   note: guess == nil ? "Not in the built-in list" : "Guessed by your iPhone, so check it",
                                   estimated: guess != nil))
            }
        }
        add(found)
        if !found.isEmpty { text = "" }
    }
}

private struct SearchSection: View {
    let add: (Draft) -> Void
    @Query(sort: \FoodEntry.eatenAt, order: .reverse) private var history: [FoodEntry]
    @State private var text = ""
    @State private var packaged: [PackagedFood] = []
    @State private var searching = false
    @State private var message: String?

    private var past: [FoodEntry] {
        // A plain loop: a lazy filter runs its test more than once per food, which breaks `seen` and crashes.
        var seen = Set<String>()
        var found: [FoodEntry] = []
        for food in history where text.isEmpty || food.name.localizedCaseInsensitiveContains(text) {
            if seen.insert(food.name).inserted { found.append(food) }
            if found.count == 5 { break }
        }
        return found
    }

    var body: some View {
        Section {
            TextField("Food or brand", text: $text)
                .submitLabel(.search)
                .onSubmit { Task { await search() } }
            Button(searching ? "Searching…" : "Search more foods online") { Task { await search() } }
                .disabled(searching || text.trimmingCharacters(in: .whitespaces).isEmpty)
        } footer: {
            if let message { Text(message) }
        }

        if !past.isEmpty {
            Section("Logged before") {
                ForEach(past) { e in
                    row(e.name, "", e.kcal) { Draft(name: e.name, kcalEach: e.kcal, macrosEach: macros(for: e), estimated: e.estimated) }
                }
            }
        }

        let known = MealParser.search(text, in: FoodTable.all)
        if !known.isEmpty {
            Section("Built-in list") {
                ForEach(known) { f in
                    row(f.name, f.portion, f.kcal) {
                        Draft(name: f.name, kcalEach: f.kcal, macrosEach: f.macros, note: "Typical, per \(f.portion)", estimated: true)
                    }
                }
            }
        }

        let words = text.lowercased().split(separator: " ")
        let own = words.isEmpty ? [] : OwnFoods.shared.all.filter { f in words.allSatisfy { "\(f.brand) \(f.name)".lowercased().contains($0) } }
        let shops = own + FoodList.search(text).filter { f in !own.contains { $0.id == f.id } }
        if !shops.isEmpty { Section("Sold in Singapore and Malaysia") { ForEach(shops, content: product) } }
        if !packaged.isEmpty { Section("Found online") { ForEach(packaged, content: product) } }
    }

    private func product(_ f: PackagedFood) -> some View {
        let draft = Draft(f)
        return row(f.name, f.brand.isEmpty ? f.portion : "\(f.brand), \(f.portion)", draft.kcalEach ?? 0) { draft }
    }

    /// Foods logged before nutrients existed borrow them from the built-in list.
    private func macros(for food: FoodEntry) -> Macros {
        guard food.macros.isEmpty else { return food.macros }
        return FoodTable.all.first { $0.name == food.name && $0.kcal == food.kcal }?.macros ?? Macros()
    }

    private func row(_ name: String, _ note: String, _ kcal: Double, draft: @escaping () -> Draft) -> some View {
        Button { add(draft()) } label: {
            LabeledContent {
                Text(kcal.kcalText).monospacedDigit()
            } label: {
                Text(name)
                if !note.isEmpty { Text(note) }
            }
        }
        .foregroundStyle(.primary)
    }

    private func search() async {
        let query = text.trimmingCharacters(in: .whitespaces)
        guard !query.isEmpty, !searching else { return }
        searching = true
        defer { searching = false }
        do {
            packaged = try await OpenFoodFacts.search(query)
            message = packaged.isEmpty ? "No packaged foods found with calories listed." : nil
        } catch {
            packaged = []
            message = "Couldn't reach Open Food Facts. Check your connection and try again."
        }
    }
}

/// Type everything yourself. Save in the toolbar includes what's typed here.
private struct ManualSection: View {
    @Binding var draft: Draft
    let addAnother: () -> Void

    var body: some View {
        Section {
            TextField("Food", text: $draft.name)
            LabeledContent("Calories") {
                HStack {
                    NumberField(title: "–", value: $draft.kcalEach)
                        .multilineTextAlignment(.trailing)
                        .accessibilityLabel("Calories")
                    Text("kcal").foregroundStyle(.secondary)
                }
            }
            MacroFields(macros: $draft.macrosEach)
            Button("Add another food", action: addAnother).disabled(!draft.isReady)
        } footer: {
            Text("Enter totals for the amount you ate. Only the name and calories are needed.")
        }
    }
}

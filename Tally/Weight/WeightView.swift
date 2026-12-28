import Charts
import SwiftData
import SwiftUI

struct WeightView: View {
    @Environment(HealthStore.self) private var health
    @Environment(ProfileStore.self) private var profile
    @Environment(\.modelContext) private var context
    @Query(sort: \WeighIn.day) private var weighIns: [WeighIn]
    @State private var span = 30
    @State private var editing: EditDay?

    private struct EditDay: Identifiable {
        let day: Date
        let kg: Double?
        var id: Date { day }
    }

    var body: some View {
        let all = WeightMath.daily(typed: weighIns.map { ($0.day, $0.kg) }, health: health.weights)
        let from = Calendar.current.date(byAdding: .day, value: 1 - span, to: Calendar.current.startOfDay(for: .now)) ?? .distantPast
        let points = all.filter { $0.day >= from }
        // Averaged before cutting to the period, so the first days are smoothed too.
        let trend = WeightMath.trend(all).filter { $0.day >= from }

        NavigationStack {
            List {
                Section {
                    let today = all.last { Calendar.current.isDateInToday($0.day) }
                    Button { edit(.now, today?.kg ?? all.last?.kg) } label: {
                        LabeledContent {
                            Text(today.map { "\($0.kg.kgText) kg" } ?? "Add").font(.title2.weight(.semibold)).monospacedDigit()
                        } label: {
                            Text("This morning").foregroundStyle(Color.primary)
                        }
                    }
                } footer: {
                    Text("Weigh yourself after waking and before eating, so the days compare fairly.")
                }

                Section {
                    NavigationLink { GoalView() } label: {
                        LabeledContent("Weight goal", value: profile.value.goalKg.map { "\($0.kgText) kg" } ?? "Set a goal")
                    }
                }

                Picker("Period", selection: $span) {
                    Text("30 days").tag(30)
                    Text("90 days").tag(90)
                    Text("1 year").tag(365)
                }
                .pickerStyle(.segmented)
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets())

                Section {
                    if points.count < 2 {
                        Text("Your progress appears here after two weigh-ins.").foregroundStyle(.secondary)
                    } else {
                        chart(points, trend)
                    }
                    if let first = trend.first, let last = trend.last, trend.count > 1 {
                        LabeledContent("7-day average", value: "\(last.kg.kgText) kg")
                        LabeledContent("Change in average", value: change(last.kg - first.kg))
                    }
                } footer: {
                    if points.count >= 2 { Text("Dots are single days. The line is the 7-day average, which evens out water and meals.") }
                }

                if !points.isEmpty {
                    Section("Weigh-ins") {
                        ForEach(points.reversed()) { p in
                            Button { edit(p.day, p.kg) } label: {
                                LabeledContent {
                                    Text("\(p.kg.kgText) kg").monospacedDigit()
                                } label: {
                                    Text(p.day.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated)))
                                    if !p.typed { Text("From Apple Health") }
                                }
                            }
                            .foregroundStyle(.primary)
                            .swipeActions {
                                if p.typed {
                                    Button("Delete", role: .destructive) {
                                        WeighIn.set(nil, on: p.day, in: context, health: health, profile: profile)
                                    }
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle("Weight")
            .toolbar {
                Button("Add weight", systemImage: "plus") { edit(.now, all.last?.kg) }
            }
            .sheet(item: $editing) { WeighInSheet(day: $0.day, start: $0.kg) }
            .task { await health.loadWeights() }
            .refreshable { await health.loadWeights() }
        }
    }

    private func edit(_ day: Date, _ kg: Double?) { editing = EditDay(day: day, kg: kg) }

    private func change(_ kg: Double) -> String {
        abs(kg) < 0.05 ? "No change" : "\(kg > 0 ? "Up" : "Down") \(abs(kg).kgText) kg"
    }

    private func chart(_ points: [WeightPoint], _ trend: [WeightPoint]) -> some View {
        let kgs = points.map(\.kg) + trend.map(\.kg)
        let low = (kgs.min() ?? 0) - 0.5, high = (kgs.max() ?? 0) + 0.5
        return Chart {
            ForEach(points) { p in
                PointMark(x: .value("Day", p.day, unit: .day), y: .value("Weight", p.kg))
                    .foregroundStyle(Theme.resting)
                    .symbolSize(24)
            }
            ForEach(trend) { p in
                LineMark(x: .value("Day", p.day, unit: .day), y: .value("Average", p.kg))
                    .foregroundStyle(Theme.eaten)
                    .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round))
            }
        }
        .chartYScale(domain: low...high)
        .frame(height: 220)
        .padding(.vertical, 8)
    }
}

struct WeighInSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Environment(HealthStore.self) private var health
    @Environment(ProfileStore.self) private var profile
    @State private var day: Date
    @State private var kg: Double?
    @FocusState private var focused: Bool

    init(day: Date, start: Double?) {
        _day = State(initialValue: day)
        _kg = State(initialValue: start)
    }

    private var valid: Bool { kg.map { (20...400).contains($0) } ?? false }

    var body: some View {
        NavigationStack {
            Form {
                LabeledContent("Weight (kg)") {
                    NumberField(title: "0.0", value: $kg)
                        .multilineTextAlignment(.trailing)
                        .font(.title2.weight(.semibold))
                        .focused($focused)
                }
                DatePicker("Day", selection: $day, in: ...Date.now, displayedComponents: .date)
            }
            .navigationTitle("Morning weight")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        WeighIn.set(kg, on: day, in: context, health: health, profile: profile)
                        dismiss()
                    }
                    .disabled(!valid)
                }
            }
            .onAppear { focused = true }
        }
        .presentationDetents([.medium])
    }
}

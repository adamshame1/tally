import Charts
import SwiftData
import SwiftUI

struct HistoryView: View {
    private struct DayTotal: Identifiable {
        let day: Date
        let eaten: Double
        let burned: Double
        /// Only from days where every food has its nutrients, so a gap doesn't lower the average.
        let macros: Macros
        var id: Date { day }
    }

    @Environment(HealthStore.self) private var health
    @Environment(ProfileStore.self) private var profile
    @Query private var foods: [FoodEntry]
    @State private var span = 7

    private var totals: [DayTotal] {
        let calendar = Calendar.current
        let logged = Dictionary(grouping: foods) { calendar.startOfDay(for: $0.eatenAt) }
        return (0..<span).reversed().compactMap { back in
            guard let date = calendar.date(byAdding: .day, value: -back, to: .now),
                  let interval = calendar.dateInterval(of: .day, for: date) else { return nil }
            let resting = profile.value.resting(on: interval, now: .now) ?? 0
            let foods = logged[interval.start] ?? []
            return DayTotal(day: interval.start, eaten: foods.reduce(0) { $0 + $1.kcal },
                            burned: resting + (health.days[interval.start]?.active ?? 0),
                            macros: foods.allSatisfy(\.macros.isComplete) ? Macros.total(foods.map(\.macros)) : Macros())
        }
    }

    var body: some View {
        NavigationStack {
            List {
                Picker("Period", selection: $span) {
                    Text("7 days").tag(7)
                    Text("30 days").tag(30)
                }
                .pickerStyle(.segmented)
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets())

                let totals = self.totals
                Section { chart(totals) }

                // Today isn't over, and a day with nothing logged isn't a zero-calorie day.
                let full = totals.filter { $0.eaten > 0 && !Calendar.current.isDateInToday($0.day) }
                Section {
                    if full.isEmpty {
                        Text("Averages appear after your first full day of logging.").foregroundStyle(.secondary)
                    } else {
                        LabeledContent("Eaten", value: "\(average(full.map(\.eaten))) kcal")
                        LabeledContent("Burned", value: "\(average(full.map(\.burned))) kcal")
                        ForEach(Macros.fields, id: \.label) { field in
                            let known = full.compactMap { $0.macros[keyPath: field.path] }
                            if !known.isEmpty {
                                let goal = profile.value.nutritionGoal?[keyPath: field.path].map { " of \($0.kcalText)" } ?? ""
                                LabeledContent(field.label, value: "\(average(known))\(goal) g")
                            }
                        }
                    }
                } header: {
                    Text("Daily average")
                } footer: {
                    if !full.isEmpty { Text("Based on \(full.count) of \(span) days, leaving out today and days with no food logged.") }
                }

                Section {
                    ForEach(ActivityKind.allCases) { kind in
                        LabeledContent {
                            Text("\(burned(kind, on: totals).kcalText) kcal").monospacedDigit()
                        } label: {
                            HStack(spacing: 10) {
                                RoundedRectangle(cornerRadius: 2).fill(Theme.color(kind)).frame(width: 4, height: 22)
                                Text(kind.label)
                            }
                        }
                    }
                } header: {
                    Text("Burned by activity")
                } footer: {
                    Text("Total for the last \(span) days, including today. Walking includes everyday movement.")
                }
            }
            .navigationTitle("History")
            .task(id: span) { await health.load(last: .now, count: span) }
            .refreshable { await health.load(last: .now, count: span) }
        }
    }

    private func burned(_ kind: ActivityKind, on totals: [DayTotal]) -> Double {
        totals.reduce(0) { $0 + (health.days[$1.day]?.kcal(kind) ?? 0) }
    }

    private func average(_ values: [Double]) -> String {
        (values.reduce(0, +) / Double(values.count)).kcalText
    }

    private func chart(_ totals: [DayTotal]) -> some View {
        Chart(totals) { t in
            BarMark(x: .value("Day", t.day, unit: .day), y: .value("kcal", t.eaten))
                .foregroundStyle(by: .value("Type", "Eaten"))
                .position(by: .value("Type", "Eaten"))
            BarMark(x: .value("Day", t.day, unit: .day), y: .value("kcal", t.burned))
                .foregroundStyle(by: .value("Type", "Burned"))
                .position(by: .value("Type", "Burned"))
        }
        .chartForegroundStyleScale(["Eaten": Theme.eaten, "Burned": Theme.workout])
        .frame(height: 240)
        .padding(.vertical, 8)
    }
}

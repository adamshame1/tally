import Charts
import SwiftUI

/// A weight training session, set by set.
struct LiftView: View {
    let lift: Lift
    let bests: Set<String>

    var body: some View {
        List {
            Section {
                LabeledContent("Time", value: TrainingMath.timeText(lift.seconds))
                LabeledContent("Volume", value: "\(lift.volume.kcalText) kg")
                LabeledContent("Started", value: lift.start.formatted(date: .abbreviated, time: .shortened))
            }
            ForEach(lift.exercises.indices, id: \.self) { i in
                let exercise = lift.exercises[i]
                Section {
                    ForEach(exercise.sets.indices, id: \.self) { n in
                        LabeledContent(label(exercise.sets[n], n)) { Text(text(exercise.sets[n])).monospacedDigit() }
                    }
                } header: {
                    HStack {
                        Text(exercise.name)
                        if bests.contains(exercise.name) {
                            Spacer()
                            Label("New best", systemImage: "trophy.fill").foregroundStyle(Theme.running)
                        }
                    }
                }
            }
        }
        .navigationTitle(lift.title)
        .navigationBarTitleDisplayMode(.inline)
    }

    private func label(_ set: Lift.LiftSet, _ n: Int) -> String {
        switch set.type {
        case "warmup": return "Warm-up"
        case "dropset": return "Set \(n + 1), drop set"
        case "failure": return "Set \(n + 1), to failure"
        default: return "Set \(n + 1)"
        }
    }

    private func text(_ set: Lift.LiftSet) -> String {
        var parts: [String] = []
        if let kg = set.kg, kg > 0 { parts.append("\(kg.kgText) kg" + (set.reps.map { " × \($0)" } ?? "")) }
        else if let reps = set.reps { parts.append("\(reps) reps") }
        if let km = set.km, km > 0 { parts.append("\(km.kmText) km") }
        if let seconds = set.seconds { parts.append(TrainingMath.timeText(seconds)) }
        return parts.isEmpty ? "–" : parts.joined(separator: ", ")
    }
}

/// How an exercise has gone over time.
struct ExerciseView: View {
    let name: String
    let points: [ExercisePoint]

    var body: some View {
        let weighted = points.contains { $0.kg != nil }
        List {
            Section {
                if points.count > 1 {
                    ExerciseChart(points: points).frame(height: 220).padding(.vertical, 8)
                } else {
                    Text("A chart appears after you've done this twice.").foregroundStyle(.secondary)
                }
                if let best = points.max(by: { ($0.kg ?? 0, $0.reps) < ($1.kg ?? 0, $1.reps) }) {
                    LabeledContent("Best", value: best.text)
                }
            } footer: {
                Text(weighted ? "The heaviest set of each workout, leaving out warm-ups." : "The most reps in one set of each workout.")
            }
            Section("Every time") {
                ForEach(points.reversed()) { p in
                    LabeledContent(p.day.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated).year()), value: p.text)
                }
            }
        }
        .navigationTitle(name)
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// The heaviest set each time, or the most reps for exercises without weights.
struct ExerciseChart: View {
    let points: [ExercisePoint]

    var body: some View {
        let weighted = points.contains { $0.kg != nil }
        let values = points.map { value($0, weighted) }
        let low = values.min() ?? 0, high = values.max() ?? 0
        let room = max(1, (high - low) * 0.15)
        Chart(points) { p in
            LineMark(x: .value("Day", p.day), y: .value(weighted ? "kg" : "Reps", value(p, weighted)))
                .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round))
            PointMark(x: .value("Day", p.day), y: .value(weighted ? "kg" : "Reps", value(p, weighted)))
        }
        .foregroundStyle(Theme.workout)
        .chartYScale(domain: max(0, low - room)...(high + room))
        .chartYAxisLabel(weighted ? "kg" : "reps")
    }

    private func value(_ p: ExercisePoint, _ weighted: Bool) -> Double { weighted ? p.kg ?? 0 : Double(p.reps) }
}

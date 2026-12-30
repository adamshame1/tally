import Foundation

/// One workout from Apple Health.
struct TrainingSession: Identifiable, Hashable {
    let id: UUID
    let name: String
    let kind: ActivityKind
    let origin: WorkoutOrigin
    let start: Date
    let end: Date
    /// Time spent moving, without pauses.
    let seconds: Double
    let kcal: Double?
}

enum TrainingMath {
    struct Group<Value>: Identifiable {
        let start: Date
        let value: Value
        var id: Date { start }
    }

    /// The last `count` weeks, oldest first, each with the items that started in it. Quiet weeks stay in, empty.
    static func weeks<T>(_ items: [T], count: Int, now: Date, calendar: Calendar = .current, start: (T) -> Date) -> [Group<[T]>] {
        guard let current = calendar.dateInterval(of: .weekOfYear, for: now)?.start else { return [] }
        let grouped = Dictionary(grouping: items) { calendar.dateInterval(of: .weekOfYear, for: start($0))?.start ?? .distantPast }
        return (0..<count).reversed().compactMap { back in
            calendar.date(byAdding: .weekOfYear, value: -back, to: current).map { Group(start: $0, value: grouped[$0] ?? []) }
        }
    }

    /// "21m 20s" or "1h 18m"
    static func timeText(_ seconds: Double) -> String {
        let total = Int(seconds.rounded())
        return total >= 3600 ? "\(total / 3600)h \(total % 3600 / 60)m" : "\(total / 60)m \(total % 60)s"
    }
}

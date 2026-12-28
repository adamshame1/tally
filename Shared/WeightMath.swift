import Foundation

/// One weight for one day.
struct WeightPoint: Identifiable, Equatable {
    let day: Date
    let kg: Double
    /// False when it came from Apple Health.
    var typed = true
    var id: Date { day }
}

enum WeightMath {
    /// One weight per day, oldest first. A weight typed into Tally wins; otherwise
    /// the day's first Apple Health reading, which is the closest to a morning weight.
    static func daily(typed: [(date: Date, kg: Double)], health: [(date: Date, kg: Double)],
                      calendar: Calendar = .current) -> [WeightPoint] {
        var days: [Date: WeightPoint] = [:]
        for w in health.sorted(by: { $0.date < $1.date }) {
            let day = calendar.startOfDay(for: w.date)
            if days[day] == nil { days[day] = WeightPoint(day: day, kg: w.kg, typed: false) }
        }
        for w in typed.sorted(by: { $0.date < $1.date }) {
            let day = calendar.startOfDay(for: w.date)
            days[day] = WeightPoint(day: day, kg: w.kg)
        }
        return days.values.sorted { $0.day < $1.day }
    }

    /// Each day's average over the 7 days ending on it, which smooths out water and meal swings.
    static func trend(_ points: [WeightPoint], calendar: Calendar = .current) -> [WeightPoint] {
        points.map { p in
            let from = calendar.date(byAdding: .day, value: -6, to: p.day) ?? p.day
            let week = points.filter { $0.day >= from && $0.day <= p.day }
            return WeightPoint(day: p.day, kg: week.reduce(0) { $0 + $1.kg } / Double(week.count), typed: p.typed)
        }
    }
}

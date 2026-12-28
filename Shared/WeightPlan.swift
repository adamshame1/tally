import Foundation

/// Works out how much to eat each day to reach a goal weight.
struct WeightPlan: Equatable {
    /// Calories to eat per day.
    var target: Double
    /// Calories usually burned per day.
    var burned: Double
    /// Expected loss per week, which can be slower than the pace asked for.
    var weeklyLoss: Double
    /// nil when the target leaves no room to lose weight.
    var finish: Date?
    /// True when the safe minimum or the 1% a week limit slowed the pace.
    var slowed: Bool

    enum Outcome: Equatable {
        case needsDetails
        case under18
        /// The goal is under a healthy weight for this height. Carries the lowest healthy one.
        case goalTooLow(Double)
        /// At or below the goal: the calories that keep the weight steady.
        case reached(Double)
        case ready(WeightPlan)

        var target: Double? {
            switch self {
            case .ready(let plan): return plan.target
            case .reached(let kcal): return kcal
            default: return nil
            }
        }
    }

    static let paces = [0.25, 0.5, 0.75, 1.0]
    static let defaultPace = 0.5
    /// Roughly the energy in 1 kg of body fat.
    private static let kcalPerKg = 7700.0

    /// `active` is the usual movement and workout calories per day, or nil when Health has too little.
    static func make(for profile: Profile, active: Double?, now: Date, calendar: Calendar = .current) -> Outcome {
        let year = calendar.component(.year, from: now)
        guard let goal = profile.goalKg, let kg = profile.weightKg, let cm = profile.heightCm,
              let sex = profile.sex, let born = profile.birthYear,
              let resting = profile.restingPerDay(year: year) else { return .needsDetails }
        guard year - born >= 18 else { return .under18 }
        // BMI 18.5, rounded up so the weight shown is itself allowed.
        let lowest = (18.5 * cm * cm / 10_000 * 10).rounded(.up) / 10
        guard goal >= lowest else { return .goalTooLow(lowest) }

        // Without Health data, assume a mostly seated day.
        let burned = active.map { resting + $0 } ?? resting * 1.2
        let minimum = minimum(sex)
        guard kg > goal else { return .reached(max(minimum, tens(burned))) }

        let asked = profile.weeklyLossKg ?? defaultPace
        let allowed = min(asked, kg * 0.01)
        let target = max(minimum, tens(burned - allowed * kcalPerKg / 7))
        let loss = max(0, burned - target) * 7 / kcalPerKg
        let days = loss > 0.02 ? (kg - goal) / loss * 7 : nil
        return .ready(WeightPlan(
            target: target, burned: burned, weeklyLoss: loss,
            finish: days.flatMap { calendar.date(byAdding: .day, value: Int($0.rounded(.up)), to: now) },
            slowed: loss < asked - 0.02
        ))
    }

    /// The average over the 14 full days before today, skipping days with nothing recorded.
    static func usualActive(_ days: [Date: DayBurn], today: Date, calendar: Calendar = .current) -> Double? {
        let start = calendar.startOfDay(for: today)
        let found = (1...14).compactMap { back in
            calendar.date(byAdding: .day, value: -back, to: start).flatMap { days[$0]?.active }
        }.filter { $0 > 0 }
        return found.count >= 3 ? found.reduce(0, +) / Double(found.count) : nil
    }

    static func minimum(_ sex: Profile.Sex) -> Double { sex == .male ? 1500 : 1200 }

    private static func tens(_ kcal: Double) -> Double { (kcal / 10).rounded() * 10 }
}

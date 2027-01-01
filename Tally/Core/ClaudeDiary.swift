import Foundation

/// What Claude can read: the last 30 days of the log, as the connector's read_tally tool gives it. Missing values are unknown.
struct ClaudeDiary: Encodable {
    struct Food: Encodable {
        let time, name: String
        let kcal: Double
        let protein_g, carbs_g, fat_g, sugar_g: Double?
        let estimated: Bool
    }
    struct Day: Encodable {
        let date: String
        let eaten_kcal: Double
        let protein_g, carbs_g, fat_g, sugar_g: Double?
        let steps: Int?
        let active_kcal_burned: Double?
        let foods: [Food]
    }
    struct Goals: Encodable {
        let kcal, protein_g, carbs_g, fat_g, sugar_limit_g, goal_weight_kg: Double?
        let steps: Int
    }
    struct Weight: Encodable { let date: String; let kg: Double }
    struct Workout: Encodable { let date, title: String; let minutes: Int; let exercises: [String] }

    /// A food as it is in the log.
    struct Entry {
        let name: String
        let kcal: Double
        let eatenAt: Date
        let estimated: Bool
        let macros: Macros
    }

    static let length = 30

    let today: String
    let goals: Goals
    let resting_kcal_per_day: Double?
    let days: [Day]
    let weights: [Weight]
    let workouts: [Workout]

    init(foods: [Entry], steps: [Date: Int], active: [Date: Double], weights: [(day: Date, kg: Double)], lifts: [Lift],
         profile: Profile, target: Double?, stepGoal: Int, now: Date, calendar: Calendar = .current) {
        let date = Self.formatter("yyyy-MM-dd", calendar), time = Self.formatter("HH:mm", calendar)
        func one(_ value: Double?) -> Double? { value.map { ($0 * 10).rounded() / 10 } }
        let start = calendar.startOfDay(for: now)
        let all = (0..<Self.length).compactMap { calendar.date(byAdding: .day, value: -$0, to: start) }
        let first = all.last ?? start
        let eaten = Dictionary(grouping: foods.filter { $0.eatenAt >= first && $0.eatenAt <= now }) { calendar.startOfDay(for: $0.eatenAt) }

        today = date.string(from: now)
        let goal = profile.nutritionGoal
        goals = Goals(kcal: target, protein_g: goal?.protein, carbs_g: goal?.carbs, fat_g: goal?.fat, sugar_limit_g: goal?.sugar,
                      goal_weight_kg: profile.goalKg, steps: stepGoal)
        resting_kcal_per_day = profile.restingPerDay(year: calendar.component(.year, from: now))?.rounded()
        days = all.compactMap { day in
            let mine = (eaten[day] ?? []).sorted { $0.eatenAt < $1.eatenAt }
            guard !mine.isEmpty || steps[day] != nil || active[day] != nil else { return nil }
            let total = Macros.total(mine.map(\.macros))
            return Day(date: date.string(from: day), eaten_kcal: mine.reduce(0) { $0 + $1.kcal }.rounded(),
                       protein_g: one(total.protein), carbs_g: one(total.carbs), fat_g: one(total.fat), sugar_g: one(total.sugar),
                       steps: steps[day], active_kcal_burned: active[day]?.rounded(),
                       foods: mine.map { Food(time: time.string(from: $0.eatenAt), name: $0.name, kcal: $0.kcal.rounded(), protein_g: one($0.macros.protein),
                                              carbs_g: one($0.macros.carbs), fat_g: one($0.macros.fat), sugar_g: one($0.macros.sugar), estimated: $0.estimated) })
        }
        self.weights = weights.filter { $0.day >= first }.sorted { $0.day > $1.day }.map { Weight(date: date.string(from: $0.day), kg: one($0.kg) ?? $0.kg) }
        workouts = lifts.filter { $0.start >= first && $0.start <= now }.sorted { $0.start > $1.start }.map { lift in
            Workout(date: date.string(from: lift.start), title: lift.title, minutes: Int(lift.seconds / 60), exercises: lift.exercises.map { exercise in
                let sets = exercise.sets.filter { !$0.isWarmup }
                let best = sets.filter { ($0.reps ?? 0) > 0 }.max { ($0.kg ?? 0, $0.reps ?? 0) < ($1.kg ?? 0, $1.reps ?? 0) }
                let text = best.map { set in (set.kg ?? 0) > 0 ? ", best \(one(set.kg) ?? 0) kg x \(set.reps ?? 0)" : ", best \(set.reps ?? 0) reps" } ?? ""
                return "\(exercise.name): \(sets.count) sets\(text)"
            })
        }
    }

    private static func formatter(_ format: String, _ calendar: Calendar) -> DateFormatter {
        let out = DateFormatter()
        out.locale = Locale(identifier: "en_US_POSIX")
        out.timeZone = calendar.timeZone
        out.dateFormat = format
        return out
    }
}

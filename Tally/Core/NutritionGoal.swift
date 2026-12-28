import Foundation

/// Suggests daily grams, and says how a day compares with a goal.
enum NutritionGoal {
    /// Protein at 1.6 g per kg for someone who trains, at most 35% of calories. Fat at 30%, carbs the rest.
    /// Sugar at 10%, the World Health Organization's limit for added sugars. Nil without the details, or under 18.
    static func suggest(for profile: Profile, active: Double?, now: Date, calendar: Calendar = .current) -> Macros? {
        let year = calendar.component(.year, from: now)
        guard let kg = profile.weightKg, let born = profile.birthYear, year - born >= 18,
              let resting = profile.restingPerDay(year: year) else { return nil }
        let burned = active.map { resting + $0 } ?? resting * 1.2
        let kcal = profile.kcalGoal
            ?? WeightPlan.make(for: profile, active: active, now: now, calendar: calendar).target
            ?? burned
        guard kcal >= 800 else { return nil }
        // Extra body fat doesn't need extra protein, so go by the goal weight when it's lower.
        let protein = min(1.6 * min(kg, profile.goalKg ?? kg), kcal * 0.35 / 4)
        let fat = kcal * 0.3 / 9
        let carbs = (kcal - protein * 4 - fat * 9) / 4
        return Macros(fives(protein), fives(carbs), fives(fat), fives(kcal * 0.1 / 4))
    }

    /// Calories in a goal's protein, carbs and fat, when all three are set.
    static func kcal(in goal: Macros) -> Double? {
        guard let protein = goal.protein, let carbs = goal.carbs, let fat = goal.fat else { return nil }
        return protein * 4 + carbs * 4 + fat * 9
    }

    /// "75 g left", "Goal reached" or, for a limit such as sugar, "5 g over".
    static func progress(_ eaten: Double, of goal: Double, isLimit: Bool) -> String {
        let left = goal.rounded() - eaten.rounded()
        if left > 0 { return "\(left.kcalText) g left" }
        if isLimit { return left == 0 ? "At your limit" : "\((-left).kcalText) g over" }
        return left == 0 ? "Goal reached" : "Goal reached, \((-left).kcalText) g over"
    }

    private static func fives(_ grams: Double) -> Double { (grams / 5).rounded() * 5 }
}

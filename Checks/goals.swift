import Foundation

// Checks the nutrition goals: suggestions, progress wording, and that saved details and backups survive.
extension Double { var kcalText: String { String(Int(rounded())) } }

@main
struct Goals {
    static func main() throws {
        func check(_ ok: Bool, _ what: String) { if !ok { print("FAILED: \(what)"); exit(1) } }
        let now = Date(timeIntervalSince1970: 1_798_000_000)
        var p = Profile(sex: .male, birthYear: 1995, heightCm: 175, weightKg: 80)

        p.kcalGoal = 2000
        check(NutritionGoal.suggest(for: p, active: 400, now: now) == Macros(130, 220, 65, 25), "2,000 kcal at 80 kg")
        p.weightKg = 100
        check(NutritionGoal.suggest(for: p, active: 400, now: now)?.protein == 160, "more protein for a heavier person")
        p.goalKg = 90
        check(NutritionGoal.suggest(for: p, active: 400, now: now)?.protein == 145, "protein follows a lower goal weight")
        p.weightKg = 80; p.goalKg = 70
        check(NutritionGoal.suggest(for: p, active: 400, now: now)?.protein == 130, "protein is never under 130 g")
        p.kcalGoal = nil
        let target = WeightPlan.make(for: p, active: 400, now: now).target!
        let suggested = NutritionGoal.suggest(for: p, active: 400, now: now)!
        check(abs(NutritionGoal.kcal(in: suggested)! - target) < 50, "adds up to the weight goal's calories")
        for kg in stride(from: 40.0, through: 200, by: 10) {
            for kcal in stride(from: 800.0, through: 5000, by: 100) {
                p.weightKg = kg; p.kcalGoal = kcal; p.goalKg = nil
                let s = NutritionGoal.suggest(for: p, active: nil, now: now)!
                check(Macros.fields.allSatisfy { s[keyPath: $0.path]! > 0 } && abs(NutritionGoal.kcal(in: s)! - kcal) <= 45, "\(kg) kg, \(kcal) kcal")
            }
        }
        p.birthYear = 2012
        check(NutritionGoal.suggest(for: p, active: nil, now: now) == nil, "no suggestion under 18")
        check(NutritionGoal.suggest(for: Profile(), active: nil, now: now) == nil, "no suggestion without details")

        check(NutritionGoal.progress(45, of: 120, isLimit: false) == "75 g left", "left")
        check(NutritionGoal.progress(120.3, of: 120, isLimit: false) == "Goal reached", "reached")
        check(NutritionGoal.progress(130, of: 120, isLimit: false) == "Goal reached", "past a goal")
        check(NutritionGoal.progress(55, of: 50, isLimit: true) == "5 g over", "over a limit")

        // Details and backups saved before goals existed still open.
        let old = Data(#"{"sex":"male","birthYear":1995,"heightCm":175,"weightKg":80,"goalKg":70}"#.utf8)
        let before = try JSONDecoder().decode(Profile.self, from: old)
        check(before.weightKg == 80 && before.nutritionGoal == nil && before.kcalGoal == nil, "older details")
        var mine = before
        mine.kcalGoal = 1900; mine.nutritionGoal = Macros(120, nil, 60, 40)
        check(try JSONDecoder().decode(Profile.self, from: JSONEncoder().encode(mine)) == mine, "goals are saved")
        var backup = Backup(); backup.profile = mine
        check(try Backup.decode(backup.encoded()).profile(over: Profile()) == mine, "goals are in backups")
        backup.profile = before
        check(try Backup.decode(backup.encoded()).profile(over: mine) == mine, "an older backup doesn't clear goals")
        for goal in [1000, 8000, 10_000, 19_500, 20_000, 40_000] {
            let needed = Home.allCases.map { $0.stepsNeeded(goal: goal) }
            guard needed == needed.sorted(), Set(needed).count == needed.count, Home.reached(with: goal, goal: goal) == .castle,
                  needed.enumerated().allSatisfy({ abs(Home.distance($0.element, goal: goal) - Double($0.offset) / 6) < 0.001 }),
                  Home.distance(needed.last! * 2, goal: goal) == 1 else { print("FAILED: homes for \(goal)"); exit(1) }
        }
        guard Home.reached(with: 19_999, goal: 8000) == .castle, Home.reached(with: 20_000, goal: 8000) == .earth else { print("FAILED: Earth"); exit(1) }
        print("nutrition goals: all checks passed")
    }
}

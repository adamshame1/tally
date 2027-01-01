import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

// Checks barcodes, the food list in the app, Open Food Facts answers and what Claude's connector sends.
@main
struct Foods {
    static func main() throws {
        func check(_ ok: Bool, _ what: String) { if !ok { print("FAILED: \(what)"); exit(1) } }

        check(Barcode.normal("8888200602857") == "8888200602857", "13 digits")
        check(Barcode.normal("049000028911") == "0049000028911" && Barcode.normal("0049000028911") == "0049000028911", "12 digits is the same as 13 with a zero")
        check(Barcode.normal("4008 1410") == "40081410", "8 digits")
        for bad in ["", "123", "https://x.sg", "88882006028571", "٣٤٥٦٧٨٩٠"] { check(Barcode.normal(bad) == nil, "not a barcode: \(bad)") }

        let all = FoodList.parse(try String(contentsOfFile: CommandLine.arguments[1], encoding: .utf8))
        check(all.count > 10_000 && Set(all.map(\.id)).count == all.count, "food list")
        check(all.allSatisfy { Barcode.normal($0.id) == $0.id }, "every barcode in the list can be found by scanning")
        check(all.allSatisfy { (0...902).contains($0.kcalPer100g) && !$0.name.isEmpty }, "believable calories")
        let lines = all.map { "\($0.brand) \($0.name)".lowercased() }
        check(FoodList.matches("Milo Nestlé", in: lines, limit: 5).count == 5 && FoodList.matches("fairprice", in: lines, limit: 500).count > 200, "search")
        check(FoodList.matches("m", in: lines, limit: 5).isEmpty && FoodList.matches("  ", in: lines, limit: 5).isEmpty, "too short to search")

        let hits = #"{"hits":[{"code":"049000028911","product_name":"Cola","brands":["xx:coca-cola"],"nutriments":{"energy-kcal_100g":42,"proteins_100g":"0","sugars_100g":10.6},"serving_quantity":"330"},{"code":"2","product_name":"No calories","nutriments":{}}]}"#
        let found = try OpenFoodFacts.decode(Data(hits.utf8))
        check(found == [PackagedFood(id: "0049000028911", name: "Cola", brand: "Coca Cola", kcalPer100g: 42, servingGrams: 330, macrosPer100g: Macros(0, nil, nil, 10.6))], "online search")

        let mail = #"{"foods":[{"id":"a","name":"Laksa, 1 bowl","kcal":590,"protein":26,"carbs":58,"fat":null,"eatenAt":"2026-12-30T12:30","loggedAt":1798632000000},{"id":"b","name":"Egg","kcal":78,"loggedAt":1798632000000}]}"#
        let foods = try ClaudeMail.foods(from: Data(mail.utf8))
        let now = Date(timeIntervalSince1970: 1_798_632_060), zone = TimeZone(identifier: "Asia/Singapore")!
        check(foods[0].macros == Macros(26, 58) && foods[1].macros.isEmpty, "Claude's nutrients")
        check(foods[0].eaten(now: now, timeZone: zone) == ISO8601DateFormatter().date(from: "2026-12-30T12:30:00+08:00"), "the time Claude was told")
        check(foods[1].eaten(now: now) == Date(timeIntervalSince1970: 1_798_632_000), "else when it was logged")
        var later = foods[0]; later.eatenAt = "2027-01-02T09:00"
        check(later.eaten(now: now, timeZone: zone) == Date(timeIntervalSince1970: 1_798_632_000), "never in the future")

        let key = String(repeating: "aB3_", count: 11)
        for text in ["https://adam.me.workers.dev/\(key)", " https://adam.me.workers.dev/\(key)/mcp\n"] {
            check(ClaudeMail.link(text)?.absoluteString == "https://adam.me.workers.dev/\(key)", "link in \(text)")
        }
        for bad in ["http://adam.me.workers.dev/\(key)", "https://github.com/adamshame1/tally", ""] { check(ClaudeMail.link(bad) == nil, "not a link: \(bad)") }
        let project = "https://claude.ai/project/0198c5b1-1f2e-7a3b-9c4d-5e6f7a8b9c0d"
        for text in [project, " \(project)?tab=files\n", project + "/"] { check(ClaudeMail.project(text)?.absoluteString == project, "project in \(text)") }
        for bad in ["https://claude.ai/projects", "https://claude.ai/chat/0198c5b1-1f2e-7a3b-9c4d-5e6f7a8b9c0d", "https://evil.sg/project/0198c5b1-1f2e-7a3b-9c4d-5e6f7a8b9c0d"] { check(ClaudeMail.project(bad) == nil, "not a project: \(bad)") }

        // What Claude reads.
        var calendar = Calendar(identifier: .gregorian); calendar.timeZone = zone
        let today = calendar.startOfDay(for: now)
        func back(_ days: Int) -> Date { calendar.date(byAdding: .day, value: -days, to: today)! }
        func food(_ name: String, _ kcal: Double, _ at: Date, _ macros: Macros = Macros()) -> ClaudeDiary.Entry { .init(name: name, kcal: kcal, eatenAt: at, estimated: true, macros: macros) }
        var profile = Profile(); profile.nutritionGoal = Macros(130, nil, nil, 25); profile.goalKg = 65
        let diary = ClaudeDiary(
            foods: [food("Laksa", 590.4, today.addingTimeInterval(45_000), Macros(26, 58)), food("Kaya toast", 300, today.addingTimeInterval(28_800), Macros(8)),
                    food("Old", 100, back(30)), food("Oldest", 100, back(29)), food("Later", 100, now.addingTimeInterval(3600))],
            steps: [today: 5200, back(1): 8000], active: [today: 310.6], weights: [(back(40), 72), (back(3), 70.04), (back(1), 69.9)],
            lifts: [Lift(title: "Push", start: back(2), end: back(2).addingTimeInterval(3660), exercises: [
                .init(name: "Bench", sets: [.init(type: "warmup", kg: 80, reps: 1), .init(type: "normal", kg: 60, reps: 8), .init(type: "normal", kg: 62.5, reps: 6)]), .init(name: "Pull Up", sets: [.init(type: "normal", reps: 8)])])],
            profile: profile, target: 2000, stepGoal: 8000, now: now, calendar: calendar)
        check(diary.today == "2026-12-30" && diary.days.map(\.date) == ["2026-12-30", "2026-12-29", "2026-12-01"], "30 days, newest first, without empty ones")
        check(diary.days[0].foods.map(\.name) == ["Kaya toast", "Laksa"] && diary.days[0].foods[1].time == "12:30", "foods in order, without later ones")
        check(diary.days[0].eaten_kcal == 890 && diary.days[0].protein_g == 34 && diary.days[0].fat_g == nil && diary.days[0].active_kcal_burned == 311, "day totals")
        check(diary.weights.map(\.kg) == [69.9, 70], "weights")
        check(diary.workouts.map(\.minutes) == [61] && diary.workouts[0].exercises == ["Bench: 2 sets, best 62.5 kg x 6", "Pull Up: 1 sets, best 8 reps"], "workouts without warm-ups")
        let sent = try JSONSerialization.jsonObject(with: JSONEncoder().encode(diary)) as! [String: Any]
        check(Set(sent.keys).isSuperset(of: ["today", "days", "weights", "workouts", "goals"]) && (sent["goals"] as! [String: Any])["fat_g"] == nil, "what the connector expects")
        print("foods: all checks passed")
    }
}

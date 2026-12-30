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
        print("foods: all checks passed")
    }
}

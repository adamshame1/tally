import Foundation

/// A product with a barcode, from Open Food Facts or typed in from its label.
struct PackagedFood: Codable, Identifiable, Hashable {
    /// The barcode, as `Barcode.normal` writes it.
    let id: String
    var name: String
    var brand: String
    var kcalPer100g: Double
    var servingGrams: Double?
    var macrosPer100g: Macros
}

enum Barcode {
    /// The same product can be written with or without zeros in front. nil for anything that isn't a shop barcode.
    static func normal(_ text: String) -> String? {
        let digits = text.filter { !$0.isWhitespace }
        guard !digits.isEmpty, digits.allSatisfy({ $0.isASCII && $0.isNumber }) else { return nil }
        let short = digits.drop { $0 == "0" }
        guard (6...13).contains(short.count) else { return nil }
        let length = short.count <= 8 ? 8 : 13
        return String(repeating: "0", count: length - short.count) + short
    }
}

/// Packaged foods sold in Singapore and Malaysia, kept in the app so they work offline. Made by Data/make-foods.py.
enum FoodList {
    static let all: [PackagedFood] = {
        guard let url = Bundle.main.url(forResource: "foods", withExtension: "tsv"),
              let text = try? String(contentsOf: url, encoding: .utf8) else { return [] }
        return parse(text)
    }()
    private static let byCode = Dictionary(all.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
    private static let searchable = all.map { ("\($0.brand) \($0.name)").lowercased() }

    static func food(_ code: String) -> PackagedFood? { byCode[code] }

    static func search(_ text: String, limit: Int = 15) -> [PackagedFood] {
        matches(text, in: searchable, limit: limit).map { all[$0] }
    }

    /// Lines that hold every word typed. The list starts with the products people scan most.
    static func matches(_ text: String, in lines: [String], limit: Int) -> [Int] {
        let words = text.lowercased().split(separator: " ")
        guard text.count > 1, !words.isEmpty else { return [] }
        var found: [Int] = []
        for (i, line) in lines.enumerated() where words.allSatisfy({ line.contains($0) }) {
            found.append(i)
            if found.count == limit { break }
        }
        return found
    }

    /// One product a line: barcode, name, brand, then per 100 g: kcal, serving in grams, protein, carbs, fat, sugar.
    static func parse(_ text: String) -> [PackagedFood] {
        text.split(separator: "\n").compactMap { line in
            let part = line.split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
            guard part.count == 9, let kcal = Double(part[3]) else { return nil }
            return PackagedFood(id: part[0], name: part[1], brand: part[2], kcalPer100g: kcal, servingGrams: Double(part[4]),
                                macrosPer100g: Macros(Double(part[5]), Double(part[6]), Double(part[7]), Double(part[8])))
        }
    }
}

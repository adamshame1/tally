import Foundation

struct FoodRef: Identifiable, Hashable {
    let name: String
    let kcal: Double
    let portion: String
    let macros: Macros
    /// Weight of one portion, for foods people weigh.
    var grams: Double? = nil
    var aliases: [String] = []
    var id: String { name }
}

/// One line of a described meal.
struct ParsedFood: Equatable {
    var name: String
    var quantity: Double
    var match: FoodRef?
}

enum MealParser {
    private static let numbers: [String: Double] = [
        "a": 1, "an": 1, "one": 1, "two": 2, "three": 3, "four": 4, "five": 5,
        "six": 6, "seven": 7, "eight": 8, "nine": 9, "ten": 10, "half": 0.5,
    ]
    private static let measures: Set<String> = [
        "bowl", "plate", "cup", "glass", "slice", "piece", "serving", "portion", "packet", "stick", "pc",
    ]
    private static let filler: Set<String> = [
        "i", "had", "ate", "drank", "some", "the", "my", "of", "for", "breakfast", "lunch",
        "dinner", "supper", "iced", "hot", "cold",
    ]

    static func parse(_ text: String, using table: [FoodRef]) -> [ParsedFood] {
        text.lowercased()
            .split(whereSeparator: { ",;+\n".contains($0) })
            .flatMap { chunk -> [ParsedFood] in
                // Keep "roti prata with egg" whole when the table knows it.
                if let whole = read(String(chunk), table), whole.match != nil { return [whole] }
                return String(chunk)
                    .replacingOccurrences(of: "&", with: " and ")
                    .replacingOccurrences(of: #"\b(and|with|plus|then)\b"#, with: "|", options: .regularExpression)
                    .split(separator: "|")
                    .compactMap { read(String($0), table) }
            }
    }

    static func bestMatch(_ query: String, in table: [FoodRef]) -> FoodRef? {
        let q = Set(tokens(query))
        guard !q.isEmpty else { return nil }
        var best: (FoodRef, Double)?
        for ref in table {
            let score = ([ref.name] + ref.aliases).map { similarity(q, Set(tokens($0))) }.max() ?? 0
            if score > 0.5, score > (best?.1 ?? 0) { best = (ref, score) }
        }
        return best?.0
    }

    /// Foods whose name contains every word typed so far.
    static func search(_ query: String, in table: [FoodRef]) -> [FoodRef] {
        let words = tokens(query)
        guard !words.isEmpty else { return [] }
        return table.filter { ref in
            let known = ([ref.name] + ref.aliases).flatMap(tokens)
            return words.allSatisfy { w in known.contains { $0.hasPrefix(w) } }
        }
    }

    static func tokens(_ text: String) -> [String] {
        text.lowercased()
            .split(whereSeparator: { !$0.isLetter && !$0.isNumber })
            .map(String.init)
            .map { $0.count > 3 && $0.hasSuffix("s") && !$0.hasSuffix("ss") ? String($0.dropLast()) : $0 }
    }

    private static func similarity(_ a: Set<String>, _ b: Set<String>) -> Double {
        let union = a.union(b).count
        return union == 0 ? 0 : Double(a.intersection(b).count) / Double(union)
    }

    private static func read(_ raw: String, _ table: [FoodRef]) -> ParsedFood? {
        var quantity: Double?
        var grams: Double?
        var words: [String] = []
        for part in raw.split(whereSeparator: \.isWhitespace) {
            let word = part.trimmingCharacters(in: CharacterSet(charactersIn: ".!?()"))
            if word.isEmpty || filler.contains(word) { continue }
            if let g = amount(word, suffix: "g") { grams = g; continue }
            if word == "g" || word == "grams", grams == nil, let q = quantity { grams = q; quantity = nil; continue }
            if let n = Double(word) ?? amount(word, suffix: "x") ?? amount(word, prefix: "x") {
                quantity = n; continue
            }
            if words.isEmpty, let n = numbers[word] {
                // "half a bowl" stays a half.
                if quantity == nil { quantity = n }
                continue
            }
            if words.isEmpty, measures.contains(tokens(word).first ?? "") { continue }
            words.append(word)
        }
        guard !words.isEmpty else { return nil }
        let name = words.joined(separator: " ")
        let match = bestMatch(name, in: table)
        var count = quantity ?? 1
        if let grams {
            guard let match, let portion = match.grams else {
                // A weight we can't convert: leave it for the user or the model to price.
                return ParsedFood(name: "\(Int(grams)) g \(name)", quantity: 1, match: nil)
            }
            count *= grams / portion
        }
        return ParsedFood(name: match?.name ?? name, quantity: count > 0 ? count : 1, match: match)
    }

    private static func amount(_ word: String, suffix: String) -> Double? {
        word.hasSuffix(suffix) ? Double(word.dropLast(suffix.count)) : nil
    }
    private static func amount(_ word: String, prefix: String) -> Double? {
        word.hasPrefix(prefix) ? Double(word.dropFirst(prefix.count)) : nil
    }
}

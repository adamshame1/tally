import Foundation

/// Reads foods out of an answer from Claude. Each food is one line:
/// TALLY | name | kcal | protein | carbs | fat | sugar
enum ClaudeText {
    struct Food: Equatable {
        var name: String
        var kcal: Double
        var macros: Macros
    }

    static let instructions = """
        When I tell you what I ate or ask about the calories or macros of a food, end your answer with one line per food \
        in exactly this format, as plain text:
        TALLY | food name with amount | kcal | protein | carbs | fat | sugar
        Use totals for the whole amount I ate. Numbers only: calories in kcal, the rest in grams. \
        Sugar is part of the carbs. Write ? for anything you can't estimate. \
        Assume normal Singapore portions unless I say otherwise.
        Example: TALLY | Chicken rice, 1 plate | 617 | 25 | 76 | 23 | 3
        """

    /// For a Claude project that uses the connector.
    static let connector = """
        When I tell you what I ate, or show you a photo of it, work out the calories, protein, carbs, fat and sugar and save it \
        right away with the log_food tool. Don't ask first. Use one entry per food, with totals for the amount I ate. \
        Assume normal Singapore portions unless I say otherwise. Then tell me what you logged. \
        Don't log anything when I only ask a question about a food or plan a meal. \
        Before you answer anything about my day, what I have left, my meals, weight, steps or workouts, read my diary with the read_tally tool.
        """

    static func foods(in text: String) -> [Food] {
        text.split(whereSeparator: \.isNewline).compactMap { line in
            var parts = line.split(separator: "|", omittingEmptySubsequences: false).map(clean)
            // Claude may turn the line into a list item or a table row.
            while parts.first?.isEmpty == true { parts.removeFirst() }
            guard parts.count >= 3, parts[0].uppercased() == "TALLY", !parts[1].isEmpty,
                  let kcal = number(parts[2]), kcal <= 20_000 else { return nil }
            func grams(_ index: Int) -> Double? { parts.indices.contains(index) ? number(parts[index]) : nil }
            return Food(name: parts[1], kcal: kcal, macros: Macros(grams(3), grams(4), grams(5), grams(6)))
        }
    }

    private static func clean(_ part: Substring) -> String {
        part.trimmingCharacters(in: CharacterSet(charactersIn: "*`-•> ").union(.whitespaces))
    }

    /// "617", "~25 g", "1,102 kcal". Nil for "?" and other text.
    private static func number(_ text: String) -> Double? {
        let plain = text.replacingOccurrences(of: ",", with: "")
        guard let found = plain.range(of: #"\d+(\.\d+)?"#, options: .regularExpression) else { return nil }
        return Double(plain[found])
    }
}

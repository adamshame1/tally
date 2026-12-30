import Foundation

/// What the Claude connector sends to the app.
enum ClaudeMail {
    struct Food: Decodable, Equatable {
        var id: String
        var name: String
        var kcal: Double
        var protein: Double?
        var carbs: Double?
        var fat: Double?
        var sugar: Double?
        /// Local time as "2026-12-30T19:30", when Claude was told one.
        var eatenAt: String?
        /// Milliseconds since 1970.
        var loggedAt: Double

        var macros: Macros { Macros(protein, carbs, fat, sugar) }

        /// When it was eaten: the time given, else when Claude logged it. Never in the future.
        func eaten(now: Date, timeZone: TimeZone = .current) -> Date {
            let logged = min(now, Date(timeIntervalSince1970: loggedAt / 1000))
            guard let eatenAt else { return logged }
            let reader = DateFormatter()
            reader.locale = Locale(identifier: "en_US_POSIX")
            reader.timeZone = timeZone
            reader.dateFormat = "yyyy-MM-dd'T'HH:mm"
            guard let time = reader.date(from: String(eatenAt.prefix(16))), time <= now else { return logged }
            return time
        }
    }

    static func foods(from data: Data) throws -> [Food] {
        struct Answer: Decodable { var foods: [Food] }
        return try JSONDecoder().decode(Answer.self, from: data).foods
    }

    /// Reads the private link from whatever was pasted, with or without "/mcp" at the end.
    static func link(_ text: String) -> URL? {
        guard let found = text.range(of: #"https://[A-Za-z0-9.-]+/[A-Za-z0-9_-]{32,}"#, options: .regularExpression) else { return nil }
        return URL(string: String(text[found]))
    }
}

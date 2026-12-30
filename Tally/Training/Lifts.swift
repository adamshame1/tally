import Foundation

/// A weight training session with its sets, imported from Hevy.
struct Lift: Codable, Hashable, Identifiable {
    struct Exercise: Codable, Hashable {
        var name: String
        var sets: [LiftSet]
    }

    struct LiftSet: Codable, Hashable {
        /// Hevy's own word: normal, warmup, dropset or failure.
        var type: String
        var kg: Double?
        var reps: Int?
        var km: Double?
        var seconds: Double?

        var volume: Double { (kg ?? 0) * Double(reps ?? 0) }
        var isWarmup: Bool { type == "warmup" }
    }

    var title: String
    var start: Date
    var end: Date
    var exercises: [Exercise]

    var id: Date { start }
    var seconds: Double { max(0, end.timeIntervalSince(start)) }
    /// Counts warm-up sets, as Hevy does.
    var volume: Double { exercises.reduce(0) { $0 + $1.sets.reduce(0) { $0 + $1.volume } } }
}

/// How one exercise went in one session.
struct ExercisePoint: Identifiable, Hashable {
    let day: Date
    /// Heaviest set, leaving out warm-ups. nil for exercises without weights.
    let kg: Double?
    let reps: Int
    var id: Date { day }
}

enum LiftMath {
    /// Adds `new` to `old`. A session with the same start replaces the old copy, so edits made in Hevy come through.
    static func merged(_ old: [Lift], with new: [Lift]) -> [Lift] {
        var byStart = Dictionary(old.map { ($0.start, $0) }, uniquingKeysWith: { _, b in b })
        for lift in new { byStart[lift.start] = lift }
        return byStart.values.sorted { $0.start < $1.start }
    }

    /// Every session of an exercise, oldest first.
    static func history(of name: String, in lifts: [Lift]) -> [ExercisePoint] {
        lifts.sorted { $0.start < $1.start }.compactMap { lift in
            let sets = lift.exercises.filter { $0.name == name }.flatMap(\.sets).filter { !$0.isWarmup && ($0.reps ?? 0) > 0 }
            guard let best = sets.max(by: { ($0.kg ?? 0, $0.reps ?? 0) < ($1.kg ?? 0, $1.reps ?? 0) }) else { return nil }
            return ExercisePoint(day: lift.start, kg: best.kg.flatMap { $0 > 0 ? $0 : nil }, reps: best.reps ?? 0)
        }
    }

    /// For each session, the exercises done heavier than ever before. The first time doesn't count.
    static func bests(in lifts: [Lift]) -> [Date: Set<String>] {
        var heaviest: [String: Double] = [:]
        var out: [Date: Set<String>] = [:]
        for lift in lifts.sorted(by: { $0.start < $1.start }) {
            for name in Set(lift.exercises.map(\.name)) {
                guard let kg = history(of: name, in: [lift]).first?.kg else { continue }
                if let before = heaviest[name], kg > before { out[lift.start, default: []].insert(name) }
                heaviest[name] = max(heaviest[name] ?? 0, kg)
            }
        }
        return out
    }

    /// Exercise names, the ones done most often first.
    static func names(in lifts: [Lift]) -> [String] {
        var counts: [String: Int] = [:]
        for lift in lifts { for name in Set(lift.exercises.map(\.name)) { counts[name, default: 0] += 1 } }
        return counts.keys.sorted { (counts[$1]!, $0) < (counts[$0]!, $1) }
    }

    /// An exercise with weights, from its first session to its heaviest.
    struct Gain: Identifiable {
        let name: String
        let points: [ExercisePoint]
        let first: Double
        let best: Double
        var added: Double { best - first }
        var id: String { name }
    }

    /// Exercises done with weights in at least two sessions, the ones done most often first.
    static func gains(in lifts: [Lift]) -> [Gain] {
        names(in: lifts).compactMap { name in
            let points = history(of: name, in: lifts).filter { $0.kg != nil }
            guard points.count > 1, let first = points.first?.kg, let best = points.compactMap(\.kg).max() else { return nil }
            return Gain(name: name, points: points, first: first, best: best)
        }
    }

    /// Sessions under the day they started, newest first. `limit` keeps only that many sessions.
    static func days(_ lifts: [Lift], limit: Int? = nil, calendar: Calendar = .current) -> [TrainingMath.Group<[Lift]>] {
        let newest = lifts.sorted { $0.start > $1.start }.prefix(limit ?? lifts.count)
        return Dictionary(grouping: newest) { calendar.startOfDay(for: $0.start) }
            .map { TrainingMath.Group(start: $0.key, value: $0.value) }
            .sorted { $0.start > $1.start }
    }

    /// Gym sessions in Health that have no imported sets yet.
    static func missing(_ sessions: [TrainingSession], from lifts: [Lift]) -> [TrainingSession] {
        sessions.filter { s in
            s.origin == .hevy && !lifts.contains { EnergyMath.overlap($0.start, $0.end, s.start, s.end) > min($0.seconds, s.end.timeIntervalSince(s.start)) / 2 }
        }
    }
}

/// Reads the file from Hevy's Export Workouts.
enum HevyFile {
    static let steps = """
        In Hevy: Profile > Settings > Export & Import Data > Export Data > Export Workouts, and save the file to Files. \
        Then tap Import. The first time, show the app which folder you save it in. After that it finds the newest file by itself.
        """

    /// The newest export in a folder. Files adds a number when the name is taken, as in "workout_data 2.csv".
    static func newest(_ files: [(name: String, saved: Date)]) -> String? {
        files.filter { $0.name.lowercased().hasPrefix("workout") && $0.name.lowercased().hasSuffix(".csv") }
            .max { ($0.saved, $0.name) < ($1.saved, $1.name) }?.name
    }

    enum Problem: LocalizedError {
        case notHevy, unreadableDates
        var errorDescription: String? {
            switch self {
            case .notHevy: return "That isn't a Hevy workout export. In Hevy, choose Export Workouts, not Export Measurements."
            case .unreadableDates: return "The dates in that file couldn't be read, so nothing was imported."
            }
        }
    }

    static func lifts(from data: Data, timeZone: TimeZone = .current) throws -> [Lift] {
        guard let text = String(data: data, encoding: .utf8) else { throw Problem.notHevy }
        var rows = table(text)
        guard !rows.isEmpty else { throw Problem.notHevy }
        let header = rows.removeFirst().map { $0.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }
        let columns = Dictionary(header.enumerated().map { ($1, $0) }, uniquingKeysWith: { a, _ in a })
        guard ["title", "start_time", "end_time", "exercise_title", "set_index"].allSatisfy({ columns[$0] != nil }) else { throw Problem.notHevy }

        let parse = dateParser(timeZone)
        var byStart: [Date: Lift] = [:]
        // The last row's exercise and set number in each session, to tell when a new exercise begins.
        var last: [Date: (name: String, index: Int)] = [:]
        for row in rows {
            func field(_ name: String) -> String {
                guard let i = columns[name], i < row.count else { return "" }
                return row[i].trimmingCharacters(in: .whitespacesAndNewlines)
            }
            func number(_ name: String) -> Double? { Double(field(name)) }
            guard row.count > 1 else { continue }
            guard let start = parse(field("start_time")), let end = parse(field("end_time")) else { throw Problem.unreadableDates }
            let name = field("exercise_title"), index = Int(field("set_index")) ?? 0
            let set = Lift.LiftSet(
                type: field("set_type").isEmpty ? "normal" : field("set_type").lowercased(),
                kg: number("weight_kg") ?? number("weight_lbs").map { $0 * 0.45359237 },
                reps: number("reps").flatMap { Int(exactly: $0.rounded()) },
                km: number("distance_km") ?? number("distance_miles").map { $0 * 1.609344 },
                seconds: number("duration_seconds").flatMap { $0 > 0 ? $0 : nil }
            )
            var lift = byStart[start] ?? Lift(title: field("title"), start: start, end: end, exercises: [])
            if let before = last[start], before.name == name, index > before.index {
                lift.exercises[lift.exercises.count - 1].sets.append(set)
            } else {
                lift.exercises.append(.init(name: name, sets: [set]))
            }
            last[start] = (name, index)
            byStart[start] = lift
        }
        return byStart.values.sorted { $0.start < $1.start }
    }

    /// Hevy writes dates in a few ways, depending on the phone.
    private static func dateParser(_ zone: TimeZone) -> (String) -> Date? {
        let formats = ["d MMM yyyy, HH:mm", "d MMM yyyy, h:mm a", "MMM d, yyyy, h:mm a", "MMM d, yyyy, HH:mm",
                       "yyyy-MM-dd HH:mm:ss", "yyyy-MM-dd'T'HH:mm:ss"].map { format in
            let f = DateFormatter()
            f.locale = Locale(identifier: "en_US_POSIX")
            f.timeZone = zone
            f.dateFormat = format
            return f
        }
        let iso = ISO8601DateFormatter(), isoFraction = ISO8601DateFormatter()
        isoFraction.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return { raw in
            // Newer iPhones put a narrow space before AM and PM.
            let text = raw.replacingOccurrences(of: "\u{202F}", with: " ").replacingOccurrences(of: "\u{A0}", with: " ")
                .replacingOccurrences(of: "Sept ", with: "Sep ")
            for f in formats { if let date = f.date(from: text) { return date } }
            return iso.date(from: text) ?? isoFraction.date(from: text)
        }
    }

    /// Splits CSV text. Quoted fields can hold commas, quotes and new lines.
    static func table(_ text: String) -> [[String]] {
        var rows: [[String]] = [], row: [String] = [], field = "", quoted = false
        // Scalars, because Swift treats a Windows line ending as one character.
        var rest = text.unicodeScalars[...]
        if rest.first == "\u{FEFF}" { rest.removeFirst() }
        while let c = rest.popFirst() {
            if quoted {
                if c != "\"" { field.unicodeScalars.append(c) }
                else if rest.first == "\"" { field.append("\""); rest.removeFirst() }
                else { quoted = false }
            } else if c == "\"" { quoted = true }
            else if c == "," { row.append(field); field = "" }
            else if c == "\n" { row.append(field); rows.append(row); row = []; field = "" }
            else if c != "\r" { field.unicodeScalars.append(c) }
        }
        if !field.isEmpty || !row.isEmpty { row.append(field); rows.append(row) }
        return rows.filter { $0 != [""] }
    }
}

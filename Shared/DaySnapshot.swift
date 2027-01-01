import Foundation

/// What the app hands to the widget. The food log itself stays in the app.
struct DaySnapshot: Codable, Equatable {
    var day: Date
    var eaten = 0.0
    var active = 0.0
    var steps = 0
    var stepGoal = Prefs.defaultStepGoal
    var profile = Profile()
    /// Calories to eat per day, when a goal weight is set.
    var target: Double?
    /// The companion's name. Nil in data saved by earlier versions.
    var companionName: String?
    /// Nutrients eaten. Nil in data saved by earlier versions.
    var macros: Macros?

    /// The same settings with the day's numbers cleared if `date` is on a later day.
    func rolled(to date: Date, calendar: Calendar = .current) -> DaySnapshot {
        guard !calendar.isDate(day, inSameDayAs: date) else { return self }
        var next = self
        next.day = calendar.startOfDay(for: date)
        next.eaten = 0
        next.macros = nil
        next.active = 0
        next.steps = 0
        return next
    }

    /// Resting calories up to `date`, plus movement and workouts.
    func burned(at date: Date, calendar: Calendar = .current) -> Double {
        let resting = calendar.dateInterval(of: .day, for: day).flatMap { profile.resting(on: $0, now: date) }
        return (resting ?? 0) + active
    }

    var home: Home { Home.reached(with: steps, goal: stepGoal) }
    var mood: Mood { Mood(steps: steps, goal: stepGoal) }
}

/// Setting names, saved on this phone only.
enum Prefs {
    static let appearance = "appearance"
    static let accent = "accent"
    static let stepGoal = "stepGoal"
    static let companionName = "companionName"

    static let defaultStepGoal = 8000
    static let defaultCompanionName = "Pip"
}

/// The small storage area the app and its widget both can open.
enum SharedStore {
    private static let key = "daySnapshot"

    /// "group." + the app's bundle identifier, matching both .entitlements files.
    static var defaults: UserDefaults? {
        var id = Bundle.main.bundleIdentifier ?? ""
        if id.hasSuffix(".widget") { id.removeLast(".widget".count) }
        return UserDefaults(suiteName: "group." + id)
    }

    static func save(_ snapshot: DaySnapshot) {
        defaults?.set(try? JSONEncoder().encode(snapshot), forKey: key)
    }

    static func load() -> DaySnapshot? {
        defaults?.data(forKey: key).flatMap { try? JSONDecoder().decode(DaySnapshot.self, from: $0) }
    }
}

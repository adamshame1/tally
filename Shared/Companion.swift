import Foundation

/// The snail's home. It starts each day in its shell and upgrades as that day's steps add up.
enum Home: Int, CaseIterable, Identifiable {
    case shell, tent, cottage, townhouse, lighthouse, castle, earth

    var id: Int { rawValue }

    /// Steps for the Earth, whatever the daily goal is.
    static let earthSteps = 20_000

    /// The share of the daily goal each home needs. Change these to make upgrades come sooner or later.
    private var share: Double {
        switch self {
        case .shell: return 0
        case .tent: return 0.2
        case .cottage: return 0.4
        case .townhouse: return 0.6
        case .lighthouse: return 0.8
        case .castle: return 1
        case .earth: return 1.25
        }
    }

    func stepsNeeded(goal: Int) -> Int {
        // The Earth always comes after the castle, so a goal of 20,000 or more moves it further.
        if self == .earth, goal < Self.earthSteps { return Self.earthSteps }
        return Int((share * Double(goal)).rounded())
    }

    /// 0...1 of the way along the trail. Equal lengths are equal steps up to the goal; the longer walk
    /// from there to the Earth gets as much room as one home, so every home is equally far from the next.
    static func distance(_ steps: Int, goal: Int) -> Double {
        let goal = max(goal, 1), castle = 5.0 / 6
        if steps <= goal { return max(0, Double(steps) / Double(goal)) * castle }
        let extra = Double(steps - goal) / Double(max(1, Home.earth.stepsNeeded(goal: goal) - goal))
        return castle + min(1, extra) * (1 - castle)
    }

    var name: String {
        switch self {
        case .shell: return "Shell"
        case .tent: return "Tent"
        case .cottage: return "Cottage"
        case .townhouse: return "Townhouse"
        case .lighthouse: return "Lighthouse"
        case .castle: return "Castle"
        case .earth: return "Earth"
        }
    }

    var next: Home? { Home(rawValue: rawValue + 1) }

    static func reached(with steps: Int, goal: Int) -> Home {
        allCases.last { steps >= $0.stepsNeeded(goal: goal) } ?? .shell
    }

    /// 0...1 of the way from this home to the next one.
    func progress(with steps: Int, goal: Int) -> Double {
        guard let next else { return 1 }
        let from = stepsNeeded(goal: goal)
        let span = Double(max(1, next.stepsNeeded(goal: goal) - from))
        return min(1, max(0, Double(steps - from) / span))
    }
}

/// How the snail looks today.
enum Mood: CaseIterable {
    case asleep, strolling, walking, celebrating

    init(steps: Int, goal: Int) {
        let share = Double(steps) / Double(max(goal, 1))
        if share >= 1 { self = .celebrating }
        else if share >= 0.5 { self = .walking }
        else if share >= 0.1 { self = .strolling }
        else { self = .asleep }
    }

    func line(name: String) -> String {
        switch self {
        case .asleep: return "\(name) is napping. A short walk will do it."
        case .strolling: return "\(name) is up and strolling."
        case .walking: return "\(name) is past halfway."
        case .celebrating: return "Goal reached. \(name) is celebrating."
        }
    }
}

enum Streak {
    /// Days in a row that reached the goal. Today counts once it's reached, and doesn't break the streak before that.
    static func days(steps: [Date: Int], goal: Int, today: Date, calendar: Calendar = .current) -> Int {
        var day = calendar.startOfDay(for: today)
        var count = 0
        if (steps[day] ?? 0) >= goal { count = 1 }
        while let before = calendar.date(byAdding: .day, value: -1, to: day) {
            day = calendar.startOfDay(for: before)
            guard (steps[day] ?? 0) >= goal else { break }
            count += 1
        }
        return count
    }
}

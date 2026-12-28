import Foundation

/// The muscle groups Hevy uses.
enum Muscle: String, CaseIterable, Identifiable {
    case abdominals, abductors, adductors, biceps, calves, chest, forearms, glutes, hamstrings, lats
    case lowerBack = "lower back", neck, quadriceps, shoulders, traps, triceps, upperBack = "upper back"

    var id: String { rawValue }
    var label: String { rawValue.prefix(1).uppercased() + rawValue.dropFirst() }

    var area: BodyArea {
        switch self {
        case .chest: return .chest
        case .abdominals: return .core
        case .shoulders, .neck: return .shoulders
        case .biceps, .triceps, .forearms: return .arms
        case .quadriceps, .hamstrings, .glutes, .calves, .abductors, .adductors: return .legs
        case .lats, .upperBack, .lowerBack, .traps: return .back
        }
    }
}

/// The corners of the muscle chart, clockwise from the top right.
enum BodyArea: String, CaseIterable, Identifiable {
    case chest = "Chest", core = "Core", shoulders = "Shoulders", arms = "Arms", legs = "Legs", back = "Back"
    var id: String { rawValue }
}

/// What an exercise trains. Hevy's file leaves this out, so it's worked out from the name.
struct Trained: Hashable {
    let main: Muscle
    let helpers: [Muscle]

    /// nil when the name says nothing about the muscle.
    init?(exercise name: String) {
        let text = " " + name.lowercased().map { $0.isLetter ? String($0) : " " }.joined()
            .split(separator: " ").joined(separator: " ") + " "
        guard let rule = Self.rules.first(where: { $0.words.contains { text.contains($0) } }) else { return nil }
        main = rule.main
        helpers = rule.helpers
    }

    private typealias Rule = (words: [String], main: Muscle, helpers: [Muscle])

    /// The first match wins, so narrow names come before broad ones. The groups follow Hevy's own exercise list.
    private static let rules: [Rule] = [
        (["wrist", "forearm", "farmer", "dead hang"], .forearms, []),
        (["neck"], .neck, []),
        (["adduct"], .adductors, []),
        (["abduct", "clamshell", "lateral band walk"], .abductors, []),
        (["calf", "calves"], .calves, []),
        // Legs
        (["leg curl", "hamstring curl", "nordic"], .hamstrings, [.calves]),
        (["leg extension", "sissy squat", "wall sit"], .quadriceps, []),
        (["single leg romanian deadlift dumbbell"], .hamstrings, [.glutes, .lowerBack]),
        (["romanian", "stiff leg", "straight leg deadlift"], .hamstrings, [.glutes, .lowerBack, .upperBack, .lats]),
        (["good morning", "glute ham"], .hamstrings, [.glutes, .lowerBack]),
        (["rack pull"], .upperBack, [.glutes, .hamstrings, .lowerBack, .lats, .traps]),
        (["deadlift"], .glutes, [.hamstrings, .quadriceps, .lowerBack, .upperBack, .lats, .traps]),
        (["single leg hip thrust"], .glutes, [.hamstrings, .quadriceps]),
        (["hip thrust", "glute bridge"], .glutes, [.hamstrings, .quadriceps, .adductors]),
        (["pull through", "kettlebell swing"], .glutes, [.hamstrings, .lowerBack]),
        (["glute", "donkey kick", "hip extension"], .glutes, [.hamstrings]),
        (["sumo squat", "goblet squat sumo"], .quadriceps, [.hamstrings, .glutes, .adductors]),
        (["squat", "leg press", "lunge", "step up"], .quadriceps, [.glutes, .hamstrings]),
        // Core
        (["back extension machine"], .lowerBack, []),
        (["back extension", "hyperextension", "superman"], .lowerBack, [.hamstrings, .glutes]),
        (["reverse plank"], .abdominals, [.triceps]),
        (["plank push"], .chest, [.shoulders, .triceps, .abdominals]),
        (["crunch", "plank", "sit up", "situp", "knee raise", "leg raise", "ab wheel", "ab scissors", "russian twist", "toes to bar",
          "hollow", "wood chop", "woodchop", "dead bug", "v up", "mountain climber", "pallof", "torso rotation", "side bend", " abs "], .abdominals, []),
        // Shoulders and traps
        (["upright row"], .shoulders, [.traps, .biceps]),
        (["shrug"], .traps, [.neck]),
        (["face pull"], .shoulders, [.biceps]),
        (["rear delt", "reverse fly"], .shoulders, [.upperBack]),
        (["lateral raise", "front raise", "external rotation", "internal rotation"], .shoulders, []),
        (["pike push"], .shoulders, [.triceps, .chest]),
        (["shoulder press", "overhead press", "military press", "arnold", "push press", "handstand"], .shoulders, [.triceps]),
        // Arms
        (["close grip bench", "close grip push", "diamond push"], .triceps, [.chest, .shoulders]),
        (["chest dip"], .chest, [.shoulders, .triceps]),
        (["dip "], .triceps, [.chest, .shoulders]),
        (["dips "], .triceps, [.chest, .shoulders]),
        (["tricep", "skullcrusher", "skull crusher", "jm press"], .triceps, []),
        (["hammer curl", "reverse curl", "reverse grip concentration", "waiter curl", "zottman"], .biceps, [.forearms]),
        (["curl", "bicep"], .biceps, []),
        // Back
        (["pullover machine"], .lats, [.upperBack, .chest, .triceps]),
        (["pullover"], .chest, [.lats, .triceps]),
        (["straight arm"], .lats, [.triceps]),
        (["reverse grip lat pulldown"], .lats, [.upperBack, .biceps]),
        (["pulldown", "pull down", "pull up", "pullup", "chin up", "chinup", "high row", "vertical traction", "muscle up"], .lats, [.upperBack, .biceps, .forearms]),
        (["row bar wide grip"], .upperBack, [.lats, .traps, .biceps, .forearms]),
        ([" row ", " rows "], .upperBack, [.lats, .biceps, .forearms]),
        // Chest
        (["fly", "flies", "pec deck", "crossover", "butterfly"], .chest, []),
        (["bench press", "chest press", "push up", "pushup", "floor press", "incline press", "decline press", "chest"], .chest, [.shoulders, .triceps]),
    ]
}

/// Totals over a stretch of days.
struct TrainingTotals: Equatable {
    var workouts = 0
    var seconds = 0.0
    var volume = 0.0
    var sets = 0
    var outings = 0
    var km = 0.0
}

enum MuscleMath {
    /// Sets for each muscle, counted as Hevy does: a whole one for the main muscle and half for each helper, warm-ups too.
    static func sets(in lifts: [Lift]) -> [Muscle: Double] {
        var out: [Muscle: Double] = [:]
        for exercise in lifts.flatMap(\.exercises) {
            guard let trained = Trained(exercise: exercise.name) else { continue }
            let count = Double(exercise.sets.count)
            out[trained.main, default: 0] += count
            for helper in trained.helpers { out[helper, default: 0] += count / 2 }
        }
        return out
    }

    static func areas(_ sets: [Muscle: Double]) -> [BodyArea: Double] {
        sets.reduce(into: [:]) { $0[$1.key.area, default: 0] += $1.value }
    }

    /// Exercises left out of the muscle counts because their names don't say what they train.
    static func unknown(in lifts: [Lift]) -> [String] {
        Set(lifts.flatMap(\.exercises).map(\.name)).filter { Trained(exercise: $0) == nil }.sorted()
    }

    /// The last `days` days, today included, and the same number of days before them.
    static func periods(days: Int, now: Date, calendar: Calendar = .current) -> (current: Range<Date>, previous: Range<Date>) {
        let today = calendar.startOfDay(for: now)
        func day(_ n: Int) -> Date { calendar.date(byAdding: .day, value: n, to: today) ?? today }
        return (day(1 - days)..<day(1), day(1 - 2 * days)..<day(1 - days))
    }

    static func totals(_ lifts: [Lift], _ sessions: [TrainingSession], in range: Range<Date>) -> TrainingTotals {
        var out = TrainingTotals()
        for lift in lifts where range.contains(lift.start) {
            out.workouts += 1
            out.seconds += lift.seconds
            out.volume += lift.volume
            out.sets += lift.exercises.reduce(0) { $0 + $1.sets.count }
        }
        for s in sessions where range.contains(s.start) && s.kind != .workouts {
            out.outings += 1
            out.km += s.km ?? 0
        }
        return out
    }
}

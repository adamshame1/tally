import Foundation

/// Reads the training log the way a coach would: which lifts have stopped improving, which muscles get too little,
/// and what to change next session. Plain rules worked out on the phone, so the same log always gives the same advice.
struct Coach {
    struct Tip: Identifiable, Equatable {
        let title: String
        let detail: String
        var id: String { title }
    }

    /// A lift with no new best for at least three weeks and three sessions.
    struct Stall: Identifiable, Equatable {
        enum Pattern { case falling, rare, long, light, steady }
        let name: String
        let weeks: Int
        let best: ExercisePoint
        let last: ExercisePoint
        let sessions: Int
        let daysBetween: Int
        let pattern: Pattern
        var id: String { name }
    }

    /// A muscle that got few or no sets lately.
    struct Gap: Identifiable, Equatable {
        let muscle: Muscle
        let setsPerWeek: Double
        /// nil when it was never trained.
        let daysSince: Int?
        let exercise: String
        var id: Muscle { muscle }
    }

    private(set) var stalls: [Stall] = []
    private(set) var gaps: [Gap] = []
    /// Lifts with a new best in the last three weeks, the newest first.
    private(set) var improving: [String] = []
    private(set) var tips: [Tip] = []
    /// Whether there are enough recent workouts to say which muscles are skipped.
    private(set) var knowsMuscles = false

    /// The muscles most programmes train directly. Small ones such as the neck and forearms are left out.
    static let watched: [Muscle] = [.chest, .lats, .upperBack, .shoulders, .biceps, .triceps, .quadriceps, .hamstrings, .glutes, .calves, .abdominals]
    /// Fewer weekly sets than this is little for a muscle to grow on.
    static let fewSets = 4.0

    init(lifts all: [Lift], now: Date, calendar: Calendar = .current) {
        let lifts = all.filter { $0.start <= now }.sorted { $0.start < $1.start }
        guard let newest = lifts.last, let oldest = lifts.first else { return }
        func days(_ from: Date, _ to: Date) -> Int {
            calendar.dateComponents([.day], from: calendar.startOfDay(for: from), to: calendar.startOfDay(for: to)).day ?? 0
        }
        func since(_ back: Int) -> Date { calendar.date(byAdding: .day, value: -back, to: calendar.startOfDay(for: now)) ?? now }
        let names = LiftMath.names(in: lifts)

        // Lifts. Older sessions than half a year don't count, so a best from long ago isn't held against you.
        var better: [(name: String, on: Date)] = [], ready: [(name: String, last: ExercisePoint)] = []
        // On an assisted machine more weight makes it easier, so its numbers can't be read this way.
        for name in names where !name.lowercased().contains("assisted") {
            let recent = lifts.filter { $0.start >= since(182) }
            let points = LiftMath.history(of: name, in: recent)
            guard points.count >= 4, let last = points.last, days(last.day, now) <= 28 else { continue }
            let weighted = last.kg != nil
            let used = points.filter { ($0.kg != nil) == weighted }
            let scores = Dictionary(recent.map { ($0.start, Self.score(name, in: $0)) }, uniquingKeysWith: { a, _ in a })
            var best = used[0], top = scores[best.day] ?? 0, heaviest = best.kg ?? 0, risen = false
            for point in used.dropFirst() {
                let score = scores[point.day] ?? 0
                if score > top * 1.005 || (point.kg ?? 0) > heaviest { best = point; risen = true }
                top = max(top, score)
                heaviest = max(heaviest, point.kg ?? 0)
            }
            let after = used.filter { $0.day > best.day }
            let stuck = days(best.day, last.day)
            if stuck >= 21, after.count >= 3 {
                let between = Int((Double(stuck) / Double(after.count)).rounded())
                let lately = after.suffix(2).compactMap { scores[$0.day] }
                let pattern: Stall.Pattern = lately.allSatisfy { $0 < top * 0.95 } ? .falling
                    : between > 9 ? .rare : stuck >= 56 ? .long : last.reps >= 12 ? .light : .steady
                stalls.append(Stall(name: name, weeks: stuck / 7, best: best, last: last, sessions: after.count, daysBetween: between, pattern: pattern))
            } else {
                if risen, days(best.day, now) <= 21 { better.append((name, best.day)) }
                if weighted, Self.allSetsAtTwelve(name, in: recent.last { $0.start == last.day }) { ready.append((name, last)) }
            }
        }
        stalls.sort { ($1.weeks, $0.name) < ($0.weeks, $1.name) }
        improving = better.sorted { ($1.on, $0.name) < ($0.on, $1.name) }.map(\.name)

        // Muscles over four weeks, or as long as the log goes back.
        let month = lifts.filter { $0.start >= since(27) }
        let weeks = min(4, Double(days(oldest.start, now) + 1) / 7)
        knowsMuscles = month.count >= 4 && weeks >= 2
        if knowsMuscles {
            let sets = Self.workingSets(month)
            gaps = Self.watched.compactMap { muscle in
                let perWeek = (sets[muscle] ?? 0) / weeks
                let last = lifts.last { (Self.workingSets([$0])[muscle] ?? 0) > 0 }
                let ago = last.map { days($0.start, now) }
                guard perWeek < Self.fewSets || (ago ?? .max) >= 14 else { return nil }
                let own = names.first { Trained(exercise: $0)?.main == muscle }
                return Gap(muscle: muscle, setsPerWeek: perWeek, daysSince: ago, exercise: own ?? Self.example(muscle))
            }
            .sorted { ($0.setsPerWeek, -($0.daysSince ?? .max / 2)) < ($1.setsPerWeek, -($1.daysSince ?? .max / 2)) }
        }

        // What to change, the most useful first and few enough to do.
        let away = days(newest.start, now)
        if away >= 14 {
            tips.append(Tip(title: "Ease back in", detail: "Your last imported workout was \(away) days ago. Use about 10% less weight for the first session, then go back to normal."))
        } else {
            tips += stalls.prefix(2).map { Tip(title: $0.name, detail: Self.advice($0, names: names)) }
        }
        tips += gaps.prefix(2).map {
            Tip(title: "Train \($0.muscle.rawValue)", detail: "Add 3 sets of \($0.exercise), and do them early in the session while you're fresh.")
        }
        if away < 14, tips.count < 4, let next = ready.first {
            tips.append(Tip(title: next.name, detail: "You got 12 or more reps on every set. Go up to about \(Self.kg(Self.heavier(next.last.kg ?? 0))) and aim for 8."))
        }
    }

    /// What to change for a stalled lift.
    private static func advice(_ stall: Stall, names: [String]) -> String {
        guard let weight = stall.last.kg else {
            if stall.pattern == .falling { return "Your reps are dropping, which can mean you're tired. Do one set fewer next time, then build back up." }
            return stall.last.reps >= 12 ? "You can do \(stall.last.reps) reps, so make it harder: add a little weight or slow each rep down."
                : "Stay at \(stall.last.reps) reps on the first set, but add one extra set. Next time, try for \(stall.last.reps + 1)."
        }
        switch stall.pattern {
        case .falling:
            return "You're lifting less than at your best, which can mean you're tired. Do one easier session at about \(kg(rounded(weight * 0.9))), then build back up."
        case .rare:
            return "You do this about every \(stall.daysBetween) days. Try to fit it in once a week, and stay at \(kg(weight)) until your reps go up."
        case .long:
            let main = Trained(exercise: stall.name)?.main
            let other = main.flatMap { m in names.first { $0 != stall.name && Trained(exercise: $0)?.main == m } }
            return "It has been stuck for a long time, so swap it for 4 to 6 weeks\(other.map { ", for example with \($0)" } ?? " with a similar exercise"). Then come back to it."
        case .light:
            return "You already get \(stall.last.reps) reps. Go up to about \(kg(heavier(weight))) and aim for 8."
        case .steady:
            return "Stay at \(kg(weight)) and aim for \(stall.last.reps + 1) reps on your best set. Add weight once you reach 12."
        }
    }

    /// The best set as the weight you could lift once (Epley), so an extra rep counts as progress. Reps when there's no weight.
    private static func score(_ name: String, in lift: Lift) -> Double {
        let sets = working(name, in: lift)
        let lifted = sets.compactMap { s in s.kg.flatMap { $0 > 0 ? $0 * (1 + Double(s.reps ?? 0) / 30) : nil } }.max()
        return lifted ?? Double(sets.compactMap(\.reps).max() ?? 0)
    }

    private static func working(_ name: String, in lift: Lift) -> [Lift.LiftSet] {
        lift.exercises.filter { $0.name == name }.flatMap(\.sets).filter { !$0.isWarmup && ($0.reps ?? 0) > 0 }
    }

    private static func allSetsAtTwelve(_ name: String, in lift: Lift?) -> Bool {
        guard let lift else { return false }
        let sets = working(name, in: lift)
        return sets.count >= 2 && Set(sets.map(\.kg)).count == 1 && sets.allSatisfy { ($0.reps ?? 0) >= 12 }
    }

    /// Sets for each muscle without warm-ups.
    private static func workingSets(_ lifts: [Lift]) -> [Muscle: Double] {
        MuscleMath.sets(in: lifts.map { lift in
            var out = lift
            for i in out.exercises.indices { out.exercises[i].sets.removeAll(where: \.isWarmup) }
            return out
        })
    }

    private static func heavier(_ kg: Double) -> Double { kg < 20 ? kg + 1 : kg + 2.5 }
    private static func rounded(_ kg: Double) -> Double { kg < 20 ? max(1, kg.rounded()) : (kg / 2.5).rounded() * 2.5 }
    private static func kg(_ value: Double) -> String { "\(value.formatted(.number.precision(.fractionLength(0...1)))) kg" }

    /// For a muscle that none of your exercises train directly.
    private static func example(_ muscle: Muscle) -> String {
        switch muscle {
        case .chest: return "Chest Press (Machine)"
        case .lats: return "Lat Pulldown (Cable)"
        case .upperBack: return "Seated Row (Machine)"
        case .shoulders: return "Shoulder Press (Dumbbell)"
        case .biceps: return "Bicep Curl (Dumbbell)"
        case .triceps: return "Triceps Pushdown"
        case .quadriceps: return "Leg Press (Machine)"
        case .hamstrings: return "Seated Leg Curl (Machine)"
        case .glutes: return "Hip Thrust (Barbell)"
        case .calves: return "Standing Calf Raise (Machine)"
        default: return "Cable Crunch"
        }
    }
}

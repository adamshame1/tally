import Foundation

/// The app a workout came from.
enum WorkoutOrigin: Hashable {
    case hevy, strava, apple, other(String)

    init(bundleID: String, sourceName: String) {
        let id = bundleID.lowercased(), name = sourceName.lowercased()
        if id.contains("hevy") || name == "hevy" { self = .hevy }
        else if id.contains("strava") || name == "strava" { self = .strava }
        else if id.hasPrefix("com.apple.") { self = .apple }
        else { self = .other(sourceName) }
    }

    var label: String {
        switch self {
        case .hevy: return "Hevy"
        case .strava: return "Strava"
        case .apple: return "Apple Fitness"
        case .other(let name): return name
        }
    }

    /// Lower wins when two apps logged the same session.
    fileprivate var rank: Int {
        switch self {
        case .hevy: return 0
        case .strava: return 1
        case .apple: return 2
        case .other: return 3
        }
    }
}

/// The three groups burned calories are shown in.
enum ActivityKind: CaseIterable, Identifiable {
    case workouts, running, walking

    var id: Self { self }
    var label: String {
        switch self {
        case .workouts: return "Workouts"
        case .running: return "Running"
        case .walking: return "Walking"
        }
    }
}

struct WorkoutRecord: Identifiable, Hashable {
    let id: UUID
    let name: String
    let origin: WorkoutOrigin
    let start: Date
    let end: Date
    /// nil when the app saved the workout without any calories.
    let kcal: Double?
    var kind = ActivityKind.workouts

    var duration: TimeInterval { end.timeIntervalSince(start) }
}

struct EnergySample {
    let bundleID: String
    let start: Date
    let end: Date
    let kcal: Double

    /// Energy recorded by the iPhone itself (or an Apple Watch), not by another app.
    var isFromAppleDevice: Bool { bundleID.lowercased().hasPrefix("com.apple.health") }
}

struct DayBurn: Equatable {
    var movement: Double = 0
    var workouts: [WorkoutRecord] = []

    var workoutKcal: Double { workouts.reduce(0) { $0 + ($1.kcal ?? 0) } }
    var active: Double { movement + workoutKcal }

    /// The three kinds add up to `active`. Movement outside workouts counts as
    /// walking, since that's nearly all an iPhone in a pocket picks up.
    func kcal(_ kind: ActivityKind) -> Double {
        workouts.reduce(kind == .walking ? movement : 0) { $0 + ($1.kind == kind ? $1.kcal ?? 0 : 0) }
    }
}

enum EnergyMath {
    static func overlap(_ aStart: Date, _ aEnd: Date, _ bStart: Date, _ bEnd: Date) -> TimeInterval {
        max(0, min(aEnd, bEnd).timeIntervalSince(max(aStart, bStart)))
    }

    /// Drops the second copy when two apps saved the same session, i.e. when they
    /// share more than half of the shorter one's time. A copy with calories beats
    /// one without; after that Hevy, Strava, Apple, then anything else.
    static func uniqueWorkouts(_ all: [WorkoutRecord]) -> [WorkoutRecord] {
        let ranked = all.sorted {
            let a = ($0.kcal ?? 0) > 0, b = ($1.kcal ?? 0) > 0
            if a != b { return a }
            if $0.origin.rank != $1.origin.rank { return $0.origin.rank < $1.origin.rank }
            return $0.start < $1.start
        }
        var kept: [WorkoutRecord] = []
        for w in ranked {
            let duplicate = kept.contains { k in
                let shorter = min(k.duration, w.duration)
                return shorter > 0 && overlap(k.start, k.end, w.start, w.end) > shorter / 2
            }
            if !duplicate { kept.append(w) }
        }
        return kept.sorted { $0.start < $1.start }
    }

    /// Energy the phone picked up during `day`, leaving out time already covered by
    /// a workout that has its own calories. `workouts` must already be unique.
    /// With several Apple devices, only the one with the highest total is used.
    static func movement(samples: [EnergySample], workouts: [WorkoutRecord], day: DateInterval) -> Double {
        let busy = merged(workouts.filter { ($0.kcal ?? 0) > 0 }.map { ($0.start, $0.end) })
        var bySource: [String: Double] = [:]
        for s in samples where s.isFromAppleDevice {
            let length = s.end.timeIntervalSince(s.start)
            if length <= 0 {
                guard s.start >= day.start, s.start < day.end,
                      !busy.contains(where: { s.start >= $0.0 && s.start < $0.1 }) else { continue }
                bySource[s.bundleID, default: 0] += s.kcal
                continue
            }
            let from = max(s.start, day.start), to = min(s.end, day.end)
            guard to > from else { continue }
            let covered = busy.reduce(0) { $0 + overlap(from, to, $1.0, $1.1) }
            bySource[s.bundleID, default: 0] += s.kcal * max(0, to.timeIntervalSince(from) - covered) / length
        }
        return bySource.values.max() ?? 0
    }

    static func burn(on day: DateInterval, samples: [EnergySample], workouts: [WorkoutRecord]) -> DayBurn {
        let unique = uniqueWorkouts(workouts)
        return DayBurn(
            movement: movement(samples: samples, workouts: unique, day: day),
            workouts: unique.filter { $0.start >= day.start && $0.start < day.end }
        )
    }

    private static func merged(_ spans: [(Date, Date)]) -> [(Date, Date)] {
        var out: [(Date, Date)] = []
        for s in spans.sorted(by: { $0.0 < $1.0 }) {
            if let last = out.last, s.0 <= last.1 {
                out[out.count - 1].1 = max(last.1, s.1)
            } else {
                out.append(s)
            }
        }
        return out
    }
}

/// Body details used to estimate resting calories, which an iPhone can't measure.
struct Profile: Codable, Equatable {
    enum Sex: String, Codable, CaseIterable, Identifiable {
        case male, female
        var id: String { rawValue }
    }
    var sex: Sex?
    var birthYear: Int?
    var heightCm: Double?
    var weightKg: Double?
    var goalKg: Double?
    var weeklyLossKg: Double?
    /// Typed calories per day. Used in place of the weight goal's.
    var kcalGoal: Double?
    /// Grams per day. Sugar is a limit.
    var nutritionGoal: Macros?

    /// Mifflin-St Jeor resting energy for a full day. nil until every detail is filled in and plausible.
    func restingPerDay(year: Int) -> Double? {
        guard let sex, let birthYear, let heightCm, let weightKg, heightCm > 0, weightKg > 0 else { return nil }
        let age = year - birthYear
        guard (10...120).contains(age) else { return nil }
        let base = 10 * weightKg + 6.25 * heightCm - 5 * Double(age)
        return max(0, base + (sex == .male ? 5 : -161))
    }

    /// The share of the day's resting energy used by `now`: all of it for a past day.
    func resting(on day: DateInterval, now: Date) -> Double? {
        let year = Calendar.current.component(.year, from: day.start)
        guard let full = restingPerDay(year: year) else { return nil }
        let share = now.timeIntervalSince(day.start) / day.duration
        return full * min(1, max(0, share))
    }
}

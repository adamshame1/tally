import Foundation

// Checks reading Hevy's export, progress and weekly totals. All workouts here are made up.
@main
struct Training {
    static func main() throws {
        func check(_ ok: Bool, _ what: String) { if !ok { print("FAILED: \(what)"); exit(1) } }
        let head = "\"title\",\"start_time\",\"end_time\",\"description\",\"exercise_title\",\"superset_id\",\"exercise_notes\",\"set_index\",\"set_type\",\"weight_kg\",\"reps\",\"distance_km\",\"duration_seconds\",\"rpe\""
        let utc = TimeZone(identifier: "UTC")!
        let lines: [String] = [head,
            "\"Push, \"\"A\"\"\",\"22 Dec 2025, 18:00\",\"22 Dec 2025, 19:18\",\"two\nlines\",\"Row\",,\"\",0,\"warmup\",50,8,,,",
            "\"Push, \"\"A\"\"\",\"22 Dec 2025, 18:00\",\"22 Dec 2025, 19:18\",\"\",\"Row\",,\"\",1,\"normal\",64.5,8,,,8.5",
            "\"Push, \"\"A\"\"\",\"22 Dec 2025, 18:00\",\"22 Dec 2025, 19:18\",\"\",\"Plank\",,\"\",0,\"normal\",,,,60,",
            "\"Push, \"\"A\"\"\",\"22 Dec 2025, 18:00\",\"22 Dec 2025, 19:18\",\"\",\"Row\",,\"\",0,\"normal\",60,8,,,",
            "\"Early\",\"2 Dec 2025, 07:05\",\"2 Dec 2025, 08:00\",\"\",\"Row\",,\"\",0,\"normal\",55,10,,,",
        ]
        let csv: String = "\u{FEFF}" + lines.joined(separator: "\r\n") + "\r\n"
        let lifts = try HevyFile.lifts(from: Data(csv.utf8), timeZone: utc)
        check(lifts.map(\.title) == ["Early", "Push, \"A\""], "sessions, oldest first")
        let push = lifts[1]
        check(push.exercises.map(\.name) == ["Row", "Plank", "Row"] && push.exercises[0].sets.count == 2, "exercises in order")
        check(push.volume == 1396, "volume counts warm-ups, as Hevy does")
        check(push.seconds == 78 * 60 && push.start == ISO8601DateFormatter().date(from: "2025-12-22T18:00:00Z"), "dates")
        check(push.exercises[1].sets[0].seconds == 60 && push.exercises[1].sets[0].kg == nil, "timed sets")

        // The other ways Hevy writes dates.
        func start(_ text: String) throws -> Date? {
            try HevyFile.lifts(from: Data("\(head)\n\"A\",\"\(text)\",\"\(text)\",\"\",\"Row\",,\"\",0,\"normal\",20,12,,,".utf8), timeZone: utc).first?.start
        }
        let noon = ISO8601DateFormatter().date(from: "2025-12-27T12:04:00Z")
        for text in ["27 Dec 2025, 12:04", "Dec 27, 2025, 12:04 PM", "Dec 27, 2025, 12:04\u{202F}PM", "2025-12-27 12:04:00", "2025-12-27T12:04:00Z", "2025-12-27T12:04:00.000Z", "27 Dec 2025, 12:04 PM"] {
            let got = try start(text)
            check(got == noon, "date \(text)")
        }
        let evening = try start("Dec 27, 2025, 1:25 PM")
        check(evening == noon?.addingTimeInterval(81 * 60), "PM")

        let pounds = try HevyFile.lifts(from: Data("title,start_time,end_time,exercise_title,set_index,set_type,weight_lbs,reps\nA,\"2 Dec 2025, 07:05\",\"2 Dec 2025, 08:00\",Row,0,normal,100,5\n".utf8), timeZone: utc)
        check(abs(pounds[0].volume - 226.8) < 0.1, "pounds")
        for bad in ["", "date,weight_kg\n1,2\n", "%PDF"] {
            do { _ = try HevyFile.lifts(from: Data(bad.utf8)); check(false, "accepted \(bad)") } catch is HevyFile.Problem {}
        }
        do { _ = try start("yesterday"); check(false, "accepted a bad date") } catch HevyFile.Problem.unreadableDates {}

        // Importing again adds nothing twice, keeps what's gone from Hevy, and takes edits.
        check(LiftMath.merged(lifts, with: lifts) == lifts, "same file twice")
        var edited = push; edited.title = "Renamed"
        check(LiftMath.merged(lifts, with: [edited]).map(\.title) == ["Early", "Renamed"], "edits")

        let row = LiftMath.history(of: "Row", in: lifts)
        check(row.map(\.kg) == [55, 64.5] && row.map(\.reps) == [10, 8], "heaviest set each time")
        check(LiftMath.bests(in: lifts) == [push.start: ["Row"]], "new best, but not the first time")
        check(LiftMath.names(in: lifts) == ["Row", "Plank"], "most often first")

        let gains = LiftMath.gains(in: lifts)
        check(gains.map(\.name) == ["Row"] && gains[0].first == 55 && gains[0].best == 64.5 && gains[0].added == 9.5, "weight added")

        let day = { Date(timeIntervalSince1970: $0) }
        check(HevyFile.newest([("workout_data.csv", day(1)), ("workout_data 2.csv", day(3)), ("Workouts.CSV", day(2)), ("measurement_data.csv", day(9)), ("workout.pdf", day(8))]) == "workout_data 2.csv", "newest export")
        check(HevyFile.newest([("notes.csv", day(1))]) == nil, "no export in the folder")

        func session(_ from: Date, _ origin: WorkoutOrigin) -> TrainingSession {
            TrainingSession(id: UUID(), name: "", kind: .walking, origin: origin, start: from, end: from.addingTimeInterval(1280), seconds: 1280, kcal: nil)
        }
        let imported = session(push.start.addingTimeInterval(36), .hevy), new = session(push.start.addingTimeInterval(90_000), .hevy)
        check(LiftMath.missing([imported, new, session(new.start, .strava)], from: lifts) == [new], "sessions not imported yet")
        check(TrainingMath.timeText(1280) == "21m 20s" && TrainingMath.timeText(4680) == "1h 18m", "time")
        let weeks = TrainingMath.weeks(lifts, count: 4, now: push.start) { $0.start }
        check(weeks.count == 4 && weeks.last?.value == [push] && weeks.map(\.value.count).reduce(0, +) == 2, "weeks")

        // One heading per day, newest first, with two workouts on the same day together.
        var second = push; second.start = push.start.addingTimeInterval(7200); second.title = "Later"
        var inUTC = Calendar(identifier: .gregorian); inUTC.timeZone = utc
        let days = LiftMath.days(lifts + [second], calendar: inUTC)
        check(days.map { $0.value.map(\.title) } == [["Later", "Push, \"A\""], ["Early"]], "workouts by day")
        check(LiftMath.days(lifts + [second], limit: 1, calendar: inUTC).map { $0.value.map(\.title) } == [["Later"]], "newest workout only")

        // Muscles, against the groups Hevy gives these exercises.
        let muscles: [(String, Muscle, [Muscle])] = [
            ("Bulgarian Split Squat (Dumbbell)", .quadriceps, [.glutes, .hamstrings]),
            ("Seated Row (Machine)", .upperBack, [.lats, .biceps, .forearms]),
            ("Iso-Lateral Row (Machine)", .upperBack, [.lats, .biceps, .forearms]),
            ("Iso-Lateral High Row (Machine)", .lats, [.upperBack, .biceps, .forearms]),
            ("Iso-Lateral Chest Press (Machine)", .chest, [.shoulders, .triceps]),
            ("Lateral Raise (Cable)", .shoulders, []),
            ("Single Arm Lateral Raise (Cable)", .shoulders, []),
            ("Knee Raise Parallel Bars", .abdominals, []),
            ("Leg Raise Parallel Bars", .abdominals, []),
            ("Chest Fly (Machine)", .chest, []),
            ("Incline Chest Fly (Dumbbell)", .chest, []),
            ("Bicep Curl (Cable)", .biceps, []),
            ("Behind the Back Curl (Cable)", .biceps, []),
            ("Triceps Kickback (Cable)", .triceps, []),
            ("Overhead Triceps Extension (Cable)", .triceps, []),
            ("Triceps Pushdown", .triceps, []),
            ("Triceps Pressdown", .triceps, []),
            ("Skullcrusher (Dumbbell)", .triceps, []),
            ("Chest Press (Machine)", .chest, [.shoulders, .triceps]),
            ("Incline Bench Press (Smith Machine)", .chest, [.shoulders, .triceps]),
            ("Hip Adduction (Machine)", .adductors, []),
            ("Hip Abduction (Machine)", .abductors, []),
            ("Vertical Traction (Machine)", .lats, [.upperBack, .biceps, .forearms]),
            ("Romanian Deadlift (Dumbbell)", .hamstrings, [.glutes, .lowerBack, .upperBack, .lats]),
            ("Single Leg Romanian Deadlift (Dumbbell)", .hamstrings, [.glutes, .lowerBack]),
            ("Single Leg Romanian Deadlift (Barbell)", .hamstrings, [.glutes, .lowerBack, .upperBack, .lats]),
            ("Deadlift (Barbell)", .glutes, [.hamstrings, .quadriceps, .lowerBack, .upperBack, .lats, .traps]),
            ("Rack Pull", .upperBack, [.glutes, .hamstrings, .lowerBack, .lats, .traps]),
            ("Rear Delt Reverse Fly (Machine)", .shoulders, [.upperBack]),
            ("Shoulder Press (Machine Plates)", .shoulders, [.triceps]),
            ("Leg Extension (Machine)", .quadriceps, []),
            ("Cable Crunch", .abdominals, []),
            ("Bicycle Crunch Raised Legs", .abdominals, []),
            ("Plank", .abdominals, []),
            ("Reverse Plank", .abdominals, [.triceps]),
            ("Plank Pushup", .chest, [.shoulders, .triceps, .abdominals]),
            ("Lat Pulldown - Close Grip (Cable)", .lats, [.upperBack, .biceps, .forearms]),
            ("Reverse Grip Lat Pulldown (Cable)", .lats, [.upperBack, .biceps]),
            ("Straight Arm Lat Pulldown (Cable)", .lats, [.triceps]),
            ("Pullover (Machine)", .lats, [.upperBack, .chest, .triceps]),
            ("Cable Pull Through", .glutes, [.hamstrings, .lowerBack]),
            ("Leg Press Horizontal (Machine)", .quadriceps, [.glutes, .hamstrings]),
            ("Hammer Curl (Dumbbell)", .biceps, [.forearms]),
            ("Reverse Curl (Dumbbell)", .biceps, [.forearms]),
            ("Preacher Curl (Barbell)", .biceps, []),
            ("Seated Cable Row - Bar Wide Grip", .upperBack, [.lats, .traps, .biceps, .forearms]),
            ("Seated Cable Row - V Grip (Cable)", .upperBack, [.lats, .biceps, .forearms]),
            ("Hip Thrust (Barbell)", .glutes, [.hamstrings, .quadriceps, .adductors]),
            ("Single Leg Hip Thrust (Dumbbell)", .glutes, [.hamstrings, .quadriceps]),
            ("Behind the Back Wrist Curl (Barbell)", .forearms, []),
            ("Reverse Wrist Curl (Dumbbell)", .forearms, []),
            ("Seated Leg Curl (Machine)", .hamstrings, [.calves]),
            ("Single Leg Standing Calf Raise (Machine)", .calves, []),
            ("Calf Extension (Machine)", .calves, []),
            ("Face Pull", .shoulders, [.biceps]),
            ("Hack Squat (Machine)", .quadriceps, [.glutes, .hamstrings]),
            ("Sumo Squat (Barbell)", .quadriceps, [.hamstrings, .glutes, .adductors]),
            ("Chest Dip", .chest, [.shoulders, .triceps]),
            ("Chest Dip (Weighted)", .chest, [.shoulders, .triceps]),
            ("Shrug (Barbell)", .traps, [.neck]),
            ("Pull Up (Assisted)", .lats, [.upperBack, .biceps, .forearms]),
            ("Back Extension (Hyperextension)", .lowerBack, [.hamstrings, .glutes]),
            ("Back Extension (Machine)", .lowerBack, []),
            ("Pike Pushup", .shoulders, [.triceps, .chest]),
            ("Push Up", .chest, [.shoulders, .triceps]),
            ("Clap Push Ups", .chest, [.shoulders, .triceps]),
        ]
        for (name, main, helpers) in muscles {
            let got = Trained(exercise: name)
            check(got?.main == main && Set(got?.helpers ?? []) == Set(helpers), "muscles for \(name): \(String(describing: got))")
        }
        for name in ["Elliptical Trainer", "Pilates", "Something New"] { check(Trained(exercise: name) == nil, "guessed at \(name)") }

        // Three sets of rows, one a warm-up, and a plank.
        let early = MuscleMath.sets(in: [push])
        check(early == [.upperBack: 3, .lats: 1.5, .biceps: 1.5, .forearms: 1.5, .abdominals: 1], "sets per muscle")
        check(MuscleMath.areas(early) == [.back: 4.5, .arms: 3, .core: 1], "sets per area")
        var utcCalendar = Calendar(identifier: .gregorian); utcCalendar.timeZone = utc
        let (now, before) = MuscleMath.periods(days: 7, now: push.start, calendar: utcCalendar)
        check(now.contains(push.start) && now.upperBound == before.upperBound.addingTimeInterval(7 * 86400) && now.lowerBound == before.upperBound, "periods meet")
        let totals = MuscleMath.totals(lifts, in: now)
        check(totals == TrainingTotals(workouts: 1, seconds: 4680, volume: 1396), "totals")

        // The coach. Each entry is days before `now` and the exercises with kg and reps for two sets after a warm-up.
        let today = ISO8601DateFormatter().date(from: "2025-12-30T12:00:00Z")!
        func review(_ log: [(Int, [(String, Double?, Int)])]) -> Coach {
            Coach(lifts: log.map { back, done in
                let start = today.addingTimeInterval(Double(-back) * 86400)
                return Lift(title: "", start: start, end: start.addingTimeInterval(3600), exercises: done.map { name, kg, reps in
                    .init(name: name, sets: [.init(type: "warmup", kg: kg.map { $0 / 2 }, reps: 20)] + Array(repeating: .init(type: "normal", kg: kg, reps: reps), count: 2))
                })
            }, now: today, calendar: utcCalendar)
        }
        func every(_ gap: Int, _ count: Int, _ set: (Int) -> [(String, Double?, Int)]) -> [(Int, [(String, Double?, Int)])] {
            (0..<count).map { (1 + gap * (count - 1 - $0), set($0)) }
        }
        let bench = "Bench Press (Barbell)"
        func stall(_ log: [(Int, [(String, Double?, Int)])]) -> Coach.Stall? { review(log).stalls.first { $0.name == bench } }
        let steady = review(every(5, 8) { [(bench, 60, $0 == 0 ? 7 : 8)] })
        check(steady.stalls.map(\.weeks) == [4] && steady.stalls[0].pattern == .steady && steady.stalls[0].sessions == 6 && steady.stalls[0].best.reps == 8, "stalled")
        check(steady.tips[0].title == bench && steady.tips[0].detail.contains("60 kg") && steady.tips[0].detail.contains("9 reps"), "advice for a stalled lift")
        check(stall(every(5, 8) { [(bench, 60, 5 + $0)] }) == nil, "more reps is progress")
        check(stall(every(5, 8) { [(bench, 60 + Double($0), max(1, 10 - $0))] }) == nil, "more weight is progress")
        check(stall(every(5, 4) { _ in [(bench, 60, 8)] }) == nil, "too soon to call it stalled")
        check(stall(every(5, 8) { [(bench, $0 < 2 ? 60 : 50, 8)] })?.pattern == .falling, "getting weaker")
        check(stall(every(12, 6) { _ in [(bench, 60, 8)] })?.pattern == .rare, "done too rarely")
        check(stall(every(7, 12) { _ in [(bench, 60, 8)] })?.pattern == .long, "stuck for long")
        check(stall(every(5, 8) { _ in [(bench, 60, 12)] })?.pattern == .light, "ready for more weight")
        check(stall(every(5, 8) { _ in [(bench, 60, 8)] }.map { ($0.0 + 40, $0.1) }) == nil, "no longer done")
        check(review(every(5, 8) { _ in [("Pull Up (Assisted)", 30, 8)] }).stalls.isEmpty, "assisted machines")
        check(review(every(5, 8) { _ in [("Pull Up", nil, 8)] }).stalls.map(\.name) == ["Pull Up"], "exercises without weights")
        let climbing = review(every(5, 8) { [(bench, 60 + Double($0) * 2.5, 12)] })
        check(climbing.improving == [bench] && climbing.stalls.isEmpty && climbing.tips.contains { $0.title == bench && $0.detail.contains("80 kg") }, "going well")

        // Eight workouts in 36 days: 6 of them in the last 28, with 2 real sets each.
        check(steady.knowsMuscles && !steady.gaps.contains { [.chest].contains($0.muscle) && $0.setsPerWeek >= 4 }, "muscles with enough sets aren't listed")
        check(steady.gaps.first { $0.muscle == .chest }?.setsPerWeek == 3 && steady.gaps.first { $0.muscle == .triceps }?.setsPerWeek == 1.5, "sets a week, without warm-ups")
        check(steady.gaps.first { $0.muscle == .calves } == Coach.Gap(muscle: .calves, setsPerWeek: 0, daysSince: nil, exercise: "Standing Calf Raise (Machine)"), "never trained")
        let legs = review([(20, [("Seated Calf Raise", 40, 12)])] + every(3, 6) { _ in [(bench, 60, 8), (bench, 60, 8)] })
        check(legs.gaps.first { $0.muscle == .calves }.map { $0.daysSince == 20 && $0.exercise == "Seated Calf Raise" } == true, "skipped, with your own exercise")
        check(!legs.gaps.contains { $0.muscle == .chest }, "trained enough")
        let away = review(every(5, 8) { _ in [(bench, 60, 8)] }.map { ($0.0 + 15, $0.1) })
        check(away.tips.first?.title == "Ease back in" && !away.knowsMuscles && away.gaps.isEmpty, "after a break")
        let none = review([])
        check(none.tips.isEmpty && none.stalls.isEmpty && none.gaps.isEmpty && review([(1, [(bench, 60, 8)])]).tips.isEmpty, "too little to go on")

        // Backups carry the sessions, and ones made before still load.
        var backup = Backup(); backup.lifts = lifts
        let data = try backup.encoded()
        check(try Backup.decode(data).lifts == lifts, "sessions are in backups")
        var older = try PropertyListSerialization.propertyList(from: data, format: nil) as! [String: Any]
        older["lifts"] = nil
        check(try Backup.decode(PropertyListSerialization.data(fromPropertyList: older, format: .binary, options: 0)).lifts == nil, "older backups")
        print("training: all checks passed")
    }
}

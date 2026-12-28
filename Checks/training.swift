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

        func session(_ from: Date, _ origin: WorkoutOrigin) -> TrainingSession {
            TrainingSession(id: UUID(), name: "", kind: .walking, origin: origin, start: from, end: from.addingTimeInterval(1280), seconds: 1280, kcal: nil, meters: 1410)
        }
        let imported = session(push.start.addingTimeInterval(36), .hevy), new = session(push.start.addingTimeInterval(90_000), .hevy)
        check(LiftMath.missing([imported, new, session(new.start, .strava)], from: lifts) == [new], "sessions not imported yet")
        check(TrainingMath.paceText(imported.pace!) == "15:08 /km" && TrainingMath.timeText(1280) == "21m 20s" && TrainingMath.timeText(4680) == "1h 18m", "pace and time")
        let weeks = TrainingMath.weeks(lifts, count: 4, now: push.start) { $0.start }
        check(weeks.count == 4 && weeks.last?.value == [push] && weeks.map(\.value.count).reduce(0, +) == 2, "weeks")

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

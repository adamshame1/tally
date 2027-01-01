#if DEBUG
import SwiftUI
import UserNotifications

extension View {
    /// Leaves a file for Checks/screens.sh once this has been on screen for a moment. A frozen or closed app never gets here.
    func reportsDrawn() -> some View {
        task {
            guard ProcessInfo.processInfo.arguments.contains(where: { $0.hasPrefix("-check") }) else { return }
            do { try await Task.sleep(for: .seconds(3)) } catch { return }
            try? Data().write(to: URL.temporaryDirectory.appendingPathComponent("drawn"))
        }
    }
}

/// Shows one Training screen with made-up workouts. Checks/screens.sh takes a picture of each.
struct CheckScreen: View {
    let name: String
    @Environment(HealthStore.self) private var health
    @State private var ready = false
    @State private var reminders = "Checking"

    var body: some View {
        Group {
            if !ready { ProgressView() } else {
                switch name {
                case "lift": NavigationStack { LiftView(lift: LiftStore.shared.lifts.last!, bests: ["Seated Row (Machine)"]) }
                case "exercise":
                    NavigationStack {
                        ExerciseView(name: "Seated Row (Machine)", points: LiftMath.history(of: "Seated Row (Machine)", in: LiftStore.shared.lifts))
                    }
                case "weight": NavigationStack { WeightView() }
                case "reminder":
                    Form {
                        WeighReminderSection()
                        Text(reminders)
                    }
                    .task {
                        // Twice, to see that only one stays scheduled.
                        for _ in 0..<2 { await MorningReminder.shared.update(ask: true) }
                        reminders = await UNUserNotificationCenter.current().pendingNotificationRequests().map {
                            let trigger = $0.trigger as? UNCalendarNotificationTrigger
                            return "\($0.content.title)\n\(trigger?.nextTriggerDate()?.formatted() ?? "Never"), repeats: \(trigger?.repeats == true)"
                        }.joined(separator: "\n\n")
                    }
                case "progress": NavigationStack { List { ProgressSections(lifts: LiftStore.shared.lifts) } }
                case "appearance": NavigationStack { AppearanceView() }
                case "settings": Form { ClaudeSection() }
                case "nutrition":
                    // The numbers from the widget, to compare the colours.
                    List {
                        ForEach(NutritionBar.all(kcal: 0, target: nil, eaten: Macros(156, 170, 62, 60), goal: Macros(140, 250, 50, 40))) { NutrientRow(bar: $0) }
                    }
                case "body": NavigationStack { List { BodySections(lifts: LiftStore.shared.lifts) } }
                default: TrainingView()
                }
            }
        }
        .onAppear {
            if name != "empty" {
                health.show(Self.sessions)
                LiftStore.shared.show(Self.lifts)
            }
            ready = true
        }
        .reportsDrawn()
    }

    private static func day(_ back: Int) -> Date { Calendar.current.date(byAdding: .day, value: -back, to: .now)! }

    /// One gym session that hasn't been imported.
    private static let sessions = [TrainingSession(id: UUID(), name: "Strength training", kind: .workouts, origin: .hevy, start: day(0),
                                                   end: day(0).addingTimeInterval(3600), seconds: 3600, kcal: 300)]

    private static let lifts: [Lift] = (0..<14).reversed().map { n in
        let up = Double(14 - n)
        func sets(_ kg: Double, _ reps: Int) -> [Lift.LiftSet] {
            [.init(type: "warmup", kg: kg / 2, reps: 10), .init(type: "normal", kg: kg, reps: reps), .init(type: "failure", kg: kg, reps: reps - 1)]
        }
        let start = day(n * 4 + 1)
        return Lift(title: ["Push", "Pull", "Legs"][n % 3], start: start, end: start.addingTimeInterval(4680), exercises: [
            .init(name: "Seated Row (Machine)", sets: sets(40 + up * 1.5, 8)),
            .init(name: n % 2 == 0 ? "Chest Press (Machine)" : "Lat Pulldown (Cable)", sets: sets(45 + min(up, 6), 10)),
            .init(name: ["Leg Press Horizontal (Machine)", "Romanian Deadlift (Dumbbell)", "Lateral Raise (Cable)"][n % 3], sets: sets(30 + up, 12)),
            .init(name: "Pull Up", sets: [.init(type: "normal", reps: 8)]),
        ])
    }
}
#endif

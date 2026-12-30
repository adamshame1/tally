import SwiftUI
import UserNotifications

/// A daily notification to weigh yourself. iPhone keeps the schedule, so it works with the app closed and offline.
@Observable
final class MorningReminder: NSObject, UNUserNotificationCenterDelegate {
    static let shared = MorningReminder()
    static let onKey = "weighReminder", timeKey = "weighReminderMinutes"
    static let defaultMinutes = 7 * 60 + 30
    private static let id = "morningWeight"

    /// The reminder was tapped and the weigh-in should open.
    var tapped = false
    /// Notifications are switched off for the app in iPhone's Settings.
    private(set) var blocked = false

    /// Schedules the reminder for the chosen time, or removes it when it's off. `ask` shows iPhone's permission question if it was never answered.
    @MainActor
    func update(ask: Bool) async {
        let center = UNUserNotificationCenter.current()
        let saved = UserDefaults.standard
        guard saved.object(forKey: Self.onKey) as? Bool ?? true else {
            center.removePendingNotificationRequests(withIdentifiers: [Self.id])
            blocked = false
            return
        }
        if ask {
            var options: UNAuthorizationOptions = [.alert, .sound]
            #if DEBUG
            // Nobody can answer the question in Checks/screens.sh.
            if saved.string(forKey: "checkScreen") != nil { options.insert(.provisional) }
            #endif
            _ = try? await center.requestAuthorization(options: options)
        }
        let status = await center.notificationSettings().authorizationStatus
        blocked = status == .denied
        guard status != .denied, status != .notDetermined else { return }

        // Read after the waits above, in case it was changed meanwhile.
        guard saved.object(forKey: Self.onKey) as? Bool ?? true else { return }
        let minutes = saved.object(forKey: Self.timeKey) as? Int ?? Self.defaultMinutes
        let content = UNMutableNotificationContent()
        content.title = "Time to weigh in"
        content.body = "Weigh yourself before eating, then tap here to log it."
        content.sound = .default
        let trigger = UNCalendarNotificationTrigger(dateMatching: DateComponents(hour: minutes / 60, minute: minutes % 60), repeats: true)
        // The same id replaces the earlier schedule, so there is only ever one.
        try? await center.add(UNNotificationRequest(identifier: Self.id, content: content, trigger: trigger))
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse,
                                withCompletionHandler done: @escaping () -> Void) {
        DispatchQueue.main.async {
            self.tapped = true
            done()
        }
    }

    /// Shows it even when the app is already open.
    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification,
                                withCompletionHandler done: @escaping (UNNotificationPresentationOptions) -> Void) {
        done([.banner, .sound])
    }
}

struct WeighReminderSection: View {
    @AppStorage(MorningReminder.onKey) private var on = true
    @AppStorage(MorningReminder.timeKey) private var minutes = MorningReminder.defaultMinutes
    @Environment(\.openURL) private var openURL

    var body: some View {
        let blocked = MorningReminder.shared.blocked
        Section {
            Toggle("Remind me to weigh in", isOn: $on)
            if on { DatePicker("Time", selection: time, displayedComponents: .hourAndMinute) }
            if on && blocked {
                Button("Allow notifications") {
                    if let url = URL(string: UIApplication.openNotificationSettingsURLString) { openURL(url) }
                }
            }
        } header: {
            Text("Morning weight")
        } footer: {
            Text(on && blocked ? "Notifications are off for this app, so the reminder can't show." : "Every day at this time. Tap the notification to log your weight.")
        }
        .onChange(of: on) { Task { await MorningReminder.shared.update(ask: true) } }
        .onChange(of: minutes) { Task { await MorningReminder.shared.update(ask: true) } }
    }

    private var time: Binding<Date> {
        Binding {
            Calendar.current.date(bySettingHour: minutes / 60, minute: minutes % 60, second: 0, of: .now) ?? .now
        } set: {
            let parts = Calendar.current.dateComponents([.hour, .minute], from: $0)
            minutes = (parts.hour ?? 0) * 60 + (parts.minute ?? 0)
        }
    }
}

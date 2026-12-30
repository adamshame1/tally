import SwiftData
import SwiftUI
import UserNotifications
import WidgetKit

enum Appearance: String, CaseIterable, Identifiable {
    case system, light, dark
    var id: String { rawValue }
    var label: String { self == .system ? "Automatic" : rawValue.capitalized }
    var scheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }
}

/// One log for the app and its Shortcuts action, which can run without a window.
enum FoodLog {
    static let container: ModelContainer = {
        do {
            // Keep `groupContainer: .none`. Without it, SwiftData moves to the folder shared
            // with the widget, and food logged in earlier versions would seem to disappear.
            return try ModelContainer(for: FoodEntry.self, MealPhoto.self, WeighIn.self,
                                      configurations: ModelConfiguration(groupContainer: .none))
        } catch {
            fatalError("Couldn't open the food log: \(error)")
        }
    }()
}

@main
struct TallyApp: App {
    @State private var health = HealthStore()
    @State private var profile = ProfileStore()
    @State private var backups = AutoBackup()

    init() {
        // Set before launch ends, or a tap on the reminder that opens the app is missed.
        UNUserNotificationCenter.current().delegate = MorningReminder.shared
    }

    var body: some Scene {
        WindowGroup {
            Group {
                #if DEBUG
                if let screen = UserDefaults.standard.string(forKey: "checkScreen") { CheckScreen(name: screen) } else { RootView() }
                #else
                RootView()
                #endif
            }
                .tint(Theme.eaten)
                .environment(health)
                .environment(profile)
                .environment(backups)
        }
        .modelContainer(FoodLog.container)
    }
}

private struct RootView: View {
    private enum Page { case day, walk, training, history, settings }

    @Environment(HealthStore.self) private var health
    @Environment(ProfileStore.self) private var profile
    @Environment(AutoBackup.self) private var backups
    @Environment(\.modelContext) private var context
    @Environment(\.scenePhase) private var phase
    @AppStorage(Prefs.appearance) private var appearance = Appearance.system
    @State private var page = Page.day
    @State private var weighIn = false

    var body: some View {
        TabView(selection: $page) {
            TodayView(weighIn: $weighIn, openWalk: { page = .walk })
                .tabItem { Label("Day", systemImage: "chart.bar.fill") }.tag(Page.day)
            WalkView().tabItem { Label("Walk", systemImage: "figure.walk") }.tag(Page.walk)
            TrainingView().tabItem { Label("Training", systemImage: "dumbbell.fill") }.tag(Page.training)
            HistoryView().tabItem { Label("History", systemImage: "calendar") }.tag(Page.history)
            SettingsView().tabItem { Label("Settings", systemImage: "gearshape") }.tag(Page.settings)
        }
        .preferredColorScheme(appearance.scheme)
        .onOpenURL { url in
            // The widget's + button. TodayView opens the form.
            if url.host() == "add" || url.host() == "day" { page = .day }
            if url.host() == "walk" { page = .walk }
            // A Hevy export shared to this app.
            if url.isFileURL {
                page = .training
                UserDefaults.standard.set(TrainingView.Part.weights.rawValue, forKey: "trainingPart")
                LiftStore.shared.importHevy(url)
            }
        }
        .onChange(of: MorningReminder.shared.tapped, initial: true) { _, tapped in
            guard tapped else { return }
            MorningReminder.shared.tapped = false
            page = .day
            weighIn = true
        }
        .task {
            await ClaudeInbox.shared.check(context: context)
            await backups.run(context: context, profile: profile.value)
        }
        .onChange(of: phase) { _, new in
            if new == .active {
                Task {
                    await ClaudeInbox.shared.check(context: context)
                    await backups.run(context: context, profile: profile.value)
                }
            }
            // Leaving the app is the last moment before the widget can be seen.
            if new == .background { updateWidget() }
        }
    }

    private func updateWidget() {
        let today = Calendar.current.startOfDay(for: .now)
        guard let end = Calendar.current.date(byAdding: .day, value: 1, to: today) else { return }
        let foods = (try? context.fetch(FetchDescriptor<FoodEntry>(
            predicate: #Predicate { $0.eatenAt >= today && $0.eatenAt < end }))) ?? []
        let saved = UserDefaults.standard
        // Left before Health finished loading: keep the last target instead of a rougher one.
        let target = profile.value.kcalGoal.flatMap { $0 > 0 ? $0 : nil } ?? (health.usualActiveLoaded
            ? WeightPlan.make(for: profile.value, active: health.usualActive, now: .now).target
            : SharedStore.load()?.target)
        SharedStore.save(DaySnapshot(
            day: today,
            eaten: foods.reduce(0) { $0 + $1.kcal },
            active: health.days[today]?.active ?? 0,
            steps: health.steps[today] ?? 0,
            stepGoal: saved.object(forKey: Prefs.stepGoal) as? Int ?? Prefs.defaultStepGoal,
            profile: profile.value,
            target: target,
            companionName: saved.string(forKey: Prefs.companionName),
            macros: Macros.total(foods.map(\.macros))
        ))
        WidgetCenter.shared.reloadAllTimelines()
    }
}

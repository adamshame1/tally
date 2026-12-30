import SwiftUI

struct SettingsView: View {
    @Environment(HealthStore.self) private var health
    @Environment(ProfileStore.self) private var profile

    @State private var checking = false
    @State private var copied = false
    @AppStorage(Prefs.appearance) private var appearance = Appearance.system
    @AppStorage(Prefs.stepGoal) private var stepGoal = Prefs.defaultStepGoal
    @AppStorage(Prefs.companionName) private var companionName = Prefs.defaultCompanionName

    var body: some View {
        @Bindable var profile = profile
        NavigationStack {
            Form {
                Section("Appearance") {
                    Picker("Appearance", selection: $appearance) {
                        ForEach(Appearance.allCases) { Text($0.label).tag($0) }
                    }
                    .pickerStyle(.segmented)
                }

                Section {
                    NavigationLink { WeightView() } label: {
                        LabeledContent("Weight", value: profile.value.weightKg.map { "\($0.kgText) kg" } ?? "Not set")
                    }
                } footer: {
                    Text("Your weigh-ins, progress and weight goal.")
                }

                WeighReminderSection()

                Section("Walking") {
                    Stepper("Daily goal: \(stepGoal.formatted()) steps", value: $stepGoal, in: 1000...40000, step: 500)
                    LabeledContent("Companion's name") {
                        TextField(Prefs.defaultCompanionName, text: $companionName).multilineTextAlignment(.trailing)
                    }
                }

                Section {
                    Picker("Sex", selection: $profile.value.sex) {
                        Text("Not set").tag(Profile.Sex?.none)
                        ForEach(Profile.Sex.allCases) { Text($0.rawValue.capitalized).tag(Profile.Sex?.some($0)) }
                    }
                    number("Birth year", Binding(
                        get: { profile.value.birthYear.map(Double.init) },
                        set: { profile.value.birthYear = $0.flatMap { Int(exactly: $0.rounded()) } }
                    ))
                    number("Height (cm)", $profile.value.heightCm)
                    number("Weight (kg)", $profile.value.weightKg)
                    if let kcal = profile.value.restingPerDay(year: Calendar.current.component(.year, from: .now)) {
                        LabeledContent("Resting per day", value: "\(kcal.kcalText) kcal")
                    }
                } header: {
                    Text("Body details")
                } footer: {
                    Text("Used to estimate the calories you burn at rest (Mifflin-St Jeor). Your weight updates when you log a new one. Saved on this phone only.")
                }

                Section {
                    Button(copied ? "Copied" : "Copy instructions for Claude") {
                        UIPasteboard.general.string = ClaudeText.instructions
                        copied = true
                    }
                } header: {
                    Text("Claude")
                } footer: {
                    Text("""
                    To log without opening Tally, make a shortcut in the Shortcuts app with these three actions:
                    1. Ask for Input
                    2. Ask Claude: paste the instructions, then add the input
                    3. Log Food from Claude: use Claude's answer

                    For normal Claude chats, paste the instructions into Claude's own settings once. Then copy an answer and paste it under Add food.
                    """)
                }

                Section {
                    source("Hevy", .hevy)
                    source("Strava", .strava)
                    source("iPhone movement", .apple)
                } header: {
                    Text("Seen in the last 30 days")
                } footer: {
                    Text("""
                    If one is missing:
                    • Hevy: turn on Apple Health sync in Hevy, and allow Active Calories.
                    • Strava: Settings > Manage Apps and Devices > Health, then turn on Send to Health.
                    • This app: open Health, tap your picture, then Apps > \(appName), and turn everything on.
                    """)
                }

                Section {
                    Button(checking ? "Checking…" : "Check Apple Health") {
                        checking = true
                        Task {
                            await health.runCheck()
                            checking = false
                        }
                    }
                    .disabled(checking)
                    if let signed = HealthStore.signedForHealth {
                        LabeledContent("Health permission", value: signed ? "Included" : "Missing")
                    }
                    if let check = health.check {
                        found("Steps", check.steps)
                        found("Active energy", check.energy)
                        found("Workouts", check.workouts)
                        if let error = check.error { Text(error).foregroundStyle(.red) }
                    }
                } header: {
                    Text("Not syncing?")
                } footer: {
                    Text("Lists every app whose records can be read from the last 30 days. If all three say \"Nothing\", Health access is off. If Health permission says \"Missing\", update SideStore and install this app again over itself. If only one app is missing, that app isn't saving to Health.")
                }

                BackupSection()

                Section("Food data") {
                    Link("Packaged foods: Open Food Facts", destination: URL(string: "https://world.openfoodfacts.org")!)
                }
            }
            .navigationTitle("Settings")
            .scrollDismissesKeyboard(.interactively)
            .task { await health.load(last: .now, count: 30) }
        }
    }

    private var appName: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String ?? "Tally"
    }

    private func found(_ title: String, _ sources: [HealthCheck.Source]) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
            Text(sources.isEmpty ? "Nothing" : sources.map { "\($0.name): \($0.count)" }.joined(separator: "\n"))
                .font(.subheadline).foregroundStyle(.secondary)
        }
    }

    private func source(_ name: String, _ origin: WorkoutOrigin) -> some View {
        LabeledContent(name, value: health.lastSeen[origin]
            .map { $0.formatted(date: .abbreviated, time: .omitted) } ?? "Nothing yet")
    }

    private func number(_ title: String, _ value: Binding<Double?>) -> some View {
        LabeledContent(title) {
            NumberField(title: "Not set", value: value).multilineTextAlignment(.trailing)
        }
    }
}

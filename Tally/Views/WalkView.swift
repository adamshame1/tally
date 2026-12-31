import Charts
import SwiftUI

/// The companion: it wakes up as today's steps add up, and moves up a home at each step along the way.
struct WalkView: View {
    @Environment(HealthStore.self) private var health
    @Environment(\.scenePhase) private var phase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage(Prefs.stepGoal) private var goal = Prefs.defaultStepGoal
    @AppStorage(Prefs.companionName) private var name = Prefs.defaultCompanionName

    private var steps: Int { health.steps[Calendar.current.startOfDay(for: .now)] ?? 0 }
    private var home: Home { Home.reached(with: steps, goal: goal) }
    private var mood: Mood { Mood(steps: steps, goal: goal) }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    VStack(spacing: 12) {
                        companion.frame(height: 220)
                        Text(mood.line(name: name)).foregroundStyle(.secondary).multilineTextAlignment(.center)
                        HStack(alignment: .firstTextBaseline) {
                            Text(steps.formatted())
                                .font(.largeTitle.weight(.semibold)).fontWidth(.condensed).monospacedDigit()
                                .contentTransition(.numericText())
                            Text("of \(goal.formatted()) steps").foregroundStyle(.secondary)
                        }
                        ProgressView(value: min(1, Double(steps) / Double(max(goal, 1)))).tint(Theme.steps)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                    let streak = Streak.days(steps: health.steps, goal: goal, today: .now)
                    LabeledContent("Goal streak", value: "\(streak) \(streak == 1 ? "day" : "days")")
                }

                Section {
                    ForEach(Home.allCases) { row($0) }
                } header: {
                    Text("Today's homes")
                } footer: {
                    Text("\(name) starts each day in the shell, reaches the castle at your daily goal, and carries the Earth at \(Home.earth.stepsNeeded(goal: goal).formatted()) steps.")
                }

                Section("Last 14 days") { chart }
            }
            .navigationTitle(name.isEmpty ? "Walk" : name)
            .task { await load() }
            .onChange(of: phase) { _, new in if new == .active { Task { await load() } } }
            .refreshable { await load() }
        }
    }

    private func load() async {
        await health.loadStepHistory(days: 366)
    }

    @ViewBuilder private var companion: some View {
        if mood == .asleep || reduceMotion {
            CompanionView(home: home, mood: mood)
        } else {
            let pace = mood == .strolling ? 2.5 : 4.5
            TimelineView(.animation(minimumInterval: 1.0 / 30)) { time in
                let t = time.date.timeIntervalSinceReferenceDate
                CompanionView(home: home, mood: mood, stride: (1 - cos(t * pace)) / 2)
            }
        }
    }

    private func row(_ h: Home) -> some View {
        let reached = h.rawValue <= home.rawValue
        return HStack(spacing: 12) {
            CompanionView(home: h, mood: .strolling)
                .frame(width: 56, height: 56)
                .grayscale(reached ? 0 : 1)
                .opacity(reached ? 1 : 0.35)
            VStack(alignment: .leading, spacing: 4) {
                Text(h.name).fontWeight(h == home ? .semibold : .regular)
                if h == home.next {
                    ProgressView(value: home.progress(with: steps, goal: goal)).tint(Theme.steps)
                    Text("\((h.stepsNeeded(goal: goal) - steps).formatted()) steps to go").font(.subheadline).foregroundStyle(.secondary)
                } else {
                    Text(h == home ? "Living here now" : reached ? "Unlocked" : "\(h.stepsNeeded(goal: goal).formatted()) steps")
                        .font(.subheadline).foregroundStyle(.secondary)
                }
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var chart: some View {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: .now)
        let days = (0..<14).reversed().compactMap { calendar.date(byAdding: .day, value: -$0, to: today) }
        return Chart {
            ForEach(days, id: \.self) { day in
                let count = health.steps[day] ?? 0
                BarMark(x: .value("Day", day, unit: .day), y: .value("Steps", count))
                    .foregroundStyle(Theme.steps.opacity(count >= goal ? 1 : 0.45))
            }
            RuleMark(y: .value("Goal", goal))
                .foregroundStyle(.secondary)
                .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
        }
        .frame(height: 180)
        .padding(.vertical, 8)
    }
}

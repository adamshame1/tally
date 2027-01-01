import SwiftUI
import WidgetKit

@main
struct TallyWidgets: WidgetBundle {
    var body: some Widget {
        TallyWidget()
        TrailWidget()
        NutritionWidget()
        ProjectWidget()
    }
}

struct TallyWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "TallyWidget", provider: Provider()) { entry in
            WidgetView(entry: entry).look()
        }
        .configurationDisplayName("Tally")
        .description("Today's steps, calories and your companion.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryCircular, .accessoryRectangular])
    }
}

struct TallyEntry: TimelineEntry {
    let date: Date
    /// nil until the app has been opened once.
    let today: DaySnapshot?
}

struct Provider: TimelineProvider {
    private var sample: TallyEntry {
        TallyEntry(date: .now, today: DaySnapshot(
            day: Calendar.current.startOfDay(for: .now), eaten: 1240, active: 1480, steps: 6240))
    }

    func placeholder(in context: Context) -> TallyEntry { sample }

    func getSnapshot(in context: Context, completion: @escaping (TallyEntry) -> Void) {
        if context.isPreview { return completion(sample) }
        Task { @MainActor in completion(await current()) }
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<TallyEntry>) -> Void) {
        Task { @MainActor in
            let now = await current()
            let calendar = Calendar.current
            let midnight = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: now.date)) ?? now.date
            // Clears yesterday's numbers on time even if iOS is late to refresh.
            let tomorrow = TallyEntry(date: midnight, today: now.today?.rolled(to: midnight))
            let refresh = min(midnight, now.date.addingTimeInterval(30 * 60))
            completion(Timeline(entries: [now, tomorrow], policy: .after(refresh)))
        }
    }

    /// Food comes from the app. Steps and burned calories are read fresh from Health when
    /// the phone is unlocked, so they move without opening the app.
    @MainActor private func current() async -> TallyEntry {
        let now = Date.now
        guard var today = SharedStore.load()?.rolled(to: now) else { return TallyEntry(date: now, today: nil) }
        let health = HealthStore()
        await health.load(last: now)
        // These only go up during a day, so a smaller number means Health couldn't be read.
        today.steps = max(today.steps, health.steps[today.day] ?? 0)
        if let burn = health.days[today.day], burn.active > 0 { today.active = burn.active }
        return TallyEntry(date: now, today: today)
    }
}

struct WidgetView: View {
    let entry: TallyEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        if let today = entry.today {
            let burned = today.burned(at: entry.date)
            switch family {
            case .accessoryCircular:
                Gauge(value: share(today)) {
                    Image(systemName: "figure.walk")
                } currentValueLabel: {
                    Text(today.steps.formatted(.number.notation(.compactName)))
                }
                .gaugeStyle(.accessoryCircular)
                .accessibilityLabel("\(today.steps.formatted()) steps")
            case .accessoryRectangular:
                VStack(alignment: .leading) {
                    Text("\(today.steps.formatted()) steps").font(.headline)
                    Text("Eaten \(today.eaten.kcalText)")
                    Text("Burned \(burned.kcalText)")
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            case .systemMedium:
                HStack(spacing: 16) {
                    walk(today)
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(alignment: .top) {
                            total(today.target.map { "Eaten of \($0.kcalText)" } ?? "Eaten", today.eaten, Theme.eaten)
                            Spacer()
                            if SharedStore.hasProject {
                                Link(destination: URL(string: "tally://project")!) {
                                    Image(systemName: "bubble.left.circle.fill").font(.title).foregroundStyle(Theme.workout)
                                }
                                .accessibilityLabel("Open nutrition project in Claude")
                            }
                            Link(destination: URL(string: "tally://add")!) {
                                Image(systemName: "plus.circle.fill").font(.title).foregroundStyle(Theme.eaten)
                            }
                            .accessibilityLabel("Add food")
                        }
                        total("Burned", burned, Theme.workout)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            default:
                walk(today)
            }
        } else {
            Text("Open Tally once to start.").font(.callout).multilineTextAlignment(.center)
        }
    }

    private func share(_ today: DaySnapshot) -> Double {
        min(1, Double(today.steps) / Double(max(today.stepGoal, 1)))
    }

    private func walk(_ today: DaySnapshot) -> some View {
        VStack(spacing: 4) {
            CompanionView(home: today.home, mood: today.mood)
            Text("\(today.steps.formatted()) steps").font(.headline).monospacedDigit().minimumScaleFactor(0.7).lineLimit(1)
            StepTrack(steps: today.steps, goal: today.stepGoal)
        }
        .frame(maxWidth: .infinity)
    }

    private func total(_ title: String, _ kcal: Double, _ color: Color) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(title).font(.caption).foregroundStyle(.primary.opacity(0.7))
            Text("\(kcal.kcalText) kcal")
                .font(.title3.weight(.semibold)).fontWidth(.condensed).monospacedDigit()
                .foregroundStyle(color).minimumScaleFactor(0.7).lineLimit(1)
        }
    }
}

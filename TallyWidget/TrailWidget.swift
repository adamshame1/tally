import SwiftUI
import WidgetKit

/// Only the walk: how far the snail has crawled towards the castle today.
struct TrailWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "TrailWidget", provider: Provider()) { entry in
            TrailWidgetView(today: entry.today)
                .containerBackground(.background, for: .widget)
                .widgetURL(URL(string: "tally://walk"))
        }
        .configurationDisplayName("Snail trail")
        .description("Your snail crawls towards the castle as you walk.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular])
    }
}

private struct TrailWidgetView: View {
    let today: DaySnapshot?
    @Environment(\.widgetFamily) private var family

    var body: some View {
        if let today {
            let walk = Walk(steps: today.steps, goal: today.stepGoal, name: today.companionName)
            switch family {
            case .systemMedium: TrailMedium(walk: walk)
            case .accessoryRectangular: TrailLock(walk: walk)
            default: TrailSmall(walk: walk)
            }
        } else {
            Text("Open Tally once to start.").font(.callout).multilineTextAlignment(.center)
        }
    }
}

import SwiftUI
import WidgetKit

/// Opens the nutrition project in Claude. Widgets can only open their own app, so the app passes it on.
struct ProjectWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "ProjectWidget", provider: Provider()) { _ in
            ProjectTile(ready: SharedStore.hasProject)
                .environment(\.colorScheme, .dark)
                .containerBackground(for: .widget) { Navy() }
                .widgetURL(URL(string: "tally://project"))
        }
        .configurationDisplayName("Nutrition project")
        .description("Opens your nutrition project in Claude.")
        .supportedFamilies([.systemSmall])
    }
}

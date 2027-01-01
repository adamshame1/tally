import SwiftUI
import WidgetKit

extension View {
    /// The background and light or dark look chosen in the app. Lock Screen widgets are coloured by iPhone.
    func look(ground: Bool = true) -> some View { modifier(WidgetLook(ground: ground)) }
}

private struct WidgetLook: ViewModifier {
    let ground: Bool
    @Environment(\.widgetFamily) private var family
    @Environment(\.colorScheme) private var system

    func body(content: Content) -> some View {
        let home = family == .systemSmall || family == .systemMedium
        let scheme = home ? SharedStore.widgetAppearance.scheme ?? system : system
        content.environment(\.colorScheme, scheme)
            .containerBackground(for: .widget) {
                Backdrop(scene: SharedStore.widgetScene, ground: ground).environment(\.colorScheme, scheme)
            }
    }
}

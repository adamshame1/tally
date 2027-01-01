import SwiftUI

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

extension SharedStore {
    /// Chosen in the app and read by the widgets.
    static var widgetScene: WidgetScene {
        get { defaults?.string(forKey: "widgetScene").flatMap(WidgetScene.init) ?? .hills }
        set { defaults?.set(newValue.rawValue, forKey: "widgetScene") }
    }
    static var widgetAppearance: Appearance {
        get { defaults?.string(forKey: "widgetAppearance").flatMap(Appearance.init) ?? .system }
        set { defaults?.set(newValue.rawValue, forKey: "widgetAppearance") }
    }
}

import SwiftUI

enum Theme {
    static let eaten = dynamic(light: (0.79, 0.25, 0.13), dark: (1.00, 0.49, 0.35))
    static let workout = dynamic(light: (0.13, 0.33, 0.66), dark: (0.49, 0.68, 1.00))
    static let movement = dynamic(light: (0.09, 0.52, 0.48), dark: (0.33, 0.78, 0.71))
    static let running = dynamic(light: (0.80, 0.54, 0.04), dark: (1.00, 0.78, 0.30))
    static let steps = dynamic(light: (0.45, 0.31, 0.68), dark: (0.74, 0.62, 0.98))
    static let resting = dynamic(light: (0.62, 0.64, 0.68), dark: (0.45, 0.47, 0.52))

    /// The body map: skin, a muscle that wasn't trained, and the least and most trained ones.
    static let bodySkin = dynamic(light: (0.89, 0.90, 0.92), dark: (0.21, 0.22, 0.24))
    static let bodyMuscle = dynamic(light: (0.76, 0.78, 0.81), dark: (0.33, 0.34, 0.37))
    static let bodyLow = dynamic(light: (0.65, 0.76, 0.93), dark: (0.21, 0.35, 0.56))
    static let bodyHigh = dynamic(light: (0.11, 0.30, 0.62), dark: (0.56, 0.73, 1.00))

    static func color(_ kind: ActivityKind) -> Color {
        switch kind {
        case .workouts: return workout
        case .running: return running
        case .walking: return movement
        }
    }

    private static func dynamic(light: (Double, Double, Double), dark: (Double, Double, Double)) -> Color {
        Color(uiColor: UIColor { traits in
            let c = traits.userInterfaceStyle == .dark ? dark : light
            return UIColor(red: c.0, green: c.1, blue: c.2, alpha: 1)
        })
    }
}

extension Double {
    /// "1,648"
    var kcalText: String { rounded().formatted(.number.precision(.fractionLength(0))) }
}

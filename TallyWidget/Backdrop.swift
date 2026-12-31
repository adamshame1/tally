import SwiftUI

/// A soft sky behind the widgets, with hills for the snail to crawl over. Night in dark mode.
struct Backdrop: View {
    var hills = true
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let night = scheme == .dark
        Canvas { context, size in
            let w = size.width, h = size.height
            let sky = night ? [Color(red: 0.06, green: 0.08, blue: 0.19), Color(red: 0.15, green: 0.17, blue: 0.33)]
                : [Color(red: 0.77, green: 0.89, blue: 0.99), Color(red: 0.98, green: 0.96, blue: 0.91)]
            context.fill(Path(CGRect(origin: .zero, size: size)),
                         with: .linearGradient(Gradient(colors: sky), startPoint: .zero, endPoint: CGPoint(x: 0, y: h)))
            guard hills else { return }
            if night {
                for (x, y) in [(0.07, 0.30), (0.22, 0.08), (0.41, 0.33), (0.55, 0.06), (0.70, 0.36), (0.93, 0.27)] {
                    context.fill(Path(ellipseIn: CGRect(x: x * w, y: y * h, width: 2, height: 2)), with: .color(.white.opacity(0.6)))
                }
            }
            let sun = h * 0.26
            context.fill(Path(ellipseIn: CGRect(x: w * 0.80 - sun / 2, y: h * 0.40, width: sun, height: sun)),
                         with: .color(night ? Color(red: 0.80, green: 0.82, blue: 0.92).opacity(0.55) : Color(red: 1, green: 0.87, blue: 0.55)))
            func hill(_ left: Double, _ rise: Double, _ right: Double, _ color: Color) {
                var path = Path()
                path.move(to: CGPoint(x: 0, y: left * h))
                path.addCurve(to: CGPoint(x: w, y: right * h), control1: CGPoint(x: w * 0.35, y: rise * h),
                              control2: CGPoint(x: w * 0.65, y: (left + right - rise + 0.06) * h))
                path.addLine(to: CGPoint(x: w, y: h))
                path.addLine(to: CGPoint(x: 0, y: h))
                context.fill(path, with: .color(color))
            }
            hill(0.60, 0.42, 0.56, night ? Color(red: 0.13, green: 0.25, blue: 0.29) : Color(red: 0.77, green: 0.89, blue: 0.75))
            hill(0.66, 0.76, 0.64, night ? Color(red: 0.10, green: 0.20, blue: 0.21) : Color(red: 0.85, green: 0.94, blue: 0.80))
        }
    }
}

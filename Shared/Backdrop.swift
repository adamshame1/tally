import SwiftUI

/// The picture behind the widgets. Each has a day and a night version.
enum WidgetScene: String, CaseIterable, Identifiable {
    case hills, sunset, ocean, plain
    var id: String { rawValue }
    var label: String { rawValue.capitalized }
}

struct Backdrop: View {
    var scene = WidgetScene.hills
    /// The ground and sun. Left out behind numbers.
    var ground = true
    @Environment(\.colorScheme) private var scheme

    private struct Paint { let top, bottom, sun, back, front: Color }

    private func paint(night: Bool) -> Paint {
        func c(_ r: Double, _ g: Double, _ b: Double) -> Color { Color(red: r, green: g, blue: b) }
        switch (scene, night) {
        case (.sunset, false): return Paint(top: c(1.00, 0.84, 0.80), bottom: c(1.00, 0.95, 0.86), sun: c(1.00, 0.70, 0.50), back: c(0.97, 0.80, 0.78), front: c(1.00, 0.90, 0.85))
        case (.sunset, true): return Paint(top: c(0.17, 0.09, 0.26), bottom: c(0.40, 0.18, 0.28), sun: c(0.90, 0.48, 0.36), back: c(0.25, 0.12, 0.25), front: c(0.18, 0.09, 0.20))
        case (.ocean, false): return Paint(top: c(0.82, 0.94, 0.98), bottom: c(0.96, 0.98, 0.96), sun: c(1.00, 0.88, 0.58), back: c(0.62, 0.85, 0.89), front: c(0.75, 0.92, 0.94))
        case (.ocean, true): return Paint(top: c(0.03, 0.09, 0.17), bottom: c(0.08, 0.20, 0.30), sun: c(0.55, 0.62, 0.70), back: c(0.05, 0.25, 0.33), front: c(0.04, 0.18, 0.26))
        case (_, false): return Paint(top: c(0.77, 0.89, 0.99), bottom: c(0.98, 0.96, 0.91), sun: c(1.00, 0.87, 0.55), back: c(0.77, 0.89, 0.75), front: c(0.85, 0.94, 0.80))
        case (_, true): return Paint(top: c(0.06, 0.08, 0.19), bottom: c(0.15, 0.17, 0.33), sun: c(0.50, 0.52, 0.64), back: c(0.13, 0.25, 0.29), front: c(0.10, 0.20, 0.21))
        }
    }

    var body: some View {
        let night = scheme == .dark
        if scene == .plain { night ? Color(red: 0.11, green: 0.11, blue: 0.12) : Color.white } else { picture(paint(night: night), night) }
    }

    private func picture(_ paint: Paint, _ night: Bool) -> some View {
        Canvas { context, size in
            let w = size.width, h = size.height
            context.fill(Path(CGRect(origin: .zero, size: size)),
                         with: .linearGradient(Gradient(colors: [paint.top, paint.bottom]), startPoint: .zero, endPoint: CGPoint(x: 0, y: h)))
            guard ground else { return }
            if night {
                for (x, y) in [(0.07, 0.30), (0.22, 0.08), (0.41, 0.33), (0.55, 0.06), (0.70, 0.36), (0.93, 0.27)] {
                    context.fill(Path(ellipseIn: CGRect(x: x * w, y: y * h, width: 2, height: 2)), with: .color(.white.opacity(0.6)))
                }
            }
            let sun = h * 0.26
            context.fill(Path(ellipseIn: CGRect(x: w * 0.80 - sun / 2, y: h * 0.40, width: sun, height: sun)), with: .color(paint.sun))
            func hill(_ left: Double, _ rise: Double, _ right: Double, _ color: Color) {
                var path = Path()
                path.move(to: CGPoint(x: 0, y: left * h))
                path.addCurve(to: CGPoint(x: w, y: right * h), control1: CGPoint(x: w * 0.35, y: rise * h),
                              control2: CGPoint(x: w * 0.65, y: (left + right - rise + 0.06) * h))
                path.addLine(to: CGPoint(x: w, y: h))
                path.addLine(to: CGPoint(x: 0, y: h))
                context.fill(path, with: .color(color))
            }
            hill(0.60, 0.42, 0.56, paint.back)
            hill(0.66, 0.76, 0.64, paint.front)
        }
    }
}

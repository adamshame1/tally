import SwiftUI

/// The body from the front and the back. The more sets a muscle had, the stronger its colour.
struct BodyMap: View {
    let sets: [Muscle: Double]

    var body: some View {
        Canvas { canvas, size in
            let gap = 8.0, wide = 2 * BodyArt.halfWidth
            let scale = min(size.height / BodyArt.height, size.width / (2 * wide + gap))
            let most = max(1, sets.values.max() ?? 1)
            for (muscles, skin, middle) in [(BodyFigure.front, BodyFigure.frontSkin, -(wide + gap) / 2), (BodyFigure.back, BodyFigure.backSkin, (wide + gap) / 2)] {
                for side in [1.0, -1.0] {
                    let place = CGAffineTransform(translationX: size.width / 2 + middle * scale, y: 0).scaledBy(x: side * scale, y: scale)
                    BodyFigure.draw(muscles, on: skin, at: place, scale: scale, in: canvas) { sets[$0].map { $0 / most } }
                }
            }
        }
        .accessibilityElement()
        .accessibilityLabel("Front and back of the body, with the trained muscles coloured")
    }
}

/// A round picture of the muscle an exercise trains most.
struct MuscleBadge: View {
    let exercise: String

    var body: some View {
        let trained = Trained(exercise: exercise)
        Canvas { canvas, size in
            let view = trained?.main.closeUp ?? (x: 0, y: 125, side: 250, back: false)
            let scale = size.width / view.side
            for side in [1.0, -1.0] {
                let place = CGAffineTransform(translationX: size.width / 2 - view.x * scale, y: size.height / 2 - view.y * scale).scaledBy(x: side * scale, y: scale)
                BodyFigure.draw(view.back ? BodyFigure.back : BodyFigure.front, on: view.back ? BodyFigure.backSkin : BodyFigure.frontSkin,
                                at: place, scale: scale, fibres: false, in: canvas) { muscle in
                    muscle == trained?.main ? 1 : trained?.helpers.contains(muscle) == true ? 0 : nil
                }
            }
        }
        .frame(width: 46, height: 46)
        .background(Color(uiColor: .tertiarySystemFill))
        .clipShape(Circle())
        .accessibilityHidden(true)
    }
}

private extension Muscle {
    /// The middle and size of the square of the body that shows this muscle best.
    var closeUp: (x: Double, y: Double, side: Double, back: Bool) {
        switch self {
        case .neck: return (0, 42, 60, false)
        case .chest: return (0, 70, 84, false)
        case .shoulders: return (0, 70, 96, false)
        case .biceps: return (24, 84, 70, false)
        case .forearms: return (32, 112, 66, false)
        case .abdominals: return (0, 104, 80, false)
        case .abductors, .adductors: return (0, 144, 80, false)
        case .quadriceps: return (0, 152, 84, false)
        case .traps: return (0, 64, 84, true)
        case .upperBack: return (0, 74, 84, true)
        case .triceps: return (24, 84, 70, true)
        case .lats: return (0, 92, 84, true)
        case .lowerBack: return (0, 110, 76, true)
        case .glutes: return (0, 138, 80, true)
        case .hamstrings: return (0, 164, 84, true)
        case .calves: return (0, 206, 80, true)
        }
    }
}

/// The drawing itself, ready to colour in.
enum BodyFigure {
    /// Draws one half. `strength` is 0 for the least trained, 1 for the most, and nil for not at all.
    static func draw(_ muscles: [Piece], on skin: Path, at place: CGAffineTransform, scale: Double, fibres: Bool = true,
                     in canvas: GraphicsContext, strength: (Muscle) -> Double?) {
        let shape = skin.applying(place)
        canvas.fill(shape, with: .color(Theme.bodySkin))
        var inside = canvas
        inside.clip(to: shape)
        for muscle in muscles {
            let area = muscle.shape.applying(place)
            if let strong = muscle.name.flatMap(strength) {
                // Solid, then the strong colour on top, which gives an exact blend of the two.
                inside.fill(area, with: .color(Theme.bodyLow))
                inside.fill(area, with: .color(Theme.bodyHigh.opacity(strong)))
            } else {
                inside.fill(area, with: .color(Theme.bodyMuscle))
            }
            if fibres { inside.stroke(muscle.fibres.applying(place), with: .color(Theme.bodySkin.opacity(0.6)), lineWidth: 0.32 * scale) }
            // The gap that keeps each muscle apart from the next.
            inside.stroke(area, with: .color(Theme.bodySkin), style: StrokeStyle(lineWidth: 0.9 * scale, lineJoin: .round))
        }
    }

    struct Piece {
        let name: Muscle?
        let shape: Path
        let fibres: Path

        init(_ name: Muscle?, _ numbers: String) {
            let n = numbers.split(separator: " ").compactMap { Double($0) }
            let points = stride(from: 0, to: n.count - 1, by: 2).map { CGPoint(x: n[$0], y: n[$0 + 1]) }
            let a = Array(points[0..<4]), b = Array(points[4..<8])
            self.name = name
            shape = Path { p in
                p.move(to: a[0])
                p.addCurve(to: a[3], control1: a[1], control2: a[2])
                p.addLine(to: b[3])
                p.addCurve(to: b[0], control1: b[2], control2: b[1])
                p.closeSubpath()
            }
            // A fibre about every 2 units where the muscle is widest.
            let width = zip(a, b).map { abs($0.x - $1.x) + abs($0.y - $1.y) }.max() ?? 0
            let count = max(2, Int((width / 2.1).rounded()))
            fibres = Path { p in
                for i in 1..<count {
                    let t = Double(i) / Double(count)
                    let c = zip(a, b).map { CGPoint(x: $0.x + ($1.x - $0.x) * t, y: $0.y + ($1.y - $0.y) * t) }
                    p.move(to: c[0])
                    p.addCurve(to: c[3], control1: c[1], control2: c[2])
                }
            }
        }
    }

    static let front = BodyArt.front.map { Piece($0.0, $0.1) }
    static let back = BodyArt.back.map { Piece($0.0, $0.1) }
    static let frontSkin = skin(BodyArt.outline)
    static let backSkin = skin(BodyArt.outline + [BodyArt.seat])

    private static func skin(_ parts: [String]) -> Path {
        var out = Path()
        for part in parts {
            var rest = part.split(separator: " ")[...]
            func next() -> CGPoint {
                let x = Double(rest.removeFirst()) ?? 0, y = Double(rest.removeFirst()) ?? 0
                return CGPoint(x: x, y: y)
            }
            while let step = rest.popFirst() {
                switch step {
                case "M": out.move(to: next())
                case "L": out.addLine(to: next())
                case "C":
                    let a = next(), b = next(), end = next()
                    out.addCurve(to: end, control1: a, control2: b)
                default: out.closeSubpath()
                }
            }
        }
        return out
    }
}

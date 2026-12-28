import SwiftUI

/// Draws the companion. The app and the widget share it.
struct CompanionView: View {
    let home: Home
    let mood: Mood
    var stride = 0.0

    var body: some View {
        Canvas { context, size in
            let scale = min(size.width, size.height) / SnailArt.size
            context.translateBy(x: (size.width - SnailArt.size * scale) / 2, y: (size.height - SnailArt.size * scale) / 2)
            context.scaleBy(x: scale, y: scale)
            for piece in SnailArt.pieces(home: home, mood: mood, stride: stride) {
                let path = Path(piece.ops)
                if let fill = piece.fill { context.fill(path, with: .color(Color(hex: fill))) }
                if let stroke = piece.stroke {
                    context.stroke(path, with: .color(Color(hex: stroke)),
                                   style: StrokeStyle(lineWidth: piece.width, lineCap: .round, lineJoin: .round))
                }
            }
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityHidden(true)
    }
}

private extension Path {
    init(_ ops: [ArtPiece.Op]) {
        self.init()
        for op in ops {
            switch op {
            case .move(let a): move(to: a)
            case .line(let a): addLine(to: a)
            case .quad(let c, let a): addQuadCurve(to: a, control: c)
            case .cubic(let c, let d, let a): addCurve(to: a, control1: c, control2: d)
            case .ellipse(let r): addEllipse(in: r)
            case .rect(let r, let k): addRoundedRect(in: r, cornerSize: CGSize(width: k, height: k))
            case .close: closeSubpath()
            }
        }
    }
}

private extension Color {
    init(hex: UInt32) {
        self.init(.sRGB, red: Double(hex >> 16 & 0xFF) / 255, green: Double(hex >> 8 & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255)
    }
}

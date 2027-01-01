import SwiftUI

/// Draws the companion. The app and the widget share it.
struct CompanionView: View {
    let home: Home
    let mood: Mood
    var stride = 0.0

    var body: some View { Artwork(pieces: SnailArt.pieces(home: home, mood: mood, stride: stride)) }
}

/// A drawing on the 200 x 200 board.
struct Artwork: View {
    let pieces: [ArtPiece]

    var body: some View {
        Canvas { context, size in
            let scale = min(size.width, size.height) / SnailArt.size
            context.translateBy(x: (size.width - SnailArt.size * scale) / 2, y: (size.height - SnailArt.size * scale) / 2)
            context.scaleBy(x: scale, y: scale)
            context.draw(pieces)
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityHidden(true)
    }
}

/// One of the homes on its own, standing on the bottom edge.
struct HomeIcon: View {
    let home: Home

    var body: some View {
        Canvas { context, size in
            let scale = min(size.width, size.height) / 146
            context.scaleBy(x: scale, y: scale)
            context.translateBy(x: -9, y: -7)
            context.draw(SnailArt.pieces(homeOnly: home))
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityHidden(true)
    }
}

private extension GraphicsContext {
    func draw(_ pieces: [ArtPiece]) {
        for piece in pieces {
            let path = Path(piece.ops)
            if let color = piece.fill { fill(path, with: .color(Color(hex: color))) }
            if let color = piece.stroke {
                stroke(path, with: .color(Color(hex: color)),
                       style: StrokeStyle(lineWidth: piece.width, lineCap: .round, lineJoin: .round))
            }
        }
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

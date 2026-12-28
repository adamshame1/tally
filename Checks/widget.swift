import AppKit
import SwiftUI

// Draws the walking widget to a picture, so it can be looked at without a phone.
enum Theme { static let steps = Color(red: 0.60, green: 0.46, blue: 0.83) }
enum Prefs { static let defaultCompanionName = "Pip" }

@main
struct Draw {
    @MainActor static func main() throws {
        let sheet = HStack(spacing: 0) {
            ForEach([ColorScheme.light, .dark], id: \.self) { scheme in
                VStack(spacing: 12) {
                    ForEach([0, 2340, 5200, 7990, 12_480], id: \.self) { steps in
                        let walk = Walk(steps: steps, goal: 8000, name: nil)
                        HStack(spacing: 12) {
                            TrailSmall(walk: walk).padding(16).frame(width: 158, height: 158).background(scheme == .dark ? .black : .white)
                            // The narrowest iPhone's medium size.
                            TrailMedium(walk: walk).padding(16).frame(width: 292, height: 141).background(scheme == .dark ? .black : .white)
                            TrailMedium(walk: walk).padding(16).frame(width: 364, height: 170).background(scheme == .dark ? .black : .white)
                        }
                    }
                }
                .padding(12).background(.gray).environment(\.colorScheme, scheme)
            }
        }
        // Drawn into a bitmap by the processor, because GitHub's Intel Macs have no graphics chip.
        var image: CGImage?
        ImageRenderer(content: sheet).render { size, draw in
            guard let bitmap = CGContext(data: nil, width: Int(size.width), height: Int(size.height), bitsPerComponent: 8,
                                         bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                         bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return }
            draw(bitmap)
            image = bitmap.makeImage()
        }
        guard let image,
              let png = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]) else { fatalError("Nothing drawn") }
        try png.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
    }
}

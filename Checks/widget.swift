import AppKit
import SwiftUI

// Draws the walking widget to a picture, so it can be looked at without a phone.
enum Theme {
    static let steps = Color(red: 0.60, green: 0.46, blue: 0.83), eaten = Color(red: 0.9, green: 0.37, blue: 0.24)
    static let workout = Color(red: 0.31, green: 0.5, blue: 0.83), running = Color(red: 0.9, green: 0.66, blue: 0.17)
    static let movement = Color(red: 0.21, green: 0.65, blue: 0.6)
}
extension Double { var kcalText: String { rounded().formatted(.number.precision(.fractionLength(0))) } }
enum Prefs { static let defaultCompanionName = "Pip" }

@main
struct Draw {
    @MainActor static func main() throws {
        let goal = Macros(130, 220, 65, 25)
        let days = [NutritionBar.all(kcal: 0, target: 2000, eaten: Macros(), goal: goal),
                    NutritionBar.all(kcal: 1240, target: 2000, eaten: Macros(78, 121, 38, 14), goal: goal),
                    NutritionBar.all(kcal: 2310, target: 2000, eaten: Macros(142, 251, 80, 41), goal: goal),
                    NutritionBar.all(kcal: 900, target: nil, eaten: Macros(60, 90, 30, 10), goal: Macros(130, nil, nil, 25)), []]
        let sheet = HStack(spacing: 0) {
            ForEach([ColorScheme.light, .dark], id: \.self) { scheme in
                VStack(spacing: 12) {
                    ForEach([0, 2340, 5200, 7990, 12_480, 20_350], id: \.self) { steps in
                        let walk = Walk(steps: steps, goal: steps == 5200 ? 10_000 : 8000, name: nil)
                        HStack(spacing: 12) {
                            TrailSmall(walk: walk).padding(16).frame(width: 158, height: 158).background(Backdrop())
                            // The narrowest iPhone's medium size.
                            TrailMedium(walk: walk).padding(16).frame(width: 292, height: 141).background(Backdrop())
                            TrailMedium(walk: walk).padding(16).frame(width: 364, height: 170).background(Backdrop())
                        }
                    }
                    HStack(spacing: 12) {
                        ForEach(WidgetScene.allCases) { scene in
                            TrailSmall(walk: Walk(steps: 8600, goal: 8000, name: nil)).padding(16).frame(width: 158, height: 158).background(Backdrop(scene: scene))
                        }
                        ForEach([true, false], id: \.self) { ready in
                            ProjectTile(ready: ready).padding(16).frame(width: ready ? 158 : 141, height: ready ? 158 : 141).background(Navy()).environment(\.colorScheme, .dark)
                        }
                    }
                    HStack(spacing: 12) {
                        ForEach(days.indices, id: \.self) { day in
                            // The biggest and the smallest small widget.
                            let side = day == 1 ? 141.0 : 158
                            NutritionBars(bars: days[day], message: "Set nutrition goals on the Day screen.")
                                .padding(16).frame(width: side, height: side).background(Backdrop(ground: false))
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

import SwiftUI

/// One goal in the nutrition widget.
struct NutritionBar: Identifiable {
    let label: String
    let unit: String
    let eaten: Double
    let goal: Double
    let color: Color
    var isLimit = false

    var id: String { label }
    var share: Double { min(1, max(0, eaten / goal)) }
    var isOver: Bool { isLimit && eaten.rounded() > goal.rounded() }

    /// Leaves out anything without a goal.
    static func all(kcal: Double, target: Double?, eaten: Macros, goal: Macros?) -> [NutritionBar] {
        let grams: [(String, Double?, Double?, Color)] = [
            ("Protein", eaten.protein, goal?.protein, Theme.workout), ("Carbs", eaten.carbs, goal?.carbs, Theme.running),
            ("Fat", eaten.fat, goal?.fat, Theme.steps), ("Sugar", eaten.sugar, goal?.sugar, Theme.movement),
        ]
        var bars: [NutritionBar] = []
        if let target, target > 0 {
            bars.append(NutritionBar(label: "Calories", unit: "", eaten: kcal, goal: target, color: Theme.eaten, isLimit: true))
        }
        for (label, amount, goal, color) in grams {
            guard let goal, goal > 0 else { continue }
            bars.append(NutritionBar(label: label, unit: " g", eaten: amount ?? 0, goal: goal, color: color, isLimit: label == "Sugar"))
        }
        return bars
    }
}

struct NutritionBars: View {
    let bars: [NutritionBar]?
    let message: String

    var body: some View {
        if let bars, !bars.isEmpty {
            VStack(spacing: 0) {
                ForEach(bars) { bar in
                    if bar.id != bars.first?.id { Spacer(minLength: 2) }
                    row(bar)
                }
            }
        } else {
            Text(message).font(.callout).multilineTextAlignment(.center)
        }
    }

    private func row(_ bar: NutritionBar) -> some View {
        VStack(spacing: 2) {
            HStack(spacing: 4) {
                Text(bar.label).foregroundStyle(.secondary)
                Spacer(minLength: 0)
                Text("\(bar.eaten.kcalText)\(Text("/\(bar.goal.kcalText)\(bar.unit)").foregroundStyle(.secondary).fontWeight(.regular))")
                    .fontWeight(.semibold).monospacedDigit()
                    .foregroundStyle(bar.isOver ? Color.red : Color.primary)
            }
            .font(.caption2)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            GeometryReader { space in
                ZStack(alignment: .leading) {
                    Capsule().fill(.quaternary)
                    Capsule().fill(bar.isOver ? Color.red : bar.color).frame(width: space.size.width * bar.share)
                }
            }
            .frame(height: 5)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(bar.label): \(bar.eaten.kcalText) of \(bar.goal.kcalText)\(bar.unit)")
    }
}

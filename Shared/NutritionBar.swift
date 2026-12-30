import SwiftUI

/// One nutrition goal, as the widget and the Day screen show it.
struct NutritionBar: Identifiable {
    let label: String
    let unit: String
    let eaten: Double
    let goal: Double
    let color: Color
    var isLimit = false

    var id: String { label }
    /// Red once a limit is passed.
    var shown: Color { isOver ? .red : color }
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

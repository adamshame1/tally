import SwiftUI
import WidgetKit

/// Today's calories and nutrients against their goals.
struct NutritionWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "NutritionWidget", provider: Provider()) { entry in
            NutritionBars(bars: entry.today.map(bars), message: entry.today == nil
                ? "Open the app once to start." : "Set nutrition goals on the Day screen.")
                .containerBackground(for: .widget) { Backdrop(hills: false) }
                .widgetURL(URL(string: "tally://day"))
        }
        .configurationDisplayName("Nutrition goals")
        .description("Today's calories, protein, carbs, fat and sugar.")
        .supportedFamilies([.systemSmall])
    }

    private func bars(_ today: DaySnapshot) -> [NutritionBar] {
        NutritionBar.all(kcal: today.eaten, target: today.target, eaten: today.macros ?? Macros(), goal: today.profile.nutritionGoal)
    }
}

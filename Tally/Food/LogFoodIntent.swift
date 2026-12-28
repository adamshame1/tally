import AppIntents
import SwiftData
import WidgetKit

/// A Shortcuts action. Put it after "Ask Claude" to save what Claude worked out, without opening Tally.
struct LogFoodIntent: AppIntent {
    static let title: LocalizedStringResource = "Log Food from Claude"
    static let description = IntentDescription("Saves the foods in Claude's answer to today's log, with calories, protein, carbs, fat and sugar.")

    @Parameter(title: "Claude's answer")
    var answer: String

    static var parameterSummary: some ParameterSummary { Summary("Log food from \(\.$answer)") }

    enum Problem: Error, CustomLocalizedStringResourceConvertible {
        case nothingFound
        var localizedStringResource: LocalizedStringResource {
            "Nothing was logged. Claude's answer had no TALLY line. Check that the Ask Claude step includes the instructions from Tally's Settings."
        }
    }

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let foods = ClaudeText.foods(in: answer)
        guard !foods.isEmpty else { throw Problem.nothingFound }
        let context = FoodLog.container.mainContext
        for food in foods {
            context.insert(FoodEntry(name: food.name, kcal: food.kcal, eatenAt: .now, estimated: true, macros: food.macros))
        }
        try context.save()

        if var today = SharedStore.load()?.rolled(to: .now) {
            today.eaten += foods.reduce(0) { $0 + $1.kcal }
            today.macros = Macros.total([today.macros ?? Macros()] + foods.map(\.macros))
            SharedStore.save(today)
            WidgetCenter.shared.reloadAllTimelines()
        }
        let names = foods.map(\.name).formatted(.list(type: .and))
        let total = foods.reduce(0) { $0 + $1.kcal }.kcalText
        let macros = Macros.total(foods.map(\.macros)).text
        return .result(dialog: "Logged \(names): \(total) kcal. \(macros)")
    }
}

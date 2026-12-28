import Foundation
#if canImport(FoundationModels)
import FoundationModels

@available(iOS 26.0, *)
@Generable
struct CalorieGuess {
    @Guide(description: "Total kilocalories for the exact food and amount described", .range(0...3000))
    var kcal: Int
    @Guide(description: "Grams of protein", .range(0...300))
    var protein: Int
    @Guide(description: "Grams of carbohydrate, including sugar", .range(0...600))
    var carbs: Int
    @Guide(description: "Grams of fat", .range(0...300))
    var fat: Int
    @Guide(description: "Grams of sugar, never more than the carbohydrate", .range(0...400))
    var sugar: Int
}
#endif

/// Uses Apple's on-device model for foods the built-in list doesn't know.
/// Needs iOS 26 and an iPhone with Apple Intelligence turned on; nothing leaves the phone.
enum OnDeviceEstimator {
    static var isAvailable: Bool {
        #if canImport(FoundationModels)
        if #available(iOS 26.0, *) { return SystemLanguageModel.default.isAvailable }
        #endif
        return false
    }

    static func estimate(_ food: String) async -> (kcal: Double, macros: Macros)? {
        #if canImport(FoundationModels)
        if #available(iOS 26.0, *), isAvailable {
            let session = LanguageModelSession(instructions: """
                You estimate the calories and nutrients in food eaten in Singapore. Assume a normal adult \
                portion unless an amount is given. Reference points: chicken rice 617, \
                laksa 700, fishball noodle soup 372, kopi 113, one egg 72.
                """)
            let guess = try? await session.respond(to: "Food: \(food)", generating: CalorieGuess.self)
            return guess.map {
                let g = $0.content
                return (Double(g.kcal), Macros(Double(g.protein), Double(g.carbs), Double(g.fat), Double(min(g.sugar, g.carbs))))
            }
        }
        #endif
        return nil
    }
}

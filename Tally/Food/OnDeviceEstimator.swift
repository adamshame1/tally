import Foundation
#if canImport(FoundationModels)
import FoundationModels

@available(iOS 26.0, *)
@Generable
struct CalorieGuess {
    @Guide(description: "Total kilocalories for the exact food and amount described", .range(0...3000))
    var kcal: Int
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

    static func kcal(for food: String) async -> Double? {
        #if canImport(FoundationModels)
        if #available(iOS 26.0, *), isAvailable {
            let session = LanguageModelSession(instructions: """
                You estimate the calories in food eaten in Singapore. Assume a normal adult \
                portion unless an amount is given. Reference points: chicken rice 617, \
                laksa 700, fishball noodle soup 372, kopi 113, one egg 72.
                """)
            let guess = try? await session.respond(to: "Food: \(food)", generating: CalorieGuess.self)
            return guess.map { Double($0.content.kcal) }
        }
        #endif
        return nil
    }
}

import Foundation
import SwiftData

// Built twice by .github/workflows/build.yml: once with the food log from before nutrients (OLD), which writes a log,
// and once with the current one, which has to open that same log with nothing missing.
@main
struct Upgrade {
    @MainActor
    static func main() throws {
        let store = URL(fileURLWithPath: CommandLine.arguments[1])
        let container = try ModelContainer(for: FoodEntry.self, MealPhoto.self, configurations: ModelConfiguration(url: store))
        let context = container.mainContext
        #if OLD
        let photo = MealPhoto(image: Data([1, 2, 3]), thumbnail: Data([4]))
        context.insert(photo)
        for i in 0..<50 {
            let food = FoodEntry(name: "Food \(i)", kcal: Double(100 + i), eatenAt: Date(timeIntervalSince1970: Double(i) * 1000), estimated: i % 2 == 0)
            context.insert(food)
            if i < 2 { food.photos = [photo] }
        }
        try context.save()
        print("wrote 50 foods")
        #else
        let foods = try context.fetch(FetchDescriptor<FoodEntry>(sortBy: [SortDescriptor(\.eatenAt)]))
        precondition(foods.count == 50, "foods lost: \(foods.count) left")
        for (i, food) in foods.enumerated() {
            precondition(food.name == "Food \(i)" && food.kcal == Double(100 + i) && food.estimated == (i % 2 == 0))
            precondition(food.macros.isEmpty && food.photos.count == (i < 2 ? 1 : 0))
        }
        precondition(foods[0].photos[0].image == Data([1, 2, 3]))
        foods[0].macros = Macros(25, 76, 23, 3)
        try context.save()
        let again = try ModelContext(container).fetch(FetchDescriptor<FoodEntry>(sortBy: [SortDescriptor(\.eatenAt)]))
        precondition(again[0].macros == Macros(25, 76, 23, 3))
        print("all 50 foods and their photo are still there, and nutrients save")
        #endif
    }
}

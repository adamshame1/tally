import Foundation
import SwiftData

/// Moves the log between SwiftData and a `Backup`.
enum BackupStore {
    static func make(from context: ModelContext, profile: Profile) throws -> Backup {
        try context.save()
        let photos = try context.fetch(FetchDescriptor<MealPhoto>(sortBy: [SortDescriptor(\.addedAt)]))
        let foods = try context.fetch(FetchDescriptor<FoodEntry>(sortBy: [SortDescriptor(\.eatenAt)]))
        let weights = try context.fetch(FetchDescriptor<WeighIn>(sortBy: [SortDescriptor(\.day)]))
        var positions: [PersistentIdentifier: Int] = [:]
        for (position, photo) in photos.enumerated() { positions[photo.persistentModelID] = position }

        let saved = UserDefaults.standard
        var backup = Backup()
        backup.photos = photos.map { Backup.Photo(image: $0.image, thumbnail: $0.thumbnail, addedAt: $0.addedAt) }
        backup.foods = foods.map { food in
            Backup.Food(name: food.name, kcal: food.kcal, eatenAt: food.eatenAt, estimated: food.estimated,
                        photos: food.sortedPhotos.compactMap { positions[$0.persistentModelID] },
                        macros: food.macros.isEmpty ? nil : food.macros)
        }
        backup.weights = weights.map { Backup.Weight(day: $0.day, kg: $0.kg) }
        backup.profile = profile
        backup.stepGoal = saved.object(forKey: Prefs.stepGoal) as? Int
        backup.companionName = saved.string(forKey: Prefs.companionName)
        backup.appearance = saved.string(forKey: Prefs.appearance)
        let lifts = LiftStore.saved()
        backup.lifts = lifts.isEmpty ? nil : lifts
        let products = OwnFoods.saved()
        backup.products = products.isEmpty ? nil : products
        return backup
    }

    /// Adds what's missing and says what it added.
    @MainActor
    static func restore(from url: URL, into context: ModelContext, profile: ProfileStore) throws -> String {
        let allowed = url.startAccessingSecurityScopedResource()
        defer { if allowed { url.stopAccessingSecurityScopedResource() } }
        let backup = try Backup.decode(Data(contentsOf: url))
        // So a failed import can be undone without losing anything else.
        try context.save()

        let logged = try context.fetch(FetchDescriptor<FoodEntry>())
        let missing = backup.foods(missingFrom: logged.map {
            Backup.FoodKey(name: $0.name, kcal: $0.kcal, eatenAt: $0.eatenAt)
        })
        var photos: [Int: MealPhoto] = [:]
        for old in missing {
            let food = FoodEntry(name: old.name, kcal: old.kcal, eatenAt: old.eatenAt, estimated: old.estimated,
                                 macros: old.macros ?? Macros())
            context.insert(food)
            var own: [MealPhoto] = []
            for position in old.photos {
                if let made = photos[position] { own.append(made); continue }
                let source = backup.photos[position]
                let photo = MealPhoto(image: source.image, thumbnail: source.thumbnail, addedAt: source.addedAt)
                context.insert(photo)
                photos[position] = photo
                own.append(photo)
            }
            food.photos = own
        }

        // A weight already typed for a day stays.
        let calendar = Calendar.current
        var days = Set(try context.fetch(FetchDescriptor<WeighIn>()).map { calendar.startOfDay(for: $0.day) })
        var weights = 0
        for old in backup.weights where days.insert(calendar.startOfDay(for: old.day)).inserted {
            context.insert(WeighIn(day: calendar.startOfDay(for: old.day), kg: old.kg))
            weights += 1
        }
        try context.save()

        profile.value = backup.profile(over: profile.value)
        let saved = UserDefaults.standard
        if let goal = backup.stepGoal { saved.set(goal, forKey: Prefs.stepGoal) }
        if let name = backup.companionName { saved.set(name, forKey: Prefs.companionName) }
        if let look = backup.appearance { saved.set(look, forKey: Prefs.appearance) }

        // What's already here wins, as with weigh-ins.
        let known = LiftStore.shared.lifts
        if let lifts = backup.lifts { try LiftStore.shared.add(LiftMath.merged(lifts, with: known)) }

        if let products = backup.products { try OwnFoods.shared.add(products.filter { OwnFoods.shared.food($0.id) == nil }) }

        return "Added \(Backup.summary(foods: missing.count, photos: photos.count, weights: weights)). "
            + "The backup contains \(Backup.summary(foods: backup.foods.count, photos: backup.photos.count, weights: backup.weights.count))."
    }
}

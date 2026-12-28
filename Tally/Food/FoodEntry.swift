import Foundation
import SwiftData

@Model
final class FoodEntry {
    var name: String
    var kcal: Double
    var eatenAt: Date
    var estimated: Bool
    /// Foods saved together share the same photos.
    @Relationship(inverse: \MealPhoto.foods) var photos: [MealPhoto] = []

    init(name: String, kcal: Double, eatenAt: Date, estimated: Bool) {
        self.name = name
        self.kcal = kcal
        self.eatenAt = eatenAt
        self.estimated = estimated
    }
}

@Model
final class MealPhoto {
    @Attribute(.externalStorage) var image: Data
    var thumbnail: Data
    var addedAt: Date
    var foods: [FoodEntry] = []

    init(image: Data, thumbnail: Data, addedAt: Date = .now) {
        self.image = image
        self.thumbnail = thumbnail
        self.addedAt = addedAt
    }
}

extension FoodEntry {
    var sortedPhotos: [MealPhoto] { photos.sorted { $0.addedAt < $1.addedAt } }

    /// Takes a photo off this food, and deletes it when no other food uses it.
    func remove(_ photo: MealPhoto, in context: ModelContext) {
        if photo.foods.contains(where: { $0 !== self }) {
            photos.removeAll { $0 === photo }
        } else {
            context.delete(photo)
        }
    }

    func delete(in context: ModelContext) {
        for photo in sortedPhotos { remove(photo, in: context) }
        context.delete(self)
    }
}

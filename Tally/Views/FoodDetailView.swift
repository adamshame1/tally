import SwiftData
import SwiftUI

/// Fix a logged food, or add photos to it later.
struct FoodDetailView: View {
    @Bindable var food: FoodEntry
    @Environment(\.modelContext) private var context
    @State private var loadingPhotos = false

    /// Stays on the same day, so the food doesn't leave the list while it's open.
    private var times: ClosedRange<Date> {
        let start = Calendar.current.startOfDay(for: food.eatenAt)
        let end = Calendar.current.date(byAdding: .day, value: 1, to: start)?.addingTimeInterval(-1) ?? food.eatenAt
        return start...max(end, food.eatenAt)
    }

    var body: some View {
        Form {
            Section {
                TextField("Food", text: $food.name)
                LabeledContent("Calories") {
                    NumberField(title: "kcal", value: Binding(
                        get: { food.kcal },
                        set: { if let kcal = $0, abs(kcal - food.kcal) > 0.01 { food.kcal = kcal; food.estimated = false } }
                    ))
                    .multilineTextAlignment(.trailing)
                }
                DatePicker("Time", selection: $food.eatenAt, in: times, displayedComponents: .hourAndMinute)
            }

            Section {
                MacroFields(macros: Binding(get: { food.macros }, set: { if $0 != food.macros { food.macros = $0 } }))
            } header: {
                Text("Nutrition")
            } footer: {
                if food.estimated, !food.macros.isEmpty { Text("Estimates. Change any that you know better.") }
            }

            Section("Photos") {
                ForEach(food.sortedPhotos) { photo in
                    if let image = UIImage(data: photo.image) {
                        Image(uiImage: image).resizable().scaledToFit()
                            .clipShape(RoundedRectangle(cornerRadius: 10))
                            .accessibilityLabel("Meal photo")
                            .swipeActions {
                                Button("Delete", role: .destructive) { food.remove(photo, in: context) }
                            }
                            .contextMenu {
                                Button("Delete photo", systemImage: "trash", role: .destructive) {
                                    food.remove(photo, in: context)
                                }
                            }
                    }
                }
                AddPhotoButtons(loading: $loadingPhotos) { new in
                    let photo = MealPhoto(image: new.image, thumbnail: new.thumbnail)
                    context.insert(photo)
                    food.photos.append(photo)
                }
            }
        }
        .navigationTitle("Food")
        .navigationBarTitleDisplayMode(.inline)
        .scrollDismissesKeyboard(.interactively)
    }
}

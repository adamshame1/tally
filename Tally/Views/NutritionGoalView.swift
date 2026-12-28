import SwiftUI

/// Daily goals for calories, protein, carbs, fat and sugar.
struct NutritionGoalView: View {
    @Environment(HealthStore.self) private var health
    @Environment(ProfileStore.self) private var profile

    var body: some View {
        @Bindable var profile = profile
        let plan = WeightPlan.make(for: profile.value, active: health.usualActive, now: .now).target
        Form {
            Section {
                LabeledContent("Calories") {
                    HStack {
                        NumberField(title: plan?.kcalText ?? "–", value: $profile.value.kcalGoal)
                            .multilineTextAlignment(.trailing)
                            .accessibilityLabel("Calories")
                        Text("kcal").foregroundStyle(.secondary)
                    }
                }
                MacroFields(macros: Binding(
                    get: { profile.value.nutritionGoal ?? Macros() },
                    set: { profile.value.nutritionGoal = $0.isEmpty ? nil : $0 }
                ))
            } header: {
                Text("Each day")
            } footer: {
                VStack(alignment: .leading, spacing: 8) {
                    if let kcal = profile.value.nutritionGoal.flatMap(NutritionGoal.kcal) {
                        Text("Your protein, carbs and fat add up to about \(kcal.kcalText) kcal.")
                    }
                    if let plan { Text("Leave calories blank to use your weight goal, \(plan.kcalText) kcal.") }
                    if let kcal = profile.value.kcalGoal, let sex = profile.value.sex, kcal < WeightPlan.minimum(sex) {
                        Text("That's below the usual safe minimum of \(WeightPlan.minimum(sex).kcalText) kcal a day.")
                    }
                    Text("Sugar is a limit, and part of the carbs. Leave anything blank to have no goal for it.")
                }
            }

            Section {
                let suggestion = NutritionGoal.suggest(for: profile.value, active: health.usualActive, now: .now)
                Button("Suggest protein, carbs, fat and sugar") { profile.value.nutritionGoal = suggestion }
                    .disabled(suggestion == nil)
                if suggestion == nil {
                    Text("Suggestions are for adults, and need your sex, birth year, height and weight in Settings.")
                        .font(.subheadline).foregroundStyle(.secondary)
                }
            } footer: {
                Text("Based on your calories and weight: 1.6 g of protein per kg and at least \(NutritionGoal.leastProtein.kcalText) g, 30% of calories from fat, and the rest from carbs. The sugar limit is 5% of calories, the World Health Organization's stricter advice for added sugars. Sugar in whole fruit and milk counts here too, so going over from those is fine. Ask a doctor or dietitian first if you have a health condition such as kidney disease or diabetes.")
            }
        }
        .navigationTitle("Nutrition goals")
        .navigationBarTitleDisplayMode(.inline)
        .scrollDismissesKeyboard(.interactively)
        .task { await health.loadUsualActive() }
    }
}

/// One nutrient against its goal.
struct NutrientRow: View {
    let label: String
    let eaten: Double?
    let goal: Double?
    let isLimit: Bool

    var body: some View {
        if let goal, goal > 0 {
            let amount = eaten ?? 0
            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .firstTextBaseline) {
                    Text(label)
                    Spacer()
                    Text("\(amount.kcalText) of \(goal.kcalText) g").monospacedDigit()
                }
                ProgressView(value: min(1, amount / goal))
                    .tint(isLimit && amount.rounded() > goal.rounded() ? Theme.eaten : Theme.movement)
                Text(NutritionGoal.progress(amount, of: goal, isLimit: isLimit))
                    .font(.subheadline).foregroundStyle(.secondary)
            }
            .accessibilityElement(children: .combine)
        } else {
            LabeledContent(label) { Text(eaten.map { "\($0.kcalText) g" } ?? "–").monospacedDigit() }
        }
    }
}

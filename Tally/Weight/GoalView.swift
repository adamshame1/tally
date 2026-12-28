import SwiftUI

/// The weight loss calculator.
struct GoalView: View {
    @Environment(HealthStore.self) private var health
    @Environment(ProfileStore.self) private var profile

    var body: some View {
        @Bindable var profile = profile
        Form {
            Section {
                LabeledContent("Current weight", value: profile.value.weightKg.map { "\($0.kgText) kg" } ?? "Not set")
                LabeledContent("Goal weight (kg)") {
                    NumberField(title: "Not set", value: $profile.value.goalKg).multilineTextAlignment(.trailing)
                }
                Picker("Lose per week", selection: Binding(
                    get: { profile.value.weeklyLossKg ?? WeightPlan.defaultPace },
                    set: { profile.value.weeklyLossKg = $0 }
                )) {
                    ForEach(WeightPlan.paces, id: \.self) { Text("\($0.formatted()) kg").tag($0) }
                }
            }

            if profile.value.goalKg != nil {
                result(WeightPlan.make(for: profile.value, active: health.usualActive, now: .now))
            }
        }
        .navigationTitle("Weight goal")
        .navigationBarTitleDisplayMode(.inline)
        .scrollDismissesKeyboard(.interactively)
        .task { await health.loadUsualActive() }
    }

    @ViewBuilder private func result(_ outcome: WeightPlan.Outcome) -> some View {
        switch outcome {
        case .needsDetails:
            Section { Text("Fill in your sex, birth year, height and weight in Settings to see your calories.") }
        case .under18:
            Section { Text("This calculator is for adults. A doctor or dietitian can help you plan while you're still growing.") }
        case .goalTooLow(let lowest):
            Section { Text("That's below the healthy range for your height. Choose \(lowest.kgText) kg or more.") }
        case .reached(let kcal):
            Section {
                calories(kcal)
            } footer: {
                Text("You're at or below your goal. This amount keeps your weight about steady.")
            }
        case .ready(let plan):
            Section {
                calories(plan.target)
                LabeledContent("You usually burn", value: "\(plan.burned.kcalText) kcal")
                LabeledContent("Expected loss", value: "\(plan.weeklyLoss.formatted(.number.precision(.fractionLength(0...2)))) kg a week")
                if let finish = plan.finish {
                    LabeledContent("Reach goal around", value: finish.formatted(.dateTime.month(.wide).year()))
                }
            } footer: {
                VStack(alignment: .leading, spacing: 8) {
                    if plan.finish == nil {
                        Text("You're at the minimum safe amount, so eating less isn't the way to go. Moving more will help.")
                    } else if plan.slowed {
                        Text("This is slower than you picked, to keep you above a safe minimum and under 1% of your weight a week.")
                    }
                    Text(health.usualActive == nil
                         ? "Assumes a mostly seated day until Apple Health has 3 days of activity."
                         : "Based on your activity over the last 14 days. It updates as your weight and activity change.")
                    Text("An estimate for healthy adults. Check with a doctor first if you're pregnant, breastfeeding, or have a health condition or a history of an eating disorder.")
                }
            }
        }
    }

    private func calories(_ kcal: Double) -> some View {
        LabeledContent("Eat per day") {
            Text("\(kcal.kcalText) kcal")
                .font(.title.weight(.semibold)).fontWidth(.condensed).monospacedDigit()
                .foregroundStyle(Theme.eaten)
        }
    }
}

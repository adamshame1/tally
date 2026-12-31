import SwiftUI

struct NutritionBars: View {
    let bars: [NutritionBar]?
    let message: String

    var body: some View {
        if let bars, !bars.isEmpty {
            VStack(spacing: 0) {
                ForEach(bars) { bar in
                    if bar.id != bars.first?.id { Spacer(minLength: 2) }
                    row(bar)
                }
            }
        } else {
            Text(message).font(.callout).multilineTextAlignment(.center)
        }
    }

    private func row(_ bar: NutritionBar) -> some View {
        VStack(spacing: 2) {
            HStack(spacing: 4) {
                Text(bar.label).foregroundStyle(.secondary)
                Spacer(minLength: 0)
                Text("\(bar.eaten.kcalText)\(Text("/\(bar.goal.kcalText)\(bar.unit)").foregroundStyle(.secondary).fontWeight(.regular))")
                    .fontWeight(.semibold).monospacedDigit()
                    .foregroundStyle(bar.isOver ? Color.red : Color.primary)
            }
            .font(.caption2)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            GeometryReader { space in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.primary.opacity(0.14))
                    Capsule().fill(bar.shown).frame(width: space.size.width * bar.share)
                }
            }
            .frame(height: 5)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(bar.label): \(bar.eaten.kcalText) of \(bar.goal.kcalText)\(bar.unit)")
    }
}

import Foundation
import SwiftData

/// A morning weight typed into Tally. One per day.
@Model
final class WeighIn {
    var day: Date
    var kg: Double

    init(day: Date, kg: Double) {
        self.day = day
        self.kg = kg
    }

    /// Replaces the day's weight, or removes it when `kg` is nil, then uses the
    /// newest weight for the resting calorie estimate.
    @MainActor
    static func set(_ kg: Double?, on date: Date, in context: ModelContext, health: HealthStore, profile: ProfileStore) {
        let day = Calendar.current.startOfDay(for: date)
        let all = (try? context.fetch(FetchDescriptor<WeighIn>())) ?? []
        var kept: [(date: Date, kg: Double)] = []
        for old in all {
            if Calendar.current.isDate(old.day, inSameDayAs: day) {
                context.delete(old)
            } else {
                kept.append((date: old.day, kg: old.kg))
            }
        }
        if let kg {
            context.insert(WeighIn(day: day, kg: kg))
            kept.append((date: day, kg: kg))
        }
        if let newest = WeightMath.daily(typed: kept, health: health.weights).last {
            profile.value.weightKg = newest.kg
        }
    }
}

extension Double {
    /// "71.4"
    var kgText: String { formatted(.number.precision(.fractionLength(1))) }
}

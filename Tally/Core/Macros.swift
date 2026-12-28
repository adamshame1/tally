import Foundation

/// Grams of each nutrient. Nil means unknown, which is not the same as zero.
struct Macros: Codable, Hashable {
    var protein: Double?
    var carbs: Double?
    var fat: Double?
    /// Part of the carbs, not on top of them.
    var sugar: Double?

    init(_ protein: Double? = nil, _ carbs: Double? = nil, _ fat: Double? = nil, _ sugar: Double? = nil) {
        self.protein = protein
        self.carbs = carbs
        self.fat = fat
        self.sugar = sugar
    }

    static let fields: [(label: String, path: WritableKeyPath<Macros, Double?>)] = [
        ("Protein", \.protein), ("Carbs", \.carbs), ("Fat", \.fat), ("Sugar", \.sugar),
    ]

    var isEmpty: Bool { self == Macros() }
    var isComplete: Bool { Self.fields.allSatisfy { self[keyPath: $0.path] != nil } }

    /// "Protein 25 g, Carbs 76 g". Leaves out what isn't known.
    var text: String {
        Self.fields.compactMap { field in
            self[keyPath: field.path].map { "\(field.label) \(Int($0.rounded())) g" }
        }.joined(separator: ", ")
    }

    static func * (macros: Macros, amount: Double) -> Macros {
        var out = macros
        for field in fields { out[keyPath: field.path] = macros[keyPath: field.path].map { $0 * amount } }
        return out
    }

    /// Adds what is known. A nutrient no food lists stays unknown.
    static func total(_ all: [Macros]) -> Macros {
        var out = Macros()
        for field in fields {
            let known = all.compactMap { $0[keyPath: field.path] }
            if !known.isEmpty { out[keyPath: field.path] = known.reduce(0, +) }
        }
        return out
    }
}

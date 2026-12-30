import Foundation

/// Everything typed into Tally, in one file. Steps and workouts aren't here because they live in Apple Health.
struct Backup: Codable, Equatable {
    struct Food: Codable, Equatable {
        var name: String
        var kcal: Double
        var eatenAt: Date
        var estimated: Bool
        /// Positions in `photos`. Foods saved together point at the same ones.
        var photos: [Int]
        /// Missing in backups made before nutrients were added.
        var macros: Macros?

        var key: FoodKey { FoodKey(name: name, kcal: kcal, eatenAt: eatenAt) }
    }

    struct Photo: Codable, Equatable {
        var image: Data
        var thumbnail: Data
        var addedAt: Date
    }

    struct Weight: Codable, Equatable {
        var day: Date
        var kg: Double
    }

    /// What makes two logged foods the same one.
    struct FoodKey: Hashable {
        var name: String
        var kcal: Double
        var eatenAt: Date
    }

    enum Problem: LocalizedError {
        case unreadable, tooNew
        var errorDescription: String? {
            switch self {
            case .unreadable: return "That file isn't a Tally backup, or it's damaged."
            case .tooNew: return "That backup was made by a newer version of Tally. Update this one first."
            }
        }
    }

    private static let currentVersion = 1

    var version = Backup.currentVersion
    var foods: [Food] = []
    var photos: [Photo] = []
    var weights: [Weight] = []
    var profile = Profile()
    var stepGoal: Int?
    var companionName: String?
    var appearance: String?
    /// Sessions imported from Hevy. Missing in backups made before the Training tab.
    var lifts: [Lift]?
    /// Products typed in from their label. Missing in older backups.
    var products: [PackagedFood]?

    func encoded() throws -> Data {
        let encoder = PropertyListEncoder()
        encoder.outputFormat = .binary
        return try encoder.encode(self)
    }

    static func decode(_ data: Data) throws -> Backup {
        guard let backup = try? PropertyListDecoder().decode(Backup.self, from: data),
              backup.foods.allSatisfy({ $0.photos.allSatisfy(backup.photos.indices.contains) })
        else { throw Problem.unreadable }
        guard backup.version <= currentVersion else { throw Problem.tooNew }
        return backup
    }

    /// Foods not logged yet. Counts copies, so two identical foods in one meal are both kept.
    func foods(missingFrom existing: [FoodKey]) -> [Food] {
        var left = Dictionary(existing.map { ($0, 1) }, uniquingKeysWith: +)
        return foods.filter { food in
            guard let count = left[food.key], count > 0 else { return true }
            left[food.key] = count - 1
            return false
        }
    }

    /// Body details from the backup win; anything it lacks stays as it is.
    func profile(over current: Profile) -> Profile {
        Profile(sex: profile.sex ?? current.sex, birthYear: profile.birthYear ?? current.birthYear,
                heightCm: profile.heightCm ?? current.heightCm, weightKg: profile.weightKg ?? current.weightKg,
                goalKg: profile.goalKg ?? current.goalKg, weeklyLossKg: profile.weeklyLossKg ?? current.weeklyLossKg,
                kcalGoal: profile.kcalGoal ?? current.kcalGoal, nutritionGoal: profile.nutritionGoal ?? current.nutritionGoal)
    }

    static func summary(foods: Int, photos: Int, weights: Int) -> String {
        func count(_ n: Int, _ word: String) -> String { "\(n) \(word)\(n == 1 ? "" : "s")" }
        return "\(count(foods, "food")), \(count(photos, "photo")) and \(count(weights, "weigh-in"))"
    }
}

/// Names of automatic backup files, such as "Tally auto 3F9A 2026-03-04.plist".
enum BackupNames {
    static let keep = 3

    static func name(on date: Date, copy: String, calendar: Calendar = .current) -> String {
        let d = calendar.dateComponents([.year, .month, .day], from: date)
        return prefix(copy) + String(format: "%04d-%02d-%02d", d.year ?? 0, d.month ?? 0, d.day ?? 0) + ".plist"
    }

    /// This copy's files past the newest few. Never names any other file in the folder.
    static func outdated(_ names: [String], copy: String) -> [String] {
        let own = names.filter {
            $0.hasPrefix(prefix(copy)) && $0.hasSuffix(".plist") && $0.count == prefix(copy).count + 16
        }
        return Array(own.sorted().dropLast(keep))
    }

    private static func prefix(_ copy: String) -> String { "Tally auto \(copy) " }
}

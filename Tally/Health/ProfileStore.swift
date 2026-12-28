import Foundation
import Observation

/// Body details, saved on this phone only.
@Observable
final class ProfileStore {
    private static let key = "profile"

    var value: Profile {
        didSet { UserDefaults.standard.set(try? JSONEncoder().encode(value), forKey: Self.key) }
    }

    init() {
        value = UserDefaults.standard.data(forKey: Self.key)
            .flatMap { try? JSONDecoder().decode(Profile.self, from: $0) } ?? Profile()
    }

    /// Fills blanks only, so anything typed by hand stays.
    func fillBlanks(from other: Profile) {
        var p = value
        p.sex = p.sex ?? other.sex
        p.birthYear = p.birthYear ?? other.birthYear
        p.heightCm = p.heightCm ?? other.heightCm
        p.weightKg = p.weightKg ?? other.weightKg
        if p != value { value = p }
    }
}

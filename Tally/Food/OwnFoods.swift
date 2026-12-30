import Foundation
import Observation

/// Products typed in from their label, so the next scan finds them. In a file of their own and in every backup.
@Observable
final class OwnFoods {
    static let shared = OwnFoods()
    private(set) var all: [PackagedFood]
    private static let file = URL.applicationSupportDirectory.appendingPathComponent("products.json")

    private init() { all = Self.saved() }

    static func saved() -> [PackagedFood] {
        guard let data = try? Data(contentsOf: file) else { return [] }
        return (try? JSONDecoder().decode([PackagedFood].self, from: data)) ?? []
    }

    func food(_ code: String) -> PackagedFood? { all.first { $0.id == code } }

    /// A product with the same barcode is replaced.
    func add(_ new: [PackagedFood]) throws {
        let codes = Set(new.map(\.id))
        let merged = new + all.filter { !codes.contains($0.id) }
        try FileManager.default.createDirectory(at: .applicationSupportDirectory, withIntermediateDirectories: true)
        try JSONEncoder().encode(merged).write(to: Self.file, options: .atomic)
        all = merged
    }
}

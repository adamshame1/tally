import Foundation
import Observation

/// Imported Hevy sessions, in a file of their own so the food log's storage doesn't change.
@Observable
final class LiftStore {
    static let shared = LiftStore()

    private(set) var lifts: [Lift]
    /// What the last import did, shown once.
    var result: String?

    private static let file = URL.applicationSupportDirectory.appendingPathComponent("lifts.json")

    private init() { lifts = Self.saved() }

    /// Read from the file, so it's safe to call from any thread.
    static func saved() -> [Lift] {
        guard let data = try? Data(contentsOf: file) else { return [] }
        if let lifts = try? JSONDecoder().decode([Lift].self, from: data) { return lifts }
        // Never overwrite a log that can't be read.
        try? FileManager.default.moveItem(at: file, to: file.deletingLastPathComponent()
            .appendingPathComponent("lifts unreadable \(Int(Date.now.timeIntervalSince1970)).json"))
        return []
    }

    /// Returns how many sessions weren't here before.
    @discardableResult
    func add(_ new: [Lift]) throws -> Int {
        let merged = LiftMath.merged(lifts, with: new)
        try FileManager.default.createDirectory(at: .applicationSupportDirectory, withIntermediateDirectories: true)
        try JSONEncoder().encode(merged).write(to: Self.file, options: .atomic)
        let added = merged.count - lifts.count
        lifts = merged
        return added
    }

    func importHevy(_ url: URL) {
        let allowed = url.startAccessingSecurityScopedResource()
        defer { if allowed { url.stopAccessingSecurityScopedResource() } }
        do {
            let added = try add(HevyFile.lifts(from: Data(contentsOf: url)))
            result = "Added \(added) \(added == 1 ? "workout" : "workouts"). You now have \(lifts.count) in total."
        } catch {
            result = error.localizedDescription
        }
    }

    #if DEBUG
    func show(_ samples: [Lift]) { lifts = samples }
    #endif
}

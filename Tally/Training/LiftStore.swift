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

    private static let folderKey = "hevyFolder"
    /// The folder exports are saved in. nil until one is chosen.
    private(set) var folderName = UserDefaults.standard.string(forKey: "hevyFolderName")

    func choose(folder url: URL) {
        let allowed = url.startAccessingSecurityScopedResource()
        defer { if allowed { url.stopAccessingSecurityScopedResource() } }
        do {
            UserDefaults.standard.set(try url.bookmarkData(), forKey: Self.folderKey)
            UserDefaults.standard.set(url.lastPathComponent, forKey: "hevyFolderName")
            folderName = url.lastPathComponent
            importNewest()
        } catch {
            result = error.localizedDescription
        }
    }

    /// Finds the newest export in the chosen folder and imports it.
    func importNewest() {
        do {
            guard let bookmark = UserDefaults.standard.data(forKey: Self.folderKey) else { return }
            var stale = false
            let folder = try URL(resolvingBookmarkData: bookmark, bookmarkDataIsStale: &stale)
            let allowed = folder.startAccessingSecurityScopedResource()
            defer { if allowed { folder.stopAccessingSecurityScopedResource() } }
            if stale, let fresh = try? folder.bookmarkData() { UserDefaults.standard.set(fresh, forKey: Self.folderKey) }
            let keys: Set<URLResourceKey> = [.addedToDirectoryDateKey, .contentModificationDateKey]
            let files = try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: Array(keys))
            let newest = HevyFile.newest(files.map { file in
                let dates = try? file.resourceValues(forKeys: keys)
                return (file.lastPathComponent, dates?.addedToDirectoryDate ?? dates?.contentModificationDate ?? .distantPast)
            })
            guard let file = files.first(where: { $0.lastPathComponent == newest }) else {
                result = "There's no workout_data file in \(folder.lastPathComponent). Save Hevy's export there, or change the folder."
                return
            }
            importHevy(file)
        } catch {
            result = "The folder can't be opened. Choose it again with Change folder. (\(error.localizedDescription))"
        }
    }

    func importHevy(_ url: URL) {
        let allowed = url.startAccessingSecurityScopedResource()
        defer { if allowed { url.stopAccessingSecurityScopedResource() } }
        do {
            // Coordinated, so a file still in iCloud is downloaded first.
            var data: Result<Data, Error> = .failure(CocoaError(.fileReadUnknown)), problem: NSError?
            NSFileCoordinator().coordinate(readingItemAt: url, options: .withoutChanges, error: &problem) { safe in data = Result { try Data(contentsOf: safe) } }
            if let problem { throw problem }
            let added = try add(HevyFile.lifts(from: data.get()))
            result = added == 0 ? "No new workouts in \(url.lastPathComponent). You have \(lifts.count) in total."
                : "Added \(added) \(added == 1 ? "workout" : "workouts") from \(url.lastPathComponent). You now have \(lifts.count) in total."
        } catch {
            result = error.localizedDescription
        }
    }

    #if DEBUG
    func show(_ samples: [Lift]) { lifts = samples }
    #endif
}

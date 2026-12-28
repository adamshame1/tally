import Foundation
import Observation
import SwiftData

/// Saves a backup once a day to a folder the user picked.
@MainActor
@Observable
final class AutoBackup {
    private(set) var folderName: String?
    private(set) var lastBackup: Date?
    private(set) var problem: String?
    private(set) var working = false

    private static let folderKey = "backupFolder", lastKey = "backupLast", copyKey = "backupCopy"
    private let saved = UserDefaults.standard

    init() {
        lastBackup = saved.object(forKey: Self.lastKey) as? Date
        if saved.data(forKey: Self.folderKey) != nil {
            folderName = (try? folder())?.lastPathComponent ?? "Unavailable"
        }
    }

    func choose(_ url: URL) throws {
        let allowed = url.startAccessingSecurityScopedResource()
        defer { if allowed { url.stopAccessingSecurityScopedResource() } }
        saved.set(try url.bookmarkData(), forKey: Self.folderKey)
        folderName = url.lastPathComponent
        problem = nil
    }

    /// Leaves the files already saved where they are.
    func turnOff() {
        saved.removeObject(forKey: Self.folderKey)
        saved.removeObject(forKey: Self.lastKey)
        folderName = nil
        lastBackup = nil
        problem = nil
    }

    func run(context: ModelContext, profile: Profile, force: Bool = false) async {
        guard folderName != nil, !working else { return }
        if !force, let lastBackup, Calendar.current.isDateInToday(lastBackup) { return }
        working = true
        defer { working = false }
        do {
            try context.save()
            let target = try folder()
            let container = context.container
            let id = copyID
            let name = BackupNames.name(on: .now, copy: id)
            // Photos can make this slow, so it stays off the main thread.
            try await Task.detached(priority: .utility) {
                let backup = try BackupStore.make(from: ModelContext(container), profile: profile)
                try Self.write(backup.encoded(), named: name, copy: id, to: target)
            }.value
            lastBackup = .now
            saved.set(lastBackup, forKey: Self.lastKey)
            problem = nil
        } catch {
            problem = "Automatic backup failed. Choose the folder again in Settings. (\(error.localizedDescription))"
        }
    }

    /// Marks this copy of the app's files, so another copy sharing the folder can't replace them.
    private var copyID: String {
        if let known = saved.string(forKey: Self.copyKey) { return known }
        let new = String(UUID().uuidString.prefix(4))
        saved.set(new, forKey: Self.copyKey)
        return new
    }

    private func folder() throws -> URL {
        guard let bookmark = saved.data(forKey: Self.folderKey) else { throw CocoaError(.fileNoSuchFile) }
        var stale = false
        let url = try URL(resolvingBookmarkData: bookmark, bookmarkDataIsStale: &stale)
        if stale { try? choose(url) }
        return url
    }

    nonisolated private static func write(_ data: Data, named name: String, copy: String, to folder: URL) throws {
        let allowed = folder.startAccessingSecurityScopedResource()
        defer { if allowed { folder.stopAccessingSecurityScopedResource() } }
        try data.write(to: folder.appendingPathComponent(name), options: .atomic)
        // The new file is safe by now. Failing to tidy up isn't worth reporting.
        let names = (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []
        for old in BackupNames.outdated(names, copy: copy) {
            try? FileManager.default.removeItem(at: folder.appendingPathComponent(old))
        }
    }
}

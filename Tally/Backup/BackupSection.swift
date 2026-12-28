import SwiftData
import SwiftUI
import UniformTypeIdentifiers

private struct BackupFile: FileDocument {
    static let readableContentTypes: [UTType] = [.propertyList]
    let data: Data

    init(data: Data) { self.data = data }

    init(configuration: ReadConfiguration) throws {
        guard let data = configuration.file.regularFileContents else { throw Backup.Problem.unreadable }
        self.data = data
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}

/// The Backup part of Settings.
struct BackupSection: View {
    @Environment(\.modelContext) private var context
    @Environment(ProfileStore.self) private var profile
    @Environment(AutoBackup.self) private var auto
    @State private var file: BackupFile?
    @State private var exporting = false
    @State private var importing = false
    @State private var choosingFolder = false
    @State private var exported = ""
    @State private var title = ""
    @State private var details = ""
    @State private var showingResult = false

    var body: some View {
        Section {
            if let folder = auto.folderName {
                LabeledContent("Folder", value: folder)
                LabeledContent("Last backup", value: auto.lastBackup?.formatted(date: .abbreviated, time: .shortened) ?? "Not yet")
                if let problem = auto.problem { Text(problem).foregroundStyle(.red) }
                Button(auto.working ? "Backing up…" : "Back up now") {
                    Task { await auto.run(context: context, profile: profile.value, force: true) }
                }
                .disabled(auto.working)
            }
            Button(auto.folderName == nil ? "Choose a folder" : "Change folder") { choosingFolder = true }
                .fileImporter(isPresented: $choosingFolder, allowedContentTypes: [.folder]) { result in
                    do {
                        try auto.choose(result.get())
                        Task { await auto.run(context: context, profile: profile.value, force: true) }
                    } catch {
                        show("Couldn't use that folder", error.localizedDescription)
                    }
                }
            if auto.folderName != nil {
                Button("Turn off", role: .destructive) { auto.turnOff() }
            }
        } header: {
            Text("Automatic backup")
        } footer: {
            Text("Choose a folder in iCloud Drive to be safe if you lose your phone. Tally saves a backup there once a day when you open it, and keeps the newest \(BackupNames.keep).")
        }

        Section {
            Button("Export backup", systemImage: "square.and.arrow.up", action: prepareExport)
                .fileExporter(isPresented: $exporting, document: file, contentType: .propertyList,
                              defaultFilename: "Tally backup \(Date.now.formatted(.iso8601.year().month().day()))") { result in
                    file = nil
                    switch result {
                    case .success: show("Backup saved", "It contains \(exported).")
                    case .failure(let error): show("Backup not saved", error.localizedDescription)
                    }
                }
            Button("Import backup", systemImage: "square.and.arrow.down") { importing = true }
                .fileImporter(isPresented: $importing, allowedContentTypes: [.propertyList]) { result in
                    do {
                        show("Backup imported", try BackupStore.restore(from: result.get(), into: context, profile: profile))
                    } catch {
                        context.rollback()
                        show("Backup not imported", error.localizedDescription)
                    }
                }
        } header: {
            Text("Backup")
        } footer: {
            Text("Saves your foods, photos, weigh-ins, Hevy workouts, goals and settings to one file. Importing adds what's missing and never deletes anything. Steps, runs and walks stay in Apple Health.")
        }
        .alert(title, isPresented: $showingResult) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(details)
        }
    }

    private func show(_ title: String, _ details: String) {
        self.title = title
        self.details = details
        showingResult = true
    }

    private func prepareExport() {
        do {
            let backup = try BackupStore.make(from: context, profile: profile.value)
            file = BackupFile(data: try backup.encoded())
            exported = Backup.summary(foods: backup.foods.count, photos: backup.photos.count, weights: backup.weights.count)
            exporting = true
        } catch {
            show("Backup not saved", error.localizedDescription)
        }
    }
}

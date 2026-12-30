import SwiftUI
import UniformTypeIdentifiers

/// Imports the newest Hevy export from a folder that's chosen once.
struct HevyImport: View {
    let note: String?
    @State private var choosingFolder = false
    @State private var choosingFile = false

    var body: some View {
        let store = LiftStore.shared
        Section {
            if let note { Text(note) }
            Button("Import from Hevy", systemImage: "square.and.arrow.down") {
                if store.folderName == nil { choosingFolder = true } else { store.importNewest() }
            }
            .fileImporter(isPresented: $choosingFolder, allowedContentTypes: [.folder]) { picked in
                switch picked {
                case .success(let url): store.choose(folder: url)
                case .failure(let error): store.result = error.localizedDescription
                }
            }
            if let folder = store.folderName {
                LabeledContent("Looks in \(folder)") { Button("Change folder") { choosingFolder = true } }
            }
            Button("Choose a file instead") { choosingFile = true }
                .fileImporter(isPresented: $choosingFile, allowedContentTypes: [.commaSeparatedText, .plainText]) { picked in
                    switch picked {
                    case .success(let url): store.importHevy(url)
                    case .failure(let error): store.result = error.localizedDescription
                    }
                }
        } footer: {
            Text(HevyFile.steps)
        }
    }
}

import ImageIO
import PhotosUI
import SwiftUI
import UIKit

/// A photo shrunk and ready to save.
struct PreparedPhoto: Identifiable {
    let id = UUID()
    let image: Data
    let thumbnail: Data

    /// Shrinks a photo so a year of meals doesn't fill the phone.
    static func make(from data: Data) async -> PreparedPhoto? {
        await Task.detached(priority: .userInitiated) {
            guard let image = shrink(data, to: 1600), let thumbnail = shrink(data, to: 300) else { return nil }
            return PreparedPhoto(image: image, thumbnail: thumbnail)
        }.value
    }

    private static func shrink(_ data: Data, to longestSide: Int) -> Data? {
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: longestSide,
        ]
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
        return UIImage(cgImage: image).jpegData(compressionQuality: 0.8)
    }
}

struct PhotoThumb: View {
    let data: Data
    let size: CGFloat

    var body: some View {
        Group {
            if let image = UIImage(data: data) {
                Image(uiImage: image).resizable().scaledToFill()
            } else {
                Color(.tertiarySystemFill)
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: size / 6))
        .accessibilityLabel("Meal photo")
    }
}

/// "Take photo" and "Choose photos" rows. Neither asks for access to the whole photo library.
struct AddPhotoButtons: View {
    @Binding var loading: Bool
    let add: (PreparedPhoto) -> Void
    @State private var picked: [PhotosPickerItem] = []
    @State private var takingPhoto = false
    @State private var failed = false

    var body: some View {
        if UIImagePickerController.isSourceTypeAvailable(.camera) {
            Button("Take photo", systemImage: "camera") { takingPhoto = true }
                .fullScreenCover(isPresented: $takingPhoto) {
                    CameraView { data in Task { await prepare([data]) } }.ignoresSafeArea()
                }
        }
        PhotosPicker(selection: $picked, maxSelectionCount: 6, matching: .images) {
            Label(loading ? "Adding photos…" : "Choose photos", systemImage: "photo.on.rectangle")
        }
        .disabled(loading)
        .onChange(of: picked) { _, items in
            guard !items.isEmpty else { return }
            picked = []
            loading = true
            Task {
                var found: [Data?] = []
                for item in items { found.append(try? await item.loadTransferable(type: Data.self)) }
                await prepare(found)
            }
        }
        .alert("Couldn't add a photo", isPresented: $failed) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Check your connection if it's stored in iCloud, then try again.")
        }
    }

    private func prepare(_ found: [Data?]) async {
        loading = true
        defer { loading = false }
        for data in found {
            if let data, let photo = await PreparedPhoto.make(from: data) { add(photo) } else { failed = true }
        }
    }
}

private struct CameraView: UIViewControllerRepresentable {
    let done: (Data) -> Void
    @Environment(\.dismiss) private var dismiss

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ picker: UIImagePickerController, context: Context) {}
    func makeCoordinator() -> Coordinator { Coordinator(self) }

    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        private let parent: CameraView
        init(_ parent: CameraView) { self.parent = parent }

        func imagePickerController(_ picker: UIImagePickerController,
                                   didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            if let data = (info[.originalImage] as? UIImage)?.jpegData(compressionQuality: 0.95) { parent.done(data) }
            parent.dismiss()
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) { parent.dismiss() }
    }
}

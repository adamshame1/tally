import AVFoundation
import SwiftUI
import VisionKit

extension PackagedFood {
    /// One serving, or 100 g when the serving isn't known.
    var portion: String { servingGrams.map { "\($0.kcalText) g serving" } ?? "100 g" }
}

extension Draft {
    init(_ food: PackagedFood) {
        let share = (food.servingGrams ?? 100) / 100
        self.init(name: food.name, kcalEach: food.kcalPer100g * share, macrosEach: food.macrosPer100g * share,
                  note: "Per \(food.portion). Check it against the label")
    }
}

/// Scans a barcode and finds the product: typed in before, then the list in the app, then online.
struct ScanSection: View {
    let add: (Draft) -> Void
    @State private var scanning = false
    @State private var looking = false
    @State private var typed = ""
    @State private var message: String?
    /// A barcode nobody has listed, to fill in from the label.
    @State private var unknown: String?

    var body: some View {
        Section {
            if scanning {
                BarcodeCamera { found($0) }
                    .frame(height: 260)
                    .listRowInsets(EdgeInsets())
            } else {
                Button(looking ? "Looking it up…" : "Scan a barcode", systemImage: "barcode.viewfinder") { Task { await start() } }
                    .disabled(looking)
            }
            HStack {
                TextField("Or type the number under it", text: $typed).keyboardType(.numberPad)
                Button("Find") { found(typed) }.disabled(Barcode.normal(typed) == nil || looking).buttonStyle(.borderless)
            }
        } footer: {
            Text(message ?? "Foods sold in Singapore are saved in the app. Others are looked up on Open Food Facts.")
        }
        .task { if DataScannerViewController.isSupported, AVCaptureDevice.authorizationStatus(for: .video) == .authorized { scanning = true } }

        if let unknown {
            NewProductSection(code: unknown) { food in
                self.unknown = nil
                message = "Saved. Next time, scanning it finds it."
                add(Draft(food))
            }
            .id(unknown)
        }
    }

    private func start() async {
        guard DataScannerViewController.isSupported else {
            message = "This device can't scan barcodes. Type the number instead."
            return
        }
        guard await AVCaptureDevice.requestAccess(for: .video) else {
            message = "The camera is off for this app. Turn it on in iPhone Settings > Apps, or type the number."
            return
        }
        message = nil
        scanning = true
    }

    private func found(_ text: String) {
        guard let code = Barcode.normal(text), !looking else { return }
        scanning = false
        looking = true
        unknown = nil
        message = nil
        Task {
            defer { looking = false }
            do {
                var food = OwnFoods.shared.food(code) ?? FoodList.food(code)
                if food == nil { food = try await OpenFoodFacts.product(code) }
                if let food {
                    add(Draft(food))
                    typed = ""
                    message = "Added \(food.name). Set the amount above: 1 is \(food.portion)."
                } else {
                    unknown = code
                    message = "\(code) isn't listed yet. Fill it in once below."
                }
            } catch {
                unknown = code
                message = "Couldn't reach Open Food Facts. Try again, or fill it in from the label below."
            }
        }
    }
}

/// A product's label, saved under its barcode.
private struct NewProductSection: View {
    let code: String
    let save: (PackagedFood) -> Void
    @State private var name = ""
    @State private var grams: Double? = 100
    @State private var kcal: Double?
    @State private var macros = Macros()
    @State private var problem: String?

    var body: some View {
        Section {
            TextField("Name", text: $name)
            LabeledContent("Label amounts are per") {
                HStack {
                    NumberField(title: "100", value: $grams).multilineTextAlignment(.trailing).accessibilityLabel("Grams or millilitres")
                    Text("g or ml").foregroundStyle(.secondary)
                }
            }
            LabeledContent("Calories") {
                HStack {
                    NumberField(title: "–", value: $kcal).multilineTextAlignment(.trailing).accessibilityLabel("Calories")
                    Text("kcal").foregroundStyle(.secondary)
                }
            }
            MacroFields(macros: $macros)
            Button("Save and add") {
                guard let grams, let kcal else { return }
                let food = PackagedFood(id: code, name: name.trimmingCharacters(in: .whitespaces), brand: "", kcalPer100g: kcal * 100 / grams,
                                        servingGrams: grams, macrosPer100g: macros * (100 / grams))
                do {
                    try OwnFoods.shared.add([food])
                    save(food)
                } catch { problem = error.localizedDescription }
            }
            .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty || kcal == nil || (grams ?? 0) <= 0)
        } header: {
            Text("New product")
        } footer: {
            Text(problem ?? "Copy one column of the nutrition label, and enter how many grams or ml that column is for.")
        }
    }
}

private struct BarcodeCamera: UIViewControllerRepresentable {
    let found: (String) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(found) }

    func makeUIViewController(context: Context) -> DataScannerViewController {
        let camera = DataScannerViewController(recognizedDataTypes: [.barcode(symbologies: [.ean13, .ean8])],
                                               recognizesMultipleItems: false, isHighlightingEnabled: true)
        camera.delegate = context.coordinator
        return camera
    }

    func updateUIViewController(_ camera: DataScannerViewController, context: Context) {
        if !camera.isScanning { try? camera.startScanning() }
    }

    static func dismantleUIViewController(_ camera: DataScannerViewController, coordinator: Coordinator) { camera.stopScanning() }

    final class Coordinator: NSObject, DataScannerViewControllerDelegate {
        private let found: (String) -> Void
        private var finished = false

        init(_ found: @escaping (String) -> Void) { self.found = found }

        func dataScanner(_ dataScanner: DataScannerViewController, didAdd addedItems: [RecognizedItem], allItems: [RecognizedItem]) {
            guard !finished else { return }
            for case .barcode(let code) in addedItems {
                guard let text = code.payloadStringValue, Barcode.normal(text) != nil else { continue }
                finished = true
                UINotificationFeedbackGenerator().notificationOccurred(.success)
                found(text)
                return
            }
        }
    }
}

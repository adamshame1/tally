import SwiftUI

/// A number box that updates its value on every keystroke. SwiftUI's own number
/// field can wait until editing ends, which would let Save use the old amount.
struct NumberField: View {
    let title: String
    @Binding var value: Double?
    @State private var text = ""

    var body: some View {
        TextField(title, text: $text)
            .keyboardType(.decimalPad)
            .onAppear { text = Self.show(value) }
            .onChange(of: text) { _, new in value = Self.read(new) }
            .onChange(of: value) { _, new in
                if Self.read(text) != new { text = Self.show(new) }
            }
    }

    private static func read(_ text: String) -> Double? {
        Double(text.replacingOccurrences(of: ",", with: ".")).flatMap { $0 >= 0 ? $0 : nil }
    }

    private static func show(_ value: Double?) -> String {
        guard let value else { return "" }
        let rounded = (value * 100).rounded() / 100
        return rounded == rounded.rounded() && rounded < 1e9 ? String(Int(rounded)) : String(rounded)
    }
}

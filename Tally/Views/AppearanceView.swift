import SwiftUI
import WidgetKit

/// The colour of buttons and links.
enum Accent: String, CaseIterable, Identifiable {
    case red, orange, green, teal, blue, purple, pink
    var id: String { rawValue }
    var label: String { rawValue.capitalized }
    var color: Color {
        switch self {
        case .red: return Theme.eaten
        case .orange: return Theme.running
        case .green: return .green
        case .teal: return Theme.movement
        case .blue: return Theme.workout
        case .purple: return Theme.steps
        case .pink: return .pink
        }
    }
}

enum AppIcon: String, CaseIterable, Identifiable {
    case castle = "Castle", earth = "Earth", lighthouse = "Lighthouse", cottage = "Cottage", shell = "Shell", pig = "Pig", classic = "Classic"
    var id: String { rawValue }
    /// The name iPhone knows it by. nil is the one the app comes with.
    var file: String? { self == .castle ? nil : "Icon" + rawValue }

    @MainActor static var current: AppIcon { allCases.first { $0.file == UIApplication.shared.alternateIconName } ?? .castle }
}

/// How the app, its icon and its widgets look.
struct AppearanceView: View {
    @AppStorage(Prefs.appearance) private var appearance = Appearance.system
    @AppStorage(Prefs.accent) private var accent = Accent.red
    @State private var icon = AppIcon.current
    @State private var scene = SharedStore.widgetScene
    @State private var widget = SharedStore.widgetAppearance
    @State private var problem: String?
    @Environment(\.colorScheme) private var system

    private let columns = [GridItem(.adaptive(minimum: 84), spacing: 12)]

    var body: some View {
        Form {
            Section("App") {
                Picker("Light or dark", selection: $appearance) {
                    ForEach(Appearance.allCases) { Text($0.label).tag($0) }
                }
                .pickerStyle(.segmented)
                HStack {
                    ForEach(Accent.allCases) { choice in
                        Button { accent = choice } label: {
                            Circle().fill(choice.color).frame(width: 30, height: 30)
                                .overlay { if accent == choice { Image(systemName: "checkmark").font(.footnote.bold()).foregroundStyle(.white) } }
                                .frame(maxWidth: .infinity, minHeight: 44)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(choice.label)
                        .accessibilityAddTraits(accent == choice ? .isSelected : [])
                    }
                }
            }

            Section {
                LazyVGrid(columns: columns, spacing: 14) {
                    ForEach(AppIcon.allCases) { choice in
                        option(choice.rawValue, on: icon == choice) { choose(choice) } picture: {
                            Image("Preview" + choice.rawValue).resizable().frame(width: 68, height: 68)
                                .clipShape(RoundedRectangle(cornerRadius: 16))
                        }
                    }
                }
                .padding(.vertical, 8)
            } header: {
                Text("App icon")
            } footer: {
                if let problem { Text(problem) }
            }

            Section {
                Picker("Light or dark", selection: $widget) {
                    ForEach(Appearance.allCases) { Text($0.label).tag($0) }
                }
                .pickerStyle(.segmented)
                LazyVGrid(columns: columns, spacing: 14) {
                    ForEach(WidgetScene.allCases) { choice in
                        option(choice.label, on: scene == choice) { scene = choice } picture: {
                            ZStack {
                                Backdrop(scene: choice)
                                CompanionView(home: .castle, mood: .walking).padding(.bottom, 14).padding(.horizontal, 8)
                            }
                            .environment(\.colorScheme, widget.scheme ?? system)
                            .frame(width: 84, height: 84)
                            .clipShape(RoundedRectangle(cornerRadius: 18))
                            .overlay { RoundedRectangle(cornerRadius: 18).stroke(.quaternary) }
                        }
                    }
                }
                .padding(.vertical, 8)
            } header: {
                Text("Widgets")
            } footer: {
                Text("For Home Screen widgets. Automatic follows your iPhone. A change can take a moment to show.")
            }
        }
        .navigationTitle("Appearance")
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: scene) { _, new in SharedStore.widgetScene = new; WidgetCenter.shared.reloadAllTimelines() }
        .onChange(of: widget) { _, new in SharedStore.widgetAppearance = new; WidgetCenter.shared.reloadAllTimelines() }
    }

    private func option(_ name: String, on: Bool, pick: @escaping () -> Void, @ViewBuilder picture: () -> some View) -> some View {
        Button(action: pick) {
            VStack(spacing: 6) {
                picture()
                Label(name, systemImage: on ? "checkmark.circle.fill" : "circle").labelStyle(Mark(on: on)).font(.footnote).lineLimit(1)
            }
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(name)
        .accessibilityAddTraits(on ? [.isButton, .isSelected] : .isButton)
    }

    private struct Mark: LabelStyle {
        let on: Bool
        func makeBody(configuration: Configuration) -> some View {
            HStack(spacing: 3) {
                if on { configuration.icon.foregroundStyle(.tint) }
                configuration.title
            }
        }
    }

    private func choose(_ new: AppIcon) {
        guard new != icon else { return }
        Task {
            do {
                try await UIApplication.shared.setAlternateIconName(new.file)
                icon = new
                problem = nil
            } catch {
                problem = "The icon couldn't be changed. (\(error.localizedDescription))"
            }
        }
    }
}

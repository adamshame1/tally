import SwiftData
import SwiftUI

/// Connects Claude to the food log, or gives the instructions for doing it by hand.
struct ClaudeSection: View {
    @Environment(\.modelContext) private var context
    @State private var copied: String?
    @State private var notALink = false

    var body: some View {
        let inbox = ClaudeInbox.shared
        Section {
            if inbox.link != nil {
                LabeledContent("Connector", value: inbox.problem == nil ? "On" : "Not working")
                Button(inbox.working ? "Checking…" : "Check for new foods") { Task { await inbox.check(context: context) } }.disabled(inbox.working)
                if let link = inbox.claudeLink { copy("Copy link for Claude", link) }
                copy("Copy project instructions", ClaudeText.connector)
                Button("Disconnect", role: .destructive) { inbox.disconnect() }
            } else {
                Link("Set up the Claude connector", destination: URL(string: "https://github.com/adamshame1/tally/tree/main/Connector#readme")!)
                LabeledContent("Private link") {
                    PasteButton(payloadType: String.self) { pasted in
                        DispatchQueue.main.async {
                            notALink = !inbox.connect(pasted.joined(separator: " "))
                            if !notALink { Task { await inbox.check(context: context) } }
                        }
                    }
                }
            }
        } header: {
            Text("Claude connector")
        } footer: {
            Text(inbox.problem ?? (notALink ? "That isn't the connector's private link. Copy it from the connector's page."
                : inbox.link != nil ? "Foods you tell Claude about are added when you open the app\(inbox.lastChecked.map { ". Last checked at \($0.formatted(date: .omitted, time: .shortened))" } ?? "")."
                : "Tell Claude what you ate and it appears here by itself. The setup is done once and is free."))
        }

        Section {
            copy("Copy instructions for Claude", ClaudeText.instructions)
        } header: {
            Text("Claude without the connector")
        } footer: {
            Text("""
                    To log without opening Tally, make a shortcut in the Shortcuts app with these three actions:
                    1. Ask for Input
                    2. Ask Claude: paste the instructions, then add the input
                    3. Log Food from Claude: use Claude's answer

                    For normal Claude chats, paste the instructions into Claude's own settings once. Then copy an answer and paste it under Add food.
                    """)
        }
    }

    private func copy(_ title: String, _ text: String) -> some View {
        Button(copied == title ? "Copied" : title) {
            UIPasteboard.general.string = text
            copied = title
        }
    }
}

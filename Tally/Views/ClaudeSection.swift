import SwiftData
import SwiftUI

/// Connects Claude to the food log, or gives the instructions for doing it by hand.
struct ClaudeSection: View {
    @Environment(\.modelContext) private var context
    @Environment(HealthStore.self) private var health
    @Environment(ProfileStore.self) private var profile
    @State private var notAProject = false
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
                Toggle("Let Claude read Tally", isOn: Binding(get: { inbox.sharing }, set: { on in
                    inbox.setSharing(on)
                    Task { await inbox.check(context: context); await share() }
                }))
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

        if inbox.link != nil {
            Section {
                if let problem = inbox.sharingProblem {
                    Text(problem)
                    Link("How to update the connector", destination: URL(string: "https://github.com/adamshame1/tally/tree/main/Connector#update-it")!)
                }
                if let sent = inbox.lastShared { LabeledContent("Claude can read up to", value: sent.formatted(date: .omitted, time: .shortened)) }
            } footer: {
                Text("When Let Claude read Tally is on, the last 30 days of your foods, goals, steps, calories burned, weight and workouts are kept in your own Cloudflare account, and renewed when you open or leave the app. Photos aren't sent. Turning it off deletes them there.")
            }
        }

        Section {
            if let project = inbox.project {
                Link("Open nutrition project", destination: project)
                copy("Copy project link", project.absoluteString)
                Button("Remove", role: .destructive) { inbox.removeProject() }
            } else {
                LabeledContent("Project link") {
                    PasteButton(payloadType: String.self) { pasted in
                        DispatchQueue.main.async { notAProject = !inbox.setProject(pasted.joined(separator: " ")) }
                    }
                }
            }
        } header: {
            Text("Nutrition project")
        } footer: {
            Text(notAProject ? "That isn't a project's link. It looks like claude.ai/project/ and a long number."
                : inbox.project == nil ? "Open your nutrition project on claude.ai in a browser, copy its address and paste it here. A button on the Day screen then opens it in Claude."
                : "There's also a Nutrition project widget. For a Home Screen icon that skips this app: in the Shortcuts app, add the action Open URLs, paste the project link, then choose Add to Home Screen from the shortcut's menu.")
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

    private func share() async {
        await ClaudeInbox.shared.share(context: context, health: health, profile: profile.value, fresh: true)
    }

    private func copy(_ title: String, _ text: String) -> some View {
        Button(copied == title ? "Copied" : title) {
            UIPasteboard.general.string = text
            copied = title
        }
    }
}

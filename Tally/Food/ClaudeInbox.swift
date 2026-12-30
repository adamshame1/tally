import Foundation
import Observation
import SwiftData

/// Collects the foods Claude logged through the connector (the Connector folder) and adds them to the food log.
@MainActor
@Observable
final class ClaudeInbox {
    static let shared = ClaudeInbox()

    /// The connector's private link, without anything after the key. nil when not connected.
    private(set) var link: URL?
    private(set) var problem: String?
    /// What came in last, to show on the Day screen.
    private(set) var news: String?
    private(set) var lastChecked: Date?
    private(set) var working = false

    private static let linkKey = "claudeLink", seenKey = "claudeSeen"
    private let saved = UserDefaults.standard

    private init() { link = saved.string(forKey: Self.linkKey).flatMap(ClaudeMail.link) }

    /// What to paste into Claude as the connector's address.
    var claudeLink: String? { link?.appending(path: "mcp").absoluteString }

    /// False when the text isn't a connector link.
    func connect(_ text: String) -> Bool {
        guard let new = ClaudeMail.link(text) else { return false }
        saved.set(new.absoluteString, forKey: Self.linkKey)
        link = new
        problem = nil
        return true
    }

    func disconnect() {
        saved.removeObject(forKey: Self.linkKey)
        link = nil
        problem = nil
        news = nil
        lastChecked = nil
    }

    func check(context: ModelContext) async {
        guard let link, !working else { return }
        working = true
        defer { working = false }
        do {
            let foods = try ClaudeMail.foods(from: await send(URLRequest(url: link.appending(path: "foods"), timeoutInterval: 15)))
            // The connector keeps a food until it hears it arrived, so one can come twice. It's only logged once.
            var seen = saved.stringArray(forKey: Self.seenKey) ?? []
            let new = foods.filter { !seen.contains($0.id) }
            for food in new {
                context.insert(FoodEntry(name: food.name, kcal: food.kcal, eatenAt: food.eaten(now: .now), estimated: true, macros: food.macros))
            }
            if !new.isEmpty {
                try context.save()
                seen = Array((seen + new.map(\.id)).suffix(1000))
                saved.set(seen, forKey: Self.seenKey)
                news = "Added from Claude: \(new.map(\.name).formatted(.list(type: .and)))."
            }
            if !foods.isEmpty {
                var done = URLRequest(url: link.appending(path: "done"), timeoutInterval: 15)
                done.httpMethod = "POST"
                done.setValue("application/json", forHTTPHeaderField: "Content-Type")
                done.httpBody = try JSONEncoder().encode(["ids": foods.map(\.id)])
                _ = try await send(done)
            }
            problem = nil
            lastChecked = .now
        } catch is CancellationError {
        } catch let error as URLError where error.code == .cancelled {
        } catch let error as URLError where error.code == .userAuthenticationRequired {
            problem = "Claude's connector doesn't know this link any more. Copy it again from the connector's page."
        } catch {
            problem = "Couldn't collect foods from Claude. They're kept, and the app tries again next time. (\(error.localizedDescription))"
        }
    }

    private func send(_ request: URLRequest) async throws -> Data {
        let (data, response) = try await URLSession.shared.data(for: request)
        let status = (response as? HTTPURLResponse)?.statusCode
        if status == 404 { throw URLError(.userAuthenticationRequired) }
        guard status == 200 else { throw URLError(.badServerResponse) }
        return data
    }
}

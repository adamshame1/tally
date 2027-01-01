import Foundation
import Observation
import SwiftData
import WidgetKit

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

    /// The Claude project to open from the app.
    private(set) var project: URL?
    /// Whether Claude may read the diary. Off until it's turned on.
    private(set) var sharing: Bool
    private(set) var sharingProblem: String?
    private(set) var lastShared: Date?
    /// The diary is still at the connector and has to be deleted there.
    private var erasing: Bool {
        get { saved.bool(forKey: Self.eraseKey) }
        set { saved.set(newValue, forKey: Self.eraseKey) }
    }
    private var canRead: Bool?
    private var sending = false

    private static let linkKey = "claudeLink", seenKey = "claudeSeen", projectKey = "claudeProject", shareKey = "claudeReads", eraseKey = "claudeErase"
    private let saved = UserDefaults.standard

    private init() {
        let saved = UserDefaults.standard
        link = saved.string(forKey: Self.linkKey).flatMap(ClaudeMail.link)
        project = saved.string(forKey: Self.projectKey).flatMap(ClaudeMail.project)
        sharing = saved.bool(forKey: Self.shareKey)
    }

    /// False when the text isn't a project's link.
    func setProject(_ text: String) -> Bool {
        guard let new = ClaudeMail.project(text) else { return false }
        saved.set(new.absoluteString, forKey: Self.projectKey)
        project = new
        tellWidgets()
        return true
    }

    func removeProject() {
        saved.removeObject(forKey: Self.projectKey)
        project = nil
        tellWidgets()
    }

    private func tellWidgets() {
        SharedStore.hasProject = project != nil
        WidgetCenter.shared.reloadAllTimelines()
    }

    func setSharing(_ on: Bool) {
        saved.set(on, forKey: Self.shareKey)
        sharing = on
        sharingProblem = nil
        erasing = !on
        if !on { lastShared = nil }
    }

    /// Sends the newest diary for Claude to read, or deletes it there after sharing was turned off.
    /// `fresh` reads the last 30 days from Health first.
    func share(context: ModelContext, health: HealthStore, profile: Profile, fresh: Bool) async {
        // Not known yet when the connector couldn't be reached, which `problem` already says.
        guard let link, sharing || erasing, let canRead, !sending else { return }
        sending = true
        defer { sending = false }
        do {
            if !sharing {
                // An older connector never had a diary.
                if canRead { try await send(diary: Data("null".utf8), to: link) }
                if !sharing { erasing = false }
                return
            }
            guard canRead else {
                sharingProblem = "Your connector is an older version that Claude can't read from yet. Update it, then try again."
                return
            }
            if fresh || health.days.count < 2 {
                await health.load(last: .now, count: ClaudeDiary.length)
                await health.loadWeights()
            }
            let now = Date.now, calendar = Calendar.current
            let from = calendar.date(byAdding: .day, value: -ClaudeDiary.length, to: calendar.startOfDay(for: now)) ?? now
            let foods = try context.fetch(FetchDescriptor<FoodEntry>(predicate: #Predicate { $0.eatenAt >= from }))
            let typed = try context.fetch(FetchDescriptor<WeighIn>())
            let own = profile.kcalGoal.flatMap { $0 > 0 ? $0 : nil }
            let diary = ClaudeDiary(
                foods: foods.map { .init(name: $0.name, kcal: $0.kcal, eatenAt: $0.eatenAt, estimated: $0.estimated, macros: $0.macros) },
                steps: health.steps, active: health.days.mapValues(\.active).filter { $0.value > 0 },
                weights: WeightMath.daily(typed: typed.map { ($0.day, $0.kg) }, health: health.weights).map { ($0.day, $0.kg) },
                lifts: LiftStore.shared.lifts, profile: profile,
                target: own ?? (health.usualActiveLoaded ? WeightPlan.make(for: profile, active: health.usualActive, now: now).target : SharedStore.load()?.target),
                stepGoal: saved.object(forKey: Prefs.stepGoal) as? Int ?? Prefs.defaultStepGoal, now: now)
            let data = try JSONEncoder().encode(diary)
            // Turned off while this was being put together.
            guard sharing else { return }
            try await send(diary: data, to: link)
            sharingProblem = nil
            lastShared = now
        } catch is CancellationError {
        } catch {
            sharingProblem = sharing ? "Couldn't send your diary for Claude. The app tries again next time it's opened. (\(error.localizedDescription))"
                : "Your diary couldn't be deleted from the connector yet. The app tries again next time it's opened."
        }
    }

    private func send(diary: Data, to link: URL) async throws {
        var request = URLRequest(url: link.appending(path: "diary"), timeoutInterval: 20)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = diary
        _ = try await send(request)
    }

    /// What to paste into Claude as the connector's address.
    var claudeLink: String? { link?.appending(path: "mcp").absoluteString }

    /// False when the text isn't a connector link.
    func connect(_ text: String) -> Bool {
        guard let new = ClaudeMail.link(text) else { return false }
        saved.set(new.absoluteString, forKey: Self.linkKey)
        link = new
        problem = nil
        canRead = nil
        return true
    }

    func disconnect() {
        // What Claude could read goes with the link.
        if let link, sharing || erasing { Task { try? await send(diary: Data("null".utf8), to: link) } }
        setSharing(false)
        erasing = false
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
            let answer = try JSONDecoder().decode(ClaudeMail.Answer.self, from: await send(URLRequest(url: link.appending(path: "foods"), timeoutInterval: 15)))
            let foods = answer.foods
            canRead = answer.readsDiary == true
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

import Charts
import SwiftUI
import UniformTypeIdentifiers

/// Runs and walks from Apple Health, weight training with the sets imported from Hevy, and a summary of both.
struct TrainingView: View {
    enum Part: String, CaseIterable, Identifiable {
        case cardio = "Runs & walks", weights = "Weights", summary = "Summary"
        var id: String { rawValue }
    }

    @Environment(HealthStore.self) private var health
    @Environment(\.scenePhase) private var phase
    @AppStorage("trainingPart") private var part = Part.cardio
    @State private var store = LiftStore.shared
    @State private var importing = false

    var body: some View {
        NavigationStack {
            List {
                Picker("Show", selection: $part) {
                    ForEach(Part.allCases) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets())

                switch part {
                case .cardio: CardioSections(sessions: health.sessions.filter { $0.kind != .workouts || $0.km != nil })
                case .weights:
                    LiftSections(lifts: store.lifts, missing: LiftMath.missing(health.sessions, from: store.lifts)) { importing = true }
                case .summary: SummarySections(lifts: store.lifts, sessions: health.sessions)
                }
            }
            .navigationTitle("Training")
            .fileImporter(isPresented: $importing, allowedContentTypes: [.commaSeparatedText, .plainText]) { result in
                switch result {
                case .success(let url): store.importHevy(url)
                case .failure(let error): store.result = error.localizedDescription
                }
            }
            .alert("Hevy import", isPresented: Binding(get: { store.result != nil }, set: { if !$0 { store.result = nil } })) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(store.result ?? "")
            }
            .task { await health.loadSessions() }
            .onChange(of: phase) { _, new in if new == .active { Task { await health.loadSessions() } } }
            .refreshable { await health.loadSessions() }
        }
    }
}

private struct CardioSections: View {
    let sessions: [TrainingSession]

    var body: some View {
        if sessions.isEmpty {
            Section {
                Text("Your runs and walks appear here once Strava saves them to Apple Health.").foregroundStyle(.secondary)
            } footer: {
                Text("In Strava: Settings > Manage Apps and Devices > Health, then turn on Send to Health.")
            }
        } else {
            let weeks = TrainingMath.weeks(sessions, count: 8, now: .now) { $0.start }
            Section("Distance each week") {
                Chart {
                    ForEach(weeks) { week in
                        ForEach(ActivityKind.allCases) { kind in
                            BarMark(x: .value("Week", week.start, unit: .weekOfYear), y: .value("km", km(week.value, kind)))
                                .foregroundStyle(by: .value("Type", label(kind)))
                        }
                    }
                }
                .chartForegroundStyleScale(domain: kinds.map(label), range: kinds.map(Theme.color))
                .chartYAxisLabel("km")
                .frame(height: 190)
                .padding(.vertical, 8)
            }
            Section("This week") {
                let week = weeks.last?.value ?? []
                ForEach(kinds) { kind in
                    let mine = week.filter { $0.kind == kind }
                    LabeledContent {
                        Text("\(km(week, kind).kmText) km").monospacedDigit()
                    } label: {
                        Text(label(kind))
                        let timed = mine.filter { $0.pace != nil }
                        let distance = km(timed, kind)
                        if distance > 0 { Text("Average \(TrainingMath.paceText(timed.reduce(0) { $0 + $1.seconds } / distance))") }
                    }
                }
            }
            Section("Activities") {
                ForEach(sessions) { s in
                    NavigationLink { SessionView(session: s) } label: { row(s) }
                }
            }
        }
    }

    private var kinds: [ActivityKind] { [.running, .walking, .workouts].filter { kind in sessions.contains { $0.kind == kind } } }
    private func label(_ kind: ActivityKind) -> String { kind == .workouts ? "Other" : kind.label }
    private func km(_ all: [TrainingSession], _ kind: ActivityKind) -> Double {
        all.reduce(0) { $0 + ($1.kind == kind ? $1.km ?? 0 : 0) }
    }

    private func row(_ s: TrainingSession) -> some View {
        HStack(spacing: 12) {
            RoundedRectangle(cornerRadius: 2).fill(Theme.color(s.kind)).frame(width: 4, height: 38)
            LabeledContent {
                Text(s.km.map { "\($0.kmText) km" } ?? TrainingMath.timeText(s.seconds)).monospacedDigit()
            } label: {
                Text(s.name)
                Text(s.start.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated)))
                Text([TrainingMath.timeText(s.seconds), s.pace.map(TrainingMath.paceText)].compactMap { $0 }.joined(separator: ", "))
            }
        }
    }
}

private struct LiftSections: View {
    let lifts: [Lift]
    let missing: [TrainingSession]
    let startImport: () -> Void

    var body: some View {
        if !lifts.isEmpty {
            let weeks = TrainingMath.weeks(lifts, count: 8, now: .now) { $0.start }
            Section("Volume each week") {
                Chart(weeks) { week in
                    BarMark(x: .value("Week", week.start, unit: .weekOfYear), y: .value("kg", volume(week.value)))
                        .foregroundStyle(Theme.workout)
                }
                .chartYAxisLabel("kg")
                .frame(height: 190)
                .padding(.vertical, 8)
                LabeledContent("This week") {
                    let now = weeks.last?.value ?? []
                    Text("\(volume(now).kcalText) kg in \(now.count) \(now.count == 1 ? "workout" : "workouts")").monospacedDigit()
                }
            }
        }

        Section {
            if !missing.isEmpty {
                Text("\(missing.count) \(missing.count == 1 ? "workout" : "workouts") in Apple Health \(missing.count == 1 ? "has" : "have") no exercises here yet.")
            }
            Button("Import from Hevy", systemImage: "square.and.arrow.down", action: startImport)
        } footer: {
            Text("""
            In Hevy: Profile > Settings > Export & Import Data > Export Data > Export Workouts, and save the file to Files. \
            Then choose it here. The file has every workout, and importing again only adds what's new.
            """)
        }

        if !lifts.isEmpty {
            Section("Progress by exercise") {
                let names = LiftMath.names(in: lifts)
                ForEach(names.prefix(5), id: \.self) { ExerciseRow(name: $0, lifts: lifts) }
                if names.count > 5 {
                    NavigationLink("All \(names.count) exercises") {
                        List(names, id: \.self) { ExerciseRow(name: $0, lifts: lifts) }
                            .navigationTitle("Exercises")
                            .navigationBarTitleDisplayMode(.inline)
                    }
                }
            }
            let bests = LiftMath.bests(in: lifts)
            Section("Workouts") {
                ForEach(lifts.reversed()) { lift in
                    let best = bests[lift.start] ?? []
                    NavigationLink { LiftView(lift: lift, bests: best) } label: {
                        LabeledContent {
                            Text("\(lift.volume.kcalText) kg").monospacedDigit()
                        } label: {
                            Text(lift.title)
                            Text("\(lift.start.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated))), \(TrainingMath.timeText(lift.seconds))")
                            if !best.isEmpty {
                                Label("\(best.count) new best\(best.count == 1 ? "" : "s")", systemImage: "trophy.fill")
                                    .font(.subheadline).foregroundStyle(Theme.running)
                            }
                        }
                    }
                }
            }
        }
    }

    private func volume(_ all: [Lift]) -> Double { all.reduce(0) { $0 + $1.volume } }
}

private struct ExerciseRow: View {
    let name: String
    let lifts: [Lift]

    var body: some View {
        let points = LiftMath.history(of: name, in: lifts)
        NavigationLink { ExerciseView(name: name, points: points) } label: {
            LabeledContent {
                if let last = points.last { Text(last.text).monospacedDigit() }
            } label: {
                Text(name)
                if let change = change(points) { Text(change) }
            }
        }
    }

    private func change(_ points: [ExercisePoint]) -> String? {
        guard points.count > 1, let a = points.first?.kg, let b = points.last?.kg else { return nil }
        return abs(b - a) < 0.05 ? "Same as your first time" : "\(b > a ? "Up" : "Down") \(abs(b - a).kgText) kg since your first time"
    }
}

extension ExercisePoint {
    var text: String { kg.map { "\($0.kgText) kg × \(reps)" } ?? "\(reps) reps" }
}

extension Double {
    /// "1.41"
    var kmText: String { formatted(.number.precision(.fractionLength(0...2))) }
}

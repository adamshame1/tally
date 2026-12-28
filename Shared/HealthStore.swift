import CoreLocation
import Foundation
import HealthKit
import Observation

/// What Health let Tally read from the last 30 days. Apple never says whether reading
/// was refused, so an empty list means refused or nothing saved.
struct HealthCheck {
    struct Source: Identifiable {
        let name: String
        let count: Int
        var id: String { name }
    }
    var steps: [Source] = []
    var energy: [Source] = []
    var workouts: [Source] = []
    var error: String?
}

/// Reads burned calories, steps and weight from Apple Health. Hevy, Strava and the iPhone's own
/// activity tracking all save there, so this is the only connection the app needs.
@MainActor
@Observable
final class HealthStore {
    private(set) var days: [Date: DayBurn] = [:]
    /// Steps per day. A day with no entry has no step data.
    private(set) var steps: [Date: Int] = [:]
    /// Usual movement and workout calories per day. nil when there's too little data.
    private(set) var usualActive: Double?
    /// Until this is true, a missing `usualActive` only means it hasn't been read yet.
    private(set) var usualActiveLoaded = false
    private(set) var weights: [(date: Date, kg: Double)] = []
    /// The last year's sessions, newest first, for the Training tab.
    private(set) var sessions: [TrainingSession] = []
    private(set) var lastSeen: [WorkoutOrigin: Date] = [:]
    private(set) var message: String?
    private(set) var check: HealthCheck?
    /// True until every item on Apple's permission sheet has been answered.
    private(set) var needsAccess = false
    private var asking = false
    /// Kept so a later read can't hide why connecting failed.
    private var connectError: String?

    private let store = HKHealthStore()
    private let energy = HKQuantityType(.activeEnergyBurned)
    private let stepCount = HKQuantityType(.stepCount)
    private let mass = HKQuantityType(.bodyMass)
    private let height = HKQuantityType(.height)

    private var readTypes: Set<HKObjectType> {
        [energy, stepCount, mass, height, HKObjectType.workoutType(),
         HKQuantityType(.distanceWalkingRunning), HKQuantityType(.distanceCycling), HKSeriesType.workoutRoute(),
         HKCharacteristicType(.dateOfBirth), HKCharacteristicType(.biologicalSex)]
    }

    /// Whether the app was signed with the Health permission. SideStore can leave it out, and then
    /// Apple's sheet never appears. nil when there's no profile to look in.
    static let signedForHealth: Bool? = Bundle.main.url(forResource: "embedded", withExtension: "mobileprovision")
        .flatMap { try? Data(contentsOf: $0) }
        .map { $0.range(of: Data("com.apple.developer.healthkit".utf8)) != nil }

    /// Shows Apple's permission sheet the first time; does nothing after that.
    func connect() async {
        guard HKHealthStore.isHealthDataAvailable() else {
            message = "Apple Health isn't available on this device."
            return
        }
        await updateNeedsAccess()
        do {
            try await store.requestAuthorization(toShare: [], read: readTypes)
            connectError = nil
        } catch {
            connectError = Self.signedForHealth == false
                ? "This copy was installed without the Health permission. Update SideStore, then install this app again over itself."
                : "Couldn't connect to Apple Health: \(error.localizedDescription)"
            message = connectError
        }
        await updateNeedsAccess()
    }

    private func updateNeedsAccess() async {
        let status = try? await store.statusForAuthorizationRequest(toShare: [], read: readTypes)
        needsAccess = status == .shouldRequest
    }

    /// Loads `count` days ending on `last`.
    func load(last: Date, count: Int = 1) async {
        guard HKHealthStore.isHealthDataAvailable() else { return }
        let calendar = Calendar.current
        let intervals = (0..<count).compactMap { back in
            calendar.date(byAdding: .day, value: -back, to: last)
                .flatMap { calendar.dateInterval(of: .day, for: $0) }
        }
        guard let from = intervals.last?.start, let to = intervals.first?.end else { return }
        await loadSteps(from: from, to: to)
        let range = HKQuery.predicateForSamples(withStart: from, end: to)
        do {
            let hkSamples = try await HKSampleQueryDescriptor(
                predicates: [.quantitySample(type: energy, predicate: range)],
                sortDescriptors: [SortDescriptor(\.startDate)]
            ).result(for: store)
            let hkWorkouts = try await HKSampleQueryDescriptor(
                predicates: [.workout(range)],
                sortDescriptors: [SortDescriptor(\.startDate)]
            ).result(for: store)

            let samples = hkSamples.map {
                EnergySample(
                    bundleID: $0.sourceRevision.source.bundleIdentifier,
                    start: $0.startDate, end: $0.endDate,
                    kcal: $0.quantity.doubleValue(for: .kilocalorie())
                )
            }
            let workouts = hkWorkouts.map { record($0, samples: samples) }
            let result = await Task.detached {
                intervals.map { ($0.start, EnergyMath.burn(on: $0, samples: samples, workouts: workouts)) }
            }.value

            for (day, burn) in result { days[day] = burn }
            for w in workouts { lastSeen[w.origin] = max(lastSeen[w.origin] ?? .distantPast, w.end) }
            if let moved = samples.last(where: \.isFromAppleDevice) {
                lastSeen[.apple] = max(lastSeen[.apple] ?? .distantPast, moved.end)
            }
            message = connectError
        } catch {
            message = connectError
                ?? "Couldn't read Apple Health. Unlock your phone and pull down to try again. (\(error.localizedDescription))"
        }
    }

    /// Asks for permission again if anything is new, then counts what Health lets Tally see.
    func runCheck() async {
        if !asking {
            asking = true
            check = nil
            Task {
                await connect()
                asking = false
                await count()
                await load(last: .now, count: 30)
            }
        }
        // Apple's request can get stuck and never answer, so say so instead of waiting forever.
        for _ in 0..<40 where asking { try? await Task.sleep(for: .milliseconds(500)) }
        if asking {
            check = HealthCheck(error: "Apple Health hasn't answered yet. If you don't see its permission sheet, restart your iPhone and try again.")
        }
    }

    private func count() async {
        var found = HealthCheck()
        guard HKHealthStore.isHealthDataAvailable(),
              let from = Calendar.current.date(byAdding: .day, value: -30, to: .now) else { return }
        let range = HKQuery.predicateForSamples(withStart: from, end: .now)
        do {
            found.steps = try await sources([.quantitySample(type: stepCount, predicate: range)])
            found.energy = try await sources([.quantitySample(type: energy, predicate: range)])
            found.workouts = try await sources([.workout(range)])
        } catch {
            found.error = error.localizedDescription
        }
        found.error = connectError ?? found.error
        check = found
    }

    /// How many records each app saved.
    private func sources<S: HKSample>(_ predicates: [HKSamplePredicate<S>]) async throws -> [HealthCheck.Source] {
        let samples = try await HKSampleQueryDescriptor(
            predicates: predicates, sortDescriptors: []
        ).result(for: store)
        return Dictionary(grouping: samples) { $0.sourceRevision.source.name }
            .map { HealthCheck.Source(name: $0.key, count: $0.value.count) }
            .sorted { $0.count > $1.count }
    }

    /// Health merges the iPhone and an Apple Watch here, so steps aren't counted twice.
    private func loadSteps(from: Date, to: Date) async {
        let found = try? await HKStatisticsCollectionQueryDescriptor(
            predicate: .quantitySample(type: stepCount, predicate: HKQuery.predicateForSamples(withStart: from, end: to)),
            options: .cumulativeSum,
            anchorDate: from,
            intervalComponents: DateComponents(day: 1)
        ).result(for: store)
        for day in found?.statistics() ?? [] {
            if let sum = day.sumQuantity() {
                steps[Calendar.current.startOfDay(for: day.startDate)] = Int(sum.doubleValue(for: .count()))
            }
        }
    }

    /// Steps for the last `count` days, for the streak and chart.
    func loadStepHistory(days count: Int) async {
        guard HKHealthStore.isHealthDataAvailable() else { return }
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: .now)
        guard let from = calendar.date(byAdding: .day, value: 1 - count, to: today) else { return }
        await loadSteps(from: from, to: .now)
    }

    func loadUsualActive() async {
        await load(last: .now, count: 15)
        usualActive = WeightPlan.usualActive(days, today: .now)
        usualActiveLoaded = true
    }

    func loadSessions() async {
        #if DEBUG
        if showsSamples { return }
        #endif
        guard HKHealthStore.isHealthDataAvailable() else { return }
        let from = Calendar.current.date(byAdding: .year, value: -1, to: .now)
        guard let found = try? await HKSampleQueryDescriptor(
            predicates: [.workout(HKQuery.predicateForSamples(withStart: from, end: .now))],
            sortDescriptors: [SortDescriptor(\.startDate)]
        ).result(for: store) else { return }
        let byID = Dictionary(found.map { ($0.uuid, $0) }, uniquingKeysWith: { a, _ in a })
        sessions = EnergyMath.uniqueWorkouts(found.map { record($0, samples: []) }).reversed().compactMap { r in
            guard let w = byID[r.id] else { return nil }
            return TrainingSession(id: r.id, name: r.name, kind: r.kind, origin: r.origin, start: r.start, end: r.end,
                                   seconds: w.duration, kcal: r.kcal, meters: meters(w))
        }
    }

    private func meters(_ w: HKWorkout) -> Double? {
        let type = HKQuantityType(w.workoutActivityType == .cycling ? .distanceCycling : .distanceWalkingRunning)
        // Some apps save only a total.
        return (w.statistics(for: type)?.sumQuantity() ?? w.totalDistance)?.doubleValue(for: .meter())
    }

    /// The path of a run or walk, in pieces if it was paused. Empty when the app didn't save one.
    func route(of id: UUID) async -> [[CLLocationCoordinate2D]] {
        guard let workout = try? await HKSampleQueryDescriptor(
            predicates: [.workout(HKQuery.predicateForObject(with: id))], sortDescriptors: [], limit: 1
        ).result(for: store).first,
        let routes = try? await HKSampleQueryDescriptor(
            predicates: [.sample(type: HKSeriesType.workoutRoute(), predicate: HKQuery.predicateForObjects(from: workout))],
            sortDescriptors: [SortDescriptor(\.startDate)]
        ).result(for: store) else { return [] }
        var out: [[CLLocationCoordinate2D]] = []
        for case let route as HKWorkoutRoute in routes {
            var path: [CLLocationCoordinate2D] = []
            do {
                for try await place in HKWorkoutRouteQueryDescriptor(route).results(for: store) { path.append(place.coordinate) }
            } catch { continue }
            if path.count > 1 { out.append(path) }
        }
        return out
    }

    #if DEBUG
    private var showsSamples = false
    func show(_ samples: [TrainingSession]) { sessions = samples; showsSamples = true }
    #endif

    /// The last year of weights saved in Health, for example by a smart scale.
    func loadWeights() async {
        guard HKHealthStore.isHealthDataAvailable() else { return }
        let from = Calendar.current.date(byAdding: .year, value: -1, to: .now)
        let found = try? await HKSampleQueryDescriptor(
            predicates: [.quantitySample(type: mass, predicate: HKQuery.predicateForSamples(withStart: from, end: .now))],
            sortDescriptors: [SortDescriptor(\.startDate)]
        ).result(for: store)
        if let found {
            weights = found.map { (date: $0.startDate, kg: $0.quantity.doubleValue(for: .gramUnit(with: .kilo))) }
        }
    }

    func bodyDetails() async -> Profile {
        var p = Profile()
        p.birthYear = (try? store.dateOfBirthComponents())?.year
        switch (try? store.biologicalSex())?.biologicalSex {
        case .male: p.sex = .male
        case .female: p.sex = .female
        default: break
        }
        p.weightKg = await latest(mass, unit: .gramUnit(with: .kilo))
        p.heightCm = await latest(height, unit: .meterUnit(with: .centi))
        return p
    }

    private func latest(_ type: HKQuantityType, unit: HKUnit) async -> Double? {
        let found = try? await HKSampleQueryDescriptor(
            predicates: [.quantitySample(type: type)],
            sortDescriptors: [SortDescriptor(\.endDate, order: .reverse)],
            limit: 1
        ).result(for: store)
        return found?.first?.quantity.doubleValue(for: unit)
    }

    private func record(_ w: HKWorkout, samples: [EnergySample]) -> WorkoutRecord {
        let source = w.sourceRevision.source
        var kcal = w.statistics(for: energy)?.sumQuantity()?.doubleValue(for: .kilocalorie())
        if (kcal ?? 0) <= 0, !source.bundleIdentifier.lowercased().hasPrefix("com.apple.") {
            // Some apps save the calories beside the workout instead of inside it.
            let loose = samples
                .filter {
                    $0.bundleID == source.bundleIdentifier && $0.end > $0.start
                        && $0.start < w.endDate && $0.end > w.startDate
                }
                .reduce(0) { $0 + $1.kcal }
            kcal = loose > 0 ? loose : nil
        }
        return WorkoutRecord(
            id: w.uuid, name: w.workoutActivityType.label,
            origin: WorkoutOrigin(bundleID: source.bundleIdentifier, sourceName: source.name),
            start: w.startDate, end: w.endDate, kcal: (kcal ?? 0) > 0 ? kcal : nil,
            kind: w.workoutActivityType.kind
        )
    }
}

extension HKWorkoutActivityType {
    var kind: ActivityKind {
        switch self {
        case .running: return .running
        case .walking, .hiking: return .walking
        default: return .workouts
        }
    }

    var label: String {
        switch self {
        case .running: return "Run"
        case .walking: return "Walk"
        case .cycling: return "Ride"
        case .swimming: return "Swim"
        case .hiking: return "Hike"
        case .rowing: return "Row"
        case .yoga: return "Yoga"
        case .traditionalStrengthTraining, .functionalStrengthTraining: return "Strength training"
        case .highIntensityIntervalTraining: return "HIIT"
        default: return "Workout"
        }
    }
}

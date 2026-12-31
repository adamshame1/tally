import SwiftUI

/// The coach's review of the training log.
struct CoachSections: View {
    let lifts: [Lift]
    let missing: [TrainingSession]

    var body: some View {
        if lifts.isEmpty {
            Section {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Get your training reviewed").font(.headline)
                    Text("Import your Hevy workouts to see which lifts are stuck, which muscles you skip and what to change.").foregroundStyle(.secondary)
                }
            }
            HevyImport(note: nil)
        } else {
            let coach = Coach(lifts: lifts, now: .now)
            if !missing.isEmpty {
                HevyImport(note: "\(missing.count) \(missing.count == 1 ? "workout isn't" : "workouts aren't") imported yet, so this review leaves \(missing.count == 1 ? "it" : "them") out.")
            }

            Section {
                if coach.tips.isEmpty {
                    Text(lifts.count < 4 ? "Import a few more workouts and advice appears here." : "Nothing to change. Keep doing what you're doing.")
                        .foregroundStyle(.secondary)
                }
                ForEach(coach.tips) { tip in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(tip.title).font(.headline)
                        Text(tip.detail)
                    }
                    .padding(.vertical, 4)
                    .accessibilityElement(children: .combine)
                }
            } header: {
                Text("Next session")
            } footer: {
                if let last = lifts.map(\.start).max() {
                    Text("From \(lifts.count) \(lifts.count == 1 ? "workout" : "workouts") up to \(last.formatted(.dateTime.day().month(.abbreviated).year())). These are general training rules, so skip anything that hurts.")
                }
            }

            Section {
                if coach.stalls.isEmpty { Text("No lifts are stuck.").foregroundStyle(.secondary) }
                ForEach(coach.stalls) { stall in
                    NavigationLink { ExerciseView(name: stall.name, points: LiftMath.history(of: stall.name, in: lifts)) } label: {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(stall.name)
                            Text("No new best for \(stall.weeks) weeks, over \(stall.sessions) sessions").font(.subheadline).foregroundStyle(Theme.eaten)
                            Text("Best \(stall.best.text) on \(stall.best.day.formatted(.dateTime.day().month(.abbreviated))). Last time \(stall.last.text).")
                                .font(.subheadline).foregroundStyle(.secondary)
                        }
                    }
                }
            } header: {
                Text("Stalled lifts")
            } footer: {
                Text("A lift counts as stalled after 3 weeks and 3 sessions without more weight or more reps.")
            }

            Section {
                if !coach.knowsMuscles {
                    Text("This needs at least 4 workouts in the last 4 weeks, spread over 2 weeks or more.").foregroundStyle(.secondary)
                } else if coach.gaps.isEmpty {
                    Text("No main muscle is being skipped.").foregroundStyle(.secondary)
                }
                ForEach(coach.gaps) { gap in
                    LabeledContent {
                        Text("\(gap.setsPerWeek.setsText) sets a week").monospacedDigit()
                    } label: {
                        Text(gap.muscle.label)
                        Text(gap.daysSince.map { $0 == 0 ? "Last trained today" : "Last trained \($0) \($0 == 1 ? "day" : "days") ago" } ?? "Never trained")
                    }
                }
            } header: {
                Text("Muscles you're skipping")
            } footer: {
                let unknown = MuscleMath.unknown(in: lifts)
                Text("Under \(Coach.fewSets.setsText) sets a week over the last 4 weeks, or nothing for 2 weeks. Warm-ups don't count, and muscles that only help get half a set."
                     + (unknown.isEmpty ? "" : " Not counted, because the name doesn't say which muscle: \(unknown.joined(separator: ", "))."))
            }

            if !coach.improving.isEmpty {
                Section("Going well") {
                    ForEach(coach.improving.prefix(5), id: \.self) { name in
                        let points = LiftMath.history(of: name, in: lifts)
                        NavigationLink { ExerciseView(name: name, points: points) } label: {
                            LabeledContent(name) { if let last = points.last { Text(last.text).monospacedDigit() } }
                        }
                    }
                }
            }
            if missing.isEmpty { HevyImport(note: nil) }
        }
    }
}

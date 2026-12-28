import SwiftUI

/// What the walking widget shows.
struct Walk {
    let steps: Int
    let goal: Int
    let name: String

    init(steps: Int, goal: Int, name: String?) {
        self.steps = steps
        self.goal = max(goal, 1)
        self.name = name.flatMap { $0.isEmpty ? nil : $0 } ?? Prefs.defaultCompanionName
    }

    var home: Home { Home.reached(with: steps, goal: goal) }
    var mood: Mood { Mood(steps: steps, goal: goal) }
    var share: Double { min(1, Double(steps) / Double(goal)) }
    /// "860 to Cottage"
    var ahead: String {
        guard let next = home.next else { return "Goal reached" }
        return "\((next.stepsNeeded(goal: goal) - steps).formatted()) to \(next.name)"
    }
    var spoken: String { "\(name): \(steps.formatted()) of \(goal.formatted()) steps. \(ahead)." }
}

struct TrailSmall: View {
    let walk: Walk

    var body: some View {
        VStack(spacing: 4) {
            CompanionView(home: walk.home, mood: walk.mood)
            Text("\(walk.steps.formatted()) steps").font(.headline).monospacedDigit()
            ProgressView(value: walk.home.progress(with: walk.steps, goal: walk.goal)).tint(Theme.steps)
            Text(walk.ahead).font(.caption).foregroundStyle(.secondary)
        }
        .lineLimit(1)
        .minimumScaleFactor(0.7)
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(walk.spoken)
    }
}

struct TrailLock: View {
    let walk: Walk

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("\(walk.name): \(walk.steps.formatted())").font(.headline)
            ProgressView(value: walk.share)
            Text(walk.ahead)
        }
        .lineLimit(1)
        .minimumScaleFactor(0.7)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(walk.spoken)
    }
}

/// The snail on a trail, with a home at each point where it moves house.
struct TrailMedium: View {
    let walk: Walk

    var body: some View {
        VStack(spacing: 0) {
            HStack(alignment: .firstTextBaseline) {
                Text("\(walk.steps.formatted()) steps").font(.headline).monospacedDigit()
                Spacer()
                Text(walk.ahead).font(.subheadline).foregroundStyle(.secondary)
            }
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            GeometryReader { trail($0.size) }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(walk.spoken)
    }

    private func trail(_ size: CGSize) -> some View {
        let icon = 26.0, bar = 6.0
        let ground = size.height - icon - bar - 4
        // The drawing's feet are at 172 of 200, and its nose at about 185.
        let snail = min(ground / 0.875, size.width * 0.35)
        let nose = snail * 0.92
        func x(_ share: Double) -> Double { nose + share * (size.width - nose - icon / 2) }

        return ZStack(alignment: .topLeading) {
            Capsule().fill(.quaternary).frame(height: bar).offset(y: ground)
            Capsule().fill(Theme.steps).frame(width: walk.share < 1 ? x(walk.share) : size.width, height: bar).offset(y: ground)
            CompanionView(home: walk.home, mood: walk.mood)
                .frame(width: snail, height: snail)
                .offset(x: x(walk.share) - nose, y: ground - snail * 0.875)
            ForEach(Home.allCases.dropFirst()) { home in
                let reached = home.rawValue <= walk.home.rawValue
                HomeIcon(home: home)
                    .frame(width: icon, height: icon)
                    .grayscale(reached ? 0 : 1)
                    .opacity(reached ? 1 : 0.4)
                    .offset(x: x(home.share) - icon / 2, y: size.height - icon)
            }
        }
    }
}

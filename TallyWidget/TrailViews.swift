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
    var distance: Double { Home.distance(steps, goal: goal) }
    /// "860 to Cottage"
    var ahead: String {
        guard let next = home.next else { return "You made it to Earth" }
        return "\((next.stepsNeeded(goal: goal) - steps).formatted()) to \(next.name)"
    }
    var spoken: String { "\(name): \(steps.formatted()) of \(goal.formatted()) steps. \(ahead)." }
}

/// The whole day's walk up to the Earth, with a mark at each home.
struct StepTrack: View {
    let steps: Int
    let goal: Int

    var body: some View {
        GeometryReader { space in
            let width = space.size.width, height = space.size.height
            ZStack(alignment: .leading) {
                Capsule().fill(Color.primary.opacity(0.16))
                Rectangle().fill(Theme.steps).frame(width: width * Home.distance(steps, goal: goal))
                ForEach(Home.allCases.filter { $0 != .shell && $0 != .earth }) { home in
                    let needed = home.stepsNeeded(goal: goal)
                    Rectangle().fill(steps >= needed ? Color.white.opacity(0.75) : Color.primary.opacity(0.45))
                        .frame(width: 1.5)
                        .offset(x: width * Home.distance(needed, goal: goal) - 0.75)
                }
            }
            .frame(height: height)
            .clipShape(Capsule())
        }
        .frame(height: 7)
        .accessibilityHidden(true)
    }
}

struct TrailSmall: View {
    let walk: Walk

    var body: some View {
        VStack(spacing: 4) {
            CompanionView(home: walk.home, mood: walk.mood)
            Text("\(walk.steps.formatted()) steps").font(.headline).monospacedDigit()
            StepTrack(steps: walk.steps, goal: walk.goal)
            Text(walk.ahead).font(.caption).foregroundStyle(.primary.opacity(0.7))
        }
        .lineLimit(1)
        .minimumScaleFactor(0.7)
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(walk.spoken)
    }
}

/// The dark background of the nutrition project's widget and the pig icon.
struct Navy: View {
    var body: some View {
        LinearGradient(colors: [Color(red: 0.04, green: 0.08, blue: 0.22), Color(red: 0.10, green: 0.20, blue: 0.44)], startPoint: .top, endPoint: .bottom)
    }
}

/// A way into the nutrition project.
struct ProjectTile: View {
    /// Whether the project's link has been added in the app.
    let ready: Bool

    var body: some View {
        VStack(spacing: 6) {
            Artwork(pieces: SnailArt.pig)
            Label("Ask Claude", systemImage: "bubble.left.fill").font(.headline)
            Text(ready ? "Nutrition project" : "Tap to add your project").font(.caption).foregroundStyle(.primary.opacity(0.7))
        }
        .lineLimit(1)
        .minimumScaleFactor(0.7)
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(ready ? "Open nutrition project in Claude" : "Add your nutrition project")
    }
}

struct TrailLock: View {
    let walk: Walk

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("\(walk.name): \(walk.steps.formatted())").font(.headline)
            ProgressView(value: walk.distance)
            Text(walk.ahead)
        }
        .lineLimit(1)
        .minimumScaleFactor(0.7)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(walk.spoken)
    }
}

/// The snail on a trail to the Earth, with a picture at each home.
struct TrailMedium: View {
    let walk: Walk

    var body: some View {
        VStack(spacing: 0) {
            HStack(alignment: .firstTextBaseline) {
                Text("\(walk.steps.formatted()) steps").font(.headline).monospacedDigit()
                Spacer()
                Text(walk.ahead).font(.subheadline).foregroundStyle(.primary.opacity(0.7))
            }
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            GeometryReader { trail($0.size) }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(walk.spoken)
    }

    private func trail(_ size: CGSize) -> some View {
        let row = 24.0, bar = 6.0
        let ground = size.height - row - bar - 3
        // The drawing's feet are at 172 of 200, and its nose at about 185.
        let snail = min(ground / 0.875, size.width * 0.28)
        let nose = snail * 0.92
        func x(_ steps: Int) -> Double { nose + Home.distance(steps, goal: walk.goal) * (size.width - nose - row / 2) }

        return ZStack(alignment: .topLeading) {
            Capsule().fill(Color.primary.opacity(0.16)).frame(height: bar).offset(y: ground)
            Capsule().fill(Theme.steps).frame(width: walk.distance < 1 ? x(walk.steps) : size.width, height: bar).offset(y: ground)
            ForEach(Home.allCases.dropFirst()) { home in
                let reached = home.rawValue <= walk.home.rawValue
                HomeIcon(home: home)
                    .frame(width: row, height: row)
                    .grayscale(reached ? 0 : 1)
                    .opacity(reached ? 1 : 0.5)
                    .offset(x: x(home.stepsNeeded(goal: walk.goal)) - row / 2, y: size.height - row)
            }
            CompanionView(home: walk.home, mood: walk.mood)
                .frame(width: snail, height: snail)
                .offset(x: x(walk.steps) - nose, y: ground - snail * 0.875)
        }
    }
}

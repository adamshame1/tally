import SwiftUI

/// Weight training, runs and walks added up, and the muscles trained.
struct SummarySections: View {
    let lifts: [Lift]
    let sessions: [TrainingSession]
    let startImport: () -> Void
    @AppStorage("summaryDays") private var days = 30

    var body: some View {
        let (now, before) = MuscleMath.periods(days: days, now: .now)
        let current = MuscleMath.totals(lifts, sessions, in: now), previous = MuscleMath.totals(lifts, sessions, in: before)
        let outings = sessions.contains { $0.kind != .workouts }

        if !lifts.isEmpty || outings {
            Section {
                Picker("Period", selection: $days) {
                    Text("Last 7 days").tag(7)
                    Text("Last 30 days").tag(30)
                    Text("Last 90 days").tag(90)
                }
            } footer: {
                Text("Arrows compare with the \(days) days before.")
            }
        }

        if !lifts.isEmpty {
            Section("Weights") {
                if current.workouts == 0 {
                    Text("No weight training in the last \(days) days.").foregroundStyle(.secondary)
                } else {
                    grid {
                        tile("Workouts", "\(current.workouts)", Double(current.workouts - previous.workouts)) { $0.kcalText }
                        tile("Time", Self.hours(current.seconds), current.seconds - previous.seconds, Self.hours)
                        tile("Volume", "\(current.volume.kcalText) kg", current.volume - previous.volume) { "\($0.kcalText) kg" }
                        tile("Sets", "\(current.sets)", Double(current.sets - previous.sets)) { $0.kcalText }
                    }
                }
            }
        }

        if outings {
            Section("Runs & walks") {
                if current.outings == 0 {
                    Text("No runs or walks in the last \(days) days.").foregroundStyle(.secondary)
                } else {
                    grid {
                        tile("Activities", "\(current.outings)", Double(current.outings - previous.outings)) { $0.kcalText }
                        tile("Distance", "\(current.km.kmText) km", current.km - previous.km) { "\($0.kmText) km" }
                    }
                }
            }
        }

        if lifts.isEmpty {
            Section {
                VStack(alignment: .leading, spacing: 4) {
                    Text("See which muscles you train").font(.headline)
                    Text("Import your Hevy workouts to get your totals, a muscle chart and the body map.").foregroundStyle(.secondary)
                }
                Button("Import from Hevy", systemImage: "square.and.arrow.down", action: startImport)
            } footer: {
                Text(HevyFile.steps)
            }
            if !outings {
                Section {
                    Text("Your runs and walks are added up here once Strava saves them to Apple Health.").foregroundStyle(.secondary)
                }
            }
        } else {
            Section("Muscle distribution") {
                let a = MuscleMath.areas(MuscleMath.sets(in: lifts.filter { now.contains($0.start) }))
                let b = MuscleMath.areas(MuscleMath.sets(in: lifts.filter { before.contains($0.start) }))
                if a.isEmpty && b.isEmpty {
                    Text("No weight training in this time.").foregroundStyle(.secondary)
                } else {
                    MuscleChart(current: a, previous: b).padding(.vertical, 8)
                }
            }
            BodySections(lifts: lifts)
        }
    }

    private func grid(@ViewBuilder _ tiles: () -> some View) -> some View {
        LazyVGrid(columns: [GridItem(.flexible(), alignment: .topLeading), GridItem(.flexible(), alignment: .topLeading)], spacing: 18, content: tiles)
            .padding(.vertical, 8)
    }

    /// "13h 3m" or "45m"
    private static func hours(_ seconds: Double) -> String {
        let minutes = Int((seconds / 60).rounded())
        return minutes >= 60 ? "\(minutes / 60)h \(minutes % 60)m" : "\(minutes)m"
    }

    private func tile(_ title: String, _ value: String, _ change: Double, _ text: (Double) -> String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title).font(.subheadline).foregroundStyle(.secondary)
            Text(value).font(.title3.weight(.semibold)).monospacedDigit().minimumScaleFactor(0.7).lineLimit(1)
            if abs(change) < 0.005 {
                Text("Same as before").font(.subheadline).foregroundStyle(.secondary)
            } else {
                Label(text(abs(change)), systemImage: change > 0 ? "arrow.up" : "arrow.down")
                    .labelStyle(Tight())
                    .font(.subheadline).monospacedDigit()
                    .foregroundStyle(change > 0 ? AnyShapeStyle(Theme.movement) : AnyShapeStyle(.secondary))
                    .accessibilityLabel("\(change > 0 ? "Up" : "Down") \(text(abs(change)))")
            }
        }
        .accessibilityElement(children: .combine)
    }

    private struct Tight: LabelStyle {
        func makeBody(configuration: Configuration) -> some View {
            HStack(spacing: 4) { configuration.icon; configuration.title }
        }
    }
}

/// Sets for each part of the body on six spokes, this period over the one before.
private struct MuscleChart: View {
    let current: [BodyArea: Double]
    let previous: [BodyArea: Double]

    var body: some View {
        VStack(spacing: 12) {
            GeometryReader { box in
                let centre = CGPoint(x: box.size.width / 2, y: box.size.height / 2)
                let radius = min(box.size.width / 2 - 70, box.size.height / 2 - 26)
                let most = max(1, (Array(current.values) + Array(previous.values)).max() ?? 1)
                ZStack {
                    ForEach(1..<5) { ring in
                        shape(centre, radius) { _ in Double(ring) / 4 }.stroke(Color.secondary.opacity(0.25), lineWidth: 1)
                    }
                    Path { p in
                        for i in BodyArea.allCases.indices { p.move(to: centre); p.addLine(to: point(centre, radius, i)) }
                    }
                    .stroke(Color.secondary.opacity(0.25), lineWidth: 1)
                    shape(centre, radius) { (previous[$0] ?? 0) / most }.stroke(Theme.resting, style: StrokeStyle(lineWidth: 2, lineJoin: .round, dash: [5, 4]))
                    shape(centre, radius) { (current[$0] ?? 0) / most }.fill(Theme.workout.opacity(0.25))
                    shape(centre, radius) { (current[$0] ?? 0) / most }.stroke(Theme.workout, style: StrokeStyle(lineWidth: 2.5, lineJoin: .round))
                    ForEach(BodyArea.allCases.indices, id: \.self) { i in
                        let area = BodyArea.allCases[i], corner = point(centre, radius, i)
                        VStack(spacing: 0) {
                            Text(area.rawValue).foregroundStyle(.secondary)
                            Text((current[area] ?? 0).setsText).fontWeight(.semibold).monospacedDigit()
                        }
                        .font(.footnote)
                        .position(x: corner.x + (corner.x - centre.x) / radius * 34, y: corner.y + (corner.y - centre.y) / radius * 20)
                    }
                }
            }
            .frame(height: 270)
            HStack(spacing: 18) {
                legend("This period") { Capsule().fill(Theme.workout).frame(width: 18, height: 3) }
                legend("Before") {
                    Path { $0.move(to: CGPoint(x: 0, y: 1.5)); $0.addLine(to: CGPoint(x: 18, y: 1.5)) }
                        .stroke(Theme.resting, style: StrokeStyle(lineWidth: 2, dash: [5, 4])).frame(width: 18, height: 3)
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Sets per body part. " + BodyArea.allCases.map {
            "\($0.rawValue) \((current[$0] ?? 0).setsText), before \((previous[$0] ?? 0).setsText)"
        }.joined(separator: ". "))
    }

    private func legend(_ text: String, @ViewBuilder mark: () -> some View) -> some View {
        HStack(spacing: 6) { mark(); Text(text).font(.footnote).foregroundStyle(.secondary) }
    }

    /// The first corner is at the top right and the rest go clockwise.
    private func point(_ centre: CGPoint, _ length: Double, _ i: Int) -> CGPoint {
        let angle = (Double(i) * 60 - 60) * .pi / 180
        return CGPoint(x: centre.x + length * cos(angle), y: centre.y + length * sin(angle))
    }

    private func shape(_ centre: CGPoint, _ radius: Double, _ share: (BodyArea) -> Double) -> Path {
        var p = Path()
        p.addLines(BodyArea.allCases.indices.map { point(centre, radius * share(BodyArea.allCases[$0]), $0) })
        p.closeSubpath()
        return p
    }
}

/// The muscles trained in a week, or on one day of it.
struct BodySections: View {
    let lifts: [Lift]
    /// 0 is this week, -1 the one before.
    @State private var week = 0
    /// nil shows the whole week.
    @State private var picked: Date?

    var body: some View {
        let calendar = Calendar.current
        let start = calendar.date(byAdding: .weekOfYear, value: week, to: calendar.dateInterval(of: .weekOfYear, for: .now)?.start ?? .now) ?? .now
        let days = (0..<7).compactMap { calendar.date(byAdding: .day, value: $0, to: start) }
        let mine = lifts.filter { lift in
            picked.map { calendar.isDate(lift.start, inSameDayAs: $0) } ?? days.contains { calendar.isDate(lift.start, inSameDayAs: $0) }
        }
        let sets = MuscleMath.sets(in: mine)

        Section("Body distribution") {
            HStack {
                Button("Week before", systemImage: "chevron.left") { move(-1) }
                Spacer()
                Text("\(start.formatted(.dateTime.day().month(.abbreviated))) – \((days.last ?? start).formatted(.dateTime.day().month(.abbreviated)))")
                    .font(.headline)
                Spacer()
                Button("Week after", systemImage: "chevron.right") { move(1) }.disabled(week == 0)
            }
            .labelStyle(.iconOnly)
            .buttonStyle(.borderless)
            .listRowSeparator(.hidden)

            HStack(spacing: 6) {
                ForEach(days, id: \.self) { day in
                    let on = picked == day, trained = lifts.contains { calendar.isDate($0.start, inSameDayAs: day) }
                    Button { picked = on ? nil : day } label: {
                        VStack(spacing: 5) {
                            Text(day.formatted(.dateTime.weekday(.narrow))).font(.caption).foregroundStyle(on ? AnyShapeStyle(.background) : AnyShapeStyle(.secondary))
                            Text(day.formatted(.dateTime.day())).font(.callout.weight(.medium)).monospacedDigit()
                                .foregroundStyle(on ? AnyShapeStyle(.background) : AnyShapeStyle(.primary))
                            Circle().fill(trained ? (on ? AnyShapeStyle(.background) : AnyShapeStyle(Theme.workout)) : AnyShapeStyle(.clear)).frame(width: 5, height: 5)
                        }
                        .frame(maxWidth: .infinity, minHeight: 58)
                        .background(on ? AnyShapeStyle(Theme.workout) : AnyShapeStyle(.quaternary.opacity(0.5)), in: RoundedRectangle(cornerRadius: 10))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(day.formatted(date: .complete, time: .omitted) + (trained ? ", trained" : ""))
                    .accessibilityAddTraits(on ? .isSelected : [])
                }
            }
            .listRowSeparator(.hidden)

            VStack(spacing: 14) {
                BodyMap(sets: sets).frame(height: 340)
                HStack(spacing: 8) {
                    Text("Fewer sets")
                    Capsule().fill(LinearGradient(colors: [Theme.bodyLow, Theme.bodyHigh], startPoint: .leading, endPoint: .trailing)).frame(width: 90, height: 6)
                    Text("More")
                }
                .font(.footnote).foregroundStyle(.secondary)
                .accessibilityHidden(true)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 8)
        }

        Section {
            if sets.isEmpty {
                Text(picked == nil ? "No weight training this week." : "No weight training on this day.").foregroundStyle(.secondary)
            } else {
                LabeledContent { Text(sets.values.reduce(0, +).setsText).fontWeight(.semibold).monospacedDigit() } label: { Text("Total").fontWeight(.semibold) }
                ForEach(Muscle.allCases.filter { sets[$0] != nil }.sorted { (sets[$0] ?? 0) > (sets[$1] ?? 0) }) { muscle in
                    LabeledContent(muscle.label) { Text((sets[muscle] ?? 0).setsText).monospacedDigit() }
                }
                LabeledContent("Not trained") {
                    Text(Muscle.allCases.filter { sets[$0] == nil }.map(\.rawValue).joined(separator: ", ")).multilineTextAlignment(.trailing)
                }
            }
        } header: {
            Text("Sets per muscle")
        } footer: {
            let unknown = MuscleMath.unknown(in: mine)
            Text("The main muscle of an exercise gets a whole set and the ones that help get half."
                 + (unknown.isEmpty ? "" : " Not counted, because the name doesn't say which muscle: \(unknown.joined(separator: ", ")).")
                 + (picked == nil ? " Tap a day to see only that one." : " Tap the day again to see the whole week."))
        }
    }

    private func move(_ by: Int) {
        week = min(0, week + by)
        picked = nil
    }
}

/// The body from the front and the back. The more sets a muscle had, the stronger its colour.
private struct BodyMap: View {
    let sets: [Muscle: Double]

    var body: some View {
        Canvas { canvas, size in
            let gap = 8.0, wide = 2 * BodyArt.halfWidth
            let scale = min(size.height / BodyArt.height, size.width / (2 * wide + gap))
            let most = max(1, sets.values.max() ?? 1)
            for (muscles, skin, middle) in [(Self.front, Self.frontSkin, -(wide + gap) / 2), (Self.back, Self.backSkin, (wide + gap) / 2)] {
                for side in [1.0, -1.0] {
                    let place = CGAffineTransform(translationX: size.width / 2 + middle * scale, y: 0).scaledBy(x: side * scale, y: scale)
                    let shape = skin.applying(place)
                    canvas.fill(shape, with: .color(Theme.bodySkin))
                    var inside = canvas
                    inside.clip(to: shape)
                    for muscle in muscles {
                        let area = muscle.shape.applying(place)
                        if let name = muscle.name, let done = sets[name] {
                            // Solid, then the strong colour on top, which gives an exact blend of the two.
                            inside.fill(area, with: .color(Theme.bodyLow))
                            inside.fill(area, with: .color(Theme.bodyHigh.opacity(done / most)))
                        } else {
                            inside.fill(area, with: .color(Theme.bodyMuscle))
                        }
                        inside.stroke(muscle.fibres.applying(place), with: .color(Theme.bodySkin.opacity(0.6)), lineWidth: 0.32 * scale)
                        // The gap that keeps each muscle apart from the next.
                        inside.stroke(area, with: .color(Theme.bodySkin), style: StrokeStyle(lineWidth: 0.9 * scale, lineJoin: .round))
                    }
                }
            }
        }
        .accessibilityElement()
        .accessibilityLabel("Front and back of the body, with the trained muscles coloured")
    }

    private struct Piece {
        let name: Muscle?
        let shape: Path
        let fibres: Path

        init(_ name: Muscle?, _ numbers: String) {
            let n = numbers.split(separator: " ").compactMap { Double($0) }
            let points = stride(from: 0, to: n.count - 1, by: 2).map { CGPoint(x: n[$0], y: n[$0 + 1]) }
            let a = Array(points[0..<4]), b = Array(points[4..<8])
            self.name = name
            shape = Path { p in
                p.move(to: a[0])
                p.addCurve(to: a[3], control1: a[1], control2: a[2])
                p.addLine(to: b[3])
                p.addCurve(to: b[0], control1: b[2], control2: b[1])
                p.closeSubpath()
            }
            // A fibre about every 2 units where the muscle is widest.
            let width = zip(a, b).map { abs($0.x - $1.x) + abs($0.y - $1.y) }.max() ?? 0
            let count = max(2, Int((width / 2.1).rounded()))
            fibres = Path { p in
                for i in 1..<count {
                    let t = Double(i) / Double(count)
                    let c = zip(a, b).map { CGPoint(x: $0.x + ($1.x - $0.x) * t, y: $0.y + ($1.y - $0.y) * t) }
                    p.move(to: c[0])
                    p.addCurve(to: c[3], control1: c[1], control2: c[2])
                }
            }
        }
    }

    private static let front = BodyArt.front.map { Piece($0.0, $0.1) }
    private static let back = BodyArt.back.map { Piece($0.0, $0.1) }
    private static let frontSkin = skin(BodyArt.outline)
    private static let backSkin = skin(BodyArt.outline + [BodyArt.seat])

    private static func skin(_ parts: [String]) -> Path {
        var out = Path()
        for part in parts {
            var rest = part.split(separator: " ")[...]
            func next() -> CGPoint {
                let x = Double(rest.removeFirst()) ?? 0, y = Double(rest.removeFirst()) ?? 0
                return CGPoint(x: x, y: y)
            }
            while let step = rest.popFirst() {
                switch step {
                case "M": out.move(to: next())
                case "L": out.addLine(to: next())
                case "C":
                    let a = next(), b = next(), end = next()
                    out.addCurve(to: end, control1: a, control2: b)
                default: out.closeSubpath()
                }
            }
        }
        return out
    }
}

extension Double {
    /// "3.5" or "12"
    var setsText: String { formatted(.number.precision(.fractionLength(0...1))) }
}

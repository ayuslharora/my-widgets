import SwiftUI
import WidgetKit

// Clock, Month, Countdown and Storage: widgets that need no permission. Then Codex.

/// The hour as a glass, which fills with water while its minutes pass.
struct ClockView: View {
    let now: Date, on: Bool
    var body: some View {
        let h = Calendar.current.component(.hour, from: now), halves = DateFormatter.dateFormat(fromTemplate: "j", options: 0, locale: .current)?.contains("a") ?? false
        let hour = "\(halves ? (h + 11) % 12 + 1 : h)", part = Double(Calendar.current.component(.minute, from: now)) / 60
        let big = Text(hour).font(.system(size: 108, weight: .heavy, design: .rounded)).kerning(-3).fixedSize().frame(width: 132, height: 92, alignment: .leading)
        let top = 85 - 78 * part, wheel: CGFloat = 640
        VStack(spacing: 0) {
            ZStack {
                big.foregroundStyle(.white.opacity(0.17))
                ZStack {
                    WaterWheel(waves: 30, height: 3.5).fill(mint.opacity(0.45)).frame(width: wheel, height: wheel).spinBack(120, on).position(x: 66, y: top + wheel / 2 - 4)
                    WaterWheel(waves: 38, height: 2.5).fill(mint).frame(width: wheel, height: wheel).spin(90, on).position(x: 66, y: top + wheel / 2)
                    LinearGradient(colors: [.clear, .black.opacity(0.35)], startPoint: UnitPoint(x: 0.5, y: top / 92), endPoint: .bottom)
                }.frame(width: 132, height: 92).mask { big }.widgetAccentable()
            }.frame(width: 132, height: 92).clipped()
            Spacer(minLength: 0)
            HStack(alignment: .firstTextBaseline) {
                Text(now.formatted(date: .omitted, time: .shortened)).font(figure(19, .semibold)).monospacedDigit()
                Spacer(minLength: 2)
                Text(now.formatted(.dateTime.weekday(.abbreviated))).font(.system(size: 12, weight: .medium)).foregroundStyle(soft)
            }.lineLimit(1).minimumScaleFactor(0.7)
        }.accessibilityElement().accessibilityLabel(now.formatted(date: .omitted, time: .shortened))
    }
}

/// A bead for each day, on a wire for each week. Beads fill as the month goes by.
struct MonthView: View {
    let now: Date, on: Bool
    var body: some View {
        let c = Calendar.current, first = c.dateInterval(of: .month, for: now)!.start, count = c.range(of: .day, in: .month, for: now)!.count
        let blank = (c.component(.weekday, from: first) - c.firstWeekday + 7) % 7, today = c.component(.day, from: now), letters = c.veryShortStandaloneWeekdaySymbols, left = count - today
        VStack(alignment: .leading, spacing: 0) {
            Text(now.formatted(.dateTime.month(.wide))).font(figure(18, .semibold))
            Text(left == 0 ? "Last day" : "\(left) \(left == 1 ? "day" : "days") left").font(.system(size: 11)).foregroundStyle(soft)
            Spacer(minLength: 2)
            HStack(spacing: 0) { ForEach(0..<7) { i in Text(letters[(i + c.firstWeekday - 1) % 7]).font(.system(size: 9, weight: .medium)).foregroundStyle(soft).frame(maxWidth: .infinity) } }
            ForEach(0..<((blank + count + 6) / 7), id: \.self) { week in
                HStack(spacing: 0) { ForEach(0..<7) { i in
                    let day = week * 7 + i - blank + 1
                    ZStack {
                        if day == today {
                            Circle().stroke(AngularGradient(colors: [orange.opacity(0), orange], center: .center), lineWidth: 1.2).frame(width: 21, height: 21).spin(5, on)
                            Circle().fill(orange).frame(width: 17, height: 17)
                            Text("\(day)").font(figure(10, .bold)).foregroundStyle(.black).fixedSize()
                        } else if day > 0, day < today { Circle().fill(lit(mint, 0.55)).frame(width: 9, height: 9) }
                        else if day > 0, day <= count { Circle().fill(Color(white: 0.2)).overlay(Circle().strokeBorder(.white.opacity(0.75), lineWidth: 1.2)).frame(width: 9, height: 9) }
                    }.frame(maxWidth: .infinity)
                } }.frame(height: 13.5).background { Capsule().fill(.white.opacity(0.18)).frame(height: 1) }
            }
        }.accessibilityElement().accessibilityLabel(now.formatted(date: .complete, time: .omitted))
    }
}

/// A flower with a petal for each day left. It slowly turns, and loses one every night.
struct CountdownView: View {
    let name: String?, date: Date?, now: Date, on: Bool
    var body: some View {
        if let date {
            let c = Calendar.current, days = c.dateComponents([.day], from: c.startOfDay(for: now), to: c.startOfDay(for: date)).day ?? 0
            let petals = min(max(days, 0), 150), inner = 27.0, outer = 48.0, space = outer * outer - inner * inner, size = min(9, 1.25 * (space / Double(max(petals, 1))).squareRoot())
            VStack(spacing: 0) {
                ZStack {
                    ZStack { ForEach(0..<petals, id: \.self) { i in
                        // Each petal a golden angle after the last, as in a sunflower.
                        let share = (Double(i) + 0.5) / Double(petals), far = (inner * inner + space * share).squareRoot() - size * 0.2, angle = Double(i) * 137.508
                        Capsule().fill(share < 0.34 ? yellow : share < 0.67 ? orange : alarm).frame(width: size * 0.72, height: size * 1.1).offset(y: -far).rotationEffect(.degrees(angle))
                    } }.frame(width: 96, height: 96).spin(80, on)
                    VStack(spacing: -3) {
                        Text(days == 0 ? "Now" : "\(abs(days))").font(figure(days == 0 ? 17 : abs(days) > 99 ? 17 : 22, .bold)).monospacedDigit()
                        if days != 0 { Text(days < 0 ? "ago" : days == 1 ? "day" : "days").font(.system(size: 9, weight: .medium)).foregroundStyle(soft) }
                    }
                }.frame(width: 96, height: 98)
                Spacer(minLength: 0)
                Text(name.flatMap { $0.isEmpty ? nil : $0 } ?? "Countdown").font(.system(size: 13, weight: .semibold))
                Text(date.formatted(.dateTime.weekday().day().month())).font(.system(size: 11)).foregroundStyle(soft)
            }.lineLimit(1).frame(maxWidth: .infinity)
        } else { Empty(title: "No date yet", line: "Open My Widgets and choose one.") }
    }
}

struct Storage {
    var free: Int64 = 182_000_000_000, total: Int64 = 494_000_000_000
    var used: Double { total > 0 ? 1 - Double(free) / Double(total) : 0 }
    static func now() -> Storage? {
        guard let v = try? URL(fileURLWithPath: "/System/Volumes/Data").resourceValues(forKeys: [.volumeTotalCapacityKey, .volumeAvailableCapacityKey, .volumeAvailableCapacityForImportantUsageKey]),
              let total = v.volumeTotalCapacity, total > 0 else { return nil }
        // The second number counts space that macOS clears by itself, as Finder does. It can be missing.
        return Storage(free: max(Int64(v.volumeAvailableCapacity ?? 0), v.volumeAvailableCapacityForImportantUsage ?? 0), total: Int64(total))
    }
}
/// A brick wall, laid from the ground up. Every other row starts with half a brick.
struct Wall: Shape {
    let share: Double
    func path(in r: CGRect) -> Path {
        var p = Path()
        let rows = 8, gap = 2.5, tall = (r.height - gap * Double(rows - 1)) / Double(rows), wide = (r.width + gap) / 6
        for row in 0..<rows {
            let y = r.maxY - Double(row) * (tall + gap) - tall, end = min(max(share * Double(rows) - Double(row), 0), 1) * r.width
            for i in 0...6 {
                let x = Double(i) * wide - (row % 2 == 1 ? wide / 2 : 0), from = max(x, 0), to = min(x + wide - gap, r.width)
                // A brick is laid or it isn't: half of it must fall inside.
                if to - from > 1, (from + to) / 2 <= end { p.addRoundedRect(in: CGRect(x: from, y: y, width: to - from, height: tall), cornerSize: CGSize(width: 2, height: 2)) }
            }
        }
        return p
    }
}
struct StorageView: View {
    let s: Storage?, on: Bool
    private func size(_ b: Int64) -> String { b >= 1_000_000_000_000 ? "\((Double(b) / 1e12).formatted(.number.precision(.fractionLength(0...1)))) TB" : "\(Int((Double(b) / 1e9).rounded())) GB" }
    var body: some View {
        if let s {
            let percent = Int((s.used * 100).rounded()), color = level(percent, good: ..<75, fair: ..<90)
            VStack(alignment: .leading, spacing: 0) {
                ZStack {
                    Wall(share: 1).fill(.white.opacity(0.09))
                    Wall(share: s.used).fill(LinearGradient(colors: [color, color.opacity(0.5)], startPoint: .top, endPoint: .bottom)).overlay { Sheen(seconds: 9, on: on).mask { Wall(share: s.used) } }.widgetAccentable()
                }.frame(height: 86)
                Spacer(minLength: 0)
                Text("\(size(s.free)) free").font(figure(18, .semibold))
                Text("\(percent)% of \(size(s.total)) used").font(.system(size: 11)).foregroundStyle(soft)
            }.lineLimit(1).minimumScaleFactor(0.7)
        } else { Empty(title: "No reading", line: "The disk couldn't be read.") }
    }
}

/// One photo, changing to the next with the chosen animation. In a widget, macOS plays it when the next photo is due.
struct PhotoCard: View {
    let id: String, image: NSImage, change: PhotoChange
    var body: some View {
        ZStack {
            Color.black
            GeometryReader { g in Image(nsImage: image).resizable().scaledToFill().frame(width: g.size.width, height: g.size.height).clipped() }
                .id(id).transition(change.transition)
        }.clipped().animation(change == .none ? nil : .smooth(duration: 0.9), value: id)
    }
}
extension PhotoChange {
    var transition: AnyTransition {
        switch self {
        case .none: .identity
        case .fade: .opacity
        case .push: .push(from: .trailing)
        case .rise: .push(from: .bottom)
        case .zoom: .asymmetric(insertion: .scale(scale: 1.35).combined(with: .opacity), removal: .opacity)
        case .blur: AnyTransition(.blurReplace)
        }
    }
}

/// The last two weeks with Codex or Claude as a constellation: a star for each day, higher and brighter the longer you worked.
struct CodexView: View {
    let c: Codex?, now: Date, on: Bool; var title = "Codex", tint = violet
    var body: some View {
        if let c {
            let top = Double(max(c.days.max() ?? 0, 30)), total = c.days.reduce(0, +)
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 0) {
                        Text(title).font(.system(size: 13, weight: .semibold))
                        Text(length(total)).font(figure(27)).monospacedDigit().foregroundStyle(tint)
                    }
                    Spacer()
                    if let l = c.limit {
                        VStack(alignment: .trailing, spacing: 2) {
                            Text("\(l.left(now))% left").font(.system(size: 13, weight: .semibold)).foregroundStyle(level(100 - l.left(now), good: ...50, fair: ..<80))
                            if l.resets > now { Text("Resets \(l.resets.timeIntervalSince(now) < 86400 ? "in \(length(max(1, Int(l.resets.timeIntervalSince(now) / 60))))" : l.resets.formatted(.dateTime.day().month()))").font(.system(size: 11)).foregroundStyle(soft) }
                        }
                    }
                }
                GeometryReader { g in
                    let stars = c.days.enumerated().map { CGPoint(x: 6 + (g.size.width - 12) * Double($0.offset) / Double(max(c.days.count - 1, 1)), y: g.size.height - 7 - (g.size.height - 16) * (Double($0.element) / top).squareRoot()) }
                    Specks(count: 260, inner: 0, outer: 230, seed: 5, tall: 1, wide: 1).fill(.white.opacity(0.35)).frame(width: 460, height: 460).spin(600, on).position(x: g.size.width / 2, y: 120).frame(width: g.size.width, height: g.size.height).clipped()
                    Path { p in p.addLines(stars) }.stroke(tint.opacity(0.45), lineWidth: 1)
                    ForEach(stars.indices, id: \.self) { i in
                        let share = Double(c.days[i]) / top, size = c.days[i] == 0 ? 3 : 5 + 5 * share
                        ZStack {
                            if c.days[i] > 0 { Circle().fill(RadialGradient(colors: [tint.opacity(0.6), .clear], center: .center, startRadius: 0, endRadius: size * 1.7)).frame(width: size * 3.4, height: size * 3.4) }
                            Circle().fill(c.days[i] == 0 ? tint.opacity(0.6) : .white).frame(width: size, height: size)
                            if i == stars.count - 1 { Circle().stroke(AngularGradient(colors: [orange.opacity(0), orange], center: .center), lineWidth: 1.5).frame(width: size + 8, height: size + 8).spin(4, on) }
                        }.position(stars[i])
                    }
                }.padding(.vertical, 2)
                HStack { Text("2 weeks ago"); Spacer(); Text("Today") }.font(.system(size: 11)).foregroundStyle(soft)
            }.lineLimit(1)
        } else { Empty(title: "No Codex yet", line: "Use Codex once and your days will show up here.") }
    }
}

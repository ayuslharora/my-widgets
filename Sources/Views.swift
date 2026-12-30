import SwiftUI
import WidgetKit

let mint = Color(red: 0.47, green: 0.84, blue: 0.70), orange = Color(red: 1, green: 0.62, blue: 0.26)
let soft = Color.white.opacity(0.75), alarm = Color(red: 1, green: 0.45, blue: 0.40), yellow = Color(red: 1, green: 0.82, blue: 0.30)
let clay = Color(red: 0.96, green: 0.63, blue: 0.49)
let violet = Color(red: 0.70, green: 0.66, blue: 1)
/// Green, orange or red.
func level<A: RangeExpression, B: RangeExpression>(_ n: Int, good: A, fair: B) -> Color where A.Bound == Int, B.Bound == Int { good.contains(n) ? mint : fair.contains(n) ? orange : alarm }

/// Big figures share one rounded face, so the widgets look like a set.
func figure(_ size: CGFloat, _ weight: Font.Weight = .medium) -> Font { .system(size: size, weight: weight, design: .rounded) }
/// A colour lit from above.
func lit(_ c: Color, _ low: Double = 0.62) -> LinearGradient { LinearGradient(colors: [c, c.opacity(low)], startPoint: .top, endPoint: .bottom) }

struct Glass: View {
    let style: Style
    var body: some View {
        ZStack {
            if let blur = style.blur, blur > 0 {
                // The dark blur alone dims what is behind it by about a third. The light one on top brings that back.
                Rectangle().fill(.ultraThinMaterial).environment(\.colorScheme, .dark).opacity(blur)
                Rectangle().fill(.ultraThinMaterial).environment(\.colorScheme, .light).opacity(blur * 0.72)
            }
            Color.black.opacity(style.black)
            // Kept dark enough for white words.
            if let c = Color(hex: style.tint) { c.opacity(0.62); Color.black.opacity(max(c.brightness - 0.35, 0) * 0.9) }
            // Light falling on the top left corner of the glass.
            RadialGradient(colors: [.white.opacity(0.13), .clear], center: .topLeading, startRadius: 0, endRadius: 260)
        }
    }
}

// MARK: Movement. Everything here is a steady turn, the one thing a widget can do nonstop.

extension View {
    func spin(_ seconds: Double, _ on: Bool) -> some View { modifier(Spin(seconds: seconds, on: on)) }
    /// The same turn the other way, by mirroring before and after.
    func spinBack(_ seconds: Double, _ on: Bool) -> some View { scaleEffect(x: -1).spin(seconds, on).scaleEffect(x: -1) }
    /// Drifts in a small circle and stays upright.
    func drift(_ radius: CGFloat, _ seconds: Double, _ on: Bool) -> some View {
        spinBack(seconds, on).offset(x: radius).frame(width: 60, height: 60).spin(seconds, on)
    }
}
private struct Spin: ViewModifier {
    let seconds: Double, on: Bool
    @Environment(\.moving) private var moving
    func body(content: Content) -> some View {
        if !on || !moving { content }
        else if seconds <= 60 { content._clockHandRotationEffect(.custom(seconds), in: .current, anchor: .center) }
        else {
            // macOS draws a turn slower than a minute again for every frame, which kept Notification Center busy and made it
            // open late. Two quick turns against each other cost next to nothing, and what is left of them is the slow one.
            content._clockHandRotationEffect(.custom(20), in: .current, anchor: .center)
                .scaleEffect(x: -1)._clockHandRotationEffect(.custom(1 / (1 / 20 - 1 / seconds)), in: .current, anchor: .center).scaleEffect(x: -1)
        }
    }
}
/// False for the previews in the app's window that you can't see, because every turn costs power. Always true in a widget.
private struct Moving: EnvironmentKey { static let defaultValue = true }
/// True in the app's window, false in a widget.
private struct Preview: EnvironmentKey { static let defaultValue = false }
extension EnvironmentValues {
    var moving: Bool { get { self[Moving.self] } set { self[Moving.self] = newValue } }
    var preview: Bool { get { self[Preview.self] } set { self[Preview.self] = newValue } }
}
/// A huge wheel with a wavy rim. Only its top edge shows, so turning it looks like flowing water.
struct WaterWheel: Shape {
    let waves: Double, height: Double
    func path(in r: CGRect) -> Path {
        var p = Path()
        let c = CGPoint(x: r.midX, y: r.midY), radius = r.width / 2 - height
        for i in 0..<1440 {
            let a = Double(i) / 1440 * 2 * .pi, d = radius + sin(a * waves) * height
            let q = CGPoint(x: c.x + cos(a) * d, y: c.y + sin(a) * d)
            if i == 0 { p.move(to: q) } else { p.addLine(to: q) }
        }
        p.closeSubpath()
        return p
    }
}
/// Light that sweeps along a bar.
struct Sheen: View {
    let seconds: Double, on: Bool
    var body: some View {
        if on {
            GeometryReader { g in
                let d = max(g.size.width * 1.6, 60)
                AngularGradient(stops: [.init(color: .clear, location: 0), .init(color: .white.opacity(0.75), location: 0.06), .init(color: .clear, location: 0.12), .init(color: .clear, location: 1)], center: .center)
                    .frame(width: d, height: d).spin(seconds, on).position(x: g.size.width / 2, y: g.size.height / 2 + d * 0.3)
            }
        }
    }
}
/// A dot with a small comet circling it.
struct Comet: View {
    let color: Color, seconds: Double, on: Bool
    var body: some View {
        ZStack {
            Circle().fill(color).frame(width: 6, height: 6)
            Circle().stroke(AngularGradient(colors: [color.opacity(0), color], center: .center), lineWidth: 1.5).frame(width: 12, height: 12).spin(seconds, on)
        }.frame(width: 14, height: 14)
    }
}

struct BatteryView: View {
    let b: Battery, on: Bool
    var body: some View {
        let water = b.plugged || b.level > 40 ? mint : b.level > 20 ? yellow : alarm, top = 58 * (1 - CGFloat(b.level) / 100), wheel: CGFloat = 400
        VStack(spacing: 0) {
            ZStack {
                Color.white.opacity(0.1)
                WaterWheel(waves: 22, height: 3.5).fill(water.opacity(0.45)).frame(width: wheel, height: wheel).spinBack(b.charging ? 38 : 60, on).position(x: 45, y: top + wheel / 2 - 3)
                // Drops on small wheels: they leap out of the water, fall back in and never stop.
                ForEach(0..<5) { i in
                    let leap = [11.0, 15, 9, 17, 12][i] * (b.charging ? 1.5 : 1), size = [4.0, 3, 3.5, 3, 4.5][i]
                    Circle().fill(water).frame(width: size, height: size).offset(y: -leap).frame(width: 60, height: 60)
                        .rotationEffect(.degrees(Double(i) * 72)).spin([2.6, 3.4, 2.1, 3.9, 3.0][i] / (b.charging ? 1.4 : 1), on)
                        .position(x: [14.0, 30, 46, 62, 77][i], y: top + 5)
                }
                WaterWheel(waves: 28, height: 2.5).fill(water).frame(width: wheel, height: wheel).spin(b.charging ? 28 : 50, on).position(x: 45, y: top + wheel / 2).widgetAccentable()
                // Deeper water is darker.
                LinearGradient(colors: [.clear, .black.opacity(0.42)], startPoint: UnitPoint(x: 0.5, y: min(top / 58 + 0.1, 0.95)), endPoint: .bottom)
            }
            .frame(width: 90, height: 58).clipShape(RoundedRectangle(cornerRadius: 4)).padding(4)
            .overlay(RoundedRectangle(cornerRadius: 8).stroke(.white.opacity(0.85), lineWidth: 2))
            .overlay { if b.plugged { Image(systemName: "bolt.fill").font(.system(size: 20)).foregroundStyle(.white).shadow(radius: 3) } }
            Capsule().fill(.white.opacity(0.85)).frame(width: 120, height: 5).padding(.top, 4)
            Spacer(minLength: 4)
            HStack(alignment: .firstTextBaseline) {
                Text("\(b.level)%").font(figure(27))
                Spacer()
                if let h = b.headphones { Label("\(h)%", systemImage: "headphones").font(.system(size: 12, weight: .medium)) }
            }
            Text(b.note).font(.system(size: 11)).foregroundStyle(soft).frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

struct WeatherView: View {
    let w: Weather?, now: Date, on: Bool
    var body: some View {
        if let w {
            VStack(alignment: .leading, spacing: 1) {
                Text("\(Int(w.now.rounded()))°").font(figure(40, .semibold)).frame(height: 40)
                Text(w.place).font(.system(size: 12, weight: .medium)).lineLimit(1)
                Spacer(minLength: 0)
                Text("\(Int((w.hours.last ?? w.now).rounded()))° by \(w.times.last ?? "")").font(.system(size: 13, weight: .semibold))
                Text(w.advice).font(.system(size: 11)).foregroundStyle(.white.opacity(0.9))
            }.frame(maxWidth: .infinity, alignment: .leading)
        } else { Empty(title: "No weather", line: "Connect to the internet and it will come back.") }
    }
}

struct Empty: View {
    let title: String, line: String
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.system(size: 15, weight: .semibold))
            Text(line).font(.system(size: 12)).foregroundStyle(soft)
        }.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

struct TodayView: View {
    let day: Day, now: Date, on: Bool
    func place(_ d: Date) -> Double {
        let s = Calendar.current.startOfDay(for: now).addingTimeInterval(6 * 3600)
        return min(max(d.timeIntervalSince(s) / (18 * 3600), 0), 1)
    }
    var words: (String, String) {
        func t(_ d: Date) -> String { d.formatted(date: .omitted, time: .shortened) }
        if let on = day.plans.first(where: { $0.start <= now && $0.end > now }) { return (on.title, "Until \(t(on.end))") }
        if let next = day.plans.first(where: { $0.start > now }) { return ("Free for \(length(max(1, Int(next.start.timeIntervalSince(now) / 60))))", "Then \(next.title) at \(t(next.start))") }
        return (day.plans.isEmpty ? "Nothing planned" : "Done for today", day.calendar ? "The rest of the day is free" : "Allow Calendar in My Widgets")
    }
    var body: some View {
        VStack(spacing: 0) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(words.0).font(figure(25, .semibold)).minimumScaleFactor(0.6)
                    Text(words.1).font(.system(size: 12)).foregroundStyle(soft)
                }
                Spacer(minLength: 10)
                Text(now.formatted(.dateTime.weekday(.abbreviated)) + " " + now.formatted(.dateTime.day())).font(figure(14, .semibold)).foregroundStyle(soft).fixedSize()
            }.lineLimit(1)
            Spacer()
            GeometryReader { g in
                let w = g.size.width
                ZStack(alignment: .leading) {
                    Color.white.opacity(0.13)
                    ForEach(1..<18) { h in Rectangle().fill(.white.opacity(h % 6 == 0 ? 0.3 : 0.1)).frame(width: 1).offset(x: w * Double(h) / 18) }
                    Color.white.opacity(0.17).overlay(Sheen(seconds: 7, on: on)).clipped().frame(width: w * place(now))
                    ForEach(Array(day.plans.enumerated()), id: \.offset) { _, p in
                        RoundedRectangle(cornerRadius: 6).fill(lit(orange, 0.75)).frame(width: max(w * (place(p.end) - place(p.start)), 5)).offset(x: w * place(p.start)).widgetAccentable()
                    }
                }.clipShape(RoundedRectangle(cornerRadius: 8))
                Capsule().fill(.white).frame(width: 2.5, height: 38).shadow(color: .white.opacity(0.8), radius: 4)
                    .position(x: min(max(w * place(now), 2), w - 2), y: 14)
            }.frame(height: 28)
            HStack { Text("6 AM"); Spacer(); Text("12 PM"); Spacer(); Text("6 PM"); Spacer(); Text("12 AM") }
                .font(.system(size: 11)).foregroundStyle(soft).padding(.top, 9)
        }
    }
}

struct InternshipsView: View {
    let i: Internships?, on: Bool
    var body: some View {
        if let i {
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(i.next?.title ?? "Nothing due").font(.system(size: 16, weight: .semibold))
                        Text(i.next?.task ?? "No tests or deadlines waiting").font(.system(size: 12)).foregroundStyle(soft)
                    }
                    Spacer()
                    if let n = i.next {
                        VStack(alignment: .trailing, spacing: 2) {
                            HStack(spacing: 6) {
                                Comet(color: orange, seconds: 3, on: on)
                                Text(n.day).font(.system(size: 15, weight: .semibold))
                            }
                            Text(n.time.isEmpty ? (i.more > 0 ? "\(i.more) more" : "") : n.time).font(.system(size: 12))
                        }.foregroundStyle(orange).fixedSize()
                    }
                }.lineLimit(1)
                Spacer()
                HStack {
                    ForEach([(i.applied, "Applied"), (i.tests, "Tests"), (i.interviews, "Interviews")], id: \.1) { n, name in
                        VStack(alignment: .leading, spacing: 0) {
                            Text("\(n)").font(figure(27)).monospacedDigit()
                            Text(name).font(.system(size: 12)).foregroundStyle(soft)
                        }.frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
            }
        } else { Empty(title: "No internships yet", line: "Open Internship Widget once to fetch them.") }
    }
}

/// The sharp mascots from Claude Touch Bar, one after the other. A widget can only turn things nonstop, so every
/// picture of an act lies on top of the others behind a slice of a turning wheel, and one slice is over him at a time.
struct Mascot: View {
    let turn: Int, on: Bool; var robot = false
    /// Each different picture once, with the beats (8 a second) at which it shows.
    struct Act { let pictures: [(image: NSImage, runs: [Range<Int>])], beats: Int }
    /// Read from the Touch Bar's own folder, so mascots added there turn up here too. The dancer in the app is the spare.
    private static let files: [(folder: URL, mood: String)] = {
        let fm = FileManager.default, root = home.appendingPathComponent(".claudetouchbar/mascot")
        func acts(_ f: URL) -> [(folder: URL, mood: String)] {
            ["idle", "thinking", "reading", "working", "done", "sleepy"].filter { m in
                // The small classic art gets blurry at this size.
                guard fm.fileExists(atPath: f.appendingPathComponent("\(m)-2.png").path), let first = NSImageRep(contentsOf: f.appendingPathComponent("\(m)-1.png")) else { return false }
                return first.pixelsWide >= 110
            }.map { (f, $0) }
        }
        let all = ((try? fm.contentsOfDirectory(at: root, includingPropertiesForKeys: nil)) ?? []).sorted { $0.path < $1.path }.flatMap(acts)
        return all.isEmpty ? acts((Bundle.main.resourceURL ?? root).appendingPathComponent("mascot")) : all
    }()
    static var count: Int { files.count }
    private static let most = 12
    private static var cache: (index: Int, act: Act)?       // only the last one: widgets have little memory
    /// The panel smooths a picture that it has to enlarge, so each art pixel is made two screen pixels here.
    private static func sharp(_ png: Data) -> NSImage? {
        guard let art = NSBitmapImageRep(data: png)?.cgImage,
              let c = CGContext(data: nil, width: 220, height: 120, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        c.interpolationQuality = .none
        c.draw(art, in: CGRect(x: 0, y: 0, width: 220, height: 120))
        return c.makeImage().map { NSImage(cgImage: $0, size: NSSize(width: 110, height: 60)) }
    }
    /// The robot of Codex Today has the number -1.
    static func act(_ i: Int) -> Act {
        let file = i < 0 ? ((Bundle.main.resourceURL ?? home).appendingPathComponent("robot"), "idle") : files[i]
        if let hit = cache, hit.index == i { return hit.act }
        var all: [Data] = []
        while let d = try? Data(contentsOf: file.0.appendingPathComponent("\(file.1)-\(all.count + 1).png")) { all.append(d) }
        // Notification Center goes through every picture each time it opens: 42 of them took it two seconds. So an act with
        // more than `most` holds each pose a little longer.
        let hold = (1...max(all.count, 1)).first { h in Set(stride(from: 0, to: all.count, by: h).map { all[$0] }).count <= most } ?? 1
        var order: [Data] = [], runs: [Data: [Range<Int>]] = [:], beat = 0
        for i in all.indices {
            let d = all[i / hold * hold]
            if runs[d] == nil { order.append(d) }
            if let last = runs[d]?.last, last.upperBound == beat { runs[d]![runs[d]!.count - 1] = last.lowerBound..<beat + 1 } else { runs[d, default: []].append(beat..<beat + 1) }
            beat += 1
        }
        let act = Act(pictures: order.compactMap { d in autoreleasepool { sharp(d) }.map { ($0, runs[d]!) } }, beats: beat)
        cache = (i, act)
        return act
    }
    /// Pieces of the wheel's rim, just wide enough to cover him.
    struct Rim: Shape {
        let runs: [Range<Int>], beats: Int, seconds: Double
        func path(in r: CGRect) -> Path {
            var p = Path()
            let c = CGPoint(x: r.midX, y: r.midY), radius = r.width / 2, slice = 360 / Double(beats), over = 2 / seconds
            for run in runs {
                let from = Angle.degrees(-slice * Double(run.upperBound - 1)), to = Angle.degrees(slice - slice * Double(run.lowerBound) + over)
                var one = Path()
                one.addArc(center: c, radius: radius, startAngle: from, endAngle: to, clockwise: false)
                one.addArc(center: c, radius: radius - 170, startAngle: to, endAngle: from, clockwise: true)
                one.closeSubpath(); p.addPath(one)
            }
            return p
        }
    }
    var body: some View {
        // Steps of seven mix the acts, so two alike don't follow each other.
        let act = robot ? Mascot.act(-1) : Mascot.count == 0 ? nil : Mascot.act(turn * (Mascot.count % 7 == 0 ? 5 : 7) % Mascot.count)
        ZStack {
            if let act, on, act.beats > 1 {
                // The wheel is so big that its rim passes him in a hundredth of a second: no half-changed poses.
                let seconds = Double(act.beats) / 8, radius = 1000 * seconds
                ForEach(0..<act.pictures.count, id: \.self) { i in
                    picture(act.pictures[i].image).mask {
                        Rim(runs: act.pictures[i].runs, beats: act.beats, seconds: seconds).frame(width: radius * 2, height: radius * 2).spin(seconds, true).position(x: 140 - radius, y: 30)
                    }
                }
            } else if let first = act?.pictures.first { picture(first.image) }
        }.frame(width: 110, height: 60).accessibilityLabel(robot ? "Robot" : "Claude mascot")
    }
    private func picture(_ i: NSImage) -> some View { Image(nsImage: i).resizable().interpolation(.none).frame(width: 110, height: 60) }
}

struct ClaudeView: View {
    let c: Claude, now: Date, on: Bool; var title = "Claude today", robot = false
    /// Seconds each mascot stays.
    static let turn = 30.0
    var body: some View {
        let top = Double(max(c.projects.first?.minutes ?? 1, 1))
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top, spacing: 0) {
                VStack(alignment: .leading, spacing: 0) {
                    Text(title).font(.system(size: 13, weight: .semibold))
                    Text(length(c.total)).font(figure(27)).monospacedDigit().foregroundStyle(level(c.total, good: ..<240, fair: ..<480))
                    if let l = c.limit {
                        HStack(spacing: 0) {
                            Text("\(l.left(now))% left").fontWeight(.semibold).foregroundStyle(level(100 - l.left(now), good: ...50, fair: ..<80))
                            Text(l.resets > now ? ", resets in \(far(max(1, Int(l.resets.timeIntervalSince(now) / 60))))" : " of your limit").foregroundStyle(soft)
                        }.font(.system(size: 11))
                    }
                }.lineLimit(1).fixedSize()
                Spacer()
                Mascot(turn: Int(now.timeIntervalSinceReferenceDate / ClaudeView.turn), on: on, robot: robot)
            }.frame(height: 60, alignment: .top)
            Spacer(minLength: 6)
            if c.projects.isEmpty { Text("No sessions yet today").font(.system(size: 13)).foregroundStyle(soft); Spacer() }
            VStack(spacing: 7) {
                ForEach(c.projects, id: \.name) { p in
                    HStack(spacing: 10) {
                        Text(p.name).lineLimit(1).frame(width: 104, alignment: .leading)
                        GeometryReader { g in
                            Capsule().fill(.white.opacity(0.15))
                            Capsule().fill(LinearGradient(colors: [(robot ? violet : mint).opacity(0.6), robot ? violet : mint], startPoint: .leading, endPoint: .trailing)).overlay(Sheen(seconds: 5, on: on)).clipShape(Capsule()).frame(width: max(g.size.width * Double(p.minutes) / top, 6)).widgetAccentable()
                        }.frame(height: 6)
                        Text(length(p.minutes)).font(figure(13)).monospacedDigit().frame(width: 54, alignment: .trailing)
                    }.font(.system(size: 13))
                }
            }
        }
    }
}

struct Skyline: Shape {
    let hours: [Double]; var only: Int?
    func path(in r: CGRect) -> Path {
        var p = Path()
        let wide = (r.width + 2.5) / 24, tall = (r.height - 3) / 6
        for (h, minutes) in hours.enumerated() where only == nil || only == h {
            for floor in 0..<min(Int((minutes / 10).rounded(.up)), 6) where minutes >= 1 {
                p.addRoundedRect(in: CGRect(x: Double(h) * wide, y: r.maxY - 3 - Double(floor + 1) * tall, width: wide - 2.5, height: tall - 2), cornerSize: CGSize(width: 1.5, height: 1.5))
            }
        }
        return p
    }
}
struct ScreenTimeView: View {
    let t: ScreenTime?, now: Date, on: Bool
    var body: some View {
        if let t {
            HStack(alignment: .top, spacing: 18) {
                VStack(alignment: .leading, spacing: 0) {
                    HStack(alignment: .firstTextBaseline, spacing: 7) {
                        Text(length(t.minutes)).font(figure(30)).monospacedDigit()
                        Text("on screen").font(.system(size: 12)).foregroundStyle(soft)
                    }
                    Spacer(minLength: 8)
                    GeometryReader { g in
                        // A skyline at night: a tower for each hour, a lit window for every ten minutes.
                        let hour = Calendar.current.component(.hour, from: now)
                        Skyline(hours: t.hours).fill(LinearGradient(colors: [mint, mint.opacity(0.5)], startPoint: .top, endPoint: .bottom)).widgetAccentable()
                        Skyline(hours: t.hours, only: hour).fill(orange)
                        Sheen(seconds: 8, on: on).mask { Skyline(hours: t.hours) }
                        Capsule().fill(.white.opacity(0.3)).frame(height: 1.5).position(x: g.size.width / 2, y: g.size.height - 0.75)
                    }.frame(height: 58)
                    HStack { Text("12 AM"); Spacer(); Text("12 PM"); Spacer(); Text("12 AM") }.font(.system(size: 10)).foregroundStyle(soft).padding(.top, 5)
                }
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(Array(t.apps.enumerated()), id: \.offset) { i, a in
                        if i > 0 { Spacer(minLength: 0) }
                        HStack(spacing: 8) {
                            if let icon = a.icon { Image(nsImage: icon).resizable().frame(width: 23, height: 23) } else { Image(systemName: "app.fill").frame(width: 20, height: 20) }
                            Text(length(a.minutes)).font(figure(13)).monospacedDigit()
                        }.accessibilityElement().accessibilityLabel("\(a.name), \(length(a.minutes))")
                    }
                }.frame(width: 84, alignment: .leading)
            }
        } else { Empty(title: "Screen Time needs access", line: "Open My Widgets and turn on Full Disk Access.") }
    }
}

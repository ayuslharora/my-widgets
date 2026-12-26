import SwiftUI
import WidgetKit

// Pomodoro, Timer and Stopwatch. Apple's widget buttons need a tool that only comes with Xcode, so these are links:
// the app opens without a window, changes timers.json and leaves.

struct Run: Codable, Equatable {
    var start: Date?, kept = 0.0, length = 0.0
    func elapsed(_ now: Date) -> Double { kept + (start.map { max(0, now.timeIntervalSince($0)) } ?? 0) }
    var going: Bool { start != nil }
    var begun: Bool { start != nil || kept > 0 }
    mutating func go(_ now: Date) { if start == nil { start = now } }
    mutating func pause(_ now: Date) { kept = elapsed(now); start = nil }
    /// The moment it would have started without any pause.
    func origin(_ now: Date) -> Date { now.addingTimeInterval(-elapsed(now)) }
}
struct Timers: Codable, Equatable {
    var pomodoro = Run(), timer = Run(), stopwatch = Run(), focus = 25, rest = 5
    static let file = settings.appendingPathComponent("timers.json")
    static func load() -> Timers { (try? JSONDecoder().decode(Timers.self, from: Data(contentsOf: file))) ?? Timers() }
    func save() throws {
        try FileManager.default.createDirectory(at: settings, withIntermediateDirectories: true)
        try JSONEncoder().encode(self).write(to: Timers.file, options: .atomic)
    }

    struct Phase: Equatable { let round: Int, rest: Bool, from: Double, to: Double }
    /// Four rounds of focus with a break after each. The last break is three times as long.
    var phases: [Phase] {
        var at = 0.0, out: [Phase] = []
        for round in 1...4 { for resting in [false, true] {
            let long = Double(resting ? (round == 4 ? rest * 3 : rest) : focus) * 60
            out.append(Phase(round: round, rest: resting, from: at, to: at + long)); at += long
        } }
        return out
    }
    func phase(_ now: Date) -> Phase? { let e = pomodoro.elapsed(now); return phases.first { e < $0.to } }

    /// "mywidgets://pomodoro/pause", or "mywidgets://timer/600" for ten minutes.
    mutating func apply(_ url: URL, _ now: Date) {
        let word = url.lastPathComponent
        func change(_ r: inout Run) { switch word { case "start": r.go(now); case "pause": r.pause(now); case "reset": r = Run(); default: break } }
        switch url.host() {
        case "pomodoro":
            if word == "start", phase(now) == nil { pomodoro = Run() }
            if word == "skip", let p = phase(now) { let was = pomodoro.going; pomodoro = Run(start: was ? now : nil, kept: p.to) } else { change(&pomodoro) }
        case "timer": if let s = Double(word), (1...86400).contains(s) { timer = Run(start: now, length: s) } else { change(&timer) }
        case "stopwatch": change(&stopwatch)
        default: break
        }
    }
}

// MARK: The scenes

struct Chip: View {
    let text: String, to: String; var strong = false
    var body: some View {
        Link(destination: URL(string: "mywidgets://\(to)")!) {
            Text(text).font(.system(size: 12, weight: .semibold)).lineLimit(1).fixedSize().foregroundStyle(strong ? .black : .white)
                .padding(.horizontal, 11).frame(height: 25).background(Capsule().fill(strong ? orange : .white.opacity(0.16)))
        }.buttonStyle(.plain)
    }
}
struct Flame: Shape {
    func path(in r: CGRect) -> Path {
        Path { p in
            p.move(to: CGPoint(x: r.midX, y: r.minY))
            p.addCurve(to: CGPoint(x: r.midX, y: r.maxY), control1: CGPoint(x: r.maxX * 1.05, y: r.height * 0.45), control2: CGPoint(x: r.maxX, y: r.maxY))
            p.addCurve(to: CGPoint(x: r.midX, y: r.minY), control1: CGPoint(x: 0, y: r.maxY), control2: CGPoint(x: -r.maxX * 0.05, y: r.height * 0.45))
        }
    }
}
/// Burns down while you focus.
struct Candle: View {
    let left: Double, burning: Bool, on: Bool
    var body: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 0)
            ZStack(alignment: .bottom) {
                if burning {
                    ZStack {
                        Flame().fill(LinearGradient(colors: [alarm, orange, yellow], startPoint: .top, endPoint: .bottom)).frame(width: 15, height: 27)
                        Flame().fill(.white.opacity(0.85)).frame(width: 6, height: 11).offset(y: 6)
                    }.drift(1.3, 1.1, on).frame(height: 27)
                }
                Capsule().fill(Color(white: 0.25)).frame(width: 2, height: 7).offset(y: 3)
            }.frame(height: 32, alignment: .bottom)
            .background { if burning { Circle().fill(RadialGradient(colors: [orange.opacity(0.5), .clear], center: .center, startRadius: 2, endRadius: 42)).frame(width: 84, height: 84) } }
            UnevenRoundedRectangle(topLeadingRadius: 6, bottomLeadingRadius: 2, bottomTrailingRadius: 2, topTrailingRadius: 6)
                .fill(LinearGradient(colors: [Color(red: 1, green: 0.95, blue: 0.84), Color(red: 0.86, green: 0.66, blue: 0.48)], startPoint: .top, endPoint: .bottom)).frame(width: 34, height: 10 + 66 * left)
            Capsule().fill(.white.opacity(0.35)).frame(width: 72, height: 5)
        }.frame(width: 84, height: 132)
    }
}
/// Empties while you rest.
struct Cup: View {
    let left: Double, on: Bool
    var body: some View {
        let shape = UnevenRoundedRectangle(topLeadingRadius: 4, bottomLeadingRadius: 20, bottomTrailingRadius: 20, topTrailingRadius: 4), top = 52 * (1 - left) + 4, wheel: CGFloat = 400
        VStack(spacing: 0) {
            Spacer(minLength: 0)
            HStack(spacing: 9) { ForEach(0..<3) { i in Capsule().fill(.white.opacity(0.3)).frame(width: 4, height: [20.0, 28, 18][i]).blur(radius: 1.5).drift(3, [4.0, 5, 3.4][i], on).frame(width: 6, height: 32) } }.padding(.bottom, 5)
            ZStack {
                Circle().stroke(.white.opacity(0.85), lineWidth: 3.5).frame(width: 24, height: 24).offset(x: 31, y: -6)
                ZStack { Color(white: 0.22); WaterWheel(waves: 26, height: 2).fill(lit(orange, 0.7)).frame(width: wheel, height: wheel).spin(60, on).position(x: 29, y: top + wheel / 2) }
                    .frame(width: 58, height: 52).clipShape(shape).overlay(shape.stroke(.white.opacity(0.85), lineWidth: 2.5))
            }
            Capsule().fill(.white.opacity(0.35)).frame(width: 78, height: 5).padding(.top, 4)
        }.frame(width: 84, height: 132)
    }
}
struct Glasshouse: Shape {
    func path(in r: CGRect) -> Path {
        let m = r.midX, n = 2.5
        return Path { p in
            p.move(to: CGPoint(x: 0, y: 0)); p.addLine(to: CGPoint(x: r.maxX, y: 0))
            p.addCurve(to: CGPoint(x: m + n, y: r.midY), control1: CGPoint(x: r.maxX, y: r.height * 0.3), control2: CGPoint(x: m + n, y: r.height * 0.36))
            p.addCurve(to: CGPoint(x: r.maxX, y: r.maxY), control1: CGPoint(x: m + n, y: r.height * 0.64), control2: CGPoint(x: r.maxX, y: r.height * 0.7))
            p.addLine(to: CGPoint(x: 0, y: r.maxY))
            p.addCurve(to: CGPoint(x: m - n, y: r.midY), control1: CGPoint(x: 0, y: r.height * 0.7), control2: CGPoint(x: m - n, y: r.height * 0.64))
            p.addCurve(to: CGPoint(x: 0, y: 0), control1: CGPoint(x: m - n, y: r.height * 0.36), control2: CGPoint(x: 0, y: r.height * 0.3)); p.closeSubpath()
        }
    }
}
struct Hourglass: View {
    let left: Double, going: Bool, on: Bool
    var body: some View {
        let sand = LinearGradient(colors: [yellow, orange], startPoint: .top, endPoint: .bottom), upper = 44 * left.squareRoot(), lower = 46 * (1 - left).squareRoot()
        VStack(spacing: 0) {
            Capsule().fill(.white.opacity(0.7)).frame(width: 76, height: 5)
            ZStack(alignment: .bottom) {
                Color.white.opacity(0.08)
                Rectangle().fill(sand).frame(height: upper).frame(height: 106, alignment: .bottom).offset(y: -53)
                Ellipse().fill(sand).frame(width: 96, height: lower * 2).offset(y: lower)
                if going {
                    // Falling grains: the right edge of a big wheel, where everything moves down.
                    Specks(count: 420, inner: 299, outer: 301, seed: 4, tall: 5, wide: 1.8).fill(yellow).frame(width: 610, height: 610).spin(16, on).position(x: 34 - 300, y: 53)
                        .mask { Rectangle().frame(width: 5, height: 53).position(x: 34, y: 79) }
                }
            }.frame(width: 68, height: 106).clipShape(Glasshouse()).overlay(Glasshouse().stroke(.white.opacity(0.75), lineWidth: 2))
            Capsule().fill(.white.opacity(0.7)).frame(width: 76, height: 5)
        }.frame(width: 84, height: 132)
    }
}
/// A tree seen from above: one more ring for each minute.
struct Rings: View {
    let minutes: Int, going: Bool, on: Bool
    var body: some View {
        let shown = min(minutes, 45), gap = min(5.0, 47 / Double(shown + 1)), size = 2 * (7 + gap * Double(shown)), bark = Color(red: 0.62, green: 0.40, blue: 0.26)
        ZStack {
            Circle().fill(Color(red: 0.86, green: 0.65, blue: 0.43)).frame(width: size + 6, height: size + 6)
            ForEach(0..<shown, id: \.self) { i in
                Circle().stroke(bark.opacity(i % 5 == 4 ? 0.95 : 0.5), lineWidth: min(gap * 0.3, 1.5)).frame(width: 2 * (7 + gap * Double(i)), height: 2 * (7 + gap * Double(i))).offset(x: sin(Double(i) * 1.7) * 0.7, y: cos(Double(i) * 2.3) * 0.7)
            }
            Circle().fill(bark).frame(width: 5, height: 5)
            Circle().stroke(bark, lineWidth: 5).frame(width: size + 8, height: size + 8)
            if going { Circle().stroke(AngularGradient(colors: [mint.opacity(0), mint], center: .center), lineWidth: 2.5).frame(width: size + 18, height: size + 18).spin(4, on) }
        }.frame(width: 84, height: 132).scaleEffect(min(1, 84 / (size + 21)))
    }
}

// MARK: The widgets

private func clock(_ seconds: Double) -> String {
    let s = Int(seconds.rounded(.up)); return s >= 3600 ? String(format: "%d:%02d:%02d", s / 3600, s / 60 % 60, s % 60) : String(format: "%d:%02d", s / 60, s % 60)
}
private struct Panel<Scene: View, Time: View, Chips: View>: View {
    let title: String, note: String
    @ViewBuilder let scene: Scene
    @ViewBuilder let time: Time
    @ViewBuilder let chips: Chips
    var body: some View {
        HStack(spacing: 20) {
            scene
            VStack(alignment: .leading, spacing: 0) {
                HStack { Text(title).font(.system(size: 13, weight: .semibold)); Spacer(); Text(note).font(.system(size: 12)).foregroundStyle(soft) }.lineLimit(1)
                Spacer(minLength: 0)
                time.font(figure(44, .semibold)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.5).multilineTextAlignment(.leading).frame(maxWidth: .infinity, alignment: .leading)
                Spacer(minLength: 0)
                HStack(spacing: 7) { chips }
            }
        }
    }
}
struct PomodoroView: View {
    let t: Timers, now: Date, on: Bool
    var body: some View {
        let p = t.phase(now), run = t.pomodoro, e = run.elapsed(now)
        Panel(title: p == nil ? "Well done" : !run.begun ? "Pomodoro" : p!.rest ? "Break" : "Focus", note: p.map { "\($0.round) of 4" } ?? "All 4 rounds") {
            if let p, p.rest { Cup(left: (p.to - e) / (p.to - p.from), on: on) } else { Candle(left: p.map { ($0.to - e) / ($0.to - $0.from) } ?? 0, burning: run.going && p != nil, on: on) }
        } time: {
            if let p, run.going { let zero = run.origin(now); Text(timerInterval: zero.addingTimeInterval(p.from)...zero.addingTimeInterval(p.to), countsDown: true) } else { Text(clock(p.map { $0.to - e } ?? 0)) }
        } chips: {
            if p == nil { Chip(text: "Start again", to: "pomodoro/start", strong: true) }
            else {
                Chip(text: run.going ? "Pause" : run.begun ? "Continue" : "Start", to: run.going ? "pomodoro/pause" : "pomodoro/start", strong: true)
                if run.begun { Chip(text: "Skip", to: "pomodoro/skip"); Chip(text: "Reset", to: "pomodoro/reset") }
            }
        }
    }
}
struct TimerView: View {
    let t: Timers, now: Date, on: Bool
    var body: some View {
        let run = t.timer, rest = max(run.length - run.elapsed(now), 0), done = run.length > 0 && rest == 0
        Panel(title: done ? "Time's up" : "Timer", note: run.length > 0 ? length(max(1, Int(run.length / 60))) : "") {
            Hourglass(left: run.length > 0 ? rest / run.length : 1, going: run.going && rest > 0, on: on)
        } time: {
            if run.going, rest > 0 { let zero = run.origin(now); Text(timerInterval: zero...zero.addingTimeInterval(run.length), countsDown: true) } else { Text(clock(rest)) }
        } chips: {
            if run.length > 0, !done { Chip(text: run.going ? "Pause" : "Continue", to: run.going ? "timer/pause" : "timer/start", strong: true); Chip(text: "Cancel", to: "timer/reset") }
            else { ForEach([5, 10, 15, 30], id: \.self) { m in Chip(text: "\(m)m", to: "timer/\(m * 60)") } }
        }
    }
}
struct StopwatchView: View {
    let t: Timers, now: Date, on: Bool
    var body: some View {
        let run = t.stopwatch, minutes = Int(run.elapsed(now) / 60)
        Panel(title: "Stopwatch", note: minutes == 0 ? "" : minutes == 1 ? "1 ring" : "\(minutes) rings") { Rings(minutes: minutes, going: run.going, on: on) } time: {
            if run.going { Text(run.origin(now), style: .timer) } else { Text(clock(run.elapsed(now).rounded(.down))) }
        } chips: {
            Chip(text: run.going ? "Pause" : run.begun ? "Continue" : "Start", to: run.going ? "stopwatch/pause" : "stopwatch/start", strong: true)
            if run.begun { Chip(text: "Reset", to: "stopwatch/reset") }
        }
    }
}

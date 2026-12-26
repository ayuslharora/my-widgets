// Draws the README's moving pictures from the widgets' own code, with sample data. Run by scripts/readme.sh.
import SwiftUI

let seconds = 6.0, rate = 12.0, blend = 8
/// The picture's place in the loop. scripts/readme.sh makes `spin` follow it.
nonisolated(unsafe) var moment = 0.0
func turned(_ period: Double) -> Angle {
    // Quick turns end where they began. Slow ones keep their speed, and the end fades into the start.
    period <= seconds * 1.5 ? .degrees(moment / seconds * 360 * max((seconds / period).rounded(), 1)) : .degrees(moment / period * 360)
}

@MainActor func every() -> [(String, CGFloat, (Date) -> AnyView)] {
    func day(_ h: Double) -> Date { Calendar.current.startOfDay(for: .now).addingTimeInterval(h * 3600) }
    func icon(_ p: String) -> NSImage { NSWorkspace.shared.icon(forFile: p) }
    func glass<V: View>(_ v: V, pad: CGFloat = 16) -> AnyView { AnyView(v.padding(pad).frame(maxWidth: .infinity, maxHeight: .infinity).background(Color(white: 0.13))) }
    func timers(_ change: (inout Timers) -> Void) -> Timers { var t = Timers(); change(&t); return t }
    func count(_ look: String, _ tint: String?, _ name: String, _ days: Double, _ total: Double, _ icon: String, wide: Bool = false) -> AnyView {
        var s = Style(); s.countLook = look; s.countTint = tint; s.countName = name; s.countIcon = icon
        s.countDate = Date.now.addingTimeInterval(days * 86400 + 20000); s.countFrom = Date.now.addingTimeInterval((days - total) * 86400)
        return AnyView(CountdownView(style: s, now: .now, on: true, wide: wide).frame(maxWidth: .infinity, maxHeight: .infinity).background { if tint == nil { Color(white: 0.13) } else { CountdownBack(style: s) } })
    }
    let began = Date.now
    let apps = [("Safari", "/Applications/Safari.app"), ("Terminal", "/System/Applications/Utilities/Terminal.app"), ("Notes", "/System/Applications/Notes.app"), ("Finder", "/System/Library/CoreServices/Finder.app")]
    func top(_ part: Top.Part, _ amounts: [Double]) -> Top { Top(part: part, at: .now, apps: zip(apps, amounts).map { .init(name: $0.0, path: $0.1, amount: $1) }) }
    var screen = ScreenTime(); screen.apps = zip(apps, [126, 96, 11, 9]).map { .init(name: $0.0, minutes: $1, icon: icon($0.1)) }
    let song = Media(title: "Evening Drive", artist: "Your music", app: "com.apple.Music", rate: 1, duration: 214, elapsed: 80, stamp: Date.now.timeIntervalSince1970)
    let art = ImageRenderer(content: ZStack { LinearGradient(colors: [Color(red: 0.98, green: 0.68, blue: 0.36), Color(red: 0.72, green: 0.38, blue: 0.55)], startPoint: .top, endPoint: .bottom); Circle().fill(Color(red: 1, green: 0.94, blue: 0.78)).frame(width: 150); Rectangle().fill(Color(red: 0.23, green: 0.2, blue: 0.37)).frame(height: 100).offset(y: 110) }.frame(width: 320, height: 320)).nsImage
    var film = song; film.video = true; film.title = "A walk through the Alps at sunrise"; film.artist = "Your video"; film.duration = 1204
    func hill(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ c: Color) -> some View { Path { $0.move(to: CGPoint(x: x - w, y: 230)); $0.addLine(to: CGPoint(x: x, y: y)); $0.addLine(to: CGPoint(x: x + w, y: 230)) }.fill(c) }
    let view = ImageRenderer(content: ZStack { LinearGradient(colors: [Color(red: 1, green: 0.6, blue: 0.44), Color(red: 0.52, green: 0.5, blue: 0.84)], startPoint: .top, endPoint: .bottom); Circle().fill(Color(red: 1, green: 0.92, blue: 0.75)).frame(width: 60).offset(x: 90, y: -45); hill(130, 80, 125, Color(red: 0.27, green: 0.27, blue: 0.47)); hill(310, 110, 160, Color(red: 0.2, green: 0.22, blue: 0.4)); Rectangle().fill(Color(red: 0.12, green: 0.24, blue: 0.24)).frame(height: 55).offset(y: 108) }.frame(width: 480, height: 270)).nsImage
    return [
        ("playing", 344, { _ in glass(MediaView(m: song, now: .now, on: true, wide: true, sample: art), pad: 0) }),
        ("youtube", 344, { _ in glass(MediaView(m: film, now: .now, on: true, wide: true, sample: view), pad: 0) }),
        ("cookie", 164, { _ in glass(CookieView(f: Fortune(), now: .now, on: true, wide: false)) }),
        ("orbital", 164, { _ in glass(OrbitView(now: .now, on: true), pad: 0) }),
        ("system", 344, { _ in glass(SystemView(s: System(), on: true)) }),
        ("memory", 344, { _ in glass(SystemView(s: System(), on: true, top: top(.ram, [3.3, 1.2, 0.9, 0.4]))) }),
        ("today", 344, { _ in glass(TodayView(day: Day(plans: [Plan(title: "Design review", start: day(18), end: day(19))]), now: day(15.2), on: true)) }),
        ("next", 344, { _ in glass(AgendaView(a: Agenda(), now: .now, on: true)) }),
        ("battery", 164, { _ in glass(BatteryView(b: Battery(level: 62, minutes: 290), on: true)) }),
        ("weather", 164, { _ in let w = Weather(); return AnyView(WeatherView(w: w, now: day(15.2), on: true).padding(16).frame(maxWidth: .infinity, maxHeight: .infinity).background(Sky(w: w, now: day(15.2), on: true))) }),
        ("clock", 164, { _ in glass(ClockView(now: day(10.15), on: true)) }),
        ("month", 164, { _ in glass(MonthView(now: day(15), on: true)) }),
        ("storage", 164, { _ in glass(StorageView(s: Storage(), on: true)) }),
        ("pomodoro", 344, { t in glass(PomodoroView(t: timers { $0.pomodoro = Run(start: began, kept: 540) }, now: t, on: true)) }),
        ("timer", 344, { t in glass(TimerView(t: timers { $0.timer = Run(start: began, kept: 330, length: 900) }, now: t, on: true)) }),
        ("stopwatch", 344, { t in glass(StopwatchView(t: timers { $0.stopwatch = Run(start: began, kept: 754) }, now: t, on: true)) }),
        ("claude-today", 344, { _ in glass(ClaudeView(c: Claude(), now: day(15), on: true)) }),
        ("codex-today", 344, { _ in glass(ClaudeView(c: Claude(projects: [("Api server", 64), ("Portfolio", 25)], total: 89, limit: Claude.Limit(used: 24)), now: day(15), on: true, title: "Codex today", robot: true)) }),
        ("claude-code", 344, { _ in glass(CodexView(c: Codex(days: [60, 95, 20, 0, 140, 180, 75, 40, 0, 110, 210, 160, 90, 132], limit: Claude.Limit()), now: day(15), on: true, title: "Claude Code", tint: clay)) }),
        ("screen-time", 344, { _ in glass(ScreenTimeView(t: screen, now: day(15), on: true)) }),
        ("count-flip", 344, { _ in count("flip", nil, "New Year", 5, 40, "sparkles", wide: true) }),
        ("count-flower", 164, { _ in count("flower", nil, "Trip to the hills", 12, 60, "") }),
        ("count-number", 164, { _ in count("number", "3E5F96", "Birthday", 118, 200, "gift.fill") }),
        ("count-tide", 164, { _ in count("tide", "2F7F7A", "Island trip", 9, 24, "airplane") }),
        ("count-beads", 164, { _ in count("beads", "E8BC4E", "Launch day", 22, 39, "flag.checkered") }),
        ("count-moon", 164, { _ in count("moon", "6E4668", "Eid", 8, 29, "sparkles") }),
    ]
}

@MainActor func draw() {
    let a = CommandLine.arguments, all = every()
    guard a.count > 2, let (name, width, view) = all.first(where: { $0.0 == a[1] }) else { print((all.map(\.0) + ["fortune"]).joined(separator: "\n")); return }
    let start = Date.now
    for i in 0..<Int(seconds * rate) + blend {
        autoreleasepool {
            moment = Double(i) / rate
            let shape = RoundedRectangle(cornerRadius: 24, style: .continuous)
            let r = ImageRenderer(content: view(start.addingTimeInterval(moment)).frame(width: width, height: 164).foregroundStyle(.white).clipShape(shape).overlay(shape.strokeBorder(.white.opacity(0.14))).environment(\.colorScheme, .dark))
            r.scale = 1.5
            guard let c = r.cgImage else { print(name, "drew nothing"); exit(1) }
            try! NSBitmapImageRep(cgImage: c).representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: "\(a[2])/\(String(format: "%03d", i)).png"))
        }
    }
}
await draw()

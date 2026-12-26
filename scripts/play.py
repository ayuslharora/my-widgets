"""Draws the strips behind the website's playable collection: each widget's own code, 48 steps of what you can drag. Needs Pillow. Give names to draw only those."""
import os, subprocess, sys, glob
from concurrent.futures import ThreadPoolExecutor
from PIL import Image
os.chdir(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
W = 'build/play'; out = 'site/public/play'; os.makedirs(W + '/cookie', exist_ok=True); os.makedirs(out, exist_ok=True)
subprocess.run(['cp', '-R', 'Resources/mascot', 'Resources/robot', 'Resources/planets', 'Resources/cookie', W], check=True); subprocess.run(['cp', '-R', 'Resources/cookie', W + '/cookie'], check=True)
views = open('Sources/Views.swift').read(); turn = '_clockHandRotationEffect(.custom(seconds), in: .current, anchor: .center)'; assert turn in views; open(W + '/Views.swift', 'w').write(views.replace(turn, 'rotationEffect(turned(seconds))'))
s = open('scripts/readme.swift').read(); a, b = s.index('    return ['), s.index('@MainActor func draw()')
s = s[:a].replace('(Date) -> AnyView', '(Double) -> AnyView') + '''    func hours(_ k: Double, _ from: Double, _ to: Double) -> Date { day(from + (to - from) * k) }
    let art2 = ImageRenderer(content: ZStack { LinearGradient(colors: [Color(red: 0.07, green: 0.13, blue: 0.33), Color(red: 0.13, green: 0.45, blue: 0.55)], startPoint: .top, endPoint: .bottom); Circle().fill(Color(red: 0.88, green: 0.95, blue: 1)).frame(width: 84).offset(x: 60, y: -70); ForEach(0..<5) { i in Capsule().fill(.white.opacity(0.5 - Double(i) * 0.08)).frame(width: 190 - CGFloat(i) * 26, height: 7).offset(x: 60 - CGFloat(i % 2) * 22, y: 50 + CGFloat(i) * 22) } }.frame(width: 320, height: 320)).nsImage
    func music(_ k: Double, _ going: Bool, _ second: Bool) -> AnyView { var m = song; m.rate = going ? 1 : 0; m.elapsed = k * 213; m.stamp = Date.now.timeIntervalSince1970; if second { m.title = "Night Ferry" }; return glass(MediaView(m: m, now: .now, on: true, wide: true, sample: second ? art2 : art), pad: 0) }
    func power(_ k: Double, _ on: Bool) -> AnyView { let l = 3 + Int(97 * k); return glass(BatteryView(b: Battery(level: l, minutes: on ? (100 - l) * 1 + 1 : Int(Double(l) * 4.7), plugged: on, charging: on && l < 100, full: on && l == 100), on: true)) }
    func sky(_ k: Double, _ code: Int, _ t: Double) -> AnyView { var w = Weather(); w.code = code; w.now = t + 6 * sin(max(k - 0.08, 0) * 4); let at = hours(k, 4, 28); return AnyView(WeatherView(w: w, now: at, on: true).padding(16).frame(maxWidth: .infinity, maxHeight: .infinity).background(Sky(w: w, now: at, on: true))) }
    func run(_ sec: Double, _ going: Bool, _ length: Double = 0) -> Run { Run(start: going ? .now : nil, kept: sec, length: length) }
    func pomo(_ k: Double, _ g: Bool) -> AnyView { glass(PomodoroView(t: timers { $0.pomodoro = run(k * 115 * 60, g) }, now: .now, on: true)) }
    func tick(_ k: Double, _ g: Bool) -> AnyView { glass(TimerView(t: timers { $0.timer = run(k >= 1 ? 900 : k * 900, g && k < 1, 900) }, now: .now, on: true)) }
    func stop(_ k: Double, _ g: Bool) -> AnyView { glass(StopwatchView(t: timers { $0.stopwatch = run(k * 1800, g) }, now: .now, on: true)) }
    func ai(_ k: Double, _ robot: Bool) -> AnyView { let p = robot ? [("Api server", 210.0), ("Portfolio", 90.0)] : [("Portfolio", 240.0), ("House 3d", 140), ("Mac widgets", 95)], at = day(9 + k * 13); let r = p.enumerated().map { i, x in (name: x.0, minutes: Int(x.1 * pow(k, 0.7 + Double(i) * 0.35)) + 1) }
        return glass(ClaudeView(c: Claude(projects: r, total: r.reduce(0) { $0 + $1.minutes }, limit: Claude.Limit(used: Double(4 + Int(92 * k)))), now: Date(timeIntervalSinceReferenceDate: (at.timeIntervalSinceReferenceDate / 240).rounded(.down) * 240 + Double(Int(k * 7.99)) * 30), on: true, title: robot ? "Codex today" : "Claude today", robot: robot)) }
    let past = [20, 75, 40, 0, 95, 130, 60, 15, 0, 88, 170, 120, 45, 60, 60, 95, 20, 0, 140, 180, 75, 40, 0, 110, 210, 160, 90, 132]
    func left(_ look: String, _ tint: String?, _ name: String, _ icon: String, wide: Bool = false) -> (Double) -> AnyView { { k in count(look, tint, name, (1 - k) * 47 - (k >= 1 ? 0.25 : 0), 48, icon, wide: wide) } }
    return [
        ("playing", 344, { music($0, true, false) }), ("playing-off", 344, { music($0, false, false) }), ("playing-b", 344, { music($0, true, true) }), ("playing-b-off", 344, { music($0, false, true) }),
        ("orbital", 164, { k in glass(OrbitView(now: .now.addingTimeInterval(k * 365 * 86400), on: true), pad: 0) }),
        ("battery", 164, { power($0, false) }), ("battery-on", 164, { power($0, true) }),
        ("weather", 164, { sky($0, 2, 18) }), ("weather-rain", 164, { sky($0, 63, 16) }), ("weather-snow", 164, { sky($0, 73, -6) }),
        ("clock", 164, { k in glass(ClockView(now: day(k * 23.98), on: true)) }),
        ("month", 164, { k in glass(MonthView(now: Calendar.current.date(from: DateComponents(year: 2026, month: 12, day: 1 + Int(k * 30), hour: 12))!, on: true)) }),
        ("storage", 164, { k in glass(StorageView(s: Storage(free: Int64(480 - 474 * k) * 1_000_000_000), on: true)) }),
        ("system", 344, { k in glass(SystemView(s: System(cpu: 4 + Int(94 * k), gpu: 2 + Int(90 * k * k), heat: 36 + Int(60 * k), used: 5 + 10.7 * k, tight: k > 0.88, hot: k > 0.95), on: true)) }),
        ("system-top", 344, { k in glass(SystemView(s: System(), on: true, top: k < 0.3 ? top(.cpu, [22, 7, 3, 1]) : k < 0.7 ? top(.gpu, [11, 4, 2, 1]) : top(.ram, [3.3, 1.2, 0.9, 0.4]))) }),
        ("pomodoro", 344, { pomo($0, true) }), ("pomodoro-off", 344, { pomo($0, false) }), ("timer", 344, { tick($0, true) }), ("timer-off", 344, { tick($0, false) }), ("stopwatch", 344, { stop($0, true) }), ("stopwatch-off", 344, { stop($0, false) }),
        ("next", 344, { k in let base = day(18); return glass(AgendaView(a: Agenda(items: [.init(title: "Design review", start: base, end: base.addingTimeInterval(3600), allDay: false, color: orange), .init(title: "Dinner with family", start: base.addingTimeInterval(10800), end: base.addingTimeInterval(14400), allDay: false, color: mint), .init(title: "Send the report", start: base.addingTimeInterval(57600), end: base.addingTimeInterval(61200), allDay: false, color: violet)]), now: hours(k, 3, 18.01), on: true)) }),
        ("today", 344, { k in glass(TodayView(day: Day(plans: [Plan(title: "Stand-up", start: day(10), end: day(10.5)), Plan(title: "Lunch with Sam", start: day(13), end: day(14)), Plan(title: "Design review", start: day(18), end: day(19))]), now: hours(k, 6, 23.9), on: true)) }),
        ("claude-today", 344, { ai($0, false) }), ("codex-today", 344, { ai($0, true) }),
        ("claude-code", 344, { k in let i = Int(k * 14), l = Int(80 * k) + 5; return glass(CodexView(c: Codex(days: Array(past[i..<i + 14]), limit: Claude.Limit(used: Double(l))), now: day(15), on: true, title: "Claude Code", tint: clay)) }),
        ("screen-time", 344, { k in let h = 7 + k * 16.9, all = [0, 0, 0, 0, 0, 0, 0, 6, 22, 41, 55, 38, 58, 60, 52, 9, 22, 34, 18, 47, 56, 31, 12, 4].map { $0 * 1.0 }; var t = screen; t.hours = all.enumerated().map { Double($0) < h.rounded(.down) ? $1 : Double($0) < h ? $1 * (h - h.rounded(.down)) : 0 }; t.minutes = Int(t.hours.reduce(0, +)); let m = Double(t.minutes); t.apps = zip(apps, [0.45, 0.3, 0.12, 0.05]).map { .init(name: $0.0, minutes: Int(m * $1) + 1, icon: icon($0.1)) }; return glass(ScreenTimeView(t: t, now: day(h), on: true)) }),
        ("count-flip", 344, left("flip", nil, "New Year", "sparkles", wide: true)), ("count-flower", 164, left("flower", nil, "Trip to the hills", "")), ("count-number", 164, left("number", "3E5F96", "Birthday", "gift.fill")), ("count-tide", 164, left("tide", "2F7F7A", "Island trip", "airplane")), ("count-beads", 164, left("beads", "E8BC4E", "Launch day", "flag.checkered")), ("count-moon", 164, left("moon", "6E4668", "Eid", "sparkles")),
    ]
}

''' + s[b:]
for x, y in [('0..<Int(seconds * rate) + blend', '0..<(a[1] == "system-top" ? 3 : 48)'), ('moment = Double(i) / rate', 'moment = Double(i) / 8'), ('view(start.addingTimeInterval(moment))', 'view(Double(i) / (a[1] == "system-top" ? 2 : 47))'), ('r.scale = 1.5', 'r.scale = 2'), ('    let start = Date.now\n', ''), ('+ ["fortune"]', '')]:
    assert x in s, x; s = s.replace(x, y)
open(W + '/main.swift', 'w').write(s)
src = [f for f in glob.glob('Sources/*.swift') if os.path.basename(f) not in ('App.swift', 'Bundle.swift', 'PhotoEditor.swift', 'Player.swift', 'Views.swift')]
def swift(*a): subprocess.run(['swiftc', '-target', 'arm64-apple-macos14.0', '-F', 'build/private', *a], check=True)
c = open('scripts/break.swift').read()
for x, y in [('number: 11', 'number: Int(CommandLine.arguments[2])!'), ('wide = true', 'wide = false'), ('i == 12', 'i == 8'), ('i == 80', 'i == 56')]: assert x in c, x; c = c.replace(x, y)
open(W + '/cookie/main.swift', 'w').write(c)
with ThreadPoolExecutor(2) as p: list(p.map(lambda x: swift(*x), [('-O', W + '/main.swift', W + '/Views.swift', *src, '-o', W + '/draw'), (W + '/cookie/main.swift', 'Sources/Views.swift', *src, '-o', W + '/cookie/film')]))
def sheet(d, name, skip=0):
    f = [Image.open(x).convert('RGBA') for x in sorted(glob.glob(d + '/*.png'))[skip:skip + 48]]; w, h = f[0].size
    if name.startswith('cookie'):
        from PIL import ImageDraw
        m = Image.new('L', (w * 4, h * 4)); ImageDraw.Draw(m).rounded_rectangle((0, 0, w * 4 - 1, h * 4 - 1), h * 4 * 24 // 164, fill=255); m = m.resize((w, h), Image.LANCZOS)
        for x in f: x.putalpha(m)
    o = Image.new('RGBA', (w * min(6, len(f)), h * -(-len(f) // 6)))
    for i, x in enumerate(f): o.paste(x, (i % 6 * w, i // 6 * h))
    o.save(f'{out}/{name}.webp', quality=74, method=4)
def one(n):
    d = f'{W}/f/{n}'; os.makedirs(d, exist_ok=True)
    if n.startswith('cookie'): subprocess.run([W + '/cookie/film', d, {'cookie': '11', 'cookie-b': '3', 'cookie-c': '24'}[n]], check=True); sheet(d, n, 6)
    else: subprocess.run([W + '/draw', n, d], check=True); sheet(d, n)
names = sys.argv[1:] or subprocess.run([W + '/draw'], capture_output=True, text=True).stdout.split() + ['cookie', 'cookie-b', 'cookie-c']
with ThreadPoolExecutor(6) as p: list(p.map(one, names))
print(len(names), 'strips', sum(os.path.getsize(f) for f in glob.glob(out + '/*')) // 1000, 'KB')

import SwiftUI
import WidgetKit

struct Tick<T>: TimelineEntry { let date: Date, value: T, style: Style }

/// Loads the data, then keeps an entry a minute (or every `step` seconds) so times stay right until the next load.
struct Feed<T>: TimelineProvider {
    let sample: T, minutes: Int
    var step = 60.0
    let load: () async -> T
    func placeholder(in c: Context) -> Tick<T> { Tick(date: .now, value: sample, style: .load()) }
    func getSnapshot(in c: Context, completion: @escaping (Tick<T>) -> Void) {
        if c.isPreview { return completion(placeholder(in: c)) }
        Task { completion(Tick(date: .now, value: await load(), style: .load())) }
    }
    func getTimeline(in c: Context, completion: @escaping (Timeline<Tick<T>>) -> Void) {
        Task {
            let value = await load(), style = Style.load(), start = Date.now
            completion(Timeline(entries: (0..<Int(Double(minutes) * 60 / step)).map { Tick(date: start.addingTimeInterval(Double($0) * step), value: value, style: style) }, policy: .after(start.addingTimeInterval(Double(minutes) * 60))))
        }
    }
}
extension View {
    func card(_ s: Style) -> some View {
        foregroundStyle(.white).shadow(color: .black.opacity(0.35), radius: 2, y: 1).containerBackground(for: .widget) { Glass(style: s) }
    }
}
extension WidgetConfiguration {
    /// Lets the desktop show through. Blur and tint are drawn on top by Glass.
    func glass() -> some WidgetConfiguration { backgroundStyle(.transparent) }
}
struct BatteryWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "battery", provider: Feed(sample: Battery(), minutes: 10) { Battery.now() }) { BatteryView(b: $0.value, on: $0.style.motion).card($0.style) }
            .configurationDisplayName("Battery").description("Your Mac and headphones, with the time to full.").supportedFamilies([.systemSmall]).glass()
    }
}
struct WeatherWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "weather", provider: Feed(sample: Weather(), minutes: 20) { await Weather.fetch() }) { e in
            Group { if e.style.city == nil { Empty(title: "No city yet", line: "Open My Widgets and choose one.") } else { WeatherView(w: e.value, now: e.date, on: e.style.motion) } }.foregroundStyle(.white).shadow(color: .black.opacity(0.3), radius: 2, y: 1)
                .containerBackground(for: .widget) { if let w = e.value { Sky(w: w, now: e.date, on: e.style.motion) } else { Glass(style: e.style) } }
         }
            .configurationDisplayName("Weather").description("How the temperature changes over the next hours.").supportedFamilies([.systemSmall])
    }
}
struct TodayWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "today", provider: Feed(sample: Day(), minutes: 15) { Day.load() }) { TodayView(day: $0.value, now: $0.date, on: $0.style.motion).card($0.style) }
            .configurationDisplayName("Today").description("Your day as a line, and when you are free.").supportedFamilies([.systemMedium]).glass()
    }
}
struct InternshipsWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "internships", provider: Feed<Internships?>(sample: Internships(), minutes: 15) {
            let apps = Internships.all()
            return apps.map(Internships.count)
        }) { InternshipsView(i: $0.value, on: $0.style.motion).card($0.style) }
            .configurationDisplayName("Internships").description("Your next deadline and your counts.").supportedFamilies([.systemMedium]).glass()
    }
}
struct ClaudeWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "claude", provider: Feed(sample: Claude(), minutes: 10, step: ClaudeView.turn) { Claude.load() }) { ClaudeView(c: $0.value, now: $0.date, on: $0.style.motion).card($0.style) }
            .configurationDisplayName("Claude Today").description("Time on each project, with the Touch Bar mascots.").supportedFamilies([.systemMedium]).glass()
    }
}
struct PhotoTick: TimelineEntry { let date: Date, photo: Photo?, style: Style }
struct PhotoFeed: TimelineProvider {
    private func tick(_ d: Date, _ all: [Photo], _ s: Style) -> PhotoTick {
        PhotoTick(date: d, photo: all.isEmpty ? nil : all[Photo.index(at: d, every: (s.photoMinutes ?? 60) * 60, of: all.count)], style: s)
    }
    func placeholder(in c: Context) -> PhotoTick { tick(.now, Photo.all(), .load()) }
    func getSnapshot(in c: Context, completion: @escaping (PhotoTick) -> Void) { completion(placeholder(in: c)) }
    func getTimeline(in c: Context, completion: @escaping (Timeline<PhotoTick>) -> Void) {
        let all = Photo.all(), style = Style.load(), every = (style.photoMinutes ?? 60) * 60, now = Date.now
        guard all.count > 1 else { return completion(Timeline(entries: [tick(now, all, style)], policy: .after(now.addingTimeInterval(21600)))) }
        // Now, then at each change. Only a few at a time: every one carries a picture.
        let zone = Double(TimeZone.current.secondsFromGMT(for: now)), start = (((now.timeIntervalSinceReferenceDate + zone) / every).rounded(.down) + 1) * every - zone
        let changes = (0..<5).map { Date(timeIntervalSinceReferenceDate: start + Double($0) * every) }
        completion(Timeline(entries: ([now] + changes).map { tick($0, all, style) }, policy: .after(changes.last!.addingTimeInterval(every))))
    }
}
struct PhotoView: View {
    let e: PhotoTick
    @Environment(\.widgetFamily) private var family
    var body: some View {
        let p = e.photo.flatMap { NSImage(contentsOf: $0.file(family == .systemMedium ? .wide : .square)) }
        Group {
            if let photo = e.photo, let p { PhotoCard(id: photo.id, image: p, change: e.style.photoChange.flatMap(PhotoChange.init) ?? .fade) }
            else { Empty(title: "No photos yet", line: "Open My Widgets and add some.").padding(16) }
        }
        .foregroundStyle(.white)
        .containerBackground(for: .widget) { if p != nil { Color.black } else { Glass(style: e.style) } }
    }
}
struct PhotoWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "photo", provider: PhotoFeed()) { PhotoView(e: $0) }
            .configurationDisplayName("Photo").description("Photos that you choose, taking turns.").supportedFamilies([.systemSmall, .systemMedium, .systemLarge]).contentMarginsDisabled()
    }
}
struct ScreenTimeWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "screentime", provider: Feed(sample: ScreenTime(), minutes: 10) { ScreenTime.load() }) { ScreenTimeView(t: $0.value, now: $0.date, on: $0.style.motion).card($0.style) }
            .configurationDisplayName("Screen Time").description("Today's hours and your top apps.").supportedFamilies([.systemMedium]).glass()
    }
}
/// For widgets that only change with the date: now, then the next midnights.
struct Days: TimelineProvider {
    private func tick(_ d: Date) -> Tick<Void> { Tick(date: d, value: (), style: .load()) }
    func placeholder(in c: Context) -> Tick<Void> { tick(.now) }
    func getSnapshot(in c: Context, completion: @escaping (Tick<Void>) -> Void) { completion(tick(.now)) }
    func getTimeline(in c: Context, completion: @escaping (Timeline<Tick<Void>>) -> Void) {
        let start = Calendar.current.startOfDay(for: .now)
        completion(Timeline(entries: [tick(.now)] + (1...3).map { tick(Calendar.current.date(byAdding: .day, value: $0, to: start)!) }, policy: .atEnd))
    }
}
struct ClockWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "clock", provider: Feed(sample: (), minutes: 60) { }) { ClockView(now: $0.date, on: $0.style.motion).card($0.style) }
            .configurationDisplayName("Clock").description("The hour fills with water as its minutes pass.").supportedFamilies([.systemSmall]).glass()
    }
}
struct MonthWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "month", provider: Days()) { MonthView(now: $0.date, on: $0.style.motion).card($0.style) }
            .configurationDisplayName("Month").description("A bead for each day of the month.").supportedFamilies([.systemSmall]).glass()
    }
}
struct CountdownWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "countdown", provider: Days()) { CountdownView(name: $0.style.countName, date: $0.style.countDate, now: $0.date, on: $0.style.motion).card($0.style) }
            .configurationDisplayName("Countdown").description("A flower with a petal for each day left.").supportedFamilies([.systemSmall]).glass()
    }
}
struct StorageWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "storage", provider: Feed(sample: Storage(), minutes: 30, step: 1800) { Storage.now() }) { StorageView(s: $0.value, on: $0.style.motion).card($0.style) }
            .configurationDisplayName("Storage").description("A wall that grows as your Mac fills up.").supportedFamilies([.systemSmall]).glass()
    }
}
struct CodexWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "codex", provider: Feed(sample: Codex(), minutes: 15) { Codex.load() }) { CodexView(c: $0.value, now: $0.date, on: $0.style.motion).card($0.style) }
            .configurationDisplayName("Codex").description("Your last two weeks as a constellation, and your limit.").supportedFamilies([.systemMedium]).glass()
    }
}
struct Ticks: TimelineProvider {
    let kind: String
    private func tick(_ d: Date) -> Tick<Timers> { Tick(date: d, value: .load(), style: .load()) }
    func placeholder(in c: Context) -> Tick<Timers> { Tick(date: .now, value: Timers(), style: .load()) }
    func getSnapshot(in c: Context, completion: @escaping (Tick<Timers>) -> Void) { completion(c.isPreview ? placeholder(in: c) : tick(.now)) }
    func getTimeline(in c: Context, completion: @escaping (Timeline<Tick<Timers>>) -> Void) {
        let t = Timers.load(), now = Date.now, style = Style.load(), run = kind == "pomodoro" ? t.pomodoro : kind == "timer" ? t.timer : t.stopwatch, e = run.elapsed(now)
        var at: [Double] = []           // seconds from now at which the scene changes
        if run.going {
            switch kind {
            case "pomodoro": let end = t.phases.last!.to; at = stride(from: 120.0, to: max(end - e, 120), by: 120) + t.phases.map { $0.to - e + 0.1 }.filter { $0 > 0 }
            case "timer": let left = run.length - e; if left > 0 { at = stride(from: max(run.length / 60, 2), to: left, by: max(run.length / 60, 2)) + [left + 0.1] }
            default: let next = 60 - e.truncatingRemainder(dividingBy: 60); at = (0..<60).map { next + Double($0) * 60 }
            }
        }
        completion(Timeline(entries: ([0] + at.sorted()).map { Tick(date: now.addingTimeInterval($0), value: t, style: style) }, policy: run.going && kind == "stopwatch" ? .atEnd : .never))
    }
}
struct PomodoroWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "pomodoro", provider: Ticks(kind: "pomodoro")) { PomodoroView(t: $0.value, now: $0.date, on: $0.style.motion).card($0.style) }
            .configurationDisplayName("Pomodoro").description("A candle for focus and a cup of tea for breaks.").supportedFamilies([.systemMedium]).glass()
    }
}
struct TimerWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "timer", provider: Ticks(kind: "timer")) { TimerView(t: $0.value, now: $0.date, on: $0.style.motion).card($0.style) }
            .configurationDisplayName("Timer").description("An hourglass for 5, 10, 15 or 30 minutes.").supportedFamilies([.systemMedium]).glass()
    }
}
struct StopwatchWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "stopwatch", provider: Ticks(kind: "stopwatch")) { StopwatchView(t: $0.value, now: $0.date, on: $0.style.motion).card($0.style) }
            .configurationDisplayName("Stopwatch").description("A tree that grows a ring every minute.").supportedFamilies([.systemMedium]).glass()
    }
}
struct CodexTodayWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "codextoday", provider: Feed(sample: Claude(), minutes: 10) { Codex.load()?.today ?? Claude(projects: [], total: 0, limit: nil) }) { ClaudeView(c: $0.value, now: $0.date, on: $0.style.motion, title: "Codex today", robot: true).card($0.style) }
            .configurationDisplayName("Codex Today").description("Time on each project with Codex, and your limit.").supportedFamilies([.systemMedium]).glass()
    }
}
struct AgendaWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "agenda", provider: Feed(sample: Agenda(), minutes: 15) { Agenda.load(Style.load().nextCalendar) }) { AgendaView(a: $0.value, now: $0.date, on: $0.style.motion).card($0.style) }
            .configurationDisplayName("Next Up").description("Your coming events, also from Google Calendar.").supportedFamilies([.systemMedium]).glass()
    }
}
struct Clocks: WidgetBundle {
    var body: some Widget { PomodoroWidget(); TimerWidget(); StopwatchWidget(); CodexTodayWidget(); AgendaWidget() }
}
struct ClaudeWeeksWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "claudeweeks", provider: Feed(sample: Codex(), minutes: 15) { Claude.weeks() }) { CodexView(c: $0.value, now: $0.date, on: $0.style.motion, title: "Claude Code", tint: clay).card($0.style) }
            .configurationDisplayName("Claude Code").description("Your last two weeks as a constellation, and your limit.").supportedFamilies([.systemMedium]).glass()
    }
}
struct Everyday: WidgetBundle {
    var body: some Widget { ClockWidget(); MonthWidget(); CountdownWidget(); StorageWidget(); ClaudeWeeksWidget(); CodexWidget() }
}
@main struct MyWidgets: WidgetBundle {
    var body: some Widget {
        TodayWidget(); BatteryWidget(); WeatherWidget(); PhotoWidget(); ClaudeWidget(); ScreenTimeWidget()
        Everyday().body
        Clocks().body
        #if INTERNSHIPS     // only where the Internship Widget app is installed, see the Makefile
        InternshipsWidget()
        #endif
    }
}

import AppKit
import EventKit
import SQLite3
import Foundation
import IOKit.ps
import CoreBluetooth
import IOBluetooth

/// The real home folder, also from inside the widget's sandbox.
let home = URL(fileURLWithPath: String(cString: getpwuid(getuid()).pointee.pw_dir))
let settings = home.appendingPathComponent("Library/Application Support/MyWidgets")

struct Style: Codable, Equatable {
    var blur: Double?      // how much of the blurred background covers the sharp one
    var darkness: Double?  // how much black is on top, from clear to solid
    var dark: Double?, shade: Double?   // the two older sliders, only read to carry their look over
    var black: Double { darkness ?? 1 - (1 - (dark ?? 0.5)) * (1 - (shade ?? 0) * 0.9) }
    var motion = true
    var photoMinutes: Double?   // how long each photo stays
    var photoChange: String?    // a PhotoChange
    var nextCalendar: String?   // events only from this calendar, or from this account as "source:" and its id
    var city: City?
    var countName: String?, countDate: Date?
    var countFrom: Date?        // the day the countdown began, so a design can show how far along it is
    var countLook: String?, countTint: String?, countIcon: String?   // a CountLook, a colour such as "2F7F7A", a symbol
    var tint: String?           // the colour of the glass
    static func load() -> Style {
        (try? JSONDecoder().decode(Style.self, from: Data(contentsOf: settings.appendingPathComponent("style.json")))) ?? Style()
    }
    func save() {
        try? FileManager.default.createDirectory(at: settings, withIntermediateDirectories: true)
        try? JSONEncoder().encode(self).write(to: settings.appendingPathComponent("style.json"), options: .atomic)
    }
}

/// For limits, which can be weeks away.
func far(_ minutes: Int) -> String { minutes > 2880 ? "\(minutes / 1440) days" : length(minutes) }
func length(_ minutes: Int) -> String { minutes >= 60 ? "\(minutes / 60)h \(minutes % 60)m" : "\(minutes)m" }

// MARK: Battery

struct Battery {
    var level = 45, minutes: Int? = 200, plugged = false, charging = false, full = false
    var headphones: Int?
    static func now() -> Battery {
        var b = Battery(level: 0, minutes: nil)
        let info = IOPSCopyPowerSourcesInfo().takeRetainedValue()
        for s in IOPSCopyPowerSourcesList(info).takeRetainedValue() as [CFTypeRef] {
            guard let d = IOPSGetPowerSourceDescription(info, s)?.takeUnretainedValue() as? [String: Any],
                  d[kIOPSTypeKey] as? String == kIOPSInternalBatteryType else { continue }
            b.plugged = d[kIOPSPowerSourceStateKey] as? String == kIOPSACPowerValue
            b.level = d[kIOPSCurrentCapacityKey] as? Int ?? 0
            b.charging = d[kIOPSIsChargingKey] as? Bool ?? false
            b.full = d[kIOPSIsChargedKey] as? Bool ?? false
            let m = d[b.plugged ? kIOPSTimeToFullChargeKey : kIOPSTimeToEmptyKey] as? Int ?? -1
            b.minutes = m > 0 ? m : nil
        }
        b.headphones = headphoneLevel()
        return b
    }
    /// Only for headphones that report a level, and only once Bluetooth has been allowed in the app.
    static func headphoneLevel() -> Int? {
        guard CBManager.authorization == .allowedAlways else { return nil }
        for case let d as IOBluetoothDevice in IOBluetoothDevice.pairedDevices() ?? [] where d.isConnected() && d.deviceClassMajor == 4 {
            for key in ["batteryPercentSingle", "batteryPercentCombined", "batteryPercentLeft", "batteryPercentRight"]
            where d.responds(to: NSSelectorFromString(key)) {
                if let n = (d.value(forKey: key) as? NSNumber)?.intValue, n > 0, n <= 100 { return n }
            }
        }
        return nil
    }
    var note: String {
        if full { return "Fully charged" }
        if plugged && !charging { return "Not charging" }
        guard let minutes else { return "Estimating" }
        return plugged ? "Full in \(length(minutes))" : "\(length(minutes)) left"
    }
}

// MARK: Weather

struct City: Codable, Equatable, Identifiable {
    var name: String, region: String?, latitude: Double, longitude: Double
    var id: String { "\(latitude),\(longitude)" }
    /// Looks a name up at Open-Meteo, the same place the weather comes from.
    static func search(_ text: String) async throws -> [City] {
        struct Reply: Decodable { struct Hit: Decodable { let name: String, latitude, longitude: Double, admin1, country: String? }; let results: [Hit]? }
        var u = URLComponents(string: "https://geocoding-api.open-meteo.com/v1/search")!
        u.queryItems = [URLQueryItem(name: "name", value: text), URLQueryItem(name: "count", value: "5")]
        let (data, _) = try await URLSession.shared.data(for: URLRequest(url: u.url!, timeoutInterval: 12))
        return try (JSONDecoder().decode(Reply.self, from: data).results ?? []).map {
            City(name: $0.name, region: [$0.admin1, $0.country].compactMap { $0 }.joined(separator: ", "), latitude: $0.latitude, longitude: $0.longitude)
        }
    }
}

struct Weather: Codable {
    var now = 24.0, code = 2, high = 25.0, low = 15.0
    var hours = [24.0, 23, 21, 20, 19, 18], times = ["4 PM", "5 PM", "6 PM", "7 PM", "8 PM", "9 PM"]
    var read = Date.distantPast, sunrise = "07:12", sunset = "17:32"
    private func minutes(_ t: String) -> Int { t.split(separator: ":").compactMap { Int($0) }.reduce(0) { $0 * 60 + $1 } }
    var zone = "Asia/Kolkata", city = "", cold = 20.0, place = "New Delhi"
    private func clock(_ d: Date) -> Int { var c = Calendar.current; c.timeZone = TimeZone(identifier: zone) ?? .current; return c.component(.hour, from: d) * 60 + c.component(.minute, from: d) }
    func isNight(_ d: Date) -> Bool { clock(d) < minutes(sunrise) - 25 || clock(d) > minutes(sunset) + 25 }
    /// How far the sun, or at night the moon, is on its way across the sky.
    func way(_ d: Date) -> Double {
        let t = Double(clock(d)), up = Double(minutes(sunrise)), down = Double(minutes(sunset)), night = 1440 - down + up
        return t >= up && t <= down ? (t - up) / max(down - up, 1) : (t > down ? t - down : t + 1440 - down) / max(night, 1)
    }
    /// Around sunrise and sunset.
    func isLowSun(_ d: Date) -> Bool { !isNight(d) && (clock(d) < minutes(sunrise) + 35 || clock(d) > minutes(sunset) - 40) }
    static let cache = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0].appendingPathComponent("MyWidgets-weather.json")
    /// The last reading is kept for when there is no internet.
    static func fetch() async -> Weather? {
        guard let city = Style.load().city else { return nil }
        struct Reply: Decodable {
            struct Current: Decodable { let temperature_2m: Double, weather_code: Int }
            struct Hourly: Decodable { let time: [String], temperature_2m: [Double] }
            struct Daily: Decodable { let temperature_2m_max, temperature_2m_min: [Double], sunrise, sunset: [String] }
            let current: Current, hourly: Hourly, daily: Daily, timezone: String
        }
        let american = Locale.current.measurementSystem == .us
        let url = URL(string: "https://api.open-meteo.com/v1/forecast?latitude=\(city.latitude)&longitude=\(city.longitude)&current=temperature_2m,weather_code&hourly=temperature_2m&daily=temperature_2m_max,temperature_2m_min,sunrise,sunset&forecast_hours=6&forecast_days=1&timezone=auto\(american ? "&temperature_unit=fahrenheit" : "")")!
        if let (data, _) = try? await URLSession.shared.data(for: URLRequest(url: url, timeoutInterval: 12)),
           let r = try? JSONDecoder().decode(Reply.self, from: data), let hi = r.daily.temperature_2m_max.first, let lo = r.daily.temperature_2m_min.first {
            let times = r.hourly.time.map { t -> String in
                let h = Int(t.dropFirst(11).prefix(2)) ?? 0
                return "\(h % 12 == 0 ? 12 : h % 12) \(h < 12 ? "AM" : "PM")"
            }
            let w = Weather(now: r.current.temperature_2m, code: r.current.weather_code, high: hi, low: lo, hours: r.hourly.temperature_2m, times: times, read: .now,
                            sunrise: String(r.daily.sunrise.first?.suffix(5) ?? "07:12"), sunset: String(r.daily.sunset.first?.suffix(5) ?? "17:32"),
                            zone: r.timezone, city: city.id, cold: american ? 68 : 20, place: city.name)
            try? JSONEncoder().encode(w).write(to: cache)
            return w
        }
        guard let old = try? JSONDecoder().decode(Weather.self, from: Data(contentsOf: cache)), old.city == city.id, old.read > .now.addingTimeInterval(-3 * 3600) else { return nil }
        return old
    }
    var words: String {
        switch code {
        case 0, 1: "Clear"
        case 2: "Partly cloudy"
        case 3: "Cloudy"
        case 45, 48: "Fog"
        case 71...77, 85, 86: "Snow"
        case 95...: "Storm"
        default: "Rain"
        }
    }
    func symbol(_ now: Date) -> String {
        let night = isNight(now)
        switch words {
        case "Clear": return night ? "moon.stars.fill" : "sun.max.fill"
        case "Partly cloudy": return night ? "cloud.moon.fill" : "cloud.sun.fill"
        case "Fog": return "cloud.fog.fill"
        case "Rain": return "cloud.rain.fill"
        case "Storm": return "cloud.bolt.rain.fill"
        case "Snow": return "cloud.snow.fill"
        default: return "cloud.fill"
        }
    }
    var advice: String {
        if words == "Rain" || words == "Storm" { return "Take an umbrella" }
        return (hours.min() ?? 100) < cold ? "Take a jacket" : words
    }
}

// MARK: Internships. Read from the files of a separate Internship Widget app, with the same counting rules.

struct Application: Decodable {
    struct Doubt: Decodable { let id: String }
    let company, role, action, event: String
    var stage: String
    let doubt: Doubt?
    let dueKind: String?, dueAt: Date?, dueHasTime, caution: Bool, updatedAt: Date
    var named: String?
    var title: String { named == "none" && !role.isEmpty ? role : company }
    var isOver: Bool { dueAt.map { $0 < .now } ?? false }
    var isDeadline: Bool { dueKind == "deadline" && dueAt != nil && !isOver }
    var isEvent: Bool { dueKind == "event" && dueAt != nil && !isOver }
    var recent: Bool { updatedAt > .now.addingTimeInterval(-14 * 86400) }
    var needsYou: Bool { !action.isEmpty && dueAt == nil && !caution && stage != "rejected" && recent }
    var isWaiting: Bool { !caution && stage != "rejected" && (isDeadline || isEvent || needsYou) }
    var inProgress: Bool { stage != "not_finished" && stage != "rejected" && !caution }
    var list: String { stage == "test" && (isOver || (dueAt == nil && !recent)) ? "applied" : stage }
    var task: String { stage == "not_finished" ? "Finish your application" : isEvent ? (event.isEmpty ? "Session" : event) : action }
    var day: String {
        guard let dueAt else { return "To do" }
        let c = Calendar.current
        let word = c.isDateInToday(dueAt) ? "Today" : c.isDateInTomorrow(dueAt) ? "Tomorrow" : dueAt.formatted(.dateTime.day().month(.abbreviated))
        return isDeadline ? "Due \(word.lowercased().first == "t" ? word.lowercased() : word)" : word
    }
    var time: String { dueHasTime ? dueAt?.formatted(date: .omitted, time: .shortened) ?? "" : "" }
}
struct Internships {
    var next: (title: String, task: String, day: String, time: String)? = ("Example company", "Take the test", "Due tomorrow", "6:00 PM")
    var more = 1, applied = 24, tests = 2, interviews = 1
    var today: [Plan] = []
    static func load() -> Internships? { all().map(count) }
    static func all() -> [Application]? {
        struct File: Decodable { let apps: [Application] }
        let folder = home.appendingPathComponent("Library/Application Support/InternshipWidget")
        func read<T: Decodable>(_ name: String, _ type: T.Type) -> T? {
            let d = JSONDecoder(), f = ISO8601DateFormatter()
            f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
            d.dateDecodingStrategy = .custom { c in
                guard let date = f.date(from: try c.singleValueContainer().decode(String.self)) else { throw CocoaError(.coderInvalidValue) }
                return date
            }
            return try? d.decode(type, from: Data(contentsOf: folder.appendingPathComponent(name)))
        }
        guard var apps = read("widget.json", File.self)?.apps else { return nil }
        let names = read("names.json", [String: Bool].self) ?? [:], steps = read("steps.json", [String: String].self) ?? [:]
        for i in apps.indices {
            if apps[i].named == "ask", let right = names[apps[i].company.lowercased()] { apps[i].named = right ? "sure" : "none" }
            if let id = apps[i].doubt?.id, let stage = steps[id] { apps[i].stage = stage }
        }
        return apps
    }
    static func count(_ apps: [Application]) -> Internships {
        let going = apps.filter(\.inProgress)
        func count(_ l: String) -> Int { going.filter { $0.list == l }.count }
        let waiting = apps.filter(\.isWaiting).sorted { ($0.dueAt ?? .distantFuture, $1.updatedAt) < ($1.dueAt ?? .distantFuture, $0.updatedAt) }
        return Internships(next: waiting.first.map { ($0.title, $0.task, $0.day, $0.time) }, more: max(0, waiting.count - 1),
                           applied: count("applied"), tests: count("test"), interviews: count("interview"),
                           today: waiting.filter { $0.dueHasTime && Calendar.current.isDateInToday($0.dueAt ?? .distantPast) }.map {
                               Plan(title: "\($0.task), \($0.title)", start: $0.dueAt!, end: $0.dueAt!.addingTimeInterval($0.isEvent ? 3600 : 0))
                           })
    }
}

// MARK: Today

struct Plan { let title: String, start: Date, end: Date }
/// The calendars behind the choice in the app, or nil for all of them.
func chosen(_ choice: String?, _ store: EKEventStore) -> [EKCalendar]? {
    guard let choice else { return nil }
    let found = store.calendars(for: .event).filter { choice == $0.calendarIdentifier || choice == "source:" + $0.source.sourceIdentifier }
    return found.isEmpty ? nil : found
}
struct Day {
    var plans: [Plan] = [], calendar = true
    static func load() -> Day {
        var day = Day(plans: Internships.load()?.today ?? [], calendar: EKEventStore.authorizationStatus(for: .event) == .fullAccess)
        if day.calendar {
            let store = EKEventStore(), c = Calendar.current, start = c.startOfDay(for: .now)
            let found = store.events(matching: store.predicateForEvents(withStart: start, end: c.date(byAdding: .day, value: 1, to: start)!, calendars: chosen(Style.load().nextCalendar, store)))
            day.plans += found.filter { !$0.isAllDay }.map { Plan(title: $0.title ?? "Event", start: $0.startDate, end: $0.endDate) }
        }
        day.plans.sort { $0.start < $1.start }
        return day
    }
}

/// "2026-12-26T11:09:18" in UTC, as both Claude Code and Codex write it.
func utc(_ digits: UnsafeRawPointer) -> Int {
    func num(_ i: Int, _ k: Int) -> Int32 { (i..<i + k).reduce(0) { $0 * 10 + Int32(digits.load(fromByteOffset: $1, as: UInt8.self)) - 48 } }
    var t = tm(); t.tm_year = num(0, 4) - 1900; t.tm_mon = num(5, 2) - 1; t.tm_mday = num(8, 2)
    t.tm_hour = num(11, 2); t.tm_min = num(14, 2); t.tm_sec = num(17, 2)
    return timegm(&t)
}

// MARK: Codex. Reads the time of each line in its logs, and the plan limit it last reported. Never the messages.

struct Codex {
    var days = [0, 42, 0, 95, 63, 0, 0, 18, 130, 74, 0, 25, 88, 50]
    var limit: Claude.Limit? = Claude.Limit(used: 38, resets: .now.addingTimeInterval(3 * 3600)), today = Claude()
    static func load() -> Codex? {
        let root = home.appendingPathComponent(".codex/sessions"), c = Calendar.current, today = c.startOfDay(for: .now), first = c.date(byAdding: .day, value: -13, to: today)!
        guard let files = FileManager.default.enumerator(at: root, includingPropertiesForKeys: [.contentModificationDateKey]) else { return nil }
        let since = Int(first.timeIntervalSince1970), time = Array("\"timestamp\":\"".utf8), mark = Array("\"rate_limits\":{".utf8)
        let midnight = Int(today.timeIntervalSince1970), cwd = Array("\"cwd\":\"".utf8)
        var stamps: [Int] = [], named: [String: [Int]] = [:], newest = 0, report: Data?, any = false
        while let f = files.nextObject() as? URL {
            guard f.pathExtension == "jsonl" else { continue }
            any = true
            guard let at = try? f.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate, at >= first, let data = try? Data(contentsOf: f, options: .alwaysMapped) else { continue }
            data.withUnsafeBytes { raw in
                guard let base = raw.baseAddress else { return }
                var at = 0, project: String?
                while at < raw.count {
                    let line = base + at, n = memchr(line, 10, raw.count - at).map { UnsafeRawPointer($0) - line } ?? raw.count - at
                    // The first line names the folder of the session.
                    if at == 0, let p = memmem(line, n, cwd, cwd.count), let end = memchr(UnsafeRawPointer(p) + cwd.count, 34, line + n - UnsafeRawPointer(p) - cwd.count) {
                        let from = UnsafeRawPointer(p) + cwd.count
                        project = Claude.label(String(decoding: UnsafeRawBufferPointer(start: from, count: UnsafeRawPointer(end) - from), as: UTF8.self))
                    }
                    at += n + 1
                    guard let t = memmem(line, min(n, 200), time, time.count) else { continue }
                    let digits = UnsafeRawPointer(t) + time.count
                    guard line + n - digits >= 20 else { continue }
                    let when = utc(digits)
                    if when >= since { stamps.append(when) }
                    if when >= midnight, let project { named[project, default: []].append(when) }
                    // Limits come in short lines. Long ones are messages, and stay unread.
                    if when > newest, n < 4000, memmem(line, n, mark, mark.count) != nil { newest = when; report = Data(bytes: line, count: n) }
                }
            }
        }
        guard any else { return nil }
        stamps.sort()
        var seconds = [Int](repeating: 0, count: 14)
        for (a, b) in zip(stamps, stamps.dropFirst()) where b - a <= 300 {
            let day = c.dateComponents([.day], from: first, to: Date(timeIntervalSince1970: Double(a))).day ?? 0
            if seconds.indices.contains(day) { seconds[day] += b - a }
        }
        struct Line: Decodable {
            struct Window: Decodable { let used_percent, resets_at: Double }
            struct Limits: Decodable { let primary: Window? }
            struct Payload: Decodable { let rate_limits: Limits? }
            let payload: Payload
        }
        let window = report.flatMap { try? JSONDecoder().decode(Line.self, from: $0) }?.payload.rate_limits?.primary
        let limit = window.map { Claude.Limit(used: min(max($0.used_percent, 0), 100), resets: Date(timeIntervalSince1970: $0.resets_at)) }
        return Codex(days: seconds.map { $0 / 60 }, limit: limit, today: Claude(named, limit))
    }
}

// MARK: Claude Code

struct Claude {
    var projects: [(name: String, minutes: Int)] = [("Portfolio", 72), ("House 3d", 42), ("Mac widgets", 18)]
    var total = 132, limit: Limit? = Limit()
    static func load() -> Claude {
        let root = home.appendingPathComponent(".claude"), fm = FileManager.default
        let midnight = Calendar.current.startOfDay(for: .now)
        var stamps: [String: [Int]] = [:]
        let files = fm.enumerator(at: root.appendingPathComponent("projects"), includingPropertiesForKeys: [.contentModificationDateKey])
        while let f = files?.nextObject() as? URL {
            guard f.pathExtension == "jsonl", let at = try? f.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate, at >= midnight,
                  let data = try? Data(contentsOf: f, options: .alwaysMapped) else { continue }
            scan(data, since: Int(midnight.timeIntervalSince1970), into: &stamps)
        }
        return Claude(stamps, Limit.load())
    }
    init() { }
    init(projects: [(name: String, minutes: Int)], total: Int, limit: Limit?) { self.projects = projects; self.total = total; self.limit = limit }
    /// Time counts while messages are at most five minutes apart.
    init(_ stamps: [String: [Int]], _ limit: Limit?) {
        let all = stamps.map { name, all -> (name: String, minutes: Int) in
            let s = all.sorted()
            return (name, zip(s, s.dropFirst()).reduce(0) { $0 + ($1.1 - $1.0 <= 300 ? $1.1 - $1.0 : 0) } / 60)
        }.filter { $0.minutes > 0 }.sorted { $0.minutes > $1.minutes }
        self.init(projects: Array(all.prefix(3)), total: Claude.once(stamps) / 60, limit: limit)
    }
    /// Seconds with Claude at work anywhere. Projects running side by side count once.
    static func once(_ stamps: [String: [Int]]) -> Int {
        let spans = stamps.values.flatMap { all in let s = all.sorted(); return zip(s, s.dropFirst()).filter { $1 - $0 <= 300 } }.sorted { $0.0 < $1.0 }
        var sum = 0, reached = 0
        for (from, to) in spans where to > reached { sum += to - max(from, reached); reached = to }
        return sum
    }
    /// The 5-hour plan limit, which Claude Touch Bar saves from what Claude Code reports.
    struct Limit {
        var used = 38.0, resets = Date.now.addingTimeInterval(3 * 3600)
        static func load() -> Limit? {
            struct File: Decodable { struct Window: Decodable { let used_percentage, resets_at: Double }; let five_hour: Window? }
            guard let w = (try? JSONDecoder().decode(File.self, from: Data(contentsOf: home.appendingPathComponent(".claudetouchbar/limits.json"))))?.five_hour else { return nil }
            return Limit(used: min(max(w.used_percentage, 0), 100), resets: Date(timeIntervalSince1970: w.resets_at))
        }
        /// Everything is available again once the reset time has passed.
        func left(_ now: Date) -> Int { resets > now ? Int((100 - used).rounded()) : 100 }
    }
    /// Reads only the time and folder of each line, never the messages.
    /// The last two weeks, in the same shape as Codex. Old logs are big, so days that are over are read once and kept.
    static func weeks() -> Codex {
        let c = Calendar.current, today = c.startOfDay(for: .now), days = (0..<14).map { c.date(byAdding: .day, value: $0 - 13, to: today)! }
        func key(_ d: Date) -> String { let p = c.dateComponents([.year, .month, .day], from: d); return "\(p.year!)-\(p.month!)-\(p.day!)" }
        let cache = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0].appendingPathComponent("MyWidgets-claude-days.json")
        var known = (try? JSONDecoder().decode([String: Int].self, from: Data(contentsOf: cache))) ?? [:]
        let from = days.first { $0 == today || known[key($0)] == nil } ?? today
        var stamps: [String: [Int]] = [:]
        let files = FileManager.default.enumerator(at: home.appendingPathComponent(".claude/projects"), includingPropertiesForKeys: [.contentModificationDateKey])
        while let f = files?.nextObject() as? URL {
            guard f.pathExtension == "jsonl", let at = try? f.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate, at >= from else { continue }
            autoreleasepool { if let data = try? Data(contentsOf: f, options: .alwaysMapped) { scan(data, since: Int(from.timeIntervalSince1970), apart: from == today ? 0 : 15, into: &stamps) } }
        }
        for d in days where d >= from {
            let start = Int(d.timeIntervalSince1970), end = Int(c.date(byAdding: .day, value: 1, to: d)!.timeIntervalSince1970)
            known[key(d)] = once(stamps.mapValues { $0.filter { $0 >= start && $0 < end } }) / 60
        }
        let out = days.map { known[key($0)] ?? 0 }
        let over = Dictionary(uniqueKeysWithValues: days.dropLast().map { (key($0), known[key($0)] ?? 0) })
        if from != today { try? JSONEncoder().encode(over).write(to: cache, options: .atomic) }
        return Codex(days: out, limit: Limit.load())
    }
    /// Lines closer together than `apart` seconds are skipped, which saves memory on long stretches.
    static func scan(_ data: Data, since: Int, apart: Int = 0, into out: inout [String: [Int]]) {
        let time = Array("\"timestamp\":\"".utf8), cwd = Array("\"cwd\":\"".utf8)
        data.withUnsafeBytes { raw in
            guard let base = raw.baseAddress else { return }
            var at = 0, last = Data(), name: String? = nil
            while at < raw.count {
                let end = memchr(base + at, 10, raw.count - at).map { $0 - UnsafeMutableRawPointer(mutating: base) } ?? raw.count
                let line = base + at, n = end - at
                at = end + 1
                guard let t = memmem(line, n, time, time.count), let p = memmem(line, n, cwd, cwd.count) else { continue }
                let digits = UnsafeRawPointer(t) + time.count
                guard (line + n) - digits >= 20 else { continue }
                let when = utc(digits)
                guard when >= since else { continue }
                let from = UnsafeRawPointer(p) + cwd.count
                guard let q = memchr(from, 34, (line + n) - from) else { continue }
                let path = Data(bytes: from, count: UnsafeRawPointer(q) - from)
                if path != last { last = path; name = label(String(decoding: path, as: UTF8.self)) }
                if let name { if apart > 0, let was = out[name]?.last, when >= was, when - was < apart { continue }; out[name, default: []].append(when) }
            }
        }
    }
    static func label(_ path: String) -> String? {
        if path == home.path { return "Home folder" }
        let code = home.path + "/Master-Code/"
        if path.hasPrefix("/private/") || path.hasPrefix(home.path + "/.") { return nil }
        let raw = path.hasPrefix(code) ? String(path.dropFirst(code.count).split(separator: "/").first ?? "") : (path as NSString).lastPathComponent
        let words = raw.replacingOccurrences(of: "-", with: " ")
        return words.prefix(1).uppercased() + words.dropFirst()
    }
}

// MARK: Screen time, from the usage record macOS keeps itself. Reading it needs Full Disk Access.

struct ScreenTime {
    struct Used { let name: String, minutes: Int, icon: NSImage? }
    var minutes = 257, hours: [Double] = [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 38, 58, 60, 52, 9, 22, 0, 0, 0, 0, 0, 0, 0]
    var apps: [Used] = [Used(name: "Brave", minutes: 126, icon: nil), Used(name: "Terminal", minutes: 96, icon: nil), Used(name: "WhatsApp", minutes: 11, icon: nil), Used(name: "Finder", minutes: 9, icon: nil)]
    static let file = home.appendingPathComponent("Library/Application Support/Knowledge/knowledgeC.db")
    static func load() -> ScreenTime? {
        var db: OpaquePointer?, q: OpaquePointer?
        defer { sqlite3_finalize(q); sqlite3_close(db) }
        let midnight = Calendar.current.startOfDay(for: .now).timeIntervalSinceReferenceDate, now = Date.now.timeIntervalSinceReferenceDate
        guard sqlite3_open_v2(file.path, &db, SQLITE_OPEN_READONLY, nil) == SQLITE_OK,
              sqlite3_prepare_v2(db, "select ZVALUESTRING, ZSTARTDATE, ZENDDATE from ZOBJECT where ZSTREAMNAME = '/app/usage' and ZENDDATE > ? order by ZSTARTDATE", -1, &q, nil) == SQLITE_OK else { return nil }
        sqlite3_bind_double(q, 1, midnight)
        var perApp: [String: Double] = [:], hours = [Double](repeating: 0, count: 24), reached = midnight
        while sqlite3_step(q) == SQLITE_ROW {
            guard let text = sqlite3_column_text(q, 0) else { continue }
            let id = String(cString: text), end = min(sqlite3_column_double(q, 2), now)
            // Overlapping records must not count twice.
            var from = max(sqlite3_column_double(q, 1), reached)
            guard end > from, id != "com.apple.loginwindow" else { continue }
            perApp[id, default: 0] += end - from
            reached = end
            while from < end {
                let h = min(Int((from - midnight) / 3600), 23), stop = min(end, midnight + Double(h + 1) * 3600)
                hours[h] += (stop - from) / 60
                if stop <= from { break }
                from = stop
            }
        }
        let top = perApp.sorted { $0.value > $1.value }.prefix(4).map { id, s -> Used in
            let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: id)
            return Used(name: url?.deletingPathExtension().lastPathComponent ?? id.split(separator: ".").last.map(String.init) ?? id, minutes: Int(s / 60), icon: url.map { small(NSWorkspace.shared.icon(forFile: $0.path)) })
        }
        return ScreenTime(minutes: Int(perApp.values.reduce(0, +) / 60), hours: hours, apps: top)
    }
    /// Widgets have little memory, so icons are drawn down to the size they are shown at.
    static func small(_ icon: NSImage) -> NSImage {
        let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 36, pixelsHigh: 36, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        icon.draw(in: NSRect(x: 0, y: 0, width: 36, height: 36))
        NSGraphicsContext.restoreGraphicsState()
        let image = NSImage(size: NSSize(width: 18, height: 18)); image.addRepresentation(rep)
        return image
    }
}

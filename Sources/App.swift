import CoreBluetooth
import EventKit
import ServiceManagement
import SwiftUI
import UniformTypeIdentifiers
import UserNotifications
import WidgetKit

final class Ask: NSObject, ObservableObject, CBCentralManagerDelegate {
    @Published var calendar = EKEventStore.authorizationStatus(for: .event)
    @Published var bluetooth = CBManager.authorization
    private let store = EKEventStore(); private var central: CBCentralManager?
    func askCalendar() { store.requestFullAccessToEvents { _, _ in DispatchQueue.main.async { self.calendar = EKEventStore.authorizationStatus(for: .event); WidgetCenter.shared.reloadAllTimelines() } } }
    func askBluetooth() { central = CBCentralManager(delegate: self, queue: .main) }
    func centralManagerDidUpdateState(_ c: CBCentralManager) { bluetooth = CBManager.authorization; WidgetCenter.shared.reloadAllTimelines() }
}
/// Lets a preview move only while some of it is on show in the scrolling list.
private struct OnShow<V: View>: View {
    let awake: Bool, content: V
    @State private var seen = false
    var body: some View {
        content.environment(\.moving, awake && seen).environment(\.preview, true).background {
            GeometryReader { g in
                let f = g.frame(in: .named("gallery"))
                Color.clear.onChange(of: f.maxY > 0 && f.minY < 680, initial: true) { seen = $1 }
            }
        }
    }
}
/// Every widget with your own data and look, over a picture of a desktop.
struct Gallery: View {
    let style: Style, photos: [Photo], version: Int
    @State private var shown = 0          // the photo on show, which changes every few seconds here
    @State private var awake = true       // false while the window is hidden, covered or on another desktop
    @State private var claude = Claude()
    @State private var screen: ScreenTime? = ScreenTime()
    @State private var day = Day()
    @State private var battery = Battery.now()
    @State private var weather: Weather?
    @State private var storage = Storage.now()
    @State private var codex: Codex? = Codex()
    @State private var agenda = Agenda()
    @State private var weeks = Codex()
    @State private var system = System()
    @State private var top = Top.load()
    @State private var media = Media.load()
    @State private var fortune = Fortune.load()
    @State private var timers = Timers.load()
    init(_ style: Style, _ photos: [Photo], _ version: Int) { self.style = style; self.photos = photos; self.version = version }
    private func card<V: View>(_ name: String, _ wide: Bool = false, @ViewBuilder _ v: () -> V) -> some View {
        frame(name, wide, v().padding(16).background(Glass(style: style)))
    }
    private func frame<V: View>(_ name: String, _ wide: Bool, _ v: V) -> some View {
        VStack(spacing: 7) {
            OnShow(awake: awake, content: v).frame(width: wide ? 344 : 164, height: 164).foregroundStyle(.white).clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).strokeBorder(LinearGradient(colors: [.white.opacity(0.45), .white.opacity(0.1)], startPoint: .topLeading, endPoint: .bottomTrailing)))
                .shadow(color: .black.opacity(0.25), radius: 10, y: 5)
            Text(name).font(.system(size: 11, weight: .medium)).foregroundStyle(.white).shadow(color: .black.opacity(0.5), radius: 2)
        }
    }
    var body: some View {
        ScrollView {
            TimelineView(.periodic(from: .now, by: 10)) { time in
                let now = time.date, on = style.motion
                VStack(spacing: 18) {
                    if #available(macOS 14.4, *) { VolumePreview() }
                    card("Today", true) { TodayView(day: day, now: now, on: on) }
                    if !photos.isEmpty, case let photo = photos[shown % photos.count], let image = NSImage(contentsOf: photo.file(.wide)) {
                        frame("Photo", true, PhotoCard(id: "\(photo.id)\(version)", image: image, change: style.photoChange.flatMap(PhotoChange.init) ?? .fade))
                    } else { card("Photo", true) { Empty(title: "No photos yet", line: "Add some in the settings, and they take turns here.") } }
                    HStack(spacing: 16) {
                        card("Battery") { BatteryView(b: battery, on: on) }
                        if style.city == nil { card("Weather") { Empty(title: "No city yet", line: "Choose one in the settings.") } }
                        else { frame("Weather", false, WeatherView(w: weather, now: now, on: on).padding(16).background { if let weather { Sky(w: weather, now: now, on: on) } else { Glass(style: style) } }) }
                    }
                    card("Claude Today", true) { ClaudeView(c: claude, now: now, on: on) }
                    card("Next Up", true) { AgendaView(a: agenda, now: now, on: on) }
                    frame("Now Playing, long", true, MediaView(m: media, now: now, on: on, wide: true).background(Glass(style: style)))
                    HStack(spacing: 16) { frame("Now Playing", false, MediaView(m: media, now: now, on: on, wide: false).background(Glass(style: style))); card("Storage") { StorageView(s: storage, on: on) } }
                    card("System", true) { SystemView(s: system, on: on, top: top) }
                    card("Codex Today", true) { ClaudeView(c: codex?.today ?? Claude(projects: [], total: 0, limit: nil), now: now, on: on, title: "Codex today", robot: true) }
                    card("Pomodoro", true) { PomodoroView(t: timers, now: now, on: on) }
                    card("Timer", true) { TimerView(t: timers, now: now, on: on) }
                    card("Stopwatch", true) { StopwatchView(t: timers, now: now, on: on) }
                    HStack(spacing: 16) { card("Clock") { ClockView(now: now, on: on) }; card("Month") { MonthView(now: now, on: on) } }
                    HStack(spacing: 16) {
                        frame("Orbital", false, OrbitView(now: now, on: on).background(Glass(style: style)))
                        Link(destination: URL(string: "mywidgets://fortune/tap")!) { card("Fortune Cookie") { CookieView(f: fortune, now: now, on: on, wide: false) } }.buttonStyle(.plain)
                    }
                    card("Claude Code", true) { CodexView(c: weeks, now: now, on: on, title: "Claude Code", tint: clay) }
                    card("Codex", true) { CodexView(c: codex, now: now, on: on) }
                    card("Screen Time", true) { ScreenTimeView(t: screen, now: now, on: on) }
                    #if INTERNSHIPS
                    card("Internships", true) { InternshipsView(i: Internships.load(), on: on) }
                    #endif
                    frame("Countdown, long", true, CountdownView(style: style, now: now, on: on, wide: true).background(CountdownBack(style: style)))
                    // Every design of the countdown, so you can see them at full size.
                    ForEach([0, 2, 4], id: \.self) { row in
                        HStack(spacing: 16) { ForEach(CountLook.allCases[row..<row + 2], id: \.self) { look in
                            let s = { var s = style; s.countLook = look.rawValue; return s }()
                            frame("Countdown, \(look.name)", false, CountdownView(style: s, now: now, on: on).background(CountdownBack(style: s)))
                        } }
                    }
                }.padding(24)
            }
        }
        .coordinateSpace(name: "gallery")
        .frame(width: 392)
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.didChangeOcclusionStateNotification)) { n in
            if let w = n.object as? NSWindow, w.title == "My Widgets" { awake = w.occlusionState.contains(.visible) }
        }
        // A window that opens behind another one or on another desktop was never on show, so macOS has no change to announce.
        .task {
            try? await Task.sleep(for: .seconds(1))
            if let w = NSApp.windows.first(where: { $0.title == "My Widgets" }) { awake = w.occlusionState.contains(.visible) }
        }
        .background {
            ZStack {
                LinearGradient(colors: [Color(red: 0.13, green: 0.35, blue: 0.45), Color(red: 0.20, green: 0.18, blue: 0.42), Color(red: 0.62, green: 0.32, blue: 0.36)], startPoint: .topLeading, endPoint: .bottomTrailing)
                Circle().fill(Color(red: 0.35, green: 0.80, blue: 0.75).opacity(0.55)).frame(width: 260).offset(x: -110, y: -170)
                Circle().fill(Color(red: 1, green: 0.65, blue: 0.40).opacity(0.5)).frame(width: 220).offset(x: 120, y: 150)
            }
        }
        .clipped()
        .task(id: awake ? photos.count : 0) { while awake, photos.count > 1 { try? await Task.sleep(for: .seconds(3)); if Task.isCancelled { break }; shown += 1 } }
        .onReceive(NotificationCenter.default.publisher(for: .timers)) { _ in timers = .load(); top = .load(); fortune = .load(); media = .load() }
        .task(id: style.nextCalendar) { let id = style.nextCalendar; agenda = await Task.detached { Agenda.load(id) }.value }
        .task(id: awake) { while awake, !Task.isCancelled { system = await System.now(); try? await Task.sleep(for: .seconds(3)) } }
        .task(id: style.city) { weather = await Weather.fetch() }
        .task {
            // Reading the logs takes a moment, so not on the main thread.
            let read = await Task.detached { (Claude.load(), ScreenTime.load(), Day.load(), Codex.load(), Claude.weeks()) }.value
            claude = read.0; screen = read.1; day = read.2; codex = read.3; weeks = read.4
        }
    }
}
struct Settings: View {
    @AppStorage("volumeMenu") private var volumeMenu = true
    @State private var style = Style.load()
    @State private var photos = Photo.all()
    @State private var version = 0        // goes up when a crop changes, so its small picture is read again
    @State private var editing: Picked?
    @State private var problem = ""
    @StateObject private var ask = Ask()
    @State private var cityText = ""
    @State private var cities: [City] = []
    @State private var cityNote = ""
    @State private var login = false
    private var calendars: [EKCalendar] { ask.calendar == .fullAccess ? EKEventStore().calendars(for: .event).sorted { ($0.source.title, $0.title) < ($1.source.title, $1.title) } : [] }
    private func name(_ c: EKCalendar) -> String { c.source.title.isEmpty || c.source.title == c.title ? c.title : "\(c.title) (\(c.source.title))" }
    @State private var timers = Timers.load()
    func set(_ change: (inout Timers) -> Void) {
        var t = Timers.load(); change(&t); try? t.save(); timers = t
        NotificationCenter.default.post(name: .timers, object: nil); WidgetCenter.shared.reloadTimelines(ofKind: "pomodoro")
    }
    /// A small preview of a design, with your own name, colour and icon.
    private func sample(_ look: CountLook) -> Style {
        var s = style; s.countLook = look.rawValue; return s
    }
    func apply() { style.save(); WidgetCenter.shared.reloadAllTimelines() }
    func add() {
        let p = NSOpenPanel(); p.allowedContentTypes = [.image]; p.allowsMultipleSelection = true; p.prompt = "Add"
        guard p.runModal() == .OK else { return }
        problem = ""
        let picked = p.urls.map { (url: $0, image: Photo.read($0)) }, failed = picked.filter { $0.image == nil }.count
        if failed > 0 { problem = failed == 1 ? "One photo couldn't be opened. Try a different one." : "\(failed) photos couldn't be opened. Try different ones." }
        // One photo goes straight to its crop. Several are added first, and a click on any of them crops it.
        if picked.count == 1, let image = picked[0].image { editing = Picked(photo: Photo(id: UUID().uuidString), image: image, crops: [:]) }
        else { for case let image? in picked.map(\.image) { store(Photo(id: UUID().uuidString), image, [:]) } }
    }
    func store(_ p: Photo, _ image: CGImage, _ crops: [String: Crop]) {
        do {
            try p.save(image, crops)
            if !photos.contains(p) { try Photo.save(order: photos + [p]); photos.append(p) }
        } catch { problem = "The photo couldn't be saved. Try again." }
        version += 1; WidgetCenter.shared.reloadAllTimelines()
    }
    func remove(_ p: Photo) {
        do { try Photo.save(order: photos.filter { $0 != p }); photos.removeAll { $0 == p }; try p.remove() } catch { problem = "The photo couldn't be removed. Try again." }
        WidgetCenter.shared.reloadAllTimelines()
    }
    func adjust(_ p: Photo) { if let image = Photo.read(p.original) { editing = Picked(photo: p, image: image, crops: p.crops) } }
    func findCity() {
        let text = cityText.trimmingCharacters(in: .whitespaces)
        guard !text.isEmpty else { return }
        cityNote = "Searching…"; cities = []
        Task { @MainActor in
            do { cities = try await City.search(text); cityNote = cities.isEmpty ? "No city with that name. Check the spelling." : "" }
            catch { cityNote = "The search didn't work. Check your internet connection and try again." }
        }
    }
    var body: some View {
        HStack(spacing: 0) { form; Divider(); Gallery(style, photos, version) }.frame(height: 680)
            .environment(\.colorScheme, .dark)
    }
    var form: some View {
        Form {
            Section {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Put them on your Mac").font(.headline)
                    Text("Right-click the desktop, choose Edit Widgets and search for My Widgets. For the side panel, click the date in the menu bar first.").foregroundStyle(.secondary)
                }.padding(.vertical, 2)
            }
            if #available(macOS 14.4, *) {
                Section("Volume") {
                    Toggle(isOn: $volumeMenu) { Text("App volume in the menu bar"); Text("A slider for every app that plays sound. My Widgets stays open for it.") }
                        .onChange(of: volumeMenu) { (NSApp.delegate as? Delegate)?.volumeMenu() }
                }
            }
            Section("Look") {
                LabeledContent("Blur") {
                    Slider(value: Binding { style.blur ?? 0 } set: { style.blur = $0 }, in: 0...1) { if !$0 { apply() } }.labelsHidden()
                    Text("\(Int(((style.blur ?? 0) * 100).rounded()))%").monospacedDigit().frame(width: 42, alignment: .trailing)
                }
                LabeledContent("Darkness") {
                    Slider(value: Binding { style.black } set: { style.darkness = $0 }, in: 0...1) { if !$0 { apply() } }.labelsHidden()
                    Text("\(Int(((style.black) * 100).rounded()))%").monospacedDigit().frame(width: 42, alignment: .trailing)
                }
                LabeledContent("Colour") { Paints(hex: $style.tint, none: "Clear glass") }
                Toggle("Animations", isOn: $style.motion)
            }
            Section("Photos") {
                if !photos.isEmpty {
                    ScrollView(.horizontal) {
                        HStack(spacing: 10) { ForEach(photos) { p in
                            Button { adjust(p) } label: {
                                Image(nsImage: NSImage(contentsOf: p.file(.wide)) ?? NSImage()).resizable().scaledToFill().frame(width: 94, height: 45).clipShape(RoundedRectangle(cornerRadius: 7))
                            }.buttonStyle(.plain).help("Change what part shows").accessibilityLabel("Crop photo")
                            .overlay(alignment: .topTrailing) {
                                Button { remove(p) } label: { Image(systemName: "xmark.circle.fill").symbolRenderingMode(.palette).foregroundStyle(.white, .black.opacity(0.65)).font(.system(size: 15)) }
                                    .buttonStyle(.plain).padding(3).help("Remove from the widget").accessibilityLabel("Remove photo")
                            }
                        } }.id(version)
                    }.frame(height: 49)
                }
                HStack {
                    Text(photos.isEmpty ? "No photos yet" : "Click a photo to crop it").foregroundStyle(.secondary)
                    Spacer()
                    Button("Add Photos…", action: add)
                }
                if photos.count > 1 {
                    Picker("Change photo", selection: Binding { style.photoMinutes ?? 60 } set: { style.photoMinutes = $0; apply() }) {
                        Text("Every 5 minutes").tag(5.0); Text("Every 15 minutes").tag(15.0); Text("Every hour").tag(60.0); Text("Every day").tag(1440.0)
                    }
                }
                if photos.count > 1 {
                    Picker("Animation", selection: Binding { style.photoChange.flatMap(PhotoChange.init) ?? .fade } set: { style.photoChange = $0.rawValue; apply() }) { ForEach(PhotoChange.allCases) { Text($0.name).tag($0) } }
                }
                if !problem.isEmpty { Text(problem).foregroundStyle(.red) }
            }
            Section("Calendar") {
                if ask.calendar == .fullAccess {
                    let all = calendars
                    Picker("Show events from", selection: Binding { style.nextCalendar } set: { style.nextCalendar = $0; apply() }) {
                        Text("All calendars").tag(String?.none)
                        ForEach(Array(Dictionary(grouping: all, by: \.source.sourceIdentifier)).sorted { $0.value[0].source.title < $1.value[0].source.title }, id: \.key) { Text("Account: \($0.value[0].source.title)").tag(String?.some("source:" + $0.key)) }
                        ForEach(all, id: \.calendarIdentifier) { Text(name($0)).tag(String?.some($0.calendarIdentifier)) }
                    }
                } else { Text("Allow Calendar below to see your events.").foregroundStyle(.secondary) }
                LabeledContent { Button("Add Account…") { NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.Internet-Accounts-Settings.extension")!) } } label: {
                    Text("Google Calendar"); Text("Add your Google account to this Mac and turn on Calendars. You can have more than one, and choose which to show above.")
                }
            }
            Section("Weather") {
                LabeledContent("City", value: style.city?.name ?? "Not chosen")
                HStack {
                    TextField("City name", text: $cityText, prompt: Text("Find a city")).labelsHidden().onSubmit(findCity)
                    Button("Find", action: findCity)
                }
                ForEach(cities) { c in
                    LabeledContent { Button("Use") { style.city = c; cities = []; cityText = ""; apply() } } label: { Text(c.name); Text(c.region ?? "") }
                }
                if !cityNote.isEmpty { Text(cityNote).foregroundStyle(.secondary) }
            }
            Section("Countdown") {
                TextField("Name", text: Binding { style.countName ?? "" } set: { style.countName = $0 }, prompt: Text("Birthday")).onSubmit(apply)
                if style.countDate == nil { LabeledContent("Date") { Text("New Year, until you choose").foregroundStyle(.secondary); Button("Choose…") { style.countFrom = .now; style.countDate = Calendar.current.date(byAdding: .day, value: 30, to: .now); apply() } } }
                else { DatePicker("Date", selection: Binding { style.countDate ?? .now } set: { style.countFrom = .now; style.countDate = $0; apply() }, displayedComponents: .date) }
                HStack(spacing: 2) {
                    ForEach(CountLook.allCases, id: \.self) { look in
                        let mine = (style.countLook ?? "flower") == look.rawValue
                        Button { style.countLook = look.rawValue; apply() } label: {
                            VStack(spacing: 4) {
                                CountdownView(style: sample(look), now: .now, on: false).frame(width: 164, height: 164).background(CountdownBack(style: sample(look))).clipShape(RoundedRectangle(cornerRadius: 26)).scaleEffect(0.28).frame(width: 46, height: 46)
                                    .overlay(RoundedRectangle(cornerRadius: 7.5).strokeBorder(mine ? Color.accentColor : .white.opacity(0.15), lineWidth: mine ? 2.5 : 1))
                                Text(look.name).font(.system(size: 10)).foregroundStyle(mine ? .primary : .secondary)
                            }.contentShape(Rectangle())
                        }.buttonStyle(.plain).accessibilityLabel("\(look.name) design").accessibilityAddTraits(mine ? .isSelected : [])
                    }
                }.frame(maxWidth: .infinity)
                LabeledContent("Colour") { Paints(hex: $style.countTint, none: "Same as the others") }
                LabeledContent("Icon") {
                    Menu { ForEach(countIcons, id: \.self) { i in Button { style.countIcon = i; apply() } label: { if i.isEmpty { Text("None") } else { Image(systemName: i) } } } } label: {
                        if let i = style.countIcon, !i.isEmpty { Image(systemName: i) } else { Text("None") }
                    }.fixedSize()
                }
            }
            Section("Pomodoro") {
                Stepper("Focus: \(timers.focus) minutes", value: Binding { timers.focus } set: { n in set { $0.focus = n } }, in: 5...90, step: 5)
                Stepper("Break: \(timers.rest) minutes", value: Binding { timers.rest } set: { n in set { $0.rest = n } }, in: 1...30)
                if timers.pomodoro.begun { Text("Reset the Pomodoro to change these.").foregroundStyle(.secondary) }
            }.disabled(timers.pomodoro.begun).onReceive(NotificationCenter.default.publisher(for: .timers)) { _ in timers = .load() }
            Section("Access") {
                LabeledContent("Full Disk Access, for Screen Time") {
                    if FileManager.default.isReadableFile(atPath: ScreenTime.file.path), (try? FileHandle(forReadingFrom: ScreenTime.file)) != nil { Text("Allowed") }
                    else { Button("Open Settings…") { NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_AllFiles")!) } }
                }
                LabeledContent("Calendar, for Today and Next Up") {
                    if ask.calendar == .fullAccess { Text("Allowed") } else if ask.calendar == .notDetermined { Button("Allow…") { ask.askCalendar() } } else { Text("Off in System Settings") }
                }
                Toggle(isOn: Binding { SMAppService.mainApp.status == .enabled } set: { on in
                    do { if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() } } catch { problem = "macOS didn't allow that. Try Login Items in System Settings." }
                    login.toggle()
                }) { Text("Open quietly at login"); Text("Keeps Now Playing up to date after a restart.").id(login) }
                LabeledContent("Bluetooth, for headphones") {
                    if ask.bluetooth == .allowedAlways { Text("Allowed") } else if ask.bluetooth == .notDetermined { Button("Allow…") { ask.askBluetooth() } } else { Text("Off in System Settings") }
                }
            }
        }
        .formStyle(.grouped).frame(width: 400, height: 680)
        .sheet(item: $editing) { e in PhotoEditor(image: e.image, crops: e.crops) { crops in editing = nil; if let crops { store(e.photo, e.image, crops) } } }
        .onChange(of: style.motion) { apply() }
        // The colour panel sends a colour for every move of the mouse, so wait until it rests.
        .task(id: [style.tint, style.countTint]) {
            try? await Task.sleep(for: .milliseconds(400))
            let saved = Style.load()
            if !Task.isCancelled, saved.tint != style.tint || saved.countTint != style.countTint { apply() }
        }
        .onChange(of: style.countName) { style.save() }
    }
}
/// Tells you when a phase or timer ends, also when the app is closed.
enum Bell {
    static func set(_ t: Timers) {
        let center = UNUserNotificationCenter.current(), now = Date.now
        center.removeAllPendingNotificationRequests()
        func ring(_ id: String, _ after: Double, _ title: String, _ body: String) {
            guard after > 0 else { return }
            let c = UNMutableNotificationContent(); c.title = title; c.body = body; c.sound = .default
            center.add(UNNotificationRequest(identifier: id, content: c, trigger: UNTimeIntervalNotificationTrigger(timeInterval: after, repeats: false)))
        }
        if t.pomodoro.going { for (i, p) in t.phases.enumerated() {
            let after = p.to - t.pomodoro.elapsed(now)
            if p.rest { ring("p\(i)", after, p.round == 4 ? "All four rounds done" : "Back to focus", p.round == 4 ? "Well done." : "Round \(p.round + 1) of 4 has started.") }
            else { ring("p\(i)", after, "Time for a break", "Round \(p.round) of 4 is done.") }
        } }
        if t.timer.going { ring("timer", t.timer.length - t.timer.elapsed(now), "Time's up", "Your \(length(max(1, Int(t.timer.length / 60)))) timer is done.") }
    }
}
extension Notification.Name { static let timers = Notification.Name("timers") }

@main @MainActor final class Delegate: NSObject, NSApplicationDelegate, NSWindowDelegate, UNUserNotificationCenterDelegate {
    private var window: NSWindow?, quiet = false, busy = 0, taps = 0, sound: AnyObject?
    static var volumeOn: Bool { UserDefaults.standard.object(forKey: "volumeMenu") as? Bool ?? true }
    static func main() {
        let app = NSApplication.shared, d = Delegate()
        app.delegate = d
        withExtendedLifetime(d) { app.run() }
    }
    /// A tap on a timer in a widget. No window: change it and leave.
    func application(_ a: NSApplication, open urls: [URL]) {
        quiet = true
        // Which apps use the most, and the cookie.
        for u in urls where u.scheme == "mywidgets" && ["system", "fortune", "media"].contains(u.host()) {
            if u.host() == "media" { Player.shared.press(u.lastPathComponent) }
            else if u.host() == "fortune" { var f = Fortune.load(); f.tap(.now); try? f.save(); tell("fortune") }
            else if let part = Top.Part(rawValue: u.lastPathComponent) { busy += 1; Task { let top = await Top.read(part); try? top.save(); tell("system"); busy -= 1 } }
            else { Top.clear(); tell("system") }
        }
        var t = Timers.load()
        for u in urls where u.scheme == "mywidgets" { t.apply(u, .now) }
        try? t.save()
        for kind in ["pomodoro", "timer", "stopwatch"] { WidgetCenter.shared.reloadTimelines(ofKind: kind) }
        NotificationCenter.default.post(name: .timers, object: nil)
        let leave = { self.leaveSoon() }
        // Asks once, at the first start, and waits for the answer.
        if t.pomodoro.going || t.timer.going { UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { _, _ in DispatchQueue.main.async { Bell.set(t); leave() } } }
        else { Bell.set(t); leave() }
    }
    /// Quits a little after the last tap, unless the Now Playing widget is on screen and needs following.
    private func leaveSoon() {
        taps += 1; let mine = taps
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
            guard self.window == nil, mine == self.taps else { return }
            if self.busy > 0 { return self.leaveSoon() }
            WidgetCenter.shared.getCurrentConfigurations { r in
                let playing = (try? r.get())?.contains { $0.kind == "media" } ?? false
                Task { @MainActor in
                    guard self.window == nil, mine == self.taps else { return }
                    if playing { Player.shared.start(); DispatchQueue.main.asyncAfter(deadline: .now() + 600) { if mine == self.taps { self.leaveSoon() } } } else if !Self.volumeOn { NSApp.terminate(nil) }
                }
            }
        }
    }
    /// Puts the speaker in the menu bar, or takes it away, as chosen.
    func volumeMenu() {
        guard #available(macOS 14.4, *) else { return }
        if Self.volumeOn { if sound == nil { sound = VolumeMenu { [weak self] in self?.show() } } }
        else { (sound as? VolumeMenu)?.remove(); sound = nil }
    }
    private func tell(_ kind: String) { WidgetCenter.shared.reloadTimelines(ofKind: kind); NotificationCenter.default.post(name: .timers, object: nil) }
    func applicationDidFinishLaunching(_ n: Notification) {
        // Opened by macOS at login: follow the music, without a window.
        if NSAppleEventManager.shared().currentAppleEvent?.paramDescriptor(forKeyword: keyAEPropData)?.enumCodeValue == keyAELaunchedAsLogInItem { quiet = true; leaveSoon() }
        UNUserNotificationCenter.current().delegate = self
        volumeMenu()
        // A link arrives just before or after this.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { if !self.quiet { self.show() } }
    }
    func applicationShouldHandleReopen(_ a: NSApplication, hasVisibleWindows: Bool) -> Bool { show(); return false }
    func show() {
        if window == nil {
            Photo.moveOld()
            NSApp.setActivationPolicy(.regular); menu()
            let w = NSWindow(contentRect: .zero, styleMask: [.titled, .closable, .miniaturizable], backing: .buffered, defer: false)
            w.title = "My Widgets"; w.isReleasedWhenClosed = false; w.appearance = NSAppearance(named: .darkAqua); w.delegate = self
            w.contentView = NSHostingView(rootView: Settings()); w.setContentSize(NSSize(width: 793, height: 680)); w.center()
            window = w; Player.shared.start()
            WidgetCenter.shared.reloadAllTimelines()
        }
        window?.makeKeyAndOrderFront(nil); NSApp.activate()
    }
    func windowWillClose(_ n: Notification) { WidgetCenter.shared.reloadAllTimelines(); window = nil; NSApp.setActivationPolicy(.accessory); leaveSoon() }
    func userNotificationCenter(_ c: UNUserNotificationCenter, willPresent n: UNNotification) async -> UNNotificationPresentationOptions { [.banner, .sound] }
    private func menu() {
        let bar = NSMenu()
        func add(_ title: String, _ items: [(String, Selector, String)]) {
            let m = NSMenu(title: title), i = NSMenuItem(); i.submenu = m; bar.addItem(i)
            for (t, s, k) in items { m.addItem(withTitle: t, action: s, keyEquivalent: k) }
        }
        add("My Widgets", [("Hide My Widgets", #selector(NSApplication.hide(_:)), "h"), ("Quit My Widgets", #selector(NSApplication.terminate(_:)), "q")])
        add("Edit", [("Undo", Selector(("undo:")), "z"), ("Cut", #selector(NSText.cut(_:)), "x"), ("Copy", #selector(NSText.copy(_:)), "c"), ("Paste", #selector(NSText.paste(_:)), "v"), ("Select All", #selector(NSText.selectAll(_:)), "a")])
        add("Window", [("Close", #selector(NSWindow.performClose(_:)), "w"), ("Minimise", #selector(NSWindow.performMiniaturize(_:)), "m")])
        NSApp.mainMenu = bar
    }
}

/// Ready-made colours in a row, no colour at the front, and any other at the end.
struct Paints: View {
    @Binding var hex: String?
    let none: String
    var body: some View {
        HStack(spacing: 5) {
            dot(nil, none) { ZStack { Circle().fill(.gray.opacity(0.25)); Image(systemName: "circle.slash").font(.system(size: 10)).foregroundStyle(.secondary) } }
            ForEach(paints, id: \.hex) { p in dot(p.hex, p.name) { Circle().fill(Color(hex: p.hex) ?? .gray) } }
            ColorPicker("Another colour", selection: Binding { Color(hex: hex) ?? .gray } set: { hex = $0.hex }, supportsOpacity: false).labelsHidden().scaleEffect(0.75).frame(width: 30).help("Another colour")
        }
    }
    private func dot<V: View>(_ value: String?, _ name: String, @ViewBuilder _ look: () -> V) -> some View {
        Button { hex = value } label: {
            look().frame(width: 15, height: 15).overlay(Circle().strokeBorder(.white.opacity(0.2), lineWidth: 0.5)).padding(2).overlay(Circle().strokeBorder(hex == value ? Color.accentColor : .clear, lineWidth: 2))
        }.buttonStyle(.plain).help(name).accessibilityLabel(name).accessibilityAddTraits(hex == value ? .isSelected : [])
    }
}

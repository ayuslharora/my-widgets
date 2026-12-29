import AppKit
import CoreAudio
import SwiftUI

/// macOS asks before an app may hear other apps. Without the yes, a tap gets silence, which would mute the app.
private enum Hearing {
    private static let tcc = dlopen("/System/Library/PrivateFrameworks/TCC.framework/Versions/A/TCC", RTLD_NOW)
    /// 0 allowed, 1 refused, 2 not asked yet.
    static func state() -> Int {
        typealias Check = @convention(c) (CFString, CFDictionary?) -> Int
        guard let f = dlsym(tcc, "TCCAccessPreflight") else { return 2 }
        return unsafeBitCast(f, to: Check.self)("kTCCServiceAudioCapture" as CFString, nil)
    }
    static func ask(_ done: @escaping @Sendable () -> Void) {
        typealias Ask = @convention(c) (CFString, CFDictionary?, @escaping @convention(block) (Bool) -> Void) -> Void
        guard let f = dlsym(tcc, "TCCAccessRequest") else { return }
        unsafeBitCast(f, to: Ask.self)("kTCCServiceAudioCapture" as CFString, nil) { _ in done() }
    }
}

private func address(_ selector: AudioObjectPropertySelector) -> AudioObjectPropertyAddress {
    AudioObjectPropertyAddress(mSelector: selector, mScope: kAudioObjectPropertyScopeGlobal, mElement: kAudioObjectPropertyElementMain)
}
private func read<T>(_ id: AudioObjectID, _ selector: AudioObjectPropertySelector, _ start: T) -> T {
    var a = address(selector), value = start, size = UInt32(MemoryLayout<T>.size)
    _ = withUnsafeMutablePointer(to: &value) { AudioObjectGetPropertyData(id, &a, 0, nil, &size, $0) }
    return value
}
private func processes() -> [AudioObjectID] {
    var a = address(kAudioHardwarePropertyProcessObjectList), size: UInt32 = 0
    let system = AudioObjectID(kAudioObjectSystemObject)
    guard AudioObjectGetPropertyDataSize(system, &a, 0, nil, &size) == noErr else { return [] }
    var ids = [AudioObjectID](repeating: 0, count: Int(size) / MemoryLayout<AudioObjectID>.size)
    guard AudioObjectGetPropertyData(system, &a, 0, nil, &size, &ids) == noErr else { return [] }
    return Array(ids.prefix(Int(size) / MemoryLayout<AudioObjectID>.size))
}
private func output() -> String? {
    let device = read(AudioObjectID(kAudioObjectSystemObject), kAudioHardwarePropertyDefaultOutputDevice, AudioObjectID(0))
    return read(device, kAudioDevicePropertyDeviceUID, Unmanaged<CFString>?.none)?.takeRetainedValue() as String?
}

/// The app a program belongs to: a browser's helper counts as the browser.
private func owner(_ pid: pid_t) -> (id: String, name: String, icon: NSImage)? {
    typealias Responsible = @convention(c) (pid_t) -> pid_t
    let responsible = dlsym(UnsafeMutableRawPointer(bitPattern: -2), "responsibility_get_pid_responsible_for_pid")
        .map { unsafeBitCast($0, to: Responsible.self)(pid) } ?? pid
    var app = NSRunningApplication(processIdentifier: responsible)
    if app?.bundleIdentifier == nil || app?.activationPolicy == .prohibited {
        var path = [CChar](repeating: 0, count: 4096)
        if proc_pidpath(pid, &path, UInt32(path.count)) > 0, let outer = outerApp(String(cString: path)) {
            app = NSWorkspace.shared.runningApplications.first { $0.bundleURL?.path == outer }
        }
    }
    guard let app, let id = app.bundleIdentifier, app.activationPolicy != .prohibited else { return nil }
    return (id, app.localizedName ?? id, app.icon ?? NSImage())
}

/// One app's sound, taken off the speakers and played again at a new volume.
@available(macOS 14.4, *)
private final class Tap {
    private final class Gain: @unchecked Sendable { var value: Float = 1 }
    private let gain = Gain()
    private var tap = AudioObjectID(0), device = AudioObjectID(0), proc: AudioDeviceIOProcID?
    let objects: Set<AudioObjectID>, speakers: String
    var volume: Float { get { gain.value } set { gain.value = newValue } }

    init?(_ objects: Set<AudioObjectID>, to speakers: String, volume: Float) {
        self.objects = objects; self.speakers = speakers; gain.value = volume
        let d = CATapDescription(stereoMixdownOfProcesses: objects.sorted())
        d.isPrivate = true; d.muteBehavior = .mutedWhenTapped
        guard AudioHardwareCreateProcessTap(d, &tap) == noErr else { return nil }
        let about: [String: Any] = [
            kAudioAggregateDeviceNameKey: "My Widgets volume", kAudioAggregateDeviceUIDKey: UUID().uuidString,
            kAudioAggregateDeviceMainSubDeviceKey: speakers, kAudioAggregateDeviceIsPrivateKey: true,
            kAudioAggregateDeviceTapAutoStartKey: true,
            kAudioAggregateDeviceSubDeviceListKey: [[kAudioSubDeviceUIDKey: speakers]],
            kAudioAggregateDeviceTapListKey: [[kAudioSubTapUIDKey: d.uuid.uuidString, kAudioSubTapDriftCompensationKey: true]]]
        let level = gain
        guard AudioHardwareCreateAggregateDevice(about as CFDictionary, &device) == noErr,
              AudioDeviceCreateIOProcIDWithBlock(&proc, device, nil, { _, input, _, out, _ in
                  let outs = UnsafeMutableAudioBufferListPointer(out)
                  for b in outs { if let p = b.mData { memset(p, 0, Int(b.mDataByteSize)) } }
                  // The tap comes after any microphone of the output device, so it is the last one.
                  guard let i = UnsafeMutableAudioBufferListPointer(UnsafeMutablePointer(mutating: input)).last, let o = outs.first,
                        let from = i.mData, let to = o.mData, i.mNumberChannels > 0, o.mNumberChannels > 0 else { return }
                  let ic = Int(i.mNumberChannels), oc = Int(o.mNumberChannels)
                  mix(from.assumingMemoryBound(to: Float.self), ic, Int(i.mDataByteSize) / 4 / ic, to.assumingMemoryBound(to: Float.self), oc, Int(o.mDataByteSize) / 4 / oc, level.value)
              }) == noErr,
              AudioDeviceStart(device, proc) == noErr
        else { return nil }          // deinit puts the app's sound back
    }
    deinit {
        if let proc { AudioDeviceStop(device, proc); AudioDeviceDestroyIOProcID(device, proc) }
        if device != 0 { AudioHardwareDestroyAggregateDevice(device) }
        if tap != 0 { AudioHardwareDestroyProcessTap(tap) }
    }
}

struct Sounding: Identifiable { let id, name: String, icon: NSImage }

@available(macOS 14.4, *)
@MainActor final class Mixer: ObservableObject {
    @Published private(set) var apps: [Sounding] = []
    @Published private(set) var levels: [String: Level]
    @Published private(set) var hearing = Hearing.state()
    @Published private(set) var failed = false
    private var taps: [String: Tap] = [:], objects: [String: Set<AudioObjectID>] = [:]
    private var listener: AudioObjectPropertyListenerBlock?
    private let watched = [kAudioHardwarePropertyProcessObjectList, kAudioHardwarePropertyDefaultOutputDevice]

    init() {
        levels = UserDefaults.standard.data(forKey: "volumes").flatMap { try? JSONDecoder().decode([String: Level].self, from: $0) } ?? [:]
        let heard: AudioObjectPropertyListenerBlock = { [weak self] _, _ in Task { @MainActor in self?.refresh() } }
        for s in watched { var a = address(s); AudioObjectAddPropertyListenerBlock(AudioObjectID(kAudioObjectSystemObject), &a, .main, heard) }
        listener = heard
        refresh()
    }
    /// Gives every app its own sound back.
    func stop() {
        if let listener { for s in watched { var a = address(s); AudioObjectRemovePropertyListenerBlock(AudioObjectID(kAudioObjectSystemObject), &a, .main, listener) } }
        listener = nil; taps = [:]
    }
    func refresh() {
        hearing = Hearing.state()
        var found: [String: Set<AudioObjectID>] = [:], shown: [String: Sounding] = [:], known: [String: Sounding] = [:]
        for object in processes() {
            let pid = read(object, kAudioProcessPropertyPID, pid_t(0))
            guard pid > 0, pid != getpid(), let app = owner(pid) else { continue }
            found[app.id, default: []].insert(object)
            let row = Sounding(id: app.id, name: app.name, icon: app.icon)
            known[app.id] = row
            if read(object, kAudioProcessPropertyIsRunningOutput, UInt32(0)) != 0 { shown[app.id] = row }
        }
        // An app you turned down stays in the list while it is quiet, so you can turn it up again.
        for (id, row) in known where levels[id]?.untouched == false { shown[id] = row }
        objects = found
        apps = shown.values.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        for id in Set(found.keys).union(taps.keys) { apply(id) }
    }
    private func apply(_ id: String) {
        let level = levels[id] ?? Level()
        guard listener != nil, hearing == 0, !level.untouched, let found = objects[id], let speakers = output() else { taps[id] = nil; return }
        if let tap = taps[id], tap.objects == found, tap.speakers == speakers { tap.volume = level.gain; return }
        taps[id] = nil
        taps[id] = Tap(found, to: speakers, volume: level.gain)
        failed = taps[id] == nil
    }
    func set(_ id: String, _ change: (inout Level) -> Void) {
        var level = levels[id] ?? Level(); change(&level); levels[id] = level
        UserDefaults.standard.set(try? JSONEncoder().encode(levels), forKey: "volumes")
        apply(id)
    }
    func allow() {
        if hearing == 1 { NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture")!) }
        else { Hearing.ask { Task { @MainActor in self.refresh() } } }
    }
}

@available(macOS 14.4, *)
private struct MixerView: View {
    @ObservedObject var mixer: Mixer
    let open: () -> Void, resized: (CGSize) -> Void
    private let second = Timer.publish(every: 1, on: .main, in: .common).autoconnect()
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Volume").font(.system(size: 13, weight: .bold))
            Divider()
            if mixer.hearing != 0 {
                Text(mixer.hearing == 1 ? "My Widgets isn't allowed to hear other apps. Turn it on under System Audio Recording Only." : "To change an app's volume, My Widgets needs to hear it. Nothing is recorded or saved.")
                    .font(.system(size: 12)).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                Button(mixer.hearing == 1 ? "Open Settings…" : "Allow…") { mixer.allow() }
            }
            if mixer.apps.isEmpty { Text("Nothing is playing sound.").foregroundStyle(.secondary) }
            ForEach(mixer.apps) { app in row(app, mixer.levels[app.id] ?? Level()) }
            if mixer.failed { Text("That app's volume couldn't be changed.").font(.system(size: 12)).foregroundStyle(.red) }
            Divider()
            Button(action: open) { Text("Open My Widgets…").frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle()) }.buttonStyle(.plain).focusable(false)
        }
        .font(.system(size: 13)).padding(14).frame(width: 300).fixedSize(horizontal: false, vertical: true)
        .onGeometryChange(for: CGSize.self) { $0.size } action: { resized($0) }
        .onReceive(second) { _ in mixer.refresh() }
    }
    private func row(_ app: Sounding, _ level: Level) -> some View {
        VolumeRow(name: app.name, icon: app.icon, level: level) { change in mixer.set(app.id, change) }.disabled(mixer.hearing != 0)
    }
}

/// One app: its icon to mute, and its slider.
private struct VolumeRow: View {
    let name: String, icon: NSImage, level: Level
    let set: ((inout Level) -> Void) -> Void
    var body: some View {
        HStack(spacing: 8) {
            Button { set { $0.muted.toggle() } } label: {
                Image(nsImage: icon).resizable().frame(width: 26, height: 26).opacity(level.muted ? 0.35 : 1)
                    .overlay(alignment: .bottomTrailing) { if level.muted { Image(systemName: "speaker.slash.fill").font(.system(size: 11)) } }
            }.buttonStyle(.plain).focusable(false).help(level.muted ? "Unmute \(name)" : "Mute \(name)").accessibilityLabel(level.muted ? "Unmute \(name)" : "Mute \(name)")
            VStack(alignment: .leading, spacing: 0) {
                Text(name).font(.callout).lineLimit(1)
                Slider(value: Binding { Double(level.value) } set: { v in set { $0.value = Float(v); $0.muted = false } }, in: 0...1)
                    .controlSize(.small).accessibilityLabel("\(name) volume")
            }
            Text(level.muted ? "Muted" : "\(Int((level.value * 100).rounded()))%").font(.callout).monospacedDigit().foregroundStyle(.secondary).frame(width: 44, alignment: .trailing)
        }
    }
}

/// The menu as it looks, with made-up levels, for the gallery in the window. It changes no sound.
struct VolumePreview: View {
    @AppStorage("volumeMenu") private var on = true
    @State private var levels = [Level(value: 0.45), Level(), Level(value: 0.7, muted: true)]
    private let apps: [(name: String, icon: NSImage)] = [("Music", "com.apple.Music"), ("Safari", "com.apple.Safari"), ("FaceTime", "com.apple.FaceTime")].map { name, id in
        (name, NSWorkspace.shared.urlForApplication(withBundleIdentifier: id).map { NSWorkspace.shared.icon(forFile: $0.path) } ?? NSImage())
    }
    var body: some View {
        VStack(spacing: 7) {
            VStack(alignment: .leading, spacing: 10) {
                HStack { Text("Volume").fontWeight(.bold); Spacer(); Image(systemName: "speaker.wave.2.fill") }
                Divider()
                ForEach(apps.indices, id: \.self) { i in VolumeRow(name: apps[i].name, icon: apps[i].icon, level: levels[i]) { $0(&levels[i]) } }
                Divider()
                Text("Open My Widgets…")
            }
            .font(.system(size: 13)).foregroundStyle(.white).padding(14).frame(width: 300)
            .background(Color(white: 0.13).opacity(0.92), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(.white.opacity(0.18)))
            .shadow(color: .black.opacity(0.25), radius: 10, y: 5)
            .opacity(on ? 1 : 0.4)
            Toggle("Show in the menu bar", isOn: $on).toggleStyle(.switch).controlSize(.small)
                .onChange(of: on) { (NSApp.delegate as? Delegate)?.volumeMenu() }
            Text("Volume menu").font(.system(size: 11, weight: .medium))
        }
        .foregroundStyle(.white).shadow(color: .black.opacity(0.3), radius: 2)
    }
}

/// A panel like the ones of the menu bar's own items. It may show over a full-screen app, and never takes you out of it.
private final class Panel: NSPanel {
    var escape: () -> Void = {}
    override var canBecomeKey: Bool { true }
    override func cancelOperation(_ sender: Any?) { escape() }
}

/// The speaker in the menu bar and the sliders under it.
@available(macOS 14.4, *)
@MainActor final class VolumeMenu: NSObject {
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private let mixer = Mixer()
    private var panel: Panel?, monitors: [Any] = [], moved: NSObjectProtocol?
    private let open: () -> Void
    init(open: @escaping () -> Void) {
        self.open = open
        super.init()
        item.button?.image = NSImage(systemSymbolName: "speaker.wave.2.fill", accessibilityDescription: "App volume")
        item.button?.target = self; item.button?.action = #selector(toggle)
    }
    @objc private func toggle() {
        if panel != nil { return close() }
        guard let button = item.button, let icon = button.window?.frame, let screen = button.window?.screen ?? NSScreen.main else { return }
        mixer.refresh()
        let p = Panel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        p.level = .popUpMenu; p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
        p.isOpaque = false; p.backgroundColor = .clear; p.hasShadow = true; p.isReleasedWhenClosed = false
        p.escape = { [weak self] in self?.close() }
        // Made anew each time, so nothing runs while it is closed.
        let host = NSHostingView(rootView: MixerView(mixer: mixer, open: { [weak self] in self?.close(); self?.open() },
                                                     resized: { [weak p] size in p?.setFrame(panelFrame(under: icon, size, screen.frame), display: true); p?.invalidateShadow() }))
        host.sizingOptions = []
        let size = NSHostingController(rootView: host.rootView).sizeThatFits(in: CGSize(width: 300, height: 2000))
        let back: NSView
        if #available(macOS 26, *) {
            let glass = NSGlassEffectView(); glass.cornerRadius = 16; glass.contentView = host; back = glass
        } else {
            let blur = NSVisualEffectView(); blur.material = .menu; blur.state = .active
            host.autoresizingMask = [.width, .height]; blur.addSubview(host); back = blur
        }
        // Cut to the rounded shape, so the window's shadow and edge follow the corners instead of a square.
        let round = NSView(); round.wantsLayer = true
        round.layer?.cornerRadius = 16; round.layer?.cornerCurve = .continuous; round.layer?.masksToBounds = true
        back.autoresizingMask = [.width, .height]; round.addSubview(back); p.contentView = round
        p.setFrame(panelFrame(under: icon, size, screen.frame), display: true)
        panel = p
        p.makeKeyAndOrderFront(nil); p.invalidateShadow()
        // A click anywhere else, or a swipe to another desktop, puts it away.
        let clicks: NSEvent.EventTypeMask = [.leftMouseDown, .rightMouseDown]
        monitors = [NSEvent.addGlobalMonitorForEvents(matching: clicks) { [weak self] _ in Task { @MainActor in self?.close() } },
                    NSEvent.addLocalMonitorForEvents(matching: clicks) { [weak self] e in
                        if let self, e.window !== self.panel, e.window !== self.item.button?.window { self.close() }
                        return e
                    }].compactMap { $0 }
        moved = NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.activeSpaceDidChangeNotification, object: nil, queue: .main) { [weak self] _ in MainActor.assumeIsolated { self?.close() } }
        DispatchQueue.main.async { button.highlight(true) }
    }
    private func close() {
        monitors.forEach(NSEvent.removeMonitor); monitors = []
        if let moved { NSWorkspace.shared.notificationCenter.removeObserver(moved) }
        moved = nil; panel?.orderOut(nil); panel?.contentView = nil; panel = nil
        item.button?.highlight(false)
    }
    func remove() { close(); mixer.stop(); NSStatusBar.system.removeStatusItem(item) }
}

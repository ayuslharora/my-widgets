import AppKit
import CoreAudio
import WidgetKit

/// Follows what is playing, finds its cover, and passes on the widget's buttons.
@MainActor final class Player {
    static let shared = Player()
    private var task: Process?, rest = Data(), now: Media?, looking: Task<Void, Never>?, clock: Timer?
    private let remote = dlopen("/System/Library/PrivateFrameworks/MediaRemote.framework/MediaRemote", RTLD_NOW)

    func start() {
        guard task == nil, let script = Bundle.main.url(forResource: "playing", withExtension: "js") else { return }
        let p = Process(), out = Pipe()
        p.executableURL = URL(fileURLWithPath: "/usr/bin/osascript"); p.arguments = ["-l", "JavaScript", script.path]
        p.standardOutput = out; p.standardError = FileHandle.nullDevice; p.standardInput = FileHandle.nullDevice
        out.fileHandleForReading.readabilityHandler = { h in let d = h.availableData; if d.isEmpty { h.readabilityHandler = nil } else { Task { @MainActor in self.heard(d) } } }
        p.terminationHandler = { _ in Task { @MainActor in self.task = nil } }
        if (try? p.run()) != nil { task = p }
        if clock == nil { clock = .scheduledTimer(withTimeInterval: 45, repeats: true) { _ in Task { @MainActor in await self.lookAround() } }; clock?.tolerance = 10 }
    }
    private func heard(_ d: Data) {
        rest.append(d)
        while let end = rest.firstIndex(of: 10) {
            let line = rest[rest.startIndex..<end]; rest = Data(rest[rest.index(after: end)...])
            struct Line: Decodable { var title, artist, album, app: String?, rate, duration, elapsed, stamp: Double? }
            guard let l = try? JSONDecoder().decode(Line.self, from: line) else { continue }
            var m = Media(title: l.title ?? "", artist: l.artist ?? "", album: l.album ?? "", app: l.app ?? "", rate: l.rate ?? 0, duration: l.duration ?? 0, elapsed: l.elapsed ?? 0, stamp: l.stamp ?? 0)
            // A browser sends the new title first and its album a moment later, so a new album means looking again.
            let same = now?.title == m.title && now?.artist == m.artist && now?.album == m.album && now?.app == m.app
            if same { m.cover = now?.cover; m.video = now?.video }
            m.others = now?.others
            // Some players report their position all the time. Only a jump is news.
            if same, let was = now, was.rate == m.rate, was.duration == m.duration, abs(was.at(.now) - m.at(.now)) < 2 { continue }
            show(m)
            if !same { looking?.cancel(); if !m.title.isEmpty { looking = Task { await find(m) } } }
        }
    }
    private func show(_ m: Media) {
        now = m
        try? FileManager.default.createDirectory(at: settings, withIntermediateDirectories: true)
        try? JSONEncoder().encode(m).write(to: Media.file, options: .atomic)
        WidgetCenter.shared.reloadTimelines(ofKind: "media"); NotificationCenter.default.post(name: .timers, object: nil)
    }

    // MARK: Covers

    private static let browsers = ["com.brave.Browser", "com.google.Chrome", "com.microsoft.edgemac", "com.vivaldi.Vivaldi", "company.thebrowser.Browser", "org.chromium.Chromium", "com.apple.Safari"]
    private func find(_ m: Media) async {
        var data: Data?, film = false
        // A web player can name itself a moment before its tab gets its title, so it is tried again.
        for wait in [0.3, 2.5, 8] where data == nil {
            try? await Task.sleep(for: .seconds(wait)); if Task.isCancelled { return }
            if m.app == "com.apple.Music" { data = ask("tell application id \"com.apple.Music\" to get raw data of artwork 1 of current track")?.data }
            else if m.app == "com.spotify.client", let link = ask("tell application id \"com.spotify.client\" to get artwork url of current track")?.stringValue, let u = URL(string: link), u.scheme == "https", u.host()?.hasSuffix(".scdn.co") == true { data = await get(u) }
            else if Self.browsers.contains(m.app), !m.album.isEmpty { data = await catalogue(m) }
            else if Self.browsers.contains(m.app), let tab = tabs(m.app).first(where: { $0.name.localizedCaseInsensitiveContains(m.title) }) {
                film = true; let id = tab.id
                for size in ["maxresdefault", "hqdefault"] where data == nil { data = await get(URL(string: "https://i.ytimg.com/vi/\(id)/\(size).jpg")!) }
            } else if m.app != "com.spotify.client", !Self.browsers.contains(m.app) { return }
        }
        // The cover first, then the slower list of other videos.
        defer { if !Task.isCancelled { Task { await self.lookAround() } } }
        guard !Task.isCancelled, let data, let cover = Self.cut(data, film ? 16.0 / 9 : 1), now?.title == m.title, now?.album == m.album, now?.app == m.app else { return }
        let name = UUID().uuidString + ".jpg", old = (try? FileManager.default.contentsOfDirectory(atPath: Media.covers.path)) ?? []
        try? FileManager.default.createDirectory(at: Media.covers, withIntermediateDirectories: true)
        guard (try? cover.write(to: Media.covers.appendingPathComponent(name))) != nil else { return }
        for f in old where f != now?.cover && !f.hasPrefix("tab-") { try? FileManager.default.removeItem(at: Media.covers.appendingPathComponent(f)) }
        if var n = now { n.cover = name; n.video = film; show(n) }
    }
    /// Music in a browser, such as Spotify's website, comes with its album's name but no picture. Apple's public catalogue has the picture.
    private func catalogue(_ m: Media) async -> Data? {
        struct Found: Decodable { struct Song: Decodable { let trackName, artistName, collectionName, artworkUrl100: String? }; let results: [Song] }
        func plain(_ s: String) -> String { s.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil).filter { $0.isLetter || $0.isNumber } }
        // "Song - Remastered 2011" and "Song (feat. Someone)" are called "Song" elsewhere.
        let name = m.title.replacing(#/ - .*$| [(\[].*$/#, with: ""), by = m.artist.components(separatedBy: ",")[0], album = plain(m.album)
        var u = URLComponents(string: "https://itunes.apple.com/search")!
        u.queryItems = [.init(name: "term", value: "\(name) \(by)"), .init(name: "entity", value: "song"), .init(name: "limit", value: "25")]
        guard !plain(name).isEmpty, !plain(by).isEmpty, let link = u.url, let d = await get(link), let all = try? JSONDecoder().decode(Found.self, from: d).results else { return nil }
        let same = all.filter { plain($0.artistName ?? "").contains(plain(by)) && plain($0.trackName ?? "").hasPrefix(plain(name)) }
        guard let best = same.first(where: { plain($0.collectionName ?? "") == album }) ?? same.first(where: { plain($0.collectionName ?? "").hasPrefix(album) }) ?? same.first,
              let art = best.artworkUrl100.flatMap({ URL(string: $0.replacingOccurrences(of: "100x100", with: "600x600")) }), art.scheme == "https", art.host()?.hasSuffix(".mzstatic.com") == true else { return nil }
        return await get(art)
    }
    /// The YouTube videos open in the browser's tabs.
    private func tabs(_ app: String) -> [Media.Tab] {
        let word = app == "com.apple.Safari" ? "name" : "title"
        guard Self.browsers.contains(app), NSRunningApplication.runningApplications(withBundleIdentifier: app).first != nil,
              let all = ask("tell application id \"\(app)\" to get {URL, \(word)} of tabs of windows"), all.numberOfItems == 2, let links = all.atIndex(1), let names = all.atIndex(2), links.numberOfItems > 0 else { return [] }
        var found: [Media.Tab] = []
        for w in 1...links.numberOfItems {
            guard let l = links.atIndex(w), let n = names.atIndex(w), l.numberOfItems > 0 else { continue }
            for t in 1...l.numberOfItems {
                guard let link = l.atIndex(t)?.stringValue, let id = Self.video(link), !found.contains(where: { $0.id == id }) else { continue }
                // "(3) A video - YouTube" becomes "A video".
                let name = (n.atIndex(t)?.stringValue ?? "").replacing(#/^\(\d+\+?\) /#, with: "").replacing(#/ - YouTube$/#, with: "")
                found.append(.init(id: id, name: name))
            }
        }
        return found
    }
    private static func video(_ link: String) -> String? {
        guard let u = URLComponents(string: link), let host = u.host, host == "youtube.com" || host.hasSuffix(".youtube.com") else { return nil }
        let id = u.path.hasPrefix("/shorts/") ? String(u.path.dropFirst(8)) : u.path == "/watch" ? u.queryItems?.first { $0.name == "v" }?.value ?? "" : ""
        return plain(id) ? id : nil
    }
    private static func plain(_ id: String) -> Bool { id.wholeMatch(of: #/[A-Za-z0-9_-]{11}/#) != nil }
    /// Keeps the list of other videos right, with a small picture for each.
    private func lookAround() async {
        guard let m = now, Self.browsers.contains(m.app) else { if var n = now, n.others != nil { n.others = nil; show(n) }; return }
        let others = Array(tabs(m.app).filter { !$0.name.localizedCaseInsensitiveContains(m.title) }.prefix(4))
        guard others != now?.others ?? [] else { return }
        try? FileManager.default.createDirectory(at: Media.covers, withIntermediateDirectories: true)
        for f in (try? FileManager.default.contentsOfDirectory(atPath: Media.covers.path)) ?? [] where f.hasPrefix("tab-") && !others.contains(where: { f == "tab-\($0.id).jpg" }) { try? FileManager.default.removeItem(at: Media.covers.appendingPathComponent(f)) }
        for t in others {
            let at = Media.covers.appendingPathComponent("tab-\(t.id).jpg")
            if !FileManager.default.fileExists(atPath: at.path), let d = await get(URL(string: "https://i.ytimg.com/vi/\(t.id)/mqdefault.jpg")!) { try? Self.cut(d, 16.0 / 9, 160)?.write(to: at) }
        }
        if var n = now { n.others = others; show(n) }
    }
    private func go(_ id: String) {
        guard Self.plain(id), let app = (now ?? Media.load())?.app, Self.browsers.contains(app) else { return }
        let pick = app == "com.apple.Safari" ? "set current tab of w to tab i of w" : "set active tab index of w to i"
        _ = ask("""
        tell application id "\(app)"
            repeat with w in windows
                repeat with i from 1 to count of tabs of w
                    if URL of tab i of w contains "\(id)" then
                        \(pick)
                        set index of w to 1
                        activate
                        return
                    end if
                end repeat
            end repeat
        end tell
        """)
    }
    /// macOS asks you once for each app before this works.
    private func ask(_ script: String) -> NSAppleEventDescriptor? { var e: NSDictionary?; let r = NSAppleScript(source: script)?.executeAndReturnError(&e); return e == nil ? r : nil }
    private func get(_ u: URL) async -> Data? {
        guard let (d, r) = try? await URLSession.shared.data(from: u), (r as? HTTPURLResponse)?.statusCode == 200, d.count < 8_000_000 else { return nil }
        return d
    }
    /// The middle of the picture, small enough for a widget.
    private static func cut(_ d: Data, _ shape: Double, _ most: Int = 480) -> Data? {
        guard let cg = NSImage(data: d)?.cgImage(forProposedRect: nil, context: nil, hints: nil) else { return nil }
        let w = min(Double(cg.width), Double(cg.height) * shape), h = w / shape, small = min(1, Double(most) / w), nw = Int(w * small), nh = Int(h * small)
        guard nw > 0, nh > 0, let cut = cg.cropping(to: CGRect(x: (Double(cg.width) - w) / 2, y: (Double(cg.height) - h) / 2, width: w, height: h)),
              let c = CGContext(data: nil, width: nw, height: nh, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return nil }
        c.interpolationQuality = .high; c.draw(cut, in: CGRect(x: 0, y: 0, width: nw, height: nh))
        return c.makeImage().flatMap { NSBitmapImageRep(cgImage: $0).representation(using: .jpeg, properties: [.compressionFactor: 0.85]) }
    }

    // MARK: Buttons

    func press(_ what: String) {
        start()
        let m = now ?? Media.load()
        switch what {
        case "toggle":
            send(2)
            // Shown at once. The real answer follows within a second.
            if var n = m { n.elapsed = n.at(.now); n.stamp = Date.now.timeIntervalSince1970; n.rate = n.playing ? 0 : 1; show(n) }
        case "next": send(4)
        case "previous": send(5)
        case "back": if let m { seek(max(m.at(.now) - 15, 0)) }
        case "forward": if let m { seek(min(m.at(.now) + 15, max(m.duration - 1, 0))) }
        case "louder": volume(0.0625)
        case "quieter": volume(-0.0625)
        case let t where t.hasPrefix("tab-"): go(String(t.dropFirst(4)))
        case "open": if let app = m?.app, let at = NSWorkspace.shared.urlForApplication(withBundleIdentifier: app) { NSWorkspace.shared.openApplication(at: at, configuration: .init()) }
        default: if what.hasPrefix("seek-"), let p = Double(what.dropFirst(5)), (0...100).contains(p), let m, m.duration > 0 { seek(m.duration * p / 100) }
        }
    }
    private func send(_ command: UInt32) {
        guard let f = dlsym(remote, "MRMediaRemoteSendCommand") else { return }
        _ = unsafeBitCast(f, to: (@convention(c) (UInt32, CFDictionary?) -> Bool).self)(command, nil)
    }
    private func seek(_ to: Double) {
        guard let f = dlsym(remote, "MRMediaRemoteSetElapsedTime") else { return }
        unsafeBitCast(f, to: (@convention(c) (Double) -> Void).self)(to)
        if var n = now ?? Media.load() { n.elapsed = to; n.stamp = Date.now.timeIntervalSince1970; show(n) }
    }
    private func volume(_ by: Float32) {
        var device = AudioDeviceID(0), size = UInt32(MemoryLayout<AudioDeviceID>.size)
        var which = AudioObjectPropertyAddress(mSelector: kAudioHardwarePropertyDefaultOutputDevice, mScope: kAudioObjectPropertyScopeGlobal, mElement: kAudioObjectPropertyElementMain)
        guard AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &which, 0, nil, &size, &device) == noErr else { return }
        // The one volume of all channels together: 'vmvc'.
        var main = AudioObjectPropertyAddress(mSelector: 0x766D_7663, mScope: kAudioDevicePropertyScopeOutput, mElement: kAudioObjectPropertyElementMain), v: Float32 = 0
        size = UInt32(MemoryLayout<Float32>.size)
        guard AudioObjectGetPropertyData(device, &main, 0, nil, &size, &v) == noErr else { return }
        v = min(max(v + by, 0), 1); AudioObjectSetPropertyData(device, &main, 0, nil, size, &v)
    }
}

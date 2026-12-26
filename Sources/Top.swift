import AppKit
import Foundation
import IOKit

/// The apps that use the most of something. Only the app can look at other apps, so it saves the answer for the widget.
struct Top: Codable, Equatable {
    enum Part: String, Codable { case cpu, gpu, ram }
    struct App: Codable, Equatable { let name, path: String, amount: Double }   // ram in GB, the others in % of the whole Mac
    var part: Part, at: Date, apps: [App]
    static let file = settings.appendingPathComponent("top.json")
    /// After a few minutes it is old news, and the tubes come back.
    static func load(_ now: Date = .now) -> Top? {
        guard let t = try? JSONDecoder().decode(Top.self, from: Data(contentsOf: file)), now.timeIntervalSince(t.at) < 180 else { return nil }
        return t
    }
    func save() throws {
        try FileManager.default.createDirectory(at: settings, withIntermediateDirectories: true)
        try JSONEncoder().encode(self).write(to: Self.file, options: .atomic)
    }
    static func clear() { try? FileManager.default.removeItem(at: file) }

    static func read(_ part: Part) async -> Top {
        var use: [pid_t: Double]
        switch part {
        case .ram: use = usage().mapValues { $0.memory / 1_073_741_824 }
        case .cpu, .gpu:
            func now() -> [pid_t: Double] { part == .cpu ? usage().mapValues(\.seconds) : graphics() }
            let a = now(), start = Date.now
            try? await Task.sleep(for: .seconds(1))
            let b = now(), wide = Date.now.timeIntervalSince(start) * (part == .cpu ? Double(ProcessInfo.processInfo.activeProcessorCount) : 1)
            use = b.reduce(into: [:]) { out, x in if let was = a[x.key], x.value > was { out[x.key] = (x.value - was) / wide * 100 } }
        }
        // A browser is dozens of processes, so they are added up under the app they belong to.
        var apps: [String: Double] = [:]
        for (pid, n) in use { if let p = owner(pid) { apps[p, default: 0] += n } }
        let least = part == .ram ? 0.05 : 0.1
        return Top(part: part, at: .now, apps: apps.filter { $0.value >= least }.sorted { $0.value > $1.value }.prefix(4).map { App(name: ($0.key as NSString).lastPathComponent.replacingOccurrences(of: ".app", with: ""), path: $0.key, amount: $0.value) })
    }
    private static func owner(_ pid: pid_t) -> String? {
        var buffer = [CChar](repeating: 0, count: 4096)
        guard proc_pidpath(pid, &buffer, 4096) > 0 else { return nil }
        let path = String(cString: buffer), parts = path.components(separatedBy: "/")
        if let i = parts.firstIndex(where: { $0.hasSuffix(".app") }) { return parts[0...i].joined(separator: "/") }
        return path
    }
    private static let tick: Double = { var t = mach_timebase_info_data_t(); mach_timebase_info(&t); return Double(t.numer) / Double(t.denom) / 1e9 }()
    private static func usage() -> [pid_t: (seconds: Double, memory: Double)] {
        var pids = [pid_t](repeating: 0, count: 8192)
        let n = Int(proc_listallpids(&pids, Int32(pids.count * MemoryLayout<pid_t>.size)))
        var out: [pid_t: (Double, Double)] = [:]
        for pid in pids.prefix(max(n, 0)) where pid > 0 {
            var r = rusage_info_v4()
            let ok = withUnsafeMutablePointer(to: &r) { $0.withMemoryRebound(to: rusage_info_t?.self, capacity: 1) { proc_pid_rusage(pid, RUSAGE_INFO_V4, $0) } }
            if ok == 0 { out[pid] = (Double(r.ri_user_time + r.ri_system_time) * tick, Double(r.ri_phys_footprint)) }
        }
        return out
    }
    /// Seconds of graphics work so far, by process.
    private static func graphics() -> [pid_t: Double] {
        var out: [pid_t: Double] = [:], list: io_iterator_t = 0
        guard IOServiceGetMatchingServices(kIOMainPortDefault, IOServiceMatching("IOAccelerator"), &list) == KERN_SUCCESS else { return out }
        defer { IOObjectRelease(list) }
        while case let gpu = IOIteratorNext(list), gpu != 0 {
            defer { IOObjectRelease(gpu) }
            var children: io_iterator_t = 0
            guard IORegistryEntryGetChildIterator(gpu, kIOServicePlane, &children) == KERN_SUCCESS else { continue }
            defer { IOObjectRelease(children) }
            while case let c = IOIteratorNext(children), c != 0 {
                defer { IOObjectRelease(c) }
                func get(_ k: String) -> Any? { IORegistryEntryCreateCFProperty(c, k as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue() }
                // "pid 512, Safari"
                guard let who = get("IOUserClientCreator") as? String, let pid = pid_t(who.drop { !$0.isNumber }.prefix { $0.isNumber }), let jobs = get("AppUsage") as? [[String: Any]] else { continue }
                out[pid, default: 0] += jobs.reduce(0) { $0 + (($1["accumulatedGPUTime"] as? NSNumber)?.doubleValue ?? 0) } / 1e9
            }
        }
        return out
    }
}

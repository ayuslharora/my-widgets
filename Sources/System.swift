import SwiftUI
import Foundation
import IOKit

/// How hard the Mac is working. Anything it can't read is nil and is left out.
struct System {
    var cpu: Int? = 34, gpu: Int? = 18, heat: Int? = 47
    var used = 11.2, total = 16.0      // memory, in GB
    var tight = false, hot = false     // macOS's own warnings about memory and heat
    var up: TimeInterval = 86400 * 3
    var memory: Int { total > 0 ? Int((used / total * 100).rounded()) : 0 }
    var headline: String { hot || (heat ?? 0) >= 90 ? "Running hot" : tight ? "Memory is tight" : (cpu ?? 0) >= 70 || (gpu ?? 0) >= 80 ? "Working hard" : (cpu ?? 0) >= 30 || (gpu ?? 0) >= 35 ? "Busy" : "All calm" }

    static func now() async -> System {
        var s = System(cpu: nil, gpu: graphics(), heat: temperature())
        // The processor only counts its ticks, so the load is the change over a moment.
        if let a = ticks() {
            try? await Task.sleep(for: .milliseconds(700))
            if let b = ticks(), b.all > a.all { s.cpu = Int((Double(b.busy - a.busy) / Double(b.all - a.all) * 100).rounded()) }
        }
        let gb = 1_073_741_824.0
        s.total = Double(ProcessInfo.processInfo.physicalMemory) / gb
        var v = vm_statistics64(), n = mach_msg_type_number_t(MemoryLayout<vm_statistics64>.size / MemoryLayout<integer_t>.size)
        let ok = withUnsafeMutablePointer(to: &v) { $0.withMemoryRebound(to: integer_t.self, capacity: Int(n)) { host_statistics64(mach_host_self(), HOST_VM_INFO64, $0, &n) } }
        // Counted as Activity Monitor does: apps, wired and compressed.
        let pages = Int(v.internal_page_count) - Int(v.purgeable_count) + Int(v.wire_count) + Int(v.compressor_page_count)
        s.used = ok == KERN_SUCCESS ? Double(max(pages, 0)) * Double(getpagesize()) / gb : 0
        var pressure: Int32 = 1, size = MemoryLayout<Int32>.size
        sysctlbyname("kern.memorystatus_vm_pressure_level", &pressure, &size, nil, 0)
        s.tight = pressure > 1
        s.hot = [.serious, .critical].contains(ProcessInfo.processInfo.thermalState)
        var boot = timeval(), length = MemoryLayout<timeval>.size
        sysctlbyname("kern.boottime", &boot, &length, nil, 0)
        s.up = boot.tv_sec > 0 ? Date.now.timeIntervalSince1970 - Double(boot.tv_sec) : 0
        return s
    }
    private static func ticks() -> (busy: UInt64, all: UInt64)? {
        var i = host_cpu_load_info(), n = mach_msg_type_number_t(MemoryLayout<host_cpu_load_info>.size / MemoryLayout<integer_t>.size)
        guard withUnsafeMutablePointer(to: &i, { $0.withMemoryRebound(to: integer_t.self, capacity: Int(n)) { host_statistics(mach_host_self(), HOST_CPU_LOAD_INFO, $0, &n) } }) == KERN_SUCCESS else { return nil }
        let t = i.cpu_ticks, busy = UInt64(t.0) + UInt64(t.1) + UInt64(t.3)
        return (busy, busy + UInt64(t.2))
    }
    private static func graphics() -> Int? {
        var list: io_iterator_t = 0
        guard IOServiceGetMatchingServices(kIOMainPortDefault, IOServiceMatching("IOAccelerator"), &list) == KERN_SUCCESS else { return nil }
        defer { IOObjectRelease(list) }
        var most: Int?
        while case let gpu = IOIteratorNext(list), gpu != 0 {
            defer { IOObjectRelease(gpu) }
            let stats = IORegistryEntryCreateCFProperty(gpu, "PerformanceStatistics" as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue() as? [String: Any]
            if let use = stats?["Device Utilization %"] as? Int { most = max(most ?? 0, use) }
        }
        return most
    }
    /// The chip's own sensors, on average. Apple doesn't document these calls, so each is looked up and may be missing.
    private static func temperature() -> Int? {
        guard let kit = dlopen("/System/Library/Frameworks/IOKit.framework/IOKit", RTLD_LAZY) else { return nil }
        func find<T>(_ name: String, _: T.Type) -> T? { dlsym(kit, name).map { unsafeBitCast($0, to: T.self) } }
        guard let create = find("IOHIDEventSystemClientCreate", (@convention(c) (CFAllocator?) -> Unmanaged<AnyObject>?).self),
              let match = find("IOHIDEventSystemClientSetMatching", (@convention(c) (AnyObject, CFDictionary) -> Int32).self),
              let services = find("IOHIDEventSystemClientCopyServices", (@convention(c) (AnyObject) -> Unmanaged<CFArray>?).self),
              let property = find("IOHIDServiceClientCopyProperty", (@convention(c) (AnyObject, CFString) -> Unmanaged<AnyObject>?).self),
              let event = find("IOHIDServiceClientCopyEvent", (@convention(c) (AnyObject, Int64, Int32, Int64) -> Unmanaged<AnyObject>?).self),
              let value = find("IOHIDEventGetFloatValue", (@convention(c) (AnyObject, Int32) -> Double).self),
              let client = create(kCFAllocatorDefault)?.takeRetainedValue() else { return nil }
        _ = match(client, ["PrimaryUsagePage": 0xff00, "PrimaryUsage": 5] as CFDictionary)
        var found: [Double] = []
        for s in (services(client)?.takeRetainedValue() as? [AnyObject]) ?? [] {
            guard let name = property(s, "Product" as CFString)?.takeRetainedValue() as? String, name.contains("tdie") || name.contains("SOC MTR") || name.contains("ACC MTR"),
                  let e = event(s, 15, 0, 0)?.takeRetainedValue() else { continue }
            let c = value(e, 15 << 16)
            if c > 5, c < 130 { found.append(c) }
        }
        return found.isEmpty ? nil : Int((found.reduce(0, +) / Double(found.count)).rounded())
    }
}

/// Four glass tubes. The water stands as high as the part is busy, and moves faster too.
struct SystemView: View {
    let s: System, on: Bool; var top: Top? = nil
    var body: some View { if let top { TopView(top: top) } else { tubes } }
    private var tubes: some View {
        HStack(alignment: .bottom, spacing: 0) {
            VStack(alignment: .leading, spacing: 2) {
                Text(s.headline).font(figure(20, .semibold)).foregroundStyle(s.hot || s.tight ? orange : .white).lineLimit(2).fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                Text("\(s.used.formatted(.number.precision(.fractionLength(1)))) of \(Int(s.total.rounded())) GB").font(.system(size: 12, weight: .semibold))
                Text("memory in use").font(.system(size: 11)).foregroundStyle(soft)
                Text("On for \(far(Int(s.up / 60)))").font(.system(size: 11)).foregroundStyle(soft).padding(.top, 3)
            }.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            HStack(alignment: .bottom, spacing: 11) {
                if let cpu = s.cpu { tap("cpu") { column("CPU", "\(cpu)%") { Tube(share: Double(cpu) / 100, color: level(cpu, good: ..<60, fair: ..<85), on: on) } } }
                if let gpu = s.gpu { tap("gpu") { column("GPU", "\(gpu)%") { Tube(share: Double(gpu) / 100, color: level(gpu, good: ..<60, fair: ..<85), on: on) } } }
                tap("ram") { column("RAM", "\(s.memory)%") { Tube(share: Double(s.memory) / 100, color: s.tight ? orange : level(s.memory, good: ..<80, fair: ..<92), on: on) } }
                if let heat = s.heat { column("Chip", "\(heat)°") { Thermometer(share: (Double(heat) - 20) / 85, color: level(heat, good: ..<65, fair: ..<88)) } }
            }
        }.lineLimit(1)
    }
    private func tap<V: View>(_ part: String, @ViewBuilder _ v: () -> V) -> some View { Link(destination: URL(string: "mywidgets://system/\(part)")!) { v() }.buttonStyle(.plain) }
    private func column<V: View>(_ name: String, _ value: String, @ViewBuilder _ glass: () -> V) -> some View {
        VStack(spacing: 0) {
            glass().frame(height: 94)
            Text(value).font(figure(14, .semibold)).monospacedDigit().padding(.top, 5)
            Text(name).font(.system(size: 10, weight: .medium)).foregroundStyle(soft)
        }.frame(width: 38).fixedSize(horizontal: false, vertical: true).contentShape(Rectangle()).accessibilityElement().accessibilityLabel("\(name) \(value)")
    }
}
/// Who is using it. A tap anywhere goes back to the tubes.
struct TopView: View {
    let top: Top
    var body: some View {
        let most = max(top.apps.first?.amount ?? 1, 0.01)
        Link(destination: URL(string: "mywidgets://system/back")!) {
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .firstTextBaseline) {
                    Image(systemName: "chevron.left").font(.system(size: 11, weight: .bold))
                    Text(["ram": "Most memory", "cpu": "Most processor", "gpu": "Most graphics"][top.part.rawValue] ?? "").font(figure(16, .semibold))
                    Spacer()
                    Text(top.at.formatted(date: .omitted, time: .shortened)).font(.system(size: 11)).foregroundStyle(soft)
                }
                Spacer(minLength: 0)
                if top.apps.isEmpty { Text("Nothing is using much right now.").font(.system(size: 13)).foregroundStyle(soft); Spacer(minLength: 0) }
                VStack(spacing: 5) {
                    ForEach(top.apps, id: \.path) { a in
                        HStack(spacing: 8) {
                            Image(nsImage: NSWorkspace.shared.icon(forFile: a.path)).resizable().frame(width: 19, height: 19)
                            Text(["WindowServer": "macOS windows", "TouchBarServer": "Touch Bar", "NotificationCenter": "Notification Center"][a.name] ?? a.name).font(.system(size: 13, weight: .medium)).frame(width: 124, alignment: .leading)
                            GeometryReader { g in
                                ZStack(alignment: .leading) { Capsule().fill(.white.opacity(0.12)); Capsule().fill(lit(a.amount == most ? orange : mint, 0.75)).frame(width: max(g.size.width * a.amount / most, 5)) }
                            }.frame(height: 6)
                            Text(top.part == .ram ? "\(a.amount.formatted(.number.precision(.fractionLength(1)))) GB" : a.amount < 1 ? "<1%" : "\(Int(a.amount.rounded()))%").font(figure(13, .semibold)).monospacedDigit().frame(width: 50, alignment: .trailing)
                        }
                    }
                }
            }.lineLimit(1).contentShape(Rectangle())
        }.buttonStyle(.plain)
    }
}
/// A test tube, open at the top.
private struct Tube: View {
    let share: Double, color: Color, on: Bool
    var body: some View {
        let shape = UnevenRoundedRectangle(topLeadingRadius: 3, bottomLeadingRadius: 13, bottomTrailingRadius: 13, topTrailingRadius: 3), wheel: CGFloat = 220, busy = min(max(share, 0), 1)
        GeometryReader { g in
            let top = g.size.height * (1 - 0.06 - 0.86 * busy)
            ZStack(alignment: .topLeading) {
                Color.white.opacity(0.09)
                WaterWheel(waves: 27, height: 2.2).fill(color.opacity(0.45)).frame(width: wheel, height: wheel).spinBack(min(78 - 47 * busy, 60), on).position(x: g.size.width / 2, y: top + wheel / 2 - 3)
                WaterWheel(waves: 23, height: 1.8).fill(color).frame(width: wheel, height: wheel).spin(min(63 - 42 * busy, 60), on).position(x: g.size.width / 2, y: top + wheel / 2)
                LinearGradient(colors: [.clear, .black.opacity(0.28)], startPoint: .top, endPoint: .bottom)
                // Marks at each quarter, and light along the glass.
                VStack(spacing: 0) { ForEach(0..<3, id: \.self) { _ in Spacer(); Capsule().fill(.white.opacity(0.4)).frame(width: 5, height: 1) }; Spacer() }.padding(.vertical, 4).frame(maxWidth: .infinity, alignment: .trailing).padding(.trailing, 2)
                Capsule().fill(.white.opacity(0.32)).frame(width: 2.5, height: g.size.height * 0.62).offset(x: 5, y: 9)
            }
        }
        .clipShape(shape).overlay(shape.strokeBorder(.white.opacity(0.55), lineWidth: 1.3))
        .frame(width: 27)
        .overlay(alignment: .top) { Capsule().fill(.white.opacity(0.85)).frame(width: 33, height: 3.2) }
    }
}
private struct Thermometer: View {
    let share: Double, color: Color
    var body: some View {
        ZStack(alignment: .bottom) {
            Capsule().fill(.white.opacity(0.12)).overlay(Capsule().strokeBorder(.white.opacity(0.55), lineWidth: 1.3)).frame(width: 13).padding(.bottom, 9)
            Circle().fill(Color(white: 0.16)).overlay(Circle().strokeBorder(.white.opacity(0.55), lineWidth: 1.3)).frame(width: 25, height: 25)
            Capsule().fill(color).frame(width: 5.5, height: 16 + 68 * min(max(share, 0.03), 1)).padding(.bottom, 8)
            Circle().fill(RadialGradient(colors: [.white.opacity(0.85), color, color.opacity(0.75)], center: UnitPoint(x: 0.34, y: 0.3), startRadius: 0, endRadius: 13)).frame(width: 18, height: 18).padding(.bottom, 3.5)
            VStack(alignment: .leading, spacing: 0) { ForEach(0..<6, id: \.self) { i in if i > 0 { Spacer(minLength: 0) }; Capsule().fill(.white.opacity(0.45)).frame(width: i % 2 == 0 ? 6 : 4, height: 1) } }.frame(height: 56).padding(.bottom, 32).offset(x: 13)
        }.frame(width: 36)
    }
}

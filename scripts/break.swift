// Films the cookie breaking, in a window off the screen, for the README. Run by scripts/readme.sh.
import SwiftUI
final class M: ObservableObject { @Published var f = Fortune(number: 11, opened: nil) }
struct V: View { @ObservedObject var m: M; let wide: Bool; var body: some View { CookieView(f: m.f, now: .now, on: false, wide: wide).padding(16).frame(width: wide ? 344 : 164, height: 164).foregroundStyle(.white).background(Color(white: 0.13)).environment(\.colorScheme, .dark) } }
@MainActor func go() {
    let app = NSApplication.shared; app.setActivationPolicy(.prohibited)
    let m = M(), wide = true, v = NSHostingView(rootView: V(m: m, wide: wide)); v.frame = NSRect(x: 0, y: 0, width: wide ? 344 : 164, height: 164)
    let w = NSWindow(contentRect: v.frame.offsetBy(dx: -4000, dy: -4000), styleMask: .borderless, backing: .buffered, defer: false); w.contentView = v; w.orderBack(nil)
    var i = 0; let start = Date.now
    Timer.scheduledTimer(withTimeInterval: 1.0 / 12, repeats: true) { t in MainActor.assumeIsolated {
        if i == 12 { m.f.opened = .now }
        let r = v.bitmapImageRepForCachingDisplay(in: v.bounds)!; v.cacheDisplay(in: v.bounds, to: r)
        try! r.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: "\(CommandLine.arguments[1])/\(String(format: "%03d", i)).png")); i += 1
        if i == 80 { exit(0) }
    } }
    app.run()
}
MainActor.assumeIsolated { go() }

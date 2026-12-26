import SwiftUI

/// What is playing, in any app. Only the app can ask macOS, so it saves the answer and the cover for the widget.
struct Media: Codable, Equatable {
    var title = "", artist = "", album = "", app = ""
    var rate = 0.0, duration = 0.0, elapsed = 0.0, stamp = 0.0
    var cover: String?      // the cover's file, new for each song so the widget sees the change
    var video: Bool?        // a YouTube video: its picture is wide, and is shown as a screen and not a record
    var others: [Tab]?      // the other YouTube videos open in the browser
    struct Tab: Codable, Equatable { let id, name: String }
    var playing: Bool { rate > 0 }
    static let file = settings.appendingPathComponent("media.json"), covers = settings.appendingPathComponent("covers")
    static func load() -> Media? {
        guard let m = try? JSONDecoder().decode(Media.self, from: Data(contentsOf: file)), !m.title.isEmpty else { return nil }
        return m
    }
    func at(_ now: Date) -> Double { min(max(elapsed + (playing && stamp > 0 ? (now.timeIntervalSince1970 - stamp) * rate : 0), 0), max(duration, 0)) }
    /// From the song's beginning to its end, as clock times.
    func span(_ now: Date) -> ClosedRange<Date> { let start = now.addingTimeInterval(-at(now) / max(rate, 0.1)); return start...start.addingTimeInterval(max(duration, 1) / max(rate, 0.1)) }
    var picture: NSImage? { cover.flatMap { NSImage(contentsOf: Media.covers.appendingPathComponent($0)) } }
    /// Its average colour, for the light behind it.
    static func tone(_ image: NSImage?) -> Color {
        guard let cg = image?.cgImage(forProposedRect: nil, context: nil, hints: nil) else { return Color(red: 0.45, green: 0.36, blue: 0.55) }
        var p = [UInt8](repeating: 0, count: 4)
        CGContext(data: &p, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)?.draw(cg, in: CGRect(x: 0, y: 0, width: 1, height: 1))
        return Color(red: Double(p[0]) / 255, green: Double(p[1]) / 255, blue: Double(p[2]) / 255)
    }
}

/// A record in its sleeve. It turns while the music plays, with the cover on both.
struct MediaView: View {
    let m: Media?, now: Date, on: Bool, wide: Bool; var tall = false, sample: NSImage? = nil, shots: [String: NSImage] = [:]
    var body: some View {
        let art = sample ?? m?.picture
        ZStack {
            RadialGradient(colors: [Media.tone(art).opacity(0.62), .clear], center: wide ? .leading : .top, startRadius: 0, endRadius: wide ? 300 : 170)
            if tall { VStack(spacing: 0) { long(art).frame(height: 158); list } } else if wide { long(art) } else { square(art) }
        }
    }
    private func square(_ art: NSImage?) -> some View {
        VStack(spacing: 0) {
            to("open") { if film { screen(art, 136, 70) } else { sleeve(art, 70) } }.frame(maxWidth: .infinity, alignment: .leading)
            Spacer(minLength: 0)
            words(13).frame(maxWidth: .infinity, alignment: .leading)
            HStack(spacing: 0) { key("previous", "backward.fill", 14, "Previous"); Spacer(); play(27); Spacer(); key("next", "forward.fill", 14, "Next") }.padding(.horizontal, 8).padding(.top, 5)
        }.padding(14)
    }
    private func long(_ art: NSImage?) -> some View {
        HStack(spacing: 14) {
            to("open") { if film { screen(art, 150, 84) } else { sleeve(art, 88) } }
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .top, spacing: 4) {
                    words(film ? 13 : 15).frame(maxWidth: .infinity, alignment: .leading)
                    key("quieter", "speaker.minus.fill", 11, "Quieter").frame(width: 20); key("louder", "speaker.plus.fill", 11, "Louder").frame(width: 20)
                }
                Spacer(minLength: 4)
                bar
                Spacer(minLength: 4)
                HStack(spacing: 0) {
                    key("previous", "backward.fill", 15, "Previous"); Spacer(minLength: 0); key("back", "gobackward.15", 16, "Back 15 seconds"); Spacer(minLength: 0)
                    play(33)
                    Spacer(minLength: 0); key("forward", "goforward.15", 16, "Forward 15 seconds"); Spacer(minLength: 0); key("next", "forward.fill", 15, "Next")
                }
            }
        }.padding(16)
    }
    private var film: Bool { m?.video == true }
    /// A video as a small screen in a dark room. Its own colours move over the wall behind it.
    private func screen(_ art: NSImage?, _ w: CGFloat, _ h: CGFloat) -> some View {
        ZStack {
            if let art {
                Image(nsImage: art).resizable().frame(width: w, height: w).clipShape(Circle()).spin(24, m?.playing == true && on)
                    .frame(width: w, height: h).scaleEffect(x: 1.12, y: 1.0).blur(radius: 16).opacity(m?.playing == true ? 0.85 : 0.35)
                Image(nsImage: art).resizable().interpolation(.high).scaledToFill().frame(width: w, height: h).clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
            } else {
                RoundedRectangle(cornerRadius: 7, style: .continuous).fill(Color(white: 0.09))
                Image(systemName: "play.rectangle.fill").font(.system(size: h * 0.36)).foregroundStyle(soft)
            }
            RoundedRectangle(cornerRadius: 7, style: .continuous).strokeBorder(.black.opacity(0.7), lineWidth: 1.5)
        }.frame(width: w, height: h)
    }
    /// The other videos. A tap goes to that tab.
    private var list: some View {
        VStack(alignment: .leading, spacing: 9) {
            let others = Array((m?.others ?? []).prefix(4))
            Text(others.isEmpty ? "No other YouTube videos open" : "Also open on YouTube").font(.system(size: 12, weight: .medium)).foregroundStyle(soft)
            ForEach(others, id: \.id) { t in
                to("tab-\(t.id)") {
                    HStack(spacing: 10) {
                        ZStack {
                            Color(white: 0.2)
                            if let p = shots[t.id] ?? NSImage(contentsOf: Media.covers.appendingPathComponent("tab-\(t.id).jpg")) { Image(nsImage: p).resizable().interpolation(.high).scaledToFill() }
                        }.frame(width: 53, height: 30).clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
                        Text(t.name).font(.system(size: 13, weight: .medium)).lineLimit(1).frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
            }
            Spacer(minLength: 0)
        }.frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 16).padding(.top, 4)
    }
    private func words(_ size: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(m?.title ?? "Nothing playing").font(.system(size: size, weight: .semibold)).lineLimit(film && wide ? 2 : 1).fixedSize(horizontal: false, vertical: true)
            Text(m.map { $0.artist.isEmpty ? $0.album : $0.artist } ?? "Play something in any app").font(.system(size: size - 2)).foregroundStyle(soft)
        }.lineLimit(1)
    }
    /// Tap anywhere on it to jump there.
    @ViewBuilder private var bar: some View {
        if let m, m.duration > 0 {
            VStack(spacing: 1) {
                PlayBar(m: m, now: now, tone: Media.tone(sample ?? m.picture)).frame(height: 12)
                .overlay { HStack(spacing: 0) { ForEach(0..<20, id: \.self) { i in to("seek-\(i * 5)") { Color.white.opacity(0.001).frame(height: 18) }.accessibilityLabel("Jump to \(i * 5)%") } } }
                HStack {
                    if m.playing && sample == nil { Text(timerInterval: m.span(now), countsDown: false).frame(width: 60, alignment: .leading) } else { Text(clock(m.at(now))) }
                    Spacer()
                    Text(clock(m.duration))
                }.font(.system(size: 10, weight: .medium)).monospacedDigit().foregroundStyle(soft)
            }
        }
    }
    private func clock(_ s: Double) -> String { Duration.seconds(s).formatted(s >= 3600 ? .time(pattern: .hourMinuteSecond) : .time(pattern: .minuteSecond)) }
    private func to<V: View>(_ what: String, @ViewBuilder _ v: () -> V) -> some View { Link(destination: URL(string: "mywidgets://media/\(what)")!) { v().contentShape(Rectangle()) }.buttonStyle(.plain) }
    private func key(_ what: String, _ symbol: String, _ size: CGFloat, _ name: String) -> some View { to(what) { Image(systemName: symbol).font(.system(size: size, weight: .semibold)).frame(width: 28, height: 28) }.accessibilityLabel(name) }
    private func play(_ size: CGFloat) -> some View {
        to("toggle") { Image(systemName: m?.playing == true ? "pause.fill" : "play.fill").font(.system(size: size * 0.42, weight: .bold)).foregroundStyle(Color(white: 0.12)).frame(width: size, height: size).background(.white, in: Circle()) }.accessibilityLabel(m?.playing == true ? "Pause" : "Play")
    }
    private func sleeve(_ art: NSImage?, _ s: CGFloat) -> some View {
        ZStack(alignment: .leading) {
            Vinyl(art: art, turning: m?.playing == true && on).frame(width: s * 0.94, height: s * 0.94).offset(x: s * (m?.playing == true ? 0.44 : 0.2))
            cover(art, s).frame(width: s, height: s).clipShape(RoundedRectangle(cornerRadius: s * 0.06, style: .continuous))
                // The open side of the card, and light on its face.
                .overlay(LinearGradient(stops: [.init(color: .white.opacity(0.22), location: 0), .init(color: .clear, location: 0.3), .init(color: .clear, location: 0.93), .init(color: .black.opacity(0.35), location: 1)], startPoint: .leading, endPoint: .trailing).clipShape(RoundedRectangle(cornerRadius: s * 0.06, style: .continuous)))
                .shadow(color: .black.opacity(0.5), radius: 4, x: 2, y: 2)
        }.frame(width: s * 1.4, height: s, alignment: .leading)
    }
    @ViewBuilder private func cover(_ art: NSImage?, _ s: CGFloat) -> some View {
        if let art { Image(nsImage: art).resizable().interpolation(.high).scaledToFill() }
        else {
            // No cover: a plain printed sleeve with the app's icon.
            ZStack {
                LinearGradient(colors: [Color(red: 0.86, green: 0.47, blue: 0.33), Color(red: 0.45, green: 0.22, blue: 0.38)], startPoint: .top, endPoint: .bottom)
                ForEach(0..<4, id: \.self) { i in Circle().strokeBorder(.white.opacity(0.2), lineWidth: s * 0.035).frame(width: s * (0.5 + 0.32 * CGFloat(i))).offset(y: s * 0.42) }
                if let app = m?.app, !app.isEmpty, let at = NSWorkspace.shared.urlForApplication(withBundleIdentifier: app) { Image(nsImage: NSWorkspace.shared.icon(forFile: at.path)).resizable().frame(width: s * 0.42, height: s * 0.42) }
                else { Image(systemName: "music.note").font(.system(size: s * 0.26, weight: .semibold)) }
            }
        }
    }
}
private struct Vinyl: View {
    let art: NSImage?, turning: Bool
    var body: some View {
        GeometryReader { g in
            let s = g.size.width
            ZStack {
                Circle().fill(Color(white: 0.055))
                ForEach(0..<9, id: \.self) { i in Circle().strokeBorder(.white.opacity(i % 3 == 0 ? 0.10 : 0.05), lineWidth: 0.6).padding(s * (0.025 + 0.032 * CGFloat(i))) }
                Group {
                    if let art { Image(nsImage: art).resizable().scaledToFill() }
                    else { ZStack { Color(red: 0.86, green: 0.47, blue: 0.33); Rectangle().fill(.white.opacity(0.75)).frame(width: s * 0.2, height: s * 0.02).offset(y: -s * 0.09) } }
                }.frame(width: s * 0.36, height: s * 0.36).clipShape(Circle()).spin(4, turning)
                Circle().fill(Color(white: 0.1)).frame(width: s * 0.045, height: s * 0.045)
                // The shine stays where the light is while the record turns under it.
                Circle().fill(AngularGradient(stops: [.init(color: .clear, location: 0), .init(color: .white.opacity(0.26), location: 0.11), .init(color: .clear, location: 0.2), .init(color: .clear, location: 0.5), .init(color: .white.opacity(0.18), location: 0.61), .init(color: .clear, location: 0.7), .init(color: .clear, location: 1)], center: .center)).mask(Circle().strokeBorder(lineWidth: s * 0.31))
            }.shadow(color: .black.opacity(0.4), radius: 3, x: 1, y: 1)
        }
    }
}

/// How far the song is: a groove that fills with the cover's own light, up to a small playhead.
struct PlayBar: View {
    let m: Media, now: Date, tone: Color
    @Environment(\.preview) private var preview
    @Environment(\.moving) private var moving
    var body: some View {
        // The widget gets a new picture every few seconds and glides between them. The app's window moves it once a second, and only while you can see it. Gliding there would redraw every frame.
        if preview, moving, m.playing { TimelineView(.periodic(from: now, by: 1)) { bar($0.date) } } else { bar(preview ? .now : now) }
    }
    private func bar(_ now: Date) -> some View {
        GeometryReader { g in
            let w = g.size.width, x = max(min(w * m.at(now) / max(m.duration, 1), w - 5), 5)
            ZStack(alignment: .leading) {
                Capsule().fill(.black.opacity(0.28)).overlay(Capsule().strokeBorder(.white.opacity(0.16), lineWidth: 0.75)).frame(height: 6)
                Capsule().fill(LinearGradient(colors: [tone.mixed(0.45), tone.mixed(0.88)], startPoint: .leading, endPoint: .trailing)).frame(width: x + 3, height: 6)
                Circle().fill(.white).frame(width: 10, height: 10).shadow(color: .black.opacity(0.45), radius: 1.5, y: 0.5).offset(x: x - 5)
            }.frame(height: g.size.height).animation(m.playing && !preview ? .linear(duration: 2) : nil, value: x)
        }
    }
}
extension Color {
    /// Nearer to white, so a dark cover still gives a bar you can see.
    func mixed(_ white: Double) -> Color {
        guard let c = NSColor(self).usingColorSpace(.sRGB) else { return self }
        func up(_ v: CGFloat) -> Double { v + (1 - v) * white }
        return Color(red: up(c.redComponent), green: up(c.greenComponent), blue: up(c.blueComponent))
    }
}

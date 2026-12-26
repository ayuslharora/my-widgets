import SwiftUI

/// The weather widget's own background. It follows the sky and ignores the glass settings, apart from the animations switch.
struct Sky: View {
    let w: Weather, now: Date, on: Bool
    private func c(_ hex: UInt32) -> Color { Color(red: Double(hex >> 16 & 255) / 255, green: Double(hex >> 8 & 255) / 255, blue: Double(hex & 255) / 255) }
    private var colors: [Color] {
        let night = w.isNight(now), low = w.isLowSun(now)
        switch w.words {
        case "Rain": return night ? [c(0x18222e), c(0x2c3b49)] : [c(0x475a6b), c(0x6b8090)]
        case "Storm": return [c(0x1d2030), c(0x44455c)]
        case "Snow": return night ? [c(0x2b3850), c(0x5a6b86)] : [c(0x7690ac), c(0xa3b6c8)]
        case "Fog": return night ? [c(0x2c3238), c(0x4c545b)] : [c(0x737e85), c(0x9a9d99)]
        case "Cloudy": return low ? [c(0x5b6480), c(0xb07f77)] : night ? [c(0x1e2735), c(0x3d495a)] : [c(0x5f7a97), c(0x8398ab)]
        default: return low ? [c(0x41568c), c(0xcf7f6a), c(0xe9a25f)] : night ? [c(0x0c1633), c(0x2b3a6b)] : [c(0x2c7fcb), c(0x74b2e0)]
        }
    }
    var body: some View {
        GeometryReader { g in
            let s = g.size, night = w.isNight(now), sky = w.words == "Clear" || w.words == "Partly cloudy"
            let way = w.way(now), place = CGPoint(x: 16 + (s.width - 32) * way, y: 80 - sin(way * .pi) * 54)
            ZStack {
                LinearGradient(colors: colors, startPoint: .top, endPoint: .bottom)
                if sky && night { Specks(count: 420, inner: 0, outer: 260, seed: 3, tall: 1, wide: 1).fill(.white.opacity(0.8)).frame(width: 520, height: 520).spin(900, on).position(x: s.width * 0.7, y: 10) }
                if sky && !night {
                    let warm = w.isLowSun(now) ? c(0xffc27a) : c(0xfff0bd)
                    AngularGradient(colors: (0..<16).map { warm.opacity($0 % 2 == 0 ? 0.28 : 0) } + [warm.opacity(0.28)], center: .center)
                        .mask(RadialGradient(colors: [.black, .clear], center: .center, startRadius: 5, endRadius: 100))
                        .frame(width: 200, height: 200).spin(70, on).position(place)
                }
                if sky || w.words == "Cloudy" {
                    Group {
                        if night { Image(systemName: "moon.fill").font(.system(size: 24)).foregroundStyle(c(0xf3ecd2)) }
                        else { Circle().fill(LinearGradient(colors: [c(0xfff0b8), c(0xffb648)], startPoint: .top, endPoint: .bottom)).frame(width: 28, height: 28) }
                    }.shadow(color: c(0xffd98a).opacity(0.8), radius: 9).opacity(sky ? 1 : 0.55).position(place)
                }
                if ["Cloudy", "Partly cloudy", "Rain", "Storm", "Fog", "Snow"].contains(w.words) {
                    let strength = night ? 0.13 : w.words == "Fog" ? 0.4 : 0.27
                    ZStack { ForEach(0..<14) { i in
                        let size = [120.0, 80, 150, 95, 130, 70, 110][i % 7]
                        EllipticalGradient(colors: [.white.opacity(strength), .white.opacity(strength * 0.6), .clear], center: .center)
                            .frame(width: size, height: size * 0.42).offset(y: -330 - [0.0, 24, -14, 34, 8, -20, 18][i % 7]).rotationEffect(.degrees(Double(i) * 360 / 14))
                    } }.frame(width: 780, height: 780).spin(w.words == "Storm" ? 110 : 230, on).position(x: s.width / 2, y: 390)
                }
                if ["Rain", "Storm"].contains(w.words) {
                    Specks(count: 420, inner: 330, outer: 500, seed: 7, tall: 11, wide: 1).fill(.white.opacity(0.42)).frame(width: 1000, height: 1000).spin(8, on).position(x: -335, y: s.height / 2)
                }
                if w.words == "Snow" {
                    Specks(count: 330, inner: 330, outer: 500, seed: 9, tall: 3, wide: 3).fill(.white.opacity(0.85)).frame(width: 1000, height: 1000).spin(60, on).position(x: -335, y: s.height / 2)
                }
                // The next hours' temperatures as hills: this hour at the left, the last one at the right.
                Hills(hours: w.hours.reversed(), low: 0.42).fill(c(night ? 0x16243a : 0x2f6a6a).opacity(0.55))
                Hills(hours: w.hours, low: 0.34).fill(LinearGradient(colors: night ? [c(0x1d3347), c(0x0b1522)] : [c(0x2c7a66), c(0x123f3f)], startPoint: UnitPoint(x: 0.5, y: 0.5), endPoint: .bottom))
            }.frame(width: s.width, height: s.height).clipped()
        }
    }
}
struct Hills: Shape {
    let hours: [Double], low: Double
    func path(in r: CGRect) -> Path {
        let hi = hours.max() ?? 1, lo = hours.min() ?? 0, span = max(hi - lo, 1), n = Double(max(hours.count - 1, 1))
        let tops = hours.enumerated().map { CGPoint(x: r.width * Double($0.offset) / n, y: r.height * (1 - low - 0.17 * ($0.element - lo) / span)) }
        return Path { p in
            guard let first = tops.first else { return }
            p.move(to: first)
            for (a, b) in zip(tops, tops.dropFirst()) { let mid = (a.x + b.x) / 2; p.addCurve(to: b, control1: CGPoint(x: mid, y: a.y), control2: CGPoint(x: mid, y: b.y)) }
            p.addLine(to: CGPoint(x: r.maxX, y: r.maxY)); p.addLine(to: CGPoint(x: 0, y: r.maxY)); p.closeSubpath()
        }
    }
}
/// Stars, rain or snow, scattered over a ring that turns.
struct Specks: Shape {
    let count: Int, inner: Double, outer: Double, seed: UInt64, tall: Double, wide: Double
    func path(in r: CGRect) -> Path {
        var p = Path(), n = seed
        func random() -> Double { n = n &* 6364136223846793005 &+ 1442695040888963407; return Double(n >> 33) / Double(1 << 31) }
        for _ in 0..<count {
            let d = (inner * inner + random() * (outer * outer - inner * inner)).squareRoot(), a = random() * 2 * .pi, k = 0.5 + random() * 0.7
            let one = CGRect(x: d - wide * k / 2, y: -tall * k / 2, width: wide * k, height: tall * k)
            p.addPath(Path(roundedRect: one, cornerRadius: wide / 2), transform: CGAffineTransform(translationX: r.midX, y: r.midY).rotated(by: a))
        }
        return p
    }
}

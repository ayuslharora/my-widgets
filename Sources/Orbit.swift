import SwiftUI

/// The solar system as it is today, seen at an angle from above. Directions are real. Sizes and distances are not:
/// at true scale, nothing but the sun would show.
struct OrbitView: View {
    let now: Date, on: Bool
    private struct World { let r, size: CGFloat, tail: Color }
    private static let worlds = [
        World(r: 19, size: 5, tail: Color(red: 0.75, green: 0.68, blue: 0.62)), World(r: 27, size: 8, tail: Color(red: 0.93, green: 0.74, blue: 0.46)),
        World(r: 35.5, size: 9, tail: Color(red: 0.40, green: 0.70, blue: 0.90)), World(r: 43, size: 6.6, tail: Color(red: 0.93, green: 0.50, blue: 0.32)),
        World(r: 53, size: 16, tail: Color(red: 0.92, green: 0.74, blue: 0.56)), World(r: 62.5, size: 12, tail: Color(red: 0.93, green: 0.82, blue: 0.58)),
        World(r: 70.5, size: 9.5, tail: Color(red: 0.62, green: 0.90, blue: 0.92)), World(r: 77, size: 9.5, tail: Color(red: 0.36, green: 0.56, blue: 0.96))]
    /// How flat the paths look, and how far the whole picture leans.
    private static let flat = 0.56, lean = -14.0
    private static var kept: [String: NSImage] = [:]
    static func art(_ name: String) -> Image {
        if kept[name] == nil { kept[name] = Bundle.main.resourceURL.flatMap { NSImage(contentsOf: $0.appendingPathComponent("planets/\(name.lowercased()).png")) } }
        return Image(nsImage: kept[name] ?? NSImage()).resizable().interpolation(.high)
    }
    /// Where a planet is on the card, from the middle. `near` goes from -1 at the back to 1 at the front.
    private func place(_ i: Int, _ angles: [Double], _ u: CGFloat) -> (x: CGFloat, y: CGFloat, near: Double) {
        let a = angles[i] * .pi / 180, r = Self.worlds[i].r * u, x = cos(a) * r, y = -sin(a) * r * Self.flat, l = Self.lean * .pi / 180
        return (x * cos(l) - y * sin(l), x * sin(l) + y * cos(l), -sin(a))
    }
    var body: some View {
        let angles = Planets.angles(now)
        GeometryReader { g in
            let d = min(g.size.width, g.size.height), u = d / 164, spots = Self.worlds.indices.map { place($0, angles, u) }, back = spots.indices.sorted { spots[$0].near < spots[$1].near }
            ZStack {
                stars(u)
                // Every path lies in one plane, so it is drawn round and then tipped back.
                ZStack {
                    Circle().fill(RadialGradient(colors: [Color(red: 1, green: 0.62, blue: 0.28).opacity(0.34), Color(red: 0.8, green: 0.36, blue: 0.2).opacity(0.10), .clear], center: .center, startRadius: 6 * u, endRadius: 80 * u))
                    Specks(count: 150, inner: 46 * u, outer: 48.5 * u, seed: 8, tall: 0.8 * u, wide: 0.6 * u).fill(Color(red: 0.86, green: 0.78, blue: 0.68).opacity(0.5)).frame(width: 100 * u, height: 100 * u).spinBack(240, on)
                    ForEach(Self.worlds.indices, id: \.self) { path($0, angles[$0], u) }
                }.frame(width: 164 * u, height: 164 * u).scaleEffect(x: 1, y: Self.flat).rotationEffect(.degrees(Self.lean))
                // Behind the sun, the sun, and in front of it.
                ForEach(back.filter { spots[$0].near < 0 }, id: \.self) { world($0, spots[$0], angles, u) }
                sun(u)
                ForEach(back.filter { spots[$0].near >= 0 }, id: \.self) { world($0, spots[$0], angles, u) }
                if d > 260 { let above = crowded(spots); ForEach(Self.worlds.indices, id: \.self) { i in
                    Text(Planets.names[i]).font(.system(size: 10, weight: .medium)).foregroundStyle(.white.opacity(0.85)).shadow(color: .black.opacity(0.9), radius: 2)
                        .offset(x: min(max(spots[i].x, -d / 2 + 32), d / 2 - 32), y: spots[i].y + (Self.worlds[i].size * 0.5 + 4.5) * u * (above.contains(i) ? -1 : 1))
                } }
            }.frame(width: d, height: d).position(x: g.size.width / 2, y: g.size.height / 2)
        }
        .overlay(alignment: .bottomLeading) { Text(now.formatted(.dateTime.day().month(.wide))).font(.system(size: 11, weight: .semibold)).foregroundStyle(.white.opacity(0.75)).padding(.leading, 15).padding(.bottom, 12) }
        .clipped()
        .accessibilityElement().accessibilityLabel("The planets around the sun, where they are today")
    }
    /// A name goes above its planet when another name is already below, right next to it.
    private func crowded(_ s: [(x: CGFloat, y: CGFloat, near: Double)]) -> Set<Int> {
        var up: Set<Int> = []
        for i in s.indices { if (0..<i).contains(where: { !up.contains($0) && abs(s[$0].x - s[i].x) < 50 && abs(s[$0].y - s[i].y) < 15 }) { up.insert(i) } }
        return up
    }
    private func stars(_ u: CGFloat) -> some View {
        ZStack {
            // A band of dust across the sky.
            Circle().fill(RadialGradient(colors: [Color(red: 0.75, green: 0.62, blue: 0.55).opacity(0.16), .clear], center: .center, startRadius: 0, endRadius: 125 * u)).frame(width: 250 * u, height: 250 * u).scaleEffect(x: 1, y: 0.3).rotationEffect(.degrees(38))
            Specks(count: 150, inner: 0, outer: 116 * u, seed: 11, tall: 0.6 * u, wide: 0.6 * u).fill(.white.opacity(0.38))
            Specks(count: 26, inner: 30 * u, outer: 112 * u, seed: 31, tall: 1.2 * u, wide: 1.2 * u).fill(Color(red: 1, green: 0.94, blue: 0.84).opacity(0.75))
        }
    }
    /// The path, the stretch the planet has just been along, and a glint that runs faster on the inner ones.
    private func path(_ i: Int, _ angle: Double, _ u: CGFloat) -> some View {
        let w = Self.worlds[i], wide = 2 * w.r * u
        return ZStack {
            Circle().stroke(.white.opacity(0.16), lineWidth: 0.6 * u)
            Circle().stroke(AngularGradient(stops: [.init(color: .white.opacity(0.7), location: 0), .init(color: .clear, location: 0.08), .init(color: .clear, location: 1)], center: .center), lineWidth: 0.7 * u).spinBack([9, 14, 19, 26, 38, 52, 70, 90][i], on)
            Circle().stroke(AngularGradient(stops: [.init(color: w.tail.opacity(0.95), location: 0), .init(color: w.tail.opacity(0), location: 0.27), .init(color: .clear, location: 1)], center: .center), lineWidth: 1.5 * u).rotationEffect(.degrees(-angle))
        }.frame(width: wide, height: wide)
    }
    private func world(_ i: Int, _ p: (x: CGFloat, y: CGFloat, near: Double), _ angles: [Double], _ u: CGFloat) -> some View {
        let w = Self.worlds[i], size = w.size * u * (1 + 0.16 * p.near), far = max(hypot(p.x, p.y), 1)
        return ZStack {
            if i == 2 {
                // The moon, on the side it is on today.
                let m = Planets.moon(now) * .pi / 180
                Circle().fill(RadialGradient(colors: [Color(white: 0.96), Color(white: 0.55)], center: .topLeading, startRadius: 0, endRadius: 3 * u)).frame(width: 2.3 * u, height: 2.3 * u).offset(x: cos(m) * 8 * u, y: -sin(m) * 8 * u * Self.flat - 1.5 * u)
            }
            if i == 5 { rings(size) }
            // The side that faces the sun is lit.
            Self.art(Planets.names[i]).frame(width: size, height: size)
                .overlay(RadialGradient(stops: [.init(color: .white.opacity(0.16), location: 0), .init(color: .clear, location: 0.35), .init(color: .black.opacity(0.5), location: 0.7), .init(color: .black.opacity(0.86), location: 1)], center: UnitPoint(x: 0.5 - 0.42 * p.x / far, y: 0.5 - 0.42 * p.y / far), startRadius: 0, endRadius: size * 0.98))
                .clipShape(Circle())
                .background(Circle().fill(RadialGradient(colors: [w.tail.opacity(0.42), .clear], center: .center, startRadius: size * 0.42, endRadius: size * 0.74)).frame(width: size * 1.5, height: size * 1.5))
            if i == 5 { rings(size).mask(alignment: .bottom) { Rectangle().frame(height: size * 2.35 / 2).offset(y: 0) }.rotationEffect(.zero) }
        }.rotationEffect(.degrees(i == 5 ? -16 : 0)).offset(x: p.x, y: p.y)
    }
    private func rings(_ size: CGFloat) -> some View { Self.art("rings").frame(width: size * 2.35, height: size * 2.35).scaleEffect(x: 1, y: 0.34).frame(width: size * 2.35, height: size * 2.35) }
    private func sun(_ u: CGFloat) -> some View {
        ZStack {
            Self.art("corona").frame(width: 58 * u, height: 58 * u).opacity(0.85).spin(90, on)
            Self.art("corona").frame(width: 50 * u, height: 50 * u).opacity(0.6).spinBack(64, on)
            Self.art("sun").frame(width: 17 * u, height: 17 * u).spin(120, on)
            Circle().fill(RadialGradient(colors: [Color(red: 1, green: 0.97, blue: 0.86).opacity(0.75), .clear], center: .center, startRadius: 0, endRadius: 8 * u)).frame(width: 17 * u, height: 17 * u)
        }
    }
}

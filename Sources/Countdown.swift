import SwiftUI

extension Color {
    init?(hex: String?) {
        guard let hex, hex.count == 6, let n = Int(hex, radix: 16) else { return nil }
        self.init(red: Double(n >> 16) / 255, green: Double(n >> 8 & 255) / 255, blue: Double(n & 255) / 255)
    }
    var hex: String {
        let c = NSColor(self).usingColorSpace(.sRGB) ?? .black
        return [c.redComponent, c.greenComponent, c.blueComponent].map { String(format: "%02X", Int((min(max($0, 0), 1) * 255).rounded())) }.joined()
    }
    /// How bright it looks, from 0 to 1. Decides between white and dark words.
    var brightness: Double {
        let c = NSColor(self).usingColorSpace(.sRGB) ?? .black
        return 0.299 * c.redComponent + 0.587 * c.greenComponent + 0.114 * c.blueComponent
    }
}
/// The ready-made colours. Any other can be picked too.
let paints: [(name: String, hex: String)] = [("Ink", "23252B"), ("Brick", "A8472F"), ("Apricot", "E59A5C"), ("Honey", "E8BC4E"), ("Moss", "5B7A4A"), ("Lagoon", "2F7F7A"), ("Denim", "3E5F96"), ("Plum", "6E4668"), ("Rose", "D98A92"), ("Linen", "E9E1D3")]

enum CountLook: String, CaseIterable { case flower, flip, number, tide, beads, moon
    var name: String { rawValue.prefix(1).uppercased() + rawValue.dropFirst() }
}
let countIcons = ["", "gift.fill", "airplane", "graduationcap.fill", "flag.checkered", "sparkles", "heart.fill", "briefcase.fill", "book.fill", "figure.run", "music.note", "house.fill"]

/// The card behind a countdown: its own colour, or the glass of the other widgets.
struct CountdownBack: View {
    let style: Style
    var body: some View {
        if let c = Color(hex: style.countTint) {
            ZStack { c; LinearGradient(colors: [.white.opacity(0.13), .clear, .black.opacity(0.14)], startPoint: .topLeading, endPoint: .bottomTrailing) }
        } else { Glass(style: style) }
    }
}
/// The days until a date, in the design, colour and icon you choose. It fills its card to the edges.
struct CountdownView: View {
    let style: Style, now: Date, on: Bool; var wide = false
    private var paint: Color? { Color(hex: style.countTint) }
    private var ink: Color { (paint?.brightness ?? 0) > 0.56 ? Color(red: 0.13, green: 0.13, blue: 0.15) : .white }
    private var pale: Color { ink.opacity(0.75) }
    private var name: String { style.countName.flatMap { $0.isEmpty ? nil : $0 } ?? (style.countDate == nil ? "New Year" : "Countdown") }
    /// Until you choose a date, it counts down to the next New Year.
    private var date: Date {
        style.countDate ?? Calendar.current.date(from: DateComponents(year: Calendar.current.component(.year, from: now) + 1, month: 1, day: 1)) ?? now
    }

    var body: some View {
            let c = Calendar.current, days = c.dateComponents([.day], from: c.startOfDay(for: now), to: c.startOfDay(for: date)).day ?? 0
            let start = style.countFrom ?? date.addingTimeInterval(-86400 * Double(max(days, 30)))
            let total = max(c.dateComponents([.day], from: c.startOfDay(for: start), to: c.startOfDay(for: date)).day ?? 1, max(days, 1)), gone = min(max(1 - Double(days) / Double(total), 0), 1)
            Group {
                switch CountLook(rawValue: style.countLook ?? "") ?? .flower {
                case .flower: if wide { HStack(spacing: 4) { flower(days, date, words: false).frame(width: 140); side(days, date) } } else { flower(days, date) }
                case .flip: flip(days, date)
                case .number: number(days, date)
                case .tide: tide(days, gone)
                case .beads: beads(days, total)
                case .moon: moon(days, gone, date)
                }
            }.foregroundStyle(ink).lineLimit(1)
    }
    private var heading: some View {
        HStack(alignment: .firstTextBaseline, spacing: 4) {
            Text(name).font(.system(size: 13, weight: .semibold)).minimumScaleFactor(0.8)
            Spacer(minLength: 0)
            if let icon = style.countIcon, !icon.isEmpty { Image(systemName: icon).font(.system(size: 12, weight: .semibold)) }
        }
    }
    private func words(_ days: Int) -> String { days == 0 ? "It's today" : days < 0 ? (days == -1 ? "day ago" : "days ago") : days == 1 ? "day left" : "days left" }
    private func big(_ days: Int, _ size: CGFloat) -> some View {
        Text("\(abs(days))").font(.system(size: size, weight: .bold, design: .rounded).width(.condensed)).monospacedDigit().minimumScaleFactor(0.5).tracking(-1)
    }

    private func flower(_ days: Int, _ date: Date, words: Bool = true) -> some View {
        let petals = min(max(days, 0), 150), inner = 27.0, outer = 48.0, space = outer * outer - inner * inner, size = min(9, 1.25 * (space / Double(max(petals, 1))).squareRoot())
        let tones = paint == nil ? [yellow, orange, alarm] : [ink.opacity(0.95), ink.opacity(0.72), ink.opacity(0.5)]
        return VStack(spacing: 0) {
            ZStack {
                if petals <= 16 {
                    // The last days: a daisy with long petals, evenly spread.
                    ZStack { ForEach(0..<petals, id: \.self) { i in Ellipse().fill(LinearGradient(colors: [tones[2], tones[1], tones[0]], startPoint: .top, endPoint: .bottom)).frame(width: min(17, 150 / Double(max(petals, 1))), height: 27).offset(y: -33.5).rotationEffect(.degrees(Double(i) * 360 / Double(petals))) } }.frame(width: 96, height: 96).spin(80, on)
                } else {
                ZStack { ForEach(0..<petals, id: \.self) { i in
                    // Each petal a golden angle after the last, as in a sunflower.
                    let share = (Double(i) + 0.5) / Double(petals), far = (inner * inner + space * share).squareRoot() - size * 0.2, angle = Double(i) * 137.508
                    Capsule().fill(tones[min(Int(share * 3), 2)]).frame(width: size * 0.72, height: size * 1.1).offset(y: -far).rotationEffect(.degrees(angle))
                } }.frame(width: 96, height: 96).spin(80, on)
                }
                VStack(spacing: -3) {
                    Text(days == 0 ? "Now" : "\(abs(days))").font(figure(days == 0 ? 17 : abs(days) > 99 ? 17 : 22, .bold)).monospacedDigit()
                    if days != 0 { Text(days < 0 ? "ago" : days == 1 ? "day" : "days").font(.system(size: 9, weight: .medium)).foregroundStyle(pale) }
                }
            }.frame(width: 96, height: 98).scaleEffect(words ? 1 : 1.3).frame(maxHeight: words ? nil : .infinity)
            if words {
            Spacer(minLength: 0)
            HStack(spacing: 4) {
                if let icon = style.countIcon, !icon.isEmpty { Image(systemName: icon).font(.system(size: 11, weight: .semibold)) }
                Text(name).font(.system(size: 13, weight: .semibold))
            }
            Text(date.formatted(.dateTime.weekday().day().month())).font(.system(size: 11)).foregroundStyle(pale)
            }
        }.padding(16).frame(maxWidth: .infinity)
    }
    /// Two tiles of an old flip clock: whole days, and hours on top of them.
    private func flip(_ days: Int, _ date: Date) -> some View {
        let minutes = max(Int((Calendar.current.startOfDay(for: date).timeIntervalSince(now) / 60).rounded(.up)), 0), hours = minutes / 60
        return VStack(spacing: 0) {
            heading
            Spacer(minLength: 0)
            HStack(spacing: wide ? 9 : 6) { Flap(number: hours / 24, word: hours / 24 == 1 ? "day" : "days", wide: wide); Flap(number: hours % 24, word: hours % 24 == 1 ? "hour" : "hours", wide: wide); if wide { Flap(number: minutes % 60, word: minutes % 60 == 1 ? "minute" : "minutes", wide: true) } }
            Spacer(minLength: 0)
        }.padding(16)
    }
    /// The words beside a picture on the long card.
    private func side(_ days: Int, _ date: Date) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            if let icon = style.countIcon, !icon.isEmpty { Image(systemName: icon).font(.system(size: 17, weight: .semibold)).padding(.bottom, 3) }
            Text(name).font(figure(22, .semibold)).lineLimit(2).minimumScaleFactor(0.7)
            Text(date.formatted(.dateTime.weekday(.wide).day().month(.wide))).font(.system(size: 13)).foregroundStyle(pale)
        }.frame(maxWidth: .infinity, alignment: .leading).padding(.trailing, 16)
    }
    /// The number, as large as the card allows.
    private func number(_ days: Int, _ date: Date) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            heading
            Spacer(minLength: 0)
            big(days, 92).frame(height: 78)
            Spacer(minLength: 0)
            HStack { Text(words(days)).font(.system(size: 12, weight: .medium)); Spacer(minLength: 0); Text(date.formatted(.dateTime.day().month())).font(.system(size: 12)).foregroundStyle(pale) }
        }.padding(16)
    }
    /// The sea comes in as the day gets closer, and fills the card on the day itself.
    private func tide(_ days: Int, _ gone: Double) -> some View {
        ZStack(alignment: .topLeading) {
            GeometryReader { g in
                let wheel: CGFloat = 900, top = g.size.height * (0.93 - 0.88 * gone), sea = paint == nil ? mint : ink
                WaterWheel(waves: 34, height: 4).fill(sea.opacity(0.16)).frame(width: wheel, height: wheel).spinBack(150, on).position(x: g.size.width / 2, y: top + wheel / 2 - 6)
                WaterWheel(waves: 42, height: 3).fill(sea.opacity(0.24)).frame(width: wheel, height: wheel).spin(110, on).position(x: g.size.width / 2, y: top + wheel / 2)
            }.clipped()
            VStack(alignment: .leading, spacing: 0) {
                heading
                Spacer(minLength: 0)
                HStack(alignment: .firstTextBaseline, spacing: 6) { big(days, 64); Text(words(days)).font(.system(size: 12, weight: .medium)).fixedSize() }.frame(height: 56)
            }.padding(16)
        }
    }
    /// A bead for each day since you chose the date. The ones that are over are only outlines.
    private func beads(_ days: Int, _ total: Int) -> some View {
        let each = max(1, Int((Double(total) / 50).rounded(.up))), count = max(1, Int((Double(total) / Double(each)).rounded(.up))), left = Int((Double(max(days, 0)) / Double(each)).rounded(.up))
        let across = wide ? (count <= 30 ? 15 : 25) : count <= 14 ? 7 : 10, gap: CGFloat = wide ? 5 : 4, size = ((wide ? 312 : 132) - gap * CGFloat(across - 1)) / CGFloat(across)
        return VStack(alignment: .leading, spacing: 0) {
            heading
            Spacer(minLength: 0)
            HStack(alignment: .firstTextBaseline, spacing: 6) { big(days, 38); Text(words(days)).font(.system(size: 12, weight: .medium)) }.frame(height: 34)
            Spacer(minLength: 0)
            VStack(alignment: .leading, spacing: gap) {
                ForEach(0..<(count + across - 1) / across, id: \.self) { row in
                    HStack(spacing: gap) { ForEach(row * across..<min(count, (row + 1) * across), id: \.self) { i in
                        ZStack {
                            if i < count - left { Circle().strokeBorder(ink.opacity(0.4), lineWidth: 1) } else { Circle().fill(paint == nil ? AnyShapeStyle(lit(orange)) : AnyShapeStyle(ink.opacity(0.9))) }
                            // Today's bead.
                            if i == count - left { Circle().stroke(AngularGradient(colors: [ink.opacity(0), ink], center: .center), lineWidth: 1.2).padding(-1.8).spin(4, on) }
                        }.frame(width: size, height: size)
                    } }
                }
            }
        }.padding(16)
    }
    /// The moon grows to full on the day.
    private func moon(_ days: Int, _ gone: Double, _ date: Date) -> some View {
        let light = paint == nil ? Color(red: 1, green: 0.94, blue: 0.80) : ink
        return VStack(alignment: .leading, spacing: 0) {
            heading
            Spacer(minLength: 0)
            HStack(alignment: .bottom, spacing: 0) {
                VStack(alignment: .leading, spacing: 2) { big(days, abs(days) > 999 ? 27 : abs(days) > 99 ? 36 : 50).fixedSize().frame(width: 66, height: 42, alignment: .bottomLeading); Text(words(days)).font(.system(size: 12, weight: .medium)).fixedSize() }
                Spacer(minLength: 0)
                ZStack {
                    Circle().stroke(AngularGradient(colors: [light.opacity(0), light.opacity(0.7), light.opacity(0)], center: .center), lineWidth: 1).padding(-5).spin(24, on)
                    Circle().fill(light.opacity(0.14))
                    MoonPhase(share: max(gone, 0.04)).fill(light)
                    // Craters, seen on both the dark and the lit side.
                    ForEach([(-9.0, -10.0, 11.0), (8, 4, 15), (-10, 11, 8), (9, -14, 6)], id: \.0) { x, y, s in Circle().fill((paint?.brightness ?? 0) > 0.56 ? .white.opacity(0.16) : .black.opacity(0.12)).frame(width: s, height: s).offset(x: x, y: y) }
                }.frame(width: 58, height: 58).scaleEffect(wide ? 1.55 : 1, anchor: .bottomTrailing).padding(.trailing, wide ? 14 : 4).padding(.bottom, 3)
            }
        }.padding(16)
    }
}
/// One tile, split across the middle. A new number drops in from above.
struct Flap: View {
    let number: Int, word: String; var wide = false
    var body: some View {
        VStack(spacing: 5) {
            ZStack {
                LinearGradient(stops: [.init(color: Color(white: 0.17), location: 0), .init(color: Color(white: 0.115), location: 0.5), .init(color: Color(white: 0.085), location: 0.5), .init(color: Color(white: 0.055), location: 1)], startPoint: .top, endPoint: .bottom)
                Text("\(number)").font(.system(size: (number > 99 ? 40 : 56) * (wide ? 1.22 : 1), weight: .bold).width(.condensed)).monospacedDigit().fixedSize().foregroundStyle(Color(white: 0.80)).id(number).transition(.push(from: .top))
                // The lower leaf is a little darker, below the shadow of the fold.
                VStack(spacing: 0) { Color.clear; LinearGradient(colors: [.black.opacity(0.34), .black.opacity(0.10)], startPoint: .top, endPoint: .bottom) }
                Rectangle().fill(.black).frame(height: 2)
                Rectangle().fill(.white.opacity(0.10)).frame(height: 0.7).offset(y: 1.6)
                // The pins it turns on.
                HStack { pin; Spacer(); pin }
            }
            .frame(width: wide ? 98 : 63, height: wide ? 86 : 76).clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(LinearGradient(colors: [.white.opacity(0.22), .white.opacity(0.03)], startPoint: .top, endPoint: .bottom), lineWidth: 0.8))
            .shadow(color: .black.opacity(0.45), radius: 3, y: 2)
            Text(word).font(.system(size: 11, weight: .medium))
        }
    }
    private var pin: some View { RoundedRectangle(cornerRadius: 1).fill(Color(white: 0.30)).frame(width: 2.5, height: 11) }
}
/// The lit part of a moon, growing from a thin edge on the right to the whole disc.
struct MoonPhase: Shape {
    let share: Double
    func path(in r: CGRect) -> Path {
        var p = Path(); let R = Double(r.width) / 2, cx = Double(r.midX), cy = Double(r.midY)
        for i in 0...60 { let a = (Double(i) / 60 - 0.5) * .pi, q = CGPoint(x: cx + cos(a) * R, y: cy + sin(a) * R); if i == 0 { p.move(to: q) } else { p.addLine(to: q) } }
        for i in (0...60).reversed() { let a = (Double(i) / 60 - 0.5) * .pi; p.addLine(to: CGPoint(x: cx + cos(a) * R * (1 - 2 * share), y: cy + sin(a) * R)) }
        p.closeSubpath(); return p
    }
}

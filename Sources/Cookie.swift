import SwiftUI

/// Today's fortune. The cookie is whole again every morning.
struct Fortune: Codable, Equatable {
    var number = 0, opened: Date?
    static let file = settings.appendingPathComponent("fortune.json")
    static func load() -> Fortune { (try? JSONDecoder().decode(Fortune.self, from: Data(contentsOf: file))) ?? Fortune() }
    func save() throws {
        try FileManager.default.createDirectory(at: settings, withIntermediateDirectories: true)
        try JSONEncoder().encode(self).write(to: Self.file, options: .atomic)
    }
    func isOpen(_ now: Date) -> Bool { opened.map { Calendar.current.isDate($0, inSameDayAs: now) } ?? false }
    /// A tap breaks a whole cookie, or brings a new one.
    mutating func tap(_ now: Date) {
        if isOpen(now) { opened = nil; return }
        opened = now
        var next = number; while next == number { next = Int.random(in: 0..<Self.lines.count) }
        number = next
    }
    var line: String { Self.lines[min(max(number, 0), Self.lines.count - 1)] }
    var lucky: [Int] { var n = UInt64(number + 7), out: [Int] = []; while out.count < 4 { n = n &* 6364136223846793005 &+ 1442695040888963407; let k = Int(n >> 33) % 49 + 1; if !out.contains(k) { out.append(k) } }; return out }
    static let lines = [
        "A small tidy-up today saves a big search tomorrow.", "Someone is about to be glad you called.", "The answer is in the tab you closed.", "Good news travels to people who go outside.",
        "Your next idea will arrive in the shower.", "Finish the easy one first. It counts too.", "A door you forgot about is still open.", "Say yes to the walk.",
        "You are closer than the last mile feels.", "The person you want to impress is already impressed.", "Rest is part of the work.", "Today's detour is next year's good story.",
        "Ask the question everyone else is avoiding.", "Something lost turns up in a coat pocket.", "Drink some water. Fortune favours the hydrated.", "A kind word you said last week is still working.",
        "Try it badly once. The second time is easy.", "An old friend is thinking of you right now.", "The best seat is the one by the window.", "You will soon be very good at something new.",
        "Save your work. Then save it again.", "Lunch will be better than expected.", "What you call luck has been practising with you.", "Leave five minutes early and be surprised.",
        "The plan is fine. Begin.", "Somebody needs exactly what you know.", "A quiet evening will solve a loud problem.", "Your patience is about to pay interest.",
        "Turn it off and on again. This includes you.", "The next stranger you help will remember it.", "You already have enough to start.", "Big things are made of boring Tuesdays.",
        "A song you forgot will find you this week.", "Send it. It was good three drafts ago.", "The mountain looks smaller from the first step.", "Someone younger is learning by watching you.",
        "Keep the receipt, but you won't need it.", "What feels late is often right on time.", "A window seat, a clear sky, a good book: soon.", "You will laugh at this by Friday.",
    ]
}

private let crust = Color(red: 0.93, green: 0.69, blue: 0.38), toast = Color(red: 0.72, green: 0.43, blue: 0.19), paper = Color(red: 0.99, green: 0.97, blue: 0.92), pen = Color(red: 0.70, green: 0.20, blue: 0.17)

struct CookieView: View {
    let f: Fortune, now: Date, on: Bool, wide: Bool
    var body: some View {
        // Every piece stands directly in one stack, so each can move by itself when the tap arrives.
        ZStack { if f.isOpen(now) { opened } else { whole } }
            .frame(maxWidth: .infinity, maxHeight: .infinity).animation(.easeOut(duration: 0.9), value: f.isOpen(now))
    }
    /// Where a piece is at the moment of the break. It moves from there to its own place.
    private struct Start: ViewModifier {
        var x = 0.0, y = 0.0, turn = 0.0, scale = 1.0, wide = 1.0, light = 1.0
        init(x: Double = 0, y: Double = 0, turn: Double = 0, scale: Double = 1, wide: Double = 1, light: Double = 1) { (self.x, self.y, self.turn, self.scale, self.wide, self.light) = (x, y, turn, scale, wide, light) }
        /// For a piece that rests away from the middle: turning and scaling carry it along, so that is taken off.
        init(of rest: CGPoint, at start: CGPoint, turn: Double, scale: Double) {
            let a = turn * .pi / 180, rx = rest.x * scale, ry = rest.y * scale
            self.init(x: start.x - (rx * cos(a) - ry * sin(a)), y: start.y - (rx * sin(a) + ry * cos(a)), turn: turn, scale: scale)
        }
        func body(content: Content) -> some View { content.scaleEffect(x: scale * wide, y: scale).rotationEffect(.degrees(turn)).offset(x: x, y: y).opacity(light) }
    }
    private static func from(_ s: Start, _ a: Animation) -> AnyTransition { .asymmetric(insertion: .modifier(active: s, identity: Start()).animation(a), removal: .opacity.animation(.easeOut(duration: 0.25))) }
    @ViewBuilder private var whole: some View {
        // Warm from the oven: a glow that slowly turns. It flares up as the cookie snaps.
        Circle().fill(AngularGradient(colors: [crust.opacity(0.32), crust.opacity(0.08), crust.opacity(0.26), crust.opacity(0.05), crust.opacity(0.32)], center: .center)).frame(width: 150, height: 150)
            .mask(RadialGradient(colors: [.white, .clear], center: .center, startRadius: 20, endRadius: 75)).spin(26, on).offset(y: -7)
            .transition(.asymmetric(insertion: .opacity, removal: .modifier(active: Start(scale: 2.1, light: 0), identity: Start()).animation(.easeOut(duration: 0.6))))
        Cookie().frame(width: 118, height: 92).drift(1.6, 7, on).offset(y: -7)
            .transition(.asymmetric(insertion: .opacity.animation(.easeOut(duration: 0.4)), removal: .modifier(active: Start(scale: 1.07, light: 0), identity: Start()).animation(.easeIn(duration: 0.09))))
        Text("Tap to open").font(.system(size: 12, weight: .semibold)).offset(y: 58).transition(.opacity.animation(.easeOut(duration: 0.15)))
    }
    @ViewBuilder private var opened: some View {
            Half(left: true).frame(width: 70, height: 84).rotationEffect(.degrees(-16)).offset(x: wide ? -122 : -42, y: wide ? 22 : 40)
                .transition(Self.from(Start(of: CGPoint(x: wide ? -122 : -42, y: wide ? 22 : 40), at: CGPoint(x: -25, y: -8), turn: 20, scale: 0.86), .spring(duration: 0.65, bounce: 0.35).delay(0.08)))
            Half(left: false).frame(width: 70, height: 84).rotationEffect(.degrees(16)).offset(x: wide ? 122 : 42, y: wide ? 22 : 40)
                .transition(Self.from(Start(of: CGPoint(x: wide ? 122 : 42, y: wide ? 22 : 40), at: CGPoint(x: 25, y: -8), turn: -20, scale: 0.86), .spring(duration: 0.65, bounce: 0.35).delay(0.08)))
            // Crumbs.
            Specks(count: 26, inner: 6, outer: 62, seed: 9, tall: 2.4, wide: 2.4).fill(crust.opacity(0.75)).frame(width: 130, height: 130).scaleEffect(x: wide ? 1.7 : 1, y: 0.28).offset(y: 56)
                .transition(Self.from(Start(y: -62, scale: 0.15), .easeIn(duration: 0.5).delay(0.1)))
            VStack(spacing: 5) {
                Text(f.line).font(.system(size: wide ? 15 : 12.5, weight: .medium, design: .serif)).foregroundStyle(Color(white: 0.16)).multilineTextAlignment(.center).minimumScaleFactor(0.7).lineLimit(wide ? 2 : 4)
                Text(f.lucky.map(String.init).joined(separator: "   ")).font(.system(size: 9.5, weight: .semibold, design: .serif)).foregroundStyle(pen)
            }
            .padding(.horizontal, 10).padding(.vertical, 9).frame(width: wide ? 236 : 134).background { Slip().fill(LinearGradient(stops: [.init(color: paper, location: 0), .init(color: Color(red: 0.93, green: 0.90, blue: 0.82), location: 0.49), .init(color: .white, location: 0.51), .init(color: paper, location: 1)], startPoint: .leading, endPoint: .trailing)).shadow(color: .black.opacity(0.35), radius: 4, y: 2) }
            .rotationEffect(.degrees(-1.5)).offset(y: wide ? -16 : -20)
            // The paper comes out rolled up, then opens.
            .transition(Self.from(Start(y: 14, scale: 0.4, wide: 0.02), .spring(duration: 0.7, bounce: 0.2).delay(0.38)))
    }
}
/// Paper torn at both short ends.
private struct Slip: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path(); let n = 9
        p.move(to: CGPoint(x: r.minX, y: r.minY))
        p.addLine(to: CGPoint(x: r.maxX, y: r.minY))
        for i in 1...n { p.addLine(to: CGPoint(x: r.maxX - (i % 2 == 1 ? 2.2 : 0), y: r.minY + r.height * CGFloat(i) / CGFloat(n))) }
        for i in (0..<n).reversed() { p.addLine(to: CGPoint(x: r.minX + (i % 2 == 1 ? 2.2 : 0), y: r.minY + r.height * CGFloat(i) / CGFloat(n))) }
        p.closeSubpath(); return p
    }
}
/// Baked by scripts/cookie.py.
private struct Baked: View {
    let name: String
    private static var kept: [String: NSImage] = [:]
    var body: some View {
        if Self.kept[name] == nil { let _ = Self.kept[name] = Bundle.main.resourceURL.flatMap { NSImage(contentsOf: $0.appendingPathComponent("cookie/\(name).png")) } }
        Image(nsImage: Self.kept[name] ?? NSImage()).resizable().interpolation(.high).scaledToFit()
    }
}
private struct Cookie: View {
    var body: some View {
        ZStack {
            // The end of the paper hangs out of the open side.
            Rectangle().fill(LinearGradient(colors: [Color(red: 0.80, green: 0.74, blue: 0.64), paper], startPoint: .top, endPoint: .center)).frame(width: 13, height: 34)
                .overlay(alignment: .bottom) { HStack(spacing: 2.2) { Capsule().fill(pen.opacity(0.75)).frame(width: 1.1, height: 17); Capsule().fill(pen.opacity(0.5)).frame(width: 1.1, height: 11) }.padding(.bottom, 4) }
                .shadow(color: .black.opacity(0.35), radius: 2, y: 1).rotationEffect(.degrees(24)).offset(x: -47, y: 33)
            Baked(name: "whole").shadow(color: .black.opacity(0.45), radius: 6, y: 5)
        }
    }
}
private struct Half: View {
    let left: Bool
    var body: some View { Baked(name: left ? "left" : "right").shadow(color: .black.opacity(0.45), radius: 4, y: 3) }
}

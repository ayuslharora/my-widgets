import SwiftUI
// Draws the app icon: three small glass widgets with water, a clock and bars.
func c(_ h: UInt32) -> Color { Color(red: Double(h >> 16 & 255) / 255, green: Double(h >> 8 & 255) / 255, blue: Double(h & 255) / 255) }
func down(_ a: UInt32...) -> LinearGradient { LinearGradient(colors: a.map(c), startPoint: .top, endPoint: .bottom) }
struct Tile<C: View>: View {
    let w: CGFloat, h: CGFloat; var r: CGFloat = 78; @ViewBuilder let inside: C
    var body: some View {
        let shape = RoundedRectangle(cornerRadius: r, style: .continuous)
        ZStack { LinearGradient(colors: [.white.opacity(0.26), .white.opacity(0.08)], startPoint: .topLeading, endPoint: .bottomTrailing); inside }
            .frame(width: w, height: h).clipShape(shape)
            .overlay(shape.strokeBorder(LinearGradient(colors: [.white.opacity(0.95), .white.opacity(0.15), .white.opacity(0.35)], startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 6))
            .shadow(color: .black.opacity(0.35), radius: 22, y: 16)
    }
}
struct Wave: Shape {
    let shift: Double, tall: Double, long: Double; var line = false
    func path(in r: CGRect) -> Path {
        var p = Path()
        for x in stride(from: -4.0, through: r.width + 4, by: 4) { let q = CGPoint(x: x, y: tall + sin(x / long * 2 * .pi + shift) * tall); if x < 0 { p.move(to: q) } else { p.addLine(to: q) } }
        if !line { p.addLine(to: CGPoint(x: r.maxX + 4, y: r.maxY)); p.addLine(to: CGPoint(x: -4, y: r.maxY)); p.closeSubpath() }
        return p
    }
}
struct Water: View {
    let height: CGFloat, long: Double, tall: Double
    var body: some View {
        VStack(spacing: 0) { Spacer(minLength: 0); ZStack {
            Wave(shift: 2.5, tall: tall, long: long).fill(c(0x8af0d0).opacity(0.45)).offset(y: -tall * 1.3)
            Wave(shift: 0, tall: tall, long: long).fill(down(0x86f0cb, 0x2fbf9a, 0x118a80))
            Wave(shift: 0, tall: tall, long: long, line: true).stroke(.white.opacity(0.75), lineWidth: 6)
        }.frame(height: height) }
    }
}
struct Drop: View { let d: CGFloat; var body: some View { Circle().fill(down(0xc4ffe9, 0x43cfa8)).frame(width: d) } }
struct Icon: View {
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 186, style: .continuous).fill(down(0x3d4046, 0x17181b, 0x050506))
                .overlay(RadialGradient(colors: [Color.white.opacity(0.16), .clear], center: .init(x: 0.25, y: 0.1), startRadius: 0, endRadius: 620).clipShape(RoundedRectangle(cornerRadius: 186, style: .continuous)))
                .overlay(RoundedRectangle(cornerRadius: 186, style: .continuous).strokeBorder(LinearGradient(colors: [.white.opacity(0.5), .clear], startPoint: .top, endPoint: .center), lineWidth: 5))
                VStack(spacing: 40) {
                    Tile(w: 620, h: 290) { Water(height: 168, long: 420, tall: 20); Drop(d: 40).offset(x: 70, y: -62); Drop(d: 24).offset(x: 134, y: -94) }
                    HStack(spacing: 40) {
                        Tile(w: 290, h: 290) {
                            ForEach(0..<12) { i in Capsule().fill(.white.opacity(i % 3 == 0 ? 1 : 0.5)).frame(width: 9, height: i % 3 == 0 ? 28 : 18).offset(y: -108).rotationEffect(.degrees(Double(i) * 30)) }
                            Capsule().fill(.white).frame(width: 20, height: 82).offset(y: -34).rotationEffect(.degrees(-58)); Capsule().fill(.white).frame(width: 15, height: 112).offset(y: -49).rotationEffect(.degrees(56))
                            Circle().fill(c(0xff9f43)).frame(width: 30)
                        }
                        Tile(w: 290, h: 290) { HStack(alignment: .bottom, spacing: 22) {
                            Capsule().fill(down(0x9df5d8, 0x2fbf9a)).frame(width: 42, height: 84); Capsule().fill(down(0xffd27a, 0xff8f3a)).frame(width: 42, height: 160); Capsule().fill(down(0x9df5d8, 0x2fbf9a)).frame(width: 42, height: 118) } }
                    }
                }
        }.frame(width: 824, height: 824).shadow(color: .black.opacity(0.35), radius: 14, y: 10).frame(width: 1024, height: 1024)
    }
}
@MainActor func draw() throws {
    let set = URL(fileURLWithPath: CommandLine.arguments[1])
    try FileManager.default.createDirectory(at: set, withIntermediateDirectories: true)
    for size in [16, 32, 128, 256, 512] { for scale in [1, 2] {
        let r = ImageRenderer(content: Icon().scaleEffect(CGFloat(size * scale) / 1024).frame(width: CGFloat(size * scale), height: CGFloat(size * scale)))
        try NSBitmapImageRep(cgImage: r.cgImage!).representation(using: .png, properties: [:])!.write(to: set.appendingPathComponent("icon_\(size)x\(size)\(scale == 2 ? "@2x" : "").png"))
    } }
}
try await MainActor.run { try draw() }

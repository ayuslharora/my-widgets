// swiftc Sources/Levels.swift scripts/volumetest.swift -o build/volumetest && build/volumetest
import CoreGraphics
@main struct VolumeTest {
    static func check(_ ok: Bool, _ name: String) { if !ok { fatalError("failed: \(name)") } }
    static func main() {
        check(outerApp("/Applications/Brave Browser.app/Contents/Frameworks/X.framework/Helpers/Brave Browser Helper.app/Contents/MacOS/h") == "/Applications/Brave Browser.app", "helper belongs to its app")
        check(outerApp("/usr/bin/afplay") == nil, "a tool has no app")
        check(Level(value: 0.4).gain == 0.4, "gain")
        check(Level(value: 0.4, muted: true).gain == 0, "muted")
        check(Level().gain == 1 && Level().untouched, "full volume needs no tap")
        check(!Level(value: 1, muted: true).untouched, "muted needs a tap")

        func run(_ input: [Float], _ inCh: Int, _ outCh: Int, _ gain: Float) -> [Float] {
            var out = [Float](repeating: 9, count: input.count / inCh * outCh)
            input.withUnsafeBufferPointer { i in out.withUnsafeMutableBufferPointer { o in mix(i.baseAddress!, inCh, input.count / inCh, o.baseAddress!, outCh, o.count / outCh, gain) } }
            return out
        }
        check(run([1, -1, 0.5, 0.25], 2, 2, 0.5) == [0.5, -0.5, 0.25, 0.125], "stereo")
        check(run([1, -1], 2, 1, 1) == [0], "stereo to mono")
        check(run([1, -1], 2, 4, 1) == [1, -1, 0, 0], "extra speakers stay silent")
        let screen = CGRect(x: 0, y: 0, width: 1280, height: 800), size = CGSize(width: 300, height: 200)
        check(panelFrame(under: CGRect(x: 1000, y: 776, width: 24, height: 24), size, screen) == CGRect(x: 724, y: 572, width: 300, height: 200), "ends where the icon ends, just under it")
        check(panelFrame(under: CGRect(x: 1000, y: 803, width: 24, height: 24), size, screen).maxY == 772, "hidden menu bar: still on screen")
        check(panelFrame(under: CGRect(x: 100, y: 776, width: 24, height: 24), size, screen).minX == 8, "not off the left edge")
        print("ok")
    }
}

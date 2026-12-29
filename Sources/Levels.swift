import CoreGraphics
import Foundation

/// The outermost app that a program sits in, so that helpers count as their app.
func outerApp(_ path: String) -> String? {
    guard let end = path.range(of: ".app/") else { return nil }
    return String(path[..<end.lowerBound]) + ".app"
}

struct Level: Codable, Equatable {
    var value: Float = 1, muted = false
    var gain: Float { muted ? 0 : value }
    /// At full volume the app's sound is left alone.
    var untouched: Bool { !muted && value >= 1 }
}

/// Copies interleaved sound at a new volume. Speakers beyond the first two stay silent.
func mix(_ input: UnsafePointer<Float>, _ inChannels: Int, _ inFrames: Int, _ output: UnsafeMutablePointer<Float>, _ outChannels: Int, _ outFrames: Int, _ gain: Float) {
    for f in 0..<outFrames {
        for c in 0..<outChannels {
            var s: Float = 0
            if f < inFrames {
                if outChannels == 1 { for i in 0..<inChannels { s += input[f * inChannels + i] }; s /= Float(inChannels) }
                else if c < 2 { s = input[f * inChannels + min(c, inChannels - 1)] }
            }
            output[f * outChannels + c] = s * gain
        }
    }
}

/// Where the menu goes: under the icon and ending where it ends, as the Battery menu does.
func panelFrame(under icon: CGRect, _ size: CGSize, _ screen: CGRect) -> CGRect {
    let top = min(icon.minY, screen.maxY - icon.height) - 4        // a hidden menu bar leaves the icon above the screen
    return CGRect(x: max(icon.maxX - size.width, screen.minX + 8), y: top - size.height, width: size.width, height: size.height)
}

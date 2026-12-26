import Foundation

/// Where the planets really are: their direction from the sun, in degrees, from NASA's orbit tables (good from 1800 to 2050).
enum Planets {
    static let names = ["Mercury", "Venus", "Earth", "Mars", "Jupiter", "Saturn", "Uranus", "Neptune"]
    // For each: how stretched the orbit is, mean longitude, longitude of the closest point, and how each changes in a century.
    private static let orbits: [(e: Double, l: Double, w: Double, de: Double, dl: Double, dw: Double)] = [
        (0.20563593, 252.25032350, 77.45779628, 0.00001906, 149472.67411175, 0.16047689),
        (0.00677672, 181.97909950, 131.60246718, -0.00004107, 58517.81538729, 0.00268329),
        (0.01671123, 100.46457166, 102.93768193, -0.00004392, 35999.37244981, 0.32327364),
        (0.09339410, -4.55343205, -23.94362959, 0.00007882, 19140.30268499, 0.44441088),
        (0.04838624, 34.39644051, 14.72847983, -0.00013253, 3034.74612775, 0.21252668),
        (0.05386179, 49.95424423, 92.59887831, -0.00050991, 1222.49362201, -0.41897216),
        (0.04725744, 313.23810451, 170.95427630, -0.00004397, 428.48202785, 0.40805281),
        (0.00859048, -55.12002969, 44.96476227, 0.00005105, 218.45945325, -0.32241464)]
    private static func since2000(_ d: Date) -> Double { d.timeIntervalSince1970 / 86400 + 2440587.5 - 2451545 }
    private static func turn(_ x: Double) -> Double { let r = x.truncatingRemainder(dividingBy: 360); return r < 0 ? r + 360 : r }

    static func angles(_ date: Date) -> [Double] {
        let t = since2000(date) / 36525
        return orbits.map { o in
            let e = o.e + o.de * t, w = o.w + o.dw * t, m = turn(o.l + o.dl * t - w) * .pi / 180
            // A planet is faster when it is closer to the sun. This finds where that puts it.
            var a = m
            for _ in 0..<8 { a -= (a - e * sin(a) - m) / (1 - e * cos(a)) }
            return turn(2 * atan2((1 + e).squareRoot() * sin(a / 2), (1 - e).squareRoot() * cos(a / 2)) * 180 / .pi + w)
        }
    }
    /// The moon's direction from the Earth.
    static func moon(_ date: Date) -> Double {
        let d = since2000(date)
        return turn(218.316 + 13.176396 * d + 6.289 * sin((134.963 + 13.064993 * d) * .pi / 180))
    }
}

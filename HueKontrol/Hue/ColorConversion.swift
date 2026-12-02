import Foundation

/// RGB ⇄ CIE xy ve renk sıcaklığı dönüşümleri (Philips'in önerdiği formüller).
enum ColorConversion {
    static func xy(red: Double, green: Double, blue: Double) -> XY {
        func gamma(_ c: Double) -> Double {
            let v = clamp(c)
            return v > 0.04045 ? pow((v + 0.055) / 1.055, 2.4) : v / 12.92
        }
        let r = gamma(red), g = gamma(green), b = gamma(blue)
        let X = r * 0.664511 + g * 0.154324 + b * 0.162028
        let Y = r * 0.283881 + g * 0.668433 + b * 0.047685
        let Z = r * 0.000088 + g * 0.072310 + b * 0.986039
        let sum = X + Y + Z
        guard sum > 0 else { return XY(x: 0.3227, y: 0.3290) }
        return XY(x: round4(X / sum), y: round4(Y / sum))
    }

    /// Ekranda göstermek için yaklaşık RGB (0...1)
    static func rgb(from xy: XY) -> (Double, Double, Double) {
        guard xy.y > 0 else { return (1, 1, 1) }
        let Y = 1.0
        let X = (Y / xy.y) * xy.x
        let Z = (Y / xy.y) * (1 - xy.x - xy.y)
        var r = X * 1.656492 - Y * 0.354851 - Z * 0.255038
        var g = -X * 0.707196 + Y * 1.655397 + Z * 0.036152
        var b = X * 0.051713 - Y * 0.121364 + Z * 1.011530
        r = max(r, 0); g = max(g, 0); b = max(b, 0)
        let peak = max(r, g, b)
        if peak > 1 { r /= peak; g /= peak; b /= peak }
        func reverseGamma(_ c: Double) -> Double {
            c <= 0.0031308 ? 12.92 * c : 1.055 * pow(c, 1 / 2.4) - 0.055
        }
        return (clamp(reverseGamma(r)), clamp(reverseGamma(g)), clamp(reverseGamma(b)))
    }

    /// Mirek (renk sıcaklığı) → yaklaşık RGB (0...1)
    static func rgb(fromMirek mirek: Int) -> (Double, Double, Double) {
        let kelvin = 1_000_000 / Double(max(mirek, 1))
        let t = kelvin / 100
        let red: Double = t <= 66 ? 255 : 329.698727446 * pow(t - 60, -0.1332047592)
        let green: Double = t <= 66
            ? 99.4708025861 * log(t) - 161.1195681661
            : 288.1221695283 * pow(t - 60, -0.0755148492)
        let blue: Double = t >= 66 ? 255 : (t <= 19 ? 0 : 138.5177312231 * log(t - 10) - 305.0447927307)
        return (clamp(red / 255), clamp(green / 255), clamp(blue / 255))
    }

    private static func clamp(_ v: Double) -> Double { min(max(v, 0), 1) }
    private static func round4(_ v: Double) -> Double { (v * 10_000).rounded() / 10_000 }
}

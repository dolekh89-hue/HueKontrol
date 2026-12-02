import AppIntents
import SwiftUI

/// Hazır renkler. Siri'de "kırmızı yap" gibi komutlar ve rutinler için kullanılır.
enum HueColor: String, AppEnum, Codable, CaseIterable, Sendable {
    case red, orange, yellow, green, cyan, blue, purple, pink, warmWhite, white, coolWhite

    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Renk"

    static let caseDisplayRepresentations: [HueColor: DisplayRepresentation] = [
        .red: "Kırmızı",
        .orange: "Turuncu",
        .yellow: "Sarı",
        .green: "Yeşil",
        .cyan: "Turkuaz",
        .blue: "Mavi",
        .purple: "Mor",
        .pink: "Pembe",
        .warmWhite: "Sıcak beyaz",
        .white: "Beyaz",
        .coolWhite: "Soğuk beyaz"
    ]

    var title: String {
        switch self {
        case .red: return "Kırmızı"
        case .orange: return "Turuncu"
        case .yellow: return "Sarı"
        case .green: return "Yeşil"
        case .cyan: return "Turkuaz"
        case .blue: return "Mavi"
        case .purple: return "Mor"
        case .pink: return "Pembe"
        case .warmWhite: return "Sıcak beyaz"
        case .white: return "Beyaz"
        case .coolWhite: return "Soğuk beyaz"
        }
    }

    var isWhite: Bool { self == .warmWhite || self == .white || self == .coolWhite }

    private var mirek: Int? {
        switch self {
        case .warmWhite: return 454   // ~2200 K
        case .white: return 286       // ~3500 K
        case .coolWhite: return 175   // ~5700 K
        default: return nil
        }
    }

    var rgb: (Double, Double, Double) {
        if let mirek { return ColorConversion.rgb(fromMirek: mirek) }
        switch self {
        case .red: return (1, 0, 0)
        case .orange: return (1, 0.45, 0)
        case .yellow: return (1, 0.85, 0)
        case .green: return (0, 1, 0.1)
        case .cyan: return (0, 0.9, 0.9)
        case .blue: return (0, 0.2, 1)
        case .purple: return (0.55, 0, 1)
        case .pink: return (1, 0.25, 0.6)
        default: return (1, 1, 1)
        }
    }

    var command: LightCommand {
        if let mirek { return LightCommand(on: true, mirek: mirek) }
        let c = rgb
        return LightCommand(on: true, xy: ColorConversion.xy(red: c.0, green: c.1, blue: c.2))
    }

    var swatch: Color {
        let c = rgb
        return Color(red: c.0, green: c.1, blue: c.2)
    }
}

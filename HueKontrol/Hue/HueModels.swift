import Foundation

struct XY: Codable, Hashable, Sendable {
    var x: Double
    var y: Double
}

/// Telefona eklenmiş bir Bluetooth Hue ışığı. `id`, iOS'un bu ışık için verdiği Bluetooth kimliğidir.
struct HueLight: Codable, Identifiable, Hashable, Sendable {
    let id: UUID
    var name: String
    var supportsDimming: Bool
    var supportsTemperature: Bool
    var supportsColor: Bool

    // Son bilinen durum
    var isOn: Bool = false
    var brightness: Double = 100      // 1...100
    var xy: XY? = nil
    var mirek: Int? = nil             // renk modundayken nil
}

/// Bridge olmadığı için odaları uygulamanın kendisi tutar.
struct LightGroup: Codable, Identifiable, Hashable, Sendable {
    var id = UUID()
    var name: String
    var symbol: String = "sofa.fill"
    var lightIDs: [UUID] = []

    static let symbols = [
        "sofa.fill", "bed.double.fill", "fork.knife", "desktopcomputer", "shower.fill",
        "tv.fill", "leaf.fill", "car.fill", "house.fill", "lamp.desk.fill"
    ]
}

/// Siri / rutinler / arayüz için ortak hedef: "all", "light:<uuid>", "group:<uuid>"
enum HueTargetID: Hashable, Sendable {
    case all
    case light(UUID)
    case group(UUID)

    init?(rawValue: String) {
        if rawValue == "all" { self = .all; return }
        let parts = rawValue.split(separator: ":", maxSplits: 1).map(String.init)
        guard parts.count == 2, let uuid = UUID(uuidString: parts[1]) else { return nil }
        switch parts[0] {
        case "light": self = .light(uuid)
        case "group": self = .group(uuid)
        default: return nil
        }
    }

    var rawValue: String {
        switch self {
        case .all: return "all"
        case .light(let id): return "light:\(id.uuidString)"
        case .group(let id): return "group:\(id.uuidString)"
        }
    }
}

/// Bir ışığa gönderilecek değişiklik. nil olan alanlara dokunulmaz.
struct LightCommand: Sendable {
    var on: Bool? = nil
    var brightness: Double? = nil   // 1...100
    var xy: XY? = nil
    var mirek: Int? = nil           // 153 (soğuk) ... 500 (sıcak)
}

/// Işıktan gelen durum bildirimi
enum LightUpdate: Sendable {
    case power(Bool)
    case brightness(Double)
    case mirek(Int?)
    case xy(XY?)
}

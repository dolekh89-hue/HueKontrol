import AppIntents
import Foundation

// MARK: - Işık veya oda (Siri'de "Salon", "Masa lambası", "Tüm ışıklar")

struct HueTargetEntity: AppEntity {
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Işık veya Oda"
    static let defaultQuery = HueTargetQuery()

    /// HueTargetID.rawValue
    let id: String
    let name: String
    let kind: String

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: "\(name)", subtitle: "\(kind)")
    }

    var target: HueTargetID? { HueTargetID(rawValue: id) }

    static func all() -> [HueTargetEntity] {
        let lights = LightRegistry.loadLights()
        guard !lights.isEmpty else { return [] }
        var result = [HueTargetEntity(id: HueTargetID.all.rawValue, name: "Tüm ışıklar", kind: "Ev")]
        result += LightRegistry.loadGroups().map {
            HueTargetEntity(id: HueTargetID.group($0.id).rawValue, name: $0.name, kind: "Oda")
        }
        result += lights.map {
            HueTargetEntity(id: HueTargetID.light($0.id).rawValue, name: $0.name, kind: "Işık")
        }
        return result
    }
}

struct HueTargetQuery: EntityStringQuery {
    func entities(for identifiers: [HueTargetEntity.ID]) async throws -> [HueTargetEntity] {
        HueTargetEntity.all().filter { identifiers.contains($0.id) }
    }

    func entities(matching string: String) async throws -> [HueTargetEntity] {
        HueTargetEntity.all().filter { $0.name.fuzzyContains(string) }
    }

    func suggestedEntities() async throws -> [HueTargetEntity] {
        HueTargetEntity.all()
    }
}

// MARK: - Uygulamadaki rutinler

struct RoutineEntity: AppEntity {
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Rutin"
    static let defaultQuery = RoutineQuery()

    let id: String
    let name: String

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: "\(name)")
    }

    static func all() -> [RoutineEntity] {
        RoutineStorage.load().map { RoutineEntity(id: $0.id.uuidString, name: $0.name) }
    }
}

struct RoutineQuery: EntityStringQuery {
    func entities(for identifiers: [RoutineEntity.ID]) async throws -> [RoutineEntity] {
        RoutineEntity.all().filter { identifiers.contains($0.id) }
    }

    func entities(matching string: String) async throws -> [RoutineEntity] {
        RoutineEntity.all().filter { $0.name.fuzzyContains(string) }
    }

    func suggestedEntities() async throws -> [RoutineEntity] {
        RoutineEntity.all()
    }
}

// MARK: - Türkçe karakterlere duyarsız arama

private extension String {
    func fuzzyContains(_ query: String) -> Bool {
        range(of: query, options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "tr_TR")) != nil
    }
}

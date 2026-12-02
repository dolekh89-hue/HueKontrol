import Foundation

/// Eklenen ışıklar ve uygulama içi odalar. Siri de uygulama açılmadan buradan okur.
enum LightRegistry {
    private static let lightsKey = "lights"
    private static let groupsKey = "groups"

    static func loadLights() -> [HueLight] { load(lightsKey) ?? [] }
    static func saveLights(_ lights: [HueLight]) { save(lights, lightsKey) }

    static func loadGroups() -> [LightGroup] { load(groupsKey) ?? [] }
    static func saveGroups(_ groups: [LightGroup]) { save(groups, groupsKey) }

    fileprivate static func load<T: Decodable>(_ key: String) -> T? {
        guard let data = UserDefaults.standard.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(T.self, from: data)
    }

    fileprivate static func save<T: Encodable>(_ value: T, _ key: String) {
        if let data = try? JSONEncoder().encode(value) {
            UserDefaults.standard.set(data, forKey: key)
        }
    }
}

enum RoutineStorage {
    private static let key = "routines"

    static func load() -> [Routine] { LightRegistry.load(key) ?? [] }
    static func save(_ routines: [Routine]) { LightRegistry.save(routines, key) }
}

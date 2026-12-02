import Foundation

/// Birden fazla ışığı/odayı tek seferde ayarlayan kullanıcı rutini (örn. "Film modu").
struct Routine: Codable, Identifiable, Hashable, Sendable {
    var id = UUID()
    var name: String
    var symbol: String = "sparkles"
    var steps: [RoutineStep] = []

    static let symbols = [
        "sparkles", "moon.stars.fill", "sun.max.fill", "film.fill", "book.fill",
        "fork.knife", "bed.double.fill", "party.popper.fill", "house.fill", "figure.walk"
    ]
}

struct RoutineStep: Codable, Identifiable, Hashable, Sendable {
    var id = UUID()
    /// HueTargetID.rawValue: "all", "light:<uuid>", "group:<uuid>"
    var targetID: String
    var targetName: String
    var turnOn: Bool = true
    /// nil = parlaklığa dokunma
    var brightness: Double? = nil
    /// nil = renge dokunma
    var color: HueColor? = nil
}

/// Arayüz, rutinler ve Siri'nin ortak kullandığı komut katmanı.
@MainActor
enum HueController {
    static func lightIDs(for target: HueTargetID) -> [UUID] {
        switch target {
        case .all: return LightRegistry.loadLights().map(\.id)
        case .light(let id): return [id]
        case .group(let id): return LightRegistry.loadGroups().first { $0.id == id }?.lightIDs ?? []
        }
    }

    /// Komutu hedefteki tüm ışıklara aynı anda gönderir.
    /// Ulaşılamayan ışık sayısını döner; hiçbirine ulaşılamazsa hata fırlatır.
    @discardableResult
    static func perform(_ command: LightCommand, on target: HueTargetID) async throws -> Int {
        try await perform(command, onLights: lightIDs(for: target))
    }

    @discardableResult
    static func perform(_ command: LightCommand, onLights ids: [UUID]) async throws -> Int {
        guard !ids.isEmpty else { throw HueError.notFound("Işık") }
        let errors = await withTaskGroup(of: Error?.self, returning: [Error].self) { group in
            for id in ids {
                group.addTask { @MainActor in
                    do {
                        try await HueController.apply(command, to: id)
                        return nil
                    } catch {
                        return error
                    }
                }
            }
            var collected: [Error] = []
            for await error in group {
                if let error { collected.append(error) }
            }
            return collected
        }
        if errors.count == ids.count, let first = errors.first { throw first }
        return errors.count
    }

    /// Tek bir ışığa komutu sırayla yazar: güç → parlaklık → renk.
    static func apply(_ command: LightCommand, to id: UUID) async throws {
        let ble = HueBLE.shared
        try await ble.connect(id)

        if command.on == false {
            try await ble.write(Data([0]), to: HueGATT.power, on: id)
            return
        }
        if command.on == true {
            try await ble.write(Data([1]), to: HueGATT.power, on: id)
        }
        if let brightness = command.brightness, ble.supports(HueGATT.brightness, on: id) {
            try await ble.write(HueBLE.encodeBrightness(brightness), to: HueGATT.brightness, on: id)
        }
        if let xy = command.xy, ble.supports(HueGATT.xy, on: id) {
            try await ble.write(HueBLE.encodeXY(xy), to: HueGATT.xy, on: id)
        } else if let mirek = command.mirek, ble.supports(HueGATT.temperature, on: id) {
            try await ble.write(HueBLE.encodeMirek(mirek), to: HueGATT.temperature, on: id)
        }
    }

    /// Hedefteki ışıklardan en az biri açık mı?
    static func isOn(_ target: HueTargetID) async throws -> Bool {
        let ids = lightIDs(for: target)
        guard !ids.isEmpty else { throw HueError.notFound("Işık") }
        var reachedAny = false
        var lastError: Error?
        for id in ids {
            do {
                let data = try await HueBLE.shared.read(HueGATT.power, from: id)
                reachedAny = true
                if (data.first ?? 0) != 0 { return true }
            } catch {
                lastError = error
            }
        }
        if !reachedAny, let lastError { throw lastError }
        return false
    }

    @discardableResult
    static func allOff() async throws -> Int {
        try await perform(LightCommand(on: false), on: .all)
    }

    /// Rutini adım adım çalıştırır; ulaşılamayan ışık sayısını döner.
    @discardableResult
    static func run(_ routine: Routine) async throws -> Int {
        var unreachable = 0
        var failedSteps = 0
        var lastError: Error?
        for step in routine.steps {
            do {
                unreachable += try await run(step)
            } catch {
                failedSteps += 1
                lastError = error
            }
        }
        if failedSteps == routine.steps.count, let lastError { throw lastError }
        return unreachable
    }

    static func run(_ step: RoutineStep) async throws -> Int {
        guard let target = HueTargetID(rawValue: step.targetID) else { throw HueError.notFound(step.targetName) }
        var command = step.color?.command ?? LightCommand()
        command.on = step.turnOn
        if step.turnOn {
            command.brightness = step.brightness
        } else {
            command.xy = nil
            command.mirek = nil
        }
        return try await perform(command, on: target)
    }
}

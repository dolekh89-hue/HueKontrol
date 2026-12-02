import Foundation
import Observation
import AppIntents

/// Arayüzün durumu. Değişiklikleri önce ekranda gösterir, sonra ışığa yazar.
@MainActor
@Observable
final class HueStore {
    private(set) var lights: [HueLight]
    private(set) var groups: [LightGroup]
    private(set) var routines: [Routine]
    private(set) var connected: Set<UUID> = []
    private(set) var unreachable: Set<UUID> = []
    private(set) var isRefreshing = false
    var errorMessage: String?

    /// Aynı ışığa giden komutlar sırayla gitsin diye ışık başına zincir
    @ObservationIgnored private var queues: [UUID: Task<Void, Never>] = [:]

    init() {
        lights = LightRegistry.loadLights()
        groups = LightRegistry.loadGroups()
        routines = RoutineStorage.load()

        let ble = HueBLE.shared
        ble.onUpdate = { [weak self] id, update in
            self?.handle(update, for: id)
        }
        ble.onConnectionChange = { [weak self] id, isConnected in
            guard let self else { return }
            if isConnected {
                self.connected.insert(id)
                self.unreachable.remove(id)
            } else {
                self.connected.remove(id)
            }
        }
    }

    // MARK: Durum

    func refresh() async {
        guard !lights.isEmpty, !isRefreshing else { return }
        isRefreshing = true
        defer { isRefreshing = false }
        let ids = lights.map(\.id)
        await withTaskGroup(of: Void.self) { group in
            for id in ids {
                group.addTask { @MainActor in
                    await self.refreshLight(id)
                }
            }
        }
    }

    private func refreshLight(_ id: UUID) async {
        let ble = HueBLE.shared
        do {
            _ = try await ble.read(HueGATT.power, from: id)   // gerekirse bağlanır
            for uuid in [HueGATT.brightness, HueGATT.temperature, HueGATT.xy] where ble.supports(uuid, on: id) {
                _ = try? await ble.read(uuid, from: id)
            }
            unreachable.remove(id)
        } catch {
            unreachable.insert(id)
            if let hueError = error as? HueError {
                switch hueError {
                case .notPaired, .bluetoothOff, .bluetoothUnauthorized, .bluetoothUnsupported:
                    errorMessage = hueError.localizedDescription
                default:
                    break
                }
            }
        }
    }

    func appDidEnterBackground() {
        // Işıkları serbest bırak (başka telefon / Hue uygulaması bağlanabilsin).
        HueBLE.shared.disconnectAll()
    }

    private func handle(_ update: LightUpdate, for id: UUID) {
        guard let index = lights.firstIndex(where: { $0.id == id }) else { return }
        switch update {
        case .power(let on): lights[index].isOn = on
        case .brightness(let value): lights[index].brightness = value
        case .mirek(let mirek): lights[index].mirek = mirek
        case .xy(let xy): if let xy { lights[index].xy = xy }
        }
    }

    // MARK: Sorgular

    func light(_ id: UUID) -> HueLight? { lights.first { $0.id == id } }

    func lights(in group: LightGroup) -> [HueLight] {
        let ids = Set(group.lightIDs)
        return lights.filter { ids.contains($0.id) }
    }

    func isOn(_ group: LightGroup) -> Bool {
        lights(in: group).contains { $0.isOn }
    }

    func brightness(of group: LightGroup) -> Double {
        let onLights = lights(in: group).filter(\.isOn)
        guard !onLights.isEmpty else { return 100 }
        return onLights.map(\.brightness).reduce(0, +) / Double(onLights.count)
    }

    func subtitle(for group: LightGroup) -> String {
        let groupLights = lights(in: group)
        guard !groupLights.isEmpty else { return "Işık yok" }
        let onCount = groupLights.filter(\.isOn).count
        return onCount == 0
            ? "\(groupLights.count) ışık · kapalı"
            : "\(groupLights.count) ışık · \(onCount) açık"
    }

    // MARK: Kontrol

    func setPower(_ on: Bool, lights ids: [UUID]) {
        for id in ids { update(id) { $0.isOn = on } }
        send(LightCommand(on: on), to: ids)
    }

    func setBrightness(_ value: Double, lights ids: [UUID]) {
        for id in ids { update(id) { $0.isOn = true; $0.brightness = value } }
        send(LightCommand(on: true, brightness: value), to: ids)
    }

    func setColor(_ xy: XY, light id: UUID) {
        update(id) { $0.isOn = true; $0.xy = xy; $0.mirek = nil }
        send(LightCommand(on: true, xy: xy), to: [id])
    }

    func apply(_ color: HueColor, to ids: [UUID]) {
        let command = color.command
        for id in ids {
            update(id) { light in
                light.isOn = true
                if let xy = command.xy { light.xy = xy }
                light.mirek = command.mirek
            }
        }
        send(command, to: ids)
    }

    func setAll(_ on: Bool) {
        setPower(on, lights: lights.map(\.id))
    }

    func identify(_ id: UUID) {
        Task {
            do {
                try await HueBLE.shared.write(Data([1]), to: HueGATT.identify, on: id)
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }

    // MARK: Işık yönetimi

    func add(_ light: HueLight) {
        if let index = lights.firstIndex(where: { $0.id == light.id }) {
            lights[index] = light
        } else {
            lights.append(light)
        }
        unreachable.remove(light.id)
        persistLights()
    }

    func rename(_ id: UUID, to name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return }
        update(id) { $0.name = trimmed }
        persistLights()
    }

    func remove(_ id: UUID) {
        lights.removeAll { $0.id == id }
        for index in groups.indices { groups[index].lightIDs.removeAll { $0 == id } }
        persistLights()
        persistGroups()
    }

    // MARK: Odalar

    func save(_ group: LightGroup) {
        if let index = groups.firstIndex(where: { $0.id == group.id }) {
            groups[index] = group
        } else {
            groups.append(group)
        }
        persistGroups()
    }

    func deleteGroups(at offsets: IndexSet) {
        groups.remove(atOffsets: offsets)
        persistGroups()
    }

    // MARK: Rutinler

    func run(_ routine: Routine) {
        Task {
            do {
                let missed = try await HueController.run(routine)
                if missed > 0 { errorMessage = "\(routine.name) çalıştı, \(missed) ışığa ulaşılamadı." }
            } catch {
                errorMessage = error.localizedDescription
            }
            await refresh()
        }
    }

    func save(_ routine: Routine) {
        if let index = routines.firstIndex(where: { $0.id == routine.id }) {
            routines[index] = routine
        } else {
            routines.append(routine)
        }
        persistRoutines()
    }

    func deleteRoutines(at offsets: IndexSet) {
        routines.remove(atOffsets: offsets)
        persistRoutines()
    }

    // MARK: Yardımcılar

    private func send(_ command: LightCommand, to ids: [UUID]) {
        for id in ids {
            let previous = queues[id]
            queues[id] = Task {
                await previous?.value
                do {
                    try await HueController.apply(command, to: id)
                    self.unreachable.remove(id)
                } catch {
                    self.unreachable.insert(id)
                    self.errorMessage = error.localizedDescription
                }
            }
        }
    }

    private func update(_ id: UUID, _ change: (inout HueLight) -> Void) {
        guard let index = lights.firstIndex(where: { $0.id == id }) else { return }
        change(&lights[index])
    }

    private func persistLights() {
        LightRegistry.saveLights(lights)
        HueShortcuts.updateAppShortcutParameters()
    }

    private func persistGroups() {
        LightRegistry.saveGroups(groups)
        HueShortcuts.updateAppShortcutParameters()
    }

    private func persistRoutines() {
        RoutineStorage.save(routines)
        HueShortcuts.updateAppShortcutParameters()
    }
}

import CoreBluetooth
import Foundation

// Hue Bluetooth ışıklarının GATT arayüzü.
// Philips bunu resmi olarak belgelemiyor; değerler açık kaynak HueBLE / bleak
// projelerinin tersine mühendislik notlarıyla aynıdır.
enum HueGATT {
    /// Hue ışıklarının reklam paketinde yayınladığı servis (Signify)
    static let advertisedService = CBUUID(string: "FE0F")
    /// 1 bayt: 0x00 kapalı, 0x01 açık
    static let power = CBUUID(string: "932C32BD-0002-47A2-835A-A8D455B859DD")
    /// 1 bayt: 1...254
    static let brightness = CBUUID(string: "932C32BD-0003-47A2-835A-A8D455B859DD")
    /// 2 bayt little-endian mirek (153...500), renk modundayken 0xFFFF
    static let temperature = CBUUID(string: "932C32BD-0004-47A2-835A-A8D455B859DD")
    /// 4 bayt: x ve y, her biri 16 bit little-endian (0...0xFFFF)
    static let xy = CBUUID(string: "932C32BD-0005-47A2-835A-A8D455B859DD")
    /// 0x01: bir kez yanıp söner
    static let identify = CBUUID(string: "932C32BD-0006-47A2-835A-A8D455B859DD")
    /// Işığın adı (metin)
    static let name = CBUUID(string: "97FE6561-0003-4F62-86E9-B71EE2DA3D22")
}

enum HueError: LocalizedError, CustomLocalizedStringResourceConvertible {
    case bluetoothOff
    case bluetoothUnauthorized
    case bluetoothUnsupported
    case unreachable(String)
    case notPaired(String)
    case timeout
    case notSupported
    case notFound(String)
    case failed(String)

    var errorDescription: String? {
        switch self {
        case .bluetoothOff:
            return "Bluetooth kapalı. Denetim Merkezi'nden aç."
        case .bluetoothUnauthorized:
            return "Bluetooth izni yok. Ayarlar › Hue Kontrol › Bluetooth'u aç."
        case .bluetoothUnsupported:
            return "Bu cihaz Bluetooth LE desteklemiyor."
        case .unreachable(let name):
            return "\(name) bulunamadı. Elektriği açık mı, telefon yakında mı? Hue uygulaması açıksa kapat."
        case .notPaired(let name):
            return "\(name) bu telefonla eşleşmemiş. Işığı eşleştirme moduna alıp tekrar ekle (Ayarlar › Yardım)."
        case .timeout:
            return "Işık zamanında yanıt vermedi."
        case .notSupported:
            return "Bu ışık bu özelliği desteklemiyor."
        case .notFound(let what):
            return "\(what) bulunamadı."
        case .failed(let message):
            return message
        }
    }

    /// Siri'nin hatayı sesli okuyabilmesi için
    var localizedStringResource: LocalizedStringResource {
        "\(errorDescription ?? "Bilinmeyen hata")"
    }
}

struct DiscoveredLight: Identifiable, Hashable, Sendable {
    let id: UUID
    var name: String
    var rssi: Int
}

/// CoreBluetooth'u async/await ile kullanılabilir hale getiren tekil yönetici.
/// Tüm işler ana iş parçacığında yürür (Bluetooth trafiği çok küçük).
@MainActor
final class HueBLE: NSObject {
    static let shared = HueBLE()

    var onDiscover: (@MainActor (DiscoveredLight) -> Void)?
    var onUpdate: (@MainActor (UUID, LightUpdate) -> Void)?
    var onConnectionChange: (@MainActor (UUID, Bool) -> Void)?

    private var central: CBCentralManager?
    private var peripherals: [UUID: CBPeripheral] = [:]
    private var characteristics: [UUID: [CBUUID: CBCharacteristic]] = [:]
    private var lastValues: [String: Data] = [:]
    private var waiters: [String: [Waiter]] = [:]

    private struct Waiter {
        let token: UUID
        let continuation: CheckedContinuation<Void, Error>
    }

    private override init() {
        super.init()
    }

    // MARK: - Hazırlık

    private func ensureReady() async throws -> CBCentralManager {
        let central: CBCentralManager
        if let existing = self.central {
            central = existing
        } else {
            central = CBCentralManager(delegate: self, queue: .main,
                                       options: [CBCentralManagerOptionShowPowerAlertKey: true])
            self.central = central
        }
        if central.state == .unknown || central.state == .resetting {
            try await wait("state", timeout: .seconds(6)) {}
        }
        switch central.state {
        case .poweredOn: return central
        case .poweredOff: throw HueError.bluetoothOff
        case .unauthorized: throw HueError.bluetoothUnauthorized
        case .unsupported: throw HueError.bluetoothUnsupported
        default: throw HueError.timeout
        }
    }

    // MARK: - Tarama

    func startScan() async throws {
        let central = try await ensureReady()
        central.scanForPeripherals(withServices: [HueGATT.advertisedService],
                                   options: [CBCentralManagerScanOptionAllowDuplicatesKey: true])
    }

    func stopScan() {
        central?.stopScan()
    }

    // MARK: - Bağlantı

    func connect(_ id: UUID, timeout: Duration = .seconds(10)) async throws {
        let central = try await ensureReady()
        let peripheral = try self.peripheral(for: id, central: central)

        if peripheral.state != .connected {
            do {
                try await wait("connect:\(id.uuidString)", timeout: timeout, onTimeout: {
                    central.cancelPeripheralConnection(peripheral)
                }) {
                    if peripheral.state != .connecting { central.connect(peripheral) }
                }
            } catch HueError.timeout {
                throw HueError.unreachable(displayName(id))
            }
        }
        if characteristics[id] == nil {
            try await discover(peripheral)
        }
    }

    func disconnectAll() {
        guard let central else { return }
        for peripheral in peripherals.values where peripheral.state != .disconnected {
            central.cancelPeripheralConnection(peripheral)
        }
    }

    func supports(_ uuid: CBUUID, on id: UUID) -> Bool {
        characteristics[id]?[uuid] != nil
    }

    // MARK: - Okuma / yazma

    func write(_ data: Data, to uuid: CBUUID, on id: UUID, timeout: Duration = .seconds(8)) async throws {
        try await connect(id)
        guard let peripheral = peripherals[id], let characteristic = characteristics[id]?[uuid] else {
            throw HueError.notSupported
        }
        if characteristic.properties.contains(.write) {
            try await wait("write:\(id.uuidString):\(uuid.uuidString)", timeout: timeout) {
                peripheral.writeValue(data, for: characteristic, type: .withResponse)
            }
        } else if characteristic.properties.contains(.writeWithoutResponse) {
            peripheral.writeValue(data, for: characteristic, type: .withoutResponse)
        } else {
            throw HueError.notSupported
        }
    }

    func read(_ uuid: CBUUID, from id: UUID, timeout: Duration = .seconds(8)) async throws -> Data {
        try await connect(id)
        guard let peripheral = peripherals[id], let characteristic = characteristics[id]?[uuid] else {
            throw HueError.notSupported
        }
        let key = "\(id.uuidString):\(uuid.uuidString)"
        try await wait("read:\(key)", timeout: timeout) {
            peripheral.readValue(for: characteristic)
        }
        return lastValues[key] ?? Data()
    }

    /// Yeni bir ışığı ilk kez bağlar. Işık eşleşmemişse iOS eşleştirme penceresini gösterir.
    func setUpLight(_ id: UUID, fallbackName: String) async throws -> HueLight {
        try await connect(id, timeout: .seconds(15))
        // Şifreli bir değeri okumak eşleştirmeyi başlatır; kullanıcıya onay için zaman tanı.
        let power = try await read(HueGATT.power, from: id, timeout: .seconds(45))

        var name = fallbackName
        if supports(HueGATT.name, on: id),
           let data = try? await read(HueGATT.name, from: id),
           let text = String(data: data, encoding: .utf8)?
               .trimmingCharacters(in: CharacterSet.controlCharacters.union(.whitespacesAndNewlines)),
           !text.isEmpty {
            name = text
        }

        var light = HueLight(
            id: id,
            name: name,
            supportsDimming: supports(HueGATT.brightness, on: id),
            supportsTemperature: supports(HueGATT.temperature, on: id),
            supportsColor: supports(HueGATT.xy, on: id)
        )
        light.isOn = (power.first ?? 0) != 0
        try? await write(Data([1]), to: HueGATT.identify, on: id)   // "buradayım" diye yanıp söner
        return light
    }

    // MARK: - Kodlama

    static func encodeBrightness(_ percent: Double) -> Data {
        let raw = min(max((percent / 100 * 254).rounded(), 1), 254)
        return Data([UInt8(raw)])
    }

    static func encodeMirek(_ mirek: Int) -> Data {
        let value = UInt16(min(max(mirek, 153), 500))
        return Data([UInt8(value & 0xFF), UInt8(value >> 8)])
    }

    static func encodeXY(_ xy: XY) -> Data {
        let x = UInt16((min(max(xy.x, 0), 1) * 65535).rounded())
        let y = UInt16((min(max(xy.y, 0), 1) * 65535).rounded())
        return Data([UInt8(x & 0xFF), UInt8(x >> 8), UInt8(y & 0xFF), UInt8(y >> 8)])
    }

    static func parse(_ uuid: CBUUID, _ data: Data) -> LightUpdate? {
        let bytes = [UInt8](data)
        switch uuid {
        case HueGATT.power:
            guard let first = bytes.first else { return nil }
            return LightUpdate.power(first != 0)
        case HueGATT.brightness:
            guard let first = bytes.first else { return nil }
            return LightUpdate.brightness(Double(first) / 254 * 100)
        case HueGATT.temperature:
            guard bytes.count >= 2 else { return nil }
            let value = Int(bytes[0]) | (Int(bytes[1]) << 8)
            return LightUpdate.mirek(value == 0xFFFF ? nil : value)
        case HueGATT.xy:
            guard bytes.count >= 4 else { return nil }
            let x = Int(bytes[0]) | (Int(bytes[1]) << 8)
            let y = Int(bytes[2]) | (Int(bytes[3]) << 8)
            if x == 0xFFFF && y == 0xFFFF { return LightUpdate.xy(nil) }
            return LightUpdate.xy(XY(x: Double(x) / 65535, y: Double(y) / 65535))
        default:
            return nil
        }
    }

    // MARK: - Yardımcılar

    private func peripheral(for id: UUID, central: CBCentralManager) throws -> CBPeripheral {
        if let known = peripherals[id] { return known }
        guard let retrieved = central.retrievePeripherals(withIdentifiers: [id]).first else {
            throw HueError.unreachable(displayName(id))
        }
        retrieved.delegate = self
        peripherals[id] = retrieved
        return retrieved
    }

    private func discover(_ peripheral: CBPeripheral) async throws {
        let id = peripheral.identifier
        try await wait("services:\(id.uuidString)") {
            peripheral.discoverServices(nil)
        }
        let services = peripheral.services ?? []
        for service in services {
            try await wait("characteristics:\(id.uuidString):\(service.uuid.uuidString)") {
                peripheral.discoverCharacteristics(nil, for: service)
            }
        }
        var map: [CBUUID: CBCharacteristic] = [:]
        for service in services {
            for characteristic in service.characteristics ?? [] {
                map[characteristic.uuid] = characteristic
            }
        }
        characteristics[id] = map

        // Işık başka yoldan (düğme, başka telefon) değişirse haberimiz olsun.
        for uuid in [HueGATT.power, HueGATT.brightness, HueGATT.temperature, HueGATT.xy] {
            if let characteristic = map[uuid], characteristic.properties.contains(.notify) {
                peripheral.setNotifyValue(true, for: characteristic)
            }
        }
    }

    private func displayName(_ id: UUID) -> String {
        LightRegistry.loadLights().first { $0.id == id }?.name ?? "Işık"
    }

    private func mapError(_ error: Error?, for id: UUID) -> Error? {
        guard let error else { return nil }
        if let attError = error as? CBATTError {
            switch attError.code {
            case .insufficientAuthentication, .insufficientEncryption, .insufficientAuthorization:
                return HueError.notPaired(displayName(id))
            default:
                break
            }
        }
        if let cbError = error as? CBError, cbError.code == .peerRemovedPairingInformation {
            return HueError.notPaired(displayName(id))
        }
        return HueError.failed(error.localizedDescription)
    }

    /// Bir delegate çağrısını bekler. Süre dolarsa `HueError.timeout` fırlatır.
    private func wait(_ key: String,
                      timeout: Duration = .seconds(8),
                      onTimeout: (@MainActor () -> Void)? = nil,
                      start: () -> Void) async throws {
        let token = UUID()
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            waiters[key, default: []].append(Waiter(token: token, continuation: continuation))
            start()
            Task { @MainActor [weak self] in
                try? await Task.sleep(for: timeout)
                guard let self, self.resume(key, token: token, error: HueError.timeout) else { return }
                onTimeout?()
            }
        }
    }

    @discardableResult
    private func resume(_ key: String, token: UUID, error: Error?) -> Bool {
        guard var list = waiters[key], let index = list.firstIndex(where: { $0.token == token }) else { return false }
        let waiter = list.remove(at: index)
        waiters[key] = list.isEmpty ? nil : list
        if let error { waiter.continuation.resume(throwing: error) } else { waiter.continuation.resume() }
        return true
    }

    private func finish(_ key: String, error: Error? = nil) {
        guard let list = waiters.removeValue(forKey: key) else { return }
        for waiter in list {
            if let error { waiter.continuation.resume(throwing: error) } else { waiter.continuation.resume() }
        }
    }

    // MARK: - Delegate olayları (ana iş parçacığında)

    fileprivate func handleState(_ state: CBManagerState) {
        guard state != .unknown, state != .resetting else { return }
        if state != .poweredOn { characteristics.removeAll() }
        finish("state")
    }

    fileprivate func handleDiscover(_ peripheral: CBPeripheral, name: String?, rssi: Int) {
        peripheral.delegate = self
        peripherals[peripheral.identifier] = peripheral
        onDiscover?(DiscoveredLight(id: peripheral.identifier, name: name ?? "Hue ışığı", rssi: rssi))
    }

    fileprivate func handleConnect(_ peripheral: CBPeripheral) {
        finish("connect:\(peripheral.identifier.uuidString)")
        onConnectionChange?(peripheral.identifier, true)
    }

    fileprivate func handleFailToConnect(_ peripheral: CBPeripheral, error: Error?) {
        let id = peripheral.identifier
        finish("connect:\(id.uuidString)", error: mapError(error, for: id) ?? HueError.unreachable(displayName(id)))
    }

    fileprivate func handleDisconnect(_ peripheral: CBPeripheral, error: Error?) {
        let id = peripheral.identifier
        characteristics[id] = nil
        onConnectionChange?(id, false)
        let reason = mapError(error, for: id) ?? HueError.unreachable(displayName(id))
        let pendingKeys = waiters.keys.filter { $0.contains(id.uuidString) }
        for key in pendingKeys { finish(key, error: reason) }
    }

    fileprivate func handleServices(_ peripheral: CBPeripheral, error: Error?) {
        let id = peripheral.identifier
        finish("services:\(id.uuidString)", error: mapError(error, for: id))
    }

    fileprivate func handleCharacteristics(_ peripheral: CBPeripheral, service: CBService, error: Error?) {
        let id = peripheral.identifier
        finish("characteristics:\(id.uuidString):\(service.uuid.uuidString)", error: mapError(error, for: id))
    }

    fileprivate func handleWrite(_ peripheral: CBPeripheral, characteristic: CBCharacteristic, error: Error?) {
        let id = peripheral.identifier
        finish("write:\(id.uuidString):\(characteristic.uuid.uuidString)", error: mapError(error, for: id))
    }

    fileprivate func handleValue(_ peripheral: CBPeripheral, characteristic: CBCharacteristic, error: Error?) {
        let id = peripheral.identifier
        let key = "\(id.uuidString):\(characteristic.uuid.uuidString)"
        if error == nil, let value = characteristic.value {
            lastValues[key] = value
            if let update = Self.parse(characteristic.uuid, value) {
                onUpdate?(id, update)
            }
        }
        finish("read:\(key)", error: mapError(error, for: id))
    }
}

// CoreBluetooth çağrıları `.main` kuyruğunda geldiği için ana aktöre güvenle geçilir.
extension HueBLE: CBCentralManagerDelegate {
    nonisolated func centralManagerDidUpdateState(_ central: CBCentralManager) {
        let state = central.state
        MainActor.assumeIsolated { self.handleState(state) }
    }

    nonisolated func centralManager(_ central: CBCentralManager, didDiscover peripheral: CBPeripheral,
                                    advertisementData: [String: Any], rssi RSSI: NSNumber) {
        let name = (advertisementData[CBAdvertisementDataLocalNameKey] as? String) ?? peripheral.name
        let rssi = RSSI.intValue
        MainActor.assumeIsolated { self.handleDiscover(peripheral, name: name, rssi: rssi) }
    }

    nonisolated func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
        MainActor.assumeIsolated { self.handleConnect(peripheral) }
    }

    nonisolated func centralManager(_ central: CBCentralManager, didFailToConnect peripheral: CBPeripheral,
                                    error: Error?) {
        MainActor.assumeIsolated { self.handleFailToConnect(peripheral, error: error) }
    }

    nonisolated func centralManager(_ central: CBCentralManager, didDisconnectPeripheral peripheral: CBPeripheral,
                                    error: Error?) {
        MainActor.assumeIsolated { self.handleDisconnect(peripheral, error: error) }
    }
}

extension HueBLE: CBPeripheralDelegate {
    nonisolated func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
        MainActor.assumeIsolated { self.handleServices(peripheral, error: error) }
    }

    nonisolated func peripheral(_ peripheral: CBPeripheral, didDiscoverCharacteristicsFor service: CBService,
                                error: Error?) {
        MainActor.assumeIsolated { self.handleCharacteristics(peripheral, service: service, error: error) }
    }

    nonisolated func peripheral(_ peripheral: CBPeripheral, didWriteValueFor characteristic: CBCharacteristic,
                                error: Error?) {
        MainActor.assumeIsolated { self.handleWrite(peripheral, characteristic: characteristic, error: error) }
    }

    nonisolated func peripheral(_ peripheral: CBPeripheral, didUpdateValueFor characteristic: CBCharacteristic,
                                error: Error?) {
        MainActor.assumeIsolated { self.handleValue(peripheral, characteristic: characteristic, error: error) }
    }
}

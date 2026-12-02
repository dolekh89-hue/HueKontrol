import AppIntents
import Foundation

// Bu eylemler Kestirmeler uygulamasında "Hue Kontrol" başlığı altında görünür;
// otomasyonlarda (saat, konum, alarm, NFC, Odak…) ve Eylem butonunda kullanılabilir.
// Not: Işıklar Bluetooth menzilinde (~10 m) olmalı.

private func dialog(_ text: String, missed: Int) -> IntentDialog {
    let full = missed == 0 ? text : "\(text) \(missed) ışığa ulaşılamadı."
    return IntentDialog("\(full)")
}

private func resolve(_ entity: HueTargetEntity) throws -> HueTargetID {
    guard let target = entity.target else { throw HueError.notFound(entity.name) }
    return target
}

struct TurnOnIntent: AppIntent {
    static let title: LocalizedStringResource = "Işığı Aç"
    static let description = IntentDescription("Bir ışığı, odayı ya da tüm ışıkları açar. İstersen parlaklığı da ayarlar.")

    @Parameter(title: "Işık veya oda", requestValueDialog: IntentDialog("Hangi ışık ya da oda?"))
    var target: HueTargetEntity

    @Parameter(title: "Parlaklık (yüzde)")
    var brightness: Int?

    static var parameterSummary: some ParameterSummary {
        Summary("\(\.$target) aç") {
            \.$brightness
        }
    }

    func perform() async throws -> some IntentResult & ProvidesDialog {
        var command = LightCommand(on: true)
        if let brightness { command.brightness = Double(min(max(brightness, 1), 100)) }
        let missed = try await HueController.perform(command, on: try resolve(target))
        return .result(dialog: dialog("\(target.name) açıldı.", missed: missed))
    }
}

struct TurnOffIntent: AppIntent {
    static let title: LocalizedStringResource = "Işığı Kapat"
    static let description = IntentDescription("Bir ışığı, odayı ya da tüm ışıkları kapatır.")

    @Parameter(title: "Işık veya oda", requestValueDialog: IntentDialog("Hangi ışık ya da oda?"))
    var target: HueTargetEntity

    static var parameterSummary: some ParameterSummary {
        Summary("\(\.$target) kapat")
    }

    func perform() async throws -> some IntentResult & ProvidesDialog {
        let missed = try await HueController.perform(LightCommand(on: false), on: try resolve(target))
        return .result(dialog: dialog("\(target.name) kapatıldı.", missed: missed))
    }
}

struct ToggleIntent: AppIntent {
    static let title: LocalizedStringResource = "Işığı Aç/Kapat"
    static let description = IntentDescription("Açıksa kapatır, kapalıysa açar. Eylem butonu için idealdir.")

    @Parameter(title: "Işık veya oda", requestValueDialog: IntentDialog("Hangi ışık ya da oda?"))
    var target: HueTargetEntity

    static var parameterSummary: some ParameterSummary {
        Summary("\(\.$target) aç/kapat")
    }

    func perform() async throws -> some IntentResult & ProvidesDialog {
        let id = try resolve(target)
        let isOn = try await HueController.isOn(id)
        let missed = try await HueController.perform(LightCommand(on: !isOn), on: id)
        return .result(dialog: dialog(isOn ? "\(target.name) kapatıldı." : "\(target.name) açıldı.", missed: missed))
    }
}

struct SetBrightnessIntent: AppIntent {
    static let title: LocalizedStringResource = "Parlaklığı Ayarla"
    static let description = IntentDescription("Işığın veya odanın parlaklığını yüzde olarak ayarlar.")

    @Parameter(title: "Işık veya oda", requestValueDialog: IntentDialog("Hangi ışık ya da oda?"))
    var target: HueTargetEntity

    @Parameter(title: "Parlaklık (yüzde)", requestValueDialog: IntentDialog("Parlaklık yüzde kaç olsun?"))
    var brightness: Int

    static var parameterSummary: some ParameterSummary {
        Summary("\(\.$target) parlaklığını yüzde \(\.$brightness) yap")
    }

    func perform() async throws -> some IntentResult & ProvidesDialog {
        let value = min(max(brightness, 1), 100)
        let missed = try await HueController.perform(LightCommand(on: true, brightness: Double(value)),
                                                     on: try resolve(target))
        return .result(dialog: dialog("\(target.name) parlaklığı yüzde \(value) yapıldı.", missed: missed))
    }
}

struct SetColorIntent: AppIntent {
    static let title: LocalizedStringResource = "Rengi Değiştir"
    static let description = IntentDescription("Işığa veya odaya hazır bir renk ya da beyaz tonu verir.")

    @Parameter(title: "Işık veya oda", requestValueDialog: IntentDialog("Hangi ışık ya da oda?"))
    var target: HueTargetEntity

    @Parameter(title: "Renk", requestValueDialog: IntentDialog("Hangi renk?"))
    var color: HueColor

    static var parameterSummary: some ParameterSummary {
        Summary("\(\.$target) rengini \(\.$color) yap")
    }

    func perform() async throws -> some IntentResult & ProvidesDialog {
        let missed = try await HueController.perform(color.command, on: try resolve(target))
        let colorName = color.title.lowercased(with: Locale(identifier: "tr_TR"))
        return .result(dialog: dialog("\(target.name) \(colorName) yapıldı.", missed: missed))
    }
}

struct RunRoutineIntent: AppIntent {
    static let title: LocalizedStringResource = "Rutini Çalıştır"
    static let description = IntentDescription("Hue Kontrol'de oluşturduğun bir rutini çalıştırır.")

    @Parameter(title: "Rutin", requestValueDialog: IntentDialog("Hangi rutin?"))
    var routine: RoutineEntity

    static var parameterSummary: some ParameterSummary {
        Summary("\(\.$routine) rutinini çalıştır")
    }

    func perform() async throws -> some IntentResult & ProvidesDialog {
        guard let stored = RoutineStorage.load().first(where: { $0.id.uuidString == routine.id }) else {
            throw HueError.notFound("Rutin")
        }
        let missed = try await HueController.run(stored)
        return .result(dialog: dialog("\(stored.name) çalıştırıldı.", missed: missed))
    }
}

struct AllOffIntent: AppIntent {
    static let title: LocalizedStringResource = "Tüm Işıkları Kapat"
    static let description = IntentDescription("Eklediğin bütün Hue ışıklarını kapatır.")

    func perform() async throws -> some IntentResult & ProvidesDialog {
        let missed = try await HueController.allOff()
        return .result(dialog: dialog("Tüm ışıklar kapatıldı.", missed: missed))
    }
}

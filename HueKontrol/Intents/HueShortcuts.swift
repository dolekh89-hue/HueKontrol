import AppIntents

/// Kurulum gerektirmeden Siri'de çalışan cümleler.
/// Not: Apple her cümlede uygulama adının geçmesini zorunlu tutar ("Hue Kontrol ile …").
/// Uygulama adı olmadan konuşmak için README'deki "Kendi cümlen" bölümüne bak.
struct HueShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: TurnOnIntent(),
            phrases: [
                "\(.applicationName) ile \(\.$target) aç",
                "\(.applicationName) ile \(\.$target) ışığını aç",
                "\(.applicationName) \(\.$target) aç",
                "\(.applicationName) ile ışık aç"
            ],
            shortTitle: "Işığı Aç",
            systemImageName: "lightbulb.fill"
        )
        AppShortcut(
            intent: TurnOffIntent(),
            phrases: [
                "\(.applicationName) ile \(\.$target) kapat",
                "\(.applicationName) ile \(\.$target) ışığını kapat",
                "\(.applicationName) \(\.$target) kapat",
                "\(.applicationName) ile ışık kapat"
            ],
            shortTitle: "Işığı Kapat",
            systemImageName: "lightbulb.slash"
        )
        AppShortcut(
            intent: AllOffIntent(),
            phrases: [
                "\(.applicationName) ile tüm ışıkları kapat",
                "\(.applicationName) ile her şeyi kapat",
                "\(.applicationName) iyi geceler"
            ],
            shortTitle: "Hepsini Kapat",
            systemImageName: "moon.zzz.fill"
        )
        AppShortcut(
            intent: SetBrightnessIntent(),
            phrases: [
                "\(.applicationName) ile \(\.$target) parlaklığını ayarla",
                "\(.applicationName) ile parlaklığı ayarla"
            ],
            shortTitle: "Parlaklık",
            systemImageName: "sun.max.fill"
        )
        AppShortcut(
            intent: SetColorIntent(),
            phrases: [
                "\(.applicationName) ile \(\.$target) rengini değiştir",
                "\(.applicationName) ile ışıkları \(\.$color) yap",
                "\(.applicationName) ile renk değiştir"
            ],
            shortTitle: "Renk",
            systemImageName: "paintpalette.fill"
        )
        AppShortcut(
            intent: RunRoutineIntent(),
            phrases: [
                "\(.applicationName) ile \(\.$routine) çalıştır",
                "\(.applicationName) \(\.$routine) rutinini başlat",
                "\(.applicationName) ile rutin çalıştır"
            ],
            shortTitle: "Rutin",
            systemImageName: "sparkles"
        )
    }

    static let shortcutTileColor: ShortcutTileColor = .orange
}

import SwiftUI
import AppIntents

struct SettingsView: View {
    @Environment(HueStore.self) private var store

    private let examples = [
        "Hue Kontrol ile Salon aç",
        "Hue Kontrol ile Masa lambası kapat",
        "Hue Kontrol ile Salon parlaklığını ayarla",
        "Hue Kontrol ile ışıkları mavi yap",
        "Hue Kontrol ile Film modu çalıştır",
        "Hue Kontrol iyi geceler"
    ]

    var body: some View {
        NavigationStack {
            List {
                Section("Durum") {
                    LabeledContent("Eklenen ışık", value: "\(store.lights.count)")
                    LabeledContent("Şu an bağlı", value: "\(store.connected.count)")
                    LabeledContent("Oda", value: "\(store.groups.count)")
                    LabeledContent("Rutin", value: "\(store.routines.count)")
                    Button {
                        Task { await store.refresh() }
                    } label: {
                        HStack {
                            Text("Işıkları yenile")
                            if store.isRefreshing {
                                Spacer()
                                ProgressView()
                            }
                        }
                    }
                }

                Section {
                    ForEach(examples, id: \.self) { example in
                        Text(verbatim: "“\(example)”")
                    }
                    ShortcutsLink()
                        .frame(maxWidth: .infinity)
                } header: {
                    Text("Siri komutları")
                } footer: {
                    Text("Işık ve oda adları uygulamadakiyle aynıdır. Uygulama adını söylemeden konuşmak için Kestirmeler'de kendi cümlenle bir kestirme oluştur (örn. adı “Salonu aç” olan bir kestirme).")
                }

                Section {
                    Label("Kestirmeler uygulamasını aç › Otomasyon", systemImage: "1.circle")
                    Label("+ ile tetikleyici seç: Günün Saati, Varış, Alarm, Odak, NFC…", systemImage: "2.circle")
                    Label("Eylem olarak “Hue Kontrol” altından birini seç", systemImage: "3.circle")
                    Label("“Hemen Çalıştır”ı seç ki sormadan çalışsın", systemImage: "4.circle")
                } header: {
                    Text("Otomasyon kurmak")
                } footer: {
                    Text(verbatim: "Örnek: Hafta içi 07:00'de Yatak odası %30 sıcak beyaz; “Uyku” odağı açılınca tüm ışıkları kapat. Bluetooth kullandığı için otomasyon çalıştığında telefon ışıklara yakın (~10 m) olmalı.")
                }

                Section {
                    Text(verbatim: "• Işıklar Bluetooth ile doğrudan bu telefona bağlanır; Bridge ve internet gerekmez.")
                    Text(verbatim: "• Bir ışık aynı anda tek cihaza bağlanabilir. Hue uygulaması açıksa bu uygulama bağlanamayabilir.")
                    Text(verbatim: "• Uygulama arka plana geçince bağlantıları bırakır; Siri komutu geldiğinde 1–3 saniyede yeniden bağlanır.")
                    Text(verbatim: "• Eşleştirme sorunu: iPhone Ayarlar › Bluetooth › ışık › “Bu Aygıtı Unut”, ardından ışığı eşleştirme moduna alıp tekrar ekle.")
                } header: {
                    Text("Yardım")
                }
                .font(.footnote)
            }
            .navigationTitle("Ayarlar")
        }
    }
}

import SwiftUI
import Observation

/// Yakındaki Hue Bluetooth ışıklarını tarar.
@MainActor
@Observable
final class LightScanner {
    private(set) var found: [DiscoveredLight] = []
    var error: String?

    func start(excluding known: Set<UUID>) {
        found = []
        error = nil
        HueBLE.shared.onDiscover = { [weak self] light in
            guard let self, !known.contains(light.id) else { return }
            if let index = self.found.firstIndex(where: { $0.id == light.id }) {
                self.found[index].rssi = light.rssi
            } else {
                self.found.append(light)
                self.found.sort { $0.rssi > $1.rssi }
            }
        }
        Task {
            do {
                try await HueBLE.shared.startScan()
            } catch {
                self.error = error.localizedDescription
            }
        }
    }

    func stop() {
        HueBLE.shared.stopScan()
        HueBLE.shared.onDiscover = nil
    }
}

struct AddLightView: View {
    @Environment(HueStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var scanner = LightScanner()
    @State private var connectingID: UUID? = nil
    @State private var failure: String? = nil

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Label("Işığın elektriği açık olsun, telefonu ışığa yaklaştır (1–2 m).", systemImage: "1.circle")
                    Label("Listeden ışığa dokun.", systemImage: "2.circle")
                    Label("iOS “Bluetooth Eşleştirme İsteği” gösterirse “Eşleştir”e dokun.", systemImage: "3.circle")
                }

                Section("Yakındaki Hue ışıkları") {
                    if let error = scanner.error {
                        Label(error, systemImage: "exclamationmark.triangle.fill")
                            .foregroundStyle(.orange)
                    } else if scanner.found.isEmpty {
                        HStack(spacing: 10) {
                            ProgressView()
                            Text("Aranıyor…").foregroundStyle(.secondary)
                        }
                    }
                    ForEach(scanner.found) { light in
                        Button {
                            add(light)
                        } label: {
                            HStack(spacing: 12) {
                                Image(systemName: "lightbulb")
                                    .font(.title3)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(light.name).foregroundStyle(Color.primary)
                                    Text(Self.signal(light.rssi))
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                if connectingID == light.id { ProgressView() }
                            }
                        }
                        .disabled(connectingID != nil)
                    }
                }

                if let failure {
                    Section {
                        Label(failure, systemImage: "exclamationmark.triangle.fill")
                            .foregroundStyle(.orange)
                    }
                }

                Section("Işık çıkmıyor ya da eşleşmiyorsa") {
                    Text(verbatim: "• Hue uygulaması açıksa tamamen kapat: ışık aynı anda tek telefona bağlanır.")
                    Text(verbatim: "• Işık yeni değilse eşleştirme moduna al: Hue uygulaması › Ayarlar › Sesli asistanlar › Amazon Alexa veya Google Home › “Keşfedilebilir yap”.")
                    Text(verbatim: "• Ya da ışığı fabrika ayarlarına döndür (Hue uygulaması › ışık › Ayarlar › Sıfırla). Sıfırlanan ışık, elektrik verildikten sonra birkaç dakika eşleştirme modunda kalır.")
                    Text(verbatim: "• Daha önce bu telefonla eşleştiysen ve hata alıyorsan: iPhone Ayarlar › Bluetooth › ışık › “Bu Aygıtı Unut”, sonra tekrar ekle.")
                }
                .font(.footnote)
                .foregroundStyle(.secondary)
            }
            .navigationTitle("Işık ekle")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Kapat") { dismiss() }
                }
            }
            .onAppear { scanner.start(excluding: Set(store.lights.map(\.id))) }
            .onDisappear { scanner.stop() }
        }
    }

    private func add(_ discovered: DiscoveredLight) {
        connectingID = discovered.id
        failure = nil
        Task {
            do {
                let light = try await HueBLE.shared.setUpLight(discovered.id, fallbackName: discovered.name)
                store.add(light)
                connectingID = nil
                dismiss()
            } catch {
                connectingID = nil
                failure = error.localizedDescription
            }
        }
    }

    private static func signal(_ rssi: Int) -> String {
        if rssi >= -60 { return "Sinyal: çok iyi" }
        if rssi >= -75 { return "Sinyal: iyi" }
        return "Sinyal: zayıf, biraz yaklaş"
    }
}

import SwiftUI
import UIKit

struct LightsView: View {
    @Environment(HueStore.self) private var store
    @State private var showingAdd = false

    var body: some View {
        NavigationStack {
            List {
                ErrorBanner()
                if !store.lights.isEmpty {
                    Section {
                        HStack(spacing: 12) {
                            Button {
                                store.setAll(true)
                            } label: {
                                Label("Hepsini aç", systemImage: "lightbulb.fill")
                                    .frame(maxWidth: .infinity)
                            }
                            Button {
                                store.setAll(false)
                            } label: {
                                Label("Hepsini kapat", systemImage: "lightbulb.slash")
                                    .frame(maxWidth: .infinity)
                            }
                        }
                        .buttonStyle(.bordered)
                    }
                    Section("Işıklar") {
                        ForEach(store.lights) { LightRow(light: $0) }
                    }
                }
            }
            .navigationTitle("Işıklar")
            .navigationDestination(for: HueLight.self) { LightDetailView(lightID: $0.id) }
            .refreshable { await store.refresh() }
            .toolbar {
                Button {
                    showingAdd = true
                } label: {
                    Image(systemName: "plus")
                }
                .accessibilityLabel("Işık ekle")
            }
            .overlay {
                if store.lights.isEmpty {
                    ContentUnavailableView {
                        Label("Henüz ışık yok", systemImage: "lightbulb.slash")
                    } description: {
                        Text("Hue ışıklarını Bluetooth ile doğrudan bu telefona ekle. Bridge gerekmez.")
                    } actions: {
                        Button("Işık ekle") { showingAdd = true }
                            .buttonStyle(.borderedProminent)
                    }
                }
            }
            .sheet(isPresented: $showingAdd) {
                AddLightView()
            }
        }
    }
}

struct LightDetailView: View {
    @Environment(HueStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let lightID: UUID
    @State private var customColor: Color = .white
    @State private var colorTask: Task<Void, Never>? = nil
    @State private var renaming = false
    @State private var newName = ""
    @State private var confirmRemove = false

    var body: some View {
        if let light = store.light(lightID) {
            List {
                Section {
                    HStack {
                        Spacer()
                        Image(systemName: light.isOn ? "lightbulb.fill" : "lightbulb")
                            .font(.system(size: 72))
                            .foregroundStyle(light.isOn ? light.displayColor : Color.gray)
                            .shadow(color: light.isOn ? light.displayColor.opacity(0.7) : .clear, radius: 24)
                            .padding(.vertical, 16)
                        Spacer()
                    }
                    .listRowBackground(Color.clear)
                }

                if store.unreachable.contains(light.id) {
                    Section {
                        Label("Şu an ulaşılamıyor. Işığın elektriği açık ve telefon yakında olmalı.",
                              systemImage: "antenna.radiowaves.left.and.right.slash")
                            .font(.footnote)
                            .foregroundStyle(.orange)
                    }
                }

                Section {
                    Toggle("Açık", isOn: Binding(
                        get: { light.isOn },
                        set: { store.setPower($0, lights: [light.id]) }
                    ))
                    if light.supportsDimming {
                        BrightnessSlider(value: light.brightness) { store.setBrightness($0, lights: [light.id]) }
                    }
                }

                if light.supportsColor || light.supportsTemperature {
                    Section(light.supportsColor ? "Hazır renkler" : "Beyaz tonları") {
                        ColorPresetsRow(includeColors: light.supportsColor) {
                            store.apply($0, to: [light.id])
                        }
                    }
                }

                if light.supportsColor {
                    Section {
                        ColorPicker("Özel renk seç", selection: $customColor, supportsOpacity: false)
                    }
                }

                Section {
                    Button {
                        newName = light.name
                        renaming = true
                    } label: {
                        Label("Yeniden adlandır", systemImage: "pencil")
                    }
                    Button {
                        store.identify(light.id)
                    } label: {
                        Label("Yanıp söndür (hangisi olduğunu bul)", systemImage: "sparkle")
                    }
                    Button(role: .destructive) {
                        confirmRemove = true
                    } label: {
                        Label("Işığı uygulamadan kaldır", systemImage: "trash")
                    }
                }
            }
            .navigationTitle(light.name)
            .onChange(of: customColor) { _, newColor in
                // Renk seçici sürüklenirken çok sık değer üretir; kısa bir gecikmeyle gönder.
                colorTask?.cancel()
                colorTask = Task {
                    try? await Task.sleep(for: .milliseconds(250))
                    guard !Task.isCancelled else { return }
                    store.setColor(Self.xy(from: newColor), light: light.id)
                }
            }
            .alert("Yeniden adlandır", isPresented: $renaming) {
                TextField("Ad", text: $newName)
                Button("Kaydet") { store.rename(light.id, to: newName) }
                Button("Vazgeç", role: .cancel) {}
            } message: {
                Text("Siri bu adı kullanır, örn. “Masa lambası”.")
            }
            .confirmationDialog("\(light.name) kaldırılsın mı?", isPresented: $confirmRemove, titleVisibility: .visible) {
                Button("Kaldır", role: .destructive) {
                    store.remove(light.id)
                    dismiss()
                }
            } message: {
                Text("Işık odalardan da çıkarılır. Tamamen unutturmak için iPhone Ayarlar › Bluetooth'tan da kaldırabilirsin.")
            }
        } else {
            ContentUnavailableView("Işık bulunamadı", systemImage: "lightbulb.slash")
        }
    }

    private static func xy(from color: Color) -> XY {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        UIColor(color).getRed(&r, green: &g, blue: &b, alpha: &a)
        return ColorConversion.xy(red: Double(r), green: Double(g), blue: Double(b))
    }
}

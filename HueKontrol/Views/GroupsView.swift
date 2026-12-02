import SwiftUI

/// Uygulama içi odalar (Bridge olmadığı için odaları burada oluşturuyoruz).
struct GroupsView: View {
    @Environment(HueStore.self) private var store
    @State private var editing: LightGroup? = nil

    var body: some View {
        NavigationStack {
            List {
                ErrorBanner()
                ForEach(store.groups) { group in
                    NavigationLink(value: group) { GroupRow(group: group) }
                }
                .onDelete { store.deleteGroups(at: $0) }
            }
            .navigationTitle("Odalar")
            .navigationDestination(for: LightGroup.self) { GroupDetailView(groupID: $0.id) }
            .navigationDestination(for: HueLight.self) { LightDetailView(lightID: $0.id) }
            .refreshable { await store.refresh() }
            .toolbar {
                Button {
                    editing = LightGroup(name: "")
                } label: {
                    Image(systemName: "plus")
                }
                .disabled(store.lights.isEmpty)
                .accessibilityLabel("Yeni oda")
            }
            .overlay {
                if store.groups.isEmpty {
                    ContentUnavailableView {
                        Label("Henüz oda yok", systemImage: "house")
                    } description: {
                        Text(store.lights.isEmpty
                             ? "Önce Işıklar sekmesinden ışık ekle."
                             : "Işıkları odalara topla; Siri'ye “Hue Kontrol ile Salon aç” diyebilirsin.")
                    } actions: {
                        if !store.lights.isEmpty {
                            Button("Oda oluştur") { editing = LightGroup(name: "") }
                                .buttonStyle(.borderedProminent)
                        }
                    }
                }
            }
            .sheet(item: $editing) { group in
                GroupEditorView(group: group)
            }
        }
    }
}

struct GroupRow: View {
    @Environment(HueStore.self) private var store
    let group: LightGroup

    var body: some View {
        let isOn = store.isOn(group)
        HStack(spacing: 12) {
            Image(systemName: group.symbol)
                .font(.title3)
                .foregroundStyle(isOn ? Color.yellow : Color.secondary)
                .frame(width: 30)
            VStack(alignment: .leading, spacing: 2) {
                Text(group.name).font(.headline)
                Text(store.subtitle(for: group))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Toggle("", isOn: Binding(
                get: { isOn },
                set: { store.setPower($0, lights: group.lightIDs) }
            ))
            .labelsHidden()
        }
        .padding(.vertical, 4)
    }
}

struct GroupDetailView: View {
    @Environment(HueStore.self) private var store
    let groupID: UUID
    @State private var editing: LightGroup? = nil

    var body: some View {
        if let group = store.groups.first(where: { $0.id == groupID }) {
            let groupLights = store.lights(in: group)
            List {
                Section {
                    Toggle(isOn: Binding(
                        get: { store.isOn(group) },
                        set: { store.setPower($0, lights: group.lightIDs) }
                    )) {
                        Label("Tümü", systemImage: "power")
                    }
                    if groupLights.contains(where: \.supportsDimming) {
                        BrightnessSlider(value: store.brightness(of: group)) {
                            store.setBrightness($0, lights: group.lightIDs)
                        }
                    }
                }

                if groupLights.contains(where: { $0.supportsColor || $0.supportsTemperature }) {
                    Section("Renk") {
                        ColorPresetsRow(includeColors: groupLights.contains(where: \.supportsColor)) {
                            store.apply($0, to: group.lightIDs)
                        }
                    }
                }

                Section("Işıklar") {
                    ForEach(groupLights) { LightRow(light: $0) }
                }
            }
            .navigationTitle(group.name)
            .toolbar {
                Button("Düzenle") { editing = group }
            }
            .sheet(item: $editing) { group in
                GroupEditorView(group: group)
            }
        } else {
            ContentUnavailableView("Oda bulunamadı", systemImage: "questionmark")
        }
    }
}

struct GroupEditorView: View {
    @Environment(HueStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State var group: LightGroup

    private var canSave: Bool {
        !group.name.trimmingCharacters(in: .whitespaces).isEmpty && !group.lightIDs.isEmpty
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Oda adı (örn. Salon)", text: $group.name)
                    Picker("Simge", selection: $group.symbol) {
                        ForEach(LightGroup.symbols, id: \.self) { symbol in
                            Image(systemName: symbol).tag(symbol)
                        }
                    }
                }
                Section("Bu odadaki ışıklar") {
                    ForEach(store.lights) { light in
                        LightPickerRow(light: light, isSelected: group.lightIDs.contains(light.id)) {
                            if let index = group.lightIDs.firstIndex(of: light.id) {
                                group.lightIDs.remove(at: index)
                            } else {
                                group.lightIDs.append(light.id)
                            }
                        }
                    }
                }
            }
            .navigationTitle(group.name.isEmpty ? "Yeni oda" : group.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Vazgeç") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Kaydet") {
                        group.name = group.name.trimmingCharacters(in: .whitespaces)
                        store.save(group)
                        dismiss()
                    }
                    .disabled(!canSave)
                }
            }
        }
    }
}

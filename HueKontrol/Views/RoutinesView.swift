import SwiftUI

struct RoutinesView: View {
    @Environment(HueStore.self) private var store
    @State private var editing: Routine? = nil

    var body: some View {
        NavigationStack {
            List {
                ErrorBanner()
                ForEach(store.routines) { routine in
                    HStack(spacing: 12) {
                        Image(systemName: routine.symbol)
                            .font(.title3)
                            .foregroundStyle(.tint)
                            .frame(width: 30)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(routine.name).font(.headline)
                            Text("\(routine.steps.count) adım")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Button {
                            store.run(routine)
                        } label: {
                            Image(systemName: "play.fill")
                        }
                        .buttonStyle(.borderedProminent)
                        .accessibilityLabel("\(routine.name) çalıştır")
                    }
                    .contentShape(Rectangle())
                    .onTapGesture { editing = routine }
                }
                .onDelete { store.deleteRoutines(at: $0) }
            }
            .navigationTitle("Rutinler")
            .toolbar {
                Button {
                    editing = Routine(name: "")
                } label: {
                    Image(systemName: "plus")
                }
                .accessibilityLabel("Yeni rutin")
            }
            .overlay {
                if store.routines.isEmpty {
                    ContentUnavailableView {
                        Label("Henüz rutin yok", systemImage: "sparkles")
                    } description: {
                        Text(verbatim: "Birkaç ışığı tek dokunuşla ya da Siri ile ayarlamak için rutin oluştur. Örneğin “Film modu”: salon %20 sıcak beyaz, mutfak kapalı. Kestirmeler otomasyonlarına da bağlanabilir.")
                    } actions: {
                        Button("Rutin oluştur") { editing = Routine(name: "") }
                            .buttonStyle(.borderedProminent)
                    }
                }
            }
            .sheet(item: $editing) { routine in
                RoutineEditorView(routine: routine)
            }
        }
    }
}

struct RoutineEditorView: View {
    @Environment(HueStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State var routine: Routine

    private var canSave: Bool {
        !routine.name.trimmingCharacters(in: .whitespaces).isEmpty && !routine.steps.isEmpty
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Rutin adı (örn. Film modu)", text: $routine.name)
                    Picker("Simge", selection: $routine.symbol) {
                        ForEach(Routine.symbols, id: \.self) { symbol in
                            Image(systemName: symbol).tag(symbol)
                        }
                    }
                }

                Section("Adımlar") {
                    ForEach($routine.steps) { $step in
                        StepEditor(step: $step)
                    }
                    .onDelete { routine.steps.remove(atOffsets: $0) }
                    .onMove { routine.steps.move(fromOffsets: $0, toOffset: $1) }

                    addStepMenu
                }

                Section {
                    Text("Kaydettikten sonra Siri'ye “Hue Kontrol ile \(routine.name.isEmpty ? "Film modu" : routine.name) çalıştır” diyebilir ya da Kestirmeler uygulamasında “Rutini Çalıştır” eylemiyle otomasyona bağlayabilirsin.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle(routine.name.isEmpty ? "Yeni rutin" : routine.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Vazgeç") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Kaydet") {
                        routine.name = routine.name.trimmingCharacters(in: .whitespaces)
                        store.save(routine)
                        dismiss()
                    }
                    .disabled(!canSave)
                }
            }
        }
    }

    private var addStepMenu: some View {
        Menu {
            Button("Tüm ışıklar") { addStep(HueTargetID.all.rawValue, "Tüm ışıklar") }
            if !store.groups.isEmpty {
                Section("Odalar") {
                    ForEach(store.groups) { group in
                        Button(group.name) { addStep(HueTargetID.group(group.id).rawValue, group.name) }
                    }
                }
            }
            Section("Işıklar") {
                ForEach(store.lights) { light in
                    Button(light.name) { addStep(HueTargetID.light(light.id).rawValue, light.name) }
                }
            }
        } label: {
            Label("Adım ekle", systemImage: "plus.circle.fill")
        }
        .disabled(store.lights.isEmpty)
    }

    private func addStep(_ targetID: String, _ name: String) {
        routine.steps.append(RoutineStep(targetID: targetID, targetName: name))
    }
}

struct StepEditor: View {
    @Binding var step: RoutineStep

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label(step.targetName, systemImage: step.targetID.hasPrefix("light:") ? "lightbulb.fill" : "lightbulb.2.fill")
                .font(.headline)

            Picker("Durum", selection: $step.turnOn) {
                Text("Aç").tag(true)
                Text("Kapat").tag(false)
            }
            .pickerStyle(.segmented)

            if step.turnOn {
                Toggle("Parlaklığı ayarla", isOn: Binding(
                    get: { step.brightness != nil },
                    set: { step.brightness = $0 ? 100 : nil }
                ))
                if let brightness = step.brightness {
                    HStack {
                        Slider(value: Binding(get: { brightness }, set: { step.brightness = $0 }), in: 1...100)
                        Text(verbatim: "%\(Int(brightness.rounded()))")
                            .monospacedDigit()
                            .frame(width: 44, alignment: .trailing)
                    }
                }
                Picker("Renk", selection: $step.color) {
                    Text("Değiştirme").tag(HueColor?.none)
                    ForEach(HueColor.allCases, id: \.self) { color in
                        Text(color.title).tag(HueColor?.some(color))
                    }
                }
            }
        }
        .padding(.vertical, 4)
    }
}

import SwiftUI

extension HueLight {
    /// Işığın şu anki rengine yakın bir ekran rengi
    var displayColor: Color {
        let rgb: (Double, Double, Double)
        if let mirek {
            rgb = ColorConversion.rgb(fromMirek: mirek)
        } else if let xy {
            rgb = ColorConversion.rgb(from: xy)
        } else {
            rgb = (1.0, 0.85, 0.6)
        }
        return Color(red: rgb.0, green: rgb.1, blue: rgb.2)
    }
}

/// Hata varsa listenin üstünde küçük bir uyarı gösterir (dokununca kapanır).
struct ErrorBanner: View {
    @Environment(HueStore.self) private var store

    var body: some View {
        if let message = store.errorMessage {
            Section {
                Label(message, systemImage: "exclamationmark.triangle.fill")
                    .font(.footnote)
                    .foregroundStyle(.orange)
                    .onTapGesture { store.errorMessage = nil }
            }
        }
    }
}

/// Parmağı bırakınca komut gönderen parlaklık kaydırıcısı.
struct BrightnessSlider: View {
    let value: Double
    let onCommit: (Double) -> Void
    @State private var dragging: Double? = nil

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "sun.min")
            Slider(
                value: Binding(get: { dragging ?? value }, set: { dragging = $0 }),
                in: 1...100,
                onEditingChanged: { editing in
                    if !editing, let final = dragging {
                        onCommit(final)
                        dragging = nil
                    }
                }
            )
            Image(systemName: "sun.max.fill")
            Text(verbatim: "%\(Int((dragging ?? value).rounded()))")
                .monospacedDigit()
                .frame(width: 44, alignment: .trailing)
        }
        .foregroundStyle(.secondary)
    }
}

struct ColorPresetsRow: View {
    var includeColors = true
    let onSelect: (HueColor) -> Void

    var body: some View {
        let colors = HueColor.allCases.filter { includeColors || $0.isWhite }
        LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 6), spacing: 12) {
            ForEach(colors, id: \.self) { color in
                Button {
                    onSelect(color)
                } label: {
                    Circle()
                        .fill(color.swatch)
                        .frame(width: 38, height: 38)
                        .overlay(Circle().stroke(Color.primary.opacity(0.15)))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(color.title)
            }
        }
        .padding(.vertical, 6)
    }
}

struct LightRow: View {
    @Environment(HueStore.self) private var store
    let light: HueLight

    var body: some View {
        let isUnreachable = store.unreachable.contains(light.id)
        let detail: String = {
            if isUnreachable { return "Ulaşılamıyor" }
            if !light.isOn { return "Kapalı" }
            return light.supportsDimming ? "%\(Int(light.brightness.rounded()))" : "Açık"
        }()
        NavigationLink(value: light) {
            HStack(spacing: 12) {
                Circle()
                    .fill(light.isOn && !isUnreachable ? light.displayColor : Color.gray.opacity(0.3))
                    .frame(width: 28, height: 28)
                    .shadow(color: light.isOn && !isUnreachable ? light.displayColor.opacity(0.6) : .clear, radius: 6)
                VStack(alignment: .leading, spacing: 2) {
                    Text(light.name)
                    Text(detail)
                        .font(.caption)
                        .foregroundStyle(isUnreachable ? Color.orange : Color.secondary)
                }
                Spacer()
                Toggle("", isOn: Binding(
                    get: { light.isOn },
                    set: { store.setPower($0, lights: [light.id]) }
                ))
                .labelsHidden()
            }
        }
    }
}

/// Işık seçme listesi (oda düzenleyicide kullanılır)
struct LightPickerRow: View {
    let light: HueLight
    let isSelected: Bool
    let toggle: () -> Void

    var body: some View {
        Button(action: toggle) {
            HStack {
                Image(systemName: "lightbulb.fill")
                    .foregroundStyle(light.supportsColor ? Color.orange : Color.yellow)
                Text(light.name)
                    .foregroundStyle(Color.primary)
                Spacer()
                if isSelected {
                    Image(systemName: "checkmark")
                        .foregroundStyle(.tint)
                        .fontWeight(.semibold)
                }
            }
        }
    }
}

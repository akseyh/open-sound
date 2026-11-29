import SwiftUI
import AppKit

struct SettingsView: View {
    @EnvironmentObject private var audio: AudioManager
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("İzinler")
                .font(.headline)

            if VolumeKeyMonitor.isTrusted() {
                Label("Accessibility izni verildi", systemImage: "checkmark.circle.fill")
                    .font(.caption)
                    .foregroundStyle(.green)
            } else {
                Text("Ses tuşlarını kontrol etmek için Accessibility izni gerekir.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Button("Accessibility izni ver") {
                    VolumeKeyMonitor.requestAccessIfNeeded()
                    if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
                        NSWorkspace.shared.open(url)
                    }
                }
            }

            Divider()

            Text("Cihaz türleri")
                .font(.headline)

            Text("Otomatik geçiş cihaz türüne göre karar verir. Yanlış tanınan cihazı buradan düzeltin.")
                .font(.caption)
                .foregroundStyle(.secondary)

            ScrollView {
                ForEach(audio.devices) { device in
                    Picker(selection: Binding(
                        get: { audio.kindOverride(for: device) },
                        set: { audio.setKindOverride($0, for: device) }
                    )) {
                        ForEach(DeviceKind.allCases, id: \.self) { kind in
                            Text(kind.rawValue).tag(kind)
                        }
                    } label: {
                        Text(device.name).lineLimit(1)
                    }
                }
            }
            .frame(maxHeight: 260)

            HStack {
                Spacer()
                Button("Kapat") { dismiss() }
                    .keyboardShortcut(.cancelAction)
            }
        }
        .padding(16)
        .frame(width: 380)
    }
}

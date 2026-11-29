import SwiftUI
import AppKit

struct PopoverView: View {
    @EnvironmentObject private var audio: AudioManager
    @EnvironmentObject private var ui: UIState

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("OpenSound", systemImage: "speaker.wave.2")
                    .font(.headline)
                Spacer()
                Button { ui.showingSettings = true } label: {
                    Image(systemName: "gearshape")
                }
                .buttonStyle(.plain)
                .help("Cihaz türlerini ayarla")
            }

            DeviceGroup(
                title: "Çıkış",
                devices: audio.outputDevices,
                direction: .output,
                defaultID: audio.defaultOutputID
            )

            Divider()

            DeviceGroup(
                title: "Giriş",
                devices: audio.inputDevices,
                direction: .input,
                defaultID: audio.defaultInputID
            )

            if audio.usingSoftwareVolume {
                Text("Ses tuşları yazılım seviyesini kontrol eder")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }

            if let error = audio.lastError {
                Text(error)
                    .font(.caption2)
                    .foregroundStyle(.red)
            }

            Divider()

            HStack {
                Spacer()
                Button {
                    NSApp.terminate(nil)
                } label: {
                    Label("OpenSound'dan Çık", systemImage: "power")
                }
                .keyboardShortcut("q", modifiers: .command)
            }
        }
        .padding(14)
        .frame(width: 330)
        .sheet(isPresented: Binding(
            get: { ui.showingSettings },
            set: { ui.showingSettings = $0 }
        )) {
            SettingsView()
                .environmentObject(audio)
        }
    }
}

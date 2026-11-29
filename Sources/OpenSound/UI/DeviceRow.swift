import SwiftUI

struct DeviceRow: View {
    let device: AudioDevice
    let direction: DeviceDirection
    let isDefault: Bool

    @EnvironmentObject private var audio: AudioManager

    private var currentVolume: Float { audio.volume(for: device, direction: direction) }

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: isDefault ? symbolFilled : symbol)
                .foregroundStyle(isDefault ? Color.accentColor : Color.secondary)
                .frame(width: 18)

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 4) {
                    Text(device.name)
                        .font(.caption)
                        .lineLimit(1)
                    if isDefault {
                        Image(systemName: "checkmark")
                            .font(.caption2)
                            .foregroundStyle(Color.accentColor)
                    }
                }

                if audio.canControlVolume(for: device, direction: direction) {
                    HStack(spacing: 6) {
                        Slider(value: Binding(
                            get: { currentVolume },
                            set: { audio.setVolume($0, for: device, direction: direction) }
                        ), in: 0...1)

                        Button { audio.toggleMute(for: device, direction: direction) } label: {
                            Image(systemName: currentVolume < 0.001 ? "speaker.slash" : "speaker.wave.1")
                        }
                        .buttonStyle(.plain)
                        .help(currentVolume < 0.001 ? "Sesi geri getir" : "Sessize al")
                    }
                } else {
                    Text("Ses bu cihazda macOS üzerinden ayarlanamıyor")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding(.vertical, 2)
    }

    private var symbol: String {
        switch audio.resolvedKind(device) {
        case .headphones: return "headphones"
        case .monitor: return "display"
        case .microphone: return "mic"
        case .builtIn: return "laptopcomputer"
        case .other, .auto: return "speaker.wave.2"
        }
    }

    private var symbolFilled: String {
        switch audio.resolvedKind(device) {
        case .headphones: return "headphones"
        case .monitor: return "display"
        case .microphone: return "mic"
        case .builtIn: return "laptopcomputer"
        case .other, .auto: return "speaker.wave.2.fill"
        }
    }
}

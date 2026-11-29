import SwiftUI
import CoreAudio

struct DeviceGroup: View {
    let title: String
    let devices: [AudioDevice]
    let direction: DeviceDirection
    let defaultID: AudioObjectID

    @EnvironmentObject private var audio: AudioManager

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)

            if devices.isEmpty {
                Text("Cihaz bulunamadı")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                Picker("", selection: Binding(
                    get: { defaultID },
                    set: { newID in
                        guard let device = devices.first(where: { $0.id == newID }) else { return }
                        if direction == .output {
                            audio.selectOutput(device)
                        } else {
                            audio.selectInput(device)
                        }
                    }
                )) {
                    ForEach(devices) { device in
                        Text(device.name).tag(device.id)
                    }
                }
                .pickerStyle(.menu)
                .labelsHidden()

                ForEach(devices) { device in
                    DeviceRow(
                        device: device,
                        direction: direction,
                        isDefault: device.id == defaultID
                    )
                }
            }
        }
    }
}

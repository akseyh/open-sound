import Foundation
import CoreAudio

enum DeviceKind: String, CaseIterable, Hashable {
    case auto = "Otomatik"
    case builtIn = "Dahili"
    case headphones = "Kulaklık"
    case monitor = "Monitör"
    case microphone = "Mikrofon"
    case other = "Diğer"
}

enum DeviceDirection: Hashable {
    case input
    case output
}

struct AudioDevice: Identifiable, Hashable {
    let id: AudioObjectID
    let uid: String
    let name: String
    let transport: UInt32
    let directions: Set<DeviceDirection>
    let outputChannel: UInt32?
    let inputChannel: UInt32?

    var isInput: Bool { directions.contains(.input) }
    var isOutput: Bool { directions.contains(.output) }

    func hasVolume(for direction: DeviceDirection) -> Bool {
        switch direction {
        case .output: return outputChannel != nil
        case .input: return inputChannel != nil
        }
    }
}

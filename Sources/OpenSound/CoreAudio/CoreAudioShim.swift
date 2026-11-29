import Foundation
import CoreAudio

enum CoreAudioShim {
    static let systemObjectID = AudioObjectID(kAudioObjectSystemObject)

    static func address(
        _ selector: AudioObjectPropertySelector,
        scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal,
        element: AudioObjectPropertyElement = kAudioObjectPropertyElementMain
    ) -> AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(mSelector: selector, mScope: scope, mElement: element)
    }

    static func objectIDs(_ objectID: AudioObjectID, selector: AudioObjectPropertySelector) -> [AudioObjectID] {
        var addr = address(selector)
        var size: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(objectID, &addr, 0, nil, &size) == noErr, size > 0 else { return [] }
        var ids = [AudioObjectID](repeating: 0, count: Int(size) / MemoryLayout<AudioObjectID>.size)
        let status = AudioObjectGetPropertyData(objectID, &addr, 0, nil, &size, &ids)
        return status == noErr ? ids : []
    }

    static func string(_ objectID: AudioObjectID, selector: AudioObjectPropertySelector) -> String? {
        var addr = address(selector)
        var size = UInt32(MemoryLayout<Unmanaged<CFString>?>.size)
        var value: Unmanaged<CFString>?
        let status = withUnsafeMutablePointer(to: &value) { pointer in
            AudioObjectGetPropertyData(objectID, &addr, 0, nil, &size, pointer)
        }
        guard status == noErr, let value else { return nil }
        return value.takeRetainedValue() as String
    }

    static func number<T: FixedWidthInteger>(_ objectID: AudioObjectID, selector: AudioObjectPropertySelector) -> T? {
        var addr = address(selector)
        var size = UInt32(MemoryLayout<T>.size)
        var value = T.zero
        let status = withUnsafeMutablePointer(to: &value) { pointer in
            AudioObjectGetPropertyData(objectID, &addr, 0, nil, &size, pointer)
        }
        return status == noErr ? value : nil
    }

    static func id(_ objectID: AudioObjectID, selector: AudioObjectPropertySelector) -> AudioObjectID? {
        var addr = address(selector)
        var size = UInt32(MemoryLayout<AudioObjectID>.size)
        var value: AudioObjectID = 0
        let status = withUnsafeMutablePointer(to: &value) { pointer in
            AudioObjectGetPropertyData(objectID, &addr, 0, nil, &size, pointer)
        }
        return status == noErr ? value : nil
    }

    static func setID(_ objectID: AudioObjectID, selector: AudioObjectPropertySelector, value: AudioObjectID) -> OSStatus {
        var addr = address(selector)
        var v = value
        return withUnsafePointer(to: &v) { pointer in
            AudioObjectSetPropertyData(objectID, &addr, 0, nil, UInt32(MemoryLayout<AudioObjectID>.size), pointer)
        }
    }

    static func hasStreams(_ objectID: AudioObjectID, scope: AudioObjectPropertyScope) -> Bool {
        var addr = address(kAudioDevicePropertyStreams, scope: scope)
        var size: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(objectID, &addr, 0, nil, &size) == noErr else { return false }
        return size > 0
    }

    static func volumeChannel(for deviceID: AudioObjectID, scope: AudioObjectPropertyScope) -> UInt32? {
        for channel in [UInt32(0), 1, 2] {
            var addr = address(kAudioDevicePropertyVolumeScalar, scope: scope, element: channel)
            var size = UInt32(MemoryLayout<Float32>.size)
            var value: Float32 = 0
            let status = withUnsafeMutablePointer(to: &value) { pointer in
                AudioObjectGetPropertyData(deviceID, &addr, 0, nil, &size, pointer)
            }
            if status == noErr { return channel }
        }
        return nil
    }

    static func volume(for deviceID: AudioObjectID, scope: AudioObjectPropertyScope, channel: UInt32) -> Float? {
        var addr = address(kAudioDevicePropertyVolumeScalar, scope: scope, element: channel)
        var size = UInt32(MemoryLayout<Float32>.size)
        var value: Float32 = 0
        let status = withUnsafeMutablePointer(to: &value) { pointer in
            AudioObjectGetPropertyData(deviceID, &addr, 0, nil, &size, pointer)
        }
        return status == noErr ? value : nil
    }

    static func setVolume(_ value: Float, for deviceID: AudioObjectID, scope: AudioObjectPropertyScope, channel: UInt32) -> OSStatus {
        var addr = address(kAudioDevicePropertyVolumeScalar, scope: scope, element: channel)
        var v = value
        return withUnsafePointer(to: &v) { pointer in
            AudioObjectSetPropertyData(deviceID, &addr, 0, nil, UInt32(MemoryLayout<Float32>.size), pointer)
        }
    }
}

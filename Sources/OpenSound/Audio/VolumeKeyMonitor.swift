import Foundation
import AppKit
import ApplicationServices
import CoreGraphics

/// Sistem ses tuşlarını izler ve engeller. Accessibility izni gerekir.
final class VolumeKeyMonitor {
    enum Key {
        case up
        case down
        case mute
    }

    /// NSEvent.Type.systemDefined / NX_SYSDEFINED
    private static let systemDefinedType = CGEventType(rawValue: 14)!
    /// macOS, ses tuşlarının data1 değerini bu özel CGEvent alanında taşıyor.
    private static let data1Field = CGEventField(rawValue: 149)!

    private var eventTap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?
    private let handler: (Key) -> Void

    init(handler: @escaping (Key) -> Void) {
        self.handler = handler
    }

    static func isTrusted() -> Bool {
        let promptKey = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
        return AXIsProcessTrustedWithOptions([promptKey: false] as CFDictionary)
    }

    static func requestAccessIfNeeded() {
        let promptKey = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
        _ = AXIsProcessTrustedWithOptions([promptKey: true] as CFDictionary)
    }

    func start() {
        guard eventTap == nil else { return }

        let mask: CGEventMask = 1 << Self.systemDefinedType.rawValue
        let userInfo = Unmanaged.passUnretained(self).toOpaque()
        guard let tap = CGEvent.tapCreate(
            tap: .cghidEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: mask,
            callback: { _, _, event, refcon in
                guard let refcon else { return Unmanaged.passUnretained(event) }
                let monitor = Unmanaged<VolumeKeyMonitor>.fromOpaque(refcon).takeUnretainedValue()
                guard let key = monitor.key(from: event) else { return Unmanaged.passUnretained(event) }
                DispatchQueue.main.async { monitor.handler(key) }
                return nil // sistemin kendi ses işlemini engelle
            },
            userInfo: userInfo
        ) else { return }

        eventTap = tap
        let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        runLoopSource = source
        CGEvent.tapEnable(tap: tap, enable: true)
    }

    func stop() {
        if let eventTap {
            CGEvent.tapEnable(tap: eventTap, enable: false)
            if let runLoopSource {
                CFRunLoopRemoveSource(CFRunLoopGetMain(), runLoopSource, .commonModes)
            }
            CFMachPortInvalidate(eventTap)
        }
        eventTap = nil
        runLoopSource = nil
    }

    private func key(from event: CGEvent) -> Key? {
        guard event.type == Self.systemDefinedType else { return nil }

        let data1 = event.getIntegerValueField(Self.data1Field)
        let keyCode = (data1 & 0xFFFF0000) >> 16
        let keyState = (data1 & 0x0000FF00) >> 8
        guard keyState == 0x0A else { return nil } // NX_KEYDOWN

        switch keyCode {
        case 0: return .up    // NX_KEYTYPE_SOUND_UP
        case 1: return .down  // NX_KEYTYPE_SOUND_DOWN
        case 7: return .mute  // NX_KEYTYPE_MUTE
        default: return nil
        }
    }
}

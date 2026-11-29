import Foundation
import CoreAudio
import AVFoundation

/// Donanım ses kontrolü olmayan çıkışlar için yazılım kazancı uygular.
/// Diğer uygulamaların sesini process tap ile yakalar, private aggregate
/// üzerinden gerçek çıkış aygıtına gain uygulayarak gönderir.
final class SoftwareVolumeEngine {
    static let shared = SoftwareVolumeEngine()

    private(set) var isActive = false
    private(set) var error: String?

    private var tapID: AudioObjectID = 0
    private var aggregateID: AudioObjectID = 0
    private var ioProcID: AudioDeviceIOProcID?
    private var outputUID: String?
    private var gain: Float = 1.0
    private var isStarting = false

    func setGain(_ value: Float) {
        gain = min(max(value, 0), 1)
    }

    func start(outputUID: String) {
        guard !isActive, !isStarting else { return }
        guard #available(macOS 14.2, *) else {
            error = "Yazılım ses kontrolü macOS 14.2 veya üzeri gerektirir."
            return
        }

        isStarting = true
        defer { isStarting = false }

        // Tap, kendi sesimizi geri besleme yapmamak için bizi dışarıda bırakır.
        var selfPID = pid_t(getpid())
        var processObject: AudioObjectID = 0
        var translateAddress = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyTranslatePIDToProcessObject,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        var translateSize = UInt32(MemoryLayout<AudioObjectID>.size)
        _ = withUnsafePointer(to: &selfPID) { pidPointer in
            withUnsafeMutablePointer(to: &processObject) { objectPointer in
                AudioObjectGetPropertyData(
                    AudioObjectID(kAudioObjectSystemObject),
                    &translateAddress,
                    UInt32(MemoryLayout<pid_t>.size),
                    pidPointer,
                    &translateSize,
                    objectPointer
                )
            }
        }

        let description = CATapDescription(__stereoGlobalTapButExcludeProcesses: [] as [NSNumber])
        description.name = "OpenSound"
        description.isPrivate = true
        description.isExclusive = true
        if processObject != 0 {
            description.__processes = [NSNumber(value: processObject)]
        }
        description.muteBehavior = .muted
        if #available(macOS 26.0, *) {
            description.bundleIDs = [Bundle.main.bundleIdentifier ?? "io.github.akseyh.opensound"]
        }

        let tapStatus = AudioHardwareCreateProcessTap(description, &tapID)
        guard tapStatus == noErr else {
            error = "Ses yakalama oluşturulamadı (\(tapStatus)). Sistem sesi erişimi izni gerekebilir."
            cleanupAudioObjects()
            return
        }

        let aggregate: [String: Any] = [
            kAudioAggregateDeviceNameKey as String: "OpenSound",
            kAudioAggregateDeviceUIDKey as String: "io.github.akseyh.opensound.tap",
            kAudioAggregateDeviceIsPrivateKey as String: true,
            kAudioAggregateDeviceIsStackedKey as String: false,
            kAudioAggregateDeviceMainSubDeviceKey as String: outputUID,
            kAudioAggregateDeviceSubDeviceListKey as String: [
                [kAudioSubDeviceUIDKey as String: outputUID]
            ],
            kAudioAggregateDeviceTapListKey as String: [
                [
                    kAudioSubTapUIDKey as String: description.uuid.uuidString,
                    kAudioSubTapDriftCompensationKey as String: true
                ]
            ]
        ]

        let aggregateStatus = AudioHardwareCreateAggregateDevice(aggregate as CFDictionary, &aggregateID)
        guard aggregateStatus == noErr else {
            error = "Ses aygıtı oluşturulamadı (\(aggregateStatus))."
            cleanupAudioObjects()
            return
        }

        let procStatus = AudioDeviceCreateIOProcIDWithBlock(&ioProcID, aggregateID, DispatchQueue.global(qos: .userInitiated)) {
            [weak self] _, inputData, _, outputData, _ in
            guard let self else { return }
            self.render(input: inputData, output: outputData)
        }
        guard procStatus == noErr, let ioProcID else {
            error = "Ses işleyicisi kurulamadı (\(procStatus))."
            cleanupAudioObjects()
            return
        }

        let startStatus = AudioDeviceStart(aggregateID, ioProcID)
        guard startStatus == noErr else {
            error = "Ses başlatılamadı (\(startStatus))."
            cleanupAudioObjects()
            return
        }

        self.outputUID = outputUID
        isActive = true
        error = nil
    }

    func stop() {
        if let ioProcID, aggregateID != 0 {
            AudioDeviceStop(aggregateID, ioProcID)
            AudioDeviceDestroyIOProcID(aggregateID, ioProcID)
        }
        ioProcID = nil
        cleanupAudioObjects()
        outputUID = nil
        isActive = false
    }

    func isConfigured(for uid: String) -> Bool {
        isActive && outputUID == uid
    }

    private func render(input: UnsafePointer<AudioBufferList>, output: UnsafeMutablePointer<AudioBufferList>) {
        let count = Int(min(input.pointee.mNumberBuffers, output.pointee.mNumberBuffers))
        let currentGain = gain

        let bufferOffset = MemoryLayout<AudioBufferList>.offset(of: \.mBuffers) ?? 8
        let inputBuffers = UnsafeBufferPointer(
            start: UnsafeRawPointer(input).advanced(by: bufferOffset).assumingMemoryBound(to: AudioBuffer.self),
            count: count
        )
        let outputBuffers = UnsafeBufferPointer(
            start: UnsafeRawPointer(output).advanced(by: bufferOffset).assumingMemoryBound(to: AudioBuffer.self),
            count: count
        )

        for index in 0..<count {
            let inBuffer = inputBuffers[index]
            let outBuffer = outputBuffers[index]
            guard let source = inBuffer.mData, let destination = outBuffer.mData else { continue }

            let samples = min(Int(inBuffer.mDataByteSize), Int(outBuffer.mDataByteSize)) / MemoryLayout<Float32>.size
            let src = source.assumingMemoryBound(to: Float32.self)
            let dst = destination.assumingMemoryBound(to: Float32.self)
            for sample in 0..<samples {
                dst[sample] = src[sample] * currentGain
            }
            if Int(outBuffer.mDataByteSize) / MemoryLayout<Float32>.size > samples {
                let total = Int(outBuffer.mDataByteSize) / MemoryLayout<Float32>.size
                for sample in samples..<total { dst[sample] = 0 }
            }
        }
    }

    private func cleanupAudioObjects() {
        if aggregateID != 0 {
            AudioHardwareDestroyAggregateDevice(aggregateID)
            aggregateID = 0
        }
        if tapID != 0 {
            if #available(macOS 14.2, *) {
                AudioHardwareDestroyProcessTap(tapID)
            }
            tapID = 0
        }
    }
}

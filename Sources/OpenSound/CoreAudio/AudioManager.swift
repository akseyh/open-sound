import Foundation
import CoreAudio
import Combine
import AppKit

final class AudioManager: ObservableObject {
    static let shared = AudioManager()

    @Published private(set) var devices: [AudioDevice] = []
    @Published private(set) var defaultOutputID: AudioObjectID = 0
    @Published private(set) var defaultInputID: AudioObjectID = 0
    @Published private(set) var lastError: String?
    @Published private(set) var usingSoftwareVolume = false
    @Published private(set) var softwareGain: Float = 1.0

    private var volumes: [String: Float] = [:]
    private var kindOverrides: [String: String] = [:]
    private var preMute: [String: Float] = [:]
    private var firstSeen: [AudioObjectID: Date] = [:]
    private var listeners: [(AudioObjectPropertyAddress, AudioObjectPropertyListenerBlock)] = []
    private var debounce: DispatchWorkItem?
    private var pendingPolicy = false
    private var pendingPolicyEvenIfUnchanged = false
    private var knownDeviceUIDs: Set<String> = []
    private var manualOutputUID: String?
    private var manualInputUID: String?

    private let softwareEngine = SoftwareVolumeEngine.shared
    private var keyMonitor: VolumeKeyMonitor?
    private var lastSoftwareOutputID: AudioObjectID = 0

    private static let volumesKey = "opensound.volumes.v1"
    private static let kindsKey = "opensound.kinds.v1"
    private static let softwareGainKey = "opensound.software.gain.v1"
    private static let manualOutputKey = "opensound.manual.output.v1"
    private static let manualInputKey = "opensound.manual.input.v1"

    var outputDevices: [AudioDevice] { devices.filter(\.isOutput) }
    var inputDevices: [AudioDevice] { devices.filter(\.isInput) }

    private init() {
        volumes = Self.loadVolumes()
        kindOverrides = Self.loadKinds()
        softwareGain = UserDefaults.standard.object(forKey: Self.softwareGainKey) as? Float ?? 1.0
        manualOutputUID = UserDefaults.standard.string(forKey: Self.manualOutputKey)
        manualInputUID = UserDefaults.standard.string(forKey: Self.manualInputKey)
        softwareEngine.setGain(softwareGain)
        refreshDevices()
        installListeners()

        keyMonitor = VolumeKeyMonitor { [weak self] key in
            DispatchQueue.main.async { self?.handleVolumeKey(key) }
        }
        keyMonitor?.start()
        VolumeKeyMonitor.requestAccessIfNeeded()

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(appWillTerminate),
            name: NSApplication.willTerminateNotification,
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(appDidBecomeActive),
            name: NSApplication.didBecomeActiveNotification,
            object: nil
        )
    }

    deinit {
        for (var addr, block) in listeners {
            AudioObjectRemovePropertyListenerBlock(CoreAudioShim.systemObjectID, &addr, nil, block)
        }
    }

    @objc private func appWillTerminate() {
        keyMonitor?.stop()
        softwareEngine.stop()
    }

    @objc private func appDidBecomeActive() {
        keyMonitor?.start()
        updateSoftwareEngineForCurrentOutput()
    }

    func shutdown() {
        appWillTerminate()
    }

    // MARK: - Kalıcılık

    private static func loadVolumes() -> [String: Float] {
        let raw = UserDefaults.standard.dictionary(forKey: volumesKey) ?? [:]
        var result: [String: Float] = [:]
        for (key, value) in raw {
            if let number = value as? NSNumber { result[key] = number.floatValue }
        }
        return result
    }

    private static func loadKinds() -> [String: String] {
        let raw = UserDefaults.standard.dictionary(forKey: kindsKey) ?? [:]
        var result: [String: String] = [:]
        for (key, value) in raw {
            if let text = value as? String { result[key] = text }
        }
        return result
    }

    private func persist() {
        UserDefaults.standard.set(volumes, forKey: Self.volumesKey)
        UserDefaults.standard.set(kindOverrides, forKey: Self.kindsKey)
        UserDefaults.standard.set(softwareGain, forKey: Self.softwareGainKey)
    }

    private func volumeKey(uid: String, direction: DeviceDirection) -> String {
        switch direction {
        case .output: return "\(uid)|output"
        case .input: return "\(uid)|input"
        }
    }

    // MARK: - Cihazlistesi

    @discardableResult
    private func refreshDevices() -> Bool {
        let ids = CoreAudioShim.objectIDs(CoreAudioShim.systemObjectID, selector: kAudioHardwarePropertyDevices)
        var result: [AudioDevice] = []
        var newVolumes = volumes

        for id in ids {
            guard let uid = CoreAudioShim.string(id, selector: kAudioDevicePropertyDeviceUID) else { continue }
            guard uid != "io.github.akseyh.opensound.tap" else { continue }
            let name = CoreAudioShim.string(id, selector: kAudioObjectPropertyName) ?? uid
            let transport: UInt32 = CoreAudioShim.number(id, selector: kAudioDevicePropertyTransportType) ?? 0

            var directions: Set<DeviceDirection> = []
            if CoreAudioShim.hasStreams(id, scope: kAudioDevicePropertyScopeOutput) { directions.insert(.output) }
            if CoreAudioShim.hasStreams(id, scope: kAudioDevicePropertyScopeInput) { directions.insert(.input) }
            guard !directions.isEmpty else { continue }

            let outputChannel = directions.contains(.output)
                ? CoreAudioShim.volumeChannel(for: id, scope: kAudioDevicePropertyScopeOutput) : nil
            let inputChannel = directions.contains(.input)
                ? CoreAudioShim.volumeChannel(for: id, scope: kAudioDevicePropertyScopeInput) : nil

            let device = AudioDevice(
                id: id,
                uid: uid,
                name: name,
                transport: transport,
                directions: directions,
                outputChannel: outputChannel,
                inputChannel: inputChannel
            )
            if firstSeen[id] == nil { firstSeen[id] = Date() }
            result.append(device)

            if directions.contains(.output) {
                let key = volumeKey(uid: uid, direction: .output)
                if newVolumes[key] == nil, let channel = outputChannel,
                   let current = CoreAudioShim.volume(for: id, scope: kAudioDevicePropertyScopeOutput, channel: channel) {
                    newVolumes[key] = current
                }
            }
            if directions.contains(.input) {
                let key = volumeKey(uid: uid, direction: .input)
                if newVolumes[key] == nil, let channel = inputChannel,
                   let current = CoreAudioShim.volume(for: id, scope: kAudioDevicePropertyScopeInput, channel: channel) {
                    newVolumes[key] = current
                }
            }
        }

        devices = result
        defaultOutputID = CoreAudioShim.id(CoreAudioShim.systemObjectID, selector: kAudioHardwarePropertyDefaultOutputDevice) ?? 0
        defaultInputID = CoreAudioShim.id(CoreAudioShim.systemObjectID, selector: kAudioHardwarePropertyDefaultInputDevice) ?? 0
        firstSeen = firstSeen.filter { ids.contains($0.key) }

        // Sadece gerçek cihaz takılıp çıktığında otomatik kural yeniden uygulanır.
        // Yazılım sesi aggregate cihazı burada filtrelendiği için açılıp kapanması
        // "cihaz değişti" sayılmaz.
        let currentUIDs = Set(result.map(\.uid))
        let deviceSetChanged = currentUIDs != knownDeviceUIDs
        knownDeviceUIDs = currentUIDs

        if let uid = manualOutputUID, !currentUIDs.contains(uid) {
            manualOutputUID = nil
            UserDefaults.standard.removeObject(forKey: Self.manualOutputKey)
        }
        if let uid = manualInputUID, !currentUIDs.contains(uid) {
            manualInputUID = nil
            UserDefaults.standard.removeObject(forKey: Self.manualInputKey)
        }

        if newVolumes != volumes {
            volumes = newVolumes
            persist()
        }
        updateSoftwareEngineForCurrentOutput()
        return deviceSetChanged
    }

    // MARK: - Ses seviyesi

    /// Donanım sesi olmayan çıkışlar yazılım gain'i ile kontrol edilir.
    func usesSoftwareVolume(for device: AudioDevice, direction: DeviceDirection) -> Bool {
        direction == .output && !device.hasVolume(for: .output)
    }

    func canControlVolume(for device: AudioDevice, direction: DeviceDirection) -> Bool {
        if direction == .output { return true }
        return device.hasVolume(for: .input)
    }

    func volume(for device: AudioDevice, direction: DeviceDirection) -> Float {
        if usesSoftwareVolume(for: device, direction: direction) { return softwareGain }
        return volumes[volumeKey(uid: device.uid, direction: direction)] ?? 0
    }

    func setVolume(_ value: Float, for device: AudioDevice, direction: DeviceDirection) {
        let clamped = min(max(value, 0), 1)
        if usesSoftwareVolume(for: device, direction: direction) {
            softwareGain = clamped
            softwareEngine.setGain(clamped)
            persist()
            return
        }

        let key = volumeKey(uid: device.uid, direction: direction)
        volumes[key] = clamped
        preMute.removeValue(forKey: key)
        persist()
        applyVolume(clamped, to: device, direction: direction)
    }

    func toggleMute(for device: AudioDevice, direction: DeviceDirection) {
        let key = usesSoftwareVolume(for: device, direction: direction)
            ? "software"
            : volumeKey(uid: device.uid, direction: direction)
        let current = volume(for: device, direction: direction)
        if current > 0.001 {
            preMute[key] = current
            setVolume(0, for: device, direction: direction)
        } else {
            let restored = preMute[key] ?? 0.5
            setVolume(restored, for: device, direction: direction)
            preMute.removeValue(forKey: key)
        }
    }

    private func applyVolume(_ value: Float, to device: AudioDevice, direction: DeviceDirection) {
        let scope: AudioObjectPropertyScope
        let channel: UInt32?
        switch direction {
        case .output:
            scope = kAudioDevicePropertyScopeOutput
            channel = CoreAudioShim.volumeChannel(for: device.id, scope: scope)
        case .input:
            scope = kAudioDevicePropertyScopeInput
            channel = CoreAudioShim.volumeChannel(for: device.id, scope: scope)
        }
        guard let channel else { return }
        let status = CoreAudioShim.setVolume(value, for: device.id, scope: scope, channel: channel)
        if status != noErr {
            lastError = "Ses ayarlanamadı: \(device.name) (\(status))"
        }
    }

    // MARK: - Varsayılan cihaz

    /// Kullanıcı menüden seçtiğinde tercih kaydedilir ve otomatik kural bu cihazı bozmaz.
    func selectOutput(_ device: AudioDevice) {
        guard applyOutput(device) else { return }
        manualOutputUID = device.uid
        UserDefaults.standard.set(device.uid, forKey: Self.manualOutputKey)
    }

    @discardableResult
    private func applyOutput(_ device: AudioDevice) -> Bool {
        let status = CoreAudioShim.setID(
            CoreAudioShim.systemObjectID,
            selector: kAudioHardwarePropertyDefaultOutputDevice,
            value: device.id
        )
        if status != noErr {
            lastError = "Çıkış değiştirilemedi: \(device.name) (\(status))"
            return false
        }
        defaultOutputID = device.id
        applyVolume(volume(for: device, direction: .output), to: device, direction: .output)
        updateSoftwareEngineForCurrentOutput()
        return true
    }

    func selectInput(_ device: AudioDevice) {
        guard applyInput(device) else { return }
        manualInputUID = device.uid
        UserDefaults.standard.set(device.uid, forKey: Self.manualInputKey)
    }

    @discardableResult
    private func applyInput(_ device: AudioDevice) -> Bool {
        let status = CoreAudioShim.setID(
            CoreAudioShim.systemObjectID,
            selector: kAudioHardwarePropertyDefaultInputDevice,
            value: device.id
        )
        if status != noErr {
            lastError = "Giriş değiştirilemedi: \(device.name) (\(status))"
            return false
        }
        defaultInputID = device.id
        applyVolume(volume(for: device, direction: .input), to: device, direction: .input)
        return true
    }

    // MARK: - Otomatik geçiş

    func resolvedKind(_ device: AudioDevice) -> DeviceKind {
        if let raw = kindOverrides[device.uid],
           let kind = DeviceKind(rawValue: raw),
           kind != .auto { return kind }
        return classify(device)
    }

    func kindOverride(for device: AudioDevice) -> DeviceKind {
        if let raw = kindOverrides[device.uid], let kind = DeviceKind(rawValue: raw) { return kind }
        return .auto
    }

    func setKindOverride(_ kind: DeviceKind, for device: AudioDevice) {
        if kind == .auto {
            kindOverrides.removeValue(forKey: device.uid)
        } else {
            kindOverrides[device.uid] = kind.rawValue
        }
        persist()
        scheduleRefresh(applyPolicy: true, evenIfUnchanged: true)
    }

    private func classify(_ device: AudioDevice) -> DeviceKind {
        let name = device.name.lowercased()
        if name.contains("airpods") || name.contains("headphone") || name.contains("kulaklık")
            || name.contains("headset") || name.contains("buds") || name.contains("wh-") {
            return .headphones
        }
        if name.contains("display") || name.contains("monitor") || name.contains("hdmi")
            || name.contains("displayport") {
            return .monitor
        }
        if device.transport == kAudioDeviceTransportTypeBuiltIn { return .builtIn }
        if device.isInput && (name.contains("mic") || name.contains("mikrofon")) { return .microphone }
        return .other
    }

    private func rank(_ device: AudioDevice) -> Int {
        switch resolvedKind(device) {
        case .headphones: return 0
        case .monitor: return 1
        case .other: return 2
        case .microphone: return 3
        case .builtIn: return 4
        case .auto: return 5
        }
    }

    private func isNewer(_ lhs: AudioDevice, _ rhs: AudioDevice) -> Bool {
        (firstSeen[lhs.id] ?? .distantPast) > (firstSeen[rhs.id] ?? .distantPast)
    }

    private func preferredOutput() -> AudioDevice? {
        outputDevices.sorted {
            let a = rank($0)
            let b = rank($1)
            if a != b { return a < b }
            return isNewer($0, $1)
        }.first
    }

    private func preferredInput() -> AudioDevice? {
        inputDevices.sorted { lhs, rhs in
            let a = isExternal(lhs) ? 0 : 1
            let b = isExternal(rhs) ? 0 : 1
            if a != b { return a < b }
            return isNewer(lhs, rhs)
        }.first
    }

    private func isExternal(_ device: AudioDevice) -> Bool {
        resolvedKind(device) != .builtIn && device.transport != kAudioDeviceTransportTypeBuiltIn
    }

    private func applyAutoSwitch() {
        if manualOutputUID == nil, let output = preferredOutput(), output.id != defaultOutputID {
            applyOutput(output)
        }
        if manualInputUID == nil, let input = preferredInput(), input.id != defaultInputID {
            applyInput(input)
        }
    }

    // MARK: - Yazılım sesi ve tuşlar

    private func updateSoftwareEngineForCurrentOutput() {
        guard let output = devices.first(where: { $0.id == defaultOutputID }) else { return }

        if !output.hasVolume(for: .output) {
            if !softwareEngine.isConfigured(for: output.uid) {
                if softwareEngine.isActive { softwareEngine.stop() }
                softwareEngine.setGain(softwareGain)
                softwareEngine.start(outputUID: output.uid)
                lastSoftwareOutputID = defaultOutputID
            }
        } else if softwareEngine.isActive {
            softwareEngine.stop()
            lastSoftwareOutputID = 0
        }

        usingSoftwareVolume = softwareEngine.isActive
        let isOurError = ["Ses yakalama", "Ses aygıtı", "Ses işleyicisi", "Ses başlatılamadı", "Accessibility"].contains { prefix in
            lastError?.contains(prefix) == true
        }
        if let error = softwareEngine.error {
            lastError = error
        } else if !VolumeKeyMonitor.isTrusted() {
            lastError = "Ses tuşlarının kontrolü için Accessibility izni gerekiyor."
        } else if isOurError {
            lastError = nil
        }
    }

    private func handleVolumeKey(_ key: VolumeKeyMonitor.Key) {
        guard let output = devices.first(where: { $0.id == defaultOutputID }) else { return }

        let step: Float = 0.05
        let current = volume(for: output, direction: .output)
        var next: Float

        switch key {
        case .up:
            next = min(1, current + step)
        case .down:
            next = max(0, current - step)
        case .mute:
            next = current > 0.001 ? 0 : (preMute[usesSoftwareVolume(for: output, direction: .output) ? "software" : volumeKey(uid: output.uid, direction: .output)] ?? 0.5)
        }

        setVolume(next, for: output, direction: .output)
        VolumeHUD.shared.show(level: next, muted: next <= 0.001, deviceName: output.name)
    }

    // MARK: - Olay dinleme

    private func installListeners() {
        addListener(selector: kAudioHardwarePropertyDevices) { [weak self] in
            self?.scheduleRefresh(applyPolicy: true)
        }
        addListener(selector: kAudioHardwarePropertyDefaultOutputDevice) { [weak self] in
            self?.scheduleRefresh(applyPolicy: false)
        }
        addListener(selector: kAudioHardwarePropertyDefaultInputDevice) { [weak self] in
            self?.scheduleRefresh(applyPolicy: false)
        }
    }

    private func addListener(selector: AudioObjectPropertySelector, handler: @escaping () -> Void) {
        var addr = CoreAudioShim.address(selector)
        let block: AudioObjectPropertyListenerBlock = { _, _ in
            DispatchQueue.main.async { handler() }
        }
        if AudioObjectAddPropertyListenerBlock(CoreAudioShim.systemObjectID, &addr, nil, block) == noErr {
            listeners.append((addr, block))
        }
    }

    private func scheduleRefresh(applyPolicy: Bool, evenIfUnchanged: Bool = false) {
        pendingPolicy = pendingPolicy || applyPolicy
        pendingPolicyEvenIfUnchanged = pendingPolicyEvenIfUnchanged || evenIfUnchanged
        debounce?.cancel()
        let work = DispatchWorkItem { [weak self] in
            guard let self else { return }
            let shouldApply = self.pendingPolicy
            let force = self.pendingPolicyEvenIfUnchanged
            self.pendingPolicy = false
            self.pendingPolicyEvenIfUnchanged = false
            let deviceSetChanged = self.refreshDevices()
            if shouldApply && (deviceSetChanged || force) { self.applyAutoSwitch() }
        }
        debounce = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25, execute: work)
    }
}

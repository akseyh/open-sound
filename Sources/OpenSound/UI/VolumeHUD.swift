import AppKit
import SwiftUI

/// Ses tuşlarına basıldığında sağ üstte kısa süre gösterilen macOS tarzı gösterge.
final class VolumeHUD {
    static let shared = VolumeHUD()

    private let window: NSWindow
    private var timer: Timer?

    private init() {
        window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 292, height: 76),
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        window.isOpaque = false
        window.backgroundColor = .clear
        window.level = .floating
        window.hasShadow = true
        window.ignoresMouseEvents = true
        window.collectionBehavior = [.transient, .ignoresCycle]
    }

    func show(level: Float, muted: Bool, deviceName: String) {
        window.contentView = NSHostingView(
            rootView: HUDView(level: level, muted: muted, deviceName: deviceName)
                .environment(\.colorScheme, .dark)
        )
        positionTopRight()
        window.orderFrontRegardless()

        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 1.2, repeats: false) { [weak self] _ in
            self?.window.orderOut(nil)
        }
    }

    private func positionTopRight() {
        guard let screen = NSScreen.main else { return }
        let visible = screen.visibleFrame
        let origin = NSPoint(
            x: visible.maxX - window.frame.width - 24,
            y: visible.maxY - window.frame.height - 12
        )
        window.setFrameOrigin(origin)
    }
}

struct HUDView: View {
    let level: Float
    let muted: Bool
    let deviceName: String

    private var icon: String {
        if muted || level <= 0.001 { return "speaker.slash.fill" }
        if level < 0.34 { return "speaker.wave.1.fill" }
        if level < 0.67 { return "speaker.wave.2.fill" }
        return "speaker.wave.3.fill"
    }

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 22, weight: .semibold))
                .frame(width: 26)

            VStack(alignment: .leading, spacing: 9) {
                HStack(spacing: 8) {
                    Text(deviceName)
                        .font(.system(size: 13, weight: .semibold))
                        .lineLimit(1)
                        .truncationMode(.tail)
                    Spacer(minLength: 4)
                    Text("\(Int((min(max(level, 0), 1)) * 100))%")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.white.opacity(0.75))
                        .monospacedDigit()
                }

                GeometryReader { proxy in
                    ZStack(alignment: .leading) {
                        Capsule(style: .continuous)
                            .fill(Color.white.opacity(0.22))
                        Capsule(style: .continuous)
                            .fill(Color.white)
                            .frame(width: proxy.size.width * CGFloat(min(max(level, 0), 1)))
                    }
                }
                .frame(height: 7)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 15)
        .frame(width: 292, height: 76)
        .foregroundStyle(.white)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(Color.white.opacity(0.12), lineWidth: 0.5)
        }
    }
}

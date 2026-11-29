import AppKit
import SwiftUI

/// Ses tuşlarına basıldığında kısa süreli gösterge.
final class VolumeHUD {
    static let shared = VolumeHUD()

    private var window: NSWindow?
    private var timer: Timer?

    func show(level: Float, muted: Bool) {
        let host = NSHostingView(rootView: HUDView(level: level, muted: muted))
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 190, height: 76),
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        window.contentView = host
        window.isOpaque = false
        window.backgroundColor = .clear
        window.level = .floating
        window.hasShadow = true
        window.center()
        window.orderFrontRegardless()

        self.window = window
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: false) { [weak self] _ in
            self?.window?.orderOut(nil)
            self?.window = nil
        }
    }
}

struct HUDView: View {
    let level: Float
    let muted: Bool

    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: muted ? "speaker.slash.fill" : "speaker.wave.2.fill")
                .font(.title2)
            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Capsule(style: .continuous)
                        .fill(Color.secondary.opacity(0.25))
                    Capsule(style: .continuous)
                        .fill(Color.accentColor)
                        .frame(width: proxy.size.width * CGFloat(min(max(level, 0), 1)))
                }
            }
            .frame(height: 6)
        }
        .padding(14)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 14))
    }
}

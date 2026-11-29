import AppKit
import SwiftUI

@main
struct OpenSoundApp: App {
    @StateObject private var audio = AudioManager.shared
    @StateObject private var ui = UIState()

    init() {
        // Raycast/Launchpad'de görünmesi için Info.plist'te LSUIElement yok;
        // Dock ikonunu çalışma anında gizliyoruz.
        NSApp.setActivationPolicy(.accessory)
    }

    var body: some Scene {
        MenuBarExtra("OpenSound", systemImage: "speaker.wave.2") {
            PopoverView()
                .environmentObject(audio)
                .environmentObject(ui)
        }
        .menuBarExtraStyle(.window)
    }
}

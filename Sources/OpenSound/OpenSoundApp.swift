import AppKit
import SwiftUI

@main
struct OpenSoundApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var audio = AudioManager.shared
    @StateObject private var ui = UIState()

    var body: some Scene {
        MenuBarExtra("OpenSound", systemImage: "speaker.wave.2") {
            PopoverView()
                .environmentObject(audio)
                .environmentObject(ui)
        }
        .menuBarExtraStyle(.window)
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationWillFinishLaunching(_ notification: Notification) {
        // Raycast/Launchpad'de görünmesi için Info.plist'te LSUIElement yok;
        // Dock ikonunu NSApp hazır olduktan sonra gizliyoruz.
        NSApp.setActivationPolicy(.accessory)
    }
}

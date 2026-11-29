import SwiftUI

@main
struct OpenSoundApp: App {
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

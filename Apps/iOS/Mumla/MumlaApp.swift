import SwiftUI

@main
struct MumlaApp: App {
    @StateObject private var session = DictationSession()
    @StateObject private var voiceNotes = VoiceNotes()
    @StateObject private var tips = CoffeeTipStore.forApplication()
    var body: some Scene {
        WindowGroup {
            Group {
                #if DEBUG
                if CommandLine.arguments.contains("--ui-testing") && CommandLine.arguments.contains("--keyboard-preview") {
                    KeyboardPreviewHarness()
                } else if CommandLine.arguments.contains("--ui-testing") && CommandLine.arguments.contains("--keyboard-host") {
                    KeyboardHostHarness()
                } else { MumlaHomeView(session: session, voiceNotes: voiceNotes) }
                #else
                MumlaHomeView(session: session, voiceNotes: voiceNotes)
                #endif
            }
            .environmentObject(tips)
            .task { await tips.observeTransactions() }
        }
    }
}

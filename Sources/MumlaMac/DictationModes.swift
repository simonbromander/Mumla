import AppKit
import MumlaCore
import MumlaUI

/// The app a dictation pastes into, used to remember a mode per app.
struct DictationApp: Equatable {
    let bundleIdentifier: String
    let name: String

    /// The app that owns the focused text field, or the frontmost app. Nil for Mumla itself.
    static func target(processID: pid_t?) -> DictationApp? {
        let app = processID.flatMap { NSRunningApplication(processIdentifier: $0) } ?? NSWorkspace.shared.frontmostApplication
        guard let app, let bundleIdentifier = app.bundleIdentifier,
              bundleIdentifier != Bundle.main.bundleIdentifier else { return nil }
        return DictationApp(bundleIdentifier: bundleIdentifier, name: app.localizedName ?? bundleIdentifier)
    }

    /// The display name for a saved bundle identifier, also when the app is not running.
    static func name(for bundleIdentifier: String) -> String {
        if let running = NSRunningApplication.runningApplications(withBundleIdentifier: bundleIdentifier).first,
           let name = running.localizedName { return name }
        if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleIdentifier) {
            return FileManager.default.displayName(atPath: url.path).replacingOccurrences(of: ".app", with: "")
        }
        return bundleIdentifier
    }

    static func icon(for bundleIdentifier: String) -> NSImage? {
        NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleIdentifier).map { NSWorkspace.shared.icon(forFile: $0.path) }
    }
}

extension DictationStyle {
    var title: String {
        switch self {
        case .original: mText("Original", "Original")
        case .clean: mText("Ren", "Clean")
        case .list: mText("Lista", "List")
        case .message: mText("Meddelande", "Message")
        case .email: mText("E-post", "Email")
        }
    }

    var symbol: String {
        switch self {
        case .original: "waveform"
        case .clean: "text.alignleft"
        case .list: "list.bullet"
        case .message: "bubble.left"
        case .email: "envelope"
        }
    }

    var explanation: String {
        switch self {
        case .original: mText("Klistrar in texten som den sades.", "Pastes the text as spoken.")
        case .clean: mText("Skiljetecken och stycken. Alla ord behålls.", "Punctuation and paragraphs. Keeps every word.")
        case .list: mText("Som Ren, och uppräkningar blir listor. Alla ord behålls.", "Like Clean, and enumerations become lists. Keeps every word.")
        case .message: mText("Skriver om till ett kort meddelande utan utfyllnadsord. Originalet sparas i historiken.",
                              "Rewrites into a short message without filler words. The original is saved in History.")
        case .email: mText("Skriver om till ett e-postmeddelande med stycken. Originalet sparas i historiken.",
                            "Rewrites into an email with paragraphs. The original is saved in History.")
        }
    }
}

import Foundation

/// How Mumla treats dictated text before pasting it.
public enum DictationStyle: String, Codable, CaseIterable, Sendable {
    /// Paste the transcript as spoken. No text model.
    case original
    /// Punctuation, capitalization and paragraphs. Every word is kept.
    case clean
    /// Like `clean`, and lists become bullet lists. Every word is kept.
    case list
    /// Rewrites into a short chat message: removes filler words and false starts.
    case message
    /// Rewrites into an email body with short paragraphs.
    case email

    /// The local text model may change, remove or reorder words. The original stays in History.
    public var rewritesWords: Bool { self == .message || self == .email }

    public var usesTextModel: Bool { self != .original }

    public init(from decoder: Decoder) throws {
        // An unknown value from a newer app version falls back to the safest mode.
        self = DictationStyle(rawValue: try decoder.singleValueContainer().decode(String.self)) ?? .original
    }
}

public extension AppSettings {
    /// The mode for a dictation into the app with this bundle identifier.
    func dictationStyle(forApp bundleIdentifier: String?) -> DictationStyle {
        bundleIdentifier.flatMap { appDictationStyles[$0] } ?? dictationStyle
    }
}

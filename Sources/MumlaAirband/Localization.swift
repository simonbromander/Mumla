import Foundation

/// Mumla shows its own Swedish and English labels through `AirPodsHighStereo`.
/// The vendored Airband engine keeps its English keys for diagnostics only.
enum L10n {
    static func text(_ key: String) -> String { key }

    static func format(_ key: String, _ arguments: CVarArg...) -> String {
        String(format: key, locale: Locale(identifier: "en_US_POSIX"), arguments: arguments)
    }
}

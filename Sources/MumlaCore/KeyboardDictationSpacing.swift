import Foundation

/// Joins a dictated result to the text before the cursor.
/// A second dictation must not run into the first one ("nio.Vi ses"),
/// and no extra space goes after a space, a line break or an opening bracket.
public enum KeyboardDictationSpacing {
    private static let noSpaceAfter: Set<Character> = ["(", "[", "{", "“", "«", "‘", "/", "-"]
    private static let noSpaceBefore: Set<Character> = [".", ",", ";", ":", "!", "?", ")", "]", "}", "”", "»", "’", "…", "%"]

    /// - Parameters:
    ///   - before: `UITextDocumentProxy.documentContextBeforeInput`. `nil` means unknown, so no space is added.
    ///   - text: the dictated text to insert.
    public static func insertion(before: String?, text: String) -> String {
        guard let last = before?.last, let first = text.first else { return text }
        if last.isWhitespace || last.isNewline || first.isWhitespace || first.isNewline { return text }
        if noSpaceAfter.contains(last) || noSpaceBefore.contains(first) { return text }
        return " " + text
    }
}

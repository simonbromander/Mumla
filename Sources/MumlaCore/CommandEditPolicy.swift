import Foundation

/// Checks the result of Command Mode: the user selects text and speaks how to change it.
/// A spoken edit may legitimately change any word ("translate to English", "make it shorter"),
/// so this check cannot protect facts the way `TranscriptRewritePolicy` does. It rejects output
/// that is empty, far too long, wrapped in markup, or that talks about the edit instead of being it.
/// The original selection is always kept in History, and the target app can undo the paste.
public enum CommandEditPolicy {
    /// The longest selection the local text model edits.
    public static let maximumSelectionCharacters = 3_000
    /// The longest spoken instruction sent to the text model.
    public static let maximumInstructionCharacters = 500

    public static func maximumCharacters(for selection: String) -> Int {
        max(selection.count * 3, selection.count + 600)
    }

    public static func accepts(selection: String, edited: String) -> Bool {
        let source = selection.trimmingCharacters(in: .whitespacesAndNewlines)
        let output = edited.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !source.isEmpty, source.count <= maximumSelectionCharacters,
              !output.isEmpty, output.count <= maximumCharacters(for: source) else { return false }
        if output.contains("```"), !source.contains("```") { return false }
        if output.contains("selected_text") || output.contains("spoken_instruction") { return false }
        if isWrapped(output), !isWrapped(source) { return false }
        if startsWithComment(output), !startsWithComment(source) { return false }
        return true
    }

    /// Puts back the spaces and line breaks around the selection, which the model trims away.
    /// Without this, editing a whole paragraph would join it with the next one.
    public static func restoringEdges(of selection: String, to edited: String) -> String {
        let core = edited.trimmingCharacters(in: .whitespacesAndNewlines)
        let leading = selection.prefix { $0.isWhitespace || $0.isNewline }
        let trailing = selection.reversed().prefix { $0.isWhitespace || $0.isNewline }.reversed()
        guard leading.count < selection.count else { return selection }
        return String(leading) + core + String(trailing)
    }

    private static func isWrapped(_ text: String) -> Bool {
        guard text.count >= 2, let first = text.first, let last = text.last else { return false }
        return "\"“”'«»".contains(first) && "\"“”'«»".contains(last)
    }

    private static let commentOpenings = [
        "here is", "here's", "the edited", "the revised", "the translated", "the shorter", "the corrected",
        "här är", "den redigerade", "den omskrivna", "den översatta", "den kortare", "den rättade"
    ]

    /// Output such as "Here is the shorter version:" describes the edit instead of being it.
    /// Words like "Sure" or "Visst" are allowed, because an edit can start with them.
    private static func startsWithComment(_ text: String) -> Bool {
        let lines = text.components(separatedBy: .newlines)
        if lines.count > 1, let first = lines.first?.trimmingCharacters(in: .whitespaces), first.hasSuffix(":") { return true }
        let lowered = text.lowercased()
        return commentOpenings.contains { opening in
            guard lowered.hasPrefix(opening) else { return false }
            let rest = lowered.dropFirst(opening.count)
            return rest.first.map { !$0.isLetter } ?? true
        }
    }
}

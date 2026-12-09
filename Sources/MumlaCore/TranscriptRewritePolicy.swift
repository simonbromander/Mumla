import Foundation

/// Checks a rewrite from a "message" or "email" mode. Rewrites may remove filler words and
/// reorder sentences, so the word-by-word check of `TranscriptFormattingPolicy` cannot apply.
/// This check protects the facts instead: numbers, links, names and the amount of new wording.
public enum TranscriptRewritePolicy {
    public static func maximumCharacters(for original: String) -> Int {
        original.count * 3 / 2 + 80
    }

    public static func accepts(original: String, rewritten: String) -> Bool {
        let source = original.trimmingCharacters(in: .whitespacesAndNewlines)
        let output = rewritten.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !source.isEmpty, source.count <= TranscriptFormattingPolicy.maximumCharacters,
              !output.isEmpty, output.count <= maximumCharacters(for: source),
              output.count * 4 >= source.count else { return false }
        guard !containsMarkup(output) else { return false }

        // Numbers, times, amounts and dates must stay exactly as dictated.
        let numbers = #"[+\-]?\p{N}+(?:[.,:/\-]\p{N}+)*(?:\s?%)?"#
        guard TranscriptFormattingPolicy.matches(numbers, in: source).sorted()
                == TranscriptFormattingPolicy.matches(numbers, in: output).sorted() else { return false }
        let links = #"(?:https?://|www\.)[^\s<>]+|[\p{L}\p{N}._%+\-]+@[\p{L}\p{N}.\-]+\.[\p{L}]{2,}"#
        let trimLink: (String) -> String = { $0.trimmingCharacters(in: CharacterSet(charactersIn: ".,!?;:")) }
        guard TranscriptFormattingPolicy.matches(links, in: source).map(trimLink).sorted()
                == TranscriptFormattingPolicy.matches(links, in: output).map(trimLink).sorted() else { return false }

        let outputWords = words(in: output)
        let outputSet = Set(outputWords)
        // Names and other capitalized words inside a sentence must survive unchanged.
        guard names(in: source).allSatisfy(outputSet.contains) else { return false }

        // Adding or removing a negation reverses the meaning.
        guard negations(in: source) == negations(in: output) else { return false }

        // A rewrite may fix grammar, but must not invent content.
        let sourceWords = Set(words(in: source).map { $0.lowercased() })
        let newWords = outputWords.filter { $0.count >= 4 && !sourceWords.contains($0.lowercased()) }
        return newWords.count <= max(3, outputWords.count / 4)
    }

    private static let wordPattern = #"[\p{L}\p{M}\p{N}_]+(?:['’\-][\p{L}\p{M}\p{N}_]+)*"#

    private static func words(in text: String) -> [String] {
        TranscriptFormattingPolicy.matches(wordPattern, in: text)
    }

    /// Capitalized words that do not start a sentence, for example "Anna" in "hej Anna".
    static func names(in text: String) -> [String] {
        let regex = try! NSRegularExpression(pattern: wordPattern)
        var names: [String] = []
        for match in regex.matches(in: text, range: NSRange(text.startIndex..., in: text)) {
            guard let range = Range(match.range, in: text) else { continue }
            let word = String(text[range])
            guard word.count >= 2, let first = word.first, first.isUppercase else { continue }
            let before = text[..<range.lowerBound].trimmingCharacters(in: .whitespaces)
            guard let previous = before.last, !".!?\n:\"“”".contains(previous) else { continue }
            names.append(word)
        }
        return names
    }

    private static let negationWords: Set<String> = [
        "inte", "ej", "icke", "aldrig", "ingen", "inget", "inga", "varken",
        "not", "no", "never", "none", "nothing", "nobody", "neither", "nor", "cannot"
    ]

    static func negations(in text: String) -> Int {
        words(in: text).reduce(0) { count, word in
            let lowered = word.lowercased()
            let isNegation = negationWords.contains(lowered) || lowered.hasSuffix("n't") || lowered.hasSuffix("n’t")
            return count + (isNegation ? 1 : 0)
        }
    }

    private static func containsMarkup(_ text: String) -> Bool {
        if text.contains("```") || text.contains("**") { return true }
        if let first = text.first, let last = text.last, "\"“”'".contains(first), "\"“”'".contains(last) { return true }
        return text.components(separatedBy: .newlines).contains { $0.trimmingCharacters(in: .whitespaces).hasPrefix("#") }
    }
}

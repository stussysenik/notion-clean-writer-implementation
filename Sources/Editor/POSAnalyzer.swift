import Foundation
import NaturalLanguage

/// Lexical classes we color. Mirrors the web app's Compromise-driven highlighting,
/// reduced to the three parts of speech that carry the visual signal.
enum POSKind: Sendable {
    case noun
    case verb
    case adjective
}

/// A colored span: a character range and the part of speech it belongs to.
/// `NSRange` is a value type and `Sendable`, so results cross actor boundaries freely.
struct POSToken: Sendable {
    let range: NSRange
    let kind: POSKind
}

/// On-device part-of-speech tagging via `NaturalLanguage`. Pure and `nonisolated`,
/// so it is safe to run off the main thread from a detached task.
enum POSAnalyzer {
    static func analyze(_ text: String) -> [POSToken] {
        guard !text.isEmpty else { return [] }
        let tagger = NLTagger(tagSchemes: [.lexicalClass])
        tagger.string = text

        var tokens: [POSToken] = []
        let options: NLTagger.Options = [.omitWhitespace, .omitPunctuation, .omitOther]
        tagger.enumerateTags(
            in: text.startIndex..<text.endIndex,
            unit: .word,
            scheme: .lexicalClass,
            options: options
        ) { tag, range in
            let kind: POSKind?
            switch tag {
            case .noun: kind = .noun
            case .verb: kind = .verb
            case .adjective: kind = .adjective
            default: kind = nil
            }
            if let kind {
                tokens.append(POSToken(range: NSRange(range, in: text), kind: kind))
            }
            return true
        }
        return tokens
    }
}

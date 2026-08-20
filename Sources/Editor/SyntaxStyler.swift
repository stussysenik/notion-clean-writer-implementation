import Foundation

/// What a syntax token means to the renderer.
enum SyntaxTokenKind: Sendable, Equatable {
    case headingMarker(level: Int)
    case headingText(level: Int)
    case strikeMarker
    case strikeText
}

/// A styled span: a UTF-16 range (ready for `NSAttributedString`) and its kind.
struct SyntaxToken: Sendable, Equatable {
    let range: NSRange
    let kind: SyntaxTokenKind
}

/// Pure tokenizer for the document format's two markers — `#`-prefixed headings and
/// `~~...~~` strikes. Mirrors `NotionMarkdown`'s parsing rules exactly (complete pairs
/// only, per-line) so what the editor styles is precisely what push sends to Notion.
enum SyntaxStyler {

    static func tokens(in text: String) -> [SyntaxToken] {
        var tokens: [SyntaxToken] = []
        var lineStart = text.startIndex
        while lineStart < text.endIndex {
            let lineEnd = text[lineStart...].firstIndex(of: "\n") ?? text.endIndex
            let line = text[lineStart..<lineEnd]

            let level = line.prefix(while: { $0 == "#" }).count
            if (1...3).contains(level), line.dropFirst(level).first == " " {
                let markerEnd = text.index(lineStart, offsetBy: level + 1)
                tokens.append(SyntaxToken(
                    range: NSRange(lineStart..<markerEnd, in: text),
                    kind: .headingMarker(level: level)
                ))
                if markerEnd < lineEnd {
                    tokens.append(SyntaxToken(
                        range: NSRange(markerEnd..<lineEnd, in: text),
                        kind: .headingText(level: level)
                    ))
                }
            }

            var i = lineStart
            while i < lineEnd,
                  let open = text.range(of: "~~", range: i..<lineEnd),
                  let close = text.range(of: "~~", range: open.upperBound..<lineEnd) {
                tokens.append(SyntaxToken(range: NSRange(open, in: text), kind: .strikeMarker))
                if open.upperBound < close.lowerBound {
                    tokens.append(SyntaxToken(
                        range: NSRange(open.upperBound..<close.lowerBound, in: text),
                        kind: .strikeText
                    ))
                }
                tokens.append(SyntaxToken(range: NSRange(close, in: text), kind: .strikeMarker))
                i = close.upperBound
            }

            lineStart = lineEnd < text.endIndex ? text.index(after: lineEnd) : text.endIndex
        }
        return tokens
    }
}

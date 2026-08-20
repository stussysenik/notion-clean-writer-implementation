import Foundation

/// The hero action: deletes every complete `~~...~~` block — markers and struck text —
/// leaving only what the writer chose to keep.
///
/// Rules (pinned by tests):
/// - Only complete pairs are removed; an unmatched `~~` is not a confirmed deletion.
/// - A removal that leaves a double space collapses it to one.
/// - A line whose entire content was struck disappears, newline included.
/// - Trailing whitespace introduced by a removal at line end is trimmed.
enum MagicClean {

    static func clean(_ text: String) -> String {
        text.components(separatedBy: "\n")
            .compactMap { line in
                let (cleaned, removedAny) = cleanLine(line)
                let emptied = removedAny && cleaned.allSatisfy(\.isWhitespace)
                return emptied ? nil : cleaned
            }
            .joined(separator: "\n")
    }

    private static func cleanLine(_ line: String) -> (cleaned: String, removedAny: Bool) {
        var result = ""
        var removed = false
        var i = line.startIndex
        while i < line.endIndex {
            guard
                let open = line.range(of: "~~", range: i..<line.endIndex),
                let close = line.range(of: "~~", range: open.upperBound..<line.endIndex)
            else {
                result += line[i...]
                break
            }
            result += line[i..<open.lowerBound]
            removed = true
            var next = close.upperBound
            // Collapse the seam left by the removal: "keep ~~x~~ this" → "keep this".
            let seamHasLeadingSpace = result.isEmpty || result.last == " "
            if seamHasLeadingSpace, next < line.endIndex, line[next] == " " {
                next = line.index(after: next)
            }
            i = next
        }
        if removed {
            while let last = result.last, last == " " || last == "\t" {
                result.removeLast()
            }
        }
        return (result, removed)
    }
}

import Foundation

/// Lossless mapping between Notion blocks and the editor's plain-text document format.
///
/// The editor is a single `String`; structure is carried by lightweight markers that map
/// 1:1 onto Notion's schema: `#`/`##`/`###` line prefixes ↔ heading blocks, and
/// `~~...~~` runs ↔ rich-text spans with `strikethrough: true`. A literal `~~x~~` typed
/// in Notion therefore round-trips into a real strikethrough annotation — same
/// convention the Clean Writer web app uses.
enum NotionMarkdown {

    // MARK: Blocks → text

    static func text(from blocks: [NotionBlock]) -> String {
        blocks.map { block in
            let inline = renderInline(block.spans)
            switch block.type {
            case .paragraph: return inline
            case .heading1: return "# " + inline
            case .heading2: return "## " + inline
            case .heading3: return "### " + inline
            }
        }
        .joined(separator: "\n")
    }

    private static func renderInline(_ spans: [RichSpan]) -> String {
        // Merge adjacent spans with the same annotation so output never
        // contains back-to-back markers like `~~a~~~~b~~`.
        var merged: [RichSpan] = []
        for span in spans where !span.content.isEmpty {
            if let last = merged.last, last.strikethrough == span.strikethrough {
                merged[merged.count - 1].content += span.content
            } else {
                merged.append(span)
            }
        }
        return merged
            .map { $0.strikethrough ? "~~\($0.content)~~" : $0.content }
            .joined()
    }

    // MARK: Text → blocks

    static func blocks(from text: String) -> [NotionBlock] {
        text.components(separatedBy: "\n").map { line in
            let hashes = line.prefix(while: { $0 == "#" })
            let level = hashes.count
            if (1...3).contains(level), line.dropFirst(level).first == " " {
                let type: NotionBlockType = [1: .heading1, 2: .heading2, 3: .heading3][level]!
                return NotionBlock(type: type, spans: parseInline(String(line.dropFirst(level + 1))))
            }
            return NotionBlock(type: .paragraph, spans: parseInline(line))
        }
    }

    /// Splits a line into spans on complete `~~...~~` pairs, nearest-close-first.
    /// An unmatched `~~` stays literal plain text.
    private static func parseInline(_ line: String) -> [RichSpan] {
        var spans: [RichSpan] = []
        var plain = ""
        var i = line.startIndex
        while i < line.endIndex {
            guard
                let open = line.range(of: "~~", range: i..<line.endIndex),
                let close = line.range(of: "~~", range: open.upperBound..<line.endIndex)
            else {
                plain += line[i...]
                break
            }
            plain += line[i..<open.lowerBound]
            if !plain.isEmpty {
                spans.append(RichSpan(plain))
                plain = ""
            }
            let struck = String(line[open.upperBound..<close.lowerBound])
            if !struck.isEmpty {
                spans.append(RichSpan(struck, strikethrough: true))
            }
            i = close.upperBound
        }
        if !plain.isEmpty {
            spans.append(RichSpan(plain))
        }
        return spans
    }
}

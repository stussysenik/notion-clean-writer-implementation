import Testing
@testable import NotionCleanWriter

@Suite("NotionMarkdown mapping")
struct NotionMarkdownTests {

    @Test("parses headings, strikes, and blank lines into blocks")
    func parsing() {
        let blocks = NotionMarkdown.blocks(from: "# Head\nplain ~~struck~~ tail\n\n### Sub")
        #expect(blocks == [
            NotionBlock(type: .heading1, spans: [RichSpan("Head")]),
            NotionBlock(type: .paragraph, spans: [
                RichSpan("plain "),
                RichSpan("struck", strikethrough: true),
                RichSpan(" tail"),
            ]),
            NotionBlock(type: .paragraph, spans: []),
            NotionBlock(type: .heading3, spans: [RichSpan("Sub")]),
        ])
    }

    @Test("an unmatched marker stays literal plain text")
    func unmatchedMarker() {
        #expect(NotionMarkdown.blocks(from: "a ~~b") == [
            NotionBlock(type: .paragraph, spans: [RichSpan("a ~~b")])
        ])
    }

    @Test("a hash without a trailing space is not a heading")
    func hashNotHeading() {
        #expect(NotionMarkdown.blocks(from: "#tag") == [
            NotionBlock(type: .paragraph, spans: [RichSpan("#tag")])
        ])
        #expect(NotionMarkdown.blocks(from: "#### four") == [
            NotionBlock(type: .paragraph, spans: [RichSpan("#### four")])
        ])
    }

    @Test("renders strikethrough annotations back to markers, merging adjacent spans")
    func rendering() {
        let text = NotionMarkdown.text(from: [
            NotionBlock(type: .heading2, spans: [RichSpan("Title")]),
            NotionBlock(type: .paragraph, spans: [
                RichSpan("keep "),
                RichSpan("cut", strikethrough: true),
                RichSpan(" also cut", strikethrough: true),
                RichSpan(" end"),
            ]),
        ])
        #expect(text == "## Title\nkeep ~~cut also cut~~ end")
    }

    @Test("round-trips blocks → text → blocks losslessly")
    func roundTrip() {
        let blocks: [NotionBlock] = [
            NotionBlock(type: .heading1, spans: [RichSpan("Essay")]),
            NotionBlock(type: .paragraph, spans: []),
            NotionBlock(type: .paragraph, spans: [
                RichSpan("The quick "),
                RichSpan("very quick ", strikethrough: true),
                RichSpan("brown fox."),
            ]),
            NotionBlock(type: .heading3, spans: [RichSpan("Notes")]),
        ]
        #expect(NotionMarkdown.blocks(from: NotionMarkdown.text(from: blocks)) == blocks)
    }
}

import Foundation
import Testing
@testable import NotionCleanWriter

@Suite("SyntaxStyler tokens")
struct SyntaxStylerTests {

    @Test("tokenizes a heading into marker and text")
    func heading() {
        #expect(SyntaxStyler.tokens(in: "# Hi") == [
            SyntaxToken(range: NSRange(location: 0, length: 2), kind: .headingMarker(level: 1)),
            SyntaxToken(range: NSRange(location: 2, length: 2), kind: .headingText(level: 1)),
        ])
    }

    @Test("tokenizes a strike into marker, text, marker")
    func strike() {
        #expect(SyntaxStyler.tokens(in: "a ~~b~~ c") == [
            SyntaxToken(range: NSRange(location: 2, length: 2), kind: .strikeMarker),
            SyntaxToken(range: NSRange(location: 4, length: 1), kind: .strikeText),
            SyntaxToken(range: NSRange(location: 5, length: 2), kind: .strikeMarker),
        ])
    }

    @Test("ignores level-4 hashes and hashes without a space")
    func nonHeadings() {
        #expect(SyntaxStyler.tokens(in: "#### four").isEmpty)
        #expect(SyntaxStyler.tokens(in: "#tag").isEmpty)
    }

    @Test("strikes never match across lines — same rule as the mapper")
    func noCrossLineStrike() {
        #expect(SyntaxStyler.tokens(in: "~~a\nb~~").isEmpty)
    }

    @Test("token ranges land on the second line correctly")
    func multiline() {
        let tokens = SyntaxStyler.tokens(in: "one\n## Two")
        #expect(tokens == [
            SyntaxToken(range: NSRange(location: 4, length: 3), kind: .headingMarker(level: 2)),
            SyntaxToken(range: NSRange(location: 7, length: 3), kind: .headingText(level: 2)),
        ])
    }
}

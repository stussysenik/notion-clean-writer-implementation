import Testing
@testable import NotionCleanWriter

@Suite("Magic Clean")
struct MagicCleanTests {

    @Test("removes a complete strike block and collapses the seam")
    func removesBlock() {
        #expect(MagicClean.clean("keep ~~cut~~ this") == "keep this")
    }

    @Test("leaves an unmatched marker untouched — not a confirmed deletion")
    func unmatchedMarker() {
        #expect(MagicClean.clean("a ~~b") == "a ~~b")
    }

    @Test("a fully struck line disappears, newline included")
    func fullyStruckLine() {
        #expect(MagicClean.clean("one\n~~gone~~\ntwo") == "one\ntwo")
    }

    @Test("handles multiple strikes on one line, left to right")
    func multipleStrikes() {
        #expect(MagicClean.clean("~~a~~ b ~~c~~") == "b")
    }

    @Test("trims trailing whitespace left by a removal at line end")
    func trailingRemoval() {
        #expect(MagicClean.clean("stays ~~goes~~") == "stays")
    }

    @Test("empty strike markers are consumed")
    func emptyStrike() {
        #expect(MagicClean.clean("a~~~~b") == "ab")
    }

    @Test("cleans strikes inside heading lines, keeping the heading")
    func headingStrike() {
        #expect(MagicClean.clean("# Title ~~old~~") == "# Title")
    }

    @Test("preserves untouched lines and blank lines exactly")
    func preservesUntouched() {
        let text = "alpha\n\nbeta gamma"
        #expect(MagicClean.clean(text) == text)
    }

    @Test("is idempotent")
    func idempotent() {
        let messy = "keep ~~x~~ mid ~~y~~\n~~whole line~~\ntail ~~z"
        let once = MagicClean.clean(messy)
        #expect(MagicClean.clean(once) == once)
    }
}

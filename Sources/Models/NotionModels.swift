import Foundation

/// The subset of Notion block types this app edits. Anything else on a page is
/// unsupported: we fail closed on pull rather than silently destroy it on push.
enum NotionBlockType: String, Sendable, Equatable {
    case paragraph
    case heading1 = "heading_1"
    case heading2 = "heading_2"
    case heading3 = "heading_3"
}

/// One rich-text span. Strikethrough is the only annotation Clean Writer manipulates;
/// it is the entire cleaning signal.
struct RichSpan: Sendable, Equatable {
    var content: String
    var strikethrough: Bool

    init(_ content: String, strikethrough: Bool = false) {
        self.content = content
        self.strikethrough = strikethrough
    }
}

/// A Notion block reduced to what the editor round-trips.
struct NotionBlock: Sendable, Equatable {
    var type: NotionBlockType
    var spans: [RichSpan]

    /// Plain concatenated text of all spans.
    var plainText: String { spans.map(\.content).joined() }
}

/// A page as listed by the Notion search endpoint.
struct PageSummary: Sendable, Identifiable, Equatable {
    let id: String
    let title: String
}

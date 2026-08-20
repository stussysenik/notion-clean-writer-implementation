import Foundation

enum NotionError: LocalizedError {
    case http(status: Int, message: String)
    case unsupportedBlock(type: String)

    var errorDescription: String? {
        switch self {
        case .http(let status, let message):
            "Notion API error \(status): \(message)"
        case .unsupportedBlock(let type):
            "This page contains a “\(type)” block. Clean Writer edits paragraph and heading pages only, and won’t touch pages it can’t round-trip safely."
        }
    }
}

/// A pulled child block plus its Notion block id — the id is needed to delete the
/// old block on push (push = full replace of the page's children).
struct FetchedBlock: Sendable {
    let id: String
    let block: NotionBlock
}

/// Minimal Notion REST client: search pages, pull children, replace children.
/// Fails closed: pulling a page with any unsupported block type throws instead of
/// letting a later push destroy content the editor never saw.
struct NotionClient: Sendable {
    let token: String

    private static let base = "https://api.notion.com/v1"
    private static let version = "2022-06-28"
    /// Notion caps a single rich-text content string at 2000 characters.
    private static let maxSpanLength = 2000
    /// Notion caps children per append call at 100 blocks.
    private static let maxAppendBatch = 100

    // MARK: Pages

    func searchPages() async throws -> [PageSummary] {
        let body = try JSONSerialization.data(withJSONObject: [
            "filter": ["value": "page", "property": "object"],
            "page_size": 50,
        ])
        let data = try await request("POST", "/search", body: body)
        let response = try JSONDecoder().decode(SearchResponse.self, from: data)
        return response.results
            .filter { $0.object == "page" }
            .map { result in
                let title = result.properties?.values
                    .first { $0.type == "title" }?
                    .title?
                    .compactMap(\.plain_text)
                    .joined()
                return PageSummary(id: result.id, title: title.flatMap { $0.isEmpty ? nil : $0 } ?? "Untitled")
            }
    }

    // MARK: Pull

    func fetchChildren(pageID: String) async throws -> [FetchedBlock] {
        var fetched: [FetchedBlock] = []
        var cursor: String? = nil
        repeat {
            var path = "/blocks/\(pageID)/children?page_size=100"
            if let cursor { path += "&start_cursor=\(cursor)" }
            let data = try await request("GET", path)
            let page = try JSONDecoder().decode(ChildrenResponse.self, from: data)
            for wire in page.results {
                guard let type = NotionBlockType(rawValue: wire.type) else {
                    throw NotionError.unsupportedBlock(type: wire.type)
                }
                let spans = (wire.container(for: type)?.rich_text ?? []).map {
                    RichSpan($0.plain_text ?? "", strikethrough: $0.annotations?.strikethrough ?? false)
                }
                fetched.append(FetchedBlock(id: wire.id, block: NotionBlock(type: type, spans: spans)))
            }
            cursor = page.has_more ? page.next_cursor : nil
        } while cursor != nil
        return fetched
    }

    // MARK: Push (full replace)

    func replaceChildren(pageID: String, oldBlockIDs: [String], with blocks: [NotionBlock]) async throws {
        for id in oldBlockIDs {
            _ = try await request("DELETE", "/blocks/\(id)")
        }
        let children = blocks.map(Self.encodeBlock)
        for batchStart in stride(from: 0, to: children.count, by: Self.maxAppendBatch) {
            let batch = Array(children[batchStart..<min(batchStart + Self.maxAppendBatch, children.count)])
            let body = try JSONSerialization.data(withJSONObject: ["children": batch])
            _ = try await request("PATCH", "/blocks/\(pageID)/children", body: body)
        }
    }

    private static func encodeBlock(_ block: NotionBlock) -> [String: Any] {
        let richText: [[String: Any]] = block.spans.flatMap { span -> [[String: Any]] in
            chunk(span.content, size: maxSpanLength).map { piece in
                [
                    "type": "text",
                    "text": ["content": piece],
                    "annotations": ["strikethrough": span.strikethrough],
                ]
            }
        }
        return [
            "object": "block",
            "type": block.type.rawValue,
            block.type.rawValue: ["rich_text": richText],
        ]
    }

    private static func chunk(_ text: String, size: Int) -> [String] {
        guard !text.isEmpty else { return [] }
        var pieces: [String] = []
        var start = text.startIndex
        while start < text.endIndex {
            let end = text.index(start, offsetBy: size, limitedBy: text.endIndex) ?? text.endIndex
            pieces.append(String(text[start..<end]))
            start = end
        }
        return pieces
    }

    // MARK: Transport

    private func request(_ method: String, _ path: String, body: Data? = nil) async throws -> Data {
        guard let url = URL(string: Self.base + path) else {
            throw NotionError.http(status: 0, message: "Bad URL: \(path)")
        }
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.httpBody = body
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue(Self.version, forHTTPHeaderField: "Notion-Version")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        let (data, response) = try await URLSession.shared.data(for: request)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard (200..<300).contains(status) else {
            let message = String(data: data, encoding: .utf8) ?? "no body"
            throw NotionError.http(status: status, message: message)
        }
        return data
    }
}

// MARK: - Wire types

private struct SearchResponse: Decodable {
    let results: [SearchResult]
}

private struct SearchResult: Decodable {
    let id: String
    let object: String
    let properties: [String: TitleProperty]?
}

private struct TitleProperty: Decodable {
    let type: String?
    let title: [WireRichText]?
}

private struct ChildrenResponse: Decodable {
    let results: [WireBlock]
    let has_more: Bool
    let next_cursor: String?
}

private struct WireBlock: Decodable {
    let id: String
    let type: String
    let paragraph: RichTextContainer?
    let heading_1: RichTextContainer?
    let heading_2: RichTextContainer?
    let heading_3: RichTextContainer?

    func container(for type: NotionBlockType) -> RichTextContainer? {
        switch type {
        case .paragraph: paragraph
        case .heading1: heading_1
        case .heading2: heading_2
        case .heading3: heading_3
        }
    }
}

private struct RichTextContainer: Decodable {
    let rich_text: [WireRichText]
}

private struct WireRichText: Decodable {
    let plain_text: String?
    let annotations: WireAnnotations?
}

private struct WireAnnotations: Decodable {
    let strikethrough: Bool?
}

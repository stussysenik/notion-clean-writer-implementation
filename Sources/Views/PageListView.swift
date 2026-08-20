import SwiftUI

/// Lists the pages shared with the integration; tapping one opens the editor.
struct PageListView: View {
    let client: NotionClient
    var onSignOut: () -> Void

    private enum Phase {
        case loading
        case loaded([PageSummary])
        case failed(String)
    }

    @State private var phase: Phase = .loading

    var body: some View {
        NavigationStack {
            Group {
                switch phase {
                case .loading:
                    ProgressView("Loading pages…")
                case .loaded(let pages) where pages.isEmpty:
                    ContentUnavailableView(
                        "No pages shared",
                        systemImage: "doc.text",
                        description: Text("In Notion, open a page → ••• → Connections → add your integration, then pull to refresh.")
                    )
                case .loaded(let pages):
                    List(pages) { page in
                        NavigationLink(page.title) {
                            EditorScreen(client: client, page: page)
                        }
                    }
                case .failed(let message):
                    ContentUnavailableView(
                        "Couldn't reach Notion",
                        systemImage: "exclamationmark.triangle",
                        description: Text(message)
                    )
                }
            }
            .navigationTitle("Pages")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Sign out", systemImage: "rectangle.portrait.and.arrow.right", action: onSignOut)
                }
            }
            .refreshable { await load() }
            .task { await load() }
        }
    }

    private func load() async {
        do {
            phase = .loaded(try await client.searchPages())
        } catch {
            phase = .failed(error.localizedDescription)
        }
    }
}

import SwiftUI

/// The writing surface for one Notion page: pull → edit natively → strike →
/// Magic Clean → push. Push is a full replace of the page's children, then a
/// re-pull so the editor always shows what Notion actually stored (binary truth).
struct EditorScreen: View {
    let client: NotionClient
    let page: PageSummary

    private enum Phase {
        case loading
        case ready
        case failed(String)
    }

    @State private var phase: Phase = .loading
    @State private var text = ""
    @State private var blockIDs: [String] = []
    @State private var theme: EditorTheme = .default
    @State private var isPushing = false
    @State private var pushError: String?
    @State private var controller = EditorController()

    var body: some View {
        ZStack {
            Color(uiColor: theme.background)
                .ignoresSafeArea()

            switch phase {
            case .loading:
                ProgressView("Pulling from Notion…")
            case .ready:
                HighlightingTextView(text: $text, theme: theme, controller: controller)
            case .failed(let message):
                ContentUnavailableView(
                    "Can't edit this page",
                    systemImage: "exclamationmark.triangle",
                    description: Text(message)
                )
            }
        }
        .navigationTitle(page.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                Button("Strikethrough", systemImage: "strikethrough") {
                    controller.toggleStrikethrough()
                }
                Button("Magic Clean", systemImage: "wand.and.stars") {
                    withAnimation(.easeOut(duration: 0.2)) {
                        text = MagicClean.clean(text)
                    }
                }
                Button("Push to Notion", systemImage: "icloud.and.arrow.up") {
                    Task { await push() }
                }
                .disabled(isPushing)

                Menu {
                    Picker("Theme", selection: $theme) {
                        ForEach(EditorTheme.all) { preset in
                            Text(preset.name).tag(preset)
                        }
                    }
                } label: {
                    Image(systemName: "paintpalette")
                }
            }

            if isPushing {
                ToolbarItem(placement: .topBarLeading) {
                    ProgressView()
                }
            }
        }
        .alert("Push failed", isPresented: .init(
            get: { pushError != nil },
            set: { if !$0 { pushError = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(pushError ?? "")
        }
        .task { await pull() }
    }

    private func pull() async {
        do {
            let fetched = try await client.fetchChildren(pageID: page.id)
            blockIDs = fetched.map(\.id)
            text = NotionMarkdown.text(from: fetched.map(\.block))
            phase = .ready
        } catch {
            phase = .failed(error.localizedDescription)
        }
    }

    private func push() async {
        isPushing = true
        defer { isPushing = false }
        do {
            try await client.replaceChildren(
                pageID: page.id,
                oldBlockIDs: blockIDs,
                with: NotionMarkdown.blocks(from: text)
            )
            // Re-pull so block ids stay valid for the next push and the editor
            // reflects exactly what Notion stored.
            let fetched = try await client.fetchChildren(pageID: page.id)
            blockIDs = fetched.map(\.id)
            text = NotionMarkdown.text(from: fetched.map(\.block))
        } catch {
            pushError = error.localizedDescription
        }
    }
}

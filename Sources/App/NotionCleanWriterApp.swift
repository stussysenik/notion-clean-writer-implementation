import SwiftUI

@main
struct NotionCleanWriterApp: App {
    var body: some Scene {
        WindowGroup {
            RootView()
        }
    }
}

/// Gates the app on a Notion integration token: setup screen until one is stored,
/// then the workspace page list.
struct RootView: View {
    @State private var token: String? = KeychainStore.loadToken()

    var body: some View {
        if let token {
            PageListView(client: NotionClient(token: token)) {
                KeychainStore.deleteToken()
                self.token = nil
            }
        } else {
            TokenSetupView { newToken in
                KeychainStore.saveToken(newToken)
                token = newToken
            }
        }
    }
}

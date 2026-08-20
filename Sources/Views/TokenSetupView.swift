import SwiftUI

/// First-run screen: collects the Notion internal-integration token.
struct TokenSetupView: View {
    var onSave: (String) -> Void

    @State private var token = ""

    private var trimmed: String {
        token.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    SecureField("ntn_…", text: $token)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                } header: {
                    Text("Integration token")
                } footer: {
                    Text("""
                    1. Open notion.so/my-integrations and create an internal integration.
                    2. Copy its secret here.
                    3. In Notion, open the page you want to write in → ••• → Connections → add your integration.
                    """)
                }

                Button("Connect") {
                    onSave(trimmed)
                }
                .disabled(trimmed.isEmpty)
            }
            .navigationTitle("Clean Writer")
        }
    }
}

import SwiftUI

/// Entry for an API key (Deepgram). The key goes to the Keychain and is never shown again.
struct APIKeyField: View {
    let keychain: KeychainStore
    var placeholder = "API key"
    @State private var draft = ""
    @State private var isSaved = false
    @State private var errorMessage: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                SecureField("API key", text: $draft, prompt: Text(isSaved ? "Saved — paste a new key to replace it" : placeholder))
                    .textContentType(.password)
                Button("Save") { save() }
                    .disabled(draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                if isSaved { Button("Remove", role: .destructive) { remove() } }
            }
            if isSaved {
                Label("A key is saved in your Keychain.", systemImage: "checkmark.seal").font(.caption).foregroundStyle(.secondary)
            }
            if let errorMessage { Text(errorMessage).font(.caption).foregroundStyle(.red) }
        }
        .onAppear { isSaved = (try? keychain.exists()) ?? false }
    }

    private func save() {
        do {
            try keychain.set(draft.trimmingCharacters(in: .whitespacesAndNewlines))
            draft = ""
            isSaved = true
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func remove() {
        do {
            try keychain.delete()
            isSaved = false
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

import SwiftUI

struct SettingsView: View {
    @EnvironmentObject var settings: Settings
    @Environment(\.dismiss) private var dismiss
    @State private var testResult: String?

    private let locales = [("sv-SE", "Svenska"), ("en-US", "English (US)"), ("en-GB", "English (UK)")]

    var body: some View {
        NavigationStack {
            Form {
                Section("Server") {
                    TextField("http://anthon-hermes.bshome:8642", text: $settings.serverURL)
                        .keyboardType(.URL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    SecureField("API key", text: $settings.apiKey)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    Button("Test connection") { Task { await test() } }
                    if let testResult { Text(testResult).font(.footnote).foregroundStyle(.secondary) }
                }
                Section("Integrations") {
                    NavigationLink {
                        IntegrationsView()
                    } label: {
                        Label("Tokens & services", systemImage: "key")
                    }
                    .disabled(!settings.isConfigured)
                }
                Section("Voice") {
                    Picker("Language", selection: $settings.localeIdentifier) {
                        ForEach(locales, id: \.0) { Text($0.1).tag($0.0) }
                    }
                    Toggle("Send automatically after a pause", isOn: $settings.autoSendOnSilence)
                    Toggle("Speak replies", isOn: $settings.speakReplies)
                }
                Section {
                    Text("Action button: Settings → Action Button → Shortcut → Hermes → Talk to Hermes. Away from home, connect OpenVPN first.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Settings")
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
    }

    private func test() async {
        testResult = "Testing…"
        do {
            try await HermesClient(baseURL: settings.serverURL, apiKey: settings.apiKey).health()
            testResult = "✓ Hermes is reachable"
        } catch {
            testResult = "✗ \(error.localizedDescription)"
        }
    }
}

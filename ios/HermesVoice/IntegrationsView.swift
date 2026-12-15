import SwiftUI

/// Add, replace or remove tokens stored on the Hermes VM. Values are write-only:
/// the app only ever learns which names are set.
struct IntegrationsView: View {
    @EnvironmentObject var settings: Settings
    @State private var setNames: Set<String> = []
    @State private var loading = false
    @State private var status: String?
    @State private var showCustom = false

    private var client: SecretsClient { SecretsClient(serverURL: settings.serverURL, apiKey: settings.apiKey) }
    private var customNames: [String] { setNames.subtracting(Integration.knownNames).sorted() }

    var body: some View {
        List {
            if let status {
                Section { Text(status).font(.footnote).foregroundStyle(.secondary) }
            }
            Section("Services") {
                ForEach(Integration.all) { integration in
                    NavigationLink {
                        IntegrationEditor(integration: integration, setNames: setNames, client: client) { await reload($0) }
                    } label: {
                        HStack {
                            Label(integration.title, systemImage: integration.icon)
                            Spacer()
                            if integration.fields.contains(where: { setNames.contains($0.name) }) {
                                Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
                            }
                        }
                    }
                }
            }
            Section("Other variables") {
                ForEach(customNames, id: \.self) { name in
                    Text(name).font(.body.monospaced())
                        .swipeActions {
                            Button("Delete", role: .destructive) { Task { await remove(name) } }
                        }
                }
                Button { showCustom = true } label: { Label("Add variable", systemImage: "plus") }
            }
        }
        .navigationTitle("Integrations")
        .overlay { if loading { ProgressView() } }
        .refreshable { await reload(nil) }
        .task { await reload(nil) }
        .sheet(isPresented: $showCustom) {
            CustomSecretSheet(client: client) { await reload($0) }
        }
    }

    private func reload(_ message: String?) async {
        loading = true
        defer { loading = false }
        do {
            setNames = Set(try await client.list())
            status = message
        } catch {
            status = "Could not reach the secrets service: \(error.localizedDescription)"
        }
    }

    private func remove(_ name: String) async {
        do {
            let r = try await client.delete(name)
            await reload("Removed \(name) (\(r.gateway ?? "ok"))")
        } catch { status = error.localizedDescription }
    }
}

private struct IntegrationEditor: View {
    let integration: Integration
    let setNames: Set<String>
    let client: SecretsClient
    let onChange: (String?) async -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var values: [String: String] = [:]
    @State private var saving = false
    @State private var error: String?

    var body: some View {
        Form {
            Section { Text(integration.help).font(.footnote).foregroundStyle(.secondary) }
            ForEach(integration.fields, id: \.name) { field in
                Section {
                    Group {
                        if field.secret {
                            SecureField(setNames.contains(field.name) ? "•••••• (set — type to replace)" : field.hint,
                                        text: binding(field.name))
                        } else {
                            TextField(setNames.contains(field.name) ? "(set — type to replace)" : field.hint,
                                      text: binding(field.name))
                        }
                    }
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    if setNames.contains(field.name) {
                        Button("Remove", role: .destructive) { Task { await remove(field.name) } }
                    }
                } header: {
                    Text("\(field.label) · \(field.name)")
                }
            }
            if let error { Section { Text(error).foregroundStyle(.red) } }
        }
        .navigationTitle(integration.title)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Save") { Task { await save() } }
                    .disabled(saving || values.values.allSatisfy { $0.trimmingCharacters(in: .whitespaces).isEmpty })
            }
        }
    }

    private func binding(_ name: String) -> Binding<String> {
        Binding(get: { values[name, default: ""] }, set: { values[name] = $0 })
    }

    private func save() async {
        saving = true
        defer { saving = false }
        var last: String?
        for (name, raw) in values {
            let value = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !value.isEmpty else { continue }
            do { last = try await client.set(name, value: value).gateway }
            catch { self.error = "\(name): \(error.localizedDescription)"; return }
        }
        values = [:]
        await onChange("Saved \(integration.title). Hermes \(last ?? "updated").")
        dismiss()
    }

    private func remove(_ name: String) async {
        do {
            let r = try await client.delete(name)
            await onChange("Removed \(name) (\(r.gateway ?? "ok"))")
            dismiss()
        } catch { self.error = error.localizedDescription }
    }
}

private struct CustomSecretSheet: View {
    let client: SecretsClient
    let onChange: (String?) async -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var value = ""
    @State private var error: String?

    private var validName: Bool { name.range(of: "^[A-Z][A-Z0-9_]{1,63}$", options: .regularExpression) != nil }

    var body: some View {
        NavigationStack {
            Form {
                Section(footer: Text("Uppercase letters, digits and _ (e.g. HOME_ASSISTANT_TOKEN).")) {
                    TextField("NAME", text: $name)
                        .textInputAutocapitalization(.characters)
                        .autocorrectionDisabled()
                        .font(.body.monospaced())
                    SecureField("Value", text: $value)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                }
                if let error { Section { Text(error).foregroundStyle(.red) } }
            }
            .navigationTitle("Add variable")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { Task { await save() } }.disabled(!validName || value.isEmpty)
                }
            }
        }
    }

    private func save() async {
        do {
            let r = try await client.set(name, value: value.trimmingCharacters(in: .whitespacesAndNewlines))
            await onChange("Saved \(name). Hermes \(r.gateway ?? "updated").")
            dismiss()
        } catch { self.error = error.localizedDescription }
    }
}

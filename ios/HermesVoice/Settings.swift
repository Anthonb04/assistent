import Foundation
import Security

/// User settings. Server URL and preferences live in UserDefaults, the API key in the Keychain.
@MainActor
final class Settings: ObservableObject {
    static let shared = Settings()

    @Published var serverURL: String {
        didSet { UserDefaults.standard.set(serverURL, forKey: "serverURL") }
    }
    @Published var localeIdentifier: String {
        didSet { UserDefaults.standard.set(localeIdentifier, forKey: "locale") }
    }
    @Published var speakReplies: Bool {
        didSet { UserDefaults.standard.set(speakReplies, forKey: "speakReplies") }
    }
    @Published var autoSendOnSilence: Bool {
        didSet { UserDefaults.standard.set(autoSendOnSilence, forKey: "autoSend") }
    }
    @Published var apiKey: String {
        didSet { Keychain.set(apiKey, for: "apiKey") }
    }

    private init() {
        let d = UserDefaults.standard
        serverURL = d.string(forKey: "serverURL") ?? "http://anthon-hermes.bshome:8642"
        localeIdentifier = d.string(forKey: "locale") ?? "sv-SE"
        speakReplies = d.object(forKey: "speakReplies") as? Bool ?? true
        autoSendOnSilence = d.object(forKey: "autoSend") as? Bool ?? true
        apiKey = Keychain.get("apiKey") ?? ""
    }

    var isConfigured: Bool { !serverURL.isEmpty && !apiKey.isEmpty }
}

enum Keychain {
    private static let service = "com.anthon.hermesvoice"

    static func set(_ value: String, for account: String) {
        let base: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
        ]
        SecItemDelete(base as CFDictionary)
        guard !value.isEmpty else { return }
        var add = base
        add[kSecValueData as String] = Data(value.utf8)
        add[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlock
        SecItemAdd(add as CFDictionary, nil)
    }

    static func get(_ account: String) -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
        ]
        var out: AnyObject?
        guard SecItemCopyMatching(query as CFDictionary, &out) == errSecSuccess,
              let data = out as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }
}

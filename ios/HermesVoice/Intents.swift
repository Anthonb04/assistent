import AppIntents

/// Assign this to the Action button: Settings → Action Button → Shortcut → Hermes → "Talk to Hermes".
struct TalkToHermesIntent: AppIntent {
    static let title: LocalizedStringResource = "Talk to Hermes"
    static let description = IntentDescription("Opens Hermes and starts listening.")
    static let openAppWhenRun = true

    @MainActor
    func perform() async throws -> some IntentResult {
        Assistant.shared.startListening()
        return .result()
    }
}

struct HermesShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: TalkToHermesIntent(),
            phrases: ["Talk to \(.applicationName)", "Ask \(.applicationName)"],
            shortTitle: "Talk to Hermes",
            systemImageName: "waveform"
        )
    }
}

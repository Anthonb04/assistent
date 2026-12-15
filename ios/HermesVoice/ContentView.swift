import SwiftUI

struct ContentView: View {
    @EnvironmentObject var assistant: Assistant
    @EnvironmentObject var transcriber: Transcriber
    @EnvironmentObject var settings: Settings
    @State private var showSettings = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                conversation
                Divider()
                controls
            }
            .navigationTitle("Hermes")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button { assistant.newConversation() } label: { Image(systemName: "square.and.pencil") }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showSettings = true } label: { Image(systemName: "gearshape") }
                }
            }
            .sheet(isPresented: $showSettings) { SettingsView() }
            .onAppear { if !settings.isConfigured { showSettings = true } }
        }
    }

    private var conversation: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 12) {
                    ForEach(assistant.messages) { Bubble(role: $0.role, text: $0.content) }
                    if transcriber.isRecording && !transcriber.transcript.isEmpty {
                        Bubble(role: "user", text: transcriber.transcript).opacity(0.6)
                    }
                    if !assistant.streamingReply.isEmpty {
                        Bubble(role: "assistant", text: assistant.streamingReply)
                    }
                    Color.clear.frame(height: 1).id("bottom")
                }
                .padding()
            }
            .onChange(of: assistant.streamingReply) { proxy.scrollTo("bottom") }
            .onChange(of: transcriber.transcript) { proxy.scrollTo("bottom") }
            .onChange(of: assistant.messages) { proxy.scrollTo("bottom") }
        }
    }

    private var controls: some View {
        VStack(spacing: 12) {
            Text(statusText)
                .font(.footnote)
                .foregroundStyle(isError ? .red : .secondary)
                .multilineTextAlignment(.center)
            Button {
                if assistant.phase == .speaking { assistant.stopSpeaking() } else { assistant.toggleListening() }
            } label: {
                Image(systemName: buttonIcon)
                    .font(.system(size: 34, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 84, height: 84)
                    .background(Circle().fill(transcriber.isRecording ? Color.red : Color.accentColor))
            }
            .disabled(assistant.phase == .thinking)
        }
        .padding()
    }

    private var isError: Bool { if case .error = assistant.phase { return true } else { return false } }

    private var statusText: String {
        switch assistant.phase {
        case .idle: return "Tap or press the Action button to talk"
        case .listening: return "Listening… tap to send"
        case .thinking: return "Thinking…"
        case .speaking: return "Speaking… tap to stop"
        case .error(let msg): return msg
        }
    }

    private var buttonIcon: String {
        switch assistant.phase {
        case .listening: return "stop.fill"
        case .speaking: return "speaker.slash.fill"
        case .thinking: return "ellipsis"
        default: return "mic.fill"
        }
    }
}

private struct Bubble: View {
    let role: String
    let text: String

    var body: some View {
        HStack {
            if role == "user" { Spacer(minLength: 40) }
            Text(text)
                .textSelection(.enabled)
                .padding(10)
                .background(role == "user" ? Color.accentColor.opacity(0.15) : Color(.secondarySystemBackground),
                            in: RoundedRectangle(cornerRadius: 14))
            if role != "user" { Spacer(minLength: 40) }
        }
    }
}

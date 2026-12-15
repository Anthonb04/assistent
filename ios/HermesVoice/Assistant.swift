import AVFoundation
import Foundation

/// Ties recording, the Hermes API and speech output together.
@MainActor
final class Assistant: ObservableObject {
    static let shared = Assistant()

    enum Phase: Equatable { case idle, listening, thinking, speaking, error(String) }

    @Published private(set) var phase: Phase = .idle
    @Published private(set) var messages: [ChatMessage] = []
    @Published private(set) var streamingReply = ""

    let transcriber = Transcriber()
    private let synthesizer = AVSpeechSynthesizer()
    private let speechDelegate = SpeechDelegate()
    private var settings: Settings { .shared }
    private var replyTask: Task<Void, Never>?

    private init() {
        transcriber.onFinished = { [weak self] text in self?.send(text) }
        synthesizer.delegate = speechDelegate
        speechDelegate.onFinish = { [weak self] in
            Task { @MainActor in if self?.phase == .speaking { self?.phase = .idle } }
        }
    }

    /// Entry point for the Action button / App Intent and the mic button.
    func startListening() {
        guard phase != .listening else { return }
        synthesizer.stopSpeaking(at: .immediate)
        replyTask?.cancel()
        Task {
            guard await Transcriber.requestPermissions() else {
                phase = .error("Microphone or speech permission denied. Enable them in Settings.")
                return
            }
            do {
                transcriber.stopOnSilence = settings.autoSendOnSilence
                try transcriber.start(localeIdentifier: settings.localeIdentifier)
                phase = .listening
            } catch {
                phase = .error(error.localizedDescription)
            }
        }
    }

    func toggleListening() {
        if transcriber.isRecording { transcriber.stop() } else { startListening() }
    }

    func newConversation() {
        replyTask?.cancel()
        synthesizer.stopSpeaking(at: .immediate)
        transcriber.cancel()
        messages = []
        streamingReply = ""
        phase = .idle
    }

    func send(_ text: String) {
        guard settings.isConfigured else {
            phase = .error("Set the server URL and API key in Settings first.")
            return
        }
        messages.append(ChatMessage(role: "user", content: text))
        streamingReply = ""
        phase = .thinking

        let client = HermesClient(baseURL: settings.serverURL, apiKey: settings.apiKey)
        let history = messages
        replyTask = Task {
            do {
                for try await delta in client.stream(messages: history) {
                    streamingReply += delta
                }
                let reply = streamingReply.trimmingCharacters(in: .whitespacesAndNewlines)
                messages.append(ChatMessage(role: "assistant", content: reply))
                streamingReply = ""
                if settings.speakReplies && !reply.isEmpty {
                    speak(reply)
                } else {
                    phase = .idle
                }
            } catch is CancellationError {
                phase = .idle
            } catch {
                phase = .error(error.localizedDescription)
            }
        }
    }

    private func speak(_ text: String) {
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .spokenAudio, options: [.duckOthers])
        try? AVAudioSession.sharedInstance().setActive(true)
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = AVSpeechSynthesisVoice(language: settings.localeIdentifier)
        phase = .speaking
        synthesizer.speak(utterance)
    }

    func stopSpeaking() {
        synthesizer.stopSpeaking(at: .immediate)
        phase = .idle
    }
}

private final class SpeechDelegate: NSObject, AVSpeechSynthesizerDelegate {
    var onFinish: (() -> Void)?
    func speechSynthesizer(_ s: AVSpeechSynthesizer, didFinish u: AVSpeechUtterance) { onFinish?() }
    func speechSynthesizer(_ s: AVSpeechSynthesizer, didCancel u: AVSpeechUtterance) { onFinish?() }
}

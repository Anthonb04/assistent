import AVFoundation
import Foundation
import Speech

/// Records from the microphone and transcribes live with Apple Speech (on-device when available).
/// Calls `onFinished` with the final transcript when stopped manually or after a pause in speech.
@MainActor
final class Transcriber: ObservableObject {
    @Published private(set) var transcript = ""
    @Published private(set) var isRecording = false

    var onFinished: ((String) -> Void)?
    var silenceTimeout: TimeInterval = 2.0
    var stopOnSilence = true

    private let engine = AVAudioEngine()
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var task: SFSpeechRecognitionTask?
    private var silenceTimer: Timer?
    private var finished = false

    static func requestPermissions() async -> Bool {
        let speech = await withCheckedContinuation { cont in
            SFSpeechRecognizer.requestAuthorization { cont.resume(returning: $0 == .authorized) }
        }
        let mic = await AVAudioApplication.requestRecordPermission()
        return speech && mic
    }

    func start(localeIdentifier: String) throws {
        guard !isRecording else { return }
        guard let recognizer = SFSpeechRecognizer(locale: Locale(identifier: localeIdentifier)),
              recognizer.isAvailable else {
            throw TranscriberError.recognizerUnavailable(localeIdentifier)
        }

        transcript = ""
        finished = false

        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.playAndRecord, mode: .measurement, options: [.duckOthers, .defaultToSpeaker])
        try session.setActive(true, options: .notifyOthersOnDeactivation)

        let request = SFSpeechAudioBufferRecognitionRequest()
        request.shouldReportPartialResults = true
        request.addsPunctuation = true
        if recognizer.supportsOnDeviceRecognition {
            request.requiresOnDeviceRecognition = true
        }
        self.request = request

        let input = engine.inputNode
        let format = input.outputFormat(forBus: 0)
        input.removeTap(onBus: 0)
        input.installTap(onBus: 0, bufferSize: 1024, format: format) { [weak request] buffer, _ in
            request?.append(buffer)
        }
        engine.prepare()
        try engine.start()
        isRecording = true
        resetSilenceTimer(initial: true)

        task = recognizer.recognitionTask(with: request) { [weak self] result, error in
            Task { @MainActor in
                guard let self else { return }
                if let result {
                    self.transcript = result.bestTranscription.formattedString
                    self.resetSilenceTimer(initial: false)
                    if result.isFinal { self.finish() }
                }
                if error != nil { self.finish() }
            }
        }
    }

    /// Stop recording and deliver the transcript.
    func stop() {
        guard isRecording else { return }
        request?.endAudio()
        // Give the recognizer a moment to emit a final result, then finish regardless.
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(600))
            self.finish()
        }
    }

    /// Stop without delivering anything.
    func cancel() {
        finished = true
        teardown()
    }

    private func finish() {
        guard !finished else { return }
        finished = true
        teardown()
        let text = transcript.trimmingCharacters(in: .whitespacesAndNewlines)
        if !text.isEmpty { onFinished?(text) }
    }

    private func teardown() {
        silenceTimer?.invalidate()
        silenceTimer = nil
        if engine.isRunning { engine.stop() }
        engine.inputNode.removeTap(onBus: 0)
        request?.endAudio()
        task?.cancel()
        task = nil
        request = nil
        isRecording = false
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    private func resetSilenceTimer(initial: Bool) {
        silenceTimer?.invalidate()
        guard stopOnSilence else { return }
        // Before anything is said, allow a longer pause.
        let timeout = initial ? 6.0 : silenceTimeout
        silenceTimer = Timer.scheduledTimer(withTimeInterval: timeout, repeats: false) { [weak self] _ in
            Task { @MainActor in self?.stop() }
        }
    }
}

enum TranscriberError: LocalizedError {
    case recognizerUnavailable(String)
    var errorDescription: String? {
        switch self {
        case .recognizerUnavailable(let id): return "Speech recognition is not available for \(id)."
        }
    }
}

import AVFoundation
import Speech

/// Records while the shortcut is held and turns speech into text. On-device when macOS supports it for the locale.
/// Audio is streamed straight to the recognizer and never written to disk.
@MainActor
final class SpeechService: ObservableObject {
    /// Words recognised so far (updates while you speak).
    @Published private(set) var liveText = ""
    /// Called once per hold with the final text ("" if nothing was heard).
    var onFinal: ((String) -> Void)?

    private let engine = AVAudioEngine()
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var task: SFSpeechRecognitionTask?
    private let recognizer: SFSpeechRecognizer?
    private(set) var isRunning = false
    private var delivered = true
    private var session = 0

    init() {
        recognizer = SFSpeechRecognizer(locale: Locale(identifier: "en-IN")) ?? SFSpeechRecognizer()
    }

    /// True when speech is converted on this Mac and not sent to Apple.
    var runsOnDevice: Bool { recognizer?.supportsOnDeviceRecognition ?? false }

    /// Starts listening. Returns a reason if it couldn't.
    @discardableResult
    func start() -> String? {
        guard !isRunning else { return nil }
        guard Permissions.microphone() == .granted, Permissions.speech() == .granted else {
            return "Allow Microphone and Speech in Settings first."
        }
        guard let recognizer, recognizer.isAvailable else { return "Speech recognition isn't available right now." }

        let input = engine.inputNode
        let format = input.outputFormat(forBus: 0)
        guard format.sampleRate > 0, format.channelCount > 0 else { return "No microphone found." }

        session += 1
        let id = session
        delivered = false
        liveText = ""

        let req = SFSpeechAudioBufferRecognitionRequest()
        req.shouldReportPartialResults = true
        req.addsPunctuation = true
        if recognizer.supportsOnDeviceRecognition { req.requiresOnDeviceRecognition = true }
        request = req

        input.removeTap(onBus: 0)
        input.installTap(onBus: 0, bufferSize: 2048, format: format) { buffer, _ in req.append(buffer) }
        engine.prepare()
        do { try engine.start() } catch {
            input.removeTap(onBus: 0)
            return "Couldn't start the microphone."
        }

        task = recognizer.recognitionTask(with: req) { [weak self] result, error in
            let text = result?.bestTranscription.formattedString
            let final = result?.isFinal ?? false
            Task { @MainActor in
                guard let self, self.session == id else { return }
                if let text { self.liveText = text }
                if final || error != nil { self.deliver() }
            }
        }
        isRunning = true
        return nil
    }

    /// The shortcut was released. The final text arrives through `onFinal`.
    func stop() {
        guard isRunning else { return }
        isRunning = false
        engine.stop()
        engine.inputNode.removeTap(onBus: 0)
        request?.endAudio()
        let id = session
        // If the recognizer is slow to finalise, deliver what we have.
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(1.8))
            if self.session == id { self.deliver() }
        }
    }

    private func deliver() {
        guard !delivered else { return }
        delivered = true
        task?.cancel(); task = nil; request = nil
        onFinal?(liveText.trimmingCharacters(in: .whitespacesAndNewlines))
    }
}

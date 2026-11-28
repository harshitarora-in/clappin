import AVFoundation
import Speech

/// Records while the shortcut is held. Two things come out of one hold:
/// - a 16 kHz mono WAV of what you said, which the cloud model transcribes and cleans (see `AIService`);
/// - Apple's on-device transcript, which is the fallback when there's no key or the cloud can't answer.
/// The WAV is written to the temporary folder and deleted once it has been sent.
@MainActor
final class SpeechService: ObservableObject {
    /// Words recognised so far (updates while you speak).
    @Published private(set) var liveText = ""
    /// How loud you are right now, 0 (silence) to 1 (strong voice). Smoothed. Drives the waves.
    @Published private(set) var level: Double = 0
    /// Called once per hold with the on-device text ("" if nothing was heard). Only after the shortcut is released.
    var onFinal: ((String) -> Void)?
    /// The recording from the last hold, complete once `stop()` has returned. The caller deletes it.
    private(set) var lastAudioURL: URL?
    /// How sure the on-device recogniser was of each word in the last hold, 0 to 1. A word with 0 means it didn't say.
    private(set) var lastConfidence: [String: Float] = [:]

    /// Where the recogniser found each word in the last hold, in seconds from the start of the recording.
    struct SpokenWord: Equatable {
        let word: String
        let start: Double
        let duration: Double
    }
    private(set) var lastWords: [SpokenWord] = []

    private let engine = AVAudioEngine()
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var task: SFSpeechRecognitionTask?
    private let recognizer: SFSpeechRecognizer?
    private var audioWriter: AudioWriter?
    private(set) var isRunning = false
    /// Your name and dictionary words, so the on-device recognizer expects them.
    var vocabulary: [String] = []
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
        lastConfidence = [:]
        lastWords = []

        let req = SFSpeechAudioBufferRecognitionRequest()
        req.shouldReportPartialResults = true
        req.addsPunctuation = true
        // Words the recognizer should expect, so "mic" isn't heard as "mike".
        req.contextualStrings = ["Clappin", "mic", "microphone", "keyboard", "shortcut", "Wi-Fi", "Slack", "deck"] + vocabulary
        if recognizer.supportsOnDeviceRecognition { req.requiresOnDeviceRecognition = true }
        request = req

        let url = FileManager.default.temporaryDirectory.appendingPathComponent("clappin-\(UUID().uuidString).wav")
        audioWriter = AudioWriter(url: url, input: format)
        lastAudioURL = audioWriter == nil ? nil : url

        input.removeTap(onBus: 0)
        level = 0
        input.installTap(onBus: 0, bufferSize: 1024, format: format, block: Self.tapBlock(req, writer: audioWriter) { [weak self] raw in
            Task { @MainActor in self?.push(raw) }
        })
        engine.prepare()
        do { try engine.start() } catch {
            input.removeTap(onBus: 0)
            audioWriter = nil
            if let url = lastAudioURL { try? FileManager.default.removeItem(at: url) }
            lastAudioURL = nil
            return "Couldn't start the microphone."
        }

        task = recognizer.recognitionTask(with: req) { [weak self] result, error in
            let text = result?.bestTranscription.formattedString
            let final = result?.isFinal ?? false
            // How sure the recogniser was of each word. Used to tell which words you say unclearly.
            var confidence: [String: Float] = [:]
            var spoken: [SpokenWord] = []
            for segment in result?.bestTranscription.segments ?? [] {
                let letters = segment.substring.lowercased().filter { $0.isLetter || $0 == "'" }
                if !letters.isEmpty { spoken.append(SpokenWord(word: letters, start: segment.timestamp, duration: segment.duration)) }
                let word = segment.substring.lowercased().filter { $0.isLetter || $0 == "'" }
                if !word.isEmpty { confidence[word] = min(confidence[word] ?? 1, segment.confidence) }
            }
            Task { @MainActor in
                guard let self, self.session == id else { return }
                if let text { self.liveText = text }
                if !confidence.isEmpty { self.lastConfidence = confidence }
                if !spoken.isEmpty { self.lastWords = spoken }
                // A final result can arrive mid-hold. Wait for the release so the whole sentence is delivered once.
                if (final || error != nil) && !self.isRunning { self.deliver() }
            }
        }
        isRunning = true
        return nil
    }

    /// The shortcut was released. Finishes the recording, then delivers the text through `onFinal`.
    func stop() {
        guard isRunning else { return }
        isRunning = false
        level = 0
        engine.stop()
        engine.inputNode.removeTap(onBus: 0)
        audioWriter = nil          // closing the writer finalises the WAV header
        request?.endAudio()
        let id = session
        // If the recognizer is slow to finalise, deliver what we have.
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(1.8))
            if self.session == id { self.deliver() }
        }
    }

    /// Rises quickly when you speak and falls gently when you stop, so the wave feels alive but not jittery.
    private func push(_ raw: Double) {
        guard isRunning else { return }
        level += (raw - level) * (raw > level ? 0.65 : 0.22)
    }

    /// Built outside the main actor because the audio system calls it on its own thread.
    nonisolated private static func tapBlock(_ req: SFSpeechAudioBufferRecognitionRequest, writer: AudioWriter?,
                                             onLevel: @escaping @Sendable (Double) -> Void) -> AVAudioNodeTapBlock {
        { buffer, _ in
            req.append(buffer)
            writer?.append(buffer)
            onLevel(Self.loudness(of: buffer))
        }
    }

    /// Loudness of one audio chunk, 0 to 1. Room hiss maps to 0, a normal speaking voice to roughly 0.5 to 1.
    nonisolated private static func loudness(of buffer: AVAudioPCMBuffer) -> Double {
        guard let samples = buffer.floatChannelData?[0] else { return 0 }
        let count = Int(buffer.frameLength)
        guard count > 0 else { return 0 }
        var sum: Float = 0
        for i in 0..<count { sum += samples[i] * samples[i] }
        let rms = (sum / Float(count)).squareRoot()
        let decibels = 20 * log10(max(rms, 1e-7))
        let unit = Double((decibels + 46) / 32)          // -46 dB is silence, -14 dB is a strong voice
        return min(max(unit, 0), 1)
    }

    private func deliver() {
        guard !delivered else { return }
        delivered = true
        task?.cancel(); task = nil; request = nil
        onFinal?(liveText.trimmingCharacters(in: .whitespacesAndNewlines))
    }
}

/// Converts the microphone's audio to 16 kHz mono 16-bit WAV, the size and format the cloud model takes.
/// Only ever called from the audio tap.
final class AudioWriter: @unchecked Sendable {
    private let file: AVAudioFile
    private let converter: AVAudioConverter
    private let target: AVAudioFormat
    private let ratio: Double

    init?(url: URL, input: AVAudioFormat) {
        guard let target = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: 16_000, channels: 1, interleaved: false),
              let converter = AVAudioConverter(from: input, to: target),
              let file = try? AVAudioFile(forWriting: url, settings: [
                  AVFormatIDKey: kAudioFormatLinearPCM,
                  AVSampleRateKey: 16_000,
                  AVNumberOfChannelsKey: 1,
                  AVLinearPCMBitDepthKey: 16,
                  AVLinearPCMIsFloatKey: false,
                  AVLinearPCMIsBigEndianKey: false,
                  AVLinearPCMIsNonInterleaved: false
              ]) else { return nil }
        self.file = file
        self.converter = converter
        self.target = target
        self.ratio = 16_000 / input.sampleRate
    }

    func append(_ buffer: AVAudioPCMBuffer) {
        let capacity = AVAudioFrameCount(Double(buffer.frameLength) * ratio) + 64
        guard let out = AVAudioPCMBuffer(pcmFormat: target, frameCapacity: capacity) else { return }
        var fed = false
        var error: NSError?
        converter.convert(to: out, error: &error) { _, status in
            if fed { status.pointee = .noDataNow; return nil }
            fed = true
            status.pointee = .haveData
            return buffer
        }
        if out.frameLength > 0 { try? file.write(from: out) }
    }
}

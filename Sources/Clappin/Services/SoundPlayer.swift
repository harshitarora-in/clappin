import AVFoundation

/// Says a word or sentence out loud with the Mac's own voice, so you can hear how it should sound.
/// Runs on this Mac. Nothing is sent anywhere.
@MainActor
final class SoundPlayer: NSObject, ObservableObject, AVSpeechSynthesizerDelegate {
    /// What is being said right now, so a button can show it is playing.
    @Published private(set) var playing: String?

    private let synth = AVSpeechSynthesizer()

    override init() {
        super.init()
        synth.delegate = self
    }

    /// Which English to speak. Set from the user's choice.
    var accent: Accent = .indian

    /// Voices that sound like a person. The others are the Mac's novelty voices (Bells, Bad News, Whisper).
    private static func isNatural(_ voice: AVSpeechSynthesisVoice) -> Bool {
        voice.identifier.hasPrefix("com.apple.voice.") || voice.identifier.hasPrefix("com.apple.ttsbundle.")
    }

    /// The best natural voice installed for an accent: premium or enhanced first, then the usual name for it.
    /// Falls back to the closest English when that accent has no voice on this Mac.
    static func voice(for accent: Accent) -> AVSpeechSynthesisVoice? {
        let all = AVSpeechSynthesisVoice.speechVoices()
        let favourite: [Accent: [String]] = [.indian: ["Rishi", "Aman", "Tara", "Veena"],
                                             .american: ["Samantha", "Ava", "Allison", "Nicky"],
                                             .british: ["Daniel", "Serena", "Kate", "Oliver"]]
        func pick(_ language: String) -> AVSpeechSynthesisVoice? {
            all.filter { $0.language == language && isNatural($0) }.max { a, b in
                func score(_ v: AVSpeechSynthesisVoice) -> Int {
                    v.quality.rawValue * 10 + (favourite[accent]?.firstIndex(of: v.name).map { 5 - $0 } ?? 0)
                }
                return score(a) < score(b)
            }
        }
        // India's English is closest to British, so use that before American when no Indian voice is installed.
        let order: [Accent: [String]] = [.indian: ["en-IN", "en-GB", "en-US"], .american: ["en-US", "en-GB"],
                                         .british: ["en-GB", "en-US"]]
        for language in order[accent] ?? [accent.language] { if let voice = pick(language) { return voice } }
        return AVSpeechSynthesisVoice(language: accent.language) ?? AVSpeechSynthesisVoice(language: "en-US")
    }

    /// The name of the voice that will be used, for showing in Settings. Includes a note when it isn't the exact accent.
    static func describe(_ accent: Accent) -> String {
        guard let voice = voice(for: accent) else { return "No voice found" }
        let exact = voice.language == accent.language
        let quality = voice.quality.rawValue >= 2 ? "" : ", standard quality"
        return exact ? "\(voice.name)\(quality)" : "\(voice.name) (no \(accent.label) voice installed)"
    }

    static func key(_ text: String, slow: Bool) -> String { (slow ? "slow:" : "") + text }

    func say(_ text: String, slow: Bool = false) {
        stop()
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = Self.voice(for: accent)
        utterance.rate = slow ? 0.34 : 0.46
        utterance.preUtteranceDelay = 0.05
        playing = Self.key(text, slow: slow)
        current = ObjectIdentifier(utterance)
        synth.speak(utterance)
    }

    func stop() {
        if synth.isSpeaking { synth.stopSpeaking(at: .immediate) }
        playing = nil
        current = nil
    }

    /// The utterance that owns `playing`. A late "finished" from an older one must not clear it.
    private var current: ObjectIdentifier?

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        let id = ObjectIdentifier(utterance)
        Task { @MainActor in if self.current == id { self.playing = nil } }
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        let id = ObjectIdentifier(utterance)
        Task { @MainActor in if self.current == id { self.playing = nil } }
    }
}

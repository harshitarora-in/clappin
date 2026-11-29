import Foundation

/// Pronunciation scoring from Microsoft Azure Speech. Sends one short recording and the text it should be, and gets
/// back how accurately each word and each sound was said. Used only for pronunciation practice, either with a
/// developer's own Azure key or through Clappin's online helper (see Platform), and only if "Online help" is on.
/// The recording is deleted from this Mac once it has been scored.
@MainActor
enum AzureSpeech {
    struct PhonemeScore: Equatable {
        /// The sound, in Azure's en-US phoneme names (SAPI).
        let phoneme: String
        /// 0 to 100.
        let accuracy: Double
    }

    struct WordScore: Equatable {
        let word: String
        /// 0 to 100.
        let accuracy: Double
        /// "None", "Omission", "Insertion" or "Mispronunciation".
        let error: String
        let phonemes: [PhonemeScore]
    }

    /// How natural the rhythm, stress and pitch of a phrase were. Only meaningful for more than one word.
    struct Prosody: Equatable {
        /// 0 to 100.
        let score: Double
        /// The pitch stayed flat through some words.
        let monotone: Bool
        /// Words after which the speaker paused where a pause isn't natural.
        let unexpectedBreaks: [String]
        /// Words after which a natural pause was missing.
        let missingBreaks: [String]
    }

    struct Result: Equatable {
        let recognized: String
        let accuracy: Double
        let completeness: Double
        let words: [WordScore]
        var prosody: Prosody? = nil

        func word(_ text: String) -> WordScore? {
            let key = text.lowercased()
            return words.first { $0.word.lowercased() == key }
        }
    }

    enum Failure: Error, Equatable {
        case notConfigured
        case http(Int)
        case badResponse
        /// Azure didn't hear any speech in the recording.
        case noSpeech
        /// Clappin's online helper (api.clappin.app) wouldn't score it. The code says why, such as `paused`.
        case platform(String)
    }

    /// Phoneme detail is only returned for en-US. Other locales give a blank or partial result.
    static let locale = "en-US"

    // Development: read from .env.local in debug builds, like the OpenRouter key. A release build never has the key.
    // It uses Clappin's online helper instead (see Platform), which holds the key.
    static var key: String? { AIService.devEnvValue("AZURE_SPEECH_KEY") }
    static var region: String? { AIService.devEnvValue("AZURE_SPEECH_REGION") }
    /// A key of this developer's own is set, so Azure is called directly.
    static var isConfigured: Bool { key != nil && region != nil }

    /// Scores a 16 kHz mono WAV against the text the speaker was asked to say. Clips must be 30 seconds or less.
    /// With no key of its own, it asks Clappin's online helper, but only when `online` is true.
    static func assess(_ wav: URL, reference: String, online: Bool = false) async throws -> Result {
        guard let key, let region else {
            guard online else { throw Failure.notConfigured }
            return try await Platform.assess(wav, reference: reference)
        }
        let config: [String: Any] = [
            "ReferenceText": reference,
            "GradingSystem": "HundredMark",
            "Granularity": "Phoneme",
            "Dimension": "Comprehensive",
            "EnableMiscue": true,
            // Rhythm, stress and pitch of the whole phrase. en-US only.
            "EnableProsodyAssessment": true,
        ]
        let header = try JSONSerialization.data(withJSONObject: config).base64EncodedString()

        var components = URLComponents(string: "https://\(region).stt.speech.microsoft.com/speech/recognition/conversation/cognitiveservices/v1")!
        components.queryItems = [URLQueryItem(name: "language", value: locale), URLQueryItem(name: "format", value: "detailed")]
        var request = URLRequest(url: components.url!)
        request.httpMethod = "POST"
        request.timeoutInterval = 20
        request.setValue(key, forHTTPHeaderField: "Ocp-Apim-Subscription-Key")
        request.setValue(header, forHTTPHeaderField: "Pronunciation-Assessment")
        request.setValue("audio/wav; codecs=audio/pcm; samplerate=16000", forHTTPHeaderField: "Content-Type")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.httpBody = try Data(contentsOf: wav)

        let (body, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw Failure.badResponse }
        guard http.statusCode == 200 else { throw Failure.http(http.statusCode) }
        return try parse(body)
    }

    /// Developer testing: one line per scored try, in a file on this Mac. No key and no audio. Helps explain a score.
    static func log(_ text: String) {
        guard AIService.isDeveloper else { return }
        let folder = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Clappin", isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let file = folder.appendingPathComponent("azure-debug.log")
        let line = "\(Date().formatted(date: .omitted, time: .standard)) \(text)\n"
        if let handle = try? FileHandle(forWritingTo: file) {
            handle.seekToEndOfFile()
            handle.write(Data(line.utf8))
            try? handle.close()
        } else {
            try? line.write(to: file, atomically: true, encoding: .utf8)
        }
    }

    /// Reads the detailed JSON. Public so it can be checked without calling the service.
    static func parse(_ data: Data) throws -> Result {
        guard let root = try JSONSerialization.jsonObject(with: data) as? [String: Any] else { throw Failure.badResponse }
        let status = root["RecognitionStatus"] as? String ?? ""
        if status == "NoMatch" || status == "InitialSilenceTimeout" { throw Failure.noSpeech }
        guard status == "Success", let best = (root["NBest"] as? [[String: Any]])?.first else { throw Failure.badResponse }

        // The REST response puts scores straight on the text, word and phoneme. The SDK nests them under
        // "PronunciationAssessment". Read either.
        func scores(_ d: [String: Any]) -> [String: Any] { (d["PronunciationAssessment"] as? [String: Any]) ?? d }
        let overall = scores(best)
        let words: [WordScore] = (best["Words"] as? [[String: Any]] ?? []).map { w in
            let wordScores = scores(w)
            let phonemes: [PhonemeScore] = (w["Phonemes"] as? [[String: Any]] ?? []).map { p in
                PhonemeScore(phoneme: p["Phoneme"] as? String ?? "", accuracy: number(scores(p), "AccuracyScore"))
            }
            return WordScore(word: w["Word"] as? String ?? "",
                             accuracy: number(wordScores, "AccuracyScore"),
                             error: wordScores["ErrorType"] as? String ?? "None",
                             phonemes: phonemes)
        }

        // Prosody: an overall score, plus per-word notes on pauses and flat pitch.
        var prosody: Prosody?
        if let score = (overall["ProsodyScore"] as? NSNumber)?.doubleValue {
            var monotone = false
            var unexpected: [String] = []
            var missing: [String] = []
            for w in best["Words"] as? [[String: Any]] ?? [] {
                let word = w["Word"] as? String ?? ""
                let feedback = (w["Feedback"] as? [String: Any]) ?? (scores(w)["Feedback"] as? [String: Any])
                guard let prosodyNotes = feedback?["Prosody"] as? [String: Any] else { continue }
                let pauses = (prosodyNotes["Break"] as? [String: Any])?["ErrorTypes"] as? [String] ?? []
                if pauses.contains("UnexpectedBreak") { unexpected.append(word) }
                if pauses.contains("MissingBreak") { missing.append(word) }
                let pitch = (prosodyNotes["Intonation"] as? [String: Any])?["ErrorTypes"] as? [String] ?? []
                if pitch.contains("Monotone") { monotone = true }
            }
            prosody = Prosody(score: score, monotone: monotone, unexpectedBreaks: unexpected, missingBreaks: missing)
        }
        return Result(recognized: best["Display"] as? String ?? "",
                      accuracy: number(overall, "AccuracyScore"),
                      completeness: number(overall, "CompletenessScore"),
                      words: words,
                      prosody: prosody)
    }

    /// Reads Clappin's online helper's reply, which is already tidied up:
    /// `{recognized, accuracy, completeness, words: [{word, accuracy, error, phonemes: [{phoneme, accuracy}]}], prosody}`.
    /// A refusal or "nothing heard" comes back as `{error, message}` and is thrown.
    static func parsePlatform(_ data: Data) throws -> Result {
        guard let root = try JSONSerialization.jsonObject(with: data) as? [String: Any] else { throw Failure.badResponse }
        if let code = root["error"] as? String { throw code == "no_speech" ? Failure.noSpeech : Failure.platform(code) }
        guard root["words"] is [[String: Any]] else { throw Failure.badResponse }
        let words: [WordScore] = (root["words"] as? [[String: Any]] ?? []).map { w in
            let phonemes: [PhonemeScore] = (w["phonemes"] as? [[String: Any]] ?? []).map { p in
                PhonemeScore(phoneme: p["phoneme"] as? String ?? "", accuracy: number(p, "accuracy"))
            }
            return WordScore(word: w["word"] as? String ?? "", accuracy: number(w, "accuracy"),
                             error: w["error"] as? String ?? "None", phonemes: phonemes)
        }
        var prosody: Prosody?
        if let p = root["prosody"] as? [String: Any], p["score"] is NSNumber {
            prosody = Prosody(score: number(p, "score"),
                              monotone: (p["monotone"] as? Bool) ?? false,
                              unexpectedBreaks: p["unexpectedBreaks"] as? [String] ?? [],
                              missingBreaks: p["missingBreaks"] as? [String] ?? [])
        }
        return Result(recognized: root["recognized"] as? String ?? "",
                      accuracy: number(root, "accuracy"),
                      completeness: number(root, "completeness"),
                      words: words, prosody: prosody)
    }

    private static func number(_ dict: [String: Any], _ key: String) -> Double {
        (dict[key] as? NSNumber)?.doubleValue ?? 0
    }
}

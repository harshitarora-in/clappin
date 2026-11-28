import AVFoundation

/// One word from the recogniser, with where it sits in the recording, in seconds.
struct TimedWord: Equatable {
    let word: String
    let start: Double
    let duration: Double
}

/// How much one word of a sentence stood out, compared with the other words in it.
struct WordEmphasis: Equatable, Identifiable {
    enum Role: Equatable {
        /// A content word that came out flat. It should be said louder and a little longer.
        case push
        /// A small word that was pushed too hard. It should go quick and soft.
        case quick
        /// Fine as it was said.
        case fine
    }

    /// Position in the sentence.
    let id: Int
    let word: String
    /// 0 (least emphasis in this sentence) to 1 (most).
    let weight: Double
    let role: Role
}

/// Finds which words of a sentence were stressed and which were not. Loudness and pitch are measured per word on this
/// Mac, from the same recording. The result is only relative to the rest of the sentence, so it says where the
/// emphasis fell, not whether it was perfect. Nothing is sent anywhere, and no audio is kept.
enum EmphasisAnalyzer {
    /// Small words that are normally said quick and soft in English. Everything else is a content word that should
    /// carry the weight of the sentence.
    static let smallWords: Set<String> = [
        "a", "an", "the", "to", "of", "on", "in", "at", "by", "for", "from", "with", "into", "about", "as",
        "and", "or", "but", "so", "if", "than", "that", "this", "these", "those", "it", "its", "is", "am", "are",
        "was", "were", "be", "been", "being", "do", "does", "did", "have", "has", "had", "will", "would", "can",
        "could", "should", "shall", "may", "might", "must", "not", "no", "i", "me", "my", "we", "us", "our", "you",
        "your", "he", "him", "his", "she", "her", "they", "them", "their", "there", "here", "let's", "let", "just",
        "then", "also", "some", "any", "all", "more", "very"
    ]

    /// At most this many words are called out to push, so the advice stays easy to act on.
    static let pushLimit = 3
    /// Below this share of the sentence's range a content word is called flat.
    static let pushBelow = 0.35
    /// Above this share a small word is called too strong.
    static let quickAbove = 0.65
    /// Measurements are in the stress check's units (2 per dB plus pitch). Below this spread, the words all sound alike
    /// and natural variation would look like emphasis, so nothing is called out.
    static let minimumRange = 8.0
    /// A pushed word must sit this far under the loudest word, and a quick word this close to it.
    static let pushGap = 6.0

    static func analyze(url: URL, words: [TimedWord]) -> [WordEmphasis]? {
        guard let file = try? AVAudioFile(forReading: url),
              let buffer = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: AVAudioFrameCount(file.length)),
              (try? file.read(into: buffer)) != nil,
              let channel = buffer.floatChannelData?[0],
              file.processingFormat.sampleRate == DeliveryAnalyzer.rate else { return nil }
        let samples = Array(UnsafeBufferPointer(start: channel, count: Int(buffer.frameLength)))
        return analyze(samples: samples, words: words)
    }

    static func analyze(samples: [Float], words: [TimedWord]) -> [WordEmphasis]? {
        guard words.count >= 3 else { return nil }
        let frame = DeliveryAnalyzer.frame
        let rate = DeliveryAnalyzer.rate
        let count = samples.count / frame
        guard count > 25 else { return nil }

        var level = [Double](repeating: -120, count: count)
        for i in 0..<count {
            var sum: Float = 0
            for j in (i * frame)..<((i + 1) * frame) { sum += samples[j] * samples[j] }
            level[i] = Double(10 * log10(max(sum / Float(frame), 1e-12)))
        }
        guard let peak = level.max(), peak > -50 else { return nil }
        let voiced = level.map { $0 > peak - 28 }

        // Pitch in semitones from the median of the whole sentence, so a word said higher than the rest stands out.
        let pitch = DeliveryAnalyzer.pitchTrack(samples: samples, frames: count, voiced: voiced)
        let hz = pitch.compactMap { $0 }.sorted()
        var semitones = [Double?](repeating: nil, count: count)
        if hz.count >= 6 {
            let median = hz[hz.count / 2]
            for i in 0..<count { if let p = pitch[i] { semitones[i] = 12 * log2(p / median) } }
        }

        // Each word: how loud its voiced frames were, and how high its voice went. The same mix as the stress check.
        let raw: [Double?] = words.map { word in
            let from = max(0, Int(word.start * rate) / frame - 1)
            let to = min(count, Int((word.start + word.duration) * rate) / frame + 2)
            guard from < to else { return nil }
            let frames = (from..<to).filter { voiced[$0] }
            guard frames.count >= 3 else { return nil }
            let loudness = frames.map { level[$0] }.reduce(0, +) / Double(frames.count) - peak
            let high = frames.compactMap { semitones[$0] }.sorted()
            let top = high.isEmpty ? 0 : high[Int(Double(high.count - 1) * 0.9)]
            return 2 * loudness + 1.2 * top
        }
        let measured = raw.enumerated().compactMap { index, value in value.map { (index, $0) } }
        guard measured.count >= 3, let low = measured.map(\.1).min(), let high = measured.map(\.1).max() else { return nil }
        // Too little difference to call anything out.
        guard high - low >= minimumRange else { return nil }

        return measured.map { index, value in
            let weight = (value - low) / (high - low)
            let word = words[index].word
            let key = word.lowercased().filter { $0.isLetter || $0 == "'" || $0 == "\u{2019}" }
            let role: WordEmphasis.Role
            let gap = high - value
            if !smallWords.contains(key), weight <= pushBelow, gap >= pushGap { role = .push }
            else if smallWords.contains(key), weight >= quickAbove, gap < pushGap { role = .quick }
            else { role = .fine }
            return WordEmphasis(id: index, word: word, weight: weight, role: role)
        }.limitedPushes()
    }
}

private extension Array where Element == WordEmphasis {
    /// Keeps only the flattest few content words as "push". The rest become fine, so the advice stays short.
    func limitedPushes() -> [WordEmphasis] {
        let pushes = filter { $0.role == .push }.sorted { $0.weight < $1.weight }.prefix(EmphasisAnalyzer.pushLimit).map(\.id)
        return map { item in
            guard item.role == .push, !pushes.contains(item.id) else { return item }
            return WordEmphasis(id: item.id, word: item.word, weight: item.weight, role: .fine)
        }
    }
}

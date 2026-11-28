import AVFoundation

/// Looks at how one word was *said*, not at what it was transcribed as. The recogniser only tells us the right
/// letters came out. This measures the beats of the word in the recording and which of them carries the weight
/// (louder, higher in pitch, longer). Worked out on this Mac. Nothing is sent anywhere, and no audio is kept.
struct StressResult: Equatable {
    enum Verdict: Equatable {
        /// The weight is on the right beat.
        case right
        /// The weight is on another beat. `heard` counts from 1.
        case wrong(heard: Int)
        /// Every beat has about the same weight, as in a syllable-by-syllable rhythm.
        case flat
        /// Couldn't tell. The beats in the recording didn't line up with the word.
        case unclear
    }

    let verdict: Verdict
    /// Beats found in the recording, and beats the word has.
    let beatsHeard: Int
    let beatsExpected: Int
    /// Which beat should carry the weight, from 1.
    let expectedStress: Int
    /// Relative weight of each beat found, for drawing. 0 to 1.
    let weights: [Double]
}

enum StressAnalyzer {
    private static let frame = DeliveryAnalyzer.frame
    private static let frameSeconds = DeliveryAnalyzer.frameSeconds

    /// Measures one word inside a recording. `start` and `duration` are where the recogniser found the word.
    static func check(url: URL, start: Double, duration: Double, word: SoundWord) -> StressResult? {
        guard let file = try? AVAudioFile(forReading: url),
              let buffer = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: AVAudioFrameCount(file.length)),
              (try? file.read(into: buffer)) != nil,
              let channel = buffer.floatChannelData?[0],
              file.processingFormat.sampleRate == DeliveryAnalyzer.rate else { return nil }
        let samples = Array(UnsafeBufferPointer(start: channel, count: Int(buffer.frameLength)))
        return check(samples: samples, start: start, duration: duration, word: word)
    }

    static func check(samples: [Float], start: Double, duration: Double, word: SoundWord) -> StressResult? {
        let syllables = word.syllables
        guard syllables.count >= 2, let stressIndex = syllables.firstIndex(where: SoundWord.isStressed) else { return nil }
        // The recogniser's timing can be a little off either side, so take a margin.
        let from = max(0, Int((start - 0.06) * DeliveryAnalyzer.rate))
        let to = min(samples.count, Int((start + duration + 0.08) * DeliveryAnalyzer.rate))
        guard to - from > frame * 12 else { return nil }
        return analyze(Array(samples[from..<to]), expected: syllables.count, stressed: stressIndex)
    }

    /// The analysis on the samples of one word.
    static func analyze(_ slice: [Float], expected: Int, stressed: Int) -> StressResult? {
        let count = slice.count / frame
        guard count >= 12 else { return nil }
        var level = [Double](repeating: -120, count: count)
        for i in 0..<count {
            var sum: Float = 0
            for j in (i * frame)..<((i + 1) * frame) { sum += slice[j] * slice[j] }
            level[i] = Double(10 * log10(max(sum / Float(frame), 1e-12)))
        }
        guard let peak = level.max(), peak > -50 else { return nil }
        let voiced = level.map { $0 > peak - 28 }
        guard let first = voiced.firstIndex(of: true), let last = voiced.lastIndex(of: true), last - first >= 10 else { return nil }

        // A light smoothing so one noisy frame isn't a beat.
        var smooth = level
        for i in 1..<(count - 1) { smooth[i] = (level[i - 1] + 2 * level[i] + level[i + 1]) / 4 }

        // Pitch of each voiced frame, in semitones from the word's median.
        let pitch = DeliveryAnalyzer.pitchTrack(samples: slice, frames: count, voiced: voiced)
        let hz = pitch.compactMap { $0 }
        var semitones = [Double?](repeating: nil, count: count)
        if hz.count >= 6 {
            let median = hz.sorted()[hz.count / 2]
            for i in 0..<count { if let p = pitch[i] { semitones[i] = 12 * log2(p / median) } }
        }

        // Beats: peaks in the loudness that stand out of the dips around them.
        var peaks = beats(smooth: smooth, from: first, to: last)
        guard !peaks.isEmpty else {
            return StressResult(verdict: .unclear, beatsHeard: 0, beatsExpected: expected, expectedStress: stressed + 1, weights: [])
        }
        peaks.sort { $0.index < $1.index }

        // Weight of a beat: mostly how loud it is, plus how high the voice goes on it. Length was tried and made
        // the result worse, because the end of a word is always stretched.
        var weights: [Double] = []
        for beat in peaks {
            let near = (max(first, beat.index - 3)...min(last, beat.index + 3)).compactMap { semitones[$0] }
            weights.append(2 * (beat.level - peak) + 1.2 * (near.max() ?? 0))
        }
        let ordered = weights.enumerated().sorted { $0.element > $1.element }
        let top = ordered[0]
        let margin = ordered.count > 1 ? top.element - ordered[1].element : 10
        let shown = scaled(weights)

        // Where in the word the weight fell, compared with where the stressed beat should be. Beats the
        // loudness missed don't matter: only the strongest one is needed.
        let span = Double(max(last - first, 1))
        let position = Double(peaks[top.offset].index - first) / span
        var sizes = [Double](repeating: 1, count: expected)
        sizes[stressed] = 1.6
        sizes[expected - 1] *= 1.2
        let total = sizes.reduce(0, +)
        var centres: [Double] = []
        var before = 0.0
        for size in sizes { centres.append((before + size / 2) / total); before += size }
        let width = 1 / Double(expected)
        let distance = abs(position - centres[stressed]) / width
        let nearest = centres.indices.min { abs(centres[$0] - position) < abs(centres[$1] - position) } ?? stressed

        let verdict: StressResult.Verdict
        if peaks.count == expected, margin < 1.0 { verdict = .flat }
        else if distance <= 0.85 { verdict = .right }
        else if distance >= 1.4, nearest != stressed { verdict = .wrong(heard: nearest + 1) }
        else { verdict = .unclear }
        return StressResult(verdict: verdict, beatsHeard: peaks.count, beatsExpected: expected,
                            expectedStress: stressed + 1, weights: shown)
    }

    private struct Beat { let index: Int; let level: Double; let prominence: Double }

    /// Local maxima at least 100 ms apart that rise 3 dB or more above the dips beside them.
    private static func beats(smooth: [Double], from: Int, to: Int) -> [Beat] {
        var found: [Beat] = []
        let minGap = Int(0.1 / frameSeconds)
        for i in max(from, 1)..<min(to, smooth.count - 1) where smooth[i] >= smooth[i - 1] && smooth[i] > smooth[i + 1] {
            // Lowest point before a higher one on each side.
            var left = smooth[i], j = i - 1
            while j >= from, smooth[j] <= smooth[i] { left = min(left, smooth[j]); j -= 1 }
            if j < from { left = smooth[from...i].min() ?? left }
            var right = smooth[i], k = i + 1
            while k <= to, smooth[k] <= smooth[i] { right = min(right, smooth[k]); k += 1 }
            if k > to { right = smooth[i...to].min() ?? right }
            let prominence = smooth[i] - max(left, right)
            if prominence >= 3 { found.append(Beat(index: i, level: smooth[i], prominence: prominence)) }
        }
        // Peaks too close together are one beat: keep the stronger.
        var kept: [Beat] = []
        for beat in found {
            if let last = kept.last, beat.index - last.index < minGap {
                if beat.level > last.level { kept[kept.count - 1] = beat }
            } else { kept.append(beat) }
        }
        return kept
    }

    private static func scaled(_ weights: [Double]) -> [Double] {
        guard let low = weights.min(), let high = weights.max(), high > low else { return weights.map { _ in 0.5 } }
        return weights.map { 0.25 + 0.75 * ($0 - low) / (high - low) }
    }
}

import AVFoundation

/// How a stretch of speech sounded: pace, pauses, pitch and energy. Worked out on this Mac from the recording.
/// Nothing here is sent anywhere, and no audio is kept.
struct DeliveryStats: Codable, Equatable {
    /// Whole recording, in seconds.
    var duration: Double
    /// First voiced moment to last, in seconds. Leading and trailing silence are left out.
    var span: Double
    /// Seconds with a voice.
    var speaking: Double
    /// Silences of at least 0.35 s inside the speech.
    var pauseCount: Int
    /// Silences of at least 1 s.
    var longPauseCount: Int
    var longestPause: Double
    /// Silence inside the span, as a share of it, 0 to 1.
    var pauseShare: Double
    /// Pitch spread in semitones (90th minus 10th percentile). Nil when too little of the speech was voiced.
    var pitchRange: Double?
    /// Phrases checked for how they end, and how many of those ended on a rise.
    var endingsChecked: Int
    var risingEnds: Int
    /// Level of the last phrase minus the rest, in dB. Below -6 means the voice fades at the end.
    var fade: Double?
    /// Average level of the speech, in dB below full scale.
    var level: Double
    /// Words in what was said. Filled in after recognition.
    var words: Int = 0
    /// For drawing: one entry per quarter second. True when someone was speaking.
    var activity: [Bool] = []
    /// For drawing: pitch per quarter second in semitones from the median, nil when unvoiced.
    var contour: [Double?] = []

    /// Words a minute over the span, pauses included. Nil when there is too little to measure.
    var pace: Double? { words >= 12 && span >= 5 ? Double(words) / span * 60 : nil }
    /// Pauses a minute.
    var pausesPerMinute: Double { span > 0 ? Double(pauseCount) / span * 60 : 0 }

    /// A copy with the drawing data removed, small enough to save with every sentence.
    var compact: DeliveryStats {
        var copy = self
        copy.activity = []
        copy.contour = []
        return copy
    }
}

enum DeliveryAnalyzer {
    static let rate = 16_000.0
    /// Energy frame, in samples (20 ms).
    static let frame = 320
    static let frameSeconds = 0.02
    private static let minPause = 0.35

    /// Analyses a 16 kHz mono recording. Returns nil when there is no voice to measure.
    static func analyze(url: URL) -> DeliveryStats? {
        guard let file = try? AVAudioFile(forReading: url),
              let buffer = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: AVAudioFrameCount(file.length)),
              (try? file.read(into: buffer)) != nil,
              let channel = buffer.floatChannelData?[0] else { return nil }
        let samples = Array(UnsafeBufferPointer(start: channel, count: Int(buffer.frameLength)))
        return analyze(samples: samples, sampleRate: file.processingFormat.sampleRate)
    }

    static func analyze(samples input: [Float], sampleRate: Double) -> DeliveryStats? {
        // Work at 16 kHz so the frame sizes mean the same thing for any recording.
        let samples = sampleRate == rate ? input : resample(input, from: sampleRate)
        let frameCount = samples.count / frame
        guard frameCount > 25 else { return nil }

        // Loudness of each 20 ms frame, in dB.
        var level = [Float](repeating: -120, count: frameCount)
        for i in 0..<frameCount {
            var sum: Float = 0
            for j in (i * frame)..<((i + 1) * frame) { sum += samples[j] * samples[j] }
            level[i] = 10 * log10(max(sum / Float(frame), 1e-12))
        }
        let sorted = level.sorted()
        let peak = sorted[Int(Double(sorted.count - 1) * 0.95)]
        guard peak > -50 else { return nil }
        let threshold = max(peak - 26, -60)

        var voiced = level.map { $0 > threshold }
        // Brief dips inside a word are not pauses, and tiny blips are not speech.
        fill(&voiced, gapsShorterThan: Int(0.12 / frameSeconds), value: true)
        fill(&voiced, gapsShorterThan: Int(0.06 / frameSeconds), value: false)
        guard let first = voiced.firstIndex(of: true), let last = voiced.lastIndex(of: true), last > first else { return nil }

        // Silences between the first and last voiced frame.
        var pauses: [Double] = []
        var phrases: [ClosedRange<Int>] = []
        var runStart = first
        var i = first
        while i <= last {
            if voiced[i] { i += 1; continue }
            var j = i
            while j <= last, !voiced[j] { j += 1 }
            let length = Double(j - i) * frameSeconds
            if length >= minPause {
                pauses.append(length)
                phrases.append(runStart...(i - 1))
                runStart = j
            }
            i = j
        }
        phrases.append(runStart...last)

        let span = Double(last - first + 1) * frameSeconds
        let speakingFrames = voiced[first...last].filter { $0 }.count
        let spoken = (first...last).filter { voiced[$0] }.map { Double(level[$0]) }
        let average = spoken.reduce(0, +) / Double(max(spoken.count, 1))

        // Pitch of each voiced frame.
        let pitch = pitchTrack(samples: samples, frames: frameCount, voiced: voiced)
        let voicedPitch = pitch.compactMap { $0 }
        var range: Double?
        var semitones = [Double?](repeating: nil, count: frameCount)
        if voicedPitch.count >= 40 {
            let median = voicedPitch.sorted()[voicedPitch.count / 2]
            for k in 0..<frameCount { if let p = pitch[k] { semitones[k] = 12 * log2(p / median) } }
            let st = semitones.compactMap { $0 }.sorted()
            range = st[Int(Double(st.count - 1) * 0.9)] - st[Int(Double(st.count - 1) * 0.1)]
        }

        // How each phrase ends: a clear rise at the end sounds like a question.
        var checked = 0, rising = 0
        for phrase in phrases where Double(phrase.count) * frameSeconds >= 0.8 {
            let tail = Int(0.25 / frameSeconds), before = Int(0.5 / frameSeconds)
            let endFrames = (phrase.upperBound - tail + 1)...phrase.upperBound
            let midFrames = (phrase.upperBound - tail - before + 1)...(phrase.upperBound - tail)
            let end = endFrames.compactMap { semitones[$0] }
            let mid = midFrames.compactMap { semitones[$0] }
            guard end.count >= 4, mid.count >= 6 else { continue }
            checked += 1
            if end.reduce(0, +) / Double(end.count) - mid.reduce(0, +) / Double(mid.count) >= 2 { rising += 1 }
        }

        // Does the voice fade at the end?
        var fade: Double?
        if phrases.count >= 2, let lastPhrase = phrases.last, Double(lastPhrase.count) * frameSeconds >= 0.8 {
            let tail = lastPhrase.filter { voiced[$0] }.map { Double(level[$0]) }
            if !tail.isEmpty { fade = tail.reduce(0, +) / Double(tail.count) - average }
        }

        // Drawing data, one point every quarter second.
        let step = Int(0.25 / frameSeconds)
        var activity: [Bool] = [], contour: [Double?] = []
        var k = first
        while k <= last {
            let window = k..<min(k + step, last + 1)
            activity.append(window.contains { voiced[$0] })
            let values = window.compactMap { semitones[$0] }
            contour.append(values.isEmpty ? nil : values.reduce(0, +) / Double(values.count))
            k += step
        }

        return DeliveryStats(
            duration: Double(samples.count) / rate, span: span, speaking: Double(speakingFrames) * frameSeconds,
            pauseCount: pauses.count, longPauseCount: pauses.filter { $0 >= 1 }.count, longestPause: pauses.max() ?? 0,
            pauseShare: pauses.reduce(0, +) / span, pitchRange: range, endingsChecked: checked, risingEnds: rising,
            fade: fade, level: average, activity: activity, contour: contour)
    }

    // MARK: Pieces

    /// Turns short runs of `!value` between `value` frames into `value`. Used to bridge dips and drop blips.
    private static func fill(_ mask: inout [Bool], gapsShorterThan limit: Int, value: Bool) {
        var i = 0
        while i < mask.count {
            if mask[i] == value { i += 1; continue }
            var j = i
            while j < mask.count, mask[j] != value { j += 1 }
            // Only bridge a gap that has `value` on both sides.
            if j - i < limit, i > 0, j < mask.count { for k in i..<j { mask[k] = value } }
            i = j
        }
    }

    /// Fundamental frequency per frame in Hz, for voiced frames. Autocorrelation over a 40 ms window at 8 kHz,
    /// which is plenty for the range of a speaking voice and four times cheaper than 16 kHz.
    @_optimize(speed)
    static func pitchTrack(samples: [Float], frames: Int, voiced: [Bool]) -> [Double?] {
        let low = rate / 2
        var down = [Float](repeating: 0, count: samples.count / 2)
        for i in 0..<down.count { down[i] = (samples[2 * i] + samples[2 * i + 1]) * 0.5 }
        let minLag = Int(low / 400), maxLag = Int(low / 70)
        let window = 320
        var track = [Double?](repeating: nil, count: frames)
        down.withUnsafeBufferPointer { s in
            var scores = [Float](repeating: 0, count: maxLag + 2)
            for i in 0..<frames where voiced[i] {
                let start = (i * frame + frame / 2) / 2 - window / 2
                guard start >= 0, start + window + maxLag + 1 <= s.count else { continue }
                var energy: Float = 0
                for j in 0..<window { energy += s[start + j] * s[start + j] }
                guard energy > 1e-6 else { continue }
                var best: Float = 0, bestLag = 0
                for lag in minLag...(maxLag + 1) {
                    var sum: Float = 0, lagEnergy: Float = 0
                    for j in 0..<window {
                        let delayed = s[start + j + lag]
                        sum += s[start + j] * delayed
                        lagEnergy += delayed * delayed
                    }
                    let score = sum / max((energy * lagEnergy).squareRoot(), 1e-9)
                    scores[lag] = score
                    if lag <= maxLag, score > best { best = score; bestLag = lag }
                }
                guard best >= 0.5, bestLag > minLag, bestLag <= maxLag else { continue }
                // An octave error picks double the real period. Prefer the shorter one when it is nearly as strong.
                let halfLag = bestLag / 2
                if halfLag > minLag, scores[halfLag] >= best * 0.9 { bestLag = halfLag }
                // Parabolic refinement between neighbouring lags.
                let a = scores[bestLag - 1], b = scores[bestLag], c = scores[bestLag + 1]
                let denominator = a - 2 * b + c
                let shift = denominator == 0 ? 0 : Double(0.5 * (a - c) / denominator)
                track[i] = low / (Double(bestLag) + max(-1, min(1, shift)))
            }
        }
        // A median over 5 frames removes jumps.
        var smooth = track
        for i in 0..<frames {
            let near = (max(0, i - 2)...min(frames - 1, i + 2)).compactMap { track[$0] }
            if track[i] != nil, near.count >= 3 { smooth[i] = near.sorted()[near.count / 2] } else { smooth[i] = nil }
        }
        return smooth
    }

    private static func resample(_ input: [Float], from sampleRate: Double) -> [Float] {
        let ratio = sampleRate / rate
        let count = Int(Double(input.count) / ratio)
        return (0..<count).map { input[min(Int(Double($0) * ratio), input.count - 1)] }
    }
}

/// Turns the numbers into plain advice, in the same shape as the other lessons.
enum DeliveryCoach {
    enum Tone { case good, watch }

    struct Finding: Identifiable, Equatable {
        let id: String
        let label: String
        let headline: String
        let tone: Tone
        let advice: String
    }

    /// Needs about this much speech to say anything fair.
    static let minimumSpan = 8.0

    static func enough(_ stats: DeliveryStats) -> Bool { stats.span >= minimumSpan }

    static func review(_ s: DeliveryStats) -> [Finding] {
        var list: [Finding] = []

        if let pace = s.pace {
            let wpm = Int(pace.rounded())
            if pace < 110 {
                list.append(.init(id: "pace", label: "Pace", headline: "\(wpm) words a minute", tone: .watch,
                                  advice: "A little slow. Slow talking is fine for big points, but keep the small words moving so people stay with you."))
            } else if pace > 175 {
                list.append(.init(id: "pace", label: "Pace", headline: "\(wpm) words a minute", tone: .watch,
                                  advice: "Quite fast. Take a breath at the end of each sentence, and slow down on the number or name that matters most."))
            } else {
                list.append(.init(id: "pace", label: "Pace", headline: "\(wpm) words a minute", tone: .good,
                                  advice: "A comfortable pace. Most listeners follow easily at this speed."))
            }
        }

        if s.longPauseCount >= 2 || s.longestPause >= 2 {
            list.append(.init(id: "pauses", label: "Pauses", headline: "Longest pause \(String(format: "%.1f", s.longestPause)) s", tone: .watch,
                              advice: "Thinking silences are fine, but a long gap in the middle of a sentence loses people. If you are searching for a word, say a short bridge like \u{201C}the point is\u{201D}."))
        } else if s.span >= 15, s.pausesPerMinute < 4 {
            list.append(.init(id: "pauses", label: "Pauses", headline: "\(s.pauseCount) \(s.pauseCount == 1 ? "pause" : "pauses")", tone: .watch,
                              advice: "Few pauses. Stop for a beat at the end of each thought, so listeners can catch up and your key points land."))
        } else {
            list.append(.init(id: "pauses", label: "Pauses", headline: "\(s.pauseCount) \(s.pauseCount == 1 ? "pause" : "pauses"), longest \(String(format: "%.1f", s.longestPause)) s", tone: .good,
                              advice: "Natural pauses. They give people time to take in what you said."))
        }

        if let range = s.pitchRange {
            if range < 4 {
                list.append(.init(id: "pitch", label: "Pitch", headline: "Range \(String(format: "%.0f", range)) semitones", tone: .watch,
                                  advice: "Flat. Pick the one word in each sentence that matters most and lift your voice on it. It makes you sound sure and interested."))
            } else {
                list.append(.init(id: "pitch", label: "Pitch", headline: "Range \(String(format: "%.0f", range)) semitones", tone: .good,
                                  advice: "Your voice moves up and down, which keeps people listening."))
            }
        }

        if s.endingsChecked >= 3 {
            if Double(s.risingEnds) / Double(s.endingsChecked) >= 0.5 {
                list.append(.init(id: "endings", label: "Sentence endings", headline: "\(s.risingEnds) of \(s.endingsChecked) ended going up", tone: .watch,
                                  advice: "Statements that end on a rise sound like questions. Let your voice step down on the last word when you are sure."))
            } else {
                list.append(.init(id: "endings", label: "Sentence endings", headline: "\(s.risingEnds) of \(s.endingsChecked) ended going up", tone: .good,
                                  advice: "Your statements end firmly, which sounds confident."))
            }
        }

        if let fade = s.fade, fade <= -6 {
            list.append(.init(id: "fade", label: "Energy", headline: "Fades at the end", tone: .watch,
                              advice: "Your voice drops on the last phrase. Keep your breath for the end, and finish as strongly as you started."))
        }
        return list
    }

    /// A line for the Progress screen, from many recordings.
    static func averagePitchRange(_ items: [DeliveryStats]) -> Double? {
        let values = items.compactMap(\.pitchRange)
        return values.isEmpty ? nil : values.reduce(0, +) / Double(values.count)
    }
}

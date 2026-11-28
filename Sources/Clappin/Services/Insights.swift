import Foundation

/// One finding about how you speak, worked out from your own sentences. Each can lead straight into practice.
struct Insight: Identifiable, Equatable {
    enum Tone { case good, watch, neutral }

    let id: String
    let label: String
    let symbol: String
    let headline: String
    let detail: String
    let tone: Tone
    /// What to practise for this finding, if there is something to practise.
    let drill: Drill?
    /// Button text when there is a drill.
    var action: String = "Practise"
}

enum InsightEngine {
    /// Enough speech to say anything fair.
    static var minimumWords: Int { SentenceStore.minimumSessionWords }

    static func build(from items: [Sentence]) -> [Insight] {
        let words = items.reduce(0) { $0 + $1.words }
        guard words >= minimumWords else { return [] }
        return [grammar(items), fillers(items, words: words), vocabulary(items), pronunciation(items), pace(items), delivery(items)]
            .compactMap { $0 }
    }

    private static func grammar(_ items: [Sentence]) -> Insight? {
        let checked = items.filter { $0.issues != nil }.count
        guard checked > 0 else { return nil }
        guard let top = CoachingPlan.patterns(from: items, limit: 1).first else {
            return Insight(id: "grammar", label: "Grammar", symbol: "text.badge.checkmark",
                           headline: "No slip repeats yet",
                           detail: "Clappin checked \(checked) sentences and found nothing that keeps coming back.",
                           tone: .good, drill: nil)
        }
        let example = top.examples.first.map { " \u{201C}\($0.said)\u{201D} \u{2192} \u{201C}\($0.better)\u{201D}." } ?? ""
        return Insight(id: "grammar", label: "Grammar", symbol: "text.badge.checkmark",
                       headline: top.title,
                       detail: "Came up in \(top.count) of \(checked) checked sentences.\(example)",
                       tone: .watch, drill: .fix(top))
    }

    private static func fillers(_ items: [Sentence], words: Int) -> Insight? {
        let stats = DayStats(items)
        guard let top = stats.fillerCounts.first else {
            return Insight(id: "fillers", label: "Fillers", symbol: "waveform.badge.minus",
                           headline: "No fillers caught", detail: "Across \(words.formatted()) words. Clappin counts English fillers.",
                           tone: .good, drill: nil)
        }
        let per100 = Double(stats.fillerTotal) / Double(max(words, 1)) * 100
        let tone: Insight.Tone = per100 < 2 ? .good : (per100 >= 4 ? .watch : .neutral)
        return Insight(id: "fillers", label: "Fillers", symbol: "waveform.badge.minus",
                       headline: "\(String(format: "%.1f", per100)) per 100 words",
                       detail: "\u{201C}\(top.word)\u{201D} is the one you use most, \(top.count) \(top.count == 1 ? "time" : "times"). \(stats.fillerTotal) fillers in total.",
                       tone: tone, drill: CoachingPlan.fillerDrill(from: items))
    }

    private static func vocabulary(_ items: [Sentence]) -> Insight? {
        guard let top = VocabPlan.candidates(from: items, limit: 1).first,
              let entry = VocabLibrary.entry(top.word) else { return nil }
        let swaps = entry.swaps.prefix(3).map(\.word).joined(separator: ", ")
        return Insight(id: "vocab", label: "Vocabulary", symbol: "text.book.closed",
                       headline: "\u{201C}\(top.word)\u{201D}, \(top.uses) times",
                       detail: "A plain word you lean on. Try: \(swaps).",
                       tone: .watch, drill: .vocab(word: top.word, uses: top.uses, sample: top.sample))
    }

    private static func pronunciation(_ items: [Sentence]) -> Insight? {
        guard let top = PronunciationPlan.candidates(from: items, limit: 1).first else { return nil }
        return Insight(id: "sound", label: "Pronunciation", symbol: "speaker.wave.2",
                       headline: "\u{201C}\(top.word.word)\u{201D}",
                       detail: "Said \(top.uses) \(top.uses == 1 ? "time" : "times"). It sounds like \(top.word.respelling.lowercased()).",
                       tone: top.unclear > 0 ? .watch : .neutral,
                       drill: .say(word: top.word.word, uses: top.uses, unclear: top.unclear), action: "Hear it and say it")
    }

    /// Words a minute while the shortcut was held, from every sentence with a measured length.
    private static func pace(_ items: [Sentence]) -> Insight? {
        let timed = items.filter { ($0.seconds ?? 0) >= 4 && $0.words >= 8 }
        let seconds = timed.reduce(0) { $0 + ($1.seconds ?? 0) }
        guard seconds >= 30 else { return nil }
        let wpm = Int((Double(timed.reduce(0) { $0 + $1.words }) / seconds * 60).rounded())
        let text: String
        let tone: Insight.Tone
        if wpm < 110 { text = "On the slow side. Fine for key points, but keep the small words moving."; tone = .watch }
        else if wpm > 175 { text = "Fast. Pause at the end of each thought so people can keep up."; tone = .watch }
        else { text = "A comfortable pace. Most listeners follow easily at this speed."; tone = .good }
        return Insight(id: "pace", label: "Pace", symbol: "speedometer", headline: "\(wpm) words a minute", detail: text, tone: tone, drill: nil)
    }

    /// Pauses and pitch, from recordings long enough to measure.
    private static func delivery(_ items: [Sentence]) -> Insight? {
        let measured = items.compactMap(\.delivery).filter { DeliveryCoach.enough($0) }
        let practice = CoachingPlan.deliveryDrill()
        guard measured.count >= 2 else {
            return Insight(id: "delivery", label: "Delivery", symbol: "waveform.path",
                           headline: "Not measured yet",
                           detail: "Talk for 8 seconds or more in one go, and Clappin measures your pauses and pitch on this Mac. Or do a 30 second talk now.",
                           tone: .neutral, drill: practice, action: "Try a talk")
        }
        let pitch = DeliveryCoach.averagePitchRange(measured)
        let pausesPerMinute = measured.reduce(0) { $0 + $1.pausesPerMinute } / Double(measured.count)
        let checked = measured.reduce(0) { $0 + $1.endingsChecked }
        let rising = measured.reduce(0) { $0 + $1.risingEnds }
        var notes: [String] = ["\(Int(pausesPerMinute.rounded())) pauses a minute"]
        if checked >= 3 { notes.append("\(Int((Double(rising) / Double(checked) * 100).rounded()))% of sentences end going up") }
        let flat = (pitch ?? 10) < 4
        let upspeak = checked >= 3 && Double(rising) / Double(checked) >= 0.5
        return Insight(id: "delivery", label: "Delivery", symbol: "waveform.path",
                       headline: pitch.map { "Pitch range \(String(format: "%.0f", $0)) semitones" } ?? "Pauses and pitch",
                       detail: "From \(measured.count) recordings: " + notes.joined(separator: ", ") + (flat ? ". A little flat." : upspeak ? ". Many endings rise." : "."),
                       tone: (flat || upspeak) ? .watch : .good, drill: practice, action: "Practise")
    }
}

import Foundation

/// Turns a word's sound-by-sound scores into plain advice: which sound, where in the word, and how to make it.
/// The scores come from the sound check. The advice is written for people who learned English as a second language,
/// with the usual slips in mind (th as t or d, v as w, short and long vowels, dropped endings).
struct SoundInsight: Identifiable, Equatable {
    enum Level: Equatable {
        /// Barely or not heard.
        case missing
        /// Heard, but hard to make out.
        case weak
        /// Close, with a small difference.
        case slightlyOff

        var label: String {
            switch self {
            case .missing: "Not heard"
            case .weak: "Hard to hear"
            case .slightlyOff: "Almost there"
            }
        }
    }

    let id: String
    /// "th as in think"
    let sound: String
    /// "near the end of the word"
    let place: String
    let level: Level
    let how: String
    /// A short word that has the sound, to listen to.
    let example: String
}

enum SoundCoach {
    /// Below this a sound is worth a mention. A word can score 88 and still have a sound to polish.
    static let polishBelow = 85.0

    /// The sounds that cost the most, worst first.
    static func insights(for word: AzureSpeech.WordScore, limit: Int = 2) -> [SoundInsight] {
        let count = word.phonemes.count
        let list: [SoundInsight] = word.phonemes.enumerated().compactMap { index, phoneme in
            guard phoneme.accuracy < polishBelow, let tip = tips[phoneme.phoneme.lowercased()] else { return nil }
            let level: SoundInsight.Level = phoneme.accuracy < 30 ? .missing : (phoneme.accuracy < 60 ? .weak : .slightlyOff)
            return SoundInsight(id: "\(index)-\(phoneme.phoneme)", sound: tip.sound, place: place(index, of: count),
                                level: level, how: tip.how, example: tip.example)
        }
        // Worst first: missing, then weak, then slightly off, keeping word order inside each group.
        let rank: (SoundInsight.Level) -> Int = { $0 == .missing ? 0 : ($0 == .weak ? 1 : 2) }
        return Array(list.enumerated().sorted {
            let a = rank($0.element.level), b = rank($1.element.level)
            return a != b ? a < b : $0.offset < $1.offset
        }.map(\.element).prefix(limit))
    }

    /// One line on how the word went, that points at what to do next.
    static func headline(score: Int, insights: [SoundInsight]) -> String {
        if score >= 95 { return "That is very clean." }
        if insights.isEmpty { return "Close to perfect. Say it once more at a natural pace to polish it." }
        return score >= 75 ? "Good. To get closer to 100, polish these:" : "To get to a pass, work on these:"
    }

    /// Advice on rhythm, stress and pitch for a phrase. Nil when there is nothing to say.
    static func prosodyAdvice(_ prosody: AzureSpeech.Prosody) -> [String] {
        var lines: [String] = []
        if prosody.monotone {
            lines.append("Your pitch stayed flat. Let your voice rise on the important words, and drop at the end of the sentence.")
        }
        if let word = prosody.unexpectedBreaks.first {
            lines.append("You paused after \u{201C}\(word)\u{201D} where a native speaker would keep going. Say the phrase as one flow.")
        }
        if let word = prosody.missingBreaks.first {
            lines.append("Take a short breath after \u{201C}\(word)\u{201D}. A small pause there makes it easier to follow.")
        }
        return lines
    }

    /// One line for the rhythm score.
    static func prosodyHeadline(_ score: Int) -> String {
        if score >= 90 { return "Natural rhythm." }
        if score >= 75 { return "Good rhythm. A little more life will help." }
        return "The rhythm needs work."
    }

    private static func place(_ index: Int, of count: Int) -> String {
        guard count > 2 else { return "in the word" }
        let position = Double(index) / Double(count - 1)
        if position <= 0.25 { return "at the start of the word" }
        if position >= 0.75 { return "near the end of the word" }
        return "in the middle of the word"
    }

    private struct Tip {
        let sound: String
        let how: String
        let example: String
    }

    /// Keyed by the sound names the sound check uses for American English.
    private static let tips: [String: Tip] = [
        "aa": Tip(sound: "\u{201C}ah\u{201D} as in father", how: "Open your mouth wide and keep your tongue low and flat.", example: "father"),
        "ae": Tip(sound: "\u{201C}a\u{201D} as in cat", how: "Drop your jaw and spread your lips a little. It is not \u{201C}e\u{201D}.", example: "cat"),
        "ah": Tip(sound: "\u{201C}u\u{201D} as in cup", how: "Short and relaxed, from the middle of your mouth. Don't open it as wide as \u{201C}ah\u{201D}.", example: "cup"),
        "ao": Tip(sound: "\u{201C}aw\u{201D} as in thought", how: "Round your lips and keep the sound open and a little long.", example: "thought"),
        "aw": Tip(sound: "\u{201C}ow\u{201D} as in now", how: "Start with your mouth wide, then glide to \u{201C}oo\u{201D}.", example: "now"),
        "ax": Tip(sound: "the soft \u{201C}uh\u{201D} (as in about)", how: "In English, weak beats shrink to a quick, relaxed \u{201C}uh\u{201D}. Don't say them in full.", example: "about"),
        "ay": Tip(sound: "\u{201C}i\u{201D} as in time", how: "Start with your mouth open, then glide up to \u{201C}ee\u{201D}.", example: "time"),
        "b": Tip(sound: "\u{201C}b\u{201D}", how: "Press both lips together, then let go with a little voice.", example: "bat"),
        "ch": Tip(sound: "\u{201C}ch\u{201D} as in chair", how: "Touch your tongue behind your top teeth, then release with a burst of air.", example: "chair"),
        "d": Tip(sound: "\u{201C}d\u{201D}", how: "Touch the tip of your tongue just behind the top teeth, lightly. Don't curl it back.", example: "day"),
        "dh": Tip(sound: "\u{201C}th\u{201D} as in this", how: "Put your tongue tip between your teeth and use your voice. Don't turn it into \u{201C}d\u{201D}.", example: "this"),
        "eh": Tip(sound: "\u{201C}e\u{201D} as in bed", how: "Mouth half open, tongue forward, and keep it short.", example: "bed"),
        "er": Tip(sound: "\u{201C}er\u{201D} as in bird", how: "Pull your tongue back without touching anything. Don't roll it.", example: "bird"),
        "ey": Tip(sound: "\u{201C}ay\u{201D} as in say", how: "Start in the middle and glide up to \u{201C}ee\u{201D}. It is not a pure \u{201C}e\u{201D}.", example: "say"),
        "f": Tip(sound: "\u{201C}f\u{201D}", how: "Rest your top teeth lightly on your bottom lip and blow air.", example: "fan"),
        "g": Tip(sound: "\u{201C}g\u{201D}", how: "Raise the back of your tongue, then release it with a little voice.", example: "go"),
        "h": Tip(sound: "\u{201C}h\u{201D}", how: "A light breath from your throat. Don't skip it.", example: "home"),
        "ih": Tip(sound: "\u{201C}i\u{201D} as in sit", how: "Short and relaxed. Don't stretch it into \u{201C}ee\u{201D}.", example: "sit"),
        "iy": Tip(sound: "\u{201C}ee\u{201D} as in see", how: "Long, with your lips spread.", example: "see"),
        "jh": Tip(sound: "\u{201C}j\u{201D} as in job", how: "Like \u{201C}ch\u{201D}, but with your voice on.", example: "job"),
        "k": Tip(sound: "\u{201C}k\u{201D}", how: "Raise the back of your tongue, then release a small puff of air.", example: "key"),
        "l": Tip(sound: "\u{201C}l\u{201D}", how: "Touch your tongue tip behind your top teeth and let the sound flow. At the end of a word, keep it clear.", example: "light"),
        "m": Tip(sound: "\u{201C}m\u{201D}", how: "Close your lips and hum.", example: "map"),
        "n": Tip(sound: "\u{201C}n\u{201D}", how: "Tongue tip behind your top teeth, voice through your nose. Don't skip it before another sound.", example: "net"),
        "ng": Tip(sound: "\u{201C}ng\u{201D} as in sing", how: "Raise the back of your tongue and send the voice through your nose. Don't add a \u{201C}g\u{201D}.", example: "sing"),
        "ow": Tip(sound: "\u{201C}o\u{201D} as in go", how: "Round your lips and glide toward \u{201C}oo\u{201D}. It is not a short \u{201C}o\u{201D}.", example: "go"),
        "oy": Tip(sound: "\u{201C}oy\u{201D} as in boy", how: "Start with \u{201C}aw\u{201D}, then glide to \u{201C}ee\u{201D}.", example: "boy"),
        "p": Tip(sound: "\u{201C}p\u{201D}", how: "Close your lips, then release a small puff of air.", example: "pen"),
        "r": Tip(sound: "\u{201C}r\u{201D}", how: "Curl your tongue back without touching anything, lips slightly round. Don't roll it.", example: "red"),
        "s": Tip(sound: "\u{201C}s\u{201D}", how: "Blow a thin, steady stream of air past your tongue. Don't drop it, especially in the middle or at the end of a word.", example: "sun"),
        "sh": Tip(sound: "\u{201C}sh\u{201D} as in ship", how: "Round your lips and pull your tongue back a little.", example: "ship"),
        "t": Tip(sound: "\u{201C}t\u{201D}", how: "Tongue tip just behind your top teeth, with a crisp burst of air. Don't curl your tongue back.", example: "top"),
        "th": Tip(sound: "\u{201C}th\u{201D} as in think", how: "Put your tongue tip between your teeth and blow air, with no voice. Don't turn it into \u{201C}t\u{201D}.", example: "think"),
        "uh": Tip(sound: "\u{201C}oo\u{201D} as in book", how: "Short, with your lips slightly round.", example: "book"),
        "uw": Tip(sound: "\u{201C}oo\u{201D} as in food", how: "Long, with your lips round and tight.", example: "food"),
        "v": Tip(sound: "\u{201C}v\u{201D}", how: "Rest your top teeth on your bottom lip and use your voice. Don't turn it into \u{201C}w\u{201D}.", example: "very"),
        "w": Tip(sound: "\u{201C}w\u{201D}", how: "Round your lips. Your teeth don't touch anything. Don't turn it into \u{201C}v\u{201D}.", example: "water"),
        "y": Tip(sound: "\u{201C}y\u{201D}", how: "Raise your tongue toward the roof of your mouth and glide into the next sound.", example: "yes"),
        "z": Tip(sound: "\u{201C}z\u{201D}", how: "Like \u{201C}s\u{201D}, but with your voice buzzing.", example: "zoo"),
        "zh": Tip(sound: "\u{201C}zh\u{201D} as in vision", how: "Like \u{201C}sh\u{201D}, but with your voice on.", example: "vision"),
    ]
}

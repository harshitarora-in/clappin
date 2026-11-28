import Foundation

/// A word that is easy to say wrongly, with how to say it. Respelling uses plain English sounds, and the
/// stressed beat is in capitals: par-TIK-yuh-ler-lee.
struct SoundWord: Equatable {
    let word: String
    let respelling: String
    let tip: String
    /// A short sentence that uses the word, for the second try.
    let sentence: String

    var syllables: [String] { respelling.split(separator: "-").map(String.init) }

    /// True for the syllable that carries the stress.
    static func isStressed(_ syllable: String) -> Bool {
        let letters = syllable.filter(\.isLetter)
        return !letters.isEmpty && letters == letters.uppercased()
    }
}

enum PronunciationLibrary {
    static func word(_ text: String) -> SoundWord? { index[text.lowercased()] }
    static var all: [SoundWord] { words }

    private static let index: [String: SoundWord] = Dictionary(uniqueKeysWithValues: words.map { ($0.word, $0) })

    private static let words: [SoundWord] = [
        .init(word: "particularly", respelling: "par-TIK-yuh-ler-lee", tip: "Five beats. Push the weight onto TIK, and keep the quick \u{201C}yuh\u{201D} in the middle. Don't squash it into \u{201C}par-tik-ly\u{201D}.", sentence: "I am particularly happy with the new design."),
        .init(word: "specifically", respelling: "spuh-SIF-ik-lee", tip: "Start with a soft \u{201C}spuh\u{201D}, then land on SIF. It ends in \u{201C}-ik-lee\u{201D}, not \u{201C}-ic-ally\u{201D}.", sentence: "Specifically, I need the numbers by Friday."),
        .init(word: "entrepreneur", respelling: "on-truh-pruh-NUR", tip: "The stress is at the end: NUR. Start with \u{201C}on\u{201D}, like the French word, not \u{201C}en\u{201D}.", sentence: "She is an entrepreneur building tools for teachers."),
        .init(word: "schedule", respelling: "SKED-jool", tip: "Start with \u{201C}sk\u{201D} in American English. The middle sounds like \u{201C}j\u{201D}. British English says \u{201C}SHED-yool\u{201D}, which is fine too.", sentence: "The schedule for next week is ready."),
        .init(word: "comfortable", respelling: "KUMF-ter-bul", tip: "Three beats, not four. The \u{201C}for\u{201D} almost disappears: KUMF-ter-bul.", sentence: "I feel comfortable with this plan."),
        .init(word: "wednesday", respelling: "WENZ-day", tip: "The first \u{201C}d\u{201D} is silent. Say WENZ, then day.", sentence: "Let's meet on Wednesday morning."),
        .init(word: "february", respelling: "FEB-roo-air-ee", tip: "Say the first \u{201C}r\u{201D}: FEB-roo, not FEB-yoo.", sentence: "The launch is planned for February."),
        .init(word: "business", respelling: "BIZ-nis", tip: "Two beats, not three. Drop the middle \u{201C}i\u{201D}: BIZ-nis.", sentence: "This is good for the business."),
        .init(word: "vegetable", respelling: "VEJ-tuh-bul", tip: "Three beats. The second \u{201C}e\u{201D} is not said: VEJ-tuh-bul.", sentence: "I always order a vegetable dish."),
        .init(word: "development", respelling: "dih-VEL-up-munt", tip: "Stress the second beat, VEL. The first beat is short and soft.", sentence: "Product development is going well."),
        .init(word: "environment", respelling: "en-VY-run-munt", tip: "Stress VY. Say the \u{201C}n\u{201D} before \u{201C}ment\u{201D}: en-VY-run-munt.", sentence: "The work environment here is great."),
        .init(word: "government", respelling: "GUV-urn-munt", tip: "Say the \u{201C}n\u{201D} in the middle: GUV-urn-munt, not \u{201C}guv-munt\u{201D}.", sentence: "The government changed the rule last year."),
        .init(word: "temperature", respelling: "TEM-pruh-chur", tip: "Four beats become three: TEM-pruh-chur. The \u{201C}a\u{201D} is not said.", sentence: "The temperature dropped overnight."),
        .init(word: "necessary", respelling: "NES-uh-sair-ee", tip: "Stress NES, then four short beats: NES-uh-sair-ee.", sentence: "It is necessary to test this first."),
        .init(word: "restaurant", respelling: "RES-tuh-rahnt", tip: "Stress RES. Three beats is natural: RES-tuh-rahnt.", sentence: "We booked a table at the restaurant."),
        .init(word: "interesting", respelling: "IN-trih-sting", tip: "Three beats, with the weight on IN. Many native speakers skip the middle \u{201C}e\u{201D}.", sentence: "That is an interesting idea."),
        .init(word: "different", respelling: "DIF-runt", tip: "Two beats is natural: DIF-runt. Stress the first.", sentence: "This version is different from the last."),
        .init(word: "important", respelling: "im-POR-tunt", tip: "Stress POR, the second beat. Don't push the first beat.", sentence: "It is important to start early."),
        .init(word: "experience", respelling: "ik-SPEER-ee-unts", tip: "Stress SPEER. Four beats, ending soft: ik-SPEER-ee-unts.", sentence: "She has a lot of experience in design."),
        .init(word: "opportunity", respelling: "op-er-TOO-nuh-tee", tip: "The stress is on TOO. The first two beats are quick: op-er.", sentence: "This is a big opportunity for us."),
        .init(word: "available", respelling: "uh-VAY-luh-bul", tip: "Stress VAY. The first beat is a soft \u{201C}uh\u{201D}.", sentence: "Is the team available on Monday?"),
        .init(word: "analysis", respelling: "uh-NAL-uh-sis", tip: "Stress NAL, the second beat. It starts with a soft \u{201C}uh\u{201D}.", sentence: "The analysis took a whole day."),
        .init(word: "analytics", respelling: "an-uh-LIT-iks", tip: "Stress LIT, the third beat: an-uh-LIT-iks.", sentence: "We check the analytics every morning."),
        .init(word: "strategy", respelling: "STRAT-uh-jee", tip: "Stress the first beat. Say a soft \u{201C}uh\u{201D} in the middle: STRAT-uh-jee.", sentence: "We need a clear strategy for next quarter."),
        .init(word: "category", respelling: "KAT-uh-gor-ee", tip: "Stress KAT. Four beats: KAT-uh-gor-ee.", sentence: "Which category does this belong to?"),
        .init(word: "pronunciation", respelling: "pruh-nun-see-AY-shun", tip: "It is not \u{201C}pro-NOUN\u{201D}. The stress is on AY. Start with \u{201C}pruh-nun\u{201D}.", sentence: "My pronunciation is getting better."),
        .init(word: "library", respelling: "LY-brair-ee", tip: "Say both \u{201C}r\u{201D} sounds: LY-brair-ee, not \u{201C}LY-berry\u{201D}.", sentence: "The library closes at eight."),
        .init(word: "probably", respelling: "PROB-uh-blee", tip: "Three beats, not four: PROB-uh-blee.", sentence: "We will probably ship on Friday."),
        .init(word: "literally", respelling: "LIT-er-uh-lee", tip: "Four beats, stress on LIT: LIT-er-uh-lee.", sentence: "He literally finished it in one hour."),
        .init(word: "usually", respelling: "YOO-zhoo-uh-lee", tip: "The middle sound is \u{201C}zh\u{201D}, like in \u{201C}vision\u{201D}: YOO-zhoo-uh-lee.", sentence: "I usually work from home on Fridays."),
        .init(word: "thorough", respelling: "THUR-oh", tip: "Two beats. The \u{201C}th\u{201D} is soft, and it ends in \u{201C}oh\u{201D}, not \u{201C}ow\u{201D}.", sentence: "She did a thorough review."),
        .init(word: "deliverable", respelling: "dih-LIV-er-uh-bul", tip: "Stress LIV, the second beat: dih-LIV-er-uh-bul.", sentence: "The first deliverable is due on Monday."),
        .init(word: "stakeholder", respelling: "STAYK-hohl-der", tip: "Two clear words joined: STAYK and HOHL-der. Say the \u{201C}h\u{201D}.", sentence: "Every stakeholder needs an update."),
        .init(word: "agenda", respelling: "uh-JEN-duh", tip: "Stress JEN, the second beat. The first beat is a soft \u{201C}uh\u{201D}.", sentence: "Let me share the agenda for today."),
        .init(word: "infrastructure", respelling: "IN-fruh-struk-chur", tip: "Stress IN, and let the middle beats be quick: IN-fruh-struk-chur.", sentence: "We are upgrading the infrastructure."),
        .init(word: "metrics", respelling: "MEH-triks", tip: "Two beats with the weight on MEH. The \u{201C}t\u{201D} is crisp.", sentence: "Which metrics matter most?"),
        .init(word: "colleague", respelling: "KOL-eeg", tip: "Two beats. The \u{201C}gue\u{201D} sounds like \u{201C}g\u{201D}: KOL-eeg.", sentence: "My colleague will join the call."),
        .init(word: "iteration", respelling: "it-er-AY-shun", tip: "Stress AY, the third beat: it-er-AY-shun.", sentence: "This is the third iteration."),
        .init(word: "vulnerable", respelling: "VUL-ner-uh-bul", tip: "Say the \u{201C}l\u{201D}: VUL-ner-uh-bul. Don't turn it into \u{201C}vun-ner-able\u{201D}.", sentence: "The old system is vulnerable."),
        .init(word: "revenue", respelling: "REV-uh-noo", tip: "Stress REV. Three beats, ending in \u{201C}noo\u{201D}.", sentence: "Revenue grew by ten percent."),
        .init(word: "acquire", respelling: "uh-KWYR", tip: "Two beats: a soft \u{201C}uh\u{201D}, then KWYR. The \u{201C}c\u{201D} is hard.", sentence: "We plan to acquire a small startup."),
        .init(word: "comprehensive", respelling: "kom-pruh-HEN-siv", tip: "Stress HEN, the third beat: kom-pruh-HEN-siv.", sentence: "We wrote a comprehensive plan."),
        .init(word: "hierarchy", respelling: "HY-er-ar-kee", tip: "Stress HY. Say the \u{201C}k\u{201D} sound: HY-er-ar-kee.", sentence: "The team has a flat hierarchy.")
    ]
}

/// Picks the tricky words you actually use, so practice is about your speech and not a word list.
enum PronunciationPlan {
    static let sessionLimit = 2
    static let practiceLimit = 6

    struct Candidate: Equatable {
        let word: SoundWord
        /// How many times it appeared in what you said.
        let uses: Int
        /// How many times the recogniser was unsure of it while you dictated.
        let unclear: Int
    }

    static func candidates(from items: [Sentence], limit: Int) -> [Candidate] {
        var uses: [String: Int] = [:]
        var unclear: [String: Int] = [:]
        for sentence in items {
            for token in CoachingPlan.tokens(sentence.cleaned ?? sentence.said) where PronunciationLibrary.word(token) != nil {
                uses[token, default: 0] += 1
            }
            for token in sentence.unclear ?? [] where PronunciationLibrary.word(token) != nil {
                unclear[token, default: 0] += 1
            }
        }
        return uses.keys
            .compactMap { key -> Candidate? in
                guard let word = PronunciationLibrary.word(key) else { return nil }
                return Candidate(word: word, uses: uses[key] ?? 0, unclear: unclear[key] ?? 0)
            }
            .sorted {
                let a = $0.uses + 3 * $0.unclear, b = $1.uses + 3 * $1.unclear
                return a != b ? a > b : $0.word.word < $1.word.word
            }
            .prefix(limit)
            .map { $0 }
    }

    static func drills(from items: [Sentence], limit: Int) -> [Drill] {
        candidates(from: items, limit: limit).map { .say(word: $0.word.word, uses: $0.uses, unclear: $0.unclear) }
    }

    /// Did the spoken text contain the word, and did the recogniser trust it? Confidence is 0 when the recogniser doesn't say.
    enum Outcome: Equatable { case clear, unsure, wrong }

    /// What Azure's scores say about the word. Thresholds are a starting point, to tune on real recordings.
    static func judge(_ score: AzureSpeech.WordScore?) -> Outcome {
        guard let score, score.error != "Omission" else { return .wrong }
        if score.error == "Mispronunciation" || score.accuracy < 55 { return .wrong }
        return score.accuracy < 75 ? .unsure : .clear
    }

    static func judge(heard: String, target: String, confidence: [String: Float]) -> Outcome {
        let spoken = CoachingPlan.tokens(heard)
        let word = target.lowercased()
        guard spoken.contains(word) else { return .wrong }
        let c = confidence[word] ?? 0
        return (c > 0 && c < 0.5) ? .unsure : .clear
    }
}

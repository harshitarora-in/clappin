import Foundation

/// A plain word that gets overused, with sharper choices and when to use each.
struct VocabEntry {
    struct Swap {
        let word: String
        /// When this one fits.
        let meaning: String
        let example: String
    }

    /// The word as shown to the user: "good", "a lot of".
    let word: String
    /// Every spoken form that counts as this word: ["thing", "things"].
    let forms: [String]
    let why: String
    let swaps: [Swap]
    /// More words that count as a good swap when judging, beyond the ones listed in `swaps`.
    let accepts: [String]
    let tip: String
    /// Short sentences that use the word, for practice.
    let clozes: [String]
    /// True when simply leaving the word out is a fine fix ("I really like it").
    let cuttable: Bool

    /// Word positions in `text` that are this word. Handles two and three word phrases.
    func highlight(in text: String) -> Set<Int> {
        let words = text.split(whereSeparator: \.isWhitespace).map { Self.norm(String($0)) }
        var found = Set<Int>()
        for form in forms {
            let parts = form.split(separator: " ").map(String.init)
            guard !parts.isEmpty, words.count >= parts.count else { continue }
            for start in 0...(words.count - parts.count) where Array(words[start..<start + parts.count]) == parts {
                for offset in 0..<parts.count { found.insert(start + offset) }
            }
        }
        return found
    }

    func uses(in text: String) -> Int {
        let words = text.split(whereSeparator: \.isWhitespace).map { Self.norm(String($0)) }
        var count = 0
        for form in forms {
            let parts = form.split(separator: " ").map(String.init)
            guard !parts.isEmpty, words.count >= parts.count else { continue }
            for start in 0...(words.count - parts.count) where Array(words[start..<start + parts.count]) == parts { count += 1 }
        }
        return count
    }

    static func norm(_ word: String) -> String { word.lowercased().filter { $0.isLetter || $0.isNumber } }

    /// The sentence with this word taken out, for judging a cut.
    func cut(_ sentence: String) -> String {
        let drop = highlight(in: sentence)
        return sentence.split(whereSeparator: \.isWhitespace).enumerated()
            .filter { !drop.contains($0.offset) }.map { String($0.element) }.joined(separator: " ")
    }
}

enum VocabLibrary {
    static func entry(_ word: String) -> VocabEntry? { all.first { $0.word == word } }

    static let all: [VocabEntry] = [
        VocabEntry(word: "good", forms: ["good"],
                   why: "\u{201C}Good\u{201D} is safe, but it doesn't tell the listener what was good. A sharper word shows you thought about it.",
                   swaps: [.init(word: "solid", meaning: "dependable and well done", example: "The plan looks solid."),
                           .init(word: "effective", meaning: "it works well", example: "That was an effective demo."),
                           .init(word: "strong", meaning: "high quality", example: "She gave a strong presentation."),
                           .init(word: "valuable", meaning: "worth having", example: "The feedback was valuable.")],
                   accepts: ["excellent", "great", "useful", "impressive", "successful", "productive", "helpful", "positive", "reliable"],
                   tip: "Ask yourself: good how? Then say that word: fast, clear, reliable, useful.",
                   clozes: ["The meeting was good.", "She did a good job on the report."], cuttable: false),
        VocabEntry(word: "very", forms: ["very"],
                   why: "\u{201C}Very\u{201D} props up a plain word. One strong word is shorter and clearer than \u{201C}very\u{201D} plus a weak one.",
                   swaps: [.init(word: "exhausted", meaning: "very tired", example: "I was exhausted after the launch."),
                           .init(word: "critical", meaning: "very important", example: "This deadline is critical."),
                           .init(word: "huge", meaning: "very big", example: "It was a huge improvement."),
                           .init(word: "excellent", meaning: "very good", example: "The results were excellent.")],
                   accepts: ["drained", "essential", "vital", "crucial", "enormous", "massive", "outstanding", "terrific", "fantastic", "tiny", "swamped", "thrilled", "delighted", "furious", "brilliant"],
                   tip: "When you hear yourself say \u{201C}very\u{201D}, stop and pick the one word that means \u{201C}very + that\u{201D}.",
                   clozes: ["I am very tired today.", "This is very important for the team."], cuttable: false),
        VocabEntry(word: "really", forms: ["really"],
                   why: "\u{201C}Really\u{201D} pushes a plain word instead of choosing a better one. Most of the time the sentence works without it.",
                   swaps: [.init(word: "genuinely", meaning: "you mean it", example: "I genuinely like this idea."),
                           .init(word: "truly", meaning: "strong, sincere feeling", example: "She is truly talented."),
                           .init(word: "especially", meaning: "more than the rest", example: "I'm especially happy with the design.")],
                   accepts: ["honestly", "particularly", "deeply", "seriously", "sincerely"],
                   tip: "Say the sentence again without \u{201C}really\u{201D}. If it still works, leave it out.",
                   clozes: ["I really like this idea.", "It was really hard to decide."], cuttable: true),
        VocabEntry(word: "nice", forms: ["nice"],
                   why: "\u{201C}Nice\u{201D} is polite but vague. Say what made it nice and people remember it.",
                   swaps: [.init(word: "pleasant", meaning: "easy and enjoyable", example: "It was a pleasant conversation."),
                           .init(word: "thoughtful", meaning: "shows care", example: "That was a thoughtful note."),
                           .init(word: "impressive", meaning: "makes people take notice", example: "The demo was impressive."),
                           .init(word: "well designed", meaning: "looks and works well", example: "The page is well designed.")],
                   accepts: ["kind", "friendly", "helpful", "clean", "elegant", "lovely", "polished", "warm", "welcoming"],
                   tip: "Name the reason: the look, the idea, the effort, the kindness.",
                   clozes: ["That is a nice design.", "She is a nice person to work with."], cuttable: false),
        VocabEntry(word: "thing", forms: ["thing", "things"],
                   why: "\u{201C}Thing\u{201D} hides what you mean, so the listener has to guess. A named noun is clearer.",
                   swaps: [.init(word: "point", meaning: "an idea in a discussion", example: "The main point is the deadline."),
                           .init(word: "issue", meaning: "a problem to fix", example: "We have one issue left."),
                           .init(word: "task", meaning: "work to do", example: "The next task is testing."),
                           .init(word: "risk", meaning: "something that could go wrong", example: "The biggest risk is time.")],
                   accepts: ["points", "issues", "tasks", "risks", "item", "items", "idea", "ideas", "problem", "problems", "matter", "matters", "priority", "priorities", "step", "steps"],
                   tip: "Name it: issue, task, idea, risk, update, decision.",
                   clozes: ["The main thing is the deadline.", "There are a few things we need to fix."], cuttable: false),
        VocabEntry(word: "big", forms: ["big"],
                   why: "\u{201C}Big\u{201D} doesn't say how it is big. A precise word sounds more professional.",
                   swaps: [.init(word: "major", meaning: "important in size or effect", example: "This is a major change."),
                           .init(word: "significant", meaning: "large enough to matter", example: "We saw a significant increase."),
                           .init(word: "substantial", meaning: "a large amount", example: "It needs a substantial budget."),
                           .init(word: "serious", meaning: "big and worrying", example: "That is a serious problem.")],
                   accepts: ["huge", "large", "critical", "considerable", "important", "enormous", "massive"],
                   tip: "Big in size, effect, or risk? Pick the word for that.",
                   clozes: ["This is a big problem.", "We made a big change."], cuttable: false),
        VocabEntry(word: "bad", forms: ["bad"],
                   why: "\u{201C}Bad\u{201D} is blunt and gives no detail. A specific word is more useful and sounds more thoughtful.",
                   swaps: [.init(word: "poor", meaning: "below the level you need", example: "The results were poor."),
                           .init(word: "disappointing", meaning: "worse than expected", example: "The turnout was disappointing."),
                           .init(word: "risky", meaning: "likely to cause trouble", example: "That plan is risky."),
                           .init(word: "flawed", meaning: "has a real problem", example: "The design is flawed.")],
                   accepts: ["weak", "serious", "unhelpful", "harmful", "terrible", "unacceptable", "unclear", "problematic"],
                   tip: "Bad how? Poor quality, risky, disappointing, or wrong?",
                   clozes: ["The results were bad.", "That is a bad idea."], cuttable: false),
        VocabEntry(word: "important", forms: ["important"],
                   why: "Everything is \u{201C}important\u{201D} when you say it every time. A stronger word shows what matters most.",
                   swaps: [.init(word: "critical", meaning: "things fail without it", example: "This step is critical."),
                           .init(word: "essential", meaning: "you can't do without it", example: "Clear goals are essential."),
                           .init(word: "a priority", meaning: "do it first", example: "Security is a priority."),
                           .init(word: "key", meaning: "the main part", example: "Timing is key.")],
                   accepts: ["crucial", "vital", "priority", "fundamental", "necessary"],
                   tip: "Say why it matters in the same sentence: \u{201C}critical, because the launch depends on it\u{201D}.",
                   clozes: ["This is important for the launch.", "It is important to start early."], cuttable: false),
        VocabEntry(word: "get", forms: ["get", "gets", "got", "getting"],
                   why: "\u{201C}Get\u{201D} means a dozen things. A precise verb makes the sentence clearer in one word.",
                   swaps: [.init(word: "receive", meaning: "something arrives", example: "I received your email."),
                           .init(word: "understand", meaning: "you follow the idea", example: "I understand what you mean."),
                           .init(word: "become", meaning: "a change over time", example: "It became clear last week."),
                           .init(word: "obtain", meaning: "you work to have it", example: "We need to obtain approval.")],
                   accepts: ["received", "understood", "became", "obtained", "bring", "brought", "fetch", "reach", "reached", "earn", "earned", "gain", "gained", "arrange", "arranged", "buy", "bought"],
                   tip: "Ask what \u{201C}get\u{201D} really means in this sentence: receive, understand, become, buy?",
                   clozes: ["I got your email.", "I get what you mean."], cuttable: false),
        VocabEntry(word: "a lot of", forms: ["a lot of", "lots of"],
                   why: "\u{201C}A lot of\u{201D} is casual. In meetings and emails a clear quantity sounds sharper.",
                   swaps: [.init(word: "many", meaning: "things you can count", example: "We have many customers."),
                           .init(word: "plenty of", meaning: "more than enough", example: "There is plenty of time."),
                           .init(word: "numerous", meaning: "a formal \u{201C}many\u{201D}", example: "We got numerous requests."),
                           .init(word: "a great deal of", meaning: "a lot of something uncountable", example: "It took a great deal of effort.")],
                   accepts: ["much", "several", "countless", "a number of", "considerable", "significant", "substantial"],
                   tip: "If you can give a number or a size, say it: \u{201C}about 40\u{201D}, \u{201C}most of\u{201D}.",
                   clozes: ["We have a lot of work.", "There are a lot of bugs."], cuttable: false),
        VocabEntry(word: "help", forms: ["help"],
                   why: "\u{201C}Help\u{201D} is correct but flat. A precise verb tells people what you are asking for.",
                   swaps: [.init(word: "support", meaning: "back someone up", example: "Can you support me on this?"),
                           .init(word: "assist", meaning: "do part of the work", example: "She will assist with testing."),
                           .init(word: "enable", meaning: "make it possible", example: "This tool enables the team."),
                           .init(word: "guide", meaning: "show the way", example: "Can you guide me through it?")],
                   accepts: ["supports", "assists", "enables", "guides", "contribute", "contributes", "unblock", "unblocks", "back"],
                   tip: "What kind of help? Do the work, show the way, or remove a block?",
                   clozes: ["Can you help me with this?", "This will help the team."], cuttable: false),
        VocabEntry(word: "I think", forms: ["i think"],
                   why: "Starting every opinion with \u{201C}I think\u{201D} makes you sound unsure, even when you are not. Mix in firmer openings.",
                   swaps: [.init(word: "I recommend", meaning: "you suggest an action", example: "I recommend we ship on Friday."),
                           .init(word: "my view is", meaning: "you state your position", example: "My view is that we are ready."),
                           .init(word: "I suggest", meaning: "a polite push", example: "I suggest we start with the demo."),
                           .init(word: "I believe", meaning: "you're confident but open", example: "I believe this is the right plan.")],
                   accepts: ["i propose", "in my view", "my take", "i'd say", "i would say", "it seems", "clearly", "i am confident"],
                   tip: "Use \u{201C}I think\u{201D} when you are really unsure. For a decision, say \u{201C}I recommend\u{201D}.",
                   clozes: ["I think we should ship on Friday.", "I think this is the right plan."], cuttable: true),
        VocabEntry(word: "just", forms: ["just"],
                   why: "\u{201C}Just\u{201D} makes you sound like you are apologising: \u{201C}I just wanted to check\u{201D}. Say it directly.",
                   swaps: [.init(word: "I wanted to", meaning: "a direct, calm start", example: "I wanted to check the status."),
                           .init(word: "I am checking", meaning: "state what you are doing", example: "I am checking the status."),
                           .init(word: "quick question", meaning: "a friendly, direct opener", example: "Quick question about the invoice.")],
                   accepts: ["i need", "i would like to", "i'd like to", "i am writing to"],
                   tip: "Delete \u{201C}just\u{201D} and say the sentence again. It sounds more confident.",
                   clozes: ["I just wanted to check the status.", "I just need a quick answer."], cuttable: true)
    ]
}

/// Finds the plain words you lean on, so practice is about your own habits.
enum VocabPlan {
    static let sessionLimit = 1
    static let practiceLimit = 4
    /// A word has to be used this often before it gets a drill.
    static let minimumUses = 3

    struct Candidate: Equatable {
        let word: String
        let uses: Int
        /// One of your own sentences with the word in it.
        let sample: String
        static func == (a: Candidate, b: Candidate) -> Bool { a.word == b.word && a.uses == b.uses }
    }

    static func candidates(from items: [Sentence], limit: Int) -> [Candidate] {
        var found: [Candidate] = []
        for entry in VocabLibrary.all {
            var uses = 0
            var sample: String?
            for sentence in items {
                let text = sentence.cleaned ?? sentence.said
                let n = entry.uses(in: text)
                guard n > 0 else { continue }
                uses += n
                if sample == nil || (sample.map(wordCount) ?? 0) > 22, let piece = shortSentence(in: text, containing: entry) {
                    sample = piece
                }
            }
            if uses >= minimumUses, let sample { found.append(Candidate(word: entry.word, uses: uses, sample: sample)) }
        }
        return found.sorted { $0.uses != $1.uses ? $0.uses > $1.uses : $0.word < $1.word }.prefix(limit).map { $0 }
    }

    static func drills(from items: [Sentence], limit: Int) -> [Drill] {
        candidates(from: items, limit: limit).map { .vocab(word: $0.word, uses: $0.uses, sample: $0.sample) }
    }

    private static func wordCount(_ text: String) -> Int { text.split(whereSeparator: \.isWhitespace).count }

    /// The sentence that holds the word, if it is short enough to say back.
    private static func shortSentence(in text: String, containing entry: VocabEntry) -> String? {
        var best: String?
        text.enumerateSubstrings(in: text.startIndex..., options: .bySentences) { piece, _, _, stop in
            guard let piece = piece?.trimmingCharacters(in: .whitespacesAndNewlines),
                  entry.uses(in: piece) > 0, (4...22).contains(wordCount(piece)) else { return }
            best = piece
            stop = true
        }
        return best
    }

    enum Outcome: Equatable {
        /// A good swap was said.
        case swapped(String)
        /// The word was dropped and the sentence still stands.
        case cut
        case missed
    }

    static func judge(heard: String, entry: VocabEntry, target: String) -> Outcome {
        let spoken = " " + heard.split(whereSeparator: \.isWhitespace).map { VocabEntry.norm(String($0)) }.filter { !$0.isEmpty }.joined(separator: " ") + " "
        var options = entry.swaps.map(\.word) + entry.accepts
        options = options.map { $0.split(separator: " ").map { VocabEntry.norm(String($0)) }.joined(separator: " ") }
        for option in options where spoken.contains(" \(option) ") {
            return .swapped(option)
        }
        if entry.cuttable, entry.uses(in: heard) == 0,
           CoachingPlan.matches(heard: heard, target: entry.cut(target)) {
            return .cut
        }
        return .missed
    }
}

import Foundation

/// One recurring slip, grouped across your sentences. Each drill in a session is built from one of these.
struct Pattern: Identifiable, Equatable {
    struct Example: Equatable {
        let said: String
        let better: String
        /// The whole sentence the slip came from, for context.
        let sentence: String
    }

    let id: String
    let title: String
    let kind: Issue.Kind
    let examples: [Example]
    /// How many different sentences showed this pattern.
    let count: Int
}

/// One exercise in a session.
enum Drill: Identifiable, Equatable {
    case fix(Pattern)
    /// Talk for a short while without a filler you use often.
    case filler(word: String, timesBefore: Int, wordsBefore: Int)
    /// Say a tricky word clearly. `uses` is how often you said it, `unclear` how often it was heard badly.
    case say(word: String, uses: Int, unclear: Int)
    /// Swap an overused plain word for sharper ones. `sample` is one of your own sentences that uses it.
    case vocab(word: String, uses: Int, sample: String)
    /// Talk for a while on a topic and get feedback on pace, pauses and pitch.
    case delivery(topic: String)

    var id: String {
        switch self {
        case .fix(let pattern): "fix-" + pattern.id
        case .filler(let word, _, _): "filler-" + word
        case .say(let word, _, _): "say-" + word
        case .vocab(let word, _, _): "vocab-" + word
        case .delivery: "delivery"
        }
    }

    var title: String {
        switch self {
        case .fix(let pattern): pattern.title
        case .filler(let word, _, _): "Talk without \"\(word)\""
        case .say(let word, _, _): "Say \"\(word)\""
        case .vocab(let word, _, _): "Beyond \"\(word)\""
        case .delivery: "How you sound"
        }
    }

    var kindLabel: String {
        switch self {
        case .fix(let pattern): pattern.kind.label
        case .filler: "Fillers"
        case .say: "Pronunciation"
        case .vocab: "Vocabulary"
        case .delivery: "Delivery"
        }
    }
}

/// Turns saved sentences into a session: the slips that repeat most, plus one filler drill when a filler keeps coming up.
enum CoachingPlan {
    static let patternLimit = 3
    /// A filler has to show up this many times before it gets a drill of its own.
    static let fillerMinimum = 3

    static func drills(from items: [Sentence]) -> [Drill] {
        var list: [Drill] = patterns(from: items).map { .fix($0) }
        if let filler = fillerDrill(from: items) { list.append(filler) }
        list += PronunciationPlan.drills(from: items, limit: PronunciationPlan.sessionLimit)
        list += VocabPlan.drills(from: items, limit: VocabPlan.sessionLimit)
        return list
    }

    /// Things to talk about for the delivery exercise. One a day, so it changes without being random.
    static let deliveryTopics = [
        "Explain what you worked on today, as if to a teammate.",
        "Describe your product to someone who has never heard of it.",
        "Give a status update: what is done, what is next, and what is blocked.",
        "Tell a story about a problem you solved recently."
    ]

    static func deliveryDrill(on date: Date = Date()) -> Drill {
        let day = Calendar.current.ordinality(of: .day, in: .era, for: date) ?? 0
        return .delivery(topic: deliveryTopics[day % deliveryTopics.count])
    }

    /// How many slips the Practice screen offers on its own, beyond the ones in today's session.
    static let practiceLimit = 8

    /// Every exercise that can be practised on its own: the repeated slips, the filler drill, then tricky words.
    static func practiceList(from items: [Sentence]) -> [Drill] {
        var list: [Drill] = patterns(from: items, limit: practiceLimit).map { .fix($0) }
        if let filler = fillerDrill(from: items) { list.append(filler) }
        list += PronunciationPlan.drills(from: items, limit: PronunciationPlan.practiceLimit)
        list += VocabPlan.drills(from: items, limit: VocabPlan.practiceLimit)
        return list
    }

    /// Which words of `target` were missed or changed in what was said. Indexes into `target` split on spaces.
    /// Used to point at exactly what to fix, instead of only saying "close".
    static func missedWords(heard: String, target: String) -> Set<Int> {
        let shown = target.split(whereSeparator: \.isWhitespace).map(String.init)
        func norm(_ word: String) -> String { word.lowercased().filter { $0.isLetter || $0.isNumber } }
        let wanted = shown.map(norm)
        let spoken = heard.split(whereSeparator: \.isWhitespace).map { norm(String($0)) }.filter { !$0.isEmpty }
        var table = Array(repeating: Array(repeating: 0, count: wanted.count + 1), count: spoken.count + 1)
        if !spoken.isEmpty, !wanted.isEmpty {
            for i in 1...spoken.count {
                for j in 1...wanted.count {
                    table[i][j] = spoken[i - 1] == wanted[j - 1] ? table[i - 1][j - 1] + 1 : max(table[i - 1][j], table[i][j - 1])
                }
            }
        }
        var matched = Set<Int>()
        var i = spoken.count, j = wanted.count
        while i > 0, j > 0 {
            if spoken[i - 1] == wanted[j - 1] { matched.insert(j - 1); i -= 1; j -= 1 }
            else if table[i - 1][j] >= table[i][j - 1] { i -= 1 }
            else { j -= 1 }
        }
        return Set(shown.indices.filter { !matched.contains($0) && !wanted[$0].isEmpty })
    }

    /// The most repeated slips, grouped so "Fewer or less" and "less people" count as one pattern.
    static func patterns(from items: [Sentence], limit: Int = patternLimit) -> [Pattern] {
        struct Group {
            var title: String
            var kind: Issue.Kind
            var sentences: Set<UUID> = []
            var examples: [Pattern.Example] = []
        }
        var groups: [String: Group] = [:]
        for sentence in items {
            for issue in sentence.issues ?? [] {
                let (key, title) = category(for: issue)
                var group = groups[key] ?? Group(title: title, kind: issue.kind)
                group.sentences.insert(sentence.id)
                let example = Pattern.Example(said: issue.said, better: issue.better, sentence: sentence.said)
                if !group.examples.contains(where: { $0.said.lowercased() == example.said.lowercased() }) {
                    group.examples.append(example)
                }
                groups[key] = group
            }
        }
        return groups
            .map { key, group in
                Pattern(id: key, title: group.title, kind: group.kind,
                        examples: Array(group.examples.prefix(3)), count: group.sentences.count)
            }
            .sorted { $0.count != $1.count ? $0.count > $1.count : $0.id < $1.id }
            .prefix(limit)
            .map { $0 }
    }

    /// The filler you use most across these sentences, if it is common enough to practise.
    static func fillerDrill(from items: [Sentence]) -> Drill? {
        var counts: [String: Int] = [:]
        var words = 0
        for sentence in items {
            words += sentence.words
            for filler in sentence.fillers { counts[filler, default: 0] += 1 }
        }
        guard words > 0,
              let top = counts.max(by: { $0.value != $1.value ? $0.value < $1.value : $0.key > $1.key }),
              top.value >= fillerMinimum else { return nil }
        return .filler(word: top.key, timesBefore: top.value, wordsBefore: words)
    }

    /// Maps a slip to a pattern key and a readable title. Unknown rules keep their own wording.
    static func category(for issue: Issue) -> (key: String, title: String) {
        let text = (issue.rule + " " + issue.said + " " + issue.better).lowercased()
        if text.contains("fewer") || text.contains("less ") || text.contains("less,") {
            return ("fewer-less", "Fewer or less")
        }
        if text.contains("article") || text.contains("a few") || issue.said.lowercased().contains("the today") {
            return ("articles", "Articles: a, an, the")
        }
        if text.contains("agreement") || text.contains("pronoun") {
            return ("agreement", "Subject and verb agreement")
        }
        if text.contains("tense") { return ("tense", "Past and present tense") }
        if text.contains("preposition") { return ("prepositions", "Prepositions") }
        if text.contains("adverb") || text.contains("word order") || text.contains("placing") {
            return ("word-order", "Word order")
        }
        let rule = issue.rule.trimmingCharacters(in: .whitespaces)
        let title = rule.isEmpty ? issue.kind.label : rule.prefix(1).uppercased() + rule.dropFirst()
        return (title.lowercased(), title)
    }

    /// Did the spoken attempt contain the corrected phrase? At least 80% of its words must appear in order,
    /// and the attempt can't be much longer than the phrase, so a whole other sentence doesn't count.
    static func matches(heard: String, target: String) -> Bool {
        let spoken = tokens(heard), wanted = tokens(target)
        guard !spoken.isEmpty, !wanted.isEmpty else { return false }
        let recall = Double(commonWords(spoken, wanted)) / Double(wanted.count)
        return recall >= 0.8 && spoken.count <= wanted.count + 6
    }

    /// Lowercase words with punctuation removed.
    static func tokens(_ text: String) -> [String] {
        let cleaned = text.lowercased()
            .replacingOccurrences(of: "\u{2019}", with: "'")
            .map { $0.isLetter || $0.isNumber ? String($0) : " " }
            .joined()
        return cleaned.split(separator: " ").map(String.init)
    }

    /// Length of the longest run of words that appear in both lists, in order.
    private static func commonWords(_ a: [String], _ b: [String]) -> Int {
        var table = Array(repeating: Array(repeating: 0, count: b.count + 1), count: a.count + 1)
        guard !a.isEmpty, !b.isEmpty else { return 0 }
        for i in 1...a.count {
            for j in 1...b.count {
                table[i][j] = a[i - 1] == b[j - 1] ? table[i - 1][j - 1] + 1 : max(table[i - 1][j], table[i][j - 1])
            }
        }
        return table[a.count][b.count]
    }
}

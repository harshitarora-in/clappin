import Foundation

/// The words and names Clappin should always spell the same way. Your name and the dictionary you add are
/// "personal". The built-in terms are only matched on exact spelling, so a near miss like "Clapping" is never
/// rewritten to "Clappin".
enum PersonalDictionary {
    static let builtIn = ["Clappin", "mic", "microphone", "Wi-Fi", "Slack"]

    /// Your name plus the words you added, without duplicates.
    static func personal(_ profile: Profile) -> [String] {
        unique([profile.name] + profile.dictionary)
    }

    /// Everything that should be passed to the speech recognizer and the cleanup prompt.
    static func all(_ profile: Profile) -> [String] {
        unique(personal(profile) + builtIn)
    }

    /// Fixes spelling in `text`:
    /// - a word within one letter (two for words of 7+ letters) of a personal word becomes that word;
    /// - any word that matches a personal or built-in word, ignoring case, takes the dictionary capitals.
    /// Words of four letters or fewer are never changed by the near-miss rule, so "the" can't become a name.
    static func correct(_ text: String, personal: [String]) -> String {
        guard !personal.isEmpty else { return applyCase(text, exact: builtIn) }
        return applyCase(text, exact: personal + builtIn, fuzzy: personal)
    }

    private static func applyCase(_ text: String, exact: [String], fuzzy: [String] = []) -> String {
        var result = ""
        var word = ""
        func flush() {
            guard !word.isEmpty else { return }
            result += fix(word, exact: exact, fuzzy: fuzzy)
            word = ""
        }
        for ch in text {
            if ch.isLetter || ch == "'" || ch == "-" {
                word.append(ch)
            } else {
                flush()
                result.append(ch)
            }
        }
        flush()
        return result
    }

    private static func fix(_ word: String, exact: [String], fuzzy: [String]) -> String {
        let lower = word.lowercased()
        // Exact match, ignoring case. Only apply it when the dictionary spelling has a capital letter,
        // so an ordinary word like "mic" isn't capitalised in the middle of a sentence.
        if let match = exact.first(where: { $0.lowercased() == lower }), match.contains(where: \.isUppercase) {
            return match
        }
        guard word.count >= 5 else { return word }
        var best: (String, Int)?
        for target in fuzzy where abs(target.count - word.count) <= 2 {
            let allowed = target.count >= 7 ? 2 : 1
            let distance = levenshtein(lower, target.lowercased())
            if distance <= allowed, distance < (best?.1 ?? Int.max) { best = (target, distance) }
        }
        return best?.0 ?? word
    }

    private static func unique(_ words: [String]) -> [String] {
        var seen = Set<String>()
        var out: [String] = []
        for raw in words {
            let word = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !word.isEmpty, seen.insert(word.lowercased()).inserted else { continue }
            out.append(word)
        }
        return out
    }

    private static func levenshtein(_ a: String, _ b: String) -> Int {
        let x = Array(a), y = Array(b)
        if x.isEmpty { return y.count }
        if y.isEmpty { return x.count }
        var previous = Array(0...y.count)
        for i in 1...x.count {
            var current = [i] + Array(repeating: 0, count: y.count)
            for j in 1...y.count {
                let cost = x[i - 1] == y[j - 1] ? 0 : 1
                current[j] = min(previous[j] + 1, current[j - 1] + 1, previous[j - 1] + cost)
            }
            previous = current
        }
        return previous[y.count]
    }
}

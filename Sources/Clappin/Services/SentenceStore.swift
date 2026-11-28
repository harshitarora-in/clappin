import Foundation

/// One slip found in a sentence: what was said, the better way, and the pattern it belongs to. This is what training is built from.
struct Issue: Codable, Identifiable, Equatable {
    enum Kind: String, Codable {
        case grammar, wording
        var label: String { self == .grammar ? "Grammar" : "Wording" }
    }
    var id = UUID()
    var kind: Kind
    var said: String
    var better: String
    var rule: String

    private enum CodingKeys: String, CodingKey { case id, kind, said, better, rule }
    init(kind: Kind, said: String, better: String, rule: String) {
        self.kind = kind; self.said = said; self.better = better; self.rule = rule
    }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = (try? c.decode(UUID.self, forKey: .id)) ?? UUID()
        kind = (try? c.decode(Kind.self, forKey: .kind)) ?? .grammar
        said = try c.decode(String.self, forKey: .said)
        better = try c.decode(String.self, forKey: .better)
        rule = (try? c.decode(String.self, forKey: .rule)) ?? ""
    }
}

/// One thing you said while holding the shortcut. Text only: the audio was never written to disk.
struct Sentence: Codable, Identifiable, Equatable {
    let id: UUID
    let at: Date
    let said: String
    /// How long the shortcut was held, in seconds. Nil for entries saved before timing existed.
    var seconds: Double?
    var cleaned: String?
    var fillers: [String]
    var cleanError: String?
    /// Developer testing: which engine cleaned this sentence, and the seconds from letting go of the key to the text being ready.
    var engine: String?
    var latency: Double?
    /// Step timings and any fallback, from the two-step engines.
    var detail: String?
    /// Grammar and wording slips found after the sentence was typed. Nil until checked.
    var issues: [Issue]?
    /// True for entries added from a demo transcript, so they can be removed without touching real dictation.
    var demo: Bool?
    /// Words the on-device recogniser was unsure of while you dictated this. A hint for pronunciation practice.
    var unclear: [String]?
    /// Pace, pauses and pitch of this recording. Worked out on this Mac. Only kept for holds long enough to measure.
    var delivery: DeliveryStats?

    var words: Int { said.split(whereSeparator: \.isWhitespace).count }
}

/// Filler detection on the Mac, with no network. English fillers only, so Hindi words are never flagged.
enum Fillers {
    private static let patterns: [NSRegularExpression] = [
        #"\bum+\b"#, #"\buh+\b"#, #"\bbasically\b"#, #"\bactually\b"#, #"\bmaybe\b"#,
        #"\byou know\b"#, #"\bi mean\b"#, #"\bkind of\b"#, #"\bsort of\b"#,
        #"\blike(?=,)"#                      // "like," as a filler; a plain "like" is usually a verb
    ].compactMap { try? NSRegularExpression(pattern: $0, options: [.caseInsensitive]) }

    static func found(in text: String) -> [String] {
        let range = NSRange(text.startIndex..., in: text)
        var out: [String] = []
        for re in patterns {
            for m in re.matches(in: text, range: range) {
                if let r = Range(m.range, in: text) { out.append(String(text[r]).lowercased()) }
            }
        }
        return out
    }
}

/// Numbers for one day, worked out from the saved sentences. Nothing here is estimated.
struct DayStats {
    let sentences: Int
    let words: Int
    let seconds: Double
    let fillerCounts: [(word: String, count: Int)]

    var minutes: Double { seconds / 60 }
    /// Time spoken as m:ss, so short tests don't round down to zero.
    var clock: String {
        let total = Int(seconds.rounded())
        return String(format: "%d:%02d", total / 60, total % 60)
    }
    var pace: Int? { seconds >= 5 ? Int((Double(words) / minutes).rounded()) : nil }
    var fillerTotal: Int { fillerCounts.reduce(0) { $0 + $1.count } }

    init(_ items: [Sentence]) {
        sentences = items.count
        words = items.reduce(0) { $0 + $1.words }
        seconds = items.reduce(0) { $0 + ($1.seconds ?? 0) }
        var tally: [String: Int] = [:]
        for s in items { for f in s.fillers { tally[f, default: 0] += 1 } }
        fillerCounts = tally.map { (word: $0.key, count: $0.value) }.sorted { $0.count > $1.count || ($0.count == $1.count && $0.word < $1.word) }
    }
}

/// Days in a row with at least one saved sentence. It stays alive through today until the day ends.
struct Streak {
    let current: Int
    let best: Int
    /// Something was said today, so today already counts.
    let today: Bool

    init(_ items: [Sentence], now: Date = Date(), calendar: Calendar = .current) {
        let days = Set(items.map { calendar.startOfDay(for: $0.at) })
        let start = calendar.startOfDay(for: now)
        today = days.contains(start)

        var cursor = today ? start : (calendar.date(byAdding: .day, value: -1, to: start) ?? start)
        var run = 0
        while days.contains(cursor) {
            run += 1
            guard let earlier = calendar.date(byAdding: .day, value: -1, to: cursor) else { break }
            cursor = earlier
        }
        current = run

        var longest = 0, streak = 0
        var previous: Date?
        for day in days.sorted() {
            if let previous, calendar.date(byAdding: .day, value: 1, to: previous) == day { streak += 1 } else { streak = 1 }
            previous = day
            longest = max(longest, streak)
        }
        best = longest
    }

    /// One line for the Today card.
    var line: String {
        if current == 0 { return "Say something today to start a streak." }
        let base = "\(current)-day streak. " + (today ? "Today counts." : "Speak today to keep it.")
        return best > current ? base + " Best: \(best)." : base
    }
}

/// A stretch of speech with its filler count, for comparing how you talk over time.
struct FillerWindow: Equatable {
    let words: Int
    let fillers: Int
    var per100: Double { words == 0 ? 0 : Double(fillers) / Double(words) * 100 }
}

/// Keeps every sentence in Application Support as JSON. Nothing is sent anywhere by this store.
@MainActor
final class SentenceStore: ObservableObject {
    @Published private(set) var items: [Sentence] = []
    private let persist: Bool

    private let url: URL = {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Clappin", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("sentences.json")
    }()

    init() {
        persist = true
        if let data = try? Data(contentsOf: url), let saved = try? JSONDecoder().decode([Sentence].self, from: data) {
            items = saved
        }
    }

    /// For snapshots and previews only: shows the given items and never writes to disk.
    init(preview: [Sentence]) {
        persist = false
        items = preview
    }

    var today: [Sentence] { items.filter { Calendar.current.isDateInToday($0.at) } }

    @discardableResult
    func add(said: String, seconds: Double?) -> UUID {
        let s = Sentence(id: UUID(), at: Date(), said: said, seconds: seconds, cleaned: nil,
                         fillers: Fillers.found(in: said), cleanError: nil)
        items.insert(s, at: 0)
        save()
        return s.id
    }

    func setCleaned(_ id: UUID, _ text: String) {
        guard let i = items.firstIndex(where: { $0.id == id }) else { return }
        items[i].cleaned = text
        items[i].cleanError = nil
        save()
    }

    func setIssues(_ id: UUID, _ issues: [Issue]) {
        guard let i = items.firstIndex(where: { $0.id == id }) else { return }
        items[i].issues = issues
        save()
    }

    func setUnclear(_ id: UUID, _ words: [String]) {
        guard !words.isEmpty, let i = items.firstIndex(where: { $0.id == id }) else { return }
        items[i].unclear = words
        save()
    }

    func setDelivery(_ id: UUID, _ stats: DeliveryStats) {
        guard let i = items.firstIndex(where: { $0.id == id }) else { return }
        items[i].delivery = stats.compact
        save()
    }

    func setRun(_ id: UUID, engine: String, latency: Double, detail: String = "") {
        guard let i = items.firstIndex(where: { $0.id == id }) else { return }
        items[i].engine = engine
        items[i].latency = latency
        items[i].detail = detail.isEmpty ? nil : detail
        save()
    }

    func setError(_ id: UUID, _ message: String) {
        guard let i = items.firstIndex(where: { $0.id == id }) else { return }
        items[i].cleanError = message
        save()
    }

    var latest: Sentence? { items.first }

    // MARK: Demo transcripts (developer testing)

    var demoItems: [Sentence] { items.filter { $0.demo == true } }

    /// Adds transcript entries as if they had been dictated just now, in reading order (the last one is the newest).
    /// Returns what was added, so the caller can clean and check each one.
    @discardableResult
    func importDemo(_ entries: [String]) -> [(id: UUID, said: String)] {
        let now = Date()
        var added: [Sentence] = []
        for (index, text) in entries.enumerated() {
            let age = Double(entries.count - index) * 5
            added.append(Sentence(id: UUID(), at: now.addingTimeInterval(-age), said: text,
                                  seconds: DemoTranscript.seconds(for: text), cleaned: nil,
                                  fillers: Fillers.found(in: text), cleanError: nil, demo: true))
        }
        items.insert(contentsOf: added.reversed(), at: 0)
        save()
        return added.map { ($0.id, $0.said) }
    }

    /// Removes everything that came from a demo transcript. Real dictation stays.
    func removeDemo() {
        items.removeAll { $0.demo == true }
        save()
    }

    /// Deletes every saved sentence from this Mac.
    func clearAll() {
        items = []
        save()
    }

    /// Words spoken across every saved day. Drives the session unlock.
    var totalWords: Int { items.reduce(0) { $0 + $1.words } }
    /// Defaults for someone who hasn't said how much they talk. Real limits come from `Profile.unlockWords`.
    nonisolated static let unlockWords = 1000
    nonisolated static let minimumSessionWords = 300
    /// Words spoken today.
    var todayWords: Int { today.reduce(0) { $0 + $1.words } }

    /// Words and filler count over a stretch of sentences, in the order given.
    static func window(_ sentences: [Sentence], words target: Int) -> FillerWindow {
        var words = 0, fillers = 0
        for s in sentences {
            guard words < target else { break }
            words += s.words
            fillers += s.fillers.count
        }
        return FillerWindow(words: words, fillers: fillers)
    }

    private func save() {
        guard persist else { return }
        if let data = try? JSONEncoder().encode(items) { try? data.write(to: url, options: .atomic) }
    }
}

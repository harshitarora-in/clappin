import Foundation

/// One thing you said while holding the shortcut. Text only: the audio was never written to disk.
struct Sentence: Codable, Identifiable, Equatable {
    let id: UUID
    let at: Date
    let said: String
    var cleaned: String?
    var fillers: [String]
    var cleanError: String?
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

/// Keeps every sentence in Application Support as JSON. Nothing is sent anywhere by this store.
@MainActor
final class SentenceStore: ObservableObject {
    @Published private(set) var items: [Sentence] = []

    private let url: URL = {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Clappin", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("sentences.json")
    }()

    init() {
        if let data = try? Data(contentsOf: url), let saved = try? JSONDecoder().decode([Sentence].self, from: data) {
            items = saved
        }
    }

    @discardableResult
    func add(said: String) -> UUID {
        let s = Sentence(id: UUID(), at: Date(), said: said, cleaned: nil, fillers: Fillers.found(in: said), cleanError: nil)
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

    func setError(_ id: UUID, _ message: String) {
        guard let i = items.firstIndex(where: { $0.id == id }) else { return }
        items[i].cleanError = message
        save()
    }

    var latest: Sentence? { items.first }

    private func save() {
        if let data = try? JSONEncoder().encode(items) { try? data.write(to: url, options: .atomic) }
    }
}

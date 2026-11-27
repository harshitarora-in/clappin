import Foundation
import Security

/// Stores one secret per account in the macOS Keychain. The OpenRouter key never goes in UserDefaults or the repo.
enum Keychain {
    private static let service = "in.harshitarora.clappin"

    static func get(_ account: String) -> String? {
        var query = base(account)
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var out: AnyObject?
        guard SecItemCopyMatching(query as CFDictionary, &out) == errSecSuccess, let data = out as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    @discardableResult
    static func set(_ value: String, account: String) -> Bool {
        delete(account)
        var query = base(account)
        query[kSecValueData as String] = Data(value.utf8)
        return SecItemAdd(query as CFDictionary, nil) == errSecSuccess
    }

    static func delete(_ account: String) {
        SecItemDelete(base(account) as CFDictionary)
    }

    private static func base(_ account: String) -> [String: Any] {
        [kSecClass as String: kSecClassGenericPassword,
         kSecAttrService as String: service,
         kSecAttrAccount as String: account]
    }
}

enum AIError: LocalizedError {
    case noKey
    case server(String)
    case badReply

    var errorDescription: String? {
        switch self {
        case .noKey: "Add your OpenRouter key first."
        case .server(let m): m
        case .badReply: "OpenRouter sent a reply Clappin couldn't read."
        }
    }
}

/// Talks to OpenRouter, so any model can be tried by changing one string. Only text is ever sent, never audio.
@MainActor
final class AIService: ObservableObject {
    enum TestState: Equatable {
        case idle, running
        case ok(String)
        case failed(String)
    }

    /// A few good starting points. Any OpenRouter model slug works, so the field stays editable.
    static let presets: [(label: String, slug: String)] = [
        ("GPT-4o mini", "openai/gpt-4o-mini"),
        ("Claude Haiku", "anthropic/claude-3.5-haiku"),
        ("Gemini Flash", "google/gemini-2.0-flash-001"),
        ("Llama 3.3 70B", "meta-llama/llama-3.3-70b-instruct")
    ]

    private static let keyAccount = "openrouter-api-key"
    private static let modelDefaultsKey = "clappin.ai.model"

    @Published var model: String {
        didSet { UserDefaults.standard.set(model.trimmingCharacters(in: .whitespaces), forKey: Self.modelDefaultsKey) }
    }
    @Published private(set) var hasKey: Bool
    @Published var test: TestState = .idle

    init() {
        model = UserDefaults.standard.string(forKey: Self.modelDefaultsKey) ?? Self.presets[0].slug
        hasKey = Keychain.get(Self.keyAccount) != nil
    }

    func saveKey(_ key: String) {
        let k = key.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !k.isEmpty else { return }
        hasKey = Keychain.set(k, account: Self.keyAccount)
        test = .idle
    }

    func removeKey() {
        Keychain.delete(Self.keyAccount)
        hasKey = false
        test = .idle
    }

    /// One chat completion. Returns the model's text.
    func complete(system: String, user: String, maxTokens: Int = 300) async throws -> String {
        guard let key = Keychain.get(Self.keyAccount) else { throw AIError.noKey }
        var request = URLRequest(url: URL(string: "https://openrouter.ai/api/v1/chat/completions")!)
        request.httpMethod = "POST"
        request.timeoutInterval = 30
        request.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("https://github.com/harshitarora-in/clappin", forHTTPHeaderField: "HTTP-Referer")
        request.setValue("Clappin", forHTTPHeaderField: "X-Title")
        let body: [String: Any] = [
            "model": model.trimmingCharacters(in: .whitespaces),
            "max_tokens": maxTokens,
            "temperature": 0.3,
            "messages": [
                ["role": "system", "content": system],
                ["role": "user", "content": user]
            ]
        ]
        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, response) = try await URLSession.shared.data(for: request)
        let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
        if let error = json?["error"] as? [String: Any], let message = error["message"] as? String {
            throw AIError.server(message)
        }
        if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
            throw AIError.server("OpenRouter answered with status \(http.statusCode).")
        }
        guard let choices = json?["choices"] as? [[String: Any]],
              let message = choices.first?["message"] as? [String: Any],
              let text = message["content"] as? String else { throw AIError.badReply }
        return text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Cleans one spoken sentence. Same job as card 2 of the welcome tour.
    func cleanUp(_ spoken: String) async throws -> String {
        try await complete(
            system: """
            You tidy spoken sentences. Remove filler words and fix small grammar slips. Keep the meaning and the speaker's voice. \
            Never translate, and never change Hindi words inside an English sentence. Reply with only the cleaned sentence.
            """,
            user: spoken)
    }

    func runTest() async {
        test = .running
        do {
            let out = try await cleanUp("So basically, can you maybe write an email to Priya like, about the deck")
            test = .ok(out)
        } catch {
            test = .failed(error.localizedDescription)
        }
    }
}

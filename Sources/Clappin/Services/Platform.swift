import Foundation

/// Clappin's online helper at api.clappin.app. It holds the paid keys (Microsoft Azure for the sound-by-sound check,
/// OpenRouter for tidying a sentence), so nobody who downloads the app needs a key of their own.
///
/// What it is sent:
///   - the sound check gets one short practice recording and the text it should be, and gives back scores;
///   - the tidy-up gets the text of one sentence (never a recording) and gives back a cleaner version.
/// Neither is stored by Clappin. The user can switch both off with "Online help" in Settings.
///
/// The service has its own daily limits that every user shares. The caps here are a second, per-Mac limit, so one
/// Mac can't use up everyone's share.
@MainActor
enum Platform {
    static let defaultAddress = "https://api.clappin.app"

    /// What one Mac may ask of the service each day.
    enum Kind: String {
        case assess, cleanup
        var dailyCap: Int { self == .assess ? 150 : 100 }
    }

    /// The platform said no, or couldn't be reached. `message` is plain words for the person using the app.
    struct Failure: LocalizedError, Equatable {
        let code: String
        let message: String
        var errorDescription: String? { message }
    }

    /// Developer builds can point at another address, and send an access token (made on the admin page).
    static var address: URL {
        URL(string: AIService.devEnvValue("CLAPPIN_API") ?? defaultAddress) ?? URL(string: defaultAddress)!
    }
    private static var token: String? { AIService.devEnvValue("CLAPPIN_API_TOKEN") }

    // MARK: Per-Mac daily caps

    private static func counterKey(_ kind: Kind, _ now: Date) -> String {
        let day = now.formatted(.iso8601.year().month().day())
        return "clappin.online.\(kind.rawValue).\(day)"
    }

    /// Counts one call, unless this Mac has used up its share for today.
    static func allow(_ kind: Kind, now: Date = .now, defaults: UserDefaults = .standard) -> Bool {
        let key = counterKey(kind, now)
        let used = defaults.integer(forKey: key)
        guard used < kind.dailyCap else { return false }
        defaults.set(used + 1, forKey: key)
        return true
    }

    // MARK: Requests

    private static func request(_ path: String, query: [URLQueryItem] = [], contentType: String, body: Data, timeout: TimeInterval) -> URLRequest {
        var parts = URLComponents(url: address.appendingPathComponent(path), resolvingAgainstBaseURL: false)!
        if !query.isEmpty { parts.queryItems = query }
        var request = URLRequest(url: parts.url!)
        request.httpMethod = "POST"
        request.timeoutInterval = timeout
        request.setValue(contentType, forHTTPHeaderField: "Content-Type")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        if let token { request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization") }
        request.httpBody = body
        return request
    }

    /// The code and wording a refusal came with, read from `{"error": "...", "message": "..."}`.
    static func refusal(_ data: Data, status: Int) -> Failure {
        let root = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
        let code = root?["error"] as? String ?? "http_\(status)"
        return Failure(code: code, message: friendly(code, fallback: root?["message"] as? String))
    }

    /// Plain wording for the refusals people can run into.
    static func friendly(_ code: String, fallback: String? = nil) -> String {
        switch code {
        case "paused", "not_configured": return "Online help is paused for now."
        case "daily_total", "token_hourly", "quota": return "Today's shared online limit is used up. It resets tomorrow."
        case "device_limit": return "This Mac has used its online help for today."
        case "bad_text": return "That is too long to tidy online."
        case "unreachable", "offline": return "Couldn't reach Clappin online."
        default: return fallback ?? "Online help isn't available right now."
        }
    }

    /// Scores a practice recording (16 kHz mono WAV) against the text it should be.
    static func assess(_ wav: URL, reference: String) async throws -> AzureSpeech.Result {
        // The service takes at most 200 characters of reference text.
        guard reference.count <= 200 else { throw AzureSpeech.Failure.platform("bad_reference") }
        guard allow(.assess) else { throw AzureSpeech.Failure.platform("device_limit") }
        let audio = try Data(contentsOf: wav)
        let req = request("v1/assess", query: [URLQueryItem(name: "reference", value: reference)],
                          contentType: "audio/wav", body: audio, timeout: 20)
        let (body, response) = try await URLSession.shared.data(for: req)
        guard let http = response as? HTTPURLResponse else { throw AzureSpeech.Failure.badResponse }
        // Success, and "nothing heard", both come back as JSON. `parsePlatform` tells them apart.
        if http.statusCode == 200 { return try AzureSpeech.parsePlatform(body) }
        throw AzureSpeech.Failure.platform(refusal(body, status: http.statusCode).code)
    }

    /// A cleaner way to say a sentence. Sends text only.
    static func cleanUp(_ text: String, timeout: TimeInterval = 15) async throws -> String {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return "" }
        guard trimmed.count <= 1000 else { throw Failure(code: "bad_text", message: friendly("bad_text")) }
        guard allow(.cleanup) else { throw Failure(code: "device_limit", message: friendly("device_limit")) }
        let body = try JSONSerialization.data(withJSONObject: ["text": trimmed])
        let req = request("v1/cleanup", contentType: "application/json", body: body, timeout: timeout)
        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await URLSession.shared.data(for: req)
        } catch {
            throw Failure(code: "unreachable", message: friendly("unreachable"))
        }
        guard let http = response as? HTTPURLResponse else { throw Failure(code: "bad_response", message: friendly("")) }
        guard http.statusCode == 200 else { throw refusal(data, status: http.statusCode) }
        guard let text = ((try? JSONSerialization.jsonObject(with: data)) as? [String: Any])?["text"] as? String else {
            throw Failure(code: "bad_response", message: friendly(""))
        }
        return text.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

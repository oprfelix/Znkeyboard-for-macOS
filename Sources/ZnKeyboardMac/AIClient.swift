import Foundation

/// Translate a piece of text, to send (in a text box) or to read.
enum RewriteMode {
    /// Into the target language, polished to send and sounding as the style says; replaces the selection.
    case translate(TranslateLanguage, TranslateStyle)
    /// A faithful translation to read, not a rewrite to send: of text selected while reading, or of a screenshot.
    case read(TranslateLanguage, screenshot: Bool)
}

enum RewriteError: LocalizedError {
    case missingKey
    case missingModel
    case badEndpoint
    case tooLong
    case noChange
    case http(Int, String)
    case badResponse

    var errorDescription: String? {
        switch self {
        case .missingKey: L.needKey
        case .missingModel: L.needModel
        case .badEndpoint: L.badEndpoint
        case .tooLong: L.tooLong
        case .noChange: L.noChange
        case .http(429, _): L.rateLimited
        case .http(let code, _) where Self.isBusy(code): L.providerBusy(code)
        case .http(_, let body) where Self.isRegionRefusal(body): L.regionUnsupported
        case .http(let code, let body) where Self.isKeyRefusal(code, body): L.keyRejected
        case .http(402, _): L.outOfCredit
        case .http(let code, let body) where [400, 404, 422].contains(code): L.badRequest(code, Self.reason(body))
        case .http(let code, let body): L.requestFailed(code, body)
        case .badResponse: L.badResponse
        }
    }

    /// Too many requests, or the server failing or overloaded (DeepSeek's 503 "Service is too busy"): worth trying again.
    static func isBusy(_ code: Int) -> Bool { code == 429 || code >= 500 }

    /// Google answers a wrong key with 400, not 401.
    static func isKeyRefusal(_ code: Int, _ body: String) -> Bool {
        code == 401 || code == 403 || code == 400 && (body.lowercased().contains("api key") || body.contains("API_KEY_INVALID"))
    }

    /// Google's "User location is not supported for the API use."
    static func isRegionRefusal(_ body: String) -> Bool { body.lowercased().contains("location is not supported") }

    /// The server's own words from an OpenAI-style error body (`{"error": {"message": …}}`), shortened.
    /// Google wraps the same object in a list.
    static func reason(_ body: String) -> String {
        let root = try? JSONSerialization.jsonObject(with: Data(body.utf8))
        guard let json = root as? [String: Any] ?? (root as? [[String: Any]])?.first else { return "" }
        let error = json["error"]
        let message = (error as? [String: Any])?["message"] as? String ?? error as? String ?? json["message"] as? String ?? ""
        let trimmed = message.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.count > 160 ? String(trimmed.prefix(160)) + "…" : trimmed
    }
}

/// Talks to Gemini's OpenAI-compatible endpoint or any other OpenAI-compatible server, with the
/// same prompts and JSON contract as ZnKeyboard for Android.
struct AIClient {
    static let geminiBaseURL = URL(string: "https://generativelanguage.googleapis.com/v1beta/openai")!
    static let maxSourceCharacters = 5_000

    let provider: Provider
    let baseURL: URL
    let apiKey: String
    let model: String

    /// [baseURL] is used for every provider but Gemini; it must be HTTPS.
    init(provider: Provider, baseURL: String, apiKey: String, model: String) throws {
        self.provider = provider
        self.apiKey = apiKey
        self.model = model
        if provider == .gemini {
            self.baseURL = Self.geminiBaseURL
        } else {
            let trimmed = baseURL.trimmingCharacters(in: .whitespaces).trimmingCharacters(in: CharacterSet(charactersIn: "/"))
            guard let url = URL(string: trimmed), url.scheme == "https", url.host != nil else { throw RewriteError.badEndpoint }
            self.baseURL = url
        }
    }

    func rewrite(_ text: String, mode: RewriteMode) async throws -> String {
        guard !apiKey.isEmpty else { throw RewriteError.missingKey }
        guard !model.isEmpty else { throw RewriteError.missingModel }
        guard text.count <= Self.maxSourceCharacters else { throw RewriteError.tooLong }
        // Some servers (DeepSeek, older OpenAI-compatible ones) only take plain JSON mode. One that has
        // said so isn't asked again, which would cost a wasted request on every translation.
        let server = "\(baseURL.absoluteString) \(model)"
        guard !Preferences.plainJSONServers.contains(server) else {
            return try await withRetries { try await request(text, mode: mode, strictSchema: false) }
        }
        do {
            return try await withRetries { try await request(text, mode: mode, strictSchema: true) }
        } catch RewriteError.http(let code, let body) where [400, 404, 422].contains(code) && Self.mentionsSchema(body) {
            let result = try await withRetries { try await request(text, mode: mode, strictSchema: false) }
            // Only once plain mode has worked, so an unrelated refusal isn't remembered.
            Preferences.plainJSONServers.append(server)
            return result
        }
    }

    /// Seconds to wait before each further try when the provider is busy; two more tries in all.
    private static let retryDelays: [UInt64] = [1, 3]

    /// Runs [attempt], trying again after a short wait when the provider answers busy (429, 5xx):
    /// those pass within seconds, so the user rarely sees them. Anything else fails at once.
    private func withRetries(_ attempt: () async throws -> String) async throws -> String {
        for delay in Self.retryDelays {
            do {
                return try await attempt()
            } catch RewriteError.http(let code, _) where RewriteError.isBusy(code) {
                CaretLog.note("\(provider.rawValue) \(model): HTTP \(code), trying again in \(delay) s")
                try await Task.sleep(nanoseconds: delay * 1_000_000_000)
            }
        }
        return try await attempt()
    }

    private func request(_ text: String, mode: RewriteMode, strictSchema: Bool) async throws -> String {
        let format: [String: Any] = strictSchema ? [
            "type": "json_schema",
            "json_schema": [
                "name": "znkeyboard_rewrite_response",
                "strict": true,
                "schema": [
                    "type": "object",
                    "additionalProperties": false,
                    "properties": [
                        "text": [
                            "type": "string",
                            "description": "The final rewritten text only, without labels, explanations, or prefaces.",
                        ],
                    ],
                    "required": ["text"],
                ],
            ],
        ] : ["type": "json_object"]
        var body: [String: Any] = [
            "model": model,
            "messages": [
                ["role": "system", "content": Prompts.system(for: mode)],
                ["role": "user", "content": text],
            ],
            "temperature": 0.4,
            "max_tokens": Self.maxTokens(for: text),
            "response_format": format,
        ]
        // Helium thinks hard unless told otherwise: slower, dearer, and it can use up max_tokens.
        if model == Preferences.heliumModel { body["reasoning_effort"] = "minimal" }

        var request = URLRequest(url: baseURL.appendingPathComponent("chat/completions"))
        request.httpMethod = "POST"
        // The answer comes in one piece, so a long text gets longer; a short one shouldn't keep the
        // user waiting on a dead connection. Same as on iOS.
        request.timeoutInterval = min(90, 30 + Double(text.count) / 20)
        request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, response) = try await URLSession.shared.data(for: request)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard (200..<300).contains(status) else {
            throw RewriteError.http(status, String(decoding: data.prefix(4000), as: UTF8.self))
        }

        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let choice = (json["choices"] as? [[String: Any]])?.first else { throw RewriteError.badResponse }
        // A cut-off answer is half a JSON object; say why instead of reporting a parse error.
        if choice["finish_reason"] as? String == "length" { throw RewriteError.tooLong }
        guard let payload = Self.payload((choice["message"] as? [String: Any])?["content"]),
              let result = (payload["text"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines),
              !result.isEmpty else { throw RewriteError.badResponse }
        // Text already in the reading language comes back as is, which is fine for reading.
        if case .read = mode {} else if result == text.trimmingCharacters(in: .whitespacesAndNewlines) { throw RewriteError.noChange }
        return result
    }

    private static func mentionsSchema(_ body: String) -> Bool {
        let lower = body.lowercased()
        return ["response_format", "json_schema", "schema"].contains { lower.contains($0) }
    }

    /// The models the server lists; also how a key is checked. Only a custom server's list is offered.
    func models() async throws -> [String] {
        guard !apiKey.isEmpty else { throw RewriteError.missingKey }
        var request = URLRequest(url: baseURL.appendingPathComponent("models"))
        request.timeoutInterval = 15
        request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        let (data, response) = try await URLSession.shared.data(for: request)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard (200..<300).contains(status) else {
            throw RewriteError.http(status, String(decoding: data.prefix(4000), as: UTF8.self))
        }
        let json = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        let ids = (json?["data"] as? [[String: Any]])?.compactMap { $0["id"] as? String } ?? []
        return Array(Set(ids.map { $0.replacingOccurrences(of: "models/", with: "") })).sorted()
    }

    /// A CJK character can cost a whole token while Latin text packs about three characters per
    /// token; translation can lengthen text, hence the margin. Same budget as on Android.
    static func maxTokens(for text: String) -> Int {
        let cjk = text.unicodeScalars.filter { $0.value >= 0x2E80 }.count
        let estimate = cjk + (text.unicodeScalars.count - cjk) / 3
        return min(max(estimate * 3 / 2 + 200, 2_000), 8_000)
    }

    /// The answer's JSON object. Servers send it as text, as a list of parts, or already decoded.
    static func payload(_ content: Any?) -> [String: Any]? {
        if let object = content as? [String: Any] { return object }
        let text = content as? String ?? (content as? [Any])?.map { part in
            part as? String ?? (part as? [String: Any])?["text"] as? String ?? ""
        }.joined()
        guard let text else { return nil }
        return try? JSONSerialization.jsonObject(with: Data(stripFences(stripThinking(text)).utf8)) as? [String: Any]
    }

    /// Reasoning models on some servers put their thinking before the answer. Only there: the same
    /// tags inside the answer belong to the user's text.
    private static func stripThinking(_ content: String) -> String {
        content.replacingOccurrences(of: #"(?is)^\s*(<(think|reasoning)>.*?</\2>\s*)+"#, with: "", options: .regularExpression)
    }

    /// Some models wrap JSON in ``` fences despite the schema.
    private static func stripFences(_ content: String) -> String {
        var text = content.trimmingCharacters(in: .whitespacesAndNewlines)
        if text.hasPrefix("```") {
            text = String(text.drop { $0 != "\n" }.dropFirst())
            if text.hasSuffix("```") { text = String(text.dropLast(3)) }
        }
        return text
    }
}

/// System prompts shipped in the app bundle, copied from ZnKeyboard for Android.
enum Prompts {
    static func system(for mode: RewriteMode) -> String {
        if case .read(let language, _) = mode {
            return (load("read") ?? readFallback).replacingOccurrences(of: "{language}", with: language.name)
        }
        var parts = [load("rewrite_base") ?? fallback]
        if case .translate(let language, let style) = mode, let translate = load("translate") {
            // Last, so it overrides the language-matching rules above.
            parts.append(translate.replacingOccurrences(of: "{language}", with: language.name) + style.prompt)
        }
        return parts.joined(separator: "\n\n---\n\n")
    }

    private static func load(_ name: String) -> String? {
        guard let url = Bundle.main.url(forResource: name, withExtension: "md", subdirectory: "prompts") else { return nil }
        return try? String(contentsOf: url, encoding: .utf8).trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static let readFallback = """
        Translate the user's text faithfully into {language}, keeping its meaning, facts and line breaks. \
        Return a valid JSON object with exactly one field, `text`, containing only the translation.
        """

    private static let fallback = """
        Rewrite the user's text clearly while preserving its meaning and tone. \
        Return a valid JSON object with exactly one field, `text`, containing only the rewritten text.
        """
}

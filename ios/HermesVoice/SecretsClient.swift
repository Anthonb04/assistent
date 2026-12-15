import Foundation

/// Client for infra/hermes-secrets.py on the VM (same host as Hermes, port 8643).
/// Write-only: it can list which names are set, but never read values back.
struct SecretsClient {
    var serverURL: String
    var apiKey: String
    var port = 8643

    struct SaveResult: Decodable { let ok: Bool; let gateway: String? }
    private struct Names: Decodable { let names: [String] }
    private struct ErrorBody: Decodable { let error: String }

    func list() async throws -> [String] {
        let (data, response) = try await URLSession.shared.data(for: request("secrets", method: "GET"))
        try check(response, data)
        return try JSONDecoder().decode(Names.self, from: data).names
    }

    func set(_ name: String, value: String) async throws -> SaveResult {
        var req = try request("secrets/\(name)", method: "PUT")
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.httpBody = try JSONEncoder().encode(["value": value])
        let (data, response) = try await URLSession.shared.data(for: req)
        try check(response, data)
        return try JSONDecoder().decode(SaveResult.self, from: data)
    }

    func delete(_ name: String) async throws -> SaveResult {
        let (data, response) = try await URLSession.shared.data(for: request("secrets/\(name)", method: "DELETE"))
        try check(response, data)
        return try JSONDecoder().decode(SaveResult.self, from: data)
    }

    private func request(_ path: String, method: String) throws -> URLRequest {
        guard var comps = URLComponents(string: serverURL) else { throw HermesError.badURL }
        comps.port = port
        comps.path = "/" + path
        guard let url = comps.url else { throw HermesError.badURL }
        var req = URLRequest(url: url)
        req.httpMethod = method
        req.timeoutInterval = 45
        req.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        return req
    }

    private func check(_ response: URLResponse, _ data: Data) throws {
        guard let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) else { return }
        if let body = try? JSONDecoder().decode(ErrorBody.self, from: data) {
            throw SecretsError.server(body.error)
        }
        throw HermesError.http(http.statusCode)
    }
}

enum SecretsError: LocalizedError {
    case server(String)
    var errorDescription: String? { if case .server(let m) = self { return m } else { return nil } }
}

/// Known integrations. Each maps to the environment variable names Hermes reads from ~/.hermes/.env.
struct Integration: Identifiable, Hashable {
    struct Field: Hashable { let name: String; let label: String; let secret: Bool; let hint: String }
    let id: String
    let title: String
    let icon: String
    let help: String
    let fields: [Field]

    static let all: [Integration] = [
        .init(id: "github", title: "GitHub", icon: "chevron.left.forwardslash.chevron.right",
              help: "Personal access token (fine-grained recommended). Used by git and the gh CLI.",
              fields: [.init(name: "GITHUB_TOKEN", label: "Token", secret: true, hint: "github_pat_…"),
                       .init(name: "GH_TOKEN", label: "Token for gh CLI (same value)", secret: true, hint: "github_pat_…")]),
        .init(id: "telegram", title: "Telegram", icon: "paperplane",
              help: "Bot token from @BotFather. Allowed users: your numeric ID from @userinfobot, comma-separated.",
              fields: [.init(name: "TELEGRAM_BOT_TOKEN", label: "Bot token", secret: true, hint: "123456:ABC…"),
                       .init(name: "TELEGRAM_ALLOWED_USERS", label: "Allowed user IDs", secret: false, hint: "123456789")]),
        .init(id: "discord", title: "Discord", icon: "bubble.left.and.bubble.right",
              help: "Bot token from the Discord developer portal (enable Message Content intent). Allowed users: your user ID.",
              fields: [.init(name: "DISCORD_BOT_TOKEN", label: "Bot token", secret: true, hint: "MTA…"),
                       .init(name: "DISCORD_ALLOWED_USERS", label: "Allowed user IDs", secret: false, hint: "1234567890")]),
        .init(id: "anthropic", title: "Anthropic (fallback LLM)", icon: "brain",
              help: "API key used if the Claude subscription is unavailable.",
              fields: [.init(name: "ANTHROPIC_API_KEY", label: "API key", secret: true, hint: "sk-ant-…")]),
        .init(id: "openrouter", title: "OpenRouter (fallback LLM)", icon: "arrow.triangle.branch",
              help: "API key for OpenRouter models.",
              fields: [.init(name: "OPENROUTER_API_KEY", label: "API key", secret: true, hint: "sk-or-…")]),
    ]

    static let knownNames: Set<String> = Set(all.flatMap { $0.fields.map(\.name) })
}

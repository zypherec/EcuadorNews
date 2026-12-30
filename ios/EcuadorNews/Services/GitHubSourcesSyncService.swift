import Foundation

enum SourceInputMode: String, CaseIterable, Identifiable {
    case auto = "Automático"
    case directRSS = "RSS directo"
    case domainGoogleNews = "Dominio web"

    var id: String { rawValue }
}

struct GitHubSourceConfigItem: Codable, Sendable {
    var id: String
    var name: String
    var url: String
    var type: String
    var region: String
    var priority: Int
    var enabled: Bool
    var feedScope: String?
    var defaultCategory: String?

    enum CodingKeys: String, CodingKey {
        case id
        case name
        case url
        case type
        case region
        case priority
        case enabled
        case feedScope = "feed_scope"
        case defaultCategory = "default_category"
    }
}

private struct GitHubSourcesFile: Codable {
    var sources: [GitHubSourceConfigItem]
}

private struct GitHubContentsResponse: Codable {
    let sha: String
    let content: String
}

enum GitHubSyncError: LocalizedError {
    case missingToken
    case invalidInput(String)
    case duplicateSource(String)
    case apiError(Int, String)

    var errorDescription: String? {
        switch self {
        case .missingToken:
            return "Configura primero tu token de GitHub para sincronizar fuentes con la nube."
        case .invalidInput(let msg):
            return msg
        case .duplicateSource(let name):
            return "Ya existe una fuente con el identificador '\(name)'."
        case .apiError(let code, let detail):
            return "GitHub respondió HTTP \(code): \(detail)"
        }
    }
}

actor GitHubSourcesSyncService {
    static let defaultRepo = "zypherec/EcuadorNews"
    private let configPath = "bot/config/sources.json"
    private let workflowFile = "update-news.yml"
    private let branch = "main"

    private let session: URLSession

    init() {
        let cfg = URLSessionConfiguration.ephemeral
        cfg.timeoutIntervalForRequest = 20
        cfg.requestCachePolicy = .reloadIgnoringLocalAndRemoteCacheData
        cfg.urlCache = nil
        self.session = URLSession(configuration: cfg)
    }

    /// Build a clean source entry from user input (domain like "extra.ec" or direct RSS URL).
    static func buildSourceItem(
        name: String,
        rawInput: String,
        region: String,
        mode: SourceInputMode,
        feedScope: String? = nil,
        defaultCategory: String? = nil
    ) throws -> GitHubSourceConfigItem {
        let cleanName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedInput = rawInput.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanRegion = region.trimmingCharacters(in: .whitespacesAndNewlines)

        guard !cleanName.isEmpty else {
            throw GitHubSyncError.invalidInput("Escribe el nombre del medio (ej. Diario Extra).")
        }
        guard !trimmedInput.isEmpty else {
            throw GitHubSyncError.invalidInput("Escribe un dominio (ej. extra.ec) o una URL RSS.")
        }

        let slug = makeSlug(from: cleanName)
        guard !slug.isEmpty else {
            throw GitHubSyncError.invalidInput("El nombre del medio no es válido.")
        }

        let lower = trimmedInput.lowercased()
        let looksLikeFeed = lower.contains("/feed")
            || lower.contains("/rss")
            || lower.contains(".xml")
            || lower.contains("outputtype=xml")
            || lower.contains("news.google.com/rss")

        let useDirectRSS: Bool
        switch mode {
        case .directRSS: useDirectRSS = true
        case .domainGoogleNews: useDirectRSS = false
        case .auto: useDirectRSS = looksLikeFeed
        }

        let finalURL: String
        let finalType: String

        if useDirectRSS {
            if lower.hasPrefix("http://") || lower.hasPrefix("https://") {
                finalURL = trimmedInput
            } else {
                finalURL = "https://\(trimmedInput)"
            }
            finalType = lower.contains("news.google.com") ? "google_news" : "rss"
        } else {
            let domain = extractDomain(from: trimmedInput)
            guard domain.contains(".") else {
                throw GitHubSyncError.invalidInput("Dominio inválido. Ejemplo: extra.ec o eldiario.ec")
            }
            let encodedDomain = domain.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? domain
            finalURL = "https://news.google.com/rss/search?q=site:\(encodedDomain)+when:3d&hl=es-419&gl=EC&ceid=EC:es-419"
            finalType = "google_news"
        }

        return GitHubSourceConfigItem(
            id: slug,
            name: cleanName,
            url: finalURL,
            type: finalType,
            region: cleanRegion.isEmpty ? "Nacional" : cleanRegion,
            priority: 8,
            enabled: true,
            feedScope: feedScope,
            defaultCategory: defaultCategory
        )
    }

    static func fromCurated(_ suggestion: CuratedFeedSuggestion) -> GitHubSourceConfigItem {
        GitHubSourceConfigItem(
            id: suggestion.id,
            name: suggestion.name,
            url: suggestion.url,
            type: suggestion.type,
            region: suggestion.region,
            priority: 8,
            enabled: true,
            feedScope: "niche",
            defaultCategory: suggestion.defaultCategory
        )
    }

    func addSource(
        _ item: GitHubSourceConfigItem,
        repo: String = defaultRepo,
        token: String
    ) async throws -> [GitHubSourceConfigItem] {
        try await mutateSourcesFile(
            repo: repo,
            token: token,
            commitMessage: "Add news source: \(item.name) (via EcuadorNews iOS)"
        ) { sources in
            if sources.contains(where: { $0.id == item.id || $0.url.caseInsensitiveCompare(item.url) == .orderedSame }) {
                throw GitHubSyncError.duplicateSource(item.name)
            }
            // Insert before aggregate google_news_ec if present
            if let aggIdx = sources.firstIndex(where: { $0.id == "google_news_ec" }) {
                sources.insert(item, at: aggIdx)
            } else {
                sources.append(item)
            }
        }
    }

    func setSourceEnabled(
        sourceID: String,
        enabled: Bool,
        repo: String = defaultRepo,
        token: String
    ) async throws -> [GitHubSourceConfigItem] {
        try await mutateSourcesFile(
            repo: repo,
            token: token,
            commitMessage: "\(enabled ? "Enable" : "Disable") source \(sourceID) (via EcuadorNews iOS)"
        ) { sources in
            guard let idx = sources.firstIndex(where: { $0.id == sourceID }) else { return }
            sources[idx].enabled = enabled
        }
    }

    func deleteSource(
        sourceID: String,
        repo: String = defaultRepo,
        token: String
    ) async throws -> [GitHubSourceConfigItem] {
        try await mutateSourcesFile(
            repo: repo,
            token: token,
            commitMessage: "Remove source \(sourceID) (via EcuadorNews iOS)"
        ) { sources in
            sources.removeAll(where: { $0.id == sourceID })
        }
    }

    func triggerWorkflow(repo: String = defaultRepo, token: String) async throws {
        guard !token.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw GitHubSyncError.missingToken
        }
        let url = URL(string: "https://api.github.com/repos/\(repo)/actions/workflows/\(workflowFile)/dispatches")!
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        applyHeaders(&req, token: token)
        req.httpBody = try JSONSerialization.data(withJSONObject: ["ref": branch])

        let (data, resp) = try await session.data(for: req)
        if let http = resp as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
            let detail = String(data: data, encoding: .utf8) ?? "Error al ejecutar workflow"
            throw GitHubSyncError.apiError(http.statusCode, detail)
        }
    }

    // MARK: - Internal GitHub Contents API

    private func mutateSourcesFile(
        repo: String,
        token: String,
        commitMessage: String,
        transform: (inout [GitHubSourceConfigItem]) throws -> Void
    ) async throws -> [GitHubSourceConfigItem] {
        let cleanToken = token.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanToken.isEmpty else { throw GitHubSyncError.missingToken }

        var lastError: Error?
        // Retry once automatically on HTTP 409 (stale SHA from back-to-back source toggles)
        for attempt in 0..<2 {
            let cacheBust = Int(Date().timeIntervalSince1970 * 1000) + attempt
            let contentsURL = URL(string: "https://api.github.com/repos/\(repo)/contents/\(configPath)?ref=\(branch)&t=\(cacheBust)")!
            var getReq = URLRequest(url: contentsURL)
            getReq.httpMethod = "GET"
            getReq.cachePolicy = .reloadIgnoringLocalAndRemoteCacheData
            applyHeaders(&getReq, token: cleanToken)
            getReq.setValue("no-cache", forHTTPHeaderField: "Cache-Control")

            let (getData, getResp) = try await session.data(for: getReq)
            if let http = getResp as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
                let msg = parseGitHubMessage(from: getData)
                throw GitHubSyncError.apiError(http.statusCode, msg)
            }

            let fileResp = try JSONDecoder().decode(GitHubContentsResponse.self, from: getData)
            let strippedBase64 = fileResp.content.replacingOccurrences(of: "\n", with: "")
            guard let decodedJSON = Data(base64Encoded: strippedBase64) else {
                throw GitHubSyncError.invalidInput("No se pudo decodificar sources.json desde GitHub.")
            }

            var fileModel = try JSONDecoder().decode(GitHubSourcesFile.self, from: decodedJSON)
            try transform(&fileModel.sources)

            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .withoutEscapingSlashes]
            var updatedJSON = try encoder.encode(fileModel)
            updatedJSON.append(0x0A) // trailing newline

            let putURL = URL(string: "https://api.github.com/repos/\(repo)/contents/\(configPath)")!
            var putReq = URLRequest(url: putURL)
            putReq.httpMethod = "PUT"
            putReq.cachePolicy = .reloadIgnoringLocalAndRemoteCacheData
            applyHeaders(&putReq, token: cleanToken)
            putReq.httpBody = try JSONSerialization.data(withJSONObject: [
                "message": commitMessage,
                "content": updatedJSON.base64EncodedString(),
                "sha": fileResp.sha,
                "branch": branch,
            ])

            let (putData, putResp) = try await session.data(for: putReq)
            if let http = putResp as? HTTPURLResponse {
                if (200...299).contains(http.statusCode) {
                    // Trigger the cloud bot immediately so the new/updated source is scraped & summarized right away
                    try? await triggerWorkflow(repo: repo, token: cleanToken)
                    return fileModel.sources
                }
                if http.statusCode == 409 && attempt == 0 {
                    try? await Task.sleep(for: .milliseconds(450))
                    continue
                }
                let msg = parseGitHubMessage(from: putData)
                lastError = GitHubSyncError.apiError(http.statusCode, msg)
                break
            }
        }

        throw lastError ?? GitHubSyncError.apiError(409, "Conflicto al actualizar sources.json en GitHub.")
    }

    private func applyHeaders(_ req: inout URLRequest, token: String) {
        req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        req.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        req.setValue("2022-11-28", forHTTPHeaderField: "X-GitHub-Api-Version")
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
    }

    private func parseGitHubMessage(from data: Data) -> String {
        if let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
           let msg = obj["message"] as? String {
            return msg
        }
        return String(data: data, encoding: .utf8) ?? "Error desconocido"
    }

    private static func makeSlug(from text: String) -> String {
        let folded = text.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "es_EC"))
        let allowed = folded.map { ch -> Character in
            (ch.isLetter || ch.isNumber) ? ch : "_"
        }
        let collapsed = String(allowed)
            .split(separator: "_")
            .joined(separator: "_")
        return String(collapsed.prefix(32))
    }

    private static func extractDomain(from input: String) -> String {
        let withScheme = input.lowercased().hasPrefix("http") ? input : "https://\(input)"
        if let host = URL(string: withScheme)?.host {
            return host.lowercased().replacingOccurrences(of: "^www\\.", with: "", options: .regularExpression)
        }
        return input.lowercased()
            .replacingOccurrences(of: "https://", with: "")
            .replacingOccurrences(of: "http://", with: "")
            .replacingOccurrences(of: "www.", with: "")
            .split(separator: "/")
            .first
            .map(String.init) ?? ""
    }
}

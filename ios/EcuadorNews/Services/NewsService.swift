import Foundation

enum FeedSourceMode: String, CaseIterable, Identifiable {
    case localSimulator = "local"
    case customURL = "custom"

    var id: String { rawValue }

    var label: String {
        switch self {
        case .localSimulator: return "Mac Local (Simulador)"
        case .customURL: return "Nube (GitHub Pages / LAN)"
        }
    }
}

struct NewsFetchOutcome: Sendable {
    let feed: StoriesFeedResponse
    let briefing: DailyBriefing?
    let sources: SourcesFeedResponse?
    let quito: QuitoFeedResponse?
    let nicheArticles: NicheArticlesResponse?
    let xPulse: XPulseFeedResponse?
    let originLabel: String
}

actor NewsService {
    private let session: URLSession
    private let cacheDirectory: URL

    init() {
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 12
        config.timeoutIntervalForResource = 20
        config.requestCachePolicy = .reloadIgnoringLocalAndRemoteCacheData
        config.urlCache = nil
        self.session = URLSession(configuration: config)

        let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first!
        self.cacheDirectory = caches.appendingPathComponent("EcuadorNewsCache", isDirectory: true)
        try? FileManager.default.createDirectory(at: cacheDirectory, withIntermediateDirectories: true)
    }

    private var cachedStoriesURL: URL { cacheDirectory.appendingPathComponent("stories.json") }
    private var cachedBriefingURL: URL { cacheDirectory.appendingPathComponent("briefing.json") }
    private var cachedSourcesURL: URL { cacheDirectory.appendingPathComponent("sources.json") }
    private var cachedQuitoURL: URL { cacheDirectory.appendingPathComponent("quito.json") }
    private var cachedNicheArticlesURL: URL { cacheDirectory.appendingPathComponent("niche_articles.json") }
    private var cachedXPulseURL: URL { cacheDirectory.appendingPathComponent("x_feed.json") }

    private func freshRequest(for url: URL) -> URLRequest {
        var req = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalAndRemoteCacheData, timeoutInterval: 15)
        req.setValue("no-cache", forHTTPHeaderField: "Cache-Control")
        req.setValue("no-cache", forHTTPHeaderField: "Pragma")
        return req
    }

    func fetchLive(baseURLString: String, githubRepo: String = GitHubSourcesSyncService.defaultRepo) async throws -> NewsFetchOutcome {
        let normalizedBase = baseURLString.trimmingCharacters(in: .whitespacesAndNewlines)
            .trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        let cacheBust = Int(Date().timeIntervalSince1970)
        let cleanRepo = githubRepo.trimmingCharacters(in: .whitespacesAndNewlines)
        let rawXURLString = "https://raw.githubusercontent.com/\(cleanRepo.isEmpty ? GitHubSourcesSyncService.defaultRepo : cleanRepo)/main/feeds/x_feed.json?t=\(cacheBust)"

        guard let storiesURL = URL(string: "\(normalizedBase)/stories.json?t=\(cacheBust)"),
              let briefingURL = URL(string: "\(normalizedBase)/briefing.json?t=\(cacheBust)"),
              let sourcesURL = URL(string: "\(normalizedBase)/sources.json?t=\(cacheBust)"),
              let quitoURL = URL(string: "\(normalizedBase)/quito.json?t=\(cacheBust)"),
              let nicheURL = URL(string: "\(normalizedBase)/niche_articles.json?t=\(cacheBust)"),
              let rawXURL = URL(string: rawXURLString) else {
            throw URLError(.badURL)
        }

        async let storiesResult = session.data(for: freshRequest(for: storiesURL))
        async let briefingResult = try? session.data(for: freshRequest(for: briefingURL))
        async let sourcesResult = try? session.data(for: freshRequest(for: sourcesURL))
        async let quitoResult = try? session.data(for: freshRequest(for: quitoURL))
        async let nicheResult = try? session.data(for: freshRequest(for: nicheURL))
        async let xPulseResult = try? session.data(for: freshRequest(for: rawXURL))

        let (storiesData, storiesResp) = try await storiesResult
        if let http = storiesResp as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
            throw URLError(.badServerResponse)
        }

        let decoder = JSONDecoder()
        let feed = try decoder.decode(StoriesFeedResponse.self, from: storiesData)
        try? storiesData.write(to: cachedStoriesURL, options: .atomic)

        var briefing: DailyBriefing?
        if let (briefingData, briefingResp) = await briefingResult,
           let http = briefingResp as? HTTPURLResponse,
           (200...299).contains(http.statusCode),
           let decoded = try? decoder.decode(DailyBriefing.self, from: briefingData) {
            briefing = decoded
            try? briefingData.write(to: cachedBriefingURL, options: .atomic)
        }

        var sources: SourcesFeedResponse?
        if let (sourcesData, sourcesResp) = await sourcesResult,
           let http = sourcesResp as? HTTPURLResponse,
           (200...299).contains(http.statusCode),
           let decoded = try? decoder.decode(SourcesFeedResponse.self, from: sourcesData) {
            sources = decoded
            try? sourcesData.write(to: cachedSourcesURL, options: .atomic)
        }

        var quito: QuitoFeedResponse?
        if let (quitoData, quitoResp) = await quitoResult,
           let http = quitoResp as? HTTPURLResponse,
           (200...299).contains(http.statusCode),
           let decoded = try? decoder.decode(QuitoFeedResponse.self, from: quitoData) {
            quito = decoded
            try? quitoData.write(to: cachedQuitoURL, options: .atomic)
        } else if let cachedData = try? Data(contentsOf: cachedQuitoURL),
                  let cachedDecoded = try? decoder.decode(QuitoFeedResponse.self, from: cachedData) {
            quito = cachedDecoded
        }

        var nicheArticles: NicheArticlesResponse?
        if let (nicheData, nicheResp) = await nicheResult,
           let http = nicheResp as? HTTPURLResponse,
           (200...299).contains(http.statusCode),
           let decoded = try? decoder.decode(NicheArticlesResponse.self, from: nicheData) {
            nicheArticles = decoded
            try? nicheData.write(to: cachedNicheArticlesURL, options: .atomic)
        } else if let cachedData = try? Data(contentsOf: cachedNicheArticlesURL),
                  let cachedDecoded = try? decoder.decode(NicheArticlesResponse.self, from: cachedData) {
            nicheArticles = cachedDecoded
        }

        var xPulse: XPulseFeedResponse?
        if let (xData, xResp) = await xPulseResult,
           let http = xResp as? HTTPURLResponse,
           (200...299).contains(http.statusCode),
           let decoded = try? decoder.decode(XPulseFeedResponse.self, from: xData) {
            xPulse = decoded
            try? xData.write(to: cachedXPulseURL, options: .atomic)
        } else if let fallbackURL = URL(string: "\(normalizedBase)/x_feed.json?t=\(cacheBust)"),
                  let (xData, xResp) = try? await session.data(for: freshRequest(for: fallbackURL)),
                  let http = xResp as? HTTPURLResponse,
                  (200...299).contains(http.statusCode),
                  let decoded = try? decoder.decode(XPulseFeedResponse.self, from: xData) {
            xPulse = decoded
            try? xData.write(to: cachedXPulseURL, options: .atomic)
        } else if let cachedData = try? Data(contentsOf: cachedXPulseURL),
                  let cachedDecoded = try? decoder.decode(XPulseFeedResponse.self, from: cachedData) {
            xPulse = cachedDecoded
        }

        return NewsFetchOutcome(
            feed: feed,
            briefing: briefing,
            sources: sources,
            quito: quito,
            nicheArticles: nicheArticles,
            xPulse: xPulse,
            originLabel: storiesURL.host ?? "Servidor"
        )
    }

    func loadOfflineFallback() -> NewsFetchOutcome? {
        let decoder = JSONDecoder()

        // 1. Prefer last downloaded disk cache
        if let storiesData = try? Data(contentsOf: cachedStoriesURL),
           let feed = try? decoder.decode(StoriesFeedResponse.self, from: storiesData) {
            let briefing = (try? Data(contentsOf: cachedBriefingURL))
                .flatMap { try? decoder.decode(DailyBriefing.self, from: $0) }
            let sources = (try? Data(contentsOf: cachedSourcesURL))
                .flatMap { try? decoder.decode(SourcesFeedResponse.self, from: $0) }
                ?? loadBundledSources(decoder: decoder)
            let quito = (try? Data(contentsOf: cachedQuitoURL))
                .flatMap { try? decoder.decode(QuitoFeedResponse.self, from: $0) }
            let nicheArticles = (try? Data(contentsOf: cachedNicheArticlesURL))
                .flatMap { try? decoder.decode(NicheArticlesResponse.self, from: $0) }
            let xPulse = (try? Data(contentsOf: cachedXPulseURL))
                .flatMap { try? decoder.decode(XPulseFeedResponse.self, from: $0) }
            return NewsFetchOutcome(
                feed: feed,
                briefing: briefing,
                sources: sources,
                quito: quito,
                nicheArticles: nicheArticles,
                xPulse: xPulse,
                originLabel: "Caché offline"
            )
        }

        // 2. Fall back to bundled real snapshot so first launch is instant & rich
        if let seedStoriesURL = Bundle.main.url(forResource: "seed_stories", withExtension: "json"),
           let storiesData = try? Data(contentsOf: seedStoriesURL),
           let feed = try? decoder.decode(StoriesFeedResponse.self, from: storiesData) {
            let briefing = Bundle.main.url(forResource: "seed_briefing", withExtension: "json")
                .flatMap { try? Data(contentsOf: $0) }
                .flatMap { try? decoder.decode(DailyBriefing.self, from: $0) }
            let sources = loadBundledSources(decoder: decoder)
            return NewsFetchOutcome(
                feed: feed,
                briefing: briefing,
                sources: sources,
                quito: nil,
                nicheArticles: nil,
                xPulse: nil,
                originLabel: "Edición precargada"
            )
        }

        return nil
    }

    private func loadBundledSources(decoder: JSONDecoder) -> SourcesFeedResponse? {
        Bundle.main.url(forResource: "seed_sources", withExtension: "json")
            .flatMap { try? Data(contentsOf: $0) }
            .flatMap { try? decoder.decode(SourcesFeedResponse.self, from: $0) }
    }
}

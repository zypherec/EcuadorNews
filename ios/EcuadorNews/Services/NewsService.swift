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
    let originLabel: String
}

actor NewsService {
    private let session: URLSession
    private let cacheDirectory: URL

    init() {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 12
        config.timeoutIntervalForResource = 20
        config.requestCachePolicy = .reloadIgnoringLocalCacheData
        self.session = URLSession(configuration: config)

        let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first!
        self.cacheDirectory = caches.appendingPathComponent("EcuadorNewsCache", isDirectory: true)
        try? FileManager.default.createDirectory(at: cacheDirectory, withIntermediateDirectories: true)
    }

    private var cachedStoriesURL: URL { cacheDirectory.appendingPathComponent("stories.json") }
    private var cachedBriefingURL: URL { cacheDirectory.appendingPathComponent("briefing.json") }

    func fetchLive(baseURLString: String) async throws -> NewsFetchOutcome {
        let normalizedBase = baseURLString.trimmingCharacters(in: .whitespacesAndNewlines)
            .trimmingCharacters(in: CharacterSet(charactersIn: "/"))

        guard let storiesURL = URL(string: "\(normalizedBase)/stories.json"),
              let briefingURL = URL(string: "\(normalizedBase)/briefing.json") else {
            throw URLError(.badURL)
        }

        async let storiesResult = session.data(from: storiesURL)
        async let briefingResult = try? session.data(from: briefingURL)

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

        return NewsFetchOutcome(
            feed: feed,
            briefing: briefing,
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
            return NewsFetchOutcome(feed: feed, briefing: briefing, originLabel: "Caché offline")
        }

        // 2. Fall back to bundled real snapshot so first launch is instant & rich
        if let seedStoriesURL = Bundle.main.url(forResource: "seed_stories", withExtension: "json"),
           let storiesData = try? Data(contentsOf: seedStoriesURL),
           let feed = try? decoder.decode(StoriesFeedResponse.self, from: storiesData) {
            let briefing = Bundle.main.url(forResource: "seed_briefing", withExtension: "json")
                .flatMap { try? Data(contentsOf: $0) }
                .flatMap { try? decoder.decode(DailyBriefing.self, from: $0) }
            return NewsFetchOutcome(feed: feed, briefing: briefing, originLabel: "Edición precargada")
        }

        return nil
    }
}

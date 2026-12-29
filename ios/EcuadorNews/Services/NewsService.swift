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
    let movies: MoviesFeedResponse?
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
    private var cachedSourcesURL: URL { cacheDirectory.appendingPathComponent("sources.json") }
    private var cachedMoviesURL: URL { cacheDirectory.appendingPathComponent("movies.json") }

    func fetchLive(baseURLString: String) async throws -> NewsFetchOutcome {
        let normalizedBase = baseURLString.trimmingCharacters(in: .whitespacesAndNewlines)
            .trimmingCharacters(in: CharacterSet(charactersIn: "/"))

        guard let storiesURL = URL(string: "\(normalizedBase)/stories.json"),
              let briefingURL = URL(string: "\(normalizedBase)/briefing.json"),
              let sourcesURL = URL(string: "\(normalizedBase)/sources.json"),
              let moviesURL = URL(string: "\(normalizedBase)/movies.json") else {
            throw URLError(.badURL)
        }

        async let storiesResult = session.data(from: storiesURL)
        async let briefingResult = try? session.data(from: briefingURL)
        async let sourcesResult = try? session.data(from: sourcesURL)
        async let moviesResult = try? session.data(from: moviesURL)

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

        var movies: MoviesFeedResponse?
        if let (moviesData, moviesResp) = await moviesResult,
           let http = moviesResp as? HTTPURLResponse,
           (200...299).contains(http.statusCode),
           let decoded = try? decoder.decode(MoviesFeedResponse.self, from: moviesData) {
            movies = decoded
            try? moviesData.write(to: cachedMoviesURL, options: .atomic)
        } else if let cachedData = try? Data(contentsOf: cachedMoviesURL),
                  let cachedDecoded = try? decoder.decode(MoviesFeedResponse.self, from: cachedData) {
            movies = cachedDecoded
        }

        return NewsFetchOutcome(
            feed: feed,
            briefing: briefing,
            sources: sources,
            movies: movies,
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
            let movies = (try? Data(contentsOf: cachedMoviesURL))
                .flatMap { try? decoder.decode(MoviesFeedResponse.self, from: $0) }
            return NewsFetchOutcome(feed: feed, briefing: briefing, sources: sources, movies: movies, originLabel: "Caché offline")
        }

        // 2. Fall back to bundled real snapshot so first launch is instant & rich
        if let seedStoriesURL = Bundle.main.url(forResource: "seed_stories", withExtension: "json"),
           let storiesData = try? Data(contentsOf: seedStoriesURL),
           let feed = try? decoder.decode(StoriesFeedResponse.self, from: storiesData) {
            let briefing = Bundle.main.url(forResource: "seed_briefing", withExtension: "json")
                .flatMap { try? Data(contentsOf: $0) }
                .flatMap { try? decoder.decode(DailyBriefing.self, from: $0) }
            let sources = loadBundledSources(decoder: decoder)
            return NewsFetchOutcome(feed: feed, briefing: briefing, sources: sources, movies: nil, originLabel: "Edición precargada")
        }

        return nil
    }

    private func loadBundledSources(decoder: JSONDecoder) -> SourcesFeedResponse? {
        Bundle.main.url(forResource: "seed_sources", withExtension: "json")
            .flatMap { try? Data(contentsOf: $0) }
            .flatMap { try? decoder.decode(SourcesFeedResponse.self, from: $0) }
    }
}

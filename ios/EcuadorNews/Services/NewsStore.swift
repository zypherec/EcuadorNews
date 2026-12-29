import Foundation
import Observation
import WidgetKit

enum AppTab: String, CaseIterable, Identifiable, Hashable {
    case today = "Portada"
    case briefing = "Briefing"
    case cine = "Cine"
    case sources = "Fuentes"

    var id: String { rawValue }

    var systemImage: String {
        switch self {
        case .today: return "newspaper.fill"
        case .briefing: return "sparkles"
        case .cine: return "film.fill"
        case .sources: return "dot.radiowaves.left.and.right"
        }
    }
}

@MainActor
@Observable
final class NewsStore {
    static let defaultCloudBaseURL = "https://zypherec.github.io/EcuadorNews"
    static let defaultLocalBaseURL = "http://127.0.0.1:8787"
    private static let baseURLKey = "EcuadorNews.feedBaseURL"
    private static let githubRepoKey = "EcuadorNews.githubRepo"
    private static let githubTokenAccount = "github_pat"
    private static let readStoryIDsKey = "EcuadorNews.readStoryIDs"
    private static let favoriteCityKey = "EcuadorNews.favoriteCity"

    var stories: [Story] = []
    var briefing: DailyBriefing?
    var sources: [NewsSourceStatus] = []
    var moviesFeed: MoviesFeedResponse?
    var readStoryIDs: Set<String> = []
    var hideReadStories: Bool = false

    var selectedTab: AppTab = .today
    var selectedCategory: String = "Todas"
    var selectedRegion: String = "Todo Ecuador"
    var searchText: String = ""

    // Cine EC state
    var selectedCinemaSection: CinemaSection = .nowPlaying
    var selectedMovieGenre: String = "Todas"
    var movieSearchText: String = ""
    var selectedMovieID: Int?

    var favoriteCity: String {
        didSet {
            UserDefaults.standard.set(favoriteCity, forKey: Self.favoriteCityKey)
        }
    }

    /// Shared selected story ID across compact (5.4") and regular (7.6") postures for seamless fold continuity.
    var selectedStoryID: String?

    var isLoading: Bool = false
    var isSyncingSources: Bool = false
    var statusMessage: String?
    var sourcesSyncBanner: String?
    var sourcesSyncError: String?
    var lastOrigin: String = "Cargando..."
    var generatedAtLabel: String = ""

    var feedBaseURL: String {
        didSet {
            UserDefaults.standard.set(feedBaseURL, forKey: Self.baseURLKey)
        }
    }

    var githubRepo: String {
        didSet {
            UserDefaults.standard.set(githubRepo, forKey: Self.githubRepoKey)
        }
    }

    var hasGitHubToken: Bool = false

    private let service = NewsService()
    private let githubSync = GitHubSourcesSyncService()

    init() {
        let savedURL = UserDefaults.standard.string(forKey: Self.baseURLKey)
        self.feedBaseURL = (savedURL?.isEmpty == false) ? savedURL! : Self.defaultCloudBaseURL

        let savedRepo = UserDefaults.standard.string(forKey: Self.githubRepoKey)
        self.githubRepo = (savedRepo?.isEmpty == false) ? savedRepo! : GitHubSourcesSyncService.defaultRepo

        let savedRead = UserDefaults.standard.stringArray(forKey: Self.readStoryIDsKey) ?? []
        self.readStoryIDs = Set(savedRead)

        self.favoriteCity = UserDefaults.standard.string(forKey: Self.favoriteCityKey) ?? ""

        self.hasGitHubToken = !(KeychainHelper.load(account: Self.githubTokenAccount) ?? "").isEmpty

        if let offline = Task.detached(priority: .userInitiated, operation: { [service] in
            await service.loadOfflineFallback()
        }) as Task<NewsFetchOutcome?, Never>? {
            Task { @MainActor in
                if let outcome = await offline.value, self.stories.isEmpty {
                    self.apply(outcome)
                }
            }
        }
    }

    var availableCategories: [String] {
        let base = ["Todas", "Última Hora"]
        let dynamic = ["Seguridad", "Política", "Economía", "Sociedad", "Deportes", "Tecnología", "Internacional", "Entretenimiento"]
        let present = Set(stories.map(\.category))
        return base + dynamic.filter { present.contains($0) }
    }

    var availableRegions: [String] {
        let preferredCities = ["Quito", "Guayaquil", "Cuenca", "Esmeraldas", "Manabí", "El Oro", "Los Ríos", "Loja", "Tungurahua", "Imbabura", "Galápagos", "Amazonía"]
        let present = Set(stories.map(\.geoTag))
        var list = ["Todo Ecuador"]
        if !favoriteCity.isEmpty && favoriteCity != "Todo Ecuador" {
            list.append(favoriteCity)
        }
        for city in preferredCities where present.contains(city) && !list.contains(city) {
            list.append(city)
        }
        if present.contains("Nacional") {
            list.append("Nacional")
        }
        return list
    }

    var filteredStories: [Story] {
        var result = stories
        if selectedCategory == "Última Hora" {
            result = result.filter(\.isBreaking)
        } else if selectedCategory != "Todas" {
            result = result.filter { $0.category == selectedCategory }
        }

        if selectedRegion != "Todo Ecuador" {
            let target = selectedRegion.lowercased()
            result = result.filter { story in
                story.geoTag.lowercased() == target
                    || story.title.lowercased().contains(target)
                    || story.oneLiner.lowercased().contains(target)
            }
        }

        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if !query.isEmpty {
            result = result.filter {
                $0.title.lowercased().contains(query)
                || $0.oneLiner.lowercased().contains(query)
                || $0.geoTag.lowercased().contains(query)
                || $0.leadSource.lowercased().contains(query)
            }
        }

        if selectedCategory == "Todas" && query.isEmpty {
            result.sort { lhs, rhs in
                if lhs.isEcuadorFocused != rhs.isEcuadorFocused {
                    return lhs.isEcuadorFocused
                }
                if lhs.importanceScore != rhs.importanceScore {
                    return lhs.importanceScore > rhs.importanceScore
                }
                return lhs.updatedAt > rhs.updatedAt
            }
        }

        if hideReadStories {
            result = result.filter { !readStoryIDs.contains($0.storyId) }
        }
        return result
    }

    var unreadCountInCurrentFilter: Int {
        var result = stories
        if selectedCategory == "Última Hora" {
            result = result.filter(\.isBreaking)
        } else if selectedCategory != "Todas" {
            result = result.filter { $0.category == selectedCategory }
        }
        return result.filter { !readStoryIDs.contains($0.storyId) }.count
    }

    func isRead(_ storyID: String) -> Bool {
        readStoryIDs.contains(storyID)
    }

    func markAsRead(_ storyID: String) {
        guard !readStoryIDs.contains(storyID) else { return }
        readStoryIDs.insert(storyID)
        persistReadIDs()
    }

    func markAllVisibleAsRead() {
        for s in stories {
            readStoryIDs.insert(s.storyId)
        }
        persistReadIDs()
    }

    func clearReadHistory() {
        readStoryIDs.removeAll()
        hideReadStories = false
        persistReadIDs()
    }

    private func persistReadIDs() {
        // Keep history bounded to latest 400 IDs
        let capped = Array(readStoryIDs.prefix(400))
        UserDefaults.standard.set(capped, forKey: Self.readStoryIDsKey)
    }

    var selectedStory: Story? {
        guard let id = selectedStoryID else { return nil }
        return stories.first(where: { $0.storyId == id })
    }

    var selectedMovie: MovieItem? {
        guard let id = selectedMovieID else { return nil }
        return moviesFeed?.allMovies.first(where: { $0.movieId == id })
    }

    var moviesForSelectedSection: [MovieItem] {
        guard let feed = moviesFeed else { return [] }
        switch selectedCinemaSection {
        case .nowPlaying:
            return feed.nowPlaying
        case .newReleases:
            return feed.nowPlaying.filter(\.isNewRelease)
        case .upcoming:
            return feed.upcoming
        }
    }

    var availableMovieGenres: [String] {
        var seen = Set<String>()
        var list = ["Todas"]
        for movie in moviesForSelectedSection {
            for genre in movie.genres where !seen.contains(genre) {
                seen.insert(genre)
                list.append(genre)
            }
        }
        return list
    }

    var filteredMovies: [MovieItem] {
        var result = moviesForSelectedSection
        if selectedMovieGenre != "Todas" {
            result = result.filter { $0.genres.contains(selectedMovieGenre) }
        }
        let query = movieSearchText.trimmingCharacters(in: .whitespacesAndNewlines)
        if !query.isEmpty {
            result = result.filter {
                $0.title.localizedCaseInsensitiveContains(query)
                    || $0.originalTitle.localizedCaseInsensitiveContains(query)
                    || $0.director.localizedCaseInsensitiveContains(query)
                    || $0.genres.contains(where: { $0.localizedCaseInsensitiveContains(query) })
            }
        }
        return result
    }

    func story(withID id: String) -> Story? {
        stories.first(where: { $0.storyId == id })
    }

    func stories(forSource source: NewsSourceStatus) -> [Story] {
        let targetID = source.id.lowercased()
        let targetName = source.name.lowercased()
        return stories.filter { story in
            story.leadSource.lowercased() == targetName
                || story.coverage.contains(where: {
                    $0.sourceId.lowercased() == targetID || $0.sourceName.lowercased() == targetName
                })
        }
    }

    func refresh() async {
        guard !isLoading else { return }
        isLoading = true
        statusMessage = nil

        do {
            let outcome = try await service.fetchLive(baseURLString: feedBaseURL)
            apply(outcome)
            WidgetCenter.shared.reloadAllTimelines()
        } catch {
            if stories.isEmpty, let fallback = await service.loadOfflineFallback() {
                apply(fallback)
            }
            statusMessage = "Sin conexión con \(feedBaseURL). Mostrando última edición guardada."
        }

        isLoading = false
    }

    private func apply(_ outcome: NewsFetchOutcome) {
        self.stories = outcome.feed.stories
        if let b = outcome.briefing {
            self.briefing = b
        }
        if let m = outcome.movies {
            self.moviesFeed = m
        }
        if let s = outcome.sources {
            self.sources = s.sources
        } else if self.sources.isEmpty {
            // Fallback derived from active stories if cloud hasn't published sources.json yet
            var byName: [String: Int] = [:]
            for st in outcome.feed.stories {
                for cov in st.coverage {
                    byName[cov.sourceName, default: 0] += 1
                }
            }
            self.sources = byName.sorted { $0.value > $1.value }.map { name, count in
                NewsSourceStatus(
                    id: name.lowercased().replacingOccurrences(of: " ", with: "_"),
                    name: name,
                    url: "",
                    type: "rss",
                    region: "Ecuador",
                    priority: 8,
                    enabled: true,
                    ok: true,
                    articlesFetched: count,
                    storiesCount: count,
                    elapsedMs: 0,
                    error: nil
                )
            }
        }
        self.lastOrigin = outcome.originLabel
        if let dt = EditorialDateFormatter.parseISO(outcome.feed.generatedAt) {
            self.generatedAtLabel = EditorialDateFormatter.hourStringEC(from: dt)
        }
    }

    // MARK: - Automated Cloud Source Management (GitHub API + Actions)

    func saveGitHubToken(_ token: String) {
        let trimmed = token.trimmingCharacters(in: .whitespacesAndNewlines)
        KeychainHelper.save(trimmed, account: Self.githubTokenAccount)
        hasGitHubToken = !trimmed.isEmpty
        sourcesSyncError = nil
    }

    func clearGitHubToken() {
        KeychainHelper.delete(account: Self.githubTokenAccount)
        hasGitHubToken = false
    }

    private func currentToken() -> String {
        KeychainHelper.load(account: Self.githubTokenAccount) ?? ""
    }

    func addCloudSource(name: String, rawInput: String, region: String, mode: SourceInputMode) async -> Bool {
        sourcesSyncError = nil
        sourcesSyncBanner = nil
        isSyncingSources = true
        defer { isSyncingSources = false }

        do {
            let newItem = try GitHubSourcesSyncService.buildSourceItem(
                name: name,
                rawInput: rawInput,
                region: region,
                mode: mode
            )
            let updated = try await githubSync.addSource(newItem, repo: githubRepo, token: currentToken())
            mergeUpdatedCloudSources(updated)
            sourcesSyncBanner = "'\(newItem.name)' guardada en GitHub y bot actualizado en la nube (~40 s)."
            return true
        } catch {
            sourcesSyncError = error.localizedDescription
            return false
        }
    }

    func toggleCloudSource(_ source: NewsSourceStatus, enabled: Bool) async {
        sourcesSyncError = nil
        sourcesSyncBanner = nil
        isSyncingSources = true
        defer { isSyncingSources = false }

        do {
            let updated = try await githubSync.setSourceEnabled(
                sourceID: source.id,
                enabled: enabled,
                repo: githubRepo,
                token: currentToken()
            )
            mergeUpdatedCloudSources(updated)
            sourcesSyncBanner = "'\(source.name)' \(enabled ? "activada" : "pausada") en el bot de la nube (~40 s)."
        } catch {
            sourcesSyncError = error.localizedDescription
        }
    }

    func deleteCloudSource(_ source: NewsSourceStatus) async {
        sourcesSyncError = nil
        sourcesSyncBanner = nil
        isSyncingSources = true
        defer { isSyncingSources = false }

        do {
            let updated = try await githubSync.deleteSource(
                sourceID: source.id,
                repo: githubRepo,
                token: currentToken()
            )
            mergeUpdatedCloudSources(updated)
            sourcesSyncBanner = "'\(source.name)' eliminada del bot en la nube."
        } catch {
            sourcesSyncError = error.localizedDescription
        }
    }

    func triggerCloudBotNow() async {
        sourcesSyncError = nil
        sourcesSyncBanner = nil
        isSyncingSources = true
        defer { isSyncingSources = false }

        do {
            try await githubSync.triggerWorkflow(repo: githubRepo, token: currentToken())
            sourcesSyncBanner = "Bot disparado en GitHub Actions. En ~40 s desliza para refrescar."
        } catch {
            sourcesSyncError = error.localizedDescription
        }
    }

    private func mergeUpdatedCloudSources(_ updated: [GitHubSourceConfigItem]) {
        let existingByID = Dictionary(uniqueKeysWithValues: sources.map { ($0.id, $0) })
        self.sources = updated.map { cfg in
            if let old = existingByID[cfg.id] {
                return NewsSourceStatus(
                    id: cfg.id,
                    name: cfg.name,
                    url: cfg.url,
                    type: cfg.type,
                    region: cfg.region,
                    priority: cfg.priority,
                    enabled: cfg.enabled,
                    ok: old.ok,
                    articlesFetched: old.articlesFetched,
                    storiesCount: old.storiesCount,
                    elapsedMs: old.elapsedMs,
                    error: old.error
                )
            } else {
                return NewsSourceStatus(
                    id: cfg.id,
                    name: cfg.name,
                    url: cfg.url,
                    type: cfg.type,
                    region: cfg.region,
                    priority: cfg.priority,
                    enabled: cfg.enabled,
                    ok: true,
                    articlesFetched: 0,
                    storiesCount: 0,
                    elapsedMs: 0,
                    error: nil
                )
            }
        }
    }
}

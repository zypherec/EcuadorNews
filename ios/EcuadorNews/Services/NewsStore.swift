import Foundation
import Observation
import WidgetKit

enum AppTab: String, CaseIterable, Identifiable, Hashable {
    case today = "Portada"
    case sections = "Secciones"
    case briefing = "Briefing"
    case quito = "Quito"
    case sources = "Fuentes"

    var id: String { rawValue }

    var systemImage: String {
        switch self {
        case .today: return "newspaper.fill"
        case .sections: return "square.grid.2x2.fill"
        case .briefing: return "sparkles"
        case .quito: return "location.fill"
        case .sources: return "dot.radiowaves.left.and.right"
        }
    }
}

enum SourcesDisplayMode: String, CaseIterable, Identifiable, Hashable {
    case discover = "Descubrir"
    case mySources = "Mis Fuentes"

    var id: String { rawValue }
}

enum PortadaDisplayMode: String, CaseIterable, Identifiable, Hashable {
    case news = "Principales"
    case xPulse = "Pulso 𝕏"

    var id: String { rawValue }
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
    var sectionsTree: [SectionTreeNode] = []
    var nicheArticles: [String: NicheArticleContent] = [:]
    var xPulseFeed: XPulseFeedResponse?
    var briefing: DailyBriefing?
    var sources: [NewsSourceStatus] = []
    var quitoFeed: QuitoFeedResponse?
    var readStoryIDs: Set<String> = []
    var hideReadStories: Bool = false

    var selectedTab: AppTab = .today
    var portadaDisplayMode: PortadaDisplayMode = .news
    var selectedCategory: String = "Todas"
    var selectedRegion: String = "Todo Ecuador"
    var searchText: String = ""
    var sourcesDisplayMode: SourcesDisplayMode = .discover
    var discoverTopicFilter: String = "Todos"

    var favoriteCity: String {
        didSet {
            UserDefaults.standard.set(favoriteCity, forKey: Self.favoriteCityKey)
        }
    }

    /// Shared selected story ID across compact (5.4") and regular (7.6") postures for seamless fold continuity.
    var selectedStoryID: String?
    var selectedXPulseTopicID: String?

    var isLoading: Bool = false
    var isSyncingSources: Bool = false
    private var lastLiveRefreshAt: Date?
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

    /// Portada (Noticias Principales): clean general Ecuador feed isolated from specialized niche feeds.
    var filteredStories: [Story] {
        var result = stories.filter { !$0.isNicheFeed }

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
            // Allow search to find matches across all stories (including niche feeds)
            result = stories.filter {
                $0.title.lowercased().contains(query)
                || $0.oneLiner.lowercased().contains(query)
                || $0.geoTag.lowercased().contains(query)
                || $0.leadSource.lowercased().contains(query)
                || $0.category.lowercased().contains(query)
                || $0.resolvedSubcategory.lowercased().contains(query)
            }
        } else {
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

    // MARK: - Thematic Sections & Subsections (Strict Niche vs Ecuador Separation)

    /// Specialized niche themes where the user actively follows at least 1 specialized source.
    var activeNicheSections: [ThematicSection] {
        CuratedFeedCatalog.nicheSections.filter { sec in
            sources.contains { src in
                src.enabled
                    && src.isNiche
                    && (src.defaultCategory ?? "").caseInsensitiveCompare(sec.category) == .orderedSame
            }
        }
    }

    func nicheSourceNames(forSection section: ThematicSection) -> String {
        let names = sources
            .filter {
                $0.enabled
                    && $0.isNiche
                    && ($0.defaultCategory ?? "").caseInsensitiveCompare(section.category) == .orderedSame
            }
            .map(\.name)
        return names.joined(separator: " · ")
    }

    func stories(
        forSection section: ThematicSection,
        scope: SectionScope,
        subcategory: String? = nil
    ) -> [Story] {
        var matched = stories.filter { story in
            let matchesCat = story.category.caseInsensitiveCompare(section.category) == .orderedSame
            let matchesScope = (scope == .niche) ? story.isNicheFeed : !story.isNicheFeed
            return matchesCat && matchesScope
        }
        if let sub = subcategory, !sub.isEmpty, sub != "Todo" {
            matched = matched.filter {
                $0.resolvedSubcategory.caseInsensitiveCompare(sub) == .orderedSame
            }
        }
        return matched.sorted { lhs, rhs in
            if scope == .niche {
                if lhs.updatedAt != rhs.updatedAt { return lhs.updatedAt > rhs.updatedAt }
                return lhs.importanceScore > rhs.importanceScore
            } else {
                if lhs.importanceScore != rhs.importanceScore { return lhs.importanceScore > rhs.importanceScore }
                return lhs.updatedAt > rhs.updatedAt
            }
        }
    }

    func storyCount(forSection section: ThematicSection, scope: SectionScope) -> Int {
        stories.filter { story in
            let matchesCat = story.category.caseInsensitiveCompare(section.category) == .orderedSame
            let matchesScope = (scope == .niche) ? story.isNicheFeed : !story.isNicheFeed
            return matchesCat && matchesScope
        }.count
    }

    func availableSubcategories(forSection section: ThematicSection, scope: SectionScope) -> [String] {
        let scopedStories = stories(forSection: section, scope: scope, subcategory: nil)
        let presentSubs = Set(scopedStories.map(\.resolvedSubcategory).filter { !$0.isEmpty })

        var list = ["Todo"]
        for sub in section.defaultSubsections {
            if (presentSubs.isEmpty || presentSubs.contains(sub)) && !list.contains(sub) {
                list.append(sub)
            }
        }
        for sub in presentSubs.sorted() where !list.contains(sub) {
            list.append(sub)
        }
        return list
    }

    func nicheArticle(for storyID: String) -> NicheArticleContent? {
        nicheArticles[storyID]
    }

    func readingMinutes(for story: Story) -> Int? {
        guard story.isNicheFeed else { return nil }
        return nicheArticles[story.storyId]?.readingMinutes
    }

    func isCuratedFeedFollowed(_ suggestion: CuratedFeedSuggestion) -> Bool {
        sources.contains { src in
            src.enabled && (
                src.id.caseInsensitiveCompare(suggestion.id) == .orderedSame
                || src.url.caseInsensitiveCompare(suggestion.url) == .orderedSame
                || src.name.caseInsensitiveCompare(suggestion.name) == .orderedSame
            )
        }
    }

    func existingSource(matching suggestion: CuratedFeedSuggestion) -> NewsSourceStatus? {
        sources.first { src in
            src.id.caseInsensitiveCompare(suggestion.id) == .orderedSame
            || src.url.caseInsensitiveCompare(suggestion.url) == .orderedSame
            || src.name.caseInsensitiveCompare(suggestion.name) == .orderedSame
        }
    }

    func openDiscover(forTopic topic: String = "Todos") {
        discoverTopicFilter = topic
        sourcesDisplayMode = .discover
        selectedTab = .sources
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

    var selectedXPulseTopic: XPulseTopic? {
        guard let id = selectedXPulseTopicID else { return nil }
        return xPulseFeed?.resolvedTopics.first(where: { $0.id == id })
    }

    func xPosts(for topic: XPulseTopic) -> [XFeedPost] {
        guard let feed = xPulseFeed else { return [] }
        let byID = feed.postsByID
        return topic.postIds.compactMap { byID[$0] }
    }

    func xHandles(for topic: XPulseTopic) -> [String] {
        var seen: [String] = []
        for post in xPosts(for: topic) {
            let h = post.authorHandle.isEmpty ? post.authorName : post.authorHandle
            if !seen.contains(h) { seen.append(h) }
        }
        return seen
    }

    /// Merges live Grok X Quito traffic alerts (@AMT_Quito, @ECU911Quito) immediately with quito.json alerts.
    var effectiveQuitoTrafficAlerts: [QuitoTrafficAlert] {
        var merged: [QuitoTrafficAlert] = []
        var seenCorridors: Set<String> = []

        if let xPosts = xPulseFeed?.posts {
            for post in xPosts {
                if let alert = XPulseQuitoGeocoder.convertTrafficPost(post) {
                    let key = alert.corridor.lowercased()
                    if !seenCorridors.contains(key) {
                        seenCorridors.insert(key)
                        merged.append(alert)
                    }
                }
            }
        }

        for alert in quitoFeed?.trafficAlerts ?? [] {
            let key = alert.corridor.lowercased()
            if !seenCorridors.contains(key) {
                seenCorridors.insert(key)
                merged.append(alert)
            }
        }
        return Array(merged.prefix(8))
    }

    /// Merges live Grok X Quito water/power notices with quito.json service notices.
    var effectiveQuitoServiceNotices: [QuitoServiceNotice] {
        var merged: [QuitoServiceNotice] = []
        var seenIDs: Set<String> = []

        if let xPosts = xPulseFeed?.posts {
            for post in xPosts {
                if let notice = XPulseQuitoGeocoder.convertServicePost(post), !seenIDs.contains(notice.id) {
                    seenIDs.insert(notice.id)
                    merged.append(notice)
                }
            }
        }

        for notice in quitoFeed?.serviceNotices ?? [] where !seenIDs.contains(notice.id) {
            seenIDs.insert(notice.id)
            merged.append(notice)
        }
        return Array(merged.prefix(8))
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

    func refreshIfNeeded(force: Bool = false, minIntervalSeconds: TimeInterval = 8) async {
        if !force, let last = lastLiveRefreshAt, Date().timeIntervalSince(last) < minIntervalSeconds {
            return
        }
        await refresh()
    }

    func refresh() async {
        guard !isLoading else { return }
        isLoading = true
        statusMessage = nil

        do {
            let outcome = try await service.fetchLive(baseURLString: feedBaseURL, githubRepo: githubRepo)
            apply(outcome)
            lastLiveRefreshAt = Date()
            WidgetCenter.shared.reloadAllTimelines()
        } catch {
            if stories.isEmpty, let fallback = await service.loadOfflineFallback() {
                apply(fallback)
            }
            statusMessage = "Sin conexión. Mostrando la última edición guardada."
        }

        isLoading = false
    }

    private func apply(_ outcome: NewsFetchOutcome) {
        self.stories = outcome.feed.stories
        self.sectionsTree = outcome.feed.sectionsTree ?? []
        if let b = outcome.briefing {
            self.briefing = b
        }
        if let q = outcome.quito {
            self.quitoFeed = q
        }
        if let na = outcome.nicheArticles {
            self.nicheArticles = na.articles
        }
        if let xp = outcome.xPulse {
            self.xPulseFeed = xp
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
                    feedScope: "general",
                    defaultCategory: nil,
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

    func addCloudSource(
        name: String,
        rawInput: String,
        region: String,
        mode: SourceInputMode,
        feedScope: String? = nil,
        defaultCategory: String? = nil
    ) async -> Bool {
        sourcesSyncError = nil
        sourcesSyncBanner = nil
        isSyncingSources = true
        defer { isSyncingSources = false }

        do {
            let newItem = try GitHubSourcesSyncService.buildSourceItem(
                name: name,
                rawInput: rawInput,
                region: region,
                mode: mode,
                feedScope: feedScope,
                defaultCategory: defaultCategory
            )
            let updated = try await githubSync.addSource(newItem, repo: githubRepo, token: currentToken())
            mergeUpdatedCloudSources(updated)
            sourcesSyncBanner = "\(newItem.name) agregada."
            return true
        } catch {
            sourcesSyncError = error.localizedDescription
            return false
        }
    }

    func toggleCuratedFeed(_ suggestion: CuratedFeedSuggestion) async -> Bool {
        sourcesSyncError = nil
        sourcesSyncBanner = nil
        isSyncingSources = true
        defer { isSyncingSources = false }

        do {
            if let existing = existingSource(matching: suggestion) {
                if existing.enabled {
                    let updated = try await githubSync.deleteSource(
                        sourceID: existing.id,
                        repo: githubRepo,
                        token: currentToken()
                    )
                    mergeUpdatedCloudSources(updated)
                    sourcesSyncBanner = "\(suggestion.name) eliminada."
                } else {
                    let updated = try await githubSync.setSourceEnabled(
                        sourceID: existing.id,
                        enabled: true,
                        repo: githubRepo,
                        token: currentToken()
                    )
                    mergeUpdatedCloudSources(updated)
                    sourcesSyncBanner = "\(suggestion.name) activada."
                }
            } else {
                let item = GitHubSourcesSyncService.fromCurated(suggestion)
                let updated = try await githubSync.addSource(item, repo: githubRepo, token: currentToken())
                mergeUpdatedCloudSources(updated)
                sourcesSyncBanner = "\(suggestion.name) agregada a \(suggestion.defaultCategory)."
            }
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
            sourcesSyncBanner = "\(source.name) \(enabled ? "activada" : "pausada")."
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
            sourcesSyncBanner = "\(source.name) eliminada."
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
            sourcesSyncBanner = "Actualización iniciada."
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
                    feedScope: cfg.feedScope ?? old.feedScope,
                    defaultCategory: cfg.defaultCategory ?? old.defaultCategory,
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
                    feedScope: cfg.feedScope ?? "general",
                    defaultCategory: cfg.defaultCategory,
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

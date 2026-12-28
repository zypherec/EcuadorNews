import Foundation
import Observation
import SwiftData

enum AppTab: String, CaseIterable, Identifiable, Hashable {
    case today = "Portada"
    case briefing = "Briefing"
    case saved = "Guardados"

    var id: String { rawValue }

    var systemImage: String {
        switch self {
        case .today: return "newspaper.fill"
        case .briefing: return "sparkles"
        case .saved: return "bookmark.fill"
        }
    }
}

@MainActor
@Observable
final class NewsStore {
    static let defaultCloudBaseURL = "https://zypherec.github.io/EcuadorNews"
    static let defaultLocalBaseURL = "http://127.0.0.1:8787"
    private static let baseURLKey = "EcuadorNews.feedBaseURL"

    var stories: [Story] = []
    var briefing: DailyBriefing?
    var selectedTab: AppTab = .today
    var selectedCategory: String = "Todas"
    var searchText: String = ""

    /// Shared selected story ID across compact (5.4") and regular (7.6") postures for seamless fold continuity.
    var selectedStoryID: String?

    var isLoading: Bool = false
    var statusMessage: String?
    var lastOrigin: String = "Cargando..."
    var generatedAtLabel: String = ""

    var feedBaseURL: String {
        didSet {
            UserDefaults.standard.set(feedBaseURL, forKey: Self.baseURLKey)
        }
    }

    private let service = NewsService()

    init() {
        let savedURL = UserDefaults.standard.string(forKey: Self.baseURLKey)
        self.feedBaseURL = (savedURL?.isEmpty == false) ? savedURL! : Self.defaultCloudBaseURL

        // Load instant offline/bundled snapshot on startup so UI is never blank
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

    var filteredStories: [Story] {
        var result = stories
        if selectedCategory == "Última Hora" {
            result = result.filter(\.isBreaking)
        } else if selectedCategory != "Todas" {
            result = result.filter { $0.category == selectedCategory }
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

        // Keep Ecuador-focused news leading the "Todas" portada hero slot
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
        return result
    }

    var selectedStory: Story? {
        if let id = selectedStoryID, let match = stories.first(where: { $0.storyId == id }) {
            return match
        }
        return filteredStories.first ?? stories.first
    }

    func story(withID id: String) -> Story? {
        stories.first(where: { $0.storyId == id })
    }

    func refresh() async {
        guard !isLoading else { return }
        isLoading = true
        statusMessage = nil

        do {
            let outcome = try await service.fetchLive(baseURLString: feedBaseURL)
            apply(outcome)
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
        self.lastOrigin = outcome.originLabel
        if let dt = EditorialDateFormatter.parseISO(outcome.feed.generatedAt) {
            self.generatedAtLabel = EditorialDateFormatter.hourStringEC(from: dt)
        }
        if selectedStoryID == nil {
            selectedStoryID = filteredStories.first?.storyId ?? outcome.feed.stories.first?.storyId
        }
    }

    // MARK: - SwiftData Bookmarks

    func toggleBookmark(story: Story, in context: ModelContext, existingRecords: [SavedStoryRecord]) {
        if let existing = existingRecords.first(where: { $0.storyId == story.storyId }) {
            context.delete(existing)
        } else if let encoded = try? JSONEncoder().encode(story) {
            let record = SavedStoryRecord(story: story, encodedData: encoded)
            context.insert(record)
        }
        try? context.save()
    }
}

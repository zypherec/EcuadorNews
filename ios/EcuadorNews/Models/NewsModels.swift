import Foundation

// MARK: - Stories Feed Contract (matches bot/public/stories.json)

struct StoriesFeedResponse: Codable, Sendable {
    let schemaVersion: String
    let generatedAt: String
    let timezone: String
    let totalStories: Int
    let count: Int
    let multiSourceStories: Int
    let categories: [FacetCount]
    let sectionsTree: [SectionTreeNode]?
    let regions: [FacetCount]
    let stories: [Story]

    enum CodingKeys: String, CodingKey {
        case schemaVersion = "schema_version"
        case generatedAt = "generated_at"
        case timezone
        case totalStories = "total_stories"
        case count
        case multiSourceStories = "multi_source_stories"
        case categories
        case sectionsTree = "sections_tree"
        case regions
        case stories
    }
}

struct SectionTreeNode: Codable, Identifiable, Hashable, Sendable {
    let category: String
    let count: Int
    let subcategories: [FacetCount]

    var id: String { category }
}

struct FacetCount: Codable, Identifiable, Hashable, Sendable {
    let name: String
    let count: Int
    var id: String { name }
}

struct Story: Codable, Identifiable, Hashable, Sendable {
    let storyId: String
    let title: String
    let category: String
    let subcategory: String?
    let geoTag: String
    let isEcuadorFocused: Bool
    let feedScope: String?
    let importanceScore: Double
    let isBreaking: Bool
    let sourcesCount: Int
    let publishedAt: String
    let updatedAt: String
    let imageUrl: String?
    let leadUrl: String
    let leadSource: String
    let oneLiner: String
    let bullets: [String]
    let summarySource: String
    let perspectives: StoryPerspectives?
    let coverage: [CoverageItem]

    var id: String { storyId }

    var resolvedFeedScope: String {
        let raw = (feedScope ?? "general").trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return raw.isEmpty ? "general" : raw
    }

    var isNicheFeed: Bool {
        resolvedFeedScope == "niche"
    }

    var resolvedSubcategory: String {
        if let subcategory, !subcategory.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return subcategory
        }
        return CuratedFeedCatalog.inferFallbackSubcategory(category: category, title: title, summary: oneLiner)
    }

    var resolvedImageURL: URL? {
        guard let imageUrl, !imageUrl.isEmpty else { return nil }
        return URL(string: imageUrl)
    }

    var resolvedLeadURL: URL? {
        URL(string: leadUrl)
    }

    var updatedDate: Date? {
        EditorialDateFormatter.parseISO(updatedAt) ?? EditorialDateFormatter.parseISO(publishedAt)
    }

    var relativeTimeText: String {
        guard let date = updatedDate else { return "Reciente" }
        return EditorialDateFormatter.relativeString(from: date)
    }

    /// Clean badge label avoiding duplicates like "Internacional · Internacional"
    var categoryAndGeoLabel: String {
        let trimmedGeo = geoTag.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmedGeo.isEmpty || trimmedGeo.caseInsensitiveCompare(category) == .orderedSame {
            return category
        }
        return "\(category) · \(trimmedGeo)"
    }

    enum CodingKeys: String, CodingKey {
        case storyId = "story_id"
        case title
        case category
        case subcategory
        case geoTag = "geo_tag"
        case isEcuadorFocused = "is_ecuador_focused"
        case feedScope = "feed_scope"
        case importanceScore = "importance_score"
        case isBreaking = "is_breaking"
        case sourcesCount = "sources_count"
        case publishedAt = "published_at"
        case updatedAt = "updated_at"
        case imageUrl = "image_url"
        case leadUrl = "lead_url"
        case leadSource = "lead_source"
        case oneLiner = "one_liner"
        case bullets
        case summarySource = "summary_source"
        case perspectives
        case coverage
    }
}

struct StoryPerspectives: Codable, Hashable, Sendable {
    let consensus: String
    let angles: [MediaAngle]
    let generatedBy: String

    enum CodingKeys: String, CodingKey {
        case consensus
        case angles
        case generatedBy = "generated_by"
    }
}

struct MediaAngle: Codable, Identifiable, Hashable, Sendable {
    let sourceName: String
    let angleLabel: String
    let focus: String

    var id: String { "\(sourceName.lowercased())_\(angleLabel.lowercased())" }

    enum CodingKeys: String, CodingKey {
        case sourceName = "source_name"
        case angleLabel = "angle_label"
        case focus
    }
}

struct CoverageItem: Codable, Identifiable, Hashable, Sendable {
    let articleId: String
    let sourceId: String
    let sourceName: String
    let title: String
    let url: String
    let summary: String
    let imageUrl: String?
    let publishedAt: String

    var id: String { articleId }

    var resolvedURL: URL? { URL(string: url) }

    var shortHourEC: String {
        guard let date = EditorialDateFormatter.parseISO(publishedAt) else { return "" }
        return EditorialDateFormatter.hourStringEC(from: date)
    }

    enum CodingKeys: String, CodingKey {
        case articleId = "article_id"
        case sourceId = "source_id"
        case sourceName = "source_name"
        case title
        case url
        case summary
        case imageUrl = "image_url"
        case publishedAt = "published_at"
    }
}

// MARK: - Daily Briefing Contract (matches bot/public/briefing.json)

struct BriefingNumberOfTheDay: Codable, Hashable, Sendable {
    let value: String
    let label: String
    let context: String
    let storyId: String?

    enum CodingKeys: String, CodingKey {
        case value
        case label
        case context
        case storyId = "story_id"
    }
}

struct BriefingWatchItem: Codable, Identifiable, Hashable, Sendable {
    let when: String
    let title: String
    let detail: String
    let storyId: String?

    var id: String { "\(when)-\(title)" }

    enum CodingKeys: String, CodingKey {
        case when
        case title
        case detail
        case storyId = "story_id"
    }
}

struct BriefingDebateOfTheDay: Codable, Hashable, Sendable {
    let storyId: String?
    let topic: String
    let angleA: String
    let angleB: String

    enum CodingKeys: String, CodingKey {
        case storyId = "story_id"
        case topic
        case angleA = "angle_a"
        case angleB = "angle_b"
    }
}

struct DailyBriefing: Codable, Identifiable, Hashable, Sendable {
    let id: String
    let edition: String
    let greeting: String?
    let dateEc: String
    let dateHuman: String?
    let generatedAt: String
    let generatedBy: String
    let readingMinutes: Int?
    let headline: String
    let intro: String
    let keyThemes: [String]?
    let audioScript: String?
    let numberOfTheDay: BriefingNumberOfTheDay?
    let whatToWatch: [BriefingWatchItem]?
    let debateOfTheDay: BriefingDebateOfTheDay?
    let highlights: [BriefingHighlight]

    var editionTitle: String {
        "Edición \(edition.capitalized)"
    }

    var resolvedGreeting: String {
        if let greeting, !greeting.isEmpty { return greeting }
        switch edition.lowercased() {
        case "mañana": return "Buenos días"
        case "noche": return "Buenas noches"
        default: return "Buenas tardes"
        }
    }

    var resolvedDateHuman: String {
        dateHuman ?? EditorialDateFormatter.todayHeaderEC()
    }

    var resolvedReadingMinutes: Int {
        readingMinutes ?? max(1, min(4, highlights.count / 3 + 1))
    }

    var resolvedThemes: [String] {
        if let keyThemes, !keyThemes.isEmpty { return keyThemes }
        var seen: [String] = []
        for hl in highlights where !seen.contains(hl.category) {
            seen.append(hl.category)
            if seen.count >= 4 { break }
        }
        return seen
    }

    var resolvedAudioScript: String {
        if let audioScript, !audioScript.isEmpty { return audioScript }
        let body = highlights.prefix(5).enumerated().map { idx, hl in
            "Punto \(idx + 1): \(hl.title). \(hl.takeaway)"
        }.joined(separator: " ")
        return "\(resolvedGreeting). Este es tu resumen de EcuadorNews. \(intro) \(body)"
    }

    enum CodingKeys: String, CodingKey {
        case id
        case edition
        case greeting
        case dateEc = "date_ec"
        case dateHuman = "date_human"
        case generatedAt = "generated_at"
        case generatedBy = "generated_by"
        case readingMinutes = "reading_minutes"
        case headline
        case intro
        case keyThemes = "key_themes"
        case audioScript = "audio_script"
        case numberOfTheDay = "number_of_the_day"
        case whatToWatch = "what_to_watch"
        case debateOfTheDay = "debate_of_the_day"
        case highlights
    }
}

struct BriefingHighlight: Codable, Identifiable, Hashable, Sendable {
    let storyId: String
    let title: String
    let shortTitle: String?
    let takeaway: String
    let whyItMatters: String?
    let category: String
    let geoTag: String
    let sourcesCount: Int
    let isBreaking: Bool
    let leadUrl: String

    var id: String { storyId }

    var displayShortTitle: String {
        if let shortTitle, !shortTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return shortTitle
        }
        return title
    }

    var resolvedWhyItMatters: String {
        if let whyItMatters, !whyItMatters.isEmpty { return whyItMatters }
        if sourcesCount > 1 {
            return "Cubierto simultáneamente por \(sourcesCount) medios en \(category)."
        }
        return "Tema relevante del día en \(category)."
    }

    var categoryAndGeoLabel: String {
        if geoTag.isEmpty || geoTag.caseInsensitiveCompare(category) == .orderedSame {
            return category
        }
        return "\(category) · \(geoTag)"
    }

    enum CodingKeys: String, CodingKey {
        case storyId = "story_id"
        case title
        case shortTitle = "short_title"
        case takeaway
        case whyItMatters = "why_it_matters"
        case category
        case geoTag = "geo_tag"
        case sourcesCount = "sources_count"
        case isBreaking = "is_breaking"
        case leadUrl = "lead_url"
    }
}

// MARK: - Live Sources Catalog Contract (matches bot/public/sources.json)

struct SourcesFeedResponse: Codable, Sendable {
    let generatedAt: String
    let totalSources: Int
    let enabledSources: Int
    let sources: [NewsSourceStatus]

    enum CodingKeys: String, CodingKey {
        case generatedAt = "generated_at"
        case totalSources = "total_sources"
        case enabledSources = "enabled_sources"
        case sources
    }
}

struct NewsSourceStatus: Codable, Identifiable, Hashable, Sendable {
    let id: String
    let name: String
    let url: String
    let type: String
    let region: String
    let priority: Int
    var enabled: Bool
    let feedScope: String?
    let defaultCategory: String?
    let ok: Bool
    let articlesFetched: Int
    let storiesCount: Int
    let elapsedMs: Int
    let error: String?

    var isNiche: Bool {
        (feedScope ?? "general").lowercased() == "niche"
    }

    var typeBadge: String {
        type == "rss" ? "RSS directo" : "Google News"
    }

    var cleanDomain: String {
        if type == "google_news", let range = url.range(of: "site:") {
            let after = url[range.upperBound...]
            let domain = after.prefix { $0 != "+" && $0 != "&" && $0 != " " }
            if !domain.isEmpty { return String(domain) }
        }
        return URL(string: url)?.host?.replacingOccurrences(of: "www.", with: "") ?? url
    }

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
        case ok
        case articlesFetched = "articles_fetched"
        case storiesCount = "stories_count"
        case elapsedMs = "elapsed_ms"
        case error
    }
}

// MARK: - Full-Text Niche Magazine Articles Contract (matches bot/public/niche_articles.json)

struct NicheArticlesResponse: Codable, Sendable {
    let schemaVersion: String
    let generatedAt: String
    let count: Int
    let articles: [String: NicheArticleContent]

    enum CodingKeys: String, CodingKey {
        case schemaVersion = "schema_version"
        case generatedAt = "generated_at"
        case count
        case articles
    }
}

struct NicheArticleContent: Codable, Hashable, Sendable {
    let storyId: String
    let author: String?
    let readingMinutes: Int
    let wordCount: Int
    let extractionSource: String
    let blocks: [ArticleContentBlock]

    var hasFullBody: Bool {
        wordCount >= 80 && blocks.count >= 2
    }

    enum CodingKeys: String, CodingKey {
        case storyId = "story_id"
        case author
        case readingMinutes = "reading_minutes"
        case wordCount = "word_count"
        case extractionSource = "extraction_source"
        case blocks
    }
}

struct ArticleContentBlock: Codable, Identifiable, Hashable, Sendable {
    let type: String
    let text: String?
    let url: String?
    let caption: String?

    var id: String {
        "\(type)_\((text ?? url ?? "").prefix(48))"
    }

    var resolvedImageURL: URL? {
        guard let url, !url.isEmpty else { return nil }
        return URL(string: url)
    }
}

// MARK: - Date Formatting (Ecuador Timezone)

enum EditorialDateFormatter {
    private static let ecuadorTimeZone = TimeZone(identifier: "America/Guayaquil") ?? TimeZone(secondsFromGMT: -5 * 3600)!

    static func parseISO(_ value: String) -> Date? {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let date = formatter.date(from: value) {
            return date
        }
        formatter.formatOptions = [.withInternetDateTime]
        return formatter.date(from: value)
    }

    static func relativeString(from date: Date, now: Date = .now) -> String {
        let seconds = max(0, Int(now.timeIntervalSince(date)))
        if seconds < 90 { return "Ahora" }
        let minutes = seconds / 60
        if minutes < 60 { return "Hace \(minutes) min" }
        let hours = minutes / 60
        if hours < 24 { return "Hace \(hours) h" }
        let days = hours / 24
        return days == 1 ? "Ayer" : "Hace \(days) d"
    }

    static func hourStringEC(from date: Date) -> String {
        let f = DateFormatter()
        f.timeZone = ecuadorTimeZone
        f.locale = Locale(identifier: "es_EC")
        f.dateFormat = "HH:mm"
        return "\(f.string(from: date)) EC"
    }

    static func todayHeaderEC(now: Date = .now) -> String {
        let f = DateFormatter()
        f.timeZone = ecuadorTimeZone
        f.locale = Locale(identifier: "es_EC")
        f.dateFormat = "d 'de' MMMM"
        return f.string(from: now)
    }
}

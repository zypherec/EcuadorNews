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
        case regions
        case stories
    }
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
    let geoTag: String
    let isEcuadorFocused: Bool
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
    let coverage: [CoverageItem]

    var id: String { storyId }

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
        case geoTag = "geo_tag"
        case isEcuadorFocused = "is_ecuador_focused"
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
        case coverage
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

struct DailyBriefing: Codable, Identifiable, Hashable, Sendable {
    let id: String
    let edition: String
    let dateEc: String
    let generatedAt: String
    let generatedBy: String
    let headline: String
    let intro: String
    let highlights: [BriefingHighlight]

    var editionTitle: String {
        "Edición \(edition.capitalized)"
    }

    enum CodingKeys: String, CodingKey {
        case id
        case edition
        case dateEc = "date_ec"
        case generatedAt = "generated_at"
        case generatedBy = "generated_by"
        case headline
        case intro
        case highlights
    }
}

struct BriefingHighlight: Codable, Identifiable, Hashable, Sendable {
    let storyId: String
    let title: String
    let takeaway: String
    let category: String
    let geoTag: String
    let sourcesCount: Int
    let isBreaking: Bool
    let leadUrl: String

    var id: String { storyId }

    enum CodingKeys: String, CodingKey {
        case storyId = "story_id"
        case title
        case takeaway
        case category
        case geoTag = "geo_tag"
        case sourcesCount = "sources_count"
        case isBreaking = "is_breaking"
        case leadUrl = "lead_url"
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

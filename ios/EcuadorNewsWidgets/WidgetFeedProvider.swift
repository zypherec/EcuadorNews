import Foundation
import UIKit
import WidgetKit

// MARK: - Lightweight Feed Models for WidgetKit

struct WidgetStoriesEnvelope: Codable, Sendable {
    let generatedAt: String
    let stories: [WidgetStory]

    enum CodingKeys: String, CodingKey {
        case generatedAt = "generated_at"
        case stories
    }
}

struct WidgetStory: Codable, Identifiable, Sendable {
    let storyId: String
    let title: String
    let category: String
    let geoTag: String
    let isEcuadorFocused: Bool
    let importanceScore: Double
    let isBreaking: Bool
    let sourcesCount: Int
    let imageUrl: String?
    let leadSource: String
    let oneLiner: String
    let widgetHeadline: String?
    let widgetSummary: String?
    let summarySource: String?
    let updatedAt: String

    var id: String { storyId }

    var deepLinkURL: URL {
        URL(string: "ecuadornews://story/\(storyId)") ?? URL(string: "ecuadornews://")!
    }

    var displayWidgetHeadline: String {
        if let custom = widgetHeadline?.trimmingCharacters(in: .whitespacesAndNewlines), !custom.isEmpty {
            return custom
        }
        return title
    }

    var displayWidgetSummary: String {
        if let custom = widgetSummary?.trimmingCharacters(in: .whitespacesAndNewlines), !custom.isEmpty {
            return custom
        }
        return oneLiner
    }

    var isAISummary: Bool {
        summarySource?.lowercased() == "gemini"
    }

    var badgeLabel: String {
        if geoTag.isEmpty || geoTag.caseInsensitiveCompare(category) == .orderedSame {
            return category
        }
        return "\(category) · \(geoTag)"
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
        case imageUrl = "image_url"
        case leadSource = "lead_source"
        case oneLiner = "one_liner"
        case widgetHeadline = "widget_headline"
        case widgetSummary = "widget_summary"
        case summarySource = "summary_source"
        case updatedAt = "updated_at"
    }
}

struct WidgetBriefing: Codable, Sendable {
    let edition: String
    let headline: String
    let intro: String
    let generatedBy: String
    let highlights: [WidgetBriefingItem]

    var editionLabel: String {
        "Edición \(edition.capitalized)"
    }

    enum CodingKeys: String, CodingKey {
        case edition
        case headline
        case intro
        case generatedBy = "generated_by"
        case highlights
    }
}

struct WidgetBriefingItem: Codable, Identifiable, Sendable {
    let storyId: String
    let title: String
    let shortTitle: String?
    let takeaway: String
    let category: String
    let sourcesCount: Int

    var id: String { storyId }

    var displayShortTitle: String {
        if let custom = shortTitle?.trimmingCharacters(in: .whitespacesAndNewlines), !custom.isEmpty {
            return custom
        }
        return title
    }

    var deepLinkURL: URL {
        URL(string: "ecuadornews://story/\(storyId)") ?? URL(string: "ecuadornews://briefing")!
    }

    enum CodingKeys: String, CodingKey {
        case storyId = "story_id"
        case title
        case shortTitle = "short_title"
        case takeaway
        case category
        case sourcesCount = "sources_count"
    }
}

// MARK: - Timeline Entry & Provider

struct EcuadorNewsEntry: TimelineEntry, @unchecked Sendable {
    let date: Date
    let topStory: WidgetStory
    let heroImage: UIImage?
    let briefing: WidgetBriefing
    let updatedTimeEC: String

    static var placeholder: EcuadorNewsEntry {
        EcuadorNewsEntry(
            date: .now,
            topStory: WidgetStory(
                storyId: "placeholder",
                title: "Las noticias más importantes de Ecuador en tiempo real",
                category: "Actualidad",
                geoTag: "Ecuador",
                isEcuadorFocused: true,
                importanceScore: 95,
                isBreaking: true,
                sourcesCount: 4,
                imageUrl: nil,
                leadSource: "EcuadorNews",
                oneLiner: "Resumen curado de 16 medios ecuatorianos con Gemini IA.",
                widgetHeadline: "Las noticias clave de Ecuador en vivo",
                widgetSummary: "Resumen curado de 16 medios ecuatorianos con contexto claro de Gemini IA.",
                summarySource: "gemini",
                updatedAt: ""
            ),
            heroImage: nil,
            briefing: WidgetBriefing(
                edition: "tarde",
                headline: "Resumen de Ecuador hoy",
                intro: "Las claves más relevantes del día seleccionadas entre medios nacionales y locales.",
                generatedBy: "gemini",
                highlights: [
                    WidgetBriefingItem(storyId: "p1", title: "Titular principal de Ecuador hoy", shortTitle: "Titular principal de Ecuador hoy", takeaway: "", category: "Nacional", sourcesCount: 4),
                    WidgetBriefingItem(storyId: "p2", title: "Actualización de movilidad y alertas en ciudades", shortTitle: "Movilidad y alertas en ciudades de Ecuador", takeaway: "", category: "Sociedad", sourcesCount: 3),
                    WidgetBriefingItem(storyId: "p3", title: "Economía y decisiones clave de la jornada", shortTitle: "Economía y decisiones clave de la jornada", takeaway: "", category: "Economía", sourcesCount: 2),
                ]
            ),
            updatedTimeEC: "En vivo"
        )
    }
}

struct EcuadorNewsTimelineProvider: TimelineProvider {
    private static let baseURL = "https://zypherec.github.io/EcuadorNews"

    func placeholder(in context: Context) -> EcuadorNewsEntry {
        .placeholder
    }

    func getSnapshot(in context: Context, completion: @escaping @Sendable (EcuadorNewsEntry) -> Void) {
        if context.isPreview {
            completion(.placeholder)
            return
        }
        Task {
            let entry = await fetchEntry()
            completion(entry)
        }
    }

    func getTimeline(in context: Context, completion: @escaping @Sendable (Timeline<EcuadorNewsEntry>) -> Void) {
        Task {
            let entry = await fetchEntry()
            let nextRefresh = Calendar.current.date(byAdding: .minute, value: 30, to: .now) ?? .now.addingTimeInterval(1800)
            completion(Timeline(entries: [entry], policy: .after(nextRefresh)))
        }
    }

    private func fetchEntry() async -> EcuadorNewsEntry {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 10
        config.requestCachePolicy = .reloadIgnoringLocalCacheData
        let session = URLSession(configuration: config)

        guard let storiesURL = URL(string: "\(Self.baseURL)/stories.json"),
              let briefingURL = URL(string: "\(Self.baseURL)/briefing.json") else {
            return .placeholder
        }

        async let storiesReq = try? session.data(from: storiesURL)
        async let briefingReq = try? session.data(from: briefingURL)

        let decoder = JSONDecoder()
        var topStory = EcuadorNewsEntry.placeholder.topStory
        var updatedLabel = "En vivo"

        if let (storiesData, _) = await storiesReq,
           let envelope = try? decoder.decode(WidgetStoriesEnvelope.self, from: storiesData) {
            let sorted = envelope.stories.sorted { lhs, rhs in
                if lhs.isEcuadorFocused != rhs.isEcuadorFocused {
                    return lhs.isEcuadorFocused
                }
                return lhs.importanceScore > rhs.importanceScore
            }
            if let best = sorted.first {
                topStory = best
            }
            updatedLabel = formatHourEC(isoString: envelope.generatedAt)
        }

        var briefing = EcuadorNewsEntry.placeholder.briefing
        if let (briefingData, _) = await briefingReq,
           let decoded = try? decoder.decode(WidgetBriefing.self, from: briefingData) {
            briefing = decoded
        }

        var heroImage: UIImage?
        if let imgStr = topStory.imageUrl,
           let imgURL = URL(string: imgStr),
           let (imgData, _) = try? await session.data(from: imgURL),
           let rawImg = UIImage(data: imgData) {
            heroImage = downsample(rawImg, maxDimension: 520)
        }

        return EcuadorNewsEntry(
            date: .now,
            topStory: topStory,
            heroImage: heroImage,
            briefing: briefing,
            updatedTimeEC: updatedLabel
        )
    }

    private func downsample(_ image: UIImage, maxDimension: CGFloat) -> UIImage {
        let size = image.size
        let longest = max(size.width, size.height)
        guard longest > maxDimension, longest > 0 else { return image }
        let scale = maxDimension / longest
        let targetSize = CGSize(width: size.width * scale, height: size.height * scale)
        let renderer = UIGraphicsImageRenderer(size: targetSize)
        return renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: targetSize))
        }
    }

    private func formatHourEC(isoString: String) -> String {
        let iso = ISO8601DateFormatter()
        iso.formatOptions = [.withInternetDateTime]
        guard let dt = iso.date(from: isoString) else { return "En vivo" }
        let df = DateFormatter()
        df.timeZone = TimeZone(identifier: "America/Guayaquil") ?? TimeZone(secondsFromGMT: -5 * 3600)
        df.dateFormat = "HH:mm"
        return "\(df.string(from: dt)) EC"
    }
}

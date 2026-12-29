import Foundation
import ImageIO
import UIKit
import WidgetKit

// MARK: - Lightweight Feed Models for WidgetKit

struct WidgetCompactEnvelope: Codable, Sendable {
    let generatedAt: String
    let topStory: WidgetStory?
    let briefing: WidgetBriefing?

    enum CodingKeys: String, CodingKey {
        case generatedAt = "generated_at"
        case topStory = "top_story"
        case briefing
    }
}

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

// MARK: - On-Disk Widget Cache (prevents ever falling back to placeholder on 3G timeouts)

private struct WidgetCachedPayload: Codable, Sendable {
    let topStory: WidgetStory
    let briefing: WidgetBriefing
    let updatedTimeEC: String
    let cachedImageURL: String?
}

private enum WidgetDiskCache {
    private static var cacheDir: URL? {
        FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first
    }

    private static var payloadURL: URL? {
        cacheDir?.appendingPathComponent("ecuadornews_widget_cache.json")
    }

    private static var imageURL: URL? {
        cacheDir?.appendingPathComponent("ecuadornews_widget_hero.jpg")
    }

    static func save(topStory: WidgetStory, briefing: WidgetBriefing, updatedTimeEC: String, heroImage: UIImage?) {
        guard let payloadURL else { return }
        let payload = WidgetCachedPayload(
            topStory: topStory,
            briefing: briefing,
            updatedTimeEC: updatedTimeEC,
            cachedImageURL: topStory.imageUrl
        )
        if let data = try? JSONEncoder().encode(payload) {
            try? data.write(to: payloadURL, options: .atomic)
        }
        if let heroImage, let imageURL, let jpeg = heroImage.jpegData(compressionQuality: 0.82) {
            try? jpeg.write(to: imageURL, options: .atomic)
        }
    }

    static func load() -> EcuadorNewsEntry? {
        guard let payloadURL,
              let data = try? Data(contentsOf: payloadURL),
              let payload = try? JSONDecoder().decode(WidgetCachedPayload.self, from: data) else {
            return nil
        }
        var heroImage: UIImage?
        if let imageURL, let imgData = try? Data(contentsOf: imageURL) {
            heroImage = UIImage(data: imgData)
        }
        return EcuadorNewsEntry(
            date: .now,
            topStory: payload.topStory,
            heroImage: heroImage,
            briefing: payload.briefing,
            updatedTimeEC: payload.updatedTimeEC
        )
    }

    static func loadHeroImageIfMatching(urlString: String?) -> UIImage? {
        guard let urlString,
              let payloadURL,
              let data = try? Data(contentsOf: payloadURL),
              let payload = try? JSONDecoder().decode(WidgetCachedPayload.self, from: data),
              payload.cachedImageURL == urlString,
              let imageURL,
              let imgData = try? Data(contentsOf: imageURL) else {
            return nil
        }
        return UIImage(data: imgData)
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
        WidgetDiskCache.load() ?? .placeholder
    }

    func getSnapshot(in context: Context, completion: @escaping @Sendable (EcuadorNewsEntry) -> Void) {
        if context.isPreview {
            completion(WidgetDiskCache.load() ?? .placeholder)
            return
        }
        Task {
            let (entry, _) = await fetchEntry()
            completion(entry)
        }
    }

    func getTimeline(in context: Context, completion: @escaping @Sendable (Timeline<EcuadorNewsEntry>) -> Void) {
        Task {
            let (entry, succeeded) = await fetchEntry()
            // Retry quickly (5 min) if network failed; otherwise refresh every 30 min
            let minutes = succeeded ? 30 : 5
            let nextRefresh = Calendar.current.date(byAdding: .minute, value: minutes, to: .now)
                ?? .now.addingTimeInterval(TimeInterval(minutes * 60))
            completion(Timeline(entries: [entry], policy: .after(nextRefresh)))
        }
    }

    private func fetchEntry() async -> (entry: EcuadorNewsEntry, succeeded: Bool) {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 18
        config.timeoutIntervalForResource = 25
        config.requestCachePolicy = .reloadIgnoringLocalCacheData
        let session = URLSession(configuration: config)

        let decoder = JSONDecoder()
        let cached = WidgetDiskCache.load()

        var topStory: WidgetStory?
        var briefing: WidgetBriefing?
        var updatedLabel: String?

        // 1. Primary path: ultra-light widget.json (~3 KB, fast & reliable even on 3G)
        if let widgetURL = URL(string: "\(Self.baseURL)/widget.json"),
           let (data, resp) = try? await session.data(from: widgetURL),
           (resp as? HTTPURLResponse)?.statusCode == 200,
           let compact = try? decoder.decode(WidgetCompactEnvelope.self, from: data) {
            topStory = compact.topStory
            briefing = compact.briefing
            updatedLabel = formatHourEC(isoString: compact.generatedAt)
        }

        // 2. Fallback path: stories.json + briefing.json (for backwards compatibility before widget.json is deployed)
        if topStory == nil || briefing == nil {
            if let storiesURL = URL(string: "\(Self.baseURL)/stories.json"),
               let briefingURL = URL(string: "\(Self.baseURL)/briefing.json") {
                async let storiesReq = try? session.data(from: storiesURL)
                async let briefingReq = try? session.data(from: briefingURL)

                if topStory == nil,
                   let (storiesData, resp) = await storiesReq,
                   (resp as? HTTPURLResponse)?.statusCode == 200,
                   let envelope = try? decoder.decode(WidgetStoriesEnvelope.self, from: storiesData) {
                    let sorted = envelope.stories.sorted { lhs, rhs in
                        if lhs.isEcuadorFocused != rhs.isEcuadorFocused {
                            return lhs.isEcuadorFocused
                        }
                        return lhs.importanceScore > rhs.importanceScore
                    }
                    topStory = sorted.first
                    updatedLabel = formatHourEC(isoString: envelope.generatedAt)
                }

                if briefing == nil,
                   let (briefingData, resp) = await briefingReq,
                   (resp as? HTTPURLResponse)?.statusCode == 200,
                   let decoded = try? decoder.decode(WidgetBriefing.self, from: briefingData) {
                    briefing = decoded
                }
            }
        }

        // If both network paths failed, return cached real entry (never wipe a working widget with placeholder!)
        guard let resolvedStory = topStory ?? cached?.topStory else {
            return (.placeholder, false)
        }
        let resolvedBriefing = briefing ?? cached?.briefing ?? EcuadorNewsEntry.placeholder.briefing
        let resolvedUpdated = updatedLabel ?? cached?.updatedTimeEC ?? "En vivo"
        let gotFreshData = (topStory != nil)

        // Reuse cached hero image if same URL, otherwise fetch & downsample memory-safely with ImageIO
        var heroImage: UIImage? = WidgetDiskCache.loadHeroImageIfMatching(urlString: resolvedStory.imageUrl)
        if heroImage == nil,
           let imgStr = resolvedStory.imageUrl,
           let imgURL = URL(string: imgStr),
           let (imgData, _) = try? await session.data(from: imgURL) {
            heroImage = memorySafeThumbnail(from: imgData, maxPixelSize: 480)
        }
        if heroImage == nil {
            heroImage = cached?.heroImage
        }

        if gotFreshData {
            WidgetDiskCache.save(
                topStory: resolvedStory,
                briefing: resolvedBriefing,
                updatedTimeEC: resolvedUpdated,
                heroImage: heroImage
            )
        }

        let entry = EcuadorNewsEntry(
            date: .now,
            topStory: resolvedStory,
            heroImage: heroImage,
            briefing: resolvedBriefing,
            updatedTimeEC: resolvedUpdated
        )
        return (entry, gotFreshData)
    }

    /// Uses ImageIO to decode directly to a small thumbnail without allocating a full 4K bitmap in WidgetKit's 30MB RAM budget.
    private func memorySafeThumbnail(from data: Data, maxPixelSize: Int) -> UIImage? {
        let cfData = data as CFData
        let sourceOptions: [CFString: Any] = [kCGImageSourceShouldCache: false]
        guard let source = CGImageSourceCreateWithData(cfData, sourceOptions as CFDictionary) else {
            return nil
        }
        let thumbOptions: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixelSize,
        ]
        guard let cgImage = CGImageSourceCreateThumbnailAtIndex(source, 0, thumbOptions as CFDictionary) else {
            return nil
        }
        return UIImage(cgImage: cgImage)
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

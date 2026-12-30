import Foundation
import SwiftUI

// MARK: - Grok X Pulse Contract (matches feeds/x_feed.json v1.0 & v2.0)

struct XPulseFeedResponse: Codable, Sendable {
    let schemaVersion: String?
    let generatedAt: String
    let source: String?
    let pulse: XPulseSummary?
    let topics: [XPulseTopic]?
    let posts: [XFeedPost]

    var updatedHourLabel: String {
        guard let dt = EditorialDateFormatter.parseISO(generatedAt) else { return "" }
        return EditorialDateFormatter.hourStringEC(from: dt)
    }

    var resolvedPulse: XPulseSummary {
        if let pulse, !pulse.headline.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return pulse
        }
        let urgent = posts.first(where: { $0.importance >= 4 }) ?? posts.first
        let headline = urgent.map { String($0.cleanedText.prefix(88)) } ?? "Actualidad en tiempo real en X"
        let quitoCount = posts.filter { $0.kind == "quito_traffic" }.count
        let quitoSummary: String? = quitoCount > 0
            ? "\(quitoCount) \(quitoCount == 1 ? "reporte vial activo" : "reportes viales activos") en Quito."
            : nil
        return XPulseSummary(
            headline: headline,
            summary: "Síntesis en tiempo real de cuentas oficiales y medios verificados de Ecuador.",
            quitoTrafficSummary: quitoSummary
        )
    }

    /// Returns curated grouped v2 topics, or cleanly groups v1 posts as fallback so UI always looks curated.
    var resolvedTopics: [XPulseTopic] {
        if let topics, !topics.isEmpty {
            return topics
        }
        // Graceful fallback when feeds/x_feed.json is still on schema v1.0
        let nonTraffic = posts.filter { $0.kind != "quito_traffic" }
        return nonTraffic.prefix(6).map { post in
            let urgency: String = post.importance >= 5 ? "urgente" : (post.importance >= 4 ? "alta" : "normal")
            let text = post.cleanedText
            let firstSentence = text.components(separatedBy: ". ").first ?? text
            let title = firstSentence.count > 92 ? String(firstSentence.prefix(89)) + "…" : firstSentence
            return XPulseTopic(
                id: "t_\(post.id)",
                title: title,
                summary: text,
                communityPulse: nil,
                urgency: urgency,
                category: post.category ?? "Actualidad",
                city: post.city ?? "Ecuador",
                imageUrl: post.imageUrl,
                postIds: [post.id],
                updatedAt: post.publishedAt
            )
        }
    }

    var postsByID: [String: XFeedPost] {
        Dictionary(uniqueKeysWithValues: posts.map { ($0.id, $0) })
    }

    enum CodingKeys: String, CodingKey {
        case schemaVersion = "schema_version"
        case generatedAt = "generated_at"
        case source
        case pulse
        case topics
        case posts
    }
}

struct XPulseSummary: Codable, Hashable, Sendable {
    let headline: String
    let summary: String
    let quitoTrafficSummary: String?

    enum CodingKeys: String, CodingKey {
        case headline
        case summary
        case quitoTrafficSummary = "quito_traffic_summary"
    }
}

struct XPulseTopic: Codable, Identifiable, Hashable, Sendable {
    let id: String
    let title: String
    let summary: String
    let communityPulse: String?
    let urgency: String?
    let category: String?
    let city: String?
    let imageUrl: String?
    let postIds: [String]
    let updatedAt: String?

    var isUrgent: Bool {
        let u = (urgency ?? "").lowercased()
        return u == "urgente" || u == "breaking" || u == "critical"
    }

    var isHigh: Bool {
        let u = (urgency ?? "").lowercased()
        return u == "alta" || u == "high"
    }

    var displayCategory: String {
        let raw = (category ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        return raw.isEmpty ? "Ecuador" : raw
    }

    var displayCity: String {
        let raw = (city ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        return raw.isEmpty ? "Nacional" : raw
    }

    var resolvedImageURL: URL? {
        guard let imageUrl, !imageUrl.isEmpty else { return nil }
        return URL(string: imageUrl)
    }

    var relativeTimeText: String {
        guard let updatedAt, let dt = EditorialDateFormatter.parseISO(updatedAt) else { return "Reciente" }
        return EditorialDateFormatter.relativeString(from: dt)
    }

    enum CodingKeys: String, CodingKey {
        case id
        case title
        case summary
        case communityPulse = "community_pulse"
        case urgency
        case category
        case city
        case imageUrl = "image_url"
        case postIds = "post_ids"
        case updatedAt = "updated_at"
    }
}

struct XFeedPost: Codable, Identifiable, Hashable, Sendable {
    let id: String
    let kind: String
    let authorName: String
    let authorHandle: String
    let verifiedOfficial: Bool
    let text: String
    let category: String?
    let city: String?
    let corridor: String?
    let lat: Double?
    let lon: Double?
    let url: String
    let imageUrl: String?
    let publishedAt: String
    let importance: Int

    var cleanedText: String {
        let noLinks = text.replacingOccurrences(
            of: #"https?://t\.co/\S+"#,
            with: "",
            options: .regularExpression
        )
        let compactSpaces = noLinks.replacingOccurrences(
            of: #"[ \t]{2,}"#,
            with: " ",
            options: .regularExpression
        )
        let compactBreaks = compactSpaces.replacingOccurrences(
            of: #"\n{3,}"#,
            with: "\n\n",
            options: .regularExpression
        )
        return compactBreaks
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .trimmingCharacters(in: CharacterSet(charactersIn: "| "))
    }

    var initials: String {
        let words = authorName
            .split(whereSeparator: { !$0.isLetter && !$0.isNumber })
            .map(String.init)
        if words.count >= 2 {
            return String((words[0].prefix(1) + words[1].prefix(1))).uppercased()
        }
        return String(authorName.prefix(2)).uppercased()
    }

    var avatarColor: Color {
        let low = "\(authorName) \(authorHandle)".lowercased()
        if low.contains("amt") || low.contains("ecu911") { return .blue }
        if low.contains("riesgos") || low.contains("primicias") { return EditorialTheme.crimson }
        if low.contains("studiofutbol") || low.contains("ole") { return .green }
        if low.contains("universo") || low.contains("comercio") { return .indigo }
        if low.contains("ldu") { return .red }
        return Color(red: 0.16, green: 0.17, blue: 0.22)
    }

    var resolvedURL: URL? { URL(string: url) }

    var resolvedImageURL: URL? {
        guard let imageUrl, !imageUrl.isEmpty else { return nil }
        return URL(string: imageUrl)
    }

    var relativeTimeText: String {
        guard let dt = EditorialDateFormatter.parseISO(publishedAt) else { return "Reciente" }
        return EditorialDateFormatter.relativeString(from: dt)
    }

    enum CodingKeys: String, CodingKey {
        case id
        case kind
        case authorName = "author_name"
        case authorHandle = "author_handle"
        case verifiedOfficial = "verified_official"
        case text
        case category
        case city
        case corridor
        case lat
        case lon
        case url
        case imageUrl = "image_url"
        case publishedAt = "published_at"
        case importance
    }
}

// MARK: - On-Device Quito Corridor Geocoder for Instant Live AMT X Alerts

enum XPulseQuitoGeocoder {
    private static let corridors: [(name: String, patterns: [String], lat: Double, lon: Double)] = [
        ("Av. Simón Bolívar", ["simon bolivar", "simón bolívar"], -0.2065, -78.4580),
        ("Ruta Viva", ["ruta viva"], -0.2145, -78.4140),
        ("Túnel Guayasamín", ["tunel guayasamin", "túnel guayasamín", "guayasamin", "guayasamín"], -0.1947, -78.4638),
        ("Av. Mariscal Sucre", ["mariscal sucre", "occidental", "av. occidental"], -0.1912, -78.5085),
        ("Autopista Gral. Rumiñahui", ["ruminahui", "rumiñahui", "el trebol", "el trébol"], -0.2360, -78.4960),
        ("Av. 6 de Diciembre", ["6 de diciembre", "seis de diciembre"], -0.1720, -78.4800),
        ("Av. Eloy Alfaro", ["eloy alfaro"], -0.1665, -78.4775),
        ("Av. Amazonas", ["av. amazonas", "avenida amazonas"], -0.1775, -78.4865),
        ("Av. De Los Shyris", ["shyris", "de los shyris"], -0.1745, -78.4815),
        ("Av. Naciones Unidas", ["naciones unidas"], -0.1748, -78.4858),
        ("Panamericana Norte", ["panamericana norte", "carapungo", "calderon", "calderón"], -0.1060, -78.4450),
        ("Panamericana Sur", ["panamericana sur", "guamani", "guamaní", "quitumbe"], -0.2960, -78.5470),
        ("Av. Maldonado", ["av. maldonado", "avenida maldonado", "pedro vicente maldonado"], -0.2620, -78.5280),
        ("Av. Patria", ["av. patria", "avenida patria"], -0.2070, -78.4960),
        ("Av. Interoceánica", ["interoceanica", "interoceánica", "cumbaya", "cumbayá", "tumbaco"], -0.2045, -78.4310),
        ("Av. 10 de Agosto", ["10 de agosto", "diez de agosto"], -0.1780, -78.4925),
        ("Av. Prensa", ["av. de la prensa", "avenida de la prensa", "la prensa"], -0.1450, -78.4945),
        ("Redondel del Ciclista", ["redondel del ciclista"], -0.1710, -78.4635),
        ("Av. Oswaldo Guayasamín", ["oswaldo guayasamin", "oswaldo guayasamín"], -0.2030, -78.4420),
        ("Vía Calacalí–Los Bancos", ["calacali", "calacalí", "nanegalito", "los bancos"], 0.0020, -78.5130),
        ("Vía Alóag–Santo Domingo", ["aloag", "alóag"], -0.4660, -78.5870),
    ]

    static func convertTrafficPost(_ post: XFeedPost) -> QuitoTrafficAlert? {
        guard post.kind == "quito_traffic" else { return nil }
        let clean = post.cleanedText
        guard !clean.isEmpty else { return nil }

        // Only surface alerts from last 18 hours
        if let dt = EditorialDateFormatter.parseISO(post.publishedAt),
           Date().timeIntervalSince(dt) > 18 * 3600 {
            return nil
        }

        let searchBlob = "\(post.corridor ?? "") \(clean)"
            .folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "es_EC"))
            .lowercased()

        var resolvedCorridor = (post.corridor ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        var lat = post.lat
        var lon = post.lon

        for entry in corridors {
            if entry.patterns.contains(where: { searchBlob.contains($0) }) {
                if resolvedCorridor.isEmpty { resolvedCorridor = entry.name }
                if lat == nil || lon == nil {
                    lat = entry.lat
                    lon = entry.lon
                }
                break
            }
        }

        guard let finalLat = lat, let finalLon = lon else { return nil }
        let isHigh = post.importance >= 4
            || ["cierre", "siniestro", "accidente", "choque", "volcamiento", "derrumbe"].contains(where: { searchBlob.contains($0) })

        return QuitoTrafficAlert(
            id: "xtr_\(post.id)",
            title: String(clean.prefix(180)),
            summary: clean,
            corridor: resolvedCorridor.isEmpty ? "Quito" : resolvedCorridor,
            latitude: finalLat,
            longitude: finalLon,
            severity: isHigh ? "high" : "medium",
            sourceName: "\(post.authorName) · X",
            publishedAt: post.publishedAt,
            storyId: nil,
            url: post.url
        )
    }

    static func convertServicePost(_ post: XFeedPost) -> QuitoServiceNotice? {
        guard post.kind == "quito_service" else { return nil }
        let clean = post.cleanedText
        guard !clean.isEmpty else { return nil }
        if let dt = EditorialDateFormatter.parseISO(post.publishedAt),
           Date().timeIntervalSince(dt) > 72 * 3600 {
            return nil
        }

        let low = clean.lowercased()
        let isWater = low.contains("agua") || low.contains("epmaps")
        let isPower = low.contains("luz") || low.contains("eléctric") || low.contains("electric") || low.contains("eeq")
        guard isWater || isPower else { return nil }

        return QuitoServiceNotice(
            id: "xsv_\(post.id)",
            service: isWater ? "water" : "power",
            provider: isWater ? "EPMAPS" : "EEQ",
            title: String(clean.prefix(160)),
            summary: clean,
            sourceName: "\(post.authorName) · X",
            publishedAt: post.publishedAt,
            url: post.url
        )
    }
}

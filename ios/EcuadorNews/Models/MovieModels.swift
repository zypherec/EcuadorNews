import Foundation

enum CinemaSection: String, CaseIterable, Identifiable, Hashable {
    case nowPlaying = "En Cartelera"
    case upcoming = "Próximamente"

    var id: String { rawValue }

    var compactLabel: String {
        switch self {
        case .nowPlaying: return "En Cartelera"
        case .upcoming: return "Próximamente"
        }
    }

    var sectionHeading: String {
        switch self {
        case .nowPlaying: return "EN SALAS DE ECUADOR"
        case .upcoming: return "PRÓXIMAMENTE EN CINES"
        }
    }
}

struct MoviesFeedResponse: Codable, Sendable {
    let schemaVersion: String
    let generatedAt: String
    let region: String
    let source: String?
    let nowPlaying: [MovieItem]
    let upcoming: [MovieItem]
    let genres: [String]

    enum CodingKeys: String, CodingKey {
        case schemaVersion = "schema_version"
        case generatedAt = "generated_at"
        case region
        case source
        case nowPlaying = "now_playing"
        case upcoming
        case genres
    }

    var allMovies: [MovieItem] {
        nowPlaying + upcoming
    }
}

struct MovieCastMember: Codable, Identifiable, Hashable, Sendable {
    let name: String
    let character: String
    let profileUrl: String?

    var id: String { "\(name)-\(character)" }

    var resolvedProfileURL: URL? {
        guard let profileUrl, !profileUrl.isEmpty else { return nil }
        return URL(string: profileUrl)
    }

    var initials: String {
        let parts = name.split(separator: " ").prefix(2)
        let letters = parts.compactMap { $0.first }.map(String.init).joined()
        return letters.isEmpty ? "EC" : letters.uppercased()
    }

    enum CodingKeys: String, CodingKey {
        case name
        case character
        case profileUrl = "profile_url"
    }
}

struct MovieItem: Codable, Identifiable, Hashable, Sendable {
    let movieId: Int
    let title: String
    let originalTitle: String
    let tagline: String?
    let overview: String
    let releaseDateEC: String
    let status: String
    let isNewRelease: Bool
    let runtimeMinutes: Int
    let voteAverage: Double
    let voteCount: Int
    let popularity: Double
    let certification: String
    let genres: [String]
    let posterUrl: String?
    let backdropUrl: String?
    let trailerYoutubeKey: String?
    let director: String
    let cast: [MovieCastMember]

    var id: Int { movieId }

    var isUpcoming: Bool {
        status == "upcoming"
    }

    var resolvedPosterURL: URL? {
        guard let posterUrl, !posterUrl.isEmpty else { return nil }
        return URL(string: posterUrl)
    }

    var resolvedBackdropURL: URL? {
        if let backdropUrl, !backdropUrl.isEmpty, let u = URL(string: backdropUrl) {
            return u
        }
        return resolvedPosterURL
    }

    var trailerURL: URL? {
        guard let key = trailerYoutubeKey, !key.isEmpty else { return nil }
        return URL(string: "https://www.youtube.com/watch?v=\(key)")
    }

    var hasRating: Bool {
        voteAverage > 0.1 && voteCount >= 5
    }

    var ratingText: String {
        String(format: "%.1f", voteAverage)
    }

    var runtimeText: String? {
        guard runtimeMinutes > 0 else { return nil }
        let h = runtimeMinutes / 60
        let m = runtimeMinutes % 60
        if h > 0 && m > 0 { return "\(h)h \(m)m" }
        if h > 0 { return "\(h)h" }
        return "\(m)m"
    }

    var releaseDateObject: Date? {
        guard releaseDateEC.count == 10 else { return nil }
        let df = DateFormatter()
        df.locale = Locale(identifier: "en_US_POSIX")
        df.timeZone = TimeZone(identifier: "America/Guayaquil") ?? TimeZone(secondsFromGMT: -5 * 3600)
        df.dateFormat = "yyyy-MM-dd"
        return df.date(from: releaseDateEC)
    }

    var releaseDateCompactEC: String {
        guard let dt = releaseDateObject else {
            return releaseDateEC.isEmpty ? "Pronto" : releaseDateEC
        }
        let df = DateFormatter()
        df.locale = Locale(identifier: "es_EC")
        df.timeZone = TimeZone(identifier: "America/Guayaquil") ?? TimeZone(secondsFromGMT: -5 * 3600)
        df.dateFormat = "d MMM"
        return df.string(from: dt)
    }

    var releaseDateShortEC: String {
        guard let dt = releaseDateObject else {
            return releaseDateEC.isEmpty ? "Próximamente" : releaseDateEC
        }
        let df = DateFormatter()
        df.locale = Locale(identifier: "es_EC")
        df.timeZone = TimeZone(identifier: "America/Guayaquil") ?? TimeZone(secondsFromGMT: -5 * 3600)
        df.dateFormat = "d MMM yyyy"
        return df.string(from: dt)
    }

    var daysUntilRelease: Int? {
        guard let dt = releaseDateObject else { return nil }
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "America/Guayaquil") ?? TimeZone(secondsFromGMT: -5 * 3600)!
        let startToday = cal.startOfDay(for: .now)
        let startRel = cal.startOfDay(for: dt)
        return cal.dateComponents([.day], from: startToday, to: startRel).day
    }

    var badgeText: String {
        if isUpcoming {
            if let days = daysUntilRelease, days > 0 {
                return days == 1 ? "Estrena mañana" : "En \(days) días"
            }
            return "Próximamente"
        }
        return isNewRelease ? "Estreno" : "En salas"
    }

    enum CodingKeys: String, CodingKey {
        case movieId = "movie_id"
        case title
        case originalTitle = "original_title"
        case tagline
        case overview
        case releaseDateEC = "release_date_ec"
        case status
        case isNewRelease = "is_new_release"
        case runtimeMinutes = "runtime_minutes"
        case voteAverage = "vote_average"
        case voteCount = "vote_count"
        case popularity
        case certification
        case genres
        case posterUrl = "poster_url"
        case backdropUrl = "backdrop_url"
        case trailerYoutubeKey = "trailer_youtube_key"
        case director
        case cast
    }
}

import Foundation
import Observation
import UserNotifications

@MainActor
@Observable
final class MovieReminderManager {
    static let shared = MovieReminderManager()

    private static let remindedKey = "EcuadorNews.remindedMovieIDs"
    private let center = UNUserNotificationCenter.current()

    var remindedMovieIDs: Set<Int> = []
    var lastStatusMessage: String?

    private init() {
        let saved = UserDefaults.standard.array(forKey: Self.remindedKey) as? [Int] ?? []
        remindedMovieIDs = Set(saved)
    }

    func isReminded(_ movieId: Int) -> Bool {
        remindedMovieIDs.contains(movieId)
    }

    func toggleReminder(for movie: MovieItem) async {
        let notifId = "ecuadornews.movie.release.\(movie.movieId)"
        if remindedMovieIDs.contains(movie.movieId) {
            center.removePendingNotificationRequests(withIdentifiers: [notifId])
            remindedMovieIDs.remove(movie.movieId)
            persist()
            lastStatusMessage = "Aviso cancelado para \(movie.title)."
            return
        }

        let granted = (try? await center.requestAuthorization(options: [.alert, .sound, .badge])) ?? false
        guard granted else {
            lastStatusMessage = "Activa las notificaciones de EcuadorNews en Ajustes de iOS."
            return
        }

        let content = UNMutableNotificationContent()
        content.title = "Hoy estrena en Ecuador: \(movie.title)"
        content.body = "Ya disponible en cartelera. Revisa horarios en Supercines o Multicines desde EcuadorNews."
        content.sound = .default

        var cal = Calendar(identifier: .gregorian)
        let tz = TimeZone(identifier: "America/Guayaquil") ?? TimeZone(secondsFromGMT: -5 * 3600)!
        cal.timeZone = tz

        let trigger: UNNotificationTrigger
        if let releaseDate = movie.releaseDateObject, releaseDate > .now {
            var comps = cal.dateComponents([.year, .month, .day], from: releaseDate)
            comps.hour = 9
            comps.minute = 0
            comps.timeZone = tz
            trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
        } else {
            // Fallback if exact future date is today or TBD
            trigger = UNTimeIntervalNotificationTrigger(timeInterval: 10, repeats: false)
        }

        let req = UNNotificationRequest(identifier: notifId, content: content, trigger: trigger)
        do {
            try await center.add(req)
            remindedMovieIDs.insert(movie.movieId)
            persist()
            lastStatusMessage = "Te avisaremos el \(movie.releaseDateShortEC) a las 09:00 EC."
        } catch {
            lastStatusMessage = "No se pudo programar el recordatorio."
        }
    }

    private func persist() {
        UserDefaults.standard.set(Array(remindedMovieIDs), forKey: Self.remindedKey)
    }
}

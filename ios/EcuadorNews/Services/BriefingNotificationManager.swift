import Foundation
import Observation
import UserNotifications

@MainActor
@Observable
final class BriefingNotificationManager: NSObject, UNUserNotificationCenterDelegate {
    static let shared = BriefingNotificationManager()

    private static let morningEnabledKey = "EcuadorNews.notif.morningEnabled"
    private static let morningMinutesKey = "EcuadorNews.notif.morningMinutes"
    private static let eveningEnabledKey = "EcuadorNews.notif.eveningEnabled"
    private static let eveningMinutesKey = "EcuadorNews.notif.eveningMinutes"

    private static let morningIdentifier = "ec.ecuadornews.briefing.morning"
    private static let eveningIdentifier = "ec.ecuadornews.briefing.evening"
    private static let testIdentifier = "ec.ecuadornews.briefing.test"

    var morningEnabled: Bool
    var morningDate: Date
    var eveningEnabled: Bool
    var eveningDate: Date
    var permissionDenied: Bool = false
    var feedbackMessage: String?

    /// Invoked when the user taps a Briefing notification so RootAdaptiveView jumps straight to the Briefing tab.
    var onOpenBriefingRequested: (() -> Void)?

    private override init() {
        let defaults = UserDefaults.standard
        self.morningEnabled = defaults.bool(forKey: Self.morningEnabledKey)
        self.eveningEnabled = defaults.bool(forKey: Self.eveningEnabledKey)

        let morningMins = defaults.object(forKey: Self.morningMinutesKey) as? Int ?? (7 * 60 + 30) // 07:30
        let eveningMins = defaults.object(forKey: Self.eveningMinutesKey) as? Int ?? (20 * 60)     // 20:00

        self.morningDate = Self.dateFromMinutes(morningMins)
        self.eveningDate = Self.dateFromMinutes(eveningMins)

        super.init()
        UNUserNotificationCenter.current().delegate = self
    }

    func applyChanges() async {
        feedbackMessage = nil
        persistPreferences()

        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [Self.morningIdentifier, Self.eveningIdentifier])

        guard morningEnabled || eveningEnabled else {
            permissionDenied = false
            return
        }

        let granted = await ensureAuthorization()
        guard granted else {
            morningEnabled = false
            eveningEnabled = false
            persistPreferences()
            permissionDenied = true
            feedbackMessage = "Activa las notificaciones para EcuadorNews en Configuración de tu iPhone."
            return
        }

        permissionDenied = false

        if morningEnabled {
            await scheduleDaily(
                id: Self.morningIdentifier,
                date: morningDate,
                title: "Buenos días · Briefing de Ecuador",
                body: "Tu resumen matutino con Gemini IA está listo para leer o escuchar en 2 minutos."
            )
        }

        if eveningEnabled {
            await scheduleDaily(
                id: Self.eveningIdentifier,
                date: eveningDate,
                title: "Cierre del día en Ecuador",
                body: "Revisa las historias más importantes de hoy y cómo las cubrió cada medio."
            )
        }
    }

    func scheduleTestNotification() async {
        feedbackMessage = nil
        let granted = await ensureAuthorization()
        guard granted else {
            permissionDenied = true
            feedbackMessage = "Activa las notificaciones para EcuadorNews en Configuración de tu iPhone."
            return
        }

        let content = UNMutableNotificationContent()
        content.title = "Briefing de Ecuador listo"
        content.body = "Toca para abrir el resumen ejecutivo y escuchar las claves del día."
        content.sound = .default
        content.userInfo = ["open_tab": "briefing"]

        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 5, repeats: false)
        let req = UNNotificationRequest(identifier: Self.testIdentifier, content: content, trigger: trigger)
        try? await UNUserNotificationCenter.current().add(req)
        feedbackMessage = "Notificación de prueba programada (llega en 5 segundos)."
    }

    private func ensureAuthorization() async -> Bool {
        let center = UNUserNotificationCenter.current()
        let settings = await center.notificationSettings()
        switch settings.authorizationStatus {
        case .authorized, .provisional, .ephemeral:
            return true
        case .notDetermined:
            return (try? await center.requestAuthorization(options: [.alert, .sound, .badge])) ?? false
        case .denied:
            return false
        @unknown default:
            return false
        }
    }

    private func scheduleDaily(id: String, date: Date, title: String, body: String) async {
        let comps = Calendar.current.dateComponents([.hour, .minute], from: date)
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        content.userInfo = ["open_tab": "briefing"]

        let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: true)
        let req = UNNotificationRequest(identifier: id, content: content, trigger: trigger)
        try? await UNUserNotificationCenter.current().add(req)
    }

    private func persistPreferences() {
        let defaults = UserDefaults.standard
        defaults.set(morningEnabled, forKey: Self.morningEnabledKey)
        defaults.set(eveningEnabled, forKey: Self.eveningEnabledKey)
        defaults.set(Self.minutesFromDate(morningDate), forKey: Self.morningMinutesKey)
        defaults.set(Self.minutesFromDate(eveningDate), forKey: Self.eveningMinutesKey)
    }

    private static func minutesFromDate(_ date: Date) -> Int {
        let c = Calendar.current.dateComponents([.hour, .minute], from: date)
        return (c.hour ?? 7) * 60 + (c.minute ?? 0)
    }

    private static func dateFromMinutes(_ totalMinutes: Int) -> Date {
        let hour = max(0, min(23, totalMinutes / 60))
        let minute = max(0, min(59, totalMinutes % 60))
        var comps = Calendar.current.dateComponents([.year, .month, .day], from: .now)
        comps.hour = hour
        comps.minute = minute
        return Calendar.current.date(from: comps) ?? .now
    }

    // MARK: - UNUserNotificationCenterDelegate

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        [.banner, .sound]
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse
    ) async {
        let openTab = response.notification.request.content.userInfo["open_tab"] as? String
        if openTab == "briefing" {
            await MainActor.run {
                self.onOpenBriefingRequested?()
            }
        }
    }
}

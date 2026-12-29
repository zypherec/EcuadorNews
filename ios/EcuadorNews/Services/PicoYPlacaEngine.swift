import Foundation
import Observation
import UserNotifications

struct PicoYPlacaStatus: Sendable {
    let dayName: String
    let restrictedDigitsToday: [Int]
    let isWeekendOrHoliday: Bool
    let holidayName: String?
    let isUserExemptEV: Bool
    let isUserRestrictedToday: Bool
    let isRestrictionWindowActiveNow: Bool
    let headline: String
    let subtitle: String
    let stripLabel: String
}

@MainActor
@Observable
final class PicoYPlacaEngine {
    static let shared = PicoYPlacaEngine()

    private static let isEVKey = "EcuadorNews.quito.isEV"
    private static let plateDigitKey = "EcuadorNews.quito.plateDigit"
    private static let notifyEnabledKey = "EcuadorNews.quito.picoNotifyEnabled"

    private let center = UNUserNotificationCenter.current()

    /// 100% Electric Vehicle exemption (permanently exempt under AMT Quito ordinance).
    var isElectricVehicle: Bool {
        didSet {
            UserDefaults.standard.set(isElectricVehicle, forKey: Self.isEVKey)
            Task { await syncNotifications() }
        }
    }

    /// Last digit of plate (0...9) used when not in EV mode.
    var plateDigit: Int {
        didSet {
            UserDefaults.standard.set(plateDigit, forKey: Self.plateDigitKey)
            Task { await syncNotifications() }
        }
    }

    /// Daily local reminder (20:00 eve + 06:30 morning) on user's restricted weekday (auto-disabled for EV).
    var dailyReminderEnabled: Bool {
        didSet {
            UserDefaults.standard.set(dailyReminderEnabled, forKey: Self.notifyEnabledKey)
            Task { await syncNotifications() }
        }
    }

    /// Official Ecuador + Quito national & local holidays (2026–2028) where Pico y Placa does not apply.
    private static let holidays: [String: String] = [
        "2026-01-01": "Año Nuevo",
        "2026-02-16": "Carnaval",
        "2026-02-17": "Carnaval",
        "2026-04-03": "Viernes Santo",
        "2026-05-01": "Día del Trabajo",
        "2026-05-25": "Batalla de Pichincha",
        "2026-08-10": "Primer Grito de Independencia",
        "2026-10-09": "Independencia de Guayaquil",
        "2026-11-02": "Día de los Difuntos",
        "2026-11-03": "Independencia de Cuenca",
        "2026-12-06": "Fundación de Quito",
        "2026-12-07": "Fundación de Quito (puente)",
        "2026-12-25": "Navidad",
        "2027-01-01": "Año Nuevo",
        "2027-02-08": "Carnaval",
        "2027-02-09": "Carnaval",
        "2027-03-26": "Viernes Santo",
        "2027-05-01": "Día del Trabajo",
        "2027-05-24": "Batalla de Pichincha",
        "2027-08-09": "Primer Grito de Independencia",
        "2027-10-08": "Independencia de Guayaquil",
        "2027-11-02": "Día de los Difuntos",
        "2027-11-03": "Independencia de Cuenca",
        "2027-12-06": "Fundación de Quito",
        "2027-12-25": "Navidad",
        "2028-01-01": "Año Nuevo",
    ]

    private init() {
        if UserDefaults.standard.object(forKey: Self.isEVKey) == nil {
            self.isElectricVehicle = false
        } else {
            self.isElectricVehicle = UserDefaults.standard.bool(forKey: Self.isEVKey)
        }
        self.plateDigit = UserDefaults.standard.object(forKey: Self.plateDigitKey) as? Int ?? 4
        self.dailyReminderEnabled = UserDefaults.standard.bool(forKey: Self.notifyEnabledKey)
    }

    func evaluate(at date: Date = .now) -> PicoYPlacaStatus {
        let tz = TimeZone(identifier: "America/Guayaquil") ?? TimeZone(secondsFromGMT: -5 * 3600)!
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = tz

        let weekday = cal.component(.weekday, from: date) // 1=Sun, 2=Mon...7=Sat
        let hour = cal.component(.hour, from: date)
        let minute = cal.component(.minute, from: date)
        let minutesOfDay = hour * 60 + minute

        let df = DateFormatter()
        df.locale = Locale(identifier: "en_US_POSIX")
        df.timeZone = tz
        df.dateFormat = "yyyy-MM-dd"
        let dateKey = df.string(from: date)
        let holidayName = Self.holidays[dateKey]

        let dayNames = ["", "Domingo", "Lunes", "Martes", "Miércoles", "Jueves", "Viernes", "Sábado"]
        let dayName = dayNames[weekday]

        let digits: [Int]
        switch weekday {
        case 2: digits = [1, 2]
        case 3: digits = [3, 4]
        case 4: digits = [5, 6]
        case 5: digits = [7, 8]
        case 6: digits = [9, 0]
        default: digits = []
        }

        let isFreeDay = digits.isEmpty || holidayName != nil
        let digitsText = digits.map(String.init).joined(separator: " y ")

        // Official AMT Quito windows: 06:00-09:30 (360..570) and 16:00-20:00 (960..1200)
        let inMorning = minutesOfDay >= 360 && minutesOfDay < 570
        let inEvening = minutesOfDay >= 960 && minutesOfDay < 1200
        let inWindow = !isFreeDay && (inMorning || inEvening)

        if isElectricVehicle {
            let refNote: String
            if let hol = holidayName {
                refNote = "Feriado (\(hol)): libre circulación en todo Quito."
            } else if digits.isEmpty {
                refNote = "Fin de semana: libre circulación en todo Quito."
            } else {
                refNote = "Exento por normativa AMT. Hoy \(dayName.lowercased()) aplican dígitos \(digitsText) (06:00–09:30 y 16:00–20:00)."
            }
            let strip = isFreeDay ? "⚡ EV libre · Libre circulación" : "⚡ Auto EV exento · Hoy: \(digitsText)"
            return PicoYPlacaStatus(
                dayName: dayName,
                restrictedDigitsToday: isFreeDay ? [] : digits,
                isWeekendOrHoliday: isFreeDay,
                holidayName: holidayName,
                isUserExemptEV: true,
                isUserRestrictedToday: false,
                isRestrictionWindowActiveNow: false,
                headline: "Auto 100% eléctrico (EV) — Circulación libre 24/7",
                subtitle: refNote,
                stripLabel: strip
            )
        }

        if isFreeDay {
            let reason = holidayName.map { "Feriado (\($0))" } ?? "Fin de semana"
            return PicoYPlacaStatus(
                dayName: dayName,
                restrictedDigitsToday: [],
                isWeekendOrHoliday: true,
                holidayName: holidayName,
                isUserExemptEV: false,
                isUserRestrictedToday: false,
                isRestrictionWindowActiveNow: false,
                headline: "Libre circulación hoy en Quito",
                subtitle: "\(reason): no aplica Pico y Placa para ningún dígito.",
                stripLabel: "Placa \(plateDigit): Libre hoy (\(reason))"
            )
        }

        let userRestricted = digits.contains(plateDigit)
        if userRestricted {
            let windowDetail: String
            if inMorning {
                windowDetail = "Franja activa ahora hasta las 09:30 (luego 16:00–20:00)."
            } else if inEvening {
                windowDetail = "Franja activa ahora hasta las 20:00."
            } else if minutesOfDay < 360 {
                windowDetail = "Inicia hoy a las 06:00–09:30 y 16:00–20:00."
            } else if minutesOfDay < 960 {
                windowDetail = "Próxima franja hoy de 16:00 a 20:00."
            } else {
                windowDetail = "Las franjas de hoy ya terminaron — circulación libre."
            }
            return PicoYPlacaStatus(
                dayName: dayName,
                restrictedDigitsToday: digits,
                isWeekendOrHoliday: false,
                holidayName: nil,
                isUserExemptEV: false,
                isUserRestrictedToday: true,
                isRestrictionWindowActiveNow: inWindow,
                headline: "Tu placa (\(plateDigit)) tiene restricción hoy",
                subtitle: windowDetail,
                stripLabel: inWindow ? "Placa \(plateDigit): Restricción ACTIVA" : "Placa \(plateDigit): Restricción hoy"
            )
        } else {
            let userDay = restrictedDayName(for: plateDigit)
            return PicoYPlacaStatus(
                dayName: dayName,
                restrictedDigitsToday: digits,
                isWeekendOrHoliday: false,
                holidayName: nil,
                isUserExemptEV: false,
                isUserRestrictedToday: false,
                isRestrictionWindowActiveNow: false,
                headline: "Tu placa (\(plateDigit)) circula libre hoy",
                subtitle: "Tu día de restricción es el \(userDay). Hoy \(dayName.lowercased()) restringen \(digitsText).",
                stripLabel: "Placa \(plateDigit): Circula libre hoy"
            )
        }
    }

    func restrictedDayName(for digit: Int) -> String {
        switch digit {
        case 1, 2: return "Lunes"
        case 3, 4: return "Martes"
        case 5, 6: return "Miércoles"
        case 7, 8: return "Jueves"
        default: return "Viernes"
        }
    }

    struct UpcomingHoliday: Sendable {
        let name: String
        let dateText: String
        let daysAway: Int
    }

    /// Returns the next official Ecuador / Quito holiday within the next 45 days.
    func nextUpcomingHoliday(from date: Date = .now, withinDays: Int = 45) -> UpcomingHoliday? {
        let tz = TimeZone(identifier: "America/Guayaquil") ?? TimeZone(secondsFromGMT: -5 * 3600)!
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = tz

        let inDF = DateFormatter()
        inDF.locale = Locale(identifier: "en_US_POSIX")
        inDF.timeZone = tz
        inDF.dateFormat = "yyyy-MM-dd"

        let outDF = DateFormatter()
        outDF.locale = Locale(identifier: "es_EC")
        outDF.timeZone = tz
        outDF.dateFormat = "d 'de' MMMM"

        let startToday = cal.startOfDay(for: date)
        var best: (days: Int, name: String, dt: Date)?

        for (key, name) in Self.holidays {
            guard let dt = inDF.date(from: key) else { continue }
            let startHol = cal.startOfDay(for: dt)
            let days = cal.dateComponents([.day], from: startToday, to: startHol).day ?? -1
            if days >= 0 && days <= withinDays {
                if best == nil || days < best!.days {
                    best = (days, name, dt)
                }
            }
        }

        guard let best else { return nil }
        return UpcomingHoliday(
            name: best.name,
            dateText: outDF.string(from: best.dt),
            daysAway: best.days
        )
    }

    private func restrictedWeekdayNumber(for digit: Int) -> Int {
        switch digit {
        case 1, 2: return 2 // Mon
        case 3, 4: return 3 // Tue
        case 5, 6: return 4 // Wed
        case 7, 8: return 5 // Thu
        default: return 6   // Fri
        }
    }

    func syncNotifications() async {
        let ids = ["ecuadornews.pico.eve", "ecuadornews.pico.morning"]
        center.removePendingNotificationRequests(withIdentifiers: ids)

        guard dailyReminderEnabled, !isElectricVehicle else { return }
        let granted = (try? await center.requestAuthorization(options: [.alert, .sound, .badge])) ?? false
        guard granted else { return }

        let tz = TimeZone(identifier: "America/Guayaquil") ?? TimeZone(secondsFromGMT: -5 * 3600)!
        let targetWeekday = restrictedWeekdayNumber(for: plateDigit)
        let eveWeekday = targetWeekday == 1 ? 7 : targetWeekday - 1
        let dayLabel = restrictedDayName(for: plateDigit)

        // Evening before at 20:00 EC
        var eveComps = DateComponents()
        eveComps.weekday = eveWeekday
        eveComps.hour = 20
        eveComps.minute = 0
        eveComps.timeZone = tz

        let eveContent = UNMutableNotificationContent()
        eveContent.title = "Mañana tienes Pico y Placa en Quito"
        eveContent.body = "Tu placa terminada en \(plateDigit) tiene restricción el \(dayLabel) (06:00–09:30 y 16:00–20:00)."
        eveContent.sound = .default

        // Morning of at 06:30 EC
        var mornComps = DateComponents()
        mornComps.weekday = targetWeekday
        mornComps.hour = 6
        mornComps.minute = 30
        mornComps.timeZone = tz

        let mornContent = UNMutableNotificationContent()
        mornContent.title = "Hoy tienes Pico y Placa (dígito \(plateDigit))"
        mornContent.body = "Recuerda: restricción en Quito de 06:00 a 09:30 y de 16:00 a 20:00."
        mornContent.sound = .default

        try? await center.add(UNNotificationRequest(
            identifier: "ecuadornews.pico.eve",
            content: eveContent,
            trigger: UNCalendarNotificationTrigger(dateMatching: eveComps, repeats: true)
        ))
        try? await center.add(UNNotificationRequest(
            identifier: "ecuadornews.pico.morning",
            content: mornContent,
            trigger: UNCalendarNotificationTrigger(dateMatching: mornComps, repeats: true)
        ))
    }
}

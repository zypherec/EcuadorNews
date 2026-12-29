import SwiftUI

enum EditorialTheme {
    /// Signature Apple News editorial crimson (#FA2D48)
    static let crimson = Color(red: 250 / 255, green: 45 / 255, blue: 72 / 255)
    static let crimsonSoft = crimson.opacity(0.12)

    static let pageBackground = Color(uiColor: .systemGroupedBackground)
    static let cardSurface = Color(uiColor: .secondarySystemGroupedBackground)

    static func serifTitle(_ size: CGFloat, weight: Font.Weight = .bold) -> Font {
        .system(size: size, weight: weight, design: .serif)
    }

    static func categoryGradient(for category: String) -> LinearGradient {
        let colors: [Color]
        switch category {
        case "Seguridad":
            colors = [Color(red: 0.14, green: 0.12, blue: 0.28), Color(red: 0.45, green: 0.08, blue: 0.14)]
        case "Sociedad":
            colors = [Color(red: 0.08, green: 0.27, blue: 0.42), Color(red: 0.07, green: 0.16, blue: 0.24)]
        case "Economía":
            colors = [Color(red: 0.04, green: 0.32, blue: 0.25), Color(red: 0.07, green: 0.16, blue: 0.22)]
        case "Política":
            colors = [Color(red: 0.16, green: 0.20, blue: 0.38), Color(red: 0.28, green: 0.12, blue: 0.28)]
        case "Deportes":
            colors = [Color(red: 0.10, green: 0.30, blue: 0.62), Color(red: 0.05, green: 0.24, blue: 0.16)]
        case "Internacional":
            colors = [Color(red: 0.22, green: 0.13, blue: 0.42), Color(red: 0.08, green: 0.10, blue: 0.22)]
        case "Tecnología":
            colors = [Color(red: 0.07, green: 0.28, blue: 0.50), Color(red: 0.18, green: 0.15, blue: 0.44)]
        case "Motor & EVs":
            colors = [Color(red: 0.05, green: 0.42, blue: 0.39), Color(red: 0.07, green: 0.20, blue: 0.24)]
        default:
            colors = [Color(red: 0.18, green: 0.20, blue: 0.26), Color(red: 0.10, green: 0.11, blue: 0.15)]
        }
        return LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    static func publisherColor(for sourceName: String) -> Color {
        switch sourceName.lowercased() {
        case let s where s.contains("primicias"): return crimson
        case let s where s.contains("ecuavisa"): return .blue
        case let s where s.contains("teleamazonas"): return .orange
        case let s where s.contains("metro"): return .green
        case let s where s.contains("pichincha"): return .pink
        case let s where s.contains("tc"): return .indigo
        case let s where s.contains("studiofutbol") || s.contains("olé") || s.contains("ole"): return .green
        case let s where s.contains("espn") || s.contains("marca") || s.contains("bbc"): return crimson
        case let s where s.contains("xataka") || s.contains("electrek"): return .teal
        case let s where s.contains("motorpasión") || s.contains("motorpasion"): return .orange
        case let s where s.contains("bloomberg") || s.contains("hipertextual") || s.contains("genbeta"): return .blue
        case let s where s.contains("verge"): return .purple
        default: return .primary
        }
    }

    static func usesSerifMasthead(for sourceName: String) -> Bool {
        let lower = sourceName.lowercased()
        return lower.contains("universo")
            || lower.contains("comercio")
            || lower.contains("hora")
            || lower.contains("mercurio")
            || lower.contains("expreso")
    }
}

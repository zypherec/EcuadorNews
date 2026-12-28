import Observation
import SwiftUI

enum ReaderPaperTheme: String, CaseIterable, Identifiable {
    case automatic = "auto"
    case light = "light"
    case sepia = "sepia"
    case dark = "dark"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .automatic: return "Auto"
        case .light: return "Claro"
        case .sepia: return "Sepia"
        case .dark: return "Oscuro"
        }
    }

    var backgroundColor: Color {
        switch self {
        case .automatic: return Color(uiColor: .systemBackground)
        case .light: return Color.white
        case .sepia: return Color(red: 246 / 255, green: 239 / 255, blue: 226 / 255)
        case .dark: return Color(red: 11 / 255, green: 12 / 255, blue: 15 / 255)
        }
    }

    var surfaceColor: Color {
        switch self {
        case .automatic: return EditorialTheme.cardSurface
        case .light: return Color(red: 245 / 255, green: 245 / 255, blue: 247 / 255)
        case .sepia: return Color(red: 236 / 255, green: 226 / 255, blue: 208 / 255)
        case .dark: return Color(red: 24 / 255, green: 26 / 255, blue: 32 / 255)
        }
    }

    var subtleSurfaceColor: Color {
        switch self {
        case .automatic: return EditorialTheme.pageBackground
        case .light: return Color(red: 240 / 255, green: 241 / 255, blue: 245 / 255)
        case .sepia: return Color(red: 229 / 255, green: 218 / 255, blue: 198 / 255)
        case .dark: return Color(red: 32 / 255, green: 35 / 255, blue: 44 / 255)
        }
    }

    var primaryTextColor: Color {
        switch self {
        case .automatic: return .primary
        case .light: return Color(red: 17 / 255, green: 17 / 255, blue: 19 / 255)
        case .sepia: return Color(red: 44 / 255, green: 34 / 255, blue: 24 / 255)
        case .dark: return Color(red: 244 / 255, green: 245 / 255, blue: 247 / 255)
        }
    }

    var secondaryTextColor: Color {
        switch self {
        case .automatic: return .secondary
        case .light: return Color(red: 92 / 255, green: 92 / 255, blue: 99 / 255)
        case .sepia: return Color(red: 108 / 255, green: 90 / 255, blue: 70 / 255)
        case .dark: return Color(red: 158 / 255, green: 164 / 255, blue: 176 / 255)
        }
    }

    var swatchColor: Color {
        switch self {
        case .automatic: return Color(uiColor: .systemGray4)
        case .light: return .white
        case .sepia: return Color(red: 244 / 255, green: 233 / 255, blue: 212 / 255)
        case .dark: return Color(red: 18 / 255, green: 19 / 255, blue: 23 / 255)
        }
    }

    var preferredColorScheme: ColorScheme? {
        switch self {
        case .automatic: return nil
        case .light, .sepia: return .light
        case .dark: return .dark
        }
    }
}

@MainActor
@Observable
final class ReaderPreferences {
    static let shared = ReaderPreferences()

    private static let fontStepKey = "EcuadorNews.reader.fontStep"
    private static let paperThemeKey = "EcuadorNews.reader.paperTheme"
    private static let serifBodyKey = "EcuadorNews.reader.serifBody"

    /// 0 = Compacto, 1 = Estándar, 2 = Grande, 3 = Extra Grande
    var fontStep: Int {
        didSet {
            let clamped = max(0, min(3, fontStep))
            if clamped != fontStep { fontStep = clamped }
            UserDefaults.standard.set(clamped, forKey: Self.fontStepKey)
        }
    }

    var paperTheme: ReaderPaperTheme {
        didSet {
            UserDefaults.standard.set(paperTheme.rawValue, forKey: Self.paperThemeKey)
        }
    }

    var useSerifBody: Bool {
        didSet {
            UserDefaults.standard.set(useSerifBody, forKey: Self.serifBodyKey)
        }
    }

    private init() {
        let defaults = UserDefaults.standard
        self.fontStep = defaults.object(forKey: Self.fontStepKey) as? Int ?? 1
        let rawTheme = defaults.string(forKey: Self.paperThemeKey) ?? ReaderPaperTheme.automatic.rawValue
        self.paperTheme = ReaderPaperTheme(rawValue: rawTheme) ?? .automatic
        self.useSerifBody = defaults.bool(forKey: Self.serifBodyKey)
    }

    var fontDelta: CGFloat {
        switch fontStep {
        case 0: return -2
        case 2: return 2.5
        case 3: return 5
        default: return 0
        }
    }

    var fontStepLabel: String {
        switch fontStep {
        case 0: return "Compacto"
        case 1: return "Estándar"
        case 2: return "Grande"
        default: return "Extra"
        }
    }

    func bodyFont(base: CGFloat = 15, weight: Font.Weight = .regular) -> Font {
        .system(size: base + fontDelta, weight: weight, design: useSerifBody ? .serif : .default)
    }

    func headlineFont(base: CGFloat = 25) -> Font {
        .system(size: base + fontDelta, weight: .bold, design: .serif)
    }
}

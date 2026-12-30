import SwiftUI

// MARK: - Thematic Sections (Dedicated Channels with Subsections)

enum SectionScope: String, Hashable, Sendable {
    case niche
    case ecuador
}

struct SectionDestination: Hashable, Sendable {
    let section: ThematicSection
    let scope: SectionScope
}

struct ThematicSection: Identifiable, Hashable, Sendable {
    let id: String
    let category: String
    let title: String
    let subtitle: String
    let sfSymbol: String
    let discoverTopic: String
    let defaultSubsections: [String]
    let startRed: Double
    let startGreen: Double
    let startBlue: Double
    let endRed: Double
    let endGreen: Double
    let endBlue: Double

    var gradient: LinearGradient {
        LinearGradient(
            colors: [
                Color(red: startRed, green: startGreen, blue: startBlue),
                Color(red: endRed, green: endGreen, blue: endBlue),
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    var accentColor: Color {
        Color(red: startRed, green: startGreen, blue: startBlue)
    }
}

// MARK: - Curated Feed Suggestions (13 Live-Verified HTTP 200 RSS Feeds)

struct CuratedFeedSuggestion: Identifiable, Hashable, Sendable {
    let id: String
    let name: String
    let url: String
    let type: String
    let topicGroup: String
    let defaultCategory: String
    let region: String
    let language: String
    let summary: String
    let initials: String
    let red: Double
    let green: Double
    let blue: Double

    var badgeColor: Color {
        Color(red: red, green: green, blue: blue)
    }
}

enum CuratedFeedCatalog {
    /// Thematic channels fed EXCLUSIVELY by specialized niche sources (magazine reading experience).
    static let nicheSections: [ThematicSection] = [
        ThematicSection(
            id: "niche_tecnologia",
            category: "Tecnología",
            title: "Tecnología & IA",
            subtitle: "Apple & iOS · IA · Gadgets",
            sfSymbol: "cpu.fill",
            discoverTopic: "Tech & IA",
            defaultSubsections: ["Apple & iOS", "Inteligencia Artificial", "Gadgets y Apps", "Ciberseguridad"],
            startRed: 0.15, startGreen: 0.39, startBlue: 0.92,
            endRed: 0.12, endGreen: 0.11, endBlue: 0.29
        ),
        ThematicSection(
            id: "niche_deportes",
            category: "Deportes",
            title: "Deportes",
            subtitle: "LigaPro · La Tri · Internacional",
            sfSymbol: "soccerball",
            discoverTopic: "Deportes",
            defaultSubsections: ["LigaPro", "La Tri", "Fútbol Internacional", "Motor y Otros"],
            startRed: 0.09, startGreen: 0.64, startBlue: 0.29,
            endRed: 0.02, endGreen: 0.37, endBlue: 0.27
        ),
        ThematicSection(
            id: "niche_motor_ev",
            category: "Motor & EVs",
            title: "Motor & EVs",
            subtitle: "Autos Eléctricos · Lanzamientos · F1",
            sfSymbol: "bolt.car.fill",
            discoverTopic: "Motor & EVs",
            defaultSubsections: ["Autos Eléctricos", "Lanzamientos", "Motorsport"],
            startRed: 0.05, startGreen: 0.58, startBlue: 0.53,
            endRed: 0.07, endGreen: 0.37, endBlue: 0.35
        ),
        ThematicSection(
            id: "niche_economia",
            category: "Economía",
            title: "Negocios & Finanzas",
            subtitle: "Banca · Mercados · Empresas",
            sfSymbol: "chart.line.uptrend.xyaxis",
            discoverTopic: "Negocios & Mundo",
            defaultSubsections: ["Banca y Mercados", "Empleo y Empresas", "Energía y Petróleo", "Impuestos y SRI"],
            startRed: 0.85, startGreen: 0.47, startBlue: 0.02,
            endRed: 0.47, endGreen: 0.21, endBlue: 0.06
        ),
        ThematicSection(
            id: "niche_internacional",
            category: "Internacional",
            title: "Mundo & Reportajes",
            subtitle: "América Latina · EE. UU. · Global",
            sfSymbol: "globe.americas.fill",
            discoverTopic: "Negocios & Mundo",
            defaultSubsections: ["América Latina", "EE. UU. y Europa", "Mundo"],
            startRed: 0.31, startGreen: 0.27, startBlue: 0.90,
            endRed: 0.12, endGreen: 0.10, endBlue: 0.29
        ),
    ]

    /// National Ecuador sections fed EXCLUSIVELY by general Ecuadorian press (no niche overlap).
    static let ecuadorSections: [ThematicSection] = [
        ThematicSection(
            id: "ec_politica",
            category: "Política",
            title: "Política",
            subtitle: "Gobierno · Asamblea · Municipios",
            sfSymbol: "building.columns.fill",
            discoverTopic: "Todos",
            defaultSubsections: ["Gobierno", "Asamblea", "Municipios", "Justicia"],
            startRed: 0.49, startGreen: 0.23, startBlue: 0.93,
            endRed: 0.23, endGreen: 0.03, endBlue: 0.39
        ),
        ThematicSection(
            id: "ec_economia",
            category: "Economía",
            title: "Economía",
            subtitle: "SRI · Banca · Energía",
            sfSymbol: "chart.line.uptrend.xyaxis",
            discoverTopic: "Negocios & Mundo",
            defaultSubsections: ["Impuestos y SRI", "Banca y Mercados", "Empleo y Empresas", "Energía y Petróleo"],
            startRed: 0.85, startGreen: 0.47, startBlue: 0.02,
            endRed: 0.47, endGreen: 0.21, endBlue: 0.06
        ),
        ThematicSection(
            id: "ec_seguridad",
            category: "Seguridad",
            title: "Seguridad",
            subtitle: "Operativos · Justicia · Emergencias",
            sfSymbol: "shield.lefthalf.filled",
            discoverTopic: "Todos",
            defaultSubsections: ["Operativos", "Casos y Justicia", "Alertas y Emergencias"],
            startRed: 0.86, startGreen: 0.15, startBlue: 0.15,
            endRed: 0.50, endGreen: 0.11, endBlue: 0.11
        ),
        ThematicSection(
            id: "ec_sociedad",
            category: "Sociedad",
            title: "Sociedad",
            subtitle: "Clima y Vías · Salud · Movilidad",
            sfSymbol: "person.3.fill",
            discoverTopic: "Todos",
            defaultSubsections: ["Clima y Vías", "Servicios y Salud", "Educación y Movilidad"],
            startRed: 0.01, startGreen: 0.52, startBlue: 0.78,
            endRed: 0.05, endGreen: 0.29, endBlue: 0.43
        ),
        ThematicSection(
            id: "ec_deportes",
            category: "Deportes",
            title: "Deportes EC",
            subtitle: "LigaPro · La Tri · Ciclismo",
            sfSymbol: "soccerball",
            discoverTopic: "Deportes",
            defaultSubsections: ["LigaPro", "La Tri", "Fútbol Internacional", "Motor y Otros"],
            startRed: 0.09, startGreen: 0.54, startBlue: 0.29,
            endRed: 0.03, endGreen: 0.30, endBlue: 0.22
        ),
        ThematicSection(
            id: "ec_tecnologia",
            category: "Tecnología",
            title: "Tecnología EC",
            subtitle: "Ciberseguridad · Servicios",
            sfSymbol: "lock.shield.fill",
            discoverTopic: "Tech & IA",
            defaultSubsections: ["Ciberseguridad", "Gadgets y Apps", "Inteligencia Artificial"],
            startRed: 0.07, startGreen: 0.32, startBlue: 0.62,
            endRed: 0.08, endGreen: 0.16, endBlue: 0.34
        ),
        ThematicSection(
            id: "ec_internacional",
            category: "Internacional",
            title: "Mundo",
            subtitle: "América Latina · EE. UU. · Global",
            sfSymbol: "globe.americas.fill",
            discoverTopic: "Negocios & Mundo",
            defaultSubsections: ["América Latina", "EE. UU. y Europa", "Mundo"],
            startRed: 0.31, startGreen: 0.27, startBlue: 0.90,
            endRed: 0.12, endGreen: 0.10, endBlue: 0.29
        ),
    ]

    static let sections: [ThematicSection] = ecuadorSections

    static let discoverTopics: [String] = [
        "Todos",
        "Deportes",
        "Tech & IA",
        "Motor & EVs",
        "Negocios & Mundo",
    ]

    static let suggestions: [CuratedFeedSuggestion] = [
        // Deportes & Fútbol
        CuratedFeedSuggestion(
            id: "studiofutbol",
            name: "StudioFútbol",
            url: "https://studiofutbol.com.ec/feed/",
            type: "rss",
            topicGroup: "Deportes",
            defaultCategory: "Deportes",
            region: "Nacional",
            language: "ES",
            summary: "LigaPro, Barcelona SC, Emelec, LDU, IDV y La Tri al minuto.",
            initials: "SF",
            red: 0.08, green: 0.50, blue: 0.24
        ),
        CuratedFeedSuggestion(
            id: "ole_ecuador",
            name: "Olé Ecuador",
            url: "https://www.ole.com.ar/rss/ecuador/",
            type: "rss",
            topicGroup: "Deportes",
            defaultCategory: "Deportes",
            region: "Nacional",
            language: "ES",
            summary: "Fútbol ecuatoriano y seguimiento diario a legionarios en Europa.",
            initials: "OL",
            red: 0.09, green: 0.64, blue: 0.29
        ),
        CuratedFeedSuggestion(
            id: "espn_deportes",
            name: "ESPN Fútbol",
            url: "https://www.espn.com/espn/rss/soccer/news",
            type: "rss",
            topicGroup: "Deportes",
            defaultCategory: "Deportes",
            region: "Internacional",
            language: "EN",
            summary: "Fútbol internacional, Champions League, Premier y torneos globales.",
            initials: "ES",
            red: 0.86, green: 0.15, blue: 0.15
        ),
        CuratedFeedSuggestion(
            id: "marca_futbol",
            name: "Marca Fútbol",
            url: "https://e00-marca.uecdn.es/rss/futbol/futbol-internacional.xml",
            type: "rss",
            topicGroup: "Deportes",
            defaultCategory: "Deportes",
            region: "Internacional",
            language: "ES",
            summary: "Champions League, fútbol europeo y mercado de fichajes.",
            initials: "MF",
            red: 0.73, green: 0.11, blue: 0.11
        ),

        // Tecnología & IA
        CuratedFeedSuggestion(
            id: "xataka",
            name: "Xataka",
            url: "https://www.xataka.com/feedburner.xml",
            type: "rss",
            topicGroup: "Tech & IA",
            defaultCategory: "Tecnología",
            region: "Internacional",
            language: "ES",
            summary: "Tecnología, inteligencia artificial, ciencia y análisis en español.",
            initials: "XK",
            red: 0.02, green: 0.59, blue: 0.41
        ),
        CuratedFeedSuggestion(
            id: "applesfera",
            name: "Applesfera",
            url: "https://www.applesfera.com/feedburner.xml",
            type: "rss",
            topicGroup: "Tech & IA",
            defaultCategory: "Tecnología",
            region: "Internacional",
            language: "ES",
            summary: "Todo sobre Apple: iPhone, iOS, Mac, iPad y ecosistema.",
            initials: "AP",
            red: 0.14, green: 0.15, blue: 0.18
        ),
        CuratedFeedSuggestion(
            id: "hipertextual",
            name: "Hipertextual",
            url: "https://hipertextual.com/feed",
            type: "rss",
            topicGroup: "Tech & IA",
            defaultCategory: "Tecnología",
            region: "Internacional",
            language: "ES",
            summary: "IA, innovación, ciencia y cultura digital en español.",
            initials: "HT",
            red: 0.15, green: 0.39, blue: 0.92
        ),
        CuratedFeedSuggestion(
            id: "genbeta",
            name: "Genbeta",
            url: "https://www.genbeta.com/feedburner.xml",
            type: "rss",
            topicGroup: "Tech & IA",
            defaultCategory: "Tecnología",
            region: "Internacional",
            language: "ES",
            summary: "Software, apps, productividad y desarrollo tecnológico.",
            initials: "GB",
            red: 0.01, green: 0.52, blue: 0.78
        ),
        CuratedFeedSuggestion(
            id: "the_verge",
            name: "The Verge",
            url: "https://www.theverge.com/rss/index.xml",
            type: "rss",
            topicGroup: "Tech & IA",
            defaultCategory: "Tecnología",
            region: "Internacional",
            language: "EN",
            summary: "Hardware global, IA y política tecnológica en inglés.",
            initials: "TV",
            red: 0.49, green: 0.23, blue: 0.93
        ),

        // Motor & EVs
        CuratedFeedSuggestion(
            id: "motorpasion",
            name: "Motorpasión",
            url: "https://www.motorpasion.com/feedburner.xml",
            type: "rss",
            topicGroup: "Motor & EVs",
            defaultCategory: "Motor & EVs",
            region: "Internacional",
            language: "ES",
            summary: "Autos, industria automotriz, pruebas y lanzamientos en español.",
            initials: "MP",
            red: 0.92, green: 0.35, blue: 0.05
        ),
        CuratedFeedSuggestion(
            id: "electrek",
            name: "Electrek",
            url: "https://electrek.co/feed/",
            type: "rss",
            topicGroup: "Motor & EVs",
            defaultCategory: "Motor & EVs",
            region: "Internacional",
            language: "EN",
            summary: "Autos eléctricos (EVs), baterías, carga rápida y movilidad verde.",
            initials: "EL",
            red: 0.05, green: 0.58, blue: 0.53
        ),

        // Negocios & Mundo
        CuratedFeedSuggestion(
            id: "bloomberg_linea",
            name: "Bloomberg Línea",
            url: "https://www.bloomberglinea.com/arc/outboundfeeds/rss/?outputType=xml",
            type: "rss",
            topicGroup: "Negocios & Mundo",
            defaultCategory: "Economía",
            region: "Nacional",
            language: "ES",
            summary: "Finanzas, mercados y negocios de Ecuador y Latinoamérica.",
            initials: "BL",
            red: 0.11, green: 0.31, blue: 0.85
        ),
        CuratedFeedSuggestion(
            id: "bbc_mundo",
            name: "BBC Mundo",
            url: "https://feeds.bbci.co.uk/mundo/rss.xml",
            type: "rss",
            topicGroup: "Negocios & Mundo",
            defaultCategory: "Internacional",
            region: "Internacional",
            language: "ES",
            summary: "Análisis internacional, ciencia y reportajes en español.",
            initials: "BB",
            red: 0.60, green: 0.11, blue: 0.11
        ),
    ]

    /// Lightweight client-side fallback when reading cached stories.json generated before schema v1.1.
    static func inferFallbackSubcategory(category: String, title: String, summary: String) -> String {
        let text = "\(title) \(summary)"
            .folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "es_EC"))
            .lowercased()

        switch category {
        case "Deportes":
            if ["ligapro", "liga pro", "barcelona sc", "emelec", "liga de quito", "independiente del valle", "aucas", "el nacional", "copa ecuador"].contains(where: { text.contains($0) }) {
                return "LigaPro"
            }
            if ["la tri", "seleccion", "eliminatorias", "moises caicedo", "hincapie", "pacho", "kendry paez", "enner valencia"].contains(where: { text.contains($0) }) {
                return "La Tri"
            }
            if ["carapaz", "ciclismo", "ufc", "nba", "tenis", "formula 1", "f1", "michael morales"].contains(where: { text.contains($0) }) {
                return "Motor y Otros"
            }
            return "Fútbol Internacional"
        case "Tecnología":
            if ["inteligencia artificial", "chatgpt", "openai", "gemini", "claude", "llm"].contains(where: { text.contains($0) }) {
                return "Inteligencia Artificial"
            }
            if ["apple", "iphone", "ios", "ipad", "macbook", "macos", "applesfera"].contains(where: { text.contains($0) }) {
                return "Apple & iOS"
            }
            if ["ciber", "hack", "phishing", "filtracion", "estafa", "firma electronica", "biometrico"].contains(where: { text.contains($0) }) {
                return "Ciberseguridad"
            }
            return "Gadgets y Apps"
        case "Motor & EVs":
            if ["electric", "ev", "tesla", "byd", "bateria", "cargador", "electrek"].contains(where: { text.contains($0) }) {
                return "Autos Eléctricos"
            }
            if ["formula 1", "f1", "motogp", "rally", "dakar"].contains(where: { text.contains($0) }) {
                return "Motorsport"
            }
            return "Lanzamientos"
        case "Economía":
            if ["sri", "impuesto", "iva", "rimpe", "arancel", "renta"].contains(where: { text.contains($0) }) {
                return "Impuestos y SRI"
            }
            if ["banco", "riesgo pais", "fmi", "deuda", "inflacion", "bono", "mercado"].contains(where: { text.contains($0) }) {
                return "Banca y Mercados"
            }
            if ["petroleo", "combustible", "gasolina", "diesel", "energia", "electric", "cenace", "apagon"].contains(where: { text.contains($0) }) {
                return "Energía y Petróleo"
            }
            return "Empleo y Empresas"
        case "Política":
            if ["asamblea", "ley", "juicio politico", "legislativo"].contains(where: { text.contains($0) }) {
                return "Asamblea"
            }
            if ["alcalde", "alcaldia", "municipio", "prefect", "concejo", "pabel munoz", "aquiles alvarez"].contains(where: { text.contains($0) }) {
                return "Municipios"
            }
            if ["corte constitucional", "cpccs", "cne", "elecciones", "consulta"].contains(where: { text.contains($0) }) {
                return "Justicia"
            }
            return "Gobierno"
        case "Seguridad":
            if ["fiscalia", "juicio", "juez", "sentencia", "lavado", "carcel", "snai"].contains(where: { text.contains($0) }) {
                return "Casos y Justicia"
            }
            if ["ataque armado", "balacera", "sicariato", "asesinato", "secuestro", "extorsion", "atentado"].contains(where: { text.contains($0) }) {
                return "Alertas y Emergencias"
            }
            return "Operativos"
        case "Sociedad":
            if ["lluvia", "tormenta", "inamhi", "via", "carretera", "derrumbe", "sismo", "volcan"].contains(where: { text.contains($0) }) {
                return "Clima y Vías"
            }
            if ["educacion", "clase", "universidad", "metro", "transporte", "feriado"].contains(where: { text.contains($0) }) {
                return "Educación y Movilidad"
            }
            return "Servicios y Salud"
        case "Internacional":
            if ["colombia", "peru", "venezuela", "mexico", "argentina", "brasil", "cuba", "chile"].contains(where: { text.contains($0) }) {
                return "América Latina"
            }
            if ["estados unidos", "ee uu", "eeuu", "trump", "europa", "espana", "ucrania", "rusia"].contains(where: { text.contains($0) }) {
                return "EE. UU. y Europa"
            }
            return "Mundo"
        default:
            return ""
        }
    }
}

from __future__ import annotations

import re

from .normalizer import normalize_title

CATEGORIES = (
    "Seguridad",
    "Política",
    "Economía",
    "Sociedad",
    "Deportes",
    "Tecnología",
    "Entretenimiento",
    "Internacional",
    "Actualidad",
)

# Weighted keyword dictionaries (normalized, accent-free lowercase)
CATEGORY_KEYWORDS: dict[str, dict[str, float]] = {
    "Seguridad": {
        "policia": 2.5,
        "fiscalia": 2.5,
        "crimen": 2.5,
        "extorsion": 3.0,
        "extorsiones": 3.0,
        "secuestro": 3.0,
        "asesinato": 3.0,
        "sicariato": 3.5,
        "balacera": 3.0,
        "narcotrafico": 3.0,
        "droga": 2.0,
        "cocaina": 2.5,
        "carcel": 2.5,
        "snai": 3.0,
        "operativo": 2.0,
        "detenido": 2.0,
        "detenidos": 2.0,
        "captura": 2.0,
        "lavado de activos": 3.5,
        "caso goleada": 3.5,
        "los aguilas": 3.5,
        "los lobos": 3.5,
        "los choneros": 3.5,
        "tiguerones": 3.5,
        "banda delictiva": 3.0,
        "robos": 2.5,
        "robo": 2.0,
        "delincuencia": 2.5,
        "armas": 2.0,
        "municiones": 2.5,
        "fuerzas armadas": 2.0,
        "juicio": 2.0,
        "juez": 2.0,
        "sentencia": 2.5,
        "prision": 2.5,
        "allana": 2.5,
        "allanamiento": 3.0,
        "ataque armado": 5.5,
        "fallecidos": 3.0,
        "muertos": 3.0,
        "heridos": 2.5,
        "tiroteo": 3.5,
        "masacre": 4.0,
        "homicidio": 3.5,
        "violencia": 2.5,
        "atentado": 3.5,
    },
    "Política": {
        "asamblea": 3.0,
        "asambleista": 3.0,
        "presidente": 2.0,
        "daniel noboa": 3.5,
        "noboa": 3.0,
        "gobierno": 2.0,
        "ministro": 2.5,
        "ministerio": 2.0,
        "alcalde": 2.5,
        "alcaldia": 2.5,
        "aquiles alvarez": 3.0,
        "pabel munoz": 3.0,
        "prefecto": 2.5,
        "prefectura": 2.5,
        "concejal": 2.5,
        "concejo": 2.0,
        "elecciones": 3.0,
        "cne": 3.0,
        "corte constitucional": 3.5,
        "cpccs": 3.5,
        "decreto": 2.5,
        "reforma": 2.0,
        "ley": 1.5,
        "partido": 1.5,
        "correismo": 3.0,
        "revolucion ciudadana": 3.0,
        "adn": 2.0,
        "cancilleria": 2.5,
        "consulta popular": 3.5,
    },
    "Economía": {
        "economia": 3.0,
        "economico": 2.0,
        "sri": 3.0,
        "impuesto": 2.5,
        "impuestos": 2.5,
        "iva": 2.5,
        "petroleo": 3.0,
        "petroecuador": 3.5,
        "exportacion": 2.5,
        "exportaciones": 2.5,
        "importacion": 2.5,
        "empleo": 2.5,
        "desempleo": 2.5,
        "salario": 3.0,
        "sueldo basico": 3.5,
        "inflacion": 3.0,
        "banco central": 3.5,
        "riesgo pais": 3.5,
        "fmi": 3.0,
        "deuda": 2.0,
        "presupuesto": 2.5,
        "iess": 3.0,
        "biess": 3.0,
        "combustible": 2.5,
        "combustibles": 2.5,
        "gasolina": 2.5,
        "diesel": 2.5,
        "electricidad": 2.5,
        "energia": 2.0,
        "cenace": 3.5,
        "cortes de luz": 3.5,
        "apagones": 3.5,
        "arancel": 3.0,
        "aranceles": 3.0,
        "turismo": 2.0,
        "camaron": 2.5,
        "banano": 2.5,
        "cacao": 2.5,
        "dolar": 2.0,
        "dolares": 2.0,
        "remesas": 2.5,
        "empresas": 1.5,
    },
    "Sociedad": {
        "lluvias": 3.0,
        "lluvia": 2.5,
        "tormentas": 3.0,
        "inundacion": 3.0,
        "inundaciones": 3.0,
        "inamhi": 3.5,
        "clima": 2.0,
        "vias": 2.5,
        "via": 1.5,
        "carreteras": 3.0,
        "carretera": 2.5,
        "derrumbe": 3.0,
        "deslizamiento": 3.0,
        "agua potable": 3.0,
        "sismo": 3.5,
        "terremoto": 3.5,
        "volcan": 3.0,
        "igepn": 3.5,
        "emergencia": 2.5,
        "gestion de riesgos": 3.5,
        "ecu 911": 3.0,
        "salud": 2.0,
        "hospital": 2.5,
        "educacion": 2.0,
        "clases": 2.0,
        "transporte": 2.0,
        "metro de quito": 3.0,
        "aeropuerto": 2.5,
        "migrantes": 2.5,
        "migracion": 2.5,
        "feriado": 2.5,
        "fin de ano": 2.0,
        "navidad": 2.0,
        "incendio": 2.5,
        "accidente": 2.5,
        "transito": 2.5,
    },
    "Deportes": {
        "futbol": 3.0,
        "liga pro": 3.5,
        "ligapro": 3.5,
        "barcelona sc": 3.5,
        "noche amarilla": 3.5,
        "emelec": 3.5,
        "liga de quito": 3.5,
        "independiente del valle": 3.5,
        "el nacional": 2.5,
        "aucas": 3.0,
        "deportivo cuenca": 3.5,
        "seleccion": 2.0,
        "la tri": 3.0,
        "mundial": 2.5,
        "copa": 2.0,
        "libertadores": 3.0,
        "sudamericana": 3.0,
        "ciclismo": 3.0,
        "carapaz": 3.5,
        "moises caicedo": 3.5,
        "hincapie": 3.5,
        "willian pacho": 3.5,
        "enner valencia": 3.5,
        "kendry paez": 3.5,
        "cristiano ronaldo": 3.5,
        "messi": 3.5,
        "nba": 3.0,
        "tenis": 2.5,
        "f1": 2.5,
        "formula 1": 3.0,
        "gol": 2.0,
        "goles": 2.0,
        "entrenador": 2.5,
        "fichaje": 3.0,
        "campeon": 2.5,
        "estadio": 2.5,
        "soccer": 3.0,
        "deportes": 2.5,
        "atleta": 2.5,
        "michael morales": 3.5,
        "ufc": 3.5,
        "balon de oro": 3.5,
        "mbappe": 3.5,
        "galindez": 3.0,
        "jordy caicedo": 3.5,
        "huracan": 2.0,
    },
    "Tecnología": {
        "inteligencia artificial": 3.5,
        "chatgpt": 3.5,
        "gemini": 3.0,
        "iphone": 3.5,
        "apple": 2.5,
        "android": 3.0,
        "google": 2.0,
        "whatsapp": 3.0,
        "instagram": 2.5,
        "tiktok": 2.5,
        "ciberseguridad": 4.0,
        "ciberataque": 5.0,
        "ataque cibernetico": 5.5,
        "hackeo": 5.0,
        "hacker": 3.5,
        "firma electronica": 3.0,
        "datos biometricos": 3.5,
        "suplantacion de identidad": 3.5,
        "software": 3.0,
        "tecnologia": 3.0,
        "robot": 2.5,
        "satelite": 2.5,
        "nasa": 2.5,
        "videojuego": 3.0,
        "videojuegos": 3.0,
        "celular": 2.0,
        "smartphone": 3.0,
    },
    "Entretenimiento": {
        "netflix": 3.5,
        "bridgerton": 3.5,
        "anime": 3.5,
        "pelicula": 3.0,
        "peliculas": 3.0,
        "cine": 2.5,
        "serie": 2.5,
        "series": 2.5,
        "estreno": 2.5,
        "temporada": 2.0,
        "concierto": 3.0,
        "musica": 2.5,
        "spotify": 3.0,
        "cantante": 3.0,
        "artista": 2.5,
        "farandula": 3.5,
        "novela": 2.5,
        "premio": 1.5,
        "premios": 2.0,
        "horoscopo": 3.5,
        "receta": 2.5,
        "viral": 2.0,
    },
    "Internacional": {
        "estados unidos": 3.0,
        "ee uu": 3.0,
        "eeuu": 3.0,
        "cuba": 3.0,
        "la habana": 3.0,
        "reino unido": 2.5,
        "trump": 3.5,
        "donald trump": 3.5,
        "maduro": 3.5,
        "nicolas maduro": 3.5,
        "venezuela": 3.0,
        "colombia": 2.5,
        "peru": 2.5,
        "mexico": 2.5,
        "argentina": 2.5,
        "brasil": 2.5,
        "rusia": 3.0,
        "ucrania": 3.0,
        "israel": 3.0,
        "gaza": 3.0,
        "iran": 3.0,
        "china": 2.5,
        "espana": 2.5,
        "europa": 2.5,
        "onu": 2.5,
        "papa": 2.5,
        "vaticano": 3.0,
        "internacional": 2.0,
    },
}

GEO_KEYWORDS: list[tuple[str, tuple[str, ...]]] = [
    ("Quito", ("quito", "pichincha", "tumbaco", "cumbaya", "valle de los chillos", "calderon", "carapungo", "metro de quito")),
    ("Guayaquil", ("guayaquil", "guayas", "samborondon", "duran", "daule", "malecon 2000", "isla trinitaria", "monte sinai")),
    ("Cuenca", ("cuenca", "azuay", "gualaceo", "paute")),
    ("Esmeraldas", ("esmeraldas", "atacames", "sua", "same", "quininde", "tonsupa", "muisne")),
    ("Manabí", ("manabi", "manta", "portoviejo", "chone", "montecristi", "bahia de caraquez")),
    ("El Oro", ("el oro", "machala", "huaquillas", "pasaje", "santa rosa")),
    ("Los Ríos", ("los rios", "babahoyo", "quevedo", "vinces")),
    ("Tungurahua", ("tungurahua", "ambato", "banos de agua santa")),
    ("Imbabura", ("imbabura", "ibarra", "otavalo", "cotacachi")),
    ("Loja", ("loja", "catamayo", "vilcabamba")),
    ("Chimborazo", ("chimborazo", "riobamba")),
    ("Santo Domingo", ("santo domingo", "tsachilas")),
    ("Santa Elena", ("santa elena", "salinas", "la libertad", "montanita")),
    ("Galápagos", ("galapagos", "santa cruz", "san cristobal", "isabela")),
    ("Amazonía", ("amazonia", "napo", "tena", "pastaza", "puyo", "sucumbios", "lago agrio", "orellana", "coca", "morona santiago", "zamora chinchipe")),
]

ECUADOR_SIGNALS = {
    "ecuador",
    "ecuatoriano",
    "ecuatorianos",
    "ecuatoriana",
    "ecuatorianas",
    "quito",
    "guayaquil",
    "cuenca",
    "esmeraldas",
    "manabi",
    "pichincha",
    "guayas",
    "azuay",
    "noboa",
    "aquiles alvarez",
    "asamblea",
    "iess",
    "sri",
    "inamhi",
    "igepn",
    "cenace",
    "petroecuador",
    "ecu 911",
    "snai",
    "liga pro",
    "ligapro",
    "barcelona sc",
    "emelec",
    "liga de quito",
    "independiente del valle",
    "los aguilas",
    "los lobos",
    "los choneros",
    "caso goleada",
}


def _contains_phrase(text: str, phrase: str) -> bool:
    if " " in phrase:
        return f" {phrase} " in f" {text} "
    return bool(re.search(rf"\b{re.escape(phrase)}\b", text))


def classify_article(
    title: str,
    summary: str = "",
    raw_categories: list[str] | None = None,
    source_region: str = "Nacional",
) -> tuple[str, str, bool]:
    """Return (category, geo_tag, is_ecuador_focused)."""
    title_norm = normalize_title(title)
    summary_norm = normalize_title(summary)
    tags_norm = normalize_title(" ".join(raw_categories or []))
    combined = f"{title_norm} {summary_norm} {tags_norm}".strip()

    scores: dict[str, float] = {cat: 0.0 for cat in CATEGORIES}

    for cat, kw_map in CATEGORY_KEYWORDS.items():
        for phrase, weight in kw_map.items():
            if _contains_phrase(title_norm, phrase):
                scores[cat] += weight * 1.8  # Headline hits weigh more
            elif _contains_phrase(combined, phrase):
                scores[cat] += weight * 0.8

    best_cat = max(scores.items(), key=lambda kv: kv[1])
    category = best_cat[0] if best_cat[1] >= 2.0 else "Actualidad"

    # Detect Ecuadorian city / province focus
    geo_tag = "Nacional"
    detected_city = False
    for region_name, keywords in GEO_KEYWORDS:
        if any(_contains_phrase(title_norm, kw) for kw in keywords):
            geo_tag = region_name
            detected_city = True
            break
    if not detected_city:
        for region_name, keywords in GEO_KEYWORDS:
            if any(_contains_phrase(combined, kw) for kw in keywords):
                geo_tag = region_name
                detected_city = True
                break

    has_ecuador_signal = detected_city or any(
        _contains_phrase(combined, sig) for sig in ECUADOR_SIGNALS
    )

    if not has_ecuador_signal and category in ("Internacional", "Entretenimiento"):
        geo_tag = "Internacional"
        is_ecuador_focused = False
    elif not has_ecuador_signal and category == "Deportes":
        # Non-Ecuadorian sports (e.g. Messi / Ronaldo global news)
        geo_tag = "Internacional"
        is_ecuador_focused = False
    else:
        if not detected_city and source_region in ("Cuenca / Azuay",):
            geo_tag = "Cuenca"
        is_ecuador_focused = True

    return category, geo_tag, is_ecuador_focused

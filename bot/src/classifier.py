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
    "Motor & EVs",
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
        "openai": 3.5,
        "claude": 3.0,
        "gemini": 3.0,
        "iphone": 3.5,
        "ios": 3.5,
        "ipad": 3.0,
        "macbook": 3.5,
        "macos": 3.5,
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
    "Motor & EVs": {
        "auto electrico": 4.5,
        "autos electricos": 4.5,
        "coche electrico": 4.5,
        "coches electricos": 4.5,
        "vehiculo electrico": 4.5,
        "vehiculos electricos": 4.5,
        "electric vehicle": 4.5,
        "electric vehicles": 4.5,
        "ev": 3.5,
        "evs": 3.5,
        "tesla": 4.0,
        "byd": 4.0,
        "rivian": 4.0,
        "lucid": 3.5,
        "electrolinera": 4.0,
        "supercharger": 4.0,
        "bateria lfp": 4.0,
        "baterias": 2.5,
        "hibrido enchufable": 4.0,
        "phev": 3.5,
        "suv electrico": 4.5,
        "autonomia electrica": 4.0,
        "motorpasion": 3.5,
        "electrek": 4.0,
        "automotriz": 3.0,
        "automoviles": 3.0,
        "concesionario": 2.5,
        "carplay": 3.0,
        "formula 1": 3.5,
        "motorsport": 3.5,
        "ferrari": 3.0,
        "porsche": 3.0,
        "kia ev": 4.0,
        "hyundai ioniq": 4.0,
        "volvo ex": 3.5,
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


SUBCATEGORY_KEYWORDS: dict[str, dict[str, dict[str, float]]] = {
    "Deportes": {
        "LigaPro": {
            "ligapro": 5.0, "liga pro": 5.0, "barcelona sc": 4.5, "noche amarilla": 4.5,
            "emelec": 4.5, "liga de quito": 4.5, "ldu": 4.0, "independiente del valle": 4.5,
            "idv": 3.5, "el nacional": 4.0, "aucas": 4.0, "deportivo cuenca": 4.0,
            "universidad catolica": 3.5, "mushuc runa": 4.0, "macara": 4.0, "delfin": 3.5,
            "orense": 3.5, "tecnico universitario": 4.0, "serie a ecuatoriana": 4.5,
            "campeonato ecuatoriano": 4.5, "copa ecuador": 4.5, "fef": 3.0,
        },
        "La Tri": {
            "la tri": 5.0, "seleccion de ecuador": 5.0, "seleccion ecuatoriana": 5.0,
            "tri": 2.5, "eliminatorias": 4.0, "moises caicedo": 4.5, "piero hincapie": 4.5,
            "hincapie": 4.0, "willian pacho": 4.5, "pacho": 3.5, "enner valencia": 4.5,
            "kendry paez": 4.5, "pervis estupinan": 4.5, "gonzalo plata": 4.0,
            "jeremy sarmiento": 4.0, "beccacece": 4.5, "galindez": 3.5,
            "legionarios": 4.0, "ecuatorianos en el exterior": 4.5, "mundial 2026": 3.5,
        },
        "Fútbol Internacional": {
            "champions": 4.5, "premier league": 4.5, "laliga": 4.5, "la liga": 4.0,
            "real madrid": 4.5, "fc barcelona": 4.0, "manchester": 4.0, "chelsea": 3.5,
            "arsenal": 3.5, "liverpool": 3.5, "psg": 3.5, "bayern": 3.5,
            "serie a": 3.0, "libertadores": 4.0, "sudamericana": 4.0,
            "messi": 4.5, "cristiano ronaldo": 4.5, "mbappe": 4.5, "vinicius": 4.0,
            "boca juniors": 4.0, "river plate": 4.0, "inter miami": 4.0,
            "europa league": 4.0, "balon de oro": 4.0, "fichajes": 2.5,
        },
        "Motor y Otros": {
            "ciclismo": 4.5, "carapaz": 5.0, "narvaez": 4.0, "giro": 3.5, "tour de francia": 4.0,
            "nba": 4.5, "baloncesto": 4.0, "tenis": 4.5, "atp": 4.0, "wta": 4.0,
            "grand slam": 4.0, "ufc": 4.5, "michael morales": 5.0, "chito vera": 5.0,
            "boxeo": 4.0, "atletismo": 4.0, "formula 1": 4.5, "f1": 4.0, "motogp": 4.5,
            "nfl": 4.5, "beisbol": 4.0, "natacion": 4.0, "olimpicos": 4.0,
        },
    },
    "Tecnología": {
        "Inteligencia Artificial": {
            "inteligencia artificial": 5.0, "ia": 3.0, "ai": 3.0, "chatgpt": 5.0,
            "openai": 5.0, "gemini": 4.5, "claude": 4.5, "anthropic": 4.5, "llm": 4.5,
            "copilot": 4.0, "deepseek": 4.5, "perplexity": 4.5, "midjourney": 4.0,
            "agentes ia": 4.5, "modelos de lenguaje": 4.5, "machine learning": 4.0,
            "nvidia": 3.5, "grok": 4.0,
        },
        "Apple & iOS": {
            "apple": 4.5, "iphone": 5.0, "ios": 5.0, "ipad": 4.5, "ipados": 4.5,
            "mac": 3.5, "macbook": 5.0, "macos": 5.0, "airpods": 4.5, "apple watch": 4.5,
            "watchos": 4.5, "vision pro": 4.5, "siri": 4.0, "applesfera": 5.0,
            "app store": 4.0, "tim cook": 4.5, "apple intelligence": 5.0,
        },
        "Ciberseguridad": {
            "ciberseguridad": 5.0, "ciberataque": 5.0, "ataque cibernetico": 5.0,
            "hackeo": 5.0, "hacker": 4.5, "ransomware": 5.0, "phishing": 5.0,
            "estafa digital": 4.5, "filtracion": 4.0, "vulnerabilidad": 4.5,
            "malware": 4.5, "firma electronica": 4.0, "datos biometricos": 4.0,
            "suplantacion de identidad": 4.5, "contrasena": 3.5, "passkey": 4.0,
        },
        "Gadgets y Apps": {
            "android": 4.0, "samsung": 4.0, "xiaomi": 4.0, "pixel": 3.5, "whatsapp": 4.0,
            "instagram": 3.5, "tiktok": 3.5, "telegram": 3.5, "smartphone": 4.0,
            "software": 3.5, "windows": 4.0, "linux": 4.0, "app": 2.5, "apps": 3.0,
            "videojuegos": 4.0, "playstation": 4.0, "nintendo": 4.0, "xbox": 4.0,
            "genbeta": 3.5, "gadget": 4.0, "hardware": 3.5,
        },
    },
    "Motor & EVs": {
        "Autos Eléctricos": {
            "electrico": 4.0, "electricos": 4.0, "electric": 4.0, "ev": 4.5, "evs": 4.5,
            "tesla": 4.5, "byd": 4.5, "rivian": 4.5, "lucid": 4.0, "electrek": 4.5,
            "bateria": 4.0, "baterias": 4.0, "battery": 4.0, "carga rapida": 4.5,
            "cargador": 4.0, "charger": 4.0, "supercharger": 4.5, "electrolinera": 4.5,
            "autonomia": 4.0, "range": 3.0, "cero emisiones": 4.5, "phev": 3.5,
            "hibrido enchufable": 4.0, "lfp": 4.0, "solid state": 4.5,
        },
        "Motorsport": {
            "formula 1": 5.0, "f1": 4.5, "motogp": 5.0, "rally": 4.5, "dakar": 5.0,
            "nascar": 4.5, "indycar": 4.5, "formula e": 5.0, "verstappen": 4.5,
            "hamilton": 4.5, "alonso": 4.0, "leclerc": 4.5, "gran premio": 4.5,
            "circuito": 3.5, "escuderia": 4.5, "motorsport": 4.5,
        },
        "Lanzamientos": {
            "lanzamiento": 4.0, "nuevo": 2.0, "suv": 3.5, "prueba": 3.5, "review": 3.5,
            "precio": 2.5, "modelo": 2.5, "diseno": 2.5, "motor": 3.0, "hibrido": 3.0,
            "toyota": 3.5, "bmw": 3.5, "mercedes": 3.5, "audi": 3.5, "porsche": 3.5,
            "ford": 3.5, "chevrolet": 3.5, "kia": 3.5, "hyundai": 3.5, "volvo": 3.5,
        },
    },
    "Economía": {
        "Impuestos y SRI": {
            "sri": 5.0, "impuesto": 4.5, "impuestos": 4.5, "iva": 4.5, "rimpe": 5.0,
            "renta": 4.0, "arancel": 4.0, "aranceles": 4.0, "tributario": 4.5,
            "contribuyentes": 4.5, "factura": 3.5, "devolucion": 3.5,
        },
        "Banca y Mercados": {
            "banco": 4.0, "banca": 4.5, "banco central": 5.0, "riesgo pais": 5.0,
            "fmi": 5.0, "deuda": 4.0, "bolsa": 4.5, "mercados": 4.5, "inversion": 4.0,
            "credito": 4.0, "tasas": 4.0, "dolar": 3.5, "inflacion": 4.5,
            "bonos": 4.5, "cripto": 4.0, "bitcoin": 4.5, "bloomberg": 3.5,
        },
        "Energía y Petróleo": {
            "petroleo": 5.0, "petroecuador": 5.0, "combustible": 4.5, "combustibles": 4.5,
            "gasolina": 4.5, "diesel": 4.5, "electricidad": 4.5, "energia": 4.0,
            "cenace": 5.0, "apagones": 5.0, "cortes de luz": 5.0, "hidroelectrica": 4.5,
            "mineria": 4.5, "barril": 4.0,
        },
        "Empleo y Empresas": {
            "empleo": 4.5, "desempleo": 4.5, "salario": 4.5, "sueldo basico": 5.0,
            "iess": 4.5, "biess": 4.5, "empresas": 4.0, "exportacion": 4.0,
            "exportaciones": 4.0, "camaron": 4.0, "banano": 4.0, "cacao": 4.0,
            "pymes": 4.5, "comercio": 3.5, "turismo": 3.5, "negocios": 3.5,
        },
    },
    "Política": {
        "Gobierno": {
            "daniel noboa": 5.0, "noboa": 4.5, "presidente": 4.0, "carondelet": 4.5,
            "decreto": 4.5, "ministro": 4.0, "ministerio": 3.5, "cancilleria": 4.0,
            "gobierno": 3.5, "ejecutivo": 4.0,
        },
        "Asamblea": {
            "asamblea": 5.0, "asambleista": 5.0, "asambleistas": 5.0, "proyecto de ley": 4.5,
            "reforma": 3.5, "juicio politico": 5.0, "pleno": 4.0, "legislativo": 4.5,
            "comision": 3.5, "voto": 3.0,
        },
        "Municipios": {
            "alcalde": 5.0, "alcaldia": 5.0, "municipio": 4.5, "municipios": 4.5,
            "pabel munoz": 5.0, "aquiles alvarez": 5.0, "prefecto": 4.5, "prefectura": 4.5,
            "concejal": 4.5, "concejo": 4.0, "ordenanza": 4.5, "metro de quito": 4.0,
        },
        "Justicia": {
            "corte constitucional": 5.0, "cpccs": 5.0, "cne": 4.5, "elecciones": 4.5,
            "consulta popular": 4.5, "contraloria": 4.5, "judicatura": 4.5,
            "corte nacional": 4.5, "fiscal": 3.5,
        },
    },
    "Seguridad": {
        "Operativos": {
            "operativo": 4.5, "allanamiento": 4.5, "allana": 4.0, "detenido": 4.0,
            "detenidos": 4.0, "captura": 4.0, "policia": 3.5, "fuerzas armadas": 4.0,
            "droga": 4.0, "cocaina": 4.5, "armas": 4.0, "municiones": 4.0,
            "narcotrafico": 4.0, "bloque de seguridad": 5.0,
        },
        "Casos y Justicia": {
            "fiscalia": 4.5, "juicio": 4.5, "juez": 4.5, "sentencia": 5.0,
            "prision": 4.0, "lavado de activos": 5.0, "caso": 3.5, "audiencia": 4.5,
            "procesado": 4.5, "imputado": 4.5, "carcel": 4.0, "snai": 4.5,
        },
        "Alertas y Emergencias": {
            "ataque armado": 5.0, "balacera": 4.5, "tiroteo": 4.5, "sicariato": 4.5,
            "asesinato": 4.5, "secuestro": 4.5, "extorsion": 4.5, "atentado": 5.0,
            "masacre": 5.0, "robo": 3.5, "robos": 3.5, "banda delictiva": 4.0,
        },
    },
    "Sociedad": {
        "Clima y Vías": {
            "lluvias": 4.5, "lluvia": 4.0, "tormentas": 4.5, "inundacion": 4.5,
            "inamhi": 5.0, "vias": 4.5, "carreteras": 4.5, "derrumbe": 4.5,
            "deslizamiento": 4.5, "sismo": 5.0, "volcan": 4.5, "igepn": 5.0,
        },
        "Servicios y Salud": {
            "agua potable": 4.5, "salud": 4.5, "hospital": 4.5, "iess": 3.5,
            "emergencia": 3.5, "ecu 911": 4.0, "incendio": 4.0, "accidente": 4.0,
        },
        "Educación y Movilidad": {
            "educacion": 4.5, "clases": 4.5, "universidad": 4.0, "transporte": 4.0,
            "metro de quito": 4.5, "aeropuerto": 4.5, "feriado": 4.0, "migracion": 4.0,
        },
    },
    "Internacional": {
        "América Latina": {
            "colombia": 4.5, "peru": 4.5, "venezuela": 4.5, "maduro": 4.5,
            "mexico": 4.5, "argentina": 4.5, "brasil": 4.5, "chile": 4.5,
            "cuba": 4.5, "latinoamerica": 4.5, "america latina": 4.5,
        },
        "EE. UU. y Europa": {
            "estados unidos": 4.5, "ee uu": 4.5, "eeuu": 4.5, "trump": 4.5,
            "europa": 4.0, "espana": 4.5, "reino unido": 4.5, "francia": 4.0,
            "alemania": 4.0, "ucrania": 4.5, "rusia": 4.5, "vaticano": 4.0,
        },
        "Mundo": {
            "china": 4.0, "israel": 4.5, "gaza": 4.5, "iran": 4.5, "japon": 4.0,
            "onu": 4.0, "ciencia": 3.5, "clima": 3.0,
        },
    },
    "Entretenimiento": {
        "Cine y Series": {
            "pelicula": 4.5, "peliculas": 4.5, "cine": 4.5, "netflix": 4.5,
            "serie": 4.5, "series": 4.5, "estreno": 4.0, "anime": 4.5, "temporada": 3.5,
        },
        "Música y Cultura": {
            "concierto": 4.5, "musica": 4.5, "spotify": 4.5, "cantante": 4.5,
            "artista": 4.0, "farandula": 4.5, "premios": 3.5, "cultura": 4.0,
        },
    },
}

DEFAULT_SUBCATEGORY: dict[str, str] = {
    "Deportes": "Fútbol Internacional",
    "Tecnología": "Gadgets y Apps",
    "Motor & EVs": "Lanzamientos",
    "Economía": "Empleo y Empresas",
    "Política": "Gobierno",
    "Seguridad": "Operativos",
    "Sociedad": "Servicios y Salud",
    "Internacional": "Mundo",
    "Entretenimiento": "Música y Cultura",
    "Actualidad": "Ecuador",
}


def classify_subcategory(
    category: str,
    title: str,
    summary: str = "",
    raw_categories: list[str] | None = None,
) -> str:
    """Deterministic, zero-cost subcategory classifier inside a thematic section."""
    rules = SUBCATEGORY_KEYWORDS.get(category)
    if not rules:
        return DEFAULT_SUBCATEGORY.get(category, "General")

    title_norm = normalize_title(title)
    summary_norm = normalize_title(summary)
    tags_norm = normalize_title(" ".join(raw_categories or []))
    combined = f"{title_norm} {summary_norm} {tags_norm}".strip()

    best_sub = ""
    best_score = 0.0
    for sub_name, kw_map in rules.items():
        score = 0.0
        for phrase, weight in kw_map.items():
            if _contains_phrase(title_norm, phrase):
                score += weight * 1.8
            elif _contains_phrase(combined, phrase):
                score += weight * 0.8
        if score > best_score:
            best_score = score
            best_sub = sub_name

    if best_score >= 2.0 and best_sub:
        return best_sub
    return DEFAULT_SUBCATEGORY.get(category, "General")


def classify_article(
    title: str,
    summary: str = "",
    raw_categories: list[str] | None = None,
    source_region: str = "Nacional",
    default_category: str | None = None,
    feed_scope: str = "general",
) -> tuple[str, str, str, bool]:
    """Return (category, subcategory, geo_tag, is_ecuador_focused)."""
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

    # Specialized niche feeds strongly anchor their dedicated section unless another topic overwhelms it
    if default_category and default_category in scores:
        scores[default_category] += 4.5 if feed_scope == "niche" else 1.5

    best_cat = max(scores.items(), key=lambda kv: kv[1])
    if best_cat[1] >= 2.0:
        category = best_cat[0]
    elif default_category and default_category in CATEGORIES:
        category = default_category
    else:
        category = "Actualidad"

    subcategory = classify_subcategory(category, title, summary, raw_categories)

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

    if feed_scope == "niche" and not has_ecuador_signal:
        geo_tag = "Internacional"
        is_ecuador_focused = False
    elif not has_ecuador_signal and category in ("Internacional", "Entretenimiento", "Motor & EVs"):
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

    return category, subcategory, geo_tag, is_ecuador_focused

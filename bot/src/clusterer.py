from __future__ import annotations

import hashlib
import math
import re
import unicodedata
from dataclasses import dataclass, field
from datetime import datetime, timezone
from typing import Any

from .classifier import classify_article
from .normalizer import ECUADOR_TZ, normalize_title

SPANISH_STOPWORDS = {
    "a", "al", "algo", "algunas", "algunos", "ante", "antes", "asi", "aun", "aunque",
    "bajo", "bien", "cada", "casi", "como", "con", "contra", "cual", "cuando", "cuanto",
    "de", "del", "desde", "despues", "donde", "dos", "durante", "e", "el", "ella", "ellas",
    "ellos", "en", "entre", "era", "eran", "es", "esa", "esas", "ese", "eso", "esos",
    "esta", "estaba", "estado", "estan", "estar", "estas", "este", "esto", "estos", "fue",
    "fueron", "gran", "ha", "habia", "hacer", "hacia", "han", "hasta", "hay", "hoy",
    "la", "las", "le", "les", "lo", "los", "mas", "mayor", "me", "menos", "mi", "mientras",
    "mismo", "muy", "nada", "ni", "no", "nos", "nueva", "nuevas", "nuevo", "nuevos", "o",
    "otra", "otras", "otro", "otros", "para", "parte", "pero", "poco", "poder", "por",
    "porque", "primer", "primera", "puede", "pueden", "que", "quien", "quienes", "se",
    "sea", "segun", "ser", "sera", "seran", "si", "sido", "siempre", "sin", "sobre",
    "solo", "son", "su", "sus", "tambien", "tan", "tanto", "te", "tendran", "tener",
    "tiene", "tienen", "toda", "todas", "todo", "todos", "tras", "tres", "tu", "un",
    "una", "unas", "uno", "unos", "va", "van", "vez", "ya", "y",
    # Generic news filler words in Ecuador
    "ecuador", "pais", "ano", "anos", "dia", "dias", "mes", "meses", "semana",
    "lunes", "martes", "miercoles", "jueves", "viernes", "sabado", "domingo",
    "enero", "febrero", "marzo", "abril", "mayo", "junio", "julio", "agosto",
    "septiembre", "octubre", "noviembre", "diciembre", "2025", "2026", "2027",
    "video", "especial", "resumen", "noticia", "noticias", "ultimas", "conoce",
    "mira", "asi", "cual", "cuales", "esto", "sabe", "aqui", "hora", "horas",
}

BREAKING_KEYWORDS = {
    "emergencia",
    "alerta",
    "sismo",
    "terremoto",
    "volcan",
    "erupcion",
    "corte de luz",
    "cortes de luz",
    "apagon",
    "apagones",
    "estado de excepcion",
    "lluvias",
    "tormentas",
    "inundacion",
    "inundaciones",
    "derrumbe",
    "carreteras cerradas",
    "via cerrada",
    "agua potable",
    "asesinato",
    "sicariato",
    "balacera",
    "secuestro",
    "captura",
    "juicio",
    "lavado de activos",
    "sentencia",
    "paro",
    "combustible",
    "salario basico",
}

# Geographic / multi-word boilerplate that should NOT merge two unrelated stories on their own
GEO_OR_GENERIC_TOKENS = {
    "estados", "unidos", "eeuu", "quito", "guayaquil", "cuenca", "esmeraldas",
    "manabi", "pichincha", "guayas", "azuay", "imbabura", "loja", "ambato",
    "manta", "portoviejo", "machala", "duran", "samborondon", "costa", "sierra",
    "amazonia", "norte", "sur", "noroeste", "centro", "liga", "barcelona",
    "nacional", "canton", "provincia", "provincias", "ciudad", "ecuatoriano",
    "ecuatorianos", "ecuatoriana", "ecuatorianas",
}

_CAP_TOKEN_RE = re.compile(r"\b[A-ZÁÉÍÓÚÑ][a-zA-ZáéíóúñÁÉÍÓÚÑ0-9]{2,}\b")


@dataclass
class StoryCluster:
    story_id: str
    title: str
    category: str
    subcategory: str
    geo_tag: str
    is_ecuador_focused: bool
    importance_score: float
    is_breaking: bool
    sources_count: int
    published_at: str
    updated_at: str
    image_url: str | None
    lead_url: str
    lead_source: str
    extractive_summary: str
    feed_scope: str = "general"
    ai_summary: str | None = None
    ai_bullets: list[str] = field(default_factory=list)
    one_liner: str | None = None
    widget_headline: str | None = None
    widget_summary: str | None = None
    perspectives: dict[str, Any] | None = None
    articles: list[dict[str, Any]] = field(default_factory=list)
    tokens: set[str] = field(default_factory=set, repr=False)
    entities: set[str] = field(default_factory=set, repr=False)


def _strip_accents(word: str) -> str:
    decomposed = unicodedata.normalize("NFKD", word.lower())
    return "".join(c for c in decomposed if not unicodedata.combining(c))


def extract_features(title: str) -> tuple[set[str], set[str]]:
    """Extract informative tokens and proper-noun/entity tokens from a headline."""
    norm = normalize_title(title)
    tokens = {
        tok
        for tok in norm.split()
        if len(tok) >= 3 and tok not in SPANISH_STOPWORDS and not tok.isdigit()
    }

    # Capitalized tokens (excluding the very first word of the headline unless ALL CAPS)
    entities: set[str] = set()
    for match in _CAP_TOKEN_RE.finditer(title):
        raw_word = match.group(0)
        if match.start() == 0 and not raw_word.isupper():
            continue
        cleaned = _strip_accents(raw_word)
        if cleaned not in SPANISH_STOPWORDS and len(cleaned) >= 3:
            entities.add(cleaned)

    return tokens, entities


def _parse_iso(ts: str) -> datetime:
    try:
        dt = datetime.fromisoformat(ts)
        if dt.tzinfo is None:
            dt = dt.replace(tzinfo=ECUADOR_TZ)
        return dt.astimezone(timezone.utc)
    except Exception:
        return datetime.now(timezone.utc)


def _similarity(
    tokens_a: set[str],
    entities_a: set[str],
    tokens_b: set[str],
    entities_b: set[str],
) -> tuple[float, int, int]:
    if not tokens_a or not tokens_b:
        return 0.0, 0, 0

    shared_tokens = tokens_a & tokens_b
    shared_entities = entities_a & entities_b

    if len(shared_tokens) < 2:
        return 0.0, len(shared_tokens), len(shared_entities)

    min_len = min(len(tokens_a), len(tokens_b))
    union_len = len(tokens_a | tokens_b)

    overlap = len(shared_tokens) / max(1, min_len)
    jaccard = len(shared_tokens) / max(1, union_len)
    entity_bonus = min(0.25, 0.12 * len(shared_entities))

    score = 0.55 * overlap + 0.45 * jaccard + entity_bonus
    return score, len(shared_tokens), len(shared_entities)


def _should_merge(
    tokens_a: set[str],
    entities_a: set[str],
    dt_a: datetime,
    tokens_b: set[str],
    entities_b: set[str],
    dt_b: datetime,
    window_hours: float = 48.0,
) -> float:
    if abs((dt_a - dt_b).total_seconds()) > window_hours * 3600:
        return 0.0

    shared_tokens = tokens_a & tokens_b
    non_geo_shared = shared_tokens - GEO_OR_GENERIC_TOKENS
    # Must share at least 2 meaningful tokens AND at least 1 non-geographic topic token
    if len(shared_tokens) < 2 or len(non_geo_shared) < 1:
        return 0.0
    # If only 2 shared tokens total, both must be substantive (or 1 non-geo entity + 1 non-geo token)
    if len(shared_tokens) == 2 and len(non_geo_shared) < 2:
        return 0.0

    non_geo_entities_shared = (entities_a & entities_b) - GEO_OR_GENERIC_TOKENS
    score, n_shared, _ = _similarity(tokens_a, entities_a - GEO_OR_GENERIC_TOKENS, tokens_b, entities_b - GEO_OR_GENERIC_TOKENS)

    if n_shared >= 3 and len(non_geo_shared) >= 2 and score >= 0.42:
        return score
    if n_shared >= 2 and len(non_geo_entities_shared) >= 2 and score >= 0.48:
        return score
    if n_shared >= 4 and len(non_geo_shared) >= 2 and (n_shared / max(1, min(len(tokens_a), len(tokens_b)))) >= 0.50:
        return score
    return 0.0


def _pick_lead_article(
    articles: list[dict[str, Any]],
    source_priorities: dict[str, int],
) -> dict[str, Any]:
    def rank_key(art: dict[str, Any]) -> tuple[int, int, int, int, str]:
        is_direct = 1 if "news.google.com" not in (art.get("url") or "") else 0
        has_img = 1 if art.get("image_url") else 0
        has_summary = 1 if (art.get("summary") or "").strip() else 0
        prio = source_priorities.get(art.get("source_id", ""), 5)
        return (is_direct, has_img, has_summary, prio, art.get("published_at", ""))

    return max(articles, key=rank_key)


def _compute_importance(
    articles: list[dict[str, Any]],
    category: str,
    is_ecuador_focused: bool,
    updated_dt: datetime,
    now_utc: datetime,
    source_priorities: dict[str, int],
) -> tuple[float, bool]:
    distinct_sources = {a["source_name"].lower().strip() for a in articles}
    n_sources = len(distinct_sources)

    # 1. Multi-source coverage (strongest importance signal)
    if n_sources == 1:
        coverage_score = 18.0
    elif n_sources == 2:
        coverage_score = 44.0
    elif n_sources == 3:
        coverage_score = 62.0
    elif n_sources == 4:
        coverage_score = 74.0
    else:
        coverage_score = min(84.0, 74.0 + (n_sources - 4) * 3.5)

    # 2. Recency decay (half-life ~14 hours)
    age_hours = max(0.0, (now_utc - updated_dt).total_seconds() / 3600.0)
    recency_score = 18.0 * math.exp(-age_hours / 18.0)

    # 3. Ecuador editorial relevance
    if is_ecuador_focused:
        ecuador_score = 12.0 if category in ("Seguridad", "Política", "Economía", "Sociedad") else 6.0
    else:
        ecuador_score = -10.0 if category == "Entretenimiento" else -3.0

    # 4. Breaking / high-impact keywords
    combined_titles = " ".join(normalize_title(a["title"]) for a in articles)
    breaking_hits = sum(1 for kw in BREAKING_KEYWORDS if kw in combined_titles)
    impact_score = min(14.0, breaking_hits * 5.0)

    # 5. Source authority tie-breaker (0 to 5 pts)
    max_prio = max((source_priorities.get(a.get("source_id", ""), 5) for a in articles), default=5)
    authority_score = max_prio * 0.5

    total = max(1.0, min(100.0, coverage_score + recency_score + ecuador_score + impact_score + authority_score))

    is_breaking = (
        (n_sources >= 3 and age_hours <= 8.0 and is_ecuador_focused)
        or (total >= 74.0 and age_hours <= 4.0 and is_ecuador_focused)
    )
    return round(total, 1), is_breaking


def _make_story_id(lead_title: str, published_day: str) -> str:
    seed = f"{published_day}:{normalize_title(lead_title)[:80]}"
    return "st_" + hashlib.sha256(seed.encode("utf-8")).hexdigest()[:12]


def cluster_articles(
    articles: list[dict[str, Any]],
    source_priorities: dict[str, int] | None = None,
    source_meta: dict[str, dict[str, Any]] | None = None,
    window_hours: float = 48.0,
) -> list[StoryCluster]:
    """Group related articles into ranked multi-source StoryClusters."""
    priorities = source_priorities or {}
    meta_by_id = source_meta or {}
    now_utc = datetime.now(timezone.utc)

    # Sort newest first so fresh lead headlines establish clusters naturally
    sorted_articles = sorted(
        articles,
        key=lambda a: a.get("published_at", ""),
        reverse=True,
    )

    # Intermediate working groups
    groups: list[dict[str, Any]] = []

    for art in sorted_articles:
        tokens, entities = extract_features(art.get("title", ""))
        dt = _parse_iso(art.get("published_at", ""))

        best_idx = -1
        best_sim = 0.0

        for idx, grp in enumerate(groups):
            sim = _should_merge(
                tokens,
                entities,
                dt,
                grp["tokens"],
                grp["entities"],
                grp["ref_dt"],
                window_hours=window_hours,
            )
            if sim > best_sim:
                best_sim = sim
                best_idx = idx

        if best_idx >= 0:
            grp = groups[best_idx]
            grp["articles"].append(art)
        else:
            groups.append(
                {
                    "articles": [art],
                    "tokens": set(tokens),
                    "entities": set(entities),
                    "ref_dt": dt,
                }
            )

    stories: list[StoryCluster] = []
    for grp in groups:
        grp_articles: list[dict[str, Any]] = grp["articles"]
        # Sort articles inside cluster by directness + published_at desc
        grp_articles.sort(
            key=lambda a: (
                1 if "news.google.com" not in (a.get("url") or "") else 0,
                a.get("published_at", ""),
            ),
            reverse=True,
        )

        lead = _pick_lead_article(grp_articles, priorities)

        # Classify using combined titles & lead summary for stronger signal
        combined_title = " ".join(a["title"] for a in grp_articles[:4])
        combined_summary = lead.get("summary") or ""
        raw_cats: list[str] = []
        for a in grp_articles:
            raw_cats.extend(a.get("categories") or [])

        # Determine whether cluster belongs to general Portada or is purely from specialized niche feeds
        scopes = [
            str(meta_by_id.get(a.get("source_id", ""), {}).get("feed_scope", "general"))
            for a in grp_articles
        ]
        cluster_scope = "general" if any(sc != "niche" for sc in scopes) else "niche"
        lead_meta = meta_by_id.get(lead.get("source_id", ""), {})
        default_category = lead_meta.get("default_category")
        if not default_category:
            for a in grp_articles:
                dc = meta_by_id.get(a.get("source_id", ""), {}).get("default_category")
                if dc:
                    default_category = dc
                    break

        category, subcategory, geo_tag, is_ecuador_focused = classify_article(
            title=combined_title,
            summary=combined_summary,
            raw_categories=raw_cats,
            source_region=lead.get("region", "Nacional"),
            default_category=default_category,
            feed_scope=cluster_scope,
        )

        pub_dates = [a.get("published_at", "") for a in grp_articles if a.get("published_at")]
        published_at = min(pub_dates) if pub_dates else lead.get("published_at", "")
        updated_at = max(pub_dates) if pub_dates else lead.get("published_at", "")
        updated_dt = _parse_iso(updated_at)

        # Best available image across covering outlets
        image_url = lead.get("image_url")
        if not image_url:
            for a in grp_articles:
                if a.get("image_url"):
                    image_url = a["image_url"]
                    break

        distinct_sources = []
        seen_src = set()
        for a in grp_articles:
            key = a["source_name"].lower().strip()
            if key not in seen_src:
                seen_src.add(key)
                distinct_sources.append(a["source_name"])

        importance_score, is_breaking = _compute_importance(
            articles=grp_articles,
            category=category,
            is_ecuador_focused=is_ecuador_focused,
            updated_dt=updated_dt,
            now_utc=now_utc,
            source_priorities=priorities,
        )

        # Extractive summary fallback (used immediately or when Gemini key is absent)
        extractive = (lead.get("summary") or "").strip()
        if not extractive:
            for a in grp_articles:
                if (a.get("summary") or "").strip():
                    extractive = a["summary"].strip()
                    break
        if not extractive:
            if len(distinct_sources) > 1:
                extractive = (
                    f"Cobertura reportada por {len(distinct_sources)} medios en Ecuador: "
                    + ", ".join(distinct_sources[:4])
                    + "."
                )
            else:
                extractive = f"Reportado por {lead['source_name']}."

        story_id = _make_story_id(lead["title"], published_at[:10])
        stories.append(
            StoryCluster(
                story_id=story_id,
                title=lead["title"],
                category=category,
                subcategory=subcategory,
                geo_tag=geo_tag,
                is_ecuador_focused=is_ecuador_focused,
                importance_score=importance_score,
                is_breaking=is_breaking,
                sources_count=len(distinct_sources),
                published_at=published_at,
                updated_at=updated_at,
                image_url=image_url,
                lead_url=lead["url"],
                lead_source=lead["source_name"],
                extractive_summary=extractive,
                feed_scope=cluster_scope,
                articles=grp_articles,
                tokens=grp["tokens"],
                entities=grp["entities"],
            )
        )

    # Sort stories by importance_score DESC, then updated_at DESC
    stories.sort(key=lambda s: (s.importance_score, s.updated_at), reverse=True)
    return stories

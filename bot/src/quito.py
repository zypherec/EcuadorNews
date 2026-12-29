from __future__ import annotations

import hashlib
import json
import re
import xml.etree.ElementTree as ET
from datetime import datetime, timedelta
from pathlib import Path
from typing import Any

import httpx

from .clusterer import StoryCluster
from .normalizer import ECUADOR_TZ, now_ecuador_iso

EPMAPS_RSS_URL = "https://www.aguaquito.gob.ec/feed/"

# Key Quito road corridors with verified reference coordinates for map pins
QUITO_CORRIDORS: list[tuple[str, tuple[str, ...], float, float]] = [
    ("Av. Simón Bolívar", ("simon bolivar", "simón bolívar"), -0.2065, -78.4580),
    ("Ruta Viva", ("ruta viva",), -0.2145, -78.4140),
    ("Túnel Guayasamín", ("tunel guayasamin", "túnel guayasamín", "guayasamin", "guayasamín"), -0.1947, -78.4638),
    ("Av. Mariscal Sucre", ("mariscal sucre", "occidental", "av. occidental"), -0.1912, -78.5085),
    ("Autopista Gral. Rumiñahui", ("autopista general ruminahui", "general rumiñahui", "autopista rumiñahui", "el trebol", "el trébol"), -0.2360, -78.4960),
    ("Av. 6 de Diciembre", ("6 de diciembre", "seis de diciembre"), -0.1720, -78.4800),
    ("Av. Eloy Alfaro", ("eloy alfaro",), -0.1665, -78.4775),
    ("Av. Amazonas", ("av. amazonas", "avenida amazonas"), -0.1775, -78.4865),
    ("Av. De Los Shyris", ("shyris", "de los shyris"), -0.1745, -78.4815),
    ("Av. Naciones Unidas", ("naciones unidas",), -0.1748, -78.4858),
    ("Panamericana Norte", ("panamericana norte", "carapungo", "calderon", "calderón"), -0.1060, -78.4450),
    ("Panamericana Sur", ("panamericana sur", "guamani", "guamaní", "quitumbe"), -0.2960, -78.5470),
    ("Av. Maldonado", ("av. maldonado", "avenida maldonado", "pedro vicente maldonado"), -0.2620, -78.5280),
    ("Av. Patria", ("av. patria", "avenida patria"), -0.2070, -78.4960),
    ("Av. Interoceánica", ("interoceanica", "interoceánica", "cumbaya", "cumbayá", "tumbaco"), -0.2045, -78.4310),
    ("Av. 10 de Agosto", ("10 de agosto", "diez de agosto"), -0.1780, -78.4925),
    ("Av. Prensa", ("av. de la prensa", "avenida de la prensa", "la prensa"), -0.1450, -78.4945),
    ("Redondel del Ciclista", ("redondel del ciclista",), -0.1710, -78.4635),
    ("Av. Oswaldo Guayasamín", ("oswaldo guayasamin", "oswaldo guayasamín"), -0.2030, -78.4420),
]

TRAFFIC_INCIDENT_KEYWORDS = (
    "cierre vial",
    "cierres viales",
    "via cerrada",
    "vía cerrada",
    "accidente",
    "siniestro",
    "choque",
    "volcamiento",
    "congestion",
    "congestión",
    "trafico",
    "tráfico",
    "desvio",
    "desvío",
    "contraflujo",
    "deslizamiento",
    "derrumbe",
    "inundacion",
    "inundación",
    "habilitada",
    "rehabilitada",
    "amt",
)

PICO_Y_PLACA_SUSPENSION_KEYWORDS = (
    "no hay pico y placa",
    "sin pico y placa",
    "suspende el pico y placa",
    "suspende pico y placa",
    "se suspende el pico y placa",
    "libre circulacion",
    "libre circulación",
    "no rige el pico y placa",
    "no regira el pico y placa",
    "no regirá el pico y placa",
)

OTHER_CITY_OR_UTILITY_RE = re.compile(
    r"\b(epmapse|interagua|etapa|cnel|emapa|esmeraldas|atacames|guayaquil|guayas|cuenca|azuay|manta|portoviejo|manabi|manabí|machala|el oro|duran|durán|samborondon|samborondón|ambato|loja|riobamba|milagro|babahoyo|quevedo|santo domingo|ibarra|latacunga)\b",
    re.I,
)

QUITO_STRICT_RE = re.compile(
    r"\b(quito|dmdq|epmaps|eeq|amt|cumbaya|cumbayá|tumbaco|conocoto|calderon|calderón|carapungo|quitumbe|iñaquito|inaquito|ruta viva|guayasamin|guayasamín|simon bolivar|simón bolívar)\b",
    re.I,
)

WATER_QUITO_RE = re.compile(
    r"\b(epmaps|agua de quito|agua potable)\b",
    re.I,
)

POWER_QUITO_RE = re.compile(
    r"\b(eeq|empresa electrica quito|empresa eléctrica quito|luz|energia electrica|energía eléctrica)\b",
    re.I,
)

OUTAGE_ACTION_RE = re.compile(
    r"\b(corte|cortes|suspension|suspensión|mantenimiento|reparacion|reparación|sin agua|sin luz|apagon|apagón|apagones|tanquero|tanqueros|interrupcion|interrupción|afectacion|afectación|restablecimiento|desabastecimiento)\b",
    re.I,
)


def _norm(text: str) -> str:
    return re.sub(r"\s+", " ", (text or "")).strip().lower()


def _parse_iso(dt_str: str) -> datetime | None:
    try:
        dt = datetime.fromisoformat(dt_str)
        if dt.tzinfo is None:
            return dt.replace(tzinfo=ECUADOR_TZ)
        return dt.astimezone(ECUADOR_TZ)
    except Exception:
        return None


def _is_quito_story(story: StoryCluster) -> bool:
    title_low = _norm(story.title)
    blob = _norm(f"{story.title} {story.one_liner or ''} {story.extractive_summary}")
    # Reject stories explicitly about another Ecuadorian city/utility unless Quito is directly in the headline
    if OTHER_CITY_OR_UTILITY_RE.search(blob) and not re.search(r"\b(quito|epmaps|eeq|amt)\b", title_low):
        return False
    if story.geo_tag.lower() == "quito":
        return True
    return bool(QUITO_STRICT_RE.search(blob))


def _fetch_epmaps_official_rss(timeout: float = 10.0) -> list[dict[str, Any]]:
    """Fetch official EPMAPS (Agua de Quito) RSS items safely without failing the pipeline."""
    notices: list[dict[str, Any]] = []
    try:
        with httpx.Client(timeout=timeout, follow_redirects=True, headers={"User-Agent": "EcuadorNewsBot/1.0"}) as client:
            resp = client.get(EPMAPS_RSS_URL)
            resp.raise_for_status()
            root = ET.fromstring(resp.text)

        cutoff = datetime.now(ECUADOR_TZ) - timedelta(days=5)
        for item in root.findall(".//item")[:8]:
            title = re.sub(r"\s+", " ", (item.findtext("title") or "")).strip()
            link = (item.findtext("link") or "").strip()
            desc_raw = item.findtext("description") or ""
            summary = re.sub(r"<[^>]+>", " ", desc_raw)
            summary = re.sub(r"\s+", " ", summary).strip()[:200]
            pub_raw = (item.findtext("pubDate") or "").strip()

            # Parse RFC-2822 pubDate cleanly
            pub_iso = now_ecuador_iso()
            try:
                from email.utils import parsedate_to_datetime
                dt = parsedate_to_datetime(pub_raw)
                if dt.tzinfo is None:
                    dt = dt.replace(tzinfo=ECUADOR_TZ)
                dt_ec = dt.astimezone(ECUADOR_TZ)
                if dt_ec < cutoff:
                    continue
                pub_iso = dt_ec.isoformat(timespec="seconds")
            except Exception:
                pass

            low = _norm(f"{title} {summary}")
            # Only surface genuine water outage / maintenance notices from EPMAPS (skip generic PR news)
            if not OUTAGE_ACTION_RE.search(low):
                continue

            nid = "epmaps_" + hashlib.sha1(f"{title}|{link}".encode("utf-8")).hexdigest()[:10]
            notices.append(
                {
                    "id": nid,
                    "service": "water",
                    "provider": "EPMAPS",
                    "title": title,
                    "summary": summary or "Comunicado oficial de Agua de Quito (EPMAPS).",
                    "source_name": "EPMAPS Oficial",
                    "published_at": pub_iso,
                    "url": link or "https://www.aguaquito.gob.ec/",
                }
            )
            if len(notices) >= 3:
                break
    except Exception as exc:
        print(f"[INFO] EPMAPS RSS omitido ({exc})")
    return notices


def build_and_export_quito_feed(
    stories: list[StoryCluster],
    output_path: Path,
) -> dict[str, Any]:
    """Extract Quito-specific Pico y Placa notices, road incidents, and water/power notices."""
    now = datetime.now(ECUADOR_TZ)
    cutoff_traffic = now - timedelta(hours=18)
    cutoff_services = now - timedelta(hours=72)
    cutoff_pico = now - timedelta(hours=48)

    pico_notice: dict[str, Any] | None = None
    traffic_alerts: list[dict[str, Any]] = []
    service_notices: list[dict[str, Any]] = []
    seen_corridors: set[str] = set()
    seen_service_ids: set[str] = set()

    for story in stories:
        if not _is_quito_story(story):
            continue

        blob = _norm(f"{story.title} {story.one_liner or ''} {story.extractive_summary}")
        story_dt = _parse_iso(story.updated_at or story.published_at) or now

        # 1. Extraordinary Pico y Placa suspension detector
        if pico_notice is None and story_dt >= cutoff_pico:
            if "pico y placa" in blob and any(kw in blob for kw in PICO_Y_PLACA_SUSPENSION_KEYWORDS):
                pico_notice = {
                    "status": "possible_suspension",
                    "title": story.title,
                    "summary": story.one_liner or story.extractive_summary,
                    "source_name": story.lead_source,
                    "published_at": story.updated_at or story.published_at,
                    "story_id": story.story_id,
                    "url": story.lead_url,
                }

        # 2. Quito road incidents / closures mapped to major corridors
        if story_dt >= cutoff_traffic and any(kw in blob for kw in TRAFFIC_INCIDENT_KEYWORDS):
            for corridor_name, patterns, lat, lon in QUITO_CORRIDORS:
                if corridor_name in seen_corridors:
                    continue
                if any(pat in blob for pat in patterns):
                    seen_corridors.add(corridor_name)
                    severity = "high" if any(
                        w in blob for w in ("cierre", "cerrada", "accidente", "siniestro", "volcamiento", "derrumbe", "deslizamiento")
                    ) else "medium"
                    traffic_alerts.append(
                        {
                            "id": f"tr_{story.story_id}",
                            "title": story.title,
                            "summary": story.one_liner or story.extractive_summary,
                            "corridor": corridor_name,
                            "latitude": lat,
                            "longitude": lon,
                            "severity": severity,
                            "source_name": story.lead_source,
                            "published_at": story.updated_at or story.published_at,
                            "story_id": story.story_id,
                            "url": story.lead_url,
                        }
                    )
                    break

        # 3. Water (EPMAPS) & Power (EEQ) service notices strictly affecting Quito
        if story_dt >= cutoff_services and story.story_id not in seen_service_ids:
            if OUTAGE_ACTION_RE.search(blob):
                is_water = bool(WATER_QUITO_RE.search(blob))
                is_power = bool(POWER_QUITO_RE.search(blob))
                if is_water or is_power:
                    seen_service_ids.add(story.story_id)
                    service_notices.append(
                        {
                            "id": f"sv_{story.story_id}",
                            "service": "water" if is_water else "power",
                            "provider": "EPMAPS" if is_water else "EEQ",
                            "title": story.title,
                            "summary": story.one_liner or story.extractive_summary,
                            "source_name": story.lead_source,
                            "published_at": story.updated_at or story.published_at,
                            "url": story.lead_url,
                        }
                    )

    # Supplement with official EPMAPS RSS items
    for official in _fetch_epmaps_official_rss():
        if len(service_notices) < 8:
            service_notices.append(official)

    payload: dict[str, Any] = {
        "schema_version": "1.0",
        "generated_at": now_ecuador_iso(),
        "city": "Quito",
        "pico_y_placa_notice": pico_notice,
        "traffic_alerts": traffic_alerts[:8],
        "service_notices": service_notices[:8],
    }

    output_path.parent.mkdir(parents=True, exist_ok=True)
    output_path.write_text(json.dumps(payload, ensure_ascii=False, indent=2), encoding="utf-8")
    print(
        f"[OK]  Quito EC: {len(traffic_alerts)} alertas viales, "
        f"{len(service_notices)} avisos agua/luz, "
        f"pico_y_placa={'aviso' if pico_notice else 'normal'}."
    )
    return payload

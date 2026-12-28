from __future__ import annotations

import calendar
import hashlib
import html
import re
import unicodedata
from datetime import datetime, timedelta, timezone
from email.utils import parsedate_to_datetime
from typing import Any
from urllib.parse import parse_qsl, urlencode, urlsplit, urlunsplit

from bs4 import BeautifulSoup

try:
    from zoneinfo import ZoneInfo

    ECUADOR_TZ = ZoneInfo("America/Guayaquil")
except Exception:  # pragma: no cover - fallback when system tzdata is unavailable
    ECUADOR_TZ = timezone(timedelta(hours=-5))

TRACKING_PARAMS = {
    "fbclid",
    "gclid",
    "mc_cid",
    "mc_eid",
    "ocid",
    "ref",
    "ref_src",
    "ref_url",
    "s",
    "taid",
}

_WHITESPACE_RE = re.compile(r"\s+")
_PUNCT_RE = re.compile(r"[^\w\s]", re.UNICODE)


def now_ecuador_iso() -> str:
    return datetime.now(ECUADOR_TZ).isoformat(timespec="seconds")


def clean_url(url: str) -> str:
    """Remove tracking query parameters and normalize scheme/host."""
    raw = (url or "").strip()
    if not raw:
        return ""
    parts = urlsplit(raw)
    filtered_query = [
        (k, v)
        for k, v in parse_qsl(parts.query, keep_blank_values=True)
        if not k.lower().startswith("utm_") and k.lower() not in TRACKING_PARAMS
    ]
    cleaned = urlunsplit(
        (
            parts.scheme.lower() or "https",
            parts.netloc.lower(),
            parts.path,
            urlencode(filtered_query, doseq=True),
            "",  # strip fragment
        )
    )
    return cleaned.rstrip("/") if parts.path == "/" else cleaned


def strip_html(raw: str | None, max_length: int = 600) -> str:
    """Strip HTML tags, unescape entities, and collapse whitespace."""
    if not raw:
        return ""
    soup = BeautifulSoup(raw, "html.parser")
    text = soup.get_text(separator=" ", strip=True)
    text = html.unescape(text)
    text = _WHITESPACE_RE.sub(" ", text).strip()
    if max_length and len(text) > max_length:
        text = text[: max_length - 1].rsplit(" ", 1)[0] + "…"
    return text


def extract_img_from_html(raw: str | None) -> str | None:
    if not raw:
        return None
    soup = BeautifulSoup(raw, "html.parser")
    img = soup.find("img")
    if img and img.get("src"):
        src = str(img["src"]).strip()
        if src.startswith(("http://", "https://")):
            return src
    return None


def clean_google_news_title(title: str, default_source: str) -> tuple[str, str]:
    """Split 'Headline - Publisher' produced by Google News RSS feeds."""
    clean = _WHITESPACE_RE.sub(" ", html.unescape(title or "")).strip()
    if " - " in clean:
        headline, publisher = clean.rsplit(" - ", 1)
        if headline.strip() and publisher.strip() and len(publisher.strip()) <= 60:
            return headline.strip(), publisher.strip()
    return clean, default_source


def normalize_title(title: str) -> str:
    """Lowercase, accent-free, punctuation-free headline for deduplication."""
    decomposed = unicodedata.normalize("NFKD", (title or "").lower())
    without_accents = "".join(c for c in decomposed if not unicodedata.combining(c))
    without_punct = _PUNCT_RE.sub(" ", without_accents)
    return _WHITESPACE_RE.sub(" ", without_punct).strip()


def make_article_id(canonical_url: str, normalized_title: str) -> str:
    seed = canonical_url or normalized_title
    return hashlib.sha256(seed.encode("utf-8")).hexdigest()[:16]


def parse_published_date(entry: Any) -> str:
    """Convert feedparser entry date into ISO-8601 in America/Guayaquil timezone."""
    for attr in ("published_parsed", "updated_parsed"):
        parsed = entry.get(attr)
        if parsed:
            try:
                ts = calendar.timegm(parsed)
                dt = datetime.fromtimestamp(ts, tz=timezone.utc).astimezone(ECUADOR_TZ)
                return dt.isoformat(timespec="seconds")
            except Exception:
                pass

    for attr in ("published", "updated"):
        raw = entry.get(attr)
        if raw:
            try:
                dt = parsedate_to_datetime(raw)
                if dt.tzinfo is None:
                    dt = dt.replace(tzinfo=timezone.utc)
                return dt.astimezone(ECUADOR_TZ).isoformat(timespec="seconds")
            except Exception:
                pass
            try:
                dt = datetime.fromisoformat(str(raw).replace("Z", "+00:00"))
                if dt.tzinfo is None:
                    dt = dt.replace(tzinfo=timezone.utc)
                return dt.astimezone(ECUADOR_TZ).isoformat(timespec="seconds")
            except Exception:
                pass

    return now_ecuador_iso()

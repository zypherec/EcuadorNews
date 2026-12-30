from __future__ import annotations

import json
import re
import time
from concurrent.futures import ThreadPoolExecutor, as_completed
from pathlib import Path
from typing import Any
from urllib.parse import urlsplit

import feedparser
import httpx

from .models import Article, FetchResult, Source
from .normalizer import (
    clean_google_news_title,
    clean_url,
    extract_img_from_html,
    make_article_id,
    normalize_title,
    now_ecuador_iso,
    parse_published_date,
    strip_html,
)

DEFAULT_HEADERS = {
    "User-Agent": (
        "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) "
        "AppleWebKit/537.36 (KHTML, like Gecko) "
        "Chrome/131.0.0.0 Safari/537.36 EcuadorNewsBot/0.1"
    ),
    "Accept": "application/rss+xml, application/xml, application/atom+xml, text/xml, */*;q=0.8",
    "Accept-Language": "es-EC,es;q=0.9,en;q=0.5",
}


def load_sources(config_path: Path, source_id: str | None = None) -> list[Source]:
    data = json.loads(config_path.read_text(encoding="utf-8"))
    sources: list[Source] = []
    for raw in data.get("sources", []):
        src = Source(
            id=raw["id"],
            name=raw["name"],
            url=raw["url"],
            type=raw.get("type", "rss"),
            region=raw.get("region", "Nacional"),
            priority=int(raw.get("priority", 5)),
            enabled=bool(raw.get("enabled", True)),
            feed_scope=str(raw.get("feed_scope", "general")),
            default_category=raw.get("default_category"),
        )
        if not src.enabled:
            continue
        if source_id and src.id != source_id:
            continue
        sources.append(src)
    return sources


def _extract_image(entry: Any) -> str | None:
    media_content = entry.get("media_content") or []
    for media in media_content:
        url = media.get("url")
        if url and str(url).startswith(("http://", "https://")):
            return str(url)

    media_thumb = entry.get("media_thumbnail") or []
    for thumb in media_thumb:
        url = thumb.get("url")
        if url and str(url).startswith(("http://", "https://")):
            return str(url)

    for enc in entry.get("enclosures") or []:
        href = enc.get("href") or enc.get("url")
        enc_type = str(enc.get("type") or "")
        if href and ("image" in enc_type or str(href).lower().endswith((".jpg", ".jpeg", ".png", ".webp"))):
            return str(href)

    for content_block in entry.get("content") or []:
        img = extract_img_from_html(content_block.get("value"))
        if img:
            return img

    return extract_img_from_html(entry.get("summary") or entry.get("description"))


def _extract_categories(entry: Any) -> list[str]:
    tags: list[str] = []
    seen: set[str] = set()
    for tag in entry.get("tags") or []:
        term = (tag.get("term") or tag.get("label") or "").strip()
        if term and term.lower() not in seen:
            seen.add(term.lower())
            tags.append(term)
    return tags[:6]


IGNORED_TITLES = {
    "directorio de secciones",
    "portada",
    "inicio",
    "ultimas noticias",
}


def _is_non_article(canonical_url: str, norm_title: str) -> bool:
    if not norm_title or len(norm_title) < 12 or norm_title in IGNORED_TITLES:
        return True
    parsed_url = urlsplit(canonical_url)
    # Skip root homepage links (e.g. https://www.primicias.ec)
    if parsed_url.path in ("", "/") and not parsed_url.query:
        return True
    return False


def fetch_source(source: Source, timeout: float = 15.0, max_items: int = 30) -> FetchResult:
    start = time.monotonic()
    fetched_at = now_ecuador_iso()

    try:
        with httpx.Client(
            headers=DEFAULT_HEADERS,
            timeout=timeout,
            follow_redirects=True,
        ) as client:
            resp = client.get(source.url)
            resp.raise_for_status()
            parsed = feedparser.parse(resp.content)
    except Exception as exc:
        elapsed_ms = int((time.monotonic() - start) * 1000)
        return FetchResult(source=source, ok=False, error=str(exc), elapsed_ms=elapsed_ms)

    entries = parsed.entries or []
    if not entries and parsed.bozo:
        elapsed_ms = int((time.monotonic() - start) * 1000)
        return FetchResult(
            source=source,
            ok=False,
            error=f"Feed inválido: {parsed.bozo_exception}",
            elapsed_ms=elapsed_ms,
        )

    articles: list[Article] = []
    for entry in entries[:max_items]:
        raw_title = str(entry.get("title") or "").strip()
        raw_link = str(entry.get("link") or "").strip()
        if not raw_title or not raw_link:
            continue

        source_name = source.name
        if source.type == "google_news":
            title, detected_publisher = clean_google_news_title(raw_title, source.name)
            entry_source = entry.get("source")
            if source.id == "google_news_ec":
                if isinstance(entry_source, dict) and entry_source.get("title"):
                    source_name = str(entry_source["title"]).strip()
                else:
                    source_name = detected_publisher
        else:
            title = strip_html(raw_title, max_length=300)

        canonical_url = clean_url(raw_link)
        norm_title = normalize_title(title)
        if _is_non_article(canonical_url, norm_title):
            continue

        raw_summary = entry.get("summary") or entry.get("description") or ""
        summary = strip_html(raw_summary, max_length=500)
        # Google News RSS summary often just repeats the headline + publisher
        if source.type == "google_news" and normalize_title(summary).startswith(norm_title[:40]):
            summary = ""

        # Preserve rich RSS HTML body only for specialized niche feeds (native magazine reader)
        content_html = ""
        if source.feed_scope == "niche":
            content_blocks = entry.get("content") or []
            rich_html = str(content_blocks[0].get("value") or "") if content_blocks else ""
            raw_sum_str = str(raw_summary or "")
            best_html = rich_html if len(rich_html) >= len(raw_sum_str) else raw_sum_str
            content_html = best_html[:60_000]

        article = Article(
            id=make_article_id(canonical_url, norm_title),
            source_id=source.id,
            source_name=source_name,
            region=source.region,
            title=title,
            normalized_title=norm_title,
            url=canonical_url,
            summary=summary,
            image_url=_extract_image(entry),
            author=(entry.get("author") or None),
            categories=_extract_categories(entry),
            published_at=parse_published_date(entry),
            fetched_at=fetched_at,
            content_html=content_html,
        )
        articles.append(article)

    elapsed_ms = int((time.monotonic() - start) * 1000)
    return FetchResult(source=source, articles=articles, ok=True, elapsed_ms=elapsed_ms)


_OG_IMAGE_RE = re.compile(
    r'<meta[^>]+(?:property|name)=["\'](?:og:image|twitter:image)["\'][^>]+content=["\']([^"\']+)["\']',
    re.IGNORECASE,
)
_OG_IMAGE_REV_RE = re.compile(
    r'<meta[^>]+content=["\']([^"\']+)["\'][^>]+(?:property|name)=["\'](?:og:image|twitter:image)["\']',
    re.IGNORECASE,
)


def _fetch_og_image(url: str, timeout: float = 7.0) -> str | None:
    if not url or "news.google.com" in url:
        return None
    try:
        with httpx.Client(
            headers={"User-Agent": DEFAULT_HEADERS["User-Agent"], "Accept": "text/html,*/*;q=0.8"},
            timeout=timeout,
            follow_redirects=True,
        ) as client:
            resp = client.get(url)
            if resp.status_code >= 400:
                return None
            # WordPress sites (El Comercio, TC, Plan V) sometimes place og:image after inline CSS
            head_html = resp.text[:140000]
            match = _OG_IMAGE_RE.search(head_html) or _OG_IMAGE_REV_RE.search(head_html)
            if match:
                img = match.group(1).strip()
                if img.startswith(("http://", "https://")):
                    return img
    except Exception:
        return None
    return None


def enrich_missing_images(articles: list[Article], max_lookups: int = 45) -> int:
    """Fetch og:image concurrently for direct articles missing RSS thumbnails."""
    targets = [
        a for a in articles
        if not a.image_url and a.url and "news.google.com" not in a.url
    ][:max_lookups]
    if not targets:
        return 0

    found = 0
    with ThreadPoolExecutor(max_workers=10) as pool:
        future_map = {pool.submit(_fetch_og_image, art.url): art for art in targets}
        for future in as_completed(future_map):
            art = future_map[future]
            try:
                img = future.result()
                if img:
                    art.image_url = img
                    found += 1
            except Exception:
                pass
    return found


def backfill_missing_images(rows: list[dict[str, Any]], max_lookups: int = 60) -> dict[str, str]:
    """Backfill og:image for existing DB rows (returns {article_id: image_url})."""
    targets = [
        r for r in rows
        if not r.get("image_url") and r.get("url") and "news.google.com" not in r["url"]
    ][:max_lookups]
    if not targets:
        return {}

    updates: dict[str, str] = {}
    with ThreadPoolExecutor(max_workers=10) as pool:
        future_map = {pool.submit(_fetch_og_image, row["url"]): row for row in targets}
        for future in as_completed(future_map):
            row = future_map[future]
            try:
                img = future.result()
                if img:
                    updates[row["id"]] = img
            except Exception:
                pass
    return updates


def fetch_all_sources(
    sources: list[Source],
    max_workers: int = 8,
    timeout: float = 15.0,
) -> list[FetchResult]:
    results: list[FetchResult] = []
    with ThreadPoolExecutor(max_workers=min(max_workers, max(1, len(sources)))) as pool:
        future_map = {
            pool.submit(fetch_source, src, timeout): src
            for src in sources
        }
        for future in as_completed(future_map):
            results.append(future.result())

    # Sort direct RSS feeds first (higher priority first), aggregate Google News last
    results.sort(
        key=lambda r: (
            1 if r.source.id == "google_news_ec" else 0,
            1 if r.source.type == "google_news" else 0,
            -r.source.priority,
            r.source.name,
        )
    )
    return results

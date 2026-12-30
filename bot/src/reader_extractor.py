from __future__ import annotations

import html
import json
import re
from concurrent.futures import ThreadPoolExecutor, as_completed
from html.parser import HTMLParser
from pathlib import Path
from typing import Any
from urllib.parse import urljoin

import httpx

from .clusterer import StoryCluster
from .fetcher import DEFAULT_HEADERS
from .normalizer import now_ecuador_iso

_BOILERPLATE_PATTERNS = (
    "en applesfera |",
    "en xataka |",
    "en genbeta |",
    "en motorpasión |",
    "en motorpasion |",
    "también te puede interesar",
    "tambien te puede interesar",
    "te puede interesar",
    "lee también",
    "lee tambien",
    "artículos relacionados",
    "articulos relacionados",
    "suscríbete",
    "suscribete",
    "inicia sesión",
    "inicia sesion",
    "compartir en",
    "aceptar cookies",
    "política de privacidad",
    "politica de privacidad",
    "todos los derechos reservados",
    "imagen |",
    "foto |",
    "portada |",
    "vía |",
    "via |",
    "ver más comentarios",
    "ver mas comentarios",
)

_SKIP_IMAGE_SUBSTRINGS = (
    "1x1",
    "pixel",
    "beacon",
    "gravatar",
    "avatar",
    "doubleclick",
    "feedburner",
    "feeds.feedburner",
    "scorecardresearch",
    "facebook.com/tr",
    "/emoji/",
    "icon",
    "logo",
    ".svg",
    "spinner",
    "blank.gif",
)

_IGNORED_TAGS = {"script", "style", "noscript", "iframe", "form", "button", "nav", "footer", "aside", "svg"}


class _ArticleHTMLToBlocks(HTMLParser):
    """Lightweight, dependency-free HTML-to-structured-blocks parser for native iOS magazine rendering."""

    def __init__(self, base_url: str = "") -> None:
        super().__init__(convert_charrefs=True)
        self.base_url = base_url
        self.blocks: list[dict[str, str]] = []
        self._skip_depth = 0
        self._current_block_type: str | None = None
        self._buffer: list[str] = []
        self._in_figcaption = False
        self._caption_buf: list[str] = []
        self._pending_image_idx: int | None = None
        self._seen_images: set[str] = set()

    def _flush_text(self) -> None:
        if not self._current_block_type:
            self._buffer.clear()
            return
        raw = "".join(self._buffer)
        clean = re.sub(r"\s+", " ", html.unescape(raw)).strip()
        block_type = self._current_block_type
        self._buffer.clear()
        self._current_block_type = None

        if not clean:
            return
        if block_type == "paragraph" and len(clean) < 25:
            return
        if block_type == "heading" and len(clean) < 4:
            return
        if block_type == "list_item" and len(clean) < 12:
            return

        lower = clean.lower()
        if any(pat in lower for pat in _BOILERPLATE_PATTERNS) and len(clean) < 220:
            return
        # Drop pure promotional link stubs like "Ver oferta en Amazon"
        if lower.startswith(("ver oferta", "comprar en ", "descargar en ", "síguenos en ", "siguenos en ")):
            return

        self.blocks.append({"type": block_type, "text": clean})

    def handle_starttag(self, tag: str, attrs: list[tuple[str, str | None]]) -> None:
        t = tag.lower()
        if t in _IGNORED_TAGS:
            self._skip_depth += 1
            return
        if self._skip_depth > 0:
            return

        attr_map = {k.lower(): (v or "") for k, v in attrs}

        if t == "figcaption":
            self._in_figcaption = True
            self._caption_buf.clear()
            return

        if t in ("h2", "h3", "h4"):
            self._flush_text()
            self._current_block_type = "heading"
        elif t == "blockquote":
            self._flush_text()
            self._current_block_type = "quote"
        elif t == "li":
            self._flush_text()
            self._current_block_type = "list_item"
        elif t == "p":
            # Keep quote block type if <p> is nested inside <blockquote>
            if self._current_block_type != "quote":
                self._flush_text()
                self._current_block_type = "paragraph"
        elif t == "br":
            if self._current_block_type:
                self._buffer.append(" ")
        elif t == "img":
            src = (
                attr_map.get("data-src")
                or attr_map.get("data-lazy-src")
                or attr_map.get("data-original")
                or attr_map.get("src")
                or ""
            ).strip()
            if not src and attr_map.get("srcset"):
                first = attr_map["srcset"].split(",")[0].strip().split(" ")[0]
                src = first.strip()
            if src:
                if self.base_url and not src.startswith(("http://", "https://", "data:")):
                    src = urljoin(self.base_url, src)
                lower_src = src.lower()
                if (
                    src.startswith(("http://", "https://"))
                    and not any(bad in lower_src for bad in _SKIP_IMAGE_SUBSTRINGS)
                    and src not in self._seen_images
                ):
                    # Skip explicitly tiny tracking icons
                    w = attr_map.get("width", "")
                    h = attr_map.get("height", "")
                    if (w.isdigit() and int(w) < 120) or (h.isdigit() and int(h) < 80):
                        return
                    self._flush_text()
                    self._seen_images.add(src)
                    alt = re.sub(r"\s+", " ", attr_map.get("alt", "")).strip()
                    block: dict[str, str] = {"type": "image", "url": src}
                    if alt and len(alt) <= 180:
                        block["caption"] = alt
                    self.blocks.append(block)
                    self._pending_image_idx = len(self.blocks) - 1

    def handle_endtag(self, tag: str) -> None:
        t = tag.lower()
        if t in _IGNORED_TAGS:
            self._skip_depth = max(0, self._skip_depth - 1)
            return
        if self._skip_depth > 0:
            return

        if t == "figcaption":
            self._in_figcaption = False
            cap = re.sub(r"\s+", " ", html.unescape("".join(self._caption_buf))).strip()
            self._caption_buf.clear()
            if cap and self._pending_image_idx is not None and self._pending_image_idx < len(self.blocks):
                self.blocks[self._pending_image_idx]["caption"] = cap[:180]
            self._pending_image_idx = None
            return

        if t in ("h2", "h3", "h4", "blockquote", "li", "p"):
            self._flush_text()

    def handle_data(self, data: str) -> None:
        if self._skip_depth > 0:
            return
        if self._in_figcaption:
            self._caption_buf.append(data)
            return
        if self._current_block_type:
            self._buffer.append(data)


def parse_html_to_blocks(
    raw_html: str,
    base_url: str = "",
    hero_image_url: str | None = None,
    max_blocks: int = 45,
) -> list[dict[str, str]]:
    if not raw_html or not raw_html.strip():
        return []

    parser = _ArticleHTMLToBlocks(base_url=base_url)
    try:
        parser.feed(raw_html)
        parser.close()
    except Exception:
        return []

    cleaned: list[dict[str, str]] = []
    hero_norm = (hero_image_url or "").split("?")[0].strip().lower()
    seen_texts: set[str] = set()
    img_count = 0

    for idx, blk in enumerate(parser.blocks):
        btype = blk.get("type")
        if btype == "image":
            img_url = blk.get("url", "")
            img_norm = img_url.split("?")[0].strip().lower()
            # Avoid repeating the hero photo right at the very top of the article
            if hero_norm and img_norm == hero_norm and idx <= 2:
                continue
            if img_count >= 5:
                continue
            img_count += 1
            cleaned.append(blk)
        else:
            txt = blk.get("text", "").strip()
            norm = txt.lower()
            if not txt or norm in seen_texts:
                continue
            seen_texts.add(norm)
            cleaned.append(blk)

        if len(cleaned) >= max_blocks:
            break

    # Trim trailing dangling headings with no following content
    while cleaned and cleaned[-1].get("type") == "heading":
        cleaned.pop()

    return cleaned


def _word_count(blocks: list[dict[str, str]]) -> int:
    return sum(
        len(b.get("text", "").split())
        for b in blocks
        if b.get("type") != "image"
    )


def _extract_web_article_html(url: str, timeout: float = 10.0) -> str:
    if not url or "news.google.com" in url:
        return ""
    try:
        with httpx.Client(
            headers={"User-Agent": DEFAULT_HEADERS["User-Agent"], "Accept": "text/html,*/*;q=0.8"},
            timeout=timeout,
            follow_redirects=True,
        ) as client:
            resp = client.get(url)
            if resp.status_code >= 400:
                return ""
            page = resp.text
    except Exception:
        return ""

    # Prefer <article> or <main> container for clean Reader Mode extraction
    for pattern in (
        r"<article\b[^>]*>(.*?)</article>",
        r"<main\b[^>]*>(.*?)</main>",
    ):
        matches = re.findall(pattern, page, flags=re.S | re.I)
        if matches:
            best = max(matches, key=len)
            if len(best) > 400:
                return best
    return page[:220_000]


def _extract_for_story(story: StoryCluster) -> dict[str, Any]:
    lead_art = story.articles[0] if story.articles else {}
    author = (lead_art.get("author") or "").strip() or None
    rss_html = (lead_art.get("content_html") or "").strip()

    blocks = parse_html_to_blocks(
        raw_html=rss_html,
        base_url=story.lead_url,
        hero_image_url=story.image_url,
    )
    wc = _word_count(blocks)
    extraction_source = "rss_full"

    # If RSS only provided an excerpt (< 120 words), attempt clean web reader extraction
    if wc < 120 and story.lead_url:
        web_html = _extract_web_article_html(story.lead_url)
        web_blocks = parse_html_to_blocks(
            raw_html=web_html,
            base_url=story.lead_url,
            hero_image_url=story.image_url,
        )
        web_wc = _word_count(web_blocks)
        if web_wc > wc and web_wc >= 90:
            blocks = web_blocks
            wc = web_wc
            extraction_source = "web_reader"
        elif wc < 50:
            extraction_source = "excerpt"

    reading_minutes = max(1, min(20, round(wc / 205))) if wc >= 60 else 1

    return {
        "story_id": story.story_id,
        "author": author,
        "reading_minutes": reading_minutes,
        "word_count": wc,
        "extraction_source": extraction_source,
        "blocks": blocks,
    }


def build_and_export_niche_articles(
    stories: list[StoryCluster],
    output_path: Path,
    max_articles: int = 120,
) -> int:
    """Build structured full-text articles for specialized niche stories only."""
    niche_stories = sorted(
        [s for s in stories if s.feed_scope == "niche"],
        key=lambda s: (s.updated_at, s.importance_score),
        reverse=True,
    )[:max_articles]

    articles_map: dict[str, dict[str, Any]] = {}
    if niche_stories:
        with ThreadPoolExecutor(max_workers=8) as pool:
            future_map = {pool.submit(_extract_for_story, st): st for st in niche_stories}
            for fut in as_completed(future_map):
                st = future_map[fut]
                try:
                    item = fut.result()
                    if item["blocks"]:
                        articles_map[st.story_id] = item
                except Exception:
                    pass

    payload = {
        "schema_version": "1.0",
        "generated_at": now_ecuador_iso(),
        "count": len(articles_map),
        "articles": articles_map,
    }
    output_path.parent.mkdir(parents=True, exist_ok=True)
    output_path.write_text(
        json.dumps(payload, ensure_ascii=False),
        encoding="utf-8",
    )
    return len(articles_map)

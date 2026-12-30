from __future__ import annotations

from dataclasses import dataclass, field


@dataclass
class Source:
    id: str
    name: str
    url: str
    type: str = "rss"
    region: str = "Nacional"
    priority: int = 5
    enabled: bool = True
    feed_scope: str = "general"  # "general" (Portada + Secciones) | "niche" (solo Secciones)
    default_category: str | None = None


@dataclass
class Article:
    id: str
    source_id: str
    source_name: str
    region: str
    title: str
    normalized_title: str
    url: str
    summary: str
    image_url: str | None
    author: str | None
    categories: list[str] = field(default_factory=list)
    published_at: str = ""
    fetched_at: str = ""
    content_html: str = ""


@dataclass
class FetchResult:
    source: Source
    articles: list[Article] = field(default_factory=list)
    ok: bool = True
    error: str | None = None
    elapsed_ms: int = 0

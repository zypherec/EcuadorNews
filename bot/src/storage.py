from __future__ import annotations

import json
import sqlite3
from pathlib import Path
from typing import Any

from .clusterer import StoryCluster
from .models import Article
from .normalizer import now_ecuador_iso


class NewsStorage:
    def __init__(self, db_path: Path) -> None:
        self.db_path = db_path
        self.db_path.parent.mkdir(parents=True, exist_ok=True)
        self._init_schema()

    def _connect(self) -> sqlite3.Connection:
        conn = sqlite3.connect(self.db_path)
        conn.row_factory = sqlite3.Row
        return conn

    def _init_schema(self) -> None:
        with self._connect() as conn:
            conn.executescript(
                """
                CREATE TABLE IF NOT EXISTS articles (
                    id TEXT PRIMARY KEY,
                    source_id TEXT NOT NULL,
                    source_name TEXT NOT NULL,
                    region TEXT NOT NULL,
                    title TEXT NOT NULL,
                    normalized_title TEXT NOT NULL,
                    url TEXT NOT NULL UNIQUE,
                    summary TEXT NOT NULL DEFAULT '',
                    image_url TEXT,
                    author TEXT,
                    categories TEXT NOT NULL DEFAULT '[]',
                    published_at TEXT NOT NULL,
                    fetched_at TEXT NOT NULL,
                    content_html TEXT NOT NULL DEFAULT '',
                    story_id TEXT,
                    ai_summary TEXT,
                    importance_score REAL NOT NULL DEFAULT 0.0
                );

                CREATE INDEX IF NOT EXISTS idx_articles_published
                    ON articles (published_at DESC);

                CREATE INDEX IF NOT EXISTS idx_articles_norm_title
                    ON articles (normalized_title);

                CREATE INDEX IF NOT EXISTS idx_articles_source
                    ON articles (source_id);

                CREATE TABLE IF NOT EXISTS stories (
                    story_id TEXT PRIMARY KEY,
                    title TEXT NOT NULL,
                    category TEXT NOT NULL,
                    subcategory TEXT NOT NULL DEFAULT '',
                    geo_tag TEXT NOT NULL,
                    is_ecuador_focused INTEGER NOT NULL DEFAULT 1,
                    feed_scope TEXT NOT NULL DEFAULT 'general',
                    importance_score REAL NOT NULL DEFAULT 0.0,
                    is_breaking INTEGER NOT NULL DEFAULT 0,
                    sources_count INTEGER NOT NULL DEFAULT 1,
                    published_at TEXT NOT NULL,
                    updated_at TEXT NOT NULL,
                    image_url TEXT,
                    lead_url TEXT NOT NULL,
                    lead_source TEXT NOT NULL,
                    summary_one_liner TEXT NOT NULL DEFAULT '',
                    summary_bullets TEXT NOT NULL DEFAULT '[]',
                    summary_source TEXT NOT NULL DEFAULT 'extractive',
                    summarized_sources_count INTEGER NOT NULL DEFAULT 0,
                    perspectives_json TEXT,
                    widget_headline TEXT,
                    widget_summary TEXT
                );

                CREATE INDEX IF NOT EXISTS idx_stories_importance
                    ON stories (importance_score DESC, updated_at DESC);

                CREATE TABLE IF NOT EXISTS briefings (
                    id TEXT PRIMARY KEY,
                    edition TEXT NOT NULL,
                    date_ec TEXT NOT NULL,
                    generated_at TEXT NOT NULL,
                    generated_by TEXT NOT NULL,
                    headline TEXT NOT NULL,
                    intro TEXT NOT NULL,
                    highlights TEXT NOT NULL DEFAULT '[]',
                    payload_json TEXT
                );

                CREATE TABLE IF NOT EXISTS fetch_runs (
                    id INTEGER PRIMARY KEY AUTOINCREMENT,
                    started_at TEXT NOT NULL,
                    finished_at TEXT NOT NULL,
                    sources_ok INTEGER NOT NULL,
                    sources_failed INTEGER NOT NULL,
                    articles_found INTEGER NOT NULL,
                    articles_inserted INTEGER NOT NULL
                );
                """
            )
            # Safe migration for existing SQLite caches in GitHub Actions
            art_cols = {row["name"] for row in conn.execute("PRAGMA table_info(articles)").fetchall()}
            if "content_html" not in art_cols:
                conn.execute("ALTER TABLE articles ADD COLUMN content_html TEXT NOT NULL DEFAULT ''")
            cols = {row["name"] for row in conn.execute("PRAGMA table_info(stories)").fetchall()}
            if "subcategory" not in cols:
                conn.execute("ALTER TABLE stories ADD COLUMN subcategory TEXT NOT NULL DEFAULT ''")
            if "feed_scope" not in cols:
                conn.execute("ALTER TABLE stories ADD COLUMN feed_scope TEXT NOT NULL DEFAULT 'general'")
            if "perspectives_json" not in cols:
                conn.execute("ALTER TABLE stories ADD COLUMN perspectives_json TEXT")
            if "widget_headline" not in cols:
                conn.execute("ALTER TABLE stories ADD COLUMN widget_headline TEXT")
            if "widget_summary" not in cols:
                conn.execute("ALTER TABLE stories ADD COLUMN widget_summary TEXT")
            b_cols = {row["name"] for row in conn.execute("PRAGMA table_info(briefings)").fetchall()}
            if "payload_json" not in b_cols:
                conn.execute("ALTER TABLE briefings ADD COLUMN payload_json TEXT")

    def save_articles(self, articles: list[Article]) -> tuple[int, int]:
        """Insert articles deduplicating by URL and normalized title."""
        inserted = 0
        skipped = 0

        with self._connect() as conn:
            for article in articles:
                if not article.title or not article.url:
                    skipped += 1
                    continue

                dup = conn.execute(
                    "SELECT id, image_url, content_html FROM articles WHERE url = ? OR normalized_title = ? LIMIT 1",
                    (article.url, article.normalized_title),
                ).fetchone()
                if dup:
                    if not dup["image_url"] and article.image_url:
                        conn.execute(
                            "UPDATE articles SET image_url = ? WHERE id = ?",
                            (article.image_url, dup["id"]),
                        )
                    if not (dup["content_html"] or "").strip() and article.content_html:
                        conn.execute(
                            "UPDATE articles SET content_html = ? WHERE id = ?",
                            (article.content_html, dup["id"]),
                        )
                    skipped += 1
                    continue

                conn.execute(
                    """
                    INSERT OR IGNORE INTO articles (
                        id, source_id, source_name, region, title, normalized_title,
                        url, summary, image_url, author, categories, published_at, fetched_at, content_html
                    ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                    """,
                    (
                        article.id,
                        article.source_id,
                        article.source_name,
                        article.region,
                        article.title,
                        article.normalized_title,
                        article.url,
                        article.summary,
                        article.image_url,
                        article.author,
                        json.dumps(article.categories, ensure_ascii=False),
                        article.published_at,
                        article.fetched_at,
                        article.content_html,
                    ),
                )
                inserted += 1

        return inserted, skipped

    def load_cached_story_summaries(self) -> dict[str, dict[str, Any]]:
        with self._connect() as conn:
            rows = conn.execute(
                """
                SELECT story_id, summary_one_liner, summary_bullets,
                       summary_source, summarized_sources_count, perspectives_json,
                       widget_headline, widget_summary
                FROM stories
                WHERE summary_source = 'gemini'
                """
            ).fetchall()

        cached: dict[str, dict[str, Any]] = {}
        for row in rows:
            try:
                bullets = json.loads(row["summary_bullets"] or "[]")
            except Exception:
                bullets = []
            try:
                perspectives = json.loads(row["perspectives_json"]) if row["perspectives_json"] else None
            except Exception:
                perspectives = None
            cached[row["story_id"]] = {
                "summary_one_liner": row["summary_one_liner"],
                "summary_bullets": bullets,
                "summary_source": row["summary_source"],
                "summarized_sources_count": int(row["summarized_sources_count"] or 0),
                "perspectives": perspectives,
                "widget_headline": row["widget_headline"],
                "widget_summary": row["widget_summary"],
            }
        return cached

    def save_stories(self, stories: list[StoryCluster]) -> None:
        with self._connect() as conn:
            conn.execute("DELETE FROM stories")
            for s in stories:
                conn.execute(
                    """
                    INSERT OR REPLACE INTO stories (
                        story_id, title, category, subcategory, geo_tag, is_ecuador_focused,
                        feed_scope, importance_score, is_breaking, sources_count,
                        published_at, updated_at, image_url, lead_url, lead_source,
                        summary_one_liner, summary_bullets, summary_source,
                        summarized_sources_count, perspectives_json,
                        widget_headline, widget_summary
                    ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                    """,
                    (
                        s.story_id,
                        s.title,
                        s.category,
                        s.subcategory,
                        s.geo_tag,
                        1 if s.is_ecuador_focused else 0,
                        s.feed_scope,
                        s.importance_score,
                        1 if s.is_breaking else 0,
                        s.sources_count,
                        s.published_at,
                        s.updated_at,
                        s.image_url,
                        s.lead_url,
                        s.lead_source,
                        s.one_liner or s.extractive_summary,
                        json.dumps(s.ai_bullets, ensure_ascii=False),
                        s.ai_summary or "extractive",
                        s.sources_count if s.ai_summary == "gemini" else 0,
                        json.dumps(s.perspectives, ensure_ascii=False) if s.perspectives else None,
                        s.widget_headline,
                        s.widget_summary,
                    ),
                )
                for art in s.articles:
                    conn.execute(
                        """
                        UPDATE articles
                        SET story_id = ?, importance_score = ?, ai_summary = ?
                        WHERE id = ?
                        """,
                        (s.story_id, s.importance_score, s.one_liner, art["id"]),
                    )

    def load_cached_briefing(self, edition: str, date_ec: str) -> dict[str, Any] | None:
        with self._connect() as conn:
            row = conn.execute(
                """
                SELECT payload_json
                FROM briefings
                WHERE edition = ? AND date_ec = ? AND generated_by = 'gemini' AND payload_json IS NOT NULL
                ORDER BY generated_at DESC
                LIMIT 1
                """,
                (edition, date_ec),
            ).fetchone()
        if not row or not row["payload_json"]:
            return None
        try:
            data = json.loads(row["payload_json"])
            return data if isinstance(data, dict) else None
        except Exception:
            return None

    def save_briefing(self, briefing: dict[str, Any]) -> None:
        with self._connect() as conn:
            conn.execute(
                """
                INSERT OR REPLACE INTO briefings (
                    id, edition, date_ec, generated_at, generated_by,
                    headline, intro, highlights, payload_json
                ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)
                """,
                (
                    briefing["id"],
                    briefing["edition"],
                    briefing["date_ec"],
                    briefing["generated_at"],
                    briefing["generated_by"],
                    briefing["headline"],
                    briefing["intro"],
                    json.dumps(briefing.get("highlights") or [], ensure_ascii=False),
                    json.dumps(briefing, ensure_ascii=False),
                ),
            )

    def record_run(
        self,
        started_at: str,
        finished_at: str,
        sources_ok: int,
        sources_failed: int,
        articles_found: int,
        articles_inserted: int,
    ) -> None:
        with self._connect() as conn:
            conn.execute(
                """
                INSERT INTO fetch_runs (
                    started_at, finished_at, sources_ok, sources_failed,
                    articles_found, articles_inserted
                ) VALUES (?, ?, ?, ?, ?, ?)
                """,
                (
                    started_at,
                    finished_at,
                    sources_ok,
                    sources_failed,
                    articles_found,
                    articles_inserted,
                ),
            )

    def get_recent_articles(
        self,
        limit: int = 800,
        guaranteed_source_ids: list[str] | None = None,
        per_source_min: int = 15,
    ) -> list[dict[str, Any]]:
        with self._connect() as conn:
            rows = conn.execute(
                """
                SELECT id, source_id, source_name, region, title, url, summary,
                       image_url, author, categories, published_at, fetched_at,
                       content_html, story_id, ai_summary, importance_score
                FROM articles
                ORDER BY published_at DESC
                LIMIT ?
                """,
                (limit,),
            ).fetchall()

            results: list[dict[str, Any]] = []
            seen_ids: set[str] = set()

            def _append_row(row: sqlite3.Row) -> None:
                if row["id"] in seen_ids:
                    return
                seen_ids.add(row["id"])
                item = dict(row)
                try:
                    item["categories"] = json.loads(item["categories"] or "[]")
                except Exception:
                    item["categories"] = []
                results.append(item)

            for row in rows:
                _append_row(row)

            # Guarantee slower/specialized niche sources always contribute their freshest articles
            for sid in guaranteed_source_ids or []:
                extra_rows = conn.execute(
                    """
                    SELECT id, source_id, source_name, region, title, url, summary,
                           image_url, author, categories, published_at, fetched_at,
                           content_html, story_id, ai_summary, importance_score
                    FROM articles
                    WHERE source_id = ?
                    ORDER BY published_at DESC
                    LIMIT ?
                    """,
                    (sid, per_source_min),
                ).fetchall()
                for row in extra_rows:
                    _append_row(row)

        return results

    def get_articles_missing_images(self, limit: int = 60) -> list[dict[str, Any]]:
        with self._connect() as conn:
            rows = conn.execute(
                """
                SELECT id, url, image_url
                FROM articles
                WHERE (image_url IS NULL OR image_url = '')
                  AND url NOT LIKE '%news.google.com%'
                ORDER BY published_at DESC
                LIMIT ?
                """,
                (limit,),
            ).fetchall()
        return [dict(r) for r in rows]

    def update_article_images(self, updates: dict[str, str]) -> None:
        if not updates:
            return
        with self._connect() as conn:
            conn.executemany(
                "UPDATE articles SET image_url = ? WHERE id = ?",
                [(img_url, art_id) for art_id, img_url in updates.items()],
            )

    def total_articles(self) -> int:
        with self._connect() as conn:
            row = conn.execute("SELECT COUNT(*) AS cnt FROM articles").fetchone()
            return int(row["cnt"]) if row else 0

    def prune_old_articles(self, keep_days: int = 14) -> int:
        """Keep SQLite compact for 24/7 cloud runs by pruning articles older than keep_days."""
        from datetime import datetime, timedelta
        from .normalizer import ECUADOR_TZ

        cutoff = (datetime.now(ECUADOR_TZ) - timedelta(days=keep_days)).isoformat(timespec="seconds")
        with self._connect() as conn:
            cur = conn.execute("DELETE FROM articles WHERE fetched_at < ?", (cutoff,))
            return cur.rowcount or 0

    def export_snapshot(self, output_path: Path, limit: int = 150) -> None:
        output_path.parent.mkdir(parents=True, exist_ok=True)
        articles = self.get_recent_articles(limit=limit)
        payload = {
            "generated_at": now_ecuador_iso(),
            "timezone": "America/Guayaquil",
            "total_in_db": self.total_articles(),
            "count": len(articles),
            "articles": articles,
        }
        output_path.write_text(
            json.dumps(payload, ensure_ascii=False, indent=2),
            encoding="utf-8",
        )

    def export_stories(
        self,
        output_path: Path,
        stories: list[StoryCluster],
        limit: int = 160,
        niche_per_source_limit: int = 15,
        niche_total_limit: int = 140,
    ) -> None:
        output_path.parent.mkdir(parents=True, exist_ok=True)
        # Partition into guaranteed buckets so specialized niche feeds are never cut off
        # by higher-scoring multi-source Ecuador general headlines.
        general_stories = [s for s in stories if s.feed_scope != "niche"][:limit]
        niche_candidates = sorted(
            [s for s in stories if s.feed_scope == "niche"],
            key=lambda s: (s.updated_at, s.importance_score),
            reverse=True,
        )
        niche_by_source_count: dict[str, int] = {}
        niche_selected: list[StoryCluster] = []
        for s in niche_candidates:
            src_key = (
                s.articles[0].get("source_id", s.lead_source)
                if s.articles
                else s.lead_source
            ).lower()
            used = niche_by_source_count.get(src_key, 0)
            if used >= niche_per_source_limit:
                continue
            niche_by_source_count[src_key] = used + 1
            niche_selected.append(s)
            if len(niche_selected) >= niche_total_limit:
                break

        sliced = general_stories + niche_selected

        categories_count: dict[str, int] = {}
        subcategories_tree: dict[str, dict[str, int]] = {}
        regions_count: dict[str, int] = {}
        serialized: list[dict[str, Any]] = []

        for s in sliced:
            categories_count[s.category] = categories_count.get(s.category, 0) + 1
            if s.subcategory:
                sub_map = subcategories_tree.setdefault(s.category, {})
                sub_map[s.subcategory] = sub_map.get(s.subcategory, 0) + 1
            regions_count[s.geo_tag] = regions_count.get(s.geo_tag, 0) + 1

            serialized.append(
                {
                    "story_id": s.story_id,
                    "title": s.title,
                    "category": s.category,
                    "subcategory": s.subcategory,
                    "geo_tag": s.geo_tag,
                    "is_ecuador_focused": s.is_ecuador_focused,
                    "feed_scope": s.feed_scope,
                    "importance_score": s.importance_score,
                    "is_breaking": s.is_breaking,
                    "sources_count": s.sources_count,
                    "published_at": s.published_at,
                    "updated_at": s.updated_at,
                    "image_url": s.image_url,
                    "lead_url": s.lead_url,
                    "lead_source": s.lead_source,
                    "one_liner": s.one_liner or s.extractive_summary,
                    "widget_headline": s.widget_headline,
                    "widget_summary": s.widget_summary,
                    "bullets": s.ai_bullets,
                    "summary_source": s.ai_summary or "extractive",
                    "perspectives": s.perspectives,
                    "coverage": [
                        {
                            "article_id": a["id"],
                            "source_id": a["source_id"],
                            "source_name": a["source_name"],
                            "title": a["title"],
                            "url": a["url"],
                            "summary": a.get("summary") or "",
                            "image_url": a.get("image_url"),
                            "published_at": a["published_at"],
                        }
                        for a in s.articles
                    ],
                }
            )

        sections_tree = [
            {
                "category": cat,
                "count": cnt,
                "subcategories": sorted(
                    [{"name": sub, "count": sc} for sub, sc in subcategories_tree.get(cat, {}).items()],
                    key=lambda x: x["count"],
                    reverse=True,
                ),
            }
            for cat, cnt in sorted(categories_count.items(), key=lambda kv: kv[1], reverse=True)
        ]

        payload = {
            "schema_version": "1.1",
            "generated_at": now_ecuador_iso(),
            "timezone": "America/Guayaquil",
            "total_stories": len(stories),
            "count": len(serialized),
            "multi_source_stories": sum(1 for s in stories if s.sources_count > 1),
            "categories": sorted(
                [{"name": k, "count": v} for k, v in categories_count.items()],
                key=lambda x: x["count"],
                reverse=True,
            ),
            "sections_tree": sections_tree,
            "regions": sorted(
                [{"name": k, "count": v} for k, v in regions_count.items()],
                key=lambda x: x["count"],
                reverse=True,
            ),
            "stories": serialized,
        }
        output_path.write_text(
            json.dumps(payload, ensure_ascii=False, indent=2),
            encoding="utf-8",
        )

    def export_briefing(self, output_path: Path, briefing: dict[str, Any]) -> None:
        output_path.parent.mkdir(parents=True, exist_ok=True)
        output_path.write_text(
            json.dumps(briefing, ensure_ascii=False, indent=2),
            encoding="utf-8",
        )

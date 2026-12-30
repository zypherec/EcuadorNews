from __future__ import annotations

import json
import shutil
from pathlib import Path
from typing import Any

from .normalizer import now_ecuador_iso


def publish_static_feed(
    stories_json_path: Path,
    briefing_json_path: Path,
    publish_dir: Path,
    sources_json_path: Path | None = None,
    quito_json_path: Path | None = None,
    niche_articles_json_path: Path | None = None,
    x_feed_json_path: Path | None = None,
    meta_extra: dict[str, Any] | None = None,
) -> Path:
    """Build a self-contained static directory ready for GitHub Pages or local HTTP."""
    publish_dir.mkdir(parents=True, exist_ok=True)

    dst_stories = publish_dir / "stories.json"
    dst_briefing = publish_dir / "briefing.json"
    shutil.copy2(stories_json_path, dst_stories)
    shutil.copy2(briefing_json_path, dst_briefing)
    if sources_json_path and sources_json_path.exists():
        shutil.copy2(sources_json_path, publish_dir / "sources.json")
    if quito_json_path and quito_json_path.exists():
        shutil.copy2(quito_json_path, publish_dir / "quito.json")
    if niche_articles_json_path and niche_articles_json_path.exists():
        shutil.copy2(niche_articles_json_path, publish_dir / "niche_articles.json")
    if x_feed_json_path and x_feed_json_path.exists():
        shutil.copy2(x_feed_json_path, publish_dir / "x_feed.json")

    stories_data = json.loads(dst_stories.read_text(encoding="utf-8"))
    briefing_data = json.loads(dst_briefing.read_text(encoding="utf-8"))

    # Ultra-light widget.json (~3 KB vs ~413 KB stories.json) for fast, low-memory WidgetKit updates on 3G/4G
    all_stories = stories_data.get("stories") or []
    sorted_stories = sorted(
        all_stories,
        key=lambda s: (
            s.get("feed_scope", "general") != "general",
            not bool(s.get("is_ecuador_focused", True)),
            -float(s.get("importance_score", 0.0)),
        ),
    )
    lead = sorted_stories[0] if sorted_stories else None
    widget_top_story = (
        {
            "story_id": lead["story_id"],
            "title": lead["title"],
            "widget_headline": lead.get("widget_headline"),
            "widget_summary": lead.get("widget_summary"),
            "category": lead["category"],
            "geo_tag": lead["geo_tag"],
            "is_ecuador_focused": bool(lead.get("is_ecuador_focused", True)),
            "importance_score": float(lead.get("importance_score", 0.0)),
            "is_breaking": bool(lead.get("is_breaking", False)),
            "sources_count": int(lead.get("sources_count", 1)),
            "image_url": lead.get("image_url"),
            "lead_source": lead.get("lead_source", "EcuadorNews"),
            "one_liner": lead.get("one_liner", ""),
            "summary_source": lead.get("summary_source", "extractive"),
            "updated_at": lead.get("updated_at", ""),
        }
        if lead
        else None
    )
    widget_highlights = [
        {
            "story_id": h["story_id"],
            "title": h["title"],
            "short_title": h.get("short_title"),
            "takeaway": h.get("takeaway", ""),
            "category": h.get("category", "Ecuador"),
            "sources_count": int(h.get("sources_count", 1)),
        }
        for h in (briefing_data.get("highlights") or [])[:5]
    ]
    widget_payload = {
        "generated_at": stories_data.get("generated_at", now_ecuador_iso()),
        "top_story": widget_top_story,
        "briefing": {
            "edition": briefing_data.get("edition", "hoy"),
            "headline": briefing_data.get("headline", "Resumen de Ecuador"),
            "intro": briefing_data.get("intro", ""),
            "generated_by": briefing_data.get("generated_by", "extractive"),
            "highlights": widget_highlights,
        },
    }
    (publish_dir / "widget.json").write_text(
        json.dumps(widget_payload, ensure_ascii=False),
        encoding="utf-8",
    )

    meta = {
        "app": "EcuadorNews",
        "schema_version": stories_data.get("schema_version", "1.0"),
        "published_at": now_ecuador_iso(),
        "timezone": "America/Guayaquil",
        "total_stories": stories_data.get("total_stories", 0),
        "multi_source_stories": stories_data.get("multi_source_stories", 0),
        "briefing_id": briefing_data.get("id"),
        "briefing_generated_by": briefing_data.get("generated_by", "extractive"),
        "endpoints": {
            "stories": "stories.json",
            "briefing": "briefing.json",
            "widget": "widget.json",
            "sources": "sources.json",
            "quito": "quito.json",
            "niche_articles": "niche_articles.json",
            "x_feed": "x_feed.json",
            "meta": "meta.json",
        },
    }
    if meta_extra:
        meta.update(meta_extra)

    (publish_dir / "meta.json").write_text(
        json.dumps(meta, ensure_ascii=False, indent=2),
        encoding="utf-8",
    )

    # Minimal status dashboard for quick browser inspection
    top_items_html = "\n".join(
        f"<li><strong>[{s['category']} · {s['geo_tag']}]</strong> "
        f"<a href=\"{s['lead_url']}\" target=\"_blank\" rel=\"noopener\">{s['title']}</a> "
        f"<span class=\"muted\">({s['sources_count']} medio{'s' if s['sources_count'] != 1 else ''})</span></li>"
        for s in (stories_data.get("stories") or [])[:10]
    )

    index_html = f"""<!doctype html>
<html lang="es">
<head>
  <meta charset="utf-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1" />
  <title>EcuadorNews Feed</title>
  <style>
    :root {{ color-scheme: light dark; }}
    body {{ font-family: -apple-system, BlinkMacSystemFont, sans-serif; max-width: 760px; margin: 2rem auto; padding: 0 1rem; line-height: 1.5; }}
    code {{ background: rgba(127,127,127,0.15); padding: 2px 6px; border-radius: 6px; }}
    .muted {{ opacity: 0.7; font-size: 0.9em; }}
    .card {{ border: 1px solid rgba(127,127,127,0.25); border-radius: 12px; padding: 1rem 1.25rem; margin: 1rem 0; }}
    ul {{ padding-left: 1.2rem; }}
    li {{ margin-bottom: 0.55rem; }}
  </style>
</head>
<body>
  <h1>EcuadorNews Feed</h1>
  <p class="muted">Última actualización (Ecuador): <strong>{meta['published_at']}</strong> · {meta['total_stories']} historias ({meta['multi_source_stories']} multi-medio) · Resúmenes: <code>{meta['briefing_generated_by']}</code></p>
  <div class="card">
    <strong>Endpoints JSON para la app iOS (iPhone Duo):</strong>
    <ul>
      <li><a href="./stories.json"><code>stories.json</code></a> — Historias agrupadas, ranking y cobertura por medio</li>
      <li><a href="./briefing.json"><code>briefing.json</code></a> — Briefing diario ({briefing_data.get('edition', '')})</li>
      <li><a href="./meta.json"><code>meta.json</code></a> — Estado del feed</li>
    </ul>
  </div>
  <h2>{briefing_data.get('headline', 'Resumen del día')}</h2>
  <p>{briefing_data.get('intro', '')}</p>
  <h3>Top 10 historias actuales</h3>
  <ul>
    {top_items_html}
  </ul>
</body>
</html>
"""
    (publish_dir / "index.html").write_text(index_html, encoding="utf-8")
    return publish_dir

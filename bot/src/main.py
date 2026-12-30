from __future__ import annotations

import argparse
import json
from pathlib import Path

from .clusterer import cluster_articles
from .fetcher import backfill_missing_images, enrich_missing_images, fetch_all_sources, load_sources
from .normalizer import now_ecuador_iso
from .publisher import publish_static_feed
from .quito import build_and_export_quito_feed
from .reader_extractor import build_and_export_niche_articles
from .storage import NewsStorage
from .summarizer import _current_edition, enrich_stories_and_briefing

BOT_DIR = Path(__file__).resolve().parent.parent
REPO_DIR = BOT_DIR.parent
DEFAULT_SOURCES = BOT_DIR / "config" / "sources.json"
DEFAULT_DB = BOT_DIR / "data" / "news.db"
DEFAULT_EXPORT = BOT_DIR / "data" / "latest_snapshot.json"
DEFAULT_STORIES_EXPORT = BOT_DIR / "data" / "stories.json"
DEFAULT_BRIEFING_EXPORT = BOT_DIR / "data" / "briefing.json"
DEFAULT_SOURCES_EXPORT = BOT_DIR / "data" / "sources_status.json"
DEFAULT_QUITO_EXPORT = BOT_DIR / "data" / "quito.json"
DEFAULT_NICHE_ARTICLES_EXPORT = BOT_DIR / "data" / "niche_articles.json"
DEFAULT_X_FEED = REPO_DIR / "feeds" / "x_feed.json"
DEFAULT_PUBLISH_DIR = REPO_DIR / "public"
DEFAULT_ENV = BOT_DIR / ".env"


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(
        description="EcuadorNews Bot - Recolector y curador automático de noticias de Ecuador"
    )
    parser.add_argument("--sources", type=Path, default=DEFAULT_SOURCES, help="Ruta a sources.json")
    parser.add_argument("--db", type=Path, default=DEFAULT_DB, help="Ruta a la base SQLite")
    parser.add_argument(
        "--export",
        type=Path,
        default=DEFAULT_EXPORT,
        help="Ruta para exportar el snapshot plano JSON",
    )
    parser.add_argument(
        "--stories-export",
        type=Path,
        default=DEFAULT_STORIES_EXPORT,
        help="Ruta para exportar historias agrupadas JSON",
    )
    parser.add_argument(
        "--briefing-export",
        type=Path,
        default=DEFAULT_BRIEFING_EXPORT,
        help="Ruta para exportar el Briefing Diario JSON",
    )
    parser.add_argument(
        "--publish-dir",
        type=Path,
        default=DEFAULT_PUBLISH_DIR,
        help="Carpeta estática (public/) con stories.json, briefing.json, meta.json e index.html",
    )
    parser.add_argument("--source-id", type=str, default=None, help="Filtrar por un solo source_id")
    parser.add_argument(
        "--skip-fetch",
        action="store_true",
        help="Reprocesar historias, ranking y resúmenes con los datos ya guardados en SQLite",
    )
    parser.add_argument(
        "--no-ai",
        action="store_true",
        help="Forzar modo local sin llamar a la Gemini API",
    )
    parser.add_argument(
        "--max-ai-stories",
        type=int,
        default=12,
        help="Máximo de historias principales a resumir con Gemini por corrida",
    )
    parser.add_argument(
        "--limit-display",
        type=int,
        default=12,
        help="Cantidad de historias principales a mostrar en consola",
    )
    return parser.parse_args()


def main() -> int:
    args = parse_args()
    started_at = now_ecuador_iso()

    sources = load_sources(args.sources, source_id=args.source_id)
    source_priorities = {s.id: s.priority for s in sources}
    source_meta = {
        s.id: {
            "feed_scope": s.feed_scope,
            "default_category": s.default_category,
        }
        for s in sources
    }
    storage = NewsStorage(args.db)

    sources_ok = 0
    sources_failed = 0
    all_articles = []
    inserted = 0
    skipped = 0

    results = []
    if not args.skip_fetch:
        if not sources:
            print("No se encontraron fuentes habilitadas.")
            return 1

        print(f"Consultando {len(sources)} fuentes de Ecuador...")
        results = fetch_all_sources(sources)

        print("\n--- Estado por fuente ---")
        for res in results:
            if res.ok:
                sources_ok += 1
                all_articles.extend(res.articles)
                print(
                    f"[OK]  {res.source.name:<22} {len(res.articles):>3} noticias  ({res.elapsed_ms} ms)"
                )
            else:
                sources_failed += 1
                print(
                    f"[ERR] {res.source.name:<22} Error: {res.error} ({res.elapsed_ms} ms)"
                )

        img_enriched = enrich_missing_images(all_articles, max_lookups=45)
        if img_enriched:
            print(f"[INFO] Imágenes og:image recuperadas: {img_enriched}")

        inserted, skipped = storage.save_articles(all_articles)
        finished_at = now_ecuador_iso()
        storage.record_run(
            started_at=started_at,
            finished_at=finished_at,
            sources_ok=sources_ok,
            sources_failed=sources_failed,
            articles_found=len(all_articles),
            articles_inserted=inserted,
        )

        # Backfill any previously stored direct articles still missing og:image
        missing_rows = storage.get_articles_missing_images(limit=60)
        backfilled = backfill_missing_images(missing_rows, max_lookups=60)
        if backfilled:
            storage.update_article_images(backfilled)
            print(f"[INFO] Imágenes og:image completadas en histórico: {len(backfilled)}")
    else:
        print("Modo --skip-fetch: procesando noticias existentes en SQLite...")

    # Phase 2: Cluster, classify, rank, summarize, and build Daily Briefing
    niche_source_ids = [s.id for s in sources if s.feed_scope == "niche"]
    recent_pool = storage.get_recent_articles(
        limit=800,
        guaranteed_source_ids=niche_source_ids,
        per_source_min=15,
    )
    stories = cluster_articles(
        recent_pool,
        source_priorities=source_priorities,
        source_meta=source_meta,
    )
    cached_summaries = storage.load_cached_story_summaries()
    edition, _, date_iso, _ = _current_edition()
    cached_briefing = storage.load_cached_briefing(edition, date_iso)

    briefing, ai_mode = enrich_stories_and_briefing(
        stories=stories,
        cached_summaries=cached_summaries,
        cached_briefing=cached_briefing,
        env_path=DEFAULT_ENV,
        use_ai=not args.no_ai,
        max_ai_stories=args.max_ai_stories,
    )

    storage.save_stories(stories)
    storage.save_briefing(briefing)
    storage.prune_old_articles(keep_days=14)

    storage.export_snapshot(args.export)
    storage.export_stories(args.stories_export, stories)
    storage.export_briefing(args.briefing_export, briefing)

    # Export live sources catalog + per-source status & active story counts for the iOS Fuentes tab
    raw_sources_cfg = json.loads(args.sources.read_text(encoding="utf-8")).get("sources", [])
    fetch_by_id = {r.source.id: r for r in results}
    story_counts_by_source_id: dict[str, int] = {}
    for st in stories:
        seen_ids = {a["source_id"] for a in st.articles}
        for sid in seen_ids:
            story_counts_by_source_id[sid] = story_counts_by_source_id.get(sid, 0) + 1

    sources_payload = {
        "generated_at": now_ecuador_iso(),
        "total_sources": len(raw_sources_cfg),
        "enabled_sources": sum(1 for s in raw_sources_cfg if s.get("enabled", True)),
        "sources": [
            {
                "id": s["id"],
                "name": s["name"],
                "url": s["url"],
                "type": s.get("type", "rss"),
                "region": s.get("region", "Nacional"),
                "priority": int(s.get("priority", 5)),
                "enabled": bool(s.get("enabled", True)),
                "feed_scope": s.get("feed_scope", "general"),
                "default_category": s.get("default_category"),
                "ok": fetch_by_id[s["id"]].ok if s["id"] in fetch_by_id else True,
                "articles_fetched": len(fetch_by_id[s["id"]].articles) if s["id"] in fetch_by_id else 0,
                "stories_count": story_counts_by_source_id.get(s["id"], 0),
                "elapsed_ms": fetch_by_id[s["id"]].elapsed_ms if s["id"] in fetch_by_id else 0,
                "error": fetch_by_id[s["id"]].error if s["id"] in fetch_by_id else None,
            }
            for s in raw_sources_cfg
        ],
    }
    DEFAULT_SOURCES_EXPORT.parent.mkdir(parents=True, exist_ok=True)
    DEFAULT_SOURCES_EXPORT.write_text(
        json.dumps(sources_payload, ensure_ascii=False, indent=2),
        encoding="utf-8",
    )

    # Full-text structured blocks for specialized niche articles (native magazine reader)
    niche_count = build_and_export_niche_articles(
        stories=stories,
        output_path=DEFAULT_NICHE_ARTICLES_EXPORT,
    )
    print(f"[INFO] Artículos completos de lectura nicho exportados: {niche_count}")

    # Quito local mobility, Pico y Placa suspensions & municipal services radar (including live Grok X alerts)
    build_and_export_quito_feed(
        stories=stories,
        output_path=DEFAULT_QUITO_EXPORT,
        x_feed_path=DEFAULT_X_FEED,
    )

    published_path = publish_static_feed(
        stories_json_path=args.stories_export,
        briefing_json_path=args.briefing_export,
        publish_dir=args.publish_dir,
        sources_json_path=DEFAULT_SOURCES_EXPORT,
        quito_json_path=DEFAULT_QUITO_EXPORT,
        niche_articles_json_path=DEFAULT_NICHE_ARTICLES_EXPORT,
        x_feed_json_path=DEFAULT_X_FEED,
        meta_extra={
            "sources_ok": sources_ok,
            "sources_failed": sources_failed,
            "total_articles_in_db": storage.total_articles(),
            "niche_reader_articles": niche_count,
        },
    )

    multi_source = [s for s in stories if s.sources_count > 1]
    breaking = [s for s in stories if s.is_breaking]

    print("\n--- Resumen del pipeline ---")
    results = []
    if not args.skip_fetch:
        print(f"Fuentes OK:          {sources_ok}/{sources_ok + sources_failed}")
        print(f"Nuevas guardadas:    {inserted} (duplicadas omitidas: {skipped})")
    print(f"Total en SQLite:     {storage.total_articles()} artículos")
    print(f"Historias agrupadas: {len(stories)} ({len(multi_source)} multi-medio, {len(breaking)} última hora)")
    print(f"Modo de resúmenes:   {ai_mode}")
    print(f"Feed historias:      {args.stories_export}")
    print(f"Briefing diario:     {args.briefing_export}")
    print(f"Carpeta pública:     {published_path}")

    print(f"\n--- Top {min(args.limit_display, len(stories))} historias principales de Ecuador ---")
    for idx, s in enumerate(stories[: args.limit_display], start=1):
        badge = " [BREAKING]" if s.is_breaking else ""
        src_label = f"{s.sources_count} medios" if s.sources_count > 1 else s.lead_source
        print(
            f"{idx:>2}. ({s.importance_score:>4.1f}){badge} [{s.category} · {s.geo_tag}] "
            f"{s.title}  ({src_label})"
        )
        if s.sources_count > 1:
            names = ", ".join(dict.fromkeys(a["source_name"] for a in s.articles))
            print(f"      ↳ Cobertura: {names}")

    print(f"\n--- {briefing['headline']} ({briefing['generated_by']}) ---")
    print(briefing["intro"])
    for idx, hl in enumerate(briefing["highlights"][:5], start=1):
        print(f"  {idx}. [{hl['category']}] {hl['title']}")

    if not args.skip_fetch and sources_ok == 0:
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

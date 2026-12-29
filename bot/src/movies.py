from __future__ import annotations

import json
import os
from concurrent.futures import ThreadPoolExecutor, as_completed
from datetime import date, datetime, timedelta
from pathlib import Path
from typing import Any

import httpx

from .normalizer import ECUADOR_TZ, now_ecuador_iso
from .summarizer import load_dotenv_file

TMDB_BASE = "https://api.themoviedb.org/3"
TMDB_POSTER_BASE = "https://image.tmdb.org/t/p/w500"
TMDB_BACKDROP_BASE = "https://image.tmdb.org/t/p/w1280"
TMDB_PROFILE_BASE = "https://image.tmdb.org/t/p/w185"

US_TO_EC_CERT = {
    "G": "ATP",
    "PG": "ATP",
    "PG-13": "12+",
    "R": "15+",
    "NC-17": "18+",
    "NR": "TP",
    # Mexican ratings often returned as fallback for LatAm
    "AA": "ATP",
    "A": "ATP",
    "B": "12+",
    "B15": "15+",
    "B-15": "15+",
    "C": "18+",
    "D": "18+",
}


def _tmdb_auth(token: str) -> tuple[dict[str, str], dict[str, str]]:
    """Support either TMDB v4 Bearer Read Access Token (JWT) or v3 API Key seamlessly."""
    clean = token.strip()
    if clean.startswith("eyJ") or len(clean) > 45:
        return {"Authorization": f"Bearer {clean}", "Accept": "application/json"}, {}
    return {"Accept": "application/json"}, {"api_key": clean}


def _tmdb_get(
    client: httpx.Client,
    path: str,
    base_params: dict[str, str],
    extra_params: dict[str, Any] | None = None,
) -> dict[str, Any]:
    params = dict(base_params)
    if extra_params:
        params.update(extra_params)
    resp = client.get(f"{TMDB_BASE}{path}", params=params)
    resp.raise_for_status()
    return resp.json()


def _extract_release_and_cert(detail: dict[str, Any], fallback_date: str) -> tuple[str, str]:
    """Extract Ecuador theatrical release date and certification (fallback to US/default)."""
    rel_results = ((detail.get("release_dates") or {}).get("results")) or []
    by_iso: dict[str, list[dict[str, Any]]] = {
        str(entry.get("iso_3166_1") or "").upper(): (entry.get("release_dates") or [])
        for entry in rel_results
        if isinstance(entry, dict)
    }

    ec_date = fallback_date
    ec_cert = ""

    # Prefer theatrical release date in Ecuador first, then Andean/LatAm distribution (CO/PE/MX)
    for iso_code in ("EC", "CO", "PE", "MX"):
        entries = by_iso.get(iso_code) or []
        theatrical = [e for e in entries if e.get("type") in (3, 2) and e.get("release_date")]
        picked = theatrical[0] if theatrical else (entries[0] if entries else None)
        if picked:
            raw_dt = str(picked.get("release_date") or "")[:10]
            if len(raw_dt) == 10:
                ec_date = raw_dt
            raw_c = str(picked.get("certification") or "").strip()
            if raw_c and not ec_cert:
                ec_cert = US_TO_EC_CERT.get(raw_c.upper(), raw_c)
            break

    if not ec_cert:
        for iso_code in ("EC", "CO", "PE", "MX", "US"):
            for entry in by_iso.get(iso_code) or []:
                c = str(entry.get("certification") or "").strip()
                if c:
                    ec_cert = US_TO_EC_CERT.get(c.upper(), c)
                    break
            if ec_cert:
                break

    if not ec_cert:
        ec_cert = "12+"

    return ec_date, ec_cert[:10]


def _pick_youtube_trailer(videos_es: list[dict[str, Any]], videos_en: list[dict[str, Any]] | None = None) -> str | None:
    """Pick the best official YouTube trailer, preferring Spanish first then English."""
    def score(v: dict[str, Any], lang_bonus: int) -> tuple[int, int, int]:
        vtype = str(v.get("type") or "").lower()
        type_score = 3 if vtype == "trailer" else (2 if vtype == "teaser" else 1)
        official_score = 1 if v.get("official") else 0
        return (lang_bonus, type_score, official_score)

    candidates: list[tuple[tuple[int, int, int], str]] = []
    for v in videos_es or []:
        if str(v.get("site") or "").lower() == "youtube" and v.get("key"):
            candidates.append((score(v, 2), str(v["key"])))
    for v in videos_en or []:
        if str(v.get("site") or "").lower() == "youtube" and v.get("key"):
            candidates.append((score(v, 1), str(v["key"])))

    if not candidates:
        return None
    candidates.sort(key=lambda item: item[0], reverse=True)
    return candidates[0][1]


def _enrich_single_movie(
    client: httpx.Client,
    base_params: dict[str, str],
    raw: dict[str, Any],
    status: str,
    today_ec: date,
) -> dict[str, Any] | None:
    movie_id = raw.get("id")
    if not movie_id:
        return None

    try:
        detail = _tmdb_get(
            client,
            f"/movie/{movie_id}",
            base_params,
            {
                "language": "es-EC",
                "append_to_response": "videos,release_dates,credits",
                "include_video_language": "es,es-MX,es-ES,en,null",
            },
        )
    except Exception:
        detail = raw

    overview = str(detail.get("overview") or raw.get("overview") or "").strip()
    if not overview:
        # Fallback to es-MX / en-US overview when es-EC hasn't been localized yet
        for lang in ("es-MX", "es-ES", "en-US"):
            try:
                alt = _tmdb_get(client, f"/movie/{movie_id}", base_params, {"language": lang})
                candidate = str(alt.get("overview") or "").strip()
                if candidate:
                    overview = candidate
                    break
            except Exception:
                continue

    poster_path = detail.get("poster_path") or raw.get("poster_path")
    backdrop_path = detail.get("backdrop_path") or raw.get("backdrop_path")
    if not poster_path and not backdrop_path:
        return None

    fallback_date = str(detail.get("release_date") or raw.get("release_date") or "")[:10]
    release_date_ec, certification = _extract_release_and_cert(detail, fallback_date)

    # Determine status & new-release flag (released within last 21 days in Ecuador)
    is_new_release = False
    resolved_status = status
    if len(release_date_ec) == 10:
        try:
            rel_dt = date.fromisoformat(release_date_ec)
            days_diff = (rel_dt - today_ec).days
            if days_diff > 1:
                resolved_status = "upcoming"
            elif resolved_status == "now_playing" and -21 <= days_diff <= 1:
                is_new_release = True
        except ValueError:
            pass

    videos_all = ((detail.get("videos") or {}).get("results")) or []
    videos_es = [v for v in videos_all if str(v.get("iso_639_1") or "").lower() == "es"]
    videos_other = [v for v in videos_all if str(v.get("iso_639_1") or "").lower() != "es"]
    trailer_key = _pick_youtube_trailer(videos_es, videos_other)

    genres = [str(g.get("name")).strip() for g in (detail.get("genres") or []) if isinstance(g, dict) and g.get("name")]
    if not genres:
        genres = ["Cine"]

    credits = detail.get("credits") or {}
    director = ""
    for crew_member in credits.get("crew") or []:
        if isinstance(crew_member, dict) and crew_member.get("job") == "Director":
            director = str(crew_member.get("name") or "").strip()
            break

    cast: list[dict[str, Any]] = []
    for member in (credits.get("cast") or [])[:5]:
        if not isinstance(member, dict) or not member.get("name"):
            continue
        prof = member.get("profile_path")
        cast.append(
            {
                "name": str(member["name"]).strip(),
                "character": str(member.get("character") or "").strip(),
                "profile_url": f"{TMDB_PROFILE_BASE}{prof}" if prof else None,
            }
        )

    return {
        "movie_id": int(movie_id),
        "title": str(detail.get("title") or raw.get("title") or "").strip(),
        "original_title": str(detail.get("original_title") or raw.get("original_title") or "").strip(),
        "tagline": str(detail.get("tagline") or "").strip(),
        "overview": overview or "Sinopsis próximamente disponible para salas de Ecuador.",
        "release_date_ec": release_date_ec,
        "status": resolved_status,
        "is_new_release": is_new_release,
        "runtime_minutes": int(detail.get("runtime") or 0),
        "vote_average": round(float(detail.get("vote_average") or raw.get("vote_average") or 0.0), 1),
        "vote_count": int(detail.get("vote_count") or raw.get("vote_count") or 0),
        "popularity": round(float(detail.get("popularity") or raw.get("popularity") or 0.0), 1),
        "certification": certification,
        "genres": genres,
        "poster_url": f"{TMDB_POSTER_BASE}{poster_path}" if poster_path else None,
        "backdrop_url": f"{TMDB_BACKDROP_BASE}{backdrop_path}" if backdrop_path else None,
        "trailer_youtube_key": trailer_key,
        "director": director,
        "cast": cast,
    }


ALLOWED_ORIGINAL_LANGS = {"en", "es", "ja", "fr", "pt"}


def _is_latam_theatrical_candidate(raw: dict[str, Any]) -> bool:
    """Filter out non-LatAm regional films (Bollywood/Thai/Turkish/etc.) that never play in Ecuador."""
    if not raw.get("poster_path"):
        return False
    lang = str(raw.get("original_language") or "").lower()
    if lang and lang not in ALLOWED_ORIGINAL_LANGS:
        return False
    title = str(raw.get("title") or "").strip()
    if not title:
        return False
    # Reject titles in non-Latin scripts (Devanagari, Tamil, Telugu, Thai, Cyrillic, Arabic, CJK)
    non_latin = sum(1 for ch in title if ord(ch) > 0x024F and not ch.isspace() and ch not in "—–…“”‘’¡¿°·")
    if non_latin > 0:
        return False
    return True


def _can_reuse_movies_cache(cache_path: Path, max_age_hours: float = 12.0) -> dict[str, Any] | None:
    if not cache_path.exists():
        return None
    try:
        payload = json.loads(cache_path.read_text(encoding="utf-8"))
        if not isinstance(payload, dict):
            return None
        # Require schema 1.2+ AND both now_playing & upcoming populated
        if payload.get("schema_version") != "1.2":
            return None
        if not payload.get("now_playing") or not payload.get("upcoming"):
            return None
        gen_str = str(payload.get("generated_at") or "")
        gen_dt = datetime.fromisoformat(gen_str)
        age_hours = (datetime.now(ECUADOR_TZ) - gen_dt).total_seconds() / 3600.0
        if age_hours <= max_age_hours:
            return payload
    except Exception:
        return None
    return None


def fetch_and_export_ecuador_movies(
    output_path: Path,
    env_path: Path | None = None,
    force_refresh: bool = False,
    max_age_hours: float = 12.0,
) -> dict[str, Any] | None:
    """Fetch Ecuador cinema releases (now_playing + upcoming) from TMDB with 12h cache."""
    if env_path:
        load_dotenv_file(env_path)

    if not force_refresh:
        cached = _can_reuse_movies_cache(output_path, max_age_hours=max_age_hours)
        if cached is not None:
            print(
                f"[INFO] Cine EC: reutilizando caché vigente (<{int(max_age_hours)}h) "
                f"({len(cached.get('now_playing', []))} en cartelera, {len(cached.get('upcoming', []))} próximamente)."
            )
            return cached

    api_token = (os.environ.get("TMDB_API_KEY") or "").strip()
    if not api_token:
        print("[INFO] Cine EC: TMDB_API_KEY no configurada; se omite actualización de cartelera.")
        if output_path.exists():
            try:
                return json.loads(output_path.read_text(encoding="utf-8"))
            except Exception:
                return None
        return None

    headers, base_params = _tmdb_auth(api_token)
    today_ec = datetime.now(ECUADOR_TZ).date()

    try:
        with httpx.Client(headers=headers, timeout=20.0) as client:
            # 1. En Cartelera: strict Ecuador first, then Andean LatAm (CO, PE) sharing the same Thursday slate
            ec_now: list[dict[str, Any]] = []
            andean_now: list[dict[str, Any]] = []
            for page in (1, 2):
                res_ec = _tmdb_get(
                    client,
                    "/movie/now_playing",
                    base_params,
                    {"region": "EC", "language": "es-EC", "page": page},
                )
                ec_now.extend(res_ec.get("results") or [])

            for region_code in ("CO", "PE"):
                res_reg = _tmdb_get(
                    client,
                    "/movie/now_playing",
                    base_params,
                    {"region": region_code, "language": "es-EC", "page": 1},
                )
                andean_now.extend(res_reg.get("results") or [])

            # 2. Próximamente: Ecuador -> Andean/LatAm (CO, PE, MX) theatrical calendar (next ~6 months)
            ec_up: list[dict[str, Any]] = []
            latam_up: list[dict[str, Any]] = []
            for region_code, bucket in (("EC", ec_up), ("CO", latam_up), ("PE", latam_up), ("MX", latam_up)):
                res_up = _tmdb_get(
                    client,
                    "/movie/upcoming",
                    base_params,
                    {"region": region_code, "language": "es-EC", "page": 1},
                )
                bucket.extend(res_up.get("results") or [])

            tomorrow_str = (today_ec + timedelta(days=2)).isoformat()
            future_to = (today_ec + timedelta(days=180)).isoformat()
            res_disc_up = _tmdb_get(
                client,
                "/discover/movie",
                base_params,
                {
                    "region": "CO",
                    "language": "es-EC",
                    "sort_by": "popularity.desc",
                    "with_release_type": "2|3",
                    "with_original_language": "en|es",
                    "release_date.gte": tomorrow_str,
                    "release_date.lte": future_to,
                    "page": 1,
                },
            )
            latam_up.extend(res_disc_up.get("results") or [])

            # Deduplicate preserving strict Ecuador priority (EC movies can never be evicted by foreign titles)
            seen_ids: set[int] = set()
            tasks: list[tuple[dict[str, Any], str]] = []

            for bucket in (ec_now, andean_now):
                for item in sorted(bucket, key=lambda x: float(x.get("popularity") or 0), reverse=True):
                    mid = item.get("id")
                    if mid and int(mid) not in seen_ids and _is_latam_theatrical_candidate(item) and len(tasks) < 16:
                        seen_ids.add(int(mid))
                        tasks.append((item, "now_playing"))

            up_count = 0
            for bucket in (ec_up, latam_up):
                for item in sorted(bucket, key=lambda x: float(x.get("popularity") or 0), reverse=True):
                    mid = item.get("id")
                    if mid and int(mid) not in seen_ids and _is_latam_theatrical_candidate(item) and up_count < 16:
                        seen_ids.add(int(mid))
                        tasks.append((item, "upcoming"))
                        up_count += 1

            enriched: list[dict[str, Any]] = []
            with ThreadPoolExecutor(max_workers=6) as pool:
                futures = [
                    pool.submit(_enrich_single_movie, client, base_params, raw, status, today_ec)
                    for raw, status in tasks
                ]
                for fut in as_completed(futures):
                    try:
                        res = fut.result()
                        if res:
                            enriched.append(res)
                    except Exception:
                        continue

        now_playing = sorted(
            [m for m in enriched if m["status"] == "now_playing"],
            key=lambda m: (not m["is_new_release"], -m["popularity"]),
        )
        # Ensure at least the 5 most recent/popular now_playing movies are flagged as new releases
        if now_playing and sum(1 for m in now_playing if m["is_new_release"]) < 4:
            by_recent = sorted(now_playing, key=lambda m: m.get("release_date_ec") or "", reverse=True)
            for m in by_recent[:6]:
                m["is_new_release"] = True

        upcoming = sorted(
            [m for m in enriched if m["status"] == "upcoming"],
            key=lambda m: (m.get("release_date_ec") or "9999-99-99", -m["popularity"]),
        )

        # Keep only upcoming releases within the next ~12 months so the timeline stays relevant
        horizon = (today_ec + timedelta(days=365)).isoformat()
        upcoming = [m for m in upcoming if not m["release_date_ec"] or m["release_date_ec"] <= horizon]

        genre_set: set[str] = set()
        for m in now_playing + upcoming:
            for g in m["genres"]:
                genre_set.add(g)

        payload: dict[str, Any] = {
            "schema_version": "1.2",
            "generated_at": now_ecuador_iso(),
            "region": "EC",
            "source": "TMDB",
            "now_playing": now_playing,
            "upcoming": upcoming,
            "genres": sorted(genre_set),
        }

        output_path.parent.mkdir(parents=True, exist_ok=True)
        output_path.write_text(json.dumps(payload, ensure_ascii=False, indent=2), encoding="utf-8")
        print(
            f"[OK]  Cine EC (TMDB): {len(now_playing)} en cartelera "
            f"({sum(1 for m in now_playing if m['is_new_release'])} estrenos), "
            f"{len(upcoming)} próximamente."
        )
        return payload
    except Exception as exc:
        print(f"[WARN] Cine EC (TMDB) error ({exc}); conservando caché previa si existe.")
        if output_path.exists():
            try:
                return json.loads(output_path.read_text(encoding="utf-8"))
            except Exception:
                return None
        return None

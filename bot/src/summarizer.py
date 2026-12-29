from __future__ import annotations

import json
import os
import re
import time
from datetime import datetime
from pathlib import Path
from typing import Any

import httpx

from .classifier import CATEGORIES
from .clusterer import StoryCluster
from .normalizer import ECUADOR_TZ, now_ecuador_iso

DEFAULT_GEMINI_MODEL = "gemini-flash-latest"
GEMINI_ENDPOINT = "https://generativelanguage.googleapis.com/v1beta/models/{model}:generateContent"
GEMINI_LIST_MODELS_URL = "https://generativelanguage.googleapis.com/v1beta/models"

_EXCLUDED_MODEL_SUBSTRINGS = (
    "embedding",
    "imagen",
    "veo",
    "tts",
    "audio",
    "image",
    "live",
    "robotics",
    "computer-use",
    "aqa",
    "bisect",
    "exp-",
)

SPANISH_MONTHS = (
    "",
    "enero",
    "febrero",
    "marzo",
    "abril",
    "mayo",
    "junio",
    "julio",
    "agosto",
    "septiembre",
    "octubre",
    "noviembre",
    "diciembre",
)


def load_dotenv_file(env_path: Path) -> None:
    """Load simple KEY=VALUE lines from .env without overriding existing env vars."""
    if not env_path.exists():
        return
    for raw_line in env_path.read_text(encoding="utf-8").splitlines():
        line = raw_line.strip()
        if not line or line.startswith("#") or "=" not in line:
            continue
        key, value = line.split("=", 1)
        key = key.strip()
        value = value.strip().strip('"').strip("'")
        if key and key not in os.environ:
            os.environ[key] = value


SPANISH_WEEKDAYS = (
    "Lunes",
    "Martes",
    "Miércoles",
    "Jueves",
    "Viernes",
    "Sábado",
    "Domingo",
)


def _current_edition() -> tuple[str, str, str, str]:
    now = datetime.now(ECUADOR_TZ)
    hour = now.hour
    if hour < 12:
        edition = "mañana"
        greeting = "Buenos días"
    elif hour < 18:
        edition = "tarde"
        greeting = "Buenas tardes"
    else:
        edition = "noche"
        greeting = "Buenas noches"
    date_iso = now.strftime("%Y-%m-%d")
    weekday = SPANISH_WEEKDAYS[now.weekday()]
    date_human = f"{weekday}, {now.day} de {SPANISH_MONTHS[now.month]}"
    return edition, greeting, date_iso, date_human


def _first_sentence(text: str, max_len: int = 180) -> str:
    clean = re.sub(r"\s+", " ", (text or "")).strip()
    if not clean:
        return ""
    parts = re.split(r"(?<=[.!?])\s+", clean)
    sent = parts[0] if parts else clean
    if len(sent) > max_len:
        sent = sent[: max_len - 1].rsplit(" ", 1)[0] + "…"
    return sent


def _split_sentences(text: str) -> list[str]:
    clean = re.sub(r"\s+", " ", (text or "")).strip()
    if not clean:
        return []
    parts = [p.strip() for p in re.split(r"(?<=[.!?])\s+", clean) if p.strip()]
    return parts


def _build_extractive_summary(story: StoryCluster) -> tuple[str, list[str]]:
    """Build crisp fallback summary & non-duplicate bullets when Gemini API is unavailable."""
    raw_summary = (story.extractive_summary or "").strip()
    sentences = (
        []
        if not raw_summary or raw_summary.lower().startswith("reportado por")
        else _split_sentences(raw_summary)
    )

    one_liner = _first_sentence(sentences[0], max_len=165) if sentences else story.title
    norm_one_liner = one_liner.lower().strip(" .…")
    norm_title = story.title.lower().strip(" .…")

    bullets: list[str] = []
    # Use subsequent sentences from the RSS extract (never duplicating one_liner)
    for sent in sentences[1:]:
        trimmed = _first_sentence(sent, max_len=210)
        norm_s = trimmed.lower().strip(" .…")
        if len(norm_s) < 20 or norm_s == norm_one_liner or norm_s == norm_title:
            continue
        if trimmed not in bullets:
            bullets.append(trimmed)
        if len(bullets) >= 3:
            break

    # Add distinct angles from additional sources covering the same story
    seen_titles = {norm_title, norm_one_liner}
    for art in story.articles:
        t = (art.get("title") or "").strip()
        nt = t.lower().strip(" .…")
        if t and nt not in seen_titles and len(bullets) < 3:
            seen_titles.add(nt)
            bullets.append(f"{art['source_name']}: {t}")

    return one_liner, bullets[:3]


def _discover_flash_models(api_key: str, timeout: float = 20.0) -> list[str]:
    """Query ListModels to find active Flash models supporting generateContent."""
    with httpx.Client(timeout=timeout) as client:
        resp = client.get(GEMINI_LIST_MODELS_URL, params={"key": api_key})
        resp.raise_for_status()
        data = resp.json()

    candidates: list[str] = []
    for m in data.get("models") or []:
        methods = m.get("supportedGenerationMethods") or []
        if "generateContent" not in methods:
            continue
        raw_name = str(m.get("name") or "")
        model_id = raw_name.replace("models/", "", 1).strip()
        lower = model_id.lower()
        if not lower.startswith("gemini-"):
            continue
        if any(bad in lower for bad in _EXCLUDED_MODEL_SUBSTRINGS):
            continue
        if "flash" in lower:
            candidates.append(model_id)

    def sort_key(mid: str) -> tuple[int, int, tuple[int, ...], str]:
        lower = mid.lower()
        # Prefer stable GA flash-lite / flash models with highest version number
        is_preview = 1 if ("preview" in lower or "exp" in lower) else 0
        is_lite = 0 if "flash-lite" in lower else 1
        nums = tuple(int(n) for n in re.findall(r"\d+", lower))
        neg_nums = tuple(-n for n in nums)
        return (is_preview, is_lite, neg_nums, lower)

    candidates.sort(key=sort_key)
    return candidates


def _strip_json_fences(text: str) -> str:
    cleaned = text.strip()
    if cleaned.startswith("```"):
        cleaned = re.sub(r"^```(?:json)?\s*", "", cleaned)
        cleaned = re.sub(r"\s*```$", "", cleaned)
    return cleaned.strip()


def _invoke_gemini_once(
    api_key: str,
    model: str,
    prompt: str,
    timeout: float = 55.0,
    max_retries: int = 2,
) -> Any:
    url = GEMINI_ENDPOINT.format(model=model)
    payload = {
        "contents": [{"parts": [{"text": prompt}]}],
        "generationConfig": {
            "temperature": 0.25,
            "maxOutputTokens": 8192,
            "responseMimeType": "application/json",
        },
    }
    last_exc: Exception | None = None
    for attempt in range(max_retries + 1):
        try:
            with httpx.Client(timeout=timeout) as client:
                resp = client.post(url, params={"key": api_key}, json=payload)
                if resp.status_code in (429, 503) and attempt < max_retries:
                    wait_s = 6 * (attempt + 1)
                    print(f"[INFO] Gemini HTTP {resp.status_code}, reintentando en {wait_s}s...")
                    time.sleep(wait_s)
                    continue
                resp.raise_for_status()
                data = resp.json()
            candidates = data.get("candidates") or []
            if not candidates:
                raise ValueError("Gemini no devolvió candidatos")
            parts = (candidates[0].get("content") or {}).get("parts") or []
            text = "".join(p.get("text", "") for p in parts if not p.get("thought")).strip()
            return json.loads(_strip_json_fences(text))
        except httpx.HTTPStatusError as exc:
            last_exc = exc
            if exc.response.status_code in (429, 503) and attempt < max_retries:
                time.sleep(6 * (attempt + 1))
                continue
            raise
        except Exception as exc:
            last_exc = exc
            if attempt < max_retries:
                time.sleep(4)
                continue
            raise
    if last_exc:
        raise last_exc
    raise RuntimeError("Error inesperado llamando a Gemini")


def _call_gemini_json(
    api_key: str,
    model_holder: list[str],
    prompt: str,
    timeout: float = 55.0,
    exhausted_models: set[str] | None = None,
    discovered_cache: list[str] | None = None,
) -> Any:
    """Call Gemini JSON endpoint with automatic 404/429/503 failover across Flash models."""
    exhausted = exhausted_models if exhausted_models is not None else set()
    current_model = model_holder[0]

    # Build ordered failover list: current model first, then discovered Flash models (lite & standard)
    tried: list[str] = []
    if current_model and current_model not in exhausted:
        try:
            return _invoke_gemini_once(api_key, current_model, prompt, timeout=timeout, max_retries=1)
        except httpx.HTTPStatusError as exc:
            status = exc.response.status_code
            if status not in (404, 429, 503):
                raise
            print(f"[INFO] Gemini modelo {current_model} devolvió HTTP {status}; buscando modelo alternativo...")
            exhausted.add(current_model)
            tried.append(current_model)
            last_exc: Exception = exc
        except Exception as exc:
            last_exc = exc
            tried.append(current_model)
    else:
        last_exc = RuntimeError(f"Modelo {current_model} agotado previamente")

    # Discover all active Flash models once per run (gives separate free-tier RPD buckets)
    if discovered_cache is not None and not discovered_cache:
        try:
            discovered_cache.extend(_discover_flash_models(api_key))
        except Exception as disc_exc:
            print(f"[WARN] No se pudo listar modelos Gemini ({disc_exc})")

    fallback_pool = list(discovered_cache or [])
    for static_fb in (
        "gemini-flash-lite-latest",
        "gemini-2.5-flash-lite",
        "gemini-2.0-flash",
        "gemini-2.0-flash-lite",
        "gemini-2.5-flash",
    ):
        if static_fb not in fallback_pool:
            fallback_pool.append(static_fb)

    for candidate in fallback_pool:
        if candidate in tried or candidate in exhausted:
            continue
        try:
            res = _invoke_gemini_once(api_key, candidate, prompt, timeout=timeout, max_retries=1)
            model_holder[0] = candidate
            print(f"[INFO] Gemini failover exitoso a: {candidate}")
            return res
        except httpx.HTTPStatusError as inner_exc:
            status = inner_exc.response.status_code
            if status in (404, 429, 503):
                exhausted.add(candidate)
            last_exc = inner_exc
        except Exception as inner_exc:
            last_exc = inner_exc

    raise last_exc


def _build_extractive_perspectives(story: StoryCluster) -> dict[str, Any] | None:
    """Build a clean fallback multi-outlet angle breakdown when Gemini isn't used."""
    if story.sources_count < 2:
        return None
    angles: list[dict[str, str]] = []
    seen_sources: set[str] = set()
    for art in story.articles:
        src = str(art.get("source_name") or "").strip()
        key = src.lower()
        if not src or key in seen_sources:
            continue
        seen_sources.add(key)
        snippet = _first_sentence(art.get("summary") or "", max_len=150)
        focus = snippet if snippet else str(art.get("title") or "").strip()
        angles.append(
            {
                "source_name": src,
                "angle_label": "Enfoque editorial",
                "focus": focus,
            }
        )
        if len(angles) >= 4:
            break
    if len(angles) < 2:
        return None
    return {
        "consensus": story.one_liner or _first_sentence(story.extractive_summary, max_len=160) or story.title,
        "angles": angles,
        "generated_by": "extractive",
    }


def _sanitize_perspectives(raw: Any, story: StoryCluster) -> dict[str, Any] | None:
    if not isinstance(raw, dict) or story.sources_count < 2:
        return None
    consensus = str(raw.get("consensus") or "").strip()
    raw_angles = raw.get("angles") or []
    angles: list[dict[str, str]] = []
    seen: set[str] = set()
    if isinstance(raw_angles, list):
        for entry in raw_angles:
            if not isinstance(entry, dict):
                continue
            src = str(entry.get("source_name") or "").strip()
            label = str(entry.get("angle_label") or "").strip()
            focus = str(entry.get("focus") or "").strip()
            if src and focus and src.lower() not in seen:
                seen.add(src.lower())
                angles.append(
                    {
                        "source_name": src,
                        "angle_label": label[:32] if label else "Enfoque",
                        "focus": focus[:220],
                    }
                )
            if len(angles) >= 4:
                break
    if len(angles) < 2:
        return None
    return {
        "consensus": consensus or (story.one_liner or story.title),
        "angles": angles,
        "generated_by": "gemini",
    }


def enrich_stories_and_briefing(
    stories: list[StoryCluster],
    cached_summaries: dict[str, dict[str, Any]],
    cached_briefing: dict[str, Any] | None = None,
    env_path: Path | None = None,
    use_ai: bool = True,
    max_ai_stories: int = 12,
) -> tuple[dict[str, Any], str]:
    """Attach summaries to stories (reusing cache) and build the Daily Briefing.

    Returns (briefing_dict, mode_used) where mode_used is 'gemini' or 'extractive'.
    """
    if env_path:
        load_dotenv_file(env_path)

    api_key = (os.environ.get("GEMINI_API_KEY") or "").strip()
    model = (os.environ.get("GEMINI_MODEL") or DEFAULT_GEMINI_MODEL).strip()
    model_holder = [model]
    exhausted_models: set[str] = set()
    discovered_models: list[str] = []
    gemini_enabled = bool(use_ai and api_key)

    # Step 1: Apply cached Gemini summaries + perspectives or extractive fallback first
    pending_for_ai: list[StoryCluster] = []
    for idx, story in enumerate(stories):
        cached = cached_summaries.get(story.story_id)
        cached_persp = cached.get("perspectives") if cached else None
        needs_persp = story.sources_count >= 2 and not (
            isinstance(cached_persp, dict) and cached_persp.get("generated_by") == "gemini"
        )
        needs_widget_copy = not (cached and cached.get("widget_headline") and cached.get("widget_summary"))
        if (
            cached
            and cached.get("summary_source") == "gemini"
            and cached.get("summarized_sources_count", 0) >= story.sources_count
            and cached.get("summary_one_liner")
            and not needs_persp
            and not needs_widget_copy
        ):
            story.one_liner = cached["summary_one_liner"]
            story.ai_bullets = list(cached.get("summary_bullets") or [])
            story.widget_headline = cached.get("widget_headline")
            story.widget_summary = cached.get("widget_summary")
            story.perspectives = cached_persp
            story.ai_summary = "gemini"
            continue

        one_liner, bullets = _build_extractive_summary(story)
        story.one_liner = one_liner
        story.ai_bullets = bullets
        story.perspectives = _build_extractive_perspectives(story)
        story.ai_summary = "extractive"

        if gemini_enabled and idx < max_ai_stories:
            pending_for_ai.append(story)

    mode_used = "extractive"

    # Step 2: Compact Gemini mini-batches (6 stories each) to avoid JSON truncation & timeouts
    if gemini_enabled and pending_for_ai:
        batch_size = 6
        for chunk_start in range(0, len(pending_for_ai), batch_size):
            chunk = pending_for_ai[chunk_start : chunk_start + batch_size]
            if chunk_start > 0:
                time.sleep(3)

            batch_input = []
            for s in chunk:
                batch_input.append(
                    {
                        "story_id": s.story_id,
                        "title": s.title,
                        "category": s.category,
                        "geo_tag": s.geo_tag,
                        "sources": [
                            {
                                "source": a["source_name"],
                                "headline": a["title"],
                                "snippet": (a.get("summary") or "")[:180],
                            }
                            for a in s.articles[:4]
                        ],
                    }
                )

            prompt = (
                "Eres el editor jefe de una app de noticias de Ecuador en español (EcuadorNews, estilo Ground News / Particle). "
                "Recibirás un arreglo JSON de historias agrupadas de medios ecuatorianos. "
                "Para cada historia devuelve un objeto JSON con:\n"
                '- "story_id": el mismo ID recibido\n'
                '- "widget_headline": titular periodístico completo y directo (MÁX. 58 caracteres, SIN puntos suspensivos) pensado para que quepa entero en un widget de iPhone\n'
                '- "widget_summary": resumen IA preciso y completo en 1 oración clara (MÁX. 95 caracteres, SIN cortar la idea) pensado para leerse completo en el widget mediano\n'
                '- "one_liner": resumen neutral y directo en 1 frase (máx. 140 caracteres) pensado para pantalla compacta de iPhone\n'
                '- "bullets": arreglo de 2 a 3 puntos clave concretos y verificables según los titulares/extractos (sin inventar datos)\n'
                f'- "category": una sola categoría exacta de esta lista: {list(CATEGORIES)}\n'
                '- "perspectives": SOLO si la historia tiene 2 o más medios distintos en "sources", devuelve un objeto con:\n'
                '    - "consensus": 1 frase neutral con el hecho central en el que coinciden los medios\n'
                '    - "angles": arreglo de 2 a 4 objetos (uno por medio distinto), cada uno con:\n'
                '        - "source_name": nombre exacto del medio\n'
                '        - "angle_label": etiqueta editorial corta y específica de 2-3 palabras (ej. "Impacto ciudadano", "Datos y cifras", "Versión oficial", "Riesgo fiscal", "En territorio", "Ángulo deportivo")\n'
                '        - "focus": 1 frase clara explicando qué destaca o prioriza ese medio frente a los demás (sin inventar datos)\n'
                '  Si solo hay 1 medio, pon "perspectives": null.\n\n'
                'Devuelve estrictamente un objeto JSON con la clave "items": [ ... ].\n\n'
                f"Historias:\n{json.dumps(batch_input, ensure_ascii=False)}"
            )

            try:
                result = _call_gemini_json(
                    api_key,
                    model_holder,
                    prompt,
                    exhausted_models=exhausted_models,
                    discovered_cache=discovered_models,
                )
                items = result.get("items") if isinstance(result, dict) else result
                by_id = {
                    str(item.get("story_id")): item
                    for item in (items or [])
                    if isinstance(item, dict) and item.get("story_id")
                }
                for s in chunk:
                    item = by_id.get(s.story_id)
                    if not item:
                        continue
                    one_liner = str(item.get("one_liner") or "").strip()
                    w_headline = str(item.get("widget_headline") or "").strip()
                    w_summary = str(item.get("widget_summary") or "").strip()
                    bullets = [str(b).strip() for b in (item.get("bullets") or []) if str(b).strip()]
                    cat = str(item.get("category") or "").strip()
                    persp = _sanitize_perspectives(item.get("perspectives"), s)
                    if one_liner:
                        s.one_liner = one_liner
                    if w_headline:
                        s.widget_headline = w_headline[:72]
                    if w_summary:
                        s.widget_summary = w_summary[:115]
                    if bullets:
                        s.ai_bullets = bullets[:3]
                    if cat in CATEGORIES:
                        s.category = cat
                    if persp:
                        s.perspectives = persp
                    s.ai_summary = "gemini"
                mode_used = "gemini"
            except Exception as exc:
                print(f"[WARN] Gemini batch {chunk_start // batch_size + 1} fallback ({exc})")

    # Brief cooldown before Briefing call so free-tier RPM limits don't trigger 429
    if gemini_enabled and pending_for_ai:
        time.sleep(4)

    # Step 3: Build Daily Briefing (preferring Ecuador-focused top stories)
    briefing = _build_daily_briefing(
        stories=stories,
        api_key=api_key if gemini_enabled else "",
        model_holder=model_holder,
        cached_briefing=cached_briefing,
        exhausted_models=exhausted_models,
        discovered_cache=discovered_models,
    )
    if briefing.get("generated_by") == "gemini":
        mode_used = "gemini"
    return briefing, mode_used


def _derive_fallback_themes(stories: list[StoryCluster]) -> list[str]:
    themes: list[str] = []
    for s in stories:
        label = s.category if s.geo_tag in ("Nacional", "Internacional", s.category) else f"{s.category} · {s.geo_tag}"
        if label not in themes:
            themes.append(label)
        if len(themes) >= 4:
            break
    return themes or ["Ecuador", "Actualidad"]


def _build_fallback_audio_script(
    greeting: str,
    date_human: str,
    highlights: list[dict[str, Any]],
) -> str:
    lines = [f"{greeting}. Este es tu resumen de EcuadorNews para hoy, {date_human}."]
    for idx, hl in enumerate(highlights[:5], start=1):
        lines.append(f"Punto {idx}: {hl['title']}. {hl['takeaway']}")
    lines.append("Eso es lo más importante en Ecuador por ahora. Puedes explorar cada historia para comparar la cobertura entre medios.")
    return " ".join(lines)


def _can_reuse_cached_briefing(
    cached: dict[str, Any] | None,
    edition: str,
    date_iso: str,
    chosen: list[StoryCluster],
    max_age_minutes: int = 90,
) -> bool:
    if not cached or cached.get("generated_by") != "gemini":
        return False
    if cached.get("edition") != edition or cached.get("date_ec") != date_iso:
        return False
    highlights = cached.get("highlights") or []
    if not highlights or not all(isinstance(h, dict) and h.get("short_title") for h in highlights[:4]):
        return False
    if not cached.get("number_of_the_day") or not cached.get("what_to_watch"):
        return False
    try:
        prev_dt = datetime.fromisoformat(str(cached.get("generated_at") or ""))
        age_min = (datetime.now(ECUADOR_TZ) - prev_dt).total_seconds() / 60.0
        if age_min > max_age_minutes:
            return False
    except Exception:
        return False
    prev_ids = {str(h.get("story_id")) for h in highlights if isinstance(h, dict)}
    curr_ids = {s.story_id for s in chosen}
    overlap = len(prev_ids & curr_ids)
    return overlap >= min(5, len(curr_ids))


def _build_daily_briefing(
    stories: list[StoryCluster],
    api_key: str,
    model_holder: list[str],
    cached_briefing: dict[str, Any] | None = None,
    exhausted_models: set[str] | None = None,
    discovered_cache: list[str] | None = None,
) -> dict[str, Any]:
    edition, greeting, date_iso, date_human = _current_edition()
    generated_at = now_ecuador_iso()

    # Pick top 7 general Ecuador-focused stories (niche feeds stay in their dedicated sections)
    ec_stories = [s for s in stories if s.is_ecuador_focused and s.feed_scope == "general"]
    chosen = ec_stories[:7]
    if len(chosen) < 7:
        chosen_ids = {s.story_id for s in chosen}
        for s in stories:
            if s.story_id not in chosen_ids and s.feed_scope == "general":
                chosen.append(s)
                if len(chosen) >= 7:
                    break

    if _can_reuse_cached_briefing(cached_briefing, edition, date_iso, chosen):
        print(f"[INFO] Reutilizando Briefing Gemini vigente ({edition}) para cuidar cuota diaria.")
        return cached_briefing  # type: ignore[return-value]

    default_highlights = [
        {
            "story_id": s.story_id,
            "title": s.title,
            "short_title": s.widget_headline or s.title,
            "takeaway": s.one_liner or s.extractive_summary,
            "why_it_matters": (
                f"Cobertura simultánea de {s.sources_count} medios en {s.category} ({s.geo_tag})."
                if s.sources_count > 1
                else f"Tema destacado en {s.category} reportado por {s.lead_source}."
            ),
            "category": s.category,
            "geo_tag": s.geo_tag,
            "sources_count": s.sources_count,
            "is_breaking": s.is_breaking,
            "lead_url": s.lead_url,
        }
        for s in chosen
    ]

    briefing: dict[str, Any] = {
        "id": f"brief_{date_iso}_{edition}",
        "edition": edition,
        "greeting": greeting,
        "date_ec": date_iso,
        "date_human": date_human,
        "generated_at": generated_at,
        "generated_by": "extractive",
        "reading_minutes": max(1, min(4, round(len(default_highlights) * 0.35))),
        "headline": f"Resumen de Ecuador — {date_human}",
        "intro": (
            f"Las {len(default_highlights)} historias más relevantes del momento en Ecuador, "
            f"seleccionadas entre {sum(s.sources_count for s in chosen)} coberturas de medios nacionales y locales."
        ),
        "key_themes": _derive_fallback_themes(chosen),
        "audio_script": _build_fallback_audio_script(greeting, date_human, default_highlights),
        "number_of_the_day": None,
        "what_to_watch": [],
        "debate_of_the_day": None,
        "highlights": default_highlights,
    }

    if not api_key or not chosen:
        return briefing

    prompt = (
        f"Eres el editor jefe de EcuadorNews (estilo The Economist Espresso / Axios Smart Brevity). "
        f"Redacta el Informe Ejecutivo ({edition}, {date_human}) para un lector en Ecuador.\n"
        "Con base estricta en estas historias (sin inventar datos ni cifras), devuelve un objeto JSON con:\n"
        '- "headline": titular editorial atractivo y sintético del día (máx. 80 caracteres)\n'
        '- "intro": "Pulso de Ecuador" en 2 frases claras resumiendo los grandes ejes del día\n'
        '- "key_themes": arreglo de 3 a 4 etiquetas cortas de los temas del día (ej. "Ciberseguridad", "Movilidad Quito", "Lluvias")\n'
        '- "audio_script": guion natural hablado en español para leer en voz alta (~75 a 105 segundos, empezando con el saludo del momento del día y cubriendo las 4 noticias más importantes de forma fluida, sin viñetas ni símbolos raros)\n'
        '- "number_of_the_day": objeto con el dato numérico o fecha más reveladora del día tomada estrictamente de las historias: {"value": "ej. 20 familias o 1 ene 2027 o 6 medios (máx. 18 chars)", "label": "etiqueta corta (máx. 42 chars)", "context": "explicación en 1 frase clara (máx. 135 chars)", "story_id": "id de la historia correspondiente"}\n'
        '- "what_to_watch": arreglo de 2 a 3 avisos prácticos de qué vigilar en las próximas 24–48 horas en Ecuador según las noticias (feriados, suspensiones, lluvias, plazos, decisiones): [{"when": "Hoy | Mañana | 48h | fecha corta (máx. 12 chars)", "title": "título concreto (máx. 55 chars)", "detail": "detalle práctico en 1 frase (máx. 125 chars)", "story_id": "id relacionado o null"}]\n'
        '- "debate_of_the_day": objeto destacando 1 sola historia multi-medio con dos ángulos distintos entre medios (o null si no aplica): {"story_id": "id", "topic": "tema central en máx. 65 chars", "angle_a": "Medio A: qué prioriza en 1 frase (máx. 115 chars)", "angle_b": "Medio B: qué prioriza en 1 frase (máx. 115 chars)"}\n'
        '- "items": objeto donde cada clave es el story_id y su valor es {"short_title": "titular periodístico completo y claro en MÁX. 60 caracteres sin puntos suspensivos", "takeaway": "qué pasó en 1 frase directa (máx. 135 chars)", "why_it_matters": "por qué importa o cómo impacta a la gente en Ecuador en 1 frase clara (máx. 135 chars)"}\n\n'
        f"Historias:\n{json.dumps([{'story_id': s.story_id, 'title': s.title, 'category': s.category, 'geo_tag': s.geo_tag, 'sources_count': s.sources_count, 'one_liner': s.one_liner, 'bullets': s.ai_bullets[:2], 'perspectives': s.perspectives} for s in chosen], ensure_ascii=False)}"
    )

    try:
        res = _call_gemini_json(
            api_key,
            model_holder,
            prompt,
            exhausted_models=exhausted_models,
            discovered_cache=discovered_cache,
        )
        if isinstance(res, dict):
            if res.get("headline"):
                briefing["headline"] = str(res["headline"]).strip()
            if res.get("intro"):
                briefing["intro"] = str(res["intro"]).strip()
            themes = res.get("key_themes")
            if isinstance(themes, list):
                clean_themes = [str(t).strip() for t in themes if str(t).strip()][:4]
                if clean_themes:
                    briefing["key_themes"] = clean_themes
            if res.get("audio_script"):
                briefing["audio_script"] = str(res["audio_script"]).strip()

            num = res.get("number_of_the_day")
            if isinstance(num, dict) and str(num.get("value") or "").strip():
                briefing["number_of_the_day"] = {
                    "value": str(num["value"]).strip()[:24],
                    "label": str(num.get("label") or "").strip()[:55],
                    "context": str(num.get("context") or "").strip()[:160],
                    "story_id": str(num.get("story_id") or "").strip() or None,
                }

            raw_watch = res.get("what_to_watch")
            if isinstance(raw_watch, list):
                clean_watch = []
                for w in raw_watch[:3]:
                    if not isinstance(w, dict) or not str(w.get("title") or "").strip():
                        continue
                    clean_watch.append(
                        {
                            "when": str(w.get("when") or "Pronto").strip()[:16],
                            "title": str(w["title"]).strip()[:70],
                            "detail": str(w.get("detail") or "").strip()[:150],
                            "story_id": str(w.get("story_id") or "").strip() or None,
                        }
                    )
                if clean_watch:
                    briefing["what_to_watch"] = clean_watch

            deb = res.get("debate_of_the_day")
            if isinstance(deb, dict) and str(deb.get("topic") or "").strip() and str(deb.get("angle_a") or "").strip():
                briefing["debate_of_the_day"] = {
                    "story_id": str(deb.get("story_id") or "").strip() or None,
                    "topic": str(deb["topic"]).strip()[:80],
                    "angle_a": str(deb["angle_a"]).strip()[:140],
                    "angle_b": str(deb.get("angle_b") or "").strip()[:140],
                }

            items = res.get("items") or res.get("takeaways") or {}
            if isinstance(items, dict):
                for hl in briefing["highlights"]:
                    entry = items.get(hl["story_id"])
                    if isinstance(entry, dict):
                        if entry.get("short_title"):
                            hl["short_title"] = str(entry["short_title"]).strip()[:72]
                        if entry.get("takeaway"):
                            hl["takeaway"] = str(entry["takeaway"]).strip()
                        if entry.get("why_it_matters"):
                            hl["why_it_matters"] = str(entry["why_it_matters"]).strip()
                    elif isinstance(entry, str) and entry.strip():
                        hl["takeaway"] = entry.strip()
            briefing["generated_by"] = "gemini"
    except Exception as exc:
        print(f"[WARN] Gemini briefing fallback ({exc})")

    return briefing

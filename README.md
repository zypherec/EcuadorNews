# EcuadorNews

Bot automatizado recolector y curador de noticias de Ecuador + app iOS nativa en SwiftUI optimizada para **iPhone Duo** (iOS 27).

## Estructura del proyecto

- `bot/` — Recolector, agrupador de historias, ranking, resúmenes con Gemini API y servidor local en Python.
- `.github/workflows/update-news.yml` — Automatización 24/7 en la nube (cada 30 min) con despliegue gratuito en **GitHub Pages**.
- `public/` — Salida estática lista para GitHub Pages y pruebas locales (`stories.json`, `briefing.json`, `meta.json`, `index.html`).
- `ios/` — App iOS nativa en SwiftUI optimizada para la pantalla externa (5.4") y pantalla interna plegable (7.6") del iPhone Duo *(Fases 4 y 5)*.

---

## Uso local (Mac)

```bash
cd bot
python3 -m venv .venv
source .venv/bin/activate
pip install -r requirements.txt

# 1. Recolectar noticias, agrupar historias y generar public/
python3 run.py

# 2. (Opcional) Activar resúmenes con Gemini API
cp .env.example .env
# Edita .env y agrega tu GEMINI_API_KEY gratuita de Google AI Studio

# 3. Levantar el servidor local para probar con el Simulador o tu iPhone Duo en Wi-Fi
python3 server.py
```

Endpoints locales disponibles:
- `http://127.0.0.1:8787/` — Vista rápida del estado y top 10
- `http://127.0.0.1:8787/stories.json` — Feed de historias agrupadas (mismo contrato que GitHub Pages)
- `http://127.0.0.1:8787/briefing.json` — Briefing Diario
- `http://127.0.0.1:8787/api/stories?category=Seguridad&breaking=1&limit=10` — Filtros rápidos para pruebas

---

## Publicar en la nube (24/7 sin tener tu Mac encendida, costo \$0)

1. Crea un repositorio en GitHub (ej. `EcuadorNews`) y sube este proyecto (`git init && git add . && git commit -m "Initial" && git push`).
2. En tu repositorio de GitHub ve a **Settings → Pages → Build and deployment → Source** y selecciona **GitHub Actions**.
3. *(Opcional para resúmenes con IA)* Ve a **Settings → Secrets and variables → Actions → New repository secret**, crea `GEMINI_API_KEY` con tu clave gratuita de Google AI Studio (`https://aistudio.google.com/apikey`).
4. Ve a la pestaña **Actions → Update EcuadorNews Feed → Run workflow** para tu primera publicación (después corre automáticamente cada 30 minutos).

Tu app en el iPhone Duo solo necesitará apuntar a tu URL HTTPS de GitHub Pages:
`https://<tu-usuario>.github.io/<tu-repo>/stories.json` y `briefing.json`.

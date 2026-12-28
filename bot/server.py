#!/usr/bin/env python3
from __future__ import annotations

import argparse
import json
import socket
from http import HTTPStatus
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from typing import Any
from urllib.parse import parse_qs, urlsplit

REPO_DIR = Path(__file__).resolve().parent.parent
DEFAULT_PUBLIC_DIR = REPO_DIR / "public"


def _detect_lan_ip() -> str:
    try:
        with socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as s:
            s.connect(("8.8.8.8", 80))
            return s.getsockname()[0]
    except Exception:
        return "127.0.0.1"


def create_handler(public_dir: Path):
    class FeedRequestHandler(BaseHTTPRequestHandler):
        def _send_bytes(
            self,
            payload: bytes,
            content_type: str = "application/json; charset=utf-8",
            status: int = HTTPStatus.OK,
        ) -> None:
            self.send_response(status)
            self.send_header("Content-Type", content_type)
            self.send_header("Content-Length", str(len(payload)))
            self.send_header("Access-Control-Allow-Origin", "*")
            self.send_header("Cache-Control", "no-cache")
            self.end_headers()
            self.wfile.write(payload)

        def _send_json(self, data: Any, status: int = HTTPStatus.OK) -> None:
            raw = json.dumps(data, ensure_ascii=False, indent=2).encode("utf-8")
            self._send_bytes(raw, "application/json; charset=utf-8", status=status)

        def _read_json_file(self, filename: str) -> dict[str, Any] | None:
            path = public_dir / filename
            if not path.exists():
                return None
            return json.loads(path.read_text(encoding="utf-8"))

        def do_OPTIONS(self) -> None:  # noqa: N802
            self.send_response(HTTPStatus.NO_CONTENT)
            self.send_header("Access-Control-Allow-Origin", "*")
            self.send_header("Access-Control-Allow-Methods", "GET, OPTIONS")
            self.send_header("Access-Control-Allow-Headers", "Content-Type")
            self.end_headers()

        def do_GET(self) -> None:  # noqa: N802
            parsed = urlsplit(self.path)
            path = parsed.path.rstrip("/") or "/"
            query = parse_qs(parsed.query)

            if path in ("/", "/index.html"):
                html_path = public_dir / "index.html"
                if html_path.exists():
                    self._send_bytes(
                        html_path.read_bytes(),
                        content_type="text/html; charset=utf-8",
                    )
                else:
                    self._send_json(
                        {"error": "Feed aún no generado. Ejecuta: python3 bot/run.py"},
                        status=HTTPStatus.NOT_FOUND,
                    )
                return

            if path in ("/meta.json", "/api/health"):
                meta = self._read_json_file("meta.json")
                if meta is None:
                    self._send_json({"status": "empty", "hint": "Ejecuta python3 bot/run.py"}, status=HTTPStatus.NOT_FOUND)
                else:
                    self._send_json({"status": "ok", **meta})
                return

            if path in ("/briefing.json", "/api/briefing"):
                briefing = self._read_json_file("briefing.json")
                if briefing is None:
                    self._send_json({"error": "briefing.json no encontrado"}, status=HTTPStatus.NOT_FOUND)
                else:
                    self._send_json(briefing)
                return

            if path in ("/sources.json", "/api/sources"):
                sources = self._read_json_file("sources.json")
                if sources is None:
                    self._send_json({"error": "sources.json no encontrado"}, status=HTTPStatus.NOT_FOUND)
                else:
                    self._send_json(sources)
                return

            if path in ("/stories.json", "/api/stories"):
                data = self._read_json_file("stories.json")
                if data is None:
                    self._send_json({"error": "stories.json no encontrado"}, status=HTTPStatus.NOT_FOUND)
                    return

                stories = data.get("stories") or []

                # Optional query filters for quick testing / API usage
                category = (query.get("category") or [""])[0].strip().lower()
                region = (query.get("region") or [""])[0].strip().lower()
                search = (query.get("q") or [""])[0].strip().lower()
                breaking_only = (query.get("breaking") or [""])[0].strip().lower() in ("1", "true", "yes")
                limit_raw = (query.get("limit") or [""])[0].strip()

                if category:
                    stories = [s for s in stories if s.get("category", "").lower() == category]
                if region:
                    stories = [s for s in stories if s.get("geo_tag", "").lower() == region]
                if breaking_only:
                    stories = [s for s in stories if s.get("is_breaking")]
                if search:
                    stories = [
                        s
                        for s in stories
                        if search in s.get("title", "").lower()
                        or search in s.get("one_liner", "").lower()
                    ]
                if limit_raw.isdigit():
                    stories = stories[: int(limit_raw)]

                if any((category, region, search, breaking_only, limit_raw)):
                    filtered = dict(data)
                    filtered["count"] = len(stories)
                    filtered["stories"] = stories
                    self._send_json(filtered)
                else:
                    self._send_json(data)
                return

            self._send_json({"error": f"Ruta no encontrada: {path}"}, status=HTTPStatus.NOT_FOUND)

        def log_message(self, format: str, *args: Any) -> None:
            print(f"[HTTP] {self.address_string()} - {format % args}")

    return FeedRequestHandler


def main() -> int:
    parser = argparse.ArgumentParser(description="Servidor API local ligero para EcuadorNews iOS")
    parser.add_argument("--host", default="0.0.0.0", help="Host de escucha (default: 0.0.0.0)")
    parser.add_argument("--port", type=int, default=8787, help="Puerto HTTP (default: 8787)")
    parser.add_argument("--public-dir", type=Path, default=DEFAULT_PUBLIC_DIR, help="Carpeta public/")
    args = parser.parse_args()

    server = ThreadingHTTPServer((args.host, args.port), create_handler(args.public_dir))
    lan_ip = _detect_lan_ip()

    print("EcuadorNews API local activo:")
    print(f"  Simulador iOS:  http://127.0.0.1:{args.port}/stories.json")
    print(f"  iPhone Duo LAN: http://{lan_ip}:{args.port}/stories.json")
    print(f"  Panel web:      http://127.0.0.1:{args.port}/")
    print("Presiona Ctrl+C para detener.")

    try:
        server.serve_forever()
    except KeyboardInterrupt:
        print("\nServidor detenido.")
    finally:
        server.server_close()
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

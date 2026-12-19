"""Сборка Miami Brawl для браузера. Без аргументов собирает игру и открывает локально."""

import argparse
import functools
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
import subprocess
import sys
import webbrowser
from zipfile import ZipFile, ZIP_DEFLATED

from run_godot import find_godot

ROOT = Path(__file__).resolve().parents[1]
WEB = ROOT / "builds" / "web"
INDEX = WEB / "index.html"
BUNDLE = WEB.parent / "miami-brawl-web.zip"
# Хранилище профиля в браузере привязано к источнику, включая порт.
DEFAULT_PORT = 8073


def build() -> None:
    engine = find_godot()
    if not engine:
        sys.exit("Укажите путь к Godot 4.8 в переменной GODOT.")
    WEB.mkdir(parents=True, exist_ok=True)
    (WEB.parent / ".gdignore").touch()
    for step, args in [("import", ["--import"]), ("export", ["--export-release", "Web", str(INDEX)])]:
        log = WEB.parent / f"web-{step}.log"
        result = subprocess.run([engine, "--headless", "--path", str(ROOT), "--log-file", str(log), *args],
                                cwd=ROOT, stdout=subprocess.DEVNULL)
        errors = [line for line in log.read_text(encoding="utf-8").splitlines() if "ERROR:" in line]
        if result.returncode or errors:
            print(*errors[:10], sep="\n")
            sys.exit(f"Ошибка Godot. Проверьте шаблоны экспорта Web и журнал {log}")
    for suffix in (".html", ".wasm", ".js", ".pck"):
        if not INDEX.with_suffix(suffix).stat().st_size:
            sys.exit(f"Пустой файл экспорта {suffix}")
    with ZipFile(BUNDLE, "w", ZIP_DEFLATED) as archive:
        for path in sorted(WEB.glob("index.*")):
            if path.is_file() and path.suffix in {".html", ".js", ".png", ".wasm", ".pck"}:
                archive.write(path, path.name)
    print(f"Готово {BUNDLE} ({BUNDLE.stat().st_size / 1024**2:.1f} МиБ)", flush=True)


class GameHandler(SimpleHTTPRequestHandler):
    extensions_map = {**SimpleHTTPRequestHandler.extensions_map, ".wasm": "application/wasm",
                      ".js": "text/javascript", ".pck": "application/octet-stream"}

    def end_headers(self):
        self.send_header("Cache-Control", "no-store")
        super().end_headers()


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument("--build-only", action="store_true", help="Только собрать и упаковать")
    mode.add_argument("--serve-only", action="store_true", help="Запустить готовую сборку")
    parser.add_argument("--no-browser", action="store_true", help="Не открывать браузер автоматически")
    parser.add_argument("--port", type=int, help="Порт на 127.0.0.1, по умолчанию 8073. 0 — свободный")
    args = parser.parse_args()
    if not args.serve_only:
        build()
    if args.build_only:
        return
    if not INDEX.is_file():
        sys.exit("Сначала соберите игру без --serve-only.")
    handler = functools.partial(GameHandler, directory=str(WEB))
    try:
        port = DEFAULT_PORT if args.port is None else args.port
        local = ThreadingHTTPServer(("127.0.0.1", port), handler)
    except OSError as error:
        if args.port is not None:
            sys.exit(f"Не удалось открыть порт {args.port}. {error}")
        print(f"Порт {DEFAULT_PORT} недоступен. На временном порту будет отдельный профиль.")
        local = ThreadingHTTPServer(("127.0.0.1", 0), handler)
    with local as server:
        url = f"http://127.0.0.1:{server.server_port}/"
        print(f"Miami Brawl  {url}  (Ctrl+C для остановки)", flush=True)
        if not args.no_browser:
            webbrowser.open(url)
        try:
            server.serve_forever()
        except KeyboardInterrupt:
            pass


if __name__ == "__main__":
    main()

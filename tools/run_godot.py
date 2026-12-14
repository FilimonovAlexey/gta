"""Поиск Godot для запуска игры и сборки спрайтов."""

import os
from pathlib import Path
import shutil
import subprocess
import sys


def find_godot() -> str | None:
    if os.environ.get("GODOT"):
        return shutil.which(os.environ["GODOT"])
    engine = shutil.which("godot") or shutil.which("godot4")
    if engine:
        return engine
    if sys.platform == "win32":
        import winreg

        # Рабочий стол может быть перенесён в OneDrive.
        key = r"Software\Microsoft\Windows\CurrentVersion\Explorer\User Shell Folders"
        with winreg.OpenKey(winreg.HKEY_CURRENT_USER, key) as folders:
            desktop = Path(os.path.expandvars(winreg.QueryValueEx(folders, "Desktop")[0]))
        for version in ("4.8", "4.7.2"):
            path = desktop / f"Godot_v{version}-stable_win64.exe"
            if path.is_file():
                return str(path)
    if sys.platform == "darwin":
        return shutil.which("/Applications/Godot.app/Contents/MacOS/Godot")
    return None


if __name__ == "__main__":
    engine = find_godot()
    if not engine:
        sys.exit("Godot не найден. Укажите путь к исполняемому файлу в переменной GODOT.")
    root = Path(__file__).resolve().parents[1]
    sys.exit(subprocess.call([engine, "--path", str(root), *sys.argv[1:]], cwd=root))

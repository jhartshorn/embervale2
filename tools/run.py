#!/usr/bin/env python3
"""Run the pinned project with a locally installed Godot editor."""
import os
from pathlib import Path
import shutil
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[1]
CANDIDATES = [
    os.environ.get("GODOT_EXE"),
    shutil.which("godot"),
    ROOT / "build/tooling/Godot.app/Contents/MacOS/Godot",
    Path("/Applications/Godot.app/Contents/MacOS/Godot"),
]


def godot_binary():
    for candidate in CANDIDATES:
        if candidate and Path(candidate).is_file():
            return str(candidate)
    raise SystemExit("Install Godot 4.7.2 or set GODOT_EXE to its executable.")


def main():
    args = sys.argv[1:]
    mode = args.pop(0) if args else "play"
    commands = {
        "play": [],
        "editor": ["--editor"],
        "import": ["--headless", "--editor", "--import"],
        "test": ["--headless", "--script", "res://tests/run_suite.gd"],
        "export": ["--headless", "--export-debug", "Android", "build/Embervale2-demo.apk"],
        "qa": ["--headless", "--export-debug", "Android QA", "build/Embervale2-qa.apk"],
    }
    if mode not in commands:
        raise SystemExit("Choose play, editor, import, test, export or qa.")
    (ROOT / "build").mkdir(exist_ok=True)
    (ROOT / "build/.gdignore").touch()
    command = [godot_binary(), "--path", str(ROOT), *commands[mode], *args]
    if mode in ("export", "qa"):
        result = subprocess.run(command, cwd=ROOT, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
        log = ROOT / "build" / (mode + ".log")
        log.write_text(result.stdout)
        errors = [line for line in result.stdout.splitlines() if "ERROR:" in line or "SCRIPT ERROR" in line]
        if result.returncode or errors:
            print(result.stdout)
            return result.returncode or 1
        print(f"Export complete. Build log: {log}")
        return 0
    return subprocess.call(command, cwd=ROOT)


if __name__ == "__main__":
    raise SystemExit(main())

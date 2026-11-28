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
        "scene-test": ["--headless", "--script", "res://tests/scene_suite.gd", "--", "--qa-local"],
        "hydrology-test": ["--headless", "--script", "res://tests/hydrology_suite.gd"],
        "river-map-test": ["--headless", "--script", "res://tests/river_map_suite.gd"],
        "combat-test": ["--headless", "--script", "res://tests/combat_suite.gd", "--", "--qa-local"],
        "combat-feedback-test": ["--headless", "--script", "res://tests/combat_feedback_suite.gd", "--", "--qa-local"],
        "export": ["--headless", "--export-debug", "Android", "build/Embervale2-demo.apk"],
        "release": ["--headless", "--export-release", "Android", "build/Embervale2-demo-release.apk"],
        "qa": ["--headless", "--export-debug", "Android QA", "build/Embervale2-qa.apk"],
    }
    if mode not in commands:
        raise SystemExit("Choose play, editor, import, test, scene-test, hydrology-test, river-map-test, combat-test, combat-feedback-test, export, release or qa.")
    (ROOT / "build").mkdir(exist_ok=True)
    (ROOT / "build/.gdignore").touch()
    command = [godot_binary(), "--path", str(ROOT), *commands[mode], *args]
    environment = os.environ.copy()
    if mode == "release":
        # A locally installable candidate. A distribution key can override these
        # through Godot's supported environment variables without entering Git.
        development_key = ROOT / "build/tooling/debug.keystore"
        if not environment.get("GODOT_ANDROID_KEYSTORE_RELEASE_PATH"):
            if not development_key.is_file():
                raise SystemExit("Run tools/configure_android.py or provide a release keystore through Godot's environment variables.")
            environment.update({
                "GODOT_ANDROID_KEYSTORE_RELEASE_PATH": str(development_key),
                "GODOT_ANDROID_KEYSTORE_RELEASE_USER": "androiddebugkey",
                "GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD": "android",
            })
    if mode in ("export", "release", "qa", "test", "scene-test", "hydrology-test", "river-map-test", "combat-test", "combat-feedback-test"):
        log = ROOT / "build" / (mode + ".log")
        timeout = 420 if mode == "combat-test" else (120 if mode == "combat-feedback-test" else (60 if mode in ("test", "scene-test", "hydrology-test", "river-map-test") else 180))
        try:
            result = subprocess.run(command, cwd=ROOT, env=environment, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, timeout=timeout)
        except subprocess.TimeoutExpired as error:
            output = error.stdout.decode() if isinstance(error.stdout, bytes) else (error.stdout or "")
            log.write_text(output)
            print(output)
            print(f"Godot check exceeded its {timeout}-second timeout.")
            return 1
        log.write_text(result.stdout)
        errors = [line for line in result.stdout.splitlines() if "ERROR:" in line or "SCRIPT ERROR" in line]
        if result.returncode or errors:
            print(result.stdout)
            return result.returncode or 1
        print(result.stdout if mode in ("test", "scene-test", "hydrology-test", "river-map-test", "combat-test", "combat-feedback-test") else f"Export complete. Build log: {log}")
        return 0
    return subprocess.call(command, cwd=ROOT)


if __name__ == "__main__":
    raise SystemExit(main())

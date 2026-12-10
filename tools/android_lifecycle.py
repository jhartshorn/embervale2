#!/usr/bin/env python3
"""Exercise campaign saves, Android Back/Home and an in-place APK update.

The selected Android device must be online and authorised. The script
creates one campaign journey and keeps all existing save slots.
"""
import argparse
import hashlib
import json
import struct
import subprocess
import time
import uuid
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
PACKAGE = "org.embervale.sequel"
SAVES = "files/campaign_saves"


def require(condition, message):
    if not condition:
        raise SystemExit(message)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--serial", required=True)
    parser.add_argument("--debug-apk", type=Path, default=ROOT / "build/Embervale2-demo.apk")
    parser.add_argument("--release-apk", type=Path, default=ROOT / "build/Embervale2-demo-release.apk")
    parser.add_argument("--output-dir", type=Path, default=ROOT / "build")
    args = parser.parse_args()
    args.output_dir.mkdir(parents=True, exist_ok=True)
    output = args.output_dir / f"android-lifecycle-{uuid.uuid4().hex[:8]}"
    base = ["adb", "-s", args.serial]

    def adb(*command, check=True, timeout=60):
        return subprocess.run([*base, *command], check=check, capture_output=True, timeout=timeout).stdout

    def sandbox(*command):
        return adb("shell", "run-as", PACKAGE, *command, check=False)

    def launch(cold=False):
        result = adb("shell", "am", "start", "-W", "-n", activity).decode()
        require("Error:" not in result, f"Could not launch {activity}: {result.strip()}")
        if cold:
            wait_for("the Godot main loop", engine_started, timeout=60)
        time.sleep(1.0)

    def engine_started():
        pid = adb("shell", "pidof", PACKAGE, check=False).decode().strip()
        if not pid.isdigit():
            return False
        log = adb("logcat", "-d", f"--pid={pid}", "-s", "Godot:V", "*:S", check=False)
        return b"OnGodotMainLoopStarted" in log

    def key(name):
        adb("shell", "input", "keyevent", f"KEYCODE_{name}")
        time.sleep(0.25)

    def screen():
        return adb("exec-out", "screencap", "-p")

    def capture(name, screenshot=None):
        artifact = output.with_name(f"{output.name}-{name}.png")
        screenshot = screen() if screenshot is None else screenshot
        artifact.write_bytes(screenshot)
        return screenshot

    def slots():
        return set(sandbox("ls", "-1", SAVES).decode().splitlines())

    def snapshot(slot):
        directory = f"{SAVES}/{slot}"
        names = [name for name in sandbox("ls", "-1", directory).decode().splitlines()
                 if name.startswith("checkpoint_") and name.endswith(".json")]
        if not names:
            return None
        envelope = json.loads(sandbox("cat", f"{directory}/{max(names)}"))
        payload = envelope["payload"]
        require(hashlib.sha256(payload.encode()).hexdigest() == envelope["sha256"],
                f"Checkpoint digest failed for {slot}")
        return json.loads(payload)

    def wait_for(label, condition, timeout=30):
        deadline = time.monotonic() + timeout
        while time.monotonic() < deadline:
            value = condition()
            if value:
                return value
            time.sleep(0.5)
        capture("timeout")
        raise SystemExit(f"Timed out waiting for {label}. See screenshots at {output}.")

    def checkpoint_after(previous):
        current = snapshot(slot)
        if current and int(current["revision"]) > int(previous["revision"]):
            return current
        return None

    def screen_after(previous):
        current = screen()
        return current if current != previous else None

    def opening_gameplay_screen():
        raw = adb("exec-out", "screencap")
        if len(raw) < 16:
            return None
        width, height, pixel_format, _ = struct.unpack_from("<4I", raw)
        if pixel_format != 1 or width <= height or len(raw) != 16 + width * height * 4:
            return None
        # The opening terrain is lit. The pause, checkpoint and loading screens
        # leave these areas on either side of the centre panel dark.
        for column in (1, 2, 8, 9):
            offset = 16 + (width * (height // 2) + width * column // 10) * 4
            if max(raw[offset:offset + 3]) > 96:
                return screen()
        return None

    def load_latest_checkpoint(variant):
        title = capture(f"{variant}-title")
        key("DPAD_DOWN")
        focused = wait_for("Load Game focus", lambda: screen_after(title))
        key("ENTER")
        save_list = wait_for("the load list", lambda: screen_after(focused))
        capture(f"{variant}-saves", save_list)
        key("ENTER")
        wait_for("the selected journey's checkpoints", lambda: screen_after(save_list))
        key("ENTER")
        return wait_for("the loaded journey to render", opening_gameplay_screen, timeout=90)

    print(f"Checking Android lifecycle on {args.serial}", flush=True)
    adb("wait-for-device", timeout=30)
    adb("install", "--no-incremental", "-r", str(args.debug_apk), timeout=90)
    require(sandbox("id").startswith(b"uid="), "The debug APK must allow run-as to inspect campaign checkpoints.")
    activity = adb("shell", "cmd", "package", "resolve-activity", "--brief", PACKAGE).decode().splitlines()[-1].strip()
    require(activity.startswith(PACKAGE + "/"), "The debug APK has no verified launcher activity.")
    adb("shell", "am", "force-stop", PACKAGE)
    before = slots()
    launch(cold=True)

    # A clean title starts on New journey. With saves, it starts on Continue.
    for _ in range(2 if before else 0):
        key("DPAD_DOWN")
    key("ENTER")
    key("DPAD_UP")
    key("ENTER")
    created = wait_for("a new campaign slot", lambda: slots() - before, timeout=300)
    require(len(created) == 1, f"Expected one new campaign slot, found {len(created)}")
    slot = created.pop()
    initial = wait_for("the initial autosave", lambda: snapshot(slot), timeout=90)
    print("Checking Back and Home with the new campaign running", flush=True)
    key("HOME")
    backgrounded = wait_for("the Home checkpoint", lambda: checkpoint_after(initial))
    require(backgrounded["state"]["tick"] > initial["state"]["tick"], "Gameplay must advance before Home")

    launch()
    key("BACK")
    time.sleep(1.0)
    capture("back-paused")
    key("HOME")
    paused = wait_for("the paused checkpoint", lambda: checkpoint_after(backgrounded))
    launch()
    key("HOME")
    paused_again = wait_for("the checkpoint after resuming the pause menu", lambda: checkpoint_after(paused))
    require(paused_again["state"]["tick"] == paused["state"]["tick"], "The menu must freeze time across Home and resume")

    launch()
    key("BACK")
    back_resumed = wait_for("Android Back to redraw gameplay", opening_gameplay_screen)
    capture("back-resumed", back_resumed)
    time.sleep(1.0)
    key("HOME")
    resumed = wait_for("the resumed gameplay checkpoint", lambda: checkpoint_after(paused_again))
    require(resumed["state"]["tick"] > paused["state"]["tick"], "Android Back must resume gameplay")
    adb("shell", "am", "force-stop", PACKAGE)
    launch(cold=True)
    require(snapshot(slot) == resumed, "The committed checkpoint must survive a process restart")

    # With a checkpoint present, focus begins on Continue. Down selects
    # Load Game and the list focuses the most recent journey and checkpoint.
    load_latest_checkpoint("debug")
    time.sleep(1.0)
    key("HOME")
    loaded = wait_for("a new checkpoint after selecting Load Game", lambda: checkpoint_after(resumed))
    require(loaded["state"]["tick"] > resumed["state"]["tick"], "Load Game must restore and resume the saved journey")

    print("Updating the installed game to the release APK", flush=True)
    adb("install", "--no-incremental", "-r", str(args.release_apk), timeout=90)
    launch(cold=True)
    gameplay = load_latest_checkpoint("release")
    release_pid = adb("shell", "pidof", PACKAGE, check=False).decode().strip()
    require(release_pid.isdigit(), "The release APK must remain running after loading")
    capture("release-loaded", gameplay)

    report = {
        "serial": args.serial,
        "package": PACKAGE,
        "api_level": int(adb("shell", "getprop", "ro.build.version.sdk").strip()),
        "release_apk_sha256": hashlib.sha256(args.release_apk.read_bytes()).hexdigest(),
        "slot": slot,
        "initial_tick": initial["state"]["tick"],
        "background_tick": backgrounded["state"]["tick"],
        "paused_tick": paused["state"]["tick"],
        "after_home_paused_tick": paused_again["state"]["tick"],
        "resumed_tick": resumed["state"]["tick"],
        "loaded_tick": loaded["state"]["tick"],
        "process_restart_preserves_checkpoint": True,
        "release_update_installed": True,
        "release_load_screenshot": f"{output.name}-release-loaded.png",
        "pass": True,
    }
    output.with_suffix(".json").write_text(json.dumps(report, indent=2) + "\n")
    print(json.dumps(report, indent=2))
    print(f"Evidence: {output.with_suffix('.json')}")


if __name__ == "__main__":
    try:
        main()
    except subprocess.CalledProcessError as error:
        detail = (error.stderr or error.stdout).decode(errors="replace").strip()
        raise SystemExit(detail or str(error))
    except subprocess.TimeoutExpired as error:
        raise SystemExit(f"Android command timed out: {error.cmd}")

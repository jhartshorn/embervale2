#!/usr/bin/env python3
"""Install and verify the native QA APK on one explicitly selected Android device."""
import argparse
import hashlib
import json
from pathlib import Path
import subprocess
import time
import uuid

ROOT = Path(__file__).resolve().parents[1]
PACKAGE = "org.embervale.sequel.qa"
CAMPAIGN_CAPTURES = ("gameplay", "map", "pause")


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--serial", required=True)
    parser.add_argument("--apk", type=Path, default=ROOT / "build/Embervale2-qa.apk")
    parser.add_argument("--timeout", type=int, default=360)
    args = parser.parse_args()
    base = ["adb", "-s", args.serial]

    def adb(*command, timeout=45, check=True):
        return subprocess.run([*base, *command], check=check, capture_output=True, timeout=timeout)

    print(f"Waiting for {args.serial}…", flush=True)
    adb("wait-for-device", timeout=45)
    state = adb("get-state").stdout.decode().strip()
    if state != "device":
        raise SystemExit("The selected device must be online and authorised.")
    abi = adb("shell", "getprop", "ro.product.cpu.abi").stdout.decode().strip()
    if abi != "arm64-v8a":
        raise SystemExit(f"The QA APK needs arm64-v8a; this device reports {abi}.")
    adb("install", "--no-incremental", "-r", str(args.apk), timeout=90)
    adb("shell", "am", "force-stop", PACKAGE)
    adb("shell", "run-as", PACKAGE, "rm", "-f", "files/qa_report.json",
        *(f"files/campaign-qa-{name}.png" for name in CAMPAIGN_CAPTURES))
    activity = adb("shell", "cmd", "package", "resolve-activity", "--brief", PACKAGE).stdout.decode().splitlines()[-1].strip()
    if not activity.startswith(PACKAGE + "/"):
        raise SystemExit("The APK has no verified launcher activity.")
    adb("shell", "am", "start", "-n", activity)
    deadline = time.monotonic() + args.timeout
    report = None
    while time.monotonic() < deadline:
        result = adb("shell", "run-as", PACKAGE, "cat", "files/qa_report.json", check=False)
        if result.returncode == 0:
            try:
                report = json.loads(result.stdout)
                break
            except json.JSONDecodeError:
                pass
        time.sleep(1)
    stamp = uuid.uuid4().hex[:8]
    report_path = ROOT / "build" / f"android-qa-{stamp}.json"
    pid = adb("shell", "pidof", PACKAGE, check=False).stdout.decode().strip()
    log_options = ["--pid=" + pid] if pid.isdigit() else []
    log = adb("logcat", "-d", "-t", "1200", *log_options).stdout
    report_path.with_suffix(".log").write_bytes(log)
    screenshot = adb("exec-out", "screencap", "-p").stdout
    report_path.with_suffix(".png").write_bytes(screenshot)
    if report is None:
        raise SystemExit(f"QA timed out or crashed. See {report_path.with_suffix('.log')}")
    report["serial"] = args.serial
    report["activity"] = activity
    report["apk_sha256"] = hashlib.sha256(args.apk.read_bytes()).hexdigest()
    report["engine_errors"] = [line for line in log.decode(errors="replace").splitlines()
                               if "godot" in line and ("SCRIPT ERROR:" in line or ": ERROR:" in line)]
    report["captures"] = {}
    for name in CAMPAIGN_CAPTURES:
        result = adb("exec-out", "run-as", PACKAGE, "cat", f"files/campaign-qa-{name}.png", check=False)
        if result.returncode == 0 and result.stdout.startswith(b"\x89PNG\r\n\x1a\n"):
            capture = report_path.with_name(f"{report_path.stem}-{name}.png")
            capture.write_bytes(result.stdout)
            report["captures"][name] = str(capture)
    if report["engine_errors"] or report.get("scenario") != "campaign" or len(report["captures"]) != len(CAMPAIGN_CAPTURES):
        report["pass"] = False
    report_path.write_text(json.dumps(report, indent=2) + "\n")
    print(json.dumps(report, indent=2))
    print(f"Evidence: {report_path}")
    raise SystemExit(0 if report.get("pass") else 1)


if __name__ == "__main__":
    try:
        main()
    except subprocess.CalledProcessError as error:
        raise SystemExit(error.stderr.decode(errors="replace") if error.stderr else str(error))
    except subprocess.TimeoutExpired as error:
        raise SystemExit(f"Android command timed out: {error.cmd}")

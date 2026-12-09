"""Check complete native Compatibility profiles against the documented Mac budgets."""

import argparse
import json
import math
from pathlib import Path


TAGS = {
    "CAMPAIGN_PROFILE", "CAMPAIGN_PROFILE_CHECKPOINTS", "HUSH_PROFILE", "DAWNFIRE_PROFILE_RESULT", "HUSH_RESCUE_RESULT",
    "ARCADE_PROFILE", "ARCADE_PACING_RESULT",
}
TOOLS = {"campaign": "campaign-profile (Atlas)", "checkpoint": "campaign-profile (long checkpoints)",
         "hush": "dawnfire-profile", "arcade": "arcade-profile"}


def read_records(path):
    records = {tag: [] for tag in TAGS}
    for line in path.read_text(encoding="utf-8").splitlines():
        text = line.strip()
        if text.startswith(("ERROR:", "SCRIPT ERROR:")):
            raise ValueError(f"Engine reported {text}")
        tag, _, body = text.partition(" ")
        if tag in records:
            value = json.loads(body)
            if not isinstance(value, dict):
                raise ValueError(f"Invalid {tag} record")
            records[tag].append(value)
    return records


def one(rows, label):
    if len(rows) != 1:
        raise ValueError(f"Expected one {label} record, found {len(rows)}")
    return rows[0]


def number(row, field, *, positive=False):
    value = row.get(field)
    if type(value) not in (int, float) or not math.isfinite(value) or value < 0 or (positive and value == 0):
        raise ValueError(f"Invalid or missing {field}")
    return value


def setup(row):
    viewport = row.get("viewport")
    if not isinstance(viewport, str):
        raise ValueError("Missing viewport")
    dimensions = tuple(float(part) for part in viewport.strip("()").split(","))
    if (row.get("renderer"), row.get("fps_cap"), row.get("vsync"), dimensions) != (
        "gl_compatibility", 60, 1, (1280, 720),
    ):
        raise ValueError("Use Compatibility at 1280 × 720, a 60 FPS cap and enabled VSync")


def require_success(result, count_key):
    if number(result, count_key) < 1 or result.get("failures") != []:
        raise ValueError(f"Gameplay checks did not pass: {result.get('failures', 'missing failures field')}")


def window(rows, key, name, frames):
    record = one([row for row in rows if row.get(key) == name], name)
    if number(record, "frames") != frames:
        raise ValueError(f"{name} expected {frames} frames, found {record['frames']}")
    return record


def check_campaign(records):
    rows = records["CAMPAIGN_PROFILE"]
    setup(one([row for row in rows if "viewport" in row], "campaign setup"))
    pan = window(rows, "scenario", "atlas_pan", 240)
    zoom = window(rows, "scenario", "atlas_zoom", 240)
    return [
        ("Atlas pan p99 (240 frames)", number(pan, "p99_ms"), 50, "ms"),
        ("Atlas pan maximum", number(pan, "max_ms"), 100, "ms"),
        ("Atlas zoom p99 (240 frames)", number(zoom, "p99_ms"), 50, "ms"),
    ]


def checkpoint_intervals(records, mode, *, publishes):
    rows = records["CAMPAIGN_PROFILE"]
    summary = one([row for row in rows if row.get("scenario") == mode], mode)
    size = one([row for row in rows if row.get("scenario") == mode + "_file"], mode + " file")
    if number(size, "surface_cells") < 10_000 or number(size, "bytes", positive=True) < 1:
        raise ValueError(f"{mode} requires a saved history of at least 10,000 surface cells")
    revealed = size.get("revealed_between_writes", False)
    if not isinstance(revealed, bool):
        raise ValueError(f"{mode} does not describe the exploration workload")
    trace = one([row for row in records["CAMPAIGN_PROFILE_CHECKPOINTS"] if row.get("scenario") == mode], mode + " trace")
    events = trace.get("scheduled")
    if not isinstance(events, list) or len(events) != 6 or not all(isinstance(event, dict) for event in events):
        raise ValueError(f"{mode} requires six scheduled events")
    frames = number(summary, "frames", positive=True)
    indices = [number(event, "frame") for event in events]
    if (indices != sorted(set(indices)) or any(index != int(index) or index >= frames for index in indices)
            or number(trace, "other_frames") + len(events) != frames):
        raise ValueError(f"{mode} has inconsistent frame accounting")
    for event in events:
        wrote = number(event, "write_ms") > 0
        if wrote != publishes or (publishes and event.get("saved") is not True):
            raise ValueError(f"{mode} has an unexpected checkpoint publication result")
    intervals = [number(event, "frame_ms", positive=True) for event in events]
    write_mode = trace.get("write_mode")
    expected_mode = "background" if publishes else "control"
    background_fields = {"publication_frame", "publication_frame_ms", "last_active_frame", "active_frame_max_ms", "published_usec"}
    if "write_mode" in trace and write_mode != expected_mode:
        raise ValueError(f"{mode} has an unexpected write mode")
    if write_mode != "background" and any(background_fields.intersection(event) for event in events):
        raise ValueError(f"{mode} needs a background write mode for its publication trace")
    if write_mode == "background":
        peaks = []
        for event, start, dispatch in zip(events, indices, intervals):
            publication = number(event, "publication_frame")
            last_active = number(event, "last_active_frame")
            if not start <= publication <= last_active < frames or any(
                    index != int(index) for index in (publication, last_active)):
                raise ValueError(f"{mode} has inconsistent background frame accounting")
            peak = number(event, "active_frame_max_ms", positive=True)
            if peak < max(dispatch, number(event, "publication_frame_ms", positive=True)):
                raise ValueError(f"{mode} peak is below one of its measured frames")
            peaks.append(peak)
        return peaks, revealed
    return intervals, revealed


def check_checkpoint(records):
    setup(one([row for row in records["CAMPAIGN_PROFILE"] if "viewport" in row], "campaign setup"))
    _, control_revealed = checkpoint_intervals(records, "checkpoint_long_control", publishes=False)
    intervals, revealed = checkpoint_intervals(records, "checkpoint_long", publishes=True)
    if control_revealed != revealed:
        raise ValueError("The long checkpoint control used a different exploration workload")
    return [("Long-history checkpoint maximum (6 writes)", max(intervals), 33.33, "ms")]


def world_count(row, field):
    value = number(row, field, positive=True)
    if value != int(value):
        raise ValueError(f"Expected a whole world count for {field}")
    return value


def check_hush(records):
    result = one(records["DAWNFIRE_PROFILE_RESULT"] + records["HUSH_RESCUE_RESULT"], "Hush gameplay result")
    require_success(result, "checks")
    profile = one(records["HUSH_PROFILE"], "Hush profile")
    setup(profile)
    transfers = profile.get("transfers")
    if not isinstance(transfers, list) or len(transfers) != 22 or not all(isinstance(item, dict) for item in transfers):
        raise ValueError("Expected eleven complete Hush round trips")
    if [item.get("direction") for item in transfers] != ["into_hush", "to_surface"] * 11:
        raise ValueError("Hush transfers are out of order")
    if number(profile, "frames") < 1:
        raise ValueError("Hush arrivals must settle in a rendered world")
    peak_settled = max(world_count(item, "resident_worlds") for item in transfers)
    peak_staged = world_count(profile, "peak_sampled_retained_worlds")
    if peak_staged < peak_settled:
        raise ValueError("Hush peak_sampled_retained_worlds is below the settled world count")
    rendered = [number(item, "rendered_ms", positive=True) for item in transfers]
    rss = [number(item, "process_rss_mib", positive=True) for item in transfers]
    peak_rss = max(rss)
    if number(profile, "peak_sampled_rss_mib", positive=True) != peak_rss:
        raise ValueError("Hush peak_sampled_rss_mib does not match the transfer samples")
    return [
        ("Hush warm entry (10 transfers)", max(rendered[2::2]), 600, "ms"),
        ("Hush warm return (10 transfers)", max(rendered[3::2]), 2500, "ms"),
        ("Hush settled worlds", peak_settled, 1, ""),
        ("Hush peak staged worlds", peak_staged, 2, ""),
        (f"Hush sampled RSS investigation threshold ({len(rss)} samples)", peak_rss, 256, "MiB"),
    ]


def check_arcade(records):
    require_success(one(records["ARCADE_PACING_RESULT"], "Arcade gameplay result"), "runs")
    rows = records["ARCADE_PROFILE"]
    header = one([row for row in rows if "viewport" in row], "Arcade setup")
    setup(header)
    if header.get("focus_confirmed") is not True:
        raise ValueError("Arcade did not confirm foreground focus before the replay")
    if number(header, "render_history_every_ticks") < 1:
        raise ValueError("Use the default or continuous render history for Arcade budget checks")
    metrics = []
    for key, name, frames in [("crown", "Crown", 959), ("overtime", "Overtime", 479)]:
        record = window(rows, "window", key, frames)
        if number(record, "unfocused_frames") != 0:
            raise ValueError(f"{name} contains unfocused frame intervals")
        metrics.append((f"{name} p95 ({frames} frames)", number(record, "p95_ms"), 25, "ms"))
        metrics.append((f"{name} maximum investigation threshold", number(record, "max_ms"), 100, "ms"))
    return metrics


def main(args=None):
    parser = argparse.ArgumentParser(description=__doc__)
    for name, tool in TOOLS.items():
        parser.add_argument(f"--{name}", type=Path, action="append", default=[], help=f"Log from {tool}. Repeat for more runs.")
    parsed = parser.parse_args(args)
    checks = {"campaign": check_campaign, "checkpoint": check_checkpoint, "hush": check_hush, "arcade": check_arcade}
    if not any(vars(parsed).values()):
        parser.error("provide at least one profile log")
    exit_code = 0
    for name, check in checks.items():
        paths = getattr(parsed, name)
        if not paths:
            print(f"OMITTED {name}")
        for path in paths:
            try:
                metrics = check(read_records(path))
            except (OSError, ValueError, OverflowError) as error:
                print(f"INCOMPLETE {path} — {error}")
                exit_code = 2
                continue
            for label, measured, limit, unit in metrics:
                verdict = "PASS" if measured <= limit else "MISS"
                print(f"{verdict} {path.name} — {label}: {measured:g} / {limit:g} {unit}".rstrip())
                if measured > limit:
                    exit_code = max(exit_code, 1)
    return exit_code


if __name__ == "__main__":
    raise SystemExit(main())

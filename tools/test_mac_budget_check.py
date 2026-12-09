import contextlib
import io
import json
from pathlib import Path
import tempfile
import unittest

import mac_budget_check


SETUP = {"renderer": "gl_compatibility", "viewport": "(1280.0, 720.0)", "fps_cap": 60, "vsync": 1}


def arcade(overtime_p95=25):
    return [
        ("ARCADE_PROFILE", dict(SETUP, render_history_every_ticks=15, focus_confirmed=True)),
        ("ARCADE_PROFILE", {"window": "crown", "frames": 959, "unfocused_frames": 0, "p95_ms": 19, "max_ms": 42}),
        ("ARCADE_PROFILE", {"window": "overtime", "frames": 479, "unfocused_frames": 0, "p95_ms": overtime_p95, "max_ms": 51}),
        ("ARCADE_PACING_RESULT", {"runs": 1, "failures": []}),
    ]


def hush():
    trips = [{"direction": direction, "rendered_ms": 450, "resident_worlds": 1, "process_rss_mib": 256}
             for direction in ["into_hush", "to_surface"] * 11]
    trips[1]["rendered_ms"] = 3400
    return [
        ("HUSH_PROFILE", dict(SETUP, frames=210, peak_sampled_rss_mib=256, peak_sampled_retained_worlds=2, transfers=trips)),
        ("DAWNFIRE_PROFILE_RESULT", {"checks": 120, "failures": []}),
    ]


def checkpoints():
    rows = [("CAMPAIGN_PROFILE", SETUP)]
    for mode in ("checkpoint_long_control", "checkpoint_long"):
        events = [{"frame": frame, "frame_ms": 33.33, "write_ms": 8, "saved": True}
                  for frame in range(24, 205, 36)]
        if mode.endswith("_control"):
            for event in events:
                event["write_ms"] = 0
                del event["saved"]
        rows.extend([
            ("CAMPAIGN_PROFILE", {"scenario": mode, "frames": 240}),
            ("CAMPAIGN_PROFILE_CHECKPOINTS", {"scenario": mode, "scheduled": events, "other_frames": 234}),
            ("CAMPAIGN_PROFILE", {"scenario": mode + "_file", "surface_cells": 10_026, "bytes": 194_136}),
        ])
    return rows


class MacBudgetsTest(unittest.TestCase):
    def setUp(self):
        directory = tempfile.TemporaryDirectory()
        self.addCleanup(directory.cleanup)
        self.root = Path(directory.name)

    def log(self, name, rows):
        path = self.root / name
        path.write_text("\n".join(f"{key} {json.dumps(record)}" for key, record in rows), encoding="utf-8")
        return str(path)

    def check(self, *args):
        output = io.StringIO()
        with contextlib.redirect_stdout(output):
            code = mac_budget_check.main(list(args))
        return code, output.getvalue()

    def test_exact_budget_and_repeat(self):
        pass_log = self.log("pass.log", arcade())
        miss_log = self.log("miss.log", arcade(25.001))
        code, output = self.check("--arcade", pass_log, "--arcade", miss_log)
        self.assertEqual(code, 1)
        self.assertIn("PASS pass.log", output)
        self.assertIn("MISS miss.log", output)
        self.assertIn("25.001", output)
        self.assertIn("OMITTED hush", output)

    def test_incomplete_or_failed_arcade(self):
        for rows in [arcade()[:-1], arcade() + [arcade()[1]], arcade()[:2] + arcade()[3:]]:
            with self.subTest(rows=rows):
                path = self.log("incomplete.log", rows)
                self.assertEqual(self.check("--arcade", path)[0], 2)
        failed = arcade()[:-1] + [("ARCADE_PACING_RESULT", {"runs": 1, "failures": ["defeat"]})]
        self.assertIn("defeat", self.check("--arcade", self.log("failed.log", failed))[1])

    def test_short_or_cold_arcade_is_incomplete(self):
        rows = arcade()
        rows[1][1]["frames"] = 958
        self.assertEqual(self.check("--arcade", self.log("short.log", rows))[0], 2)
        rows = arcade()
        rows[0][1]["render_history_every_ticks"] = 0
        self.assertEqual(self.check("--arcade", self.log("cold.log", rows))[0], 2)

    def test_arcade_requires_foreground_setup_and_both_windows(self):
        rows = arcade()
        del rows[0][1]["focus_confirmed"]
        self.assertIn("confirm foreground focus", self.check("--arcade", self.log("legacy.log", rows))[1])
        rows[0][1]["focus_confirmed"] = True
        rows[1][1]["unfocused_frames"] = 1
        code, output = self.check("--arcade", self.log("lost-focus.log", rows))
        self.assertEqual(code, 2)
        self.assertIn("Crown contains unfocused frame intervals", output)
        rows[1][1]["unfocused_frames"] = 0
        del rows[2][1]["unfocused_frames"]
        self.assertEqual(self.check("--arcade", self.log("missing-focus.log", rows))[0], 2)

    def test_atlas_frames_and_limits(self):
        rows = [
            ("CAMPAIGN_PROFILE", SETUP),
            ("CAMPAIGN_PROFILE", {"scenario": "atlas_pan", "frames": 240, "p99_ms": 50, "max_ms": 100}),
            ("CAMPAIGN_PROFILE", {"scenario": "atlas_zoom", "frames": 240, "p99_ms": 50}),
        ]
        self.assertEqual(self.check("--campaign", self.log("atlas.log", rows))[0], 0)
        rows[1][1]["max_ms"] = 100.01
        self.assertEqual(self.check("--campaign", self.log("atlas.log", rows))[0], 1)

    def test_long_checkpoint_budget(self):
        rows = checkpoints()
        self.assertEqual(self.check("--checkpoint", self.log("saves.log", rows))[0], 0)
        rows[5][1]["scheduled"][4]["frame_ms"] = 33.331
        status, output = self.check("--checkpoint", self.log("saves.log", rows))
        self.assertEqual(status, 1)
        self.assertIn("33.331 / 33.33 ms", output)

    def test_long_checkpoint_requires_matched_complete_successful_workload(self):
        rows = checkpoints()
        self.assertEqual(self.check("--checkpoint", self.log("saves.log", rows[:1] + rows[4:]))[0], 2)
        event = rows[5][1]["scheduled"][0]
        for field, value in [("frame", 60), ("saved", False), ("write_ms", 0), ("frame_ms", 0)]:
            with self.subTest(field=field):
                original = event[field]
                event[field] = value
                self.assertEqual(self.check("--checkpoint", self.log("saves.log", rows))[0], 2)
                event[field] = original
        rows[6][1]["surface_cells"] = 9999
        self.assertEqual(self.check("--checkpoint", self.log("saves.log", rows))[0], 2)

    def test_long_checkpoint_includes_frames_after_background_dispatch(self):
        rows = checkpoints()
        trace = rows[5][1]
        trace["write_mode"] = "background"
        for event in trace["scheduled"]:
            event.update(publication_frame=event["frame"] + 1, last_active_frame=event["frame"] + 2,
                         publication_frame_ms=20, active_frame_max_ms=33.33)
        self.assertEqual(self.check("--checkpoint", self.log("saves.log", rows))[0], 0)
        trace["scheduled"][2]["active_frame_max_ms"] = 38.5
        self.assertEqual(self.check("--checkpoint", self.log("saves.log", rows))[0], 1)
        trace["write_mode"] = "backgrond"
        self.assertEqual(self.check("--checkpoint", self.log("saves.log", rows))[0], 2)
        del trace["write_mode"]
        self.assertEqual(self.check("--checkpoint", self.log("saves.log", rows))[0], 2)
        trace["write_mode"] = "background"
        trace["scheduled"][2]["active_frame_max_ms"] = 18
        self.assertEqual(self.check("--checkpoint", self.log("saves.log", rows))[0], 2)
        del trace["scheduled"][2]["publication_frame"]
        self.assertEqual(self.check("--checkpoint", self.log("saves.log", rows))[0], 2)

    def test_long_checkpoint_requires_matching_exploration_changes(self):
        rows = checkpoints()
        rows[6][1]["revealed_between_writes"] = True
        self.assertEqual(self.check("--checkpoint", self.log("saves.log", rows))[0], 2)
        rows[3][1]["revealed_between_writes"] = True
        self.assertEqual(self.check("--checkpoint", self.log("saves.log", rows))[0], 0)

    def test_hush_cold_route_is_outside_warm_budget(self):
        rows = hush()
        trips = rows[0][1]["transfers"]
        code, output = self.check("--hush", self.log("hush.log", rows))
        self.assertEqual(code, 0)
        self.assertIn("(22 samples): 256 / 256 MiB", output)
        trips[3]["rendered_ms"] = 2500.01
        self.assertEqual(self.check("--hush", self.log("hush.log", rows))[0], 1)
        trips.pop()
        self.assertEqual(self.check("--hush", self.log("hush.log", rows))[0], 2)

    def test_hush_requires_every_rendered_duration_and_rss_sample(self):
        for field, index in [("rendered_ms", 1), ("process_rss_mib", 17)]:
            for value in [None, 0, -1, float("nan"), float("inf")]:
                with self.subTest(field=field, value=value):
                    rows = hush()
                    trip = rows[0][1]["transfers"][index]
                    if value is None:
                        trip.pop(field)
                    else:
                        trip[field] = value
                    code, output = self.check("--hush", self.log("missing-sample.log", rows))
                    self.assertEqual(code, 2)
                    self.assertIn(field, output)

    def test_hush_rss_peak_must_match_samples(self):
        rows = hush()
        profile = rows[0][1]
        profile["transfers"][17]["process_rss_mib"] = 256.1
        code, output = self.check("--hush", self.log("rss.log", rows))
        self.assertEqual(code, 2)
        self.assertIn("peak_sampled_rss_mib does not match", output)
        profile["peak_sampled_rss_mib"] = 256.1
        code, output = self.check("--hush", self.log("rss.log", rows))
        self.assertEqual(code, 1)
        self.assertIn("(22 samples): 256.1 / 256 MiB", output)

    def test_hush_world_counts_must_be_complete_and_consistent(self):
        rows = hush()
        profile = rows[0][1]
        peak_field = "peak_sampled_retained_worlds"
        for value, expected in [(0, 2), (1.5, 2), (1, 0), (2, 0), (3, 1)]:
            with self.subTest(staged=value):
                profile[peak_field] = value
                self.assertEqual(self.check("--hush", self.log("worlds.log", rows))[0], expected)
        profile[peak_field] = 1
        trip = profile["transfers"][17]
        for value in (0, 1.5, 2):
            with self.subTest(settled=value):
                trip["resident_worlds"] = value
                self.assertEqual(self.check("--hush", self.log("worlds.log", rows))[0], 2)
        profile[peak_field] = 2
        code, output = self.check("--hush", self.log("worlds.log", rows))
        self.assertEqual(code, 1)
        self.assertIn("Hush settled worlds: 2 / 1", output)

    def test_invalid_engine_output_and_json(self):
        path = self.root / "broken.log"
        for text in ["ARCADE_PROFILE {", "SCRIPT ERROR: failed"]:
            with self.subTest(text=text):
                path.write_text(text, encoding="utf-8")
                self.assertEqual(self.check("--arcade", str(path))[0], 2)


if __name__ == "__main__":
    unittest.main()

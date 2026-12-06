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


def install_review_assets():
    """Install the author's files for this local game build."""
    source = ROOT / "build/asset-review/input"
    groups = {
        "models/bridge": (
            "assets/scenery/footbridge/local",
            ["EA03_Prop_Pier_03b.glb", "EA02_LPNP-Slavika_Colorsheet_v1.png", "LICENSE.txt"],
        ),
        "audio/s3-vd-sounds": (
            "assets/audio/local-combat",
            ["swing_light_01.wav", "shield_block_iron_01.wav", "LICENSE.txt"],
        ),
    }
    installed = []
    for folder, (target, files) in groups.items():
        origin = source / folder
        missing = [name for name in files if not (origin / name).is_file()]
        if missing:
            print(f"Skipped {target}. Missing {', '.join(missing)} in {origin}.")
            continue
        destination = ROOT / target
        destination.mkdir(parents=True, exist_ok=True)
        for name in files:
            shutil.copyfile(origin / name, destination / name)
        installed.append(target)
    if not installed:
        raise SystemExit("No complete local review packs found. See ASSET_SCALE_REVIEW.md.")
    print(f"Importing {', '.join(installed)}.", flush=True)
    return subprocess.call(
        [godot_binary(), "--path", str(ROOT), "--headless", "--editor", "--import"], cwd=ROOT,
    )


def main():
    args = sys.argv[1:]
    mode = args.pop(0) if args else "play"
    if mode == "install-review-assets":
        return install_review_assets()
    suite_timeouts = {
        "test": 60,
        "scene-test": 60,
        "arcade-test": 60,
        "hydrology-test": 60,
        "river-map-test": 60,
        "world-atlas-test": 60,
        "crossing-test": 60,
        "presentation-test": 60,
        "combat-test": 180,
        "death-gold-test": 90,
        "combat-feedback-test": 120,
        "overland-audio-test": 90,
        "combat-hud-test": 60,
        "demo-profile": 90,
        "campaign-profile": 180,
        "campaign-save-test": 60,
        "progression-test": 60,
        "progression-integration-test": 60,
        "campaign-enemy-test": 90,
        "night-ledger-test": 60,
        "district-encounters-test": 60,
        "overland-encounters-test": 90,
        "campaign-path-test": 90,
        "campaign-npc-path-test": 90,
        "campaign-enemy-path-test": 90,
        "campaign-enemy-behavior-test": 90,
        "enemy-roster-test": 90,
        "settlement-guards-test": 120,
        "campaign-npc-test": 90,
        "campaign-terrain-test": 60,
        "river-valley-test": 60,
        "scenic-dressing-test": 60,
        "countryside-clutter-test": 60,
        "coastal-campaign-test": 90,
        "campaign-integration-test": 90,
        "campaign-district-test": 90,
        "primary-campaign-test": 180,
        "continuous-district-test": 120,
        "seeded-district-test": 180,
        "hush-rescue-test": 240,
        "hush-profile": 240,
        "campaign-route-test": 60,
        "campaign-route-release-test": 90,
        "valley-expansion-test": 90,
        "split-crown-test": 120,
        "abandoned-mine-test": 120,
        "campaign-supplies-test": 60,
        "loot-test": 60,
        "festival-test": 60,
        "bell-warden-test": 120,
        "fort-relief-test": 60,
        "fort-relief-interaction-test": 90,
        "campaign-finale-test": 60,
        "court-breach-test": 60,
        "court-breach-interaction-test": 90,
        "finale-interaction-test": 90,
        "road-story-test": 420,
        "campaign-assets-test": 90,
    }
    commands = {
        "play": [],
        "asset-review": ["--resolution", "1280x720", "--script", "res://tools/asset_review.gd"],
        "editor": ["--editor"],
        "import": ["--headless", "--editor", "--import"],
        "test": ["--headless", "--script", "res://tests/run_suite.gd"],
        "scene-test": ["--headless", "--script", "res://tests/scene_suite.gd", "--", "--qa-local"],
        "arcade-test": ["--headless", "--fixed-fps", "60", "--script", "res://tests/arcade_suite.gd", "--", "--qa-local"],
        "hydrology-test": ["--headless", "--script", "res://tests/hydrology_suite.gd"],
        "river-map-test": ["--headless", "--script", "res://tests/river_map_suite.gd"],
        "world-atlas-test": ["--headless", "--script", "res://tests/world_atlas_suite.gd", "--", "--qa-local"],
        "crossing-test": ["--headless", "--fixed-fps", "60", "--script", "res://tests/crossing_suite.gd", "--", "--qa-local"],
        "presentation-test": ["--headless", "--script", "res://tests/presentation_suite.gd", "--", "--qa-local"],
        "combat-test": ["--headless", "--fixed-fps", "60", "--script", "res://tests/combat_suite.gd", "--", "--qa-local"],
        "death-gold-test": ["--headless", "--fixed-fps", "60", "--script", "res://tests/death_gold_suite.gd", "--", "--qa-local"],
        "combat-feedback-test": ["--headless", "--script", "res://tests/combat_feedback_suite.gd", "--", "--qa-local"],
        "overland-audio-test": ["--headless", "--script", "res://tests/overland_audio_suite.gd", "--", "--qa-local"],
        "combat-hud-test": ["--headless", "--script", "res://tests/combat_hud_suite.gd"],
        "campaign-save-test": ["--headless", "--script", "res://tests/campaign_save_suite.gd"],
        "progression-test": ["--headless", "--script", "res://tests/progression_suite.gd"],
        "progression-integration-test": ["--headless", "--script", "res://tests/progression_integration_suite.gd"],
        "campaign-enemy-test": ["--headless", "--fixed-fps", "60", "--script", "res://tests/campaign_enemy_suite.gd"],
        "night-ledger-test": ["--headless", "--script", "res://tests/night_encounter_ledger_suite.gd"],
        "district-encounters-test": ["--headless", "--fixed-fps", "60", "--script", "res://tests/district_encounters_suite.gd", "--", "--qa-local"],
        "overland-encounters-test": ["--headless", "--fixed-fps", "60", "--script", "res://tests/overland_encounters_suite.gd"],
        "campaign-path-test": ["--headless", "--fixed-fps", "60", "--script", "res://tests/campaign_pathfinder_suite.gd"],
        "campaign-npc-path-test": ["--headless", "--fixed-fps", "60", "--script", "res://tests/campaign_npc_path_suite.gd"],
        "campaign-enemy-path-test": ["--headless", "--fixed-fps", "60", "--script", "res://tests/campaign_enemy_path_suite.gd"],
        "campaign-enemy-behavior-test": ["--headless", "--fixed-fps", "60", "--script", "res://tests/campaign_enemy_behavior_suite.gd"],
        "enemy-roster-test": ["--headless", "--fixed-fps", "60", "--script", "res://tests/enemy_roster_suite.gd"],
        "enemy-roster-preview": ["--resolution", "1280x720", "--script", "res://tools/enemy_roster_preview.gd", "--"],
        "settlement-guards-test": ["--headless", "--fixed-fps", "60", "--script", "res://tests/settlement_guards_suite.gd", "--", "--qa-local"],
        "campaign-npc-test": ["--headless", "--fixed-fps", "60", "--script", "res://tests/campaign_npc_suite.gd"],
        "campaign-terrain-test": ["--headless", "--script", "res://tests/campaign_terrain_suite.gd"],
        "river-valley-test": ["--headless", "--script", "res://tests/river_valley_suite.gd"],
        "scenic-dressing-test": ["--headless", "--script", "res://tests/scenic_dressing_suite.gd"],
        "countryside-clutter-test": ["--headless", "--script", "res://tests/countryside_clutter_suite.gd"],
        "coastal-campaign-test": ["--headless", "--fixed-fps", "60", "--script", "res://tests/coastal_campaign_suite.gd", "--", "--qa-local"],
        "campaign-integration-test": ["--headless", "--fixed-fps", "60", "--script", "res://tests/campaign_integration_suite.gd", "--", "--qa-local"],
        "campaign-district-test": ["--headless", "--fixed-fps", "60", "--script", "res://tests/campaign_district_suite.gd", "--", "--qa-local"],
        "continuous-district-test": ["--headless", "--fixed-fps", "60", "--script", "res://tests/continuous_district_suite.gd", "--", "--qa-local"],
        "seeded-district-test": ["--headless", "--fixed-fps", "60", "--script", "res://tests/seeded_district_suite.gd", "--", "--qa-local"],
        "primary-campaign-test": ["--headless", "--fixed-fps", "60", "--script", "res://tests/primary_campaign_suite.gd", "--", "--qa-local"],
        "hush-rescue-test": ["--headless", "--fixed-fps", "60", "--script", "res://tests/hush_rescue_suite.gd", "--", "--qa-local"],
        "campaign-route-test": ["--headless", "--script", "res://tests/campaign_route_suite.gd"],
        "campaign-route-release-test": ["--headless", "--script", "res://tests/campaign_route_suite.gd", "--", "--release-seeds"],
        "valley-expansion-test": ["--headless", "--fixed-fps", "60", "--script", "res://tests/valley_expansion_suite.gd", "--", "--qa-local"],
        "split-crown-test": ["--headless", "--fixed-fps", "60", "--script", "res://tests/split_crown_suite.gd", "--", "--qa-local"],
        "abandoned-mine-test": ["--headless", "--fixed-fps", "60", "--script", "res://tests/abandoned_mine_suite.gd", "--", "--qa-local"],
        "campaign-supplies-test": ["--headless", "--fixed-fps", "60", "--script", "res://tests/campaign_supplies_suite.gd", "--", "--qa-local"],
        "loot-test": ["--headless", "--script", "res://tests/loot_suite.gd"],
        "festival-test": ["--headless", "--script", "res://tests/festival_emergency_suite.gd"],
        "bell-warden-test": ["--headless", "--fixed-fps", "60", "--script", "res://tests/bell_warden_suite.gd", "--", "--qa-local"],
        "fort-relief-test": ["--headless", "--script", "res://tests/fort_relief_suite.gd"],
        "fort-relief-interaction-test": ["--headless", "--fixed-fps", "60", "--script", "res://tests/fort_relief_interaction_suite.gd", "--", "--qa-local"],
        "campaign-finale-test": ["--headless", "--script", "res://tests/campaign_finale_suite.gd"],
        "court-breach-test": ["--headless", "--script", "res://tests/court_breach_suite.gd"],
        "court-breach-interaction-test": ["--headless", "--fixed-fps", "60", "--script", "res://tests/court_breach_interaction_suite.gd", "--", "--qa-local"],
        "finale-interaction-test": ["--headless", "--fixed-fps", "60", "--script", "res://tests/finale_interaction_suite.gd", "--", "--qa-local"],
        "road-story-test": ["--headless", "--fixed-fps", "60", "--script", "res://tests/road_story_suite.gd", "--", "--qa-local"],
        "hush-profile": ["--resolution", "1280x720", "--script", "res://tests/hush_rescue_suite.gd", "--", "--qa-local", "--hush-profile"],
        "campaign-assets-test": ["--headless", "--fixed-fps", "60", "--script", "res://tests/campaign_assets_suite.gd", "--", "--qa-local"],
        "demo-profile": ["--resolution", "1280x720", "--script", "res://tools/demo_profile.gd", "--", "--qa-local"],
        "campaign-profile": ["--resolution", "1280x720", "--script", "res://tools/campaign_profile.gd"],
        "mac-release": ["--headless", "--export-release", "macOS", "build/Embervale 2.zip"],
        "export": ["--headless", "--export-debug", "Android", "build/Embervale2-demo.apk"],
        "release": ["--headless", "--export-release", "Android", "build/Embervale2-demo-release.apk"],
        "qa": ["--headless", "--export-debug", "Android QA", "build/Embervale2-qa.apk"],
    }
    if mode not in commands:
        raise SystemExit(f"Choose from {', '.join(commands)}.")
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
    if mode == "mac-release" and not (ROOT / "build/tooling/macos.zip").is_file():
        raise SystemExit("Place the matching Godot macos.zip export template in build/tooling/.")
    if mode in suite_timeouts or mode in ("export", "release", "qa", "mac-release"):
        log = ROOT / "build" / (mode + ".log")
        timeout = suite_timeouts.get(mode, 180)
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
        print(result.stdout if mode in suite_timeouts else f"Export complete. Build log: {log}")
        return 0
    return subprocess.call(command, cwd=ROOT)


if __name__ == "__main__":
    raise SystemExit(main())

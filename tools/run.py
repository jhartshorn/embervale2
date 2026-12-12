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


def script_check(script, *, timeout=60, fixed_fps=False, headless=True, args=()):
    command = ["--headless"] if headless else ["--resolution", "1280x720"]
    if fixed_fps:
        command.extend(["--fixed-fps", "60"])
    command.extend(["--script", f"res://{script}.gd"])
    if args:
        command.extend(["--", *args])
    return command, timeout


def run_checked(mode, command, environment, timeout, *, show_success=True):
    log = ROOT / "build" / (mode + ".log")
    try:
        result = subprocess.run(
            command, cwd=ROOT, env=environment, stdout=subprocess.PIPE,
            stderr=subprocess.STDOUT, text=True, timeout=timeout,
        )
    except subprocess.TimeoutExpired as error:
        output = error.stdout.decode(errors="replace") if isinstance(error.stdout, bytes) else (error.stdout or "")
        log.write_text(output)
        print(output)
        print(f"Godot check exceeded its {timeout}-second timeout.")
        return 1
    log.write_text(result.stdout)
    if result.returncode or "ERROR:" in result.stdout or "SCRIPT ERROR" in result.stdout:
        print(result.stdout)
        return result.returncode or 1
    print(result.stdout if show_success else f"Complete. Build log: {log}")
    return 0


def run_suites(suites, checks, base_command, environment):
    failed = []
    for mode in suites:
        print(f"Running {mode}", flush=True)
        command, timeout = checks[mode]
        if run_checked(mode, [*base_command, *command], environment, timeout, show_success=False):
            failed.append(mode)
    print(f"{len(suites) - len(failed)}/{len(suites)} headless suites passed.")
    if failed:
        print(f"Failed suites: {', '.join(failed)}")
    return int(bool(failed))


def main():
    args = sys.argv[1:]
    mode = args.pop(0) if args else "play"
    if mode == "install-review-assets":
        return install_review_assets()
    if mode == "mac-budget-check":
        from mac_budget_check import main as budget_check

        return budget_check(args)
    checks = {
        "test": script_check("tests/run_suite"),
        "scene-test": script_check("tests/scene_suite", args=("--qa-local",)),
        "input-glyphs-test": script_check("tests/input_glyphs_suite"),
        "music-test": script_check("tests/music_suite", fixed_fps=True, args=("--qa-local",)),
        "story-threat-test": script_check("tests/story_threat_suite", fixed_fps=True, args=("--qa-local",)),
        "pause-audio-test": script_check("tests/pause_audio_suite", fixed_fps=True, args=("--qa-local",)),
        "settings-test": script_check("tests/settings_suite", args=("--qa-local",)),
        "arcade-test": script_check("tests/arcade_suite", fixed_fps=True, args=("--qa-local",)),
        "arcade-field-events-test": script_check("tests/arcade_field_events_suite"),
        "arcade-encounters-test": script_check("tests/arcade_encounters_suite"),
        "arcade-progression-test": script_check("tests/arcade_progression_suite"),
        "arcade-wayfinder-test": script_check("tests/arcade_wayfinder_suite"),
        "arcade-rewards-test": script_check("tests/arcade_rewards_suite"),
        "arcade-replay-test": script_check("tests/arcade_replay_suite", fixed_fps=True),
        "arcade-options-test": script_check("tests/arcade_options_suite", fixed_fps=True),
        "arcade-pacing-test": script_check("tests/arcade_pacing_suite", timeout=180),
        "arcade-profile": script_check(
            "tests/arcade_pacing_suite", timeout=480 if "--render-history" in args else 180,
            headless=False, args=("--arcade-profile",),
        ),
        "arcade-startup-test": script_check("tests/arcade_pacing_suite", args=("--arcade-startup-check",)),
        "arcade-startup-profile": script_check("tests/arcade_pacing_suite", timeout=150, headless=False, args=("--arcade-startup-profile",)),
        "hydrology-test": script_check("tests/hydrology_suite"),
        "river-map-test": script_check("tests/river_map_suite"),
        "world-atlas-test": script_check("tests/world_atlas_suite", args=("--qa-local",)),
        "crossing-test": script_check("tests/crossing_suite", fixed_fps=True, args=("--qa-local",)),
        "presentation-test": script_check("tests/presentation_suite", args=("--qa-local",)),
        "combat-test": script_check("tests/combat_suite", timeout=180, fixed_fps=True, args=("--qa-local",)),
        "death-gold-test": script_check("tests/death_gold_suite", timeout=90, fixed_fps=True, args=("--qa-local",)),
        "combat-feedback-test": script_check("tests/combat_feedback_suite", timeout=120, args=("--qa-local",)),
        "overland-audio-test": script_check("tests/overland_audio_suite", timeout=90, args=("--qa-local",)),
        "field-guide-test": script_check("tests/field_guide_suite"),
        "combat-hud-test": script_check("tests/combat_hud_suite"),
        "campaign-save-test": script_check("tests/campaign_save_suite"),
        "campaign-periodic-save-test": script_check("tests/campaign_periodic_save_suite", fixed_fps=True),
        "progression-test": script_check("tests/progression_suite"),
        "progression-integration-test": script_check("tests/progression_integration_suite"),
        "campaign-enemy-test": script_check("tests/campaign_enemy_suite", timeout=90, fixed_fps=True),
        "night-ledger-test": script_check("tests/night_encounter_ledger_suite"),
        "district-encounters-test": script_check("tests/district_encounters_suite", fixed_fps=True, args=("--qa-local",)),
        "overland-encounters-test": script_check("tests/overland_encounters_suite", timeout=90, fixed_fps=True),
        "travel-encounters-test": script_check("tests/travel_encounters_suite", timeout=240, fixed_fps=True, args=("--qa-local",)),
        "campaign-path-test": script_check("tests/campaign_pathfinder_suite", timeout=90, fixed_fps=True),
        "campaign-npc-path-test": script_check("tests/campaign_npc_path_suite", timeout=90, fixed_fps=True),
        "campaign-enemy-path-test": script_check("tests/campaign_enemy_path_suite", timeout=90, fixed_fps=True),
        "campaign-enemy-behavior-test": script_check("tests/campaign_enemy_behavior_suite", timeout=90, fixed_fps=True),
        "enemy-roster-test": script_check("tests/enemy_roster_suite", timeout=90, fixed_fps=True),
        "settlement-guards-test": script_check("tests/settlement_guards_suite", timeout=120, fixed_fps=True, args=("--qa-local",)),
        "campaign-npc-test": script_check("tests/campaign_npc_suite", timeout=90, fixed_fps=True),
        "campaign-terrain-test": script_check("tests/campaign_terrain_suite"),
        "river-valley-test": script_check("tests/river_valley_suite"),
        "scenic-dressing-test": script_check("tests/scenic_dressing_suite"),
        "countryside-clutter-test": script_check("tests/countryside_clutter_suite"),
        "coastal-campaign-test": script_check("tests/coastal_campaign_suite", timeout=90, fixed_fps=True, args=("--qa-local",)),
        "campaign-integration-test": script_check("tests/campaign_integration_suite", timeout=90, fixed_fps=True, args=("--qa-local",)),
        "campaign-district-test": script_check("tests/campaign_district_suite", timeout=90, fixed_fps=True, args=("--qa-local",)),
        "continuous-district-test": script_check("tests/continuous_district_suite", timeout=120, fixed_fps=True, args=("--qa-local",)),
        "seeded-district-test": script_check("tests/seeded_district_suite", timeout=180, fixed_fps=True, args=("--qa-local",)),
        "primary-campaign-test": script_check("tests/primary_campaign_suite", timeout=180, fixed_fps=True, args=("--qa-local",)),
        "authored-travel-test": script_check("tests/authored_travel_suite", timeout=240, fixed_fps=True, args=("--qa-local",)),
        "authored-camp-test": script_check("tests/authored_camp_suite", fixed_fps=True, args=("--qa-local",)),
        "keeper-homeward-test": script_check("tests/keeper_homeward_suite", timeout=360, fixed_fps=True, args=("--qa-local",)),
        "mire-sluice-test": script_check("tests/mire_sluice_suite", timeout=360, fixed_fps=True, args=("--qa-local",)),
        "keeper-training-test": script_check("tests/keeper_training_suite", timeout=360, fixed_fps=True, args=("--qa-local",)),
        "keeper-roads-test": script_check("tests/keeper_roads_suite", timeout=360, fixed_fps=True, args=("--qa-local",)),
        "keeper-depths-test": script_check("tests/keeper_depths_suite", timeout=360, fixed_fps=True, args=("--qa-local",)),
        "two-doors-test": script_check("tests/two_doors_suite", timeout=360, fixed_fps=True, args=("--qa-local",)),
        "keeper-epilogue-test": script_check("tests/keeper_epilogue_suite", timeout=360, fixed_fps=True, args=("--qa-local",)),
        "authored-patrol-ledger-test": script_check("tests/authored_patrol_ledger_suite"),
        "authored-almanac-test": script_check("tests/authored_almanac_suite"),
        "authored-fleet-test": script_check("tests/authored_fishing_fleet_suite"),
        "authored-harbour-test": script_check("tests/authored_harbour_suite", timeout=120, fixed_fps=True, args=("--qa-local",)),
        "authored-routines-test": script_check("tests/authored_routines_suite", timeout=120, fixed_fps=True),
        "authored-wildlife-test": script_check("tests/authored_wildlife_suite"),
        "authored-living-test": script_check("tests/authored_living_suite", timeout=180, fixed_fps=True),
        "authored-harbour-profile": script_check("tools/authored_harbour_profile", timeout=90, headless=False, args=("--qa-local",)),
        "authored-living-profile": script_check("tools/authored_living_profile", timeout=180, headless=False),
        "authored-exploration-test": script_check("tests/authored_exploration_suite"),
        "authored-arrivals-test": script_check("tests/authored_arrivals_suite", timeout=180, fixed_fps=True, args=("--qa-local",)),
        "authored-fast-travel-test": script_check("tests/authored_fast_travel_suite", timeout=120, fixed_fps=True, args=("--qa-local",)),
        "authored-cartography-test": script_check("tests/authored_cartography_suite"),
        "dungeon-layout-test": script_check("tests/dungeon_layout_suite", timeout=120, fixed_fps=True, args=("--qa-local",)),
        "dungeon-ambience-test": script_check("tests/authored_ambience_suite"),
        "dungeon-review": script_check("tools/dungeon_review", timeout=180, fixed_fps=True, headless=False),
        "menu-journey-test": script_check("tests/menu_journey_suite", timeout=150, fixed_fps=True, args=("--qa-local",)),
        "handheld-ui-test": script_check("tests/handheld_ui_suite", timeout=90, fixed_fps=True, args=("--qa-local",)),
        "authored-campaign-test": script_check("tests/authored_campaign_suite", timeout=180, fixed_fps=True, args=("--qa-local",)),
        "authored-trade-test": script_check("tests/authored_trade_suite", timeout=150, fixed_fps=True, args=("--qa-local",)),
        "authored-yards-test": script_check("tests/authored_yard_paths_suite", timeout=150, fixed_fps=True, args=("--qa-local",)),
        "hush-rescue-test": script_check("tests/hush_rescue_suite", timeout=720, fixed_fps=True, args=("--qa-local",)),
        "campaign-route-test": script_check("tests/campaign_route_suite"),
        "campaign-route-release-test": script_check("tests/campaign_route_suite", timeout=90, args=("--release-seeds",)),
        "valley-expansion-test": script_check("tests/valley_expansion_suite", timeout=240, fixed_fps=True, args=("--qa-local",)),
        "split-crown-test": script_check("tests/split_crown_suite", timeout=120, fixed_fps=True, args=("--qa-local",)),
        "abandoned-mine-test": script_check("tests/abandoned_mine_suite", timeout=120, fixed_fps=True, args=("--qa-local",)),
        "campaign-supplies-test": script_check("tests/campaign_supplies_suite", fixed_fps=True, args=("--qa-local",)),
        "loot-test": script_check("tests/loot_suite"),
        "festival-test": script_check("tests/festival_emergency_suite"),
        "market-rescue-interaction-test": script_check("tests/market_rescue_interaction_suite", timeout=180, fixed_fps=True, args=("--qa-local",)),
        "bell-warden-test": script_check("tests/bell_warden_suite", timeout=120, fixed_fps=True, args=("--qa-local",)),
        "fort-relief-test": script_check("tests/fort_relief_suite"),
        "fort-relief-interaction-test": script_check("tests/fort_relief_interaction_suite", timeout=90, fixed_fps=True, args=("--qa-local",)),
        "thornrest-site-test": script_check("tests/thornrest_site_suite"),
        "listener-test": script_check("tests/listener_suite"),
        "campaign-finale-test": script_check("tests/campaign_finale_suite"),
        "court-breach-test": script_check("tests/court_breach_suite"),
        "court-breach-interaction-test": script_check("tests/court_breach_interaction_suite", timeout=90, fixed_fps=True, args=("--qa-local",)),
        "finale-interaction-test": script_check("tests/finale_interaction_suite", timeout=90, fixed_fps=True, args=("--qa-local",)),
        "dawn-trails-test": script_check("tests/dawn_trails_suite", timeout=240, fixed_fps=True, args=("--qa-local",)),
        "road-story-test": script_check("tests/road_story_suite", timeout=720, fixed_fps=True, args=("--qa-local",)),
        "dawnfire-endings-test": script_check("tests/dawnfire_endings_suite", timeout=960, fixed_fps=True, args=("--qa-local",)),
        "hush-profile": script_check("tests/hush_rescue_suite", timeout=420, headless=False, args=("--qa-local", "--hush-profile")),
        "dawnfire-profile": script_check("tools/dawnfire_profile", timeout=300, headless=False, args=("--qa-local",)),
        "campaign-assets-test": script_check("tests/campaign_assets_suite", timeout=90, fixed_fps=True, args=("--qa-local",)),
        "demo-profile": script_check("tools/demo_profile", timeout=90, headless=False, args=("--qa-local",)),
        "campaign-profile": script_check("tools/campaign_profile", timeout=180, headless=False),
    }
    commands = {
        "play": [],
        "asset-review": ["--resolution", "1280x720", "--script", "res://tools/asset_review.gd"],
        "editor": ["--editor"],
        "import": ["--headless", "--editor", "--import"],
        "enemy-roster-preview": ["--resolution", "1280x720", "--script", "res://tools/enemy_roster_preview.gd", "--"],
        "mac-release": ["--headless", "--export-release", "macOS", "build/Embervale 2.zip"],
        "export": ["--headless", "--export-debug", "Android", "build/Embervale2-demo.apk"],
        "release": ["--headless", "--export-release", "Android", "build/Embervale2-demo-release.apk"],
        "qa": ["--headless", "--export-debug", "Android QA", "build/Embervale2-qa.apk"],
    }
    if mode not in commands and mode not in checks and mode != "test-all":
        raise SystemExit(f"Choose from {', '.join([*commands, *checks, 'test-all', 'mac-budget-check'])}.")
    suites = []
    if mode == "test-all":
        headless_suites = [name for name, (command, _) in checks.items() if "--headless" in command]
        suites = list(dict.fromkeys(args)) if args else headless_suites
        unknown = [name for name in suites if name not in headless_suites]
        if unknown:
            raise SystemExit(f"Unknown headless suites: {', '.join(unknown)}.")
    (ROOT / "build").mkdir(exist_ok=True)
    (ROOT / "build/.gdignore").touch()
    base_command = [godot_binary(), "--path", str(ROOT)]
    environment = os.environ.copy()
    if mode == "test-all":
        return run_suites(suites, checks, base_command, environment)
    if mode in checks:
        command, timeout = checks[mode]
        return run_checked(mode, [*base_command, *command, *args], environment, timeout)
    command = [*base_command, *commands[mode], *args]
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
    if mode in ("export", "release", "qa", "mac-release"):
        return run_checked(mode, command, environment, 180, show_success=False)
    return subprocess.call(command, cwd=ROOT)


if __name__ == "__main__":
    raise SystemExit(main())

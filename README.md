# Embervale 2

An Android-first, real-time, overhead-perspective RPG demo built with **Godot 4.7.2**. One seeded River March district contains the receipt investigation, a scheduled grain wagon, three crossings, eight speaking roles, and the Sunken Fane. Fighter and Mage share the surveyor's lantern and can reach both case resolutions.

This is a playable **demo candidate**. The art combines original procedural scenery with licensed low-poly character and environment assets. Physical Retroid Pocket 5 / AYN Thor validation and unfamiliar-player pacing tests remain open; see [BUILD_STATUS.md](BUILD_STATUS.md).

## Play on Android

The last validated Android build is `build/Embervale2-demo-release.apk` (ARM64, Android 7/API 24 or later). The 0.1.7–0.1.9 grass, road and settlement updates are for the Mac test and have not yet been included in that APK. Copy it to the console and install it, or select an authorised device explicitly:

```sh
adb -s DEVICE_SERIAL install -r build/Embervale2-demo-release.apk
```

The package is `org.embervale.sequel`. The release-mode candidate is signed with this workspace's **development certificate**. Keep that ignored keystore to install updates over this build. A store release requires a protected distribution key. No network permission, account, or companion server is required.

Start with `00000000` for the flooded span or `00000001` for the guarded span. Any eight ASCII hexadecimal digits are accepted. Choose your calling before beginning. New journeys have separate save slots.

Speak to the carter in the inn yard. She has a receipt from three days ago and a second load waiting to cross the river. Open the journal to review main and discovered side quests, select one to track, and request hints. The HUD shows its current objective; the minimap and map mark its destination once that location is known. The main case still offers separate hints for the grain and investigation. You can carry the sacks over the southern footbridge, repair the damaged span in seed zero, or negotiate with the hold officer. When the grain is delivered and you have settled the case, tell the innkeeper what happened.

## Controls

Actions use physical face-button positions. In Settings, choose the ABXY layout whose printed lower button matches your console. Firmware mapping still needs verification on the target handhelds.

| Action | Controller default | Keyboard / mouse |
| --- | --- | --- |
| Move / aim | Left / right stick | WASD / arrow keys |
| Interact / confirm | Lower face (A by default) | E / Enter in menus |
| Inventory / back | Right face (B by default) | I / Escape |
| Ready or stow weapon | Left face (X by default) | R |
| Jump | Upper face (Y by default) | Space |
| Sprint / crouch | L3 / R3 | Shift / C |
| Attack / guard | R2 / L2 | Left / right mouse button |
| Heavy attack / ability | R1 / L1 | Q / F |
| Select ability slot | D-pad left / right | 1 / 2 |
| Map / pause | Select / Start | M / Escape |
| Journal | Inventory → Journal | J |
| Menu navigation / tabs | Stick or D-pad / L1 and R1 | Arrows / [ and ] |
| Map pan / zoom / centre | Left stick / R2 and L2 / lower face | Arrows / mouse wheel or = and - / Enter |

Settings include action remapping, ABXY hints, text size and sound volume. Healing draughts are used from Inventory. The inn sells draughts and offers rest; the mill also reinforces armour. Successful delivery lowers the draught price.

Dialogue, inventory, map and pause menus stop game time. Android Home/focus loss also pauses and attempts a safe checkpoint. Checkpoints require solid ground away from combat. After process loss, continue the last completed checkpoint from the title. Two alternating, checksummed copies protect against a partial write; neither is a cloud backup.

## Explore the procedural world

Choose **Explore the wider world** on the title screen, then choose **Begin exploration**. Use **Advanced** to change the calling or seed. The main road connects the Western Hearths, River March, Eastern Holds and Pale Reach. Use the map control for regional directions and the pause menu to save or load. Exploration checkpoints use a separate save directory from demo journeys.

The seeded landscape continues beyond the four heartland regions in every direction. Nearby terrain and scenery load in a nine-chunk window, and a floating origin keeps local movement precise. Settlements use the demo’s town kit and props, with an enterable inn. Each heartland region has a fort linked to the main road. Seeded roadside fences, stone edging and vegetation use the demo’s scenery. Settlements have animated residents who walk, pause, greet travellers and react to nearby enemies, and the wilderness has skeletons that patrol, pursue visible players and search briefly after losing sight. Residents and enemies find bounded routes around obstacles on loaded ground and avoid deep coastal water; enemies continue searching briefly around cover. Ready your weapon and use the demo combat controls; open supplies to use a healing potion. Defeat returns you to the last safe ground. Checkpoints retain enemy damage and deaths as well as world position, including compatibility with earlier exploration saves. Story, quests, rivers and the Hush are future work. Chunk generation currently runs synchronously and scenery is provisional.

## Explore the coastal prototype

From the title, choose **Explore the wider world → Advanced → Explore the coast prototype**. The Advanced menu also lets you set a seed. Follow the road east to the wagon bridge, then follow the river north to the tributary or south to the sea. The map control gives the bridge coordinates. Checkpoints retain the seed and coastal geography.

The 768 m × 768 m region streams in 128 m blocks. Each seed varies the valleys, bends, and shoreline within a fixed layout that includes a confluence, a river mouth, and one wagon crossing. A compact seed plan determines the routes before streaming. A shared terrain surface determines where water meets the land. The wagon patrols the road and the water returns players to solid ground.

## Develop and test on a Mac without a controller

Install Godot **4.7.2 standard**, or set `GODOT_EXE` to its executable. The launcher searches PATH, `build/tooling/Godot.app`, then `/Applications/Godot.app`.

```sh
python3 tools/run.py import
python3 tools/run.py play
python3 tools/run.py editor
python3 tools/run.py test
python3 tools/run.py scene-test
python3 tools/run.py campaign-save-test
python3 tools/run.py campaign-enemy-test
python3 tools/run.py campaign-path-test
python3 tools/run.py campaign-npc-path-test
python3 tools/run.py campaign-enemy-path-test
python3 tools/run.py campaign-enemy-behavior-test
python3 tools/run.py campaign-npc-test
python3 tools/run.py campaign-terrain-test
python3 tools/run.py coastal-campaign-test
python3 tools/run.py campaign-integration-test
python3 tools/run.py campaign-assets-test
python3 tools/run.py hydrology-test
python3 tools/run.py river-map-test
python3 tools/run.py crossing-test
python3 tools/run.py presentation-test
python3 tools/run.py demo-profile
python3 tools/run.py combat-feedback-test
python3 tools/run.py combat-test
```

`test` runs deterministic generation, quest, input and save checks. `hydrology-test` checks the standalone drainage-planning prototype, including downstream flow, tributaries and shared chunk reach data; it does not render rivers in the demo. `coastal-campaign-test` checks the streamed coastal prototype across multiple seeds, including water and terrain seams, collisions, load order, rebasing, and the wagon crossing. `river-map-test` checks the demo river map against its bank geometry and east-bank quest hints. `combat-feedback-test` checks focused combat behaviour; `combat-test` runs both crossing profiles from the title through the inn epilogue using routed controls. `crossing-test` checks bank recovery and player and wagon clearance. `presentation-test` checks weather and Fane cues. `demo-profile` samples native Mac rendering and audio costs. `scene-test` moves the actual player capsule through crossings and the dungeon doorway, exercises character-facing interaction and occlusion and checks physical combat contact. These are targeted fixtures, not an unfamiliar player's complete playthrough. Logs are written to `build/`. Checks fail on Godot script errors even if its process exits zero.

The title’s **Advanced** menu holds character calling, world seed and credits. **Settings** has volume, text size and a control reference. Open **Settings → Advanced** to change the ABXY layout or rebind controls. In the field menu, use L1/R1 or the bracket keys to switch between Inventory, Character, Journal, Evidence and Map. The right stick or Page Up/Page Down scrolls long pages.

In a debug/editor build, **F8** toggles controller emulation with an empty joypad list:

| Controller position | Emulated key |
| --- | --- |
| Left stick | WASD |
| Right stick aim | Arrow keys |
| Lower / right / left / upper face | K / L / J / I |
| L1 / R1 | Q / E |
| L2 / R2 | Z / X |
| L3 / R3 | 1 / 2 |
| Select / Start | 3 / 4 |
| D-pad up / down / left / right | T / G / F / H |

For a local isolated test save directory:

```sh
python3 tools/run.py play -- --qa-local
python3 tools/run.py play -- --qa-local --quick-start --emulate-controller
```

Debug shortcuts and emulation are hidden/disabled in release builds. Ordinary keyboard/mouse controls remain available. QA-local mode uses `qa_saves` and `qa_settings.json`; ordinary Mac saves use `~/Library/Application Support/Godot/app_userdata/Embervale 2/saves`.

## Build and test Android

Install JDK 17, Android command-line tools, platform-tools/ADB, a platform SDK and build-tools. Place Godot's matching `android_debug.apk` and `android_release.apk` export templates in `build/tooling/`. On this Mac, SDK tools are under `/opt/homebrew/share/android-commandlinetools` and JDK 17 under `/opt/homebrew/opt/openjdk@17/libexec/openjdk.jdk/Contents/Home`. Override `ANDROID_SDK_ROOT` and `JAVA_HOME` for another setup.

```sh
python3 tools/run.py import
python3 tools/configure_android.py
python3 tools/run.py export
python3 tools/run.py release
python3 tools/run.py qa
python3 tools/android.py --serial DEVICE_SERIAL
```

Run Android exports and device scenarios sequentially: closing the headless editor can restart its ADB server. `tools/android.py` waits for an explicitly selected ARM64 device, installs the QA APK, launches its verified activity, polls a current-run report, and captures logs and a screenshot. It only manages **`org.embervale.sequel.qa`**, which cannot access the player's release-app saves. The scenario uses real input events for inventory and controller emulation for actual body movement; direct session commands cover quest/save combinations efficiently.

For a dedicated test device, `python3 tools/android_lifecycle.py --serial DEVICE_SERIAL` creates an ordinary-app journey, checks Back/Home and checkpoint preservation, then installs the release APK over the debug APK. Existing slots are retained. It captures the release load list; the recorded handoff also exercises its normal load button.

For distribution signing, set `GODOT_ANDROID_KEYSTORE_RELEASE_PATH`, `GODOT_ANDROID_KEYSTORE_RELEASE_USER` and `GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD` outside Git. Without these, `release` uses the local development keystore generated by `configure_android.py`. Both templates and keys are ignored. Recreate them when cloning this repository.

## Source and provenance

- [DESIGN.md](DESIGN.md), [TECHNICAL_SPEC.md](TECHNICAL_SPEC.md), [MVP_PLAN.md](MVP_PLAN.md): creative direction, intended contracts and implementation plan.
- [KENNEY_BUILDINGS_PLAN.md](KENNEY_BUILDINGS_PLAN.md): planned consistent Kenney building pass and save/route compatibility checks.
- `src/game/session.gd`: authoritative quest facts, fixed clock and scheduled cart events.
- `src/world/`: seeded manifest, resident surface scene and dungeon assembly.
- `src/input/`, `src/player/`, `src/combat/`: context routing, movement and combat.
- `src/save/`: validated, alternating checkpoint files.
- `src/app/`, `src/audio/`: controller UI, map and procedural soundscape.
- `content/case.json`: authored evidence and history; [content/DEMO_CASE.md](content/DEMO_CASE.md) contains solution spoilers.

The character and enemy models, equipment and animations are from KayKit by Kay Lousberg and are released under CC0. Their original licence notices and provenance are in `assets/kaykit/`. Scenery includes KayKit Forest Nature assets and Quaternius medieval building and prop models, with provenance and licences under `assets/scenery/`. The remaining procedural environment geometry, icon, textures, sound synthesis and writing are original project content. Barlow and Crimson Text are bundled under their SIL Open Font Licenses in `assets/licenses/`. Godot and Android runtime components retain their upstream licenses. There is no imported art from the inspiration games.

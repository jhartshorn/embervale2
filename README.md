# Embervale 2

Embervale 2 is a real-time overhead RPG built with **Godot 4.7.2**. In **Story Mode**, follow a missing keeper across the valley and stop a flood. In **Survival Mode**, explore four stages, combine spells and perks and earn permanent upgrades between runs.

## Music and sound effects

Open **Settings** on the title screen or **Pause → Audio settings** in Story or Survival. Drag a slider, or use Up and Down to choose a row and Left and Right to adjust it. Music starts at **40%** and sound effects at **50%**. If you previously lowered or muted the game's volume, the first launch carries that preference over to the music.

Each region, dungeon and Survival stage has its own [original theme](assets/audio/PROVENANCE.md#original-score). When a patrol gives chase, the music fades into a pursuit theme that changes after dark. Escape the last hunter and the local music fades back in.

## Play Story Mode on Mac

Run `python3 tools/run.py play`, choose **Story Mode**, and start as Fighter or Mage. Speak to Mara outside Wayfarer’s Rest. Choose your own route to Alder Bridge and the Sunken Fane. The road through Ashspine Pass is one way across the ridge.

In dungeons, follow the lamps and choose a path across the water. Defeat guards to open the way forward. At each Hush ward, dodge the marked ground and strike when its core opens. Room victories save automatically.

The main quest continues from Captain Rusk into Tidewatch Sea Gate, around Stillmere to Highwater Headworks, and into the Highwater Hush. Take the Saltfen causeway into Mirecross, look for the Windmere mill on the plains, or follow the salt road into the Saffron Desert. Eight new settlements have local residents and places to rest. Brine Head and five inland discoveries are available independently of the main quest. The campaign remains explorable after its ending.

At Tidewatch, follow the pale cobbles past the fish market to the brass spyglass on the middle pier. Try it after dusk to see the lighthouse sweep the water. The west pier takes you to the little bell at the foot of the tower.

Look for wooden signs at forks and ask around town for regional stories. Approach a person or object to see the available action. The Journal keeps your current objective and a short reminder of the story.

Prefer to follow the gold markers? Choose **Journal → Skip main quest text**. You’ll still get action prompts, combat warnings and the final choice. **Show main quest text** turns the story back on. The next checkpoint saves your preference for this journey.

The north-up minimap shows nearby paths and the direction you face. A gold dot marks your next objective. Beyond the circle, a gold arrow points straight towards it. When the person or place comes into view, a gold diamond appears above them. You can follow roads or travel across country.

Open the atlas with **M** or **Select**. Choose **World** to fit everything you’ve explored. Unvisited ground stays black. As you travel, the map clears around you and you can zoom further out. Each checkpoint saves your discoveries. Choose **Nearby** to return to your surroundings. In a dungeon, the atlas opens on the floor plan.

The gold dot marks your objective on the atlas too. Choose **Journal → Regional stories → Show on atlas** to see a story’s lilac dots. The key gives a compass bearing for destinations outside the view. Hover over a symbol or cycle through **Places** with `[` and `]` or the shoulder buttons, then zoom in to inspect it.

Lone Hollowed scouts patrol the countryside and cross the roads by day. They have half their usual health. From **20:00 to 06:00**, full-strength hunters often approach in pairs. The clock warns you before dusk. Fight, sprint past or take shelter in a settlement, at Alder Bridge or by a quest station. The minimap stays visible during outdoor fights.

Defeating a patrol member restores a quarter-heart. Stay clear of danger for six seconds to start recovering, or rest in town to refill your health and combat resources. You can use **Journal → Wait for a while** once you’re clear of pursuit.

On open, dry ground outside shelter, choose **Journal → Set up camp → Sleep until dawn**. Camping is free and fully restores health and your Fighter’s Focus or Mage’s Mana. Each time you camp, there’s a **1 in 6 chance** the Hollowed will wake you for a fight. The game pauses until you’re ready. On a quiet night you wake at 06:00. Camping saves the time and keeps your previous checkpoint.

Choose **Story Mode → Continue** to resume the latest journey. With multiple journeys, **Load Game** lets you choose a different one. Starting a new journey creates a separate save. If a checkpoint is damaged, the game tries its backup. Story Mode warns you when a journey is unreadable or needs another game version and keeps those files intact. Resting at a town, completing objectives and entering dungeons create checkpoints. A save from the previous opening that already warned Rusk resumes with the sea gate objective active. [Story Mode campaign plan](content/HANDCRAFTED_CAMPAIGN.md)

Run `python3 tools/run.py test-all authored-travel-test authored-patrol-ledger-test authored-camp-test` to compare walks by day and night, check patrol persistence and exercise both camp outcomes. Run `python3 tools/run.py authored-campaign-test` to verify the mapped routes, perimeter, save migration, and campaign with both callings. Run `python3 tools/run.py test-all input-glyphs-test authored-cartography-test field-guide-test handheld-ui-test` on Mac for map, layout and controller checks. The controller checks simulate Android’s initial glyph selection, Back events and gamepad input.

On a supported Mac, `python3 tools/run.py play --rendering-method mobile --rendering-driver metal` opens the native Metal preview. It provides more rendering headroom with a more muted lighting grade. See [PERFORMANCE.md](PERFORMANCE.md) for the measured comparison.

## Play Survival Mode on Mac

Choose **Survival Mode → Start run**. Move with WASD or the left stick. Dash with Space or R1 to dodge a charge or deflect a pot shot. Spells cast automatically. You can keep travelling in any direction. The arrow points to a nearby reward, champion or objective.

Follow the first gold star for a free upgrade. Wells restore up to 30 HP, flames speed up casting, and every shrine pulls in XP crystals left behind. Check **Pause** for your stage goal, build and tickets.

### Evolve a spell

Collect XP to choose spells and perks. You start with two rerolls and one banish. Raise a spell and its matching perk to rank 2 for a pairing bonus. The first spell to reach rank 5 gets a choice of two evolutions. Only one branch can be taken for that spell.

| Spell | First evolution | Second evolution |
| --- | --- | --- |
| Disrespectful Lantern | Chain Light jumps through up to six enemies | Sunbeam pierces a line as you move |
| Wheel of Brie | Triple Brie deals extra damage near the outer wheels | Rolling Brie hits on the way out and back |
| Bell of Bad Decisions | Second Toll repeats where you cast it | Stunning Toll interrupts ordinary enemies |
| Turnip Trebuchet | Cluster Crop splits into three smaller blasts | Poison Patch damages enemies lingering in the field |
| Legal Thunder | Storm Front moves through packs | Final Verdict seeks a champion or strikes up to three enemies |

### Train a gosling

Follow the shrine counter to reveal a golden egg. Visit three shrines in the Commons, five in the Orchard, seven in the Fen or nine in the Cemetery. Hatching the egg earns three tickets and a companion with a different attack in each stage. Visit eight more shrines to increase its damage by 50%. Walk to one of four goose shrines to add a second power for this run. **Records → Companions** shows your discoveries and the four portraits.

| Shrine | Companion | Power |
| --- | --- | --- |
| Northwest | War Goose | Charges through a line of enemies |
| Northeast | Guardian Goose | Blocks an incoming pot shot and briefly shields you |
| Southeast | Treasure Goose | Attracts distant loot and digs up a cache every four more shrines |
| Southwest | Storm Goose | Calls lightning down on groups of enemies |

### Choose your risks

At 0:32 and 4:12, look for a cursed chest marked by a skull and a purple ring. Approach to inspect it. **Walk away** costs nothing. The two chests offer different bargains.

- **Reckless Gravy** doubles spell and companion damage. Enemies move 25% faster for the rest of the run.
- **Borrowed Heart** lets a second rank 5 spell evolve. If several spells qualify, the chest names the first one you acquired. Maximum HP falls by 25% for this run.
- **Triple or Trouble** triples new ticket earnings for 60 seconds and summons three champions.
- **Too Hot to Handle** gives 30 seconds of rapid casting and blocks all healing for that time.

Two different events appear at 1:14 and 3:22. **Retry seed** repeats the event order and bargains. The four challenges each award four tickets and a bonus upgrade.

| Event | What to do |
| --- | --- |
| Treasure Goblin | Catch the goblin within 14 seconds of starting the chase |
| The Great Goose Migration | Survive five flocks in 14 seconds |
| The Midnight Feast | Stay within 20 metres of the table for 14 seconds and stop the thieves from taking three plates |
| Champion Ambush | Defeat the ambushing goose and pot champions within 19 seconds |
| The Travelling Merchant | Pay one ticket earned this run for a 35% shorter dash cooldown. Buy two rerolls on later visits |

Open **Pause** to check active curses and the current challenge. The merchant cannot spend your banked tickets.

At 2:30 a purple ward appears nearby. Spend eight seconds inside before 3:15 for three tickets and supplies. You can leave and come back.

### Defeat the Crown

Champions arrive every minute. Purple caches give bonus upgrades. When hurt, you can trade an upgrade for a meal if healing is available. Each stage has its own Crown at five minutes. Watch for faster attacks below half health.

| Stage | Crown | Goal |
| --- | --- | --- |
| The Turnip Commons | Leave the Crowned Goose’s warning circle before the honk | Defeat a champion to open the Orchard |
| The Jam Orchard | Dash across the Gooseberry Queen’s jam and sidestep the flock | Survive three minutes to open the Fen |
| The Soup Fen | Watch the Grand Soupremacy’s rotating volleys and dodge shots from miniature pots | Defeat the Crown to open the Cemetery |
| The Unlicensed Cemetery | Slip through the Necromancer General’s expanding skull ring and watch for revived enemies | Defeat the Crown to clear the final stage |

Take the Crown cache to bank the run or stay for overtime. Score another 120 KOs in 35 seconds for six bonus tickets, once per run.

### Between runs

You keep earned tickets and completed goals on defeat or when you end a run from Pause. You earn a ticket per 40 seconds and per 65 KOs, two per champion and extra tickets from finds and milestones. Ten KOs guarantee at least one ticket. Results show the breakdown and let you play a newly opened stage immediately.

Spend tickets on **Starter spells** or **Talents**. Each of the five ranks of Heart adds 8 HP, Might adds 4% damage and Reach adds 0.4 m of pickup range. Ranks cost 4, 12, 24, 48 and 80 tickets per talent.

**Challenges** groups Crossfire, Three-spell, Relaxed and Daily Trial. Everyone gets the same Daily stage, starter and spell pool for a UTC date, with talents disabled. **Records** holds medals, up to 24 recent setups and **Enter setup code**. Copy a code from Results or Run history. **Retry seed** restores the original stage, starter, spell pool, challenge and talents, even after purchases.

Survival uses `arcade_profile.json` in the local user directory or `qa_arcade_profile.json` with `--qa-local`. Existing profiles keep tickets, starters, medals and records. Stage progression starts in the Commons. Profile version 6 preserves earlier discoveries and adds companion forms. Earlier setups remain visible in history. Replays and sharing require rules version 5.

When a Survival Mode profile is damaged, a successful save starts fresh and keeps the original data in a sibling `.recovery` file. Current Mac builds coordinate writes to each profile. If another copy is saving, the results stay pending and can be retried. Older builds and other platforms use the existing file-change check.

## Export a local Mac preview

Put the matching `macos.zip` template in `build/tooling/`, then run `python3 tools/run.py mac-release`. The launcher creates `build/Embervale 2.zip`. Extract it to open the locally signed app. The template is available in Godot’s standard export-template archive. [Godot 4.7.2 download archive](https://godotengine.org/download/archive/4.7.2-stable/)

For a release check, extract to a fresh directory and run these commands from that directory. Check that the title draws and that the process exits without script errors. The QA-local launch uses separate settings and save paths.

```sh
codesign --verify --deep --strict "Embervale 2.app"
"./Embervale 2.app/Contents/MacOS/Embervale 2" --resolution 1280x720 --quit-after 120 -- --qa-local
```

## Play on Android

The Android release export at `build/Embervale2-demo-release.apk` supports ARM64 devices running Android 7 (API 24) or later. Copy the APK to your device and open it, or install it with ADB on an authorised device.

```sh
adb -s DEVICE_SERIAL install -r build/Embervale2-demo-release.apk
```

The package is `org.embervale.sequel`. The release-mode candidate is signed with this workspace's **development certificate**. Keep that ignored keystore to install updates over this build. A store release requires a protected distribution key. No network permission, account, or companion server is required.

Use a built-in or connected gamepad to move and fight. Touch works in menus. Android shows controller hints on launch, and **Settings → Lower face button** lets you choose the letter printed on your lower face button. The glyphs follow this layout and your bindings. **Settings → Controls** shows the keyboard and controller shortcuts together.

## Story Mode controls

Actions use physical face-button positions. In Settings, choose the ABXY layout whose printed lower button matches your console. Firmware mapping still needs verification on the target handhelds.

| Action | Controller default | Keyboard / mouse |
| --- | --- | --- |
| Move / aim | Left / right stick | WASD / arrow keys |
| Interact / confirm | Lower face (A by default) | E / Enter in menus |
| Pause / back | Right face (B by default) | I / Escape |
| Quick attack | Left face (X by default) | X or left mouse button |
| Heavy attack | Upper face (Y by default) | Q |
| Jump | R1 | Space |
| Sprint / crouch | L3 / R3 | Shift / C |
| Guard | L2 | Hold Tab or right mouse button |
| Use equipped ability | L1 | F |
| Ready or stow weapon | D-pad down | R |
| Select ability slot | D-pad left / right | 1 / 2 |
| Atlas / pause | Select / Start | M / Escape |
| Journal | Pause → Journal | J |
| Menu navigation / tabs | Stick or D-pad / L1 and R1 | Arrows / [ and ] |
| Pan the outdoor map | Left stick | WASD or drag |
| Zoom out / in | L2 / R2 | − / =, scroll or pinch |
| Browse atlas symbols | L1 / R1 | [ and ] or pointer |
| Fast travel | Select → D-pad right → Confirm | M → Right → Enter |

Movement and aim follow the screen. The camera gives you a wider angled view outdoors and eases overhead as you enter buildings. A warm silhouette marks the part of your character covered by foreground scenery.

Use **Settings → Controls** for current bindings. In Survival Mode, movement and pause use the same controls as Story Mode. Jump becomes Dash and attacks fire automatically.

### Fast travel

Visit a settlement, landmark or dungeon entrance to unlock it for that journey. Each checkpoint saves the places you’ve visited. Look for a mint ring around its atlas symbol. Open **Fast travel** from either outdoor map to see the places you’ve visited. Use the D-pad or left stick to move through the alphabetical list. L1 and R1 skip through long lists. A gold ring shows your selection, even when nearby places overlap. Choose a name, then confirm **Travel** or press Back to keep browsing.

Head outdoors and shake off any pursuing patrol first. Fast travel is free and takes no game time. You arrive outdoors with your current health and a new checkpoint. Older saves recover visits from recorded journeys and completed quest steps. You may need to revisit places that left no record.

## Existing saves

Story Mode reads the existing handcrafted journeys in `authored_campaign_saves`. Survival Mode keeps tickets, talents, stage progress, medals and records in `arcade_profile.json`. The [retired procedural campaign](content/LEGACY_CAMPAIGN.md) and standalone demo remain in the repository for development. Their saves stay separate and are hidden from the player menus.

## Develop and test on a Mac without a controller

Install Godot **4.7.2 standard**, or set `GODOT_EXE` to its executable. The launcher searches PATH, `build/tooling/Godot.app`, then `/Applications/Godot.app`.

```sh
python3 tools/run.py import
python3 tools/run.py play
python3 tools/run.py editor
python3 tools/run.py test-all
python3 tools/run.py test
python3 tools/run.py scene-test
python3 tools/run.py settings-test
python3 tools/run.py handheld-ui-test
python3 tools/run.py authored-campaign-test
python3 tools/run.py test-all authored-exploration-test authored-arrivals-test authored-fast-travel-test
python3 tools/run.py arcade-test
python3 tools/run.py arcade-encounters-test
python3 tools/run.py arcade-field-events-test
python3 tools/run.py arcade-progression-test
python3 tools/run.py arcade-wayfinder-test
python3 tools/run.py arcade-rewards-test
python3 tools/run.py arcade-replay-test
python3 tools/run.py arcade-options-test
python3 tools/run.py arcade-pacing-test
python3 tools/run.py arcade-startup-test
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
python3 tools/run.py campaign-district-test
python3 tools/run.py primary-campaign-test
python3 tools/run.py hush-rescue-test
python3 tools/run.py hush-profile
python3 tools/run.py dawnfire-profile
python3 tools/run.py campaign-assets-test
python3 tools/run.py hydrology-test
python3 tools/run.py river-map-test
python3 tools/run.py world-atlas-test
python3 tools/run.py valley-expansion-test
python3 tools/run.py split-crown-test
python3 tools/run.py abandoned-mine-test
python3 tools/run.py crossing-test
python3 tools/run.py death-gold-test
python3 tools/run.py presentation-test
python3 tools/run.py demo-profile
python3 tools/run.py campaign-profile
python3 tools/run.py arcade-profile
python3 tools/run.py combat-feedback-test
python3 tools/run.py overland-audio-test
python3 tools/run.py combat-test
```

Run `python3 tools/run.py test-all` after importing to run all headless suites in sequence. It keeps going after failures, writes each suite’s log to `build/`, and exits nonzero if any suite fails. To run a group of suites, pass their names, for example `python3 tools/run.py test-all test campaign-save-test arcade-test`. Rendered profiles run through their individual commands.

`settings-test` opens the campaign and standalone settings menus against a shared private preference file and checks that each menu preserves the other session's edits.

The following generated campaign checks keep the old content and save formats covered. `continuous-district-test` walks the inn road and surrounding countryside in both directions and verifies a continuous player, camera and clock, plus checkpoint reloads and live wagon delivery. `seeded-district-test` sweeps new layouts and walks two generated receipt variants. `festival-test` checks the festival choices. `bell-warden-test`, `fort-relief-interaction-test`, `court-breach-interaction-test` and `finale-interaction-test` exercise the old campaign encounters and outcomes on Mac. `campaign-route-test` checks the route manifest across 256 seeds and two fallback recipes. `campaign-route-release-test` expands that structural sweep to 2,048 seeds. `road-story-test` walks both reference profiles from New Journey to the final relay and back to the inn. `hush-rescue-test` replays the receipt and Hush routes on both reference seeds with both callings, including checkpoint recovery. `hush-profile` runs the rendered Mac crossing and records frame times, transition times and scene residency. `primary-campaign-test` replays the opening on both reference seeds and checks save recovery and round-trip travel with one campaign checkpoint. `campaign-district-test` exercises the opening interactions and shared campaign controls. `coastal-campaign-test` walks both reference seeds from the River March road to the far bank and also exercises the original coastal prototype across six seeds. `test` runs deterministic generation, quest, input and save checks. `hydrology-test` checks the standalone general-purpose drainage planner. `combat-test` replays the standalone demo on both crossing profiles with both callings. `combat-feedback-test` and `combat-hud-test` check attack and resource feedback and training menus. `progression-test` and `progression-integration-test` check attribute rules, quest rewards and save migration. `night-ledger-test` covers repeatable rewards and recorded health. `district-encounters-test` and `overland-encounters-test` exercise the physical spawn and shelter rules. `travel-encounters-test` walks the King’s Road and the inn road with both callings, measuring close pursuits, gaps between new enemies, attack windups and lost health. `demo-profile` samples native Mac rendering and audio costs for the demo. The scripted tests write logs to `build/` and fail on Godot script errors even if the process exits zero.

`valley-expansion-test` samples the side roads and trails across sixteen seeds, walks through a new fort gate, and checks day and night patrol boundaries. It also verifies dispatches, caches, surveys and their map markers through streaming and checkpoint reloads.

For a focused Mac replay, run `python3 tools/run.py test-all market-rescue-interaction-test dawn-trails-test thornrest-site-test listener-test campaign-finale-test`. The market replay covers the volunteers and a second survivor on both reference seeds. The trails replay starts from a staged rescue and uses the Journal, Thornrest, backup controls, relay and inn. The remaining suites check the physical encounters and ending rules.

Run the four-ending Dawnfire replay on Mac with
`python3 tools/run.py dawnfire-endings-test`.
Append `--ending=seal`, `--ending=restore`, `--ending=open` or `--ending=bargain` to run a single fresh journey. The replay uses the regular campaign controls for Miri’s trails, the fort escort, the Listener, the crossing decision and the inn report. The four-ending replay injects checkpoint failures to exercise retry and prints a `DAWNFIRE_ENDINGS_RESULT` line. The separate `road-story-test` walks the full road in both directions and stages the fort kills.

Run `python3 tools/run.py road-story-test --generated` to replay the inn-to-inn seal route on seeded geometry from `A186FA44`.

`split-crown-test` samples chunk placement, spacing, names and layouts across seeds. It checks walking routes, guardian combat, legacy seal saves, optional loot, early retreat, checkpoint retry and independent shortcuts in the same campaign.

`python3 tools/run.py enemy-roster-preview` opens a Mac combat arena with a mixed pack and individual fights. Use the bracket keys to choose an encounter, Enter to start, N to switch between day and night, and Tab to switch calling. `enemy-roster-test` checks attack range, dodging, cover and persistent regeneration.

`abandoned-mine-test` checks mine placement alongside stone circles, seeded tunnel layouts, both directions around the guard rooms, safe retreat, optional loot, and per-mine checkpoints.

The campaign title’s **Settings** controls volume, motion effects, text size and ABXY layout. Set **Motion effects** to 0% for a static threshold glyph. The threshold light, interaction prompts and map keep their visual cues with the volume muted. From the title, **Settings → Controls** lists keyboard and gamepad bindings. Use **Rebind controls** to choose an action and review or cancel its proposed binding before it applies. While selecting a new input, press the controller’s current Back button twice to cancel. A single Back press cancels capture for a keyboard combat binding. The right stick or Page Up/Page Down scrolls long pages.

`campaign-profile` runs uncapped in a native Mac window and logs frame intervals, rendering counts and the floating-origin hitch to `build/campaign-profile.log`. `dawnfire-profile` walks the procedural opening and measures repeated populated crossings with checkpoint writes. `arcade-pacing-test` plays six runs with deterministic steering and draft choices, including a second Crown, and `arcade-profile` renders the Crown and overtime samples. [Performance workloads and results](PERFORMANCE.md)

Run the Mac budget workloads serially at 1280 × 720, with Compatibility and no competing graphical benchmark. Keep the Mac unlocked and let the Survival Mode profile window keep focus through the two measured windows. Save distinct output files when taking repeats.

```sh
python3 tools/run.py campaign-profile -- --scenarios=checkpoint_long_control,checkpoint_long --start-minute=1075 --fps-cap=60 --vsync
cp build/campaign-profile.log build/checkpoint-profile.log
python3 tools/run.py campaign-profile -- --scenarios=atlas_pan,atlas_zoom --fps-cap=60 --vsync
python3 tools/run.py dawnfire-profile
python3 tools/run.py arcade-profile
python3 tools/run.py mac-budget-check --campaign build/campaign-profile.log --checkpoint build/checkpoint-profile.log --hush build/dawnfire-profile.log --arcade build/arcade-profile.log
```

Repeat a log flag to compare runs, or use `arcade-profile --render-history` for continuous Survival Mode rendering. The Survival Mode gate requires foreground focus metadata from the current profiler. An unfocused capture retains its intervals and reports incomplete evidence. The long checkpoint gate requires a matched control and six successful writes with at least 10,000 explored cells. Each frame from dispatch through confirmed publication has a 33.33 ms budget. Add `--checkpoint-reveal` to the campaign scenario arguments to add one explored cell before each scheduled save. The budget check reports omitted workloads and keeps exact p95 values. Exit code `1` means a measured investigation threshold was exceeded. Exit code `2` means evidence was incomplete or a gameplay check failed. A passing subset covers the named logs only.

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

With the default bindings, **J** is quick attack, **I** is heavy attack, **E** jumps, and **G** readies or stows your weapon.

For a local isolated test save directory:

```sh
python3 tools/run.py play -- --qa-local
python3 tools/run.py play -- --qa-local --quick-start --emulate-controller
```

Debug shortcuts and emulation are available in debug builds. Ordinary keyboard and mouse controls remain available. Under `~/Library/Application Support/Godot/app_userdata/Embervale 2/`, Story Mode uses `authored_campaign_saves`, Survival Mode uses `arcade_profile.json` and settings are shared in `settings.json`. The debug `--quick-start` option opens a new Fighter story. The QA-local directories and settings file use a `qa_` prefix.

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

Run Android exports and device scenarios sequentially because closing the headless editor can restart its ADB server. `tools/android.py` installs the QA APK on the selected ARM64 device and saves a current-run report, logs and campaign screenshots under `build/`. It uses the isolated **`org.embervale.sequel.qa`** package. The campaign scenario sends Godot controller events through the normal input route to exercise title focus, button hints, Story Mode movement, aim, atlas navigation, pause and a checkpoint after waiting in the journal.

Allow several minutes for the first campaign scene on a software-rendered emulator while OpenGL ES shaders compile.

The separate `tools/android_lifecycle.py` utility targets legacy builds with the procedural campaign and its save format.

For distribution signing, set `GODOT_ANDROID_KEYSTORE_RELEASE_PATH`, `GODOT_ANDROID_KEYSTORE_RELEASE_USER` and `GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD` outside Git. Without these, `release` uses the local development keystore generated by `configure_android.py`. Both templates and keys are ignored. Recreate them when cloning this repository.

## Source and provenance

- [DESIGN.md](DESIGN.md), [TECHNICAL_SPEC.md](TECHNICAL_SPEC.md), [MVP_PLAN.md](MVP_PLAN.md): creative direction, intended contracts and implementation plan.
- [KENNEY_BUILDINGS_PLAN.md](KENNEY_BUILDINGS_PLAN.md): planned consistent Kenney building pass and save/route compatibility checks.
- [ASSET_SCALE_REVIEW.md](ASSET_SCALE_REVIEW.md) records the opening district art and audio, scale fixtures and local installation of the optional bridge and combat samples.
- `src/game/session.gd`: authoritative quest facts, fixed clock and scheduled cart events.
- `src/world/`: seeded manifest, resident surface scene and dungeon assembly.
- `src/input/`, `src/player/`, `src/combat/`: context routing, movement and combat.
- `src/save/`: validated, alternating checkpoint files.
- `src/app/`, `src/audio/`: controller UI, map and procedural soundscape.
- `content/case.json`: authored evidence and history; [content/DEMO_CASE.md](content/DEMO_CASE.md) contains solution spoilers.

The player and skeleton models, equipment and animations are from KayKit by Kay Lousberg and are released under CC0. Their original licence notices and provenance are in `assets/kaykit/`. The goblin, ogre, troll and wraith use adapted CC0 models and animations by Quaternius. [Enemy model credits](assets/enemies/quaternius/PROVENANCE.md)

The Bell Warden, gate ogre, burial guardian, Survival Mode champions, Varek and the Listener have their own animated models. [Campaign boss credits](assets/bosses/campaign/PROVENANCE.md) · [Survival Mode champion credits](assets/bosses/arcade/PROVENANCE.md) · [Story model credits](assets/bosses/story/PROVENANCE.md)

Scenery includes KayKit forest and dungeon assets, Kenney buildings, Quaternius props and the draft mule, and materials from Grab3D and Stylized Textures. Source records and licences are under `assets/scenery/`. SpritePilot's environmental loops are recorded in `assets/audio/PROVENANCE.md`. The procedural environment geometry, icon, remaining textures, sound synthesis and writing are original project content. Barlow and Crimson Text are bundled under their SIL Open Font Licenses in `assets/licenses/`. Godot and Android runtime components retain their upstream licenses. There is no imported art from the inspiration games.

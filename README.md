# Embervale 2

Embervale 2 is an Android-first, real-time overhead RPG built with **Godot 4.7.2**. **Steal Back the Dawn** opens with an attack on Wayfarer’s Rest. The valley’s Dawnfire has been stolen, and cracks in the old roads are swallowing whole settlements.

## Play the handcrafted campaign on Mac

Run `python3 tools/run.py play`, choose **Handcrafted campaign**, and start as Fighter or Mage. Speak to Mara outside Wayfarer’s Rest. The gold guide leads across Alder Bridge and Ashspine Pass to the Sunken Fane and follows the road network between later objectives.

In dungeons, follow the lamps and choose a path across the water. Defeat guards to open the way forward. At each Hush ward, dodge the marked ground and strike when its core opens. Room victories save automatically.

The main quest continues from Captain Rusk into Tidewatch Sea Gate, around Stillmere to Highwater Headworks, and into the Highwater Hush. Take the Saltfen causeway into Mirecross, look for the Windmere mill on the plains, or follow the salt road into the Saffron Desert. Eight new settlements have local residents and places to rest. Brine Head and five inland discoveries are available independently of the main quest. The campaign remains explorable after its ending.

Follow the wooden arrows at forks and look for small pennants beside active side quests. Approach a person or object to see the available action. The Journal keeps the full objective.

The north-up minimap shows nearby paths, the direction you face and the next objective. The same gold diamond marks the target in the field and on the atlas. Open the atlas with **M** or **Select**, switch between nearby roads and the whole valley, or check the floor plan in a dungeon. Hover over a symbol or cycle through places with `[` and `]` or the controller shoulder buttons. The selected name appears below the atlas. Open **Start → Journal** to review the full objective or hide the outdoor guide.

Lone Hollowed scouts patrol the countryside and cross the roads by day. They have half their usual health. From **20:00 to 06:00**, full-strength hunters often approach in pairs. The clock warns you before dusk. Fight, sprint past or take shelter in a settlement, at Alder Bridge or by a quest station. The minimap stays visible during outdoor fights.

Defeating a patrol member restores a quarter-heart. Stay clear of danger for six seconds to start recovering, or rest in town to refill your health and combat resources. You can use **Journal → Wait for a while** once you’re clear of pursuit.

Choose **Resume** on the title screen to return to your latest handcrafted save. Rest at a town to save there. Quest actions and entrances also make checkpoints. **Continue handcrafted journey** resumes the last checkpoint. A save from the previous opening that already warned Rusk resumes with the sea gate objective active. [Handcrafted world and campaign plan](content/HANDCRAFTED_CAMPAIGN.md)

Run `python3 tools/run.py test-all authored-travel-test authored-patrol-ledger-test` to compare walks by day and night and check patrol persistence. Run `python3 tools/run.py authored-campaign-test` to verify the mapped routes, perimeter, save migration, and campaign with both callings. Run `python3 tools/run.py test-all input-glyphs-test authored-cartography-test field-guide-test handheld-ui-test` on Mac for map, layout and controller checks. The controller checks simulate Android’s initial glyph selection, Back events and gamepad input.

## Play Steal Back the Dawn on Mac

Run `python3 tools/run.py play` and choose **New journey**. Select Fighter or Mage and choose **Begin journey**. New campaigns draw a fresh seed by default. Enter `00000000` for the original flooded span or `00000001` for the original guarded span. Follow the gold diamond to the alarm in the inn yard. The first fight shows the quick attack, guard and recovery cues for your current controls. Open **Pause → Yard combat lessons** to reread them during the journey.

On a supported Mac, `python3 tools/run.py play --rendering-method mobile --rendering-driver metal` opens the native Metal preview. It provides more rendering headroom with a more muted lighting grade. See [PERFORMANCE.md](PERFORMANCE.md) for the measured comparison.

### Following the Dawnfire

The gold guide shows the next action and marks crossings, gates, stairs and moving targets on both maps. In mines and stone circles it follows the passages to your next fight, then to the reward and the way out. Open the **Journal** with **J** or **Inventory → Journal** to catch up on the story, check who made it home or switch leads. You can track side quests separately.

After defending the inn, speak to Halia at the western market. Only two groups can reach shelter. Follow the guide to the nearest group or track one in the Journal. Lead people along the marked lane and stay close enough for them to follow. If you free the volunteers first, they can make the second trip for you. Check who will be left outside before you decide.

Take the lantern in the second chamber of the Sunken Fane. The main passage and the side gallery form a loop. Fight the Hollowed guard and the wraith in either order to open the north gate. You can rest on the landing before facing the Bell Warden. Step out of its ring or strip, then strike as it recovers. Victory fits the second lens to your lantern. If you beat the Warden early, the lens lights up when the market rescue ends. Take the north stair beyond the Warden and light the stone arch outside. Bring Miri back through the arch. The Journal can point you to Tavin and Elin if you want to bring them too.

After the rescue, walk the King’s Road or take **Miri’s trail** from the Journal. Either Captain Nessa or the Thornrest crew can put you on Varek’s trail. You can help both in either order. Finish a rescue or withdraw before changing leads. At Thornrest, lead the families to shelter or mend the glowing cracks with your lantern. Look for the spot where the cracks meet.

At the Pale Court you can confront Varek or open the service walk and use the backup controls. Stopping the Crown closes any unfinished eastern lead. When the ground breaks, follow the marked lane out through the south gate.

At the Last Road relay, catch the Dawnfire with the lantern and carry it to the wheel. If thorns block the way, go around or break them with another flash. You can catch the fire again if you lose it. Turn the wheel and return to the relay to decide the fate of the crossing.

The Journal shows which stones your allies have lit and who can keep watch. At the relay, **Allies, other paths and bargains** explains the remaining options. Check the consequences before committing. Walk home or take Miri’s trail back to Wayfarer’s Rest and speak to the innkeeper.

Unexplored terrain is black on the minimap and world map. Travelling reveals the area around you, and checkpoints remember what you uncover. Older checkpoints keep your discovered landmarks and start mapping terrain from your restored location.

Ask the Alderbrook resident about the unlit beacon. Follow the signed approach to a patrol mark, or read the keeper’s note at Bracken Stones and look for the spare. The journal’s Valley field notes can track this lead while the gold main guide stays active. Restore the beacon to earn Emberbound and see Alderbrook’s lamp light up.

### Recovering fallen gold

On the surface, walking up to a marked hearth sets your respawn refuge. Wayfarer’s Rest is the starting refuge. Settlements, King’s Road camps and the coastal road have hearths, and the map highlights your active one. Dungeons use their local entry or rest checkpoint. The Sunken Fane’s archive landing stays available after you rest there, even when you leave and return.

When you die, half your carried gold, rounded down, stays where you fell. Follow the gold arrow or map marker back to the beacon, then use **Interact** to pick it up. The compass can point to an open crossing or an entrance along the way. If you die before recovering the gold, the previous drop is lost and only the gold from your latest fall is available.

## Play Arcade on Mac

Choose **Arcade → Start run** for **Horde Happy Hour**. Play as the Mage in a new arena each run. Move with WASD or the left stick and dash through mobs with Space or R1. Spells cast automatically. Enemies drop XP crystals where they fall. Move close to pull them in. Highlight a spell or perk to preview its effect, then confirm your choice. You can reroll regular drafts twice per run. Spells gain a pairing bonus when they and their matching perk reach rank 2. Watch the floor for food, magnets, hot sauce, tickets and champions’ prize caches.

The countdown shows the next champion. The Crown arrives at five minutes and recovers faster between attacks once it reaches half health. Collect its cache to cash out or stay for an overtime bounty. Score 120 additional KOs within 35 seconds of active play for six extra tickets. A run can earn the bounty once. If an attempt expires, the next Crown offers another chance. You can end a run from Pause and keep the tickets you earned. Results show the payout breakdown, your final build and each spell’s damage and KOs.

The Arcade lobby trades tickets for new starters, including Legal Thunder. **Daily Trial** shares a UTC date, starter and draft pool across players, with personal records stored on this Mac. **Run history** shows up to 24 recently played setups and lets you replay any setup with the current Arcade rules. Records and unlocks live in `arcade_profile.json` in the game’s local user directory. The QA-local flag uses `qa_arcade_profile.json`. [Arcade development plan](DEVELOPMENT_PLAN.md#horde-happy-hour-follow-up)

Choose **Crossfire** in the lobby for a run with a warning lane that becomes dangerous. The first spell to reach its top rank can evolve into a wide pulse or a focused long-range bolt. Each run gets one evolution. After banking a run, **Retry seed** restores its arena, challenge and original starter and spell pool. Results show records for that setup as well as overall bests.

Regular champions drop a cache you can trade for upgrades or a field meal. Marked arena circles improve movement, casting, pickups or dash recovery, depending on the arena. From 2:30 you can hold the ward for eight seconds within its 45-second window to earn tickets and supplies. A dash can deflect one pot shot, and the Dash Spark perk adds a burst where you land. One banish per run removes an unowned spell or perk from future drafts.

**More ways to play** offers a Three-spell challenge and a Relaxed preset. Both have separate setup records. Copy a setup code from Results or Run history and preview it through **Enter setup code** in the lobby. **Medals** tracks four local goals, including the first Crown and Crown clears on three different Daily dates. [Second iteration plan](DEVELOPMENT_PLAN.md#horde-happy-hour-second-iteration)

When an Arcade profile is damaged, a successful save starts fresh and keeps the original data in a sibling `.recovery` file. Current Mac builds coordinate writes to each profile. If another copy is saving, the results stay pending and can be retried. Older builds and other platforms use the existing file-change check.

Look for the silver-crested goose at one and three minutes and the three-nozzle Pot Champion at two and four minutes. The Crowned Goose wears a crimson mantle and leans back before its area honk.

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

Start with `00000000` for the flooded span or `00000001` for the guarded span. Any eight ASCII hexadecimal digits are accepted. Choose your calling before beginning. New journeys have separate save slots.

In a build with **Steal Back the Dawn**, start at the inn-yard alarm and use the gold main quest guide on the HUD, minimap, or world map.

## Walking into the wider valley

Follow the road south from Wayfarer’s Rest to reach the King’s Road. Follow the gold-tipped arrow north at the junction to walk back to the inn. Look for the bed sign above its door. You can leave the opening sites and pick up the quest again when you return.

The seed sets the position of the opening sites, the river and crossings, the cottage clusters and the surrounding hills, woodland and heath. Older saves keep their landmark coordinates and resume on the streamed terrain.

The Western Hearths, River March, Eastern Holds and Pale Reach each have their own terrain, settlement finishes, fort colours and lighting. Signed loops off the King’s Road connect Alderbrook with Pinewatch Fort, Millfield with Kilnward Fort, and Dunridge and Moorcross with Lantern Hold. Take dispatches from the forts to nearby hamlets, search supply caches, or follow smaller trails to survey old ruins. The map marks places you discover and delivery points for active dispatches. Open **Pause → Valley field notes** after your first discovery to review your dispatches and surveys.

Look for **stone-circle dungeons** in clearings and on gentle slopes as you travel. Each campaign terrain chunk has a seeded one-in-ten roll for a circle, and the ground must have room for a dry, walkable approach. Each ruin has its own seeded name and one of twelve underground plans, with mirrored versions of each. The map marks the circles you discover.

Follow the paired lamps to the burial chamber. Step inside to fight the guardian. Claim the masons’ offering to open a shorter way back. The ossuary holds an optional surveyor cache, and you can retreat up the entrance stair at any point. Each circle saves its guardian, cache and shortcut independently. Previously discovered circles keep their layouts. If you already started a seal trial, you can collect the offering without finishing the sequence.

Open a supply chest or cache once to collect its gold and seeded reward. A short receipt lets you get straight back to travelling. Loot ranges from healing draughts to enchanted weapons, with higher chances of rare finds in dungeons and forts. Drink draughts or change weapons from **Supplies**. See [LOOT_DESIGN.md](LOOT_DESIGN.md) for the item catalog, drop odds and art sources.

Look for **abandoned mines** where rails lead into a timber-framed opening in the rock. A separate 7.5% seeded roll checks each chunk for a mine, filtered by terrain, access, and distance from stone circles. Each mine has a seeded name and one of four tunnel plans, with a mirrored version of each. Take either branch from the junction. The tunnels connect behind the guard rooms. Defeat both guards to drain the lower tracks, then time your crossing of the steam grate or take a side lane. Search the optional pay chest and open the service gallery to return to the surface hoist. The entrance tunnel is always available for retreat. Each mine remembers cleared rooms, its chest and its service gallery. Pumps started in earlier saves count as cleared rooms.

After you relight the Bracken beacon and discover a mine with its gallery still shut, ask at Alderbrook about the missing shift kit. The lead marks a named mine in Valley field notes and on the atlas. Open its service gallery to recover two preparation draughts and the crew’s gold.

Between these routes and farther into the wilderness, the seed shapes flowering verges, woodland clearings and rocky heath. Boulders and stone walls block movement, with gaps between the roadside stone runs. Surf, river water, woodland and open-country ambiences follow the landscape as you travel.

## Combat and training

Quick attacks are always available. Fighter spends Focus on Heavy Cleave and Mage spends Mana on Charged Bolt. The bar below the hearts also supplies Shove, Ward and frontal guard. It refills after a short pause in spending, and resting fills it immediately.

Defeating enemies and completing quests earns experience. When training is available, **Character** previews the guided upgrade, and **Character details** shows what one point would change for each attribute. After defending the inn, Fighter can switch to Driving Shove for a longer, narrower attack. Mage can switch to Quick Ward for shorter protection at a lower Mana cost. Switch techniques from Character on safe ground.

The ferryman rewards his passenger story in the Dawnfire campaign with a Waysteel sword or staff. The Wayfarer’s Rest innkeeper sells stone draughts for ten gold. A draught absorbs one quarter-heart per hit for 15 seconds, and you can carry two from the shop.

## Roads after dark

Daylight is the easiest time to travel between towns in **New Journey**. Lone Hollowed scouts can cross your path on longer walks, even on the King’s Road. They have half their usual health. You can fight, give them a wide berth or sprint past. A cleared post can get a replacement after about 20 seconds of play.

The HUD warns you before dusk. From 20:00 to 06:00, full-strength hunters often approach in pairs, with one cutting across your path and the other coming from the side. Keep moving if you want to escape. Settlements, guarded forts and marked refuges break pursuit. Night reinforcements can arrive about 8 seconds after a defeat. At dawn, visible Hollowed retreat after up to 15 seconds of ongoing combat. They disappear only once they’re well out of view.

Friendly sword guards and archers watch the approaches to villages and towns. Forts have larger garrisons. Retreat to a guarded settlement and its defenders will intercept nearby Hollowed, who can fight back against the guards.

Goblin runners dart sideways before closing with a knife. You can catch them on the approach or sidestep their committed strike. Club-wielding ogres mark the full radius of their ground slam with a double ring. Step beyond it and strike while the ogre recovers. Long-armed trolls mend their wounds if you give them a few seconds of breathing room. A hovering wraith draws a line along the path of its next bolt. Step sideways or duck behind cover. Skeleton knife fighters and axe warriors still patrol the roads, often alongside other creatures after dusk.

Defeating roaming enemies earns gold and XP. Wounds and replacement timers survive travel and save reloads. Kills by settlement guards also start replacement timers. Ask the Wayfarer’s Rest innkeeper to **Rest until dusk** to start a hunt.

## Controls

Actions use physical face-button positions. In Settings, choose the ABXY layout whose printed lower button matches your console. Firmware mapping still needs verification on the target handhelds.

| Action | Controller default | Keyboard / mouse |
| --- | --- | --- |
| Move / aim | Left / right stick | WASD / arrow keys |
| Interact / confirm | Lower face (A by default) | E / Enter in menus |
| Inventory / back | Right face (B by default) | I / Escape |
| Quick attack | Left face (X by default) | X or left mouse button |
| Heavy attack | Upper face (Y by default) | Q |
| Jump | R1 | Space |
| Sprint / crouch | L3 / R3 | Shift / C |
| Guard | L2 | Hold Tab or right mouse button |
| Use equipped ability | L1 | F |
| Ready or stow weapon | D-pad down | R |
| Select ability slot | D-pad left / right | 1 / 2 |
| Raise the surveyor’s lantern | D-pad up or Inventory | V |
| Map / pause | Select / Start | M / Escape |
| Journal | Inventory → Journal | J |
| Menu navigation / tabs | Stick or D-pad / L1 and R1 | Arrows / [ and ] |
| Map pan / zoom / centre | Left stick / R2 and L2 / lower face | Drag or arrows / mouse wheel or = and - / Enter |

Movement and aim follow the screen. The camera gives you a wider angled view outdoors and eases overhead as you enter buildings. A warm silhouette marks the part of your character covered by foreground scenery.

The north-up minimap uses symbols for nearby places. Face a person or object to see the action at the edge of the screen. On the full map, hover over a symbol or pan it to the centre with the left stick or arrow keys to read its name below the map. The full map uses the same terrain, roads, trees, rocks and buildings. Scroll over the map to zoom around the pointer, or use R2 and L2 to zoom around the centre. The Sunken Fane map shows the rooms you have discovered.

Settings include action remapping, ABXY hints, text size and sound volume. Healing draughts are used from Inventory. The inn sells draughts and offers rest; the mill also reinforces armour. Successful delivery lowers the draught price.

The campaign autosaves after seven minutes of active play since the last save and at key milestones. If you are airborne or near combat, the autosave waits for safe ground. Use **Pause → Save Game** to create a manual save. **Return to title** and **Quit Game** ask whether to save before leaving. **Load Game** groups checkpoints by journey. Choose a journey to see its latest checkpoint and manual saves, or expand earlier autosaves. The pause menu confirms before replacing unsaved progress. **Continue** resumes your latest journey. If a checkpoint is damaged, it can open an older checkpoint or a different journey and explain what happened. Dialogue, inventory, map and pause menus stop the autosave timer. Suspending the app also attempts a safe checkpoint. Saves are stored locally.

## Standalone fixtures and existing saves

**Advanced → Prototypes & demo** opens the standalone receipt demo, original wider world or original coast. Existing checkpoints reopen their original campaign and geography. Start a new campaign slot for **Steal Back the Dawn**.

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
python3 tools/run.py arcade-test
python3 tools/run.py arcade-encounters-test
python3 tools/run.py arcade-rewards-test
python3 tools/run.py arcade-replay-test
python3 tools/run.py arcade-options-test
python3 tools/run.py arcade-pacing-test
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

`continuous-district-test` walks the inn road and surrounding countryside in both directions and verifies a continuous player, camera and clock, plus checkpoint reloads and live wagon delivery. `seeded-district-test` sweeps new layouts and walks two generated receipt variants. `festival-test` checks the festival choices. `bell-warden-test`, `fort-relief-interaction-test`, `court-breach-interaction-test` and `finale-interaction-test` exercise the main campaign encounters and outcomes on Mac. `campaign-route-test` checks the route manifest across 256 seeds and two fallback recipes. `campaign-route-release-test` expands that structural sweep to 2,048 seeds. `road-story-test` walks both reference profiles from New Journey to the final relay and back to the inn. `hush-rescue-test` replays the receipt and Hush routes on both reference seeds with both callings, including checkpoint recovery. `hush-profile` runs the rendered Mac crossing and records frame times, transition times and scene residency. `primary-campaign-test` replays the opening on both reference seeds and checks save recovery and round-trip travel with one campaign checkpoint. `campaign-district-test` exercises the opening interactions and shared campaign controls. `coastal-campaign-test` walks both reference seeds from the River March road to the far bank and also exercises the original coastal prototype across six seeds. `test` runs deterministic generation, quest, input and save checks. `hydrology-test` checks the standalone general-purpose drainage planner. `combat-test` replays the standalone demo on both crossing profiles with both callings. `combat-feedback-test` and `combat-hud-test` check attack and resource feedback and training menus. `progression-test` and `progression-integration-test` check attribute rules, quest rewards and save migration. `night-ledger-test` covers repeatable rewards and recorded health. `district-encounters-test` and `overland-encounters-test` exercise the physical spawn and shelter rules. `travel-encounters-test` walks the King’s Road and the inn road with both callings, measuring close pursuits, gaps between new enemies, attack windups and lost health. `demo-profile` samples native Mac rendering and audio costs for the demo. The scripted tests write logs to `build/` and fail on Godot script errors even if the process exits zero.

`valley-expansion-test` samples the side roads and trails across sixteen seeds, walks through a new fort gate, and checks day and night patrol boundaries. It also verifies dispatches, caches, surveys and their map markers through streaming and checkpoint reloads.

For a focused Mac replay, run `python3 tools/run.py test-all market-rescue-interaction-test dawn-trails-test thornrest-site-test listener-test campaign-finale-test`. The market replay covers the volunteers and a second survivor on both reference seeds. The trails replay starts from a staged rescue and uses the Journal, Thornrest, backup controls, relay and inn. The remaining suites check the physical encounters and ending rules.

Run the four-ending Dawnfire replay on Mac with
`python3 tools/run.py dawnfire-endings-test`.
Append `--ending=seal`, `--ending=restore`, `--ending=open` or `--ending=bargain` to run a single fresh journey. The replay uses the regular campaign controls for Miri’s trails, the fort escort, the Listener, the crossing decision and the inn report. The four-ending replay injects checkpoint failures to exercise retry and prints a `DAWNFIRE_ENDINGS_RESULT` line. The separate `road-story-test` walks the full road in both directions and stages the fort kills.

Run `python3 tools/run.py road-story-test --generated` to replay the inn-to-inn seal route on seeded geometry from `A186FA44`.

`split-crown-test` samples chunk placement, spacing, names and layouts across seeds. It checks walking routes, guardian combat, legacy seal saves, optional loot, early retreat, checkpoint retry and independent shortcuts in the same campaign.

`python3 tools/run.py enemy-roster-preview` opens a Mac combat arena with a mixed pack and individual fights. Use the bracket keys to choose an encounter, Enter to start, N to switch between day and night, and Tab to switch calling. `enemy-roster-test` checks attack range, dodging, cover and persistent regeneration.

`abandoned-mine-test` checks mine placement alongside stone circles, seeded tunnel layouts, both directions around the guard rooms, safe retreat, optional loot, and per-mine checkpoints.

The campaign title’s **Settings** controls volume, motion effects, text size and ABXY layout. Set **Motion effects** to 0% for a static threshold glyph. The threshold light, interaction prompts and map keep their visual cues with the volume muted. From the title or pause menu, **Settings → Controls** lists keyboard and gamepad bindings. Use **Rebind controls** to choose an action and review or cancel its proposed binding before it applies. While selecting a new input, press the controller’s current Back button twice to cancel. A single Back press cancels capture for a keyboard combat binding. In the district field menu, use L1/R1 or the bracket keys to switch between Inventory, Character, Journal, Evidence and Map. The right stick or Page Up/Page Down scrolls long pages.

`campaign-profile` runs uncapped in a native Mac window and logs frame intervals, rendering counts and the floating-origin hitch to `build/campaign-profile.log`. `dawnfire-profile` walks the current opening and measures repeated populated crossings with checkpoint writes. `arcade-pacing-test` plays three whole runs with deterministic steering and draft choices, and `arcade-profile` renders the Crown and overtime samples. [Performance workloads and results](PERFORMANCE.md)

Run the Mac budget workloads serially at 1280 × 720, with Compatibility and no competing graphical benchmark. Keep the Mac unlocked and let the Arcade profile window keep focus through the two measured windows. Save distinct output files when taking repeats.

```sh
python3 tools/run.py campaign-profile -- --scenarios=checkpoint_long_control,checkpoint_long --start-minute=1075 --fps-cap=60 --vsync
cp build/campaign-profile.log build/checkpoint-profile.log
python3 tools/run.py campaign-profile -- --scenarios=atlas_pan,atlas_zoom --fps-cap=60 --vsync
python3 tools/run.py dawnfire-profile
python3 tools/run.py arcade-profile
python3 tools/run.py mac-budget-check --campaign build/campaign-profile.log --checkpoint build/checkpoint-profile.log --hush build/dawnfire-profile.log --arcade build/arcade-profile.log
```

Repeat a log flag to compare runs, or use `arcade-profile --render-history` for continuous Arcade rendering. The Arcade gate requires foreground focus metadata from the current profiler. An unfocused capture retains its intervals and reports incomplete evidence. The long checkpoint gate requires a matched control and six successful writes with at least 10,000 explored cells. Each frame from dispatch through confirmed publication has a 33.33 ms budget. Add `--checkpoint-reveal` to the campaign scenario arguments to add one explored cell before each scheduled save. The budget check reports omitted workloads and keeps exact p95 values. Exit code `1` means a measured investigation threshold was exceeded. Exit code `2` means evidence was incomplete or a gameplay check failed. A passing subset covers the named logs only.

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

Debug shortcuts and emulation are available in debug builds. Ordinary keyboard and mouse controls remain available. Under `~/Library/Application Support/Godot/app_userdata/Embervale 2/`, the campaign uses `campaign_saves`, the standalone receipt demo uses `saves`, and settings are shared in `settings.json`. The QA-local directories and settings file use a `qa_` prefix.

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

Run Android exports and device scenarios sequentially because closing the headless editor can restart its ADB server. `tools/android.py` installs the QA APK on the selected ARM64 device and saves a current-run report, logs and campaign screenshots under `build/`. It uses the isolated **`org.embervale.sequel.qa`** package. The campaign scenario sends Godot controller events through the normal input route to exercise title focus, button hints, movement, aim, map zoom, pause and manual saves.

Allow several minutes for the first campaign scene on a software-rendered emulator while OpenGL ES shaders compile.

For a dedicated test device, `python3 tools/android_lifecycle.py --serial DEVICE_SERIAL` creates an ordinary-app journey, checks Android Back and Home, and verifies checkpoint recovery after a process restart. It installs the release APK over the debug APK using the same certificate and captures the release load list and the resumed journey. Existing slots are retained.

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

The Bell Warden, gate ogre, burial guardian, Arcade champions, Varek and the Listener have their own animated models. [Campaign boss credits](assets/bosses/campaign/PROVENANCE.md) · [Arcade champion credits](assets/bosses/arcade/PROVENANCE.md) · [Story model credits](assets/bosses/story/PROVENANCE.md)

Scenery includes KayKit forest and dungeon assets, Kenney buildings, Quaternius props and the draft mule, and materials from Grab3D and Stylized Textures. Source records and licences are under `assets/scenery/`. SpritePilot's environmental loops are recorded in `assets/audio/PROVENANCE.md`. The procedural environment geometry, icon, remaining textures, sound synthesis and writing are original project content. Barlow and Crimson Text are bundled under their SIL Open Font Licenses in `assets/licenses/`. Godot and Android runtime components retain their upstream licenses. There is no imported art from the inspiration games.

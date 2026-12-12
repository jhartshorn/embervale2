# Embervale Story Mode

## First steps

Speak to Mara, then look for two rings in the well south of the fruit stall. Press **J** and open **Keeper’s notebook** to follow a clue or **Keeper training** to see your next lesson. The [guide to the keeper’s journey](KEEPER_JOURNEY.md) covers the lamp, the new encounters, the rescue and the playable endings.

## The story and its scope

Mara and her brother Iven have a signal at suppertime. He knocks twice and she answers once. When the missing keeper’s knock comes from the well, the player follows his tally and lamp into the Hush. Its Flood Warden once guided lost travellers home. Now it’s bringing back the drowned, with the sea at their heels. Iven holds the arch while the player saves Tidewatch and opens a safe route for the water.

Target **3–5 hours** for the main quest on a first playthrough, including travel and ordinary combat retries. Keep one current objective. Each act gives the player a reason to take the next road and something to see change when they arrive. Keep optional favors, exploration and gear preparation available throughout. The story is the same for Fighter and Mage.

| Act | Required journey | First-playthrough target |
| --- | --- | --- |
| **The Absent Keeper** | Read Iven’s last tally at Alder Bridge, take his lamp through the Sunken Fane archive and cross the marsh to reach him. Return to the coast and warn Captain Rusk before Tidewatch’s harbour floods. | 45–75 min |
| **The Drowned Come Calling** | Close Tidewatch’s shutter. Save the families at Mirecross, decide the fate of the causeway and reopen the forest feeder at Larchglass. Listen for Iven in the lamp. | 60–90 min |
| **One Knock for Home** | Secure Stillmere’s dam, clear the pressure gallery and check the lake at Reedharbor. Cross the Highwater arch, break the Flood Warden and bring Iven out. Answer his knock at the sluice and decide the fate of the crossing. | 75–135 min |

**Journal → Skip main quest text** keeps the gold markers, action prompts, combat warnings, the Mirecross decision and the charter. **Show main quest text** brings back the short conversations, field messages and a brief reminder below the current objective. Each journey remembers the setting at its next checkpoint. Optional conversations remain available either way.

Keeping watch allows a return visit to the Highwater Hush. Retiring the crossing permanently bars the arch. **Decide later** leaves both options open. After the choice the Journal and guide lead to the first watch or Iven’s last walk. You can still take the exit. After the walk, knock twice at the inn and set the third place in the Guest Loft. Choose **Journal → Read the ending** at any time, even if you skipped the text.

Visit Mara and Captain Rusk to hear what happened afterwards. Find Iven on watch at the Highwater arch or, if he retired, back at Wayfarer’s Rest. He helps at the bread stall, takes his break by the well and returns to the inn for supper.

Both callings can take any route through the dungeons. Progress is saved by objective and location. Opening-era saves that already warned Rusk resume at the sea gate. Version-two journeys retain their current objective, and completed journeys keep their charter decision. A new journey starts with the whole expanded sequence.

## Overland routes and authored spaces

- Start with a close inn yard and a road that follows the river. The bridge is the first wide view of the valley. A ridge blocks the direct path to the Fane, and its visible switchbacks climb to a saddle before the road drops into the basin. Let the road reveal Tidewatch and the coastline beyond the Fane in stages.
- Pair elevations and silhouettes with opportunities to navigate. A bridge takes players into reed beds and footpaths, a rock face divides low road from pass, and a distant watchtower fixes the direction of the coast. Make mountains, deep channels and cliffs visibly impassable. Place shortcuts and loop paths where the terrain supports them, and give road junctions recognizable scenery and signs.
- Design the Sunken Fane around a flooded archive. The player follows wet floor marks to a dry survey stone, learns which lantern marks show a crossing, and has a clear way to leave. Use room openings and the sound of the arch to draw the player on. Keep the entrance route usable on the return.
- Give the Hush its own shape and paths. Preserve the threshold’s recognizable stonework, let distinct lamps break up the dark route to Iven, and reveal a glimpse of Tidewatch along the way. Provide a clear return path and allow retreat before meeting Iven. Carry landmark IDs across the physical pair while keeping collisions, paths, safe anchors and lighting specific to each space.
- Give later dungeons separate spatial ideas. The sea gate alternates elevated walkways with exposed tidal chambers. The headworks puts the player above and below the same sluice so that the final mechanism makes sense. Each offers a readable exit, safe checkpoint and something unique to discover.

## Exploring away from the quest

Look for a forked red ribbon beside the road. The first one is just past the fruit and bread stalls at Wayfarer’s Rest. Follow the stones to the little mill and use **Interact** (E by default) to free its sails. A gold knot replaces the ribbon. Each of the twelve sites changes when you help, including the fen lanterns, forest pigeon loft and glassworker’s orrery. Revisit a site to read its story or open **Journal → Wayside notes**.

The minimap marks your objective with a gold dot. Beyond the rim, a gold arrow points straight towards the objective. A gold diamond appears above the person or place only while the target is on screen. Choose your own route around obstacles. A road or bridge can take you away from the arrow for a while. From Saltfen to Reedharbor, the upside-down lamp from Iven’s tally hangs over the next outdoor control.

Press **J** or choose **Journal** from Pause. **Hide outdoor guide** hides the quest card, gold diamond and minimap marker for the current session. Nearby actions still appear and the guide returns in dungeons. Choose **Show outdoor guide** or use Continue to bring it back outdoors. Restoring a site saves the change immediately and keeps your existing checkpoint, main objective and regional stories. Older saves start with an empty notebook.

The ten original settlements have individually placed yards, goods and signs of local work. Look for the nets and smoking racks at the water, grain sheaves at Windmere and glazed bottles in the desert. The river crossings, Ashspine Pass lamps and Sunken Fane use the same copper and masonry details. The worn road edges, dunes, cliff seams and water patterns stay in place as the terrain origin shifts.

For maintainers, the twelve sites, texts and trail origins live in `src/game/authored_keepsakes.gd`. Their physical changes live in `authored_waysides.gd` and `authored_wayside_art.gd`. The routes, settlements and discoveries have fixed positions. Ground cover and wild trees use repeatable placement based on habitat, slope, water and road clearances. Each 32 m tile samples the live terrain triangles. At most 25 tiles are present at once. Trunk collisions stream with their trees, and the foreground canopy fades around the player. Turning off motion effects stops wind, flights, waves, mill sails and moving wayside parts.

## A day in Embervale

The journey starts at **08:00**. One minute passes per second of active play, making a day 24 minutes long. Menus and conversations pause the clock. Choose **Journal → Wait for a while** outside a dungeon and clear of nearby threats to advance one hour or jump to the next morning, midday, evening or night. Waiting saves the new time at your existing checkpoint. If the save fails the clock stays put. Saves from before the clock was added resume at 08:00.

Try these stops on a first visit.

- **Wayfarer’s Rest** — Follow the hens past the fruit stall, find Mara by the well at lunch or climb the stairs on the right inside the inn. In the loft, look under the pillow and read the guest book.
- **Alder Bridge and Ashspine Pass** — Watch the mallards upstream, then look for ibex on the shoulder of the pass. At Larchglass Grove, approach the deer slowly. Animals scatter when startled and seek shelter during rough weather.
- **Tidewatch** — Check the auction book on Fish Row, then see who’s sitting on the fishmonger’s crate. Follow the cobbles down to the middle pier. Press **Interact** at the brass spyglass to watch the boats. Move or press **Interact** again to step away. Cross the ramp to the west pier and ring the little bell at the lighthouse.
- **Windmere and Glasswell** — Visit the working mill or the glasshouse. Approach the front door, press **E** or the displayed Interact button, then follow the brass diamonds to objects you can examine. Return to the mat on the near side of the room to leave.
- **Dunewatch** — Walk between the two watchtowers at dusk. Wait overnight to see the watch patrol and catch a change in the weather. Fronts cross the valley from the west. A downpour in the lowlands can arrive as blowing sand in the desert or snow in the high country. The sky, ground, local sounds and some conversations respond to the change.

All 38 room visits are optional. The atlas keeps your outdoor location, the main guide steps aside inside and leaving puts you back at the same doorstep. Continue uses the last campaign checkpoint. Nobody needs to be woken or caught during business hours for a quest.

### Hollowed on the roads

Daylight scouts carry half their normal health. Some stay on the verge while others move across the road. Night lasts from 20:00 to 06:00 on the valley clock. Hunters have full health and can approach in staggered pairs. A group heads to a fixed point ahead, then needs sight of you to give chase. You can change course, sprint away or take shelter at settlements, bridge approaches and survey stations. These patrols stay outside buildings and dungeons.

- Track displacement across terrain shifts. Try a first crossing after 48 metres by day or 22 metres by night. Subsequent intervals are 92–111 metres by day and 59–78 metres by night. Retry after 48 metres if a crossing missed the player. At half health or below, allow 24 extra metres between night encounters.
- Trace bends on the road network before selecting hidden, dry ground. Keep new enemies at least 24 metres away by day and 27 at night. Allow up to three daytime and eight nighttime actors. At most two receive search orders at a time. Others can join a fight by sight.
- Save wounds and replacement times at checkpoints. A defeated scout can return after 20 seconds and a night hunter after eight. Dawn and dusk each renew the incoming roster. Night wounds persist across midnight.
- A defeat restores one HP. Six quiet seconds restore one HP and recovery continues every four seconds, including in homes. A successful town rest restores health and combat resources in full.

Run `python3 tools/run.py test-all authored-travel-test authored-patrol-ledger-test` on Mac. The travel replay uses the road network to repeat the same walk with normal movement and no combat input. It measures distinct pursuers within 14 metres, attack windups, peak nearby enemies, longest gap and lowest health. A separate opening encounter uses the Mage’s staff and checks the inn, journal, corpse cleanup and shelter at Alder Bridge.

### How the living world runs

- The saved valley clock is separate from combat ticks. Waiting changes the valley clock without simulating combat. Weather follows a repeatable sequence with position and biome adjustments. Lighting and ambience fade between conditions. Turning off motion effects suppresses falling weather and decorative swarms while the forecast and ground changes remain visible.
- The 29 residents in ten settlements have authored work, break and evening stops. Five watchkeepers have overnight rounds. Schedules and dialogue derive from the time of arrival. The game updates the nearby town at five decisions per second, interpolates the walkers and keeps interaction prompts attached to their models.
- Tidewatch has four moored skiffs and five working boats. Relighting Brine Head brings Iona’s brother home under matching sails. Two shared meshes draw the fleet. The boats and the lighthouse stop updating when you leave the harbour or switch off motion effects. Nell and Tobin leave the docks when Rusk sounds the warning and return after you close the shutter.
- Ten animal species live across eleven habitats, with 20 fixed family sites and additional groups on suitable ground. A maximum of five families share cached species meshes. Wildlife uses short terrain and obstacle checks without blocking player movement.
- The room catalogue pairs each doorway with four furnishing groups and two readings. Only the occupied room is built. Outdoor streaming pauses while inside. The surface uses one window batch, up to four local porch lights and a weather batch capped at 1,900 instances.

## Dungeons and Hush crossings

Follow the lamps, look for openings across the water and use the floor plan to pick a route. Entering a marked room or defeating its guard advances the objective automatically. Use **Interact** to take the lamp, operate the shutter or sluice, read the survey, speak to Iven and travel between areas.

On both maps, a bar with short posts across a passage marks a closed gate. It disappears when the gate opens. On a crowded floor plan, follow the short gold line from the objective symbol to the landing.

| Place | Route and fights | Alternative route or way out |
| --- | --- | --- |
| Sunken Fane | Follow the west lamps to the survey stone and take Iven’s lamp. Follow the marks east, defeat the archive guard and clear the arch approach. | Circle the rubble through the outer cloister. Reach the archive along the balcony or from the east gallery. The raised grate opens the loop back to the stairs. |
| The first Hush | Defeat the marsh wraith and the guard at the ruined bell. Cross to the keeper’s beacon and fight the Drowned Watcher. | Take the bent bridge or follow the reeds past the candle island to approach the bell from behind. Iven’s reflection leads back to the Fane stairs. |
| Tidewatch Sea Gate | Clear the forebay, close the shutter and cross the wooden piers to the spillway guard. | The cargo jetty joins the piers halfway across. The west walk also reaches the spillway. Reading the survey opens the service ladder. |
| Stillmere Pressure Gallery | Clear the intake, fight the bridge sentry and defeat the wraith at the far floodgate. A charger guards the outlet deck. | Turn north on the intake bridge. Step into the side bay to dodge a jet. At the last basin, cross the island or take either rim. Climb the ladder to leave. |
| Highwater Hush | Follow the sunken choir into the Drowned Court, cross the watch platform and defeat the Flood Warden. Speak to Iven and leave together. | The narrow catwalk and the ruined arcade both lead to the glowing dial. The watch platform opens the refuge and a shorter return past the east landing. |
| Highwater Headworks | Cross the high deck to the arch. Descend to the lower deck, defeat the ogre and open the upper sluice. Return to Iven for the charter decision. | The gantry overlooks the waterwheel. Take the west switchback or descend from the arch and cross the weir bridge. |

See the [Mac walkthrough and asset notes](DUNGEON_REVIEW.md) for the camera views, route checks and sounds in each area.

Each guard restores half a heart on defeat. Both wards telegraph attacks on the ground. Dodge the warning and strike while the core is exposed. Health and combat resources refill before and after each ward.

The Flood Warden echoes the family signal. After its first shield breaks, watch for **1/2** and **2/2**. Move out of each marked area, then attack the open core. Both surges get their own warning, even if you miss an opening. You can play with the sound off.

At the final wheel, a single knock lifts the grille and releases the trapped lights. Disabling motion effects shows the drained room immediately. Loading a checkpoint restores the change without replaying it. Revisit the arch to see the two watch lamps or the iron bar.

After you open a service ladder at Tidewatch or Stillmere, the floor plan shows both exits. When your next objective is outside, the gold dot marks the nearer exit. You can still use either one.

Room victories and crossings save a checkpoint. If a write fails, use **Retry checkpoint** to keep the victory. Defeat or reloading restarts the current fight. Existing saves keep their objective, area and charter choice. A former puzzle objective now leads to the corresponding fight or crossing.

## Regional atlas

**World** fits the terrain explored so far. Outdoor travel clears a soft circle of roughly 60 m around each visited 8 m cell. The checkpoint stores those cells in survey coordinates so reloading a journey or loading new terrain keeps cleared ground in place. Roads, rivers, buildings and ordinary place names stay hidden in black areas. Looking up a quest or panning the map reveals no terrain.

The gold main quest dot and lilac regional story dots mark their interaction points. A quest inside a dungeon uses the surface entrance on World and the current objective on the floor plan. When a destination falls outside the sheet, the key gives its bearing from the player. If the player has panned out of view, bearings point from the centre of the sheet. Choose **Nearby** to return to the player.

The 6.144 × 5.120 km chart includes about **24.2 km² of dry terrain** outside the perimeter belt, measured by sampling the terrain and water surface at 24 m spacing. It contains 28 authored roads and trails with a combined centreline length of approximately 31.1 km. The map uses Vvardenfell as a reference for the variety of landscapes and communities. [Morrowind developer interview](https://tesarchive.wordpress.com/2001/06/22/rpg-vault-morrowind-developer-qa-1/)

| Region | Settlements and landmarks | Travel |
| --- | --- | --- |
| Saltfen Mire | Mirecross has reedcutters and raised timber houses. The Saltfen Causeway has old ferry posts. | The causeway threads between flooded peat hollows and joins the forest road. |
| Larchglass Forest | Briarstead’s timber roofs and resin workers mark the forest road. The grove preserves its flood marks. | The upper and lower roads divide around the slopes and meet again toward Brackenfold. |
| Bracken Hills | Brackenfold has ochre stone houses and sheep terraces. | Windbreak walls show the way to the plains or Stillmere’s west shore. |
| Windward Plains | Windmere’s pale barns and mill serve the open wagon road. Bellwether Tor marks the approach. | Take the northern road toward Highwater or follow the west shore around the lake. |
| Stillmere | Reedharbor has blue-grey roofs, a landing and a sounding station. Stillmere Outlook sits above the other shore. | The lake has roads on both shores with northern and southern connections. |
| Saffron Desert | Glasswell has clay walls, copper well fittings and a glassmaker. Dunewatch has a sandstone watch and caravan banners. The Broken Sundial stands in the dunes. | The salt road winds around ridges and joins the coast road at the frontier. |
| Highwater Uplands | Highwater has slate buildings and a gaugekeeper. Highwater Headworks houses the final sluice and arch. | The upper road curves through graded switchbacks between mountain shoulders. |

A steep mountain rim closes the north, west and east. The Saltwind Sea closes the south. The world boundary has continuous collision behind these natural barriers. Settlement groups, foliage, terrain and water load around the player so distant regions stay inexpensive while the player travels.

## Optional regional stories

Stories begin with residents or the Tidewatch crew. Their current clues are in the Journal, with an atlas view for the selected story. The minimap continues to track the main quest. Stories remain available after the charter.

| Story | Starts with | What you do and what changes |
| --- | --- | --- |
| The Missing Rung | Nole Reedcutter in Mirecross | Find and replace the missing pin at Saltfen so the punt has a secure high-water tether. |
| A Living Boundary | Sella Ashhand in Briarstead | Verify the old Larchglass survey and decide who can see the corrected boundary. |
| Wind Holds the Road | Jori Wheelwright in Windmere | Recover a bell clapper from Brackenfold and restore Bellwether’s wagon shelter signal. |
| The Cold Shift | Suri Glazier in Glasswell | Read the Broken Sundial and settle on a firing time with Dunewatch’s caravan watch. |
| A Knot at the Outlook | Kest Netmender in Reedharbor | Follow a clue from the lake’s western shore and return a lost net weight to its drying rack. |
| Voices of the High Road | Ina Gaugekeeper in Highwater | Recover a register at the Headworks turnout and restore the names to the watch memorial. |
| Brine Head | Iona at Tidewatch | Relight the headland signal and learn the sheltered shore trail. |

### Four trips along the trade roads

**Journal → Regional stories → Roadside leads** shows where to begin. Select a lead and choose **Show on atlas**. Opening the map leaves the story unstarted. Use the Journal clue to find the right person or object and look for the **Interact** prompt nearby. Each successful step saves your progress and position at the site.

| Story | Start | Follow the road |
| --- | --- | --- |
| The Last Graft | Thornapple Press on the Saltfen road | Carry a graft to Orra’s Cloister. Plant on the west side for travellers or the sheltered east side for future cuttings. Orchard lane crosses the saddle to the Alder road. |
| A Channel of Blue | Mosslight Kilns northwest of Mirecross | Take the southeast fork north to Hewn Pine Camp, then mend the channel at Rainvault Aqueduct. Continue north to the dam road. |
| A Light for the Shoals | Gullfire Beacon on the lower coast road east of Brine Head | Find Lale at Sunspoke Court. Raise the lens from Prism Quarry with the winch, then go back to light the beacon. The upper end of the cart road joins the Dunewatch salt route. |
| Before the First Frost | The Star Ring on the upper road west of Highwater | Take the warning west to Edda at Cloudfold. Read the dial again for a forecast an hour ahead at the fold. |

Hewn Pine and Sunspoke offer rest and a checkpoint even if you have yet to take an order. The road from the forest crossing to the dam junction takes 824 m, down from 1.91 km via Briarstead. The new inland connection from the coast to the salt road takes 968 m, down from 1.80 km via Dunewatch. The old routes remain open.

See the [ranked shortlist](VALLEY_LOCATIONS.md). Run `python3 tools/run.py authored-trade-test` on Mac for site access, story interactions, the two planting outcomes, checkpoint recovery and the Star Ring. It skips journeys between sites. The campaign and travel suites check the wider network and patrol pacing.

## Pacing replay

From the repository root, use the same local Godot binary as `tools/run.py`.

```sh
build/tooling/Godot.app/Contents/MacOS/Godot --headless --path . --fixed-fps 60 --script res://tests/authored_pacing_replay.gd
build/tooling/Godot.app/Contents/MacOS/Godot --headless --path . --fixed-fps 60 --script res://tests/authored_pacing_replay.gd -- --mage
python3 tools/run.py authored-campaign-test
```

The timing replay starts a fresh journey from the title, walks at normal speed and uses ordinary attacks against guards and wards. The replay driver follows the road network and dungeon paths independently of the quest marker. It checks that the final charter can be reloaded. It reports active time, overland and interior movement, and reading of dialogue and visible feedback at 180 words per minute. Loading and optional stories are excluded. A separate first-play session is needed to measure exploration and combat retries.

The timing results below predate the combat and route changes.

| Required route | Distance walked | Active time | With estimated reading |
| --- | ---: | ---: | ---: |
| Previous handcrafted campaign, `84cc086`, Fighter · Watch | 5.73 km | 18:27 | 20:32 |
| Expanded overland route, Fighter · Watch | 13.13 km | 42:03 | 46:44 |
| Expanded overland route, Mage · Retire | 13.13 km | 42:03 | 46:42 |
| Dungeon and Hush trials, Fighter · Watch | 13.07 km | 42:20 | 55:30 |
| Dungeon and Hush trials, Mage · Retire | 13.07 km | 42:23 | 55:31 |

The two trial replays completed and saved their charters after 180 interactions each, with no combat retries. The surface distance stayed at 11.83 km. The reflection, ladder and catwalks cut 62–67 m from total walking despite the new encounters. About 13 minutes of the latest result are estimated reading time. The 3–5 hour first-play target remains open. Both replays used known solutions. Blind discovery time remains unmeasured.

Six separate Mac replays started from their respective settlement checkpoints after the charter. They completed the stories through walking and interaction and recovered each outcome through Continue.

| Optional story | Distance walked | Walking time |
| --- | ---: | ---: |
| The Missing Rung | 1.03 km | 3:16 |
| A Living Boundary | 0.54 km | 1:44 |
| Wind Holds the Road | 2.47 km | 7:53 |
| The Cold Shift | 2.02 km | 6:25 |
| A Knot at the Outlook | 4.35 km | 13:51 |
| Voices of the High Road | 0.92 km | 3:01 |

The total is 36:10 across separate starts. It excludes travel between starting settlements, reading and time spent deciding. The forest replay took the quiet outcome. The native keyboard checks also exercised the public choice and retry after a save failure.

## Mac verification

Before the map changes, the combat and route replay passed 1,034 checks on Mac. The replay walks through the dungeon rooms, exercises alternate approaches at the Fane, Tidewatch and Highwater, checks exits on return visits and runs both callings through their respective charter decisions. It stages some overland journeys. Use the separate pacing replay for continuous travel.

### Earlier builds

Before the dungeon redesign, the authored campaign suite passed all 1,582 assertions and the shared combat suite passed 233. Checks included both endings, ward defeat and checkpoint recovery, retreat and re-entry, save retries, and version-one through version-three saves. Adversarial review exercised the new mechanisms and keyboard use at 800 × 450 and 140% text. The Guardian pass isolated overlapping Hush plaques. The IGN pass found that the combat panel could cover the objective and helped refine the Warden clue. The Famitsu pass exercised unsafe dispatcher settings, rewind and reload. It found that unsigned forecasts reset on reload, which the forecast now explains. The independent Sea Gate replay also worked through both forecasts using the visible rules.

The prior expanded-world build sampled 2,938 foreground frames on an Apple M1 at 1280 × 720 across the opening, road crossings, settlements, atlas and Stillmere intake. Average rates were 59.9–60.4 FPS with a 60 FPS cap. The pressure gallery intake averaged 60.0 FPS with a 19.74 ms 95th-percentile frame interval. One nearby atlas interval reached 51.69 ms. The two road samples remained grounded and retained nine live terrain chunks. This was a spot check of fixed scenes and short traversals. Long-session residency remains unmeasured.

The dungeon build sampled another 1,320 foreground frames on the same Mac and resolution. The Fane, Sea Gate dispatch and Stillmere delivery averaged 60.0 FPS each. The Highwater Hush ward sample averaged 58.7 FPS with a 19.14 ms 95th-percentile interval and four intervals above 33.33 ms. That fixture reached active combat during 391 of its 600 frames. The timed headless replays also reported Godot resource warnings at shutdown, as the prior expanded build did.

### Outdoor detail and exploration

Three rounds of independent simulated review used private Mac saves, keyboard journeys, fixtures and native captures. The IGN review led to a clearer fork in the ribbons, a Journal shortcut on discovery and more distinctive river landmarks. The Famitsu review found passable market counters and inconsistent trunk collision. The Guardian review found clipped Journal entries and motion that persisted with effects disabled. Follow-up checks covered the last note at 800 × 450 and 85% and 140% text, all eleven regional residents, the twenty-point shore walk, and walks into the orchard, roadside and wild trees.

The outdoor build passed all 1,684 campaign checks and 108 terrain checks. The Fighter replay reached the Watch ending and reloaded the charter after 180 interactions and 13.07 km. Its 42:20 active time and 55:30 with estimated reading match the earlier route. Optional waysides add no required journey time. A native run used fixture placements and normal interaction to restore all twelve sites. The campaign checks approach each one on foot from its ribbon, exercise a failed save and reload the notebook through Continue.

A first native profile exhausted the Compatibility renderer’s instance buffer during repeated changes of area. Sharing two wind materials across the vegetation window eliminated those errors in a repeat run. On the M1 at 1280 × 720 with a 60 FPS cap, 18 samples covering the opening, short walks at Alder Bridge and Mirecross, both atlas scales, eight towns, four wild landmarks and Stillmere’s pier averaged 59.6–60.3 FPS per sample across 2,758 foreground frames. Both walks stayed grounded with nine terrain chunks. The slowest frame was 48.85 ms at Reedharbor, the only interval over 33.33 ms. These are short samples excluding area loads and fixture travel. Long sessions, physical controllers and uncoached exploration remain unmeasured.

### Residents, wildlife and interiors

Run the Mac checks from the project root.

```sh
python3 tools/run.py test-all authored-harbour-test authored-fleet-test authored-almanac-test authored-routines-test authored-wildlife-test authored-living-test authored-campaign-test campaign-terrain-test
python3 tools/run.py authored-living-profile
python3 tools/run.py authored-harbour-profile
```

The two native profiles use isolated saves. Keep the window in front. The living profile covers the inn market in clear weather, a storm and night mist, snow at Highwater, blowing sand at Glasswell and three interiors. The timer reports first draw after room entry separately from settled frame intervals. The harbour profile samples Tidewatch’s fish market and quay, then the full fleet by day and night through the spyglass.

Three rounds of independent simulated review used Mac playbacks, isolated saves and in-game stills. The IGN reviewer found grass through the inn floor, blown highlights in pale rooms and a missing Journal hint. The Famitsu reviewer found residents taking the door prompt at the mill, Sounding Room and East Watch. The Guardian reviewer found clipped readings, an overlapping post-quest status and an inaccessible route to Journal from Pause. The changes level the inn, rebalance the room lights, shift work and evening stops and keep menus and readings navigable with enlarged text. All 64 readings were checked at 800 × 450 and 1280 × 720. An injected controller sequence verified the compact Pause, Journal, Wait, reading and exit flow at 720 × 405 and 140% text. Physical controllers and long, uncoached sessions remain untested.

All six suites passed 2,705 checks in total. The living and routine suites cover 75 route segments, night posts, dialogue and weather, every doorway, 64 readings, walking inside, checkpoint safety, time rollback, returning to the same doorstep and large text. A complete Fighter replay reached the Watch charter after 180 interactions, 13.07 km and zero combat retries. Its 42:20 of active play and 55:30 with estimated reading are unchanged. The 3–5 hour main quest target remains open. The accelerated tests now let the audio mixer release its final Ogg playback before shutdown.

On the Apple M1 at 1280 × 720 and a 60 FPS cap, the same 18 outdoor and atlas scenarios as the outdoor detail build averaged approximately 59.84 FPS across 2,756 foreground frames. The previous run averaged 59.98 FPS. Three intervals exceeded 33.33 ms, at the opening (117.17 ms), the Mirecross origin shift (64.80 ms) and Saltfen Causeway (63.89 ms). The earlier build recorded one. Both walks stayed grounded with nine live terrain chunks. The slowest scenario’s 95th percentile was 27.06 ms, previously 28.93 ms. Short samples cannot establish the cause or frequency of individual hitches. Runs that lost window focus were excluded because gameplay pauses in the background.

The complete eight-scene lighting profile averaged 59.8–60.1 FPS per sample over 1,440 foreground frames, with one interval over 33.33 ms. It measured 170 ms from entering The Red Apron to the first drawn frame. The room now shares the outdoor fog and shadow shader variants, with fog starting beyond the floor. Two follow-up launches with direct room entry measured 10.5 ms and 10.4 ms on that first draw. The subsequent profile attempts lost window focus before all eight scenes finished. Driver cache state was not controlled.

### Tidewatch harbour

The harbour replay walks all three piers, rings the lighthouse bell and looks through the spyglass. It checks that the marker stays on Captain Rusk as the replay driver finds its way back inland along the boards. It starts return walks behind cargo and at the edge of the boards after a water rescue. A sprint checks the turn behind the lighthouse. The fleet replay samples each course through a complete circuit, checking the water under the hulls, steering, traffic spacing and clearance from moorings and decks.

The original harbour build went through three rounds of independent simulated review on Mac using movement inputs, isolated checkpoints and native captures. The IGN review caught a minimap marker over open water. The Famitsu review found that the guide could send a rescued player back into the sea and that sprinting round the tower could carry them off the plinth. The Guardian review found blocked routes behind cargo and a clue that relied on colour. That build added a return route along the boards, a rope rail at the tower and a clue from Iona identifying the matching forward sail. The replay still tests the return route. Players now choose their own way ashore.

A foreground run of `python3 tools/run.py authored-harbour-profile` at 1280 × 720 on an Apple M1 with Godot 4.7.2 Compatibility and a 60 FPS cap gave these results.

| View | Frames | Mean FPS | 95th percentile interval |
| --- | ---: | ---: | ---: |
| Fish market | 180 | 60.0 | 17.07 ms |
| Middle pier | 180 | 60.0 | 19.41 ms |
| Full fleet by day | 180 | 60.0 | 19.19 ms |
| Full fleet at night | 180 | 59.9 | 19.03 ms |

The original quay averaged 60.0 FPS over 150 frames with a 19.89 ms 95th percentile interval at the same map coordinates. The deck is now closer to the water. The slowest of the 720 frames in the final profile took 21.08 ms. An earlier, wider pass saw individual intervals of 36.21 ms at the market and 49.58 ms beside the tower. These short samples exclude loading and any interval measured while the game window was in the background. Other terrain and texture changes landed between runs.

## Milestones and acceptance

1. **Opening greybox.** Walk the continuous inn, river, ridge and coast route. Follow the main quest through one fixed dungeon and Hush crossing. Check road grades, bridge approaches, mountain collision, two-direction traversal, landmark cues, controller interaction, objective changes and save recovery in each space.
2. **Opening art and exploration.** Establish the terrain and architecture palette, dock silhouette, river basin, switchback views, interior lighting and Hush sound. Add a regional story and a return loop. An uncoached player should find the next road from signs or landmarks, identify the purpose of the Fane, and explain Iven’s warning after reporting it. Run the adversarial review on a playable build and address findings before extending the route.
3. **Full critical path and regional expansion.** Author the sea gate and headworks alongside their surrounding regions. Bring the required route into the 3–5 hour target and test completion with both callings, including detours, retreat, revisits, defeat and checkpoint recovery. Verify optional objectives never block the required route.
4. **World and performance polish.** Review each approach on foot from the normal camera. Check that terrain barriers read before players reach them, a detour reveals a new view or place, and the timeline of each quest stays clear after interruptions. Compare native Mac frame times, streaming stalls, peak and post-return memory, and save and crossing times against the existing campaign runs for matched workloads. Exercise the busiest hub, a chunk seam, a dungeon encounter, repeated Hush crossings and the longest continuous traversal. Review the release candidate with the adversarial panel.

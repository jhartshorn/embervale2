# Embervale 2 build status

**New journey** starts **Steal Back the Dawn** at Wayfarer’s Rest. Choose Fighter or Mage and optionally enter a seed. Defend the inn, evacuate the market and take the Sunken Fane’s lantern into the Hush to rescue Miri. Her father Varek has stolen the Dawnfire. Either Nessa’s fort or Thornrest can lead you to him at the Pale Court. Who you help shapes the struggle for the fire and the four possible endings. The original receipt, overland and coastal entries remain under **Advanced → Prototypes & demo**.

## December campaign and Arcade priorities

| Area | Player-facing change and verification |
| --- | --- |
| First journey | Calling and provisional seed selection precede confirmation. The alarm fight introduces quick attack, guard and recovery. The legacy and current opening replays use their own routes. |
| Playable campaign scenes | Volunteers can take a rescue trip. Mend Thornrest’s road with the lantern or escort families. Stop the Crown with Varek, by pulling the lever yourself or from the service walk. |
| Combat through dusk and the fort | Shelter, supplies and the ogre’s slam radius are easier to read. Both callings defeat the Warden and Nessa’s raiders with starter weapons in routed Mac checks. |
| Controls and text | Title and pause menus have a controls reference and a rebind preview with cancellation and reset. Map annotations scale with the interface. Saved preferences retain a verified previous copy. |
| Calling progression | Attribute previews show live effects and breakpoints. Driving Shove and Quick Ward equip from Character after warding the inn. The ferryman and innkeeper offer optional preparation. |
| Valley exploration | The Bracken Stones search can start at Alderbrook or the ruin. Two seeded paths and an authored fallback around an older mine were walked with ordinary input. The restored lamp and Emberbound reward survive reload. The Alderbrook shift-kit lead then tracks a discovered mine and publishes the supplies and gallery together. |
| Rescue and endings | The Journal recaps the current task and offers Miri’s shortcuts. The arch shows who can cross and who could stand watch. Catch the stolen flame and carry it to the release wheel before deciding the crossing’s fate. |
| Performance | The Mac profiles measure the night inn, streaming, atlas, populated crossings and Crossfire through the Crown. Frame and transfer budgets, settings and reproduction commands are in the performance record. |
| Checkpoint recovery | History groups by journey and keeps manual saves accessible. Loading validates the new landing before releasing the live session. A test library with 70 checkpoints across six journeys took about 18 ms on its first listing and 14 ms at warm p95 on Apple M1. |
| Arcade replay | Crossfire adds a warned danger lane. A late draft evolves a spell in one of two directions. Retry Seed preserves the challenge and loadout, and settlement stores comparable records. Three full scripted runs defeated the Crown and verified reward publication. |

### Steal Back the Dawn playthrough checks

The main quest went through three simulated review rounds on Mac. The first exposed repeated relay chores and unclear rescue costs. The second found optional map pins pulling the player away from people in danger. The last caught a stale objective at the Court and a default confirmation that could seal the crossing on a repeated input. The confirmation now defaults to going back.

- Both reference seeds and generated seed `A186FA44` completed the walking route from the inn and back. These scripts stage the two fort kills. Separate fresh journeys used the fort escort and Miri’s shortcuts to reach all four endings, then checked the inn report and reloaded the result.
- `market-rescue-interaction-test` passed 236 checks across both callings. It switches the guide between market groups, sends the volunteers for a second group and brings Miri and Tavin home.
- `dawn-trails-test` passed 118 checks starting at a staged rescue checkpoint. It goes through Thornrest alone, uses both shortcuts, stops the Crown from the service walk and verifies that a repeated confirmation leaves the crossing undecided.
- Native 1280 × 720 previews at 140% text covered the market, Journal, Court, final choices and reunion. The replays use scripted input. First-time player pacing and physical controller comfort still need observation.

### Earlier Mac build verification

All 57 headless Mac test modes passed across isolated runs. The road replay passed 424 checks across both reference seeds and 178 on the generated seed `A186FA44`. Four fresh ending replays passed 763 combined checks. The receipt and Hush replay passed 491 checks, and the structural route sweep passed 299,278 checks over 2,048 seeds. The locally signed Mac package launched, and its packed game data passed clean setup and load checks against copied manual and legacy checkpoints.

Three independent review rounds exercised regular keyboard input, synthetic gamepad and touch-menu input, and native layouts down to 960 × 540. The resulting fixes keep the first battle instruction and primary actions visible, equip the chosen technique, and clarify which neighbours cross or stay on watch. Mac scripted replays provide the route and combat evidence. Uncoached player pacing, physical controller behaviour and Android remain unverified for these changes.

[Development plan](DEVELOPMENT_PLAN.md) · [Mac workloads and budgets](PERFORMANCE.md)

## Unified opening surface

Wayfarer’s Rest, Mere’s End and the Sunken Fane approach share the campaign terrain grid, water, collision and scenery. The seed places the opening sites and crossing approaches, and the route and atlas use their campaign coordinates. Walking across the valley keeps the same traveller and camera. The receipt investigation and scheduled wagon continue on the campaign clock, including while the opening sites are outside the streaming window. Legacy opening saves retain their landmark placement and recover to campaign terrain.

Mac checks covered 12 traversals in and out of the opening area with no world swaps, boundary checkpoints or airborne ticks. The receipt and save replay passed 117 checks across both reference profiles. The full road story passed 237 checks and the Hush rescue suite passed 455. The seeded opening suite passed 5,061 checks across 256 layouts and two physical quest replays. The route manifest passed 299,278 checks across 2,048 seeds and two fallback recipes. The map suite verified that quest markers retain their generated positions after the opening sites stream out and the world origin rebases.

Two 1280 × 720 native Compatibility samples on Apple M1 passed the round trip. The 95th-percentile frame times ranged from 22.0 to 23.4 ms, with isolated worst frames up to 207.6 ms while headless replays were also running. A follow-up traced a repeatable 139 ms frame to waypost lettering entering the minimap render. With the atlas drawing its own labels and the player camera drawing the physical lettering, the same instrumented walk recorded a 62.1 ms maximum and p95 of 20.6–21.0 ms.

## Procedural countryside dressing

Between settlements, the primary campaign places flowering meadow patches, mixed woodland edges and rocky heath from the seed and global chunk coordinates. Roadside clumps follow the verge while keeping the travelled surface and existing site reservations clear. Dry glades and dusty shoulders use the existing terrain colour and texture passes. Low plants and wooden fences are cosmetic and share chunk-level instance batches. Low plants have a camera range that covers the corners of neighbouring chunks.

A matched Apple M1 sprint covered 156 m of the King’s Road and six chunk installs at 1280 × 720 in the Compatibility renderer. The 95th-percentile frame interval was 19.66 ms before and 19.71 ms after. Median draw calls rose from 82 to 91, and peak Godot static allocations held at 105.98 MiB. Median chunk-install frame time was 30.29 ms before and 29.44 ms after, while the slowest install rose from 39.21 to 44.20 ms. Both runs had occasional longer frames outside chunk installation. This is one matched Mac route sample.

Mac verification passed the campaign terrain (61 checks), scenic dressing (186), river valley (1,297), coastal campaign (843) and campaign asset (23) suites. Native captures used the normal gameplay camera in the Western Hearths, Eastern Holds and Pale Reach.

## Solid countryside rocks

Streamed boulders, outcrops and roadside stones use two rounded meshes with regional colours and moss. Each populated chunk owns one static body with a convex shape fitted to each rock. Rendered rocks and their physics load and unload together, including through floating-origin changes. King’s Road and existing site reservations remain clear. Every roadside wall run has an opening.

On Mac, the Mage stopped against a generated Pale Reach boulder, walked around it, and recovered to dry ground when loading a checkpoint inside it. The terrain suite passed 65 checks, including collider rebuilding and release after a rebase. The scenic suite passed 190 checks, including visual and collision bounds for both boulder shapes. The coastal suite passed 843 checks across six seeds, both reference story routes passed 237 combined checks, and the world atlas suite passed.

## Countryside clutter

Ten original models cover deadwood, woodland and bank understory, and traces of roadside travel. Hollow, uprooted and split trunks have different silhouettes and use fitted collision. Ferns and fungi collect around suitable timber or damp banks. Patchy stretches of the King’s Road have firewood, repair supplies or a bench with travel gear. Seeded placements vary the shapes, positions and angles, follow the slope, and respect route reserves and existing scenery.

Each occupied chunk combines all clutter into one mesh surface and gives solid props a shared physics body. The world atlas draws the same placements. Run `python3 tools/run.py countryside-clutter-test` for 45 Mac checks covering variation across two seeds, route clearance, grouped placement, rebase, fitted hulls and atlas rendering.

Mac coastal, terrain, scenic and atlas checks passed. Both story replays completed all 237 assertions. The runner flagged an atlas error when the player leaves the scene tree, which also reproduced on the baseline without the new clutter. Native captures used the normal gameplay camera in the woods, on the coast and along the King’s Road.

## Wayside clusters

Firewood racks, road repair kits and rest benches are the centres of distinct groups along the King’s Road. Each stop has its own pattern of solid rocks, layered verge plants and traces of use. The seed varies spacing and direction, and scrub changes with woodland cover and region. Where the shoulder narrows, nearby rocks, trees, routes and fence bands determine which companions fit.

Cluster members share the existing clutter mesh and physics body. A single untextured wear surface per affected chunk follows the terrain triangles and draws wood chips, wheel ruts or trampled paths outside the travelled road and fence band. The Mac clutter suite passed 52 checks. Terrain, scenic dressing, pathfinding and world atlas checks also passed. Wider views were captured with a temporary in-game review camera.

Three matched 1600 × 900 Apple M1 viewpoints added one to three median draw calls. The short stationary samples do not measure sustained travel or handheld rendering.

## Roadside hills

Seeded groves follow the slopes beside the King’s Road and side routes. Mixed copses, scrub thickets and stony banks use different spacing, heights and silhouettes. Smaller shrubs and rock fragments sit downhill of the trees. The open gaps between groups preserve sightlines to forts and wayside stops. Road shoulders fade sooner into grass on rising or wooded banks.

Grouped trees use part of the existing 65-tree chunk budget. Trees, shrubs and fitted rocks reuse the existing batches, materials and collision bodies. The placement uses the same settlement, fort, route and water reserves as other scenery and stays deterministic across chunk regeneration and rebasing.

The Mac terrain suite passed 104 checks. Matched Apple M1 samples at 1280 × 720 with the normal gameplay camera showed one to two more median draw calls and 2.1–2.6% more rendered primitives. On a 39 m Pale Reach walk, median frame time moved from 16.51 to 16.57 ms and p95 from 19.32 to 18.73 ms. These short runs sampled one seed. The 1600 × 900 screenshots used a temporary wider review camera.

## Streamed campaign art and audio

All four heartlands use separate terrain, roof, wall, foliage and light palettes. Streamed towns build cobbled lanes that connect to the highway, with timber inn floors and shared shell meshes. Wildflowers, woodland ground detail and rocky slopes follow the terrain and seed. Floors and walls at the four forts keep the original gates and shelter, with distinct banners and batches for each curtain wall. KayKit stonework and the approved paving carry through to the Pale Court and final relays. Varek uses a rigged KayKit figure. The coastal crossing uses a textured deck, batched railings and timbers, the harnessed wagon mule, and a depth-based shore wash on the existing water mesh.

The overland mixer fades in seeded river water, surf, woodland birds, open-country wind, rain and sheltered hearth sounds. The coastal deck supplies hard-surface footsteps. Terrain, water, visuals and sound continue to use the existing origin and streaming rules. Shader motion respects the campaign motion setting.

On Apple M1 at 1280 × 720 in the Compatibility renderer, the eight matched seed `00000001` viewpoints measured a median frame interval of 16.6–16.9 ms after the art pass. The 95th percentile ranged from 18.8 to 20.7 ms, compared with 17.9 to 21.6 ms before. These are short, stationary samples. The forest relay's 95th percentile increased from 17.9 to 20.7 ms.

| Gameplay view | Draw calls before | Draw calls after |
| --- | ---: | ---: |
| Four regional towns | 352–373 | 175–189 |
| March Watch gate | 269 | 197 |
| Pale Court | 350 | 313 |
| Coastal crossing | 270 | 118 |
| Forest relay | 109 | 109 |

Mac checks covered 55 terrain assertions, 23 campaign asset assertions, 843 coastal assertions across six seeds, 43 finale interactions and 13 overland audio assertions. Both reference seeds completed the full road-story replay, with 237 assertions. The Mac export passed archive and local signature verification and launched headlessly.

## River valley scenery

The River March continues beyond both former district boundaries. Its upper reach starts at a seeded spring and its lower reach widens into a lake. The original bridges, their approaches and the existing coastal wagon crossing remain playable. Both terrain scenes sample the same river banks and water levels at the join. Wetland colour, reeds, layered rock groups and higher wooded ridges give the countryside a different silhouette as the seed changes.

Mac passed 1,297 river checks across 64 seeds, 186 scenic placement checks, 55 terrain checks, 113 continuous-district checks and 843 coastal checks. Both scripted main-quest routes passed 237 checks. Native captures at 1280 × 720 covered the spring, lake, shoreline and former district rim. Long-session performance with the added scenery remains open.

## Continuous opening district

New journeys start at Wayfarer’s Rest within the streamed valley. A road connects the inn to the King's Road junction at East 550, and streamed ground covers the four former district edges. Walking between regions carries the same position, clock and traveller state across the checkpoint. The receipt case stays available when the player explores the wider valley first. Authored story requirements still gate later chapters.

New campaigns use a random seed unless one is selected in Advanced. The opening recipe varies the river, crossing positions, approach roads, settlements and Fane site. It retains two known reference layouts and the exact placements of established saves. The standalone prototypes remain regression fixtures.

On Mac, a structural sweep passed 39,939 checks across 2,048 seeds. Two generated layouts passed staged walks over both crossing types, entry to the moved Fane and receipt completion. Terrain passed 53 checks, including matching collision on all four sides. The walking fixture passed 113 headless and 34 native checks, covering both directions, checkpoint recovery and wagon events while away. Both full main-quest replays passed 237 combined checks, including the Mage’s walk home from the King’s Road to the inn. The native seam sample still showed a scene rebuild pause during the switch. More sustained performance sampling remains open.

## Local Mac package

`python3 tools/run.py mac-release` exports a Universal 2 app in `build/Embervale 2.zip`. The river valley preview extracted to a clean directory, passed strict signature verification and launched to the title on Apple Silicon at 1280 × 720 in Compatibility rendering from outside the checkout. This build uses ad-hoc signing. Intel launch, package upgrades, distribution signing and notarization remain open.

## Day and night encounters

By day, two wilderness patrols leave room for a lone scout to cross the traveller’s path. Even the King’s Road is exposed. At night, full-strength hunters approach in staggered pairs. The overland world and opening district each allow up to eight roaming night enemies. Across both areas, at most two hunters at a time receive orders to search for the traveller. Other enemies can still spot the traveller and join a fight. Settlements, guarded forts and marked refuges break pursuit. Authored encounters keep their own rules.

The innkeeper offers **Rest until dusk**. Defeated patrols can be replaced after 20 seconds by day and 8 seconds at night. Each replacement has its own identity and starts at full health. Wounds and cooldowns survive terrain streaming and save reloads, and the night roster carries through midnight. Defeats award gold and XP using the existing training cap. The overland world carries nearby fights through terrain origin changes and allows visible night hunters to linger at dawn.

The Mac travel replay compares the same walk by day and night in each direction on the King’s Road and the inn road. It measures distinct pursuers within 14 metres, gaps between contacts, attack windups, peak pressure and health lost while walking without fighting. Separate suites check cooldowns, wounds, earlier saves, terrain streaming, dawn and shelter. Both reference profiles completed the Mac road-story replay. Balance on other seeds and long-session frame times remain open.

## Calling combat and training

Fighters have a free quick strike and can spend Focus on a wider heavy cleave. Mages can cast a free staff bolt or spend Mana on a charged bolt with a longer cast and a distinct cue. Guard, Shove and Ward use the same resource. The bar below the hearts shows the current reserve and the mapped attack controls. Focus and Mana recover during play after a short gap in spending, and resting refills them.

Quest milestones and first-time enemy defeats award experience. Each level gives one training point. Character offers a guided upgrade, and Character Details shows all six scores, their effects, numeric XP, ability costs and the stored persuasion result. The progression record follows the traveller between the district and overland. Older saves receive credit for their recorded objectives and kills.

Mac verification passed 4,547 simulation assertions, 366 scene checks, 232 standalone combat checks, 49 combat feedback checks, 48 Bell Warden checks, 95 progression rule checks and 26 progression integration checks. The HUD and training passed 29 headless and 34 native checks at 1280 × 720, including controller emulation, 140% text and failed-write recovery. Both inn-to-inn replays passed 237 combined checks, including quest reward rollback and reload. Human difficulty and levelling pace remain to be tuned.

## The Drowned Fane trial

New campaigns return to a flooded archive after the Night of Bells. Raising the lantern exposes the sluice setting. Draining it opens the north archive gate once its stone mechanism is set. The far-side release provides a route out even from a checkpoint beyond a closed gate. A rest point before the Bell Warden restores the traveller and saves a retreat position.

The Warden telegraphs close bell strikes and a cracked-bell toll with distinct ground shapes. Fighter and Mage can use its recovery windows with starter gear. The deep lantern bench is available after victory. The win and the permanent heart capacity save together, and a failed write leaves the seal available for retry. Previous expeditions keep their earlier lens route.

Mac passed 48 focused encounter checks in headless and native 1280 × 720 Compatibility runs, 33 staged sluice checks in both render modes, 455 routed Hush checks, and 232 standalone combat checks. The native tests used scripted input. Human difficulty tuning remains open.

## Sunken Fane lighting and audio

The surveyor’s lantern casts a teal pool on its pedestal, then lights the player’s path from the carried tool. The pickup prompt disappears when the lantern is collected. The braziers retain their amber light and visible flames at zero motion effects. Brighter stone sills and cooler fill help distinguish open passages from the walls above them.

Mac checks passed for presentation in headless and native Compatibility rendering (33 each), combat feedback (29) and four routed demo replays (232). The checks included grounded walk and run cadence, exact mute, river and rain blending, indoor hearth ambience and the lantern’s appearance after a checkpoint reload. In the stationary Fane entrance sample, p95 frame intervals were 17.3 ms with sound and 17.9 ms muted, with 71 median draw calls and no shadow casters. The native sample covered 120 measured frames per setting. Newcomer observation and a human listening pass are still open.

## Nessa’s fort relief

Fight the two Hollowed at the south gate and light Nessa’s signal, or escort the supply crew north to the watchtower. Escort progress survives a reload. The watch or supply crew can help guard the Fane crossing. The watch can also pin the Listener’s thorns. After a withdrawal or defeat, the watchtower orders still point to the Court.

Earlier Mac builds passed 93 relief rule checks and 27 interaction checks, including keyboard escort and mid-route reload, camp defeat, failed reward save, and the watchtower evidence on each route. The defence fixture uses the game’s damage path to isolate outcome accounting.

## The Pale Court breach

If you tell Varek his daughter is safe, he holds the south gate longer and explains how to steady the arch. Pull the lever yourself and he flees. The service walk offers a third approach. Lift the latch and use the backup controls to stop the Crown without confronting him. Either diagram can teach you how to restore the arch. The backup controls save those instructions when used.

Both control points warn about any unfinished eastern lead before the Crown breaks. Once it does, the safe line runs down the middle to the south gate. The timer advances only during play. Timeout, retreat and defeat preserve the intervention and recover the traveller on the south approach.

Earlier Mac builds passed 84 breach rule checks, 23 staged checkpoint and fallback checks, and 19 physical geometry checks in both headless and native 1280 × 720. Both reference profiles completed the full inn-to-inn seal route with an on-foot escape, passing 231 checks.

## The Last Road

The Listener has been calling to Varek in Miri’s voice. Catch the flame in flight or after it settles and carry it to the wheel west of the relay. Skirt the thorns, break them with another flash or cross directly if allies have pinned them. A lost flame can be caught again. Turning the wheel lights the Last Road relay and opens the choice.

- **The Last Door Closed** always remains available. Sealing the arch strands anyone still in the Hush.
- **The Roads Restored** requires three lit stones and the Crown instructions. Use the Journal to track dark roadside stones and light them with the lantern.
- **The Open Roads** lets Tavin and Elin guard the far side with help from the valley. Call both watches through the lantern at the final relay. The other stones are optional.
- **The Listener’s Bargain** brings one named survivor home and leaves the Listener a way through.

Confirmation shows the cost. One checkpoint records the ending, survivor locations and any rescue reward. The innkeeper and Fane arch reflect the outcome. The missing market groups remain beyond reach in all four endings.

The earlier finale passed 172 Mac rule checks and 43 staged station, outcome and reload checks. The two full inn-to-inn seal runs passed 225 checks. The Listener’s separate native fog preview passed seven checks.

## The King’s Road and final relay

After Miri’s rescue, walk the King’s Road or use her Journal shortcut to the eastern crossroads. Follow either lead first and help the other settlement before stopping the Crown if you wish. Tracking a lead changes the gold guide. Travelling via Miri’s trail moves the player. The guide stays with an active rescue even if a relay was pinned. After the final choice, Miri’s trail home is available for the report at Wayfarer’s Rest.

At Thornrest, lead the families to the striped shelter to free the crew for guard duty. If the group falls behind, the guide points back to them. Alternatively, mend the two cracks in either order or catch both with a single flash where they meet. The crew crosses the repaired road and can pin the Listener’s thorns. Completing either plan lights the Forest relay. Written orders keep the Court reachable after a retreat.

The primary route uses a versioned manifest for the four regions, the district and the Hush. Older campaign saves derive that route from their saved district recipe.

The first greybox for Chapters 5–8 used **The Last Door Closed**. Mac routed replays started from New Journey with Fighter on `00000000` and Mage on `00000001`. They used different evidence, relief assignments and rescue outcomes. The 202 checks included walking the terrain east and west, retrying a failed seal checkpoint and reloading after the seal and inn report. The journey from the Fane refuge to the inn report took about 5½ minutes of active simulation per replay. The test driver used sprint on long road legs.

The structural route sweep passed 34,830 checks across 256 seeds and two fallback recipes. It checked repeatability, protected approaches, route permissions and a walkable graph to the Court and back. These checks covered the original eastern greybox. The release-size structural sweep passed 276,750 checks across 2,048 seeds and two fallback recipes, with both reference profiles included. Inn-to-inn movement and saved world behaviour are covered separately.

## The Night of Bells

In **Steal Back the Dawn**, Halia points the way to Miri after the inn defence. The rift takes the east arcade and leaves time to save two groups. Choose a group in the Journal or follow the nearest call for help. Lead families, workers or volunteers along the marked lane to shelter. Rescue volunteers first and they can bring back the second group. Saving two groups lets Halia light the Western Road relay. The refuge warns who will be left behind when you withdraw or make the last trip.

After the inn report, visit Halia or the refuge roll to check who got out. Older journeys retain their original market progression.

Supply chests at the approaches to Nessa’s fort and the Pale Court provide one healing draught each. The open lid and empty contents persist in the campaign checkpoint. Mac verification covered both chests on both reference seeds, including 24 interaction, failed-write, repeat and reload checks. Native staged checks covered the chest geometry, line of sight and road clearance.

### Earlier receipt campaign timings

The legacy Mac suite passed 937 festival rule checks, 443 Hush-route checks across both profiles and callings, and 219 checks in two New Journey-to-inn replays. The flooded-span run used Halia’s account, evacuated two market groups and retrieved all three Mere’s End neighbours. The guarded-span run used the public workbench, withdrew from the market and left all three Mere’s End neighbours in the Hush. Both completed The Last Door Closed.

| Scripted checkpoint interval | Flooded span, Fighter | Guarded span, Mage |
| --- | ---: | ---: |
| Receipt case, village disappearance and west-bank return | 5:06 | 4:53 |
| Market briefing and commitments | 0:10 | 0:10 |
| Market to first Hush entry | 1:18 | 1:21 |
| First Hush entry to departure from the Fane refuge | 0:40 | 0:20 |
| Fane refuge to Nessa’s fort | 2:29 | 2:31 |
| Nessa’s fort to Thornrest commitment | 0:18 | 0:18 |
| Thornrest to the Pale Court evidence | 0:40 | 0:40 |
| Court evidence, seal and inn report | 2:07 | 2:07 |
| Overall | 12:47 | 12:19 |

These intervals count active simulation, excluding paused menus and loading. The replay knows the route and sprints on long legs. Newcomer pacing remains open.

## Overland terrain streaming

While the player moves through the primary campaign, a worker prepares terrain mesh data for the next chunks. The game keeps both sides of the current seam resident and installs at most one new chunk per frame. Checkpoint spawn, recovery and rebasing still synchronously prepare collision before movement resumes. The resident window remains at most nine chunks with one pending terrain job.

Mac verification passed 39 terrain checks in headless and native Compatibility rendering, 843 coastal checks, 27 campaign integration checks and 18 asset checks. On 12 staged terrain-only seams across both reference seeds, the longest main-thread chunk operation per seam ranged from 8.5 to 20.7 ms with streaming and 159.5 to 186.4 ms when rebuilding the three chunks synchronously. The streamed fringe finished in 179 to 262 ms. The sample isolates terrain and omits full campaign frame costs.

The primary overland now blends meadow and woodland colours, tree density and grass height with a shared seeded field. The main road and fort and coastal approaches reserve enough space for the widest trees. Mac terrain checks passed 46 cases, including seam colour, canopy clearance and floating-origin repeatability. Coastal (843), asset (18) and integration (27) checks passed. Native views showed the transition at normal camera zoom. Marshes, general drainage integration and sustained woodland performance are open.

## Mere’s End Hush rescue

The campaign epilogue offers **Follow the lead to Mere’s End**. The player visits the square, bell and storehouse, then returns to their empty site. Lysa or written records establish Miri’s pendant as the link. The player raises the lantern at a survey mark, fits its lens in the Fane and reveals an exterior threshold. In the Hush, Miri, Tavin and Elin can follow or wait. Each person who reaches the return arch with the player appears at the Fane refuge and in the journal. The first full extraction awards one healing draught.

The rescue uses the primary campaign slot on both sides. Each crossing validates the far-side capsule and ground before publishing arrival and extraction in one checkpoint. A blocked destination or failed write restores the source. The [proof brief](content/HUSH_RESCUE_PROOF.md) records the verification scenarios. The uncoached newcomer observations in the roadmap exit criterion remain open.

Mac routed verification of `9062b87` passed 409 checks. Fighter and Mage started from the title on both `00000000` (flooded span) and `00000001` (guarded span). The replays covered both pendant routes and both survival leads, an unavailable lantern action, invitation and wait orders, return without the group, re-entry, physical extraction and the named refuge outcome. All four runs exercised blocked arrival, suspension, failed entry and extraction writes, and successful retries. Both seeds also recovered after killing a process with the destination staged and after corrupting the newest checkpoint copy. Repeated crossings and reloads preserved one instance of each survivor and one rescue draught. Earlier primary checkpoint migration and standalone demo regressions passed.

The native MacBook Air M1 sample used macOS 27, Godot 4.7.2 Compatibility at 1280 × 720, volume at 0% and motion effects at 0%. It passed 118 checks on seed `00000000`, including the populated rescue and ten additional round trips. The capture shows that the objective, bell and survivor cues remain readable with those settings.

| Measurement | Native sample |
| --- | --- |
| Rendered frame interval p95 | 24.4 ms across 2,923 intervals |
| Input to rendered first entry / populated return | 234 ms / 1.15 s |
| Input to rendered subsequent warm transfer p99 / max | 1.11 s / 1.11 s across 20 transfers |
| Verified checkpoint write | 4.3–5.1 ms |
| Scene residency | One active world after every arrival, at most two worlds retained during transfer, zero streamed chunks in the district |
| Actors | Up to three rescue actors and seven ordinary residents, with authored escort lanes and no Hush navigation jobs |
| Memory | 147.9 MiB Godot static peak. Process RSS was 354.4 MiB at the populated return and 372.1 MiB at the final surface arrival |

Keep the slice’s residency at one active world and three rescue actors. Use the times above as the initial Mac cost baseline. Surface rebuilds account for the slowest sampled crossings. Process RSS rose across the warm returns, so sustained memory stability remains open.

The native rerun at `7b92382` passed 124 checks over 22 transfers on the flooded span with Fighter. At 1280 × 720 with sound and motion effects at zero, the frame interval was 23.8 ms p95 over 3,000 samples. The first entry rendered in 211 ms, the populated return in 1.14 s, and the slowest subsequent transfer in 1.15 s. Residency held at one active world after each transfer, with up to two retained during loading. RSS reached 274.6 MiB on the populated return, 322.8 MiB on the final return and 330.4 MiB at its peak. Sustained stability still needs a longer sample. The final Mac demo regressions passed 4,547 simulation assertions and 366 real-scene checks.


The historical Android demo candidate is version **0.1.14** on the Android emulator and AYN Thor. Retroid Pocket 5, sustained thermal and battery behaviour, controller edge cases and unfamiliar-player pacing are still open for formal handheld sign-off.

## Implemented adventure

The native Godot project contains a resident surface district and six-space Fane, real-time movement under a fixed overhead perspective, Fighter and Mage, two enemy behaviours, light/heavy attacks, frontal guarding, shove/ward slots, recoverable defeat coin, a lantern gate and return shortcut. The eight-role receipt investigation has attributed evidence, independent sources, optional persistent persuasion, staged hints, two supported conclusions and an inn epilogue.

The grain wagon advances while the player waits. Foot delivery, hold agreement and seed-zero repair lead to once-only delivery and payment. Crossing barriers, village grain, market prices, the public notice and inn conversation reflect committed facts. Menus pause time; resting advances the event ledger. Seeded names, vegetation, crossing placement, profile and shortcut side vary around the shared history. Checkpoints preserve the generated manifest rather than regenerating it on load.

The UI supports ABXY profiles, current-binding hints, selected action remapping, map pan/zoom, keyboard/mouse, debug keyboard controller emulation, adjustable text/FOV/motion/sound and inverted look. Release builds hide emulation and startup debug shortcuts. The APK contains the font and engine license texts and an offline credits page.

The 0.1.1 quest rewrite distinguishes the dated receipt from today’s wagon, supplies separate objectives and hints for the delivery and investigation, and gives the Fane an evidence role. The reeve answers the presented evidence before the player chooses a remedy. The inn epilogue acknowledges both the verdict and the route taken.

The 0.1.2 view uses a fixed overhead perspective, a visible character, and facing-based interactions and combat. Roofs reveal the inn interior and Fane ceilings are hidden while their collision remains active. The view has no tilt-shift blur.

The 0.1.3 update replaces the player placeholder with KayKit Knight and Mage models, equipped with animated hand-held weapons and matching movement and combat clips. KayKit provenance and CC0 notices are recorded with the assets.

The 0.1.4 update gives all eight quest NPCs KayKit character models and idle animations. Hollowed skirmishers and chargers use KayKit skeleton models with weapons, combat animations and a visible attack-windup ring. Their gameplay targets, attack timing and save data are unchanged.

The 0.1.5 update separates house, Fane entrance and crossing deck visuals from the terrain to prevent depth flickering, while preserving their original collision heights.

The 0.1.6 update adds scaled medieval building pieces, an enterable inn with a roof and gables that hide inside, a grain wagon with visible cargo, and seeded instanced trees, bushes and rocks. Environment assets and their licences are documented under `assets/scenery/`.

The 0.1.7 Mac preview adds a dedicated world-aligned grass material and seed-based, non-colliding foliage in spatial batches. It has not been exported or tested on Android.

The 0.1.8 Mac preview adds gently curved, irregular roads with blended verges and aligns visible freight roads to the unchanged wagon routes. It has not been exported or tested on Android.

The 0.1.9 Mac preview introduces shared settlement yards, south-facing frontage paths and building-aware wagon routes. Legacy wagons finish an active old-route leg before switching; during that leg they can temporarily follow the old path through a building. Android 0.1.9 has not been exported or tested.

The 0.1.10 update replaces village buildings and the inn with consistently scaled Kenney Fantasy Town Kit pieces. The inn roof and chimney hide inside; other buildings stay closed. Existing settlement and wagon route reservations are retained. Legacy inn player, recovery and death-cache positions move to a safe approach on load; other saved state and the world manifest are preserved.

The 0.1.11 Mac playtest adds two enterable ground-floor watchtowers and the walled River March Fort, with an open south gate, courtyard, watchhouse, barracks and stores. South fort walls and building roofs hide to keep the player visible. The sites use fixed district positions, with seeded fort roof variation; regional fort placement, occupiers, quests and accessible upper levels remain future work. Old saved poses in the new sites migrate to safe approaches. This version has not been exported or tested on Android.

The 0.1.12 Mac playtest reduces the fort perimeter from 56 × 56 m to 42 × 42 m, makes obscuring structures 20% opaque, and increases walking and running speeds by 50%. The tower arch and its built-in ceiling fade along with the upper storeys. Legacy fort poses are moved to a safe approach once when upgrading. This version has not been exported or tested on Android.

The 0.1.13 Mac playtest removes overlapping fort wall, corner and gatehouse meshes to address flickering; collision and transparency remain unchanged. Still captures have been inspected; a moving playtest is needed to confirm the visual result. This version has not been exported or tested on Android.

The 0.1.14 update lifts fort wall and tower base vertices above the grass to prevent coplanar flickering. Collision and translucency remain unchanged. The Android emulator checks below include these castle changes.

The user reports that the demo behaves as expected on AYN Thor: controls, text size, frame rate and performance are fine, apart from the known introductory-text issue. They also accept the current camera zoom and consider the controller-only usability pass complete. Their report does not specify a Thor variant, firmware, measured frame rate, test duration, heat/battery result or individual controller edge cases.

The 0.1.15 Mac preview adds a north-up, player-centred minimap of nearby roads, river, discovered locations and discovered Fane rooms. It hides with the HUD during menus; quest tracking and markers remain future work. Android testing of this version has not been requested or performed.

The 0.1.16 Mac preview replaces player HP with quarter-heart units. Both callings begin with three hearts; skirmishers inflict two quarters and chargers three before mitigation. Guard and ward halve damage, rounding up to at least one quarter, and reinforced armour reduces a hit by one quarter. A draught heals up to six quarters. Legacy health migrates proportionally on load; maximum hearts can grow and persist, but levelling and heart rewards are not yet implemented. Android testing of this version has not been requested or performed.

The 0.1.17 Mac preview adds a journal with tracked main and side quests. The existing receipt investigation and optional ferryman story derive their progress from saved world facts; the selected quest is saved, its objective updates as the story changes, and markers appear on the minimap and full map only when the destination is known. Quest IDs and catalog versions provide an extension point for future quests; full-world unloaded-location resolution and cross-space route guidance remain future work. Android testing of this version has not been requested or performed.

The 0.1.18 Mac preview restores the exterior camera offset in the Fane. Dungeon ceilings are invisible and walls or structural pieces fade when they obstruct the view, while their gameplay collision remains active. Android testing of this version has not been requested or performed.

The 0.1.19 Mac preview renders depleted heart quadrants dark in north-east, south-east, south-west, north-west order. Health values and damage rules are unchanged. Android testing was not requested or performed.

The 0.1.20 Mac preview adds seeded, intermittent wooden fencing, low stone edging and loose rocks along road verges. Placement checks road junctions, settlement yards and buildings, crossings, castle sites, quest locations and current and legacy wagon routes. The scenery is cosmetic and has no collision, preserving access and older saved positions. Android testing was not requested or performed.

The 0.1.21 Mac preview varies roadside stone sizes, leaves seeded gaps in stone runs and replaces some boundary sections with clumps of the existing meadow grass. The details remain cosmetic, noncolliding and subject to the same clearance checks. Android testing was not requested or performed.

The 0.1.22 Mac preview adds seeded variation to roadside alignment and the placement of individual stones and grass. Roadside scenery remains cosmetic and noncolliding. Android testing was not requested or performed.

The 0.1.23 Mac preview makes roadside fences more likely near the settlement commons and fort, with a gradual falloff and a reserved scenery budget for the fort approach. Boundary placement remains seeded, noncolliding and subject to the existing clearances. Android testing was not requested or performed.

The 0.1.24 Mac preview adds seeded low hills with matching ground collision, flat protected roads and sites, terrain-aligned plants and tree bases, and floor snapping on player and enemies. The demo retains its existing flat river. A separate finite-world drainage prototype produces deterministic downhill branching networks and width samples, but does not yet generate visible rivers, terrain, world chunks or lakes in the game. Android testing was not requested or performed.

The 0.1.25 Mac preview increases the height of the existing hills fivefold for visual playtesting, producing approximately 4.5–8 m peaks. The player floor-angle limit is 45° to accommodate the steeper terrain; protected roads, settlements and river approaches remain flat. This is an experimental scale awaiting feedback. Android testing was not requested or performed.

The 0.1.26 Mac preview blends the seeded hills into flat road, site and river reservations instead of discarding whole hills. It adds a seeded hill near the inn and slope-sensitive grass shading. Terrain and collision use the same precomputed field; roadside objects keep individual flat reservations. The existing demo river remains flat, and generated tributaries are not yet integrated. Android testing was not requested or performed.

The 0.1.27 Mac preview improves Fighter and Mage combat feedback with directional attack and guard cues, distinct enemy warning rings, hit reactions and synthetic combat sounds. Mage aim assistance and a line-of-sight target marker are more readable. Defeated enemies become nonblocking immediately, play a death animation, remain for three seconds and sink over 1.5 seconds; rewards are recorded immediately. Android testing was not requested or performed.

The 0.1.28 Mac preview refreshes the menus, HUD plaques and map frames with a layered handheld-RPG presentation, while retaining the heart meter and controller and keyboard navigation. The title introduction is visible when the menu first opens, and menu feedback no longer overlays its content. Android testing was not requested or performed.

The 0.1.29 Mac preview replaces the straight demo river with seeded bends, sloped banks, scattered vegetation and rocks, and matching map outlines. The existing crossings remain aligned with the banks. This is a flat, single demo reach; the branching, downhill hydrology prototype is not yet integrated into the playable world. Android testing was not requested or performed.

## Demo scenery in procedural exploration

The procedural world uses the demo's Kenney town and castle pieces, Quaternius wagon and yard props, KayKit vegetation and grass, and seeded wooden and stone road boundaries. Each of the four heartland regions has an enterable fort with a road spur, courtyard buildings and a watchtower. Settlements have an enterable inn with a fading roof. Fort and inn interiors suppress rain and report indoor status. Fences and vegetation remain cosmetic.

The 18-check Mac asset suite covers normal-control inn and fort entry and exit, fading, shelter, all four fort sites, bounded chunk residency, origin rebasing and recovery of a checkpoint obstructed by a new fort wall. A native 1280 × 720 M1 sample showed 331 draw calls in a town view and 258 at a fort approach. A short headless distant chunk sample ranged from 45.6 to 123.5 ms per update, including a settlement; builds are synchronous. These samples do not establish sustained frame pacing. Roads, furnishings and settlements remain initial exploration content without inhabitants or quests.

## Expanding procedural exploration

The exploration landscape continues beyond the original bounds in all directions. Seeded terrain and scenery use global chunk identities, a nine-chunk resident window, and a floating origin for player, camera and checkpoint positions. Existing exploration checkpoints migrate from absolute positions. The original heartland terrain and named regions remain in place, while the road and provisional settlements extend east and west.

On Mac, the campaign terrain suite passed 22 checks and the integration suite passed 18, including far and negative coordinates, movement across a rebase, save/load and blocked-spawn recovery. The campaign save suite passed corruption and incompatible-version checks. The demo simulation and scene suites passed 4,547 and 365 checks. In one headless Apple M1 sample, eleven distant three-chunk updates took 27.4–28.1 ms each. Chunk generation remains synchronous, and the larger rebuild at a floating-origin shift can cause a visible stall. Checkpoint origins are bounded to ±2^40 chunks for numerical precision. Sustained travel performance and Android behaviour remain unmeasured.

## Procedural full-world foundation

A separate exploration entry creates a seed-based surface spanning the Western Hearths, River March, Eastern Holds and Pale Reach. A protected east–west road links four provisional settlements. Terrain, foliage and scenery are deterministic, with synchronous 3 × 3 chunk loading and the original bounded world. Fighter and Mage movement, weather, day/night, a regional direction screen and separate versioned checkpoints are available. The demo retains its existing entry and saves.

Mac checks cover deterministic terrain, chunk bounds and seams, movement across a seam, entry and return through the title, save/load and corrupt-checkpoint recovery. This is an initial exploration foundation. The full campaign route, rivers, Hush, NPCs, enemies, quests and story are unimplemented. Physical traversal of the entire world and sustained performance remain to be measured. Android has not been tested.

## Demo stabilisation on Mac

The current source adds nonlethal river recovery, distinct crossings and directions on both banks, visible rain and sheltered status, recognisable Fane objects and focus cues, and a carried surveyor's lantern. Quest NPCs and documents at closed buildings now stand within reach. Interaction outcomes have distinct text and audio, the volume setting controls active sounds, and footsteps and contextual ambience respond to movement and location. Controller bindings follow a reconnected device and a minimap clipping error is fixed.

On 29 November 2026, the Mac checks passed 4,547 simulation assertions, 365 scene checks, 80 crossing checks, 26 presentation checks, 29 combat-feedback checks, 12 river-map checks and 243 hydrology checks. Four input-driven replays cover Fighter and Mage on both reference crossing profiles, from New Game to the inn epilogue. They include Fane combat, an active wagon checkpoint, quest evidence, quarter-heart health and reconstructed legacy save migration. Controller reconnection and application lifecycle events were simulated.

Native Apple M1 profiling sampled 120 frames per stationary view at 1280 × 720. Frame-time p95 was 22.85 ms at the inn, 20.34 ms at the bridge, 26.92 ms at the footbridge, 17.57 ms in the Fane and 19.35 ms at the rainy hold crossing. Median draw calls were 578, 287, 163, 169 and 250 respectively. Godot's peak static allocation reached 102.3 MiB during the run. Ambient generation used 0.30 ms p95 at the inn and 0.006 ms muted in the Fane. The cold swing sample took 2.12 ms to generate and a cached invocation 0.018 ms. Scene setup took 808 ms, spawn readiness 40 ms and the Fane transition 59 ms. These are short stationary samples with frame pacing, not sustained performance or whole-process memory measurements. Run `python3 tools/run.py demo-profile` to repeat them.

Trees, rocks, fences and roadside clutter remain nonblocking decoration. Buildings, crossing rails and gates retain movement collision. This preserves routes and older saved positions while leaving the visual mismatch noted in the audit. Creator archives verified the mirrored geometry and derived texture provenance in the asset records.

The crossing fixture emitted one Godot ObjectDB warning on exit in one headless run. A listening review of the synthetic footsteps and ambience, a physical controller and actual OS sleep/resume still need human review. Newcomer observation, clue comprehension and 30–45 minute timing remain open. Handheld legibility and Android validation remain open.

## Recorded local checks

The machine-readable record in [VALIDATION.json](VALIDATION.json) retains historical records and separately identifies the 0.1.14 Android checks and APK checksum. Generated logs/screenshots remain under ignored `build/`.

| Check | Result / scope |
| --- | --- |
| Headless simulation | **4,547 assertions pass** on the 0.1.29 Mac source, including legacy inn and castle position migration, wagon migration and building-clearance checks, and a 2,048-seed structural/repeatability sweep, two crossing profiles, offscreen cart delivery, duplicate rewards, inference, persistent checks, save corruption/compatibility, repeat defeat and input remapping. |
| Real-scene suite | **365 checks pass** on the 0.1.29 Mac source, including seeded river-bank and water geometry, crossing alignment and collision,, including title introduction visibility and keyboard/controller focus, protected surface and roadside masking, nearby hills and a hill-to-road navigation path, physical hill traversal, terrain collision and protected roads, proximity-weighted fences, fort approach coverage and roadside variation and seeded roadside and plant placement and clearance, the heart quadrant sequence, dungeon camera scale and occlusion, journal tracking and discovery-gated markers, quarter-heart damage and the heart HUD, minimap movement, clipping, discovery, menu visibility and dungeon transitions, fort base clearance above grass, castle and fort doorway traversal, roof visibility and road connectivity, as well as Kenney assemblies, texture dependencies, door collisions and inn interactions: settlement road and yard footprints, south-facing frontages, road connectivity, wagon clearance, seeded variation and grass exclusions; grass material, clearance predicates and seed-dependent foliage batches; doorway entry and exit, roof visibility, wagon scale and cargo state, floor separation and unchanged collision heights, NPC and enemy models, enemy attack warnings, player animation selection, menu pause and Mage save/load, plus title/load cancellation, paused spawn preparation, floor and inn doorway, modal time, character-facing NPC interaction, melee contact/occlusion, frontal guard, actual bank-to-bank capsule traversal of both foot crossings, dungeon entry and return doorway, navigation readiness, and invalid-position recovery preserving coin/tool. Traversal fixtures reposition the actor at the route under test. |
| Combat | **38 Fane walkthrough checks and 17 focused feedback checks pass** on Mac. The walkthrough starts at the normal Fane entrance via a setup portal, then uses routed controller-emulation input for movement, targeting, attacks, inventory healing, quest interactions and the exit for both callings. Focused fixtures cover quarter-heart damage, guard direction, target visibility/occlusion, sound caching and corpse lifecycle. This is not a human playthrough. |
| River map | **10 checks pass** on Mac for map outlines and clipping against the generated banks and bank-aware quest hints. |
| Hydrology prototype | **243 checks pass** for 24 seeded finite plans, including non-rising downstream reaches, contributing-area branches, junction heights and widths, and shared chunk reach references. The prototype is not yet integrated into the playable world. |
| Android QA | **44 checks pass** on the 0.1.14 Android emulator QA build, including fort and tower traversal, faded materials, raised fort bases and walking/running speeds, with no Godot script/runtime errors in the captured app log. See current record. The isolated QA app starts each profile through the ordinary app shell, uses real key events for inventory, moves the actual capsule through emulated stick input, then uses session commands for quest combinations, epilogue and save/load. This is targeted engine-on-Android evidence rather than a complete human route. |
| Android lifecycle | The 0.1.14 release installed over the 0.1.10 emulator package, launched and began a new journey through the normal title screen. The 0.1.10 release APK installed over the existing emulator package and launched. The 0.1.6 release APK installed over the 0.1.5 package and launched. The 0.1.5 release APK installed over the 0.1.4 package and launched. The 0.1.4 release APK installed over the 0.1.3 package and launched. The 0.1.3 release APK installed over the 0.1.1 package and launched. The 0.1.1 release APK installed over the existing package and loaded a 0.1.0 journey through the normal menu. Separate Back/Home and process restart evidence from 0.1.0 is retained in the validation record. |
| Release export | ARM64, OpenGL Compatibility, no QA scripts in the ordinary APK. Release engine; locally development-signed. APK manifest declares minimum API 24 and target API 36; the current runtime test uses API 33. |
| Visual inspection | Finite native Mac captures, including 0.1.29 river bends, crossing and day/night lighting, 0.1.28 title, HUD, inventory, journal and map at normal and enlarged text, 0.1.27 combat cues in the Fane, 0.1.26 hillside shading and roadside terrain, and earlier uneven roadside runs, and earlier Android screenshots. Provisional art and readable UI are present; screen readability must still be checked on both handhelds. |

Host: Apple M1 / macOS 27.0, Godot `4.7.2.stable.official.ed1daf0bf`. Android environment: API 33 ARM64 Google APIs emulator, `sdk_gphone64_arm64`, landscape 1280×720, OpenGL ES through ANGLE/SwiftShader. This emulator cannot establish Retroid/Thor frame rate, thermal behaviour, firmware mapping or ergonomics.

Both reference manifests match across the Mac suite and Android QA:

| Seed | SHA-256 |
| --- | --- |
| `00000000` | `64f23d4651008546ab964b69832b1ae458a66b92e0bfb0763a93834eecc38f12` |
| `00000001` | `4fa2dd5a74f367c255ce2420d1d76fec336a0c2b4639001577be782f990ca482` |

The 0.1.14 release APK uses a development signing key and contains no QA driver. Its checksum and the historical validation records are in `VALIDATION.json`.

## Acceptance ledger

“Partial” means targeted checks passed but the full specification scenario remains open.

| Cases | Evidence and remaining work |
| --- | --- |
| A01 | Parsing/hash/sweep pass locally; two canonical hashes match Android. Full Android invalid-entry UI matrix pending. |
| A02 | Safe recipe/fallback and reference physical crossings checked. The demo chooses safe fixed templates; the proposed eight-attempt freeform placement algorithm is deferred. No claim of exhaustive geometric seed validation. |
| A03 | Resident-scene collision, portals and navigation exercised. Multi-chunk streaming, seam traversal and stale chunk jobs are deferred. |
| A04–A05 | Scheduled events, ordering, offscreen arrival and modal pause pass targeted checks. Complete adversarial same-tick and large-time-boundary matrices remain partial. |
| A06–A07 | Physical melee/guard and input paths pass targeted checks. Full bolt, low-ceiling, low-frame-rate combat and physical reconnect matrices remain partial. |
| A08–A09 | Foot/wagon delivery, authority and duplicate payment checks pass. Full ordinary-UI early/zero-gold permutation playthrough remains partial. |
| A10 | Truncation, malformed state, checksum recovery and newer-schema preservation checked. Destructive power-loss during an actual device write remains pending. |
| A11 | Invalid pose preserves possessions/coin; odd coin, replacement cache and duplicate collection checked. Full surface/interior fall/cache routes remain partial. |
| A12 | Day/night, fog and settings implemented. Fresh-player navigation, timing and target-device budget pending. |
| A13 | Modal pause and safe save paths checked; Android lifecycle evidence recorded separately. A comprehensive suspension-during-every-transition matrix remains partial. |
| A14 | Saved manifest labels/geography and incompatible schema fixtures checked. A complete content-catalog migration system is deferred. |
| A15–A16 | Supported evidence paths, fixed truth, persistent check and early conclusions checked through session commands. Unassisted mystery comprehension and all witness-order routes pending. |
| A17 | Shared lantern/mechanism, saved tool and physical return doorway checked. Both callings' complete ordinary-input Fane routes remain pending. |
| A18 | Clue text, official sign, old stone, hints and epilogue are present. Fresh-player clue recognition and handheld readability pending. |
| A19–A20 | User accepts the controller-only usability pass on AYN Thor. Empty-joypad emulation, key/controller context, remapped hints, movement and selected physical combat checks also pass; detailed remapping, reconnection and held-trigger cases remain partial. |
| A21–A22 | User reports satisfactory controls, text size, frame rate and performance on AYN Thor, except the title text. Retroid Pocket 5 testing is deferred because the device is currently unavailable. Thor variant/firmware, ABXY mode, primary display, lid behaviour, and sustained thermal/battery measurements remain pending. |

## Production limits and next gates

- On the 1280×720 emulator title screen, initial button focus scrolls part of the introductory text above the visible area. Check and correct the initial scroll position before handheld sign-off.

- Environment art combines original procedural geometry with KayKit nature, Kenney buildings and Quaternius props; characters and enemies use animated KayKit models. It needs an art/animation pass to reach the intended modern PS2 visual benchmark.
- Procedural scope is one authored district grammar with two route profiles and a mirrored shortcut. Large terrain synthesis, multiple districts and the campaign are later work. The manifest validator is structural; only the stated routes have physical traversal evidence.
- The small district is resident. Scene transitions rebuild its representation; the full streaming scheduler, loading-budget system and catalog migration described in the technical specification are not implemented.
- The ferry side story is a brief dialogue resolution. Environmental audio includes procedural river, rain, hearth and Fane layers, grounded footsteps, tones and a spatial bell. A listening review and the full campaign audio pass remain open. Rain, fog and day/night have visual changes.
- Remapping currently covers selected gameplay buttons/keys. Trigger/stick-axis remapping and physical-firmware duplicate-event calibration remain open.
- The intended 30–45 minute duration has not been established by a fresh human playthrough. Additional content and pacing should follow those observations.
- The 0.1.11 headless scene test reported one ObjectDB instance leaked at shutdown; its 240 checks passed. Finite Mac rendering runs report two leaked GL textures (349,524 bytes each) at engine shutdown. No gameplay crash was observed. Current headless cleanup and Android QA complete without script errors; further native rendering/resource profiling remains appropriate.

For the first uncoached quest playtest, ask the player after the opening what the carter wants and what happened three days ago. Before the Fane, ask what they hope to find there. After the confrontation, ask what evidence changed their mind and what their decision means for Mere’s End. Record where the player opens the journal or asks for a hint.

Mac newcomer routes through both reference seeds remain open. Follow the roadmap for campaign authoring and the separate handheld release gates.

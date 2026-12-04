# Embervale 2 roadmap

> Treat this to-do list as a guide. Plans, priorities and scope can change as the game develops.

Take the player from the receipt case at Wayfarer’s Rest through all eight chapters of [The Hollow Road](content/HOLLOW_ROAD_PLAN.md), four possible endings, a playable return west and a valley worth exploring afterwards. The Mac build has an inn-to-inn route, a playable Hush rescue and all four ending commitments. Use that route to test new content as it goes in.

Use the [campaign plan](content/HOLLOW_ROAD_PLAN.md) for chapter rules, evidence and outcome handoffs. Keep two independent ways to establish each required inference and a route to the Pale Court and manual seal after missed meetings, failed rescues or lost allies. Record results in [BUILD_STATUS.md](BUILD_STATUS.md) and [VALIDATION.json](VALIDATION.json), with separate evidence for the standalone demo and campaign. Test routinely on Mac. Test on Android only when explicitly requested.

## 1. Near-term verification and pacing

- [ ] Finish verifying the in-progress continuous district connection. Walk the road between Wayfarer’s Rest and the wider valley in both directions on both reference seeds. Check terrain and collision joins on all sides, map locations and guidance, and the road-sign shortcut. Travel during and after the grain delivery, then save and reload on each side. Verify recovery after an interrupted handoff or failed checkpoint and confirm older saves reopen on safe ground with their story state and geography intact. Keep the standalone demo as a regression fixture.
- [ ] Validate seeded district layouts. Check foot and loaded-wagon clearance, safe terrain and river joins around bridge approaches, and reachable required sites. Exercise the flooded and guarded profiles plus a sample of generated layouts through normal play. Capture fallback use and rerun determinism and compatibility checks after generator changes. Check that discovery order and chunk loading order produce the same geography.
- [ ] Observe uncoached newcomers on `00000000` (flooded span) and `00000001` (guarded span). Start with the receipt case and follow the campaign through the first Hush rescue. Compare the demo portion with its 30–45 minute target. Record where players stall, which clues they can explain, how they find the crossing and return, and whether they understand whom they saved or left behind. Tune journal hints, markers, directions and travel lengths from those observations.
- [ ] Observe both callings using starter and route-appropriate gear through mandatory fights, retreat and recovery. Watch how players discover preparation and training, then tune Warden and night encounter difficulty, XP pace and supply placement so the main quest needs no repeated fights for levels.
- [ ] Replay the latest Mac route from New Journey to the inn on both reference profiles, including a failed rescue or missing ally. Record chapter time split by travel, investigation, combat and retries, with optional detours counted separately. Track the time to the disappearance, first credible evidence that people survived and first controlled crossing. Use human timings to reconcile the provisional whole-game target in [DESIGN.md](DESIGN.md) with the chapter budgets in the [campaign plan](content/HOLLOW_ROAD_PLAN.md#campaign-outline-and-pacing).
- [ ] Run sustained Mac travel, repeated populated Hush crossings and dense night encounters. Record process memory, frame time and resident spaces or actors. Check a physical controller for remapping, reconnection and actual sleep/resume, and listen to ambience and fight cues in normal play.

**Ready to expand.** The district connection survives travel and reload, the failed-rescue route still reaches the inn, and newcomer observations identify what to fix first in the opening and first Hush journey.

## 2. Author Chapters 1–4

- [ ] Stage the first visit and disappearance of Mere’s End so players know Miri and can recognise the square, bell and storehouse after the change. Give the Stray encounter a clear retreat route, then stage the false Miri encounter and genuine warning at the inn. Use the journal to distinguish what was observed, who said what and what remains unresolved. Carry the receipt remedy and crossing terms into available help.
- [ ] Introduce Halia and give the Night of Bells an authored market layout that players learn before the arcade disappears. Turn refuge commitments into physical rescue actions. Show group destinations, route capacity and the safe foot lane. Carry rescued and missing people into later scenes, with the Fane lead reachable after withdrawal.
- [ ] Fill in the River March approach to the Drowned Fane. Introduce Rial Sen and the overlapping hamlet, teach the crossing conditions and give players a recoverable lead if they missed the lantern. Use the existing sluice, Bell Warden and lens bench to pace the expedition. Check clues and retreat routes with sound muted.
- [ ] Extend the Mere’s End Hush route beyond the existing follow-and-wait extraction. Let players identify a Borrowed and choose among rapid extraction, a defended evacuation and a hidden route. Show what each plan needs, whom it can reach and where to regroup. Save named survivor destinations and crossing state so the Fane refuge and later chapters reflect the result.

**Ready to expand.** Newcomers can explain the receipt evidence and lantern crossing, make an informed rescue choice and continue after a loss. Both callings can clear the chapter encounters with preparation available along the route.

## 3. Extend shared systems as authored scenes need them

- [ ] Finish the quest and dialogue behaviour required by chapter branches. Accept evidence found early, handle missing witnesses through alternate leads, show the stakes and attributes for new dialogue and exploration checks, and log their results. Save consequential choices and one-time rewards together and verify retries after a write failure.
- [ ] Extend existing pathfinding and actor movement to cover evacuation groups, carts and traffic across generated terrain and chunk seams. Check route widths, gradients, closed crossings, alternatives and blocked-spawn recovery for each actor size. Use the [terrain variety](TERRAIN_VARIETY.md) and [height and drainage](TERRAIN_HEIGHT.md) work to add wetland and drainage where the route needs them, while preserving roads, fort approaches and legibility from the overhead camera.
- [ ] Give recurring people and settlements persistent identities, schedules and destinations. Advance off-screen travel, patrols and time-sensitive opportunities from the shared clock. Check that menus and suspension pause simulation and that returning at the same game time produces consistent results after reload. Show what happens when a player arrives late and provide a way to recover or continue. Prove one persistent change end to end, such as crossing terms changing which traffic and supplies reach a settlement, before extending the system across the valley.
- [ ] Extend the existing map and journal with discovered landmarks, changed routes and the next known crossing for objectives in another region or realm. Check that advice changes after blocked routes, missing contacts and early discoveries.
- [ ] Expand gear, consumables, shops and placed loot where encounters need preparation choices. Expose available supplies before mandatory fights and provide alternatives when a trader or route closes. Verify that equipment, currency, opened containers and one-time purchases and rewards survive reload and failed writes.

## 4. Author Chapters 5–6 and regional consequences

- [ ] Build out Nessa’s siege around the playable gate defence, escort and watchtower bypass. Author the watchtower investigation, test live combat and convoy difficulty, and add the competing commitments to protect two settlements. Show how earlier supplies and rescued villagers change what the garrison can cover. Keep the watchtower evidence reachable after withdrawal or defeat.
- [ ] Give the returned village, Forest of Bells and Thornrest distinct interventions. Show how to identify Borrowed, manage a dangerous bell and restore a local anchor. Add the assemblage of lost places and the public cairn approach to the Court. Let players tackle the local problems in different orders.
- [ ] Make each intervention visibly change inhabitants, route safety, services or available help. Reuse the fort’s saved escort and outcome behaviour for multi-stage evacuations. Verify that survivors and losses follow the player into later chapters and that each person appears in the correct place after unloading and reloading.

**Ready to expand.** Different commitments change who survives and what help is available. A traveller who skips interventions or loses allies can still reach the Court.

## 5. Author Chapters 7–8 and the return west

- [ ] Add the Court’s military, hidden and unaided approaches and the Deep Register interior. Carry the evidence and allies into the existing confrontation with Varek. Expand the courtyard breach into a compact escape with altered routes, lantern guidance and a recoverable path through the hazard.
- [ ] Build a physical final rescue and phased Listener confrontation around the four existing relay commitments. Let the player prepare routes, secure anchors and retrieve refugees under readable pressure. Include a last chance to recover Miri and keep the solo sealing route available after loss. Make each ending’s cost clear before commitment.
- [ ] Dress the existing return west and inn recap with ending-specific changes. Show the actual outcomes for Miri, Lysa, Varek and affected settlements along the road. Verify that the crossing, routes, survivors and local services agree with the chosen ending when continued play is reloaded.
- [ ] Reach each ending from a fresh save through ordinary play, then return to the inn and reload. Cover both reference profiles across the runs, including the unaided seal and distinct ally and survivor outcomes. Keep rescuer, guardian, wanderer and unaffiliated routes as regression fixtures. Use staged checks for failed writes, missed evidence, unavailable options and combinations too numerous to replay end to end.

**Ready for release validation.** All four endings are reachable through their intended choices, every reachable finale state has a resolution, and the return and continued world reflect what happened.

## 6. Finish optional play and validate release

- [ ] Give each regional hub an authored side story and support post-ending exploration and bounded expeditions. Reflect route and supply changes in traffic, trader stock and prices. Scale seeded encounters and minor disappearances to measured world and actor budgets and keep required clues and return routes reachable.
- [ ] Review campaign-wide controller and keyboard navigation, current bindings in prompts, focus and pause behaviour, large text, and non-audio cues. Finish scenery, weather, lighting, motion, music and combat audio. Profile the busiest market, siege, crossing, evacuation and finale scenes using the lowest visual profile.
- [ ] Run the [campaign acceptance matrix](content/HOLLOW_ROAD_PLAN.md#campaign-acceptance-matrix) on the release candidate. Refresh the 2,048-seed structural sweep after changes to generation or route rules and record retries and fallbacks. Also physically traverse representative seeds and exercise save recovery and upgrades at transfers, rescue commitments and ending choices.
- [ ] Verify a clean Mac install and upgrade from a prior package, including opening a compatible save. Check Intel launch for the Universal 2 package and complete signing and notarization for Mac distribution.
- [ ] When Android testing is requested, verify the packaged build with the intended handheld controls and screen. Recheck title readability, ABXY mapping, reconnect and suspend/resume. Record sustained 30 fps on the conservative hardware tier along with memory, heat and battery. Record the AYN Thor variant, firmware, display and lid behaviour, and run the Retroid Pocket 5 checks when the device is available.

**Release gate.** The candidate supports the full quest and continued play, with campaign, accessibility, recovery and package results recorded. Sign off Android when the required device evidence is available.

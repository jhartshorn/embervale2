# Embervale 2 roadmap

The full game takes the player from the receipt investigation at Wayfarer’s Rest through all eight chapters of [The Hollow Road](content/HOLLOW_ROAD_PLAN.md), one of four endings and a playable return west. After the epilogue, players can continue exploring a valley shaped by their choices.

Work through the stages in order and use each exit criterion to decide when to expand scope. The [campaign plan](content/HOLLOW_ROAD_PLAN.md) holds the chapter and outcome details. Record completed work and evidence in [BUILD_STATUS.md](BUILD_STATUS.md) and [VALIDATION.json](VALIDATION.json), with separate results for the demo and campaign. Use the Mac for routine checks and test on Android only when explicitly requested.

## 1. Stabilise the demo

- [x] Make river danger clear and prevent unintended fall/defeat surprises; validate both banks, crossings and recovery. See the [asset and presentation audit](ASSET_PRESENTATION_AUDIT.md).
- [x] Make damaged, gated and foot crossings visually distinct, with guidance from both approaches; preserve quest behaviour and test player and full wagon clearance.
- [x] Give interaction success and refusal distinct feedback; make mute exact and apply volume changes to active sounds. Test without relying on audio alone.
- [x] Align displayed weather with visuals and interior status, and give important Fane/evidence objects distinctive, legible silhouettes and focus cues.
- [ ] Observe an unassisted newcomer on each reference crossing profile. Compare travel and completion times with the demo’s 30–45 minute target. Record what players infer from the clues, what they understand about their choices and when they need help. Use this to tune the journal, markers and directions.
- [x] Replay both crossing profiles from New Game and finish the Sunken Fane with Fighter and Mage using normal controls. Check wagon clearance through turns, save and resume during a delivery, and exercise upgrades with quest, quarter-heart health and wagon state intact. Record any demo save incompatibility.
- [x] Check keyboard play and remaining controller cases on Mac, including ABXY hint profiles, remapping, reconnection and sleep/resume. Confirm the title introduction stays visible when initial focus is set.
- [x] Add grounded walk/run footsteps and contextual ambience; review Fane lighting, the special lantern and visible fire while keeping gameplay cues readable.
- [x] Review decorative-object collision and profile scenery, lighting and audio costs using the [audit](ASSET_PRESENTATION_AUDIT.md); verify mirrored asset provenance before release. Test Android only when requested.

**Exit criterion.** Newcomers can finish both versions of the district using the game’s own guidance, explain the receipt evidence and see what their decision changed. Keep the demo as a regression fixture. Track formal handheld sign-off separately.

## 2. Settle the campaign rules

For each chapter, map required evidence and decisions that change later routes, rescues and endings. Provide two independent paths for every required inference, and preserve a route to the Pale Court after missed meetings, failed rescues or lost allies.

- [x] Map Chapter 1, The Road to Mere’s End. See the [Chapter 1 design lock](content/HOLLOW_ROAD_PLAN.md#chapter-1-design-lock--the-road-to-meres-end).
- [x] Map Chapter 2, The Night of Bells. See the [chapter rules](content/CHAPTERS_2_4.md#chapter-2-design-lock--the-night-of-bells).
- [x] Map Chapter 3, The Drowned Fane. See the [chapter rules](content/CHAPTERS_2_4.md#chapter-3-design-lock--the-drowned-fane).
- [x] Map Chapter 4, The Other Side. See the [chapter rules](content/CHAPTERS_2_4.md#chapter-4-design-lock--the-other-side).
- [x] Map Chapter 5, The King’s Road. See the [chapter rules](content/CHAPTERS_5_6.md#chapter-5-design-lock--the-kings-road).
- [x] Map Chapter 6, The Empty Places. See the [chapter rules](content/CHAPTERS_5_6.md#chapter-6-design-lock--the-empty-places).
- [x] Map Chapter 7, The Pale Court. The [chapter rules](content/CHAPTERS_7_8.md#chapter-7-design-lock--the-pale-court) place the sealing method on the mandatory Court route.
- [x] Map Chapter 8, The Last Road. See the [chapter rules](content/CHAPTERS_7_8.md#chapter-8-design-lock--the-last-road).
- [x] Define the campaign’s New Game entry, content identity and save/version policy. The [design](DESIGN.md), [technical specification](TECHNICAL_SPEC.md) and [quest catalogue](content/QUESTS.md) describe the playable opening. Duration targets remain provisional until the playable spine can be timed.

**Exit criterion.** The evidence graph and outcome matrix identify the prerequisites, alternatives and consequences for each required step from the opening to the epilogue.

## 3. Prove one complete Hush rescue

Use the [Hush rescue proof brief](content/HUSH_RESCUE_PROOF.md) for the playable route, state and recovery cases, and Mac playtest protocol. Run the same route from the primary campaign on seeds `00000000` and `00000001`.

- [x] Build paired surface and Hush versions of Mere’s End with recognisable landmarks, a lantern-revealed crossing and an evidenced personal connection. Let the player find Miri, rescue a small group, take a known return route and see who made it back.
- [x] Implement the minimum shared site and character state, portal transition, journal routing and save/recovery needed for this loop. Check repeat crossings, saves on both sides, failed transitions and interruption during a transfer. Verify people and rewards remain unique after retries.
- [x] Implement lantern use as an explicit exploration action. Reveal marks and viable crossings when their conditions are met, give readable feedback when a condition is missing, and persist the acquired tool and its capability across reloads.
- [x] Implement rescue interaction and survivor movement between gathering points, including follow, wait, extraction and a visible result. Persist each person's status and destination when a route changes or a scene unloads.
- [x] Profile crossing and rescue on Mac and check the visual cues with audio muted and motion effects disabled. [Mac results](BUILD_STATUS.md#meres-end-hush-rescue) record the first residency and timing baseline. Sustained memory stability and uncoached newcomer observations remain open.

**Exit criterion.** On both reference crossing profiles, an uncoached player can recognise Mere’s End, find a way in and out, and explain whom they saved. The route can be resumed after interruption.

## 4. Build a playable route through all eight chapters

- [ ] Reserve mandatory story sites and routes across the Western Hearths, River March, Eastern Holds and Pale Reach in a deterministic, versioned manifest. Add background chunk generation and bounded loading around the player. Carry persistent changes and off-screen events across unloading, and resolve objectives to reachable anchors across regions and the Hush. The versioned route manifest, bounded terrain streaming and first routed objectives are in the Mac build. Broader unloaded settlement and event simulation remain open.
- [ ] Use the [terrain variety](TERRAIN_VARIETY.md), [height and drainage](TERRAIN_HEIGHT.md) and [fort](CASTLE_FORT_DESIGN.md) prototypes where the route needs them. Prove seeded biome transitions, protected roads, downhill drainage and usable crossings, and connect a regional fort to the road network. Check terrain, collision and navigation across seams and keep the overhead view clear. The Mac campaign now has a seeded meadow-to-woodland transition and preserves the fort approaches and coastal crossing. General drainage integration remains open.
- [ ] Integrate the demo's player interactions, inventory, journal and combat controls into campaign exploration. Add targeting, prompts and usable controls for generated sites and their inhabitants, and persist picked-up loot and opened containers without duplicate rewards. Both eastern supply chests persist their contents and appearance across reload. Broader authored loot remains open.
- [ ] Implement physical navigation for NPCs, escorts and carts on generated terrain, crossings and through loaded chunk seams. Account for actor size, closed routes and accessible alternatives, and keep the player, companions and traffic out of obstacles.
- [ ] Extend the quest and dialogue systems to evaluate evidence, character and world facts, track chapter stages, accept clues found early, and present only available choices. Persist committed decisions and one-time rewards together, and provide alternate leads when a witness or meeting is unavailable.
- [ ] Give characters stable identities, schedules and locations across loaded and unloaded scenes. Advance travel, patrols and scheduled events from the shared game clock, pause them in menus and on suspension, and restore actors without duplication after reload.
- [ ] Build a world map and travel guidance for generated regions and both realms. Show discovered landmarks, current position, reachable routes and the next known crossing for an objective beyond the current space. Update guidance when routes change without revealing undiscovered clues. The Mac build tracks the first eastward and return routes and suppresses the sealed Hush crossing. Broader discovery remains open.
- [ ] Add reusable event and encounter support for local commitments, timed rescue windows and off-screen outcomes. Show the stakes and when opportunities change before commitment, preserve outcomes across unloading and saves, and leave recovery time and a route onward after failure. The festival now advances on explicit commitments and persists safe and missing groups. Shared timed and off-screen encounter support remains open.
- [x] Give every chapter a playable greybox objective. Connect the receipt case to one complete ending and a playable journey back to the inn. Test fallback routes, stale loading requests and saves across region and realm boundaries. Sweep at least 256 seeds during development and physically traverse a representative sample. The festival, four eastern objectives, first ending, walk west and 256-seed sweep are implemented. See the [Mac route results](BUILD_STATUS.md#the-kings-road-and-final-relay).

**Exit criterion.** From a fresh campaign save, finish inn to inn on each reference profile, including a run with a failed rescue or missing ally. Use the resulting chapter timings to budget authored content.

## 5. Author Chapters 1–4 and the first rescue

- [ ] Integrate the grain delivery and first visit to Mere’s End before its disappearance. Build the festival emergency, deepen the Fane with lantern puzzles and the Bell Warden, and develop the Mere’s End rescue into distinct extraction, defence and hidden-route outcomes. The Drowned Fane trial now joins the lantern mark, archive sluice, Bell Warden and deeper lens bench.
- [x] Implement levelling rewards with the existing heart-capacity and save support. The Warden and Thornrest award permanent hearts. Combat and quest XP fund guided upgrades and six attributes in Character Details. See the [combat and progression plan](DESIGN.md#combat-and-progression-plan).
- [ ] Observe newcomers fighting with Fighter and Mage, measure the pace of training and tune encounters with representative gear and heart levels. The archive landing supports both callings with starter gear, and both scripted main routes finish without grinding.
- [ ] Extend inventory, equipment, shops and recovery for campaign play. Make acquired tools, consumables, equipped gear, currency and capacity persist, and make purchase, use and reward transactions safe to retry. Surface available preparation at the encounters that require it.
- [ ] Implement the planned dialogue and exploration checks, including visible stakes, attribute modifiers, recorded outcomes and a detail log. Keep required progress reachable through evidence or another contact when a check fails.
- [x] Add reusable dungeon interactions for gates, water levels, switches, revealed inscriptions and shortcuts. Persist their state, support reset and return routes, and make each puzzle readable with sound muted.
- [ ] Build encounter support for enemy patrol, detection, pursuit and disengagement, plus readable attack phases and arena changes for bosses. Preserve defeated enemies and rewards where story state requires it, and provide retreat, preparation and checkpoints around mandatory encounters.
- [ ] Make the journal track evidence, missing people and actionable leads. Place checkpoints and recaps around crossings and choices, and show the consequences of earlier help or losses during the rescue.

**Exit criterion.** Newcomers can follow the clues through the first sustained Hush journey and complete the rescue or move forward after a loss. Both callings can clear the mandatory encounters with preparation available along the main route.

## 6. Author Chapters 5–6 and the regional consequences

- [ ] Build Nessa’s siege, the watchtower investigation and the competing defence commitments. Expand regional fort and ruin placement with road links, quest bindings, inhabitants and usable upper levels where appropriate. Nessa’s fort offers gate defence, crew escort and a guaranteed foot route to the watchtower evidence.
- [ ] Build the returned village, Forest of Bells and Thornrest as distinct interventions. Carry rescued villagers, evidence and alliances into later scenes. Finish the terrain and biome integration needed for the authored routes with seeded woods, swamps, drainage and safe road access.
- [ ] Implement multi-stage defence and evacuation encounters with explicit assignments, rescue capacity and visible progress. Carry survivors, losses, allied commitments and route access into subsequent scenes, including when the player leaves or reloads. Fort relief records the convoy’s position, completed outcomes and potential help with the final crossing.
- [ ] Implement local anchor and settlement state changes that affect access, inhabitants, danger and available services. Reconstruct those changes when a location reloads and keep surviving characters unique across refuges and settlements.

**Exit criterion.** Different choices produce visible differences in who survives and what routes or help are available. Independent exploration and failed local rescues still leave a playable route to the Pale Court.

## 7. Complete the main quest with Chapters 7–8

- [ ] Build the Pale Court approaches, Deep Register, confrontation with Varek, breach and escape. Use evidence, allies and direct action to support the authored branches. The courtyard confrontation and timed escape now preserve their outcomes. The full archive interior and alternate approaches remain open.
- [ ] Build the Last Road, final rescue opportunity and confrontation with the Listener. Implement The Roads Restored, The Last Door Closed, The Open Roads and The Listener’s Bargain with clear requirements and consequences. All four commitments now run at the final relay. The expanded confrontation and final rescue encounter remain open.
- [x] Implement finale prerequisites and commitments as persistent world facts. Present available ending choices with their costs, resolve rescues and ally outcomes once, and keep a reachable sealing route after lost allies or failed rescues.
- [ ] Build the playable return west and inn epilogue. Show what happened to Miri, Lysa, Varek and each affected settlement. Save the ending and resulting world state for continued play.

**Exit criterion.** Complete the authored campaign through normal play on both reference profiles, reach all four endings through their intended choices and verify that every reachable finale state can resolve. Confirm the return journey and reloaded post-ending world reflect the actual outcomes.

## 8. Finish the full game and validate release

- [ ] Complete an authored side story at each regional hub, post-ending exploration and bounded expeditions. Show persistent changes to trade and travel. Add seeded encounter and minor disappearance variants within the measured world and actor budgets. Keep required sites, clues and return routes reachable.
- [ ] Implement regional traders, stock and prices that reflect persistent supply and route state, alongside world-time schedules for shops and traffic. Keep essential preparation obtainable when a trader or route is unavailable.
- [ ] Provide campaign-wide controller and keyboard navigation, current-binding prompts, readable map and journal text, and non-audio cues for critical information. Preserve settings, focus and paused simulation through menus and save/load.
- [ ] Finish the scenery, ambience, music, footsteps and combat audio passes. Review weather, lighting, large text, muted cues, reduced motion and controller-only play across the campaign. Optimise the busiest hub, siege, crossing, evacuation and finale scenes.
- [ ] Run the [campaign acceptance matrix](content/HOLLOW_ROAD_PLAN.md#campaign-acceptance-matrix), including a 2,048-seed release sweep, real route traversal, fresh-player pacing checks, all endings, and save recovery and compatible upgrades around consequential choices. Verify clean install, update and release packaging. The Mac structural route sweep passed 2,048 seeds. The local Mac package passed extraction, signature and launch checks. Human pacing, full variant replays, package upgrades and distribution signing remain open.
- [ ] When Android testing is requested, confirm title-screen readability, ABXY mapping, reconnection and suspend/resume on the packaged build. Verify sustained 30 fps on the conservative hardware tier and record memory, heat and battery. Record the AYN Thor variant, firmware, display and lid behaviour, and test the Retroid Pocket 5 when available. Keep missing hardware evidence visible in the release record.

**Exit criterion.** The release candidate supports the complete main quest and continued play, with campaign, accessibility, save and packaging checks recorded. Hold Android sign-off until the required handheld evidence is available.

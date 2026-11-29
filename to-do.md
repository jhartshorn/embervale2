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
- [ ] Check keyboard play and remaining controller cases on Mac, including ABXY hint profiles, remapping, reconnection and sleep/resume. Confirm the title introduction stays visible when initial focus is set.
- [x] Add grounded walk/run footsteps and contextual ambience; review Fane lighting, the special lantern and visible fire while keeping gameplay cues readable.
- [x] Review decorative-object collision and profile scenery, lighting and audio costs using the [audit](ASSET_PRESENTATION_AUDIT.md); verify mirrored asset provenance before release. Test Android only when requested.

**Exit criterion.** Newcomers can finish both versions of the district using the game’s own guidance, explain the receipt evidence and see what their decision changed. Keep the demo as a regression fixture. Track formal handheld sign-off separately.

## 2. Settle the campaign rules

- [ ] Use the demo evidence to plan the handoff from the receipt case and grain delivery to the physical disappearance of Mere’s End. Settle charter exclusion, anchor failure, the Hush and the Listener’s limits, and define how the existing Fane lantern gains its crossing capability.
For each chapter, map required evidence and decisions that change later routes, rescues and endings. Provide two independent paths for every required inference, and preserve a route to the Pale Court after missed meetings, failed rescues or lost allies.

- [ ] Map Chapter 1, The Road to Mere’s End.
- [ ] Map Chapter 2, The Night of Bells.
- [ ] Map Chapter 3, The Drowned Fane.
- [ ] Map Chapter 4, The Other Side.
- [ ] Map Chapter 5, The King’s Road.
- [ ] Map Chapter 6, The Empty Places.
- [ ] Map Chapter 7, The Pale Court. Make the sealing method available on the mandatory Court route.
- [ ] Map Chapter 8, The Last Road.
- [ ] Define the campaign’s New Game entry, content identity and save/version policy. Update the [design](DESIGN.md), [technical specification](TECHNICAL_SPEC.md) and [quest catalogue](content/QUESTS.md) as the contracts are settled. Treat the duration targets as provisional until the playable spine can be timed.

**Exit criterion.** The evidence graph and outcome matrix identify the prerequisites, alternatives and consequences for each required step from the opening to the epilogue.

## 3. Prove one complete Hush rescue

- [ ] Build paired surface and Hush versions of Mere’s End with recognisable landmarks, a lantern-revealed crossing and an evidenced personal connection. Let the player find Miri, rescue a small group, take a known return route and see who made it back.
- [ ] Implement the minimum shared site and character state, portal transition, journal routing and save/recovery needed for this loop. Check repeat crossings, saves on both sides, failed transitions and interruption during a transfer. Verify people and rewards remain unique after retries.
- [ ] Profile crossing and rescue on Mac to set initial limits for scene residency, actors and transition cost. Use the slice to assess whether the clues and Hush cues are legible with audio muted and reduced motion.

**Exit criterion.** On both reference crossing profiles, an uncoached player can recognise Mere’s End, find a way in and out, and explain whom they saved. The route can be resumed after interruption.

## 4. Build a playable route through all eight chapters

- [ ] Reserve mandatory story sites and routes across the Western Hearths, River March, Eastern Holds and Pale Reach in a deterministic, versioned manifest. Add background chunk generation and bounded loading around the player. Carry persistent changes and off-screen events across unloading, and resolve objectives to reachable anchors across regions and the Hush.
- [ ] Use the [terrain variety](TERRAIN_VARIETY.md), [height and drainage](TERRAIN_HEIGHT.md) and [fort](CASTLE_FORT_DESIGN.md) prototypes where the route needs them. Prove seeded biome transitions, protected roads, downhill drainage and usable crossings, and connect a regional fort to the road network. Check terrain, collision and navigation across seams and keep the overhead view clear.
- [ ] Give every chapter a playable greybox objective. Connect the receipt case to one complete ending and a playable journey back to the inn. Test fallback routes, stale loading requests and saves across region and realm boundaries. Sweep at least 256 seeds during development and physically traverse a representative sample.

**Exit criterion.** From a fresh campaign save, finish inn to inn on each reference profile, including a run with a failed rescue or missing ally. Use the resulting chapter timings to budget authored content.

## 5. Author Chapters 1–4 and the first rescue

- [ ] Integrate the grain delivery and first visit to Mere’s End before its disappearance. Build the festival emergency, deepen the Fane with lantern puzzles and the Bell Warden, and develop the Mere’s End rescue into distinct extraction, defence and hidden-route outcomes.
- [ ] Implement levelling rewards, including earned maximum hearts, using the existing heart-capacity and save support. Tune Fighter and Mage with representative gear and heart levels. Provide preparation and recovery along the main route so mandatory encounters need no repetitive levelling.
- [ ] Make the journal track evidence, missing people and actionable leads. Place checkpoints and recaps around crossings and choices, and show the consequences of earlier help or losses during the rescue.

**Exit criterion.** Newcomers can follow the clues through the first sustained Hush journey and complete the rescue or move forward after a loss. Both callings can clear the mandatory encounters with preparation available along the main route.

## 6. Author Chapters 5–6 and the regional consequences

- [ ] Build Nessa’s siege, the watchtower investigation and the competing defence commitments. Expand regional fort and ruin placement with road links, quest bindings, inhabitants and usable upper levels where appropriate.
- [ ] Build the returned village, Forest of Bells and Thornrest as distinct interventions. Carry rescued villagers, evidence and alliances into later scenes. Finish the terrain and biome integration needed for the authored routes with seeded woods, swamps, drainage and safe road access.

**Exit criterion.** Different choices produce visible differences in who survives and what routes or help are available. Independent exploration and failed local rescues still leave a playable route to the Pale Court.

## 7. Complete the main quest with Chapters 7–8

- [ ] Build the Pale Court approaches, Deep Register, confrontation with Varek, breach and escape. Use evidence, allies and direct action to support the authored branches.
- [ ] Build the Last Road, final rescue opportunity and confrontation with the Listener. Implement The Roads Restored, The Last Door Closed, The Open Roads and The Listener’s Bargain with clear requirements and consequences.
- [ ] Build the playable return west and inn epilogue. Show what happened to Miri, Lysa, Varek and each affected settlement. Save the ending and resulting world state for continued play.

**Exit criterion.** Complete the authored campaign through normal play on both reference profiles, reach all four endings through their intended choices and verify that every reachable finale state can resolve. Confirm the return journey and reloaded post-ending world reflect the actual outcomes.

## 8. Finish the full game and validate release

- [ ] Complete an authored side story at each regional hub, post-ending exploration and bounded expeditions. Show persistent changes to trade and travel. Add seeded encounter and minor disappearance variants within the measured world and actor budgets. Keep required sites, clues and return routes reachable.
- [ ] Finish the scenery, ambience, music, footsteps and combat audio passes. Review weather, lighting, large text, muted cues, reduced motion and controller-only play across the campaign. Optimise the busiest hub, siege, crossing, evacuation and finale scenes.
- [ ] Run the [campaign acceptance matrix](content/HOLLOW_ROAD_PLAN.md#campaign-acceptance-matrix), including a 2,048-seed release sweep, real route traversal, fresh-player pacing checks, all endings, and save recovery and compatible upgrades around consequential choices. Verify clean install, update and release packaging.
- [ ] When Android testing is requested, confirm title-screen readability, ABXY mapping, reconnection and suspend/resume on the packaged build. Verify sustained 30 fps on the conservative hardware tier and record memory, heat and battery. Record the AYN Thor variant, firmware, display and lid behaviour, and test the Retroid Pocket 5 when available. Keep missing hardware evidence visible in the release record.

**Exit criterion.** The release candidate supports the complete main quest and continued play, with campaign, accessibility, save and packaging checks recorded. Hold Android sign-off until the required handheld evidence is available.

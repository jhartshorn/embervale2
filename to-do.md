# To-do

Open items are in priority order. Use the Mac for routine testing; test on Android only when explicitly requested. Completed work and validation evidence are recorded in [BUILD_STATUS.md](BUILD_STATUS.md) and [VALIDATION.json](VALIDATION.json).

## Near-term demo work

- [ ] Run an unassisted quest playtest with someone unfamiliar with the demo. Record confusion, understanding of evidence and choices, where hints are needed, and how long the adventure takes; use the results to inform journal and marker design.
- [ ] Strengthen save and upgrade testing for important quest, heart-health and wagon states. Check in-progress journeys and updates, and test wagon clearance through turns. Current demo saves may be invalidated.
- [ ] Design and implement levelling rewards, including ways to earn additional maximum hearts. The existing heart-capacity and save support are in place; no level-up progression exists yet.
- [ ] Check remaining controller and lifecycle edge cases: ABXY hint profiles, remapping, sleep/resume and reconnection; retain the Mac keyboard workflow.
- [ ] Audit the demo for placeholder scenery and other placeholder assets, including bridges, and investigate higher-quality complementary replacements. Check visual style, scale, licences, interaction and collision behaviour, and target-device performance.
- [ ] Add an atmosphere and audio pass: improve environmental ambience, footsteps, combat and interaction sounds, and review weather and time-of-day presentation.

## World expansion

- [ ] Plan and prototype procedural generation for the full-scale world, including Minecraft-style chunk streaming and background generation/loading around the player. Investigate deterministic seeds and generator versioning, seamless chunk boundaries, persistent world changes and off-screen events, quest marker resolution for unloaded sites and cross-space routing, memory and loading budgets, and save compatibility; validate performance on the target Android handhelds when testing is requested.
- [ ] Prototype terrain variety using the [terrain investigation](TERRAIN_VARIETY.md): woodland clumps, dense forest and swamp, with seeded transitions, protected travel routes, overhead visibility and a Mac performance review. Test on Android when requested.
- [ ] Develop the [terrain-height prototype](TERRAIN_HEIGHT.md) and standalone drainage planner into a streamed world: integrate downhill branching rivers with terrain, roads and crossings; validate drainage, new-world saves, chunk seams and device performance. Current demo saves may be invalidated.
- [ ] Develop the [castle and fort prototype](CASTLE_FORT_DESIGN.md) beyond its fixed Mac playtest sites: add regional procedural placement and road links, quest bindings, inhabitants, accessible upper levels where appropriate, ruins and Android performance testing.

## Post-demo campaign

- [ ] Implement [The Hollow Road main quest](content/HOLLOW_ROAD_PLAN.md). After the demo, settle the campaign rules and prove one playable Hush crossing and rescue, then build the eight-chapter story, branching outcomes and return west. Validate seeded routes, save recovery, controller play and the handheld performance budget as described in the plan.

## Hardware follow-up

- [ ] When a Retroid Pocket 5 becomes available, test controls, text size and performance. The device is currently unavailable; this is not a near-term blocker.
- [ ] When requested, follow up on sustained heat and battery behaviour and record AYN Thor hardware and firmware details. The user has already reported that controls, text size, frame rate and performance are satisfactory apart from the title-screen text issue.

# To-do

Open items are in priority order. Use the Mac for routine testing; test on Android only when explicitly requested. Completed work and validation evidence are recorded in [BUILD_STATUS.md](BUILD_STATUS.md) and [VALIDATION.json](VALIDATION.json).

## Near-term demo work

- [ ] Fix the introductory text partially clipped by the initial title-screen scroll at 1280×720.
- [ ] Run an unassisted quest playtest with someone unfamiliar with the demo. Record confusion, understanding of evidence and choices, where hints are needed, and how long the adventure takes; use the results to inform journal and marker design.
- [ ] Add quest markers tied to the journal and minimap. Distinguish main quests from side quests, let the player select an active quest to track, and show relevant objectives and markers as the quest progresses. Preserve tracking and progress in saves, support controller-first and keyboard navigation, and avoid revealing undiscovered information.
- [ ] Improve combat feel and feedback: review attacks, blocking, enemy warnings, targeting, hit reactions and sound; test Fighter and Mage through the Fane using normal controls, including quarter-heart damage and readability at the current camera distance.
- [ ] Strengthen save and upgrade testing for important quest, heart-health and wagon states. Check in-progress legacy journeys and updates; investigate the temporary old wagon route through a building and test wagon clearance through turns.
- [ ] Design and implement levelling rewards, including ways to earn additional maximum hearts. The existing heart-capacity and save support are in place; no level-up progression exists yet.
- [ ] Check remaining controller and lifecycle edge cases: ABXY hint profiles, remapping, sleep/resume and reconnection; retain the Mac keyboard workflow.
- [ ] Audit the demo for placeholder scenery and other placeholder assets, including bridges, and investigate higher-quality complementary replacements. Check visual style, scale, licences, interaction and collision behaviour, and target-device performance.
- [ ] Improve road boundaries and their transitions into the surrounding landscape. Explore roadside clutter and intermittent fencing or stone walls, while keeping entrances, crossings and wagon routes clear.
- [ ] Add an atmosphere and audio pass: improve environmental ambience, footsteps, combat and interaction sounds, and review weather and time-of-day presentation.

## World expansion

- [ ] Plan and prototype procedural generation for the full-scale world, including Minecraft-style chunk streaming and background generation/loading around the player. Investigate deterministic seeds and generator versioning, seamless chunk boundaries, persistent world changes and off-screen events, memory and loading budgets, and save compatibility; validate performance on the target Android handhelds when testing is requested.
- [ ] Investigate terrain variety, including swamps, small woodland areas with clumps of trees, and dense forests. Consider seeded placement, visual transitions, navigability, settlement and river clearances, and Android performance.
- [ ] Investigate modest variations in terrain height away from settlements and rivers. Consider keeping those areas and their approaches flat, and assess slopes, traversal, roads, drainage, procedural generation and compatibility with existing saves.
- [ ] Develop the [castle and fort prototype](CASTLE_FORT_DESIGN.md) beyond its fixed Mac playtest sites: add regional procedural placement and road links, quest bindings, inhabitants, accessible upper levels where appropriate, ruins and Android performance testing.

## Hardware follow-up

- [ ] When a Retroid Pocket 5 becomes available, test controls, text size and performance. The device is currently unavailable; this is not a near-term blocker.
- [ ] When requested, follow up on sustained heat and battery behaviour and record AYN Thor hardware and firmware details. The user has already reported that controls, text size, frame rate and performance are satisfactory apart from the title-screen text issue.

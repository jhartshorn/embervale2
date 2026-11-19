# To-do

Items are ordered by current priority; revisit the order as playtesting and device results come in.

- [x] Build and test the current demo on Android and AYN Thor. The user reports that controls, text size, frame rate and performance are fine; the title-screen text issue remains open below.
- [ ] Fix the introductory text partially clipped by the initial title-screen scroll at 1280×720.
- [ ] Test the demo on the Retroid Pocket 5, including controls, text size and performance. Check sustained heat and battery behaviour and record AYN Thor hardware/firmware details when available.
- [ ] Run an unassisted quest playtest with someone unfamiliar with the demo. Record confusion, understanding of evidence and choices, where hints are needed, and how long the adventure takes; use the results to inform journal and marker design.
- [x] Review the gameplay camera zoom. The user reports that the current view works well; no measurement of the original 200% ground-area target is recorded.
- [x] Implement the [Kenney buildings plan](KENNEY_BUILDINGS_PLAN.md): replace village buildings and the inn with consistently scaled Kenney kit designs, preserving entrances, roof hiding, settlement routes and existing saves. Mac and Android emulator checks are recorded in [BUILD_STATUS.md](BUILD_STATUS.md); remaining handheld checks are listed above.
- [x] Complete the controller-only usability pass from the title screen through the demo, as accepted by the user.
- [ ] Check remaining controller and lifecycle edge cases: ABXY hint profiles, remapping, sleep/resume and reconnection; retain the Mac keyboard workflow.
- [ ] Improve combat feel and feedback: review attacks, blocking, enemy warnings, targeting, hit reactions and sound; test Fighter and Mage through the Fane using normal controls, including readability at the revised camera distance.
- [x] Introduce an MVP minimap showing the player, nearby roads and discovered locations on the surface and in the Fane; test on Mac.
- [ ] Design and implement levelling rewards, including ways to earn additional maximum hearts. The existing heart-capacity and save support are in place; no level-up progression exists yet.
- [ ] Add quest markers tied to the journal and minimap. Distinguish main quests from side quests, let the player select an active quest to track, and show relevant objectives and markers as the quest progresses. Preserve tracking and progress in saves, support controller-first and keyboard navigation, and avoid revealing undiscovered information.
- [ ] Strengthen save and upgrade testing for important quest and wagon states. Check in-progress legacy journeys and updates; investigate the temporary old wagon route through a building and test wagon clearance through turns.
- [ ] Audit the demo for placeholder scenery and other placeholder assets, including bridges, and investigate higher-quality complementary replacements. Check visual style, scale, licences, interaction and collision behaviour, and target-device performance.
- [ ] Add an atmosphere and audio pass: improve environmental ambience, footsteps, combat and interaction sounds, and review weather and time-of-day presentation.
- [ ] Improve road boundaries and their transitions into the surrounding landscape. Explore roadside clutter and intermittent fencing or stone walls, while keeping entrances, crossings and wagon routes clear.
- [ ] Plan and prototype procedural generation for the full-scale world, including Minecraft-style chunk streaming and background generation/loading around the player. Investigate deterministic seeds and generator versioning, seamless chunk boundaries, persistent world changes and off-screen events, memory and loading budgets, and save compatibility; validate performance on the target Android handhelds.
- [ ] Investigate terrain variety, including swamps, small woodland areas with clumps of trees, and dense forests. Consider seeded placement, visual transitions, navigability, settlement and river clearances, and Android performance.
- [ ] Investigate modest variations in terrain height away from settlements and rivers. Consider keeping those areas and their approaches flat, and assess slopes, traversal, roads, drainage, procedural generation and compatibility with existing saves.
- [ ] Develop the [castle and fort prototype](CASTLE_FORT_DESIGN.md) beyond its fixed Mac playtest sites: add regional procedural placement and road links, quest bindings, inhabitants, accessible upper levels where appropriate, ruins and Android performance testing.

# Mere’s End Hush rescue proof

This slice follows the [campaign world and save contracts](HOLLOW_ROAD_PLAN.md#world-quest-and-save-contracts) and the [Chapter 3 and 4 rules](CHAPTERS_2_4.md). It proves the journey from the River March surface through a single stable Hollow Road to Mere’s End and back with one group. Use greybox content and the project’s existing early Fighter and Mage loadouts. The other evacuation plans, Bell Warden, regional consequences and finale belong to later roadmap stages.

Use the `hollow-road-v1` campaign checkpoint and the Wayfarer’s Rest opening as the starting point. The opening already supplies the grain delivery, lantern acquisition, evidence, Fane and two reference crossing profiles. `python3 tools/run.py primary-campaign-test` exercises those paths and the signed district handoff. Extend the campaign checkpoint with a validated Hush space, stable anchors and survivor records.

## Run the implemented rescue

Start a primary campaign with either reference seed and finish the receipt case. The inn epilogue’s **Follow the lead to Mere’s End** opens the rescue lead. Use **V** on keyboard or **D-pad up** on a controller to raise the lantern. The pack offers the same action. Run `python3 tools/run.py hush-rescue-test` for the routed Mac replay and `python3 tools/run.py hush-profile` for the native render sample. The [build status](../BUILD_STATUS.md) records completed checks and the remaining human playtest.

## Playable route

1. Start from the primary campaign with ordinary movement, interaction, map, journal and save controls. Let the player visit Mere’s End while it is present and recognise its square, storehouse and bell. The miller’s route sketch gives the same identifying layout independently. A repeatable proof setup can supply earlier chapter prerequisites. The present village, the empty meadow and the later Hush landmarks still need to be experienced in play. Commit the village transfer after the player leaves its footprint.
2. Follow a lead to the Fane. Obtain the surveyor’s lantern from its existing chamber if needed. Teach its explicit use on an inscribed mark, then upgrade the same lantern at a greybox Fane mechanism. Lysa can identify Miri’s pendant and give it to the player. If she is absent, her mending box, Miri’s dated note and the carter’s separate handover entry give an independent route. Preserve the pendant after crossing.
3. Use the upgraded lantern at the Fane threshold. The unstable boundary, the usable waystone or old route, and the evidenced connection to Miri all have to be present. The journal and a distinct text and shape cue identify each missing condition. The threshold instruction corroborates Lysa’s account of the three requirements. The waystone inscription and the Fane route diagram offer separate ways to identify the route. When the opening is revealed, show the familiar Mere’s End sign and a separate Enter prompt. Cue the return anchor on arrival.
4. Follow the Hush route to the square, storehouse and bell, retaining their relationship to the original road. Confirm survival by speaking to Miri or by reading her notice in the square and the storekeeper’s list outside the storehouse. The journal can name Miri as missing before this discovery. Once survival is known, point to the gathering place and the arch back to the Fane.
5. Recruit Miri and two individually named neighbours for the rapid extraction leg. Allow follow and wait orders and a reachable safe gathering point before the threshold. Show who is ready and who is still waiting before the player commits. Allow the player to go back alone and return to continue. Credit each person on arrival at the surface refuge and show the named returnees there, with matching journal outcomes. People still in the Hush retain that destination and outcome.

## State and transition checklist

| Contract | Minimum proof |
| --- | --- |
| Shared site | One durable Mere’s End ID with distinct present surface, taken surface and Hush placements. Reuse the landmark anchors and orientation. Site placement is independent of charter status and the residents’ rescue outcomes. |
| Individuals | Give Miri and each neighbour a stable ID. Persist each person’s known condition, current space and anchor, last safe gathering point, and rescue outcome. Follow and wait change the intended destination. Reload paths from saved anchors and materialise each ID at most once. |
| Discovery and journal | Persist lantern acquisition and its two capabilities, pendant provenance, known landmarks and crossing state. Resolve the next lead to a reachable anchor in the current space or to the known crossing when the objective is elsewhere. Refresh guidance after transfer, re-entry and extraction. |
| Crossing | Pair stable entry and return anchors. Prepare destination collision and the short navigation route with controls and simulation paused. Publish the destination space and safe anchor together at a verified boundary. A failed preparation restores playable source state and preserves the previous verified checkpoint. Obsolete requests cannot attach after a new session. |
| Save and outcome | Use the campaign checkpoint path. Persist active space, safe anchors, site placement, evidence, person records and completed extraction IDs. Commit each arrival with its outcome and any reward claim in one save transaction. Interrupted escorts resume at the last safe gathering point. Already returned people stay at the refuge. An invalid pose recovers at a validated local anchor or the authored surface refuge while keeping committed facts. |

## Mac verification

Run headless state and persistence checks alongside a real-scene pass through the collider routes. Use the ordinary deterministic seed entry. Each reference profile should carry the player across its authored River March route to the same Fane threshold and on through the Hush. The River March crossing and the Hollow Road are separate legs.

| Reference seed | River March profile | Minimum end-to-end coverage |
| --- | --- | --- |
| `00000000` | Flooded span | Reach the Fane using a valid alternate or repaired route, use the lantern, take Miri’s group to the surface refuge, and reload the outcome. |
| `00000001` | Guarded span | Reach the Fane using permitted passage or the foot route, use the lantern, take Miri’s group to the surface refuge, and reload the outcome. |

Exercise both callings on both seeds with routed inputs. Across those runs use the witness route and written fallback, and cover keyboard and controller navigation. Keep failure injection and pre-staged saves in isolated QA runs. Record the profile and source revision with the result.

| Case | Expected result |
| --- | --- |
| Missing tool, upgrade or crossing condition | A specific readable cue directs the player to the next action. The portal opens only when the requirements are met. Repeated use preserves one lantern, pendant and crossing record. |
| Save and reload on both sides | Recreate the correct variant, anchor, known return, survivors and recap. The player can leave on foot after each reload. |
| Failed or stale destination preparation | Return control at the source anchor with the same tools, evidence and people. A fresh request succeeds after the failure is removed. A late result from an obsolete session leaves the current session intact. |
| Suspend or terminate during transfer | Test interruption before checkpoint publication and after a verified arrival. Restart at the last verified source or destination checkpoint as appropriate. Any in-progress inactive write leaves the previous valid copy readable. |
| Wait, abandon, re-enter and extract | Return alone while the group waits, re-enter, tell the group to follow and finish the leg. Reload after a completed arrival and repeat the interaction and crossing. Each person and any reward occur once. Test an interruption during escort and recheck the last safe gathering point. |
| Uncoached play | Observe one newcomer per seed starting with visible in-game guidance and no walkthrough. Ask which landmarks they recognised, why the threshold opened, where they would return and whom they brought back. Record route choices, stalls, prompts needed, and elapsed time by leg. Exercise the same cues with master volume muted and reduced motion enabled. |

For a native Mac profile, run the full route at 1280 × 720 in the Compatibility renderer. Capture the first entry and at least ten warm round trips, including one populated rescue. Record the Mac and build revision, frame-time p95, transition p99 and maximum, peak and post-return process memory, resident gameplay spaces and chunks, active actors and path requests, and checkpoint time. Check that the settled world returns to one active gameplay space, that the escort uses no more than the three authored group members, and that repeated visits do not steadily retain chunks, actors or memory. Use the capture to set the initial residency, actor and crossing budgets, with observed limits and any remaining stalls in [BUILD_STATUS.md](../BUILD_STATUS.md) and [VALIDATION.json](../VALIDATION.json). Keep newcomer observations separate from scripted runs.

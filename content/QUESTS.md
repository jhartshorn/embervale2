# Quest catalogue and tracking

`quests.json` is the authored catalogue. Quest IDs are durable, namespace-qualified IDs, independent of displayed names. `kind` is `main` or `side`; catalogue order determines display and completion fallback order. The save stores `quest_tracking_version`, `quest_catalog_version`, `tracked_quest`, `quest_unlocks` and `quest_progress`. An empty tracked ID means the player explicitly chose not to track a quest. Unknown IDs and their progress are retained even when their content is unavailable. A save from a newer incompatible tracking or catalogue version is rejected without overwriting it. Version 1 is also the migration target for saves written before quest tracking existed.

**Steal Back the Dawn** is the main quest in new primary campaigns. The alarm at Wayfarer’s Rest leads to a Hollowed attack and the inn ward. The market rescue points to the Sunken Fane. The player takes the lantern, clears both galleries in either order, wins the second lens from the Bell Warden and leads the missing scout through the arch. Her rescue opens the road to Nessa, Thornrest and Varek. The Court escape leads to the final relay and the inn epilogue.

The two gallery doors lead around a loop. A Hollowed guard holds the main passage and a wraith covers the side passage. The lantern and the two defeats open the north gate. The landing offers an optional rest checkpoint. The Warden’s defeat saves the lens and heart together. An early victory saves the heart immediately and lights the lens once the market rescue ends. The north stair and the entrance stair both lead to the arch. Interact or raise the lantern there to reveal the Hollow Road.

Older Dawnfire saves keep open archive gates, completed fights and the archive checkpoint. An older save between the Warden and the lens bench receives its lens on returning to the district after the market rescue. The original receipt investigation retains its own clues and mechanism.

The district checkpoint stores `dawn_quest` when a new campaign is created. Its value records whether the player has answered the alarm. The opening enemy, market rescues, lantern, and returned survivors drive the gold guide. The return arch names which followers are close enough to cross and explains when their departure would close the far-side watch option. After Open Roads, the saved survivor locations determine how many neighbours remain on watch. The committed ending stays recorded when they come home.

Campaign checkpoints created before the rewrite retain the receipt route and their original quest progress. The [original campaign plan](HOLLOW_ROAD_PLAN.md#campaign-evidence-graph-and-outcome-handoffs) describes those chapters. The standalone receipt demo and ferryman quest continue to use the `receipt` and `ferry` catalogue resolvers.

## Review and revision

Three independent agents used fictional IGN, Famitsu and Guardian reviewer perspectives. Each round reviewed the version produced by the previous round.

| Round | Changes made after review |
| --- | --- |
| 1 | Spawned the Fane attacker after the drain, marked the Warden’s rest point, guided players to nearby market groups, and shortened the inn ending into a reunion. |
| 2 | Showed how the Dawnfire seals a crack, made the arch ask players to wait for Miri, and gave the journey east a lead from Miri herself. |
| 3 | Made the drain wheel work in one press, gave tracked relay preparations a gold marker, and had Miri introduce the two neighbours you can rescue. |
| 4 | Marked the Court escape lane before the countdown, tied opening interaction prompts to real focus, and gave a failed fort defence a clear recovery scene. |
| 5 | Connected the Court escape to the Dawnfire at the relay, added a one-sentence journal recap, and moved Miri to the inn after the finale. |
| 6 | Replaced the old title introduction, clarified that the finale frees the fire, and pointed out the option to rescue remaining neighbours before leaving the Fane. |

For future simple authored quests, the `catalog` resolver supports `auto_start`, `objective`, `completed_objective`, `space`, `target`, and a `stages` dictionary keyed by stable stage IDs. A stage can override `objective`, `space` and `target`. Game systems call `unlock_quest(id)`, `set_quest_stage(id, stage)` and `complete_quest(id)` on committed gameplay events. Those operations mark the session dirty; callers request a safe checkpoint. The persistent progress dictionary retains the selected stage and completion state without exposing its contents directly to UI code. More complex branching can use a purpose-built resolver backed by authoritative world facts.

A target is a stable world location ID, never a raw undiscovered coordinate. `marker_target()` returns it only when its space matches and the location is in the player's discovered set. The existing cart is a special moving target known once the carter is encountered or the task is accepted. Dungeon targets use discovered `room/<id>` identifiers. Presentation layers resolve authorized IDs to positions and must handle absent/unloaded locations safely. New full-world content must register each target ID in a shared location resolver with its space, stable site/anchor identity and discovery rule; IDs for unloaded sites must resolve from persistent world data rather than requiring a live scene. Cross-space route planning, dynamic off-screen entities, that location resolver and content migration across incompatible catalogue versions are future work for the full world.

A selected quest is automatically replaced by the first active catalogue quest when it completes; choosing no quest is respected. Existing main and side entries are displayed independently of selection. Never derive quest truth from marker visibility, the active journal page, scene loading order or procedural decoration.

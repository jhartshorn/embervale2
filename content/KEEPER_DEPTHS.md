# The Warden and the crossing

These six spaces belong to the authored Story journey. None of their new side paths is required to finish the campaign. Fighter and Mage have the same access to the lamp, signals, companions and routes.

| Place | What to try |
| --- | --- |
| Sunken Fane | Raise the lamp in the survey chamber. Follow luminous footprints south through the opened wall. The ledger records the Warden’s original orders and keeps the room open on future visits. Lowering the lamp inside never locks the door. |
| The Hush | Watch the six-finned light guide a child back to her mother, then follow it to see whom else it brings home. Between the marsh and bell fights, raise the lamp by the two calls. Count the rings. Answering the double knock gives Iven an extra 0.8 seconds to hold the Watcher open each cycle. The other voice permits another try. |
| Tidewatch Sea Gate | Stripes announce the incoming tide over two low sections. Cross on the ebb, or take the long western walk. Blue water costs 24 Focus or Mana once per tide. |
| Stillmere Pressure Gallery | A pressure jet strikes one side at a time. Watch the stripes fill, jump or switch lanes before the knock. A jet costs one health point. Lure a guard into the warning for a stagger and 24 damage. |
| Highwater Hush | After clearing the Drowned Court, raise the lamp on either western route to find a pair of mirrors. Step through one to swap routes and have a reflection absorb a single Warden hit. |
| Highwater Headworks | Watch for boats off the entry bridge. Back from the Hush, signal Iven at the left wheel while fighting the final guard. His chain catches the guard for 38 damage and a stagger. Answer his two lights at the main control to release the water. |

## People who come back

* Finish Iona’s coast story for a green sail and a six-second ward on approaching the Drowned Court.
* Help Nole in The Missing Rung for a punt carrying the last families and an automatic catch on the sluice chain.
* Finish the Bellwether story for an audible bell and 0.42 seconds of additional warning on each Flood Warden surge.
* Restore the names of Tavi, Orsa and Renn to find them on the reed walk. They extend every opening in the Warden’s armour by 0.8 seconds.

A visit owns its tide, pressure, scene and combat state. Resuming a checkpoint restores story outcomes and the discoveries `scriptorium` and `candle`. A failed discovery save can be retried. Reduced motion keeps static warning stripes and poses in place of travelling figures. The rings, striped lanes, lamps and on-screen prompts carry the cues when audio is muted.

## Local art and sound

* The child, parent, evacuees, drowned, reflections and watchkeepers use the existing KayKit Rogue, Ranger, Rogue Hooded, Knight and Mage GLBs and their embedded palette materials. The medium General and MovementBasic rigs provide Idle_A and Walking_A.
* The ledger room uses `assets/scenery/fane/round_tiles.png`, the Fane’s stone, wood and trim, and the shared evidence ledger and lanterns. The lamp, mirror discs and chain links use generated geometry and sea-glass and brass materials.
* The green sail and punt reuse `authored_fishing_boat.gd` and its sail shader. Flooded decks use `river_water.gdshader` with per-lane surface meshes and foam.
* The journey’s existing synthesized bell, knock and paired call in `authored_ambience.gd` accompany rescues, warnings and replies. No new downloads or audio bus are needed.

## Repeatable Mac checks

Run the following from the repository root. The suite uses isolated saves, including an injected failed write, and stages travel between the six maps. Use the authored campaign suite for continuous route coverage.

```sh
build/tooling/Godot.app/Contents/MacOS/Godot --headless --path . --fixed-fps 60 --script res://tests/keeper_depths_suite.gd -- --qa-local
build/tooling/Godot.app/Contents/MacOS/Godot --path . --fixed-fps 60 --resolution 1024x576 --script res://tests/keeper_depths_suite.gd -- --qa-local --pictures
```

The second command writes gameplay frames to `build/depths-*.png` for review.

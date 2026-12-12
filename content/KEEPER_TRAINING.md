# Keeper training

Open **Journal → Keeper training** or choose **Train** when setting up camp. Pick an ability for each of two slots, a specialisation and a weapon. On the road, switch slots with **1 / 2** or **D-pad left / right** and use the selected ability with **F** or **L1**. The menu displays your current bindings.

You can train between fights. Selecting the other slot’s move swaps the two. Each successful change saves immediately at your existing checkpoint, without resting or advancing time. The first slot is active when you load a journey. If a save fails the old equipment stays in effect.

## Learn from the valley

Earn marks as you help people. A restored wayside, a lamp echo or a resolved road encounter earns one mark each. A completed regional story, including Brine Head, earns two. Following the main story alone gives enough marks to reach level six. Each event counts once, even on journeys that predate training.

| Level | Marks | Fighter | Mage |
| --- | ---: | --- | --- |
| 1 | 0 | Shove and Ward | Shove and Ward |
| 2 | 1 | Shield bash interrupts a foe ahead and stuns for one second. | Chain lightning leaps from a foe ahead to two others within reach. |
| 3 | 3 | Counterattack parries the next hit within two seconds and strikes back. | Mirror image leaves a double to take one hit within eight seconds. |
| 4 | 5 | Iven teaches Whirlwind cleave to hit foes on all sides. | Iven teaches Frost field to chill and damage foes for four seconds. |
| 5 | 8 | Unbreakable guard stops damage from any direction for two seconds. | Teleport moves up to five metres forward over clear ground. |
| 6 | 12 | Spectral strike cuts through a line of foes up to eight metres away. | Summon Hush guardian calls a knight to defend a spot for six seconds. |

Meet Iven in the first Hush to learn his technique even if you earned five marks on the roads. Spells and skills respect walls, shelter and shielded cores. Blink from solid ground outdoors or in a dungeon. Face a different direction if the way is blocked.

From level three choose **High tide** for 25% more damage from your calling’s learned abilities or **Low tide** to reduce ability costs by a quarter, rounded up to a whole point. Revisit training to change paths. The First ability and Second ability menus show the current costs in Focus or Mana.

## Find equipment

- **Waysteel** trades one point of quick damage for two points on a heavy hit. Restore a wayside, find a lamp echo, settle a road encounter or finish a regional story.
- **Emberbound** adds one point to quick hits and two to heavy hits. Finish a regional story or collect four marks from waysides, echoes and road encounters.
- **Stormbound** adds 10% weapon damage and two more points to heavy hits. Recover the map treasure or settle any three road encounters.

## Art, sound and checks

The [KayKit models and textures](../assets/kaykit/PROVENANCE.md) supply the Knight, Mage, sword and staff. The guardian and mirror image use the same rigs, with translucent tints. Weapon finishes correspond to the [equipment illustrations](../assets/loot/PROVENANCE.md). Combat uses the existing melee and spellcasting clips, with original Godot geometry for the buckler, light blades, lightning, rings and ice. Impact, parry, spell and training cues use the game's volume-controlled [soundscape](../src/audio/soundscape.gd) and existing [audio sources](../assets/audio/PROVENANCE.md).

On Mac, run the isolated checks from the project root.

```sh
build/tooling/Godot.app/Contents/MacOS/Godot --headless --path . --fixed-fps 60 --script res://tests/keeper_training_suite.gd -- --qa-local
python3 tools/run.py authored-camp-test
```

The training replay enters through the title with both callings. It stages later quest credit and stationary enemies to check each ability, equipment, specialisation, input, compact layout, save failure and Continue. It does not measure full-journey difficulty.

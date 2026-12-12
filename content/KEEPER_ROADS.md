# Along the roads

Look for a small amber star with a spark above it. The first one is by a cloth merchant on the way to Alder Bridge. Approach and use **Interact**. **Decide later** leaves both answers open. Some travellers leave a short trail to a second star. The trail and its directions survive a checkpoint. Look in the Journal if you lose the thread.

Each of the thirty encounters has two endings. Return to a pennant to read the one you chose. Each completed encounter earns one training mark. To find a Stormbound weapon early, follow the wounded climber’s map on the climb to Ashspine. Completing any three road encounters also unlocks the weapon.

| Part of the valley | Leads |
| --- | --- |
| Inn to Tidewatch | Din’s wagon, a dripping stranger, a wounded climber, porters on the pass, an auction list |
| Brine Head and the western roads | Mourners, your other camp, a barrel of cider, a stone doorstep, fireflies |
| Mirecross to Brackenfold | A tiny toll, a singing tile, a stranded tailor, a pigeon, a buried clock |
| Bellwether, Hewn Pine and Stillmere | A broken bell, a footprint in stone, a torn sack, a door, a mason’s boat |
| Reedharbor to the desert | A paper skiff, a cold fire, bottled daylight, an hourglass maker, a red vane |
| Coast and high country | A quarry mirror, a whispering barrel, a Cloudfold wagon, an apprentice, a single boot |

## What the lamp reveals

After finding Iven’s lamp in the Fane, raise it outside. The glowing bootprints face the nearest undiscovered memory. While you’re following a short trail they point to its last star. Treat the prints as a bearing. You may need to walk around a hill or find a crossing. Entering a house pauses the outdoor trail.

Look for an upside-down lantern over each memory. **Interact** records it and awards a training mark once. Lowering the lamp hides the memory. To see an earlier one again, raise the lamp at the same spot.

Try the old river crossing about sixty metres north of Alder Bridge. With the lamp up, approach either bank and bind the missing span. Its boards and rails will support you even after you lower the lamp or load your journey. The other eleven memories reach from the inn to the Headworks. Find the old boot room just east of the Fane stairs, or the outline of a school on the forest road.

## Assets and checks

- The travellers use the [KayKit characters, texture atlases and animation rigs](../assets/kaykit/PROVENANCE.md). The procession and the stranger follow the grade of the road. Motion off leaves the trail and destination visible.
- [Quaternius’s wagon, sacks, crates and barrels](../assets/scenery/props/PROVENANCE.md) sit alongside the valley’s campfire and survey lantern. The cottage, chests, bridge and smaller goods use the existing timber and cobblestone materials, emissive glass and cloth.
- The valley’s synthesised wooden knock marks a new lead. The bell plays different notes for a road ending and a memory. Written prompts and permanent markers convey the same information with sound off.

Run this isolated replay on Mac from the project root.

```sh
build/tooling/Godot.app/Contents/MacOS/Godot --headless --path . --fixed-fps 60 --script res://tests/keeper_roads_suite.gd -- --qa-local
```

It stages the approaches to all thirty encounters and twelve memories, uses the live interaction menu, verifies clues and checkpoint recovery, and walks both ways across the restored span. Patrols are disabled during these checks. It leaves the journey’s existing safe spawn in place.

# The keeper’s journey

Start **Story Mode**, choose either calling and talk to Mara in the inn yard. Her brother Iven knocks twice for supper. Mara answers once. The well just south of the fruit stall is making the same sound. You can answer it before meeting Iven.

## Out of the valley

- **Journal → Keeper’s notebook** records clues and directions. Open the Journal with **J** or from Pause. Use the arrows or the left stick to read longer entries.
- **Journal → Keeper training** shows the next level, both ability slots, specialisations and weapons. The same options are available at camp. See [the two callings and their equipment](KEEPER_TRAINING.md).
- **V** or **D-pad up** raises or lowers Iven’s lamp once you find it in the Fane. Follow blue prints to a memory. Amber stars mark strangers or objects you can examine in daylight. See [the 30 encounters, eight trails and 12 memories](KEEPER_ROADS.md).
- In the Hush, watch where the six-finned light leads the child. Look for the same light again beyond the marsh. The [six dungeon routes](KEEPER_DEPTHS.md) cover the ledger, signals, tides, jets, mirrors and the last sluice. They also show how Iona, Nole, Bellwether and the three watchkeepers can help you.

## The pilot gate

Nole can open the gate wide or drain the water slowly. Both routes save the family. Opening wide floods part of the Saltfen Causeway. Board the punt beside either red flag or go around the water. To keep the road dry, choose to defend the gate. Stay near the wheel, defeat both waves and secure the wheel. If you retreat before the last attacker falls, Nole closes the gate and you can try again.

After meeting Iven, you can send Mara word from the Forest Post in eastern Briarstead, or from the wayside pigeon loft once you’ve restored it. Do this before sounding the lake at Reedharbor. Clearing the Larchglass grate also gives you a key. Follow the [two addresses in Reedharbor](TWO_DOORS.md) to investigate.

## After the charter

You can keep exploring with either charter. The main quest ends at the decision. The local guide and Journal lead you through the optional walk. The exit stays available. Leaving before you reach the twin lights returns your companion to their starting point for the next visit.

**Keep watch** to take the first shift. Cross back into the Highwater Hush, turn east from the entrance and go north to the landing. Raise the lamp for Fen. Guide her back to the lights at the entrance. She waits whenever you lower the lamp.

**Retire the crossing** to walk the last stretch with Iven. Meet him next to the charter table. Cross the long bridge to the south together. The iron bar stays on the arch.

At the twin lights, wait for your companion and interact. Back at Wayfarer’s Rest, knock twice at the inn’s front door. Take the east stairs inside to the Guest Loft and set another place for supper. **Journal → Read the ending** lets you revisit the final scene’s text.

## Saves and materials

The adventures share your current Story slot. Discoveries and decisions save at safe checkpoints. If a write fails you can retry the action. Existing journeys keep their story progress and earn training credit from earlier milestones. A journey already past the pilot gate keeps its previous dry road. A completed journey can begin its charter’s walk at the Headworks.

The family and companions use the [KayKit characters, palette textures and walking clips](../assets/kaykit/PROVENANCE.md). Tess and Fen use Ranger, Pip and Mara use Rogue, and Iven uses Rogue Hooded. The punt uses the valley’s fishing boat hull. The water uses the same grain and fracture textures as the river. Timber, pennants, lamps and the extra bowl use settlement materials and mesh batches. The existing [Story ambience](../src/audio/authored_ambience.gd) synthesises the bell, single knock and paired call. Text, lamp pairs and visible signals also carry the cues. The linked chapters identify additional models, textures and audio.

## Mac checks

Run the isolated replays from the project root.

```sh
python3 tools/run.py test-all keeper-homeward-test mire-sluice-test keeper-training-test keeper-roads-test keeper-depths-test two-doors-test keeper-epilogue-test
python3 tools/run.py authored-campaign-test
```

The focused replays stage long journeys and some combat states. They exercise interactions, movement, recovery after failed writes and both endings. The longer campaign replay checks Fighter and Mage progression, older saves and compact layouts. It uses assisted travel and combat and does not measure a first-time player’s completion time.

# The House With Two Front Doors

After clearing the Larchglass intake, check the Keeper’s notebook for a key tagged **Mending Room**. In Reedharbor, show it to Lise in the southwest or lay it against the old shoreline chart in the northwest Sounding Room. The clues work in either order. The original chart reading returns after the discovery.

Bring both clues to the hearth in the Mending Room. Raising Iven’s lamp reveals the house that stood there before the dam. Fish behind the window bars, the old door and a second speaker distinguish the rooms even with motion or audio disabled. The ordinary exit stays open throughout.

## Endings

- **Let them meet at the door** brings father and daughter together in lamplight or daylight. Both remember the last pencil mark.
- **Carry a letter uphill** leaves a delivery in the notebook. Lower the lamp and give Lise the letter. It stays on the mantel beside the new set of height marks.
- **Leave the key in the lake** keeps the two households separate. Visit each by changing the light to hear both halves of the ending.

**Decide later** keeps all three choices available. Each discovery, choice and delivery writes to the existing journey slot. A failed save leaves that action available to retry. Older saves after the intake can begin in either room. Loading always uses the last safe checkpoint.

## Production notes

- Lise uses the existing KayKit Ranger. Oren uses the Barbarian with a local translucent overlay for his appearance in the lake. Both use the settlement animation library and respect the motion setting.
- The brass key, hinged pine door, height marks and fish use the settlement mesh batches, existing stylised wood planks, fabric grain and joinery shader. The envelope and survey marks reuse the evidence props. Only the Mending Room camera gets the depth fog and lake colour.
- The existing Story ambience bus supplies pitched knocks, bells and the two-knock reply. Every cue has a visible counterpart. No external downloads or new recording licences are needed.

The Mac replay in `tests/two_doors_suite.gd` stages the journey at Larchglass, places the player on the porches and walks through both interiors. It checks both clue orders, the original chart, the lamp, deferring the choice, a failed choice write, all three endings and the characters on return.

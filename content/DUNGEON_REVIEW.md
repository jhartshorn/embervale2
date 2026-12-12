# Reviewing the six Story interiors on Mac

Start **Story Mode → New journey · Fighter** or continue a saved journey. The [campaign guide](HANDCRAFTED_CAMPAIGN.md#dungeons-and-hush-crossings) lists the main objectives and the optional paths. Both callings can use every path.

## Camera tour

Run these commands from the project root with Godot 4.7.2.

```sh
python3 tools/run.py import
python3 tools/run.py dungeon-review --audio-driver Dummy
```

The tour follows the title buttons, uses temporary saves and stages the Fighter at five positions in each area. It checks that the player is grounded and saves the actual camera view with the HUD. Open the following sheets in `build/dungeon-review/`. The first frame is the in-game atlas. Files ending in `-0.png` through `-5.png` are the full-size originals. The command replaces the current captures, so copy them elsewhere before comparing revisions.

| Sheet | What to look for | What to listen for in live play |
| --- | --- | --- |
| `fane.png` | The paired lamps turn west. The stocked shelves surround the archive fight. The open arch fills the doorway. | Drops resonate more clearly near the survey stone. |
| `hush.png` | The candle island leaves the procession unseen until the two approaches meet near the bell. | A reversed bell swells over the wind. |
| `sea_gate.png` | The cargo jetty meets the tide piers alongside the warning stripes. The broken docks sit outside the rail. | Wood creaks and a chain rattles near the piers. |
| `pressure_gallery.png` | The intake rotors, balance beam and three outfalls distinguish successive levels. Keep the intake spur in view at large text sizes. | Valve hisses grow louder on descent. |
| `headworks.png` | The high gantry and lower deck give two views of the same turning wheel. | Links and the loaded wheel grow louder near the sluice. |
| `headworks_hush.png` | The entrance and ruined arches leave the player visible. Both paths lead to the half-circle of signal lights. | Bubbles and low overtones rise near the watch platform. |

### Art and audio

The [model inventory](../assets/scenery/props/PROVENANCE.md#fane-archive-and-tidewatch) identifies the five Quaternius models and their textures. The [floor inventory](../assets/scenery/fane/PROVENANCE.md#hush-and-highwater-paving) links each CC0 paving map to its source. The [sound inventory](../assets/audio/dungeons/README.md) pairs the six original stereo loops with the background recordings. The music and quest effects play separately.

## Walking and listening checks

```sh
python3 tools/run.py test-all dungeon-layout-test dungeon-ambience-test authored-cartography-test keeper-depths-test handheld-ui-test
python3 tools/run.py authored-campaign-test
```

The layout test walks alternate paths in both directions with enemies cleared. It compares closed gates to collision, checks them again after unlocking, and switches motion off and on in every room. The encounter suite checks the bell reveal, hidden room and water hazards. The campaign replay covers Fighter and Mage progression. These checks use scripted inputs and staged checkpoints.

The audio test decodes each loop through its seam and checks changes in level, room transitions, flood release and mute. For a listening pass, approach each landmark during ordinary play and check that the quest bell and Iven’s knocks can still be heard over the music.

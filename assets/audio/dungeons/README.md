# Story dungeon ambience

These six stereo Ogg Vorbis loops are original Embervale audio, synthesized offline at 32 kHz without samples. Each lasts 23.25 seconds. Panned resonances, filtered noise and delayed reflections wrap into the next pass. At runtime a second, independently looping [SpritePilot recording](../PROVENANCE.md) supplies the surroundings.

| Area | Original sound | Where it grows louder | Surroundings |
| --- | --- | --- | --- |
| Sunken Fane | `cistern.ogg` · pitched drops in a ceramic basin | Survey stone | Cave |
| The Hush | `bell_mist.ogg` · rising, reversed bell tones | Ruined bell | Wind |
| Tidewatch Sea Gate | `tide_piers.ogg` · timber creaks and a loose chain | Wooden piers | Ocean |
| Stillmere Pressure Gallery | `pressure_pipes.ogg` · air venting through pipes | Each descent towards the outlet | River |
| Highwater Headworks | `weir_chain.ogg` · heavy links and a wheel under strain | Sluice | River |
| Highwater Hush | `drowned_court.ogg` · submerged bubbles and low bell overtones | Watch platform | Ocean |

The two crossings share frequencies from the 204 Hz quest bell. The ambient tones swell slowly to keep its strike and Iven’s knocks distinct. The mix follows the player’s position and the volume setting. Mute, dialogue and transitions retire silent loops. A saved flood release adds the existing rush of water when play resumes.

Run `build/tooling/Godot.app/Contents/MacOS/Godot --headless --path . --script res://tests/authored_ambience_suite.gd` on Mac to check loop decoding, proximity, transitions, the flood and mute.

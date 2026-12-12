# Audio sources

SpritePilot's [Rain and Ambient Sound Loops](https://spritepilot.com/free-game-assets/sound-effects/ambient) supplies the river, rain, campfire, cave, ocean, forest and wind loops under [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/). The original mono Ogg Vorbis files are unchanged. Godot loops each recording and stops decoding it once its layer fades out. Ocean, forest and wind load only for streamed worlds.

The optional [VD Sounds Medieval Combat & Swords SFX Lite sampler](https://vdsounds.itch.io/medieval-combat-swords-sfx-lite) supplies the light swing and iron shield block when installed in `assets/audio/local-combat/`. The sampler licence permits incorporating the sounds into finished games and restricts sharing the stand-alone audio. The game uses its original synthesized cues when these files are absent.

## Survival Mode

The chest cue mixes the hinge from Kenney Vleugels’ [RPG Audio](https://kenney.nl/assets/rpg-audio) (`dooropen_1.ogg`, CC0 1.0) with an original descending chord and filtered rumble. The remaining Survival samples are original synthesised effects. The flock call, bubbling cauldron and rising chord announce regional attacks. Chimes, electric arcs and thunder accompany spells. The gosling call, invitation and victory phrase mark discoveries and events. The ten short mono PCM masters use 22,050 Hz. Godot imports them as non-looping samples.

## Original score

The 32 recordings in `music/` were composed for Embervale 2. The melodies, chord changes, arrangements and instrument synthesis are in [render_music.py](../../tools/render_music.py). They use no external samples. The stereo Ogg Vorbis masters run at 32 kHz and comprise just over 41 minutes of music. Each recording has 32 bars. Note releases and room reflections wrap into the first bar for continuous playback.

The surface tracks use the eleven biome names. The six interiors use the area IDs. Day patrols use `pursuit`, night hunters use `hunt`, dungeon guards use `siege` and the Hush wards use `boss`. The four Survival stages use `commons`, `orchard`, `fen` and `cemetery`, with `champion` and `crown` for major encounters. The remaining tracks cover the title, Survival lobby, shelter and camp, victory and defeat.

To revise one recording, install NumPy, SciPy and SoundFile 0.13 or newer in a local Python environment and run `python3 tools/render_music.py hearth` with the desired cue name. Omit the cue names to render the full score. Reimport the changed files with Godot and keep Loop enabled at offset zero.

# Embervale 2 asset scale review

The Mac review uses the campaign Fighter, its 1.75 m by 0.66 m collision capsule, the 55° campaign camera and the existing grain wagon. The three stages are stand-alone fixtures for inspecting model proportions, materials and representative sounds. They have no campaign saves, routes, interactions or navigation.

Run `python3 tools/run.py asset-review` from the repository with the inputs below. Use left and right to switch between the Fane, footbridge and inn yard. Keys 1, 2 and 3 play a Kenney footstep, the current stage's SpritePilot ambience and a VD Sounds sword swing respectively. Press 0 to stop audio or Escape to exit. Run `python3 tools/run.py asset-review -- --capture` for three 1280 × 720 PNGs in `build/asset-review/`. Run `python3 tools/run.py asset-review -- --measure` to print raw model bounds and preview audio durations.

## Scale used in the fixtures

| Set | Scale and fit |
| --- | --- |
| M1 KayKit Dungeon | Architecture at 0.75× yields a 3 m wall and floor grid. With the separate door leaf hidden, the opening is about 1.49 m between the jambs and 2.06 m at the arch apex. The barrel at 0.45× is 0.90 m high, the chest at 0.55× is 0.72 m high, and the table at 0.85× is 0.85 m high. Stairs need their own fit trial. |
| M2 EmaceArt bridges | Two 03b modules retain their authored 6.77 m length and vertical scale. Widening them 35% gives a board envelope around 2.7–3.2 m. Align the deck by lowering each model origin 1.55 m. The short fixture has a continuous comparison deck under the planks. The 05a sample also has visible plank gaps and a lateral shift. Neither sample has been fitted to the full 34 m campaign span. |
| M3 Quaternius donkey | The 0.40× model is about 1.58 m to the ears and 1.88 m nose to tail in the rest pose. The figure stands beside the actual grain wagon in the yard, with the rig in its idle animation. Harness geometry and gait timing need a moving wagon trial. |
| T1 Grab3D ground | Cobblestone at the publisher's 2 m repeat and forest floor at its 1 m repeat. The fixture tints both toward the western valley palette. |
| T2 Stylized Textures | Stone wall, round tiles and wood planks at a trial 2 m repeat, as the publisher supplies no physical scale. The preview uses 1024 px base colours and tints the planks. Reserve the patterned round tiles for an inset, threshold or landmark accent. |
| S1–S3 Audio | Sound has no model scale. The fixture plays one representative cue per pack, with cave, river or hearth ambience on key 2 depending on the stage. Spatial falloff and mix levels belong in an in-game listening pass. |

## Recreate the local inputs

Keep the source licence notices alongside the ignored inputs under `build/asset-review/input/`. The review loads loose files directly, so they need no Godot import or project asset install.

| Directory | Files and source |
| --- | --- |
| `models/dungeon/` | Put `wall_doorway`, `wall_broken`, `wall`, `barrel_large`, `chest`, `column`, `table_medium`, `torch_lit`, `floor_tile_large` and `floor_tile_big_grate` GLTFs and their adjacent BIN files beside `dungeon_texture.png`. Use the glTF export from [KayKit Dungeon Pack 1.1 Free](https://kaylousberg.itch.io/kaykit-dungeon-pack). |
| `models/bridge/` | Use `EA03_Prop_Pier_03b.glb` from the publisher's [glb.zip](https://emaceart.itch.io/roadside-tales-free-modular-bridge-narrative-pack) and `EA02_LPNP-Slavika_Colorsheet_v1.png` from its [Godot project](https://store.godotengine.org/asset/emace-art/roadside-tales-free-modular-bridge/). The loose GLB UVs require the palette. |
| `models/` | Save the glTF binary of [Quaternius's Donkey](https://poly.pizza/m/qmX6nhnvp7) as `donkey.glb`. |
| `textures/` | Save the 1K base colours from Grab3D's [Cozy Cobblestone](https://grab3d.com/textures/stone/cozy-cobblestone/) and [Cozy Forest Floor](https://grab3d.com/textures/ground/cozy-forest-floor/) as `t1_cobblestone.png` and `t1_forest_floor.png`. Save the resized 1K base colours of [Stone Wall 002, Round Stone Tiles 001 and Wood Planks 002](https://stylizedtextures.com/browse) as `t2_stone_wall.png`, `t2_round_tiles.png` and `t2_wood_planks.png`. |
| `audio/s1-kenney/` | Use `footstep02.ogg` from [Kenney's creator upload](https://opengameart.org/content/50-rpg-sound-effects). |
| `audio/s2-spritepilot/` | Use `cave.ogg`, `river.ogg` and `campfire.ogg` from [SpritePilot Rain and Ambient Loops](https://spritepilot.com/free-game-assets/sound-effects/ambient). |
| `audio/s3-vd-sounds/` | Use `swing_light_01.wav` from [Medieval Combat & Swords Lite](https://vdsounds.itch.io/medieval-combat-swords-sfx-lite). |

EmaceArt and VD Sounds allow commercial game use and restrict passing on the loose assets. M1, M3, T1, T2, S1 and S2 are CC0.

## Campaign integration candidates

1. **Sunken Fane.** Use KayKit masonry, door surrounds and props on the entrance and sluice approach. Keep the existing route dimensions and interaction geometry. Check occluder fade, lantern visibility, evidence focus and standing passage before converting more rooms.
2. **Wayfarer’s Rest and western woodland.** Apply T1 cobbles in the yard and use a seeded soil-to-leaf-litter blend at woodland edges. Compare T2 stone and timber on the Fane threshold and inn floor at the normal camera distance. Use the mule beside the wagon as a visual addition, then fit the harness and synchronize gait to the wagon speed before placing it on the route.
3. **Southern footbridge.** Match timber sections to the existing 34 m by 3.2 m crossing and keep a continuous deck. Check seams, both approaches, handrail silhouette and bank-to-bank passage on both reference seeds. Use the worn boards to reinforce the damaged crossing state if their holes read as unsafe on the footbridge.
4. **Audio.** Compare S1 hard and ground footsteps, S2 crossfaded location layers, and S3 swings and guard sounds against the existing cues. Use the current sound bus and pause/mute handling. Listen through looping ambience at the river and hearth and check that sword cues leave enemy warnings audible.

## Opening campaign art pass

The native game uses the Fane masonry and material inlay, the Wayfarer’s Rest paving and inn floor, sparse leaf litter under trees, the harnessed grain-wagon mule, and the approved Foley and environmental recordings. Cosmetic detail follows the authored layout, using shared materials and batches where practical. Key lights in the Fane and decorative accents use no shadow passes.

The public source includes the CC0 assets. Install the EmaceArt timber modules and the two VD Sounds combat cues from the local staging folders above with `python3 tools/run.py install-review-assets`. In addition to the files in the fixture list, keep each publisher's `LICENSE.txt` beside its source files and add `shield_block_iron_01.wav` to `audio/s3-vd-sounds/`. The full game uses five timber modules centred on the existing southern footbridge deck, with the underlying continuous collision and rails. The Fighter swing and block use the sampled sounds when present. The campaign uses its procedural bridge finish and synthesized combat cues when the corresponding local package is absent.

### Mac rendering sample

Godot 4.7.2 OpenGL Compatibility on Apple M1, seed `00000000`, 1280 × 720. Each stationary viewpoint was held for 35 warm-up frames and timed for 90 drawn frames, before and after this pass. Draw calls are whole-frame medians.

| View | p95 frame interval before → after | Draw calls before → after |
| --- | --- | --- |
| Inn courtyard | 24.2 → 24.8 ms | 576 → 580 |
| Grain wagon | 26.1 → 25.7 ms | 603 → 610 |
| Southern footbridge | 19.9 → 20.8 ms | 178 → 178 |
| Fane entrance | 18.2 → 21.5 ms | 79 → 85 |
| Fane sluice | 18.7 → 19.4 ms | 122 → 120 |

The Fane entrance median remained at 16.7 ms. The checks cover these Mac viewpoints and the campaign routes. Sustained rendering on a handheld has not been measured.

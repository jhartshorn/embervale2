# Campaign frame-rate plan and results

## Measurement plan

Use the native Godot 4.7.2 Compatibility renderer on the Mac at 1280 × 720. Establish a fresh baseline on `6de90de` with the normal player camera, HUD, minimap, sound and 60 Hz physics active. Uncap presentation and disable VSync for throughput measurements. Keep the campaign seed, weather/time, starting poses, inputs, audio volume, frame counts and machine constant. Run builds sequentially, keep the raw per-run output, and use three runs to estimate normal variation. Record mean FPS, median and p95/p99 frame interval, worst frame, frames over 16.67/33.33 ms, process and physics time, draw calls and rendered primitives. Use the slow end of the frame distribution to evaluate intermittent work. Measure world setup separately from steady rendering.

| Workload | Cost isolated or exercised | Fidelity and gameplay check |
| --- | --- | --- |
| Wayfarer’s Rest and river crossing | Dense opening props and NPCs, terrain and shadow passes, river shader, ambience, HUD and minimap | Compare native views and exercise opening routes, wagon and interactions |
| Main road and floating origin | Scenery and collision streaming, async terrain preparation, main-thread scene attachment, origin shift and audio footsteps | Walk on the real player body, cross chunk/origin boundaries and check global position, collisions, continuity and saves |
| Coastal bridge and settlement/fort | Water, reflected colour and lighting, rain/particles where present, static models and directional shadows | Compare shoreline, town and fort views, and run crossing or encounter checks |
| Fane and Hush | Interior mesh/occlusion, animated actors, effects, audio, and layered HUD/map | Check the Fane encounter and both directions of the Hush transfer, including checkpoint recovery |
| Full atlas | Pan/zoom, preview terrain installation, annotation layout and extra viewport rendering | Check label placement, discovery, waypoint, pan and zoom |

## Optimisation order

1. Profile before changing the game. The previous continuous-walk profile identified a minimap lettering spike. Sample the current primary campaign across several workloads so it can distinguish sustained frame cost from regular inset updates, chunk work and origin shifts.
2. Keep resident terrain across a floating-origin shift. Audit mesh, water, collision and actor coordinate assumptions. Preserve seeded geometry, window size, world coordinates and physics behaviour. Compare the origin frame separately and test positive, negative and multi-axis rebases. Profile procedural generation and decoration attachment separately before changing ordinary streaming or startup.
3. Eliminate repeated map and HUD work when their inputs are unchanged. Keep visible marker positions and headings responsive, keep refresh on scene/visibility changes, preserve the map’s camera and artwork, and measure the map both at rest and in motion. Compare native screenshots before considering a shadow or resolution change.
4. Reduce repeated main-thread simulation and audio work. Start with exact-output changes in procedural ambience and unchanged world state. If physics dominates a repeatable encounter, reuse equivalent navigation/floor probes while keeping obstacles, replan timing, safety and controls intact. Keep movement, combat, quest and save rules at the existing 60 Hz cadence.
5. Use renderer counters and the frame distribution to decide whether to pursue rendering work. Audit ground and water shaders, opaque and transparent overdraw, shadow passes, particles, animated models, static-mesh batching, culling bounds and scene residency. Prefer exact skips, culling and batching. Retain current resolution, visible coverage, effects and art unless a measured result can demonstrate comparable visuals.
6. Measure each candidate against its parent. Keep gains that exceed run-to-run variation, materially reduce a diagnosed hitch, or clearly eliminate costly work with no performance regression. Recheck the complete series against baseline with the campaign and visual regressions. Record repeatability, workload-specific tradeoffs and platform limits with the results.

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

## Audit findings

| System | Observation and decision |
| --- | --- |
| World residency, terrain and collision | Campaign terrain tiles arrive in a 3 × 3 window. A worker already prepares regular overland terrain arrays. Mesh, collision and decoration installation still run on the main thread. An origin shift discarded resident tiles and synchronously installed the window again. Reuse the overlap first. Simplify fort sample calculations without changing seeded heights or reservation boundaries. |
| Lighting and draw submission | Wayfarer’s Rest was the slowest steady view. Its median frame submitted 584 draws and 170,883 primitives. The 95th-percentile frame submitted 1,156 draws with the inset map also rendering. Audit shadow cascades and sky radiance separately from geometry. |
| Surface and water shaders | Ground detail already fades with distance and skips texture reads by weight. River and coastal waves are calculated in their material shaders. Compare the coast and river before changing them. |
| Scenery, transparency and animation | Overland plants already use MultiMeshes, and walls are merged by material in forts. Buildings, scenery groups and character rigs remain independent where they need fading, interaction or movement. Weather adds up to 192 CPU rain particles when exposed, and fire uses animated materials. Keep those effects while investigating the larger shadow and streaming costs. |
| Physics, input and combat | Maintain 60 Hz simulation. Body locomotion, water hazards, camera collision, hit windows and attack telegraphs are player-facing. Settlement and hostile searches repeatedly query the same geometry during one path request. Reuse query resources within that request. |
| HUD, menus and cartography | The live inset renders the same world on a timer. Captions were rewritten in parts every frame, and annotations rebuilt even on a stationary map. The full atlas synchronously generates preview tiles as it pans. Separate caption and annotation work from tile generation. |
| Sound | Ogg loops and footsteps use engine playback. The procedural bed generates 22,050 samples per second and feeds the mix queue on the main thread. Measure equivalent sample generation and submission before changing the audio path. |
| Quest state, persistence and loading | The schedule ticks with physics. Checkpoints write at milestones and when due on safe ground. The native profile suppresses checkpoint writes so disk I/O cannot enter the frame comparison. Save recovery and space transfers are covered by gameplay fixtures. |

## Reproduce

```sh
python3 tools/run.py campaign-profile -- --capture-dir=res://build/campaign-profile-shots
python3 tools/run.py campaign-profile -- --scenarios=inn,road_rebase
```

The runner writes JSON lines with a `CAMPAIGN_PROFILE` prefix in `build/campaign-profile.log`. Copy the log between runs. To rerun the baseline, place the profile script and launcher in a checkout at `6de90de` with the same imported and optional local assets. The fixture stages seed `00000000` with Fighter, uses the normal campaign renderer, sound and controls, and walks each road case for about three seconds of simulated input. The atlas pan travels the same distance on each run. Frame percentiles use rendered-frame intervals. The physics and process fields come from Godot’s last reported monitor values and are diagnostic, since they do not provide an independent sample every rendered frame.

## Isolated optimisations

| Change | Measured contribution | Preservation check |
| --- | --- | --- |
| Reuse resident chunks during an origin shift (`a610853`) | Median shift frame **620.29 → 211.15 ms** across three runs. Mean throughput in that walk rose **48.1 → 56.6 FPS**. | The input replay finished at the same world coordinate, grounded. Terrain checks cover same-tick collision, overlapping chunk identity, negative origins and stale jobs. |
| Skip fort math beyond its footprint (`fd50f85`) | Six paired component runs took **175.21 → 35.56 ms** for 47,045 points evaluating height, road tint and scenery reservation together. The separate atlas pan sample lowered p99 from 55.36 to 43.76 ms. | All 1,400,552 individual checks against the original formulas matched exactly. |
| Keep existing HUD and atlas drawing commands (`6b02c8a`) | In the matched native sample, steady inn and atlas annotation redraws went from **241 to 0** over the timing window. A scripted pan went from **241 to 120** and still rendered the 3D map at its previous cadence. Inn throughput changed **47.6 → 49.4 FPS** in that exploratory sample. | Input and demand tests cover heading, moving objectives, panning, mouse/gamepad zoom and scene isolation. |
| Reuse navigation queries within a path search (`dbe5fea`) | Seven paired component trials per workload. Direct paths took **104.63 → 52.08 µs**, wall detours **2.118 → 1.046 ms**, and unreachable searches **7.493 → 4.095 ms**. | All named routes, including layered decks, and 200 seeded waypoint arrays matched exactly. NPC, enemy path and enemy behaviour checks passed. |
| Use typed audio synthesis and batch submission (`08278a2`) | Seven paired component trials per buffer. Generating and submitting 511 stereo frames took **175.17 → 98.85 µs**. A 4,096-frame fill took **1.354 → 0.755 ms**. | Sample arrays, oscillator and PRNG state, and buffer occupancy matched. Overland audio and combat audio checks passed. |
| Stream missing outer tiles after rebasing (`12f1cd9`) | In the isolated follow-up run, the shift frame fell from **211.15 → 14.93 ms**. The slowest frame during the walk took **56.23 ms**. | Terrain checks cover immediate ground queries, rejecting a stale worker result at a reused key, filling the nine-tile window, and the synchronous jump fallback. |
| Fit directional shadows to the overhead camera (`4dcc04c`) | One matched native run with two cascades and 48 m reach changed the inn from **47.6 → 54.0 FPS** and its median draws from **584 → 393**. River, coast and fort-approach means rose **84.4 → 116.7**, **104.8 → 113.1** and **102.8 → 114.0 FPS**. | Nearby contacts and silhouettes stayed present in the native views. Distant shadows fade sooner. The four paired screenshots scored 0.987–0.998 SSIM, including natural pose and animated water differences. |

The isolated FPS rows with one candidate run are exploratory. The combined comparison uses three full repeats on both builds. Component timings measure the named operation and cannot be added to a frame-time saving. An existing Godot window remained open on the Mac, and the profile ran separately from the headless suites.

Three rendering alternatives were tried. Reducing only sky radiance resolution produced mixed throughput across the inn, river and coast. Removing only inset-map shadows lowered some render counts, with mixed frame times. Two cascades at the old 80 m reach cut draws but retained more distant shadow work. The 48 m configuration gave the largest gain in the overhead views sampled.

## Combined Mac results

Apple M1 MacBook Air with 8 GB RAM, macOS 27.0, Godot 4.7.2 Compatibility, 1280 × 720 window, uncapped rendering and VSync disabled. Each number is the median of three per-run results. Each steady view and atlas workload has 240 measured frames per run. Each road replay supplies about 180 physics ticks of movement, so its frame count varies with rendering throughput. FPS above 60 indicates render headroom in this fixture. Fixed-frame views advance different amounts of game time, so minor pose and animated water differences are expected across captures.

| Workload | Mean FPS before → after | Frame p95 before → after | Frame p99 before → after |
| --- | ---: | ---: | ---: |
| Wayfarer’s Rest | 47.6 → 55.2 (+16%) | 24.06 → 21.34 ms | 25.96 → 23.40 ms |
| River footbridge approach | 84.4 → 121.1 (+43%) | 14.90 → 12.61 ms | 15.85 → 13.87 ms |
| Coastal wagon bridge approach | 104.8 → 116.6 (+11%) | 11.61 → 10.34 ms | 12.46 → 11.92 ms |
| Eastern Hold approach | 102.8 → 115.4 (+12%) | 11.69 → 10.21 ms | 12.52 → 11.00 ms |
| Ordinary road chunk seam | 98.4 → 111.4 (+13%) | 12.05 → 10.78 ms | 19.98 → 12.38 ms |
| Road crossing the floating-origin threshold | 48.1 → 71.4 (+48%) | 21.14 → 17.02 ms | 22.94 → 21.56 ms |
| World atlas stationary | 254.6 → 361.6 (+42%) | 4.93 → 4.38 ms | 6.11 → 5.02 ms |
| World atlas panning | 181.2 → 207.7 (+15%) | 7.17 → 6.14 ms | 55.36 → 43.44 ms |
| Sunken Fane entrance | 169.2 → 165.4 (−2%) | 7.15 → 7.54 ms | 8.49 → 8.68 ms |
| The Hush gathering point | 115.7 → 115.3 (−0.3%) | 9.76 → 9.65 ms | 10.76 → 10.65 ms |

The rebase frame fell from **620.29 to 14.30 ms** (97.7%). It ranged from 597.07–621.98 ms before and 11.59–14.78 ms after. All three final walks ended grounded at world East 1035.22 with the expected origin. The largest other frame across those walks was 106.50 ms. Main-thread tile installation remains a source of streaming spikes. The atlas pan still has a median of three frames above 33.33 ms. Wayfarer’s Rest still falls below 60 FPS in this view. The Fane was slightly slower in these short samples, with equal draw and geometry counts. The Hush changed little. Median initial readiness moved from **4.37 to 4.25 seconds**.

Native captures checked the inn, river, coast, fort approach, atlas, Fane and Hush. The shadow changes shorten the distance at which the campaign sun casts shadows. The profile runs with normal terrain, materials, light colours, weather effects, cartography and 60 Hz physics. The checks cover this Mac, these locations and short scripted runs. Android frame rate, handheld thermals and prolonged play remain unmeasured.

The local before and after trial logs are in `build/perf-evidence/`, with captures in `build/perf-baseline/build/baseline-shots/` and `build/perf-final-shots/`. The component outputs are in `build/performance-forts/forts-timings.log`, `build/performance-path/probe.log`, and `build/performance-audio/typed-probe.log`.

## Mac regressions

The primary campaign replay passed 117 checks across both crossing profiles. The Hush rescue replay passed 455 checks across both profiles and callings, including transfers and interrupted checkpoint recovery. Continuous district travel passed 88 checks, coastal traversal passed 843, and terrain passed 90. Campaign integration (27), NPC pathing (12), the world atlas, presented assets (23), presentation (37), combat HUD (29), combat feedback (54), overland audio (13), the Bell Warden encounter (48), and fort relief interactions (27) also passed. Enemy path, enemy behaviour and the standalone pathfinder suites passed.

## Second pass on Wayfarer’s Rest and road streaming

The comparison starts at `b8c22d3`, the result of the first performance pass. The native Apple M1 Compatibility runs use the same 1280 × 720 view, normal HUD and inset, seed `00000000`, sound and 60 Hz physics. Each inn run samples 720 frames. Each road replay walks for 300 simulation ticks. Runs that overlapped unrelated Godot tests are useful for finding hotspots only. The quiet runs and the 60 FPS capped sample provide the throughput comparison.

```sh
python3 tools/run.py campaign-profile -- --scenarios=inn,road_seam,road_rebase --inn-frames=720 --road-ticks=300 --trace-frames
python3 tools/run.py campaign-profile -- --scenarios=inn --inn-frames=720 --fps-cap=60 --trace-frames
```

`CAMPAIGN_PROFILE_TRACE` associates slow frames and chunk phases. It separates inset refreshes from frames drawing the main view alone. `ground_prepare` can measure worker execution, so its duration belongs outside the main-thread frame total. The `scenery` time includes its named subphases. The log lists chunks in the local terrain grid at the time of the event.

| Change or workload | Measured result |
| --- | --- |
| Opening building batches | At the inn, median draw calls fell **393 → 289** and p95 draws fell **962 → 629**. Two quiet baseline runs averaged **57.1–57.2 FPS**, with frame p95 of **20.85–21.08 ms**. The candidate averaged **57.1–58.8 FPS**, with p95 of **20.20–20.82 ms**. The 60 FPS capped candidate averaged **58.0 FPS** at **20.34 ms p95**. |
| Fort kit scene retention | Fort construction after a rebase fell from **25.08–27.21 ms** to **5.49 ms** in an isolated run. The containing frame took **29.90 ms**. |
| Shared fort curtain meshes | With both fort changes, construction took **1.76–1.86 ms** and its frame took **24.53–26.25 ms**, down from **48.78–50.05 ms** in the quiet baselines. All road replays finished grounded at the same global position and expected origin. |
| Ordinary town seam | The most expensive measured settlement frame was **35.07–37.25 ms** before and **37.31–38.60 ms** after. Town building and resident setup remain a separate cost from fort assembly. |

The traced fort was expensive before the player could see it. A diagnostic run caught **39.42 ms** in site construction inside a **75.63 ms** frame. The terrain worker was already preparing the ground mesh off the main thread. Reusing the kit and preassembled curtains removes the expensive construction without changing when the tile, collision, or actors enter play.

The opening batches retain the imported meshes, materials, transforms and roof fade behaviour. The inn façade crop scored **0.99985 SSIM** against the previous version. All 16 curtain sections matched their previous packed mesh arrays, tint, fade and shadow state in a four-region headless comparison. The default Compatibility renderer still misses the steady 60 FPS target. A shorter shadow range, single-cascade shadows, native inset resolution and spatial tree batching produced limited frame-time gains in their trials. The trial with shorter shadows and the inset drawn at its display resolution averaged 61 FPS with a **20.11 ms** p95. ANGLE averaged **37.8 FPS** in its diagnostic run.

The local pass logs and screenshots are in `build/perf-pass2/`. The earlier labels `baseline-*` and `clean-base-1` include concurrent workloads, including an 8-second interruption, and are excluded from the quiet inn comparison.

### Native Metal preview on Mac

```sh
python3 tools/run.py play --rendering-method mobile --rendering-driver metal
python3 tools/run.py campaign-profile --rendering-method mobile --rendering-driver metal -- --scenarios=inn,road_rebase --inn-frames=720 --road-ticks=300 --fps-cap=60 --vsync --trace-frames
```

The diagnostic Metal run on Apple M1 averaged **171.8 FPS** uncapped at the inn, with **8.55 ms p95** and a **16.55 ms maximum** across all 720 frames. A subsequent no-VSync run capped at 60 averaged **60.0 FPS**, with **19.27 ms p95** and zero frames over 33.33 ms. It also held close to 60 FPS across the river, coast, fort, Fane, Hush and road rebase samples. Readiness took 23.9 seconds on the first shader run and 1.48 seconds on the warm capped run. [Godot renderer overview](https://docs.godotengine.org/en/stable/tutorials/rendering/renderers.html)

The preview uses the same scene assets, collision and gameplay. Native captures retain water ripples, contact shadows, insets, Fane lighting and Hush crystals. Metal gives daylight grass, water and wood a more muted grade, with lower crystal and shadow contrast in the Hush. These captures cover the sampled scenes and an ordinary road walk. Extended sessions, active rain and combat effects are outside the Metal visual comparison. Compatibility remains the standard launcher path and the Android renderer.

The final `main` build also includes the independently developed valley roads and wayside clusters. With VSync and the 60 FPS cap enabled, the inn averaged **56.2 FPS** on Compatibility and **60.0 FPS** on Metal. Inn p95 was **22.03 ms** and **18.47 ms** respectively. The longest inn frame was **37.49 ms** on Compatibility and **20.38 ms** on Metal. The rebase walk on Compatibility peaked at **30.25 ms**, with the fort-bearing tile’s site work taking **4.95 ms** inside a **29.68 ms** frame. The Metal preview had one **61.34 ms** tile-install frame, including **29.27 ms** of site work and **11.63 ms** of ground installation. The preview has enough rendering headroom for 60 FPS at the inn and still shows frame-pacing variation and road-streaming spikes.

Mac checks passed for the scene (366), terrain (90), asset (23), campaign integration (27) and valley expansion (85) suites. The scene checks cover passing through the doorway, using the individual translucent roof pieces inside, and restoring the opaque batches outside. The integrated Compatibility and Metal profiles both completed the road walk at East 1045.72, grounded with the expected origin. Android profiling was outside this pass.

## Third pass on the town seam and Wayfarer’s Rest

The baseline is `038236e`. Native measurements use an Apple M1, Godot 4.7.2 Compatibility, a 1280 × 720 window and seed `00000000`. The profile samples 720 rendered intervals at the inn. The ordinary seam replay walks east from East 892 for 300 physics ticks. The uncapped runs expose render headroom and the capped runs use the normal 60 FPS cap with VSync.

```sh
python3 tools/run.py campaign-profile -- --scenarios=inn,road_seam,road_rebase --inn-frames=720 --road-ticks=300 --trace-frames
python3 tools/run.py campaign-profile -- --scenarios=inn,road_seam --inn-frames=720 --road-ticks=300 --fps-cap=60 --vsync --trace-frames
```

The baseline trace placed 18.23 ms of the 42.49 ms seam frame in town construction, including 12.29 ms for three residents. Terrain mesh preparation already ran on a worker. At the inn, a diagnostic run temporarily disabled sun shadows and lowered median frame time from 16.84 to 10.17 ms. Hiding the inset for a separate diagnostic lowered the median to 16.42 ms. The viewport’s GPU timing counter returned zero on this renderer, so attribution uses matching frame intervals and changes to one workload at a time.

| Optimisation | Isolated or incremental native sample |
| --- | --- |
| Retain the four settlement character scenes and reuse a rig for Walking and Running | Resident setup fell from **12.29 to 1.98 ms**. The traced seam frame fell from **42.49 to 35.03 ms**. |
| Decode and resize the neutral town atlas once before tinting | Building the first regional material fell from about **1.77 to 0.97 ms**. The traced seam frame fell from **42.49 to 39.29 ms** in the atlas-only trial. |
| Publish distant town assemblies on the following frame | With both caches and synchronous town assembly, the replay peaked at **28.48 ms**. The staged diagnostic peaked at **21.76 ms** for the ground and scenery frame. The following frame completed the town in **7.67 ms** and took **17.17 ms** in total. The staging diagnostic used the original shadow atlas. |
| Use a 2,048 px directional shadow atlas on macOS | In the isolated uncapped inn trial, throughput reached **61.5 FPS** at **19.00 ms p95**. The capped sample rose from **55.7 to 58.3 FPS** and p95 fell from **21.77 to 20.54 ms**. A 1,024 px atlas and a shadowless inset performed worse than the 2,048 px atlas alone in their respective trials. |

Component timings overlap and cannot be added together to estimate the resulting frame time. The preloaded resident scenes move a small amount of loading earlier and the native fixture used about 0.7 MiB more static memory. A matched resident comparison preserved identities, transforms, interactions, timer state and the tracks and keys of the original animations. All eight native regional palette images matched byte for byte.

Town deferral applies to an asynchronously streamed tile outside the 96 m margin around the player. The margin covers building overhang, the live inset and movement until the next frame. Ground collision is available as soon as the tile enters the tree. Approaching the tile or explicitly repositioning completes a pending town immediately. Origin shifts complete a retained town before translating its tile. Unloading cancels pending work for discarded tiles.

The Mac setting keeps the default renderer, output resolution, shadow reach, cascades and inset cadence. Native inn captures retain the same scene with slightly softer shadow edges. The full frame and inset scored 0.992 and 0.998 SSIM in the isolated atlas comparison, including differences in animated poses. Visual and timing measurements here cover the sampled Mac views.

### Integrated Mac results

Each result is the median of three runs before and after. The final checkout also includes the independently developed stone-circle changes in `7b41c41`.

| Metric | Baseline | Final |
| --- | ---: | ---: |
| Wayfarer’s Rest mean throughput, uncapped | 57.5 FPS | 60.0 FPS |
| Wayfarer’s Rest frame p95, uncapped | 21.05 ms | 19.99 ms |
| Wayfarer’s Rest mean throughput, 60 FPS cap and VSync | 53.7 FPS | 57.2 FPS |
| Wayfarer’s Rest frame p95, 60 FPS cap and VSync | 22.99 ms | 21.48 ms |
| Ordinary road seam maximum frame, uncapped | 42.69 ms | 22.93 ms |
| Ordinary road seam frame p95, uncapped | 10.75 ms | 9.92 ms |

The seam maximum fell by 46%. Every uncapped replay finished at East 917.73, grounded at origin `[0, 0]`. The three final seam maxima ranged from 22.63 to 23.26 ms. In those runs the deferred town assembly itself took 7.64–8.29 ms, inside a rendered frame of 15.05–16.07 ms. No frame in the final uncapped seam runs exceeded 33.33 ms. The rebase replay finished at East 1045.72, grounded at origin `[8, 0]`. The shift frame took 13.02 ms and that replay peaked at 26.69 ms.

In the capped road pair, the frame that installed the town-bearing tile improved from 51.41 to 34.38 ms. A second capped candidate replay recorded a 31.39 ms installation frame and a separate 107.24 ms interval with no chunk stage recorded. The inn still misses the steady 60 FPS target. All three final capped inn runs averaged 56.9–57.7 FPS. They each took 21.43–21.63 ms at p95 versus a 16.67 ms frame budget, and no capped final inn frame took more than 33.33 ms.

The integrated images scored 0.993 SSIM at the inn and 0.997 on the road. The Mac checks passed for the scene (366), terrain (99), campaign integration (27), presented assets (23), resident pathing (12), resident behaviour, the world atlas and Split Crown (317). The resident fixture was repaired and also passed with baseline code.

Raw profiles are in `build/perf-pass3/`. The matched samples use `baseline-1.log` through `baseline-3.log`, `final-1.log` through `final-3.log`, and their `baseline-cap-*` and `final-cap-*` counterparts. The native capture pairs are in `baseline/build/baseline-shots/` and `final-shots/` under the same directory.

## Returning to Wayfarer’s Rest

The opening starts at 17:40. Three additional story NPCs walk to the inn yard between 18:00 and 18:08. Night patrols begin spawning at 20:00. A return trip can therefore put more animated characters into the main view and its shadow passes than the first visit.

The native Mac trace identified waits in the Compatibility renderer’s OpenGL skinning passes. Pausing character animation in a diagnostic run raised the night return from roughly 30 to 58 FPS with similar draw counts. Keeping the sky’s radiance static left the night return around 30 FPS. The chunk window and enemy counts stayed bounded, and a headless return with the night patrols active remained under 3 ms at p95 for simulation.

The game now shares one cached skinned mesh across compatible pieces of each character model. A story NPC, guard or player has one skinned mesh in the sampled rigs. Each Hollowed variant uses two so its eyes can keep a separate material. The inn also submits its 12 floor pieces as a batch. The scene checks cover character geometry counts, animation, hand attachments, individual NPC tints, the avatar occlusion pass and the Hollowed eye material.

The return road also runs close to a chunk boundary. The baseline trace showed the stream window flip between adjacent centres eight times and install the same tiles repeatedly. Walking now has an 8 m margin on each axis before the window moves. The neighbouring chunk under the player is already resident. The terrain regression checks cover repeated seam and corner crossings, a full window shift, explicit repositioning and a jump outside resident ground.

```sh
python3 tools/run.py campaign-profile -- --scenarios=inn,inn_walk --start-minute=1075 --inn-frames=240 --fps-cap=60 --vsync --trace-frames
python3 tools/run.py campaign-profile -- --scenarios=inn,inn_return --start-minute=1204 --inn-frames=240 --fps-cap=60 --vsync --trace-frames
```

The first replay starts at 17:55 and walks 100 metres out along the inn road and back in one scene. It samples the initial view in late afternoon and the same view on return in the evening. The second starts at 20:04 and stages a trip to the King’s Road and back to measure the same view before and after reactivating the district, with night patrols present. Both use the normal camera, lighting, HUD, minimap and sound on the 1280 × 720 Compatibility renderer with seed `00000000`.

The matched Apple M1 runs use Godot 4.7.2 with a 60 FPS cap and VSync. The baseline is `78ff655`. Each stationary sample uses 240 rendered intervals.

| Workload | Mean FPS before → after | Frame p95 before → after |
| --- | ---: | ---: |
| Initial late-afternoon inn view | 45.1 → 60.0 | 26.06 → 19.53 ms |
| Walking back to the inn | 44.0 → 58.2 | 30.78 → 21.07 ms |
| Settled at the inn after the walk | 41.8 → 60.0 | 29.99 → 18.88 ms |
| Settled at the inn after the night return | 28.0 → 60.0 | 40.88 → 18.95 ms |

The evening approach installed 17 tiles on the baseline, 14 with mesh batching alone, and three after adding the seam margin. Both night returns had 14 enemies, including 12 district patrols, and two guards. Median draw calls there fell from 435 to 269. Occasional walking hitches remain. The longest integrated approach frame took 166.78 ms with no recorded chunk installation. The longest settled return frame was 28.38 ms after dark.

Mac checks passed for the scene (386), combat feedback (49), terrain (107), continuous district (88), primary campaign (123), settlement guards (46), district encounters (66), overland encounters (76), resident behaviour, enemy behaviour and the world atlas. The native measurements cover this Mac and seed. Logs and captures are in `build/inn-return/`.

## Dawnfire and Crossfire performance budgets

The current profile set uses Apple M1 on AC power, macOS 27.0, Godot 4.7.2 Compatibility and a 1280 × 720 window. The campaign uses Fighter and seed `00000000`. The settings below cap rendering at 60 FPS with VSync. The campaign component fixture can move to the named views, advance its initial clock, and suppress checkpoint writes. The Dawnfire fixture accelerates the playable opening, restores normal 60 Hz simulation for the measured rescue, and writes verified checkpoints during 11 round trips. The Arcade fixture uses Crossfire seed 351, with the Lantern starter, scripted steering and normal spells, waves and draft rules. It accelerates the parts outside its two rendered windows and mutes audio.

```sh
python3 tools/run.py campaign-profile -- --scenarios=inn,inn_return,atlas,atlas_pan,atlas_zoom,road_seam,road_rebase,fort --start-minute=1204 --inn-frames=120 --fps-cap=60 --vsync
python3 tools/run.py dawnfire-profile
python3 tools/run.py arcade-profile
```

Use the 16.67 ms frame interval as the 60 FPS target and count frames above both 16.67 and 33.33 ms. The table gives investigation budgets for this Mac and ranges across native runs of the integrated build. Other development checks shared the host, so the ranges describe observed variability. The Hush frame percentiles include active transitions. Its per-direction times measure from confirmed travel to grounded, usable arrival and the first subsequent rendered frame.

| Workload | Investigation budget | Mac samples |
| --- | --- | --- |
| Settled inn and night return | p95 ≤ 25 ms | 19.65–23.77 ms p95 at the inn and 19.05–24.87 ms after the night return. The active terrain kept 9 chunks. |
| Road seam, rebase and dense fort view | p95 ≤ 33.33 ms, rebase frame ≤ 33.33 ms | Road p95 ranged from 19.28 to 28.97 ms and fort p95 from 24.00 to 31.29 ms. The rebase frame took 17.70–23.54 ms. |
| Atlas pan and zoom | p99 ≤ 50 ms, pan maximum ≤ 100 ms | Pan p99 ranged from 39.42 to 83.42 ms, with a worst frame of 111.19 ms. Zoom p99 ranged from 18.54 to 29.19 ms. |
| Populated Hush with warm repeats | Warm entry ≤ 0.6 s, warm return ≤ 2.5 s, at most 2 staged worlds and 1 settled world | Across 33 round trips, worst warm entry was 0.23 s and worst warm return was 2.87 s. Each arrival settled to 1 world. Peak sampled process RSS was 220.9 MiB. |
| Crossfire Crown and overtime | p95 ≤ 25 ms, inspect any frame > 100 ms | Crown p95 ranged from 18.64 to 28.23 ms and its maximum from 372.17 to 420.39 ms. Overtime p95 ranged from 17.84 to 19.00 ms. Both windows had 45 median draws. |

Use 256 MiB as a provisional Hush process RSS investigation threshold on this host. Compare the last five completed round trips with the first five and inspect any sustained rise. Distinguish process RSS from Godot’s static memory counter when comparing workloads. Across these runs, Hush p95 ranged from 21.99 to 27.76 ms including transitions. Verified checkpoints were 25,608–26,370 bytes and took 12.81–26.67 ms to publish. The disk size sample is excluded from subsequent frame intervals. The initial campaign spawn took 7.02–7.37 seconds from fixture start to the first usable rendered frame. The atlas took 283–373 ms to draw its first frame.

The Arcade change reuses descriptions until the build changes and computes pickup reach and reward modifiers once per pass. Three whole-run replays produced identical draft, Crown, overtime and settlement records before and after. In three paired headless samples of 1,440 HUD updates on the same Crossfire route, the median of the per-run median HUD update times fell from 39 to 27 µs. The graphical samples establish the current workload ranges. Surface-return latency, the atlas pan maximum and the Crown spike exceeded the investigation budgets.

The final Mac source repeated the native Dawnfire crossing with 224 checks and the separate receipt-era crossing with 152 checks. Both completed their repeated transfers.

## Native checkpoint and streaming profiles

```sh
python3 tools/run.py campaign-profile -- --scenarios=road_seam,road_rebase,road_rebase_long,checkpoint_control,checkpoint,checkpoint_long_control,checkpoint_long --start-minute=1075 --road-ticks=300 --fps-cap=60 --vsync --trace-frames
```

The checkpoint workloads stand on safe ground at Wayfarer’s Rest and use one fresh slot per sample with three warm writes. Six scheduled opportunities pass through the normal autosave eligibility check during a 240-tick window. The write workloads use the normal snapshot, verification and immutable publication path. The controls skip the store call at the same scheduled opportunities. The long workloads add 10,000 synthetic explored cells well outside the camera and map view. The road fixtures walk east via the normal player input path for 300 physics ticks. The road rebase fixtures start at East 1020 and the seam starts at East 892.

The profiler logs rendered-frame intervals and attributes each checkpoint to the interval in which the store call ran. The store's total includes four non-overlapping measured stages covering directory scan, prior checkpoint loading and validation, validation of both new copies, and verification readback. The remaining time includes snapshot assembly, encoding, checksum, writing, flush and publication. Road traces distinguish worker preparation from main-thread installation. Worker time can overlap rendered frames. Checkpoint samples are written to a fresh scratch directory and removed at the end of the run.

Three separate runs used `ef0de7c` game code, an Apple M1 on AC power, macOS 27.0, Godot 4.7.2 Compatibility and a 1280 × 720 window. The 60 FPS cap and VSync were enabled. The inn samples used Fighter on seed `00000000` in the same late-afternoon light. The road fixtures used the same seed at the standard starting time. Percentiles below give the range across runs. Frame counts and checkpoint counts are pooled. Other development processes briefly shared the host, including a separate graphical application in the first run. The measured intervals include renderer and VSync timing, so individual frames cannot isolate the time spent in a GDScript stage.

| Checkpoint workload | Rendered frames | Frame p95 | Frame p99 | Scheduled interval, median (range) | Scheduled intervals over 33.33 ms |
| --- | ---: | ---: | ---: | ---: | ---: |
| Short control | 702 | 19.81–24.31 ms | 21.89–49.33 ms | 16.38 ms (12.40–22.75) | 0 / 18 |
| Short writes | 713 | 20.56–27.69 ms | 28.87–36.88 ms | 28.20 ms (22.74–62.49) | 2 / 18 |
| Long control | 720 | 18.99–22.36 ms | 20.97–27.04 ms | 15.98 ms (10.74–21.83) | 0 / 18 |
| Long writes | 679 | 20.60–22.35 ms | 62.15–66.24 ms | 64.22 ms (60.09–78.88) | 18 / 18 |

Short checkpoints with 26 explored cells were 21,037 bytes and took a median 13.05 ms to publish (10.60–16.42 ms). Long checkpoints with 10,026 cells were 194,135–194,137 bytes and took a median 46.59 ms (42.90–60.73 ms). Prior-candidate work rose from 5.87 to 22.23 ms and verification readback from 0.99 to 8.51 ms at the median. New and verified payload validation took 3.50 and 3.35 ms respectively in the short and long cases. History listing was about 0.50 ms in both, with at most eight existing checkpoints per slot during measured writes. The largest measured costs support pursuing prior-payload reuse and smaller exploration serialization. Profile deep save libraries separately before changing the directory scan or retention rules.

| Road workload | Rendered frames | Frame p95 | Frame p99 | Rebase frame |
| --- | ---: | ---: | ---: | ---: |
| Ordinary seam | 877 | 19.24–24.30 ms | 33.19–44.61 ms | |
| Floating origin | 897 | 20.67–28.19 ms | 23.33–42.22 ms | 22.55–23.44 ms |
| Floating origin with 10,000 extra explored cells | 899 | 20.11–23.56 ms | 25.41–31.57 ms | 30.57–31.43 ms |

All trips ended grounded at the same coordinates within each workload. The extra exploration history added 7.13–8.88 ms to the paired rebase intervals. The ordinary seam prepared nine streamed tiles across three runs. Median worker preparation was 68.17 ms per tile, median main-thread ground installation was 2.42 ms, and median main-thread scenery assembly was 9.78 ms.

Each ordinary-seam run also had a late 147.67–151.47 ms interval without an instrumented terrain stage. A separate diagnostic with guard counts found a 162.81 ms interval before two new guards appeared in the trace. Their first recorded frame took 14.27 ms. The correlation is insufficient to identify the stall, and another rendered workload shared the host during that diagnostic. The next comparison needs renderer or actor initialization timing. Raw profiles are in `build/native-checkpoints-profile/`.

## Mac Hush return, atlas pan and Crown follow-up

The comparison uses Godot 4.7.2 Compatibility at 1280 × 720, with 60 FPS and VSync on the Apple M1 MacBook Air on AC power. The baseline is `ef0de7c` and the integrated performance build is `f2f57b4`. The same investigation budgets apply to both builds.

**Hush.** A staged return trace put about 0.50 seconds of the 0.67-second terrain mount in deterministic ground sampling. The verified checkpoint write usually took around 10 ms in that trace. The surface now hands the Hush only its generated ground arrays. A matching return installs fresh terrain meshes and collision from those arrays. The landing rebuilds scenery, inhabitants and camera, then validates collision and publishes the verified checkpoint before returning control. The nine captured tiles hold about 0.73 MiB of packed array contents. A different origin or an unavailable tile uses normal generation. The staged warm terrain mount dropped to 0.19–0.20 seconds in the paired headless timings.

**Atlas.** The targeted native pan trace spent 42–58 ms preparing each of two new ground tiles on the main thread. The two containing frames took 71.73 and 92.06 ms. One cancellable job now prepares the same arrays off-thread. The main thread installs the still-visible tiles and updates the viewport and fog. In the matched sample, the two installation frames took 22.37 and 46.35 ms. The latter included about 17 ms of water setup. The overall pan p99 fell from 45.53 to 23.11 ms and the maximum fell from 92.06 to 49.21 ms.

**Arcade.** The old accelerated benchmark stepped earlier waves without drawing them. Shared renderer first use then landed in the Crown window. At the Crown's first visible tick the old fixture took 274.91 ms, including 261.08 ms between pre- and post-draw. Steering and game simulation took 0.60 ms. Rendering every fifteenth setup tick exercised the renderer before that window and brought the first Crown frame to 20.66 ms on the same gameplay code. Three full headless replays preserved the same draft, combat and settlement records. The continuous native replay presented every simulation tick. Its Crown sampled 18.69 ms p95 and 42.92 ms maximum, and overtime sampled 18.30 ms p95 and 21.08 ms maximum.

The continuous trace also showed a separate first-Goose draw hitch around 60.15 seconds. A small offscreen warm-up removed that hitch in the pilot and added about 437 ms of work to the first lobby render. The Arcade commit addresses the Crown measurement, and the earlier first-use hitch remains a separate loading concern.

```sh
python3 tools/run.py campaign-profile -- --scenarios=inn,inn_return,atlas,atlas_pan,atlas_zoom,road_seam,road_rebase,fort --start-minute=1204 --inn-frames=120 --fps-cap=60 --vsync
python3 tools/run.py dawnfire-profile
python3 tools/run.py arcade-profile
python3 tools/run.py play --resolution 1280x720 --script res://tests/arcade_pacing_suite.gd -- --arcade-profile --render-history --trace-crown
```

Append `--trace-frames` to the campaign scenario arguments to log atlas worker and installation stages. `arcade-profile --cold-profile --trace-crown` reproduces the old accelerated setup for diagnosis. Full render history presents each simulated gameplay tick, and the Crown and overtime samples use the same timed windows in both modes.

| Workload | Investigation budget | Mac result |
| --- | --- | --- |
| Hush warm crossing | Entry ≤ 600 ms, return ≤ 2,500 ms | Warm entry peaked at 224 ms and warm return at 1,318 ms. |
| Hush residency | At most 2 staged worlds and 1 settled, sampled RSS threshold 256 MiB | 2 staged and 1 settled, with peak sampled RSS of 253.3 MiB. |
| Atlas pan | p99 ≤ 50 ms, maximum ≤ 100 ms | p99 of 21.27–27.15 ms and maximum of 85.23 ms across three runs. |
| Atlas zoom | p99 ≤ 50 ms | 19.57–38.17 ms across three runs. |
| Arcade Crown, continuous history | p95 ≤ 25 ms, inspect any frame > 100 ms | 18.69 ms p95, 42.92 ms maximum. |
| Arcade overtime, continuous history | p95 ≤ 25 ms, inspect any frame > 100 ms | 18.30 ms p95, 21.08 ms maximum. |

In the matched Hush baseline, the median warm return was 1,622 ms and the slowest was 1,655 ms. The two complete Dawnfire runs had medians of 1,136 and 1,056 ms across ten warm returns each. The receipt-era route on `50ae8d3` also completed eleven round trips and passed 174 checks. Its worst warm entry was 218 ms, its median and worst warm returns were 1,139 and 1,184 ms, and its peak sampled RSS was 241.2 MiB. Every return in the three complete runs reused nine generated chunks. Median sampled RSS was lower across the final five round trips than across the first five in each complete run. Two incomplete Dawnfire attempts overlapped with another graphical benchmark, including one crossing that rolled back when the window lost focus. The atlas pan p99 was 66.56 ms in the full baseline scenario.

Two standard Arcade samples measured 18.55 and 19.40 ms Crown p95, with a worst frame of 46.95 ms. One of those runs measured 26.35 ms overtime p95. The traced repeat measured 19.05 ms overtime p95. Its only two overtime intervals above 25 ms spent less than 0.4 ms each on simulation and HUD work combined. A separate run during a concurrent graphical benchmark measured 27.94 ms Crown p95. No Crown or overtime frame exceeded 100 ms in the follow-up runs. All Crossfire replay records matched the baseline.

Eight headless regression suites passed on the integrated revision, covering campaign terrain, the world atlas, continuous districts, campaign districts, Arcade, Arcade pacing, campaign saves and finale interactions. The Hush rescue suite passed 511 headless checks, and the native world atlas test passed with rendered captures of the minimap, explored map and unexplored map. Local benchmark logs and captures are in `build/mac-performance-followup/`.

## Mac road seam follow-up

```sh
python3 tools/run.py campaign-profile -- --scenarios=road_seam --road-ticks=300 --fps-cap=60 --vsync --trace-frames
```

Road traces now include absolute East, session tick, the number of physics steps, and wall-clock offsets from the previous post-draw to the first physics, process and pre-draw signals. The pre-to-post draw interval can include presentation time.

A native stack sample during the hitch caught the Compatibility renderer in OpenGL shader compilation and program linking. Hiding only the town’s cobblestone surfaces reduced the diagnostic maximum to 36.25 ms. The hitch persisted in separate controls that disabled guards, resident visuals, water, shadows or the inset. Drawing the same cobblestone material and mesh in an isolated viewport before the walk removed the large hitch with paving visible.

On the first eligible Mac surface load, the game now draws that mesh once in a 16 × 16 offscreen viewport using the surface environment and lighting. It releases the viewport after the draw and keeps the shared paving material. Three paired cold-process replays on the Apple M1 used Godot 4.7.2 Compatibility at 1280 × 720, with a 60 FPS cap, VSync and seed `00000000`. The control used `50ae8d3` gameplay code. All six walks ended grounded at East 914.64.

| Metric | Baseline | With warm-up |
| --- | ---: | ---: |
| Road maximum per run | 154.29–163.93 ms | 31.61–35.36 ms |
| Road p95 per run | 21.62–28.10 ms | 19.37–22.55 ms |
| Intervals over 33.33 ms, pooled | 7 | 1 |
| Time from surface mount start to first completed draw | 5.49–5.65 s | 5.52–5.65 s |

Baseline peaks occurred around East 905.6, with 143.56–153.98 ms inside the draw interval. With warm-up, the longest frames moved to the first terrain installation around East 904.4. The first surface draw took 34–105 ms longer in the paired runs. The full load times include terrain construction and other cold renderer work. Raw samples are in `build/road-seam-followup/`.

## Streamed terrain installation follow-up

The same native road replay compared `15c05ff` with worker-prepared water and collision data. The streaming job clips water and packs the ground triangle faces before handing the tile back. The main thread publishes the terrain, water and collision together, using the prepared faces without reading the uploaded mesh back. Height and planting checks skip work when the road or town footprint already determines the result.

| Metric across three paired Mac runs | Baseline | Updated |
| --- | ---: | ---: |
| First install frame, tile `[8,0]` | 32.48–63.64 ms | 29.68–33.27 ms |
| Ground installation in that frame | 2.57–9.53 ms | 1.69–1.90 ms |
| Water work on the main thread in that frame | 1.90–1.97 ms | < 0.01 ms |
| Full replay p95 | 19.56–23.79 ms | 19.20–19.60 ms |
| Full replay frames over 33.33 ms, pooled | 7 | 0 |

Two updated runs kept every install frame under 33 ms. The 33.27 ms run overlapped a separate graphical benchmark. Water preparation took 1.72–1.99 ms on the worker for tile `[8,0]`. All walks finished grounded at East 914.64.

The three streamed tiles matched the baseline in mesh, scenery and collision signatures, including exact triangle faces and winding. Worker installs, synchronous installs and tiles retained through a rebase produced identical signatures. Mac headless checks passed for terrain, scenic dressing, countryside clutter, continuous districts, coastal campaign and the world atlas. Raw samples and comparison results are in `build/road-terrain-install/`.

## Mac Arcade first-Goose follow-up

```sh
python3 tools/run.py arcade-startup-profile
python3 tools/run.py arcade-profile
python3 tools/run.py arcade-profile --render-history --trace-crown
```

The startup profile opens Arcade and starts Crossfire through the production menu actions with a fresh profile. It reports title, lobby, and first playable arena draw separately, then presents every simulated tick through the first regular Goose and the first visible Goose champion. The long replay uses Crossfire seed `351`. The sparse and continuous replays both present every tick inside the Crown and overtime windows. The investigation budgets are 25 ms p95 for each window and inspection of any frame above 100 ms.

A native OpenGL diagnostic on the baseline caught ten program links and two long first draws on the first frame that drew a rigged Goose. The production change shares the actors' opaque shader configuration between the Mage, the staff, and the champion body, trim, and gem surfaces. Emission stays at zero where the imported surface was non-emissive. The material copies preserve the imported palette, texture, two-sided lighting, metal and gemstone emission. The first existing Mage draw exercises the shared program. The lobby follows its existing draw path. A deterministic scene showing the Mage, staff, and all three champions produced byte-identical Mac captures.

The comparison used an Apple M1 MacBook Air on AC power, macOS 27.0, and Godot 4.7.2 Compatibility at 1280 × 720, with a 60 FPS cap and VSync. The control was `15c05ff` and the performance implementation was `5c54943` with the startup profiler. The two control runs and the completed follow-up drew the first visible champion at tick 3601 with 59 kills and 100 health.

| Routed startup metric | Control | Shared actor program |
| --- | ---: | ---: |
| Arcade action to first lobby draw | 17.86–21.11 ms | 17.86 ms |
| Crossfire action to first arena draw | 709.62–754.72 ms | 694.07 ms |
| First visible Goose champion frame | 286.83–293.26 ms | 21.62 ms |
| Draw portion of that frame | 272.93–278.41 ms | 7.68 ms |

Three further cold launch pairs measured title-to-lobby medians of 21.48 ms on the control and 24.86 ms with the shared program. The ranges were 20.49–34.50 ms and 19.27–30.92 ms. Median Start-to-arena latency was 743.91 and 795.74 ms respectively, with overlapping ranges of 738.94–858.56 ms and 749.55–817.58 ms.

In the separate continuous seed `351` replay, the first-use interval at 60.15 seconds dropped from 276.41 to 37.09 ms compared with the earlier continuous control. Draw time at that tick fell from 262.27 to 23.38 ms. The Crown defeat, reward, cash-out and final health and kill count matched the control.

| Crossfire profile | Crown p95 | Overtime p95 | Worst sampled frame |
| --- | ---: | ---: | ---: |
| Continuous render history | 19.454 ms | 25.001 ms | 40.11 ms |
| Three fresh-process sparse repeats | 18.338–19.569 ms | 17.751–19.438 ms | 81.73 ms |

Crown passed in all four completed runs. Overtime passed in the three sparse repeats and exceeded the 25 ms target by 0.001 ms in the continuous run. Every Crown and overtime frame in those runs stayed below 100 ms. A separate sparse attempt overlapped with another graphical benchmark and was discarded. Some startup attempts ended on loss of application focus and were excluded from the Goose timing comparison.

Mac headless checks passed for Arcade, deterministic pacing and the routed startup fixture. Raw Mac timings and visual captures are in `build/mac-arcade-goose-profile/`.

## Reusing verified checkpoint summaries

```sh
python3 tools/run.py campaign-profile -- --scenarios=checkpoint_control,checkpoint,checkpoint_long_control,checkpoint_long --start-minute=1075 --fps-cap=60 --vsync --trace-frames
```

The matched Apple M1 comparison used Godot 4.7.2 Compatibility at 1280 × 720, with VSync and a 60 FPS cap. It compared `d3a98a5` and `3d3f890` in three fresh-process pairs. Each measured 18 scheduled opportunities per workload. Other headless development checks shared the host. The short and long histories had 26 and 10,026 explored cells respectively.

| Workload | Median publication before and after | Median prior-candidate work before and after | Median scheduled frame before and after |
| --- | ---: | ---: | ---: |
| Short history | 13.60 → 8.19 ms | 6.02 → 0.49 ms | 30.01 → 24.68 ms |
| Long history | 51.42 → 30.50 ms | 23.73 → 1.85 ms | 68.03 → 48.32 ms |
| Long control without a write | 0 → 0 ms | | 16.00 → 16.07 ms |

A save reuses a compatibility result only when the bytes on disk match a checkpoint already verified and published by that store. Changed files and other writers still take the full validation path. Staging and readback verification remain part of every publication. The long write's median readback was 10.52 ms after the change, and all 18 long write intervals still exceeded 33.33 ms. The candidate's overall long-write p95 ranged from 20.58 to 46.12 ms on the shared host. Local traces are in `build/mac-next-development/`.

## Mac repeat runs for cold Hush, checkpoints and Arcade

The December 9 comparison uses the Apple M1 MacBook Air on AC power, macOS 27.0, Godot 4.7.2 Compatibility at 1280 × 720, a 60 FPS cap and VSync. The native workloads ran serially in fresh Godot processes with private save data. The Arcade repeats present every tick inside both measured windows. The continuous option also presents every setup tick.

```sh
python3 tools/run.py campaign-profile -- --scenarios=checkpoint_long_control,checkpoint_long --start-minute=1075 --fps-cap=60 --vsync --checkpoint-reveal
python3 tools/run.py dawnfire-profile
python3 tools/run.py arcade-profile
python3 tools/run.py arcade-profile --render-history --trace-frame-phases
```

### Checkpoints

The fresh `b928aaa` control missed all six 33.33 ms long-history write intervals and peaked at 53.11 ms. Reworking the existing JSON encoding and staged verification reduced the synchronous pilot maxima to 38.11 ms with unchanged fog and 40.42 ms with a new explored cell before each write. It preserves the saved format and checks the staged bytes before renaming. The previous build loaded new 10,001-cell archives through its normal reader.

The measured surface timer now hands a detached snapshot to one background writer. Initial, manual, traversal and quest checkpoints retain their synchronous publication and rollback. Older work settles before a later transaction or session switch. The native check covers every rendered interval from dispatch through observing publication, including any interval after dispatch. The first worker pilot peaked at 22.28 ms for unchanged exploration and 22.17 ms for changing exploration.

### Hush

In a diagnostic control, the first Hush RSS sample was 261.1 MiB. RSS was already about 267 MiB at the arch before accepting the transfer. Mounting the destination raised Godot's static allocation by about 1.7 MiB and freeing the source lowered it by 20.3 MiB. The ordinary Fane portal now releases its detached world before mounting the replacement. Fane and Hush reuse compatible generated ground on surface returns. A paired trace measured a 19.2 MiB reduction in static memory during the Fane mount. The Fane and Hush backgrounds retain the same visible fog and lighting while using a smaller radiance texture. A native pixel comparison matched exactly and Godot reported 0.66 MiB less tracked texture memory per space.

### Arcade

The fresh baseline measured 17.82 ms Crown and 18.19 ms overtime p95. The frame trace also measured a slower focused run with 21 Crown intervals over 25 ms, all dominated by the draw phase. A native OpenGL probe attributed three slow Crown intervals to buffer presentation. The median wall time in that call was 13.20 ms with 0.38 ms of thread CPU time. Aligning the replay's updates with the ordinary scene-loop signal still produced a 45.01 ms presentation wait. Another prototype removed redundant draw state and label changes and still measured 28.91 and 29.15 ms p95. The measured trials retained the same game result, device settings and frame counts. The optional buffered trace reports frame phases and focus after sampling finishes.

A later capture reproduced the severe slowdown at 63.46 ms Crown and 87.83 ms overtime p95. Every measured interval ran while the window was unfocused. On the slow frames, median time before drawing was 45.12 ms and 42.29 ms respectively. Median draw time was 6.57 ms and 5.48 ms. The repeated delay was mostly before the engine's next process signal. The large slowdown and the smaller focused presentation stalls were observed under different conditions.

Normal Arcade play pauses on focus loss. The earlier profiling loop advanced manually in the background. The native fixture now requests foreground focus before the replay. A lost-focus interval stays in the trace and disqualifies the window from acceptance. Direct and LaunchServices launches correctly rejected the locked session. The previous warmed-history setup and exact 959/479 interval windows remain the acceptance workload. [Pinned Godot macOS foreground implementation](https://github.com/godotengine/godot/blob/ed1daf0bf/platform/macos/display_server_macos.mm#L2481-L2506)

### Integrated results

The Mac console locked at 07:10:11 GMT, before the integrated run sequence started. The checkpoint comparison keeps full dispatch-to-publication intervals. The Hush memory measurements are still recorded against their 256 MiB threshold. Arcade attempts without foreground focus supply diagnostics only.

| Repeat | Checkpoint max, six writes | Slowest warm Hush entry / return | Hush peak sampled RSS | Arcade Crown / overtime p95 |
| --- | ---: | ---: | ---: | ---: |
| 1 | 24.01 ms | 284.44 / 1,055.47 ms | 246.6 MiB | 62.07 / 94.68 ms, locked session |
| 2 | 23.90 ms | 270.78 / 1,068.23 ms | 302.2 MiB | 63.46 / 87.83 ms, 0 focused intervals |
| 3 | 22.98 ms | 284.97 / 1,303.60 ms | 359.3 MiB | Stopped before measured windows after the foreground request failed |

All 18 long-history autosaves met 33.33 ms. The second and third runs added explored cells during the workload. Atlas also passed at 42.15 ms pan p99, 67.88 ms pan maximum and 26.22 ms zoom p99. All 33 Hush round trips passed timing and world-count checks. Both Hush RSS misses were on the first cold entry. Focused Arcade repeats require an unlocked console.

A short unfocused Hush diagnostic sampled 225.0 MiB RSS on cold entry, so the locked session alone was insufficient to reproduce the RSS misses. An external same-process sampler agreed with the fixture's RSS. Physical footprint rose from 718.1 MiB at cold entry to 740.0 MiB at warm entry while RSS fell to 210.9 MiB and Godot static memory held at 189.85 MiB. No measured Hush allocation explains the full cold RSS spread.

Seven headless suites passed on the integrated gameplay revision. The worker suite passed 22 checks, including failed writes, manual ordering and interrupted landing. Independent Mac runs passed 533 Hush rescue checks across the four legacy route and calling combinations. The budget check passed 14 unit tests. Raw logs are in `build/mac-performance-dec09/`.

## Handcrafted opening

On the Apple M1 MacBook Air, profile both campaigns in Godot 4.7.2 Compatibility at 1280 × 720, a 60 FPS cap and VSync. The preserved campaign at `dff8d1d` and the handcrafted opening at `16e5b85` used short foreground samples on the same Mac. Each steady sample used 240 post-draw intervals. The bridge samples advanced 180 physics ticks and crossed the terrain window boundary grounded.

| Workload | Preserved p95 / max (ms) | Handcrafted p95 / max (ms) |
| --- | ---: | ---: |
| Wayfarer’s Rest | 20.86 / 29.54 | 17.90 / 21.28 |
| Road streaming | 19.98 / 29.74 | 18.61–29.54 / 20.73–33.14 |
| Stationary atlas | 17.91 / 19.38 | 18.26 / 20.52 |
| Fane entrance | 18.74 / 21.81 | 18.25 / 21.39 |
| Hush entrance | 18.87 / 20.84 | 18.59 / 19.95 |

The first authored bridge version had repeatable first-use frame intervals of up to 107.52 ms before the streaming window moved. The stage trace put the delay in rendering. Geometry and water remained visible when isolating the two bridge lights identified the cause. Daylight fixtures use emissive materials throughout the fixed outdoor map. The tested Fane and Hush retain positional lighting. All three measured bridge passes after the change stayed below 33.33 ms. Two still had a higher p95 than the preserved road replay.

The rendered Hush marsh walk measured 18.29 ms p95 and 21.37 ms maximum over 371 intervals. Tidewatch and Brine Head measured 18.62 ms and 19.16 ms p95. Readiness including checkpoint publication was 390 ms into the Fane, 57 ms into the Hush, 151 ms back to the Fane and 314 ms back to the surface. The two campaigns differ in geography, actors, HUD and atlas. These samples cover the opening through Tidewatch. Longer sessions and future populated regions require their own measurements.

The follow-up at `7acf2e3` repeated the bridge in a fresh process and then in the same world. Both runs averaged 60 FPS and crossed the streamed window boundary. The first run measured 18.69 ms p95 and 20.26 ms maximum. The repeat measured 18.63 ms p95 and 21.43 ms maximum. The opening atlas took 40.40 ms to draw and its steady sample measured 18.23 ms p95.

## Expanded handcrafted world

The native Mac profile used gameplay revision `d8b5f5e`, Godot 4.7.2 Compatibility, an Apple M1 MacBook Air, 1280 × 720, a 60 FPS cap and VSync. All recorded frames were foreground. The bridge and Mirecross runs used directional inputs to walk through normal terrain streaming. The settlement and wilderness samples used isolated bookmark placements and settled before timing.

| Workload | Frames | p95 / max (ms) | Frames over 33.33 ms |
| --- | ---: | ---: | ---: |
| Wayfarer’s Rest | 240 | 23.07 / 32.62 | 0 |
| Alder Bridge | 179 | 20.43 / 29.95 | 0 |
| Mirecross origin rebase | 179 | 20.26 / 35.18 | 1 |
| Whole-valley atlas | 180 | 18.44 / 20.40 | 0 |
| Briarstead | 150 | 18.65 / 21.31 | 0 |
| Larchglass Grove | 120 | 28.34 / 37.24 | 1 |
| Glasswell | 150 | 18.77 / 34.06 | 1 |
| Reedharbor | 150 | 19.24 / 21.05 | 0 |
| Highwater | 150 | 19.58 / 22.55 | 0 |

All eight sampled town checkpoints loaded grounded with nine terrain chunks. The Mirecross walk crossed into a different floating origin and retained nine chunks. The full title-to-courtyard readiness sample was 3.06 seconds. These are short local measurements. A separate headless replay walked the actual 4.17 km road from Tidewatch to Highwater Headworks through three origin shifts, entered the gate grounded and reloaded the landing checkpoint. Local logs and captures are in `build/expanded-world-review/`.

The atlas follow-up at `cfef6a7` sampled 180 foreground frames at 1280 × 720 after the label and palette changes. The whole valley averaged 60 FPS with 18.86 ms p95 and 25.30 ms maximum. The compact visual check used 800 × 450 and 140% text size.

## Story texture memory and filtering

The comparison holds the world at `761b142` and applies only the texture changes from `592b955`, `2042909` and `bca561e`. Start a Fighter journey at Wayfarer’s Rest with the normal camera and HUD at 08:40. The Apple M1 Mac used Godot 4.7.2 Compatibility at 1280 × 720 with the 60 FPS cap.

| Opening market | Original | Updated |
| --- | ---: | ---: |
| Godot texture memory | 102.5 MiB | 27.0 MiB |
| Draw calls in the matched frame | 364 | 364 |
| Primitives in the matched frame | 302,252 | 302,252 |
| Average FPS per foreground run | 60.0, 60.1 | 60.0, 60.0 |
| Frame p95 per foreground run | 19.09, 20.27 ms | 17.21, 17.41 ms |

The 75.5 MiB saving comes from the texture import settings. The original PNGs remain intact. Fourteen colour sheets now import at up to 256 pixels per side. Nine prop maps use the same limit and mipmaps to reduce shimmer on the wagon, crate and barrel. The campaign asset suite checks imported dimensions and prop mipmaps. For a visual check, compare the wagon below the tree at the market, the timber and rug inside The Red Apron, and the floor pattern at the Sunken Fane entrance.

Memory uses `Performance.RENDER_TEXTURE_MEM_USED` in matched captures. Each timing run sampled 120 consecutive rendered intervals after settling. Runs that lost window focus were excluded. Both builds averaged near the cap, and both had frames over 16.67 ms. These short samples leave sustained performance, streaming and Android frame times unverified.

# Embervale 2 MVP demo implementation plan

The 0.1.2 demo uses a fixed overhead perspective with a visible player character. Earlier first-person camera references below describe the previous design.

Build the agreed M1 vertical slice, following the M0 controls and Android prototype. The result is a 30–45 minute first adventure with two seeded configurations, real-time first-person play, an authored mystery, a small dungeon, and a return visit that shows the consequences of the player's choices.

The [design](DESIGN.md) supplies the creative direction. The [technical specification](TECHNICAL_SPEC.md) supplies the rules, data contracts, input mappings, and A01–A22 acceptance cases. This plan orders that work and identifies the evidence needed at each stage. Implementation began from this plan. The current candidate and remaining acceptance work are recorded in [BUILD_STATUS.md](BUILD_STATUS.md).


## Current implementation checkpoint

The repository now contains a native Godot demo candidate with the app shell, seeded district, real-time movement/combat, crossing and delivery transactions, two-copy saves, lantern dungeon, evidence journal, supported conclusions and return conversation. Local and Android emulator checks are available as repeatable commands.

| Stages | Current state |
| --- | --- |
| 1–2: environment, input and shell | Implemented; actual handheld mapping remains open. |
| 3–7: real-time prototype, generation, world, delivery, checkpoints | Playable and covered by targeted simulation/scene tests. The small district is resident rather than chunk-streamed. |
| 8–9: combat, lantern, investigation and local life | Implemented with targeted fixtures; a complete unassisted human playthrough is still required. |
| 10: atmosphere, usability and pacing | Procedural low-poly art, textures, sound, day/night, map and settings are present. Production animation, richer sound and measured 30–45 minute pacing remain open. |
| 11: Android verification and handoff | ARM64 APK and emulator QA are available. Physical console performance, mapping, Thor lid/display and unfamiliar-player gates are pending. |

The acceptance criteria below remain the completion standard. A candidate build does not close a case whose physical-device or player evidence is missing.

## 1. Demo scope and completion

The player can start a fresh or entered seed, choose Fighter or Mage, investigate the receipt, reach the Sunken Fane, acquire and use the surveyor's lantern, deliver the grain, establish what happened to the omitted village, and return to the inn. At the end they can continue exploring the district, inspect the consequences, save, quit, and resume.

| Deliverable | Demo requirement |
| --- | --- |
| **Platforms** | Native Android APK for Retroid Pocket 5 and AYN Thor, with a complete local MacBook editor workflow. Record the tested Thor variant and use Thor Lite as the conservative assumption. |
| **Controls** | Built-in ABXY controls, action-derived button hints, remapping, full keyboard/mouse equivalents, and debug controller emulation that works with no controller attached. |
| **World** | One district joining the Western Hearths to the River March. A western inn and market, an eastern recipient settlement, river approaches, the Sunken Fane, a landmark vista, and safe return routes. |
| **Generation** | Any valid eight-digit seed generates a validated district. Reference seed 00000000 uses the flooded bridge profile and 00000001 uses the guarded bridge profile. Both tell the same local history and investigation. |
| **Combat and builds** | Fighter and Mage starting kits, explicit real-time attacks, guard/ward, heavy attacks, two ability slots, two enemy behaviours, and defeat with recoverable coin. |
| **Exploration** | A short Fane dungeon, the shared lantern, a readable mechanism, a return shortcut, and a new response at the previously visited inn-side stone. |
| **Story** | One complete receipt investigation, evidence and attributed testimony in the journal, an optional ferry detour, supported conclusions, a local aftermath, and a lead towards the larger campaign. |
| **World response** | A scheduled grain cart, foot-delivery and wagon-delivery paths, crossing authority, destination supply, and matching traffic, market and rumour changes. |
| **Persistence** | Safe checkpoints, manual save/load, two-copy recovery, preserved manifest and game time, and Android suspension/process-loss recovery. |
| **Presentation** | A coherent 3D art treatment, a dressed inn and Fane, readable actors and clues, day/night, a seeded weather change, spatial sound, and adjustable text/motion settings. |

Use provisional content budgets of eight speaking roles, two enemy archetypes, and a dungeon assembled from roughly five to seven small spaces. Set final room and walking distances after the greybox playthrough. Those budgets are production choices for this demo and can be adjusted when measured.

Retain the four-region campaign and original-seed name lookup in their existing later milestones. Every demo quest and required clue binds to a playable district location.

## 2. Intended first playthrough

| Beat | Player experience | Systems it proves |
| --- | --- | --- |
| **Arrival, about 3–5 minutes** | At the inn, the carter produces the receipt and the innkeeper recognises his signature. The player can inspect it and ask questions, or leave and discover trouble first. | Controller-driven dialogue, inspection, journal, shared history, a truthful lead. |
| **The crossing, about 5–8 minutes** | The grain cart reaches a blocked route. A visible landmark or ferry bell suggests another way. The player finds the hold's terms and the local explanation. | Live schedules, actual world-state rumours, two seed profiles, readable route choices. |
| **The Fane, about 8–12 minutes** | Follow a short route through the ruin, face its threats, find the lantern, learn its use safely, and operate a mechanism. Discover a useful historical mark. | First-person combat, exploration capability, authored spatial progression and return path. |
| **Putting the accounts together, about 5–8 minutes** | Compare records and testimony, establish who authorised the village's exclusion, and present the supporting evidence. Choose how to settle the local dispute. | Evidence, inference, optional checks, early solutions, fail-forward paths and consequences. |
| **Delivery and return, about 5–8 minutes** | Complete delivery or observe the wagon arrive, revisit the inn-side stone, and hear the updated account. See the consequence of route control. | Cargo ownership, once-only reward, visible aftermath, useful revisit and save/load. |

The durations are pacing targets for an unfamiliar player. The quest predicates permit early evidence, early deliveries and a different order. Time spent in dialogue and menus follows the specification's modal pause rules. The final presentation responds to the actual order and outcomes.

## 3. Build sequence and dependencies

| Stage | Depends on | First reviewable result |
| --- | --- | --- |
| **1. Blueprint and environment** | Existing documents | A concrete district/case blueprint and reproducible blank Android export. |
| **2. Input and app shell** | Stage 1 | Title, seed entry, settings and menus usable locally and with controller events. |
| **3. M0 real-time prototype** | Stage 2 | Inn-to-bridge greybox, Fighter/Mage attacks, a hostile and a cart that moves while the player waits. |
| **4. Deterministic generation** | Stage 3's manifest interface | Two generated profiles with tested routes and required bindings. |
| **5. World assembly and navigation** | Stage 4 | Both profiles can be walked, entered, exited and revisited. |
| **6. Crossing and delivery loop** | Stages 3–5 | A complete greybox delivery through each resolution, with world consequences. |
| **7. Checkpoints and recovery** | Stage 6 | Save, quit and resume the working loop, including a cart in transit. |
| **8. Combat, lantern and dungeon** | Stages 5–7 | Both callings finish the Fane and use its discovery back at the inn. |
| **9. Investigation and local life** | Stages 6–8 and the Stage 1 case blueprint | The authored mystery and ferry detour can be completed in different orders. |
| **10. Art, sound and pacing** | A playable loop through Stage 9 | An adventure with its intended mood, readable action and visible aftermath. |
| **11. Android verification and handoff** | Stages 1–10 | A reproducible demo APK and recorded acceptance results. |

Start automated checks with Stage 1 and add coverage at each relevant stage. Android checks run throughout these stages. The last stage consolidates the evidence and fixes remaining failures.

Use a local build, commit and test record after every coherent completed task. A missing handheld can leave its hardware row pending while local and emulator work continues. Identify which evidence came from the Mac, an emulator or an actual console.

## 4. Stage 1 — Blueprint and reproducible environment

### Tasks

1. Verify the pinned Godot editor, matching export templates, JDK and Android toolchain. Locate existing installations before downloading anything. Create a repeatable editor launch and headless test command. The current repository contains documentation only; Godot was absent from PATH at the planning check. ADB, SDK tools, an emulator binary and an ARM64 Android 36 image are present.
2. Create one Godot project, Android development and QA presets, and release-mode export configuration. Keep development keys local. Use stable package/signing identities for update tests and a distinct QA application ID for destructive scenarios.
3. Create the ARM64 AVD and record its resolution, density, renderer and OS. Add an Android 13/API 33 AVD for the device-OS baseline when the matching image is available. Export, install, launch, capture a screenshot and collect startup logs.
4. Draw a district schematic covering the inn, cart staging area, west-bank approach, recipient, Fane, alternate paths, witness locations and inn-side stone. Place each required route and its exit before dressing terrain. Define separate foot and cart permissions.
5. Write the case blueprint before branching dialogue. Record the actual prior delivery, signature, charter alteration, responsible actor, motive, event times, innocent concealments, and what each person knows. Assign stable IDs to roles, sources, capabilities and required conclusions, with two independent evidence sources and a path that succeeds without an attribute check.
6. Define the final states of the case, delivery and crossing authority independently. Sketch the return-visit presentation for each meaningful combination. Include a conclusion supported before the Reeve offers the job.

The working speaking-role budget is the innkeeper, carter, reeve, miller/trader, ferryman, hold officer, Circle keeper and eastern recipient. Give each role a function in the case or a route decision. Choose final names from the seeded naming rules and keep bindings on stable role IDs.

### Acceptance and commits

A clean checkout imports and launches on the Mac, and a blank native Android scene launches from an APK. The blueprint has a traceable truth-to-evidence-to-conclusion path in both crossing profiles. Commit the project/export setup separately from the authored blueprint. Suggested subjects are `build: initialise Godot Android project` and `docs: define demo district and investigation`.

## 5. Stage 2 — Input, menus and application lifecycle

### Tasks

1. Implement the app/session boundary, input contexts and independent pause reasons. Start with an authored fixture using the manifest interface that generated districts will later use.
2. Define all gameplay and menu actions from specification §14. Implement Mac keyboard/mouse bindings, ABXY profiles, settings persistence and actual-device selection. Keep mouse displacement and stick turn rate correct at different frame rates.
3. Build the title flow, Quick Start, Fighter/Mage selection, random seed, typed seed input and a controller-operated hexadecimal editor. Display the canonical seed before starting.
4. Implement an action-hint component and focusable menu shell. Include working navigation for settings, inventory, character, journal, map and save/load. Fill each page with real data as its stage is implemented.
5. Build the debug keyboard-to-controller adapter and input diagnostic. Verify it with an empty physical controller list. Include axis strengths, trigger thresholds, releases, UI repeat and source switching.
6. Exercise focus loss and reconnect. Ensure a menu-opening press never confirms the initial selection or attacks on close. Keep the input/notification handler responsive while world processing is paused.

### Acceptance and commits

Complete title, seed and settings using keyboard-only navigation, then the emulated controller. Show correct hints after a rebind and ABXY-profile change. The Android app can open a menu, background, resume and close the menu without unintended input or time progression. Cover A07, A13, A19 and A20 as far as the shell supports. Use separate commits for the router and bindings, menu/hint shell, and controller emulation.

## 6. Stage 3 — M0 real-time prototype

### Tasks

1. Build the first-person controller with the specified capsule, walking, sprint, crouch, jump, view settings and weapon readiness. Test a slope, low ceiling, narrow doorway and a portal-sized opening.
2. Add the authoritative session clock and ordered command boundary. Draw the day/time in the diagnostic. Stand still and observe it advancing. Pause and resume from every shell page.
3. Build an inn doorway, bridge approach, distant tower and torchlit room from simple geometry. Walk this route using ordinary Mac input and emulated sticks.
4. Implement the minimal Fighter attack/guard and Mage bolt/ward against a dummy and one independently moving hostile. Put action phases and contact results in the session. Confirm wall occlusion and a readable telegraph.
5. Create a cart record and a short legal route. Its scene projects the record's scheduled motion. Watch it leave without moving the player and reproduce the same arrival while the destination is unloaded.
6. Export and repeat the short loop on Android. Capture an initial performance sample and input mapping trace on each available target handheld.

At the specified initial clock, the 17:50 cart departure occurs 15 seconds of active simulation after the 17:40 spawn. Make the cart's later waiting approach reachable and visible to a player who spends longer in the inn. Preserve its identity as the rest of the delivery quest is added.

### Acceptance and commits

M0 demonstrates continuous movement, explicit real-time combat and autonomous traffic through normal entry points. Check pause/time, basic contact, crouch and reconnect cases from A04, A06 and A07. Record any actual-console evidence still pending. Suggested commits cover movement/camera, clock/pause, combat contact and scheduled traffic separately.

## 7. Stage 4 — Seeded manifest and validation

### Tasks

1. Implement canonical seed parsing and the versioned integer hash, using the specification's vectors. Add a manifest encoder and digest with stable field and collection ordering.
2. Generate the shared district skeleton and assign stable IDs. Bind a reference to every playable quest location, clue source, NPC role, portal, spawn and route.
3. Select the two crossing profiles through the ordinary seeded rule. Vary local terrain, route shape, module arrangement, props and names while preserving case truth and historical site relationships.
4. Validate foot/cart reachability, route slopes and widths, required connectors, clue access, independent evidence sources and state-dependent returns. Use the Stage 1 case blueprint to create the initial declarative source and capability requirements, then keep the Stage 9 dialogue definitions bound to those same requirements. Include negative chunk coordinates.
5. Implement eight bounded placement attempts and the matching authored fallback. Report why validation failed and retain the chosen profile during retries.
6. Compare the generated manifest on Mac and in the QA APK. Start with the two reference seeds and a 256-seed sweep, with 2,048 seeds reserved for final generation verification.

### Acceptance and commits

Seeds 00000000 and 00000001 produce their intended profiles using the regular New Game route. Generation order and visits do not change their hashes. Required references resolve, each seed terminates, and fallback remains playable. Cover A01 and the pure-data portions of A02 and A16. Commit hashing/identity before generation, then validation/fallback.

## 8. Stage 5 — Materialise the district and connect its spaces

### Tasks

1. Materialise terrain, reserved routes and site modules from the manifest. Align boundary samples and give visual props collision only where required for play.
2. Assemble the inn interior, settlement approaches, bridge/causeway or quarry route, Fane exterior and a separate dungeon space. Use named reciprocal portals and validated spawn anchors.
3. Build local navigation from the same walkable layout. Keep cart pathing on its mode-specific route graph. Wait for actual navigation readiness before releasing actors.
4. Make both sides of a shared crossing read the same permission and mechanism state. Add visual repair/gate states driven from session facts.
5. Implement loading transitions and chunk activation where needed by the district. Keep collision ready ahead of movement and active combat actors resident. Discard stale requests after session replacement.
6. Walk each required route and exit with the real capsule. Inspect landmark sightlines and generate usable directions for both profiles.

### Acceptance and commits

Walk through both profiles, into and out of the Fane, and over a chunk seam. Repeat after replacing the session during an outstanding load. A graph-valid route must also be physically usable. Cover A03 and physical A02 cases. Keep geometry, navigation and loading changes in reviewable commits.

## 9. Stage 6 — Complete the greybox crossing loop

### Tasks

1. Implement typed inventory and cargo ownership, repair materials, coin, basic equipment and the one-shot claim mechanism. Route all changes through atomic session transactions.
2. Turn the cart prototype into the two-leg delivery. It travels from staging to the approach, waits while blocked, and resumes on a legal vehicle route. Use one cargo ID across the cart, player custody and recipient.
3. Implement profile 0's repair, old crossing and hold agreement, and profile 1's upstream agreement and quarry route. Foot delivery works with zero gold. Keep repair and hold authority mutually exclusive while delivery is tracked independently.
4. Reconcile objectives for players who find materials, discover the route or complete delivery before accepting the job. Present valid current verbs and reject stale pickups/reports without consuming resources.
5. Apply destination supply on delivery, then make the reward collectible once. Drive a vendor's stock/price response, traffic and inn rumour from the same facts.
6. Add a follow-up visible haul on an opened wagon route. Provide wait-at-inn advancement so the player can see later consequences without a long inactive delay.

### Acceptance and commits

Finish the greybox delivery using both profiles, manual carriage and wagon arrival. Test an offscreen delivery, duplicate report, last-tick pickup and later repair after foot delivery. Check A05, A08 and A09. Commit inventory/transactions, crossing outcomes and consequence presentation separately. This is the first complete local quest loop.

## 10. Stage 7 — Save and restore the loop

### Tasks

1. Add explicit snapshot conversion for all state implemented so far. Store the manifest and digest with game time, player/space, cargo/events, rewards, route facts, inventory and safe anchors.
2. Implement A/B envelope writes, validation, revision selection and visible write/load errors. Serialize writes and accept snapshots only at the specified safe boundary.
3. Expose manual save/load through the real menu. Add pending autosaves, safe arrivals, outcome checkpoints and save-and-quit confirmation after verification.
4. Restore the session before materialising actors, then verify the saved pose and use the ordered safe-anchor recovery when necessary. Load a cart halfway through a segment without duplicating it.
5. Test background and force-stop separately. Simulate interrupted writes, a newer schema, changed generator defaults, incompatible catalog references and an invalid saved pose.
6. Keep representative saves for future regression runs. Extend the serializer and fixtures in the same commit as every later persistent feature.

### Acceptance and commits

The delivery loop survives a fresh process, including its exact cargo owner, claimed reward, chosen road authority and clock. A failed write preserves the previous usable copy and exposes a retry. Cover A10, A13 and A14, plus A11's position recovery. Commit snapshot format and storage/recovery in distinct changes.

## 11. Stage 8 — Complete combat and the Fane

### Tasks

1. Finish data-defined combat phases, resources, contact/occlusion, assists, damage feedback and a detail log. Add the fast skirmisher and the slower enemy with a clear charging windup.
2. Support both ability slots and the selected-slot persistence. Use shove and a temporary defensive ward as the initial effect primitives, with calling-specific definitions and tuning. Verify selection and activation through controller and Mac bindings.
3. Add defeat, inn respawn and the current recoverable coin cache. Handle odd coin, repeat defeat, unreachable falls and once-only collection. Preserve quests and cargo custody.
4. Assemble the Fane's entry, safe lantern discovery, teaching mechanism, combined observation/mechanism chamber and return. Place a small set of encounters around the same layout.
5. Grant the lantern through a persistent capability. Reveal authored marks and operate mechanisms through separate idempotent results. Both callings can finish the dungeon independently of optional dialogue checks.
6. Add the lantern response at the inn-side stone and update the generated directions/map after discovery. Test the route in both directions and resume a save made inside.

### Acceptance and commits

Finish the dungeon with Fighter and Mage in both profiles, read its evidence and leave safely. Use the new capability on a previously visited object. Complete A06, A11 and A17. Commit enemy behaviour, abilities, defeat recovery and lantern progression as separate features.

## 12. Stage 9 — Investigation, dialogue and local routines

### Tasks

1. Turn the Stage 1 case blueprint into versioned definitions and bound sources. Keep truth data separate from acquired evidence and recorded witness claims.
2. Implement evidence acquisition, attributed statements, corrected testimony, historical times, AND/OR inference predicates and supported conclusion commands.
3. Write the inn arrival, crossing discussions, documents and confrontation. Reuse the verified crossing outcomes as consequences. The case can resolve before an optional interview if the player already has sufficient evidence.
4. Implement the small journal/evidence view, source review, unresolved questions and staged requested hints. Gate the explicit solution hint with confirmation and persist its level.
5. Add simple daily routines and reachable conversation anchors for the eight roles. Give missed meetings and failed checks an alternate record or contact, and derive directions from actual generated landmarks.
6. Complete the independent ferry detour as one short local story with a visible or audible lead. Its clue or practical reward enriches the trip while the main investigation retains its alternate evidence path.
7. Finish the local aftermath and closing campaign lead. Once the grain and investigation are settled, let the player continue inspecting the district and save their resulting world.

### Acceptance and commits

Solve the mystery in different clue orders, before accepting its offer where supported, after a missed meeting, and after an unsuccessful optional check. Repeat after save/load. Ask a fresh player to explain their conclusion using discovered evidence. Cover A15, A16 and the logical portions of A18. Commit evidence/inference, journal/hints and authored case content separately.

## 13. Stage 10 — Atmosphere, usability and pacing

### Tasks

1. Establish the inn-door vista as the visual benchmark. Replace greybox geometry with a consistent modular treatment of stone, wood, water, cloth and foliage. Give each landmark a recognisable silhouette.
2. Dress the inn, crossing, recipient and Fane to support the case. Place visual evidence at readable distances and show the changed crossing, authority and supply through tangible scene differences.
3. Give the recurring actors recognisable clothes and gestures. Add only the locomotion, attack, guard, interaction and idle animation required by the implemented behaviours.
4. Add day/night lighting and a seeded clear-to-fog or rain transition. Apply the same weather facts to forecasts, light and sound. Keep clues usable at night and in poor weather.
5. Add spatial wind, water, bell, footsteps, hearth and weapon cues, plus a small musical palette for the inn, travel and Fane. Track asset provenance alongside authored assets.
6. Review every prompt, dialogue page, map, clue and inventory action at the target screen size and with larger text. Check ABXY layouts, alternate input hints, low motion and the ordinary local MacBook flow.
7. Time a first exploratory run, a direct run and a return visit. Adjust route lengths, encounter spacing, hints and repetitions based on what players actually do.

### Acceptance and commits

A new player recognises a person and a place, follows usable directions with markers off, and notices their chosen consequence on return. The tool, clues and enemies remain readable at baseline resolution. Complete A12 and A18's visual cases. Commit art, sound and measured gameplay tuning by coherent purpose.

## 14. Stage 11 — Android validation and demo handoff

### Tasks

1. Finish the QA APK driver and host runner already introduced during earlier stages. Select a seed/scenario/test slot, submit real input or normal session commands, assert on committed state, and capture current-run results with timeouts.
2. Run the full A01–A22 matrix. Record Mac/headless, emulator and console results separately. Run one complete unfamiliar-player route per reference profile, using different callings and delivery outcomes. Cover the remaining calling/profile/outcome combinations with targeted ordinary-entry-point scenarios and relevant save fixtures. State clearly which checks start from a fresh game and which use prepared state.
3. Run the 2,048-seed data sweep and physically traverse a representative sample, including negative coordinates and deterministic fallbacks. For every failure retain the seed, build and reproduction.
4. Run the repeatable 20-minute performance route on Retroid Pocket 5 and the available Thor. Record the variant, firmware, ABXY mode, renderer, resolution, fan mode, battery/charging conditions, frame percentiles and memory. Check the conservative Thor tier before claiming its coverage.
5. Test Thor display placement and lid behaviour, Android Home/Back, suspension during each modal/transition, process recreation, ordinary quit and an in-place update preserving campaign data.
6. Export the full standalone demo in release mode with all assets included. Verify its controls, save/load, missing-debug-tools checks and clean installation on a separate QA/test slot.
7. Produce the APK checksum and build identifier, tested-device report, current known issues, control guide, and the reproduction commands. Place build outputs in the ignored build directory and commit the concise build/test record.

A gameplay state fixture may set up a test, but traversal evidence comes from moving through the actual scene and input path. Screenshots complement state assertions. A passing Mac simulation cannot establish the handheld's firmware mapping or thermal performance.

### Acceptance and commits

All A01–A22 acceptance cases have recorded results, and their required checks pass before claiming M1 completion. The demo launches as a complete APK, survives the required recovery paths, and can be played through using the console controls. A locally playable APK with pending hardware evidence is a demo candidate. Label each missing device result in its handoff and continue all work that can be completed locally. Finish the remaining fixes as focused commits, then commit the tested build record.

## 15. Acceptance coverage and review gates

| Acceptance cases | First implementation stages | Final evidence |
| --- | --- | --- |
| **A01–A02** — seeds and fallback | 4–5 | Hash comparisons, seed sweeps and capsule/cart traversal. |
| **A03** — geometry and loading | 5 | Seam, portal, nav readiness and stale-request reproductions. |
| **A04–A05** — time and ordering | 3 and 6–7 | Stand-still departure, pause/suspend and fast-forward comparisons. |
| **A06–A07** — combat and input | 2–3 and 8 | Contact traces, low ceilings, held input and focus/reconnect checks. |
| **A08–A09** — quest and cargo | 6 | Early solutions, zero-gold passage, duplicate reports and offscreen delivery. |
| **A10–A11** — persistence and recovery | 7–8 | Corrupt-write fixtures, invalid poses, repeat defeat and cache claims. |
| **A12–A14** — feel, pause and upgrades | 7 and 10–11 | Fresh-player observation, lifecycle traces and compatibility fixtures. |
| **A15–A18** — mystery and tool | 8–10 | Clue-order tests, case validation, lantern return and journal readability. |
| **A19–A20** — controller-free Mac and hints | 2 onward | Complete ordinary/emulated input routes, remap and glyph captures. |
| **A21–A22** — actual handhelds | 3 onward, consolidated in 11 | Built-in control mapping, performance and Thor display/lid results. |

Review at four concrete points. After Stage 3, assess control feel, readability and the Android build. After Stage 7, replay the complete greybox delivery after restarting the app. After Stage 9, observe a player complete the case and explain the evidence. After Stage 11, inspect the standalone APK and its acceptance report. Use these results to revise measured budgets and the next tasks.

## 16. Working layout and commit discipline

Create folders when their first tasks introduce usable content.

| Location | Purpose |
| --- | --- |
| `project.godot`, `export_presets.cfg` | Project settings and Android export configuration. |
| `src/app/`, `src/input/` | Session lifecycle, input contexts, device normalisation and hints. |
| `src/game/`, `src/world/` | Authoritative state, generation, route/event data and scene materialisation. |
| `src/player/`, `src/combat/` | Movement, look, actions, contact and actor behaviour. |
| `src/quests/`, `src/save/` | Evidence, inference, outcomes, snapshots and recovery. |
| `scenes/`, `content/`, `assets/` | Runtime scenes, typed authored definitions and production art/audio. |
| `tests/`, `tools/` | Headless checks, in-engine scenarios, Android runner and input diagnostics. |
| `build/` | Ignored APKs, recordings and generated test output. |

Follow [AGENTS.md](AGENTS.md). Each reasonably sized completed change receives a focused Conventional Commit, with related state conversion, checks and documentation included. Review the diff and stage intended paths explicitly. Keep the project importable at commit boundaries. Record verification limits when relevant, especially pending physical-device results.

Start each task by tracing its normal entry point and dependencies. Finish by exercising the affected path locally, running the relevant automatic checks, updating its evidence, and committing it. Add a regression case for any discovered problem involving quest progress, persistent state, input boundaries or generated reachability.

## 17. Production risks to resolve through the build

| Risk | Early evidence | Implementation response |
| --- | --- | --- |
| **Input works on the Mac but maps differently on a console.** | Stage 2 diagnostics and Stage 3 handheld input pass. | Keep physical position, action and printed legend as separate verified mappings. Save the device/firmware profile and test both triggers together. |
| **The mystery becomes ambiguous or inaccessible after generation.** | Stage 1 case graph and Stage 4 binding checks. | Stabilise the case history before dialogue, validate independent clue sources and test alternative arrival orders. |
| **A complete-looking scene has no durable world consequence.** | Stage 6 greybox delivery and Stage 7 restart. | Drive cargo, supply, authority and rewards through the session transactions and save all of them together. |
| **Loading or pausing breaks the clock or input.** | Stage 2 contexts, Stage 5 transitions and Stage 7 resume. | Track pause reasons separately and use actual navigation/collision readiness while holding gameplay time. |
| **A handheld slows after a few minutes.** | Stage 3 early trace and Stage 10 repeated route. | Reduce expensive shadows, vegetation, render resolution and activation bursts according to the measured bottleneck. Verify sustained results before growing the district. |
| **Art or writing expands faster than the demo.** | Stage 7 delivery and Stage 9 case playthrough. | Spend the content budget on the places, people, clues and consequences already in the working loop. Calibrate additional content only after that loop meets its pacing target. |

Calendar estimates should follow measured task throughput. Re-estimate after the M0 export and control pass, after the complete greybox save/load loop, and after the first unassisted case playthrough. Use completed playable results, measured performance and current acceptance evidence to decide when the demo is ready.

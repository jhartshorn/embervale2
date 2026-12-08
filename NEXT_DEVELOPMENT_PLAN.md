# Embervale 2 development priorities

Review baseline `d3a98a5` on 8 December 2026. **Steal Back the Dawn** is the primary campaign. Horde Happy Hour is a separate replay mode. The ranking weighs how often players encounter a gap, its cost when it occurs, and what it blocks later. Each item below specifies the increment to ship and its acceptance checks.

## State of the game

- **Campaign and exploration.** New Journey has two callings and a full route from the inn alarm through four relay outcomes. The market, Hush, Thornrest and Court all have physical interactions and recovery routes. The valley supports streamed terrain, refuges, night patrols, gear, dispatches, ruin trials and mines. The Court still grants important information at resolution, the second region's dispatch has little effect on its destination, and the inn report has limited follow-through on missing market groups. [Campaign build](BUILD_STATUS.md) · [Quest catalogue](content/QUESTS.md)
- **Interaction and presentation.** Current bindings, guides, scalable text, compact-menu tests and save recovery address much of the previous review. Keyboard-only combat, keyboard access to optional target prompts and recovering a missed opening lesson remain practical gaps. Scripted keyboard and emulated controller evidence can verify reachability. Uncoached newcomer pacing and physical controller coverage still need firsthand player sessions. [Controls](README.md#controls) · [Previous verification](DEVELOPMENT_PLAN.md)
- **Arcade.** The current build has Crossfire, evolution, pairing bonuses, rerolls, a daily trial, recorded loadouts, history, Crown phases and overtime bounties. It now needs credible incentives on longer runs and durable settlement when two copies of the game use one profile. [Arcade guide](README.md#play-arcade-on-mac)
- **Engineering and release.** Recent Mac work addressed terrain installation, atlas pan, Hush returns and the first-Goose draw. Large checkpoint writes remain a measured bottleneck. Overtime timing hovers near the threshold in occasional continuous captures. Local approval of a native budget and clean package should be reproducible from the launcher and its logs. [Native profiles](PERFORMANCE.md)

## Ranked plan

### 1. Make campaign combat playable with the keyboard alone

Add rebindable keyboard inputs for quick attack and held guard, using unused defaults in keyboard mode. Keep the existing mouse and controller inputs active and use the router's current intent and hold rules to reconcile simultaneous sources. Make settings, reset and input hints use the same binding source. Check key overlap with lantern, movement, menu navigation, controller emulation and existing saved remaps. Test mixed releases with one source still held, focus loss and reconnect, and a keyboard-only attack and guard through the normal player input path. Run `test`, `settings-test`, `scene-test` and `combat-hud-test` on Mac.

### 2. Reduce long-history checkpoint hitches

Reuse compatibility validation for a bounded set of recent immutable checkpoint bytes already verified by the current store. Compare the current file content digest before reuse. Unseen or changed records take the existing read, checksum and validation path. Keep filename ordering, same-revision candidates, legacy copies, newer-data protection, staging verification and atomic publish. Exercise unseen siblings, same-length corruption, delete and regenerate, rejection and retry, and independent stores. Run `campaign-save-test` and the load/recovery routes. Repeat the matched Mac long-checkpoint controls and writes with 10,000 extra explored cells and report both save time and rendered intervals.

### 3. Make optional interactions visible in the field

Show a named, binding-aware action when the player aims at a valid optional interaction on the surface, including settlements, supplies and optional sites. Use the existing focused target and action selection. Preserve objective priority, existing controller help and the map's discovery rules. Test invalid or sleeping targets, losing focus, a nearby main objective, custom Interact keys and compact large text. Run `scene-test`, `continuous-district-test` and `valley-expansion-test` where the paths apply.

### 4. Let the player read the Pale Court before committing

Use the existing main and service approaches to expose two readable accounts of the Court machinery. The information should explain why a player might choose the main controls or the fallback before resolving Varek's scene. Keep a safe choice and the unaided seal available if a player arrives without evidence. Carry the actual choice into the report and use existing committed Court facts for old saves. Test main-first, service-first, missed evidence, retreat, an interrupted save and reload of a committed decision. Run `court-breach-test`, `court-breach-interaction-test`, `road-story-test` and `dawnfire-endings-test`.

### 5. Give Millfield a useful consequence for its dispatch

Build on Kilnward's firebrick order. Let the fort and resident both explain what the mill needs. Once the existing dispatch is delivered, acknowledge the repair and give travellers a usable hearth or equivalent local preparation service. Derive availability from the committed delivery so an older completed dispatch also works. Keep completion rewards one-time and release the service only after the outcome is committed. Check arrival before accepting the dispatch, repeated use, rollback, streaming away and return, and reload. Run `valley-expansion-test` and the relevant save or settlement suite.

### 6. Let players recover missed opening guidance

Add a short, binding-aware way to reread the yard combat lessons from the campaign's in-game menus. Retain the timed field prompts and make the reference reachable before and after the fight. Explain resource recovery and the difference between practising and travelling without adding a mandatory gate or durable progress field. Verify Fighter and Mage, custom bindings, paused clock, return focus and text wrapping at the largest size. Use the chapter times from the routed replay as pacing evidence and leave room for future newcomer observations. Run `scene-test` and `road-story-test`.

### 7. Follow through on the missing market groups

Give the completed Dawnfire journey a bounded return visit to Halia or the market with a readable accounting of the groups the player actually sheltered or left behind. Use the committed ending and Hush watch state to explain the remaining route or surface recovery work. Make the visit playable after the inn report and preserve the sealed crossing, survivors, and existing quest result. Give the player a concrete place and character to revisit. Check different escort counts, repeat visits, all four endings, a missing optional actor and older completed saves. Run `festival-test`, `hush-rescue-test`, `finale-interaction-test` and `dawnfire-endings-test`.

### 8. Keep Arcade bounty promises after later Crowns

Treat the overtime payout as one bonus per run. A later Crown may open another attempt when the previous chance expired and earned zero tickets. Display the current terms when the player takes a cache, and keep an earned result through later cash-out, defeat or pause. Verify two Crown caches in a seeded run and rule-level cases for success, expiry, retry, repeated activation and settlement. Run `arcade-test`, `arcade-encounters-test`, `arcade-replay-test` and `arcade-pacing-test`.

### 9. Protect Arcade settlement from concurrent profile writes

Serialize the last comparison and replace operation between current game instances. Scope ownership to the profile path and hold it across the read, compare and publication boundary. Preserve the verified staging file, damaged-data archive, newer-format refusal and retry flow. Handle a busy writer and stale ownership safely. Verify a writer paused inside publication against a second instance, repeated retries, a failed rename, damage recovery and monotonic tickets. Run `arcade-replay-test` and `arcade-test` against private profiles.

### 10. Make the Mac verification gate repeatable

Add a launcher-friendly way to check saved native profile logs against the existing budgets, including exact Crown/overtime p95, atlas p99/max and warm Hush time, world counts and RSS. Require expected windows and record sample counts and omissions. Cover borderline misses, incomplete records and graphical attempts that never reached the measured windows. Run the full headless catalog and a native gameplay panel. Export a local Mac package and verify its local signature and isolated launch. Distinguish an investigation-budget miss from a failed gameplay check in the record. Keep the existing Mac test and Android device workflow separate.

## Integration order and acceptance

The input and optional interaction work shares the campaign UI and lands under one owner. The Court, Millfield and market follow-through share campaign progression and land under another owner. Arcade bounty and profile work land under one owner so settlement tests can cover both. Checkpoint validation and the release gate can proceed in parallel. Renew the playable test builds after integration, then review from first-use, systems and accessibility perspectives. Treat regressions in older checkpoints, modal control, one-time rewards and route exits as blockers. Record actual verification and limits below when the implementation is complete.

## Implementation record

| Priority | Shipped change | Commits |
| --- | --- | --- |
| 1 | Rebindable quick attack and held guard, with `X` and `Tab` as the defaults | `8daf882` |
| 2 | Reuse verification for unchanged checkpoint candidates in the same store | `3d3f890`, `18814fe` |
| 3 | Named, binding-aware action prompts with room for Pause and the main objective on compact screens | `fac2bc7`, `7157da0`, `a95b8a5` |
| 4 | Readable Court evidence before the breach and a safe route without evidence | `aaec5be`, `b103363` |
| 5 | Firebrick delivery opens Millfield's hearth for repeat healing | `c29020a` |
| 6 | Yard lessons available from Pause with both current control layouts | `6b93298`, `2e6d0c7`, `a95b8a5` |
| 7 | Halia and the refuge board account for the missing market groups, with a persistent Journal lead | `9907c97`, `4edc01b` |
| 8 | Later Crown caches can offer a fresh bounty attempt, with one earned bonus per run | `b2261a4` |
| 9 | Profile publication coordinated between current Mac instances, with a visible save error and retry | `c9ac7d2`, `40ea39d` |
| 10 | Repeatable Mac performance budgets with checks for complete and consistent Hush samples | `a3c7d8b`, `6bfd170`, `d32f244` |

## Native Mac verification

The final gameplay candidate `a95b8a5` was captured on an Apple M1 in Compatibility mode at 1280 × 720, with a 60 FPS cap and VSync. Earlier integrated candidates `9907c97` and `2e6d0c7` both passed the native gate. The final candidate passed the Atlas and Hush transfer budgets. The table records the latest measurements and shows where performance still varies. See [the launcher workflow](PERFORMANCE.md) for reproduction.

| Measurement | Observed | Budget |
| --- | ---: | ---: |
| Atlas pan p99 / maximum | 39.34 / 51.55 ms | 50 / 100 ms |
| Atlas zoom p99 | 21.13 ms | 50 ms |
| Hush warm entry / return, slowest of ten each | 240.38 / 1,102.03 ms | 600 / 2,500 ms |
| Hush settled / peak staged worlds | 1 / 2 | 1 / 2 |
| Hush peak sampled process RSS | 291.5 MiB from 22 samples | 256 MiB |
| Crown p95 / maximum | 64.89 / 119.34 ms | 25 / 100 ms |
| Overtime p95 / maximum | 92.56 / 123.86 ms | 25 / 100 ms |

The final Arcade build missed its budgets during an export and again after the export finished. The earlier passing `2e6d0c7` build reached 17.95 ms Crown and 18.05 ms overtime p95 on its first capture. The same build measured 64.63 and 87.91 ms p95 on the later control run. The two builds share the same Arcade runtime and benchmark code. This leaves consistent Arcade timing unverified on this Mac.

Hush exceeded the RSS investigation threshold only at the first entry. It sampled 332.2 MiB on the first final-candidate capture and 291.5 MiB on the serial repeat. Warm transfers stayed within the time and world residency budgets, with a highest warm RSS sample of 233.7 and 233.4 MiB respectively. The gate includes the cold sample, so both captures report a memory miss.

Across three matched runs per revision with 10,000 extra explored cells, median checkpoint write time fell from 51.42 to 30.50 ms and the median write frame fell from 68.03 to 48.32 ms. All 18 sampled long-history write frames still exceeded 33.33 ms. The same test with the short history moved from 13.60 to 8.19 ms per write. [Checkpoint methodology and measurements](PERFORMANCE.md)

The local Mac package came from a clean tracked checkout of `a95b8a5`. Its Apple Silicon executable opened the native title. The application's exported game data reached a new Fighter checkpoint with simulated menu input and returned to the title. The local signature verified and the binary contains Apple Silicon and Intel slices. Intel execution, distribution notarization, Android and physical-controller testing were outside this pass.

## Playable review

Three independent reviewer lenses ran three passes against the integrated game. They used injected input and isolated profiles, with older real checkpoints for compatibility checks. The reviews led to the market Journal entry, the Arcade error placement, the two-layout Yard reference, stricter Hush memory and world counts, and compact layout fixes for field prompts and the gold guide. At 960 × 540 with 140% text, reviewers reached the Yard reference, the Arcade retry sequence and the market roll call. A native fresh start defeated the raider with the remapped quick attack. An independent replay confirmed that the timed Yard lesson waits when the ledger prompt and alarm notice crowd the gold objective, and then resumes. An earlier sealed journey could read the roll call at the refuge board and keep the original survivor and crossing records. A first session with an uncoached newcomer remains open.

Save tests covered a changed or damaged checkpoint, rejected staging followed by retry, and older readable copies. A separate Mac process held the Arcade profile lock, blocked settlement and left the retry and full error visible. Finishing the retry credited the run once. A second process fixture exited while holding the lock and verified recovery. A seeded long run reached its second Crown at 10:19 and banked exactly one bounty award.

All 62 headless Mac suites were covered across the integrated catalog and targeted reruns. The structural map sweep passed 299,278 checks across 2,048 seeds and two safe fallbacks. Its first integrated run hit the launcher timeout while several long replays were running. All four Hush seed and calling combinations passed 511 checks across isolated runs after the combined run also hit its timeout. The native Hush benchmark separately passed its route checks and produced 22 valid transfer samples.

Both reference routes passed 466 checks. The four endings passed 803 checks across separate runs after the Restore replay exposed an intermittent stall in its simulated steering. At the observed west-bank failure pose, diagonal movement caught on a stone corner and cardinal input escaped. The replay now follows the live bridge waypoint with cardinal input along the deck and verifies arrival on the far bank. [Footbridge replay](tests/road_story_suite.gd) · `dd35008`

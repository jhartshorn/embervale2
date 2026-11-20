# Castle buildings and procedural forts

Status: **Mac playtest prototype in 0.1.12**. Two standalone watchtowers and one fixed-location fort are playable in the demo, with enterable ground-floor spaces and connected roads. The prototype fort now has a 42 × 42 m perimeter and seeded roof variation, but regional procedural fort placement and quest binding remain future work. Measurements below include provisional targets for the full system.

## Aim

Use Kenney's Castle Kit alongside the existing Kenney town buildings to create a family of military and historic places: a small watchtower beside a road, a fortified gatehouse or guard post in a town, and larger walled forts that feel like military settlements. A fort should have a purpose, a recognisable entrance, places for its occupants to work and live, and roads that connect it to the rest of the world. Some can later become quest locations, but the generator must also produce useful places without a quest.

Buildings remain oriented so that their entrances are visible from the fixed overhead camera. Stonework, roofs and props should be chosen to complement the existing medieval village rather than introduce a separate cartoon style.

## Small-building study

The earlier visual study compares a roofed watchtower, an open-topped watchtower and a small gatehouse with a recreation of the existing inn, all with the same character scale. The towers are 3.5 m wide and approximately 10.5 m and 8.1 m tall; the gatehouse is 10.5 m wide and approximately 4.6 m tall. Those study images are visual-only assemblies. The separate playable prototype has open ground-floor tower entrances, collision and roof hiding; tower upper levels remain decorative.

The [Kenney Castle Kit](https://kenney.nl/assets/castle-kit) is distributed under CC0; the study used the creator’s [OpenGameArt mirror](https://opengameart.org/content/castle-kit). Record the supplied licence and provenance with any assets imported into the game.

## Scale and presentation

- The current Knight is approximately 1.73 m tall and the player's collision capsule is approximately 0.66 m wide. The town kit uses a uniform 3× parent scale; its inn opening is approximately 1.2 m wide and 2.25 m high. The initial Castle Kit mock-up uses a consistent 3.5× parent scale: its door measures approximately 1.26 m wide by 2.12 m high at the peak. The arch narrows towards the top, so nominal dimensions do not prove capsule clearance. The small mock-up gatehouse is not a wagon gate; it needs a larger opening for that role. This is a visual starting point; test actual entrances and collisions in play. Keep openings comfortable for the capsule and visibly plausible for the character.
- Provisional fort gate clearance is at least 4 m wide and 3 m high for a wagon. Confirm this against the wagon's complete swept volume, including turns, rather than only its centre point. Foot-only doors can be smaller; accessibility must remain clear.
- The game camera looks from the south. Prefer a visible south-facing gate and south-facing building entrances. Taller structures and perimeter walls can obscure the player: test actual overhead sightlines, hide or fade only obstructing roof or wall groups, and retain collision. Never reveal concealed quest content merely because geometry is hidden.
- Use local ground pads and approach transitions initially; do not force forts across rivers, steep slopes, existing settlements or required paths. Choose placement from suitable terrain and reserve enough room outside walls for a gate approach and road junction.

## A fort as a settlement

Treat a fort as a settlement site with a military layout, rather than one monolithic building. A first inhabited template could contain a gatehouse, connected perimeter walls with corner towers, a central yard, barracks, stores and a command building. The yard and internal streets should leave room to turn, approach doors and see characters. Some structures may be closed decorative buildings until interiors are deliberately authored; at least one accessible building is a desirable first playable fort milestone.

As a first scale study, reserve approximately **75 × 75 m inside the perimeter**, with a further **10–20 m** outside for approaches and clearance. Connect a 4–5 m south gate to a roughly 20 × 20 m central yard with a 6–8 m main route; arrange barracks, a stable, armoury or store, command building and tower around it. These are provisional layout targets, not measured asset dimensions. Test the actual gates and wagon turns before settling them. Treat wall walks and towers as visual until stairs, guardrails, collision and camera visibility make them safely usable.

Vary the footprint, wall lengths, tower selection, internal arrangement and dressing within validated templates. Select the fort's role first—such as a road garrison, border station or abandoned outpost—then choose compatible pieces. A ruin is a distinct site state with designed traversable gaps and hazards, not just a random deletion of walls. Occupancy, allegiance and access should be separate persistent state, so the same site can change through play.

## Seeded generation and road connections

1. Generate or select strategic site candidates from a regional plan: roads, crossings, settlements and terrain guide placement. Give every site a stable ID independent of its display name and of the order in which the player visits it.
2. Select a validated template and dimensions using an independent, versioned seed stream for that site. Reserve the full wall footprint, gate approach, internal circulation and terrain clearance before adding decoration. Use bounded attempts and a deterministic fallback or omit optional sites with an explicit reason.
3. Add the fort as a node in the regional road graph. Route roads to its gate approach, respecting terrain, rivers, settlements and existing reservations. A gate is the only legal road connection through an intact wall. Use explicit foot and wagon permissions; closed gates may change permissions without changing the site's identity.
4. Place connected interior roads or yard surfaces from the gate to each required destination. Reserve paths and turning space before buildings, foliage or clutter. Validate both the abstract graph and physical collision using the player capsule and wagon.
5. Store the chosen layout, stable feature IDs, generator/catalog versions and persistent changes in the saved world. Current demo saves may be invalidated. For future supported full-game saves, loading a journey must not silently regenerate its settlements or move an in-flight wagon. Chunk streaming, when introduced, should materialise the same saved site from any direction and keep collision ahead of the player.

The current MVP has a resident district, fixed building reservations and a small route graph; it does not yet have arbitrary world-wide site generation or chunk streaming. The regional graph and fort generator are new work, not capabilities of the current demo.

## Quest-ready locations

Give the fort, gate, courtyard, buildings, doors, NPC roles and relevant containers stable identifiers and tags such as `guard_post`, `barracks`, `commander` and `secure_store`. Authored quests can request capabilities and bind to an appropriate reachable instance, rather than relying on a coordinate or a randomly chosen decorative building. Persist the binding once chosen.

Quest placement must validate access under the current gate, hostility and story state. Provide an alternate valid location or route where the design requires one; never put a required clue in an unimplemented interior, a permanently locked room or a destroyed feature. Optional quest markers should derive from discovered information and the selected quest. These bindings are future functionality, not a claim that procedural fort quests already exist.

## Development and verification

1. Review the small-building mock-up against the actual character and town kit, then select a consistent module scale and a restrained palette.
2. Make one hand-assembled playable fort: an intact perimeter, visible south gate, interior yard, useful buildings, roof/occlusion behaviour and a road connection. Walk it with both callings and inspect from the real game camera.
3. Extract data-driven modules, footprints, sockets and collision/visibility groups. Validate a few fixed fort templates before introducing seeded variation.
4. Connect forts to the regional site and road graph, validate connectivity and deterministic save/load, and only then test optional seeded placement over many seeds. Add inhabited and ruined variations after the intact template works.
5. Add stable quest capabilities and persistence when the journal and quest systems support them. Test required and optional targets, gate changes, destroyed structures, no compatible fort, and loading while inside or near a gate.
6. Run simulation and actual-scene tests on Mac, export Android and test on the emulator. Profile draw calls, memory, loading, text and camera readability, controls and sustained performance on the Retroid Pocket 5 and AYN Thor. Reuse shared meshes and materials; do not assume emulator performance represents either handheld.

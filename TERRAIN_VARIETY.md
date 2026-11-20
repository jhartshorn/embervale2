# Terrain variety: investigation and prototype plan

## Direction

Introduce meadows, small woodland clumps, dense forest and occasional swamp as gradual changes within one world, rather than sharply bounded tiles. Use the established low-poly medieval art style and preserve clear views of routes, settlements and important landmarks. This document is a plan; the terrain systems below are not implemented yet.

The demo currently has flat grass on each riverbank, seeded but broadly scattered trees, and spatially batched grass. Existing nature assets include leafy and bare trees, bushes, rocks and grass. The river, roads, settlement yards, buildings, castles and quest sites already have placement reservations that can inform a shared protection system.

## Generation and appearance

- Build a continuous biome field in world coordinates from the world seed and stable cell identifiers. Broad woodland areas should contain smaller clumps, varied edges and clearings; dense forest should have a more enclosed core. Rare wet areas can use muddy ground, reeds, bare trees and shallow pools. Choose any additional assets to match the existing pack and verify their licences.
- Blend ground colour and detail gradually with continuous biome weights; vary foliage density and species over the same transition. Avoid perfectly circular patches and regularly spaced trees. Keep paths and important sightlines readable.
- Use multiple deterministic scales of variation so local detail is stable independent of generation order. Plan explicit generator versioning and stable chunk boundaries before extending this to a streamed world. Current demo saves may be invalidated; design version handling for future full-game saves.
- Keep swamp water, mud and ground surfaces separated vertically to avoid the z-fighting already encountered elsewhere. Test the visual approach rather than assuming transparent water is affordable on target hardware.

## Movement, visibility and protected space

Create protection masks from actual road corridors and verges, active wagon routes, crossings, the river and banks, every settlement house and yard, fort and castle approaches, and important quest and interaction positions. Allow room for the full canopy or prop footprint, not just its centre. Keep settlement and river corridors flat until a separate terrain-height design addresses them.

The current tree batches are visual only: they do not block player or enemy movement. Start the prototype with passable trees and shallow, non-hazardous swamp, with natural clearings and visual passages. If solid trunks, deeper water or other hazards are introduced, design them as gameplay changes: test player-capsule and enemy navigation, route connectivity, quest access, wagon clearance, collision boundaries, and safe loading of new saves whose positions may fall inside obstacles.

Dense overhead canopies can obscure the player. Prototype a way to reveal the character under nearby trees, such as independently addressable local canopy batches or per-instance shader data, and compare its appearance and cost with keeping the canopy sparse around paths. Existing building fade cannot simply fade individual trees inside a whole-world batch.

## Performance and testing

Batch foliage spatially by asset and cell, following the existing grass batching approach, with sensible density caps and distance culling. Avoid a separate node or collider for every decorative plant, excessive transparency and expensive shadows. Tree batches currently span the world, and navigation currently bakes the whole demo area, so both need review before scaling up.

On the Mac, inspect a small representative woodland edge, dense forest and swamp, and measure frame times at the intended camera zoom. Verify repeatability for the same seed, variation across seeds, generation-order and cell-boundary consistency, placement clearances, crossings and quest access. Check new-world save loading and traversal before making scenery solid. Profile the worst foliage views and canopy visibility. Android performance and visual testing should occur only when explicitly requested, on the available target hardware; Mac results do not establish handheld performance.

## Recommended sequence

1. Prototype one small woodland, a forest edge and a wetland in safe demo locations, using existing assets where suitable. Compare the look and player visibility on the Mac.
2. Add a seeded biome field and shared exclusion masks, then verify deterministic placement, transitions and travel routes over several seeds.
3. Introduce any solid vegetation or swamp mechanics separately, with collision, navigation and save-compatibility tests.
4. Design chunk streaming, persistent changes and generator-version handling before applying these systems to the full-scale world. Profile on Android when requested.

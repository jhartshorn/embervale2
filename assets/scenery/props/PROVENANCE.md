# Medieval wagon and props

All models in this folder are by Quaternius and released under CC0 1.0. A copy of CC0 is in `CC0-1.0.txt`.

- `Prop_Wagon.gltf` and its associated buffer and `T_WoodTrim_*` textures are from [Medieval Village MegaKit, free Standard tier](https://quaternius.itch.io/medieval-village-megakit). The creator's own download returned HTTP 429 during acquisition; these files were obtained from the [public FreeModels mirror](https://github.com/agentkaerf/FreeModels/tree/db3df04d1e4714298a09510b26fb6de6645138a2) at commit `db3df04d1e4714298a09510b26fb6de6645138a2`.
- `Barrel.gltf`, `Crate_Wooden.gltf` and their associated buffers and `T_Trim_*` textures are from [Fantasy Props MegaKit, free Standard tier](https://quaternius.itch.io/fantasy-props-megakit), acquired from the same mirror and revision.
- `Grain_Bag.glb` is the [Bag model on Poly Pizza](https://poly.pizza/m/VRfAODZ0Xk), identified there as by Quaternius and CC0.

The wagon, barrel and crate glTF and buffer files match the creator's Standard archives byte for byte. The SHA-256 hashes are `e60dea67c10f30dccccfbff92a7933f5ea5cfe99be0e2a0fa5118cceabeec5c4` for Medieval Village and `8b6f7e806d222e585478f0e1bdc6b271bbc7bc6f84dd6af8ca703a7c64f0cb1e` for Fantasy Props.

All nine 512 × 512 prop textures were compared to the corresponding upstream `glTF/` texture resized with macOS `sips -Z 512`. The PNG bytes differ and the mean absolute error of decoded RGBA channels ranges from 0.053 to 0.179 on an 8-bit scale. The bag is sourced separately from Poly Pizza.

## Wayfarer's Rest and Glasswell

- `Bench.gltf`, `Table_Large.gltf`, `Mug.gltf` and their matching buffers come from the [Fantasy Props MegaKit](https://quaternius.com/packs/fantasypropsmegakit) by Quaternius. They reuse the existing furniture and metal textures. At Wayfarer’s Rest the benches and tables are scaled to 47 cm seats and a 73 cm tabletop. The tankards are 18 cm high.
- `Environment_PalmTree_1.gltf` is from the [Pirate Kit](https://quaternius.com/packs/piratekit.html) by Quaternius. Godot extracts its embedded palette on import. Two sizes frame Glasswell’s pool.

Both packs are CC0 1.0. The unmodified glTF files were downloaded from the [same pinned FreeModels mirror](https://github.com/agentkaerf/FreeModels/tree/db3df04d1e4714298a09510b26fb6de6645138a2) under `Fantasy Props MegaKit[Standard]/Exports/glTF` and `Pirate Kit - Nov 2023/glTF`.

## Fane archive and Tidewatch

- The archive uses `Bookcase_2` and `BookStand`. The coils on the quay use `Rope_2`. These are unmodified glTF models and matching buffers from Quaternius’s [Fantasy Props MegaKit](https://quaternius.com/packs/fantasypropsmegakit.html), using existing trim textures.
- The mooring anchor (`Prop_Anchor`) and wrecked piers (`Environment_Dock_Broken`) come from Quaternius’s [Pirate Kit](https://quaternius.com/packs/piratekit.html). Godot extracts the embedded palette of each glTF on import.

Both kits are CC0 1.0. We verified the source files against Git blobs in the [same pinned FreeModels mirror](https://github.com/agentkaerf/FreeModels/tree/db3df04d1e4714298a09510b26fb6de6645138a2).

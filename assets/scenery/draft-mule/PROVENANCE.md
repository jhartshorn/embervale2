# Draft mule

Quaternius created the Donkey model and animations for the [Ultimate Animated Animal Pack](https://quaternius.com/packs/ultimateanimatedanimals.html) and released them under [CC0 1.0](CC0-1.0.txt). The pack's original Google Drive upload reported a download limit. The source used here came from the creator's [Donkey listing on Poly Pizza](https://poly.pizza/m/qmX6nhnvp7).

The source GLB SHA-256 is `b3a529f300a3d2e62db7ac02f45df42327af9740146f0b27c5cae7b5d234f1d2`. `Donkey.glb` retains the original geometry, rig, weights, and `Idle` and `Walk` animation payloads. The eight source materials share roughness and metallic values, so their base colours are stored in an embedded 8 × 1 palette on one skinned surface. The unused clips and duplicate animation payloads were removed and the GLB buffer was repacked. The resulting file is 326,468 bytes and its SHA-256 is `7a9b943e93c6fbc0f8f15d53dabfe09fd417cef023657be91a44f5226141cab4`.

The harness in `src/world/draft_mule.gd` is original to Embervale 2.

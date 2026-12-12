# Arcade champion models

The Crowned Goose and Goose Champion share the original goose mesh and skeleton by Plewr, published under CC0 1.0 as [3D Goose](https://plewr.itch.io/goose). These adaptations retain the original rig and add new royal clothing, armor and ornaments. The original `gooseRigged.blend` SHA-256 is `047fafbd6c6ba3f5e469ed93f6f687a570009ebeef9302fa26e3bdeb13556fb2`.

The Pot Champion adapts the original [Cauldron](https://poly.pizza/m/QaWJOPa6Gt) by Quaternius, published under CC0 1.0. This version adds modeled discharge nozzles, brass fittings, tripod legs and violet embers. The original `Cauldron.glb` SHA-256 is `3166371d72e4a35ca8dcb004f7eb858bf31f855657e75c1fcf425628fc65caf2`.

The adapted GLBs use one mesh with three material surfaces apiece. Their standing heights are 2.18 m for the Goose Champion, 1.86 m for the Pot Champion and 3.36 m for the Crowned Goose. The game supplies their attack and movement poses.

## Regional Crowns

The Gooseberry Queen uses the Crowned Goose rig with independently animated berry clasps and layered flight feathers. The Grand Soupremacy uses the Pot Champion at 1.85 times its normal scale, with a rotating garnish, a spoon and an animated cream swirl. The Necromancer General uses the [Burial Guardian's CC0 Quaternius skeleton](../campaign/PROVENANCE.md) with its texture atlas, recoloured robes and a ring of orbiting skulls. Its casting animation follows the summoning timer.

Embervale supplies the [additional geometry and movement](../../../src/arcade/crown_regalia.gd) and the [procedural soup texture](../../../src/arcade/bisque.gdshader).

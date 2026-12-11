# Second trial

Can the same brush, assembly step and viewer handle a biped and two very different quadrupeds? Use the goblin and wolf from data/core/monsters/core_monsters.json and the young red dragon from data/core/monsters/srd_monsters.json. Copy only IDs, sizes and scores to keep this project standalone. Hand-author visual traits in JSON. Treat the dragon as a quadruped with membranes, horns and a raised neck. No ID-based presets. This tests the cost of extending anatomy and the quality of the result. It does not test automatic interpretation of existing look or equipment fields.

Inspect front, reverse and steep views. At small scale check if the pose, contour and colour carry identity once the eyes and markings disappear. For close inspection check how ears meet the skull, how the feet land, whether the wing panels join and whether the fur breaks up the body outline.

## Result

Compare [before](before.png) and [after](trial.png) at the same angle. The surface pass uses object-space procedural paint with distance filtering. UV.y selects the finish per part, which differs from the combat shader contract.

The [lineup](trial.png) and [reverse](trial-rear.png) show three distinct shapes. All six render in the same Godot 4.7 GL Compatibility viewer. The [steep view](board.png) approximates 77–109 pixel bases in a 1500 × 840 window. It is a scale check on an empty surface. On a busy board the goblin's head and cape will have to carry most of the detail.

| Close-up | Vertices including base | What still shows |
| --- | ---: | --- |
| [Goblin](detail-4.png) | 26,581 | The beckoning pose and swept cloak read from the front. The face is hard to see from above. |
| [Wolf](detail-5.png) | 37,469 | Short fur strokes and finer tufts soften the outline. The neck still has distinct layers. |
| [Young red dragon](detail-6.png) | 53,571 | Continuous leg profiles and shaded scales unify the body. The finer scales are painted and repeat up close. |

The base uses fewer samples per stone and grass blade. These meshes fit under 60,000 vertices each, but bypass MeshForge's recipe and part limits. No combat performance or compatibility claim. Hold catalog expansion until the shared face and surface treatment hold up under close inspection and another set of records works without editing the generator.

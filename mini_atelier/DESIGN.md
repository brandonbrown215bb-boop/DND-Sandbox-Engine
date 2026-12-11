# Miniature atelier

## What exists

The live 3D path already takes monster dictionaries from the grid. Core statblocks live in data/core/monsters/*.json. I found literal example stats in tests/stat_sculpt_checks.gd and fixed ID-to-cell assignments in HexArt.TOKEN_CELLS for the older JPG atlas. The latter picks pictures, not stats. CombatBoard3D uses StatSculpt.compile → MeshForge.build → ArrayMesh with paint and outline shaders. MiniCatalog's GLB and texture path is for party sculpts. StatSculpt already supports inline looks and recipe overrides. The weak spot is the coarse default anatomy. For example its arachnid starts with two body ellipsoids and six-sided leg sweeps. MeshForge caps a recipe at 80 parts and 60k vertices.

## Experiment

Trade breadth for depth. Build one articulated arthropod family with common landmarks. Fit overlapping shells, joints, face, feet and ornaments to those landmarks. Grow optional appendages along curved paths. Use a single indexed mesh per miniature, including a scenic base. This bypasses the part budget for evaluation. Keep Godot 4.7, GL Compatibility, Y up, GDScript and JSON. A nested project behind .gdignore keeps imports and autoloads separate.

The JSON object key is the lookup ID. Only the label and picker use identity. The builder gets size, ability_scores and optional look, following ADR-0035. STR affects mass, DEX affects stance, size scales the figure. Look selects proportions, leg count, forelimbs, tail, wing span, crest and paint. Explicit variation seeds control small irregularities and basing. Same fields under a new key give the same mesh. Missing look means a plain stat-shaped crawler. Stats are invented art inputs, never combat definitions.

## What should sell it

Judge the silhouette at board distance first. Up close look for tapered and fluted chitin, nested edges with dark seams, segmented limbs, small asymmetric pose changes, focal eyes, ivory tips and painted markings. Put shadow washes and highlights into the surface itself, then use a warm shadow-casting key and fine pigment grain. Use the tabletop palette with mixed tints and shades. Check from behind as well as the hero angle.

Assumptions: a display turntable is enough to judge static geometry. No animation, combat visibility, persistence, asset export or board performance claims. New records recombine this anatomy vocabulary. A genuinely different skeleton would need further work. The viewer owns its shader and display scale. Before integration measure triangle cost and restore the board's hex scale, vertex channels, faction and damage treatment.

[Second trial](TRIAL.md) adds a shared skull and two frames. Only the initial arthropod stats are invented. Later records use copied game scores with custom looks.

# Style: a game on a table under a lamp

Status: governed by [ADR-0035](../decisions/0035-code-generated-tabletop-art.md) · 2026-12-05. Every spike and art phase gets checked against this page.

The whole game is one physical object: a wooden table with a hand-drawn map and painted pewter miniatures, lit by one lamp. Nothing is a picture from a generator. Everything is drawn or built by code from game data.

## The one rule
**The world map is paper. Battle rooms are terrain tiles. Things are minis.**
- The world map, its labels and its routes are ink and watercolour on a paper sheet.
- A battle room is a set of painted terrain tiles laid out on the table: raised hex tiles, wall pieces, lava and water tiles. They are physical pieces, so they follow the same palette, ink edge and lamp as the minis. Tile colour comes from the same terrain washes as the map.
- Anything that can move, be picked up, or stuck in place is a 3D miniature: party, monsters, banners, pins, chests, doors.
- Walls must never hide a piece or a cell you can act on. Keep them low, or cut them away near the camera.
- Everything sits on the same table, under the same lamp, at every scale. Going from the map to a fight is the camera leaning in and the tiles going down. It is never a cut to a different art style.

## Palette
One file of pigments, used by the map, the board and the minis. Don't invent colours inside a feature.

| Name | Use | RGB (0–1) |
|---|---|---|
| paper | map sheet, labels' halo | 0.91, 0.85, 0.71 |
| ink | all linework, outlines on minis | 0.17, 0.10, 0.06 |
| pencil | rumours, unconfirmed info | 0.36, 0.36, 0.40 |
| walnut | the table | 0.24, 0.15, 0.09 |
| pewter | unpainted metal, chipped paint | 0.55, 0.57, 0.60 |
| brass | pins, rims, finials | 0.80, 0.60, 0.26 |
| wax | rumour seals | 0.62, 0.10, 0.08 |
| party | party bases, banner | 0.16, 0.50, 0.50 |
| foe | enemy bases | 0.62, 0.14, 0.12 |
| lamp | the one warm light | 1.00, 0.72, 0.42 |
| night | ambient at night | 0.22, 0.23, 0.33 |

Terrain washes (the same green on the map forest and the forest tiles in combat):

| plains | forest | mountain | water | town | dungeon | swamp | desert |
|---|---|---|---|---|---|---|---|
| 0.86, 0.86, 0.60 | 0.52, 0.68, 0.44 | 0.70, 0.62, 0.55 | 0.55, 0.72, 0.82 | 0.92, 0.76, 0.56 | 0.62, 0.50, 0.50 | 0.58, 0.66, 0.52 | 0.98, 0.84, 0.56 |

Hero minis (party pieces) add skin, scale, hair and cloth pigments. A species' inline `look` in its race file lists which ones it uses; the ability-score seed picks one, so a renamed species copy looks identical.

| Group | Pigments |
|---|---|
| skin | skin_fair, skin_rose, skin_tan, skin_umber, skin_deep, orc_grey, orc_green, tiefling_red, tiefling_violet, stone_grey |
| scale | scale_brass, scale_copper, red_scale, scale_blue, scale_green, scale_silver |
| hair | hair_black, hair_brown, hair_auburn, hair_blond, hair_grey, hair_white |
| face | eye (whites), horn |
| cloth | cloth, robe, cloth_madder, cloth_ochre, cloth_moss, cloth_slate |

Values live in `StatSculpt.PIGMENTS`. Face details carry no ink outline, so a face reads as paint, not linework.

Damage-type glows (fire, cold, necrotic…) are light, not paint. They're the only saturated colours allowed, and they only appear where the rules say something emits light.

## Line
- One ink colour. Line weight scales with zoom: 1.35 px at the default map zoom, thinner for hatching (0.6×), heavier for silhouettes (1.1–1.35×).
- Lines wobble slightly (hand-drawn), never more than about 1 px at default zoom.
- Shadow sides are hatched on the right, away from the lamp's usual side.
- Minis get a faint ink outline so they belong with the paper.

## Type
- One serif family for everything in the world and the HUD: Palatino Linotype, then Book Antiqua, then Georgia. These are system fonts; if we ever ship, swap to one bundled open-licence serif.
- Settlements: upright caps. Places and dungeons: italic. Rumours: pencil, with "?".
- No default Godot UI font on anything the player reads in the world.

## Light
- One warm lamp, plus at most one or two real engine lights. Everything else (torches, spell glow, town hearths) is painted light: a per-tile light grid on the board, a lamp pool on the map.
- Day: soft neutral light, lamp barely visible. Night: cool ambient, the lamp pool is where the party is.
- Darkness is the absence of the lamp, not a black overlay.

## Information
- Art never shows what the party doesn't know. Unknown is blank paper on the map, or bare table where a battle tile would be, not a dimmed version of the real thing.
- Rumours are pencil marks and wax pins, placed only from the game's rumour list.
- Unseen enemies aren't drawn unless the rules give a clue.
- Colour and glow mean something in the rules (faction, damage type, light). Never pick them by position, ID or name.

## Data
- Glyphs, minis and effects come from data fields (terrain, `look`, equipment, spell area). No branches on an ID or name.
- The same hex, monster or spell always draws the same way. Randomness is seeded from stable data (coordinates, stats).

### Hand-sculpted monsters (atelier)
A monster whose `look` holds a `sculpt` dictionary is built by `AtelierSculpt` (`src/art/atelier/`, ported from the `mini_atelier/viewer` spike, which stays as the reference) instead of StatSculpt. `look.sculpt` uses the atelier's own vocabulary (`body` biped/quadruped/crawler, `hide`, `trim`, `surface`, `ears`, `muzzle`, `horns`, `membrane`…; see `mini_atelier/README.md`). Its shape comes from that dictionary, size, STR and DEX only. Opted in so far: goblin, wolf, young red dragon.

- **Vertex contract:** the same as MeshForge's. COLOR is the pigment with alpha 0 (no bare metal). UV is (1, 0): the sculpt bakes its own shading, so there is no extra wash and no glow. UV2.x is ink: 1, or 0 for parts thinner than `AtelierBrush.INK_MIN_RADIUS` (fur locks, grass, fingers, claws), whose outline would break into speckle. UV2.y keeps the atelier finish (fur, scales…) for a later paint pass; `paint.gdshader` ignores it today.
- **Base:** one mesh per size, shared by every atelier figure, drawn as an un-outlined child of the piece. Its wall and top ring are the magenta team sentinel, never shaded, so the faction colour shows from the board camera. Radius 0.43 × the StatSculpt size factor, like StatSculpt bases.
- **Membranes** are laid down twice, once per face, because the board culls back faces.

## Checks for any new art
1. Does it follow "the map is paper, rooms are terrain tiles, things are minis"?
2. Does it use only palette colours, the one ink and the one serif?
3. Is it lit by the lamp, with at most 2–3 engine lights in the scene?
4. Does it hide what the party doesn't know?
5. Would a renamed copy of the data look identical?

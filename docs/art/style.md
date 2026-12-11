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

Monster pigments added for anatomy: `water` and `air` (translucent elemental bodies), `bark` and `leaf` (plants), `beak`, and `rod` (the clear flight stand). Hides using them: `water`, `air`, `bark`, `moss`, `stone`, `fungus`.

## Monster looks
A monster's inline `look` names a body plan, a hide and (for bipeds) a kit. Body plans: `biped`, `construct`, `quadruped`, `dragon`, `arachnid`, `cube`, `flame`, `serpent`, `tree`, `blob`, `blade`, `stalk` (`hero` is for party pieces).

Optional anatomy words describe what a body plan can't guess. Leaving one out keeps the plan's default, so older looks build exactly as before.

| Word | Values | Body plans that read it |
|---|---|---|
| `heads` | 1–7 | quadruped, dragon |
| `legs` | 0–12, even (0 = the plan's own) | quadruped, dragon, arachnid, serpent (any count) |
| `wings` | `none`, `bat`, `feather` | biped, construct, quadruped, dragon, arachnid, serpent, blob |
| `tail` | `none`, `short`, `long`, `stinger` | biped, construct, quadruped, dragon |
| `horns` | `none`, `short`, `long`, `ram`, `single` | biped, construct, quadruped, dragon, serpent |
| `torso` | `none`, `humanoid` (a person's upper body in place of the head) | quadruped, dragon, arachnid, serpent |
| `tentacles` | 0–12 | arachnid, serpent, blob, stalk |
| `eyes` | 0–12 extra eyes on the main mass | arachnid, cube, serpent, blob, stalk |
| `beak`, `shell` | true/false | quadruped, dragon |
| `maw` | true/false: a round toothed mouth | serpent, blob, stalk |
| `cap` | true/false: a mushroom cap | stalk |
| `float` | true/false: a clear flight stand | every plan except tree, stalk, blade and hero (`blade` always floats) |

`StatSculpt.anatomy_problems(look)` lists bad values and words a plan would ignore; the logic suite requires every SRD and core monster to have none. To check a look, render the figure; a passing suite only proves it builds.

### Sculpted builds (spike, not on the board yet)
`SdfForge.build(recipe, pigments)` reads the same recipe as `MeshForge` and sculpts it as one signed-distance field: parts melt into each other (blend radius follows part size), a per-pigment grain is carved into the surface (`fur`, the `scale_*`/`red_scale` hides, `stone_grey`, `bark`, `horn`), and the cavity wash comes from the field itself. Grain fades on thin parts. The faction base is meshed on its own so no triangle mixes the faction colour with paint.

A part with `"carve": true` cuts every part listed before it; parts after it sit on top (a maw's hole, then its teeth). `MeshForge` ignores the flag and draws the part as before. SdfForge meshes carry a grain-free outline direction in `CUSTOM0` (w = 2), which `outline.gdshader` uses so the ink hull doesn't poke through fur and scales.

Measured limits: a large monster takes 6–15 s and 55k–100k vertices at the default voxel (0.012), so these must be baked ahead, not built in a fight. Godot's LOD generator cuts them to ~7k triangles with the forms intact, but carved grain doesn't survive that; at board distance grain belongs in the paint shader. `tests/sdf_forge_checks.gd` covers carve order, smooth-union normals and joins, the separate base, the outline direction and fallback.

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

## Checks for any new art
1. Does it follow "the map is paper, rooms are terrain tiles, things are minis"?
2. Does it use only palette colours, the one ink and the one serif?
3. Is it lit by the lamp, with at most 2–3 engine lights in the scene?
4. Does it hide what the party doesn't know?
5. Would a renamed copy of the data look identical?

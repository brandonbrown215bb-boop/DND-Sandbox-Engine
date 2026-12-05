# ADR-0035: Code-generated tabletop art

Date: 2026-12-05
Status: Accepted direction; implementation partial (overworld table map behind a setting)

## Decision and reason

All game art is drawn or built by code from game data. Diffusion or other
generated images are not used for new art, including textures. The existing
placeholder sheets stay until each consumer that uses them has a replacement.
Generated pictures can't follow renamed or homebrew data, drift in style between
batches and can't show rules state. Code-built art can do all three from the data
the engine already loads.

The whole game uses one style, written down in
[the style guide](../art/style.md): the game is a table under
a lamp. The world map is paper, battle rooms are painted terrain tiles, and
things are minis. Maps, routes and labels are ink and watercolour on a paper
sheet. A battle room is laid out from its data as raised terrain tiles in the
same palette; walls never hide a piece or a cell the player can act on.
Anything that moves, can be picked up or is pinned in place is a 3D miniature. There is one palette, one ink colour, one
serif typeface and one warm lamp. New art is checked against that page's
checklist before it lands.

Art follows [ADR-0018](0018-shared-data-driven-rules-runtime.md). Looks come
from an optional `look` data block plus stable data such as size, stats,
creature type, equipment fields, terrain, spell area and damage type. They never
come from IDs, display names, ability names or map position. A renamed copy of a
monster, spell, item or tile draws exactly like the original. Any randomness is
seeded from stable data, so the same thing always draws the same way.

Art never shows what the party doesn't know. Unexplored land is blank paper,
and an unseen battle cell is bare table, not a dimmed copy of the real thing.
Unseen enemies aren't drawn unless the rules
give a clue. Rumour marks come only from the game's rumour list. Colour and glow
mean something in the rules, such as faction, damage type or light. Lit and dark
areas follow the existing perception and light rules
([ADR-0008](0008-combat-spell-light-markers.md)); art reads that state and never
decides visibility itself.

A new view goes behind a setting until it covers everything the 2D path does.
The 2D path stays the default and stays working until then. The overworld
table map (`Settings.table_map`) is the first view built this way.

## Compatibility and acceptance boundary

There are no rules, save or data-contract changes. `look` is optional: content
without it must still produce a distinct, readable result from its other data.
Where `look` lives (in the content file or a sidecar) is not fixed yet; a
sidecar is allowed at first. Existing 2D views, sprites and placeholder sheets
keep working until their replacements cover the same content.

This ADR does not decide:
- whether the code mesh builder is good enough or fast enough for minis
- whether a 3D combat board works with live combat
- the board's colour scheme

Those decisions belong to the local working plan
(`.artifacts/art-direction/PLAN-stat-sculpt.md`, not tracked) and need their
own spikes. The owner settles them there, and a durable result gets its own ADR.

Any new art that branches on an ID or name, shows hidden information, or
introduces colours, fonts or lights outside the style guide breaks this decision.
Engine light limits stay a concern of the renderer, not the rules. Painted
light that stands in for engine lights must still come from rules light state.

Affected decisions: this applies ADR-0018 to art and adds no exception to it.
ADR-0008 is unchanged; its light markers are the source that lit and dark
art reads from.

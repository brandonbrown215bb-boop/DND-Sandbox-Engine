# Roadmap

This is the only roadmap. If something isn't listed here, it isn't planned.
Other docs describe how things work or what a task needs. They don't pick
the order.

## The goal

Play **The Lost Crown** from character creation to the level-5 finale on one
shared, data-driven D&D 2024 (SRD 5.2.1) rules engine. JSON describes the
rules, and GDScript supplies generic operations and world hooks. No spell,
class, item or monster gets its own code branch
([ADR-0018](docs/decisions/0018-shared-data-driven-rules-runtime.md)).

Crown scope, pinned in [content scope](docs/planning/crown-content-scope.md):
- levels 1–5 and 1–4 shared-keyboard players
- all twelve SRD classes and their SRD subclasses through level 5, plus multiclassing
- nine species, four backgrounds and ten feats
- the 183 level-0–3 SRD spells
- the gear, creatures, events and objects you can actually reach in Crown

Done means the logic suite passes and a normal run works in-game
(see [testing](docs/testing.md)).

## Up next

**CXM-23: weapon properties and masteries.** This unblocks the most content
of any single item: all 38 weapons, plus the creature, Fighting Style and
Monk work that comes later. Mastery is still a hardcoded weapon-ID map in
`src/characters/fighter_rules.gd`, so a renamed weapon gets none. Move
mastery and weapon properties into item data. Spec:
[CXM-23](docs/planning/crown-engine-mapping/assignments.md#cxm-23--source-weapon-properties-and-masteries-weapon).

**Then CXM-10: spell materials, hands and focus.** It unlocks 28 more items
and is the first of the three pieces every spell needs. The focus check is
still a hardcoded item-ID list in `src/characters/inventory.gd`. Spec:
[CXM-10](docs/planning/crown-engine-mapping/assignments.md#cxm-10--exact-materials-hands-and-focus-roles-component).

After that, take the queue below in order. You can skip ahead when a later
item has nothing it's waiting on.

## The queue

Each CXM item's full spec (what it covers, what to reuse, how to check it)
is in [assignments.md](docs/planning/crown-engine-mapping/assignments.md).
What has already shipped, and its limits, is in the
[slice registry](docs/planning/vocabulary-slices.md).

**Done or partly done:** CXM-01 ammo spending/recovery · 02 dungeon rewards
(Ashvale) · 03 starting kits (partial) · 04 backgrounds (partial) · 05 Alert
initiative swap · 06 natural thresholds/whole damage rolls · 07 armor
penalties/base AC · 08 carrying capacity · 09 measured portions/fuel ·
19 riders (Hunter's Mark, Colossus Slayer, Horde Breaker only) · 60 Magic
Initiate only · 66/67 event routing and bounties.

**Not started**, ordered by how much content each step unblocks. "Unlocks"
counts the written Crown pieces (classes, spells, items, creatures, world
pieces) that have nothing left to wait on once that step is done, out of
about 600. Steps with several CXM numbers only pay off when all of them are
done, so do them together. The counts come from the
[mapping ledger](docs/planning/crown-engine-mapping/README.md). That ledger
was tagged on 2026-11-08 and is coarse, so treat the counts as a guide, not
exact.

| Step | CXM | What | Unlocks | Running total |
|---:|---|---|---:|---:|
| 1 | 23 | Weapon properties and masteries *(next)* | 38 items | 38 |
| 2 | 10 | Spell materials, hands and focus | 28 items | 66 |
| 3 | 32 + 52 | Real tool use + crafting recipes | 33 items | 99 |
| 4 | 58 + 21 | Casting sources/repertoires + captured durations | 31 spells | 131 |
| 5 | 19 + 53 | Finish riders (Hex, Guiding Bolt, Divine Favor, Sneak Attack) + monster actions | 20 creatures, 3 more | 154 |
| 6 | 68 | Monster loot payout *(waits on your loot decision)* | 11 world/items | 165 |
| 7 | 20 | Recipient benefits | 10 spells | 176 |
| 8 | 11 | Roll choices (Bardic Inspiration, Cutting Words, Luck, Guidance, Tactical Mind) | 10 | 186 |
| 9 | 39 | Detection | 10 spells | 196 |
| 10 | 24 | Grapple/Shove | 9 creatures | 206 |
| 11 | 48 | Resource pools | 10 class pieces | 216 |
| 12 | 41 | Authored answers/attitudes | 9 | 225 |
| 13 | 60 + 03 | All feat/option choices + finish starting kits | 19 | 244 |
| 14 | 30 | Object damage and ignition | 10 | 254 |
| 15 | 36 | Light and hearing-only targeting | 9 | 263 |
| 16 | 37 | Areas, terrain and auras | 9 spells | 272 |
| 17 | 13 + 44 + 51 | Restricted actions + Dispel Magic + created outputs | 26 spells, 3 more | 301 |
| 18 | 49 | Food, water and supplies | 13 | 314 |
| 19 | 22 + 31 | Weapon enhancements/curses + repair/corrosion | 21 | 335 |
| 20 | 40 | Languages and messages | 9 spells | 344 |
| 21 | 42 + 54 + 57 | Illusions + commands/mounts + death/revival | 22 | 366 |
| 22 | 46 + 47 + 65 | Long casts + rest exceptions + traps | 26 | 392 |
| 23 | 55 | Forms (Wild Shape and similar) | 8 | 400 |
| 24 | 43 | Locks and glyphs | 8 | 408 |
| 25 | 38 | Borrowed senses | 8 | 416 |
| 26 | 25 + 26 | Climb/swim/jump + granted/forced movement | 13 | 429 |
| 27 | 27 + 28 | Falling + teleport/phase | 35 creatures, 6 spells | 470 |
| 28 | 35 + 50 | Hazards/burning + breathing | 27 | 497 |
| 29 | 14 | Off-turn spells (Hellish Rebuke, Counterspell, Feather Fall) | 8 | 505 |
| 30 | 61 | Permanent feature/resource grants | 7 | 512 |
| 31 | 04 + 62 + 63 | Finish backgrounds + nine species + multiclassing | 24 class pieces | 536 |
| 32 | 64 | Five-mile travel and terrain | 7 | 543 |
| 33 | 29 + 56 | Barriers + swallowing/cargo | 13 | 556 |
| 34 | 33 + 59 | Thrown items/Net/potions + spellbooks | 13 | 569 |
| 35 | 15 + 18 | Smites + Deflect Attacks | 13 | 582 |
| 36 | 69 | Companion origins and recruitment | 5 | 587 |
| 37 | 34 | Potion mixing | 4 | 591 |
| 38 | 45 | Stored casts | 3 | 594 |
| 39 | 12 + 16 + 17 | Repeat saves, copy damage, heal from damage | 4 | 598 |
| — | 70, 71 | Catalog promotion, then the full creation-to-finale run | final checks | — |

A late step can still be worth pulling forward when you want it for play
rather than for content count. Smites (step 35), species (step 31) and
off-turn spells (step 29) are the obvious candidates.

## Loose ends that aren't CXM items

- **Subclasses:** Bard, Druid and Paladin have none yet.
- **Bows** don't use up catalog arrows yet. Arrows are stowed in Quivers.
- **Spells left partial:** Starry Wisp light, Vicious Mockery's hearing-only
  targeting, Eldritch Blast/Sorcerous Burst/Faerie Fire against objects,
  Bestow Curse, and Calm Emotions' per-recipient scope. Most of these land
  with CXM-30/36. Per-spell status:
  [spell status](docs/mechanics/spell-status.md).
- **Prayer of Healing:** the last missing Hit Dice/rest piece (CXM-46/47).
- **Content corrections:** Rogue's Martial weapon restriction, plus the
  complete class starting packages.
- **Container volume** isn't enforced (only weight is). We chose that on
  purpose, so leave it until something in Crown needs it.

## Decisions waiting on you

These block only the content they touch. The full list is in
[unresolved.md](docs/planning/crown-engine-mapping/unresolved.md). The big ones:
- Goblin Chief's Rally: range, recipients, cost and duration.
- Lich King: what "duration 1" on Touch means, the phylactery and revival,
  and when Legendary Resistance refreshes.
- Whether monster loot tables actually pay out, and how.
- What the Town Healer's 25 GP cure covers. Inn/camp rest price and order.
- Backgrounds, skills and subclasses for Aldric, Mira and Rowan.
- Rolled vs. fixed HP on level-up.
- Travel terrain mapping (plains/town/dungeon) and foraging results.

## Not in Crown (parked)

None of this is planned. Don't pull it in unless something reachable in
Crown actually needs one specific piece.

- Class features from levels 6–20, level 4–9 spells, Epic Boons, level-17
  Quivering Palm.
- XP leveling, starting above level 1, post-20 advancement.
- Unobtainable magic items and their special powers.
- General planar/vehicle/waterborne travel and map import.
- Artificer, Mystic, non-SRD subclasses (the PHB shells in `_staging/`),
  external content packs.
- Controllers, networking, publishing, a new campaign.

## Where things live

- [Slice registry](docs/planning/vocabulary-slices.md): what's shipped and its
  verified limits.
- [assignments.md](docs/planning/crown-engine-mapping/assignments.md): CXM
  specs. The order lives here, not there.
- [Preparation candidates](docs/planning/preparation/): written but not yet
  loaded class, spell, item, creature and world definitions.
- [Mechanics](docs/mechanics/README.md) and
  [architecture](docs/architecture/README.md): how the code works now.
- Old queues, batch reports and handoffs were deleted on 2026-11-29. Git
  history has them if you ever need one.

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

**SRD monsters that actually run (headless, in order).** A 2026-12-08 check
found the SRD creature catalog is mostly prose: of 232 SRD monsters, 48 have
Spellcasting (0 executable), 158 have Multiattack (2 executable) and 9 have Pack
Tactics (0 flagged), and the monster AI only casts single-target damage spells.
The Crown bosses are AI-written homebrew; Crown is a proof of concept for the
engine, so they become plain SRD stat blocks rather than new rules.
1. **Monster casting** *(done 2026-12-11, logic suite green, awaiting owner
   playtest)*: the AI aims Sphere, Cone and self-Line damage spells, picks
   failed-save control spells, and monsters cast Shield from slots or per-day
   uses. Monster Bonus Actions (2026-12-11): Disengage when retreating from
   melee, Hide after acting when obscured or behind cover (Nimble Escape,
   Cunning Action), and a Bonus Action self-teleport (Misty Step) out of
   melee. Not yet: AI use of Dash, self-buff spells (Fly, Invisibility).
2. **Executable SRD creatures** *(done 2026-12-11, same status)*:
   `scripts/sync_srd_monsters.py` filled `srd_monsters.json` from the pinned SRD
   5.2.1 text: creature type, proficiency, printed attack bonuses/ranges/damage
   for 231 creatures, 147 Multiattacks, 47 spellcasters (at-will and per-day
   pools), 9 Pack Tactics, plus saving-throw proficiencies for 100 creatures,
   skills for 153
   and ordinary-action Bonus Actions for 6 (2026-12-11). Not yet: Multiattacks
   that mix in non-attack actions (8, e.g. Roper Reel), breath weapons and
   other non-attack actions, Legendary Actions.
3. **Boss swap** *(done 2026-12-11, same status)*: `goblin_chief` uses the SRD
   Goblin Boss block (Nimble Escape works; Redirect Attack swaps an ally into
   a player's weapon attack, not yet spell attacks or Opportunity Attacks);
   `lich_king` uses the SRD Mage block under his name (CR 6, humanoid). IDs are
   unchanged so encounters and saves keep working.

**Steps 22–29 have partial live playtest coverage.**
The [slice registry](docs/planning/vocabulary-slices.md) records the verified
paths and remaining follow-ups for Steps 22–25 (native timed paths, form and
ward follow-ups, Inn ruling), [Step 26](docs/planning/vocabulary-slices.md#step-26-combat-movement)
(combat movement), [Step 27](docs/planning/vocabulary-slices.md#step-27-falling-and-phase)
(falling and phase), [Step 28](docs/planning/vocabulary-slices.md#step-28-recoverable-hazards-and-breathing)
(ground hazards and breathing), and [Step 29](docs/planning/vocabulary-slices.md#step-29-off-turn-spells)
(off-turn spells). The 3 playtest defects (Step 22 Hit Die party-rail HP refresh and 1280×720 local-room layout, Step 28 clipped Inventory `Use` button, and Step 29 Counterspell Chronicle actor name) are fixed in code and covered by automated regression checks. The Step 22 layout and pressure-plate revisit passed a live retest. Hit Die refresh, Inventory `Use` and Counterspell still need live retests. The [journey follow-up](docs/planning/vocabulary-slices.md#crown-journey-follow-up) records checkpoint recovery and the 6 follow-up playtest defects (arena room-capture, Chief Skullcrush non-save `SharedActorAction`, `SpellEffects.reconcile` missing `concentration` key, companion-blind party wipe & dropped `DEFEAT` transitions, Overworld/Dungeon `EventDialog` HUD layering, and Step 31 CXM-63 earned-milestone multiclass gating); all 6 are now fixed in code and covered by automated logic checks (`PlaytestRegressionChecks`, `RouteDefeatEventChecks`, `Step31Checks`), awaiting live re-playtest.

Step 17 is implemented and verified in the logic suite (see its row).
Heat Metal metal-material tagging (`is_metal`/`material` on gear and
`has_metal_gear`/`metal_gear` on Crown monsters) and the utility spell batch
(`unseen_servant`, `druidcraft`, `thaumaturgy`, `elementalism`,
`detect_thoughts`) are now verified in `Step17PartialChecks` (awaiting owner
playtest); Tenser's Floating Disk and Rock Gnome devices are now verified in
`Step151719PolishChecks` (awaiting owner playtest). Spec:
[assignments.md](docs/planning/crown-engine-mapping/assignments.md).

New work follows ADR-0018: behavior comes from data blocks (`room_effect`,
`illusion`, `message_exchange`, invocation effects; see
[shared spells](docs/mechanics/shared-spells.md)), never from a spell or
feature ID, and each new block gets a check that a renamed copy still
works. Shield of Faith's +2 AC and Barkskin's AC floor now come from spell
data (`ac_bonus`, `ac_floor`), including on monsters. Champion, Monk and Sorcerer features now run from their effects; Find
Steed, Animate Objects and Animate Dead now run from a data `saved_summon`
contract, so they're off the `AVAILABLE_SLICES` allowlist. Eldritch Smite is now a
`post_hit_rider` effect offered after a hit in live combat (it was never offered
before), and the familiar spell is found by its `remote_link`, not its ID. The CXM-24 drag and CXM-48 Wild Resurgence
menu fixes passed their live retests. Augury, forecasts, Suggestion, attitudes and
Charm aftermath now run through data (Step 12).

The 2026-12-08 batch (Steps 4, 12, 15, 16, 17, 19, 20, 21 leftovers) is verified
in the logic suite and awaits owner playtest. The 132 species × class minis
are in `assets/minis/` (Git LFS) and the 3D board, room and table map are now
the only views; monsters still use procedural sculpts.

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
10 spell materials/focus (Warding Bond's target ring waits for that spell) ·
32 + 52 tool use + Tinker scrap output (trap disarm, Cobbler's benefit and
general crafting wait on their own steps) ·
19 riders (Hunter's Mark, Hex, Guiding Bolt, Divine Favor, Colossus Slayer,
Horde Breaker; Sneak Attack stays on its feature effect) · 21 native concentration lifetimes (campaign clock aging and saving
included) · 58 class spell-swap cadence from data (Metamagic,
invocations and focus/sorcery points now follow class level, so they work when
multiclassed; multiclass characters get a separate repertoire chooser per class) · 23 weapon
mastery/properties from item data · 60 Magic
Initiate only · 66/67 event routing and bounties.

Steps are ordered by how much content each step unblocks. "Unlocks"
counts the written Crown pieces (classes, spells, items, creatures, world
pieces) that have nothing left to wait on once that step is done, out of
about 600. Steps with several CXM numbers only pay off when all of them are
done, so do them together. The counts come from the
[mapping ledger](docs/planning/crown-engine-mapping/README.md). That ledger
was tagged on 2026-11-08 and is coarse, so treat the counts as a guide, not
exact.

| Step | CXM | What | Unlocks | Running total |
|---:|---|---|---:|---:|
| 1 | 23 | Weapon properties and masteries *(done)* | 38 items | 38 |
| 2 | 10 | Spell materials, hands and focus *(done)* | 28 items | 66 |
| 3 | 32 + 52 | Real tool use + crafting recipes *(done)* | 33 items | 99 |
| 4 | 58 + 21 | Casting sources/repertoires + captured durations *(done: campaign-clock concentration aging/saving and per-class multiclass repertoires verified in logic suite, awaiting owner playtest)* | 31 spells | 131 |
| 5 | 19 + 53 | Finish riders (Hex, Guiding Bolt, Divine Favor, Sneak Attack) + monster actions *(done)* | 20 creatures, 3 more | 154 |
| 6 | 68 | Monster loot payout *(done: no monster loot payout; core monster SRD swap in CXM-70)* | 11 world/items | 165 |
| 7 | 20 | Recipient benefits *(done)* | 10 spells | 176 |
| 8 | 11 | Roll choices (Bardic Inspiration, Cutting Words, Luck, Guidance, Tactical Mind) *(done)* | 10 | 186 |
| 9 | 39 | Detection *(done)* | 10 spells | 196 |
| 10 | 24 | Grapple/Shove *(drag fix passed live Goblin and Snake retests)* | 9 creatures | 206 |
| 11 | 48 | Resource pools *(Wild Resurgence menu retest passed, other live checks remain)* | 10 class pieces | 216 |
| 12 | 41 | Authored answers/attitudes *(done, verified in logic suite, awaiting owner playtest: Speak with Dead plays in rooms; Augury, forecasts, Suggestion, attitudes and Charm aftermath run through data)* | 9 | 225 |
| 13 | 60 + 03 | All feat/option choices + finish starting kits *(done with limits: Fighting Style feats, Fighter swap, Metamagic/invocation replacement, Holy Symbol forms; background packages wait on CXM-04, Circle of the Land parked)* | 19 | 244 |
| 14 | 30 | Object damage and ignition *(done with limits: Sorcerous Burst and Eldritch Blast hit objects, fire lights flammable ones; Starry Wisp/Faerie Fire wait for step 15, Heat Metal/Enlarge for their own spells)* | 10 | 254 |
| 15 | 36 | Light and hearing-only targeting *(done with limits: Vicious Mockery sees-or-hears, Starry Wisp glow, Faerie Fire outlines objects; hooded-lantern hood from data, Light on an exact room object or owned item copy with cover/uncover, verified in logic suite, awaiting owner playtest)* | 9 | 263 |
| 16 | 37 | Areas, terrain and auras *(done, verified in logic suite, awaiting owner playtest: Pass without Trace is a 30-ft following aura; all 24 zone spells run from shared data with no zone spell-ID branches)* | 9 spells | 272 |
| 17 | 13 + 44 + 51 | Restricted actions + Dispel Magic + created outputs *(done with limits, verified in logic suite: Slow/Haste/Stinking Cloud limits incl. Slowed monsters and Haste's one attack; Dispel ends creature, object, combat-area and warded-room spells; Daylight, Continual Flame, Spiritual Weapon; Heat Metal metal-material tagging and utility batch (`unseen_servant`, `druidcraft`, `thaumaturgy`, `elementalism`, `detect_thoughts`) verified in `Step17PartialChecks`, awaiting owner playtest; Tenser's Floating Disk and Rock Gnome devices verified in logic suite, awaiting owner playtest)* | 26 spells, 3 more | 301 |
| 18 | 49 | Food, water and supplies *(done with limits: Create Food and Water with 24-hour spoilage in rooms; Purify, Create or Destroy Water, eating and drinking already play)* | 13 | 314 |
| 19 | 22 + 31 | Weapon enhancements/curses + repair/corrosion *(done with limits: Magic Weapon, Shillelagh, pact weapon and Sacred Weapon stick to one exact weapon copy; Remove Curse and Mending play in rooms; acid corrodes exact armor/weapon copies; Sacred Weapon light and Radiant option and ooze weapon corrosion verified in logic suite, awaiting owner playtest)* | 21 | 335 |
| 20 | 40 | Languages and messages *(done with limits: new characters get Common, species and class-secret languages; Comprehend Languages and Tongues change who understands whom; Sending and Magic Mouth play; Telepathic Bond, written/signed languages, NPC message targets and Sending reply blocking verified in logic suite, awaiting owner playtest)* | 9 spells | 344 |
| 21 | 42 + 54 + 57 | Illusions + commands/mounts + death/revival *(started: Minor Illusion, Silent Image and Major Image are located images with per-observer Investigation in combat; Mirror Image, Sanctuary, Gentle Repose, Revivify, Animate Dead and Wight max-HP drain already play; Pact of the Chain: free Find Familiar with Imp/Pseudodragon/Quasit/Skeleton/Sprite forms, borrowed familiar attack, and Investment of the Chain Master in Step 43; Disguise Self, Phantasmal Force, Illusory Script, Venomous Snake/Sphinx forms and delayed Zombie creation verified in logic suite, awaiting owner playtest)* | 22 | 366 |
| 22 | 46 + 47 + 65 | [Local-room long casts, rest exceptions and Ashvale pressure plate](docs/planning/vocabulary-slices.md#step-22-local-rooms) *(Prayer and plate played; 1280×720 layout and plate revisit retested; Hit Die party-rail HP refresh awaiting re-playtest)* | 26 | 392 |
| 23 | 55 | [Druid 2/4 Wild Shape, equipment and checkpoints](docs/planning/vocabulary-slices.md#cxm-55-retained-forms) *(Wolf form and reversion played, equipment and checkpoint playtest open)* | 8 | 400 |
| 24 | 43 | [Local-room door and container wards](docs/planning/vocabulary-slices.md#step-24-local-room-wards) *(Arcane Lock, Knock and audible Alarm played, Alarm survived reload)* | 8 | 408 |
| 25 | 38 | [Borrowed senses](docs/planning/vocabulary-slices.md#borrowed-senses-and-cast-origins) *(Clairvoyance sight played, familiar and Gaze checks open)* | 8 | 416 |
| 26 | 25 + 26 | [Climb/swim/jump + granted/forced movement](docs/planning/vocabulary-slices.md#step-26-combat-movement) *(combat Long Jump played, remaining movement checks open)* | 13 | 429 |
| 27 | 27 + 28 | [Falling + teleport/phase](docs/planning/vocabulary-slices.md#step-27-falling-and-phase) *(30-foot fall and room Misty Step played, other phase paths open for playtest; the multi-creature Feather Fall and Slow Fall follow-ups in `FallRules` are logic-only and not reachable in play)* | 35 creatures, 6 spells | 470 |
| 28 | 35 + 50 | [Hazards/burning + breathing](docs/planning/vocabulary-slices.md#step-28-recoverable-hazards-and-breathing) *(Caltrops and basic breath played; Inventory `Use` button clipping fixed, awaiting re-playtest)* | 27 | 497 |
| 29 | 14 | [Off-turn spells](docs/planning/vocabulary-slices.md#step-29-off-turn-spells) *(Feather Fall and Hellish Rebuke played; Counterspell Chronicle actor name fixed, awaiting re-playtest)* | 8 | 505 |
| 30 | 61 | Permanent feature/resource grants *(implemented and verified in logic suite, awaiting owner playtest)* | 7 | 512 |
| 31 | 04 + 62 + 63 | Finish backgrounds + nine species + multiclassing *(logic checks through total level 5; live check found class advancement available before the first milestone — earned-milestone gating verified live 2026-12-04; the level-up picker now defaults to the own class and milestones announce the earned level ([two-seat playtest](docs/planning/vocabulary-slices.md#two-seat-route-playtest-2026-12-04)))* | 24 class pieces | 536 |
| 32 | 64 | [Five-mile travel and terrain](docs/planning/vocabulary-slices.md#step-32-five-mile-travel-and-terrain) *(implemented; the [two-seat playtest](docs/planning/vocabulary-slices.md#two-seat-route-playtest-2026-12-04) found silent Exhaustion from forced march and water; fixed: reachable hexes stop at 8 hours, dawn eat/drink from packs, measured waterskins refilled in town)* | 7 | 543 |
| 33 | 29 + 56 | [Barriers + swallowing/cargo](docs/planning/vocabulary-slices.md#step-33-barriers-and-combat-containment) *(barriers in play; swallowing/cargo (`CombatContainmentRules`) is logic-only and not reachable in play)* | 13 | 556 |
| 34 | 33 + 59 | [Thrown items/Net/potions + spellbooks](docs/planning/vocabulary-slices.md#step-34-thrown-items-net-potions-and-spellbooks) *(implemented and verified in logic suite, awaiting owner playtest)* | 13 | 569 |
| 35 | 15 + 18 | [Smites + Deflect Attacks](docs/planning/vocabulary-slices.md#step-35-smites-and-deflect-attacks) *(implemented and verified in logic suite, awaiting owner playtest)* | 13 | 582 |
| 36 | 69 | [Companion origins and recruitment](docs/planning/vocabulary-slices.md#step-36-companion-origins-and-recruitment) *(implemented and verified in logic suite, awaiting owner playtest)* | 5 | 587 |
| 37 | 34 | [Potion mixing](docs/planning/vocabulary-slices.md#step-37-potion-mixing) *(in play from the dungeon-room inventory "Mix with…" button, awaiting owner playtest)* | 4 | 591 |
| 38 | 45 | [Stored casts](docs/planning/vocabulary-slices.md#step-38-stored-casts) *(implemented and verified in logic suite, awaiting owner playtest)* | 3 | 594 |
| 39 | 12 + 16 + 17 | [Repeat saves, copy damage, heal from damage](docs/planning/vocabulary-slices.md#step-39-repeat-saves-copy-damage-and-heal-from-damage) *(implemented and verified in logic suite, awaiting owner playtest)* | 4 | 598 |
| — | 70 | [Crown monster SRD swap](docs/planning/vocabulary-slices.md#cxm-70-crown-monster-srd-swap-and-cxm-71-seat-route-checks) *(8 of 10 Crown monsters on SRD 5.2.1 stats, verified in logic suite, awaiting owner playtest; Goblin Chief and Lich King wait on your boss decisions)* | — | — |
| 40 | 70 | [Catalog batch 1: spells](docs/planning/vocabulary-slices.md#catalog-batches-steps-4044) *(done, verified in logic suite, awaiting owner playtest: 12 missing Ritual flags, Magic Weapon as 2024 Bonus Action without Concentration, Ray of Sickness and Spiritual Weapon at 60 ft, Phantasmal Force and Flaming Sphere class lists, missing metadata on 10 core spells)* | 184 drafts | — |
| 41 | 70 | [Catalog batch 2: equipment and reachable items](docs/planning/vocabulary-slices.md#catalog-batches-steps-4044) *(done, verified in logic suite: 38 weightless items now weigh their SRD amount, 9 prices fixed; the 9 unloaded drafts are choice menus and spell-made items, not shop items)* | 184 drafts | — |
| 42 | 70 | [Catalog batch 3: remaining creatures](docs/planning/vocabulary-slices.md#catalog-batches-steps-4044) *(IDs present but mostly not executable, see "SRD monsters that actually run" above; verified in logic suite: Wild Shape forms already matched; 120 older `bonus_damage` riders such as the Imp's poison now apply; Prone riders honor size/save variants; Goblin Chief and Lich King are now SRD blocks)* | 99 drafts | — |
| 43 | 70 | [Catalog batch 4: characters and origins](docs/planning/vocabulary-slices.md#catalog-batches-steps-4044) *(done, verified in logic suite, awaiting owner playtest: all 36 "unmatched" drafts exist under subclass/invocation/metamagic containers; Master of Myriad Forms, Gift of the Depths, Lessons of the First Ones and Investment of the Chain Master all implemented and verified in `Step43InvocationsChecks`)* | 81 drafts | — |
| 44 | 70 | [Catalog batch 5: world](docs/planning/vocabulary-slices.md#catalog-batches-steps-4044) *(done: the drafts wrap existing Crown map, dungeon, event and reward content, and all 13 world procedure groups are covered by Steps 22–39 and CXM-64/66/67; nothing new to load)* | 79 drafts | — |
| 45 | 71 | The full creation-to-finale run *(one-seat route reached completion with all milestones and fragments; the route, combat and HUD defects from the [journey follow-up](docs/planning/vocabulary-slices.md#crown-journey-follow-up) are fixed in code and covered by logic checks, awaiting live re-playtest; 1–4 seat route rules verified in the logic suite; a live two-seat run on 2026-12-04 cleared Ashvale and Gloom, relaunched from the Tower checkpoint and, after the survival fixes, beat the Lich King into the normal completion screen with four milestones and three fragments ([two-seat playtest](docs/planning/vocabulary-slices.md#two-seat-route-playtest-2026-12-04)); awaiting your playtest)* | final checks | — |

Catalog batch counts (2026-12-04) compare draft IDs with loaded IDs only. A
matching ID means the thing exists, not that it plays by the draft's rules, so
each batch still checks every entry. Batches 40–44 don't depend on each other.

A late step can still be worth pulling forward when you want it for play
rather than for content count. Smites (step 35) and species (step 31) are the
obvious candidates.

[Step 27's bounded fall and phase work](docs/planning/vocabulary-slices.md#step-27-falling-and-phase) previously left multi-creature Feather Fall, timed descent and Monk Slow Fall Reaction open; those follow-ups are now implemented and verified in the logic suite ([Wave 3 loose ends](docs/planning/vocabulary-slices.md#wave-3-loose-ends), awaiting owner playtest).


## Built but not in the game, and code not yet sunset

Found in the 2026-12-11 dead-code sweep. Native code for spells that now run
from shared data, plus about 60 functions nothing called, was deleted then.
What's below is still live or still missing.

**Built and checked, but nothing in the game calls it.** You can't playtest these
yet. Hook each one up or drop it:
- Swallowing and cargo (`CombatContainmentRules`, Step 33 / CXM-56).
- Multi-creature Feather Fall, timed slow descent and Monk Slow Fall
  (`FallRules`, Step 27/29 follow-ups). The plain 30-foot fall does work.
- Potion mixing works in dungeon rooms only, not in combat (Step 37).

**Gaps you'll notice in play:**
- Conditions never time out outside combat. They only count down on combat
  rounds, so a condition picked up while exploring (Potion of Poison, for example)
  stays until a fight runs it down or something removes it. Mixed potions and
  shared-spell grants are the exceptions (they track the campaign clock). The
  2026-12-11 SRD conditions audit found this in about a dozen conditions plus
  every potion buff, so it's the biggest single rules gap left in Crown. Fix:
  one elapsed-time expiry for ordinary conditions and timed modifiers, keeping
  "until your next turn" effects on their turn boundary.
- Other Crown gaps from that audit: Pass without Trace doesn't stop tracking;
  Heat Metal only imposes Disadvantage on the next attack, not all attacks and
  checks; Phantasmal Force damages on the target's turn instead of the caster's;
  temporary HP silently keep the larger amount instead of letting the player
  choose; the Wight's risen zombie never enters play.
- About half the magic potions still do nothing. Working (2026-12-11, logic
  suite only): healing grades, Poison, Elixir of Health, Heroism, Speed, Water
  Breathing, all ten Resistance potions and Invulnerability (`damage_resistance`
  effect), and the six Giant Strength potions (`ability_score_floor` effect).
  Still "no supported use": Climbing, Flying, Gaseous Form, Invisibility,
  Growth/Diminution, Clairvoyance, Mind Reading, Animal Friendship, Longevity,
  Vitality, Philter of Love and the three oils. Potion durations count combat
  rounds, so they also never run out while exploring (see above).

**Spell-ID branches still live (ADR-0018 debt).** About 258 lines in 33 files
still check a spell by name even though that spell runs from shared data.
They can't be deleted; each needs converting to data first. Biggest first:
- **Combat areas,** `combat_spell_zones.gd` (57 lines): ongoing Sleet Storm,
  Moonbeam, Black Tentacles, Wall of Fire, Cloud of Daggers, Grease, Entangle,
  Spike Growth behavior.
- **Out-of-combat room areas,** `local_room_combat.gd` (26), `local_room_rules.gd`
  (22), `local_room_view.gd` (16): room-side area effects and their log lines
  are picked by spell ID.
- **Save validators,** `dungeon_persistence.gd` (20), `spell_effect_persistence.gd`
  (5) and the `combat_state.gd` restore list: Aid, Barkskin, Identify and the
  area spells are checked by name on load. `SpellEffects.MANAGED_SPELLS` (38
  spells) and `PERSISTED_AREA_MARKER_SPELLS` (10) are the same kind of list.
  The legacy Barkskin grant helper stays only for old saves' `ac_floor` records.
- **Smaller clusters:** `combat_action.gd` (13), `spell_effect_benefits.gd` (12),
  `spell_cast_results.gd` (11, Chain Lightning), `spell_effect_application.gd`
  (10, Detect Magic), `shared_zones.gd` (8), and a few lines in about 20 other files.
- **Class features:** about 290 references to 77 class-feature IDs in code.
  The audit named the ones that are whole states only their own feature can
  grant: Rage upkeep, Reckless Attack, Steady Aim, Bardic Inspiration (granting
  the die), Gentle Repose's preserved corpse, and Brutal Strike's Hamstring and
  Sundering Blow.
- **Spells with no shared definition yet:** 184 of 362 loaded spells still
  run only on the native path.

Also left alone: about 40 uncalled helper functions in UI, art, overworld and
autoload code (harmless), and `ActionBar`, which only a test uses.

## Loose ends that aren't CXM items

- **Subclasses:** *(implemented and verified in logic suite, awaiting owner playtest)* Bard (`college_of_lore` L3), Druid (`circle_of_the_land` L3–5) and Paladin (`oath_of_devotion` L5 oath spells added to L3) are loaded; all 12 core SRD classes now have subclasses through level 5 ([Wave 3 loose ends](docs/planning/vocabulary-slices.md#wave-3-loose-ends)).
- **Spells left partial:** *(implemented and verified in logic suite, awaiting owner playtest)* Bestow Curse and Calm Emotions per-recipient mode/scope are implemented in `SpellEffects` and `SharedSpell` and verified in `Step17PartialChecks` ([Final roadmap cleanup](docs/planning/vocabulary-slices.md#final-roadmap-cleanup-step-43-and-step-17-loose-ends)). Per-spell status:
  [spell status](docs/mechanics/spell-status.md).
- **Crown corpse questions:** *(implemented and verified in logic suite, awaiting owner playtest)* authored `Speak with Dead` corpse `knowledge` Q&As added across all three Crown dungeons (`fallen_guard_bones` in Ashvale, `gloom_scout_remains` in Gloom, `tower_adventurer_remains` in Tower of the Lich; see [Step 36](docs/planning/vocabulary-slices.md#step-36-companion-origins-and-recruitment)).
- **Content corrections:** *(verified in logic suite)* all 12 core SRD class starting equipment packages audited against SRD 5.2.1 Option A + Option B/gold alternatives with 0 missing item IDs (`Step43InvocationsChecks`, [Final roadmap cleanup](docs/planning/vocabulary-slices.md#final-roadmap-cleanup-step-43-and-step-17-loose-ends)).
- **Container volume** isn't enforced (only weight is). We chose that on
  purpose, so leave it until something in Crown needs it.
- **Falling follow-ups (from Steps 27/29):** *(logic suite only, not reachable in play; see "Built but not in the game" above)* multi-creature slow-descent Reaction (up to five falling creatures within 60 ft on one cast), sustained 60-foot-per-round timed descent with mid-air expiry, and data-driven Monk Slow Fall Reaction (`5 × class level` damage reduction) are implemented in `FallRules` ([Wave 3 loose ends](docs/planning/vocabulary-slices.md#wave-3-loose-ends)).

## Decisions waiting on you

These block only the content they touch. The full list is in
[unresolved.md](docs/planning/crown-engine-mapping/unresolved.md). The big ones:
- ~~Goblin Chief's Rally and the Lich King's custom rules~~ decided
  2026-12-08: both become plain SRD stat blocks (see Up next).
- What the Town Healer's 25 GP cure covers. Inn/camp rest price and order.
- Backgrounds, skills and subclasses for Aldric, Mira and Rowan.
- Rolled vs. fixed HP on level-up.
- Travel terrain mapping (plains/town/dungeon) and foraging results.
- UI restructure: pick a direction and order from the
  [UI waste audit](docs/planning/ui-waste-audit.md) (the HUD no longer matches
  the ADR-0035 table style and has grown too many buttons).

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
- [Preparation candidates](_staging/preparation/): written but not yet
  loaded class, spell, item, creature and world definitions.
- [Mechanics](docs/mechanics/README.md) and
  [architecture](docs/architecture/README.md): how the code works now.
- Old queues, batch reports and handoffs were deleted on 2026-11-29. Git
  history has them if you ever need one.

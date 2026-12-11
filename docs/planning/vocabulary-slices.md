# Vocabulary delivery slices

**CXM-48:** Exact-source exchanges can create temporary slots. Spell payments
and refunds preserve created and Pact quantities through allowed checkpoints.
The Short Rest picker supports Arcane Recovery and optional Sorcerous
Restoration, with mixed selections checked before payment. Combat recovery
can heal and use a source-owned Long Rest lock. Wild Resurgence keeps its
two limits separate, Tactical Mind settles the Second Wind use against the
final check, and Magical Cunning runs its minute-long rite from Class
Progression. The named class paths retain their existing native adapters
where they already work. In the 2026-12-02 playtest, Sorcerous Restoration
regained two Sorcery Points, Arcane Recovery restored a level-1 and a level-2
slot, Font of Magic created a level-1 slot for two points and a Bonus Action,
and Uncanny Metabolism healed a wounded Monk at full Focus. Magical Cunning
restored one level-3 Pact slot and advanced the campaign clock by 60 seconds,
as recorded in the overworld quicksave. The playtest found a misleading
`0/1 uses per turn` after the slot-to-Wild-Shape exchange. The Features menu now
lists both exchanges and disables each according to its own eligibility. The
logic check selects each in the same turn and checks both payments, the created
slot and the unused Actions. The 2026-12-04 live retest confirmed both
exchanges are listed separately, can be used in succession in one turn, and
leave the Action and Bonus Action available. Tactical Mind, mixed-pool refusal
and created-slot refund and reload still need playtest. See
[resource pools](../mechanics/shared-resource-pools.md) and
[spell slots](../mechanics/spell-slots-and-ritual-casting.md).

<a id="step-24-local-room-wards"></a>

**Step 24 (CXM-43), local-room scope.** Door and container controls use the
existing key, tool and object operations. Shared object-lock definitions own the
password duration, suppression duration and target-origin noise. Door Alarm
delivers to represented listeners or its same-plane caster. Magic Mouth has
bounded visual and sound triggers, one-shot and repeating marks, and object
Dispel. Room revisits and allowed entrance reloads retain exact inventory and
settled one-shot state. The existing Step 24 logic checks pass. In the
2026-12-04 playtest Arcane Lock warded the temple door, Knock suppressed it for
600 seconds, and the brass key unlocked the physical lock. The audible Alarm
rang on opening the door and rang again when the door was closed after saving
at the entrance, relaunching Godot and choosing Continue. Access refusal and
permission, mental Alarm, Magic Mouth and container wards still need live
verification. Cross-room Alarm distance, free-placed ward volumes and triggers
beyond the represented Magic Mouth choices remain open. See
[door, container and object wards](../mechanics/ordinary-actions.md#door-container-and-object-wards).

<a id="step-22-local-rooms"></a>

**Step 22 (CXM-46/47/65), local-room scope.** Prayer of Healing, Mending on
worn armor, Identify on an adjacent party member or an exact carried item,
and Alarm on a door use the room casting clock. Identify and Alarm can also
use their ritual permissions. The production control checks cover Prayer's
600 seconds, 2d8 healing, Short Rest resource recovery, Hit Dice and
recipient lockouts, including a renamed Prayer whose returning recipient
loses eligibility. Elf Trance clears only the Elf's lock at four hours.
The generated Ashvale side passage has an observer-specific pressure plate
with a ground trigger, exact Thieves' Tools attempt, matching Help and a
declared revisit reset. The checks use both entrance and overworld saves.
The separate Trapped Chest event still owns all its existing choices and
rewards. Existing room, Step 22 and Step 24 logic checks pass. In the 2026-12-04
live playtest, Prayer took 600 seconds, healed the selected Scout, offered a
Hit Die and disabled that recipient for another Prayer. The party rail showed
the pre-Hit-Die HP until the next room action. Search revealed the pressure
plate, and running a path through it dealt 4 damage once. At the default
1280 × 720 window size, the local-room panel pushed the board and lower
controls out of view. Maximizing exposed the board for this run. The Step 24
playtest also completed the 60-second Alarm cast. Mending, Identify, ritual
Alarm, trap disarming and the plate's checkpoint behavior still need
playtest. Adapting the remaining native casts and the Inn rest ruling remain
open. See [work sites](../mechanics/work-sites.md),
[rest rules](../mechanics/core-rules-status.md#rest-and-hit-dice-implementation-boundary-2026-11-03)
and [positioned traps](../mechanics/ordinary-actions.md#positioned-room-traps).

A follow-up opened the Ashvale side passage and antechamber through the normal
controls at 1280 × 720. The board, Search, Room map and guardian controls fit
with the lower controls in a scrolling area. The pressure plate took Brog from
17 to 13 HP, did no additional damage on the return crossing, and took him to
9 HP on a new visit. The Ashvale entrance quicksave loaded in a new Godot
process with all four members at level 2. That save preceded the plate trigger.
Disarm, post-trigger recovery from disk and Prayer's Hit Die refresh still need
live checks.

<a id="crown-journey-follow-up"></a>

**Crown journey follow-up (one-seat completion, CXM-71 remains open).** A fresh
one-seat party recruited all three companions in Elderwick. The Dwarf Cleric
run earned the Ashvale entry milestone and
restored all four level-2 characters at the Ashvale entrance from Continue
after a full Godot relaunch. Input automation from that checkpoint used the
production movement, combat, event and result controls with ordinary characters,
enemies and dice. One branch beat the Ashvale Guardian and Chief Skullcrush
and saved the first two fragments and three milestones at the Gloom entrance.
Brog and Rowan had died in Gloom. Aldric and Mira survived, but leaving Gloom
invoked the local-player-only wipe check. It requested Defeat while entering
Overworld and left the route stalled on the overworld map.

A later branch kept Brog and Aldric alive through Gloom and reached the Tower
with all four milestones and both fragments, saved at the Tower entrance.
The normal Lich King rolled 144 HP at AC 17. He interrupted three casts
with Counterspell and defeated the remaining clerics. Continue returned to the
dungeon and the game rejected the overlapping Defeat transition, leaving the
party on the dungeon map.

A fresh-process retry of the Tower entrance checkpoint used normal spell
preparation and took a Long Rest before the boss room. The Lich King rolled
125 HP at AC 17 and interrupted three casts with Counterspell. Aldric
finished him with Sacred Flame in round 23 after Brog died. The boss took
several turns without dealing damage to Aldric. The normal combat result
Continue returned to the Tower, paid the third fragment and entered the campaign
completion scene with all four milestones, all three cleared dungeons and the
Lich King defeat recorded. Arena cleanup still logged the room-capture error.
This proves the route and reward through one normal-stat, one-seat run using
automated controls after the live Ashvale checkpoint. It leaves a clean live
run, the other seat counts, the player's Counterspell Chronicle and refund,
and outstanding catalog promotion open.

The first live branch stopped before Ashvale on a forest event that opened
behind the lower-right HUD at both default and maximized sizes. Map input was
blocked and Save correctly refused during the event. The retry reached
Ashvale by selecting the entrance directly from Elderwick. The scripted
branches could invoke the event controls. That does not verify their live
layout.

Ordinary arena victory and defeat logged an invalid `party_positions` read in
[room combat capture](../../src/dungeon/local_room_combat.gd). Ground-fire
cleanup calls the room-area expiry function on the empty arena room, leaving
an `areas` key that makes the room look present to capture. The Ashvale and
Gloom victories still reached the result and reward flow. Chief Skullcrush's
action also repeatedly hit an empty save-step lookup in
[combat state](../../src/combat/combat_state.gd), so his turn behavior remains
unverified even where the reward settled.

**Follow-up defect fixes (code + logic checks, awaiting live re-playtest).**
All five route, combat and HUD defects above are now fixed in code and covered
by automated logic checks (`PlaytestRegressionChecks`, `RouteDefeatEventChecks`):
ordinary arena ground-fire cleanup and [room combat capture](../../src/dungeon/local_room_combat.gd)
no longer mutate or crash on an empty arena room; [combat state](../../src/combat/combat_state.gd)
executes non-save and self-targeted monster `SharedActorAction`s (including
Chief Skullcrush's `morningstar_strike` and `rally_cry` temporary HP/recharge)
without save-step crashes; [spell effects](../../src/spells/spell_effects.gd)
tolerates and defaults missing `concentration`/`caster_id` keys during
`reconcile()`; `PlayerManager.is_party_wiped()` checks all active
`PartyManager` members (including recruited companions) and `GameManager`
queues overlapping `DEFEAT` transitions (plus routes `exit_combat("defeat")`
directly to `DEFEAT`); and Overworld/Dungeon `EventDialog` instances mount on a
dedicated `CanvasLayer` above the HUD and clean up on exit. All five await a
live re-playtest.

**Step 31 (CXM-63) live failure.** In the separate Goliath run, before any
milestone, the sheet offered Cleric to a level-1 Sorcerer with the required
scores. Selecting Cleric and pressing Advance class level immediately gave
Cleric 1 / Sorcerer 1 and raised maximum HP from 7 to 13. Keep this result
outside the normal journey tally. Class selection needs to spend an earned
advancement opportunity. The species summary and Cloud's Jaunt ownership
loaded in the sheet. Activation and recovery were not verified. **Fix status:**
earned-milestone multiclass gating (`pending_level_ups` on `Character` with
`SaveManager` validation, `GameManager` milestone grants, gated
`MulticlassRules.advance_level()`, and `ClassTraining` UI gating) is now fixed
in code and verified in `Step31Checks`, awaiting live re-playtest.

**CXM-24:** Ordinary and Monk Unarmed Strikes offer Grapple and Shove. Exact actor
grips support release, escape, and monster hit or save actions. Rope, Net, and
Web retain their own item and condition through allowed checkpoints. Grappler
is available through the General feat chooser. In the 2026-12-02 playtest, the
Fighter grappled a target and shoved another one hex. The Monk's Bonus Unarmed
Strike resolved a Shove Prone save and spent the Bonus Action. Dragging failed
with both a Constrictor Snake and a Small Goblin. The logic checks reproduced
the failure and verify the fix for both sizes. A legal step pulls the held
creature into the vacated hex for two hexes of movement and keeps the grip.
Only the unheld enemy whose reach the mover leaves can take the Opportunity
Attack in that check. A blocked pull keeps both positions and the grip, spends
zero movement and triggers no Opportunity Attack. On 2026-12-04 both the Small
Goblin and Constrictor Snake followed the Fighter into the vacated hex, retained
the grapple and cost two hexes of movement in live combat.
Release, escape and equipment checkpoint identity still rely on the logic
checks. See [tethers](../mechanics/tethers.md).

**CXM-60 Fighting Style feats (2026-11-30):** Archery, Defense, Great Weapon Fighting
and Two-Weapon Fighting are real feats (`data/core/feats/fighting_style_feats.json`,
category `fighting_style`, with a `fighting_style` field). They require a Fighter,
Paladin or Ranger Fighting Style feature, can be taken with a level-4+ improvement,
and `FighterRules.has_style` counts an owned one, so every existing style effect
(Archery to-hit, Defense AC, Great Weapon Fighting, Two-Weapon Fighting) applies
unchanged. The class-native style choices stay. The Fighter's level-up style swap keeps its native list; it and the feats refuse each
other's duplicates. Warlock invocation and Sorcerer Metamagic replacement were
verified (no replacement without the level-up opportunity, one at a time, a required
invocation like Pact of the Blade can't be dropped while others need it, forged saves
fail preflight, the opportunity survives save/load) and needed no code change. Not
done: Circle of the Land (no Druid subclass exists), and
CXM-03 kit packages. Checks: `Cxm60Checks`.

**CXM-30 object damage and ignition (2026-11-30, done with limits):** Sorcerous Burst and
Eldritch Blast declare `targets_objects`, so the room's object-spell buttons offer them (the
gate also accepts a spell with `projectiles`). Each damages only the chosen object when
several share a cell and refuses magical and worn objects. Sorcerous Burst set to Fire now
lights flammable objects, in rooms and combat (`CombatObjectRules.spell_ignites`). Limits:
Eldritch Blast beam-by-beam object assignment in *combat* is unproven; Starry Wisp (native
spell) and Faerie Fire against objects are light effects and wait for CXM-36; Heat Metal and
Enlarge exact-object targets wait for those spells' own conversion. The room has no
damage-type picker, so Sorcerous Burst there is always acid. Checks: `Cxm30Checks`.

**CXM-36 hearing-only targeting, first piece (2026-11-30):** a spell can declare
`requires_target_see_or_hear` (shared spells allow it). `validate_spell_target` then accepts
a target the caster sees, or hears: not Deafened or Silenced, target not Silenced
(`CombatPerception.can_hear_target`; where the target is still comes from the known-location
rule). Vicious Mockery uses it, so a Blinded bard can still jeer but a Blinded and Deafened
one can't. Checks: `Cxm30Checks.run_hearing`.

**CXM-36 Starry Wisp glow and Faerie Fire objects (2026-11-30):** a creature carrying the
Starry Wisp mark sheds Dim Light 10 feet (same table as Outlined). Faerie Fire (`outlines_objects`)
outlines every unattended, non-worn object in the Cube: it sheds Dim Light 10 feet and attacks
against it have Advantage for an attacker who isn't Blinded. The outline is saved on the object
(`outlined_by`: caster and cast source) and counts only while that caster still concentrates on
that cast, so no cleanup hook is needed. Limits: this is proven by rule-level checks
(`Cxm30Checks.run_light`), not a played combat cast; Starry Wisp against an *object* isn't
wired (native spell); colour choice and covering an outlined object aren't represented.
Still open in CXM-36: fuel cones, and tying Light to an exact object.

**CXM-44/51 object marks (2026-11-30):** a shared spell can declare `object_mark` (today: `light`) on a
single-target `targets_objects` spell with no damage, save or attack. Casting stamps a record (spell, caster,
level, light) into the exact object's `spell_marks`, saved with the object and validated on load
(`ObjectMarkRules`). A marked object sheds its light in `illumination_level_at`. Continual Flame uses it
(slot, touch range and consumed 50 GP ruby dust all checked in a real room cast). `ObjectMarkRules.dispel`
ends marks at or below a slot level and rolls 10 + level for higher ones. Limits: the combat cast path is
wired in `_resolve_object_target` but only the room path has a real-cast check; Dispel Magic can now pick an
exact room object and end its marks (`Cxm30Checks.run_dispel_object`; the combat path is wired, not played);
covering a flame; Arcane Lock, Glyph of Warding, Magic Mouth and Nystul's Magic Aura need their
own mark kinds (lock, trigger, message, aura) and aren't started. Checks: `Cxm30Checks.run_marks`.

**CXM-44 Daylight (2026-11-30):** shared zones can now declare `light` (`bright_feet`, `dim_feet` total radius)
and `dispels_darkness`. A live shared zone with `light` adds a light source at its center each time the board
is rebuilt (`SharedZones.light_hexes`); `dispels_darkness` ends overlapping Darkness through the same call
Sunburst uses. Daylight uses both. Limits: combat only; checked at rule level (`Cxm30Checks.run_daylight`), not
a played cast; Daylight has no attach-to-object mode (Continual Flame uses `object_mark` above; Dispel Magic
object and area targeting landed in the adjacent CXM-44 notes).

**CXM-51 Spiritual Weapon + CXM-44 room wards (2026-12-01):** `granted_action.anchor` keeps a located point
on the caster's Concentration record; Spiritual Weapon (now shared, `conversion_batch_005.json`) casts a 1d8 +
modifier melee spell attack within 65 ft, leaves the force beside the target, and on later turns its Bonus
Action strikes within 25 ft of the force and moves it. In a room, Dispel Magic on a warded object also ends
the spell area warding it (Alarm). Checks: `Cxm30Checks.run_spiritual_weapon` (renamed copy, turn gating,
anchor placement, reach, slot capture, bad anchor), `run_dispel_object` (renamed ward, only the targeted one).
Limits: the strike and grid marker are wired, not played; the force can't be moved without striking; Alarm
doesn't record a higher slot (Alarm gains nothing from one). Not done in CXM-51: Heat Metal (no item or
creature says what is metal), Unseen Servant, Tenser's Floating Disk, Druidcraft, Thaumaturgy, Elementalism,
Detect Thoughts, Rock Gnome devices.

**CXM-13 restricted actions, monster and Haste gaps (2026-12-01):** most of Slow/Haste/Stinking Cloud already ran
through markers (`no_reactions`, `action_or_bonus`, `single_attack`, `somatic_failure`, `no_action_or_bonus`,
`extra_limited_action`). Fixed: a Slowed monster now makes one attack/action instead of its Multiattack, and a
Slowed monster's Somatic spell fails on a d4 of 1 after paying (both monster spell routes). Haste's extra action
now covers the Attack action, one attack only (`_attack_action_cost` / `_begin_attack_action`; data lists
`attack` in Haste's `action_cost_substitution`). Checks: `Batch035Checks` Slowed Multiattack,
`Cxm30Checks.run_haste_attack`. Limits: monster Somatic failure has no logic check (await-heavy route);
Haste attacks via thrown net/binding still need the Action; monster Bonus Actions under `action_or_bonus` are
not modeled (monsters rarely have them).

**CXM-44 Dispel Magic on spell areas (2026-12-01):** `end_spells` takes `areas: true`; Dispel Magic has it.
A combat hex inside an ongoing spell area is a valid Dispel target (`CombatSpellZones.spell_areas_at`); with
several areas there the caster picks one. Level is the zone's saved `slot_level` (else the spell's level); at or
below the slot it ends, higher needs DC 10 + level. Ending goes through the caster's Concentration when they hold
it (`end_spell_area`). Checks: `Cxm30Checks.run_dispel_areas` (real `resolve_spell` against a zone host,
renamed area spell, failed high-level check). Limits: the combat click-to-target and multi-area picker are wired,
not played; room-exploration areas and a monster caster's own concentration record aren't handled; Darkness vs
Daylight overlap was already handled by `dispels_darkness`.

**CXM-37 Pass without Trace, first piece (2026-11-30):** converted to a shared spell: up to eight
chosen creatures within 30 feet get +10 on Stealth checks while the caster concentrates (1 hour).
This adds a generic marker bonus (`MARKER_RULES.skill_check_bonus`, `CombatAction.marker_skill_bonus`)
that every skill check reads, so another spell can grant a flat skill bonus with data plus one marker
row. Limits: no tracking/travel consumer for "can't be tracked"; not an aura that follows the caster;
checks are rule-level (`Cxm30Checks.run_veil`). Other step-16 spells (Moonbeam, Conjure Animals, Spirit
Guardians, Web, Entangle, Grease, Spike Growth, Sleet Storm, Stinking Cloud, Call Lightning, Gust,
Plant Growth) were already playable slices; converting them off per-spell code is still open.

**CXM-36 Light and Dancing Lights (2026-11-30):** both already lit combat hexes (Light Bright 20/Dim 20
more; each Dancing Light Dim 10 ft, movable as a Bonus Action); the old "no illumination" note was
stale. New: Light can be covered or uncovered (free, no action tracking) and a covered Light sheds
nothing (`LightRules.toggle_cover`). Limits: Light sits on the touched hex rather than an exact
object, so it doesn't move with it; no hostile-held-object Dexterity save; combat only.
Checks: `Cxm30Checks.run_cover`.

**CXM-36 light-source controls (2026-11-30):** lighting, extinguishing, refuelling/rekindling
and burn time already existed (CXM-09). New: a light can declare `hoodable` (the Hooded
Lantern does). Lowering or raising the hood is a Bonus Action; hood down means no Bright Light
and Dim Light in 5 feet only, while the lantern stays lit and keeps burning fuel
(`LightSourceRules.toggle_hood`, saved as `light_source_hooded`). Available in the room item
row ("Hood up/down") and the combat feature list. Limits: no bullseye cone or other
directional light, no covering other lights (a torch has no hood), no moving a flame;
checks are rule-level (`Cxm30Checks.run_hood`), not a played run.

**CXM-03 Holy Symbol forms (2026-11-30):** Cleric and Paladin choose Amulet, Emblem or
Reliquary at creation, and any form works for Channel Divinity and Preserve Life. See
[progression choices](../mechanics/progression-choices.md). Step 13's kit work is done
apart from background packages (CXM-04). Checks: `Cxm60Checks.run_kits`.

**CXM-41 engine pieces (2026-11-30, no spell hooked up yet):** `KnowledgeRules`
(`src/combat/knowledge_rules.gd`) holds the authored-answer rules. Anything not
authored returns explicit unknown. Augury needs an authored course (<= 30 min)
and keeps its casts on `Character.divination_history`: the first cast is real,
each later cast has a cumulative 25% chance of a random omen, a replayed cast ID
returns the saved omen without rerolling, and a Long Rest clears the history. It
is saved with the character and malformed saves fail preflight. Speak with Dead
refuses undead and mouthless corpses and anything questioned in the last 10
days, allows five questions in 10 minutes, and gives only authored answers.
Plant past-day facts and 24-hour forecasts come from authored timestamps.
Suggestion refuses over 25 words, harmful or impossible tasks; an award goes only
to the suggested recipient for the suggested task after its child is finished,
and damage ends it. The corpse's 10-day mark lives on the corpse (remains) object and a
Suggestion is saved on the creature told; both are checked on load. Limits: no
spell JSON loads these yet, only party characters keep Suggestions (monsters
aren't saved), no UI, and attitudes,
Charm aftermath and the Guard/Ghost/Hermit/Quest Board consumers are not done.
**Speak with Dead is playable in rooms:** with the spell known, a `Speak with Dead`
button appears for recorded remains (10 ft, clear path, a level 3 slot, six
seconds). Remains list their authored questions as `knowledge: {id: {question,
answer}}`; the session (caster, start, questions asked) and the 10-day mark are saved
on the remains object. Five questions in 10 minutes, only the caster can ask,
repeating an answered question is free, unauthored questions say unknown, and
undead remains are refused. Combat doesn't offer it. No Crown remains carry
questions yet, so nothing in the shipped dungeons answers today. Checks: `Cxm41Checks`.

**CXM-39 complete (2026-11-29):** `DetectionRules` centralizes plane matching,
material/lead barrier thresholds (`stone`/`dirt`/`wood` >= 12 in, `metal` >= 1 in,
any `lead`, separate from `blocks_sight`), `Nondetection`, and `Nystul's Magic Aura`
(`Mask` and `False Aura` without mutating true `creature_type` or item magic).
`SpellEncounterPerception` and `DetectPoisonRules` enforce barriers, planes,
Nondetection, and masked creature types, and `DetectionRules` provides fact-limited
`Detect Magic`, `Find Traps` (presence/nature only, no location), `Locate`, and
`Detect Thoughts` queries (returning `unknown` when unauthored).

**CXM-11 complete (2026-11-29):** Death Saves preserve natural 1/20
precedence over Stroke of Luck and Bardic Inspiration (`Character.make_death_save`)
and recheck turn ownership after awaited prompts (`CombatState._start_combat_turn`).
Concentration saves recheck live concentration and HP after each awaited prompt
(`SpellEncounterLifecycle._check_concentration_save`), and `Character.make_saving_throw_result`
supports data-driven `concentration_save_advantage`. `FighterRules.refund_tactical_mind`
and `EventDialog._perform_roll` refund settled `fighter_second_wind` uses if a
rerolled check still fails.

**CXM-20 complete (2026-11-29):** `grant_source_benefits` now supports
nonself and multi-target recipients (`single`, `single_ally`, `multi`) and
upcast scaling (`upcast_amount`, `base_slot_level`), preserving `owner_id`
and `recipient_id` through `SourceBenefitRules` and checkpoint validation.
`MaxHpSourceRules` also supports `upcast_amount` and `base_slot_level` via
`grant_from_cast` so Aid-style upcast max/current HP increases settle and
revert only their own delta. See
[source benefit carriers](../mechanics/source-benefit-carriers.md).

**CXM-68 policy resolved (2026-11-29):** Monster `loot_table` metadata does not pay out (SRD monsters have no loot tables; rewards stay on dungeon chests, dungeon clears, and bounties). Replacement of `data/core/monsters/core_monsters.json` with SRD blocks is queued in CXM-70.

**CXM-53 complete (2026-11-29):** Ordinary hostile-monster attacks honor
authored `attack_bonus`, preserve printed numeric damage, and use authored
`initiative_bonus`, while retaining ability-token damage for created creatures.
See [attack profiles](../mechanics/attack-profiles.md).
Authored Multiattack sequences and attack/action member alternatives use the
shared extra-attack / hostile-monster action path.
Save-only actions (`SharedActorAction`) use `SharedStepExecutor` for single-target
and area (`sphere`, `cone`, `line`, `cube`) `save`, `damage` (`half_on_save`),
and `effect` steps.
Ordinary monster attack, action, and spell entries support `action_resources`
(`recharge_roll` at turn start, Short/Long Rest recovery, and local-room balance
snapshots), as well as `at_will` and `components`/`save_dc`/`attack_bonus`/`source`
overrides on monster spell entries without mutating the catalog.
`DruidRules` excludes held swarms, preserves/restores movement speeds and form
`action_resources`, and routes form Multiattack through `_attack_action_swings`.
Material limits: full 39/46 Wild Shape catalog expansion and retained-equipment
policies belong to CXM-55 (FORM), and custom Crown encounter stat blocks remain
separate from SRD blocks.

This registry owns slice IDs, requirements, prerequisites, completion status and
verified boundaries. The [vocabulary checklist](../reviews/dnd-code-vocabulary-gap-checklist.md)
owns broader V-series requirements and source gaps. The [roadmap](../../roadmap.md)
chooses work; completing a bounded slice doesn't close its broader parent or
certify converted catalog content. The [Crown roadmap](../../roadmap.md) selects
the level-1–5 campaign work from this registry; its
[content scope](crown-content-scope.md) identifies the required consumers.
The [main roadmap](../../roadmap.md#not-in-crown-parked) retains work outside that band.

## Count and scope

The final [Crown world/event/object writing pass](../../_staging/preparation/crown-world/README.md)
retains 74 non-loaded candidates, full source rules, reused prior candidate sets
and explicit world/payment blockers. All spell/character candidates have world
dependency routes. This is a writing boundary only: no slice acceptance, count,
required behavior or verified runtime boundary changes. The subsequent
[cross-set mapping](crown-engine-mapping/README.md) selects bounded implementation
work without changing those boundaries.

The [remaining reachable-item writing pass](../../_staging/preparation/crown-reachable-items/README.md)
adds source-pinned shop/reward/material/creation candidates and explicit blockers.
It changes no engine acceptance, requirements count or verified boundary.

The [Crown package-equipment candidates](../../_staging/preparation/crown-equipment/README.md)
record the writing-only boundary for starting packages, six packs, ammunition,
tools, focuses and background items. Their grouped requirements reuse existing
slice owners; the pass changes no engine acceptance or verified boundary.

**276 defined slices: 163 verified, 113 not yet accepted.** (S-246–S-276 from the [wave 2 audit integration](#wave-2-audit-slices); S-240/S-241 from [SRC-01 batch 2](#src-01-batch-2); S-235–S-239 added by the 2026-10-26 [core rules/conditions audit](../mechanics/core-rules-status.md).) Counts measure accepted
bounded implementations, not time, effort or completion of every clause in a row.
These totals include reviewed, repaired and merged Batches 034–065 through
2026-10-21, plus combat save-exit placement (VS-144), the bounded located source-end continuation (VS-145) and
exact item-form return (VS-146), Character/object tether groups (VS-147), and
actual containment occupancy/capacity (VS-148), internal harm/escape (VS-149),
moving containers/legal release (VS-150), projected vessel contents/movement
(VS-151), rest-start expiry/actor-specific duration (VS-152), and the
[five independent quick wins](#five-quick-wins), plus observer senses/concealment
(VS-153/VS-154) and [declared spatial trigger scopes](#spatial-trigger-scopes) (S-184);
remaining limits are recorded below.

**Count is stale (noted 2026-11-28).** These totals stop at S-184, and the phase
table below sums to 160 rather than the 163 above. The later bounded CXM
deliveries (S-249 ammunition, S-216/S-214/S-215/S-217 rewards and events,
S-231 backgrounds, S-251 armor, S-266 carrying, S-197 quantities, Magic
Initiate and the level 3–5 subclasses) are recorded in their own sections but
not counted. Use those sections, not this count, to decide what is done.

SRD 5.2.1 governs the staged core-12 target. Artificer, Mystic and later
supplements remain outside it. Missing rule bodies stay in source follow-up;
new source-backed requirements can change the denominator. Content translation
and individual-record correctness are separate work. Neutral/renamed fixtures
can prove engine capabilities through production paths without converting
catalog content as part of every slice.

| Phase | Defined | Verified | Not yet accepted |
|---|---:|---:|---:|
| P1 — Facts, results and grants | 44 | 36 | 8 |
| P2 — Pools, time and effect state | 56 | 43 | 13 |
| P3 — Rolls and decisions | 32 | 23 | 9 |
| P4 — Damage and consequences | 31 | 21 | 10 |
| P5 — Casting and action composition | 25 | 12 | 13 |
| P6 — Actors and forms | 23 | 17 | 6 |
| P7 — Space, perception and illusions | 27 | 4 | 23 |
| P8 — Physical items and bodies | 22 | 4 | 18 |
| P9 — Procedures and campaign outcomes | 16 | 0 | 16 |
| **Total** | **276** | **160** | **116** |

## How to use a row

- Treat the finish line as the observable implementation and production-verification boundary.
  Reuse existing execution owners and accepted proof; inspect source only enough
  to determine missing wiring when selecting the row. Planned does not mean the
  code has none of it. Some rows may need only a small extension plus acceptance.
- `After` lists the narrower slices needed first, not completion of entire phases
  or V-series parents. The parent checklist retains source examples, static hook
  hints and broader requirements. Those hints remain uncertain until checked.
  Match prerequisites to the selected behavior; don't demand a universal engine
  or wholesale combat extraction as a prerequisite.
- At build time use neutral/renamed data where relevant, the actual world hook
  and a focused development check. Production validation uses the real supported
  input/choice route for timing, result fields, once-only costs/effects and
  refusal/cleanup. Build and validation can share an owner-authorized chat;
  use focused independent review for shared combat rules or persistence changes.
  Reuse unaffected proof rather than running every green group again.
- Every new durable state belongs to its implementing slice: owner/source/recipient,
  exact payload, counters and clocks survive allowed checkpoints without replay;
  malformed loading refuses before replacing the session. Decisions/turn locks
  stay transient. V-057 is carried by these stateful slices, not a prerequisite
  migration framework or a new permission to save mid-combat.
- Human/source questions park only their affected row; continue independent ready
  work. Unknown facts/actions stay explicit. ADR-0023 governs observer-specific
  illusions, campaign outcomes/Wish and current save priorities.
- Check the selected implementation and its production evidence together. Fix
  reproduced defects before dependent work; batch size follows behavior. A
  separate acceptance report or owner-decision record isn't required.
- When the owner directs review, repair and merge, completing that workflow
  accepts the reviewed implementation; no second owner sign-off is required.
  Record its verified boundary and remaining work here. Acceptance does not
  implement missing clauses or close the broader V-series requirement.

## Current and next queue

The order of work lives in the [roadmap](../../roadmap.md). The notes below are
historical context for shipped boundaries, not a queue.

The [Crown cross-set mapping](crown-engine-mapping/README.md) now reconciles all
six written sets with these verified boundaries and current contracts. Its
[bounded queue](crown-engine-mapping/assignments.md) starts with **CXM-01/S-249**
exact ammunition spending/recovery, now delivered in the
[verified boundary](#exact-ammunition-spending-and-recovery). Remaining assignments
stay queued. Mapping itself remains planning; the subsequent runtime delivery
supplies this one verified-boundary change.
In-band Pact of the Chain brings only its required S-147 attack-command subset
into Crown; higher-level consumers remain outside. Source/policy holds are
[explicit](crown-engine-mapping/unresolved.md), not invented runtime defaults.

The [Crown roadmap](../../roadmap.md) selects current work by its level-1–5
content and actual missing consumers. The retained completion plan below covers
missing behavior in merged Batches 034–046; reuse its assignments and actual
prerequisites where Crown needs them. These are continuations of existing slice
scope, not new S-IDs or acceptance claims, and the entire merged-batch queue is
not a campaign gate. Broader work remains in the main roadmap. The old numbered
prompts and gate chains aren't queues to resume.

<a id="merged-slice-completion-queue"></a>

## Merged-slice completion queue — 2026-10-20

This queue scopes work that can start now and the engine pieces needed by its
dependent behavior. It is not a claim that all assignments fit into one day.
The accepted implementations and remaining limits are recorded in the next
section. Retain their proof; implement and verify the missing part only.

**Initial Grokbot handoffs have landed:** form/equipment chooser, proper
magic-item types/weight support, and species/species-feat/exact-item ownership.
The accepted boundaries and unfinished clauses are recorded below. Do not
reassign completed work or treat the larger queue as additional scope for those
jobs; continue the named follow-ups using the existing building blocks.

<a id="pr16-18-validation"></a>

### Accepted handoffs and playtest repairs: PRs #16–19

[PR #16](https://github.com/brandonbrown215bb-boop/DND-Sandbox-Engine/pull/16),
[PR #17](https://github.com/brandonbrown215bb-boop/DND-Sandbox-Engine/pull/17),
[PR #18](https://github.com/brandonbrown215bb-boop/DND-Sandbox-Engine/pull/18)
and [PR #19](https://github.com/brandonbrown215bb-boop/DND-Sandbox-Engine/pull/19)
are merged and accepted within the boundaries below. The final repaired head
`a495177` and merged main `ab99926` have the same tree. Fixes and continuations
do not add vocabulary slices: the accepted count remains 138.

The supported Windows Godot runner passed 5,449 logic checks with zero failures.
Ten selected integrations passed; after the final rest-capacity fix, full logic
and the affected 049/050 save flows passed again. A focused independent reviewer
accepted the ownership, recovery and rest fixes. Raw logs and isolated probes
remain under ignored `.artifacts/reviews/`; the existing
build note
records the verified repairs.

| Assignment | Review boundary and remaining work |
|---|---|
| Form/equipment chooser — #16 | Accepted combat-HUD chooser, including cancellation, stale answers and chosen-form save/load. Native Wild Shape conversion and item-to-actor placement remain separate follow-ups; the ground continuation below replaces backpack set-aside. The chooser-before-actor-validation note remains open. |
| Item types/measurements — #17 | Accepted type support, 35 source-backed catalog weights and real backpack weight limits. Containers remain explicitly partial: volume is not enforced. Worn wondrous slots cover head/feet; staffs do not yet act as Quarterstaffs or generic focuses. Existing real staff/focus/figurine conversions remain separate. The S-164 shared room-copy placement payload now preserves unknown weight instead of inventing 1 lb.; broader measurement and volume guarantees remain bounded. |
| Species/feat/item modes/upgrades — #18 plus #19 | Accepted species/species-granted-feat acquisition and exact equipped/attuned item ownership. Equipped drops preserve spent uses; suppression/merging preserve owned capacity and still process ending conditions; identical copies keep separate pools; missing species feat references fail loading. PRs #21/#23 supply chosen Origin/ASI feat acquisition and combat mode/alternative controls within the bounded follow-up below; backgrounds, real feat content and missing feat mechanics remain unfinished. |

The copy remembers its chosen option across unequip, transfer and reload. Dawn
recovery reaches carried, contained, attached and saved-room copies, with separate
equipped/attuned requirements when declared. Acquired item powers recovering on
a rest retain their owned upgraded capacity while suppressed or merged. Copies
dropped mid-combat still miss dawn until returned to a room or inventory.
Identical copies retain separate pools even when their benefits must not stack.
Suppression must explicitly list `features` to mute item modes/upgrades; no SRD
spell conversion is claimed. The owner chose partial weight-only containers;
volume work remains open. These choices require no new sign-off.

<a id="pr20-24-validation"></a>

### Accepted harness and control follow-ups: PRs #20/#21/#23/#24

PRs #20/#24 make registered check load/compile failures and runtime script errors
fail the logic runner and viewport scenarios. The Windows wrappers still reject
missing success/gate markers. Injected runtime failures in each harness return
exit 1; valid scenarios retain their normal result.

PR #21 accepts fixture-backed Origin selection in creation and an eligible feat
instead of a pending ASI on the sheet. Ownership, modes and pools reconstruct
once. Final acceptance repairs saved ability prerequisites: malformed/unmet
permanent scores refuse before live session replacement. PR #23 accepts the
combat HUD mode/upgrade controls, exact-copy gates, cancellation and stale
answers. Final acceptance invalidates old popups when the owner leaves and later
regains the active turn. Fresh-process safe-save recovery retains chosen feats,
active mode/time, spent uses, exact copies and upgrade choices without replay.

PR #22 continues the existing item-source and projection slices: campaign dawn
also reaches the exact copy stored in an item-projection record. Its remembered
capacity, injured actor identity and recharged uses survive a real SaveManager
checkpoint, reversion and re-equipping. Projected copies remain unequipped for
`recharge_while` policy. This adds no slice or broader item-projection controls.

These are continuations: the verified slice count remains **138**. (Since then the
four backgrounds ship with their fixed Origin feats, and Alert, Magic Initiate,
Savage Attacker and Skilled are loaded.) Feat ability increases, class/feature prerequisites,
Fighting Style grants and the level-19 alternative feat path remain open. Mode
activation originally had no action cost in these fixtures; PRs #25–37 add
generic authored costs as recorded below. Existing reselect/switch semantics
remain. There is no overworld/sheet mode panel or end-early control. The
[source-carrier contract](../mechanics/source-benefit-carriers.md#modes-forms-and-exact-item-state)
owns the syntax and these limits. SRD feat work should stage complete source-backed
candidates and list missing operations before any promotion into loaded data.

Windows acceptance passed full logic and the selected 049/050/051/052, creation,
sheet-context and action-resource flows. That acceptance excluded 16 stale
normal-creation matrix assertions. The 2026-10-29 repair reproduced all 16 and
updated the pinned Barbarian/Wizard/Sorcerer/Ranger loadouts, exercised Wizard
spellbook/preparation and Paladin/Ranger style choices through the actual sheet,
and checked Artificer's intended absence. The Windows runner now passes the
matrix with zero failures, including all one-through-four-player journeys and
its nine class loadouts. This adds no slice or full integration-suite claim.
See [testing](../testing.md) for the bounded coverage; raw logs stay ignored.

### Ready assignments using existing building blocks

<a id="pr25-37-validation"></a>
#### PRs #25–37: reviewed subset and work remaining

PRs #25–37 are merged with the review repairs and accepted within the boundary
below. Acceptance of the bounded work does not require completing the remaining
scope. S-122 and S-155–S-158 add five accepted bounded implementations
(VS-139–VS-143); mode and reaction work continues existing slices. S-121 is
verified separately as VS-144 within the combat single-target save boundary;
its exploration and travel follow-ups remain open. The original requirements
and all listed follow-ups remain open.
Use the [created-actor contract](../mechanics/created-actors-and-placement.md)
and [mode contract](../mechanics/source-benefit-carriers.md#modes-forms-and-exact-item-state)
for executable syntax instead of the historical build reports.

| Area | Delivered subset | Still needs to be done; does not block this subset |
|---|---|---|
| <a id="vs-139"></a><a id="vs-140"></a><a id="vs-144"></a>S-121 / S-122 / S-155 | S-121 (VS-144): flat combat saves retain the captured roll, total and DC while the required exit settles before consequences; authored no-space results and conditional payment follow the final save once. Sanctuary and cast costs do not replay. The local-room spell host now binds actual room party coordinates, plane and grid; its highlighted map choice and cancel control resume through the same captured continuation, rechecking occupancy before consequences. S-122 (VS-139) and S-155 (VS-140): combat and room creation reserve and recheck complete size-based hex footprints. Mixed templates retain per-kind sizes, command and initiative policies; partial blocks reject the whole footprint. Persistent spell actors created in combat now capture their encounter cell on exit and restore it through exploration, later encounters and the allowed room checkpoint. Overworld random travel selects a legal tile on the travelers' represented plane; explicit unknown or illegal coordinates refuse without moving the party. Authored no-space refusal or spending creates no overlapping actor. | Item-projection controls are delivered in the [control continuation](#item-projection-controls); broader template parameter choices such as Find Familiar's creature type. Room creation adds no movement behavior or catalog conversions. |
| <a id="vs-141"></a>S-156 (VS-141) | Exact actor-ID command rows; authored per-order Action, Bonus Action, Magic action or free costs; range, ownership and affordability refusal; once-per-actor-per-owner-turn commands; Dodge/Attack and declared uncommanded defaults. | Additional orders, Reaction commands with their own trigger, real source-backed consumers. Legacy fallback costs/timing are compatibility behavior; new content must declare its own policy. |
| <a id="vs-142"></a><a id="vs-143"></a>S-157 / S-158 (VS-142/143) | Owner-turn, after-owner, independent and shared-count initiative. Exact-source groups use the owner's count or one group roll; each member retains its own turn, budgets and condition boundaries. Stable source/member ordering, per-count late-arrival deferral and encounter history prevent extra/replayed turns across removal or group rebuild. Owner state/control expiry overrides queued orders; living persistent sources survive loss of control. Hidden scheduling-only slots retain linked actors' defaults, condition ticks and source durations after owner removal; absent downed/dead owners receive one shared end-of-round anchor on encounter entry. Recovery/re-entry reuses the slot and round history. Saved sources re-enter encounters legally. | Broader autonomous orders/movement, hostile control conversion and catalog summon conversions. Group scope is one exact cast source; arbitrary cross-source grouping is unsupported. Live mid-combat tracker persistence is outside the supported save checkpoints. |
| Mode costs and controls | Declared activation/reselect/switch costs use the existing budget and preserve free undeclared fixtures. The local room panel uses the same state; authored activation time is exposed. | Catalog conversions, overworld/sheet panels, group-recipient choices and end-early controls. Campaign time passing for outside-combat activation remains partial; no clock advances. |
| Reaction triggers | Declared spell triggers and on-hit mode switches; confirmation rechecks live location, sight, turn, casting and target eligibility before payment. | Hellish Rebuke's actual cast permission; spell attacks, additional swings, opportunity attacks, areas, other damage sources and creature/monster reactors. After-hit triggers cannot alter the triggering attack; Shield retains its existing path. Area/creation/formula/spatial reaction hosts remain unsupported. |

The owner-removal continuation is covered by `CreatedActorSchedulingChecks` and
`created_actor_scheduling_flow`: removal before/during/after the owner's slot,
several actors and sources sharing it, downed/dead encounter entry, recovery and
re-entry, control expiry, concentration/source-duration cleanup, preserved next
actor work, and defeat with persistent summons. The source format and allowed
checkpoint boundary remain unchanged; no catalog conversion is claimed.

The shared-count continuation uses loaded renamed JSON consumers in
`SharedInitiativeChecks` and `shared_initiative_flow`: multiple members, separate
groups tied on a count, deterministic source/member order, distinct budgets and
condition ticks, death/source removal, late arrivals, active/empty-group rebuild,
settled-attack replay refusal and owner disconnect/resume. The production flow
also retains the removed owner's consumed anchor into the following round.
The [created-actor contract](../mechanics/created-actors-and-placement.md#exact-commands-and-turns)
defines source grouping, count closure and next-round admission.

Review regressions reproduce queued orders overriding expiry/death/incapacity,
unticked owner-turn conditions, summons preventing party defeat, projected-item
cleanup collisions, smaller material-capped records and invalid reaction payment.
Repairs also cover initial initiative ordering, chosen-template clearance, plane
context, stale remains and saved summon encounter entry. Windows logic and
production-control scenarios supply the acceptance checks; raw logs stay ignored.
Full Windows logic passed **5,672/0**, and all thirteen new 053–065 scenarios
passed. Separate-process SaveManager recovery retained exact actor IDs, injured
HP, control deadlines and a smaller material-capped mixed cast. Valid player-only
and party checkpoints passed preflight; malformed control deadlines refused in
both DTO paths. Existing owned-creature, created-undead and 052 mode-control
flows also passed. The older familiar-delivery check needed a real owned spell
grant/payment and slot-picker answer instead of a raw catalog command; unchanged
main reproduced its four original failures. This fixture repair preserves the
gameplay checks. No manual visual acceptance or catalog completion is implied.

<a id="conversion-batch-001"></a>

#### First Crown-focused content conversion batch — 2026-10-21

This is a ten-candidate content check, not additional engine slices. Authority:
[SRD 5.2.1](https://media.dndbeyond.com/compendium-images/srd/5.2/SRD_CC_v5.2.1.pdf),
with the selected Fighter/Barbarian reference views used to locate class clauses.
Promoted spells preserve IDs and class access in one curated manifest winner.
Incomplete replacement definitions remain outside loaded content; their existing
native paths stay in place. The source/operation map and drafts are ignored artifacts.

| Candidate | Result | Verified behavior or exact blocker; owning existing work and next acceptance check |
|---|---|---|
| Bless | Converted | Shared multi-target condition grant, paid Holy Symbol component, slot-scaled target cap and concentration. Existing bonus wiring now reaches Death Saves, preserves natural 1/20, and does not spend Indomitable on a Bless-converted success. Downed recipients are legal; dead recipients refuse. |
| Bane | Converted | Shared per-target CHA saves and penalties, sight, slot-scaled target count and source-owned concentration. Failed and successful recipients settle independently, including downed Characters. |
| Mass Healing Word | Converted | Shared selected-recipient healing, sight, six-target cap, Bonus Action, spellcasting modifier and upcast dice. First-recipient downed selection, actual-target visibility and prepayment recipient-cap checks reuse existing operations. |
| False Life | Blocked | SRD pp.73/129: Fiendish Vigor must maximize its free cast. That behavior remains an ID-specific native resolver branch; no existing permission-to-Temporary-HP dice transformation is connected. S-123/S-126/S-134/S-135: prove a renamed source's free cast grants 12 without rolling or spending a slot, alongside ordinary rolls/upcasting and keep-higher HP. Do not replace the native spell until both consumers work. |
| Shatter | Blocked | SRD p.161: the existing resolver already handles Construct save Disadvantage, but the shared field whitelist omits its parameter. The deeper gap is object delivery: the generic route chooses one object only on an otherwise empty cell and would roll a CON save. S-032/S-091/S-098/S-099: prove full damage to every eligible object, including several objects collocated with a creature, while excluding magical/worn/carried copies. Merely enabling the Construct field is insufficient. |
| Hellish Rebuke | Combat slice | SRD p.140: a visible creature within 60 feet causes settled damage. The combat weapon, single-target spell and initial area paths open the Reaction. See [Step 29](#step-29-off-turn-spells) for checks and host limits. |
| Ring of Protection | Blocked | SRD p.238 and attunement rules: AC plus saving throws and same-kind attunement must follow the exact worn/attuned copy. Saving bonuses and duplicate attunement still branch on the item ID; shared source benefits accept AC/speed only. S-049/S-050/S-203: a renamed item must grant both bonuses and enforce attunement without ID policy; test suppression/merging, transfer and checkpoint recovery. |
| Boots of Speed | Blocked | SRD p.214: doubling Speed, Opportunity Attack Disadvantage, ending/reactivating and ten cumulative minutes reset by Long Rest do not fit fixed additive mode benefits. S-050/S-064/S-091/S-103/S-179: prove a true toggle, changing base speed, pause/resume, exhaustion, worn/attuned ownership and rest recovery without restarting allowance. No partial boots definition is promoted. |
| Fighter: Second Wind | Blocked | SRD pp.47–48: healing activation, uses and rest recovery already use the common executor. The complete candidate still has native Tactical Mind resource and Tactical Shift feature-ID hooks. Preserve the original resource. S-006/S-094/S-126/S-146/S-179: renamed source and consumers must share expenditure/refund and Shift movement, with no extra action or recovery on reload. Existing common healing/recovery is verified, not counted as another conversion. |
| Barbarian: Fast Movement | Already generic | SRD p.29: existing `speed_bonus` plus `requires_no_heavy_armor` handles acquisition at level five and live equipment changes. Renamed feature identity retains behavior. No rewrite. |

The batch adds three shared spell definitions and no newly enabled spells.
Source ownership, costs and saved-record shapes stay on their existing paths;
native handlers remain for consumers not replaced here. No S-ID or verified-slice
count is added. S-121's combat save-exit host is now verified; S-122's item-projection controls are delivered in the [control continuation](#item-projection-controls); Batch 066 extends arrival placement to combat and local-room teleport (Misty Step, data-authored distance and sight) and forced-movement steps; Find Steed arrival, multi-target and planar teleports, and engulf/swallow escape exits (card 1c72; no host exists yet) remain PARTIAL in that branch. Batch 076 (#38 follow-up) checks every footprint cell against terrain and map bounds for forced-movement steps, including a start that already overlaps a creature (the escape allowance waives creature overlap only, never terrain); Find Steed arrival, multi-target/planar teleports and engulf/swallow exits are still PARTIAL. Batch 086 delivers Find Steed arrival: the whole Large footprint is checked through `PlacementRules` with data-authored range/no-space policy, refusals spend nothing, and a saved steed is recovered on a full-footprint space; exploration-mode steed occupancy, multi-target/planar teleports and engulf/swallow exits remain PARTIAL.

Acceptance checks: `ConversionBatch001Checks` and
`conversion_batch_001_flow`, the existing Mass Healing Word/effect-lifetime
controls, real SaveManager party/player-only preflight and separate-process
checkpoint recovery. Raw logs remain in `.artifacts/conversion-batch-001/` and
the runner's ignored test directories. The focused independent review checked
combat/recipient/payment wiring and saved-record compatibility. Full logic passed
5,717 checks with zero failures. All five affected live scenarios passed; the
effect-lifetime scenario passed separately after repairing its stale expectation
that the caster belongs in the external concentration-target list. A fresh
process recovered the same source with 47 seconds left and Second Wind still
spent, then expired the effect. A separate process also recovered the player-only
form of that actual checkpoint with the same assertions. Both saved DTOs passed
production preflight and rejected malformed durations before session mutation.

<a id="conversion-batch-002"></a>

#### Conversion Batch 002 — verified boundary (2026-10-22)

Keep the remaining S-122 placement hosts in the engine queue. This batch had four
fixed records: two native-to-shared replacements and two corrections to already
shared data. It adds no engine operations or slice completions.

| Record | Batch result | Verified boundary |
|---|---|---|
| Hold Monster | Converted | Shared failed-Wisdom-save paralysis, concentration, end-of-turn repeat saves, and one additional target per slot above level 5. Real picker verified independent failed/successful outcomes, one payment, exact-source cleanup and fresh-process recovery. |
| Circle of Death | Converted | Shared Sphere selection, Constitution save damage/half damage, upcast dice and reusable 500 GP black-pearl-powder component. Live cancellation, stale post-cancel answer, invalid center, mixed saves, one payment and retained component verified. |
| Cure Wounds | Corrected, already shared | Removed the imported Construct/Undead exclusions. Live casting revived a downed ally and paid one upcast slot/action; eligible Construct/Undead and dead-target handling checked. |
| Healing Word | Corrected, already shared | Removed the same imported exclusions. Live casting healed a visible ally with Bonus Action/slot payment; eligible Construct/Undead and dead-target handling checked. |

Authority: [SRD 5.2.1](https://media.dndbeyond.com/compendium-images/srd/5.2/SRD_CC_v5.2.1.pdf),
Circle of Death p.115, Cure Wounds p.121, Healing Word p.139 and Hold Monster
pp.140–141. The healing entries do not exclude Constructs or Undead.

Production inventory, captured before and after promotion: 362 spell IDs; 134
available both times; shared definitions increased from 15 to 17. Result: two
conversions (Hold Monster and Circle of Death), two corrections (Cure Wounds and
Healing Word), and zero newly enabled spells. Existing IDs and class lists remain
intact. Complete definitions and explicit manifest replacements live in
`data/core/spells/conversion_batch_002.json` and `data/content_manifest.json`.

Verified with the supported Windows Godot runner in serial isolated profiles:
production parse/boot, all spell logic checks, the real-control
`conversion_batch_002_flow`, renamed-ID production-loader and shared-operation
checks, and separate fresh processes loading both full-party and player-only
checkpoints. Both save DTOs passed production preflight. A focused independent
review found no shared combat or persistence defect.

Remaining limits: no object damage for Circle of Death; Circle's 60-foot area is
represented on the current hex grid; Hold Monster sight does not account for
terrain occlusion. Healing suppression and class-specific healing benefits were
not re-audited here. All four spells remain gameplay-partial, with full clause
audits open. These level-5/6 catalog records do not expand Crown's current
character-level 1–5 progression. No engine slice completion was added; retain
the existing S-122 placement hosts and six Batch 001 engine blockers in their
current assignments.

| Assignment | Owning slices | Concrete implementation and finish line |
|---|---|---|
| Form and equipment choices — delivered | S-163/S-164 | PRs #16/#19 complete the declared combat chooser. Do not reassign it. The ground-copy continuation below now covers persistent rooms and their encounters. |
| Exact target choices in existing controls — bounded delivery | S-127/S-168/S-169/S-196/S-210 | Accepted: exact tether escape/rescue/cut; authored weapon damage-type choices at activation or hit, per swing or explicitly per Attack action; exact compartment/content/socket/part selection in room and vessel-cargo controls. Reuse [attack profiles](../mechanics/attack-profiles.md) and [exact contents and parts](../mechanics/exact-contents-and-parts.md). Batch 087 adds Opportunity/Light/Nick/Cleave/created-creature turn choice hosts. Remaining (PARTIAL): S-156 commanded-actor and summon attack hosts, item-granted profiles, reach/mastery choices, worn/equipped hosts in the room selector, combat contents/parts controls and nested containers. |
| Remaining item measurements and roles — bounded delivery | S-032/S-196, supporting S-165 | Accepted: unknown physical facts through placement, take, inspection, projection and compartment checks; conservative legacy stamp recovery; declared room item-count capacity separate from the technical record limit; 47 additional [SRD weights](../mechanics/srd-item-weights.md). See [unknown measurements](../mechanics/unknown-measurements.md). Remaining: volume (65fc), room weight limits, carry/encumbrance totals, pack totals without double-counting, unaudited imported/tool/magic-item weights, staff focus roles and additional worn slots. Runtime/editor ownership remains unchanged. |
| Chosen feats and player mode/upgrade controls — bounded delivery | S-049/S-050/S-084/S-085/S-103/S-104 | PRs #21/#23 complete fixture-backed Origin/ASI feat acquisition and combat controls within the acceptance above. Next work is backgrounds/grants, missing feat prerequisites and ability benefits, and source-backed content staging. PRs #25–37 add the generic authored action costs; real mode content still needs conversion. Reuse existing ownership, controls and pools; do not reassign the completed wiring or promote incomplete feat shells. |
| Upgrade consumers beyond modes — bounded delivery | S-084/S-085, reusing S-039/S-021/S-146 | Accepted: owned exclusive Extra Attack counts and unarmored base-AC alternatives, removal/reversion and checkpoint recovery. Switching never refunds or adds swings to the current Attack action; a new action uses the new total. See [attack and AC upgrades](../mechanics/attack-and-ac-upgrades.md). Remaining: source-backed class/item conversions, choosing among all base-AC sources (including Mage Armor), armored formulas and reach/mastery consumers. Only the first unarmored-defense consumer is supported. Mid-combat saves remain outside allowed checkpoints. |
| Maximum-HP rules on monster records — bounded delivery | S-130/S-131 | Accepted: shared-spell grants on monster records, exact source removal, clamps and zero-maximum death; explicit combine/accumulate policies for new definitions; strongest request then newest tie within the declared rule identity; net-growth current-HP increases and legacy records. See [monster maximum HP](../mechanics/monster-max-hp-sources.md). Remaining: monster periodic/cure event producers and monster attacks applying these sources to monsters; broader source-backed conversions. Monster records are not saved mid-encounter; no new checkpoint was added. |
| Enforce item degradation and remaining properties — bounded delivery | S-060/S-203 | Accepted: exact-copy keep/loss through magical-property consumers, weapon attack/damage bonuses, declared destroy/degrade/nonmagical outcomes, independent copies and allowed checkpoint recovery. Missing legacy charges initialize only under the explicit data policy, including contained/attached and room-picked-up copies; existing zero charges never refill. See [last-charge properties](../mechanics/last-charge-property-loss.md). Remaining: complete staff conversions (Power class-restricted attunement, spells, saves/spell attacks, Retributive Strike and d20=20 regain; Striking per-hit spend), dice-shaped dawn recovery, ending existing attunement after all magic is lost, exact hand selection between identical equipped weapons, projection with aftermath, and native wand conversion. Staff data remains partial. |
| Explicit death/destruction without damage — bounded delivery | S-119, consuming S-043/S-117 | Accepted: authored creature death/destruction independent of damage, current-HP eligibility, at-zero policy, exact cause/remains and repeat refusal; declared above-limit damage fallback (Power Word Kill) and separate unattended nonmagical object destruction through existing world cleanup. See [explicit death](../mechanics/explicit-death.md). Remaining: successors/replacements and Death Ward instant-death negation, magical or worn/carried object destruction, other fallback triggers, pending damage choices inside ordered/combined fallback effects, native Disintegrate conversion and full multi-target interaction coverage. Follow the existing damage/death hook limits rather than assuming every death-producing route is complete. |
| Work eligibility at an actual location — bounded delivery | S-066 | Accepted: exact represented room start cell, helper proximity and incapacitation at start/join/accrual, authored keep/reset interruption across long clock jumps and allowed reload; a paused absence resets only past the declared limit, including a late return. See [work sites](../mechanics/work-sites.md). Remaining: overworld/travel location hosts, movement within one clock jump, combat positions and room-object sites. Wait 8 hours only advances the campaign clock; it is not a rest and has no hostile-room gate. |
| Linked-copy loss reasons — bounded delivery | S-162 | Accepted: give/stow/drop/sale/destruction/projection causes at exact-copy removal; only declared causes dispose linked mates; legacy any-loss behavior remains. Consumption, fuel, components and item payment use destruction. See [linked removal causes](../mechanics/linked-removal-causes.md). Remaining: bonded copies in carried containers (currently refused), bonded attachments (refused), live projection-disposal scenario and source-backed trigger clauses. A separate consume cause is deferred until content needs it. |

<a id="pr38-56-validation"></a>

### PR38–56 review boundary and remaining work

The ten initial integrations (Batches 066–075), scenario triage (#48), and
follow-up rulings (Batches 076–083) are accepted only within the delivered
boundaries in the assignment table above. No whole-slice completion or catalog
readiness is inferred from these fixtures; slice counts stay unchanged.
The existing roadmap and broader queue still choose the next work.

Merge review adds the Windows-runner registration missing from these branches:
selecting a new flow also runs its reload in a fresh process against the same
isolated profile. Selecting a reload prepares its flow first. The Linux triage's
nine isolated-reload failures were missing-input failures, not evidence of lost
saves. Windows results and merge repairs are recorded in the final PR description.

The dated triage is a baseline
inventory, not a current all-green claim. Its remaining work is:

- R1 and representative R2/R3 fixture repairs are delivered in #57; see the
  [PR57–60 boundary](#pr57-60-validation). Production component and permission
  validation stays enforced. Barkskin's repaired fixture passes; this does not
  establish the old sweep's suspected duplicate-record diagnosis.
- R9's multi-target Heroism/Enhance Ability investigation is resolved by the
  fixture repairs below. Continue Bard's decline-standing prompt, aura suppression exit, Identify's magic-item target,
  local-room movement modes/uphill cost, next-melee typed-grant consumption,
  the P1 repeated damage-request settlement and wizard free-cast context.
- R4–R6's round-field typo and stale asynchronous combat callbacks receive narrow
  merge repairs; this does not certify all encounter scheduling or old scenarios.
- Startup-only Linux hangs passed their single rerun. Reproduce them on the
  supported runner before treating them as gameplay failures. Full-sweep counts
  remain tied to the dated commits and platform in the report.

<a id="pr57-60-validation"></a>

### PR57–60 review boundary and the original four-job queue

PRs #57–60 deliver Batches 084–087 within the following boundaries. Review repairs
are carried on #60's final stack head. These extend accepted hosts and provide a
partial S-140 implementation; they add no whole-slice completions. Counts remain
**151 accepted / 75 remaining**. They do not certify the whole scenario inventory
or convert additional catalog content.

| Original job | Delivered and reviewed | Open work |
|---|---|---|
| 1. Stale scenario fixtures (#57) | Explicit two-monster setups; legal component pouch/free-hand setup; class-owned spell choices and permissioned HUD rows, with a missing row failing instead of casting a raw record. Supported Windows checks cover the repaired representatives. No game rule was weakened. | Other fixture ownership/content errors remain for supported-runner reproduction: the prior review found a missing Fireball menu row in `fire_area_object_ignition_flow` and an illegal Ranger Charm Person choice in `ranger_natures_veil_blindsight`. Investigate the gameplay failures below separately. The old Linux sweep and isolated-reload failures are historical evidence, not current Windows failures. |
| 2. Cast-local transformations, S-126/S-140 (#58) | Permissioned player HUD casts capture range, V/S component removal, school and Action/Bonus Action changes without catalog mutation. Compatible changes apply once; both timing directions use the transformed budget even after the original budget is spent. Wand activation now copies its catalog record. See [attack profiles](../mechanics/attack-profiles.md). | S-141 duration/concentration and created-actor parameters; costed profiles; reaction, exploration, AI and item-activation hosts; Material removal and native Metamagic conversion. The profile itself is free; its cast pays once. |
| 3. Find Steed arrival, S-121/S-122 (#59) | Chosen combat arrival checks the whole Large footprint before payment. Blocked/stale destinations and cancellation spend nothing; success pays once. Unmounted recovery chooses a legal footprint; mounted recovery permits its rider while refusing terrain/other bodies. Allowed save/load and paired fresh-process recovery retain the steed. See [placement](../mechanics/created-actors-and-placement.md). | Exploration steed occupancy remains center-based; room-stored-position fallback lacks a direct scenario; broader travel, multi-target and planar arrivals remain. Sized summoned arrivals reject automatic placement and paid no-space policies at load. A hypothetical failure after payment still retains the spent slot. |
| 4. Additional damage-choice routes, S-127 (#60) | Activation/hit choices reach Opportunity, Light/off-hand, Nick, Cleave and legacy created-creature turn attacks. Only Nick carries an Attack-action pick. Routes retain their own budgets; stale creature actions/turns/orders refuse before damage, and successful creature attacks spend their Action before hit settlement. See [attack profiles](../mechanics/attack-profiles.md). | S-156 commanded actors, other summon/monster attacks, item-granted profiles and reach/mastery choices. Dismissing the legacy creature menu ends that automatic turn with no attack; its Action remains unspent, with no retry or automatic Dodge added. |

The multi-target Heroism/Enhance Ability investigation found stale fixture
counts: both recipients retain one exact source, while the caster is deliberately
excluded from its own live target-reference list. Supported Windows scenarios
verify both benefits, once-only payment and exact cleanup after repairing those
assertions; no runtime concentration repair was needed.

The next fixture/gameplay investigation remains Bard's decline-standing prompt, aura exit,
Identify targeting, local-room movement modes/uphill costs, typed next-melee-hit
grant consumption, repeated P1 damage-request settlement and Wizard free-cast
context. These are separate from the repaired assignments; causes and current
pass/fail status require focused supported-runner reproduction. For new engine
work, continue the remaining [S-141 hosts](#cast-lifetime-continuation) or another explicit remaining host above rather than
rebuilding the four delivered subsets. Waterborne travel, vessel encounter
transfer, broader travel and source-backed content conversions remain separate.

Every runtime continuation retains the original closing requirement: real
input-path proof; focused independent review for shared combat/persistence;
fresh-process recovery when durable state changes; and an updated mechanics
contract plus slice boundary. Keep native paths until replacements cover their
actual content. The focused reviewer found no further blockers after the timing,
creature-budget/staleness and mounted-footprint repairs.

<a id="item-projection-controls"></a>

### Exact item projection/bond player controls — S-161/S-165/S-122 continuation

Combat Features and local-room controls now expose applicable item Bond/Release
and Project/Dismiss offers through existing `BondRules`, `ItemProjectionRules`,
exact-copy inventory and placement APIs. Full stable identities distinguish
identically named copies and forms. Source-declared bond requirements, item
attunement, held/unequipped eligibility, exact charges, action budgets and live
destinations are checked again before commitment. Cancel, closed/superseded
choices, stale ownership/forms, occupied destinations and unaffordable costs
refuse without payment. Authored automatic/chosen placement and explicit paid
no-space outcomes reuse S-122's failure policy. Dismissal uses S-166 legal return,
including the original copy and nested contents on room ground when the bag is full.

`item_lifecycle_controls_flow` drives the actual room buttons and combat Features
popups, including Godot's hide-before-selection ordering, two identical copies,
a world-origin source ID, cancellation, lost attunement/ownership, occupied
space, action/charge exhaustion, renamed definitions, automatic placement,
no-space costs and independent dismissal. An allowed checkpoint and fresh
process recover a living projected copy and a returned ground copy with spent
charges, nested contents and bonds intact. The existing item-return and room
creation checks retain their separate boundaries. No slice count is added.

This continuation covers single-cell item actors in combat and persistent rooms.
Actor-target bonds, charged projections with last-charge aftermath, broader vessel hosts,
cargo, containment and catalog conversion remain outside it. Room activation
spends charges without initiative budgets or campaign-clock advancement.

### Building blocks and where they fit

| Building block | Existing slices and prerequisites | Smallest useful delivery and what it unlocks |
|---|---|---|
| Legal placement before final settlement | S-121 after S-033/S-043; S-122 adds S-135; S-155 adds S-154 | Combat save-exit settlement is verified in VS-144. Combat and local-room creation controls reuse `PlacementRules` and `PhysicalFactsRules`; full size-based footprints and mixed-size per-kind factories are verified. Teleport arrival and forced-movement steps reuse the same rules (Batch 066); Find Steed arrival is delivered (Batch 086); continue with multi-target/planar arrival and exploration-mode steed occupancy (PARTIAL); item-projection controls are delivered in the [control continuation](#item-projection-controls). S-166 now supplies authored exact-copy returns and their no-space policy. Do not rebuild the delivered combat picker. |
| Created-actor commands, turns and control expiry | S-156 after S-154/S-026; S-157 then S-158 | Exact commands, costs, owner-turn/after-owner/independent/shared-count timings and declared owner/control defaults, including owner removal and unavailable-owner encounter entry, are delivered in the [PR25–37 boundary](#pr25-37-validation). Continue additional orders/autonomous movement and source-backed consumers. Reuse the existing identities/budgets. Animate Objects remains a separate complete conversion. |
| Located source-end continuation and world outcomes | S-086/S-087/S-120; reuse S-034/S-072/S-148/S-149; placement as needed | [VS-145](#located-source-end-continuation) delivers captured end events for shared spells and self activation modes, declared delayed heal/loose-object/entry-damage-area children, room controls, actual room/combat entry damage and checkpoint recovery without replay. Continue exact item/actor end producers, other object/hazard kinds and selected crossing/turn scopes separately; actor successors also consume command/initiative support. Do not replace the existing room/area/child owners with a general world framework. |
| Ground equipment keeps its exact copies | S-164 continuation after placement; reuse S-049 and existing room-copy transactions | Implemented for persistent rooms and their encounters: selected exact copies use shared room placement payloads, batched inventory removal and encounter-to-room capture at the actor's position. Preflight covers the whole transfer and pending ground capacity; contents, attachments, charges, curses and source links remain on the copy. Full-backpack, multi-copy, linked-loss, destruction/pickup, unchanged merged/worn and checkpoint recovery checks are `FormEquipmentGroundChecks` and `form_equipment_ground_flow` (with fresh-process recovery). Reversion neither recreates nor reclaims any dropped copy. Encounters without a captured persistent room refuse nonempty drops before costs; no new checkpoint or native Wild Shape conversion is claimed. |
| One source, several tether recipients; independent object anchors | S-144 plus S-168/S-169; object anchors consume the located-world-record work | [Tether groups](#character-tether-groups) retain distinct relations under one cast and payment. Character anchors keep their existing concentration lifetime; object anchors use stable room object ID/location/plane/HP and their declared spell duration. Exact escape/rescue/cut, per-anchor movement/destruction, stale rescue and supported checkpoint recovery are verified. |
| Item-form return, containment and vessels | S-166 verified in VS-146; S-170 verified in VS-148; S-171 verified in VS-149; S-172 verified in VS-150; S-167 verified in VS-151 | [Exact item-form return](#exact-item-form-return) declares HP reset, overflow, original destruction and legal bag/ground return, including full-inventory and blocked-return recovery. Actual capacity, admission/inspection and internal/external location are verified in [VS-148](#containment-occupancy). Internal harm/targeting and escape/rescue now use explicit eligibility and deferred release in [VS-149](#containment-internal-interactions). Moving containers and legal release are verified in [VS-150](#containment-movement-release). [VS-151](#projected-vessel-contents) carries exact cargo and real passengers through persistent-room movement, separate reversion/dismissal/destruction policies and legal retained/released endings. Inventory compartments never hold creatures. Waterborne/general travel, encounter transfer and source-backed catalog conversion remain separate. |
| Invocation-local profile and casting changes | S-126/S-127; S-140 after S-134/S-126; S-141 adds S-154 | Bounded player HUD range/components/school/timing changes and the additional attack-choice routes are delivered in the [PR57–60 boundary](#pr57-60-validation). The [condition lifetime continuation](#cast-lifetime-continuation) supplies captured duration/concentration for flat shared condition casts. Continue other lifetime owners/hosts, created-actor parameters, costed profiles and weapon reach/mastery. Apply changes at the proper selection/roll/lifetime stage to one invocation, not the catalog. Creature changes use S-154's template. Prove qualifying and unrelated casts side by side, compatible sources, later choices and no catalog mutation. Placement is a dependency only when the consumer creates or moves something. |

<a id="cxm-55-retained-forms"></a>

### Step 23 / CXM-55 retained forms

The production Druid catalog carries all 39/46 individual SRD choices for
levels 2/4 and all 24 normal familiar templates. The live feature shares the
retained-body snapshot, placement check and exact-copy equipment routes.
`step23_checks.gd` exercises CR/type/Fly filtering, four/six learned slots,
a one-per-Long-Rest replacement, fit refusals, Moonbeam exit, and save/load at
the dungeon entrance and in the overworld. They cover both active and reverted
forms, party/seat identity and exact inventory/ground records. The existing
Step 23 logic checks pass. In the 2026-12-04 playtest a level-5 Druid used the
combat menu to become a learned Wolf, gained 5 Temporary Hit Points and 40-foot
Speed, and returned to normal form and 30-foot Speed the next turn. Both changes
spent the Bonus Action. Learning and replacing forms, equipment choices, and
active-form checkpoint recovery still need playtest. See
[Druid rules](../mechanics/druid-2024.md) for the equipment policy.

Remaining work in this assignment:

- Beast-specific actions and traits still need individual execution where the
  current attack/rider hosts cannot express them. This includes Swallow,
  Constrict, recharge and reactive attacks, and action-specific Multiattack.
  Breathing facts are staged for the environmental host. Higher-level form
  catalog completeness and held swarm adjudication remain open.
- Imp and Quasit familiar Shape-Shift choices change their printed Speeds only
  and store the selected form on the owner bond. Autonomous enemy use remains
  open. Wild Companion uses the same Beast records with its own Fey lifetime.
- Gaseous Form and Alter Self Natural Weapons use source-owned Moonbeam
  reversion. Gaseous Form still needs space sharing, narrow-gap and object-use
  restrictions, and voluntary ending. Alter Self still needs Aquatic
  Adaptation, appearance and switching options.
- Enlarge/Reduce retains its existing shared size/roll/damage effects.
  Equipment and object scaling plus cramped-space behavior are open.
  Goliath Large Form still needs a live species grant and its timed size fit.
  Meld into Stone still needs a live stone host, entry and forced expulsion.

<a id="cast-lifetime-continuation"></a>

### Cast-local condition duration/concentration — S-141 continuation

The permissioned player HUD path accepts `attack_profile.replace.duration_seconds`
(1–86400 whole seconds) and `replace.concentration` (Boolean) for flat shared
spells whose effects are only timed condition grants. Compatible profiles
combine once with first-replacement precedence and no catalog mutation. Pending
lifetime sources are rechecked before costs; cancellation/staleness preserves
existing concentration, resources and grants. Captured source lifetimes drive
combat ticks, campaign expiry and exact-source cleanup after later feature loss.

`CastLifetimeChecks`, `cast_lifetime_flow` and its fresh-process
`cast_lifetime_reload` cover validation, renamed definitions, unchanged unrelated
casts, real menu/target controls, once-only payment, concentration replacement,
elapsed full-party/player-only checkpoints and continued expiry without replay.
Malformed duration/flag fields refuse production save preflight on both DTO paths.
This does not add broader source/concentration cross-link tamper guarantees.
See [attack profiles](../mechanics/attack-profiles.md#cast-local-condition-lifetimes-s-141-continuation).

CXM-19 (2026-11-29) moves Guiding Bolt and Divine Favor to shared data with a
consumable `guided` marker and `holder_weapon_damage_rider`. It removes their
per-ID resolver, record and attack branches and makes `target.marked_by_actor` read
any rider mark, so Hex qualifies. `RiderChecks` covers both spells, legacy markers,
nonstacking and mark ownership. Sneak Attack stays on its `sneak_attack` feature
effect, which isn't keyed to a class ID. Monster attack rolls don't consume `guided` yet.

CXM-58 (2026-11-29) puts every core class's prepared-spell replacement cadence in its
spellcasting data (`replacement`, `replacement_count`); Long Rest and the primary chooser read it,
so Druid re-prepares and Paladin/Ranger swap one spell after a Long Rest. `SpellPreparationChecks`
covers declarations, Druid/Paladin/Bard windows and legacy-save loading. Core classes still use the
primary chooser; separate repertoires still wait.

**Level-up parity (2026-12-07).** Seats level through the sheet's picker
(`MulticlassRules.advance_level`); companions through `Character.level_up()`.
The picker skipped the per-class bookkeeping, so picker seats got no sorcery or
focus points, no Metamagic picks, one Warlock invocation instead of five, and
resource pools (Rage, Lay on Hands, Second Wind) that didn't grow until a rest.
Both paths now share `Character.apply_class_level_gain()`. Sorcerer Metamagic,
Warlock invocations/arcanum, Dark One's Blessing and Monk focus read their own
class level instead of the first class or total level, in play and in save
validation (a Warlock 1 / Fighter 1 used to fail the save check).
`LevelUpParityChecks` covers single-class parity 1→5 and the multiclass cases.

CXM-21 (2026-11-29) moves native concentration lifetimes onto the same rule:
one captured round count from the actual cast, one generic combat tick, the
paid `cast_level` on every concentration record, and native zones reading that
value (Antilife Shell now lasts its hour; Extended Spell now reaches every native
concentration zone). `CastLifetimeChecks` covers capture, managed skip, zone
read-back and the ten-round tick. Campaign-clock aging and saving of unmanaged
concentration remain open; see [attack profiles](../mechanics/attack-profiles.md#native-concentration-lifetimes-cxm-21).

S-141 remains **partial**, with no accepted-count change. Source-benefit carriers
still enforce catalog-bound lifetimes; native, ordered, area, tether, projection
and summon owners refuse lifetime changes here. Created-actor parameters,
additional hosts, costed profiles and source-backed catalog conversions remain
open. Existing Extended Spell's duration calculation composes with a transformed
condition invocation; native Metamagic player-flow migration remains separate.

### Character and object tether groups — VS-147

<a id="vs-147"></a><a id="character-tether-groups"></a>

S-144's bounded Character-anchor continuation extends S-168/S-169. Shared
`bind_tether` definitions use the existing combat target controls, retain one
invocation/cast payment, settle independent initial saves and keep distinct
victim/relation identities beneath the original concentration source. Escape,
rescue checks and damage name the exact relation; releasing one recipient keeps
siblings' condition, HP and original remaining lifetime. Combat and room controls
offer exact choices where needed, and stale/foreign/parent-only selections
refuse before their action/time/damage. Source/concentration end cleans the
remaining group once. Encounter cleanup removes monster relations while keeping
persistent Character siblings saveable.

`TetherGroupChecks` covers paired and renamed shared fixtures, mixed initial
saves in either order, exact escape/rescue/damage/range release, external
recipient-source loss, repeated parent cleanup, malformed identities/HP/DC,
legacy source-keyed records and mixed Character/monster encounter cleanup.
`tether_group_flow` drives the actual two-pick cast and action/slot payment,
ambiguous combat escape/rescue and room stale/cut selectors, full-group save/load
and partial-group checkpoint. Its separate process restores original source,
remaining relation/HP/time and once-spent slot, retains the released victim's
absence, rejects stale/parent selection and cleans the recovered group once.
Object-anchor checks bind several victims across two existing room records, prove
no caster concentration dependency, move one anchor while preserving its sibling,
destroy another through the room strike control, reject a stale rescue choice,
and recover both object and Character relations in a fresh process.

The full logic suite and existing Batch 045/046 control scenarios remain green.

Verified boundary: Character and independent object anchors, existing
`restrained` condition, declared capacity 1–4 (two-recipient proof), exact
escape/rescue/melee cut routes, object location/plane/HP/movement/destruction
and existing checkpoints. Multi-recipient casting uses the combat host; room
casting retains its existing single-target entry point. Generic extensions of
other cast families, alternate origins and catalog conversion remain separate.
The [authoring contract](../mechanics/tethers.md) owns syntax and runtime APIs.

<a id="exact-item-form-return"></a>

### Exact item-form return — VS-146

S-166 is verified for one exact item copy projected into a single-cell actor.
Neutral and renamed JSON definitions declare full/preserved form HP, discarded
or original-copy overflow, independent voluntary/zero-HP return or destruction,
bag/ground priority and deferred no-space behavior. Production damage captures
overflow after temporary HP and zero-HP replacement; legal placement reuses
S-121 reservation/confirmation before transferring the original copy. A blocked
voluntary end keeps the live form. A blocked lethal return retains its exact
copy, settled original HP and captured room/plane/location, without damage replay.
Repeated and stale-activation ending callbacks preserve independent identical
forms and unrelated linked mates. Existing projection saves, dawn recovery and
native damage/inventory consumers retain their paths.

The supported Windows Godot checks exercise voluntary ending, lethal native
monster damage, overflow, declared original destruction, full backpack, blocked
ground, repeated callbacks and independent injured identical copies. Actual
safe saves and a fresh process recover both pending returns and save-time returns
into a dormant room, preserving exact ownership without replay. Pending DTO
validation reuses inventory, nested-copy and global ownership checks.

The [authoring contract](../mechanics/created-actors-and-placement.md#exact-item-form-return)
owns supported fields. Ground return requires a represented persistent room and
a distinct nearby cell, excluding the ending cell; unavailable ground defers.
Creature containment, passengers, vessel movement and catalog conversions remain
separate work; the [control continuation](#item-projection-controls) now exposes
supported item forms. This verifies S-166,
with the vessel extension verified separately in [VS-151](#projected-vessel-contents). S-170 occupancy is verified
separately in [VS-148](#containment-occupancy), with internal behavior in
[VS-149](#containment-internal-interactions); moving containers/legal release are verified in [VS-150](#containment-movement-release).

<a id="located-source-end-continuation"></a>

### Borrowed senses and cast origins

Step 25 / CXM-38 covers Find Familiar, Gaze of Two Minds and a room-cast
Clairvoyance sensor. The Godot logic playthrough exercises the existing combat
and room controls with the bodies on opposite sides of a wall or shut door.
It checks both distance boundaries, separate own-space and relay targeting,
same-plane eligibility, upkeep and source-specific expiry, and the familiar
Reaction and spell payment at commitment. The room checks cover matching eye and
horn, a fixed position, a sense switch and concentration-owned record recovery.
See [perception](../mechanics/perception.md#borrowed-senses-and-cast-origin) for
the authoring fields and supported hosts. The 2026-12-04 playtest placed a
sight-mode Clairvoyance sensor through Ashvale's closed temple door, finished
the ten-minute cast and looked through it from the Wizard's original position.
Familiar and Gaze combat relays, hearing mode and checkpoint recovery still need
playtest.

<a id="step-26-combat-movement"></a>

### Step 26 combat movement

CXM-25 and CXM-26 have a bounded combat delivery. The actual picker covers
fallback movement, crawl, stand, running and standing jumps, and Jump's
per-turn payment. Monster movement queries legal ground steps before choosing
an action. Shared Whispers resolves on either side of combat. The checks
exercise a safe detour, a blocked no-exit case, the recipient Reaction, OA
eligibility, a protected half-Speed move, a stale post-hit destination and
forced hazard entry. In the 2026-12-04 playtest a Monk selected Long Jump in the
combat movement picker, landed one hex away for one hex of movement and
provoked an Opportunity Attack when leaving the Goblin's reach. Other combat
movement modes, granted and forced moves still need playtest.

See [movement](../mechanics/physical-facts-space-and-movement.md#combat-movement-and-grants-step-26)
for route and settlement rules and the [assignments](crown-engine-mapping/assignments.md#cxm-25--fallback-movement-and-actual-jumps-move)
for remaining consumers. This verifies the bounded host and does not change
the broader S-183, S-239, S-241 or S-269 acceptance counts.

### Located source-end continuation — VS-145

S-086 now captures exact source/producer/recipient, reason/cause and final
plane/room/hex/elevation/altitude before grants are removed, projections revert
or created actors are removed. Shared spells, self activation modes, exact item
copies and created actors use the same final-event publication. S-087 runs declared ordered
healing, loose room objects and entry-damage areas from those captured events,
including campaign delays, skip/stop child cancellation and resumed siblings.
S-120 adds this bounded actual object/hazard branch; it does not certify all
actor/source death and destruction producers.

`LocatedSourceEndChecks` covers reason selection, delayed observation after
movement/plane changes, source cleanup, object damage, wrong-plane entry caps,
retry after room capacity failure, malformed checkpoints, upgraded mode end
predicates, reacquisition identities and active/dormant snapshot replay.
`located_source_end_flow` also checks loaded neutral and renamed item/actor
producers, two identical projected copies, separate created actors, repeated
death callbacks, expiry/dismissal/death reason selection, source cleanup and
delayed children after movement. Exact identities and producers validate in the
room save DTO; the fresh-process probe restores completed receipts and a waiting
timer, then settles its child once at the captured origin. Existing controls
exercise saved hazards through `CombatSpellZones` and capture a Character's live
combat position independently of a stale room checkpoint position.

The fixtures prove those producers without catalog conversion. Rest/group modes,
unrepresented ending locations and combat choice controls remain open. Item
forms do not yet declare automatic expiry timers; callers can publish the exact
`expired` end reason. Hazards are flat typed damage
on outside-to-inside entry with a per-creature lifetime cap; crossing, appearance,
teleport arrival and turn scopes are not covered. Object kinds beyond `loose`
and hazard kinds beyond `entry_damage` were outside that delivery. S-184 adds
[declared spatial damage policies](#spatial-trigger-scopes) alongside it.
No catalog conversion is claimed.
Waiting timers/completed children are durable; unresolved decisions do not gain
checkpoint permission. [Authoring contract](../mechanics/source-end-rules.md#located-end-continuations).

### Recent continuation acceptance — 2026-10-23

Accepted within the boundaries above: combat save-exit placement (S-121), room
creation (S-122/S-155), created-actor scheduling/shared counts (S-157/S-158), exact
item controls (S-161/S-165), equipment ground drops (S-164), item-form return
(S-166), located aftermath (S-086/S-087/S-120), Character/object tether groups
(S-144/S-168/S-169), and Conversion Batches 001/002. No additional slice count.

Review repaired timed independent/rolled-group sources stopping their expiry
clock after owner removal or unavailable-owner entry. Their retained caster
clock does not change creature initiative. Room map clicks now wait for factory
confirmation, and switching actors cancels pending creation without payment.
The tether recovery scenario now suppresses only the load's scene transition,
keeping the real checkpoint guards enabled; it exits cleanly instead of tearing
down its own remaining controls. Conversion recovery modes now run automatically
through the supported runner. One focused independent reviewer checked the
combat/persistence paths and the final repairs.

Verification: supported Windows Godot parse/boot, full logic (5,910 passed),
13 affected/adjacent integration scenarios and nine fresh-process recovery checks,
plus documentation links/count consistency. No blocking defect remains in this
delivered subset. This continuation now captures persistent combat-created
summons into the room and restores their positions through exploration,
subsequent encounters and a fresh-process checkpoint. Remaining limits include
general-travel save exits, broader general-travel arrival, other
aftermath producers and full catalog/SRD clause audits.
No manual visual playtest,
mid-combat checkpoint or whole-campaign readiness is implied.

### Acceptance review — 2026-10-24

The current working-tree continuations of S-121/S-122, S-033/S-122/S-155,
S-086/S-087/S-120 and S-168/S-169 are accepted within their documented hosts.
This review adds no slice count. It repairs ordinary room healing/buff casts
being sent to the exit-only entry point, abandoned room exit choices, Large
save exits checking only their center cell, and malformed explicit travel
destinations falling back to random arrival.

Object tethers now select and enforce range against live combat positions.
SaveManager validates their relations against the complete world DTO before
replacing the session, rejecting missing/foreign/copied anchors and malformed
numeric fields. Deferred lethal item returns retain their captured end origin
and time through reload and room changes; stale created-actor callbacks cannot
publish a second end after their parent source is gone. A focused independent
review covered these shared combat and persistence repairs.

Verification: supported Windows Godot parse/boot and full logic **5,941 passed,
zero failed**; **10 affected/adjacent integration scenarios and five fresh-process
recovery checks passed** through the supported runner. Documentation links and
diff whitespace pass.

Nonblocking limits: S-121 remains flat single-target numeric saves in combat
and local rooms; general-travel exits and broader arrival hosts remain open.
Creation and required exits enforce size-based footprints, while ordinary
movement retains single-cell occupancy. Located children retain their existing
bounded object/hazard kinds and require unique represented room IDs across
dungeons; general world addressing remains outside this continuation. Tether
group casting uses combat controls; room casting remains single-target. These
checks certify no additional catalog conversion or whole-campaign readiness.

<a id="vs-148"></a>
<a id="containment-occupancy"></a>

### Actual containment occupancy and capacity

S-170 is verified through `containment_flow` and its separate-process recovery
probe. Neutral/renamed JSON policies declare actual Character and object
containers, allowed body kinds/sizes/types and count capacity. Room controls
admit and inspect exact occupants, including multiple occupants, equal-name
independent containers and loose objects holding exact gear copies. Carried
gear retains its creature owner. Inventory compartments do not grant creature
containment.

Admission rechecks actual body instances, actor, capacity and legal represented
locations before appending one relationship. Cancelled, repeated, switched,
replaced or stale choices refuse. Runtime and save preflight reject duplicate
occupancy and cycles. Internal bodies expose their parent rather than a room
position; shared physical/source-anchor queries and space occupancy do not use
their remembered entry cells as external locations.

Both full-party and player-only DTO paths preserve the exact graph, capacities
and gear through the existing entrance checkpoint and a fresh process. Recovery
reopens the actual room controls and inspects occupants, then re-saves/reloads
without replaying admission or copying gear, including an occupant downed after
entry. Malformed identities, capacities,
conflicting body representations and a party represented in another room refuse
before session replacement. Focused independent review repaired stale-choice,
entry-cell, object-damage, travel and DTO-validation bypasses.

This is a persistent-room Character/object host with count capacity. No catalog
conversion, encounter admission, standalone space container, weight/volume/air
model, release placement or occupied-container movement is claimed by S-170.
[VS-149](#containment-internal-interactions) adds internal harm/targeting and
escape/rescue. While occupancy exists, the room exposes admission, inspection,
those bounded interactions and uninvolved-character movement. [VS-150](#containment-movement-release) adds container movement, represented room travel and legal release. Encounter transfer and air remain separate; [VS-151](#projected-vessel-contents) extends this graph to room vessels. See the [authoring contract](../mechanics/containment.md).

<a id="vs-149"></a>
<a id="containment-internal-interactions"></a>
### Internal containment harm, eligibility and escape/rescue

S-171 extends delivered Character/object occupancy with authored periodic typed
damage, explicit individual target routes, and STR/DEX escape/rescue checks.
Both effect and container must allow an internal/external crossing; internal
location does not grant ordinary external attack/spell eligibility. External
area-step recipients exclude internal bodies. Neutral/renamed JSON definitions
use the same shared spell, damage, check and source machinery.

`containment_harm_flow` proves internal and external effects together, exact
selection between two equal-name occupants, distinct occupant/container/rescuer
identities, stale/cancelled/repeated confirmation refusal before time/slot costs,
repeated damage settlement, object and creature container loss, and preservation
of exact bodies/gear. Focused independent review repaired secondary-recipient,
self-area, cloned-object, source-validation and damage-history gaps.

Escape, rescue and destruction share the release request path. Successful checks
report settlement deferred and retain the exact occupant relationship and
receipt. Pending rows do not reroll, pay again or continue internal harm.
Destroyed containers remain represented until legal release exists; repeated
cleanup preserves prior escape/rescue reasons. The fresh-process probe restores
both active timers and pending releases through full-party and player-only
entrance checkpoints, reopens controls, resaves/reloads and continues active harm
once without replaying completed work. Malformed source/timer/release DTOs refuse
before session replacement.

This is a persistent-room host for individual flat effects and count-capacity
bodies. Nested boundary crossings, internal ordered/area/placement effects,
encounter transfer, air and catalog conversion remain open. Room vessels extend this graph in [VS-151](#projected-vessel-contents).
[VS-150](#containment-movement-release) extends this receipt path with legal release and moving containers; legacy policies without authored placement remain deferred.
See the [authoring contract](../mechanics/containment.md).

<a id="vs-150"></a>
<a id="containment-movement-release"></a>
### Moving containers and legal occupant release

S-172 extends the existing containment graph, room movement, object movement and
shared placement owners. Creature movement retains its ordinary Speed/path/time
costs; movable object containers carry their occupants. Character-rooted groups
travel between represented tactical rooms with exact nested objects, source IDs,
gear and pending receipts intact. Arrival reservation precedes travel time;
unrepresented destinations, stationary object containers holding party bodies,
ID collisions and insufficient space refuse without transfer.

Authored release policies define primary/fallback ranges and blocked behavior.
Escape/rescue confirmations reserve and recheck exact destinations before rolling
or spending time. Destruction and absolute campaign expiry reserve the entire
immediate occupant group before removing any relationship. One blocked footprint
keeps the group pending; it cannot partially free, overlap, delete or duplicate
bodies. Pending continuation rechecks exact identities, origins, rules and all
footprints. Nested contents remain attached to their immediate parent.

`containment_release_flow` proves several occupants, exact gear, nested graphs,
ordinary movement budgets, represented round-trip room travel, fallback/refusal,
stale and cancelled choices, one blocked destination, repeated expiry/destruction,
and active/pending entrance checkpoints. Its fresh-process probe restores both
full-party and player-only DTOs and actually finishes release without replaying
costs or losing nested contents. Independent review repaired expiry-clock,
footprint, stale movement and destination-coordinate gaps.

This is the persistent-room Character/object boundary. Encounter transfer,
general planar travel, standalone space containers, shared air
and catalog conversion remain separate. [VS-151](#projected-vessel-contents) adds room vessel movement/endings; vessel room-map travel and encounter transfer remain refused. Legacy policies lacking release placement
retain deferred receipts. No new checkpoint or combat save is introduced.
See the [authoring contract](../mechanics/containment.md).

<a id="projected-vessel-contents"></a>

### Projected vessel contents and movement — VS-151

S-167 extends the accepted exact item-form lifecycle and containment/release
owners. The original projected copy retains actual compartment cargo; actual
passengers retain their own bodies and gear through containment links to that
vessel. Persistent-room movement uses the shared path/Speed/time owner and
checks the vessel's full footprint. Two identical copies remain independent.

JSON separately declares cargo/passenger retain/release for reversion,
dismissal and destruction. The complete required release and original return
are reserved before mutation. Cargo release moves exact child copies to legal
room objects; retained cargo returns in the original. Passenger retention is
supported on a surviving ground original by retargeting the existing graph.
Destruction requires passenger release and cannot discard retained cargo.
Blocked voluntary endings preserve the live form; blocked destruction retains
settled HP/overflow, the original, exact cargo and passenger links for retry.

`projected_vessel_flow` proves actual projection/admission/cargo/movement/end
controls, identical loaded vessels, voluntary reversion, dismissal, destruction,
blocked passenger/cargo release, full-backpack ground return, retained ground
passengers, stale movement, remote-transfer refusal and repeated callbacks.
Regression checks cover actual physical-size overrides, ground-ID aliases,
empty pickup-record reuse, a full room with available backpack space, malformed
save links/policies and preflight preserving the live body/HP. Existing entrance
checkpoints and a fresh process restore active, pending and settled states in
both full-party and player-only saves without replay; recovered active and
pending endings are actually completed. Focused independent review repaired the
identity, placement and validation gaps before acceptance.

This is a persistent-room ground movement/endings boundary. Occupied vessel
room-map travel and all vessel encounter entry refuse. Waterborne propulsion,
general travel, air and real catalog conversion remain separate. A complete
source-backed consumer is required before real vessel catalog conversion;
neutral/renamed fixtures prove the reusable runtime only. See the
[authoring contract](../mechanics/projected-vessels.md).

<a id="vs-152"></a>
<a id="rest-start-expiry-duration"></a>

### Rest-start expiry, actor-specific duration and room object spell states — VS-152

S-070 separates starting a rest (`RestRules.start_rest`), advancing elapsed duration (`advance_rest`), interrupting (`interrupt_rest`) and completing (`complete_rest`). `short_rest_started` and `long_rest_started` boundaries expire declared sources at rest start without granting rest completion benefits early. Actor-specific `long_rest_duration_seconds` (such as Elf Trance's 14,400 seconds) completes that participant's Long Rest after the declared elapsed duration while 8-hour participants remain in progress until 28,800 seconds; interrupted rests before completion grant no recovery. Local-room and combat object spell states (`magical_lock`, `continual_flame` and area object damage) persist across room transitions and checkpoint save/load.

#### S-071 Hit Dice subset — verified, S-071 remains open

The Hit Dice part only is implemented: actual acquired class levels own class-keyed
pools using loaded `hit_die` data, mixed sizes stay separate, creation/level-up adds
only new entitled dice, actual completed Short Rest controls permit sequential
selected-die roll + Constitution healing (minimum 1) or Stop, and completed Long
Rest restores **all spent dice** under the SRD 5.2.1 Long Rest benefit. Eligibility,
rest completion/interruption, stale selection refusal and exact allowed-checkpoint
validation/recovery use the existing shared owners. The loaded
`fixture:steady_spark_class` checks data-driven die sizing rather than class-ID
registration. Legacy saves without this field retain historic levels only as
untracked/unspendable dice until an actual completed Long Rest establishes those
acquired dice as fully recovered tracked pools. Neither load nor recovery guesses
prior expenditure or replays old grants.

Step 22 adds Prayer of Healing's benefit-only Short Rest in local rooms.
It leaves other benefit-only hosts open. See the
[core rules status](../mechanics/core-rules-status.md#rest-and-hit-dice-implementation-boundary-2026-11-03).

<a id="ordinary-action-continuation"></a>

### Ordinary combat action continuation — S-237

S-237 is **in progress**, not accepted; accepted slice counts do not change.
S-237/S-238 are requirement umbrellas, not single execution assignments. Select
one [work package](#ordinary-action-work-packages); completion of the whole
umbrella is not a prerequisite for independent Crown work.
The [ordinary action contract](../mechanics/ordinary-actions.md) owns supported
syntax and behavior. The combat Actions chooser supplies ordinary Dash,
Disengage, complete Dodge, bounded legal Hide, Ready, Help an attack, Help to
stabilize, proficient skill/tool Help and bounded creature Search. Rogue/Monk
variants reuse the same effects at
their declared costs. A loaded renamed Cunning Action consumer uses the same
command/picker path. Dodge now survives own turn-end, expires before next-start
effects, uses defender sight, and grants DEX-save Advantage through Character
and monster owners; disabling conditions/effective Speed 0 end it permanently.

`ordinary_action_flow` exercises the actual chooser and clicks, partial-movement
Dash, canonical/repeated costs, Dodge timing/visibility/Character and monster
saves, disabling/cured conditions and numeric speed recovery, visible/obscured
Hide, renamed loaded feature commands, recorded discovery, Help cancellation,
stale budget/target payment, exact consumption/expiry, Medicine stabilization
and teardown. Permissioned renamed quiet/Verbal spell casts prove Hide endings
and independent Invisibility preservation; actual sight queries cover glow
suppression. Existing condition recovery checks now use an in-grid hiding
place; their immobile-turn assertion checks the actual initiative owner.
Created-actor scheduling retains its once-only turn proof while correctly
expecting Restrained to end Dodge. No durable state or new checkpoint is added.

The Ready continuation captures a perceivable trigger and action/movement,
offers the exact owner's Reaction after it completes, revalidates live choices,
expires before next owner start and preserves the interrupted actor's budgets.
Spell Ready pays/casts now, holds temporary Concentration and releases once
through existing spell owners. Production-path neutral/renamed spells prove
last-slot release; the actual cantrip source/payment chooser, native projectiles
and point markers exercise reused owners.
Cancelled release retains paid energy, consumed components are not required or
paid again, and marker release preserves later Invisibility/Sanctuary sources.
Restricted extra Actions cannot fund spell Ready. Self-observed movement still
triggers while Blinded. Held state clears on concentration loss/teardown.

Proficient Help uses the actual owned-proficiency chooser and adjacent ally
click. Its next matching live skill/tool check consumes the exact benefit;
unrelated checks preserve it, conditions compose, and the helper's actual next
turn expires unused assistance. Both participants and physical assistance must
remain live at the check. Verbal/world assistance is not implied by this host.

Windows Godot 4.7 verification: full logic **6,619 passed, zero failed**;
`ready_action_flow`, `ordinary_action_flow`, `crown_condition_finish_flow` and
its fresh-process reload, `condition_recovery_flow` and its fresh-process reload,
`perception_flow`, `monk_action_flow`, `combat_light_visibility_flow` and
`mixed_mechanics_encounter` passed. The mixed marker controls now select the
actual initiative owner rather than seeding only stale player pointers.
Focused spell/combat/condition
logic also passed **3,576 checks** after the Ready/Help repairs. One focused
independent reviewer checked costs, expiry, sight, source cleanup and paid-spell
continuations; concrete findings were repaired. This work also fixed actual
spell reconciliation dropping retained monster concentration after a player
cast by supplying both kinds of caster to the existing source owner.

The item/feature and object continuation adds completed-action producers after
successful paid item, equipment, feature, targeted feature, mode/projection,
order and marker operations. Paid child parents publish on completion or
forfeiture, not while choosing their first child. Escape/rescue and Sleep
assistance publish after their actual attempt. Refused/unpaid choices do not
invent activity. Generic and native created-creature turn hosts publish after
an actual Action.

Combat Utilize now selects a visible reachable room object, its physical
operation and any exact item, then calls `LocalRoomRules.interact` with the live
combat origin and ability-check context. It changes real doors/contents/fire,
refreshes board geometry and charges one Action for an actual attempt, including
a failed roll. Stale object/room identities, moved cells, unavailable budgets,
plane/altitude/reach violations, cancellations and tool/inventory refusals do
not pay. Readied Utilize uses the same owner with its own Reaction; co-located
creatures cannot replace the selected object's identity. Existing room
persistence retains the object changes; no checkpoint is added.

Continuation verification (Windows Godot 4.7, 2026-10-30): combat/condition/spell
logic **3,576 passed, zero failed**; class logic **1,704 passed, zero failed**.
Expanded `ready_action_flow`, `ordinary_action_flow`, `batch_028_actions_flow`,
both HUD mode-control/cost flows, `item_lifecycle_controls_flow` and its fresh
process, `monk_action_flow`, and `condition_recovery_flow` with its fresh-process
reload passed. The expanded Ready flow proves actual object/item choices,
failed tool attempts consuming Help and an Action, stale identities/budgets/
turns/reach, combat-only origins without party-map pollution, and cancelled/
completed readied Utilize. One focused independent reviewer checked producer
timing, payment and live identities; concrete findings were repaired. The
broader grouped-spell probe `child_group_flow` still fails before its casts
start (no slot payment/effects); that separate existing triage item is not
repaired or certified by this continuation.

The represented-noise continuation adds authored `interaction_noise` to actual
combat room-object operations, reusing the delivered Utilize and Ready controls.
Paid failed attempts produce sound; refusals/cancellations do not. Loud sound
ends only Hide even with no Ready owner. Whisper sound retains Hide and cannot
trigger the existing loud-sound Ready option. Same-plane hearing uses an
inclusive authored distance and actual sound-blocking room walls/closed doors,
including visually transparent glass. Observer positions/hearing eligibility
are captured at emission, so nested readied opening/closing cannot rewrite who
heard the earlier sound. Response legality and Reaction ownership stay live.
Creature Search and Verbal-cast sound reuse the bounded hearing query. Crown's
Temple door and Offering chest declare forcing/prying sounds for new rooms;
existing saved records are not rewritten. No new checkpoint or durable runtime
state is added. The [ordinary action contract](../mechanics/ordinary-actions.md#represented-sound)
owns the syntax and hearing-policy limits.

Noise continuation verification (Windows Godot 4.7, 2026-10-30):
`run_tests.ps1 -Suite all -Scenario ready_action_flow,ordinary_action_flow,perception_flow`
passed full logic **6,629 checks, zero failed** and all three gameplay flows.
The expanded Ready flow proves renamed loaded object sounds, loud failed
attempts, silent refusals/cancellation, independent Invisibility, Deafened and
Blinded listeners, whisper exclusion and both nested door-response hearing
snapshots. Perception logic covers range boundaries, glass/sound obstruction,
plane inheritance and malformed declarations. One focused independent reviewer
identified and checked repairs to whisper matching, completion origin capture
and retroactive hearing; the final source and gameplay logs had no blocking
findings. This verifies the bounded noise continuation, not all of S-237.

<a id="room-search-continuation"></a>

**Room Search continuation (S-237; bounded S-229 prerequisite).** The room
Search control selects one represented space and resolves actual visual
Perception, changing the exact object's per-observer discovery and existing
interaction/target offers. Real vicinity, plane, sight, light/senses and room
fog/Darkness guard discovery. An attempt costs the existing six-second world
Action interval; cancellation, unavailable sight and invalid/stale choices cost
nothing. Unpaid map choices cannot overlap Search. Known objects use the existing
Take/Utilize/cast paths; unknown ones remain physical objects for collision and
untargeted areas. Full-party and player-only entrance checkpoints preserve exact
observer identities, contents and clock without replay. Invalid/duplicate/orphaned
discovery records refuse before load; legacy rooms need no migration. The
[ordinary action contract](../mechanics/ordinary-actions.md#room-search-and-object-discovery)
owns syntax and policy limits. This is engine vocabulary proven by loaded neutral
objects and actual controls, not catalog conversion or completion of S-229/S-237.

World Search verification (Windows Godot 4.7): full logic **6,651 passed, zero
failed**. `world_search_flow` and its automatic fresh-process reload passed,
along with `ready_action_flow`, `ordinary_action_flow`, `perception_flow` and
`batch_081_declared_fallback_flow` with its fresh-process reload. A final targeted
Search/reload run additionally verifies required-exit chooser takeover and
clears both character managers, dungeon state and clock before loading each
checkpoint form. Independent review identified and checked repairs to hidden
spell/containment/remains offers, preserved raw objects, exact chain identity,
room obscurement, actual special-sense checks and overlapping map choices. No
blocking review findings remain. Existing save checkpoints and accepted slice
counts are unchanged.

**Cover prerequisite (S-238; in progress, unaccepted).** The local continuation
adds one obstruction query for represented Half/Three-Quarters/Total Cover,
separate from sight. Actual player and monster weapon/shared spell AC, Dexterity
saves, direct spell/weapon target gates, area origins and the existing Hide gate
consume it.
Glass retains sight while refusing physical targeting; declared partial-cover
exemptions and Sacred Flame's save-only exception never bypass Total Cover.
The [mechanics contract](../mechanics/ordinary-actions.md#represented-combat-cover)
owns syntax and the bounded standing/flat-ray assumptions. No accepted count or
save checkpoint changes. Windows Godot 4.7 passed bootstrap, the 464-script
parse gate, boot, all 6,682 logic checks and `ordinary_action_flow`; the focused
spells/combat/conditions run and `ready_action_flow`, `perception_flow` and
`find_familiar_exploration_flow` also passed. Independent review checked physical
versus sight ownership, pre-payment refusal, familiar origins, multiple spheres,
planes, Shield and captured/rerolled saves; its blocking findings were repaired.
Raw runs remain ignored under `.artifacts/tests/`. Full S-238/S-237 acceptance
remains open; this does not certify general three-dimensional cover or the
complete Crown campaign.

**Room Help/hearing/noise continuation (S-237; bounded S-229 support).** Room
controls now grant proficient physical check Help to a live adjacent ally and
consume it through actual room Search or object checks. The room clock bounds
unused assistance to the next six-second action interval after Help completes;
room exit and encounter entry clear it. It is not save state. Look/Listen Search
selects an authored visual or ongoing audible clue; hearing uses the same-plane
sound route, authored range and real Deafened state rather than sight.
Discoveries retain exact per-observer checkpoint receipts. The ordinary
room object controls also emit declared operation sounds after actual paid
attempts, including failed checks, with actual party-listener receipts. Missing
tools, vertical/horizontal reach, plane and malformed-sound refusals pay nothing
and emit nothing. Loaded renamed objects prove the generic declaration path.
The [ordinary action contract](../mechanics/ordinary-actions.md#room-help) owns
world timing, [hearing discovery](../mechanics/ordinary-actions.md#hearing-search)
and the precise remaining limits. This does not accept S-229/S-237/S-238 or
change accepted counts or checkpoint permissions.

Continuation verification (Windows Godot 4.7, 2026-11-01): supported runner
bootstrap, 464-script parse gate, boot and full logic **6,697 passed, zero
failed**; `world_search_flow`, its fresh-process `world_search_reload`,
`ordinary_action_flow` and `ready_action_flow` passed. Actual controls prove
unpaid selection, Help/Search/failed-object costs, matching consumption, hearing
while Blinded and exact observer recovery through both checkpoint forms.
Focused independent source review checked stale assistance, plane/containment,
sensing, payment and lifecycle boundaries; its vertical-reach finding was
repaired and regression checked. Local documentation links and diff whitespace
checks pass. Raw logs remain ignored under `.artifacts/tests/`.

**Spell effect noise continuation (S-237; bounded combat producer).** Loaded
renamed shared spells can declare `effect_noise` independently of casting
components. The existing sound owner emits one sound after effect stages and
Action settlement, including ordered steps, misses, empty areas and readied
releases. Origin defaults compatibly to the caster; OA-02 adds an exact selected
single target/object origin with captured identity, position and plane. Ordinary
casts capture before slot payment; Ready captures the release-time source
before spending the Ready Reaction. The actor remains the caster for Ready
matching. A source creature's loud sound
ends its Hide, while a remote target-origin sound leaves caster Hide alone.
Holding or losing energy, cancellation and interruption emit no effect sound.
Unsupported direct, room, monster, native and Reaction hosts refuse before
payment. The [authoring contract](../mechanics/ordinary-actions.md#spell-effect-sound)
pins Knock as the target-origin rule example; Knock itself is not converted.
No catalog conversion, new checkpoint or broader S-237/S-238 acceptance is
claimed.

Verification (Windows Godot 4.7, 2026-11-01): supported runner bootstrap,
464-script parse gate, boot and full logic **6,697 passed, zero failed**;
`ordinary_action_flow` and `ready_action_flow` passed. Actual controls prove
ordered componentless effects, preserved independent condition Invisibility,
whisper exclusion, one owning sound Reaction, held/released last-slot payment,
and a paid empty-area boom. A valid monster intent and a direct resolver call
refuse the unsupported sound host without slot loss or effects. Focused
independent review found and verified repairs for monster prepayment, empty-area
completion and caster/familiar origin. Local documentation links, JSON structure
and diff whitespace checks pass; logs remain under ignored `.artifacts/tests/`.

**OA-02 verification (Windows Godot 4.7, 2026-11-01):** supported runner
bootstrap, 468-script parse gate, boot, `ordinary_action_flow` and
`ready_action_flow` passed. Neutral fixtures prove ordinary target-origin
completion, Ready hold/cancel/release, exact player/object source capture and
stale-source refusal, range/route/plane/Deafened hearing, source-owned Hide
ending, and one location-matched sound Reaction. Knock is cited as the rule
requirement and remains unconverted.

**OA-03 verification (Windows Godot 4.7, 2026-11-02):** supported runner
bootstrap, 472-script parse gate, boot and `ordinary_action_flow` passed. The
actual monster cast path proves a loaded renamed single-target miss, once-only
payment/emission and eligible Ready delivery; AI's bounded empty-Sphere command
completes once, ends the monster's Hide and delivers one sound Reaction. A
populated area refuses before payment; moving a living target into the area while
a real Counterspell prompt is open makes the resumed command stale and refuses
before slot, Action receipt, sound or Reaction cost. An actual Counterspell
interrupts a Verbal declared-noise monster cast: the incoming slot is refunded,
no effect damage occurs, the Counterspell Reaction is spent, and the separate
Verbal event reaches its owning Ready Reaction. One focused independent review
checked the new combat path; its stale-area concern was tested and resolved by
the existing live-intent revalidation. Populated/non-Sphere/complex area effects
remain explicitly refused before payment; OA-03 does not certify all monster
spellcasting or complete S-237/S-238.

**OA-13 verification (Windows Godot 4.7, 2026-11-02):** supported runner
bootstrap, 472-script parse gate, boot and `ordinary_action_flow` passed. A
renamed shared single-target nonattack monster spell captures the exact hidden
target after intent/reaction revalidation and before slot payment; actual
completion pays one slot and Action, emits one target-origin sound, removes only
target Hide, preserves monster Hide, and triggers exactly one eligible sound
Ready. A focused independent review found no concrete blocker. Other monster
spell target shapes and sound hosts remain outside this verification boundary.

**OA-04 verification (Windows Godot 4.7, 2026-11-01):** supported runner
bootstrap, 469-script parse gate, boot and `room_spell_noise_flow` passed. The
actual room Cast controls load and cast a renamed shared spell; cancellation
and cross-plane refusal leave slot/time/sound untouched. The completed cast
pays one slot and six seconds once, returns both party listener IDs, ends Hide
while preserving independent Invisibility, and survives the allowed entrance
checkpoint without replay. Focused room-route checks cover a wall with an open
alternate route, a fully blocked route, another plane, Deafened and Silence.
The fixture adds no room spell eligibility or durable sound state. Thunderwave
remains only the source-pinned 300-foot sound example, not converted content.

**OA-12 verification (Windows Godot 4.7, 2026-11-02):** supported runner
bootstrap, 472-script parse gate, boot and `room_spell_noise_flow` passed. A
renamed shared spell through the actual room Cast controls captures the selected
party target, heals it, emits from its exact position, reports the actual party
listeners, ends only target Hide while preserving caster Hide and target
Invisibility, and charges one additional slot and six-second interval. The
allowed checkpoint retains both settled casts without replay. Room target-origin
objects and other room sound producers remain unsupported. Independent source
review found no concrete blocker.

**Authored observation Study continuation (S-237; bounded S-219 prerequisite).**
`StudyRules` now resolves one authored question on an exact visible room object
through a shared Intelligence knowledge check. The room Study/Knowledge controls,
combat Actions menu and readied ordinary response use the same question and
observer receipts. Matching proficient check Help applies to the actual roll;
failed attempts pay, unknown/cancelled/stale requests do not, and already known
answers are free recall. Co-located objects retain exact-source selection.
The existing allowed checkpoint carries per-source/question/observer knowledge
through both full-party and player-only recovery, including failed-answer
non-disclosure. The [Study contract](../mechanics/ordinary-actions.md#study-and-authored-knowledge)
owns syntax, observation/timing limits and remaining hosts. This is engine
fixture proof, not Crown knowledge conversion or S-219/S-237/S-238 acceptance.

Verification (Windows Godot 4.7, 2026-11-01): supported runner bootstrap,
466-script parse gate, boot and world logic **494 passed, zero failed**;
`world_search_flow`, fresh-process `world_search_reload` and `ready_action_flow`
passed. Actual controls verify matching Help, room/combat costs, failed-answer
non-disclosure, free recall, stale question/budget/cell refusal, same-cell exact
sources and cancelled/completed readied Study. Both checkpoint forms restore
each observer's learned answers without repeating rolls/time; malformed receipts
refuse preflight. Independent review's stale-cell and overflowing-knowledge
findings were repaired; save validation also loads without a combat-controller
type dependency. Local documentation links, fixture structure and diff whitespace
checks pass. Raw logs remain ignored under `.artifacts/tests/`.

**Gesture Influence continuation (S-237; bounded S-218/S-219 prerequisites).**
Loaded monster definitions can declare exact requests, motivations and
Willing/Unwilling/Hesitant gesture approaches with real open/close room-object
outcomes. Ordinary Actions and readied responses use actual encounter creatures,
source-pinned room slots, live physical/sight guards, shared ability checks,
attitudes, exact-charmer Advantage and proficient physical Help. No language
understanding or arbitrary obedience is inferred. Persistent per-actor failed
approaches retain their 24-hour retry; fulfillment is once per source/request
and cannot replay object changes across re-entry or checkpoints. The
[Influence contract](../mechanics/ordinary-actions.md#influence-through-gestures-or-spoken-communication)
owns syntax and exact scope. No catalog conversion or S-237/S-238 acceptance is
claimed.

Verification (Windows Godot 4.7, 2026-11-01): supported runner bootstrap,
468-script parse gate, boot and world logic **508 passed, zero failed**;
`influence_flow` and fresh-process `influence_reload` passed. Actual production
spawn/menu/target/request/gesture controls prove willing/refusing/rolled outcomes,
once-only Action/Reaction, matching Help, stale choices, real door geometry and
NPC sound with an owning Ready reaction. Both full-party and player-only
checkpoints recreate the encounter and retain the failed retry, fulfilled
request, later door state and clock without replay. `ready_action_flow` also
passed after the ordinary/Ready dispatch additions. Independent review's object
sound, numeric receipt identity and dropped spawn plane/hand findings were
repaired and regression checked. Local documentation links, fixture structure
and diff whitespace checks pass; logs remain ignored under `.artifacts/tests/`.

**Sound-route continuation (S-237; bounded combat/room hearing).** Declared
combat and room sounds reach listeners by the shortest open route through
adjacent represented hexes, with each step counting as five feet of authored
range. Missing cells and `blocks_sound` (falling back to `blocks_sight`) stop
routes; an open route can go around a wall. Same-plane, Deafened/Silence,
blocked source/destination, Hide-ending and emission-time listener snapshot
rules remain in force. This is flat and unattenuated; elevation, attenuation
and additional sound producers remain open. No save state or catalog conversion
changes.

Verification (Windows Godot 4.7): supported runner bootstrap, 468-script parse
gate, boot, combat logic **2,145 passed, zero failed**, and
`perception_flow`, `ordinary_action_flow` and `ready_action_flow` passed. The
Ready listener-snapshot fixture uses a complete wall partition with one door
gap, so a readied door response cannot change who heard the earlier sound.
Independent review checked route range and endpoint semantics and caught the
blocked-origin edge case; its regression passes. No S-237/S-238 acceptance or
accepted-count change is claimed.

<a id="ordinary-action-work-packages"></a>

#### Separate S-237/S-238 work packages

Owner-directed split, 2026-11-01. These OA labels identify execution assignments,
not additional S-IDs or counted completions. The existing production evidence
above remains valid within its recorded boundaries. No new behavior or whole
slice acceptance is claimed by this planning change. The full S-237/S-238 rows
and accepted counts remain unchanged.

The original dispatch began with OA-01; OA-01–OA-13 now have the verified bounded
implementations below. Do not replay their prompts. Choose additional consumers
from the retained requirements after the table, or independent Crown work with
actual prerequisites ready. Finish the selected assignment's explicit behavior
before expanding it. Unfinished umbrella requirements do not hold unrelated work
hostage. Dependencies below describe actual prerequisites, not a new table-order
gate. Shared-file work stays sequential.

Status and verified boundaries belong here.

| Package | State | Finite finish line | Depends on |
|---|---|---|---|
| OA-01 — Represented cover review | Verified 2026-11-01; standing flat-grid boundary only | Existing standing flat-grid host verified across its documented consumers, with live room-door cover refresh added to production-flow proof. Missing geometry stays separately open; this does not accept all S-238. | Delivered cover host |
| OA-02 — Target-origin combat spell sound | Verified 2026-11-01 | Target-origin operation through ordinary/readied player shared completion; exact source capture/refusal before ordinary slot or Ready Reaction payment, once-only emission, source-owned Hide ending, represented hearing boundaries and one owning sound Reaction. Neutral fixtures verify the operation; Knock remains unconverted. | Delivered player spell sound/Ready |
| OA-03 — Monster spell sound | Verified 2026-11-02; empty Sphere only | Existing caster-origin effect sound through the ordinary monster shared-spell path; loaded renamed single-target miss, eligible-only Ready delivery, target-origin prepayment refusal, once-only empty-Sphere completion, caster Hide ending, occupied-area prepayment refusal, and stale occupancy after a real Counterspell choice are covered. A real Counterspell interrupts a Verbal effect-noise cast, refunds its spell slot once and preserves the separate Verbal sound/Ready event. Populated/non-Sphere/complex monster areas remain unsupported and refuse before payment; other origins/hosts remain outside this package. | Existing monster spell, sound and Ready owners |
| OA-04 — Room spell sound | Verified 2026-11-01 | Caster-origin effect sound through already-legal local-room shared casts; actual party receipts, once-only payment/time, room geometry/plane/deafness/Silence, Hide ending and allowed checkpoint recovery verified. Spell eligibility is unchanged. | Delivered room cast and sound owners |
| OA-05 — Medicine room Search | Verified 2026-11-01; authored remains cause-of-death clue only | One declared cause-of-death clue through room Search, actual Wisdom (Medicine), source/access guards, observer disclosure and both allowed checkpoint recoveries. No general diagnosis or injury simulation. | Delivered room Search/check/discovery owners |
| OA-06 — Insight creature Search | Verified; narrow authored-source extension | One declared intent/emotion clue on an exact live encounter creature through ordinary combat Search, actual Wisdom (Insight), matched Help, and observer-scoped room receipt. The clue appears in the searcher's Field Notes, not the shared Chronicle. Actual controls cover success/failure, exact chooser cancellation, stale/access refusal and once-only Action settlement. | Delivered creature Search/check and room-persistence owners |
| OA-07 — Survival room Search | Verified 2026-11-02; authored track clues only | One declared track clue through the actual room Search control, Wisdom (Survival), exact source-space/vicinity, observer disclosure and allowed checkpoint recovery; no generated tracks or movement/travel implementation. | Delivered room Search/check/discovery owners |
| OA-08 — Local spoken communication | Verified 2026-11-02; local represented speech only | Shared declared language, eligible living speaker/listener, Silenced/Deafened, same plane, authored 30-foot host range and represented sound route; character language knowledge round-trips through full-party/player-only saves. No inferred language or automatic comprehension. | Delivered character, hearing and checkpoint owners |
| OA-09 — Local verbal Help | Verified 2026-11-02; authored useful local checks only | Existing room/combat Help controls offer opted-in verbal assistance; proficiency, next matching check, once-only Advantage, expiry/payment, communication revalidation, unrelated/expired/unheard/ununderstood assistance and condition composition verified. Physical Help remains intact. | OA-08; delivered local Help |
| OA-10 — Authored recollection Study | Verified 2026-11-02; one authored memory host | Source-independent room Study question through actual Study/Knowledge controls, Intelligence check, observer-specific answer, failure non-disclosure, unknown-ID refusal, free recall and full-party/player-only recovery without replay. | Delivered Study/check/knowledge owners |
| OA-11 — Spoken encounter Influence | Verified 2026-11-02; existing encounter requests/outcomes only | Spoken Persuasion/Deception through ordinary and readied controls, with shared-language eligibility, authored willingness/hesitation, sound/Reaction, real open/close outcomes, once-only payment, retry and completed-request checkpoint guards. Gesture Influence remains intact. | OA-08; delivered gesture Influence/Ready |
| OA-12 — Room target-origin spell sound | Verified 2026-11-02; exact party-creature targets only | Actual local-room shared Cast controls capture one exact selected party creature before slot payment; sound uses its position/plane, reports actual listeners, ends only source Hide, preserves independent Invisibility, and remains once-only with existing room time/payment. Room object target origins remain refused before payment. | OA-04 room cast and delivered target-origin sound owner |
| OA-13 — Monster target-origin spell sound | Verified 2026-11-02; ordinary single-target shared creature spells only | Monster Action cast captures/revalidates the exact living target after Reaction-choice awaits and before slot payment; completion preserves the monster as Ready actor, emits once from the selected target/plane, ends target Hide without ending monster Hide, and delivers one sound Ready. Other monster target types/hosts remain unsupported. | OA-03 monster shared Action completion and target-origin sound owner |

Ready means selected scope can be started against the known reuse points, not
that an unimplemented contract is already proven. If current source exposes a
missing prerequisite, record it exactly and leave the affected package open.
Do not turn it into a larger assignment or silently omit required behavior.

**OA-05 verification (2026-11-01).** SRD 5.2.1 Search says the Action makes a
Wisdom check to discern something not obvious and maps Medicine to a creature's
ailment or cause of death ([Rules Glossary, p. 187](https://media.dndbeyond.com/compendium-images/srd/5.2/SRD_CC_v5.2.1.pdf#page=187)). The room Medicine selector uses that actual check and matching shared Help, pays six seconds once, keeps a failed clue undisclosed, and reveals the authored text only to the observer on success. Production controls cover an exact renamed remains source, wrong-space refusal-to-discover, stale source identity before payment, plane/containment/vicinity guards, and no new active-room checkpoint. `world_search_flow` and its automatic fresh-process `world_search_reload` restore the clue and exact observer receipt through both existing checkpoint forms without rolling or charging again; the other observer's Knowledge panel remains empty. No S-229/S-237/S-238 parent acceptance or count changed.

**OA-06 verification.** The SRD 5.2.1 Search clause calls for a Wisdom check to
discern something not obvious; the Insight skill covers reading intent/emotion
([Rules Glossary, p. 187](https://media.dndbeyond.com/compendium-images/srd/5.2/SRD_CC_v5.2.1.pdf#page=187); skill rules, pp. 181–183). `insight_search_flow` drives the actual combat Actions → Search and exact-creature controls. It verifies authored-clue-only success, failure non-disclosure, observer-scoped room receipt and Character Inspector Field Notes (not shared Chronicle), co-located exact identity, matching owned Insight Help, chooser and target cancellation, moved-target stale refusal, missing-clue/copied/dead/other-plane/out-of-range source refusal, failed final Action settlement, serialized room state, and malformed/duplicate/unknown-observer checkpoint receipt validation. Success/failure attempts settle one ordinary Action; refused/cancelled choices settle none. The existing hidden-creature Perception Search remains separate, and this does not add a Ready route or combat save. Room receipts are validated by `DungeonPersistence`; no fresh-process recovery proof or new checkpoint is claimed here. OA-06 does not accept S-237/S-238 or change counts.

**OA-01 verification (2026-11-01).** The production cover receipt above covers
strongest-degree obstruction, intervening creatures, weapon/shared-spell AC,
DEX saves, source exemptions, Sacred Flame, area origins, captured/rerolled
saves, transparent Total Cover, direct-target refusal before payment, and the
cover-dependent Hide gate. The `ready_action_flow` room continuation now also
proves that the real Utilize Open/Close controls clear and restore Total Cover
on the live combat ray. Source pins: SRD 5.2.1 [p. 15](https://media.dndbeyond.com/compendium-images/srd/5.2/SRD_CC_v5.2.1.pdf#page=15)
(Cover and strongest degree), [p. 159](https://media.dndbeyond.com/compendium-images/srd/5.2/SRD_CC_v5.2.1.pdf#page=159)
(Sacred Flame's save exception), [p. 178](https://media.dndbeyond.com/compendium-images/srd/5.2/SRD_CC_v5.2.1.pdf#page=178)
(area-origin blockage), [p. 183](https://media.dndbeyond.com/compendium-images/srd/5.2/SRD_CC_v5.2.1.pdf#page=183)
(Hide gate), and [p. 251](https://media.dndbeyond.com/compendium-images/srd/5.2/SRD_CC_v5.2.1.pdf#page=251)
(Wand of the War Mage's Half Cover exception). No behavior or accepted S-238
count changed.

Still open under S-238:

- **Posture:** no posture-dependent body silhouette or cover calculation.
- **Diagonal apertures:** no edge/aperture geometry; the host checks its flat
  hex ray through represented cells.
- **Elevation:** no vertical or general 3D cover calculation.

The Crown roadmap/content review found no named Crown consumer requiring those
three geometry extensions. That demand remains unknown; none is marked finished
or out of Crown if scoped content later requires it.

**OA-07 verification (2026-11-02).** SRD 5.2.1 Search is a Wisdom check to discern something not obvious and its Search table assigns Survival to finding tracks ([Rules Glossary, p. 187](https://media.dndbeyond.com/compendium-images/srd/5.2/SRD_CC_v5.2.1.pdf#page=187); Survival skill, pp. 182–183). The room Search control uses an actual Wisdom (Survival) check for a declared clue on one exact room-source space. The production flow verifies failure secrecy, wrong-space refusal-to-disclose, exact observer receipt, matching Survival Help, cancellation, stale declaration refusal before payment, and recovery through full-party and player-only entrance checkpoints. Plane and containment access are checked in the shared logic flow; the recovered clue remains private to its observer. Source facts disclose tracks only; movement does not generate trails and Search does not locate quarry or move the party. The six-second action and authored vicinity are room-host policy. No S-229/S-237/S-238 parent acceptance or count changed.

**OA-08–OA-11 verification (2026-11-02).** OA-08 verifies language overlap separately from audibility, living speaker/listener and condition eligibility, same-plane/range/sound-route limits, and character language recovery. OA-09 verifies opted-in verbal Help through current room/combat consumers, including matching/once-only Advantage, expiry, eligibility revalidation, unrelated/inaudible/ununderstood assistance and conditions; physical Help remains available. OA-10 verifies one source-independent recollection through actual room Study/Knowledge controls, including Intelligence resolution, failed-answer secrecy, unknown questions, free recall, observer ownership and both allowed checkpoint forms. OA-11 verifies ordinary spoken Persuasion and readied spoken Deception through actual combat controls, including a hesitant check success, an unwilling spoken refusal, real gate effects, spoken noise/Ready response, unshared-language refusal, existing gesture routes, retry guards and fresh-process no-replay recovery. Checks: world logic group (543 passed, 0 failed); `world_search_flow` and `world_search_reload` (0 failed each); `influence_flow` and `influence_reload` (0 failed each). A subsequent `ordinary_action_flow` run exposed that its Hide/Search fixture opened a new Search-approach popup but asserted before selecting Perception; production Search was not at fault. The fixture now explicitly cancels that popup once (asserting no Action payment or Hide removal), then selects Perception through the popup and verifies actual discovery. Supported Windows runner bootstrap, parse gate (472 scripts), boot gate and `ordinary_action_flow` pass. This fixture repair does not accept S-237/S-238 or change their counts; the separate OA-03, OA-12 and OA-13 sound verification is recorded above.

**Native Thunderwave Ready effect-sound verification (Windows Godot 4.7.2, 2026-11-02).** The source-pinned caster-origin boom now completes through the production Ready declaration/release host without making other native sound hosts legal. `ready_action_flow` proves declaration-time Action/slot payment and distinct Verbal sound, 65-foot effect-sound hearing beyond the Verbal range, no boom or Reaction payment on cancelled/stale selection, one paid release, Counterspell interruption/refund with the separate Verbal event, concentration-loss dissipation and owner-turn expiry. `ordinary_action_flow` retains direct-resolver and forged Ready-context refusals and verifies the ordinary Thunderwave host. Supported Windows runner bootstrap, 472-script parse gate, boot gate, `ready_action_flow`, and `ordinary_action_flow` passed. Independent shared-combat review found no concrete blocker. This bounded source/host verification does not accept S-237 or S-238 and changes neither parent count.

**Combined-tree verification (2026-11-03).** Reconciled the local OA-01–OA-13,
cover and native Thunderwave Action/Ready continuations with merged main through
PR #80. Windows Godot 4.7 full logic passed 6,924 checks; ordinary/Ready actions,
room spell sound, class/tool/Skilled creation and their reloads, the 1–4-player
creation matrix, Quick Wins/reload, save/load and combat passed. The initial
Search/Influence fixtures erased newly owned class skills, and the Insight Help
fixture skipped the new assistance-method choice. They now preserve class
skills and complete the actual controls. A focused independent review also
found missing language/recollection validation on canonical party characters;
the same existing validators now cover those records, with seven malformed,
valid and legacy-absent-field regressions. The final persistence/world run passed
663 checks; world Search and Influence plus both fresh-process reloads, and
Insight Search, all passed without script errors. No save restriction or combat
rule was relaxed, parent slice accepted, or count changed. Raw logs remain in
ignored `.artifacts/reconcile-2026-11-03/`.

#### Requirements retained outside these assignments

Completing OA-01–OA-13 does not by itself finish S-237/S-238. The following
requirements remain visible. Select one concrete consumer/host and finite proof
when scheduling a follow-up; these rows are not catch-all implementation prompts.
Unimplemented Crown-required behavior stays in Crown, including newly exposed
gaps. Do not infer that it is optional merely because it is not in OA-01–OA-13.

| Retained work | Owner / scheduling boundary |
|---|---|
| Posture, diagonal apertures and elevation/3D cover; remaining source/obstacle consumers | S-238. OA-01 records the verified flat-grid boundary and known consumers; the live monster weapon-attack consumer is also verified below. Further geometry needs its own explicit assignment, not an automatic expansion of that review. Open policy questions: which posture states change a target/obstacle silhouette and by what rule; what exact hex-edge/aperture contact counts as obstruction and how multiple rays combine; how vertical separation/elevation, obstacle height and target height combine into each cover degree for direct and area effects. SRD cover clauses do not specify this engine geometry; do not infer answers from the current standing flat-grid host. |
| Target-origin room/monster sound; Reaction, direct and remaining native spell sound hosts | S-237 sound continuation. OA-02, OA-03, OA-12 and OA-13 cover player combat, monster caster-origin/empty-Sphere, room party-creature target-origin, and monster single-target creature target-origin hosts. The source-pinned native Thunderwave caster-origin sound is supported on ordinary player combat Magic Actions and verified Ready releases only; cancellation, stale selection, expiry, concentration loss and Counterspell interruption emit no effect boom. Room object target-origin, other monster/native hosts, Reaction and direct-resolver effect-sound hosts remain open and must refuse before payment until supported. |
| Attack, item, feature and movement sound producers; attenuation/elevation and broader hearing | S-237 with S-188/S-229 where applicable. Each producer family or propagation rule requires its own source-backed declaration/consumer and proof; no universal noise radius is inferred. |
| Passive discovery, sharing, room/overworld Hide and broader Search/control hosts | S-237/S-229; overworld stages also S-227/S-228. OA-05–OA-07 deliver only their named tasks/hosts. Preserve sense/location/observer guards and actual consequences. |
| Actual trap trigger/disarm/reset and lock/tool procedures | S-230; S-229 supplies discovery. Discovering a clue does not disarm a trap. Select the actual room-object procedure separately. |
| Overworld/event Help and other useful assistance routes | S-237 with their actual check/time/location hosts. OA-09 covers existing local checks only; no banked generic Advantage. |
| Written comprehension, creature/spell knowledge, illusion investigation, research, sharing and overworld knowledge | S-219/S-188/S-218 as applicable; S-237 Study consumers remain open. OA-10 is only authored room recollection. Each further knowledge source/control needs its actual fact and observer outcome. |
| Noncombat room/overworld NPC identities and Influence controls, additional requests/outcomes, suspicion and investigation | S-218/S-219/S-188 with S-237. OA-08/OA-11 do not create these hosts. First select an exact represented actor/host and consequence; general dialogue/obedience is not a prerequisite for the bounded combat requests. |
| Tool tasks, usable-item deployment and remaining Utilize effects | S-237 with S-256/S-258/S-230 or the actual item/world owner. Reuse existing room Utilize and Shield/item controls; supply the selected task's real effect separately. |
| Source-backed catalog conversion and remaining native replacement | The selected class/spell/item/campaign content task. Engine fixtures can finish an OA assignment; they do not certify the real content or authorize removal of still-needed native paths. |

**Retained behavior and limits from the delivered continuations:**

- Reuse the delivered Ready, room Search/Help and room-object Utilize controls
  rather than assigning them again. Additional tool tasks or item deployment
  still need their actual world effects.
- Ready supports completed ordinary actions and monster turns, weapon attacks,
  spell casts, represented movement/teleport hosts and the paid player controls
  above; arbitrary prose triggers are not interpreted. Sound currently covers
  Verbal casting, declared paid room-object operations, player shared combat
  spell effects, Thunderwave's source-pinned native caster-origin effect sound on
  its ordinary player Action host, the bounded monster caster-origin/empty-Sphere
  and single-creature target-origin hosts, and local-room caster/party-target
  shared casts with represented routes around obstacles; other noise producers
  remain open.
- **Thunderwave native sound continuation (S-237; one source-backed producer).**
  The core spell declares the SRD's loud 300-foot caster-origin boom as data.
  Its ordinary player combat Action publishes through the existing effect-sound
  completion owner after its native Cube effect and Action settlement. An actual
  Ready listener at 65 feet distinguishes the effect from the separate 60-foot
  Verbal casting sound. Direct resolver and Ready-spell hosts refuse before
  payment; room, monster and Reaction native hosts remain unsupported. This does
  not migrate Thunderwave to the shared spell executor or convert other spells.
  Windows Godot 4.7: bootstrap, 472-script parse gate, boot and
  `ordinary_action_flow` passed; the live flow verifies the selected Cube hit,
  once-only slot/Action payment, long-range Ready delivery, direct/Ready refusal
  and restoration of fixture state. Independent source review found no concrete
  blocker. S-237/S-238 remain open and counts do not change.
- **S-238 monster weapon attack consumer (2026-11-02).** The live
  `ordinary_action_flow` now drives `_execute_monster_attack` and its shared
  weapon resolver against the exact Character target. On one represented ray it
  verifies Half Cover +2 AC, Three-Quarters Cover +5, the clear-ray baseline,
  and Total Cover refusal before Action-history receipt or damage. It also casts
  an ordinary DEX-save spell through the live spell menu: scripted DC 14 saves
  flip to success with +2/+5 partial cover, while actual Sacred Flame fails the
  same Half-Cover test because its source exemption removes that bonus. The
  monster scripted miss isolates the AC comparison. A real player Guiding Bolt
  cast also hits on the clear ray, misses behind both partial-cover degrees at a
  deterministic roll, and refuses Total Cover before slot/Action payment. A
  loaded area-spell fixture also verifies selected effect-origin cover and that
  the selected origin cell itself is not intervening cover. This does not certify
  hit/damage outcomes for every monster profile or expand geometry. The supported
  Windows Godot 4.7 bootstrap, 472-script parse gate, boot gate and complete
  `ordinary_action_flow` passed (0 failed). S-238 remains open for posture,
  diagonal apertures, elevation/3D and other unproven consumers; counts do not
  change.
- Check Help covers adjacent physical assistance in live encounter and room
  Search/object/Study checks and combat gesture Influence. Other world checks and verbal assistance need actual
  proximity/communication and action/time hosts; a stored general Advantage is
  not a substitute.
- Reuse delivered visual/hearing room-object Search and per-observer checkpoint
  recovery. Remaining Search consumers include other skills, passive or
  shared discovery, overworld searching and actual trap procedures. Reuse the
  delivered observation Study questions for represented object information;
  broader knowledge and spoken/world Influence still need their own facts and outcomes.
- Three-Quarters Cover Hide now uses the bounded S-238 flat-ray obstruction host
  together with actual unseen eligibility. Full three-dimensional cover remains
  open. Sound louder than
  a whisper now has the bounded producer/hearing host above; additional action,
  item and spell noise producers, sound attenuation/elevation, room/overworld
  Hide and broad hearing stay open with S-188/S-229; hidden-object Search now has
  the bounded visual room host above.
- Study now has bounded authored object knowledge (S-219); memory, language,
  creature/spell/illusion and other world knowledge hosts remain open. Reuse the
  delivered gesture requests, attitudes and actual object outcomes for bounded
  Influence. Spoken/language and world NPC hosts, additional request outcomes,
  per-observer suspicion and investigation remain open (S-188/S-218/S-219).
  Utilize beyond the represented room operations and existing Shield/item
  controls needs the actual object interaction/tool task. Do not implement
  these as a roll plus a fake success flag.
- **Next S-237 selection boundary (2026-11-02).** After the Thunderwave sound
  producer, a focused source/host inventory found no second ready sound producer
  or passive-discovery consumer with both an exact source-backed declaration and
  an existing production completion host. The remaining Search tasks listed in
  the OA rows are complete; a new passive host would need an explicit observation
  boundary and consequence. The staged data's other explicit audible spell case,
  Thunderous Smite, has no supported attack-on-hit executor to attach its sound
  to; do not add a spell-ID hook or invent a generic weapon radius. Existing
  attack/item/feature/movement sound families still need an exact source-backed
  producer. Overworld/event Help and Hide lack represented location/time hosts.
  Resume when one actual host/consumer and its rule boundary are selected; this
  does not accept S-237/S-238 or mark remaining requirements optional.

<a id="srd-condition-and-roll-host-spine"></a>

### Condition and roll-host recovery - Crown complete; S-247 retains level-17 follow-up

The 2026-10-29 continuation completes the Crown condition/roll-host work using
`CombatAction.CONDITION_RULES` and the existing shared roll/lifetime owners.
S-235, S-246 and S-248 are accepted. S-247's reachable level-3 Open Hand
consumers now finish its Crown portion; the full slice remains partial only for
level-17 Quivering Palm's action and production-save proof, outside Crown.

Verified through `condition_recovery_flow` and its automatically paired
fresh-process `condition_recovery_reload` on the supported Windows Godot runner:

- Actual player HUD/turn budgets refuse Actions and Bonus Actions while generic
  Stunned/Incapacitated retain movement. Restrained/Grappled retain an action
  turn at Speed 0; the old whole-turn skip prevented attacks, spells and escape.
  Immobile incapacitated actors end their unusable turn. Poisoned has no invented
  turn damage. Both live actor kinds use Petrified poison immunity/resistance.
- Actual HUD Invisibility, Darkness and Dancing Lights casts end immediately on
  Incapacitated through the live owner: exact recipient sources, zone/obscurement
  and lights are removed. Independent grants survive. Healing/damage preserve
  explicit sleep/Prone except where the source declares its own ending.
- Live room owners also end managed concentration and preserve movement under
  generic Stunned/Incapacitated. Entering a room already Unconscious drops the
  exact held copy. An active-room save is refused; an allowed entrance checkpoint
  and fresh process restore the ground copy once and retain independent sleep/
  Prone sources without serializing the transient scene handler.
- S-246: actual aggressive/defensive AI turns cover the movement/action gates and
  conscious Prone standing versus Speed 0. Actual encounter intent/commands cover
  multiple exact charm/fear sources, colon-containing actor identities, unseen
  fear-source mode removal, unknown Hidden versus known Invisible locations,
  Blinded spell refusal and special senses. Existing S-190/S-191 perception is
  reused. An accepted command becoming illegal during a real save chooser is
  refused before slot/Inspiration/damage settlement. Attacks/spells refresh live
  facts after choices; Opportunity Attacks recheck before paying the Reaction.
  Defensive retreat no longer proposes an out-of-range melee attack. Monster
  spell projections preserve declared permissions, stable identity and distinct
  cast serials; two real casts spend one slot each.
- S-247 delivered boundary: Character/monster/spell STR/DEX auto-failures emit no
  dice for Paralyzed, Stunned, Unconscious and Petrified. Actual HUD and monster
  spell paths bypass eligible roll tokens and optional Inspiration choices.
  Restrained DEX Disadvantage cancels once against Advantage; monster save
  receipts retain the mode, base modifier and signed Bless/Bane dice. Existing
  logic checks also protect Indomitable/Disciplined Survivor non-expenditure.
- S-248: both existing Cunning Hide branches use actual proficiency/expertise,
  Exhaustion and Poisoned modes, spend once, and refuse repeat submissions.
  Actual camp-rest ambush, monster zone/tether escape/rescue and Character tether
  escape use the shared check owners. Tether outcomes retain their captured
  check. Social charm supports either actor kind as the actual target. Existing
  check/token tests retain replacement receipts; this does not add S-224 menus.

`crown_condition_finish_flow` and its paired fresh-process reload additionally
verify the remaining Crown consumers:

- S-235 initiative uses `InitiativeTracker.roll_result` for encounter actors,
  familiars, late-created own turns and rolled shared groups. Invisible and
  Incapacitated modes cancel once and Exhaustion applies once. A rolled group
  uses its first authored member's live modes/DEX even when another joins first
  or that first member is downed. Its captured count survives empty/rebuilt
  groups without rerolling; owner-count and after-owner policies still inherit.
- Offensive monster casts retain one transient Character lifetime adapter per
  actual monster. All encounter reconciliation sees those owners; shared
  payload application, exact-source replacement, expiry and Incapacitated/death
  cleanup use the existing owners. Actual HUD Darkness/Dancing Lights followed
  by massive Character death also clean through the live owner immediately.
  Mixed typed packets in one damage occurrence
  produce one concentration save, including temp-HP-only damage; prevention
  produces none. The real Portent chooser serializes later damage, refuses turn
  advancement and pays one token once. Mixed Flurry/concentration prompts
  settle in order without overlapping dialogs. Monster sources end before encounter
  capture/party checkpoints; fresh-process recovery has no orphaned NPC source.
  This completes the existing single/multi-target monster cast host; it does not
  add AI area/marker spell selection or a second monster spell interpreter.
- S-247 Open Hand is executable level-3 subclass data. Actual Flurry hits offer
  Addle, Topple or up-to-15-foot Push without another Focus/Bonus Action payment.
  Topple/Push use shared saves, no-roll automatic failures and captured
  Restrained/Bless/Bane receipts. Addle blocks only Opportunity Attacks until
  target start. Prone persists through a Grappled target's turn. Push uses legal
  forced movement with no Opportunity Attacks, stops at blockers, and retains
  the paid remaining strike for retargeting when out of reach. Stale choices
  cannot add consequences or repeat payment; a renamed JSON feature loads and
  runs through the same HUD route. An allowed checkpoint/fresh process restores
  acquired Open Hand and remaining Focus without replay.

Remaining scope is explicit:

- **S-247 remains partial only outside Crown:** level-17 Quivering Palm is still
  disabled and lacks its actual action/save proof. Keep it in the standard roadmap.
- A full 200-object room retains equipped gear and reports an unrepresentable
  drop rather than losing a copy or making an invalid checkpoint.
- S-236 owns full Grapple/Shove; S-237 owns legal Hide/DC 15 and ordinary action
  controls; S-239 owns voluntary standing/crawling/jumping. Current conscious
  turn-start standing spends half movement. None is silently accepted here.

The final selected condition/combat/spell/class/check-context/persistence and
Barbarian/Bard/Cleric logic run passed 5,697 checks. The independent reviewer
ran the supported conditions checks separately: 62 passed, zero failed.
`core12_audit_repairs`, `spell_effect_lifetime`,
`combat_ai_loop`, `monk_action_flow`, `perception_flow`, `entangle_spell_flow`,
`tether_group_flow` and its recovery probes passed. The historical mixed
encounter's 22 failures were reproduced, then its stale spell permissions and
post-conversion double-healing assertions were repaired. Its final Shield test
also tried to attack with the Fighter it had just disintegrated: the new refusal
is correct, and a live attacker now tests Shield. The mixed encounter and Ranger
Blindsight scenario pass; the latter now has an explicit fixture spell permission.
One independent reviewer checked source identity, stale choices, mode ownership,
cleanup and checkpoint behavior. Their massive-death cleanup and mixed-dialog
findings were reproduced through actual HUD paths and fixed. The old Monk
action fixture now starts a real new turn, clearing its previous paid Flurry
sequence along with the budget; resetting only its budget was stale. Raw logs
remain in ignored test artifacts.

### Assignment boundaries and completion checks

- The chooser, item types/measurements, modes/source ownership and the bounded
  PR25–37 controls have been handed off. Continue the remaining placement hosts. Monster maximum HP,
  degradation and explicit death can also start without the world branches, but
  give overlapping Character/inventory/combat edits a single owner at a time.
  Coordinate further pickers with the existing chooser owner. Extra Attack/AC
  upgrade consumers are a separate assignment from source ownership, even where
  they share S-084/S-085; they must not be silently added to that existing job.
- Reuse delivered created-actor authority and combat factory controls; complete
  the remaining placement hosts (item-projection controls are now delivered). Located source-end/world outcomes
  then feed ground drops, object anchors and hazard successors; vessel work
  follows reversion and containment. These are dependency branches, not a demand
  to finish P2 through P8 in order.
- Source-declared behavior stays in JSON with no content-ID registration. Use
  neutral/renamed fixtures for engine proof; pin SRD 5.2.1 clauses separately for
  real content. No new universal GM system, creature interpreter, pack service or
  save migration is a prerequisite. Native Wild Shape and catalog-wide conversion
  remain separate consumers after their replacements cover the actual rules.
- An assignment finishes with the real supported input/choice path, once-only
  costs/effects, cancel/stale/refusal/cleanup checks and an independent focused
  review for shared combat or persistence changes. Add both save DTO checks and
  fresh-process recovery when durable state changes; retain existing checkpoint
  limits. Run the supported Windows runner serially, using the affected logic
  groups/scenarios in [testing](../testing.md). Structural Python checks cannot
  certify gameplay. Update the owning mechanics contract and this registry's
  accepted boundary; do not increase the slice count for these continuations.

<a id="accepted-bounded-batches"></a>

## Accepted bounded implementations — Batches 034–046

Batches 034–046 add 26 accepted bounded implementations and production fixtures.
The owner's review, repair and merge instruction was acceptance of that work;
the former `Built; acceptance open` labels incorrectly required another sign-off.
The linked reviews retain their original findings and evidence; later ownership
and interruption repairs are reflected in the boundaries below. Original row
requirements remain intact: object/hazard successors in S-120,
the vessel branch of S-165 and other listed gaps remain follow-up
work. Acceptance neither silently narrows those requirements nor certifies catalog
content. Fixture numbers do not establish SRD rule correctness.

| Slices | Accepted evidence | Implemented boundary and remaining limit |
|---|---|---|
| <a id="vs-113"></a><a id="vs-114"></a>S-093 / S-119 | VS-113/114: Batch 034 review | No-roll Death Saves and source-declared zero-HP damage aftermath. Threshold death without damage, already-zero targets and native Disintegrate conversion remain outside this host. |
| <a id="vs-115"></a><a id="vs-116"></a>S-130 / S-126 | VS-115/116: Batch 035 review | Character-owned maximum-HP deltas, periodic/rest boundaries and monster riders; scoped weapon profiles and spell save DCs. Dictionary creatures, spell attack/range changes and a damage-type picker remain outside this host. |
| <a id="vs-117"></a><a id="vs-118"></a>S-086 / S-060 | VS-117/118: Batch 036 review | Shared-spell source-end damage/condition follow-ups and exact-copy last-charge payment through the item-charge cast path. Other source kinds, located areas and fully enforced degraded-property retention remain open. |
| <a id="vs-119"></a><a id="vs-120"></a>S-103 / S-084 | VS-119/120: Batch 037 review | Rest/activation mode grants and data-only parameter upgrades, with class/subclass saved ownership. Species, feat and item feature acquisition/reconstruction remains open. |
| <a id="vs-121"></a><a id="vs-122"></a>S-104 / S-085 | VS-121/122: Batch 038 review | Declared hit/turn-start switch windows, mode additions/removals and exclusive upgrades. This is the mode-choice host, not general Extra Attack, AC or mastery replacement. |
| <a id="vs-123"></a><a id="vs-124"></a>S-154 / S-131 | VS-123/124: Batch 039 review | Source-linked bounded actor templates and declared death when a Character's source-owned maximum HP reaches zero. Generic dictionary-creature persistence and broader creation clauses remain open. |
| <a id="vs-126"></a><a id="vs-125"></a>S-120 / S-163 | VS-126/125: Batch 040 review | A declared successor actor tied to final death, plus reversible self projections retaining selected statistics and resources. Successor hazards/objects and native Wild Shape conversion remain open. |
| <a id="vs-127"></a><a id="vs-128"></a>S-161 / S-164 | VS-127/128: Batch 041 review | Exact-copy/owned-actor bonds and merged/worn policies; the S-164 ground continuation above replaces backpack set-aside with actual persistent-room/combat drops. |
| <a id="vs-129"></a><a id="vs-130"></a>S-162 / S-165 | VS-129/130: Batch 042 review | Declared linked-copy loss/replacement and one exact item copy projected into a combat actor. Identity, state and allowed checkpoints persist; fuller zero-HP overflow/reset policies belong to S-166. |
| <a id="vs-131"></a><a id="vs-132"></a>S-196 / S-202 | VS-131/132: Batch 043 review | Exact non-nested compartment contents and declared curse removal/lingering policies. These do not establish arbitrary container nesting or every curse's source rules. |
| <a id="vs-133"></a><a id="vs-134"></a>S-210 / S-203 | VS-133/134: Batch 044 review | Declared attached parts/required sets and listed magical-property suppression/destruction. Broader equipment properties need their own supported consumers. |
| <a id="vs-135"></a><a id="vs-136"></a>S-064 / S-168 | VS-135/136: Batch 045 review | Carried-item active-time budgets and source-owned restraint tethers to a Character caster. Active storage refuses; [VS-147](#character-tether-groups) extends this to group recipients and independent object anchors. |
| <a id="vs-137"></a><a id="vs-138"></a>S-066 / S-169 | VS-137/138: Batch 046 review | One qualified item job per participant, daily progress and immediate loss/rest interruption; declared tether rescue checks/damage. Helpers are party members without a spatial co-location check; [VS-147](#character-tether-groups) covers exact object and Character relations. |

The [mode/form/item state contract](../mechanics/source-benefit-carriers.md#modes-forms-and-exact-item-state)
records the repaired ownership and interruption rules. New fixtures should use
the existing modules instead of rebuilding these bounded hosts.

## Verified baseline

| Slice | Phase | Capability coverage | Accepted evidence | Finish line retained |
|---|---|---|---|---|
| S-001 — Boolean fact eligibility | P1 | V-001 | [VS-01](#vs-01) | Existing ordered fact comparisons; retain VS-01's exact allowlist. |
| S-002 — Current source-owner relationship | P1 | V-002 | [VS-02](#vs-02) | Retain the source-owner relation demonstrated by VS-02. |
| S-003 — One earlier typed damage component | P1 | V-006 | [VS-03](#vs-03) | Retain exact step/target/type and raw/resolved/HP-loss selectors. |
| S-004 — Arithmetic and captured caster/cast inputs | P1 | V-001, V-007 | [VS-04](#vs-04) | Retain current arithmetic, rounding, live caster and selected-slot leaves. |
| S-005 — Earlier-result gate across continuation | P1 | V-011 | [VS-05](#vs-05) | Retain demonstrated positive component gate through suspended work. |
| S-006 — Exact-source numeric pools | P2 | V-027, V-038 | [VS-06](#vs-06) | Retain exact source quantity, formula capacity, spend, growth/clamp/removal. |
| S-007 — Completed-rest numeric-pool recovery | P2 | V-044, V-048 | [VS-07](#vs-07) | Retain fixed Short Rest/fill Long Rest completion and actor eligibility. |
| S-008 — Combat-turn and owner-turn rider limits | P2 | V-004, V-041 | [VS-08](#vs-08) | Retain once-per-turn/target/owner-interval locks, including actual off-turn use. |
| S-009 — Numeric-pool checkpoint recovery | P2 | V-057 | [VS-09](#vs-09) | Retain validated allowed-checkpoint recovery without acquisition replay. |
| S-010 — Bounded owned dice activation | P2 | V-038 | [VS-10](#vs-10) | Retain accepted one/two-die activation and exact source costs. |
| S-011 — Fixed numeric-pool exchange | P2 | V-039 | [VS-11](#vs-11) | Retain exact-source 2-for-1 exchange and full-fit refusal. |
| S-012 — Source-owned timed numeric self-grant | P2 | V-027, V-049, V-057 | [VS-12](#vs-12) | Retain fixed AC self-grant, campaign expiry/removal and checkpoint identity. |
| S-013 — Next matching melee-hit grant | P2 | V-010, V-027, V-051, V-057 | [VS-13](#vs-13) | Retain oldest qualifying fixed typed grant and final-hit consumption. |
| S-014 — Cooldown after expiry/dismissal | P2 | V-045, V-056, V-057 | [VS-14](#vs-14) | Retain captured cooldown deadline and exact-source cleanup. |
| S-015 — Source-owned expiring Temporary HP | P2 | V-027, V-052, V-057 | [VS-15](#vs-15) | Retain keep-higher provenance, surviving amount and expiry/replacement. |
| S-016 — Deterministic numeric breakpoint lookup | P1 | V-007 | [VS-16](#vs-16) | Retain current formula inputs and deterministic numeric table values. |
| S-017 — Earlier-step typed damage sum | P1 | V-006, V-011 | [VS-17](#vs-17) | Retain one explicit measure/type across settled target outcomes. |
| S-018 — Owned fixed failed-save bonus | P3 | V-010, V-014 | [VS-18](#vs-18) | Retain one optional owner bonus before rolled shared-spell save consequences. |
| S-019 — Converted-success payment | P3 | V-035 | [VS-19](#vs-19) | Retain both existing save-bonus policies and upfront availability. |
| S-020 — Explicit failed-save success override | P3 | V-013 | [VS-20](#vs-20) | Retain numeric fields/DC and explicit success for one rolled owned save. |
| S-021 — Weapon Attack/Extra Attack post-roll bonus | P3 | V-010, V-014, V-035 | [VS-21](#vs-21) | Retain captured swings, final Shield result, once-only action/source costs. |
| S-022 — Flat/ordered shared-spell attack bonus | P3 | V-010, V-014, V-035 | [VS-22](#vs-22) | Current pair 2: actual spell controls, captured roll, final riders, original slot and following damage/ordered continuation once. |
| S-023 — Captured single source die bonus | P3 | V-014, V-035, V-038 | [VS-23](#vs-23) | One accepted d6/d8 bonus in the checked save/weapon/shared-attack domains; both payment policies, no die on query/refusal/replay, exact source and retained later-choice receipt. |
| S-024 — Boolean combinations and missing facts | P1 | V-001 | [VS-27](#vs-27) | Retain nested typed predicates and missing-safe three-valued eligibility on ordered shared-spell steps. |
| S-025 — Actor/action/item/source fact bindings | P1 | V-001 | [VS-28](#vs-28) | Retain exact actor, target, action, material copy, spell and source bindings through the combat shared-spell host and choice continuation. |
| S-028 — Purpose-aware checks and tools | P1 | V-003 | [VS-24](#vs-24) | Loaded EventDialog event/choice checks carry task, purpose and optional tool; an exact owned copy grants only its matching benefit, with ordinary no-tool/no-bonus checks and context/source receipt retained on closure. |
| S-094 — Owned post-roll ability-check modifier | P3 | V-014, V-035 | [VS-25](#vs-25) | Loaded EventDialog skilled/ability-only and choice-owned failed checks retain fixed/die adjustments, both payment policies, native bonuses, final closure receipts, completed replay refusal and host replacement/cancellation. |
| S-105 — Mandatory-new natural/test reroll | P3 | V-089 | [VS-26](#vs-26) | Loaded EventDialog event/choice checks keep the new natural or whole test even when worse; retain declared mode/bonus policy, original and new receipts, floor stages, exact source cost and one consequence, with stale-source/replay/lifecycle guards. |

## P1 — Facts, results and grants

| Slice | State | Capability coverage | Build and acceptance finish line | After |
|---|---|---|---|---|
| S-024 — Boolean combinations and missing facts | Verified (VS-27) | V-001 | Author nested AND/OR/NOT and typed comparisons; absent facts have an explicit result, with no silent truth or coerced values. | S-001 |
| S-025 — Actor/action/item/source fact bindings | Verified (VS-28) | V-001 | Bind the actual actor, target, action, item copy, spell and source; the same field name cannot read a different entity by accident. | S-024 |
| S-026 — Ally/enemy/willingness and giver relations | Verified (VS-36) | V-002 | Read represented ally/enemy relation and explicit willingness; charm/mark queries identify their exact giver rather than a condition name. | S-002, S-025 |
| S-027 — Distance to another actor or source | Verified (VS-37) | V-002 | Evaluate distance against an actual related actor/source; removal and moved participants change only live queries. | S-026 |
| S-029 — Required senses and causal save purpose | Verified (VS-38) | V-003 | Carry actual sensory requirements and avoid/end/maintain reasons; Constitution saves for different causes remain distinct. | S-028 |
| S-030 — Round and actor action history | Verified (VS-39) | V-004 | Read first round, first own turn and whether an actual target acted/was attacked since an explicit boundary; reset on the named event. | S-008 |
| S-031 — Damage-since-boundary history | Verified (VS-40) | V-004, V-006, V-057 | Track actual settled damage by actor/source and declared time/turn boundary; attempted, prevented and HP-loss amounts stay distinct. | S-030, S-003 |
| S-032 — Physical size/mass/material/equipment facts | Verified (VS-100; bounded represented combat host) | V-005 | Represent/query size, mass, material/thickness and worn/carried/fixed status on actual actors and copies; unknown values refuse eligible-only actions. | S-025 |
| S-033 — Plane and available-space facts | Verified (VS-101; represented combat, room and travel placement hosts) | V-005 | Represent actual plane/location and free space for a body or object; facts query placement without themselves moving or creating anything. | S-032 |
| S-034 — Prior-result identity and additional measures | Verified (VS-33) | V-006 | Bind selected step/target/component plus prevented, absorbed or healed quantity; result IDs survive a later choice without reading live HP as the receipt. | S-003, S-017 |
| S-035 — Declared multi-result reducers | Verified (VS-41) | V-006 | Sum/min/max only explicitly selected results/components, preserve rounding and handle empty selections explicitly; reuse existing sum for its accepted case. | S-034 |
| S-036 — Source die/choice inputs and capture policy | Verified (VS-43) | V-007 | Expose an exact source die and chosen numeric value to formulas; declared capture versus reevaluation survives source/actor changes. | S-016, S-023 |
| S-037 — Class-level inputs and declared progression tables | Verified (VS-44) | V-007 | Distinguish character level from each class level; bounded numeric/die-size tables select a declared row without inventing missing data. | S-036 |
| S-038 — Natural-d20 and final-total floors | Verified (VS-45) | V-008 | Apply a declared floor to natural or final total separately; retain provenance and ordinary critical/miss rules for the actual roll domain. | S-023 |
| S-039 — AC alternatives and score setting | Verified (VS-46) | V-009 | Choose among legal base AC formulas; score setting/floors/caps remain distinct from permanent increases and conditional additive modifiers. | S-024, S-004 |
| S-040 — Recipient choice and overlapping modifiers | Verified (VS-47) | V-009 | Apply declared stacking/exclusivity and let the recipient choose among incompatible equivalent protections; removal restores the still-owned alternative. | S-039 |
| S-041 — Authored roll/damage window context | Verified (VS-31) | V-010 | Expose declared before-roll, after-natural, provisional outcome and pre-/post-damage windows with exact kind/source/target receipt; answer one window once. | S-023, S-025 |
| S-042 — Cast-completion and source-end context | Verified (VS-70) | V-010 | Expose school, actual paid slot, completed cast and exact source-end reason to eligible consumers; emitted facts are not an automatic grant of another action. | S-041 |
| S-043 — Margin and post-settlement HP gates | Verified (VS-34) | V-011 | Branch on success/failure margin and settled HP/receipts; don't treat provisional roll or current unrelated HP as the final result. | S-005, S-034 |
| S-044 — All/any/count child-result gates | Verified (VS-42) | V-011 | Evaluate grouped attack/save results for the declared targets and steps; suspended children cannot prematurely satisfy all/any/count. | S-043, S-035 |
| S-045 — Filtered progression choice acquisition | Verified (VS-57) | V-025 | Acquire declared option count with level/class/fact filters and duplication policy through a real choice route; invalid choices pay/grant nothing. | S-024 |
| S-046 — Replace choices with dependent grants | Verified (VS-58) | V-025, V-027 | Replace an existing selection while validating its dependents; remove only the replaced exact source or refuse without partial revocation. | S-045, S-026 |
| S-047 — Starting versus multiclass grants | Verified (VS-68) | V-026, V-027 | Apply the declared proficiency/expertise/equipment grants once at the correct acquisition boundary; multiclass entry uses its own grant set. | S-045 |
| S-048 — Level-based permanent deltas | Verified (VS-69) | V-026, V-007, V-057 | Apply ability/max-HP/proficiency progression once, with class/character levels distinguished; checkpoint recovery must not replay the grant. | S-047, S-037 |
| S-049 — Item/cast/progression source carriers | Verified (VS-59) | V-027, V-057 | Attach reusable benefits to an exact item copy, cast or progression acquisition; removal/unequip ends that source only and allowed reload retains identities. | S-006, S-046 |
| S-050 — Benefit acquisition/removal through real controls | Verified (VS-60) | V-027 | Route class/item/cast acquisition and deliberate removal to the same source rules; independent identical sources remain independently queryable. | S-049 |

## P2 — Pools, time and effect state

| Slice | State | Capability coverage | Build and acceptance finish line | After |
|---|---|---|---|---|
| S-051 — Dice-pool progression and captured faces | Verified (VS-61) | V-038, V-007, V-057 | Use declared per-source capacity/die tables; retained rolled dice have distinct identities even for equal faces, and upgrades follow explicit snapshot policy. | S-010, S-036, S-037 |
| S-052 — Slot-to-pool exchange selectors | Verified (VS-82; numeric destinations) | V-039, V-031 | Select eligible exact slot/pool and declared quantities; fit and affordability validate before either side changes, preserving Pact versus ordinary slots. | S-011, S-135 |
| S-053 — Dice/quantity and cross-actor exchanges | Verified (VS-83; captured-dice/inventory payments) | V-039 | Exchange declared dice or represented inventory quantities between eligible sources/recipients atomically; no currency is invented solely for this slice. | S-052, S-051, S-026 |
| S-054 — Budgeted slot/pool recovery | Verified (VS-91; budgeted Character recovery) | V-040 | Choose expended quantities within a formula budget and exclusions; original pool identity and no-overcapacity rules survive cancellation or refusal. | S-007, S-137 |
| S-055 — Outcome-selected resource recovery | Verified (VS-92; actual paid-result recovery) | V-040 | Recover lowest eligible or lower-than-paid quantities from the actual result/slot, not a guessed caster level or another pool. | S-054, S-043 |
| S-056 — Own-turn, round and first-round limits | Verified (VS-54) | V-041, V-004 | Author own-turn eligibility and round/first-round limits separately from existing once-per-turn locks; off-turn actions cannot borrow an own-turn allowance. | S-008, S-030 |
| S-057 — Per-roll and per-active-instance limits | Verified (VS-55) | V-041 | Lock an option to one actual result/effect instance; an unrelated roll, duplicate source or new activation has its own identity. | S-056, S-041 |
| S-058 — Conditional payment waiver | Verified (VS-56) | V-042 | Waive only the declared cost for a qualifying parent action/source; other budgets and option locks still apply, with refusal before side effects. | S-023, S-056 |
| S-059 — Payment replacement and free die use | Verified (VS-106; bounded captured-die rider replacement) | V-042, V-023 | Substitute a declared payment or allowed free die without consuming the original pool; don't waive a sibling feature's cost or duplicate its roll. | S-058, S-051, S-123 |
| S-060 — Last-charge aftermath on exact copies | Verified (VS-118; exact-copy item-charge payments) | V-043, V-079 | After a real spend, trigger declared depletion roll/destruction/degradation on that exact copy once; preserve the declared surviving mundane properties. | S-049, S-042 |
| S-061 — Current versus lifetime capacity/overflow | Planned | V-043 | Keep cumulative received energy and current spendable energy separate; validate capacity, overflow outcome and any gain/spend aftermath once. | S-060, S-006 |
| S-062 — Turn-start/Initiative floor recovery | Verified (VS-62) | V-044, V-041 | Recover one/fill/up-to-floor at the declared actual event, with mutually exclusive choices and exact-source quantities; no refill from location changes. | S-007, S-056 |
| S-063 — Dawn/dusk/cooldown random recovery | Verified (VS-93; dawn/dusk/cooldown occurrences) | V-044, V-045 | Apply declared fixed or rolled recovery at campaign-time events; late observation/time jumps don't repeatedly roll or extend a captured cooldown. | S-062, S-014 |
| S-064 — Pause/resume cumulative active time | Verified (VS-135; carried-item cumulative active time) | V-045, V-057 | Accumulate qualified on-time across interruptions without restarting fuel/flight allowance; persisted source deadlines and cooldown start remain separate. | S-014, S-049 |
| S-065 — Cumulative distance allowance | Planned | V-045 | Spend actual eligible travel distance across pause/resume and mode changes; no charge for failed movement or fresh allowance on reactivation. | S-064, S-179 |
| S-066 — Qualified work/study progress | Verified (VS-137; one qualified item job per participant) | V-046, V-057 | Accumulate actual eligible work with proximity/concentration/participants and daily rest; leaving/interruption follows authored keep/reset policy. | S-064, S-032 |
| S-067 — Work deadline and paid-material interruption | Planned | V-046 | Enforce time window and qualified hours independently; expiry/interruption loses only specified progress/material and completion fires once. | S-066 |
| S-068 — Scheduled repeat saves | Verified (VS-94; turn/elapsed repeat saves) | V-047 | Declare target-turn or elapsed-time repetition and eligibility; each due attempt resolves once with its source/recipient and original purpose. | S-029, S-041 |
| S-069 — Counted saves and staged conditions | Verified (VS-95; counted staged conditions) | V-047, V-057 | Count qualifying successes/margins and transition/end linked conditions by explicit routes; other cures or source removal cannot erase unrelated stages. | S-068, S-043 |
| S-070 — Rest-start expiry and actor-specific duration | Verified ([VS-152](#vs-152); rest lifecycle, rest-start expiry, actor-specific duration and exploration spell persistence) | V-048 | Separate starting a rest, eligible elapsed duration, interruption and successful completion; authored Trance/duration rules don't grant benefits at start. | S-007, S-064 |
| S-071 — Benefit-only recovery and Hit Dice | Planned | V-048 | Apply immediate declared rest-like benefits without falsely emitting rest completion; select actual Hit Dice/cost/amount only for eligible actors. | S-070, S-054 |
| S-072 — Action/status/equipment/range termination | Verified (VS-71) | V-049 | End an exact source on declared attack/cast/movement/status/gear/range event, preserving sources that don't match and the actor whose event matters. | S-012, S-042, S-026 |
| S-073 — Causal damage exceptions to termination | Verified (VS-72) | V-049 | Use settled causal source identity to exempt only specified damage; ordinary unrelated damage still ends the grant when required. | S-072, S-034 |
| S-074 — Suppression without removing condition | Verified (VS-73) | V-050, V-057 | Mask qualifying condition effects while retaining original source/clock; suppression ending restores only unexpired conditions and never reacquires them. | S-072 |
| S-075 — Recipient/source-specific suppression | Verified (VS-74) | V-050 | Overlapping suppressors and eligible recipients are independent; movement/removal of one suppressor cannot restore a condition another still masks. | S-074, S-026 |
| S-076 — Next selected attack/result grant | Planned | V-051, V-014 | Match actor/target/attack kind and consume at the declared roll/hit boundary; nonmatching events retain the grant, and ordered sources consume only as declared. | S-013, S-057, S-026 |
| S-077 — Next own-source save or post-movement event | Planned | V-051 | Match the exact originating spell/movement and beneficiary; consume a captured grant only when its declared qualifying event occurs before expiry. | S-076, S-049 |
| S-078 — Temporary-HP replacement choice | Verified (VS-84; recipient Keep/Replace) | V-052, V-009 | Offer recipient choice between actual current and incoming Temporary HP without resetting the retained supplier/expiry; reject stale choices before replacement. | S-015, S-040 |
| S-079 — Cross-actor Temporary HP and linked benefit | Verified (VS-85; cross-actor linked AC/saves) | V-052, V-054, V-057 | Supplier and recipient differ; retain benefit only while that source's qualifying Temporary HP survives, with replacement/removal/expiry ending it exactly once. | S-078, S-082 |
| S-080 — Dynamic aura bearer/recipient membership | Verified (VS-75; directly owned Character aura host) | V-053 | Recompute eligible moving recipients, range and suppression using giver values separately from bearer/recipient; exit removes only benefits requiring membership. | S-027, S-075 |
| S-081 — Chosen aura and lingering entry benefits | Verified (VS-86; chosen aura and timed entry receipts) | V-053 | Choose overlapping aura protection and retain explicitly timed entry benefits after exit; entering twice cannot restart a use beyond its declared policy. | S-080, S-040 |
| S-082 — Captured die/token/permission transfer | Verified (VS-63) | V-054, V-057 | Give an exact recipient a source-linked captured grant; generation level/die/permission and expiry don't change when giver later levels or removes another grant. | S-051, S-049 |
| S-083 — Recipient use budgets and shared rolled value | Verified (VS-64; shared weapon-attack bonus) | V-054 | Recipient spends its own declared Reaction/action; a shared one-time rolled bonus is captured once and not independently rerolled for every beneficiary. | S-082, S-041 |
| S-084 — Rule parameter upgrades | Verified (VS-120; owned mode parameter upgrades) | V-055 | Change count/die/targets/end predicates of an existing owned rule through data once; don't mutate catalog data or duplicate the base benefit on reload. | S-036, S-049 |
| S-085 — Rule options and exclusive replacements | Verified (VS-122; mode options and parameter alternatives) | V-055, V-037 | Add/remove legal modes/permissions/masteries through source-owned upgrades; mutually exclusive Extra Attack/AC policies remain alternatives. | S-084, S-103 |
| S-086 — Source-end reason and located aftermath | Verified (VS-117/145; shared spells, self modes, exact items and created actors) | V-056 | Emit one final owned state/origin for expiry/dismissal/destruction/death; declared follow-up effects fire once and don't conflate end reasons. | S-014, S-072 |
| S-087 — Source-end child effect/timer continuation | Verified (VS-145; represented-room heal/object/entry-area children) | V-056 | Run a declared heal/hazard/timer from the captured end event, preserving final location and costs across any child choice; delayed end observation doesn't relocate it. | S-086, S-034 |
| S-088 — Ordered procedure position | Planned | V-081, V-057 | Retain exact next procedure step and choice/deadline across interruption, allowed reload and reset; sequence position isn't a use pool. | S-214, S-064 |
| S-089 — Remaining faces/cards and replacement | Planned | V-081 | Track exact remaining membership; equal faces/copies stay separate, with declared discard/replace/reset and no redraw on replay. | S-088, S-051 |
| S-090 — Escalating DC/chance and reset history | Verified (VS-96; owned repeat-save DC history) | V-088, V-057 | Calculate DC/risk from owned attempts; increment only at the stated attempted/accepted/result boundary and reset only at the declared event. | S-016, S-062, S-043 |

## P3 — Rolls and decisions

| Slice | State | Capability coverage | Build and acceptance finish line | After |
|---|---|---|---|---|
| S-091 — Declared Advantage/Disadvantage policy | Verified (VS-29) | V-012 | Add/cancel/forbid eligible modes with source exemptions before the roll; replacing a natural result does not count as changing its mode. | S-024, S-041 |
| S-092 — Explicit attack/save success and failure | Verified (VS-30) | V-013 | Force the declared hit/miss/save outcome at its authorized window while preserving numeric roll fields; no invented natural 20 or premature consequence. | S-020, S-041 |
| S-093 — No-roll outcome and Death Save cancellation | Verified (VS-113; Character no-roll Death Saves) | V-013 | Declare eligible automatic outcome/canceled upcoming Death Save before consequences; no d20 is rolled or numeric bonus offered when the rule says no roll. | S-092, S-117 |
| S-095 — Subtract total or change defending AC | Verified (VS-32) | V-014 | Offer a qualifying downward total/defensive AC change after a provisional hit; final miss prevents damage-side spending and exposes its new result. | S-023, S-041 |
| S-096 — Off-turn and creature-owned attack choices | Planned | V-014 | Extend the same operation to Opportunity/reaction attacks and data-owned creature sources through their actual control/AI routes; exact roll and budget ownership remain. | S-023, S-057, S-156 |
| S-097 — Another actor's optional roll intervention | Verified (VS-65; fixed helping weapon-attack modifier only) | V-014, V-013, V-035, V-089, V-090 | Select the legitimate helping/defending source and its budget for an already-supported modifier/outcome/reroll/token operation at its authorized window; wrong owners cannot settle, and follow-up actions share the same occurrence. | S-095, S-083 |
| S-098 — Independent save/miss damage and riders | Verified (VS-35) | V-015 | Choose damage scale and rider eligibility independently for each settled success/failure/miss; a half-damage miss doesn't grant a hit-only rider. | S-022, S-043 |
| S-099 — Evasion and chosen recipient exemptions | Verified (VS-50) | V-015 | Author eligibility and chosen target exceptions for the actual occurrence; one recipient's mapping cannot alter others or turn saved into a different roll. | S-098, S-026 |
| S-100 — Other declared result-payment predicates | Verified (VS-51) | V-035 | Commit/refund/reserve only the chosen resource when its explicit success/failure predicate matches; preserve required upfront funds and one final outcome across suspension. | S-019, S-094, S-043 |
| S-101 — One integer budget across recipients | Verified (VS-66; HP/Temporary HP) | V-036 | Choose eligible recipients and integer amounts under total/count/per-target caps; finalize once, with declared unspent/cancel policy and no partial payment on refusal. | S-023, S-026, S-036 |
| S-102 — Roll-derived and dice-count allocations | Verified (VS-67; HP/Temporary HP) | V-036, V-038 | Allocate one captured rolled total or selected owned dice among recipients; don't reroll per recipient or double-spend the original quantity. | S-101, S-051 |
| S-103 — Rest/per-activation mode choices | Verified (VS-119; class/subclass rest and activation modes) | V-037, V-025 | Select a declared mode at rest or activation and replace its owned grants; permanent progression choices remain different and parent use/lifetime doesn't restart. | S-045, S-049 |
| S-104 — Per-hit/turn-start mode switches | Verified (VS-121; declared hit and turn-start mode windows) | V-037 | Change only legal mode parameters at the declared hit/turn event; earlier settled outcomes and parent activation cost/deadline stay fixed. | S-103, S-056 |
| S-106 — Chosen old/new reroll with mode/bonus | Verified (VS-48) | V-089, V-012 | Offer old versus new only where declared; apply specified Advantage or level bonus to the new test without replaying spent tokens or effects. | S-105, S-091, S-037 |
| S-107 — Authored replacement-token generation/reset | Planned | V-090, V-013, V-057 | Generate/capture distinct visible/hidden owner tokens with declared reset and equal-face identities; reuse accepted pre-roll consumer, and reload cannot generate fresh values. | S-051, S-063 |
| S-108 — Post-roll natural-result token replacement | Planned | V-090, V-013 | Replace the natural result at a separately authorized failed/successful window using one exact token or fixed value; recompute totals/outcome without another d20. | S-107, S-041 |
| S-224 — Noncombat spell/check modifier choice hosts | Planned | V-014, V-013, V-035, V-089, V-090 | Route already-supported captured modifier/outcome/reroll/token choices in represented local-room/event exploration hosts; retain original actor/target/DC/AC and once-only costs across scene/control changes. | S-094, S-022, S-225, S-108, S-226 |
| S-225 — Weapon and shared-spell reroll consumers | Verified (VS-49) | V-089, V-012, V-014 | Reuse declared mandatory-new/chosen rerolls in actual weapon and flat/ordered shared-spell attack/save routes; preserve natural/critical rules, original profile/DC, token/source costs and later damage/step continuation. | S-105, S-106, S-022 |
| S-226 — Death Save and concentration roll choices | Planned | V-013, V-014, V-035, V-089, V-090 | Apply only source-authorized captured bonus/outcome/reroll/token operations to actually rolled Death Saves/concentration; preserve original failure/success policy, counters/zero-HP effects and earlier damage/cast payment once. | S-225, S-092, S-108, S-109 |

## P4 — Damage and consequences

| Slice | State | Capability coverage | Build and acceptance finish line | After |
|---|---|---|---|---|
| S-109 — Component versus whole-occurrence damage edits | Verified (VS-52) | V-016 | Apply declared fixed/formula reduction at the named incoming stage; retain component typing/overflow and record prevention before HP/aftereffects settle. | S-034, S-041 |
| S-110 — Precisely scoped mitigation bypass | Verified (VS-53) | V-016 | Bypass only declared resistance/immunity/ward/prevention layers for an eligible component; other layers and unrelated components still settle normally. | S-109 |
| S-111 — Linked split-damage settlement | Verified (VS-107; bounded damage hosts) | V-017 | Split one eligible incoming occurrence with declared rounding into actual recipients; preserve total, independent mitigation and original causal identity. | S-109, S-026 |
| S-112 — Redirect incoming damage to linked recipient | Verified (VS-108; bounded damage hosts) | V-017 | Transfer the declared share/all to another eligible actor without replaying attack/riders; missing recipient or refused choice follows declared fallback. | S-111 |
| S-113 — Incoming damage replacement/healing | Verified (VS-109; bounded damage hosts) | V-018 | Use qualifying raw/resolved amount at the specified stage to absorb/replace/heal, including declared immunity interaction; don't count prevented damage as HP loss. | S-109, S-034 |
| S-114 — Settled-damage countereffects and feedback limits | Verified (VS-110; bounded damage hosts) | V-018 | Create linked counter-damage/heal from actual taken/prevented amount, honoring declared recursion/causal limits so a response doesn't trigger itself forever. | S-113, S-034 |
| S-115 — Whole pending cast cancellation | Verified (VS-88) | V-019 | Cancel eligible pending spell effects by actual level/school/source, retaining specified spent costs and already-final facts; don't cancel unrelated casts. | S-135, S-042 |
| S-116 — One recipient's incoming effect negation | Verified (VS-90) | V-019 | Exclude only the qualifying recipient/step from an original cast, leaving other targets intact; reflection/retargeting remains a separate operation. | S-115, S-098 |
| S-117 — Authored zero-HP replacement eligibility | Verified (VS-111; bounded pre-defeat damage hosts) | V-020 | Reuse the existing zero-HP boundary with declared damage/critical/outright-death exclusions and replacement HP formula; intercept before unconsciousness/death. | S-004, S-109 |
| S-118 — Escalating-save zero-HP replacement | Verified (VS-112; exact source-owned attempt/reset history) | V-020, V-088 | At the same boundary resolve a declared save/DC history and increment/reset policy; failure uses original proposed outcome and success applies once. | S-117, S-090 |
| S-119 — Death/destruction distinct from ordinary HP loss | Verified (VS-114; source-declared zero-HP aftermath) | V-021 | Apply eligible instant death/destruction with declared gear/remains policy, preserving original identity and actual cause for later revival. | S-117, S-032 |
| S-120 — Aftermath successor actor or hazard | Verified (VS-126/145; actor successors and bounded source-end room objects/entry hazards) | V-021 | Create the declared actor/object/hazard from final death/destruction once at its actual location, with exclusions and retained/disposed gear as specified. | S-119, S-154 |
| S-121 — Required legal exit before outcome settlement | Verified (VS-144; combat and local-room single-target numeric saves) | V-022 | Choose/validate legal exit placement before final save/outcome; no space changes outcome only as authored, without premature movement or failed-save effects. Outcome-based bonus payment follows the final settled save. | S-033, S-043 |
| S-122 — Creation/arrival placement and failure costs | Verified (VS-139; combat/local-room creation, item controls, represented overworld random travel and size-based footprints) | V-022 | Validate required space before creation/arrival and apply the declared no-space cost/result; placement refusal never silently creates an overlapping actor. | S-121, S-135 |
| S-123 — Damage/healing dice removal and maximizing | Verified (VS-103; critical base-die cost boundary) | V-023 | Remove a declared dice quantity before rolling or maximize eligible dice; separate noncritical cost dice from critical/result multiplication. | S-010, S-034 |
| S-124 — Selected damage/healing dice rerolls | Verified (VS-104; authored healing policy and exact payment receipt) | V-023 | Reuse actual rolled-dice selection with declared eligibility/kept policy/count/cost; chosen dice reroll once and frozen siblings remain unchanged. | S-123 |
| S-125 — Critical and final-result multipliers | Verified (VS-105; explicit critical exclusion) | V-023 | Multiply the declared dice/component/result at its stated stage with explicit rounding; fixed bonuses, typed components and critical exclusions remain distinct. | S-123, S-109 |
| S-126 — Qualifying ability/die/type/attack/DC replacement | Verified (VS-116; weapon profiles and spell save DC; batch 085 extends spell profiles with S-140 cast fields) | V-024 | Build a scoped actual attack/cast profile with replaced/additive/inherited fields; chosen damage type or fixed attack/DC cannot mutate catalog or unrelated actions. | S-036, S-024 |
| S-127 — Reach/mastery and damage-type choice | Planned | V-024 | Offer legal per-hit/activation reach/mastery/type options for the qualifying profile; property source and selection timing remain explicit. Batch 067 boundary: damage-type choices at an authored `choice_window` are built (see [attack profiles](../mechanics/attack-profiles.md)); batch 077 hosts them per Extra Attack swing and batch 087 on Opportunity, Light/Nick, Cleave and created-creature turn attacks. PARTIAL: S-156 commanded actors, summon attacks, item-granted profiles; reach/mastery choices remain open. CXM-23 (2026-11-29): the property source is now item data — each weapon's `mastery`/`weapon_kind`/properties/`versatile_damage`, no weapon-ID map; renamed and variant copies train through their kind (checks in `src/fighter_checks.gd`). CXM-23 finish: mastery picks need proficiency; property-qualified proficiency (`martial_light`/`martial_finesse`, Monk and Rogue corrected); Loading limits one shot per exact copy per action instead of cutting Extra Attack; Push is an optional per-hit prompt; SRD normal/long ranges in weapon data. Creature attacks may author `mastery` (graze/push/sap/slow/topple/vex, optional `mastery_dc`) against player characters, as transient per-fight state; no Crown monster authors one yet. The nine SRD ammunition weapons declare `ammunition`/`ammunition_kind` with catalog arrows, bolts, sling and firearm bullets and needles. Checks: `src/cxm23_checks.gd`. Owner decision: Tactical Master stays a sheet preset (level 9, outside Crown). | S-126, S-103 |
| S-128 — Source-specific unrecoverable injury | Planned | V-085, V-057 | Record exact unhealable damage separately from other missing HP; ordinary heal/rest honors its amount, source cure removes only that restriction. | S-034, S-071, S-072 |
| S-129 — Unhealable damage through revival/recovery | Planned | V-085, V-067 | Apply declared injury policy to revival/allowed checkpoints while preserving healable deficits; source removal/cure restores eligibility without manufacturing healed HP. | S-128, S-176 |
| S-130 — Source-owned maximum-HP changes | Verified (VS-115; Character maximum-HP sources) | V-095, V-057 | Apply/remove source deltas or periodic reduction with current/max-HP clamps, floor and cure boundaries; equivalent sources cannot revoke one another. | S-048, S-109 |
| S-131 — Maximum-HP zero death/remains policy | Verified (VS-124; Character zero-maximum death) | V-095, V-021 | Use source-specific zero-limit death/remains behavior and recovery restrictions, distinct from current-HP zero and injury-specific healing blocks. | S-130, S-119 |
| S-132 — Redirect original incoming spell target | Planned | V-097 | Propose a legal alternate recipient for only the permitted original spell/step; retain original slot/parameters and settled earlier recipients, with no recast. | S-116, S-144 |
| S-133 — Reflection with declared caster policy | Planned | V-097 | Reflect using stated original-versus-reflector attack/DC/ownership, preserving causal identity and limits; redirected origin/recipient alone cannot choose new stats. | S-132, S-114 |
| S-235 — SRD condition consequence table | Accepted 2026-10-29 ([verified boundary](#srd-condition-and-roll-host-spine)) | V-100, V-012, V-013 | One shared table drives each SRD 5.2.1 condition's attack/save/check/speed/turn/concentration consequences for Characters and monsters on the same production path; audit deviations (Poisoned turn damage, missing auto-fails, Prone/Unconscious) resolved explicitly. See [core-rules status](../mechanics/core-rules-status.md). | S-072, S-074 |
| S-236 — Grappled condition and Grapple/Shove | Implemented | V-064 | Apply source-bound Grappled (Speed 0, Disadvantage vs others, drag cost, escape, ends on Incapacitated/out of reach) and Unarmed Strike Grapple/Shove; reuse S-168 tethers without duplicating them. | S-168, S-235 |

## P5 — Casting and action composition

| Slice | State | Capability coverage | Build and acceptance finish line | After |
|---|---|---|---|---|
| S-134 — Source-owned casting permission | Verified (VS-76) | V-028, V-027 | Offer prepared/book/item/innate permissions with their own spell, ability, level/list/component restrictions; eligibility is not merely knowledge of an ID. | S-049, S-045 |
| S-135 — Alternative slot/free/point casting payment | Verified (VS-77) | V-028, V-031 | Select one allowed permission/payment before invocation; one source's free use or point cost doesn't consume another source's slot or permit an unavailable child. | S-134, S-006 |
| S-136 — Ritual and component eligibility | Verified (VS-81) | V-028 | Apply source-specific ritual access, timing and components through actual casting routes; ritual-only access cannot become a normal action/slot permission. | S-134, S-028 |
| S-137 — Per-source repertoire/preparation replacement | Verified (VS-78) | V-029, V-057 | Keep each class/source list, ability, preparation limit and replacement boundary distinct; source removal/reload retains only actually acquired permissions. | S-134, S-037 |
| S-138 — Combined versus Pact slot progression | Verified (VS-79) | V-029 | Calculate declared multiclass rounding and class-specific contributions; ordinary slots, Pact slots and preparation limits remain separate. | S-137, S-037 |
| S-139 — Fixed-level/source spell uses | Verified (VS-80) | V-029 | Represent fixed-level limited permissions separately from payable slot pools; restoring/upcasting/selection obey that source's rules. | S-138, S-135 |
| S-140 — Cast-local school/range/components/timing | PARTIAL (batch 085: player HUD casts; range/V-S removal/school/Action↔Bonus Action; no costed profiles, reactions, AI, M removal; native Metamagic not migrated) | V-030 | Transform only qualifying invocation fields after selection, preserving catalog data and unrelated casts; multiple compatible source changes apply once. | S-134, S-126 |
| S-141 — Cast-local duration/concentration/summon parameters | PARTIAL ([condition lifetime continuation](#cast-lifetime-continuation): flat shared condition HUD casts, captured expiry and checkpoint recovery; other owners/hosts and created-actor parameters remain) | V-030 | Alter declared duration, concentration or created-actor values on that invocation; expiry and removal use its captured settings and source. | S-140, S-154 |
| S-142 — Interruption/failure reserve and refund | Verified (VS-87) | V-031 | Apply declared commit/refund policy to the actual interrupted/failed cast and source payment; empty effect does not automatically mean refund. | S-135, S-043 |
| S-143 — Stopping-spell success/failure cost policy | Verified (VS-89) | V-031 | Use the real stopping result to keep/refund eligible slot/use and consume/dispose exact item as declared; do not repay original target spell. | S-142, S-115 |
| S-144 — Extra eligible recipients in one cast | Verified (VS-147; Character-anchored tether groups) | V-032 | Add declared targets while retaining one invocation, original costs and independent per-target outcomes; refused extras cannot replay the original target. | S-134, S-026, S-022 |
| S-145 — One invocation's alternate cast origin | Engine verified ([CXM-38](#borrowed-senses-and-cast-origins); ordinary player cast) | V-032, V-074 | Select a legal sensor/object/illusion origin while retaining actual caster senses, cost, source and targets; origin is not a second caster. | S-144, S-192 |
| S-146 — Attack/strike unit substitution | Verified (VS-97; Attack/Flurry substitutions) | V-033 | Treat current Attack/Flurry as explicit remaining units; one permitted spell/item/heal substitutes declared one/two units without a second action payment. | S-134, S-021 |
| S-147 — Companion command replaces attack unit | Planned | V-033, V-059 | Substitute a declared command unit for the owner's attack while checking real companion authority/availability; preserve both actors' remaining budgets. | S-146, S-156 |
| S-148 — Child actions inside parent budget | Verified (VS-98; declared combat children) | V-034 | Invoke declared strike/cast/move children from a parent Action/Bonus/Reaction using local cost waiver and classification, preserving original causal source. | S-146, S-058 |
| S-149 — Child-action choice and interrupted parent | Verified (VS-99; once-only child continuation) | V-034 | Resume a pending child exactly once and preserve remaining siblings/parent budgets; cancel/refusal follows explicit policy instead of restarting the parent. | S-148, S-022 |
| S-150 — Store an exact spell with original caster snapshot | Planned | V-084, V-057 | Charge an owned exact copy within capacity, suppressing normal effects; retain spell/paid level/DC/attack/ability and declared full-capacity waste policy. | S-135, S-049, S-138 |
| S-151 — Release stored spell once | Planned | V-084 | New holder chooses actual legal targets using stored numbers and declared ownership; release consumes only the selected stored entry and does not repay its original slot. | S-150, S-144 |
| S-152 — Temporary preparation theft and enemy prohibition | Planned | V-087, V-057 | A qualifying failed save grants exact spell permission and denies that enemy's matching spell for the captured deadline, without storing a cast or removing others' knowledge. | S-116, S-137, S-049 |
| S-153 — Theft expiry/source removal lifecycle | Planned | V-087 | Remove only the stolen permission/prohibition when its declared boundary ends; reload and repeated callbacks neither extend time nor revive old grants. | S-152, S-072 |
| S-237 — SRD generic action menu | In progress ([ordinary combat boundary](#ordinary-action-continuation)) | V-101, V-060 | Dash/Disengage/Dodge/Help/Hide/Influence/Ready/Search/Study/Utilize reachable as ordinary Actions with SRD effects; feature versions reuse them at their own cost; Hide uses DC 15 and location preconditions and yields Invisible. | S-160, S-191 |

## P6 — Actors and forms

| Slice | State | Capability coverage | Build and acceptance finish line | After |
|---|---|---|---|---|
| S-154 — Parameterized created actor | Verified (VS-123; source-linked actor templates) | V-058, V-057 | Create a source-linked actor with declared AC/current/max HP/attack/DC template values and retained owner identity; forbidden template creation features are excluded. | S-032, S-036, S-049 |
| S-155 — Factory choices/count and creation refusal | Verified (VS-140; combat and room factories; broader choices remain) | V-058 | Select permitted template/options/count, validate actual space/exclusions before creation, and create only the declared actors with unique identities. | S-154, S-122 |
| S-156 — Command cost/range/default authority | Verified (VS-141; exact commands, costs and defaults) | V-059 | Issue legal commands to actually owned eligible creatures through control/AI routes; charge the declared owner action/Bonus once and apply default when uncommanded. | S-154, S-026 |
| S-157 — Owner-linked versus independent initiative | Verified (VS-142; owner-turn/after-owner/independent and exact-source shared counts) | V-059 | Schedule independent/owner-turn/after-owner/shared-count created actors with their own budgets; actor death/removal cannot replay or skip the owner's interrupted work. | S-156 |
| S-158 — Incapacity and control-expiry autonomy | Verified (VS-143; declared defaults and owner-removal scheduling) | V-059 | When owner is incapacitated or command/control expires, apply declared autonomous/default behavior without automatically destroying the existing actor. | S-157, S-072 |
| S-159 — Inserted extra turn | Planned | V-060 | Insert a full actor turn at a declared initiative position while retaining interrupted work and per-round history; an extra Action does not create a turn. | S-157, S-030, S-056 |
| S-160 — Off-turn and type-limited Reaction/action budgets | Planned | V-060 | Grant only declared extra Opportunity/legendary/child actions with their own reset/option locks; spending one cannot supply a general Reaction or own-turn Action. | S-156, S-057 |
| S-161 — Exclusive exact-copy/actor bond | Verified (VS-127; exact-copy and owned-actor bonds) | V-061, V-057 | Bind actual item/actor to owner with declared uniqueness/capacity and legal replacement; refusal preserves the previous bond and all other sources. | S-049, S-026 |
| S-162 — Linked-copy/group replacement lifecycle | Verified (VS-129; declared linked-copy loss and replacement) | V-061 | Replace/dispose specified old bonded copies or related group deliberately; removal/destruction affects only the linked identities and specified survivors. Consumption currently passes cause `destruction`; a dedicated consume cause is deferred until content needs it (Batch 083, #47 follow-up). | S-161, S-119 |
| S-163 — Reversible retained-stat actor projection | Verified (VS-125; reversible self projections) | V-062, V-057 | Apply selected form stats while retaining declared original HP/resources/type/mental/features; reversion restores the same actor without reacquiring or refilling sources. | S-154, S-039, S-084 |
| S-164 — Dropped/merged/worn equipment in forms | Verified (VS-128; merged/worn and persistent-room ground equipment policies) | V-062 | Choose legal equipment policy, suppress only merged exact-copy effects and route worn/dropped state correctly; reversion/unequip restores only remaining owned properties. | S-163, S-049 |
| S-165 — Exact item copy projects into actor/object | Verified (VS-130; item-to-actor projection and combat/room controls; room vessels in VS-151) | V-063, V-057 | Project one owned copy into declared temporary actor/vessel retaining original copy identity and contents; the temporary form cannot duplicate the item. | S-163, S-161 |
| S-166 — Item-form reversion HP/overflow/location | Verified (VS-146; exact actor copy, bag/nearby room-ground return) | V-063 | Apply declared reset/overflow and legal return location on ending/damage; destroy original only when specified, preserving unrelated linked copies. | S-165, S-121, S-109 |
| S-167 — Projected vessel contents and movement | Verified — [VS-151](#projected-vessel-contents) | V-063, V-076 | Cargo/occupants stay attached to the actual projected vessel across movement/reversion; release/retain contents follows declared space and container policy. | S-166, S-196, S-170 |
| S-168 — Actor/object grapple and restraint relation | Verified (VS-136, extended in VS-147; Character/object tether anchors) | V-064, V-057 | Bind actual captor, victim and anchor with range/restrictions; escape checks/actions refer to that tether and don't end another source's restraint. | S-026, S-028, S-072 |
| S-169 — Escape/rescue and destroyed-anchor cleanup | Verified (VS-138, extended in VS-147; declared tether rescue and damage) | V-064 | Route eligible rescue/damage/escape to the tether or object; destroying/moving its anchor releases only affected relations through their actual consequence route. | S-168, S-119 |
| S-170 — Containment occupancy and capacity | Verified — [VS-148](#containment-occupancy) | V-065, V-057 | Put eligible actual occupants/gear into declared creature/object/space capacity, distinguish internal from external location and retain exact occupants across reload. | S-168, S-033, S-196 |
| S-171 — Internal harm/targeting and escape/rescue | Verified — [VS-149](#containment-internal-interactions) | V-065 | Apply source-declared internal damage, target eligibility and escape/rescue to contained occupants; internal position doesn't make every external effect legal. | S-170, S-109, S-169 |
| S-172 — Moving container and legal occupant release | Verified — [VS-150](#containment-movement-release) | V-065 | Owner/container movement carries actual occupants; expiry/destruction/escape releases them using declared legal placement/fallback rather than overlapping or deleting them. | S-171, S-121 |
| S-173 — Controller/host and mixed-stat possession | Planned | V-066, V-057 | Keep controller and host identities/awareness distinct with declared mixed statistics; command and attack/effect routing target the specified entity. | S-163, S-156 |
| S-174 — Possession ending/control return and immunity | Planned | V-066 | Restore correct controller/host state on declared exit/death/source end; retain source-specific subsequent immunity without destroying either original identity. | S-173, S-072, S-086 |
| S-175 — Death/remains/soul revival eligibility | Planned | V-067, V-057 | Query real death time, preservation, remaining body, willing/free soul and restrictions; unknown eligibility cannot silently approve revival. | S-119, S-049 |
| S-176 — Distinct revival HP/repair/aftereffect policies | Planned | V-067 | Revive the same original actor using declared HP, body/condition repairs and aftereffects; count/pay actual use once, including canceled/refused choices. | S-175, S-135 |

## P7 — Space, perception and illusions

| Slice | State | Capability coverage | Build and acceptance finish line | After |
|---|---|---|---|---|
| S-177 — Known destinations and actual plane/location | Partial ([Step 27](#step-27-falling-and-phase)) | V-068, V-057 | Represent declared known/unknown destination and plane with actual saved arrival/previous point; unknown names cannot create invented reachable places. | S-033, S-049 |
| S-178 — Temporary removal versus travel and return | Partial ([Step 27](#step-27-falling-and-phase)) | V-068 | Move/remove actual eligible actors/passengers with declared return deadline and nearest-legal fallback; ordinary travel does not automatically promise a return. | S-177, S-121, S-086 |
| S-179 — Speed/mode and terrain/surface costs | Verified (VS-102; bounded represented combat host) | V-069 | Use declared walking/climbing/swimming/flying/hover speeds, terrain and actual hand/surface requirements; movement refusal spends no distance or unrelated mode. | S-032, S-033 |
| S-180 — Phasing/burrowing/pass-through occupancy | Partial ([Step 27](#step-27-falling-and-phase)) | V-069 | Permit declared passage through eligible material/occupants without treating it as legal end space; unknown obstructions and forbidden surfaces still block. | S-179, S-032 |
| S-181 — Expired flight/fall/descent/shunt | Partial ([Step 27](#step-27-falling-and-phase)) | V-069 | When movement permission ends, use actual position and declared controlled descent/fall/shunt; legal end placement precedes final consequences. | S-180, S-072, S-121 |
| S-182 — Linked willing passenger movement | Planned | V-070 | Select legal willing passengers and actual destinations within source limits; move one group once, retain carried identities and declared opportunity suppression. | S-179, S-026, S-121 |
| S-183 — Each beneficiary's Reaction movement | Planned | V-070 | Offer each eligible actor its own movement choice and Reaction cost; declined/used budgets and destinations remain independent through sequential choices. | S-182, S-083 |
| S-184 — Entry/crossing/turn/first-approach trigger scopes | Verified ([boundary](#spatial-trigger-scopes)) | V-071, V-041 | Distinguish actual entry/crossing/start/end/first approach and source/actor scope; moving the area and moving an actor are not always the same trigger. | S-179, S-057, S-042 |
| S-185 — Selective actor/effect barriers | Planned | V-071 | Block only declared actor types/effects across a real boundary with source exceptions; rejected movement/cast doesn't partially cross or settle payload. | S-184, S-032, S-098 |
| S-186 — Barrier placement over existing occupants | Planned | V-071 | Apply declared displacement/termination/pass-through when creating or moving a barrier over occupants; preserve legal destination, source and prior budgets. | S-185, S-121 |
| S-187 — Located nonoccupying image/sound/duplicate | Planned | V-072, V-057 | Create source-owned image/sound with location and identity but no creature occupancy/HP unless specified; ending it retains final origin for declared aftermath. | S-049, S-184 |
| S-188 — Per-observer suspicion/investigation/discovery | Planned | V-072, V-083, V-003, V-057 | Use declared context and Intelligence-influenced investigation, then the selected rule's actual discovery/interaction test; retain each observer's knowledge separately. | S-187, S-029, S-190, S-219 |
| S-189 — Constrained temporary illusion realization | Planned | V-072, V-076 | Realize an eligible represented object/bridge with actual collision and explicit harm/condition restrictions; duration/source end removes only that created object. | S-188, S-212, S-087 |
| S-190 — Observer-specific senses/light/obstruction | Verified (VS-153, [boundary](#observer-senses-and-concealment)) | V-073 | Evaluate actual observer range/type/light/obstruction and source-specific vision exception; knowing a location isn't automatically seeing the creature. | S-029, S-032 |
| S-191 — Observer-relative concealment and invisible targets | Verified (VS-154, [boundary](#observer-senses-and-concealment)) | V-073 | Apply Darkvision/Tremorsense/source-Darkness exceptions to eligible observers and targeting/rolls; one observer's discovery doesn't reveal it for everyone. | S-190, S-091 |
| S-192 — Independent perception/cast/effect origins | Engine verified ([CXM-38](#borrowed-senses-and-cast-origins); creature links and fixed sensor) | V-074 | Bind actual actor/sensor/illusion/object to only the authorized origin, retaining the real caster's senses when required; no origin implies shared omniscience. | S-190, S-049 |
| S-193 — Remote borrowed senses and delivery limits | Engine verified ([CXM-38](#borrowed-senses-and-cast-origins); sight, sound, special senses and Touch delivery) | V-074 | Let eligible observers borrow a linked sensor's specified senses/communication or touch-delivery route; exit/range/source loss restores normal restrictions. | S-192, S-026 |
| S-194 — Direction/location/identity-only disclosure | Planned | V-075 | Return only declared detection facts/nearest source/direction to the permitted observer; don't reveal the full actor sheet or concealed identity. | S-190, S-025 |
| S-195 — Masked thought/type/material detection rules | Planned | V-075 | Honor source-specific masks, thought permission and actual material/thickness limits; unavailable knowledge remains an explicit unknown. | S-194, S-032, S-219 |
| S-238 — Cover from actual obstruction | In progress; bounded flat-ray host, unaccepted | V-005, V-073 | Compute Half/Three-Quarters/Total cover from actual obstruction and apply it to AC, DEX saves and targeting. A spell or item source can declare which cover it ignores: Half only (e.g. Wand of the War Mage) or Half and Three-Quarters (e.g. Sacred Flame). Total cover is never ignored (wave 2 folds: core-4, spells-1, items B4-0 row 7 Wand of the War Mage; the bounded flat-ray host now reads `ignore_cover_on_save`; full geometric acceptance remains open). | S-032, S-190 |
| S-239 — Fallback climb/swim, crawl, stand-up and jumping | Planned | V-069 | Double-cost climb/swim without a speed, crawl, half-Speed stand-up and STR-based Long/High Jump on the production movement path. An item can grant a fixed jump instead (Boots of Striding and Springing: up to 30 ft for 10 ft of movement, refused with less remaining, lost when removed; wave 2 fold of items-18). | S-179, S-235 |

## P8 — Physical items and bodies

| Slice | State | Capability coverage | Build and acceptance finish line | After |
|---|---|---|---|---|
| S-196 — Exact contents and mass/volume compartments | Verified (VS-131; non-nested exact compartment contents) | V-076, V-057 | Track actual copy contents with category/compartment/mass/volume limits; insertion/removal validates before moving anything and preserves identities on reload. | S-032, S-049 |
| S-197 — Liquid/portion/fuel quantities and overflow | Bounded, [CXM-09](#measured-portions-and-cumulative-fuel) | V-076 | Consume/transfer actual quantities with declared portion/container constraints and overflow; cumulative active fuel time reuses its own budget rather than item count. | S-196, S-064 |
| S-198 — Recipe materials/time to exact output | Planned | V-077 | Validate required actual recipe/tools/materials and qualified completed work before creating output copies; interruption follows stated paid-material policy. | S-067, S-028, S-196 |
| S-199 — Completed work creates a real world change | Planned | V-077 | Run declared repair/door/pit/object change at the actual eligible location after work completes; recipe narration is not geometry or automatic item duplication. | S-198, S-212, S-033 |
| S-200 — Food/water/travel/environment exposure | Planned | V-078, V-057 | Track actual eligible cause-specific exposure and elapsed budget by actor; checkpoint recovery can't restart deprivation or count combat Exhaustion as travel exposure. | S-064, S-032 |
| S-201 — Exempt only declared survival consequence | Planned | V-078 | Apply food/water/travel/temperature exemptions to their exact cause and consumption policy; preserve other Exhaustion/hazard consequences. | S-200, S-029 |
| S-202 — Persistent curse and attunement restrictions | Verified (VS-132; declared persistent curse policies) | V-079 | Keep source-linked curse where declared after unequip, enforce legal voluntary unattunement/cure and exact breaking requirements; other item copies remain independent. | S-161, S-072 |
| S-203 — Magic-property suppression/restoration/destruction | Verified (VS-134; listed magical-property suppression/destruction) | V-079 | Suppress or destroy only specified magical properties with source/cause and retained mundane residuals; unsuppression restores still-owned eligible effects without reacquisition. | S-202, S-074, S-060 |
| S-204 — Shared occupant air supply | Planned | V-091, V-065, V-057 | Track available air and consumption by actual breathing occupants in container/environment; moving or reopening changes supply only as declared. | S-170, S-200 |
| S-205 — Breathing adaptations and suffocation | Partial ([Step 28](#step-28-recoverable-hazards-and-breathing)) | V-091 | Apply environment breathing/exemption to consumption and consequences, then declared suffocation progression per eligible actor; immunity to one hazard isn't universal. | S-204, S-201 |
| S-206 — Lost/attached body parts and functional effects | Planned | V-092, V-057 | Store actual missing/attached parts on the original actor and apply only declared functional restrictions; dropped parts retain identity for later repair/revival. | S-119, S-049 |
| S-207 — Conditional interrupted regrowth/restoration | Planned | V-092 | Restore eligible actual parts over declared qualified living-HP time; interruption resets/pauses as stated, and prosthetic attachment isn't biological regrowth. | S-206, S-066, S-176 |
| S-208 — Biological age versus campaign elapsed time | Planned | V-093, V-057 | Store actor biological age separately and apply declared age decrease/floor/rate or immunity to the actual event; campaign clock never rewinds. | S-064, S-037 |
| S-209 — Age-use cumulative chance/history | Planned | V-093, V-088 | Retain repeated-use history for age changes and calculate/apply declared chance once; restored source/checkpoint doesn't reset risk or reroll past outcome. | S-208, S-090, S-214 |
| S-210 — Attached parts and required sets | Verified (VS-133; exact attached parts and required sets) | V-094, V-057 | Bind actual gems/beads/shoes/weapons/adhesive with distinct copy identity and required set rules; partial removal disables only the declared dependent property. | S-161, S-196 |
| S-211 — Child-copy charges/removal/damage | Planned | V-094 | Each attached child retains its own charge/reset/damage state; casting destroys selected gem/bead only where declared and full group doesn't share one fake pool. | S-210, S-060, S-063 |
| S-212 — Repair an existing exact damaged object | Planned | V-096 | Restore eligible actual object HP/function with material/piece/location restrictions; no fresh-copy replacement, invented missing pieces or duplicated attachments. | S-032, S-049 |
| S-213 — Join retained pieces and preserve lost sections | Planned | V-096, V-094 | Join eligible existing pieces/rope sections while retaining missing length/parts and original identity; actual repaired geometry/properties reflect what remains. | S-212, S-210 |

## P9 — Procedures and campaign outcomes

| Slice | State | Capability coverage | Build and acceptance finish line | After |
|---|---|---|---|---|
| S-214 — Weighted table executes declared child procedure | Bounded, [CXM-66](#crown-table-routing-and-bounty-settlement) | V-080 | Roll a source-defined weighted table once and invoke supported child operations/templates on actual eligible targets; unavailable children refuse before unintended cost. | S-036, S-148 |
| S-215 — Controlled reroll/choose and nested tables | Bounded, [CXM-66](#crown-table-routing-and-bounty-settlement) | V-080 | Apply declared reroll/choose/forbidden-result/no-recursion policy with retained rolled choices; nested outcomes don't replay parent costs or settled children. | S-214, S-106 |
| S-216 — Real objective facts and once-only rewards | Bounded, [CXM-02](#dungeon-reward-delivery-or-refusal) and [CXM-67](#crown-table-routing-and-bounty-settlement) | V-082, V-057 | Query actual collection/defeat/exploration progress and commit source-owned milestone/reward only after matching completion, retaining receipt across reload. | S-030, S-049, S-048 |
| S-217 — Child encounter/event completion continuation | Bounded, [CXM-67](#crown-table-routing-and-bounty-settlement) | V-082 | Bind pending reward to the actual spawned child event/encounter and original objective; leaving/repeating/canceling does not issue early/duplicate rewards. | S-216, S-149 |
| S-218 — Sender/listener/language and bounded communication | In progress; bounded [gesture Influence](#ordinary-action-continuation), unaccepted | V-083 | Represent actual language/sender/listener and permitted communication range/type; telepathy or a message does not automatically grant knowledge or obedience. | S-026, S-193 |
| S-219 — Authored knowledge/attitude and explicit unknown | In progress; bounded [object Study and gesture Influence](#ordinary-action-continuation), unaccepted | V-083, V-057 | Store declared per-actor knowledge/attitude/outcome facts and explicit campaign/owner judgment with source/permission; unrepresented questions remain unknown, with no universal GM system required. | S-025, S-218 |
| S-220 — Executable campaign-authored special outcome | Planned | V-083, V-086 | Select only available authored requirements/costs/effects and execute them once; unknown/unavailable special outcome keeps ordinary supported actions available. | S-219, S-222, S-149 |
| S-221 — Ordinary Wish procedure and consequences | Planned | V-083, V-086, V-028, V-031 | When selected, source-pin ordinary uses, restrictions and consequences; invoke only represented operations or legal duplicated spell permission, retaining costs/stress across the original invocation. | S-220, S-142, S-090 |
| S-222 — Referenced procedure capability closure | Planned | V-086 | Before offer/charge, derive needed operations/facts/choice routes/referenced children from supported data; report exact missing capability rather than silently skip an unknown operation. | S-134, S-214 |
| S-223 — Unsupported child and precise partial-support route | Planned | V-086 | Keep fully supported invocation distinct from explicit bounded approximation; actual selector/control respects child availability and no content-ID allowlist substitutes for missing behavior. | S-222 |
| S-227 — Travel pace, rate and travel clock | Planned | V-098, V-045, V-057 | Party selects a legal pace from terrain max/road/slow-member/special-movement rules; travel advances the campaign clock by actual distance/time and applies pace check modifiers; mount boost spends a cumulative budget; reload doesn't replay travel. Source: srd.txt 712–760, 12315–12350. | S-065, S-179 |
| S-228 — Terrain travel procedures and marching order | Planned | V-098, V-078 | Per represented terrain, roll encounter distance and run Foraging/Navigation/Search checks once per stage with marching order; outcomes without SRD bodies (yield, being lost) stay explicit unknown/campaign-authored. Source: srd.txt 737–748, 12354–12370. | S-227, S-200, S-219 |
| S-229 — Location-scoped search and hidden-object discovery | In progress; bounded [visual/hearing room-object Search](#room-search-continuation), unaccepted | V-099, V-073 | Search reveals a declared hidden object/trap only to an eligible searcher in its vicinity, per observer, once discovered persists; searching elsewhere never reveals. Source: srd.txt 712–722, 11989. | S-190, S-188 |
| S-230 — Trap trigger/disarm and lock procedures | Planned | V-099, V-096 | Declared trap trigger/detection/disarm/effect/reset and lock key/tool-check/break routes act on the actual room object; failure costs settle once and the object state survives checkpoints. Source: srd.txt 5900–5945, 12727–12928. | S-229, S-212, S-119 |

## Coverage crosswalk for all 103 parents

A slice can support several parents; count its S-ID once. A row here means
the requirement has an explicit destination, not that its broad capability
is accepted. Match final parent completion to the entire owning checklist
boundary and current source-backed clauses, not just the first working example.
V-057 additionally requires checkpoint acceptance inside every later stateful
row; its mapping below names explicit checkpoint-bearing slices.

| Capability | Counted slices carrying its scope |
|---|---|
| V-001 — Typed predicates and combinations | S-001, S-004, S-024, S-025 |
| V-002 — Actor/source relationships | S-002, S-026, S-027 |
| V-003 — Check purpose and required sense | S-028, S-029, S-188, S-248 |
| V-004 — Scoped action and damage history | S-008, S-030, S-031, S-056, S-272 |
| V-005 — Physical eligibility facts | S-032, S-033, S-238, S-250, S-251, S-266 |
| V-006 — Numeric references to prior results | S-003, S-017, S-031, S-034, S-035 |
| V-007 — Runtime formulas and tables | S-004, S-016, S-036, S-037, S-048, S-051 |
| V-008 — Natural-roll versus final-total floors | S-038, S-240, S-261 |
| V-009 — Modifier and base-stat combination | S-039, S-040, S-078, S-257, S-259 |
| V-010 — Resolution event facts and windows | S-013, S-018, S-021, S-022, S-041, S-042 |
| V-011 — Result predicates and cross-step gates | S-005, S-017, S-043, S-044 |
| V-012 — Pre-roll Advantage/Disadvantage policy | S-091, S-106, S-225, S-235, S-247, S-248, S-250, S-251 |
| V-013 — Natural result or automatic outcome replacement | S-020, S-092, S-093, S-097, S-107, S-108, S-224, S-226, S-235, S-240, S-247, S-263 |
| V-014 — Reevaluate a provisional result | S-018, S-021, S-022, S-023, S-076, S-094, S-095, S-096, S-097, S-224, S-225, S-226 |
| V-015 — Save and miss consequence remapping | S-098, S-099 |
| V-016 — Damage stages and scoped bypass | S-109, S-110 |
| V-017 — Split or transfer damage to another actor | S-111, S-112 |
| V-018 — Damage absorption and feedback control | S-113, S-114 |
| V-019 — Cancel a cast or negate a recipient | S-115, S-116, S-270, S-276 |
| V-020 — Replace a proposed zero-HP outcome | S-117, S-118 |
| V-021 — Destruction, death and aftermath | S-119, S-120, S-131 |
| V-022 — Outcome contingent on legal placement | S-121, S-122 |
| V-023 — Dice-level edits and result multipliers | S-059, S-123, S-124, S-125 |
| V-024 — Scoped attack/damage parameter replacement | S-126, S-127, S-254, S-261 |
| V-025 — Choice acquisition, replacement and prerequisites | S-045, S-046, S-103, S-231, S-232, S-233, S-234, S-242, S-244, S-245 |
| V-026 — Permanent progression grants | S-047, S-048, S-231, S-234, S-243, S-244, S-262 |
| V-027 — Grants owned by exact source instances | S-006, S-012, S-013, S-015, S-046, S-047, S-049, S-050, S-134, S-231, S-232, S-259, S-260 |
| V-028 — Casting permissions and alternative payment | S-134, S-135, S-136, S-221, S-254 |
| V-029 — Per-source repertoire and slot progression | S-137, S-138, S-139 |
| V-030 — Cast-local parameter transformations | S-140, S-141, S-254 |
| V-031 — Cast costs based on exact outcome | S-052, S-135, S-142, S-143, S-221 |
| V-032 — Extend targets or redirect origin for one invocation | S-144, S-145, S-267 |
| V-033 — Replace attack/strike units | S-146, S-147, S-256 |
| V-034 — Nested actions and local cost overrides | S-148, S-149 |
| V-035 — Optional payment after success or failure | S-019, S-021, S-022, S-023, S-094, S-097, S-100, S-224, S-226 |
| V-036 — Allocate one numeric pool across recipients | S-101, S-102 |
| V-037 — Choose modes at declared boundaries | S-085, S-103, S-104 |
| V-038 — Source-owned numeric and dice pools | S-006, S-010, S-023, S-051, S-102, S-271 |
| V-039 — Restore one resource by spending another | S-011, S-052, S-053 |
| V-040 — Budgeted and filtered recovery | S-054, S-055 |
| V-041 — Use locks with explicit scope and subject | S-008, S-056, S-057, S-062, S-184, S-264 |
| V-042 — Conditional free uses and cost replacement | S-058, S-059 |
| V-043 — Depletion and overflow consequences | S-060, S-061 |
| V-044 — Recovery event and amount policy | S-007, S-062, S-063, S-265 |
| V-045 — Active-use budget versus wall-clock duration | S-014, S-063, S-064, S-065, S-227, S-252, S-257, S-260, S-264, S-275 |
| V-046 — Work progress with deadlines and interruption | S-066, S-067 |
| V-047 — Repeat saves, counts and staged outcomes | S-068, S-069 |
| V-048 — Rest start, completion and benefit-only recovery | S-007, S-070, S-071 |
| V-049 — Source-linked termination predicates | S-012, S-072, S-073, S-272 |
| V-050 — Suppress a condition without removing it | S-074, S-075 |
| V-051 — Consume the next matching grant | S-013, S-076, S-077 |
| V-052 — Expiring Temporary HP and linked benefits | S-015, S-078, S-079 |
| V-053 — Dynamic aura membership and chosen beneficiary | S-080, S-081 |
| V-054 — Transfer a captured grant to another actor | S-079, S-082, S-083 |
| V-055 — Modify another rule's parameters or options | S-084, S-085 |
| V-056 — Aftermath on source end | S-014, S-086, S-087, S-271 |
| V-057 — Durable rule state at allowed checkpoints | S-009, S-012, S-013, S-014, S-015, S-031, S-048, S-049, S-051, S-064, S-066, S-069, S-074, S-079, S-082, S-088, S-090, S-107, S-128, S-130, S-137, S-150, S-152, S-154, S-161, S-163, S-165, S-168, S-170, S-173, S-175, S-177, S-187, S-188, S-196, S-200, S-204, S-206, S-208, S-210, S-216, S-219, S-227, S-242, S-243, S-275 |
| V-058 — Parameterized actor factory | S-154, S-155 |
| V-059 — Command authority and initiative relationship | S-147, S-156, S-157, S-158, S-269 |
| V-060 — Extra turns and off-turn action budgets | S-159, S-160, S-237 |
| V-061 — Exclusive bonds and linked replacements | S-161, S-162 |
| V-062 — Reversible actor statistics and equipment policy | S-163, S-164 |
| V-063 — Item-to-actor/object form lifecycle | S-165, S-166, S-167 |
| V-064 — Grapple, restraint and physical anchor relation | S-168, S-169, S-236, S-241, S-268 |
| V-065 — Containment, capacity and occupant movement | S-170, S-171, S-172, S-204 |
| V-066 — Possession and controller/host routing | S-173, S-174 |
| V-067 — Corpse eligibility and distinct revival policies | S-129, S-175, S-176 |
| V-068 — Destinations, planes and return-space policy | S-177, S-178 |
| V-069 — Movement modes, surfaces and end placement | S-179, S-180, S-181, S-239, S-241, S-268, S-269 |
| V-070 — Linked passenger and Reaction movement | S-182, S-183 |
| V-071 — Spatial triggers and selective barriers | S-184, S-185, S-186, S-258, S-273 |
| V-072 — Nonoccupying illusions and constrained realization | S-187, S-188, S-189 |
| V-073 — Observer-relative senses and concealment | S-190, S-191, S-229, S-238, S-274 |
| V-074 — Separate perception, cast and effect origins | S-145, S-192, S-193 |
| V-075 — Filtered detection and information permissions | S-194, S-195 |
| V-076 — Container quantities and capacity | S-167, S-189, S-196, S-197, S-249, S-266 |
| V-077 — Crafting and work completion transaction | S-198, S-199, S-262 |
| V-078 — Cause-specific survival exemptions | S-200, S-201, S-228 |
| V-079 — Curses, attunement and magic-property lifecycle | S-060, S-202, S-203, S-253, S-255 |
| V-080 — Weighted/random procedures and controlled selection | S-214, S-215 |
| V-081 — Sequence position and remaining membership | S-088, S-089 |
| V-082 — Campaign objectives and delayed rewards | S-216, S-217 |
| V-083 — Communication, knowledge and adjudicated facts | S-188, S-218, S-219, S-220, S-221 |
| V-084 — Store and release a spell with caster snapshot | S-150, S-151 |
| V-085 — Source-specific unrecoverable damage | S-128, S-129 |
| V-086 — Capability requirements for complete procedures | S-220, S-221, S-222, S-223 |
| V-087 — Steal temporary casting permission | S-152, S-153 |
| V-088 — Escalating DC or cumulative risk | S-090, S-118, S-209 |
| V-089 — Reroll with declared kept-result policy | S-097, S-105, S-106, S-224, S-225, S-226 |
| V-090 — Natural-result replacement tokens | S-097, S-107, S-108, S-224, S-226 |
| V-091 — Air supply and breathing eligibility | S-204, S-205 |
| V-092 — Body-part loss and restoration | S-206, S-207 |
| V-093 — Physical age and age-rate changes | S-208, S-209 |
| V-094 — Attached parts and child-copy identities | S-210, S-211, S-213 |
| V-095 — Owned maximum-HP changes | S-130, S-131 |
| V-096 — Repair actual object state | S-212, S-213, S-230, S-273 |
| V-097 — Redirect or reflect the original spell | S-132, S-133 |
| V-098 — Overland travel pace and terrain procedures | S-227, S-228 |
| V-099 — Location-scoped search, traps and locks | S-229, S-230 |
| V-100 — SRD condition consequence table | S-235, S-246, S-247, S-248 |
| V-101 — SRD generic actions | S-237 |
| V-102 — Natural-roll outcome thresholds | S-240 |
| V-103 — Granted and forced movement with opportunity suppression | S-241 |

## Source follow-up outside the capability denominator

These are four static source-discovery tasks, not four build/validation slices.
Preserve unknown bodies; no rule text is filled in from memory, and no Godot,
content conversion or individual-record correctness ledger belongs in them.

| Source task | Boundary | When needed |
|---|---|---|
| SRC-01 | Resolve intended 2024 maneuver, Metamagic, invocation, Fighting Style and Origin/Epic/other feat bodies absent from the selected source view; use identified local donors where available and name distinct requirements only. | Before converting those selections or claiming their vocabulary exhausted. |
| SRC-02 | Resolve missing common itemEntry, itemGroup, Hazard/Artifact/book references such as Ioun Stone, Dragon Scale Mail and Enspelled text; name distinct mechanical exceptions. | Before a selected item requirement depends on its missing body. |
| SRC-03 | Obtain/read missing intended revised spell and monster bodies/discriminators; preserve original scope and provenance, without promoting unloaded records. | Before using their clauses as requirements or claiming full corpus discovery. |
| SRC-04 | Read required repertoire/slot/progression tables and source-conflicting clauses for the selected vocabulary, including illusion/Wish exceptions. | Before implementation needs an unknown table/exception; no global fidelity audit prerequisite. |

Local Foundry PHB/MM donors have now been inventoried for descriptions,
progression, spell lists and structured actions; consult the
[Foundry adoption plan](../content_pipeline.md#source-findings-to-retain) before repeating a source search.
This changes where SRC-01/SRC-03/SRC-04 can obtain selected inputs, not their
completion status or the rules authority. SRC-02 is only helped for records
actually present; PHB/MM are not a complete magic-item source. Offline
conversion and map ingestion remain outside this capability denominator.
Future wall/crossing integration aligns with S-179/S-184/S-185/S-190 without
accepting or enlarging those rows here. No accepted slice is reopened merely
because another source format or broader consumer becomes available.

A new distinct requirement gets a V-series entry or a precise refinement, then
its own S-ID only if existing rows cannot express its finish line. Missing
bodies do not justify closing vocabulary discovery or excluding hard mechanics.

<a id="src-01-feature-inventory"></a>

### SRC-01 class feature, subclass and feat inventory — 2026-10-26

Static inventory against SRD 5.2.1 headings (PDF pages), for planning only. It
adds no slice, changes no availability and reviews no clause. Per-feature rows
live in each class audit's **SRD 5.2.1 feature inventory** section (for example
[Fighter](../mechanics/fighter-2024.md#srd-feature-inventory)). "Reviewed" means
an SRD clause review already recorded in this registry; only Conversion Batch
001's Fighter Second Wind (blocked) and Barbarian Fast Movement (already generic)
qualify. Repo `rules_status: 2024-supported` is not treated as review.

| Surface | SRD 5.2.1 headings | In repo data | Absent | Reviewed | Unreviewed |
|---|---:|---:|---:|---:|---:|
| Class features (12 classes) | 174 | 170 + 4 subclass-choice levels | 0 | 2 | 172 |
| SRD subclass features (12 subclasses) | 58 | 15 (Champion 6, Open Hand 4, Fiend 5) | 43 | 0 | 58 |
| Feats (Origin 4, General 2, Fighting Style 4, Epic Boon 7) | 17 | 0 in `data/core` (fixture feats only) | 17 | 0 | 17 |

Repo-only records: 32 class-feature records and 3 Open Hand placeholders have no
matching SRD heading. Most are level placeholders (`*_subclass_feature_N`),
ASI levels from the class tables, or splits named inside one SRD body (Monk
Flurry/Patient Defense/Step of the Wind, Cleric Divine Spark/Turn Undead, Mystic
Arcanum by level). Source gaps with no SRD heading found: `druid_wild_shape_uses`,
`paladin_channel_divinity_divine_sense`, `sorcerer_metamagic_improvement_10/17`,
`fiend_spells_3/5/7/9` (SRD has one Fiend Spells heading, p.76). Abjurer and
Diviner subclasses (10 records) are **out-of-milestone**: not SRD 5.2.1 subclasses, kept identifiable with availability unchanged, and outside
this authority; Bard has no `subclass_level`.

Missing SRD subclasses: Berserker p.30, Lore p.35, Life p.40, Land p.46,
Devotion pp.56–57, Hunter p.61, Thief p.64, Draconic pp.69–70, Evoker p.82.

| SRD feat | Category | SRD | Repo |
|---|---|---|---|
| Alert, Magic Initiate, Savage Attacker, Skilled | Origin | p.87 | absent from core; S-049/S-050 acquisition is fixture-only |
| Ability Score Improvement, Grappler | General | p.87 | absent as feats; class ASI features are records, not feat data |
| Archery, Defense, Great Weapon Fighting, Two-Weapon Fighting | Fighting Style | pp.87–88 | absent as feats; Fighter uses native `fighter_rules` styles |
| Boon of Combat Prowess, Dimensional Travel, Fate, Irresistible Offense, Spell Recall, the Night Spirit, Truesight | Epic Boon | p.88 | absent; class Epic Boon records have no feat catalog |

Owning slices are recorded only where this registry names the feature or its
consumer (S-084 Extra Attack, S-085 Unarmored Defense, S-049/S-050/S-084/S-085/S-103/S-104
feat acquisition, Batch 001 Second Wind blockers, S-122 Faithful Steed arrival);
all other rows are `unassigned`. Next step: SRD clause review per class, then
stage the missing subclasses and the 17 feat bodies as source-backed data.

<a id="src-01-batch-2"></a>

### SRC-01 batch 2: DataLoader export and first clause decomposition (2026-10-26)

**Partial.** Planning only. No slice state, count, content or availability changes.

**Export receipt.** `res://scenes/feature_inventory_export.tscn` (`scripts/export_feature_inventory_node.gd`, a sibling of the spell inventory export) ran on Linux headless Godot 4.7.2 from the initialized production DataLoader at commit `0196f328f1de` (PR #61 head; docs-only over `ede0a3c`). Registry SHA-256 is `70a83cc74e530743e90f8fadc992bd0651f56b51cb84b06cd73fcaf22187845e`. Layers: core_imported, core_curated, mods (core + crown), 414 approved overrides, 0 validation failures. Output: `.artifacts/feature-status/runtime.json`, log `.artifacts/feature-status/export.log` (gitignored). **The supported Windows runner was not reachable**, so this is not Windows evidence.

| Loaded surface | Records | Execution split | Refused by DataLoader |
|---|---:|---|---|
| Core-12 class features | 212 | effects 154, native 52, executor 6 | 4: `barbarian_primal_path`, `barbarian_barbarian_subclass`, `cleric_cleric_subclass`, `warlock_eldritch_master` (effectless) |
| SRD subclasses loaded (Champion, Open Hand, Fiend) | 16 | native 11, effects 4, executor 1 | — |
| Out-of-milestone subclasses (Abjurer, Diviner; [kept identifiable](../mechanics/wizard-2024.md#out-of-milestone-subclasses), availability unchanged) | 4 | effects 4 | — |
| Out-of-milestone classes (Artificer 1, Mystic 0) | 1 | effects 1 | 21 (Artificer 12, Mystic 9) |
| Feats | 0 | — | none in `data/core` |

`warlock_eldritch_master` is an SRD class feature (Warlock L20) that the loader refuses. Record it as an availability observation for Warlock review; do not fix it here.

**Reviewed vs unreviewed (SRD headings).** Batch 2 decomposed [Barbarian](../mechanics/barbarian-2024.md#srd-clause-decomposition-batch-2) and [Fighter and Champion](../mechanics/fighter-2024.md#srd-clause-decomposition-batch-2). [Monk](../mechanics/monk-2024.md#srd-clause-decomposition-batch-2) and [Rogue](../mechanics/rogue-2024.md#srd-clause-decomposition-batch-2) were unreviewed when batch 2 was published. Wave 2 imported their clause reviews from `audit/features` 23ac806 (see [Wave 2 audit slices](#wave-2-audit-slices)).

| Surface | SRD headings | Reviewed | Unreviewed |
|---|---:|---:|---:|
| Class features | 174 | 35 (Barbarian 20, Fighter 15; includes the 2 from Batch 001) | 139 |
| Subclass features | 58 | 6 (Champion) | 52 (43 absent from repo) |
| Feats | 17 | 0 | 17 |

Acquisition and advancement clauses (feat/ASI/Fighting Style/subclass/skill/mastery choices) are marked **ACQ: grant logged by Subclass Stager**; they are not classified here.

**Gap classification (47 decomposed records: Barbarian 22, Fighter 19, Champion 6).**
- Already planned under existing slices: S-076 (Studied Attacks, Staggering/Sundering next-roll matchers), S-127 (mastery use), S-141 (Rage duration), S-160 (Action Surge budget), S-226 (adjacent to Survivor).
- Host or continuation of accepted bounded slices (HC):
  - Rage resistance self-grant (S-012 is AC-only)
  - Primal Knowledge check-ability swap (S-126 is weapon/spell-DC only)
  - Brutal Strike forgo-Advantage option and per-hit typed damage (S-091/S-085, S-013)
  - Staggering Blow OA prohibition
  - Indomitable on a combat-save host (S-105 is event/choice checks)
  - Heroic Warrior token and Heroic Rally healing at turn start (S-062)
- Source/ADR-0023:
  - Heroic Inspiration "armed" threshold vs SRD p.8 reroll-after-rolling
  - Champion critical range "weapons only" vs SRD "weapons and Unarmed Strikes"
  - Berserker absent at the time (levels 3-5 shipped 2026-11-29)
- **New, genuinely unaccounted (integrator assigned S-240/S-241, V-102/V-103):**

| Proposed slice | State | Capability | Build and acceptance finish line | After |
|---|---|---|---|---|
| S-240 — Natural-roll outcome thresholds (P3) | Planned | [V-102](../reviews/dnd-code-vocabulary-gap-checklist.md#src-01-batch-2-proposed), V-008, V-013 | A fixture source widens the critical threshold to 19–20 / 18–20 for declared attack kinds (weapons + Unarmed Strikes) and treats Death Save 18–20 as 20. The natural value stays visible, and consequences fire once in correct precedence with Advantage/rerolls. Affects Improved/Superior Critical and Survivor. | S-038, S-092, S-093 |
| S-241 — Granted/forced movement with OA suppression (P7) | Planned | [V-103](../reviews/dnd-code-vocabulary-gap-checklist.md#src-01-batch-2-proposed), V-069, V-064 | Through the production combat grid, a fixture source grants a half-Speed move (optionally straight toward a target) and a 15-ft straight push with size eligibility. Each declares OA provocation and its budget policy. A blocked path stops at the last legal space, refusal spends nothing, and the reload state matches. Affects Instinctive Pounce, Forceful Blow, Tactical Shift, Tactical Master Push and Remarkable Athlete. | S-179, S-041, S-057 |

**CXM-06 bounded delivery:** expanded weapon and Unarmed Strike critical
thresholds retain their natural faces; Great Weapon Fighting handles eligible
attack dice; the loaded Savage Attacker feat offers whole weapon rolls with a
per-turn lock; and a renamed passive fixture supplies cantrip half damage on a
miss or successful save without additional effects. Exact declarations and
limits live in [attack profiles](../mechanics/attack-profiles.md),
[Fighter](../mechanics/fighter-2024.md), and
[shared spells](../mechanics/shared-spells.md). S-240 remains planned as a
whole: death-save outcome replacement and its broader thresholds are not
claimed by this combat slice. Evoker class conversion is separate.

The provisional labels FEAT-B2-CRIT and FEAT-B2-MOVE became **S-240** (P3) and **S-241** (P7), parents V-102/V-103, after #62 (S-227–S-230), #63 (S-231–S-234) and #64 (S-235–S-239). The registry is now **245 defined, 151 verified, 94 not yet accepted**. S-241 is not a duplicate of #64's movement slice: S-239 covers fallback climb/swim, crawl, stand-up and jump costs within the ordinary movement budget, and S-236's Shove is a 5-ft push from an Unarmed Strike. S-241 owns feature-granted moves outside the normal budget with OA suppression, plus the 15-ft Forceful Blow push with size eligibility. They share the S-179 movement host and S-236's forced-displacement path; reuse those hosts rather than duplicating them.

The order of further work lives in the [roadmap](../../roadmap.md).

## Updating the denominator

Preserve S-IDs. When a planned row is accepted, attach its new VS evidence and
change its state; do not add a second slice for that same row. A real scope split
gets new IDs and an explicitly superseded parent row excluded from the total.
A merge records its replacement IDs; don't silently delete remaining work.
Record discovered additions/splits and refresh the phase/count/coverage tables.
Keep session details out of this baseline; it is not an execution diary.

Planning reconciliation checked all 103 V-IDs, all 276 unique S-IDs, every named
slice prerequisite, and absence of prerequisite cycles. This is document
consistency only; it is not runtime or rules-fidelity validation.


## Verified subset boundaries

These retained boundaries and evidence pointers describe the accepted hosts.
They do not require replaying historical review workflows or certify all catalog
consumers. Broader V-series requirements stay in the vocabulary checklist.

<a id="vs-01"></a>

- [x] **VS-01 — Boolean fact eligibility (`V-001`).** Ordered effects combine
  `target.is_source_owner` and `target.is_wounded` with `all`; a full-HP owner
  receives no healing. Other boolean forms and broader fact domains remain
  outside this production proof. Evidence.

<a id="vs-02"></a>

- [x] **VS-02 — Current source-owner relationship (`V-002`).** The aftermath
  selects and heals the wounded owner of the current spell source. Ally/enemy,
  willingness, charm/mark provenance and distance relations remain open.
  Evidence.

<a id="vs-03"></a>

- [x] **VS-03 — Earlier typed damage component (`V-006`).** An ordered spell
  exposes one selected Fire component's raw, resolved and actual HP-loss values;
  normal, Resistance, Immunity, Temporary HP and overkill cases are checked.
  Arbitrary target/component combinations, prevented/healed amount selectors
  and aggregation remain open. Evidence.

<a id="vs-04"></a>

- [x] **VS-04 — Bounded arithmetic and caster/cast inputs (`V-001`, `V-007`).**
  Half of the selected resolved component uses positive-divisor `floor_divide`.
  Five formula leaf kinds read caster character level, named own-class level,
  proficiency, Intelligence modifier and selected slot level. Renamed and free
  casts work; live caster values update after a pause while the selected slot
  stays captured. Multiclass progression, other class/ability combinations,
  tables, choices, source dice and broader timing policies remain open.
  Arithmetic evidence,
  input/timing evidence.

<a id="vs-05"></a>

- [x] **VS-05 — Positive earlier-result gate across continuation (`V-011`).**
  The authored aftermath reads the earlier target's positive resolved Fire
  component, including after genuine pending-damage resumption. Damage, healing,
  slot and Empowered cost settle once; callback replay refuses. Margins, grouped
  child outcomes and other result gates remain open.
  Evidence.

<a id="vs-06"></a>

- [x] **VS-06 — Exact-source numeric pools (`V-027`, `V-038`).** Shared class
  features acquire/query/spend independent owner/source-instance pools, use
  formula capacity, retain quantity on growth, clamp on shrink and remove only
  the selected source. The combat feature menu carries the exact source through
  activation; neutral and renamed definitions work. The bounded dice-pool
  extension is checked at its limited VS-10 boundary. Source-acquisition UI,
  broader grant domains and exchanges remain open.
  Evidence,
  later combined regression.

<a id="vs-07"></a>

- [x] **VS-07 — Completed-rest numeric-pool recovery (`V-044`, `V-048`).**
  Actual Overworld Short Rest restores a fixed quantity with a capacity cap;
  Dungeon Long Rest fills eligible exact-source pools without running the Short
  policy. Start/cancel/refusal, ordinary elapsed time, downed and unrelated pools,
  renamed data and checkpoint reload are checked. Other rest/eligibility
  policies, Hit Dice, rest-start expiry, Initiative/dawn/dusk and cooldowns remain
  open. Evidence.

<a id="vs-08"></a>

- [x] **VS-08 — Weapon-rider combat-turn and owner-turn-interval limits (`V-041`).**
  Once per combat turn and once per target per combat turn retain their
  independent actor/source/option locks and real initiative progression. The
  bounded `once_per_owner_turn_interval` form adds a separately reset owner
  lock: the pre-first-turn interval starts clear; an off-turn use blocks repeats
  through other actors' turns; only the owner's next turn start resets it.
  Same-source removal/reacquisition retains the lock, while source and option
  identities remain independent. Misses, failed eligibility, empty pools and
  locked options preserve the base attack and spend no additional use. UI target
  selection and general subscriptions remain open. VS-54/55 extend own-turn,
  round/roll/active-instance scopes below. Earlier combat-turn evidence:
  rider scenario.
  Owner-interval production evidence:
  focused scenario;
  727 class checks.
  These checked slices do not close V-041.

<a id="vs-09"></a>

- [x] **VS-09 — Numeric-pool checkpoints (`V-057`).** Production SaveManager
  preserves exact owner, source, definition, capacity and remaining quantity at
  existing allowed checkpoints without reacquisition or replayed rest recovery.
  This is same-process save/load; fresh-process recovery and other rule-state
  payloads remain open. Combat locks stay transient and combat remains unsaveable.
  Pool evidence,
  post-rest evidence.

<a id="vs-10"></a>

- [x] **VS-10 — Bounded dice-pool extension (`V-038`).** Production Godot
  checks loaded neutral and renamed definitions, offered and cancelled the real
  one/two-d6 quantity choice, and matched healing to individual results after
  the selected count was paid at activation. Invalid and insufficient choices
  refused before payment, rolling or action cost; owner/source pools remained
  independent. Existing rest controls recovered counts without rolls, and
  allowed checkpoint reload retained owner/source/definition/die/count/serial
  without reacquisition or recovery replay. This path has no continuation to
  persist. Evidence: combined Godot run.
  Source acquisition UI, exchanges, transferable/pre-rolled dice, class dice
  tables, payment-after-success, catalog conversion, fresh-process recovery and
  broader V-038 coverage remain open. See the [pool contract](../mechanics/shared-resource-pools.md#bounded-dice-pool-extension--production-validated-2026-10-12).

<a id="vs-11"></a>

- [x] **VS-11 — Fixed numeric-pool exchange (`V-039`).** Production combat
  menus selected exact owned payment/restoration sources for neutral and renamed
  data; the authored 2-for-1 committed once and changed no unselected source.
  Cancellation at either choice, insufficient payment, full destination,
  same-source, another actor's source, removal after selection, replay and forged
  exchange parameters all refused without changing payment/restoration counts.
  Allowed checkpoint reload preserved exchanged counts without reacquisition or
  replay. Other resource types and policies remain open. Combined evidence.

<a id="vs-12"></a>

- [x] **VS-12 — Source-owned timed numeric self-grant (`V-027`, `V-049`,
  `V-057`).** Neutral and renamed definitions loaded through production
  DataLoader and activated through the real combat feature menu. One numeric
  use paid for +2 AC; a duplicate source refused before extra payment. Separate
  sources retained additive modifiers across staggered deadlines, exact-source
  removal and unrelated modifiers. Checks covered just-before/exact/after
  minute and hour deadlines, turn ticks, real combat/exploration clock
  advancement, scene changes and a large jump past expiry. Distinct prepare and
  recover processes preserved owner/source/grant serial/payload/absolute
  deadline through an allowed checkpoint without replay or lifetime restart;
  malformed full-save preflight refused before session replacement. This proves
  only this numeric self-grant shape, not general condition/effect semantics or
  arbitrary durable state. Production scenario;
  fresh-process recovery and malformed-save probe.

<a id="vs-13"></a>

- [x] **VS-13 — Source-owned next-matching melee-hit grant (`V-051`, the final-hit
  portion of `V-010`, bounded `V-057`).** Neutral +2 Fire and renamed +3 Cold
  definitions loaded through production DataLoader and activated through the
  real feature menu, each charging one exact source pool use. Actual weapon
  resolution proved canceled targeting, misses, ranged hits and another actor
  preserve the grant; the oldest qualifying grant is consumed once before
  damage settlement, including a critical and a base hit that downs its target.
  Fixed +2 Fire is not doubled and passes through Fire resistance/immunity;
  renamed +3 Cold passes through Cold resistance. Replaying the old result's
  completion after rearming left the new grant pending and target HP unchanged.
  Two pending grants retained source order, payload and absolute deadline over
  an allowed checkpoint in distinct prepare/recover processes without payment
  or activation replay. Malformed full-save preflight refused before replacing
  the live session. Production also checked repeat-hit, exact-source removal,
  staggered expiry and large clock jump. This does not certify general event
  subscriptions, other matchers, generic result facts or arbitrary save state.
  Production scenario;
  fresh-process probe;
  focused class checks.

<a id="vs-14"></a>

- [x] **VS-14 — Optional timed-grant end cooldown (`V-045`, `V-056`, with
  `V-027`/`V-049`/`V-057`).** Neutral +2 AC/60/3600 and renamed +3 AC/120/7200 definitions loaded
  through production DataLoader and activated through the actual combat feature
  menu. Each paid one exact-source pool use; duplicate, cooldown-blocked and
  wrong-owner dismissal commands refused without extra pool/action cost. Free
  exact-source dismissal started its cooldown at current campaign time, while
  scheduled expiry used the grant's absolute deadline. The production check
  covered just-before/exact/after timing, independent sources, one source's
  Short Rest refill while its longer cooldown remained active, and a single jump
  past both deadlines. Repeated end and replay of an old end after reactivation
  did not extend a deadline or consume the fresh grant. Omitted/zero cooldown
  retained VS-12 behavior. Distinct prepare/recover processes preserved an
  active grant and a cooldown-only record with owner/source/grant IDs, captured
  payload, serial, pool counts and absolute times; recovery did not replay
  activation. Malformed full-save preflight refused before replacing the live
  session. Only expiry and voluntary dismissal start a cooldown. Exact-source
  removal clears the active grant without a cooldown; other end reasons are
  unsupported, and this does not establish arbitrary cooldown/event semantics.
  Production scenario;
  fresh-process and malformed-save probe.

<a id="vs-15"></a>

- [x] **VS-15 — Exact-source expiring Temporary HP (`V-027`, `V-052`, bounded
  `V-057`).** Neutral 10/60 and renamed 16/120 definitions loaded through
  production DataLoader and the real feature menu; one pool use paid once and
  duplicate activation refused before cost. Lower/equal timed offers and real
  False Life kept the current amount and provenance. Actual partial damage kept
  the owner tag, full absorption cleared it without regeneration, and staggered
  exact expiry/removal could not erase a newer timed or ordinary replacement.
  Real Ranger Tireless also replaced the timed buffer after partial damage;
  ordinary ability-scaled Temporary HP now uses the declared ability modifier
  and retains a larger active grant. Zero-HP damage retained existing death-save
  behavior, and Death Ward absorbed Temporary HP before its one-time replacement.
  Distinct prepare/recover processes retained remaining amount, owner/source/grant
  IDs, serial and absolute deadlines without replay; missing fields/deadlines and
  orphan sources were refused by full-save preflight before live replacement.
  Keep-higher is the only replacement policy checked. Replacement-choice UI,
  cross-actor grants, linked effects and broader spell/class domains remain open.
  Production scenario;
  fresh-process probe;
  focused class checks.

<a id="vs-16"></a>

- [x] **VS-16 — Deterministic numeric breakpoint lookup (`V-007`).** Neutral
  and renamed tables with different integer thresholds and outputs passed
  production DataLoader and actual feature-menu activation. Capacity selected
  greatest-threshold-at-or-below values for exact, between, and above-last
  inputs; below-first and failed nested inputs failed explicitly. Growth did
  not refill, shrink clamped after rest, and repeated queries did not roll or
  spend. Empty, duplicate, unsorted, nonnumeric, and dice-input definitions were
  rejected by production loading before cost. An ordinary shared spell used the
  same lookup plus arithmetic evaluator. Dice/source-die tables, choices,
  multiclass progression, and broader capture policies remain open. Focused
  production scenario.

<a id="vs-17"></a>

- [x] **VS-17 — Explicit earlier-step typed damage sum (`V-006`, minimal
  `V-011`).** Neutral Fire/12 and renamed Cold/10 loaded through production
  DataLoader and shared ordered casting. Exact per-target raw/resolved/HP-loss
  measures stayed separate across overkill, resistance, Temporary HP and
  immunity; distinct runtime actors with one definition ID each counted once.
  Empty/all-skipped outcomes sum to zero, while absent/malformed outcomes fail.
  Invalid stage/component references refuse before slot payment. A positive
  HP-loss predicate gated one caster heal after all target outcomes. The real
  spell-slot cast resumed across three target-save choices, paid once, retained
  outcomes, healed once and refused replay without mutation. Other reducers,
  prevented/healing measures, broad result predicates and durable continuation
  saving remain open. Focused production evidence.

<a id="vs-18"></a>

- [x] **VS-18 — Optional post-roll failed-save bonus (`V-014`, minimal
  `V-010`).** Production DataLoader loaded the neutral DEX/+5 and renamed
  CON/+7 features and their shared spells. The normal spell picker opened the
  actual post-roll source chooser; the original natural d20, existing modifier
  and DC were preserved. Two instances of one DEX definition were both offered,
  and selecting the second charged only its exact pool. The +5 and +7 bonuses
  each converted failure to success before damage; +5 also stayed failed when
  the original total plus bonus was below DC and still paid once. Decline,
  cancellation, natural success, wrong actor/target, forged selection, empty or
  removed source, and replay refused or left pools/outcomes unchanged. A pre-roll
  Portent choice resumed once through a multi-target cast; spell-slot payment
  and settled target damage did not repeat. Production CombatState teardown
  released settled chooser/HUD references. This covers one fixed bonus on the
  owner's rolled failed save against a shared spell in the combat HUD host.
  Automatic failures, other roll domains/hosts, cross-actor help, dice bonuses,
  reaction budgets and general post-roll editing remain open. Focused production
  scenario with required bootstrap/parse/boot gates;
  focused development checks and clean shutdown.

<a id="vs-19"></a>

- [x] **VS-19 — Conditional payment on converted save success (`V-035`, only
  the payment-policy subset).** Production DataLoader loaded the explicit
  pay-on-choice and renamed pay-on-converted-success definitions into the real
  combat chooser. An empty conditional source was omitted; changing its balance
  to zero while the chooser was open refused settlement, and restoring the same
  source allowed the same live answer to complete. A +7 that still failed kept
  full damage and spent zero uses; a later roll converted by that source paid
  once and used half damage. The visible chooser named the conditional policy.
  Explicit pay-on-choice also charged on an accepted failure; omitted policy
  keeps the VS-18 default path. Distinct exact sources, stale/removed/forged
  refusal, decline/cancel, one cast-slot settlement, earlier target/Portent
  continuation, replay refusal and combat cleanup reuse VS-18's production
  scenario. Other policy conditions, roll domains/hosts, cross-actor choices,
  dice bonuses and general post-roll edits remain open; this does not check V-035
  as a whole. Focused production scenario with required gates;
  development checks.

<a id="vs-20"></a>

- [x] **VS-20 — Explicit success override for an owner's failed shared-spell
  save (`V-013`, narrow outcome subset).** Neutral DEX/cost-1 and renamed
  CON/cost-2 features loaded through production DataLoader and the combat spell
  picker. Accepting the real chooser made the save successful while preserving
  its natural d20, modifier, numeric total and captured DC. The explicit result
  drove half-damage mitigation and success/failure rider gates in ordered casts;
  a flat shared spell also waited for the chooser before applying its failed-save
  condition. Decline/cancel retained failure consequences without payment;
  already-successful legacy success-only, no-roll paralyzed, nonmatching,
  other-owner, empty, stale, removed and forged choices did not alter the result
  or spend a source. Numeric
  bonuses and both payment policies remain available as separate alternatives.
  A previous settled completion replayed while a fresh CON choice was pending
  left that request, both pools and target HP unchanged; the new choice then
  completed normally. Existing multi-target/Portent continuation settled the
  spell slot, earlier outcomes and damage once. Source selection remains one
  payment of the authored cost from one exact source and one modification per result. Forced failure, automatic
  outcomes without a roll, other roll domains/hosts, cross-actor help, general
  conflict precedence and catalog-wide support remain open; this does not check
  V-013 as a whole. Forced failure and general rolled outcomes are checked in VS-30, including
  its independently reviewed native-use and source-option conflict repairs. Focused production scenario with bootstrap/parse/boot
  gates;
  focused development checks, 978/0.

<a id="vs-21"></a>

- [x] **VS-21 — Optional post-roll weapon-attack bonus (`V-014`, minimal
  `V-010`, payment-policy slice of `V-035`).** Production DataLoader loaded
  neutral +5/cost-1 and renamed +8/cost-2 definitions. The actual player Attack
  control and Extra Attack each opened a chooser for a separately captured
  missed roll; selecting each exact source converted its swing once, charged
  only that source, and preserved a single Attack action payment and one d20
  per swing. The first hit consumed its armed next-hit grant only after final
  resolution; an old settled answer was refused while the Extra Attack choice
  remained usable. A stale unaffordable source answer was refused while its
  visible menu remained pending, then closing that menu settled the unchanged
  miss without damage or payment and retained the separately armed grant. The
  renamed converted-success source paid once on a final hit; the neutral
  pay-on-choice source paid once when chosen. A separate real Rogue Attack
  offered Stroke before any optional source, used the captured roll and native
  use once, and left the optional pool untouched. Focused development checks
  additionally cover Shield-adjusted final hit/payment, natural 1 and natural
  20 boundaries, forged/wrong-owner/replayed answers, and canonical target
  identity. This checks the normal player Attack/Extra Attack combat host and
  fixed numeric bonus only. Still-failed conditional payment, decline/cancel
  (beyond the production miss cancellation), other hosts, Opportunity Attacks,
  monster-owned bonuses, and shared-spell attack domains remain open; this does
  not check V-014/035 as a whole. Focused production scenario with required
  gates;
  retained Shield/natural-result development checks, 838/0;
  latest development checks after canonical Stroke repair, 841/0.

<a id="vs-22"></a>

- [x] **VS-22 — Optional post-roll bonus on shared-spell attacks (`V-014`,
  minimal `V-010`, payment-policy slice of `V-035`).** Production DataLoader
  loaded the neutral fixed +5/pay-on-choice and renamed +8/pay-on-converted-
  success definitions through the real spell picker, targeting controls and
  source chooser. A Portent-selected natural 9 converted a flat miss once with
  one spell-slot payment and one exact-source payment; a renamed +8 that still
  missed retained the result without payment. Natural 1 remained a miss and
  natural 20 remained an already-hit result without a chooser. The ordered
  renamed spell resumed both a pre-roll token and a later Empowered damage-dice
  chooser; its conditional source paid only for a final hit, while an ordered
  miss applied only its miss rider. The hit rider and damage waited for final
  settlement, the earlier ordered step remained recorded once, and replaying a
  completed flat answer did not settle or charge a newer ordered choice. Six
  casts spent six slots, and the four non-token attacks rolled one d20 apiece.
  This checks the real combat host for flat/ordered shared-spell attacks and
  fixed numeric bonuses; noninteractive callers retain ordinary resolution.
  Other spell hosts, other attack windows, die bonuses, and catalog-wide
  support remain open; this does not check V-014/035 as a whole. Focused
  production scenario with bootstrap/parse/boot gates;
  focused spell development checks.

<a id="vs-23"></a>

- [x] **VS-23 — One captured owned die bonus across checked roll choices
  (`V-014`, minimal `V-010`, payment-policy slice of `V-035`, source-die
  slice of `V-038`).** Production DataLoader loaded neutral d6/cost 1 and
  renamed d8/cost 2 sources. Real combat controls accepted the d6 on a failed
  DEX save and flat shared-spell attack; a renamed d8 remained a failed CON
  save without payment, converted a later CON save and an ordered shared-spell
  attack with conditional payment, and was offered for normal Attack/Extra
  Attack. Pay-on-choice still charged an accepted attack that missed;
  pay-on-converted-success charged only when the save or attack converted.
  The captured natural roll, save DC and attack AC remained unchanged. Query,
  Decline, stale metadata and replay did not roll or spend; a natural-1 weapon
  attack did not offer a die. An old completion left a newer chooser and its
  earlier step untouched. The ordered die receipt matched the actual source
  roll before and after the real damage choice, while ordinary damage dice
  were counted separately. A weapon-only Stroke helper refused a live shared-
  spell attack request before using the native feature or consuming the request;
  the actual Decline menu then settled the miss normally. A separate visible
  renamed spell chooser selected its offered d8 after that source was depleted;
  it paid/rolled nothing, finished only the captured miss and rider, cleared
  the pending request, and allowed the following valid cast. Real normal weapon
  Attack controls converted a captured miss to a hit with both d6/cost1
  pay-on-choice and d8/cost2 pay-on-converted-success. Each preserved its one
  d20, rolled only the selected die, paid its exact source, applied damage once,
  and refused replay. This certifies only
  the rolled-save, normal player weapon Attack/Extra Attack, and real combat
  flat/ordered shared-spell attack chooser paths. Other save/attack hosts,
  noninteractive callers, other roll windows and broader pool/payment behavior
  remain open; this does not close V-014/035/038. Final focused production
  scenario with bootstrap/parse/boot gates;
  current spells logic group, 1001/0;
  affected classes group, 849/0.

<a id="vs-24"></a>

- [x] **VS-24 — Purpose-aware owned-tool eligibility in loaded event checks
  (`V-003`).** Production DataLoader loaded neutral Surveyor's Tools and renamed
  Field Guide requirements. The real EventDialog Roll button and PlayerCommand
  path carried loaded event/check context for both an event-level skill check
  and a choice-owned check. The exact actor, task, purpose, originating event
  and check, item copy, effect, and backpack location survived into the closed
  `event_resolved.check_result`. Each enabled control executed one ordinary
  d20; an unloaded or ambiguous source executed none. A same-ability unrelated
  task, unknown purpose, different or missing tool, and another actor received
  no benefit. Removing one exact copy left the other copy eligible; removing
  both did not remove the Field Guide source. A no-tool context and an
  undeclared legacy check retained ordinary modifiers/DCs and consequences.
  Copied event/check/consequence fields did not replace loaded records. The
  selected check host charges no action/resource cost; each loaded outcome
  applied its authored gold consequence once. This checks only the loaded
  EventDialog host and its explicit task/purpose/tool/source fields. Local-room
  checks, sensory requirements, save purposes, post-roll choices, broader
  free-text interpretation and catalog-wide support remain open; V-003 remains
  partial. Focused production scenario with bootstrap/parse/boot gates,
  37 assertions;
  focused development checks, 18/0.

<a id="vs-25"></a>

- [x] **VS-25 — Optional post-roll ability-check bonus in the loaded EventDialog
  (`V-014`, payment-policy slice of `V-035`).** Production DataLoader loaded
  neutral fixed +5/cost1 and renamed d8/cost2 sources, plus ability-only fixed
  +4 and d6 alternatives. Real `BtnRoll`, native Inspiration confirmation,
  source PopupMenu and Close controls proved one original d20, captured natural,
  modifier, DC and context, no reroll for a fixed bonus, and exactly one die
  only after an accepted die choice. Converted success and remaining failure
  obeyed both pay-on-choice and pay-on-converted-success; upfront affordability
  blocked an underfunded source. The selected and unselected pools were checked
  around answers. Query, decline, empty, stale/depleted, removed, forged and
  replayed answers did not roll or spend; completed accepted-request replay was
  checked against dice, both pools, gold and receipt snapshots. A loaded
  choice-owned ability-only check used its real choice button, Roll, source menu
  and Close with one exact cost and one consequence. Pending consequences waited for the
  final result and Close carried the same receipt as the settled check. An
  underfunded source was unavailable under each payment policy. Native
  Inspiration was spent once and remained in the total before the optional
  bonus. Same-actor and other-actor re-popup and freeing a pending host canceled
  only that host's request; a newer/replacement chooser remained answerable.
  This certifies only the loaded EventDialog skill-check/choice-check host,
  including explicit ability-only checks. Death Saves, concentration,
  local-room and other check hosts, natural/test rerolls, other outcome edits
  and broader payment policies remain open; V-014/035 stay partial. Focused
  production scenario with bootstrap/parse/boot gates, 69 assertions.

<a id="vs-26"></a>

- [x] **VS-26 — Mandatory-new natural/test reroll in loaded EventDialog
  (`V-089` bounded subset).** Loaded neutral natural-only/keep and renamed
  whole-test/reroll sources use one implementation and share the post-roll menu
  with eligible numeric bonuses. Real choice, Roll, source menu, native
  Inspiration confirmation and Close controls proved failure-to-success and
  success-to-failure, keeping the new result even when worse. Normal,
  Advantage and Disadvantage preserve their declared replacement mode; the
  latter two emit one aggregate test containing two d20 faces. Original/new
  raw natural, bonus dice, DC/context, mode and floor stages remain explicit.
  A deliberately sub-floor replacement applies the captured floor before
  native Inspiration; rerolled native faces, scalar fields and visible total
  agree, with the original receipt and one prior native payment preserved.
  An accepted negative/no-floor reroll stays below zero. Natural-only retains
  nonrerolled bonus dice. One selected exact-source cost and one consequence
  settle, with no second modifier menu. Query, decline, underfunded,
  emptied/removed/stale, forged, unoffered and replayed answers cannot spend
  or roll replacement dice; completed replay preserves dice, both pools, gold
  and closed receipt. Host re-popup/teardown cancels only its own request.
  This accepts the represented loaded event/choice ability-check host only;
  weapon/save/other check hosts, automatic/no-roll results, old/new selection
  and further modifier passes remain open. V-089 stays partial. Final actual
  controls, 107 assertions and direct Godot exit 0;
  bootstrap, 185-script parse and boot gates.

Combined VS-24–26 review closed loaded-record authority, independent no-tool
context, stale-host awaits, pure reroll preflight, floor/native-bonus ordering,
negative/no-floor arithmetic and result-presentation findings. Required actual
controls and clean current-source evidence are retained above. All broader
V-series parents retain their uncovered boundaries.

<a id="vs-27"></a>

- [x] **VS-27 — Nested typed shared fact predicates with missing-safe evaluation
  (`S-024`, bounded `V-001`).** Current-source review matched the retained BUILD
  and separate production validation. `SharedStepExecutor` supports nested
  `all`/`any`/`not` and one strict typed comparison against the existing fact
  allowlist. Missing values remain unknown through `not`; `all` and `any`
  preserve three-valued outcomes, so an unknown branch cannot grant eligibility
  by itself. Numeric zero, false and unavailable facts remain distinct.
  Malformed/unknown facts and wrong types fail definition validation before
  mutation. Loaded neutral and renamed spell fixtures exercise this through the
  real CombatHUD spell picker, cast command, target click and ordered
  step/effect settlement. The 11-assertion production scenario confirms live HP
  and source-owner changes, exact one-slot/Magic-action costs, effect receipts,
  pool/timed-modifier query purity, and menu/command refusal before cost or
  effect. This proves only ordered shared-spell step/effect eligibility in that
  combat host; broader bindings, other hosts and V-001 remain open. The known
  integral-JSON-number scalar-healing parser mismatch was reproduced and fixed
  during batch review; numeric-input regressions now protect this boundary. Production
  scenario and required gates;
  focused development checks, 1008/0.

<a id="vs-28"></a>

- [x] **VS-28 — Actor/action/item/source fact bindings (`S-025`, bounded
  `V-001`).** The separate production route passes loaded neutral and renamed
  shared-spell definitions through the CombatHUD picker, target click, real
  Portent chooser and resumed resolution. It checks caster and target IDs,
  action kind/invocation, spell definition/invocation, source definition/owner/
  instance, and two exact same-definition consumed material copies. Each cast
  spends one slot and Magic Action, consumes only its captured copy and retains
  its own generated source receipt. Focused checks cover missing/wrong-kind
  identities, caller metadata spoofing, distinct source/copy IDs and a resumed
  call whose substituted caller actor/target cannot replace the captured host.
  This accepts the combat shared-spell host only; direct resolution lacks
  action/invocation/item-copy bindings, and broader V-001 remains open.
  Actual-control scenario and gates;
  focused spells logic, 1017/0.

<a id="vs-29"></a>

- [x] **VS-29 — Declared Advantage/Disadvantage policy (`S-091`, bounded
  `V-012`).** Loaded EventDialog event- and choice-owned ability checks apply
  authored Advantage/Disadvantage before the original d20. Duplicate grants of
  one mode retain separate source-instance provenance but use one two-face test;
  surviving opposite modes use the ordinary engine cancellation to one d20.
  Exact-context cancellation/prohibition suppresses only nonexempt contributions,
  recording both grant and policy sources. Pure eligibility reads do not roll or
  spend, and the actual Roll commitment rereads live sources, so removing a
  queried source returns the roll to Normal. The real loaded route retained the
  effective mode, exact contributors, natural result and closed receipt; a
  nonqualifying same-skill task remained Normal. Neutral and renamed definitions
  selected different modes/context without ID branches. Focused development
  covered duplicate/opposite/exempt/nonmatching cases and query purity. Existing
  S-105 mode provenance and pre-roll Portent natural replacement remained
  distinct: replacement reports `replaced` and does not rewrite the original
  mode. This accepts only the represented EventDialog ability-check route;
  attacks, saves, other hosts and broader V-012/S-106 remain open. Direct
  actual-control run and required gates;
  runner token-replacement scenario;
  focused logic checks, 76/0.

<a id="vs-30"></a>

- [x] **VS-30 — Explicit attack/save outcome overrides (`S-092`, bounded
  `V-013`).** Neutral cost-1 and renamed cost-2 source-owned definitions passed
  the real normal player Attack, single-target shared-spell attack, and rolled
  Character-target shared-spell save controls. Both hit/miss and save
  success/failure directions were selected. Natural 1/20, critical suppression
  on a forced natural-20 miss, unchanged numeric roll facts, exact source and
  payment receipts, stale/wrong-source refusals, once-only costs, and suspended
  ordered damage continuation were checked. Original action/slot cost and earlier
  ordered results settled once. The combat receipt retained the separate outcome
  and source provenance; the natural 1/20 remained numeric facts. Automatic/no-roll
  outcomes, canceled Death Saves, other save/attack hosts, cross-actor intervention,
  token replacement and catalog-wide support remain open; V-013 is partial.
  Actual-control scenarios and required gates;
  focused spells logic, 1,033/0.

  The later review repaired native-use ordering and rejects same-source,
  same-domain numeric/die/outcome conflicts in either declaration order. Actual
  weapon and spell forced-miss controls preserve unused Peerless Aim, while
  source cost and final consequences settle once. Acceptance is restored.
  Full logic 3,332/0 and five actual-control scenarios with required gates.

<a id="vs-31"></a>

- [x] **VS-31 — Authored shared-spell attack window context (`S-041`, bounded
  `V-010`).** The real attack and damage owners emit exact occurrence/kind,
  actor/target, action/spell/source bindings and the five ordered windows:
  before-roll, after-natural, provisional outcome, pre-damage and post-damage.
  Each exposes only its available facts. Authored ordered attack effects and
  following riders now consume the current child receipt through the parent
  adapter, including after actual attack and Empowered damage choices. A fresh
  missed occurrence cannot reuse an earlier damage window; another recipient
  cannot inherit its facts. Save and standalone damage steps clear the attack
  context. Costs, earlier steps and effects settle once; stale/wrong-host/source
  answers refuse through the existing owners. This accepts single-target shared
  spell attacks and ordered attack steps only, with the existing primary damage
  component's raw/resolved/HP-loss fields. Other hosts, general subscriptions,
  cast/source-end windows and wider damage measures remain open. The same
  review repaired integral numeric healing/Temporary HP without changing dice,
  dictionary formulas or fractional refusal.
  [Independent review and fixes](https://github.com/brandonbrown215bb-boop/DND-Sandbox-Engine/blob/d823423d979f7c566d7511801bd560f5dafb95ee/docs/reviews/slice-acceptance-2026-10-14.md);
  full logic and actual-control evidence.

<a id="vs-32"></a>

- [x] **VS-32 — Owned post-roll attack-total subtraction and local defending-AC
  adjustment (`S-095`, bounded `V-014`).** Loaded neutral amount-6/cost-1
  subtraction and renamed AC+2/cost-2 sources use the actual normal weapon
  Attack and interactive single-target flat/ordered shared-spell choosers.
  Final misses prevent damage; final hits settle damage after selection.
  The exact attacker/source/feature/pool/domain receipt preserves original
  natural, modifier, total, profile and AC alongside the final comparison.
  Defender AC stays unchanged. Pay-on-choice charges once; conditional payment
  charges only a final hit. Decline and removed/depleted sources finish the
  captured attack without adjustment payment. Wrong actor/window, stale answer
  and replay refuse; eleven attack occurrences roll eleven d20s, and each cast
  pays one slot. Natural 1/20 do not offer adjustments. Ordered prior results
  settle once and the receipt survives a following actual Empowered damage
  choice. A converted shared-spell miss retains its receipt in the pre-damage
  window. Review confirms miss exits precede next-hit grant consumption and
  damage-side resource use; no new runtime repair was required. Other hosts,
  cross-actor intervention, no-roll outcomes and Death Saves remain open.
  Separate validation;
  actual controls and required gates;
  focused spells logic, 1,055/0.

<a id="vs-33"></a>

- [x] **VS-33 — Exact prior-result identities and additional measures
  (`S-034`, bounded `V-006`).** Fresh-chat review reconciled the retained
  separate production validation before dependent S-043 BUILD. Loaded neutral
  and renamed ordered spells select the exact runtime target, step and typed
  component; repeated component types require an ID. Receipts distinguish raw,
  resolved, prevented, absorbed, HP loss and actual capped healing. Same-type
  actors remain separate, missing/malformed/future/wrong-step references refuse,
  and a settled receipt survives a later roll choice and live HP/source changes.
  Production validation used the real HUD picker and area target control and
  observed one slot/action per cast; the focused spells logic passed 1,064/0.
  `result_sum` remains the VS-17 raw/resolved/HP-loss sum. Cast-target selectors
  and malformed/unavailable cases are covered by focused checks; the real
  control exercised `target: same`. This accepts only the loaded ordered
  shared-spell boundary; broader hosts and reducers remain open.
  Acceptance reconciliation;
  separate validation;
  retained production run.

  Batch C review
  retains VS-33 after repairing single-entry list component identities. Explicit
  IDs and type ordinals now survive mapped damage into later authored consumers;
  scalar step-derived identities are unchanged.

<a id="vs-34"></a>

- [x] **VS-34 — Numeric margin and settled-HP gates (`S-043`, bounded
  `V-011`).** Loaded neutral failed-save margin and renamed ordered HP-after-
  damage consumers use signed numeric margin and the exact HP snapshot at the
  selected completed settlement. Actual picker/save/target controls verified
  below/equal/above thresholds, S-092 forced outcomes with retained rolled
  margin, no-roll margin unavailability, and a later Empowered damage choice
  that pauses aftermath until settlement. HP probes distinguish the captured
  post-damage value from pre-damage HP, temporary-HP absorption, overkill,
  later healing/unrelated damage, a settled zero-damage receipt and missing or
  malformed/future selectors. Costs and ordered aftermath settle once.
  S-095 adjusted attack total/AC compatibility assertions passed; its recheck
  runner had an unrelated post-scenario monster-AI engine error, documented in
  the validation report. Only these loaded ordered shared-spell hosts are
  accepted; grouped gates and wider V-011 remain open.
  Separate validation;
  production and focused evidence.

  Batch C retains VS-34. Its combined real-control regression reads the selected
  mapped component only after that target's HP/margin gate qualifies. The clean
  later S-095 control run is retained in the Batch C report.

<a id="vs-35"></a>

- [x] **VS-35 — Independent save/miss damage and riders (`S-098`, bounded
  `V-015`).** Actual flat and ordered shared-spell attack/save controls used
  independent complete damage-scale and rider maps. A post-roll AC choice
  changed provisional hit to final miss without changing the roll; odd half
  damage retained the miss, then Resistance and Temporary HP settled in order
  with no hit-only rider. Flat and ordered two-target saves produced distinct
  success/failure damage, condition and HP results, and ordered continuation
  survived a following damage choice/step without early or duplicate effects
  or costs. Malformed maps refused before cast payment. Adjustment query,
  decline, wrong-owner/window, stale and replay behavior passed its actual
  control. Only loaded flat/ordered shared-spell attack/save routes are
  accepted; other hosts, standalone damage/effect steps and S-099 Evasion or
  recipient exemptions remain open.
  Separate validation;
  actual controls and focused checks.

  Batch C retains VS-35 after rejecting maps without an owning attack/save host
  before payment and repairing Uncanny Dodge's composition with zero/half hit
  scales. Focused spells passed 1,091/0 and the affected actual controls passed;
  the report distinguishes a repaired fixture initiative race from clean cases.

<a id="vs-36"></a>

- [x] **VS-36 — Ally/enemy/willingness and exact-giver relations (`S-026`, bounded
  `V-002`).** Actual Character Sheet choices for Unknown, Unwilling and Willing
  were consumed by loaded neutral/renamed shared-spell definitions through the
  CombatHUD picker and target click. Unknown stayed unavailable beneath `not`;
  represented ally and enemy cases selected distinct effects. Two givers' same-kind
  source records remained independent, and removing one exact source changed only
  its own query and consumer. Missing/ambiguous relationship membership returned
  unavailable at the production fact reader; no such membership is selectable as a
  combat target in the current UI. Save/load recovered willingness in a fresh process,
  and malformed values were refused before live-state replacement. The renamed mark
  consumer uses a generic exact source-owned record; native Hunter's Mark is not
  certified as a per-target source. General factions, social AI, free-text consent and
  broader V-002 remain open. Separate validation;
  actual controls and gates.

<a id="vs-37"></a>

- [x] **VS-37 — Live located distance predicates (`S-027`, bounded `V-002`).**
  Loaded neutral actor-relative and renamed source-relative consumers execute
  through the real combat spell picker/target route. Axial center distance is
  measured in feet at 5 per hex, including exact 10-foot equality. Moving the
  actual target or exact placed zone changes eligibility; removing the zone is
  unavailable. Two same-definition actors/sources retain distinct endpoints.
  An existing save-choice pause proves subsequent predicates use live caster
  position, while settled effects remain once-only. Copied/removed actors cannot
  borrow old combat/room positions. Room lookup requires the current active
  party Character and has focused owner checks, not new room UI acceptance.
  The located-source fixture binds an existing zone through the internal cast
  adapter; arbitrary source selection, auras, elevation/path/footprint distance,
  movement and LOS operations remain open.
  Independent review;
  actor/source controls;
  paused live-range controls.

<a id="vs-38"></a>

- [x] **VS-38 — Required senses and causal save context (`S-029`, bounded
  `V-003`).** Loaded flat and ordered shared-spell saves retain authored
  cause/purpose/origin-effect and canonical definition/owner/invocation/step
  receipts. Owned failed-save bonuses match ability plus authored cause/purpose
  and optional represented see/darkvision. Otherwise identical avoid/end,
  maintain and ordinary CON controls remain distinct; unknown hearing is
  unavailable. Darkvision requires usable sight as well as range. The real
  chooser rechecks live saving-actor position/grid against captured cast origin;
  changed sense/source, wrong owner, same-ID replacement and replay cannot pay
  for a different occurrence. Actual ordered controls retain one prelude,
  original save/DC and cast cost, settle accepted recovery once, and apply the
  original 5 damage once when lost sight forces decline. No new durable state.
  EventDialog sensory additions, other roll hosts, Death Saves/concentration
  choices, general perception and free-text inference remain open.
  Independent review;
  final controls and focused 1131/0 checks.

<a id="vs-39"></a>

- [x] **VS-39 — Round and actor action history (`S-030`, bounded `V-004`).**
  Shared combat predicates distinguish first round, an actor's active first own
  turn, committed action and attacked-target history since combat-turn/owner-turn
  starts. Owner-turn facts are unavailable before that subject has a boundary,
  including under negation. Late round-two participants retain their own first
  turn. Cancel/refusal/query do not fabricate events; resolved misses count as
  attacks. Same-turn resume is idempotent; fresh encounters reset transient state.
  Actual loaded consumers retain exact recipients and once-only costs/effects.
  Narrow monster weapon controls additionally verify refused targets, off-turn
  hit/miss and recording after execution rather than AI intent. Other native
  commands/attack hosts and durable action history remain open. No new rider-lock
  or source-pool policy. Final controls and gates;
  independent review.

<a id="vs-40"></a>

- [x] **VS-40 — Exact-source damage history (`S-031`, bounded `V-004/006/057`).**
  Settled Character damage retains exact recipient, causal actor/source and raw,
  prevented, ward-plus-THP absorbed, pre-THP resolved and capped HP-loss measures.
  Combat-turn and target owner-turn baselines reset on actual starts. Bounded
  last-minute history keeps at most 128 source/second buckets, expires at age 60
  and survives allowed checkpoints with its absolute clock and identities.
  Direct casts allocate distinct sources; paused completion and replay cannot
  duplicate settlement. Loaded neutral/renamed controls, immunity/overkill and
  source/target isolation pass. Two fresh processes and production clock advances
  verify recovery, 59/60 equality, large jumps and malformed source/quantity/time
  refusal before live replacement. Dictionary-only/unattributed damage,
  arbitrary source/interval selectors and broader durable state remain open.
  Recovery;
  independent review.

<a id="vs-41"></a>

- [x] **VS-41 — Explicit settled-result sum/min/max (`S-035`, bounded `V-006`).**
  Earlier settled attack/save/damage steps select exact runtime targets and
  typed component IDs once. Sum's empty policy is zero; empty min/max and
  missing/malformed/unfinished inputs are unavailable. Explicit misses without
  damage components are known empty selections; actual component zero is a
  value. Forward/ambiguous selections refuse before ordinary costs. Neutral and
  renamed actual casts produce different sum/min/max aftermath; the added real
  area cast selects two same-definition goblins and repeated fire components,
  excluding 19-point packets. Selected sum 11 rounds once to healing 5, min adds
  healing 2 and max grants 5 THP. Empowered suspension retains finalized input
  and once-only history/cost/aftermath through replay refusal. Existing VS-17 sum
  and VS-33 component absorption semantics remain. General collections remain open; grouped all/any/count is accepted separately
  as VS-42 below. 1158/0 logic and passing reducer cases
  (combined runner's old action fixture failed, then passed separately above);
  independent review.

<a id="vs-42"></a>

- [x] **VS-42 — Completed all/any/count child groups (`S-044`, bounded `V-011`).**
  Ordered combat shared spells select explicit earlier attack/save steps and
  exact all/same/cast targets. Every selected step completes before any/count
  can pass; final flags include supported overrides. Repeated attempts and
  same-definition actors remain distinct. Empty and skipped policies are explicit;
  missing/unfinished/wrong-target groups remain unknown under negation. Actual
  loaded save controls prove count below/at/above, mixed all/any and skipped/empty
  policies; actual attack/Empowered controls prove suspension, final override,
  once-only costs/riders and stale/replay/teardown refusal. No durable fields or
  arbitrary action composition. Independent acceptance and retained evidence.

<a id="vs-43"></a>

- [x] **VS-43 — Source die/number formula inputs and timing (`S-036`, bounded `V-007`).**
  Exact transient cast inputs bind loaded integer bounds, owner/spell/invocation
  and captured/live actor parameters. Every number choice precedes parameter
  capture regardless of declaration order; review reproduced and repaired this
  timing defect. Actual lower/upper choices heal 2/4, captured WIS stays +1 and
  live WIS becomes +4 through Empowered damage; cancel/old answers/caller
  substitution cannot spend or supply a new input. The actual source-die attack
  consumer retains exact face 7/source/owner after removal, heals 14 once, refuses
  revalidated THP and repeats queries without RNG/payment. Save receipt code and
  existing bonus controls were inspected; no separate actual save-to-formula
  consumer is certified. No transferable dice inventory, new durable fields,
  progression tables or broad formula hosts. Independent acceptance, repair and evidence;
  final numeric controls/gates.

<a id="vs-44"></a>

- [x] **VS-44 — Represented class levels and progression tables (`S-037`, bounded `V-007`).**
  Optional saved class allocations distinguish each known owned class from total
  level, proficiency and selected slot. Absent class is zero; malformed allocation
  is unavailable and invalid saves refuse before live replacement. Declared bounded
  numeric/die-size rows validate thresholds, supported dice and below-first policy.
  Actual feature/quantity/command controls roll two independent source dice;
  capacity growth preserves current, shrink clamps and neither refills nor resets
  activation serial. Actual spell controls retain captured rows5/7 while live
  rows become9/11 through later Empowered selection. Review repaired unavailable
  live-only inputs spending a slot/action; preparation now preflights every
  parameter before costs without capturing live values. Final actual class-table
  and numeric controls/gates pass; distinct fresh processes retain allocation and
  two spent pools, and five malformed full saves refuse. Primary restore is bounded;
  native leveling refuses explicit allocations. No full native multiclass grants/
  slots, leveling UI, transferable dice or broad formula hosts.
  Independent Batch F review;
  final controls/gates;
  fresh-process recovery.

<a id="vs-45"></a>

- [x] **VS-45 — Authored natural-d20 and final-total floors (`S-038`, bounded `V-008`).**
  Loaded EventDialog ability checks capture actor-formula thresholds and exact
  owner/definition/instance/effect provenance before RNG. Raw/effective natural,
  modifiers/bonus dice, native floor stage, pre-floor subtotal, authored uplift and
  final total remain distinct. Actual controls cover below/equal/above, natural1/20,
  signed modifiers, no-floor negative totals, Advantage/Disadvantage, independent
  sources and source removal. Mandatory-new rerolls retain captured thresholds
  and original receipts after source/stat changes without duplicate RNG/payment.
  This domain compares total/DC; attack/save floors, critical/outcome overrides
  and chosen old/new rerolls remain outside it. No new durable state.
  Independent Batch G review;
  36-assertion actual floor controls/gates.

<a id="vs-46"></a>

- [x] **VS-46 — Legal AC alternatives and permanent-preserving scores (`S-039`, bounded `V-009`).**
  Typed self-targeted numeric-pool feature protections compare eligible authored
  base AC with equipment/native AC by maximum, include a legal shield once and
  apply compatible additions afterward. Fixed set/floor/cap/add score operations
  project over permanent fields. Actual feature/equipment and monster weapon
  controls distinguish selected AC19/17 at attack total18, unknown equipment,
  removal/expiry and original source costs/clocks. Permanent fixed increases stay
  beneath a temporary setting. Review repaired temporary CON becoming permanent
  level-up HP and temporary scores changing Epic Boon eligibility/options; seeded
  progression and actual boon-panel regressions pass. Fresh-process saves retain
  permanent scores, grants and spent pools; malformed saves refuse before mutation.
  No item/aura grant host, form AC or temporary-CON HP adjustment is certified.
  Independent review/repairs;
  40-assertion final protection controls/gates.

<a id="vs-47"></a>

- [x] **VS-47 — Exact recipient choice among overlapping protections (`S-040`, bounded `V-009`).**
  Declared stack/exclusive groups preserve exact equal-value grants and exclude
  incompatible benefits across definition IDs. Actual recipient popup chooses an
  exact still-owned grant for free. Equipment suppression retains preference;
  selected removal/expiry clears it and falls back to an original eligible source
  without acquisition, deadline restart or refill. Wrong actor, recipient/source
  loss, decline, mutated request, old generation, replay and teardown cannot change
  newer selection. Lasting selection/grants/four spent pools survive distinct
  fresh processes; pending menus do not. Fourteen malformed full-save cases reject
  before live replacement. Cross-actor auras and THP replacement remain open.
  Independent review and final controls;
  retained fresh recovery.

<a id="vs-48"></a>

- [x] **VS-48 — Declared old/new EventDialog rerolls (`S-106`, bounded `V-089/V-012`).**
  Actual loaded event/check controls choose old/new for better/worse replacements,
  or retain mandatory-new policy. New-test mode and actor-formula bonus capture
  before payment; full original/replacement receipts retain floor stages, ordinary
  modifiers and bonus-dice policy. Cancel after dice retains old after one paid
  replacement. Source loss before purchase settles the original without an invalid
  keep menu, extra RNG or another consequence. Re-popup/teardown tracks the correct
  pending decision. No new durable state or another actor's intervention.
  Independent review/repairs;
  final review controls and gates.

<a id="vs-49"></a>

- [x] **VS-49 — Weapon and shared-spell reroll consumers (`S-225`, bounded `V-089/V-012/V-014`).**
  Actual normal Attack/Extra Attack, flat/ordered shared attacks and flat/ordered
  shared saves consume the common captured-test operation. Original AC/DC, fixed
  bonuses, signed Bless/Bane/Blade Ward dice, pre-roll token facts and weapon
  critical range survive. Final kept natural controls critical/damage/next-hit
  aftermath; visible bonus-die receipts use the kept faces. Paid keep stages
  retain canonical kind/actor/host/current-request ownership through continuation.
  Real shared-save old/new popups, wrong-kind answers and completed replay checks
  supplement mandatory-new save controls. Earlier swings/steps, following damage
  choice and original action/slot/native/source payments settle once. Off-turn,
  exploration, Death Save and concentration choice hosts remain outside this row.
  Review and exact commands;
  47 review + 41 weapon + 54 shared-attack + 31 map assertions.

<a id="vs-50"></a>

- [x] **VS-50 — Recipient damage maps and chosen exemptions (`S-099`, bounded `V-015`).**
  Character-owned success/failure maps match exact shared-save ability/cause/
  purpose/origin; native Evasion retains priority. Flat shared spells' actual
  caster popup selects bounded live area recipients. Authority belongs to the
  exact cast/invocation and recipient objects; forged decisions, copied IDs,
  replaced recipients, source loss, duplicate selections and another invocation
  grant no exemption. Same-definition targets retain independent save/damage/
  rider outcomes. Scaling floors before Resistance/THP; chosen zero damage leaves
  the original save and independent rider mapping intact. Decline spends only
  the original cast. No aura, universal Evasion, monster map catalog or ordered-
  step exemption declaration is certified; new choice state stays transient.
  Independent review;
  final production controls.

<a id="vs-51"></a>

- [x] **VS-51 — Final-result payment predicates (`S-100`, bounded `V-035`).**
  Selected exact numeric-pool sources reserve without pre-spending, require upfront
  funds, commit on declared final success/failure and refund mismatches/cancel.
  Real save chooser controls verify one-use/two-use costs, both matches and
  mismatches, captured roll/DC, independent pools and once-only original slot.
  Source loss/recreation, replay and teardown leave no charge or hidden lock.
  Shared attack paid flags match actual receipt/pool settlement. Reroll-specific
  payment predicates, cross-actor budgets and other roll hosts remain open.
  Review and evidence.

<a id="vs-52"></a>

- [x] **VS-52 — Component and whole-occurrence reductions (`S-109`, bounded `V-016`).**
  Fixed integers/actor-only formulas reduce scaled typed damage before mitigation.
  Exact component IDs survive flat/ordered attack/save/automatic-damage adapters;
  occurrence allocation follows authored component order, floors at zero and
  discards overflow. Raw/prevented/resolved/THP-absorbed/HP-loss stay distinct.
  Initially unavailable formulas refuse before slots/actions/RNG; canonical pending
  Empowered requests settle once and refuse wrong occurrence/stale/replay/teardown.
  Optional paid prevention and other damage hosts remain open.
  Review and limits.

<a id="vs-53"></a>

- [x] **VS-53 — Scoped mitigation bypass (`S-110`, bounded `V-016`).**
  Exact component/occurrence declarations independently select resistance,
  immunity, ward and the narrow Sphere prevention gate. Other layers, sibling
  components, later sources and THP retain normal settlement. Actual casting
  controls honor the damage-only typed-component save definition through either
  caster/target Sphere; ordinary spells remain blocked without costs. Pending
  Empowered policy remains canonical against forged display policy/new occurrences.
  Flat/other prevention, general monster/world damage and paid bypass remain open.
  Independent review.

<a id="vs-54"></a>

- [x] **VS-54 — Own-turn, round and first-round rider limits (`S-056`, bounded `V-041`, `V-004`).**
  Numeric-pool weapon-hit riders independently declare own-turn/first-round
  eligibility and once-per-round limits. Actual initiative supplies the round;
  extra turns and refreshed action budgets do not unlock an already used option.
  Real Attack/hex and off-turn controls preserve exact actor/source/option
  ownership, original Action and pool quantities. Renamed d6 data changes the
  own-turn policy. Other action hosts and general subscriptions remain open.
  Independent review and production controls.

<a id="vs-55"></a>

- [x] **VS-55 — Actual-roll and active-grant rider limits (`S-057`, bounded `V-041`).**
  Weapon riders bind actual actor/target objects and settled roll identity with
  captured weapon/critical profile. Independent exact sources retain separate
  allowances. Once-per-active-instance consumption belongs to the source's timed
  AC grant; used options survive allowed fresh-process checkpoints with the
  original grant/deadline and spent pool. Eight malformed full saves refuse
  before session replacement. Completed hits, including ineligible hits, cannot
  consume later grants through replay; new grants require new hits. Other roll
  hosts and active-effect carriers remain open.
  Review, repair and retained recovery evidence.

<a id="vs-56"></a>

- [x] **VS-56 — Exact-source conditional rider payment waiver (`S-058`, bounded `V-042`).**
  An owned active timed AC grant can waive its numeric rider's one-use payment
  for the declared ordinary weapon or Opportunity Attack parent. Actual controls
  work with an empty owned pool, preserve original Action/Reaction and activation
  payment, and still consume the option lock. Renamed data changes parent and die;
  sibling grants cannot waive another source. Payment substitutions, free dice
  inventory and other budgets/hosts remain open.
  Independent review and receipts.

<a id="vs-57"></a>

- [x] **VS-57 — Filtered progression choice acquisition (`S-045`, bounded `V-025`).**
  Real ClassTraining selectors acquire the declared count with level, represented
  class, typed stable actor facts, prerequisites and duplicate/repeatable rules.
  Pending dependent menus refresh; invalid or replayed choices grant nothing.
  Loader refuses malformed count/pick/level values and unsupported fact contexts.
  Neutral and renamed actual controls plus saved predicate/class eligibility
  and fresh-process multi-pick spell recovery pass.
  Repairs, review and evidence.

<a id="vs-58"></a>

- [x] **VS-58 — Safe opt-in progression replacement (`S-046`, bounded `V-025/V-027`).**
  Proposed selections validate explicit prerequisites and existing trained spell
  capacity/list dependencies before mutation. Cantrip versus leveled expansions
  and earned primary features stay distinct. Existing represented independent
  class/race/permanent/creation/skill/Fighter/active-option sources retain grants.
  Actual renamed/stale/replayed controls and eight malformed full-save refusal
  cases pass. General item/cast carriers, mode boundaries and full native
  multiclass acquisition remain open.
  Repairs, review and evidence.

<a id="vs-59"></a>

- [x] **VS-59 — Exact item/cast/progression carriers (`S-049`, bounded `V-027/V-057`).**
  The same fixed additive AC/walking-speed payload projects from exact equipped
  copies, passive progression entitlements/selected occurrences and timed flat
  automatic self-casts. Independent identical definitions retain separate source
  receipts; stow, replacement, destruction, expiry and concentration cleanup end
  only the applicable source. Derived stats do not become permanent bonuses.
  Fresh-process checkpoints retain original identities, payloads, spent slots and
  remaining time; both player and party DTOs refuse malformed carriers, including
  concentration pointing at an ordinary sibling cast, before session replacement.
  Independent review, repairs and evidence.

<a id="vs-60"></a>

- [x] **VS-60 — Real source acquisition/removal controls (`S-050`, bounded `V-027`).**
  Actual Choose/Replace, exact-copy Equip/Stow, ordinary spell selection/casting
  and exact-cast Dismiss controls use the same owned sources. Stale/wrong-kind
  commands refuse; original Action/slot costs settle once. Current-turn movement
  follows acquisition, dismissal and concentration loss without refunding spent
  distance after exhaustion, mode selection or Dash. Neutral/renamed fixtures
  change amounts and lifetimes through the same runtime. Fixed duration carriers
  do not offer unsupported Extended Spell; other recipients, general resource
  grants, named nonstacking policies, forms and catalog conversion remain open.
  Independent review and actual-control receipts.

<a id="vs-61"></a>

- [x] **VS-61 — Dice-pool progression and captured faces (`S-051`, bounded `V-038/V-007/V-057`).**
  Opt-in `on_acquire` / `new_dice_only` pools capture distinct owner/source/serial
  dice even for equal faces. Declared class-level capacity/size tables and explicit
  recalculation preserve retained faces/sizes without refill; shrink keeps oldest
  dice and completed rests generate only vacancies with new identities. Actual
  feature/quantity/command controls cancel without RNG or spend the oldest selected
  quantity and one authored action using stored faces. Sibling sources survive
  spending/removal. Numeric reservations/exchanges cannot consume captured dice.
  Fresh-process checkpoints retain mixed generations and serials without RNG;
  22 malformed full saves across both DTO paths refuse before session replacement.
  Retained evidence: 1182/0 class/persistence checks, 69/0 focused assertions
  (12 actual-control checks), 202-script parse/boot and existing dice/rest controls.
  Authored class/subclass pools and the existing self-healing consumer only;
  arbitrary die selection, transfers, other consumers/policies, leveling UI,
  tokens, exchanges and catalog conversion remain open. No gameplay rerun or
  runtime repair was needed on matched source during independent review.
  Independent review and receipts.

<a id="vs-62"></a>

- [x] **VS-62 — Turn-start/Initiative numeric-pool recovery (`S-062`, bounded `V-044/V-041`).**
  Actual settled Initiative and tracked turn-start events restore fixed/fill/floor
  quantities on exact numeric sources, clamped to owned capacity. Actor-only
  formulas require available integral values; location changes and capacity
  recalculation do not emit recovery. Eligible sources in a declared group are
  mutually exclusive or declined. Same-event entry, budget reset, stale/replayed
  choices, public metadata edits, changed definitions/formula results/capacity,
  wrong actor and removed/reacquired sources cannot commit another recovery.
  Actual controls prove Initiative choice, turn recovery, exact feature/source
  spending, blocked actions while pending, decline, next-own-turn recovery and
  teardown with zero recovery RNG/action cost. Retained evidence: 1227/0 earlier
  class/persistence checks; final 67/0 N assertions (20 actual-control checks),
  204-script parse/boot, Monk 61/0, numeric rest 19/0 and dice pool 18/0.
  Existing quantities persist without new DTO fields or checkpoint permission.
  Living Character player-entity hosts only; native resource conversion, combat
  dice recovery, cross-actor recovery, secondary option costs/effects, extra-turn
  hosts, random/time policies and catalog conversion remain outside acceptance.
  All sixteen source hashes match; no runtime repair or repeated gameplay run.
  Independent review and receipts.

<a id="vs-63"></a>

- [x] **VS-63 — Captured recipient grants (`S-082`, bounded `V-054/V-057`).**
  Exact captured pool dice move oldest-first with original face, size, generation
  and identity; formula tokens/permissions capture one self-benefit value.
  Original giver payment, recipient selection and immutable source/giver/recipient/
  group/deadline commit once through Features, CombatCommand and the recipient
  popup. Cancel, stale objects/sources/pools/definitions/turns/budgets, replay and
  teardown preserve costs and RNG. Later giver progression/removal leaves gifts
  intact; transferred-source high-water marks prevent die identity reuse after
  reacquisition. Recipient Action/Bonus Action/own-turn Reaction consumes each
  gift once for healing or ordinary Temporary HP. Both DTO paths and cross-actor
  links preflight before replacement; recovery retains original expiry and serials.
  Retained proof: final 1221/0 class checks, 138/0 P assertions (38 actual controls),
  207-script parse/boot; earlier 1328/0 classes/persistence and 69/0 M controls;
  distinct-process recovery with 30 malformed-save refusals. All 28 builder hashes
  matched before review; no runtime change or repeated gameplay run was needed.
  Batch P left S-083 partial; VS-64 below accepts Q's shared captured weapon-attack
  bonus consumer. VS-63 alone adds no roll replacement, casting permission,
  off-turn intervention, broader origins or catalog acceptance.
  Independent review and receipts.

<a id="vs-64"></a>

- [x] **VS-64 — Recipient budget and shared captured bonus (`S-083`, bounded `V-054`).**
  One transfer captures a single shared weapon-attack bonus face, one original
  giver quantity and independent source/group/recipient/deadline records. Each
  beneficiary selects that stored face in its missed normal Attack/Extra Attack,
  pays its own Reaction and consumes only its gift, without bonus RNG. Standalone
  HP commands cannot consume an attack gift. Actual controls prove both recipients;
  stale/expired/replayed/revoked answers cannot spend. Distinct-process recovery
  retains face 2 and deadline 60 at clock 17 after giver level/source removal.
  S-082/VS-63 and S-051/VS-61 remain accepted prerequisites. No other roll host,
  casting permission, replacement token or catalog certification is implied.
  Independent Q review.

<a id="vs-65"></a>

- [x] **VS-65 — Another Character's fixed helping modifier (`S-097`, bounded `V-014/V-035`).**
  A willing conscious party helper contributes a fixed bonus to another Character's
  missed normal weapon Attack/Extra Attack. Its exact source object/definition/pool
  and its own Reaction pay once; a spent attacker Reaction does not prohibit help.
  Wrong owners, same-ID helper/source replacement, definition/budget/turn/clock
  changes and replay refuse before unintended payment/RNG/effects. Stale visible
  choices decline through the original request, retaining its roll/action and
  continuation; actual controls prove one helper payment and two original swings.
  This satisfies S-097's one already-supported operation with a fixed modifier;
  defensive, outcome, reroll and token interventions and other roll hosts remain
  unaccepted. No broad V-013/V-089/V-090 completion follows from the slice's mapping.
  Independent Q review.

<a id="vs-66"></a>

- [x] **VS-66 — Integer allocation across recipients (`S-101`, bounded `V-036`).**
  Loaded neutral/changed Features/source controls allocate one fixed actor-formula
  total as integer HP/Temporary HP under recipient count, total and per-target caps.
  Validate the complete selection and exact actor/recipients/source/budget/turn/clock
  before one source quantity/action and any HP effect. Cancel/refusal pays nothing;
  declared forfeit/require-full remainder policies are checked. Duplicate, fractional,
  excess, stale and wrong-owner rows cannot partially settle. Actual plain 12 split
  4/3 heals HP 1 to 5/4; changed 8 split 4/3 grants keep-higher Temporary HP 4/3.
  Living combat Character hosts only; no half-max-HP or arbitrary effect policy.
  Independent Q review.

<a id="vs-67"></a>

- [x] **VS-67 — Rolled total and exact retained-die allocation (`S-102`, bounded `V-036/V-038`).**
  One numeric source quantity/action buys one revealed d6/d8 total, split across
  recipients without reroll or further payment. Cancel/refusal forfeits that paid
  reveal. Captured-dice mode instead confirms exact owned die IDs without RNG,
  including non-prefix selections; per-recipient die-count and source spend bounds
  apply. Unselected ordered identities/faces remain in the pool. Both total and
  die modes validate all recipients before HP/Temporary HP consequences; requests
  stay transient. Recovery preserves the selected pool subset without regeneration;
  both DTO paths reject duplicate/quantity-mismatched dice before session replacement.
  Q evidence: retained 1358/0 class checks, 108/0 persistence, 138/0 P assertions
  (38 actual controls), distinct-process recovery and 14 malformed-save refusals;
  final 70/0 Q controls and 212-script parse/boot after a punctuation-only repair.
  No new durable field, save permission, catalog or broader allocation effect.
  Independent Q review.

<a id="vs-68"></a>

- [x] **VS-68 — Starting versus multiclass permanent grants (`S-047`, bounded `V-026/V-027`).**
  Loaded opt-in class data grants distinct starting and multiclass proficiency,
  expertise and exact backpack equipment once through real creation and class-level
  controls. Returning to a class retains its original entry receipt. Full-grant
  capacity and stale-state checks refuse before mutation; oversized creation now
  explains refusal and cannot register a blank actor. Independent permanent
  proficiencies survive feature-choice replacement. Primary choices support only
  weapon/armor/skill arrays; secondary native feature tables must be empty.
  No native multiclass casting, subclasses or catalog certification.
  Independent 018 review and repairs.

<a id="vs-69"></a>

- [x] **VS-69 — Permanent class/character-level deltas (`S-048`, bounded `V-026/V-007/V-057`).**
  Ordered acquisitions distinguish each class allocation from total character
  level. Authored positive permanent ability/fixed max-HP gains and total-level
  proficiency execute once; CON uses underlying scores and existing retroactive
  HP arithmetic. Both acquired classes observe their character-level entries,
  while a sibling class cannot borrow primary class levels. Saved history,
  pending levels and exact receipts validate on both DTO paths; restore reads
  saved totals/items without applying grants. Removed starting gear stays removed.
  Final proof: 1543/0 class/persistence checks, 18 actual-control checks,
  215-script parse/boot and distinct-process recovery (20260/40480), 20 malformed
  full-save refusals, zero RNG. Fixed level HP, existing living full heal and
  explicit opt-in classes only; reversible HP effects/resources/casting remain open.
  Independent 018 review and repairs.

<a id="vs-70"></a>

- [x] **VS-70 — Cast-completion and source-end context (`S-042`, bounded `V-010`).**
  Successful shared combat casts publish school, spell identity, effective and
  paid slot, source, invocation/action and completion facts after resolution;
  source-end receipts retain the exact reason/cause. Publishing a fact grants no
  action. Focused Godot checks and the production spell lifetime scenario passed.
  Catalog consumers and exploration casting remain open.
  Batch 019 review.

<a id="vs-71"></a>

- [x] **VS-71 — Source-linked event termination (`S-072`, bounded `V-049`).**
  Shared spell rules match attack, completed cast, movement, Character status,
  inventory equipment and represented-combat range events; only the exact
  subscribed source ends. Player and monster movement publish from the shared
  step. Monster status-removal paths outside shared controls, exploration range
  and catalog conversions remain open. Final evidence: 1729/0 logic checks,
  215-script parse/boot and production spell lifetime scenario with 0 failures.
  Batch 019 review.

<a id="vs-72"></a>

- [x] **VS-72 — Exact causal damage exception (`S-073`, bounded `V-049`).**
  Settled damage retains its source-instance ID; `this_source` exempts only the
  matching source while unrelated damage ends the subscribed source and records
  the cause. Focused Godot checks cover both outcomes. End receipts are transient
  and bounded to 128 entries.
  Batch 019 review.

<a id="vs-73"></a>

- [x] **VS-73 — Suppression without removal (`S-074`, bounded `V-050/V-057`).**
  A source-owned condition remains stored with its original duration while
  suppressed; its clock advances, and an expired condition never returns on
  exit. Batch 020 review.

<a id="vs-74"></a>

- [x] **VS-74 — Independent suppressor ownership (`S-075`, bounded `V-050`).**
  Overlapping aura sources and recipients retain separate identities. Removing
  or moving one source does not expose a condition another source still masks.
  Batch 020 review.

<a id="vs-75"></a>

- [x] **VS-75 — Moving Character aura membership (`S-080`, bounded `V-053`).**
  The combat projection recomputes direct Character bearer/recipient distance;
  actual movement out and back across the authored radius restores and suppresses
  the same condition. Source and bearer are the same Character in this bounded
  host. Batch 020 review.

<a id="vs-76"></a>

- [x] **VS-76 — Source-owned casting permission (`S-134`, bounded `V-028/V-027`).**
  Prepared/book/item/innate sources retain their own spell, ability and
  restrictions; exact equipped/attuned item copies stay independent.

<a id="vs-77"></a>

- [x] **VS-77 — Exact casting permission/payment (`S-135`, bounded `V-028/V-031`).**
  Commands rebuild current owned permissions; forged pairings and stale policies
  refuse before costs. Slot/free/point/item payments retain their selected source.

<a id="vs-78"></a>

- [x] **VS-78 — Per-source preparation and replacement (`S-137`, bounded `V-029/V-057`).**
  Authored class opt-in supplies independent lists, class-level limits, abilities
  and spent replacement windows. Both full-save DTO paths validate receipts;
  distinct-process recovery does not reopen windows or refill exact item charges.

<a id="vs-79"></a>

- [x] **VS-79 — Combined ordinary versus Pact slots (`S-138`, bounded `V-029`).**
  Full/half-up contributions combine independently of Pact/preparation. Actual
  casts and Shield/Counterspell reactions pay the selected pool without fallback.

<a id="vs-80"></a>

- [x] **VS-80 — Fixed-level source spell uses (`S-139`, bounded `V-029`).**
  Existing Arcanum permissions retain fixed level/use and Long Rest recovery,
  separately from payable slot pools.

<a id="vs-81"></a>

- [x] **VS-81 — Source-specific ritual controls (`S-136`, bounded `V-028`).**
  Actual exploration controls select exact class/book/feature/item sources,
  components and normal-plus-ten-minute time. Ritual-only access never authorizes
  normal combat casting; post-delay interruption refuses completion.

<a id="vs-82"></a>

- [x] **VS-82 — Exact slot/pool exchange selectors (`S-052`, bounded `V-039/V-031`).**
  Ordinary/Pact or numeric-pool payments select exact sources and authored fixed
  quantities. Affordability and full numeric destination fit precede mutation.

<a id="vs-83"></a>

- [x] **VS-83 — Captured-dice/inventory and party exchange (`S-053`, bounded `V-039`).**
  Captured dice or exact eligible backpack copies pay numeric self/active-party
  destinations atomically. Cancellation, stale copies, full destinations and
  same-pool party aliases refuse intact; spent/unspent copy identities and both
  actors' quantities survive fresh-process recovery.

Batches 021–023 independent acceptance
owns VS-76–83 finish lines, source hashes, 2,837/0 affected logic, 21/20/41
actual-control assertions and retained/new distinct-process recovery evidence.
No broad V-series parent or catalog completion is implied.

<a id="vs-84"></a>

- [x] **VS-84 — Recipient Temporary HP replacement (`S-078`, bounded `V-052/V-009`).**
  Actual Keep/Replace controls use current HP, including smaller incoming grants.
  Keep/Cancel preserve the exact supplier, remaining HP and deadline without cost;
  stale HP/source/pool/clock/turn/generation answers refuse before payment.

<a id="vs-85"></a>

- [x] **VS-85 — Cross-actor linked Temporary HP (`S-079`, bounded `V-052/V-054/V-057`).**
  Exact supplier/source/recipient/serial and fixed AC/save benefits follow the
  surviving captured grant. Partial absorption retains it; depletion, replacement,
  exact source removal and expiry end it. Both save DTO paths validate before
  live replacement; distinct-process recovery retains partial HP and deadlines.

<a id="vs-86"></a>

- [x] **VS-86 — Chosen aura and timed entry benefits (`S-081`, bounded `V-053`).**
  Character combat recipients choose one exact source per nonstacking group.
  Membership protection ends outside range or on combat exit; fixed campaign-time
  once-per-source receipts retain their original deadline after exit/reentry/reload.
  Expired receipts prevent reacquisition. Owner equals bearer; broader hosts and
  entry reset policies remain open.

<a id="vs-87"></a>

- [x] **VS-87 — Interruption/failure reserve and refund (`S-142`, bounded `V-031`).**
  Upfront payment reservation captures slot, free-cast, item charge, or pool point
  payments upon invocation. Interruption and failure evaluate declared commit or refund
  policies, restoring spent resources on refund. Spells resolving with empty effect
  payloads commit payment by default unless explicit refund is authored.
  Batch 029 review.

<a id="vs-88"></a>

- [x] **VS-88 — Whole pending cast cancellation (`S-115`, bounded `V-019`).**
  Predicate filtering matches qualifying level, school, source, and spell ID allowlists;
  non-matching casts are preserved. Evaluates reaction contest (save, check, or none);
  successful cancellation marks the target cast as interrupted, settles payment per target
  interruption policy, and aborts further resolution without affecting bystanders.
  Batch 029 review.

<a id="vs-89"></a>

- [x] **VS-89 — Stopping-spell cost policy (`S-143`, bounded `V-031`).**
  Evaluates stopping outcome against declared on_success and on_failure branches to
  commit or refund the stopping caster's slot, reaction, or free cast, and dispose
  single-use item copies. A failed stop refunds or commits the stopping resource as
  authored and never repays or alters the original target spell.
  Batch 029 review.

<a id="vs-90"></a>

- [x] **VS-90 — One recipient's incoming effect negation (`S-116`, bounded `V-019`).**
  Evaluates negation rules on recipient features, equipped items, or runtime decisions.
  Excludes qualifying recipient from cast and stepped execution (`skipped: true, negated: true`)
  without damage or condition effects. Other targets in multi-target or area spells take full
  normal effect; reflection and retargeting remain distinct operations.
  Batch 029 review.

<a id="vs-91"></a>

- [x] **VS-91 — Budgeted slot/pool recovery (`S-054`).**
  Real rest controls retain exact sources, formula budgets, exclusions and capacity through cancellation/refusal.
  Independent evidence.

<a id="vs-92"></a>

- [x] **VS-92 — Outcome-selected recovery (`S-055`).**
  Actual settled spell result and paid ordinary slot select only the eligible lower or lowest recovery.
  Independent evidence.

<a id="vs-93"></a>

- [x] **VS-93 — Dawn/dusk/cooldown recovery (`S-063`).**
  Campaign boundaries settle exact-source occurrences once, including missed days and fresh-process recovery.
  Independent evidence.

<a id="vs-94"></a>

- [x] **VS-94 — Scheduled repeat saves (`S-068`).**
  Represented target-turn and elapsed schedules retain recipient/source/purpose and resolve due attempts once; expiry wins equal deadlines.
  Independent evidence.

<a id="vs-95"></a>

- [x] **VS-95 — Counted saves and staged conditions (`S-069`).**
  Owned success/margin history advances linked stages and survives recovery; malformed missing history refuses before session replacement.
  Independent evidence.

<a id="vs-96"></a>

- [x] **VS-96 — Repeat-save DC history (`S-090`).**
  Declared failed-attempt DC increases and success reset retain exact source/recipient history. Broader cumulative-risk hosts remain open.
  Independent evidence.

<a id="vs-97"></a>

- [x] **VS-97 — Attack/Flurry unit substitution (`S-146`).**
  Actual spell/item/self-heal controls replace one/two remaining units without another parent action payment; spell costs and exact copies remain independent.
  Independent evidence.

<a id="vs-98"></a>

- [x] **VS-98 — Child actions inside a paid parent (`S-148`).**
  Declared single strikes, shared Action casts and ordinary movement use local action waivers with original parent invocation/source/classification. Reaction parents use the active actor only.
  Independent evidence.

<a id="vs-99"></a>

- [x] **VS-99 — Child choice and interrupted continuation (`S-149`).**
  Real chooser/target/reaction controls settle children once, retain siblings and paid parent, apply explicit skip/stop cancellation, and refuse stale old-popup callbacks.
  Independent evidence.

<a id="vs-100"></a>

- [x] **VS-100 — Represented physical eligibility (`S-032`).**
  Actual actor/object/copy facts preserve unknowns; required mass/material/status
  refuses before payment. Loaded object-target controls verify refusal/success.
<a id="vs-101"></a>

- [x] **VS-101 — Plane and available-space queries (`S-033`).**
  Read-only single-cell placement uses actual plane, occupants, objects and
  vertical clearance. Actual spatial-cast controls verify plane/clearance costs.
<a id="vs-102"></a>

- [x] **VS-102 — Combat speed/mode/surface costs (`S-179`).**
  Character movement controls retain distance through mode/Dash/prone changes,
  apply represented terrain/water costs and spend nothing on initial refusals.

Batches 029/030 review and repairs
retains VS-87–90 and accepts VS-100–102 on the documented combat host. Final
proof: 3005/0 classes/spells, 37/0 Batch 029, 36/0 Batch 030 and 34/0 Batch 028
scenario assertions, bootstrap/244-script parse/boot, exit 0. The original 13
Batch 029 checks were helper calls, not button workflows. New actual input
controls and remaining host limits are identified separately in the review.

Batch 027 independent review
accepts VS-84/85/86 separately after repairing stale membership on combat exit.
Final proof: 23/0 actual controls, 3/0 Batch 020 movement controls, 235-script
parse/boot; unchanged 1628/0 logic and distinct-process recovery with 24 malformed
full-save refusals are retained. Batches 024–026 are accepted on their verified hosts.

<a id="vs-103"></a>
<a id="vs-104"></a>
<a id="vs-105"></a>
<a id="vs-106"></a>

Independent Batch 025 completion review
accepts S-123/S-124/S-125 as VS-103/104/105 and dependent S-059 as VS-106.
Bounded checks cover critical base-die cost separation, authored heal reroll
selection/eligibility/keep/payment receipts, critical multiplier exclusion and
actual Attack payment replacement. These do not complete broad V-023 or V-042.

<a id="vs-107"></a>

- [x] **VS-107 — Linked split settlement (`S-111`, bounded `V-017`).**
  Declared post-reduction rounding conserves one occurrence across the fixed
  target/caster pair; each recipient settles its own defenses and concentration.
<a id="vs-108"></a>

- [x] **VS-108 — Linked redirection (`S-112`, bounded `V-017`).**
  Full/partial transfer, exact-source removal and stale/declined fallback preserve
  original attacks, riders, costs and ordered continuation once.
<a id="vs-109"></a>

- [x] **VS-109 — Incoming replacement/healing (`S-113`, bounded `V-018`).**
  Explicit incoming/resolved stages distinguish immunity, replacement, Ward,
  Temporary HP, HP loss and actual capped healing.
<a id="vs-110"></a>

- [x] **VS-110 — Settled countereffects (`S-114`, bounded `V-018`).**
  Captured measures drive derived damage/healing with exact actor/source/root
  and depth limits, independent siblings and later roots, and recipient aftermath.

Independent 031/032 acceptance records the two acceptance repairs,
production controls, recovery and both full-save refusal paths. Hosts are incoming
monster weapons and player flat/ordered shared spells; other controllers and
catalog conversion remain unverified. V-017/V-018 remain partial.

<a id="vs-111"></a>

- [x] **VS-111 — Authored zero-HP eligibility (`S-117`, bounded `V-020`).**
  Shared Character/Dictionary replacement precedes defeat, with authored damage,
  critical and represented massive-death exclusions, condition/source eligibility
  and clamped HP formulas. Temporary HP and native precedence remain distinct.
<a id="vs-112"></a>

- [x] **VS-112 — Owned zero-HP save attempts (`S-118`, bounded `V-020`, `V-088`).**
  Exact actor/source DC, attempted/accepted/result increments and numeric-pool
  payment settle once. Completed rests reset detached histories; receipt/reset
  generations and lifetime totals validate on both full-save DTO paths and recover.

Owner-authorized [Batch 033 acceptance](https://github.com/brandonbrown215bb-boop/DND-Sandbox-Engine/blob/d823423d979f7c566d7511801bd560f5dafb95ee/docs/reviews/batch-033-acceptance.md) follows independent
review and repair re-review of primary poison-rider authorization and saved count
consistency. Verified hosts are primary incoming monster weapons (including poison
riders), player flat/ordered spells and automatic typed Dictionary rules. Optional
linked/counter pickers, other controllers, general instant death/destruction,
forms, revival and catalog conversion remain open. V-020/V-088 remain partial.

Batch D retains VS-36 after repairing exact participant identity in allegiance
queries, and accepts VS-37/38 after distance/sense repairs and independent
production controls. V-002 and V-003 remain partial.

Combined VS-18–20 review closed five stage/snapshot defects: spent Inspiration
is retained in the paused total, ordered save choices reach the chooser, a
following deferred damage choice retains the original continuation, flat
failure effects wait for the final save, and resume keeps the captured DC.
The development checks above cover Inspiration/changed-DC/deferred-damage
regressions; VS-20's clean production scenario covers real ordered/flat controls
and once-only payment/effects. Transient choices add no checkpoint permission.

Combined review verified the focused corrections: duplicate same-kind grant
operations refuse at content loading; tagged timed/cooldown state requires its
owned saved pool and deadline; exact-source removal clears only its own cooldown.
The extended full-save probe above refused orphaned sources/missing deadlines
before session replacement. Focused class evidence: 779/0.

Combined VS-15–17 review also closed deterministic constant-expression lookup
rejection and schema omissions for lookup/sum forms. Nested cast-only actor
formulas now fail safely without a cast context. Focused spells: 932/0 and
schema inventory.
The schema check covers syntax and targeted fragments/fixtures; a full JSON
Schema validator is unavailable. Production behavior is proved by Godot.

## Progression/Acquisition slices (audit 2026-10-26)

Added by the [Progression/Acquisition audit](../reviews/progression-acquisition-audit.md)
(base `ede0a3c`, registry sha256 `70a83cc7…845e`). These rows were added as Planned; current acceptance is shown below. Phase: all eight rows are **P1 — Facts, results and grants** (they
acquire, gate and grant creation/progression facts, alongside S-045–S-050); the
phase, count and crosswalk tables above include them. S-242–S-245 come from the
audit's [SRD design calls](../reviews/progression-acquisition-audit.md#srd-design-calls-follow-up-2026-10-26)
(formerly PROPOSED-chargen-1…4; IDs follow S-240/S-241 from the SRC-01 batch 2
audit, so they are not monotonic with merge order). Feature effects belong to the Feature Auditor's rows. These rows cover
only how features are chosen, gated, granted and saved.

| Slice | Status | Parents | Scope | Depends on |
|---|---|---|---|---|
| S-231 — Background acquisition at creation | Partial CXM-04 2026-11-09 ([boundary](#background-acquisition-at-creation)) | V-025, V-026, V-027, STA-01 | Background content type and creation step. The step grants the ability increase (+2/+1 or +1/+1/+1 from the 3 listed, cap 20), the Origin feat, 2 skills, a fixed tool or a category choice, and equipment A or GP, with receipts and saved validation (SRD p.83). | S-047, S-049, S-050 |
| S-232 — Species and language creation choices | Planned | V-025, V-027 | Lineage, ancestry and legacy choice; spellcasting ability chosen at selection; size choice; species skill choice; Human Versatile Origin feat; Common + 2 languages (SRD p.20, pp.84–86). Character-level 3/5 grants reuse S-048 and S-139. | S-045, S-048, S-139 |
| S-233 — Feat prerequisite kinds and repeat rules | Verified ([boundary](#five-quick-wins)) | V-025 | Class-level and named-feature prerequisites (Fighting Style, Spellcasting), the repeatable flag, and distinct-parameter repeats such as the Magic Initiate list (SRD pp.87–88). | S-049, S-050 |
| S-234 — Multiclass entry prerequisites | Planned | V-025, V-026 | 13+ in the primary ability of the new class and every current class (all-of / any-of), checked before a class is offered, with the exact failing score reported (SRD p.24). G3 evidence (`CrownMulticlassEntryChecks`, neutral loaded fixtures): offer list, actual confirm, Class Progression panel, all/any, 12/13, permanent vs projected, stale confirm without cost, acquired class after a score drop, malformed declarations, checkpoint history. Not accepted: unreachable in production until a real class opts into `permanent_progression`. | S-047 |
| S-242 — Creation ability-generation methods | Verified ([boundary](#five-quick-wins)) | V-025, V-057 | Offer Standard Array (15, 14, 13, 12, 10, 8) and Random Generation (4d6 drop lowest ×6, seeded, result recorded and saved) beside the existing 27-point Point Cost; a campaign setting may restrict the offered methods (ADR-0023 residue) (SRD p.21). Formerly PROPOSED-chargen-1. | S-045 |
| S-243 — XP award and threshold advancement | Planned | V-026, V-057 | Award XP and raise level eligibility at Character Advancement table thresholds (0–355,000) by total character level, feeding the existing level-up and `pending_levels` routes (S-048/VS-69); no milestone rule in SRD 5.2.1 (SRD p.23, p.25). Formerly PROPOSED-chargen-2. | S-048 |
| S-244 — Higher-level character creation | Planned | V-025, V-026 | Repeat the level-up steps through the target level (subclass, HP, background, ASI/feat choices), set minimum XP for that level, and apply the tier money/magic-item rarity grant from Starting Equipment at Higher Levels; start level and actual equipment are campaign settings (ADR-0023 residue) (SRD p.19, p.24). Formerly PROPOSED-chargen-3. | S-243, S-045, S-048, S-231 |
| S-245 — Post-level-20 bonus feats (campaign-enabled) | Planned | V-025 | When the campaign enables it, grant one feat per 30,000 XP above 355,000, any feat the level 20 character qualifies for, Epic Boons included; enabling is the GM's call (ADR-0023 residue) (SRD p.24). Formerly PROPOSED-chargen-4. | S-243, S-233 |

<a id="wave-2-audit-slices"></a>

## Wave 2 audit slices (integration 2026-10-26)

The wave 2 integration (`audit/wave-2`, stacked on `audit/wave-1`) added these rows. The sources were the spell audit `audit/spells` 74aa034, the core rules batch 2 `audit/core-rules-2` ca99859, the item audit `audit/items` 4221f89, and the Monk and Rogue reviews only from `audit/features` 23ac806. These rows were added as Planned; current acceptance is shown below. The phase, count and crosswalk tables above include them. No new V-IDs were needed. IDs run in order: stable sources first (core, then items), spells last. A row's phase is shown in its title.

**Folds (no new ID):**
- core-1..5 → S-235–S-239. These were already published from `audit/core-rules` c20c4d7. That branch itself is not merged.
- Cover → **S-238**. This merges core-4, spells-1 and the item finding B4-0 row 7 (Wand of the War Mage ignores Half Cover). Its finish line now includes a source that ignores Half cover only, or Half and Three-Quarters cover; Total cover is never ignored.
- items-18 → **S-239**. This is the item-granted fixed jump (Boots of Striding and Springing).
- items-6, items-10 and items-14 → **S-254**. These are one item-casting host.
- features-1 → **S-241** and features-2 → **S-240**, both from the provisional labels in `audit/features`.
- spells-9 is narrowed to area kind and overlap detection (S-274). Its dispel/ending half is absorbed by spells-11 (S-276).
- core-7 (save hosts) and core-8 (check hosts) stay separate because they modify different hosts.

**Items-21 overlap check:** S-196 and S-197 cover exact contents and compartment mass/volume, and V-076 covers container quantities. No existing row owns STR/size carry, drag, lift or push limits. The checklist's carrying-capacity row recorded "capacity enforcement unreviewed", so S-266 is new. It does not overlap S-236's grappled drag cost.

**Container correction (items 4221f89):** ContainerRules enforces `max_volume` when a compartment declares it (container_rules.gd:87). Earlier "volume not enforced" notes only mean that no loaded SRD container declares a volume limit.

**Coverage by domain (reviewed vs unreviewed):**

| Domain | Reviewed | Unreviewed / partial |
|---|---|---|
| Spells ([audit](../audits/spells.md)) | All 362 unique loaded spell IDs: 339 decomposed against SRD 5.2.1 and 23 out-of-milestone IDs identified only. Decisions D-01..D-80 recorded. | None at ID level. Runtime cast behaviour beyond the cited probes is not proven. |
| Core rules batch 2 ([audit](../audits/core-rules-2.md)) | All of `ai_controller.gd`, the `ai_command.gd` movement gates, monster turn start and AI loop, the monster attack preamble, `FighterRules.monster_speed`, and every production d20 save/check/death-save call site. | Forced-movement commands, `_choose_offensive_spell` beyond A8, `CombatPerception` internals, the combat_action 1283 reroll, shared_step_executor spell-step saves, surprise and initiative modes, and test/harness files. The Windows runner was unreachable. |
| Items ([audit](../audits/items.md)) | Clause level: ordinary weapons and armor, general magic-item rules, SRD gear and tools (plus Iron Spikes, Chest and Block and Tackle), ammunition/mount/vehicle tables, all 94 loaded SRD magic records (including the 49 shells), and all 192 missing SRD magic items. | The 67 non-SRD items; selling, lifestyle and trade goods; sentient items and artifacts. Partial: the Hat of Many Spells, Quarterstaff of the Acrobat, Shield of the Cavalier and Staff of the Magi tails; Cube of Force; Dancing Sword; Pearl of Power; Demon Armor scope; and the load-order winner for D-4. Data defects D-1..D-8 are reported only and not changed. |
| Class features ([Monk](../mechanics/monk-2024.md), [Rogue](../mechanics/rogue-2024.md), [SRC-01 batch 2](#src-01-batch-2)) | Barbarian, Fighter/Champion, Monk/Warrior of the Open Hand and Rogue/Thief, at clause level. | The other 8 classes, most subclasses, and all 17 feats. |

**PR #61/#66/#70 and #67–69 review boundary (2026-10-26):** the audit
inventories and new planned requirements are accepted as planning work; they
add no verified slices. The Stunned correction explicitly preserves movement
for generic Stunned/Incapacitated in S-246. Spell and item data corrections
retain their per-defect partial/blocked status in the [spell audit](../audits/spells.md)
and [item audit](../audits/items.md). In particular, Potion of Poison adds 4d6
upfront damage but retains its existing 10-turn condition approximation: correct
Poisoned consequences, the save gate and an elapsed one-hour lifetime remain
open under S-235/S-257. Class-list corrections retain #69's disclosed refusal
of legacy saves holding removed class spell choices; no migration or
grandfathering is supplied. These bounded deliveries do not certify the
catalog or complete the newly planned rows.

**Follow-ups (not in this integration):** the monster audit uses S-230, S-231 and V-100, which collide with published IDs. It needs renumbering before it can merge. Duplicate S-024/S-025 rows predate this wave.

| Slice | Status | Parents | Finish line | After |
|---|---|---|---|---|
| S-246 — Monster AI and turn consumers of SRD conditions (P4) | Accepted 2026-10-29 ([verified boundary](#srd-condition-and-roll-host-spine)) | V-100 | Monster AI, AICommand, FighterRules.monster_speed and monster turn gates read the S-235 condition table: Incapacitated/Petrified/Unconscious skip actions, every Speed-0 condition stops movement, generic Stunned/Incapacitated alone preserve movement while refusing actions/Bonus Actions/Reactions, Prone stand-up obeys Speed 0, Frightened can't approach its source, Charmed can't target its charmer, and unknown Hidden targets require discovery while known Invisible locations remain legal ordinary attack targets. Source: [core-6](../audits/core-rules-2.md). | S-235 |
| S-247 — Non-spell save hosts apply condition modes (P3) | Crown portion complete; partial only for level-17 Quivering Palm ([boundary](#srd-condition-and-roll-host-spine)); unaccepted | V-100, V-013, V-012 | BarbarianRules.roll_monster_save_result, Character.make_saving_throw_result and the monk raw d20 saves (Topple, Push, Quivering Palm) route through one save host that auto-fails STR/DEX for Paralyzed/Stunned/Unconscious/Petrified and gives Restrained DEX Disadvantage, with roll tokens and Bless/Bane intact. Source: [core-7](../audits/core-rules-2.md). | S-235 |
| S-248 — Non-EventResolver check hosts apply proficiency and condition modes (P3) | Accepted 2026-10-29 ([verified boundary](#srd-condition-and-roll-host-spine)) | V-100, V-012, V-003 | EventResolver.resolve_skill_check, a new monster-check helper, both Cunning Action Hide branches, overworld ambush Stealth, monster zone escape and monster tether escape/rescue apply proficiency consistently and Poisoned/Frightened/Exhaustion check modes. Source: [core-8](../audits/core-rules-2.md). | S-235, S-237 |
| S-249 — Ammunition consumption and recovery (P8) | Verified CXM-01 2026-11-08 ([boundary](#exact-ammunition-spending-and-recovery)) | V-076 | A Longbow attack with 0 arrows is refused; two attacks from 3 leave 1; one minute after combat recovers floor(half) spent; the count survives save/load. Source: [items-1](../audits/items.md). | S-049/S-196/S-064 reuse; no S-197 gate |
| S-250 — Weapon range bands and the Heavy predicate (P3) | Verified ([boundary](#five-quick-wins)) | V-012, V-005 | Long-range attacks roll with Disadvantage and beyond-long are refused; Heavy weapons give Disadvantage below STR 13 (melee) or DEX 13 (ranged); thrown weapons keep the wielder's ability. Source: [items-2](../audits/items.md). | S-091 |
| S-251 — Worn-armor predicates (P1) | Bounded, [CXM-07](#worn-penalties-and-legal-base-ac) | V-005, V-012 | Armor STR requirement Speed −10, Stealth Disadvantage and untrained-armor STR/DEX D20 Disadvantage plus casting refusal apply while worn and clear when removed. Source: [items-3](../audits/items.md). | S-028, S-091 |
| S-252 — Don/Doff timing (P2) | Verified ([boundary](#five-quick-wins)) | V-045 | Equipping or removing armor outside combat advances campaign time by the table value; Medium/Heavy cannot be donned in combat; a Shield costs the Utilize action; the result reports time spent. Source: [items-4](../audits/items.md). | S-064 |
| S-253 — Attunement prerequisites (P8) | Planned | V-079 | Class-qualified attunement refuses an ineligible creature with the reason, accepts an eligible one, and leaves unqualified items unchanged. Source: [items-5](../audits/items.md). | S-202 |
| S-254 — Item-sourced spell casting with item overrides (P5) | Planned | V-028, V-024, V-030 | One item-casting host replaces the wand_of_magic_missiles ID branch: Spell Scrolls (list check, DC 10 + level read check, consumed), potion-delivered spell effects with source overrides (no Concentration, fixed DC, rolled-once duration, not a cast), and charge-spending wands/staffs/worn items with fixed DC/level, limited options and self-only targets. Source: [items-6 + items-10 + items-14](../audits/items.md). | S-134, S-126, S-139, S-006, S-060 |
| S-255 — Magic templates over a base item (P8) | Planned | V-079 | A template (+1 Weapon, Mithral Armor) over a base item reports the merged damage, properties, mastery and bonuses or removed penalties, and survives save/load. Source: [items-7](../audits/items.md). | S-250 |
| S-256 — Thrown-object attack replacement (P5) | Planned | V-033 | One Attack-action swing can be replaced by throwing an item (Acid, Holy Water, Alchemist's Fire) at range with a DEX save vs DC 8 + Dex + PB; the item is consumed and remaining swings stay available. Source: [items-8](../audits/items.md). | S-146, S-126, S-076 |
| S-257 — Timed self-modifiers from consumables (P2) | Planned | V-009, V-045 | Potions set scores, grant typed Resistance or save Advantage for exactly their duration then revert; a higher existing score is unchanged. Source: [items-9](../audits/items.md). | S-039, S-015, S-064, S-181 |
| S-258 — Item-deployed hazard areas (P7) | Partial ([Step 28](#step-28-recoverable-hazards-and-breathing)) | V-071 | Caltrops/Ball Bearings deploy with Utilize into a placed area whose first entry per creature per turn triggers the save and consequence once; the area can be recovered. Source: [items-11](../audits/items.md). | S-184, S-122 |
| S-259 — Passive equipped-item modifiers beyond AC and walking speed (P1) | Planned | V-027, V-009 | Equipped/attuned items grant read-at-use modifiers (saves, checks, senses, speeds, resistances) from data instead of item-ID branches (removes the Ring of Protection branch). Source: [items-12](../audits/items.md). | S-049, S-203 |
| S-260 — Periodic elapsed-time effects from a worn item (P2) | Planned | V-045, V-027 | A worn item's interval effect (e.g. heal 1d6 every 10 minutes) fires on accumulated campaign time while worn and stops when removed. Source: [items-13](../audits/items.md). | S-064, S-049 |
| S-261 — Weapon-copy hit and crit riders (P4) | Planned | V-024, V-008 | Weapon copies add creature-type, natural-20, charge-spend and bonus-reallocation riders (Dragon Slayer, Vicious, Defender, Flame Tongue) only when their predicate holds. Source: [items-15](../audits/items.md). | S-255, S-126, S-127 |
| S-262 — Study items with permanent score increases (P9) | Planned | V-077, V-026 | Completing the study activity raises the score and its cap (to 30) permanently; interrupted study grants nothing; the item then goes inert for the declared period. Source: [items-16](../audits/items.md). | S-198, S-199, S-039 |
| S-263 — Item reactions on the wielder's own save, attack-target swaps and absorption (P3) | Planned | V-013 | A failed DEX save offers the item's Reaction + charge to succeed; no Reaction or wrong ability offers nothing. Extension (4221f89): attack-target swap reactions (Arrow-Catching Shield; Shield of Missile Attraction curse), Dwarven Plate forced-movement reduction and Staff of the Magi absorption are additional affects. Source: [items-17](../audits/items.md). | S-092, S-006 |
| S-264 — Multi-day and long cooldowns on item powers (P2) | Planned | V-041, V-045 | An item power with `uses_per: days` is refused until its day count elapses from the use time on that copy (Figurine of Wondrous Power, Horn of Valhalla, Oathbow, Manuals/Tomes); separate copies keep separate clocks; save/load keeps the refusal. Source: [items-19](../audits/items.md). | S-064, S-014 |
| S-265 — Dice-expression charge recovery and recharge branches (P2) | Planned | V-044 | Charge recovery accepts a dice expression (Staff of Power 2d8+4 gives the 6–20 distribution over seeded dawns) and the last-charge roll can branch to a regain outcome (20 regains 1d8+2) instead of degrading. Source: [items-20](../audits/items.md). | S-006, S-063 |
| S-266 — Carrying capacity, drag/lift/push and lift multipliers (P8) | Bounded, [CXM-08](#carrying-capacity-and-room-load-handling) | V-076, V-005 | STR- and size-derived carry and drag/lift/push limits. Speed is at most 5 ft above the carry limit. An exact tool can multiply the lift limit. Source: [items-21](../audits/items.md). | S-196, S-049 |
| S-267 — Result-triggered retarget chain (leap) (P5) | Planned | V-032 | A matching captured damage face offers a new legal target within range of the previous one with a fresh attack and damage roll, capped by slot level, no repeat creatures, refusal spends nothing. Source: [spells-2](../audits/spells.md). | S-127 |
| S-268 — Surface state change with trapped occupants (P7) | Planned | V-069, V-064 | A water terrain cell becomes ice for a timed duration; swimmers at its surface gain a source-owned Restrained that an Athletics check ends; expiry restores water; both states survive reload. Source: [spells-3](../audits/spells.md). | S-179, S-168, S-087 |
| S-269 — Compelled movement directive (P7) | Planned | V-069, V-059 | A source compels movement away/toward/in a direction by the safest route (Fear, Antipathy/Sympathy, Compulsion, Confusion, Command Approach/Flee), using S-241 granted-movement mechanics and stopping where no legal move remains. Source: [spells-4](../audits/spells.md). | S-241, S-179, S-183 |
| S-270 — Guarded condition removal (P4) | Planned | V-019 | A source-owned condition guards its removal with a declared save; any removal attempt triggers it and failure leaves the condition while the remover's cost is still spent. Source: [spells-5](../audits/spells.md). | S-074, S-116 |
| S-271 — Accumulating payload released at source end (P2) | Planned | V-056, V-038 | A damage pool grows each caster turn end and detonates once at its current location for every end reason (Concentration, expiry, failed touch save, impact). Source: [spells-6](../audits/spells.md). | S-031 |
| S-272 — Damage-dealt budget that ends the source (P4) | Verified ([boundary](#five-quick-wins)) | V-004, V-049 | Final damage dealt adds to a budget; the source ends once the cap is reached (last hit not trimmed); halved/resisted damage counts as dealt; the budget survives save/load. Source: [spells-7](../audits/spells.md). | S-031 |
| S-273 — Damageable barrier segments with breach residue (P7) | Planned | V-071, V-096 | Wall sections or ordered layers are addressable objects with AC/HP/damage modifiers or declared destruction triggers; damage never spills between sections; a destroyed section stops blocking and spawns its declared residue. Source: [spells-8](../audits/spells.md). | S-184 |
| S-274 — Light/Darkness area kind and overlap detection (P7) | Planned | V-073 | Each light/Darkness area records its kind and source spell level; creating one finds overlapping opposite-kind areas and hands any at or below the threshold to the S-276 ending path. Source: [spells-9 (narrowed)](../audits/spells.md). | S-276, S-190 |
| S-275 — Staged weather state (P9) | Planned | V-045, V-057 | Outdoor regions carry current and forecast precipitation/temperature/wind stages; a source changes one stage after its rolled delay, is refused indoors, and returns gradually when it ends. Source: [spells-10](../audits/spells.md). | S-064 |
| S-276 — Level-gated spell ending and spell-level thresholds (P5) | Planned | V-019 | Every ongoing spell effect records its cast level; a dispel request ends effects at or below the slot-scaled threshold and rolls DC 10 + level for higher ones; effects can declare level exemptions (Globe, Imprisonment, Forcecage) and the spells-9 overlap ending routes here. Source: [spells-11](../audits/spells.md). | S-116 |

<a id="five-quick-wins"></a>

## Five independent quick wins — S-250/S-242/S-233/S-252/S-272

Verified 2026-10-28 through the production loader, rules, controls and allowed
checkpoints. `QuickWinsChecks` runs in the classes group; `quick_wins_flow` and
its automatic fresh-process `quick_wins_reload` cover the live paths. The
supported Windows run `run_tests.ps1 -Suite all -Scenario quick_wins_flow`
passes full logic and both scenarios. One focused independent review found
and checked repairs to target-range wiring, budget retention, payload merging,
ordered occurrence termination and independent counter-damage accounting.

| Slice | Verified boundary |
|---|---|
| S-250 | Authored normal/long bands drive player and AI targeting and execution rechecks. Normal range and Heavy's STR/DEX 13 thresholds are inclusive; long range adds Disadvantage and beyond maximum refuses before payment. Thrown weapons preserve STR/finesse ability selection. |
| S-242 | Actual creation controls offer Point Buy, Standard Array and seeded 4d6-drop-lowest; assignments, campaign restrictions, Back/Random and seat reset retain valid state. Standard Array assignments and a seeded random receipt recover without rerolling from both full-party and player-only checkpoints. Restrictions also check party-only generation receipts. Legacy saves may omit the receipt. |
| S-233 | Class-level and named-feature requirements gate the feat chooser and saved choices. Named ownership is rebuilt from real sources. Origin and improvement controls retain distinct parameters, reject repeating the same parameter, and recover through both checkpoint forms. |
| S-252 | Actual room Equip/Unequip advances campaign time and reports it; armor replacement includes doff plus don. Combat refuses Medium/Heavy donning. The Shield equipment button spends one Action, and repeated clicks cannot reuse it. Completed equipment/time survives reload. Multi-turn combat armor donning is not added. |
| S-272 | Shared spell sources retain exact saved damage counters even without another payload. Saves, resistance, immunity, linked damage and counter-damage use settled amounts; all packets of the final occurrence resolve before source ending, and later ordered occurrences stop. Payloads preserve the counter. Both checkpoints recover 50/60 and end after an untrimmed 20-damage hit at 70; malformed or stripped budgets refuse. |

These are engine completions, not catalog conversions. Magic Initiate's spell
acquisition and Guardian of Faith's spatial trigger remain separate. The
[creation-matrix repair](#pr20-24-validation) changes no slice acceptance or
repeatable-feat restrictions on mode/upgrade payloads. Authoring syntax
lives in [attack profiles](../mechanics/attack-profiles.md),
[progression choices](../mechanics/progression-choices.md),
[equipment timing](../mechanics/equipment-timing.md) and
[shared spells](../mechanics/shared-spells.md#damage-history-s-031).


## Observer senses and concealment

- [x] **VS-153 — Observer-specific senses/light/obstruction (`S-190`, bounded,
  2026-10-28).** `CombatPerception` reuses the existing hex LOS raster and
  ambient/carried-light owners, adding per-source intervening fog/Darkness.
  Same-target observers differ by their actual Darkvision, Blindsight,
  Truesight, Blinded state, range and darkness exception. Loaded passive sense
  declarations and selected native Devil's Sight work without definition-ID
  branches; owner-only and exact-area exceptions never bypass an unrelated
  overlapping source. Live source removal restores obstruction, including
  renamed represented area records, without erasing unrelated native grants.
  Weapon/shared-spell/projectile rolls, monster projections, AI spell choice
  and command validation share those facts. Named sensory requirements read
  the recipient and actual caster participant/live monster source rather than
  an effect origin. Wall LOS also blocks portable illumination.
- [x] **VS-154 — Observer-relative concealment and invisible targets (`S-191`,
  bounded, 2026-10-28).** Known Invisible locations permit ordinary attacks and
  non-sight creature spells with the actual unseen roll modes; unknown Hidden
  occupied hexes refuse selection and stale commands. Sight-required spells
  and Opportunity Attacks still require actual sight. Blindsight supplies sight;
  Tremorsense only supplies location on the same represented contact surface,
  within range, with airborne targets/observers excluded. Discovery receipts
  belong to one observer, survive loss of sight as location knowledge, and
  invalidate on a new Hide or production movement (including away and back).
  Target highlighting/clicks, active-player token disclosure and the board's
  retained observer during monster turns respect that separation. Weapon,
  shared-spell and projectile attacks reveal Hidden attackers after capturing
  their roll; later rays re-evaluate sight. Legal area points remain legal over
  concealed occupants, which still receive the area effect.

**Checks:** supported Windows runner bootstrap/parse/boot, full logic (6,619
assertions, zero failures) and `perception_flow`/`portable_light_source_combat_flow`.
The new flow uses actual Attack controls, permissioned neutral/renamed shared
spells, a sight-required area, native Darkness/True Strike and Opportunity Attack
movement. Native `monk_action_flow`, `darkness_spell_flow`, `fog_cloud_spell_flow`,
`see_invisibility_spell_flow`, `true_seeing_spell_flow` and
`batch_087_choice_routes_flow` also pass. `PerceptionChecks` adds differing
observers, range/obstruction, exact/overlapping sources, special-sense source
loss, live monster sensory requirements and AI selection/stale-intent checks.
One focused independent source review supplied reproducible caller defects;
those were repaired. Its final follow-up became unavailable at its tool usage
limit; final execution checks were performed by the implementer.

**Exact limits:** this is combat's represented five-foot hex world, not general
hearing, three-dimensional sensing or universal fog-of-war metadata privacy.
Ordinary non-Hidden roster occupants retain the existing known-location
convention. Discovery is encounter-local, not checkpoint/save state. Tremorsense
uses authored tile `contact_surface_id` (default ground) and live altitude;
unrepresented wall/ceiling/liquid contacts are not inferred. Darkness exceptions
are the documented passive/selected Character declarations; arbitrary new
conditional-concealment content and catalog conversion are not certified.
Native direct calls without a spatial host retain bounded endpoint/sense
behavior. General Hide/Search and guessed-square controls, cover, remote-sensor
controls/origin work, illusion investigation and light/Darkness cancellation
thresholds remain separate slices. Existing native consumers remain in place.

A comparison run of the older `ranger_natures_veil_blindsight` and
`s029_save_context_flow` scenarios matched the same two and thirty failed
assertions respectively on an isolated reconstruction of the starting workspace.
They are excluded from this acceptance; no green result is claimed for either
scenario. Syntax and host
contracts live in [perception](../mechanics/perception.md).

<a id="spatial-trigger-scopes"></a>
## Declared spatial trigger scopes — S-184

Data-defined source/policy/actor limits now distinguish entry, crossing in either
direction, first movement within a radius, turn start/end, and an area newly
covering a stationary actor. Policies explicitly share or separate their events,
and reset per event, any initiative turn, affected actor turn, source-owner turn
or exact-source lifetime. Room actor/source clocks persist across encounter
entry/exit; new encounters do not impersonate a new turn for an actor who has
not started one. Encounter monsters have distinct trigger identities even when
their native runtime IDs repeat.

`SpatialTriggerRules` reserves exact event receipts before consequences or
awaited concentration. Accepted movement and real start/end boundaries carry
stable identities, including boundaries with no area yet present. Replayed
callbacks cannot acquire a later turn or retro-trigger a newly created source.
Area-motion recipients and clocks are captured before the first awaited choice.
Cleanup invalidates pending delivery for that source only. Source-end room-area
choices create their child once and retain the parent slot receipt; moved
children retain immutable creation origin and separately validated current center.

**Production evidence:** the supported Windows runner passes
`spatial_trigger_flow` and its automatic fresh-process `spatial_trigger_reload`.
Loaded neutral consumers exercise real room spell casts and resumed/stale child
choices, room movement/End Turn, combat clicks, actual null-target AI movement,
tactical destination controls and Misty Step arrival. Checks distinguish actor
motion from area motion, repeated entry, independent sources/actors, all declared
reset boundaries, lethal intermediate-step interruption, suspended concentration,
source cleanup and two recipients interrupted during area movement. The allowed
entrance checkpoint preserves exact area IDs/receipts and moved centers; a fresh
process proves that new movement and a different encounter's `monster_0` do not
collide with old receipts. Effects-group regressions cover pending/duplicate
delivery, expiry, malformed clocks/limits and room/combat clock continuity.
Acceptance review also repaired concentration accounting through full/partial
Temporary HP absorption and added room movement/turn concentration checks.
Regressions verify settled resisted damage, immunity and exact-source cleanup;
an independent reviewer reproduced the repaired combat and room paths.
The existing `batch_066_travel_placement_flow`, `located_source_end_flow` with
its recovery probe, and `wave_three_foundations_flow` protect reused production
teleport, source-end/save and forced-movement paths. One focused independent
review supplied the replay/identity/caller regressions and verified the final run.

**Remaining limits:** represented two-dimensional center/radius areas with fixed
typed damage consumers; this is reusable trigger vocabulary, not full spell
conversion. General saving-throw/condition/choice payload authoring, automatic
appearance events, arbitrary wall-edge/segment geometry, selective barriers,
destructible wall sections, passenger/follower movement, required-save-exit
relocation and broader travel hosts remain separate. Ordinary combat movement
retains its existing whole-route budget reservation on interruption. Native
catalog zone resolvers remain in place and are not recertified by this slice.
No new checkpoint or mid-combat save permission is added. The executable syntax
and SRD distinctions live in the
[physical-space contract](../mechanics/physical-facts-space-and-movement.md#declared-spatial-trigger-scopes-s-184).

## Class proficiency at creation — Crown G2

**Status:** verified subset. Druid Herbalism Kit, Rogue Thieves' Tools and the
Monk Artisan's Tool/Musical Instrument choice are granted through ordinary
creation with per-source ownership, once-only grants, stale-source preflight and
no replay on reload (logic group `classes`, `class_proficiency_creation_flow`
plus its fresh-process reload, `normal_creation_matrix`). All twelve SRD classes
now offer their declared class skill picks; Fighter's picks and native training
share the same two slots. The supported Windows `class_skill_selection_flow`
runs both creation passes and a fresh-process reload for the seven newly opted-in
classes. Druid option A now grants one Herbalism Kit and 9 GP; Monk option A
grants one copy of its selected tool and 11 GP through a generic class-data
declaration. Both offer a 50 GP option B with no items. The
`class_tool_items_flow` and fresh-process reload cover exact item copies,
separate proficiency ownership, both checkpoint forms and old saves without
retroactive grants. Druid and Monk option A now also grant one Explorer's Pack
whose contents expand through the existing pack control; 382ca63 saves get no
retroactive pack. Druid option A now also owns the Druidic Focus
(Quarterstaff) as a real weapon/focus held beside the Shield and a carried
Sickle (generic item `spellcasting_focus_kind` + class
`spellcasting_focus_kinds`; held-focus hand covers Material+Somatic);
de3891d saves get neither retroactively. **Remaining limits:**
Shillelagh and Fighter Weapon Mastery key on item IDs (`quarterstaff`), so they
do not yet recognise the focus staff.
Syntax lives in
[progression choices](../mechanics/progression-choices.md#class-proficiency-choices-at-creation-crown-g2).

## Skilled Origin feat — Crown G4

**Status:** verified subset. Core Skilled (SRD 5.2.1 p.87) is chosen at
creation and again at an Ability Score Improvement; each instance owns its three
skill/tool picks as `feat:skilled@<instance>`, refusals leave nothing spent, and
saves round-trip without replay (logic group `classes` `SkilledFeatChecks`,
`skilled_feat_creation_flow` plus its fresh-process reload, `quick_wins_flow`,
`normal_creation_matrix`). Neutral fixture `data/fixtures/g4/feats.json` (pick 2)
uses the same path. Skilled includes all four SRD Gaming Set variants among its
37 tool choices; the supported Windows creation/reload pair verifies separate
Dice and Playing Cards acquisitions and their exact owners. **Remaining limits:**
Gaming Set Utilize tasks, background-granted Origin feats, and a Skilled pick that a later source also
grants is not re-offered. Syntax lives in
[progression choices](../mechanics/progression-choices.md#feat-proficiency-choices-skilled-crown-g4).

## Exact ammunition spending and recovery

**S-249 / CXM-01 verified 2026-11-08.** The supported Windows
`ammunition_flow` and paired fresh-process `ammunition_reload` prove exact
backpack/quiver pieces through actual Attack, misses/Extra Attack, empty and
exhausted refusal before RNG/units, activation cancellation and identical-copy
replacement, Loading/free hands, cancelled/completed readied attacks, actual
shared True Strike, captured post-roll continuation/replay, and one-minute
floor-half recovery. Five spent pieces yield two; one yields zero. Recovery
retains original identities, separates generated-room sites, and survives both
pending and completed full-party/player-only checkpoint routes, including clocks
over one day. Actual malformed loads refuse before session replacement.

This is a vocabulary-first runtime delivery using renamed loaded fixtures.
Native weapons without the declaration stay native. Catalog promotion, shop lot
expansion, monster ammunition inventories and fired-ammunition corrosion are
outside this proof; destroyed pieces must be excluded when that consumer is
wired. General liquids, whole S-237/S-238, backgrounds and multiclassing are not
gates. Syntax and recovery policy live in [ammunition](../mechanics/ammunition.md).

## Dungeon reward delivery or refusal

**S-216 / CXM-02 bounded, 2026-11-27.** `Inventory.grant_bundle` delivers a
reward bundle whole or not at all; `gold_N` loot entries pay coins. Dungeon
clears and generated loot rooms give the whole bundle to the first active member
with room. A dungeon is added to `cleared_dungeons` only after its reward is
paid. That fixes the defect where a full backpack recorded the clear but lost
the fragment. A refused clear leaves the boss defeated and the reward pending.
Clicking the boss hex while standing there retries it. A refused chest stays
uncleared. Immediate event `give_item` reports a full backpack and leaves the
item undelivered.

The Ashvale run starts with a fresh four-member party at Elderwick and uses
normal travel, room and combat controls. The generated chest pays its own
100 GP. With every backpack full, the Guardian's defeat leaves the clear
pending with no fragment, clear gold or clear milestone. The dungeon entrance
quicksave restores that state in a fresh process. Putting down one item lets
the only active member with space collect one fragment and 100 GP, with one
level for each party member. A repeat click and dungeon re-entry preserve the
paid totals.

The overworld checkpoint also preserves the defeated Guardian and pending
reward in the dormant Ashvale snapshot. In that run, three full fighters
cannot claim the reward while Aldric has space but is dismissed. Recruiting
him through the Camp Roster makes him eligible for the same one-time payout
and clear milestone. He keeps the fragment if dismissed again. It counts
toward the Crown objective while he is in the active party.

## Crown table routing and bounty settlement

**CXM-66/CXM-67, S-214/S-215/S-217 bounded.** The four Crown tables route
through the overworld and generated dungeon rooms. Crown's loaded choices,
checks, surprise, encounter multiplicity, merchant stock and prices, and the
Fairy Court child and decline return use the production hosts. The Town menu
also reaches the General Store and Quest Board. Rumors reveal represented fog
and persist as map knowledge. Ashvale and Gloom apply their declared boss
names and Gloom adds 20 HP to the existing Goblin Chief instance.

Quest Board victory pays exactly 100 GP once to the character who accepted the
actual child encounter. Cancel, defeat, abandoned combat and stale or repeated
results pay zero. Saving after settlement preserves paid gold and map rumors.
The event and combat steps remain transient. The
[campaign event contract](../mechanics/campaign-events.md) records the held
timed-rest, cure, custom duration and other non-Crown extensions.

## Background acquisition at creation

**S-231 / CXM-04 partial, 2026-11-09.** Backgrounds are a loaded content type
with a creation step. Acolyte, Criminal, Sage and Soldier grant the chosen
+2/+1 or +1/+1/+1 increase, two skills, the fixed or chosen tool, the kit or
50 GP and the fixed Origin feat, once, validated whole before any grant. A
character with a background takes no legacy species ability bonuses; one
without is unchanged. Syntax, save checks and limits live in
[progression choices](../mechanics/progression-choices.md#backgrounds-cxm-04--s-231).

Checked by the `classes` logic group and the `background_creation_flow`
scenario with its fresh-process reload. Savage Attacker is covered by CXM-06;
Magic Initiate's spells and casting ability are covered by the
[Magic Initiate boundary](#magic-initiate-spell-choices). Alert is
covered separately by the initial initiative exchange boundary below.


## Initial willing initiative exchange

CXM-05 adds data-declared feat initiative proficiency and an encounter-local
exchange window before the first turn. Owners choose a same-combat ally, who
must agree; incapacitated participants and stale or repeated selections cannot
exchange. Exact totals move, and dependent steed counts follow their owners.
The choice is transient and late or grouped arrivals do not reopen it. The
loaded feat syntax is in [progression choices](../mechanics/progression-choices.md#backgrounds-cxm-04--s-231).

## Worn penalties and legal base AC

**CXM-07 / S-251.** The Windows logic suite and `quick_wins_flow` prove the
actual room and combat armor controls, the inclusive Strength threshold,
untrained penalties and spell refusal before payment, Shield training, live
base AC selection, and movement already spent after doffing. The combat
Features menu opens for a passive-only chooser. Barkskin floors the resulting
total AC. Both checkpoint types reject forged or malformed AC choices and
restore the legal room choice on a fresh launch in `quick_wins_reload`.
The [armor contract](../mechanics/equipment-timing.md#worn-armor-and-base-ac-choice-cxm-07)
describes the data and controls. Catalog conversion stays separate.

## Carrying capacity and room load handling

**CXM-08 / S-266.** The Windows logic suite and `quick_wins_flow` exercise an
exact load at and over capacity, size changes, an overweight room Take and
transfer, a stale room destination, room push/drag/hoist, and preservation of
spent combat movement after unloading. `quick_wins_reload` recovers the exact
stowed copy and recalculated totals from both checkpoint types. The
[handling contract](../mechanics/physical-facts-space-and-movement.md#carrying-and-handling-measured-loads-s-266)
records data, scope and unknown-weight behavior. Hoisting and object shift are
one-hex room operations. Catalog consumers, measured-liquid mass, combat load
shifts and mounted loads remain separate.

## Measured portions and cumulative fuel

**CXM-09 / S-197.** `QuantityChecks` and `quantity_flow` prove measured item
units (`gallons`, `pints`, `ounces`, `pounds`, `sheets`, `days`, `flasks`,
`uses`) distinct from `purchase_quantity` lots, independent identical copies,
partial/full/clamped/refused transfers between carried vessels and room
supplies, contamination and `food_servings` refusals, `unit_weight` and
`weight_basis: "full"` carrying/compartment checks, and active-only fuel
spending across combat and room burn, extinguish, wait, fractional refuel and
rekindling. Exhausted non-vessels are removed once while empty reusable vessels
survive. Both checkpoint forms reject malformed quantities or fuel counters and
restore exact states in `quantity_reload`. See
[quantities and fuel](../mechanics/quantities-and-fuel.md). Catalog item
promotion, Healer's Kit target stabilization, thrown/ground Oil hazards, hood
controls and spoilage remain separate.

## Spell materials, hands and focus

**CXM-10, 2026-11-29.** `Cxm10Checks` proves focus compatibility from item
`spellcasting_focus_kind` and class `spellcasting_focus_kinds` (no item-ID
list; a renamed focus works and loses the role when its declaration is
removed), `component_pouch` for any caster, and that a pouch or focus never
stands in for priced, consumed, exact or worn materials on fourteen spells.
It covers any-of materials (Clairvoyance, Bless's Holy Symbol forms),
fractional cost (Detect Thoughts' 1 CP), `material_worth_gp` over shop price,
Warding Bond's worn caster ring needing no hand while its Somatic part still
does, and a renamed druidic Quarterstaff passing Shillelagh, True Strike and
Topple. The loader refuses focus kinds on non-held items. See
[spell materials and focus](../mechanics/spell-materials-and-focus.md).
Warding Bond's target ring and duration check, Clairvoyance's sense match and
the eleven newly authored spells' own effects remain with those spells; the
new items aren't stocked in shops.

## Tool use and the Tinker scrap output

**CXM-32 + CXM-52, 2026-11-29.** `Cxm32Checks` covers several things. Every SRD
tool, instrument and gaming set loads a `tool_use` policy (ability plus Utilize
tasks and DCs from p.93-94). The tool check adds PB only for proficiency with
that exact tool id, so Flute proficiency is not Lute proficiency. It gets
Advantage only with tool and listed-skill proficiency together; a skill alone
adds nothing. Picking a lock needs an owned Thieves' Tools copy. A wrong tool or
no tool is refused unpaid. A failed pick costs the attempt and leaves the exact
door locked, and a success unlocks it. Carpenter's Tools seal, and Carpenter's
or Smith's Tools pry. Blocked tasks (Disarm a trap, Cobbler's footwear) refuse
before rolling. A stale tool copy is refused unpaid. The Crowbar is now SRD
leverage: Advantage on STR checks with `purpose: "leverage"` (Force open and
tool prying), not a +2 and not a prying requirement. The CXM-52 slice is the
one written output: Tinker's scrap assembly (DC 20) creates exactly one copy
with a 60-second deadline, which is pruned carried or in a room. A failure makes
nothing. Craft lists grant no products. See [tools](../mechanics/tools.md). Not
covered: trap disarming (CXM-65), Cobbler's benefit (CXM-20), world facts for
plain-check tasks to reveal, nonmagical crafting time/materials/helpers, potion
brewing, scroll scribing and Rock Gnome clockwork.

## Magic Initiate spell choices

**CXM-60 (Magic Initiate only), 2026-11-27.** `MagicInitiateChecks` and
`magic_initiate_flow` prove the feat's data-declared `spell_choices`: ability,
two cantrips and one level 1 spell from the parameter's list, all-or-nothing
refusal before `Character.initialize` grants anything, the Long Rest free cast
(not Short Rest), slot and Pact Magic payment, ritual eligibility, focus limits
for a non-Cleric, and one same-level replacement per gained level. A neutral
fixture feat uses the same path. `magic_initiate_reload` restores the picks and
spent free cast; save preflight rejects tampered picks. See
[progression choices](../mechanics/progression-choices.md). The other CXM-60
feats, invocations, Metamagics and style/Order/Land cadence remain open.

## Crown level 3–5 subclasses

**Life Domain, Hunter and Thief, 2026-11-27.** The SRD level 3–5 features are
authored only in shared vocabulary; no runtime code names a subclass, feature
or option:

| Feature | Vocabulary |
|---|---|
| Domain spells | `always_prepared_spells` |
| Disciple of Life | [`spell_healing_bonus`](../mechanics/shared-spells.md#feature-owned-spell-healing-bonus) (shared formula with `selected_slot_level`) |
| Preserve Life | [`allocation`](../mechanics/party-intervention-and-allocation.md#recipient-policy-ceiling-item-and-feature-resource-payment) with feature-resource payment, `requires_item`, HP ceiling and a shared-predicate recipient policy |
| Hunter's Lore | [`reveal_target_traits`](../mechanics/perception.md#revealed-defensive-traits) |
| Hunter's Prey | `feature_choice` with `replacement_boundary: "short_or_long_rest"` |
| Colossus Slayer | `weapon_damage_rider` with `requires_target_missing_hp` and `damage_type: "weapon"` |
| Horde Breaker | [`follow_up_attack`](../mechanics/attack-unit-substitution.md#follow-up-attack-after-a-weapon-attack) |
| Fast Hands | [`action_cost_substitution`](../mechanics/ordinary-actions.md#taking-an-action-at-another-cost) |
| Second-Story Work | [`speed_equals`, `ability_substitution`](../mechanics/physical-facts-space-and-movement.md#movement-modes-and-speeds) |

The shared predicate facts gain `target.is_bloodied` and `target.creature_type`,
and features can evaluate shared predicates with live positions.
`CrownSubclassesChecks` covers each type with renamed neutral fixtures (other
names, numbers, classes and gates) and the real subclasses;
`crown_subclasses_flow` drives them through the live HUD: allocation menus,
Actions menu "Utilize (Bonus Action)", the Bonus Action wand, follow-up attack
on a miss, and fresh-process reload. Legacy saves with no subclass reload
unchanged; tampered subclass, option and swap-token DTOs fail preflight. The
direct cast path now spends the selected upcast slot instead of the lowest one.
Hunter's Mark is now a shared SC-20 definition (see
[shared spells](../mechanics/shared-spells.md#source-damage-riders-find-advantage-and-retarget)),
so Hunter's Lore is proved through the real HUD cast and move. Features above
level 5 remain open. Search/Help/Ready substitution
and data-driven held-item `activation` (any item, not only the Wand) are now
covered by `CrownSubclassesChecks`; see
[ordinary actions](../mechanics/ordinary-actions.md#taking-an-action-at-another-cost).

## Subclass batch 2: Berserker, Draconic Sorcery and Evoker

**2026-11-29.** The SRD level 3–5 features are data in
`data/core/subclasses/` with no subclass, feature or option ID in runtime code.
Barbarian and Sorcerer now have one loaded subclass each, so level 3 picks it
automatically; an old save that crosses level 3 late also gets the subclass's
earlier features. Wizards still choose on Class Training.

| Feature | Vocabulary |
|---|---|
| Frenzy | `weapon_damage_rider` with new `requires_attacker_conditions` (`raging`, `reckless_attack`) and `attack_ability: "STR"`, plus `own_turn_only` and `uses_per: "turn"`; dice follow the Rage Damage table |
| Draconic Resilience | new `max_hp_per_level` (grant = amount × level, then amount per later level; saved in `max_hp`) and `unarmored_defense` with `ability: "CHA"` |
| Draconic Spells | `always_prepared_spells` at 3 and 5 |
| Evocation Savant | new `spellbook_school_grant` (also enables Abjuration and Divination Savant) |
| Potent Cantrip | existing `avoided_spell_damage` |

`spellbook_school_grant` owes `initial_count` spells of the school at or below
`initial_max_level`, plus `per_new_slot_level` for each slot level gained after
the feature's level. Picks go in the spellbook without spending ordinary picks
and are saved in `school_spellbook_grants`; only the later picks may exceed the
initial cap. `weapon_damage_rider` at class-feature level now accepts
`damage_type: "weapon"`, matching the option-level rule Colossus Slayer used.

Checks: `SubclassBatch2Checks` (logic, with a renamed neutral Frenzy fixture and
refusals for each new field) and `subclass_batch2_flow` (real feature picker
Rage, real Reckless prompt and Frenzy hit; Draconic Spells in the real spell
menu and AC; Evoker chosen and its free spells recorded on the real Class
Training screen; a missed menu Fire Bolt still dealing half damage).

Limits: Frenzy doesn't apply to Unarmed Strikes, since weapon riders only run
for weapons. The first two Savant picks may be deferred past level 4 but are
still capped at level 2. Level 6+ features of all three subclasses are absent.


## Step 27 falling and phase

The combat and represented-room hosts share the existing altitude and placement
rules for cliff drops, lost flight, controlled descent, self teleport and solid
return. The logic checks exercise the actual movement click for a 30-foot fall,
the one-faller Feather Fall prompt and payment, blocking and cancellation for
Misty Step, Blink return into a legal space, and the represented gas and stone
passages. See [space and movement](../mechanics/physical-facts-space-and-movement.md#falling-and-phase-in-combat-and-represented-rooms).

In the 2026-12-04 playtest a Monk fell 30 feet, took damage and was forced into
Crawl after the Feather Fall prompt timed out. The Wizard used room Misty Step
to reach a clear hex. See Step 29 for the accepted Feather Fall result.
Blink, concentration-loss landings and the gas and stone passages still need
playtest. Multiple Feather Fall recipients, sustained descent and Monk Slow Fall
remain open. The current room exploration host has no Reaction prompt.
Fairy return policy remains open. General planar travel is outside this slice.

## Step 28 recoverable hazards and breathing

S-258 and S-205 have bounded production paths in represented rooms. Item
controls deploy the exact bag or flask. Movement and turn receipts settle
ground saves and damage. The checkpoint retains exact recovered and deployed
stock and resumes the underwater clock. The logic proof also reuses Ashvale's
authored heat for separate entry and end events and replays each event to
check it cannot settle twice. See the
[ground hazards and breathing contract](../mechanics/physical-facts-space-and-movement.md#deployed-ground-hazards-and-breathing).

CXM-35 has Oil's ground fire, fuel separation and the Fire settlement for an
already applied creature/object coating. CXM-33 owns the actual thrown Oil
button and payment, from replacing one Attack unit through a live creature
or object selection within 20 feet and the Dexterity save, with one exact
flask spent. Alchemist's Fire still needs its own CXM-33 delivery and Burning
condition. CXM-50 covers the represented party water/air boundary, Wild Shape
breathing, Water Breathing, expiry, suffocation and checkpoint restore.
Enclosed-air consumers remain open.

In the 2026-12-04 playtest a Scout used Swim to enter water. The breath
display went from 54 to 48 seconds after End Turn and cleared after surfacing.
Caltrops deployed, dealt 1 damage on entry and returned as the same numbered
bag after recovery. The inventory Use button was clipped even at 2560 pixels
wide and was reached with Tab. Oil, Ball Bearings, breathing adaptations,
suffocation and checkpoint recovery still need playtest.


## Step 29 off-turn spells

The real combat HUD offers Hellish Rebuke after settled creature damage and
Counterspell during a visible component-bearing cast. The test drives the
ConfirmationDialog and exact-payment picker, including decline, cancelled
payment and a response made stale by moving out of range. It checks weapon,
spell and initial area damage, one resolution of the original cast, and
Counterspell's paid-slot refund versus an at-will cast. The Lich King uses its
loaded Counterspell and spends its own Reaction and level 3 slot. Shield still
blocks Magic Missile through the existing HUD.

Feather Fall answers the Step 27 movement fall from its ledge and pays the
selected caster once. The verified landing is a single 30-foot fall. Selecting
multiple fallers, time-based descent and Monk Slow Fall remain open. Damage
from later persistent-zone ticks and other unverified delivery paths remains
open. Post-hit smites stay in Step 35. See the
[combat reaction and settlement contract](../mechanics/cast-interruption-and-settlement.md#combat-reaction-windows).

The 2026-12-04 live playtest resolved Hellish Rebuke on a Goblin's hit and
landed a Wizard safely from 30 feet after selecting a level-1 Feather Fall
slot. Both sides offered or used Counterspell in a Lich King encounter. On
a successful save the Chronicle credited the Counterspell caster instead of
the creature that rolled the save. The affected casts continued. The Chronicle
name needs a fix and retest. The successful interruption and slot refund still
need live verification.


## Step 32 five-mile travel and terrain

Implemented and verified in the logic suite (`Step32Checks`, 0 failures, 0 script errors); awaiting owner playtest.

- **CXM-64 (Five-mile travel stages & terrain procedures):** `TravelRules` (`src/overworld/travel_rules.gd`) handles Fast/Normal/Slow five-mile travel stages (4/3/2 mph, elapsed campaign seconds, Fast Perception penalties, Slow Stealth eligibility), Crown terrain aliases (`plains`, `town`, `dungeon`/`dungeon_entrance`, `road`) and all 10 canonical terrains with terrain pace caps and road overrides, slowest-member speed scaling (and 0 ft block), cumulative mount/special-speed duration tracking (`phantom_steed`, `floating_disk`, horses/pony), Forced March CON saves past 8 hours (`forced_march` Exhaustion once per hour boundary), marching order (`front`/`middle`/`rear`), once-per-stage travel activities (Forage, Navigate, Search/Watch, Stealth), and partial mid-stage interruption without double settlement. Wired into `OverworldState` (`src/overworld/overworld_state.gd`) for hex movement clock advancement, Long Rest / new-round daily travel reset, and pace/marching/activity helpers.


## Step 33 barriers and combat containment

Barriers run in play through `SharedZones`; awaiting owner playtest. Swallowing and cargo (`CombatContainmentRules`, CXM-56) are verified in the logic suite only: nothing in the game calls them yet.

- **CXM-29 (Selective barriers & crossings):** `BarrierRules` (`src/spells/barrier_rules.gd`, zero spell/creature ID branches) provides declarative `barrier` policy validation and live boundary evaluation for creatures, projectiles, spells, gas, and line of sight (covering Tiny Hut encapsulation/caster-leave/recast collapse, Wind Wall projectile/gas/flyer rules, and Magic Circle creature-type filtering, `reversed` trapping, and CHA saves for teleport/planar crossings, with 0 movement / `spent_payload = false` on rejection). Integrated with `SharedZones` (`src/spells/shared_zones.gd`) for validation, creation, and room capture/restore.
- **CXM-56 (Combat containment):** `CombatContainmentRules` (`src/combat/containment_rules.gd`, zero creature/spell ID branches) implements Swallow (grapple requirement, Blinded/Restrained/Total Cover, Bite disable while occupied, start-of-turn internal Acid damage, disgorge on threshold/death with safe Prone or deferred release), Extradimensional Space (8 Medium-or-smaller cap, rope toggle, `BarrierRules`-backed window), and Following Cargo (500 lb cap, 20 ft follow, >10 ft gap lag, >100 ft end and clean drop).


## Step 34 thrown items, Net, potions and spellbooks

Implemented and verified in the logic suite (`Step34Checks`, 0 failures, 0 script errors); awaiting owner playtest.

- **CXM-33 (Consumable attack substitution, Net, Healer's Kit, Healing Potions):** `ConsumableAttackRules` implements data-driven Extra Attack 1-unit substitution with zero-spend cancel/stale handling for Acid, Holy Water, Alchemist's Fire and Oil (DEX save DC, exact copy consumption, creature-type filtering, burning/oiled states), Net throws (Large-or-smaller check, 0 weapon damage, exact `binding:<copy_id>` Restrained tether with rescue and slashing cut), Healer's Kit (1/10 charges only on living Unconscious 0-HP non-stable targets), and Bonus Action drink-self or 5-foot administer for all four Healing Potion grades (keeping Antidote distinct).
- **CXM-59 (Wizard spellbooks & Pact of the Tome):** `copy_wizard_spell` preflights atomically, spends GP, and advances the campaign clock (`2 * spell_level` hours); Savant, Ritual Adept, and Short Rest `memorize_wizard_spell` enforce readable spellbook access; Book of Shadows supports conjuring/replacing/dropping/ending 3 cantrips + 2 rituals (non-slot casting) with Class Training UI support.


## Step 35 smites and Deflect Attacks

Implemented and verified in the logic suite (`Step35Checks` and `ConversionBatch008Checks`, 0 failures, 0 script errors); awaiting owner playtest.

- **CXM-15 (Post-hit casts & riders):** Generic data-driven `post_hit_cast` / `resolve_post_hit_cast` / `resolve_post_hit_rider` with upcast, creature-type bonus dice, and crit doubling (no spell/feature ID branches). `divine_smite` migrated to `execution: "shared"` and removed from `SpellSupport.AVAILABLE_SLICES` (0 shared-spell duplicates); `searing_smite`, `shining_smite`, and `ensnaring_strike` declare `post_hit_cast`; Paladin 1/LR free Divine Smite and Pact-slot-only Eldritch Smite (Huge-or-smaller Prone, crit doubling) run through the shared path.
- **CXM-18 (Shared damage-reduction Reaction & Deflect redirect):** Data-driven incoming damage-reduction Reaction window shared by Monk Deflect Attacks (`1d10 + DEX + level`) and Goliath Stone's Endurance (`1d12 + CON`) across weapon attacks and `resolve_damage`. `resolve_deflect_redirect` enforces 0-damage gate, alive target, 5 ft melee / 60 ft ranged distance, sight, no Total Cover, post-gate 1 Focus spend, DEX save vs Monk WIS DC, and `2 × Martial Arts die + DEX` of the triggering damage type.


## Step 38 stored casts

Implemented and verified in the logic suite (`Step38Checks`, 0 failures, 0 script errors); awaiting owner playtest.

- **CXM-45 (Store and release one exact cast):** `StoredCastRules` (`src/spells/stored_cast_rules.gd`, zero spell-ID branches) provides declarative `stored_cast` preflight and atomic dual payment (1-hour cast/interruption, outer slot + exact consumed material, child level <= outer slot, single-creature or area target shape, dual same-level slot & distinct physical material checks), immutable cast-time snapshot (DC, attack bonus, slot level, damage, child spell, anchor, trigger), once-only `trigger_release` (Explosive Runes single roll/half-on-save; Spell Glyph via `SpellResolver.resolve` with `deduct_slot = false`, snapshotted stats, and `concentration = false` without disturbing caster Concentration), >10 ft relocation ending without trigger, Dispel Magic auto-end or check, and JSON-safe checkpoint round-trip. Wired into `LocalRoomAreas` (`src/dungeon/local_room_areas.gd`) and `SpellResolver` (`src/spells/spell_resolver.gd` generic `_stored_cast_release` flag).


## Step 39 repeat saves, copy damage and heal from damage

Implemented and verified in the logic suite (`Step39Checks`, `ConversionBatch004Checks`, `ConversionBatch008Checks`, 0 failures, 0 script errors); awaiting owner playtest.

- **CXM-12 (Damage-triggered repeat save):** Declarative `on_damage_repeat_save` on `SharedSpell` and `SpellEffects` (`ability`, `advantage`, `prevent_self_end_prone`, per-occurrence dedup, 0-damage skip, sibling Prone preservation), wired on `tashas_hideous_laughter` and `CombatAction._end_damage_broken_spell_effects`.
- **CXM-16 (Copy-damage link):** `DamageLinkRules` `"copy"` operation settles full damage on target first, copies final settled typed damage once to the linked caster with independent defenses/Concentration/defeat, enforces 60 ft range, worn item requirement, caster 0 HP / recast end, and causal depth bounding; `warding_bond` wired as `execution: "shared"`.
- **CXM-17 (Origin-side heal from settled damage):** `DamageResponseRules` `counter_heal` supports `"trigger_side": "origin"` (post-resistance/immunity/TempHP settled damage, bounded causal depth, recast replacement); `vampiric_touch` wired to grant and reuse the origin `counter_heal` across initial and repeat attacks.


## Step 36 companion origins and recruitment

Implemented and verified in the logic suite (`Step36Checks`, 85 assertions, 0 failures, 0 script errors); awaiting owner playtest.

- **CXM-69 (Companion origins & stable recruitment):** `data/core/campaigns/the_lost_crown.json` defines explicit 2024 origins, fixed-score-preserving `background_choices`, non-overlapping class skills, `species_choices`/`species_lineage`, deferred level-3 `subclass_id`, and `spell_progression` metadata for Aldric (Dwarf Cleric, Acolyte, Life Domain), Mira (Wood Elf Ranger, Soldier, Hunter), and Rowan (Human Rogue, Criminal, Thief), plus authored `Speak with Dead` corpse `knowledge` Q&As across all three Crown dungeons (`fallen_guard_bones` in Ashvale, `gloom_scout_remains` in Gloom, `tower_adventurer_remains` in Tower of the Lich). `PartyManager` (`src/autoload/party_manager.gd`) applies origins once without double ASI or legacy species stacking, persists planned subclass/spell progression across level 2–5 advancement and save/reload without replaying starting packages, hardens 4-slot recruit/dismiss/swap with zero-mutation full-party refusal, and provides active-party fragment ownership agreement (`count_active_item`/`get_active_item_holders`).


## Step 37 potion mixing

In play from the dungeon-room inventory: select a potion, press **Mix with…**, pick the second potion. Verified in the logic suite (`Step37Checks`); awaiting owner playtest.

- **Play path:** `PotionMixingRules.drink_mixture` mixes, drinks and logs the d100 result (6 seconds). Creatures within 5 ft of the mixer take the explosion. Timed results (the 1-hour Poisoned band, or timed potion conditions) are kept on the character as `potion_mix_outcomes`, saved with it, and end as campaign time passes (`advance_character`, called from `GameManager.advance_campaign_time`).
- **100 on an instantaneous potion:** only one potion works and it works once (healing has nothing to make permanent). This replaced the earlier refusal, which left both potions unused and gave a free reroll.
- **Limits:** not offered in combat. Only potions marked mixable count (healing potions, or items tagged `potion` / `potion_mixing.mixable`); most imported magic potions carry no executable effects yet, so mixing them would do nothing even if they were tagged.

- **CXM-34 (Potion miscibility table & retained effects):** `PotionMixingRules` (`src/items/potion_mixing_rules.gd`, zero potion-ID branches per ADR-0018) implements the SRD 5.2.1 p.204 d100 miscibility table (`01` 6d10/1d10 Force explosion within 5 ft, `02–08` Poisoned 1h, `09–15` inert, `16–25` one halved, `26–35` both halved, `36–90` both normal, `91–99` one doubled with normal fallback, `100` one permanent with preflight `unsupported_permanent_effect` refusal before consumption/mutation), distinct exact copy enforcement (self-mix refused), two-phase `begin_mix`/`resolve_mix` captured roll receipts (no reroll on continuation, duplicate/cancelled settlement blocked), and JSON-safe checkpoint persistence/expiry/reapply.


## Wave 3 loose ends

Implemented and verified in the logic suite (`LooseEndsChecks`, 53 assertions, 0 failures, 0 script errors); awaiting owner playtest.

- **SRD 2024 subclasses through level 5:** Added `data/core/subclasses/college_of_lore.json` (Bard L3 Bonus Proficiencies 3-skill choice and Cutting Words Reaction), `data/core/subclasses/circle_of_the_land.json` (Druid L3–5 Arid/Polar/Temperate/Tropical Circle Spells and Land's Aid using `druid_wild_shape_uses`), and L5 `oath_of_devotion_spells_5` (`aid`, `zone_of_truth`) in `data/core/subclasses/oath_of_devotion.json`. All 12 core SRD classes now load subclasses through level 5 with zero validation failures.
- **Step 27/29 falling follow-ups (logic-only, not reachable in play):** `FallRules` (`src/combat/fall_rules.gd`, zero spell/class-ID branches per ADR-0018) implements multi-creature slow-descent Reaction (`cast_slow_descent_reaction`, up to 5 falling creatures within 60 ft on one Reaction cast with atomic preflight), sustained 60-foot-per-round timed descent (`advance_round`/`advance_seconds`, safe 0-damage landing before expiry, full remaining-height damage + Prone on mid-air expiry), and data-driven fall-damage reduction Reaction (`apply_fall_damage_reduction_reaction`, e.g., Monk Slow Fall `5 × class level` clamped at 0).


## CXM-70 Crown monster SRD swap and CXM-71 seat-route checks

Implemented and verified in the logic suite (`Cxm70Checks`, `Cxm71SeatRouteChecks`); awaiting owner playtest.

- **CXM-70 (Crown monsters on SRD 5.2.1):** Eight of the ten entries in `data/core/monsters/core_monsters.json` now carry their SRD stat blocks under the same IDs, so encounter and boss references are unchanged: `goblin` (Goblin Warrior: AC 15, 3d6, +1d4 on Advantage), `skeleton`, `zombie` (Slam 1d8+1), `wolf` (Bite 1d6+2, Prone, Pack Tactics), `bandit`, `giant_spider` (Bite +2d6 poison, no save), `ooze` (Gray Ooze: AC 9, Pseudopod 2d8+1, acid/cold/fire resistance) and `wight` (82 HP, Necrotic Sword/Bow, CON-save Life Drain in Multiattack). Bows use real 80/320 and 150/600 ranges. They needed four new data keys, covered by renamed-copy checks with no monster-ID branch: attack `hit_damage` packets, `knock_prone`, monster `pack_tactics`, and actor-action `on_damage_max_hp_source` (see [attack profiles](../mechanics/attack-profiles.md#stat-block-riders-cxm-70)).
- **Not swapped:** `goblin_chief` and `lich_king` have no matching SRD block (Goblin Boss differs; the SRD Lich is CR 21). They stay as authored Crown bosses until the open Rally and Lich King decisions are made.
- **Known limits:** Spider Climb/Web Walker, Amorphous and Sunlight Sensitivity are still text only. Gray Ooze corrosion plays (2026-12-11: -1 to the weapon's attack rolls, destroyed at -5; armor destroyed when its AC would reach 10; Mending clears either). The Wight's Life Drain schedules a zombie rise, but the risen zombie is never put into play and the Wight's cap isn't enforced. Opportunity Attacks still skip `extra_effects` riders. The rest of the CXM-70 cohort (staged items, spells, creatures beyond the Crown ten) remains unpromoted.
- **Balance to watch:** the Ashvale Guardian Wight roughly doubled its HP (about 45 to 82), and goblins, skeletons and Gray Ooze hit harder.
- **CXM-71 (headless half):** `Cxm71SeatRouteChecks` runs 1, 2, 3 and 4 local seats through the route rules. For each count it checks a four-member party (seats plus companions), seat ownership, full-party recruit refusal, four once-only milestones to level 5, one fragment per dungeon (not per seat), victory only with three fragments plus the Lich King, and a wipe only when every member is down. The live normal-play journey for 2–4 seats is still open.


## Catalog batches (Steps 40–44)

CXM-70 split into five batches. The loaded catalog was dumped from Godot and compared with the `_staging/preparation/` drafts. Verified in the logic suite (`Cxm70Checks` catalog section); awaiting owner playtest.

- **Spells (Step 40):** 12 spells gained their missing `ritual` flag: Augury, Comprehend Languages, Illusory Script, Leomund's Tiny Hut, Locate Animals or Plants, Meld into Stone, Phantom Steed, Purify Food and Drink, Speak with Animals, Tenser's Floating Disk, Unseen Servant and Water Walk. Magic Weapon is now the 2024 Bonus Action, 1 hour, with no Concentration. Ray of Sickness (30 ft) and Spiritual Weapon (65 ft) now reach 60 ft. Phantasmal Force had no class list or components; it now has both, and Flaming Sphere gained Sorcerer. Ten core spells gained their missing components, duration text or class lists. Cosmetic wording differences in material or duration text (Bless, Light, Sanctuary, Prestidigitation, Thaumaturgy) were left alone.
- **Equipment and items (Step 41):** 38 items that loaded weightless now carry SRD weight: nine armors (plate, splint, half plate, ring mail and others), every pack, all artisan's tools, Thieves' Tools, Spellbook and Net. An unopened pack counts its full weight; opening it swaps in the contents. Nine prices were fixed: Torch 0.01, Oil 0.1, Rations 0.5, Javelin 0.5, Club and Sling 0.1, Quarterstaff and Greatclub 0.2, and Dart 0.05 GP. The nine drafts that aren't loaded are three equipment-choice menus and six spell-created items, which the spells themselves own.
- **Creatures (Step 42):** Wild Shape forms already matched their SRD AC, HP, ability scores, speeds and attacks. 120 loaded monster attacks wrote "plus X damage" as an `extra_effects` `bonus_damage` rider that nothing applied. It now goes into the hit through `CombatAction.monster_hit_damage`, which covers monster attacks, Opportunity Attacks and the Pact of the Chain borrowed attack (for example, the Imp's +2d6 poison). `knock_prone` and `prone` riders now honor `size_limit` as well as `max_size`, plus an optional `save`/`dc`. About 100 other rider names in the wider catalog still do nothing. Almost all of them belong to monsters Crown never uses.
- **Characters (Step 43):** species and backgrounds match their drafts. The 36 drafts without a matching ID are subclasses, invocations, metamagic and ASI, which load under their containers (`berserker` for Path of the Berserker). Master of Myriad Forms (Warlock 5, at-will Alter Self) and the remaining three Warlock invocations — Gift of the Depths (water breathing + swim speed + 1/LR free `water_breathing`), Lessons of the First Ones (repeatable Origin feat grant), and Investment of the Chain Master (40 ft fly/swim, Bonus Action Attack command, Necrotic/Radiant damage substitution, owner spell save DC, Reaction Resistance) — are all implemented and verified in `Step43InvocationsChecks` (awaiting owner playtest). All 12 core SRD class starting equipment packages are also verified against SRD 5.2.1 Option A + Option B/gold alternatives with 0 missing item IDs.
- **World (Step 44):** the drafts wrap the existing Crown map, dungeon, event, milestone and reward content. All 13 world procedure groups map to shipped steps (22–39, CXM-64/66/67), so there was nothing new to load.


## Final roadmap cleanup (Step 43 and Step 17 loose ends)

Implemented and verified in the logic suite (`Step43InvocationsChecks`, 132 assertions; `Step17PartialChecks`, 56 assertions; full logic suite 9434 passed, 0 failed, 0 script errors); awaiting owner playtest.

- **Step 43 remaining Warlock invocations & 12-class starting package audit (`Step43InvocationsChecks`):** Added `gift_of_the_depths` (`breathing_medium`, `speed_equals`, `spell_free_cast` 1/LR `water_breathing`), `lessons_of_the_first_ones` (repeatable `feat_grant_choice` for Origin feats wired into `FeatRules` and `OwnedFeatureSources.sync`), and `investment_of_the_chain_master` (`familiar_investment` with 40 ft fly/swim, Bonus Action Attack command, Necrotic/Radiant damage choice, owner spell save DC, Reaction damage Resistance) in `data/core/classes/warlock.json` and generic data-driven helpers in `src/characters/warlock_rules.gd` (zero invocation-ID branches). Audited all 12 core classes' starting equipment packages against SRD 5.2.1 Option A + Option B/gold alternatives (0 missing item IDs, creation preflight and starting gold verified).
- **Step 17 & Loose Ends (`Step17PartialChecks`):**
  - **Per-recipient `bestow_curse` & `calm_emotions` scope:** Added generic per-recipient mode/scope helpers (`set_recipient_mode`, `recipient_mode`, `recipient_modes`, `has_recipient_mode`, `recipient_attitude_scope`) in `src/spells/spell_effects.gd` and wired `condition_options` + per-recipient `_attitude_scope_ids` in `src/spells/shared_spell.gd` (zero spell-ID branches).
  - **`heat_metal` metal-material facts:** Added explicit `is_metal` and `material` tags on weapons, armor, shields, and gear (`weapons.json`, `armor.json`, `srd_gear.json`) plus `has_metal_gear`/`metal_gear` on Crown monsters (`core_monsters.json`), generic metal-target queries in `SpellEffects` (`is_metal_item`, `target_metal_gear`, `has_metal_target`), and upgraded `heat_metal` to validated `execution: "shared"` with `physical_requirements.allowed_materials: ["metal"]`, 1d8 upcast, `drops_held_items`, and Bonus Action `granted_action`.
  - **Step 17 utility spell batch:** Whitelisted and validated `utility_effect` (`sensory_cantrip`, `servant`, `thought_probe`) in `SharedSpell` and upgraded `unseen_servant`, `druidcraft`, `thaumaturgy`, `elementalism`, and `detect_thoughts` to validated `execution: "shared"` definitions (preserving `detect_thoughts`'s `copper_piece` material and `unseen_servant`'s `ritual: true`). Tenser's Floating Disk and Rock Gnome devices remain open.

## Two-seat route playtest (2026-12-04)

A fresh two-seat campaign (Goliath Fighter, Orc Cleric, standard array) was
created through the production creation screens. Aldric and Mira were recruited
in Elderwick through the companion roster, one under each seat. Input
automation then drove the normal map, event, combat, rest and sheet controls
with ordinary dice. Logs and screenshots are in the ignored
`.artifacts/crown-playtest-20261204/`.

**Verified live:**

- Ashvale, its Guardian (the SRD Wight with Life Drain), and Gloom with Chief
  Skullcrush were all cleared. Skullcrush's actions resolved without save-step
  errors.
- The Tower entrance saved with all four milestones and two fragments.
- A fresh process pressed Continue and restored that checkpoint, including the
  seats' unspent level-ups.
- Life Drain's maximum-HP reduction cleared on the next Long Rest.
- Event dialogs drew above the HUD.
- No room-capture or `party_positions` errors appeared.
- A later Tower wipe opened the Defeat screen normally.

- After the survival fixes below, a fresh process pressed Continue at the Tower
  entrance, took the earned level 5s on the sheet, and cleared the Tower. It
  then beat the Lich King and claimed the third fragment. The normal
  **Crown Reclaimed** completion screen opened with all four milestones and
  three fragments (`run9-tower.log`).

**Found and fixed:**

- Since the Step 31 gating fix, seat characters only *earn* a pending level-up
  at a milestone; companions still level automatically. A seat level is taken
  with the sheet's **Advance class level** row. That picker defaulted to the
  alphabetically first class (Barbarian), and nothing told the player about the
  level-up. The picker now defaults to the character's own class, and the
  milestone posts a Chronicle line naming the seat and the control.
- Every Exhaustion gain now posts a Chronicle line with its cause and penalty.
- Silent Exhaustion was the main problem. The first run reached the Tower at
  Exhaustion 3–5 from two sources: nobody ate or drank on their own, and one
  overworld turn could travel well past 8 hours. Three fixes:
  - **Travel cap.** Reachable overworld hexes now stop at the 8-hour daily limit,
    and the log says so. Forced march can't be reached from the map anymore.
  - **Dawn eating and drinking.** At each dawn, every active party member eats
    rations and drinks from water containers. A sealed pack is opened only when
    nothing loose is left. Waiting companions are skipped. Anyone who still goes
    short gets a Chronicle line.
  - **Waterskins.** The waterskin is a measured 4-pint water container. Every new
    character starts with one. Entering a town refills them and counts as a full
    day's drink, so thirst Exhaustion can heal on the next Long Rest.

**Open:**

- A full waterskin is 4 pints, which is half a day's water. Drinking half the
  need avoids the Exhaustion level, so trips longer than one day from town
  still add a thirst level per extra day. This run reached the Tower at
  Exhaustion 1–2 and won, but players will see it. This is RAW-correct; the
  cheap softeners are carrying two waterskins or wilderness water sources.
- In one earlier Tower attempt, a healthy companion (Aldric) took empty turns for
  about 50 rounds after both seat characters were down, and the Wights also did
  nothing. Later runs with per-turn diagnostics didn't reproduce it. The log is
  `run4-continue.log`.
- The Ashvale Guardian, an SRD Wight (CR 3), can wipe a level-2 party.

## Uncastable in-scope spells (2026-12-07)

Asking `SpellSupport.availability` for every level 0–3 spell in the
[content scope](crown-content-scope.md) found 20 that can't be cast at all:
Augury, Disguise Self, Find Traps, Glyph of Warding, Illusory Script,
Leomund's Tiny Hut, Locate Animals or Plants, Locate Object, Magic Circle,
Nondetection, Nystul's Magic Aura, Phantasmal Force, Phantom Steed, Rope Trick,
Speak with Animals, Speak with Plants, Suggestion, Tenser's Floating Disk,
Wind Wall and Zone of Truth.

- **Phantasmal Force** is shared data: INT save, a `phantasm` marker with a
  2d8 psychic `turn_start_damage`, and an INT (Investigation) `escape_check`.
  Spell escape checks now work on any spell condition, not only Restrained, and
  accept INT. A player studies by clicking their own hex; monsters don't stop to
  study a phantasm they believe in. Limits: the damage lands at the start of the
  target's turn rather than the caster's, and there's no placed 10-foot cube.
  `PhantasmalForceChecks`.
- **Leomund's Tiny Hut** declares `camp_shelter: {hours}`. When the party camps
  on the overworld, a member who can ritual-cast a shelter (Ritual Adept reads
  the spellbook) raises it for free and the ambush roll is skipped. Ritual only,
  so camping never spends a slot unasked. Limits: no dome in dungeon rooms or
  combat. `CampShelterChecks`.
- **Find Traps** is a `sense_traps` room effect cast from the room menu: it
  reports armed traps within range and sight and the kind of harm (from the
  trap's damage type), never their position, and changes no trap. Fired traps
  and traps behind sight-blocking walls or closed doors don't register. Limits:
  room only, not combat. `FindTrapsChecks`.
- **Nondetection** is shared data granting a `nondetected` condition for 8
  hours that the detection owners already read. **Wind Wall** is a shared
  placed line (two points): a STR save for 4d8 bludgeoning when it appears and
  a zone that disperses gas, with a wall barrier policy for Small-or-smaller
  fliers and arrows/bolts. Limits: barrier crossing and projectile deflection
  aren't enforced in combat movement or ranged attacks yet; Nondetection
  covers creatures only.
- Still open: Magic Circle needs a zone that survives from a room into combat
  (stage-1 zones end with the encounter). Suggestion, Zone of Truth and the
  Speak with Animals/Plants spells need authored NPC tasks, questions or facts
  that Crown doesn't have yet. Augury needs authored courses.

## Native zone spells to shared data (2026-12-07)

These spells left `SpellSupport.AVAILABLE_SLICES` and now run as shared zone
data, each with a renamed-copy check in `NativeConversionChecks`: Cloudkill,
Moonbeam, Spirit Guardians, Black Tentacles, Wall of Fire, Flame Strike, Ice
Storm, Meteor Swarm, Aura of Life, Antilife Shell, Plant Growth, Otiluke's
Resilient Sphere, Conjure Woodland Beings, Conjure Minor Elementals, Conjure
Animals and Conjure Celestial. The new zone keys are listed in
[shared spells](../mechanics/shared-spells.md#shared-zones-stage-1). Rooms
holding any shared zone validate it by its data (`DungeonPersistence`), which
also fixed upcast shared zones failing room saves. Legacy native zones in older
saves keep their native code paths.

- Limits: Wall of Fire has no ring and its burning side faces away from the
  caster with no choice; Spirit Guardians spares allies when no designation is
  made; Ice Storm leaves no Difficult Terrain; multi-part damage logs name only
  the first type; Black Tentacles' per-slot durations come from existing data;
  Conjure Celestial heals allies and sears enemies rather than asking per
  creature; Plant Growth can't exclude cells; Aura of Life treats undead and
  constructs as living.
- Later the same day: Conjure Elemental and Conjure Fey (zone `strike`,
  `occupies_space`), Counterspell (`cancellation_rule.interrupted_slot`),
  Nondetection, Wind Wall, Disguise Self and Nystul's Magic Aura (conditions
  read by `DetectionRules`) moved to shared data with renamed-copy checks.
  Champion, Monk and Sorcerer feature checks now read feature effects
  (`death_save_revive_minimum`, `extra_fighting_style`, `bloodied_turn_regain`,
  `move_after_crit`, `skill_check_advantage`, the monk/sorcerer effect types and
  `unarmed_attack.requires_martial_arts`); `NativeConversionChecks` runs renamed
  Champion/Monk/Sorcerer features.
- Find Steed, Animate Objects, Animate Dead, Disguise Self, Illusory Script and
  Tenser's Floating Disk have since landed (see the 2026-12-08 batch below).
  Nystul's Magic Aura only masks (no false aura or creature-type choice).
  Locate Object, Locate Animals or Plants, Rope Trick, Phantom Steed, Glyph of
  Warding and Magic Circle need world systems that don't exist yet.

## Headless roadmap gaps batch — 2026-12-08

Verified in the logic suite, awaiting owner playtest. Each slice has
renamed-copy checks (ADR-0018).

- **Saved summons:** Find Steed, Animate Objects and Animate Dead run from a
  `saved_summon` data contract and are off `AVAILABLE_SLICES`.
- **Step 12 / CXM-41:** Augury, forecasts, Suggestion, attitudes and Charm
  aftermath through data.
- **Step 21 leftovers / CXM-42/54/57:** Disguise Self, Phantasmal Force,
  Illusory Script, Pact of the Chain Venomous Snake/Sphinx forms, delayed Zombie.
- **Step 20 / CXM-40:** creation languages, written/signed rules, Sending reply
  blocking, NPC message targets, Telepathic Bond.
- **Step 4 / CXM-21 + CXM-58:** native concentration ages on the campaign clock
  and survives save/load (forged saves rejected); multiclass characters get a
  separate repertoire chooser per class (`cast_lifetime_checks`,
  `spell_preparation_checks`).
- **Step 16 / CXM-37:** Pass without Trace is a 30-ft following ally aura; the
  last zone spell-ID branches in `shared_zones`, `spell_zone_terrain` and
  `local_room_*` are gone (`step16_zones_checks`, all 24 zone spells).
- **Steps 15/17/19 polish:** data-driven lantern hood radii, Light on an exact
  room object or owned item copy with cover/uncover, Tenser's Floating Disk,
  Rock Gnome clockwork devices, Sacred Weapon light and Radiant option, ooze
  corrosion of the exact nonmagical weapon copy (`step15_17_19_polish_checks`).
  Limit: `CombatAction.active_weapon_enhancement` still special-cases the
  `sacred_weapon` condition to find the imbued copy.
- **Shield:** runs from a `hit_ward` data block (`HitWardRules`,
  `hit_ward_checks` with a renamed copy); `SpellSupport.AVAILABLE_SLICES` is
  now empty.

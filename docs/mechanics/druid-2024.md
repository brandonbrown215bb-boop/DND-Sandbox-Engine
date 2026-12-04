# Druid support and gaps

> Partial behavior/migration snapshot. Dated evidence and catalog counts
> below apply to their original audit, not automatic acceptance of the
> current tree. [Roadmap](../../roadmap.md) selects work;
> [ADR-0018](../decisions/0018-shared-data-driven-rules-runtime.md) governs
> new rule execution. Existing named helpers are transitional.

Rules reference: [2024 Basic Rules, Druid](https://www.dndbeyond.com/sources/dnd/br-2024/character-classes) and [Beast stat blocks](https://www.dndbeyond.com/sources/dnd/br-2024/creature-stat-blocks/).
This is the base-class progression; subclass features are a separate scope.

## Levels 1–20

| Druid level | Base-class features or progression | Status |
|---:|---|---|
| 1 | Spellcasting; Druidic; Primal Order | Spellcasting uses the shared casting capacity and saved spell-choice paths. Primal Order uses the shared choice for Magician or Warden. Druidic is granted as a class-secret language in character state (Step 20); written Druidic notes and Speak with Animals remain separate. |
| 2 | Wild Shape; Wild Companion | Wild Shape has saved known-form choices and shared Short Rest recovery. Wild Companion summons a saved Fey familiar as a Magic action, paid by a spell slot or Wild Shape use. |
| 3 | Druid subclass | Shared subclass-selection level; Circle features are separate scope. |
| 4 | Ability Score Improvement | Uses shared saved ability-improvement entitlement. Wild Shape gains two known-form choices and the CR 1/2 limit. |
| 5 | Wild Resurgence | The combat Features menu shows both free exchanges. Spend a spell slot to restore one use to an empty Wild Shape pool once on your turn, or spend a Wild Shape use to create a level-1 slot once per Long Rest. Each row shows its own availability, so you can use both in the same turn when eligible. |
| 6 | Subclass feature; Wild Shape uses increase to 3 | Subclass progression is separate. Resource capacity is data-driven. |
| 7 | Elemental Fury | Saved choice reuses the shared feature-choice path. Potent Spellcasting adds Wisdom to Druid cantrip damage; Primal Strike adds a chosen elemental damage rider once per turn on a hit. |
| 8 | Ability Score Improvement; Wild Shape forms gain flight and higher CR | Shared ability improvement; Wild Shape gains two known-form choices, CR 1 forms, and access to forms with a Fly Speed. The shared world now models bounded flight/altitude; complete Wild Shape form integration is not certified. |
| 9 | Spell progression | Data-driven spell slots and prepared capacity. |
| 10 | Subclass feature; cantrip capacity increases | Subclass progression is separate; shared spellcasting table controls capacity. |
| 11 | Spell progression | Data-driven. |
| 12 | Ability Score Improvement | Uses shared saved ability-improvement entitlement. |
| 13 | Spell progression | Data-driven. |
| 14 | Subclass feature | Subclass progression is separate. |
| 15 | Improved Elemental Fury | Primal Strike scales to 2d8; Potent Spellcasting adds 300 feet to eligible Druid cantrip ranges through the shared scaling paths. |
| 16 | Ability Score Improvement | Uses shared saved ability-improvement entitlement. |
| 17 | Wild Shape uses increase to 4 | Data-driven resource capacity. |
| 18 | Beast Spells | While shaped, permits eligible spells without priced or consumed material components; component metadata is only enforced when present on the spell record. |
| 19 | Epic Boon | Uses the shared saved Epic Boon choice. |
| 20 | Archdruid | Recovers one Wild Shape use at Initiative when empty. Nature Magician can exchange 1–4 Wild Shape uses for a level 2/4/6/8 slot once per Long Rest, for either Primal Order. Longevity has no gameplay effect. |

## Implemented Druid slice

Druid's 2024 spellcasting table now declares Wisdom, cantrip and prepared spell
capacity at every level, and the full-caster spell-slot rows. Its class spell
catalog is still a curated subset of the official list. Primal Order stores
Magician or Warden in the shared feature-choice field. Magician adds a cantrip
slot and Wisdom-based Arcana/Nature check bonus; Warden grants Martial weapons
and Medium Armor training.

Wild Shape uses recover once on a Short Rest and fully on a Long Rest.
Class Progression offers 39 staged SRD Beasts at Druid 2 and 46 at Druid 4.
Learn four or six forms respectively, then replace at most one after each
completed Long Rest. The maximum CR is 1/4 or 1/2, and a Fly Speed disqualifies
a form before level 8. Swarms stay out. Only learned, currently eligible forms
appear when you use Wild Shape.

In combat, choosing a form and confirming equipment costs one Bonus Action
and one use. The final check uses the current space, actor and gear. The room
must fit an expanding body. Merged exact copies are inactive. Worn gear keeps
its slots and benefits when the declared body and size fit. Dropped gear moves
to the real room floor with its exact copy state, including carried items.
Encounters without a persistent room can offer merging instead. The current
picker applies one policy to the whole kit. Worn compatibility for ordinary
gear is declared for the same-sized Ape and Baboon. Other fitted gear and
mixed per-copy choices are open.

Wild Shape changes physical ability scores, AC, size, senses, movement and
available Beast attacks. The Druid keeps the same identity, creature type,
Hit Points, Hit Dice, mental scores, class features, spell slots, and other
resources. Beast skill and save modifiers can improve the character's check.
The form grants Temporary HP equal to the Druid level and restricts new spell
casts while leaving existing Concentration alone. A Bonus Action can end
the form early. It also ends on Incapacitated, death or the form clock
(one hour at Druid 2, two at Druid 4). Reversion keeps any remaining HP and
never refills resources or collects gear. Both live and reverted states can
be saved at the normal dungeon entrance checkpoint.

A failed Moonbeam save while shifted forces reversion and blocks another shape
change until that beam no longer covers the target. Wild Resurgence still
uses the ordinary spell-slot and class-resource pools at level 5.
The [slice registry](../planning/vocabulary-slices.md#cxm-55-retained-forms)
tracks the remaining form behaviors.

Wild Companion uses the same staged Beast catalog for all 24 normal familiar
choices, including fliers. The Magic action spends a selected kind of cost,
either a spell slot or Wild Shape. The owner record keeps the exact Fey form
and its HP until the Druid finishes a Long Rest. See the
[Find Familiar contract](find-familiar-2024.md) for the inherited controls.

Elemental Fury stores Potent Spellcasting or Primal Strike in the common
feature-choice state. Potent Spellcasting adds Wisdom to Druid cantrip damage;
at level 15, a shared range modifier extends Druid cantrips with at least a
10-foot range by 300 feet. Primal Strike prompts for Cold, Fire, Lightning, or
Thunder on a weapon/Beast attack hit, deals 1d8 once per turn, and scales to
2d8 at level 15.

Beast Spells permits spellcasting while shaped at level 18. It rejects spells
whose loaded records declare a material cost or consumed material; spells with
no component metadata pass this eligibility check because the current catalog
does not consistently record those details. Components still need catalog
coverage for full rules accuracy. Archdruid restores one Wild Shape use at
Initiative only when the pool is empty. Nature Magician is a free action once
per Long Rest, available to either Primal Order; the player selects
1–4 Wild Shape uses to exchange for a level 2, 4, 6, or 8 slot. The existing
slot-capacity checks reject exchanges that cannot fit.

This remains partial rules coverage. Wild Shape-specific lifetime outside
combat, Beast size, special traits, save proficiencies and equipment rules
are not fully certified by this audit. A general campaign clock and bounded
flight/altitude now exist; that does not establish complete form behavior. Some stat-block riders that depend on movement or multiattack are not
implemented. The
Crown-band Wolf-only
proposal is withdrawn in [ADR-0002](../decisions/0002-wild-shape-crown-band.md).

The Druid record explicitly sets subclass selection at level 3 and has feature
entries for the full 1–20 progression, including progression-only levels. The
level-19 Epic Boon and level-4/8/12/16 ability-improvement choices use the
existing shared saved-choice paths. Focused checks cover level-1 spell capacity,
both Primal Order options, and Wild Shape resource scaling and recovery. Ice
Knife is also available as a curated level-1 spell; its attack and 5-foot
Dexterity-save burst resolve on both hits and misses in the combat viewport.

<a id="srd-feature-inventory"></a>

## SRD 5.2.1 feature inventory — 2026-10-26

Static source/inventory pass, not a rules audit or gameplay proof. SRD headings were read from `SRD_CC_v5.2.1.pdf` (pages are PDF page numbers) and matched by name/level to `data/core/classes/druid.json`. Repo status is the [feature matrix](../feature_matrix.md) exposure label / record `rules_status`. Registry slice is shown only where the slice registry names this feature or its generic consumer; `unassigned` means no documented owning slice. V-IDs are the [checklist](../reviews/dnd-code-vocabulary-gap-checklist.md) rows citing this feature as an example; they are open requirements, not owning slices. **Reviewed** means an SRD clause review recorded in the [slice registry](../planning/vocabulary-slices.md); every other row is unreviewed, whatever its `rules_status` says. Rows absent from repo data are not filled from memory.

SRD subclass: **Circle of the Land** — absent from repo data.

| Kind | Lvl | SRD feature / repo record | SRD | Repo ID | Repo status | V-IDs | Registry slice (documented limit) | Review |
|---|---:|---|---|---|---|---|---|---|
| class | 1 | Spellcasting | p.41 | `druid_spellcasting` | mechanics-backed / unset | — | unassigned | Unreviewed |
| class | 1 | Druidic | p.42 | `druid_druidic` | quarantined / unset | V-083 | unassigned | Unreviewed |
| class | 1 | Primal Order | p.42 | `druid_primal_order` | mechanics-backed / unset | — | unassigned | Unreviewed |
| class | 2 | Wild Shape | p.42 | `druid_wild_shape` | mechanics-backed / unset | V-062 | unassigned | Unreviewed |
| class | 2 | Wild Companion | p.43 | `druid_wild_companion` | mechanics-backed / unset | — | unassigned | Unreviewed |
| class | 3 | Druid Subclass | p.43 | `druid_druid_circle` | quarantined / unset | — | unassigned | Unreviewed |
| class | 4 | Ability Score Improvement | p.43 | `druid_ability_score_improvement`, `druid_ability_score_improvement_8`, `druid_ability_score_improvement_12`, `druid_ability_score_improvement_16` | mechanics-backed / 2024-supported | — | S-049/S-050/S-084/S-085/S-103/S-104 (fixture-only Origin/ASI feat acquisition; feat content, prerequisites, ability benefits, Fighting Style grants, level-19 feat path open) | Unreviewed |
| class | 5 | Wild Resurgence | p.43 | `druid_wild_resurgence` | mechanics-backed / unset | — | unassigned | Unreviewed |
| class | 7 | Elemental Fury | p.43 | `druid_elemental_fury` | mechanics-backed / unset | — | unassigned | Unreviewed |
| class | 15 | Improved Elemental Fury | p.43 | `druid_improved_elemental_fury` | mechanics-backed / unset | — | unassigned | Unreviewed |
| class | 18 | Beast Spells | p.43 | `druid_beast_spells` | mechanics-backed / unset | — | unassigned | Unreviewed |
| class | 19 | Epic Boon | p.43 | `druid_epic_boon` | mechanics-backed / unset | — | S-049/S-050/S-084/S-085/S-103/S-104 (fixture-only Origin/ASI feat acquisition; feat content, prerequisites, ability benefits, Fighting Style grants, level-19 feat path open) | Unreviewed |
| class | 20 | Archdruid | p.43 | `druid_archdruid` | mechanics-backed / unset | V-093 | unassigned | Unreviewed |
| repo-only class | 2 | Wild Shape uses | No SRD 5.2.1 heading found — source gap | `druid_wild_shape_uses` | mechanics-backed / unset | — | unassigned | Unreviewed |
| repo-only class | 20 | Nature Magician | Named inside an SRD feature body (repo split); page not resolved per clause | `druid_nature_magician` | mechanics-backed / unset | — | unassigned | Unreviewed |
| subclass | 3 | Circle of the Land Spells | p.46 | — | absent | — | unassigned | Unreviewed (absent) |
| subclass | 3 | Land’s Aid | p.46 | — | absent | — | unassigned | Unreviewed (absent) |
| subclass | 6 | Natural Recovery | p.46 | — | absent | — | unassigned | Unreviewed (absent) |
| subclass | 10 | Nature’s Ward | p.46 | — | absent | — | unassigned | Unreviewed (absent) |
| subclass | 14 | Nature’s Sanctuary | p.46 | — | absent | — | unassigned | Unreviewed (absent) |

# Spell materials, hands and focus (CXM-10)

How a cast decides whether its Material component is covered. Code:
`Inventory.spell_material_requirement`, `has_required_spell_component`,
`required_spell_component_instance` and `_is_compatible_spellcasting_focus`
in [inventory.gd](../../src/characters/inventory.gd). Normal casts, ritual
casts, room casts and Ready all call the same check.

## Focus and pouch

- An item is a focus when it declares `"spellcasting_focus_kind"` (`arcane`,
  `druidic`, `holy`, `musical_instrument`). Only weapon, tool, wand, staff and
  rod items may declare one; the loader refuses it on anything else.
- A class accepts kinds through `"spellcasting_focus_kinds"`: Sorcerer,
  Warlock, Wizard `arcane`; Druid, Ranger `druidic`; Cleric, Paladin `holy`;
  Bard `musical_instrument`.
- An item with `"component_pouch": true` works for any caster.
- No item or class IDs are checked in code. A renamed item with the same
  declaration works the same way.
- A carried focus or pouch needs a free hand. A weapon focus (a focus
  Quarterstaff) counts only while held, never from the backpack. A focus equipped in the Weapon
  or Off-hand slot (for example `druidic_focus_quarterstaff`) is held: that hand
  covers the Material and Somatic parts. Allowing Somatic-only spells through
  a held focus is a house rule, not SRD.

## Spell material fields

| Field | Meaning |
|---|---|
| `material_component_item_id` | The exact item (legacy single form; `consumed_material_item_id` is read too) |
| `material_component_item_ids` | Any one of these items qualifies (Clairvoyance horn or eye, Bless's Holy Symbol forms) |
| `material_component_cost` | Minimum worth in GP; fractional values work (Detect Thoughts' 1 CP is `0.01`) |
| `material_component_consumed` | The cast destroys the exact copy |
| `material_component_exact` | No cost and not consumed, but a pouch or focus still can't stand in |
| `material_component_role` | `held` (default; needs a hand) or `worn` (must be an equipped ring/worn copy; needs no hand) |

A pouch or focus substitutes only when the spell has no cost, doesn't consume
the material, isn't marked exact and isn't worn
(`Inventory.material_is_substitutable`). Wild Shape casting and Subtle Spell
read the same rule.

An item's worth is `material_worth_gp` when it has one, otherwise its `value`.
Use `material_worth_gp` when the shop price differs from what the material is
worth (the Gentle Repose copper packet costs 1 GP but holds 2 CP).

When several items qualify, the cast names and consumes the definition of the
copy it actually matched.

## Weapon-kind spells

`required_weapon_kinds` on a spell (Shillelagh: `["club", "quarterstaff"]`)
checks the held weapon's `weapon_kind`, so a focus Quarterstaff qualifies.
True Strike still checks for any proficient weapon worth at least 1 CP.

## Limits

- Warding Bond: only the caster's worn ring is checked. The target's ring and
  the check for the whole duration wait until Warding Bond is castable.
- Clairvoyance accepts either form. Matching the form to the chosen sense
  waits until the spell is castable.
- These spells now have their material data but still aren't castable:
  Warding Bond, Clairvoyance, Augury, Detect Thoughts, Illusory Script, Arcane
  Lock, Continual Flame, Glyph of Warding, Magic Circle, Magic Mouth and
  Nondetection.
- New material items are loaded but not stocked in shops (catalog promotion
  is CXM-70). Weights the SRD doesn't give are left unknown.
- Ready payment uses the same gate and the existing once-only payment. This
  slice didn't add a new full Ready-flow check.

Checks: [cxm10_checks.gd](../../src/cxm10_checks.gd).

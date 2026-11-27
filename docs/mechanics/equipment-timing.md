# Armor donning and doffing (S-252)

The local-room equipment controls report campaign time for armor changes:

| Armor | Don | Doff |
|---|---:|---:|
| Light | 1 minute | 1 minute |
| Medium | 5 minutes | 1 minute |
| Heavy | 10 minutes | 5 minutes |

Replacing armor includes doffing the old armor and donning the new armor.
Combat equipment controls refuse to don Medium or Heavy armor. The Shield
control in combat spends the character's Action; outside combat its one-action
don/doff is represented as six seconds. Armor class updates only after the
equipment change succeeds.

## Worn armor and base AC choice (CXM-07)

Worn armor reads `strength_requirement` and `stealth_disadvantage` from the
item. Strength below the requirement reduces Speed by 10 feet. Wearing armor
without its category training imposes Disadvantage on Strength and Dexterity
D20 Tests and prevents new casts before payment. Shield training gates its AC
bonus separately. Chain Mail, Splint and Plate declare Strength requirements.

The room mode controls and combat Features menu offer a free base AC choice when
multiple formulas are legal. Automatic uses the highest live formula. If the selected
source is temporarily ineligible, Automatic takes effect until that source
returns. A source that is gone is cleared when saving. Additions contribute to
total AC before Barkskin applies its floor. See the
[verified scope](../planning/vocabulary-slices.md#worn-penalties-and-legal-base-ac).

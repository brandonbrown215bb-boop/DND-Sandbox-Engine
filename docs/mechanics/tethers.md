# Character- and object-anchored restraint tethers

Shared spells use `bind_tether` to bind individually selected creatures to an
anchor. Character anchors require `concentration: true`; object anchors use the
spell's declared duration without requiring a living caster or concentration.
Use the ordinary `base_targets`/upcast target controls; the selected count is
capped by the tether's `capacity` (1–4) before payment. Capacity is a maximum,
not an instruction to cast again for each victim.

```json
{
  "type": "bind_tether",
  "condition": "restrained",
  "range_hexes": 3,
  "escape": ["STR", "DEX"],
  "capacity": 2,
  "on_failed_save": true,
  "rescue": ["STR"],
  "hp": 5
}
```

`range_hexes` is 1–30. `escape` declares Strength/Athletics and/or
Dexterity/Acrobatics checks against the original cast's save DC. Optional
`rescue` declares those same choices for another creature; optional `hp`
(1–100) permits its melee weapon/attack damage to cut the tether. A victim
escapes for itself; the anchor cannot rescue its own victim.

One cast pays once and makes an independent initial save for each selected
recipient. Failed recipients retain distinct relations beneath the original
source. Successful saves and condition immunity create no relation. Each
relation retains its victim kind/ID, Character anchor ID, range, escape checks,
DC and remaining tether HP. Conditions and effect timers still use the parent
cast source, with its original concentration lifetime.

`Character.tethers` maps relation IDs to records. Group records carry
`source_id`; their key includes the parent, victim kind and stable victim ID.
Existing source-keyed single-recipient save records remain readable. No save
migration or new checkpoint is introduced.

An effect may instead declare `"anchor": "object"`. It uses the same selected
creature targets and capacity. For each failed save, the room binds that victim
to the nearest live object on the same plane and within `range_hexes`; ties use
the stable object ID. No eligible object means that recipient gets no tether.
The room object keeps the exact relation under `tethers`, including the victim,
caster/source attribution, stable anchor ID, current position, plane, HP, DC,
escape choices and optional relation HP. Object anchors do not require
concentration and do not get removed when the caster falls or ends another
concentration. Their condition source still follows the spell's declared
duration.

Room Escape, Rescue and Cut controls use the same exact relation keys for both
anchor kinds. Moving an object uses its existing room record; only relations
that become out of range or cross planes snap. Object damage updates its HP and
immediately releases the relations on that destroyed object. Rescue checks and
melee cuts affect only the selected relation and preserve unrelated conditions.
The room and party checkpoint validators cross-check each object relation
against its exact victim source. Old room objects and Character tether records
remain valid without migration.

Combat anchor selection and range release read live encounter positions, even
when the room checkpoint still has an earlier position. Checkpoint validation
uses the complete world ledger, rejects missing/foreign/duplicated anchors and
requires whole-number relation HP, DC and range before replacing the session.

`TetherRules.binding()` exposes both `source` (parent) and `relation` (exact
selection). Escape/rescue accept that relation key and return `source_id` and
`relation_id` separately. An omitted selection works only for one eligible
relation. A group parent ID, wrong victim, or stale relation refuses before a
roll, damage or payment. Combat chooses the victim through the existing hex
controls, then offers exact relations when ambiguous; rescue also offers its
eligible check/cut routes. Room Escape/Rescue/Cut buttons use the same keys.
Open choices recheck their captured actor, victim and selected relation.

Escape, rescue, cutting, range breaks and recipient-source loss release only
the affected relation. Siblings retain their HP, condition and remaining time.
Ending concentration or removing the parent source from the caster removes
the remaining group; repeated cleanup cannot repeat recipient end effects.
Encounter-only monster relations end with the encounter while persistent
Character siblings can continue to the existing checkpoint. Save validation
checks each persistent relation against its exact victim's original source;
restore rebuilds references without casting, repaying or reapplying effects.

Room casting still uses its existing single-recipient cast entry point; the
multi-recipient casting control is the combat host. Object anchors use the
existing room object movement and damage controls.
The [slice registry](../planning/vocabulary-slices.md#character-tether-groups)
owns the verified boundary and checks.


## Physical grips in combat

The Attack chooser offers Unarmed Damage, Grapple, Shove Prone and Shove 5 feet
against an adjacent enemy. Grapple and Shove replace one strike and force a
Strength or Dexterity save against 8 + proficiency + the attacker's Strength
modifier. Martial Arts can use Dexterity. Grapple requires a free hand and
counts hands already holding grips. Both controls cap targets at one size
larger.

Each captor grants Grappled under its own source. The victim has Speed 0 and
rolls attacks against other creatures with Disadvantage. The captor can
release a grip from its own hex. A victim can spend its Action on a chosen
grip, using Athletics or Acrobatics against the original DC. Incapacity,
separation and encounter exit release the affected grips. On ordinary movement
a captor pulls an adjacent victim into the vacated combat hex. A blocked pull
refuses the step and keeps the grip, positions and movement allowance. A legal
pull costs one extra foot per foot unless the victim is Tiny or at least two
sizes smaller. The pulled creature neither makes an Opportunity Attack against
its captor for that step nor provokes one by being pulled. A stationary enemy
can react if the captor leaves its reach and the usual conditions are met.
When holding two creatures, some turns around them need one-hex clicks so the
next move can use their updated positions.

Authored monster hit riders can declare a `grip_on_hit` effect with `dc`,
`reach` in hexes, `maximum_size`, `body_part` and optional `restrained`.
Save-only actor actions can declare the same fields in `grip`. An occupied
body part can act against its current victim. Releasing the grip frees the
body part and removes any associated Restrained condition. Giant Frog and
Crocodile use hit riders. Constrictor Snake uses a save-only action.

Martial Arts and Flurry of Blows choose separately for each Unarmed Strike.
Grappler is available to qualifying level-four characters with a Strength
or Dexterity increase. It can offer Grapple after an Unarmed hit in the
owner's Attack action once per turn, grants Advantage against the creature
the character holds and removes the drag surcharge for targets of the same
size or smaller. The feat declares these benefits as `grip_benefits`.

## Equipment bindings

Use Rope or Net from the combat feature picker and select a creature.
Rope takes a Utilize Action and a DC 10 Dexterity (Sleight of Hand) check
to knot it. An unwilling creature needs to be Grappled, Incapacitated or
Restrained. An allied player can agree to be bound. The victim can use
DC 15 Dexterity (Acrobatics) to escape or DC 20 Strength (Athletics) to
break the Rope.

A Net replaces one strike in the Attack action against a visible creature
within 15 feet. The target makes a Dexterity save against 8 + the thrower's
Dexterity modifier + proficiency. Huge or larger creatures automatically
succeed. The victim or an adjacent helper can use an Action and a DC 10
Strength (Athletics) check to free the victim. An attack can destroy the Net
at AC 10 and 5 HP. It is immune to bludgeoning, poison and psychic damage.
Giant Spider Web uses its Dexterity save and recharge pool to create a
destructible restraint with its own damage immunities and fire vulnerability.

Click the victim's hex with no attack selected to open the binding's escape,
rescue or cut choices. Room controls offer the same checks after combat. A
released, undamaged item drops at the victim. The item copy and its remaining
HP travel with the restrained character until release or destruction. Allowed
checkpoints verify the exact item and condition in both directions and reject
duplicate copy ownership. Combat grips end at encounter exit. The existing
save rules permit saves at safe checkpoints outside active combat.

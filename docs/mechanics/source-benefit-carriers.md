# Exact source benefit carriers

Batch L accepts S-049/S-050 as VS-59/60 after independent source/evidence review
and bounded repairs. It supplies a common projection for fixed additive AC and
walking speed benefits; see the [slice registry](../planning/vocabulary-slices.md).

## Payload and hosts

The same payload works on three carriers:

```json
[{"stat": "AC", "amount": 2}, {"stat": "speed", "amount": 1}]
```

Amounts are integral JSON numbers from 1 through 10. Speed uses existing hex
units (one hex is five feet). Only `AC` and `speed` are supported; each stat may
occur once. Extra fields and malformed values refuse at content loading.

- An equippable item declares `source_benefits` with this array. Its existing
  exact copy identity is the source. Only equipped copies project benefits;
  an item requiring attunement also requires that copy's actual attunement to
  the actor. Backpack ownership alone grants nothing.
- A passive class feature, or a feature-choice option's `effects`, contains
  `{"type":"source_benefits","benefits":[...]}`. Only one such payload is
  allowed per feature/option. The source is the actor's feature entitlement,
  or exact selected option occurrence (actor, feature, option, choice index).
  Replacing the option ends that occurrence. Remaining occurrences retain
  their identities; reselecting the same entitlement is not a new timed grant.
- A shared spell declares one flat
  `{"type":"grant_source_benefits","benefits":[...]}` effect, `target` in
  `["self", "single", "single_ally", "multi"]`, automatic delivery and
  `duration_seconds` (1–86400). Benefits may declare `upcast_amount` and
  `base_slot_level`, captured at cast time on the recipient's `spell_effects`
  record. Both ordinary and concentration casts use the existing
  `spell:<caster>:<serial>` source. Ordered steps, damage, attack/save
  delivery, gates, repeat saves and additional effects remain unavailable for
  this carrier host.

`SourceBenefitRules.query(character)` returns separate plain receipts containing
owner, recipient, carrier kind, exact source, definition and payload. Querying
does not acquire anything, charge resources, allocate identities or roll dice.
`Character.get_ac()` and walking `get_speed()` sum the eligible additions.
Barkskin's floor applies to the resulting total AC. This
operation explicitly adds all independent authored sources, including identical
definitions. It does not implement named spell nonstacking or general stacking
policies. Authors must not treat it as certification of those rules.

## Actual controls and cleanup

Class Progression's existing Choose/Replace controls own progression changes.
It also shows exact-copy Equip/Stow controls for items carrying these benefits,
outside combat. Inventory ownership, slot, curse and backpack-capacity checks
remain authoritative. Failed or stale equipment controls change nothing.
Transfers retain copy identity; only its currently equipped owner can benefit.
Destruction and stowing remove that copy's projection without touching siblings.

The normal combat spell picker and cast path own Action/slot expenditure and
cast creation. Each live cast gets its own Dismiss entry in the feature menu.
The command revalidates that the active actor owns that exact live self-cast;
an item/progression source or stale cast cannot be dismissed through this route.
Dismissal costs no additional Action/slot. A concentration carrier also clears
its matching concentration through the existing owner. Expiry and concentration
loss use ordinary SpellEffects cleanup and the campaign clock. Each cast keeps
its original independent remaining duration. Current-turn movement follows speed
changes without refunding distance already spent, even when removal exhausts the
remaining allowance before a later gain. This turn state is never serialized.

## Checkpoints

Items reuse saved copy records; progression reuses validated saved feature
choices. Their additive projections are derived, never permanently written into
base AC/speed, and reconstruction does not replay acquisition. Cast records save
the payload on the existing timed spell record. Preflight checks both player and
party DTO paths before live state replacement: payload must equal the loaded
definition, caster must be the recipient, duration cannot exceed the authored
duration, concentration must match the same spell/caster and a concentration
record (an ordinary sibling is insufficient), and the exact source must refer to an already
allocated positive cast serial. The normal spell-effect and inventory validators
still own their remaining invariants.

No new save namespace, migration or saving boundary is introduced. Legacy saves
remain untouched. Fresh-process checks must verify identities, remaining time,
quantities and malformed-load refusal; helper-only reconstruction is insufficient.

## Modes, forms and exact item state

`mode_choice` and `rule_upgrade` reconstruct ownership from the saved class and
subclass at the character's class level. Rest/activation choices, added modes,
exclusive alternatives and event windows retain their existing identities on
reload. Species, species-granted feats and exact equipped item copies also
acquire these feature types through `OwnedFeatureSources`. Items requiring
attunement grant them only to their attuned owner. Chosen Origin feats and feats
taken instead of an earned Ability Score Improvement also supply these features.
`FeatRules` accepts `category` (`origin`, `general`, `fighting_style`, `epic_boon`),
boolean `repeatable`, and `prerequisite` with `level` and/or `abilities_any`.
Unsupported prerequisites fail loading; repeatable feats cannot own mode/upgrade
features because their feature IDs would collide. Live choices require permanent
ability scores, a qualifying category and an unused entitlement. Saves validate
known choices, entitlement, level, permanent ability prerequisites and duplicate
policy before replacing the session. Legacy saves may omit `origin_feat`.

The creation Equipment step offers an Origin picker when qualifying content is
loaded; the sheet offers Take feat instead for a pending improvement. Backgrounds now
grant their fixed Origin feat. Loaded feats are Alert, Magic Initiate, Savage
Attacker and Skilled; General and Fighting Style feats are not loaded yet. Feat ability gains,
class/feature prerequisites, Fighting Style grants and the level-19 alternative
feat path remain unfinished. Stage SRD candidates separately until their complete
rules and grant routes work; do not load empty feat shells into the game.

The combat HUD feature list offers Activate, Choose/Change/Switch mode and Choose
upgrade when legal, including modes from class, species, feats and exact copies.
It shows uses/time and disabled merged/suppressed copies. Popup cancellation,
supersession, an owner change (including away and back), and changed offer state
refuse before expenditure. Activation refuses Incapacitated and implied conditions
before spending uses. Already-active reselect/switch retains the existing rule
semantics. Upgrade alternatives require the parent power to be inactive. Current
activation modes may declare `costs: {activate?, reselect?, switch?}`. Each cost
is `action`, `bonus_action`, `magic` or `none`; an omitted act stays free.
`reaction` is allowed for a switch only through its declared
[reaction trigger](created-actors-and-placement.md#declared-reaction-triggers).
Reselect needs `allow_reselect`, switch needs `switch_events`, and rest modes
cannot declare costs. Combat pays from the existing owner budget only after
the act succeeds, once; cancelled, stale, wrong-turn, incapacitated and
unaffordable attempts spend neither action nor use. Reselect/switch retain the
parent use and deadline. Magic costs cannot use Action Surge's extra action.

The local room panel offers the same mode controls outside combat. It spends
uses once without a combat action budget. Optional
`activation_seconds: {activate?, reselect?, switch?}` declares whole seconds
(1–86400); otherwise a costed act reports six seconds, a free act zero.
The panel and receipt expose this time with `time_advanced: false`; campaign
time does not advance yet. Overworld/sheet panels, group recipient selection
and end-early controls remain unfinished.

Item pools and upgrade options belong to the exact copy. Unequipping or
transferring it stamps its remaining uses and remembered option on its record;
reacquisition and reload restore those values without replaying acquisition.
Suppression and form merging disable benefits and activation, while expiry,
end conditions and stored capacity still use the owned upgraded rule. Two
identical copies have separate pools; the same definition's same power grants
its benefits once, with copies considered in sorted identity order.

Item activation modes may declare `uses_per: "dawn"`. Campaign day boundaries
refill carried copies, container contents, attached children, copies in saved
rooms and exact copies stored in item-projection records. A projected copy uses
its remembered upgrade capacity and keeps the refill through save/load and return;
it does not count as equipped. Optional `recharge_while: "equipped"` or `"attuned"` checks that specific
condition: equipped does not imply attuned. Suppression/merging alone does not
block recharge. Equipped item powers recovering on a rest also use their owned
upgraded capacity. Unheld copies refill their record stamp using their remembered
upgrade option. Rest choices cannot declare `recharge_while`. Mid-combat dropped
copies are not visited until returned to a room or inventory; there is no
separate sunrise clock.

An `actor_projection` with `equipment: ["dropped"]` moves removable equipped
copies to ground records at the actor's actual room/combat position. It does not
need backpack space. All selected copies and their destinations validate before
casting costs, removal or form changes. Exact identity, nested contents,
attachments, charges, attunement/curse state and source stamps travel with each
copy. Blocked cursed copies stay worn; allowed removal uses normal lingering
curse and linked-copy loss hooks. The selected batch leaves inventory together
before those hooks run, so one departure cannot destroy another selected copy.

Room drops use the same placement payload as `LocalRoomRules.place`; several
copies can share the actor's cell. Combat uses its live ground ledger and captures
surviving copies into the encounter's room before the next allowed checkpoint.
Encounters without a persistent room refuse a nonempty equipment drop before
payment. Reversion never creates, equips or reclaims dropped copies, including
copies picked up by someone else or destroyed while the form was active.
Destroying a dropped host spills its exact cargo and attached parts in place;
the destroyed host itself cannot be picked up or recreated. Ground checkpoints
validate nested cargo/attachments and count their IDs across world and inventory
owners. Weight-limited container spills retain all copies, including more than
100 children.
Merged and worn policies keep their existing behavior.
The projection records whether it actually supplied the current Temporary HP;
damage preserves that ownership, while an accepted replacement (including an
equal amount) transfers it. Reversion removes only the projection's own HP.
Self concentration retains a source record without a strong self-reference.

An item's `projection` preserves its exact identity across transfers. Projected
copies and their children use the ordinary state, serial and global ownership
checks, including both player and party checkpoint representations. Active
`active_time` copies must be paused before stowing, attaching or projecting;
storage cannot silently freeze an active budget. Work must also be stopped
before attachment or projection. Losing a work copy, or a participant resting,
applies its `work.on_interrupt` keep/reset policy immediately. Rest duration
does not count as work. Each participant can work on one job at a time; both
party and player-only checkpoints enforce that limit. Work's existing item-only and party-membership limits
remain; it does not check helpers' spatial co-location.

Regressions live in `src/stack_repair_checks.gd`. The
[slice registry](../planning/vocabulary-slices.md#accepted-bounded-batches)
records acceptance of the reviewed, repaired and merged implementations and their
remaining limits. These fixture-backed repairs do not convert catalog content or
complete the remaining clauses.

## Limits

This adds no catalog conversion, monster/other-recipient cast host, arbitrary
benefit operations, source-owned resource acquisition, permanent proficiency
ledger, general cast permission, aura or stacking policy. Form projections retain
their existing early-return policy; this slice does not claim item/benefit
retention during Wild Shape. Duration upgrades such as Extended Spell are not
offered for fixed-duration carriers; captured duration upgrades need separate work.
Broader item effects and source dependencies remain
separate work. Neutral and renamed fixtures live in `data/fixtures/batch_l/`.

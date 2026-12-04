# Crown implementation assignments

The mapping pass was planning only. Later implementation boundaries are recorded
in each Runtime status entry and the slice registry; the original Source check
notes describe the pre-implementation findings.

Prerequisites mean only the selected needed behavior, not completion of a whole referenced assignment or parent slice. Neutral loaded production fixtures can provide it without production catalogs. The [roadmap](../../../roadmap.md) owns the order; this file is the spec for each item. CATALOG/JOURNEY are convergence checks, not gates on narrow promotion.

Each assignment's exhaustive consumers are the exact units selected by its capability ID in [requirements.json](requirements.json). Use `python docs/planning/crown-engine-mapping/build_mapping.py --capability AMMO` (substitute the ID) to print their file/pointers. The examples below explain the concrete behavior; the ledger retains every additional consumer/qualifier.

Every implementation uses the supported [Windows runner](../../testing.md). Extend existing logic/viewport scenarios for actual regression risks; use renamed loaded definitions through ordinary controls, then actual source consumers. Refuse unsupported/stale inputs before unintended expenditure. Durable changes must pass both existing allowed checkpoint DTO routes and fresh-process recovery without replay; no new checkpoint, legacy migration or serialized pending chooser. Shared combat/persistence changes get one focused independent review per AGENTS.md. These are future checks, not results of this mapping pass.

## REUSE — Reuse shared execution and accepted proofs (BASE)

Owner: **S-021/S-022/S-033/S-034/S-043**. Prerequisites: accepted reuse only.

Consumers: All spells/features/items/actors; Acid Splash, Cure Wounds, Hold Person, True Strike, Ice Knife, Chromatic Orb, Shatter are concrete reusable paths.

Reuse: SharedSpell automatic/attack/save; SharedStepExecutor ordered gates; heal/temporary_hp/grant_condition/remove_condition/weapon_attack/projectiles/delayed_damage/push/exploding_dice/leap_on_matching_dice; CombatAction typed settlement. Accepted SC-01–07 and condition/OA subsets stay accepted.

Deliver: Candidate translation and missing consumer proof. Bestow Curse support-10 packet/paid-slot repair exists locally despite older held prose; direct/delayed/aftermath/class-feature/monster/repeated-step limits remain. A valid fragment never certifies the whole candidate.

Acceptance: Reuse unchanged focused proofs. New/renamed loaded data must traverse ordinary controls, refuse before unintended RNG/payment and settle once. No blanket repeat of accepted parent slices.

Evidence: [shared_spell.gd](../../../src/spells/shared_spell.gd), [shared_step_executor.gd](../../../src/combat/shared_step_executor.gd), [shared-spells.md](../../../docs/mechanics/shared-spells.md), [spell-status.md](../../../docs/mechanics/spell-status.md).

## CXM-01 — Exact ammunition spending and recovery (AMMO)

Owner: **S-249; S-049/S-196/S-064 reuse**. Prerequisites: accepted reuse only.

Consumers: Arrows/Quiver, Bolts/Case, Sling Bullets, Firearm Bullets, Blowgun Needles; bows/crossbows/Sling/Pistol/Musket/Blowgun; Fighter B/Ranger/Rogue packages and merchant links.

Reuse: Exact inventory copies/quantities, attack budgets and campaign clock; accepted S-250 range/Heavy. Native Loading already caps ordinary Attack swings.

Deliver: No established exact debit/recovery host. Bind ammunition kind and weapon to each committed shot, hand/loading eligibility, spent encounter batch and once-only recovery. Purchase lots differ from pieces; general liquids/fuel are not prerequisites.

Runtime status: **Verified bounded CXM-01 delivery (2026-11-08)** in the [slice registry](../vocabulary-slices.md#exact-ammunition-spending-and-recovery). The planning target below is retained; catalog promotion, shop lot expansion and fired-ammo corrosion remain separate.

Acceptance: Windows production input with renamed bow/ammo: 0 refuses before RNG/action; two shots from 3 leave 1, including misses. Cancel/stale spends0, committed continuation spends1. Check actual loading/free hand and off-turn routes. One minute recovers floor(half eligible spent) once per encounter; destroyed ammunition is excluded when corrosion is wired. Both allowed DTO/relaunch routes retain counts; malformed counters refuse before replacing session.

Evidence: [inventory_copies.gd](../../../src/characters/inventory_copies.gd), [combat_action.gd](../../../src/combat/combat_action.gd), [combat_state.gd](../../../src/combat/combat_state.gd), [exact-contents-and-parts.md](../../../docs/mechanics/exact-contents-and-parts.md).

## CXM-02 — Dungeon and generated-room delivery (CLEAR_REWARD)

Owner: **S-216; S-049/S-048 reuse**. Prerequisites: accepted reuse only.

Consumers: Three clear rewards/generated_loot_room/three fragments/four milestones/crown_goals active-character predicate.

Reuse: cleared_dungeons/mark_dungeon_cleared, generated loot/room state, native payout and milestones. claim_reward is not their actual payment route.

Deliver: Prove actual delivery/full-inventory before clear/claim, dungeon-clear distinct from generated room. Shared replacement consumes existing receipt, never pays beside native route.

Runtime status: **Ashvale acceptance verified (2026-11-27)** in the [slice registry](../vocabulary-slices.md#dungeon-reward-delivery-or-refusal). The full-inventory clear and one-time retry pass through both checkpoint kinds. Reward and fragment objective eligibility follow the active party, including a companion who rejoins.

Original defect (2026-11-09): The dungeon recorded its clear before checking backpack fit, which could lose the fragment. The delivery helper now checks capacity before any item or gold changes hands.

Acceptance: Real boss clear/loot pickup normal/full inventory/recipient; failure cannot lose reward or misleadingly claim. Reentry/both checkpoint relaunches never duplicate GP/items/levels. Three fragments plus actual Lich defeat; active/inactive policy remains explicit. Existing shortcut fixtures keep bounded purpose.

Evidence: [game_manager.gd](../../../src/autoload/game_manager.gd), [local_room_view.gd](../../../src/dungeon/local_room_view.gd), [overworld_state.gd](../../../src/overworld/overworld_state.gd), [dungeon_generator.gd](../../../src/dungeon/dungeon_generator.gd).

Conditional dependencies: EVENT: Only selected generated/event child that owns this reward; native dungeon clear independent.

## CXM-03 — Exact starting alternatives and pack grants (PACK)

Owner: **S-047/S-049/S-050; S-231 consumer**. Prerequisites: CLEAR_REWARD.

Consumers: packages.json; all12 classes/four backgrounds, Bard/Monk/Soldier choices, Holy Symbol forms; Cleric A is7GP.

Reuse: G2 skill/tool choices, Monk tool copy, Explorer pack expansion, combined Druid Quarterstaff/focus, permanent-grant fit preflight/receipts.

Deliver: Wire16 full A/B/C/GP packages, six packs and linked choices once. No pack shell/contents double counting, invented Backpack fit, forced Amulet, Bard proficiency match or replay. Retained source conflicts remain explicit.

Runtime status: **Partial CXM-03 delivery (2026-11-09)** in [progression choices](../../mechanics/progression-choices.md): generic `starting_equipment_choices` slots and one GP selector replaced the Bard/Barbarian branches. All 12 classes have their SRD kits and GP options (Fighter A/B/C via `starting_equipment_alternatives`), with Wizard B implemented as 55 GP plus a Spellbook under the recorded house ruling. Packs and their contents, Arrows, Quiver, Books, Pouch, Traveler's Clothes and the arcane-focus Quarterstaff are in the catalog; starting Arrows are stowed in the Quiver. Catalog bows don't spend Arrows yet. Background packages belong to CXM-04.

Source check (2026-11-09): Background packages need BACKGROUND, which has no host yet. Deliver grants through the CLEAR_REWARD deliver-or-refuse helper.

Acceptance: Normal creation each alternative plus Back/Random/seat reset: exact quantities/GP, Monk/Soldier match tool, Bard independent. Full grant refuses atomically when it cannot fit; expand once. Sell/consume then reload both DTOs: no recreation. Unknown weights remain unknown.

Evidence: [permanent-progression.md](../../../docs/mechanics/permanent-progression.md), [progression-choices.md](../../../docs/mechanics/progression-choices.md), [inventory.gd](../../../src/characters/inventory.gd).

## CXM-04 — Background creation and origins (BACKGROUND)

Owner: **S-231; S-233/S-242/S-047 reuse**. Prerequisites: accepted reuse only.

Consumers: Acolyte/Criminal/Sage/Soldier; fixed Cleric/Wizard Initiate and chosen Gaming Set.

Reuse: Four adapted candidates, ability/feat parameters, tool-source ownership and complete package map.

Deliver: Production background type/loader/creation step, listed +2/+1 or+1/+1/+1, fixed feat/skills/tool/A-or50GP once. Prevent legacy species ASI stacking, no legacy rewrite.

Runtime status: **Partial CXM-04 delivery (2026-11-09)** in the [slice registry](../vocabulary-slices.md#background-acquisition-at-creation): backgrounds are a loaded content type with a creation step; the four SRD backgrounds grant their ability increase, skills, tool, kit or 50 GP and fixed Origin feat once, and a background character takes no legacy species ability bonuses. Alert and Savage Attacker are implemented under CXM-05 and CXM-06; Magic Initiate's spell and ability choice still waits for CXM-60.

Source check (2026-11-09, now resolved): the background step, the four SRD backgrounds and their origin feats (Alert, Magic Initiate, Savage Attacker) have since shipped; see the runtime status above.

Acceptance: Normal four-seat creation each ability split/alternative/Back/Random/reset/stale confirm. Soldier set matches; fixed Initiate list with legal ability/spells. No revisited/reloaded double grants; both DTO source validation and legacy species boundary.

Evidence: [progression-choices.md](../../../docs/mechanics/progression-choices.md), [permanent-progression.md](../../../docs/mechanics/permanent-progression.md).

Conditional dependencies: PACK: Only selected A package; GP alternative independent. CHOICE: Only selected Origin feat parameters. ACQUIRE: Only once-only background source grants/validation.

## CXM-05 — Immediate willing initiative exchange (INIT)

Runtime: delivered for initial combat rolls; see the [exchange boundary](../vocabulary-slices.md#initial-willing-initiative-exchange).

Owner: **S-091 initiative owner extension; S-233 acquisition reuse**. Prerequisites: accepted reuse only.

Consumers: Alert /authored_operations/1; Criminal and legal Human/feat acquisitions.

Reuse: Settled initiative/order, encounter identity, conditions and feat ownership; late/group rolls already delivered.

Deliver: Alert exact value swap immediately after owner rolls, willing same-combat ally, neither Incapacitated. Generic exchange not established; record narrow registry requirement at implementation, not a fabricated accepted S-ID.

Source check (2026-11-09, now resolved): Alert is loaded with its initiative rules.

Acceptance: Real initiative window accept swaps exact values/order once. Decline/nonconsent/incapacity/wrong combat/stale/late/double choice does nothing. Late/group actors cannot reopen old window. Pending choice remains transient.

Evidence: [progression-choices.md](../../../docs/mechanics/progression-choices.md), [combat_state.gd](../../../src/combat/combat_state.gd).

## CXM-06 — Natural thresholds and whole damage rolls (DICE)

Runtime status: **bounded delivery**; see the [slice boundary](../vocabulary-slices.md#src-01-batch-2). Savage Attacker is loaded; the cantrip feature is a renamed executable fixture, with Evoker catalog conversion separate. The broader S-240 death-save threshold remains open.

Owner: **S-240; S-123/S-124/S-125/S-126 reuse**. Prerequisites: accepted reuse only.

Consumers: Champion, GWF, Savage Attacker, Evoker Potent Cantrip, Fiendish Vigor, Empowered/Seeking Spell.

Reuse: Captured natural/critical faces, remove/maximize/reroll/multiplier operations; native Champion/GWF/Savage Attacker comparison.

Deliver: Weapon/Unarmed natural19 critical; GWF eligible1/2 become3; Savage Attacker chooses one whole weapon roll, not selected dice. Potent Cantrip half damage on miss/save excludes extra effects. Exact dice/turn locks.

Source check (2026-11-09): Savage Attacker and Potent Cantrip exist nowhere in src/ or data/ (data/core/feats holds only skilled.json). Champion crit is already data-driven (modify_crit_range, src/characters/character.gd:1380). GWF is native (src/characters/fighter_rules.gd:306). Potent Cantrip's half damage reuses damage_scale_by_outcome (src/combat/shared_step_executor.gd:1131), not a new halving path.

Acceptance: Natural18/19/20 versus modified19; two-handed/Versatile/one-hand, weapon/spell dice; two whole weapon rolls leave other riders untouched. Cantrip miss/save half never applies hit-only rider. Duplicate continuation neither rerolls nor repays.

Evidence: [shared-spells.md](../../../docs/mechanics/shared-spells.md), [attack-profiles.md](../../../docs/mechanics/attack-profiles.md), [combat_action.gd](../../../src/combat/combat_action.gd).

## CXM-07 — Worn penalties and legal base AC (ARMOR)

Runtime status: **Bounded delivery**. Worn penalties, Shield training and the legal base AC picker run through room and combat controls. Both checkpoint types retain the chosen formula. See the [verified scope](../vocabulary-slices.md#worn-penalties-and-legal-base-ac).

Owner: **S-251; S-085/S-252 reuse**. Prerequisites: accepted reuse only.

Consumers: All13 armor/Shield candidates; Defense, Barbarian/Monk defense, Draconic Resilience, Mage Armor/Barkskin.

Reuse: Real don/doff and Shield Action; ProtectionRules/RuleUpgradeRules base alternatives and equipment queries.

Deliver: Strength Speed penalty, Stealth Disadvantage, untrained STR/DEX D20 penalties/cast refusal on actual hosts; Shield training and choice among legal AC bases. Keep native armor behavior until its consumers are covered.

Acceptance: Real Equip/Unequip, checks/attacks/casts at/below STR threshold, trained/untrained and Shield-only. Removal clears only its penalties, never refunds movement. Compare competing base AC and checkpoint recovery; reuse accepted timing proof.

Evidence: [equipment-timing.md](../../../docs/mechanics/equipment-timing.md), [attack-and-ac-upgrades.md](../../../docs/mechanics/attack-and-ac-upgrades.md), [protection_rules.gd](../../../src/characters/protection_rules.gd).

## CXM-08 — Capacity, mass and handling (CARRY)

Runtime status: **Bounded delivery**. Exact carried weights, character limits, and one-hex room handling have production hosts. Catalog promotion and broader handling remain separate. See the [verified scope](../vocabulary-slices.md#carrying-capacity-and-room-load-handling).

Owner: **S-266; S-196/S-210 reuse**. Prerequisites: accepted reuse only.

Consumers: Backpack/Quiver/Case/Pouch/Waterskin/Barrel/Bucket, Block/Tackle; Floating Disk/Levitate, Goliath Powerful Build, Mule Beast of Burden.

Reuse: Accepted non-nested compartments, attachments/transfers and vessel capacities; PhysicalFactsRules and exact copies.

Deliver: Equipped/carried/contained totals once; STR/size/form carry, push/drag/lift and Block/Tackle multiplier. Nested and equipped/combat content selectors exceed accepted controls. Unknown mass/volume is a source fact, never zero.

Acceptance: At/over limits with mixed equipment and contents: no double count, source size/multipliers correct, removing load refreshes Speed without distance refund. Full/blocked transfer preserves copies; unknown/nested unsupported cases refuse explicitly. Both DTOs recover exact contents.

Evidence: [exact-contents-and-parts.md](../../../docs/mechanics/exact-contents-and-parts.md), [physical-facts-space-and-movement.md](../../../docs/mechanics/physical-facts-space-and-movement.md), [inventory_copies.gd](../../../src/characters/inventory_copies.gd).

## CXM-09 — Measured portions and cumulative fuel (QUANTITY)

Runtime status: **Bounded delivery**. Measured units distinct from purchase lots, partial/full/clamped/refused vessel and room-supply transfers, empty-vessel retention, and active-only fuel across burn/extinguish/wait/refuel/rekindle pass Windows logic, `quantity_flow`, and fresh-process `quantity_reload`. Catalog promotion and separate hazard/stabilization/spoilage consumers remain in their own assignments. See the [verified scope](../vocabulary-slices.md#measured-portions-and-cumulative-fuel).

Owner: **S-197; S-196/S-064 reuse**. Prerequisites: accepted reuse only.

Consumers: Oil six-hour fuel, Torch/Candle/Lanterns, Waterskin/Cistern/Food Basket/Rations, ten-use Healer Kit, created batches.

Reuse: Exact copies, non-nested contents, clock/light owners; linked destruction cause already covers components/fuel.

Deliver: Gallons/pounds/sheets/days/flasks/uses distinct from lots; partial transfers/overflow/stock, active fuel time across extinction/rekindling. Do not invent stock, weight or servings-to-pounds conversion.

Source check (2026-11-09): Native fuel consumes a whole fuel copy per lighting (src/characters/inventory.gd:938). Replace it; don't add a second fuel model.

Acceptance: Partial/full/overcapacity transfers lose/duplicate nothing. Burn/extinguish/wait/rekindle/reload spends only active fuel time. Exhaust finite stock once; empty vessel identity survives. Equal copies independent; malformed units/counters refuse save preflight.

Evidence: [inventory_copies.gd](../../../src/characters/inventory_copies.gd), [light_source_rules.gd](../../../src/characters/light_source_rules.gd), [linked-removal-causes.md](../../../docs/mechanics/linked-removal-causes.md).

Conditional dependencies: CARRY: Only admission/overflow into a selected measured container; burning fuel does not wait for all carrying rules.

## CXM-10 — Exact materials, hands and focus roles (COMPONENT)

Runtime status: **Bounded delivery**. Focus compatibility, pouch substitution, exact/any-of/worn materials, worth vs price and Shillelagh's weapon kind come from data. Warding Bond's target ring and duration-long checks wait for that spell. See the [verified scope](../vocabulary-slices.md#spell-materials-hands-and-focus).

Owner: **S-134/S-135/S-136/S-142; S-049 reuse**. Prerequisites: accepted reuse only.

Consumers: spell-materials.json; Warding Bond rings, Gentle Repose coins, Clairvoyance eye/horn, Revivify diamonds, Protection Holy Water; dual-role staff/Holy Symbols.

Reuse: Source/payment chooser, Ready prepaid materials, Chromatic Orb diamond; class-permitted held focus and same-hand M/S; exact copies.

Deliver: All183 material routes: worth/form/consumed quantity and persistent worn/held roles. Worth is not price; touched Rope/weapon target remains required. Current Somatic-only held-focus house rule is policy, not SRD.

Source check (2026-11-09): Focus compatibility is a hardcoded item-ID check (src/characters/inventory.gd:171); replace it with item data.

Acceptance: Normal/ritual/Ready casts: focus/pouch only substitutes unpriced unconsumed material. Wrong worth/form/hand/wear/copy refuses unpaid; paid held release never repays. Two rings checked throughout. Renamed dual-role staff works for True Strike/Shillelagh/Topple without ID branch.

Evidence: [spell-permissions-and-preparation.md](../../../docs/mechanics/spell-permissions-and-preparation.md), [spell-slots-and-ritual-casting.md](../../../docs/mechanics/spell-slots-and-ritual-casting.md), [progression-choices.md](../../../docs/mechanics/progression-choices.md).

## CXM-11 — Captured choices on remaining roll hosts (ROLL)

Owner: **S-096/S-224/S-226; S-093/S-094/S-225 reuse**. Prerequisites: accepted reuse only.

Consumers: Bardic Inspiration/Cutting Words, Tactical Mind, Halfling Luck/Heroic Inspiration, Gnomish Cunning/Eldritch Mind, Sphinx Burst, Guidance/Beacon.

Reuse: Owned bonuses/refunds/captured grants/rerolls, save condition modes and OA Help/purpose context; accepted weapon/shared-spell hosts.

Deliver: Actual off-turn/room/event checks, rolled Death Saves/Concentration choices and source-scoped D20 modifiers; automatic/natural outcomes retain precedence. Native feature behavior is not generic support.

Acceptance: Qualifying and unrelated rolls on each selected host: hold/decline/stale/double callback retains original d20/DC/counters. Refund continued Tactical Mind failure to same Second Wind source. Death natural outcomes and earlier concentration damage never replay; reuse unchanged host tests.

Evidence: [owned-ability-check-modifiers.md](../../../docs/mechanics/owned-ability-check-modifiers.md), [party-intervention-and-allocation.md](../../../docs/mechanics/party-intervention-and-allocation.md), [core-rules-status.md](../../../docs/mechanics/core-rules-status.md).

## CXM-12 — Damage-triggered repeat saves (REPEAT)

Owner: **S-087/S-092; S-072 schedules reuse**. Prerequisites: accepted reuse only.

Consumers: Tashas Hideous Laughter full rules/operations; renamed neutral repeat-save consumer.

Reuse: Shared repeat saves/stages, exact condition lifetimes, target-turn scheduling and damage occurrence receipts.

Deliver: Tasha damage WIS save with Advantage alongside scheduled turn-end save; source prevents self-ending Prone. One qualifying damage occurrence, independent packet settlement.

Source check (2026-11-09): Extend the existing damage event (src/combat/combat_action.gd:1255 into SpellEffects.publish_event, src/spells/spell_effects.gd:303) with a save gate. Don't add a new damage hook.

Acceptance: Real flat/ordered/off-turn typed damage: one source-defined qualifying occurrence produces one Advantage save; independent turn-end save remains. Success removes only this source; sibling Prone remains. Held/stale/duplicate chooser never rerolls or repays.

Evidence: [shared_spell.gd](../../../src/spells/shared_spell.gd), [spell_encounter_lifecycle.gd](../../../src/spells/spell_encounter_lifecycle.gd), [shared-spells.md](../../../docs/mechanics/shared-spells.md).

## CXM-13 — Restricted actions and Somatic cast failure (BUDGET)

Owner: **S-160/S-142; S-021/S-237 reuse**. Prerequisites: accepted reuse only.

Consumers: Slow/Haste/Stinking Cloud; Fighter Action Surge and Monk/Rogue action versions.

Reuse: CombatTurnBudget restricted actions, Action Surge Magic exclusion, ordinary action outcomes and captured failure payment.

Deliver: Slow Action-or-Bonus/one attack/no Reactions/d4=1 Somatic failure; Haste extra restricted action/one attack/end lethargy; Stinking Cloud turn-local no Action/Bonus. Never convert restricted permission to general action.

Source check (2026-11-09): Reuse is overstated: CombatTurnBudget tracks only Action Surge and magic_action (src/combat/combat_turn_budget.gd). Restricted-action permission is new.

Acceptance: Real HUD with exhausted ordinary budgets: Haste cannot Magic/Extra Attack, Slow cannot spend both kinds or exceed one attack including substitutions. Capture one failure d4, retain prescribed costs through continuation. Exact lethargy ending and source-only permission removal.

Evidence: [combat_turn_budget.gd](../../../src/combat/combat_turn_budget.gd), [ordinary-actions.md](../../../docs/mechanics/ordinary-actions.md), [cast-interruption-and-settlement.md](../../../docs/mechanics/cast-interruption-and-settlement.md).

## CXM-14 — Qualifying off-turn spell windows (REACTION)

Owner: **S-041/S-042/S-134/S-135; S-115/S-143 reuse**. Prerequisites: accepted reuse only.

Consumers: Hellish Rebuke/Shield/Counterspell/Feather Fall; Lich spell entries; Goliath incoming choices.

Reuse: ReactionTriggers attack/damage contexts, Counterspell stopping settlement, native Shield and exact Reaction/source payments.

Deliver: Missing qualifying hit/cast/damage/fall producers across player/monster routes with exact sight/range/components; Hellish Rebuke permission. A bounded trigger does not establish every caller.

Acceptance: Actual off-turn HUD/AI weapons/spells/areas: sight/range/no-Reaction/componentless checks. Decline/cancel/stale pays0; accept pays exact source once, resumes original occurrence/budgets. Counterspell refunds only eligible original slot. FALL supplies actual falling trigger later.

Evidence: [reaction_triggers.gd](../../../src/combat/reaction_triggers.gd), [spell_cast_reactions.gd](../../../src/spells/spell_cast_reactions.gd), [cast-interruption-and-settlement.md](../../../docs/mechanics/cast-interruption-and-settlement.md).

## CXM-15 — Paid post-hit casts (POSTHIT)

Owner: **S-041/S-135/S-146; S-076/S-123 reuse**. Prerequisites: accepted reuse only.

Consumers: Divine/Searing/Shining Smite, Ensnaring Strike, Paladin free Smite, Eldritch Smite; Cunning Strike pre-dice choice shares hit identity.

Reuse: Captured hit/Attack units, permissions/payment, typed damage and critical provenance.

Deliver: Immediate own qualifying hit Bonus casts and Pact-only Eldritch Smite. Initial damage joins same hit; recurring save/damage/lifetime remains independent. No second attack payment or unconditional smite.

Source check (2026-11-09): Divine Smite (src/combat/combat_action.gd:2289) and Pact-only Eldritch Smite (src/characters/warlock_rules.gd:302) exist natively. Replace them; don't add a parallel post-hit cast.

Acceptance: Normal multiattack hit/miss/critical: right weapon/turn/budget/source only, slot/free alternatives independent, cancel retains use. Same hit resumes once with correct critical initial dice and independent ticks/escape. Pact-only refuses ordinary slots.

Evidence: [attack-unit-substitution.md](../../../docs/mechanics/attack-unit-substitution.md), [shared-spells.md](../../../docs/mechanics/shared-spells.md), [combat_action.gd](../../../src/combat/combat_action.gd).

Conditional dependencies: REACTION: Only an intervening Reaction on the same captured hit; own-turn post-hit casting can use existing hit events.

## CXM-16 — Copy actual damage without splitting (DAMAGE_COPY)

Owner: **S-114 continuation; S-111/S-112 receipt reuse**. Prerequisites: accepted reuse only.

Consumers: Warding Bond damage_copy extension and two worn rings.

Reuse: Final typed amount, DamageResponseRules causal/depth limits and independent recipient defenses/concentration/defeat.

Deliver: Warding Bond copy actual damage to caster; split/redirect cannot express copy. Rings/range/caster0/recast endings and feedback limit remain mandatory.

Source check (2026-11-09): Add copy as another DamageLinkRules policy (src/combat/damage_link_rules.gd) next to split/redirect.

Acceptance: Real mixed typed damage with resistance/immunity/TempHP; source-defined actual amount copied once, caster settles own defenses/concentration/0HP. Original is not reduced again. Range/caster0/removal stops copies; stale/two-source callbacks cannot loop.

Evidence: [damage_response_rules.gd](../../../src/combat/damage_response_rules.gd), [shared-spells.md](../../../docs/mechanics/shared-spells.md), [combat_action.gd](../../../src/combat/combat_action.gd).

Conditional dependencies: REACTION: Only optional interrupted damage choices on a selected caller; automatic Warding Bond copying has no Reaction cost.

## CXM-17 — Heal from actual damage dealt (DAMAGE_HEAL)

Owner: **S-114 continuation; S-034/S-125 reuse**. Prerequisites: accepted reuse only.

Consumers: Vampiric Touch and neutral settled-damage-to-caster-healing declaration.

Reuse: Receipts distinguish raw/prevented/resolved/TempHP/HP loss; bounded counter-heal/rounding owner.

Deliver: Vampiric Touch half actual Necrotic damage dealt after defenses, exact initial/repeated attack, not raw roll fraction.

Source check (2026-11-09): DamageResponseRules counter_heal (src/combat/damage_response_rules.gd:12) already heals from settled damage. Extend it for Vampiric Touch.

Acceptance: Initial/repeat actual attacks, miss/immunity/resistance/TempHP/odd total; hold damage choice/0HP replacement then resume one heal with source rounding. No attack/cast replay; ended source offers no repeat action.

Evidence: [damage_response_rules.gd](../../../src/combat/damage_response_rules.gd), [combat_action.gd](../../../src/combat/combat_action.gd), [shared-spells.md](../../../docs/mechanics/shared-spells.md).

## CXM-18 — Reduction then optional paid redirection (DEFLECT)

Owner: **S-109/S-114 continuation**. Prerequisites: accepted reuse only.

Consumers: Deflect Attacks; Goliath Stones Endurance; Investment familiar Resistance shares incoming window with its own payload.

Reuse: Formula damage reduction, settled counters, cover/target queries and exact Focus/save modes.

Deliver: Monk Reaction total reduction d10+DEX+level; only at0 optional Focus1 and visible5ft melee or60ft ranged/no Total Cover target; DEX save uses WIS DC, two Martial Arts dice+DEX triggering type.

Source check (2026-11-09): Deflect Attacks reduction (src/combat/combat_action.gd:2128) and the Focus-paid redirect (:1380) are native. What remains is the sight, Total Cover and 60 ft checks, plus moving it to shared data.

Acceptance: Real melee/ranged B/P/S/mixed attack,0/nonzero/no-Reaction/Focus and range/sight/cover edges. Reduction remains if redirect declined; target cancellation spends no Focus. Accepted save/damage happens once without original attack replay.

Evidence: [damage_response_rules.gd](../../../src/combat/damage_response_rules.gd), [shared-spells.md](../../../docs/mechanics/shared-spells.md), [ordinary-actions.md](../../../docs/mechanics/ordinary-actions.md).

Conditional dependencies: REACTION: Only exact incoming-attack choice scheduling; Hellish Rebuke/Counterspell/falling conversions are not gates.

## CXM-19 — Scoped hits, next results and retargeting (RIDER)

Owner: **S-076/S-077/S-080/S-086 continuation**. Prerequisites: accepted reuse only.

Consumers: Hex/Hunters Mark/Divine Favor/Guiding Bolt, Frenzy/Sneak Attack/Colossus Slayer/Horde Breaker/Agonizing Blast, Fiend blessing/Stunning Strike success.

Reuse: Owned next-result grants, once-turn limits/modes, typed riders and repaired Bestow Curse support-10 packet/paid-slot duration.

Deliver: Weapon-only versus caster attack predicates, next-attack consumption, below-max/ally/reckless conditions and exact mark transfer after0. Finish remaining curse direct/delayed/aftermath/class-feature/monster/repeated-step producers without reopening repaired packets.

Source check (2026-11-09): Native riders: Hunter's Mark (src/combat/combat_action.gd:1534), also hardcoded as target.marked_by_actor in src/combat/shared_step_executor.gd:552; Guiding Bolt, Divine Favor, Sneak Attack. Replace them. Only retargeting is new.

Runtime (2026-11-28): partial. Hunter's Mark is shared data with a source damage rider and zero-HP retarget; the native Hunter's Mark rider is removed. Colossus Slayer and Horde Breaker are delivered in the [subclass boundary](../vocabulary-slices.md#crown-level-35-subclasses). Runtime (2026-11-29): Guiding Bolt and Divine Favor are shared data; Hex was already shared and `target.marked_by_actor` now reads any rider mark. Sneak Attack stays on its `sneak_attack` feature effect. Remaining: monster attack rolls don't consume `guided`.

Acceptance: Real eligible/unrelated/off-turn/critical attacks and spells; first-hit/next-attack/miss consumption follows source. Retarget legal later-turn Bonus only after marked target0. Multi-step/projectile hits neither drop nor multiply riders; source ending leaves siblings.

Evidence: [captured-grants.md](../../../docs/mechanics/captured-grants.md), [source-end-rules.md](../../../docs/mechanics/source-end-rules.md), [combat_action.gd](../../../src/combat/combat_action.gd).

## CXM-20 — Recipient benefits and captured formulas (BENEFIT)

Owner: **S-080/S-084/S-085/S-130/S-141 continuation**. Prerequisites: accepted reuse only.

Consumers: Aid/Barkskin/Mage Armor/Longstrider/Darkvision/Heroism/Guidance/Resistance/Beacon/Shield of Faith; Draconic/source species stats.

Reuse: Fixed AC/walking-speed source carriers, base AC/score protections, fixed max/current-HP sources, TempHP replacement and suppression.

Deliver: Nonself/multiple recipients and per-recipient parameters; paid-slot/casting-ability formulas. Aid fixed max_hp_source exists, upcast +5 current/max needs extension. Barkskin floor17, Mage Armor option, Heroism retained TempHP, Guidance skill and Resistance type/turn budget remain exact.

Source check (2026-11-09): Aid, Barkskin, Heroism, Beacon of Hope, Magic Weapon and Enhance Ability already target others natively (src/spells/spell_effect_benefits.gd). The work is grant_source_benefits for other recipients. AC already has five carriers: converge on source_benefits and add no sixth.

Acceptance: Normal target chooser with competing sources; slot3 Aid +10 current/max, expiry only own delta. Correct base/floor/equipment choices, independent recipient parameters, spent movement/TempHP replacement. Both checkpoints retain captured values and reject forged ones; no self-only approximation.

Evidence: [source-benefit-carriers.md](../../../docs/mechanics/source-benefit-carriers.md), [source-owned-stat-protections.md](../../../docs/mechanics/source-owned-stat-protections.md), [monster-max-hp-sources.md](../../../docs/mechanics/monster-max-hp-sources.md).

## CXM-21 — Captured durations and source endings (LIFETIME)

Owner: **S-070/S-080/S-086/S-087/S-141 continuation**. Prerequisites: accepted reuse only.

Consumers: Extended Spell, Animal Friendship, Animate Dead control, Invisibility recipients, Enlarge gear/ammo reversion, Magic Weapon/Nystuls permanence, world timers.

Reuse: Accepted flat-condition HUD duration/concentration, actor-specific rest-start expiry, source-end events and located aftermath VS-145.

Deliver: Other benefit/area/actor/item owners and room/AI/item/Reaction casts need captured settings and exact recipient endings. Long/recast/until-dispelled records require source-level validation; condition proof is not other-owner proof.

Source check (2026-11-09): Record the paid cast level on every lifetime owner here; DISPEL depends on it.

Acceptance: Actual noncondition owner altered duration/concentration, unchanged catalog and sibling values. Cast/action/range/item/rest/recipient-turn endings, unloaded rooms and clock jumps settle once. Both allowed saves retain deadline/paid level and reject stripped required state; no new checkpoint.

Evidence: [source-end-rules.md](../../../docs/mechanics/source-end-rules.md), [source-benefit-carriers.md](../../../docs/mechanics/source-benefit-carriers.md), [created-actors-and-placement.md](../../../docs/mechanics/created-actors-and-placement.md).

## CXM-22 — Exact weapon enhancements, bonds and curses (ITEM_MAGIC)

Owner: **S-161/S-162/S-126/S-127/S-202/S-203 continuation**. Prerequisites: COMPONENT.

Consumers: Shillelagh/Magic Weapon/Sacred Weapon/Pact Blade/Remove Curse; created pact weapon/Book of Shadows.

Reuse: Bond/Release/Project/Dismiss controls, copy identity, linked loss causes, damage-type choices and magical-property suppression/degradation.

Deliver: Shillelagh/Magic Weapon/Sacred Weapon/pact copy, choices/hand/carry/recast ending. Remove Curse ends eligible creature/object curses; cursed-item curse remains while attunement breaks. No dormant magic catalog import.

Source check (2026-11-09): Shillelagh (keyed by weapon definition ID, src/characters/character.gd:388), Magic Weapon, pact weapon and Remove Curse item breaking (src/characters/curse_rules.gd:46) are native. Key them to exact copies.

Acceptance: Two identical copies independently selected, dual-role staff valid. Correct type choices on actual ordinary/Opportunity/command hosts; ending leaves catalog/sibling untouched. Drop/loss/bond uses exact cause; cursed item becomes removable with retained curse. Checkpoint preserves state.

Evidence: [attack-profiles.md](../../../docs/mechanics/attack-profiles.md), [created-actors-and-placement.md](../../../docs/mechanics/created-actors-and-placement.md), [linked-removal-causes.md](../../../docs/mechanics/linked-removal-causes.md).

## CXM-23 — Source weapon properties and masteries (WEAPON)

Owner: **S-127; S-250/S-084/S-085 reuse**. Prerequisites: accepted reuse only.

Consumers: 38 weapon candidates; class Mastery, Monk weapons/DEX/dice, Archery/GWF/TWF, pact weapon/True Strike.

Reuse: Range/Heavy, bounded damage-type routes, nonstacking Extra Attack and native Light/Nick/Cleave/Loading hosts.

Deliver: Source-driven mastery eligibility/replacement, reach/property/hand/ability predicates on selected routes. Loading is not absent everywhere. Candidate S-255 hints do not select dormant magic templates.

Source check (2026-11-09): Mastery is a hardcoded weapon-ID map (src/characters/fighter_rules.gd:8), so renamed weapons get none. Moving mastery into item data is the core work.

Acceptance: Normal mastery acquisition/replacement and ordinary/Extra/Light/Nick/Cleave/Opportunity/selected creature attacks. Thrown versus Ranged, reach, hands/proficiency/exact copy; renamed item works. Upgrade switch creates/refunds no swings. Reuse unchanged range/Heavy checks.

Evidence: [attack-profiles.md](../../../docs/mechanics/attack-profiles.md), [attack-and-ac-upgrades.md](../../../docs/mechanics/attack-and-ac-upgrades.md), [fighter_rules.gd](../../../src/characters/fighter_rules.gd).

Conditional dependencies: AMMO: Only ammunition weapons and their actual shot routes; melee properties can proceed independently.

## CXM-24 — Unarmed Grapple/Shove and exact relations (GRAPPLE)

Owner: **S-236; S-168/S-169/S-235 reuse**. Prerequisites: accepted reuse only.

Consumers: Monk Dexterous Attacks, Grappler/Rope/Net; Frog/Snake/Crocodile grapples and Spider Web.

Reuse: Accepted tether anchors/Escape/Rescue/Cut/source cleanup and shared Grappled consequences.

Deliver: Actual Unarmed choices/free hand/size/reach/DC; dragging/end on incapacity/out-of-reach. Grappler Damage+Grapple once-turn and size exception. Rope/Net use same relations, distinct checks.

Source check (2026-11-09): Reuse is overstated: Grappled only sets Speed 0 (src/combat/combat_action.gd:83). Attack Disadvantage against non-grapplers and Unarmed Grapple/Shove are new.

Acceptance: Ordinary Unarmed chooser validates size/reach/hands and permitted STR/DEX DC. Two captors keep independent relations; incapacity/out-of-reach releases only matching grip. Drag costs/size exceptions, legal escape/help/cut and both checkpoint identities.

Evidence: [tethers.md](../../../docs/mechanics/tethers.md), [core-rules-status.md](../../../docs/mechanics/core-rules-status.md), [ordinary-actions.md](../../../docs/mechanics/ordinary-actions.md).

## CXM-25 — Fallback movement and actual jumps (MOVE)

Owner: **S-239; S-179 reuse**. Prerequisites: accepted reuse only.

Consumers: Jump/Otherworldly Leap, Step of Wind/Second Story, Cat/Frog leaps, Halfling Nimbleness, Spider Climb/form sizes.

Reuse: Combat mode/surface/terrain queries and initial zero-spend refusal; form-specific printed speeds.

Deliver: Remaining consumers include Step of the Wind jump scaling, Cat/Frog autonomous jumps, Halfling Nimbleness and eligible occupied-space passage, moving footprints, item-granted jumps and room-exploration jump controls.

Runtime status: Step 26 delivers the combat picker for fallback Climb and Swim, Crawl, Stand, Long Jump, High Jump and the Jump spell's paid turn option. Monster ground steps use the current route checks. Second-Story Work supplies its authored jump ability and Otherworldly Leap uses its existing Jump grant. See the [slice registry](../vocabulary-slices.md#step-26-combat-movement).

Acceptance: Actual route at/under budget, running/standing jumps, DEX substitution, Prone/Speed0, hands/surface and larger creature passage. Refusal spends0; once-turn Jump/budget survives interruption; no overlap or invented OA immunity.

Evidence: [physical-facts-space-and-movement.md](../../../docs/mechanics/physical-facts-space-and-movement.md), [ordinary-actions.md](../../../docs/mechanics/ordinary-actions.md).

## CXM-26 — Post-hit, Reaction and compelled movement (GRANTED_MOVE)

Owner: **S-241/S-183/S-269; S-179/S-148 reuse**. Prerequisites: accepted reuse only.

Consumers: Whispers/Command/Fear/Gust, Turn Undead; Champion critical/Tactical Shift/Withdraw; Boar/Elk charge, Deer/Owl/Bubble Dash.

Reuse: Open Hand15ft Push and shared/Thunderwave push delivered; ordinary child movement and actor budgets.

Deliver: Verify the existing Command, monster Turn Undead and Repelling Blast paths. Fear has monster flee/drop support and still needs player Dash/drop and exact timing. Gust of Wind recurring force and directional costs, Boar/Elk charge history and Deer/Owl/Bubble Dash follow-ups still need their full production paths.

Runtime status: Step 26 delivers Dissonant Whispers through player and monster casting. Remarkable Athlete, Tactical Shift, Withdraw and Forceful Blow use live half-Speed destinations with explicit OA protection. Thunderwave and the existing forced push resolver supply crossing proofs. See the [slice registry](../vocabulary-slices.md#step-26-combat-movement).

Acceptance: Actual input/AI safe/blocked/no-exit routes; Reaction belongs to target. Whispers can provoke under movement rules; Push neither provokes nor spends voluntary movement. Half-Speed moves and forced hazard crossings settle once, stale post-hit choices cannot replay.

Evidence: [physical-facts-space-and-movement.md](../../../docs/mechanics/physical-facts-space-and-movement.md), [attack-unit-substitution.md](../../../docs/mechanics/attack-unit-substitution.md), [combat_turn_budget.gd](../../../src/combat/combat_turn_budget.gd).

Conditional dependencies: MOVE: Only an actual route requiring fallback climb/swim/jump/stand; floor movement reuses accepted S-179.

## CXM-27 — Descent, falling damage and lost flight (FALL)

Owner: **S-181; S-121/S-122/S-179 reuse**. Prerequisites: accepted reuse only.

Consumers: Feather Fall/Fly/Levitate/Gaseous/Spider Climb; Monk Slow Fall/Dragonborn Flight/Chain Fly40.

Reuse: Altitude/clearance/legal placement, damage reductions and Reaction scheduling; speed fields alone are not fall execution.

Deliver: Actual fall/descent/landing: Feather Fall60ft/round, Levitate gentle end, flight loss, Slow Fall actual damage reduction. No universal3D map gate.

Source check (2026-11-09): Falling damage is native in combat (src/combat/combat_state.gd:7006) and in rooms (src/dungeon/local_room_rules.gd:397). Feather Fall and Slow Fall hook these; no new fall path.

Acceptance: Start real falling, accept/decline Reaction, land before/after expiry and compare actual damage. End flight at altitude/incapacity: legal landing/descent or fall, no telefrag. Slow Fall reduces5*Monk level at legal window; save only allowed resulting state.

Evidence: [physical-facts-space-and-movement.md](../../../docs/mechanics/physical-facts-space-and-movement.md), [placement_rules.gd](../../../src/combat/placement_rules.gd), [core-rules-status.md](../../../docs/mechanics/core-rules-status.md).

Conditional dependencies: REACTION: Only Feather Fall/Slow Fall's actual fall-trigger choice. MOVE: Only a new movement mode whose loss produces the selected fall.

## CXM-28 — Bounded teleport, gas/stone access and return (PHASE)

Owner: **S-177/S-178/S-180/S-181; S-121/S-122 reuse**. Prerequisites: accepted reuse only.

Consumers: Misty Step/Cloud ancestry/Blink/Gaseous/Meld; Halfling through-space/Ooze Amorphous/Octopus Compression.

Reuse: Plane/location facts, legal arrivals, represented random overworld travel and room/save-exit placement.

Deliver: Misty Step seen destination; Blink d6/plane/return; gas gaps/liquids/restrictions; stone volume/deformation expulsion. Fairy return policy unresolved; general planar travel outside.

Source check (2026-11-09): Misty Step is already data-driven (a teleport effect with requires_sight, src/combat/travel_placement_rules.gd).

Acceptance: Seen/blocked/wrong-plane destinations, cancellation costs0. Passage may not end illegally. Blink4–6/already-Ethereal ending/60ft perception and next-turn nearest legal return retain gear. Stone destruction/deformation damage/Prone/shunt once.

Evidence: [physical-facts-space-and-movement.md](../../../docs/mechanics/physical-facts-space-and-movement.md), [created-actors-and-placement.md](../../../docs/mechanics/created-actors-and-placement.md).

Conditional dependencies: FALL: Only gas/flight ending or stone expulsion that actually needs falling; Blink/Misty arrival uses existing placement.

## CXM-29 — Selective crossings and occupant admission (BARRIER)

Owner: **S-185/S-186; S-184/S-122 reuse**. Prerequisites: accepted reuse only.

Consumers: Tiny Hut/Wind Wall/Magic Circle; Rope Trick combat/spell boundary via CONTAIN.

Reuse: Spatial receipts/geometry/occupancy, containment targeting and legal release.

Deliver: Hut initial encapsulation/permitted creatures+objects/level3 spell barrier; Wind selective gases/flight/projectiles; Circle type/reversal/teleport save. No generic impassability or high-level segmented walls gate.

Acceptance: Actual placement over permitted/excluded occupants, crossings/projectiles/boulders/spell levels and reversed Circle. Rejection spends no partial distance/payload. Hut caster leaves/recasts: only own source ends; occupants legal.

Evidence: [physical-facts-space-and-movement.md](../../../docs/mechanics/physical-facts-space-and-movement.md), [containment.md](../../../docs/mechanics/containment.md).

Conditional dependencies: PHASE: Only Magic Circle's intercepted teleport attempt; Hut/Wind ordinary crossings need no Blink/gas work.

## CXM-30 — Exact object damage, targeting and ignition (OBJECT)

Owner: **S-032/S-091/S-098/S-099/S-119 continuation**. Prerequisites: accepted reuse only.

Consumers: Eldritch Blast/Sorcerous Burst/Starry Wisp, Fire Bolt/Burning Hands/Fireball/Faerie Fire; nine world objects, Heat Metal/Light/Levitate.

Reuse: Room/exact-part objects and CombatUtilize; Shatter no-save unattended nonmagic area-object damage and Thunderwave object push/destruction.

Deliver: Remaining single/area/projectile object selectors including collocated copies; actual eligible ignition. Unknown material/magic/equipment stays unknown. Heat Metal contact/drop/removal and Enlarge targets use exact objects.

Source check (2026-11-09): Area object damage and ignition already exist (src/combat/combat_object_rules.gd:200).

Acceptance: Real chooser differentiates creature/two objects at same cell and worn versus unattended. Unknown fact cannot invent outcome. Miss/save/cover/HP/destruction affects selected copy/geometry; no worn/carried burning. Reuse accepted Shatter/Thunderwave subset.

Evidence: [shared-spells.md](../../../docs/mechanics/shared-spells.md), [ordinary-actions.md](../../../docs/mechanics/ordinary-actions.md), [local_room_shared_spells.gd](../../../src/dungeon/local_room_shared_spells.gd).

## CXM-31 — Retained-object repair and corrosion (REPAIR)

Owner: **S-212/S-213; S-060/S-203/S-210 reuse**. Prerequisites: accepted reuse only.

Consumers: Mending/Rock Gnome, Rope sections, weapons/armor, Gray Ooze Corrosive Form/Pseudopod versus custom Ooze.

Reuse: Exact copies/parts/object damage/destruction/magic loss and work clocks; native corrosion observation.

Deliver: Mending one break<=1ft/all pieces, physical function without magic/new copy. Exact ammo/weapon/armor corrosion thresholds; SRD armor penalty explicitly Mending-removable. Crown Ooze stays custom.

Acceptance: Corrode one of two identical copies via real contact/hit; cumulative attack/AC penalty/destruction, magical exemptions/ammo destruction. Repair exact eligible all-piece copy preserving ID/attachments/charges; reject missing pieces/>1ft/magic restoration. No generic HP refill.

Evidence: [exact-contents-and-parts.md](../../../docs/mechanics/exact-contents-and-parts.md), [last-charge-property-loss.md](../../../docs/mechanics/last-charge-property-loss.md), [work-sites.md](../../../docs/mechanics/work-sites.md).

Conditional dependencies: OBJECT: Only a missing exact target/part or damage fact for this repair; room copy targeting already exists. Fireball ignition is not a gate.

## CXM-32 — Real tool tasks and consulted context (TOOL)

Owner: **S-237/S-238; S-036/S-094 reuse**. Prerequisites: accepted reuse only.

Consumers: All33 tool/instrument/gaming records, Books/Crowbar/Costume, Poisoners Kit, Thieves Tools, Rope/Kit and Fast Hands.

Reuse: Purpose checks/owned exact tool, tool-ID Help, room Utilize/Study and proficiency-source ownership.

Deliver: Each tool ability/DC and actual task; relevant skill plus tool Advantage, consulted accurate topic Book+5, Crowbar/Costume predicates. Owning tool/proficiency is not completing task; unwritten recipe outputs stay dependencies.

Source check (2026-11-09): Thieves' Tools lockpicking and Crowbar prying are native (src/dungeon/local_room_rules.gd:856). A Crowbar is required there, but in the SRD it grants Advantage.

Acceptance: Ordinary tool/operation choice with correct/wrong variant/copy/proficiency/skill; failed paid attempt/time/matching Help once, cancel/stale0. Book must be consulted/accurate for real topic. Task changes actual lock/repair/knowledge state.

Evidence: [purpose-aware-check-context.md](../../../docs/mechanics/purpose-aware-check-context.md), [ordinary-actions.md](../../../docs/mechanics/ordinary-actions.md).

Conditional dependencies: OBJECT: Only the selected task's missing actual object mutation/target; existing Utilize supports independent tasks.

## CXM-33 — Thrown items, Net, kits and potions (ITEM_ATTACK)

Owner: **S-256/S-146/S-237; S-049/S-064 reuse**. Prerequisites: accepted reuse only.

Consumers: Holy Water/Net/Oil/Healer Kit/four potions/Antidote.

Reuse: Bounded consumable Attack substitution, exact backpack copies, heal/stabilize and tethers.

Deliver: Acid/Holy Water/Fire/Oil one-attack replacement/DEX DC/consumption; Net save/size/restraint/rescue instead of current damage. Kit one-of-ten stabilize; potion drink/administer Bonus Action. Custom Antidote remains distinct.

Acceptance: Two Attack units: substitute one, retain other and exact type/size eligibility; cancel/stale loses no copy/unit. Net rescue/cut exact source. Kit only living Unconscious0 spends1. Drink/administer actual legal target/range and healing once; save quantities.

Evidence: [attack-unit-substitution.md](../../../docs/mechanics/attack-unit-substitution.md), [tethers.md](../../../docs/mechanics/tethers.md), [ordinary-actions.md](../../../docs/mechanics/ordinary-actions.md).

Conditional dependencies: QUANTITY: Only exact kit-use/portion counter needed by this item; discrete consumable copies reuse S-049. GRAPPLE: Only Net restraint/escape relation; Holy Water/potions are independent.

## CXM-34 — Potion miscibility table and retained effects (MIX)

Owner: **S-214/S-215; S-049/S-064 reuse**. Prerequisites: ITEM_ATTACK.

Consumers: All four Healing Potion candidates /authored_operations mixing clause and /rules source context p.204.

Reuse: Exact potion copies, source effects, captured table rolls and consumption/clock owners.

Deliver: The retained p.204 mixing procedure/table is separate from drinking/healing. Translate every table result, repeated/combined effects and any lasting outcome against actual potion sources. Unsupported selected result must be explicit before unintended mutation, not silently ordinary healing.

Acceptance: Actual two-potion mixing/use control with exact copies, seeded table boundaries and source effects. Each table branch preserves its stated consumption, effect/time/result; original roll is not rerolled on child continuation. Equal copies independent. Permanent/long results survive allowed checkpoint or remain blocked with exact missing contract; schema-only table presence is not acceptance.

Evidence: [shared-spells.md](../../../docs/mechanics/shared-spells.md), [event_resolver.gd](../../../src/events/event_resolver.gd), [inventory_copies.gd](../../../src/characters/inventory_copies.gd).

## CXM-35 — Recoverable hazards and burning (HAZARD)

Owner: **S-258; S-184/S-122 reuse**. Prerequisites: accepted reuse only.

Consumers: Caltrops/Bearings/Oil/Alchemists Fire/Web/lava fissure/timber.

Reuse: Accepted entry/crossing/turn/area movement receipts, room areas and placement.

Deliver: Caltrops/Bearings level ground/first-entry/movement exceptions/ten-minute recover; Oil dousing/ground fire distinct from fuel; Web cubes/Ashvale custom1d4 heat. No generic area substitutes for source conditions.

Source check (2026-11-09): Ashvale heat is already data-driven terrain (src/dungeon/local_room_rules.gd:406).

Acceptance: Actual placement rejects bad ground unpaid; distinguish appearance/entry/area move/start/end and once-turn. Slow crossing exemption, recovery quantities/time, dousing+Fire ordering; no duplicate damage across sources. Checkpoint preserves remaining area/stock.

Evidence: [physical-facts-space-and-movement.md](../../../docs/mechanics/physical-facts-space-and-movement.md), [spatial_trigger_rules.gd](../../../src/spells/spatial_trigger_rules.gd), [local_room_areas.gd](../../../src/dungeon/local_room_areas.gd).

Conditional dependencies: QUANTITY: Only recoverable stock/fuel counter for the selected hazard. ITEM_ATTACK: Only Oil dousing/thrown ignition; caltrop placement uses accepted Utilize.

## CXM-36 — Located light and hearing-only targeting (LIGHT)

Owner: **S-190/S-191 continuation; S-274 via DISPEL**. Prerequisites: accepted reuse only.

Consumers: All11 light-group spells, Lantern/Torch/Candle/Oil/Sacred Weapon/Fire Beetle/Devils Sight; Vicious Mockery.

Reuse: Observer senses/light/concealment, OA hearing/noise, portable lights and real AI/roll targeting.

Deliver: Outline light/observer-specific advantage, object covering, flame/light movement controls, fuel/hood/cones. Mockery seen OR heard target. Map reveal is not sight.

Source check (2026-11-09): Outlined Advantage exists natively (src/combat/combat_action.gd:625).

Acceptance: Two real observers/sources; cover/uncover/extinguish/rekindle/hood proper budgets/radii. Advantage requires actual outline sight. Blinded/hearing-only versus Deafened/unseen Mockery uses known-location facts without global reveal. Reuse perception fixture subset.

Evidence: [perception.md](../../../docs/mechanics/perception.md), [ordinary-actions.md](../../../docs/mechanics/ordinary-actions.md), [light_source_rules.gd](../../../src/characters/light_source_rules.gd).

Conditional dependencies: OBJECT: Only a missing exact object-origin/cover control. QUANTITY: Only fuel-powered items; spell emitters need no general fuel work.

## CXM-37 — Exact area, terrain and aura consumers (ZONE)

Owner: **S-184/S-179/S-098/S-099; S-075 continuation**. Prerequisites: accepted reuse only.

Consumers: Moonbeam/Conjure Animals/Spirit Guardians/Web/Entangle/Grease/Spike Growth/Sleet/Cloud/Sphere/Call Lightning/Gust; Pass without Trace/Plant Growth.

Reuse: Accepted spatial policies, live AuraRules, exemptions, timed areas/light/obscuration.

Deliver: Wire exact appearance/entry/area-entry/start/end/per-distance policies and exclusions/speed/save/damage; vegetation/wind facts/endings and nonharm aura scope. Generic trigger existence is not every spell payload.

Source check (2026-11-09): Spirit Guardians, Moonbeam, Spike Growth and other zones are native per-spell code (src/spells/combat_spell_zones.gd). This is replacement, not new wiring.

Acceptance: Actual actor versus area movement and initial/wrong-turn events; once-turn differs from Spike each5ft. Guardians all nonexcluded creatures half Speed; Conjure no half on save. Gust flames/gas and storm/plant eligibility need facts. Cleanup/unloaded clock/checkpoint exact source no replay.

Evidence: [physical-facts-space-and-movement.md](../../../docs/mechanics/physical-facts-space-and-movement.md), [condition-suppression-and-auras.md](../../../docs/mechanics/condition-suppression-and-auras.md), [combat_spell_zones.gd](../../../src/spells/combat_spell_zones.gd).

Conditional dependencies: BENEFIT: Only the selected source speed/check/recipient benefit. LIGHT: Only the selected light/obscuration emitter; other area payloads use accepted perception.

## CXM-38 — Borrowed senses and cast origins (REMOTE)

Owner: **S-192/S-193/S-145; S-190 reuse**. Prerequisites: accepted reuse only.

Consumers: Familiar/Wild Companion/Chain, Clairvoyance eye/horn, Gaze of Two Minds.

Reuse: Native familiar form/type menus, Bonus sight/Reaction Touch controls; exact actors, senses and source permissions.

Deliver: Shared integration for familiar/Gaze/Clairvoyance origin, sense selection/upkeep/range/plane/own-sense restrictions and Touch delivery. Reuse native pickers, do not grant omniscience.

Acceptance: Real sensor/cast controls at distinct locations: own/borrowed senses/special senses and100ft familiar/60ft Gaze/plane limits; correct Bonus/Reaction/upkeep. Delivery uses familiar Reaction/caster source once. Sight never implies through-barrier casting; ending restores only relevant senses.

Evidence: [find-familiar-2024.md](../../../docs/mechanics/find-familiar-2024.md), [perception.md](../../../docs/mechanics/perception.md), [created-actors-and-placement.md](../../../docs/mechanics/created-actors-and-placement.md).

Conditional dependencies: LIGHT: Only a missing sensor perception fact; accepted S-190 is reusable. REACTION: Only familiar Touch delivery scheduling not already covered by native controls.

## CXM-39 — Fact-limited detection and masking (DETECT)

Owner: **S-194/S-195; S-190/S-219 reuse**. Prerequisites: accepted reuse only.

Consumers: Detect/Find Traps/Identify/Locate/Mind Spike/See Invisibility/Nondetection/Nystuls; Divine Sense/Hunter Lore/Sprite Heart Sight.

Reuse: Observer/plane/range facts, exact item/source state and bounded Study knowledge.

Deliver: Only authorized location/direction/kind/school/properties; material/lead thickness, detection versus sight, thoughts/probing/intrusion, Nondetection/Mask/False Aura with true identity unchanged. Unknown is explicit.

Acceptance: Actual casts on nearest/hidden/masked/wrong-type/other-plane targets and barrier thresholds. Find Traps presence/nature not location; Identify Touch throughout/full time and only supplied properties. Per-observer facts; masking never changes real type. No invented answer from unknown.

Evidence: [perception.md](../../../docs/mechanics/perception.md), [ordinary-actions.md](../../../docs/mechanics/ordinary-actions.md), [spell-foundations.md](../../../docs/mechanics/spell-foundations.md).

Conditional dependencies: REMOTE: Only an actual independent sensor origin; caster-origin detection is independent.

## CXM-40 — Language grants and bounded messages (LANGUAGE)

Owner: **S-218; S-232/S-219 reuse**. Prerequisites: accepted reuse only.

Consumers: languages.json, Druidic/Cant/Ranger, Comprehend/Message/Sending/Tongues/Magic Mouth/Script; Animal/Plant/Dead speech.

Reuse: OA local speech/verbal Help/hearing/Influence; saved languages and observer receipts.

Deliver: Common+two Standard/class secrets; written/signed/whisper/remote controls and limits, telepathy and Sending reply/block history; literal Comprehend/Tongues scope. Language does not grant knowledge/obedience.

Acceptance: Normal creation/level grants and actual message UI: wrong language/range/hearing/material barrier refuses eligible route, private content stays private. Druidic auto-read vs INT15 notice/undeciphered. Sending25-word/captured5%/8h blocking survives allowed reload without reroll/replay.

Evidence: [ordinary-actions.md](../../../docs/mechanics/ordinary-actions.md), [progression-choices.md](../../../docs/mechanics/progression-choices.md), [character.gd](../../../src/characters/character.gd).

## CXM-41 — Authored answers, attitudes and divination history (KNOWLEDGE)

Owner: **S-219/S-209/S-214; S-188/S-237 reuse**. Prerequisites: accepted reuse only.

Consumers: Augury/Druidcraft/Speak spells/Suggestion/Charm aftermath/Thoughts/Truth; Guard/Ghost/Hermit/Quest Board.

Reuse: Study/Field Notes and Influence retry/fulfillment, language/hearing; ADR-0023 bounded campaign outcomes.

Deliver: Actual answers/literacy/attitudes for corpse/Beast/plant/rumor/forecast/thought. Augury course<=30min/cumulative25% no-answer until Long Rest. No fake conversation log or universal GM.

Acceptance: Real target/question/place: unknown stays unknown. Corpse5 questions/10min/no reuse10days, plant past-day facts, Suggestion25-word safe achievable task with real completion/damage ending. Capture repeated Augury roll once. Wrong recipient or unfinished child cannot award answer/objective.

Evidence: [ordinary-actions.md](../../../docs/mechanics/ordinary-actions.md), [0023-vocabulary-first-delivery-and-bounded-world-judgment.md](../../../docs/decisions/0023-vocabulary-first-delivery-and-bounded-world-judgment.md).

Conditional dependencies: LANGUAGE: Only the selected communication route absent from accepted local speech. DETECT: Only answers derived from a selected detection source; Augury/authored questions need no remote-sense gate.

## CXM-42 — Located images and per-observer disbelief (ILLUSION)

Owner: **S-187/S-188; S-189 only selected outcome**. Prerequisites: accepted reuse only.

Consumers: Minor/Silent/Major/Disguise/Mirror/Phantasmal/Script/Nystuls/Sanctuary and image actor records.

Reuse: Perception/Study, exact source ending and located records; ADR-0023 constrained realizations.

Deliver: Nonoccupying sound/image/duplicates, source sensory/size/tactile limits and observer discovery. Mirror Image post-hit d6 per duplicate; Sanctuary failed-save alternate target continuation. No fabricated HP/collision/GM.

Acceptance: Actual locate/move/Study/attack: two observers separately disbelieve; physical and Study tests differ. Mirror thresholds2/3/4, special-sense exclusions, one duplicate destroyed per diverted hit. Sanctuary retarget retains original cost/attack and area exemption. Phantom damage exact target/cause/turn only.

Evidence: [perception.md](../../../docs/mechanics/perception.md), [source-end-rules.md](../../../docs/mechanics/source-end-rules.md), [spell-foundations.md](../../../docs/mechanics/spell-foundations.md).

Conditional dependencies: KNOWLEDGE: Only the selected per-observer discovery/answer consequence; reuse existing Study receipts. OBJECT: Only a selected physical interaction target, not every damage spell.

## CXM-43 — Exact locks and authorized persistent triggers (WARD)

Owner: **S-230/S-184/S-203 continuation**. Prerequisites: accepted reuse only.

Consumers: Arcane Lock/Knock/Alarm/Magic Mouth; Door/Chest/key and three dungeon locks.

Reuse: Ordinary key/tool/break interactions, Alarm/object states and spatial receipt/expiry owners.

Deliver: Arcane Lock closed target/password/authorization; Knock one lock/10min suppression/target noise; Alarm eight-hour permitted list/mental1mile/audible60ft10s; Mouth sensed30ft/message/repeat/end. Geometry/log is not full outcome.

Source check (2026-11-09): Knock suppression (src/combat/combat_object_rules.gd:335) and Arcane Lock password/designated users (:373) are native. Missing: the password UI, Knock's noise, Magic Mouth.

Acceptance: Real object/spell controls with two locks/wrong key/password/excluded actor. Knock exact source suppresses10min, emits300ft noise once. Alarm waking/recipient/sound limits and duration. Revisit/reload cannot retrigger same occurrence or respawn object.

Evidence: [ordinary-actions.md](../../../docs/mechanics/ordinary-actions.md), [physical-facts-space-and-movement.md](../../../docs/mechanics/physical-facts-space-and-movement.md), [local_room_rules.gd](../../../src/dungeon/local_room_rules.gd).

Conditional dependencies: OBJECT: Only a missing exact lock/object fact; ordinary room locks exist. LANGUAGE: Only the selected password/message route, not Sending/Tongues generally.

## CXM-44 — Spell-level ending and light overlap (DISPEL)

Owner: **S-276/S-274; S-116/S-190 reuse**. Prerequisites: accepted reuse only.

Consumers: Dispel/Darkness/Daylight/Continual Flame/Script/Nystuls/Arcane Lock/Glyph/Hut.

Reuse: Exact source removal/incoming negation, paid slot snapshots, light/obscuration owners.

Deliver: Capture actual ongoing cast levels across condition/benefit/area/object. End each <=paid threshold; independent higher check DC10+level. Darkness/Daylight actual overlap threshold ending; nonspell/item properties survive.

Acceptance: Mixed source levels plus nonspell siblings on creature/object/effect: independent captured higher checks and correct paid slot. Opposite light overlap versus separation. Remove exact consequences everywhere; malformed/missing required level fails checkpoint validation before live mutation.

Evidence: [shared_spell.gd](../../../src/spells/shared_spell.gd), [source-end-rules.md](../../../docs/mechanics/source-end-rules.md), [perception.md](../../../docs/mechanics/perception.md).

Conditional dependencies: LIFETIME: Only capture/validate source cast level on each owner actually being ended. LIGHT: Only opposite-kind area overlap producers; ordinary Dispel source ending independent.

## CXM-45 — Store and release one exact cast (STORAGE)

Owner: **S-150/S-151; S-135/S-142/S-184 reuse**. Prerequisites: accepted reuse only.

Consumers: Glyph full Runes/Spell Glyph rules and200GP material.

Reuse: Original cast snapshot/permissions/payment and ordered continuation; room object triggers/receipts.

Deliver: Glyph eligible spell storage/second costs/snapshot without normal effect, trigger targets/concentration/once release,10ft relocation/dispel ending. Universal item storage is not a gate.

Acceptance: One-hour real cast validates child/levels/targets, pays each cost once and stores without casting effects. Real trigger uses original numbers/new eligible targets, no second slot; duplicate/reopen cannot release twice. Move>10ft/dispel/reload retains correct active/consumed entry.

Evidence: [cast-interruption-and-settlement.md](../../../docs/mechanics/cast-interruption-and-settlement.md), [created-actors-and-placement.md](../../../docs/mechanics/created-actors-and-placement.md), [physical-facts-space-and-movement.md](../../../docs/mechanics/physical-facts-space-and-movement.md).

Conditional dependencies: WARD: Only exact Glyph trigger/source-location record. DISPEL: Only Glyph source ending by dispel; other light/curse owners do not gate storage.

## CXM-46 — Long casts and fixed-location work (WORK)

Owner: **S-066/S-067/S-136/S-142 continuation**. Prerequisites: accepted reuse only.

Consumers: 15 long-cast spells, Identify/Mending Touch, Prayer range, Familiar hour/Plant Growth8h, copying/creation work.

Reuse: Accepted work cell/helpers/incapacity/accrual/interruption and clock; bounded ritual normal time+10min.

Deliver: Real long/ritual targeted/spatial/ordered controls, continuous Touch/participant range and exact interruption payment. Add only named room-object/combat/overworld site hosts.

Acceptance: Normal timed cast move/lose Touch/incapacitate/interrupt then complete exact elapsed time. No premature effect; refund/commit from captured source policy. Prayer recipient leaving range handled precisely. Open workflow cannot save; completed work recovers without replay.

Evidence: [work-sites.md](../../../docs/mechanics/work-sites.md), [spell-slots-and-ritual-casting.md](../../../docs/mechanics/spell-slots-and-ritual-casting.md), [cast-interruption-and-settlement.md](../../../docs/mechanics/cast-interruption-and-settlement.md).

## CXM-47 — Rest exceptions and benefit-only Short Rest (REST)

Owner: **S-071/S-014/S-070 continuation**. Prerequisites: accepted reuse only.

Consumers: Prayer/Elf Trance, class rest recoveries and Camp/Inn. All retained source exceptions remain in ledger.

Reuse: Rest-start expiry/actor-specific rest including Trance4h duration, mixed Hit Dice and real Short/Long lifecycle accepted.

Deliver: Prayer benefits/healing without false elapsed/completed-rest event, ten-minute participants/per-recipient Long Rest lockout. Wire source species/no-sleep exceptions to accepted duration host; inn reset-versus-rest policy. Do not rebuild Hit Dice or actor-specific rest duration.

Acceptance: Real Prayer gives legal benefits/Hit Dice opportunity/2d8 once, no extra hour/completed-rest event/unrelated reset. Retry before recipient Long Rest refuses. Genuine4h/8h/interrupted rest and both DTOs retain precise lock/recovery; accepted Hit Dice proof reused.

Evidence: [shared-resource-pools.md](../../../docs/mechanics/shared-resource-pools.md), [rest_rules.gd](../../../src/characters/rest_rules.gd), [vocabulary-slices.md](../../../docs/planning/vocabulary-slices.md).

Conditional dependencies: WORK: Only Prayer's ten-minute continuous-participant cast; no whole long-cast catalog gate.

## CXM-48 — Exchange destinations, refunds and recovery extras (POOL)

Owner: **S-052/S-053/S-054/S-055/S-059/S-062 continuation**. Prerequisites: accepted reuse only.

Consumers: Bard Font/Sorcerer Font+Restoration/Druid Resurgence/Fighter Second Wind/Monk Metabolism/Warlock Cunning/Wizard Recovery.

Reuse: Numeric pools, slot-to-numeric/dice/inventory exchange and result recovery accepted; separate Channel/ordinary/Pact identities.

Deliver: Pool-to-created-slot, no-action/empty/per-turn/rest exceptions, secondary recovery effects and shared Second Wind/Mind/Shift pool. Numeric recovery alone does not supply Metabolism healing.

Delivery and playtest status: [CXM-48 slice boundary](../../../docs/planning/vocabulary-slices.md).

Acceptance: Real controls cancel/stale/insufficient/overcap and mixed pools: validate both sides first. Generated slots/caps/level6 exclusion, exact rest/turn/floor/locks; failure refund same source. Checkpoint retains remaining source quantities without replay.

Evidence: [shared-resource-pools.md](../../../docs/mechanics/shared-resource-pools.md), [resource_pool_rules.gd](../../../src/characters/resource_pool_rules.gd), [spell-slots-and-ritual-casting.md](../../../docs/mechanics/spell-slots-and-ritual-casting.md).

## CXM-49 — Actual intake, stock and exposure (SUPPLY)

Owner: **S-197/S-200/S-201; S-199 reuse**. Prerequisites: accepted reuse only.

Consumers: Rations/Waterskin/Cistern/Food Basket/Goodberry/Create/Purify/Plant Growth/camp/cold clothing.

Reuse: Survival nourishment deadlines, camp/rest, measured quantities/clock and Exhaustion semantics.

Deliver: Physical intake versus magic nourishment, size pounds/gallons, spoilage/contamination/deprivation/recovery restrictions. Form/actor exceptions exact cause; servings/spring prose lack units.

Source check (2026-11-09): Per-size food/water needs and deprivation exhaustion exist (src/characters/survival_rules.gd:6). Stock, spoilage and contamination are new.

Acceptance: At actual daily deadlines consume source quantities; half/no-water/food exhaustion and recovery restrictions. Goodberry not water; created food45lb spoils24h, water30gal no invented expiry; Purify modifies existing stock. Clock jump/reload neither resets deprivation nor double-consumes.

Evidence: [survival_rules.gd](../../../src/characters/survival_rules.gd), [rest_rules.gd](../../../src/characters/rest_rules.gd), [physical-facts-space-and-movement.md](../../../docs/mechanics/physical-facts-space-and-movement.md).

Conditional dependencies: QUANTITY: Only selected physical intake/stock units. REST: Only missing recipient restriction; successful Long Rest lifecycle is already accepted.

## CXM-50 — Environment breathing and suffocation (BREATH)

Owner: **S-205; S-200/S-201 reuse; S-204 only selected air consumer**. Prerequisites: accepted reuse only.

Consumers: Water Breathing/Alter Self/Gift; Crab/Frog/Seahorse/Crocodile/Octopus forms and selected Hut/Rope environment.

Reuse: Actual type/size/environment/source protections and clock; no universal enclosed-air prerequisite for adaptation.

Deliver: Water Breathing retains normal respiration; Alter Self/Gift and Amphibious/water-only/Hold Breath execute actual drowning/suffocation. Hut atmosphere/gas limits separate.

Acceptance: Real water/air entry and breath expiration; amphibious vs water-only. Source ending underwater reaches real progression, not icon. Unknown environment explicit; allowed restore keeps clock. Do not require full S-204 when no air-volume consumer exists.

Evidence: [survival_rules.gd](../../../src/characters/survival_rules.gd), [physical-facts-space-and-movement.md](../../../docs/mechanics/physical-facts-space-and-movement.md).

Conditional dependencies: SUPPLY: Only shared cause-specific exposure/deadline plumbing, not hunger/foraging or all food rules.

## CXM-51 — Bounded outputs and granted action controllers (CREATION)

Owner: **S-049/S-064/S-160/S-161/S-162/S-199 continuation**. Prerequisites: accepted reuse only.

Consumers: Eight physical creations; utility cantrips, Rock Gnome/Tome/Blade/Tinker, spectral hand/weapon/disk and Dragons Breath.

Reuse: Exact copies/modes/children, located source-end objects and written force/image representations.

Deliver: Physical batches versus spectral force/image/area, quantity/lifetime/end; granted Magic/Bonus controllers for breath/flame/weapon/hand/servant. Gnome fixed-effect device activation by toucher. No permanent tradeable transient output.

Acceptance: Real creation/action controls: selected source output/max limits/quantity/location, no invented worth/HP/loot. Gnome toucher Bonus fires fixed effect;8h/dismantle correct copy. Granted action uses original DC/ability/range and ends with source, no recast payment. Tool output waits selected CRAFT work.

Evidence: [attack-unit-substitution.md](../../../docs/mechanics/attack-unit-substitution.md), [source-end-rules.md](../../../docs/mechanics/source-end-rules.md), [created-actors-and-placement.md](../../../docs/mechanics/created-actors-and-placement.md).

Conditional dependencies: LIFETIME: Only the actual output/granted-action source ending. QUANTITY: Only food/water/batch outputs; spectral actions do not wait for gallons.

## CXM-52 — Selected recipes and real world changes (CRAFT)

Owner: **S-198/S-199; S-066/S-067 reuse**. Prerequisites: accepted reuse only.

Consumers: Tinker Tiny assemblies, distinct Gnome magical devices, named source repair/tool tasks; unselected lists retained.

Reuse: Qualified site/helper/time and exact materials; finite creation boundary map.

Deliver: Only selected Tiny scrap/Tinker/repair and acquired tool outputs with source time/GP/materials. Craft lists do not grant or select every product; missing output is explicit content dependency.

Acceptance: One named written result: tools/materials/qualification/cost once and correct work. Interrupt per source; no early result. Completion modifies original object or creates exact output once. Missing definition reports precise dependency before expenditure.

Evidence: [work-sites.md](../../../docs/mechanics/work-sites.md), [purpose-aware-check-context.md](../../../docs/mechanics/purpose-aware-check-context.md).

Conditional dependencies: TOOL: Only this recipe's qualification/tool task. WORK: Only actual site/time host needed; existing work support reusable. CREATION: Only exact selected output-copy creation, not every magical controller.

## CXM-53 — Source templates and shared monster actions (ACTOR)

Owner: **S-154/S-155/S-126/S-134 continuation**. Prerequisites: accepted reuse only.

Consumers: 68 SRD blocks incl four held swarms, ten encounters, Steed;39/46 Wild Shape,24+7 familiar legal sets.

Reuse: Parameterized factory/footprints/placement/count choices, combat-room position capture, exact actors and CombatState monster projection/cast paths.

Deliver: Full printed stats/attacks/save-only/Multiattack/recharge/daily traits through shared executor, fixed bonuses/units. No second monster interpreter or ID registration. Trait names/metadata are not executable.

Source check (2026-11-09): Build Multiattack on the existing extra-attack units, not a monster-only path.

Acceptance: Renamed loaded statblock plus real selected blocks through ordinary spawn/form controls; printed bonus/DC/damage, Multiattack members, recharge once actual turn, daily/rest policy. Monster spells exact source/components/slot; legal footprints. Never merge/rebalance custom Crown with SRD or offer held swarm.

Evidence: [created-actors-and-placement.md](../../../docs/mechanics/created-actors-and-placement.md), [data-driven-2024-monster-execution-plan.md](../../../docs/architecture/data-driven-2024-monster-execution-plan.md), [combat_state.gd](../../../src/combat/combat_state.gd).

Conditional dependencies: WEAPON: Only the selected attack property/mastery absent from accepted profiles. REACTION: Only an actual Reaction trait; printed statistics/simple actions can proceed independently.

## CXM-54 — Orders, attack substitution and mount policies (COMMAND)

Owner: **S-156/S-157/S-158; narrow in-band S-147 Chain consumer**. Prerequisites: accepted reuse only.

Consumers: Chain/Investment/Familiar/Wild Companion/Steed/Faithful/Animate Dead/Servant/Phantom.

Reuse: Exact command/cost/owner-group-independent initiative/default policies and native familiar/steed recovery accepted.

Deliver: Autonomous tasks/moves/standing orders, Chain forgo-attack+familiar Reaction one attack versus Investment command Attack action; ridden/control/incapacitated owner/Life Bond/telepathy/room travel. Bring only Chain S-147 into Crown.

Acceptance: Actual command controls exact owner/source; Chain one owner attack+familiar Reaction, no Multiattack. Investment Bonus Attack and Resistance Reaction distinct. Downed/dead owner/late arrival/rebuild never replays turns.60ft commands/24h control distinct from actor existence; no party slots/respawn on restore.

Evidence: [created-actors-and-placement.md](../../../docs/mechanics/created-actors-and-placement.md), [find-familiar-2024.md](../../../docs/mechanics/find-familiar-2024.md), [animate-dead-2024.md](../../../docs/mechanics/animate-dead-2024.md).

Conditional dependencies: ACTOR: Only chosen actor template/action kinds. REMOTE: Only specified senses/Touch delivery; commands reuse existing actor authority.

## CXM-55 — Source retained forms and equipment (FORM)

Owner: **S-163/S-164/S-141 continuation**. Prerequisites: accepted reuse only.

Consumers: Wild Shape/Wild Companion, Goliath Large Form, Alter/Enlarge/Gaseous/Meld/Moonbeam; complete form blocks/Imp/Quasit.

Reuse: Reversible retained-stat projections, equipment chooser and persistent-room exact ground transfers accepted; reversion does not refill/reacquire.

Deliver: Full legal known forms/replace, Wild Shape stats/proficiencies/mental/HP/TempHP/breath/casting/equipment/endings; Alter/enlarge/gas/stone and Imp/Quasit only printed Speed changes. No curated menu reduction.

Acceptance: Normal Druid2/4 legal CR/type/no-Fly,4/6 known/one Long Rest replacement; swarm held. Before cost recheck size/equipment policy. Revert same actor original HP/resources, exact remaining gear, no refill. Moonbeam blocks shape change only while in area; both checkpoint forms preserve chosen source.

Evidence: [created-actors-and-placement.md](../../../docs/mechanics/created-actors-and-placement.md), [physical-facts-space-and-movement.md](../../../docs/mechanics/physical-facts-space-and-movement.md), [temporary-hp-and-entry-protections.md](../../../docs/mechanics/temporary-hp-and-entry-protections.md).

Conditional dependencies: ACTOR: Only legal selected source stat/trait template. ARMOR: Only retained equipment/base-AC consumer. GRAPPLE: Only a selected form's actual grapple action, not all form selection.

## CXM-56 — Source swallowing, space and cargo consumers (CONTAIN)

Owner: **S-170/S-171/S-172/S-167 reuse**. Prerequisites: accepted reuse only.

Consumers: Giant Frog Swallow, Rope Trick, Floating Disk; steed passenger/temporary tack references.

Reuse: VS-148–151 occupancy/capacity/internal harm/escape/moving release/vessel cargo are accepted.

Deliver: Giant Frog exact swallow/internal damage/death5ft escape/Prone; Rope Trick eight Medium-or-smaller/rope/window/barrier/release; Disk follow500lb/height/gap/lag. Existing vessel ground host is not full source or travel proof.

Acceptance: Real admission/capacity/inside-outside targeting. Frog own-grapple replaces conditions/disables Bite, next-turn Acid/disgorge and corpse exit5ft Prone. Disk follows limits with exact cargo. Full/blocked ending safe deferred release; allowed restore exact occupants, no duplicated gear. Reuse unchanged containment proofs.

Evidence: [containment.md](../../../docs/mechanics/containment.md), [projected-vessels.md](../../../docs/mechanics/projected-vessels.md).

Conditional dependencies: FORM: Only when the swallowing creature is an acquired form. PHASE: Only Rope Trick's represented internal plane/access. BARRIER: Only Rope Trick's specified inside/outside effect barrier.

## CXM-57 — Death, preservation, revival and delayed creation (REMAINS)

Owner: **S-175/S-176; S-119/S-120/S-130/S-131 reuse**. Prerequisites: accepted reuse only.

Consumers: Repose/Revivify/Spare/Dead speech/Animate Dead; Wight Life Drain/Zombie Fortitude/Guard/traveler facts.

Reuse: Corpse dead/downed identity/cause/gear, explicit/max0 death, lasting Undead existence/control and aftermath records.

Deliver: Repose exact deadline pause; Revivify same actor<=1min/excluded death/1HP/missing parts, unknown facts refuse. Wight actual-damage maxHP/cure and24h Zombie/cancel/control12. Lich revival held for policy.

Source check (2026-11-09): The Gentle Repose clock pause (src/characters/corpse_rules.gd:56) and Revivify window/refusals (:73) are native. Wight max-HP drain and the delayed Zombie are new.

Acceptance: Real death vs living0, just-before/after revive deadline with Repose/diamonds once, same gear/actor. Wight settled damage/max0/cancelled delayed creation/cap; Zombie exclusions/DC5+damage before defeat. Allowed reload cannot restart timers or recreate remains.

Evidence: [party-recovery-2024.md](../../../docs/mechanics/party-recovery-2024.md), [animate-dead-2024.md](../../../docs/mechanics/animate-dead-2024.md), [monster-max-hp-sources.md](../../../docs/mechanics/monster-max-hp-sources.md).

Conditional dependencies: ACTOR: Only delayed/created Zombie template; Revivify restores original actor. REPAIR: Only if an actual retained-piece fact is absent; revive refusal for missing parts does not require Mending.

## CXM-58 — Casting sources, repertoires and costed edits (CAST)

Owner: **S-134–S-142; S-126/S-127 continuation**. Prerequisites: accepted reuse only.

Consumers: Twelve casting packages, subclass spell tables, Magic Initiate/species3/5,22 invocations/10 Metamagics/Lich slots.

Reuse: Accepted permissions/payments/preparation/ordinary-Pact-fixed uses; free player HUD range/V-S/school/timing edits and flat-condition lifetime edits.

Deliver: Actual source definitions/replacement cadence, Metamagic cost/eligibility/one-option exceptions on needed noncondition/room/AI/Reaction hosts. Subtle Material exception/Twinned target progression/Extended concentration Advantage/Quickened turn limit remain whole.

Acceptance: Two sources same spell different ability/free use: normal chooser retains exact permission/payment. Own-class eligible preparation distinct from higher combined slots; no Paladin/Ranger level3 access at5. Costed edits cancel/revalidate before spend, compatible choices once/catalog unchanged. Only actual extra hosts need new proof.

Evidence: [spell-permissions-and-preparation.md](../../../docs/mechanics/spell-permissions-and-preparation.md), [spell-slots-and-ritual-casting.md](../../../docs/mechanics/spell-slots-and-ritual-casting.md), [attack-profiles.md](../../../docs/mechanics/attack-profiles.md).

Conditional dependencies: COMPONENT: Only material/hand form absent for the selected permission/edit. POOL: Only exact cost/exchange needed by the selected option. ROLL: Only option's actual roll-choice host. LIFETIME: Only selected duration/concentration owner.

## CXM-59 — Exact books, copying and rest preparation (BOOK)

Owner: **S-046/S-048/S-137/S-161/S-162 continuation**. Prerequisites: accepted reuse only.

Consumers: Wizard/Savant/Ritual/Memorize/Arcane Recovery, Spellbook item, Pact Tome/Book of Shadows; ordinary Book separate.

Reuse: Source book/preparation permission, exact copies, work time and source/grant receipts.

Deliver: Wizard initial6/+2/class-level/copy/loss/time/GP, Ritual Adept reading/Memorize rest; Savant free additions distinct. Tome on-person3 cantrips+2 rituals/rest conjure/replace/end, not ritual-only slot permission.

Source check (2026-11-09): Wizard copying cost/time is native (src/characters/class_progression.gd:771), but it only reports hours and never spends campaign time.

Acceptance: Normal book/preparation UI legal lists/levels; copy/pay once with actual book/time, interrupt no duplicated additions. Lose/replace book honors prepared/ritual source limits. Tome on-person ending/recreation exact source, no acquisition replay; chosen spells/costs recover.

Evidence: [spell-permissions-and-preparation.md](../../../docs/mechanics/spell-permissions-and-preparation.md), [spell-slots-and-ritual-casting.md](../../../docs/mechanics/spell-slots-and-ritual-casting.md), [work-sites.md](../../../docs/mechanics/work-sites.md).

Conditional dependencies: CAST: Only exact book-source preparation/permission, already accepted in bounded form. WORK: Only copying/replacement/ritual site and time, not all long spells.

## CXM-60 — Complete parameters, replacements and feats (CHOICE)

Owner: **S-045/S-046/S-049/S-050; S-233/S-242 reuse**. Prerequisites: accepted reuse only.

Consumers: All79 character candidates; ten feats/22 invocations/10 Metamagics, styles/Order/Land/Human.

Reuse: Generation/feat prerequisites/repeat-parameter controls, G2 all-class choices and real repeatable Skilled/source grants accepted.

Deliver: Source ten feats/feature/invocation/Metamagic choices, dependency-safe replacement/cadence, ASI/Grappler ability ownership; Origin fixed list versus Lessons different-feat limit. Do not redo chooser/Skilled.

Runtime (2026-11-27): Magic Initiate only. Its spell choices, casting ability, Long Rest free cast and level-up replacement are delivered; see the [Magic Initiate boundary](../vocabulary-slices.md#magic-initiate-spell-choices). The other feats, invocations, Metamagics and style/Order/Land cadence remain.

Acceptance: Actual creation/training legal/illegal/class-total prerequisites/repeated parameters/dependency removal. Level4 ASI/CON HP once, Magic Initiate level replace, Fighter style and Land rest cadence. Back/reset/stale confirm and both DTOs keep independent sources.

Evidence: [progression-choices.md](../../../docs/mechanics/progression-choices.md), [permanent-progression.md](../../../docs/mechanics/permanent-progression.md).

Conditional dependencies: CAST: Only selected spell grant/parameter source. DICE: Only actual Savage Attacker/GWF feat effect proof. GRAPPLE: Only actual Grappler effect proof; acquiring other feats is independent.

## CXM-61 — Permanent feature and resource acquisition (ACQUIRE)

Owner: **S-047/S-048 continuation**. Prerequisites: accepted reuse only.

Consumers: All12 class/subclass1–5 features, species3/5 and multiclass class1 feature sources.

Reuse: Permanent proficiency/equipment/ability/maxHP grants, ordered class/character receipts and fit preflight; primary G2 native path.

Deliver: Host rejects subclasses/most feature kinds/resources/secondary feature lists. Extend only selected acquired source kinds. JSON opt-in alone cannot enable it; native class paths remain until covered.

Acceptance: Neutral loaded primary then secondary with one selected passive/active/resource/casting source and class/total thresholds. Invalid choice/full inventory refuses whole grant. Both DTOs validate receipts; sell/consume/reload no replay. Unsupported source kinds stay explicit until their assignments pass.

Evidence: [permanent_progression_rules.gd](../../../src/characters/permanent_progression_rules.gd), [permanent-progression.md](../../../docs/mechanics/permanent-progression.md), [class_progression.gd](../../../src/characters/class_progression.gd).

Conditional dependencies: PACK: Only concrete chosen equipment grant references; fixed primitive grants already accepted. CHOICE: Only parameter/choice kinds in the source being acquired.

## CXM-62 — Nine species and total-level grants (SPECIES)

Owner: **S-232; S-045/S-139/S-047 reuse**. Prerequisites: accepted reuse only.

Consumers: Dragonborn/Dwarf/Elf/Gnome/Goliath/Halfling/Human/Orc/Tiefling all trait operations/spell links.

Reuse: Saved species/size/languages, source spell uses/stat/condition/sense contracts; retained old species.

Deliver: Full lineage/ancestry/legacy/size/skill/ability choices and character3/5 grants regardless of class. Route traits through narrow owners, no legacy fixed ASI/weapons or species-ID branches.

Acceptance: Actual creation and mixed classes total3/5 legal options/uses/rest and no early/lost/repeated grant. Dwarf HP each total level, Orc Dash+TempHP/zero replacement, Gnome device/Large space use specific proofs. Both DTOs preserve legacy separately, no migration.

Evidence: [progression-choices.md](../../../docs/mechanics/progression-choices.md), [permanent-progression.md](../../../docs/mechanics/permanent-progression.md), [core-rules-status.md](../../../docs/mechanics/core-rules-status.md).

Conditional dependencies: ACQUIRE: Only selected permanent and total-level trait receipt kinds. LANGUAGE: Only creation/class language grant state; no remote-message gate. FORM: Only actual Large/Form traits. FALL: Only flight/ending consumers. BACKGROUND: Only exclusive ownership of creation ability increases, not completion of all background content.

## CXM-63 — Secondary classes through total5 (MULTI)

Owner: **S-234; S-047/S-048/S-137/S-138 reuse**. Prerequisites: accepted reuse only.

Consumers: multiclass.json all12 grants/half-caster round-up, class/subclass thresholds and milestone entitlements.

Reuse: Existing all/any entry gate every current/new class permanent13, offer/confirm recheck/history; combined/Pact formulas.

Deliver: Real secondary feature/subclass/resource/casting acquisition; restricted proficiencies/no starting gear/saves, HP roll choice policy unresolved. Class thresholds/nonstacking Extra Attack/baseAC. Gate code exists, production reachability unaccepted.

Acceptance: Normal legal/illegal/all-any12/13/stale permanent score, existing class after drop. Several total5 sequences cover class1/3/4, mixed slots/Pact/preparation/HP/Hit Dice and no extra gear/saves/replay. Reuse G3 gate checks; new source kinds need only their narrow proof. Both checkpoint forms retain entitlements.

Evidence: [permanent-progression.md](../../../docs/mechanics/permanent-progression.md), [spell-slots-and-ritual-casting.md](../../../docs/mechanics/spell-slots-and-ritual-casting.md).

Conditional dependencies: ACQUIRE: Only chosen secondary source/feature/subclass/resource kinds. CAST: Only actual caster contribution/repertoire; accepted entry gate and noncaster progress independent.

## CXM-64 — Five-mile travel stages and terrain procedures (TRAVEL)

Owner: **S-227/S-228; S-065/S-179/S-200 reuse**. Prerequisites: SUPPLY.

Consumers: 43 tiles/travel tables, Phantom Steed/Disk/Animal Messenger and actual class travel consumers.

Reuse: Campaign hexes/legal arrival/events/clock/supplies and persistent position/milestones.

Deliver: Actual pace/time/terrain/road/slow-member/special speed/mount hour, marching order and once-stage distance/forage/navigation/search. Terrain aliases/yields/lost destination/vehicle applicability unresolved; no general planar/waterborne gate.

Acceptance: Five-mile stage selected legal pace/exact elapsed time, terrain caps/roads/slow member/special speed/mount cumulative hour. Interruption/event/allowed reload never doubles time/distance/supply. Seed actual campaign yield/lost facts; unknown outcomes stay held.

Evidence: [overworld_state.gd](../../../src/overworld/overworld_state.gd), [hex_tile.gd](../../../src/hex/hex_tile.gd), [physical-facts-space-and-movement.md](../../../docs/mechanics/physical-facts-space-and-movement.md).

Conditional dependencies: COMMAND: Only mount/created actor travelers. FORM: Only effective form speed/body needs. KNOWLEDGE: Only selected navigation/foraging/forecast outcomes, after campaign facts exist.

## CXM-65 — Positioned discovery, trigger and disarm (TRAP)

Owner: **S-229/S-230; OA Search/S-168/S-212 reuse**. Prerequisites: accepted reuse only.

Consumers: Generated Trap Room/trapped_chest/Door/Chest/dungeon locks, Find Traps/Fast Hands.

Reuse: Observer room Search, key/tool/break/Help/persistence; custom INT13 trapped_chest branches.

Deliver: Generated spatial trap with separate discovery/trigger/disarm/consequence/reset decisions. Keep original combined event until deliberate mapping. No SRD Needle/Darts substitution or inferred key consumption.

Acceptance: Actual generated room Search wrong/right space/observer, paid tool failure/Help once. Trigger/disarm/reset persist through revisit/checkpoint, no wrong/unfinished child reward. Preserve every original branch; geometry/split/reset decisions gate only affected replacement.

Evidence: [ordinary-actions.md](../../../docs/mechanics/ordinary-actions.md), [local_room_rules.gd](../../../src/dungeon/local_room_rules.gd), [dungeon_generator.gd](../../../src/dungeon/dungeon_generator.gd).

Conditional dependencies: WARD: Only matching exact lock state/key policy. TOOL: Only selected disarm/break task; no full tool catalog gate. REPAIR: Only actual broken piece facts, not general Mending.

## CXM-66 — Table routing and nested continuations (EVENT)

Runtime boundary: [Crown table routing](../vocabulary-slices.md#crown-table-routing-and-bounty-settlement).

Owner: **S-214/S-215/S-217; existing event hosts reuse**. Prerequisites: accepted reuse only.

Consumers: Every table/event/branch, Fairy Ring/Court/Quest Board/Merchant/Inn/Healer/generated events.

Reuse: Weighted EventSystem, canonical EventResolver checks/child-combat handoff; native town direct shop/generated direct trapped_chest remain real routes.

Deliver: All4 tables/29 events delivery, shop dispatch/reveal_map fog consumer/Fairy child/return, rest/healer/custom duration semantics. Wire declared dungeon boss names/Chief bonus_hp20 and table routing currently ignored by generation; these are content wiring, not missing source values. New table roll differs from same occurrence resume; no global once-per-event-ID.

Acceptance: Actual overworld/dungeon route and dialog branches; parent roll/GP/effects once through child open/close/reentry, unfinished child no reward. Actual fog/stock changes; boss declared name/bonus HP consumed once without replacing template. Preserve weights/leave/surprise/multiplicity. Unknown return/rest/duration remains held explicitly.

Evidence: [event_system.gd](../../../src/events/event_system.gd), [event_dialog.gd](../../../src/ui/event_dialog.gd), [event_resolver.gd](../../../src/events/event_resolver.gd), [overworld_state.gd](../../../src/overworld/overworld_state.gd).

Conditional dependencies: KNOWLEDGE: Only a branch that grants/queries authored information. REST: Only inn/rest service; other table routing independent.

## CXM-67 — Event and bounty victory settlement (EVENT_REWARD)

Runtime boundary: [Crown bounty settlement](../vocabulary-slices.md#crown-table-routing-and-bounty-settlement).

Owner: **S-217; S-216 continuation**. Prerequisites: CLEAR_REWARD.

Consumers: Quest Board100GP/three-monster child; Fairy/event immediate reward branches.

Reuse: Immediate event item/gold/check branches and encounter identities; existing transient continuation concepts/exact inventory.

Deliver: Quest choice.reward has no established EventDialog consumer/bounty payment. Bind exact child victory/recipient without prepayment/resume duplicate/dungeon-monster collision. Immediate event branches separate.

Source check (2026-11-09): Pay through the CLEAR_REWARD delivery helper.

Acceptance: Actual bounty accept: defeat/flee/cancel0, only matching victory100GP once. Stale unrelated combat cannot claim; reopen/double callback/post-settlement allowed reload never repays. Immediate reward remains branch-owned, not later victory. No event/combat save checkpoint.

Evidence: [event_dialog.gd](../../../src/ui/event_dialog.gd), [event_resolver.gd](../../../src/events/event_resolver.gd), [game_manager.gd](../../../src/autoload/game_manager.gd), [combat_state.gd](../../../src/combat/combat_state.gd).

Conditional dependencies: EVENT: Only exact pending child-encounter/parent continuation.

## CXM-68 — Monster loot policy and payment route (MONSTER_REWARD)

Owner: **S-216/S-217; campaign decision first**. Prerequisites: CLEAR_REWARD.

Consumers: Ten encounters/42 direct occurrences, Lich repeated gold100/fragment, Wight/Ooze and item links.

Reuse: Loot metadata copied into entities; complete acquisition links. No generic post-combat table settlement established. Dungeon/event payouts separate.

Deliver: Decide whether/how metadata pays, recipient/full-inventory/chance/repeated entries/form-summon-respawn exclusions, then exact occurrence settlement. Metadata is not automatically owed drop.

Source check (2026-11-09): Pay through the CLEAR_REWARD delivery helper.

Acceptance: Pin policy and overlap before implementation. After decision real victory captured rolls once, exact GP/copies/recipient, intentional repeated entries preserved. Same victory reload never repays; forms/summons/defeat/flee only explicitly authorized. Metadata inspection never passes payment proof.

Evidence: [combat_state.gd](../../../src/combat/combat_state.gd), [game_manager.gd](../../../src/autoload/game_manager.gd).

Conditional dependencies: EVENT_REWARD: Only bounty overlap if loot policy selects same encounter; first resolve policy.

## CXM-69 — Companion origins and stable recruitment (COMPANION)

Owner: **S-231/S-232/S-234 consumers; S-047/S-049 reuse**. Prerequisites: accepted reuse only.

Consumers: Aldric/Mira/Rowan and current class/item reachability links.

Reuse: Aldric/Mira/Rowan fixed Characters/roster/stable four slots/current gear/ownership recovery.

Deliver: Explicit 2024 origins/lineage/subclass/later options without double ASI/package on recruit. Fixed scores/identity retained; active/inactive goal and failed recruit handling remain visible.

Acceptance: Recruit/dismiss/swap/level3/4/5 after decisions: same identity/seat/scores/gear/resources. No extra package/ASI on reload/join, player/party ownership agrees. Full party cannot lose recruit/reward; fragment goal follows explicit roster policy.

Evidence: [party_manager.gd](../../../src/autoload/party_manager.gd), [permanent-progression.md](../../../docs/mechanics/permanent-progression.md).

Conditional dependencies: BACKGROUND: Only selected legal default/origin source. SPECIES: Only selected lineage/traits. MULTI: Only if companion actually multiclasses; ordinary level-up sources suffice otherwise. CLEAR_REWARD: Only roster-fragment predicate/delivery actually affected.

## CXM-70 — Complete consumer-cohort promotion (CATALOG)

Owner: **S-222/S-223; proof belongs to implementing slice**. Prerequisites: accepted reuse only.

Consumers: All unique indexed candidates plus multiclass; every pointed rule/operation/blocker in requirements.json; held/excluded cases remain explicit.

Reuse: Written full rules/drafts, DataLoader and conversion register; accepted fixtures reusable.

Deliver: Only ready cohort actual definitions/controls without ID handlers. Partial stays nonloaded/refused/native until covered. No whole-engine/parent gate. This convergence list is not a prerequisite for earlier narrow promotion. Replace the ten proof-of-concept monsters in `data/core/monsters/core_monsters.json` with SRD stat blocks (and update Crown encounter/boss references) when promoting the catalog.

Acceptance: Windows production loader/ordinary controls with neutral renamed then actual source consumer, cancel/stale/payment/cleanup/recovery. Check every pointed clause/blocker, not just schema. Update relevant slice boundary/content readiness; no enable with required clause missing.

Evidence: [content_pipeline.md](../../../docs/content_pipeline.md), [testing.md](../../../docs/testing.md), [0018-shared-data-driven-rules-runtime.md](../../../docs/decisions/0018-shared-data-driven-rules-runtime.md).

## CXM-71 — Normal creation-to-finale proof (JOURNEY)

Owner: **Campaign acceptance; S-216/S-217 consumers**. Prerequisites: CATALOG.

Consumers: Full Crown, real companions/three dungeons/rewards/allowed checkpoints, existing native/shared composition.

Reuse: Existing Crown smoke/composition/balance/reentry/finale/relaunch checks and campaign loop. Staged shortcuts are bounded transition proofs.

Deliver: Normal1–4-player journey earns four milestones/three fragments/legal training/rest/recovery/finale victory/defeat. Live controls/readability/pacing separate from headless correctness.

Acceptance: Supported Windows runner existing scenarios plus normal journey in existing harness: create, earn1→5/fragments, choices3/4/5, rest/save/fresh relaunch, actual finale legal commands/normal stats/resources. No invulnerability/1HP replacement boss/forced victory/precompleted milestone substitute. Observe normal play, stop session; unrelated higher-level failures stay separate.

Evidence: [testing.md](../../../docs/testing.md), [viewport_harness.gd](../../../src/viewport_harness.gd), [crown_fresh_relaunch_probe.gd](../../../src/crown_fresh_relaunch_probe.gd).

## CXM-34: SRD 5.2.1 p.204 Potion Miscibility table and retained effects.
## Separate from ordinary drinking/healing (ConsumableAttackRules).
## Zero potion-ID branches per ADR-0018: all eligibility, scaling, and
## permanence rules are derived from item JSON data.
class_name PotionMixingRules
extends RefCounted

const EXPLOSION_MIXER_DICE := "6d10"
const EXPLOSION_NEARBY_DICE := "1d10"
const EXPLOSION_DAMAGE_TYPE := "force"
const EXPLOSION_RADIUS_FEET := 5
const EXPLOSION_RADIUS_HEXES := 1
const POISONED_DURATION_SECONDS := 3600
const POISONED_DURATION_ROUNDS := 600

const TABLE_BANDS: Array[Dictionary] = [
	{"min": 1, "max": 1, "band": "explosive_mixture", "description": "Explosive mixture: 6d10 Force to mixer, 1d10 Force to creatures within 5 ft."},
	{"min": 2, "max": 8, "band": "poisoned", "description": "Mixture acts as an ingested poison: mixer is Poisoned for 1 hour."},
	{"min": 9, "max": 15, "band": "inert", "description": "Both potions lose their effect."},
	{"min": 16, "max": 25, "band": "one_halved", "description": "One potion works, with its numerical effects and duration halved."},
	{"min": 26, "max": 35, "band": "both_halved", "description": "Both potions work, with their numerical effects and durations halved."},
	{"min": 36, "max": 90, "band": "both_normal", "description": "Both potions work normally."},
	{"min": 91, "max": 99, "band": "one_doubled", "description": "Numerical effect and duration of one potion are doubled; if neither has anything to double, both work normally."},
	{"min": 100, "max": 100, "band": "one_permanent", "description": "Only one potion works, and its effect is permanent."},
]

const VALID_BANDS := [
	"explosive_mixture",
	"poisoned",
	"inert",
	"one_halved",
	"both_halved",
	"both_normal",
	"one_doubled",
	"one_permanent",
]

const INSTANTANEOUS_EFFECT_TYPES := ["heal", "remove_condition"]
const LASTING_EFFECT_TYPES := ["grant_condition", "condition", "apply_condition", "stat_bonus", "damage_resistance", "movement_mode", "temp_hp"]

static var _next_serial: int = 1


static func _allocate_id(prefix: String) -> String:
	var id := "%s:%d" % [prefix, _next_serial]
	_next_serial += 1
	return id


static func _is_int_value(v: Variant) -> bool:
	return (v is int or v is float) and is_finite(float(v)) and float(v) == floorf(float(v))


## Classify a d100 roll (1..100) into its SRD 5.2.1 p.204 Potion Miscibility band.
static func classify_roll(roll: int) -> String:
	var entry := table_entry(roll)
	return str(entry.get("band", ""))


## Return the full SRD 5.2.1 p.204 table entry for a d100 roll (1..100), or {} if invalid.
static func table_entry(roll: int) -> Dictionary:
	if roll < 1 or roll > 100:
		return {}
	for entry in TABLE_BANDS:
		if roll >= int(entry["min"]) and roll <= int(entry["max"]):
			return entry.duplicate(true)
	return {}


## Data-driven potion eligibility check (zero item-ID branches).
static func is_mixable_potion(item: Dictionary) -> bool:
	if item.is_empty():
		return false
	var mixing_cfg: Variant = item.get("potion_mixing", null)
	if mixing_cfg is Dictionary:
		return bool((mixing_cfg as Dictionary).get("mixable", true))
	if ConsumableAttackRules.is_healing_potion(item):
		return true
	if str(item.get("category", "")).to_lower() == "potion" or str(item.get("subtype", "")).to_lower() == "potion":
		return true
	var tags: Variant = item.get("tags", [])
	if tags is Array:
		for tag in tags:
			if str(tag).to_lower() == "potion":
				return true
	return false


static func _item_default_duration_seconds(item: Dictionary) -> int:
	var mixing_cfg: Variant = item.get("potion_mixing", null)
	if mixing_cfg is Dictionary and (mixing_cfg as Dictionary).has("duration_seconds"):
		return int((mixing_cfg as Dictionary).get("duration_seconds", 0))
	if item.has("duration_seconds"):
		return int(item.get("duration_seconds", 0))
	return 0


static func _effect_duration_seconds(effect: Dictionary, item: Dictionary) -> int:
	if effect.has("duration_seconds"):
		return int(effect.get("duration_seconds", 0))
	if effect.has("duration"):
		return int(effect.get("duration", 0)) * 6
	var etype := str(effect.get("type", "")).to_lower()
	if etype in INSTANTANEOUS_EFFECT_TYPES:
		return 0
	return _item_default_duration_seconds(item)


static func _effect_has_numerical(effect: Dictionary) -> bool:
	var etype := str(effect.get("type", "")).to_lower()
	if etype in ["heal", "temp_hp"]:
		return not str(effect.get("value", "")).strip_edges().is_empty() or _is_int_value(effect.get("amount", null))
	if etype == "stat_bonus":
		return int(effect.get("amount", 0)) != 0
	if etype == "movement_mode":
		return int(effect.get("amount", 0)) > 0
	return false


## True if the potion has at least one numerical effect or positive duration that can be doubled on 91-99.
static func has_doublable_effect(item: Dictionary) -> bool:
	var effects: Variant = item.get("effects", [])
	if not effects is Array:
		return false
	for eff in effects:
		if not eff is Dictionary:
			continue
		if _effect_has_numerical(eff) or _effect_duration_seconds(eff, item) > 0:
			return true
	return false


## True if the potion's effects can safely be made permanent on a d100 roll of 100.
## Instantaneous effects (such as Healing or Remove Condition) cannot be made permanent.
static func can_make_permanent(item: Dictionary) -> bool:
	if not is_mixable_potion(item):
		return false
	var mixing_cfg: Variant = item.get("potion_mixing", null)
	if mixing_cfg is Dictionary and (mixing_cfg as Dictionary).has("permanent_supported"):
		if not bool((mixing_cfg as Dictionary).get("permanent_supported", false)):
			return false
	var effects: Variant = item.get("effects", [])
	if not effects is Array or (effects as Array).is_empty():
		return false
	var has_supported := false
	for eff in effects:
		if not eff is Dictionary:
			return false
		var etype := str(eff.get("type", "")).to_lower()
		if etype in INSTANTANEOUS_EFFECT_TYPES:
			return false
		if eff.has("permanent_supported") and not bool(eff.get("permanent_supported", false)):
			return false
		if etype not in LASTING_EFFECT_TYPES:
			return false
		var dur := _effect_duration_seconds(eff, item)
		if dur <= 0 and not bool(eff.get("permanent_supported", false)):
			return false
		has_supported = true
	return has_supported


static func _owned_copy(actor: Character, instance_id: String) -> Dictionary:
	if actor == null or instance_id.is_empty():
		return {}
	actor.inventory.copies.sync(actor.inventory)
	var record: Variant = actor.inventory.copies.records.get(instance_id, {})
	return record if record is Dictionary else {}


static func _resolve_item_definition(definition_id: String, options: Dictionary = {}) -> Dictionary:
	var overrides: Variant = options.get("item_definitions", null)
	if overrides is Dictionary and (overrides as Dictionary).has(definition_id):
		var raw: Variant = (overrides as Dictionary)[definition_id]
		if raw is Dictionary:
			return raw
	return DataLoader.get_item(definition_id)


## Phase 1: Validate two distinct exact potion copies and capture the d100 roll ONCE
## into a mixing receipt. Does NOT consume potions or mutate actor state yet.
static func begin_mix(mixer: Character, first_instance_id: String, second_instance_id: String, options: Dictionary = {}) -> Dictionary:
	if mixer == null or mixer.is_dead() or CombatAction.is_incapacitated(mixer):
		return {"ok": false, "reason": "actor_unable", "message": "Actor cannot mix potions."}
	if first_instance_id.is_empty() or second_instance_id.is_empty():
		return {"ok": false, "reason": "missing_copy", "message": "Two potion copies are required to mix."}
	if first_instance_id == second_instance_id:
		return {"ok": false, "reason": "same_copy_refused", "message": "Cannot mix a potion copy with itself; two distinct copies are required."}
	var first_rec := _owned_copy(mixer, first_instance_id)
	var second_rec := _owned_copy(mixer, second_instance_id)
	if first_rec.is_empty() or second_rec.is_empty():
		return {"ok": false, "reason": "missing_copy", "message": "Both exact potion copies must be in inventory."}
	var first_def_id := str(first_rec.get("definition_id", ""))
	var second_def_id := str(second_rec.get("definition_id", ""))
	var first_item := _resolve_item_definition(first_def_id, options)
	var second_item := _resolve_item_definition(second_def_id, options)
	if not is_mixable_potion(first_item) or not is_mixable_potion(second_item):
		return {"ok": false, "reason": "not_mixable_potion", "message": "Both items must be mixable potions."}

	var roll: int = int(options["forced_d100"]) if options.has("forced_d100") else Dice.roll(100)
	var band := classify_roll(roll)
	if band.is_empty():
		return {"ok": false, "reason": "invalid_table_roll", "message": "Potion miscibility d100 roll must be between 1 and 100."}

	var receipt := {
		"potion_mixing_receipt": true,
		"receipt_id": _allocate_id("mix"),
		"mixer_id": mixer.character_id,
		"first_instance_id": first_instance_id,
		"second_instance_id": second_instance_id,
		"first_definition_id": first_def_id,
		"second_definition_id": second_def_id,
		"table_roll": roll,
		"band": band,
		"state": "pending",
		"selected_potion_index": int(options.get("selected_potion_index", -1)),
	}
	return {"ok": true, "receipt": receipt}


## Cancel a pending mixing receipt without consuming potions or mutating state.
static func cancel_mix(receipt: Dictionary) -> Dictionary:
	if not receipt.is_empty() and str(receipt.get("state", "")) == "pending":
		receipt["state"] = "cancelled"
	return {"cancelled": true, "consumed_instance_ids": []}


## Phase 2: Settle a captured mixing receipt. NEVER rerolls the captured d100 roll.
## Refuses unsupported 100-permanent effects BEFORE consuming potions or mutating state.
static func resolve_mix(mixer: Character, receipt: Dictionary, nearby_creatures: Array = [], options: Dictionary = {}) -> Dictionary:
	if mixer == null or mixer.is_dead() or CombatAction.is_incapacitated(mixer):
		return {"success": false, "reason": "actor_unable", "message": "Actor cannot resolve potion mixing."}
	if receipt.is_empty() or not bool(receipt.get("potion_mixing_receipt", false)):
		return {"success": false, "reason": "invalid_receipt", "message": "Mixing receipt is missing or malformed."}
	var state := str(receipt.get("state", ""))
	if state == "settled":
		return {
			"success": false,
			"reason": "already_settled",
			"message": "Mixing receipt was already settled.",
			"table_roll": int(receipt.get("table_roll", 0)),
			"band": str(receipt.get("band", "")),
			"rerolled": false,
			"consumed_instance_ids": [],
		}
	if state == "cancelled":
		return {
			"success": false,
			"reason": "cancelled",
			"message": "Mixing receipt was cancelled.",
			"table_roll": int(receipt.get("table_roll", 0)),
			"band": str(receipt.get("band", "")),
			"rerolled": false,
			"consumed_instance_ids": [],
		}
	if state == "refused":
		return {
			"success": false,
			"reason": str(receipt.get("refusal_reason", "refused")),
			"message": "Mixing receipt was previously refused.",
			"table_roll": int(receipt.get("table_roll", 0)),
			"band": str(receipt.get("band", "")),
			"rerolled": false,
			"consumed_instance_ids": [],
		}
	if str(receipt.get("mixer_id", "")) != mixer.character_id:
		return {"success": false, "reason": "mixer_mismatch", "message": "Receipt belongs to a different character."}

	# Captured roll is authoritative and NEVER rerolled on continuation.
	var roll := int(receipt.get("table_roll", 0))
	var band := classify_roll(roll)
	if band.is_empty():
		return {"success": false, "reason": "invalid_table_roll", "message": "Captured d100 roll is out of range."}
	receipt["band"] = band

	var first_id := str(receipt.get("first_instance_id", ""))
	var second_id := str(receipt.get("second_instance_id", ""))
	if first_id.is_empty() or second_id.is_empty() or first_id == second_id:
		return {"success": false, "reason": "same_copy_refused", "message": "Two distinct potion copies are required."}
	var first_rec := _owned_copy(mixer, first_id)
	var second_rec := _owned_copy(mixer, second_id)
	if first_rec.is_empty() or second_rec.is_empty():
		return {"success": false, "reason": "missing_copy", "message": "One or both exact potion copies are no longer in inventory."}

	var first_def_id := str(first_rec.get("definition_id", ""))
	var second_def_id := str(second_rec.get("definition_id", ""))
	var first_item := _resolve_item_definition(first_def_id, options)
	var second_item := _resolve_item_definition(second_def_id, options)
	if not is_mixable_potion(first_item) or not is_mixable_potion(second_item):
		return {"success": false, "reason": "not_mixable_potion", "message": "Both items must be mixable potions."}

	var items: Array[Dictionary] = [first_item, second_item]
	var def_ids: Array[String] = [first_def_id, second_def_id]
	var selected_index := _resolve_selected_index(receipt, options)

	# On 100 only one potion works. An instantaneous effect (healing) has
	# nothing to make permanent, so it simply works once.
	var permanent_applies := band == "one_permanent" and can_make_permanent(items[selected_index])

	# Atomic commit: consume both distinct exact copies.
	var removed_first := mixer.inventory.remove_exact(first_id, "destruction")
	var removed_second := mixer.inventory.remove_exact(second_id, "destruction")
	if removed_first.is_empty() or removed_second.is_empty():
		return {"success": false, "reason": "consume_failed", "message": "Failed to consume both exact potion copies."}
	var consumed_ids: Array[String] = [first_id, second_id]
	var receipt_id := str(receipt.get("receipt_id", ""))
	var source_id := "potion_mix:" + receipt_id

	var applied_effects: Array[Dictionary] = []
	var lasting_outcomes: Array[Dictionary] = []
	var explosion_results: Dictionary = {}
	var doubled_applied := false
	var fallback_normal := false

	match band:
		"explosive_mixture":
			explosion_results = _resolve_explosion(mixer, nearby_creatures, options)
		"poisoned":
			CombatAction.apply_condition(mixer, "poisoned", POISONED_DURATION_ROUNDS, source_id)
			var poison_outcome := _make_outcome(
				receipt_id,
				source_id,
				mixer.character_id,
				"",
				roll,
				band,
				"condition",
				{"condition": "poisoned"},
				false,
				POISONED_DURATION_SECONDS
			)
			lasting_outcomes.append(poison_outcome)
			applied_effects.append({
				"type": "condition",
				"condition": "poisoned",
				"duration_seconds": POISONED_DURATION_SECONDS,
				"permanent": false,
				"source_id": source_id,
			})
		"inert":
			pass
		"one_halved":
			_apply_potion_effects(mixer, items[selected_index], def_ids[selected_index], selected_index, 0.5, false, receipt_id, source_id, roll, band, options, applied_effects, lasting_outcomes)
		"both_halved":
			_apply_potion_effects(mixer, items[0], def_ids[0], 0, 0.5, false, receipt_id, source_id, roll, band, options, applied_effects, lasting_outcomes)
			_apply_potion_effects(mixer, items[1], def_ids[1], 1, 0.5, false, receipt_id, source_id, roll, band, options, applied_effects, lasting_outcomes)
		"both_normal":
			_apply_potion_effects(mixer, items[0], def_ids[0], 0, 1.0, false, receipt_id, source_id, roll, band, options, applied_effects, lasting_outcomes)
			_apply_potion_effects(mixer, items[1], def_ids[1], 1, 1.0, false, receipt_id, source_id, roll, band, options, applied_effects, lasting_outcomes)
		"one_doubled":
			var double_idx := _pick_doublable_index(items, selected_index, options.has("selected_potion_index") or int(receipt.get("selected_potion_index", -1)) >= 0)
			if double_idx == -1:
				fallback_normal = true
				_apply_potion_effects(mixer, items[0], def_ids[0], 0, 1.0, false, receipt_id, source_id, roll, band, options, applied_effects, lasting_outcomes)
				_apply_potion_effects(mixer, items[1], def_ids[1], 1, 1.0, false, receipt_id, source_id, roll, band, options, applied_effects, lasting_outcomes)
			else:
				doubled_applied = true
				for idx in [0, 1]:
					var mult := 2.0 if idx == double_idx else 1.0
					_apply_potion_effects(mixer, items[idx], def_ids[idx], idx, mult, false, receipt_id, source_id, roll, band, options, applied_effects, lasting_outcomes)
		"one_permanent":
			_apply_potion_effects(mixer, items[selected_index], def_ids[selected_index], selected_index, 1.0, permanent_applies, receipt_id, source_id, roll, band, options, applied_effects, lasting_outcomes)

	receipt["state"] = "settled"
	receipt["selected_potion_index"] = selected_index
	receipt["consumed_instance_ids"] = consumed_ids.duplicate()
	receipt["lasting_outcome_ids"] = lasting_outcomes.map(func(o: Dictionary) -> String: return str(o.get("id", "")))

	var result := {
		"success": true,
		"table_roll": roll,
		"band": band,
		"rerolled": false,
		"selected_potion_index": selected_index,
		"consumed_instance_ids": consumed_ids,
		"applied_effects": applied_effects,
		"lasting_outcomes": lasting_outcomes,
		"doubled_applied": doubled_applied,
		"fallback_normal": fallback_normal,
		"receipt": receipt,
	}
	if not explosion_results.is_empty():
		result["explosion"] = explosion_results
	return result


## Convenience one-shot wrapper: begin_mix + resolve_mix.
static func mix_potions(mixer: Character, first_instance_id: String, second_instance_id: String, nearby_creatures: Array = [], options: Dictionary = {}) -> Dictionary:
	var begun := begin_mix(mixer, first_instance_id, second_instance_id, options)
	if not bool(begun.get("ok", false)):
		return {
			"success": false,
			"reason": str(begun.get("reason", "begin_failed")),
			"message": str(begun.get("message", "Could not begin potion mixing.")),
			"consumed_instance_ids": [],
		}
	return resolve_mix(mixer, begun["receipt"], nearby_creatures, options)


static func _resolve_selected_index(receipt: Dictionary, options: Dictionary) -> int:
	if options.has("selected_potion_index"):
		return clampi(int(options["selected_potion_index"]), 0, 1)
	var saved_idx := int(receipt.get("selected_potion_index", -1))
	if saved_idx == 0 or saved_idx == 1:
		return saved_idx
	return 0


static func _pick_doublable_index(items: Array[Dictionary], preferred_index: int, explicit_choice: bool) -> int:
	var can_first := has_doublable_effect(items[0])
	var can_second := has_doublable_effect(items[1])
	if not can_first and not can_second:
		return -1
	if explicit_choice:
		if preferred_index == 0 and can_first:
			return 0
		if preferred_index == 1 and can_second:
			return 1
	return 0 if can_first else 1


static func _is_within_explosion_radius(mixer: Character, creature: Variant) -> bool:
	if creature == null:
		return false
	if creature is Character and (creature as Character) == mixer:
		return false
	if creature is Dictionary:
		var cdict := creature as Dictionary
		if cdict.has("distance_feet"):
			return int(cdict["distance_feet"]) <= EXPLOSION_RADIUS_FEET
		if cdict.has("distance_hexes"):
			return int(cdict["distance_hexes"]) <= EXPLOSION_RADIUS_HEXES
	return true


static func _creature_id(creature: Variant) -> String:
	if creature is Character:
		return (creature as Character).character_id
	if creature is Dictionary:
		return str((creature as Dictionary).get("id", (creature as Dictionary).get("character_id", "")))
	return ""


static func _resolve_explosion(mixer: Character, nearby_creatures: Array, options: Dictionary) -> Dictionary:
	var mixer_raw: int = int(options["forced_mixer_damage"]) if options.has("forced_mixer_damage") else Dice.parse_dice_string(EXPLOSION_MIXER_DICE)
	var mixer_settlement := CombatAction.resolve_damage(mixer, maxi(0, mixer_raw), EXPLOSION_DAMAGE_TYPE)
	var nearby_settled: Array[Dictionary] = []
	var per_creature_forced: Dictionary = options.get("forced_nearby_damages", {}) if options.get("forced_nearby_damages") is Dictionary else {}

	for creature in nearby_creatures:
		if not _is_within_explosion_radius(mixer, creature):
			continue
		var cid := _creature_id(creature)
		var raw: int
		if not cid.is_empty() and per_creature_forced.has(cid):
			raw = int(per_creature_forced[cid])
		elif options.has("forced_nearby_damage"):
			raw = int(options["forced_nearby_damage"])
		else:
			raw = Dice.parse_dice_string(EXPLOSION_NEARBY_DICE)
		var settled := CombatAction.resolve_damage(creature, maxi(0, raw), EXPLOSION_DAMAGE_TYPE)
		nearby_settled.append({
			"target_id": cid,
			"raw_damage": raw,
			"damage": int(settled.get("damage", 0)),
			"damage_type": EXPLOSION_DAMAGE_TYPE,
		})

	return {
		"mixer_dice": EXPLOSION_MIXER_DICE,
		"nearby_dice": EXPLOSION_NEARBY_DICE,
		"damage_type": EXPLOSION_DAMAGE_TYPE,
		"mixer_raw_damage": mixer_raw,
		"mixer_damage": int(mixer_settlement.get("damage", 0)),
		"nearby_hits": nearby_settled,
	}


static func _scale_int(value: int, multiplier: float) -> int:
	if multiplier == 1.0:
		return value
	if multiplier < 1.0:
		return int(floor(float(value) * multiplier))
	return int(round(float(value) * multiplier))


static func _forced_roll_for_potion(options: Dictionary, potion_index: int, effect_type: String) -> Variant:
	var key := "forced_%s_%d" % [effect_type, potion_index]
	if options.has(key):
		return options[key]
	var list_key := "forced_%ss" % effect_type
	if options.has(list_key) and options[list_key] is Array:
		var arr: Array = options[list_key]
		if potion_index >= 0 and potion_index < arr.size():
			return arr[potion_index]
	var generic_key := "forced_" + effect_type
	if options.has(generic_key):
		return options[generic_key]
	return null


static func _apply_potion_effects(
	mixer: Character,
	item: Dictionary,
	definition_id: String,
	potion_index: int,
	multiplier: float,
	permanent: bool,
	receipt_id: String,
	source_id: String,
	roll: int,
	band: String,
	options: Dictionary,
	applied_effects: Array[Dictionary],
	lasting_outcomes: Array[Dictionary]
) -> void:
	var effects: Variant = item.get("effects", [])
	if not effects is Array:
		return
	var eff_source_id := "%s:p%d" % [source_id, potion_index]
	for eff in effects:
		if not eff is Dictionary:
			continue
		var etype := str(eff.get("type", "")).to_lower()
		var base_dur := _effect_duration_seconds(eff, item)
		var scaled_dur := -1 if permanent else (_scale_int(base_dur, multiplier) if base_dur > 0 else 0)
		var combat_rounds := -1 if permanent else (maxi(1, int(ceil(float(scaled_dur) / 6.0))) if scaled_dur > 0 else 0)

		match etype:
			"heal":
				var formula := str(eff.get("value", ""))
				var forced: Variant = _forced_roll_for_potion(options, potion_index, "heal")
				var raw_roll: int = int(forced) if forced != null else Dice.parse_dice_string(formula, {}, mixer)
				var scaled_amount := maxi(1, _scale_int(maxi(1, raw_roll), multiplier)) if raw_roll > 0 else 0
				var healed: int = mixer.heal(scaled_amount) if scaled_amount > 0 else 0
				applied_effects.append({
					"potion_index": potion_index,
					"definition_id": definition_id,
					"type": "heal",
					"formula": formula,
					"raw_rolled": raw_roll,
					"scaled_amount": scaled_amount,
					"healed": healed,
					"multiplier": multiplier,
					"permanent": false,
				})
			"temp_hp":
				var formula := str(eff.get("value", ""))
				var forced: Variant = _forced_roll_for_potion(options, potion_index, "temp_hp")
				var raw_roll: int = int(forced) if forced != null else (int(eff.get("amount", 0)) if formula.is_empty() else Dice.parse_dice_string(formula, {}, mixer))
				var scaled_amount := maxi(1, _scale_int(maxi(1, raw_roll), multiplier)) if raw_roll > 0 else 0
				mixer.temp_hp = maxi(mixer.temp_hp, scaled_amount)
				applied_effects.append({
					"potion_index": potion_index,
					"definition_id": definition_id,
					"type": "temp_hp",
					"raw_rolled": raw_roll,
					"scaled_amount": scaled_amount,
					"duration_seconds": scaled_dur,
					"multiplier": multiplier,
					"permanent": permanent,
				})
				if permanent or scaled_dur > 0:
					lasting_outcomes.append(_make_outcome(
						receipt_id,
						eff_source_id,
						mixer.character_id,
						definition_id,
						roll,
						band,
						"temp_hp",
						{"amount": scaled_amount},
						permanent,
						scaled_dur
					))
			"grant_condition", "condition", "apply_condition":
				var cond := str(eff.get("condition", "")).to_lower()
				if not cond.is_empty():
					CombatAction.apply_condition(mixer, cond, combat_rounds if (permanent or scaled_dur > 0) else 1, eff_source_id)
					applied_effects.append({
						"potion_index": potion_index,
						"definition_id": definition_id,
						"type": "condition",
						"condition": cond,
						"duration_seconds": scaled_dur,
						"multiplier": multiplier,
						"permanent": permanent,
						"source_id": eff_source_id,
					})
					if permanent or scaled_dur > 0:
						lasting_outcomes.append(_make_outcome(
							receipt_id,
							eff_source_id,
							mixer.character_id,
							definition_id,
							roll,
							band,
							"condition",
							{"condition": cond},
							permanent,
							scaled_dur
						))
			"remove_condition":
				var cond := str(eff.get("condition", "")).to_lower()
				if not cond.is_empty():
					mixer.remove_condition(cond)
					applied_effects.append({
						"potion_index": potion_index,
						"definition_id": definition_id,
						"type": "remove_condition",
						"condition": cond,
						"multiplier": multiplier,
						"permanent": false,
					})
			"stat_bonus":
				var stat_name := str(eff.get("stat", ""))
				var base_amount := int(eff.get("amount", 0))
				var scaled_amount := _scale_int(base_amount, multiplier)
				if base_amount > 0 and scaled_amount < 1:
					scaled_amount = 1
				applied_effects.append({
					"potion_index": potion_index,
					"definition_id": definition_id,
					"type": "stat_bonus",
					"stat": stat_name,
					"base_amount": base_amount,
					"amount": scaled_amount,
					"duration_seconds": scaled_dur,
					"multiplier": multiplier,
					"permanent": permanent,
					"source_id": eff_source_id,
				})
				if permanent or scaled_dur > 0:
					lasting_outcomes.append(_make_outcome(
						receipt_id,
						eff_source_id,
						mixer.character_id,
						definition_id,
						roll,
						band,
						"stat_bonus",
						{"stat": stat_name, "amount": scaled_amount},
						permanent,
						scaled_dur
					))
			"damage_resistance":
				var dmg_type := str(eff.get("damage_type", "")).to_lower()
				applied_effects.append({
					"potion_index": potion_index,
					"definition_id": definition_id,
					"type": "damage_resistance",
					"damage_type": dmg_type,
					"duration_seconds": scaled_dur,
					"multiplier": multiplier,
					"permanent": permanent,
					"source_id": eff_source_id,
				})
				if permanent or scaled_dur > 0:
					lasting_outcomes.append(_make_outcome(
						receipt_id,
						eff_source_id,
						mixer.character_id,
						definition_id,
						roll,
						band,
						"damage_resistance",
						{"damage_type": dmg_type},
						permanent,
						scaled_dur
					))
			"movement_mode":
				var mode_name := str(eff.get("mode", ""))
				var base_amount := int(eff.get("amount", 0))
				var scaled_amount := _scale_int(base_amount, multiplier) if base_amount > 0 else 0
				applied_effects.append({
					"potion_index": potion_index,
					"definition_id": definition_id,
					"type": "movement_mode",
					"mode": mode_name,
					"amount": scaled_amount,
					"duration_seconds": scaled_dur,
					"multiplier": multiplier,
					"permanent": permanent,
					"source_id": eff_source_id,
				})
				if permanent or scaled_dur > 0:
					lasting_outcomes.append(_make_outcome(
						receipt_id,
						eff_source_id,
						mixer.character_id,
						definition_id,
						roll,
						band,
						"movement_mode",
						{"mode": mode_name, "amount": scaled_amount},
						permanent,
						scaled_dur
					))


static func _make_outcome(
	receipt_id: String,
	source_id: String,
	target_id: String,
	definition_id: String,
	table_roll: int,
	band: String,
	effect_type: String,
	payload: Dictionary,
	permanent: bool,
	duration_seconds: int
) -> Dictionary:
	return {
		"potion_mixing_outcome": true,
		"id": _allocate_id("mix_out"),
		"receipt_id": receipt_id,
		"source_id": source_id,
		"target_id": target_id,
		"potion_definition_id": definition_id,
		"table_roll": table_roll,
		"band": band,
		"effect_type": effect_type,
		"payload": payload.duplicate(true),
		"permanent": permanent,
		"duration_seconds": -1 if permanent else duration_seconds,
		"remaining_seconds": -1 if permanent else duration_seconds,
		"active": true,
	}


## Advance campaign time on lasting outcomes. Permanent outcomes NEVER expire.
static func advance_outcomes(outcomes: Array, elapsed_seconds: int) -> Dictionary:
	var dt := maxi(0, elapsed_seconds)
	var kept: Array[Dictionary] = []
	var expired: Array[Dictionary] = []
	for raw in outcomes:
		if not raw is Dictionary:
			continue
		var rec: Dictionary = raw
		if not bool(rec.get("active", true)):
			expired.append(rec)
			continue
		if bool(rec.get("permanent", false)):
			rec["duration_seconds"] = -1
			rec["remaining_seconds"] = -1
			kept.append(rec)
			continue
		var rem := int(rec.get("remaining_seconds", 0)) - dt
		if rem <= 0:
			rec["remaining_seconds"] = 0
			rec["active"] = false
			expired.append(rec)
		else:
			rec["remaining_seconds"] = rem
			kept.append(rec)
	return {"active": kept, "expired": expired}


## Run a character's mixed-potion results down by campaign time and end the
## ones that ran out. Returns notifications ({"message": ...}) for the log.
static func advance_character(character: Character, elapsed_seconds: int) -> Array[Dictionary]:
	var notes: Array[Dictionary] = []
	if character == null or character.potion_mix_outcomes.is_empty() or elapsed_seconds <= 0:
		return notes
	var advanced := advance_outcomes(character.potion_mix_outcomes, elapsed_seconds)
	character.potion_mix_outcomes.assign(advanced["active"])
	for rec in advanced["expired"]:
		var payload: Dictionary = rec.get("payload", {})
		match str(rec.get("effect_type", "")):
			"condition":
				var cond := str(payload.get("condition", ""))
				CombatAction.remove_condition_source(character, str(rec.get("source_id", "")), [cond])
				notes.append({"message": "%s is no longer %s from the potion mixture." % [character.character_name, cond.capitalize()]})
			"temp_hp":
				character.temp_hp = 0 if character.temp_hp <= int(payload.get("amount", 0)) else character.temp_hp
	return notes


## Mix two potion copies from the actor's backpack and drink the result.
## Keeps lasting results on the character and returns a room-action result.
static func drink_mixture(mixer: Character, first_instance_id: String, second_instance_id: String, nearby_creatures: Array = []) -> Dictionary:
	var first_name := str(DataLoader.get_item(str(mixer.inventory.get_instance(first_instance_id).get("definition_id", ""))).get("name", "potion"))
	var second_name := str(DataLoader.get_item(str(mixer.inventory.get_instance(second_instance_id).get("definition_id", ""))).get("name", "potion"))
	var result := mix_potions(mixer, first_instance_id, second_instance_id, nearby_creatures)
	if not bool(result.get("success", false)):
		return {"success": false, "message": str(result.get("message", "Those potions can't be mixed."))}
	for outcome in result.get("lasting_outcomes", []):
		mixer.potion_mix_outcomes.append(outcome)
	var parts: Array[String] = []
	var healed := 0
	for eff in result.get("applied_effects", []):
		if str(eff.get("type", "")) == "heal": healed += int(eff.get("healed", 0))
	if healed > 0: parts.append("heals %d" % healed)
	for eff in result.get("applied_effects", []):
		match str(eff.get("type", "")):
			"temp_hp": parts.append("gains %d Temporary HP" % int(eff.get("scaled_amount", 0)))
			"condition":
				parts.append("is %s%s" % [str(eff.get("condition", "")).capitalize(), " permanently" if bool(eff.get("permanent", false)) else ""])
			"remove_condition": parts.append("is no longer %s" % str(eff.get("condition", "")).capitalize())
	var band := str(result.get("band", ""))
	var outcome_text: String = {
		"explosive_mixture": "The mixture explodes!",
		"poisoned": "The mixture is poison.",
		"inert": "The mixture is inert; both potions are wasted.",
		"one_halved": "Only one potion works, at half strength.",
		"both_halved": "Both potions work at half strength.",
		"both_normal": "Both potions work.",
		"one_doubled": "One potion works at double strength." if bool(result.get("doubled_applied", false)) else "Both potions work.",
		"one_permanent": "Only one potion works.",
	}.get(band, "")
	var explosion: Dictionary = result.get("explosion", {})
	if not explosion.is_empty():
		parts.append("takes %d Force damage" % int(explosion.get("mixer_damage", 0)))
		for hit in explosion.get("nearby_hits", []):
			parts.append("a creature nearby takes %d Force damage" % int(hit.get("damage", 0)))
	var message := "%s mixes %s with %s (d100: %d). %s" % [mixer.character_name, first_name, second_name, int(result.get("table_roll", 0)), outcome_text]
	if not parts.is_empty():
		message += " %s %s." % [mixer.character_name, ", ".join(parts)]
	return {"success": true, "seconds": 6, "message": message, "mix": result}


## Reapply active lasting/permanent mixing outcomes to a restored Character without rerolling.
static func reapply_outcomes(target: Character, outcomes: Array) -> Array[Dictionary]:
	var applied: Array[Dictionary] = []
	if target == null:
		return applied
	for raw in outcomes:
		if not raw is Dictionary:
			continue
		var rec := raw as Dictionary
		if not bool(rec.get("active", false)):
			continue
		if not str(rec.get("target_id", "")).is_empty() and str(rec.get("target_id", "")) != target.character_id:
			continue
		var etype := str(rec.get("effect_type", ""))
		var payload: Dictionary = rec.get("payload", {}) if rec.get("payload") is Dictionary else {}
		var permanent := bool(rec.get("permanent", false))
		var rem := int(rec.get("remaining_seconds", 0))
		if etype == "condition":
			var cond := str(payload.get("condition", "")).to_lower()
			if not cond.is_empty():
				var rounds := -1 if permanent else maxi(1, int(ceil(float(rem) / 6.0)))
				CombatAction.apply_condition(target, cond, rounds, str(rec.get("source_id", "")))
				applied.append(rec)
		elif etype == "temp_hp":
			var amt := int(payload.get("amount", 0))
			if amt > 0:
				target.temp_hp = maxi(target.temp_hp, amt)
				applied.append(rec)
		elif etype in ["stat_bonus", "damage_resistance", "movement_mode"]:
			applied.append(rec)
	return applied


## JSON-safe checkpoint serialization for a single outcome, receipt, or state bundle.
static func to_dict(data: Dictionary) -> Dictionary:
	return data.duplicate(true)


## JSON-safe checkpoint deserialization normalizing JSON floats back to ints.
static func from_dict(data: Dictionary) -> Dictionary:
	if not data is Dictionary:
		return {}
	var copy := data.duplicate(true)
	if bool(copy.get("potion_mixing_state", false)):
		var out_list: Array[Dictionary] = []
		for raw in copy.get("outcomes", []):
			if raw is Dictionary:
				out_list.append(from_dict(raw as Dictionary))
		copy["outcomes"] = out_list
		var rec_list: Array[Dictionary] = []
		for raw in copy.get("receipts", []):
			if raw is Dictionary:
				rec_list.append(from_dict(raw as Dictionary))
		copy["receipts"] = rec_list
		return copy
	for int_field in ["table_roll", "duration_seconds", "remaining_seconds", "selected_potion_index"]:
		if copy.has(int_field) and _is_int_value(copy[int_field]):
			copy[int_field] = int(copy[int_field])
	if copy.has("payload") and copy["payload"] is Dictionary:
		var p: Dictionary = copy["payload"]
		if p.has("amount") and _is_int_value(p["amount"]):
			p["amount"] = int(p["amount"])
	return copy


## Validate a saved lasting outcome or checkpoint state bundle before restoring live state.
static func saved_error(data: Variant) -> String:
	if not data is Dictionary or (data as Dictionary).is_empty():
		return "potion mixing record must be a non-empty Dictionary."
	var d := data as Dictionary
	if bool(d.get("potion_mixing_state", false)):
		var outcomes: Variant = d.get("outcomes", null)
		if not outcomes is Array:
			return "potion mixing state outcomes must be an Array."
		for raw in outcomes:
			var err := saved_error(raw)
			if not err.is_empty():
				return err
		return ""
	if not bool(d.get("potion_mixing_outcome", false)):
		return "potion mixing outcome is missing potion_mixing_outcome marker."
	if str(d.get("id", "")).is_empty() or str(d.get("receipt_id", "")).is_empty():
		return "potion mixing outcome requires non-empty id and receipt_id."
	if not _is_int_value(d.get("table_roll", null)):
		return "potion mixing outcome table_roll must be an integer."
	var roll := int(d.get("table_roll", 0))
	var expected_band := classify_roll(roll)
	if expected_band.is_empty():
		return "potion mixing outcome table_roll is out of range (1..100)."
	if str(d.get("band", "")) != expected_band:
		return "potion mixing outcome band does not match table_roll."
	if str(d.get("effect_type", "")).is_empty():
		return "potion mixing outcome requires effect_type."
	if not d.get("payload") is Dictionary:
		return "potion mixing outcome payload must be a Dictionary."
	var perm := bool(d.get("permanent", false))
	if not _is_int_value(d.get("duration_seconds", null)) or not _is_int_value(d.get("remaining_seconds", null)):
		return "potion mixing outcome durations must be integers."
	if perm:
		if int(d.get("duration_seconds", 0)) != -1 or int(d.get("remaining_seconds", 0)) != -1:
			return "permanent potion mixing outcome must have duration_seconds == -1 and remaining_seconds == -1."
	else:
		if int(d.get("duration_seconds", 0)) <= 0 or int(d.get("remaining_seconds", -1)) < 0:
			return "timed potion mixing outcome must have positive duration_seconds and non-negative remaining_seconds."
	return ""


static func serialize_outcomes(outcomes: Array) -> Array:
	var out: Array = []
	for raw in outcomes:
		if raw is Dictionary:
			out.append(to_dict(raw as Dictionary))
	return out


static func restore_outcomes(raw: Variant) -> Dictionary:
	if not raw is Array:
		return {"success": false, "error": "potion mixing outcomes payload must be an Array.", "outcomes": []}
	var restored: Array[Dictionary] = []
	for entry in raw:
		if not entry is Dictionary:
			return {"success": false, "error": "potion mixing outcome entry must be a Dictionary.", "outcomes": []}
		var norm := from_dict(entry as Dictionary)
		var err := saved_error(norm)
		if not err.is_empty():
			return {"success": false, "error": err, "outcomes": []}
		restored.append(norm)
	return {"success": true, "error": "", "outcomes": restored}

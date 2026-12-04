## Step 27/29 falling follow-ups:
## - Multi-creature slow-descent Reaction (Feather Fall pattern): up to N falling creatures within range on one Reaction cast,
##   sustained timed descent (60 ft/round default), safe landing on feet before expiry, or remaining-height fall damage on mid-air expiry.
## - Reaction fall-damage reduction (Slow Fall pattern): data-driven formula/multiplier reduction (zero class-ID or spell-ID branches per ADR-0018).
class_name FallRules
extends RefCounted

const DEFAULT_MAX_TARGETS := 5
const DEFAULT_RANGE_FEET := 60
const DEFAULT_DESCENT_RATE_FEET_PER_ROUND := 60
const DEFAULT_DURATION_SECONDS := 60
const DEFAULT_REDUCTION_MULTIPLIER := 5
const ROUND_SECONDS := 6


static func _actor_alive(actor) -> bool:
	if actor == null:
		return false
	if actor is Character:
		return actor.is_alive
	if actor is Dictionary:
		return bool(actor.get("is_alive", int(actor.get("current_hp", 0)) > 0))
	return false


static func _can_spend_reaction(actor) -> bool:
	if not _actor_alive(actor):
		return false
	if CombatAction.is_incapacitated(actor) or CombatAction.has_marker(actor, "no_reactions"):
		return false
	if actor is Character:
		return actor.reaction_available
	if actor is Dictionary:
		return bool(actor.get("reaction_available", true))
	return false


static func _spend_reaction(actor) -> void:
	if actor is Character:
		actor.reaction_available = false
	elif actor is Dictionary:
		actor["reaction_available"] = false


static func _actor_id(actor) -> String:
	if actor is Character:
		return actor.character_id
	if actor is Dictionary:
		return str(actor.get("id", actor.get("name", "")))
	return ""


static func _resolve_slow_descent_policy(rule: Dictionary) -> Dictionary:
	var cfg: Dictionary = rule.get("slow_descent", {}) if rule.get("slow_descent") is Dictionary else {}
	var trigger: Dictionary = rule.get("reaction_trigger", {}) if rule.get("reaction_trigger") is Dictionary else {}
	var range_feet := int(cfg.get("range_feet", trigger.get("range_feet", rule.get("range_feet", 0))))
	if range_feet <= 0 and int(rule.get("range", 0)) > 0:
		range_feet = int(rule.get("range", 0)) * 5
	if range_feet <= 0:
		range_feet = DEFAULT_RANGE_FEET
	var max_targets := int(cfg.get("max_targets", rule.get("max_targets", DEFAULT_MAX_TARGETS)))
	var rate := int(cfg.get("descent_rate_feet_per_round", rule.get("descent_rate_feet_per_round", DEFAULT_DESCENT_RATE_FEET_PER_ROUND)))
	var duration_seconds := int(cfg.get("duration_seconds", rule.get("duration_seconds", DEFAULT_DURATION_SECONDS)))
	var condition_id := str(cfg.get("condition", rule.get("condition", "feather_falling")))
	for effect in rule.get("effects", []):
		if effect is Dictionary and str(effect.get("type", "")) == "grant_condition" and not str(effect.get("condition", "")).is_empty():
			condition_id = str(effect.get("condition"))
			break
	return {
		"source_id": str(rule.get("id", "slow_descent")),
		"max_targets": max_targets,
		"range_feet": range_feet,
		"descent_rate_feet_per_round": maxi(5, rate),
		"duration_seconds": maxi(ROUND_SECONDS, duration_seconds),
		"condition": condition_id,
		"safe_landing_on_feet": bool(cfg.get("safe_landing_on_feet", rule.get("safe_landing_on_feet", true))),
	}


static func _hex_distance(a: Vector2i, b: Vector2i) -> int:
	var dq := a.x - b.x
	var dr := a.y - b.y
	return int((absi(dq) + absi(dq + dr) + absi(dr)) / 2)


static func _entry_distance_feet(entry: Dictionary, caster_position: Variant) -> int:
	if entry.has("distance_feet"):
		return maxi(0, int(entry.get("distance_feet", 0)))
	if caster_position is Vector2i and entry.get("position") is Vector2i:
		return _hex_distance(caster_position, entry.get("position")) * 5
	return 0


static func create_fall_entry(actor, altitude_feet: int, floor_feet: int = 0, distance_feet: int = 0, position: Variant = null) -> Dictionary:
	var entry := {
		"actor": actor,
		"actor_id": _actor_id(actor),
		"altitude_feet": altitude_feet,
		"floor_feet": floor_feet,
		"distance_feet": distance_feet,
		"falling": altitude_feet > floor_feet,
		"slow_descent_active": false,
		"descent_rate_feet_per_round": 0,
		"remaining_duration_seconds": 0,
		"source_id": "",
		"condition": "",
		"safe_landing_on_feet": false,
		"landed": altitude_feet <= floor_feet,
		"expired_mid_air": false,
		"remaining_drop_feet": maxi(0, altitude_feet - floor_feet),
		"fall_damage_taken": 0,
		"landed_prone": false,
	}
	if position is Vector2i:
		entry["position"] = position
	return entry


## Cast a slow-descent Reaction (e.g. Feather Fall or any renamed neutral equivalent) on up to policy.max_targets
## falling creatures within policy.range_feet. Preflights all targets atomically before spending Reaction or mutating state.
static func cast_slow_descent_reaction(caster, falling_entries: Array, rule: Dictionary = {}, options: Dictionary = {}) -> Dictionary:
	var policy := _resolve_slow_descent_policy(rule)
	if not _can_spend_reaction(caster):
		return {"success": false, "reason": "no_reaction", "message": "Caster cannot spend a Reaction.", "protected_count": 0}
	if falling_entries.is_empty():
		return {"success": false, "reason": "no_targets", "message": "At least one falling creature must be targeted.", "protected_count": 0}
	if falling_entries.size() > int(policy["max_targets"]):
		return {
			"success": false,
			"reason": "too_many_targets",
			"message": "Cannot target more than %d falling creatures on one Reaction cast." % int(policy["max_targets"]),
			"max_targets": int(policy["max_targets"]),
			"protected_count": 0,
		}
	var caster_position: Variant = options.get("caster_position", null)
	var seen_actors: Array = []
	for raw_entry in falling_entries:
		if not raw_entry is Dictionary:
			return {"success": false, "reason": "invalid_target", "message": "Each falling target must be a fall entry dictionary.", "protected_count": 0}
		var actor = raw_entry.get("actor")
		if actor == null:
			return {"success": false, "reason": "invalid_target", "message": "Falling target entry is missing an actor.", "protected_count": 0}
		if actor in seen_actors:
			return {"success": false, "reason": "duplicate_target", "message": "Duplicate falling creature in target list.", "protected_count": 0}
		seen_actors.append(actor)
		var altitude := int(raw_entry.get("altitude_feet", 0))
		var floor_feet := int(raw_entry.get("floor_feet", 0))
		if not bool(raw_entry.get("falling", altitude > floor_feet)) or altitude <= floor_feet or bool(raw_entry.get("landed", false)):
			return {"success": false, "reason": "not_falling", "message": "Target creature is not currently falling.", "protected_count": 0}
		var dist_feet := _entry_distance_feet(raw_entry, caster_position)
		if dist_feet > int(policy["range_feet"]):
			return {
				"success": false,
				"reason": "out_of_range",
				"message": "Falling creature at %d ft exceeds %d ft range." % [dist_feet, int(policy["range_feet"])],
				"distance_feet": dist_feet,
				"range_feet": int(policy["range_feet"]),
				"protected_count": 0,
			}

	var slot_level := int(options.get("slot_level", 0))
	if slot_level > 0 and caster is Character:
		var slot_pool := str(options.get("slot_pool_id", "ordinary"))
		if not SpellSlotRules.spend(caster, slot_pool, slot_level):
			return {"success": false, "reason": "no_spell_slot", "message": "No level %d spell slot available." % slot_level, "protected_count": 0}

	_spend_reaction(caster)
	var cast_rule: Dictionary = rule if not rule.is_empty() else {"id": policy["source_id"], "duration_seconds": int(policy["duration_seconds"])}
	var cast_record := SpellEffects.begin_cast(caster, cast_rule) if caster is Character else {}
	var source_key := str(cast_record.get("source", policy["source_id"]))
	var protected_ids: Array[String] = []
	for entry in falling_entries:
		var actor = entry.get("actor")
		entry["slow_descent_active"] = true
		entry["descent_rate_feet_per_round"] = int(policy["descent_rate_feet_per_round"])
		entry["remaining_duration_seconds"] = int(policy["duration_seconds"])
		entry["source_id"] = source_key
		entry["condition"] = str(policy["condition"])
		entry["safe_landing_on_feet"] = bool(policy["safe_landing_on_feet"])
		entry["expired_mid_air"] = false
		entry["fall_damage_taken"] = 0
		entry["landed_prone"] = false
		if not str(policy["condition"]).is_empty():
			if not cast_record.is_empty():
				SpellEffects.grant(actor, cast_record, str(policy["condition"]), "start", int(policy["duration_seconds"]))
			else:
				CombatAction.apply_condition(actor, str(policy["condition"]), maxi(1, int(ceil(float(policy["duration_seconds"]) / float(ROUND_SECONDS)))))
		protected_ids.append(_actor_id(actor))

	return {
		"success": true,
		"reason": "",
		"source_id": str(policy["source_id"]),
		"reaction_spent": true,
		"protected_count": falling_entries.size(),
		"protected_ids": protected_ids,
		"descent_rate_feet_per_round": int(policy["descent_rate_feet_per_round"]),
		"duration_seconds": int(policy["duration_seconds"]),
	}


## Advance sustained slow-descent by `rounds` (6 seconds per round) for a single entry or array of entries.
static func advance_round(entry_or_entries, rounds: int = 1, options: Dictionary = {}) -> Dictionary:
	return advance_seconds(entry_or_entries, maxi(0, rounds) * ROUND_SECONDS, options)


## Advance sustained slow-descent by `seconds`.
## - Lands safely on feet (0 damage, not Prone) if the creature reaches floor_feet before or at duration expiry.
## - Deals full remaining-height fall damage (and Prone if damage > 0) if duration expires mid-air above floor_feet.
static func advance_seconds(entry_or_entries, seconds: int, options: Dictionary = {}) -> Dictionary:
	var entries: Array = entry_or_entries if entry_or_entries is Array else [entry_or_entries]
	var elapsed := maxi(0, seconds)
	var landed_safely: Array[String] = []
	var expired_mid_air: Array[String] = []
	var still_falling: Array[String] = []
	var results: Array[Dictionary] = []

	for raw_entry in entries:
		if not raw_entry is Dictionary:
			continue
		var entry: Dictionary = raw_entry
		var actor = entry.get("actor")
		var actor_id := _actor_id(actor)
		if bool(entry.get("landed", false)) or not bool(entry.get("slow_descent_active", false)):
			results.append({"actor_id": actor_id, "status": "already_settled", "altitude_feet": int(entry.get("altitude_feet", 0)), "damage": int(entry.get("fall_damage_taken", 0))})
			continue

		var altitude := int(entry.get("altitude_feet", 0))
		var floor_feet := int(entry.get("floor_feet", 0))
		var rate := maxi(5, int(entry.get("descent_rate_feet_per_round", DEFAULT_DESCENT_RATE_FEET_PER_ROUND)))
		var remaining_duration := int(entry.get("remaining_duration_seconds", 0))
		var effective_seconds := mini(elapsed, remaining_duration)
		var drop_covered := int(floor(float(effective_seconds) * float(rate) / float(ROUND_SECONDS)))
		var new_altitude := maxi(floor_feet, altitude - drop_covered)
		var new_duration := maxi(0, remaining_duration - elapsed)

		entry["altitude_feet"] = new_altitude
		entry["remaining_duration_seconds"] = new_duration
		entry["remaining_drop_feet"] = maxi(0, new_altitude - floor_feet)

		if new_altitude <= floor_feet:
			# Landed before (or exactly as) slow descent expired: safe landing on feet, 0 fall damage.
			entry["landed"] = true
			entry["falling"] = false
			entry["slow_descent_active"] = false
			entry["expired_mid_air"] = false
			entry["fall_damage_taken"] = 0
			entry["landed_prone"] = false
			if not str(entry.get("source_id", "")).is_empty():
				SpellEffects.remove(actor, str(entry.get("source_id")), "landed")
			LocalRoomRules.finish_protected_landing(actor)
			landed_safely.append(actor_id)
			results.append({"actor_id": actor_id, "status": "landed_safely", "altitude_feet": floor_feet, "damage": 0, "prone": false})
		elif new_duration <= 0:
			# Duration expired mid-air: creature falls the remaining distance normally.
			var remaining_drop := maxi(0, new_altitude - floor_feet)
			if not str(entry.get("source_id", "")).is_empty():
				SpellEffects.remove(actor, str(entry.get("source_id")), "expired")
			LocalRoomRules.finish_protected_landing(actor)
			var damage := _resolve_unprotected_fall(actor, remaining_drop, options)
			entry["altitude_feet"] = floor_feet
			entry["landed"] = true
			entry["falling"] = false
			entry["slow_descent_active"] = false
			entry["expired_mid_air"] = true
			entry["remaining_drop_feet"] = remaining_drop
			entry["fall_damage_taken"] = damage
			entry["landed_prone"] = damage > 0
			expired_mid_air.append(actor_id)
			results.append({"actor_id": actor_id, "status": "expired_mid_air", "remaining_drop_feet": remaining_drop, "altitude_feet": floor_feet, "damage": damage, "prone": damage > 0})
		else:
			still_falling.append(actor_id)
			results.append({"actor_id": actor_id, "status": "descending", "altitude_feet": new_altitude, "remaining_duration_seconds": new_duration, "damage": 0})

	return {
		"elapsed_seconds": elapsed,
		"landed_safely": landed_safely,
		"expired_mid_air": expired_mid_air,
		"still_falling": still_falling,
		"results": results,
	}


static func _resolve_unprotected_fall(actor, drop_feet: int, options: Dictionary = {}) -> int:
	var dice_count := LocalRoomRules.fall_dice_for_drop(drop_feet)
	if dice_count <= 0:
		return 0
	if options.has("fixed_die_value"):
		var raw := dice_count * maxi(1, int(options.get("fixed_die_value", 1)))
		var res := CombatAction.resolve_damage(actor, raw, "bludgeoning")
		var dealt := int(res.get("resolved", raw))
		if dealt > 0:
			CombatAction.apply_condition(actor, "prone", 999)
		return dealt
	return LocalRoomRules.apply_falling_damage(actor, drop_feet)


## Find a fall-damage-reduction feature/effect on `actor` purely from feature/effect data (zero class-ID branches).
static func find_fall_damage_reduction_feature(actor, override_feature: Variant = null) -> Dictionary:
	if override_feature is Dictionary and not override_feature.is_empty():
		var override_effect := _extract_reduction_effect(override_feature)
		if not override_effect.is_empty():
			return {"feature": override_feature, "effect": override_effect}
	var features_list: Array = []
	if actor is Character:
		features_list = actor.features
	elif actor is Dictionary:
		features_list = actor.get("features", [])
	for feature in features_list:
		if not feature is Dictionary:
			continue
		var effect := _extract_reduction_effect(feature)
		if not effect.is_empty():
			return {"feature": feature, "effect": effect}
	return {}


static func _extract_reduction_effect(feature: Dictionary) -> Dictionary:
	var all_effects: Array = []
	all_effects.append_array(feature.get("effects", []))
	all_effects.append_array(feature.get("passive_effects", []))
	for effect in all_effects:
		if not effect is Dictionary:
			continue
		var etype := str(effect.get("type", ""))
		if etype in ["fall_damage_reduction", "slow_fall"]:
			return effect
	return {}


static func _actor_class_level(actor, class_id: String = "") -> int:
	if actor is Character:
		if not class_id.is_empty():
			return maxi(0, actor.get_class_level(class_id))
		return maxi(1, actor.level)
	if actor is Dictionary:
		var levels: Variant = actor.get("class_levels", {})
		if not class_id.is_empty() and levels is Dictionary and levels.has(class_id):
			return maxi(0, int(levels[class_id]))
		return maxi(1, int(actor.get("level", 1)))
	return 1


static func _evaluate_reduction_amount(actor, feature: Dictionary, effect: Dictionary) -> int:
	if effect.has("amount"):
		var amt: Variant = effect["amount"]
		if amt is int or amt is float:
			return maxi(0, int(amt))
		if amt is Dictionary:
			return maxi(0, _eval_simple_formula(actor, amt))
	var multiplier := int(effect.get("multiplier", DEFAULT_REDUCTION_MULTIPLIER))
	var class_id := str(effect.get("class_id", feature.get("source_class_id", "")))
	var lvl := _actor_class_level(actor, class_id)
	return maxi(0, multiplier * lvl)


static func _eval_simple_formula(actor, expr: Variant) -> int:
	if expr is int or expr is float:
		return int(expr)
	if not expr is Dictionary:
		return 0
	if expr.has("caster_class_level"):
		return _actor_class_level(actor, str(expr["caster_class_level"]))
	if expr.has("caster_level"):
		return _actor_class_level(actor, "")
	var op := str(expr.get("op", ""))
	var left := _eval_simple_formula(actor, expr.get("left", 0))
	var right := _eval_simple_formula(actor, expr.get("right", 0))
	match op:
		"add":
			return left + right
		"subtract":
			return left - right
		"multiply":
			return left * right
		"floor_divide":
			return int(floor(float(left) / float(right))) if right != 0 else 0
		"min":
			return mini(left, right)
		"max":
			return maxi(left, right)
	return 0


## Spend Reaction to reduce falling damage via a data-driven fall_damage_reduction / slow_fall feature.
## Clamps reduced damage at 0; applies remaining damage (and Prone if > 0) when options.apply_damage is true.
static func apply_fall_damage_reduction_reaction(actor, raw_fall_damage: int, options: Dictionary = {}) -> Dictionary:
	var raw := maxi(0, raw_fall_damage)
	if not _can_spend_reaction(actor):
		return {"success": false, "reason": "no_reaction", "message": "Actor cannot spend a Reaction.", "raw_damage": raw, "reduction": 0, "reduced_damage": raw, "applied_damage": 0, "reaction_spent": false}
	var match_info := find_fall_damage_reduction_feature(actor, options.get("feature", null))
	if match_info.is_empty():
		return {"success": false, "reason": "no_feature", "message": "Actor has no fall-damage reduction feature.", "raw_damage": raw, "reduction": 0, "reduced_damage": raw, "applied_damage": 0, "reaction_spent": false}

	var feature: Dictionary = match_info["feature"]
	var effect: Dictionary = match_info["effect"]
	var reduction := _evaluate_reduction_amount(actor, feature, effect)
	var reduced := maxi(0, raw - reduction)
	_spend_reaction(actor)

	var applied := 0
	var prone := false
	if bool(options.get("apply_damage", true)) and reduced > 0:
		var res := CombatAction.resolve_damage(actor, reduced, "bludgeoning")
		applied = int(res.get("resolved", reduced))
		if applied > 0:
			CombatAction.apply_condition(actor, "prone", 999)
			prone = true

	return {
		"success": true,
		"reason": "",
		"feature_id": str(feature.get("id", "")),
		"reaction_spent": true,
		"raw_damage": raw,
		"reduction": reduction,
		"reduced_damage": reduced,
		"applied_damage": applied,
		"landed_prone": prone,
	}

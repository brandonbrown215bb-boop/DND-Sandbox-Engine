## Declarative stored-cast lifecycle (store one exact cast, release once on trigger).
## Zero spell-ID branches per ADR-0018: all behavior is driven by the outer spell's
## `stored_cast` policy and the captured child cast snapshot.
class_name StoredCastRules
extends RefCounted

const SUPPORTED_MODES := ["explosive_runes", "spell_glyph"]
const SUPPORTED_TRIGGER_KINDS := ["entry", "touch", "open", "approach", "proximity", "custom", "any"]
const SUPPORTED_ANCHOR_KINDS := ["surface", "object"]
const VALID_STATES := ["active", "consumed", "ended_relocated", "ended_dispelled", "expired"]
const SAVE_ABILITIES := ["STR", "DEX", "CON", "INT", "WIS", "CHA"]
const SINGLE_TARGET_SHAPES := ["single", "single_creature", "creature", "one_creature"]
const AREA_TARGET_SHAPES := ["area", "sphere", "cube", "cone", "cylinder", "line", "radius"]
const DEFAULT_CAST_TIME_SECONDS := 3600
const DEFAULT_MAX_RELOCATION_FEET := 10


static func is_stored_cast_spell(spell: Dictionary) -> bool:
	var policy: Variant = spell.get("stored_cast", null)
	return policy is Dictionary and not (policy as Dictionary).is_empty()


static func policy_error(policy: Dictionary) -> String:
	if policy.is_empty():
		return "stored_cast policy must not be empty."
	var modes: Variant = policy.get("modes", null)
	if not modes is Array or (modes as Array).is_empty():
		return "stored_cast policy must declare a non-empty modes array."
	for mode in modes:
		if not mode is String or str(mode) not in SUPPORTED_MODES:
			return "stored_cast policy contains unsupported mode: %s." % str(mode)
	if policy.has("required_cast_time_seconds"):
		var secs: Variant = policy["required_cast_time_seconds"]
		if (not secs is int and not secs is float) or int(secs) < 0:
			return "stored_cast required_cast_time_seconds must be a non-negative integer."
	if policy.has("max_relocation_feet"):
		var feet: Variant = policy["max_relocation_feet"]
		if (not feet is int and not feet is float) or int(feet) < 0:
			return "stored_cast max_relocation_feet must be a non-negative integer."
	if policy.has("trigger_kinds"):
		var kinds: Variant = policy["trigger_kinds"]
		if not kinds is Array or (kinds as Array).is_empty():
			return "stored_cast trigger_kinds must be a non-empty array."
		for kind in kinds:
			if not kind is String or str(kind) not in SUPPORTED_TRIGGER_KINDS:
				return "stored_cast policy contains unsupported trigger kind: %s." % str(kind)
	if "explosive_runes" in modes:
		var runes: Variant = policy.get("explosive_runes", {})
		if not runes is Dictionary or (runes as Dictionary).is_empty():
			return "stored_cast explosive_runes mode requires an explosive_runes configuration."
		if str((runes as Dictionary).get("base_dice", "")).is_empty():
			return "stored_cast explosive_runes requires base_dice."
		var dmg_types: Variant = (runes as Dictionary).get("damage_types", [])
		if not dmg_types is Array or (dmg_types as Array).is_empty():
			return "stored_cast explosive_runes requires a non-empty damage_types list."
		var save_ab := str((runes as Dictionary).get("save_ability", "DEX")).to_upper()
		if save_ab not in SAVE_ABILITIES:
			return "stored_cast explosive_runes save_ability is invalid: %s." % save_ab
	if "spell_glyph" in modes:
		var sg: Variant = policy.get("spell_glyph", {})
		if not sg is Dictionary:
			return "stored_cast spell_glyph configuration must be a Dictionary."
		if (sg as Dictionary).has("allowed_target_shapes"):
			var shapes: Variant = (sg as Dictionary)["allowed_target_shapes"]
			if not shapes is Array or (shapes as Array).is_empty():
				return "stored_cast spell_glyph allowed_target_shapes must be a non-empty array."
	return ""


static func is_eligible_child_target(child_spell: Dictionary, allowed_shapes: Array = ["single", "area"]) -> bool:
	if child_spell.is_empty():
		return false
	var target_shape := str(child_spell.get("target", "")).to_lower().strip_edges()
	var is_area := target_shape in AREA_TARGET_SHAPES \
		or child_spell.has("area") \
		or child_spell.has("area_radius") \
		or child_spell.has("aoe") \
		or int(child_spell.get("radius_feet", 0)) > 0 \
		or int(child_spell.get("radius_hexes", 0)) > 0
	if is_area:
		return "area" in allowed_shapes
	var max_targets := int(child_spell.get("max_targets", 1))
	if max_targets > 1:
		return false
	if target_shape in SINGLE_TARGET_SHAPES:
		return "single" in allowed_shapes
	return false


static func preflight(caster: Character, outer_spell: Dictionary, options: Dictionary = {}) -> Dictionary:
	if caster == null:
		return _fail("missing_caster", "A caster is required to store a cast.")
	if not is_stored_cast_spell(outer_spell):
		return _fail("not_stored_cast_spell", "This spell does not declare a stored_cast policy.")
	var policy: Dictionary = outer_spell["stored_cast"]
	var p_err := policy_error(policy)
	if not p_err.is_empty():
		return _fail("invalid_policy", p_err)

	# Caster state gates.
	if not caster.is_alive or caster.current_hp <= 0 or CombatAction.is_incapacitated(caster):
		return _fail("caster_incapacitated", "An incapacitated or dead caster cannot store a cast.")
	if caster.untrained_worn_armor():
		return _fail("untrained_armor", "You cannot cast spells while wearing armor you lack training in.")
	if caster.has_condition("raging"):
		return _fail("caster_raging", "You cannot cast spells while raging.")
	if CombatAction.has_marker(caster, "no_attacks_or_spells"):
		return _fail("casting_blocked", "You cannot cast spells in this form.")
	if not DruidRules.can_cast_spell(caster, outer_spell):
		return _fail("wild_shape_blocked", "You cannot cast this spell while using Wild Shape.")

	# Casting time gate (e.g. 1 hour = 3600s).
	var required_seconds := int(policy.get("required_cast_time_seconds", DEFAULT_CAST_TIME_SECONDS))
	var spell_cast_seconds := ClassProgression._spell_casting_time_seconds(outer_spell)
	if spell_cast_seconds < required_seconds:
		return _fail("cast_time_too_short", "Stored cast requires a casting time of at least %d seconds." % required_seconds)
	if bool(options.get("interrupted", false)):
		return _fail("cast_interrupted", "The casting was interrupted before completion.")
	if options.has("cast_time_elapsed_seconds") and int(options["cast_time_elapsed_seconds"]) < required_seconds:
		return _fail("cast_time_incomplete", "The full casting time (%d seconds) has not elapsed." % required_seconds)

	# Mode gate.
	var modes: Array = policy.get("modes", [])
	var mode := str(options.get("mode", modes[0] if not modes.is_empty() else ""))
	if mode not in modes:
		return _fail("unsupported_mode", "Stored cast mode '%s' is not allowed by this spell." % mode)

	# Outer slot level & availability.
	var outer_base_level := int(outer_spell.get("level", 0))
	var outer_slot_level := int(options.get("outer_slot_level", outer_base_level))
	if outer_base_level > 0 and (outer_slot_level < outer_base_level or outer_slot_level > 9):
		return _fail("invalid_outer_slot_level", "Outer slot level must be between %d and 9." % outer_base_level)
	var outer_pool := str(options.get("outer_slot_pool_id", SpellSlotRules.default_pool_id(caster)))
	if outer_base_level > 0 and SpellSlotRules.remaining(caster, outer_pool, outer_slot_level) < 1:
		return _fail("insufficient_outer_slot", "No level %d spell slot remains for the outer cast." % outer_slot_level)

	# Outer material component check (e.g. 200 GP powdered diamond).
	var outer_mat_req := Inventory.spell_material_requirement(outer_spell)
	if not caster.inventory.has_required_spell_component(outer_spell, caster.class_id):
		return _fail("outer_material_missing", "Required Material component for the outer spell is missing.")
	var outer_mat_instance := caster.inventory.required_spell_component_instance(outer_spell)
	if bool(outer_mat_req.get("exact", false)) and outer_mat_instance.is_empty():
		return _fail("outer_material_missing", "Required exact/priced Material component for the outer spell is missing.")

	# Anchor & trigger checks.
	var anchor_kind := str(options.get("anchor_kind", "surface"))
	if anchor_kind not in SUPPORTED_ANCHOR_KINDS:
		return _fail("invalid_anchor_kind", "Anchor kind must be 'surface' or 'object'.")
	var warded_object_id := str(options.get("warded_object_id", ""))
	if anchor_kind == "object" and warded_object_id.is_empty():
		return _fail("missing_warded_object", "Warding an object requires a warded_object_id.")
	var anchor_pos := _to_coord(options.get("anchor_position", [0, 0]))
	var room_var: Variant = options.get("room", {})
	if room_var is Dictionary and not (room_var as Dictionary).is_empty():
		var room_cells: Array = (room_var as Dictionary).get("cells", [])
		if not room_cells.is_empty() and not room_cells.any(func(cell): return _to_coord(cell) == anchor_pos):
			return _fail("anchor_outside_room", "Stored cast anchor position is outside this room.")

	var allowed_triggers: Array = policy.get("trigger_kinds", SUPPORTED_TRIGGER_KINDS)
	var trigger_in: Dictionary = options.get("trigger", {"kind": "entry"})
	var trigger_kind := str(trigger_in.get("kind", "entry"))
	if trigger_kind not in allowed_triggers:
		return _fail("invalid_trigger_kind", "Trigger kind '%s' is not supported." % trigger_kind)

	var plan := {
		"mode": mode,
		"required_seconds": required_seconds,
		"outer_base_level": outer_base_level,
		"outer_slot_level": outer_slot_level,
		"outer_pool": outer_pool,
		"outer_mat_consumed": bool(outer_mat_req.get("consumed", false)),
		"outer_mat_instance": outer_mat_instance,
		"anchor_kind": anchor_kind,
		"anchor_pos": anchor_pos,
		"warded_object_id": warded_object_id,
		"trigger_kind": trigger_kind,
		"trigger": trigger_in.duplicate(true),
		"plane": str(options.get("plane", "material")),
	}

	if mode == "explosive_runes":
		var runes: Dictionary = policy.get("explosive_runes", {})
		var valid_types: Array = runes.get("damage_types", [])
		var dmg_type := str(options.get("damage_type", "")).to_lower()
		if dmg_type not in valid_types:
			return _fail("invalid_damage_type", "Explosive Runes damage type '%s' must be one of %s." % [dmg_type, str(valid_types)])
		plan["damage_type"] = dmg_type
		plan["damage_formula"] = _compute_explosive_formula(runes, outer_base_level, outer_slot_level)
		plan["save_ability"] = str(runes.get("save_ability", "DEX")).to_upper()
		plan["half_on_save"] = bool(runes.get("half_on_save", true))
		plan["radius_feet"] = int(runes.get("radius_feet", 20))
	elif mode == "spell_glyph":
		var sg: Dictionary = policy.get("spell_glyph", {})
		var child_var: Variant = options.get("child_spell", {})
		if not child_var is Dictionary or (child_var as Dictionary).is_empty() or str((child_var as Dictionary).get("id", "")).is_empty():
			return _fail("missing_child_spell", "Spell Glyph requires a valid child_spell definition.")
		var child_spell: Dictionary = child_var
		if is_stored_cast_spell(child_spell):
			return _fail("recursive_stored_cast", "A stored cast cannot store another stored cast spell.")
		var child_base_level := int(child_spell.get("level", 0))
		var child_slot_level := int(options.get("child_slot_level", child_base_level))
		if child_base_level > outer_slot_level or child_slot_level > outer_slot_level:
			return _fail("child_level_exceeds_outer_slot", "Stored child spell level (%d) exceeds the outer slot level (%d)." % [maxi(child_base_level, child_slot_level), outer_slot_level])
		if child_base_level > 0 and child_slot_level < child_base_level:
			return _fail("invalid_child_slot_level", "Child slot level (%d) is below the child spell's base level (%d)." % [child_slot_level, child_base_level])
		var allowed_shapes: Array = sg.get("allowed_target_shapes", ["single", "area"])
		if not is_eligible_child_target(child_spell, allowed_shapes):
			return _fail("ineligible_child_target", "Stored child spell must target a single creature or an area.")

		# Child slot check (atomic with outer slot).
		var pay_child_slot := bool(sg.get("pay_child_slot", true)) and child_base_level > 0
		var child_pool := str(options.get("child_slot_pool_id", SpellSlotRules.default_pool_id(caster)))
		if pay_child_slot:
			var needed := 2 if (outer_base_level > 0 and child_pool == outer_pool and child_slot_level == outer_slot_level) else 1
			if SpellSlotRules.remaining(caster, child_pool, child_slot_level) < needed:
				return _fail("insufficient_child_slot", "Not enough level %d spell slots to pay both outer and stored child casts." % child_slot_level)

		# Child material check (atomic with outer material; prevent double-claiming one physical copy).
		var pay_child_materials := bool(sg.get("pay_child_materials", true))
		var child_mat_req := Inventory.spell_material_requirement(child_spell)
		var child_mat_instance := ""
		if pay_child_materials:
			if not caster.inventory.has_required_spell_component(child_spell, caster.class_id):
				return _fail("child_material_missing", "Required Material component for the stored child spell is missing.")
			child_mat_instance = _find_distinct_component_instance(caster.inventory, child_spell, outer_mat_instance if bool(outer_mat_req.get("consumed", false)) else "")
			if bool(child_mat_req.get("exact", false)) and child_mat_instance.is_empty():
				return _fail("child_material_missing", "A distinct required Material component copy for the stored child spell is missing.")

		plan["child_spell"] = child_spell.duplicate(true)
		plan["child_base_level"] = child_base_level
		plan["child_slot_level"] = child_slot_level
		plan["child_pool"] = child_pool
		plan["pay_child_slot"] = pay_child_slot
		plan["child_mat_consumed"] = pay_child_materials and bool(child_mat_req.get("consumed", false))
		plan["child_mat_instance"] = child_mat_instance
		plan["no_caster_concentration"] = bool(sg.get("no_caster_concentration", true))

	return {"ok": true, "plan": plan}


static func store_cast(caster: Character, outer_spell: Dictionary, options: Dictionary = {}) -> Dictionary:
	var check := preflight(caster, outer_spell, options)
	if not bool(check.get("ok", false)):
		return {"success": false, "reason": str(check.get("reason", "preflight_failed")), "message": str(check.get("message", "Stored cast preflight failed."))}

	var plan: Dictionary = check["plan"]
	var policy: Dictionary = outer_spell["stored_cast"]

	if bool(options.get("advance_cast_time", false)):
		GameManager.advance_campaign_time(int(plan["required_seconds"]))

	# Atomic payment: all checks passed above, now pay each cost ONCE.
	var outer_slot_spent := false
	if int(plan["outer_base_level"]) > 0:
		outer_slot_spent = SpellSlotRules.spend(caster, str(plan["outer_pool"]), int(plan["outer_slot_level"]))
		if not outer_slot_spent:
			return {"success": false, "reason": "outer_slot_spend_failed", "message": "Could not spend outer spell slot."}

	var outer_mat_consumed_id := ""
	if bool(plan["outer_mat_consumed"]) and not str(plan["outer_mat_instance"]).is_empty():
		var taken := caster.inventory.take_instance(str(plan["outer_mat_instance"]), "destruction")
		if taken.is_empty():
			if outer_slot_spent:
				SpellSlotRules.restore(caster, str(plan["outer_pool"]), int(plan["outer_slot_level"]))
			return {"success": false, "reason": "outer_material_consume_failed", "message": "Could not consume outer Material component."}
		outer_mat_consumed_id = str(plan["outer_mat_instance"])

	var child_slot_spent := false
	var child_mat_consumed_id := ""
	if str(plan["mode"]) == "spell_glyph":
		if bool(plan["pay_child_slot"]):
			child_slot_spent = SpellSlotRules.spend(caster, str(plan["child_pool"]), int(plan["child_slot_level"]))
			if not child_slot_spent:
				if outer_slot_spent:
					SpellSlotRules.restore(caster, str(plan["outer_pool"]), int(plan["outer_slot_level"]))
				return {"success": false, "reason": "child_slot_spend_failed", "message": "Could not spend child spell slot."}
		if bool(plan["child_mat_consumed"]) and not str(plan["child_mat_instance"]).is_empty():
			var taken_child := caster.inventory.take_instance(str(plan["child_mat_instance"]), "destruction")
			if taken_child.is_empty():
				if child_slot_spent:
					SpellSlotRules.restore(caster, str(plan["child_pool"]), int(plan["child_slot_level"]))
				if outer_slot_spent:
					SpellSlotRules.restore(caster, str(plan["outer_pool"]), int(plan["outer_slot_level"]))
				return {"success": false, "reason": "child_material_consume_failed", "message": "Could not consume child Material component."}
			child_mat_consumed_id = str(plan["child_mat_instance"])

	# Capture immutable cast snapshot WITHOUT firing any child spell effects.
	caster.spell_cast_serial += 1
	var caster_id := SpellEffects.caster_id(caster)
	var cast_id := str(options.get("id", "stored_cast:%s:%d" % [caster_id, caster.spell_cast_serial]))
	var stat_spell: Dictionary = plan["child_spell"] if str(plan["mode"]) == "spell_glyph" else outer_spell
	var ability := SpellPermissionRules.selected_ability(stat_spell, caster.get_spellcasting_ability())
	var snapshot_dc := SpellPermissionRules.save_dc(caster, stat_spell)
	var default_attack_bonus := caster.ability_scores.get_ability_modifier(ability) + caster.proficiency_bonus
	var snapshot_attack_bonus := int(stat_spell.get("_spell_attack_bonus_override", default_attack_bonus))
	var anchor_pos: Vector2i = plan["anchor_pos"]
	var now := int(GameManager.campaign_elapsed_seconds)
	var default_duration := int(policy.get("default_duration_seconds", -1))
	var expires_at := -1 if default_duration < 0 else now + default_duration

	var trigger_in: Dictionary = plan["trigger"]
	var trigger_record := {
		"kind": str(plan["trigger_kind"]),
		"radius_feet": int(trigger_in.get("radius_feet", plan.get("radius_feet", 0))),
		"ignored_character_ids": _string_array(trigger_in.get("ignored_character_ids", [])),
		"creature_types": _string_array(trigger_in.get("creature_types", [])),
		"sizes": _string_array(trigger_in.get("sizes", [])),
		"predicate_tag": str(trigger_in.get("predicate_tag", "")),
	}

	var payment_receipt := {
		"outer_slot_spent": outer_slot_spent,
		"outer_slot_level": int(plan["outer_slot_level"]),
		"outer_slot_pool_id": str(plan["outer_pool"]),
		"outer_material_consumed_id": outer_mat_consumed_id,
		"child_slot_spent": child_slot_spent,
		"child_slot_level": int(plan.get("child_slot_level", 0)),
		"child_slot_pool_id": str(plan.get("child_pool", "")),
		"child_material_consumed_id": child_mat_consumed_id,
	}

	var record := {
		"id": cast_id,
		"stored_cast": true,
		"state": "active",
		"outer_spell_id": str(outer_spell.get("id", "")),
		"outer_spell_name": str(outer_spell.get("name", "Stored Cast")),
		"outer_slot_level": int(plan["outer_slot_level"]),
		"mode": str(plan["mode"]),
		"caster_id": caster_id,
		"caster_name": caster.character_name,
		"caster_class_id": caster.class_id,
		"caster_level": caster.level,
		"caster_proficiency_bonus": caster.proficiency_bonus,
		"caster_ability_scores": caster.ability_scores.to_dict(),
		"spellcasting_ability": ability,
		"snapshot_save_dc": snapshot_dc,
		"snapshot_attack_bonus": snapshot_attack_bonus,
		"anchor_kind": str(plan["anchor_kind"]),
		"anchor_position": [anchor_pos.x, anchor_pos.y],
		"current_position": [anchor_pos.x, anchor_pos.y],
		"warded_object_id": str(plan["warded_object_id"]),
		"plane": str(plan["plane"]),
		"max_relocation_feet": int(policy.get("max_relocation_feet", DEFAULT_MAX_RELOCATION_FEET)),
		"trigger": trigger_record,
		"created_at_seconds": now,
		"expires_at_seconds": expires_at,
		"triggered_count": 0,
		"trigger_receipt": {},
		"payment_receipt": payment_receipt,
	}

	if str(plan["mode"]) == "explosive_runes":
		record["explosive_runes"] = {
			"damage_formula": str(plan["damage_formula"]),
			"damage_type": str(plan["damage_type"]),
			"save_ability": str(plan["save_ability"]),
			"half_on_save": bool(plan["half_on_save"]),
			"radius_feet": int(plan["radius_feet"]),
		}
	elif str(plan["mode"]) == "spell_glyph":
		var child_copy: Dictionary = (plan["child_spell"] as Dictionary).duplicate(true)
		var child_duration := SpellEffects.parse_duration_seconds(child_copy)
		record["child_spell"] = child_copy
		record["child_slot_level"] = int(plan["child_slot_level"])
		record["child_requires_concentration"] = bool(child_copy.get("concentration", false))
		record["child_duration_seconds"] = child_duration
		record["no_caster_concentration"] = bool(plan["no_caster_concentration"])

	var room_var: Variant = options.get("room", {})
	if room_var is Dictionary and not (room_var as Dictionary).is_empty():
		var room_add := LocalRoomAreas.add_stored_cast(room_var, record)
		if not bool(room_add.get("success", false)):
			return {"success": false, "reason": str(room_add.get("reason", "room_add_failed")), "message": str(room_add.get("message", "Could not register stored cast in room."))}
		record = room_add["record"]

	return {"success": true, "record": record, "payment_receipt": payment_receipt}


static func matches_trigger(record: Dictionary, trigger_event: Dictionary) -> bool:
	if str(record.get("state", "")) != "active" or int(record.get("triggered_count", 0)) > 0:
		return false
	var trigger: Dictionary = record.get("trigger", {})
	var expected_kind := str(trigger.get("kind", "entry"))
	var event_kind := str(trigger_event.get("kind", ""))
	if expected_kind != "any" and event_kind != expected_kind:
		return false
	if trigger_event.has("plane") and not str(trigger_event["plane"]).is_empty():
		if str(trigger_event["plane"]) != str(record.get("plane", "material")):
			return false
	var warded_id := str(record.get("warded_object_id", ""))
	if not warded_id.is_empty() and trigger_event.has("object_id"):
		if str(trigger_event["object_id"]) != warded_id:
			return false
	var actor_id := str(trigger_event.get("actor_id", ""))
	if not actor_id.is_empty() and actor_id in trigger.get("ignored_character_ids", []):
		return false
	var req_types: Array = trigger.get("creature_types", [])
	if not req_types.is_empty():
		var actor_type := str(trigger_event.get("creature_type", "")).to_lower()
		if actor_type not in req_types:
			return false
	var req_sizes: Array = trigger.get("sizes", [])
	if not req_sizes.is_empty():
		var actor_size := str(trigger_event.get("size", "")).to_lower()
		if actor_size not in req_sizes:
			return false
	var req_tag := str(trigger.get("predicate_tag", ""))
	if not req_tag.is_empty() and str(trigger_event.get("predicate_tag", "")) != req_tag:
		return false
	return true


static func trigger_release(record: Dictionary, trigger_event: Dictionary, targets: Array = [], options: Dictionary = {}) -> Dictionary:
	# Duplicate / reopen / ended refusal.
	var current_state := str(record.get("state", ""))
	if current_state != "active" or int(record.get("triggered_count", 0)) > 0:
		return {
			"success": false,
			"released": false,
			"reason": "already_consumed_or_ended",
			"state": current_state,
		}

	# Expiry check.
	var expires_at := int(record.get("expires_at_seconds", -1))
	if expires_at > 0 and int(GameManager.campaign_elapsed_seconds) >= expires_at:
		record["state"] = "expired"
		return {"success": false, "released": false, "reason": "expired", "state": "expired"}

	# Defensive relocation check.
	var anchor := _to_coord(record.get("anchor_position", [0, 0]))
	var current_pos := _to_coord(record.get("current_position", record.get("anchor_position", [0, 0])))
	if HexUtils.get_distance(anchor, current_pos) * 5 > int(record.get("max_relocation_feet", DEFAULT_MAX_RELOCATION_FEET)):
		record["state"] = "ended_relocated"
		return {"success": false, "released": false, "reason": "relocated_beyond_limit", "state": "ended_relocated"}

	if not matches_trigger(record, trigger_event):
		return {"success": false, "released": false, "reason": "trigger_mismatch", "state": "active"}

	# Mark consumed BEFORE resolving effects so re-entrant or duplicate triggers never fire twice.
	record["state"] = "consumed"
	record["triggered_count"] = int(record.get("triggered_count", 0)) + 1
	record["consumed_at_seconds"] = int(GameManager.campaign_elapsed_seconds)
	record["trigger_receipt"] = {
		"actor_id": str(trigger_event.get("actor_id", "")),
		"kind": str(trigger_event.get("kind", "")),
		"event_id": str(trigger_event.get("event_id", "")),
		"timestamp_seconds": int(GameManager.campaign_elapsed_seconds),
	}

	var eligible_targets := _filter_eligible_targets(record, targets)
	var mode := str(record.get("mode", ""))
	var snapshot_dc := int(record.get("snapshot_save_dc", 10))
	var snapshot_attack := int(record.get("snapshot_attack_bonus", 0))

	if mode == "explosive_runes":
		return _resolve_explosive_runes(record, eligible_targets, snapshot_dc, options)
	if mode == "spell_glyph":
		return _resolve_spell_glyph(record, eligible_targets, snapshot_dc, snapshot_attack, options)

	return {"success": false, "released": false, "reason": "unknown_mode", "state": "consumed"}


static func relocate(record: Dictionary, new_position: Vector2i, altitude_delta_feet: int = 0) -> Dictionary:
	var state := str(record.get("state", ""))
	if state != "active":
		return {"ended": false, "triggered": false, "state": state, "distance_feet": 0}
	var anchor := _to_coord(record.get("anchor_position", [0, 0]))
	var dist_feet := maxi(HexUtils.get_distance(anchor, new_position) * 5, absi(altitude_delta_feet))
	record["current_position"] = [new_position.x, new_position.y]
	var max_feet := int(record.get("max_relocation_feet", DEFAULT_MAX_RELOCATION_FEET))
	if dist_feet > max_feet:
		record["state"] = "ended_relocated"
		record["ended_at_seconds"] = int(GameManager.campaign_elapsed_seconds)
		record["ended_reason"] = "relocated_beyond_limit"
		return {"ended": true, "triggered": false, "state": "ended_relocated", "distance_feet": dist_feet}
	return {"ended": false, "triggered": false, "state": "active", "distance_feet": dist_feet}


static func dispel(record: Dictionary, dispel_slot_level: int, check_total: Callable = Callable()) -> Dictionary:
	var state := str(record.get("state", ""))
	if state != "active":
		return {"dispelled": false, "reason": "not_active", "state": state}
	var glyph_level := int(record.get("outer_slot_level", 3))
	var dc := 10 + glyph_level
	if glyph_level <= dispel_slot_level:
		record["state"] = "ended_dispelled"
		record["ended_at_seconds"] = int(GameManager.campaign_elapsed_seconds)
		record["ended_reason"] = "dispelled"
		return {"dispelled": true, "automatic": true, "glyph_level": glyph_level, "dc": dc, "state": "ended_dispelled"}
	var total := int(check_total.call()) if check_total.is_valid() else 0
	if total >= dc:
		record["state"] = "ended_dispelled"
		record["ended_at_seconds"] = int(GameManager.campaign_elapsed_seconds)
		record["ended_reason"] = "dispelled"
		return {"dispelled": true, "automatic": false, "check_total": total, "glyph_level": glyph_level, "dc": dc, "state": "ended_dispelled"}
	return {"dispelled": false, "automatic": false, "check_total": total, "glyph_level": glyph_level, "dc": dc, "state": "active"}


static func to_dict(record: Dictionary) -> Dictionary:
	return record.duplicate(true)


static func from_dict(data: Dictionary) -> Dictionary:
	var copy := data.duplicate(true)
	for int_field in ["outer_slot_level", "caster_level", "caster_proficiency_bonus", "snapshot_save_dc", "snapshot_attack_bonus", "max_relocation_feet", "created_at_seconds", "expires_at_seconds", "triggered_count", "child_slot_level", "child_duration_seconds", "consumed_at_seconds", "ended_at_seconds"]:
		if copy.has(int_field):
			copy[int_field] = int(copy[int_field])
	for coord_field in ["anchor_position", "current_position"]:
		if copy.has(coord_field):
			var c := _to_coord(copy[coord_field])
			copy[coord_field] = [c.x, c.y]
	if copy.has("explosive_runes") and copy["explosive_runes"] is Dictionary:
		var er: Dictionary = copy["explosive_runes"]
		if er.has("radius_feet"):
			er["radius_feet"] = int(er["radius_feet"])
	if copy.has("trigger") and copy["trigger"] is Dictionary:
		var tr: Dictionary = copy["trigger"]
		if tr.has("radius_feet"):
			tr["radius_feet"] = int(tr["radius_feet"])
	return copy


static func saved_error(data: Dictionary) -> String:
	if not data is Dictionary or data.is_empty():
		return "stored cast record must be a non-empty Dictionary."
	if not bool(data.get("stored_cast", false)):
		return "stored cast record is missing stored_cast marker."
	if str(data.get("id", "")).is_empty():
		return "stored cast record requires a non-empty id."
	if str(data.get("state", "")) not in VALID_STATES:
		return "stored cast record has invalid state: %s." % str(data.get("state", ""))
	if str(data.get("mode", "")) not in SUPPORTED_MODES:
		return "stored cast record has invalid mode: %s." % str(data.get("mode", ""))
	if str(data.get("outer_spell_id", "")).is_empty() or str(data.get("caster_id", "")).is_empty():
		return "stored cast record requires outer_spell_id and caster_id."
	var outer_lvl := int(data.get("outer_slot_level", -1))
	if outer_lvl < 0 or outer_lvl > 9:
		return "stored cast record outer_slot_level is out of range."
	if not data.get("anchor_position") is Array or (data["anchor_position"] as Array).size() != 2:
		return "stored cast record requires a 2-element anchor_position."
	if str(data.get("mode", "")) == "explosive_runes":
		var er: Variant = data.get("explosive_runes", null)
		if not er is Dictionary or str((er as Dictionary).get("damage_formula", "")).is_empty() or str((er as Dictionary).get("damage_type", "")).is_empty():
			return "stored cast explosive_runes payload is incomplete."
	elif str(data.get("mode", "")) == "spell_glyph":
		var child: Variant = data.get("child_spell", null)
		if not child is Dictionary or str((child as Dictionary).get("id", "")).is_empty():
			return "stored cast spell_glyph payload is missing child_spell."
	return ""


static func _resolve_explosive_runes(record: Dictionary, targets: Array, snapshot_dc: int, options: Dictionary) -> Dictionary:
	var runes: Dictionary = record.get("explosive_runes", {})
	var formula := str(runes.get("damage_formula", "5d8"))
	var damage_type := str(runes.get("damage_type", "fire"))
	var save_ability := str(runes.get("save_ability", "DEX"))
	var half_on_save := bool(runes.get("half_on_save", true))

	var rolled_damage := 0
	if options.has("forced_damage"):
		rolled_damage = maxi(0, int(options["forced_damage"]))
	else:
		var roll_details := Dice.parse_dice_details(formula, {})
		rolled_damage = maxi(0, int(roll_details.get("final_total", 0)))

	var forced_saves: Dictionary = options.get("forced_save_rolls", {})
	var results: Array[Dictionary] = []
	for target in targets:
		var target_id := _entity_id(target)
		var save_total := _roll_target_save(target, save_ability, snapshot_dc, forced_saves, options.get("decisions", {}))
		var saved := save_total >= snapshot_dc
		var amount := int(floor(float(rolled_damage) / 2.0)) if (saved and half_on_save) else (0 if saved else rolled_damage)
		var dmg_receipt := CombatAction.resolve_damage(target, amount, damage_type, {
			"damage_source_instance_id": str(record.get("id", "")),
			"damage_source_actor_id": str(record.get("caster_id", "")),
		})
		results.append({
			"target_id": target_id,
			"saved": saved,
			"save_ability": save_ability,
			"save_total": save_total,
			"save_dc": snapshot_dc,
			"rolled_damage": rolled_damage,
			"damage": int(dmg_receipt.get("resolved", amount)),
			"hp_loss": int(dmg_receipt.get("hp_loss", 0)),
			"damage_type": damage_type,
		})

	return {
		"success": true,
		"released": true,
		"mode": "explosive_runes",
		"stored_cast_id": str(record.get("id", "")),
		"outer_slot_level": int(record.get("outer_slot_level", 3)),
		"snapshot_save_dc": snapshot_dc,
		"damage_formula": formula,
		"damage_type": damage_type,
		"rolled_damage": rolled_damage,
		"targets": results,
		"results": results,
		"no_second_slot_spent": true,
		"state": str(record.get("state", "consumed")),
	}


static func _resolve_spell_glyph(record: Dictionary, targets: Array, snapshot_dc: int, snapshot_attack: int, options: Dictionary) -> Dictionary:
	var child_base: Dictionary = record.get("child_spell", {})
	var child_slot_level := int(record.get("child_slot_level", int(child_base.get("level", 0))))
	var no_conc := bool(record.get("no_caster_concentration", true))

	var release_spell := child_base.duplicate(true)
	release_spell["_save_dc_override"] = snapshot_dc
	release_spell["_spell_attack_bonus_override"] = snapshot_attack
	release_spell["_selected_spell_slot_level"] = child_slot_level
	release_spell["_stored_cast_release"] = true
	release_spell["_stored_cast_id"] = str(record.get("id", ""))
	if no_conc:
		release_spell["concentration"] = false
		var full_duration := int(record.get("child_duration_seconds", SpellEffects.parse_duration_seconds(child_base)))
		if full_duration != 0:
			release_spell["duration_seconds"] = full_duration

	var release_caster := _snapshot_caster(record)
	var target_shape := str(child_base.get("target", "single")).to_lower()
	var is_area := target_shape in AREA_TARGET_SHAPES \
		or child_base.has("area") \
		or child_base.has("area_radius") \
		or child_base.has("aoe") \
		or int(child_base.get("radius_feet", 0)) > 0 \
		or int(child_base.get("radius_hexes", 0)) > 0

	var chosen_targets: Array = targets if is_area else (targets.slice(0, 1) if not targets.is_empty() else [])
	var base_decisions: Dictionary = options.get("decisions", {})
	var results: Array[Dictionary] = []
	for target in chosen_targets:
		var target_decisions := base_decisions.duplicate(true)
		var res := SpellResolver.resolve(release_caster, target, release_spell, false, target_decisions, [], child_slot_level, 0)
		var target_id := _entity_id(target)
		var effect_cast: Dictionary = res.get("effect_cast", {})
		var source_id := str(effect_cast.get("source_id", ""))
		if no_conc and not source_id.is_empty():
			var rec: Dictionary = SpellEffects.records(target).get(source_id, {})
			if not rec.is_empty():
				rec["concentration"] = false
		results.append({
			"target_id": target_id,
			"result": res,
			"slot_level": child_slot_level,
			"save_dc": snapshot_dc,
			"attack_bonus": snapshot_attack,
			"source_id": source_id,
		})

	return {
		"success": true,
		"released": true,
		"mode": "spell_glyph",
		"stored_cast_id": str(record.get("id", "")),
		"child_spell_id": str(child_base.get("id", "")),
		"child_slot_level": child_slot_level,
		"snapshot_save_dc": snapshot_dc,
		"snapshot_attack_bonus": snapshot_attack,
		"child_requires_concentration": bool(record.get("child_requires_concentration", false)),
		"no_caster_concentration": no_conc,
		"no_second_slot_spent": true,
		"targets": results,
		"results": results,
		"state": str(record.get("state", "consumed")),
	}


static func _snapshot_caster(record: Dictionary) -> Character:
	var scores := AbilityScores.new()
	var saved_scores: Variant = record.get("caster_ability_scores", {})
	if saved_scores is Dictionary and not (saved_scores as Dictionary).is_empty():
		scores.from_dict(saved_scores)
	else:
		scores.from_dict({"STR": 10, "DEX": 10, "CON": 10, "INT": 16, "WIS": 16, "CHA": 16})
	var c := Character.new()
	var class_id := str(record.get("caster_class_id", "wizard"))
	if DataLoader.get_character_class(class_id).is_empty():
		class_id = "wizard"
	c.initialize(str(record.get("caster_name", "Stored Caster")), "human", class_id, scores)
	c.character_id = str(record.get("caster_id", "stored_caster"))
	c.level = maxi(1, int(record.get("caster_level", 1)))
	c.proficiency_bonus = maxi(2, int(record.get("caster_proficiency_bonus", 2)))
	c.is_alive = true
	c.current_hp = maxi(1, c.max_hp)
	return c


static func _filter_eligible_targets(record: Dictionary, targets: Array) -> Array:
	var out: Array = []
	var origin := _to_coord(record.get("current_position", record.get("anchor_position", [0, 0])))
	var radius_feet := 0
	if str(record.get("mode", "")) == "explosive_runes":
		radius_feet = int(record.get("explosive_runes", {}).get("radius_feet", 20))
	var record_plane := str(record.get("plane", "material"))
	for target in targets:
		if target == null:
			continue
		if target is Character:
			if not (target as Character).is_alive or (target as Character).current_hp <= 0:
				continue
		elif target is Dictionary:
			if not bool((target as Dictionary).get("is_alive", true)) or int((target as Dictionary).get("current_hp", 1)) <= 0:
				continue
			if (target as Dictionary).has("plane") and str((target as Dictionary)["plane"]) != record_plane:
				continue
			if radius_feet > 0 and (target as Dictionary).has("hex_position"):
				var t_pos := _to_coord((target as Dictionary)["hex_position"])
				if HexUtils.get_distance(origin, t_pos) * 5 > radius_feet:
					continue
		out.append(target)
	return out


static func _roll_target_save(target, ability: String, dc: int, forced_saves: Dictionary, decisions: Dictionary) -> int:
	var target_id := _entity_id(target)
	if forced_saves.has(target_id):
		return int(forced_saves[target_id])
	if target is Character:
		var res: Dictionary = (target as Character).saving_throw_test_to_dc(ability, dc, false, false, decisions)
		return int(res.get("total", 0))
	if target is Dictionary:
		var bonuses: Dictionary = (target as Dictionary).get("saving_throw_bonuses", {})
		var bonus := int(bonuses.get(ability, 0))
		if not bonuses.has(ability) and (target as Dictionary).has("ability_scores"):
			var score := int((target as Dictionary)["ability_scores"].get(ability, 10))
			bonus = int(floor(float(score - 10) / 2.0))
		return randi_range(1, 20) + bonus
	return 0


static func _compute_explosive_formula(runes: Dictionary, base_level: int, slot_level: int) -> String:
	var base_dice := str(runes.get("base_dice", "5d8")).strip_edges()
	var per_level := str(runes.get("upcast_dice_per_level", "1d8")).strip_edges()
	var extra_levels := maxi(0, slot_level - base_level)
	if extra_levels <= 0 or per_level.is_empty():
		return base_dice
	var rx := RegEx.new()
	rx.compile("^([0-9]+)[dD]([0-9]+)$")
	var base_m := rx.search(base_dice)
	var up_m := rx.search(per_level)
	if base_m != null and up_m != null and int(base_m.get_string(2)) == int(up_m.get_string(2)):
		var total_count := int(base_m.get_string(1)) + int(up_m.get_string(1)) * extra_levels
		return "%dd%d" % [total_count, int(base_m.get_string(2))]
	if up_m != null:
		return "%s + %dd%d" % [base_dice, int(up_m.get_string(1)) * extra_levels, int(up_m.get_string(2))]
	return base_dice


static func _find_distinct_component_instance(inv: Inventory, spell_data: Dictionary, exclude_instance_id: String) -> String:
	var req := Inventory.spell_material_requirement(spell_data)
	if not bool(req.get("exact", false)) or (req.get("item_ids", []) as Array).is_empty():
		return ""
	inv.copies.sync(inv)
	var pool: Array = []
	if str(req.get("role", "held")) == "worn":
		for slot in [Inventory.Slot.RING_1, Inventory.Slot.RING_2, Inventory.Slot.HEAD, Inventory.Slot.BODY]:
			if not str(inv.copies.equipped.get(slot, "")).is_empty():
				pool.append(inv.copies.equipped[slot])
	else:
		pool = inv.copies.backpack
	for instance_id in pool:
		var inst := str(instance_id)
		if inst == exclude_instance_id:
			continue
		var item_id := str(inv.copies.records.get(inst, {}).get("definition_id", ""))
		if item_id in req["item_ids"] and Inventory.material_worth_gp(DataLoader.get_item(item_id)) >= float(req["min_worth_gp"]):
			return inst
	return ""


static func _entity_id(entity) -> String:
	if entity is Character:
		return (entity as Character).character_id
	if entity is Dictionary:
		return str((entity as Dictionary).get("id", (entity as Dictionary).get("name", "target")))
	return "target"


static func _string_array(values: Variant) -> Array[String]:
	var out: Array[String] = []
	if values is Array:
		for item in values:
			var s := str(item)
			if not s.is_empty():
				out.append(s)
	return out


static func _to_coord(value: Variant) -> Vector2i:
	if value is Vector2i:
		return value
	if value is Array:
		return LocalRoomRules.coord(value)
	return Vector2i.ZERO


static func _fail(reason: String, message: String) -> Dictionary:
	return {"ok": false, "reason": reason, "message": message}

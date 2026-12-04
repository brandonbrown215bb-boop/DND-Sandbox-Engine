## Declarative combat containment rules: Swallow, Extradimensional Space, and Following Cargo (CXM-56, ADR-0018).
## Uses `CombatContainmentRules` to coexist alongside room-graph `ContainmentRules` in `src/dungeon/containment_rules.gd`.
## Zero creature-ID or spell-ID branches: all behavior is driven by declarative policy dictionaries.
class_name CombatContainmentRules
extends RefCounted

const SWALLOW_POLICY_KEYS := [
	"capacity", "max_size", "requires_own_grapple", "replaces_grapple",
	"conditions_while_swallowed", "total_cover", "disabled_attacks_while_occupied",
	"internal_damage", "disgorge_damage_threshold", "disgorge_save_ability",
	"disgorge_save_dc", "disgorge_on_death", "exit_range_feet", "exit_condition",
]

const SPACE_POLICY_KEYS := [
	"capacity", "max_size", "has_rope_toggle", "rope_pulled_up_default",
	"window_barrier", "exit_range_feet",
]

const CARGO_POLICY_KEYS := [
	"max_weight_lb", "follow_distance_feet", "max_range_feet",
	"max_elevation_gap_feet", "hover_height_feet", "drop_cargo_on_end",
]


static func _size_rank(size_name: String) -> int:
	return PhysicalFactsRules.VALID_SIZES.find(size_name.to_lower())


static func _entity_id(entity) -> String:
	if entity is Character:
		return entity.character_id
	if entity is Dictionary:
		if entity.has("character_id"):
			return str(entity.get("character_id", ""))
		if entity.has("id"):
			return str(entity.get("id", ""))
	if entity is String:
		return entity
	return ""


static func _entity_size(entity, context: Dictionary = {}) -> String:
	if context.has("size") and not str(context.get("size", "")).is_empty():
		return str(context.get("size", "")).to_lower()
	if entity is Dictionary and entity.has("size"):
		return str(entity.get("size", "")).to_lower()
	if entity is Character or entity is Dictionary:
		return PhysicalFactsRules.get_size(entity).to_lower()
	return ""


static func _to_coord(value: Variant) -> Vector2i:
	if value is Vector2i:
		return value
	if value is Array and value.size() >= 2:
		return Vector2i(int(value[0]), int(value[1]))
	return Vector2i.ZERO


static func _find_legal_exit_coord(origin: Vector2i, max_range_feet: int, context: Dictionary, include_origin: bool = false) -> Dictionary:
	var max_hexes := maxi(1, int(floor(float(max_range_feet) / 5.0)))
	var blocked: Array[Vector2i] = []
	for c in context.get("blocked_coords", []):
		blocked.append(_to_coord(c))
	for c in context.get("occupied_coords", []):
		blocked.append(_to_coord(c))
	var has_valid_filter := context.has("valid_coords")
	var valid_set: Array[Vector2i] = []
	if has_valid_filter:
		for c in context.get("valid_coords", []):
			valid_set.append(_to_coord(c))

	var candidates: Array[Vector2i] = []
	if include_origin:
		candidates.append(origin)
	if max_hexes == 1:
		for n in HexUtils.get_neighbors(origin):
			candidates.append(n)
	else:
		for c in HexUtils.get_hexes_in_range(origin, max_hexes):
			if c != origin:
				candidates.append(c)

	for cell in candidates:
		if cell in blocked:
			continue
		if has_valid_filter and cell not in valid_set:
			continue
		return {"found": true, "coord": cell}
	return {"found": false, "coord": origin}


# ---------------------------------------------------------------------------
# Pattern A: Swallow (Giant Frog pattern)
# ---------------------------------------------------------------------------

static func swallow_policy_error(policy: Variant) -> String:
	if not policy is Dictionary or policy.is_empty():
		return "swallow policy must be a non-empty object."
	for k in policy.keys():
		if str(k) not in SWALLOW_POLICY_KEYS:
			return "swallow policy accepts only %s." % ", ".join(SWALLOW_POLICY_KEYS)
	if not SharedSpell._integer(policy.get("capacity", 1), 1, 16):
		return "swallow capacity must be 1..16."
	if _size_rank(str(policy.get("max_size", ""))) < 0:
		return "swallow max_size must be a valid size."
	for flag in ["requires_own_grapple", "replaces_grapple", "total_cover", "disgorge_on_death"]:
		if policy.has(flag) and not policy[flag] is bool:
			return "swallow %s must be a boolean." % flag
	if policy.has("conditions_while_swallowed"):
		if not policy.conditions_while_swallowed is Array:
			return "swallow conditions_while_swallowed must be an array."
		for c in policy.conditions_while_swallowed:
			if str(c) not in SharedSpell.CONDITIONS:
				return "swallow unsupported condition '%s'." % str(c)
	if policy.has("internal_damage"):
		var dmg: Variant = policy.internal_damage
		if not dmg is Dictionary or not SharedSpell._formula(str(dmg.get("formula", ""))) or str(dmg.get("damage_type", "")) not in DataLoader.VALID_DAMAGE_TYPES:
			return "swallow internal_damage requires valid formula and damage_type."
	if policy.has("disgorge_damage_threshold") and not SharedSpell._integer(policy.disgorge_damage_threshold, 1, 1000):
		return "swallow disgorge_damage_threshold must be 1..1000."
	if policy.has("exit_range_feet") and not SharedSpell._integer(policy.exit_range_feet, 5, 30):
		return "swallow exit_range_feet must be 5..30."
	return ""


static func create_swallow_state(source_id: String, swallower_id: String, policy: Dictionary) -> Dictionary:
	var err := swallow_policy_error(policy)
	if not err.is_empty():
		return {"ok": false, "error": err}
	return {
		"ok": true,
		"source_id": source_id,
		"swallower_id": swallower_id,
		"policy": policy.duplicate(true),
		"occupants": [],
		"turn_damage_taken": 0,
		"release_pending": false,
		"pending_reason": "",
	}


static func attempt_swallow(state: Dictionary, swallower, target, context: Dictionary = {}) -> Dictionary:
	if not bool(state.get("ok", false)):
		return {"success": false, "reason": "invalid_state"}
	var policy: Dictionary = state.get("policy", {})
	var swallower_id := str(state.get("swallower_id", _entity_id(swallower)))
	var target_id := _entity_id(target)
	if target_id.is_empty():
		return {"success": false, "reason": "missing_target"}
	var occupants: Array = state.get("occupants", [])
	var cap := int(policy.get("capacity", 1))
	if occupants.size() >= cap:
		return {"success": false, "reason": "at_capacity"}
	var max_rank := _size_rank(str(policy.get("max_size", "small")))
	var target_size := _entity_size(target, context)
	var target_rank := _size_rank(target_size)
	if target_rank < 0 or target_rank > max_rank:
		return {"success": false, "reason": "target_too_large"}
	if bool(policy.get("requires_own_grapple", true)):
		var grappled_by := str(context.get("grappled_by_id", ""))
		if grappled_by.is_empty() and target is Dictionary:
			grappled_by = str(target.get("grappled_by_id", ""))
		if grappled_by != swallower_id:
			return {"success": false, "reason": "requires_own_grapple"}

	# Replace grapple with swallowed conditions.
	var source_id := str(state.get("source_id", "swallow"))
	var replaced_grapple := false
	if bool(policy.get("replaces_grapple", true)):
		replaced_grapple = true
		var grapple_source := str(context.get("grapple_source_id", ""))
		if not grapple_source.is_empty():
			CombatAction.remove_condition_source(target, grapple_source, ["grappled"])
		elif target is Dictionary and target.get("conditions") is Dictionary:
			target["conditions"].erase("grappled")
			target["grappled_by_id"] = ""
		elif target is Character and target.conditions.has("grappled"):
			target.conditions.erase("grappled")

	var applied_conditions: Array[String] = []
	for cond in policy.get("conditions_while_swallowed", ["blinded", "restrained"]):
		var cname := str(cond)
		CombatAction.apply_condition(target, cname, -1, source_id)
		applied_conditions.append(cname)

	occupants.append({
		"occupant_id": target_id,
		"size": target_size,
		"total_cover": bool(policy.get("total_cover", true)),
	})
	state["occupants"] = occupants
	state["turn_damage_taken"] = 0
	return {
		"success": true,
		"occupant_id": target_id,
		"replaced_grapple": replaced_grapple,
		"conditions_applied": applied_conditions,
		"total_cover": bool(policy.get("total_cover", true)),
	}


static func is_attack_disabled(state: Dictionary, attack_tag: String) -> bool:
	if state.get("occupants", []).is_empty():
		return false
	var disabled: Array = state.get("policy", {}).get("disabled_attacks_while_occupied", [])
	var tag := attack_tag.to_lower()
	for entry in disabled:
		if str(entry).to_lower() == tag:
			return true
	return false


static func has_total_cover(state: Dictionary, occupant_id: String) -> bool:
	for row in state.get("occupants", []):
		if str(row.get("occupant_id", "")) == occupant_id:
			return bool(row.get("total_cover", false))
	return false


static func process_swallow_turn_start(state: Dictionary, occupant, context: Dictionary = {}) -> Dictionary:
	if bool(state.get("release_pending", false)):
		return {"applied": false, "damage": 0, "reason": "release_pending"}
	var oid := _entity_id(occupant)
	var found := false
	for row in state.get("occupants", []):
		if str(row.get("occupant_id", "")) == oid:
			found = true
			break
	if not found:
		return {"applied": false, "damage": 0, "reason": "not_swallowed"}
	var dmg_spec: Dictionary = state.get("policy", {}).get("internal_damage", {})
	if dmg_spec.is_empty():
		return {"applied": false, "damage": 0, "reason": "no_internal_damage"}
	var amount := int(context["forced_damage"]) if context.has("forced_damage") else Dice.parse_dice_string(str(dmg_spec.get("formula", "1d4")))
	var dtype := str(dmg_spec.get("damage_type", "acid"))
	var res := CombatAction.resolve_damage(occupant, amount, dtype)
	return {
		"applied": true,
		"damage": int(res.get("resolved", amount)),
		"damage_type": dtype,
	}


static func record_internal_damage_to_swallower(state: Dictionary, swallower, damage: int, context: Dictionary = {}) -> Dictionary:
	if state.get("occupants", []).is_empty() or damage <= 0:
		return {"triggered_disgorge": false, "turn_damage_taken": int(state.get("turn_damage_taken", 0))}
	var policy: Dictionary = state.get("policy", {})
	var total := int(state.get("turn_damage_taken", 0)) + damage
	state["turn_damage_taken"] = total
	var threshold := int(policy.get("disgorge_damage_threshold", 0))
	if threshold <= 0 or total < threshold:
		return {"triggered_disgorge": false, "turn_damage_taken": total}
	if policy.has("disgorge_save_dc"):
		var ability := str(policy.get("disgorge_save_ability", "CON"))
		var dc := int(policy.get("disgorge_save_dc", 10))
		var roll := int(context["forced_save_roll"]) if context.has("forced_save_roll") else (
			int(swallower.saving_throw_test_to_dc(ability, dc).get("total", 0)) if swallower is Character else BarbarianRules.roll_monster_save(swallower, ability)
		)
		if roll >= dc:
			return {"triggered_disgorge": false, "saved": true, "save_total": roll, "save_dc": dc, "turn_damage_taken": total}
		return {"triggered_disgorge": true, "saved": false, "save_total": roll, "save_dc": dc, "turn_damage_taken": total}
	return {"triggered_disgorge": true, "turn_damage_taken": total}


static func disgorge_occupants(state: Dictionary, swallower_coord: Vector2i, occupants_by_id: Dictionary, context: Dictionary = {}) -> Dictionary:
	var policy: Dictionary = state.get("policy", {})
	var source_id := str(state.get("source_id", "swallow"))
	var exit_range := int(policy.get("exit_range_feet", 5))
	var exit_cond := str(policy.get("exit_condition", "prone"))
	var swallow_conds: Array = policy.get("conditions_while_swallowed", ["blinded", "restrained"])
	var released: Array[Dictionary] = []
	var remaining: Array = []
	var used_coords: Array[Vector2i] = []
	for c in context.get("occupied_coords", []):
		used_coords.append(_to_coord(c))

	for row in state.get("occupants", []):
		var oid := str(row.get("occupant_id", ""))
		var search_ctx := context.duplicate(true)
		search_ctx["occupied_coords"] = used_coords
		var spot := _find_legal_exit_coord(swallower_coord, exit_range, search_ctx, false)
		if not bool(spot.get("found", false)):
			remaining.append(row)
			state["release_pending"] = true
			state["pending_reason"] = "no_legal_exit_hex"
			continue
		var dest: Vector2i = spot["coord"]
		used_coords.append(dest)
		var entity = occupants_by_id.get(oid, null)
		if entity != null:
			CombatAction.remove_condition_source(entity, source_id, swallow_conds)
			if not exit_cond.is_empty():
				CombatAction.apply_condition(entity, exit_cond, 99)
			if entity is Dictionary:
				entity["hex_position"] = dest
		released.append({
			"occupant_id": oid,
			"coord": dest,
			"condition_applied": exit_cond,
		})
	state["occupants"] = remaining
	if remaining.is_empty():
		state["release_pending"] = false
		state["pending_reason"] = ""
		state["turn_damage_taken"] = 0
	return {
		"released": released,
		"deferred": not remaining.is_empty(),
		"remaining_count": remaining.size(),
	}


static func on_swallower_death(state: Dictionary, swallower_coord: Vector2i, occupants_by_id: Dictionary, context: Dictionary = {}) -> Dictionary:
	var policy: Dictionary = state.get("policy", {})
	if not bool(policy.get("disgorge_on_death", true)):
		return {"released": [], "deferred": false, "remaining_count": state.get("occupants", []).size()}
	return disgorge_occupants(state, swallower_coord, occupants_by_id, context)


# ---------------------------------------------------------------------------
# Pattern B: Extradimensional Space (Rope Trick pattern)
# ---------------------------------------------------------------------------

static func space_policy_error(policy: Variant) -> String:
	if not policy is Dictionary or policy.is_empty():
		return "space policy must be a non-empty object."
	for k in policy.keys():
		if str(k) not in SPACE_POLICY_KEYS:
			return "space policy accepts only %s." % ", ".join(SPACE_POLICY_KEYS)
	if not SharedSpell._integer(policy.get("capacity", 8), 1, 32):
		return "space capacity must be 1..32."
	if _size_rank(str(policy.get("max_size", ""))) < 0:
		return "space max_size must be a valid size."
	for flag in ["has_rope_toggle", "rope_pulled_up_default"]:
		if policy.has(flag) and not policy[flag] is bool:
			return "space %s must be a boolean." % flag
	if policy.has("window_barrier"):
		var err := BarrierRules.policy_error(policy.window_barrier)
		if not err.is_empty():
			return err
	if policy.has("exit_range_feet") and not SharedSpell._integer(policy.exit_range_feet, 5, 30):
		return "space exit_range_feet must be 5..30."
	return ""


static func create_space_state(source_id: String, caster_id: String, entry_coord: Vector2i, policy: Dictionary) -> Dictionary:
	var err := space_policy_error(policy)
	if not err.is_empty():
		return {"ok": false, "error": err, "active": false}
	var window_policy: Dictionary = policy.get("window_barrier", {
		"mode": "window",
		"blocks_all_spells": true,
		"blocks_attacks_across": true,
		"blocks_line_of_sight_across": true,
	})
	var barrier := BarrierRules.create_barrier(source_id + ":window", caster_id, window_policy, [Vector2i(1, 0)])
	return {
		"ok": true,
		"active": true,
		"source_id": source_id,
		"caster_id": caster_id,
		"entry_coord": entry_coord,
		"policy": policy.duplicate(true),
		"rope_pulled_up": bool(policy.get("rope_pulled_up_default", false)),
		"occupants": [],
		"window_barrier": barrier,
		"release_pending": false,
	}


static func set_rope_pulled_up(state: Dictionary, pulled_up: bool) -> Dictionary:
	if not bool(state.get("active", false)):
		return {"success": false, "reason": "space_inactive"}
	if not bool(state.get("policy", {}).get("has_rope_toggle", true)):
		return {"success": false, "reason": "no_rope_toggle"}
	state["rope_pulled_up"] = pulled_up
	return {"success": true, "rope_pulled_up": pulled_up}


static func admit_to_space(state: Dictionary, creature, context: Dictionary = {}) -> Dictionary:
	if not bool(state.get("active", false)):
		return {"success": false, "reason": "space_inactive"}
	if bool(state.get("rope_pulled_up", false)):
		return {"success": false, "reason": "rope_pulled_up"}
	var cid := _entity_id(creature)
	if cid.is_empty():
		return {"success": false, "reason": "missing_creature"}
	var occupants: Array = state.get("occupants", [])
	if cid in occupants:
		return {"success": false, "reason": "already_inside"}
	var policy: Dictionary = state.get("policy", {})
	if occupants.size() >= int(policy.get("capacity", 8)):
		return {"success": false, "reason": "at_capacity"}
	var max_rank := _size_rank(str(policy.get("max_size", "medium")))
	var sz := _entity_size(creature, context)
	var rank := _size_rank(sz)
	if rank < 0 or rank > max_rank:
		return {"success": false, "reason": "creature_too_large"}
	occupants.append(cid)
	state["occupants"] = occupants
	return {"success": true, "occupant_id": cid, "occupant_count": occupants.size()}


static func exit_space(state: Dictionary, creature_id: String, context: Dictionary = {}) -> Dictionary:
	var occupants: Array = state.get("occupants", [])
	if creature_id not in occupants:
		return {"success": false, "reason": "not_inside"}
	var entry: Vector2i = state.get("entry_coord", Vector2i.ZERO)
	var exit_range := int(state.get("policy", {}).get("exit_range_feet", 5))
	var spot := _find_legal_exit_coord(entry, exit_range, context, true)
	if not bool(spot.get("found", false)):
		state["release_pending"] = true
		return {"success": false, "deferred": true, "reason": "no_legal_exit_hex"}
	occupants.erase(creature_id)
	state["occupants"] = occupants
	return {"success": true, "occupant_id": creature_id, "coord": spot["coord"]}


## Evaluate an attack, spell, or line-of-sight across the extradimensional window boundary.
## Maps `from_inside` / `to_inside` onto synthetic interior/exterior coordinates for BarrierRules.
static func evaluate_window_crossing(state: Dictionary, kind: String, payload: Dictionary, from_inside: bool, to_inside: bool) -> Dictionary:
	var barrier: Dictionary = state.get("window_barrier", {})
	var from_coord := Vector2i(1, 0) if from_inside else Vector2i(0, 0)
	var to_coord := Vector2i(1, 0) if to_inside else Vector2i(0, 0)
	match kind.to_lower():
		"spell":
			return BarrierRules.evaluate_spell_crossing(barrier, payload, from_coord, to_coord, int(payload.get("slot_level", -1)))
		"attack", "projectile":
			var proj := payload.duplicate(true)
			proj["is_attack"] = true
			return BarrierRules.evaluate_projectile_crossing(barrier, proj, from_coord, to_coord)
		"line_of_sight", "los":
			return BarrierRules.evaluate_line_of_sight(barrier, from_coord, to_coord)
		_:
			return {"allowed": false, "reason": "unsupported_crossing_kind"}


static func end_space(state: Dictionary, context: Dictionary = {}) -> Dictionary:
	var entry: Vector2i = state.get("entry_coord", Vector2i.ZERO)
	var exit_range := int(state.get("policy", {}).get("exit_range_feet", 5))
	var released: Array[Dictionary] = []
	var remaining: Array = []
	var used_coords: Array[Vector2i] = []
	for c in context.get("occupied_coords", []):
		used_coords.append(_to_coord(c))
	for cid in state.get("occupants", []):
		var search_ctx := context.duplicate(true)
		search_ctx["occupied_coords"] = used_coords
		var spot := _find_legal_exit_coord(entry, exit_range, search_ctx, true)
		if not bool(spot.get("found", false)):
			remaining.append(cid)
			state["release_pending"] = true
			continue
		var dest: Vector2i = spot["coord"]
		used_coords.append(dest)
		released.append({"occupant_id": str(cid), "coord": dest})
	state["occupants"] = remaining
	state["active"] = false
	var wb: Dictionary = state.get("window_barrier", {})
	if not wb.is_empty():
		wb["active"] = false
	return {
		"released": released,
		"deferred": not remaining.is_empty(),
		"remaining_count": remaining.size(),
	}


# ---------------------------------------------------------------------------
# Pattern C: Following Cargo (Floating Disk pattern)
# ---------------------------------------------------------------------------

static func cargo_policy_error(policy: Variant) -> String:
	if not policy is Dictionary or policy.is_empty():
		return "cargo policy must be a non-empty object."
	for k in policy.keys():
		if str(k) not in CARGO_POLICY_KEYS:
			return "cargo policy accepts only %s." % ", ".join(CARGO_POLICY_KEYS)
	var max_w: Variant = policy.get("max_weight_lb", null)
	if not (max_w is int or max_w is float) or float(max_w) <= 0.0:
		return "cargo max_weight_lb must be a positive number."
	if not SharedSpell._integer(policy.get("follow_distance_feet", 20), 5, 100):
		return "cargo follow_distance_feet must be 5..100."
	if not SharedSpell._integer(policy.get("max_range_feet", 100), 10, 500):
		return "cargo max_range_feet must be 10..500."
	if not SharedSpell._integer(policy.get("max_elevation_gap_feet", 10), 0, 100):
		return "cargo max_elevation_gap_feet must be 0..100."
	if policy.has("hover_height_feet") and not SharedSpell._integer(policy.hover_height_feet, 0, 30):
		return "cargo hover_height_feet must be 0..30."
	if policy.has("drop_cargo_on_end") and not policy.drop_cargo_on_end is bool:
		return "cargo drop_cargo_on_end must be a boolean."
	return ""


static func create_cargo_state(source_id: String, caster_id: String, origin_coord: Vector2i, policy: Dictionary, elevation_feet: int = 0) -> Dictionary:
	var err := cargo_policy_error(policy)
	if not err.is_empty():
		return {"ok": false, "error": err, "active": false}
	return {
		"ok": true,
		"active": true,
		"source_id": source_id,
		"caster_id": caster_id,
		"coord": origin_coord,
		"elevation_feet": elevation_feet,
		"policy": policy.duplicate(true),
		"cargo": [],
		"current_weight_lb": 0.0,
		"lagging": false,
		"ended_reason": "",
		"dropped_items": [],
	}


static func load_cargo_item(state: Dictionary, item: Dictionary) -> Dictionary:
	if not bool(state.get("active", false)):
		return {"success": false, "reason": "cargo_inactive"}
	var item_id := str(item.get("id", item.get("copy_id", "")))
	if item_id.is_empty():
		return {"success": false, "reason": "missing_item_id"}
	for existing in state.get("cargo", []):
		if str(existing.get("id", "")) == item_id:
			return {"success": false, "reason": "duplicate_item_id"}
	var weight: Variant = item.get("weight_lb", null)
	if not (weight is int or weight is float) or float(weight) < 0.0:
		return {"success": false, "reason": "unknown_weight"}
	var w := float(weight)
	var current := float(state.get("current_weight_lb", 0.0))
	var max_w := float(state.get("policy", {}).get("max_weight_lb", 500.0))
	if current + w > max_w + 0.0001:
		return {"success": false, "reason": "exceeds_weight_capacity", "current_weight_lb": current, "max_weight_lb": max_w}
	var stored := item.duplicate(true)
	stored["id"] = item_id
	stored["weight_lb"] = w
	state["cargo"].append(stored)
	state["current_weight_lb"] = current + w
	return {"success": true, "current_weight_lb": state["current_weight_lb"], "item_count": state["cargo"].size()}


static func unload_cargo_item(state: Dictionary, item_id: String) -> Dictionary:
	var cargo: Array = state.get("cargo", [])
	for i in range(cargo.size()):
		if str(cargo[i].get("id", "")) == item_id:
			var removed: Dictionary = cargo[i]
			cargo.remove_at(i)
			state["current_weight_lb"] = maxf(0.0, float(state.get("current_weight_lb", 0.0)) - float(removed.get("weight_lb", 0.0)))
			return {"success": true, "item": removed, "current_weight_lb": state["current_weight_lb"]}
	return {"success": false, "reason": "item_not_found"}


static func update_follow_position(state: Dictionary, caster_coord: Vector2i, caster_elevation_feet: int = 0, context: Dictionary = {}) -> Dictionary:
	if not bool(state.get("active", false)):
		return {"active": false, "moved": false, "reason": "cargo_inactive"}
	var policy: Dictionary = state.get("policy", {})
	var follow_ft := int(policy.get("follow_distance_feet", 20))
	var max_range_ft := int(policy.get("max_range_feet", 100))
	var max_gap_ft := int(policy.get("max_elevation_gap_feet", 10))
	var cur_coord: Vector2i = state.get("coord", Vector2i.ZERO)
	var cur_elev := int(state.get("elevation_feet", 0))
	var start_dist_ft := HexUtils.get_distance(cur_coord, caster_coord) * 5

	if start_dist_ft > max_range_ft:
		var ended := end_cargo(state, "exceeded_max_range")
		return {"active": false, "moved": false, "ended": true, "reason": "exceeded_max_range", "dropped_items": ended["dropped_items"], "drop_coord": cur_coord}

	if start_dist_ft <= follow_ft:
		state["lagging"] = false
		return {"active": true, "moved": false, "coord": cur_coord, "lagging": false, "blocked_by_gap": false}

	var elev_map: Dictionary = context.get("elevation_by_coord", {})
	var gap_map: Dictionary = context.get("gaps_by_coord", {})
	var path := HexUtils.hex_line(cur_coord, caster_coord)
	var moved := false
	var blocked_by_gap := false

	for step in path:
		if step == cur_coord:
			continue
		var dist_now := HexUtils.get_distance(cur_coord, caster_coord) * 5
		if dist_now <= follow_ft:
			break
		var step_elev := int(elev_map.get(step, caster_elevation_feet))
		var gap_depth := int(gap_map.get(step, 0))
		if absi(step_elev - cur_elev) > max_gap_ft or gap_depth > max_gap_ft:
			blocked_by_gap = true
			break
		cur_coord = step
		cur_elev = step_elev
		moved = true

	state["coord"] = cur_coord
	state["elevation_feet"] = cur_elev
	var final_dist_ft := HexUtils.get_distance(cur_coord, caster_coord) * 5
	state["lagging"] = final_dist_ft > follow_ft
	if final_dist_ft > max_range_ft:
		var ended := end_cargo(state, "exceeded_max_range")
		return {"active": false, "moved": moved, "ended": true, "blocked_by_gap": blocked_by_gap, "reason": "exceeded_max_range", "dropped_items": ended["dropped_items"], "drop_coord": cur_coord}

	return {
		"active": true,
		"moved": moved,
		"coord": cur_coord,
		"elevation_feet": cur_elev,
		"lagging": state["lagging"],
		"blocked_by_gap": blocked_by_gap,
	}


static func end_cargo(state: Dictionary, reason: String = "ended") -> Dictionary:
	state["active"] = false
	state["ended_reason"] = reason
	var dropped: Array = []
	if bool(state.get("policy", {}).get("drop_cargo_on_end", true)):
		dropped = state.get("cargo", []).duplicate(true)
	state["cargo"] = []
	state["current_weight_lb"] = 0.0
	state["dropped_items"] = dropped
	return {
		"active": false,
		"reason": reason,
		"drop_coord": state.get("coord", Vector2i.ZERO),
		"dropped_items": dropped,
	}

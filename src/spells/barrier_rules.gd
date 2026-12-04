## Declarative selective barriers & crossing evaluation (CXM-29, ADR-0018).
## Zero spell-ID or creature-ID branches: behavior is driven solely by barrier policy data.
class_name BarrierRules
extends RefCounted

const VALID_MODES := ["encapsulation", "wall", "circle", "window"]
const VALID_ABILITIES := ["STR", "DEX", "CON", "INT", "WIS", "CHA"]
const POLICY_KEYS := [
	"mode",
	"snapshot_initial_occupants",
	"max_permitted_creatures",
	"permitted_sizes",
	"block_excluded_creatures",
	"block_unpermitted_objects",
	"blocks_spells_up_to_level",
	"blocks_all_spells",
	"blocks_attacks_across",
	"blocks_line_of_sight_across",
	"end_on_caster_leave",
	"single_instance_per_caster",
	"deflects_projectile_kinds",
	"allows_projectile_kinds",
	"disperses_gas",
	"blocks_flying_sizes",
	"filtered_creature_types",
	"reversed",
	"planar_crossing_save",
]


## Validate a declarative barrier policy dictionary. Returns "" when valid.
static func policy_error(spec: Variant) -> String:
	if not spec is Dictionary or spec.is_empty():
		return "barrier must be a non-empty object."
	for k in spec.keys():
		if str(k) not in POLICY_KEYS:
			return "barrier accepts only %s." % ", ".join(POLICY_KEYS)
	if spec.has("mode") and str(spec.mode) not in VALID_MODES:
		return "barrier mode must be one of %s." % ", ".join(VALID_MODES)
	for flag in [
		"snapshot_initial_occupants", "block_excluded_creatures", "block_unpermitted_objects",
		"blocks_all_spells", "blocks_attacks_across", "blocks_line_of_sight_across",
		"end_on_caster_leave", "single_instance_per_caster", "disperses_gas", "reversed",
	]:
		if spec.has(flag) and not spec[flag] is bool:
			return "barrier %s must be a boolean." % flag
	if spec.has("max_permitted_creatures") and not SharedSpell._integer(spec.max_permitted_creatures, 0, 64):
		return "barrier max_permitted_creatures must be 0..64."
	if spec.has("blocks_spells_up_to_level") and not SharedSpell._integer(spec.blocks_spells_up_to_level, 0, 9):
		return "barrier blocks_spells_up_to_level must be 0..9."
	for size_key in ["permitted_sizes", "blocks_flying_sizes"]:
		if spec.has(size_key):
			var sizes: Variant = spec[size_key]
			if not sizes is Array or sizes.is_empty():
				return "barrier %s must be a non-empty list." % size_key
			for entry in sizes:
				if str(entry).to_lower() not in PhysicalFactsRules.VALID_SIZES:
					return "barrier %s contains unsupported size '%s'." % [size_key, str(entry)]
	for list_key in ["deflects_projectile_kinds", "allows_projectile_kinds", "filtered_creature_types"]:
		if spec.has(list_key):
			var items: Variant = spec[list_key]
			if not items is Array or items.is_empty():
				return "barrier %s must be a non-empty list." % list_key
			for entry in items:
				if not entry is String or str(entry).strip_edges().is_empty():
					return "barrier %s entries must be non-empty strings." % list_key
	if spec.has("planar_crossing_save"):
		var save_spec: Variant = spec.planar_crossing_save
		if not save_spec is Dictionary or save_spec.is_empty():
			return "barrier planar_crossing_save must be a non-empty object."
		for sk in save_spec.keys():
			if str(sk) not in ["ability", "dc"]:
				return "barrier planar_crossing_save accepts only ability and dc."
		if str(save_spec.get("ability", "")) not in VALID_ABILITIES:
			return "barrier planar_crossing_save requires a valid ability."
		if save_spec.has("dc") and not SharedSpell._integer(save_spec.dc, 1, 100):
			return "barrier planar_crossing_save dc must be 1..100."
	return ""


static func _to_coord(value: Variant) -> Vector2i:
	if value is Vector2i:
		return value
	if value is Array and value.size() >= 2:
		return Vector2i(int(value[0]), int(value[1]))
	return Vector2i.ZERO


static func _normalize_coords(coords: Array) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for cell in coords:
		var c := _to_coord(cell)
		if c not in out:
			out.append(c)
	return out


static func _entity_id(entity) -> String:
	if entity is Character:
		return entity.character_id
	if entity is Dictionary:
		if entity.has("character_id"):
			return str(entity.get("character_id", ""))
		if entity.has("id"):
			return str(entity.get("id", ""))
		if entity.has("object_id"):
			return str(entity.get("object_id", ""))
	if entity is String:
		return entity
	return ""


static func _entity_size(entity, context: Dictionary = {}) -> String:
	if context.has("size") and not str(context.get("size", "")).is_empty():
		return str(context.get("size", "")).to_lower()
	if entity is Dictionary and entity.has("size"):
		return str(entity.get("size", "")).to_lower()
	if entity is Character or entity is Dictionary:
		var measured := PhysicalFactsRules.get_size(entity)
		if not measured.is_empty():
			return measured.to_lower()
	return ""


static func _entity_creature_type(entity, context: Dictionary = {}) -> String:
	if context.has("creature_type") and not str(context.get("creature_type", "")).is_empty():
		return str(context.get("creature_type", "")).to_lower()
	if entity is Dictionary:
		if entity.has("creature_type"):
			return str(entity.get("creature_type", "")).to_lower()
		if entity.has("type"):
			return str(entity.get("type", "")).to_lower()
	if entity is Character:
		var race_data := DataLoader.get_race(entity.race_id)
		return str(race_data.get("creature_type", "humanoid")).to_lower()
	return ""


static func _lower_list(values: Array) -> Array[String]:
	var out: Array[String] = []
	for v in values:
		out.append(str(v).to_lower())
	return out


## Create a live barrier state from a declarative policy.
## If `options.active_barriers` is provided and `single_instance_per_caster` is true,
## ends only prior barriers belonging to the same caster + group_key.
static func create_barrier(source_id: String, caster_id: String, policy: Dictionary, footprint: Array, options: Dictionary = {}) -> Dictionary:
	var err := policy_error(policy)
	if not err.is_empty():
		return {"ok": false, "error": err, "active": false}
	var norm_coords := _normalize_coords(footprint)
	var group_key := str(options.get("group_key", policy.get("mode", "barrier")))
	var collapsed_sources: Array[String] = []
	if bool(policy.get("single_instance_per_caster", false)) and options.get("active_barriers") is Dictionary:
		collapsed_sources = handle_recast(options["active_barriers"], caster_id, group_key, source_id)
	var permitted_creatures: Array[String] = []
	var excluded_initial_creatures: Array[String] = []
	var permitted_objects: Array[String] = []
	var permitted_sizes := _lower_list(policy.get("permitted_sizes", []))
	var max_permitted := int(policy.get("max_permitted_creatures", -1))
	if bool(policy.get("snapshot_initial_occupants", false)):
		if not caster_id.is_empty():
			permitted_creatures.append(caster_id)
		var admitted_others := 0
		for entry in options.get("initial_creatures", []):
			var cid := _entity_id(entry)
			if cid.is_empty() or cid in permitted_creatures:
				continue
			var pos: Vector2i = _to_coord(entry.get("hex_position", entry.get("coord", Vector2i.ZERO))) if entry is Dictionary else Vector2i.ZERO
			var inside := norm_coords.is_empty() or pos in norm_coords
			if not inside:
				excluded_initial_creatures.append(cid)
				continue
			var sz := _entity_size(entry)
			if not permitted_sizes.is_empty() and (sz.is_empty() or sz not in permitted_sizes):
				excluded_initial_creatures.append(cid)
				continue
			if max_permitted >= 0 and admitted_others >= max_permitted:
				excluded_initial_creatures.append(cid)
				continue
			permitted_creatures.append(cid)
			admitted_others += 1
		for obj in options.get("initial_objects", []):
			var oid := _entity_id(obj)
			if oid.is_empty() or oid in permitted_objects:
				continue
			var obj_inside := true
			if obj is Dictionary and (obj.has("hex_position") or obj.has("coord")):
				var opos := _to_coord(obj.get("hex_position", obj.get("coord", Vector2i.ZERO)))
				obj_inside = norm_coords.is_empty() or opos in norm_coords
			if obj_inside:
				permitted_objects.append(oid)
	var reversed := bool(options.get("reversed", policy.get("reversed", false)))
	var state := {
		"ok": true,
		"active": true,
		"source_id": source_id,
		"caster_id": caster_id,
		"group_key": group_key,
		"policy": policy.duplicate(true),
		"mode": str(policy.get("mode", "encapsulation")),
		"footprint": norm_coords,
		"permitted_creature_ids": permitted_creatures,
		"excluded_initial_creature_ids": excluded_initial_creatures,
		"permitted_object_ids": permitted_objects,
		"reversed": reversed,
		"save_dc": int(options.get("save_dc", 0)),
		"ended_reason": "",
		"collapsed_source_ids": collapsed_sources,
	}
	if options.get("active_barriers") is Dictionary:
		options["active_barriers"][source_id] = state
	return state


## End only prior active barriers owned by `caster_id` in the same `group_key`.
static func handle_recast(active_barriers: Dictionary, caster_id: String, group_key: String, new_source_id: String = "") -> Array[String]:
	var ended: Array[String] = []
	for sid in active_barriers.keys():
		if str(sid) == new_source_id:
			continue
		var b: Variant = active_barriers[sid]
		if not b is Dictionary or not bool(b.get("active", false)):
			continue
		if str(b.get("caster_id", "")) != caster_id:
			continue
		if str(b.get("group_key", "")) != group_key:
			continue
		var pol: Dictionary = b.get("policy", {})
		if not bool(pol.get("single_instance_per_caster", false)):
			continue
		b["active"] = false
		b["ended_reason"] = "recast"
		ended.append(str(sid))
	return ended


static func is_inside(barrier: Dictionary, coord: Vector2i) -> bool:
	if not bool(barrier.get("active", false)):
		return false
	return coord in barrier.get("footprint", [])


## Determine whether movement/effect from `from_coord` to `to_coord` crosses the barrier boundary.
static func crosses_boundary(barrier: Dictionary, from_coord: Vector2i, to_coord: Vector2i) -> Dictionary:
	if not bool(barrier.get("active", false)):
		return {"crosses": false, "direction": "none"}
	var footprint: Array = barrier.get("footprint", [])
	if footprint.is_empty():
		return {"crosses": false, "direction": "none"}
	var mode := str(barrier.get("mode", "encapsulation"))
	if mode == "wall":
		if from_coord == to_coord:
			return {"crosses": false, "direction": "none"}
		var line := HexUtils.hex_line(from_coord, to_coord)
		for cell in line:
			if cell in footprint:
				return {"crosses": true, "direction": "through"}
		return {"crosses": false, "direction": "none"}
	var from_in := from_coord in footprint
	var to_in := to_coord in footprint
	if not from_in and to_in:
		return {"crosses": true, "direction": "entering"}
	if from_in and not to_in:
		return {"crosses": true, "direction": "exiting"}
	if not from_in and not to_in and from_coord != to_coord:
		for cell in HexUtils.hex_line(from_coord, to_coord):
			if cell in footprint:
				return {"crosses": true, "direction": "through"}
	return {"crosses": false, "direction": "none"}


static func _roll_crossing_save(creature, ability: String, dc: int, context: Dictionary) -> Dictionary:
	var total := 0
	if context.has("forced_save_roll"):
		total = int(context["forced_save_roll"])
	elif creature is Character:
		total = int(creature.saving_throw_test_to_dc(ability, dc).get("total", 0))
	elif creature is Dictionary:
		total = BarbarianRules.roll_monster_save(creature, ability)
	return {"total": total, "dc": dc, "saved": total >= dc}


## Evaluate a creature attempting to cross a barrier boundary.
## Rejected crossings ALWAYS return spent_distance_feet = 0 and spent_payload = false.
static func evaluate_creature_crossing(barrier: Dictionary, creature, from_coord: Vector2i, to_coord: Vector2i, context: Dictionary = {}) -> Dictionary:
	var cost_feet := int(context.get("movement_cost_feet", HexUtils.get_distance(from_coord, to_coord) * 5))
	var base := {
		"allowed": true,
		"reason": "",
		"direction": "none",
		"spent_distance_feet": cost_feet,
		"spent_payload": false,
		"barrier_ended": false,
		"save_required": false,
		"saved": false,
		"save_total": 0,
		"save_dc": 0,
	}
	if not bool(barrier.get("active", false)):
		return base
	var crossing := crosses_boundary(barrier, from_coord, to_coord)
	if not bool(crossing.get("crosses", false)):
		return base
	var direction := str(crossing.get("direction", "none"))
	base["direction"] = direction
	var policy: Dictionary = barrier.get("policy", {})
	var cid := _entity_id(creature)
	var caster_id := str(barrier.get("caster_id", ""))

	# Caster leaving collapses encapsulation dome immediately (e.g. Tiny Hut).
	if bool(policy.get("end_on_caster_leave", false)) and direction == "exiting" and not cid.is_empty() and cid == caster_id:
		barrier["active"] = false
		barrier["ended_reason"] = "caster_left"
		base["barrier_ended"] = true
		base["reason"] = "caster_left_barrier"
		return base

	# Excluded creatures cannot cross encapsulation barrier.
	if bool(policy.get("block_excluded_creatures", false)):
		var permitted: Array = barrier.get("permitted_creature_ids", [])
		if cid.is_empty() or cid not in permitted:
			base["allowed"] = false
			base["reason"] = "excluded_creature"
			base["spent_distance_feet"] = 0
			base["spent_payload"] = false
			return base

	# Flying size restriction (e.g. Wind Wall blocks Tiny/Small flying creatures).
	var move_mode := str(context.get("movement_mode", "walk")).to_lower()
	if move_mode == "fly" and policy.has("blocks_flying_sizes"):
		var blocked_sizes := _lower_list(policy.get("blocks_flying_sizes", []))
		var sz := _entity_size(creature, context)
		if not sz.is_empty() and sz in blocked_sizes:
			base["allowed"] = false
			base["reason"] = "flying_size_blocked"
			base["spent_distance_feet"] = 0
			base["spent_payload"] = false
			return base

	# Creature-type filter (e.g. Magic Circle, normal keeps out / reversed traps inside).
	if policy.has("filtered_creature_types"):
		var filtered := _lower_list(policy.get("filtered_creature_types", []))
		var ctype := _entity_creature_type(creature, context)
		if not ctype.is_empty() and ctype in filtered:
			var reversed := bool(barrier.get("reversed", policy.get("reversed", false)))
			var blocked_dir := (direction == "exiting") if reversed else (direction in ["entering", "through"])
			if blocked_dir:
				if move_mode in ["teleport", "planar"] and policy.has("planar_crossing_save"):
					var save_spec: Dictionary = policy.planar_crossing_save
					var ability := str(save_spec.get("ability", "CHA"))
					var dc := int(context.get("save_dc", save_spec.get("dc", barrier.get("save_dc", 10))))
					var save_res := _roll_crossing_save(creature, ability, dc, context)
					base["save_required"] = true
					base["save_dc"] = dc
					base["save_total"] = int(save_res.total)
					base["saved"] = bool(save_res.saved)
					if not bool(save_res.saved):
						base["allowed"] = false
						base["reason"] = "planar_crossing_save_failed"
						base["spent_distance_feet"] = 0
						base["spent_payload"] = false
					return base
				base["allowed"] = false
				base["reason"] = "creature_type_trapped_inside" if reversed else "creature_type_blocked"
				base["spent_distance_feet"] = 0
				base["spent_payload"] = false
				return base

	return base


## Evaluate a projectile or physical object crossing a barrier boundary.
static func evaluate_projectile_crossing(barrier: Dictionary, projectile: Dictionary, from_coord: Vector2i, to_coord: Vector2i) -> Dictionary:
	var result := {"allowed": true, "deflected": false, "reason": "", "spent_payload": false}
	if not bool(barrier.get("active", false)):
		return result
	var crossing := crosses_boundary(barrier, from_coord, to_coord)
	if not bool(crossing.get("crosses", false)):
		return result
	var policy: Dictionary = barrier.get("policy", {})
	var proj_kind := str(projectile.get("kind", "")).to_lower()

	if bool(policy.get("blocks_attacks_across", false)) and bool(projectile.get("is_attack", true)):
		return {"allowed": false, "deflected": false, "reason": "attacks_blocked_across_boundary", "spent_payload": false}

	# Explicit projectile allowlist (e.g. boulders/siege pass through Wind Wall).
	if policy.has("allows_projectile_kinds"):
		var allowed_kinds := _lower_list(policy.get("allows_projectile_kinds", []))
		if not proj_kind.is_empty() and proj_kind in allowed_kinds:
			return result

	# Selective projectile deflection (e.g. arrows/bolts deflected by Wind Wall).
	if policy.has("deflects_projectile_kinds"):
		var deflected_kinds := _lower_list(policy.get("deflects_projectile_kinds", []))
		if not proj_kind.is_empty() and proj_kind in deflected_kinds:
			return {"allowed": false, "deflected": true, "reason": "projectile_deflected", "spent_payload": false}

	# Encapsulation object admission (e.g. Tiny Hut blocks objects not inside at cast time).
	if bool(policy.get("block_unpermitted_objects", false)):
		var oid := _entity_id(projectile)
		var permitted_objs: Array = barrier.get("permitted_object_ids", [])
		if oid.is_empty() or oid not in permitted_objs:
			return {"allowed": false, "deflected": false, "reason": "object_blocked", "spent_payload": false}

	return result


## Evaluate a spell crossing a barrier boundary.
static func evaluate_spell_crossing(barrier: Dictionary, spell: Dictionary, from_coord: Vector2i, to_coord: Vector2i, slot_level: int = -1) -> Dictionary:
	var result := {"allowed": true, "reason": "", "spent_payload": false}
	if not bool(barrier.get("active", false)):
		return result
	var crossing := crosses_boundary(barrier, from_coord, to_coord)
	if not bool(crossing.get("crosses", false)):
		return result
	var policy: Dictionary = barrier.get("policy", {})
	if bool(policy.get("blocks_all_spells", false)):
		return {"allowed": false, "reason": "spells_blocked_across_boundary", "spent_payload": false}
	if policy.has("blocks_spells_up_to_level"):
		var max_blocked := int(policy.get("blocks_spells_up_to_level", -1))
		var effective_level := slot_level if slot_level >= 0 else int(spell.get("level", 0))
		if effective_level <= max_blocked:
			return {"allowed": false, "reason": "spell_level_blocked", "spent_payload": false}
	return result


## Evaluate a gas or vapor effect overlapping or crossing a barrier.
static func evaluate_gas_crossing(barrier: Dictionary, gas_effect: Dictionary, coords: Array) -> Dictionary:
	if not bool(barrier.get("active", false)):
		return {"allowed": true, "dispersed": false, "reason": ""}
	var policy: Dictionary = barrier.get("policy", {})
	if not bool(policy.get("disperses_gas", false)):
		return {"allowed": true, "dispersed": false, "reason": ""}
	var is_gas := bool(gas_effect.get("gas", false)) or str(gas_effect.get("kind", "")).to_lower() in ["gas", "vapor", "fog", "cloud"]
	if not is_gas:
		return {"allowed": true, "dispersed": false, "reason": ""}
	var footprint: Array = barrier.get("footprint", [])
	for cell in coords:
		if _to_coord(cell) in footprint:
			return {"allowed": false, "dispersed": true, "reason": "gas_dispersed"}
	return {"allowed": true, "dispersed": false, "reason": ""}


## Evaluate line of sight across a barrier boundary.
static func evaluate_line_of_sight(barrier: Dictionary, from_coord: Vector2i, to_coord: Vector2i) -> Dictionary:
	if not bool(barrier.get("active", false)):
		return {"clear": true, "reason": ""}
	var policy: Dictionary = barrier.get("policy", {})
	if not bool(policy.get("blocks_line_of_sight_across", false)):
		return {"clear": true, "reason": ""}
	var crossing := crosses_boundary(barrier, from_coord, to_coord)
	if bool(crossing.get("crosses", false)):
		return {"clear": false, "reason": "line_of_sight_blocked"}
	return {"clear": true, "reason": ""}

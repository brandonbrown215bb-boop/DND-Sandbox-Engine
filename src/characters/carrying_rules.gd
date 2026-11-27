class_name CarryingRules
extends RefCounted

const CARRY_PER_STRENGTH := [7.5, 15.0, 15.0, 30.0, 60.0, 120.0]


static func limits(actor) -> Dictionary:
	var rank := PhysicalFactsRules.VALID_SIZES.find(PhysicalFactsRules.get_size(actor))
	var strength: Variant = null
	var offset := 0
	if actor is Character:
		strength = actor.ability_scores.get_score("STR")
		if DruidRules.is_shaped(actor):
			offset = int(DruidRules.current_form(actor).get("carrying_size_offset", 0))
		elif not ActorProjectionRules.is_projected(actor):
			offset = int(DataLoader.get_race(actor.race_id).get("carrying_size_offset", 0))
	elif actor is Dictionary:
		strength = actor.get("ability_scores", {}).get("STR")
		var definition := DataLoader.get_monster(str(actor.get("monster_id", actor.get("id", "")))) if not actor.has("carrying_size_offset") else {}
		offset = int(actor.get("carrying_size_offset", definition.get("carrying_size_offset", 0)))
	if rank < 0 or not ResourcePoolRules._integer(strength, 1, 30): return {}
	var carry: float = CARRY_PER_STRENGTH[clampi(rank + offset, 0, CARRY_PER_STRENGTH.size() - 1)] * float(strength)
	return {"carry_lb": carry, "handle_lb": carry * 2.0}


static func inventory_load(actor: Character) -> Dictionary:
	var load := _empty_load()
	var inventory := actor.inventory
	inventory.copies.sync(inventory)
	var merged: Array = []
	if DruidRules.is_shaped(actor) and actor.wild_shape_state.get("equipment_mode", "merged") == "merged":
		if not actor.wild_shape_state.has("merged_copies"): return load
		merged.append_array(actor.wild_shape_state.get("merged_copies", []))
	var projection := ActorProjectionRules.active(actor)
	merged.append_array(projection.get("record", {}).get("projection", {}).get("equipment", {}).get("merged", []))
	var seen := {}
	for id in inventory.copies.records:
		if id not in merged: _count_copy(inventory.copies.records[id], load, seen)
	return load


static func _empty_load() -> Dictionary:
	return {"known_lb": 0.0, "unknown": 0}


static func _count_mass(value: Variant, load: Dictionary) -> void:
	if value == null: load.unknown += 1
	else: load.known_lb += float(value)


static func _count_copy(copy: Dictionary, load: Dictionary, seen: Dictionary, mass: Variant = null) -> void:
	var id := str(copy.get("instance_id", ""))
	if id.is_empty() or seen.has(id):
		load.unknown += 1
		return
	seen[id] = true
	var state: Dictionary = copy.get("state", {})
	var physical: Dictionary = state.get("physical", {})
	if mass == null and not QuantityRules.has_measured(copy) and physical.has("weight_lb") and "weight_lb" not in RoomMeasurements.legacy_invented(physical, str(copy.get("definition_id", ""))):
		mass = physical.weight_lb
	if mass == null: mass = PhysicalFactsRules.get_mass_lb(copy)
	_count_mass(PhysicalFactsRules._known_measure(mass), load)
	for compartment in state.get("contents", {}).values():
		for child in compartment: _count_copy(child, load, seen)
	for part in state.get("attached", {}).values(): _count_copy(part, load, seen)


static func object_load(object: Dictionary) -> Dictionary:
	var load := _empty_load()
	var mass: Variant = PhysicalFactsRules.get_mass_lb(object)
	var contents: Array = object.get("contents", [])
	if object.get("kind", "") == "loose" and contents.size() == 1:
		if QuantityRules.has_measured(contents[0]) or "weight_lb" in RoomMeasurements.legacy_invented(object, str(contents[0].get("definition_id", ""))): mass = null
		_count_copy(contents[0], load, {}, mass)
	else:
		_count_mass(mass, load)
		var seen := {}
		for copy in contents: _count_copy(copy, load, seen)
	if object.has("food_servings"): _count_mass(PhysicalFactsRules._known_measure(object.food_servings), load)
	if float(object.get("water_gallons", 0)) > 0: load.unknown += 1
	return load


static func over_capacity(actor: Character) -> bool:
	var capacity := limits(actor)
	return not capacity.is_empty() and float(inventory_load(actor).known_lb) > float(capacity.carry_lb) + 0.00001


static func carry_error(actor: Character, copy: Dictionary) -> String:
	var capacity := limits(actor)
	if capacity.is_empty(): return "That character's carrying capacity is unknown."
	var load := inventory_load(actor)
	_count_copy(copy, load, {})
	if float(load.known_lb) > float(capacity.carry_lb) + 0.00001:
		return "That would exceed your %s lb. carrying capacity." % str(capacity.carry_lb)
	return ""


static func lift_multiplier(actor: Character, copy_id: String) -> int:
	if copy_id.is_empty(): return 1
	if DruidRules.is_shaped(actor) or ActorProjectionRules.merged(actor, copy_id): return 0
	var copy := actor.inventory.get_instance(copy_id)
	if copy.is_empty(): return 0
	return int(DataLoader.get_item(str(copy.definition_id)).get("lift_multiplier", 0))


static func handling(actor: Character, object: Dictionary, operation: String, tool_id := "") -> Dictionary:
	if operation not in ["push", "drag", "lift"]: return {"error": "Choose Push, Drag, or Lift."}
	if int(object.get("hp", 1)) <= 0 or bool(object.get("copy_destroyed", false)): return {"error": "That load is destroyed."}
	var capacity := limits(actor)
	if capacity.is_empty(): return {"error": "That character's handling capacity is unknown."}
	var target_load := object_load(object)
	if target_load.unknown > 0: return {"error": "This load has unknown weight."}
	var multiplier := lift_multiplier(actor, tool_id)
	if not tool_id.is_empty() and (operation != "lift" or multiplier < 2): return {"error": "Choose a carried hoisting tool for Lift."}
	var weight: float = target_load.known_lb
	var handling_limit: float = capacity.handle_lb * multiplier
	if weight > handling_limit + 0.00001:
		return {"error": "That exceeds your %s lb. handling limit." % str(handling_limit)}
	var speed_feet := actor.get_speed() * 5
	return {"error": "", "speed_feet": mini(5, speed_feet) if weight > float(capacity.carry_lb) + 0.00001 else speed_feet}

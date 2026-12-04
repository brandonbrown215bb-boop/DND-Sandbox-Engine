extends RefCounted
class_name PositionedTrapRules


static func object_error(object: Dictionary) -> String:
	if object.get("kind") != "trap":
		return "Trap state needs a trap object." if object.has("trap") or object.has("trap_state") else ""
	var trap: Variant = object.get("trap")
	if not trap is Dictionary or not object.has("discovery") or not object.get("contents", []).is_empty():
		return "A positioned trap needs discovery and consequence rules and cannot hold loot."
	if trap.keys().any(func(key): return key not in ["trigger", "damage", "damage_type", "disarm_dc", "reset"]):
		return "Unsupported positioned trap rule."
	if trap.get("trigger") != "ground_entry" or trap.get("reset") not in ["never", "revisit"]:
		return "Choose ground entry and an explicit trap reset policy."
	if not ResourcePoolRules._integer(trap.get("disarm_dc"), 1, 30) or not ResourcePoolRules._integer(trap.get("damage"), 1, 100):
		return "Positioned traps need a disarm DC and damage."
	if trap.get("damage_type") not in ["bludgeoning", "piercing", "slashing"]:
		return "Choose a physical damage type."
	if object.get("trap_state", "armed") not in ["armed", "fired", "disarmed"]:
		return "Invalid positioned trap state."
	return ""


static func enter(room: Dictionary, actor: Character, position: Vector2i, altitude: int) -> Array[Dictionary]:
	var outcomes: Array[Dictionary] = []
	if altitude != LocalRoomRules.elevation_feet(room, position): return outcomes
	for object in room.get("objects", []):
		if object.get("kind") != "trap" or object.get("trap_state", "armed") != "armed" or bool(object.get("removed", false)) or int(object.get("hp", 1)) <= 0: continue
		if LocalRoomRules.coord(object.position) != position or PhysicalFactsRules.get_plane(object, room) != PhysicalFactsRules.get_plane(actor, room): continue
		if not object_error(object).is_empty(): continue
		object["trap_state"] = "fired"
		var trap: Dictionary = object.trap
		var damage := CombatAction.resolve_damage(actor, int(trap.damage), str(trap.damage_type))
		outcomes.append({"message": "%s triggers %s and takes %d %s damage." % [actor.character_name, object.name, int(damage.resolved), trap.damage_type]})
		if actor.current_hp <= 0: break
	return outcomes


static func disarm(object: Dictionary, actor: Character, instance_id: String, context: Dictionary) -> Dictionary:
	var error := object_error(object)
	if not error.is_empty(): return LocalRoomRules.failure(error)
	if object.get("kind") != "trap" or object.get("trap_state") == "disarmed" or int(object.get("hp", 1)) <= 0: return LocalRoomRules.failure("Choose a discovered trap that can be disarmed.")
	var options := ToolRules.operation_options(actor, "disarm_trap")
	if not instance_id.is_empty(): options = options.filter(func(option): return option.instance_id == instance_id)
	if options.is_empty(): return LocalRoomRules.failure("You need a usable copy of Thieves' Tools to disarm the trap.")
	var chosen: Dictionary = options[0]
	error = ToolRules.attempt_error(actor, str(chosen.instance_id), str(chosen.task_id))
	if not error.is_empty(): return LocalRoomRules.failure(error)
	var check := ToolRules.roll(actor, str(chosen.instance_id), str(chosen.task_id), int(object.trap.disarm_dc), context)
	if bool(check.success): object["trap_state"] = "disarmed"
	return {"success": bool(check.success), "seconds": ToolRules.UTILIZE_SECONDS, "check": check,
		"message": "Disarm %s: %d vs DC %d. %s" % [object.name, int(check.total), int(check.dc), "Disarmed." if check.success else "The mechanism is unchanged."]}


static func revisit(room: Dictionary) -> void:
	for object in room.get("objects", []):
		if object.get("kind") == "trap" and object.get("trap_state") == "fired" and object.get("trap", {}).get("reset") == "revisit":
			object["trap_state"] = "armed"

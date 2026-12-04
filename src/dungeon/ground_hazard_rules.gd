class_name GroundHazardRules
extends RefCounted

const PERMANENT := 2147483647

static func policy(record: Dictionary) -> Dictionary:
	return DataLoader.get_item(str(record.get("definition_id", ""))).get("ground_hazard", {})


static func reach_error(room: Dictionary, actor: Character, origin: Vector2i, altitude: int, center: Vector2i, reach: int) -> String:
	if room.is_empty() or actor == null or not actor.is_alive or CombatAction.is_incapacitated(actor) or CombatAction.has_marker(actor, "gaseous_movement"):
		return "You cannot handle a ground hazard here."
	if PhysicalFactsRules.get_plane(actor, room) != PhysicalFactsRules.get_plane(room) or not ContainmentRules.relation(room, "character", actor.character_id).is_empty():
		return "You cannot reach this ground."
	if HexUtils.get_distance(origin, center) > reach or abs(altitude - LocalRoomRules.elevation_feet(room, center)) > 5:
		return "Get within %d feet of the patch." % (reach * 5)
	if not HexUtils.has_line_of_sight(origin, center, func(cell): return LocalRoomRules.blocks_sight(room, cell)):
		return "An obstacle blocks access to that ground."
	return ""


static func deploy(room: Dictionary, actor: Character, instance_id: String, origin: Vector2i, altitude: int, center: Vector2i) -> Dictionary:
	var record := actor.inventory.get_instance(instance_id)
	var config := policy(record)
	if config.is_empty() or not actor.inventory.backpack_instances().any(func(copy): return copy.instance_id == instance_id):
		return LocalRoomRules.failure("Choose a usable copy from your backpack.")
	if config.has("burn_seconds") and QuantityRules.has_measured(record) and QuantityRules.amount(record) < float(QuantityRules.policy(str(record.definition_id)).capacity):
		return LocalRoomRules.failure("Pouring a patch needs a full flask.")
	var error := reach_error(room, actor, origin, altitude, center, int(config.reach))
	if not error.is_empty(): return LocalRoomRules.failure(error)
	var footprint: Array = []
	var height := LocalRoomRules.elevation_feet(room, center)
	for x in range(int(config.width)):
		for y in range(int(config.width)):
			var cell := center + Vector2i(x, y)
			if not LocalRoomRules.passable(room, cell) or LocalRoomRules.surface_at(room, cell) != "ground" or LocalRoomRules.elevation_feet(room, cell) != height:
				return LocalRoomRules.failure("The whole patch needs clear, level ground.")
			footprint.append([cell.x, cell.y])
	if room.get("areas", []).size() >= 500: return LocalRoomRules.failure("There is no room for another patch.")
	var details := {"ground_hazard": true, "hazard_kind": "trigger_damage", "footprint": footprint,
		"plane": PhysicalFactsRules.get_plane(room), "ground_height": height,
		"trigger_policies": [{"id": "ground", "events": config.events, "boundary": "turn", "limit": 1}]}
	if config.has("recover_seconds"): details["recoverable_item"] = record
	else: details["unlit"] = true
	var result := LocalRoomAreas.add(room, str(record.definition_id), actor.character_id, center, 0, PERMANENT - int(GameManager.campaign_elapsed_seconds), 1, details)
	if not result.get("success", false): return result
	var removed := actor.inventory.take_instance(instance_id)
	assert(not removed.is_empty())
	return {"success": true, "seconds": 6, "message": "%s deployed." % DataLoader.get_item(str(record.definition_id)).name}


static func can_ignite(actor: Character) -> bool:
	return actor.inventory.owned_instances().any(func(copy): return LightSourceRules.is_lit(copy) or bool(DataLoader.get_item(str(copy.definition_id)).get("ground_ignition_tool", false)))


static func patch_action(room: Dictionary, actor: Character, origin: Vector2i, altitude: int, cell: Vector2i, action: String, room_time: bool = true) -> Dictionary:
	var error := reach_error(room, actor, origin, altitude, cell, 1)
	if not error.is_empty(): return LocalRoomRules.failure(error)
	for area in room.get("areas", []):
		if not area.get("ground_hazard", false) or not LocalRoomAreas.contains(area, cell): continue
		var config: Dictionary = DataLoader.get_item(str(area.spell_id)).get("ground_hazard", {})
		if action == "recover" and area.has("recoverable_item"):
			if not actor.inventory.receive_instance(area.recoverable_item): return LocalRoomRules.failure("That exact item cannot go into your backpack.")
			LocalRoomAreas.remove(room, str(area.id))
			return {"success": true, "seconds": int(config.recover_seconds), "message": "Recovered %s." % DataLoader.get_item(str(area.spell_id)).name}
		if action == "ignite" and area.get("unlit", false):
			if not can_ignite(actor): return LocalRoomRules.failure("You need a Tinderbox or a lit source.")
			area.erase("unlit")
			SpatialTriggerRules.mark_created(area)
			area.created_room_event_serial = int(room.get("area_event_serial", 0))
			# Room actions spend their six seconds before the flame is live.
			# Combat keeps the extra round boundary as a fallback if the igniter leaves initiative.
			var expires := int(GameManager.campaign_elapsed_seconds) + int(config.burn_seconds)
			area.expires_at_seconds = expires + 6
			return {"success": true, "seconds": 6, "message": "The oil catches fire.", "area_id": area.id, "room_deadline": expires + 6 if room_time else expires, "burn_rounds": ceili(float(config.burn_seconds) / 6.0)}
	return LocalRoomRules.failure("There is no suitable patch there.")


static func eligible(area: Dictionary, altitude: int, slow: bool) -> bool:
	if not area.get("ground_hazard", false): return true
	if area.get("unlit", false) or altitude != int(area.ground_height): return false
	var config: Dictionary = DataLoader.get_item(str(area.spell_id)).get("ground_hazard", {})
	return not bool(config.get("slow_crossing", false)) or not slow


static func resolve(area: Dictionary, target) -> Dictionary:
	var config: Dictionary = DataLoader.get_item(str(area.spell_id)).get("ground_hazard", {})
	var outcome := {"spell_id": str(area.spell_id), "hazard_kind": "trigger_damage", "source_id": str(area.id), "trigger_event": area.trigger_event,
		"damage": 0, "resolved": 0, "damage_type": str(config.get("damage_type", ""))}
	if config.has("save_dc"):
		var dc := int(config.save_dc)
		var saved: bool = target.saving_throw_test_to_dc("DEX", dc).success if target is Character else (not CombatAction.save_auto_fails(target, "DEX") and BarbarianRules.roll_monster_save(target, "DEX") >= dc)
		outcome["saved"] = saved
		outcome["save_dc"] = dc
		if saved: return outcome
		var condition := str(config.condition)
		outcome["condition"] = condition
		if condition == "speed_zero":
			CombatAction.apply_condition(target, condition, 99, "ground_hazard:" + str(area.id))
		else: CombatAction.apply_condition(target, condition, 99)
	if int(config.get("damage", 0)) > 0:
		var damage := CombatAction.resolve_damage(target, int(config.damage), str(config.damage_type), {"damage_source_instance_id": str(area.id), "damage_source_actor_id": str(area.caster_id)})
		outcome.damage = int(damage.get("hp_loss", 0))
		outcome.resolved = int(damage.get("resolved", 0))
	return outcome


static func start_turn(target) -> void:
	var sources: Dictionary = target.condition_sources if target is Character else target.get("condition_sources", {})
	for source in sources.get("speed_zero", {}).keys():
		if str(source).begins_with("ground_hazard:"):
			CombatAction.remove_condition_source(target, str(source), ["speed_zero"])


static func area_error(room: Dictionary, area: Dictionary) -> String:
	var config: Dictionary = DataLoader.get_item(str(area.get("spell_id", ""))).get("ground_hazard", {})
	if area.get("ground_hazard") != true or area.get("hazard_kind") != "trigger_damage" or not DungeonPersistence.coordinate(area.get("center")) or config.is_empty() or not SourceEndAftermathRules._int(area.get("ground_height"), -10000, 10000) or area.get("plane") != PhysicalFactsRules.get_plane(room):
		return "Invalid ground hazard source."
	var footprint: Variant = area.get("footprint")
	if not footprint is Array or footprint.size() != int(config.width) ** 2: return "Invalid ground hazard footprint."
	var origin := LocalRoomRules.coord(area.center)
	var index := 0
	for x in range(int(config.width)):
		for y in range(int(config.width)):
			var cell := origin + Vector2i(x, y)
			if not room.cells.any(func(raw): return LocalRoomRules.coord(raw) == cell) or LocalRoomRules.surface_at(room, cell) != "ground" or LocalRoomRules.elevation_feet(room, cell) != int(area.ground_height):
				return "Ground hazard footprint is outside its level ground."
			if not DungeonPersistence.coordinate(footprint[index]) or LocalRoomRules.coord(footprint[index]) != cell:
				return "Invalid ground hazard footprint."
			index += 1
	var triggers: Array = area.get("trigger_policies", [])
	if triggers.size() != 1 or triggers[0].id != "ground" or triggers[0].events != config.events or triggers[0].boundary != "turn" or int(triggers[0].limit) != 1:
		return "Invalid ground hazard footprint or trigger."
	if config.has("recover_seconds"):
		var record: Variant = area.get("recoverable_item")
		if not record is Dictionary or record.get("definition_id") != area.spell_id or not record.get("instance_id") is String or str(record.instance_id).is_empty() or not record.get("state") is Dictionary or not InventoryCopies.world_records_error({record.instance_id: record}).is_empty() or area.has("unlit") or int(area.expires_at_seconds) != PERMANENT:
			return "Invalid recoverable hazard stock."
	elif area.has("recoverable_item") or (area.has("unlit") != (int(area.expires_at_seconds) == PERMANENT)) or (area.has("unlit") and area.unlit != true):
		return "Invalid ground oil state."
	return ""


static func save_message(target, outcome: Dictionary) -> String:
	var name: String = target.character_name if target is Character else str(target.get("name", "The creature"))
	var item := str(DataLoader.get_item(str(outcome.spell_id)).name)
	var result := "succeeds" if outcome.saved else ("falls Prone" if outcome.condition == "prone" else "has Speed 0 until their next turn")
	return "%s crosses %s and %s (DEX DC %d)." % [name, item, result, outcome.save_dc]


## Called after an authorized item delivery has failed its target save.
static func coat(target, item: Dictionary) -> bool:
	var config: Dictionary = item.get("fire_coating", {})
	if config.is_empty(): return false
	var storage: Dictionary = target.feature_uses if target is Character else target.get("world_object", target)
	storage["fire_coating"] = {"amount": int(config.damage), "expires": int(GameManager.campaign_elapsed_seconds) + int(config.seconds)}
	return true


static func take_fire_coating(target, damage_type: String, settled_damage: int) -> int:
	if damage_type != "fire" or settled_damage <= 0: return 0
	var storage: Dictionary = target.feature_uses if target is Character else target.get("world_object", target)
	var coating: Dictionary = storage.get("fire_coating", {})
	storage.erase("fire_coating")
	return int(coating.get("amount", 0)) if int(coating.get("expires", 0)) > GameManager.campaign_elapsed_seconds else 0


static func definition_error(item: Dictionary) -> String:
	if item.has("ground_ignition_tool") and item.ground_ignition_tool != true:
		return "Ground ignition tools require a true marker."
	if item.has("fire_coating"):
		var coating: Variant = item.fire_coating
		if not coating is Dictionary or coating.size() != 2 or not QuantityRules._whole(coating.get("seconds"), 1, 86400) or not QuantityRules._whole(coating.get("damage"), 1, 100):
			return "Fire coating requires a duration and damage."
	if not item.has("ground_hazard"): return ""
	var config: Variant = item.ground_hazard
	if not config is Dictionary or not QuantityRules._whole(config.get("width"), 1, 2) or not QuantityRules._whole(config.get("reach"), 1, 2):
		return "Ground hazards need a one- or two-cell width and reach."
	if config.has("recover_seconds"):
		if config.get("events") != ["entry"] or not QuantityRules._whole(config.get("recover_seconds"), 1, 3600) or not QuantityRules._whole(config.get("save_dc"), 1, 30) or config.get("condition") not in ["prone", "speed_zero"] or not config.get("slow_crossing", false) is bool or config.has("burn_seconds"):
			return "Recoverable ground hazards need an entry save, a consequence, and a recovery time."
	elif config.get("events") != ["entry", "end_turn"] or not QuantityRules._whole(config.get("burn_seconds"), 1, 3600) or config.has("save_dc") or config.has("condition") or config.get("damage_type") != "fire" or not config.has("damage"):
		return "Burning ground hazards need Fire damage, entry and end-turn events, and a burn time."
	if config.has("damage") and (not QuantityRules._whole(config.damage, 1, 100) or config.get("damage_type") not in CreatedActorRules.DAMAGE_TYPES):
		return "Ground hazard damage needs a positive typed amount."
	return ""


static func tint(room: Dictionary, cell: Vector2i) -> Color:
	var tint_color := Color.TRANSPARENT
	for area in room.get("areas", []):
		if not area.get("ground_hazard", false) or int(area.expires_at_seconds) <= GameManager.campaign_elapsed_seconds or not LocalRoomAreas.contains(area, cell): continue
		var config: Dictionary = DataLoader.get_item(str(area.spell_id)).get("ground_hazard", {})
		if config.has("burn_seconds") and not area.get("unlit", false): return Color(0.97, 0.38, 0.12, 0.58)
		tint_color = Color(0.91, 0.71, 0.32, 0.28)
	return tint_color

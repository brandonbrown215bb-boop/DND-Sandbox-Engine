## Fixed sensors use the room's timed cast and the caster's concentration record.
class_name RoomRemoteSensor
extends RefCounted


static func content_error(spell: Dictionary) -> String:
	var policy: Dictionary = spell.room_effect
	var modes: Variant = policy.get("focus_by_sense")
	if not modes is Dictionary or modes.size() != 2 or not modes.has("see") or not modes.has("hear"):
		return "A remote sensor needs a focus for each of sight and hearing."
	if modes.see == modes.hear or modes.values().any(func(id): return not id is String or id not in spell.get("material_component_item_ids", [])):
		return "Each initial sense needs a different listed Material focus."
	if policy.get("switch_cost") != "bonus_action" or policy.get("placement") != "familiar_or_obvious" or not policy.get("same_plane") is bool:
		return "Unsupported remote sensor controls."
	if not bool(spell.get("concentration", false)) or SpellEffects.parse_duration_seconds(spell) <= 0 or ClassProgression._spell_casting_time_seconds(spell) <= 6:
		return "A remote sensor needs timed casting and Concentration with a duration."
	return ""


static func room_key(room: Dictionary) -> String:
	if room.is_empty() or str(room.get("id", "")).is_empty(): return ""
	var dungeon := GameManager.active_dungeon_state
	return JSON.stringify([str(dungeon.get("dungeon_id", "")), str(room.id)])


static func sense_spell(spell: Dictionary, focus: String) -> Dictionary:
	var chosen := spell.duplicate(true)
	chosen["_remote_sensor_focus"] = focus
	return chosen


static func position_error(room: Dictionary, caster: Character, spell: Dictionary, point: Vector2i, grid: HexGrid, at_start := true) -> String:
	var at := WorkRules.location(caster.character_id)
	if at.is_empty() or not grid.has_tile(point) or not LocalRoomRules.passable(room, point):
		return "Choose open space represented in this room."
	if bool(spell.room_effect.same_plane) and BorrowedSenses.plane(caster, grid) != PhysicalFactsRules.get_plane(room):
		return "The sensor must be on your plane."
	var origin := LocalRoomRules.coord(at.position)
	var range_hexes := CombatAction.spell_range_in_hexes(spell, caster.level)
	if not Targeting.is_in_range(origin, point, range_hexes) or absi(LocalRoomRules.altitude_feet(room, caster.character_id) - LocalRoomRules.elevation_feet(room, point)) > range_hexes * 5:
		return "That space is beyond the sensor's placement range."
	if not at_start or CombatPerception._can_see(caster, null, origin, point, grid): return ""
	for neighbor in HexUtils.get_neighbors(point):
		var door := LocalRoomRules.object_at(room, neighbor)
		if door.get("kind") == "door" and not bool(door.get("open", false)) and neighbor in Targeting.line_cells(origin, point) and CombatPerception._can_see(caster, null, origin, neighbor, grid):
			return ""
		if not Targeting.has_line_of_sight(origin, point, grid) and LocalRoomRules.passable(room, neighbor) and CombatPerception._can_see(caster, null, origin, neighbor, grid):
			return ""
	return "Choose a visible space, or an obvious space just beyond a door or corner."


static func start(room: Dictionary, caster: Character, payment: Dictionary, sense: String, point: Vector2i, grid: HexGrid) -> Dictionary:
	var spell := DataLoader.get_spell(str(payment.get("id", "")))
	if LocalRoomSpellEffects.target_kind(spell) != "remote_sensor" or not content_error(spell).is_empty():
		return LocalRoomRules.failure("That casting source cannot create a sensor.")
	var focus := str(spell.room_effect.focus_by_sense.get(sense, ""))
	if focus.is_empty(): return LocalRoomRules.failure("Choose sight or hearing.")
	var chosen := sense_spell(payment, focus)
	if caster.inventory.required_spell_component_instance(chosen).is_empty():
		return LocalRoomRules.failure("That sense needs its matching Material focus.")
	var error := position_error(room, caster, chosen, point, grid)
	if not error.is_empty(): return LocalRoomRules.failure(error)
	return RoomTimedCast.start(room, caster, chosen, [point], grid,
		func(_targets: Array, slot: int): return _finish(room, caster, chosen, point, sense, slot),
		func(): return "")


static func _finish(room: Dictionary, caster: Character, spell: Dictionary, point: Vector2i, sense: String, slot: int) -> Dictionary:
	spell["_selected_spell_slot_level"] = slot
	var record := SpellEffects.begin_cast(caster, spell)
	var source := str(record.source_id)
	record["recipient_id"] = SpellEffects.caster_id(caster)
	record["remote_sensor"] = {"room_key": room_key(room), "position": [point.x, point.y],
		"plane": PhysicalFactsRules.get_plane(room), "sense": sense}
	caster.spell_effects[source] = record
	caster.concentrating_on = {"spell_id": spell.id, "effect_source": source, "targets": []}
	return {"success": true, "message": "%s can %s through the sensor." % [caster.character_name, sense]}


static func saved_error(dto: Dictionary, record: Dictionary) -> String:
	var spell := DataLoader.get_spell(str(record.get("spell_id", "")))
	var sensor: Variant = record.get("remote_sensor")
	var owner := str(dto.get("character_id", ""))
	if LocalRoomSpellEffects.target_kind(spell) != "remote_sensor" or not content_error(spell).is_empty() or not sensor is Dictionary:
		return "unknown remote sensor"
	if owner.is_empty() or record.get("caster_id") != owner or record.get("recipient_id") != owner or not bool(record.get("concentration", false)) or not record.get("conditions", []).is_empty():
		return "invalid remote sensor owner"
	if not sensor.get("room_key") is String or not sensor.get("plane") is String or str(sensor.plane).is_empty():
		return "invalid remote sensor location"
	var room: Variant = JSON.parse_string(sensor.room_key)
	if not room is Array or room.size() != 2 or room.any(func(id): return not id is String or id.is_empty()):
		return "invalid remote sensor room"
	var concentration: Dictionary = dto.get("spell_concentration", {})
	if concentration.get("spell_id") != spell.id or concentration.get("effect_source") != record.get("source_id") or int(record.remaining_seconds) > SpellEffects.parse_duration_seconds(spell):
		return "invalid remote sensor concentration"
	var point: Variant = sensor.get("position")
	if not point is Array or point.size() != 2 or point.any(func(value): return not ResourcePoolRules._integer(value, -10000, 10000)):
		return "invalid remote sensor position"
	if not spell.room_effect.focus_by_sense.has(sensor.get("sense")):
		return "invalid remote sensor sense"
	return ""

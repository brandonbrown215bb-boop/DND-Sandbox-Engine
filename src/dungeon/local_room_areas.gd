## Saved room-owned area markers with campaign-clock expiry and entry caps.
class_name LocalRoomAreas
extends RefCounted

static func add_aftermath_area(state: Dictionary, id: String, child: Dictionary, event: Dictionary) -> Dictionary:
	for area in state.get("areas", []):
		if area.get("id") == id: return {"success": true, "successor_id": id}
	if state.get("areas", []).size() >= 500: return {"success": false, "reason": "area_capacity"}
	var details := {"id": id, "hazard_kind": str(child.kind), "trigger_scope": str(child.trigger_scope), "amount": int(child.amount), "damage_type": str(child.damage_type), "plane": str(event.final_location.plane), "parent_source_id": str(event.source_id)}
	if child.has("trigger_policies"):
		details["trigger_policies"] = child.trigger_policies.duplicate(true)
		details["created_center"] = event.final_location.position.duplicate()
	var result := add(state, str(event.definition_id), str(event.caster_id), LocalRoomRules.coord(event.final_location.position), int(child.radius_hexes), int(child.duration_seconds), int(child.trigger_limit), details)
	if result.get("success", false): return {"success": true, "successor_id": id}
	return result

static func resolve_aftermath_entry(area: Dictionary, target) -> Dictionary:
	if area.get("hazard_kind", "") not in ["entry_damage", "trigger_damage"] or str(area.get("plane", "")) != PhysicalFactsRules.get_plane(target, {"plane": str(area.get("plane", ""))}): return {}
	if area.has("trigger_policies") and not SpatialTriggerRules.settle(area): return {}
	if (target is Character and not target.is_alive) or (target is Dictionary and not target.get("is_alive", true)): return {}
	if area.get("ground_hazard", false): return GroundHazardRules.resolve(area, target)
	var damage := CombatAction.resolve_damage(target, int(area.amount), str(area.damage_type), {"damage_source_instance_id": str(area.id), "damage_source_actor_id": str(area.caster_id)})
	return {"spell_id": str(area.get("definition_id", area.spell_id)), "hazard_kind": str(area.hazard_kind), "source_id": str(area.id), "trigger_event": area.get("trigger_event", "entry"), "damage": int(damage.get("hp_loss", 0)), "resolved": int(damage.get("resolved", 0)), "damage_type": str(area.damage_type)}

static func add(state: Dictionary, spell_id: String, caster_id: String, center: Vector2i, radius_hexes: int, duration_seconds: int, trigger_limit: int = 1, details: Dictionary = {}) -> Dictionary:
	if details.has("trigger_policies"):
		var error := SpatialTriggerRules.policies_error(details.trigger_policies)
		if not error.is_empty(): return {"success": false, "message": error}
	if spell_id.is_empty() or caster_id.is_empty() or radius_hexes < 0 or radius_hexes > 20 or duration_seconds <= 0 or trigger_limit <= 0:
		return {"success": false, "message": "Area details are invalid."}
	var inside := false
	for cell in state.get("cells", []):
		if LocalRoomRules.coord(cell) == center: inside = true; break
	if not inside:
		return {"success": false, "message": "Area center is outside this room."}
	var serial := int(state.get("area_serial", 0)) + 1
	state["area_serial"] = serial
	var area := {
		"id": "%s:%d" % [spell_id, serial],
		"spell_id": spell_id,
		"caster_id": caster_id,
		"center": [center.x, center.y],
		"radius_hexes": radius_hexes,
		"expires_at_seconds": int(GameManager.campaign_elapsed_seconds) + duration_seconds,
		"trigger_limit": trigger_limit,
		"triggered_by": {},
	}
	for key in details:
		area[key] = details[key]
	if area.has("trigger_policies"):
		SpatialTriggerRules.mark_created(area)
		area["created_room_event_serial"] = int(state.get("area_event_serial", 0))
		area["created_room_event_prefix"] = "room:%s:move:" % state.get("id", "")
	var areas: Array = state.get("areas", [])
	areas.append(area)
	state["areas"] = areas
	return {"success": true, "area": area}


static func expire(state: Dictionary, now_seconds: int) -> int:
	var areas: Array = state.get("areas", [])
	var before := areas.size()
	for area in areas:
		if area is Dictionary and int(area.get("expires_at_seconds", 0)) <= now_seconds:
			area["_trigger_ended"] = true
			_remove_area_condition_sources(area)
	areas = areas.filter(func(area): return int(area.get("expires_at_seconds", 0)) > now_seconds)
	state["areas"] = areas
	var expired_stored := 0
	for record in state.get("stored_casts", []):
		if not record is Dictionary or str(record.get("state", "")) != "active":
			continue
		var exp := int(record.get("expires_at_seconds", -1))
		if exp > 0 and exp <= now_seconds:
			record["state"] = "expired"
			expired_stored += 1
	return (before - areas.size()) + expired_stored


static func contains(area: Dictionary, position: Vector2i, on_entry: bool = false) -> bool:
	if not on_entry and str(area.get("spell_id", "")) == "wall_of_fire" and area.has("dangerous_footprint"):
		for cell in area.get("dangerous_footprint", []):
			if LocalRoomRules.coord(cell) == position: return true
		return false
	if area.has("footprint"):
		for cell in area.get("footprint", []):
			if LocalRoomRules.coord(cell) == position: return true
		return false
	return HexUtils.get_distance(LocalRoomRules.coord(area.get("center", [0, 0])), position) <= int(area.get("radius_hexes", 0))


static func remove_concentration(state: Dictionary, caster_id: String, spell_id: String, source_id: String) -> int:
	if state.is_empty() or caster_id.is_empty() or spell_id.is_empty() or source_id.is_empty():
		return 0
	var areas: Array = state.get("areas", [])
	var before := areas.size()
	for area in areas:
		if area is Dictionary and str(area.get("spell_id", "")) == spell_id and str(area.get("caster_id", "")) == caster_id and str(area.get("concentration_source_id", "")) == source_id:
			area["_trigger_ended"] = true
			_remove_area_condition_sources(area)
	areas = areas.filter(func(area):
		return not (area is Dictionary
			and str(area.get("spell_id", "")) == spell_id
			and str(area.get("caster_id", "")) == caster_id
			and str(area.get("concentration_source_id", "")) == source_id)
	)
	state["areas"] = areas
	return before - areas.size()


static func _remove_area_condition_sources(area: Dictionary) -> void:
	if str(area.get("spell_id", "")) not in ["black_tentacles", "entangle", "moonbeam"]:
		return
	var source_id := str(area.get("concentration_source_id", ""))
	if source_id.is_empty():
		return
	for character in PartyManager.characters.values():
		if character is Character:
			CombatAction.remove_condition_source(character, source_id, ["restrained"])
			CombatAction.remove_condition_source(character, "%s:shape_lock" % source_id, ["moonbeam_shape_lock"])


static func leave(state: Dictionary, character: Character, from: Vector2i, to: Vector2i) -> void:
	if character == null or from == to:
		return
	for area in state.get("areas", []):
		if not area is Dictionary or str(area.get("spell_id", "")) != "moonbeam":
			continue
		if not contains(area, from) or contains(area, to):
			continue
		var source_id := str(area.get("concentration_source_id", ""))
		if not source_id.is_empty():
			CombatAction.remove_condition_source(character, "%s:shape_lock" % source_id, ["moonbeam_shape_lock"])


static func enter(state: Dictionary, character_id: String, from: Vector2i, to: Vector2i, now_seconds: int, plane: String = "", event_id: String = "", clocks: Dictionary = {}, movement_kind: String = "movement", trigger_actor_id: String = "", altitude: int = 0, slow: bool = false) -> Array[Dictionary]:
	expire(state, now_seconds)
	var entered: Array[Dictionary] = []
	if character_id.is_empty() or from == to: return entered
	for area in state.get("areas", []):
		if not area is Dictionary: continue
		if area.has("hazard_kind") and str(area.get("plane", "")) != (plane if not plane.is_empty() else PhysicalFactsRules.get_plane(state)): continue
		if is_alarm(area) and str(area.get("plane", PhysicalFactsRules.get_plane(state))) != (plane if not plane.is_empty() else PhysicalFactsRules.get_plane(state)): continue
		if character_id in area.get("ignored_character_ids", []): continue
		if area.has("trigger_policies"):
			if not GroundHazardRules.eligible(area, altitude, slow): continue
			var events := SpatialTriggerRules.movement_events(contains(area, from, true), contains(area, to, true))
			if movement_kind == "teleport": events = ["entry"] if not contains(area, from, true) and contains(area, to, true) else []
			entered.append_array(SpatialTriggerRules.claim(area, trigger_actor_id if not trigger_actor_id.is_empty() else character_id, events, event_id, clocks if not clocks.is_empty() else turn_clocks(state)))
			continue
		if contains(area, from, true) or not contains(area, to, true): continue
		if str(area.get("spell_id", "")) in ["black_tentacles", "grease", "cloud_of_daggers", "sleet_storm", "moonbeam", "wall_of_fire"]:
			var checked_turns: Dictionary = area.get("check_turn_by_character", {})
			var turn_index := int(floor(float(now_seconds) / 6.0))
			if int(checked_turns.get(character_id, -1)) == turn_index: continue
			checked_turns[character_id] = turn_index
			area["check_turn_by_character"] = checked_turns
		var triggered_by: Dictionary = area.get("triggered_by", {})
		var used := int(triggered_by.get(character_id, 0))
		if used >= int(area.get("trigger_limit", 1)): continue
		triggered_by[character_id] = used + 1
		area["triggered_by"] = triggered_by
		entered.append(area)
	return entered


static func turn_clocks(state: Dictionary) -> Dictionary:
	var prefix := "room:" + str(state.get("id", "")) + ":"
	return {"turn": prefix + str(state.get("area_turn_serial", 0)), "actors": state.get("area_actor_turns", {}), "initial_actor": prefix + "initial"}

static func next_movement_event(state: Dictionary) -> String:
	state["area_event_serial"] = int(state.get("area_event_serial", 0)) + 1
	return "room:%s:move:%d" % [state.get("id", ""), state.area_event_serial]

static func turn_event(state: Dictionary, actor_id: String, position: Vector2i, event: String, clocks: Dictionary = {}, plane: String = "", event_id: String = "", altitude: int = 0) -> Array[Dictionary]:
	if state.is_empty():
		return []
	expire(state, int(GameManager.campaign_elapsed_seconds))
	var deliveries: Array[Dictionary] = []
	if clocks.is_empty(): clocks = turn_clocks(state)
	if event_id.is_empty():
		var key := JSON.stringify([clocks.turn, actor_id, event])
		var boundaries: Dictionary = state.get("area_boundary_events", {})
		if not boundaries.has(key): boundaries[key] = next_movement_event(state)
		state["area_boundary_events"] = boundaries
		event_id = str(boundaries[key])
	for area in state.get("areas", []):
		if not area.has("trigger_policies") or not contains(area, position) or not GroundHazardRules.eligible(area, altitude, false): continue
		if str(area.get("plane", "")) != (plane if not plane.is_empty() else PhysicalFactsRules.get_plane(state)): continue
		if actor_id in area.get("ignored_character_ids", []): continue
		deliveries.append_array(SpatialTriggerRules.claim(area, actor_id, [event], event_id, clocks))
	return deliveries

static func remove(state: Dictionary, source_id: String) -> bool:
	for area in state.get("areas", []):
		if area.get("id") != source_id: continue
		area["_trigger_ended"] = true
		_remove_area_condition_sources(area)
		state.areas.erase(area)
		return true
	return false

## Explicit area movement never borrows creature-entry semantics.
static func move_area(state: Dictionary, source_id: String, destination: Vector2i, actors: Array, clocks: Dictionary = {}) -> Array[Dictionary]:
	expire(state, int(GameManager.campaign_elapsed_seconds))
	var deliveries: Array[Dictionary] = []
	if not state.get("cells", []).any(func(cell): return LocalRoomRules.coord(cell) == destination): return deliveries
	for area in state.get("areas", []):
		if area.get("id") != source_id or not area.has("trigger_policies") or area.has("footprint"): continue
		if LocalRoomRules.coord(area.center) == destination: return deliveries
		var inside := {}
		for actor in actors: inside[str(actor.id)] = contains(area, actor.position, true)
		area.center = [destination.x, destination.y]
		var event_id := next_movement_event(state)
		for actor in actors:
			if actor.get("plane", "") != area.get("plane", "") or actor.id in area.get("ignored_character_ids", []): continue
			if not inside[str(actor.id)] and contains(area, actor.position, true):
				deliveries.append_array(SpatialTriggerRules.claim(area, str(actor.id), ["area_enter"], event_id, clocks if not clocks.is_empty() else turn_clocks(state)))
	return deliveries


static func touch_object(state: Dictionary, character_id: String, object_id: String, now_seconds: int) -> Array[Dictionary]:
	expire(state, now_seconds)
	var triggered: Array[Dictionary] = []
	if character_id.is_empty() or object_id.is_empty(): return triggered
	for area in state.get("areas", []):
		if not area is Dictionary or not is_alarm(area) or str(area.get("warded_object_id", "")) != object_id:
			continue
		if character_id in area.get("ignored_character_ids", []): continue
		var triggered_by: Dictionary = area.get("triggered_by", {})
		var used := int(triggered_by.get(character_id, 0))
		if used >= int(area.get("trigger_limit", 1)): continue
		triggered_by[character_id] = used + 1
		area["triggered_by"] = triggered_by
		triggered.append(area)
	return triggered


static func is_alarm(area: Dictionary) -> bool:
	return area.get("object_alarm", false) or str(area.get("spell_id", "")) == "alarm"


static func deliver_alarms(room: Dictionary, areas: Array, party: Array, grid: HexGrid) -> Array[Dictionary]:
	var alerts: Array[Dictionary] = []
	for area in areas:
		if not is_alarm(area): continue
		var source := LocalRoomRules.get_object(room, str(area.warded_object_id))
		if source.is_empty() or source.get("removed", false) or int(source.get("hp", 1)) <= 0: continue
		var origin := LocalRoomRules.coord(area.center)
		var alert := {"source_id": area.id, "origin": origin, "heard_by": [], "seconds": 0}
		if area.alert_mode == "audible":
			var noise := {"volume": "loud", "range_feet": int(area.get("audible_radius_feet", 60))}
			alert.seconds = int(area.get("audible_duration_seconds", 10))
			alert.heard_by = CombatNoiseRules.room_listeners(room, party, grid, noise, origin, source, true)
			area["bell_until"] = int(GameManager.campaign_elapsed_seconds) + int(alert.seconds)
			area["bell_heard_by"] = alert.heard_by.duplicate()
			alert["spoken_messages"] = ObjectMarkRules.room_sound(room, grid, origin, source, noise)
			alert["message"] = "An Alarm bell rings for %d seconds." % alert.seconds
		else:
			for member: Character in party:
				if member.character_id != area.caster_id or not member.is_alive or not room.party_positions.has(member.character_id): continue
				if not ContainmentRules.relation(room, "character", member.character_id).is_empty() or PhysicalFactsRules.get_plane(member, room) != PhysicalFactsRules.get_plane(source, room): continue
				var at := LocalRoomRules.coord(room.party_positions[member.character_id])
				var height := absi(LocalRoomRules.altitude_feet(room, member.character_id) - int(source.get("altitude_feet", LocalRoomRules.elevation_feet(room, origin))))
				if maxi(HexUtils.get_distance(origin, at) * 5, height) > int(area.get("mental_range_feet", 5280)): continue
				alert.heard_by.append(member.character_id)
				if member.has_condition("sleeping"): member.remove_condition("sleeping")
				alert["message"] = "%s receives a mental Alarm." % member.character_name
		alerts.append(alert)
	return alerts


## A bell can acquire new listeners during its ten-second window without
## replaying the trigger or its sound to listeners who already heard it.
static func active_bells(room: Dictionary, party: Array, grid: HexGrid) -> Array[Dictionary]:
	var alerts: Array[Dictionary] = []
	var now := int(GameManager.campaign_elapsed_seconds)
	for area in room.get("areas", []):
		if not is_alarm(area) or mini(int(area.get("bell_until", 0)), int(area.expires_at_seconds)) <= now: continue
		var source := LocalRoomRules.get_object(room, str(area.warded_object_id))
		if source.is_empty() or source.get("removed", false) or int(source.get("hp", 1)) <= 0: continue
		var origin := LocalRoomRules.coord(area.center)
		var noise := {"volume": "loud", "range_feet": int(area.get("audible_radius_feet", 60))}
		var heard := CombatNoiseRules.room_listeners(room, party, grid, noise, origin, source, true)
		var first := heard.filter(func(id): return id not in area.bell_heard_by)
		if first.is_empty(): continue
		area.bell_heard_by.append_array(first)
		alerts.append({"source_id": area.id, "origin": origin, "heard_by": first, "seconds": int(area.bell_until) - now, "message": "An Alarm bell is still ringing."})
	return alerts


## Room persistence, trigger, relocation and dispel hooks for declarative stored casts (CXM-45).
static func add_stored_cast(state: Dictionary, record: Dictionary) -> Dictionary:
	var stored := StoredCastRules.from_dict(record)
	if str(stored.get("id", "")).is_empty():
		var serial := int(state.get("stored_cast_serial", 0)) + 1
		state["stored_cast_serial"] = serial
		stored["id"] = "stored_cast:%s:%d" % [str(state.get("id", "room")), serial]
	var err := StoredCastRules.saved_error(stored)
	if not err.is_empty():
		return {"success": false, "reason": "invalid_stored_cast", "message": err}
	var cells: Array = state.get("cells", [])
	if not cells.is_empty():
		var anchor := StoredCastRules._to_coord(stored.get("anchor_position", [0, 0]))
		if not cells.any(func(cell): return StoredCastRules._to_coord(cell) == anchor):
			return {"success": false, "reason": "anchor_outside_room", "message": "Stored cast anchor is outside this room."}
	var list: Array = state.get("stored_casts", [])
	for existing in list:
		if existing is Dictionary and str(existing.get("id", "")) == str(stored["id"]):
			return {"success": false, "reason": "duplicate_stored_cast_id", "message": "A stored cast with this id already exists in the room."}
	list.append(stored)
	state["stored_casts"] = list
	return {"success": true, "record": stored}


static func stored_casts(state: Dictionary, include_inactive: bool = false) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for record in state.get("stored_casts", []):
		if not record is Dictionary:
			continue
		if include_inactive or str(record.get("state", "")) == "active":
			out.append(record)
	return out


static func get_stored_cast(state: Dictionary, cast_id: String) -> Dictionary:
	for record in state.get("stored_casts", []):
		if record is Dictionary and str(record.get("id", "")) == cast_id:
			return record
	return {}


static func trigger_stored_casts(state: Dictionary, trigger_event: Dictionary, targets: Array, options: Dictionary = {}) -> Array[Dictionary]:
	expire(state, int(GameManager.campaign_elapsed_seconds))
	var released: Array[Dictionary] = []
	for record in state.get("stored_casts", []):
		if not record is Dictionary or str(record.get("state", "")) != "active":
			continue
		var res := StoredCastRules.trigger_release(record, trigger_event, targets, options)
		if bool(res.get("released", false)):
			released.append(res)
	return released


static func relocate_stored_casts(state: Dictionary, object_or_cast_id: String, new_position: Vector2i, altitude_delta_feet: int = 0) -> Array[Dictionary]:
	var outcomes: Array[Dictionary] = []
	for record in state.get("stored_casts", []):
		if not record is Dictionary or str(record.get("state", "")) != "active":
			continue
		if str(record.get("warded_object_id", "")) != object_or_cast_id and str(record.get("id", "")) != object_or_cast_id:
			continue
		var outcome := StoredCastRules.relocate(record, new_position, altitude_delta_feet)
		outcome["id"] = str(record.get("id", ""))
		outcomes.append(outcome)
	return outcomes


static func dispel_stored_casts(state: Dictionary, dispel_slot_level: int, check_total: Callable = Callable(), filter: Dictionary = {}) -> Array[Dictionary]:
	var outcomes: Array[Dictionary] = []
	var filter_id := str(filter.get("id", ""))
	var filter_obj := str(filter.get("warded_object_id", ""))
	var has_pos := filter.has("position")
	var filter_pos := StoredCastRules._to_coord(filter.get("position", [0, 0]))
	var filter_radius_feet := int(filter.get("radius_feet", 0))
	for record in state.get("stored_casts", []):
		if not record is Dictionary or str(record.get("state", "")) != "active":
			continue
		if not filter_id.is_empty() and str(record.get("id", "")) != filter_id:
			continue
		if not filter_obj.is_empty() and str(record.get("warded_object_id", "")) != filter_obj:
			continue
		if has_pos:
			var rec_pos := StoredCastRules._to_coord(record.get("current_position", record.get("anchor_position", [0, 0])))
			if HexUtils.get_distance(rec_pos, filter_pos) * 5 > filter_radius_feet:
				continue
		var outcome := StoredCastRules.dispel(record, dispel_slot_level, check_total)
		outcome["id"] = str(record.get("id", ""))
		outcomes.append(outcome)
	return outcomes


static func serialize_stored_casts(state: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for record in state.get("stored_casts", []):
		if record is Dictionary:
			out.append(StoredCastRules.to_dict(record))
	return out


static func restore_stored_casts(state: Dictionary, serialized: Array) -> Dictionary:
	var restored: Array = []
	var seen := {}
	for entry in serialized:
		if not entry is Dictionary:
			return {"success": false, "reason": "malformed_entry", "message": "Stored cast entry is not a Dictionary."}
		var rec := StoredCastRules.from_dict(entry)
		var err := StoredCastRules.saved_error(rec)
		if not err.is_empty():
			return {"success": false, "reason": "invalid_stored_cast", "message": err}
		var rid := str(rec["id"])
		if seen.has(rid):
			return {"success": false, "reason": "duplicate_stored_cast_id", "message": "Duplicate stored cast id: %s" % rid}
		seen[rid] = true
		restored.append(rec)
	state["stored_casts"] = restored
	return {"success": true, "count": restored.size()}

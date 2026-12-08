## Durable local room objects. Coordinates here are five-foot hexes, not rooms.
class_name LocalRoomRules
extends RefCounted

## Lines a Magic Mouth object just spoke; the room view reads and clears them.
static var spoken_messages: Array[String] = []
const OBJECT_TOUCH_ACTIONS := ["open", "close", "lock", "unlock", "pick_lock", "pry", "seal", "force_open", "break_open", "bar", "unbar", "jam", "unjam", "close_unheld", "take", "put"]

static func coord(value: Array) -> Vector2i:
	return Vector2i(int(value[0]), int(value[1]))

static func create(definition: Dictionary, characters: Array) -> Dictionary:
	var state := definition.duplicate(true)
	state["party_positions"] = {}
	state["created_actor_positions"] = state.get("created_actor_positions", {}).duplicate(true)
	state["encounter_cleared"] = false
	state["areas"] = []
	state["area_serial"] = 0
	state["cell_elevations"] = state.get("cell_elevations", []).duplicate(true)
	state["cell_ceilings"] = state.get("cell_ceilings", []).duplicate(true)
	state["cell_terrains"] = state.get("cell_terrains", []).duplicate(true)
	state["wall_details"] = state.get("wall_details", []).duplicate(true)
	state["party_altitudes"] = {}
	state["party_altitude_modes"] = {}
	for index in characters.size():
		var character: Character = characters[index]
		var spawn: Array = definition.get("party_spawns", [[-3, 0], [-3, 1], [-2, -1], [-2, 0]])[index]
		state["party_positions"][character.character_id] = spawn.duplicate()
		state["party_altitudes"][character.character_id] = elevation_feet(state, coord(spawn))
		state["party_altitude_modes"][character.character_id] = "ground"
	for object in state.get("objects", []):
		var contents: Array = []
		for index in object.get("contents", []).size():
			var entry: Variant = object["contents"][index]
			if entry is String:
				contents.append(InventoryCopies.make_world_record("world:%s:%s:%d" % [state["id"], object["id"], index], entry))
			else: contents.append(entry.duplicate(true))
		object["contents"] = contents
	return state

static func get_object(state: Dictionary, id: String, observer = null) -> Dictionary:
	for object in state.get("objects", []):
		if str(object.get("id", "")) == id and (observer == null or LocalRoomSearchRules.known(object, observer)): return object
	return {}

## Successor owns a new identity; ending the parent again cannot remove it.
static func add_aftermath_object(state: Dictionary, id: String, child: Dictionary, event: Dictionary) -> Dictionary:
	var location: Dictionary = event.final_location
	if not state.get("cells", []).any(func(cell): return coord(cell) == coord(location.position)): return failure("Aftermath origin is outside this room.")
	if state.get("objects", []).size() >= 200: return failure("This room has no object capacity.")
	if not get_object(state, id).is_empty(): return {"success": true, "successor_id": id}
	state.objects.append({"id": id, "kind": str(child.kind), "name": str(child.name), "position": location.position.duplicate(), "plane": str(location.plane), "hp": int(child.hp), "max_hp": int(child.hp), "contents": [], "parent_source_id": str(event.source_id)})
	return {"success": true, "successor_id": id}

static func object_at(state: Dictionary, position: Vector2i) -> Dictionary:
	for object in state.get("objects", []):
		if not bool(object.get("removed", false)) and ContainmentRules.relation(state, "object", str(object.id)).is_empty() and coord(object["position"]) == position: return object
	return {}

static func passable(state: Dictionary, position: Vector2i) -> bool:
	var inside := false
	for cell in state.get("cells", []):
		if coord(cell) == position: inside = true; break
	if not inside: return false
	if has_wall(state, position): return false
	var object := object_at(state, position)
	return object.is_empty() or CombatObjectRules.is_passable(object)


static func blocks_sight(state: Dictionary, position: Vector2i) -> bool:
	if has_wall(state, position):
		return wall_height_feet(state, position) >= 10 and wall_material(state, position) != "glass"
	var object := object_at(state, position)
	return not object.is_empty() and str(object.get("kind", "")) == "door" and not bool(object.get("open", false))


static func blocks_sound(state: Dictionary, position: Vector2i) -> bool:
	if has_wall(state, position): return true
	var object := object_at(state, position)
	return not object.is_empty() and str(object.get("kind", "")) == "door" and not bool(object.get("open", false))


static func wall_height_feet(state: Dictionary, position: Vector2i) -> int:
	var object := barrier_at(state, position)
	if str(object.get("kind", "")) == "barrier": return int(object.get("height_feet", 10))
	for wall in state.get("wall_details", []):
		if coord(wall.get("position", [])) == position: return int(wall.get("height_feet", 10))
	return 10


static func has_wall(state: Dictionary, position: Vector2i) -> bool:
	var object := barrier_at(state, position)
	if str(object.get("kind", "")) == "barrier": return int(object.get("hp", 1)) > 0
	for wall in state.get("walls", []):
		if coord(wall) == position: return true
	return false


static func wall_material(state: Dictionary, position: Vector2i) -> String:
	var object := barrier_at(state, position)
	if str(object.get("kind", "")) == "barrier": return str(object.get("material", "stone"))
	for wall in state.get("wall_details", []):
		if coord(wall.get("position", [])) == position: return str(wall.get("material", "stone"))
	return "stone"


static func barrier_at(state: Dictionary, position: Vector2i) -> Dictionary:
	for object in state.get("objects", []):
		if str(object.get("kind", "")) == "barrier" and coord(object["position"]) == position:
			return object
	return {}

static func elevation_feet(state: Dictionary, position: Vector2i) -> int:
	for cell_elevation in state.get("cell_elevations", []):
		if coord(cell_elevation.get("position", [])) == position:
			return int(cell_elevation.get("feet", 0))
	return 0


static func ceiling_feet(state: Dictionary, position: Vector2i) -> int:
	for ceiling in state.get("cell_ceilings", []):
		if coord(ceiling.get("position", [])) == position:
			return int(ceiling.get("feet", 1000))
	return int(state.get("ceiling_feet", 1000))


static func altitude_feet(state: Dictionary, character_id: String) -> int:
	var position_value: Variant = state.get("party_positions", {}).get(character_id, [0, 0])
	var floor_feet := elevation_feet(state, coord(position_value)) if position_value is Array else 0
	return int(state.get("party_altitudes", {}).get(character_id, floor_feet))


static func _has_levitate(actor) -> bool:
	return actor is Character and SourceBenefitRules.has_movement_mode(actor, "levitate")


static func _has_water_walk(character: Character) -> bool:
	if character == null:
		return false
	return SourceBenefitRules.has_movement_mode(character, "water_walk")


static func _ignores_difficult_terrain(character: Character) -> bool:
	if character == null:
		return false
	return SourceBenefitRules.ignores_difficult_terrain(character)


static func movement_speed_feet(character: Character, mode: String) -> int:
	if character == null:
		return 0
	if mode == "levitate":
		if not _has_levitate(character):
			return 0
		var climb_speed := character.movement_speed_feet("climb")
		return climb_speed if climb_speed > 0 else character.movement_speed_feet("walk")
	var steed_state := PaladinRules.find_steed_state(character)
	if steed_state.is_empty() or not bool(steed_state.get("mounted", false)):
		var speed := character.movement_speed_feet(mode)
		return character.movement_speed_feet("walk") if mode == "swim" and speed == 0 else speed
	if mode == "walk":
		return int(steed_state.get("speed_feet", 0))
	if mode == "fly":
		return int(steed_state.get("fly_speed_feet", 0))
	return 0


static func levitation_surface_in_reach(state: Dictionary, position: Vector2i, altitude: int) -> bool:
	if ceiling_feet(state, position) - altitude <= 5:
		return true
	for wall in state.get("walls", []):
		if HexUtils.get_distance(position, coord(wall)) <= 1:
			return true
	for object in state.get("objects", []):
		if not bool(object.get("removed", false)) and bool(object.get("fixed", false)) and HexUtils.get_distance(position, coord(object.get("position", [9999, 9999]))) <= 1:
			return true
	return false


static func find_steed_position(state: Dictionary, character: Character, party: Array) -> Vector2i:
	var steed_state := PaladinRules.find_steed_state(character)
	if steed_state.is_empty() or int(steed_state.get("current_hp", 0)) <= 0:
		return Vector2i(9999, 9999)
	var room_id := str(state.get("id", ""))
	var owner_position := coord(state.get("party_positions", {}).get(character.character_id, [9999, 9999]))
	if bool(steed_state.get("mounted", false)):
		PaladinRules.set_find_steed_room_position(character, room_id, owner_position)
		return owner_position
	var saved_position := PaladinRules.find_steed_room_position(character, room_id)
	if saved_position != Vector2i(9999, 9999) and saved_position != owner_position and passable(state, saved_position) and object_at(state, saved_position).is_empty() and not _room_space_occupied(state, saved_position, character, party):
		return saved_position
	for candidate in HexUtils.get_hexes_in_range(owner_position, 1):
		if candidate != owner_position and passable(state, candidate) and object_at(state, candidate).is_empty() and not _room_space_occupied(state, candidate, character, party):
			PaladinRules.set_find_steed_room_position(character, room_id, candidate)
			return candidate
	return Vector2i(9999, 9999)


static func toggle_find_steed_mount(state: Dictionary, character: Character, party: Array) -> Dictionary:
	if character != null and ContainmentRules.involved(state, "character", character.character_id): return failure("Internal occupants and occupied containers require release before changing location.")
	if character == null or CombatAction.is_incapacitated(character):
		return failure("You cannot mount or dismount right now.")
	var steed_state := PaladinRules.find_steed_state(character)
	if steed_state.is_empty() or int(steed_state.get("current_hp", 0)) <= 0:
		return failure("Your bonded steed is not present in this room.")
	var owner_position := coord(state.get("party_positions", {}).get(character.character_id, [9999, 9999]))
	var steed_position := find_steed_position(state, character, party)
	if steed_position == Vector2i(9999, 9999):
		return failure("There is no open space beside you for your steed.")
	var half_speed := int(floor(float(character.get_speed()) / 2.0))
	if character.get_speed() <= 0 or half_speed <= 0:
		return failure("You need at least 10 feet of Speed to mount or dismount.")
	if bool(steed_state.get("mounted", false)):
		var destination := Vector2i(9999, 9999)
		for candidate in HexUtils.get_hexes_in_range(steed_position, 1):
			if candidate == steed_position or not passable(state, candidate) or not object_at(state, candidate).is_empty() or _room_space_occupied(state, candidate, character, party):
				continue
			destination = candidate
			break
		if destination == Vector2i(9999, 9999):
			return failure("There is no open space beside the steed to dismount.")
		state["party_positions"][character.character_id] = [destination.x, destination.y]
		PaladinRules.set_find_steed_mounted(character, false)
		PaladinRules.set_find_steed_room_position(character, str(state.get("id", "")), steed_position)
		return {"success": true, "seconds": 6, "message": "%s dismounts, spending %d feet of movement." % [character.character_name, half_speed], "movement_cost_feet": half_speed}
	if HexUtils.get_distance(owner_position, steed_position) > 1:
		return failure("Move within 5 feet of your steed before mounting.")
	if not PaladinRules.set_find_steed_mounted(character, true):
		return failure("The bonded steed state is unavailable.")
	PaladinRules.set_find_steed_room_position(character, str(state.get("id", "")), owner_position)
	return {"success": true, "seconds": 6, "message": "%s mounts the steed, spending %d feet of movement." % [character.character_name, half_speed], "movement_cost_feet": half_speed}


static func _room_space_occupied(state: Dictionary, position: Vector2i, except_owner: Character, party: Array) -> bool:
	if CreatedCreatureRules.occupied(state, position): return true
	for member in party:
		if member == null or not ContainmentRules.relation(state, "character", member.character_id).is_empty():
			continue
		var member_position := coord(state.get("party_positions", {}).get(member.character_id, [9999, 9999]))
		if member_position == position and member != except_owner:
			return true
		if FamiliarRules.position(member, str(state.get("id", ""))) == position: return true
		if member != except_owner and not PaladinRules.find_steed_state(member).is_empty() and not PaladinRules.find_steed_is_mounted(member):
			if PaladinRules.find_steed_room_position(member, str(state.get("id", ""))) == position:
				return true
	return false


static func change_flight_altitude(state: Dictionary, character: Character, delta_feet: int) -> Dictionary:
	if character != null and ContainmentRules.involved(state, "character", character.character_id): return failure("Internal occupants and occupied containers require release before changing location.")
	if character == null or not character.is_alive or CombatAction.is_incapacitated(character):
		return failure("That character cannot change altitude.")
	if character.movement_speed_feet("fly") <= 0:
		return failure("A flying Speed is required to change altitude.")
	if abs(delta_feet) != 5:
		return failure("Altitude changes one five-foot step at a time.")
	_ensure_party_altitudes(state)
	var position := coord(state.get("party_positions", {}).get(character.character_id, [0, 0]))
	var floor_feet := elevation_feet(state, position)
	var current_altitude := altitude_feet(state, character.character_id)
	var next_altitude := current_altitude + delta_feet
	if next_altitude < floor_feet:
		return failure("The character is already at floor level.")
	if next_altitude + 5 > ceiling_feet(state, position):
		return failure("The ceiling leaves no room at that altitude.")
	state["party_altitudes"][character.character_id] = next_altitude
	state["party_altitude_modes"][character.character_id] = "fly"
	return {"success": true, "seconds": 6, "message": "%s flies to %d feet above the room's ground datum." % [character.character_name, next_altitude], "altitude_feet": next_altitude}


static func change_levitation_altitude(state: Dictionary, character: Character, delta_feet: int) -> Dictionary:
	if character != null and ContainmentRules.involved(state, "character", character.character_id): return failure("Internal occupants and occupied containers require release before changing location.")
	if character == null or not character.is_alive or CombatAction.is_incapacitated(character) or not _has_levitate(character):
		return failure("Levitate is not active on this character.")
	if delta_feet == 0 or abs(delta_feet) > 20 or delta_feet % 5 != 0:
		return failure("Levitate changes altitude by at most 20 feet in five-foot steps.")
	_ensure_party_altitudes(state)
	var position := coord(state.get("party_positions", {}).get(character.character_id, [0, 0]))
	var floor_feet := elevation_feet(state, position)
	var current_altitude := altitude_feet(state, character.character_id)
	var next_altitude := current_altitude + delta_feet
	if next_altitude < floor_feet or next_altitude + 5 > ceiling_feet(state, position):
		return failure("That altitude is blocked by the floor or ceiling.")
	state["party_altitudes"][character.character_id] = next_altitude
	state["party_altitude_modes"][character.character_id] = "levitate"
	return {"success": true, "seconds": 6, "message": "%s levitates to altitude %d feet." % [character.character_name, next_altitude], "altitude_feet": next_altitude}


static func reconcile_flight_altitudes(state: Dictionary, characters: Array) -> Array[String]:
	var messages: Array[String] = []
	_ensure_party_altitudes(state)
	for character in characters:
		if character == null or not character.is_alive or not ContainmentRules.relation(state, "character", character.character_id).is_empty(): continue
		var returning: bool = character.feature_uses.has("gas_return_pending") and not CombatAction.has_marker(character, "gaseous_movement")
		if not returning and can_stay_aloft(character): continue
		var position_value: Variant = state.get("party_positions", {}).get(character.character_id, null)
		if not position_value is Array:
			continue
		var here := coord(position_value)
		var altitude := altitude_feet(state, character.character_id)
		var gentle: bool = state.party_altitude_modes.get(character.character_id) == "levitate"
		if altitude <= elevation_feet(state, here) and not gentle and not returning:
			state.party_altitude_modes[character.character_id] = "ground"
			continue
		var placement := ContainmentRules.placement_state(state, characters, character)
		var landing = PlacementRules.nearest(placement, here, PhysicalFactsRules.get_size(character), placement.reserved, {"ignore_entity": character, "max_landing_floor": altitude})
		placement._placement_grid.free()
		if landing == null: continue
		character.feature_uses.erase("gas_return_pending")
		if returning and landing == here and can_stay_aloft(character): continue
		var floor_feet := elevation_feet(state, landing)
		state.party_positions[character.character_id] = [landing.x, landing.y]
		state.party_altitudes[character.character_id] = floor_feet
		state.party_altitude_modes[character.character_id] = "ground"
		if gentle:
			messages.append("%s floats gently down as Levitate ends." % character.character_name)
		else:
			var drop := maxi(0, altitude - floor_feet)
			if returning and drop == 0:
				if landing != here: messages.append("%s returns to solid form in the nearest legal space." % character.character_name)
				continue
			var damage := apply_falling_damage(character, drop)
			messages.append("%s falls %d feet and takes %d damage as its flying magic ends." % [character.character_name, drop, damage])

	return messages


static func can_stay_aloft(actor) -> bool:
	if actor is Character:
		if _has_levitate(actor): return true
		var steed := PaladinRules.find_steed_state(actor)
		if bool(steed.get("mounted", false)) and int(steed.get("fly_speed_feet", 0)) > 0 and int(steed.get("current_hp", 0)) > 0: return true
	var has_fly: bool = actor.movement_speed_feet("fly") > 0 if actor is Character else int(actor.get("fly_speed_feet", 0)) > 0
	if PhysicalFactsRules.has_hover(actor):
		return has_fly or CombatAction.has_marker(actor, "gaseous_movement")
	return has_fly and not CombatAction.is_speed_zero(actor) and not CombatAction.is_incapacitated(actor) and not CombatAction.has_condition(actor, "prone")


static func finish_protected_landing(actor) -> void:
	for source in SpellEffects.records(actor).keys():
		if "feather_falling" in SpellEffects.records(actor)[source].get("conditions", []):
			SpellEffects.remove(actor, str(source), "landed")


static func apply_falling_damage(actor, drop_feet: int) -> int:
	if CombatAction.has_marker(actor, "no_fall_damage"):
		finish_protected_landing(actor)
		return 0
	var raw := 0
	for _die in fall_dice_for_drop(drop_feet):
		raw += Dice.roll(6, actor if actor is Character else null)
	if raw == 0: return 0
	var result := CombatAction.resolve_damage(actor, raw, "bludgeoning")
	var damage := int(result.get("resolved", raw))
	if damage > 0: CombatAction.apply_condition(actor, "prone", 999)
	return damage


static func fall_dice_for_drop(drop_feet: int) -> int:
	if drop_feet < 10:
		return 0
	return mini(20, int(floor(float(drop_feet) / 10.0)))

static func surface_at(state: Dictionary, position: Vector2i) -> String:
	for cell_terrain in state.get("cell_terrains", []):
		if coord(cell_terrain.get("position", [])) == position:
			return str(cell_terrain.get("surface", "ground"))
	return "ground"


static func requires_surface_traversal(surface: String) -> bool:
	return surface in ["water", "acid", "mud", "snow", "quicksand", "lava"]

## An opening is authored on the actual obstacle. Every live blocker at the
## cell must have an opening, and independent walls and liquids still apply.
static func has_gas_opening(state: Dictionary, grid: HexGrid, position: Vector2i) -> bool:
	if not grid.has_tile(position) or state.get("walls", []).any(func(cell): return coord(cell) == position): return false
	var blockers := CombatObjectRules.all_at(grid, position)
	for object in state.get("objects", []):
		if coord(object.position) == position and object not in blockers: blockers.append(object)
	blockers = blockers.filter(func(o): return not o.get("removed", false) and int(o.get("hp", 1)) > 0 and (o.get("fixed", false) or o.get("blocks_movement", false) or o.get("kind") == "barrier" or (o.get("kind") == "door" and not o.get("open", false))))
	return not blockers.is_empty() and blockers.all(func(o): return o.get("narrow_gap", false) == true)


static func end_gaseous_form(actor: Character) -> Dictionary:
	if actor == null or not actor.is_alive or CombatAction.is_incapacitated(actor):
		return failure("That character cannot take a Magic action.")
	for source in SpellEffects.records(actor).keys():
		if SpellEffects.has_grant(actor, str(source), "gaseous"):
			SpellEffects.remove(actor, str(source), "voluntary_end")
			return {"success": true, "seconds": 6, "message": "%s returns to solid form." % actor.character_name}
	return failure("That character is already solid.")


static func gas_can_cross(state: Dictionary, grid: HexGrid, position: Vector2i, altitude: int) -> bool:
	if not grid.has_tile(position): return false
	var floor_feet := elevation_feet(state, position)
	var surface := surface_at(state, position)
	if state.is_empty(): surface = str(grid.tiles[position].custom_properties.get("surface", "water" if grid.tiles[position].terrain == HexTile.TerrainType.WATER else "ground"))
	if surface in ["water", "acid", "lava", "quicksand"] and altitude <= floor_feet: return false
	if altitude < floor_feet or altitude + 5 > ceiling_feet(state, position): return false
	if has_gas_opening(state, grid, position): return true
	for object in state.get("objects", []) + CombatObjectRules.all_at(grid, position):
		var object_hex: Vector2i = coord(object.position) if object.has("position") else object.get("hex_position", position)
		if object_hex != position or object.get("removed", false) or int(object.get("hp", 1)) <= 0: continue
		if object.get("fixed", false) or object.get("blocks_movement", false): return false
	return grid.is_hex_passable(position) and passable(state, position) if not state.is_empty() else grid.is_hex_passable(position)


static func move(state: Dictionary, character: Character, destination: Vector2i, grid: HexGrid, mode: String = "walk", party: Array = [], slow: bool = false) -> Dictionary:
	if character != null and not ContainmentRules.relation(state, "character", character.character_id).is_empty(): return failure("Internal occupants cannot move independently.")
	if character == null or not character.is_alive or CombatAction.is_speed_zero(character): return failure("That character cannot move.")
	var projected := character.has_meta("projected_item_id")
	if projected and mode != "walk": return failure("Projected vessels currently use ground movement.")
	var positions: Dictionary = state.get("created_actor_positions", {}) if projected else state["party_positions"]
	if not positions.has(character.character_id): return failure("That body has no represented position.")
	var altitudes: Dictionary = {} if projected else state.get_or_add("party_altitudes", {})
	var altitude_modes: Dictionary = {} if projected else state.get_or_add("party_altitude_modes", {})
	var available_speed := movement_speed_feet(character, mode)
	var gas := CombatAction.has_marker(character, "gaseous_movement")
	if mode not in ["walk", "climb", "swim", "fly", "levitate"] or available_speed <= 0: return failure("That movement mode is unavailable.")
	_ensure_party_altitudes(state)
	LocalRoomAreas.expire(state, int(GameManager.campaign_elapsed_seconds))
	var origin := coord(positions[character.character_id])
	var altitude := elevation_feet(state, origin) if projected else altitude_feet(state, character.character_id)
	if mode != "fly" and altitude <= elevation_feet(state, origin):
		altitude = elevation_feet(state, origin)
		altitudes[character.character_id] = altitude
	if mode == "levitate":
		if altitude <= elevation_feet(state, origin) or not levitation_surface_in_reach(state, origin, altitude):
			return failure("Push or pull against a wall, fixed object, or ceiling within reach before moving while levitating.")
	elif mode != "fly" and altitude > elevation_feet(state, origin):
		return failure("Descend to the floor before moving with this mode.")
	if gas and (has_gas_opening(state, grid, destination) or not gas_can_cross(state, grid, destination, altitude)): return failure("The mist cannot end its move there.")
	if not gas and not passable(state, destination) and not (mode == "fly" and has_wall(state, destination)): return failure("The way is blocked.")
	if not gas:
		for id in state["party_positions"]:
			if id != character.character_id and ContainmentRules.relation(state, "character", str(id)).is_empty() and coord(state["party_positions"][id]) == destination: return failure("That space is occupied.")
		for member in party:
			if member != null and not PaladinRules.find_steed_state(member).is_empty() and not PaladinRules.find_steed_is_mounted(member) and find_steed_position(state, member, party) == destination:
				return failure("That space is occupied by a bonded steed.")
		for member in party:
			if FamiliarRules.position(member, str(state.get("id", ""))) == destination:
				return failure("That space is occupied by a familiar.")
	var can_enter := func(position: Vector2i) -> bool:
		if not grid.has_tile(position): return false
		if gas: return gas_can_cross(state, grid, position, altitude)
		for created_id in state.get("created_actor_positions", {}):
			if created_id != character.character_id and coord(state.created_actor_positions[created_id]) == position: return false
		if projected:
			var placement := ContainmentRules.placement_state(state, party)
			var reserved: Array = placement.reserved.filter(func(r): return r.hex != origin)
			var error := PlacementRules.legal_error(placement, origin, position, PhysicalFactsRules.get_size(character), -1, reserved, {"ignore_entity": character})
			placement._placement_grid.free()
			if not error.is_empty(): return false
		if mode == "levitate":
			return altitude >= elevation_feet(state, position) and altitude + 5 <= ceiling_feet(state, position) and not has_wall(state, position) and levitation_surface_in_reach(state, position, altitude) and (not requires_surface_traversal(surface_at(state, position)) or altitude > elevation_feet(state, position)) and grid.is_hex_passable(position)
		if has_wall(state, position):
			if mode == "fly":
				return altitude >= elevation_feet(state, position) + wall_height_feet(state, position) and altitude + 5 <= ceiling_feet(state, position)
			return mode == "climb" and wall_height_feet(state, position) <= movement_speed_feet(character, "climb")
		if mode == "fly" and (altitude < elevation_feet(state, position) or altitude + 5 > ceiling_feet(state, position)):
			return false
		var surface := surface_at(state, position)
		if requires_surface_traversal(surface):
			return mode == "fly" or (surface == "water" and mode == "swim") or (mode == "walk" and _has_water_walk(character))
		return grid.is_hex_passable(position)
	var movement_cost := func(position: Vector2i) -> float:
		var ignores_difficult_terrain := _ignores_difficult_terrain(character)
		var cost := 1.0 if requires_surface_traversal(surface_at(state, position)) else maxf(1.0, grid.get_hex_cost(position, ignores_difficult_terrain))
		if mode == "swim" and surface_at(state, position) == "water" and character.movement_speed_feet("swim") <= 0:
			cost += 1.0
		if mode == "levitate" and character.movement_speed_feet("climb") <= 0:
			cost += 1.0
		if not ignores_difficult_terrain:
			var area_is_difficult: bool = state.get("areas", []).any(func(area): return bool(area.get("difficult_terrain", false)) and LocalRoomAreas.contains(area, position))
			if area_is_difficult:
				cost *= 2.0
		return cost
	if slow: available_speed = floori(available_speed / 2.0)
	var path := HexUtils.find_path(origin, destination, can_enter, movement_cost)
	if path.size() < 2: return failure("Choose a reachable space within Speed.")
	var fear_candidates: Array = []
	for member in party:
		if member is Character and state.party_positions.has(member.character_id):
			fear_candidates.append({"character":member, "hex_position":coord(state.party_positions[member.character_id])})
	for step in range(1, path.size()):
		if CombatAction.frightened_forbids_movement_closer(character, path[step - 1], path[step], fear_candidates):
			return failure("You cannot willingly move closer to a source of your fear.")
	var movement_cost_feet := 0
	for step in range(1, path.size()):
		var height_change := elevation_feet(state, path[step]) - elevation_feet(state, path[step - 1])
		movement_cost_feet += int(ceil(float(movement_cost.call(path[step])) * 5.0))
		if mode == "walk" and height_change > 0: movement_cost_feet += height_change
		if mode == "climb" and has_wall(state, path[step]): movement_cost_feet += wall_height_feet(state, path[step])
	if movement_cost_feet > available_speed: return failure("That route exceeds this movement mode's Speed.")
	var fall_damage := 0
	if mode == "levitate":
		altitudes[character.character_id] = altitude
		altitude_modes[character.character_id] = "levitate"
	elif mode != "fly":
		altitudes[character.character_id] = elevation_feet(state, destination)
		altitude_modes[character.character_id] = "ground"
	var entered: Array[Dictionary] = []
	var ward_alerts: Array[Dictionary] = []
	var spike_growth_outcomes: Array[Dictionary] = []
	var heat_outcomes: Array[Dictionary] = []
	var spatial_outcomes: Array[Dictionary] = []
	var trap_outcomes: Array[Dictionary] = []
	var actual_cost_feet := 0
	for step in range(1, path.size()):
		var step_position: Vector2i = path[step]
		var step_altitude := altitude if mode in ["fly", "levitate"] else elevation_feet(state, step_position)
		var height_change := elevation_feet(state, step_position) - elevation_feet(state, path[step - 1])
		actual_cost_feet += int(ceil(float(movement_cost.call(step_position)) * 5.0))
		if mode == "walk" and height_change > 0: actual_cost_feet += height_change
		if mode == "climb" and has_wall(state, step_position): actual_cost_feet += wall_height_feet(state, step_position)
		positions[character.character_id] = [step_position.x, step_position.y]
		altitudes[character.character_id] = step_altitude
		BreathRules.sync(character, BreathRules.room_medium(state, character))
		RoomTimedCast.observe(state)
		trap_outcomes.append_array(PositionedTrapRules.enter(state, character, step_position, step_altitude))
		if character.current_hp <= 0: break
		if PaladinRules.find_steed_is_mounted(character):
			PaladinRules.set_find_steed_room_position(character, str(state.get("id", "")), step_position)
		if mode not in ["fly", "levitate"] and height_change <= -10:
			fall_damage += apply_falling_damage(character, -height_change)
			if not character.is_alive: break
		var heat := resolve_surface_heat(state, character, step_position, step_altitude)
		if not heat.is_empty(): heat_outcomes.append(heat)
		if not character.is_alive: break
		spoken_messages.append_array(ObjectMarkRules.room_approach(state, grid, character, path[step - 1], step_position))
		LocalRoomAreas.leave(state, character, path[step - 1], step_position)
		var step_areas := LocalRoomAreas.enter(state, character.character_id, path[step - 1], step_position, int(GameManager.campaign_elapsed_seconds), PhysicalFactsRules.get_plane(character, {"plane": PhysicalFactsRules.get_plane(state)}), LocalRoomAreas.next_movement_event(state), {}, "movement", "", step_altitude, slow)
		ward_alerts.append_array(LocalRoomAreas.deliver_alarms(state, step_areas, party, grid))
		ward_alerts.append_array(LocalRoomAreas.active_bells(state, party, grid))
		# Declared hazards settle at the actual step so a lethal entry stops the route.
		for area in step_areas:
			if area.has("trigger_policies"):
				var outcome := _resolve_aftermath_entry(area, character)
				if not outcome.is_empty(): spatial_outcomes.append(outcome)
			else: entered.append(area)
		if not character.is_alive or CombatAction.is_speed_zero(character) or character.has_condition("prone"): break
		for area in state.get("areas", []):
			if not area is Dictionary or area.has("trigger_policies") or not LocalRoomAreas.contains(area, step_position):
				continue
			var move_hazard := SharedZones.room_hazard_spec(area)
			if not move_hazard.is_empty() and "move" in move_hazard.get("on", []):
				var move_outcome := SharedZones.resolve_room_hazard(area, character, "move", party)
				if not move_outcome.is_empty():
					move_outcome["position"] = step_position
					spike_growth_outcomes.append(move_outcome)
					if not character.is_alive: break
				continue
			if str(area.get("spell_id", "")) != "spike_growth":
				continue
			var caster := _party_character(party, str(area.get("caster_id", "")))
			var damage_formula := str(area.get("damage_formula", "2d4"))
			var damage := Dice.parse_dice_string(damage_formula, {}, caster if caster != null else character)
			var damage_result := CombatAction.resolve_damage(character, damage, "piercing")
			spike_growth_outcomes.append({"spell_id": "spike_growth", "damage": int(damage_result.get("resolved", 0)), "damage_formula": damage_formula, "position": step_position})
			if not character.is_alive: break
		if not character.is_alive: break
	if not character.is_alive: SpellEffects.end_concentration(character, party)
	movement_cost_feet = actual_cost_feet
	var message := "%s moves." % character.character_name
	if fall_damage > 0: message += " Falls and takes %d damage." % fall_damage
	if not entered.is_empty():
		message += " Crosses %s." % ", ".join(entered.map(func(area): return str(area.get("spell_id", "an area")).replace("_", " ")))
	return {"success": true, "seconds": 6, "message": message, "entered_areas": entered, "ward_alerts": ward_alerts, "trap_outcomes": trap_outcomes, "spike_growth_outcomes": spike_growth_outcomes, "heat_outcomes": heat_outcomes, "spatial_outcomes": spatial_outcomes, "movement_cost_feet": movement_cost_feet, "fall_damage": fall_damage}


## Authored heat is separate from surface traversal: Water Walk doesn't
## grant Fire immunity. The room author chooses damage and vertical reach.
static func resolve_surface_heat(state: Dictionary, target, position: Vector2i, altitude: int) -> Dictionary:
	for terrain in state.get("cell_terrains", []):
		if coord(terrain.get("position", [])) != position or not terrain.has("heat_damage_formula"):
			continue
		if altitude > elevation_feet(state, position) + int(terrain.get("heat_height_feet", 0)):
			return {}
		var formula := str(terrain["heat_damage_formula"])
		var amount := Dice.parse_dice_string(formula, {}, target if target is Character else null)
		var outcome := CombatAction.resolve_damage(target, amount, "fire")
		return {"spell_id": "surface_heat", "damage": int(outcome.get("resolved", 0)), "damage_formula": formula, "position": position}
	return {}


static func _ensure_party_altitudes(state: Dictionary) -> void:
	if not state.get("party_altitudes", null) is Dictionary:
		state["party_altitudes"] = {}
	if not state.get("party_altitude_modes", null) is Dictionary:
		state["party_altitude_modes"] = {}
	var altitudes: Dictionary = state["party_altitudes"]
	for id in state.get("party_positions", {}):
		if not altitudes.has(id):
			var position_value: Variant = state["party_positions"][id]
			if position_value is Array:
				altitudes[id] = elevation_feet(state, coord(position_value))
		if not state["party_altitude_modes"].has(id):
			state["party_altitude_modes"][id] = "ground"


static func _resolve_aftermath_entry(area: Dictionary, character: Character) -> Dictionary:
	var outcome := LocalRoomAreas.resolve_aftermath_entry(area, character)
	if not outcome.is_empty():
		# The room has no reaction prompt. The existing null-context path settles
		# synchronously and retains concentration protection and source cleanup.
		SpellEncounterLifecycle._check_concentration_save(null, character, int(outcome.get("resolved", 0)))
	return outcome


static func resolve_area_entries(areas: Array, character: Character) -> Array[Dictionary]:
	var results: Array[Dictionary] = []
	if character == null:
		return results
	var resolved_tentacle_area_ids: Dictionary = {}
	for area in areas:
		if not area is Dictionary:
			continue
		var spell_id := str(area.get("spell_id", ""))
		var area_id := str(area.get("id", ""))
		if area.get("hazard_kind", "") in ["entry_damage", "trigger_damage"]:
			var hazard := _resolve_aftermath_entry(area, character)
			if not hazard.is_empty(): results.append(hazard)
		elif not character.is_alive: continue
		elif not SharedZones.room_hazard_spec(area).is_empty():
			var shared_outcome := SharedZones.resolve_room_hazard(area, character, "enter")
			if not shared_outcome.is_empty():
				results.append(shared_outcome)
		elif spell_id == "grease":
			if resolved_tentacle_area_ids.has(area_id):
				continue
			resolved_tentacle_area_ids[area_id] = true
			var grease_dc := int(area.get("save_dc", 0))
			var grease_save := character.saving_throw_test_to_dc("DEX", grease_dc)
			var grease_failed := not bool(grease_save.get("success", false))
			if grease_failed:
				CombatAction.apply_condition(character, "prone", 99)
			results.append({"spell_id": spell_id, "save_total": int(grease_save.get("total", 0)), "save_dc": grease_dc, "saved": not grease_failed, "condition": "prone" if grease_failed else ""})
		elif spell_id == "sleet_storm":
			var storm_dc := int(area.get("save_dc", 0))
			var storm_save := character.saving_throw_test_to_dc("DEX", storm_dc)
			var storm_failed := not bool(storm_save.get("success", false))
			if storm_failed:
				CombatAction.apply_condition(character, "prone", 99)
			results.append({"spell_id": spell_id, "save_total": int(storm_save.get("total", 0)), "save_dc": storm_dc, "saved": not storm_failed, "condition": "prone" if storm_failed else ""})
		elif spell_id == "moonbeam":
			results.append(_resolve_local_moonbeam_save(area, character))
		elif spell_id == "black_tentacles":
			if resolved_tentacle_area_ids.has(area_id):
				continue
			resolved_tentacle_area_ids[area_id] = true
			results.append(_resolve_black_tentacles_save(area, character))
		elif spell_id == "cloud_of_daggers":
			var damage_formula := str(area.get("damage_formula", "4d4"))
			var damage := Dice.parse_dice_string(damage_formula, {}, character)
			var damage_result := CombatAction.resolve_damage(character, damage, "slashing")
			results.append({"spell_id": spell_id, "damage": int(damage_result.get("resolved", 0)), "damage_formula": damage_formula})
		elif spell_id == "wall_of_fire":
			results.append(_resolve_wall_of_fire_room_damage(area, character))
	return results


static func end_local_turn(state: Dictionary, character: Character) -> Dictionary:
	if character != null and ContainmentRules.involved(state, "character", character.character_id): return failure("Internal occupants and occupied containers require release before changing location.")
	if character == null or not character.is_alive or CombatAction.is_incapacitated(character):
		return failure("That character cannot end a turn here.")
	var outcomes := end_turn_area_saves(state, character)
	var clocks := LocalRoomAreas.turn_clocks(state)
	var position := coord(state["party_positions"][character.character_id])
	var plane := PhysicalFactsRules.get_plane(character, {"plane": PhysicalFactsRules.get_plane(state)})
	outcomes.append_array(resolve_area_entries(LocalRoomAreas.turn_event(state, character.character_id, position, "end_turn", clocks, plane, "", altitude_feet(state, character.character_id)), character))
	# Exploration has an explicit End Turn control. Movement/campaign seconds do not reset it.
	state["area_turn_serial"] = int(state.get("area_turn_serial", 0)) + 1
	var actors: Dictionary = state.get("area_actor_turns", {})
	actors[character.character_id] = "room:%s:%d" % [state.get("id", ""), state.area_turn_serial]
	state["area_actor_turns"] = actors
	GroundHazardRules.start_turn(character)
	outcomes.append_array(resolve_area_entries(LocalRoomAreas.turn_event(state, character.character_id, position, "start_turn", {}, plane), character))
	var heat := resolve_surface_heat(state, character, coord(state["party_positions"][character.character_id]), altitude_feet(state, character.character_id))
	if not heat.is_empty(): outcomes.append(heat)
	return {"success": true, "seconds": 6, "message": "%s ends a turn." % character.character_name, "end_turn_outcomes": outcomes, "breath_turn_end": true}


static func advance_burning_objects(state: Dictionary, now_seconds: int) -> Array[String]:
	var messages: Array[String] = []
	for object_value in state.get("objects", []):
		if not object_value is Dictionary:
			continue
		var object: Dictionary = object_value
		if not bool(object.get("burning", false)) or int(object.get("hp", 1)) <= 0:
			continue
		# Legacy saves have no start time. Begin ticking from this visit rather than
		# guessing how long the object has already burned.
		if not object.has("burning_next_tick_seconds"):
			object["burning_next_tick_seconds"] = now_seconds + 6
			continue
		var next_tick := int(object.get("burning_next_tick_seconds", now_seconds + 6))
		while next_tick <= now_seconds and bool(object.get("burning", false)) and int(object.get("hp", 1)) > 0:
			var rolled_damage := Dice.roll(4)
			var damage := CombatObjectRules.apply_damage(object, rolled_damage, "fire")
			messages.append("%s takes %d Fire damage from burning." % [str(object.get("name", "The object")), damage])
			next_tick += 6
			object["burning_next_tick_seconds"] = next_tick
			if int(object.get("hp", 1)) <= 0:
				object["burning"] = false
				object.erase("burning_next_tick_seconds")
				messages.append("%s burns out." % str(object.get("name", "The object")))
			elif _room_fire_exposes(object):
				messages.append_array(_spread_room_object_fire(state, object, now_seconds))
	return messages


static func _spread_room_object_fire(state: Dictionary, source: Dictionary, now_seconds: int) -> Array[String]:
	var messages: Array[String] = []
	var source_position := coord(source.get("position", [9999, 9999]))
	for target_value in state.get("objects", []):
		if not target_value is Dictionary:
			continue
		var target: Dictionary = target_value
		if target == source or bool(target.get("burning", false)) or not CombatObjectRules.can_take_spell_damage(target) or not CombatObjectRules.is_flammable(target) or not _room_fire_exposes(target):
			continue
		if HexUtils.get_distance(source_position, coord(target.get("position", [9999, 9999]))) > 1:
			continue
		if CombatObjectRules.ignite(target):
			# A fire resolved after returning to the room spreads now; newly caught
			# objects begin their own six-second burn schedule from this tick.
			target["burning_next_tick_seconds"] = now_seconds + 6
			messages.append("%s catches fire from %s." % [str(target.get("name", "An object")), str(source.get("name", "nearby flames"))])
	return messages


static func _room_fire_exposes(object: Dictionary) -> bool:
	if not bool(object.get("fire_exposed", true)):
		return false
	return str(object.get("kind", "")) != "container" or bool(object.get("open", false))


static func end_turn_area_saves(state: Dictionary, character: Character) -> Array[Dictionary]:
	var outcomes: Array[Dictionary] = []
	if character == null or not character.is_alive or not state.get("party_positions", {}).has(character.character_id):
		return outcomes
	LocalRoomAreas.expire(state, int(GameManager.campaign_elapsed_seconds))
	var position := coord(state["party_positions"][character.character_id])
	var turn_index := int(floor(float(GameManager.campaign_elapsed_seconds) / 6.0))
	for area in state.get("areas", []):
		if not area is Dictionary or area.has("trigger_policies") or not LocalRoomAreas.contains(area, position):
			continue
		if not SharedZones.room_hazard_spec(area).is_empty():
			var shared_outcome := SharedZones.resolve_room_hazard(area, character, "end_turn")
			if not shared_outcome.is_empty():
				outcomes.append(shared_outcome)
			continue
		if str(area.get("spell_id", "")) not in ["cloud_of_daggers", "black_tentacles", "grease", "sleet_storm", "moonbeam", "wall_of_fire"]:
			continue
		var checked_turns: Dictionary = area.get("check_turn_by_character", {})
		var trigger_id := "%s:end" % character.character_id if str(area.get("spell_id", "")) == "wall_of_fire" else character.character_id
		if int(checked_turns.get(trigger_id, -1)) == turn_index:
			continue
		checked_turns[trigger_id] = turn_index
		area["check_turn_by_character"] = checked_turns
		if str(area.get("spell_id", "")) == "cloud_of_daggers":
			var damage_formula := str(area.get("damage_formula", "4d4"))
			var damage := Dice.parse_dice_string(damage_formula, {}, character)
			var damage_result := CombatAction.resolve_damage(character, damage, "slashing")
			outcomes.append({"spell_id": "cloud_of_daggers", "damage": int(damage_result.get("resolved", 0)), "damage_formula": damage_formula})
		elif str(area.get("spell_id", "")) == "black_tentacles":
			outcomes.append(_resolve_black_tentacles_save(area, character))
		elif str(area.get("spell_id", "")) == "moonbeam":
			outcomes.append(_resolve_local_moonbeam_save(area, character))
		elif str(area.get("spell_id", "")) == "grease":
			var grease_dc := int(area.get("save_dc", 0))
			var grease_save := character.saving_throw_test_to_dc("DEX", grease_dc)
			var grease_failed := not bool(grease_save.get("success", false))
			if grease_failed:
				CombatAction.apply_condition(character, "prone", 99)
			outcomes.append({"spell_id": "grease", "save_total": int(grease_save.get("total", 0)), "save_dc": grease_dc, "saved": not grease_failed, "condition": "prone" if grease_failed else ""})
		elif str(area.get("spell_id", "")) == "sleet_storm":
			var storm_dc := int(area.get("save_dc", 0))
			var storm_save := character.saving_throw_test_to_dc("DEX", storm_dc)
			var storm_failed := not bool(storm_save.get("success", false))
			if storm_failed:
				CombatAction.apply_condition(character, "prone", 99)
			outcomes.append({"spell_id": "sleet_storm", "save_total": int(storm_save.get("total", 0)), "save_dc": storm_dc, "saved": not storm_failed, "condition": "prone" if storm_failed else ""})
		else:
			outcomes.append(_resolve_wall_of_fire_room_damage(area, character))
	return outcomes


static func _resolve_wall_of_fire_room_damage(area: Dictionary, character: Character) -> Dictionary:
	var formula := str(area.get("damage_formula", "5d8"))
	var rolled := Dice.parse_dice_string(formula, {}, character)
	var damage := CombatAction.resolve_damage(character, rolled, "fire")
	return {"spell_id": "wall_of_fire", "damage": int(damage.get("resolved", 0)), "damage_formula": formula}


static func _resolve_local_moonbeam_save(area: Dictionary, character: Character) -> Dictionary:
	var dc := int(area.get("save_dc", 0))
	var save := character.saving_throw_test_to_dc("CON", dc)
	var failed := not bool(save.get("success", false))
	var damage_formula := str(area.get("damage_formula", "2d10"))
	var rolled_damage := Dice.parse_dice_string(damage_formula, {}, character)
	var damage_to_apply := rolled_damage if failed else int(floor(float(rolled_damage) / 2.0))
	var was_shaped := ActorProjectionRules.is_shape_shifted(character)
	var damage := CombatAction.resolve_damage(character, damage_to_apply, "radiant")
	var reverted := false
	var source_id := str(area.get("concentration_source_id", ""))
	if failed and was_shaped:
		ActorProjectionRules.end_shape(character)
		reverted = true
		if not source_id.is_empty():
			CombatAction.apply_condition(character, "moonbeam_shape_lock", 99, "%s:shape_lock" % source_id)
	return {"spell_id": "moonbeam", "save_total": int(save.get("total", 0)), "save_dc": dc, "saved": not failed, "damage": int(damage.get("resolved", 0)), "damage_formula": damage_formula, "shape_reverted": reverted}


static func escape_black_tentacles(state: Dictionary, character: Character) -> Dictionary:
	if character == null or not character.is_alive or CombatAction.is_incapacitated(character):
		return failure("That character cannot escape.")
	var position_value: Variant = state.get("party_positions", {}).get(character.character_id, null)
	if not position_value is Array or not character.has_condition("restrained"):
		return failure("That character is not Restrained here.")
	var position := coord(position_value)
	for area in state.get("areas", []):
		if not area is Dictionary or str(area.get("spell_id", "")) != "black_tentacles" or not LocalRoomAreas.contains(area, position):
			continue
		var source_id := str(area.get("concentration_source_id", ""))
		if source_id.is_empty() or not character.condition_sources.get("restrained", {}).has(source_id):
			continue
		var dc := int(area.get("save_dc", 0))
		var check := EventResolver.resolve_skill_check(character, {"ability": "STR", "skill": "Athletics", "context": "escaping Black Tentacles", "dc": dc})
		if bool(check.get("success", false)):
			CombatAction.remove_condition_source(character, source_id, ["restrained"])
		return {"success": true, "seconds": 6, "message": "%s %s the Athletics escape check (%d vs DC %d)." % [character.character_name, "escapes Black Tentacles" if check.get("success", false) else "remains Restrained", int(check.get("total", 0)), dc], "escape_check": check}
	return failure("No active Black Tentacles area is holding this character.")


static func escape_entangle(state: Dictionary, character: Character) -> Dictionary:
	if character == null or not character.is_alive or CombatAction.is_incapacitated(character):
		return failure("That character cannot escape.")
	if not character.has_condition("restrained"):
		return failure("That character is not Restrained here.")
	for area in state.get("areas", []):
		if not area is Dictionary or str(area.get("spell_id", "")) != "entangle":
			continue
		var source_id := str(area.get("concentration_source_id", ""))
		if source_id.is_empty() or not character.condition_sources.get("restrained", {}).has(source_id):
			continue
		var dc := int(area.get("save_dc", 0))
		var check := EventResolver.resolve_skill_check(character, {"ability": "STR", "skill": "Athletics", "context": "escaping Entangle", "dc": dc})
		if bool(check.get("success", false)):
			CombatAction.remove_condition_source(character, source_id, ["restrained"])
		return {"success": true, "seconds": 6, "message": "%s %s the Athletics escape check (%d vs DC %d)." % [character.character_name, "escapes Entangle" if check.get("success", false) else "remains Restrained", int(check.get("total", 0)), dc], "escape_check": check}
	return failure("No active Entangle area is holding this character.")


static func escape_nonmagical_restraint(character: Character) -> Dictionary:
	if character == null or not character.is_alive or not SourceBenefitRules.has_flag(character, "escape_nonmagical_restraints"):
		return failure("Freedom of Movement is required to escape a nonmagical restraint this way.")
	if not CombatAction.escape_nonmagical_restraint(character):
		return failure("No nonmagical restraint is holding this character.")
	return {"success": true, "seconds": 6, "message": "%s spends 5 feet of movement and escapes the nonmagical restraint." % character.character_name}


static func _resolve_black_tentacles_save(area: Dictionary, character: Character) -> Dictionary:
	var dc := int(area.get("save_dc", 0))
	var save := character.saving_throw_test_to_dc("STR", dc)
	var failed := not bool(save.get("success", false))
	var damage := 0
	var source_id := str(area.get("concentration_source_id", ""))
	if failed:
		damage = Dice.parse_dice_string("3d6", {}, character)
		CombatAction.resolve_damage(character, damage, "bludgeoning")
		CombatAction.apply_condition(character, "restrained", 99, source_id)
	else:
		CombatAction.remove_condition_source(character, source_id, ["restrained"])
	return {"spell_id": "black_tentacles", "save_total": int(save.get("total", 0)), "save_dc": dc, "saved": not failed, "damage": damage, "condition": "restrained" if failed and character.has_condition("restrained") else ""}


static func finish_strike(object: Dictionary, weapon: Dictionary, character: Character, result: Dictionary) -> Dictionary:
	if bool(result.get("refused", false)): return failure(str(result.get("message", "The attack is no longer available.")))
	var dealt := CombatObjectRules.apply_damage(object, int(result.get("damage", 0)), str(weapon.get("damage_type", "bludgeoning"))) if bool(result.get("hit", false)) else 0
	return {"success": true, "seconds": 6, "message": "%s strikes %s and deals %d damage%s." % [character.character_name, str(object["name"]), dealt, "; the barrier breaks" if int(object.get("hp", 1)) == 0 else ""], "damage": dealt, "hit": bool(result.get("hit", false))}

static func movable_load(object: Dictionary) -> bool:
	return object.get("kind", "") in ["loose", "container"] and object.get("fixed", true) == false and int(object.get("hp", 1)) > 0 and not bool(object.get("copy_destroyed", false)) and not bool(object.get("removed", false)) and object.get("tethers", {}).is_empty()


static func shift_load_error(state: Dictionary, actor: Character, object: Dictionary, from: Vector2i, to: Vector2i, operation: String, tool_id: String, party: Array) -> String:
	if actor == null or not actor.is_alive or CombatAction.is_incapacitated(actor): return "That character cannot move the load."
	var id := str(object.get("id", ""))
	if not is_same(get_object(state, id, actor), object) or not movable_load(object) or coord(object.position) != from:
		return "That load is no longer in place."
	if ContainmentRules.involved(state, "object", id) or not ContainmentRules.relation(state, "character", actor.character_id).is_empty():
		return "Release the contained occupants before handling the load."
	var position: Array = state.get("party_positions", {}).get(actor.character_id, [])
	if position.is_empty() or PhysicalFactsRules.get_plane(actor, state) != PhysicalFactsRules.get_plane(object, state):
		return "That load is out of reach."
	var origin := coord(position)
	var actor_size := PhysicalFactsRules.get_size(actor)
	var floor_feet := elevation_feet(state, from)
	if SummonArrivalRules.body_distance(from, origin, actor_size) != 1 or altitude_feet(state, actor.character_id) != floor_feet or int(object.get("altitude_feet", floor_feet)) != floor_feet:
		return "Stand next to the load on the same level."
	var size := PhysicalFactsRules.get_size(object)
	if size not in ["tiny", "small", "medium"]: return "Only loads with a known one-hex size can be moved here."
	var handling := CarryingRules.handling(actor, object, operation, tool_id)
	if not str(handling.error).is_empty(): return str(handling.error)
	if int(handling.speed_feet) < 5: return "That character cannot move the load 5 feet."
	var range_to_destination := SummonArrivalRules.body_distance(to, origin, actor_size)
	if HexUtils.get_distance(from, to) != 1 or range_to_destination == 0 or range_to_destination > (2 if operation == "push" else 1):
		return "Choose a neighboring space within reach."
	if not object_at(state, to).is_empty(): return "Another object occupies that space."
	var height_change := absi(floor_feet - elevation_feet(state, to))
	if height_change > (5 if operation == "lift" else 0) or requires_surface_traversal(surface_at(state, to)):
		return "The surface cannot receive that load."
	var placement := ContainmentRules.placement_state(state, party)
	var blocked := PlacementRules.legal_error(placement, from, to, size, 1, placement.reserved)
	placement._placement_grid.free()
	return blocked


static func shift_load(state: Dictionary, actor: Character, object: Dictionary, from: Vector2i, to: Vector2i, operation: String, tool_id: String, party: Array) -> Dictionary:
	var error := shift_load_error(state, actor, object, from, to, operation, tool_id, party)
	if not error.is_empty(): return failure(error)
	var floor_feet := elevation_feet(state, from)
	var destination_feet := elevation_feet(state, to)
	object.position = [to.x, to.y]
	if object.has("altitude_feet") or destination_feet != floor_feet:
		object["altitude_feet"] = destination_feet
	return {"success": true, "seconds": 6, "message": "%s moved %s 5 feet (%s)." % [actor.character_name, object.get("name", "the load"), operation]}


static func read_inscription(state: Dictionary, id: String, character: Character, int_check_total: int = -1) -> Dictionary:
	var object := get_object(state, id)
	if object.is_empty() or not object.has("inscription") or not object["inscription"] is Dictionary:
		return {"noticed": false, "understood": false, "text": "", "reason": "There is no writing on this object."}
	var touching := false
	var pos_val: Variant = state.get("party_positions", {}).get(character.character_id, null) if character != null else null
	if pos_val is Array and object.has("position"):
		touching = HexUtils.get_distance(coord(pos_val), coord(object["position"])) <= 1
	return CommunicationRules.read_written(character, object["inscription"], {"touching": touching, "int_check_total": int_check_total})


static func interact(state: Dictionary, id: String, action: String, character: Character, instance_id: String = "", check_context: Dictionary = {}) -> Dictionary:
	if ContainmentRules.involved(state, "object", id) or (character != null and not ContainmentRules.relation(state, "character", character.character_id).is_empty()): return failure("Internal interaction and occupied container changes require release support.")
	var object := get_object(state, id, character)
	if object.is_empty() or bool(object.get("removed", false)): return failure("Object is no longer here.")
	if character == null or not character.is_alive or CombatAction.is_incapacitated(character) or CombatAction.has_marker(character, "gaseous_movement"): return failure("That character cannot interact.")
	var origin: Vector2i = check_context.get("actor_position", coord(state.get("party_positions", {}).get(character.character_id, [-999, -999])))
	if HexUtils.get_distance(origin, coord(object["position"])) > 1: return failure("Move next to the object first.")
	if str(object.get("kind", "")) == "trap":
		if PhysicalFactsRules.get_plane(object, state) != PhysicalFactsRules.get_plane(character, state) or absi(altitude_feet(state, character.character_id) - elevation_feet(state, coord(object.position))) > 5:
			return failure("Move within reach of the trap.")
		if action == "disarm_trap": return PositionedTrapRules.disarm(object, character, instance_id, check_context)
		if action == "inspect": return {"success": true, "message": "%s (%s)." % [object.name, object.get("trap_state", "armed")]}
		return failure("Use the trap's own interaction.")
	spoken_messages.append_array(ObjectMarkRules.take_messages(object)) # Magic Mouth: touching the object sets it off.
	if action == "strike":
		var weapon := DataLoader.get_item(character.inventory.get_weapon())
		if weapon.is_empty(): return failure("Equip a weapon before striking the barrier.")
		if not CombatObjectRules.can_take_spell_damage(object): return failure("That object cannot be damaged here.")
		var target := CombatObjectRules.make_resolution_target(object)
		# Resolve the attack/weapon roll once; the object boundary then applies
		# its authored immunities, resistances and threshold once.
		target["damage_immunities"] = []
		target["damage_resistances"] = []
		target["damage_vulnerabilities"] = []
		var allow_choice := bool(check_context.get("allow_whole_damage_choice", false))
		if allow_choice: CombatAction.begin_room_weapon_turn()
		var result := CombatAction.resolve_weapon_attack(character, target, weapon, false, false, {"allow_whole_damage_choice": allow_choice})
		if result.has("whole_damage_request"):
			return {"success": true, "pending": true, "room_strike": {"object": object, "weapon": weapon, "actor": character, "attack": result}}
		return finish_strike(object, weapon, character, result)
	# Keep the old action entry points routed to the same validated room cast.
	if action in ["knock", "arcane_lock"]:
		if character.untrained_worn_armor(): return failure("You cannot cast spells while wearing armor you lack training in.")
		var cast_grid: HexGrid = check_context.get("grid")
		if cast_grid == null: return failure("Select the spell through the room object controls.")
		var casters: Array = check_context.get("participants", []).map(func(entry): return entry.get("character")).filter(func(member): return member is Character)
		if character not in casters: casters.append(character)
		return LocalRoomSharedSpells.cast_object(state, character, action, id, casters, cast_grid)
	var alarm_suffix := ""
	# Older saved door wards can also be reached through the combat Utilize route.
	if not check_context.has("local_ward_delivery") and action in OBJECT_TOUCH_ACTIONS:
		alarm_suffix = _alarm_alert_text(LocalRoomAreas.touch_object(state, character.character_id, id, int(GameManager.campaign_elapsed_seconds)))
	if action == "inspect":
		var environment := _environment_description(object)
		var lock_state := "unlocked"
		if CombatObjectRules.is_magical_locked(object):
			lock_state = "magically locked"
		elif object.get("locked", false):
			lock_state = "locked"
		var extras: Array[String] = []
		if object.get("barred", false): extras.append("barred")
		if object.get("stuck", false) or object.get("jammed", false): extras.append("stuck")
		if object.get("held", false): extras.append("held open")
		var extra_str := ("; " + ", ".join(extras)) if not extras.is_empty() else ""
		var result := {"success": true, "seconds": 0, "message": "%s — %s; %d/%d HP; %s, %s%s%s%s. %s" % [object["name"], RoomMeasurements.describe_object(object) + ("; " + RoomMeasurements.capacity_text(object) if str(object.get("kind", "")) == "container" else ""), object.get("hp", 1), object.get("max_hp", 1), "open" if object.get("open", false) else "closed", lock_state, extra_str, "; burning" if object.get("burning", false) else "", "; " + environment if not environment.is_empty() else "", object.get("description", "")]}
		if object.has("inscription") and object["inscription"] is Dictionary:
			var reading := read_inscription(state, id, character, int(check_context.get("int_check_total", -1)))
			result["inscription"] = reading
			if reading.get("understood", false):
				result["message"] += " Writing (%s): \"%s\"" % [str(reading.get("language", "")), str(reading.get("text", ""))]
			elif reading.get("noticed", false):
				result["message"] += " %s" % str(reading.get("reason", ""))
		return result
	match action:
		"speak_password":
			var lock: Variant = object.get("magical_lock")
			if not lock is Dictionary or not bool(lock.get("active", true)) or str(lock.get("password", "")).is_empty():
				return failure("This lock has no password.")
			if CombatPerception._has_condition(character, "silenced"): return failure("You cannot speak the password here.")
			if instance_id != lock.password: return failure("The lock stays shut.")
			var now := int(GameManager.campaign_elapsed_seconds)
			lock["suppressed_until"] = maxi(int(lock.get("suppressed_until", 0)), now + int(lock.get("password_seconds", 60)))
			return {"success": true, "seconds": 6, "message": "The password releases the magical lock for one minute."}
		"extinguish":
			if not CombatObjectRules.extinguish(object): return failure("This object is not burning.")
		"open", "close":
			if str(object.get("kind", "")) not in ["door", "container"]: return failure("This object cannot be opened." + alarm_suffix)
			if action == "open":
				if bool(object.get("barred", false)): return failure("It is barred." + alarm_suffix)
				if bool(object.get("stuck", false)) or bool(object.get("jammed", false)): return failure("It is stuck." + alarm_suffix)
				if CombatObjectRules.is_locked(object, int(GameManager.campaign_elapsed_seconds) if GameManager != null else 0, character.character_id if character != null else ""): return failure("It is locked." + alarm_suffix)
			object["open"] = action == "open"
		"close_unheld":
			if str(object.get("kind", "")) not in ["door", "container"]: return failure("This object cannot be closed." + alarm_suffix)
			if bool(object.get("held", false)): return failure("It is held open." + alarm_suffix)
			if not bool(object.get("open", false)): return failure("It is already closed." + alarm_suffix)
			object["open"] = false
		"bar":
			if str(object.get("kind", "")) not in ["door", "container"]: return failure("This object cannot be barred." + alarm_suffix)
			if bool(object.get("open", false)): return failure("Close it before barring." + alarm_suffix)
			if object.has("barrable") and not bool(object["barrable"]): return failure("This object cannot be barred." + alarm_suffix)
			CombatObjectRules.bar(object)
		"unbar":
			if not bool(object.get("barred", false)): return failure("It is not barred." + alarm_suffix)
			CombatObjectRules.unbar(object)
		"jam":
			if str(object.get("kind", "")) not in ["door", "container"]: return failure("This object cannot be jammed." + alarm_suffix)
			if bool(object.get("open", false)): return failure("Close it before jamming." + alarm_suffix)
			CombatObjectRules.jam(object)
		"unjam":
			if not bool(object.get("stuck", false)) and not bool(object.get("jammed", false)): return failure("It is not jammed." + alarm_suffix)
			CombatObjectRules.unjam(object)
		"force_open", "break_open":
			if str(object.get("kind", "")) not in ["door", "container"]: return failure("This object cannot be forced open." + alarm_suffix)
			if bool(object.get("open", false)): return failure("It is already open." + alarm_suffix)
			var now_sec := int(GameManager.campaign_elapsed_seconds) if GameManager != null else 0
			var magical: Variant = object.get("magical_lock")
			if magical is Dictionary and magical.has("password_seconds") and CombatObjectRules.is_magical_locked(object, now_sec):
				return failure("The magical lock holds. You can strike the object to break it." + alarm_suffix)
			var break_dc := CombatObjectRules.effective_break_dc(object, now_sec)
			var break_check := EventResolver.resolve_skill_check(character, {"ability": "STR", "skill": "Athletics", "context": "forcing_door", "purpose": "leverage", "dc": break_dc}, {}, check_context)
			if not bool(break_check.get("success", false)):
				return {"success": false, "seconds": 6, "check": break_check, "message": "Forcing check %d vs DC %d: still holds." % [int(break_check.get("total", 0)), break_dc] + alarm_suffix}
			object["open"] = true
			object["stuck"] = false
			object["jammed"] = false
			object["barred"] = false
			object["locked"] = false
			if object.get("magical_lock") is Dictionary and not object.magical_lock.has("password_seconds"):
				object["magical_lock"]["active"] = false
			return {"success": true, "seconds": 6, "check": break_check, "message": "%s forces %s open!" % [character.character_name, str(object["name"])] + alarm_suffix}
		"unlock", "lock":
			if not bool(object.get("lockable", false)): return failure("There is no lock." + alarm_suffix)
			if action == "lock" and bool(object.get("open", false)): return failure("Close it before locking." + alarm_suffix)
			if not character.inventory.has_item(str(object.get("key_id", ""))): return failure("The matching key must be in your backpack." + alarm_suffix)
			object["locked"] = action == "lock"
		"pick_lock", "pry", "seal":
			# CXM-32: an exact owned tool copy's task does the work; owning the tool is not proficiency.
			var now_sec := int(GameManager.campaign_elapsed_seconds) if GameManager != null else 0
			if str(object.get("kind", "")) not in ["door", "container"]: return failure("That object has no lock or lid to work on." + alarm_suffix)
			if action == "seal":
				if bool(object.get("open", false)): return failure("Close it before sealing it." + alarm_suffix)
				if bool(object.get("stuck", false)) or bool(object.get("jammed", false)): return failure("It is already sealed shut." + alarm_suffix)
			elif not CombatObjectRules.is_locked(object, now_sec) or bool(object.get("open", false)): return failure("It is already unlocked." + alarm_suffix)
			var magical: Variant = object.get("magical_lock")
			if action != "seal" and magical is Dictionary and magical.has("password_seconds") and CombatObjectRules.is_magical_locked(object, now_sec):
				return failure("The magical lock holds against tools." + alarm_suffix)
			var options := ToolRules.operation_options(character, action)
			if options.is_empty(): return failure({"pick_lock": "You need Thieves' Tools to pick a lock.", "pry": "You need Carpenter's or Smith's Tools to pry it open.", "seal": "You need Carpenter's Tools to seal it."}[action] + alarm_suffix)
			var chosen: Dictionary = options[0]
			if not instance_id.is_empty():
				var picked := options.filter(func(o): return str(o.instance_id) == instance_id)
				if picked.is_empty(): return failure("That tool copy can't do that." + alarm_suffix)
				chosen = picked[0]
			var refused := ToolRules.attempt_error(character, str(chosen.instance_id), str(chosen.task_id))
			if not refused.is_empty(): return failure(refused + alarm_suffix)
			var task := ToolRules.task(str(chosen.item_id), str(chosen.task_id))
			# The object's own authored DC wins; otherwise the tool's listed DC. Arcane Lock adds its bonus.
			var dc_key: String = {"pick_lock": "lock_dc", "pry": "pry_dc", "seal": "seal_dc"}[action]
			var task_dc := int(object.get(dc_key, int(task.dc)))
			if action != "seal" and CombatObjectRules.is_magical_locked(object, now_sec):
				task_dc += int(object["magical_lock"].get("dc_bonus", 10)) if object.get("magical_lock") is Dictionary else 10
			var tool_context := check_context.duplicate()
			var check := ToolRules.roll(character, str(chosen.instance_id), str(chosen.task_id), task_dc, tool_context) if action != "pry" else _leverage_roll(character, chosen, task_dc, tool_context)
			var label := str(task.name)
			if not bool(check.success): return {"success": false, "seconds": 6, "check": check, "message": "%s %d vs DC %d: it holds." % [label, int(check.total), int(check.dc)] + alarm_suffix}
			match action:
				"seal":
					CombatObjectRules.jam(object)
				_:
					object["locked"] = false
					if object.get("magical_lock") is Dictionary and not object.magical_lock.has("password_seconds"):
						object["magical_lock"]["active"] = false
					if action == "pry": object["open"] = true
			return {"success": true, "seconds": 6, "check": check, "message": "%s: %s %d vs DC %d — done." % [object["name"], label, int(check.total), int(check.dc)] + alarm_suffix}
		"take":
			if str(object.get("kind", "")) == "loose" and bool(object.get("fixed", false)): return failure("Detach the object before picking it up.")
			if str(object.get("kind", "")) == "container" and not bool(object.get("open", false)): return failure("Open the container first.")
			var contents: Array = object.get("contents", [])
			var selected := -1
			for index in contents.size():
				if str(contents[index]["instance_id"]) == instance_id: selected = index; break
			if selected < 0: return failure("Select an item that is still here.")
			var record: Dictionary = contents[selected].duplicate(true)
			if str(object.get("kind", "")) == "loose":
				record["state"]["combat_object_hp"] = int(object.get("hp", 1))
				record["state"]["physical"] = {"room_id": state["id"], "object_id": object["id"]}
				for field in ["material", "size", "weight_lb", "fixed", "hp", "max_hp"]:
					if field == "weight_lb" and QuantityRules.has_measured(record): continue
					if object.has(field): record["state"]["physical"][field] = object[field]
				record["state"]["physical"] = RoomMeasurements.known_fields(record["state"]["physical"], str(record.get("definition_id", ""))) # S-032
			var load_error := CarryingRules.carry_error(character, record)
			if not load_error.is_empty(): return failure(load_error)
			if not character.inventory.receive_instance(record): return failure("Your backpack is full or that item cannot be received.")
			contents.remove_at(selected)
			if str(object.get("kind", "")) == "loose" and contents.is_empty(): object["removed"] = true
		"put":
			if str(object.get("kind", "")) != "container" or not bool(object.get("open", false)): return failure("Choose an open container.")
			var capacity_error := RoomMeasurements.put_error(object) # S-032/S-196 Batch 078
			if not capacity_error.is_empty(): return failure(capacity_error)
			if LightSourceRules.is_lit(character.inventory.get_instance(instance_id)): return failure("Extinguish that light source before stowing it in a container.")
			var record := character.inventory.remove_exact(instance_id, "stow")
			if record.is_empty(): return failure("Select an item from your backpack.")
			object["contents"].append(record)
		_:
			return failure("That interaction is unsupported.")
	var message := "%s: %s." % [object["name"], action.replace("_", " ")]
	message += alarm_suffix
	return {"success": true, "seconds": 6, "message": message}


## Prying is a STR tool check where a Crowbar's leverage applies (SRD: Crowbar grants Advantage).
static func _leverage_roll(character: Character, chosen: Dictionary, dc: int, context: Dictionary) -> Dictionary:
	var item_id := str(chosen.item_id)
	var data := ToolRules.check_data(item_id, ToolRules.task(item_id, str(chosen.task_id)), dc, str(chosen.instance_id))
	data["purpose"] = "leverage"
	var check := EventResolver.resolve_skill_check(character, data, {}, context)
	check["tool_item_id"] = item_id
	check["tool_instance_id"] = str(chosen.instance_id)
	check["tool_task_id"] = str(chosen.task_id)
	return check

static func fire_bolt_object(state: Dictionary, id: String, character: Character, grid: HexGrid) -> Dictionary:
	if ContainmentRules.involved(state, "object", id) or (character != null and not ContainmentRules.relation(state, "character", character.character_id).is_empty()): return failure("Internal targeting and occupied-container damage are unavailable.")
	var spell := DataLoader.get_spell("fire_bolt")
	var caster_error := _room_spell_caster_error(character, spell)
	if not caster_error.is_empty(): return failure(caster_error)
	var object := get_object(state, id, character)
	if not CombatObjectRules.can_take_spell_damage(object): return failure("Choose an unattended nonmagical object.")
	var origin := coord(state.get("party_positions", {}).get(character.character_id, [-999, -999]))
	var position := coord(object["position"])
	if not Targeting.is_in_range(origin, position, int(spell.get("range", 24))) or not Targeting.has_line_of_sight(origin, position, grid): return failure("Choose an object within range and an unobstructed path.")
	var target := CombatObjectRules.make_resolution_target(object)
	target["damage_immunities"] = []
	target["damage_resistances"] = []
	target["damage_vulnerabilities"] = []
	var result := CombatAction.resolve_spell(character, target, spell, false, {}, [], 0, HexUtils.get_distance(origin, position) * 5)
	var hit := bool(result.get("hit", false))
	var dealt := CombatObjectRules.apply_damage(object, int(result.get("damage", 0)), "fire") if hit else 0
	var ignited := hit and CombatObjectRules.ignite(object)
	return {"success": true, "seconds": 6, "damage": dealt, "hit": hit, "ignited": ignited, "message": "%s casts Fire Bolt at %s: %s%s." % [character.character_name, str(object["name"]), "%d Fire damage" % dealt if hit else "miss", "; catches fire" if ignited else ""]}


static func start_alarm(state: Dictionary, id: String, alert_mode: String, caster: Character, party: Array, grid: HexGrid, spell: Dictionary, ritual: bool, permitted: Array = []) -> Dictionary:
	var door := get_object(state, id, caster)
	var check := func() -> String: return _alarm_target_error(state, door, alert_mode, id)
	var error := str(check.call())
	if not error.is_empty(): return failure(error)
	return RoomTimedCast.start(state, caster, spell, [door], grid,
		func(_targets, _slot): return cast_alarm(state, id, alert_mode, caster, party, ritual, true, permitted, spell), check, ritual)


static func _alarm_target_error(state: Dictionary, door: Dictionary, alert_mode: String, id: String) -> String:
	if door.is_empty() or bool(door.get("removed", false)) or str(door.get("kind", "")) != "door":
		return "Alarm can be placed on a door in this room."
	if alert_mode not in ["audible", "mental"]: return "Choose an audible or mental Alarm."
	for area in state.get("areas", []):
		if LocalRoomAreas.is_alarm(area) and str(area.get("warded_object_id", "")) == id and int(area.get("expires_at_seconds", 0)) > GameManager.campaign_elapsed_seconds:
			return "This door already has an active Alarm."
	return ""


static func cast_alarm(state: Dictionary, id: String, alert_mode: String, character: Character, party: Array, ritual: bool = false, paid_timed_cast := false, permitted: Array = [], definition: Dictionary = {}) -> Dictionary:
	var door := get_object(state, id, character)
	var target_error := _alarm_target_error(state, door, alert_mode, id)
	if not target_error.is_empty(): return failure(target_error)
	if character == null or not character.is_alive or CombatAction.is_incapacitated(character): return failure("That character cannot cast a spell.")
	var spell := definition if not definition.is_empty() else DataLoader.get_spell("alarm")
	var delivery: Dictionary = spell.get("room_effect", {})
	if permitted.size() > 4 or permitted.any(func(id): return not party.any(func(member): return member is Character and member.character_id == id)):
		return failure("Choose permitted party members.")
	var caster_error := _room_spell_caster_error(character, spell, ritual and paid_timed_cast)
	if not caster_error.is_empty(): return failure(caster_error)
	var origin := coord(state.get("party_positions", {}).get(character.character_id, [-999, -999]))
	var center := coord(door["position"])
	if HexUtils.get_distance(origin, center) > CombatAction.spell_range_in_hexes(spell, character.level):
		return failure("Choose a door within Alarm's range.")
	if ritual and not bool(spell.get("ritual", false)): return failure("Alarm cannot be cast as a ritual.")
	var spent: Dictionary = {}
	if not ritual and not paid_timed_cast:
		spent = CombatAction.spend_spell_slot(character, spell)
		if not spent.get("success", false): return failure(str(spent.get("message", "No level 1 spell slot remains.")))
	var ignored: Array[String] = []
	var permits := permitted if not definition.is_empty() else party.map(func(member): return member.character_id)
	for id_value in permits:
		var member_id := str(id_value)
		if member_id not in ignored: ignored.append(member_id)
	var duration := int(spell.get("duration_seconds", 0))
	var added := LocalRoomAreas.add(state, str(spell.id), character.character_id, center, 2 if definition.is_empty() else 0, duration, 1000, {
		"object_alarm": true,
		"plane": PhysicalFactsRules.get_plane(door, state),
		"alert_mode": alert_mode,
		"caster_name": character.character_name,
		"warded_object_id": id,
		"ignored_character_ids": ignored,
		"audible_duration_seconds": int(delivery.get("audible_duration_seconds", 10)),
		"audible_radius_feet": int(delivery.get("audible_radius_feet", 60)),
		"mental_range_feet": int(delivery.get("mental_range_feet", 5280)),
		"mental_wakes_if_asleep": true,
	})
	if not added.get("success", false): return failure(str(added.get("message", "The ward could not be placed.")))
	if not paid_timed_cast and not ritual and not bool(spent.get("slot_recalled", false)):
		WardRules.on_slot_spell_cast(character, spell, int(spent.get("slot_level", 1)))
	var seconds := 0 if paid_timed_cast else ClassProgression._spell_casting_time_seconds(spell) + (600 if ritual else 0)
	return {"success": true, "seconds": seconds, "message": "%s sets an %s Alarm on %s for eight hours%s." % [character.character_name, alert_mode, door.get("name", "the door"), " as a ritual" if ritual else ""]}


static func purify_food_and_drink(state: Dictionary, id: String, character: Character) -> Dictionary:
	var center_object := get_object(state, id, character)
	if center_object.is_empty() or bool(center_object.get("removed", false)):
		return failure("That food or drink is no longer here.")
	if character == null or not character.is_alive or CombatAction.is_incapacitated(character):
		return failure("That character cannot cast a spell.")
	var spell := LocalRoomSpellEffects.first_known(character, "supply_object")
	if spell.is_empty(): return failure("You don't know a spell that purifies food and drink.")
	var caster_error := _room_spell_caster_error(character, spell)
	if not caster_error.is_empty(): return failure(caster_error)
	var origin := coord(state.get("party_positions", {}).get(character.character_id, [-999, -999]))
	var center := coord(center_object["position"])
	if HexUtils.get_distance(origin, center) > CombatAction.spell_range_in_hexes(spell, character.level):
		return failure("Choose a point within Purify Food and Drink's range.")
	var radius_hexes := int(ceil(float(spell.get("area_radius_feet", 5)) / 5.0))
	var affected: Array[Dictionary] = []
	for object in state.get("objects", []):
		if bool(object.get("removed", false)) or bool(object.get("magical", false)) or not bool(object.get("food_or_drink", false)):
			continue
		if HexUtils.get_distance(center, coord(object["position"])) > radius_hexes:
			continue
		var contamination: Array = object.get("contamination", [])
		if contamination.any(func(kind): return str(kind) in spell.get("removes", [])):
			affected.append(object)
	if affected.is_empty():
		return failure("There is no contaminated nonmagical food or drink in that area.")
	var spent := CombatAction.spend_spell_slot(character, spell)
	if not spent.get("success", false):
		return failure(str(spent.get("message", "No level 1 spell slot remains.")))
	var names: Array[String] = []
	for object in affected:
		var remaining: Array = []
		for kind in object.get("contamination", []):
			if str(kind) not in spell.get("removes", []):
				remaining.append(kind)
		object["contamination"] = remaining
		if "disease" in spell.get("removes", []) and not "disease" in remaining:
			object["contamination_sources"] = []
		names.append(str(object.get("name", "Food or drink")))
	return {"success": true, "seconds": 6, "message": "Purify Food and Drink clears poison and disease from %s." % ", ".join(names)}


## Food past its spoil time is gone; water and unmarked food are untouched.
static func spoil_food(state: Dictionary) -> int:
	var now := int(GameManager.campaign_elapsed_seconds)
	var spoiled := 0
	for object in state.get("objects", []):
		if object.has("food_spoils_at_seconds") and now >= int(object["food_spoils_at_seconds"]) and float(object.get("food_servings", 0.0)) > 0.0:
			object["food_servings"] = 0
			spoiled += 1
	return spoiled


static func create_or_destroy_water(state: Dictionary, id: String, mode: String, character: Character) -> Dictionary:
	var container := get_object(state, id, character)
	if container.is_empty() or bool(container.get("removed", false)):
		return failure("That water container is no longer here.")
	if mode not in ["create", "destroy"] or str(container.get("kind", "")) != "container" or not bool(container.get("food_or_drink", false)) or bool(container.get("magical", false)):
		return failure("Choose an eligible nonmagical water container.")
	if not bool(container.get("open", false)):
		return failure("The container must be open.")
	if character == null or not character.is_alive or CombatAction.is_incapacitated(character):
		return failure("That character cannot cast a spell.")
	var spell := LocalRoomSpellEffects.first_known(character, "water_object")
	if spell.is_empty(): return failure("You don't know a spell that shapes water.")
	var caster_error := _room_spell_caster_error(character, spell)
	if not caster_error.is_empty(): return failure(caster_error.replace("Purify Food and Drink", "Create or Destroy Water"))
	var origin := coord(state.get("party_positions", {}).get(character.character_id, [-999, -999]))
	if HexUtils.get_distance(origin, coord(container["position"])) > CombatAction.spell_range_in_hexes(spell, character.level):
		return failure("Choose a container within Create or Destroy Water's range.")
	var water_before := float(container.get("water_gallons", 0.0))
	var capacity := float(container.get("capacity_gallons", 0.0))
	var base_change := minf(10.0, capacity - water_before) if mode == "create" else minf(10.0, water_before)
	if base_change <= 0:
		return failure("There is no capacity for more water." if mode == "create" else "The container has no water to destroy.")
	var spent := CombatAction.spend_spell_slot(character, spell)
	if not spent.get("success", false):
		return failure(str(spent.get("message", "No level 1 spell slot remains.")))
	var maximum_change := float(10 + 10 * maxi(0, int(spent.get("slot_level", 1)) - 1))
	var changed := minf(maximum_change, capacity - water_before) if mode == "create" else minf(maximum_change, water_before)
	container["water_gallons"] = water_before + changed if mode == "create" else water_before - changed
	var verb := "creates" if mode == "create" else "destroys"
	return {"success": true, "seconds": 6, "message": "Create or Destroy Water %s %s gallons in %s." % [verb, _quantity_text(changed), container.get("name", "the container")]}


static func create_or_destroy_water_area(state: Dictionary, mode: String, center: Vector2i, character: Character, party: Array) -> Dictionary:
	if mode not in ["rain", "clear_fog"]:
		return failure("Choose rain or fog removal.")
	if not _room_contains(state, center):
		return failure("Choose an area inside the local room.")
	if character == null or not character.is_alive or CombatAction.is_incapacitated(character):
		return failure("That character cannot cast a spell.")
	var spell := LocalRoomSpellEffects.first_known(character, "water_object")
	if spell.is_empty(): return failure("You don't know a spell that shapes water.")
	var caster_error := _room_spell_caster_error(character, spell)
	if not caster_error.is_empty(): return failure(caster_error.replace("Purify Food and Drink", "Create or Destroy Water"))
	var origin_value: Variant = state.get("party_positions", {}).get(character.character_id, null)
	if not origin_value is Array:
		return failure("The caster must be in the local room.")
	var origin := coord(origin_value)
	if HexUtils.get_distance(origin, center) > CombatAction.spell_range_in_hexes(spell, character.level):
		return failure("Choose a cube within Create or Destroy Water's range.")
	var spent := CombatAction.spend_spell_slot(character, spell)
	if not spent.get("success", false):
		return failure(str(spent.get("message", "No level 1 spell slot remains.")))
	var slot_level := int(spent.get("slot_level", 1))
	var cube_radius := _water_cube_radius(slot_level)
	var changed := 0
	if mode == "rain":
		for object_value in state.get("objects", []):
			if not object_value is Dictionary:
				continue
			var object: Dictionary = object_value
			if bool(object.get("removed", false)) or not _rain_exposes(object):
				continue
			if HexUtils.get_distance(center, coord(object.get("position", [9999, 9999]))) > cube_radius:
				continue
			if bool(object.get("burning", false)) and CombatObjectRules.extinguish(object):
				changed += 1
			var obj_contents: Variant = object.get("contents", [])
			if obj_contents is Array:
				for c_idx in obj_contents.size():
					if not obj_contents[c_idx] is Dictionary:
						continue
					var rec: Dictionary = obj_contents[c_idx]
					var rec_ls := LightSourceRules.policy(str(rec.get("definition_id", "")))
					if rec_ls.is_empty() or not bool(rec.get("state", {}).get("light_source_lit", false)) or bool(rec_ls.get("enclosed", LightSourceRules.uses_external_fuel(rec_ls))):
						continue
					var doused: Dictionary = rec.duplicate(true)
					var doused_state: Dictionary = doused.get("state", {}).duplicate(true)
					doused_state["light_source_lit"] = false
					doused["state"] = doused_state
					obj_contents[c_idx] = doused
					changed += 1
		for target in party:
			if not target is Character:
				continue
			var target_position: Variant = state.get("party_positions", {}).get(target.character_id, null)
			if not target_position is Array or HexUtils.get_distance(center, coord(target_position)) > cube_radius:
				continue
			for record in target.inventory.owned_instances():
				var ls := LightSourceRules.policy(str(record.get("definition_id", "")))
				if ls.is_empty() or not bool(record.get("state", {}).get("light_source_lit", false)) or bool(ls.get("enclosed", LightSourceRules.uses_external_fuel(ls))):
					continue
				var extinguished: Dictionary = record.duplicate(true)
				var item_state: Dictionary = extinguished.get("state", {}).duplicate(true)
				item_state["light_source_lit"] = false
				extinguished["state"] = item_state
				if target.inventory.update_instance(extinguished):
					changed += 1
		var rain_message := "Rain falls in the %d-hex cube" % cube_radius
		if changed > 0:
			rain_message += " and extinguishes %d exposed flame%s" % [changed, "" if changed == 1 else "s"]
		else:
			rain_message += "; there are no modeled exposed flames to extinguish"
		return {"success": true, "seconds": 6, "slot_level": slot_level, "area_radius_hexes": cube_radius, "message": rain_message + "."}
	var cube_cells: Dictionary = {}
	for cell in state.get("cells", []):
		var position := coord(cell)
		if HexUtils.get_distance(center, position) <= cube_radius:
			cube_cells[position] = true
	var cleared_clouds := 0
	for area_value in state.get("areas", []).duplicate():
		if not area_value is Dictionary or str(area_value.get("spell_id", "")) != "fog_cloud":
			continue
		var area: Dictionary = area_value
		var cloud_center := coord(area.get("center", [0, 0]))
		var cloud_cells: Array[Vector2i] = []
		if area.has("footprint"):
			for cell in area.get("footprint", []):
				cloud_cells.append(coord(cell))
		else:
			for cell in state.get("cells", []):
				var position := coord(cell)
				if HexUtils.get_distance(cloud_center, position) <= int(area.get("radius_hexes", 0)):
					cloud_cells.append(position)
		var remaining_cloud_cells: Array[Vector2i] = []
		for cloud_cell in cloud_cells:
			if not cube_cells.has(cloud_cell):
				remaining_cloud_cells.append(cloud_cell)
		if remaining_cloud_cells.size() == cloud_cells.size():
			continue
		cleared_clouds += 1
		var caster_id := str(area.get("caster_id", ""))
		var source_id := str(area.get("concentration_source_id", ""))
		if remaining_cloud_cells.is_empty():
			LocalRoomAreas.remove_concentration(state, caster_id, "fog_cloud", source_id)
			var fog_caster := _party_character(party, caster_id)
			if fog_caster != null and str(fog_caster.concentrating_on.get("fog_cloud_source_id", "")) == source_id:
				SpellEffects.end_concentration(fog_caster, party)
		else:
			var footprint: Array = []
			for cloud_cell in remaining_cloud_cells:
				footprint.append([cloud_cell.x, cloud_cell.y])
			area["footprint"] = footprint
	var fog_message := "Create or Destroy Water removes fog from the %d-hex cube" % cube_radius
	if cleared_clouds == 0:
		fog_message += "; no Fog Cloud was affected"
	else:
		fog_message += " and affects %d Fog Cloud area%s" % [cleared_clouds, "" if cleared_clouds == 1 else "s"]
	return {"success": true, "seconds": 6, "slot_level": slot_level, "area_radius_hexes": cube_radius, "message": fog_message + "."}


static func _water_cube_radius(slot_level: int) -> int:
	var cube_side_feet := 30 + 5 * maxi(0, slot_level - 1)
	return int(ceil(float(cube_side_feet - 5) / 10.0))


static func _rain_exposes(object: Dictionary) -> bool:
	if not bool(object.get("rain_exposed", true)):
		return false
	return str(object.get("kind", "")) != "container" or bool(object.get("open", false))


static func _room_contains(state: Dictionary, position: Vector2i) -> bool:
	for cell in state.get("cells", []):
		if coord(cell) == position:
			return true
	return false


static func _party_character(party: Array, character_id: String) -> Character:
	for character in party:
		if character is Character and character.character_id == character_id:
			return character
	return null


static func eat_food(state: Dictionary, id: String, character: Character, pounds: float = 1.0) -> Dictionary:
	var object := get_object(state, id, character)
	if object.is_empty() or bool(object.get("removed", false)) or not bool(object.get("food_or_drink", false)) or bool(object.get("magical", false)):
		return failure("Choose present, nonmagical food.")
	if not object.get("contamination", []).is_empty(): return failure("The food is contaminated; purify it first.")
	spoil_food(state)
	if float(object.get("food_servings", 0.0)) <= 0.0: return failure("The food has spoiled." if object.has("food_spoils_at_seconds") else "There is no food remaining.")
	if character == null or not character.is_alive or CombatAction.is_incapacitated(character): return failure("That character cannot eat now.")
	if HexUtils.get_distance(coord(state.get("party_positions", {}).get(character.character_id, [-999, -999])), coord(object["position"])) > 1: return failure("Move next to the food first.")
	var consumed := minf(maxf(0.0, pounds), float(object.get("food_servings", 0.0)))
	if consumed <= 0.0: return failure("Choose a positive amount of food.")
	object["food_servings"] = maxf(0.0, float(object.get("food_servings", 0.0)) - consumed)
	character.record_food_intake(consumed)
	return {"success": true, "seconds": 6, "message": "%s eats %s lb of food." % [character.character_name, _quantity_text(consumed)]}


static func drink_water(state: Dictionary, id: String, character: Character, gallons: float = 1.0) -> Dictionary:
	var object := get_object(state, id, character)
	if object.is_empty() or bool(object.get("removed", false)) or not bool(object.get("food_or_drink", false)) or bool(object.get("magical", false)):
		return failure("Choose a present, nonmagical water source.")
	var contamination: Array = object.get("contamination", [])
	var contamination_sources: Array = object.get("contamination_sources", [])
	var has_sight_rot := "disease" in contamination and "sight_rot" in contamination_sources and float(object.get("water_gallons", 0.0)) > 0.0
	if not contamination.is_empty() and not has_sight_rot: return failure("The water is contaminated; purify it first.")
	if float(object.get("water_gallons", 0.0)) <= 0.0: return failure("There is no water remaining.")
	if character == null or not character.is_alive or CombatAction.is_incapacitated(character): return failure("That character cannot drink now.")
	if HexUtils.get_distance(coord(state.get("party_positions", {}).get(character.character_id, [-999, -999])), coord(object["position"])) > 1: return failure("Move next to the water first.")
	var consumed := minf(maxf(0.0, gallons), float(object.get("water_gallons", 0.0)))
	if consumed <= 0.0: return failure("Choose a positive amount of water.")
	object["water_gallons"] = maxf(0.0, float(object.get("water_gallons", 0.0)) - consumed)
	character.record_water_intake(consumed)
	var message := "%s drinks %s gallon%s of water." % [character.character_name, _quantity_text(consumed), "" if is_equal_approx(consumed, 1.0) else "s"]
	var exposure := _expose_sight_rot(character) if has_sight_rot else {"exposed": false}
	if bool(exposure.get("exposed", false)):
		if bool(exposure.get("infected", false)):
			message += " The Sight Rot takes hold; %s is Blinded until the contagion ends." % character.character_name
		else:
			message += " %s resists the Sight Rot." % character.character_name
	return {"success": true, "seconds": 6, "message": message, "disease_exposure": exposure}


static func _expose_sight_rot(character: Character) -> Dictionary:
	var creature_type := character.get_creature_type().to_lower()
	if creature_type not in ["beast", "humanoid"]:
		return {"exposed": false, "immune_by_type": true}
	if character.saving_throw_to_dc("CON", 15) >= 15:
		return {"exposed": true, "infected": false, "save_dc": 15}
	if not CombatAction.is_immune_to_condition(character, "blinded"):
		var sources: Dictionary = character.condition_sources.get("blinded", {})
		if sources.is_empty() and int(character.conditions.get("blinded", 0)) > 0:
			sources["ordinary"] = int(character.conditions["blinded"])
		sources["disease:sight_rot"] = -1
		character.condition_sources["blinded"] = sources
		character.conditions["blinded"] = int(sources.values().max())
	return {"exposed": true, "infected": true, "disease": "sight_rot", "save_dc": 15}


static func eat_goodberry(casters: Array, character: Character) -> Dictionary:
	if character == null or not character.is_alive or CombatAction.is_incapacitated(character): return failure("That character cannot eat now.")
	if SpellEffects.goodberry_count_for_party(casters) < 1 or not SpellEffects.consume_goodberry_from_party(casters): return failure("No Goodberries are available.")
	character.add_nourishment()
	var healing := character.heal(1)
	return {"success": true, "seconds": 6, "message": "%s eats a Goodberry, regains %d HP, and is nourished for a day." % [character.character_name, healing]}


static func prestidigitation(state: Dictionary, id: String, mode: String, character: Character) -> Dictionary:
	var object := get_object(state, id, character)
	if object.is_empty() or bool(object.get("removed", false)) or bool(object.get("magical", false)):
		return failure("Choose a present, nonmagical object.")
	if mode not in ["clean", "soil", "warm", "cool"]:
		return failure("That Prestidigitation mode is unsupported.")
	if mode in ["clean", "soil"] and float(object.get("volume_cubic_feet", 1001.0)) > 1.0:
		return failure("Cleaning or soiling requires an object no larger than 1 cubic foot.")
	var trick_id := SpellCastMarkers.known_marker_spell(character, "minor_trick")
	if trick_id.is_empty(): return failure("You don't know a spell that does that.")
	var spell := DataLoader.get_spell(trick_id)
	var caster_error := _room_spell_caster_error(character, spell)
	if not caster_error.is_empty(): return failure(caster_error)
	var origin := coord(state.get("party_positions", {}).get(character.character_id, [-999, -999]))
	if HexUtils.get_distance(origin, coord(object["position"])) > CombatAction.spell_range_in_hexes(spell, character.level):
		return failure("Choose an object within Prestidigitation's range.")
	match mode:
		"clean": object["dirty"] = false
		"soil": object["dirty"] = true
		"warm", "cool": object["temperature_effect"] = {"mode": mode, "expires_at": int(GameManager.campaign_elapsed_seconds) + 3600}
	var message := "%s %s%s." % [str(object.get("name", "The object")), mode, " for one hour" if mode in ["warm", "cool"] else ""]
	return {"success": true, "seconds": 6, "message": message}


static func cast_movement_spell(state: Dictionary, spell_id: String, character: Character, party: Array) -> Dictionary:
	var spell := DataLoader.get_spell(spell_id)
	var declared_modes := SourceBenefitRules.spell_movement_modes(spell)
	if declared_modes.is_empty():
		return failure("That movement spell is not supported in local rooms.")
	var caster_error := _room_spell_caster_error(character, spell)
	if not caster_error.is_empty(): return failure(caster_error)
	_ensure_party_altitudes(state)
	var is_levitate := bool(declared_modes.get("levitate", false))
	var is_fly := int(declared_modes.get("fly_feet", 0)) > 0 or bool(declared_modes.get("fly_equal_speed", false))
	if is_levitate:
		var position_value: Variant = state.get("party_positions", {}).get(character.character_id, null)
		if not position_value is Array: return failure("The character must be in the local room to Levitate.")
		var position := coord(position_value)
		var floor_feet := elevation_feet(state, position)
		var max_altitude := mini(floor_feet + 20, ceiling_feet(state, position) - 5)
		if altitude_feet(state, character.character_id) >= max_altitude: return failure("There is not enough room above this character to Levitate.")
	var spent := CombatAction.spend_spell_slot(character, spell)
	if not spent.get("success", false): return failure(str(spent.get("message", "No spell slot remains.")))
	if not bool(spent.get("slot_recalled", false)):
		WardRules.on_slot_spell_cast(character, spell, int(spent.get("slot_level", 1)))
	if bool(spell.get("concentration", false)):
		var previous_spell_id := str(character.concentrating_on.get("spell_id", ""))
		var previous_source_id := str(character.concentrating_on.get("%s_source_id" % previous_spell_id, ""))
		LocalRoomAreas.remove_concentration(state, character.character_id, previous_spell_id, previous_source_id)
		SpellEffects.end_concentration(character, party)
	var cast := SpellEffects.begin_cast(character, spell)
	if SharedSpell.uses(spell) and SharedSpell.has_effect(spell, "grant_source_benefits"):
		var slot_lvl := int(spent.get("slot_level", spell.get("level", 1)))
		for effect in spell.get("effects", []):
			if effect is Dictionary and effect.get("type", "") == "grant_source_benefits":
				var resolved := SourceBenefitRules.resolved_benefits(effect.get("benefits"), slot_lvl, int(spell.get("level", 1)))
				SourceBenefitRules.grant(character, cast, resolved, slot_lvl)
	else:
		SpellEffects.grant(character, cast, spell_id)
	if bool(spell.get("concentration", false)):
		character.concentrating_on = {"spell_id": spell_id, "effect_source": str(cast.get("source_id", "")), "targets": [character]}
	if is_fly:
		state["party_altitude_modes"][character.character_id] = "fly"
	if is_levitate:
		var position := coord(state["party_positions"][character.character_id])
		var current_altitude := altitude_feet(state, character.character_id)
		var floor_feet := elevation_feet(state, position)
		var target_altitude := mini(current_altitude + 20, mini(floor_feet + 20, ceiling_feet(state, position) - 5))
		state["party_altitudes"][character.character_id] = target_altitude
		state["party_altitude_modes"][character.character_id] = "levitate"
		return {"success": true, "seconds": 6, "message": "%s rises to %d feet and floats under Levitate." % [character.character_name, target_altitude], "altitude_feet": target_altitude}
	var fly_feet := int(declared_modes.get("fly_feet", 60))
	var movement_benefit := "a %d-foot flying speed" % fly_feet if is_fly else "a climbing speed equal to its walking speed" if bool(declared_modes.get("climb_equal_speed", false)) else "a swimming speed equal to its walking speed" if bool(declared_modes.get("swim_equal_speed", false)) else "the ability to move across water, acid, mud, snow, quicksand, and lava surfaces"
	return {"success": true, "seconds": 6, "message": "%s gains %s for the spell's duration." % [character.character_name, movement_benefit]}


static func cast_teleport(state: Dictionary, spell_id: String, character: Character, destination: Vector2i, grid: HexGrid, party: Array = []) -> Dictionary:
	if character != null and ContainmentRules.involved(state, "character", character.character_id): return failure("Internal occupants and occupied containers require release before changing location.")
	var spell := DataLoader.get_spell(spell_id)
	if spell.get("target") != "self" or TravelPlacementRules.range_hexes(spell) < 1: return failure("That spell has no supported self-teleport.")
	var caster_error := _room_spell_caster_error(character, spell)
	if not caster_error.is_empty(): return failure(caster_error)
	var origin := coord(state.get("party_positions", {}).get(character.character_id, [-999, -999]))
	# Batch 066 (S-121/S-122): the room host uses the same PlacementRules legality
	# as room creation and containment release, before the slot is spent.
	var why := travel_destination_error(state, character, origin, destination, spell, grid, party)
	if not why.is_empty(): return failure(why)
	if requires_surface_traversal(surface_at(state, destination)) and not _has_water_walk(character): return failure("That destination is blocked or occupied.")
	var spent := CombatAction.spend_spell_slot(character, spell)
	if not spent.get("success", false): return failure(str(spent.get("message", "No spell slot remains.")))
	LocalRoomAreas.leave(state, character, origin, destination)
	state["party_positions"][character.character_id] = [destination.x, destination.y]
	_ensure_party_altitudes(state)
	state["party_altitudes"][character.character_id] = elevation_feet(state, destination)
	state["party_altitude_modes"][character.character_id] = "ground"
	return {"success": true, "seconds": 6, "message": "%s teleports to the chosen space." % character.character_name}


## Batch 066: room arrival legality for teleport travel (no slot is spent here).
static func travel_destination_error(state: Dictionary, character: Character, origin: Vector2i, destination: Vector2i, spell: Dictionary, grid: HexGrid, party: Array = []) -> String:
	var members: Array = party.duplicate()
	if character not in members: members.append(character)
	var placement := ContainmentRules.placement_state(state, members, character)
	var reserved: Array = placement.reserved
	var why := TravelPlacementRules.destination_error(placement, character, origin, destination, spell, grid, reserved)
	placement._placement_grid.free()
	if not why.is_empty(): return why
	for character_id in state.get("party_positions", {}):
		if character_id != character.character_id and coord(state["party_positions"][character_id]) == destination: return "That teleport destination is not available: occupied."
	for created_id in state.get("created_actor_positions", {}):
		if coord(state.created_actor_positions[created_id]) == destination: return "That teleport destination is not available: occupied."
	return ""


static func _room_spell_caster_error(character: Character, spell: Dictionary, ritual := false) -> String:
	if character != null and character.untrained_worn_armor(): return "You cannot cast spells while wearing armor you lack training in."
	if character == null or not character.is_alive or CombatAction.is_incapacitated(character) or CombatAction.has_marker(character, "no_attacks_or_spells"):
		return "That character cannot cast a spell."
	var spell_id := str(spell.get("id", ""))
	var has_source := spell_id in character.known_spells or (spell.has("_source_permission_id") and not SpellPermissionRules.selected_permission(character, spell).is_empty())
	if ritual: has_source = not SpellPermissionRules.ritual_permissions(character, spell).is_empty()
	if not SpellSupport.is_available(spell) or not has_source:
		return "That character cannot cast %s." % str(spell.get("name", "this spell"))
	if not DruidRules.can_cast_spells(character) or not character.inventory.has_required_spell_component(spell, character.class_id):
		return "That character cannot provide the spell's components."
	return ""


static func _environment_description(object: Dictionary) -> String:
	var details: Array[String] = []
	if object.has("water_gallons"):
		details.append("%s gallons of water" % _quantity_text(float(object.get("water_gallons", 0.0))))
	if object.has("food_spoils_at_seconds") and int(object["food_spoils_at_seconds"]) <= GameManager.campaign_elapsed_seconds:
		details.append("spoiled food")
	elif object.has("food_servings"):
		details.append("%s lb of food" % _quantity_text(float(object.get("food_servings", 0.0))))
		if object.has("food_spoils_at_seconds"):
			details.append("spoils in %d hours" % int(ceil(float(int(object["food_spoils_at_seconds"]) - GameManager.campaign_elapsed_seconds) / 3600.0)))
	var contamination: Array = object.get("contamination", [])
	if not contamination.is_empty():
		var contamination_text := ", ".join(contamination)
		if "sight_rot" in object.get("contamination_sources", []): contamination_text += " (Sight Rot)"
		details.append("contaminated: %s" % contamination_text)
	if bool(object.get("dirty", false)): details.append("dirty")
	var temperature: Dictionary = object.get("temperature_effect", {})
	if int(temperature.get("expires_at", 0)) > GameManager.campaign_elapsed_seconds:
		details.append(str(temperature.get("mode", "")))
	return ", ".join(details)


static func _alarm_alert_text(areas: Array) -> String:
	var alerts: Array[String] = []
	for area in areas:
		if not LocalRoomAreas.is_alarm(area): continue
		if str(area.get("alert_mode", "audible")) == "mental":
			var range_feet := int(area.get("mental_range_feet", 5280))
			alerts.append("A mental Alarm pings %s within %d mile%s of the ward and can wake them if asleep." % [str(area.get("caster_name", "the caster")), maxi(1, int(round(float(range_feet) / 5280.0))), "" if range_feet <= 5280 else "s"])
		else:
			alerts.append("The audible Alarm rings like a handbell for %d seconds; creatures within %d feet of the ward can hear it." % [int(area.get("audible_duration_seconds", 10)), int(area.get("audible_radius_feet", 60))])
	return (" " + " ".join(alerts)) if not alerts.is_empty() else ""

static func place(state: Dictionary, character: Character, instance_id: String) -> Dictionary:
	if character != null and ContainmentRules.involved(state, "character", character.character_id): return failure("Internal occupants and occupied containers require release before changing location.")
	if character == null or not character.is_alive or CombatAction.is_incapacitated(character): return failure("That character cannot place an item.")
	var position: Array = state["party_positions"][character.character_id]
	if not object_at(state, coord(position)).is_empty(): return failure("There is already an object here.")
	var record := character.inventory.remove_exact(instance_id, "drop")
	if record.is_empty(): return failure("Select an item from your backpack.")
	var placed := placed_item(state, record, coord(position))
	var object := get_object(state, str(placed.id))
	if object.is_empty(): state.objects.append(placed)
	else:
		object.clear()
		object.merge(placed)
	return {"success": true, "seconds": 6, "message": "%s placed." % placed.name}

## Shared exact-copy placement payload; callers own the inventory transaction.
static func placed_item(state: Dictionary, record: Dictionary, position: Vector2i) -> Dictionary:
	var item := DataLoader.get_item(str(record.definition_id))
	var physical := RoomMeasurements.known_fields(record.state.get("physical", {}), str(record.definition_id)) # S-032: legacy 1 lb stamps stay unknown.
	var object_id := str(physical["object_id"]) if physical.get("room_id", "") == state.get("id", "") and physical.has("object_id") else "placed:%s" % record.instance_id
	var object := {"id": object_id, "kind": "loose", "name": item.get("name", record.definition_id), "fixed": false, "hp": 1, "max_hp": 1, "position": [position.x, position.y], "contents": [record], "removed": false}
	for field in ["material", "size"]:
		if item.has(field): object[field] = item[field]
	var known_mass: Variant = QuantityRules.known_mass_lb(record) if QuantityRules.has_measured(record) else item.get("weight", null)
	if known_mass != null: object["weight_lb"] = known_mass
	for field in ["material", "size", "weight_lb", "fixed", "hp", "max_hp"]:
		if field == "weight_lb" and QuantityRules.has_measured(record): continue
		if physical.has(field): object[field] = physical[field]
	if record.state.has("combat_object_hp"):
		object.hp = int(record.state.combat_object_hp)
		object.max_hp = maxi(int(object.max_hp), int(object.hp))
	return object

static func failure(message: String) -> Dictionary:
	return {"success": false, "seconds": 0, "message": message}


static func _quantity_text(amount: float) -> String:
	if is_equal_approx(amount, roundf(amount)):
		return str(int(roundf(amount)))
	return str(snappedf(amount, 0.01))

static func transfer(state: Dictionary, character: Character, recipient: Character, instance_id: String) -> Dictionary:
	if not ContainmentRules.relation(state, "character", character.character_id).is_empty() or not ContainmentRules.relation(state, "character", recipient.character_id).is_empty(): return failure("Internal gear transfer is unavailable.")
	if character == recipient or not character.is_alive or not recipient.is_alive or CombatAction.is_incapacitated(character): return failure("Those characters cannot transfer an item.")
	var origin := coord(state["party_positions"][character.character_id])
	var destination := coord(state["party_positions"][recipient.character_id])
	if HexUtils.get_distance(origin, destination) > 1: return failure("Move next to the recipient first.")
	var copy := character.inventory.get_instance(instance_id)
	if copy.is_empty(): return failure("Select an item that is still carried.")
	var load_error := CarryingRules.carry_error(recipient, copy)
	if not load_error.is_empty(): return failure(load_error)
	if not character.inventory.transfer_instance(instance_id, recipient.inventory): return failure("Transfer refused; items unchanged.")
	return {"success": true, "seconds": 6, "message": "Item transferred to %s." % recipient.character_name}

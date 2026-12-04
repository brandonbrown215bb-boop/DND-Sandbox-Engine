class_name SolidRoomPassage
extends RefCounted

# Represented object interiors reuse room containment visibility and placement.
const MIN_VOLUME := {"tiny": 1, "small": 8, "medium": 27, "large": 125, "huge": 512, "gargantuan": 1000}

static func fits(actor: Character, object: Dictionary) -> bool:
	return float(object.get("volume_cubic_feet", 0)) >= int(MIN_VOLUME.get(PhysicalFactsRules.get_size(actor), 1000))


static func entry_error(room: Dictionary, actor: Character, object: Dictionary, spell: Dictionary, grid: HexGrid) -> String:
	if LocalRoomSpellEffects.target_kind(spell) != "solid_host": return "Choose a spell that enters solid material."
	var error := LocalRoomRules._room_spell_caster_error(actor, spell)
	if not error.is_empty(): return error
	if not room.get("party_positions", {}).has(actor.character_id) or ContainmentRules.involved(room, "character", actor.character_id):
		return "The caster needs a represented space outside any container."
	if object.is_empty() or not is_same(LocalRoomRules.get_object(room, str(object.id), actor), object) or object.get("removed", false) or int(object.get("hp", 1)) <= 0:
		return "Choose a live, represented stone object."
	if object.get("material") != spell.room_effect.material or not fits(actor, object) or ContainmentRules.involved(room, "object", str(object.id)):
		return "That stone cannot hold the caster."
	var origin := LocalRoomRules.coord(room.party_positions[actor.character_id])
	var host := LocalRoomRules.coord(object.position)
	var plane := PhysicalFactsRules.get_plane(room)
	if PhysicalFactsRules.get_plane(actor, room) != plane or PhysicalFactsRules.get_plane(object, room) != plane:
		return "The stone is on another plane."
	if not grid.has_tile(host) or HexUtils.get_distance(origin, host) > 1 or absi(LocalRoomRules.altitude_feet(room, actor.character_id) - int(object.get("altitude_feet", LocalRoomRules.elevation_feet(room, host)))) > 5:
		return "Move within reach of the stone."
	if not Targeting.has_line_of_effect(origin, host, grid): return "An obstruction blocks contact with the stone."
	if LocalRoomRules.movement_speed_feet(actor, "walk") < 5: return "The caster needs five feet of movement to enter."
	return ""


static func enter(room: Dictionary, actor: Character, object: Dictionary, spell: Dictionary, grid: HexGrid) -> Dictionary:
	var error := entry_error(room, actor, object, spell, grid)
	if not error.is_empty(): return LocalRoomRules.failure(error)
	var payment := CombatAction.spend_spell_slot(actor, spell)
	if not payment.get("success", false): return payment
	var states: Dictionary = room.get_or_add("solid_occupants", {})
	states[actor.character_id] = {"host": str(object.id), "entry": room.party_positions[actor.character_id].duplicate(),
		"material": str(spell.room_effect.material), "expires": int(GameManager.campaign_elapsed_seconds) + int(spell.duration_seconds)}
	return {"success": true, "seconds": 6, "message": "%s steps into %s." % [actor.character_name, object.name]}


static func leave(room: Dictionary, actor: Character, party: Array, expiry: bool = false) -> Dictionary:
	var records: Dictionary = room.get("solid_occupants", {})
	var record: Dictionary = records.get(actor.character_id, {})
	if record.is_empty(): return LocalRoomRules.failure("The character is outside the stone.")
	var object := LocalRoomRules.get_object(room, str(record.host))
	var destroyed: bool = object.is_empty() or object.get("removed", false) or int(object.get("hp", 1)) <= 0 or object.get("material") != record.material
	var deformed := not destroyed and not fits(actor, object)
	var forced := destroyed or deformed
	if not forced and not expiry and (not actor.is_alive or CombatAction.is_incapacitated(actor) or LocalRoomRules.movement_speed_feet(actor, "walk") < 5):
		return LocalRoomRules.failure("The character needs five feet of movement to leave the stone.")
	var preferred := LocalRoomRules.coord(record.entry)
	var placement := ContainmentRules.placement_state(room, party, actor)
	var context := {"ignore_entity": actor}
	var landing: Variant = preferred
	if forced or expiry:
		landing = PlacementRules.nearest(placement, preferred, PhysicalFactsRules.get_size(actor), placement.reserved, context)
	elif not PlacementRules.legal_error(placement, preferred, preferred, PhysicalFactsRules.get_size(actor), -1, placement.reserved, context).is_empty():
		landing = null
	placement._placement_grid.free()
	if landing == null: return LocalRoomRules.failure("The stone exit has no legal space.")
	records.erase(actor.character_id)
	room.party_positions[actor.character_id] = [landing.x, landing.y]
	room.get_or_add("party_altitudes", {})[actor.character_id] = LocalRoomRules.elevation_feet(room, landing)
	room.get_or_add("party_altitude_modes", {})[actor.character_id] = "ground"
	var damage := 0
	if forced:
		var raw := 50 if destroyed else Dice.parse_dice_string("6d6", {}, actor)
		damage = int(CombatAction.resolve_damage(actor, raw, "force").get("damage", raw))
		CombatAction.apply_condition(actor, "prone", 999)
	return {"success": true, "seconds": 0 if expiry or forced else 6, "damage": damage,
		"message": "%s is expelled from the stone and takes %d Force damage." % [actor.character_name, damage] if forced else "%s steps out of the stone." % actor.character_name}


static func reconcile(room: Dictionary, party: Array) -> Array[String]:
	var messages: Array[String] = []
	for actor: Character in party:
		var row: Dictionary = room.get("solid_occupants", {}).get(actor.character_id, {})
		if row.is_empty(): continue
		var object := LocalRoomRules.get_object(room, str(row.host))
		var expired := int(row.expires) <= int(GameManager.campaign_elapsed_seconds)
		if not expired and not object.is_empty() and not object.get("removed", false) and int(object.get("hp", 1)) > 0 and object.get("material") == row.material and fits(actor, object): continue
		var result := leave(room, actor, party, expired)
		if result.get("success", false): messages.append(str(result.message))
	return messages


static func saved_error(room: Dictionary) -> String:
	var records: Variant = room.get("solid_occupants", {})
	if not records is Dictionary or records.size() > 4: return "Solid occupants must be a bounded dictionary."
	for id in records:
		var row: Variant = records[id]
		if not room.get("party_positions", {}).has(id) or not row is Dictionary or row.size() != 4 or not row.get("host") is String or row.get("material") != "stone" or not SourceEndAftermathRules._int(row.get("expires"), 0, 2147483647) or not DungeonPersistence.coordinate(row.get("entry")):
			return "Invalid solid occupant state."
		if not room.get("cells", []).has(row.entry) or not room.get("objects", []).any(func(object): return object.get("id") == row.host):
			return "Solid occupant lacks an entry space or a host."
		if room.get("containment_occupants", []).any(func(relation): return relation is Dictionary and relation.get("occupant_kind") == "character" and relation.get("occupant_id") == id):
			return "A solid occupant is already contained elsewhere."
	return ""

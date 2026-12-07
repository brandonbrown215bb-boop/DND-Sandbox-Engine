class_name BreathRules
extends RefCounted

static func medium(room: Dictionary, actor: Character, cell: Vector2i, altitude: int) -> String:
	if room.is_empty() or PhysicalFactsRules.get_plane(actor, room) != PhysicalFactsRules.get_plane(room) or not room.get("cells", []).any(func(raw): return LocalRoomRules.coord(raw) == cell):
		return ""
	if LocalRoomRules.surface_at(room, cell) == "water" and altitude < LocalRoomRules.elevation_feet(room, cell) + 5 and not SourceBenefitRules.has_movement_mode(actor, "water_walk"):
		return "water"
	return "air"


static func sync(actor: Character, environment: String) -> void:
	if environment.is_empty() or not actor.is_alive: return
	var form := DruidRules.current_form(actor)
	var media: Array = form.get("breathing", ActorProjectionRules.active(actor).get("form", {}).get("breathing", ["air"]))
	if environment in media or (environment == "water" and actor.has_condition("breathe_water")):
		var exhaustion := int(actor.breath.get("exhaustion", 0))
		if exhaustion > 0:
			actor.exhaustion_level = maxi(0, actor.exhaustion_level - exhaustion)
			if actor.exhaustion_level > 0: actor.conditions["exhaustion"] = actor.exhaustion_level
			else: actor.conditions.erase("exhaustion")
		actor.breath.clear()
	elif actor.breath.is_empty():
		var hold := maxi(30, (1 + actor.ability_scores.get_ability_modifier("CON")) * 60)
		actor.breath = {"remaining": maxi(hold, int(form.get("hold_breath_seconds", 0))), "exhaustion": 0}


static func elapsed(actor: Character, environment: String, seconds: int) -> void:
	sync(actor, environment)
	if not environment.is_empty() and actor.is_alive and not actor.breath.is_empty():
		actor.breath.remaining = maxi(0, int(actor.breath.remaining) - seconds)


static func end_turn(actor: Character, environment: String) -> bool:
	sync(actor, environment)
	if environment.is_empty() or not actor.is_alive or actor.breath.is_empty() or int(actor.breath.remaining) > 0: return false
	var before := actor.exhaustion_level
	actor.gain_exhaustion("suffocation")
	actor.breath.exhaustion = int(actor.breath.exhaustion) + actor.exhaustion_level - before
	return actor.exhaustion_level > before


static func room_medium(room: Dictionary, actor: Character) -> String:
	if not room.get("party_positions", {}).has(actor.character_id) or not ContainmentRules.relation(room, "character", actor.character_id).is_empty(): return ""
	return medium(room, actor, LocalRoomRules.coord(room.party_positions[actor.character_id]), LocalRoomRules.altitude_feet(room, actor.character_id))


static func saved_error(data: Dictionary) -> String:
	var clock: Variant = data.get("breath", {})
	if not clock is Dictionary: return "Invalid breath clock."
	if clock.is_empty(): return ""
	if clock.size() != 2 or not QuantityRules._whole(clock.get("remaining")) or not QuantityRules._whole(clock.get("exhaustion"), 0, int(data.get("exhaustion_level", 0))) or (int(clock.remaining) > 0 and int(clock.exhaustion) > 0):
		return "Invalid breath or suffocation progression."
	return ""


static func reconcile_exhaustion(actor: Character) -> void:
	if not actor.breath.is_empty(): actor.breath.exhaustion = mini(int(actor.breath.exhaustion), actor.exhaustion_level)

## Live links borrow the sensor's own senses without following its links.
class_name BorrowedSenses
extends RefCounted

const SPECIAL := ["darkvision", "blindsight", "truesight", "tremorsense"]


static func valid_actor_policy(policy: Dictionary) -> bool:
	var senses: Variant = policy.get("senses")
	if not senses is Array or senses.is_empty() or senses.any(func(sense): return sense not in ["see", "hear", "special"]): return false
	if not policy.get("same_plane") is bool or policy.get("action_cost") not in ["action", "bonus_action", "magic_action"]: return false
	if policy.get("expiry_phase") not in ["start", "end"] or not ResourcePoolRules._integer(policy.get("owner_boundaries"), 1, 2): return false
	match str(policy.get("sensor_kind", "")):
		"familiar":
			var delivery: Variant = policy.get("delivery")
			return ResourcePoolRules._integer(policy.get("link_range_feet"), 1, 5280) and policy.get("requires_conscious_sensor") is bool \
				and delivery is Dictionary and delivery.get("cast_permission") == "touch" and delivery.get("sensor_cost") == "reaction" \
				and ResourcePoolRules._integer(delivery.get("reach_feet"), 1, 5)
		"willing_touch":
			return policy.get("id") is String and not str(policy.id).is_empty() and policy.get("name") is String and not str(policy.name).is_empty() \
				and policy.get("upkeep_cost") in ["action", "bonus_action", "magic_action"] and ResourcePoolRules._integer(policy.get("touch_range_feet"), 1, 5) \
				and (not policy.has("cast_permission") or (policy.cast_permission == "spell" and ResourcePoolRules._integer(policy.get("cast_range_feet"), 1, 5280)))
	return false

static func plane(actor, grid: HexGrid, context: Dictionary = {}) -> String:
	if actor != null and CombatAction.has_marker(actor, "untargetable"): return "ethereal"
	var room_plane: String = context.get("plane", grid.cover_plane if grid != null else "material")
	return PhysicalFactsRules.get_plane(actor, {"plane": room_plane})


static func within(first: Dictionary, second: Dictionary, feet: int) -> bool:
	return HexUtils.get_distance(first.hex_position, second.hex_position) * 5 <= feet \
		and absi(int(first.get("altitude_feet", 0)) - int(second.get("altitude_feet", 0))) <= feet


static func actor_entry(grid: HexGrid, actor: Character) -> Dictionary:
	if grid == null or actor == null: return {}
	for entry in grid.perception_participants:
		if is_same(entry.get("character"), actor): return entry
	return {}


static func connect_actor(owner: Character, source: String, sensor: Character, policy: Dictionary) -> void:
	owner.borrowed_senses[source] = {"sensor": weakref(sensor), "policy": policy.duplicate(true),
		"turn": CombatAction.active_turn_serial, "boundaries": int(policy.get("owner_boundaries", 1))}


static func tick(owner: Character, phase: String) -> void:
	for source in owner.borrowed_senses.keys():
		var link: Dictionary = owner.borrowed_senses[source]
		if str(link.policy.get("expiry_phase", "")) != phase: continue
		link.boundaries -= 1
		if int(link.boundaries) <= 0: owner.borrowed_senses.erase(source)


static func actor_link(owner: Character, source: String, grid: HexGrid) -> Dictionary:
	if owner == null or grid == null: return {}
	var link: Dictionary = owner.borrowed_senses.get(source, {})
	if link.is_empty(): return {}
	var policy: Dictionary = link.policy
	var sensor: Character = link.sensor.get_ref()
	var first := actor_entry(grid, owner)
	var second := actor_entry(grid, sensor) if sensor != null else {}
	var valid := not first.is_empty() and not second.is_empty() and owner.is_alive and sensor.is_alive and sensor.current_hp > 0
	if valid and bool(policy.get("same_plane", false)): valid = plane(owner, grid) == plane(sensor, grid)
	if valid and policy.has("link_range_feet"): valid = within(first, second, int(policy.link_range_feet))
	if valid and bool(policy.get("requires_conscious_sensor", false)): valid = not CombatAction.is_incapacitated(sensor)
	if valid and policy.get("sensor_kind") == "familiar":
		var bond := FamiliarRules.state(owner)
		valid = not bool(bond.get("pocket", false)) and sensor.character_id == str(bond.get("creature_id", "")) and second.get("familiar_owner") == owner
	if valid and policy.get("sensor_kind") == "willing_touch":
		valid = not feature(owner, source).is_empty()
	if not valid:
		owner.borrowed_senses.erase(source)
		return {}
	return {"source": source, "actor": sensor, "position": second.hex_position, "policy": policy, "turn": link.turn}


static func viewpoints(owner: Character, grid: HexGrid, sense: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if grid == null: return result
	for source in owner.borrowed_senses.keys():
		var link := actor_link(owner, str(source), grid)
		if link.is_empty(): continue
		if sense in link.policy.get("senses", []) or (sense in SPECIAL and "special" in link.policy.get("senses", [])):
			result.append(link)
	var fixed := fixed_viewpoint(owner, grid)
	if not fixed.is_empty() and fixed.record.remote_sensor.sense == sense: result.append(fixed)
	return result


static func feature(owner: Character, source: String) -> Dictionary:
	for option in ClassProgression.selected_feature_effects_of_type(owner, "borrowed_senses"):
		if str(option.get("id", "")) == source and option.get("sensor_kind") == "willing_touch" and valid_actor_policy(option): return option
	return {}


static func commands(owner: Character) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if owner == null: return result
	for option in ClassProgression.selected_feature_effects_of_type(owner, "borrowed_senses"):
		if option.get("sensor_kind") != "willing_touch" or not valid_actor_policy(option): continue
		var cost := str(option.upkeep_cost) if owner.borrowed_senses.has(option.id) else str(option.action_cost)
		result.append({"id": option.id, "name": option.name, "type": "active", "action_cost": cost, "borrowed_senses": option})
	var source := str(owner.concentrating_on.get("effect_source", ""))
	var record: Dictionary = owner.spell_effects.get(source, {})
	if record.has("remote_sensor"):
		var spell := DataLoader.get_spell(str(record.spell_id))
		if LocalRoomSpellEffects.target_kind(spell) != "remote_sensor": return result
		result.append({"id": "switch_sensor_sense", "name": "Switch %s sense" % spell.name, "type": "active",
			"action_cost": spell.room_effect.switch_cost, "sensor_source": source})
	return result


static func command(owner: Character, id: String) -> Dictionary:
	for entry in commands(owner):
		if entry.id == id: return entry
	return {}


static func can_touch(owner: Character, sensor: Character, policy: Dictionary, grid: HexGrid) -> bool:
	if sensor == null or owner == sensor or not sensor.is_alive or sensor.current_hp <= 0 or sensor.has_condition("unconscious"): return false
	var first := actor_entry(grid, owner)
	var second := actor_entry(grid, sensor)
	return not first.is_empty() and not second.is_empty() and plane(owner, grid) == plane(sensor, grid) \
		and within(first, second, int(policy.touch_range_feet)) \
		and Targeting.has_line_of_effect(first.hex_position, second.hex_position, grid)


static func cast_origins(owner: Character, grid: HexGrid) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if owner == null or grid == null: return result
	for source in owner.borrowed_senses.keys():
		var link := actor_link(owner, str(source), grid)
		if link.is_empty() or link.policy.get("cast_permission") != "spell": continue
		if within(actor_entry(grid, owner), actor_entry(grid, link.actor), int(link.policy.cast_range_feet)):
			result.append(link)
	return result


static func chosen_origin(owner: Character, spell: Dictionary, grid: HexGrid) -> Dictionary:
	for link in cast_origins(owner, grid):
		if link.source == spell.get("_borrowed_origin") and CombatAction.actor_id(link.actor) == spell.get("_borrowed_sensor"): return link
	return {}


static func spell_origin(owner: Character, players: Array[Dictionary], spell: Dictionary, fallback: Vector2i, grid: HexGrid) -> Vector2i:
	if spell.has("_borrowed_origin"): return chosen_origin(owner, spell, grid).get("position", fallback)
	if bool(spell.get("_familiar_delivery", false)): return FamiliarSpellDelivery.origin(owner, players, spell, fallback, grid)
	return fallback


static func validate_cast_origin(cast: SpellCastContext) -> bool:
	if not cast.spell.has("_borrowed_origin"): return FamiliarSpellDelivery.validate(cast)
	var chosen := chosen_origin(cast.caster, cast.spell, cast.grid)
	if chosen.is_empty() or not offer_origin(cast.spell) or cast.ready_sound_host:
		cast.hud.add_log("The chosen spell origin is no longer available.")
		return false
	cast.spell_origin = chosen.position
	return true


static func offer_origin(spell: Dictionary) -> bool:
	return not bool(spell.get("_granted_action", false)) and not bool(spell.get("_magic_item_activation", false)) \
		and not bool(spell.get("_produce_flame_hurl", false)) and SharedSpell.weapon_attack_effect(spell).is_empty()


static func fixed_viewpoint(owner: Character, grid: HexGrid) -> Dictionary:
	if owner == null or grid == null: return {}
	var source := str(owner.concentrating_on.get("effect_source", ""))
	var record: Dictionary = owner.spell_effects.get(source, {})
	if not record.has("remote_sensor"): return {}
	var sensor: Dictionary = record.remote_sensor
	if sensor.room_key != grid.remote_sensor_room_key or not owner.is_alive or CombatAction.is_incapacitated(owner): return {}
	var policy: Dictionary = DataLoader.get_spell(str(record.spell_id)).get("room_effect", {})
	if policy.get("type") != "remote_sensor" or (bool(policy.get("same_plane", false)) and sensor.plane != plane(owner, grid)): return {}
	var position := LocalRoomRules.coord(sensor.position)
	if not grid.has_tile(position): return {}
	return {"source": source, "actor": {"plane": sensor.plane}, "position": position, "record": record}


static func switch_sense(owner: Character, source: String, grid: HexGrid) -> String:
	var link := fixed_viewpoint(owner, grid)
	if link.is_empty() or link.source != source: return ""
	var policy: Dictionary = DataLoader.get_spell(str(link.record.spell_id)).room_effect
	var choices: Array = policy.focus_by_sense.keys()
	var next := str(choices[1 - choices.find(link.record.remote_sensor.sense)])
	link.record.remote_sensor.sense = next
	return next

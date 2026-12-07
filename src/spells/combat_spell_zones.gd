## Encounter-local spell areas: ownership, spatial queries, movement/turn triggers and cleanup.
## Rules modules receive this bounded context; they never receive CombatState.
class_name CombatSpellZones
extends RefCounted

var active_spell_zones: Dictionary = {}
var _spell_zone_serial := 0
var hex_grid: HexGrid
var hud: CombatHUD
var tracker: InitiativeTracker
var player_entities: Array[Dictionary] = []
var monster_entities: Array[Dictionary] = []
var light_spell_markers: Dictionary = {}
var produce_flame_markers: Dictionary = {}
var dancing_light_sets: Dictionary = {}
var trigger_actor_turns: Dictionary = {}
var trigger_epoch := ""
var trigger_turn_events: Dictionary = {}
var trigger_started_turns: Dictionary = {}
var heat_events: Dictionary = {}
var ground_fire_deadlines: Dictionary = {}

func begin_trigger_turn(actor_id: String) -> void:
	var turn := str(_trigger_clocks().turn)
	if trigger_started_turns.has(turn): return
	trigger_started_turns[turn] = true
	var room := LocalRoomCombat.room()
	if room.is_empty(): trigger_actor_turns[actor_id] = turn
	else:
		room["area_turn_serial"] = int(room.get("area_turn_serial", 0)) + 1
		var actors: Dictionary = room.get("area_actor_turns", {})
		actors[actor_id] = "room:%s:%d" % [room.get("id", ""), room.area_turn_serial]
		room["area_actor_turns"] = actors
	_turn_boundary_event(actor_id, "start_turn")

func _turn_boundary_event(actor_id: String, event: String) -> String:
	var key := JSON.stringify([_trigger_clocks().turn, actor_id, event])
	if not trigger_turn_events.has(key): trigger_turn_events[key] = trigger_epoch + SpatialTriggerRules.next_event()
	return str(trigger_turn_events[key])

func _trigger_clocks() -> Dictionary:
	if trigger_epoch.is_empty():
		var room := LocalRoomCombat.room()
		if room.is_empty(): trigger_epoch = "combat:%d:" % get_instance_id()
		else:
			room["area_encounter_serial"] = int(room.get("area_encounter_serial", 0)) + 1
			trigger_epoch = "room:%s:combat:%d:" % [room.get("id", ""), room.area_encounter_serial]
	var prefix := trigger_epoch
	var room := LocalRoomCombat.room()
	return {"turn": prefix + _current_spell_trigger_turn(), "actors": room.get("area_actor_turns", {}) if not room.is_empty() else trigger_actor_turns, "initial_actor": "room:%s:initial" % room.get("id", "") if not room.is_empty() else prefix + "initial"}

## Generic world hook; the same declaration can be a source-end room child.
func add_trigger_area(source_id: String, caster_id: String, declaration: Dictionary, center: Vector2i) -> Dictionary:
	var error := LocatedSourceEndRules.children_error({"id": "area", "cancel_policy": "stop", "children": [declaration]})
	if not error.is_empty() or declaration.get("type") != "room_area" or not declaration.has("trigger_policies") or source_id.is_empty() or caster_id.is_empty() or hex_grid == null or not hex_grid.has_tile(center): return {"success": false, "reason": error if not error.is_empty() else "Invalid trigger area"}
	if active_spell_zones.has(source_id): return {"success": false, "reason": "Source already owns an area"}
	var area := declaration.duplicate(true)
	SpatialTriggerRules.mark_created(area)
	area.merge({"id": source_id, "source_id": source_id, "caster_id": caster_id, "definition_id": str(declaration.id), "spell_id": "", "hazard_kind": "trigger_damage", "center": center, "coords": Targeting.get_sphere_targets(center, int(declaration.radius_hexes), hex_grid), "rounds_remaining": maxi(1, int(ceil(float(declaration.duration_seconds) / 6.0))), "plane": PhysicalFactsRules.get_plane(LocalRoomCombat.room())}, true)
	active_spell_zones[source_id] = area
	return {"success": true, "area": area}

func _movement_event(target, from_hex: Vector2i, to_hex: Vector2i) -> String:
	var entity: Dictionary = target if target is Dictionary else {}
	if target is Character:
		for player in player_entities:
			if player.get("character") == target: entity = player; break
	if entity.get("hex_position") != to_hex or entity.get("_spatial_movement_from") != from_hex: return ""
	var event := str(entity.get("_spatial_movement_event", ""))
	_trigger_clocks()
	return trigger_epoch + event if not event.is_empty() else ""

func _trigger_actor_id(target) -> String:
	if target is Character: return target.character_id
	if not target is Dictionary or str(target.get("id", "")).is_empty(): return ""
	_trigger_clocks()
	# Encounter monsters reuse display/runtime IDs such as monster_0. They are new actors.
	return trigger_epoch + str(target.id)

func _claim_trigger_areas(target, from_hex: Vector2i, to_hex: Vector2i, event: String, event_id: String) -> Array[Dictionary]:
	var deliveries: Array[Dictionary] = []
	for area in active_spell_zones.values():
		if not area.has("trigger_policies") or area.get("plane") != PhysicalFactsRules.get_plane(target, {"plane": PhysicalFactsRules.get_plane(LocalRoomCombat.room())}): continue
		var coords: Array = area.get("coords", [])
		var events := SpatialTriggerRules.movement_events(from_hex in coords, to_hex in coords) if event == "movement" else [event] if to_hex in coords else []
		if event == "movement" and _movement_kind(target) == "teleport": events = ["entry"] if from_hex not in coords and to_hex in coords else []
		deliveries.append_array(SpatialTriggerRules.claim(area, _trigger_actor_id(target), events, event_id, _trigger_clocks()))
	return deliveries

func _crosses_slowly(target) -> bool:
	if target is Dictionary: return bool(target.get("_spatial_slow_crossing", false))
	for entity in player_entities:
		if entity.get("character") == target: return bool(entity.get("_spatial_slow_crossing", false))
	return false


func _movement_kind(target) -> String:
	if target is Dictionary: return str(target.get("_spatial_movement_kind", "movement"))
	for entity in player_entities:
		if entity.get("character") == target: return str(entity.get("_spatial_movement_kind", "movement"))
	return "movement"

func _resolve_trigger_deliveries(target, deliveries: Array[Dictionary]) -> Array[Dictionary]:
	var results: Array[Dictionary] = []
	for delivery in deliveries:
		var monster_was_alive: bool = target is Dictionary and target.get("is_alive", true)
		var outcome := LocalRoomAreas.resolve_aftermath_entry(delivery, target)
		if outcome.is_empty(): continue
		results.append(outcome)
		var damage := int(outcome.resolved)
		if outcome.has("saved"): hud.add_log(GroundHazardRules.save_message(target, outcome))
		if damage > 0: hud.add_log("%s takes %d %s damage (%s)." % [target.character_name if target is Character else str(target.get("name", "The creature")), damage, str(outcome.damage_type), str(outcome.trigger_event)])
		if target is Character:
			if int(outcome.get("resolved", 0)) > 0: await check_concentration.call(target, int(outcome.resolved))
			if not target.is_alive: end_concentration.call(target)
		elif monster_was_alive and int(target.get("current_hp", 0)) <= 0:
			target["is_alive"] = false
			tracker.remove_combatant(str(target.get("id", "")))
			enemy_defeated.call(target, null)
	return results

func move_trigger_area(source_id: String, destination: Vector2i) -> Array[Dictionary]:
	var results: Array[Dictionary] = []
	var area: Dictionary = active_spell_zones.get(source_id, {})
	if not area.has("trigger_policies") or area.get("center") == destination or not hex_grid.has_tile(destination): return results
	var old_coords: Array = area.coords.duplicate()
	area.center = destination
	area.coords = Targeting.get_sphere_targets(destination, int(area.radius_hexes), hex_grid)
	var event_id := SpatialTriggerRules.next_event()
	var pending: Array = []
	var clocks := _trigger_clocks()
	for target in _spell_effect_targets():
		var position := _spell_zone_target_hex(target)
		if position in old_coords or position not in area.coords or area.get("plane") != PhysicalFactsRules.get_plane(target, {"plane": PhysicalFactsRules.get_plane(LocalRoomCombat.room())}): continue
		pending.append({"target": target, "deliveries": SpatialTriggerRules.claim(area, _trigger_actor_id(target), ["area_enter"], event_id, clocks)})
	for row in pending:
		results.append_array(await _resolve_trigger_deliveries(row.target, row.deliveries))
	return results

func move_room_trigger_area(source_id: String, destination: Vector2i) -> Array[Dictionary]:
	var actors: Array = []
	for target in _spell_effect_targets():
		actors.append({"id": _trigger_actor_id(target), "position": _spell_zone_target_hex(target), "plane": PhysicalFactsRules.get_plane(target, {"plane": PhysicalFactsRules.get_plane(LocalRoomCombat.room())})})
	var deliveries := LocalRoomAreas.move_area(LocalRoomCombat.room(), source_id, destination, actors, _trigger_clocks())
	var results: Array[Dictionary] = []
	for target in _spell_effect_targets():
		var actor_id := _trigger_actor_id(target)
		var selected: Array[Dictionary] = []
		for delivery in deliveries:
			var receipt: Array = JSON.parse_string(delivery._trigger_receipt)
			if receipt[1] == actor_id: selected.append(delivery)
		results.append_array(await _resolve_trigger_deliveries(target, selected))
	return results

# Combat owns prompts, reactions, defeat rewards and redraws. Awaited callbacks
# preserve their existing order around the shared CombatAction resolver.
var collect_save_decisions: Callable
var collect_attack_decision: Callable
var collect_shield_decision: Callable
var check_concentration: Callable
var end_concentration: Callable
var enemy_defeated: Callable
var refresh_grid: Callable
var highlight_reachable: Callable

func bind_encounter(grid: HexGrid, combat_hud: CombatHUD, initiative: InitiativeTracker, players: Array[Dictionary], monsters: Array[Dictionary]) -> void:
	LocatedSourceEndRules.combat_areas = weakref(self)
	hex_grid = grid
	if grid != null: grid.perception_participants = players
	hud = combat_hud
	tracker = initiative
	player_entities = players
	monster_entities = monsters
	SharedZones.bind(self)

func _current_spell_trigger_turn() -> String:
	return "%d:%s" % [tracker.current_round, str(tracker.get_active().get("id", ""))]


func _spell_zone_target_id(target) -> String:
	if target is Character:
		return target.character_id
	return str(target.get("id", "")) if target is Dictionary else ""


func _spell_zone_target_hex(target) -> Vector2i:
	if target is Character:
		for entity in player_entities:
			if entity.get("character") == target:
				return entity.get("hex_position", Vector2i.ZERO)
	elif target is Dictionary:
		return target.get("hex_position", Vector2i.ZERO)
	return Vector2i.ZERO


func _has_spell_condition_source(target, source_id: String, condition: String = "restrained") -> bool:
	if target is Character:
		return target.condition_sources.get(condition, {}).has(source_id)
	if target is Dictionary:
		return target.get("condition_sources", {}).get(condition, {}).has(source_id)
	return false


func _spell_target_at_hex(target_hex: Vector2i):
	for entity in player_entities:
		var character: Character = entity.get("character")
		if character != null and (character.is_alive or character.is_downed()) and entity.get("hex_position", Vector2i.ZERO) == target_hex:
			return character
	for monster in monster_entities:
		if monster.get("is_alive", false) and monster.get("hex_position", Vector2i.ZERO) == target_hex:
			return monster
	return null


func _cloud_of_daggers_zone_source_for_caster(caster: Character) -> String:
	return source_for_caster(caster, "cloud_of_daggers")


func _conjure_animals_zone_source_for_caster(caster: Character) -> String:
	return source_for_caster(caster, "conjure_animals")


func _refresh_conjure_animals_strength_advantage(caster: Character) -> void:
	if caster == null:
		return
	var source_id := _conjure_animals_zone_source_for_caster(caster)
	var zone: Dictionary = active_spell_zones.get(source_id, {})
	var caster_hex := Vector2i.ZERO
	for entity in player_entities:
		if entity.get("character") == caster:
			caster_hex = entity.get("hex_position", Vector2i.ZERO)
			break
	if not zone.is_empty() and HexUtils.get_distance(caster_hex, zone.get("center", Vector2i.ZERO)) <= 1:
		caster.feature_uses["conjure_animals_strength_advantage"] = true
	else:
		caster.feature_uses.erase("conjure_animals_strength_advantage")


func _conjure_celestial_zone_source_for_caster(caster: Character) -> String:
	return source_for_caster(caster, "conjure_celestial")


func _resolve_conjure_celestial_area_movement(zone: Dictionary, old_coords: Array, new_coords: Array) -> Array[Dictionary]:
	var results: Array[Dictionary] = []
	for coord in new_coords:
		if coord in old_coords:
			continue
		var target = _spell_target_at_hex(coord)
		if target != null:
			results.append(await SpellZoneConjurations._resolve_conjure_celestial_zone_trigger(self, target, zone))
	return results


func _conjure_elemental_zone_source_for_caster(caster: Character) -> String:
	return source_for_caster(caster, "conjure_elemental")


func _is_unoccupied_conjure_fey_space(center: Vector2i) -> bool:
	if not hex_grid.has_tile(center) or _has_creature_at(center):
		return false
	for zone in active_spell_zones.values():
		if str(zone.get("spell_id", "")) == "conjure_fey" and zone.get("center", Vector2i.ZERO) == center:
			return false
		if str(zone.get("spell_id", "")) == "conjure_elemental" and center in zone.get("coords", []):
			return false
	return true


func _conjure_fey_zone_source_for_caster(caster: Character) -> String:
	return source_for_caster(caster, "conjure_fey")


## The caster's zone that adds damage to its hits (a shared `attack_rider`, or a
## legacy native Conjure Minor Elementals zone): both carry attack_damage_formula.
func _attack_rider_zone_source_for_caster(caster: Character) -> String:
	if caster == null:
		return ""
	for source_value in active_spell_zones:
		var zone: Dictionary = active_spell_zones[source_value]
		if str(zone.get("caster_id", "")) == caster.character_id and zone.has("attack_damage_formula"):
			return str(source_value)
	return ""


func _conjure_woodland_beings_zone_source_for_caster(caster: Character) -> String:
	return source_for_caster(caster, "conjure_woodland_beings")


func _character_combat_hex(character: Character) -> Vector2i:
	for player in player_entities:
		if player.get("character") == character:
			return player.get("hex_position", Vector2i.ZERO)
	return Vector2i.ZERO


func _spirit_guardians_zone_source_for_caster(caster: Character) -> String:
	return source_for_caster(caster, "spirit_guardians")


func _aura_of_life_zone_source_for_caster(caster: Character) -> String:
	return source_for_caster(caster, "aura_of_life")


func _refresh_aura_of_life_protection() -> void:
	for player in player_entities:
		var character: Character = player.get("character")
		if character != null:
			character.aura_of_life_sources.clear()
	for monster in monster_entities:
		monster["aura_of_life_sources"] = []
	for source_id_value in active_spell_zones:
		var source_id := str(source_id_value)
		var zone: Dictionary = active_spell_zones[source_id]
		# Legacy native Aura of Life zones from older saves.
		if bool(zone.get("shared_zone", false)) or str(zone.get("spell_id", "")) != "aura_of_life":
			continue
		var caster := _spell_zone_caster(zone)
		if caster == null:
			continue
		var caster_hex := _character_combat_hex(caster)
		var radius := int(zone.get("radius_hexes", 6))
		for player in player_entities:
			var ally: Character = player.get("character")
			if ally != null and HexUtils.get_distance(player.get("hex_position", Vector2i.ZERO), caster_hex) <= radius:
				ally.aura_of_life_sources.append(source_id)


func _aura_of_life_allows_hp_maximum(target: Character) -> bool:
	return target != null and not target.aura_of_life_sources.is_empty()


func _spirit_guardians_movement_slowed(target, coord: Vector2i) -> bool:
	var target_id := _spell_zone_target_id(target)
	for zone in active_spell_zones.values():
		# Legacy native Spirit Guardians zones from older saves.
		if bool(zone.get("shared_zone", false)) or str(zone.get("spell_id", "")) != "spirit_guardians" or not SpellZoneConjurations._spirit_guardians_zone_affects_target(self, zone, target_id):
			continue
		var caster := _spell_zone_caster(zone)
		if caster != null and HexUtils.get_distance(coord, _character_combat_hex(caster)) <= int(zone.get("radius_hexes", 3)):
			return true
	return false


func _resolve_spirit_guardians_area_movement(zone: Dictionary, old_center: Vector2i, new_center: Vector2i) -> Array[Dictionary]:
	var results: Array[Dictionary] = []
	var radius := int(zone.get("radius_hexes", 3))
	var old_coords := Targeting.get_sphere_targets(old_center, radius, hex_grid)
	var new_coords := Targeting.get_sphere_targets(new_center, radius, hex_grid)
	for coord in new_coords:
		if coord in old_coords:
			continue
		var target = _spell_target_at_hex(coord)
		if target != null:
			results.append(await SpellZoneConjurations._resolve_spirit_guardians_zone_save(self, target, zone))
	return results


func _attack_rider_applies_to_target(caster: Character, target) -> bool:
	var source_id := _attack_rider_zone_source_for_caster(caster)
	if source_id.is_empty() or target == null:
		return false
	var zone: Dictionary = active_spell_zones.get(source_id, {})
	return HexUtils.get_distance(_character_combat_hex(caster), _spell_zone_target_hex(target)) <= int(zone.get("radius_hexes", 3))


func _conjure_fey_targets_within(center: Vector2i) -> Array[Dictionary]:
	return _spell_targets_within(center, 1)


## Living creatures within `reach` hexes of `center`, as {id, name}.
func _spell_targets_within(center: Vector2i, reach: int) -> Array[Dictionary]:
	var targets: Array[Dictionary] = []
	for player in player_entities:
		var character: Character = player.get("character")
		if character == null or not character.is_alive or HexUtils.get_distance(player.get("hex_position", Vector2i.ZERO), center) > reach:
			continue
		targets.append({"id": character.character_id, "name": character.character_name})
	for monster in monster_entities:
		if bool(monster.get("is_alive", false)) and HexUtils.get_distance(monster.get("hex_position", Vector2i.ZERO), center) <= reach:
			targets.append({"id": str(monster.get("id", "")), "name": str(monster.get("name", "The creature"))})
	return targets


func _spell_zone_target_by_id(target_id: String):
	return _conjure_fey_target_by_id(target_id)


## A creature, or a shared zone that occupies its space, stands at `coord`.
func occupied_by_creature_or_space(coord: Vector2i) -> bool:
	return not hex_grid.has_tile(coord) or _has_creature_at(coord) or SharedZones.space_taken(self, coord)


func _conjure_fey_target_by_id(target_id: String):
	if target_id.is_empty():
		return null
	for player in player_entities:
		var character: Character = player.get("character")
		if character != null and character.is_alive and character.character_id == target_id:
			return character
	for monster in monster_entities:
		if bool(monster.get("is_alive", false)) and str(monster.get("id", "")) == target_id:
			return monster
	return null


func _expire_conjure_fey_frightened(caster: Character) -> void:
	var source_id := _conjure_fey_zone_source_for_caster(caster)
	if source_id.is_empty():
		return
	var zone: Dictionary = active_spell_zones.get(source_id, {})
	for target in zone.get("frightened_targets", []):
		CombatAction.remove_condition_source(target, source_id, ["frightened"])
	zone["frightened_targets"] = []


func _resolve_conjure_woodland_beings_area_movement(zone: Dictionary, old_center: Vector2i, new_center: Vector2i) -> Array[Dictionary]:
	var results: Array[Dictionary] = []
	var radius := int(zone.get("radius_hexes", 2))
	var old_coords := Targeting.get_sphere_targets(old_center, radius, hex_grid)
	var new_coords := Targeting.get_sphere_targets(new_center, radius, hex_grid)
	for coord in new_coords:
		if coord in old_coords:
			continue
		var target = _spell_target_at_hex(coord)
		if target != null:
			results.append(await SpellZoneConjurations._resolve_conjure_woodland_beings_zone_save(self, target, zone))
	return results


func _resolve_conjure_animals_area_movement(zone: Dictionary, old_coords: Array, new_coords: Array) -> Array[Dictionary]:
	var results: Array[Dictionary] = []
	for coord in new_coords:
		if coord in old_coords:
			continue
		var target = _spell_target_at_hex(coord)
		if target != null:
			results.append(await SpellZoneConjurations._resolve_conjure_animals_zone_save(self, target, zone))
	return results


func _sync_obscurement_areas(native_spell: String, kind: String) -> void:
	if hex_grid == null: return
	for source in hex_grid.obscurement_sources.keys():
		if hex_grid.obscurement_sources[source].get("kind", "") == kind and not active_spell_zones.has(source):
			hex_grid.obscurement_sources.erase(source)
	for source in active_spell_zones:
		var zone: Dictionary = active_spell_zones[source]
		if zone.get("obscurement_kind", "") == kind or zone.get("spell_id", "") == native_spell:
			hex_grid.obscurement_sources[source] = {"kind": kind, "coords": zone.get("coords", []), "caster_id": zone.get("caster_id", "")}


func _refresh_fog_cloud_conditions() -> void:
	_sync_obscurement_areas("fog_cloud", "fog")
	var targets := _spell_effect_targets()
	for target in targets:
		for source_id_value in active_spell_zones.keys():
			var source_id := str(source_id_value)
			if str(active_spell_zones[source_id].get("spell_id", "")) == "fog_cloud":
				CombatAction.remove_condition_source(target, source_id, ["fog_cloud_obscured"])
	for source_id_value in active_spell_zones.keys():
		var source_id := str(source_id_value)
		var zone: Dictionary = active_spell_zones[source_id]
		if str(zone.get("spell_id", "")) != "fog_cloud":
			continue
		var zone_coords: Array = zone.get("coords", [])
		for target in targets:
			if _spell_zone_target_hex(target) in zone_coords:
				CombatAction.apply_condition(target, "fog_cloud_obscured", 70000, source_id)


func _refresh_darkness_conditions() -> void:
	_sync_obscurement_areas("darkness", "magical_darkness")
	var targets := _spell_effect_targets()
	for target in targets:
		for source_id_value in active_spell_zones.keys():
			var source_id := str(source_id_value)
			if str(active_spell_zones[source_id].get("spell_id", "")) == "darkness":
				CombatAction.remove_condition_source(target, source_id, ["darkness_obscured"])
	for source_id_value in active_spell_zones.keys():
		var source_id := str(source_id_value)
		var zone: Dictionary = active_spell_zones[source_id]
		if str(zone.get("spell_id", "")) != "darkness":
			continue
		var zone_coords: Array = zone.get("coords", [])
		for target in targets:
			if _spell_zone_target_hex(target) in zone_coords:
				CombatAction.apply_condition(target, "darkness_obscured", 70000, source_id)


func _advance_cloudkill_zones_for_caster(caster: Character) -> void:
	if caster == null:
		return
	var caster_hex := Vector2i.ZERO
	for player_entity in player_entities:
		if player_entity.get("character") == caster:
			caster_hex = player_entity.get("hex_position", Vector2i.ZERO)
			break
	SharedZones.expire_strike_conditions(self, caster)
	await SharedZones.drift_for_caster(self, caster, caster_hex)
	var current_turn := _current_spell_trigger_turn()
	for source_value in active_spell_zones.keys().duplicate():
		var source_id := str(source_value)
		var zone: Dictionary = active_spell_zones.get(source_id, {})
		# Legacy native Cloudkill zones from older saves.
		if bool(zone.get("shared_zone", false)) or str(zone.get("spell_id", "")) != "cloudkill" or str(zone.get("caster_id", "")) != caster.character_id:
			continue
		if str(zone.get("last_move_turn", "")) == current_turn:
			continue
		var old_center: Vector2i = zone.get("center", Vector2i.ZERO)
		var destination := old_center
		var best_distance := HexUtils.get_distance(caster_hex, destination)
		for direction in HexUtils.DIRECTIONS:
			var candidate: Vector2i = old_center + direction * 2
			var candidate_distance := HexUtils.get_distance(caster_hex, candidate)
			if candidate_distance > best_distance:
				best_distance = candidate_distance
				destination = candidate
		var old_coords: Array = zone.get("coords", []).duplicate()
		var new_coords := Targeting.get_sphere_targets(destination, int(zone.get("radius_hexes", 4)), hex_grid)
		zone["center"] = destination
		zone["coords"] = new_coords
		zone["last_move_turn"] = current_turn
		hud.add_log("[color=olive]Cloudkill drifts 10 feet away from %s.[/color]" % caster.character_name)
		await _resolve_cloudkill_area_movement(zone, old_coords, new_coords)
	refresh_grid.call()


func _cloud_of_daggers_can_move(zone: Dictionary) -> bool:
	return str(zone.get("cast_turn", "")) != _current_spell_trigger_turn()


func _moonbeam_zone_source_for_caster(caster: Character) -> String:
	return source_for_caster(caster, "moonbeam")


func _moonbeam_can_move(zone: Dictionary) -> bool:
	return str(zone.get("cast_turn", "")) != _current_spell_trigger_turn()


func _release_moonbeam_shape_lock(target, source_id: String, zone: Dictionary) -> void:
	var lock_source := "%s:shape_lock" % source_id
	CombatAction.remove_condition_source(target, lock_source, ["moonbeam_shape_lock"])
	var locked_targets: Array = zone.get("shape_locked_targets", [])
	locked_targets.erase(target)
	zone["shape_locked_targets"] = locked_targets


func _resolve_moonbeam_area_movement(zone: Dictionary, old_coords: Array, new_coords: Array) -> void:
	var source_id := str(zone.get("source_id", ""))
	for target in zone.get("shape_locked_targets", []).duplicate():
		var target_hex: Vector2i = _position_for_spell_target(target)
		if target_hex in old_coords and target_hex not in new_coords:
			_release_moonbeam_shape_lock(target, source_id, zone)
	for coord in new_coords:
		if coord in old_coords:
			continue
		var target = _spell_target_at_hex(coord)
		if target != null:
			await SpellZoneTerrain._resolve_moonbeam_zone_save(self, target, zone)


func _position_for_spell_target(target) -> Vector2i:
	if target is Character:
		for entity in player_entities:
			if entity.get("character") == target:
				return entity.get("hex_position", Vector2i.ZERO)
	elif target is Dictionary:
		return target.get("hex_position", Vector2i.ZERO)
	return Vector2i.ZERO


func _remove_spell_zone(source_id: String) -> void:
	var zone: Dictionary = active_spell_zones.get(source_id, {})
	zone["_trigger_ended"] = true
	if bool(zone.get("shared_zone", false)): SharedZones.on_removed(self, zone)
	if str(zone.get("spell_id", "")) == "black_tentacles":
		for target in zone.get("restrained_targets", []):
			CombatAction.remove_condition_source(target, source_id, ["restrained"])
	if str(zone.get("spell_id", "")) == "conjure_elemental":
		for target in zone.get("restrained_targets", []):
			CombatAction.remove_condition_source(target, source_id, ["restrained"])
	if str(zone.get("spell_id", "")) == "conjure_fey" and not bool(zone.get("shared_zone", false)):
		for target in zone.get("frightened_targets", []):
			CombatAction.remove_condition_source(target, source_id, ["frightened"])
	if str(zone.get("spell_id", "")) == "conjure_woodland_beings":
		var caster := _spell_zone_caster(zone)
		if caster != null:
			caster.feature_uses.erase("conjure_woodland_beings_disengage_source_id")
	for target in _spell_effect_targets():
		for condition in ["fog_cloud_obscured", "darkness_obscured"]:
			if _has_spell_condition_source(target, source_id, condition):
				CombatAction.remove_condition_source(target, source_id, [condition])
	hex_grid.obscurement_sources.erase(source_id)
	active_spell_zones.erase(source_id)
	hex_grid.remove_difficult_terrain(source_id)
	hex_grid.remove_movement_cost_override(source_id)
	if str(zone.get("spell_id", "")) == "fog_cloud":
		_refresh_fog_cloud_conditions()
	if str(zone.get("spell_id", "")) == "darkness":
		_refresh_darkness_conditions()


func _tick_spell_zones() -> void:
	for source_id_value in active_spell_zones.keys().duplicate():
		var source_id := str(source_id_value)
		var zone: Dictionary = active_spell_zones[source_id]
		if int(zone.get("rounds_remaining", 0)) < 0:
			continue
		zone["rounds_remaining"] = int(zone.get("rounds_remaining", 0)) - 1
		if int(zone["rounds_remaining"]) <= 0:
			var spell_id := str(zone.get("spell_id", ""))
			var is_concentration_zone := bool(zone.get("concentration", spell_id in ["spike_growth", "entangle", "moonbeam", "sleet_storm", "wall_of_fire", "cloud_of_daggers", "cloudkill", "fog_cloud", "darkness", "conjure_animals", "conjure_celestial", "conjure_elemental", "conjure_fey", "conjure_minor_elementals", "conjure_woodland_beings", "spirit_guardians", "aura_of_life", "antilife_shell"]))
			if is_concentration_zone:
				var caster := _spell_zone_caster(zone)
				if caster != null and str(caster.concentrating_on.get("spell_id", "")) == spell_id:
					end_concentration.call(caster)
				else:
					_remove_spell_zone(source_id)
				hud.add_log("[color=gray]The %s area expires.[/color]" % str(zone.get("spell_id", "Spell zone")).capitalize())
			else:
				_remove_spell_zone(source_id)
				hud.add_log("[color=gray]The %s area expires.[/color]" % str(zone.get("spell_id", "Spell zone")).capitalize())
	refresh_grid.call()
	highlight_reachable.call()


func _resolve_cloud_of_daggers_area_movement(zone: Dictionary, old_coords: Array, new_coords: Array) -> Array[Dictionary]:
	var results: Array[Dictionary] = []
	for coord in new_coords:
		if coord in old_coords:
			continue
		var target = _spell_target_at_hex(coord)
		if target != null:
			results.append(await SpellZoneTerrain._resolve_cloud_of_daggers_damage(self, target, zone))
	return results


func _resolve_cloudkill_area_movement(zone: Dictionary, old_coords: Array, new_coords: Array) -> Array[Dictionary]:
	var results: Array[Dictionary] = []
	for coord in new_coords:
		if coord in old_coords:
			continue
		var target = _spell_target_at_hex(coord)
		if target != null:
			results.append(await SpellZoneTerrain._resolve_cloudkill_zone_save(self, target, zone))
	return results


func _spell_zone_caster(zone: Dictionary) -> Character:
	for player_entity in player_entities:
		var candidate: Character = player_entity.get("character")
		if candidate != null and candidate.character_id == str(zone.get("caster_id", "")):
			return candidate
	return null


## The `repels` rule of a zone that holds creatures back: a shared zone's data,
## or the fixed rule of a legacy native Antilife Shell zone from an older save.
func _repel_rule(zone) -> Dictionary:
	if typeof(zone) != TYPE_DICTIONARY: return {}
	if bool(zone.get("shared_zone", false)):
		var r: Variant = SharedZones.rule(DataLoader.get_spell(str(zone.get("spell_id", "")))).get("repels", {})
		return r if r is Dictionary else {}
	if str(zone.get("spell_id", "")) == "antilife_shell":
		return {"exempt_creature_types": ["construct", "undead"], "blocks_melee_across": true, "ends_if_forced_through": true}
	return {}


func _antilife_shell_affects(target) -> bool:
	return _repel_affects({"exempt_creature_types": ["construct", "undead"]}, target)


func _repel_affects(repel: Dictionary, target) -> bool:
	if target == null:
		return false
	var target_type := ""
	if target is Character:
		target_type = target.get_creature_type()
	else:
		target_type = str(target.get("creature_type", ""))
	return target_type not in repel.get("exempt_creature_types", [])


func _repel_zone_blocks_crossing(target, from_hex: Vector2i, to_hex: Vector2i) -> bool:
	if from_hex == to_hex:
		return false
	for zone in active_spell_zones.values():
		var repel := _repel_rule(zone)
		if repel.is_empty() or not _repel_affects(repel, target):
			continue
		var caster := _spell_zone_caster(zone)
		if caster == null:
			continue
		if target is Character and caster == target:
			continue
		var center := _character_combat_hex(caster)
		var radius := int(zone.get("radius_hexes", 2))
		var was_inside := HexUtils.get_distance(from_hex, center) <= radius
		var is_inside := HexUtils.get_distance(to_hex, center) <= radius
		if was_inside != is_inside:
			return true
	return false


func _repel_zone_blocks_melee(attacker, from_hex: Vector2i, target_hex: Vector2i, weapon_data: Dictionary) -> bool:
	var properties: Array = weapon_data.get("properties", [])
	if int(weapon_data.get("range", 1)) > 1 or "reach" in properties:
		return false
	for zone in active_spell_zones.values():
		var repel := _repel_rule(zone)
		if repel.is_empty() or not bool(repel.get("blocks_melee_across", false)) or not _repel_affects(repel, attacker):
			continue
		var caster := _spell_zone_caster(zone)
		if caster == null:
			continue
		var center := _character_combat_hex(caster)
		var radius := int(zone.get("radius_hexes", 2))
		if (HexUtils.get_distance(from_hex, center) <= radius) != (HexUtils.get_distance(target_hex, center) <= radius):
			return true
	return false


## True when moving a repelling zone from old_center to new_center would force
## an affected creature through its edge (the zone then ends instead).
func _repel_forced_through(zone: Dictionary, caster, old_center: Vector2i, new_center: Vector2i) -> bool:
	var repel := _repel_rule(zone)
	if not bool(repel.get("ends_if_forced_through", false)):
		return false
	var radius := int(zone.get("radius_hexes", 2))
	for entry in player_entities + monster_entities:
		var affected = entry.get("character") if entry.has("character") else entry
		if affected == null or (affected is Character and affected == caster) or not _repel_affects(repel, affected):
			continue
		if affected is Character and not affected.is_alive:
			continue
		if affected is Dictionary and not bool(affected.get("is_alive", false)):
			continue
		var hex: Vector2i = entry.get("hex_position", Vector2i.ZERO)
		if (HexUtils.get_distance(hex, old_center) <= radius) != (HexUtils.get_distance(hex, new_center) <= radius):
			return true
	return false


func _resolve_spell_zone_entries(target, from_hex: Vector2i, to_hex: Vector2i, airborne: bool = false) -> Array[Dictionary]:
	var results: Array[Dictionary] = []
	if from_hex == to_hex:
		return results
	var movement_event := _movement_event(target, from_hex, to_hex)
	if target is Character and not movement_event.is_empty():
		BreathRules.sync(target, BreathRules.medium(LocalRoomCombat.room(), target, to_hex, _room_altitude(target, to_hex)))
	var declared := _claim_trigger_areas(target, from_hex, to_hex, "movement", movement_event)
	var room_areas := LocalRoomCombat.enter_room_areas(target, from_hex, to_hex, movement_event, _trigger_clocks(), _movement_kind(target), _trigger_actor_id(target), _room_altitude(target, to_hex) if not airborne else 2147483647, _crosses_slowly(target))
	if not airborne:
		var heat := await _resolve_room_surface_heat(target, to_hex, movement_event)
		if not heat.is_empty(): results.append(heat)
	results.append_array(await _resolve_trigger_deliveries(target, declared))
	for area in room_areas:
		if area.has("trigger_policies"):
			results.append_array(await _resolve_trigger_deliveries(target, [area]))
			continue
		var aftermath := LocalRoomAreas.resolve_aftermath_entry(area, target)
		if aftermath.is_empty(): continue
		results.append(aftermath)
		var damage := int(aftermath.get("resolved", 0))
		hud.add_log("%s takes %d %s damage entering %s." % [target.character_name if target is Character else str(target.get("name", "The creature")), damage, str(aftermath.damage_type).capitalize(), str(area.hazard_kind)])
		if target is Character:
			if int(aftermath.get("resolved", 0)) > 0: await check_concentration.call(target, int(aftermath.resolved))
			if not target.is_alive: end_concentration.call(target)
		elif int(target.get("current_hp", 0)) <= 0:
			tracker.remove_combatant(str(target.get("id", "")))
			enemy_defeated.call(target, null)
	var room_alert := LocalRoomRules._alarm_alert_text(room_areas)
	if not room_alert.is_empty():
		hud.add_log("[color=yellow]%s[/color]" % room_alert.strip_edges())
	for source_value in active_spell_zones.keys().duplicate():
		var source_id := str(source_value)
		var zone: Dictionary = active_spell_zones[source_id]
		if bool(zone.get("shared_zone", false)):
			continue
		if str(zone.get("spell_id", "")) == "antilife_shell":
			var shell_caster := _spell_zone_caster(zone)
			if target is Character and target == shell_caster:
				var old_center: Vector2i = zone.get("center", from_hex)
				var shell_radius := int(zone.get("radius_hexes", 2))
				var forced_through := false
				for player_entity in player_entities:
					var affected: Character = player_entity.get("character")
					if affected == null or affected == shell_caster or not affected.is_alive or not _antilife_shell_affects(affected):
						continue
					var affected_hex: Vector2i = player_entity.get("hex_position", Vector2i.ZERO)
					if (HexUtils.get_distance(affected_hex, old_center) <= shell_radius) != (HexUtils.get_distance(affected_hex, to_hex) <= shell_radius):
						forced_through = true
						break
				if not forced_through:
					for affected in monster_entities:
						if not bool(affected.get("is_alive", false)) or not _antilife_shell_affects(affected):
							continue
						var affected_hex: Vector2i = affected.get("hex_position", Vector2i.ZERO)
						if (HexUtils.get_distance(affected_hex, old_center) <= shell_radius) != (HexUtils.get_distance(affected_hex, to_hex) <= shell_radius):
							forced_through = true
							break
				if forced_through:
					end_concentration.call(shell_caster)
				else:
					zone["center"] = to_hex
		elif str(zone.get("spell_id", "")) == "moonbeam":
			if to_hex in zone.get("coords", []) and from_hex not in zone.get("coords", []):
				results.append(await SpellZoneTerrain._resolve_moonbeam_zone_save(self, target, zone))
			elif from_hex in zone.get("coords", []) and to_hex not in zone.get("coords", []):
				_release_moonbeam_shape_lock(target, source_id, zone)
		elif str(zone.get("spell_id", "")) == "grease" and not airborne and to_hex in zone.get("coords", []) and from_hex not in zone.get("coords", []):
			results.append(await SpellZoneTerrain._resolve_spell_zone_save(self, target, zone))
		elif str(zone.get("spell_id", "")) == "black_tentacles" and not airborne and to_hex in zone.get("coords", []) and from_hex not in zone.get("coords", []):
			results.append(await SpellZoneTerrain._resolve_black_tentacles_zone_save(self, target, zone))
		elif str(zone.get("spell_id", "")) == "sleet_storm" and to_hex in zone.get("coords", []) and from_hex not in zone.get("coords", []):
			results.append(await SpellZoneTerrain._resolve_sleet_storm_zone_save(self, target, zone))
		elif str(zone.get("spell_id", "")) == "wall_of_fire" and to_hex in zone.get("coords", []) and from_hex not in zone.get("coords", []):
			results.append(await SpellZoneTerrain._resolve_wall_of_fire_damage(self, target, zone))
		elif str(zone.get("spell_id", "")) == "cloud_of_daggers" and to_hex in zone.get("coords", []) and from_hex not in zone.get("coords", []):
			results.append(await SpellZoneTerrain._resolve_cloud_of_daggers_damage(self, target, zone))
		elif str(zone.get("spell_id", "")) == "cloudkill" and to_hex in zone.get("coords", []) and from_hex not in zone.get("coords", []):
			results.append(await SpellZoneTerrain._resolve_cloudkill_zone_save(self, target, zone))
		elif str(zone.get("spell_id", "")) == "conjure_animals" and to_hex in zone.get("coords", []) and from_hex not in zone.get("coords", []):
			results.append(await SpellZoneConjurations._resolve_conjure_animals_zone_save(self, target, zone))
		elif str(zone.get("spell_id", "")) == "conjure_woodland_beings":
			var caster := _spell_zone_caster(zone)
			var radius := int(zone.get("radius_hexes", 2))
			if target is Character and caster == target:
				zone["center"] = to_hex
				results.append_array(await _resolve_conjure_woodland_beings_area_movement(zone, from_hex, to_hex))
			elif caster != null and HexUtils.get_distance(from_hex, _character_combat_hex(caster)) > radius and HexUtils.get_distance(to_hex, _character_combat_hex(caster)) <= radius:
				results.append(await SpellZoneConjurations._resolve_conjure_woodland_beings_zone_save(self, target, zone))
		elif str(zone.get("spell_id", "")) == "spirit_guardians":
			var caster := _spell_zone_caster(zone)
			var radius := int(zone.get("radius_hexes", 3))
			if target is Character and caster == target:
				zone["center"] = to_hex
				results.append_array(await _resolve_spirit_guardians_area_movement(zone, from_hex, to_hex))
			elif caster != null and HexUtils.get_distance(from_hex, _character_combat_hex(caster)) > radius and HexUtils.get_distance(to_hex, _character_combat_hex(caster)) <= radius:
				results.append(await SpellZoneConjurations._resolve_spirit_guardians_zone_save(self, target, zone))
		elif str(zone.get("spell_id", "")) == "conjure_celestial" and to_hex in zone.get("coords", []) and from_hex not in zone.get("coords", []):
			results.append(await SpellZoneConjurations._resolve_conjure_celestial_zone_trigger(self, target, zone))
		elif str(zone.get("spell_id", "")) == "conjure_elemental" and to_hex in zone.get("coords", []) and from_hex not in zone.get("coords", []):
			results.append(await SpellZoneConjurations._resolve_conjure_elemental_save(self, target, zone))
	if target is Character and _conjure_animals_zone_source_for_caster(target) != "":
		_refresh_conjure_animals_strength_advantage(target)
	# Shared zones: aura follow, entry triggers, then conditions that follow being inside.
	results.append_array(await SharedZones.follow_caster(self, target, from_hex, to_hex))
	var entered := false
	for zone in active_spell_zones.values():
		if bool(zone.get("shared_zone", false)) and to_hex in zone.get("coords", []) and from_hex not in zone.get("coords", []): entered = true
	if entered: results.append_array(await SharedZones.trigger(self, target, to_hex, "enter", airborne))
	SharedZones.refresh_inside(self)
	return results


func _resolve_spell_zone_movement(target, to_hex: Vector2i) -> Array[Dictionary]:
	var results: Array[Dictionary] = []
	results.append_array(await SharedZones.trigger(self, target, to_hex, "move"))
	for zone in active_spell_zones.values():
		if bool(zone.get("shared_zone", false)):
			continue
		if str(zone.get("spell_id", "")) != "spike_growth" or to_hex not in zone.get("coords", []):
			continue
		var caster := _spell_zone_caster(zone)
		if caster == null:
			continue
		var damage_details := Dice.parse_dice_details(str(zone.get("damage_formula", "2d4")), {}, caster)
		var amount := int(damage_details.get("final_total", 0))
		var damage_result := CombatAction.resolve_spell_damage_occurrence(target, amount, "piercing", caster)
		var damage_taken := int(damage_result.get("resolved", 0))
		var target_name: String = target.character_name if target is Character else str(target.get("name", "The creature"))
		hud.add_log("[color=red]%s takes %d Piercing damage from Spike Growth (%s).[/color]" % [target_name, int(damage_result.get("damage", 0)), str(zone.get("damage_formula", "2d4"))])
		if target is Character and damage_taken > 0:
			await check_concentration.call(target, damage_taken)
		elif target is Dictionary and int(target.get("current_hp", 0)) <= 0 and bool(target.get("is_alive", true)):
			target["is_alive"] = false
			tracker.remove_combatant(str(target.get("id", "")))
			enemy_defeated.call(target, caster)
		results.append({"spell_id": "spike_growth", "damage": int(damage_result.get("damage", 0)), "hex": to_hex})
		if target is Character and not target.is_alive:
			end_concentration.call(target)
	return results


func _resolve_spell_zone_path(target, path: Array) -> Array[Dictionary]:
	var results: Array[Dictionary] = []
	for index in range(1, path.size()):
		results.append_array(await _resolve_spell_zone_entries(target, path[index - 1], path[index]))
		results.append_array(await _resolve_spell_zone_movement(target, path[index]))
	return results


func finish_ground_fire() -> void:
	var room := LocalRoomCombat.room()
	if room.is_empty():
		ground_fire_deadlines.clear()
		return
	for area in room.get("areas", []):
		if ground_fire_deadlines.has(area.id):
			area.expires_at_seconds = int(ground_fire_deadlines[area.id].room_deadline)
	ground_fire_deadlines.clear()
	LocalRoomAreas.expire(room, int(GameManager.campaign_elapsed_seconds))


func _resolve_spell_zone_end_turn(target, coord: Vector2i) -> Array[Dictionary]:
	var results: Array[Dictionary] = []
	var event_id := _turn_boundary_event(_trigger_actor_id(target), "end_turn")
	var declared := _claim_trigger_areas(target, coord, coord, "end_turn", event_id)
	var room_deliveries := LocalRoomAreas.turn_event(LocalRoomCombat.room(), _trigger_actor_id(target), coord, "end_turn", _trigger_clocks(), PhysicalFactsRules.get_plane(target, {"plane": PhysicalFactsRules.get_plane(LocalRoomCombat.room())}), event_id, _room_altitude(target, coord))
	results.append_array(await _resolve_trigger_deliveries(target, declared))
	results.append_array(await _resolve_trigger_deliveries(target, room_deliveries))
	for area_id in ground_fire_deadlines.keys():
		var deadline: Dictionary = ground_fire_deadlines[area_id]
		if deadline.owner == _trigger_actor_id(target) and tracker.current_round >= int(deadline.round):
			LocalRoomAreas.remove(LocalRoomCombat.room(), str(area_id))
			ground_fire_deadlines.erase(area_id)
	var heat := await _resolve_room_surface_heat(target, coord, event_id)
	if not heat.is_empty(): results.append(heat)
	for zone in active_spell_zones.values():
		if bool(zone.get("shared_zone", false)):
			continue
		if str(zone.get("spell_id", "")) == "moonbeam" and coord in zone.get("coords", []):
			results.append(await SpellZoneTerrain._resolve_moonbeam_zone_save(self, target, zone))
		elif str(zone.get("spell_id", "")) == "grease" and coord in zone.get("coords", []):
			results.append(await SpellZoneTerrain._resolve_spell_zone_save(self, target, zone))
		elif str(zone.get("spell_id", "")) == "black_tentacles" and coord in zone.get("coords", []):
			results.append(await SpellZoneTerrain._resolve_black_tentacles_zone_save(self, target, zone))
		elif str(zone.get("spell_id", "")) == "wall_of_fire" and coord in zone.get("dangerous_coords", zone.get("coords", [])):
			results.append(await SpellZoneTerrain._resolve_wall_of_fire_damage(self, target, zone, false))
		elif str(zone.get("spell_id", "")) == "cloud_of_daggers" and coord in zone.get("coords", []):
			results.append(await SpellZoneTerrain._resolve_cloud_of_daggers_damage(self, target, zone))
		elif str(zone.get("spell_id", "")) == "cloudkill" and coord in zone.get("coords", []):
			results.append(await SpellZoneTerrain._resolve_cloudkill_zone_save(self, target, zone))
		elif str(zone.get("spell_id", "")) == "conjure_animals" and coord in zone.get("coords", []):
			results.append(await SpellZoneConjurations._resolve_conjure_animals_zone_save(self, target, zone))
		elif str(zone.get("spell_id", "")) == "conjure_woodland_beings":
			var caster := _spell_zone_caster(zone)
			if caster != null and HexUtils.get_distance(coord, _character_combat_hex(caster)) <= int(zone.get("radius_hexes", 2)):
				results.append(await SpellZoneConjurations._resolve_conjure_woodland_beings_zone_save(self, target, zone))
		elif str(zone.get("spell_id", "")) == "spirit_guardians":
			var caster := _spell_zone_caster(zone)
			if caster != null and HexUtils.get_distance(coord, _character_combat_hex(caster)) <= int(zone.get("radius_hexes", 3)):
				results.append(await SpellZoneConjurations._resolve_spirit_guardians_zone_save(self, target, zone))
		elif str(zone.get("spell_id", "")) == "conjure_celestial" and coord in zone.get("coords", []):
			results.append(await SpellZoneConjurations._resolve_conjure_celestial_zone_trigger(self, target, zone))
	results.append_array(await SharedZones.trigger(self, target, coord, "end_turn"))
	return results


func _room_altitude(target, position: Vector2i) -> int:
	var state := LocalRoomCombat.room()
	var altitude := LocalRoomRules.elevation_feet(state, position)
	if target is Character:
		for entity in player_entities:
			if entity.get("character") == target:
				altitude = int(entity.get("altitude_feet", altitude))
	elif target is Dictionary:
		altitude = int(target.get("altitude_feet", altitude))
	return altitude


func _resolve_room_surface_heat(target, position: Vector2i, event: String) -> Dictionary:
	var state := LocalRoomCombat.room()
	if state.is_empty() or event.is_empty(): return {}
	var key := JSON.stringify([_trigger_actor_id(target), event])
	if heat_events.has(key): return {}
	if not state.get("cell_terrains", []).any(func(cell): return cell.has("heat_damage_formula") and LocalRoomRules.coord(cell.position) == position): return {}
	heat_events[key] = true
	var monster_was_alive: bool = target is Dictionary and target.get("is_alive", true)
	var outcome := LocalRoomRules.resolve_surface_heat(state, target, position, _room_altitude(target, position))
	if outcome.is_empty(): return {}
	var damage := int(outcome.get("damage", 0))
	var target_name: String = target.character_name if target is Character else str(target.get("name", "The creature"))
	hud.add_log("%s takes %d Fire damage from the hot surface (%s)." % [target_name, damage, outcome.get("damage_formula", "")])
	if target is Character:
		if damage > 0: await check_concentration.call(target, damage)
		if not target.is_alive: end_concentration.call(target)
	elif monster_was_alive and int(target.get("current_hp", 0)) <= 0:
		target["is_alive"] = false
		tracker.remove_combatant(str(target.get("id", "")))
		enemy_defeated.call(target, null)
	return outcome


func _resolve_spell_zone_start_turn(target, coord: Vector2i) -> Array[Dictionary]:
	var results: Array[Dictionary] = []
	var event_id := _turn_boundary_event(_trigger_actor_id(target), "start_turn")
	var declared := _claim_trigger_areas(target, coord, coord, "start_turn", event_id)
	var room_deliveries := LocalRoomAreas.turn_event(LocalRoomCombat.room(), _trigger_actor_id(target), coord, "start_turn", _trigger_clocks(), PhysicalFactsRules.get_plane(target, {"plane": PhysicalFactsRules.get_plane(LocalRoomCombat.room())}), event_id, _room_altitude(target, coord))
	results.append_array(await _resolve_trigger_deliveries(target, declared))
	results.append_array(await _resolve_trigger_deliveries(target, room_deliveries))
	for source_id_value in active_spell_zones.keys().duplicate():
		var zone: Dictionary = active_spell_zones.get(str(source_id_value), {})
		if bool(zone.get("shared_zone", false)):
			continue
		if str(zone.get("spell_id", "")) == "sleet_storm" and coord in zone.get("coords", []):
			results.append(await SpellZoneTerrain._resolve_sleet_storm_zone_save(self, target, zone))
		elif str(zone.get("spell_id", "")) == "conjure_elemental":
			var source_id := str(zone.get("source_id", source_id_value))
			if _has_spell_condition_source(target, source_id):
				results.append(await SpellZoneConjurations._resolve_conjure_elemental_save(self, target, zone, true))
			elif not SpellZoneConjurations._conjure_elemental_has_restrained_target(self, zone) and HexUtils.get_distance(coord, zone.get("center", Vector2i.ZERO)) <= 2:
				results.append(await SpellZoneConjurations._resolve_conjure_elemental_save(self, target, zone))
		elif str(zone.get("spell_id", "")) == "aura_of_life" and target is Character and target.current_hp <= 0:
			var caster := _spell_zone_caster(zone)
			var target_id := _spell_zone_target_id(target)
			var last_revive_turn_by_target: Dictionary = zone.get("last_revive_turn_by_target", {})
			var current_turn := _current_spell_trigger_turn()
			if caster != null and caster != target and _aura_of_life_allows_hp_maximum(target) and str(last_revive_turn_by_target.get(target_id, "")) != current_turn and HexUtils.get_distance(coord, _character_combat_hex(caster)) <= int(zone.get("radius_hexes", 6)):
				last_revive_turn_by_target[target_id] = current_turn
				zone["last_revive_turn_by_target"] = last_revive_turn_by_target
				var restored: int = target.heal(1)
				if restored > 0:
					hud.add_log("[color=green]Aura of Life restores 1 Hit Point to %s at the start of their turn.[/color]" % target.character_name)
					results.append({"spell_id": "aura_of_life", "healing": restored, "target_id": target_id})
	results.append_array(await SharedZones.trigger(self, target, coord, "start_turn"))
	return results


func _has_creature_at(coord: Vector2i) -> bool:
	for player in player_entities:
		var character: Character = player.get("character")
		if player.get("hex_position", Vector2i.ZERO) == coord and character != null and character.is_alive:
			return true
	for monster in monster_entities:
		if monster.get("hex_position", Vector2i.ZERO) == coord and monster.get("is_alive", false):
			return true
	return false


func _is_occupied_hex(active_character: Character, coord: Vector2i) -> bool:
	var active_steed_owner: Character = null
	for player in player_entities:
		if player.get("character") == active_character and player.get("is_steed", false):
			active_steed_owner = player.get("steed_owner")
			break
	for player in player_entities:
		var candidate: Character = player.get("character")
		var is_mounted_pair := false
		if player.get("is_steed", false) and player.get("steed_owner") == active_character:
			is_mounted_pair = PaladinRules.find_steed_is_mounted(active_character)
		elif active_steed_owner != null and candidate == active_steed_owner:
			is_mounted_pair = PaladinRules.find_steed_is_mounted(active_steed_owner)
		if not is_mounted_pair and candidate != active_character and player.get("hex_position", Vector2i.ZERO) == coord and candidate != null and candidate.is_alive and not CombatAction.has_condition(candidate, "ethereal") and not CombatAction.has_marker(candidate, "gaseous_movement"):
			return true
	for monster in monster_entities:
		if monster.get("hex_position", Vector2i.ZERO) == coord and monster.get("is_alive", false):
			return true
	for zone in active_spell_zones.values():
		if str(zone.get("spell_id", "")) == "conjure_fey" and not bool(zone.get("shared_zone", false)) and zone.get("center", Vector2i.ZERO) == coord:
			return true
	return SharedZones.space_taken(self, coord)


func _is_unoccupied_conjure_elemental_space(center: Vector2i) -> bool:
	if not hex_grid.has_tile(center):
		return false
	var spirit_space := Targeting.get_sphere_targets(center, 1, hex_grid)
	if spirit_space.size() < 7:
		return false
	for coord in spirit_space:
		for player in player_entities:
			var character: Character = player.get("character")
			if character != null and character.is_alive and player.get("hex_position", Vector2i.ZERO) == coord:
				return false
		for monster in monster_entities:
			if monster.get("is_alive", false) and monster.get("hex_position", Vector2i.ZERO) == coord:
				return false
		for zone in active_spell_zones.values():
			if str(zone.get("spell_id", "")) == "conjure_elemental" and coord in zone.get("coords", []):
				return false
	return true


## Source ids of ongoing spell areas covering a hex (any area whose spell has data).
func spell_areas_at(coord: Vector2i) -> Array[String]:
	var found: Array[String] = []
	for source_value in active_spell_zones.keys():
		var zone: Dictionary = active_spell_zones[source_value]
		var spell_id := str(zone.get("spell_id", ""))
		if spell_id.is_empty() or DataLoader.get_spell(spell_id).is_empty(): continue
		if coord in zone.get("coords", []): found.append(str(source_value))
	return found


## The level an area's spell was cast at: its saved slot, else the spell's own level.
func spell_area_level(source_id: String) -> int:
	var zone: Dictionary = active_spell_zones.get(source_id, {})
	return int(zone.get("slot_level", DataLoader.get_spell(str(zone.get("spell_id", ""))).get("level", 0)))


## Ends one spell area. When its caster is concentrating on that spell, the
## Concentration ends (so everything else the spell did ends with it).
func end_spell_area(source_id: String) -> void:
	var zone: Dictionary = active_spell_zones.get(source_id, {})
	if zone.is_empty(): return
	var spell_id := str(zone.get("spell_id", ""))
	var caster := _spell_zone_caster(zone)
	if caster != null and str(caster.concentrating_on.get("spell_id", "")) == spell_id and end_concentration.is_valid():
		end_concentration.call(caster)
	if active_spell_zones.has(source_id): _remove_spell_zone(source_id)
	if refresh_grid.is_valid(): refresh_grid.call()


func _spell_effect_targets() -> Array:
	var targets: Array = []
	for player in player_entities:
		if player.get("character") != null:
			targets.append(player["character"])
	targets.append_array(monster_entities)
	return targets


func end_area_concentration(caster: Character) -> void:
	var spell_id := str(caster.concentrating_on.get("spell_id", ""))
	var concentration_source := str(caster.concentrating_on.get("%s_source_id" % spell_id, ""))
	var removed_shared := false
	for source_value in active_spell_zones.keys().duplicate():
		var shared_zone: Dictionary = active_spell_zones.get(str(source_value), {})
		if bool(shared_zone.get("shared_zone", false)) and bool(shared_zone.get("concentration", false)) and str(shared_zone.get("spell_id", "")) == spell_id and str(shared_zone.get("caster_id", "")) == caster.character_id:
			if concentration_source.is_empty() or str(source_value) == concentration_source:
				_remove_spell_zone(str(source_value))
				removed_shared = true
	if removed_shared:
		LocalRoomCombat.remove_concentration(caster, spell_id, concentration_source)
		return
	# Keep the existing ownership policies. Older areas use caster ownership;
	# newer ones capture a source ID, with a fallback only for these spells.
	var all_caster_areas := spell_id in ["spike_growth", "moonbeam", "entangle"]
	var exact_source := spell_id in ["cloud_of_daggers", "cloudkill", "fog_cloud", "darkness", "wall_of_fire", "conjure_animals", "conjure_celestial", "antilife_shell"]
	var source_with_fallback := spell_id in ["black_tentacles", "sleet_storm", "conjure_elemental", "conjure_fey", "conjure_woodland_beings", "spirit_guardians", "aura_of_life", "conjure_minor_elementals"]
	if not (all_caster_areas or exact_source or source_with_fallback):
		LocalRoomCombat.remove_concentration(caster, spell_id, concentration_source)
		return
	LocalRoomCombat.remove_concentration(caster, spell_id, concentration_source)
	for source_value in active_spell_zones.keys().duplicate():
		var source_id := str(source_value)
		var zone: Dictionary = active_spell_zones.get(source_id, {})
		if str(zone.get("spell_id", "")) != spell_id or str(zone.get("caster_id", "")) != caster.character_id:
			continue
		var owned := all_caster_areas or source_id == concentration_source
		if source_with_fallback and concentration_source.is_empty() and bool(zone.get("concentration", false)):
			owned = true
		if not owned:
			continue
		if spell_id == "moonbeam":
			for target in zone.get("shape_locked_targets", []):
				CombatAction.remove_condition_source(target, "%s:shape_lock" % source_id, ["moonbeam_shape_lock"])
		if spell_id == "entangle":
			for target in zone.get("restrained_targets", []):
				CombatAction.remove_condition_source(target, source_id, ["restrained"])
		_remove_spell_zone(source_id)
	if spell_id == "conjure_animals":
		caster.feature_uses.erase("conjure_animals_strength_advantage")
		caster.feature_uses.erase("conjure_animals_moved_this_turn")
		caster.feature_uses.erase("conjure_animals_pack_moved_this_turn")
	if spell_id == "conjure_celestial":
		caster.feature_uses.erase("conjure_celestial_moved_this_turn")
		caster.feature_uses.erase("conjure_celestial_pillar_moved_this_turn")


func source_for_caster(caster: Character, spell_id: String) -> String:
	if caster == null:
		return ""
	for source_value in active_spell_zones:
		var zone: Dictionary = active_spell_zones[source_value]
		if str(zone.get("spell_id", "")) == spell_id and str(zone.get("caster_id", "")) == caster.character_id:
			return str(source_value)
	return ""


func _enemy_movement_cost(coord: Vector2i, mover_id: String = "") -> float:
	var cost := hex_grid.get_hex_cost(coord)
	if not hex_grid.is_difficult_terrain(coord):
		cost += SharedZones.enemy_extra_movement_cost(self, coord, mover_id)
		for source_id_value in active_spell_zones:
			var zone: Dictionary = active_spell_zones[source_id_value]
			if str(zone.get("spell_id", "")) != "conjure_minor_elementals" or not bool(zone.get("enemy_difficult_terrain", false)):
				continue
			var caster := _spell_zone_caster(zone)
			if caster != null and HexUtils.get_distance(coord, _character_combat_hex(caster)) <= int(zone.get("radius_hexes", 3)):
				cost += 1.0
	var mover = _conjure_fey_target_by_id(mover_id)
	if mover != null and SharedZones.halves_speed_at(self, mover, coord):
		cost *= 2.0
		return cost
	for zone in active_spell_zones.values():
		if bool(zone.get("shared_zone", false)) or str(zone.get("spell_id", "")) != "spirit_guardians" or not SpellZoneConjurations._spirit_guardians_zone_affects_target(self, zone, mover_id):
			continue
		var caster := _spell_zone_caster(zone)
		if caster != null and HexUtils.get_distance(coord, _character_combat_hex(caster)) <= int(zone.get("radius_hexes", 3)):
			cost *= 2.0
			break
	return cost

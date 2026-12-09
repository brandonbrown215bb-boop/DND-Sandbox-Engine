## Shared combat visibility checks for authored darkness and creature senses.
class_name CombatPerception
extends RefCounted

const DARKVISION_FALLBACK_FEET := 60
static var _darkvision_regex: RegEx


static func configure_ambient_light(grid: HexGrid, illumination: String) -> void:
	if grid == null:
		return
	var normalized := illumination.to_lower()
	if normalized not in ["bright", "dim", "dark"]:
		normalized = "bright"
	for tile in grid.tiles.values():
		tile.custom_properties["ambient_illumination"] = normalized
	grid.queue_redraw()


static func emits_light_hexes(data: Variant) -> Dictionary:
	if not (data is Dictionary) or not (data as Dictionary).has("emits_light"):
		return {}
	var raw: Variant = (data as Dictionary)["emits_light"]
	if raw is bool:
		return {"bright": 2, "dim": 4, "color": Color(1.0, 0.72, 0.42)} if raw else {}
	if raw is int or raw is float:
		var b := maxi(0, int(raw))
		return {"bright": b, "dim": b * 2, "color": Color(1.0, 0.72, 0.42)} if b > 0 else {}
	if raw is Dictionary:
		var d: Dictionary = raw
		var bright := maxi(0, int(d.get("bright", d.get("bright_hexes", 0))))
		var dim := maxi(bright, int(d.get("dim", d.get("dim_hexes", 0))))
		if bright <= 0 and dim <= 0:
			return {}
		var col := Color(1.0, 0.72, 0.42)
		var c_raw: Variant = d.get("color", null)
		if c_raw is Color:
			col = c_raw
		elif c_raw is Array and (c_raw as Array).size() >= 3:
			col = Color(float(c_raw[0]), float(c_raw[1]), float(c_raw[2]))
		return {"bright": bright, "dim": dim, "color": col}
	return {}


static func illumination_level_at(grid: HexGrid, position: Vector2i) -> String:
	var ambient := "bright"
	if grid != null and grid.has_tile(position):
		ambient = str(grid.get_tile(position).custom_properties.get("ambient_illumination", "bright"))
	var level := ambient
	if level == "bright":
		return level
	for source in grid.entities if grid != null else []:
		var bright_radius := int(source.get("bright_light_radius_hexes", 0))
		var dim_radius := maxi(int(source.get("dim_light_radius_hexes", 0)), condition_dim_light_radius_hexes(source))
		var direct_emits := emits_light_hexes(source)
		if not direct_emits.is_empty():
			bright_radius = maxi(bright_radius, int(direct_emits["bright"]))
			dim_radius = maxi(dim_radius, int(direct_emits["dim"]))
		if source.get("character") is Character:
			var enh_light := CombatAction.active_weapon_enhancement_light_hexes(source["character"])
			if not enh_light.is_empty():
				bright_radius = maxi(bright_radius, int(enh_light["bright"]))
				dim_radius = maxi(dim_radius, int(enh_light["dim"]))
		if source.get("monster") is Dictionary:
			var mon_emits := emits_light_hexes(source["monster"])
			if not mon_emits.is_empty():
				bright_radius = maxi(bright_radius, int(mon_emits["bright"]))
				dim_radius = maxi(dim_radius, int(mon_emits["dim"]))
		if source.get("world_object") is Dictionary:
			var marked := ObjectMarkRules.light_hexes(source["world_object"])
			bright_radius = maxi(bright_radius, int(marked.get("bright", 0)))
			dim_radius = maxi(dim_radius, int(marked.get("dim", 0)))
			var obj_emits := emits_light_hexes(source["world_object"])
			if not obj_emits.is_empty():
				bright_radius = maxi(bright_radius, int(obj_emits["bright"]))
				dim_radius = maxi(dim_radius, int(obj_emits["dim"]))
		if bright_radius <= 0 and dim_radius <= 0:
			continue
		var source_pos: Vector2i = source.get("hex_position", Vector2i.ZERO)
		var distance := HexUtils.get_distance(source_pos, position)
		if distance > maxi(bright_radius, dim_radius):
			continue
		if not Targeting.has_line_of_sight(source_pos, position, grid):
			continue
		if bright_radius > 0 and distance <= bright_radius:
			return "bright"
		if dim_radius > 0 and distance <= dim_radius:
			level = "dim"
	return level


## Conditions that make a creature shed light (Faerie Fire's Outlined: Dim Light in a 10-foot radius).
const CONDITION_DIM_LIGHT_HEXES := {"outlined": 2, "starry_wisp": 2}

static func condition_dim_light_radius_hexes(entity: Dictionary) -> int:
	if entity.get("world_object") is Dictionary and CombatObjectRules.is_outlined(entity["world_object"]): return 2
	var creature = entity.get("character", entity.get("monster", entity))
	var radius := 0
	for condition in CONDITION_DIM_LIGHT_HEXES:
		var has: bool = creature.has_condition(condition) if creature is Character else (creature is Dictionary and CombatAction.has_condition(creature, condition))
		if has: radius = maxi(radius, int(CONDITION_DIM_LIGHT_HEXES[condition]))
	return radius


static func can_see_target(observer, target, observer_position: Vector2i, target_position: Vector2i, grid: HexGrid) -> bool:
	if observer == null or grid == null:
		return false
	if target != null and BorrowedSenses.plane(observer, grid) != BorrowedSenses.plane(target, grid): return false
	if _can_see(observer, target, observer_position, target_position, grid): return true
	if observer is Character:
		for view in BorrowedSenses.viewpoints(observer, grid, "see"):
			if _can_see(view.actor, target, view.position, target_position, grid, -1, false, "special" in view.get("policy", {}).get("senses", []), true): return true
	return false


## Render a phased actor's view without granting targeting across planes.
static func can_perceive_target(observer, target, origin: Vector2i, destination: Vector2i, grid: HexGrid) -> bool:
	if CombatAction.has_condition(observer, "ethereal") and BorrowedSenses.plane(target, grid) == grid.cover_plane:
		return HexUtils.get_distance(origin, destination) <= 12 and _can_see(observer, target, origin, destination, grid)
	return can_see_target(observer, target, origin, destination, grid)


static func sight_is_lightly_obscured(observer, position: Vector2i, grid: HexGrid, distance_feet: int) -> bool:
	if observer is Character:
		for view in BorrowedSenses.viewpoints(observer, grid, "see"):
			var allow_special: bool = "special" in view.get("policy", {}).get("senses", [])
			if _can_see(view.actor, null, view.position, position, grid, -1, false, allow_special, true) and not _direct_sight_is_lightly_obscured(view.actor, position, grid, HexUtils.get_distance(view.position, position) * 5, allow_special):
				return false
	return _direct_sight_is_lightly_obscured(observer, position, grid, distance_feet)


static func _direct_sight_is_lightly_obscured(observer, position: Vector2i, grid: HexGrid, distance_feet: int, allow_special := true) -> bool:
	if allow_special and (_has_blindsight(observer, distance_feet) or _has_truesight(observer, distance_feet) or _sees_magical_darkness(observer, distance_feet, "", {})): return false
	var light := illumination_level_at(grid, position)
	if light == "dark": return true
	var darkvision := _darkvision_range_feet(observer) if allow_special else 0
	return light == "dim" and (darkvision <= 0 or darkvision < distance_feet)


## Re-Hide must not use its own Invisible benefit to pass the location gate.
static func can_see_before_hide(observer, target, origin: Vector2i, destination: Vector2i, grid: HexGrid) -> bool:
	return _can_see(observer, target, origin, destination, grid, -1, true)


static func _can_see(observer, target, origin: Vector2i, destination: Vector2i, grid: HexGrid, distance_override: int = -1, ignore_hidden: bool = false, allow_special := true, borrowed := false) -> bool:
	if observer == null:
		return false
	if grid != null and not Targeting.has_line_of_sight(origin, destination, grid):
		return false
	var feet := distance_override if distance_override >= 0 else HexUtils.get_distance(origin, destination) * 5
	# Blindsight is sight without eyes; Truesight and See Invisibility still need eyes.
	if allow_special and _has_blindsight(observer, feet):
		return true
	if _has_condition(observer, "blinded"):
		return false
	if _has_condition(observer, "fog_cloud_obscured") or _has_condition(target, "fog_cloud_obscured"):
		return false
	var darkness_sources := {}
	if grid != null:
		var ray := Targeting.line_cells(origin, destination)
		for source in grid.obscurement_sources:
			var area: Dictionary = grid.obscurement_sources[source]
			if not ray.any(func(coord): return coord in area.get("coords", [])):
				continue
			if area.get("kind", "") == "fog":
				return false
			if area.get("kind", "") == "magical_darkness":
				darkness_sources[source] = area
	# Endpoint conditions remain supported for native/direct consumers.
	for entity in [observer, target]:
		if not _is_magically_obscured(entity): continue
		var sources: Dictionary = entity.condition_sources if entity is Character else entity.get("condition_sources", {})
		var grants: Dictionary = sources.get("darkness_obscured", {})
		if grants.is_empty(): darkness_sources["ordinary"] = {}
		for source in grants:
			if not darkness_sources.has(source): darkness_sources[source] = {}
	for source in darkness_sources:
		if not allow_special or (not _has_truesight(observer, feet) and not _sees_magical_darkness(observer, feet, str(source), darkness_sources[source])):
			return false
	var sees_invisible := allow_special and CombatAction.can_perceive_invisible(observer, feet)
	if target != null and CombatAction.is_invisible(target, not ignore_hidden) and not sees_invisible and (borrowed or not CombatAction.knows_location_by_source(observer, target)):
		return false
	return illumination_level_at(grid, destination) != "dark" or (allow_special and _sees_in_darkness(observer, feet))


## Location disclosure is encounter-local and belongs only to this observer.
## The receipt expires on movement or a new Hide, without removing Hidden.
static func reveal_location(observer, target, position: Vector2i, grid: HexGrid) -> void:
	var owner := CombatAction.actor_id(observer)
	var subject := CombatAction.actor_id(target)
	if grid == null or owner.is_empty() or subject.is_empty(): return
	if not grid.observer_locations.has(owner): grid.observer_locations[owner] = {}
	grid.observer_locations[owner][subject] = {"position": position, "revision": _concealment_revision(target)}


## Batch 009: a creature on the Ethereal Plane (an `untargetable` marker) can
## only be perceived by creatures there too.
static func on_other_plane(observer, target) -> bool:
	if target == null or observer == null or is_same(observer, target): return false
	return CombatAction.has_marker(target, "untargetable") != CombatAction.has_marker(observer, "untargetable")


static func can_locate_target(observer, target, origin: Vector2i, destination: Vector2i, grid: HexGrid) -> bool:
	if observer == null or target == null or grid == null: return false
	if BorrowedSenses.plane(observer, grid) != BorrowedSenses.plane(target, grid): return false
	if can_see_target(observer, target, origin, destination, grid) or has_required_sense(observer, target, origin, destination, grid, "tremorsense"):
		reveal_location(observer, target, destination, grid)
		return true
	if not _has_condition(target, "hidden") or CombatAction.knows_location_by_source(observer, target):
		# Encounter occupants have known locations until they Hide. Invisible is
		# not Hidden; hearing/guess-square controls are a separate host.
		return true
	var known: Dictionary = grid.observer_locations.get(CombatAction.actor_id(observer), {}).get(CombatAction.actor_id(target), {})
	return known.get("position") == destination and known.get("revision", -1) == _concealment_revision(target)


## A represented speaking target uses the existing verbal sound route.
## Legacy callers without a grid keep the endpoint condition check.
static func can_hear_target(observer, target, origin: Vector2i = Vector2i.ZERO, destination: Vector2i = Vector2i.ZERO, grid: HexGrid = null) -> bool:
	if observer == null or target == null or BorrowedSenses.plane(observer, grid) != BorrowedSenses.plane(target, grid): return false
	if grid != null:
		return not CombatNoiseRules.hearing_position(observer, origin, destination, grid,
			CombatNoiseRules.VERBAL_SOUND, target, {"plane": grid.cover_plane}).is_empty()
	return not (_has_condition(observer, "deafened") or _has_condition(observer, "silenced") or _has_condition(target, "silenced"))


static func invalidate_hidden_location(target) -> void:
	if not _has_condition(target, "hidden"): return
	if target is Character: target.concealment_revision += 1
	elif target is Dictionary: target["concealment_revision"] = int(target.get("concealment_revision", 0)) + 1


static func _concealment_revision(target) -> int:
	return int(target.concealment_revision) if target is Character else int(target.get("concealment_revision", 0))


## Attach live combat positions for weapon callers, including off-turn attacks.
static func weapon_decisions(grid: HexGrid, observer, target, decisions: Dictionary = {}, origin: Variant = null, destination: Variant = null) -> Dictionary:
	var result := decisions.duplicate()
	var actual: Variant = observer.feature_uses.get("monster_source", observer) if observer is Character else observer
	if origin == null: origin = _position(actual, grid)
	if destination == null: destination = _position(target, grid)
	if grid != null and origin is Vector2i and destination is Vector2i:
		result["weapon_visibility"] = {"grid":grid, "caster_position":origin, "target_position":destination, "observer":actual, "effect_plane":PhysicalFactsRules.get_plane(actual, {"plane":grid.cover_plane})}
	return result


static func _position(entity, grid: HexGrid) -> Variant:
	if entity is Dictionary: return entity.get("hex_position")
	if grid != null:
		for participant in grid.perception_participants:
			if participant.get("character") == entity: return participant.get("hex_position")
	return null


## Both directions use the same actual combatants, never a caster projection.
## Non-spatial native callers retain bounded endpoint-condition/sense behavior.
static func attack_visibility(attacker, target, distance_feet: int, context: Dictionary = {}) -> Dictionary:
	var spatial: Dictionary = context.get("spell_visibility", context.get("weapon_visibility", {}))
	var grid: HexGrid = spatial.get("grid")
	var origin: Vector2i = spatial.get("caster_position", Vector2i.ZERO)
	var destination: Vector2i = spatial.get("target_position", Vector2i.ZERO)
	var actual_attacker: Variant = spatial.get("observer", attacker)
	var sees_target := can_see_target(actual_attacker, target, origin, destination, grid) if grid != null else _can_see(actual_attacker, target, origin, destination, null, maxi(0, distance_feet))
	var sees_attacker := can_see_target(target, actual_attacker, destination, origin, grid) if grid != null else _can_see(target, actual_attacker, destination, origin, null, maxi(0, distance_feet))
	return {"advantage": not sees_attacker and not (target is Dictionary and target.get("is_object", false)), "disadvantage": not sees_target, "attacker_sees_target": sees_target, "target_sees_attacker": sees_attacker}


## Checks only senses with an existing production owner. Unknown sense names are
## unavailable instead of silently falling back to sight or a caller assertion.
static func has_required_sense(observer, target, observer_position: Vector2i, target_position: Vector2i, grid: HexGrid, sense: String) -> bool:
	if sense == "see": return can_see_target(observer, target, observer_position, target_position, grid)
	if sense == "hear": return can_hear_target(observer, target, observer_position, target_position, grid)
	if target != null and BorrowedSenses.plane(observer, grid) != BorrowedSenses.plane(target, grid): return false
	if _has_direct_sense(observer, target, observer_position, target_position, grid, sense): return true
	if observer is Character:
		for view in BorrowedSenses.viewpoints(observer, grid, sense):
			if _has_direct_sense(view.actor, target, view.position, target_position, grid, sense, true): return true
	return false


static func _has_direct_sense(observer, target, observer_position: Vector2i, target_position: Vector2i, grid: HexGrid, sense: String, borrowed := false) -> bool:
	var distance_feet := HexUtils.get_distance(observer_position, target_position) * 5
	match sense:
		"darkvision":
			return _darkvision_range_feet(observer) >= distance_feet and _darkvision_range_feet(observer) > 0 and not _has_condition(observer, "blinded") and _can_see(observer, target, observer_position, target_position, grid, -1, false, true, borrowed)
		"truesight":
			return not _has_condition(observer, "blinded") and _has_truesight(observer, distance_feet) and _can_see(observer, target, observer_position, target_position, grid, -1, false, true, borrowed)
		"blindsight":
			return _sense_range(observer, sense) >= distance_feet and _sense_range(observer, sense) > 0 and _can_see(observer, target, observer_position, target_position, grid, -1, false, true, borrowed)
		"tremorsense":
			return grid != null and target != null and _sense_range(observer, sense) > 0 and distance_feet <= _sense_range(observer, sense) and _contact_surface(observer, observer_position, grid) != "" and _contact_surface(observer, observer_position, grid) == _contact_surface(target, target_position, grid)
		_:
			return false


static func _sees_in_darkness(observer, distance_feet: int) -> bool:
	if _has_truesight(observer, distance_feet) or _has_blindsight(observer, distance_feet) or _sees_magical_darkness(observer, distance_feet, "", {}):
		return true
	var darkvision_range := _darkvision_range_feet(observer)
	return darkvision_range > 0 and distance_feet <= darkvision_range


static func _darkvision_range_feet(entity) -> int:
	if entity == null:
		return 0
	var declared := _sense_range(entity, "darkvision")
	if entity is Character:
		if DruidRules.is_shaped(entity): return declared
		var creature_range := int(entity.feature_uses.get("creature_darkvision_range_feet", 0))
		if creature_range > 0:
			return maxi(creature_range, declared)
		if entity.darkvision_feet > 0:
			return maxi(entity.darkvision_feet, declared)
		var race := DataLoader.get_race(entity.race_id)
		if int(race.get("darkvision_feet", 0)) > 0:
			return maxi(int(race.get("darkvision_feet", 0)), declared)
		if bool(race.get("darkvision", false)):
			for trait_value in race.get("traits", []):
				var trait_data: Dictionary = trait_value
				if str(trait_data.get("name", "")).to_lower() != "darkvision":
					continue
				if _darkvision_regex == null:
					var compiled := RegEx.new()
					if compiled.compile("range of ([0-9]+) feet") == OK:
						_darkvision_regex = compiled
				if _darkvision_regex != null:
					var result := _darkvision_regex.search(str(trait_data.get("description", "")).to_lower())
					if result != null:
						return maxi(int(result.get_string(1)), declared)
				return maxi(DARKVISION_FALLBACK_FEET, declared)
		return declared
	var senses: Dictionary = entity.get("senses", {})	
	return maxi(declared, maxi(int(entity.get("darkvision_range_feet", 0)), int(senses.get("darkvision", 0))))


static func _has_truesight(entity, distance_feet: int) -> bool:
	return distance_feet >= 0 and _sense_range(entity, "truesight") > 0 and distance_feet <= _sense_range(entity, "truesight")


static func _has_blindsight(entity, distance_feet: int) -> bool:
	return distance_feet >= 0 and _sense_range(entity, "blindsight") > 0 and distance_feet <= _sense_range(entity, "blindsight")


static func sense_effect_error(effect: Dictionary) -> String:
	var feet: Variant = effect.get("range_feet")
	if not ResourcePoolRules._integer(feet, 1, 5280): return "Sense range_feet must be a positive integer up to 5280"
	var kind := str(effect.get("type", ""))
	for key in effect:
		if key in ["type", "range_feet"]: continue
		if kind != "darkvision" or key not in ["magical", "obscurement_source_id", "own_source_only"]: return "Unsupported sense field"
		if key in ["magical", "own_source_only"] and not effect[key] is bool: return "Sense exception flags must be boolean"
		if key == "obscurement_source_id" and (not effect[key] is String or str(effect[key]).is_empty()): return "Sense exception requires an exact nonempty source id"
	if (effect.has("obscurement_source_id") or effect.has("own_source_only")) and not bool(effect.get("magical", false)): return "Source-specific exceptions require magical Darkvision"
	return ""


static func _sense_range(entity, sense: String) -> int:
	if entity == null: return 0
	var feet := SpellEffects.granted_sense_range(entity, sense)
	if entity is Character:
		feet = maxi(feet, int(DruidRules.current_form(entity).get("senses", {}).get(sense, 0)))
		feet = maxi(feet, int(entity.feature_uses.get("creature_" + sense + "_range_feet", 0)))
		feet = maxi(feet, int(entity.feature_uses.get("monster_" + sense + "_range_feet", 0)))
		for effect in ClassProgression.selected_feature_effects_of_type(entity, sense):
			feet = maxi(feet, int(effect.get("range_feet", 0)))
	else:
		feet = maxi(feet, maxi(int(entity.get(sense + "_range_feet", 0)), int(entity.get("senses", {}).get(sense, 0))))
	return feet


static func _sees_magical_darkness(entity, feet: int, source: String, area: Dictionary) -> bool:
	if not entity is Character: return false
	for effect in ClassProgression.selected_feature_effects_of_type(entity, "darkvision"):
		if not bool(effect.get("magical", false)) or feet > int(effect.get("range_feet", 0)): continue
		if effect.has("obscurement_source_id") and str(effect.obscurement_source_id) != source: continue
		if bool(effect.get("own_source_only", false)) and area.get("caster_id", "") != CombatAction.actor_id(entity): continue
		return true
	return false


static func _contact_surface(entity, position: Vector2i, grid: HexGrid) -> String:
	if not grid.has_tile(position): return ""
	var altitude := int(entity.get("altitude_feet", 0)) if entity is Dictionary else 0
	if entity is Character:
		for participant in grid.perception_participants:
			if participant.get("character") == entity:
				altitude = int(participant.get("altitude_feet", 0))
				break
	var floor_feet := int(grid.get_tile(position).custom_properties.get("elevation_feet", 0))
	if altitude > floor_feet: return ""
	return str(grid.get_tile(position).custom_properties.get("contact_surface_id", "ground"))


static func _is_magically_obscured(entity) -> bool:
	if entity is Character:
		return entity.has_condition("darkness_obscured")
	return entity is Dictionary and (entity.get("conditions", {}) as Dictionary).has("darkness_obscured")


static func _has_condition(entity, condition: String) -> bool:
	if entity is Character:
		return entity.has_condition(condition)
	return entity is Dictionary and (entity.get("conditions", {}) as Dictionary).has(condition)



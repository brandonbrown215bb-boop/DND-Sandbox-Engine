## Terrain, obscuration and hazard spell areas.
class_name SpellZoneTerrain
extends RefCounted


static func light_is_dispersed_by_darkness(active_spell_zones: Dictionary, light_center: Vector2i, light_radius_hexes: int) -> bool:
	for zone in active_spell_zones.values():
		if not SharedZones.is_magical_darkness_zone(zone):
			continue
		var zone_center: Vector2i = zone.get("center", Vector2i.ZERO)
		var zone_radius := int(zone.get("radius_hexes", 0))
		if HexUtils.get_distance(light_center, zone_center) <= light_radius_hexes + zone_radius:
			return true
	return false


static func dispel_darkness_in_area(zones: CombatSpellZones, area_coords: Array[Vector2i]) -> int:
	var removed := 0
	for source_value in zones.active_spell_zones.keys().duplicate():
		var source_id := str(source_value)
		var zone: Dictionary = zones.active_spell_zones.get(source_id, {})
		if not SharedZones.is_magical_darkness_zone(zone):
			continue
		var overlaps := area_coords.any(func(coord): return coord in zone.get("coords", []))
		if not overlaps:
			continue
		var spell_id := str(zone.get("spell_id", ""))
		var caster := zones._spell_zone_caster(zone)
		if caster != null and str(caster.concentrating_on.get("spell_id", "")) == spell_id and str(caster.concentrating_on.get("%s_source_id" % spell_id, "")) == source_id:
			zones.end_concentration.call(caster)
		else:
			zones._remove_spell_zone(source_id)
		removed += 1
	return removed

static func _apply_black_tentacles_restrained(zones: CombatSpellZones, target, source_id: String, restrained_targets: Array) -> void:
	CombatAction.apply_condition(target, "restrained", 99, source_id)
	var has_grant := false
	if target is Character:
		has_grant = target.condition_sources.get("restrained", {}).has(source_id)
	elif target is Dictionary:
		has_grant = target.get("condition_sources", {}).get("restrained", {}).has(source_id)
	if has_grant and target not in restrained_targets:
		restrained_targets.append(target)
		var target_name: String = target.character_name if target is Character else str(target.get("name", "The creature"))
		zones.hud.add_log("[color=purple]%s is Restrained by Black Tentacles.[/color]" % target_name)
		zones.refresh_grid.call()


static func _resolve_moonbeam_zone_save(zones: CombatSpellZones, target, zone: Dictionary) -> Dictionary:
	var target_id := zones._spell_zone_target_id(target)
	if target_id.is_empty():
		return {}
	var last_trigger_turn_by_target: Dictionary = zone.get("last_trigger_turn_by_target", {})
	var current_turn := zones._current_spell_trigger_turn()
	if str(last_trigger_turn_by_target.get(target_id, "")) == current_turn:
		return {"success": true, "skipped": true, "reason": "already_triggered_this_turn"}
	last_trigger_turn_by_target[target_id] = current_turn
	zone["last_trigger_turn_by_target"] = last_trigger_turn_by_target
	var caster := zones._spell_zone_caster(zone)
	if caster == null:
		return {}
	var spell_data: Dictionary = DataLoader.get_spell("moonbeam").duplicate(true)
	var target_was_shape_shifted := target is Character and ActorProjectionRules.is_shape_shifted(target)
	spell_data["_ongoing_zone_trigger"] = true
	spell_data["_save_dc_override"] = int(zone.get("save_dc", caster.get_spell_save_dc()))
	spell_data["_skip_counterspell"] = true
	var decisions: Dictionary = await zones.collect_save_decisions.call(target, "Moonbeam", spell_data)
	var result := CombatAction.resolve_spell(caster, target, spell_data, false, decisions, [], int(zone.get("slot_level", 2)), 0)
	var target_name: String = target.character_name if target is Character else str(target.get("name", "The creature"))
	zones.hud.add_log("[color=cyan]%s %s the Moonbeam Constitution save (%d vs DC %d) and takes %d Radiant damage.[/color]" % [target_name, "succeeds on" if bool(result.get("saved", false)) else "fails", int(result.get("save_total", 0)), int(zone.get("save_dc", 0)), int(result.get("damage", 0))])
	if not bool(result.get("saved", true)) and target is Character and target_was_shape_shifted:
		var locked_targets: Array = zone.get("shape_locked_targets", [])
		if SpellZoneTerrain._apply_moonbeam_shape_change(zones, target, str(zone.get("source_id", "moonbeam")), locked_targets, true):
			zone["shape_locked_targets"] = locked_targets
			zones.hud.add_log("[color=yellow]%s reverts to normal form and can't shape-shift until leaving the Moonbeam.[/color]" % target_name)
	if int(result.get("resolved", result.get("damage", 0))) > 0 and target is Character:
		await zones.check_concentration.call(target, int(result.get("resolved", result.get("damage", 0))))
	elif target is Dictionary and int(target.get("current_hp", 0)) <= 0 and bool(target.get("is_alive", true)):
		target["is_alive"] = false
		zones.tracker.remove_combatant(str(target.get("id", "")))
		zones.enemy_defeated.call(target, caster)
	if target is Character and not target.is_alive:
		zones.end_concentration.call(target)
	return result


static func _apply_moonbeam_shape_change(zones: CombatSpellZones, target: Character, source_id: String, locked_targets: Array, was_shape_shifted: bool = false) -> bool:
	if target == null or (not ActorProjectionRules.is_shape_shifted(target) and not was_shape_shifted):
		return false
	ActorProjectionRules.end_shape(target)
	CombatAction.apply_condition(target, "moonbeam_shape_lock", 99, "%s:shape_lock" % source_id)
	if target not in locked_targets:
		locked_targets.append(target)
	zones.refresh_grid.call()
	return true


static func _resolve_spell_zone_save(zones: CombatSpellZones, target, zone: Dictionary) -> Dictionary:
	var caster: Character = zones._spell_zone_caster(zone)
	if caster == null:
		return {}
	var spell_data := DataLoader.get_spell("grease").duplicate(true)
	spell_data["_ongoing_zone_trigger"] = true
	spell_data["_save_dc_override"] = int(zone.get("save_dc", caster.get_spell_save_dc()))
	spell_data["_skip_counterspell"] = true
	spell_data["condition_on_failed_save"] = "prone"
	spell_data["condition_duration"] = 99
	var decisions: Dictionary = await zones.collect_save_decisions.call(target, "Grease", spell_data)
	var result := CombatAction.resolve_spell(caster, target, spell_data, false, decisions, [], 1, 0)
	var target_name: String = target.character_name if target is Character else str(target.get("name", "The creature"))
	zones.hud.add_log("%s %s the Grease Dexterity save (%d vs DC %d)." % [target_name, "succeeds on" if result.get("saved", false) else "fails", int(result.get("save_total", 0)), int(zone.get("save_dc", 0))])
	if not result.get("saved", false):
		CombatAction.apply_condition(target, "prone", 99)
		zones.refresh_grid.call()
	return result


static func _resolve_black_tentacles_zone_save(zones: CombatSpellZones, target, zone: Dictionary) -> Dictionary:
	var target_id := zones._spell_zone_target_id(target)
	if target_id.is_empty():
		return {}
	var last_trigger_turn_by_target: Dictionary = zone.get("last_trigger_turn_by_target", {})
	var current_turn := zones._current_spell_trigger_turn()
	if str(last_trigger_turn_by_target.get(target_id, "")) == current_turn:
		return {"success": true, "saved": true, "skipped": true, "reason": "already_triggered_this_turn"}
	last_trigger_turn_by_target[target_id] = current_turn
	zone["last_trigger_turn_by_target"] = last_trigger_turn_by_target
	var caster := zones._spell_zone_caster(zone)
	if caster == null:
		return {}
	var spell_data: Dictionary = DataLoader.get_spell("black_tentacles").duplicate(true)
	spell_data["condition_on_failed_save"] = ""
	spell_data["_ongoing_zone_trigger"] = true
	spell_data["_save_dc_override"] = int(zone.get("save_dc", caster.get_spell_save_dc()))
	spell_data["_skip_counterspell"] = true
	var decisions: Dictionary = await zones.collect_save_decisions.call(target, "Black Tentacles", spell_data)
	var result := CombatAction.resolve_spell(caster, target, spell_data, false, decisions, [], int(zone.get("slot_level", 4)), 0)
	if not bool(result.get("saved", true)):
		SpellZoneTerrain._apply_black_tentacles_restrained(zones, target, str(zone.get("source_id", "")), zone.get("restrained_targets", []))
	var target_name: String = target.character_name if target is Character else str(target.get("name", "The creature"))
	var outcome := "succeeds on" if bool(result.get("saved", false)) else "fails"
	var damage_text := " and takes %d Bludgeoning damage" % int(result.get("damage", 0)) if not bool(result.get("saved", true)) else ""
	zones.hud.add_log("%s %s the Black Tentacles Strength save (%d vs DC %d)%s." % [target_name, outcome, int(result.get("save_total", 0)), int(zone.get("save_dc", 0)), damage_text])
	var damage_taken := int(result.get("damage", 0))
	if target is Character and damage_taken > 0:
		await zones.check_concentration.call(target, damage_taken)
	elif target is Dictionary and int(target.get("current_hp", 0)) <= 0 and bool(target.get("is_alive", true)):
		target["is_alive"] = false
		zones.tracker.remove_combatant(str(target.get("id", "")))
		zones.enemy_defeated.call(target, caster)
	if target is Character and not target.is_alive:
		zones.end_concentration.call(target)
	return result


static func _resolve_sleet_storm_zone_save(zones: CombatSpellZones, target, zone: Dictionary) -> Dictionary:
	var target_id := zones._spell_zone_target_id(target)
	if target_id.is_empty():
		return {}
	var last_trigger_turn_by_target: Dictionary = zone.get("last_trigger_turn_by_target", {})
	var current_turn := zones._current_spell_trigger_turn()
	if str(last_trigger_turn_by_target.get(target_id, "")) == current_turn:
		return {"success": true, "saved": true, "skipped": true, "reason": "already_triggered_this_turn"}
	last_trigger_turn_by_target[target_id] = current_turn
	zone["last_trigger_turn_by_target"] = last_trigger_turn_by_target
	var caster := zones._spell_zone_caster(zone)
	if caster == null:
		return {}
	var spell_data: Dictionary = DataLoader.get_spell("sleet_storm").duplicate(true)
	spell_data["_ongoing_zone_trigger"] = true
	spell_data["_save_dc_override"] = int(zone.get("save_dc", caster.get_spell_save_dc()))
	spell_data["_skip_counterspell"] = true
	var decisions: Dictionary = await zones.collect_save_decisions.call(target, "Sleet Storm", spell_data)
	var result := CombatAction.resolve_spell(caster, target, spell_data, false, decisions, [], 3, 0)
	var target_name: String = target.character_name if target is Character else str(target.get("name", "The creature"))
	if not bool(result.get("saved", true)):
		var concentration_ended := false
		if target is Character and not target.concentrating_on.is_empty():
			zones.end_concentration.call(target)
			concentration_ended = true
		elif target is Dictionary and target.get("concentrating_on", {}) is Dictionary and not target.get("concentrating_on", {}).is_empty():
			target["concentrating_on"] = {}
			target["concentrating_spell"] = ""
			concentration_ended = true
		zones.hud.add_log("%s fails the Sleet Storm Dexterity save (%d vs DC %d), falls Prone%s." % [target_name, int(result.get("save_total", 0)), int(zone.get("save_dc", 0)), " and loses Concentration" if concentration_ended else ""])
	else:
		zones.hud.add_log("%s succeeds on the Sleet Storm Dexterity save (%d vs DC %d)." % [target_name, int(result.get("save_total", 0)), int(zone.get("save_dc", 0))])
	zones.refresh_grid.call()
	return result


static func _resolve_wall_of_fire_damage(zones: CombatSpellZones, target, zone: Dictionary, on_entry: bool = true) -> Dictionary:
	var target_id := zones._spell_zone_target_id(target)
	if target_id.is_empty():
		return {}
	# First entry and end of turn are separate damage triggers. Only the
	# appearance damage allows a Dexterity save.
	var trigger_id := target_id if on_entry else "%s:end" % target_id
	var last_trigger_turn_by_target: Dictionary = zone.get("last_trigger_turn_by_target", {})
	var current_turn := zones._current_spell_trigger_turn()
	if str(last_trigger_turn_by_target.get(trigger_id, "")) == current_turn:
		return {"success": true, "skipped": true, "reason": "already_triggered_this_turn"}
	last_trigger_turn_by_target[trigger_id] = current_turn
	zone["last_trigger_turn_by_target"] = last_trigger_turn_by_target
	var caster := zones._spell_zone_caster(zone)
	if caster == null:
		return {}
	var formula := str(zone.get("damage_formula", "5d8"))
	var amount := int(Dice.parse_dice_details(formula, {}, caster).get("final_total", 0))
	var damage_result := CombatAction.resolve_spell_damage_occurrence(target, amount, "fire", caster)
	var target_name: String = target.character_name if target is Character else str(target.get("name", "The creature"))
	var dealt := int(damage_result.get("damage", 0))
	var damage_taken := int(damage_result.get("resolved", 0))
	zones.hud.add_log("%s takes %d Fire damage from Wall of Fire (%s)." % [target_name, dealt, formula])
	if target is Character and damage_taken > 0:
		await zones.check_concentration.call(target, damage_taken)
	elif target is Dictionary and int(target.get("current_hp", 0)) <= 0 and bool(target.get("is_alive", true)):
		target["is_alive"] = false
		zones.tracker.remove_combatant(str(target.get("id", "")))
		zones.enemy_defeated.call(target, caster)
	if target is Character and not target.is_alive:
		zones.end_concentration.call(target)
	return {"success": true, "damage": dealt, "resolved": damage_taken}


static func _resolve_cloud_of_daggers_damage(zones: CombatSpellZones, target, zone: Dictionary) -> Dictionary:
	var target_id := zones._spell_zone_target_id(target)
	if target_id.is_empty():
		return {}
	var last_trigger_turn_by_target: Dictionary = zone.get("last_trigger_turn_by_target", {})
	var current_turn := zones._current_spell_trigger_turn()
	if str(last_trigger_turn_by_target.get(target_id, "")) == current_turn:
		return {"success": true, "skipped": true, "reason": "already_triggered_this_turn"}
	last_trigger_turn_by_target[target_id] = current_turn
	zone["last_trigger_turn_by_target"] = last_trigger_turn_by_target
	var caster := zones._spell_zone_caster(zone)
	if caster == null:
		return {}
	var formula := str(zone.get("damage_formula", "4d4"))
	var amount := int(Dice.parse_dice_details(formula, {}, caster).get("final_total", 0))
	var damage_result := CombatAction.resolve_spell_damage_occurrence(target, amount, "slashing", caster)
	var target_name: String = target.character_name if target is Character else str(target.get("name", "The creature"))
	var dealt := int(damage_result.get("damage", 0))
	zones.hud.add_log("[color=red]%s takes %d Slashing damage from Cloud of Daggers (%s).[/color]" % [target_name, dealt, formula])
	var damage_taken := int(damage_result.get("resolved", 0))
	if target is Character and damage_taken > 0:
		await zones.check_concentration.call(target, damage_taken)
	elif target is Dictionary and int(target.get("current_hp", 0)) <= 0 and bool(target.get("is_alive", true)):
		target["is_alive"] = false
		zones.tracker.remove_combatant(str(target.get("id", "")))
		zones.enemy_defeated.call(target, caster)
	if target is Character and not target.is_alive:
		zones.end_concentration.call(target)
	return {"success": true, "damage": dealt, "resolved": damage_taken}


static func _resolve_cloudkill_zone_save(zones: CombatSpellZones, target, zone: Dictionary) -> Dictionary:
	var target_id := zones._spell_zone_target_id(target)
	if target_id.is_empty():
		return {}
	var last_trigger_turn_by_target: Dictionary = zone.get("last_trigger_turn_by_target", {})
	var current_turn := zones._current_spell_trigger_turn()
	if str(last_trigger_turn_by_target.get(target_id, "")) == current_turn:
		return {"success": true, "skipped": true, "reason": "already_triggered_this_turn"}
	last_trigger_turn_by_target[target_id] = current_turn
	zone["last_trigger_turn_by_target"] = last_trigger_turn_by_target
	var caster := zones._spell_zone_caster(zone)
	if caster == null:
		return {}
	var spell_data: Dictionary = DataLoader.get_spell("cloudkill").duplicate(true)
	spell_data["_ongoing_zone_trigger"] = true
	spell_data["_save_dc_override"] = int(zone.get("save_dc", caster.get_spell_save_dc()))
	spell_data["_skip_counterspell"] = true
	var decisions: Dictionary = await zones.collect_save_decisions.call(target, "Cloudkill", spell_data)
	var result := CombatAction.resolve_spell(caster, target, spell_data, false, decisions, [], int(zone.get("slot_level", 5)), 0)
	var target_name: String = target.character_name if target is Character else str(target.get("name", "The creature"))
	zones.hud.add_log("%s %s the Cloudkill Constitution save (%d vs DC %d), taking %d Poison damage." % [target_name, "succeeds on" if bool(result.get("saved", false)) else "fails", int(result.get("save_total", 0)), int(zone.get("save_dc", 0)), int(result.get("damage", 0))])
	var damage_taken := int(result.get("damage", 0))
	if target is Character and damage_taken > 0:
		await zones.check_concentration.call(target, damage_taken)
	elif target is Dictionary and int(target.get("current_hp", 0)) <= 0 and bool(target.get("is_alive", true)):
		target["is_alive"] = false
		zones.tracker.remove_combatant(str(target.get("id", "")))
		zones.enemy_defeated.call(target, caster)
	if target is Character and not target.is_alive:
		zones.end_concentration.call(target)
	return result



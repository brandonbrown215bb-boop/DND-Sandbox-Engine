## Conjured spirits and caster-centered emanations.
class_name SpellZoneConjurations
extends RefCounted

static func _apply_conjure_celestial_healing(zones: CombatSpellZones, target, caster: Character, slot_level: int, ability: String = "") -> int:
	if target == null or caster == null:
		return 0
	var healing_dice := 4 + maxi(0, slot_level - 7)
	var healing_formula := "%dd12" % healing_dice
	var amount := Dice.parse_dice_string(healing_formula, {}, caster)
	amount = SpellEffects.maximize_healing(target, amount, Dice.maximum_dice_string(healing_formula))
	amount += caster.ability_scores.get_ability_modifier(ability if ability in AbilityScores.ABILITIES else caster.get_spellcasting_ability())
	var healing := 0
	if target is Character:
		healing = target.heal(maxi(0, amount))
	else:
		var monster_hp := int(target.get("current_hp", 0))
		if not CombatAction.is_healing_suppressed(target):
			healing = mini(maxi(0, amount), maxi(0, int(target.get("max_hp", monster_hp)) - monster_hp))
			target["current_hp"] = monster_hp + healing
			if healing > 0:
				target["is_alive"] = true
	var target_name: String = target.character_name if target is Character else str(target.get("name", "The creature"))
	zones.hud.add_log("%s regains %d Hit Points from Conjure Celestial's Healing Light." % [target_name, healing])
	return healing


static func _resolve_conjure_celestial_zone_trigger(zones: CombatSpellZones, target, zone: Dictionary) -> Dictionary:
	var target_id := zones._spell_zone_target_id(target)
	if target_id.is_empty():
		return {}
	var last_trigger_turn_by_target: Dictionary = zone.get("last_trigger_turn_by_target", {})
	var current_turn := zones._current_spell_trigger_turn()
	if str(last_trigger_turn_by_target.get(target_id, "")) == current_turn:
		return {"success": true, "saved": true, "skipped": true, "reason": "already_triggered_this_turn"}
	var caster := zones._spell_zone_caster(zone)
	if caster == null:
		return {}
	var target_name: String = target.character_name if target is Character else str(target.get("name", "The creature"))
	var light_choice := str(zone.get("test_light_choice", ""))
	if light_choice.is_empty():
		light_choice = await zones.hud.request_conjure_celestial_light(target_name)
	if light_choice not in ["healing", "searing"]:
		return {"success": false, "cancelled": true}
	last_trigger_turn_by_target[target_id] = current_turn
	zone["last_trigger_turn_by_target"] = last_trigger_turn_by_target
	if light_choice == "healing":
		var healing := SpellZoneConjurations._apply_conjure_celestial_healing(zones, target, caster, int(zone.get("slot_level", 7)), str(zone.get("spellcasting_ability", "")))
		return {"success": true, "healing": healing, "light": "healing"}
	var spell_data: Dictionary = DataLoader.get_spell("conjure_celestial").duplicate(true)
	spell_data["_ongoing_zone_trigger"] = true
	spell_data["_save_dc_override"] = int(zone.get("save_dc", caster.get_spell_save_dc()))
	spell_data["_skip_counterspell"] = true
	var decisions: Dictionary = await zones.collect_save_decisions.call(target, "Conjure Celestial", spell_data)
	var result := CombatAction.resolve_spell(caster, target, spell_data, false, decisions, [], int(zone.get("slot_level", 7)), 0)
	var damage_taken := int(result.get("damage", 0))
	zones.hud.add_log("%s %s the Conjure Celestial Dexterity save (%d vs DC %d), taking %d Radiant damage." % [target_name, "succeeds on" if bool(result.get("saved", false)) else "fails", int(result.get("save_total", 0)), int(zone.get("save_dc", 0)), int(result.get("damage", 0))])
	if target is Character and damage_taken > 0:
		await zones.check_concentration.call(target, damage_taken)
	elif target is Dictionary and int(target.get("current_hp", 0)) <= 0 and bool(target.get("is_alive", true)):
		target["is_alive"] = false
		zones.tracker.remove_combatant(str(target.get("id", "")))
		zones.enemy_defeated.call(target, caster)
	if target is Character and not target.is_alive:
		zones.end_concentration.call(target)
	return result


static func _conjure_elemental_has_restrained_target(zones: CombatSpellZones, zone: Dictionary) -> bool:
	for target in zone.get("restrained_targets", []):
		if target is Character and target.is_alive and zones._has_spell_condition_source(target, str(zone.get("source_id", ""))):
			return true
		if target is Dictionary and bool(target.get("is_alive", true)) and zones._has_spell_condition_source(target, str(zone.get("source_id", ""))):
			return true
	return false


static func _resolve_conjure_elemental_save(zones: CombatSpellZones, target, zone: Dictionary, repeat_save: bool = false) -> Dictionary:
	var target_id := zones._spell_zone_target_id(target)
	var source_id := str(zone.get("source_id", ""))
	if target_id.is_empty() or source_id.is_empty():
		return {}
	var is_restrained_by_spirit := zones._has_spell_condition_source(target, source_id)
	if repeat_save and not is_restrained_by_spirit:
		return {"success": false, "skipped": true, "reason": "not_restrained_by_this_spirit"}
	if not repeat_save and SpellZoneConjurations._conjure_elemental_has_restrained_target(zones, zone):
		return {"success": true, "saved": true, "skipped": true, "reason": "spirit_already_restraining"}
	var caster := zones._spell_zone_caster(zone)
	if caster == null:
		return {}
	var spell_data: Dictionary = DataLoader.get_spell("conjure_elemental").duplicate(true)
	spell_data["damage"] = "4d8" if repeat_save else "8d8"
	spell_data["damage_type"] = str(zone.get("damage_type", "lightning"))
	spell_data["half_on_save"] = false
	spell_data["_save_dc_override"] = int(zone.get("save_dc", caster.get_spell_save_dc()))
	spell_data["_skip_counterspell"] = true
	var slot_level := int(zone.get("slot_level", 5))
	var decisions: Dictionary = await zones.collect_save_decisions.call(target, "Conjure Elemental", spell_data)
	var result := CombatAction.resolve_spell(caster, target, spell_data, false, decisions, [], slot_level, 0)
	var target_name: String = target.character_name if target is Character else str(target.get("name", "The creature"))
	if bool(result.get("saved", false)):
		if repeat_save:
			CombatAction.remove_condition_source(target, source_id, ["restrained"])
			var targets: Array = zone.get("restrained_targets", [])
			targets.erase(target)
			zone["restrained_targets"] = targets
		zones.hud.add_log("%s succeeds on the Conjure Elemental Dexterity save; %s." % [target_name, "it is no longer Restrained by the spirit" if repeat_save else "it avoids the spirit"])
	else:
		if not repeat_save:
			CombatAction.apply_condition(target, "restrained", 1000, source_id)
			var targets: Array = zone.get("restrained_targets", [])
			if zones._has_spell_condition_source(target, source_id) and target not in targets:
				targets.append(target)
			zone["restrained_targets"] = targets
		zones.hud.add_log("%s fails the Conjure Elemental Dexterity save and takes %d %s damage%s." % [target_name, int(result.get("damage", 0)), str(zone.get("damage_type", "elemental")).capitalize(), " again while Restrained" if repeat_save else " and is Restrained"])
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


static func _spirit_guardians_zone_affects_target(zones: CombatSpellZones, zone: Dictionary, target_id: String) -> bool:
	return target_id not in zone.get("exempt_target_ids", [])


static func _resolve_spirit_guardians_zone_save(zones: CombatSpellZones, target, zone: Dictionary) -> Dictionary:
	var target_id := zones._spell_zone_target_id(target)
	if target_id.is_empty() or not SpellZoneConjurations._spirit_guardians_zone_affects_target(zones, zone, target_id):
		return {"success": true, "skipped": true, "reason": "designated_unaffected"}
	var last_trigger_turn_by_target: Dictionary = zone.get("last_trigger_turn_by_target", {})
	var current_turn := zones._current_spell_trigger_turn()
	if str(last_trigger_turn_by_target.get(target_id, "")) == current_turn:
		return {"success": true, "saved": true, "skipped": true, "reason": "already_triggered_this_turn"}
	last_trigger_turn_by_target[target_id] = current_turn
	zone["last_trigger_turn_by_target"] = last_trigger_turn_by_target
	var caster := zones._spell_zone_caster(zone)
	if caster == null:
		return {}
	var spell_data: Dictionary = DataLoader.get_spell("spirit_guardians").duplicate(true)
	spell_data["damage"] = str(zone.get("damage_formula", "3d8"))
	spell_data["damage_type"] = str(zone.get("damage_type", "radiant"))
	spell_data["_ongoing_zone_trigger"] = true
	spell_data["_save_dc_override"] = int(zone.get("save_dc", caster.get_spell_save_dc()))
	spell_data["_skip_counterspell"] = true
	var decisions: Dictionary = await zones.collect_save_decisions.call(target, "Spirit Guardians", spell_data)
	var result := CombatAction.resolve_spell(caster, target, spell_data, false, decisions, [], int(zone.get("slot_level", 3)), 0)
	var target_name: String = target.character_name if target is Character else str(target.get("name", "The creature"))
	var damage_text := " and takes %d %s damage" % [int(result.get("damage", 0)), str(zone.get("damage_type", "radiant")).capitalize()] if int(result.get("damage", 0)) > 0 else ""
	zones.hud.add_log("%s %s the Spirit Guardians Wisdom save (%d vs DC %d)%s." % [target_name, "succeeds on" if bool(result.get("saved", false)) else "fails", int(result.get("save_total", 0)), int(zone.get("save_dc", 0)), damage_text])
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


## A zone spirit's spell attack (shared strikes pass the attack and its condition;
## legacy native Conjure Fey zones from older saves use the record).
static func _resolve_conjure_fey_attack(zones: CombatSpellZones, zone: Dictionary, target, prepared: Dictionary = {}, condition: String = "frightened") -> Dictionary:
	var caster := zones._spell_zone_caster(zone)
	if caster == null or target == null or not zones.active_spell_zones.has(str(zone.get("source_id", ""))):
		return {}
	var target_hex := zones._spell_zone_target_hex(target)
	var center: Vector2i = zone.get("center", Vector2i.ZERO)
	var reach := int(SharedZones.rule(DataLoader.get_spell(str(zone.get("spell_id", "")))).get("strike", {}).get("reach", 1))
	if HexUtils.get_distance(center, target_hex) > reach:
		return {"success": false, "reason": "target_out_of_reach"}
	var spell_data: Dictionary = prepared
	if spell_data.is_empty():
		spell_data = DataLoader.get_spell("conjure_fey").duplicate(true)
		spell_data["_spellcasting_ability"] = str(zone.get("spellcasting_ability", caster.get_spellcasting_ability()))
		spell_data["_spell_damage_bonus_override"] = caster.ability_scores.get_ability_modifier(spell_data["_spellcasting_ability"])
	var decisions: Dictionary = await zones.collect_attack_decision.call(caster)
	if target is Character:
		decisions.merge(await zones.collect_shield_decision.call(target, spell_data, decisions), true)
	var distance_feet := HexUtils.get_distance(center, target_hex) * 5
	var result := CombatAction.resolve_spell(caster, target, spell_data, false, decisions, [], int(zone.get("slot_level", 6)), distance_feet)
	if bool(result.get("hit", false)) and not condition.is_empty():
		CombatAction.apply_condition(target, condition, 1000, str(zone.get("source_id", "")))
		var frightened_targets: Array = zone.get("frightened_targets", [])
		if target not in frightened_targets and zones._has_spell_condition_source(target, str(zone.get("source_id", "")), condition):
			frightened_targets.append(target)
		zone["frightened_targets"] = frightened_targets
		var target_name: String = target.character_name if target is Character else str(target.get("name", "The creature"))
		result["message"] = str(result.get("message", "The spirit hits.")) + " %s is %s until the start of your next turn." % [target_name, condition.capitalize()]
	zones.hud.add_log(str(result.get("message", "The spirit's attack resolves.")))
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


static func _resolve_conjure_animals_zone_save(zones: CombatSpellZones, target, zone: Dictionary) -> Dictionary:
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
	var spell_data: Dictionary = DataLoader.get_spell("conjure_animals").duplicate(true)
	spell_data["damage"] = "3d10"
	spell_data["_ongoing_zone_trigger"] = true
	spell_data["_save_dc_override"] = int(zone.get("save_dc", caster.get_spell_save_dc()))
	spell_data["_skip_counterspell"] = true
	var decisions: Dictionary = await zones.collect_save_decisions.call(target, "Conjure Animals", spell_data)
	var result := CombatAction.resolve_spell(caster, target, spell_data, false, decisions, [], int(zone.get("slot_level", 3)), 0)
	var target_name: String = target.character_name if target is Character else str(target.get("name", "The creature"))
	var damage_text := " and takes %d Slashing damage" % int(result.get("damage", 0)) if not bool(result.get("saved", true)) else ""
	zones.hud.add_log("%s %s the Conjure Animals Dexterity save (%d vs DC %d)%s." % [target_name, "succeeds on" if bool(result.get("saved", false)) else "fails", int(result.get("save_total", 0)), int(zone.get("save_dc", 0)), damage_text])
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


static func _resolve_conjure_woodland_beings_zone_save(zones: CombatSpellZones, target, zone: Dictionary) -> Dictionary:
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
	var spell_data: Dictionary = DataLoader.get_spell("conjure_woodland_beings").duplicate(true)
	spell_data["damage"] = str(zone.get("damage_formula", "5d8"))
	spell_data["_ongoing_zone_trigger"] = true
	spell_data["_save_dc_override"] = int(zone.get("save_dc", caster.get_spell_save_dc()))
	spell_data["_skip_counterspell"] = true
	var decisions: Dictionary = await zones.collect_save_decisions.call(target, "Conjure Woodland Beings", spell_data)
	var result := CombatAction.resolve_spell(caster, target, spell_data, false, decisions, [], int(zone.get("slot_level", 4)), 0)
	var target_name: String = target.character_name if target is Character else str(target.get("name", "The creature"))
	var damage_text := " and takes %d Force damage" % int(result.get("damage", 0)) if int(result.get("damage", 0)) > 0 else ""
	zones.hud.add_log("%s %s the Conjure Woodland Beings Wisdom save (%d vs DC %d)%s." % [target_name, "succeeds on" if bool(result.get("saved", false)) else "fails", int(result.get("save_total", 0)), int(zone.get("save_dc", 0)), damage_text])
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




static func _attack_rider_damage_choice(zones: CombatSpellZones, caster: Character, target) -> Dictionary:
	if not zones._attack_rider_applies_to_target(caster, target):
		return {}
	var source_id := zones._attack_rider_zone_source_for_caster(caster)
	var zone: Dictionary = zones.active_spell_zones.get(source_id, {})
	var damage_type := str(zone.get("_test_damage_type", ""))
	if damage_type.is_empty():
		damage_type = await zones.hud.request_damage_type_choice(zone.get("damage_type_choices", ["acid", "cold", "fire", "lightning"]), str(DataLoader.get_spell(str(zone.get("spell_id", ""))).get("name", "Spell")))
	if damage_type.is_empty() or damage_type not in zone.get("damage_type_choices", []):
		return {}
	return {"formula": str(zone.get("attack_damage_formula", "2d8")), "type": damage_type, "label": str(DataLoader.get_spell(str(zone.get("spell_id", ""))).get("name", "Spell"))}


static func _attack_rider_spell_attack_choices(zones: CombatSpellZones, caster: Character, target, spell_data: Dictionary) -> Array[Dictionary]:
	var choices: Array[Dictionary] = []
	if not zones._attack_rider_applies_to_target(caster, target):
		return choices
	var count := int(spell_data.get("_projectile_count_for_target", spell_data.get("_scorching_ray_count_for_target", 1))) if SpellProjectileResolver.view(spell_data).has("damage_per_ray") else 1
	var source_id := zones._attack_rider_zone_source_for_caster(caster)
	var zone: Dictionary = zones.active_spell_zones.get(source_id, {})
	for _attack in maxi(1, count):
		var damage_type := str(zone.get("_test_damage_type", ""))
		if damage_type.is_empty():
			damage_type = await zones.hud.request_damage_type_choice(zone.get("damage_type_choices", ["acid", "cold", "fire", "lightning"]), str(DataLoader.get_spell(str(zone.get("spell_id", ""))).get("name", "Spell")))
		if damage_type.is_empty() or damage_type not in zone.get("damage_type_choices", []):
			return []
		choices.append({"formula": str(zone.get("attack_damage_formula", "2d8")), "type": damage_type, "label": str(DataLoader.get_spell(str(zone.get("spell_id", ""))).get("name", "Spell"))})
	return choices

## Regression checks for the bounded source-owned effect batch.
class_name SpellEffectChecks
extends RefCounted

static func _character(id: String) -> Character:
	var c := Character.new()
	var scores := AbilityScores.new()
	scores.from_dict({"INT": 16, "CON": 14, "WIS": 14})
	c.initialize(id, "human", "wizard", scores)
	c.character_id = id
	return c

static func _hold(caster: Character, target, spell_id: String = "hold_monster") -> Dictionary:
	var spell := DataLoader.get_spell(spell_id)
	var cast := SpellEffects.begin_cast(caster, spell)
	caster.concentrating_on = {"spell_id": spell_id, "effect_source": cast["source_id"]}
	spell = spell.duplicate(true)
	spell["_effect_cast"] = cast
	return CombatAction.resolve_spell(caster, target, spell, false, {}, [], int(spell["level"]), 5)

static func run(check: Callable) -> void:
	var first := _character("effects-first")
	var second := _character("effects-second")
	var ally := _character("effects-ally")
	var end_rule_target := _character("effects-end-rule-target")
	end_rule_target.current_hp = 20
	end_rule_target.max_hp = 20
	end_rule_target.is_alive = true
	var causal_cast := SpellEffects.begin_cast(first, {"id": "neutral_causal_effect", "duration_seconds": 60})
	causal_cast["source_end_rules"] = [{"event": "damage", "except_source_id": "this_source"}]
	SpellEffects.grant(end_rule_target, causal_cast, "neutral_causal_effect")
	SpellEffects.clear_source_end_events()
	var own_damage := CombatAction.resolve_damage(end_rule_target, 4, "fire", {"damage_source_instance_id": str(causal_cast["source_id"])}, false, false, first)
	check.call(int(own_damage.get("damage", 0)) == 4 and SpellEffects.source_end_events().is_empty() and SpellEffects.has_spell(end_rule_target, "neutral_causal_effect"), "A damage termination rule exempts only damage from its exact originating source")
	var unrelated_damage := CombatAction.resolve_damage(end_rule_target, 4, "fire", {"damage_source_instance_id": "spell:effects-second:8"}, false, false, second)
	var unrelated_end_events := SpellEffects.source_end_events()
	check.call(int(unrelated_damage.get("damage", 0)) == 4 and unrelated_end_events.size() == 1 and unrelated_end_events[0].get("end_reason", "") == "damage" and unrelated_end_events[0].get("cause", {}).get("source_instance_id", "") == "spell:effects-second:8" and not SpellEffects.has_spell(end_rule_target, "neutral_causal_effect"), "Unrelated settled damage ends the exact source and publishes its causal end receipt")
	var cast_rule_source := SpellEffects.begin_cast(first, {"id": "neutral_cast_effect", "duration_seconds": 60})
	cast_rule_source["source_end_rules"] = [{"event": "cast", "actor": "recipient", "school": "abjuration", "paid_slot_level": 2}]
	SpellEffects.grant(end_rule_target, cast_rule_source, "neutral_cast_effect")
	check.call(SpellEffects.publish_event(end_rule_target, {"type": "cast", "actor_id": SpellEffects.caster_id(end_rule_target), "school": "abjuration", "paid_slot_level": 2, "completed": false}).is_empty(), "A cast attempt cannot publish completed-cast facts before resolution settles")
	check.call(SpellEffects.publish_event(end_rule_target, {"type": "cast", "actor_id": SpellEffects.caster_id(end_rule_target), "school": "evocation", "paid_slot_level": 2, "completed": true}).is_empty() and SpellEffects.has_spell(end_rule_target, "neutral_cast_effect"), "A completed cast event with the wrong school cannot end the source")
	var completed_cast_endings := SpellEffects.publish_event(end_rule_target, {"type": "cast", "actor_id": SpellEffects.caster_id(end_rule_target), "school": "abjuration", "spell_id": "neutral_test", "slot_level": 3, "paid_slot_level": 2, "completed": true, "source_instance_id": "spell:effects-end-rule-target:9"})
	check.call(completed_cast_endings.size() == 1 and completed_cast_endings[0].get("end_reason", "") == "cast" and completed_cast_endings[0].get("cause", {}).get("paid_slot_level", -1) == 2 and not SpellEffects.has_spell(end_rule_target, "neutral_cast_effect"), "A matching completed cast ends only its subscribed source with paid slot and school facts")
	var actual_cast_fact_target := _character("effects-cast-fact-target")
	var cast_fact_source := SpellEffects.begin_cast(first, {"id": "neutral_cast_fact_effect", "duration_seconds": 60})
	cast_fact_source["source_end_rules"] = [{"event": "cast", "actor": "recipient", "school": "enchantment", "paid_slot_level": 3}]
	SpellEffects.grant(actual_cast_fact_target, cast_fact_source, "neutral_cast_fact_effect")
	var completed_cast := SpellCastContext.new()
	completed_cast.caster = actual_cast_fact_target
	completed_cast.spell = {"id": "neutral_completed_cast", "school": "enchantment", "_effect_cast": {"source_id": "spell:effects-cast-fact-target:9"}}
	completed_cast.slot_level_used = 3
	completed_cast.incoming_slot_spent = true
	completed_cast.successful = true
	completed_cast.players = [{"character": actual_cast_fact_target}]
	SpellCastResults._publish_completed_cast(completed_cast)
	check.call(completed_cast.completed_cast_facts.get("completed", false) and completed_cast.completed_cast_facts.get("school", "") == "enchantment" and int(completed_cast.completed_cast_facts.get("slot_level", 0)) == 3 and int(completed_cast.completed_cast_facts.get("paid_slot_level", 0)) == 3 and not SpellEffects.has_spell(actual_cast_fact_target, "neutral_cast_fact_effect"), "The real cast completion publisher retains spell school, effective level and actual paid slot")
	var equipment_source := SpellEffects.begin_cast(first, {"id": "neutral_equipment_effect", "duration_seconds": 60})
	equipment_source["source_end_rules"] = [{"event": "equipment", "actor": "recipient", "equipment": "leather_armor", "state": "equipped"}]
	SpellEffects.grant(end_rule_target, equipment_source, "neutral_equipment_effect")
	var armor_added := end_rule_target.inventory.add_item("leather_armor")
	var armor_equipped := end_rule_target.inventory.equip(Inventory.Slot.BODY, "leather_armor")
	check.call(armor_added and armor_equipped == "" and end_rule_target.inventory.get_equipped(Inventory.Slot.BODY) == "leather_armor" and not SpellEffects.has_spell(end_rule_target, "neutral_equipment_effect"), "An actual successful equipment control publishes the matching gear event and ends the subscribed source")
	var status_source := SpellEffects.begin_cast(first, {"id": "neutral_status_effect", "duration_seconds": 60})
	status_source["source_end_rules"] = [{"event": "status", "actor": "recipient", "status": "poisoned", "state": "applied"}]
	SpellEffects.grant(end_rule_target, status_source, "blessed")
	CombatAction.apply_condition(end_rule_target, "poisoned", 2, "neutral_status_probe")
	check.call(not SpellEffects.has_spell(end_rule_target, "neutral_status_effect") and end_rule_target.has_condition("poisoned"), "An applied status event ends only its matching source while keeping the newly applied condition")
	var movement_source := SpellEffects.begin_cast(first, {"id": "neutral_movement_effect", "duration_seconds": 60})
	movement_source["source_end_rules"] = [{"event": "movement", "actor": "recipient"}]
	SpellEffects.grant(end_rule_target, movement_source, "shield_of_faith")
	var moved_entity := {"id": end_rule_target.character_id, "character": end_rule_target, "hex_position": Vector2i.ZERO}
	var movement_result := CombatAction.resolve_movement_step(moved_entity, Vector2i.ZERO, Vector2i.RIGHT)
	check.call(movement_result.get("success", false) and not SpellEffects.has_spell(end_rule_target, "neutral_movement_effect"), "A successful movement step publishes its actor and ends the subscribed source")
	var monster_movement_source := SpellEffects.begin_cast(first, {"id": "neutral_monster_movement_effect", "duration_seconds": 60})
	monster_movement_source["source_end_rules"] = [{"event": "movement", "actor": "recipient"}]
	var monster_movement_target := {"id": "effects-moving-monster", "is_alive": true, "conditions": {}, "condition_sources": {}, "spell_effects": {}}
	SpellEffects.grant(monster_movement_target, monster_movement_source, "neutral_monster_movement_effect")
	monster_movement_target["hex_position"] = Vector2i.ZERO
	var monster_movement_result := CombatAction.resolve_movement_step(monster_movement_target, Vector2i.ZERO, Vector2i.RIGHT)
	check.call(monster_movement_result.get("success", false) and not SpellEffects.has_spell(monster_movement_target, "neutral_monster_movement_effect"), "A successful monster movement step publishes its actor and ends the subscribed source")
	var range_owner := _character("effects-range-owner")
	var range_recipient := _character("effects-range-recipient")
	var range_source := SpellEffects.begin_cast(range_owner, {"id": "neutral_range_effect", "duration_seconds": 60})
	range_source["source_end_rules"] = [{"event": "range", "maximum_range_feet": 5}]
	SpellEffects.grant(range_recipient, range_source, "blessed")
	var range_host := CombatState.new()
	range_host.player_entities = [{"character": range_owner, "hex_position": Vector2i.ZERO}, {"character": range_recipient, "hex_position": Vector2i(2, 0)}]
	range_host._publish_source_range_events()
	check.call(not SpellEffects.has_spell(range_recipient, "neutral_range_effect"), "A real encounter range recheck ends the source only after its recipient exceeds the authored distance")
	range_host.free()
	check.call(SharedSpell.source_end_rules_error([{"event": "range", "maximum_range_feet": 30}]).is_empty() and not SharedSpell.source_end_rules_error([{"event": "made_up"}]).is_empty() and not SharedSpell.source_end_rules_error([{"event": "damage", "arbitrary": true}]).is_empty(), "Source-end rule authoring accepts bounded range and rejects unknown event/fields")
	var monster := {"id": "effects-monster", "name": "Effect target", "is_alive": true, "current_hp": 500, "max_hp": 500, "armor_class": 10, "creature_type": "humanoid", "conditions": {}, "saving_throw_bonuses": {"WIS": -100, "CON": -100}}
	var sunburst_spell := DataLoader.get_spell("sunburst")
	var sunburst_target := {"id": "sunburst-effect-target", "name": "Sunburst target", "is_alive": true, "current_hp": 500, "max_hp": 500, "armor_class": 10, "creature_type": "humanoid", "conditions": {}, "condition_sources": {}, "spell_effects": {}, "saving_throw_bonuses": {"CON": -100}}
	var sunburst_cast := SpellEffects.begin_cast(first, sunburst_spell)
	sunburst_spell["_effect_cast"] = sunburst_cast
	var sunburst_result := CombatAction.resolve_spell(first, sunburst_target, sunburst_spell, false, {}, [], 8, 5)
	var sunburst_source := str(sunburst_cast["source_id"])
	check.call(SpellSupport.is_available(sunburst_spell) and SpellEffects.manages(sunburst_spell) and sunburst_result.get("success", false) and SpellEffects.has_grant(sunburst_target, sunburst_source, "blinded"), "Sunburst is castable and applies its failed-save Blinded condition through a source-owned record")
	var sunburst_repeat := CombatAction.resolve_condition_spell_repeat_save(sunburst_target, sunburst_source)
	check.call(sunburst_repeat.get("success", false) and not sunburst_repeat.get("saved", true) and SpellEffects.has_grant(sunburst_target, sunburst_source, "blinded"), "Sunburst asks for a Constitution save at the blinded creature's turn end and keeps it Blinded on a failure")
	sunburst_target["saving_throw_bonuses"]["CON"] = 1000
	sunburst_repeat = CombatAction.resolve_condition_spell_repeat_save(sunburst_target, sunburst_source)
	check.call(sunburst_repeat.get("saved", false) and not SpellEffects.has_spell(sunburst_target, "sunburst") and not CombatAction.has_condition(sunburst_target, "blinded"), "A successful Sunburst repeat save removes only that spell's Blinded source")
	var sunburst_expiring_target := {"id": "sunburst-expiring-target", "name": "Sunburst expiring target", "is_alive": true, "current_hp": 500, "max_hp": 500, "armor_class": 10, "creature_type": "humanoid", "conditions": {}, "condition_sources": {}, "spell_effects": {}, "saving_throw_bonuses": {"CON": -100}}
	var expiring_result := CombatAction.resolve_spell(first, sunburst_expiring_target, DataLoader.get_spell("sunburst"), false, {}, [], 8, 5)
	var expiring_source := str(expiring_result.get("effect_cast", {}).get("source_id", ""))
	var blinded_after_nine := false
	for turn_end in range(10):
		CombatAction.resolve_condition_spell_repeat_save(sunburst_expiring_target, expiring_source)
		SpellEffects.tick_boundary([sunburst_expiring_target], "sunburst-expiring-target", "end")
		CombatAction.tick_condition_sources(sunburst_expiring_target)
		if turn_end == 8: blinded_after_nine = CombatAction.has_condition(sunburst_expiring_target, "blinded")
	check.call(blinded_after_nine and not SpellEffects.has_spell(sunburst_expiring_target, "sunburst") and not CombatAction.has_condition(sunburst_expiring_target, "blinded"), "A failed Sunburst repeat save expires after ten affected creature turns")
	var one := _hold(first, monster)
	var two := _hold(second, monster, "hold_person")
	var source_one := str(one["effect_cast"]["source_id"])
	var source_two := str(two["effect_cast"]["source_id"])
	check.call(CombatAction.is_paralyzed(monster) and SpellEffects.records(monster).size() == 2 and source_one != source_two, "Two casters own distinct overlapping Hold effects")
	first.ability_scores.set_score("INT", 20)
	check.call(int(SpellEffects.records(monster)[source_one]["save_dc"]) == int(one["save_dc"]), "Repeat-save DC is captured at casting")
	monster["saving_throw_bonuses"]["WIS"] = 1000
	var repeated := CombatAction.resolve_condition_spell_repeat_save(monster, source_one)
	check.call(repeated.get("saved", false) and not SpellEffects.records(monster).has(source_one) and CombatAction.is_paralyzed(monster) and SpellEffects.records(monster).has(source_two), "A successful repeat save removes only that cast")
	SpellEffects.reconcile([first, second], [monster])
	check.call(first.concentrating_on.is_empty() and not second.concentrating_on.is_empty(), "Only the caster with no remaining targets releases concentration")
	SpellEffects.end_concentration(second, [monster])
	check.call(not CombatAction.is_paralyzed(monster), "Ending concentration releases its remaining targets")
	var divine_favor_cast := CombatAction.resolve_spell(first, first, DataLoader.get_spell("divine_favor").duplicate(true))
	check.call(divine_favor_cast.get("success", false) and SpellEffects.has_spell(first, "divine_favor"), "Divine Favor records its timed weapon rider on the caster")
	SpellEffects.reconcile([first], [first])
	check.call(SpellEffects.has_spell(first, "divine_favor"), "Divine Favor survives source reconciliation")
	SpellEffects.advance_time([first], 60)
	check.call(not SpellEffects.has_spell(first, "divine_favor"), "Divine Favor's source record expires after its one-minute duration")
	print("DIVINE_FAVOR_EFFECT_CHECKS_COMPLETE")
	var death_ward_target := _character("effects-death-ward")
	death_ward_target.current_hp = 5
	death_ward_target.temp_hp = 2
	var death_ward_cast := SpellEffects.begin_cast(first, DataLoader.get_spell("death_ward"))
	check.call(SpellEffects.grant_death_ward(death_ward_target, death_ward_cast), "Death Ward records an eight-hour source-owned protection")
	var ward_nonlethal := CombatAction.resolve_damage(death_ward_target, 1, "slashing")
	check.call(not bool(ward_nonlethal.get("death_ward_prevented", false)) and SpellEffects.has_spell(death_ward_target, "death_ward"), "Nonlethal damage preserves Death Ward")
	var ward_lethal := CombatAction.resolve_damage(death_ward_target, 20, "slashing")
	check.call(bool(ward_lethal.get("death_ward_prevented", false)) and death_ward_target.current_hp == 1 and death_ward_target.is_alive and death_ward_target.temp_hp == 0 and not SpellEffects.has_spell(death_ward_target, "death_ward"), "Death Ward absorbs a fatal hit through temporary HP and ends at 1 Hit Point")
	var expiring_ward := SpellEffects.begin_cast(first, DataLoader.get_spell("death_ward"))
	SpellEffects.grant_death_ward(death_ward_target, expiring_ward)
	SpellEffects.advance_time([first, death_ward_target], 28800)
	check.call(not SpellEffects.has_spell(death_ward_target, "death_ward"), "An unused Death Ward expires after eight hours")
	print("DEATH_WARD_EFFECT_CHECKS_COMPLETE")
	var sanctuary_caster := _character("effects-sanctuary-caster")
	sanctuary_caster.ability_scores.set_score("WIS", 30)
	var sanctuary_target := _character("effects-sanctuary-target")
	var sanctuary_cast := SpellEffects.begin_cast(sanctuary_caster, DataLoader.get_spell("sanctuary"))
	sanctuary_cast["save_dc"] = 30
	SpellEffects.grant_sanctuary(sanctuary_target, sanctuary_cast)
	check.call(SpellEffects.has_spell(sanctuary_target, "sanctuary") and int(SpellEffects.records(sanctuary_target)[sanctuary_cast["source_id"]]["save_dc"]) == int(sanctuary_cast["save_dc"]), "Sanctuary records its captured save DC on the warded creature")
	var sanctuary_attacker := _character("effects-sanctuary-attacker")
	sanctuary_attacker.ability_scores.set_score("WIS", 3)
	var blocked_sanctuary_attack := CombatAction.resolve_weapon_attack(sanctuary_attacker, sanctuary_target, {"id": "unarmed_strike", "type": "weapon", "ability": "STR", "damage": "1", "damage_type": "bludgeoning", "range": 1})
	check.call(bool(blocked_sanctuary_attack.get("sanctuary_blocked", false)) and SpellEffects.has_spell(sanctuary_target, "sanctuary"), "A failed Wisdom save loses a targeted attack without ending Sanctuary")
	var pass_save_cast := SpellEffects.begin_cast(sanctuary_caster, DataLoader.get_spell("sanctuary"))
	pass_save_cast["save_dc"] = 1
	SpellEffects.grant_sanctuary(sanctuary_target, pass_save_cast)
	sanctuary_attacker.ability_scores.set_score("WIS", 20)
	var allowed_sanctuary_attack := CombatAction.resolve_weapon_attack(sanctuary_attacker, sanctuary_target, {"id": "unarmed_strike", "type": "weapon", "ability": "STR", "damage": "1", "damage_type": "bludgeoning", "range": 1})
	check.call(not bool(allowed_sanctuary_attack.get("sanctuary_blocked", false)) and SpellEffects.has_spell(sanctuary_target, "sanctuary"), "A successful Wisdom save allows the attack and leaves Sanctuary active")
	var attacker_ward_cast := SpellEffects.begin_cast(sanctuary_caster, DataLoader.get_spell("sanctuary"))
	SpellEffects.grant_sanctuary(sanctuary_attacker, attacker_ward_cast)
	var sanctuary_dummy := _character("effects-sanctuary-dummy")
	sanctuary_dummy.current_hp = 100
	CombatAction.resolve_weapon_attack(sanctuary_attacker, sanctuary_dummy, {"id": "unarmed_strike", "type": "weapon", "ability": "STR", "damage": "1", "damage_type": "bludgeoning", "range": 1})
	check.call(not SpellEffects.has_spell(sanctuary_attacker, "sanctuary"), "A warded creature loses Sanctuary when it makes an attack")
	var damaged_ward_cast := SpellEffects.begin_cast(sanctuary_caster, DataLoader.get_spell("sanctuary"))
	SpellEffects.grant_sanctuary(sanctuary_target, damaged_ward_cast)
	CombatAction.resolve_damage(sanctuary_target, 1, "slashing")
	check.call(SpellEffects.has_spell(sanctuary_target, "sanctuary"), "Taking damage alone does not end Sanctuary")
	var cast_broken_ward := SpellEffects.begin_cast(sanctuary_caster, DataLoader.get_spell("sanctuary"))
	SpellEffects.grant_sanctuary(sanctuary_attacker, cast_broken_ward)
	CombatAction.resolve_spell(sanctuary_attacker, sanctuary_attacker, DataLoader.get_spell("mage_armor"), false, {}, [], 1, 0)
	check.call(not SpellEffects.has_spell(sanctuary_attacker, "sanctuary"), "Casting a spell ends Sanctuary")
	var zone_trigger_ward := SpellEffects.begin_cast(sanctuary_caster, DataLoader.get_spell("sanctuary"))
	SpellEffects.grant_sanctuary(sanctuary_attacker, zone_trigger_ward)
	var triggered_spell := DataLoader.get_spell("mage_armor").duplicate(true)
	triggered_spell["_ongoing_zone_trigger"] = true
	CombatAction.resolve_spell(sanctuary_attacker, sanctuary_attacker, triggered_spell, false, {}, [], 1, 0)
	check.call(SpellEffects.has_spell(sanctuary_attacker, "sanctuary"), "An ongoing spell-zone trigger does not count as casting a spell")
	var damage_broken_ward := SpellEffects.begin_cast(sanctuary_caster, DataLoader.get_spell("sanctuary"))
	SpellEffects.grant_sanctuary(sanctuary_attacker, damage_broken_ward)
	CombatAction.resolve_damage(sanctuary_dummy, 1, "fire", {}, false, false, sanctuary_attacker)
	check.call(not SpellEffects.has_spell(sanctuary_attacker, "sanctuary"), "Dealing damage ends Sanctuary")
	var expiring_sanctuary := SpellEffects.begin_cast(sanctuary_caster, DataLoader.get_spell("sanctuary"))
	SpellEffects.grant_sanctuary(sanctuary_target, expiring_sanctuary)
	SpellEffects.advance_time([sanctuary_target], 60)
	check.call(not SpellEffects.has_spell(sanctuary_target, "sanctuary"), "Sanctuary expires after one minute")
	print("SANCTUARY_EFFECT_CHECKS_COMPLETE")
	var heroism_caster := _character("effects-heroism-caster")
	var heroism_target := _character("effects-heroism-target")
	var heroism_spell := DataLoader.get_spell("heroism")
	var heroism_cast := SpellEffects.begin_cast(heroism_caster, heroism_spell)
	heroism_caster.concentrating_on = {"spell_id": "heroism", "effect_source": heroism_cast["source_id"], "targets": [heroism_target]}
	check.call(SpellSupport.is_available(heroism_spell) and int(heroism_spell.get("upcast", {}).get("additional_targets_per_level", 0)) == 1 and SpellEffects.grant_heroism(heroism_target, heroism_cast, 3), "Heroism is available with source-owned concentration and one additional target per upcast level")
	check.call(heroism_target.temp_hp == 0 and SpellEffects.has_spell(heroism_target, "heroism"), "Heroism does not grant its turn-start Temporary Hit Points immediately")
	heroism_target.add_condition("frightened", 20)
	check.call(not heroism_target.has_condition("frightened"), "Heroism blocks the Frightened condition through normal condition application")
	heroism_target.temp_hp = 1
	SpellEffects.apply_turn_start(heroism_target)
	check.call(heroism_target.temp_hp == 3, "Heroism grants the captured spellcasting modifier in Temporary Hit Points at turn start")
	heroism_target.temp_hp = 5
	SpellEffects.apply_turn_start(heroism_target)
	check.call(heroism_target.temp_hp == 5, "Heroism does not replace a larger existing Temporary Hit Point total")
	SpellEffects.end_concentration(heroism_caster, [heroism_target])
	heroism_target.add_condition("frightened", 20)
	check.call(not SpellEffects.has_spell(heroism_target, "heroism") and heroism_target.has_condition("frightened"), "Ending Heroism concentration removes immunity and restores Frightened condition eligibility")
	print("HEROISM_EFFECT_CHECKS_COMPLETE")
	var magic_weapon_spell := DataLoader.get_spell("magic_weapon")
	var magic_weapon_target := _character("effects-magic-weapon-target")
	magic_weapon_target.inventory.add_item("longsword")
	magic_weapon_target.inventory.equip(Inventory.Slot.WEAPON, "longsword")
	var magic_weapon_cast := SpellEffects.begin_cast(sanctuary_caster, magic_weapon_spell)
	sanctuary_caster.concentrating_on = {"spell_id": "magic_weapon", "effect_source": magic_weapon_cast["source_id"], "targets": [magic_weapon_target]}
	check.call(SpellSupport.is_available(magic_weapon_spell) and int(magic_weapon_spell.get("upcast", {}).get("bonus_by_slot_level", {}).get("6", 0)) == 3 and SpellEffects.grant_magic_weapon(magic_weapon_target, magic_weapon_cast, "longsword", 2), "Magic Weapon is available with slot-scaled attack and damage bonuses")
	check.call(SpellEffects.magic_weapon_bonus(magic_weapon_target, "longsword") == 2 and SpellEffects.magic_weapon_bonus(magic_weapon_target, "shortbow") == 0, "Magic Weapon applies only to the chosen weapon")
	var twin_wielder := _character("effects-magic-weapon-twins")
	twin_wielder.inventory.add_item("dagger")
	twin_wielder.inventory.add_item("dagger")
	twin_wielder.inventory.equip(Inventory.Slot.WEAPON, "dagger")
	twin_wielder.inventory.equip(Inventory.Slot.OFFHAND, "dagger")
	var main_copy := twin_wielder.inventory.attacking_copy_id("dagger")
	var off_copy := str(twin_wielder.inventory.copies.equipped.get(Inventory.Slot.OFFHAND, ""))
	SpellEffects.grant_magic_weapon(twin_wielder, magic_weapon_cast, "dagger", 2)
	var twin_record: Dictionary = twin_wielder.spell_effects[str(magic_weapon_cast["source_id"])]
	var enhanced_main := SpellEffects.magic_weapon_bonus(twin_wielder, "dagger")
	twin_record["copy_id"] = off_copy
	check.call(not main_copy.is_empty() and main_copy != off_copy and enhanced_main == 2 and SpellEffects.magic_weapon_bonus(twin_wielder, "dagger") == 0, "Magic Weapon belongs to the one copy it was cast on, not to every identical weapon")
	SpellEffects.prune(magic_weapon_target)
	check.call(SpellEffects.has_spell(magic_weapon_target, "magic_weapon"), "The conditionless Magic Weapon effect survives record reconciliation")
	var magic_weapon_dummy := {"id": "effects-magic-weapon-dummy", "name": "Magic Weapon target", "current_hp": 50, "max_hp": 50, "temp_hp": 0, "armor_class": -100, "is_alive": true, "conditions": {}, "damage_resistances": [], "damage_immunities": [], "creature_type": "humanoid"}
	var magic_weapon_data := DataLoader.get_item("longsword")
	seed(8123)
	var unenchanted_attack := magic_weapon_target.make_attack_roll("STR", true, false, magic_weapon_data)
	seed(8123)
	var enchanted_attack := CombatAction.resolve_weapon_attack(magic_weapon_target, magic_weapon_dummy, magic_weapon_data, true)
	check.call(int(enchanted_attack.get("attack_roll", 0)) == int(unenchanted_attack.get("total", 0)) + 2, "Magic Weapon adds its bonus to the weapon attack roll")
	var damage_modifiers: Array = enchanted_attack.get("activity_damage", {}).get("modifiers", [])
	check.call(bool(enchanted_attack.get("hit", false)) and damage_modifiers.any(func(modifier): return str(modifier.get("label", "")) == "Magic Weapon" and int(modifier.get("value", 0)) == 2), "Magic Weapon adds its non-doubled bonus to weapon damage rolls")
	SpellEffects.end_concentration(sanctuary_caster, [magic_weapon_target])
	check.call(not SpellEffects.has_spell(magic_weapon_target, "magic_weapon"), "Ending Magic Weapon concentration removes its weapon bonus")
	print("MAGIC_WEAPON_EFFECT_CHECKS_COMPLETE")
	var enhance_ability_spell := DataLoader.get_spell("enhance_ability")
	var enhance_ability_target := _character("effects-enhance-ability-target")
	var enhance_ability_cast := SpellEffects.begin_cast(sanctuary_caster, enhance_ability_spell)
	sanctuary_caster.concentrating_on = {"spell_id": "enhance_ability", "effect_source": enhance_ability_cast["source_id"], "targets": [enhance_ability_target]}
	check.call(SpellSupport.is_available(enhance_ability_spell) and int(enhance_ability_spell.get("upcast", {}).get("additional_targets_per_level", 0)) == 1 and SpellEffects.grant_enhance_ability(enhance_ability_target, enhance_ability_cast, "DEX"), "Enhance Ability is available with one extra chosen creature per upcast level")
	check.call(enhance_ability_target.has_ability_check_advantage("DEX") and not enhance_ability_target.has_ability_check_advantage("STR"), "Enhance Ability grants Advantage only on checks using the selected ability")
	SpellEffects.prune(enhance_ability_target)
	check.call(SpellEffects.has_spell(enhance_ability_target, "enhance_ability"), "The conditionless Enhance Ability benefit survives record reconciliation")
	SpellEffects.advance_time([enhance_ability_target], 3600)
	check.call(not enhance_ability_target.has_ability_check_advantage("DEX"), "Enhance Ability expires after one hour")
	var enhance_ability_cast_again := SpellEffects.begin_cast(sanctuary_caster, enhance_ability_spell)
	sanctuary_caster.concentrating_on = {"spell_id": "enhance_ability", "effect_source": enhance_ability_cast_again["source_id"], "targets": [enhance_ability_target]}
	SpellEffects.grant_enhance_ability(enhance_ability_target, enhance_ability_cast_again, "WIS")
	SpellEffects.end_concentration(sanctuary_caster, [enhance_ability_target])
	check.call(not enhance_ability_target.has_ability_check_advantage("WIS"), "Ending Enhance Ability concentration removes its chosen check Advantage")
	print("ENHANCE_ABILITY_EFFECT_CHECKS_COMPLETE")
	var charm_person_spell := DataLoader.get_spell("charm_person")
	var charm_person_caster := _character("effects-charm-person-caster")
	var charmed_humanoid := {"id": "effects-charmed-humanoid", "name": "Guard", "creature_type": "humanoid", "current_hp": 30, "max_hp": 30, "is_alive": true, "conditions": {}, "saving_throw_bonuses": {"WIS": -100}}
	var charm_person_result := CombatAction.resolve_spell(charm_person_caster, charmed_humanoid, charm_person_spell, false, {}, [], 1, 30)
	var charm_person_caster_id := SpellEffects.caster_id(charm_person_caster)
	check.call(SpellSupport.is_available(charm_person_spell) and charm_person_spell.get("duration_seconds", 0) == 3600 and charm_person_spell.get("upcast", {}).get("additional_targets_per_level", 0) == 1 and not charm_person_result.get("saved", true) and SpellEffects.has_spell(charmed_humanoid, "charm_person"), "Charm Person is available with its hour duration, upcast targets and source-owned Charmed effect")
	check.call(AIController._is_charm_caster(charmed_humanoid, charm_person_caster_id), "A charmed monster recognizes its Charm Person caster and will not target them")
	var charm_person_ally := _character("effects-charm-person-ally")
	CombatAction.resolve_damage(charmed_humanoid, 1, "slashing", {}, false, false, charm_person_ally)
	check.call(not charmed_humanoid.get("conditions", {}).has("charmed") and not SpellEffects.has_spell(charmed_humanoid, "charm_person"), "Damage from the caster's ally ends Charm Person and removes its owned condition")
	var expiring_charm_target := {"id": "effects-expiring-charmed-humanoid", "name": "Guard", "creature_type": "humanoid", "current_hp": 30, "max_hp": 30, "is_alive": true, "conditions": {}, "saving_throw_bonuses": {"WIS": -100}}
	CombatAction.resolve_spell(charm_person_caster, expiring_charm_target, charm_person_spell, false, {}, [], 1, 30)
	SpellEffects.advance_time([expiring_charm_target], 3600)
	check.call(not expiring_charm_target.get("conditions", {}).has("charmed") and not SpellEffects.has_spell(expiring_charm_target, "charm_person"), "Charm Person expires after one hour")
	print("CHARM_PERSON_EFFECT_CHECKS_COMPLETE")
	var charm_monster_spell := DataLoader.get_spell("charm_monster")
	var charmed_giant := {"id": "effects-charmed-giant", "name": "Ogre", "creature_type": "giant", "current_hp": 30, "max_hp": 30, "is_alive": true, "conditions": {}, "saving_throw_bonuses": {"WIS": -100}}
	var charm_monster_result := CombatAction.resolve_spell(charm_person_caster, charmed_giant, charm_monster_spell, false, {}, [], 4, 30)
	check.call(SpellSupport.is_available(charm_monster_spell) and not charm_monster_result.get("saved", true) and SpellEffects.has_spell(charmed_giant, "charm_monster"), "Charm Monster applies the source-owned Charmed effect to a non-Humanoid target")
	check.call(AIController._is_charm_caster(charmed_giant, charm_person_caster_id), "A charmed giant avoids targeting its Charm Monster caster")
	CombatAction.resolve_damage(charmed_giant, 1, "slashing", {}, false, false, charm_person_ally)
	check.call(not charmed_giant.get("conditions", {}).has("charmed") and not SpellEffects.has_spell(charmed_giant, "charm_monster"), "Party damage ends Charm Monster and removes its owned condition")
	print("CHARM_MONSTER_EFFECT_CHECKS_COMPLETE")
	var faerie_fire_spell := DataLoader.get_spell("faerie_fire")
	var faerie_fire_caster := _character("effects-faerie-fire-caster")
	var faerie_fire_target := {"id": "effects-faerie-fire-target", "name": "Invisible Guard", "creature_type": "humanoid", "current_hp": 30, "max_hp": 30, "is_alive": true, "conditions": {"invisible": 10}, "saving_throw_bonuses": {"DEX": -100}}
	var faerie_fire_result := CombatAction.resolve_spell(faerie_fire_caster, faerie_fire_target, faerie_fire_spell, false, {}, [], 1, 30)
	check.call(SpellSupport.is_available(faerie_fire_spell) and faerie_fire_spell.get("duration_seconds", 0) == 60 and faerie_fire_spell.get("effects", []).any(func(effect): return effect.get("type", "") == "area_selection" and effect.get("shape", "") == "cube"), "Faerie Fire is available with a one-minute cube and Concentration")
	check.call(not faerie_fire_result.get("saved", true) and SpellEffects.has_spell(faerie_fire_target, "faerie_fire") and not CombatAction.is_invisible(faerie_fire_target), "A failed Dexterity save outlines a target and suppresses its Invisible benefit")
	var faerie_fire_attacker := _character("effects-faerie-fire-attacker")
	var faerie_fire_dummy := {"id": "effects-faerie-fire-dummy", "name": "Dummy", "current_hp": 50, "max_hp": 50, "temp_hp": 0, "armor_class": -100, "is_alive": true, "conditions": {}, "damage_resistances": [], "damage_immunities": []}
	var faerie_fire_weapon := DataLoader.get_item("longsword")
	seed(6161)
	var faerie_fire_expected := faerie_fire_attacker.make_attack_roll("STR", true, false, faerie_fire_weapon)
	seed(6161)
	var faerie_fire_attack := CombatAction.resolve_weapon_attack(faerie_fire_attacker, faerie_fire_target, faerie_fire_weapon)
	check.call(int(faerie_fire_attack.get("attack_roll", 0)) == int(faerie_fire_expected.get("total", 0)), "Weapon attacks gain Advantage against a Faerie Fire target")
	faerie_fire_caster.concentrating_on = {"spell_id": "faerie_fire", "effect_source": faerie_fire_result.get("effect_cast", {}).get("source_id", ""), "targets": [faerie_fire_target]}
	SpellEffects.end_concentration(faerie_fire_caster, [faerie_fire_target])
	check.call(not SpellEffects.has_spell(faerie_fire_target, "faerie_fire") and CombatAction.is_invisible(faerie_fire_target), "Ending Faerie Fire Concentration removes the outline and restores Invisible")
	print("FAERIE_FIRE_EFFECT_CHECKS_COMPLETE")
	var fog_cloud_spell := DataLoader.get_spell("fog_cloud")
	var fog_cloud_attacker := _character("effects-fog-cloud-attacker")
	var fog_cloud_target := {"id": "effects-fog-cloud-target", "name": "Fog Cloud Target", "current_hp": 50, "max_hp": 50, "temp_hp": 0, "armor_class": -100, "is_alive": true, "conditions": {}, "condition_sources": {}, "spell_slots": {}}
	var fog_cloud_weapon := DataLoader.get_item("longsword")
	check.call(SpellSupport.is_available(fog_cloud_spell) and fog_cloud_spell.get("area_radius", 0) == 4 and fog_cloud_spell.get("upcast", {}).get("area_radius_increase", 0) == 4 and SharedZones.is_heavily_obscured(fog_cloud_spell), "Fog Cloud is a 20-foot Heavily Obscured Sphere that grows 20 feet per slot level")
	CombatAction.apply_condition(fog_cloud_target, "fog_cloud_obscured", 70000, "fog_cloud:focused")
	seed(6611)
	var fog_weapon_baseline := fog_cloud_attacker.make_attack_roll("STR", false, false, fog_cloud_weapon)
	seed(6611)
	var fog_weapon_result := CombatAction.resolve_weapon_attack(fog_cloud_attacker, fog_cloud_target, fog_cloud_weapon)
	check.call(int(fog_weapon_result.get("attack_roll", 0)) == int(fog_weapon_baseline.get("total", 0)), "Fog Cloud's opposing sight modifiers cancel on weapon attacks")
	fog_cloud_attacker.known_spells.assign(["fire_bolt"])
	seed(6612)
	var fog_spell_baseline := fog_cloud_attacker.make_attack_roll("INT", false, false)
	seed(6612)
	var fog_spell_result := CombatAction.resolve_spell(fog_cloud_attacker, fog_cloud_target, DataLoader.get_spell("fire_bolt"), false, {}, [], 0, 30)
	check.call(int(fog_spell_result.get("attack_roll", 0)) == int(fog_spell_baseline.get("total", 0)), "Fog Cloud's opposing sight modifiers cancel on spell attacks")
	CombatAction.remove_condition_source(fog_cloud_target, "fog_cloud:focused", ["fog_cloud_obscured"])
	check.call(not CombatAction.has_condition(fog_cloud_target, "fog_cloud_obscured"), "Leaving or ending a Fog Cloud removes its source-owned obscuration")
	print("FOG_CLOUD_EFFECT_CHECKS_COMPLETE")
	var darkness_spell := DataLoader.get_spell("darkness")
	var darkness_attacker := _character("effects-darkness-attacker")
	var darkness_target := {"id": "effects-darkness-target", "name": "Darkness Target", "current_hp": 50, "max_hp": 50, "temp_hp": 0, "armor_class": -100, "is_alive": true, "conditions": {}, "condition_sources": {}, "spell_slots": {}}
	check.call(SpellSupport.is_available(darkness_spell) and SharedZones._spell_radius_hexes(darkness_spell, 2) == 3 and int(darkness_spell.get("duration_seconds", 0)) == 600 and bool(darkness_spell.get("concentration", false)), "Darkness is a 15-foot Sphere with ten-minute Concentration")
	CombatAction.apply_condition(darkness_attacker, "darkness_obscured", 70000, "darkness:focused")
	CombatAction.apply_condition(darkness_target, "darkness_obscured", 70000, "darkness:focused")
	seed(6613)
	var darkness_baseline := darkness_attacker.make_attack_roll("STR", false, false, fog_cloud_weapon)
	seed(6613)
	var darkness_attack := CombatAction.resolve_weapon_attack(darkness_attacker, darkness_target, fog_cloud_weapon)
	check.call(int(darkness_attack.get("attack_roll", 0)) == int(darkness_baseline.get("total", 0)), "Mutual obscurement from Darkness cancels attack Advantage and Disadvantage")
	CombatAction.remove_condition_source(darkness_attacker, "darkness:focused", ["darkness_obscured"])
	CombatAction.remove_condition_source(darkness_target, "darkness:focused", ["darkness_obscured"])
	print("DARKNESS_EFFECT_CHECKS_COMPLETE")
	print("INVISIBILITY_EFFECT_CHECKS_COMPLETE")

	ally.add_condition("poisoned", 20)
	var ray_cast := SpellEffects.begin_cast(first, DataLoader.get_spell("ray_of_sickness"))
	SpellEffects.grant(ally, ray_cast, "poisoned", "end", 12)
	SpellEffects.tick_boundary([ally], second.character_id, "end")
	check.call(int(ally.spell_effects[ray_cast["source_id"]]["remaining_seconds"]) == 12, "Other creatures' turns do not advance caster-owned expiry")
	SpellEffects.tick_boundary([ally], first.character_id, "end")
	check.call(ally.spell_effects.has(ray_cast["source_id"]), "Ray of Sickness survives the casting turn's end")
	SpellEffects.tick_boundary([ally], first.character_id, "end")
	check.call(ally.spell_effects.is_empty() and ally.has_condition("poisoned") and ally.condition_sources["poisoned"].has("ordinary"), "Ray expiry preserves unrelated poison")
	ally.remove_condition("poisoned")
	var enfeeble := SpellEffects.begin_cast(first, DataLoader.get_spell("ray_of_enfeeblement"))
	enfeeble["concentration"] = false
	SpellEffects.grant(ally, enfeeble, "vicious_mockery_disadvantage", "start", 6)
	SpellEffects.tick_boundary([ally], first.character_id, "end")
	check.call(ally.has_condition("vicious_mockery_disadvantage"), "Successful-save Enfeeblement survives the caster's end boundary")
	SpellEffects.tick_boundary([ally], first.character_id, "start")
	check.call(not ally.has_condition("vicious_mockery_disadvantage"), "Successful-save Enfeeblement expires at the caster's next start")

	var bless := SpellEffects.begin_cast(first, DataLoader.get_spell("bless"))
	first.concentrating_on = {"spell_id": "bless", "effect_source": bless["source_id"]}
	SpellEffects.grant(ally, bless, "blessed")
	var saved: Dictionary = JSON.parse_string(JSON.stringify(ally.to_dict()))
	var caster_saved: Dictionary = JSON.parse_string(JSON.stringify(first.to_dict()))
	check.call(SpellEffects.saved_state_error(saved).is_empty() and SpellEffects.saved_party_error({first.character_id: caster_saved, ally.character_id: saved}).is_empty(), "Live effects serialize as valid plain JSON with stable caster identity")
	var restored := _character("restored")
	var restored_owner := _character("restored-owner")
	restored.from_dict(saved)
	restored_owner.from_dict(caster_saved)
	SpellEffects.reconcile([restored_owner, restored], [restored_owner, restored])
	check.call(restored.has_condition("blessed") and restored_owner.concentrating_on.get("targets", []).has(restored), "Reload rebuilds live concentration target references")
	SpellEffects.advance_time([restored_owner, restored], 60)
	check.call(not restored.has_condition("blessed") and restored_owner.concentrating_on.is_empty(), "Campaign time expires the saved Bless and concentration")
	var bad := saved.duplicate(true)
	bad["spell_effects"][bless["source_id"]]["remaining_seconds"] = "forever"
	check.call(not SpellEffects.saved_state_error(bad).is_empty(), "Malformed saved effect duration is rejected before restoration")
	bad = saved.duplicate(true)
	bad["spell_effects"][bless["source_id"]]["save_dc"] = []
	check.call(not SpellEffects.saved_state_error(bad).is_empty(), "Malformed saved repeat-save DC is rejected")
	check.call(not SpellEffects.saved_party_error({ally.character_id: saved}).is_empty(), "Saved effects cannot reference an absent caster")
	first.add_condition("incapacitated", 1)
	SpellEffects.reconcile([first], [ally])
	check.call(not ally.has_condition("blessed") and first.concentrating_on.is_empty(), "Incapacitating the caster ends managed concentration")
	first.remove_condition("incapacitated")
	_hold(first, monster)
	first.concentrating_on.clear()
	SpellEffects.reconcile([first], [monster])
	check.call(not CombatAction.is_paralyzed(monster), "Concentration lost through damage clears orphaned target effects")
	var extended := SorcererRules.apply_extended_spell(DataLoader.get_spell("bless"))
	check.call(int(SpellEffects.begin_cast(first, extended)["remaining_seconds"]) == 120, "Extended Spell doubles the lifetime exactly once")
	var aid := DataLoader.get_spell("aid")
	check.call(SpellSupport.is_available(aid) and SpellEffects.manages(aid) and int(aid.get("base_targets", 0)) == 3 and int(aid.get("duration_seconds", 0)) == 28800, "Aid is an available three-target eight-hour managed effect")
	var aid_effects := CombatAction.spell_effects_for_slot_level(aid, 4)
	check.call(MaxHpSourceRules.grant_from_cast(_character("aid-upcast"), SpellEffects.begin_cast(first, aid), aid_effects[0].rule, 4).get("applied", false) and int(aid_effects[0].rule.amount) + 2 * int(aid_effects[0].rule.upcast_amount) == 15, "Upcast Aid adds 5 current and maximum Hit Points per slot level")
	var aid_cast := SpellEffects.begin_cast(first, aid)
	var aid_base_hp := ally.max_hp
	check.call(SpellEffects.grant_aid(ally, aid_cast, 10) and ally.max_hp == aid_base_hp + 10 and ally.current_hp == aid_base_hp + 10, "Aid increases both current and maximum Hit Points")
	var aid_saved: Dictionary = JSON.parse_string(JSON.stringify(ally.to_dict()))
	var aid_restored := _character("aid-restored")
	aid_restored.from_dict(aid_saved)
	check.call(SpellEffects.saved_state_error(aid_saved).is_empty() and aid_restored.max_hp == aid_base_hp + 10 and SpellEffects.has_spell(aid_restored, "aid"), "Aid benefit and expiry record survive JSON save validation")
	SpellEffects.advance_time([first, aid_restored], 28800)
	check.call(aid_restored.max_hp == aid_base_hp and aid_restored.current_hp == aid_base_hp and not SpellEffects.has_spell(aid_restored, "aid"), "Aid expiry restores the original maximum and clamps Hit Points")
	var alter_self := DataLoader.get_spell("alter_self")
	check.call(SpellSupport.is_available(alter_self) and SpellEffects.manages(alter_self) and bool(alter_self.get("concentration", false)) and int(alter_self.get("duration_seconds", 0)) == 3600, "Alter Self exposes its supported Natural Weapons option for up to one hour of concentration")
	var alter_cast := SpellEffects.begin_cast(first, alter_self)
	first.concentrating_on = {"spell_id": "alter_self", "effect_source": alter_cast["source_id"]}
	SpellEffects.grant(first, alter_cast, "alter_self_natural_piercing")
	var alter_saved: Dictionary = JSON.parse_string(JSON.stringify(first.to_dict()))
	var natural_profile := CombatAction.unarmed_attack_profile(first)
	check.call(str(natural_profile.get("damage", "")) == "1d6+INT" and str(natural_profile.get("ability", "")) == "INT" and str(natural_profile.get("damage_type", "")) == "piercing" and SpellEffects.saved_state_error(alter_saved).is_empty(), "Alter Self Natural Weapons replace Unarmed Strike damage, use spellcasting ability, and save as a valid managed effect")
	SpellEffects.end_concentration(first, [first])
	check.call(not first.has_condition("alter_self_natural_piercing") and not SpellEffects.has_spell(first, "alter_self"), "Ending Alter Self concentration removes only its Natural Weapons option")

	var bane := DataLoader.get_spell("bane")
	check.call(SpellSupport.is_available(bane) and SpellEffects.manages(bane) and int(bane.get("base_targets", 0)) == 3 and int(bane.get("upcast", {}).get("additional_targets_per_level", 0)) == 1, "Bane is an available concentration spell with the SRD target scaling")
	var bane_target := {"id": "bane-target", "name": "Bane target", "is_alive": true, "current_hp": 20, "max_hp": 20, "armor_class": 10, "creature_type": "humanoid", "conditions": {}, "saving_throw_bonuses": {"CHA": -100, "WIS": 0}}
	var bane_cast := SpellEffects.begin_cast(first, bane)
	first.concentrating_on = {"spell_id": "bane", "effect_source": bane_cast["source_id"], "targets": [bane_target]}
	var prepared_bane := bane.duplicate(true)
	prepared_bane["_effect_cast"] = bane_cast
	var bane_result := CombatAction.resolve_spell(first, bane_target, prepared_bane, false, {}, [], 1, 30)
	check.call(bane_result.get("success", false) and not bane_result.get("saved", true) and CombatAction.has_condition(bane_target, "baned") and SpellEffects.records(bane_target).has(bane_cast["source_id"]), "A failed Bane save grants the source-owned penalty condition")
	seed(20261006)
	var attack_without_bane := ally.make_attack_roll()
	ally.add_condition("baned", 10)
	seed(20261006)
	var attack_with_bane := ally.make_attack_roll()
	var attack_bane_term: Dictionary = attack_with_bane.get("bonus_dice_terms", []).back()
	check.call(int(attack_with_bane["total"]) == int(attack_without_bane["total"]) - int(attack_bane_term.get("results", [0])[0]) and attack_bane_term.get("label", "") == "Bane", "Bane subtracts a reported d4 from weapon and spell attack rolls")
	ally.remove_condition("baned")
	seed(20261006)
	var save_without_bane := ally.make_saving_throw_result("WIS")
	ally.add_condition("baned", 10)
	seed(20261006)
	var save_with_bane := ally.make_saving_throw_result("WIS")
	check.call(int(save_with_bane["modifier"]) == int(save_without_bane["modifier"]) - int(save_with_bane["bane_penalty"]) and int(save_with_bane["bane_penalty"]) >= 1 and int(save_with_bane["bane_penalty"]) <= 4, "Bane subtracts a fresh d4 from player saving throws")
	ally.remove_condition("baned")
	var unbaned_target := bane_target.duplicate(true)
	unbaned_target["conditions"].erase("baned")
	seed(20261006)
	var unbaned_monster_total := BarbarianRules.roll_monster_save(unbaned_target, "WIS")
	seed(20261006)
	var monster_bane_total := BarbarianRules.roll_monster_save(bane_target, "WIS")
	check.call(monster_bane_total < unbaned_monster_total and monster_bane_total >= unbaned_monster_total - 4, "Bane subtracts a fresh d4 from monster saving throws")
	SpellEffects.end_concentration(first, [bane_target])
	check.call(not CombatAction.has_condition(bane_target, "baned") and SpellEffects.records(bane_target).is_empty(), "Ending Bane concentration releases the condition")
	var sleep_spell := DataLoader.get_spell("sleep")
	check.call(SpellSupport.is_available(sleep_spell) and SpellEffects.manages(sleep_spell) and bool(sleep_spell.get("end_on_any_damage", false)) and str(sleep_spell.get("repeat_save", "")) == "WIS", "Sleep is available with Wisdom repeat saves and ends on any damage")
	var sleeper := {"id": "sleep-target", "name": "Sleep target", "is_alive": true, "current_hp": 20, "max_hp": 20, "armor_class": 10, "creature_type": "humanoid", "conditions": {}, "condition_sources": {}, "spell_effects": {}, "saving_throw_bonuses": {"WIS": -100}}
	var sleep_cast := SpellEffects.begin_cast(first, sleep_spell)
	first.concentrating_on = {"spell_id": "sleep", "effect_source": sleep_cast["source_id"], "targets": [sleeper]}
	var prepared_sleep := sleep_spell.duplicate(true)
	prepared_sleep["_effect_cast"] = sleep_cast
	var sleep_result := CombatAction.resolve_spell(first, sleeper, prepared_sleep, false, {}, [], 1, 5)
	check.call(sleep_result.get("success", false) and not sleep_result.get("saved", true) and CombatAction.has_condition(sleeper, "incapacitated") and SpellEffects.has_spell(sleeper, "sleep"), "A failed Sleep Wisdom save applies source-owned Incapacitated")
	var sleep_repeat := CombatAction.resolve_condition_spell_repeat_save(sleeper, str(sleep_cast["source_id"]))
	check.call(sleep_repeat.get("success", false) and not sleep_repeat.get("saved", true) and not CombatAction.has_condition(sleeper, "incapacitated") and CombatAction.has_condition(sleeper, "unconscious"), "A second failed Sleep save changes Incapacitated to Unconscious")
	check.call(not CombatAction.resolve_condition_spell_repeat_save(sleeper, str(sleep_cast["source_id"])).get("success", false), "Sleep does not ask for another save after the target becomes Unconscious")
	var sleeper_saved: Dictionary = JSON.parse_string(JSON.stringify(sleeper))
	check.call(SpellEffects.saved_state_error(sleeper_saved).is_empty(), "Sleep's concentration effect remains valid in a save")
	CombatAction.resolve_damage(sleeper, 1, "bludgeoning")
	check.call(not CombatAction.has_condition(sleeper, "unconscious") and not SpellEffects.has_spell(sleeper, "sleep"), "Taking damage ends either stage of Sleep")
	var sleep_immune := sleeper.duplicate(true)
	sleep_immune["conditions"] = {}
	sleep_immune["spell_effects"] = {}
	sleep_immune["condition_sources"] = {}
	sleep_immune["condition_immunities"] = ["exhaustion"]
	sleep_immune["saving_throw_bonuses"]["WIS"] = -100
	var immune_cast := SpellEffects.begin_cast(first, sleep_spell)
	prepared_sleep = sleep_spell.duplicate(true)
	prepared_sleep["_effect_cast"] = immune_cast
	var immune_sleep_result := CombatAction.resolve_spell(first, sleep_immune, prepared_sleep, false, {}, [], 1, 5)
	check.call(immune_sleep_result.get("automatic_save", false) and not CombatAction.has_condition(sleep_immune, "incapacitated") and not SpellEffects.has_spell(sleep_immune, "sleep"), "Exhaustion-immune targets automatically succeed against Sleep")
	print("SLEEP_SEQUENCE_CHECKS_COMPLETE")
	var jump_spell := DataLoader.get_spell("jump")
	check.call(SpellSupport.is_available(jump_spell) and SpellEffects.manages(jump_spell) and int(jump_spell.get("duration_seconds", 0)) == 60 and int(jump_spell.get("upcast", {}).get("additional_targets_per_level", 0)) == 1, "Jump is a source-owned one-minute effect with SRD upcast targets")

	var invisible := DataLoader.get_spell("invisibility")
	first.level = 3
	first.spell_slots["2"] = 1
	first.wizard_spellbook.append("invisibility")
	check.call(SpellSupport.is_available(invisible) and SpellEffects.manages(invisible) and int(invisible.get("duration_seconds", 0)) == 3600 and int(invisible.get("upcast", {}).get("additional_targets_per_level", 0)) == 1 and first.get_spell_option_ids(false).has("invisibility"), "Invisibility is a one-hour source-owned effect with one extra target per slot above 2")
	var invisibility_attack_cast := SpellEffects.begin_cast(first, invisible)
	first.concentrating_on = {"spell_id": "invisibility", "effect_source": invisibility_attack_cast["source_id"], "targets": [ally]}
	SpellEffects.grant(ally, invisibility_attack_cast, "invisible")
	var invisibility_dummy := {"id": "invisibility-attack-dummy", "name": "Attack Dummy", "current_hp": 50, "max_hp": 50, "temp_hp": 0, "armor_class": -100, "is_alive": true, "conditions": {}, "condition_sources": {}, "spell_effects": {}, "damage_resistances": [], "damage_immunities": []}
	var invisibility_weapon := DataLoader.get_item("longsword")
	var ally_was_invisible_before_attack := CombatAction.is_invisible(ally) and SpellEffects.has_spell(ally, "invisibility")
	seed(6821)
	var invisibility_expected_roll := ally.make_attack_roll("STR", true, false, invisibility_weapon)
	seed(6821)
	var invisibility_attack := CombatAction.resolve_weapon_attack(ally, invisibility_dummy, invisibility_weapon)
	check.call(ally_was_invisible_before_attack and int(invisibility_attack.get("attack_roll", 0)) == int(invisibility_expected_roll.get("total", 0)) and not CombatAction.is_invisible(ally) and not SpellEffects.has_spell(ally, "invisibility"), "An Invisible target's attack benefits from Advantage, then that target's spell effect ends after the attack roll")
	SpellEffects.reconcile([first], [first, ally])
	check.call(first.concentrating_on.is_empty(), "Concentration clears after its last Invisibility target ends early")
	var invisibility_damage_cast := SpellEffects.begin_cast(first, invisible)
	first.concentrating_on = {"spell_id": "invisibility", "effect_source": invisibility_damage_cast["source_id"], "targets": [ally]}
	SpellEffects.grant(ally, invisibility_damage_cast, "invisible")
	CombatAction.resolve_damage(invisibility_dummy, 1, "fire", {}, false, false, ally)
	check.call(not CombatAction.is_invisible(ally) and not SpellEffects.has_spell(ally, "invisibility"), "Dealing damage through the shared damage resolver ends Invisibility")
	var invisibility_self_cast := SpellEffects.begin_cast(first, invisible)
	first.concentrating_on = {"spell_id": "invisibility", "effect_source": invisibility_self_cast["source_id"], "targets": [first]}
	SpellEffects.grant(first, invisibility_self_cast, "invisible")
	var cast_from_invisibility := CombatAction.resolve_spell(first, invisibility_dummy, DataLoader.get_spell("fire_bolt"), false, {}, [], 0, 30)
	SpellEffects.reconcile([first], [first, ally, invisibility_dummy])
	check.call(bool(cast_from_invisibility.get("success", false)) and not CombatAction.is_invisible(first) and first.concentrating_on.is_empty(), "Casting another spell ends Invisibility and releases the now-empty Concentration")
	first.known_spells.append("invisibility")
	first.feature_choices[first.get_spellcasting_feature_id()].append("invisibility")
	var darkvision_spell := DataLoader.get_spell("darkvision")
	check.call(SpellSupport.is_available(darkvision_spell) and SpellEffects.manages(darkvision_spell) and int(darkvision_spell.get("duration_seconds", 0)) == 28800 and darkvision_spell.get("effects", []).size() == 1, "Darkvision grants the source-owned 150-foot sense for eight hours")
	var darkvision_cast := SpellEffects.begin_cast(first, darkvision_spell)
	SpellEffects.grant(ally, darkvision_cast, "darkvision")
	check.call(SpellEffects.has_spell(ally, "darkvision") and CombatAction.has_condition(ally, "darkvision"), "A selected creature receives a source-owned Darkvision effect")
	check.call(CombatPerception._darkvision_range_feet(ally) >= 150 and SpellEffects.granted_sense_range(ally, "darkvision") == 150, "Darkvision's 150-foot range comes from the spell's grants_senses data")
	# ADR-0018: a renamed copy grants the same sense with no ID branch.
	var renamed_darkvision: Dictionary = darkvision_spell.duplicate(true)
	renamed_darkvision["id"] = "fixture_renamed_night_eyes"
	renamed_darkvision["name"] = "Night Eyes"
	DataLoader.spells[renamed_darkvision.id] = renamed_darkvision
	var renamed_holder := Character.new()
	SpellEffects.grant(renamed_holder, SpellEffects.begin_cast(first, renamed_darkvision), "darkvision")
	check.call(SpellEffects.granted_sense_range(renamed_holder, "darkvision") == 150 and CombatPerception._darkvision_range_feet(renamed_holder) >= 150, "A renamed Darkvision copy grants the same 150-foot darkvision")
	DataLoader.spells.erase(renamed_darkvision.id)
	var true_seeing_holder := Character.new()
	SpellEffects.grant(true_seeing_holder, SpellEffects.begin_cast(first, DataLoader.get_spell("true_seeing")), "truesight")
	check.call(CombatPerception._has_truesight(true_seeing_holder, 120) and not CombatPerception._has_truesight(true_seeing_holder, 125), "True Seeing's 120-foot truesight comes from the spell's grants_senses data")
	SpellEffects.advance_time([ally], 28794)
	check.call(SpellEffects.has_spell(ally, "darkvision"), "Darkvision remains active until its eight-hour duration elapses")
	SpellEffects.advance_time([ally], 6)
	check.call(not SpellEffects.has_spell(ally, "darkvision") and not CombatAction.has_condition(ally, "darkvision"), "Darkvision condition and sense expire at eight hours")
	print("DARKVISION_EFFECT_CHECKS_COMPLETE")
	var see_invisibility_spell := DataLoader.get_spell("see_invisibility")
	check.call(SpellSupport.is_available(see_invisibility_spell) and SpellEffects.manages(see_invisibility_spell) and int(see_invisibility_spell.get("duration_seconds", 0)) == 3600 and str(see_invisibility_spell.get("target", "")) == "self", "See Invisibility grants a one-hour self-targeted sense")
	var see_invisibility_cast := SpellEffects.begin_cast(first, see_invisibility_spell)
	SpellEffects.grant(first, see_invisibility_cast, "see_invisibility")
	var see_invisibility_target := {"id": "see-invisibility-target", "name": "Invisible Target", "current_hp": 50, "max_hp": 50, "temp_hp": 0, "armor_class": -100, "is_alive": true, "conditions": {"invisible": 100}, "condition_sources": {}, "spell_effects": {}, "spell_slots": {}}
	var see_invisibility_weapon := DataLoader.get_item("longsword")
	seed(6614)
	var see_invisibility_baseline := first.make_attack_roll("STR", false, false, see_invisibility_weapon)
	seed(6614)
	var see_invisibility_attack := CombatAction.resolve_weapon_attack(first, see_invisibility_target, see_invisibility_weapon)
	check.call(CombatAction.can_perceive_invisible(first, 5000) and int(see_invisibility_attack.get("attack_roll", 0)) == int(see_invisibility_baseline.get("total", 0)), "See Invisibility lets its caster perceive an invisible target at any modeled distance")
	SpellEffects.advance_time([first], 3600)
	check.call(not SpellEffects.has_spell(first, "see_invisibility") and not CombatAction.can_perceive_invisible(first, 0), "See Invisibility stops granting perception when its hour expires")
	print("SEE_INVISIBILITY_EFFECT_CHECKS_COMPLETE")
	var true_seeing_spell := DataLoader.get_spell("true_seeing")
	check.call(SpellSupport.is_available(true_seeing_spell) and SpellEffects.manages(true_seeing_spell) and int(true_seeing_spell.get("duration_seconds", 0)) == 3600 and int(true_seeing_spell.get("material_component_cost", 0)) == 25 and bool(true_seeing_spell.get("material_component_consumed", false)), "True Seeing grants one-hour Truesight and requires consumed 25 GP mushroom powder")
	var true_seeing_cast := SpellEffects.begin_cast(first, true_seeing_spell)
	SpellEffects.grant(ally, true_seeing_cast, "truesight")
	check.call(CombatAction.can_perceive_invisible(ally, 120) and not CombatAction.can_perceive_invisible(ally, 121), "True Seeing perception ends beyond its 120-foot Truesight range")
	SpellEffects.advance_time([ally], 3600)
	check.call(not SpellEffects.has_spell(ally, "true_seeing") and not CombatAction.can_perceive_invisible(ally, 120), "True Seeing's timed Truesight ends after one hour")
	print("TRUE_SEEING_EFFECT_CHECKS_COMPLETE")
	var legacy := _character("legacy")
	legacy.from_dict(first.to_dict())
	check.call(legacy.wizard_spellbook.has("invisibility") and legacy.known_spells.has("invisibility"), "Existing unsupported spell ownership survives reconstruction")
	var clean := ally.to_dict()
	clean.erase("spell_effects")
	clean.erase("condition_sources")
	clean.erase("spell_cast_serial")
	clean.erase("spell_concentration")
	check.call(SpellEffects.saved_state_error(clean).is_empty(), "Older saves without effect fields remain valid")
	var immune := monster.duplicate(true)
	immune["condition_immunities"] = ["paralyzed"]
	immune["conditions"] = {}
	immune["spell_effects"] = {}
	immune["condition_sources"] = {}
	immune["saving_throw_bonuses"]["WIS"] = -100
	_hold(second, immune)
	SpellEffects.reconcile([second], [immune])
	check.call(not CombatAction.is_paralyzed(immune) and SpellEffects.records(immune).is_empty() and second.concentrating_on.is_empty(), "Immune targets acquire neither effects nor concentration links")

	var beacon := DataLoader.get_spell("beacon_of_hope")
	check.call(SpellSupport.is_available(beacon) and SpellEffects.manages(beacon) and int(beacon.get("duration_seconds", 0)) == 60 and int(beacon.get("range", 0)) == 6, "Beacon of Hope is an available 30-foot, one-minute concentration spell")
	check.call(Dice.maximum_dice_string("2d8 + 3") == 19 and Dice.maximum_dice_string("4d8+15") == 47, "Healing maximum calculation handles multiple dice and fixed bonuses")
	var beacon_cast := SpellEffects.begin_cast(first, beacon)
	first.concentrating_on = {"spell_id": "beacon_of_hope", "effect_source": beacon_cast["source_id"], "targets": []}
	var beacon_target := _character("beacon-target")
	beacon_target.max_hp = 100
	beacon_target.current_hp = 1
	var beacon_monster := {"id": "beacon-monster", "name": "Beacon Monster", "is_alive": true, "current_hp": 10, "max_hp": 20, "ability_scores": {"WIS": 10}, "saving_throw_bonuses": {"WIS": 0}, "conditions": {}, "spell_effects": {}}
	SpellEffects.grant_beacon_of_hope(beacon_target, beacon_cast)
	SpellEffects.grant_beacon_of_hope(beacon_monster, beacon_cast)
	first.concentrating_on["targets"] = [beacon_target, beacon_monster]
	var beacon_heal := EventResolver.apply_effects(beacon_target, [{"type": "heal", "value": "2d8 + 3"}], first)
	check.call(beacon_target._has_saving_throw_advantage("WIS") and not beacon_target._has_saving_throw_advantage("CON") and int(beacon_heal[0].get("amount", 0)) == 19 and SpellEffects.has_spell(beacon_monster, "beacon_of_hope"), "Beacon grants Wisdom Advantage and maximizes ordinary healing on both Characters and monsters")
	var beacon_roll_events: Array[Dictionary] = []
	var beacon_roll_recorder := func(details: Dictionary) -> void: beacon_roll_events.append(details.duplicate(true))
	Dice.dice_rolled.connect(beacon_roll_recorder)
	beacon_target.current_hp = 0
	beacon_target.make_death_save()
	var beacon_death_save_advantage := beacon_roll_events.any(func(details: Dictionary) -> bool: return str(details.get("type", "")) == "advantage")
	beacon_roll_events.clear()
	BarbarianRules.roll_monster_save(beacon_monster, "WIS")
	var beacon_monster_save_advantage := beacon_roll_events.any(func(details: Dictionary) -> bool: return str(details.get("type", "")) == "advantage")
	Dice.dice_rolled.disconnect(beacon_roll_recorder)
	check.call(beacon_death_save_advantage and beacon_monster_save_advantage, "Beacon rolls Death Saving Throws and monster Wisdom saves with Advantage")
	SpellEffects.advance_time([first, beacon_target, beacon_monster], 60)
	check.call(not SpellEffects.has_spell(beacon_target, "beacon_of_hope") and not SpellEffects.has_spell(beacon_monster, "beacon_of_hope") and first.concentrating_on.is_empty(), "Beacon's one-minute duration removes target benefits and releases concentration")

	# --- S-070 / V-048 Long-duration persistence and Rest Lifecycle checks ---
	# 1. parse_duration_seconds
	check.call(SpellEffects.parse_duration_seconds({"duration": "8 hours"}) == 28800, "8 hours parses to 28800 seconds")
	check.call(SpellEffects.parse_duration_seconds({"duration": "24 hours"}) == 86400, "24 hours parses to 86400 seconds")
	check.call(SpellEffects.parse_duration_seconds({"duration": "7 days"}) == 604800, "7 days parses to 604800 seconds")
	check.call(SpellEffects.parse_duration_seconds({"duration": "10 days"}) == 864000, "10 days parses to 864000 seconds")
	check.call(SpellEffects.parse_duration_seconds({"duration": "30 days"}) == 2592000, "30 days parses to 2592000 seconds")
	check.call(SpellEffects.parse_duration_seconds({"duration": "Until dispelled"}) == -1, "Until dispelled parses to -1")
	check.call(SpellEffects.parse_duration_seconds({"duration": "Instantaneous"}) == 0, "Instantaneous parses to 0 seconds")

	# 2. Prune preservation of non-condition records and cleanup of cured condition records
	var test_actor := Character.new()
	test_actor.character_id = "test_actor_s070"
	test_actor.spell_effects["long_buff"] = {
		"source_id": "long_buff",
		"caster_id": "test_actor_s070",
		"spell_id": "mage_armor",
		"remaining_seconds": 28800,
		"ac_floor": 13,
		"conditions": []
	}
	test_actor.spell_effects["dispelled_buff"] = {
		"source_id": "dispelled_buff",
		"caster_id": "test_actor_s070",
		"spell_id": "arcane_lock",
		"remaining_seconds": -1,
		"source_benefits": [{"kind": "ac", "amount": 1}],
		"conditions": []
	}
	test_actor.spell_effects["cured_condition_buff"] = {
		"source_id": "cured_condition_buff",
		"caster_id": "test_actor_s070",
		"spell_id": "bless",
		"remaining_seconds": 60,
		"conditions": []
	}
	SpellEffects.prune(test_actor)
	check.call(test_actor.spell_effects.has("long_buff"), "SpellEffects.prune preserves active ac_floor record with remaining_seconds > 0")
	check.call(test_actor.spell_effects.has("dispelled_buff"), "SpellEffects.prune preserves until-dispelled source_benefits record with remaining_seconds == -1")
	check.call(not test_actor.spell_effects.has("cured_condition_buff"), "SpellEffects.prune removes condition spell record once its condition is gone even while duration remains")

	# 3. Rest lifecycle: rest-start expiry, start_rest, advance_rest, interrupt_rest, data-driven Elven Trance
	var elf_char := Character.new()
	elf_char.character_id = "elf_s070"
	elf_char.race_id = "elf"
	elf_char.max_hp = 30
	elf_char.current_hp = 10
	elf_char.spell_effects["rest_start_ward"] = {
		"source_id": "rest_start_ward",
		"caster_id": "elf_s070",
		"spell_id": "fixture:rest_start_ward",
		"remaining_seconds": 3600,
		"concentration": false,
		"source_benefits": [{"kind": "ac", "amount": 1}],
		"source_end_rules": [{"event": "status", "actor": "recipient", "status": "rest_started"}],
		"conditions": []
	}

	var human_char := Character.new()
	human_char.character_id = "human_s070"
	human_char.race_id = "human"
	human_char.max_hp = 30
	human_char.current_hp = 10

	check.call(RestRules.has_trance(elf_char), "Elf character has data-driven Trance duration")
	check.call(not RestRules.has_trance(human_char), "Human character does not have Trance")
	check.call(RestRules.required_rest_duration_seconds(elf_char, "long_rest") == 14400, "Elf long rest required duration is 14400 seconds (4 hours)")
	check.call(RestRules.required_rest_duration_seconds(human_char, "long_rest") == 28800, "Human long rest required duration is 28800 seconds (8 hours)")

	# Start rest
	var rest_session := RestRules.start_rest("long_rest", [elf_char, human_char], {"allow_in_test": true})
	check.call(bool(rest_session.get("success", false)), "start_rest initializes an active rest session")
	check.call(not elf_char.spell_effects.has("rest_start_ward") and elf_char.current_hp == 10, "Starting a rest expires rest_started sources immediately without granting completion benefits at start")
	var active_rest: Dictionary = rest_session["active_rest"]
	check.call(str(active_rest.get("status", "")) == "in_progress", "active rest session status is in_progress")

	# Advance rest to 4 hours (14400s)
	var adv1 := RestRules.advance_rest(active_rest, 14400, {"skip_campaign_time": true})
	check.call(adv1.get("newly_completed", []).has(elf_char), "Elf completes Long Rest at 4 hours")
	check.call(not adv1.get("newly_completed", []).has(human_char), "Human has not yet completed Long Rest at 4 hours")
	check.call(elf_char.current_hp == 30, "Elf receives long rest HP recovery after 4 hours")
	check.call(human_char.current_hp == 10, "Human receives no HP recovery yet at 4 hours")

	# Interrupt rest at 5 hours (18000s)
	var interrupt_result := RestRules.interrupt_rest(active_rest, "combat")
	check.call(bool(interrupt_result.get("interrupted", false)), "interrupt_rest marks rest session interrupted")
	check.call(interrupt_result.get("incomplete_participants", []).has(human_char), "Human is marked incomplete on rest interruption")
	check.call(human_char.current_hp == 10, "Interrupted human gets zero long rest benefits")
	check.call(elf_char.current_hp == 30, "Completed elf keeps long rest benefits despite subsequent party interruption")

	var elf_only_rest := RestRules.complete_long_rest([elf_char], {"allow_in_test": true, "skip_campaign_time": true})
	check.call(int(elf_only_rest.get("elapsed_seconds", 0)) == 14400, "An all-Elf party completes a Long Rest in 4 hours (14400s)")
	_detection_and_masking_checks(check)

	print("BEACON_OF_HOPE_EFFECT_CHECKS_COMPLETE")


static func _detection_and_masking_checks(check: Callable) -> void:
	var grid := Batch053Checks.grid()
	var observer := _character("cxm39_observer")
	var stone_hex := Vector2i(1, 0)
	grid.get_tile(stone_hex).custom_properties = {"barrier_material": "stone", "barrier_thickness_inches": 6.0}
	check.call(not DetectionRules.barrier_blocks_detection(Vector2i.ZERO, Vector2i(2, 0), grid), "CXM-39 6 inches of stone does not block detection")
	grid.get_tile(stone_hex).custom_properties = {"barrier_material": "stone", "barrier_thickness_inches": 12.0}
	check.call(DetectionRules.barrier_blocks_detection(Vector2i.ZERO, Vector2i(2, 0), grid), "CXM-39 1 foot of stone blocks general detection")
	check.call(not DetectionRules.barrier_blocks_detection(Vector2i.ZERO, Vector2i(2, 0), grid, true), "CXM-39 stone does not block lead-only Locate detection")
	grid.get_tile(stone_hex).custom_properties = {"barrier_material": "lead", "barrier_thickness_inches": 0.1}
	check.call(DetectionRules.barrier_blocks_detection(Vector2i.ZERO, Vector2i(2, 0), grid, true), "CXM-39 thin sheet of lead blocks Locate detection")
	grid.get_tile(stone_hex).custom_properties = {"blocks_sight": true}
	check.call(not DetectionRules.barrier_blocks_detection(Vector2i.ZERO, Vector2i(2, 0), grid), "CXM-39 sight-blocking glass without thickness does not block detection")

	var masked_fiend := {"id": "cxm39_fiend", "creature_type": "fiend", "plane": "material", "spell_effects": {"nystul_1": {"spell_id": "nystuls_magic_aura", "mask_creature_type": "humanoid"}}}
	check.call(DetectionRules.effective_creature_type(masked_fiend) == "humanoid" and masked_fiend.creature_type == "fiend", "CXM-39 Nystul mask changes detected type without mutating real creature_type")
	var non_magic_item := {"id": "cxm39_sword", "magical": false, "plane": "material", "false_aura": {"mode": "magical", "school": "evocation"}}
	var aura := DetectionRules.detect_magic_aura(observer, non_magic_item, Vector2i.ZERO, Vector2i(2, 0), grid)
	check.call(aura.get("detected", false) and aura.get("school", "") == "evocation" and not bool(non_magic_item.magical), "CXM-39 Nystul false aura reports school without making the item magical")

	var nondetected_magic := {"id": "cxm39_ring", "magical": true, "school": "abjuration", "nondetected": true, "plane": "material"}
	check.call(not DetectionRules.detect_magic_aura(observer, nondetected_magic, Vector2i.ZERO, Vector2i(2, 0), grid).get("detected", true), "CXM-39 Nondetection hides target from Detect Magic")
	var ethereal_magic := {"id": "cxm39_ghost", "magical": true, "school": "necromancy", "plane": "ethereal"}
	check.call(not DetectionRules.detect_magic_aura(observer, ethereal_magic, Vector2i.ZERO, Vector2i(2, 0), grid).get("detected", true), "CXM-39 other-plane target is not detected")

	var traps := [{"id": "t1", "nature": "poison_dart", "hex_position": Vector2i(2, 0), "plane": "material"}]
	var trap_res := DetectionRules.find_traps_summary(observer, traps, Vector2i.ZERO, grid)
	check.call(trap_res.get("present", false) and trap_res.get("natures", []) == ["poison_dart"] and not trap_res.has("hex"), "CXM-39 Find Traps reports presence and nature without leaking location")

	var locate_res := DetectionRules.locate_nearest(observer, [{"id": "far", "hex_position": Vector2i(4, 0)}, {"id": "near", "hex_position": Vector2i(2, 0)}], Vector2i.ZERO, grid)
	check.call(locate_res.get("found", false) and locate_res.get("target_id", "") == "near" and int(locate_res.get("distance_feet", 0)) == 10, "CXM-39 Locate finds nearest unblocked target")

	var silent_beast := {"id": "cxm39_beast", "ability_scores": {"INT": 2}, "plane": "material"}
	check.call(not DetectionRules.detect_thoughts_probe(observer, silent_beast, Vector2i.ZERO, Vector2i(2, 0), grid).get("detected", true), "CXM-39 Detect Thoughts ignores INT <= 3 creatures")
	var thinker := {"id": "cxm39_thinker", "ability_scores": {"INT": 12}, "languages": ["Common"], "surface_thoughts": "guarding the door", "plane": "material"}
	var thoughts := DetectionRules.detect_thoughts_probe(observer, thinker, Vector2i.ZERO, Vector2i(2, 0), grid)
	check.call(thoughts.get("detected", false) and thoughts.get("thoughts", "") == "guarding the door", "CXM-39 Detect Thoughts reads authored surface thoughts")
	grid.free()

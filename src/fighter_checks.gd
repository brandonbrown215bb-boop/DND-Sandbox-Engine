## Production-record checks for Fighter progression and previously unsafe
## resource/action boundaries. Called by the ordinary Godot logic runner.
class_name FighterChecks
extends RefCounted

static func run(check: Callable) -> void:
	_data_mastery_checks(check)
	var c := _fighter()
	for level in range(1, 21):
		check.call(c.level == level, "Fighter reaches level %d through normal progression" % level)
		check.call(c.get_feature_max_uses("fighter_second_wind") == (2 if level < 4 else (3 if level < 10 else 4)), "Second Wind capacity at level %d" % level)
		check.call(c.extra_attacks == (0 if level < 5 else (1 if level < 11 else (2 if level < 20 else 3))), "Attack count at level %d" % level)
		check.call(c.crit_range == (20 if level < 3 else (19 if level < 15 else 18)), "Champion weapon critical range at level %d" % level)
		if level >= 2:
			check.call(c.get_feature_max_uses("fighter_action_surge") == (2 if level >= 17 else 1), "Action Surge capacity at level %d" % level)
		if level >= 9:
			check.call(c.get_feature_max_uses("fighter_indomitable") == (3 if level >= 17 else (2 if level >= 13 else 1)), "Indomitable capacity at level %d" % level)
		var restored := Character.new()
		restored.from_dict(c.to_dict())
		check.call(restored.extra_attacks == c.extra_attacks and restored.crit_range == c.crit_range and restored.feature_uses == c.feature_uses, "Fighter level %d round-trip rebuilds features without duplicating or refilling" % level)
		if level < 20:
			c.level_up()
	c.level_up()
	check.call(c.level == 20, "Fighter cannot advance past 20")
	check.call(c.get_feature("fighter_tactical_shift").get("type") == "passive" and c.get_feature("fighter_indomitable").get("type") == "triggered", "Triggered features are not fake active buttons")
	check.call(FighterRules.pending_asi(c) == 6, "Six Fighter ability improvements remain available until selected")
	c.ability_scores.set_score("CON", 13)
	var old_hp := c.max_hp
	check.call(FighterRules.improve_scores(c, "CON", "DEX") and c.max_hp == old_hp + 20, "Constitution improvement adjusts every Fighter level's HP")
	c.ability_scores.set_score("STR", 20)
	check.call(not FighterRules.improve_scores(c, "STR", "STR") and FighterRules.pending_asi(c) == 5, "Illegal ability cap does not spend an improvement")
	check.call(FighterRules.choose_boon(c, "STR") and c.ability_scores.get_score("STR") == 21, "Level 19 Combat Prowess can exceed 20")
	check.call(not FighterRules.choose_boon(c, "DEX"), "Epic Boon cannot be taken twice")
	c.fighter_training["styles"] = ["defense"]
	check.call(FighterRules.choose_style(c, "archery") and not FighterRules.choose_style(c, "archery"), "Champion adds a different second style only")
	check.call(c.get_ac() == c.base_ac + 1 and c.get_attack_style_bonus(DataLoader.get_item("longbow")) == 2 and c.get_attack_style_bonus(DataLoader.get_item("longsword")) == 0, "Defense and Archery apply only to eligible equipment")
	c.inventory.unequip(Inventory.Slot.BODY)
	c._recalculate_ac()
	check.call(c.get_ac() == c.base_ac, "Defense gives no unarmored AC bonus")
	c.fighter_training["styles"] = ["great_weapon_fighting"]
	c.inventory.unequip(Inventory.Slot.SHIELD)
	var detail := {"dice_terms": [{"results": [1, 2, 5], "subtotal": 8}]}
	check.call(FighterRules.weapon_damage(c, DataLoader.get_item("greatsword"), detail) == 3 and detail["dice_terms"][0]["results"] == [3, 3, 5], "2024 Great Weapon Fighting raises 1s and 2s to 3")
	check.call(FighterRules.weapon_damage(c, DataLoader.get_item("longbow"), {"dice_terms": [{"results": [1], "subtotal": 1}]}) == 0, "Great Weapon Fighting never raises ranged damage")
	var versatile := DataLoader.get_item("longsword")
	check.call(FighterRules.weapon_damage(c, versatile, {"dice_terms": [{"results": [1, 2], "subtotal": 3}]}) == 3, "Great Weapon Fighting raises versatile melee dice with both hands free")
	var one_hand_weapon := versatile.duplicate(true)
	one_hand_weapon["_damage_two_hands"] = false
	check.call(FighterRules.weapon_damage(c, one_hand_weapon, {"dice_terms": [{"results": [1], "subtotal": 1}]}) == 0 and FighterRules.weapon_damage(c, {"type": "spell", "properties": []}, {"dice_terms": [{"results": [1], "subtotal": 1}]}) == 0, "One-handed attacks and spell dice do not gain Great Weapon Fighting")
	check.call(FighterRules.weapon_damage(c, {"properties": ["versatile", "thrown"], "range": 1, "attack_distance": 3}, {"dice_terms": [{"results": [1], "subtotal": 1}]}) == 0, "A thrown versatile weapon does not gain the two-handed melee style")
	check.call(FighterRules.weapon_damage(c, DataLoader.get_item("greatsword"), {"dice_terms": [{"label": "-d4", "results": [1], "subtotal": -1}]}) == 0, "Great Weapon Fighting does not raise a subtracted die")
	var rider_fighter := _fighter()
	rider_fighter.fighter_training["styles"] = ["great_weapon_fighting"]
	for candidate in 10000:
		seed(candidate)
		var attack_face := randi_range(1, 20)
		randi_range(1, 6)
		randi_range(1, 6)
		if attack_face > 1 and attack_face < 20 and randi_range(1, 4) == 1:
			seed(candidate)
			break
	var rider_target := {"id": "style-rider-target", "armor_class": 1, "current_hp": 100, "is_alive": true}
	var rider_hit := CombatAction.resolve_weapon_attack(rider_fighter, rider_target, DataLoader.get_item("greatsword"), false, false, {}, {"formula": "1d4", "type": "radiant", "label": "Test rider"})
	var rider_components: Array = rider_hit.get("damage_components", [])
	check.call(rider_hit.get("hit", false) and rider_components.size() == 2 and int(rider_components[1].get("value", 0)) == 3, "Great Weapon Fighting raises an extra attack damage die through the weapon resolver")
	rider_fighter.inventory.equip(Inventory.Slot.SHIELD, "shield", true)
	var captured_weapon := CombatAction.weapon_profile_for_hit(rider_fighter, rider_target, rider_hit)
	check.call(bool(captured_weapon.get("_damage_two_hands", false)) and CombatAction.weapon_profile_for_hit(rider_fighter, rider_target, rider_hit.duplicate()).is_empty() and CombatAction.weapon_profile_for_hit(rider_fighter, {"id": "other"}, rider_hit).is_empty(), "The hit receipt preserves its original grip and refuses copied or other-target Smite profiles")
	rider_fighter.features.append({"id": "fixture:style_rider", "effects": [{"type": "weapon_damage_rider", "trigger": "weapon_attack_hit", "dice_by_level": {"1": "1d4"}, "damage_type": "radiant"}]})
	_seed_die(4, 1)
	var late_riders := CombatAction.resolve_weapon_damage_riders(rider_fighter, rider_target, {}, DataLoader.get_item("greatsword"), false, true, rider_hit)
	check.call(late_riders.size() == 1 and int(late_riders[0].get("damage", 0)) == 3, "Great Weapon Fighting raises separately settled hit-rider dice using the captured weapon")
	var critical_fighter := _fighter()
	critical_fighter.level_up()
	critical_fighter.level_up()
	for face in [18, 19, 20]:
		for profile in [DataLoader.get_item("greatsword"), CombatAction.unarmed_attack_profile(critical_fighter), {}]:
			_seed_die(20, face)
			var attack := critical_fighter.make_attack_roll("STR", false, false, profile)
			check.call(int(attack.get("natural", 0)) == face and bool(attack.get("is_crit", false)) == (face >= (19 if not profile.is_empty() else 20)), "Expanded critical threshold retains natural %d for weapon, unarmed, or spell roll" % face)
		for profile in [DataLoader.get_item("greatsword"), CombatAction.unarmed_attack_profile(critical_fighter)]:
			var crit_target := {"id": "threshold-target", "armor_class": 1000, "current_hp": 100, "is_alive": true}
			_seed_die(20, face)
			var actual := CombatAction.resolve_weapon_attack(critical_fighter, crit_target, profile)
			check.call(bool(actual.get("hit", false)) == (face >= 19) and (face < 19 or bool(actual.get("crit", false))), "Natural %d uses the expanded threshold through the actual weapon or Unarmed Strike" % face)
	DataLoader._load_json_file("res://data/fixtures/batch_cxm_06/feats/whole_roll.json", "feat")
	var whole_fighter := _fighter()
	whole_fighter.origin_feat = "savage_attacker"
	check.call(FeatRules.weapon_damage_roll_choice(whole_fighter).get("id", "") == "savage_attacker", "The Soldier's loaded Origin feat supplies the whole-roll rule")
	whole_fighter.origin_feat = "fixture:whole_roll"
	CombatAction.advance_combat_turn(whole_fighter, 1)
	var whole_target := {"id": "whole-roll-target", "armor_class": 1, "current_hp": 200, "is_alive": true}
	var rider_rolls := {"count": 0}
	var capture_rider := func(event):
		if int(event.get("sides", 0)) == 4 and str(event.get("type", "")) == "multiple": rider_rolls.count += 1
	Dice.dice_rolled.connect(capture_rider)
	_seed_die(20, 20)
	var offer := CombatAction.resolve_weapon_attack(whole_fighter, whole_target, DataLoader.get_item("greatsword"), false, false, {"allow_whole_damage_choice": true}, {"formula": "1d4", "type": "radiant"})
	check.call(offer.get("whole_damage_request", {}).get("phase", "") == "offer" and whole_target.current_hp == 200, "Whole-roll choice pauses after a critical hit before damage")
	var choose := CombatAction.resume_whole_damage(offer, "use")
	var candidates: Array = choose.get("whole_damage_request", {}).get("rolls", [])
	check.call(choose.get("whole_damage_request", {}).get("phase", "") == "choose" and candidates.size() == 2 and candidates[0].size() == 2 and candidates[1].size() == 2, "Both whole-roll candidates include base and critical weapon dice")
	var whole_hit := CombatAction.resume_whole_damage(choose, "second")
	Dice.dice_rolled.disconnect(capture_rider)
	check.call(whole_hit.get("hit", false) and int(whole_hit.get("whole_damage_selected", -1)) == 1 and whole_hit.get("damage_components", []).size() == 2 and whole_target.current_hp < 200 and rider_rolls.count == 2, "A selected whole critical weapon roll settles once and rolls the separate rider and its critical die once each")
	check.call(CombatAction.resume_whole_damage(choose, "first").get("refused", false) and CombatAction.resume_whole_damage(offer, "use").get("refused", false), "Whole-roll continuations cannot be replayed")
	_seed_die(20, 10)
	var locked := CombatAction.resolve_weapon_attack(whole_fighter, whole_target, DataLoader.get_item("greatsword"), false, false, {"allow_whole_damage_choice": true})
	check.call(locked.get("hit", false) and not locked.has("whole_damage_request"), "Whole-roll use is locked for the rest of this turn")
	CombatAction.advance_combat_turn(null, 1)
	_seed_die(20, 10)
	var other_turn := CombatAction.resolve_weapon_attack(whole_fighter, whole_target, DataLoader.get_item("greatsword"), false, false, {"allow_whole_damage_choice": true})
	check.call(other_turn.get("whole_damage_request", {}).get("phase", "") == "offer", "Whole-roll use refreshes on another creature's turn")
	var declined := CombatAction.resume_whole_damage(other_turn, "decline")
	check.call(declined.get("hit", false), "Declining the whole-roll choice still settles the hit")
	_seed_die(20, 10)
	var after_decline := CombatAction.resolve_weapon_attack(whole_fighter, whole_target, DataLoader.get_item("greatsword"), false, false, {"allow_whole_damage_choice": true})
	check.call(after_decline.has("whole_damage_request"), "Declining leaves the turn's whole-roll use available")
	CombatAction.resume_whole_damage(after_decline, "decline")
	var unarmed := CombatAction.unarmed_attack_profile(whole_fighter)
	unarmed["damage"] = "1d6+STR"
	_seed_die(20, 10)
	var unarmed_hit := CombatAction.resolve_weapon_attack(whole_fighter, whole_target, unarmed, false, false, {"allow_whole_damage_choice": true})
	check.call(unarmed_hit.get("hit", false) and not unarmed_hit.has("whole_damage_request"), "Unarmed damage dice never offer the weapon-only whole-roll choice")
	var fixed_weapon := {"id": "fixture:fixed_weapon", "type": "weapon", "damage": "1+DEX", "damage_type": "piercing", "ability": "DEX", "range": 1}
	_seed_die(20, 10)
	var fixed_hit := CombatAction.resolve_weapon_attack(whole_fighter, whole_target, fixed_weapon, false, false, {"allow_whole_damage_choice": true})
	check.call(fixed_hit.get("hit", false) and not fixed_hit.has("whole_damage_request"), "An ability name containing D does not count as a weapon damage die")
	c.long_rest()
	check.call(FighterRules.choose_mastery(c, "scimitar", 0) and not FighterRules.choose_mastery(c, "dagger", 1), "Long Rest permits exactly one mastery replacement")
	check.call(FighterRules.choose_mastery(c, "warhammer") and FighterRules.mastery(c, DataLoader.get_item("warhammer")) == "push", "Higher-level capacity accepts a new weapon mastery")
	c.fighter_training["tactical_master"] = "sap"
	check.call(FighterRules.mastery(c, DataLoader.get_item("warhammer")) == "sap" and FighterRules.mastery(c, DataLoader.get_item("dagger")) == "", "Tactical Master replaces only a trained weapon property")
	c.feature_uses["fighter_second_wind"] = 1
	_seed_die(10, 10)
	var mind := FighterRules.tactical_mind(c, 9, 15)
	check.call(mind["total"] == 19 and mind["spent"] and c.feature_uses["fighter_second_wind"] == 0, "Tactical Mind spends Second Wind on a converted success")
	c.feature_uses["fighter_second_wind"] = 1
	_seed_die(10, 1)
	mind = FighterRules.tactical_mind(c, 1, 30)
	check.call(mind["total"] == 2 and not mind["spent"] and c.feature_uses["fighter_second_wind"] == 1, "Still-failed Tactical Mind keeps its Second Wind use")
	check.call(FighterRules.tactical_mind(c, 30, 30)["bonus"] == 0, "Tactical Mind cannot boost an already successful check")
	c.feature_uses["fighter_second_wind"] = 0
	check.call(FighterRules.refund_tactical_mind(c, true) and c.feature_uses["fighter_second_wind"] == 1, "CXM-11 continued-failure Tactical Mind refund restores the exact Second Wind source")
	var ds_char := Batch031Checks._character("cxm11_ds")
	ds_char.current_hp = 0
	ds_char.is_alive = false
	ds_char.add_condition("baned", 10)
	ds_char.exhaustion_level = 5
	ds_char.features.append({"id": "rogue_stroke_of_luck", "name": "Stroke of Luck", "max_uses": 1})
	ds_char.feature_uses["rogue_stroke_of_luck"] = 1
	ds_char.feature_uses["bardic_inspiration_die"] = "1d6"
	_seed_die(20, 20)
	var nat20_ds := ds_char.make_death_save(true, true)
	check.call(nat20_ds.get("natural", 0) == 20 and ds_char.current_hp == 1 and ds_char.feature_uses["rogue_stroke_of_luck"] == 1 and ds_char.feature_uses.has("bardic_inspiration_die"), "CXM-11 Death Save natural 20 retains precedence without spending Stroke of Luck or Bardic Inspiration")
	ds_char.current_hp = 0
	ds_char.is_alive = false
	_seed_die(20, 1)
	var nat1_ds := ds_char.make_death_save(true, false)
	check.call(nat1_ds.get("natural", 0) == 1 and nat1_ds.get("failures", 0) == 2 and ds_char.feature_uses.has("bardic_inspiration_die"), "CXM-11 Death Save natural 1 retains precedence without spending Bardic Inspiration")
	var conc_char := Batch031Checks._character("cxm11_conc")
	conc_char.features.append({"id": "cxm11_conc_adv", "name": "Conc Adv", "effects": [{"type": "concentration_save_advantage"}]})
	conc_char.concentrating_on = {"spell_id": "bless"}
	var conc_res := conc_char.make_saving_throw_result("CON", false, false)
	check.call(str(conc_res.get("roll_mode", "")) == "advantage" and conc_res.get("rolls", []).size() == 2, "CXM-11 concentration_save_advantage grants advantage on concentration saves")
	c.feature_uses["fighter_indomitable"] = 1
	c.fighter_training["auto_indomitable"] = true
	var save := c.saving_throw_to_dc("WIS", 100)
	check.call(save >= 21 and save <= 40 and c.feature_uses["fighter_indomitable"] == 0, "Failed save uses a new roll plus Fighter level and spends Indomitable even if still failed")
	c.feature_uses["fighter_indomitable"] = 1
	c.saving_throw_to_dc("WIS", -100)
	check.call(c.feature_uses["fighter_indomitable"] == 1, "Successful save does not spend Indomitable")
	c.short_rest()
	check.call(c.feature_uses["fighter_indomitable"] == 1 and c.feature_uses["fighter_action_surge"] == 2, "Short Rest restores Surge but not Indomitable")
	c.feature_uses["fighter_action_surge"] = 0
	c.reset_combat_features()
	check.call(c.feature_uses["fighter_action_surge"] == 0, "Starting combat never recharges Action Surge")
	c.long_rest()
	check.call(c.use_feature("fighter_action_surge") and not c.use_feature("fighter_action_surge") and c.feature_uses["fighter_action_surge"] == 1, "Level 17+ Surge still activates only once per turn")
	FighterRules.start_turn(c)
	check.call(c.use_feature("fighter_action_surge") and c.feature_uses["fighter_action_surge"] == 0, "Second Surge use belongs to a different turn")
	var budget := CombatTurnBudget.new()
	budget.grant_surge_action()
	check.call(budget.spend("action") and budget.spend("magic_action") and not budget.can_spend("action"), "Surging before acting preserves the ordinary Magic action")
	budget.reset()
	budget.spend("magic_action")
	budget.grant_surge_action()
	check.call(not budget.can_spend("magic_action") and budget.spend("action") and not budget.spend("action") and budget.bonus_action_available, "Surge grants exactly one non-Magic action without a Bonus Action")
	c.fighter_training["boon"] = ""
	c.feature_choices.erase("fighter_epic_boon")
	var target := {"id": "fighter-test-target", "armor_class": 999, "current_hp": 100, "is_alive": true}
	_seed_die(20, 1)
	var miss := CombatAction.resolve_weapon_attack(c, target, DataLoader.get_item("greatsword"))
	check.call(not miss["hit"] and "fighter-test-target" in c.fighter_studied_targets, "Actual missed attack arms Studied Attacks")
	check.call(FighterRules.attack_advantage(c, target) and not FighterRules.attack_advantage(c, target), "Studied advantage is consumed by only the next attack against its target")
	FighterRules.record_miss(c, target)
	FighterRules.start_turn(c)
	FighterRules.end_turn(c)
	check.call(not FighterRules.attack_advantage(c, target), "Unused Studied Attacks expires at the end of the next turn")
	c.fighter_training["tactical_master"] = "weapon"
	FighterRules.apply_mastery(c, target, DataLoader.get_item("greatsword"), miss)
	check.call(miss["damage"] == c.ability_scores.get_ability_modifier("STR"), "Graze deals ability damage after a miss")
	c.fighter_training["masteries"] = ["longsword", "longbow", "shortsword", "battleaxe"]
	FighterRules.apply_mastery(c, target, DataLoader.get_item("longsword"), {"hit": true, "damage": 1})
	FighterRules.apply_mastery(c, target, DataLoader.get_item("longbow"), {"hit": true, "damage": 1})
	FighterRules.apply_mastery(c, target, DataLoader.get_item("longbow"), {"hit": true, "damage": 1})
	check.call(not target.get("fighter_sap_sources", []).is_empty() and FighterRules.monster_speed(target) == 4, "Sap and non-stacking Slow apply from production weapons")
	var other := _fighter()
	FighterRules.apply_mastery(other, target, DataLoader.get_item("longsword"), {"hit": true, "damage": 1})
	FighterRules.clear_source_effects(c, [target])
	check.call(target.get("fighter_sap_sources", []).size() == 1 and FighterRules.monster_speed(target) == 6, "One Fighter's turn expires only that Fighter's mastery effects")
	c.heroic_inspiration = false
	c.current_hp = 1
	var healing := FighterRules.start_turn(c)
	check.call(c.heroic_inspiration and healing == 5 + c.ability_scores.get_ability_modifier("CON"), "Champion starts combat turns with Inspiration and Survivor healing")
	c.current_hp = 0
	c.is_alive = false
	check.call(FighterRules.start_turn(c) == 0 and c.current_hp == 0, "Survivor rally cannot heal at zero HP")
	_seed_die(20, 18)
	var death := c.make_death_save()
	check.call(death.get("revived", false) and c.current_hp == 1 and c.is_alive, "Survivor death-save 18 benefits from a natural 20")
	c.fighter_training["boon"] = "combat_prowess"
	c.feature_uses.erase("fighter_peerless_used")
	c.feature_uses.erase("epic_boon_combat_prowess_used")
	_seed_die(20, 1)
	var peerless := CombatAction.resolve_weapon_attack(c, target, DataLoader.get_item("longsword"))
	check.call(peerless["hit"] and not peerless["crit"], "Peerless Aim can turn a natural 1 into a noncritical hit")
	_seed_die(20, 1)
	check.call(not CombatAction.resolve_weapon_attack(c, target, DataLoader.get_item("longsword"))["hit"], "Peerless Aim cannot turn a second miss into a hit before the next turn")
	var dto := c.to_dict()
	var reload := Character.new()
	reload.from_dict(JSON.parse_string(JSON.stringify(dto)))
	check.call(reload.fighter_training == c.fighter_training and reload.ability_scores.to_dict() == c.ability_scores.to_dict() and reload.max_hp == c.max_hp, "Selected training, spent improvements, boon, scores and HP survive plain JSON reload")
	_seed_die(20, 18)
	check.call(not c.make_attack_roll("STR")["is_crit"], "Champion critical range never applies to spell attack rolls")
	var dual := _fighter()
	dual.inventory.unequip(Inventory.Slot.SHIELD)
	dual.inventory.add_item("scimitar")
	dual.inventory.equip(Inventory.Slot.WEAPON, "scimitar")
	check.call(not dual.inventory.can_equip(Inventory.Slot.OFFHAND, "scimitar"), "One owned weapon cannot be duplicated into both hands")
	dual.inventory.add_item("scimitar")
	check.call(dual.inventory.can_equip(Inventory.Slot.OFFHAND, "scimitar"), "Two owned copies of one Light weapon type can be wielded together")
	dual.inventory.equip(Inventory.Slot.OFFHAND, "scimitar")
	check.call(not dual.inventory.can_equip(Inventory.Slot.SHIELD, "shield") and not dual.inventory.can_equip(Inventory.Slot.WEAPON, "longsword"), "Light dual wielding cannot silently equip a shield or non-Light main weapon")
	var starting := Inventory.new()
	starting.add_starting_equipment(["shield", "longbow"])
	check.call(starting.get_weapon() == "longbow" and starting.has_item("shield") and not starting.is_slot_equipped(Inventory.Slot.SHIELD), "Two-handed starting equipment stows its shield without losing either item")
	c.feature_uses.erase("fighter_peerless_used")
	c.feature_uses.erase("epic_boon_combat_prowess_used")
	_seed_die(20, 1)
	var spell := CombatAction.resolve_spell(c, target, DataLoader.get_spell("fire_bolt"))
	check.call(spell.get("hit", false) and c.feature_uses.get("fighter_peerless_used", false), "Combat Prowess also turns a missed spell attack into a hit")
	c.heroic_inspiration = true
	c.fighter_training["inspiration_any_die"] = true
	_seed_die(6, 6)
	Dice.parse_dice_string("1d6", {}, c)
	check.call(c.heroic_inspiration and c.fighter_training["inspiration_any_die"], "Armed Inspiration leaves a high damage die and the resource unchanged")
	_seed_die(6, 1)
	Dice.parse_dice_string("1d6", {}, c)
	check.call(not c.heroic_inspiration and not c.fighter_training["inspiration_any_die"], "Any-die Inspiration rerolls a low damage die exactly once")
	c.heroic_inspiration = true
	c.fighter_training["inspiration_any_die"] = true
	_seed_die(20, 1)
	Dice.roll(20, other)
	check.call(c.heroic_inspiration, "Another character's roll cannot consume armed Fighter Inspiration")
	_seed_die(20, 1)
	var inspired_attack := c.make_attack_roll("STR")
	check.call(inspired_attack["roll_results"].size() == 2 and inspired_attack["roll_kept"] == [false, true] and not c.heroic_inspiration, "Inspired attack records both original and mandatory replacement die")
	var fallen := _fighter()
	for i in 8:
		fallen.level_up()
	fallen.current_hp = 0
	fallen.is_alive = false
	fallen.feature_uses["fighter_indomitable"] = 1
	for candidate in 10000:
		seed(candidate)
		if randi_range(1, 20) >= 10:
			continue
		if randi_range(1, 20) != 10:
			continue
		seed(candidate)
		break
	var death_reroll := fallen.make_death_save()
	check.call(death_reroll["natural"] == 10 and fallen.death_save_successes == 1 and fallen.death_save_failures == 0 and fallen.feature_uses["fighter_indomitable"] == 0, "Indomitable rerolls a failed death save before recording success or failure")
	randomize()

## CXM-23: mastery and weapon properties come from item data, so renamed and
## variant weapons work without an ID map.
static func _data_mastery_checks(check: Callable) -> void:
	var kinds := FighterRules.available_weapons()
	check.call(kinds.size() == 38 and "musket" in kinds and "pistol" in kinds and kinds.all(func(id): return str(DataLoader.get_item(id).get("mastery", "")) in FighterRules.MASTERY_PROPERTIES), "All 38 SRD weapon kinds carry a mastery in item data, including Musket and Pistol")
	check.call("druidic_focus_quarterstaff" not in kinds, "A variant weapon is trained through its kind, not offered as its own choice")
	var f := _fighter()
	check.call(FighterRules.mastery(f, DataLoader.get_item("longsword")) == "sap" and FighterRules.mastery(f, DataLoader.get_item("dagger")) == "", "Trained longsword uses Sap from data; untrained dagger gets nothing")
	DataLoader.items["fixture:old_reliable"] = {"id": "fixture:old_reliable", "name": "Old Reliable", "type": "weapon", "weapon_kind": "longsword", "weapon_type": "martial", "damage": "1d8", "versatile_damage": "1d10", "damage_type": "slashing", "properties": ["versatile"], "ability": "STR", "range": 1}
	DataLoader.items["fixture:moon_glaive"] = {"id": "fixture:moon_glaive", "name": "Moon Glaive", "type": "weapon", "weapon_type": "martial", "mastery": "graze", "damage": "1d10", "damage_type": "slashing", "properties": ["heavy", "reach", "two_handed"], "ability": "STR", "range": 2}
	check.call(FighterRules.mastery(f, DataLoader.get_item("fixture:old_reliable")) == "sap", "A renamed longsword copy inherits its kind's mastery for a longsword-trained Fighter")
	check.call(FighterRules.mastery(f, DataLoader.get_item("fixture:moon_glaive")) == "" and "fixture:moon_glaive" in FighterRules.available_weapons(), "A new weapon ID with authored mastery is offered for training but inactive until trained")
	f.fighter_training["mastery_swaps"] = 1
	check.call(FighterRules.choose_mastery(f, "fixture:moon_glaive", 2) and FighterRules.mastery(f, DataLoader.get_item("fixture:moon_glaive")) == "graze", "Training the new weapon ID activates its authored mastery")
	f.fighter_training["tactical_master"] = "push"
	check.call(FighterRules.mastery(f, DataLoader.get_item("fixture:moon_glaive")) == "graze", "Tactical Master choice is ignored before the feature is gained")
	DataLoader.items.erase("fixture:old_reliable")
	DataLoader.items.erase("fixture:moon_glaive")
	check.call(FighterRules.weapon_definition_error({"id": "x", "type": "weapon", "mastery": "stab"}) != "" and FighterRules.weapon_definition_error({"id": "x", "type": "weapon", "properties": ["reach"], "range": 1}) != "" and FighterRules.weapon_definition_error(DataLoader.get_item("whip")) == "", "Weapon loading rejects unknown masteries and Reach without reach")
	var scores := AbilityScores.new()
	scores.from_dict({"STR": 10, "DEX": 16, "CON": 12, "INT": 10, "WIS": 14, "CHA": 10})
	var monk := Character.new()
	monk.initialize("Mastery Monk", "human", "monk", scores)
	var rogue := Character.new()
	rogue.initialize("Mastery Rogue", "human", "rogue", scores)
	check.call(monk.is_proficient_with_weapon(DataLoader.get_item("shortsword")) and monk.is_proficient_with_weapon(DataLoader.get_item("scimitar")) and not monk.is_proficient_with_weapon(DataLoader.get_item("longsword")), "Monk Martial proficiency covers Light Martial weapons only")
	check.call(rogue.is_proficient_with_weapon(DataLoader.get_item("rapier")) and rogue.is_proficient_with_weapon(DataLoader.get_item("whip")) and rogue.is_proficient_with_weapon(DataLoader.get_item("hand_crossbow")) and not rogue.is_proficient_with_weapon(DataLoader.get_item("longsword")) and not rogue.is_proficient_with_weapon(DataLoader.get_item("longbow")), "Rogue Martial proficiency covers Finesse or Light weapons only")
	var rogue_kinds := FighterRules.eligible_mastery_weapons(rogue)
	check.call(rogue.has_feature_effect("weapon_mastery") and "rapier" in rogue_kinds and "shortbow" in rogue_kinds and "longsword" not in rogue_kinds and not FighterRules.choose_mastery(rogue, "longsword"), "Mastery choices are limited to proficient weapon kinds")
	check.call(int(DataLoader.get_item("longbow").get("long_range_feet", 0)) == 600 and int(DataLoader.get_item("dagger").get("normal_range_feet", 0)) == 20 and CombatAction.weapon_range_hexes(DataLoader.get_item("javelin")) == 24 and CombatAction.weapon_range_hexes(DataLoader.get_item("longsword")) == 1, "Ranged and Thrown weapons carry SRD normal/long ranges; melee reach is unchanged")
	var staff := DataLoader.get_item("staff_of_striking")
	check.call(str(staff.get("versatile_damage", "")) == "1d8" and str(DataLoader.get_item("sword_of_vengeance").get("versatile_damage", "")) == "1d10", "Versatile magic weapons keep their two-handed die in data")

static func _fighter() -> Character:
	var scores := AbilityScores.new()
	scores.from_dict({"STR": 16, "DEX": 12, "CON": 14, "INT": 10, "WIS": 10, "CHA": 8})
	var c := Character.new()
	c.initialize("Fighter Checks", "human", "fighter", scores)
	return c

static func _seed_die(sides: int, wanted: int) -> void:
	for candidate in 10000:
		seed(candidate)
		if randi_range(1, sides) == wanted:
			seed(candidate)
			return

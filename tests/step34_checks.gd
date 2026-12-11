## Step 34 verification checks: CXM-33 (Thrown items, Net, Healer's Kit,
## Healing Potions + Antidote distinctness) and CXM-59 (Wizard spellbook
## copying GP + campaign clock, Savant, Ritual Adept, Memorize Spell, and
## Warlock Pact of the Tome / Book of Shadows).
class_name Step34Checks
extends RefCounted

const BASE_SCORES := {"STR": 14, "DEX": 16, "CON": 14, "INT": 16, "WIS": 12, "CHA": 16}


static func _scores(overrides: Dictionary = {}) -> AbilityScores:
	var d := BASE_SCORES.duplicate()
	for k in overrides:
		d[k] = overrides[k]
	var s := AbilityScores.new()
	s.from_dict(d)
	return s


static func _make_char(cname: String, class_id: String, score_overrides: Dictionary = {}) -> Character:
	var c := Character.new()
	var choices := ClassProgression.default_creation_choices(class_id, "human")
	c.initialize(cname, "human", class_id, _scores(score_overrides), "equipment", choices)
	return c


static func _add_copy(c: Character, item_id: String) -> String:
	c.inventory.add_item(item_id)
	c.inventory.copies.sync(c.inventory)
	return str(c.inventory.copies.backpack[c.inventory.copies.backpack.size() - 1])


static func run(_assert: Callable) -> void:
	_check_adr0018_and_item_data(_assert)
	_check_thrown_items_and_extra_attack(_assert)
	_check_net_binding_and_rescue(_assert)
	_check_healers_kit(_assert)
	_check_healing_potions_and_antidote(_assert)
	_check_magic_potion_effects(_assert)
	_check_resistance_and_strength_potions(_assert)
	_check_wizard_spellbook_cxm59(_assert)
	_check_warlock_book_of_shadows_cxm59(_assert)
	_check_class_training_ui_no_leaks(_assert)


static func _check_adr0018_and_item_data(_assert: Callable) -> void:
	_assert.call(DataLoader.get_load_errors().is_empty(), "Step34: DataLoader loads all items with zero errors: %s" % str(DataLoader.get_load_errors()))
	var src_text := FileAccess.get_file_as_string("res://src/items/consumable_attack_rules.gd")
	var forbidden := ["\"acid_vial\"", "\"holy_water\"", "\"alchemists_fire\"", "\"oil_flask\"", "\"net\"", "\"healers_kit\"", "\"potion_healing\"", "\"antidote\""]
	var leaked: Array[String] = []
	for token in forbidden:
		if src_text.contains(token):
			leaked.append(token)
	_assert.call(leaked.is_empty(), "Step34 ADR-0018: ConsumableAttackRules has zero item-ID branches (found=%s)" % str(leaked))
	for potion_id in ["potion_healing", "potion_greater_healing", "potion_superior_healing", "potion_supreme_healing"]:
		var p := DataLoader.get_item(potion_id)
		_assert.call(str(p.get("action_cost", "")) == "bonus_action" and ConsumableAttackRules.is_healing_potion(p), "Step34: %s is Bonus Action healing_potion" % potion_id)
	var antidote := DataLoader.get_item("antidote")
	_assert.call(str(antidote.get("action_cost", "")) == "action" and not ConsumableAttackRules.is_healing_potion(antidote), "Step34: Antidote stays distinct from Healing Potions")


static func _check_thrown_items_and_extra_attack(_assert: Callable) -> void:
	var fighter := _make_char("Thrower", "fighter", {"DEX": 16})
	var acid1 := _add_copy(fighter, "acid_vial")
	var acid2 := _add_copy(fighter, "acid_vial")
	var holy := _add_copy(fighter, "holy_water")
	var fire := _add_copy(fighter, "alchemists_fire")
	var oil := _add_copy(fighter, "oil_flask")

	var target := {"id": "goblin_1", "name": "Goblin", "creature_type": "humanoid", "size": "small", "current_hp": 30, "max_hp": 30, "is_alive": true, "ability_scores": {"DEX": 10}, "conditions": {}, "condition_sources": {}}
	var fiend := {"id": "imp_1", "name": "Imp", "creature_type": "fiend", "size": "tiny", "current_hp": 30, "max_hp": 30, "is_alive": true, "ability_scores": {"DEX": 10}, "conditions": {}, "condition_sources": {}}

	# Extra Attack: 2 units. Begin -> Cancel spends 0 copies and 0 units.
	var session := ConsumableAttackRules.create_attack_session(fighter, 2, 10)
	var begun := ConsumableAttackRules.begin_substitution(fighter, session, acid1)
	_assert.call(bool(begun.get("ok", false)), "Step34: begin_substitution succeeds for acid_vial")
	var pending: Dictionary = begun["pending"]
	ConsumableAttackRules.cancel_substitution(pending)
	var cancelled_res := ConsumableAttackRules.resolve_thrown_item(fighter, target, acid1, session, pending, {"forced_save_roll": 1, "forced_damage": 8})
	_assert.call(not bool(cancelled_res.get("success", true)) and str(cancelled_res.get("reason", "")) == "cancelled_or_stale" and int(session["remaining_units"]) == 2 and fighter.inventory.copies.records.has(acid1), "Step34: cancelled substitution spends zero copies and zero Attack units")

	# Stale turn serial refuses without spending copy or unit.
	var stale_begun := ConsumableAttackRules.begin_substitution(fighter, session, acid1)
	var stale_pending: Dictionary = stale_begun["pending"]
	session["turn_serial"] = 11
	var stale_res := ConsumableAttackRules.resolve_thrown_item(fighter, target, acid1, session, stale_pending, {"forced_save_roll": 1, "forced_damage": 8})
	_assert.call(not bool(stale_res.get("success", true)) and str(stale_res.get("reason", "")) == "stale_turn" and int(session["remaining_units"]) == 2 and fighter.inventory.copies.records.has(acid1), "Step34: stale substitution spends zero copies and zero Attack units")

	# Commit 1 of 2 Attack units with acid1: consumes exact copy acid1, keeps acid2 and 1 unit.
	var valid_begun := ConsumableAttackRules.begin_substitution(fighter, session, acid1)
	var acid_res := ConsumableAttackRules.resolve_thrown_item(fighter, target, acid1, session, valid_begun["pending"], {"forced_save_roll": 5, "forced_damage": 7})
	var expected_dc := 8 + fighter.proficiency_bonus + fighter.ability_scores.get_ability_modifier("DEX")
	_assert.call(bool(acid_res.get("success", false)) and int(acid_res.get("save_dc", 0)) == expected_dc and int(acid_res.get("damage", 0)) == 7 and int(session["remaining_units"]) == 1 and not fighter.inventory.copies.records.has(acid1) and fighter.inventory.copies.records.has(acid2), "Step34: Acid substitutes 1 of 2 Attack units, consumes exact copy, deals 7 acid on failed DEX DC %d" % expected_dc)

	# Holy Water: affects Fiend, leaves Humanoid unaffected.
	var hw_humanoid := _add_copy(fighter, "holy_water")
	var hw_skip := ConsumableAttackRules.resolve_thrown_item(fighter, target, hw_humanoid, {}, {}, {"forced_save_roll": 1, "forced_damage": 10})
	_assert.call(bool(hw_skip.get("success", false)) and bool(hw_skip.get("unaffected", false)) and int(hw_skip.get("damage", -1)) == 0 and not fighter.inventory.copies.records.has(hw_humanoid), "Step34: Holy Water deals 0 damage to non-Fiend/Undead while consuming flask")
	var hw_fiend := ConsumableAttackRules.resolve_thrown_item(fighter, fiend, holy, session, {}, {"forced_save_roll": 2, "forced_damage": 11})
	_assert.call(bool(hw_fiend.get("success", false)) and not bool(hw_fiend.get("unaffected", true)) and int(hw_fiend.get("damage", 0)) == 11 and int(session["remaining_units"]) == 0, "Step34: Holy Water deals radiant damage to Fiend and spends second Attack unit")

	# Alchemist's Fire: fire damage + burning condition.
	var fire_res := ConsumableAttackRules.resolve_thrown_item(fighter, target, fire, {}, {}, {"forced_save_roll": 2, "forced_damage": 3})
	_assert.call(bool(fire_res.get("success", false)) and int(fire_res.get("damage", 0)) == 3 and str(fire_res.get("condition_applied", "")) == "burning" and CombatAction.has_condition(target, "burning"), "Step34: Alchemist's Fire deals fire damage and applies burning")

	# Oil Flask: oiled condition + fire coating metadata.
	var oil_res := ConsumableAttackRules.resolve_thrown_item(fighter, target, oil, {}, {}, {"forced_save_roll": 2})
	_assert.call(bool(oil_res.get("success", false)) and str(oil_res.get("condition_applied", "")) == "oiled" and int(oil_res.get("fire_coating_damage", 0)) == 5 and CombatAction.has_condition(target, "oiled"), "Step34: Oil coats target with 5-damage fire coating")


static func _check_net_binding_and_rescue(_assert: Callable) -> void:
	seed(7)  # rescue/cut checks roll real d20s ("forced_d20" is not read); pin them so earlier checks can't shift the result
	var ranger := _make_char("Netter", "fighter", {"STR": 16, "DEX": 16})
	var rescuer := _make_char("Helper", "fighter", {"STR": 18, "DEX": 12})
	var net_id := _add_copy(ranger, "net")
	var session := ConsumableAttackRules.create_attack_session(ranger, 2, 20)

	var giant := {"id": "giant_1", "name": "Fire Giant", "size": "huge", "current_hp": 100, "max_hp": 100, "is_alive": true, "ability_scores": {"DEX": 10}, "conditions": {}, "condition_sources": {}}
	var huge_res := ConsumableAttackRules.resolve_net_throw(ranger, giant, net_id, session, {}, {"forced_save_roll": 1})
	_assert.call(not bool(huge_res.get("success", true)) and str(huge_res.get("reason", "")) == "target_too_large" and int(session["remaining_units"]) == 2 and ranger.inventory.copies.records.has(net_id), "Step34: Net refuses Huge target without losing copy or Attack unit")

	var ogre := {"id": "ogre_1", "name": "Ogre", "size": "large", "current_hp": 50, "max_hp": 50, "is_alive": true, "ability_scores": {"DEX": 8}, "conditions": {}, "condition_sources": {}}
	var net_res := ConsumableAttackRules.resolve_net_throw(ranger, ogre, net_id, session, {}, {"forced_save_roll": 3})
	var source_id := "binding:" + net_id
	_assert.call(bool(net_res.get("success", false)) and bool(net_res.get("restrained", false)) and int(net_res.get("damage", -1)) == 0 and int(ogre["current_hp"]) == 50 and int(session["remaining_units"]) == 1 and CombatAction.has_condition(ogre, "restrained") and TetherRules.live_equipment_bindings(ogre).has(source_id), "Step34: Net substitutes 1 Attack unit, deals 0 damage, and restrains Large target under exact source copy")

	# Rescue check frees target and returns exact Net copy.
	var rescue := ConsumableAttackRules.rescue_net(rescuer, ogre, source_id, "STR", {"forced_d20": 15})
	_assert.call(bool(rescue.get("success", false)) and not CombatAction.has_condition(ogre, "restrained") and str(rescue.get("copy", {}).get("instance_id", "")) == net_id, "Step34: Net rescue frees victim and returns exact Net copy")

	# Re-bind a second Net and verify slashing cut destroys exact binding while bludgeoning is immune.
	var net2_id := _add_copy(ranger, "net")
	var net2_res := ConsumableAttackRules.resolve_net_throw(ranger, ogre, net2_id, {}, {}, {"forced_save_roll": 2})
	var source2 := "binding:" + net2_id
	_assert.call(bool(net2_res.get("restrained", false)) and TetherRules.live_equipment_bindings(ogre).has(source2), "Step34: second Net binds target")
	rescuer.inventory.add_item("club")
	rescuer.inventory.equip(Inventory.Slot.WEAPON, "club")
	var blunt_cut := ConsumableAttackRules.cut_net(rescuer, ogre, source2)
	_assert.call(not bool(blunt_cut.get("success", true)) and TetherRules.live_equipment_bindings(ogre).has(source2), "Step34: Net is immune to bludgeoning cut attempts")
	rescuer.inventory.add_item("greatsword")
	rescuer.inventory.equip(Inventory.Slot.WEAPON, "greatsword")
	var cut_broken := false
	for _attempt in 12:
		var cut_res := ConsumableAttackRules.cut_net(rescuer, ogre, source2)
		if bool(cut_res.get("success", false)):
			cut_broken = true
			break
	_assert.call(cut_broken and not CombatAction.has_condition(ogre, "restrained") and not TetherRules.live_equipment_bindings(ogre).has(source2), "Step34: slashing weapon cuts exact Net tether and removes Restrained")


static func _check_healers_kit(_assert: Callable) -> void:
	var medic := _make_char("Medic", "cleric")
	var patient := _make_char("Patient", "fighter")
	var kit_id := _add_copy(medic, "healers_kit")
	medic.inventory.copies.sync(medic.inventory)
	_assert.call(int(medic.inventory.copies.records[kit_id].state.get("charges", 0)) == 10, "Step34: Healer's Kit initializes with 10 charges")

	# Refuses conscious target without spending charge.
	var conscious_res := ConsumableAttackRules.use_stabilize_kit(medic, patient, kit_id, {"distance_hexes": 1})
	_assert.call(not bool(conscious_res.get("success", true)) and str(conscious_res.get("reason", "")) == "target_conscious" and int(medic.inventory.copies.records[kit_id].state.charges) == 10, "Step34: Healer's Kit refuses conscious target and spends 0 charges")

	# Living Unconscious 0-HP target: stabilizes and spends 1 of 10 charges.
	patient.current_hp = 0
	patient.is_stable = false
	var stab_res := ConsumableAttackRules.use_stabilize_kit(medic, patient, kit_id, {"distance_hexes": 1})
	_assert.call(bool(stab_res.get("success", false)) and patient.is_stable and int(stab_res.get("charges_remaining", -1)) == 9 and int(medic.inventory.copies.records[kit_id].state.charges) == 9, "Step34: Healer's Kit stabilizes 0-HP Unconscious target and spends 1 of 10 charges")

	# Already-stable target refuses without spending charge.
	var stable_res := ConsumableAttackRules.use_stabilize_kit(medic, patient, kit_id, {"distance_hexes": 1})
	_assert.call(not bool(stable_res.get("success", true)) and str(stable_res.get("reason", "")) == "already_stable" and int(medic.inventory.copies.records[kit_id].state.charges) == 9, "Step34: Healer's Kit refuses already-stable target and spends 0 charges")

	# Dead target refuses without spending charge.
	CorpseRules.mark_dead(patient, "death_saves")
	var dead_res := ConsumableAttackRules.use_stabilize_kit(medic, patient, kit_id, {"distance_hexes": 1})
	_assert.call(not bool(dead_res.get("success", true)) and str(dead_res.get("reason", "")) == "target_dead" and int(medic.inventory.copies.records[kit_id].state.charges) == 9, "Step34: Healer's Kit refuses dead target and spends 0 charges")


static func _check_healing_potions_and_antidote(_assert: Callable) -> void:
	var drinker := _make_char("Drinker", "fighter")
	var ally := _make_char("Ally", "wizard")
	drinker.max_hp = 60
	drinker.current_hp = 10
	ally.max_hp = 40
	ally.current_hp = 5

	var p1 := _add_copy(drinker, "potion_healing")
	var p2 := _add_copy(drinker, "potion_greater_healing")
	var p3 := _add_copy(drinker, "potion_superior_healing")
	var p4 := _add_copy(drinker, "potion_supreme_healing")
	var anti := _add_copy(drinker, "antidote")

	var budget := CombatTurnBudget.new()
	budget.reset(drinker)
	var drink_res := ConsumableAttackRules.use_healing_potion(drinker, drinker, p1, budget, {"forced_heal": 6})
	_assert.call(bool(drink_res.get("success", false)) and str(drink_res.get("mode", "")) == "drink" and str(drink_res.get("action_cost", "")) == "bonus_action" and not budget.bonus_action_available and drinker.current_hp == 16 and not drinker.inventory.copies.records.has(p1), "Step34: Healing Potion drinks as Bonus Action, consumes exact copy, heals once")

	# Exhausted Bonus Action refuses without consuming p2.
	var no_ba := ConsumableAttackRules.use_healing_potion(drinker, ally, p2, budget, {"distance_hexes": 1, "forced_heal": 10})
	_assert.call(not bool(no_ba.get("success", true)) and str(no_ba.get("reason", "")) == "no_bonus_action" and drinker.inventory.copies.records.has(p2), "Step34: exhausted Bonus Action refuses potion without consuming copy")

	# Fresh turn: out-of-range administer (10 ft / 2 hexes) refuses without spending Bonus Action or copy.
	budget.reset(drinker)
	var far := ConsumableAttackRules.use_healing_potion(drinker, ally, p2, budget, {"distance_hexes": 2, "forced_heal": 10})
	_assert.call(not bool(far.get("success", true)) and str(far.get("reason", "")) == "out_of_range" and budget.bonus_action_available and drinker.inventory.copies.records.has(p2), "Step34: administering potion beyond 5 ft refuses without spending Bonus Action or copy")

	# Adjacent 5 ft administer succeeds.
	var admin := ConsumableAttackRules.use_healing_potion(drinker, ally, p2, budget, {"distance_hexes": 1, "forced_heal": 12})
	_assert.call(bool(admin.get("success", false)) and str(admin.get("mode", "")) == "administer" and ally.current_hp == 17 and not budget.bonus_action_available and not drinker.inventory.copies.records.has(p2), "Step34: Greater Healing Potion administers to adjacent 5 ft ally as Bonus Action")

	# Superior & Supreme grades also work as Bonus Action.
	budget.reset(drinker)
	var sup := ConsumableAttackRules.use_healing_potion(drinker, drinker, p3, budget, {"forced_heal": 20})
	budget.reset(drinker)
	var supreme := ConsumableAttackRules.use_healing_potion(drinker, drinker, p4, budget, {"forced_heal": 24})
	_assert.call(bool(sup.get("success", false)) and bool(supreme.get("success", false)) and drinker.current_hp == 60, "Step34: Superior and Supreme Healing Potions both resolve cleanly as Bonus Actions")

	# Antidote stays distinct and is refused by use_healing_potion.
	budget.reset(drinker)
	var anti_res := ConsumableAttackRules.use_healing_potion(drinker, drinker, anti, budget)
	_assert.call(not bool(anti_res.get("success", true)) and str(anti_res.get("reason", "")) == "not_healing_potion" and budget.bonus_action_available and drinker.inventory.copies.records.has(anti), "Step34: Antidote stays distinct from Healing Potions and is not consumed")


static func _check_magic_potion_effects(_assert: Callable) -> void:
	var failed_drinks: Array[String] = []
	for item_id in ["elixir_of_health", "potion_of_heroism", "potion_of_speed", "potion_of_water_breathing"]:
		var drinker := _make_char("Drinker", "fighter")
		var copy_id := _add_copy(drinker, item_id)
		var speed := drinker.get_speed()
		var ac := drinker.get_ac()
		if item_id == "elixir_of_health":
			drinker.add_condition("blinded", -1, "disease:sight_rot")
			drinker.add_condition("deafened", 5)
			drinker.add_condition("poisoned", 5)
			drinker.add_condition("prone", 5)
		elif item_id == "potion_of_water_breathing":
			BreathRules.sync(drinker, "water")
			_assert.call(not drinker.breath.is_empty(), "Step34: submerged fighter must hold their breath before drinking")

		var result := drinker.inventory.consume_instance(copy_id, drinker)
		if not result.get("success", false) or drinker.inventory.copies.records.has(copy_id):
			failed_drinks.append("%s (%s)" % [item_id, result.get("message", "")])

		match item_id:
			"elixir_of_health":
				_assert.call(not drinker.has_condition("blinded") and not drinker.condition_sources.has("blinded") and not drinker.has_condition("deafened") and not drinker.has_condition("poisoned") and drinker.has_condition("prone"), "Step34: Elixir cures Sight Rot, Deafened and Poisoned while leaving Prone alone")
			"potion_of_heroism":
				_assert.call(drinker.temp_hp == 10 and drinker.conditions.get("blessed") == 600 and drinker.concentrating_on.is_empty(), "Step34: Heroism gives 10 temporary HP and 600 turns of Bless without concentration")
				drinker.current_hp = 0
				drinker.is_alive = false
				var save := drinker.make_death_save()
				_assert.call(int(save.get("bless_bonus", 0)) in range(1, 5), "Step34: potion Bless adds a d4 to a death save")
			"potion_of_speed":
				var budget := CombatTurnBudget.new()
				budget.reset(drinker)
				_assert.call(drinker.conditions.get("hasted") == 10 and drinker.get_speed() == speed * 2 and drinker.get_ac() == ac + 2 and budget.hasted_actions == 1, "Step34: Speed doubles movement, adds 2 AC and grants a limited action")
				for turn in range(10):
					drinker.tick_conditions()
				_assert.call(drinker.get_speed() == speed and drinker.get_ac() == ac and not CombatAction.is_incapacitated(drinker), "Step34: Speed wears off after ten turns without lethargy")
			"potion_of_water_breathing":
				BreathRules.sync(drinker, "water")
				_assert.call(drinker.conditions.get("breathe_water") == 14400 and drinker.breath.is_empty(), "Step34: Water Breathing stops the underwater breath countdown for 14,400 turns")

	_assert.call(failed_drinks.is_empty(), "Step34: all converted potions accept their effects and consume the exact copy (failures=%s)" % str(failed_drinks))


static func _check_resistance_and_strength_potions(_assert: Callable) -> void:
	# Fire Resistance: halves fire only, survives a save round-trip, ends after its 600 turns.
	var drinker := _make_char("Resister", "fighter")
	var fire := _add_copy(drinker, "potion_of_fire_resistance")
	var drank := drinker.inventory.consume_instance(fire, drinker)
	_assert.call(drank.get("success", false) and not drinker.inventory.copies.records.has(fire), "Step34: Fire Resistance is drinkable and spends the exact copy")
	_assert.call(drinker.resist_damage(10, "fire") == 5 and drinker.resist_damage(10, "cold") == 10, "Step34: Fire Resistance halves fire damage only")
	var loaded := Character.new()
	loaded.from_dict(JSON.parse_string(JSON.stringify(drinker.to_dict())))
	_assert.call(loaded.resist_damage(10, "fire") == 5, "Step34: potion resistance survives save and load")
	for turn in range(600):
		drinker.tick_modifiers()
	_assert.call(drinker.resist_damage(10, "fire") == 10, "Step34: Fire Resistance ends after 600 turns")
	# Invulnerability: every damage type, one minute.
	var tank := _make_char("Tank", "fighter")
	tank.inventory.consume_instance(_add_copy(tank, "potion_of_invulnerability"), tank)
	_assert.call(tank.resist_damage(9, "slashing") == 4 and tank.resist_damage(9, "psychic") == 4 and tank.resist_damage(9, "force") == 4, "Step34: Invulnerability halves all damage types")
	for turn in range(10):
		tank.tick_modifiers()
	_assert.call(tank.resist_damage(9, "slashing") == 9, "Step34: Invulnerability ends after 10 turns")
	# Renamed copy: the effect is read from data, not from a potion ID.
	var renamed := _make_char("Renamed", "fighter")
	EventResolver.apply_effects(renamed, [{"type": "damage_resistance", "damage_type": "thunder", "duration": 3}])
	_assert.call(renamed.resist_damage(8, "thunder") == 4, "Step34: damage_resistance works from any data source")
	# Giant Strength: raises a lower score, never lowers a higher one, doesn't stack, ends.
	var weak := _make_char("Weak", "wizard", {"STR": 8})
	var weak_base := weak.ability_scores.get_score("STR")
	weak.inventory.consume_instance(_add_copy(weak, "potion_of_hill_giant_strength"), weak)
	_assert.call(weak.ability_scores.get_score("STR") == 21 and weak.ability_scores.get_ability_modifier("STR") == 5, "Step34: Hill Giant Strength makes Strength 21")
	weak.inventory.consume_instance(_add_copy(weak, "potion_of_frost_giant_strength"), weak)
	_assert.call(weak.ability_scores.get_score("STR") == 23, "Step34: two Giant Strength potions use the higher score instead of adding")
	var w_loaded := Character.new()
	w_loaded.from_dict(JSON.parse_string(JSON.stringify(weak.to_dict())))
	_assert.call(w_loaded.ability_scores.get_score("STR") == 23, "Step34: Giant Strength survives save and load")
	for turn in range(600):
		weak.tick_modifiers()
	_assert.call(weak_base < 21 and weak.ability_scores.get_score("STR") == weak_base, "Step34: Giant Strength ends after 600 turns")
	var strong := _make_char("Strong", "fighter", {"STR": 22})
	var strong_base := strong.ability_scores.get_score("STR")
	strong.inventory.consume_instance(_add_copy(strong, "potion_of_hill_giant_strength"), strong)
	_assert.call(strong_base > 21 and strong.ability_scores.get_score("STR") == strong_base, "Step34: Hill Giant Strength does nothing to a higher Strength")


static func _check_wizard_spellbook_cxm59(_assert: Callable) -> void:
	var prev_state := GameManager.current_state
	var prev_clock := GameManager.campaign_elapsed_seconds
	GameManager.current_state = GameManager.GameState.OVERWORLD

	var dest := _make_char("DestWiz", "wizard", {"INT": 16})
	var src := _make_char("SrcWiz", "wizard", {"INT": 16})
	# Ensure both have spellbooks and starter spells.
	if not dest.inventory.has_item("spellbook"):
		dest.inventory.add_item("spellbook")
	if not src.inventory.has_item("spellbook"):
		src.inventory.add_item("spellbook")
	if "magic_missile" not in dest.wizard_spellbook:
		dest.wizard_spellbook.append("magic_missile")
	if "detect_magic" not in src.wizard_spellbook:
		src.wizard_spellbook.append("detect_magic")
	dest.wizard_spellbook.erase("detect_magic")

	# Atomic preflight: insufficient GP spends 0 GP and 0 campaign clock seconds.
	dest.inventory.gold = 25
	var clock_before := GameManager.campaign_elapsed_seconds
	var poor := ClassProgression.copy_wizard_spell(dest, src, "detect_magic")
	_assert.call(not bool(poor.get("success", true)) and dest.inventory.gold == 25 and GameManager.campaign_elapsed_seconds == clock_before and "detect_magic" not in dest.wizard_spellbook, "Step34: copy_wizard_spell refuses insufficient GP without spending gold or campaign clock")

	# Atomic preflight: spell already in book spends 0 GP and 0 campaign clock seconds.
	if "magic_missile" not in src.wizard_spellbook:
		src.wizard_spellbook.append("magic_missile")
	dest.inventory.gold = 100
	var dup := ClassProgression.copy_wizard_spell(dest, src, "magic_missile")
	_assert.call(not bool(dup.get("success", true)) and dest.inventory.gold == 100 and GameManager.campaign_elapsed_seconds == clock_before, "Step34: copy_wizard_spell refuses duplicate spell without spending gold or campaign clock")

	# Successful copy: spends 50 gp AND advances campaign clock by 2 hours (7200s).
	var copied := ClassProgression.copy_wizard_spell(dest, src, "detect_magic")
	_assert.call(bool(copied.get("success", false)) and int(copied.get("cost", 0)) == 50 and int(copied.get("hours", 0)) == 2 and dest.inventory.gold == 50 and GameManager.campaign_elapsed_seconds == clock_before + 7200 and "detect_magic" in dest.wizard_spellbook, "Step34: copy_wizard_spell spends 50 gp AND 2 campaign clock hours (7200s) for level-1 spell")

	# Ritual Adept requires exact owned spellbook in inventory.
	_assert.call(ClassProgression.can_read_wizard_spellbook(dest), "Step34: Wizard with spellbook can read spellbook")
	dest.inventory.remove_item("spellbook")
	var no_book_ritual := ClassProgression.cast_ritual(dest, "detect_magic")
	_assert.call(not bool(no_book_ritual.get("success", true)) and not ClassProgression.can_read_wizard_spellbook(dest), "Step34: Ritual Adept refuses when spellbook is missing from inventory")
	dest.inventory.add_item("spellbook")

	# Level up dest to 5 and pick Evoker subclass -> Savant free school additions + Memorize Spell on Short Rest.
	for _lvl in 4:
		dest.level_up()
	var picked_evoker := ClassProgression.choose_subclass(dest, "evoker")
	_assert.call(picked_evoker, "Step34: Wizard picks Evoker subclass")
	var owed := ClassProgression.school_spellbook_pending(dest)
	var school_opts := ClassProgression.school_spellbook_options(dest)
	var gold_before_savant := dest.inventory.gold
	var clock_before_savant := GameManager.campaign_elapsed_seconds
	var pending_before_savant := dest.wizard_spellbook_pending
	_assert.call(int(owed.get("pending", 0)) >= 2 and school_opts.size() >= 2, "Step34: Evocation Savant owes free evocation spellbook additions")
	var savant_picks: Array[String] = [school_opts[0], school_opts[1]]
	var savant_ok := ClassProgression.choose_school_spellbook(dest, savant_picks)
	_assert.call(savant_ok and dest.inventory.gold == gold_before_savant and GameManager.campaign_elapsed_seconds == clock_before_savant and dest.wizard_spellbook_pending == pending_before_savant and savant_picks[0] in dest.wizard_spellbook, "Step34: Savant free school additions spend 0 GP, 0 hours, and 0 normal spellbook picks")

	# Memorize Spell on Short Rest swaps 1 prepared level-1+ spell from spellbook.
	# Ensure dest has prepared spells and an extra unprepared spell in spellbook.
	var spell_feature := dest.get_spellcasting_feature_id()
	var cantrips := dest.get_spell_option_ids(true)
	var leveled := dest.get_spell_option_ids(false)
	var cap_c := dest.get_spellcasting_capacity("cantrips")
	var cap_l := dest.get_spellcasting_capacity("prepared_spells")
	# Record enough spells in wizard_spellbook so we have at least cap_l + 1 leveled spells.
	for sp in DataLoader.get_castable_spell_list_options(dest.get_spell_list_ids()):
		var sid := str(sp.get("id", ""))
		var slvl := int(sp.get("level", 0))
		if slvl >= 1 and slvl <= dest.get_max_spell_slot_level() and sid not in dest.wizard_spellbook:
			dest.wizard_spellbook.append(sid)
		if dest.wizard_spellbook.size() >= cap_l + 2:
			break
	leveled = dest.get_spell_option_ids(false)
	var init_selection: Array[String] = []
	for i in mini(cap_c, cantrips.size()):
		init_selection.append(cantrips[i])
	for i in mini(cap_l, leveled.size()):
		init_selection.append(leveled[i])
	dest.feature_choices[spell_feature] = init_selection.duplicate()
	dest.refresh_spell_selection_from_choices()
	var old_prep := leveled[0]
	var new_prep := leveled[mini(cap_l, leveled.size() - 1)]
	dest.short_rest()
	_assert.call(dest.wizard_memorize_spell_pending, "Step34: Wizard Short Rest opens Memorize Spell window")
	var mem_res := ClassProgression.memorize_wizard_spell(dest, old_prep, new_prep)
	_assert.call(bool(mem_res.get("success", false)) and not dest.wizard_memorize_spell_pending and new_prep in dest.feature_choices[spell_feature] and old_prep not in dest.feature_choices[spell_feature], "Step34: Memorize Spell swaps 1 prepared spell from spellbook on Short Rest")

	GameManager.campaign_elapsed_seconds = prev_clock
	GameManager.current_state = prev_state


static func _check_warlock_book_of_shadows_cxm59(_assert: Callable) -> void:
	var prev_state := GameManager.current_state
	GameManager.current_state = GameManager.GameState.OVERWORLD

	var lock := _make_char("TomeLock", "warlock", {"CHA": 16})
	_assert.call(WarlockRules.choose_invocations(lock, ["pact_of_the_tome"]), "Step34: Warlock selects Pact of the Tome invocation")

	var cantrips := ClassProgression.book_of_shadows_eligible_cantrips()
	var rituals := ClassProgression.book_of_shadows_eligible_rituals()
	_assert.call(cantrips.size() >= 6 and rituals.size() >= 4, "Step34: catalog provides enough cantrips and level-1 rituals for Book of Shadows")

	# Invalid counts refuse cleanly without creating a book.
	var bad_c: Array[String] = [cantrips[0], cantrips[1]]
	var good_r: Array[String] = [rituals[0], rituals[1]]
	var bad_res := ClassProgression.conjure_book_of_shadows(lock, bad_c, good_r, "short_rest")
	_assert.call(not bool(bad_res.get("success", true)) and not ClassProgression.has_book_of_shadows(lock), "Step34: Book of Shadows refuses fewer than 3 cantrips")

	# Conjure on Short Rest: 3 cantrips + 2 level-1 rituals.
	var c_set1: Array[String] = [cantrips[0], cantrips[1], cantrips[2]]
	var r_set1: Array[String] = [rituals[0], rituals[1]]
	var conj1 := ClassProgression.conjure_book_of_shadows(lock, c_set1, r_set1, "short_rest")
	var id1 := str(conj1.get("instance_id", ""))
	var r_perm := ClassProgression.book_of_shadows_permission(lock, r_set1[0])
	_assert.call(bool(conj1.get("success", false)) and not id1.is_empty() and ClassProgression.has_book_of_shadows(lock) and ClassProgression.book_of_shadows_cantrips(lock) == c_set1 and ClassProgression.book_of_shadows_rituals(lock) == r_set1, "Step34: Short Rest conjures exact Book of Shadows with 3 cantrips and 2 level-1 rituals")
	_assert.call(bool(r_perm.get("ritual_only", false)) and not bool(r_perm.get("slot_payment_allowed", true)) and not ClassProgression.book_of_shadows_can_cast_with_slot(lock, r_set1[0]), "Step34: Book of Shadows level-1 rituals are ritual-only and do not grant slot-cast permission")

	# Replace on Long Rest: old exact copy vanishes, new exact copy takes over.
	var c_set2: Array[String] = [cantrips[3], cantrips[4], cantrips[5]]
	var r_set2: Array[String] = [rituals[2], rituals[3]]
	var conj2 := ClassProgression.conjure_book_of_shadows(lock, c_set2, r_set2, "long_rest")
	var id2 := str(conj2.get("instance_id", ""))
	_assert.call(bool(conj2.get("success", false)) and id2 != id1 and str(conj2.get("replaced_instance_id", "")) == id1 and not lock.inventory.copies.records.has(id1) and ClassProgression.book_of_shadows_cantrips(lock) == c_set2 and ClassProgression.book_of_shadows_rituals(lock) == r_set2, "Step34: Long Rest replaces prior Book of Shadows copy and updates chosen spells")

	# Loss of book (dropped/removed from inventory) immediately revokes access.
	lock.inventory.remove_exact(id2, "drop")
	_assert.call(not ClassProgression.has_book_of_shadows(lock) and ClassProgression.book_of_shadows_cantrips(lock).is_empty() and ClassProgression.book_of_shadows_rituals(lock).is_empty() and ClassProgression.book_of_shadows_permission(lock, r_set2[0]).is_empty(), "Step34: dropping Book of Shadows revokes cantrip and ritual access")

	# Re-conjure then explicitly end Book of Shadows.
	var conj3 := ClassProgression.conjure_book_of_shadows(lock, c_set1, r_set1, "short_rest")
	var ended := ClassProgression.end_book_of_shadows(lock)
	_assert.call(bool(conj3.get("success", false)) and bool(ended.get("ended", false)) and not ClassProgression.has_book_of_shadows(lock), "Step34: end_book_of_shadows destroys exact copy and revokes access")

	GameManager.current_state = prev_state


static func _check_class_training_ui_no_leaks(_assert: Callable) -> void:
	var prev_state := GameManager.current_state
	GameManager.current_state = GameManager.GameState.OVERWORLD
	var wiz := _make_char("UiWiz", "wizard")
	var lock := _make_char("UiLock", "warlock")
	WarlockRules.choose_invocations(lock, ["pact_of_the_tome"])
	var panel1 := ClassTraining.new()
	panel1.configure(wiz, func(): pass)
	_assert.call(panel1.get_child_count() > 0, "Step34: ClassTraining builds cleanly for Wizard")
	panel1.free()
	var panel2 := ClassTraining.new()
	panel2.configure(lock, func(): pass)
	_assert.call(panel2.get_child_count() > 0, "Step34: ClassTraining builds cleanly for Pact of the Tome Warlock")
	panel2.free()
	GameManager.current_state = prev_state

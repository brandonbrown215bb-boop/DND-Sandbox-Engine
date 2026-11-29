## Conversion batch 008 through the real combat host: menu Hideous Laughter,
## the post-hit smite offer every attack site calls, start-of-turn smite ticks
## and the vine escape, menu Mirror Image against a goblin's attacks, and
## Hellish Rebuke after a goblin hits the Warlock.
class_name ConversionBatch008Controls
extends RefCounted


static func _wait(h: Node, combat: Node) -> void:
	for _f in 90:
		if combat.pending_action_type.is_empty() and not combat.resolving_player_action and not combat._cast_in_progress: break
		await h.get_tree().process_frame


## Answer prompts like a player while `state.done` is false: confirm a
## ConfirmationDialog whose text contains `accept`, decline every other one.
static func _answer(h: Node, combat: Node, accept: String, state: Dictionary) -> Array[String]:
	var seen: Array[String] = []
	for _f in 600:
		if bool(state.get("done", false)): break
		for child in combat.hud.get_children():
			if child is ConfirmationDialog and child.visible and not child.is_queued_for_deletion():
				seen.append(str(child.dialog_text))
				if not accept.is_empty() and str(child.dialog_text).contains(accept): child.confirmed.emit()
				else: child.canceled.emit()
		await h.get_tree().process_frame
	return seen


static func _hit(weapon: Dictionary) -> Dictionary:
	# A captured hit as every attack site hands it to the post-hit hook. Divine
	# Smite's own prompt is marked as already answered so only after_hit spells ask.
	return {"hit": true, "crit": false, "damage": 4, "damage_components": [], "message": "Hit!", "divine_smite": {}, "weapon": weapon}


static func _offer(h: Node, combat: Node, actor: Character, target, weapon: Dictionary, accept: String) -> Dictionary:
	var result := _hit(weapon)
	var state := {"done": false}
	var run := func():
		await combat._offer_divine_smite(target, weapon, result, actor)
		state["done"] = true
	GameManager.test_mode = false
	run.call()
	await _answer(h, combat, accept, state)
	GameManager.test_mode = true
	return result


static func run(h: Node) -> void:
	h._enter_test("conversion_batch_008_flow")
	h._setup_world()
	var wizard: Character = h._class_seat(0, "Laughing Wizard", "wizard")
	while wizard.level < 5: wizard.level_up()
	wizard.known_spells.assign(["tashas_hideous_laughter", "mirror_image"])
	h._own_class_spells(wizard)
	wizard.spell_slots = {"1": 2, "2": 2}
	h._ready_spell_components(wizard)
	var paladin: Character = h._class_seat(1, "Smiting Paladin", "paladin")
	while paladin.level < 5: paladin.level_up()
	paladin.known_spells.assign(["searing_smite", "shining_smite"])
	h._own_class_spells(paladin)
	h._ready_spell_components(paladin)
	while PlayerManager.get_player_count() < 4: PlayerManager.add_player("Seat")
	var ranger: Character = h._class_seat(2, "Vine Ranger", "ranger")
	while ranger.level < 5: ranger.level_up()
	ranger.known_spells.assign(["ensnaring_strike"])
	h._own_class_spells(ranger)
	ranger.spell_slots = {"1": 1}
	var warlock: Character = h._class_seat(3, "Rebuking Warlock", "warlock")
	warlock.known_spells.assign(["hellish_rebuke"])
	h._own_class_spells(warlock)
	GameManager.current_state = GameManager.GameState.COMBAT
	GameManager.transition_context = {"terrain": "plains", "monster_ids": ["goblin", "goblin", "goblin", "goblin"]}
	var combat: Node = await h._spawn_scene("res://scenes/combat.tscn", 0.5)
	for entry in combat.player_entities:
		entry["hex_position"] = {wizard: Vector2i(-2, 0), paladin: Vector2i(0, 1), ranger: Vector2i(-3, 2), warlock: Vector2i(3, -2)}.get(entry.character, Vector2i(-5, 4))
	var goblins: Array = combat.monster_entities.slice(0, 4)
	var spots := [Vector2i(2, 0), Vector2i(1, 1), Vector2i(-2, 2), Vector2i(3, -1)]
	for i in goblins.size():
		goblins[i]["hex_position"] = spots[i]
		goblins[i]["max_hp"] = 60
		goblins[i]["current_hp"] = 60
	combat._update_grid_entities()
	GameManager.test_mode = true
	var sword := {"id": "longsword", "type": "weapon", "properties": ["versatile"]}
	var bow := {"id": "longbow", "type": "weapon", "properties": ["ammunition", "ranged", "heavy", "two_handed"]}

	# Hideous Laughter from the Wizard's menu.
	h._p_focus(combat, wizard)
	goblins[0]["saving_throw_bonuses"] = {"WIS": -100}
	await combat._on_hud_action("cast_spell", {"spell": h._menu_spell(combat, "tashas_hideous_laughter")})
	await combat._on_hex_clicked(goblins[0].hex_position)
	await _wait(h, combat)
	h._assert(CombatAction.has_condition(goblins[0], "prone") and CombatAction.is_incapacitated(goblins[0]) and int(wizard.spell_slots["1"]) == 1, "Menu Hideous Laughter leaves the goblin Prone and Incapacitated for one level-1 slot")
	goblins[0]["saving_throw_bonuses"] = {"WIS": 100}
	CombatAction.resolve_spell_damage_occurrence(goblins[0], 2, "bludgeoning", paladin)
	h._assert(not CombatAction.is_incapacitated(goblins[0]) and CombatAction.has_condition(goblins[0], "prone"), "Damage gives the laughing goblin another save; succeeding ends the laughter but it stays Prone")

	# Smites: the menu refuses them; the post-hit hook offers them.
	h._p_focus(combat, paladin)
	h._assert(combat.after_hit_spell_offers(paladin, goblins[1], bow, _hit(bow)).is_empty(), "A ranged hit doesn't offer the melee smites")
	paladin.spell_slots = {"1": 1}
	var hp := int(goblins[1].current_hp)
	var searing := await _offer(h, combat, paladin, goblins[1], sword, "Searing Smite")
	h._assert(str(searing.get("after_hit_spell", "")) == "searing_smite" and int(goblins[1].current_hp) < hp and CombatAction.has_condition(goblins[1], "ignited") and int(paladin.spell_slots["1"]) == 0 and not combat.turn_budget.can_spend("bonus_action"), "Searing Smite after a sword hit adds fire damage, ignites the goblin and spends a slot and the Bonus Action (%d -> %d)" % [hp, int(goblins[1].current_hp)])
	var again := await _offer(h, combat, paladin, goblins[1], sword, "Smite")
	h._assert(not again.has("after_hit_spell"), "No second smite once the Bonus Action is spent")
	goblins[1]["saving_throw_bonuses"] = {"CON": -100}
	hp = int(goblins[1].current_hp)
	var burn: Array = await combat._apply_turn_start_source_damage(goblins[1])
	h._assert(burn.size() == 1 and int(goblins[1].current_hp) < hp and not bool(burn[0].get("saved", true)) and CombatAction.has_condition(goblins[1], "ignited"), "At its turn start the ignited goblin burns and fails its CON save; the flames continue")
	goblins[1]["saving_throw_bonuses"] = {"CON": 100}
	burn = await combat._apply_turn_start_source_damage(goblins[1])
	h._assert(burn.size() == 1 and bool(burn[0].get("saved", false)) and not CombatAction.has_condition(goblins[1], "ignited"), "A successful CON save after the burn ends Searing Smite")

	h._p_focus(combat, paladin)
	paladin.spell_slots = {"2": 1}
	var declined := await _offer(h, combat, paladin, goblins[1], sword, "")
	h._assert(not declined.has("after_hit_spell") and int(paladin.spell_slots["2"]) == 1 and combat.turn_budget.can_spend("bonus_action") and not CombatAction.has_condition(goblins[1], "outlined"), "Declining the post-hit offer spends no slot or Bonus Action")
	var shining := await _offer(h, combat, paladin, goblins[1], sword, "Shining Smite")
	h._assert(str(shining.get("after_hit_spell", "")) == "shining_smite" and CombatAction.has_condition(goblins[1], "outlined") and str(paladin.concentrating_on.get("spell_id", "")) == "shining_smite", "Shining Smite outlines the goblin under the Paladin's Concentration")
	combat._end_concentration(paladin)
	h._assert(not CombatAction.has_condition(goblins[1], "outlined"), "Ending Concentration ends Shining Smite's light")

	# Ensnaring Strike after a bow hit: Restrained, piercing at turn start, Athletics escape.
	h._p_focus(combat, ranger)
	goblins[2]["saving_throw_bonuses"] = {"STR": -100}
	var ensnare := await _offer(h, combat, ranger, goblins[2], bow, "Ensnaring Strike")
	h._assert(str(ensnare.get("after_hit_spell", "")) == "ensnaring_strike" and CombatAction.has_condition(goblins[2], "restrained") and int(ranger.spell_slots["1"]) == 0, "Ensnaring Strike after a bow hit Restrains the goblin for one slot")
	hp = int(goblins[2].current_hp)
	var vines: Array = await combat._apply_turn_start_source_damage(goblins[2])
	h._assert(vines.size() == 1 and int(goblins[2].current_hp) < hp and str(vines[0].get("damage_type", "")) == "piercing", "The Restrained goblin takes piercing damage at its turn start")
	goblins[2]["ability_scores"] = {"STR": 30, "DEX": 14, "CON": 10, "INT": 10, "WIS": 8, "CHA": 8}
	goblins[2].get("skill_bonuses", {}).erase("Athletics")
	var escaped: bool = combat._try_monster_escape_restrained_zone(goblins[2])
	h._assert(escaped and not CombatAction.has_condition(goblins[2], "restrained") and ranger.concentrating_on.is_empty(), "The goblin's Athletics escape ends Ensnaring Strike and the Ranger's Concentration")

	# Mirror Image from the Wizard's menu, then a goblin's hit strikes a duplicate.
	CombatAction.advance_combat_turn(wizard)
	h._p_focus(combat, wizard)
	await combat._on_hud_action("cast_spell", {"spell": h._menu_spell(combat, "mirror_image")})
	if not combat.pending_action_type.is_empty(): await combat._on_hex_clicked(Vector2i(-2, 0))
	await _wait(h, combat)
	h._assert(wizard.has_condition("mirror_images") and int(wizard.spell_slots["2"]) == 1, "Menu Mirror Image surrounds the Wizard with duplicates for one level-2 slot")
	var attacker: Dictionary = goblins[3]
	attacker["hex_position"] = Vector2i(-1, 0)
	attacker["ability_scores"] = {"STR": 8, "DEX": 30, "CON": 10, "INT": 10, "WIS": 8, "CHA": 8}
	combat._update_grid_entities()
	var wizard_hp := wizard.current_hp
	var diverted := false
	for _try in 6:
		CombatAction.test_decoy_rolls = [6, 6, 6]
		await combat._execute_monster_attack(attacker, wizard.character_name, 0)
		if bool(combat.last_monster_weapon_attack_result.get("decoy", {}).get("diverted", false)): diverted = true; break
	CombatAction.test_decoy_rolls.clear()
	h._assert(diverted and wizard.current_hp == wizard_hp and not bool(combat.last_monster_weapon_attack_result.get("hit", true)), "The goblin's hit strikes a duplicate instead of the Wizard")

	# Hellish Rebuke: a goblin hits the Warlock, who answers the real prompt.
	attacker["hex_position"] = Vector2i(3, -1)
	attacker["saving_throw_bonuses"] = {"DEX": -100}
	combat._update_grid_entities()
	var rebuked := false
	var attacker_hp := int(attacker.current_hp)
	warlock.max_hp = 80 # survive a DEX 30 goblin's hit so the Reaction is still possible
	for _try in 6:
		warlock.current_hp = warlock.max_hp
		warlock.reaction_available = true
		var before := warlock.current_hp
		var state := {"done": false}
		var strike := func():
			await combat._execute_monster_attack(attacker, warlock.character_name, 0)
			state["done"] = true
		GameManager.test_mode = false
		strike.call()
		await _answer(h, combat, "Hellish Rebuke", state)
		GameManager.test_mode = true
		if warlock.current_hp < before:
			rebuked = int(attacker.current_hp) < attacker_hp and not warlock.reaction_available and SpellPermissionRules.payment_choices(warlock, "hellish_rebuke").is_empty()
			break
	h._assert(rebuked, "Hellish Rebuke answers the goblin's damage with fire, spending the Warlock's Reaction and pact slot")
	h._teardown_scene(combat)
	h._exit_test()

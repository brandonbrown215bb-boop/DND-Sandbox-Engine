## Conversion batch 007 through the real combat menus: Haste's extra action and
## lethargy, Slow on goblins, and a Slowed caster's Somatic failure.
class_name ConversionBatch007Controls
extends RefCounted


static func _wait(h: Node, combat: Node) -> void:
	for _f in 90:
		if combat.pending_action_type.is_empty() and not combat.resolving_player_action and not combat._cast_in_progress: break
		await h.get_tree().process_frame


static func run(h: Node) -> void:
	h._enter_test("conversion_batch_007_flow")
	h._setup_world()
	var wizard: Character = h._class_seat(0, "Time Wizard", "wizard")
	while wizard.level < 5: wizard.level_up()
	wizard.known_spells.assign(["haste", "slow"])
	h._own_class_spells(wizard)
	wizard.spell_slots = {"1": 4, "2": 3, "3": 3}
	h._ready_spell_components(wizard)
	var cleric: Character = h._class_seat(1, "Quick Cleric", "cleric")
	cleric.known_spells.assign(["bless"])
	h._own_class_spells(cleric)
	cleric.spell_slots = {"1": 3}
	h._ready_spell_components(cleric)
	GameManager.current_state = GameManager.GameState.COMBAT
	GameManager.transition_context = {"terrain": "plains", "monster_ids": ["goblin", "goblin"]}
	var combat: Node = await h._spawn_scene("res://scenes/combat.tscn", 0.5)
	for entry in combat.player_entities:
		entry["hex_position"] = {wizard: Vector2i(-2, 0), cleric: Vector2i(-1, 0)}.get(entry.character, Vector2i(-4, 3))
	var goblins: Array = [combat.monster_entities[0], combat.monster_entities[1]]
	goblins[0]["hex_position"] = Vector2i(2, 0)
	goblins[1]["hex_position"] = Vector2i(2, -1)
	for goblin in goblins: goblin["saving_throw_bonuses"] = {"WIS": -100}
	combat._update_grid_entities()
	GameManager.test_mode = true

	# Haste on the Cleric from the Wizard's menu.
	h._p_focus(combat, wizard)
	var cleric_ac := cleric.get_ac()
	await combat._on_hud_action("cast_spell", {"spell": h._menu_spell(combat, "haste")})
	await combat._on_hex_clicked(Vector2i(-1, 0))
	await _wait(h, combat)
	h._assert(cleric.has_condition("hasted") and cleric.get_ac() == cleric_ac + 2 and int(wizard.spell_slots["3"]) == 2, "Menu Haste on the Cleric gives +2 AC for one level-3 slot")

	# The Cleric's turn: Dash with the Haste action, keeping the normal Action.
	CombatAction.advance_combat_turn(cleric)
	h._p_focus(combat, cleric)
	combat._reset_turn_action_economy()
	var speed_before: float = combat.remaining_speed
	h._assert(combat.turn_budget.can_spend("hasted_action"), "The Hasted Cleric's turn has a Haste action")
	await combat._on_hud_action("ordinary_action", {"action": "dash", "cost": "hasted_action"})
	h._assert(combat.remaining_speed > speed_before and not combat.turn_budget.can_spend("hasted_action") and combat.turn_budget.can_spend("action"), "Dash with the Haste action adds movement and keeps the normal Action (%.0f -> %.0f)" % [speed_before, combat.remaining_speed])
	await combat._on_hud_action("ordinary_action", {"action": "dodge", "cost": "hasted_action"})
	h._assert(not cleric.has_condition("dodging"), "Dodge isn't allowed with the Haste action")

	# The Wizard drops Haste: lethargy.
	combat._end_concentration(wizard)
	h._assert(not cleric.has_condition("hasted") and CombatAction.is_incapacitated(cleric) and cleric.get_speed() == 0, "When Haste ends the Cleric is Incapacitated with Speed 0")
	cleric.tick_conditions()

	# Slow on both goblins from the Wizard's menu.
	CombatAction.advance_combat_turn(wizard)
	h._p_focus(combat, wizard)
	# Choosing creatures is a real prompt per creature, so answer it like a player.
	GameManager.test_mode = false
	combat._on_hud_action("cast_spell", {"spell": h._menu_spell(combat, "slow")})
	h._assert(await h._answer_class_popup(combat.hud, "Level 3"), "Slow asks which slot to spend")
	for _f in 10:
		if combat.pending_action_type == "spell": break
		await h.get_tree().process_frame
	combat._on_hex_clicked(Vector2i(2, 0))
	for _f in 240:
		for child in combat.hud.get_children():
			if child is ConfirmationDialog and child.visible and not child.is_queued_for_deletion():
				# Choose the goblins; leave the party out of the cube's targets.
				if str(child.dialog_text).contains("Include Goblin"): child.confirmed.emit()
				else: child.canceled.emit()
		if combat.pending_action_type.is_empty() and not combat._cast_in_progress: break
		await h.get_tree().process_frame
	GameManager.test_mode = true
	h._assert(goblins.all(func(g): return CombatAction.has_condition(g, "slowed")) and not cleric.has_condition("slowed") and not wizard.has_condition("slowed") and int(wizard.spell_slots["3"]) == 1, "Menu Slow slows only the chosen goblins in the cube for one level-3 slot")
	h._assert(goblins.all(func(g): return CombatAction.blocks_opportunity_attack(g) and SpellEffects.effective_ac(g, int(g.get("armor_class", 15))) == int(g.get("armor_class", 15)) - 2), "Slowed goblins lose 2 AC and their opportunity attacks")

	# A Slowed Cleric's Bless fails on the Somatic roll, still spending the slot and action.
	cleric.add_condition("slowed", -1)
	CombatAction.advance_combat_turn(cleric)
	h._p_focus(combat, cleric)
	combat._reset_turn_action_economy()
	await combat._on_hud_action("cast_spell", {"spell": h._menu_spell(combat, "bless")})
	combat.pending_spell_data["_test_somatic_failure_roll"] = 1
	await combat._on_hex_clicked(Vector2i(-1, 0))
	await combat._on_hex_clicked(Vector2i(-1, 0))
	await _wait(h, combat)
	h._assert(not cleric.has_condition("blessed") and int(cleric.spell_slots["1"]) == 2 and not combat.turn_budget.can_spend("action") and combat.hud.log_text.get_parsed_text().contains("too slow"), "A Slowed Cleric's Bless fails on the gesture roll, spending its slot and action")
	h._teardown_scene(combat)
	h._exit_test()

## Conversion batch 003 through the real combat menus: a Wizard casts Mind
## Spike and a Cleric casts Lesser Restoration, choosing which condition ends.
class_name ConversionBatch003Controls
extends RefCounted


static func run(h: Node) -> void:
	h._enter_test("conversion_batch_003_flow")
	h._setup_world()
	var wizard: Character = h._class_seat(0, "Spike Wizard", "wizard")
	while wizard.level < 3: wizard.level_up()
	wizard.known_spells.assign(["mind_spike"])
	h._own_class_spells(wizard)
	wizard.spell_slots = {"1": 4, "2": 2}
	var cleric: Character = h._class_seat(1, "Mending Cleric", "cleric")
	while cleric.level < 3: cleric.level_up()
	cleric.known_spells.assign(["lesser_restoration"])
	h._own_class_spells(cleric)
	cleric.spell_slots = {"1": 4, "2": 2}
	h._ready_spell_components(cleric) # Somatic needs a free hand; the starting kit fills both
	h._ready_spell_components(wizard)
	GameManager.current_state = GameManager.GameState.COMBAT
	GameManager.transition_context = {"terrain": "plains", "monster_ids": ["goblin"]}
	var combat: Node = await h._spawn_scene("res://scenes/combat.tscn", 0.5)
	for entry in combat.player_entities:
		if entry.character == wizard: entry["hex_position"] = Vector2i(0, 0)
		elif entry.character == cleric: entry["hex_position"] = Vector2i(0, 1)
		else: entry["hex_position"] = Vector2i(-3, 3)
	var goblin: Dictionary = combat.monster_entities[0]
	goblin["hex_position"] = Vector2i(3, 0)
	goblin["max_hp"] = 60
	goblin["current_hp"] = 60
	goblin["saving_throw_bonuses"] = {"WIS": -100}
	combat._update_grid_entities()

	# Mind Spike from the Wizard's real spell menu.
	h._p_focus(combat, wizard)
	GameManager.test_mode = true
	var spike: Dictionary = h._menu_spell(combat, "mind_spike")
	h._assert(not spike.is_empty(), "The Wizard's spell menu offers Mind Spike")
	await combat._on_hud_action("cast_spell", {"spell": spike})
	await combat._on_hex_clicked(Vector2i(3, 0))
	for _f in 60:
		if combat.pending_action_type.is_empty() and not combat.resolving_player_action and not combat._cast_in_progress: break
		await h.get_tree().process_frame
	h._assert(int(goblin.current_hp) < 60 and CombatAction.has_condition(goblin, "location_known") and int(wizard.spell_slots["2"]) == 1 and not combat.turn_budget.can_spend("action") and str(wizard.concentrating_on.get("spell_id", "")) == "mind_spike", "Menu Mind Spike deals Psychic damage, marks the goblin, spends one level-2 slot and the Action, and holds Concentration (hp=%d)" % int(goblin.current_hp))
	goblin["conditions"]["invisible"] = 10
	h._assert(CombatPerception.can_see_target(wizard, goblin, Vector2i(0, 0), Vector2i(3, 0), combat.hex_grid) and not CombatPerception.can_see_target(cleric, goblin, Vector2i(0, 1), Vector2i(3, 0), combat.hex_grid), "On the live board the Invisible goblin stays visible to the Mind Spike caster only")

	# Lesser Restoration from the Cleric's real spell menu, answering the real popups.
	wizard.add_condition("poisoned", 10)
	wizard.add_condition("blinded", 10)
	h._p_focus(combat, cleric)
	GameManager.test_mode = false
	var restore: Dictionary = h._menu_spell(combat, "lesser_restoration")
	h._assert(not restore.is_empty(), "The Cleric's spell menu offers Lesser Restoration")
	combat._on_hud_action("cast_spell", {"spell": restore})
	h._assert(await h._answer_class_popup(combat.hud, "Level 2"), "Lesser Restoration asks which slot to spend")
	for _f in 30:
		if combat.pending_action_type == "spell": break
		await h.get_tree().process_frame
	combat._on_hex_clicked(Vector2i(0, 0))
	var offered: Array = []
	for _f in 120:
		for child in combat.hud.get_children():
			if child is PopupMenu and child.visible and not child.is_queued_for_deletion():
				offered = range(child.item_count).map(func(i): return child.get_item_text(i))
		if not offered.is_empty(): break
		await h.get_tree().process_frame
	h._assert(offered == ["Blinded", "Poisoned"], "The condition menu offers only the listed conditions the target has (%s)" % str(offered))
	h._assert(await h._answer_class_popup(combat.hud, "Poisoned"), "The Cleric chooses Poisoned")
	for _f in 60:
		if combat.pending_action_type.is_empty() and not combat.resolving_player_action and not combat._cast_in_progress: break
		await h.get_tree().process_frame
	GameManager.test_mode = true
	h._assert(not wizard.has_condition("poisoned") and wizard.has_condition("blinded") and int(cleric.spell_slots["2"]) == 1 and not combat.turn_budget.can_spend("bonus_action") and combat.turn_budget.can_spend("action"), "Lesser Restoration ends only Poisoned for one level-2 slot and the Bonus Action, leaving the Action")

	# A target with none of the conditions is refused before any cost.
	wizard.remove_condition("blinded")
	h._p_focus(combat, cleric)
	var slots_before := int(cleric.spell_slots["2"])
	restore = h._menu_spell(combat, "lesser_restoration")
	await combat._on_hud_action("cast_spell", {"spell": restore})
	await combat._on_hex_clicked(Vector2i(0, 0))
	h._assert(int(cleric.spell_slots["2"]) == slots_before and combat.turn_budget.can_spend("bonus_action") and combat.hud.log_text.get_parsed_text().contains("has none of the conditions"), "Lesser Restoration on a creature with none of its conditions is refused before paying")
	combat._cancel_pending_action()
	h._teardown_scene(combat)
	h._exit_test()

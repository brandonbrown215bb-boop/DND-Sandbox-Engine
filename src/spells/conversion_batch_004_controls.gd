## Conversion batch 004 through the real combat menus: Dispel Magic ends an
## ally's Bless; Vampiric Touch hits, heals, and repeats on a later turn from
## the Features menu without a new slot.
class_name ConversionBatch004Controls
extends RefCounted


static func _wait(h: Node, combat: Node) -> void:
	for _f in 90:
		if combat.pending_action_type.is_empty() and not combat.resolving_player_action and not combat._cast_in_progress: break
		await h.get_tree().process_frame


static func run(h: Node) -> void:
	h._enter_test("conversion_batch_004_flow")
	h._setup_world()
	var wizard: Character = h._class_seat(0, "Shadow Wizard", "wizard")
	while wizard.level < 5: wizard.level_up()
	wizard.known_spells.assign(["dispel_magic", "vampiric_touch"])
	h._own_class_spells(wizard)
	wizard.spell_slots = {"1": 4, "2": 3, "3": 2}
	h._ready_spell_components(wizard)
	var cleric: Character = h._class_seat(1, "Blessing Cleric", "cleric")
	while cleric.level < 3: cleric.level_up()
	cleric.known_spells.assign(["bless"])
	h._own_class_spells(cleric)
	cleric.spell_slots = {"1": 4, "2": 2}
	h._ready_spell_components(cleric)
	GameManager.current_state = GameManager.GameState.COMBAT
	GameManager.transition_context = {"terrain": "plains", "monster_ids": ["goblin"]}
	var combat: Node = await h._spawn_scene("res://scenes/combat.tscn", 0.5)
	for entry in combat.player_entities:
		if entry.character == wizard: entry["hex_position"] = Vector2i(0, 0)
		elif entry.character == cleric: entry["hex_position"] = Vector2i(0, 1)
		else: entry["hex_position"] = Vector2i(-3, 3)
	var goblin: Dictionary = combat.monster_entities[0]
	goblin["hex_position"] = Vector2i(1, 0)
	goblin["max_hp"] = 200
	goblin["current_hp"] = 200
	goblin["armor_class"] = -100
	combat._update_grid_entities()
	GameManager.test_mode = true

	# The Cleric blesses the Wizard through the real menu.
	h._p_focus(combat, cleric)
	await combat._on_hud_action("cast_spell", {"spell": h._menu_spell(combat, "bless")})
	await combat._on_hex_clicked(Vector2i(0, 0))
	await combat._on_hex_clicked(Vector2i(0, 0))
	await _wait(h, combat)
	h._assert(wizard.has_condition("blessed"), "Setup: the Cleric's Bless reaches the Wizard")

	# Dispel Magic from the Wizard's menu ends it.
	h._p_focus(combat, wizard)
	var dispel: Dictionary = h._menu_spell(combat, "dispel_magic")
	h._assert(not dispel.is_empty(), "The Wizard's spell menu offers Dispel Magic")
	await combat._on_hud_action("cast_spell", {"spell": dispel})
	await combat._on_hex_clicked(Vector2i(0, 0))
	await _wait(h, combat)
	h._assert(not wizard.has_condition("blessed") and int(wizard.spell_slots["3"]) == 1 and not combat.turn_budget.can_spend("action") and combat.hud.log_text.get_parsed_text().contains("Bless ends"), "Menu Dispel Magic ends Bless on the Wizard for one level-3 slot and the Action")

	# Vampiric Touch from the menu.
	h._p_focus(combat, wizard)
	CombatAction.advance_combat_turn(wizard)
	wizard.current_hp = 5
	var touch: Dictionary = h._menu_spell(combat, "vampiric_touch")
	h._assert(not touch.is_empty(), "The Wizard's spell menu offers Vampiric Touch")
	await combat._on_hud_action("cast_spell", {"spell": touch})
	await combat._on_hex_clicked(Vector2i(1, 0))
	await _wait(h, combat)
	var dealt := 200 - int(goblin.current_hp)
	h._assert(dealt >= 3 and wizard.current_hp == 5 + dealt / 2 and int(wizard.spell_slots["3"]) == 0 and str(wizard.concentrating_on.get("spell_id", "")) == "vampiric_touch", "Menu Vampiric Touch hits for Necrotic damage, heals half of it, spends the last level-3 slot and holds Concentration (dealt=%d hp=%d)" % [dealt, wizard.current_hp])
	combat.hud._show_feature_selection()
	var early: bool = combat.hud.features_registered.any(func(f): return str(f.get("id", "")) == "spell_granted_action")
	h._assert(not early, "The repeat attack isn't offered on the casting turn")

	# Next turn: the Features menu repeats it for a Magic action.
	h._p_focus(combat, wizard)
	CombatAction.advance_combat_turn(wizard)
	combat.hud._show_feature_selection()
	var repeat_index := -1
	for index in combat.hud.features_registered.size():
		if str(combat.hud.features_registered[index].get("id", "")) == "spell_granted_action": repeat_index = index
	h._assert(repeat_index >= 0 and combat.hud.feature_list.get_item_text(repeat_index).begins_with("Vampiric Touch again"), "A later turn's Features menu offers Vampiric Touch again")
	var hp_before := int(goblin.current_hp)
	wizard.current_hp = 5
	if repeat_index >= 0:
		combat.hud._on_feature_selected(repeat_index)
		await h.get_tree().process_frame
		await combat._on_hex_clicked(Vector2i(1, 0))
		await _wait(h, combat)
	var repeat_dealt := hp_before - int(goblin.current_hp)
	h._assert(repeat_dealt >= 3 and wizard.current_hp == 5 + repeat_dealt / 2 and int(wizard.spell_slots["3"]) == 0 and not combat.turn_budget.can_spend("magic_action"), "Clicking the goblin repeats the attack and heal for the Magic action with no new slot (dealt=%d hp=%d)" % [repeat_dealt, wizard.current_hp])
	combat.hud._show_feature_selection()
	h._assert(not combat.hud.features_registered.any(func(f): return str(f.get("id", "")) == "spell_granted_action"), "The repeat is offered once per turn")
	h._teardown_scene(combat)
	h._exit_test()

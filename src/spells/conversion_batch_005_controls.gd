## Conversion batch 005 through the real combat menus: Call Lightning bolts,
## Flame Blade attacks, Dragon's Breath exhaled by the ally it was cast on,
## Expeditious Retreat's Dash, and Hex's curse.
class_name ConversionBatch005Controls
extends RefCounted


static func _wait(h: Node, combat: Node) -> void:
	for _f in 90:
		if combat.pending_action_type.is_empty() and not combat.resolving_player_action and not combat._cast_in_progress: break
		await h.get_tree().process_frame


static func _granted_index(combat: Node, label_prefix: String) -> int:
	combat.hud._show_feature_selection()
	for index in combat.hud.features_registered.size():
		if str(combat.hud.features_registered[index].get("id", "")) == "spell_granted_action" and combat.hud.feature_list.get_item_text(index).begins_with(label_prefix): return index
	return -1


static func _use_granted(h: Node, combat: Node, label_prefix: String, coord: Vector2i) -> bool:
	var index := _granted_index(combat, label_prefix)
	if index < 0 or combat.hud.feature_list.is_item_disabled(index): return false
	combat.hud._on_feature_selected(index)
	for _f in 10:
		if combat.pending_action_type == "spell": break
		await h.get_tree().process_frame
	await combat._on_hex_clicked(coord)
	await _wait(h, combat)
	return true


static func run(h: Node) -> void:
	h._enter_test("conversion_batch_005_flow")
	h._setup_world()
	var druid: Character = h._class_seat(0, "Storm Druid", "druid")
	while druid.level < 5: druid.level_up()
	druid.known_spells.assign(["call_lightning", "flame_blade"])
	h._own_class_spells(druid)
	druid.spell_slots = {"1": 4, "2": 3, "3": 2}
	h._ready_spell_components(druid)
	var wizard: Character = h._class_seat(1, "Drake Wizard", "wizard")
	while wizard.level < 3: wizard.level_up()
	wizard.known_spells.assign(["dragons_breath", "expeditious_retreat"])
	h._own_class_spells(wizard)
	wizard.spell_slots = {"1": 4, "2": 2}
	h._ready_spell_components(wizard)
	while PlayerManager.get_player_count() < 3: PlayerManager.add_player("Warlock")
	var warlock: Character = h._class_seat(2, "Hexing Warlock", "warlock")
	warlock.known_spells.assign(["hex"])
	h._own_class_spells(warlock)
	h._ready_spell_components(warlock)
	GameManager.current_state = GameManager.GameState.COMBAT
	GameManager.transition_context = {"terrain": "plains", "monster_ids": ["goblin", "goblin"]}
	var combat: Node = await h._spawn_scene("res://scenes/combat.tscn", 0.5)
	var spots := {druid: Vector2i(0, 0), wizard: Vector2i(-1, 1), warlock: Vector2i(-2, 0)}
	for entry in combat.player_entities:
		entry["hex_position"] = spots.get(entry.character, Vector2i(-4, 3))
	var near: Dictionary = combat.monster_entities[0]
	var far: Dictionary = combat.monster_entities[1]
	for mob in [near, far]:
		mob["max_hp"] = 300
		mob["current_hp"] = 300
		mob["armor_class"] = -100
		mob["saving_throw_bonuses"] = {"DEX": -100}
	near["hex_position"] = Vector2i(1, 0)
	far["hex_position"] = Vector2i(3, 0)
	combat._update_grid_entities()
	GameManager.test_mode = true

	# Call Lightning: the cast bolt, then a Magic-action bolt on a later turn.
	h._p_focus(combat, druid)
	await combat._on_hud_action("cast_spell", {"spell": h._menu_spell(combat, "call_lightning")})
	await combat._on_hex_clicked(Vector2i(3, 0))
	await _wait(h, combat)
	var first_bolt := 300 - int(far.current_hp)
	h._assert(first_bolt >= 3 and int(druid.spell_slots["3"]) == 1 and str(druid.concentrating_on.get("spell_id", "")) == "call_lightning", "Menu Call Lightning strikes the far goblin, spends one level-3 slot and holds Concentration (lost=%d)" % first_bolt)
	var same_turn := _granted_index(combat, "Call Lightning bolt")
	h._assert(same_turn >= 0 and combat.hud.feature_list.is_item_disabled(same_turn), "With the Magic action spent, the bolt is listed but unavailable")
	CombatAction.advance_combat_turn(druid)
	h._p_focus(combat, druid)
	var hp_before := int(far.current_hp)
	h._assert(await _use_granted(h, combat, "Call Lightning bolt", Vector2i(3, 0)), "A later turn's Features menu calls another bolt")
	h._assert(int(far.current_hp) < hp_before and int(druid.spell_slots["3"]) == 1 and not combat.turn_budget.can_spend("magic_action"), "The bolt deals damage for the Magic action with no new slot")

	# Flame Blade: cast for the Bonus Action, then attack with the Magic action the same turn.
	CombatAction.advance_combat_turn(druid)
	h._p_focus(combat, druid)
	await combat._on_hud_action("cast_spell", {"spell": h._menu_spell(combat, "flame_blade")})
	await combat._on_hex_clicked(Vector2i(0, 0))
	await _wait(h, combat)
	h._assert(str(druid.concentrating_on.get("spell_id", "")) == "flame_blade" and int(druid.spell_slots["2"]) == 2 and not combat.turn_budget.can_spend("bonus_action") and combat.turn_budget.can_spend("magic_action"), "Menu Flame Blade spends a level-2 slot and the Bonus Action, replacing Call Lightning's Concentration")
	hp_before = int(near.current_hp)
	FighterChecks._seed_die(20, 15) # a natural 15 hits the goblin; an unseeded miss made this flaky
	h._assert(await _use_granted(h, combat, "Flame Blade attack", Vector2i(1, 0)), "The same turn's Features menu offers the Flame Blade attack")
	h._assert(int(near.current_hp) < hp_before and int(druid.spell_slots["2"]) == 2 and not combat.turn_budget.can_spend("magic_action"), "The blade attack burns the adjacent goblin for the Magic action (lost=%d)" % (hp_before - int(near.current_hp)))

	# Dragon's Breath: the Wizard touches the Druid, who exhales on its turn.
	h._p_focus(combat, wizard)
	await combat._on_hud_action("cast_spell", {"spell": h._menu_spell(combat, "dragons_breath")})
	await combat._on_hex_clicked(Vector2i(0, 0))
	await _wait(h, combat)
	h._assert(druid.has_condition("breath_weapon") and int(wizard.spell_slots["2"]) == 1 and _granted_index(combat, "Exhale") < 0, "Dragon's Breath on the Druid spends the Wizard's slot; the Wizard gets no breath")
	CombatAction.advance_combat_turn(druid)
	h._p_focus(combat, druid)
	hp_before = int(near.current_hp)
	h._assert(await _use_granted(h, combat, "Exhale (Dragon's Breath)", Vector2i(1, 0)), "The Druid's Features menu offers the exhale")
	h._assert(int(near.current_hp) < hp_before and not combat.turn_budget.can_spend("magic_action") and combat.hud.log_text.get_parsed_text().contains("acid"), "The cone hits the goblin with the chosen Acid for the Druid's Magic action (lost=%d)" % (hp_before - int(near.current_hp)))

	# Expeditious Retreat: an immediate Dash, then Dash as a Bonus Action on later turns.
	CombatAction.advance_combat_turn(wizard)
	h._p_focus(combat, wizard)
	combat._reset_turn_action_economy()
	var speed_before: float = combat.remaining_speed
	await combat._on_hud_action("cast_spell", {"spell": h._menu_spell(combat, "expeditious_retreat")})
	await combat._on_hex_clicked(Vector2i(-1, 1))
	await _wait(h, combat)
	h._assert(wizard.has_condition("fleet_footed") and combat.remaining_speed > speed_before and int(wizard.spell_slots["1"]) == 3, "Menu Expeditious Retreat Dashes at once and spends a level-1 slot (speed %.0f -> %.0f)" % [speed_before, combat.remaining_speed])
	CombatAction.advance_combat_turn(wizard)
	h._p_focus(combat, wizard)
	combat._reset_turn_action_economy()
	speed_before = combat.remaining_speed
	await combat._on_hud_action("ordinary_action", {"action": "dash", "cost": "bonus_action"})
	h._assert(combat.remaining_speed > speed_before and not combat.turn_budget.can_spend("bonus_action") and combat.turn_budget.can_spend("action"), "A later turn's Dash costs only the Bonus Action")

	# Hex from the Warlock's menu (test mode picks the first ability).
	h._p_focus(combat, warlock)
	await combat._on_hud_action("cast_spell", {"spell": h._menu_spell(combat, "hex")})
	await combat._on_hex_clicked(Vector2i(3, 0))
	await _wait(h, combat)
	h._assert(CombatAction.has_condition(far, "hexed_str") and CombatAction.check_has_marker_disadvantage(far, "STR") and not combat.turn_budget.can_spend("bonus_action"), "Menu Hex curses the far goblin's Strength checks for the Bonus Action")
	h._teardown_scene(combat)
	h._exit_test()

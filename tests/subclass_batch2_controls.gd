## Subclass batch 2 through the real hosts: a Berserker Rages from the feature
## picker, accepts the real Reckless prompt and lands a Frenzy hit; a Draconic
## Sorcerer's menu offers its always-prepared spells; an Evoker records its
## free Evocation spells on the Class Training screen and a missed Fire Bolt
## from the spell menu still deals half damage.
class_name SubclassBatch2Controls
extends RefCounted


static func _wait(h: Node, combat: Node) -> void:
	for _f in 120:
		if combat.pending_action_type.is_empty() and not combat.resolving_player_action and not combat._cast_in_progress: break
		await h.get_tree().process_frame


static func _find_button(root: Node, prefix: String) -> Button:
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		if node is Button and str(node.text).begins_with(prefix): return node
		stack.append_array(node.get_children())
	return null


static func run(h: Node) -> void:
	h._enter_test("subclass_batch2_flow")
	h._setup_world()
	while PlayerManager.get_player_count() < 3: PlayerManager.add_player("Seat")
	var barb: Character = h._class_seat(0, "Frenzied Barbarian", "barbarian")
	barb.ability_scores.strength = 18
	while barb.level < 3: barb.level_up()
	var sorc: Character = h._class_seat(1, "Dragon Sorcerer", "sorcerer")
	while sorc.level < 3: sorc.level_up()
	var wiz: Character = h._class_seat(2, "Blasting Evoker", "wizard")
	while wiz.level < 3: wiz.level_up()
	h._assert(barb.subclass_id == "berserker" and sorc.subclass_id == "draconic_sorcery" and wiz.subclass_id.is_empty(), "Barbarian and Sorcerer get their only subclass at level 3; the Wizard still chooses")

	# The Evoker picks its subclass and free spells on the real Class Training screen.
	var panel := ClassTraining.new()
	h.add_child(panel)
	var refresh := func(): panel.configure(wiz, func(): pass)
	panel.configure(wiz, refresh)
	for child in panel.get_children():
		if child is HBoxContainer:
			for sub in child.get_children():
				if sub is OptionButton:
					for i in sub.item_count:
						if sub.get_item_text(i) == "Evoker": sub.select(i)
	var choose := _find_button(panel, "Choose subclass")
	h._assert(choose != null, "Class Training offers the subclass choice")
	if choose != null: choose.pressed.emit()
	await h.get_tree().process_frame
	panel.configure(wiz, refresh)
	var record := _find_button(panel, "Record free Evocation")
	var book_before := wiz.wizard_spellbook.size()
	h._assert(wiz.subclass_id == "evoker" and record != null and not record.disabled, "After choosing Evoker, Class Training offers the free Evocation spell picks")
	if record != null: record.pressed.emit()
	await h.get_tree().process_frame
	h._assert(wiz.wizard_spellbook.size() == book_before + 2 and int(ClassProgression.school_spellbook_pending(wiz).get("pending", -1)) == 0, "Pressing Record adds two free Evocation spells to the spellbook")
	panel.queue_free()
	h._ready_spell_components(wiz)
	h._ready_spell_components(sorc)

	GameManager.current_state = GameManager.GameState.COMBAT
	GameManager.transition_context = {"terrain": "plains", "monster_ids": ["goblin", "goblin"]}
	var combat: Node = await h._spawn_scene("res://scenes/combat.tscn", 0.5)
	for entry in combat.player_entities:
		entry["hex_position"] = {barb: Vector2i(0, 0), sorc: Vector2i(-3, 0), wiz: Vector2i(-3, 1)}.get(entry.character, Vector2i(-5, 4))
	var goblin: Dictionary = combat.monster_entities[0]
	goblin["hex_position"] = Vector2i(1, 0)
	goblin["current_hp"] = 500
	goblin["max_hp"] = 500
	goblin["armor_class"] = -100
	combat.monster_entities[1]["hex_position"] = Vector2i(6, -3)
	combat._update_grid_entities()

	# Draconic Spells show up in the real spell menu.
	h._p_focus(combat, sorc)
	h._assert(["command", "dragons_breath", "chromatic_orb"].all(func(id): return not h._menu_spell(combat, id).is_empty()), "The Draconic Sorcerer's spell menu offers its always-prepared Draconic Spells")
	h._assert(sorc.get_ac() == 10 + sorc.ability_scores.get_ability_modifier("DEX") + sorc.ability_scores.get_ability_modifier("CHA"), "The unarmored Draconic Sorcerer uses 10 + DEX + CHA for AC (%d)" % sorc.get_ac())

	# Berserker: Rage from the feature picker, then an attack with the real Reckless prompt.
	h._p_focus(combat, barb)
	combat.turn_budget.reset(barb, combat.player_entities)
	combat.hud._show_feature_selection()
	var index := -1
	for item in combat.hud.features_registered.size():
		if combat.hud.features_registered[item]["id"] == "barbarian_rage": index = item
	if index >= 0: combat.hud._on_feature_selected(index)
	h._assert(barb.has_condition("raging"), "Rage starts from the real feature picker")
	var log_start: int = combat.hud.log_text.text.length()
	var hp_before: int = int(goblin.current_hp)
	GameManager.test_mode = false
	combat._on_hud_action("attack", {})
	combat._on_hex_clicked(goblin.hex_position)
	await h.get_tree().process_frame
	h._assert(h._answer_fighter_popup(combat, true), "The attack offers the real Reckless choice")
	for _f in 60:
		if not combat.resolving_player_action: break
		await h.get_tree().process_frame
	GameManager.test_mode = true
	await _wait(h, combat)
	var attack_log: String = combat.hud.log_text.text.substr(log_start)
	h._assert(barb.has_condition("reckless_attack") and attack_log.contains("Frenzy") and int(goblin.current_hp) < hp_before, "A raging, reckless hit adds Frenzy damage (log: %s)" % attack_log.right(240))

	# Evoker: a Fire Bolt from the real menu misses and still deals half damage.
	h._p_focus(combat, wiz)
	goblin["armor_class"] = 200
	var hp_bolt: int = int(goblin.current_hp)
	FighterChecks._seed_die(20, 5)
	await combat._on_hud_action("cast_spell", {"spell": h._menu_spell(combat, "fire_bolt")})
	if not combat.pending_action_type.is_empty(): await combat._on_hex_clicked(goblin.hex_position)
	await _wait(h, combat)
	h._assert(int(goblin.current_hp) < hp_bolt, "Potent Cantrip: the Evoker's missed Fire Bolt still deals damage (%d -> %d)" % [hp_bolt, int(goblin.current_hp)])
	h._teardown_scene(combat)
	h._exit_test()

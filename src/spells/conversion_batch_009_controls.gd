## Conversion batch 009 through the real combat host: menu Enlarge/Reduce,
## Fear on goblins and a fleeing goblin's real AI turn, Blink's end-of-turn
## roll and return, Gaseous Form on an ally, and Feather Fall answering a fall
## off a ledge in a local-room fight.
class_name ConversionBatch009Controls
extends RefCounted


static func _wait(h: Node, combat: Node) -> void:
	for _f in 90:
		if combat.pending_action_type.is_empty() and not combat.resolving_player_action and not combat._cast_in_progress: break
		await h.get_tree().process_frame


static func _cast(h: Node, combat: Node, spell_id: String, hex: Vector2i) -> void:
	await combat._on_hud_action("cast_spell", {"spell": h._menu_spell(combat, spell_id)})
	if not combat.pending_action_type.is_empty(): await combat._on_hex_clicked(hex)
	await _wait(h, combat)


## Like ConversionBatch008Controls._answer, and also picks the first payment row.
static func _answer_with_payment(h: Node, combat: Node, accept: String, state: Dictionary) -> void:
	for _f in 900:
		if bool(state.get("done", false)): break
		for child in combat.hud.get_children():
			if child is ConfirmationDialog and child.visible and not child.is_queued_for_deletion():
				if str(child.dialog_text).contains(accept): child.confirmed.emit()
				else: child.canceled.emit()
			elif child is PopupMenu and child.visible and not child.is_queued_for_deletion() and child.item_count > 0:
				child.id_pressed.emit(child.get_item_id(0))
		await h.get_tree().process_frame


static func run(h: Node) -> void:
	h._enter_test("conversion_batch_009_flow")
	h._setup_world()
	var wizard: Character = h._class_seat(0, "Shifting Wizard", "wizard")
	while wizard.level < 5: wizard.level_up()
	wizard.known_spells.assign(["enlarge/reduce", "fear", "blink", "gaseous_form", "feather_fall"])
	h._own_class_spells(wizard)
	wizard.spell_slots = {"1": 2, "2": 2, "3": 3}
	h._ready_spell_components(wizard)
	var fighter: Character = h._class_seat(1, "Ledge Fighter", "fighter")
	while fighter.level < 3: fighter.level_up()
	GameManager.current_state = GameManager.GameState.COMBAT
	GameManager.transition_context = {"terrain": "plains", "monster_ids": ["goblin", "goblin"]}
	var combat: Node = await h._spawn_scene("res://scenes/combat.tscn", 0.5)
	for entry in combat.player_entities:
		entry["hex_position"] = {wizard: Vector2i(-2, 0), fighter: Vector2i(-2, 1)}.get(entry.character, Vector2i(-5, 4))
	var goblins: Array = [combat.monster_entities[0], combat.monster_entities[1]]
	goblins[0]["hex_position"] = Vector2i(1, 0)
	goblins[1]["hex_position"] = Vector2i(2, 0)
	for goblin in goblins:
		goblin["saving_throw_bonuses"] = {"WIS": -100, "CON": -100}
		goblin["held_items"] = ["scimitar"]
	combat._update_grid_entities()
	GameManager.test_mode = true

	# Enlarge on the willing Fighter: no save, Large, one level-2 slot.
	h._p_focus(combat, wizard)
	await _cast(h, combat, "enlarge/reduce", Vector2i(-2, 1))
	h._assert(fighter.has_condition("enlarge") and PhysicalFactsRules.get_size(fighter) == "large" and int(wizard.spell_slots["2"]) == 1 and CombatAction.save_has_advantage(fighter, "STR"), "Menu Enlarge/Reduce enlarges the willing Fighter to Large with STR Advantage for one level-2 slot")
	combat._end_concentration(wizard)
	h._assert(not fighter.has_condition("enlarge") and PhysicalFactsRules.get_size(fighter) == "medium", "Ending Concentration returns the Fighter to Medium")

	# Fear in a cone toward both goblins.
	CombatAction.advance_combat_turn(wizard)
	h._p_focus(combat, wizard)
	await _cast(h, combat, "fear", Vector2i(-1, 0))
	h._assert(goblins.all(func(g): return CombatAction.has_condition(g, "frightened") and CombatAction.has_marker(g, "flees_source")) and not fighter.has_condition("frightened") and int(wizard.spell_slots["3"]) == 2, "Menu Fear frightens both goblins in the cone for one level-3 slot")
	var record: Dictionary = {}
	for source in SpellEffects.records(goblins[0]):
		if str(SpellEffects.records(goblins[0])[source].get("spell_id", "")) == "fear": record = SpellEffects.records(goblins[0])[source]
	h._assert(SpellEncounterLifecycle.sees_record_caster(combat._spell_cast_context(), goblins[0], record), "A goblin that can still see the Wizard doesn't get its repeat save")
	# The first goblin's real AI turn: drop the scimitar and Dash away.
	var start: Vector2i = goblins[0].hex_position
	var start_distance := HexUtils.get_distance(start, Vector2i(-2, 0))
	var dropped_before: int = combat.dropped_combat_items.size()
	combat.active_combatant = {"is_player": false, "entity": goblins[0], "name": str(goblins[0].name)}
	combat.active_character = null
	await combat._run_monster_ai()
	h._p_focus(combat, wizard)
	h._assert(goblins[0].get("held_items", []).is_empty() and combat.dropped_combat_items.size() > dropped_before, "The frightened goblin drops its scimitar")
	h._assert(HexUtils.get_distance(goblins[0].hex_position, Vector2i(-2, 0)) > start_distance + 1 and not wizard.current_hp < wizard.max_hp, "On its turn the goblin Dashes away from the Wizard instead of attacking (%d -> %d hexes)" % [start_distance, HexUtils.get_distance(goblins[0].hex_position, Vector2i(-2, 0))])
	combat._end_concentration(wizard)

	# Blink: a 4-6 at turn end sends the Wizard to the Ethereal Plane until its next turn.
	CombatAction.advance_combat_turn(wizard)
	h._p_focus(combat, wizard)
	await _cast(h, combat, "blink", Vector2i(-2, 0))
	h._assert(wizard.has_condition("blinking") and int(wizard.spell_slots["3"]) == 1, "Menu Blink takes effect for one level-3 slot")
	combat.test_turn_end_rolls = [2]
	combat._apply_turn_end_rolls(wizard)
	h._assert(not wizard.has_condition("ethereal"), "A 2 keeps the Wizard on this plane")
	combat.test_turn_end_rolls = [5]
	combat._apply_turn_end_rolls(wizard)
	var wizard_hex: Vector2i = combat.player_entities[0].hex_position
	h._assert(wizard.has_condition("ethereal") and not CombatPerception.can_locate_target(goblins[1], wizard, goblins[1].hex_position, wizard_hex, combat.hex_grid), "A 5 sends the Wizard to the Ethereal Plane; the goblin can't see or locate it")
	goblins[1]["hex_position"] = wizard_hex
	combat._return_from_ethereal(wizard, combat.player_entities[0])
	h._assert(not wizard.has_condition("ethereal") and wizard.has_condition("blinking") and combat.player_entities[0].hex_position != wizard_hex and HexUtils.get_distance(combat.player_entities[0].hex_position, wizard_hex) <= 2, "At its next turn the Wizard returns to the nearest open space when a goblin took its own")
	goblins[1]["hex_position"] = Vector2i(2, 0)

	# Gaseous Form on the adjacent Fighter.
	CombatAction.advance_combat_turn(wizard)
	h._p_focus(combat, wizard)
	combat.player_entities[0]["hex_position"] = Vector2i(-2, 0)
	await _cast(h, combat, "gaseous_form", Vector2i(-2, 1))
	h._assert(fighter.has_condition("gaseous") and fighter.movement_speed_feet("walk") == 0 and fighter.movement_speed_feet("fly") == 10 and int(wizard.spell_slots["3"]) == 0, "Menu Gaseous Form turns the Fighter to mist with only a 10-foot Fly Speed")
	h._p_focus(combat, fighter)
	var hp: int = goblins[1].current_hp
	var swing := CombatAction.resolve_weapon_attack(fighter, goblins[1], fighter.get_attack_weapon() if fighter.has_method("get_attack_weapon") else {"id": "longsword", "type": "weapon", "damage": "1d8", "damage_type": "slashing", "properties": []}, true, false, {})
	h._assert(bool(swing.get("refused", false)) and int(goblins[1].current_hp) == hp, "The misty Fighter can't attack")
	combat._end_concentration(wizard)

	# Feather Fall: the Fighter falls off a 30-foot ledge in a local-room fight.
	GameManager.transition_context["local_room"] = {"id": "c009_cliff", "objects": [], "party_positions": {}, "cell_elevations": [{"position": [-3, 1], "feet": 30}]}
	wizard.reaction_available = true
	wizard.spell_slots = {"1": 1}
	fighter.current_hp = fighter.max_hp
	var state := {"done": false}
	var fall := func():
		await combat._apply_room_fall_damage(fighter, Vector2i(-3, 1), Vector2i(-2, 1), "walk")
		state["done"] = true
	GameManager.test_mode = false
	fall.call()
	await _answer_with_payment(h, combat, "Feather Fall", state)
	GameManager.test_mode = true
	h._assert(fighter.current_hp == fighter.max_hp and not wizard.reaction_available and int(wizard.spell_slots["1"]) == 0 and not fighter.has_condition("feather_falling"), "Feather Fall answers the Fighter's 30-foot fall: no damage, the Reaction and slot spent, and the spell ends on landing")
	await combat._apply_room_fall_damage(fighter, Vector2i(-3, 1), Vector2i(-2, 1), "walk")
	h._assert(fighter.current_hp < fighter.max_hp, "Without a Reaction left, the next fall hurts")
	GameManager.transition_context.erase("local_room")
	h._teardown_scene(combat)
	h._exit_test()

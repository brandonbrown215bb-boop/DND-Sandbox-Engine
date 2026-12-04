extends RefCounted

const Controls = preload("res://tests/step26_checks.gd")
const LEDGE := Vector2i(1, 0)
const BELOW := Vector2i(2, 0)

class FallHud extends CombatHUD:
	var accept_fall := false
	var fall_offers := 0

	func request_reaction(_owner: String, reaction_id: String, _detail: String, _prompt: String = "Use this reaction?", _ok: String = "", _title: String = "") -> bool:
		if reaction_id != "feather_fall": return false
		fall_offers += 1
		return accept_fall


static func run(host: Node, check: Callable) -> void:
	var previous := [GameManager.current_state, GameManager.transition_context, GameManager.test_mode]
	GameManager.test_mode = true
	var faller := Batch031Checks._character("Step 27 Monk", 100)
	faller.class_id = "monk"
	faller.level = 4
	faller.features.append({"id": "monk_slow_fall"})
	var wizard := ConversionBatch002Checks.actor("step27_wizard", "wizard", 5)
	wizard.known_spells.assign(["feather_fall", "misty_step", "blink", "fly", "levitate", "gaseous_form"])
	wizard.features.append({"id":"fixture:step27_spells", "effects":[{"type":"always_prepared_spells", "spells":["feather_fall", "misty_step", "blink"], "ability":"INT", "maximum_spell_level":3}]})
	wizard.max_hp = 100
	wizard.current_hp = 100
	wizard.spell_slots = {"1": 2, "2": 4, "3": 4}
	wizard.inventory.add_item("component_pouch")
	var battle: CombatState = preload("res://scenes/combat.tscn").instantiate()
	battle.set_script(Controls.MovementBattle)
	battle.get_node("CombatHUD").set_script(FallHud)
	host.add_child(battle)
	for x in range(8): Controls._tile(battle, Vector2i(x, 0))
	var enemy := Controls._enemy(battle, "Far witness", Vector2i(7, 0))
	enemy.reaction_available = false
	CombatPerception.configure_ambient_light(battle.hex_grid, "bright")
	var entry := {"character": faller, "name": faller.character_name, "hex_position": LEDGE, "altitude_feet": 30}
	var caster_entry := {"character": wizard, "name": wizard.character_name, "hex_position": Vector2i(3, 0)}
	battle.player_entities.assign([entry, caster_entry])
	var room := {"id": "step27", "cells": battle.hex_grid.tiles.keys().map(func(c): return [c.x,c.y]),
		"party_positions": {faller.character_id: [1,0], wizard.character_id: [3,0]},
		"walls": [], "objects": [], "ceiling_feet": 50,
		"cell_elevations": [{"position":[1,0], "feet":30}]}
	GameManager.transition_context = {"local_room": room}
	GameManager.current_state = GameManager.GameState.COMBAT
	LocalRoomCombat.bind_grid(battle.hex_grid)
	await _cliff(battle, faller, wizard, entry, check)
	await _airborne(battle, wizard, caster_entry, room, check)
	await _travel(battle, wizard, caster_entry, enemy, room, check)
	GameManager.current_state = GameManager.GameState.DUNGEON
	_room_passage(battle.hex_grid, wizard, faller, room, check)
	battle.queue_free()
	await host.get_tree().process_frame
	GameManager.current_state = previous[0]
	GameManager.transition_context = previous[1]
	GameManager.test_mode = previous[2]


static func _activate(battle: CombatState, actor: Character, index: int) -> void:
	battle.active_character = actor
	battle.current_player_idx = index
	battle.active_combatant = {"entity": actor, "is_player": true}
	battle._reset_turn_action_economy()
	battle.active_movement_mode = "walk"
	battle.remaining_speed = 6.0
	battle._highlight_reachable()


# Step 29 uses this actual 30-foot combat move for the Monk's Slow Fall choice.
static func _cliff(battle: CombatState, faller: Character, wizard: Character, entry: Dictionary, check: Callable) -> void:
	_activate(battle, faller, 0)
	var hud: FallHud = battle.hud
	var dice: Array[int] = []
	var observe := func(d):
		if d.sides == 6: dice.append(int(d.total))
	Dice.dice_rolled.connect(observe)
	var before := faller.current_hp
	await battle._on_hex_clicked(BELOW)
	Dice.dice_rolled.disconnect(observe)
	check.call(entry.hex_position == BELOW and entry.altitude_feet == 0 and faller.has_condition("prone") and dice.size() == 3 and before - faller.current_hp == dice.reduce(func(sum, n): return sum + n, 0), "Step 27 declined Reaction lands the Monk 30 feet down, takes the actual 3d6 and lands Prone")
	check.call(hud.fall_offers == 1 and wizard.reaction_available and wizard.spell_slots["1"] == 2, "Step 27 declining Feather Fall preserves slot and Reaction")
	faller.remove_condition("prone")
	entry.hex_position = LEDGE
	entry.altitude_feet = 30
	_activate(battle, faller, 0)
	hud.accept_fall = true
	before = faller.current_hp
	await battle._on_hex_clicked(BELOW)
	check.call(hud.fall_offers == 2 and entry.hex_position == BELOW and entry.altitude_feet == 0 and faller.current_hp == before and not faller.has_condition("prone"), "Step 27 accepted Feather Fall answers the same real move and lands unharmed")
	check.call(not wizard.reaction_available and wizard.spell_slots["1"] == 1 and not faller.has_condition("feather_falling"), "Step 27 Feather Fall pays once and ends on actual landing")
	hud.accept_fall = false


static func _airborne(battle: CombatState, wizard: Character, entry: Dictionary, room: Dictionary, check: Callable) -> void:
	_activate(battle, wizard, 1)
	GameManager.current_state = GameManager.GameState.DUNGEON
	var fly := LocalRoomRules.cast_movement_spell(room, "fly", wizard, [wizard])
	for step in 4: LocalRoomRules.change_flight_altitude(room, wizard, 5)
	entry.altitude_feet = LocalRoomRules.altitude_feet(room, wizard.character_id)
	GameManager.current_state = GameManager.GameState.COMBAT
	var before := wizard.current_hp
	SpellEffects.end_concentration(wizard, [wizard])
	await battle._reconcile_room_landings()
	check.call(fly.get("success", false) and entry.altitude_feet == 0 and room.party_altitude_modes[wizard.character_id] == "ground" and before - wizard.current_hp in range(2, 13) and wizard.has_condition("prone"), "Step 27 loss of Fly resolves an actual 20-foot combat landing and damage")
	wizard.remove_condition("prone")
	GameManager.current_state = GameManager.GameState.DUNGEON
	var levitate := LocalRoomRules.cast_movement_spell(room, "levitate", wizard, [wizard])
	entry.altitude_feet = LocalRoomRules.altitude_feet(room, wizard.character_id)
	GameManager.current_state = GameManager.GameState.COMBAT
	before = wizard.current_hp
	SpellEffects.end_concentration(wizard, [wizard])
	await battle._reconcile_room_landings()
	check.call(levitate.get("success", false) and entry.altitude_feet == 0 and wizard.current_hp == before and not wizard.has_condition("prone") and room.party_altitude_modes[wizard.character_id] == "ground", "Step 27 ending Levitate lands gently at the floor")


static func _travel(battle: CombatState, wizard: Character, entry: Dictionary, enemy: Dictionary, room: Dictionary, check: Callable) -> void:
	_activate(battle, wizard, 1)
	var origin: Vector2i = entry.hex_position
	var open := Vector2i(4, 0)
	var slots := int(wizard.spell_slots["2"])
	var misty := SpellPermissionRules.payment_choices(wizard, "misty_step")
	if misty.is_empty():
		check.call(false, "Step 27 Misty Step is available through combat spell controls")
		return
	await battle._on_hud_action("cast_spell", {"spell": misty[0]})
	await battle._on_hud_action("cancel", {})
	check.call(entry.hex_position == origin and wizard.spell_slots["2"] == slots and battle.turn_budget.bonus_action_available, "Step 27 Misty Step cancellation spends nothing")
	wizard.add_condition("blinded", 2)
	await battle._on_hud_action("cast_spell", {"spell": misty[0]})
	await battle._on_hex_clicked(open)
	check.call(entry.hex_position == origin and wizard.spell_slots["2"] == slots and battle.turn_budget.bonus_action_available, "Step 27 Misty Step refuses an unseen destination")
	wizard.remove_condition("blinded")
	await battle._on_hud_action("cancel", {})
	enemy.hex_position = open
	await battle._on_hud_action("cast_spell", {"spell": misty[0]})
	await battle._on_hex_clicked(open)
	check.call(entry.hex_position == origin and wizard.spell_slots["2"] == slots and battle.turn_budget.bonus_action_available, "Step 27 Misty Step refuses occupied placement before paying")
	enemy.hex_position = Vector2i(7, 0)
	battle._update_grid_entities()
	await battle._on_hud_action("cancel", {})
	await battle._on_hud_action("cast_spell", {"spell": misty[0]})
	await battle._on_hex_clicked(open)
	var arrived: bool = entry.hex_position == open and wizard.spell_slots["2"] == slots - 1 and not battle.turn_budget.bonus_action_available
	check.call(arrived, "Step 27 shared Misty Step settles one slot and Bonus Action at a visible legal arrival (%s, %s, %s, %s)" % [entry.hex_position, wizard.spell_slots, battle.turn_budget.bonus_action_available, battle.hud.log_text.text.split(String.chr(10)).slice(-5)])
	if not arrived: return
	_activate(battle, wizard, 1)
	var blink := SpellPermissionRules.payment_choices(wizard, "blink")
	if blink.is_empty():
		check.call(false, "Step 27 Blink is available through combat spell controls")
		return
	await battle._on_hud_action("cast_spell", {"spell": blink[0]})
	await battle._on_hex_clicked(open)
	battle.test_turn_end_rolls = [3, 4]
	battle._apply_turn_end_rolls(wizard)
	check.call(not wizard.has_condition("ethereal"), "Step 27 a Blink roll of 3 stays on the room plane")
	battle._apply_turn_end_rolls(wizard)
	check.call(wizard.has_condition("ethereal") and PhysicalFactsRules.get_plane(wizard, room) == "ethereal", "Step 27 Blink roll of 4 changes the actual actor plane")
	var mover := battle.player_entities[0]
	mover.hex_position = Vector2i(3, 0)
	_activate(battle, mover.character, 0)
	await battle._on_hex_clicked(open)
	room.walls.append([5,0])
	LocalRoomCombat.bind_grid(battle.hex_grid)
	if entry.has("phase_return"):
		SpellEffects.remove(wizard, str(entry.phase_return.source), "expired")
		await battle._return_expired_phases()
	check.call(mover.hex_position == open and entry.hex_position == Vector2i(3, 0) and not wizard.has_condition("ethereal"), "Step 27 a creature can fill the vacated square and Blink expiration returns to a different legal square")
	room.walls.clear()
	LocalRoomCombat.bind_grid(battle.hex_grid)
	GameManager.current_state = GameManager.GameState.DUNGEON
	var gas := LocalRoomSharedSpells.cast(room, wizard, "gaseous_form", wizard, [wizard, mover.character], battle.hex_grid)
	GameManager.current_state = GameManager.GameState.COMBAT
	_activate(battle, wizard, 1)
	await battle._on_hud_action("end_gaseous_form", {})
	check.call(gas.get("success", false) and not wizard.has_condition("gaseous") and not battle.turn_budget.action_available, "Step 27 ending Gaseous Form uses the combat Magic action")


static func _room_passage(grid: HexGrid, wizard: Character, ally: Character, room: Dictionary, check: Callable) -> void:
	room.party_positions[wizard.character_id] = [2,0]
	room.party_positions[ally.character_id] = [4,0]
	room.party_altitudes[wizard.character_id] = 0
	wizard.spell_slots["3"] = 4
	var gap := {"id":"grate", "name":"Grate", "kind":"barrier", "position":[3,0], "fixed":true, "hp":20, "narrow_gap":true}
	room.objects = [gap]
	var gas_result := LocalRoomSharedSpells.cast(room, wizard, "gaseous_form", wizard, [wizard, ally], grid)
	var blocked_end := LocalRoomRules.move(room, wizard, Vector2i(3, 0), grid, "fly", [wizard, ally])
	room["cell_terrains"] = [{"position":[4,0], "surface":"water"}]
	var liquid := LocalRoomRules.move(room, wizard, Vector2i(4, 0), grid, "fly", [wizard, ally])
	check.call(not liquid.get("success", false) and room.party_positions[wizard.character_id] == [2,0], "Step 27 gas cannot enter a liquid at surface height")
	room.erase("cell_terrains")
	var across := LocalRoomRules.move(room, wizard, Vector2i(4, 0), grid, "fly", [wizard, ally])
	var use := LocalRoomRules.interact(room, "grate", "inspect", wizard)
	check.call(gas_result.get("success", false) and not blocked_end.get("success", false) and across.get("success", false) and not use.get("success", false) and room.party_positions[wizard.character_id] == [4,0], "Step 27 room Gaseous Form crosses a narrow opening, can share a body space and cannot stop inside the barrier or use objects")
	var end_gas := LocalRoomRules.end_gaseous_form(wizard)
	LocalRoomRules.reconcile_flight_altitudes(room, [wizard, ally])
	check.call(end_gas.get("success", false) and room.party_positions[wizard.character_id] == [5,0], "Step 27 solid return avoids the occupied preferred space and blocked grate")
	wizard.known_spells.append("meld_into_stone")
	var stone := {"id":"pillar", "name":"Stone pillar", "kind":"barrier", "position":[6,0], "material":"stone", "volume_cubic_feet":40, "fixed":true, "hp":20}
	room.objects = [stone]
	var spell := DataLoader.get_spell("meld_into_stone")
	var entered := SolidRoomPassage.enter(room, wizard, stone, spell, grid)
	room.party_positions[ally.character_id] = [5,0]
	var checkpoint := SolidRoomPassage.saved_error(JSON.parse_string(JSON.stringify(room)))
	var exit := SolidRoomPassage.leave(room, wizard, [wizard, ally])
	check.call(entered.get("success", false) and checkpoint.is_empty() and not exit.get("success", false) and not ContainmentRules.relation(room, "character", wizard.character_id).is_empty(), "Step 27 a live stone host hides the caster and an occupied entry blocks voluntary exit")
	stone.volume_cubic_feet = 1
	var hp := wizard.current_hp
	var outcomes := SolidRoomPassage.reconcile(room, [wizard, ally])
	check.call(outcomes.size() == 1 and room.party_positions[wizard.character_id] == [4,0] and wizard.has_condition("prone") and hp - wizard.current_hp in range(6, 37) and SolidRoomPassage.reconcile(room, [wizard, ally]).is_empty(), "Step 27 insufficient remaining stone forces one 6d6 Force and Prone expulsion to the nearest legal space")

	wizard.remove_condition("prone")
	room.party_positions[wizard.character_id] = [5,0]
	room.party_positions[ally.character_id] = [4,0]
	stone.volume_cubic_feet = 40
	var renewed := SolidRoomPassage.enter(room, wizard, stone, spell, grid)
	var voluntary := SolidRoomPassage.leave(room, wizard, [wizard, ally])
	check.call(renewed.get("success", false) and voluntary.get("success", false) and room.party_positions[wizard.character_id] == [5,0], "Step 27 voluntary stone exit returns through its exact clear entry")
	var final_entry := SolidRoomPassage.enter(room, wizard, stone, spell, grid)
	hp = wizard.current_hp
	CombatObjectRules.apply_damage(stone, 100, "force")
	outcomes = SolidRoomPassage.reconcile(room, [wizard, ally])
	check.call(final_entry.get("success", false) and outcomes.size() == 1 and hp - wizard.current_hp == 50 and wizard.has_condition("prone"), "Step 27 actual stone destruction expels for 50 Force")

## S-197 / CXM-09 production flow & fresh-process reload: combat light/extinguish/rekindle,
## room wait/refuel/use-portion/pour/cistern-fill controls, and malformed save preflight.
class_name QuantityFlow
extends RefCounted

const SLOT := "cxm09_quantity"
const PLAYER_SLOT := "cxm09_quantity_players"
const RECEIPT_PATH := "user://cxm09_quantity_receipt.json"


static func _save_pair(h: Node) -> Dictionary:
	h._assert(SaveManager.save_game(SLOT), "CXM-09 full-party checkpoint saved")
	var dto := SaveManager._read_save(SLOT)
	if dto.is_empty():
		return {}
	var players := dto.duplicate(true)
	players.erase("party")
	h._assert(SaveManager._validate_save_data(players).is_empty(), "CXM-09 player-only checkpoint passes preflight")
	var file := FileAccess.open(SaveManager.SAVE_DIR + PLAYER_SLOT + ".sav", FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(players))
		file.close()
	h._assert(file != null, "CXM-09 player-only checkpoint written")
	return {"party": dto, "players": players}


static func run(h: Node) -> void:
	h._enter_test("quantity_flow")
	h._setup_world()
	QuantityChecks.load_fixtures()
	var c: Character = h._fresh_char("Quartermaster", "human", "cleric", {"STR": 14, "DEX": 12, "CON": 14, "INT": 10, "WIS": 16, "CHA": 10})
	c.character_id = "cxm09_quartermaster"
	c.inventory = Inventory.new()
	c.inventory.owner_character_ref = weakref(c)
	c.known_spells = ["purify_food_and_drink"]
	c.spell_slots = {"1": 2}
	var lantern := Batch041Checks.add_copy(c, "fixture:fuel_lantern")
	var flask_1 := Batch041Checks.add_copy(c, "fixture:oil_flask_lot")
	var flask_2 := Batch041Checks.add_copy(c, "fixture:oil_flask_lot")
	var oil_jug := Batch041Checks.add_copy(c, "fixture:oil_jug")
	var kit_1 := Batch041Checks.add_copy(c, "fixture:field_kit")
	var kit_2 := Batch041Checks.add_copy(c, "fixture:field_kit")
	var skin := Batch041Checks.add_copy(c, "fixture:waterskin_full")
	var cask := Batch041Checks.add_copy(c, "fixture:water_cask")
	var loaf := Batch041Checks.add_copy(c, "fixture:created_loaf")
	var plain_rope := Batch041Checks.add_copy(c, "rope")

	PlayerManager.set_player_character(0, c)
	PartyManager.reset()
	PartyManager.register_player_character(0, c)

	await _combat_fuel_controls(h, c, lantern, flask_1, flask_2)
	await _room_quantity_controls(h, c, lantern, flask_2, oil_jug, kit_1, kit_2, skin, cask, loaf)

	var expected := {
		"cid": c.character_id,
		"lantern": lantern,
		"lantern_rem": LightSourceRules.remaining_seconds(c.inventory.get_instance(lantern)),
		"lantern_lit": LightSourceRules.is_lit(c.inventory.get_instance(lantern)),
		"flask_2": flask_2,
		"oil_jug": oil_jug,
		"oil_jug_pints": QuantityRules.amount(c.inventory.get_instance(oil_jug)),
		"kit_1": kit_1,
		"kit_1_uses": QuantityRules.amount(c.inventory.get_instance(kit_1)),
		"kit_2": kit_2,
		"kit_2_uses": QuantityRules.amount(c.inventory.get_instance(kit_2)),
		"skin": skin,
		"skin_pints": QuantityRules.amount(c.inventory.get_instance(skin)),
		"cask": cask,
		"cask_gallons": QuantityRules.amount(c.inventory.get_instance(cask))
	}
	var receipt := FileAccess.open(RECEIPT_PATH, FileAccess.WRITE)
	if receipt != null:
		receipt.store_string(JSON.stringify(expected))
		receipt.close()
	h._assert(receipt != null, "CXM-09 reload receipt written")

	GameManager.active_dungeon_state.clear()
	GameManager.current_state = GameManager.GameState.OVERWORLD
	GameManager.game_in_progress = true
	var saved := _save_pair(h)
	if not saved.is_empty():
		_check_malformed_preflight(h, saved, c, lantern, kit_1, loaf, plain_rope)
	h._exit_test()


static func _combat_fuel_controls(h: Node, c: Character, lantern: String, flask_1: String, flask_2: String) -> void:
	GameManager.current_state = GameManager.GameState.COMBAT
	GameManager.transition_context = {"terrain": "dungeon", "ambient_light": "dark", "monster_ids": ["goblin"]}
	var combat: CombatState = await h._spawn_scene("res://scenes/combat.tscn", 0.5)
	h._p_focus(combat, c)
	combat._reset_turn_action_economy()
	combat.player_entities[0]["hex_position"] = Vector2i.ZERO
	combat._update_grid_entities()
	combat.hud.update_hud(c, combat.tracker)
	var light_idx := Batch052Controls._index(combat, "Light Measured Lantern [" + lantern + "]")
	h._assert(light_idx >= 0, "CXM-09 combat Features offers lighting the carried fuel lantern")
	if light_idx >= 0:
		combat.hud._on_feature_selected(light_idx)
		for _f in 5:
			await h.get_tree().process_frame
	var lit_in_combat := LightSourceRules.is_lit(c.inventory.get_instance(lantern))
	var grid_has_light := combat.hex_grid.entities.any(func(e: Dictionary): return str(e.get("light_instance_id", "")) == lantern)
	h._assert(lit_in_combat and grid_has_light and c.inventory.get_instance(flask_1).is_empty() and not c.inventory.get_instance(flask_2).is_empty(), "CXM-09 combat lighting spends one oil flask and places the physical light marker")

	combat._tick_portable_light_sources()
	var after_lit_tick := LightSourceRules.remaining_seconds(c.inventory.get_instance(lantern))
	combat._reset_turn_action_economy()
	combat.hud.update_hud(c, combat.tracker)
	var ext_idx := Batch052Controls._index(combat, "Extinguish Measured Lantern [" + lantern + "]")
	h._assert(ext_idx >= 0, "CXM-09 combat Features offers extinguishing the lit lantern")
	if ext_idx >= 0:
		combat.hud._on_feature_selected(ext_idx)
		for _f in 5:
			await h.get_tree().process_frame
	combat._tick_portable_light_sources()
	var after_unlit_tick := LightSourceRules.remaining_seconds(c.inventory.get_instance(lantern))
	var marker_gone := combat.hex_grid.entities.all(func(e: Dictionary): return str(e.get("light_instance_id", "")) != lantern)
	h._assert(after_lit_tick == 21594 and after_unlit_tick == 21594 and marker_gone and not LightSourceRules.is_lit(c.inventory.get_instance(lantern)), "CXM-09 extinguishing in combat removes the light marker and stops round fuel ticks")

	combat._reset_turn_action_economy()
	combat.hud.update_hud(c, combat.tracker)
	var rekindle_idx := Batch052Controls._index(combat, "Light Measured Lantern [" + lantern + "]")
	if rekindle_idx >= 0:
		combat.hud._on_feature_selected(rekindle_idx)
		for _f in 5:
			await h.get_tree().process_frame
	h._assert(LightSourceRules.is_lit(c.inventory.get_instance(lantern)) and LightSourceRules.remaining_seconds(c.inventory.get_instance(lantern)) == 21594 and not c.inventory.get_instance(flask_2).is_empty(), "CXM-09 rekindling in combat uses the remaining fuel without consuming the second flask")
	h._teardown_scene(combat)
	await h.get_tree().process_frame


static func _room_quantity_controls(h: Node, c: Character, lantern: String, flask_2: String, oil_jug: String, kit_1: String, kit_2: String, skin: String, cask: String, loaf: String) -> void:
	GameManager._reset_campaign_ledgers()
	GameManager.active_dungeon_state.clear()
	GameManager.game_in_progress = true
	GameManager.current_state = GameManager.GameState.DUNGEON
	GameManager.transition_context = {"dungeon_id": "ruins_of_ashvale"}
	var dungeon: DungeonState = await h._spawn_scene("res://scenes/dungeon.tscn", 0.2)
	var room: Room = null
	for candidate in dungeon.rooms.values():
		if candidate.id == 1:
			room = candidate
	dungeon.hex_grid.hex_clicked.emit(room.coord)
	await h.get_tree().process_frame
	var view: LocalRoomView = dungeon.local_view

	# Burn down so lantern has 16,200s (missing 5,400s = 0.25 pints of oil), extinguish, Wait 8 hours, Refuel from oil_jug, rekindle.
	var rem_entry := LightSourceRules.remaining_seconds(c.inventory.get_instance(lantern))
	if rem_entry > 16200:
		LightSourceRules.advance_inventory(c.inventory, rem_entry - 16200)
	Batch068Controls._select(view, lantern)
	TetherGroupFlow.press(view, "Extinguish light")
	var rem_paused := LightSourceRules.remaining_seconds(c.inventory.get_instance(lantern))
	TetherGroupFlow.press(view, "Wait 8 hours")
	var rem_after_wait := LightSourceRules.remaining_seconds(c.inventory.get_instance(lantern))
	var refuel_menu := Batch068Controls._press(h, view, lantern, "Refuel")
	var jug_label := ""
	if refuel_menu != null:
		for i in refuel_menu.item_count:
			if refuel_menu.get_item_text(i).contains("Measured Oil Jug"):
				jug_label = refuel_menu.get_item_text(i)
	await Batch052Controls._press(h, refuel_menu, jug_label)
	Batch068Controls._select(view, lantern)
	TetherGroupFlow.press(view, "Use")
	h._assert(
		rem_paused == 16200
		and rem_after_wait == 16200
		and not c.inventory.get_instance(flask_2).is_empty()
		and is_equal_approx(QuantityRules.amount(c.inventory.get_instance(oil_jug)), 1.75)
		and LightSourceRules.is_lit(c.inventory.get_instance(lantern))
		and LightSourceRules.remaining_seconds(c.inventory.get_instance(lantern)) == 21594,
		"CXM-09 room Extinguish + Wait 8 hours spends zero fuel, Refuel draws 0.25 pints from the oil jug, and Use rekindles"
	)

	# Use portion on 10-use kit_1 (kit_2 stays at 10).
	var kit_menu := Batch068Controls._press(h, view, kit_1, "Use portion")
	await Batch052Controls._press(h, kit_menu, "Use 1 uses")
	h._assert(
		is_equal_approx(QuantityRules.amount(c.inventory.get_instance(kit_1)), 9.0)
		and is_equal_approx(QuantityRules.amount(c.inventory.get_instance(kit_2)), 10.0),
		"CXM-09 room Use portion spends 1 use on only the selected kit copy"
	)

	# Pour 2 pints (0.25 gal) from Waterskin into empty Water Cask.
	var pour_menu := Batch068Controls._press(h, view, skin, "Pour")
	var pour_two_label := ""
	if pour_menu != null:
		for i in pour_menu.item_count:
			var txt := pour_menu.get_item_text(i)
			if txt.begins_with("Pour 2 pints ->") and txt.contains("Measured Water Cask"):
				pour_two_label = txt
	await Batch052Controls._press(h, pour_menu, pour_two_label)
	h._assert(
		is_equal_approx(QuantityRules.amount(c.inventory.get_instance(skin)), 2.0)
		and is_equal_approx(QuantityRules.amount(c.inventory.get_instance(cask)), 0.25),
		"CXM-09 room Pour transfers 2 pints from the waterskin into the water cask"
	)

	# Move next to cistern [3, 1]: contaminated Fill refuses; Purify Food then Fill refills waterskin (+2 pints).
	view.state["party_positions"][c.character_id] = [2, 1]
	view.refresh()
	TetherGroupFlow.select_room_object(view, "cistern")
	Batch068Controls._select(view, skin)
	TetherGroupFlow.press(view, "Fill container")
	var dirty_blocked := not bool(view.last_action_result.get("success", true))
	TetherGroupFlow.press(view, "Purify Food")
	TetherGroupFlow.select_room_object(view, "cistern")
	TetherGroupFlow.press(view, "Fill container")
	var fill_menu := view.exact_choice_menu
	var fill_skin_label := ""
	if fill_menu != null:
		for i in fill_menu.item_count:
			var txt := fill_menu.get_item_text(i)
			if txt.contains("Measured Waterskin") and txt.contains("+2 pints"):
				fill_skin_label = txt
	await Batch052Controls._press(h, fill_menu, fill_skin_label)
	# Move next to food_basket [4, -1]: Fill container refuses servings-to-pounds conversion.
	view.state["party_positions"][c.character_id] = [3, -1]
	view.refresh()
	TetherGroupFlow.select_room_object(view, "food_basket")
	Batch068Controls._select(view, loaf)
	TetherGroupFlow.press(view, "Fill container")
	var servings_blocked := not bool(view.last_action_result.get("success", true))
	h._assert(
		dirty_blocked
		and is_equal_approx(QuantityRules.amount(c.inventory.get_instance(skin)), 4.0)
		and is_equal_approx(float(LocalRoomRules.get_object(view.state, "cistern").get("water_gallons", 0.0)), 9.75)
		and servings_blocked
		and int(LocalRoomRules.get_object(view.state, "food_basket").get("food_servings", 0)) == 3,
		"CXM-09 room Fill container requires purified water, deducts exact cistern gallons, and refuses food_servings conversion"
	)
	h._teardown_scene(dungeon)
	await h.get_tree().process_frame


static func _check_malformed_preflight(h: Node, saved: Dictionary, c: Character, lantern: String, kit_1: String, loaf: String, plain_rope: String) -> void:
	for defect in ["neg_qty", "over_qty", "frac_uses", "zero_nonvessel", "missing_qty", "unmeasured_qty", "lit_zero_fuel", "over_fuel"]:
		for players_only in [false, true]:
			var base_dto: Dictionary = saved.get("players" if players_only else "party", {})
			var bad := base_dto.duplicate(true)
			var actor_dto: Dictionary = bad.players[0].character if players_only else bad.party.characters[c.character_id]
			var records: Dictionary = actor_dto.inventory.copies.records
			match defect:
				"neg_qty":
					records[kit_1].state["quantity"] = -1
				"over_qty":
					records[kit_1].state["quantity"] = 11
				"frac_uses":
					records[kit_1].state["quantity"] = 2.5
				"zero_nonvessel":
					records[loaf].state["quantity"] = 0.0
				"missing_qty":
					records[kit_1].state.erase("quantity")
				"unmeasured_qty":
					records[plain_rope].state["quantity"] = 1
				"lit_zero_fuel":
					records[lantern].state["light_source_lit"] = true
					records[lantern].state["light_source_remaining_seconds"] = 0
				"over_fuel":
					records[lantern].state["light_source_remaining_seconds"] = 99999
			if not players_only and bad.get("players", []).size() > 0:
				bad.players[0].character = actor_dto.duplicate(true)
			var err := SaveManager._validate_save_data(bad)
			h._assert(not err.is_empty() and PlayerManager.get_player(0).get("character") == c, "CXM-09 malformed %s refuses %s checkpoint before session mutation" % [defect, "players" if players_only else "party"])
	var bad_room_dto: Dictionary = saved.get("party", {}).duplicate(true)
	var snap: Dictionary = bad_room_dto.campaign_ledger.dungeon_snapshots.get("ruins_of_ashvale", {})
	if not snap.is_empty():
		var room_state: Dictionary = snap.local_rooms["1"]
		room_state.objects[0]["measured_stock"] = {"unit": "servings", "substance": "food", "amount": 2, "capacity": 5}
		h._assert(not SaveManager._validate_save_data(bad_room_dto).is_empty(), "CXM-09 malformed room measured_stock refuses party checkpoint preflight")
		var bad_world_item_dto: Dictionary = saved.get("party", {}).duplicate(true)
		var world_room: Dictionary = bad_world_item_dto.campaign_ledger.dungeon_snapshots["ruins_of_ashvale"].local_rooms["1"]
		world_room.objects[0]["contents"].append({"instance_id": "forged:world_kit", "definition_id": "fixture:field_kit", "state": {"quantity": -3}})
		h._assert(not SaveManager._validate_save_data(bad_world_item_dto).is_empty(), "CXM-09 malformed world item quantity in room contents refuses party checkpoint preflight")
		var bad_world_light_dto: Dictionary = saved.get("party", {}).duplicate(true)
		var light_room: Dictionary = bad_world_light_dto.campaign_ledger.dungeon_snapshots["ruins_of_ashvale"].local_rooms["1"]
		light_room.objects[0]["contents"].append({"instance_id": "forged:world_torch", "definition_id": "torch", "state": {"light_source_lit": true, "light_source_remaining_seconds": 0}})
		h._assert(not SaveManager._validate_save_data(bad_world_light_dto).is_empty(), "CXM-09 malformed world light fuel state in room contents refuses party checkpoint preflight")


static func run_reload(h: Node) -> void:
	h._enter_test("quantity_reload")
	QuantityChecks.load_fixtures()
	var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(RECEIPT_PATH))
	var expected: Dictionary = raw if raw is Dictionary else {}
	for slot in [SLOT, PLAYER_SLOT]:
		h._assert(SaveManager.load_game(slot), "CXM-09 fresh-process load: " + slot)
		var c: Character = PlayerManager.get_player(0).get("character")
		var lantern_rec := c.inventory.get_instance(str(expected.get("lantern", "")))
		var flask_rec := c.inventory.get_instance(str(expected.get("flask_2", "")))
		var jug_rec := c.inventory.get_instance(str(expected.get("oil_jug", "")))
		var kit1_rec := c.inventory.get_instance(str(expected.get("kit_1", "")))
		var kit2_rec := c.inventory.get_instance(str(expected.get("kit_2", "")))
		var skin_rec := c.inventory.get_instance(str(expected.get("skin", "")))
		var cask_rec := c.inventory.get_instance(str(expected.get("cask", "")))
		h._assert(
			LightSourceRules.is_lit(lantern_rec) == bool(expected.get("lantern_lit", false))
			and LightSourceRules.remaining_seconds(lantern_rec) == int(expected.get("lantern_rem", -1))
			and not flask_rec.is_empty()
			and is_equal_approx(QuantityRules.amount(jug_rec), float(expected.get("oil_jug_pints", -1.0)))
			and is_equal_approx(QuantityRules.amount(kit1_rec), float(expected.get("kit_1_uses", -1.0)))
			and is_equal_approx(QuantityRules.amount(kit2_rec), float(expected.get("kit_2_uses", -1.0)))
			and is_equal_approx(QuantityRules.amount(skin_rec), float(expected.get("skin_pints", -1.0)))
			and is_equal_approx(QuantityRules.amount(cask_rec), float(expected.get("cask_gallons", -1.0))),
			"CXM-09 fresh-process %s restores exact active fuel, independent uses, and liquid quantities" % slot
		)
		if slot == SLOT:
			var snap: Dictionary = GameManager.dungeon_snapshots.get("ruins_of_ashvale", {})
			var room_state: Dictionary = snap.get("local_rooms", {}).get("1", {})
			h._assert(is_equal_approx(float(LocalRoomRules.get_object(room_state, "cistern").get("water_gallons", 0.0)), 9.75), "CXM-09 fresh-process party checkpoint restores exact cistern gallons")
		LightSourceRules.advance_inventory(c.inventory, 30000)
		var exhausted_lantern := c.inventory.get_instance(str(expected.get("lantern", "")))
		h._assert(not exhausted_lantern.is_empty() and not LightSourceRules.is_lit(exhausted_lantern) and LightSourceRules.remaining_seconds(exhausted_lantern) == 0, "CXM-09 recovered lantern burns only its remaining fuel and survives empty (%s)" % slot)
	h._exit_test()

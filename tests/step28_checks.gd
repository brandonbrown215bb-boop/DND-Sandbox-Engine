extends RefCounted

const DUNGEON := preload("res://scenes/dungeon.tscn")

static func run(host: Node, check: Callable) -> void:
	var prior := [GameManager.current_state, GameManager.transition_context, GameManager.active_dungeon_state,
		GameManager.active_campaign, GameManager.game_in_progress, GameManager.test_mode, GameManager.campaign_elapsed_seconds,
		SaveManager._serialize_campaign_ledger(), GameManager.completed_milestones.duplicate(), ActivityHistory.prepare_snapshot(ActivityHistory.serialize())]
	PlayerManager.reset()
	PartyManager.reset()
	GameManager.current_state = GameManager.GameState.DUNGEON
	GameManager.transition_context = {"dungeon_id": "ruins_of_ashvale"}
	GameManager.active_dungeon_state = {}
	GameManager.active_campaign = DataLoader.get_campaign("the_lost_crown")
	GameManager.game_in_progress = true
	GameManager.test_mode = true
	GameManager.campaign_elapsed_seconds = 0
	if "enter_dungeon_1" not in GameManager.completed_milestones: GameManager.completed_milestones.append("enter_dungeon_1")
	var actor := Step22Checks._member("Hazard wizard", "human", "wizard")
	actor.max_hp = 100
	actor.current_hp = 100
	var druid := Step22Checks._member("Breathing druid", "human", "druid")
	var dungeon: DungeonState = DUNGEON.instantiate()
	host.add_child(dungeon)
	var board := Vector2i.ZERO
	for at in dungeon.rooms:
		if str(dungeon.rooms[at].id) == "1": board = at
	var room := SpatialTriggerFlow.room([actor, druid])
	room.id = "1"
	room.party_positions[actor.character_id] = [0, 0]
	room.party_positions[druid.character_id] = [-2, 2]
	room.exits = [[-4,0]]
	room.cell_terrains = [{"position":[0,1], "surface":"water"}, {"position":[4,0], "surface":"water"}]
	dungeon.local_rooms["1"] = room
	dungeon.hex_grid.hex_clicked.emit(board)
	var view := dungeon.local_view
	check.call(view != null, "Step 28 opens the represented fixture room through the dungeon map")
	if view != null:
		var stocks := _hazards(view, actor, check)
		await _ashvale_heat(host, actor, view, check)
		_oil(view, actor, check)
		_breath(view, actor, druid, check)
		var remaining := int(actor.breath.get("remaining", -1))
		var actor_id := actor.character_id
		var patches: Array = view.state.areas.filter(func(area): return area.has("recoverable_item"))
		var deployed := str(patches[0].recoverable_item.instance_id) if not patches.is_empty() else ""
		room.party_positions[druid.character_id] = [-4,0]
		Step22Checks._select_actor(view, 1)
		Step22Checks._press(view.panel, "Room map")
		await host.get_tree().process_frame
		dungeon.hex_grid.hex_clicked.emit(Vector2i.ZERO)
		var slot := "step28_%d" % Time.get_ticks_usec()
		var saved := SaveManager.save_game(slot) and SaveManager.load_game(slot)
		check.call(saved, "Step 28 allowed entrance checkpoint saves and reloads (%s)" % SaveManager.get_save_block_reason())
		if saved:
			var restored: Character = PartyManager.characters[actor_id]
			var restored_room: Dictionary = GameManager.active_dungeon_state.local_rooms["1"]
			var restored_patches: Array = restored_room.areas.filter(func(area): return area.has("recoverable_item"))
			check.call(restored.inventory.count_item("caltrops") == 1 and restored.inventory.count_item("ball_bearings") == 2 and not restored.inventory.get_instance(stocks.caltrops).is_empty() and not restored.inventory.get_instance(stocks.bearings).is_empty() and restored.inventory.get_instance(deployed).is_empty() and restored_patches.size() == 1 and restored_patches[0].recoverable_item.instance_id == deployed, "Step 28 reload keeps the recovered exact copies, one caltrop bag and two bearing bags carried, plus one deployed caltrop bag")
			check.call(remaining > 0 and int(restored.breath.get("remaining", -2)) == remaining, "Step 28 reload retains the exact %d seconds of breath" % remaining)
			var reopened: DungeonState = DUNGEON.instantiate()
			host.add_child(reopened)
			reopened.hex_grid.hex_clicked.emit(board)
			GameManager.advance_campaign_time(6)
			check.call(int(restored.breath.get("remaining", -1)) == remaining - 6, "Step 28 reentering the saved room resumes the saved clock without a refill")
			if reopened.local_view != null: reopened.local_view.stop()
			reopened.queue_free()
	dungeon.queue_free()
	await host.get_tree().process_frame
	PlayerManager.reset()
	PartyManager.reset()
	GameManager.current_state = prior[0]
	GameManager.transition_context = prior[1]
	GameManager.active_dungeon_state = prior[2]
	GameManager.active_campaign = prior[3]
	GameManager.game_in_progress = prior[4]
	GameManager.test_mode = prior[5]
	GameManager.campaign_elapsed_seconds = prior[6]
	SaveManager._apply_campaign_ledger(prior[7])
	GameManager.completed_milestones.assign(prior[8])
	ActivityHistory.apply_prepared_snapshot(prior[9])


static func _copy(actor: Character, id: String) -> String:
	actor.inventory.add_item(id)
	return str(actor.inventory.backpack_instances().filter(func(record): return record.definition_id == id)[-1].instance_id)


static func _select(picker: OptionButton, value: String) -> bool:
	for index in picker.item_count:
		if str(picker.get_item_metadata(index)) != value: continue
		picker.select(index)
		picker.item_selected.emit(index)
		return true
	return false


static func _use(view: LocalRoomView, id: String, cell: Vector2i) -> void:
	view.refresh()
	if not _select(view.items, id): return
	view.use_item_button.pressed.emit()
	view.click(cell)


static func _ground(view: LocalRoomView, button: String, cell: Vector2i) -> void:
	if Step22Checks._press(view.panel, button): view.click(cell)


static func _hazards(view: LocalRoomView, actor: Character, check: Callable) -> Dictionary:
	var caltrops := _copy(actor, "caltrops")
	var spare := _copy(actor, "caltrops")
	var bearings := _copy(actor, "ball_bearings")
	_copy(actor, "ball_bearings")
	actor.add_modifier("roll", "save:DEX", -100, 50)
	var at := int(GameManager.campaign_elapsed_seconds)
	_use(view, caltrops, Vector2i(0,1))
	check.call(view.state.areas.is_empty() and actor.inventory.count_item("caltrops") == 2 and GameManager.campaign_elapsed_seconds == at, "Step 28 Use refuses water without losing a copy or time")
	_use(view, bearings, Vector2i.ZERO)
	check.call(view.state.areas.is_empty() and actor.inventory.count_item("ball_bearings") == 2 and GameManager.campaign_elapsed_seconds == at, "Step 28 rejects the whole bearing footprint if one cell is water")
	_use(view, caltrops, Vector2i(1,0))
	var hp := actor.current_hp
	view.slow_crossing.button_pressed = true
	view.click(Vector2i(1,0))
	check.call(actor.current_hp == hp and view.last_action_result.get("spatial_outcomes", []).is_empty(), "Step 28 slow ingress bypasses Caltrops without consuming the entry")
	view.click(Vector2i.ZERO)
	view.slow_crossing.button_pressed = false
	view.click(Vector2i(2,0))
	check.call(actor.current_hp == hp - 1 and CombatAction.is_speed_zero(actor) and view.state.party_positions[actor.character_id] == [1,0], "Step 28 failed DC 15 Caltrops save pierces and stops the actual route")
	Step22Checks._press(view.panel, "End Turn")
	check.call(not CombatAction.is_speed_zero(actor), "Step 28 the next real turn clears only the Caltrops Speed restriction")
	view.click(Vector2i.ZERO)
	actor.add_modifier("roll", "save:DEX", 200, 50)
	view.click(Vector2i(1,0))
	var saved: Array = view.last_action_result.get("spatial_outcomes", [])
	view.click(Vector2i.ZERO)
	actor.add_modifier("roll", "save:DEX", -200, 50)
	view.click(Vector2i(1,0))
	check.call(saved.size() == 1 and saved[0].saved and view.last_action_result.get("spatial_outcomes", []).is_empty() and not CombatAction.is_speed_zero(actor), "Step 28 even a successful Caltrops save spends the one check for that creature's turn")
	at = int(GameManager.campaign_elapsed_seconds)
	_ground(view, "Recover hazard", Vector2i(1,0))
	check.call(GameManager.campaign_elapsed_seconds == at + 600 and not actor.inventory.get_instance(caltrops).is_empty() and actor.inventory.count_item("caltrops") == 2, "Step 28 Caltrops recovery takes ten minutes and returns the same copy")
	_use(view, bearings, Vector2i(2,0))
	view.slow_crossing.button_pressed = true
	view.click(Vector2i(2,0))
	check.call(not actor.has_condition("prone") and view.last_action_result.get("spatial_outcomes", []).is_empty(), "Step 28 slow bearing ingress avoids Prone")
	view.click(Vector2i(1,0))
	view.slow_crossing.button_pressed = false
	view.click(Vector2i(2,0))
	check.call(actor.has_condition("prone") and view.last_action_result.get("spatial_outcomes", []).size() == 1, "Step 28 actual bearing ingress rolls DC 10 and causes Prone")
	actor.remove_condition("prone")
	view.click(Vector2i(1,0))
	view.click(Vector2i(2,0))
	check.call(view.last_action_result.get("spatial_outcomes", []).is_empty() and not actor.has_condition("prone"), "Step 28 reentering Bearings on the same turn does not reroll")
	Step22Checks._press(view.panel, "End Turn")
	view.click(Vector2i(1,0))
	view.click(Vector2i(2,0))
	check.call(actor.has_condition("prone"), "Step 28 Bearings trigger again across the next turn boundary")
	actor.remove_condition("prone")
	at = int(GameManager.campaign_elapsed_seconds)
	_ground(view, "Recover hazard", Vector2i(2,0))
	check.call(GameManager.campaign_elapsed_seconds == at + 600 and not actor.inventory.get_instance(bearings).is_empty() and actor.inventory.count_item("ball_bearings") == 2, "Step 28 Bearings recover the exact bag once after ten minutes")
	_use(view, spare, Vector2i(3,0))
	return {"caltrops": caltrops, "bearings": bearings}


static func _oil(view: LocalRoomView, actor: Character, check: Callable) -> void:
	var oil := _copy(actor, "oil_flask")
	var fuel := _copy(actor, "oil_flask")
	var lantern := _copy(actor, "lantern_hooded")
	_copy(actor, "tinderbox")
	var hp := actor.current_hp
	_use(view, oil, Vector2i(2,1))
	view.click(Vector2i(2,1))
	check.call(actor.current_hp == hp and actor.inventory.get_instance(oil).is_empty(), "Step 28 poured Oil consumes the exact flask and unlit oil deals no damage")
	var unlit_entry := "room:%s:move:%d" % [view.state.id, view.state.area_event_serial]
	view.click(Vector2i(2,0))
	_ground(view, "Ignite oil", Vector2i(2,1))
	var stale := LocalRoomAreas.enter(view.state, actor.character_id, Vector2i(2,0), Vector2i(2,1), GameManager.campaign_elapsed_seconds, "material", unlit_entry)
	check.call(stale.is_empty(), "Step 28 replaying an unlit entry after ignition cannot borrow Fire damage")
	view.click(Vector2i(2,1))
	check.call(actor.current_hp == hp - 5, "Step 28 lit Oil deals 5 Fire on entry")
	Step22Checks._press(view.panel, "End Turn")
	check.call(actor.current_hp == hp - 5 and view.state.areas.all(func(area): return area.spell_id != "oil_flask"), "Step 28 ground oil shares one entry/end limit and expires after 12 seconds")
	var fueled := LightSourceRules.light(actor.inventory, lantern, fuel)
	check.call(fueled.get("success", false) and LightSourceRules.is_lit(actor.inventory.get_instance(lantern)) and actor.inventory.get_instance(fuel).is_empty() and actor.current_hp == hp - 5, "Step 28 ordinary fuel lights the lantern without a ground patch or damage")
	var item := DataLoader.get_item("oil_flask")
	GroundHazardRules.coat(actor, item)
	CombatAction.resolve_damage(actor, 1, "cold")
	var first := CombatAction.resolve_damage(actor, 1, "fire")
	var second := CombatAction.resolve_damage(actor, 1, "fire")
	GroundHazardRules.coat(actor, item)
	GameManager.advance_campaign_time(60)
	var dry := CombatAction.resolve_damage(actor, 1, "fire")
	var object := {"hp": 20, "max_hp": 20}
	GroundHazardRules.coat(object, item)
	var burned := CombatObjectRules.apply_damage(object, 1, "fire")
	check.call(first.resolved == 6 and second.resolved == 1 and dry.resolved == 1 and burned == 6, "Step 28 creature and object coatings add 5 only to first Fire damage and dry at one minute")


static func _breath(view: LocalRoomView, actor: Character, druid: Character, check: Callable) -> void:
	var hold_seconds := maxi(30, 60 * (1 + actor.ability_scores.get_ability_modifier("CON")))
	view.click(Vector2i(3,1))
	_select(view.movement_modes, "swim")
	view.click(Vector2i(4,0))
	check.call(actor.breath.get("remaining", -1) == hold_seconds - 6, "Step 28 normal swimmer starts a Constitution-based breath clock after entering water (%s, %s)" % [str(actor.breath), view.last_action_result.get("message", "")])
	_select(view.movement_modes, "walk")
	view.click(Vector2i(3,1))
	check.call(actor.breath.is_empty(), "Step 28 crossing back to air resets the normal clock")
	Step22Checks._select_actor(view, 1)
	for form in ["crab", "octopus"]:
		if not DruidRules.known_form_ids(druid).has(form): DruidRules.learn_form(druid, form)
	view.state.party_positions[druid.character_id] = [3,0]
	var crab := DruidRules.transform(druid, "crab")
	view.refresh()
	_select(view.movement_modes, "swim")
	view.click(Vector2i(4,0))
	check.call(crab.get("success", false) and druid.breath.is_empty() and view.state.party_positions[druid.character_id] == [4,0], "Step 28 a transformed amphibious Crab breathes on both sides")
	DruidRules.revert(druid)
	var octopus := DruidRules.transform(druid, "octopus")
	view.refresh()
	_select(view.movement_modes, "walk")
	view.click(Vector2i(4,1))
	check.call(octopus.get("success", false) and int(druid.breath.get("remaining", -1)) > 0, "Step 28 transformed water-only Octopus holds its breath on land")
	_select(view.movement_modes, "swim")
	view.click(Vector2i(4,0))
	check.call(druid.breath.is_empty(), "Step 28 water restores the Octopus's breath")
	DruidRules.revert(druid)
	view.state.party_positions[druid.character_id] = [5,1]
	Step22Checks._select_actor(view, 0)
	while actor.level < 5: actor.level_up()
	actor.inventory.add_item("component_pouch")
	actor.spell_slots["3"] = 2
	actor.known_spells.append("water_breathing")
	actor.wizard_spellbook.append("water_breathing")
	actor.feature_choices.get_or_add(actor.get_spellcasting_feature_id(), []).append("water_breathing")
	view.refresh()
	var spells: OptionButton
	for picker in view.action_row.find_children("*", "OptionButton", true, false):
		if picker.name == "RoomSharedSpells" and not picker.is_queued_for_deletion(): spells = picker
	var cast := false
	if spells != null and _select(spells, "water_breathing"):
		var targets: OptionButton = spells.get_parent().get_node("RoomSharedSpellTargets")
		if _select(targets, "party:" + actor.character_id): cast = Step22Checks._press(spells.get_parent(), "Cast")
	var records := actor.spell_effects.values().filter(func(record): return record.get("spell_id") == "water_breathing")
	check.call(cast and actor.has_condition("breathe_water") and actor.spell_slots["3"] == 1 and records.size() == 1, "Step 28 the real spell control pays one slot for Water Breathing (%s)" % view.last_action_result.get("message", ""))
	if records.is_empty(): return
	_select(view.movement_modes, "swim")
	view.click(Vector2i(4,0))
	check.call(actor.breath.is_empty(), "Step 28 Water Breathing works in water while retaining air respiration")
	records[0].remaining_seconds = 7
	GameManager.advance_campaign_time(7)
	check.call(not actor.has_condition("breathe_water") and actor.breath.get("remaining", -1) == hold_seconds, "Step 28 expiry at the exact clock boundary immediately starts the full breath hold")
	GameManager.advance_campaign_time(6)
	check.call(not actor.has_condition("breathe_water") and actor.breath.get("remaining", -1) == hold_seconds - 6, "Step 28 actual expiry underwater charges only the six unprotected seconds")
	actor.gain_exhaustion("dehydration")
	GameManager.advance_campaign_time(hold_seconds - 12)
	Step22Checks._press(view.panel, "End Turn")
	check.call(actor.breath.get("remaining", -1) == 0 and actor.breath.get("exhaustion", 0) == 1, "Step 28 the turn that spends the last six seconds settles its first suffocation level")
	Step22Checks._press(view.panel, "End Turn")
	check.call(actor.breath.get("exhaustion", 0) == 2 and actor.exhaustion_level == 3, "Step 28 two turn ends out of breath apply two real Exhaustion levels")
	_select(view.movement_modes, "walk")
	view.click(Vector2i(3,1))
	check.call(actor.breath.is_empty() and actor.exhaustion_level == 1, "Step 28 air removes suffocation Exhaustion and retains dehydration")
	_select(view.movement_modes, "swim")
	view.click(Vector2i(4,0))


static func _ashvale_heat(host: Node, actor: Character, view: LocalRoomView, check: Callable) -> void:
	var previous := GameManager.transition_context
	var previous_state := GameManager.current_state
	var campaign := DataLoader.get_campaign("the_lost_crown")
	var hazard: Dictionary = {}
	for dungeon in campaign.get("dungeons", {}).values():
		for room in dungeon.get("tactical_rooms", {}).values():
			for terrain in room.get("cell_terrains", []):
				if terrain.has("heat_damage_formula"): hazard = terrain.duplicate(true)
	if hazard.is_empty():
		check.call(false, "Step 28 finds the authored Ashvale hot surface")
		return
	hazard.position = [1,1]
	view.state.cell_terrains.append(hazard)
	var battle_room := view.state.duplicate(true)
	battle_room.areas.clear()
	GameManager.transition_context = {"local_room": battle_room}
	GameManager.current_state = GameManager.GameState.COMBAT
	var battle: CombatState = preload("res://scenes/combat.tscn").instantiate()
	battle.set_script(preload("res://tests/step26_checks.gd").MovementBattle)
	host.add_child(battle)
	var to := Vector2i(1,1)
	var from := Vector2i(1,0)
	var entry := {"character":actor, "hex_position":Vector2i.ZERO, "name":actor.character_name}
	battle.player_entities.assign([entry])
	var controls = preload("res://tests/step26_checks.gd")
	for x in range(7): controls._tile(battle, Vector2i(x,0))
	controls._tile(battle, to)
	controls._tile(battle, Vector2i(0,1))
	var enemy: Dictionary = controls._enemy(battle, "Heat witness", Vector2i(6,0))
	enemy.reaction_available = false
	CombatPerception.configure_ambient_light(battle.hex_grid, "bright")
	LocalRoomCombat.bind_grid(battle.hex_grid)
	battle.active_character = actor
	battle.active_combatant = {"entity": actor, "is_player": true}
	battle.current_player_idx = 0
	battle.remaining_speed = 6
	battle._reset_turn_action_economy()
	battle.hud.active_character = actor
	battle.hud.action_selected.connect(battle._on_hud_action)
	var exact := _copy(actor, "caltrops")
	battle.hud.btn_features.pressed.emit()
	for index in battle.hud.features_registered.size():
		if battle.hud.features_registered[index].get("instance_id") == exact:
			battle.hud.feature_list.item_selected.emit(index)
			break
	await battle._on_hex_clicked(Vector2i(0,1))
	check.call(battle.turn_budget.can_spend("action") and not actor.inventory.get_instance(exact).is_empty() and battle_room.areas.is_empty(), "Step 28 combat Deploy rejects the water hex before paying the Action")
	await battle._on_hud_action("use_item", {"item":{"id":"caltrops", "instance_id":exact}})
	await battle._on_hex_clicked(from)
	check.call(not battle.turn_budget.can_spend("action") and actor.inventory.get_instance(exact).is_empty() and battle_room.areas.size() == 1, "Step 28 combat Deploy pays one Utilize and the exact copy on the legal click")
	var before := actor.current_hp
	battle.remaining_speed = 6
	battle._highlight_reachable()
	var careful: bool = controls._select(battle, "careful")
	await battle._on_hex_clicked(from)
	check.call(careful and entry.hex_position == from and actor.current_hp == before and battle.remaining_speed == 4, "Step 28 combat Slow crossing doubles the cost and bypasses Caltrops")
	var replayed_slow := await battle._spell_zones()._resolve_spell_zone_entries(actor, Vector2i.ZERO, from)
	check.call(replayed_slow.is_empty() and actor.current_hp == before, "Step 28 replaying the same slow combat step still bypasses the save")
	await battle._on_hex_clicked(Vector2i.ZERO)
	controls._select(battle, "walk")
	await battle._on_hex_clicked(Vector2i(2,0))
	check.call(entry.hex_position == from and actor.current_hp == before - 1 and CombatAction.is_speed_zero(actor), "Step 28 regular combat movement stops on the Caltrops save")
	GroundHazardRules.start_turn(actor)
	CombatAction.resolve_movement_step(entry, from, to)
	var zones := battle._spell_zones()
	var first := await zones._resolve_spell_zone_entries(actor, from, to)
	var again := await zones._resolve_spell_zone_entries(actor, from, to)
	var end := await zones._resolve_spell_zone_end_turn(actor, to)
	var replay := await zones._resolve_spell_zone_end_turn(actor, to)
	check.call(first.size() == 1 and again.is_empty() and end.size() == 1 and replay.is_empty(), "Step 28 Ashvale heat settles entry and end as distinct events once each")
	var oil := _copy(actor, "oil_flask")
	_copy(actor, "tinderbox")
	var patch := Vector2i(2,0)
	battle._reset_turn_action_economy()
	await battle._on_hud_action("use_item", {"item": {"id":"oil_flask", "instance_id":oil}})
	await battle._on_hex_clicked(patch)
	battle._reset_turn_action_economy()
	await battle._on_hud_action("ground_ignite", {})
	await battle._on_hex_clicked(patch)
	var clock := GameManager.campaign_elapsed_seconds
	GameManager.campaign_elapsed_seconds += 12
	battle.tracker.current_round += 2
	CombatAction.resolve_movement_step(entry, to, patch)
	before = actor.current_hp
	await zones._resolve_spell_zone_end_turn(actor, patch)
	check.call(actor.current_hp == before - 5 and battle_room.areas.all(func(area): return area.spell_id != "oil_flask"), "Step 28 combat Oil lasts through the igniter's end of turn two rounds later")
	GameManager.campaign_elapsed_seconds = clock
	battle.queue_free()
	await host.get_tree().process_frame
	GameManager.transition_context = previous
	GameManager.current_state = previous_state

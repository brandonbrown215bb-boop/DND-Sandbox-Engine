extends RefCounted

const DUNGEON := preload("res://scenes/dungeon.tscn")


static func run(host: Node, check: Callable) -> void:
	var old_clock := GameManager.campaign_elapsed_seconds
	var old_campaign := GameManager.active_campaign
	var old_dungeon := GameManager.active_dungeon_state
	var old_ledger := SaveManager._serialize_campaign_ledger()
	var old_activity := ActivityHistory.prepare_snapshot(ActivityHistory.serialize())
	var old_state := GameManager.current_state
	var old_transition := GameManager.transition_context
	var old_in_progress := GameManager.game_in_progress
	var old_test_mode := GameManager.test_mode
	PlayerManager.reset()
	PartyManager.reset()
	GameManager.test_mode = true
	GameManager.game_in_progress = true
	GameManager.active_campaign = DataLoader.get_campaign("the_lost_crown")
	GameManager.current_state = GameManager.GameState.DUNGEON
	GameManager.active_dungeon_state = {}
	GameManager.transition_context = {"dungeon_id": "ruins_of_ashvale"}
	if "enter_dungeon_1" not in GameManager.completed_milestones: GameManager.completed_milestones.append("enter_dungeon_1")
	GameManager.campaign_elapsed_seconds = 0
	var wizard := Step22Checks._member("Ward wizard", "human", "wizard")
	var allowed := Step22Checks._member("Ward guest", "human", "fighter")
	var visitor := Step22Checks._member("Ward visitor", "human", "fighter")
	for id in ["arcane_lock", "knock", "alarm", "magic_mouth"]:
		if id not in wizard.known_spells: wizard.known_spells.append(id)
		if id not in wizard.wizard_spellbook: wizard.wizard_spellbook.append(id)
		var prepared: Array = wizard.feature_choices.get_or_add(wizard.get_spellcasting_feature_id(), [])
		if id not in prepared: prepared.append(id)
	wizard.spell_slots = {"1": 2, "2": 7, "3": 0}
	for item in ["component_pouch", "gold_dust_25gp", "gold_dust_25gp", "jade_dust_10gp", "jade_dust_10gp"]:
		wizard.inventory.add_item(item)
	wizard.inventory.unequip(Inventory.Slot.WEAPON)
	var dungeon: DungeonState = DUNGEON.instantiate()
	host.add_child(dungeon)
	var board := Vector2i.ZERO
	for at in dungeon.rooms:
		if str(dungeon.rooms[at].id) == "1": board = at
	dungeon.hex_grid.hex_clicked.emit(board)
	if dungeon.local_view != null:
		await _play(host, dungeon, board, wizard, allowed, visitor, check)
	else:
		check.call(false, "CXM-43 Ashvale two-lock room opens through the map")
	if dungeon.local_view != null: dungeon.local_view.stop()
	dungeon.queue_free()
	RoomTimedCast.cancel("test cleanup")
	RoomTimedCast.notices.clear()
	LocalRoomRules.spoken_messages.clear()
	await host.get_tree().process_frame
	PlayerManager.reset()
	PartyManager.reset()
	GameManager.campaign_elapsed_seconds = old_clock
	GameManager.active_campaign = old_campaign
	GameManager.active_dungeon_state = old_dungeon
	SaveManager._apply_campaign_ledger(old_ledger)
	ActivityHistory.apply_prepared_snapshot(old_activity)
	GameManager.current_state = old_state
	GameManager.transition_context = old_transition
	GameManager.game_in_progress = old_in_progress
	GameManager.test_mode = old_test_mode


static func _object(view: LocalRoomView, id: String) -> void:
	view.refresh()
	for index in view.objects.item_count:
		if view.objects.get_item_metadata(index) != id: continue
		view.objects.select(index)
		view.objects.item_selected.emit(index)
		return


static func _press(view: LocalRoomView, label: String) -> bool:
	if not Step22Checks._press(view.action_row, label): return false
	if is_instance_valid(view.exact_choice_menu) and view.exact_choice_menu.visible: view.exact_choice_menu.id_pressed.emit(0)
	return true


static func _find_option(view: LocalRoomView, first: String) -> OptionButton:
	for node in view.action_row.find_children("*", "OptionButton", true, false):
		if not node.is_queued_for_deletion() and node.item_count > 0 and node.get_item_text(0) == first: return node
	return null


static func _play(host: Node, dungeon: DungeonState, board: Vector2i, wizard: Character, allowed: Character, visitor: Character, check: Callable) -> void:
	var view := dungeon.local_view
	var room := view.state
	var door := LocalRoomRules.get_object(room, "door")
	var chest := LocalRoomRules.get_object(room, "chest")
	var bowl := LocalRoomRules.get_object(room, "offering_bowl")
	var original_count: int = room.objects.size()
	room.party_positions[wizard.character_id] = [1, 0]
	room.party_positions[allowed.character_id] = [1, 1]
	room.party_positions[visitor.character_id] = [0, 1]
	_object(view, "door")
	var room_key := "step24_wrong_key"
	DataLoader.items[room_key] = {"id": room_key, "name": "Wrong brass key", "type": "adventuring_gear", "weight": 0}
	wizard.inventory.add_item(room_key)
	wizard.inventory.add_item("thieves_tools")
	_press(view, "Unlock")
	check.call(door.locked and not view.last_action_result.get("success", true), "CXM-43 the door refuses a wrong key (%s)" % view.last_action_result.get("message", ""))
	wizard.inventory.remove_item(room_key)
	DataLoader.items.erase(room_key)
	wizard.inventory.add_item("ashvale_brass_key")
	_press(view, "Unlock")
	check.call(not door.locked and view.last_action_result.get("success", false), "CXM-43 the matching key unlocks the existing door")
	for id in ["door", "chest"]:
		_object(view, id)
		var access := Step22Checks._button(view.action_row, allowed.character_name)
		var cast := Step22Checks._button(view.action_row, "Arcane Lock")
		if access == null or cast == null:
			check.call(false, "CXM-43 Arcane Lock exposes object and access controls")
			return
		access.button_pressed = true
		for field in view.action_row.find_children("*", "LineEdit", true, false):
			if field.placeholder_text == "Optional password": field.text = "ash"
		_press(view, "Arcane Lock")
		check.call(view.last_action_result.get("success", false), "CXM-43 casts Arcane Lock on %s (%s)" % [id, view.last_action_result.get("message", "")])
	if not door.has("magical_lock") or not chest.has("magical_lock"): return

	Step22Checks._select_actor(view, 2)
	_object(view, "door")
	_press(view, "Open")
	check.call(not door.open, "CXM-43 the undesignated visitor cannot open a closed magically locked door")
	for word in ["wrong", "ash"]:
		for field in view.action_row.find_children("*", "LineEdit", true, false):
			if field.placeholder_text == "Password": field.text = word
		_press(view, "Speak password")
		check.call(view.last_action_result.get("success", false) == (word == "ash"), "CXM-43 the password control %s" % ("accepts the right password" if word == "ash" else "refuses the wrong password"))
	_press(view, "Open")
	check.call(door.open and int(door.magical_lock.suppressed_until) > GameManager.campaign_elapsed_seconds, "CXM-43 correct password grants temporary access")
	_press(view, "Close")
	GameManager.advance_campaign_time(60)
	Step22Checks._select_actor(view, 1)
	room.party_positions[allowed.character_id] = [-1, 0]
	_object(view, "door")
	_press(view, "Open")
	check.call(door.open and not CombatObjectRules.is_magical_locked(door, -1, allowed.character_id) and CombatObjectRules.is_magical_locked(door, -1, visitor.character_id), "CXM-43 designated guest opens after the password window without releasing the visitor's lock")
	_press(view, "Close")

	Step22Checks._select_actor(view, 0)
	for id in ["chest", "offering_bowl"]:
		_object(view, id)
		var trigger := _find_option(view, "See a creature approach")
		var repeat := Step22Checks._button(view.action_row, "Repeat message")
		if trigger == null or repeat == null:
			check.call(false, "CXM-43 Magic Mouth trigger and repeat controls appear")
			return
		trigger.select(1)
		repeat.button_pressed = id == "chest"
		_press(view, "Magic Mouth")
		await host.get_tree().process_frame
		_press(view, "Finish Magic Mouth")
		check.call(ObjectMarkRules.marks(LocalRoomRules.get_object(room, id)).size() == 1, "CXM-43 Magic Mouth plants one paid mark on %s (%s)" % [id, view.last_action_result.get("message", "")])
		await host.get_tree().process_frame

	_object(view, "door")
	var now := GameManager.campaign_elapsed_seconds
	_press(view, "Knock")
	var result := view.last_action_result
	check.call(result.get("success", false) and result.get("noise_origin") == Vector2i.ZERO and result.get("noise_source_id") == "door" and result.get("noise", {}).get("range_feet") == 300 and allowed.character_id in result.get("heard_by", []), "CXM-43 Knock emits one 300-foot sound at the chosen closed door (%s)" % result.get("message", ""))
	check.call(not CombatObjectRules.is_magical_locked(door, now + 599) and CombatObjectRules.is_magical_locked(door, now + 600) and CombatObjectRules.is_magical_locked(chest, now), "CXM-43 Knock suppresses only the chosen Arcane Lock for exactly 600 seconds")
	check.call(result.get("spoken_messages", []).size() == 2 and ObjectMarkRules.marks(bowl).is_empty() and ObjectMarkRules.marks(chest).size() == 1, "CXM-43 the one sound fires each Mouth once, consumes the one-shot and retains the repeat")
	_object(view, "chest")
	_press(view, "Knock")
	check.call(view.last_action_result.get("spoken_messages", []).size() == 1 and ObjectMarkRules.marks(bowl).is_empty(), "CXM-43 a new sound repeats only the armed Mouth")
	_press(view, "Open")
	var copy := str(chest.contents[0].instance_id)
	_press(view, "Take")
	check.call(chest.contents.size() == 1 and not wizard.inventory.get_instance(copy).is_empty(), "CXM-43 Take moves one exact chest copy into the backpack")

	_object(view, "door")
	await _alarms(host, view, wizard, allowed, visitor, check)
	_range_check(check, wizard, allowed)
	room.party_positions[wizard.character_id] = room.exits[0].duplicate()
	view.refresh()
	Step22Checks._press(view.panel, "Room map")
	await host.get_tree().process_frame
	dungeon.hex_grid.hex_clicked.emit(board)
	view = dungeon.local_view
	if view == null:
		check.call(false, "CXM-43 the party can revisit the same room")
		return
	check.call(_retained(view.state, original_count, visitor.character_id) and LocalRoomAreas.active_bells(view.state, view.characters, view.grid).is_empty(), "CXM-43 revisit restores one live Mouth and no settled message, bell, or taken copy")
	Step22Checks._press(view.panel, "Room map")
	await host.get_tree().process_frame
	dungeon.hex_grid.hex_clicked.emit(Vector2i.ZERO)
	var slot := "step24_wards_%d" % Time.get_ticks_usec()
	var saved := SaveManager.save_game(slot) and SaveManager.load_game(slot)
	check.call(saved, "CXM-43 the real dungeon entrance checkpoint saves and reloads (%s)" % SaveManager.get_save_block_reason())
	if not saved: return
	var fresh: DungeonState = DUNGEON.instantiate()
	host.add_child(fresh)
	fresh.hex_grid.hex_clicked.emit(board)
	var loaded := fresh.local_view
	var reloaded_wizard: Character = PartyManager.characters.get(wizard.character_id)
	check.call(loaded != null and _retained(loaded.state, original_count, visitor.character_id) and LocalRoomAreas.active_bells(loaded.state, loaded.characters, loaded.grid).is_empty() and reloaded_wizard != null and not reloaded_wizard.inventory.get_instance(copy).is_empty(), "CXM-43 a fresh room after reload preserves ward endings and the exact object inventory")
	if loaded != null: loaded.stop()
	fresh.queue_free()


static func _retained(room: Dictionary, count: int, visitor_id: String) -> bool:
	var door := LocalRoomRules.get_object(room, "door")
	var chest := LocalRoomRules.get_object(room, "chest")
	var wards: Array = room.areas.filter(func(area): return LocalRoomAreas.is_alarm(area))
	return (room.objects.size() == count and chest.contents.size() == 1
		and CombatObjectRules.is_magical_locked(door) and CombatObjectRules.is_magical_locked(chest)
		and ObjectMarkRules.marks(chest).size() == 1 and ObjectMarkRules.marks(LocalRoomRules.get_object(room, "offering_bowl")).is_empty()
		and wards.size() == 1 and int(wards[0].triggered_by.get(visitor_id, 0)) == 1)


static func _alarms(host: Node, view: LocalRoomView, wizard: Character, guest: Character, visitor: Character, check: Callable) -> void:
	var mode := _find_option(view, "Bell alert")
	if mode == null:
		check.call(false, "CXM-43 the selected door has Alarm controls")
		return
	mode.select(1)
	var permitted := Step22Checks._button(view.action_row, guest.character_name)
	# The access and exemption controls both list the guest. Alarm's follows Arcane Lock.
	for button in view.action_row.find_children("*", "CheckBox", true, false):
		if button.text == guest.character_name and not button.is_queued_for_deletion(): permitted = button
	permitted.button_pressed = true
	_press(view, "Alarm")
	await host.get_tree().process_frame
	_press(view, "Finish Alarm")
	var room := view.state
	var wards: Array = room.areas.filter(func(area): return LocalRoomAreas.is_alarm(area))
	if wards.is_empty():
		check.call(false, "CXM-43 Alarm completes from the timed door control (%s)" % view.last_action_result.get("message", ""))
		return
	var ward: Dictionary = wards[0]
	check.call(ward.ignored_character_ids == [guest.character_id] and ward.expires_at_seconds == GameManager.campaign_elapsed_seconds + 28800, "CXM-43 Alarm stores only the selected exemption and expires in eight hours")
	Step22Checks._select_actor(view, 1)
	_object(view, "door")
	_press(view, "Open")
	check.call(view.last_action_result.get("ward_alerts", []).is_empty(), "CXM-43 a permitted guest touching the door sends no alert")
	Step22Checks._select_actor(view, 2)
	_object(view, "door")
	wizard.add_condition("sleeping", 100)
	room.party_positions[wizard.character_id] = [1056, 0]
	_press(view, "Close")
	var alerts: Array = view.last_action_result.get("ward_alerts", [])
	check.call(alerts.size() == 1 and alerts[0].heard_by == [wizard.character_id] and not wizard.has_condition("sleeping"), "CXM-43 the mental ping wakes only its caster at 5280 feet")
	room.party_positions[wizard.character_id] = [1057, 0]
	_press(view, "Open")
	alerts = view.last_action_result.get("ward_alerts", [])
	check.call(alerts.size() == 1 and alerts[0].heard_by.is_empty(), "CXM-43 the mental ping has no recipient beyond one mile")
	room.party_positions[wizard.character_id] = [1, 0]
	GameManager.advance_campaign_time(int(ward.expires_at_seconds) - GameManager.campaign_elapsed_seconds)
	_press(view, "Close" if LocalRoomRules.get_object(room, "door").open else "Open")
	check.call(view.last_action_result.get("ward_alerts", []).is_empty(), "CXM-43 an expired Alarm no longer responds to the same door interaction")

	Step22Checks._select_actor(view, 0)
	_object(view, "door")
	await host.get_tree().process_frame
	_press(view, "Alarm")
	await host.get_tree().process_frame
	_press(view, "Finish Alarm")
	Step22Checks._select_actor(view, 2)
	_object(view, "door")
	_press(view, "Close" if LocalRoomRules.get_object(room, "door").open else "Open")
	alerts = view.last_action_result.get("ward_alerts", [])
	check.call(alerts.size() == 1 and alerts[0].seconds == 10 and guest.character_id in alerts[0].heard_by and wizard.character_id in alerts[0].heard_by, "CXM-43 the audible Alarm sends a ten-second bell to nearby listeners (%s)" % str(view.last_action_result))
	Step22Checks._select_actor(view, 0)


static func _range_check(check: Callable, wizard: Character, guest: Character) -> void:
	var grid := HexGrid.new()
	for q in range(14):
		var tile := HexTile.new()
		tile.coord = Vector2i(q, 0)
		grid.add_tile(tile)
	var door := {"id": "range_door", "kind": "door", "position": [0, 0], "open": false, "hp": 10}
	var area := {"id": "range_bell", "spell_id": "alarm", "alert_mode": "audible", "warded_object_id": door.id, "center": [0, 0],
		"expires_at_seconds": GameManager.campaign_elapsed_seconds + 100}
	var room := {"objects": [door], "areas": [area], "party_positions": {wizard.character_id: [12, 0], guest.character_id: [13, 0]}}
	var party := [wizard, guest]
	var first := LocalRoomAreas.deliver_alarms(room, [area], party, grid)
	check.call(first[0].heard_by == [wizard.character_id], "CXM-43 the bell has listeners at 60 feet and none at 65 feet")
	room.party_positions[guest.character_id] = [11, 0]
	var later := LocalRoomAreas.active_bells(room, party, grid)
	check.call(later.size() == 1 and later[0].heard_by == [guest.character_id] and LocalRoomAreas.active_bells(room, party, grid).is_empty(), "CXM-43 a creature entering bell range hears it once during the ringing window")
	grid.free()

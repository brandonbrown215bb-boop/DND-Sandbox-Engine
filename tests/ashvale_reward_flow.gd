class_name AshvaleRewardFlow
extends RefCounted

const ASHVALE := "ruins_of_ashvale"
const ASHVALE_HEX := Vector2i(3, -1)
const NEARBY_HEX := Vector2i(2, -1)
const PENDING_GOLD := [124, 24, 24, 24]
const COMPANION := "aldric"
const GameState := GameManager.GameState


static func run(h: Node, scenario: String) -> void:
	h._enter_test(scenario)
	await h.get_tree().process_frame
	# The production scene changes must leave the harness running.
	h.get_tree().current_scene = null
	GameManager.test_mode = false
	GameManager.change_state(GameState.MAIN_MENU)
	var menu: Node = await _scene(h, GameState.MAIN_MENU)
	if menu != null:
		match scenario:
			"ashvale_reward_flow": await _play(h, menu, false)
			"ashvale_reward_reload": await _recover(h, menu)
			"ashvale_overworld_flow": await _play(h, menu, true)
			"ashvale_overworld_reload": await _recover_overworld(h, menu)
	h._exit_test()


static func _play(h: Node, menu: Node, overworld_checkpoint: bool) -> void:
	h._assert(SaveManager.get_resumable_saves().is_empty(), "The run starts with a fresh profile")
	var seats := 3 if overworld_checkpoint else 4
	_button(menu, "New Campaign").pressed.emit()
	var plus: Button = menu.find_child("BtnPlus")
	for _seat in seats - 2: plus.pressed.emit()
	menu.start_button.pressed.emit()
	var creation: Node = await _scene(h, GameState.CHARACTER_CREATION)
	if creation == null: return
	for seat in seats:
		_button(creation.race_grid, "Dwarf").pressed.emit()
		creation.btn_next.pressed.emit()
		_button(creation.class_grid, "Fighter").pressed.emit()
		creation.btn_next.pressed.emit()
		creation._background_list.find_child("Background_soldier", true, false).pressed.emit()
		var abilities: OptionButton = creation._background_list.get_node("BackgroundAbilities")
		for index in range(1, abilities.item_count):
			if abilities.get_item_metadata(index) == {"STR": 2, "CON": 1}:
				_select(abilities, index)
				break
		_select(creation._background_list.get_node("BackgroundTool1"), 1)
		_select(creation._background_list.get_node("BackgroundEquipment"), 1)
		creation.btn_next.pressed.emit()
		creation._standard_method_button.pressed.emit()
		creation.btn_next.pressed.emit()
		for pair in [["FighterSkill1", "Acrobatics"], ["FighterSkill2", "Perception"]]:
			var selector: OptionButton = creation.equip_list.get_node(pair[0])
			for index in selector.item_count:
				if selector.get_item_metadata(index) == pair[1]: _select(selector, index)
		creation.btn_next.pressed.emit()
		h._assert(creation.current_step == creation.CreationStep.SUMMARY, "Seat %d completed normal creation" % (seat + 1))
		creation.btn_next.pressed.emit()
		await h.get_tree().process_frame
	var world: OverworldState = await _scene(h, GameState.OVERWORLD)
	if world == null: return
	var party := PartyManager.get_active_characters()
	h._assert(party.size() == seats and PartyManager.get_exploration_position() == Vector2i.ZERO and _levels().all(func(level): return level == 1), "%d fresh fighters start at Elderwick" % seats)
	var aldric: Character
	var inactive_gold := 0
	var inactive_level := 0
	if overworld_checkpoint:
		_set_aldric_active(world, true)
		aldric = PartyManager.get_companion_character(COMPANION)
		h._assert(PartyManager.get_active_characters().has(aldric), "The Camp Roster recruits Aldric into the free fourth slot")
		_set_aldric_active(world, false)
		h._assert(_aldric_is_dismissed(), "The Camp Roster dismisses Aldric with backpack room to spare")
		inactive_gold = aldric.inventory.gold
		inactive_level = aldric.level
	world.hud.btn_town.get_popup().id_pressed.emit(0)
	var shop: ShopUI
	for child in world.hud.get_children():
		if child is ShopUI: shop = child
	h._assert(shop != null, "The Elderwick General Store opens")
	if shop == null: return
	var club_index := shop.items_data.map(func(item): return item.id).find("club")
	h._assert(club_index >= 0, "The General Store sells clubs")
	if club_index < 0: return
	shop.item_list.select(club_index)
	shop.item_list.item_selected.emit(club_index)
	for index in party.size():
		_select(shop.player_selector, index)
		for _copy in Inventory.MAX_BACKPACK_SIZE - party[index].inventory.backpack.size():
			if shop.btn_buy.disabled: break
			shop.btn_buy.pressed.emit()
		h._assert(shop.btn_buy.disabled and party[index].inventory.backpack.size() == Inventory.MAX_BACKPACK_SIZE, "Seat %d fills its backpack through shop purchases" % (index + 1))
	shop.btn_close.pressed.emit()
	# Reproducible rolls for travel, generation and combat. All rolls still use the game RNG.
	_travel(world, Vector2i(1, 0))
	h._assert(PartyManager.get_exploration_position() == Vector2i(1, 0), "The party walks out of Elderwick on the overworld")
	_travel(world, NEARBY_HEX)
	h._assert(PartyManager.get_exploration_position() == NEARBY_HEX, "The party reaches the hex beside Ashvale")
	seed(22)
	world.hex_grid.hex_clicked.emit(ASHVALE_HEX)
	var dungeon: DungeonState = await _scene(h, GameState.DUNGEON)
	if dungeon == null: return
	h._assert(dungeon.dungeon_id == ASHVALE and _full() and _levels().all(func(level): return level == 2), "The party enters Ashvale with every active backpack full and earns the entrance milestone")
	var supply_gold := _gold()
	var approach: Array[Vector2i] = []
	for room in dungeon.rooms.values():
		if room.id > 0: approach.append(room.coord)
	h._assert(approach.size() == 4, "The generated Ashvale route reaches the boss through three intervening rooms")
	var baseline: Array
	for coord in approach:
		var boss: bool = coord == approach.back()
		if boss: baseline = _gold()
		var room: Room = dungeon.rooms[coord]
		dungeon.hex_grid.hex_clicked.emit(coord)
		await h.get_tree().process_frame
		if room.id == 2:
			var chest_gold := supply_gold.duplicate()
			chest_gold[0] += 100
			h._assert(room.type == Room.RoomType.LOOT and room.is_cleared and _gold() == chest_gold and _full(), "The generated chest pays its separate 100 GP without using backpack space")
		if dungeon.local_view != null:
			var view := dungeon.local_view
			dungeon.hex_grid.hex_clicked.emit(Vector2i(-1, 0))
			_select(view.objects, _metadata_index(view.objects, "door"))
			for _attempt in 16:
				if LocalRoomRules.get_object(view.state, "door").open: break
				_button(view.action_row, "Force open").pressed.emit()
			h._assert(LocalRoomRules.get_object(view.state, "door").open, "The party opens the locked temple door through room controls")
			dungeon.hex_grid.hex_clicked.emit(Vector2i(1, 0))
			view.encounter_button.pressed.emit()
			await h.get_tree().process_frame
		var dialog: EventDialog = GameManager.active_event_dialog
		if dialog != null:
			if dialog.btn_cancel.visible: dialog.btn_cancel.pressed.emit()
			else: dialog.btn_close.pressed.emit()
		if GameManager.current_state == GameState.COMBAT:
			if boss:
				h._assert(_full(), "Every backpack is still full when the Guardian encounter starts")
			dungeon = await _fight(h, boss)
			if dungeon == null: return
		if dungeon.local_view != null:
			_leave_antechamber(dungeon)
			await h.get_tree().process_frame

	var boss_room: Room = dungeon.rooms[approach.back()]
	h._assert(baseline == PENDING_GOLD.slice(0, seats), "The shop and generated chest account for the exact GP before the Guardian")
	_check_pending(h, dungeon, boss_room, baseline)
	h._assert(_full(), "Victory leaves every backpack full")
	h._assert(not SaveManager.get_save_block_reason().is_empty(), "The boss room is outside the allowed save checkpoint")
	dungeon.hex_grid.hex_clicked.emit(boss_room.coord)
	_check_pending(h, dungeon, boss_room, baseline)
	await _return_to_entrance(h, dungeon)
	h._assert(dungeon.party_position == Vector2i.ZERO and SaveManager.get_save_block_reason().is_empty(), "The party walks back to the allowed dungeon entrance checkpoint")
	if overworld_checkpoint:
		h._assert(_aldric_is_dismissed() and aldric.inventory.count_item("crown_fragment") == 0 and aldric.inventory.gold == inactive_gold and aldric.level == inactive_level, "The Guardian victory leaves dismissed Aldric's inventory, gold and level untouched")
		world = await _leave_for_overworld(h, dungeon)
		if world == null: return
		h._assert(GameManager.active_dungeon_state.is_empty() and PartyManager.get_exploration_position() == NEARBY_HEX and SaveManager.get_save_block_reason().is_empty(), "Leaving Ashvale returns to an allowed overworld checkpoint beside the ruins")
		world.hud.btn_save.pressed.emit()
		var saved := SaveManager._read_save("quicksave")
		var dormant: Dictionary = saved.get("campaign_ledger", {}).get("dungeon_snapshots", {}).get(ASHVALE, {})
		h._assert(SaveManager.is_save_resumable("quicksave") and saved.get("current_state") == GameState.OVERWORLD and saved.get("active_dungeon_state", {}).is_empty() and dormant.get("boss_defeated", false), "The overworld quicksave stores the pending Guardian defeat in the dormant Ashvale snapshot")
		return
	dungeon.hud.btn_save.pressed.emit()
	h._assert(SaveManager.is_save_resumable("quicksave"), "The entrance Save control writes a resumable quicksave with the reward pending")


static func _recover(h: Node, menu: Node) -> void:
	var dungeon: DungeonState = await _continue(h, menu, GameState.DUNGEON)
	if dungeon == null: return
	var rooms: Array = dungeon.rooms.values()
	var boss: Room = rooms.back()
	var baseline := _gold()
	h._assert(dungeon.dungeon_id == ASHVALE and dungeon.party_position == Vector2i.ZERO and _full(), "Continue restores the Ashvale entrance and all four full backpacks")
	_check_pending(h, dungeon, boss, PENDING_GOLD)
	dungeon.hex_grid.hex_clicked.emit(rooms[1].coord)
	var view := dungeon.local_view
	h._assert(view != null, "The recovered party can re-enter the antechamber to make room")
	if view == null: return
	_select(view.actors, 1)
	var recipient: Character = PartyManager.get_active_characters()[1]
	var index := -1
	for item_index in view.items.item_count:
		var copy := recipient.inventory.get_instance(str(view.items.get_item_metadata(item_index)))
		if copy.get("definition_id", "") == "club":
			index = item_index
			break
	h._assert(index >= 0, "The second fighter has a purchased club to put down")
	if index < 0: return
	_select(view.items, index)
	_button(view.panel, "Place").pressed.emit()
	h._assert(recipient.inventory.backpack.size() == Inventory.MAX_BACKPACK_SIZE - 1 and _gold() == baseline, "Placing one club frees exactly one slot without changing anyone's gold")
	# The first fighter is still standing on the antechamber exit.
	_select(view.actors, 0)
	_leave_antechamber(dungeon)
	await h.get_tree().process_frame
	h._assert(dungeon.local_view == null, "The party returns to the dungeon map after making room")
	await _walk_to_boss(h, dungeon)
	dungeon.hex_grid.hex_clicked.emit(boss.coord)
	var expected_gold := baseline.duplicate()
	expected_gold[1] += 100
	_check_paid(h, expected_gold)
	# An immediate retry and a trip back into the dungeon both use the same production controls.
	dungeon.hex_grid.hex_clicked.emit(boss.coord)
	_check_paid(h, expected_gold)
	var world: OverworldState = await _scene(h, GameState.OVERWORLD)
	if world == null: return
	world.hud.btn_end_turn.pressed.emit()
	_travel(world, NEARBY_HEX)
	world.hex_grid.hex_clicked.emit(ASHVALE_HEX)
	dungeon = await _scene(h, GameState.DUNGEON)
	if dungeon == null: return
	h._assert(dungeon.boss_defeated and (dungeon.rooms[boss.coord] as Room).is_cleared, "Re-entry keeps the Guardian defeated")
	_check_paid(h, expected_gold)
	await _return_to_entrance(h, dungeon)
	h._assert(dungeon.party_position == Vector2i.ZERO and SaveManager.get_save_block_reason().is_empty(), "The paid party walks back to the allowed entrance checkpoint")
	dungeon.hud.btn_save.pressed.emit()
	var saved := SaveManager._read_save("quicksave")
	h._assert(ASHVALE in saved.get("campaign_ledger", {}).get("cleared_dungeons", []), "The paid entrance quicksave records the clear")


static func _recover_overworld(h: Node, menu: Node) -> void:
	var world: OverworldState = await _continue(h, menu, GameState.OVERWORLD)
	if world == null: return
	var aldric := PartyManager.get_companion_character(COMPANION)
	var inactive_gold := aldric.inventory.gold
	var inactive_level := aldric.level
	var baseline := PENDING_GOLD.slice(0, 3)
	h._assert(_aldric_is_dismissed() and _full() and _levels() == [2, 2, 2], "Continue restores all three full fighters and keeps Aldric dismissed with a roomy backpack")
	h._assert(GameManager.active_dungeon_state.is_empty() and PartyManager.get_exploration_position() == NEARBY_HEX, "Continue restores the overworld position beside Ashvale")
	var dungeon := await _enter_ashvale(h, world)
	if dungeon == null: return
	var boss: Room = dungeon.rooms.values().back()
	h._assert(dungeon.party_position == Vector2i.ZERO, "Re-entry uses the stored Ashvale entrance")
	_check_pending(h, dungeon, boss, baseline)
	await _walk_to_boss(h, dungeon)
	dungeon.hex_grid.hex_clicked.emit(boss.coord)
	_check_pending(h, dungeon, boss, baseline)
	h._assert(aldric.inventory.count_item("crown_fragment") == 0 and aldric.inventory.gold == inactive_gold and aldric.level == inactive_level, "A dismissed companion's spare slots receive no fragment, gold or level")

	await _return_to_entrance(h, dungeon)
	world = await _leave_for_overworld(h, dungeon)
	if world == null: return
	_set_aldric_active(world, true)
	h._assert(PartyManager.get_companion_state(COMPANION) == "recruited" and PartyManager.get_active_characters().back() == aldric and _gold() == baseline + [inactive_gold], "Invite Back and Recruit restore Aldric as the fourth active recipient")
	dungeon = await _enter_ashvale(h, world)
	if dungeon == null: return
	await _walk_to_boss(h, dungeon)
	dungeon.hex_grid.hex_clicked.emit(boss.coord)
	var paid_gold := baseline + [inactive_gold + 100]
	_check_companion_paid(h, paid_gold, inactive_level + 1)
	dungeon.hex_grid.hex_clicked.emit(boss.coord)
	_check_companion_paid(h, paid_gold, inactive_level + 1)
	world = await _scene(h, GameState.OVERWORLD)
	if world == null: return
	h._assert(_objective_progress("(1/3)"), "Aldric's fragment contributes to the Crown objective while he is active")
	_set_aldric_active(world, false)
	h._assert(_aldric_is_dismissed() and _objective_progress("(0/3)") and aldric.inventory.count_item("crown_fragment") == 1, "Dismissing Aldric removes his fragment from the objective count while he keeps the item")
	_set_aldric_active(world, true)
	h._assert(_objective_progress("(1/3)"), "Re-recruiting Aldric restores the same fragment to the objective count")
	_check_companion_paid(h, paid_gold, inactive_level + 1)
	world.hud.btn_save.pressed.emit()
	var saved := SaveManager._read_save("quicksave")
	h._assert(saved.get("current_state") == GameState.OVERWORLD and ASHVALE in saved.get("campaign_ledger", {}).get("cleared_dungeons", []), "The paid clear is recorded by the overworld quicksave")


static func _continue(h: Node, menu: Node, state: GameManager.GameState) -> Node:
	var resume := _button(menu, "Continue")
	h._assert(resume != null and not resume.disabled, "The fresh Godot process offers Continue for the quicksave")
	if resume == null or resume.disabled: return null
	resume.pressed.emit()
	return await _scene(h, state)


static func _enter_ashvale(h: Node, world: OverworldState) -> DungeonState:
	world.hex_grid.hex_clicked.emit(ASHVALE_HEX)
	return await _scene(h, GameState.DUNGEON)


static func _leave_for_overworld(h: Node, dungeon: DungeonState) -> OverworldState:
	h._assert(not dungeon.exit_button.disabled, "The dungeon entrance offers Leave dungeon")
	if dungeon.exit_button.disabled: return null
	dungeon.exit_button.pressed.emit()
	var world: OverworldState = await _scene(h, GameState.OVERWORLD)
	if world != null:
		world.hud.btn_end_turn.pressed.emit()
		_travel(world, NEARBY_HEX)
	return world


static func _walk_to_boss(h: Node, dungeon: DungeonState) -> void:
	var route: Array = dungeon.rooms.values()
	var current: Room = dungeon.rooms[dungeon.party_position]
	for room in route.slice(current.id + 1):
		dungeon.hex_grid.hex_clicked.emit(room.coord)
		await h.get_tree().process_frame
		if dungeon.local_view != null:
			_leave_antechamber(dungeon)
			await h.get_tree().process_frame
	h._assert(dungeon.party_position == route.back().coord and dungeon.boss_defeated, "The walk to the defeated Guardian reaches the claim hex without combat")


static func _set_aldric_active(world: OverworldState, active: bool) -> void:
	world.hud.btn_companions.pressed.emit()
	var roster := world.hud.companion_panel
	if active:
		var invite: Button = roster.companion_controls[COMPANION].get("reconsider_button")
		if invite != null: invite.pressed.emit()
		roster.companion_controls[COMPANION].recruit_button.pressed.emit()
	else:
		roster.companion_controls[COMPANION].dismiss_button.pressed.emit()
	roster.close_button.pressed.emit()


static func _aldric_is_dismissed() -> bool:
	var aldric := PartyManager.get_companion_character(COMPANION)
	return aldric != null and PartyManager.get_companion_state(COMPANION) == "dismissed" and not PartyManager.get_active_characters().has(aldric) and aldric.inventory.backpack.size() < Inventory.MAX_BACKPACK_SIZE


static func _objective_progress(count: String) -> bool:
	var fragment_name := str(DataLoader.get_item("crown_fragment").get("name", ""))
	return GameManager.get_campaign_objectives().any(func(line): return line.contains(fragment_name) and line.ends_with(count))


static func _check_companion_paid(h: Node, gold: Array, aldric_level: int) -> void:
	h._assert(_gold() == gold and _fragments() == [0, 0, 0, 1], "Only active Aldric receives one fragment and exactly 100 GP")
	h._assert(_levels() == [3, 3, 3, aldric_level] and GameManager.cleared_dungeons.count(ASHVALE) == 1 and GameManager.completed_milestones.count("clear_dungeon_1") == 1, "The active roster gains one level each and records exactly one clear")


static func _fight(h: Node, boss: bool) -> DungeonState:
	var combat: CombatState = await _scene(h, GameState.COMBAT)
	if combat == null: return null
	if boss:
		h._assert(combat.monster_entities.size() == 1 and combat.monster_entities[0].name == "Ashvale Guardian" and combat.monster_entities[0].current_hp > 0, "The authored Ashvale Guardian begins alive at rolled HP %d" % combat.monster_entities[0].current_hp)
	var before := _gold()
	var result: BattleResultOverlay
	var attacked := false
	for _turn in 70:
		result = await _player_turn_or_result(h, combat)
		if result != null: break
		if combat.current_player_idx < 0: break
		var target: Dictionary = {}
		var actor := combat.active_character
		var origin: Vector2i = combat.player_entities[combat.current_player_idx].hex_position
		var distance := 999
		for enemy in combat.monster_entities:
			var gap := HexUtils.get_distance(origin, enemy.hex_position)
			if enemy.is_alive and gap < distance:
				target = enemy
				distance = gap
		if target.is_empty(): break
		var destination := origin
		for reachable in combat._player_reachable(origin, combat.remaining_speed, actor):
			var gap := HexUtils.get_distance(reachable, target.hex_position)
			if gap < distance:
				destination = reachable
				distance = gap
		if destination != origin:
			combat.hex_grid.hex_clicked.emit(destination)
			await _settle_input(h, combat)
		if distance == 1 and not combat.hud.btn_attack.disabled:
			combat.hud.btn_attack.pressed.emit()
			combat.hex_grid.hex_clicked.emit(target.hex_position)
			await _settle_input(h, combat)
			attacked = true
		if not combat._battle_ending:
			combat.hud.btn_end_turn.pressed.emit()
			await h.get_tree().process_frame
	var enemies := combat.monster_entities.map(func(enemy): return "%s %d/%d" % [enemy.name, enemy.current_hp, enemy.max_hp])
	h._assert(result != null and result._result == "victory" and attacked, "Normal Attack, movement and turn controls finish combat in victory (%s)" % ", ".join(enemies))
	if result == null or result._result != "victory": return null
	if boss:
		h._assert(_gold() == before and GameManager.defeated_monsters.has("wight"), "Combat records the Guardian defeat without paying the blocked clear reward")
	result._btn_continue.pressed.emit()
	return await _scene(h, GameState.DUNGEON)


static func _player_turn_or_result(h: Node, combat: CombatState) -> BattleResultOverlay:
	for _frame in 360:
		for child in combat.get_children():
			if child is BattleResultOverlay: return child
		if not combat._battle_ending and combat.active_combatant.get("is_player", false) and combat.current_player_idx >= 0 and not combat.hud.btn_end_turn.disabled:
			return null
		_answer_popup(combat.hud)
		await h.get_tree().process_frame
	h._assert(false, "Combat reached a player turn or an outcome")
	return null


static func _settle_input(h: Node, combat: CombatState) -> void:
	for _frame in 360:
		_answer_popup(combat.hud)
		await h.get_tree().process_frame
		if not combat.resolving_player_action: return
	h._assert(false, "The combat control settled its action")


static func _answer_popup(hud: CombatHUD) -> void:
	for child in hud.get_children():
		if child is PopupMenu and child.visible and child.item_count > 0:
			child.id_pressed.emit(child.get_item_id(0))


static func _check_pending(h: Node, dungeon: DungeonState, boss: Room, baseline: Array) -> void:
	h._assert(dungeon.boss_defeated and boss.is_cleared and dungeon.pending_combat_room_id == -1 and dungeon._clear_reward_pending(), "The boss stays defeated and the clear reward stays claimable")
	h._assert(GameManager.defeated_monsters.has("wight") and ASHVALE not in GameManager.cleared_dungeons and "clear_dungeon_1" not in GameManager.completed_milestones, "The defeat persists without a paid clear or milestone")
	h._assert(_fragments().all(func(count): return count == 0) and _gold() == baseline and _levels().all(func(level): return level == 2), "Refusal pays zero fragments, zero gold and zero levels")


static func _check_paid(h: Node, expected_gold: Array) -> void:
	h._assert(_fragments() == [0, 1, 0, 0] and _gold() == expected_gold, "Exactly one fragment and 100 GP belong to the only active member with room")
	h._assert(_levels() == [3, 3, 3, 3] and GameManager.cleared_dungeons.count(ASHVALE) == 1 and GameManager.completed_milestones.count("clear_dungeon_1") == 1, "Ashvale records one clear and grants one level to each party member")


static func _leave_antechamber(dungeon: DungeonState) -> void:
	var view := dungeon.local_view
	dungeon.hex_grid.hex_clicked.emit(Vector2i(-3, 0))
	_button(view.panel, "Room map").pressed.emit()


static func _return_to_entrance(h: Node, dungeon: DungeonState) -> void:
	var route: Array = dungeon.rooms.values()
	var current: Room = dungeon.rooms[dungeon.party_position]
	for index in range(current.id - 1, -1, -1):
		dungeon.hex_grid.hex_clicked.emit(route[index].coord)
		await h.get_tree().process_frame
		if dungeon.local_view != null:
			_leave_antechamber(dungeon)
			await h.get_tree().process_frame


static func _travel(world: OverworldState, coord: Vector2i) -> void:
	# The traveling merchant is a normal table roll with a harmless decline.
	for value in 1000:
		seed(value)
		if EventSystem.roll_event("forest_events").get("id") == "wandering_merchant":
			seed(value)
			break
	world.hex_grid.hex_clicked.emit(coord)
	var dialog: EventDialog = GameManager.active_event_dialog
	if dialog != null: dialog.btn_close.pressed.emit()
	for child in world.hud.get_children():
		if child is ShopUI and not child.is_queued_for_deletion(): child.btn_close.pressed.emit()


static func _scene(h: Node, state: GameManager.GameState) -> Node:
	for _step in 200:
		var current := h.get_tree().current_scene
		if current != null and current.scene_file_path == GameManager.STATE_SCENES[state] and not GameManager.is_transitioning():
			return current
		await h.get_tree().create_timer(0.025).timeout
	h._assert(false, "Expected production scene %s" % GameManager.STATE_SCENES[state])
	return null


static func _button(root: Node, label: String) -> Button:
	for button in root.find_children("*", "Button", true, false):
		if button.text == label and not button.is_queued_for_deletion(): return button
	return null


static func _select(control: OptionButton, index: int) -> void:
	control.select(index)
	control.item_selected.emit(index)


static func _metadata_index(control: OptionButton, value: String) -> int:
	for index in control.item_count:
		if control.get_item_metadata(index) == value: return index
	return -1


static func _full() -> bool:
	var party := PartyManager.get_active_characters()
	return not party.is_empty() and party.all(func(member): return member.inventory.backpack.size() == Inventory.MAX_BACKPACK_SIZE)


static func _levels() -> Array:
	return PartyManager.get_active_characters().map(func(member): return member.level)


static func _gold() -> Array:
	return PartyManager.get_active_characters().map(func(member): return member.inventory.gold)


static func _fragments() -> Array:
	return PartyManager.get_active_characters().map(func(member): return member.inventory.count_item("crown_fragment"))

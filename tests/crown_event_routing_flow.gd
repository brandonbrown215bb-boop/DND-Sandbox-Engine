class_name CrownEventRoutingFlow
extends RefCounted

const SLOT := "crown_event_routing"
const WORLD := "res://scenes/overworld.tscn"
const DUNGEON := "res://scenes/dungeon.tscn"
const COMBAT := "res://scenes/combat.tscn"


static func run(h: Node) -> void:
	h._enter_test("crown_event_routing_flow")
	await h.get_tree().process_frame
	h._setup_world()
	GameManager._reset_campaign_ledgers()
	GameManager.active_dungeon_state.clear()
	GameManager.game_in_progress = true
	GameManager.test_mode = false
	var alice: Character = PlayerManager.get_player(0).character
	var bob: Character = PlayerManager.get_player(1).character
	bob.darkvision = false
	bob.darkvision_feet = 0
	alice.inventory.gold = 200
	bob.inventory.gold = 200
	# Leave the harness alive while the real game replaces its current scenes.
	var world: OverworldState = load(WORLD).instantiate()
	h.get_tree().root.add_child(world)
	h.get_tree().current_scene = world
	await h.get_tree().process_frame
	h._assert(world.hud.btn_town.visible, "Elderwick exposes Town services on the starting tile")
	world.hud.btn_town.get_popup().id_pressed.emit(0)
	var shop := _shop(world)
	h._assert(shop != null and shop.btn_rest.visible, "Elderwick opens the native General Store")
	shop.btn_close.pressed.emit()
	await h.get_tree().process_frame

	_seed_event_roll("forest_events", "wandering_merchant")
	world._on_hex_clicked(Vector2i(1, 0))
	var dialog: EventDialog = GameManager.active_event_dialog
	h._assert(dialog != null and dialog.event.id == "wandering_merchant", "A wilderness arrival routes a weighted merchant event")
	dialog.btn_close.pressed.emit()
	shop = _shop(world)
	var expected := ["potion_healing", "torch", "rope", "antidote", "dagger"]
	h._assert(shop != null and not shop.btn_rest.visible and shop.items_data.size() == expected.size() and shop.items_data.all(func(item): return item.id in expected), "Merchant stocks precisely the authored items, including Rope and Torch")
	var potion_index := shop.items_data.map(func(item): return item.id).find("potion_healing")
	var before_potions := alice.inventory.count_item("potion_healing")
	shop._on_item_selected(potion_index)
	shop.btn_buy.pressed.emit()
	h._assert(alice.inventory.gold == 140 and alice.inventory.count_item("potion_healing") == before_potions + 1, "Merchant purchase transfers one exact item at the displayed 1.2× price")
	shop.btn_close.pressed.emit()
	await h.get_tree().process_frame

	# Both the table arrival and the Town menu can reach the same authored Board.
	_seed_event_roll("town_events", "quest_board")
	world._on_hex_clicked(Vector2i.ZERO)
	dialog = GameManager.active_event_dialog
	h._assert(dialog != null and dialog.event.id == "quest_board", "Returning to Elderwick rolls its weighted town table")
	var rumor_coord := Vector2i(0, -3)
	# Prior wilderness movement may have seen different tiles. This one is outside both sight circles.
	var rumor := world.hex_grid.get_tile(rumor_coord)
	h._assert(not rumor.is_revealed, "The rumor target starts outside ordinary sight")
	(dialog.choice_container.get_child(1) as Button).pressed.emit()
	dialog.btn_close.pressed.emit()
	h._assert(rumor.is_revealed and not rumor.is_visible and not GameManager.visited_overworld_locations.any(func(visit): return visit.coord == [0, -3]), "Rumors reveal the map without granting sight or visited-destination credit")
	await h.get_tree().process_frame

	var fairy := EventSystem.get_table_event("forest_events", "fairy_ring")
	world._trigger_event_ui(fairy)
	dialog = GameManager.active_event_dialog
	dialog.btn_close.pressed.emit()
	h._assert(dialog.event.id == "fairy_court" and dialog.choice_container.get_child_count() == 3, "The Fairy Ring opens its loaded child exactly once")
	(dialog.choice_container.get_child(1) as Button).pressed.emit()
	dialog.btn_close.pressed.emit()
	h._assert(PartyManager.get_exploration_position() == Vector2i.ZERO and GameManager.active_event_dialog == null, "Declining the Fairy Court leaves the party at the original map hex and closes the event")
	await h.get_tree().process_frame

	PlayerManager.active_player_index = 1
	while bob.inventory.backpack.size() < Inventory.MAX_BACKPACK_SIZE and bob.inventory.add_item("torch"):
		pass
	dialog = _choose_bounty(world)
	h._assert(dialog != null and SaveManager.get_save_block_reason().contains("event"), "The event cannot be saved while the bounty decision is open")
	dialog.btn_cancel.pressed.emit()
	h._assert(GameManager.current_state == GameManager.GameState.OVERWORLD and bob.inventory.gold == 200, "Cancel closes the bounty without combat or payment")
	await h.get_tree().process_frame

	dialog = _choose_bounty(world)
	dialog.btn_close.pressed.emit()
	var combat: CombatState = await _scene(h, COMBAT)
	h._assert(combat != null and combat.monster_entities.map(func(monster): return monster.monster_id) == ["goblin", "goblin", "goblin_chief"], "The bounty starts the exact three authored monsters")
	h._assert(bob.inventory.gold == 200 and not SaveManager.get_save_block_reason().is_empty(), "There is no bounty prepayment or combat checkpoint")
	var abandoned := GameManager.transition_context
	GameManager.exit_combat("fled")
	world = await _scene(h, WORLD)
	h._assert(bob.inventory.gold == 200 and GameManager.settle_event_combat(abandoned, "victory").is_empty(), "An abandoned child and its stale victory pay nothing")
	await _finish_fade(h)

	world.remaining_speed = 1.5
	world.has_moved_this_turn = true
	dialog = _choose_bounty(world)
	dialog.btn_close.pressed.emit()
	combat = await _scene(h, COMBAT)
	var encounter := GameManager.transition_context
	h._assert(GameManager.settle_event_combat(encounter.duplicate(), "victory").is_empty(), "An unrelated encounter cannot collect the bounty even with a copied payload")
	h._assert(LocalRoomCombat.room().is_empty(), "Opening combat turns leave a map encounter free of tactical room state")
	_win(combat)
	var overlay := _battle_overlay(combat)
	h._assert(bob.inventory.gold == 300 and alice.inventory.gold == 140 and overlay._subtitle.text.contains("100 GP"), "The accepting character receives exactly 100 GP on real victory with a full backpack")
	h._assert(GameManager.settle_event_combat(encounter, "victory").is_empty() and bob.inventory.gold == 300, "Repeated victory settlement pays nothing")
	overlay._btn_continue.pressed.emit()
	world = await _scene(h, WORLD)
	await _finish_fade(h)
	h._assert(PlayerManager.active_player_index == 1 and is_equal_approx(world.remaining_speed, 1.5), "Bounty return retains the exploration turn and paid movement")
	# An off-start safe checkpoint exposes position resets in the real load path.
	PartyManager.move_exploration_party(Vector2i(-1, 0))
	h._assert(SaveManager.save_game(SLOT) and SaveManager.load_game(SLOT), "Settled bounty and map rumors use the normal overworld save and load path")
	world = await _scene(h, WORLD, world)
	await _finish_fade(h)
	bob = PlayerManager.get_player(1).character
	h._assert(PlayerManager.active_player_index == 1 and PartyManager.get_exploration_position() == Vector2i(-1, 0) and bob.inventory.gold == 300 and world.hex_grid.get_tile(rumor_coord).is_revealed, "Reload retains position, paid gold and rumor fog without replay")

	await _check_dungeons(h)
	# A genuine new occurrence is still available after reload. Losing it pays zero.
	world = h.get_tree().current_scene
	PartyManager.move_exploration_party(Vector2i.ZERO)
	world._update_town_services()
	dialog = _choose_bounty(world)
	dialog.btn_close.pressed.emit()
	combat = await _scene(h, COMBAT)
	for member in PartyManager.get_active_characters():
		member.current_hp = 0
		member.is_alive = false
	combat._check_battle_end_conditions()
	h._assert(bob.inventory.gold == 300 and _battle_overlay(combat)._result == "defeat", "A defeated bounty encounter pays zero")
	var game_scene := h.get_tree().current_scene
	h.get_tree().current_scene = h
	game_scene.queue_free()
	GameManager.test_mode = true
	h._exit_test()


static func _check_dungeons(h: Node) -> void:
	var gloom_data: Dictionary = GameManager.active_campaign.dungeons.caverns_of_gloom
	var event_seed := 0
	for candidate in 1000:
		seed(candidate)
		var rooms := DungeonGenerator.generate_dungeon(gloom_data)
		if rooms.values().any(func(room): return room.id == 1 and room.event_id == "undead_ambush"):
			event_seed = candidate
			break
	seed(event_seed)
	GameManager.enter_dungeon("caverns_of_gloom")
	var dungeon: DungeonState = await _scene(h, DUNGEON)
	await _finish_fade(h)
	var event_room: Room = dungeon.rooms.values().filter(func(room): return room.id == 1)[0]
	h._assert(event_room.event_id == "undead_ambush" and Room.from_dict(event_room.to_dict()).event_id == event_room.event_id, "The declared dungeon table rolls a stored room event beyond the old Trapped Chest")
	dungeon._on_room_clicked(event_room.coord)
	var dialog: EventDialog = GameManager.active_event_dialog
	var ambush_rolls: Array[Dictionary] = []
	var record_ambush := func(receipt: Dictionary): ambush_rolls.append(receipt)
	Dice.dice_rolled.connect(record_ambush)
	dialog.btn_close.pressed.emit()
	var combat: CombatState = await _scene(h, COMBAT)
	Dice.dice_rolled.disconnect(record_ambush)
	h._assert(GameManager.transition_context.get("surprise", false) and combat.monster_entities.map(func(monster): return monster.monster_id) == ["skeleton", "skeleton", "zombie"], "Dungeon event combat preserves surprise and duplicate monsters")
	h._assert(ambush_rolls.filter(func(receipt): return receipt.get("type") == "disadvantage" and receipt.get("sides") == 20).size() == 2, "Surprise imposes disadvantage on both party initiative rolls")
	_win(combat)
	_battle_overlay(combat)._btn_continue.pressed.emit()
	dungeon = await _scene(h, DUNGEON)
	await _finish_fade(h)
	h._assert(dungeon.rooms[event_room.coord].is_cleared and dungeon.pending_combat_room_id == -1, "The exact dungeon event room clears on its child's victory")

	for dungeon_id in ["caverns_of_gloom", "ruins_of_ashvale"]:
		if not is_instance_valid(dungeon) or dungeon.dungeon_id != dungeon_id:
			GameManager.enter_dungeon(dungeon_id)
			dungeon = await _scene(h, DUNGEON)
			await _finish_fade(h)
		var boss: Room = dungeon.rooms.values().filter(func(room): return room.type == Room.RoomType.BOSS)[0]
		var definition: Dictionary = GameManager.active_campaign.dungeons[dungeon_id].boss
		var template := DataLoader.get_monster(definition.monster_id).duplicate(true)
		var rolls: Array[Dictionary] = []
		var record_roll := func(receipt: Dictionary): rolls.append(receipt)
		Dice.dice_rolled.connect(record_roll)
		dungeon.party_position = boss.coord
		dungeon._resolve_room_encounter(boss)
		combat = await _scene(h, COMBAT)
		Dice.dice_rolled.disconnect(record_roll)
		var monster: Dictionary = combat.monster_entities[0]
		h._assert(monster.name == definition.name and monster.monster_id == definition.monster_id and monster.attacks == template.attacks and DataLoader.get_monster(definition.monster_id) == template, "Boss spawns with its authored name and retains the original creature template")
		if dungeon_id == "caverns_of_gloom":
			var hp_roll: Array[Dictionary] = rolls.filter(func(receipt): return receipt.get("count") == 6 and receipt.get("sides") == 6)
			h._assert(hp_roll.size() == 1 and monster.max_hp == int(hp_roll[0].total) + 26 and monster.current_hp == monster.max_hp, "Chief Skullcrush receives exactly 20 HP above the 6d6 + 6 template roll")
		_win(combat)
		_battle_overlay(combat)._btn_continue.pressed.emit()
		dungeon = await _scene(h, DUNGEON)
		h._assert(dungeon.boss_defeated and dungeon_id in GameManager.cleared_dungeons, "Boss victory runs its real dungeon clear and reward path")
		await _scene(h, WORLD)
		await _finish_fade(h)


static func _seed_event_roll(table_id: String, event_id: String) -> void:
	for value in 1000:
		seed(value)
		if EventSystem.roll_event(table_id).get("id") == event_id:
			seed(value)
			return


static func _choose_bounty(world: OverworldState) -> EventDialog:
	world.hud.btn_town.get_popup().id_pressed.emit(1)
	var dialog: EventDialog = GameManager.active_event_dialog
	(dialog.choice_container.get_child(0) as Button).pressed.emit()
	return dialog


static func _scene(h: Node, scene_path: String, previous: Node = null) -> Node:
	for _step in 100:
		var current := h.get_tree().current_scene
		if current != null and current != previous and current.scene_file_path == scene_path:
			return current
		await h.get_tree().create_timer(0.05).timeout
	h._assert(false, "Expected the live scene %s" % scene_path)
	return null


static func _finish_fade(h: Node) -> void:
	while GameManager.is_transitioning():
		await h.get_tree().process_frame


static func _shop(world: OverworldState) -> ShopUI:
	for child in world.hud.get_children():
		if child is ShopUI and not child.is_queued_for_deletion():
			return child
	return null


static func _battle_overlay(combat: CombatState) -> BattleResultOverlay:
	for child in combat.get_children():
		if child is BattleResultOverlay:
			return child
	return null


static func _win(combat: CombatState) -> void:
	for monster in combat.monster_entities:
		monster.current_hp = 0
		monster.is_alive = false
	combat._check_battle_end_conditions()

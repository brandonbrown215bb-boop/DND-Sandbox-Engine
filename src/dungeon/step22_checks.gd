extends RefCounted
class_name Step22Checks

const DUNGEON := preload("res://scenes/dungeon.tscn")
const LOCK := "rest_benefit_lock:prayer_of_healing"


static func run(host: Node, check: Callable) -> void:
	var past_clock := GameManager.campaign_elapsed_seconds
	var past_campaign: Dictionary = GameManager.active_campaign
	var past_dungeon: Dictionary = GameManager.active_dungeon_state
	var past_ledger := SaveManager._serialize_campaign_ledger()
	var past_activity := ActivityHistory.prepare_snapshot(ActivityHistory.serialize())
	var past_state := GameManager.current_state
	var past_transition: Dictionary = GameManager.transition_context
	var past_in_progress := GameManager.game_in_progress
	var past_test_mode := GameManager.test_mode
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
	var cleric := _member("Step22 Cleric", "human", "cleric")
	var elf := _member("Step22 Elf", "elf", "fighter")
	elf.level_up()
	elf.level_up()
	cleric.feature_choices[cleric.get_spellcasting_feature_id()].append("prayer_of_healing")
	cleric.known_spells.append("prayer_of_healing")
	cleric.spell_slots = {"2": 2}
	elf.current_hp = 1
	elf.feature_uses["fighter_action_surge"] = 0
	elf.inventory.add_item("thieves_tools")
	elf.inventory.copies.sync(elf.inventory)
	var picks := str(elf.inventory.copies.backpack.back())
	var dungeon: DungeonState = DUNGEON.instantiate()
	host.add_child(dungeon)
	var side := Vector2i.ZERO
	for coord in dungeon.rooms:
		if dungeon.rooms[coord].positioned_trap: side = coord
	check.call(side != Vector2i.ZERO, "Step 22 generates a positioned side passage independently of the chest event")
	if side != Vector2i.ZERO:
		dungeon.hex_grid.hex_clicked.emit(side)
		var view := dungeon.local_view
		_prayer(view, cleric, elf, check)
		await _trap(dungeon, view, cleric, elf, picks, side, check)
		await _range_and_touch(dungeon, cleric, elf, side, check)
		var slot := "step22_controls_%d" % Time.get_ticks_usec()
		var saved := SaveManager.save_game(slot)
		check.call(saved and SaveManager.load_game(slot), "Step 22 real dungeon entrance checkpoint saves and reloads")
		if saved:
			var reloaded_elf: Character = PartyManager.characters.get(elf.character_id)
			var saved_room: Dictionary = GameManager.active_dungeon_state.get("local_rooms", {}).get(str(dungeon.rooms[side].id), {})
			var saved_trap := LocalRoomRules.get_object(saved_room, "pressure_plate")
			check.call(reloaded_elf != null and reloaded_elf.feature_uses.has(LOCK) and saved_trap.get("trap_state") == "disarmed" and LocalRoomSearchRules.known(saved_trap, reloaded_elf), "Step 22 reload restores recipient lock, trap disarm and observer discovery")
			if reloaded_elf != null:
				var reloaded_cleric: Character = PartyManager.characters.get(cleric.character_id)
				var session: Dictionary = RestRules.start_rest("long_rest", [reloaded_elf, reloaded_cleric]).active_rest
				RestRules.advance_rest(session, 14400, {"skip_campaign_time": true})
				check.call(not reloaded_elf.feature_uses.has(LOCK) and reloaded_cleric.feature_uses.has(LOCK), "Step 22 four-hour Elf Long Rest clears only its own Prayer lock")
				RestRules.interrupt_rest(session)
				check.call(reloaded_cleric.feature_uses.has(LOCK), "Step 22 interrupted Long Rest preserves the unfinished recipient lock")
				GameManager.current_state = GameManager.GameState.OVERWORLD
				GameManager.active_dungeon_state = {}
				var overworld_slot := slot + "_map"
				check.call(SaveManager.save_game(overworld_slot) and SaveManager.load_game(overworld_slot), "Step 22 saves and reloads the overworld checkpoint")
				reloaded_cleric = PartyManager.characters.get(cleric.character_id)
				check.call(reloaded_cleric.feature_uses.has(LOCK), "Step 22 overworld checkpoint retains the unfinished recipient lock")
				RestRules.complete_long_rest([reloaded_cleric], {"skip_campaign_time": true})
				check.call(not reloaded_cleric.feature_uses.has(LOCK), "Step 22 eight-hour Long Rest allows Prayer again")
	if dungeon.local_view != null: dungeon.local_view.stop()
	dungeon.queue_free()
	RestRules.reset_windows()
	PartyManager.reset()
	PlayerManager.reset()
	GameManager.campaign_elapsed_seconds = past_clock
	GameManager.active_campaign = past_campaign
	GameManager.active_dungeon_state = past_dungeon
	SaveManager._apply_campaign_ledger(past_ledger)
	ActivityHistory.apply_prepared_snapshot(past_activity)
	GameManager.current_state = past_state
	GameManager.transition_context = past_transition
	GameManager.game_in_progress = past_in_progress
	GameManager.test_mode = past_test_mode


static func _member(name: String, race: String, profession: String) -> Character:
	var index := PlayerManager.add_player(name)
	var member := Character.new()
	var scores := AbilityScores.new()
	for ability in AbilityScores.ABILITIES: scores.set_score(ability, 14)
	member.initialize(name, race, profession, scores)
	member.level_up()
	member.level_up()
	PlayerManager.set_player_character(index, member)
	PartyManager.register_player_character(index, member)
	return member


static func _button(parent: Node, label: String) -> Button:
	for node in parent.find_children("*", "Button", true, false):
		if not node is OptionButton and str(node.text).begins_with(label): return node
	return null


static func _press(parent: Node, label: String) -> bool:
	var button := _button(parent, label)
	if button == null or button.disabled: return false
	button.pressed.emit()
	return true


## Hit Dice are die buttons ("d10"); the dialog keeps each pool's first die.
static func _press_die(modal: Node, class_id: String) -> bool:
	var die: Button = modal.get_meta("spend_buttons", {}).get(class_id)
	if die == null or die.disabled: return false
	die.pressed.emit()
	return true


static func _select_actor(view: LocalRoomView, index: int) -> void:
	view.actors.select(index)
	view.actors.item_selected.emit(index)


static func _prayer(view: LocalRoomView, cleric: Character, elf: Character, check: Callable) -> void:
	var declaration := DataLoader.get_spell("prayer_of_healing")
	var marker := MaxHpSourceRules.apply(elf, {"id": "step22:sentinel", "kind": "reduction", "amount": 1, "cure_on": ["short_rest_completed"]}, "step22:sentinel")
	var before := GameManager.campaign_elapsed_seconds
	var self_choice := _button(view.action_row, cleric.character_name)
	var elf_choice := _button(view.action_row, elf.character_name)
	if self_choice == null or elf_choice == null or _button(view.action_row, "Start Prayer of Healing") == null:
		check.call(false, "Step 22 Prayer recipient and casting controls are present")
		return
	self_choice.button_pressed = true
	elf_choice.button_pressed = true
	_press(view.action_row, "Start Prayer of Healing")
	check.call(not RoomTimedCast.pending.is_empty() and int(cleric.spell_slots["2"]) == 1 and elf.current_hp == 1 and GameManager.campaign_elapsed_seconds == before, "Step 22 Prayer reserves one slot at start without healing or advancing time (%s)" % str(view.last_action_result))
	check.call(SaveManager.get_save_block_reason().contains("timed cast"), "Step 22 open cast blocks saves")
	_press(view.action_row, "Cancel Prayer of Healing")
	check.call(RoomTimedCast.pending.is_empty() and int(cleric.spell_slots["2"]) == 2 and elf.current_hp == 1, "Step 22 cancellation refunds exactly the captured slot")
	_button(view.action_row, cleric.character_name).button_pressed = true
	_button(view.action_row, elf.character_name).button_pressed = true
	_press(view.action_row, "Start Prayer of Healing")
	_press(view.action_row, "Finish Prayer of Healing")
	var healing := elf.current_hp - 1
	check.call(declaration.room_effect.healing_d8 == 2 and healing >= 2 and healing <= 16 and GameManager.campaign_elapsed_seconds - before == 600 and elf.feature_uses.has(LOCK) and cleric.feature_uses.has(LOCK), "Step 22 Prayer grants 2d8 healing and per-recipient locks at exactly ten minutes")
	check.call(bool(marker.get("applied", false)) and MaxHpSourceRules.sources(elf).has("step22:sentinel") and int(elf.feature_uses.get("fighter_action_surge", 0)) > 0, "Step 22 Prayer recharges Short Rest uses without the completed-rest event")
	var dice := HitDiceRules.remaining_pool(elf, "fighter")
	var modal := RestRules._active_hit_dice_modal
	check.call(modal != null and _press_die(modal, "fighter"), "Step 22 real Hit Dice button opens for the eligible injured recipient")
	if RestRules._active_hit_dice_modal != null: (RestRules._active_hit_dice_modal.get_meta("stop_button") as Button).pressed.emit()
	check.call(HitDiceRules.remaining_pool(elf, "fighter") == dice - 1 and GameManager.campaign_elapsed_seconds - before == 600, "Step 22 spending the offered die adds no rest time")
	var retry := _button(view.action_row, elf.character_name)
	check.call(retry != null and retry.disabled and LocalRoomSpellEffects.rest_target_error(declaration, elf).contains("Long Rest"), "Step 22 second casting refuses a recipient who has not Long Rested")


static func _trap(dungeon: DungeonState, view: LocalRoomView, cleric: Character, elf: Character, picks: String, side: Vector2i, check: Callable) -> void:
	var trap := LocalRoomRules.get_object(view.state, "pressure_plate")
	_select_actor(view, 1)
	elf.ability_scores.set_score("WIS", 40)
	_press(view.panel, "Search")
	dungeon.hex_grid.hex_clicked.emit(Vector2i(-1, 0))
	check.call(not LocalRoomSearchRules.known(trap, elf), "Step 22 Search in the wrong space cannot discover the trap")
	_press(view.panel, "Search")
	dungeon.hex_grid.hex_clicked.emit(Vector2i.ZERO)
	check.call(LocalRoomSearchRules.known(trap, elf) and not LocalRoomSearchRules.known(trap, cleric), "Step 22 exact Search discovers only for the acting observer")
	elf.current_hp = maxi(8, elf.current_hp)
	var hp := elf.current_hp
	dungeon.hex_grid.hex_clicked.emit(Vector2i(1, 0))
	check.call(elf.current_hp == hp - 4 and trap.trap_state == "fired", "Step 22 walking through the plate triggers once along the path (%s)" % str(view.last_action_result))
	elf.ability_scores.set_score("DEX", 1)
	_select_actor(view, 0)
	dungeon.hex_grid.hex_clicked.emit(Vector2i.ZERO)
	cleric.tool_proficiencies.append("thieves_tools")
	view.refresh()
	for index in view.help_choices.item_count:
		if view.help_choices.get_item_metadata(index).name == "thieves_tools": view.help_choices.select(index)
	view.help_recipients.select(1)
	_press(view.panel, "Help a check")
	check.call(elf.combat_check_help.size() == 1, "Step 22 room Help issues a tool token")
	_select_actor(view, 1)
	var before := GameManager.campaign_elapsed_seconds
	var low_seed := 0
	seed(low_seed)
	while maxi(randi_range(1, 20), randi_range(1, 20)) >= 15:
		low_seed += 1
		seed(low_seed)
	seed(low_seed)
	_press(view.action_row, "Disarm trap")
	check.call(trap.trap_state == "fired" and GameManager.campaign_elapsed_seconds == before + 6 and str(view.last_action_result.get("check", {}).get("tool_instance_id", "")) == picks, "Step 22 failed disarm uses the exact tool and spends one attempt")
	check.call(elf.combat_check_help.is_empty(), "Step 22 failed disarm consumes matching Help exactly once")
	cleric.tool_proficiencies.erase("thieves_tools")
	_select_actor(view, 0)
	dungeon.hex_grid.hex_clicked.emit(Vector2i(-3, 0))
	_select_actor(view, 1)
	dungeon.hex_grid.hex_clicked.emit(Vector2i(-3, 1))
	_press(view.panel, "Room map")
	await dungeon.get_tree().process_frame
	dungeon.hex_grid.hex_clicked.emit(side)
	view = dungeon.local_view
	check.call(trap.trap_state == "armed" and LocalRoomSearchRules.known(trap, elf), "Step 22 revisit rearms the fired plate and retains discovery")
	_select_actor(view, 1)
	elf.ability_scores.set_score("DEX", 40)
	dungeon.hex_grid.hex_clicked.emit(Vector2i(-1, 0))
	_press(view.action_row, "Disarm trap")
	check.call(trap.trap_state == "disarmed", "Step 22 successful disarm prevents the declared revisit reset")
	elf.ability_scores.set_score("WIS", 14)
	elf.ability_scores.set_score("DEX", 14)
	dungeon.hex_grid.hex_clicked.emit(Vector2i(-3, 1))
	_press(view.panel, "Room map")
	await dungeon.get_tree().process_frame
	dungeon.hex_grid.hex_clicked.emit(Vector2i.ZERO)


static func _range_and_touch(dungeon: DungeonState, cleric: Character, elf: Character, side: Vector2i, check: Callable) -> void:
	if dungeon.local_view != null: return
	var copy_spell := DataLoader.get_spell("prayer_of_healing").duplicate(true)
	copy_spell["id"] = "step22_prayer_copy"
	copy_spell["name"] = "Step22 Rehearsal"
	copy_spell.room_effect["lock"] = "step22_copy"
	DataLoader.spells[copy_spell.id] = copy_spell
	cleric.feature_choices[cleric.get_spellcasting_feature_id()].append(copy_spell.id)
	cleric.known_spells.append(copy_spell.id)
	dungeon.hex_grid.hex_clicked.emit(side)
	var view := dungeon.local_view
	var rehearsal := _button(view.action_row, "Start Step22 Rehearsal")
	if rehearsal == null:
		check.call(false, "Step 22 renamed Prayer appears in the room menu")
		return
	var recipe_row := rehearsal.get_parent()
	_button(recipe_row, cleric.character_name).button_pressed = true
	_button(recipe_row, elf.character_name).button_pressed = true
	var start := GameManager.campaign_elapsed_seconds
	var elf_hp := elf.current_hp
	_press(view.action_row, "Start Step22 Rehearsal")
	_select_actor(view, 1)
	for position in [Vector2i(2, 0), Vector2i(4, 0), Vector2i(-1, 0)]:
		dungeon.hex_grid.hex_clicked.emit(position)
	_select_actor(view, 0)
	_press(view.action_row, "Finish Step22 Rehearsal")
	check.call(cleric.feature_uses.has("rest_benefit_lock:step22_copy") and not elf.feature_uses.has("rest_benefit_lock:step22_copy") and elf.current_hp == elf_hp
		and GameManager.campaign_elapsed_seconds == start + 600, "Step 22 renamed Prayer completes for the caster, a recipient who left and returned is excluded")
	cleric.known_spells.erase(copy_spell.id)
	cleric.feature_choices[cleric.get_spellcasting_feature_id()].erase(copy_spell.id)
	DataLoader.spells.erase(copy_spell.id)

	var identify := DataLoader.get_spell("identify").duplicate(true)
	if LocalRoomSpellEffects.target_kind(identify) == "identify":
		cleric.known_spells.append("identify")
		cleric.features.append({"id": "step22:identify", "effects": [{"type": "always_prepared_spells", "spells": ["identify"], "ritual_allowed": true}]})
		cleric.inventory.add_item("pearl_100gp")
		cleric.inventory.unequip(Inventory.Slot.WEAPON)
		cleric.spell_slots["1"] = 1
		_select_actor(view, 1)
		dungeon.hex_grid.hex_clicked.emit(Vector2i(-2, 0))
		_select_actor(view, 0)
		var picker := view.action_row.find_child("IdentifyTargets", true, false) as OptionButton
		if picker != null: picker.select(1)
		_press(view.action_row, "Start Identify")
		var paid := int(cleric.spell_slots["1"]) == 0 and not RoomTimedCast.pending.is_empty()
		var attempt := str(view.last_action_result)
		var initial_positions := str(view.state.party_positions)
		_select_actor(view, 1)
		dungeon.hex_grid.hex_clicked.emit(Vector2i(1, 0))
		check.call(paid and RoomTimedCast.pending.is_empty() and int(cleric.spell_slots["1"]) == 1, "Step 22 breaking Identify Touch refunds the exact slot (%s at %s)" % [attempt, initial_positions])
		_select_actor(view, 1)
		dungeon.hex_grid.hex_clicked.emit(Vector2i(-2, 0))
		_select_actor(view, 0)
		picker = view.action_row.find_child("IdentifyTargets", true, false) as OptionButton
		if picker != null: picker.select(1)
		start = GameManager.campaign_elapsed_seconds
		_press(view.action_row, "Start Identify ritual")
		attempt = str(view.last_action_result)
		_press(view.action_row, "Finish Identify")
		check.call(GameManager.campaign_elapsed_seconds == start + 660 and int(cleric.spell_slots["1"]) == 1, "Step 22 Identify ritual holds Touch for its normal minute plus ten more and uses no slot (%s)" % attempt)
		cleric.known_spells.erase("identify")
		cleric.features.pop_back()
	else:
		check.call(false, "Step 22 loaded Identify has the timed room operation")
	_press(view.panel, "Room map")
	await dungeon.get_tree().process_frame
	dungeon.hex_grid.hex_clicked.emit(Vector2i.ZERO)

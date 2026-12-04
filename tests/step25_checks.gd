extends RefCounted

const BATTLE := preload("res://scenes/combat.tscn")
const DUNGEON := preload("res://scenes/dungeon.tscn")

class RulesBattle extends CombatState:
	func _ready() -> void:
		hud.turn_budget = turn_budget
		hex_grid.perception_participants = player_entities
		hud.action_selected.connect(_on_hud_action)
		hex_grid.hex_clicked.connect(_on_hex_clicked)


static func _answer(host: Node, hud: CombatHUD, item: String, confirmation: String = "", accept := true) -> void:
	for _frame in 90:
		await host.get_tree().process_frame
		if not is_instance_valid(hud): return
		for child in hud.get_children():
			if child.is_queued_for_deletion(): continue
			if child is PopupMenu and child.visible:
				for index in child.item_count:
					if not child.get_item_text(index).begins_with(item): continue
					child.id_pressed.emit(child.get_item_id(index))
					if confirmation.is_empty(): return
					break
			if child is ConfirmationDialog and child.visible and child.title == confirmation:
				if accept: child.confirmed.emit()
				else: child.canceled.emit()
				return


static func _reset_turn(battle: CombatState, owner: Character) -> void:
	CombatAction.active_turn_serial += 1
	battle.turn_budget.reset(owner, battle.player_entities)
	battle.hud.update_hud(owner, battle.tracker)


static func run(host: Node, check: Callable) -> void:
	var old_state := GameManager.current_state
	var old_test := GameManager.test_mode
	var old_context := GameManager.transition_context
	var old_turn := CombatAction.active_turn_serial
	GameManager.current_state = GameManager.GameState.COMBAT
	GameManager.transition_context = {}
	GameManager.test_mode = false
	await _combat(host, check)
	GameManager.test_mode = true
	await _room(host, check)
	GameManager.current_state = old_state
	GameManager.test_mode = old_test
	GameManager.transition_context = old_context
	CombatAction.active_turn_serial = old_turn


static func _combat(host: Node, check: Callable) -> void:
	var owner := Batch031Checks._character("remote_owner", 30)
	owner.class_id = "warlock"
	owner.level = 5
	check.call("gaze_of_two_minds" in WarlockRules.available_invocation_selections(owner), "CXM-38 level 5 Warlock can choose Gaze of Two Minds")
	owner.warlock_invocations.assign(["gaze_of_two_minds"])
	owner.features.clear()
	owner.features.append({"id": "fixture:remote_casts", "effects": [{"type": "always_prepared_spells",
		"spells": ["cure_wounds", "sacred_flame"], "ability": "CHA", "maximum_spell_level": 1}]})
	owner.spell_slots = {"1": 2}
	owner.inventory.add_item("component_pouch")
	owner.inventory.unequip(Inventory.Slot.WEAPON)
	owner.inventory.unequip(Inventory.Slot.BODY)
	FamiliarRules.create(owner, "owl", "find_familiar")
	var familiar := FamiliarRules.character(owner)
	var ally := Batch031Checks._character("remote_ally", 30)
	ally.character_name = "Scout"
	ally.current_hp = 10
	var battle: CombatState = BATTLE.instantiate()
	battle.set_script(RulesBattle)
	host.add_child(battle)
	for x in range(23):
		var tile := HexTile.new()
		tile.coord = Vector2i(x, 0)
		tile.is_visible = true
		tile.is_revealed = true
		battle.hex_grid.add_tile(tile)
	var grid := battle.hex_grid
	var barrier := grid.get_tile(Vector2i(2, 0))
	barrier.custom_properties.merge({"blocks_sight": true, "blocks_sound": true, "cover": "total"}, true)
	var caster_entry := {"character": owner, "hex_position": Vector2i.ZERO, "name": owner.character_name}
	var sensor_entry := {"character": familiar, "hex_position": Vector2i(20, 0), "name": familiar.character_name, "is_familiar": true, "familiar_owner": owner}
	var ally_entry := {"character": ally, "hex_position": Vector2i(21, 0), "name": ally.character_name}
	battle.player_entities.assign([caster_entry, sensor_entry, ally_entry])
	var target := {"id": "remote_dummy", "name": "Dummy", "hex_position": Vector2i(5, 0), "is_alive": true,
		"current_hp": 100, "max_hp": 100, "armor_class": 10, "ability_scores": {"DEX": 10}, "conditions": {"paralyzed": 1}}
	battle.monster_entities.append(target)
	battle.active_character = owner
	battle.current_player_idx = 0
	battle.active_combatant = {"id": "remote_owner", "is_player": true, "entity": owner}
	_reset_turn(battle, owner)
	CombatPerception.configure_ambient_light(grid, "dark")
	familiar.reaction_available = false
	await battle._on_hud_action("use_feature", {"feature": {"id": "familiar_senses"}})
	check.call(not battle.turn_budget.can_spend("bonus_action") and CombatPerception.has_required_sense(owner, ally, Vector2i.ZERO, ally_entry.hex_position, grid, "darkvision")
		and CombatPerception.can_hear_target(owner, ally, Vector2i.ZERO, ally_entry.hex_position, grid), "CXM-38 familiar shares Darkvision and hearing at exactly 100 feet through opposite-side viewpoint")
	familiar.reaction_available = true
	check.call(not FamiliarSpellDelivery.creature(owner, battle.player_entities, true, grid).is_empty(), "CXM-38 Touch delivery is available at the familiar's 100-foot limit")
	sensor_entry.hex_position = Vector2i(21, 0)
	check.call(not CombatPerception.can_see_target(owner, ally, Vector2i.ZERO, ally_entry.hex_position, grid)
		and owner.borrowed_senses.is_empty() and FamiliarSpellDelivery.creature(owner, battle.player_entities, true, grid).is_empty(), "CXM-38 105 feet ends the familiar link and prevents Touch delivery")
	sensor_entry.hex_position = Vector2i(4, 0)
	ally_entry.hex_position = Vector2i(5, 0)
	_reset_turn(battle, owner)
	familiar.feature_uses["plane"] = "ethereal"
	await battle._on_hud_action("use_feature", {"feature": {"id": "familiar_senses"}})
	check.call(battle.turn_budget.can_spend("bonus_action") and FamiliarSpellDelivery.creature(owner, battle.player_entities, false, grid).is_empty(), "CXM-38 familiar cannot share or deliver across planes")
	familiar.feature_uses.erase("plane")
	familiar.reaction_available = true
	CombatPerception.configure_ambient_light(grid, "bright")
	await battle._on_hud_action("use_feature", {"feature": {"id": "familiar_senses"}})
	var flame_payments := SpellPermissionRules.payment_choices(owner, "sacred_flame")
	check.call(not flame_payments.is_empty(), "CXM-38 fixture has a normal Sacred Flame permission")
	var flame: Dictionary = flame_payments[0] if not flame_payments.is_empty() else {}
	await battle._on_hud_action("cast_spell", {"spell": flame})
	check.call(battle.pending_action_type == "spell", "CXM-38 local Sacred Flame reaches target selection")
	await battle._on_hex_clicked(target.hex_position)
	check.call(battle.turn_budget.can_spend("magic_action") and target.current_hp == 100, "CXM-38 seeing a target through the familiar does not let Sacred Flame cast through the barrier")
	await battle._on_hud_action("cancel", {})
	target.hex_position = Vector2i(7, 0)
	_answer(host, battle.hud, "Level 1", "Touch delivery")
	var touch_payments := SpellPermissionRules.payment_choices(owner, "cure_wounds")
	check.call(not touch_payments.is_empty(), "CXM-38 fixture has a normal Cure Wounds payment")
	if not touch_payments.is_empty():
		await battle._on_hud_action("cast_spell", {"spell": touch_payments[0]})
		check.call(battle._pending_spell_origin() == sensor_entry.hex_position, "CXM-38 Touch targeting starts at the exact familiar across the barrier")
		familiar.reaction_available = false
		await battle._execute_player_spell(ally_entry.hex_position)
		check.call(owner.spell_slots["1"] == 2 and ally.current_hp == 10 and battle.turn_budget.can_spend("magic_action"), "CXM-38 a stale familiar Reaction cannot spend caster payment")
		familiar.reaction_available = true
		await battle._on_hex_clicked(ally_entry.hex_position)
		await battle._on_hex_clicked(ally_entry.hex_position)
		check.call(owner.spell_slots["1"] == 1 and ally.current_hp > 10 and not familiar.reaction_available and owner.reaction_available
			and not battle.turn_budget.can_spend("magic_action"), "CXM-38 real Touch delivery across the barrier spends one familiar Reaction and one caster spell payment (%s)" % battle.hud.log_text.text)
	BorrowedSenses.tick(owner, "start")
	check.call(owner.borrowed_senses.is_empty(), "CXM-38 familiar sharing expires at the start of the owner's next turn")
	_reset_turn(battle, owner)
	await battle._on_hud_action("use_feature", {"feature": {"id": "familiar_senses"}})
	await battle._on_hud_action("use_feature", {"feature": {"id": "familiar_dismiss"}})
	check.call(FamiliarRules.state(owner).get("pocket", false) and owner.borrowed_senses.is_empty(), "CXM-38 the real Dismiss control immediately cuts the familiar's senses")

	ally_entry.hex_position = Vector2i(1, 0)
	_reset_turn(battle, owner)
	FamiliarRules.forget(owner)
	battle._update_grid_entities()
	battle.hud.update_hud(owner, battle.tracker)
	battle.hud.btn_features.pressed.emit()
	var gaze_index := battle.hud.features_registered.find_custom(func(feature): return feature.get("id") == "gaze_of_two_minds")
	check.call(not battle.hud.btn_features.disabled and gaze_index >= 0, "CXM-38 Gaze alone enables and appears in the real Features menu")
	if gaze_index >= 0:
		_answer(host, battle.hud, ally.character_name, "Gaze of Two Minds", false)
		battle.hud.feature_list.item_selected.emit(gaze_index)
		while battle.resolving_player_action: await host.get_tree().process_frame
	check.call(owner.borrowed_senses.is_empty() and battle.turn_budget.can_spend("bonus_action"), "CXM-38 declining the Gaze consent prompt spends no Bonus Action")
	_answer(host, battle.hud, ally.character_name, "Gaze of Two Minds")
	await battle._on_hud_action("use_feature", {"feature": {"id": "gaze_of_two_minds"}})
	check.call(owner.borrowed_senses.has("gaze_of_two_minds") and not battle.turn_budget.can_spend("bonus_action"), "CXM-38 a willing creature touched through the HUD establishes Gaze")
	ally_entry.hex_position = Vector2i(13, 0)
	target.hex_position = Vector2i(14, 0)
	ally.darkvision_feet = 60
	CombatPerception.configure_ambient_light(grid, "dark")
	owner.add_condition("deafened", 2)
	check.call(CombatPerception.has_required_sense(owner, target, Vector2i.ZERO, target.hex_position, grid, "darkvision")
		and CombatPerception.can_hear_target(owner, target, Vector2i.ZERO, target.hex_position, grid),
		"CXM-38 Gaze uses the scout's Darkvision and hearing while the caster is deafened")
	owner.remove_condition("deafened")
	CombatPerception.configure_ambient_light(grid, "bright")
	check.call(BorrowedSenses.cast_origins(owner, grid).is_empty() and CombatPerception.can_see_target(owner, target, Vector2i.ZERO, target.hex_position, grid), "CXM-38 Gaze still lends sight at 65 feet but no alternate cast origin")
	ally_entry.hex_position = Vector2i(12, 0)
	_answer(host, battle.hud, "My space")
	await battle._on_hud_action("cast_spell", {"spell": flame})
	await battle._on_hex_clicked(target.hex_position)
	check.call(battle.turn_budget.can_spend("magic_action") and target.current_hp == 100, "CXM-38 Gaze grants sight but the caster's own origin still has a blocked spell path")
	await battle._on_hud_action("cancel", {})
	_answer(host, battle.hud, "Scout's space")
	await battle._on_hud_action("cast_spell", {"spell": flame})
	check.call(battle.pending_spell_data.has("_borrowed_origin") and battle._pending_spell_origin() == Vector2i(12, 0), "CXM-38 Gaze offers remote casting at exactly 60 feet (%s)" % battle.hud.log_text.text)
	ally_entry.hex_position = Vector2i(13, 0)
	await battle._execute_player_spell(target.hex_position)
	check.call(battle.turn_budget.can_spend("magic_action") and target.current_hp == 100, "CXM-38 a selected Gaze origin outside 60 feet refuses before payment")
	ally_entry.hex_position = Vector2i(12, 0)
	await battle._on_hex_clicked(target.hex_position)
	check.call(not battle.turn_budget.can_spend("magic_action") and target.current_hp < 100 and caster_entry.hex_position == Vector2i.ZERO,
		"CXM-38 the real cast uses the Gaze origin while the caster stays put (%s)" % battle.hud.log_text.text)
	BorrowedSenses.tick(owner, "end")
	_reset_turn(battle, owner)
	await battle._on_hud_action("use_feature", {"feature": {"id": "gaze_of_two_minds"}})
	BorrowedSenses.tick(owner, "end")
	check.call(owner.borrowed_senses.has("gaze_of_two_minds") and not battle.turn_budget.can_spend("bonus_action"), "CXM-38 upkeep pays a later Bonus Action and extends Gaze")
	BorrowedSenses.tick(owner, "end")
	check.call(owner.borrowed_senses.is_empty(), "CXM-38 Gaze expires at the end of the next unmaintained turn")
	BorrowedSenses.connect_actor(owner, "gaze_of_two_minds", ally, BorrowedSenses.feature(owner, "gaze_of_two_minds"))
	ally.feature_uses["plane"] = "ethereal"
	check.call(BorrowedSenses.cast_origins(owner, grid).is_empty() and not CombatPerception.can_see_target(owner, target, Vector2i.ZERO, target.hex_position, grid), "CXM-38 plane separation ends Gaze sight and remote casting")
	battle.queue_free()
	await host.get_tree().process_frame


static func _room(host: Node, check: Callable) -> void:
	var clock := GameManager.campaign_elapsed_seconds
	var campaign := GameManager.active_campaign
	var dungeon_state := GameManager.active_dungeon_state
	var ledger := SaveManager._serialize_campaign_ledger()
	var activity := ActivityHistory.prepare_snapshot(ActivityHistory.serialize())
	var in_progress := GameManager.game_in_progress
	PlayerManager.reset()
	PartyManager.reset()
	GameManager.current_state = GameManager.GameState.DUNGEON
	GameManager.game_in_progress = true
	GameManager.active_campaign = DataLoader.get_campaign("the_lost_crown")
	GameManager.active_dungeon_state = {}
	GameManager.transition_context = {"dungeon_id": "ruins_of_ashvale"}
	if "enter_dungeon_1" not in GameManager.completed_milestones: GameManager.completed_milestones.append("enter_dungeon_1")
	GameManager.campaign_elapsed_seconds = 0
	var wizard := Step22Checks._member("Sensor wizard", "human", "wizard")
	wizard.level_up()
	wizard.level_up()
	var ally := Step22Checks._member("Far listener", "human", "fighter")
	wizard.known_spells.append("clairvoyance")
	wizard.wizard_spellbook.append("clairvoyance")
	wizard.feature_choices.get_or_add(wizard.get_spellcasting_feature_id(), []).append("clairvoyance")
	wizard.spell_slots = {"3": 2}
	wizard.inventory.add_item("clairvoyance_glass_eye_100gp")
	wizard.inventory.unequip(Inventory.Slot.WEAPON)
	var dungeon: DungeonState = DUNGEON.instantiate()
	host.add_child(dungeon)
	for at in dungeon.rooms:
		if str(dungeon.rooms[at].id) != "1": continue
		dungeon.hex_grid.hex_clicked.emit(at)
		break
	check.call(dungeon.local_view != null, "CXM-38 Clairvoyance uses the authored room controls")
	if dungeon.local_view != null:
		_room_play(dungeon.local_view, wizard, ally, check)
		dungeon.local_view.stop()
	dungeon.queue_free()
	RoomTimedCast.cancel("test cleanup")
	RoomTimedCast.notices.clear()
	await host.get_tree().process_frame
	PlayerManager.reset()
	PartyManager.reset()
	GameManager.campaign_elapsed_seconds = clock
	GameManager.active_campaign = campaign
	GameManager.active_dungeon_state = dungeon_state
	GameManager.game_in_progress = in_progress
	SaveManager._apply_campaign_ledger(ledger)
	ActivityHistory.apply_prepared_snapshot(activity)


static func _room_play(view: LocalRoomView, wizard: Character, ally: Character, check: Callable) -> void:
	var room := view.state
	room.party_positions[wizard.character_id] = [-1, 0]
	room.party_positions[ally.character_id] = [2, 0]
	view.refresh()
	var ear := Step22Checks._button(view.action_row, "Clairvoyance (hear)")
	check.call(ear != null and ear.disabled, "CXM-38 the glass eye cannot start hearing mode")
	if not Step22Checks._press(view.action_row, "Clairvoyance (see)"): return
	view.click(Vector2i(1, 0))
	if is_instance_valid(view.exact_choice_menu) and view.exact_choice_menu.visible: view.exact_choice_menu.id_pressed.emit(0)
	check.call(not RoomTimedCast.pending.is_empty() and RoomTimedCast.pending.end - GameManager.campaign_elapsed_seconds == 600 and wizard.spell_slots["3"] == 1,
		"CXM-38 choosing a sensor immediately through a closed door starts the ten-minute cast and pays one slot (%s; clock %d)" % [view.last_action_result, GameManager.campaign_elapsed_seconds])
	Step22Checks._press(view.action_row, "Finish Clairvoyance")
	var grid := view.grid
	var origin := Vector2i(-1, 0)
	var destination := Vector2i(2, 0)
	var source := str(wizard.concentrating_on.get("effect_source", ""))
	check.call(not source.is_empty() and CombatPerception.can_see_target(wizard, ally, origin, destination, grid)
		and not CombatPerception.can_hear_target(wizard, ally, origin, destination, grid), "CXM-38 finished Clairvoyance borrows sight only through its fixed position")
	if source.is_empty(): return
	wizard.darkvision_feet = 60
	CombatPerception.configure_ambient_light(grid, "dark")
	check.call(not CombatPerception.can_see_target(wizard, ally, origin, destination, grid), "CXM-38 the fixed sensor does not project the caster's Darkvision into darkness")
	CombatPerception.configure_ambient_light(grid, "bright")
	var dto: Dictionary = JSON.parse_string(JSON.stringify(wizard.to_dict()))
	var saved_error := SpellEffects.saved_state_error(dto)
	check.call(saved_error.is_empty() and LocalRoomRules.coord(dto.spell_effects[source].remote_sensor.position) == Vector2i(1, 0),
		"CXM-38 save DTO keeps the exact concentration-owned position and sense (%s)" % saved_error)
	if saved_error.is_empty():
		var restored := Character.new()
		restored.from_dict(dto)
		check.call(CombatPerception.can_see_target(restored, ally, origin, destination, grid) and restored.spell_slots["3"] == 1,
			"CXM-38 rehydration restores the sight link without replaying payment")
	Step22Checks._press(view.action_row, "Switch Clairvoyance sense")
	var heard := CombatNoiseRules.room_listeners(room, [wizard, ally], grid, CombatNoiseRules.VERBAL_SOUND, destination, ally)
	check.call(not CombatPerception.can_see_target(wizard, ally, origin, destination, grid) and wizard.character_id in heard,
		"CXM-38 switch replaces only sensor sight with hearing actual sound across the closed barrier")
	wizard.feature_uses["plane"] = "ethereal"
	check.call(BorrowedSenses.fixed_viewpoint(wizard, grid).is_empty(), "CXM-38 fixed sensor cannot convey senses to another plane")
	wizard.feature_uses.erase("plane")
	wizard.features.append({"id": "fixture:second-sensor", "effects": [{"type": "borrowed_senses", "id": "parallel",
		"name": "Parallel view", "sensor_kind": "willing_touch", "senses": ["see"], "same_plane": true, "touch_range_feet": 5,
		"action_cost": "bonus_action", "upkeep_cost": "bonus_action", "expiry_phase": "end", "owner_boundaries": 2}]})
	BorrowedSenses.connect_actor(wizard, "parallel", ally, BorrowedSenses.feature(wizard, "parallel"))
	SpellEffects.end_concentration(wizard, [wizard, ally])
	check.call(CombatPerception.can_see_target(wizard, ally, origin, destination, grid) and not CombatPerception.can_hear_target(wizard, ally, origin, destination, grid),
		"CXM-38 ending Concentration removes only the fixed sensor's hearing, preserving the other source's sight")
	wizard.borrowed_senses.clear()
	wizard.inventory.add_item("clairvoyance_jeweled_horn_100gp")
	view.refresh()
	Step22Checks._press(view.action_row, "Clairvoyance (hear)")
	view.click(Vector2i(1, 0))
	if is_instance_valid(view.exact_choice_menu) and view.exact_choice_menu.visible: view.exact_choice_menu.id_pressed.emit(0)
	Step22Checks._press(view.action_row, "Finish Clairvoyance")
	check.call(CombatPerception.can_hear_target(wizard, ally, origin, destination, grid) and wizard.spell_slots["3"] == 0,
		"CXM-38 the jeweled horn starts in hearing mode")
	GameManager.advance_campaign_time(600)
	check.call(BorrowedSenses.fixed_viewpoint(wizard, grid).is_empty() and wizard.concentrating_on.is_empty(), "CXM-38 the fixed sensor expires after ten minutes")

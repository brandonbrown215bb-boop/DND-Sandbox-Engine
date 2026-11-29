## Production UI, tactical combat, local room, and fresh-process reload checks
## for the Crown Level 3-5 Companion Trio subclasses:
## - Cleric: life_domain (Life Domain Spells, Disciple of Life, Preserve Life)
## - Ranger: hunter (Hunter's Lore, Hunter's Prey: Colossus Slayer -> Short Rest swap -> Horde Breaker)
## - Rogue: thief (Fast Hands Bonus Action Wand + Bonus Action Sleight of Hand lockpick, Second-Story Work)
class_name CrownSubclassesControls
extends RefCounted

const SLOT := "crown_subclasses_party"
const PLAYER_SLOT := "crown_subclasses_players"
const IDS := "user://crown_subclasses_ids.json"


static func _pick_popup(h: Node, hud: Node, prefix: String) -> bool:
	for _frame in 120:
		for child in hud.get_children():
			if child is PopupMenu and not child.is_queued_for_deletion():
				var menu: PopupMenu = child
				for index in menu.item_count:
					if menu.get_item_text(index).begins_with(prefix):
						menu.id_pressed.emit(menu.get_item_id(index))
						await h.get_tree().process_frame
						return true
		await h.get_tree().process_frame
	return false


static func _find_sheet_button(root: Node, label_prefix: String) -> Button:
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		if node is Button and (node as Button).text.begins_with(label_prefix):
			return node as Button
		stack.append_array(node.get_children())
	return null


static func _find_sheet_label_row(root: Node, label_prefix: String) -> HBoxContainer:
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		if node is Label and (node as Label).text.begins_with(label_prefix) and node.get_parent() is HBoxContainer:
			return node.get_parent() as HBoxContainer
		stack.append_array(node.get_children())
	return null


static func run(h: Node) -> void:
	h._enter_test("crown_subclasses_flow")
	h._setup_world()
	PlayerManager.reset()
	PartyManager.reset()
	GameManager.active_campaign = DataLoader.get_campaign("the_lost_crown").duplicate(true)

	# Three player seats representing the three Crown subclass archetypes + recruited Crown companion Aldric.
	var cleric: Character = h._fresh_char("Brother Aldric", "human", "cleric", {"STR": 12, "DEX": 12, "CON": 14, "INT": 10, "WIS": 16, "CHA": 12})
	var ranger: Character = h._fresh_char("Mira Stalker", "human", "ranger", {"STR": 12, "DEX": 16, "CON": 14, "INT": 10, "WIS": 14, "CHA": 10})
	var rogue: Character = h._fresh_char("Rowan Quick", "human", "rogue", {"STR": 10, "DEX": 18, "CON": 14, "INT": 12, "WIS": 12, "CHA": 10})
	PlayerManager.reset()
	PartyManager.reset()
	PlayerManager.add_player("Cleric Seat")
	PlayerManager.add_player("Ranger Seat")
	PlayerManager.add_player("Rogue Seat")
	PlayerManager.get_player(0)["character"] = cleric
	PlayerManager.get_player(1)["character"] = ranger
	PlayerManager.get_player(2)["character"] = rogue
	PartyManager.sync_from_player_manager()

	# Also recruit Crown's authored companion Mira into the open slot to prove companion leveling to 3.
	PartyManager.initialize_campaign_companions(GameManager.active_campaign.get("companions", {}))
	PartyManager.recruit_companion("mira")
	var companion_mira: Character = PartyManager.get_companion_character("mira")
	while cleric.level < 5:
		cleric.level_up()
	while ranger.level < 3:
		ranger.level_up()
	while rogue.level < 3:
		rogue.level_up()
	if companion_mira != null:
		while companion_mira.level < 3:
			companion_mira.level_up()

	h._assert(
		cleric.subclass_id == "life_domain"
		and "cure_wounds" in cleric.known_spells
		and "mass_healing_word" in cleric.known_spells
		and "revivify" in cleric.known_spells
		and ranger.subclass_id == "hunter"
		and rogue.subclass_id == "thief"
		and (companion_mira != null and companion_mira.subclass_id == "hunter"),
		"Crown subclasses auto-select at level 3 for player seats and recruited Crown companions"
	)

	# Equip gear & spell components.
	if not cleric.inventory.has_item("holy_symbol"):
		cleric.inventory.add_item("holy_symbol")
	if "healing_word" not in cleric.known_spells:
		var c_picks: Array = cleric.feature_choices.get("cleric_spellcasting", []).duplicate()
		c_picks.append("healing_word")
		cleric.feature_choices["cleric_spellcasting"] = c_picks
		cleric.refresh_spell_selection_from_choices()
	h._ready_spell_components(cleric)
	h._ready_spell_components(ranger)
	ranger.inventory.unequip(Inventory.Slot.SHIELD)
	ranger.inventory.unequip(Inventory.Slot.WEAPON)
	ranger.inventory.add_item("longbow")
	ranger.inventory.equip(Inventory.Slot.WEAPON, "longbow")
	for _arrow in 10:
		ranger.inventory.add_item("arrows")
	if "Sleight of Hand" not in rogue.skill_proficiencies:
		rogue.skill_proficiencies.append("Sleight of Hand")
	if not rogue.inventory.has_item("thieves_tools"):
		rogue.inventory.add_item("thieves_tools")
	rogue.inventory.add_item("wand_of_magic_missiles")
	var wand_instance_id: String = str(rogue.inventory.copies.backpack[-1])
	rogue.inventory.equip_instance(Inventory.Slot.HANDS, wand_instance_id)

	# Choose Colossus Slayer on the real CharacterSheet UI; confirm rest-gated replacement is hidden before a rest.
	GameManager.current_state = GameManager.GameState.OVERWORLD
	GameManager.game_in_progress = true
	GameManager.active_dungeon_state.clear()
	# Let the harness finish entering the tree before the sheet adds its layer.
	await h.get_tree().process_frame
	CharacterSheet.show_sheet(ranger)
	await h.get_tree().process_frame
	var choose_prey_btn: Button = _find_sheet_button(CharacterSheet._content, "Hunter's Prey: choose an option")
	h._assert(choose_prey_btn != null, "CharacterSheet renders Hunter's Prey option chooser at level 3")
	if choose_prey_btn != null:
		var prey_row: Node = choose_prey_btn.get_parent()
		for child in prey_row.get_children():
			if child is OptionButton:
				var sel: OptionButton = child
				for idx in sel.item_count:
					if str(sel.get_item_metadata(idx)) == "colossus_slayer":
						sel.select(idx)
						sel.item_selected.emit(idx)
						break
		choose_prey_btn.pressed.emit()
		await h.get_tree().process_frame
	h._assert(
		ranger.feature_choices.get("hunter_hunters_prey", []) == ["colossus_slayer"]
		and _find_sheet_label_row(CharacterSheet._content, "Hunter's Prey: replace") == null,
		"CharacterSheet records Colossus Slayer and hides Hunter's Prey replacement until a rest finishes"
	)
	CharacterSheet.close_sheet()

	# Build a local tactical room with a locked chest for Fast Hands + combat monsters.
	var cells: Array = []
	for q in range(-1, 5):
		for r in range(-1, 4):
			cells.append([q, r])
	var room_def := {
		"id": "crown_subclass_arena",
		"name": "Vault Antechamber",
		"cells": cells,
		"walls": [],
		"exits": [],
		"party_spawns": [[0, 0], [0, 1], [2, 0]],
		"monster_spawns": [[1, 0], [1, 1]],
		"encounter_monsters": ["goblin", "goblin"],
		"objects": [
			{
				"id": "vault_chest",
				"name": "Iron Strongbox",
				"kind": "container",
				"position": [2, 1],
				"open": false,
				"lockable": true,
				"locked": true,
				"lock_dc": 5,
				"hp": 20,
				"max_hp": 20,
				"ac": 15,
				"contents": [],
			}
		],
	}
	var bound_room: Dictionary = LocalRoomRules.create(room_def, [cleric, ranger, rogue])
	GameManager.transition_context = {"terrain": "dungeon", "monster_ids": ["goblin", "goblin"], "local_room": bound_room}
	var combat: Node = await h._spawn_scene("res://scenes/combat.tscn", 0.5)
	combat.player_entities[0]["hex_position"] = Vector2i(0, 0)
	combat.player_entities[1]["hex_position"] = Vector2i(0, 1)
	combat.player_entities[2]["hex_position"] = Vector2i(2, 0)
	var mob_a: Dictionary = combat.monster_entities[0]
	var mob_b: Dictionary = combat.monster_entities[1]
	mob_a["hex_position"] = Vector2i(1, 0)
	mob_a["max_hp"] = 50
	mob_a["current_hp"] = 50
	mob_a["armor_class"] = 5
	mob_a["damage_resistances"] = ["cold"]
	mob_a["damage_vulnerabilities"] = ["fire"]
	mob_b["hex_position"] = Vector2i(1, 1)
	mob_b["max_hp"] = 50
	mob_b["current_hp"] = 50
	mob_b["armor_class"] = 5
	combat._update_grid_entities()

	# 1) Life Cleric: Preserve Life interactive popup + Disciple of Life slot cast.
	ranger.max_hp = 28
	ranger.current_hp = 4
	cleric.feature_uses["cleric_channel_divinity"] = 1
	h._p_focus(combat, cleric)
	combat._reset_turn_action_economy()
	combat.hud.update_hud(cleric, combat.tracker)
	GameManager.test_mode = false
	var pl_feat: Dictionary = cleric.get_feature("life_domain_preserve_life")
	combat._on_hud_action("use_feature", {"feature": pl_feat})
	# Preserve Life runs through the shared allocation menus.
	h._assert(await _pick_popup(h, combat.hud, "Mira Stalker (4/28 HP, 0 allocated, up to 10)"), "Preserve Life allocation lists only the Bloodied ally, capped at half max HP")
	h._assert(await _pick_popup(h, combat.hud, "10"), "Preserve Life allocation offers up to the 10 HP cap")
	# The pool (25) isn't used up, so the allocation asks for confirmation before resolving.
	h._assert(await _pick_popup(h, combat.hud, "Confirm allocation (10 of 25)"), "Preserve Life asks to confirm a partial allocation")
	for _f in 6:
		await h.get_tree().process_frame
	GameManager.test_mode = true
	h._assert(
		ranger.current_hp == 14
		and int(cleric.feature_uses.get("cleric_channel_divinity", -1)) == 0
		and not combat.turn_budget.can_spend("magic_action"),
		"Preserve Life restores Mira to 14/28 (half max HP), spends 1 Channel Divinity, and spends Magic action"
	)

	# Disciple of Life on live HUD Healing Word (Lv 1 slot -> minimum heal is 1 + WIS(3) + DoL(3) = 7).
	combat._reset_turn_action_economy()
	combat.hud.update_hud(cleric, combat.tracker)
	var hw_entry: Dictionary = h._menu_spell(combat, "healing_word")
	combat._on_hud_action("cast_spell", {"spell": hw_entry})
	await combat._on_hex_clicked(Vector2i(0, 1))
	h._assert(ranger.current_hp >= 21, "Disciple of Life adds +3 HP to Cleric's slot-cast Healing Word in combat")

	# 2) Hunter Ranger: Hunter's Mark -> Hunter's Lore + Colossus Slayer (0 on full HP, +1d8 on wounded).
	h._p_focus(combat, ranger)
	combat._reset_turn_action_economy()
	CombatAction.advance_combat_turn(ranger, 1)
	combat.hud.update_hud(ranger, combat.tracker)
	# SC-20: cast the real Hunter's Mark from the spell menu (Bonus Action) and click the target.
	var mark_entry: Dictionary = h._menu_spell(combat, "hunters_mark")
	h._assert(not mark_entry.is_empty(), "The Hunter's spell menu offers Hunter's Mark")
	combat._on_hud_action("cast_spell", {"spell": mark_entry})
	await combat._on_hex_clicked(Vector2i(1, 0))
	var lore_read: Dictionary = CombatAction.revealed_target_traits(ranger, mob_a)
	h._assert(CombatAction.has_condition(mob_a, "hunters_mark") and not combat.turn_budget.bonus_action_available and combat.turn_budget.action_available and bool(lore_read.get("known", false)) and lore_read.get("damage_resistances", []) == ["cold"] and lore_read.get("damage_vulnerabilities", []) == ["fire"], "Casting Hunter's Mark in combat spends the Bonus Action, keeps the Action and reveals the target's resistances and vulnerabilities through Hunter's Lore (%s)" % combat.hud.log_text.text.right(300))

	FighterChecks._seed_die(20, 15)
	var first_log_start: int = combat.hud.log_text.text.length()
	combat._on_hud_action("attack", {})
	await combat._on_hex_clicked(Vector2i(1, 0))
	var first_log: String = combat.hud.log_text.text.substr(first_log_start)
	var ledger_first: Dictionary = ActivityHistory.get_records().back() if not ActivityHistory.get_records().is_empty() else {}
	var first_attacks: Array = ledger_first.get("payload", {}).get("sections", {}).get("attacks", [])
	h._assert(int(mob_a.get("current_hp", 50)) < 50 and not first_attacks.is_empty() and not first_log.contains("extra piercing damage"), "First hit on a full-HP target deals weapon damage without Colossus Slayer")

	CombatAction.advance_combat_turn(ranger, 2)
	combat._reset_turn_action_economy()
	FighterChecks._seed_die(20, 15)
	var second_log_start: int = combat.hud.log_text.text.length()
	combat._on_hud_action("attack", {})
	await combat._on_hex_clicked(Vector2i(1, 0))
	var second_log: String = combat.hud.log_text.text.substr(second_log_start)
	var ledger_second: Dictionary = ActivityHistory.get_records().back() if not ActivityHistory.get_records().is_empty() else {}
	var second_attacks: Array = ledger_second.get("payload", {}).get("sections", {}).get("attacks", [])
	h._assert(not second_attacks.is_empty() and second_log.count("extra piercing damage") == 1, "Second-turn hit on wounded target triggers Colossus Slayer 1d8 piercing rider (log=%s)" % second_log)
	var has_mark_packet := func(attacks: Array) -> bool:
		return attacks.any(func(a): return a.get("damage_components", []).any(func(c): return str(c.get("label", "")) == "Hunter's Mark" and str(c.get("type", "")) == "force" and int(c.get("value", 0)) >= 1))
	h._assert(has_mark_packet.call(first_attacks) and has_mark_packet.call(second_attacks), "Each real hit on the marked target carries a Hunter's Mark Force packet")

	# SC-20 retarget: the marked target drops; on a later turn the Features menu moves the mark.
	h._p_focus(combat, ranger)
	combat._reset_turn_action_economy()
	combat.hud._show_feature_selection()
	var early_move: bool = combat.hud.features_registered.any(func(f): return str(f.get("id", "")) == "spell_retarget")
	h._assert(not early_move, "Move Hunter's Mark is not offered while the target still has Hit Points")
	CombatAction.resolve_damage(mob_a, 999, "fire", {}, false, false, ranger)
	combat._update_grid_entities()
	CombatAction.advance_combat_turn(ranger, 3)
	combat._reset_turn_action_economy()
	combat.hud.update_hud(ranger, combat.tracker)
	combat.hud._show_feature_selection()
	var move_index := -1
	for index in combat.hud.features_registered.size():
		if str(combat.hud.features_registered[index].get("id", "")) == "spell_retarget": move_index = index
	h._assert(move_index >= 0 and str(ranger.concentrating_on.get("spell_id", "")) == "hunters_mark", "After the marked target drops, Concentration holds and the Features menu offers Move Hunter's Mark (Bonus Action) (hp=%s conc=%s)" % [str(mob_a.get("current_hp")), str(ranger.concentrating_on.get("spell_id", ""))])
	if move_index >= 0:
		await combat.hud._on_feature_selected(move_index)
		var move_log_start: int = combat.hud.log_text.text.length()
		await combat._on_hex_clicked(Vector2i(1, 1))
		var move_log: String = combat.hud.log_text.text.substr(move_log_start)
		h._assert(CombatAction.has_condition(mob_b, "hunters_mark") and not combat.turn_budget.bonus_action_available and combat.turn_budget.action_available and move_log.contains("moves Hunter's Mark") and move_log.contains("Hunter's Lore") and ranger.concentrating_on.get("targets", []).size() == 1, "Clicking a seen creature moves the mark for the Bonus Action, keeps the Action and reports Hunter's Lore (log=%s)" % move_log)

	# 3) Thief Rogue: Fast Hands Bonus Action Wand of Magic Missiles + Fast Hands Bonus Action lockpick.
	h._p_focus(combat, rogue)
	combat._reset_turn_action_economy()
	combat.hud.update_hud(rogue, combat.tracker)
	combat.hud._show_feature_selection()
	var wand_bonus_idx := -1
	for idx in combat.hud.features_registered.size():
		var entry: Dictionary = combat.hud.features_registered[idx]
		if str(entry.get("id", "")) == "magic_item_activate" and int(entry.get("charges", 0)) == 1 and str(entry.get("cost", "")) == "bonus_action":
			wand_bonus_idx = idx
			break
	h._assert(wand_bonus_idx >= 0 and not combat.hud.feature_list.is_item_disabled(wand_bonus_idx), "Thief HUD feature menu offers Bonus Action Wand of Magic Missiles via Fast Hands")
	var mob_b_hp_before: int = int(mob_b.get("current_hp", 50))
	await combat.hud._on_feature_selected(wand_bonus_idx)
	await combat._execute_player_spell(Vector2i(1, 1))
	h._assert(
		int(mob_b.get("current_hp", 50)) < mob_b_hp_before
		and not combat.turn_budget.bonus_action_available
		and combat.turn_budget.action_available,
		"Thief Fast Hands activates Wand of Magic Missiles as a Bonus Action while keeping the Rogue's Action available (hp %d->%s bonus=%s action=%s pending=%s)" % [mob_b_hp_before, str(mob_b.get("current_hp")), str(combat.turn_budget.bonus_action_available), str(combat.turn_budget.action_available), str(combat.pending_action_type)]
	)

	# Fast Hands Bonus Action Sleight of Hand lockpick on Iron Strongbox at (2, 1).
	combat._reset_turn_action_economy()
	combat.hud.update_hud(rogue, combat.tracker)
	FighterChecks._seed_die(20, 18)
	# Fast Hands adds a Bonus Action variant of Utilize to the ordinary Actions menu.
	combat.hud._show_ordinary_actions()
	h._assert(await _pick_popup(h, combat.hud, "Utilize a room object (Bonus Action)"), "Thief Actions menu offers Utilize as a Bonus Action via Fast Hands")
	await h.get_tree().process_frame
	combat._on_hex_clicked(Vector2i(2, 1))
	h._assert(await _pick_popup(h, combat.hud, "Pick Lock"), "Fast Hands Utilize popup offers Pick lock on adjacent locked chest")
	for _f in 6:
		await h.get_tree().process_frame
	var chest_obj: Dictionary = LocalRoomRules.get_object(bound_room, "vault_chest")
	h._assert(
		not bool(chest_obj.get("locked", true))
		and not combat.turn_budget.bonus_action_available
		and combat.turn_budget.action_available,
		"Thief Fast Hands picks the locked chest as a Bonus Action while leaving Action unspent"
	)
	h._teardown_scene(combat)
	GameManager.transition_context.erase("local_room")
	await h.get_tree().process_frame

	# 4) Short Rest -> swap Colossus Slayer to Horde Breaker on CharacterSheet -> Combat #2 Horde Breaker on MISS!
	ranger.short_rest()
	GameManager.current_state = GameManager.GameState.OVERWORLD
	CharacterSheet.show_sheet(ranger)
	await h.get_tree().process_frame
	var replace_row: HBoxContainer = _find_sheet_label_row(CharacterSheet._content, "Hunter's Prey: replace Colossus Slayer with")
	h._assert(replace_row != null, "After finishing a Short Rest, CharacterSheet offers Hunter's Prey replacement")
	if replace_row != null:
		for child in replace_row.get_children():
			if child is Button and (child as Button).text == "Replace":
				(child as Button).pressed.emit()
				break
		await h.get_tree().process_frame
	h._assert(
		ranger.feature_choices.get("hunter_hunters_prey", []) == ["horde_breaker"]
		and _find_sheet_label_row(CharacterSheet._content, "Hunter's Prey: replace") == null,
		"CharacterSheet swaps Colossus Slayer to Horde Breaker and consumes the Short Rest swap allowance"
	)
	CharacterSheet.close_sheet()

	GameManager.transition_context = {"terrain": "plains", "monster_ids": ["goblin", "goblin"]}
	var combat2: Node = await h._spawn_scene("res://scenes/combat.tscn", 0.5)
	combat2.player_entities[0]["hex_position"] = Vector2i(-2, 0)
	combat2.player_entities[1]["hex_position"] = Vector2i(0, 0)
	combat2.player_entities[2]["hex_position"] = Vector2i(-2, 1)
	var hb_miss_target: Dictionary = combat2.monster_entities[0]
	var hb_adj_target: Dictionary = combat2.monster_entities[1]
	hb_miss_target["hex_position"] = Vector2i(2, 0)
	hb_miss_target["armor_class"] = 99 # Guaranteed miss on natural 10
	hb_miss_target["max_hp"] = 30
	hb_miss_target["current_hp"] = 30
	hb_adj_target["hex_position"] = Vector2i(2, 1) # Adjacent (distance 1) to hb_miss_target and in longbow range
	hb_adj_target["armor_class"] = 5 # Guaranteed hit on natural 12
	hb_adj_target["max_hp"] = 30
	hb_adj_target["current_hp"] = 30
	combat2._update_grid_entities()

	h._p_focus(combat2, ranger)
	combat2.action_history.begin_turn(ranger, 1)
	CombatAction.advance_combat_turn(ranger, 1)
	combat2._reset_turn_action_economy()
	GameManager.test_mode = false
	for candidate_seed in 10000:
		seed(candidate_seed)
		if randi_range(1, 20) == 10 and randi_range(1, 20) == 12:
			seed(candidate_seed)
			break
	combat2._on_hud_action("attack", {})
	combat2._on_hex_clicked(Vector2i(2, 0))
	await h.get_tree().process_frame
	h._assert(h._answer_fighter_popup(combat2, true), "Horde Breaker prompts even when the triggering weapon attack misses")
	for _f in 5:
		await h.get_tree().process_frame
	GameManager.test_mode = true
	h._assert(
		int(hb_miss_target.get("current_hp", 0)) == 30
		and int(hb_adj_target.get("current_hp", 30)) < 30
		and bool(ranger.feature_uses.get("horde_breaker_used_this_turn", false))
		and combat2.turn_budget.bonus_action_available,
		"Horde Breaker damages the adjacent unattacked foe after a missed shot without spending Bonus Action"
	)

	# Verify Horde Breaker does NOT trigger against a target already attacked earlier this turn.
	combat2.action_history.begin_turn(ranger, 2)
	CombatAction.advance_combat_turn(ranger, 2)
	ranger.feature_uses.erase("horde_breaker_used_this_turn")
	combat2.action_history.record_attack(ranger, hb_adj_target)
	var adj_hp_snapshot: int = int(hb_adj_target.get("current_hp", 0))
	await combat2._finish_fighter_attack(hb_miss_target, DataLoader.get_item("longbow"), {"hit": true}, ranger)
	h._assert(int(hb_adj_target.get("current_hp", 0)) == adj_hp_snapshot and not bool(ranger.feature_uses.get("horde_breaker_used_this_turn", false)), "Horde Breaker skips adjacent creatures already attacked earlier on the same turn")
	h._teardown_scene(combat2)
	await h.get_tree().process_frame

	# 5) Checkpoints (full-party + player-only), tamper preflight, and fresh-process reload receipt.
	GameManager.current_state = GameManager.GameState.OVERWORLD
	GameManager.active_dungeon_state.clear()
	var wand_charges_after: int = int(rogue.inventory.get_instance(wand_instance_id).get("state", {}).get("charges", -1))
	h._assert(SaveManager.save_game(SLOT), "Crown subclass party saves cleanly at an Overworld checkpoint")
	var dto: Dictionary = SaveManager._read_save(SLOT)
	var players_only: Dictionary = dto.duplicate(true)
	players_only.erase("party")
	h._assert(SaveManager._validate_save_data(players_only).is_empty(), "Crown subclass player-only checkpoint passes save preflight")
	var pf := FileAccess.open(SaveManager.SAVE_DIR + PLAYER_SLOT + ".sav", FileAccess.WRITE)
	if pf != null:
		pf.store_string(JSON.stringify(players_only))
		pf.close()

	for players_mode in [false, true]:
		var bad: Dictionary = (players_only if players_mode else dto).duplicate(true)
		var rec: Dictionary = bad.players[1].character if players_mode else bad.party.characters[ranger.character_id]
		rec["feature_choices"]["hunter_hunters_prey"] = ["forged_prey_option"]
		h._assert(not SaveManager._validate_save_data(bad).is_empty() and PlayerManager.get_player(1).get("character") == ranger, "Forged Hunter's Prey option refuses %s checkpoint before mutating live session" % ("players" if players_mode else "party"))

	var rf := FileAccess.open(IDS, FileAccess.WRITE)
	rf.store_string(JSON.stringify({
		"cleric_id": cleric.character_id,
		"ranger_id": ranger.character_id,
		"rogue_id": rogue.character_id,
		"mira_id": companion_mira.character_id if companion_mira != null else "",
		"wand_id": wand_instance_id,
		"wand_charges": wand_charges_after,
	}))
	rf.close()
	h._exit_test()


static func reload(h: Node) -> void:
	h._enter_test("crown_subclasses_reload")
	var receipt: Variant = JSON.parse_string(FileAccess.get_file_as_string(IDS))
	h._assert(receipt is Dictionary, "Crown subclasses reload receipt exists")
	if not receipt is Dictionary:
		h._exit_test()
		return
	for slot in [SLOT, PLAYER_SLOT]:
		h._assert(SaveManager.load_game(slot), "Fresh process loads %s" % slot)
		var c: Character = PlayerManager.get_player(0).get("character") if slot == PLAYER_SLOT else PartyManager.characters.get(str(receipt.cleric_id), null)
		var r: Character = PlayerManager.get_player(1).get("character") if slot == PLAYER_SLOT else PartyManager.characters.get(str(receipt.ranger_id), null)
		var t: Character = PlayerManager.get_player(2).get("character") if slot == PLAYER_SLOT else PartyManager.characters.get(str(receipt.rogue_id), null)
		h._assert(
			c != null and r != null and t != null
			and c.subclass_id == "life_domain"
			and "mass_healing_word" in c.known_spells
			and int(c.feature_uses.get("cleric_channel_divinity", -1)) == 0
			and r.subclass_id == "hunter"
			and r.feature_choices.get("hunter_hunters_prey", []) == ["horde_breaker"]
			and not bool(ClassProgression.can_replace_feature_option(r, "hunter_hunters_prey", "horde_breaker", "colossus_slayer").get("allowed", true))
			and t.subclass_id == "thief"
			and t.movement_speed_feet("climb") == t.movement_speed_feet("walk")
			and t.jump_ability() == "DEX"
			and int(t.inventory.get_instance(str(receipt.wand_id)).get("state", {}).get("charges", -1)) == int(receipt.wand_charges),
			"Fresh process (%s) preserves Life Domain, Hunter, and Thief state, spent pools, and rest-gated choices without replay" % slot
		)
		if slot == SLOT and not str(receipt.get("mira_id", "")).is_empty():
			var m: Character = PartyManager.characters.get(str(receipt.mira_id), null)
			h._assert(m != null and m.subclass_id == "hunter", "Full-party checkpoint preserves recruited companion Mira's Hunter subclass")
		h._assert(SaveManager.save_game(slot) and SaveManager.load_game(slot), "Fresh process (%s) re-saves and re-loads cleanly" % slot)
		SaveManager.delete_save(slot)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(IDS))
	h._exit_test()

## Normal-path Gate 4 probe.
##
## Runs only when RUN_NORMAL_CREATION_MATRIX=1. The autoload boundary lets the
## probe survive the production scene transitions it is verifying.
extends Node

var failures: Array[String] = []


## PR C: SRD Core Traits picks for the newly flagged classes.
const CLASS_SKILL_PICKS := {"Barbarian": ["Athletics", "Survival"], "Paladin": ["Insight", "Religion"], "Ranger": ["Nature", "Stealth", "Survival"], "Sorcerer": ["Arcana", "Deception"], "Warlock": ["Arcana", "Investigation"], "Wizard": ["Arcana", "History"]}

func _ready() -> void:
	if OS.get_environment("RUN_NORMAL_CREATION_MATRIX") != "1":
		return
	call_deferred("_run")


func _check(condition: bool, message: String) -> void:
	if condition:
		print("[ok]   %s" % message)
	else:
		failures.append(message)
		print("[FAIL] %s" % message)


func _wait_for_state(expected: GameManager.GameState, timeout_seconds: float = 3.0) -> bool:
	var deadline := Time.get_ticks_msec() + int(timeout_seconds * 1000.0)
	while GameManager.current_state != expected and Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
	return GameManager.current_state == expected


func _wait_for_scene(scene_name: String, timeout_seconds: float = 3.0) -> Node:
	var deadline := Time.get_ticks_msec() + int(timeout_seconds * 1000.0)
	while (get_tree().current_scene == null or get_tree().current_scene.name != scene_name) and Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
	return get_tree().current_scene if get_tree().current_scene != null and get_tree().current_scene.name == scene_name else null


func _run() -> void:
	await get_tree().process_frame
	GameManager.test_mode = true

	for player_count in range(1, PlayerManager.MAX_PLAYERS + 1):
		await _run_player_count(player_count)
	await _run_class_equipment_smoke("Fighter", ["chain_mail", "greatsword", "flail", "javelin", "javelin", "javelin", "javelin", "javelin", "javelin", "javelin", "javelin", "dungeoneers_pack"])
	await _run_class_equipment_smoke("Barbarian", ["greataxe", "handaxe", "handaxe", "handaxe", "handaxe", "explorers_pack"])
	await _run_class_equipment_smoke("Rogue", _kit(["leather_armor", ["dagger", 2], "shortsword", "shortbow", ["arrows", 20], "quiver", "thieves_tools", "burglars_pack"]))
	await _run_class_equipment_smoke("Wizard", ["arcane_focus_quarterstaff", "dagger", "dagger", "robe", "spellbook", "scholars_pack"], ["fire_bolt", "magic_missile"])
	await _run_class_equipment_smoke("Warlock", ["leather_armor", "sickle", "dagger", "dagger", "arcane_orb", "book_occult_lore", "scholars_pack"])
	await _run_class_equipment_smoke("Sorcerer", ["spear", "dagger", "dagger", "arcane_crystal", "dungeoneers_pack"])
	await _run_class_equipment_smoke("Cleric", ["chain_shirt", "shield", "mace", "holy_symbol", "priests_pack"], ["guidance", "sacred_flame", "bless", "cure_wounds"])
	await _run_class_equipment_smoke("Paladin", ["chain_mail", "shield", "longsword", "javelin", "javelin", "javelin", "javelin", "javelin", "javelin", "holy_symbol", "priests_pack"])
	await _run_class_equipment_smoke("Ranger", _kit(["studded_leather_armor", "scimitar", "shortsword", "longbow", ["arrows", 20], "quiver", "sprig_of_mistletoe", "explorers_pack"]))

	print("--------------------------------------------------")
	if failures.is_empty():
		print("NORMAL CREATION MATRIX PASSED: 1, 2, 3, and 4 players")
		get_tree().quit(0)
	else:
		print("NORMAL CREATION MATRIX FAILED: %d failure(s)" % failures.size())
		for failure in failures:
			print(" - %s" % failure)
		get_tree().quit(1)


## Expected kit list; an [id, count] entry repeats that id.
func _kit(parts: Array) -> Array[String]:
	var result: Array[String] = []
	for part in parts:
		if part is Array:
			for _i in int(part[1]): result.append(str(part[0]))
		else:
			result.append(str(part))
	return result


func _run_player_count(player_count: int) -> void:
	print("\n[MATRIX] %d local player(s)" % player_count)
	if GameManager.current_state != GameManager.GameState.MAIN_MENU or get_tree().current_scene == null or get_tree().current_scene.name != "MainMenu":
		GameManager.change_state(GameManager.GameState.MAIN_MENU)
		await _wait_for_state(GameManager.GameState.MAIN_MENU)

	var menu: Node = await _wait_for_scene("MainMenu")
	_check(menu != null, "%d-player flow is on the production main menu" % player_count)
	if menu == null:
		return

	_check(menu.selected_campaign_idx == 0, "%d-player menu selects the Crown campaign" % player_count)
	var adjustments := player_count - 2
	if adjustments < 0:
		for _i in range(-adjustments):
			menu.get_node("MarginContainer/HBoxContainer/RightPanel/VBoxContainer/PlayerCountSection/HBoxContainer/BtnMinus").pressed.emit()
	else:
		for _i in range(adjustments):
			menu.get_node("MarginContainer/HBoxContainer/RightPanel/VBoxContainer/PlayerCountSection/HBoxContainer/BtnPlus").pressed.emit()
	_check(menu.selected_player_count == player_count, "menu player-count control selects %d" % player_count)
	_check(menu.player_count_label.text == "%d Players" % player_count, "menu displays %d Players" % player_count)

	menu.start_button.pressed.emit()
	var creation := await _wait_for_scene("CharacterCreation")
	_check(creation != null, "%d-player Start Game enters character creation" % player_count)
	if creation == null:
		return

	for player_index in range(player_count):
		_check(creation.current_player_idx == player_index, "creation reaches player %d of %d" % [player_index + 1, player_count])
		creation.btn_rand.pressed.emit()
		await get_tree().process_frame
		_check(creation.current_step == creation.CreationStep.SUMMARY, "player %d reaches the creation summary" % [player_index + 1])
		creation.btn_next.pressed.emit()
		await get_tree().process_frame

	var overworld := await _wait_for_scene("Overworld", 15.0) # the first, cold Overworld load can exceed 3 s on slow disks
	_check(overworld != null, "%d-player creation reaches the overworld" % player_count)
	_check(GameManager.current_state == GameManager.GameState.OVERWORLD, "%d-player start state is OVERWORLD" % player_count)
	_check(GameManager.game_in_progress, "%d-player campaign is marked in progress" % player_count)
	_check(PlayerManager.get_player_count() == player_count, "%d-player roster contains exactly %d seats" % [player_count, player_count])
	_check(PartyManager.get_active_characters().size() == player_count, "%d-player party starts with %d player characters" % [player_count, player_count])

	for player_index in range(player_count):
		var player: Dictionary = PlayerManager.get_player(player_index)
		var character = player.get("character")
		var slot_id := "slot_%d" % player_index
		_check(character != null, "seat %d owns a created character" % [player_index + 1])
		_check(slot_id in player.get("assigned_slot_ids", []), "seat %d owns its stable party slot" % [player_index + 1])
		_check(PlayerManager.get_player_for_party_slot(slot_id) == player_index, "stable slot %s reports owner seat %d" % [slot_id, player_index + 1])

	var empty_slots := 0
	for slot in PartyManager.party_slots:
		if str(slot.get("character_id", "")).is_empty():
			empty_slots += 1
	_check(empty_slots == PlayerManager.MAX_PLAYERS - player_count, "%d-player start leaves %d companion slots empty" % [player_count, PlayerManager.MAX_PLAYERS - player_count])

	if player_count < PlayerManager.MAX_PLAYERS:
		GameManager.change_state(GameManager.GameState.MAIN_MENU)
		await _wait_for_state(GameManager.GameState.MAIN_MENU)


func _find_card_button(grid: GridContainer, expected_label: String) -> Button:
	for card in grid.get_children():
		if card is Button and card.text == expected_label:
			return card
		if card.get_child_count() == 0:
			continue
		var card_content := card.get_child(0)
		if card_content.get_child_count() < 3:
			continue
		var title := card_content.get_child(0) as Label
		if title != null and title.text == expected_label:
			return card_content.get_child(2) as Button
	return null


func _run_class_equipment_smoke(target_class: String, expected_equipment: Array[String], expected_spells: Array[String] = []) -> void:
	print("\n[MATRIX] %s starting equipment normal-path smoke" % target_class)
	GameManager.change_state(GameManager.GameState.MAIN_MENU)
	await _wait_for_state(GameManager.GameState.MAIN_MENU)
	var fighter_menu: Node = await _wait_for_scene("MainMenu")
	_check(fighter_menu != null, "%s smoke is on the production main menu" % target_class)
	if fighter_menu == null:
		return
	while fighter_menu.selected_player_count > 1:
		fighter_menu.get_node("MarginContainer/HBoxContainer/RightPanel/VBoxContainer/PlayerCountSection/HBoxContainer/BtnMinus").pressed.emit()
	while fighter_menu.selected_player_count < 1:
		fighter_menu.get_node("MarginContainer/HBoxContainer/RightPanel/VBoxContainer/PlayerCountSection/HBoxContainer/BtnPlus").pressed.emit()
	fighter_menu.start_button.pressed.emit()
	var creation: Node = await _wait_for_scene("CharacterCreation")
	_check(creation != null, "%s smoke enters production character creation" % target_class)
	if creation == null:
		return

	var human_button := _find_card_button(creation.race_grid, "Human")
	_check(human_button != null, "%s smoke can select Human through the race UI" % target_class)
	if human_button == null:
		return
	human_button.pressed.emit()
	await get_tree().process_frame
	creation.btn_next.pressed.emit()
	await get_tree().process_frame
	var class_button := _find_card_button(creation.class_grid, target_class)
	if target_class == "Fighter":
		_check(_find_card_button(creation.class_grid, "Artificer") == null, "core-12 creation excludes Artificer")
	_check(class_button != null, "%s smoke can select %s through the class UI" % [target_class, target_class])
	if class_button == null:
		return
	class_button.pressed.emit()
	await get_tree().process_frame
	creation.btn_next.pressed.emit()
	await get_tree().process_frame
	# Pick a background with no overlap with the pinned class skills below.
	var background_id := "criminal" if target_class in ["Cleric", "Paladin"] else "acolyte"
	var background_button: Button
	for button in creation._background_list.find_children("*", "Button", true, false):
		if button.text == DataLoader.get_background(background_id).name: background_button = button
	_check(background_button != null, "%s smoke offers its background through the production UI" % target_class)
	if background_button == null: return
	background_button.pressed.emit()
	await get_tree().process_frame
	var ability_picker: OptionButton = creation._background_list.get_node("BackgroundAbilities")
	ability_picker.select(1)
	ability_picker.item_selected.emit(1)
	var equipment_picker: OptionButton = creation._background_list.get_node("BackgroundEquipment")
	equipment_picker.select(1) # 50 GP; leave the class kit assertions independent.
	equipment_picker.item_selected.emit(1)
	_check(not creation.btn_next.disabled, "%s smoke completes a legal background choice" % target_class)
	creation.btn_next.pressed.emit()
	await get_tree().process_frame
	creation.btn_next.pressed.emit()
	await get_tree().process_frame
	_check(creation.current_step == creation.CreationStep.EQUIPMENT, "%s smoke reaches Equipment after Background and Stats" % target_class)

	var picks := []
	if target_class == "Cleric":
		picks = [["ClericDivineOrder", "protector"], ["ClericSkill1", "Medicine"], ["ClericSkill2", "Religion"]]
	elif target_class == "Rogue":
		picks = [["RogueSkill1", "Acrobatics"], ["RogueSkill2", "Deception"], ["RogueSkill3", "Investigation"], ["RogueSkill4", "Stealth"]]
	elif CLASS_SKILL_PICKS.has(target_class):
		for index in CLASS_SKILL_PICKS[target_class].size():
			picks.append(["%sSkill%d" % [target_class, index + 1], CLASS_SKILL_PICKS[target_class][index]])
	if background_id == "acolyte":
		picks.append_array([["OriginFeatAbility", "WIS"], ["OriginFeatCantrip1", "guidance"], ["OriginFeatCantrip2", "sacred_flame"], ["OriginFeatSpell1", "bless"]])
	if not picks.is_empty():
		for pair in picks:
			var selector: OptionButton = creation.equip_list.get_node(pair[0])
			for index in selector.item_count:
				if selector.get_item_metadata(index) == pair[1]:
					selector.select(index)
					selector.item_selected.emit(index)
	_check(creation.selected_equipment == expected_equipment, "%s equipment step shows the production starting gear" % target_class)
	creation.btn_next.pressed.emit()
	await get_tree().process_frame
	_check(creation.summary_class_label.text == target_class, "%s summary retains the selected class" % target_class)
	creation.btn_next.pressed.emit()
	var overworld := await _wait_for_scene("Overworld")
	_check(overworld != null, "%s smoke reaches the overworld through normal creation" % target_class)
	if overworld == null:
		return
	var character: Character = PlayerManager.get_player(0).get("character")
	_check(character != null and character.class_id == target_class.to_lower(), "normal creation saves a %s character" % target_class)
	if character == null:
		return
	_check(character.background_id == background_id and character.origin_feat == DataLoader.get_background(background_id).origin_feat, "normal %s retains its chosen background and Origin feat" % target_class)
	if CLASS_SKILL_PICKS.has(target_class):
		var chosen: Array = CLASS_SKILL_PICKS[target_class]
		_check(character.creation_choices.get("skills", []) == chosen and chosen.all(func(skill): return character.skill_proficiencies.count(skill) == 1), "normal %s owns its selected class skills once" % target_class)
	if target_class == "Fighter":
		_check(character.inventory.get_armor() == "chain_mail", "normal Fighter equips chain mail")
		_check(character.inventory.get_equipped(Inventory.Slot.SHIELD).is_empty(), "normal Fighter option A has no shield")
		_check(character.inventory.get_weapon() == "greatsword" and character.inventory.gold == 54, "normal Fighter equips a greatsword and has 4 class GP plus 50 background GP")
		_check(character.fighter_training.get("skills", []).size() == 2 and character.creation_choices.get("skills", []) == character.fighter_training.get("skills", []), "normal Fighter keeps its preselected training skills as the class picks")
	elif target_class == "Barbarian":
		_check(character.inventory.get_armor().is_empty(), "normal Barbarian starts unarmored")
		_check(character.inventory.get_weapon() == "greataxe", "normal Barbarian equips a greataxe")
		_check(character.inventory.count_item("handaxe") == 4 and character.inventory.has_item("explorers_pack") and character.inventory.gold == 65, "normal Barbarian carries four Handaxes, an Explorer's Pack and 15 class GP plus 50 background GP")
		var expected_unarmored_ac := 10 + character.ability_scores.get_ability_modifier("DEX") + character.ability_scores.get_ability_modifier("CON")
		_check(character.has_feature("barbarian_unarmored_defense") and character.get_ac() == expected_unarmored_ac, "normal Barbarian starts with Unarmored Defense")
	elif target_class == "Rogue":
		_check(character.inventory.get_armor() == "leather_armor", "normal Rogue equips leather armor")
		_check(character.inventory.get_weapon() == "dagger" and character.inventory.gold == 58, "normal Rogue equips a dagger and has 8 class GP plus 50 background GP")
		_check(character.inventory.has_item("shortbow") and character.inventory.has_item("burglars_pack"), "normal Rogue carries a shortbow and a Burglar's Pack")
		_check(character.inventory.has_item("dagger") and character.inventory.count_item("arrows") == 0, "normal Rogue carries a second dagger and its Arrows are in the Quiver")
		_check(character.inventory.has_item("thieves_tools"), "normal Rogue carries thieves' tools")
		_check(character.tool_proficiency_sources.get("thieves_tools", []) == ["class:rogue"] and character.skill_proficiencies.has("Stealth") and character.skill_proficiencies.has("Investigation"), "normal Rogue owns selected skills and class Thieves' Tools proficiency")
	elif target_class == "Wizard":
		_check(character.inventory.get_armor().is_empty(), "normal Wizard starts unarmored")
		_check(character.inventory.get_weapon() == "arcane_focus_quarterstaff" and character.inventory.held_spellcasting_focus("wizard") == "arcane_focus_quarterstaff", "normal Wizard holds its arcane-focus Quarterstaff")
		_check(character.inventory.has_item("spellbook"), "normal Wizard carries a spellbook")
		_check(character.wizard_spellbook_pending == 6 and character.spell_choices_pending and "magic_missile" not in character.known_spells, "normal Wizard waits for spellbook and preparation choices")
		CharacterSheet.show_sheet(character)
		await get_tree().process_frame
		_check(_choose_sheet_spells("Record 6 spells in spellbook", "Learn Wizard spell ", ["magic_missile"]), "normal Wizard records starter spells through the sheet")
		await get_tree().process_frame
		_check(character.wizard_spellbook.size() == 6 and character.wizard_spellbook_pending == 0, "normal Wizard records six distinct starter spells")
		_check(_choose_sheet_spells("Choose spells", "", expected_spells), "normal Wizard chooses cantrips and prepared spells through the sheet")
		await get_tree().process_frame
		CharacterSheet.close_sheet()
	elif target_class == "Warlock":
		_check(character.inventory.get_armor() == "leather_armor", "normal Warlock equips leather armor")
		_check(character.inventory.get_weapon() == "sickle" and character.inventory.count_item("dagger") == 2, "normal Warlock equips a sickle and carries two Daggers")
		character.level_up()
		_check(character.has_feature("warlock_magical_cunning") and character.get_feature("warlock_magical_cunning").get("type", "") == "active", "normal Warlock gains Magical Cunning at level 2")
	elif target_class == "Sorcerer":
		_check(character.inventory.get_armor().is_empty(), "normal Sorcerer starts unarmored")
		_check(character.inventory.get_weapon() == "spear" and character.inventory.count_item("dagger") == 2, "normal Sorcerer equips a spear and carries two Daggers")
		var normal_sorcerer_dc := character.get_spell_save_dc()
		character.use_feature("sorcerer_innate_sorcery")
		var innate_effects: Array = character.get_feature("sorcerer_innate_sorcery").get("effects", [])
		EventResolver.apply_effects(character, innate_effects)
		_check(character.has_condition("innate_sorcery") and character.get_spell_save_dc() == normal_sorcerer_dc + 1, "normal Sorcerer activates Innate Sorcery through the shared effect path")
	elif target_class == "Cleric":
		_check(character.inventory.get_armor() == "chain_shirt", "normal Cleric equips Chain Shirt")
		_check(character.inventory.get_equipped(Inventory.Slot.SHIELD) == "shield", "normal Cleric equips a shield")
	elif target_class == "Paladin":
		_check(character.inventory.get_armor() == "chain_mail", "normal Paladin equips chain mail")
		_check(character.inventory.get_equipped(Inventory.Slot.SHIELD) == "shield", "normal Paladin equips a shield")
		_check(character.inventory.get_weapon() == "longsword", "normal Paladin equips a longsword")
		character.level_up()
		_check(character.has_feature("paladin_fighting_style") and character.get_ac() == 18 and not character.feature_choices.has("paladin_fighting_style"), "normal Paladin waits for a level-2 Fighting Style choice")
		await _choose_sheet_style(character, "defense")
		_check(character.feature_choices.get("paladin_fighting_style", []) == ["defense"] and character.get_ac() == 19, "normal Paladin gains Defense AC after choosing it")
	elif target_class == "Ranger":
		_check(character.inventory.get_armor() == "studded_leather_armor", "normal Ranger equips studded leather armor")
		_check(character.inventory.get_equipped(Inventory.Slot.SHIELD).is_empty() and character.inventory.has_item("shortsword") and character.inventory.has_item("longbow"), "normal Ranger carries a shortsword and longbow and has no starting shield")
		_check(character.inventory.get_weapon() == "scimitar" and character.inventory.gold == 57, "normal Ranger equips a scimitar and has 7 class GP plus 50 background GP")
		character.level_up()
		_check(character.has_feature("ranger_fighting_style") and character.get_attack_style_bonus(DataLoader.get_item("longbow")) == 0 and not character.feature_choices.has("ranger_fighting_style"), "normal Ranger waits for a level-2 Fighting Style choice")
		await _choose_sheet_style(character, "archery")
		_check(character.feature_choices.get("ranger_fighting_style", []) == ["archery"] and character.get_attack_style_bonus(DataLoader.get_item("longbow")) == 2, "normal Ranger gains Archery after choosing it")
	for spell_id in expected_spells:
		_check(character.known_spells.has(spell_id), "normal %s acquires %s" % [target_class, spell_id])
	if not expected_spells.is_empty():
		_check(int(character.spell_slots.get("1", 0)) > 0, "normal %s receives level-1 spell slots" % target_class)


func _choose_sheet_style(character: Character, option_id: String) -> void:
	CharacterSheet.show_sheet(character)
	await get_tree().process_frame
	var chosen := false
	for button in CharacterSheet._content.find_children("*", "Button", true, false):
		if button.text != "Fighting Style: choose an option":
			continue
		var selector := button.get_parent().get_child(0) as OptionButton
		for index in selector.item_count:
			if selector.get_item_metadata(index) == option_id:
				selector.select(index)
				selector.item_selected.emit(index)
				button.pressed.emit()
				chosen = true
				break
		break
	_check(chosen, "normal %s selects %s through the sheet" % [character.class_id, option_id])
	await get_tree().process_frame
	CharacterSheet.close_sheet()


## Fill the real spell controls with distinct legal options, preferring the
## pinned spells this smoke checks. No direct mutation of Character choices.
func _choose_sheet_spells(button_text: String, row_prefix: String, preferred: Array[String]) -> bool:
	for button in CharacterSheet._content.find_children("*", "Button", true, false):
		if button.text != button_text:
			continue
		var selected: Array[String] = []
		for row in button.get_parent().get_children():
			if row.get_child_count() < 2 or not row.get_child(0) is Label or not row.get_child(1) is OptionButton:
				continue
			var label: String = row.get_child(0).text
			if not (label.begins_with(row_prefix) if not row_prefix.is_empty() else label.begins_with("Cantrip ") or label.begins_with("Prepared ")):
				continue
			var selector := row.get_child(1) as OptionButton
			var candidate := -1
			for id in preferred:
				if id in selected: continue
				for index in selector.item_count:
					if selector.get_item_metadata(index) == id and not selector.is_item_disabled(index):
						candidate = index
						break
				if candidate >= 0: break
			if candidate < 0:
				for index in selector.item_count:
					if str(selector.get_item_metadata(index)) not in selected and not selector.is_item_disabled(index):
						candidate = index
						break
			if candidate < 0: return false
			selector.select(candidate)
			selected.append(str(selector.get_item_metadata(candidate)))
		if selected.is_empty(): return false
		button.pressed.emit()
		return true
	return false

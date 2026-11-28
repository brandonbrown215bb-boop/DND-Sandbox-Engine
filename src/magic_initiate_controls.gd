## CXM-60 production flow for Magic Initiate (SRD 5.2.1 p.87):
## - Creation UI picks for background-fixed Magic Initiate (Acolyte -> Cleric),
## - Level-4 ASI sheet pick for a second Magic Initiate list (Wizard),
## - Combat HUD free cast + slotted cast, room free cast on a 0-slot Fighter,
## - Sheet spell replacement on level-up without refilling a spent free cast,
## - Full-party and player-only checkpoints + fresh-process reload probe.
class_name MagicInitiateControls
extends RefCounted

const SLOT := "magic_initiate_party"
const PLAYER_SLOT := "magic_initiate_players"
const IDS := "user://magic_initiate_ids.json"

static func _pick_meta(h: Node, selector: OptionButton, target_meta: Variant) -> void:
	if selector == null:
		h._assert(false, "Picker exists for %s" % str(target_meta))
		return
	for index in selector.item_count:
		if selector.get_item_metadata(index) == target_meta:
			selector.select(index)
			selector.item_selected.emit(index)
			return
	h._assert(false, "Option %s found on %s" % [str(target_meta), selector.name])

static func run(h: Node) -> void:
	h._enter_test("magic_initiate_flow")
	h._setup_world()
	PlayerManager.reset()
	PartyManager.reset()
	PlayerManager.add_player("Fighter Initiate")
	PlayerManager.add_player("Wizard Initiate")
	GameManager.current_state = GameManager.GameState.CHARACTER_CREATION
	var creation: Node = await h._spawn_scene("res://scenes/ui/character_creation.tscn", 0.2)

	# Seat 1: Human Fighter with Acolyte background (Magic Initiate Cleric).
	for button in creation.race_grid.get_children():
		if button.get_meta("choice_id") == "human": button.pressed.emit()
	creation.btn_next.pressed.emit()
	for button in creation.class_grid.get_children():
		if button.get_meta("choice_id") == "fighter": button.pressed.emit()
	creation.btn_next.pressed.emit()
	await h.get_tree().process_frame
	creation._background_list.find_child("Background_acolyte", true, false).pressed.emit()
	await h.get_tree().process_frame
	_pick_meta(h, creation._background_list.get_node("BackgroundAbilities"), {"WIS": 2, "CHA": 1})
	var bg_equip: OptionButton = creation._background_list.get_node("BackgroundEquipment")
	bg_equip.select(1)
	bg_equip.item_selected.emit(1)
	creation.btn_next.pressed.emit()
	creation.btn_next.pressed.emit()
	await h.get_tree().process_frame

	h._assert(
		creation.current_step == creation.CreationStep.EQUIPMENT
		and creation.equip_list.get_node_or_null("OriginFeatAbility") != null
		and creation.equip_list.get_node_or_null("OriginFeatCantrip2") != null
		and creation.equip_list.get_node_or_null("OriginFeatSpell1") != null
		and creation.btn_next.disabled,
		"CXM-60 Acolyte Equipment step renders Magic Initiate (Cleric) pickers and blocks Next until filled"
	)
	_pick_meta(h, creation.equip_list.get_node("OriginFeatAbility"), "WIS")
	_pick_meta(h, creation.equip_list.get_node("OriginFeatCantrip1"), "guidance")
	_pick_meta(h, creation.equip_list.get_node("OriginFeatCantrip2"), "guidance")
	_pick_meta(h, creation.equip_list.get_node("OriginFeatSpell1"), "cure_wounds")
	h._assert(creation.btn_next.disabled, "CXM-60 duplicate Magic Initiate cantrip keeps Next disabled")
	_pick_meta(h, creation.equip_list.get_node("OriginFeatCantrip2"), "sacred_flame")
	h._assert(not creation.btn_next.disabled, "CXM-60 distinct Cleric cantrips and level-1 spell enable Next")
	creation.btn_next.pressed.emit()
	await h.get_tree().process_frame
	h._assert(creation.summary_stats_label.text.contains("Origin feat spells (WIS):") and creation.summary_stats_label.text.contains("Cure Wounds"), "CXM-60 creation summary displays chosen Magic Initiate ability and spells")
	creation.btn_next.pressed.emit()
	await h.get_tree().process_frame
	var fighter: Character = PlayerManager.get_player(0).get("character")
	h._assert(fighter != null and fighter.origin_feat == "magic_initiate|cleric" and fighter.feat_spell_choices.get("origin", {}).get("spells", []) == ["cure_wounds"] and fighter.has_free_spell_cast("cure_wounds"), "CXM-60 Fighter Confirm saves Magic Initiate (Cleric) picks and free cast")

	# Seat 2: Human Wizard with Criminal background (Alert -> no Origin spell pickers), then takes Magic Initiate (Cleric) at level 4!
	h._assert(creation.current_player_idx == 1 and creation.origin_feat_spell_picks.get("ability", "") == "", "CXM-60 next seat resets Origin feat spell picks")
	creation.selected_name = "Arcane Scholar"
	creation.selected_race_id = "human"
	creation.selected_class_id = "wizard"
	creation.current_step = creation.CreationStep.BACKGROUND
	creation._update_step_ui()
	await h.get_tree().process_frame
	creation._background_list.find_child("Background_criminal", true, false).pressed.emit()
	await h.get_tree().process_frame
	_pick_meta(h, creation._background_list.get_node("BackgroundAbilities"), {"INT": 2, "DEX": 1})
	var bg_equip_w: OptionButton = creation._background_list.get_node("BackgroundEquipment")
	bg_equip_w.select(1)
	bg_equip_w.item_selected.emit(1)
	creation.btn_next.pressed.emit()
	creation.btn_next.pressed.emit()
	await h.get_tree().process_frame
	h._assert(creation.equip_list.get_node_or_null("OriginFeatAbility") == null, "CXM-60 Criminal (Alert) shows no Origin feat spell pickers")
	_pick_meta(h, creation.equip_list.get_node("WizardSkill1"), "Arcana")
	_pick_meta(h, creation.equip_list.get_node("WizardSkill2"), "History")
	creation.btn_next.pressed.emit()
	creation.btn_next.pressed.emit()
	await h.get_tree().process_frame
	var wizard: Character = PlayerManager.get_player(1).get("character")
	h._teardown_scene(creation)
	if fighter == null or wizard == null:
		h._exit_test()
		return

	# Room cast check on 0-slot Fighter: free cast works in a local room, then Long Rest restores it before combat.
	h._ready_spell_components(fighter)
	GameManager.current_state = GameManager.GameState.DUNGEON
	GameManager.transition_context = {"dungeon_id": "ruins_of_ashvale"}
	GameManager.active_dungeon_state.clear()
	var dungeon: DungeonState = await h._spawn_scene("res://scenes/dungeon.tscn", 0.2)
	dungeon._enter_local_room("1")
	await h.get_tree().process_frame
	var room_view: LocalRoomView = dungeon.local_view
	fighter.current_hp = maxi(1, fighter.max_hp - 5)
	var hp_before_room := fighter.current_hp
	var room_cast: Dictionary = LocalRoomSharedSpells.cast(room_view.state, fighter, "cure_wounds", fighter, room_view.characters, room_view.grid) if room_view != null else {"success": false}
	h._assert(bool(room_cast.get("success", false)) and fighter.current_hp > hp_before_room and not fighter.has_free_spell_cast("cure_wounds"), "CXM-60 0-slot Fighter casts Magic Initiate Cure Wounds in a local room using the 1/LR free cast")
	h._teardown_scene(dungeon)
	await h.get_tree().process_frame
	fighter.long_rest()
	h._assert(fighter.has_free_spell_cast("cure_wounds"), "CXM-60 Long Rest restores the Fighter's Magic Initiate free cast")

	# Level Wizard to 4 and take Magic Initiate (Cleric) with INT on the real Character Sheet.
	while wizard.level < 4: wizard.level_up()
	var asi := str(ClassProgression.pending_improvements(wizard)[0])
	GameManager.current_state = GameManager.GameState.OVERWORLD
	GameManager.game_in_progress = true
	GameManager.active_dungeon_state.clear()
	CharacterSheet.show_sheet(wizard)
	await h.get_tree().process_frame
	var level_picker: OptionButton = CharacterSheet._content.find_child("LevelFeatPicker", true, false)
	var take_btn: Button = CharacterSheet._content.find_child("LevelFeatTake", true, false)
	_pick_meta(h, level_picker, "magic_initiate|cleric")
	await h.get_tree().process_frame
	take_btn.pressed.emit()
	await h.get_tree().process_frame
	h._assert(not ClassProgression.pending_improvements(wizard).is_empty() and wizard.feat_spell_choices.is_empty(), "CXM-60 Take feat instead refuses incomplete Magic Initiate picks and keeps ASI pending")
	_pick_meta(h, CharacterSheet._content.find_child("LevelFeatAbility", true, false), "INT")
	_pick_meta(h, CharacterSheet._content.find_child("LevelFeatCantrip1", true, false), "guidance")
	_pick_meta(h, CharacterSheet._content.find_child("LevelFeatCantrip2", true, false), "sacred_flame")
	_pick_meta(h, CharacterSheet._content.find_child("LevelFeatSpell1", true, false), "cure_wounds")
	take_btn.pressed.emit()
	await h.get_tree().process_frame
	CharacterSheet.close_sheet()
	h._assert(ClassProgression.pending_improvements(wizard).is_empty() and wizard.feat_spell_choices.get(asi, {}).get("ability", "") == "INT" and wizard.has_free_spell_cast("cure_wounds", "feat:magic_initiate@" + asi), "CXM-60 Wizard takes Magic Initiate (Cleric) via Level-4 ASI sheet controls")

	# Combat HUD verification:
	# 1) Fighter casts Cure Wounds once via free cast; menu then hides Cure Wounds (0 slots) while Sacred Flame cantrip remains.
	# 2) Wizard casts Cure Wounds once via free cast (0 slots spent), then casts Cure Wounds a second time spending a Wizard slot!
	h._ready_spell_components(wizard)
	GameManager.transition_context = {"terrain": "plains", "monster_ids": ["goblin"]}
	var combat: Node = await h._spawn_scene("res://scenes/combat.tscn", 0.5)
	combat.player_entities[0]["hex_position"] = Vector2i.ZERO
	combat.player_entities[1]["hex_position"] = Vector2i(1, 0)
	combat.monster_entities[0]["hex_position"] = Vector2i(3, 0)
	combat._update_grid_entities()

	fighter.current_hp = maxi(1, fighter.max_hp - 5)
	h._p_focus(combat, fighter)
	combat._reset_turn_action_economy()
	var fighter_hp_before := fighter.current_hp
	var free_entry: Dictionary = h._menu_spell(combat, "cure_wounds")
	h._assert(str(free_entry.get("_spell_payment_kind", "")) == "free_cast", "CXM-60 Fighter HUD spell menu offers Magic Initiate Cure Wounds as free cast")
	combat._on_hud_action("cast_spell", {"spell": free_entry})
	await combat._on_hex_clicked(Vector2i.ZERO)
	h._assert(fighter.current_hp > fighter_hp_before and not fighter.has_free_spell_cast("cure_wounds"), "CXM-60 Fighter HUD cast heals and spends the 1/LR free cast")
	combat._reset_turn_action_economy()
	combat.hud.update_hud(fighter, combat.tracker)
	combat.hud._show_spell_selection()
	var cw_castable := false
	var sf_castable := false
	for idx in combat.hud.spells_registered.size():
		var e: Dictionary = combat.hud.spells_registered[idx]
		if str(e.get("id", "")) == "cure_wounds" and not combat.hud.spell_list.is_item_disabled(idx):
			cw_castable = true
		if str(e.get("id", "")) == "sacred_flame" and not combat.hud.spell_list.is_item_disabled(idx):
			sf_castable = true
	combat.hud._hide_spell_selection()
	h._assert(not cw_castable and sf_castable, "CXM-60 after spending free cast, 0-slot Fighter has no castable payment for leveled spell while keeping cantrips")

	wizard.current_hp = maxi(1, wizard.max_hp - 8)
	var wizard_slots_before := int(wizard.spell_slots.get("1", 0))
	h._p_focus(combat, wizard)
	combat._reset_turn_action_economy()
	combat.hud.update_hud(wizard, combat.tracker)
	combat.hud._show_spell_selection()
	var wiz_free_row: Dictionary = {}
	for entry in combat.hud.spells_registered:
		if str(entry.get("id", "")) == "cure_wounds" and str(entry.get("_spell_payment_kind", "")) == "free_cast":
			wiz_free_row = entry.duplicate(true)
			break
	combat.hud._hide_spell_selection()
	combat._on_hud_action("cast_spell", {"spell": wiz_free_row})
	await combat._on_hex_clicked(Vector2i(1, 0))
	h._assert(not wizard.has_free_spell_cast("cure_wounds") and int(wizard.spell_slots.get("1", 0)) == wizard_slots_before, "CXM-60 Wizard's free Magic Initiate cast leaves spell slots untouched")

	wizard.current_hp = maxi(1, wizard.max_hp - 4)
	combat._reset_turn_action_economy()
	combat.hud.update_hud(wizard, combat.tracker)
	combat.hud._show_spell_selection()
	var wiz_slot_row: Dictionary = {}
	for entry in combat.hud.spells_registered:
		if str(entry.get("id", "")) == "cure_wounds" and str(entry.get("_spell_payment_kind", "")) == "slot":
			wiz_slot_row = entry.duplicate(true)
			break
	combat.hud._hide_spell_selection()
	h._assert(not wiz_slot_row.is_empty(), "CXM-60 after spending free cast, slotted Wizard still has slot-paid Cure Wounds in the HUD menu")
	combat._on_hud_action("cast_spell", {"spell": wiz_slot_row})
	await combat._on_hex_clicked(Vector2i(1, 0))
	h._assert(int(wizard.spell_slots.get("1", 0)) == wizard_slots_before - 1, "CXM-60 Wizard casts Magic Initiate Cure Wounds again by spending a level-1 spell slot")
	h._teardown_scene(combat)
	await h.get_tree().process_frame

	# Level Fighter to 2 on Overworld and replace Cure Wounds -> Bless through CharacterSheet; spent free cast stays 0!
	fighter.level_up()
	GameManager.current_state = GameManager.GameState.OVERWORLD
	GameManager.active_dungeon_state.clear()
	CharacterSheet.show_sheet(fighter)
	await h.get_tree().process_frame
	var old_sel: OptionButton = CharacterSheet._content.find_child("FeatSpellReplaceOld_origin", true, false)
	var new_sel: OptionButton = CharacterSheet._content.find_child("FeatSpellReplaceNew_origin", true, false)
	var rep_btn: Button = CharacterSheet._content.find_child("FeatSpellReplaceBtn_origin", true, false)
	_pick_meta(h, old_sel, "cure_wounds")
	_pick_meta(h, new_sel, "bless")
	rep_btn.pressed.emit()
	await h.get_tree().process_frame
	h._assert(
		"cure_wounds" not in fighter.known_spells
		and "bless" in fighter.known_spells
		and not fighter.has_free_spell_cast("bless", "feat:magic_initiate@origin")
		and CharacterSheet._content.find_child("FeatSpellReplaceBtn_origin", true, false) == null,
		"CXM-60 sheet spell replacement swaps Cure Wounds for Bless once per level without refilling the spent free cast"
	)
	CharacterSheet.close_sheet()

	# Save both full-party and player-only checkpoints, verify tamper preflight, and write receipt for fresh-process reload.
	h._assert(SaveManager.save_game(SLOT), "CXM-60 Magic Initiate party saves at an Overworld checkpoint")
	var dto: Dictionary = SaveManager._read_save(SLOT)
	var players_only: Dictionary = dto.duplicate(true)
	players_only.erase("party")
	h._assert(SaveManager._validate_save_data(players_only).is_empty(), "CXM-60 player-only Magic Initiate checkpoint passes save preflight")
	var pf := FileAccess.open(SaveManager.SAVE_DIR + PLAYER_SLOT + ".sav", FileAccess.WRITE)
	if pf != null:
		pf.store_string(JSON.stringify(players_only))
		pf.close()
	for players_mode in [false, true]:
		var bad := (players_only if players_mode else dto).duplicate(true)
		var rec: Dictionary = bad.players[0].character if players_mode else bad.party.characters[fighter.character_id]
		rec["feat_spell_choices"]["origin"]["spells"] = ["spiritual_weapon"]
		h._assert(not SaveManager._validate_save_data(bad).is_empty() and PlayerManager.get_player(0).get("character") == fighter, "CXM-60 forged Magic Initiate spell refuses %s checkpoint before session mutation" % ("players" if players_mode else "party"))
	var rf := FileAccess.open(IDS, FileAccess.WRITE)
	rf.store_string(JSON.stringify({
		"fighter_id": fighter.character_id,
		"wizard_id": wizard.character_id,
		"wizard_asi": asi,
		"wizard_slots_1": int(wizard.spell_slots.get("1", 0)),
	}))
	rf.close()
	h._exit_test()

static func reload(h: Node) -> void:
	h._enter_test("magic_initiate_reload")
	var receipt: Variant = JSON.parse_string(FileAccess.get_file_as_string(IDS))
	h._assert(receipt is Dictionary, "CXM-60 reload receipt exists")
	if not receipt is Dictionary:
		h._exit_test()
		return
	for slot in [SLOT, PLAYER_SLOT]:
		h._assert(SaveManager.load_game(slot), "CXM-60 fresh process loads %s" % slot)
		var f: Character = PlayerManager.get_player(0).get("character") if slot == PLAYER_SLOT else PartyManager.characters.get(str(receipt.fighter_id), null)
		var w: Character = PlayerManager.get_player(1).get("character") if slot == PLAYER_SLOT else PartyManager.characters.get(str(receipt.wizard_id), null)
		var asi := str(receipt.wizard_asi)
		h._assert(
			f != null and w != null
			and f.feat_spell_choices.get("origin", {}).get("spells", []) == ["bless"]
			and int(f.feat_spell_choices.get("origin", {}).get("trained_level", 0)) == f.level
			and not f.has_free_spell_cast("bless", "feat:magic_initiate@origin")
			and w.feat_spell_choices.get(asi, {}).get("ability", "") == "INT"
			and not w.has_free_spell_cast("cure_wounds", "feat:magic_initiate@" + asi)
			and int(w.spell_slots.get("1", -1)) == int(receipt.wizard_slots_1),
			"CXM-60 fresh process (%s) preserves replaced spells, spent free casts, and spent spell slots without replay" % slot
		)
		h._assert(SaveManager.save_game(slot) and SaveManager.load_game(slot), "CXM-60 fresh process (%s) saves and loads again cleanly" % slot)
		SaveManager.delete_save(slot)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(IDS))
	h._exit_test()

## Character Sheet
## Autoloaded singleton that renders an overlay of a character's full
## stats/variables. Reachable from overworld, dungeon, and combat. Pass any
## Character (e.g. the active player's) to show_sheet(); show_active() shows the
## current PlayerManager active character.
##
## The overlay is a CanvasLayer (drawn above scene HUDs). It does NOT pause the
## tree, so the player reads and closes on their own time.
extends Node

signal sheet_opened(character: Character)
signal sheet_closed

var _layer: CanvasLayer = null
var _content: VBoxContainer = null
var _title: Label = null
var _open_char: Character = null
## UI direction step 5: three pages on paper tabs. Every section still sits
## directly in _content; each carries a "sheet_page" meta and only the open
## page's sections show.
const PAGES := ["stats", "gear", "growth"]
const PAGE_NAMES := {"stats": "Stats", "gear": "Gear", "growth": "Growth"}
var page := "stats"
var _page_tabs: Dictionary = {}
var _scroll: ScrollContainer = null

## Standard D&D 5e skills -> governing ability.
const SKILLS := [
	"Acrobatics", "Animal Handling", "Arcana", "Athletics", "Deception",
	"History", "Insight", "Intimidation", "Investigation", "Medicine",
	"Nature", "Perception", "Performance", "Persuasion", "Religion",
	"Sleight of Hand", "Stealth", "Survival",
]
const SKILL_ABILITY := {
	"Acrobatics": "DEX", "Animal Handling": "WIS", "Arcana": "INT",
	"Athletics": "STR", "Deception": "CHA", "History": "INT",
	"Insight": "WIS", "Intimidation": "CHA", "Investigation": "INT",
	"Medicine": "WIS", "Nature": "INT", "Perception": "WIS",
	"Performance": "CHA", "Persuasion": "CHA", "Religion": "INT",
	"Sleight of Hand": "DEX", "Stealth": "DEX", "Survival": "WIS",
}


func _ensure_layer() -> void:
	if is_instance_valid(_layer):
		return
	_layer = CanvasLayer.new()
	_layer.name = "CharacterSheetLayer"
	_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	_layer.layer = 128  # above scene HUD and Settings (Settings uses 100)
	get_tree().root.add_child(_layer)

	var center := CenterContainer.new()
	_layer.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var spread := HBoxContainer.new()
	spread.add_theme_constant_override("separation", 0)
	center.add_child(spread)
	var panel := PanelContainer.new()
	panel.name = "SheetPaper"
	panel.custom_minimum_size = Vector2(860, 640)
	spread.add_child(panel)

	var outer := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		outer.add_theme_constant_override("margin_" + side, 18)
	panel.add_child(outer)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	outer.add_child(vbox)

	var head := HBoxContainer.new()
	vbox.add_child(head)
	_title = Label.new()
	_title.name = "SheetName"
	_title.add_theme_font_size_override("font_size", 24)
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_title)
	var close_btn := Button.new()
	close_btn.name = "CloseSheet"
	close_btn.text = "Close · Esc"
	close_btn.pressed.connect(close_sheet)
	head.add_child(close_btn)
	vbox.add_child(HSeparator.new())

	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(_scroll)

	_content = VBoxContainer.new()
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.add_theme_constant_override("separation", 6)
	_scroll.add_child(_content)

	# Paper tabs down the sheet's right edge, keys 1-3.
	var tabs := VBoxContainer.new()
	tabs.name = "SheetTabs"
	tabs.add_theme_constant_override("separation", 4)
	var tab_margin := MarginContainer.new()
	tab_margin.add_theme_constant_override("margin_top", 70)
	tab_margin.add_child(tabs)
	spread.add_child(tab_margin)
	_page_tabs.clear()
	for index in PAGES.size():
		var key: String = PAGES[index]
		var tab := Button.new()
		tab.name = "SheetTab_%s" % key
		tab.text = "%s\n%d" % [PAGE_NAMES[key], index + 1]
		tab.theme_type_variation = "PaperTab"
		tab.toggle_mode = true
		tab.custom_minimum_size = Vector2(92, 64)
		tab.pressed.connect(show_page.bind(key))
		tabs.add_child(tab)
		_page_tabs[key] = tab
	ModalSurface.install(center, close_sheet)


## Whether the sheet overlay is currently open.
func is_open() -> bool:
	return _open_char != null


## Show the sheet for a specific character.
func show_sheet(character: Character) -> void:
	if character == null:
		return
	_ensure_layer()
	_open_char = character
	_populate(character)
	_layer.visible = true
	sheet_opened.emit(character)


## Show the sheet for the active PlayerManager character (overworld/dungeon).
func show_active() -> void:
	if PlayerManager == null or PlayerManager.get_player_count() == 0:
		return
	var player: Dictionary = PlayerManager.get_active_player()
	var char_data: Character = player.get("character")
	show_sheet(char_data)


## Close the sheet. Safe to call when already closed or in headless mode.
func close_sheet() -> void:
	var was_open := _open_char != null
	if is_instance_valid(_layer):
		was_open = was_open or _layer.visible
		_layer.visible = false
	else:
		_layer = null
	_open_char = null
	page = "stats"
	if was_open:
		sheet_closed.emit()


## Release the lazily-created overlay for isolated engine tests. Production
## keeps the layer hidden for reuse between opens.
func teardown_for_tests() -> void:
	if not GameManager.test_mode:
		return
	if _layer != null:
		_layer.queue_free()
	_layer = null
	_content = null
	_title = null
	_scroll = null
	_page_tabs.clear()
	_open_char = null
	page = "stats"


func _unhandled_input(event: InputEvent) -> void:
	if _open_char != null and event is InputEventKey:
		var key := event as InputEventKey
		if key.pressed and key.keycode == KEY_ESCAPE:
			close_sheet()
		elif key.pressed and not key.echo and key.keycode >= KEY_1 and key.keycode < KEY_1 + PAGES.size():
			show_page(PAGES[key.keycode - KEY_1])
			get_viewport().set_input_as_handled()


## Open one page of the sheet: "stats", "gear" or "growth".
func show_page(key: String) -> void:
	if not key in PAGES:
		return
	page = key
	if _content == null:
		return
	for child in _content.get_children():
		if child is Control:
			child.visible = str(child.get_meta("sheet_page", "stats")) == page
	for tab_key in _page_tabs:
		_page_tabs[tab_key].set_pressed_no_signal(tab_key == page)
	if _scroll != null:
		_scroll.scroll_vertical = 0


## Every section added since the last call belongs to this page.
func _tag(key: String) -> void:
	for child in _content.get_children():
		if not child.has_meta("sheet_page"):
			child.set_meta("sheet_page", key)


## Sections on a page that has something to show.
func page_sections(key: String) -> Array[Control]:
	var found: Array[Control] = []
	if _content == null:
		return found
	for child in _content.get_children():
		if child is Control and not child.is_queued_for_deletion() and str(child.get_meta("sheet_page", "")) == key:
			found.append(child)
	return found


func _populate(c: Character, ritual_message: String = "") -> void:
	_clear_content()
	_title.text = "%s · Lvl %d %s %s" % [
		c.character_name, c.level,
		DataLoader.get_race(c.race_id).get("name", c.race_id),
		DataLoader.get_character_class(c.class_id).get("name", c.class_id),
	]

	# ---------------- Stats: what you roll with, above the fold ----------------
	var vitals := "HP %d/%d   Temp %d   AC %d   Speed %d   Prof +%d" % [
		c.current_hp, c.max_hp, c.temp_hp, c.get_ac(), c.get_speed(), c.proficiency_bonus
	]
	if c.get_max_focus_points() > 0:
		vitals += "   Focus %d/%d" % [c.get_focus_points(), c.get_max_focus_points()]
	if DruidRules.is_shaped(c):
		vitals += "   Form: %s" % DruidRules.current_form(c).get("name", "Beast")
	var vitals_label := Label.new()
	vitals_label.name = "Vitals"
	vitals_label.text = vitals
	vitals_label.add_theme_font_size_override("font_size", 19)
	vitals_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_content.add_child(vitals_label)
	_add_heading("Ability Scores and Saving Throws  (● proficient save)")
	_content.add_child(_ability_grid(c))

	var skill_lines: Array[String] = []
	for sk in SKILLS:
		var ab: String = SKILL_ABILITY.get(sk, "DEX")
		var prof_bonus := c.get_skill_proficiency_bonus(sk)
		var total := c.ability_scores.get_ability_modifier(ab) + prof_bonus + c.get_ability_check_bonus(sk)
		var marker := " ●●" if prof_bonus == c.proficiency_bonus * 2 else (" ●" if prof_bonus > 0 else "")
		skill_lines.append("%+d  %s%s" % [total, sk, marker])
	_add_heading("Skills  (● proficient, ●● expertise)")
	_content.add_child(_columns(skill_lines, 3, "SkillGrid"))

	if not c.conditions.is_empty():
		var cond_lines: Array[String] = []
		for cond in c.conditions:
			if cond == "exhaustion":
				cond_lines.append("Exhaustion (level %d)" % c.exhaustion_level)
			else:
				cond_lines.append("%s (%d turns)" % [str(cond).capitalize(), int(c.conditions[cond])])
		_add_section("Conditions", cond_lines)
	var recovery := CorpseRules.status(c, int(GameManager.campaign_elapsed_seconds))
	if recovery != "Alive":
		_add_section("Recovery", [recovery])

	if not (c.spell_slots.is_empty() and c.known_spells.is_empty()):
		var slot_lines: Array[String] = []
		for lvl in c.spell_slots:
			slot_lines.append("Level %s: %s" % [lvl, "●".repeat(int(c.spell_slots[lvl])) if int(c.spell_slots[lvl]) > 0 else "none left"])
		if c.has_feature_effect("spellcasting"):
			slot_lines.append("%d prepared, %d cantrips" % [c.get_spellcasting_capacity("prepared_spells"), c.get_spellcasting_capacity("cantrips")])
		if not slot_lines.is_empty():
			_add_section("Spell Slots", slot_lines)
		if c.known_spells.size() > 0:
			_add_section("Spells", [", ".join(c.known_spells.map(func(spell_id): return str(DataLoader.get_spell(str(spell_id)).get("name", spell_id))))])

	if not c.features.is_empty():
		var feat_lines: Array[String] = []
		for feat in c.features:
			var fid: String = feat.get("id", "?")
			var name: String = feat.get("name", fid)
			var uses: int = c.feature_uses.get(fid, -1)
			feat_lines.append("%s%s" % [name, "  (%d left)" % uses if uses >= 0 else ""])
		_add_section("Class Features", feat_lines)
	var roll_token_lines := RollTokenRules.summary_lines(c)
	if not roll_token_lines.is_empty():
		_add_section("Roll Tokens", roll_token_lines)
	var ward_lines := WardRules.summary_lines(c)
	if not ward_lines.is_empty():
		_add_section("Damage Wards", ward_lines)
	if ClassTraining.has_wild_shape(c) and GameManager.current_state != GameManager.GameState.COMBAT:
		var wild_shape_button := Button.new()
		wild_shape_button.text = "Return to normal form" if DruidRules.is_shaped(c) else "Use Wild Shape"
		wild_shape_button.tooltip_text = "Choose one of your learned Beast forms. Wild Shape uses recover through the normal Short Rest and Long Rest rules."
		wild_shape_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		wild_shape_button.pressed.connect(_choose_wild_shape_form.bind(c))
		_content.add_child(wild_shape_button)
	_tag("stats")

	# ---------------- Gear ----------------
	var equip_lines: Array[String] = []
	var weapon_id: String = c.inventory.get_weapon()
	if not weapon_id.is_empty():
		var w := DataLoader.get_item(weapon_id)
		equip_lines.append("Weapon: %s (range %d)" % [w.get("name", weapon_id), int(w.get("range", 1))])
	var armor_id: String = c.inventory.get_armor()
	if not armor_id.is_empty():
		var a := DataLoader.get_item(armor_id)
		equip_lines.append("Armor: %s" % a.get("name", armor_id))
	var shield_id: String = c.inventory.get_equipped(Inventory.Slot.SHIELD)
	if not shield_id.is_empty():
		var s := DataLoader.get_item(shield_id)
		equip_lines.append("Shield: %s" % s.get("name", shield_id))
	if equip_lines.is_empty():
		equip_lines.append("Nothing equipped")
	_add_section("Equipment  (Gold: %d)" % c.inventory.gold, equip_lines)
	_add_mini_override_row(c)
	var bp: Array = c.inventory.backpack
	var pack_lines: Array[String] = []
	var counts: Dictionary = {}
	for item_id in bp:
		var item_name := str(DataLoader.get_item(str(item_id)).get("name", item_id))
		counts[item_name] = int(counts.get(item_name, 0)) + 1
	for item_name in counts:
		pack_lines.append("%s%s" % [item_name, " ×%d" % counts[item_name] if counts[item_name] > 1 else ""])
	if not pack_lines.is_empty():
		_add_heading("Backpack (%d)" % bp.size())
		_content.add_child(_columns(pack_lines, 2, "BackpackGrid"))
	if not c.tool_proficiencies.is_empty():
		var tool_names: Array[String] = []
		for tool_id in c.tool_proficiencies:
			tool_names.append(str(DataLoader.get_item(tool_id).get("name", tool_id)))
		_add_section("Tool Proficiencies", tool_names)
	if not c.ammunition_recovery.is_empty():
		var recover_ammo := Button.new()
		recover_ammo.name = "RecoverAmmunition"
		recover_ammo.text = "Recover ammunition (1 minute)"
		recover_ammo.tooltip_text = AmmunitionRules.recovery_error(c)
		recover_ammo.disabled = not recover_ammo.tooltip_text.is_empty()
		recover_ammo.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		recover_ammo.pressed.connect(func():
			var result := AmmunitionRules.recover(c)
			_populate(c, str(result.message)))
		_content.add_child(recover_ammo)
	_tag("gear")

	# ---------------- Growth: re-choices, training and standing choices ----------------
	if not DataLoader.get_subclasses_for_class(c.class_id).is_empty() or not ClassProgression.improvement_ids(c).is_empty() or not ClassProgression.skill_choice_ids(c).is_empty() or not ClassProgression.epic_boon_choice_ids(c).is_empty() or c.has_feature_effect("weapon_mastery") or c.has_feature_effect("spellcasting") or not SpellPermissionRules.ritual_choices(c).is_empty():
		var progression := ClassTraining.new()
		_content.add_child(progression)
		progression.ritual_completed.connect(func(message: String): _populate(c, message))
		progression.configure(c, func(): _populate(c), ritual_message)
	if ClassTraining.has_fighter_training(c):
		var training := FighterTraining.new()
		_content.add_child(training)
		training.configure(c, func(): _populate(c))
	_add_heading("Standing choices")
	var revival_choice := CheckBox.new()
	revival_choice.name = "RevivalWillingness"
	revival_choice.text = "Accept magical revival if I die"
	revival_choice.button_pressed = c.revival_willing
	revival_choice.toggled.connect(func(accepted): c.revival_willing = accepted)
	_content.add_child(revival_choice)
	var willing_row := HBoxContainer.new()
	willing_row.add_theme_constant_override("separation", 10)
	var willing_label := Label.new()
	willing_label.text = "Willing target for allies' spells:"
	willing_row.add_child(willing_label)
	var willingness_choice := OptionButton.new()
	willingness_choice.name = "TargetWillingness"
	willingness_choice.add_item("Not set (counts as no)")
	willingness_choice.add_item("Yes")
	willingness_choice.add_item("No")
	willingness_choice.selected = ["unknown", "willing", "unwilling"].find(c.willingness)
	willingness_choice.item_selected.connect(func(index: int): c.willingness = ["unknown", "willing", "unwilling"][index])
	willing_row.add_child(willingness_choice)
	_content.add_child(willing_row)
	_tag("growth")

	UiThemeProfile.current().style(_content)
	PaperTheme.ink(_content)
	show_page(page)


func _ability_grid(c: Character) -> GridContainer:
	var grid := GridContainer.new()
	grid.name = "AbilityGrid"
	grid.columns = 6
	grid.add_theme_constant_override("h_separation", 8)
	for ab in AbilityScores.ABILITIES:
		var score: int = c.ability_scores.get_score(ab)
		var mod: int = c.ability_scores.get_ability_modifier(ab)
		var prof: bool = c.is_proficient_in_save(ab)
		var save := mod + (c.proficiency_bonus if prof else 0)
		var cell := PanelContainer.new()
		cell.name = "Ability_%s" % ab
		cell.theme_type_variation = "CardPanel"
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var box := VBoxContainer.new()
		box.add_theme_constant_override("separation", 0)
		cell.add_child(box)
		for line in [[ab, 14], ["%+d" % mod, 28], ["score %d" % score, 13], ["save %+d%s" % [save, " ●" if prof else ""], 14]]:
			var label := Label.new()
			label.text = str(line[0])
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			label.add_theme_font_size_override("font_size", int(line[1]))
			box.add_child(label)
		grid.add_child(cell)
	return grid


func _columns(lines: Array[String], count: int, node_name: String) -> GridContainer:
	var grid := GridContainer.new()
	grid.name = node_name
	grid.columns = count
	grid.add_theme_constant_override("h_separation", 24)
	for line in lines:
		var label := Label.new()
		label.text = line
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(label)
	return grid

func _choose_wild_shape_form(character: Character) -> void:
	if character == null:
		return
	var forms := DruidRules.form_options(character)
	if forms.is_empty():
		var message := Label.new()
		message.text = "No known eligible Beast forms. Learn a form under Class Progression outside combat."
		message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_content.add_child(message)
		return
	if GameManager.test_mode:
		if DruidRules.is_shaped(character):
			DruidRules.revert(character)
		else:
			DruidRules.transform(character, str(forms[0].get("id", "")))
		_populate(character)
		return
	var menu := PopupMenu.new()
	var item_forms: Dictionary = {}
	var next_id := 1
	if DruidRules.is_shaped(character):
		menu.add_item("Return to normal form", 0)
	for form in forms:
		menu.add_item("Become %s" % str(form.get("name", form.get("id", "Beast"))), next_id)
		item_forms[next_id] = str(form.get("id", ""))
		next_id += 1
	_content.add_child(menu)
	menu.id_pressed.connect(func(id: int):
		if id == 0:
			DruidRules.revert(character)
		else:
			_choose_wild_shape_equipment(character, str(item_forms.get(id, "")))
			menu.queue_free()
			return
		_populate(character)
		menu.queue_free()
	)
	menu.popup_hide.connect(func(): menu.queue_free())
	ModalSurface.show_title(menu)
	menu.popup_centered(Vector2i(320, 200))


func _choose_wild_shape_equipment(character: Character, form_id: String) -> void:
	var menu := PopupMenu.new()
	var options := DruidRules.equipment_options(character, DruidRules.form_data(form_id))
	for index in options.size():
		menu.add_item(SpellCastChoices.EQUIPMENT_LABELS[options[index]], index)
	menu.id_pressed.connect(func(id: int):
		if GameManager.current_state != GameManager.GameState.COMBAT:
			var result := DruidRules.transform(character, form_id, options[id])
			_populate(character, str(result.get("message", "")))
		menu.queue_free()
	)
	menu.popup_hide.connect(menu.queue_free)
	_content.add_child(menu)
	ModalSurface.show_title(menu)
	menu.popup_centered(Vector2i(330, 160))


func _add_heading(header: String) -> void:
	var h := Label.new()
	h.text = header
	h.theme_type_variation = "HeadingLabel"
	_content.add_child(h)


func _add_section(header: String, lines: Array[String]) -> void:
	_add_heading(header)
	var body := Label.new()
	body.text = "\n".join(lines)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_content.add_child(body)


func _add_mini_override_row(c: Character) -> void:
	_add_heading("Miniature Figure")
	var row := HBoxContainer.new()
	row.name = "MiniOverrideRow"
	row.add_theme_constant_override("separation", 8)
	var picker := OptionButton.new()
	picker.name = "MiniOverrideSelect"
	picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var auto_id := MiniCatalog.auto_id_for(c.race_id, c.class_id)
	var auto_label := "Auto — %s" % (MiniCatalog.display_label(auto_id) if not auto_id.is_empty() else "Classic StatSculpt Pawn")
	picker.add_item(auto_label)
	picker.set_item_metadata(0, "")
	var selected_idx := 0
	for opt in MiniCatalog.list_options():
		var idx := picker.item_count
		picker.add_item(str(opt["label"]))
		picker.set_item_metadata(idx, str(opt["id"]))
		if c.mini_override == str(opt["id"]):
			selected_idx = idx
	var classic_idx := picker.item_count
	picker.add_item(MiniCatalog.display_label(MiniCatalog.STAT_SCULPT_OVERRIDE))
	picker.set_item_metadata(classic_idx, MiniCatalog.STAT_SCULPT_OVERRIDE)
	if c.mini_override == MiniCatalog.STAT_SCULPT_OVERRIDE:
		selected_idx = classic_idx
	picker.selected = selected_idx
	picker.item_selected.connect(func(idx: int) -> void:
		c.mini_override = str(picker.get_item_metadata(idx))
	)
	row.add_child(picker)
	_content.add_child(row)


func _clear_content() -> void:
	for child in _content.get_children():
		child.queue_free()

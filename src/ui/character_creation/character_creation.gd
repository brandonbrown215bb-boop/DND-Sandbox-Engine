## Character Creation State UI Controller
## Coordinates the step-by-step hot-seat character creation for all players.
## Steps: Race -> Class -> Background -> Ability Scores -> Equipment -> Summary.
extends Control

# Step enums
enum CreationStep { RACE, CLASS, BACKGROUND, STATS, EQUIPMENT, SUMMARY }

# Node references
@onready var title_label: Label = $Panel/MarginContainer/VBoxContainer/Header/TitleLabel
@onready var step_label: Label = $Panel/MarginContainer/VBoxContainer/Header/StepLabel
@onready var current_player_label: Label = $Panel/MarginContainer/VBoxContainer/Header/CurrentPlayerLabel

# Step panels
@onready var race_panel: ScrollContainer = $Panel/MarginContainer/VBoxContainer/ContentArea/RacePanel
@onready var class_panel: ScrollContainer = $Panel/MarginContainer/VBoxContainer/ContentArea/ClassPanel
@onready var stats_panel: MarginContainer = $Panel/MarginContainer/VBoxContainer/ContentArea/StatsPanel
@onready var equip_panel: ScrollContainer = $Panel/MarginContainer/VBoxContainer/ContentArea/EquipPanel
@onready var summary_panel: PanelContainer = $Panel/MarginContainer/VBoxContainer/ContentArea/SummaryPanel

# Card lists / Grids
@onready var race_grid: GridContainer = $Panel/MarginContainer/VBoxContainer/ContentArea/RacePanel/RaceGrid
@onready var class_grid: GridContainer = $Panel/MarginContainer/VBoxContainer/ContentArea/ClassPanel/ClassGrid
@onready var equip_list: VBoxContainer = $Panel/MarginContainer/VBoxContainer/ContentArea/EquipPanel/EquipList

# Stat inputs (point buy)
@onready var stat_points_label: Label = $Panel/MarginContainer/VBoxContainer/ContentArea/StatsPanel/VBoxContainer/PointsLabel
@onready var stat_rows: VBoxContainer = $Panel/MarginContainer/VBoxContainer/ContentArea/StatsPanel/VBoxContainer/StatRows

# Summary Info
@onready var summary_name_label: Label = $Panel/MarginContainer/VBoxContainer/ContentArea/SummaryPanel/VBoxContainer/GridContainer/ValName
@onready var summary_race_label: Label = $Panel/MarginContainer/VBoxContainer/ContentArea/SummaryPanel/VBoxContainer/GridContainer/ValRace
@onready var summary_class_label: Label = $Panel/MarginContainer/VBoxContainer/ContentArea/SummaryPanel/VBoxContainer/GridContainer/ValClass
@onready var summary_stats_label: RichTextLabel = $Panel/MarginContainer/VBoxContainer/ContentArea/SummaryPanel/VBoxContainer/GridContainer/ValStats
@onready var summary_equip_label: RichTextLabel = $Panel/MarginContainer/VBoxContainer/ContentArea/SummaryPanel/VBoxContainer/GridContainer/ValEquip

# Navigation
@onready var btn_back: Button = $Panel/MarginContainer/VBoxContainer/Footer/BtnBack
@onready var btn_next: Button = $Panel/MarginContainer/VBoxContainer/Footer/BtnNext
@onready var btn_rand: Button = $Panel/MarginContainer/VBoxContainer/Footer/BtnRand

# Internal tracking state
var current_player_idx: int = 0
var current_step: CreationStep = CreationStep.RACE

# Temporary selections for the active player being built
var selected_name: String = ""
var selected_race_id: String = ""
var selected_class_id: String = ""
var selected_stats: AbilityScores = AbilityScores.new()
var _ability_generation_method := "point_buy"
var _ability_generation_seed := 0
var _ability_generation_results: Array[int] = []
var _ability_generation_assignments: Array[String] = []
var _stat_method_row_added := false
var _generation_assignment_row: HBoxContainer
var _generation_assignment_controls: Array[OptionButton] = []
var _standard_method_button: Button
var _random_method_button: Button
var _point_buy_method_button: Button
var selected_equipment: Array[String] = []
var cleric_creation_choices := {"skills": ["", ""], "tools": [], "equipment": "equipment"}
var cleric_divine_order := ""
var bard_creation_choices := {"skills": ["", "", ""], "tools": ["", "", ""], "instrument": "", "equipment": "equipment"}
## G2: source-defined skill/tool picks for classes that opt in by data.
var class_creation_choices := {}
## Data-driven level-1 creation feature choices (feature_id -> option_id).
var creation_feature_choices: Dictionary = {}
## CXM-04: the chosen background and its picks (see BackgroundRules.choices_error).
var selected_background_id := ""
var background_choices := {"abilities": {}, "tools": [], "equipment": "equipment"}
var selected_languages: Array[String] = []
var _background_panel: ScrollContainer
var _background_list: VBoxContainer
## CXM-62: data-driven 2024 species choices (size, lineage, spellcasting ability, skill, extra origin feat).
var selected_species_choices := {}
var _species_choices_box: VBoxContainer
var selected_mini_override: String = ""
var _mini_picker_box: HBoxContainer
var _mini_picker: OptionButton
var _mini_preview: MiniPreviewWidget

# List of loaded data
var races_data: Array = []
var classes_data: Array = []
var _name_input: LineEdit
var _detail_title: Label
var _detail_text: RichTextLabel
var _live_summary: Label
var _step_buttons: Array[Button] = []
const CLASS_INTROS := {
	"barbarian": "A fierce frontline warrior whose rage fuels strength and endurance.",
	"bard": "A versatile performer who supports allies with inspiration and magic.",
	"cleric": "A divine spellcaster who protects the party and channels sacred power.",
	"druid": "A guardian of nature who blends primal magic with animal forms.",
	"fighter": "A weapon specialist with durable defenses and flexible combat training.",
	"monk": "A mobile martial artist who turns discipline into swift strikes.",
	"paladin": "An armored champion who combines weapon attacks with divine magic.",
	"ranger": "A wilderness hunter who mixes tracking, weapon skill, and nature magic.",
	"rogue": "A precise opportunist who relies on agility, skills, and well-timed attacks.",
	"sorcerer": "An innate spellcaster who shapes magic through personal power.",
	"warlock": "A pact-bound spellcaster whose patron grants distinctive arcane gifts.",
	"wizard": "A scholarly spellcaster who builds a broad repertoire through a spellbook."
}

static func uses_musical_instrument_tools(class_data: Dictionary) -> bool:
	return "musical_instrument" in class_data.get("spellcasting_focus_kinds", []) and int(class_data.get("tool_choices", {}).get("pick", 0)) > 0


static func creation_feature_choice(class_data: Dictionary) -> Dictionary:
	var level_one: Array = class_data.get("features_by_level", {}).get("1", [])
	var is_holy_focus: bool = "holy" in class_data.get("spellcasting_focus_kinds", [])
	for feature in level_one:
		if not feature is Dictionary:
			continue
		for effect in feature.get("effects", []):
			if not effect is Dictionary or str(effect.get("type", "")) != "feature_choice":
				continue
			if bool(feature.get("creation_choice", false)) or bool(effect.get("creation_choice", false)) or is_holy_focus:
				return {
					"id": str(feature.get("id", "")),
					"name": str(feature.get("name", "Class Option")),
					"options": effect.get("options", []),
				}
	return {}


static func creation_feature_choice_option_ids(choice_feature: Dictionary) -> Array[String]:
	var ids: Array[String] = []
	for option in choice_feature.get("options", []):
		if option is Dictionary:
			var option_id := str(option.get("id", ""))
			if not option_id.is_empty():
				ids.append(option_id)
	return ids


static func creation_feature_option_label(option: Dictionary) -> String:
	var title := str(option.get("name", option.get("id", "")))
	var explicit_desc := str(option.get("description", ""))
	if not explicit_desc.is_empty():
		return "%s — %s" % [title, explicit_desc]
	var parts: Array[String] = []
	for effect in option.get("effects", []):
		if not effect is Dictionary:
			continue
		var etype := str(effect.get("type", ""))
		if etype == "proficiency_grant":
			var grant_parts: Array[String] = []
			var weapons: Array = effect.get("weapon_proficiencies", [])
			if not weapons.is_empty():
				grant_parts.append("%s weapons" % ", ".join(weapons.map(func(w): return str(w).capitalize())))
			var armors: Array = effect.get("armor_proficiencies", [])
			if not armors.is_empty():
				grant_parts.append("%s Armor" % ", ".join(armors.map(func(a): return str(a).capitalize())))
			if not grant_parts.is_empty():
				parts.append(" and ".join(grant_parts))
		elif etype == "spellcasting_capacity_bonus":
			var kind := str(effect.get("kind", "cantrips"))
			var amt := int(effect.get("amount", 1))
			if kind == "cantrips" and amt == 1:
				parts.append("extra cantrip")
			else:
				parts.append("+%d %s" % [amt, kind.replace("_", " ")])
		elif etype == "ability_check_bonus":
			var skills: Array = effect.get("skills", [])
			if not skills.is_empty():
				parts.append("%s bonus" % "/".join(skills.map(func(s): return str(s))))
	return "%s — %s" % [title, " and ".join(parts)] if not parts.is_empty() else title


static func has_special_training_step(class_data: Dictionary) -> bool:
	return uses_musical_instrument_tools(class_data) or not creation_feature_choice(class_data).is_empty()


static func equipment_step_title(class_data: Dictionary) -> String:
	if uses_musical_instrument_tools(class_data):
		return "Step 5: Skills, Instruments and Equipment"
	var choice_feature := creation_feature_choice(class_data)
	if not choice_feature.is_empty():
		return "Step 5: %s, Skills and Equipment" % str(choice_feature.get("name", "Class Option"))
	return "Step 5: Starting Equipment"


static func tool_choice_heading(class_data: Dictionary) -> String:
	var pick := int(class_data.get("tool_choices", {}).get("pick", 0))
	if uses_musical_instrument_tools(class_data):
		return "Choose three instrument proficiencies" if pick == 3 else ("Choose 1 instrument proficiency" if pick == 1 else "Choose %d instrument proficiencies" % pick)
	return "Choose %d tool proficiency" % pick


static func tool_choice_placeholder(class_data: Dictionary) -> String:
	return "Choose an instrument proficiency" if uses_musical_instrument_tools(class_data) else "Choose a tool proficiency"


func _set_creation_feature_choice(feature_id: String, option_id: String) -> void:
	creation_feature_choices[feature_id] = option_id
	cleric_divine_order = option_id


func _get_creation_feature_choice(feature_id: String) -> String:
	return str(creation_feature_choices.get(feature_id, cleric_divine_order))


func _ready() -> void:
	_build_grimoire_spread()
	# Connect buttons
	btn_back.pressed.connect(_on_back_pressed)
	btn_next.pressed.connect(_on_next_pressed)
	btn_rand.pressed.connect(_on_randomize_pressed)

	races_data = DataLoader.get_all_races()
	classes_data = DataLoader.get_all_classes()

	# Start with Player 0
	current_player_idx = 0
	_start_player_creation()


func _build_grimoire_spread() -> void:
	# UI direction step 5: creation is a paper spread on the walnut table.
	var profile := UiThemeProfile.current()
	theme = PaperTheme.theme()
	profile.style(self)
	$Background.color = Color(0.13, 0.08, 0.05)
	var outer := $Panel/MarginContainer/VBoxContainer
	step_label.hide()
	var steps := HBoxContainer.new()
	outer.add_child(steps)
	outer.move_child(steps, 1)
	for index in 6:
		var button := Button.new()
		button.text = ["Species", "Class", "Background", "Abilities", "Equipment", "Review"][index]
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.custom_minimum_size.y = 44
		button.theme_type_variation = "PaperTab"
		button.toggle_mode = true
		button.pressed.connect(func():
			if index <= int(current_step):
				current_step = index as CreationStep
				_update_step_ui()
		)
		steps.add_child(button)
		_step_buttons.append(button)
	var area := $Panel/MarginContainer/VBoxContainer/ContentArea
	var spread := HBoxContainer.new()
	spread.add_theme_constant_override("separation", 24)
	spread.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer.add_child(spread)
	outer.move_child(spread, 3)
	area.reparent(spread)
	area.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	area.size_flags_stretch_ratio = 1.5
	area.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	spread.add_child(VSeparator.new())
	var page := PanelContainer.new()
	page.theme_type_variation = "CardPanel"
	page.custom_minimum_size.x = 360
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spread.add_child(page)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	page.add_child(box)
	var label := Label.new()
	label.text = "Character name"
	box.add_child(label)
	_name_input = LineEdit.new()
	_name_input.custom_minimum_size.y = 44
	_name_input.max_length = 48
	_name_input.text_changed.connect(func(value):
		selected_name = value
		_check_next_step_validity()
		_refresh_spread()
	)
	box.add_child(_name_input)
	box.add_child(HSeparator.new())
	_detail_title = Label.new()
	_detail_title.theme_type_variation = "TitleLabel"
	box.add_child(_detail_title)
	_detail_text = RichTextLabel.new()
	_detail_text.bbcode_enabled = true
	_detail_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(_detail_text)
	_species_choices_box = VBoxContainer.new()
	_species_choices_box.name = "SpeciesChoicesBox"
	_species_choices_box.visible = false
	box.add_child(_species_choices_box)
	_live_summary = Label.new()
	_live_summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_live_summary)
	_background_panel = equip_panel.duplicate() # Same scrolling list layout as the equipment step.
	_background_panel.name = "BackgroundPanel"
	_background_list = _background_panel.get_child(0)
	_background_list.name = "BackgroundList"
	equip_panel.add_sibling(_background_panel)
	race_grid.columns = 2
	class_grid.columns = 2
	for grid in [race_grid, class_grid]:
		grid.add_theme_constant_override("v_separation", 8)
	# Review: one scroll for the whole summary, no inner scrollbars, and no
	# Name row (the name field sits right beside it).
	var summary_box := summary_panel.get_child(0) as Control
	var summary_scroll := ScrollContainer.new()
	summary_scroll.name = "SummaryScroll"
	summary_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	summary_panel.add_child(summary_scroll)
	summary_box.reparent(summary_scroll)
	summary_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for rich in [summary_stats_label, summary_equip_label]:
		rich.fit_content = true
		rich.scroll_active = false
	summary_name_label.hide()
	summary_name_label.get_parent().get_node("LblName").hide()
	btn_next.theme_type_variation = "PrimaryButton"
	$Panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	resized.connect(_resize_spread)
	_resize_spread()

func _resize_spread() -> void:
	$Panel.size = Vector2(minf(1280, size.x - 48), minf(840, size.y - 48))
	$Panel.position = (size - $Panel.size) / 2


## A picker that shows only its current value ("INT", "Spare the Dying") says
## nothing about what it picks. Pickers whose first entry is "Choose ..." get
## that phrase as a caption above them, once.
func _caption_pickers(root: Node) -> void:
	for picker in root.find_children("*", "OptionButton", true, false):
		if picker.item_count == 0 or not picker.get_item_text(0).begins_with("Choose "):
			continue
		var parent := picker.get_parent()
		if not parent is VBoxContainer or picker.is_queued_for_deletion():
			continue
		var index: int = picker.get_index()
		if index > 0 and parent.get_child(index - 1).has_meta("picker_caption"):
			continue
		var caption := Label.new()
		caption.set_meta("picker_caption", true)
		caption.text = picker.get_item_text(0).trim_prefix("Choose ")
		caption.text = caption.text.substr(0, 1).to_upper() + caption.text.substr(1)
		caption.theme_type_variation = "MutedLabel"
		parent.add_child(caption)
		parent.move_child(caption, index)


func _refresh_spread() -> void:
	if _detail_text == null: return
	var race := DataLoader.get_race(selected_race_id)
	var cls := DataLoader.get_character_class(selected_class_id)
	var background := DataLoader.get_background(selected_background_id)
	var selection: Dictionary = race if current_step == CreationStep.RACE else background if current_step == CreationStep.BACKGROUND else cls
	_detail_title.text = str(selection.get("name", "Your adventurer"))
	_detail_text.text = str(selection.get("description", "Select an option to see what it gives your character."))
	if current_step == CreationStep.RACE:
		pass # CXM-04: ability increases come from the background, so legacy species bonuses aren't advertised.
	elif current_step == CreationStep.BACKGROUND:
		if not background.is_empty():
			var kit: Array[String] = []
			var kit_counts := _gear_counts(background.get("starting_equipment", []))
			for id in kit_counts: kit.append(_gear_label(id, kit_counts[id]))
			if background.get("starting_equipment_includes_tool_choice", false) == true: kit.append("your chosen tool")
			var tool_text := ", ".join(_instrument_names(background.get("tool_proficiency_grants", [])))
			if background.has("tool_choices"): tool_text = "one of " + ", ".join(_instrument_names(background.tool_choices.from))
			_detail_text.text += "\n\nAbility scores: %s (+2 and +1, or +1 to each)\nOrigin feat: %s\nSkills: %s\nTool proficiency: %s\n\nEquipment\n%s and %d GP, or %d GP" % [", ".join(background.ability_options), FeatRules.label(str(background.origin_feat)), ", ".join(background.skills), tool_text, ", ".join(kit), int(background.starting_gold), int(background.starting_gold_alternative)]
	elif not cls.is_empty():
		_detail_text.text = str(CLASS_INTROS.get(selected_class_id, cls.get("description", "")))
		var armor: Array = cls.get("armor_proficiencies", [])
		_detail_text.text += "\n\nPrimary ability: %s\nHit die: %s\nArmor training: %s" % [cls.get("primary_ability", "See class details"), cls.get("hit_die", ""), ", ".join(armor) if not armor.is_empty() else "None"]
		var gear: Array[String] = []
		var gear_counts := _gear_counts(_starting_gear_ids())
		for id in gear_counts:
			gear.append(_gear_label(id, gear_counts[id]))
		_detail_text.text += "\n\nStarting equipment\n" + ", ".join(gear)
	_live_summary.text = "%s\n%s · %s · %s\n%s" % [selected_name, race.get("name", "Species pending"), cls.get("name", "Class pending"), background.get("name", "Background pending"), "Starting gear: %d items" % (_starting_gear_ids().size() + _background_gear_ids().size())]


func _start_player_creation() -> void:

	var player := PlayerManager.get_player(current_player_idx)
	current_player_label.text = "%s's Character Creation" % player.get("name", "Player")
	
	# Generate a random default name matching player index
	selected_name = "Hero %d" % (current_player_idx + 1)
	_name_input.text = selected_name
	selected_race_id = ""
	selected_class_id = ""
	selected_stats = AbilityScores.new()
	_ability_generation_method = "point_buy"
	_ability_generation_seed = 0
	_ability_generation_results.clear()
	_ability_generation_assignments.clear()
	selected_origin_feat = ""
	origin_feat_picks = []
	_reset_origin_feat_spell_picks()
	selected_background_id = ""
	selected_mini_override = ""
	background_choices = {"abilities": {}, "tools": [], "equipment": "equipment"}
	selected_species_choices = {}
	if _generation_assignment_row != null: _generation_assignment_row.hide()
	selected_equipment.clear()
	selected_languages.clear()
	cleric_creation_choices = {"skills": ["", ""], "tools": [], "equipment": "equipment"}
	cleric_divine_order = ""
	bard_creation_choices = {"skills": ["", "", ""], "tools": ["", "", ""], "instrument": "", "equipment": "equipment"}
	class_creation_choices = {}
	creation_feature_choices = {}

	current_step = CreationStep.RACE
	_update_step_ui()


func _update_step_ui() -> void:
	var previous_focus := get_viewport().gui_get_focus_owner()
	# Hide all step panels
	race_panel.visible = false
	class_panel.visible = false
	_background_panel.visible = false
	stats_panel.visible = false
	equip_panel.visible = false
	summary_panel.visible = false

	# Configure footer buttons
	btn_back.disabled = (current_step == CreationStep.RACE)
	btn_next.text = "Next" if current_step != CreationStep.SUMMARY else "Confirm Character"
	
	# Validate step transitions
	_check_next_step_validity()

	match current_step:
		CreationStep.RACE:
			step_label.text = "Step 1: Choose Race"
			race_panel.visible = true
			_build_race_selection_ui()
			if _species_choices_box != null:
				_species_choices_box.visible = not selected_race_id.is_empty() and _species_choices_box.get_child_count() > 0
		CreationStep.CLASS:
			if _species_choices_box != null: _species_choices_box.visible = false
			step_label.text = "Step 2: Choose Class"
			class_panel.visible = true
			_build_class_selection_ui()
		CreationStep.BACKGROUND:
			if _species_choices_box != null: _species_choices_box.visible = false
			step_label.text = "Step 3: Choose Background"
			_background_panel.visible = true
			_build_background_ui()
		CreationStep.STATS:
			if _species_choices_box != null: _species_choices_box.visible = false
			step_label.text = "Step 4: Distribute Ability Scores (Point Buy)"
			stats_panel.visible = true
			_build_stats_point_buy_ui()
		CreationStep.EQUIPMENT:
			if _species_choices_box != null: _species_choices_box.visible = false
			step_label.text = equipment_step_title(DataLoader.get_character_class(selected_class_id))
			equip_panel.visible = true
			_build_equipment_ui()
			_refresh_spread()
		CreationStep.SUMMARY:
			if _species_choices_box != null: _species_choices_box.visible = false
			step_label.text = "Step 6: Review Summary"
			summary_panel.visible = true
			_build_summary_ui()
	for index in _step_buttons.size():
		var step_name: String = ["Species", "Class", "Background", "Abilities", "Equipment", "Review"][index]
		if index == CreationStep.EQUIPMENT:
			step_name = "Training & gear" if has_special_training_step(DataLoader.get_character_class(selected_class_id)) else "Equipment"
		# Done steps carry a tick; the open one is the raised tab.
		_step_buttons[index].text = ("✓ " if index < int(current_step) else "") + step_name
		_step_buttons[index].disabled = index > int(current_step)
		_step_buttons[index].set_pressed_no_signal(index == int(current_step))
	if _live_summary != null:
		_live_summary.visible = current_step != CreationStep.SUMMARY
	_refresh_spread()
	_caption_pickers(self)
	PaperTheme.ink(self)
	if is_instance_valid(previous_focus) and previous_focus.is_visible_in_tree():
		previous_focus.grab_focus()


func _check_next_step_validity() -> void:
	var is_valid := false
	match current_step:
		CreationStep.RACE:
			is_valid = not selected_race_id.is_empty()
		CreationStep.CLASS:
			is_valid = not selected_class_id.is_empty()
		CreationStep.BACKGROUND:
			_ensure_selected_languages()
			is_valid = BackgroundRules.choices_error(selected_background_id, background_choices).is_empty() and CommunicationRules.creation_languages_error(selected_languages, selected_race_id, selected_class_id).is_empty()
		CreationStep.STATS:
			is_valid = _ability_choice_error().is_empty()
		CreationStep.EQUIPMENT:
			is_valid = _ability_choice_error().is_empty() and _creation_choice_error().is_empty()
		CreationStep.SUMMARY:
			is_valid = _ability_choice_error().is_empty() and _creation_choice_error().is_empty()
	
	btn_next.disabled = not is_valid
	if selected_name.strip_edges().is_empty():
		btn_next.disabled = true


# --- UI Builders ---

func _build_race_selection_ui() -> void:
	if race_grid.get_child_count() > 0:
		for button in race_grid.get_children():
			button.theme_type_variation = "PrimaryButton" if button.get_meta("choice_id") == selected_race_id else "Button"
		_build_species_choices_ui()
		return
	for record in races_data:
		var id := str(record.get("id", ""))
		var button := Button.new()
		button.text = str(record.get("name", id))
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.custom_minimum_size = Vector2(0, 48)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.theme_type_variation = "PrimaryButton" if selected_race_id == id else "Button"
		button.set_meta("choice_id", id)
		button.tooltip_text = str(record.get("description", ""))
		button.pressed.connect(func():
			if selected_race_id != id:
				selected_race_id = id
				selected_species_choices = SpeciesRules.default_choices(id)
			_update_step_ui()
		)
		race_grid.add_child(button)
	_build_species_choices_ui()


func _build_species_choices_ui() -> void:
	if _species_choices_box == null:
		return
	for child in _species_choices_box.get_children():
		_species_choices_box.remove_child(child)
		child.queue_free()
	if selected_race_id.is_empty():
		return
	if selected_species_choices.is_empty():
		selected_species_choices = SpeciesRules.default_choices(selected_race_id)
	var sizes := SpeciesRules.size_options(selected_race_id)
	if sizes.size() > 1:
		var lbl := Label.new()
		lbl.text = "Size"
		_species_choices_box.add_child(lbl)
		var size_sel := OptionButton.new()
		size_sel.name = "SpeciesSize"
		for s in sizes:
			size_sel.add_item(s.capitalize())
			size_sel.set_item_metadata(size_sel.item_count - 1, s)
			if str(selected_species_choices.get("size", "")) == s:
				size_sel.select(size_sel.item_count - 1)
		size_sel.item_selected.connect(func(idx: int):
			selected_species_choices["size"] = str(size_sel.get_item_metadata(idx))
			_check_next_step_validity()
		)
		_species_choices_box.add_child(size_sel)
	var lineages := SpeciesRules.lineage_options(selected_race_id)
	if not lineages.is_empty():
		var lbl := Label.new()
		lbl.text = str(SpeciesRules.choice_schema(selected_race_id).get("lineage", {}).get("label", "Lineage"))
		_species_choices_box.add_child(lbl)
		var lin_sel := OptionButton.new()
		lin_sel.name = "SpeciesLineage"
		var keys: Array = lineages.keys()
		keys.sort()
		for k in keys:
			var opt: Dictionary = lineages[k]
			lin_sel.add_item(str(opt.get("name", k)))
			lin_sel.set_item_metadata(lin_sel.item_count - 1, str(k))
			if str(selected_species_choices.get("lineage", "")) == str(k):
				lin_sel.select(lin_sel.item_count - 1)
		lin_sel.item_selected.connect(func(idx: int):
			selected_species_choices["lineage"] = str(lin_sel.get_item_metadata(idx))
			_check_next_step_validity()
		)
		_species_choices_box.add_child(lin_sel)
	var abilities := SpeciesRules.spellcasting_ability_options(selected_race_id)
	if not abilities.is_empty():
		var lbl := Label.new()
		lbl.text = "Lineage Spellcasting Ability"
		_species_choices_box.add_child(lbl)
		var ab_sel := OptionButton.new()
		ab_sel.name = "SpeciesSpellcastingAbility"
		for a in abilities:
			ab_sel.add_item(a)
			ab_sel.set_item_metadata(ab_sel.item_count - 1, a)
			if str(selected_species_choices.get("spellcasting_ability", "")) == a:
				ab_sel.select(ab_sel.item_count - 1)
		ab_sel.item_selected.connect(func(idx: int):
			selected_species_choices["spellcasting_ability"] = str(ab_sel.get_item_metadata(idx))
			_check_next_step_validity()
		)
		_species_choices_box.add_child(ab_sel)
	var skills := SpeciesRules.skill_options(selected_race_id)
	if not skills.is_empty():
		var lbl := Label.new()
		lbl.text = str(SpeciesRules.choice_schema(selected_race_id).get("skill", {}).get("label", "Species Skill"))
		_species_choices_box.add_child(lbl)
		var sk_sel := OptionButton.new()
		sk_sel.name = "SpeciesSkill"
		for sk in skills:
			sk_sel.add_item(sk)
			sk_sel.set_item_metadata(sk_sel.item_count - 1, sk)
			if str(selected_species_choices.get("skill", "")) == sk:
				sk_sel.select(sk_sel.item_count - 1)
		sk_sel.item_selected.connect(func(idx: int):
			selected_species_choices["skill"] = str(sk_sel.get_item_metadata(idx))
			_check_next_step_validity()
		)
		_species_choices_box.add_child(sk_sel)
	var feat_opts := SpeciesRules.origin_feat_options(selected_race_id)
	if not feat_opts.is_empty():
		var lbl := Label.new()
		lbl.text = str(SpeciesRules.choice_schema(selected_race_id).get("origin_feat", {}).get("label", "Species Origin Feat"))
		_species_choices_box.add_child(lbl)
		var ft_sel := OptionButton.new()
		ft_sel.name = "SpeciesOriginFeat"
		for f in feat_opts:
			ft_sel.add_item(FeatRules.label(f))
			ft_sel.set_item_metadata(ft_sel.item_count - 1, f)
			if str(selected_species_choices.get("origin_feat", "")) == f:
				ft_sel.select(ft_sel.item_count - 1)
		ft_sel.item_selected.connect(func(idx: int):
			selected_species_choices["origin_feat"] = str(ft_sel.get_item_metadata(idx))
			_check_next_step_validity()
		)
		_species_choices_box.add_child(ft_sel)


func _build_class_selection_ui() -> void:
	if class_grid.get_child_count() > 0:
		for button in class_grid.get_children():
			button.theme_type_variation = "PrimaryButton" if button.get_meta("choice_id") == selected_class_id else "Button"
		return
	for record in classes_data:
		var id := str(record.get("id", ""))
		var button := Button.new()
		button.text = str(record.get("name", id))
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.icon = UiThemeProfile.current().icons.get("spell" if not record.get("spell_list_ids", []).is_empty() else "attack")
		button.custom_minimum_size = Vector2(0, 48)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.theme_type_variation = "PrimaryButton" if selected_class_id == id else "Button"
		button.set_meta("choice_id", id)
		button.tooltip_text = str(CLASS_INTROS.get(id, record.get("description", "")))
		button.pressed.connect(func():
			if selected_class_id != id:
				bard_creation_choices = {"skills": ["", "", ""], "tools": ["", "", ""], "instrument": "", "equipment": "equipment"}
				cleric_creation_choices = {"skills": ["", ""], "tools": [], "equipment": "equipment"}
				cleric_divine_order = ""
				class_creation_choices = {}
				creation_feature_choices = {}
			selected_class_id = id
			_update_step_ui()
		)
		class_grid.add_child(button)


var _stat_row_refs: Dictionary = {}  # ability -> {val: Label, dec: Button, inc: Button}


func _build_stats_point_buy_ui() -> void:
	# Build the stat rows ONCE. Rapid + / - clicks must not destroy and
	# recreate the buttons (queue_free mid-click storm drops every click but
	# the first). We keep stable references and only refresh their labels /
	# disabled state in _refresh_stats_ui().
	if not _stat_row_refs.is_empty():
		_refresh_stats_ui()
		return
	if not _stat_method_row_added:
		var method_row := HBoxContainer.new()
		_point_buy_method_button = Button.new()
		_point_buy_method_button.text = "Point Buy"
		_point_buy_method_button.pressed.connect(func(): _apply_point_buy_method())
		method_row.add_child(_point_buy_method_button)
		_standard_method_button = Button.new()
		_standard_method_button.text = "Use Standard Array"
		_standard_method_button.pressed.connect(func(): _apply_ability_array(AbilityScores.STANDARD_ARRAY, "standard_array", 0))
		method_row.add_child(_standard_method_button)
		_random_method_button = Button.new()
		_random_method_button.text = "Roll 4d6, drop lowest"
		_random_method_button.pressed.connect(func():
			_ability_generation_seed = int(Time.get_unix_time_from_system()) ^ randi()
			_ability_generation_results = AbilityScores.roll_generation(_ability_generation_seed)
			_apply_ability_array(_ability_generation_results, "random_4d6", _ability_generation_seed)
		)
		method_row.add_child(_random_method_button)
		stat_rows.add_child(method_row)
		stat_rows.move_child(method_row, 0)
		_generation_assignment_row = HBoxContainer.new()
		_generation_assignment_row.visible = false
		for result_index in 6:
			var assignment := OptionButton.new()
			assignment.name = "GenerationAssignment%d" % result_index
			for ability in AbilityScores.ABILITIES: assignment.add_item(ability)
			var assigned_ability: String = _ability_generation_assignments[result_index] if result_index < _ability_generation_assignments.size() else AbilityScores.ABILITIES[result_index]
			assignment.select(AbilityScores.ABILITIES.find(assigned_ability))
			assignment.item_selected.connect(func(_selected): _apply_generation_assignment())
			_generation_assignment_controls.append(assignment)
			_generation_assignment_row.add_child(assignment)
		stat_rows.add_child(_generation_assignment_row)
		stat_rows.move_child(_generation_assignment_row, 1)
		_stat_method_row_added = true
		var allowed_methods: Array = GameManager.active_campaign.get("ability_generation_methods", ["point_buy", "standard_array", "random_4d6"])
		_point_buy_method_button.disabled = "point_buy" not in allowed_methods
		_standard_method_button.disabled = "standard_array" not in allowed_methods
		_random_method_button.disabled = "random_4d6" not in allowed_methods

	var remaining_points := AbilityScores.POINT_BUY_TOTAL - selected_stats.get_point_buy_cost()
	stat_points_label.text = "Remaining Points: %d / %d" % [remaining_points, AbilityScores.POINT_BUY_TOTAL]

	for ability in AbilityScores.ABILITIES:
		var val := selected_stats.get_score(ability)
		var mod := AbilityScores.get_modifier(val)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 15)

		var lbl_name := Label.new()
		lbl_name.text = ability
		lbl_name.custom_minimum_size = Vector2(60, 0)
		row.add_child(lbl_name)

		var btn_dec := Button.new()
		btn_dec.text = "-"
		btn_dec.custom_minimum_size = Vector2(44, 44)
		btn_dec.pressed.connect(func():
			selected_stats.set_score(ability, selected_stats.get_score(ability) - 1)
			_refresh_stats_ui()
		)
		row.add_child(btn_dec)

		var lbl_val := Label.new()
		lbl_val.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl_val.custom_minimum_size = Vector2(80, 0)
		row.add_child(lbl_val)

		var btn_inc := Button.new()
		btn_inc.text = "+"
		btn_inc.custom_minimum_size = Vector2(44, 44)
		btn_inc.pressed.connect(func():
			selected_stats.set_score(ability, selected_stats.get_score(ability) + 1)
			_refresh_stats_ui()
		)
		row.add_child(btn_inc)

		stat_rows.add_child(row)
		_stat_row_refs[ability] = {"val": lbl_val, "dec": btn_dec, "inc": btn_inc}

	_refresh_stats_ui()


func _apply_ability_array(scores: Array, method: String, seed_value: int) -> void:
	if scores.size() != 6: return
	if method not in GameManager.active_campaign.get("ability_generation_methods", ["point_buy", "standard_array", "random_4d6"]): return
	# The roll button passes our own results array; copy it before clearing state.
	var captured_scores := scores.duplicate()
	_ability_generation_method = method
	_ability_generation_seed = seed_value
	_ability_generation_results.clear()
	for score in captured_scores: _ability_generation_results.append(int(score))
	_ability_generation_assignments.clear()
	for ability in AbilityScores.ABILITIES: _ability_generation_assignments.append(ability)
	for index in _generation_assignment_controls.size(): _generation_assignment_controls[index].select(index)
	_generation_assignment_row.visible = true
	_apply_generation_assignment()


func _apply_generation_assignment() -> void:
	var assignments: Array = []
	for control in _generation_assignment_controls: assignments.append(str(control.get_item_text(control.selected)))
	_ability_generation_assignments.assign(assignments)
	var result := AbilityScores.assign_generation(_ability_generation_results, assignments)
	if not bool(result.get("success", false)):
		stat_points_label.text = str(result.get("message", "Assign each generated score once."))
		btn_next.disabled = true
		return
	_ability_generation_assignments.clear()
	for ability in assignments: _ability_generation_assignments.append(str(ability))
	for ability in AbilityScores.ABILITIES: selected_stats.set_score(ability, int(result.scores[ability]))
	_refresh_stats_ui()


func _ability_generation_record() -> Dictionary:
	# Durable choices use plain arrays, matching their JSON-restored form.
	var results: Array = []
	results.append_array(_ability_generation_results)
	var assignments: Array = []
	if _ability_generation_method != "point_buy": assignments.append_array(_ability_generation_assignments)
	return {"method": _ability_generation_method, "seed": _ability_generation_seed, "results": results, "assigned_abilities": assignments}


func _apply_point_buy_method() -> void:
	if "point_buy" not in GameManager.active_campaign.get("ability_generation_methods", ["point_buy", "standard_array", "random_4d6"]): return
	_ability_generation_method = "point_buy"
	_ability_generation_seed = 0
	_ability_generation_results.clear()
	_ability_generation_assignments.clear()
	_generation_assignment_row.visible = false
	selected_stats = AbilityScores.new()
	_refresh_stats_ui()


## Update the stat row labels / disabled states in place (no rebuild), so
## rapid clicks on the same + / - button all register.
func _refresh_stats_ui() -> void:
	if _generation_assignment_row != null:
		_generation_assignment_row.visible = _ability_generation_method != "point_buy"
		for index in _generation_assignment_controls.size():
			var control := _generation_assignment_controls[index]
			var assigned: String = _ability_generation_assignments[index] if index < _ability_generation_assignments.size() else AbilityScores.ABILITIES[index]
			control.select(AbilityScores.ABILITIES.find(assigned))
			control.tooltip_text = "Assign score %d" % _ability_generation_results[index] if index < _ability_generation_results.size() else ""
	var remaining_points := AbilityScores.POINT_BUY_TOTAL - selected_stats.get_point_buy_cost()
	stat_points_label.text = "Remaining Points: %d / %d" % [remaining_points, AbilityScores.POINT_BUY_TOTAL] if _ability_generation_method == "point_buy" else ("Standard Array: %s" % ", ".join(AbilityScores.ABILITIES.map(func(a): return str(selected_stats.get_score(a)))) if _ability_generation_method == "standard_array" else "Seeded rolls: %s (seed %d)" % [", ".join(_ability_generation_results.map(func(v): return str(v))), _ability_generation_seed])
	for ability in AbilityScores.ABILITIES:
		var refs: Dictionary = _stat_row_refs.get(ability, {})
		if refs.is_empty():
			continue
		var val := selected_stats.get_score(ability)
		var mod := AbilityScores.get_modifier(val)
		refs["val"].text = "%d (%s)" % [val, AbilityScores.format_modifier(mod)]
		refs["dec"].disabled = _ability_generation_method != "point_buy" or val <= 8
		var cost_now = AbilityScores.POINT_BUY_COSTS.get(val, 0)
		var cost_next = AbilityScores.POINT_BUY_COSTS.get(val + 1, 999)
		var cost_diff = cost_next - cost_now
		refs["inc"].disabled = _ability_generation_method != "point_buy" or val >= 15 or remaining_points < cost_diff
	_check_next_step_validity()
	_refresh_spread()
	var allowed_methods: Array = GameManager.active_campaign.get("ability_generation_methods", ["point_buy", "standard_array", "random_4d6"])
	if _point_buy_method_button != null: _point_buy_method_button.disabled = "point_buy" not in allowed_methods
	if _standard_method_button != null: _standard_method_button.disabled = "standard_array" not in allowed_methods
	if _random_method_button != null: _random_method_button.disabled = "random_4d6" not in allowed_methods
	var error := _ability_choice_error()
	if not error.is_empty(): stat_points_label.text = error


func _ability_choice_error() -> String:
	if _ability_generation_method not in GameManager.active_campaign.get("ability_generation_methods", ["point_buy", "standard_array", "random_4d6"]): return "Choose an ability method permitted by this campaign."
	if _ability_generation_method == "point_buy": return "" if selected_stats.is_valid_point_buy() else "Choose valid point-buy scores."
	var record := _ability_generation_record()
	var error := AbilityScores.saved_generation_error({"creation_choices": {"ability_generation": record}})
	if not error.is_empty(): return "Assign each generated score to a different ability."
	var assigned := AbilityScores.assign_generation(_ability_generation_results, _ability_generation_assignments)
	return "" if assigned.get("scores", {}) == selected_stats.to_dict() else "Assign all six generated scores."


func _ensure_selected_languages() -> void:
	if CommunicationRules.creation_languages_error(selected_languages, selected_race_id, selected_class_id).is_empty():
		return
	selected_languages = CommunicationRules.default_creation_languages(selected_race_id, selected_class_id)


func _creation_choices() -> Dictionary:
	_ensure_selected_languages()
	var choices: Dictionary = _class_choices()
	choices["ability_generation"] = _ability_generation_record()
	choices["languages"] = selected_languages.duplicate()
	return choices


## Empty picks sized from the selected class's skill_choices/tool_choices/starting_equipment_choices.
func _class_choices() -> Dictionary:
	if class_creation_choices.is_empty():
		var data := DataLoader.get_character_class(selected_class_id)
		var skills: Array = []
		var tools: Array = []
		skills.resize(int(data.get("skill_choices", {}).get("pick", 0)))
		skills.fill("")
		var preset := ClassProgression.preset_creation_skills(selected_class_id, selected_race_id)
		for index in mini(preset.size(), skills.size()):
			skills[index] = preset[index]
		tools.resize(int(data.get("tool_choices", {}).get("pick", 0)))
		tools.fill("")
		class_creation_choices = {"skills": skills, "tools": tools, "equipment": "equipment"}
		for slot in data.get("starting_equipment_choices", []):
			if slot is Dictionary and slot.has("key"):
				class_creation_choices[str(slot.key)] = ""
		if uses_musical_instrument_tools(data):
			bard_creation_choices = class_creation_choices
		if not creation_feature_choice(data).is_empty():
			cleric_creation_choices = class_creation_choices
	return class_creation_choices


func _creation_choice_error() -> String:
	var error := _class_choice_error()
	if error.is_empty(): error = _background_error()
	return error if not error.is_empty() else _origin_feat_error()


## CXM-04: the Background step can't be passed without a legal background. Only
## a direct step jump (tests) reaches Confirm without one; that character is
## made the legacy way, with species ability bonuses and no background.
func _background_error() -> String:
	if selected_background_id.is_empty(): return ""
	var class_skills: Array = _creation_choices().get("skills", []) if ClassProgression.uses_creation_choices(selected_class_id) else []
	return BackgroundRules.creation_error(selected_background_id, background_choices, selected_stats, selected_race_id, class_skills, _starting_gear_ids())


func _background_gear_ids() -> Array:
	return BackgroundRules.starting_items(selected_background_id, background_choices)


func _select_background(id: String) -> void:
	if id != selected_background_id:
		var data := DataLoader.get_background(id)
		selected_background_id = id
		_reset_origin_feat_spell_picks()
		var tools: Array = []
		tools.resize(int(data.get("tool_choices", {}).get("pick", 0)))
		tools.fill("")
		background_choices = {"abilities": {}, "tools": tools, "equipment": "equipment"}
		var class_skills: Array = _creation_choices().get("skills", []) if ClassProgression.uses_creation_choices(selected_class_id) else []
		for index in class_skills.size(): # A class pick the background now gives must be chosen again.
			if class_skills[index] in data.skills: class_skills[index] = ""
	_update_step_ui()


func _build_background_ui() -> void:
	for child in _background_list.get_children():
		_background_list.remove_child(child)
		child.queue_free()
	var grid := GridContainer.new()
	grid.columns = 2
	_background_list.add_child(grid)
	for record in DataLoader.get_all_backgrounds():
		var id := str(record.id)
		var button := Button.new()
		button.name = "Background_%s" % id
		button.text = str(record.name)
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.custom_minimum_size = Vector2(0, 48)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.theme_type_variation = "PrimaryButton" if id == selected_background_id else "Button"
		button.tooltip_text = str(record.get("description", ""))
		button.pressed.connect(func(): _select_background(id))
		grid.add_child(button)
	var data := DataLoader.get_background(selected_background_id)
	if data.is_empty(): return
	var status := Label.new()
	status.name = "BackgroundStatus"
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.text = BackgroundRules.choices_error(selected_background_id, background_choices)
	_background_list.add_child(status)
	var changed := func():
		status.text = BackgroundRules.choices_error(selected_background_id, background_choices)
		_check_next_step_validity()
		_refresh_spread()
	var increases := OptionButton.new()
	increases.name = "BackgroundAbilities"
	increases.add_item("Choose your ability score increases")
	increases.set_item_metadata(0, {})
	for spread in BackgroundRules.ability_spreads(selected_background_id):
		increases.add_item(", ".join(spread.keys().map(func(ability): return "%s +%d" % [ability, spread[ability]])))
		increases.set_item_metadata(increases.item_count - 1, spread)
		if spread == background_choices.abilities: increases.select(increases.item_count - 1)
	increases.item_selected.connect(func(index: int):
		background_choices["abilities"] = increases.get_item_metadata(index).duplicate()
		changed.call()
	)
	_background_list.add_child(increases)
	for index in background_choices.tools.size():
		var selector := OptionButton.new()
		selector.name = "BackgroundTool%d" % (index + 1)
		selector.add_item("Choose a tool proficiency")
		selector.set_item_metadata(0, "")
		for tool_id in data.tool_choices.from:
			selector.add_item(str(DataLoader.get_item(tool_id).get("name", tool_id)))
			selector.set_item_metadata(selector.item_count - 1, tool_id)
			if background_choices.tools[index] == tool_id: selector.select(selector.item_count - 1)
		selector.item_selected.connect(func(item_index: int):
			background_choices.tools[index] = str(selector.get_item_metadata(item_index))
			changed.call()
		)
		_background_list.add_child(selector)
	var equipment := OptionButton.new()
	equipment.name = "BackgroundEquipment"
	equipment.add_item("Equipment and %d GP" % int(data.starting_gold))
	equipment.add_item("%d GP" % int(data.starting_gold_alternative))
	equipment.select(1 if background_choices.equipment == "gold" else 0)
	equipment.item_selected.connect(func(index: int):
		background_choices["equipment"] = "gold" if index == 1 else "equipment"
		changed.call()
	)
	_background_list.add_child(equipment)
	_ensure_selected_languages()
	var lang_header := Label.new()
	lang_header.name = "CreationLanguagesLabel"
	lang_header.text = "Languages (%s + %d Standard):" % [", ".join(CommunicationRules.fixed_languages(selected_race_id, selected_class_id)), CommunicationRules.creation_language_count()]
	_background_list.add_child(lang_header)
	var lang_options := CommunicationRules.available_creation_languages(selected_race_id, selected_class_id)
	for lang_idx in selected_languages.size():
		var lang_picker := OptionButton.new()
		lang_picker.name = "CreationLanguage%d" % (lang_idx + 1)
		for lang_name in lang_options:
			lang_picker.add_item(lang_name)
			lang_picker.set_item_metadata(lang_picker.item_count - 1, lang_name)
			if selected_languages[lang_idx] == lang_name:
				lang_picker.select(lang_picker.item_count - 1)
		lang_picker.item_selected.connect(func(item_index: int):
			selected_languages[lang_idx] = str(lang_picker.get_item_metadata(item_index))
			var lang_err := CommunicationRules.creation_languages_error(selected_languages, selected_race_id, selected_class_id)
			status.text = lang_err if not lang_err.is_empty() else BackgroundRules.choices_error(selected_background_id, background_choices)
			_check_next_step_validity()
		)
		_background_list.add_child(lang_picker)


func _class_choice_error() -> String:
	if PermanentProgressionRules.enabled(selected_class_id):
		var error := PermanentProgressionRules.definition_error(DataLoader.get_character_class(selected_class_id))
		if not error.is_empty(): return error
		if not PermanentProgressionRules.can_fit(Character.new(), PermanentProgressionRules.expected_receipts([selected_class_id])):
			return "Starting equipment will not fit in the backpack. Choose another class."
		return ""
	var class_data := DataLoader.get_character_class(selected_class_id)
	var choice_feature := creation_feature_choice(class_data)
	if not choice_feature.is_empty():
		var valid_ids := creation_feature_choice_option_ids(choice_feature)
		if _get_creation_feature_choice(str(choice_feature.id)) not in valid_ids:
			return "Choose your %s." % str(choice_feature.get("name", "class option"))
	return ClassProgression.creation_choices_error(selected_class_id, selected_race_id, _creation_choices()) if ClassProgression.uses_creation_choices(selected_class_id) else ""


## Item id -> copies, in first-seen order, so 20 Arrows show as one row.
func _gear_counts(ids: Array) -> Dictionary:
	var counts := {}
	for id in ids:
		counts[str(id)] = int(counts.get(str(id), 0)) + 1
	return counts


func _gear_label(id: String, count: int) -> String:
	var item_name := str(DataLoader.get_item(id).get("name", id))
	return item_name if count == 1 else "%s ×%d" % [item_name, count]


func _starting_gear_ids() -> Array:
	if PermanentProgressionRules.enabled(selected_class_id):
		var gear: Array = []
		if not PermanentProgressionRules.definition_error(DataLoader.get_character_class(selected_class_id)).is_empty(): return gear
		for receipt in PermanentProgressionRules.expected_receipts([selected_class_id]).values():
			for grant in receipt.grants:
				if grant.type == "equipment_grant":
					for _copy in int(grant.quantity): gear.append(grant.item_id)
		return gear
	if _equipment_mode() == "gold":
		return []
	return ClassProgression.creation_starting_equipment(selected_class_id, _creation_choices() if ClassProgression.uses_creation_choices(selected_class_id) else {})


## Equipment-versus-GP option from the class-data choice.
func _equipment_mode() -> String:
	return str(_creation_choices()["equipment"]) if ClassProgression.uses_creation_choices(selected_class_id) else "equipment"


func _starting_gold() -> int:
	return ClassProgression.creation_starting_gold(selected_class_id, _creation_choices()) + BackgroundRules.starting_gold(selected_background_id, background_choices)


func _instrument_names(ids: Array) -> Array[String]:
	var names: Array[String] = []
	for id in ids:
		names.append(str(DataLoader.get_item(str(id)).get("name", id)))
	return names


## Batch 051: Origin feat (SRD 5.2.1 p.83), offered when Origin feats are loaded.
## G4: no feat is preselected (there is no background step yet), and a feat with
## proficiency_choices (Skilled, p.87) shows one picker per pick.
var selected_origin_feat := ""
var origin_feat_picks: Array = []
var origin_feat_spell_picks := {"ability": "", "cantrips": [], "spells": []}

func _reset_origin_feat_spell_picks() -> void:
	origin_feat_spell_picks = {"ability": "", "cantrips": [], "spells": []}

func _active_origin_feat_spec() -> String:
	if not selected_background_id.is_empty():
		return str(DataLoader.get_background(selected_background_id).get("origin_feat", ""))
	return selected_origin_feat

func _origin_feat_probe() -> Character:
	# Reviewer: build the probe exactly as Confirm builds the character, so every
	# creation grant (e.g. the Fighter's Athletics/Perception) is already held.
	var probe := Character.new()
	if selected_stats == null or selected_race_id.is_empty() or selected_class_id.is_empty() or (PermanentProgressionRules.enabled(selected_class_id) and not _class_choice_error().is_empty()):
		probe.level = 1
		probe.race_id = selected_race_id
		probe.ability_scores = selected_stats.duplicate_scores() if selected_stats != null else AbilityScores.new()
		for skill in DataLoader.get_race(selected_race_id).get("proficiencies", []): probe.skill_proficiencies.append(str(skill))
		return probe
	probe.initialize(selected_name, selected_race_id, selected_class_id, selected_stats.duplicate_scores(), _equipment_mode(), _creation_choices() if ClassProgression.uses_creation_choices(selected_class_id) else {})
	var probe_choice_feature := creation_feature_choice(DataLoader.get_character_class(selected_class_id))
	if not probe_choice_feature.is_empty():
		ClassProgression.choose_feature_option(probe, str(probe_choice_feature.id), _get_creation_feature_choice(str(probe_choice_feature.id)))
	return probe

func _origin_feat_pick_dict() -> Dictionary:
	var choice: Dictionary = DataLoader.get_feat(str(FeatRules.selection(selected_origin_feat).feat_id)).get("proficiency_choices", {}) if not selected_origin_feat.is_empty() else {}
	var picks := {"skills": [], "tools": []}
	for value in origin_feat_picks:
		if str(value) in choice.get("skills", []): picks.skills.append(str(value))
		else: picks.tools.append(str(value))
	if choice.is_empty(): return {}
	return picks

func _origin_feat_combined_picks() -> Dictionary:
	var combined := _origin_feat_pick_dict()
	var spec := _active_origin_feat_spec()
	if spec.is_empty(): return combined
	var sel := FeatRules.selection(spec)
	if not DataLoader.get_feat(str(sel.feat_id)).get("spell_choices", {}).is_empty():
		combined["ability"] = str(origin_feat_spell_picks.get("ability", ""))
		combined["cantrips"] = origin_feat_spell_picks.get("cantrips", []).duplicate()
		combined["spells"] = origin_feat_spell_picks.get("spells", []).duplicate()
	return combined

func _origin_feat_error() -> String:
	if selected_background_id.is_empty() and not selected_origin_feat.is_empty():
		var choice: Dictionary = DataLoader.get_feat(str(FeatRules.selection(selected_origin_feat).feat_id)).get("proficiency_choices", {})
		if not choice.is_empty():
			if origin_feat_picks.size() != int(choice.pick) or origin_feat_picks.has(""): return "Choose %d skills or tools for your Origin feat." % int(choice.pick)
			var prof_err := FeatRules.proficiency_picks_error(_origin_feat_probe(), str(FeatRules.selection(selected_origin_feat).feat_id), _origin_feat_pick_dict())
			if not prof_err.is_empty(): return prof_err
	var spec := _active_origin_feat_spec()
	if not spec.is_empty():
		var sel := FeatRules.selection(spec)
		if not DataLoader.get_feat(str(sel.feat_id)).get("spell_choices", {}).is_empty():
			return FeatRules.spell_picks_error(str(sel.feat_id), str(sel.parameter), origin_feat_spell_picks)
	return ""

func _build_origin_feat_choice() -> void:
	if not selected_background_id.is_empty(): # CXM-04: the background fixes the Origin feat.
		selected_origin_feat = ""
		origin_feat_picks = []
		var bg_feat := str(DataLoader.get_background(selected_background_id).origin_feat)
		var fixed := Label.new()
		fixed.name = "BackgroundOriginFeat"
		fixed.text = "Origin feat from your background: %s" % FeatRules.label(bg_feat)
		equip_list.add_child(fixed)
		_build_origin_feat_spell_choices(bg_feat)
		return
	var probe := _origin_feat_probe()
	var options := FeatRules.options(probe, "origin")
	if options.is_empty():
		selected_origin_feat = ""
		origin_feat_picks = []
		_reset_origin_feat_spell_picks()
		return
	if selected_origin_feat not in options:
		selected_origin_feat = ""
		origin_feat_picks = []
		_reset_origin_feat_spell_picks()
	var heading := Label.new()
	heading.text = "Choose your Origin feat"
	equip_list.add_child(heading)
	var picker := OptionButton.new()
	picker.name = "OriginFeatPicker"
	picker.add_item("No Origin feat")
	picker.set_item_metadata(0, "")
	for id in options:
		picker.add_item(FeatRules.label(id))
		picker.set_item_metadata(picker.item_count - 1, id)
		if id == selected_origin_feat: picker.select(picker.item_count - 1)
	picker.item_selected.connect(func(index: int):
		var chosen := str(picker.get_item_metadata(index))
		if chosen != selected_origin_feat:
			origin_feat_picks = []
			_reset_origin_feat_spell_picks()
		selected_origin_feat = chosen
		_build_equipment_ui()
		_check_next_step_validity()
	)
	equip_list.add_child(picker)
	var choice: Dictionary = DataLoader.get_feat(str(FeatRules.selection(selected_origin_feat).feat_id)).get("proficiency_choices", {}) if not selected_origin_feat.is_empty() else {}
	if not choice.is_empty():
		if origin_feat_picks.size() != int(choice.pick):
			origin_feat_picks = []
			for _i in int(choice.pick): origin_feat_picks.append("")
		var status := Label.new()
		status.name = "OriginFeatProficiencyStatus"
		status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		status.text = _origin_feat_error()
		equip_list.add_child(status)
		for index in int(choice.pick):
			var selector := OptionButton.new()
			selector.name = "OriginFeatProficiency%d" % (index + 1)
			selector.add_item("Choose a skill or tool")
			selector.set_item_metadata(0, "")
			for value in choice.get("skills", []) + choice.get("tools", []):
				var is_skill: bool = value in choice.get("skills", [])
				selector.add_item(str(value) if is_skill else str(DataLoader.get_item(str(value)).get("name", value)))
				var item_index := selector.item_count - 1
				selector.set_item_metadata(item_index, str(value))
				if str(value) in (probe.skill_proficiencies if is_skill else probe.tool_proficiencies): selector.set_item_disabled(item_index, true)
				if origin_feat_picks[index] == str(value): selector.select(item_index)
			selector.item_selected.connect(func(item_index: int):
				origin_feat_picks[index] = str(selector.get_item_metadata(item_index))
				status.text = _origin_feat_error()
				_check_next_step_validity()
			)
			equip_list.add_child(selector)
	_build_origin_feat_spell_choices(selected_origin_feat)


func _build_origin_feat_spell_choices(feat_spec: String) -> void:
	if feat_spec.is_empty(): return
	var sel := FeatRules.selection(feat_spec)
	var feat_id := str(sel.feat_id)
	var parameter := str(sel.parameter)
	var choice: Dictionary = DataLoader.get_feat(feat_id).get("spell_choices", {})
	if choice.is_empty(): return
	var want_cantrips := int(choice.get("cantrips", 0))
	var want_spells := int(choice.get("spells", 0))
	if not origin_feat_spell_picks.get("cantrips", []) is Array or origin_feat_spell_picks.cantrips.size() != want_cantrips:
		var resized_c: Array = []
		resized_c.resize(want_cantrips)
		resized_c.fill("")
		origin_feat_spell_picks["cantrips"] = resized_c
	if not origin_feat_spell_picks.get("spells", []) is Array or origin_feat_spell_picks.spells.size() != want_spells:
		var resized_s: Array = []
		resized_s.resize(want_spells)
		resized_s.fill("")
		origin_feat_spell_picks["spells"] = resized_s
	var status := Label.new()
	status.name = "OriginFeatSpellStatus"
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.text = _origin_feat_error()
	equip_list.add_child(status)
	var notify_change := func():
		status.text = _origin_feat_error()
		var cls_status := equip_list.get_node_or_null("%sChoiceStatus" % selected_class_id.capitalize()) as Label
		if cls_status != null: cls_status.text = _creation_choice_error()
		_check_next_step_validity()
		_refresh_spread()
	var ability_picker := OptionButton.new()
	ability_picker.name = "OriginFeatAbility"
	ability_picker.add_item("Choose spellcasting ability")
	ability_picker.set_item_metadata(0, "")
	for ability in choice.get("abilities", []):
		ability_picker.add_item(str(ability))
		var item_idx := ability_picker.item_count - 1
		ability_picker.set_item_metadata(item_idx, str(ability))
		if str(origin_feat_spell_picks.get("ability", "")) == str(ability): ability_picker.select(item_idx)
	ability_picker.item_selected.connect(func(item_idx: int):
		origin_feat_spell_picks["ability"] = str(ability_picker.get_item_metadata(item_idx))
		notify_change.call()
	)
	equip_list.add_child(ability_picker)
	var cantrip_opts := FeatRules.spell_options(feat_id, parameter, true, true)
	for index in want_cantrips:
		var selector := OptionButton.new()
		selector.name = "OriginFeatCantrip%d" % (index + 1)
		selector.add_item("Choose cantrip %d" % (index + 1))
		selector.set_item_metadata(0, "")
		for sid in cantrip_opts:
			selector.add_item(str(DataLoader.get_spell(sid).get("name", sid)))
			var item_idx := selector.item_count - 1
			selector.set_item_metadata(item_idx, sid)
			if str(origin_feat_spell_picks.cantrips[index]) == sid: selector.select(item_idx)
		selector.item_selected.connect(func(item_idx: int):
			origin_feat_spell_picks.cantrips[index] = str(selector.get_item_metadata(item_idx))
			notify_change.call()
		)
		equip_list.add_child(selector)
	var spell_opts := FeatRules.spell_options(feat_id, parameter, false, true)
	var max_lvl := int(choice.get("maximum_spell_level", 1))
	for index in want_spells:
		var selector := OptionButton.new()
		selector.name = "OriginFeatSpell%d" % (index + 1)
		selector.add_item("Choose level-%d spell %d" % [max_lvl, index + 1])
		selector.set_item_metadata(0, "")
		for sid in spell_opts:
			selector.add_item(str(DataLoader.get_spell(sid).get("name", sid)))
			var item_idx := selector.item_count - 1
			selector.set_item_metadata(item_idx, sid)
			if str(origin_feat_spell_picks.spells[index]) == sid: selector.select(item_idx)
		selector.item_selected.connect(func(item_idx: int):
			origin_feat_spell_picks.spells[index] = str(selector.get_item_metadata(item_idx))
			notify_change.call()
		)
		equip_list.add_child(selector)


func _build_class_creation_choices() -> void:
	var data := DataLoader.get_character_class(selected_class_id)
	var status := Label.new()
	status.name = "%sChoiceStatus" % selected_class_id.capitalize()
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.text = _creation_choice_error()
	equip_list.add_child(status)
	var choice_feature := creation_feature_choice(data)
	if not choice_feature.is_empty():
		var choice_feature_id := str(choice_feature.id)
		var choice_feature_name := str(choice_feature.get("name", "Class Option"))
		var order := OptionButton.new()
		order.name = "%s%s" % [selected_class_id.capitalize(), choice_feature_name.replace(" ", "")]
		order.add_item("Choose %s" % choice_feature_name)
		order.set_item_metadata(0, "")
		var current_option := _get_creation_feature_choice(choice_feature_id)
		for option in choice_feature.get("options", []):
			if not option is Dictionary:
				continue
			var opt_id := str(option.get("id", ""))
			order.add_item(creation_feature_option_label(option))
			order.set_item_metadata(order.item_count - 1, opt_id)
			if current_option == opt_id:
				order.select(order.item_count - 1)
		order.item_selected.connect(func(index: int):
			_set_creation_feature_choice(choice_feature_id, str(order.get_item_metadata(index)))
			status.text = _creation_choice_error()
			_check_next_step_validity()
		)
		equip_list.add_child(order)
	for field in (["skills", "tools"] if int(data.get("tool_choices", {}).get("pick", 0)) > 0 else ["skills"]):
		var heading := Label.new()
		heading.text = "Choose %d skills" % int(data["skill_choices"]["pick"]) if field == "skills" else tool_choice_heading(data)
		equip_list.add_child(heading)
		var values: Array = data["skill_choices" if field == "skills" else "tool_choices"]["from"]
		for index in int(data["skill_choices" if field == "skills" else "tool_choices"]["pick"]):
			var selector := OptionButton.new()
			selector.name = "%s%s%d" % [selected_class_id.capitalize(),"Skill" if field == "skills" else "Tool", index + 1]
			selector.add_item("Choose a skill" if field == "skills" else tool_choice_placeholder(data))
			selector.set_item_metadata(0, "")
			for value in values:
				selector.add_item(str(value) if field == "skills" else str(DataLoader.get_item(value).get("name", value)))
				var item_index := selector.item_count - 1
				selector.set_item_metadata(item_index, value)
				if field == "skills" and (value in DataLoader.get_race(selected_race_id).get("proficiencies", []) or value in DataLoader.get_background(selected_background_id).get("skills", [])):
					selector.set_item_disabled(item_index, true)
				if field == "tools" and value in data.get("tool_proficiency_grants", []):
					selector.set_item_disabled(item_index, true)
				if _creation_choices()[field][index] == value:
					selector.select(item_index)
			selector.item_selected.connect(func(item_index: int):
				_creation_choices()[field][index] = str(selector.get_item_metadata(item_index))
				status.text = _creation_choice_error()
				_check_next_step_validity()
			)
			equip_list.add_child(selector)
	var options := ClassProgression.equipment_options(selected_class_id)
	if options.size() > 1: # classes with one kit show no selector
		var equipment := OptionButton.new()
		equipment.name = "%sStartingEquipment" % selected_class_id.capitalize()
		for option in options:
			var gold := ClassProgression.creation_starting_gold(selected_class_id, {"equipment": option})
			if option == "gold":
				equipment.add_item("%d GP" % gold)
			elif option == "equipment":
				equipment.add_item("Equipment and %d GP" % gold)
			else:
				var label := "Alternative equipment"
				for alternative in data.get("starting_equipment_alternatives", []):
					if alternative.id == option: label = str(alternative.get("label", label))
				equipment.add_item("%s and %d GP" % [label, gold])
		equipment.select(maxi(0, options.find(_creation_choices()["equipment"])))
		equipment.item_selected.connect(func(index: int):
			_creation_choices()["equipment"] = options[index]
			_build_equipment_ui()
			_check_next_step_validity()
			_refresh_spread()
		)
		equip_list.add_child(equipment)
	if _creation_choices()["equipment"] != "equipment":
		return
	for slot in data.get("starting_equipment_choices", []):
		var key := str(slot.key)
		var picker := OptionButton.new()
		picker.name = "%sStarting%s" % [selected_class_id.capitalize(), key.capitalize().replace(" ", "")]
		picker.add_item("Choose your starting %s" % str(slot.get("label", key)).to_lower())
		picker.set_item_metadata(0, "")
		for id in slot.from:
			picker.add_item(str(DataLoader.get_item(id).get("name", id)))
			picker.set_item_metadata(picker.item_count - 1, id)
			if id == _creation_choices().get(key, ""):
				picker.select(picker.item_count - 1)
		picker.item_selected.connect(func(index: int):
			_creation_choices()[key] = str(picker.get_item_metadata(index))
			_build_equipment_ui()
			_check_next_step_validity()
			_refresh_spread()
		)
		equip_list.add_child(picker)


func _build_equipment_ui() -> void:
	# Clear list
	for child in equip_list.get_children():
		equip_list.remove_child(child) # G4: rebuilt pickers keep their names.
		child.queue_free()
	if PermanentProgressionRules.enabled(selected_class_id) and not _creation_choice_error().is_empty():
		var status := Label.new()
		status.text = _creation_choice_error()
		status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		equip_list.add_child(status)

	# Keep class choices in this existing equipment step.
	var gear_list: Array = _starting_gear_ids()
	if ClassProgression.uses_creation_choices(selected_class_id):
		_build_class_creation_choices()
	_build_origin_feat_choice()

	selected_equipment.clear()
	for gear_id in gear_list:
		selected_equipment.append(str(gear_id))

	var info_lbl := Label.new()
	info_lbl.text = "Your class provides the following starting gear:"
	if ClassProgression.equipment_options(selected_class_id).size() > 1:
		info_lbl.text = "Starting gold: %d GP" % _starting_gold()
	equip_list.add_child(info_lbl)

	var gear_counts := _gear_counts(selected_equipment)
	for gear_id in gear_counts:
		var item := DataLoader.get_item(gear_id)
		var item_name: String = _gear_label(gear_id, gear_counts[gear_id])
		var item_desc: String = item.get("description", "")
		
		var panel := PanelContainer.new()
		var hbox := HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 20)
		panel.add_child(hbox)

		var name_lbl := Label.new()
		name_lbl.text = item_name
		name_lbl.custom_minimum_size = Vector2(150, 0)
		hbox.add_child(name_lbl)

		var desc_lbl := Label.new()
		desc_lbl.text = item_desc
		desc_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		hbox.add_child(desc_lbl)

		equip_list.add_child(panel)
	if not selected_background_id.is_empty():
		var background_gear := Label.new()
		background_gear.name = "BackgroundGear"
		background_gear.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		background_gear.text = "Your %s background adds: %s" % [DataLoader.get_background(selected_background_id).name, _background_gear_text()]
		equip_list.add_child(background_gear)


func _background_gear_text() -> String:
	var parts: Array[String] = []
	var counts := _gear_counts(_background_gear_ids())
	for id in counts: parts.append(_gear_label(id, counts[id]))
	parts.append("%d GP" % BackgroundRules.starting_gold(selected_background_id, background_choices))
	return ", ".join(parts)


func _build_summary_ui() -> void:
	var race_data := DataLoader.get_race(selected_race_id)
	var class_data := DataLoader.get_character_class(selected_class_id)

	summary_name_label.text = selected_name
	summary_race_label.text = race_data.get("name", "")
	summary_class_label.text = class_data.get("name", "")

	# Render stats list
	var stats_text := ""
	for ability in AbilityScores.ABILITIES:
		var base := selected_stats.get_score(ability)
		
		# Show racial bonus if any
		var racial_bonus: int = int(race_data.get("ability_bonuses", {}).get(ability, 0)) if selected_background_id.is_empty() else int(background_choices.abilities.get(ability, 0))
		var total := base + racial_bonus
		var mod := AbilityScores.get_modifier(total)

		stats_text += "%s: %d (%s) " % [ability, total, AbilityScores.format_modifier(mod)]
		if racial_bonus > 0:
			stats_text += "[color=%s](+%d %s)[/color]" % [UiThemeProfile.current().color("state/success").to_html(), racial_bonus, "Species" if selected_background_id.is_empty() else "Background"]
		stats_text += "\n"
	
	summary_stats_label.text = stats_text

	selected_equipment.assign(_starting_gear_ids())
	if ClassProgression.uses_creation_choices(selected_class_id):
		var summary_choices := _creation_choices()
		var summary_choice_feature := creation_feature_choice(class_data)
		if uses_musical_instrument_tools(class_data):
			summary_stats_label.text += "\nSkills: %s\nInstrument proficiencies: %s" % [", ".join(summary_choices.get("skills", [])), ", ".join(_instrument_names(summary_choices.get("tools", [])))]
		elif not summary_choice_feature.is_empty():
			var chosen_option := _get_creation_feature_choice(str(summary_choice_feature.id))
			summary_stats_label.text += "\nSkills: %s\n%s: %s" % [", ".join(summary_choices.get("skills", [])), str(summary_choice_feature.get("name", "Class Option")), chosen_option.capitalize()]
		else:
			var tools: Array = class_data.get("tool_proficiency_grants", []).duplicate()
			tools.append_array(summary_choices.get("tools", []))
			summary_stats_label.text += "\nSkills: %s\nTool proficiencies: %s" % [", ".join(summary_choices.get("skills", [])), ", ".join(_instrument_names(tools))]
	# Render items list
	var equip_text := ""
	var gear_counts := _gear_counts(selected_equipment)
	for gear_id in gear_counts:
		equip_text += "- %s\n" % _gear_label(gear_id, gear_counts[gear_id])
	summary_equip_label.text = equip_text
	if not selected_background_id.is_empty():
		var background := DataLoader.get_background(selected_background_id)
		summary_stats_label.text += "\nBackground: %s\nOrigin feat: %s\nBackground skills: %s\nBackground tool: %s" % [background.name, FeatRules.label(str(background.origin_feat)), ", ".join(background.skills), ", ".join(_instrument_names(background.get("tool_proficiency_grants", []) + background_choices.tools))]
		summary_equip_label.text += "%s background: %s\n" % [background.name, _background_gear_text()]
	var active_feat_spec := _active_origin_feat_spec()
	if not active_feat_spec.is_empty() and not DataLoader.get_feat(str(FeatRules.selection(active_feat_spec).feat_id)).get("spell_choices", {}).is_empty():
		var spell_names: Array[String] = []
		for sid in origin_feat_spell_picks.get("cantrips", []) + origin_feat_spell_picks.get("spells", []):
			if not str(sid).is_empty(): spell_names.append(str(DataLoader.get_spell(str(sid)).get("name", sid)))
		summary_stats_label.text += "\nOrigin feat spells (%s): %s" % [str(origin_feat_spell_picks.get("ability", "")), ", ".join(spell_names)]
	if PermanentProgressionRules.enabled(selected_class_id) and not _creation_choice_error().is_empty():
		summary_equip_label.text += _creation_choice_error()
	if ClassProgression.uses_creation_choices(selected_class_id):
		summary_equip_label.text += "Gold: %d GP" % _starting_gold()
	_refresh_summary_mini_picker()


func _refresh_summary_mini_picker() -> void:
	if summary_panel == null:
		return
	var container := summary_equip_label.get_parent() if summary_equip_label != null else summary_panel
	if container == null:
		return
	if _mini_picker_box == null or not is_instance_valid(_mini_picker_box):
		_mini_picker_box = HBoxContainer.new()
		_mini_picker_box.name = "MiniPickerBox"
		_mini_picker_box.add_theme_constant_override("separation", 12)
		_mini_preview = MiniPreviewWidget.new(Vector2(140, 140))
		_mini_preview.name = "MiniPreview"
		_mini_picker_box.add_child(_mini_preview)
		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.add_theme_constant_override("separation", 6)
		var lbl := Label.new()
		lbl.text = "Miniature Figure"
		col.add_child(lbl)
		_mini_picker = OptionButton.new()
		_mini_picker.name = "MiniOverrideSelect"
		_mini_picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_mini_picker.item_selected.connect(func(idx: int) -> void:
			selected_mini_override = str(_mini_picker.get_item_metadata(idx))
			_update_mini_preview()
		)
		col.add_child(_mini_picker)
		var hint := Label.new()
		hint.text = "Defaults to matching your Species & Class. Pick any figure to override."
		hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		hint.theme_type_variation = "MutedLabel"
		col.add_child(hint)
		_mini_picker_box.add_child(col)
		container.add_child(_mini_picker_box)
	_mini_picker.clear()
	var auto_id := MiniCatalog.auto_id_for(selected_race_id, selected_class_id)
	var auto_label := "Auto — %s" % (MiniCatalog.display_label(auto_id) if not auto_id.is_empty() else "Classic StatSculpt Pawn")
	_mini_picker.add_item(auto_label)
	_mini_picker.set_item_metadata(0, "")
	var selected_idx := 0
	for opt in MiniCatalog.list_options():
		var idx := _mini_picker.item_count
		_mini_picker.add_item(str(opt["label"]))
		_mini_picker.set_item_metadata(idx, str(opt["id"]))
		if selected_mini_override == str(opt["id"]):
			selected_idx = idx
	var classic_idx := _mini_picker.item_count
	_mini_picker.add_item(MiniCatalog.display_label(MiniCatalog.STAT_SCULPT_OVERRIDE))
	_mini_picker.set_item_metadata(classic_idx, MiniCatalog.STAT_SCULPT_OVERRIDE)
	if selected_mini_override == MiniCatalog.STAT_SCULPT_OVERRIDE:
		selected_idx = classic_idx
	_mini_picker.selected = selected_idx
	_update_mini_preview()


func _update_mini_preview() -> void:
	if _mini_preview == null or not is_instance_valid(_mini_preview):
		return
	var target_id := ""
	if selected_mini_override.is_empty():
		target_id = MiniCatalog.auto_id_for(selected_race_id, selected_class_id)
	elif selected_mini_override != MiniCatalog.STAT_SCULPT_OVERRIDE:
		target_id = selected_mini_override
	_mini_preview.set_mini(target_id)


# --- Navigation handlers ---

func _on_back_pressed() -> void:
	if current_step > CreationStep.RACE:
		current_step = (current_step - 1) as CreationStep
		_update_step_ui()


func _on_next_pressed() -> void:
	_check_next_step_validity()
	if btn_next.disabled:
		return
	if current_step < CreationStep.SUMMARY:
		current_step = (current_step + 1) as CreationStep
		_update_step_ui()
	else:
		# Save character for the current player
		_confirm_and_save_character()


func _confirm_and_save_character() -> void:
	if not _ability_choice_error().is_empty():
		current_step = CreationStep.STATS
		_update_step_ui()
		return
	if not _creation_choice_error().is_empty():
		current_step = CreationStep.EQUIPMENT
		_update_step_ui()
		return
	var character := Character.new()
	character.initialize(selected_name, selected_race_id, selected_class_id, selected_stats.duplicate_scores(), _equipment_mode(), _creation_choices() if ClassProgression.uses_creation_choices(selected_class_id) else {}, selected_background_id, background_choices, _origin_feat_combined_picks())
	character.creation_choices["ability_generation"] = _ability_generation_record()
	character.mini_override = selected_mini_override
	if character.class_id != selected_class_id:
		return
	
	var confirm_choice_feature := creation_feature_choice(DataLoader.get_character_class(selected_class_id))
	if not confirm_choice_feature.is_empty():
		ClassProgression.choose_feature_option(character, str(confirm_choice_feature.id), _get_creation_feature_choice(str(confirm_choice_feature.id)))
	if selected_background_id.is_empty() and not selected_origin_feat.is_empty() and not FeatRules.choose_origin(character, selected_origin_feat, _origin_feat_combined_picks()).success:
		current_step = CreationStep.EQUIPMENT # Refused before the character joins the party.
		_update_step_ui()
		return
	if SpeciesRules.is_2024_species(selected_race_id):
		var sp_choices := selected_species_choices.duplicate(true)
		if sp_choices.is_empty():
			sp_choices = SpeciesRules.default_choices(selected_race_id, character.skill_proficiencies, character.origin_feat)
		SpeciesRules.apply_creation(character, sp_choices)
	PlayerManager.set_player_character(current_player_idx, character)
	PartyManager.register_player_character(current_player_idx, character)
	print("[CharacterCreation] Saved character for player %d: %s (%s %s)" % [current_player_idx, selected_name, character.race_id, character.class_id])

	# Advance to next player or complete creation state
	if current_player_idx < PlayerManager.get_player_count() - 1:
		current_player_idx += 1
		_start_player_creation()
	else:
		# All players finished! Transition to overworld
		GameManager.on_character_creation_complete()


func _on_randomize_pressed() -> void:
	# Random name
	var prefixes := ["Thorin", "Alustriel", "Gimble", "Varis", "Lydia", "Brog", "Eldrin", "Sariel"]
	var suffixes := ["Stonebender", "Windrider", "Fireheart", "Shadowalker", "Oakshield", "Doomsmith"]
	if selected_name.begins_with("Hero ") or selected_name.strip_edges().is_empty():
		selected_name = "%s %s" % [prefixes.pick_random(), suffixes.pick_random()]
		_name_input.text = selected_name

	# Random race & class
	var random_race: Dictionary = races_data.pick_random()
	var random_class: Dictionary = classes_data.pick_random()
	selected_race_id = random_race["id"]
	selected_class_id = random_class["id"]
	# CXM-04: a random background with random legal picks.
	selected_origin_feat = ""
	origin_feat_picks = []
	_reset_origin_feat_spell_picks()
	var random_background: Dictionary = DataLoader.get_all_backgrounds().pick_random() if not DataLoader.backgrounds.is_empty() else {}
	selected_background_id = str(random_background.get("id", ""))
	var random_tools: Array = random_background.get("tool_choices", {}).get("from", []).duplicate()
	random_tools.shuffle()
	background_choices = {"abilities": BackgroundRules.ability_spreads(selected_background_id).pick_random() if not random_background.is_empty() else {}, "tools": random_tools.slice(0, int(random_background.get("tool_choices", {}).get("pick", 0))), "equipment": ["equipment", "gold"].pick_random()}
	var bg_feat_sel := FeatRules.selection(str(random_background.get("origin_feat", "")))
	var bg_spell_choice: Dictionary = DataLoader.get_feat(str(bg_feat_sel.feat_id)).get("spell_choices", {})
	if not bg_spell_choice.is_empty():
		var c_pool := FeatRules.spell_options(str(bg_feat_sel.feat_id), str(bg_feat_sel.parameter), true, true)
		c_pool.shuffle()
		var s_pool := FeatRules.spell_options(str(bg_feat_sel.feat_id), str(bg_feat_sel.parameter), false, true)
		s_pool.shuffle()
		origin_feat_spell_picks = {
			"ability": str(bg_spell_choice.abilities.pick_random()),
			"cantrips": c_pool.slice(0, int(bg_spell_choice.get("cantrips", 0))),
			"spells": s_pool.slice(0, int(bg_spell_choice.get("spells", 0))),
		}
	var taken_skills: Array = random_race.get("proficiencies", []) + random_background.get("skills", [])
	selected_species_choices = SpeciesRules.default_choices(selected_race_id, taken_skills, str(random_background.get("origin_feat", "")))
	var rand_langs := CommunicationRules.available_creation_languages(selected_race_id, selected_class_id)
	rand_langs.shuffle()
	selected_languages = rand_langs.slice(0, CommunicationRules.creation_language_count())

	# Randomize using a method permitted by this campaign.
	var allowed_methods: Array = GameManager.active_campaign.get("ability_generation_methods", ["point_buy", "standard_array", "random_4d6"])
	var scores: Array
	_ability_generation_results.clear()
	_ability_generation_assignments.clear()
	if "standard_array" in allowed_methods:
		_ability_generation_method = "standard_array"
		_ability_generation_seed = 0
		_ability_generation_results.assign(AbilityScores.STANDARD_ARRAY)
		scores = AbilityScores.STANDARD_ARRAY.duplicate()
		scores.shuffle()
		for score in _ability_generation_results:
			var ability_index := scores.find(score)
			_ability_generation_assignments.append(AbilityScores.ABILITIES[ability_index])
	elif "random_4d6" in allowed_methods:
		_ability_generation_method = "random_4d6"
		_ability_generation_seed = int(Time.get_unix_time_from_system()) ^ randi()
		_ability_generation_results = AbilityScores.roll_generation(_ability_generation_seed)
		scores = _ability_generation_results.duplicate()
		for ability in AbilityScores.ABILITIES: _ability_generation_assignments.append(ability)
	elif "point_buy" in allowed_methods:
		_ability_generation_method = "point_buy"
		_ability_generation_seed = 0
		scores = [15, 14, 12, 10, 10, 8]
		scores.shuffle()
	else:
		return
	
	selected_stats = AbilityScores.new()
	for i in AbilityScores.ABILITIES.size():
		selected_stats.set_score(AbilityScores.ABILITIES[i], scores[i])

	if ClassProgression.uses_creation_choices(selected_class_id):
		class_creation_choices = {}
		var picks := _class_choices()
		var skill_pool: Array = random_class.get("skill_choices", {}).get("from", []).filter(func(skill): return skill not in taken_skills)
		skill_pool.shuffle()
		picks["skills"] = skill_pool.slice(0, picks["skills"].size())
		var tool_pool: Array = random_class.get("tool_choices", {}).get("from", []).filter(func(tool): return tool not in random_class.get("tool_proficiency_grants", []))
		tool_pool.shuffle()
		picks["tools"] = tool_pool.slice(0, picks["tools"].size())
	var random_choice_feature := creation_feature_choice(random_class)
	if not random_choice_feature.is_empty():
		var random_option_ids := creation_feature_choice_option_ids(random_choice_feature)
		if not random_option_ids.is_empty():
			_set_creation_feature_choice(str(random_choice_feature.id), str(random_option_ids.pick_random()))
	for slot in random_class.get("starting_equipment_choices", []):
		_creation_choices()[slot.key] = slot.from.pick_random()
	# Select starting equipment
	selected_equipment.clear()
	var gear_list: Array = _starting_gear_ids()
	for gear_id in gear_list:
		selected_equipment.append(str(gear_id))

	# Advance straight to the summary page to show the results
	current_step = CreationStep.SUMMARY
	_update_step_ui()

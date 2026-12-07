## Combat HUD Controller
## Manages combat interfaces: action selection, spell registers, logs, and initiative track.
class_name CombatHUD
extends BaseHUD

signal action_selected(action_type: String, extra_data: Dictionary)
signal cancel_pressed
signal movement_mode_selected(mode: String)
signal flight_altitude_delta(delta_feet: int)
## A coin (or its key) asked for a verb list: kind is action / bonus /
## reaction / self, anchor is where the list should open (Root-local).
signal verbs_requested(kind: String, anchor: Vector2)
## Tab / Shift+Tab in combat: step through targets (or the party with Shift).
signal cycle_requested(step: int, party: bool)

func _resolve_node(primary: String, fallback: String = "", fallback2: String = "") -> Node:
	for p in [primary, fallback, fallback2]:
		if not p.is_empty():
			if has_node(p):
				return get_node(p)
			if has_node("Root/" + p):
				return get_node("Root/" + p)
	return find_child(primary.get_file(), true, false)

# Node references
@onready var action_panel: PanelContainer = _resolve_node("ActionDock/DockBox/ActionMenu", "MarginContainer/HBoxContainer/ControlArea/VBoxContainer/ActionMenu") as PanelContainer
@onready var btn_attack: Button = _resolve_node("ActionDock/DockBox/ActionMenu/Margin/GridContainer/BtnAttack", "MarginContainer/HBoxContainer/ControlArea/VBoxContainer/ActionMenu/GridContainer/BtnAttack") as Button
@onready var btn_spell: Button = _resolve_node("ActionDock/DockBox/ActionMenu/Margin/GridContainer/BtnSpell", "MarginContainer/HBoxContainer/ControlArea/VBoxContainer/ActionMenu/GridContainer/BtnSpell") as Button
@onready var btn_dodge: Button = _resolve_node("ActionDock/DockBox/ActionMenu/Margin/GridContainer/BtnDodge", "MarginContainer/HBoxContainer/ControlArea/VBoxContainer/ActionMenu/GridContainer/BtnDodge") as Button
@onready var btn_end_turn: Button = _resolve_node("ActionDock/DockBox/ActionMenu/Margin/GridContainer/BtnEndTurn", "MarginContainer/HBoxContainer/ControlArea/VBoxContainer/ActionMenu/GridContainer/BtnEndTurn") as Button
@onready var btn_cancel: Button = _resolve_node("ActionDock/DockBox/ActionMenu/Margin/GridContainer/BtnCancel", "MarginContainer/HBoxContainer/ControlArea/VBoxContainer/ActionMenu/GridContainer/BtnCancel") as Button

@onready var spell_menu: PanelContainer = _resolve_node("ActionDock/DockBox/SpellMenu", "MarginContainer/HBoxContainer/ControlArea/VBoxContainer/SpellMenu") as PanelContainer
@onready var spell_list: ItemList = _resolve_node("ActionDock/DockBox/SpellMenu/Margin/VBox/SpellList", "MarginContainer/HBoxContainer/ControlArea/VBoxContainer/SpellMenu/SpellList") as ItemList
@onready var btn_cancel_spell: Button = _resolve_node("ActionDock/DockBox/SpellMenu/Margin/VBox/BtnCancelSpell", "MarginContainer/HBoxContainer/ControlArea/VBoxContainer/SpellMenu/BtnCancelSpell") as Button

@onready var btn_features: Button = _resolve_node("ActionDock/DockBox/ActionMenu/Margin/GridContainer/BtnFeatures", "MarginContainer/HBoxContainer/ControlArea/VBoxContainer/ActionMenu/GridContainer/BtnFeatures") as Button
@onready var btn_settings: Button = _resolve_node("ContextBar/Margin/HBox/RightBox/BtnSettings", "MarginContainer/HBoxContainer/ControlArea/VBoxContainer/BtnSettings") as Button
@onready var btn_sheet: Button = _resolve_node("ContextBar/Margin/HBox/RightBox/BtnSheet", "MarginContainer/HBoxContainer/ControlArea/VBoxContainer/BtnSheet") as Button
@onready var feature_menu: PanelContainer = _resolve_node("ActionDock/DockBox/FeatureMenu", "MarginContainer/HBoxContainer/ControlArea/VBoxContainer/FeatureMenu") as PanelContainer
@onready var feature_list: ItemList = _resolve_node("ActionDock/DockBox/FeatureMenu/Margin/VBox/FeatureList", "MarginContainer/HBoxContainer/ControlArea/VBoxContainer/FeatureMenu/FeatureList") as ItemList
@onready var btn_cancel_features: Button = _resolve_node("ActionDock/DockBox/FeatureMenu/Margin/VBox/BtnCancelFeatures", "MarginContainer/HBoxContainer/ControlArea/VBoxContainer/FeatureMenu/BtnCancelFeatures") as Button

@onready var info_label: Label = _resolve_node("Sidebar/Margin/ScrollContainer/SidebarContent/EntityInfo", "MarginContainer/HBoxContainer/Sidebar/ScrollContainer/SidebarContent/EntityInfo") as Label
@onready var entity_hp_bar = _resolve_node("Sidebar/Margin/ScrollContainer/SidebarContent/EntityHpBar", "MarginContainer/HBoxContainer/Sidebar/ScrollContainer/SidebarContent/EntityHpBar")
@onready var weapon_info: Label = _resolve_node("Sidebar/Margin/ScrollContainer/SidebarContent/WeaponInfo", "MarginContainer/HBoxContainer/Sidebar/ScrollContainer/SidebarContent/WeaponInfo") as Label
@onready var initiative_bar: RichTextLabel = _resolve_node("ContextBar/Margin/HBox/InitiativePanel/InitiativeBar", "MarginContainer/HBoxContainer/ControlArea/VBoxContainer/InitiativePanel/InitiativeBar") as RichTextLabel
@onready var hint_label: Label = _resolve_node("HintLabel", "ContextBar/Margin/HBox/LeftBox/HintLabel", "MarginContainer/HBoxContainer/ControlArea/VBoxContainer/HintLabel") as Label
@onready var mode_banner: Label = _resolve_node("ContextBar/Margin/HBox/LeftBox/ModeBanner", "MarginContainer/HBoxContainer/ControlArea/VBoxContainer/ModeBanner") as Label
@onready var dice_display: Node = null

## Rook's Touch: combat UI mode state machine. Centralizes the scattered
## show/hide of action menu vs spell/feature panels so the player always
## knows what state they're in (the banner makes it legible).
enum Mode { SELECT, SPELL, FEATURE }
var current_mode := Mode.SELECT

var active_character: Character
var spells_registered: Array[Dictionary] = []
var features_registered: Array[Dictionary] = []
var turn_budget: CombatTurnBudget = null
var light_marker_active := false
## Caster ids of illusions the active character has not yet seen through.
var illusions_to_investigate: Array = []
## True while a Pact of the Chain owner may lend one attack to the familiar.
var chain_attack_available := false
var light_marker_covered := false
var mage_hand_active := false
var movement_mode_picker: OptionButton
var flight_altitude_label: Label
var flight_up_button: Button
var flight_down_button: Button
var shield_equipment_button: Button
var ordinary_actions_button: Button
var _active_reroll_keep_menu: PopupMenu
## The coin tray replaces the old button grid when the VTT shell is present.
var coin_tray: HBoxContainer
var coin_buttons := {}
const COIN_KEYS := {KEY_Q: "action", KEY_E: "bonus", KEY_R: "reaction", KEY_F: "self"}
const COINS := [["action", "Action", "Q"], ["bonus", "Bonus", "E"], ["reaction", "Reaction", "R"], ["self", "Yourself", "F"]]


static func decision_prompt_labels(owner_label: String, reaction_id: String, ok_title: String = "", window_title: String = "") -> Dictionary:
	var real_reactions := ["uncanny_dodge", "shield", "counterspell", "opportunity_attack", "deflect_attacks", "ready_action"]
	if window_title.is_empty():
		window_title = ("Reaction — %s" if reaction_id in real_reactions else "Optional Feature — %s") % owner_label
	if ok_title.is_empty():
		ok_title = "Use Reaction" if reaction_id in real_reactions else "Confirm"
	return {"ok_title": ok_title, "window_title": window_title}


## Ask the owning local player whether to spend a reaction. The prompt is
## deliberately in-shell and names the seat so companion ownership is clear.
## Headless test mode declines immediately rather than waiting for input.
func request_reaction(owner_label: String, reaction_id: String, detail: String, decision_prompt: String = "Use this reaction?", ok_title: String = "", window_title: String = "") -> bool:
	if GameManager.test_mode:
		return false
	var labels := decision_prompt_labels(owner_label, reaction_id, ok_title, window_title)

	var dialog := ConfirmationDialog.new()
	dialog.title = labels["window_title"]
	dialog.dialog_text = "%s\n\n%s\n\n%s" % [owner_label, detail, decision_prompt]
	dialog.ok_button_text = labels["ok_title"]
	dialog.cancel_button_text = "Decline"
	add_child(dialog)
	ModalSurface.watch_window(dialog)
	dialog.popup_centered(Vector2i(460, 220))
	var decision := {"done": false, "accepted": false}
	dialog.confirmed.connect(func():
		decision["accepted"] = true
		decision["done"] = true
	)
	dialog.canceled.connect(func(): decision["done"] = true)
	dialog.close_requested.connect(func(): decision["done"] = true)
	var timeout := get_tree().create_timer(8.0)
	while not decision["done"] and timeout.time_left > 0.0:
		await get_tree().process_frame
	if not decision["done"]:
		add_log("[color=gray]%s feature prompt timed out and was declined.[/color]" % owner_label)
	dialog.hide()
	dialog.queue_free()
	return bool(decision["accepted"])


func _request_check_help(owner: Character, turn: int, cost: String = "action") -> void:
	var options: Array[String] = []
	var labels := {}
	var owned := CheckHelpRules.options(owner)
	for index in owned.size():
		options.append(str(index)); labels[str(index)] = "%s (%s)" % [owned[index].name, owned[index].kind]
	var picked := await _request_popup_choice("Help: choose one of your proficiencies", options, labels)
	if picked.is_empty() or active_character != owner or turn != CombatAction.active_turn_serial: return
	var choice: Dictionary = owned[int(picked)]
	var modes: Array[String] = ["physical", "verbal"]
	var mode_labels := {"physical":"Physical help", "verbal":"Verbal help"}
	var mode := await _request_popup_choice("Help: choose assistance method", modes, mode_labels)
	if mode.is_empty() or active_character != owner or turn != CombatAction.active_turn_serial: return
	var payload := {"action":"help_check", "proficiency_kind":choice.kind, "proficiency":choice.name, "help_mode":mode}
	if cost != "action": payload["cost"] = cost
	action_selected.emit("ordinary_action", payload)


## One ordinary action at one cost, from the Actions menu or the verb list.
func run_ordinary_action(entry: Dictionary, owner: Character, turn: int) -> void:
	if owner != active_character or turn != CombatAction.active_turn_serial: return
	if entry.action == "help_check":
		_request_check_help(owner, turn, entry.cost)
	else:
		var payload := {"action":entry.action}
		if entry.cost != "action": payload["cost"] = entry.cost
		action_selected.emit("ordinary_action", payload)


func _show_ordinary_actions() -> void:
	if active_character == null: return
	var owner := active_character
	var turn := CombatAction.active_turn_serial
	var menu := PopupMenu.new()
	menu.name = "OrdinaryActionsMenu"
	# Each entry is one action at one cost; action_cost_substitution adds variants.
	var entries: Array[Dictionary] = []
	for action in OrdinaryActionRules.ACTIONS:
		for cost in ["action"] + OrdinaryActionRules.substitute_costs(owner, action):
			menu.add_item("%s (%s)" % [str(OrdinaryActionRules.LABELS[action]), str(OrdinaryActionRules.COST_LABELS.get(cost, cost))])
			menu.set_item_disabled(menu.item_count - 1, turn_budget != null and not turn_budget.can_spend(cost))
			if action == "help_check" and CheckHelpRules.options(owner).is_empty(): menu.set_item_disabled(menu.item_count - 1, true)
			if action == "search": menu.set_item_tooltip(menu.item_count - 1, "Choose Perception to find hidden creatures or Insight to read an authored intent/emotion clue.")
			entries.append({"action":action, "cost":cost})
	menu.id_pressed.connect(func(index: int): run_ordinary_action(entries[index], owner, turn))
	menu.popup_hide.connect(menu.queue_free)
	add_child(menu)
	ModalSurface.show_title(menu)
	menu.popup_centered()


func _ready() -> void:
	# Connect base buttons
	btn_attack.pressed.connect(func(): action_selected.emit("attack", {}))
	btn_dodge.pressed.connect(func(): action_selected.emit("dodge", {}))
	btn_end_turn.pressed.connect(func(): action_selected.emit("end_turn", {}))
	btn_cancel.pressed.connect(_cancel_selection)
	var action_grid := _resolve_node("ActionDock/DockBox/ActionMenu/Margin/GridContainer") as GridContainer
	if action_grid != null:
		ordinary_actions_button = Button.new()
		ordinary_actions_button.name = "OrdinaryActionsButton"
		ordinary_actions_button.text = "Actions"
		ordinary_actions_button.pressed.connect(_show_ordinary_actions)
		action_grid.add_child(ordinary_actions_button)
		shield_equipment_button = Button.new()
		shield_equipment_button.name = "EquipmentShieldButton"
		shield_equipment_button.text = "Don Shield"
		shield_equipment_button.tooltip_text = "Don or doff a Shield with the Utilize Action."
		shield_equipment_button.pressed.connect(func(): action_selected.emit("toggle_shield", {}))
		action_grid.add_child(shield_equipment_button)

	# Connect spell panel
	btn_spell.pressed.connect(_show_spell_selection)
	btn_cancel_spell.pressed.connect(_cancel_selection)
	spell_list.item_selected.connect(_on_spell_selected)
	_connect_cancel_filter(spell_menu)

	# Connect features panel
	btn_features.pressed.connect(_show_feature_selection)
	btn_cancel_features.pressed.connect(_cancel_selection)
	feature_list.item_selected.connect(_on_feature_selected)
	_connect_cancel_filter(feature_menu)
	btn_settings.pressed.connect(func(): settings_pressed.emit())
	btn_sheet.pressed.connect(func(): sheet_pressed.emit())
	var right_box := _resolve_node("ContextBar/Margin/HBox/RightBox") as HBoxContainer
	if right_box != null:
		movement_mode_picker = OptionButton.new()
		movement_mode_picker.name = "MovementModePicker"
		movement_mode_picker.custom_minimum_size.x = 132
		movement_mode_picker.tooltip_text = "Choose the movement speed used this turn."
		right_box.add_child(movement_mode_picker)
		movement_mode_picker.item_selected.connect(func(index: int): movement_mode_selected.emit(str(movement_mode_picker.get_item_metadata(index))))
		flight_altitude_label = Label.new()
		flight_altitude_label.name = "FlightAltitudeLabel"
		right_box.add_child(flight_altitude_label)
		flight_up_button = Button.new()
		flight_up_button.name = "FlyUpButton"
		flight_up_button.text = "+5 ft"
		flight_up_button.tooltip_text = "Spend 5 feet of Fly Speed to gain 5 feet of altitude."
		right_box.add_child(flight_up_button)
		flight_up_button.pressed.connect(func(): flight_altitude_delta.emit(5))
		flight_down_button = Button.new()
		flight_down_button.name = "FlyDownButton"
		flight_down_button.text = "-5 ft"
		flight_down_button.tooltip_text = "Spend 5 feet of Fly Speed to lose 5 feet of altitude."
		right_box.add_child(flight_down_button)
		flight_down_button.pressed.connect(func(): flight_altitude_delta.emit(-5))
		flight_altitude_label.visible = false
		flight_up_button.visible = false
		flight_down_button.visible = false

	# Assign the inherited log_text (declared in BaseHUD, not re-declared here).
	log_text = _resolve_node("ActivityRail/Margin/ActivityContent/LogBox/LogText", "MarginContainer/HBoxContainer/ControlArea/VBoxContainer/LogBox/LogText") as RichTextLabel

	# Dice roll display: docked in the right activity rail, hide it on demand.
	dice_display = find_child("DiceRollDisplay", true, false)

	_build_coin_tray()

	# Start in SELECT mode with the banner set.
	set_mode(Mode.SELECT)
	clear_logs()


## Replaces the dock's button grid with Action / Bonus / Reaction / Yourself
## coins and End Turn. The old buttons stay as hidden nodes: tests and the
## Actions menu still drive the same signals through them.
func _build_coin_tray() -> void:
	if not (get_node_or_null("Root") is VttShell) or action_panel == null:
		return
	coin_tray = HBoxContainer.new()
	coin_tray.name = "CoinTray"
	coin_tray.add_theme_constant_override("separation", 8)
	action_panel.get_parent().add_child(coin_tray)
	for spec in COINS:
		var coin := Button.new()
		coin.name = "Coin_" + str(spec[0])
		coin.custom_minimum_size = Vector2(132, 44)
		coin.focus_mode = Control.FOCUS_ALL
		coin.pressed.connect(_request_verbs.bind(str(spec[0])))
		coin_tray.add_child(coin)
		coin_buttons[spec[0]] = coin
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	coin_tray.add_child(spacer)
	btn_end_turn.reparent(coin_tray)
	btn_end_turn.custom_minimum_size = Vector2(140, 44)
	action_panel.visible = false
	_refresh_coins()


func _refresh_coins() -> void:
	if coin_tray == null:
		return
	var actor := active_character
	var states := {
		"action": actor != null and (turn_budget == null or turn_budget.can_spend("action")),
		"bonus": actor != null and (turn_budget == null or turn_budget.bonus_action_available),
		"reaction": actor != null and actor.reaction_available,
		"self": actor != null,
	}
	for spec in COINS:
		var coin: Button = coin_buttons[spec[0]]
		var coin_ready: bool = states[spec[0]]
		var text := "%s  ·  %s" % [spec[1], spec[2]]
		if spec[0] != "self" and actor != null and not coin_ready:
			text = "%s spent" % spec[1]
		if coin.text != text:
			coin.text = text
		coin.disabled = actor == null or CombatAction.is_incapacitated(actor)
		# Brass while ready, dull once spent (docs/planning/ui-direction.md).
		CharacterCard.style_button(coin, "brass" if coin_ready else "dull")


func _process(_delta: float) -> void:
	_refresh_coins()


func _request_verbs(kind: String) -> void:
	if active_character == null or coin_tray == null:
		return
	var root := get_node("Root") as Control
	var coin: Button = coin_buttons.get(kind)
	var rect := coin.get_global_rect()
	verbs_requested.emit(kind, Vector2(rect.get_center().x, rect.position.y) - root.global_position)


## Root-local mouse position, for lists opened by clicking the board.
func verb_anchor() -> Vector2:
	var root := get_node_or_null("Root") as Control
	return root.get_local_mouse_position() if root != null else Vector2.ZERO


func verb_host() -> Control:
	return get_node_or_null("Root") as Control


func _connect_cancel_filter(node: Node) -> void:
	if node is Control:
		if not node.gui_input.is_connected(_on_child_gui_input):
			node.gui_input.connect(_on_child_gui_input)
	for child in node.get_children():
		_connect_cancel_filter(child)


func _on_child_gui_input(event: InputEvent) -> void:
	if is_cancel_event(event):
		_cancel_selection()
		get_viewport().set_input_as_handled()


static func is_cancel_event(event: InputEvent) -> bool:
	if event == null:
		return false
	if event.is_action_pressed("ui_cancel"):
		return true
	if event is InputEventKey and event.pressed and not event.echo:
		return event.keycode == KEY_ESCAPE
	return false


static func _is_cancel_event(event: InputEvent) -> bool:
	return is_cancel_event(event)


## Esc / escape-hatch handling: back out of any sub-menu to SELECT, AND cancel
## any in-progress combat targeting (attack/spell) via cancel_pressed.
func _input(event: InputEvent) -> void:
	# Tab / Shift+Tab cycle targets / party, also while a board list is open.
	if coin_tray != null and active_character != null and event is InputEventKey and event.pressed and event.keycode == KEY_TAB and not event.ctrl_pressed and not event.alt_pressed and not ModalSurface.blocks_world() and (VerbList.live == null or not VerbList.live.above):
		var typing := get_viewport().gui_get_focus_owner()
		if not (typing is LineEdit or typing is TextEdit):
			cycle_requested.emit(-1 if event.shift_pressed else 1, event.shift_pressed)
			get_viewport().set_input_as_handled()
			return
	if VerbList.live != null:
		return
	if _is_cancel_event(event) and not ModalSurface.blocks_world():
		_cancel_selection()
		get_viewport().set_input_as_handled()
		return
	if coin_tray != null and event is InputEventKey and event.pressed and not event.echo and COIN_KEYS.has(event.keycode) and not ModalSurface.blocks_world():
		var focus := get_viewport().gui_get_focus_owner()
		if focus is LineEdit or focus is TextEdit or event.ctrl_pressed or event.alt_pressed:
			return
		_request_verbs(str(COIN_KEYS[event.keycode]))
		get_viewport().set_input_as_handled()


func _cancel_selection() -> void:
	cancel_pressed.emit()
	set_mode(Mode.SELECT)
	show_hint("Click a highlighted hex to move. Click an enemy, an ally or yourself to see what you can do; Q, E and R list your Action, Bonus and Reaction options.")


## The cost is selected now; nothing is spent until the caller accepts it.
func request_divine_smite(character: Character, owner_label: String, target_name: String) -> Dictionary:
	if GameManager.test_mode:
		return {}
	var options: Array[Dictionary] = []
	var labels: Array[String] = []
	if character.has_free_spell_cast("divine_smite"):
		options.append({"free_cast": true, "slot_level": 1})
		labels.append("Free cast — once per Long Rest")
	var levels: Array[int] = []
	for key in character.spell_slots:
		if int(key) >= 1 and int(character.spell_slots[key]) > 0:
			levels.append(int(key))
	levels.sort()
	for level in levels:
		options.append({"free_cast": false, "slot_level": level})
		labels.append("Level %d slot (%d remaining)" % [level, int(character.spell_slots[str(level)])])
	if options.is_empty():
		return {}
	var dialog := ConfirmationDialog.new()
	dialog.title = "Divine Smite — %s" % owner_label
	dialog.ok_button_text = "Cast Smite"
	dialog.cancel_button_text = "Decline"
	var content := VBoxContainer.new()
	var explanation := Label.new()
	explanation.text = "Hit %s. Cast Divine Smite using your Bonus Action?" % target_name
	content.add_child(explanation)
	var costs := OptionButton.new()
	for label in labels:
		costs.add_item(label)
	content.add_child(costs)
	dialog.add_child(content)
	add_child(dialog)
	ModalSurface.watch_window(dialog)
	var decision := {"done": false, "index": -1}
	dialog.confirmed.connect(func():
		decision["index"] = costs.selected
		decision["done"] = true
	)
	dialog.canceled.connect(func(): decision["done"] = true)
	dialog.close_requested.connect(func(): decision["done"] = true)
	dialog.popup_centered(Vector2i(540, 180))
	while not decision["done"]:
		await get_tree().process_frame
	dialog.hide()
	dialog.queue_free()
	return options[int(decision["index"])] if int(decision["index"]) >= 0 else {}


## Clear all logs.
## Enable or disable character controls.
## (log_text, clear_logs(), add_log() inherited from BaseHUD.)
func set_controls_disabled(disabled: bool) -> void:
	var action_blocked := active_character != null and CombatAction.is_incapacitated(active_character)
	btn_attack.disabled = disabled or action_blocked
	btn_spell.disabled = disabled or action_blocked
	btn_features.disabled = disabled or action_blocked
	btn_dodge.disabled = disabled or action_blocked
	if ordinary_actions_button != null: ordinary_actions_button.disabled = disabled or action_blocked
	btn_end_turn.disabled = disabled
	if movement_mode_picker != null:
		movement_mode_picker.disabled = disabled
	if flight_up_button != null:
		flight_up_button.disabled = disabled or flight_up_button.disabled
	if flight_down_button != null:
		flight_down_button.disabled = disabled or flight_down_button.disabled


func set_movement_modes(character: Character, selected_mode: String, speed_overrides: Dictionary = {}) -> void:
	if movement_mode_picker == null:
		return
	movement_mode_picker.clear()
	for mode in ["walk", "careful", "climb", "swim", "fly", "crawl", "stand", "long_jump", "high_jump", "spell_jump"]:
		var speed_feet := int(speed_overrides.get(mode, character.movement_speed_feet(mode))) if character != null else 0
		if speed_feet <= 0:
			continue
		var label := str(mode).replace("_", " ").capitalize()
		if mode == "careful":
			movement_mode_picker.add_item("Slow crossing · double cost")
		elif mode in ["stand", "long_jump", "high_jump"]:
			movement_mode_picker.add_item(label)
		elif mode == "spell_jump":
			movement_mode_picker.add_item("Jump spell · 10 ft")
		else:
			movement_mode_picker.add_item("%s · %d ft" % [label, speed_feet])
		movement_mode_picker.set_item_metadata(movement_mode_picker.item_count - 1, mode)
		if mode == selected_mode:
			movement_mode_picker.select(movement_mode_picker.item_count - 1)
	movement_mode_picker.visible = movement_mode_picker.item_count > 1
	if movement_mode_picker.selected < 0 and movement_mode_picker.item_count > 0:
		movement_mode_picker.select(0)
	var room := LocalRoomCombat.room()
	var has_local_flight := character != null and not room.is_empty() and int(speed_overrides.get("fly", character.movement_speed_feet("fly"))) > 0
	var has_local_levitation := character != null and not room.is_empty() and SourceBenefitRules.has_movement_mode(character, "levitate")
	if flight_altitude_label != null:
		flight_altitude_label.visible = has_local_flight or has_local_levitation
		flight_up_button.visible = has_local_flight or has_local_levitation
		flight_down_button.visible = has_local_flight or has_local_levitation
		if has_local_flight or has_local_levitation:
			var position := LocalRoomRules.coord(room.get("party_positions", {}).get(character.character_id, [0, 0]))
			var altitude := LocalRoomRules.altitude_feet(room, character.character_id)
			var floor_feet := LocalRoomRules.elevation_feet(room, position)
			flight_altitude_label.text = "Alt %d / %d ft" % [altitude, LocalRoomRules.ceiling_feet(room, position)]
			flight_up_button.text = "Up 5 ft" if has_local_levitation else "Fly up 5 ft"
			flight_down_button.text = "Down 5 ft" if has_local_levitation else "Fly down 5 ft"
			flight_up_button.disabled = (selected_mode != "fly" if has_local_flight else false) or altitude + 10 > LocalRoomRules.ceiling_feet(room, position)
			flight_down_button.disabled = (selected_mode != "fly" if has_local_flight else false) or altitude <= floor_feet


## Show a contextual hint banner (dismissible guidance on first turns).
func show_hint(msg: String) -> void:
	mode_banner.tooltip_text = msg
	if get_node_or_null("Root") is VttShell:
		$Root.help_text = msg
		return
	if hint_label == null: return
	hint_label.text = msg
	hint_label.visible = true


## Hide the hint banner.
func hide_hint() -> void:
	if get_node_or_null("Root") is VttShell:
		return
	if hint_label == null: return
	hint_label.visible = false


## Hide the dice-roll overlay immediately (e.g. when an attack is cancelled
## while the previous roll is still fading, so it doesn't linger over the board).
func hide_dice() -> void:
	if dice_display != null and dice_display.has_method("hide"):
		dice_display.visible = false


## Set the combat UI mode. Centralizes panel visibility so the player
## always sees one coherent state. The banner echoes it.
func set_mode(m: Mode) -> void:
	current_mode = m
	action_panel.visible = coin_tray == null and ((m == Mode.SELECT) or get_node_or_null("Root") is VttShell)
	spell_menu.visible = (m == Mode.SPELL)
	feature_menu.visible = (m == Mode.FEATURE)
	match m:
		Mode.SELECT: mode_banner.text = "● SELECT — choose an action"
		Mode.SPELL:
			mode_banner.text = "● SPELL — pick a spell (Esc/Cancel to back out)"
			show_hint("Choose a spell. Its costs and targeting instructions appear before casting. Esc/Cancel to back out.")
		Mode.FEATURE:
			mode_banner.text = "● FEATURE — pick a class feature"
			show_hint("Choose a class feature. Unavailable choices explain their requirements. Esc/Cancel to back out.")
	# Brief emphasis pulse so the mode change reads at a glance.
	if mode_banner != null and is_instance_valid(mode_banner) and not Settings.reduce_ui_motion:
		var t := create_tween()
		t.tween_property(mode_banner, "modulate:a", 0.35, 0.0)
		t.tween_property(mode_banner, "modulate:a", 1.0, UiThemeProfile.current().feedback_duration)


## Draw/update the HUD.
func update_hud(active_char: Character, tracker: InitiativeTracker) -> void:
	if active_character != active_char:
		_mode_popup_serial += 1
		VerbList.close_live()
	active_character = active_char
	if ordinary_actions_button != null:
		ordinary_actions_button.disabled = active_char == null or CombatAction.is_incapacitated(active_char) or (turn_budget != null and not turn_budget.can_spend("action"))
	if shield_equipment_button != null:
		var equipped_shield := not active_char.inventory.get_equipped(Inventory.Slot.SHIELD).is_empty() if active_char != null else false
		var available_shield := equipped_shield
		if active_char != null and not available_shield:
			for copy in active_char.inventory.backpack_instances():
				if str(DataLoader.get_item(str(copy.get("definition_id", ""))).get("type", "")) == "shield":
					available_shield = true
					break
		shield_equipment_button.visible = active_char != null and available_shield
		shield_equipment_button.text = "Doff Shield" if equipped_shield else "Don Shield"
		shield_equipment_button.disabled = active_char == null or CombatAction.is_incapacitated(active_char)
	if get_node_or_null("Root") is VttShell:
		$Root.active_character = active_char
		$Root.refresh_party()
	set_mode(Mode.SELECT)
	_clear_spell_selection()
	show_hint("Click a highlighted hex to move. Click an enemy, an ally or yourself to see what you can do; Q, E and R list your Action, Bonus and Reaction options." if active_char != null else "Enemy turn — waiting for the next player.")
	_update_initiative_list(tracker)
	if active_char == null:
		mode_banner.text = "Created creatures" if tracker.get_active().get("scheduling_only", false) else "Enemy turn · " + str(tracker.get_active().get("name", "Resolving"))
	_update_sidebar_stats()
	_update_weapon_info(active_char)
	
	# Character.known_spells is the ownership boundary. Class tables describe
	# progression access; they are not an alternate per-turn spell inventory.
	btn_spell.disabled = active_char == null or active_char.known_spells.is_empty() or not DruidRules.can_cast_spells(active_char)
	btn_attack.disabled = active_char != null and active_char.class_id == "familiar"
	btn_spell.tooltip_text = "No spells available for this character." if btn_spell.disabled else "Choose a spell; its costs are shown before casting."
	btn_attack.tooltip_text = "Familiars cannot make weapon attacks." if btn_attack.disabled else "Choose a target for your equipped weapon."
	if not btn_attack.disabled:
		btn_attack.tooltip_text = weapon_info.text + "\nChoose a target for your equipped weapon."
	if active_char != null and CombatAction.is_incapacitated(active_char):
		btn_attack.disabled = true
		btn_spell.disabled = true
		btn_features.disabled = true
		btn_dodge.disabled = true

	if active_char != null:
		var has_active := not FamiliarRules.state(active_char).is_empty() or not BorrowedSenses.commands(active_char).is_empty()
		for f in active_char.features:
			if f.get("type", "") in ["active", "triggered", "mode_choice"]:
				has_active = true
				break
		if active_char.class_id == "familiar":
			has_active = true
		if SpellEffects.goodberry_count_for_party(PartyManager.characters.values()) > 0:
			has_active = true
		if not has_active:
			has_active = not ModeControls.row(active_char, ModeControls.BASE_AC_CONTROL).actions.is_empty()
		if not has_active:
			has_active = active_char.inventory.backpack_instances().any(func(copy): return LightSourceRules.is_lit(copy) or LightSourceRules.can_light(active_char.inventory, str(copy.get("instance_id", ""))))
		btn_features.disabled = not has_active or CombatAction.is_incapacitated(active_char)
		btn_features.tooltip_text = "No active class features available." if not has_active else "Choose a class feature; unavailable choices explain their requirements."


func _update_initiative_list(tracker: InitiativeTracker) -> void:
	var encounter := find_child("EncounterLabel", true, false) as Label
	if encounter != null:
		encounter.text = "Combat · Round %d" % tracker.current_round
	# Compact single-line strip: active combatant leads with a ➔, others follow.
	# Players gold, monsters red. Keeps the turn order legible without eating
	# vertical space (Rook's Touch: one row, not a stacked list).
	var chips: Array[String] = []
	for i in tracker.combatants.size():
		var c := tracker.combatants[i]
		if c.get("scheduling_only", false): continue
		var lead := "➔ " if i == tracker.active_index else ""
		var color := UiThemeProfile.current().color("accent/primary" if c["is_player"] else "state/danger").to_html()
		chips.append("%s[color=%s]%s[/color]" % [lead, color, c["name"]])
	initiative_bar.text = "[b]Order:[/b]  " + "  ›  ".join(chips)
	initiative_bar.tooltip_text = initiative_bar.get_parsed_text()


func _update_sidebar_stats() -> void:
	if active_character == null:
		info_label.text = "No active character."
		return

	var text := "Active Turn:\n%s\n" % active_character.character_name
	text += "Level %d %s\n" % [active_character.level, DataLoader.get_character_class(active_character.class_id).get("name", "")]
	text += "HP: %d / %d\n" % [active_character.current_hp, active_character.max_hp]
	text += "AC: %d\n" % active_character.get_ac()
	text += "Speed: %d hexes\n\n" % active_character.get_speed()
	if active_character.get_max_focus_points() > 0:
		text += "Focus: %d / %d\n\n" % [active_character.get_focus_points(), active_character.get_max_focus_points()]

	# List spell slots remaining
	if not SpellSlotRules.pool_rows(active_character).is_empty():
		text += "Spell Slots:\n"
		for row in SpellSlotRules.pool_rows(active_character):
			var pool_label := "Pact Magic" if str(row.pool_id) == "pact" else "Ordinary"
			text += "%s level %d: %d slots\n" % [pool_label, int(row.level), int(row.remaining)]
		text += "\n"

	# List active class feature uses
	var has_uses := false
	for f in active_character.features:
		if f.get("type", "") == "active":
			if not has_uses:
				text += "Class Features:\n"
				has_uses = true
			var f_id = f["id"]
			var current_uses = active_character.feature_uses.get(f_id, 0)
			var max_uses = active_character.get_feature_max_uses(str(f_id), f)
			text += "- %s: %d/%d uses\n" % [f.get("name", f_id), current_uses, max_uses]
	if has_uses:
		text += "\n"

	var roll_token_lines := RollTokenRules.summary_lines(active_character)
	if not roll_token_lines.is_empty():
		text += "Roll Tokens:\n"
		for token_line in roll_token_lines:
			text += "- %s\n" % token_line
		text += "\n"

	var ward_lines := WardRules.summary_lines(active_character)
	if not ward_lines.is_empty():
		text += "Damage Wards:\n"
		for ward_line in ward_lines:
			text += "- %s\n" % ward_line
		text += "\n"

	# Active conditions
	if not active_character.conditions.is_empty():
		text += "Conditions:\n"
		for cond in active_character.conditions:
			var suppressed := " (suppressed)" if CombatAction.marker_suppresses(active_character, str(cond)) else ""
			text += "- %s (%d turns)%s\n" % [cond, active_character.conditions[cond], suppressed]

	info_label.text = text

	if entity_hp_bar != null and active_character != null:
		entity_hp_bar.configure("HP", active_character.max_hp)
		entity_hp_bar.set_value(active_character.current_hp)


## Show the active character's equipped weapon and its range in the sidebar.
func _update_weapon_info(active_char: Character) -> void:
	if weapon_info == null:
		return
	if active_char == null:
		weapon_info.text = "Weapon: —"
		return

	var weapon_id: String = active_char.inventory.get_weapon()
	var weapon := DataLoader.get_item(weapon_id)
	if weapon.is_empty():
		weapon_info.text = "Weapon: (unarmed)"
		return

	var w_range: int = int(weapon.get("range", 1))
	var reach_label := "melee (reach 1)" if w_range <= 1 else "range %d hexes" % w_range
	weapon_info.text = "Weapon: %s (%s)" % [weapon.get("name", weapon_id), reach_label]


# --- Spell Selection panel ---

func _clear_spell_selection() -> void:
	spells_registered.clear()
	spell_list.clear()


func _show_spell_selection() -> void:
	if active_character == null: return

	set_mode(Mode.SPELL)
	var setup := ClassTraining.setup_hint(active_character)
	if not setup.is_empty():
		show_hint(setup + " Open the character sheet outside combat to set this up.")
	build_spell_list()


## Fills spell_list / spells_registered without changing mode, so the verb
## list (CombatVerbs) reads the same rows the old spell panel showed.
func build_spell_list() -> void:
	_clear_spell_selection()
	if active_character == null: return
	# The visible list is a projection of each spell's actual owning source.
	var list_spells: Array = SpellPermissionRules.spell_ids(active_character)

	for s_id in list_spells:
		var spell_data := DataLoader.get_spell(s_id)
		if spell_data.is_empty(): continue

		var lvl: int = int(spell_data.get("level", 0))
		var lvl_str := "Cantrip" if lvl == 0 else "Lvl %d" % lvl
		var display_name := "%s (%s) - %s" % [spell_data.get("name", s_id), lvl_str, spell_data.get("damage_type", "utility")]
		var support := SpellSupport.availability(spell_data)
		if not support["available"]:
			spell_list.add_item(display_name + " [Unavailable]")
			var unavailable_index := spell_list.get_item_count() - 1
			spell_list.set_item_disabled(unavailable_index, true)
			spell_list.set_item_tooltip(unavailable_index, str(support["reason"]))
			spells_registered.append(spell_data)
			continue
		var permissions := active_character.get_spell_permissions(str(s_id))
		if permissions.is_empty():
			continue
		var disabled_reason := ""
		if str(spell_data.get("trigger", "")) == "after_melee_weapon_or_unarmed_hit":
			disabled_reason = "Cast after a melee hit"
		elif spell_data.has("after_hit"):
			disabled_reason = "Cast after a melee hit" if str(spell_data.after_hit.get("attack", "")) == "melee_or_unarmed" else "Cast after a weapon hit"
		elif str(spell_data.get("casting_time", "action")) == "reaction":
			disabled_reason = "Reaction only"
		var slot_key := str(CombatAction.get_spell_slot_level(active_character, spell_data))
		var available_pools: Array[String] = []
		for slot_pool in ["ordinary", "pact"]:
			if SpellSlotRules.available(active_character, lvl, slot_pool): available_pools.append(slot_pool)
		for permission in permissions:
			if bool(permission.get("ritual_only", false)): continue
			var source_id := str(permission.get("source_id", ""))
			var source_label := "%s (%s)" % [permission.get("label", "Spell"), permission.ability]
			var free_cast := active_character.free_spell_cast_feature(str(s_id), source_id) if lvl > 0 else {}
			var arcanum_level := WarlockRules.arcanum_cast_level(active_character, str(s_id))
			var has_free := lvl > 0 and bool(permission.get("free_payment_allowed", false)) and (not free_cast.is_empty() or (source_id == "warlock_mystic_arcanum" and arcanum_level > 0))
			var base_spell := spell_data.duplicate(true)
			base_spell["_source_permission_id"] = str(permission.get("id", ""))
			base_spell["_source_permissions"] = permissions.duplicate(true)
			base_spell["_spellcasting_ability"] = str(permission.get("ability", active_character.get_spellcasting_ability()))
			var has_any_payment := false
			if permission.get("kind", "") == "item" and int(permission.get("charge_cost", 0)) > 0 and disabled_reason.is_empty():
				var item_spell := base_spell.duplicate(true)
				item_spell["_spell_payment_kind"] = "item_charges"
				item_spell["_spell_payment_source_id"] = source_id
				if SpellPermissionRules.selection_valid(active_character, item_spell):
					spell_list.add_item("%s (%s) — %s (%d charges)" % [spell_data.get("name", s_id), lvl_str, source_label, int(permission.charge_cost)])
					spells_registered.append(item_spell)
					has_any_payment = true
			if has_free and disabled_reason.is_empty():
				var free_spell := base_spell.duplicate(true)
				free_spell["_spell_payment_kind"] = "free_cast"
				free_spell["_spell_payment_source_id"] = source_id
				free_spell["_arcanum_payment"] = arcanum_level > 0 and free_cast.is_empty()
				free_spell["_wizard_free_cast"] = source_id in ["wizard_spell_mastery", "wizard_signature_spells"]
				spell_list.add_item("%s (%s) — %s free cast" % [spell_data.get("name", s_id), lvl_str, source_label])
				spells_registered.append(free_spell)
				has_any_payment = true
			if lvl > 0 and bool(permission.get("slot_payment_allowed", false)) and disabled_reason.is_empty() and int(permission.get("maximum_level", 9)) >= lvl:
				for pool_id in available_pools:
					var slot_spell := base_spell.duplicate(true)
					slot_spell["_force_spell_slot"] = true
					slot_spell["_spell_payment_kind"] = "slot"
					slot_spell["_spell_slot_pool_id"] = pool_id
					var pool_label := "Pact Magic" if pool_id == "pact" else "ordinary"
					spell_list.add_item("%s (%s) — %s %s slot" % [spell_data.get("name", s_id), lvl_str, source_label, pool_label])
					spells_registered.append(slot_spell)
					has_any_payment = true
			var point_cost := SpellPermissionRules.point_payment_cost(permission, lvl)
			if lvl > 0 and point_cost > 0 and SpellPermissionRules.can_pay_points(active_character, permission, lvl) and disabled_reason.is_empty():
				var point_spell := base_spell.duplicate(true)
				point_spell["_spell_payment_kind"] = "points"
				spell_list.add_item("%s (%s) — %s points (%d)" % [spell_data.get("name", s_id), lvl_str, str(permission.get("point_payment", {}).get("resource_id", "resource")), point_cost])
				spells_registered.append(point_spell)
				has_any_payment = true
			if lvl == 0 and int(permission.get("charge_cost", 0)) == 0 and disabled_reason.is_empty():
				spell_list.add_item("%s (%s) — %s" % [spell_data.get("name", s_id), lvl_str, source_label])
				spells_registered.append(base_spell)
				has_any_payment = true
			if not has_any_payment:
				var locked_spell := base_spell.duplicate(true)
				spell_list.add_item("%s (%s) — %s [%s]" % [spell_data.get("name", s_id), lvl_str, source_label, disabled_reason if not disabled_reason.is_empty() else "No allowed payment"])
				var locked_index := spell_list.get_item_count() - 1
				spell_list.set_item_disabled(locked_index, true)
				spells_registered.append(locked_spell)


func _hide_spell_selection() -> void:
	set_mode(Mode.SELECT)


func _on_spell_selected(index: int) -> void:
	if index < 0 or index >= spells_registered.size(): return
	if spell_list.is_item_disabled(index): return
	var spell := spells_registered[index]
	_hide_spell_selection()
	action_selected.emit("cast_spell", {"spell": spell})


# --- Feature Selection panel ---

func _show_feature_selection() -> void:
	if active_character == null: return
	set_mode(Mode.FEATURE)
	build_feature_list()


## Fills feature_list / features_registered without changing mode (see
## build_spell_list).
func build_feature_list() -> void:
	if active_character == null: return
	feature_list.clear()
	features_registered.clear()
	var held_item_id := active_character.inventory.equipped_instance_id(Inventory.Slot.HANDS)
	var activation := active_character.inventory.held_activation(held_item_id)
	if not activation.is_empty():
		var base_cost := str(activation.action_cost)
		var activation_costs: Array = [base_cost]
		for substitute in OrdinaryActionRules.substitute_costs(active_character, "magic_item"):
			if substitute not in activation_costs: activation_costs.append(substitute)
		for charge_count in range(int(activation.minimum_charges), mini(int(activation.maximum_charges), int(activation.charges)) + 1):
			for cost in activation_costs:
				var disabled := turn_budget != null and not turn_budget.can_spend(cost)
				feature_list.add_item("%s (%d charge%s, %s)%s" % [str(activation.name), charge_count, "" if charge_count == 1 else "s", str(OrdinaryActionRules.COST_LABELS.get(cost, cost)), " [Unavailable]" if disabled else ""])
				feature_list.set_item_disabled(feature_list.get_item_count() - 1, disabled)
				features_registered.append({"id": "magic_item_activate", "instance_id": held_item_id, "charges": charge_count, "cost": cost, "type": "active"})
	if SpellRetargetRules.open(active_character):
		var retarget_cost := SpellRetargetRules.action_cost(active_character)
		var retarget_name := str(SpellRetargetRules.spell_for(active_character).get("name", "spell"))
		var retarget_disabled := turn_budget != null and not turn_budget.can_spend(retarget_cost)
		feature_list.add_item("Move %s (%s)%s" % [retarget_name, str(OrdinaryActionRules.COST_LABELS.get(retarget_cost, retarget_cost)), " [Unavailable]" if retarget_disabled else ""])
		feature_list.set_item_disabled(feature_list.get_item_count() - 1, retarget_disabled)
		feature_list.set_item_tooltip(feature_list.get_item_count() - 1, "Its target dropped to 0 Hit Points. Choose a new creature you can see within range.")
		features_registered.append({"id": "spell_retarget", "name": "Move " + retarget_name, "type": "active", "action_cost": retarget_cost})
	var movable_zone := SharedZones.movable_for(SharedZones.host(), active_character)
	if not movable_zone.is_empty():
		var zone_cost := SharedZones.move_cost(movable_zone)
		var zone_disabled := turn_budget != null and not turn_budget.can_spend(zone_cost)
		feature_list.add_item("%s (%s)%s" % [SharedZones.move_label(movable_zone), str(OrdinaryActionRules.COST_LABELS.get(zone_cost, zone_cost)), " [Unavailable]" if zone_disabled else ""])
		feature_list.set_item_disabled(feature_list.get_item_count() - 1, zone_disabled)
		features_registered.append({"id": "shared_zone_move", "name": SharedZones.move_label(movable_zone), "type": "active", "action_cost": zone_cost})
	for granted in SpellGrantedActions.available(active_character):
		var granted_cost := str(granted.cost)
		var granted_disabled := turn_budget != null and not turn_budget.can_spend(granted_cost)
		feature_list.add_item("%s (%s)%s" % [SpellGrantedActions.label(granted), str(OrdinaryActionRules.COST_LABELS.get(granted_cost, granted_cost)), " [Unavailable]" if granted_disabled else ""])
		feature_list.set_item_disabled(feature_list.get_item_count() - 1, granted_disabled)
		feature_list.set_item_tooltip(feature_list.get_item_count() - 1, "Granted by %s: no new slot." % str(granted.spell.get("name", "a spell")))
		features_registered.append({"id": "spell_granted_action", "granted_key": str(granted.key), "name": SpellGrantedActions.label(granted), "type": "active", "action_cost": granted_cost})
	var berries_available := SpellEffects.goodberry_count_for_party(PartyManager.characters.values())
	if berries_available > 0:
		var berry_disabled := turn_budget != null and not turn_budget.can_spend("bonus_action")
		feature_list.add_item("Eat Goodberry (%d remaining, Bonus Action)" % berries_available + (" [Unavailable]" if berry_disabled else ""))
		feature_list.set_item_disabled(feature_list.get_item_count() - 1, berry_disabled)
		feature_list.set_item_tooltip(feature_list.get_item_count() - 1, "A party member can eat one magically created berry to regain 1 Hit Point.")
		features_registered.append({"id": "goodberry_eat", "name": "Eat Goodberry", "type": "active", "action_cost": "bonus_action"})
	if chain_attack_available:
		feature_list.add_item("Familiar Attack (forgo one attack, Reaction)")
		features_registered.append({"id": "chain_familiar_attack", "name": "Familiar Attack", "type": "active", "action_cost": "free"})
	for illusion_caster in illusions_to_investigate:
		feature_list.add_item("Investigate Illusion (Action)")
		features_registered.append({"id": "investigate_illusion", "name": "Investigate Illusion", "type": "active", "action_cost": "action", "caster_id": str(illusion_caster)})
	if light_marker_active:
		feature_list.add_item("Dismiss Light (Action)")
		features_registered.append({"id": "dismiss_light", "name": "Dismiss Light", "type": "active", "action_cost": "action"})
		feature_list.add_item("%s Light (free)" % ("Uncover" if light_marker_covered else "Cover"))
		features_registered.append({"id": "cover_light", "name": "Cover Light", "type": "active", "action_cost": "free"})
	if CombatAction.has_condition(active_character, "detect_magic"):
		var detect_disabled := turn_budget != null and not turn_budget.can_spend("magic_action")
		feature_list.add_item("Inspect Magic Auras (Magic Action)" + (" [Unavailable]" if detect_disabled else ""))
		feature_list.set_item_disabled(feature_list.get_item_count() - 1, detect_disabled)
		feature_list.set_item_tooltip(feature_list.get_item_count() - 1, "Spend a Magic action to reveal schools on nearby modeled magical effects.")
		features_registered.append({"id": "detect_magic_inspect", "name": "Inspect Magic Auras", "type": "active", "action_cost": "magic_action"})
	if mage_hand_active:
		var control_disabled := turn_budget != null and not turn_budget.can_spend("magic_action")
		feature_list.add_item("Control Mage Hand (Magic Action)" + (" [Unavailable]" if control_disabled else ""))
		feature_list.set_item_disabled(feature_list.get_item_count() - 1, control_disabled)
		feature_list.set_item_tooltip(feature_list.get_item_count() - 1, "Move the spectral hand up to 30 feet, keeping it within 30 feet of you.")
		features_registered.append({"id": "mage_hand_control", "name": "Control Mage Hand", "type": "active", "action_cost": "magic_action"})
		feature_list.add_item("Dismiss Mage Hand (Magic Action)" + (" [Unavailable]" if control_disabled else ""))
		feature_list.set_item_disabled(feature_list.get_item_count() - 1, control_disabled)
		features_registered.append({"id": "mage_hand_dismiss", "name": "Dismiss Mage Hand", "type": "active", "action_cost": "magic_action"})
	if SpellCastMarkers.marker_kind(str(active_character.concentrating_on.get("spell_id", ""))) == "floating_lights":
		var move_disabled := turn_budget != null and not turn_budget.can_spend("bonus_action")
		feature_list.add_item("Move Dancing Lights (Bonus Action)" + (" [Unavailable]" if move_disabled else ""))
		feature_list.set_item_disabled(feature_list.get_item_count() - 1, move_disabled)
		feature_list.set_item_tooltip(feature_list.get_item_count() - 1, "Move the linked lights up to 60 feet. They must remain within 120 feet of you.")
		features_registered.append({"id": "dancing_lights_move", "name": "Move Dancing Lights", "type": "active", "action_cost": "bonus_action"})
	# Legacy native Moonbeam / Cloud of Daggers zones from older saves; shared zones use shared_zone_move.
	if str(active_character.concentrating_on.get("spell_id", "")) == "moonbeam" and not SharedZones.concentration_is_shared(active_character):
		var moonbeam_move_disabled := turn_budget != null and not turn_budget.can_spend("magic_action")
		feature_list.add_item("Move Moonbeam (Magic Action)" + (" [Unavailable]" if moonbeam_move_disabled else ""))
		feature_list.set_item_disabled(feature_list.get_item_count() - 1, moonbeam_move_disabled)
		feature_list.set_item_tooltip(feature_list.get_item_count() - 1, "Move the Moonbeam Cylinder up to 60 feet. Available on later turns while you concentrate.")
		features_registered.append({"id": "moonbeam_move", "name": "Move Moonbeam", "type": "active", "action_cost": "magic_action"})
	if str(active_character.concentrating_on.get("spell_id", "")) == "cloud_of_daggers" and not SharedZones.concentration_is_shared(active_character):
		var daggers_move_disabled := turn_budget != null and not turn_budget.can_spend("magic_action")
		feature_list.add_item("Move Cloud of Daggers (Magic Action)" + (" [Unavailable]" if daggers_move_disabled else ""))
		feature_list.set_item_disabled(feature_list.get_item_count() - 1, daggers_move_disabled)
		feature_list.set_item_tooltip(feature_list.get_item_count() - 1, "On a later turn, teleport the 5-foot Cube up to 30 feet.")
		features_registered.append({"id": "cloud_of_daggers_move", "name": "Move Cloud of Daggers", "type": "active", "action_cost": "magic_action"})
	if str(active_character.concentrating_on.get("spell_id", "")) == "conjure_animals" and not SharedZones.concentration_is_shared(active_character):
		var animals_disabled := not bool(active_character.feature_uses.get("conjure_animals_moved_this_turn", false)) or bool(active_character.feature_uses.get("conjure_animals_pack_moved_this_turn", false))
		feature_list.add_item("Move Conjure Animals Pack (Free)" + (" [Move first]" if not bool(active_character.feature_uses.get("conjure_animals_moved_this_turn", false)) else " [Used]" if animals_disabled else ""))
		feature_list.set_item_disabled(feature_list.get_item_count() - 1, animals_disabled)
		feature_list.set_item_tooltip(feature_list.get_item_count() - 1, "After you move on your turn, move the spectral pack up to 30 feet to an unoccupied space.")
		features_registered.append({"id": "conjure_animals_move", "name": "Move Conjure Animals Pack", "type": "active"})
	if str(active_character.concentrating_on.get("spell_id", "")) == "conjure_celestial" and not SharedZones.concentration_is_shared(active_character):
		var celestial_disabled := not bool(active_character.feature_uses.get("conjure_celestial_moved_this_turn", false)) or bool(active_character.feature_uses.get("conjure_celestial_pillar_moved_this_turn", false))
		feature_list.add_item("Move Conjure Celestial Pillar (Free)" + (" [Move first]" if not bool(active_character.feature_uses.get("conjure_celestial_moved_this_turn", false)) else " [Used]" if celestial_disabled else ""))
		feature_list.set_item_disabled(feature_list.get_item_count() - 1, celestial_disabled)
		feature_list.set_item_tooltip(feature_list.get_item_count() - 1, "After you move on your turn, move the pillar up to 30 feet once per turn.")
		features_registered.append({"id": "conjure_celestial_move", "name": "Move Conjure Celestial Pillar", "type": "active"})
	if str(active_character.concentrating_on.get("spell_id", "")) == "conjure_fey":
		var fey_move_disabled := turn_budget != null and not turn_budget.can_spend("bonus_action")
		feature_list.add_item("Teleport Conjure Fey Spirit (Bonus Action)" + (" [Unavailable]" if fey_move_disabled else ""))
		feature_list.set_item_disabled(feature_list.get_item_count() - 1, fey_move_disabled)
		feature_list.set_item_tooltip(feature_list.get_item_count() - 1, "On a later turn, teleport the spirit up to 30 feet to an unoccupied space and make its melee spell attack.")
		features_registered.append({"id": "conjure_fey_move", "name": "Teleport Conjure Fey Spirit", "type": "active", "action_cost": "bonus_action"})
	if SharedZones.grants_bonus_disengage(active_character):
		var disengage_disabled := turn_budget != null and not turn_budget.can_spend("bonus_action")
		feature_list.add_item("Disengage (Bonus Action)" + (" [Unavailable]" if disengage_disabled else ""))
		feature_list.set_item_disabled(feature_list.get_item_count() - 1, disengage_disabled)
		feature_list.set_item_tooltip(feature_list.get_item_count() - 1, "%s lets you take the Disengage action as a Bonus Action." % str(DataLoader.get_spell(str(active_character.concentrating_on.get("spell_id", ""))).get("name", "Your spell")))
		features_registered.append({"id": "zone_disengage", "name": "Disengage", "type": "active", "action_cost": "bonus_action"})
	if active_character.has_feature("sorcerer_sorcery_points"):
		var conversion_levels := SorcererRules.available_slot_conversion_levels(active_character)
		var conversion_disabled := conversion_levels.is_empty()
		feature_list.add_item("Font of Magic: Convert Slot to Points (Free)" + (" [Unavailable]" if conversion_disabled else ""))
		feature_list.set_item_disabled(feature_list.get_item_count() - 1, conversion_disabled)
		feature_list.set_item_tooltip(feature_list.get_item_count() - 1, "Expend a spell slot and gain Sorcery Points equal to its level. No action required.")
		features_registered.append({"id": "sorcerer_font_of_magic_convert", "name": "Convert Slot to Points", "type": "active"})
		var created_levels := SorcererRules.available_created_slot_levels(active_character)
		var creation_disabled := created_levels.is_empty() or (turn_budget != null and not turn_budget.can_spend("bonus_action"))
		feature_list.add_item("Font of Magic: Create Spell Slot (Bonus Action)" + (" [Unavailable]" if creation_disabled else ""))
		feature_list.set_item_disabled(feature_list.get_item_count() - 1, creation_disabled)
		feature_list.set_item_tooltip(feature_list.get_item_count() - 1, "Spend Sorcery Points to create a level 1–5 spell slot. The slot vanishes after a Long Rest.")
		features_registered.append({"id": "sorcerer_font_of_magic_create", "name": "Create Spell Slot", "type": "active"})

	for copy in active_character.inventory.backpack_instances():
		var item := DataLoader.get_item(str(copy.definition_id))
		var copy_id := str(copy.instance_id)
		var item_name := str(item.get("name", copy.definition_id))
		if bool(LightSourceRules.policy(str(copy.definition_id)).get("hoodable", false)):
			var hood_disabled := CombatAction.is_incapacitated(active_character) or (turn_budget != null and not turn_budget.can_spend("bonus_action"))
			feature_list.add_item("%s hood on %s [%s] (Bonus Action)%s" % ["Raise" if LightSourceRules.is_hooded(copy) else "Lower", item_name, copy_id, " [Unavailable]" if hood_disabled else ""])
			feature_list.set_item_disabled(feature_list.item_count - 1, hood_disabled)
			features_registered.append({"id": "hood_light_copy", "instance_id": copy_id})
		if LightSourceRules.is_lit(copy):
			var ext_disabled := turn_budget != null and not turn_budget.can_spend("action")
			feature_list.add_item("Extinguish %s [%s] (Action)%s" % [item_name, copy_id, " [Unavailable]" if ext_disabled else ""])
			feature_list.set_item_disabled(feature_list.item_count - 1, ext_disabled)
			features_registered.append({"id": "extinguish_light_copy", "instance_id": copy_id})
			continue
		if LightSourceRules.can_light(active_character.inventory, copy_id):
			var authored_cost := str(item.get("action_cost", "action"))
			var light_cost := CombatTurnBudget.budget_kind(authored_cost)
			var light_disabled := CombatAction.is_incapacitated(active_character) or (turn_budget != null and not turn_budget.can_spend(light_cost))
			feature_list.add_item("Light %s [%s] (%s)%s" % [item_name, copy_id, CombatTurnBudget.cost_label(authored_cost), " [Unavailable]" if light_disabled else ""])
			feature_list.set_item_disabled(feature_list.item_count - 1, light_disabled)
			features_registered.append({"id": "consume_copy", "item_id": copy.definition_id, "instance_id": copy_id})
			continue
		if item.has("ground_hazard") and not LocalRoomCombat.room().is_empty():
			feature_list.add_item("Deploy %s [%s] (Utilize)" % [item_name, copy_id])
			features_registered.append({"id":"consume_copy", "item_id":copy.definition_id, "instance_id":copy_id})
			continue
		if not item.has("binding") and (item.get("type") != "consumable" or CombatChildActions.units(item) == 0): continue
		feature_list.add_item("Use %s [%s]" % [item_name, copy_id])
		features_registered.append({"id":"consume_copy", "item_id":copy.definition_id, "instance_id":copy_id})
	if LocalRoomCombat.room().get("areas", []).any(func(area): return area.get("unlit", false)):
		feature_list.add_item("Ignite ground oil (Utilize)")
		features_registered.append({"id": "ground_ignite"})
	for offer in ItemLifecycleControls.offers(active_character):
		var blocked := ItemLifecycleControls.error(active_character, offer, _mode_budget())
		feature_list.add_item(str(offer.text) + (" [%s]" % blocked if not blocked.is_empty() else ""))
		feature_list.set_item_disabled(feature_list.item_count - 1, not blocked.is_empty())
		features_registered.append({"id": "item_lifecycle_control", "offer": offer})
	# Batch 055 S-156: command each exact owned created actor (one row per actor id).
	var command_state := get_parent()
	if command_state != null and "player_entities" in command_state:
		for created in CreatedCommandRules.actors(command_state, active_character):
			var cmd := CreatedCommandRules.policy(CreatedCommandRules._template(active_character, created))
			for order in cmd.orders:
				var base_error := CreatedCommandRules.command_error(command_state, active_character, created.character_id, order, "*") if order == "attack" else CreatedCommandRules.command_error(command_state, active_character, created.character_id, order)
				if order == "attack" and base_error.begins_with("Choose a living enemy"): base_error = ""
				var cost_label := CreatedCommandRules.cost_label(CreatedCommandRules.cost(cmd, order)) # Batch 060: per-order declared cost.
				feature_list.add_item("Command %s [%s]: %s (%s)%s" % [created.character_name, created.character_id.get_slice(":", created.character_id.get_slice_count(":") - 1), order.capitalize(), cost_label, "" if base_error.is_empty() else " [%s]" % base_error])
				feature_list.set_item_disabled(feature_list.item_count - 1, not base_error.is_empty())
				features_registered.append({"id": "command_created_actor", "actor_id": created.character_id, "order": order})
	# Batch 052: owned mode_choice rules and their exclusive upgrade options.
	for mode_row in ModeControls.rows(active_character):
		var mode_actions: Array = mode_row.actions
		if mode_actions.is_empty():
			feature_list.add_item(ModeControls.label(mode_row))
			feature_list.set_item_disabled(feature_list.item_count - 1, true)
			features_registered.append({"id": "feature_mode_control", "feature_id": mode_row.feature_id, "kind": "", "token": mode_row.token})
			continue
		for kind in mode_actions:
			# Batch 057: a declared cost is shown, and an unpayable act is offered disabled.
			var mode_cost := ModeControls.cost(active_character, mode_row.feature_id, kind)
			var mode_block := ModeControls.cost_error(active_character, mode_row.feature_id, kind, _mode_budget())
			var cost_text := "" if mode_cost == "none" else " (%s)" % CombatTurnBudget.cost_label(mode_cost)
			feature_list.add_item("%s: %s%s%s" % [ModeControls.kind_label(kind), ModeControls.label(mode_row), cost_text, "" if mode_block.is_empty() else " [%s]" % mode_block.replace("_", " ")])
			feature_list.set_item_disabled(feature_list.item_count - 1, not mode_block.is_empty())
			feature_list.set_item_tooltip(feature_list.item_count - 1, str(active_character.get_feature(mode_row.feature_id).get("description", "")))
			features_registered.append({"id": "feature_mode_control", "feature_id": mode_row.feature_id, "kind": kind, "token": mode_row.token})
	var activation_features: Array[Dictionary] = []
	for owned_feature in active_character.features:
		if owned_feature.has("executor") and owned_feature.has("resource_pool"):
			var source_ids := ResourcePoolRules.source_instance_ids(active_character, str(owned_feature["resource_pool"].get("id", "")))
			if source_ids.is_empty():
				var unavailable_feature: Dictionary = owned_feature.duplicate(true)
				unavailable_feature["source_instance_id"] = ""
				activation_features.append(unavailable_feature)
			else:
				for source_instance_id in source_ids:
					var source_feature: Dictionary = owned_feature.duplicate(true)
					source_feature["source_instance_id"] = source_instance_id
					activation_features.append(source_feature)
		else:
			activation_features.append(owned_feature)
	for f in activation_features:
		if f.has("child_actions"):
			feature_list.add_item(str(f.get("name", f.id)) + " (" + str(f.action_cost).replace("_", " ") + ")")
			feature_list.set_item_disabled(feature_list.item_count - 1, not CombatChildActions.available(active_character, f, turn_budget))
			features_registered.append(f)
			continue
		var resource_slot_effect: Dictionary = {}
		var ward_slot_effect: Dictionary = {}
		var has_rest_slot_recovery := false
		for effect in f.get("effects", []):
			if effect.get("type", "") == "resource_from_spell_slot":
				resource_slot_effect = effect
			elif effect.get("type", "") == "damage_ward_pool" and bool(effect.get("bonus_action_slot_recharge", false)):
				ward_slot_effect = effect
			elif effect.get("type", "") == "rest_slot_recovery":
				has_rest_slot_recovery = true
		if has_rest_slot_recovery or f.has("activation_seconds"):
			continue
		if f.get("type", "") != "active" and f.get("id", "") != "druid_wild_companion" and resource_slot_effect.is_empty() and ward_slot_effect.is_empty(): continue

		var f_id = f["id"]
		if f_id == "druid_wild_resurgence":
			var available_mode := str(DruidRules.wild_resurgence_state(active_character).get("mode", ""))
			var exchanges := {
				"slot_to_wild_shape": ["Slot → Wild Shape", "Spend a spell slot to regain one Wild Shape use. Free, once per turn when the pool is empty."],
				"wild_shape_to_slot": ["Wild Shape → Level 1 Slot", "Spend one Wild Shape use to create a level 1 slot. Free, once per Long Rest."]
			}
			for mode in exchanges:
				var available := str(mode) == available_mode
				feature_list.add_item("%s: %s (%s)" % [f.get("name", f_id), exchanges[mode][0], "Free" if available else "Unavailable"])
				feature_list.set_item_disabled(feature_list.item_count - 1, not available)
				feature_list.set_item_tooltip(feature_list.item_count - 1, exchanges[mode][1])
				features_registered.append(f.merged({"wild_resurgence_mode": mode}))
			continue
		if f_id == "druid_wild_companion":
			var has_slot := false
			for remaining in active_character.spell_slots.values():
				if int(remaining) > 0:
					has_slot = true
					break
			var has_shape_use := int(active_character.feature_uses.get("druid_wild_shape_uses", 0)) > 0
			var disabled := not has_slot and not has_shape_use
			if turn_budget != null:
				disabled = disabled or not turn_budget.can_spend("magic_action")
			feature_list.add_item("Wild Companion (Magic Action)" + (" [No cost available]" if disabled else ""))
			feature_list.set_item_disabled(feature_list.get_item_count() - 1, disabled)
			features_registered.append(f)
			continue
		if f_id == "druid_nature_magician":
			var conversions := DruidRules.nature_magician_options(active_character)
			var disabled := conversions.is_empty()
			feature_list.add_item("Nature Magician (Free)" + (" [Unavailable]" if disabled else ""))
			feature_list.set_item_disabled(feature_list.get_item_count() - 1, disabled)
			features_registered.append(f)
			continue
		if f_id == "familiar_movement_form":
			feature_list.add_item("Shape-Shift (Action)")
			feature_list.set_item_disabled(feature_list.item_count - 1, turn_budget != null and not turn_budget.can_spend("action"))
			features_registered.append(f)
			continue
		if f_id == "familiar_help":
			feature_list.add_item("Help (Action)")
			features_registered.append(f)
			continue
		if not resource_slot_effect.is_empty():
			var resource_id := str(resource_slot_effect.get("resource_id", ""))
			var current := int(active_character.feature_uses.get(resource_id, 0))
			var maximum := active_character.get_feature_max_uses(resource_id)
			var has_slot := SpellSlotRules.available(active_character, 1)
			var disabled := current >= maximum or not has_slot
			feature_list.add_item("%s (Free; %d/%d Inspiration)" % [f.get("name", f_id), current, maximum])
			var font_index := feature_list.get_item_count() - 1
			feature_list.set_item_disabled(font_index, disabled)
			feature_list.set_item_tooltip(font_index, "Spend one spell slot to regain one Bardic Inspiration use. No action required.")
			features_registered.append(f)
			continue
		if not ward_slot_effect.is_empty():
			var pool_id := str(f.get("id", ""))
			var ward_active := WardRules.has_active_ward(active_character, pool_id)
			var ward_current := WardRules.get_ward_hp(active_character, pool_id)
			var ward_max := WardRules.get_ward_max_hp(active_character, pool_id)
			var has_slot := false
			for slot_key in active_character.spell_slots:
				if int(slot_key) >= 1 and int(active_character.spell_slots[slot_key]) > 0:
					has_slot = true
					break
			var bonus_available := turn_budget == null or turn_budget.can_spend("bonus_action")
			var disabled := not ward_active or ward_current >= ward_max or not has_slot or not bonus_available
			var status_suffix := ""
			if not ward_active:
				status_suffix = " [Create ward first]"
			elif ward_current >= ward_max:
				status_suffix = " [At max HP]"
			elif not has_slot:
				status_suffix = " [No slots]"
			elif not bonus_available:
				status_suffix = " [Unavailable]"
			feature_list.add_item("%s: Expend Slot (Bonus Action; %d/%d HP)%s" % [f.get("name", f_id), ward_current, ward_max, status_suffix])
			var ward_index := feature_list.get_item_count() - 1
			feature_list.set_item_disabled(ward_index, disabled)
			feature_list.set_item_tooltip(ward_index, "As a Bonus Action, expend one spell slot to restore Hit Points to %s equal to twice the slot's level." % f.get("name", f_id))
			features_registered.append(f)
			continue
		var resource_id := str(f.get("resource_id", f_id))
		var current_uses: int = active_character.feature_uses.get(resource_id, 0)
		var max_uses: int = active_character.get_feature_max_uses(resource_id)
		var uses_per: String = f.get("uses_per", "combat")
		var display_name := "%s (%d/%d uses per %s)" % [f.get("name", f_id), current_uses, max_uses, uses_per.replace("_", " ")]
		if resource_id != f_id:
			display_name = "%s (%d/%d %s)" % [f.get("name", f_id), current_uses, max_uses, "Channel Divinity" if resource_id in ["cleric_channel_divinity", "paladin_channel_divinity"] else "shared uses"]
		if f_id == "fighter_second_wind":
			display_name = "Second Wind %d/%d (Bonus)" % [current_uses, max_uses]
		elif f_id == "fighter_action_surge":
			display_name = "Action Surge %d/%d (Free)" % [current_uses, max_uses]
		
		# Gray out if no uses left
		var disabled: bool = current_uses < int(f.get("resource_cost", 1)) or (f_id == "fighter_action_surge" and active_character.feature_uses.get("fighter_action_surge_used", false))
		if f_id in ["cleric_divine_spark", "cleric_turn_undead"]:
			disabled = disabled or not ClericRules.channel_divinity_error(active_character).is_empty()
		if turn_budget != null and f.has("action_cost"):
			disabled = disabled or not turn_budget.can_spend(str(f.get("action_cost", "action")))
		if str(f_id).begins_with("monk_"):
			var focus_cost := int(f.get("focus_cost", 0))
			display_name = "%s%s" % [f.get("name", f_id), (" (%d Focus)" % focus_cost) if focus_cost > 0 else ""]
			if f_id == "monk_wholeness_of_body":
				display_name = "Wholeness of Body %d/%d (Bonus)" % [current_uses, max_uses]
			disabled = disabled or (focus_cost > 0 and active_character.get_focus_points() < focus_cost)
			if f_id == "monk_bonus_unarmed_strike":
				disabled = disabled or not active_character.can_use_martial_arts()
		if f_id == "druid_wild_shape" and DruidRules.is_shaped(active_character):
			display_name = "Return to normal form (Bonus Action)"
			disabled = turn_budget != null and not turn_budget.can_spend("bonus_action")
		else:
			if disabled:
				display_name += " [No uses]"
		if f.has("executor"):
			var source_instance_id := str(f.get("source_instance_id", ""))
			var available := ClassFeature.availability(active_character, f, null if _substitution_available(f) else turn_budget, source_instance_id)
			disabled = not available["available"]
			display_name = "%s %d/%d (%s)" % [f.get("name", f_id), available["remaining"], available["maximum"], str(available["action_cost"]).replace("_", " ").capitalize()]
			var target_mode := str(f.get("target", "self"))
			if target_mode != "self":
				var range_ft := int(f.get("range_feet", 0))
				if target_mode == "area":
					var radius_ft := int(f.get("area_radius_feet", 0))
					display_name += " [Area %dft]" % radius_ft if radius_ft > 0 else " [Area]"
				elif range_ft > 0:
					display_name += " [%s, %dft]" % [target_mode.capitalize(), range_ft]
				else:
					display_name += " [%s]" % target_mode.capitalize()
			if f.has("resource_pool") and not source_instance_id.is_empty():
				display_name += " [%s]" % source_instance_id
			if f_id == "barbarian_rage" and active_character.has_condition("raging"):
				display_name = "Extend Rage (Bonus Action)"
			if disabled:
				display_name += " [%s]" % available["reason"]

		if f_id in ["monk_flurry_of_blows", "monk_bonus_unarmed_strike"] and get_parent().get("remaining_flurry_swings") != null and int(get_parent().remaining_flurry_swings) > 0:
			disabled = false
			display_name = "Continue unarmed strikes (%d remaining)" % int(get_parent().remaining_flurry_swings)
		feature_list.add_item(display_name)
		var item_idx := feature_list.get_item_count() - 1
		feature_list.set_item_disabled(item_idx, disabled)
		if f_id == "fighter_second_wind":
			feature_list.set_item_tooltip(item_idx, "Bonus Action: heal 1d10+%d HP. Short Rest restores one use; Long Rest restores all." % active_character.level)
		elif f_id == "monk_wholeness_of_body":
			feature_list.set_item_tooltip(item_idx, "Bonus Action: heal Martial Arts die (%s) + Wisdom modifier HP. Long Rest restores all uses." % active_character.get_martial_arts_die())
		else:
			feature_list.set_item_tooltip(item_idx, str(f.get("description", "")))
		features_registered.append(f)
	for gift in CapturedGrantRules.query(active_character):
		if gift.effect == "weapon_attack_bonus": continue # Offered on the captured attack, not as an HP command.
		feature_list.add_item("Gift: %s %d (%s)" % ["Recover HP" if gift.effect == "heal_self" else "Gain Temporary HP", int(gift.value), str(gift.use_cost).replace("_", " ").capitalize()])
		feature_list.set_item_tooltip(feature_list.item_count - 1, "From %s; expires in %d campaign seconds." % [gift.giver_id, int(gift.expires_at_seconds) - int(GameManager.campaign_elapsed_seconds)])
		var disabled := not active_character.reaction_available if gift.use_cost == "reaction" else (turn_budget == null or not turn_budget.can_spend(str(gift.use_cost)))
		feature_list.set_item_disabled(feature_list.item_count - 1, disabled)
		features_registered.append({"id":"use_captured_grant", "grant_id":gift.grant_id})
	var aura_groups := {}
	for record in AuraProtectionRules.offers(active_character).values():
		var group: String = record.effect.group
		if aura_groups.has(group): continue
		aura_groups[group] = true
		feature_list.add_item("Choose aura protection: " + group)
		features_registered.append({"id":"choose_aura_protection", "group":group})
	var protection_groups := {}
	for grant in ProtectionRules.owned(active_character):
		if grant.effect.stacking!="exclusive" or protection_groups.has(grant.effect.group): continue
		protection_groups[grant.effect.group]=true
		feature_list.add_item("Choose protection: "+str(grant.effect.group))
		features_registered.append({"id":"choose_protection","group":grant.effect.group})
	for carrier in SourceBenefitRules.query(active_character):
		if carrier.kind != "cast": continue
		feature_list.add_item("Dismiss %s (%s)" % [DataLoader.get_spell(carrier.definition_id).get("name", "benefit"), carrier.source_instance_id])
		features_registered.append({"id":"dismiss_source_benefit", "source_instance_id":carrier.source_instance_id})
	if active_character != null and CombatAction.has_marker(active_character, "gaseous_movement"):
		features_registered.append({"id":"end_gaseous_form", "name":"End Gaseous Form (Magic)", "type":"active"})
	for grant in active_character.active_campaign_modifier_grants():
		var source_id := str(grant.get("source_instance_id", ""))
		var grant_id := str(grant.get("grant_instance_id", ""))
		var display := "Dismiss %s %+d (%s)" % [str(grant.get("key", "AC")), int(grant.get("amount", 0)), source_id]
		feature_list.add_item(display)
		feature_list.set_item_tooltip(feature_list.get_item_count() - 1, "Dismiss this active timed benefit now. Its source cooldown, if authored, starts at the current campaign time.")
		features_registered.append({"id": "dismiss_timed_numeric_modifier", "name": display, "source_instance_id": source_id, "grant_instance_id": grant_id, "type": "active"})
	for command in BorrowedSenses.commands(active_character):
		feature_list.add_item("%s (%s)" % [command.name, str(command.action_cost).replace("_", " ").capitalize()])
		feature_list.set_item_disabled(feature_list.item_count - 1, turn_budget != null and not turn_budget.can_spend(command.action_cost))
		features_registered.append(command)
	var familiar_record := FamiliarRules.state(active_character)
	for id in ["created_attack", "created_guard", "animated_attack", "animated_guard"]:
		var command := CreatedCreatureRules.command_feature(active_character, id)
		if command.is_empty(): continue
		feature_list.add_item("%s (Bonus Action)" % command["name"])
		feature_list.set_item_disabled(feature_list.item_count - 1, turn_budget != null and not turn_budget.can_spend("bonus_action"))
		features_registered.append(command)
	if not familiar_record.is_empty():
		for id in ["familiar_recall", "familiar_dismiss", "familiar_release", "familiar_senses"]:
			var command := FamiliarRules.command_feature(active_character, id)
			if command.is_empty(): continue
			var cost := str(command["action_cost"])
			feature_list.add_item("%s (%s)" % [command["name"], "Bonus Action" if cost == "bonus_action" else "Magic action"])
			feature_list.set_item_disabled(feature_list.item_count - 1, turn_budget != null and not turn_budget.can_spend(cost))
			features_registered.append(command)
	var steed_state := PaladinRules.find_steed_state(active_character)
	if not steed_state.is_empty() and int(steed_state.get("current_hp", 0)) > 0:
		var is_mounted := bool(steed_state.get("mounted", false))
		feature_list.add_item("Dismount Steed" if is_mounted else "Mount Steed")
		feature_list.set_item_tooltip(feature_list.get_item_count() - 1, "Mount or dismount during your move; spend half your Speed.")
		features_registered.append({"id": "toggle_find_steed_mount", "name": "Dismount Steed" if is_mounted else "Mount Steed", "type": "active"})
		if is_mounted:
			for steed_feature in PaladinRules.find_steed_features(steed_state):
				if str(steed_feature.get("action_cost", "")) != "bonus_action":
					continue
				var bonus_disabled := turn_budget != null and not turn_budget.can_spend("bonus_action")
				feature_list.add_item("Steed: %s (Bonus Action)%s" % [str(steed_feature.get("name", "Ability")), " [Unavailable]" if bonus_disabled else ""])
				feature_list.set_item_disabled(feature_list.get_item_count() - 1, bonus_disabled)
				features_registered.append(steed_feature.duplicate(true))


func _hide_feature_selection() -> void:
	set_mode(Mode.SELECT)


func _on_feature_selected(index: int) -> void:
	if index < 0 or index >= features_registered.size(): return
	if feature_list.is_item_disabled(index): return
	var picked := features_registered[index]
	_hide_feature_selection()
	await run_feature(picked)


## Runs one feature row: the old feature panel and the verb list both land here.
func run_feature(feature: Dictionary) -> void:
	var feature_owner := active_character
	var feature_turn := CombatAction.active_turn_serial
	if feature.has("wild_resurgence_mode"):
		action_selected.emit("use_feature", {"feature": feature, "wild_resurgence_mode": feature.wild_resurgence_mode})
		return
	if str(feature.get("id", "")) == "item_lifecycle_control":
		request_item_lifecycle(feature_owner, feature.offer)
		return
	if str(feature.get("id", "")) == "command_created_actor":
		if active_character == feature_owner: request_created_command(feature_owner, feature)
		return
	if str(feature.get("id", "")) == "feature_mode_control":
		if not str(feature.kind).is_empty(): request_mode_control(feature_owner, feature)
		return
	if str(feature.get("id", "")) == "ground_ignite":
		action_selected.emit("ground_ignite", {})
		return
	if str(feature.get("id", "")) == "consume_copy":
		if active_character == feature_owner: action_selected.emit("use_item", {"item":{"id":feature.item_id, "instance_id":feature.instance_id}})
		return
	if str(feature.get("id", "")) == "hood_light_copy":
		if active_character == feature_owner: action_selected.emit("hood_light", {"instance_id": str(feature.instance_id)})
		return
	if str(feature.get("id", "")) == "extinguish_light_copy":
		if active_character == feature_owner: action_selected.emit("extinguish_light", {"instance_id": str(feature.instance_id)})
		return
	if feature.has("child_actions"):
		if active_character == feature_owner: action_selected.emit("use_feature", {"feature":feature})
		return
	if str(feature.get("id", "")) == "use_captured_grant":
		if active_character == feature_owner: action_selected.emit("use_captured_grant", {"grant_id":feature.grant_id})
		return
	if str(feature.get("id", "")) == "choose_aura_protection":
		if active_character == feature_owner: action_selected.emit("choose_aura_protection", {"group":feature.group})
		return
	if feature.has("transfer_grant") or feature.has("allocation") or feature.has("temporary_hp_grant"):
		if active_character == feature_owner: action_selected.emit("use_feature", {"feature":feature})
		return
	if str(feature.get("id", "")) == "choose_protection":
		if active_character==feature_owner: action_selected.emit("choose_protection",{"group":feature.get("group","")})
		return
	if str(feature.get("id", "")) == "end_gaseous_form":
		if active_character == feature_owner: action_selected.emit("end_gaseous_form", {})
		return
	if str(feature.get("id", "")) == "dismiss_source_benefit":
		if active_character == feature_owner:
			action_selected.emit("dismiss_source_benefit", {"source_instance_id":str(feature.source_instance_id)})
		return
	if str(feature.get("id", "")) == "dismiss_timed_numeric_modifier":
		if active_character == feature_owner:
			action_selected.emit("dismiss_timed_numeric_modifier", {"source_instance_id": str(feature.get("source_instance_id", "")), "grant_instance_id": str(feature.get("grant_instance_id", ""))})
		return
	if str(feature.get("id", "")) == "magic_item_activate":
		if active_character == feature_owner:
			action_selected.emit("activate_magic_item", {"instance_id": str(feature.get("instance_id", "")), "charges": int(feature.get("charges", 0)), "cost": str(feature.get("cost", "magic_action"))})
		return
	if str(feature.get("id", "")) == "toggle_find_steed_mount":
		if active_character == feature_owner:
			action_selected.emit("toggle_find_steed_mount", {})
		return
	if str(feature.get("id", "")) == "goodberry_eat":
		if active_character == feature_owner:
			action_selected.emit("eat_goodberry", {})
		return
	if str(feature.get("id", "")) == "dancing_lights_move":
		if active_character == feature_owner:
			action_selected.emit("move_dancing_lights", {})
		return
	if str(feature.get("id", "")) == "spell_retarget":
		if active_character == feature_owner:
			action_selected.emit("retarget_spell", {})
		return
	if str(feature.get("id", "")) == "shared_zone_move":
		if active_character == feature_owner:
			action_selected.emit("move_shared_zone", {})
		return
	if str(feature.get("id", "")) == "spell_granted_action":
		if active_character == feature_owner:
			action_selected.emit("use_granted_spell", {"granted_key": str(feature.get("granted_key", ""))})
		return
	if str(feature.get("id", "")) == "moonbeam_move":
		if active_character == feature_owner:
			action_selected.emit("move_moonbeam", {})
		return
	if str(feature.get("id", "")) == "cloud_of_daggers_move":
		if active_character == feature_owner:
			action_selected.emit("move_cloud_of_daggers", {})
		return
	if str(feature.get("id", "")) == "conjure_animals_move":
		if active_character == feature_owner:
			action_selected.emit("move_conjure_animals", {})
		return
	if str(feature.get("id", "")) == "conjure_celestial_move":
		if active_character == feature_owner:
			action_selected.emit("move_conjure_celestial", {})
		return
	if str(feature.get("id", "")) == "conjure_fey_move":
		if active_character == feature_owner:
			action_selected.emit("move_conjure_fey", {})
		return
	if str(feature.get("id", "")) == "zone_disengage":
		if active_character == feature_owner:
			action_selected.emit("zone_disengage", {})
		return
	if str(feature.get("id", "")) == "chain_familiar_attack":
		if active_character == feature_owner:
			action_selected.emit("chain_familiar_attack", {})
		return
	if str(feature.get("id", "")) == "investigate_illusion":
		if active_character == feature_owner:
			action_selected.emit("investigate_illusion", {"caster_id": str(feature.get("caster_id", ""))})
		return
	if str(feature.get("id", "")) == "cover_light":
		if active_character == feature_owner:
			action_selected.emit("cover_light", {})
		return
	if str(feature.get("id", "")) == "dismiss_light":
		if active_character == feature_owner:
			action_selected.emit("dismiss_light", {})
		return
	if str(feature.get("id", "")) == "detect_magic_inspect":
		if active_character == feature_owner:
			action_selected.emit("detect_magic_inspect", {})
		return
	if str(feature.get("id", "")) == "mage_hand_control":
		if active_character == feature_owner:
			action_selected.emit("control_mage_hand", {})
		return
	if str(feature.get("id", "")) == "mage_hand_dismiss":
		if active_character == feature_owner:
			action_selected.emit("dismiss_mage_hand", {})
		return
	if str(feature.get("id", "")) in ["sorcerer_font_of_magic_convert", "sorcerer_font_of_magic_create"]:
		if str(feature.get("id", "")) == "sorcerer_font_of_magic_create":
			var slot_level := await request_sorcerer_font_slot_level(feature_owner, true)
			if active_character == feature_owner and feature_turn == CombatAction.active_turn_serial and slot_level > 0:
				action_selected.emit("font_of_magic_create", {"slot_level": slot_level})
		else:
			var slot := await request_slot_source(SorcererRules.available_slot_conversions(feature_owner))
			if active_character == feature_owner and feature_turn == CombatAction.active_turn_serial and not slot.is_empty():
				action_selected.emit("font_of_magic_convert", {"slot_level": int(slot.level), "slot_pool_id": str(slot.pool_id)})
		return
	if str(feature.get("id", "")) == "druid_wild_companion":
		var choice := await request_wild_companion_choice(active_character)
		if active_character == feature_owner and not choice.is_empty():
			action_selected.emit("use_feature", {"feature": feature, "wild_companion_choice": choice})
		return
	if str(feature.get("id", "")) == "druid_nature_magician":
		var uses_to_convert := await request_nature_magician_choice(active_character)
		if active_character == feature_owner and uses_to_convert > 0:
			action_selected.emit("use_feature", {"feature": feature, "wild_shape_uses": uses_to_convert})
		return
	if feature.get("resource_pool", {}).has("die_size"):
		var source_instance_id := str(feature.get("source_instance_id", ""))
		var pool_state := ResourcePoolRules.availability(active_character, source_instance_id)
		var spend_choice: Dictionary = feature["resource_pool"].get("spend_choice", {})
		var maximum := mini(int(spend_choice.get("maximum", 0)), int(pool_state.get("current", 0)))
		var minimum := int(spend_choice.get("minimum", 1))
		if maximum < minimum:
			return
		var owned_pool: Dictionary = active_character.numeric_resource_pools.get(source_instance_id, {})
		var selected_quantity := await request_pool_quantity(minimum, maximum, int(owned_pool.get("die_size", 0)), owned_pool.get("captured_dice", []))
		if active_character == feature_owner and selected_quantity > 0:
			feature = feature.duplicate(true)
			feature["selected_pool_quantity"] = selected_quantity
			action_selected.emit("use_feature", {"feature": feature})
		return
	if feature.has("resource_exchange"):
		var exchange: Dictionary = feature["resource_exchange"]
		var payment_sources := ResourcePoolRules.exchange_payment_sources(active_character, exchange)
		if payment_sources.is_empty():
			return
		var payment_labels: Dictionary = {}
		for source_id in payment_sources:
			payment_labels[source_id] = "Pay from %s" % ResourcePoolRules.exchange_payment_label(active_character, source_id)
		var payment_source := payment_sources[0] if GameManager.test_mode else await _request_popup_choice("Choose the exact pool source to pay", payment_sources, payment_labels)
		if payment_source not in payment_sources:
			return
		var restoration_sources := ResourcePoolRules.exchange_restoration_sources(active_character, payment_source, exchange)
		if restoration_sources.is_empty():
			return
		var restoration_labels: Dictionary = {}
		for source_id in restoration_sources:
			restoration_labels[source_id] = ResourcePoolRules.exchange_restoration_label(active_character, source_id)
		var restoration_source := restoration_sources[0] if GameManager.test_mode else await _request_popup_choice("Choose the exact pool source to restore", restoration_sources, restoration_labels)
		if restoration_source not in restoration_sources or active_character != feature_owner:
			return
		feature = feature.duplicate(true)
		feature["selected_payment_source_instance_id"] = payment_source
		feature["selected_restoration_source_instance_id"] = restoration_source
		action_selected.emit("use_feature", {"feature": feature})
		return
	var resource_slot_effect: Dictionary = {}
	var ward_slot_effect: Dictionary = {}
	for effect in feature.get("effects", []):
		if effect.get("type", "") == "resource_from_spell_slot":
			resource_slot_effect = effect
		elif effect.get("type", "") == "damage_ward_pool" and bool(effect.get("bonus_action_slot_recharge", false)):
			ward_slot_effect = effect
	if not resource_slot_effect.is_empty() or not ward_slot_effect.is_empty():
		feature = feature.duplicate(true)
		if not resource_slot_effect.is_empty():
			var slot := await request_slot_source(SpellSlotRules.pool_rows(feature_owner).filter(func(row): return int(row.remaining) > 0))
			if slot.is_empty():
				return
			feature["selected_spell_slot_level"] = int(slot.level)
			feature["selected_spell_slot_pool_id"] = str(slot.pool_id)
		else:
			var selected_slot := await request_spell_slot(feature_owner)
			if selected_slot <= 0:
				return
			feature["selected_spell_slot_level"] = selected_slot
	elif feature.get("id", "") in ["monk_patient_defense", "monk_step_of_the_wind"]:
		var selected_option := await request_monk_bonus_action(str(feature["id"]))
		if selected_option.is_empty():
			return
		feature = feature.duplicate(true)
		feature["selected_action"] = selected_option
	elif feature.get("effects", []).any(func(e): return e.get("type", "") == "cunning_action"):
		var selected_action := await request_movement_bonus_action(true)
		if selected_action.is_empty():
			return
		feature = feature.duplicate(true)
		feature["selected_action"] = selected_action
	if active_character == feature_owner and feature_turn == CombatAction.active_turn_serial:
		action_selected.emit("use_feature", {"feature": feature})


func request_slot_source(rows: Array[Dictionary]) -> Dictionary:
	if rows.is_empty():
		return {}
	if GameManager.test_mode:
		return rows[0]
	var choices: Array[String] = []
	var labels := {}
	for index in rows.size():
		var row := rows[index]
		var choice := str(index)
		choices.append(choice)
		labels[choice] = "%s level %d (%d remaining)" % ["Pact" if row.pool_id == "pact" else "Ordinary", int(row.level), int(row.remaining)]
	var selected := await _request_popup_choice("Choose a spell slot", choices, labels)
	return {} if selected.is_empty() else rows[int(selected)]


func request_spell_slot(character: Character, minimum_level: int = 1, pool_id: String = "ordinary", prompt: String = "Which spell slot?") -> int:
	var slot_levels: Array[int] = []
	for row in SpellSlotRules.pool_rows(character):
		if str(row.pool_id) == pool_id and int(row.level) >= minimum_level and int(row.remaining) > 0:
			slot_levels.append(int(row.level))
	slot_levels.sort()
	if slot_levels.is_empty():
		return 0
	if GameManager.test_mode:
		return slot_levels[0]
	var menu := PopupMenu.new()
	menu.title = prompt
	for level in slot_levels:
		menu.add_item("Level %d (%d remaining)" % [level, SpellSlotRules.remaining(character, pool_id, level)], level)
	add_child(menu)
	var decision := {"slot_level": 0, "done": false}
	menu.id_pressed.connect(func(id: int):
		decision["slot_level"] = id
		decision["done"] = true
	)
	menu.popup_hide.connect(func(): decision["done"] = true)
	ModalSurface.show_title(menu)
	menu.popup_centered(Vector2i(300, 160))
	var timeout := get_tree().create_timer(15.0)
	while not decision["done"] and timeout.time_left > 0.0:
		await get_tree().process_frame
	menu.queue_free()
	return int(decision["slot_level"])


func request_formula_number(input_id: String, minimum: int, maximum: int) -> Variant:
	var options: Array[String] = []
	var labels := {}
	for number in range(minimum, maximum + 1):
		options.append(str(number))
		labels[str(number)] = str(number)
	if GameManager.test_mode: return minimum
	var selected := await _request_popup_choice("Choose number: %s" % input_id, options, labels)
	return int(selected) if selected in options else null


func request_pool_quantity(minimum: int, maximum: int, die_size: int, captured_dice: Array = []) -> int:
	var options: Array[String] = []
	var labels: Dictionary = {}
	for quantity in range(minimum, maximum + 1):
		var key := str(quantity)
		options.append(key)
		labels[key] = "%d d%d%s" % [quantity, die_size, "s" if quantity != 1 else ""]
		if not captured_dice.is_empty():
			var faces: Array[String] = []
			for die in captured_dice.slice(0, quantity): faces.append("%d (d%d)" % [int(die.face), int(die.die_size)])
			labels[key] = "Spend %d captured dice: %s" % [quantity, ", ".join(faces)]
	if options.is_empty():
		return 0
	if GameManager.test_mode:
		return minimum
	var selected := await _request_popup_choice("Choose how many d%d uses to spend" % die_size, options, labels)
	return int(selected) if selected.is_valid_int() else 0


func request_sorcerer_font_slot_level(character: Character, create_slot: bool) -> int:
	var slot_levels := SorcererRules.available_created_slot_levels(character) if create_slot else SorcererRules.available_slot_conversion_levels(character)
	if slot_levels.is_empty():
		return 0
	if GameManager.test_mode:
		return slot_levels[0]
	var menu := PopupMenu.new()
	menu.title = "Create which spell slot?" if create_slot else "Convert which spell slot?"
	for level in slot_levels:
		if create_slot:
			menu.add_item("Create level %d slot (%d Sorcery Points)" % [level, int(SorcererRules.SLOT_POINT_COSTS[level])], level)
		else:
			menu.add_item("Convert level %d slot into %d Sorcery Point%s" % [level, level, "" if level == 1 else "s"], level)
	add_child(menu)
	var decision := {"slot_level": 0, "done": false}
	menu.id_pressed.connect(func(id: int):
		decision["slot_level"] = id
		decision["done"] = true
	)
	menu.popup_hide.connect(func(): decision["done"] = true)
	ModalSurface.show_title(menu)
	menu.popup_centered(Vector2i(360, 200))
	var timeout := get_tree().create_timer(15.0)
	while not decision["done"] and timeout.time_left > 0.0:
		await get_tree().process_frame
	menu.queue_free()
	return int(decision["slot_level"])


func request_wild_companion_choice(character: Character) -> Dictionary:
	var forms := DruidRules.wild_companion_forms()
	if forms.is_empty():
		return {}
	var form_id := str(forms[0].get("id", ""))
	if not GameManager.test_mode:
		var form_menu := PopupMenu.new()
		for index in forms.size():
			form_menu.add_item(str(forms[index].get("name", "Familiar")), index)
		add_child(form_menu)
		var form_decision := {"index": -1, "done": false}
		form_menu.id_pressed.connect(func(id: int):
			form_decision["index"] = id
			form_decision["done"] = true
		)
		form_menu.popup_hide.connect(func(): form_decision["done"] = true)
		ModalSurface.show_title(form_menu)
		form_menu.popup_centered(Vector2i(280, 180))
		while not form_decision["done"]:
			await get_tree().process_frame
		if int(form_decision["index"]) < 0 or int(form_decision["index"]) >= forms.size():
			form_menu.queue_free()
			return {}
		form_id = str(forms[int(form_decision["index"])].get("id", ""))
		form_menu.queue_free()
	var has_slot := false
	for remaining in character.spell_slots.values():
		if int(remaining) > 0:
			has_slot = true
			break
	var has_shape_use := int(character.feature_uses.get("druid_wild_shape_uses", 0)) > 0
	if not has_slot and not has_shape_use:
		return {}
	var cost := "spell_slot" if has_slot else "wild_shape"
	if not GameManager.test_mode and has_slot and has_shape_use:
		var cost_menu := PopupMenu.new()
		cost_menu.add_item("Expend a spell slot", 0)
		cost_menu.add_item("Expend a Wild Shape use", 1)
		add_child(cost_menu)
		var cost_decision := {"value": -1, "done": false}
		cost_menu.id_pressed.connect(func(id: int):
			cost_decision["value"] = id
			cost_decision["done"] = true
		)
		cost_menu.popup_hide.connect(func(): cost_decision["done"] = true)
		ModalSurface.show_title(cost_menu)
		cost_menu.popup_centered(Vector2i(280, 120))
		while not cost_decision["done"]:
			await get_tree().process_frame
		if int(cost_decision["value"]) < 0:
			cost_menu.queue_free()
			return {}
		cost = "spell_slot" if int(cost_decision["value"]) == 0 else "wild_shape"
		cost_menu.queue_free()
	return {"form_id": form_id, "cost": cost}


func request_find_steed_choice(spell_data: Dictionary) -> Dictionary:
	var summon: Dictionary = spell_data.get("summoned_creature", {})
	var forms: Array = summon.get("forms", [])
	var creature_types: Array = summon.get("creature_types", [])
	if forms.is_empty() or creature_types.is_empty():
		return {}
	if GameManager.test_mode:
		return {"form": str(forms[0]), "creature_type": str(creature_types[0])}
	var options: Array[Dictionary] = []
	var menu := PopupMenu.new()
	for form in forms:
		for creature_type in creature_types:
			options.append({"form": str(form), "creature_type": str(creature_type)})
			menu.add_item("%s (%s)" % [str(form).capitalize(), str(creature_type).capitalize()], options.size() - 1)
	add_child(menu)
	var decision := {"index": -1, "done": false}
	menu.id_pressed.connect(func(id: int):
		decision["index"] = id
		decision["done"] = true
	)
	menu.popup_hide.connect(func(): decision["done"] = true)
	ModalSurface.show_title(menu)
	menu.popup_centered(Vector2i(300, 300))
	while not decision["done"]:
		await get_tree().process_frame
	var selected: Dictionary = {}
	var index := int(decision["index"])
	if index >= 0 and index < options.size():
		selected = options[index]
	menu.queue_free()
	return selected


func request_spell_payment(character: Character, spell_id: String) -> Dictionary:
	var choices := SpellPermissionRules.payment_choices(character, spell_id)
	if choices.is_empty(): return {}
	var ids: Array[String] = []
	var labels := {}
	for index in choices.size():
		var row: Dictionary = choices[index]
		var permission: Dictionary = row._source_permissions[0]
		var id := str(index)
		ids.append(id)
		var payment := str(row._spell_payment_kind).replace("_", " ")
		if payment.is_empty(): payment = "Cantrip"
		if payment == "slot": payment = "%s level %d slot" % ["Pact Magic" if row.get("_spell_slot_pool_id", "ordinary") == "pact" else "Ordinary", int(row._selected_spell_slot_level)]
		labels[id] = "%s (%s) — %s" % [permission.get("label", "Spell"), permission.ability, payment]
	var selected := ids[0] if ids.size() == 1 or GameManager.test_mode else await _request_popup_choice("%s: choose a source and payment" % DataLoader.get_spell(spell_id).get("name", spell_id), ids, labels)
	return choices[int(selected)] if selected in ids else {}


func request_damage_type_choice(options: Array, label: String) -> String:
	if options.is_empty():
		return ""
	if GameManager.test_mode:
		return str(options[0])
	var menu := PopupMenu.new()
	for index in options.size():
		menu.add_item(str(options[index]).capitalize(), index)
	add_child(menu)
	var decision := {"index": -1, "done": false}
	menu.id_pressed.connect(func(id: int):
		decision["index"] = id
		decision["done"] = true
	)
	menu.popup_hide.connect(func(): decision["done"] = true)
	ModalSurface.show_title(menu)
	menu.popup_centered(Vector2i(260, 140))
	while not decision["done"]:
		await get_tree().process_frame
	var selected := ""
	if int(decision["index"]) >= 0 and int(decision["index"]) < options.size():
		selected = str(options[int(decision["index"])])
	menu.queue_free()
	return selected


func request_nature_magician_choice(character: Character) -> int:
	var options := DruidRules.nature_magician_options(character)
	if options.is_empty():
		return 0
	if GameManager.test_mode:
		return int(options[0].get("uses", 0))
	var menu := PopupMenu.new()
	for index in options.size():
		var option: Dictionary = options[index]
		menu.add_item("Expend %d Wild Shape use%s for a level %d slot" % [int(option["uses"]), "" if int(option["uses"]) == 1 else "s", int(option["spell_level"])], index)
	add_child(menu)
	var decision := {"index": -1, "done": false}
	menu.id_pressed.connect(func(id: int):
		decision["index"] = id
		decision["done"] = true
	)
	menu.popup_hide.connect(func(): decision["done"] = true)
	ModalSurface.show_title(menu)
	menu.popup_centered(Vector2i(350, 180))
	while not decision["done"]:
		await get_tree().process_frame
	var uses := 0
	if int(decision["index"]) >= 0 and int(decision["index"]) < options.size():
		uses = int(options[int(decision["index"])].get("uses", 0))
	menu.queue_free()
	return uses


func request_wild_shape_form(character: Character) -> String:
	var forms := DruidRules.form_options(character)
	if forms.is_empty():
		show_hint("No known eligible Beast forms. Open Class Progression outside combat and learn a form before using Wild Shape.")
		add_log("Wild Shape needs a known eligible Beast form; no use or action was spent.")
		return ""
	if GameManager.test_mode:
		return "__revert" if DruidRules.is_shaped(character) else str(forms[0].get("id", ""))
	var menu := PopupMenu.new()
	var item_forms: Dictionary = {}
	var next_id := 1
	if DruidRules.is_shaped(character):
		menu.add_item("Return to normal form (Bonus Action)", 0)
	for form in forms:
		menu.add_item("Become %s (Bonus Action)" % str(form.get("name", form.get("id", "Beast"))), next_id)
		item_forms[next_id] = str(form.get("id", ""))
		next_id += 1
	add_child(menu)
	var decision := {"form_id": "", "done": false}
	menu.id_pressed.connect(func(id: int):
		decision["form_id"] = "__revert" if id == 0 else str(item_forms.get(id, ""))
		decision["done"] = true
	)
	menu.popup_hide.connect(func(): decision["done"] = true)
	ModalSurface.show_title(menu)
	menu.popup_centered(Vector2i(340, 220))
	var timeout := get_tree().create_timer(15.0)
	while not decision["done"] and timeout.time_left > 0.0:
		await get_tree().process_frame
	menu.queue_free()
	return str(decision["form_id"])


func request_deflect_target(candidates: Array[Dictionary]) -> int:
	if candidates.is_empty() or GameManager.test_mode:
		return -1
	var menu := PopupMenu.new()
	for index in candidates.size():
		menu.add_item("Redirect to %s (1 Focus)" % candidates[index].get("name", "enemy"), index)
	add_child(menu)
	var decision := {"selected": -1, "done": false}
	menu.id_pressed.connect(func(id: int):
		decision["selected"] = id
		decision["done"] = true
	)
	menu.popup_hide.connect(func(): decision["done"] = true)
	ModalSurface.show_title(menu)
	menu.popup_centered(Vector2i(360, 180))
	var timeout := get_tree().create_timer(8.0)
	while not decision["done"] and timeout.time_left > 0.0:
		await get_tree().process_frame
	menu.queue_free()
	return int(decision["selected"])


func request_lay_on_hands_conditions(conditions: Array[String], maximum: int) -> Array[String]:
	var selected: Array[String] = []
	if GameManager.test_mode or conditions.is_empty() or maximum <= 0:
		return selected
	var labels := {
		"poisoned": "Poisoned", "blinded": "Blinded", "charmed": "Charmed", "deafened": "Deafened",
		"frightened": "Frightened", "paralyzed": "Paralyzed", "stunned": "Stunned",
		"__done": "Finish selection",
	}
	while selected.size() < mini(maximum, conditions.size()):
		var options: Array[String] = []
		for condition in conditions:
			if condition not in selected:
				options.append(condition)
		options.append("__done")
		var choice := await _request_popup_choice("Lay on Hands: choose a condition to remove", options, labels)
		if choice.is_empty() or choice == "__done":
			break
		selected.append(choice)
	return selected


func request_abjure_foes_targets(candidates: Array[Dictionary], maximum: int) -> Array[String]:
	var selected: Array[String] = []
	if maximum <= 0 or candidates.is_empty():
		return selected
	if GameManager.test_mode:
		for index in mini(maximum, candidates.size()):
			selected.append(str(candidates[index].get("id", "")))
		return selected
	var labels: Dictionary = {"__done": "Finish target selection"}
	for candidate in candidates:
		labels[str(candidate.get("id", ""))] = str(candidate.get("name", "Creature"))
	while selected.size() < maximum:
		var options: Array[String] = []
		for candidate in candidates:
			var target_id := str(candidate.get("id", ""))
			if target_id not in selected:
				options.append(target_id)
		options.append("__done")
		var choice := await _request_popup_choice("Abjure Foes: choose target %d of up to %d" % [selected.size() + 1, maximum], options, labels)
		if choice.is_empty() or choice == "__done":
			break
		selected.append(choice)
	return selected


func request_spirit_guardians_exemptions(candidates: Array[Dictionary], seeded_ids: Array = []) -> Array[String]:
	var selected: Array[String] = []
	if GameManager.test_mode:
		var candidate_ids: Array[String] = []
		for candidate in candidates:
			candidate_ids.append(str(candidate.get("id", "")))
		for target_id in seeded_ids:
			if str(target_id) in candidate_ids:
				selected.append(str(target_id))
		return selected
	var labels: Dictionary = {"__done": "Finish selection"}
	for candidate in candidates:
		labels[str(candidate.get("id", ""))] = str(candidate.get("name", "Creature"))
	while true:
		var options: Array[String] = []
		for candidate in candidates:
			var target_id := str(candidate.get("id", ""))
			if target_id not in selected:
				options.append(target_id)
		options.append("__done")
		var choice := await _request_popup_choice("Spirit Guardians: choose creatures to leave unaffected", options, labels)
		if choice.is_empty() or choice == "__done":
			break
		selected.append(choice)
	return selected


func request_beacon_of_hope_targets(candidates: Array[Dictionary], seeded_ids: Array = []) -> Array[String]:
	var selected: Array[String] = []
	if GameManager.test_mode:
		var candidate_ids: Array[String] = []
		for candidate in candidates:
			candidate_ids.append(str(candidate.get("id", "")))
		for target_id in seeded_ids:
			if str(target_id) in candidate_ids:
				selected.append(str(target_id))
		return selected
	var labels: Dictionary = {"__done": "Finish selection"}
	for candidate in candidates:
		labels[str(candidate.get("id", ""))] = str(candidate.get("name", "Creature"))
	while true:
		var options: Array[String] = []
		for candidate in candidates:
			var target_id := str(candidate.get("id", ""))
			if target_id not in selected:
				options.append(target_id)
		options.append("__done")
		var choice := await _request_popup_choice("Beacon of Hope: choose any number of creatures within 30 feet", options, labels)
		if choice.is_empty() or choice == "__done":
			break
		selected.append(choice)
	return selected


func request_sorcerer_careful_spell_targets(caster: Character, candidates: Array[Dictionary], selection_limit: int = -1, choice_title: String = "Careful Spell: choose a creature that automatically succeeds") -> Array[String]:
	var selected: Array[String] = []
	var maximum := SorcererRules.careful_spell_target_limit(caster) if selection_limit < 0 else selection_limit
	if candidates.is_empty() or maximum <= 0:
		return selected
	if GameManager.test_mode:
		for index in mini(maximum, candidates.size()):
			var target_id := str(candidates[index].get("id", ""))
			if not target_id.is_empty():
				selected.append(target_id)
		return selected
	var labels: Dictionary = {"__done": "Finish target selection"}
	for candidate in candidates:
		labels[str(candidate.get("id", ""))] = str(candidate.get("name", "Creature"))
	while selected.size() < maximum:
		var options: Array[String] = []
		for candidate in candidates:
			var target_id := str(candidate.get("id", ""))
			if not target_id.is_empty() and target_id not in selected:
				options.append(target_id)
		if options.is_empty():
			break
		options.append("__done")
		var choice := await _request_popup_choice(choice_title, options, labels)
		if choice.is_empty() or choice == "__done":
			break
		selected.append(choice)
	return selected


func request_empowered_spell_dice(caster: Character, details: Dictionary, max_dice_override: int = -1) -> Array[int]:
	var selected: Array[int] = []
	var dice := Dice.selectable_dice(details)
	var cha_mod := maxi(1, caster.ability_scores.get_ability_modifier("CHA"))
	var maximum := mini(max_dice_override, cha_mod) if max_dice_override > 0 else cha_mod
	if GameManager.test_mode:
		if not dice.is_empty():
			selected.append(0)
		return selected
	var labels := {"__done": "Finish selection (new rolls must stand)"}
	for index in dice.size():
		labels[str(index)] = "Die %d: d%d rolled %d" % [index + 1, dice[index]["sides"], dice[index]["value"]]
	while selected.size() < maximum:
		var options: Array[String] = []
		for index in dice.size():
			if index not in selected:
				options.append(str(index))
		if options.is_empty():
			break
		options.append("__done")
		var choice := await _request_popup_choice("Empowered Spell: choose up to %d damage dice" % maximum, options, labels)
		if choice.is_empty() or choice == "__done":
			break
		selected.append(int(choice))
	return selected


func request_barbarian_brutal_strike(character: Character) -> Array[String]:
	var available := BarbarianRules.brutal_strike_options(character)
	var needed := 2 if character.has_feature("barbarian_improved_brutal_strike_17") else 1
	if GameManager.test_mode:
		var defaults: Array[String] = ["hamstring"]
		if needed == 2:
			defaults.append("sundering")
		return defaults
	var labels := {"forceful": "Forceful Blow", "hamstring": "Hamstring Blow", "staggering": "Staggering Blow", "sundering": "Sundering Blow"}
	var selected: Array[String] = []
	for index in needed:
		var options: Array[String] = []
		for option in available:
			if option not in selected:
				options.append(option)
		var choice := await _request_popup_choice("Choose Brutal Strike effect %d of %d" % [index + 1, needed], options, labels)
		if choice.is_empty():
			return []
		selected.append(choice)
	return selected


func request_rogue_cunning_strike(character: Character, target: Dictionary, sneak_attack_dice: int) -> Array[String]:
	if GameManager.test_mode or character == null or sneak_attack_dice <= 0:
		return []
	var options := RogueRules.cunning_strike_options(character, target)
	var labels := {
		"poison": "Poison (1d6; Poisoner's Kit)",
		"trip": "Trip (1d6; Large or smaller)",
		"withdraw": "Withdraw (1d6; move without opportunity attacks)",
		"daze": "Daze (2d6; CON save)",
		"knock_out": "Knock Out (6d6; CON save)",
		"obscure": "Obscure (3d6; DEX save)"
	}
	var selected: Array[String] = []
	var remaining := sneak_attack_dice
	var max_effects := RogueRules.cunning_strike_max_effects(character)
	while selected.size() < max_effects and not options.is_empty():
		var affordable: Array[String] = []
		for option in options:
			if option not in selected and RogueRules.cunning_strike_dice_cost(option) <= remaining:
				affordable.append(option)
		if affordable.is_empty():
			break
		var choice := await _request_popup_choice("Choose Cunning Strike (%d Sneak Attack dice available)" % remaining, affordable, labels)
		if choice.is_empty():
			break
		selected.append(choice)
		remaining -= RogueRules.cunning_strike_dice_cost(choice)
	return selected


var _command_popup_serial := 0

## Batch 055 S-156: an attack order asks for its target; Cancel or a stale
## answer spends nothing. The combat state validates again before charging.
func request_created_command(owner: Character, offer: Dictionary) -> void:
	var data := {"actor_id": str(offer.actor_id), "order": str(offer.order)}
	if data.order == "attack":
		var state := get_parent()
		var ids: Array[String] = ["cancel"]
		var labels := {"cancel": "Cancel"}
		for m in state.monster_entities:
			if m.get("is_alive", false):
				ids.append(str(m.id))
				labels[str(m.id)] = str(m.get("name", m.id))
		_command_popup_serial += 1
		var serial := _command_popup_serial
		var turn := CombatAction.active_turn_serial
		var picked := await _request_popup_choice("Command target", ids, labels)
		if picked.is_empty() or picked == "cancel":
			add_log("Command canceled; nothing was spent.")
			return
		if serial != _command_popup_serial or turn != CombatAction.active_turn_serial or active_character != owner:
			add_log("That choice is no longer current; nothing was spent.")
			return
		data["target_id"] = picked
	action_selected.emit("command_created_actor", data)


var _mode_popup_serial := 0
var item_lifecycle_serial := 0

func request_item_lifecycle(owner: Character, offer: Dictionary) -> void:
	item_lifecycle_serial += 1
	var result := await ItemLifecycleUI.request(self, owner, offer, item_lifecycle_serial)
	add_log(str(result.message))
	if result.get("success", false) and str(result.get("cost_kind", "free")) in ["action", "magic_action", "bonus_action"]:
		await get_parent()._completed_player_action(owner)
	if active_character != null: update_hud(active_character, get_parent().tracker)

## Batch 052: Cancel plus exactly the offered options. Cancel, closing the popup,
## a newer mode popup, a changed turn or changed state (token) spend nothing.
## Batch 057: the combat state that pays declared mode costs (null outside combat).
func _mode_budget() -> Object:
	var state := get_parent()
	return state if state != null and state.has_method("can_pay_mode_cost") else null


func request_mode_control(owner: Character, offer: Dictionary) -> Dictionary:
	var feature_id := str(offer.feature_id)
	var kind := str(offer.kind)
	var row := ModeControls.row(owner, feature_id)
	var choices: Array[String] = ["cancel"]
	var labels := {"cancel": "Cancel"}
	for option in ModeControls.options(row, kind):
		choices.append(option)
		labels[option] = ModeControls.option_label(row, kind, option)
	_mode_popup_serial += 1
	var serial := _mode_popup_serial
	var turn := CombatAction.active_turn_serial
	var picked := await _request_popup_choice("%s: %s" % [ModeControls.kind_label(kind), row.name], choices, labels)
	var result := {"success": false, "reason": "canceled"}
	if picked.is_empty() or picked == "cancel":
		add_log("%s: canceled; nothing was spent." % row.name)
		return result
	if serial != _mode_popup_serial or turn != CombatAction.active_turn_serial or active_character != owner:
		add_log("That choice is no longer current; nothing was spent.")
		return {"success": false, "reason": "stale"}
	result = ModeControls.apply(owner, feature_id, kind, picked, str(offer.token), _mode_budget())
	if result.success:
		add_log("%s: %s %s." % [row.name, ModeControls.kind_label(kind).to_lower(), ModeControls.option_label(row, kind, picked)])
		_update_sidebar_stats()
		if str(result.get("cost_kind", "free")) in ["action", "magic_action", "bonus_action"]:
			await get_parent()._completed_player_action(owner)
	elif result.reason == "stale":
		add_log("That choice is no longer current; nothing was spent.")
	else:
		add_log("%s refused (%s); nothing was spent." % [row.name, result.reason])
	return result


func request_hit_option(prompt: String, options: Array[String], labels: Dictionary) -> String:
	if GameManager.test_mode: return ""
	return await _request_popup_choice(prompt, options, labels)


func _request_popup_choice(prompt: String, options: Array[String], labels: Dictionary) -> String:
	var menu := PopupMenu.new()
	menu.title = prompt
	for index in options.size():
		menu.add_item(str(labels.get(options[index], options[index])), index)
	add_child(menu)
	var decision := {"selected": -1, "done": false}
	menu.id_pressed.connect(func(id: int):
		decision["selected"] = id
		decision["done"] = true
	)
	menu.popup_hide.connect(func(): decision["done"] = true)
	ModalSurface.show_title(menu)
	menu.popup_centered(Vector2i(360, 180))
	var timeout := get_tree().create_timer(30.0)
	while not decision["done"] and timeout.time_left > 0.0:
		if not is_inside_tree() or not is_instance_valid(menu):
			return ""
		var scene_tree = get_tree()
		if scene_tree == null:
			return ""
		await scene_tree.process_frame
	if not is_instance_valid(menu):
		return ""
	menu.queue_free()
	var selected := int(decision["selected"])
	return options[selected] if selected >= 0 and selected < options.size() else ""


func request_failed_save_numeric_bonus(owner_label: String, ability: String, total: int, dc: int, options: Array[Dictionary], provisional_saved: bool = false) -> String:
	if options.is_empty() or GameManager.test_mode:
		return ""
	var choices: Array[String] = [""]
	var labels := {"": "Decline"}
	for option in options:
		var source_id := str(option.get("source_instance_id", ""))
		if source_id.is_empty():
			continue
		choices.append(source_id)
		if str(option.get("resolution", "")) == "test_reroll":
			var scope := "reroll the kept natural d20" if str(option.get("reroll_mode", "")) == "natural_only" else "reroll the whole test"
			var dice_policy := "keep captured bonus dice" if str(option.get("bonus_dice_policy", "")) == "keep" else "reroll captured bonus dice"
			var keep_policy := "choose old or new" if str(option.get("selection_policy", "")) == "choose_old_or_new" else "new result stands"
			var bonus_note := " +%d captured level bonus" % int(option.get("level_bonus", 0)) if int(option.get("level_bonus", 0)) != 0 else ""
			labels[source_id] = "%s — %s; %s; %s mode%s; %s (%d use%s)" % [str(option.get("label", source_id)), scope, dice_policy, str(option.get("new_roll_mode", "captured")), bonus_note, keep_policy, int(option.get("cost", 0)), "" if int(option.get("cost", 0)) == 1 else "s"]
		elif str(option.get("resolution", "numeric_bonus")) == "outcome_override":
			var payment_note := "paid when chosen"
			var outcome_label := "make this save succeed" if str(option.get("outcome", "success")) == "success" else "make this save fail"
			labels[source_id] = "%s — %s (%d use%s; paid when chosen)" % [str(option.get("label", source_id)), outcome_label, int(option.get("cost", 0)), "" if int(option.get("cost", 0)) == 1 else "s"]
		elif str(option.get("resolution", "")) == "die_bonus":
			var payment_note := "paid only if this converts to a success" if str(option.get("payment_policy", "pay_on_choice")) == "pay_on_converted_success" else "paid when chosen"
			labels[source_id] = "%s — roll d%d on this save (%d use%s; %s)" % [str(option.get("label", source_id)), int(option.get("die_size", 0)), int(option.get("cost", 0)), "" if int(option.get("cost", 0)) == 1 else "s", payment_note]
		else:
			var payment_note := "paid only if this converts to a success" if str(option.get("payment_policy", "pay_on_choice")) == "pay_on_converted_success" else "paid when chosen"
			labels[source_id] = "%s — +%d %s (%d use%s; %s)" % [str(option.get("label", source_id)), int(option.get("amount", 0)), ability.to_upper(), int(option.get("cost", 0)), "" if int(option.get("cost", 0)) == 1 else "s", payment_note]
	if choices.size() <= 1:
		return ""
	var prompt := "Successful %s save: %d vs DC %d." % [ability.to_upper(), total, dc] if provisional_saved else "Failed %s save: %d vs DC %d." % [ability.to_upper(), total, dc]
	return await _request_popup_choice("%s Choose one owned option or decline." % prompt, choices, labels)


func request_weapon_attack_numeric_bonus(owner_label: String, total: int, target_ac: int, options: Array[Dictionary], attack_label: String = "weapon attack", provisional_hit: bool = false) -> String:
	if options.is_empty() or GameManager.test_mode:
		return ""
	var choices: Array[String] = [""]
	var labels := {"": "Decline"}
	for option in options:
		var source_id := str(option.get("source_instance_id", ""))
		if source_id.is_empty():
			continue
		choices.append(source_id)
		if str(option.get("resolution", "")) == "test_reroll":
			var scope := "reroll the kept natural d20" if str(option.get("reroll_mode", "")) == "natural_only" else "reroll the whole test"
			var dice_policy := "keep captured bonus dice" if str(option.get("bonus_dice_policy", "")) == "keep" else "reroll captured bonus dice"
			var keep_policy := "choose old or new" if str(option.get("selection_policy", "")) == "choose_old_or_new" else "new result stands"
			var bonus_note := " +%d captured level bonus" % int(option.get("level_bonus", 0)) if int(option.get("level_bonus", 0)) != 0 else ""
			labels[source_id] = "%s — %s; %s; %s mode%s; %s (%d use%s)" % [str(option.get("label", source_id)), scope, dice_policy, str(option.get("new_roll_mode", "captured")), bonus_note, keep_policy, int(option.get("cost", 0)), "" if int(option.get("cost", 0)) == 1 else "s"]
		elif str(option.get("resolution", "")) in ["attack_total_adjustment", "defending_ac_adjustment"]:
			var payment_note := "paid only if the final attack hits" if str(option.get("payment_policy", "pay_on_choice")) == "pay_on_converted_success" else "paid when chosen"
			var adjustment_text := "lower this attack total by %d" % int(option.get("amount", 0)) if str(option.get("resolution", "")) == "attack_total_adjustment" else "raise defending AC by %d for this attack" % int(option.get("amount", 0))
			labels[source_id] = "%s — %s (%d use%s; %s)" % [str(option.get("label", source_id)), adjustment_text, int(option.get("cost", 0)), "" if int(option.get("cost", 0)) == 1 else "s", payment_note]
		elif str(option.get("resolution", "numeric_bonus")) == "outcome_override":
			var outcome_label := "force a hit" if str(option.get("outcome", "")) == "hit" else "force a miss"
			labels[source_id] = "%s — %s (%d use%s; paid when chosen)" % [str(option.get("label", source_id)), outcome_label, int(option.get("cost", 0)), "" if int(option.get("cost", 0)) == 1 else "s"]
		else:
			var payment_note := "paid only if the final attack hits" if str(option.get("payment_policy", "pay_on_choice")) == "pay_on_converted_success" else "paid when chosen"
			var bonus_label := "roll d%d on this attack" % int(option.get("die_size", 0)) if str(option.get("bonus_kind", "numeric")) == "die" else "+%d to this attack" % int(option.get("amount", 0))
			labels[source_id] = "%s — %s (%d use%s; %s)" % [str(option.get("label", source_id)), bonus_label, int(option.get("cost", 0)), "" if int(option.get("cost", 0)) == 1 else "s", payment_note]
	if choices.size() <= 1:
		return ""
	var outcome_word := "hit" if provisional_hit else "miss"
	return await _request_popup_choice("%s provisionally %s: %d vs AC %d. Choose one owned option or decline." % [attack_label.capitalize(), outcome_word, total, target_ac], choices, labels)


func request_reroll_keep_choice(owner_label: String, domain: String, original_total: int, new_total: int) -> String:
	var menu := PopupMenu.new()
	_active_reroll_keep_menu = menu
	menu.title = "%s %s reroll: choose the kept result" % [owner_label, domain.replace("_", " ")]
	menu.add_item("Keep original (%d)" % original_total, 0)
	menu.add_item("Keep new (%d)" % new_total, 1)
	add_child(menu)
	var decision := {"selected": -1, "done": false}
	menu.id_pressed.connect(func(id: int): decision["selected"] = id; decision["done"] = true)
	menu.popup_hide.connect(func(): decision["done"] = true)
	ModalSurface.show_title(menu)
	menu.popup_centered(Vector2i(420, 140))
	var timeout_at := Time.get_ticks_msec() + 30000
	while not decision["done"] and Time.get_ticks_msec() < timeout_at and is_inside_tree():
		await get_tree().process_frame
	if is_instance_valid(menu): menu.queue_free()
	if _active_reroll_keep_menu == menu: _active_reroll_keep_menu = null
	return "new" if int(decision["selected"]) == 1 else "old"


func request_chain_lightning_target_choice(candidates: Array[Dictionary], seeded_target_id: String = "") -> String:
	if candidates.is_empty():
		return ""
	var ids: Array[String] = []
	var labels: Dictionary = {}
	for candidate in candidates:
		var candidate_id := str(candidate.get("id", ""))
		if candidate_id.is_empty():
			continue
		ids.append(candidate_id)
		labels[candidate_id] = "%s — %s" % [str(candidate.get("kind", "target")).capitalize(), str(candidate.get("label", "Target"))]
	if ids.is_empty():
		return ""
	if not seeded_target_id.is_empty():
		return seeded_target_id if seeded_target_id in ids else ""
	if ids.size() == 1 or GameManager.test_mode:
		return ids[0]
	return await _request_popup_choice("Chain Lightning: choose a creature or object", ids, labels)


## Generic leap-target prompt for spells whose effect moves to a new creature mid-cast.
## Pick one of several {id, label} options; the first in test mode or when there's only one.
func request_named_choice(title: String, candidates: Array[Dictionary]) -> String:
	var ids: Array[String] = []
	var labels: Dictionary = {}
	for candidate in candidates:
		var candidate_id := str(candidate.get("id", ""))
		if candidate_id.is_empty(): continue
		ids.append(candidate_id)
		labels[candidate_id] = str(candidate.get("label", candidate_id))
	if ids.is_empty(): return ""
	if ids.size() == 1 or GameManager.test_mode: return ids[0]
	return await _request_popup_choice(title, ids, labels)


func request_spell_leap_target_choice(spell_name: String, candidates: Array[Dictionary], seeded_target_id: String = "") -> String:
	var ids: Array[String] = []
	var labels: Dictionary = {}
	for candidate in candidates:
		var candidate_id := str(candidate.get("id", ""))
		if candidate_id.is_empty(): continue
		ids.append(candidate_id)
		labels[candidate_id] = str(candidate.get("label", "Creature"))
	if ids.is_empty(): return ""
	if not seeded_target_id.is_empty():
		return seeded_target_id if seeded_target_id in ids else ""
	if ids.size() == 1 or GameManager.test_mode:
		return ids[0]
	return await _request_popup_choice("%s leaps: choose a creature" % spell_name, ids, labels)


func request_enhance_ability_choice(target_name: String, seeded_choice: String = "") -> String:
	var options: Array[String] = ["STR", "DEX", "INT", "WIS", "CHA"]
	if GameManager.test_mode:
		return seeded_choice.to_upper() if seeded_choice.to_upper() in options else "STR"
	var labels := {"STR": "Strength checks", "DEX": "Dexterity checks", "INT": "Intelligence checks", "WIS": "Wisdom checks", "CHA": "Charisma checks"}
	return await _request_popup_choice("Enhance Ability: choose an ability for %s" % target_name, options, labels)


func request_command_choice() -> String:
	var options: Array[String] = ["approach", "drop", "flee", "grovel", "halt"]
	if GameManager.test_mode:
		return "halt"
	return await _request_popup_choice("Choose the Command", options, {"approach": "Approach", "drop": "Drop", "flee": "Flee", "grovel": "Grovel", "halt": "Halt"})


func request_guidance_skill_choice() -> String:
	var skills: Array[String] = ["Acrobatics", "Animal Handling", "Arcana", "Athletics", "Deception", "History", "Insight", "Intimidation", "Investigation", "Medicine", "Nature", "Perception", "Performance", "Persuasion", "Religion", "Sleight of Hand", "Stealth", "Survival"]
	if GameManager.test_mode:
		return "Acrobatics"
	var labels: Dictionary = {}
	for skill in skills:
		labels[skill] = skill
	return await _request_popup_choice("Choose the skill for Guidance", skills, labels)


func request_animal_messenger_order(visited_locations: Array[Dictionary]) -> Dictionary:
	if visited_locations.is_empty():
		return {}
	if GameManager.test_mode:
		return {
			"destination_id": str(visited_locations[0].get("id", "")),
			"recipient": "the town guard",
			"message": "The party is on its way.",
		}
	var dialog := ConfirmationDialog.new()
	dialog.title = "Animal Messenger"
	dialog.ok_button_text = "Send"
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 8)
	var destination_label := Label.new()
	destination_label.text = "Previously visited destination"
	content.add_child(destination_label)
	var destination_picker := OptionButton.new()
	for location in visited_locations:
		destination_picker.add_item(str(location.get("name", location.get("id", "Location"))))
		destination_picker.set_item_metadata(destination_picker.item_count - 1, str(location.get("id", "")))
	content.add_child(destination_picker)
	var recipient_input := LineEdit.new()
	recipient_input.placeholder_text = "Recipient description (for example, the town guard)"
	recipient_input.max_length = 120
	content.add_child(recipient_input)
	var message_label := Label.new()
	message_label.text = "Message (up to 25 words)"
	content.add_child(message_label)
	var message_input := TextEdit.new()
	message_input.custom_minimum_size = Vector2(420, 100)
	message_input.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	content.add_child(message_input)
	dialog.add_child(content)
	add_child(dialog)
	var decision := {"done": false, "order": {}}
	dialog.confirmed.connect(func():
		var selected := destination_picker.get_selected()
		decision["order"] = {
			"destination_id": str(destination_picker.get_item_metadata(selected)) if selected >= 0 else "",
			"recipient": recipient_input.text,
			"message": message_input.text,
		}
		decision["done"] = true
	)
	dialog.canceled.connect(func(): decision["done"] = true)
	dialog.close_requested.connect(func(): decision["done"] = true)
	dialog.popup_centered(Vector2i(500, 400))
	var timeout := get_tree().create_timer(300.0)
	while not decision["done"] and timeout.time_left > 0.0:
		await get_tree().process_frame
	dialog.queue_free()
	return decision["order"]


func request_dancing_lights_form() -> Dictionary:
	if GameManager.test_mode:
		return {"success": true, "humanoid_form": false, "light_count": 4}
	var dialog := ConfirmationDialog.new()
	dialog.title = "Dancing Lights"
	dialog.dialog_text = "Choose how the spell appears. Each light sheds Dim Light in a 10-foot radius."
	dialog.ok_button_text = "Create Lights"
	dialog.cancel_button_text = "Cancel"
	var content := VBoxContainer.new()
	var count_label := Label.new()
	count_label.text = "Number of torch-size lights (up to four)"
	content.add_child(count_label)
	var count_picker := OptionButton.new()
	for count in range(1, 5):
		count_picker.add_item("%d light%s" % [count, "s" if count != 1 else ""])
		count_picker.set_item_metadata(count_picker.item_count - 1, count)
	count_picker.select(3)
	content.add_child(count_picker)
	var humanoid_button := Button.new()
	humanoid_button.text = "One Humanoid Form"
	content.add_child(humanoid_button)
	dialog.add_child(content)
	add_child(dialog)
	ModalSurface.watch_window(dialog)
	var decision := {"done": false, "humanoid_form": false, "light_count": 4, "success": false}
	dialog.confirmed.connect(func():
		decision["success"] = true
		decision["light_count"] = int(count_picker.get_item_metadata(count_picker.selected))
		decision["done"] = true
	)
	dialog.canceled.connect(func(): decision["done"] = true)
	dialog.close_requested.connect(func(): decision["done"] = true)
	humanoid_button.pressed.connect(func():
		decision["success"] = true
		decision["humanoid_form"] = true
		decision["light_count"] = 1
		decision["done"] = true
		dialog.hide()
	)
	dialog.popup_centered(Vector2i(460, 220))
	var timeout := get_tree().create_timer(30.0)
	while not decision["done"] and timeout.time_left > 0.0:
		await get_tree().process_frame
	dialog.hide()
	dialog.queue_free()
	return decision


func request_minor_illusion(spell: Dictionary) -> Dictionary:
	if GameManager.test_mode:
		return {"success": true, "form": str(spell.illusion.forms[0]), "description": "A test whisper"}
	var dialog := ConfirmationDialog.new()
	dialog.title = str(spell.get("name", "Illusion"))
	dialog.dialog_text = str(spell.illusion.prompt)
	dialog.ok_button_text = "Create Illusion"
	dialog.cancel_button_text = "Cancel"
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 8)
	var form_picker := OptionButton.new()
	var form_labels := {"sound": "Sound", "image": "Object image", "image_and_sound": "Image with sound"}
	for form_id in spell.illusion.forms:
		form_picker.add_item(str(form_labels[form_id]))
		form_picker.set_item_metadata(form_picker.item_count - 1, form_id)
	content.add_child(form_picker)
	var description_input := TextEdit.new()
	description_input.placeholder_text = "Describe the sound or object image"
	description_input.custom_minimum_size = Vector2(420, 100)
	description_input.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	content.add_child(description_input)
	dialog.add_child(content)
	add_child(dialog)
	ModalSurface.watch_window(dialog)
	var decision := {"done": false, "choice": {}}
	dialog.confirmed.connect(func():
		var selected := form_picker.get_selected()
		var form := str(form_picker.get_item_metadata(selected)) if selected >= 0 else ""
		var description := str(description_input.text).strip_edges()
		if form.is_empty() or description.is_empty():
			return
		decision["choice"] = {"success": true, "form": form, "description": description}
		decision["done"] = true
	)
	dialog.canceled.connect(func(): decision["done"] = true)
	dialog.close_requested.connect(func(): decision["done"] = true)
	dialog.popup_centered(Vector2i(500, 320))
	while not decision["done"]:
		await get_tree().process_frame
	dialog.queue_free()
	return decision["choice"]


func request_prestidigitation_effect() -> Dictionary:
	if GameManager.test_mode:
		return {"success": true, "effect_type": "magic_mark", "description": "A test rune"}
	var dialog := ConfirmationDialog.new()
	dialog.title = "Prestidigitation"
	dialog.dialog_text = "Choose an effect the combat grid can represent. Three non-instantaneous effects can be active at once."
	dialog.ok_button_text = "Cast"
	dialog.cancel_button_text = "Cancel"
	var content := VBoxContainer.new()
	var effect_picker := OptionButton.new()
	for choice in [
		{"label": "Harmless sensory flourish", "id": "sensory_effect"},
		{"label": "Magic mark on this space (1 hour)", "id": "magic_mark"},
		{"label": "Create a hand-sized trinket image", "id": "minor_creation"},
	]:
		effect_picker.add_item(str(choice["label"]))
		effect_picker.set_item_metadata(effect_picker.item_count - 1, str(choice["id"]))
	content.add_child(effect_picker)
	var description_input := TextEdit.new()
	description_input.placeholder_text = "Describe the effect"
	description_input.custom_minimum_size = Vector2(420, 100)
	description_input.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	content.add_child(description_input)
	dialog.add_child(content)
	add_child(dialog)
	ModalSurface.watch_window(dialog)
	var decision := {"done": false, "choice": {}}
	dialog.confirmed.connect(func():
		var selected := effect_picker.get_selected()
		var effect_type := str(effect_picker.get_item_metadata(selected)) if selected >= 0 else ""
		var description := str(description_input.text).strip_edges()
		if effect_type.is_empty() or description.is_empty():
			return
		decision["choice"] = {"success": true, "effect_type": effect_type, "description": description}
		decision["done"] = true
	)
	dialog.canceled.connect(func(): decision["done"] = true)
	dialog.close_requested.connect(func(): decision["done"] = true)
	dialog.popup_centered(Vector2i(500, 320))
	while not decision["done"]:
		await get_tree().process_frame
	dialog.queue_free()
	return decision["choice"]


func request_produce_flame_choice(has_flame: bool) -> String:
	if GameManager.test_mode:
		return "hurl" if has_flame else "create"
	if not has_flame:
		return "create"
	var dialog := Window.new()
	dialog.title = "Produce Flame"
	dialog.size = Vector2i(520, 150)
	var content := VBoxContainer.new()
	var prompt := Label.new()
	prompt.text = "Choose an action for the flame in your hand."
	content.add_child(prompt)
	var buttons := HBoxContainer.new()
	content.add_child(buttons)
	var choice := {"done": false, "value": ""}
	for option in [
		{"label": "Hurl Fire · Magic action", "id": "hurl"},
		{"label": "Create / replace · Bonus Action", "id": "create"},
		{"label": "Cancel", "id": ""},
	]:
		var button := Button.new()
		button.text = str(option["label"])
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.pressed.connect(_complete_produce_flame_choice.bind(choice, str(option["id"])))
		buttons.add_child(button)
	dialog.add_child(content)
	add_child(dialog)
	ModalSurface.watch_window(dialog)
	dialog.close_requested.connect(func(): choice["done"] = true)
	dialog.popup_centered(Vector2i(520, 150))
	while not choice["done"]:
		await get_tree().process_frame
	dialog.queue_free()
	return str(choice["value"])


func _complete_produce_flame_choice(choice: Dictionary, mode: String) -> void:
	choice["value"] = mode
	choice["done"] = true


func request_resistance_damage_type() -> String:
	var types: Array[String] = ["acid", "bludgeoning", "cold", "fire", "lightning", "necrotic", "piercing", "poison", "radiant", "slashing", "thunder"]
	if GameManager.test_mode:
		return "fire"
	var labels: Dictionary = {}
	for damage_type in types:
		labels[damage_type] = damage_type.capitalize()
	return await _request_popup_choice("Choose Resistance's damage type", types, labels)


func request_monk_bonus_action(feature_id: String) -> String:
	var defense := feature_id == "monk_patient_defense"
	if GameManager.test_mode:
		return "disengage" if defense else "dash"
	var menu := PopupMenu.new()
	menu.add_item("Disengage (free)" if defense else "Dash (free)", 1)
	menu.add_item("Disengage + Dodge (1 Focus)" if defense else "Dash + Disengage (1 Focus)", 2)
	menu.set_item_disabled(1, active_character == null or active_character.get_focus_points() < 1)
	add_child(menu)
	ModalSurface.show_title(menu)
	menu.popup_centered(Vector2i(320, 120))
	var decision := {"selected": "", "done": false}
	menu.id_pressed.connect(func(id: int):
		decision["selected"] = ("disengage" if defense else "dash") if id == 1 else ("disengage_dodge" if defense else "dash_disengage")
		decision["done"] = true
	)
	menu.popup_hide.connect(func(): decision["done"] = true)
	var timeout := get_tree().create_timer(8.0)
	while not decision["done"] and timeout.time_left > 0.0:
		await get_tree().process_frame
	menu.queue_free()
	return str(decision["selected"])


## Choose Divine Spark's healing or damage option and, for damage, its type.
func request_divine_spark_choice() -> Dictionary:
	if GameManager.test_mode:
		return {"mode": "heal", "damage_type": "radiant"}
	var mode := await _request_popup_choice("Choose Divine Spark's effect", ["heal", "harm"], {"heal": "Restore Hit Points", "harm": "Deal damage (saving throw)"})
	if mode.is_empty():
		return {}
	if mode == "heal":
		return {"mode": mode, "damage_type": "radiant"}
	var damage_type := await _request_popup_choice("Choose Divine Spark's damage", ["radiant", "necrotic"], {"radiant": "Radiant", "necrotic": "Necrotic"})
	return {} if damage_type.is_empty() else {"mode": mode, "damage_type": damage_type}


func request_conjure_celestial_light(target_name: String) -> String:
	if GameManager.test_mode:
		return "searing"
	return await _request_popup_choice("Choose a Conjure Celestial light for %s" % target_name, ["healing", "searing"], {"healing": "Healing Light", "searing": "Searing Light"})


func request_conjure_elemental_element() -> String:
	if GameManager.test_mode:
		return "air"
	return await _request_popup_choice("Choose the Conjure Elemental spirit's form", ["air", "earth", "fire", "water"], {"air": "Air (Lightning)", "earth": "Earth (Thunder)", "fire": "Fire (Fire)", "water": "Water (Cold)"})


func request_conjure_fey_attack_target(targets: Array) -> String:
	var options: Array[String] = []
	var labels: Dictionary = {}
	for target in targets:
		var target_id := str(target.get("id", ""))
		if target_id.is_empty():
			continue
		options.append(target_id)
		labels[target_id] = str(target.get("name", "The creature"))
	if options.is_empty():
		return ""
	if GameManager.test_mode:
		return options[0]
	return await _request_popup_choice("Choose a creature for Conjure Fey's melee spell attack", options, labels)


func request_identify_mode(seeded_mode: String = "") -> String:
	if GameManager.test_mode:
		return seeded_mode if seeded_mode in ["item", "creature"] else "item"
	return await _request_popup_choice("Identify an object or a creature?", ["item", "creature"], {"item": "An item you carry", "creature": "A creature you touch"})


func request_identify_item_choice(items: Array[Dictionary], seeded_item_id: String = "") -> String:
	var options: Array[String] = []
	var labels: Dictionary = {}
	for item in items:
		var item_id := str(item.get("id", ""))
		if item_id.is_empty():
			continue
		options.append(item_id)
		var state: Dictionary = item.get("copy_state", {})
		labels[item_id] = "%s%s" % [str(item.get("name", item_id)), " (%d charges)" % int(state["charges"]) if state.has("charges") else ""]
	if options.is_empty():
		return ""
	if GameManager.test_mode:
		return seeded_item_id if seeded_item_id in options else options[0]
	return await _request_popup_choice("Choose the item you touch throughout Identify's casting", options, labels)


func request_divine_intervention_spell(character: Character) -> Dictionary:
	var options := ClericRules.divine_intervention_spell_options(character)
	return await _request_spell_catalog_choice(options, "Choose a Cleric spell for Divine Intervention")


func request_wish_duplication_spell() -> Dictionary:
	var options := ClericRules.wish_duplication_spell_options()
	return await _request_spell_catalog_choice(options, "Choose a catalog spell (level 8 or lower) to duplicate with Wish")


func _request_spell_catalog_choice(options: Array[Dictionary], prompt: String) -> Dictionary:
	if options.is_empty():
		return {}
	if GameManager.test_mode:
		return options[0]
	var menu := PopupMenu.new()
	menu.title = prompt
	for index in options.size():
		var spell: Dictionary = options[index]
		menu.add_item("%s (Level %d)" % [str(spell.get("name", spell.get("id", "Spell"))), int(spell.get("level", 0))], index)
	add_child(menu)
	var decision := {"selected": -1, "done": false}
	menu.id_pressed.connect(func(id: int):
		decision["selected"] = id
		decision["done"] = true
	)
	menu.popup_hide.connect(func(): decision["done"] = true)
	ModalSurface.show_title(menu)
	menu.popup_centered(Vector2i(460, 520))
	var timeout := get_tree().create_timer(30.0)
	while not decision["done"] and timeout.time_left > 0.0:
		await get_tree().process_frame
	menu.queue_free()
	var selected := int(decision["selected"])
	return options[selected] if selected >= 0 and selected < options.size() else {}


## Select one of the three Cunning Action bonus-action options.
## Test mode chooses Dash so headless action routing remains bounded.
func request_cunning_action() -> String:
	return await request_movement_bonus_action(true)


## Select a bonus-action movement option. Cunning Action also exposes Hide;
## Step of the Wind is limited to Dash and Disengage.
func request_movement_bonus_action(include_hide: bool) -> String:
	if GameManager.test_mode:
		return "dash"
	var menu := PopupMenu.new()
	menu.add_item("Dash", 1)
	menu.add_item("Disengage", 2)
	if include_hide:
		menu.add_item("Hide", 3)
	add_child(menu)
	ModalSurface.show_title(menu)
	menu.popup_centered(Vector2i(260, 150))
	var decision := {"done": false, "selected": ""}
	menu.id_pressed.connect(func(id: int):
		decision["selected"] = {1: "dash", 2: "disengage", 3: "hide"}.get(id, "") if include_hide else {1: "dash", 2: "disengage"}.get(id, "")
		decision["done"] = true
	)
	menu.popup_hide.connect(func(): decision["done"] = true)
	var timeout := get_tree().create_timer(8.0)
	while not decision["done"] and timeout.time_left > 0.0:
		await get_tree().process_frame
	menu.queue_free()
	return str(decision["selected"])


func request_turn_undead_targets(candidates: Array[Dictionary]) -> Array[String]:
	var selected: Array[String] = []
	if GameManager.test_mode:
		for candidate in candidates:
			selected.append(str(candidate["id"]))
		return selected
	var labels: Dictionary = {"__done": "Turn selected creatures", "__cancel": "Cancel"}
	for candidate in candidates:
		labels[str(candidate["id"])] = str(candidate.get("name", "Undead"))
	while true:
		var options: Array[String] = []
		for candidate in candidates:
			var id := str(candidate["id"])
			if id not in selected:
				options.append(id)
		options.append_array(["__done", "__cancel"])
		var choice := await _request_popup_choice("Turn Undead: choose creatures within 30 feet", options, labels)
		if choice.is_empty() or choice == "__cancel":
			return []
		if choice == "__done":
			return selected
		selected.append(choice)
	return selected


func request_cleric_vitality_target(candidates: Array[Dictionary]) -> String:
	if candidates.is_empty():
		return ""
	if GameManager.test_mode:
		return str(candidates[0]["id"])
	var options: Array[String] = []
	var labels: Dictionary = {"__skip": "Skip temporary Hit Points"}
	for candidate in candidates:
		var id := str(candidate["id"])
		options.append(id)
		labels[id] = str(candidate["name"])
	options.append("__skip")
	return await _request_popup_choice("Potent Spellcasting: grant vitality within 60 feet", options, labels)


## Offer pre-roll d20 token replacement (e.g. Diviner Portent) before the roll is made.
## In test_mode without a seeded choice, returns {} so automated headless runs do not spend Portent dice.
func request_roll_token_replacement(roller_name: String, test_label: String, options: Array[Dictionary], seeded_token_id: String = "") -> Dictionary:
	if options.is_empty():
		return {}
	if not seeded_token_id.is_empty():
		for opt in options:
			if str(opt.get("token_id", "")) == seeded_token_id:
				return {
					"use_token": true,
					"owner": opt.get("owner"),
					"owner_id": str(opt.get("owner_id", "")),
					"pool_id": str(opt.get("pool_id", "")),
					"token_id": str(opt.get("token_id", "")),
					"value": int(opt.get("value", 0)),
				}
		return {}
	if GameManager.test_mode:
		return {}
	var owner_label := str(options[0].get("owner_name", "Player"))
	var source_label := str(options[0].get("source_name", "Portent"))
	var dialog := ConfirmationDialog.new()
	dialog.title = "%s — %s Replacement" % [owner_label, source_label]
	dialog.dialog_text = "Pass to %s.\n\n%s is about to make a %s.\nReplace the d20 roll before rolling?" % [owner_label, roller_name, test_label]
	dialog.ok_button_text = "Replace Roll"
	dialog.cancel_button_text = "Roll Normally"
	var content := VBoxContainer.new()
	var picker_label := Label.new()
	picker_label.text = "Select a stored roll token:"
	content.add_child(picker_label)
	var picker := OptionButton.new()
	picker.name = "RollTokenOptionPicker"
	for idx in options.size():
		var opt: Dictionary = options[idx]
		picker.add_item(str(opt.get("label", "Token #%d (%d)" % [idx + 1, int(opt.get("value", 1))])), idx)
		picker.set_item_metadata(idx, opt.duplicate(true))
	picker.select(0)
	content.add_child(picker)
	dialog.add_child(content)
	add_child(dialog)
	ModalSurface.watch_window(dialog)
	var decision := {"done": false, "accepted": false, "selected_index": 0}
	dialog.confirmed.connect(func():
		decision["accepted"] = true
		decision["selected_index"] = picker.selected
		decision["done"] = true
	)
	dialog.canceled.connect(func(): decision["done"] = true)
	dialog.close_requested.connect(func(): decision["done"] = true)
	dialog.popup_centered(Vector2i(460, 210))
	var timeout := get_tree().create_timer(15.0)
	while not decision["done"] and timeout.time_left > 0.0:
		if not is_inside_tree(): break # the scene closed while the prompt was open
		await get_tree().process_frame
	var selected_idx := int(decision["selected_index"])
	# Release the exclusive modal before an ordered cast opens its next choice.
	dialog.hide()
	dialog.queue_free()
	if not bool(decision["accepted"]) or selected_idx < 0 or selected_idx >= options.size():
		return {}
	var chosen: Dictionary = options[selected_idx]
	return {
		"use_token": true,
		"owner": chosen.get("owner"),
		"owner_id": str(chosen.get("owner_id", "")),
		"pool_id": str(chosen.get("pool_id", "")),
		"token_id": str(chosen.get("token_id", "")),
		"value": int(chosen.get("value", 0)),
	}


func request_protection_choice(request: Dictionary) -> String:
	var choices: Array[String] = [""]
	var labels := {"":"Keep current protection"}
	for grant in request.get("offers",[]):
		choices.append(grant.grant_instance_id)
		labels[grant.grant_instance_id]="%s / %s (until %d)" % [str(grant.source_definition_id),str(grant.source_instance_id),int(grant.expires_at_seconds)]
	return await _request_popup_choice("Choose protection: "+str(request.get("group","")),choices,labels)


func request_pool_recovery(request: Dictionary) -> String:
	if GameManager.test_mode: return ""
	var choices: Array[String] = [""]
	var labels := {"":"Decline recovery"}
	for offer in request.get("offers", []):
		var id := str(offer.selection_id)
		choices.append(id)
		var amount := "fill to %d" % int(offer.capacity)
		if offer.mode == "restore_fixed": amount = "regain %d" % int(offer.amount)
		elif offer.mode == "restore_to_floor": amount = "recover up to %d" % mini(int(offer.capacity), int(offer.amount))
		labels[id] = "%s: %s (%d/%d)%s" % [str(offer.label), amount, int(offer.current), int(offer.capacity), " and regain HP" if offer.get("healing", false) else ""]
	return await _request_popup_choice("Pool recovery: choose one or decline", choices, labels)

func _substitution_available(definition: Dictionary) -> bool:
	var host := get_parent()
	var count := CombatChildActions.units(definition)
	return count > 0 and host.has_method("_remaining_strike_units") and int(host._remaining_strike_units()) >= count

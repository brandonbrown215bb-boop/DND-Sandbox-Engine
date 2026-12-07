class_name VttShell
extends Control

## One desktop composition; scene HUDs still own action availability and intent.
## Steps 2-3 of docs/planning/ui-direction.md: the board fills the screen and
## the UI lies on it as pieces: the initiative wire (or the quest note) top
## centre, Menu top right, party medallions down the left edge (on the wire in
## combat), the character card (with the scene's dock) bottom left, the result
## ribbon and dice bottom right, and the journal (the old Chronicle) behind J.
## The old top bar stays as a hidden node for code that still writes its labels.
signal board_rect_changed(rect: Rect2)
static var activity_open := false
static var selected_slot := ""
var active_character: Character
var help_text := "":
	set(value):
		help_text = value
		if _action_guidance != null:
			_action_guidance.text = value
			_action_guidance.visible = not value.is_empty()
var _action_guidance: Label
var board: Control
var party_list: VBoxContainer
var activity_panel: Control
var activity_tab: Button
var inspector: PopupPanel
var card: CharacterCard
var ribbon: ResultRibbon
var wire: InitiativeWire
## A scene may lay a pack strip above the card (the room view does, step 4).
var pack: Control
## When set, clicking a medallion picks who acts instead of looking only.
var pick_actor: Callable
var menu_button: Button
var _context: Control
var _objective_label: Label
var _place_label: Label
var _camera: Camera2D
var _last_rect := Rect2()
var _menu: PopupPanel
var _turn_status: Label
var _dice_tray: DiceTray3D
var _combat_scene: Node
## Out of combat the scene names where the party is (the quest note's
## heading) and supplies party travel facts for the card ("Travel 5 h left
## today"). Both are pulled a few times a second, not every frame.
var place_source: Callable
var travel_source: Callable
var _travel_refresh := 0.0
var _travel_for: Character
var _inspected: Character
var _last_active: Character

const PIECE_GAP := 8.0

func _ready() -> void:
	UiThemeProfile.current().apply(self)
	UiThemeProfile.current().style(self)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_context = get_node("ContextBar") as Control
	activity_panel = get_node("ActivityRail") as Control
	var dock := get_node("ActionDock") as Control
	var legacy_party := get_node_or_null("PartyRail") as Control
	if legacy_party == null:
		legacy_party = get_node("Sidebar") as Control
	legacy_party.hide()
	var layout := VBoxContainer.new()
	layout.name = "Layout"
	layout.add_theme_constant_override("separation", 0)
	layout.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(layout)
	layout.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_context.reparent(layout)
	_reset_region(_context, Vector2(0, 48))
	_context.theme_type_variation = "ShellPanel"
	board = Control.new()
	board.name = "BoardSlot"
	board.mouse_filter = Control.MOUSE_FILTER_IGNORE
	board.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_child(board)

	# The initiative wire / quest note, top centre.
	wire = InitiativeWire.new()
	wire.name = "InitiativeWire"
	add_child(wire)
	wire.inspected.connect(_on_medallion_clicked)
	wire.sheet_requested.connect(func(who: Character): CharacterSheet.show_sheet(who))

	# Party medallions down the left edge.
	party_list = VBoxContainer.new()
	party_list.name = "PartyMedallions"
	party_list.add_theme_constant_override("separation", int(UiThemeProfile.current().spacing.get("small", 6)))
	party_list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(party_list)

	# The hint floats under the top bar instead of taking a row.
	_action_guidance = get_node_or_null("HintLabel") as Label
	if _action_guidance != null:
		_action_guidance.reparent(self)
		_action_guidance.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_action_guidance.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_action_guidance.add_theme_font_size_override("font_size", 14)
		_action_guidance.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
		_action_guidance.add_theme_constant_override("outline_size", 5)
		_action_guidance.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_action_guidance.text = help_text
		_action_guidance.visible = not help_text.is_empty()

	# The character card carries the scene's dock (coins in combat).
	card = CharacterCard.new()
	card.name = "CharacterCard"
	add_child(card)
	card.back_requested.connect(func(): inspect(null))
	dock.reparent(card.dock_slot)
	_reset_region(dock, Vector2.ZERO)
	dock.mouse_filter = Control.MOUSE_FILTER_PASS

	# The result ribbon and the journal tab, bottom right.
	ribbon = ResultRibbon.new()
	ribbon.name = "ResultRibbon"
	add_child(ribbon)
	ribbon.journal_requested.connect(func(): set_activity_open(not activity_open))
	activity_tab = ribbon.journal_button

	# The journal: the old Chronicle, opened over the right side on J.
	activity_panel.reparent(self)
	activity_panel.theme_type_variation = "ShellPanel"
	var activity_title := activity_panel.find_child("ActivityTitle", true, false) as Label
	if activity_title == null:
		activity_title = activity_panel.find_child("RailTitle", true, false) as Label
	if activity_title != null:
		activity_title.text = "Journal"
		activity_title.theme_type_variation = "HeadingLabel"
		var close := Button.new()
		close.text = "›"
		close.tooltip_text = "Close the journal (J)"
		close.pressed.connect(func(): set_activity_open(false))
		close.custom_minimum_size = Vector2(40, 40)
		activity_title.get_parent().add_child(close)
	var dice := activity_panel.find_child("DiceRollDisplay", true, false) as Control
	if dice != null:
		dice.hide()
		# Retain the node for legacy hide calls, outside the visible journal.
		dice.reparent(self)
		if dice is DiceRollDisplay: dice.presentation_enabled = false
	_dice_tray = DiceTray3D.new()
	_dice_tray.name = "DiceTray3D"
	add_child(_dice_tray)
	if not Dice.dice_rolled.is_connected(_on_dice_rolled):
		Dice.dice_rolled.connect(_on_dice_rolled)
	_build_menu(_context, legacy_party)
	_configure_dock(dock, _context)
	_objective_label = _context.find_child("ObjectiveLabel", true, false) as Label
	var left_box := _context.find_child("LeftBox", true, false)
	if left_box != null and left_box.get_child_count() > 0:
		_place_label = left_box.get_child(0) as Label
	# The wire and the quest note replace the top bar.
	_context.hide()
	for surface in [activity_panel]:
		var frame := GrimoireFrame.new()
		surface.add_child(frame)
	var scene := get_parent().get_parent()
	_combat_scene = scene if scene.get("turn_budget") != null else null
	_camera = scene.get_node_or_null("Camera2D") as Camera2D
	board.resized.connect(_geometry_changed)
	resized.connect(_geometry_changed)
	PartyManager.party_changed.connect(refresh_party)
	PlayerManager.active_player_changed.connect(func(_index): refresh_party())
	refresh_party()
	set_activity_open(activity_open)
	call_deferred("_geometry_changed")

func _reset_region(region: Control, minimum: Vector2) -> void:
	region.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	region.custom_minimum_size = minimum
	region.size_flags_horizontal = Control.SIZE_FILL
	region.size_flags_vertical = Control.SIZE_FILL

func _build_menu(context: Control, legacy_party: Control) -> void:
	_menu = PopupPanel.new()
	_menu.name = "GlobalMenu"
	_menu.theme = theme
	add_child(_menu)
	ModalSurface.watch_window(_menu)
	var box := VBoxContainer.new()
	_menu.add_child(box)
	var right := context.find_child("RightBox", true, false)
	for child in right.get_children():
		if child is Button:
			child.reparent(box)
			child.custom_minimum_size = Vector2(220, 44)
			child.pressed.connect(_menu.hide)
	var help := Button.new()
	help.text = "How to play"
	help.custom_minimum_size = Vector2(220, 44)
	help.pressed.connect(func():
		_menu.hide()
		_show_help()
	)
	box.add_child(help)
	var companions := legacy_party.find_child("BtnCompanions", true, false)
	if companions != null:
		companions.reparent(box)
		companions.pressed.connect(_menu.hide)
	menu_button = Button.new()
	menu_button.name = "GlobalMenuButton"
	menu_button.text = "Menu"
	menu_button.tooltip_text = "Save, sheet, settings, companions, how to play (M)"
	menu_button.custom_minimum_size = Vector2(84, 36)
	add_child(menu_button)
	CharacterCard.style_button(menu_button, "brass")
	menu_button.pressed.connect(_open_menu)
	var left := context.find_child("LeftBox", true, false)
	for child in left.get_children():
		if child is Label:
			child.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			child.custom_minimum_size.x = 0
			child.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			if str(child.name) == "Divider": child.hide()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var objective := context.find_child("ObjectiveLabel", true, false) as Label
	if objective != null:
		objective.get_parent().theme_type_variation = "ShellPanel"
		objective.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		objective.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
		objective.tooltip_text = objective.text

func _configure_dock(dock: Control, context: Control) -> void:
	# The dock now sits on the card's paper: drop its dark panels.
	for panel in [dock, dock.get_node("DockBox")]:
		if panel is PanelContainer:
			panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	var dock_box := dock.get_node("DockBox") as Control
	if dock_box is VBoxContainer:
		dock_box.add_theme_constant_override("separation", 4)
	var action_menu := dock.find_child("ActionMenu", true, false) as Control
	if action_menu != null:
		var margin := action_menu.get_node("Margin") as MarginContainer
		margin.add_theme_constant_override("margin_top", 3)
		margin.add_theme_constant_override("margin_bottom", 4)
	for margin in dock.find_children("Margin", "MarginContainer", true, false):
		for side in ["left", "right", "top", "bottom"]:
			margin.add_theme_constant_override("margin_" + side, 0)
	if context.find_child("InitiativePanel", true, false) != null:
		# The order is on the wire now; the old strip stays in the hidden top
		# bar, and this label stays hidden for code that still reads it.
		_turn_status = Label.new()
		_turn_status.hide()
		add_child(_turn_status)
	for button_name in ["BtnAttack", "BtnSpell", "BtnFeatures", "BtnDodge", "BtnRest", "BtnTown", "BtnEndTurn", "BtnCancel"]:
		var button := dock.find_child(button_name, true, false) as Button
		if button != null:
			var key: String = {"BtnAttack":"attack", "BtnSpell":"spell", "BtnFeatures":"features", "BtnDodge":"dodge", "BtnRest":"rest", "BtnTown":"town", "BtnEndTurn":"end_turn", "BtnCancel":"cancel"}[button_name]
			button.icon = UiThemeProfile.current().icons.get(key)
			button.custom_minimum_size.y = 44
			CharacterCard.style_button(button, "seal" if button_name == "BtnEndTurn" else "brass")
			if button_name == "BtnEndTurn":
				button.get_parent().move_child(button, button.get_parent().get_child_count() - 1)
	var stats := dock.find_child("ActivePlayerStats", true, false) as Label
	if stats != null:
		# The card shows this now; the label stays for code that still writes it.
		stats.hide()
	for name in ["SpellMenu", "FeatureMenu"]:
		var selection := dock.find_child(name, true, false) as Control
		if selection != null:
			selection.reparent(self)
			selection.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
			selection.position = Vector2(84, size.y - 360)
			selection.size = Vector2(500, 260)
			selection.theme_type_variation = "OverlayPanel"

func set_activity_open(open: bool) -> void:
	activity_open = open
	activity_panel.visible = open
	call_deferred("_geometry_changed")

func _geometry_changed() -> void:
	if activity_panel == null or board == null:
		return
	_place_pieces()
	var rect := framing_rect()
	if rect != _last_rect:
		_last_rect = rect
		board_rect_changed.emit(rect)
	for name in ["SpellMenu", "FeatureMenu"]:
		var selection := find_child(name, true, false) as Control
		if selection != null:
			selection.position = Vector2(rect.position.x + 12, rect.end.y - 270)
	_update_camera()

## Lays the pieces on the table: medallions left, card bottom left, ribbon and
## dice bottom right, journal over the right side.
func _place_pieces() -> void:
	var top := 0.0
	if menu_button != null:
		menu_button.size = menu_button.get_combined_minimum_size()
		menu_button.position = Vector2(size.x - menu_button.size.x - PIECE_GAP, PIECE_GAP)
	if wire != null:
		var reserve := (menu_button.size.x if menu_button != null else 0.0) + PIECE_GAP * 3
		var width := wire.wanted_width(size.x - reserve * 2)
		wire.size = Vector2(width, wire.wanted_height())
		wire.position = Vector2((size.x - width) / 2.0, PIECE_GAP)
	if card != null:
		var card_size: Vector2 = card.get_combined_minimum_size()
		card_size.x = clampf(maxf(card_size.x, size.x * 0.40), 0.0, size.x * 0.62)
		if card_size.y > size.y * 0.35:
			# A tall dock (the room view's controls) gets the width instead.
			card_size.x = maxf(card_size.x, size.x - 300.0 - PIECE_GAP * 3)
		card.size = card_size
		card.position = Vector2(PIECE_GAP, size.y - card.size.y - PIECE_GAP)
	if pack != null and is_instance_valid(pack) and pack.visible:
		var width := card.size.x if card != null else size.x * 0.5
		pack.size = Vector2(width, 0)
		pack.size = Vector2(width, pack.get_combined_minimum_size().y)
		pack.position = Vector2(PIECE_GAP, (card.position.y if card != null else size.y) - pack.size.y - PIECE_GAP)
	if party_list != null:
		# In combat the party hangs on the wire instead, never shown twice.
		party_list.visible = wire == null or wire.tracker == null
		party_list.position = Vector2(PIECE_GAP, top + PIECE_GAP)
		# Smaller medallions when the card leaves too little room above it.
		var room := _bottom_pieces_top() - party_list.position.y - PIECE_GAP
		var compact := false
		for pass_index in 2:
			for medallion in party_list.find_children("*", "PartyMedallion", true, false):
				medallion.custom_minimum_size = Vector2(46, 46) if compact else Vector2(64, 64)
			for label in party_list.find_children("Seat", "Label", true, false):
				label.visible = not compact
			party_list.size = Vector2.ZERO
			party_list.size = party_list.get_combined_minimum_size()
			if compact or party_list.size.y <= room:
				break
			compact = true
	if ribbon != null:
		var left := card.position.x + card.size.x + PIECE_GAP * 2 if card != null else PIECE_GAP
		var width := clampf(size.x - left - PIECE_GAP, 280.0, 520.0)
		ribbon.size = Vector2(width, ribbon.get_combined_minimum_size().y)
		ribbon.position = Vector2(size.x - width - PIECE_GAP, size.y - ribbon.size.y - PIECE_GAP)
		if _dice_tray != null:
			var tray_size := Vector2(clampf(width, 280.0, 420.0), clampf(size.y * 0.30, 160.0, 230.0))
			_dice_tray.size = tray_size
			_dice_tray.position = Vector2(size.x - tray_size.x - PIECE_GAP, ribbon.position.y - tray_size.y)
	if activity_panel != null:
		var width := 380.0 if size.x > 1600 else 340.0
		activity_panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
		var journal_top := menu_button.position.y + menu_button.size.y + PIECE_GAP if menu_button != null else PIECE_GAP
		activity_panel.position = Vector2(size.x - width - PIECE_GAP, journal_top)
		var bottom := ribbon.position.y - PIECE_GAP if ribbon != null else size.y - PIECE_GAP
		activity_panel.size = Vector2(width, maxf(200.0, bottom - activity_panel.position.y))
	if _action_guidance != null:
		var left := PIECE_GAP + (party_list.size.x + PIECE_GAP * 2 if party_list != null else 0.0)
		var under := maxf(_top_edge(), PIECE_GAP)
		_action_guidance.position = Vector2(left, under + 2)
		_action_guidance.size = Vector2(size.x - left * 2, 0)

## Left, top, right, bottom space taken by the pieces, so the board can frame
## itself in what's left open.
func frame_margins() -> Vector4:
	var top := _top_edge() + PIECE_GAP
	var left := party_list.position.x + party_list.size.x + PIECE_GAP if party_list != null and party_list.visible else PIECE_GAP
	var right := activity_panel.size.x + PIECE_GAP * 2 if activity_panel != null and activity_panel.visible else PIECE_GAP
	var bottom := maxf(PIECE_GAP, size.y - _bottom_pieces_top() + PIECE_GAP)
	return Vector4(left, top, right, bottom)

## The top edge of the card (and the pack strip when it is open).
func _bottom_pieces_top() -> float:
	var top := card.position.y if card != null else size.y
	if pack != null and is_instance_valid(pack) and pack.visible:
		top = minf(top, pack.position.y)
	return top

## The lowest edge of the pieces along the top (wire or note, and Menu).
func _top_edge() -> float:
	var edge := 0.0
	if wire != null and wire.size.y > 0.0:
		edge = wire.position.y + wire.size.y
	if menu_button != null:
		edge = maxf(edge, menu_button.position.y + menu_button.size.y)
	return edge

func _open_menu() -> void:
	var at := Vector2i(int(size.x - 252), int(_top_edge() + 4))
	_menu.popup(Rect2i(at, Vector2i(240, 0)))

func framing_rect() -> Rect2:
	var margins := frame_margins()
	return Rect2(Vector2(margins.x, margins.y), Vector2(maxf(size.x - margins.x - margins.z, 64.0), maxf(size.y - margins.y - margins.w, 64.0)))

func _exit_tree() -> void:
	if Dice.dice_rolled.is_connected(_on_dice_rolled):
		Dice.dice_rolled.disconnect(_on_dice_rolled)

func _on_dice_rolled(result: Dictionary) -> void:
	if _dice_tray != null:
		_dice_tray.show_roll(result)

func _process(_delta: float) -> void:
	if active_character != _last_active:
		_last_active = active_character
		_inspected = null
		_mark_medallions()
	var shown := _inspected if _inspected != null else active_character
	if card != null:
		if card.character != shown:
			card.character = shown
			if _inspected == null:
				card.notes = []
		card.viewing_other = _inspected != null and _inspected != active_character
		var moving := _combat_scene != null and shown != null and shown == active_character and _combat_scene.get("turn_budget") != null
		card.movement = Vector2(float(_combat_scene.get("remaining_speed")), float(shown.get_speed())) if moving else Vector2(-1, -1)
		_travel_refresh -= _delta
		if _combat_scene != null or shown == null:
			card.travel = []
		elif _travel_refresh <= 0.0 or card.character != _travel_for:
			_travel_refresh = 0.4
			_travel_for = shown
			var facts: Array[String] = []
			var top := PackedStringArray()
			for part in [str(travel_source.call()) if travel_source.is_valid() else "", CharacterCard.hit_dice_text(shown)]:
				if not part.is_empty():
					top.append(part)
			if not top.is_empty():
				facts.append(" · ".join(top))
			facts.append(CharacterCard.supply_line(shown))
			card.travel = facts
	if wire != null:
		var source: Variant = _combat_scene.get("tracker") if _combat_scene != null else null
		wire.tracker = source as InitiativeTracker if source is InitiativeTracker else null
		if wire.tracker == null:
			var place := str(place_source.call()) if place_source.is_valid() else ""
			wire.note_heading = place if not place.is_empty() else _place_label.text.capitalize() if _place_label != null else ""
			var objective := _objective_label.text.trim_prefix("Objective:").strip_edges() if _objective_label != null else ""
			wire.note_text = "" if objective in ["", "—"] else objective.replace("\n", "  ·  ")
	if _turn_status != null and _combat_scene != null:
		_turn_status.text = active_character.character_name if active_character != null else "Enemy turn"
	_place_pieces()
	var rect := framing_rect()
	if rect != _last_rect:
		_last_rect = rect
		board_rect_changed.emit(rect)
	_update_camera()

func _update_camera() -> void:
	if _camera != null and board != null:
		_camera.offset = (get_viewport_rect().size / 2 - (global_position + framing_rect().get_center())) / _camera.zoom

func allows_world_point(point: Vector2) -> bool:
	if not board.get_global_rect().has_point(point) or ModalSurface.blocks_world() or _menu.visible or (inspector != null and inspector.visible):
		return false
	for piece in [card, ribbon, activity_panel, party_list, menu_button, pack if is_instance_valid(pack) else null]:
		if piece != null and piece.is_visible_in_tree() and piece.get_global_rect().has_point(point):
			return false
	if wire != null and wire.is_visible_in_tree() and wire.size.y > 0.0 and wire.get_global_rect().has_point(point):
		return false
	return true

## Shows a character on the card without changing whose turn it is; null goes
## back to whoever is acting.
func inspect(character: Character) -> void:
	_inspected = null if character == null or character == _inspected else character
	if card != null:
		card.notes = []
		if _inspected != null and _combat_scene != null:
			var clues: Array[String] = InsightSearchRules.observer_information(LocalRoomCombat.room(), _inspected)
			card.notes = clues
	selected_slot = ""
	_mark_medallions()

func _on_medallion_clicked(character: Character) -> void:
	if pick_actor.is_valid():
		pick_actor.call(character)
		return
	inspect(character)

func _mark_medallions() -> void:
	if party_list == null:
		return
	for medallion in party_list.find_children("*", "PartyMedallion", true, false):
		medallion.is_current = medallion.character == active_character
		medallion.is_inspected = _inspected != null and medallion.character == _inspected
	if wire != null:
		for medallion in wire.find_children("*", "PartyMedallion", true, false):
			medallion.is_inspected = _inspected != null and medallion.character == _inspected

func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo or key.ctrl_pressed or key.alt_pressed or ModalSurface.blocks_world():
		return
	var focus := get_viewport().gui_get_focus_owner()
	if focus is LineEdit or focus is TextEdit:
		return
	match key.keycode:
		KEY_J:
			set_activity_open(not activity_open)
			get_viewport().set_input_as_handled()
		KEY_M:
			_open_menu()
			get_viewport().set_input_as_handled()
		KEY_C:
			var shown: Character = card.character if card != null else active_character
			if shown != null:
				CharacterSheet.show_sheet(shown)
				get_viewport().set_input_as_handled()
		KEY_ESCAPE:
			if _inspected != null:
				inspect(null)
				get_viewport().set_input_as_handled()

func refresh_party() -> void:
	if party_list == null:
		return
	for child in party_list.get_children():
		party_list.remove_child(child)
		child.queue_free()
	var slot_number := 0
	for member in PartyManager.get_active_party_members():
		var character: Character = member.get("character")
		if character == null:
			continue
		slot_number += 1
		var box := VBoxContainer.new()
		box.add_theme_constant_override("separation", 0)
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		party_list.add_child(box)
		var owner := int(member.get("owner_player_index", -1))
		var medallion := PartyMedallion.new()
		medallion.character = character
		medallion.is_current = character == active_character
		medallion.is_inspected = character == _inspected
		medallion.inspected.connect(_on_medallion_clicked)
		medallion.sheet_requested.connect(func(who: Character): CharacterSheet.show_sheet(who))
		box.add_child(medallion)
		var caption := _ribbon_label(character.character_name.get_slice(" ", 0), 14)
		caption.tooltip_text = character.character_name
		box.add_child(caption)
		var hp := _ribbon_label("%d/%d" % [character.current_hp, character.max_hp], 12)
		box.add_child(hp)
		if PlayerManager.get_player_count() > 1:
			var seat := _ribbon_label("P%d%s" % [owner + 1, " *" if owner == PlayerManager.active_player_index else ""], 11)
			seat.name = "Seat"
			seat.add_theme_color_override("font_color", Color(0.85, 0.80, 0.68))
			box.add_child(seat)

func _ribbon_label(text: String, font_size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.custom_minimum_size.x = 64
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	label.add_theme_constant_override("outline_size", 4)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label

func _show_inspector(character: Character) -> void:
	if inspector != null:
		inspector.queue_free()
	inspector = PopupPanel.new()
	inspector.name = "PartyInspector"
	inspector.size = Vector2i(224, 320)
	inspector.theme = theme
	inspector.theme_type_variation = "OverlayPanel"
	add_child(inspector)
	ModalSurface.watch_window(inspector)
	var box := VBoxContainer.new()
	box.custom_minimum_size.x = 176
	inspector.add_child(box)
	var title := Label.new()
	title.text = character.character_name
	title.theme_type_variation = "HeadingLabel"
	title.size.x = 176
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(title)
	var info := Label.new()
	info.name = "CharacterInfo"
	info.size.x = 176
	info.text = "Level %d %s\nHP %d / %d\nAC %d · %d hexes\n%s" % [character.level, DataLoader.get_character_class(character.class_id).get("name", ""), character.current_hp, character.max_hp, character.get_ac(), character.get_speed(), ", ".join(PartyMedallion.condition_names(character))]
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if character.get_max_focus_points() > 0:
		info.text += "\nFocus %d / %d" % [character.get_focus_points(), character.get_max_focus_points()]
	if _combat_scene != null:
		var private_clues: Array[String] = InsightSearchRules.observer_information(LocalRoomCombat.room(), character)
		if not private_clues.is_empty(): info.text += "\n\nInsight field notes\n" + "\n".join(private_clues)
	box.add_child(info)
	var sheet := Button.new()
	sheet.text = "Character sheet"
	sheet.pressed.connect(func():
		inspector.hide()
		CharacterSheet.show_sheet(character)
	)
	box.add_child(sheet)
	var close := Button.new()
	close.text = "Close"
	close.pressed.connect(inspector.hide)
	box.add_child(close)
	inspector.popup(Rect2i(72, 48, 224, 320))

func _show_help() -> void:
	var panel := PanelContainer.new()
	panel.theme_type_variation = "OverlayPanel"
	add_child(panel)
	panel.size = Vector2(620, 400)
	panel.position = (size - panel.size) / 2
	var box := VBoxContainer.new()
	panel.add_child(box)
	var title := Label.new()
	title.text = "At the Table"
	title.theme_type_variation = "TitleLabel"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	var text := Label.new()
	text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.text = "Click a highlighted hex to move. In combat, click an enemy, an ally or yourself for what you can do; Q, E, R and F list your Action, Bonus, Reaction and own options. End Turn when finished; Escape backs out before spending resources.\n\nThe medallions on the left are your party (in combat they hang on the initiative wire at the top, in turn order): the ring is their HP. Click one to show them on the card, double-click (or C) for their sheet. A red seal means a level-up is ready. P* marks the active seat.\n\nThe latest result sits at the bottom right. J opens the journal with every roll in full. M opens the menu.\n\nPan with WASD, arrow keys, or a right/middle mouse drag. Use the mouse wheel over the board to zoom.\n\n" + help_text
	box.add_child(text)
	var close := Button.new()
	close.text = "Return to play"
	close.pressed.connect(panel.queue_free)
	box.add_child(close)
	ModalSurface.install(panel, panel.queue_free)

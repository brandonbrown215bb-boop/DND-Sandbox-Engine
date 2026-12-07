class_name RoomVerbs
extends RefCounted

## Step 4 of docs/planning/ui-direction.md: the room view's controls as verb
## lists. LocalRoomView still builds its old rows (they run every rule call and
## the checks drive them), but they sit in a clipped holder nobody sees. The
## table shows a short dock row on the card, a pack strip (I), and numbered
## lists opened from the board: yourself (F or your mini), an ally's mini, an
## object, or a pack item. Rows are read from the live controls, so a control
## added to a row shows up in its list without a change here:
## a Button presses (a disabled one isn't listed: in these rows it means "not
## here"), an OptionButton becomes "Name: choice ▸" that opens its
## options and comes back, a toggle flips, a LineEdit asks for text, and Labels
## become the list's subtitle.

static var open_in_tests := false
## Where the last list opened, so a choice sub-list opens in the same place.
static var _last_host: Control
static var _last_at := Vector2.ZERO
static var _last_above := false

## Item-row buttons that aren't about the selected item; they go in your own list.
const SELF_META := "room_verb_self"


static func may_open(view) -> bool:
	if GameManager.test_mode and not open_in_tests:
		return false
	return view != null and view.hud != null and view.hud.get_node_or_null("Root") is Control


static func host(view) -> Control:
	return view.hud.get_node_or_null("Root") as Control


static func anchor(view) -> Vector2:
	var root := host(view)
	return root.get_local_mouse_position() if root != null else Vector2(400, 300)


## Rows for `controls`, in order. `reopen` reopens the list after a choice.
static func rows_from(controls: Array, reopen: Callable, notes: Array[String], hide_disabled := true) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for control in controls:
		if not is_instance_valid(control) or control.is_queued_for_deletion() or not control.visible:
			continue
		if control is OptionButton:
			var picker := control as OptionButton
			if picker.item_count == 0:
				continue
			var current := picker.get_item_text(picker.selected) if picker.selected >= 0 else "—"
			rows.append({"label": "%s: %s ▸" % [picker_label(picker), current], "detail": "choose", "disabled": picker.disabled, "reason": "not now",
				"run": func(): _open_choices(picker, reopen)})
		elif control is CheckBox or control is CheckButton:
			var toggle := control as BaseButton
			rows.append({"label": "%s: %s" % [toggle.text, "on" if toggle.button_pressed else "off"], "detail": "toggle", "disabled": toggle.disabled, "reason": "not now",
				"run": func():
					toggle.button_pressed = not toggle.button_pressed
					reopen.call()})
		elif control is Button:
			var button := control as Button
			if button.disabled and hide_disabled:
				continue
			var reason := button.tooltip_text if not button.tooltip_text.is_empty() else "not now"
			rows.append({"label": button.text, "disabled": button.disabled, "reason": reason, "run": func(): button.pressed.emit()})
		elif control is LineEdit:
			var line := control as LineEdit
			rows.append({"label": "%s: %s ▸" % [line.placeholder_text if not line.placeholder_text.is_empty() else "Text", "•••" if line.secret and not line.text.is_empty() else (line.text if not line.text.is_empty() else "type…")], "detail": "enter",
				"run": func(): _ask_text(line, reopen)})
		elif control is Label:
			var text := (control as Label).text.strip_edges()
			if not text.is_empty():
				notes.append(text)
		elif control is Container:
			var inner := rows_from(control.get_children(), reopen, notes, hide_disabled)
			# A row whose every action is unavailable here drops its pickers too.
			if inner.any(func(row): return str(row.get("detail", "")) not in ["choose", "toggle", "enter"]):
				rows.append_array(inner)
	return rows


## A friendly name for a picker: its "verb_label" meta, else its node name.
static func picker_label(picker: OptionButton) -> String:
	if picker.has_meta("verb_label"):
		return str(picker.get_meta("verb_label"))
	var name := str(picker.name)
	if name.begins_with("@") or name.is_empty():
		return "Choose"
	return name.trim_prefix("Room").capitalize()


static func _open_choices(picker: OptionButton, reopen: Callable) -> void:
	var rows: Array[Dictionary] = []
	for index in picker.item_count:
		var chosen := index
		rows.append({"label": picker.get_item_text(index), "detail": "current" if index == picker.selected else "", "disabled": picker.is_item_disabled(index), "reason": "not offered",
			"run": func():
				picker.select(chosen)
				picker.item_selected.emit(chosen)
				reopen.call()})
	if _last_host != null and is_instance_valid(_last_host):
		VerbList.open(_last_host, picker_label(picker), "pick one", rows, _last_at, _last_above)


static func _ask_text(line: LineEdit, reopen: Callable) -> void:
	var dialog := AcceptDialog.new()
	dialog.title = line.placeholder_text if not line.placeholder_text.is_empty() else "Enter text"
	var field := LineEdit.new()
	field.secret = line.secret
	field.max_length = line.max_length
	field.text = line.text
	field.custom_minimum_size.x = 260
	dialog.add_child(field)
	line.get_tree().root.add_child(dialog)
	dialog.confirmed.connect(func():
		line.text = field.text
		dialog.queue_free()
		reopen.call())
	dialog.canceled.connect(dialog.queue_free)
	field.text_submitted.connect(func(_text): dialog.get_ok_button().pressed.emit())
	dialog.popup_centered()
	field.grab_focus()


static func _open(view, title: String, subtitle: String, rows: Array[Dictionary], notes: Array[String], at: Vector2, above := false) -> VerbList:
	var parts: Array[String] = []
	if not subtitle.is_empty():
		parts.append(subtitle)
	parts.append_array(notes)
	if rows.is_empty():
		rows.append({"label": "Nothing to do here right now", "disabled": true, "reason": "nothing offered", "run": func(): pass})
	_last_host = host(view)
	_last_at = at
	_last_above = above
	return VerbList.open(_last_host, title, " · ".join(parts), rows, at, above)


## Your own list: movement, search, help, study, your spells and features,
## familiars, bodies, modes, work, waiting, and everything else not aimed at
## an object, an ally or an item.
static func self_controls(view) -> Array:
	var out: Array = []
	var party_row: Node = view.movement_modes.get_parent()
	for child in party_row.get_children():
		if child == view.actors or child == view.objects or child == view.encounter_button or child == view.room_map_button:
			continue
		if child == view.search_button:
			continue
		out.append(child)
		if child == view.search_sense:
			out.append(view.search_button)
	out.append_array(view.help_choices.get_parent().get_children())
	if view.study_topics.item_count > 0:
		out.append_array(view.study_topics.get_parent().get_children())
	var action_children: Array = view.action_row.get_children()
	out.append_array(action_children.slice(0, mini(view.object_verbs_start, action_children.size())))
	for row in [view.familiar_summon_row, view.familiar_presence_row, view.body_row, view.created_row, view.mode_row, view.containment_row, view.item_lifecycle_row, view.aftermath_row]:
		if row.visible:
			out.append(row)
	for child in view.containment_item_rows[1].get_children():
		if child.has_meta(SELF_META):
			out.append(child)
	out.append(view.slots)
	out.append(view.unequip_button)
	return out


static func open_self(view, at: Vector2, above := false) -> void:
	var notes: Array[String] = []
	var rows := rows_from(self_controls(view), func(): open_self(view, at, above), notes)
	_open(view, view.actor().character_name, "yourself", rows, notes, at, above)


static func object_controls(view) -> Array:
	var action_children: Array = view.action_row.get_children()
	var out: Array = action_children.slice(mini(view.object_verbs_start, action_children.size()))
	if view.study_topics.item_count > 0:
		out.append_array(view.study_topics.get_parent().get_children())
	return out


static func open_object(view, at: Vector2) -> void:
	if view.objects.selected < 0:
		return
	var notes: Array[String] = []
	var rows := rows_from(object_controls(view), func(): open_object(view, at), notes)
	_open(view, view.objects.get_item_text(view.objects.selected), "", rows, notes, at)


## Another party member: act as them, the spells you can aim at them, and
## freeing them from a tether.
static func ally_rows(view, member: Character, at: Vector2) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	var index: int = view.characters.find(member)
	rows.append({"label": "Act as %s" % member.character_name, "detail": "switch",
		"run": func(): pick_actor(view, member)})
	var notes: Array[String] = []
	var aimed: Array = view.action_row.get_children().filter(func(child): return child is Button and str(child.text).ends_with("→ " + member.character_name))
	rows.append_array(rows_from(aimed, func(): open_ally(view, member, at), notes))
	for child in view.containment_item_rows[1].get_children():
		if child is Button and child.text in ["Rescue", "Cut tether"]:
			var button := child as Button
			rows.append({"label": "%s %s" % [button.text, member.character_name], "disabled": button.disabled, "reason": "not now",
				"run": func():
					view.recipients.select(index)
					button.pressed.emit()})
	return rows


static func open_ally(view, member: Character, at: Vector2) -> void:
	_open(view, member.character_name, "ally", ally_rows(view, member, at), [], at)


static func pick_actor(view, member: Character) -> void:
	var index: int = view.characters.find(member)
	if index < 0 or index == view.actors.selected:
		return
	view.actors.select(index)
	view.actors.item_selected.emit(index)


## The selected pack item: equip, use, place, give, and what that item can do.
static func item_controls(view) -> Array:
	var out: Array = []
	for child in view.containment_item_rows[0].get_children():
		if child == view.items or child == view.unequip_button:
			continue
		out.append(child)
	for child in view.containment_item_rows[1].get_children():
		if not child.has_meta(SELF_META):
			out.append(child)
	return out


static func open_item(view, index: int, at: Vector2) -> void:
	if index < 0 or index >= view.items.item_count:
		return
	if view.items.selected != index:
		view.items.select(index)
		view.items.item_selected.emit(index)
	var notes: Array[String] = []
	var rows := rows_from(item_controls(view), func(): open_item(view, index, at), notes, true)
	_open(view, view.items.get_item_text(index), view.actor().character_name, rows, notes, at, true)


## The visible part of the room UI on the card: a short row of brass buttons
## that open the lists or press the room's old controls.
class RoomDock extends HBoxContainer:
	var view
	var pack: PackStrip
	var yourself: Button
	var pack_button: Button
	var map_button: Button
	var encounter: Button
	var end_turn: Button

	func _init(room_view) -> void:
		view = room_view
		name = "RoomDock"
		add_theme_constant_override("separation", 8)

	func _ready() -> void:
		yourself = _button("Yourself · F", "brass", func(): RoomVerbs.open_self(view, _above(yourself), true))
		pack_button = _button("Pack · I", "brass", toggle_pack)
		map_button = _button("Room map", "brass", func(): view.room_map_button.pressed.emit())
		encounter = _button("Face the guardian", "brass", func(): view.encounter_button.pressed.emit())
		end_turn = _button("End Turn", "seal", func():
			var original := _end_turn()
			if original != null: original.pressed.emit())

	func _button(text: String, kind: String, callback: Callable) -> Button:
		var button := Button.new()
		button.text = text
		button.custom_minimum_size.y = 40
		CharacterCard.style_button(button, kind)
		button.pressed.connect(callback)
		add_child(button)
		return button

	func _above(button: Button) -> Vector2:
		var root := RoomVerbs.host(view)
		return button.global_position - root.global_position + Vector2(0, -6) if root != null else Vector2.ZERO

	func _end_turn() -> Button:
		for child in view.action_row.get_children():
			if child is Button and child.text == "End Turn" and not child.is_queued_for_deletion():
				return child
		return null

	func toggle_pack() -> void:
		if pack == null:
			return
		pack.visible = not pack.visible
		if pack.visible:
			pack.focus_first()

	func _process(_delta: float) -> void:
		if view == null or view.encounter_button == null:
			return
		encounter.text = view.encounter_button.text
		encounter.disabled = view.encounter_button.disabled
		encounter.visible = not view.encounter_button.disabled
		var original := _end_turn()
		end_turn.visible = original != null
		end_turn.disabled = original == null or original.disabled
		map_button.disabled = view.room_map_button.disabled

	func _unhandled_key_input(event: InputEvent) -> void:
		var key := event as InputEventKey
		if key == null or not key.pressed or key.echo or key.ctrl_pressed or key.alt_pressed or ModalSurface.blocks_world():
			return
		var focus := get_viewport().gui_get_focus_owner()
		if focus is LineEdit or focus is TextEdit:
			return
		if key.keycode == KEY_F:
			RoomVerbs.open_self(view, _above(yourself), true)
			get_viewport().set_input_as_handled()
		elif key.keycode == KEY_I:
			toggle_pack()
			get_viewport().set_input_as_handled()


## The pack (I): a leather strip, one chip per carried item. A chip opens
## that item's list above the strip.
class PackStrip extends PanelContainer:
	var view
	var _chips: HFlowContainer
	var _signature := ""

	func _init(room_view) -> void:
		view = room_view
		name = "PackStrip"
		visible = false
		mouse_filter = Control.MOUSE_FILTER_STOP
		var leather := StyleBoxFlat.new()
		leather.bg_color = Color(0.33, 0.20, 0.11)
		leather.border_color = Color(0.17, 0.10, 0.06)
		leather.set_border_width_all(2)
		leather.set_corner_radius_all(3)
		leather.shadow_color = Color(0, 0, 0, 0.45)
		leather.shadow_size = 8
		leather.shadow_offset = Vector2(0, 4)
		for side in [SIDE_LEFT, SIDE_RIGHT, SIDE_TOP, SIDE_BOTTOM]:
			leather.set_content_margin(side, 8)
		add_theme_stylebox_override("panel", leather)
		var box := VBoxContainer.new()
		add_child(box)
		var title := Label.new()
		title.text = "Pack · I"
		title.add_theme_font_override("font", VerbList.serif())
		title.add_theme_font_size_override("font_size", 13)
		title.add_theme_color_override("font_color", Color(0.91, 0.85, 0.71))
		box.add_child(title)
		_chips = HFlowContainer.new()
		_chips.add_theme_constant_override("h_separation", 6)
		_chips.add_theme_constant_override("v_separation", 6)
		box.add_child(_chips)

	func _process(_delta: float) -> void:
		if not visible or view == null or view.items == null:
			return
		var parts: PackedStringArray = []
		for index in view.items.item_count:
			parts.append(view.items.get_item_text(index))
		var now: String = view.actor().character_name + "|" + "|".join(parts)
		if now != _signature:
			_signature = now
			_rebuild()

	func _rebuild() -> void:
		for child in _chips.get_children():
			child.queue_free()
		if view.items.item_count == 0:
			var empty := Label.new()
			empty.text = "%s carries nothing in the pack." % view.actor().character_name
			empty.add_theme_color_override("font_color", Color(0.91, 0.85, 0.71))
			_chips.add_child(empty)
			return
		for index in view.items.item_count:
			var chip := Button.new()
			chip.text = view.items.get_item_text(index)
			chip.tooltip_text = "What %s can do with this" % view.actor().character_name
			CharacterCard.style_button(chip, "brass")
			chip.custom_minimum_size.y = 32
			var chosen: int = index
			chip.pressed.connect(func():
				var root := RoomVerbs.host(view)
				var at := chip.global_position - root.global_position + Vector2(0, -6) if root != null else Vector2.ZERO
				RoomVerbs.open_item(view, chosen, at))
			_chips.add_child(chip)

	func chips() -> Array:
		return _chips.get_children().filter(func(child): return child is Button and not child.is_queued_for_deletion())

	func focus_first() -> void:
		_signature = ""
		_process(0.0)
		var first: Array = chips()
		if not first.is_empty():
			var chip: Button = first[0]
			(func(): if is_instance_valid(chip) and chip.is_inside_tree() and chip.is_visible_in_tree(): chip.grab_focus()).call_deferred()

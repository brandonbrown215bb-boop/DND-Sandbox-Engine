class_name VerbList
extends PanelContainer

## One numbered list of verbs on a paper slip (docs/planning/ui-direction.md).
## Only one list is live at a time: opening another closes it, Esc closes it,
## 1–9 pick a row. Rows are plain dictionaries:
##   label, detail, disabled, reason, run (Callable), preview / unpreview (Callable)
## The list decides nothing about rules; `run` points at the caller's own path.

signal closed

const PAPER := Color(0.91, 0.85, 0.71)
const PAPER_LIGHT := Color(0.96, 0.92, 0.83)
const INK := Color(0.17, 0.10, 0.06)
const PENCIL := Color(0.36, 0.36, 0.40)
const MAX_HEIGHT := 440.0
const EDGE := 8.0
const GAP := 72.0

static var live: VerbList = null

var rows: Array[Dictionary] = []
var anchor := Vector2.ZERO
var above := false
var _buttons: Array[Button] = []
var _previewing := -1
var _leader := false


static func open(host: Control, title: String, subtitle: String, new_rows: Array[Dictionary], at: Vector2, place_above := false) -> VerbList:
	close_live()
	var list := VerbList.new()
	list.name = "VerbList"
	list.anchor = at
	list.above = place_above
	host.add_child(list)
	list._build(title, subtitle, new_rows)
	list._place()
	live = list
	list._focus_first()
	return list


## Closes the live list. Returns true when there was one, so a board click
## that only dismisses the list can stop there.
static func close_live() -> bool:
	if live == null or not is_instance_valid(live):
		live = null
		return false
	var list := live
	live = null
	list._end_preview()
	list.hide()
	list.closed.emit()
	list.queue_free()
	return true


static var _serif: SystemFont

## One shared font: a fresh SystemFont per draw call shows up as empty boxes
## in custom _draw code until it has loaded.
static func serif() -> SystemFont:
	if _serif == null:
		_serif = SystemFont.new()
		_serif.font_names = PackedStringArray(["Palatino Linotype", "Book Antiqua", "Georgia", "serif"])
	return _serif


func choose(index: int) -> void:
	if index < 0 or index >= rows.size() or bool(rows[index].get("disabled", false)):
		return
	var row := rows[index]
	if live == self:
		close_live()
	var run: Callable = row.get("run", Callable())
	if run.is_valid():
		run.call()


func _build(title: String, subtitle: String, new_rows: Array[Dictionary]) -> void:
	rows = new_rows
	var font := serif()
	var panel := StyleBoxFlat.new()
	panel.bg_color = PAPER
	panel.border_color = INK
	panel.set_border_width_all(1)
	panel.shadow_color = Color(0, 0, 0, 0.45)
	panel.shadow_size = 10
	panel.shadow_offset = Vector2(0, 6)
	add_theme_stylebox_override("panel", panel)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 0)
	add_child(box)
	var head := VBoxContainer.new()
	head.add_theme_constant_override("separation", 0)
	var head_margin := MarginContainer.new()
	for side in ["left", "right"]:
		head_margin.add_theme_constant_override("margin_" + side, 10)
	head_margin.add_theme_constant_override("margin_top", 7)
	head_margin.add_theme_constant_override("margin_bottom", 6)
	head_margin.add_child(head)
	box.add_child(head_margin)
	head.add_child(_label(title, font, 18, INK))
	if not subtitle.is_empty():
		head.add_child(_label(subtitle, font, 13, INK))
	var rule := ColorRect.new()
	rule.color = INK
	rule.custom_minimum_size.y = 2
	box.add_child(rule)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 0)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	box.add_child(scroll)
	if rows.is_empty():
		list.add_child(_padded(_label("Nothing you can do here right now.", font, 14, PENCIL)))
	for index in rows.size():
		var button := _row_button(index, font)
		list.add_child(button)
		_buttons.append(button)
	var foot := _label("1–9 pick · Esc close", font, 12, PENCIL)
	box.add_child(_padded(foot))
	var wanted := list.get_combined_minimum_size().y
	scroll.custom_minimum_size = Vector2(maxf(280.0, list.get_combined_minimum_size().x), minf(wanted, MAX_HEIGHT))


func _row_button(index: int, font: Font) -> Button:
	var row := rows[index]
	var disabled := bool(row.get("disabled", false))
	var button := Button.new()
	button.name = "Verb%d" % (index + 1)
	button.custom_minimum_size.y = 34
	button.focus_mode = Control.FOCUS_ALL
	button.disabled = disabled
	button.tooltip_text = str(row.get("reason", "")) if disabled else str(row.get("tooltip", ""))
	var flat := StyleBoxFlat.new()
	flat.bg_color = Color(0, 0, 0, 0)
	flat.border_color = Color(INK, 0.18)
	flat.border_width_bottom = 1
	var hover := flat.duplicate() as StyleBoxFlat
	hover.bg_color = PAPER_LIGHT
	var focus := StyleBoxFlat.new()
	focus.bg_color = Color(0, 0, 0, 0)
	focus.border_color = INK
	focus.border_width_bottom = 3
	button.add_theme_stylebox_override("normal", flat)
	button.add_theme_stylebox_override("disabled", flat)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", hover)
	button.add_theme_stylebox_override("focus", focus)
	var line := HBoxContainer.new()
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_theme_constant_override("separation", 10)
	var colour := PENCIL if disabled else INK
	var key := _label(str(index + 1) if index < 9 else "·", font, 12, colour)
	key.custom_minimum_size.x = 18
	key.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var keybox := StyleBoxFlat.new()
	keybox.bg_color = PAPER_LIGHT
	keybox.border_color = colour
	keybox.set_border_width_all(1)
	keybox.set_corner_radius_all(3)
	key.add_theme_stylebox_override("normal", keybox)
	line.add_child(key)
	var name_label := _label(str(row.get("label", "")), font, 15, colour)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(name_label)
	var detail := str(row.get("reason", "")) if disabled and not str(row.get("reason", "")).is_empty() else str(row.get("detail", ""))
	if not detail.is_empty():
		line.add_child(_label(detail, font, 12, colour))
	var margin := MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 10)
	margin.add_child(line)
	button.add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	button.custom_minimum_size.x = line.get_combined_minimum_size().x + 24
	button.pressed.connect(choose.bind(index))
	button.mouse_entered.connect(_start_preview.bind(index))
	button.focus_entered.connect(_start_preview.bind(index))
	return button


func _label(text: String, font: Font, size: int, colour: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", colour)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


func _padded(control: Control) -> MarginContainer:
	var margin := MarginContainer.new()
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 10)
	margin.add_theme_constant_override("margin_top", 5)
	margin.add_theme_constant_override("margin_bottom", 5)
	margin.add_child(control)
	return margin


## Board lists sit beside what was clicked, out of its way, with an ink line
## back to it; card lists open straight above the anchor.
func _place() -> void:
	var host := get_parent() as Control
	var bounds := host.get_rect() if host != null else Rect2(Vector2.ZERO, Vector2(1280, 720))
	reset_size()
	var size_now := get_combined_minimum_size()
	size = size_now
	var at := Vector2.ZERO
	if above:
		at = Vector2(anchor.x - size_now.x * 0.5, anchor.y - size_now.y - EDGE)
	else:
		_leader = true
		at = Vector2(anchor.x + GAP, anchor.y - size_now.y * 0.5)
		if at.x + size_now.x > bounds.size.x - EDGE:
			at.x = anchor.x - GAP - size_now.x
	at.x = clampf(at.x, EDGE, maxf(EDGE, bounds.size.x - size_now.x - EDGE))
	at.y = clampf(at.y, EDGE, maxf(EDGE, bounds.size.y - size_now.y - EDGE))
	position = at
	queue_redraw()


func _draw() -> void:
	if not _leader:
		return
	var target := anchor - position
	var edge := Vector2(0.0 if target.x < 0.0 else size.x, clampf(target.y, 12.0, size.y - 12.0))
	draw_line(edge, target, INK, 2.0, true)
	draw_arc(target, 26.0, 0.0, TAU, 32, INK, 2.0, true)


func _focus_first() -> void:
	for button in _buttons:
		if not button.disabled:
			button.grab_focus()
			return


func _start_preview(index: int) -> void:
	if index == _previewing:
		return
	_end_preview()
	_previewing = index
	var preview: Callable = rows[index].get("preview", Callable())
	if preview.is_valid():
		preview.call()


func _end_preview() -> void:
	if _previewing < 0 or _previewing >= rows.size():
		_previewing = -1
		return
	var unpreview: Callable = rows[_previewing].get("unpreview", Callable())
	_previewing = -1
	if unpreview.is_valid():
		unpreview.call()


func _input(event: InputEvent) -> void:
	if live != self or not visible:
		return
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	var key: int = event.keycode
	if key == KEY_ESCAPE:
		close_live()
		get_viewport().set_input_as_handled()
	elif key >= KEY_1 and key <= KEY_9:
		var index := key - KEY_1
		if index < rows.size():
			get_viewport().set_input_as_handled()
			choose(index)
	elif key >= KEY_KP_1 and key <= KEY_KP_9:
		var pad_index := key - KEY_KP_1
		if pad_index < rows.size():
			get_viewport().set_input_as_handled()
			choose(pad_index)


func _exit_tree() -> void:
	if live == self:
		live = null

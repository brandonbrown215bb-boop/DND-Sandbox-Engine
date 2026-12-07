class_name PartyMedallion
extends Control

## One party member at the table edge (docs/planning/ui-direction.md, step 2):
## the mini portrait in a brass ring, and the ring itself is the HP track.
## Conditions are small ink marks on the rim; a wax seal means something waits
## on this character (a level-up for now). Click = show on the card,
## double-click = character sheet.

signal inspected(character: Character)
signal sheet_requested(character: Character)

const BRASS := Color(0.78, 0.62, 0.32)
const BRASS_DARK := Color(0.36, 0.27, 0.12)
const HP_GOOD := Color(0.45, 0.70, 0.36)
const HP_HURT := Color(0.86, 0.66, 0.22)
const HP_LOW := Color(0.80, 0.22, 0.16)
const WAX := Color(0.62, 0.10, 0.10)

var character: Character
var is_current := false
var is_inspected := false
var _portrait: PartyPortrait
var _drawn := ""


func _init() -> void:
	custom_minimum_size = Vector2(64, 64)
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_ALL
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


func _ready() -> void:
	_portrait = PartyPortrait.new()
	_portrait.character = character
	_portrait.is_current = is_current
	add_child(_portrait)
	_portrait.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_portrait.offset_left = 7
	_portrait.offset_top = 7
	_portrait.offset_right = -7
	_portrait.offset_bottom = -7
	resized.connect(queue_redraw)


static func hp_colour(fraction: float) -> Color:
	return HP_GOOD if fraction > 0.5 else HP_HURT if fraction > 0.25 else HP_LOW


static func condition_names(target: Character) -> Array[String]:
	var names: Array[String] = []
	for condition in target.conditions:
		names.append("Exhaustion %d" % target.exhaustion_level if str(condition) == "exhaustion" else str(condition).capitalize())
	return names


func _signature() -> String:
	if character == null:
		return ""
	return "%d/%d/%d/%s/%d/%s/%s" % [character.current_hp, character.max_hp, character.temp_hp, ",".join(character.conditions.keys()), character.pending_level_ups, is_current, is_inspected]


func _process(_delta: float) -> void:
	var now := _signature()
	if now != _drawn:
		_drawn = now
		tooltip_text = _tooltip()
		queue_redraw()


func _tooltip() -> String:
	if character == null:
		return ""
	var lines: Array[String] = [character.character_name, "HP %d / %d%s" % [character.current_hp, character.max_hp, " (+%d temp)" % character.temp_hp if character.temp_hp > 0 else ""]]
	var names := condition_names(character)
	if not names.is_empty():
		lines.append(", ".join(names))
	if character.pending_level_ups > 0:
		lines.append("Level-up ready")
	lines.append("Click: show on the card · Double-click: sheet")
	return "\n".join(lines)


func _draw() -> void:
	if character == null:
		return
	var centre := size / 2
	var radius := minf(size.x, size.y) / 2 - 3
	draw_circle(centre, radius, Color(0, 0, 0, 0.35))
	# HP track: dark groove, then the remaining HP as an arc from the top, clockwise.
	draw_arc(centre, radius - 2, 0, TAU, 48, BRASS_DARK, 5, true)
	var fraction := clampf(float(character.current_hp) / maxf(1.0, float(character.max_hp)), 0.0, 1.0)
	if fraction > 0.0:
		draw_arc(centre, radius - 2, -PI / 2, -PI / 2 + TAU * fraction, 48, hp_colour(fraction), 5, true)
	if character.temp_hp > 0:
		var temp := clampf(float(character.temp_hp) / maxf(1.0, float(character.max_hp)), 0.0, 1.0)
		draw_arc(centre, radius + 1, -PI / 2, -PI / 2 + TAU * temp, 32, Color(0.55, 0.75, 0.95), 2, true)
	var rim := BRASS if is_current else BRASS.darkened(0.35)
	draw_arc(centre, radius + 2, 0, TAU, 48, rim, 2.5 if is_current else 1.5, true)
	if is_inspected:
		draw_arc(centre, radius + 5, 0, TAU, 48, Color(0.96, 0.92, 0.83), 1.5, true)
	# Conditions: ink dots along the lower rim, one per condition (full list on hover).
	var count := mini(character.conditions.size(), 5)
	for index in count:
		var angle := PI / 2 + (float(index) - (count - 1) / 2.0) * 0.42
		var spot := centre + Vector2(cos(angle), sin(angle)) * (radius - 2)
		draw_circle(spot, 4.5, Color(0.17, 0.10, 0.06))
		draw_circle(spot, 2.0, Color(0.91, 0.85, 0.71))
	if character.current_hp <= 0:
		draw_line(centre + Vector2(-radius * 0.5, -radius * 0.5), centre + Vector2(radius * 0.5, radius * 0.5), HP_LOW, 3)
		draw_line(centre + Vector2(radius * 0.5, -radius * 0.5), centre + Vector2(-radius * 0.5, radius * 0.5), HP_LOW, 3)
	if character.pending_level_ups > 0:
		var seal := centre + Vector2(radius * 0.72, -radius * 0.72)
		draw_circle(seal, 8, WAX)
		draw_arc(seal, 8, 0, TAU, 16, WAX.darkened(0.4), 1.5, true)
		draw_string(get_theme_default_font(), seal + Vector2(-3.5, 4.5), "↑", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.96, 0.92, 0.83))
	if has_focus():
		draw_line(Vector2(8, size.y - 1), Vector2(size.x - 8, size.y - 1), Color(0.96, 0.92, 0.83), 2)


func _gui_input(event: InputEvent) -> void:
	if character == null:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		if event.double_click:
			sheet_requested.emit(character)
		else:
			inspected.emit(character)
	elif event.is_action_pressed("ui_accept"):
		accept_event()
		inspected.emit(character)


func _notification(what: int) -> void:
	if what == NOTIFICATION_FOCUS_ENTER or what == NOTIFICATION_FOCUS_EXIT:
		queue_redraw()

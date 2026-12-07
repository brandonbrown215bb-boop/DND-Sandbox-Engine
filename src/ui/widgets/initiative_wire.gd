class_name InitiativeWire
extends Control

## Step 3 of docs/planning/ui-direction.md: the piece at the top centre.
## In combat, a brass wire with a medallion per combatant hung in initiative
## order; the one acting hangs lower and larger and is named under it, and the
## round sits on a tag at the left end. Out of combat the wire holds one paper
## slip, the quest note. Before round 1, anyone who can swap initiative (Alert)
## is dragged onto an ally along the wire (or clicked for a list); Start ends it.

signal inspected(character: Character)
signal sheet_requested(character: Character)
signal exchange_chosen(choice: Dictionary)

const BRASS := Color(0.78, 0.62, 0.32)
const IRON := Color(0.55, 0.16, 0.12)
const TAG_WIDTH := 78.0
const WIRE_Y := 10.0
const HANG := 20.0

var tracker: InitiativeTracker
var note_heading := ""
var note_text := ""
var _options := {}
var _entries: Array[Dictionary] = []
var _slots: Array[Control] = []
var _active_id := ""
var _signature := ""
var _medallion := 40.0
var _note: PanelContainer
var _note_heading: Label
var _note_body: Label
var _start: Button


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var font := VerbList.serif()
	_note = PanelContainer.new()
	_note.name = "QuestNote"
	var paper := StyleBoxFlat.new()
	paper.bg_color = CharacterCard.PAPER
	paper.border_color = CharacterCard.INK
	paper.set_border_width_all(1)
	paper.shadow_color = Color(0, 0, 0, 0.45)
	paper.shadow_size = 8
	paper.shadow_offset = Vector2(0, 4)
	paper.content_margin_left = 14
	paper.content_margin_right = 14
	paper.content_margin_top = 4
	paper.content_margin_bottom = 5
	_note.add_theme_stylebox_override("panel", paper)
	_note.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_note)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 0)
	_note.add_child(box)
	_note_heading = _label(font, 12, CharacterCard.PENCIL)
	box.add_child(_note_heading)
	_note_body = _label(font, 15, CharacterCard.INK)
	_note_body.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	box.add_child(_note_body)
	_start = Button.new()
	_start.name = "StartCombat"
	_start.text = "Start"
	_start.tooltip_text = "Done swapping: start round 1 (Enter)"
	CharacterCard.style_button(_start, "seal")
	_start.custom_minimum_size = Vector2(76, 34)
	_start.pressed.connect(func(): exchange_chosen.emit({}))
	_start.hide()
	add_child(_start)
	resized.connect(_layout)


func _label(font: Font, font_size: int, colour: Color) -> Label:
	var label := Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", colour)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


## Waits for one swap (owner and target ids) or {} for Start. The caller asks
## the ally and settles it; options come from InitiativeTracker.exchange_options().
func request_exchange(source: InitiativeTracker, options: Dictionary) -> Dictionary:
	tracker = source
	_options = options
	_rebuild()
	_start.grab_focus()
	var choice: Dictionary = await exchange_chosen
	VerbList.close_live()
	_options = {}
	_rebuild()
	return choice


func is_exchanging() -> bool:
	return not _options.is_empty()


## How tall the piece is for the current mode, so the board frames below it.
func wanted_height() -> float:
	if tracker == null:
		return _note.get_combined_minimum_size().y + 2.0 if not note_text.is_empty() else 0.0
	return WIRE_Y + HANG + _medallion * 1.3 + 22.0 + (18.0 if is_exchanging() else 0.0)


## The width the piece needs, at most the space it is given.
func wanted_width(space: float) -> float:
	if tracker == null:
		var font := VerbList.serif()
		var text_width := maxf(font.get_string_size(note_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x, font.get_string_size(note_heading, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x)
		return clampf(text_width + 32.0, 260.0, minf(space, 620.0))
	var count := maxi(_entries.size(), 1)
	var extra := TAG_WIDTH + (_start.custom_minimum_size.x + 12.0 if is_exchanging() else 0.0)
	return minf(space, extra + count * 48.0 + 20.0)


func _process(_delta: float) -> void:
	if tracker == null:
		_note.visible = not note_text.is_empty()
		if _note_body.text != note_text or _note_heading.text != note_heading:
			_note_heading.text = note_heading
			_note_heading.visible = not note_heading.is_empty()
			_note_body.text = note_text
			_note.tooltip_text = note_text
			_layout()
		if not _slots.is_empty():
			_clear_slots()
			_signature = ""
		return
	_note.hide()
	var now := _current_signature()
	if now != _signature:
		_rebuild()


func _current_signature() -> String:
	if tracker == null:
		return ""
	var parts: PackedStringArray = []
	for entry in tracker.combatants:
		parts.append("%s:%d" % [entry.get("id", ""), int(entry.get("roll", 0))])
	return "%s|%d|%d|%s" % [",".join(parts), tracker.active_index, tracker.current_round, str(_options)]


## The combatants in the order shown. While swaps are open the tracker isn't
## sorted yet, so show it sorted the way round 1 will run.
func shown_entries() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if tracker == null:
		return out
	for entry in tracker.combatants:
		if not entry.get("scheduling_only", false):
			out.append(entry)
	if is_exchanging():
		out.sort_custom(tracker._initiative_before)
	return out


func _clear_slots() -> void:
	for slot in _slots:
		slot.queue_free()
	_slots.clear()


func _rebuild() -> void:
	_signature = _current_signature()
	_clear_slots()
	_entries = shown_entries()
	_active_id = "" if is_exchanging() or tracker == null else str(tracker.get_active().get("id", ""))
	for entry in _entries:
		var slot: Control
		if entry.get("entity") is Character:
			var medallion := PartyMedallion.new()
			medallion.character = entry.entity
			medallion.is_current = str(entry.id) == _active_id
			medallion.inspected.connect(_on_medallion_clicked.bind(entry))
			medallion.sheet_requested.connect(func(who: Character): sheet_requested.emit(who))
			slot = medallion
		else:
			var foe := Foe.new()
			foe.entry = entry
			foe.is_current = str(entry.id) == _active_id
			slot = foe
		slot.set_meta("combat_id", str(entry.id))
		slot.set_drag_forwarding(_drag_from.bind(entry), _can_drop_on.bind(entry), _drop_on.bind(entry))
		add_child(slot)
		_slots.append(slot)
	_start.visible = is_exchanging()
	_layout()
	queue_redraw()


func _layout() -> void:
	if tracker == null:
		var note_size := _note.get_combined_minimum_size()
		note_size.x = size.x
		_note.size = note_size
		_note.position = Vector2((size.x - note_size.x) / 2.0, 0)
		queue_redraw()
		return
	var count := maxi(_entries.size(), 1)
	var right := _start.custom_minimum_size.x + 12.0 if is_exchanging() else 0.0
	var span := maxf(size.x - TAG_WIDTH - right - 12.0, 60.0)
	var step := clampf(span / count, 30.0, 48.0)
	_medallion = clampf(step - 6.0, 26.0, 40.0)
	var left := TAG_WIDTH + (span - step * count) / 2.0
	for index in _slots.size():
		var slot := _slots[index]
		var active := str(slot.get_meta("combat_id")) == _active_id
		var side := _medallion * (1.3 if active else 1.0)
		slot.custom_minimum_size = Vector2(side, side)
		slot.size = Vector2(side, side)
		var centre_x := left + step * (index + 0.5)
		slot.position = Vector2(centre_x - side / 2.0, WIRE_Y + HANG + (8.0 if active else 0.0))
	_start.size = _start.custom_minimum_size
	_start.position = Vector2(size.x - _start.size.x - 4.0, WIRE_Y + HANG)
	queue_redraw()


func _draw() -> void:
	if tracker == null:
		return
	var font := VerbList.serif()
	var wire_end := size.x - (_start.size.x + 12.0 if is_exchanging() else 4.0)
	draw_line(Vector2(TAG_WIDTH - 4.0, WIRE_Y), Vector2(wire_end, WIRE_Y), Color(0, 0, 0, 0.5), 4.0, true)
	draw_line(Vector2(TAG_WIDTH - 4.0, WIRE_Y - 1.0), Vector2(wire_end, WIRE_Y - 1.0), BRASS, 2.0, true)
	# Round tag at the left end.
	var tag := Rect2(Vector2(2, WIRE_Y - 9), Vector2(TAG_WIDTH - 10, 22))
	draw_rect(Rect2(tag.position + Vector2(0, 3), tag.size), Color(0, 0, 0, 0.4))
	draw_rect(tag, BRASS)
	draw_rect(tag, PartyMedallion.BRASS_DARK, false, 1.0)
	var tag_text := "Initiative" if is_exchanging() else "Round %d" % tracker.current_round
	draw_string(font, tag.position + Vector2(0, 16), tag_text, HORIZONTAL_ALIGNMENT_CENTER, tag.size.x, 14, CharacterCard.INK)
	for index in _slots.size():
		var slot := _slots[index]
		if not is_instance_valid(slot):
			continue
		var top := Vector2(slot.position.x + slot.size.x / 2.0, WIRE_Y)
		draw_line(top, Vector2(top.x, slot.position.y + 2.0), Color(0.12, 0.09, 0.06, 0.85), 1.5, true)
		draw_circle(top, 2.5, BRASS)
		var entry := _entries[index]
		var below := slot.position.y + slot.size.y + 13.0
		if is_exchanging():
			if _options.has(str(entry.id)):
				draw_arc(slot.position + slot.size / 2.0, slot.size.x / 2.0 + 4.0, 0, TAU, 40, Color(1.0, 0.86, 0.45, 0.9), 2.5, true)
			_outlined(font, Vector2(slot.position.x - 10, below), str(int(entry.get("roll", 0))), slot.size.x + 20, 13)
		elif str(entry.id) == _active_id:
			_outlined(font, Vector2(top.x - 80, below + 2), str(entry.get("name", "")), 160, 15)
	if is_exchanging():
		var owners: Array[String] = []
		for entry in _entries:
			if _options.has(str(entry.id)):
				owners.append(str(entry.get("name", "")).get_slice(" ", 0))
		var line := "%s: drag onto an ally to swap initiative, or Start" % " / ".join(owners)
		_outlined(font, Vector2(TAG_WIDTH, size.y - 4.0), line, size.x - TAG_WIDTH - _start.size.x - 16.0, 13)


func _outlined(font: Font, at: Vector2, text: String, width: float, font_size: int) -> void:
	draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_CENTER, width, font_size, 4, Color(0, 0, 0, 0.9))
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_CENTER, width, font_size, Color(0.96, 0.92, 0.83))


func _on_medallion_clicked(character: Character, entry: Dictionary) -> void:
	if is_exchanging() and _options.has(str(entry.id)):
		_open_swap_list(entry)
		return
	inspected.emit(character)


## The keyboard and click path for a swap: a numbered list of allies.
func _open_swap_list(entry: Dictionary) -> void:
	var rows: Array[Dictionary] = []
	for partner_id in _options.get(str(entry.id), []):
		var partner := _entry(str(partner_id))
		if partner.is_empty():
			continue
		var target_id := str(partner_id)
		var owner_id := str(entry.id)
		rows.append({"label": "Swap with %s" % partner.get("name", ""), "detail": "%d ↔ %d" % [int(entry.get("roll", 0)), int(partner.get("roll", 0))],
			"run": func(): exchange_chosen.emit({"owner": owner_id, "target": target_id})})
	var slot := _slot(str(entry.id))
	var host := get_parent() as Control
	if rows.is_empty() or slot == null or host == null:
		return
	var anchor := slot.global_position - host.global_position + Vector2(slot.size.x / 2.0, slot.size.y + 6.0)
	VerbList.open(host, str(entry.get("name", "")), "Initiative %d" % int(entry.get("roll", 0)), rows, anchor)


func _entry(id: String) -> Dictionary:
	for entry in _entries:
		if str(entry.id) == id:
			return entry
	return {}


func _slot(id: String) -> Control:
	for slot in _slots:
		if is_instance_valid(slot) and str(slot.get_meta("combat_id")) == id:
			return slot
	return null


func _drag_from(_at: Vector2, entry: Dictionary) -> Variant:
	if not is_exchanging() or not _options.has(str(entry.id)):
		return null
	var slot := _slot(str(entry.id))
	if slot != null and entry.get("entity") is Character:
		var preview := PartyPortrait.new()
		preview.character = entry.entity
		preview.size = Vector2(_medallion, _medallion)
		preview.modulate.a = 0.8
		slot.set_drag_preview(preview)
	return {"initiative_owner": str(entry.id)}


func _can_drop_on(_at: Vector2, data: Variant, entry: Dictionary) -> bool:
	if not is_exchanging() or not data is Dictionary or not data.has("initiative_owner"):
		return false
	return str(entry.id) in _options.get(str(data.initiative_owner), [])


func _drop_on(at: Vector2, data: Variant, entry: Dictionary) -> void:
	if _can_drop_on(at, data, entry):
		exchange_chosen.emit({"owner": str(data.initiative_owner), "target": str(entry.id)})


## A monster (or a non-character ally) on the wire: its mini in an iron ring.
## No HP track; the table doesn't see monster HP.
class Foe extends Control:
	var entry: Dictionary
	var is_current := false

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		resized.connect(queue_redraw)

	func _ready() -> void:
		tooltip_text = str(entry.get("name", ""))

	func _draw() -> void:
		var centre := size / 2
		var radius := minf(size.x, size.y) / 2 - 3
		var friendly := bool(entry.get("is_player", false))
		draw_circle(centre, radius, Color(0, 0, 0, 0.35))
		var token := {"is_player": friendly}
		if entry.get("entity") is Dictionary:
			token["monster"] = entry.entity
		if not HexArt.draw_token(self, centre, radius - 4, token):
			draw_circle(centre, radius - 4, Color(0.25, 0.2, 0.16))
		var rim := BRASS if friendly else IRON
		draw_arc(centre, radius, 0, TAU, 40, rim.lightened(0.25) if is_current else rim, 3.0 if is_current else 2.0, true)
		if entry.get("entity") is Dictionary and not bool(entry.entity.get("is_alive", true)):
			draw_line(centre + Vector2(-radius, -radius) * 0.5, centre + Vector2(radius, radius) * 0.5, PartyMedallion.HP_LOW, 3)
			draw_line(centre + Vector2(radius, -radius) * 0.5, centre + Vector2(-radius, radius) * 0.5, PartyMedallion.HP_LOW, 3)

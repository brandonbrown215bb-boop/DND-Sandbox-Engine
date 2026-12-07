class_name CharacterCard
extends PanelContainer

## The character card at the bottom left (docs/planning/ui-direction.md, step 2).
## Shows whoever acts, or whoever you clicked: portrait, name, class and level,
## AC, HP, spell-slot pips, class resources, concentration and, in combat,
## movement. The scene's own dock (coins and End Turn in combat; Town, Rest and
## End Turn on the map) sits in `dock_slot` underneath. Labels and counts come
## from the character's data, never from a branch on a class or feature ID.

signal back_requested

const PAPER := Color(0.91, 0.85, 0.71)
const INK := Color(0.17, 0.10, 0.06)
const PENCIL := Color(0.36, 0.33, 0.30)
const BRASS := Color(0.78, 0.62, 0.32)

var character: Character
var viewing_other := false
## Remaining and full movement in hexes; negative hides the movement line.
var movement := Vector2(-1, -1)
## Private Insight/search notes about whoever is shown (combat only).
var notes: Array[String] = []
## Out of combat: travel facts the scene supplies ("Travel 5 h left today"),
## shown above this character's own supplies line.
var travel: Array[String] = []
var dock_slot: VBoxContainer
var _portrait: PartyPortrait
var _name: Label
var _class: Label
var _view_note: Button
var _ac: Control
var _hp: Control
var _kit: VBoxContainer
var _signature := ""


func _ready() -> void:
	var font := VerbList.serif()
	var panel := StyleBoxFlat.new()
	panel.bg_color = PAPER
	panel.border_color = INK
	panel.set_border_width_all(1)
	panel.shadow_color = Color(0, 0, 0, 0.45)
	panel.shadow_size = 10
	panel.shadow_offset = Vector2(0, 5)
	panel.content_margin_left = 10
	panel.content_margin_right = 10
	panel.content_margin_top = 8
	panel.content_margin_bottom = 8
	add_theme_stylebox_override("panel", panel)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	add_child(box)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	box.add_child(top)
	_portrait = PartyPortrait.new()
	_portrait.custom_minimum_size = Vector2(60, 60)
	top.add_child(_portrait)
	var who := VBoxContainer.new()
	who.add_theme_constant_override("separation", 0)
	who.custom_minimum_size.x = 150
	top.add_child(who)
	_name = _label("", font, 19, INK)
	_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	who.add_child(_name)
	_class = _label("", font, 13, PENCIL)
	who.add_child(_class)
	_view_note = Button.new()
	_view_note.flat = true
	_view_note.text = "looking only · back"
	_view_note.tooltip_text = "Show whoever is acting again (Esc)"
	_view_note.add_theme_font_override("font", font)
	_view_note.add_theme_font_size_override("font_size", 12)
	_view_note.add_theme_color_override("font_color", Color(0.55, 0.12, 0.10))
	_view_note.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_view_note.pressed.connect(func(): back_requested.emit())
	who.add_child(_view_note)
	_ac = Control.new()
	_ac.custom_minimum_size = Vector2(44, 52)
	_ac.draw.connect(_draw_ac)
	top.add_child(_ac)
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 3)
	top.add_child(right)
	_hp = Control.new()
	_hp.custom_minimum_size = Vector2(200, 20)
	_hp.draw.connect(_draw_hp)
	right.add_child(_hp)
	_kit = VBoxContainer.new()
	_kit.add_theme_constant_override("separation", 0)
	right.add_child(_kit)
	dock_slot = VBoxContainer.new()
	dock_slot.name = "DockSlot"
	dock_slot.add_theme_constant_override("separation", 0)
	box.add_child(dock_slot)
	_rebuild()


func _label(text: String, font: Font, font_size: int, colour: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", colour)
	label.mouse_filter = Control.MOUSE_FILTER_PASS
	return label


## Buttons that lie on the card: "brass" (a ready coin or ordinary button),
## "dull" (a spent coin) or "seal" (End Turn). Focus is an ink underline.
static func style_button(button: Button, kind: String) -> void:
	if button.get_meta("card_style", "") == kind:
		return
	button.set_meta("card_style", kind)
	button.flat = false  # MenuButtons (Town) default to flat
	var fill: Color = {"brass": Color(0.80, 0.64, 0.34), "dull": Color(0.64, 0.60, 0.52), "seal": Color(0.55, 0.12, 0.10)}.get(kind, PAPER)
	var text: Color = PAPER if kind == "seal" else INK if kind == "brass" else PENCIL
	for state in ["normal", "hover", "pressed", "disabled"]:
		var box := StyleBoxFlat.new()
		box.bg_color = fill.lightened(0.10) if state == "hover" else fill.darkened(0.12) if state == "pressed" else fill
		if state == "disabled":
			box.bg_color = Color(0.64, 0.60, 0.52, 0.75)
		box.border_color = INK
		box.set_border_width_all(1)
		box.set_corner_radius_all(22 if kind == "seal" else 14)
		box.content_margin_left = 12
		box.content_margin_right = 12
		box.shadow_color = Color(0, 0, 0, 0.25)
		box.shadow_size = 2 if state != "pressed" else 0
		box.shadow_offset = Vector2(0, 2)
		button.add_theme_stylebox_override(state, box)
	var focus := StyleBoxFlat.new()
	focus.draw_center = false
	focus.border_color = INK
	focus.border_width_bottom = 3
	focus.set_corner_radius_all(2)
	button.add_theme_stylebox_override("focus", focus)
	for colour_name in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		button.add_theme_color_override(colour_name, text)
	button.add_theme_color_override("font_disabled_color", Color(text, 0.55))
	button.add_theme_color_override("icon_normal_color", text)
	button.add_theme_font_override("font", VerbList.serif())
	button.add_theme_font_size_override("font_size", 15)


static func pips(remaining: int, maximum: int) -> String:
	return "●".repeat(clampi(remaining, 0, maximum)) + "○".repeat(maxi(0, maximum - remaining))


## "1st ●●○ · 2nd ●○", and "Pact 2nd ●●" for Pact Magic.
static func slot_line(target: Character) -> String:
	var parts: Array[String] = []
	for pool in ["ordinary", "pact"]:
		var maximum: Dictionary = SpellSlotRules.recovery_maximum(target, pool)
		var levels: Array = maximum.keys()
		levels.sort_custom(func(a, b): return int(a) < int(b))
		for level in levels:
			var most := int(maximum[level])
			if most <= 0:
				continue
			# Created slots (Font of Magic) can push remaining past the maximum.
			var left := SpellSlotRules.remaining(target, pool, int(level))
			most = maxi(most, left)
			parts.append("%s%s %s" % ["Pact " if pool == "pact" else "", CombatVerbs.ordinal(int(level)), pips(left, most)])
	return " · ".join(parts)


## Limited-use features with uses left, by their own names ("Second Wind 2").
static func resource_line(target: Character) -> String:
	var parts: Array[String] = []
	var seen := {}
	for feature in target.features:
		var id := str(feature.get("id", ""))
		if id.is_empty() or seen.has(id):
			continue
		seen[id] = true
		var uses: Variant = target.feature_uses.get(id, null)
		if uses is int or uses is float:
			parts.append("%s %d" % [str(feature.get("name", id)), int(uses)])
	if target.get_max_focus_points() > 0:
		parts.append("Focus %d/%d" % [target.get_focus_points(), target.get_max_focus_points()])
	return " · ".join(parts)


## Out of combat: "Food 3 days · Water 2 days · Torch lit 40 min · Hit Dice 1/2".
## Food counts rations (part-eaten ones by what's left, sealed packs too);
## water counts measured water against this character's daily need.
static func supply_line(target: Character) -> String:
	var parts: Array[String] = []
	var inv := target.inventory
	inv.copies.sync(inv)
	var food := 0.0
	var water_pints := 0.0
	var lit: Array[String] = []
	for record_variant in inv.copies.records.values():
		var record: Dictionary = record_variant
		var definition := str(record.get("definition_id", ""))
		if definition == "rations":
			food += float(record.get("state", {}).get("food_remaining_daily_fraction", 1.0))
		var measured := QuantityRules.policy(definition)
		if str(measured.get("substance", "")) == "water":
			water_pints += QuantityRules.amount(record) * (8.0 if str(measured.get("unit", "pints")) == "gallons" else 1.0)
		if not LightSourceRules.policy(definition).is_empty() and LightSourceRules.is_lit(record):
			var minutes := ceili(LightSourceRules.remaining_seconds(record) / 60.0)
			lit.append("%s lit %s" % [str(DataLoader.get_item(definition).get("name", definition)), "%d min" % minutes if minutes < 120 else "%d h" % (minutes / 60)])
		for entry in DataLoader.get_item(definition).get("pack_contents", []):
			if entry is Dictionary and str(entry.get("item_id", "")) == "rations":
				food += float(entry.get("quantity", 1))
	var water_need := SurvivalRules.water_need_for_character(target) * 8.0
	# The dawn meal eats one ration per day whatever the size, so rations are days.
	parts.append("Food %s" % _days(food))
	if water_pints > 0.0 or SurvivalRules.carries_water_container(target):
		parts.append("Water %s" % _days(water_pints / water_need if water_need > 0.0 else 0.0))
	parts.append_array(lit)
	return " · ".join(parts)


## "Hit Dice 1/2", or "" for a character with no pools.
static func hit_dice_text(target: Character) -> String:
	var dice_left := 0
	var dice_total := 0
	for class_id in target.hit_dice_pools:
		var pool: Variant = target.hit_dice_pools[class_id]
		if pool is Dictionary:
			dice_left += HitDiceRules.remaining_pool(target, str(class_id))
			dice_total += int(pool.get("total", 0))
	return "Hit Dice %d/%d" % [dice_left, dice_total] if dice_total > 0 else ""


static func _days(days: float) -> String:
	if days <= 0.001:
		return "none"
	var whole := snappedf(days, 0.25)
	if whole < 1.0:
		return "%s day" % ("¼" if whole <= 0.25 else "½" if whole <= 0.5 else "¾")
	return "%s day%s" % [str(int(whole)) if is_equal_approx(whole, floorf(whole)) else str(whole), "" if is_equal_approx(whole, 1.0) else "s"]


static func concentration_line(target: Character) -> String:
	var spell_id := str(target.concentrating_on.get("spell_id", ""))
	if spell_id.is_empty():
		return ""
	return "Concentrating: %s" % str(DataLoader.get_spell(spell_id).get("name", spell_id))


func _class_text() -> String:
	var data := DataLoader.get_character_class(character.class_id)
	var text := "Level %d %s" % [character.level, str(data.get("name", character.class_id.capitalize()))]
	var names := PartyMedallion.condition_names(character)
	if not names.is_empty():
		text += " · " + ", ".join(names)
	return text


func _make_signature() -> String:
	if character == null:
		return "none"
	var parts := [character.character_name, notes, travel, character.level, character.current_hp, character.max_hp, character.temp_hp, character.get_ac(), character.conditions.keys(), slot_line(character), resource_line(character), concentration_line(character), movement, viewing_other, character.pending_level_ups]
	return "|".join(PackedStringArray(parts.map(func(part): return str(part))))


func _process(_delta: float) -> void:
	var now := _make_signature()
	if now != _signature:
		_rebuild()


func _rebuild() -> void:
	_signature = _make_signature()
	if _name == null:
		return
	for child in _kit.get_children():
		_kit.remove_child(child)
		child.queue_free()
	_portrait.character = character
	_portrait.queue_redraw()
	_view_note.visible = viewing_other and character != null
	_ac.queue_redraw()
	_hp.queue_redraw()
	if character == null:
		_name.text = ""
		_class.text = ""
		return
	_name.text = character.character_name
	_class.text = _class_text()
	var font := VerbList.serif()
	var lines: Array[String] = []
	if movement.y >= 0:
		lines.append("Move %s  %s ft" % [pips(int(floor(movement.x)), int(movement.y)), snappedf(movement.x * 5.0, 0.5)])
	lines.append_array(travel)
	for line in [slot_line(character), resource_line(character), concentration_line(character)]:
		if not line.is_empty():
			lines.append(line)
	if character.pending_level_ups > 0:
		lines.append("Level-up ready: open the sheet (C)")
	for note in notes:
		lines.append("Field note: " + note)
	for line in lines:
		var label := _label(line, font, 14, INK)
		label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		label.tooltip_text = line
		_kit.add_child(label)


func _draw_ac() -> void:
	if character == null:
		return
	var w := _ac.size.x
	var shield := PackedVector2Array([Vector2(2, 4), Vector2(w / 2, 0), Vector2(w - 2, 4), Vector2(w - 4, 30), Vector2(w / 2, 50), Vector2(4, 30)])
	_ac.draw_colored_polygon(shield, BRASS.darkened(0.15))
	shield.append(shield[0])
	_ac.draw_polyline(shield, INK, 1.5, true)
	var font := VerbList.serif()
	_ac.draw_string(font, Vector2(0, 17), "AC", HORIZONTAL_ALIGNMENT_CENTER, w, 10, INK)
	_ac.draw_string(font, Vector2(0, 37), str(character.get_ac()), HORIZONTAL_ALIGNMENT_CENTER, w, 19, INK)


func _draw_hp() -> void:
	if character == null:
		return
	var rect := Rect2(Vector2.ZERO, _hp.size)
	_hp.draw_rect(rect, Color(0.80, 0.73, 0.58))
	var most := maxf(1.0, float(character.max_hp))
	var fraction := clampf(float(character.current_hp) / most, 0.0, 1.0)
	_hp.draw_rect(Rect2(rect.position, Vector2(rect.size.x * fraction, rect.size.y)), PartyMedallion.hp_colour(fraction).darkened(0.1))
	if character.temp_hp > 0:
		# Temp HP: hatched, laid over the end of the bar.
		var temp_w := rect.size.x * clampf(float(character.temp_hp) / most, 0.0, 1.0)
		var start := clampf(rect.size.x * fraction, 0.0, rect.size.x - temp_w)
		var x := start
		while x < start + temp_w:
			_hp.draw_line(Vector2(x, rect.size.y), Vector2(minf(x + 8, start + temp_w), 0), Color(0.25, 0.45, 0.70), 2)
			x += 5
	_hp.draw_rect(rect, INK, false, 1.0)
	var text := "HP %d / %d%s" % [character.current_hp, character.max_hp, "  +%d temp" % character.temp_hp if character.temp_hp > 0 else ""]
	_hp.draw_string(VerbList.serif(), Vector2(6, 15), text, HORIZONTAL_ALIGNMENT_LEFT, rect.size.x - 12, 14, INK)

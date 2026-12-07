class_name PaperTheme
extends RefCounted

## UI direction step 5: one look for every sheet laid on the table. Paper,
## ink, one serif; brass only on the primary button; focus is an ink
## underline, never gold (audit G7, X6). Modals get it through ModalSurface,
## choice popups through ModalSurface.watch_window.

const PAPER := Color(0.91, 0.85, 0.71)
const PAPER_LIGHT := Color(0.96, 0.92, 0.83)
const PAPER_DARK := Color(0.84, 0.76, 0.60)
const INK := Color(0.17, 0.10, 0.06)
const PENCIL := Color(0.36, 0.36, 0.40)
const BRASS := Color(0.74, 0.56, 0.25)
const BRASS_LIGHT := Color(0.84, 0.67, 0.34)
const RED_INK := Color(0.55, 0.12, 0.08)
const GREEN_INK := Color(0.16, 0.36, 0.16)
const SHADE := Color(0.05, 0.03, 0.02, 0.62)

static var _theme: Theme


static func theme() -> Theme:
	if _theme != null:
		return _theme
	var t := Theme.new()
	t.default_font = VerbList.serif()
	t.default_font_size = 16

	var sheet := _box(PAPER, INK, 1)
	sheet.shadow_color = Color(0, 0, 0, 0.5)
	sheet.shadow_size = 14
	sheet.shadow_offset = Vector2(0, 8)
	sheet.set_content_margin_all(4)
	var card := _box(PAPER_LIGHT, Color(INK, 0.35), 1)
	card.set_content_margin_all(8)
	var bare := StyleBoxEmpty.new()
	t.set_stylebox("panel", "Panel", sheet)
	t.set_stylebox("panel", "PanelContainer", card)
	for variation in ["OverlayPanel", "ShellPanel"]:
		t.set_type_variation(variation, "PanelContainer")
		t.set_stylebox("panel", variation, sheet)
	t.set_type_variation("CardPanel", "PanelContainer")
	t.set_stylebox("panel", "CardPanel", card)
	t.set_stylebox("panel", "PopupPanel", sheet)
	t.set_stylebox("panel", "PopupMenu", sheet)
	t.set_stylebox("panel", "TooltipPanel", sheet)
	t.set_stylebox("embedded_border", "Window", sheet)
	t.set_stylebox("embedded_unfocused_border", "Window", sheet)
	t.set_stylebox("panel", "AcceptDialog", _box(PAPER, Color(0, 0, 0, 0), 0))
	t.set_color("title_color", "Window", INK)
	t.set_font("title_font", "Window", VerbList.serif())

	for type in ["Label", "TooltipLabel"]:
		t.set_color("font_color", type, INK)
	t.set_type_variation("TitleLabel", "Label")
	t.set_font_size("font_size", "TitleLabel", 24)
	t.set_type_variation("DisplayLabel", "Label")
	t.set_font_size("font_size", "DisplayLabel", 30)
	t.set_type_variation("HeadingLabel", "Label")
	t.set_font_size("font_size", "HeadingLabel", 19)
	t.set_type_variation("MutedLabel", "Label")
	t.set_color("font_color", "MutedLabel", PENCIL)
	t.set_font_size("font_size", "MutedLabel", 14)
	t.set_color("default_color", "RichTextLabel", INK)
	t.set_stylebox("normal", "RichTextLabel", bare)
	t.set_stylebox("focus", "RichTextLabel", bare)

	var button := _box(PAPER_LIGHT, Color(INK, 0.55), 1)
	button.set_content_margin_all(6)
	button.content_margin_left = 12
	button.content_margin_right = 12
	var hover := button.duplicate() as StyleBoxFlat
	hover.bg_color = Color(1, 0.97, 0.9)
	hover.border_color = INK
	var pressed := button.duplicate() as StyleBoxFlat
	pressed.bg_color = PAPER_DARK
	var disabled := button.duplicate() as StyleBoxFlat
	disabled.bg_color = Color(PAPER_LIGHT, 0.45)
	disabled.border_color = Color(INK, 0.2)
	var focus := StyleBoxFlat.new()
	focus.bg_color = Color(0, 0, 0, 0)
	focus.border_color = INK
	focus.border_width_bottom = 3
	focus.draw_center = false
	for type in ["Button", "OptionButton", "MenuButton", "CheckBox", "CheckButton"]:
		var flat: bool = type in ["CheckBox", "CheckButton"]
		t.set_stylebox("normal", type, bare if flat else button)
		t.set_stylebox("hover", type, bare if flat else hover)
		t.set_stylebox("pressed", type, bare if flat else pressed)
		t.set_stylebox("hover_pressed", type, bare if flat else pressed)
		t.set_stylebox("disabled", type, bare if flat else disabled)
		t.set_stylebox("focus", type, focus)
		for state in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
			t.set_color(state, type, INK)
		t.set_color("font_disabled_color", type, Color(INK, 0.4))
		t.set_color("icon_normal_color", type, INK)
		t.set_color("icon_hover_color", type, INK)
		t.set_color("icon_pressed_color", type, INK)
		t.set_color("icon_focus_color", type, INK)
	t.set_icon("arrow", "OptionButton", _arrow())
	t.set_icon("checked", "CheckBox", _check(true, false))
	t.set_icon("unchecked", "CheckBox", _check(false, false))
	t.set_icon("radio_checked", "CheckBox", _check(true, true))
	t.set_icon("radio_unchecked", "CheckBox", _check(false, true))
	t.set_icon("checked_disabled", "CheckBox", _check(true, false, 0.4))
	t.set_icon("unchecked_disabled", "CheckBox", _check(false, false, 0.4))
	t.set_icon("checked", "CheckButton", _check(true, false))
	t.set_icon("unchecked", "CheckButton", _check(false, false))
	t.set_icon("checked_disabled", "CheckButton", _check(true, false, 0.4))
	t.set_icon("unchecked_disabled", "CheckButton", _check(false, false, 0.4))

	t.set_type_variation("PrimaryButton", "Button")
	var brass := _box(BRASS, INK, 1)
	brass.set_content_margin_all(6)
	brass.content_margin_left = 14
	brass.content_margin_right = 14
	var brass_hover := brass.duplicate() as StyleBoxFlat
	brass_hover.bg_color = BRASS_LIGHT
	t.set_stylebox("normal", "PrimaryButton", brass)
	t.set_stylebox("hover", "PrimaryButton", brass_hover)
	t.set_stylebox("pressed", "PrimaryButton", brass)
	t.set_stylebox("hover_pressed", "PrimaryButton", brass)

	# A paper tab, for sheet pages and creation steps: the open one is plain
	# paper joined to the sheet, the rest sit a shade darker behind it.
	t.set_type_variation("PaperTab", "Button")
	var tab := _box(PAPER_DARK, Color(INK, 0.45), 1)
	tab.set_content_margin_all(8)
	var tab_open := _box(PAPER, INK, 1)
	tab_open.set_content_margin_all(8)
	var tab_hover := tab.duplicate() as StyleBoxFlat
	tab_hover.bg_color = PAPER_LIGHT
	t.set_stylebox("normal", "PaperTab", tab)
	t.set_stylebox("hover", "PaperTab", tab_hover)
	t.set_stylebox("pressed", "PaperTab", tab_open)
	t.set_stylebox("hover_pressed", "PaperTab", tab_open)
	t.set_stylebox("disabled", "PaperTab", _box(Color(PAPER_DARK, 0.5), Color(INK, 0.2), 1))

	var field := StyleBoxFlat.new()
	field.bg_color = PAPER_LIGHT
	field.border_color = Color(INK, 0.6)
	field.border_width_bottom = 2
	field.set_content_margin_all(6)
	var field_focus := field.duplicate() as StyleBoxFlat
	field_focus.border_color = INK
	field_focus.border_width_bottom = 3
	for type in ["LineEdit", "TextEdit"]:
		t.set_stylebox("normal", type, field)
		t.set_stylebox("focus", type, field_focus)
		t.set_stylebox("read_only", type, field)
		t.set_color("font_color", type, INK)
		t.set_color("font_placeholder_color", type, PENCIL)
		t.set_color("caret_color", type, INK)
		t.set_color("selection_color", type, Color(BRASS, 0.45))
		t.set_color("font_selected_color", type, INK)

	t.set_stylebox("panel", "ItemList", _box(PAPER_LIGHT, Color(INK, 0.35), 1))
	t.set_stylebox("focus", "ItemList", StyleBoxEmpty.new())
	var picked := _box(PAPER_DARK, Color(0, 0, 0, 0), 0)
	t.set_stylebox("selected", "ItemList", picked)
	t.set_stylebox("selected_focus", "ItemList", picked)
	var cursor := StyleBoxFlat.new()
	cursor.draw_center = false
	cursor.border_color = INK
	cursor.border_width_bottom = 2
	t.set_stylebox("cursor", "ItemList", cursor)
	t.set_stylebox("cursor_unfocused", "ItemList", StyleBoxEmpty.new())
	t.set_stylebox("hovered", "ItemList", _box(Color(1, 0.97, 0.9), Color(0, 0, 0, 0), 0))
	for state in ["font_color", "font_hovered_color", "font_selected_color"]:
		t.set_color(state, "ItemList", INK)

	var menu_hover := _box(PAPER_LIGHT, Color(0, 0, 0, 0), 0)
	t.set_stylebox("hover", "PopupMenu", menu_hover)
	for state in ["font_color", "font_hover_color", "font_accelerator_color", "font_separator_color"]:
		t.set_color(state, "PopupMenu", INK)
	t.set_color("font_disabled_color", "PopupMenu", Color(INK, 0.4))
	var menu_rule := StyleBoxLine.new()
	menu_rule.color = INK
	menu_rule.thickness = 2
	t.set_stylebox("labeled_separator_left", "PopupMenu", menu_rule)
	t.set_stylebox("labeled_separator_right", "PopupMenu", menu_rule)
	var thin_rule := StyleBoxLine.new()
	thin_rule.color = Color(INK, 0.3)
	t.set_stylebox("separator", "PopupMenu", thin_rule)
	t.set_icon("checked", "PopupMenu", _check(true, false))
	t.set_icon("unchecked", "PopupMenu", _check(false, false))
	t.set_icon("radio_checked", "PopupMenu", _check(true, true))
	t.set_icon("radio_unchecked", "PopupMenu", _check(false, true))

	var rule := StyleBoxLine.new()
	rule.color = INK
	rule.thickness = 2
	t.set_stylebox("separator", "HSeparator", rule)
	var vrule := StyleBoxLine.new()
	vrule.color = Color(INK, 0.35)
	vrule.vertical = true
	t.set_stylebox("separator", "VSeparator", vrule)

	var track := StyleBoxFlat.new()
	track.bg_color = Color(INK, 0.08)
	track.content_margin_left = 3
	track.content_margin_right = 3
	var grabber := StyleBoxFlat.new()
	grabber.bg_color = Color(INK, 0.45)
	grabber.set_corner_radius_all(3)
	var grabber_hot := grabber.duplicate() as StyleBoxFlat
	grabber_hot.bg_color = INK
	for type in ["VScrollBar", "HScrollBar"]:
		t.set_stylebox("scroll", type, track)
		t.set_stylebox("grabber", type, grabber)
		t.set_stylebox("grabber_highlight", type, grabber_hot)
		t.set_stylebox("grabber_pressed", type, grabber_hot)

	var groove := StyleBoxFlat.new()
	groove.bg_color = Color(INK, 0.22)
	groove.set_corner_radius_all(3)
	groove.content_margin_top = 3
	groove.content_margin_bottom = 3
	var filled := groove.duplicate() as StyleBoxFlat
	filled.bg_color = BRASS
	var filled_hot := groove.duplicate() as StyleBoxFlat
	filled_hot.bg_color = BRASS_LIGHT
	for type in ["HSlider", "VSlider"]:
		t.set_stylebox("slider", type, groove)
		t.set_stylebox("grabber_area", type, filled)
		t.set_stylebox("grabber_area_highlight", type, filled_hot)
		t.set_icon("grabber", type, _dot(INK))
		t.set_icon("grabber_highlight", type, _dot(Color(0.32, 0.2, 0.1)))
		t.set_icon("grabber_disabled", type, _dot(Color(INK, 0.4)))

	var bar := _box(PAPER_LIGHT, Color(INK, 0.5), 1)
	var fill := _box(RED_INK, Color(0, 0, 0, 0), 0)
	t.set_stylebox("background", "ProgressBar", bar)
	t.set_stylebox("fill", "ProgressBar", fill)
	t.set_color("font_color", "ProgressBar", INK)

	for type in ["TabBar", "TabContainer"]:
		t.set_stylebox("tab_selected", type, tab_open)
		t.set_stylebox("tab_unselected", type, tab)
		t.set_stylebox("tab_hovered", type, tab_hover)
		t.set_color("font_selected_color", type, INK)
		t.set_color("font_unselected_color", type, INK)
		t.set_color("font_hovered_color", type, INK)
	t.set_stylebox("panel", "TabContainer", _box(PAPER, INK, 1))
	_theme = t
	return t


## A paper sheet's title with the ink rule under it.
static func title(text: String, size := 24) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.name = "SheetTitle"
	box.add_theme_constant_override("separation", 4)
	var label := Label.new()
	label.name = "TitleLabel"
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	box.add_child(label)
	box.add_child(HSeparator.new())
	return box


## Code-built sheets set colours meant for the old dark panels. On paper a
## light colour is unreadable, so any light override becomes ink (red ink for
## danger, green ink for success), BBCode colours included.
static func ink(node: Node) -> void:
	if node is Control:
		var control := node as Control
		for property in ["font_color", "default_color"]:
			if control.has_theme_color_override(property):
				control.add_theme_color_override(property, ink_for(control.get_theme_color(property)))
		if control is RichTextLabel and control.bbcode_enabled and control.text.contains("[color="):
			control.text = ink_bbcode(control.text)
	for child in node.get_children():
		ink(child)


static func ink_for(colour: Color) -> Color:
	if colour.get_luminance() < 0.42:
		return colour
	if colour.r > colour.g + 0.2 and colour.r > colour.b + 0.2:
		return RED_INK
	if colour.g > colour.r + 0.06 and colour.g >= colour.b:
		return GREEN_INK
	return INK


static func ink_bbcode(text: String) -> String:
	var pattern := RegEx.create_from_string("\\[color=([^\\]]+)\\]")
	var result := text
	for found in pattern.search_all(text):
		var named := found.get_string(1)
		var colour := Color.from_string(named, INK)
		result = result.replace(found.get_string(0), "[color=#%s]" % ink_for(colour).to_html(false))
	return result


## Lay a plain dialog (a dim backdrop holding a centred panel) on the table.
static func dress(backdrop: ColorRect, panel: Control) -> void:
	backdrop.color = SHADE
	panel.theme = theme()
	if panel is PanelContainer:
		panel.theme_type_variation = "OverlayPanel"


static func _box(colour: Color, border: Color, width: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = colour
	box.border_color = border
	box.set_border_width_all(width)
	box.set_content_margin_all(4)
	return box


static func _arrow() -> ImageTexture:
	var image := Image.create(12, 8, false, Image.FORMAT_RGBA8)
	for y in 7:
		for x in range(y, 12 - y):
			image.set_pixel(x, y, INK)
	return ImageTexture.create_from_image(image)


static func _check(on: bool, ring: bool, alpha := 1.0) -> ImageTexture:
	var size := 18
	var image := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var ink := Color(INK, alpha)
	var centre := Vector2(size - 1, size - 1) / 2.0
	for y in size:
		for x in size:
			var inside := false
			var edge := false
			if ring:
				var distance := Vector2(x, y).distance_to(centre)
				edge = distance <= 8.0 and distance >= 6.6
				inside = distance <= 4.0
			else:
				edge = (x in [1, 2, size - 3, size - 2] and y >= 1 and y <= size - 2) or (y in [1, 2, size - 3, size - 2] and x >= 1 and x <= size - 2)
				inside = x >= 5 and x <= size - 6 and y >= 5 and y <= size - 6
			if edge:
				image.set_pixel(x, y, ink)
			elif inside and on:
				image.set_pixel(x, y, ink)
			elif not edge:
				image.set_pixel(x, y, Color(PAPER_LIGHT, 0.9 * alpha) if not ring or Vector2(x, y).distance_to(centre) < 6.6 else Color(0, 0, 0, 0))
	return ImageTexture.create_from_image(image)


static func _dot(colour: Color) -> ImageTexture:
	var image := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	for y in 16:
		for x in 16:
			var distance := Vector2(x, y).distance_to(Vector2(7.5, 7.5))
			image.set_pixel(x, y, colour if distance <= 6.5 else (PAPER_LIGHT if distance <= 7.5 else Color(0, 0, 0, 0)))
	return ImageTexture.create_from_image(image)
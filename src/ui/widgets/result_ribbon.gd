class_name ResultRibbon
extends PanelContainer

## The result line at the bottom right (docs/planning/ui-direction.md, step 2):
## the latest resolved activity record in plain words, kept until the next one.
## System notices (saves, setup) stay in the journal only. The journal tab next
## to it opens the full log (J).

signal journal_requested

var _title: Label
var _summary: Label
var journal_button: Button


func _ready() -> void:
	var font := VerbList.serif()
	var panel := StyleBoxFlat.new()
	panel.bg_color = CharacterCard.PAPER
	panel.border_color = CharacterCard.INK
	panel.set_border_width_all(1)
	panel.shadow_color = Color(0, 0, 0, 0.45)
	panel.shadow_size = 8
	panel.shadow_offset = Vector2(0, 4)
	panel.content_margin_left = 10
	panel.content_margin_right = 6
	panel.content_margin_top = 6
	panel.content_margin_bottom = 6
	add_theme_stylebox_override("panel", panel)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	add_child(row)
	var text := VBoxContainer.new()
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.add_theme_constant_override("separation", 0)
	row.add_child(text)
	_title = _label(font, 15)
	text.add_child(_title)
	_summary = _label(font, 14)
	_summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_summary.max_lines_visible = 3
	text.add_child(_summary)
	journal_button = Button.new()
	journal_button.name = "JournalTab"
	journal_button.text = "Journal\nJ"
	journal_button.tooltip_text = "Open the full log (J)"
	journal_button.custom_minimum_size = Vector2(72, 48)
	journal_button.pressed.connect(func(): journal_requested.emit())
	CharacterCard.style_button(journal_button, "brass")
	row.add_child(journal_button)
	if not ActivityHistory.record_published.is_connected(show_record):
		ActivityHistory.record_published.connect(show_record)
	var records: Array = ActivityHistory.get_records()
	for index in range(records.size() - 1, -1, -1):
		if shows(records[index]):
			show_record(records[index])
			break
	if _title.text.is_empty():
		_title.text = "The table is quiet."


func _exit_tree() -> void:
	if ActivityHistory.record_published.is_connected(show_record):
		ActivityHistory.record_published.disconnect(show_record)


func _label(font: Font, font_size: int) -> Label:
	var label := Label.new()
	label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", CharacterCard.INK)
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	return label


static func shows(record: Dictionary) -> bool:
	return str(record.get("category", "")) != "system"


func show_record(record: Dictionary) -> void:
	if not shows(record) or _title == null:
		return
	var actor := str(record.get("actor", {}).get("name", ""))
	var title := str(record.get("title", ""))
	var outcome := str(record.get("outcome", {}).get("label", ""))
	_title.text = (actor + " · " if not actor.is_empty() else "") + title + (" — " + outcome if not outcome.is_empty() else "")
	_summary.text = str(record.get("summary", ""))
	_summary.visible = not _summary.text.is_empty()
	tooltip_text = "%s\n%s" % [_title.text, _summary.text]

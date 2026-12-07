class_name ModalSurface
extends ColorRect

## Shared input shield and focus policy, independent of each dialog's task.
static var _surfaces: Array[WeakRef] = []
static var _windows: Array[WeakRef] = []
var content: Control
var dismiss: Callable
var _was_open := false
var _opener: WeakRef
var _opened_at := 0
var center_in_play_area := false
var _cached_shell: VttShell
var _shell_looked_up := false
var _last_available_rect := Rect2()
var _last_content_min_size := Vector2(-1, -1)
static var _open_counter := 0

static func install(target: Control, close: Callable = Callable(), centered: bool = false) -> ModalSurface:
	var shield := ModalSurface.new()
	shield.content = target
	shield.dismiss = close
	shield.center_in_play_area = centered
	target.get_parent().add_child(shield)
	target.get_parent().move_child(shield, target.get_index())
	return shield

## Godot never draws a PopupMenu's title, so a choice menu loses its question.
## Show the title as a header line above the items. Item ids are kept, so
## id_pressed handlers don't change. Safe to call on any window.
const TITLE_HEADER_ID := 1_000_000

static func show_title(window: Window) -> void:
	var menu := window as PopupMenu
	if menu == null or menu.title.is_empty() or menu.has_meta("title_shown"):
		return
	var items: Array[Dictionary] = []
	for i in menu.item_count:
		items.append({"text": menu.get_item_text(i), "id": menu.get_item_id(i), "separator": menu.is_item_separator(i), "disabled": menu.is_item_disabled(i), "metadata": menu.get_item_metadata(i), "tooltip": menu.get_item_tooltip(i), "icon": menu.get_item_icon(i)})
	menu.clear()
	menu.add_separator(menu.title, TITLE_HEADER_ID)
	for item in items:
		if item.separator:
			menu.add_separator(item.text)
			continue
		menu.add_item(item.text, item.id)
		var index := menu.item_count - 1
		menu.set_item_disabled(index, item.disabled)
		menu.set_item_metadata(index, item.metadata)
		menu.set_item_tooltip(index, item.tooltip)
		if item.icon != null:
			menu.set_item_icon(index, item.icon)
	menu.set_meta("title_shown", true)


static func blocks_world() -> bool:
	for reference in _windows:
		var window = reference.get_ref()
		if window != null and window.visible: return true
	return _top_surface() != null

static func watch_window(window: Window) -> void:
	window.theme = PaperTheme.theme()
	window.wrap_controls = true
	_windows = _windows.filter(func(reference): return reference.get_ref() != null)
	_windows.append(weakref(window))

static func _top_surface() -> ModalSurface:
	var top: ModalSurface
	var rank := -INF
	for index in range(_surfaces.size() - 1, -1, -1):
		var reference := _surfaces[index]
		var shield = reference.get_ref()
		if shield != null and is_instance_valid(shield.content) and shield.content.is_visible_in_tree():
			var layer: CanvasLayer = shield.content.get_canvas_layer_node()
			var current_rank: float = (layer.layer if layer != null else 0) * 1000000 + shield._opened_at
			if current_rank > rank:
				top = shield
				rank = current_rank
	return top

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# UI direction step 5: every modal is a paper sheet on the dimmed table.
	color = PaperTheme.SHADE
	mouse_filter = Control.MOUSE_FILTER_STOP
	_surfaces.append(weakref(self))
	_surfaces = _surfaces.filter(func(reference): return reference.get_ref() != null)
	content.theme = PaperTheme.theme()
	content.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	UiThemeProfile.current().style(content)
	var sheet: Control = content
	if not content is PanelContainer:
		var panels := content.find_children("*", "PanelContainer", true, false)
		if not panels.is_empty(): sheet = panels[0]
	if sheet is PanelContainer:
		sheet.theme_type_variation = "OverlayPanel"

func _process(_delta: float) -> void:
	if not is_instance_valid(content):
		queue_free()
		return
	var open := content.is_visible_in_tree()
	if not open and not _was_open:
		if visible:
			visible = false
		return
	visible = open
	if open and not _was_open:
		_open_counter += 1
		_opened_at = _open_counter
		var focus := get_viewport().gui_get_focus_owner()
		_opener = weakref(focus) if focus != null else null
		PaperTheme.ink(content)
		if not get_parent() is Control:
			# Straight on a CanvasLayer the anchors don't size the backdrop.
			position = Vector2.ZERO
			size = get_viewport_rect().size
		if center_in_play_area:
			_center_content(true)
		var controls := _focusable(content)
		if not controls.is_empty() and _top_surface() == self:
			controls[0].grab_focus()
	elif open and center_in_play_area:
		_center_content(false)
	elif not open and _was_open:
		_last_available_rect = Rect2()
		_last_content_min_size = Vector2(-1, -1)
		if _opener != null:
			var opener = _opener.get_ref()
			if opener != null and opener.is_visible_in_tree():
				opener.grab_focus()
	_was_open = open


func _get_vtt_shell() -> VttShell:
	if not _shell_looked_up or (_cached_shell != null and not is_instance_valid(_cached_shell)):
		_cached_shell = null
		var ancestor: Node = content.get_parent()
		while ancestor != null:
			var shell := ancestor.find_child("Root", true, false) as VttShell
			if shell != null and shell.board != null:
				_cached_shell = shell
				break
			ancestor = ancestor.get_parent()
		_shell_looked_up = true
	return _cached_shell


func _center_content(force: bool = false) -> void:
	var min_size := content.get_combined_minimum_size()
	var available := get_viewport_rect().grow(-12)
	var shell := _get_vtt_shell()
	if shell != null and is_instance_valid(shell.board):
		var board_rect := shell.board.get_global_rect().grow(-12)
		if board_rect.size.x >= min_size.x and board_rect.size.y >= min_size.y:
			available = board_rect
	if not force and available == _last_available_rect and min_size == _last_content_min_size:
		return
	_last_available_rect = available
	_last_content_min_size = min_size
	content.set_anchors_preset(Control.PRESET_TOP_LEFT)
	content.size = min_size.max(Vector2(560, 280)).min(available.size)
	content.global_position = available.position + (available.size - content.size) / 2

func _input(event: InputEvent) -> void:
	if _top_surface() != self: return
	if not is_instance_valid(content) or not content.is_visible_in_tree():
		return
	if event.is_action_pressed("ui_cancel"):
		if not dismiss.is_null():
			dismiss.call()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_focus_next") or event.is_action_pressed("ui_focus_prev"):
		var controls := _focusable(content)
		if controls.is_empty():
			return
		var index := controls.find(get_viewport().gui_get_focus_owner())
		var direction := -1 if event.is_action_pressed("ui_focus_prev") else 1
		controls[posmod(index + direction, controls.size())].grab_focus()
		get_viewport().set_input_as_handled()

func _focusable(node: Node) -> Array[Control]:
	var result: Array[Control] = []
	if node is Control and node.is_visible_in_tree() and node.focus_mode == Control.FOCUS_ALL:
		if not node is BaseButton or not node.disabled:
			result.append(node)
	for child in node.get_children():
		result.append_array(_focusable(child))
	return result

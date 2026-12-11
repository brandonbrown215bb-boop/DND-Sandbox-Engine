extends Node3D

const Sculpt := preload("res://sculpt.gd")
const Paint := preload("res://paint.gdshader")
const PAPER := Color(0.91, 0.85, 0.71)

var camera := Camera3D.new()
var pieces: Array[MeshInstance3D] = []
var catalog: Dictionary
var selected := -1
var page := 0
var board := false
var title: Label
var pitch := 0.37
var yaw := -0.43
var zoom := 1.0
var spinning := false
var labels: Array[Label] = []


func _ready() -> void:
	catalog = JSON.parse_string(FileAccess.get_file_as_string("res://monsters.json"))
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("211a19")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("c4c5dc")
	environment.ambient_light_energy = 0.44
	camera.environment = environment
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	add_child(camera)
	var lamp := DirectionalLight3D.new()
	lamp.light_color = Color("ffe1be")
	lamp.light_energy = 1.05
	lamp.shadow_enabled = true
	lamp.rotation_degrees = Vector3(-48, -32, 0)
	lamp.shadow_bias = 0.025
	add_child(lamp)
	var floor_piece := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(200, 200)
	var walnut := ShaderMaterial.new()
	walnut.shader = preload("res://walnut.gdshader")
	plane.material = walnut
	floor_piece.mesh = plane
	floor_piece.position.y = -0.268
	add_child(floor_piece)
	var material := ShaderMaterial.new()
	material.shader = Paint
	for id: String in catalog:
		var piece := MeshInstance3D.new()
		piece.mesh = Sculpt.new().sculpt(catalog[id])
		if "--capture" in OS.get_cmdline_user_args():
			print(id, " vertices ", piece.mesh.surface_get_array_len(0))
		piece.material_override = material
		piece.position.y = -0.268 - piece.mesh.get_aabb().position.y
		add_child(piece)
		pieces.append(piece)
		labels.append(_label(catalog[id].get("name", id), 31, 0.81))
	page = (pieces.size() - 1) / 3
	title = _label("M I N I A T U R E     /     A T E L I E R", 22, 0.055)
	_label("1 – %d   Inspect       ·       0   Trio       ·       Tab   Next       ·       B   Board       ·       Drag   Orbit       ·       Wheel   Zoom       ·       Space   Turn" % pieces.size(), 20, 0.918)
	_layout()
	if "--capture" in OS.get_cmdline_user_args():
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("res://../trial.png")
		yaw = 2.65
		pitch = 0.81
		_layout()
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("res://../trial-rear.png")
		board = true
		pitch = 1.16
		yaw = -0.68
		_layout()
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("res://../board.png")
		board = false
		pitch = 0.21
		yaw = -0.95
		zoom = 0.78
		for i in range(page * 3, pieces.size()):
			selected = i
			_layout()
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("res://../detail-%d.png" % (i + 1))
		get_tree().quit()


func _label(content: String, font_size: int, y: float) -> Label:
	var label := Label.new()
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Palatino Linotype", "Book Antiqua", "Georgia", "DejaVu Serif"])
	label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", PAPER)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.text = content
	add_child(label)
	label.position.y = y * 840
	label.size.x = 1500
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


func _layout() -> void:
	title.visible = zoom >= 0.99
	var first := page * 3 if selected < 0 else selected
	var count := mini(3, pieces.size() - first) if selected < 0 else 1
	if board:
		first = 0
		count = pieces.size()
	camera.size = (24.0 if board else maxf(5.65, count * 2.25)) * zoom
	var focus := Vector3.UP * 0.94
	camera.position = focus + Vector3(0, sin(pitch), cos(pitch)) * 12
	camera.look_at(focus)
	for i in pieces.size():
		var slot := i - first
		pieces[i].visible = slot >= 0 and slot < count
		pieces[i].position.x = (slot - (count - 1) * 0.5) * minf(5.4 if board else 3.62, camera.size / zoom * 1500.0 / 840.0 / count)
		pieces[i].rotation.y = yaw
		labels[i].visible = pieces[i].visible and zoom >= 0.99 and not board
		labels[i].size.x = 1500.0/count
		labels[i].position.x = 750 + pieces[i].position.x * 840 / camera.size - labels[i].size.x / 2


func _process(delta: float) -> void:
	if spinning:
		yaw += delta * 0.52
		_layout()


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_SPACE:
			spinning = not spinning
		elif event.keycode == KEY_TAB:
			page = (page + 1) % ceili(pieces.size() / 3.0)
			selected = -1
			board = false
			zoom = 1.0
		elif event.keycode == KEY_B:
			board = not board
			pitch = 1.16 if board else 0.37
			zoom = 1.0
		elif event.keycode >= KEY_0 and event.keycode <= KEY_9 and event.keycode - KEY_0 <= pieces.size():
			selected = event.keycode - KEY_1
			if selected >= 0:
				page = selected / 3
			board = false
			pitch = 0.37
			zoom = 1.0
	if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		spinning = false
		yaw += event.relative.x * 0.012
		pitch = clampf(pitch + event.relative.y * 0.007, 0.07, 1.53)
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoom = maxf(0.48, zoom/1.1)
		if event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoom = minf(3.0, zoom * 1.1)
	_layout()

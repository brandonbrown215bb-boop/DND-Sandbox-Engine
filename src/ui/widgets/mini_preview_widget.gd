## Compact 3D turntable preview widget for sculpted miniatures (used in Character Creation).
## Safely stays inert when running in headless mode.
class_name MiniPreviewWidget
extends SubViewportContainer

var _viewport: SubViewport = null
var _world_root: Node3D = null
var _turntable: Node3D = null
var _figure: MeshInstance3D = null
var _current_id: String = ""
var _current_finish: String = ""
var _spin_speed: float = 0.55


func _init(size_px: Vector2 = Vector2(140, 140)) -> void:
	custom_minimum_size = size_px
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	if HexMultiMeshRenderer.is_headless():
		return
	_build_stage()
	if not _current_id.is_empty():
		var target := _current_id
		_current_id = ""
		set_mini(target)


func _build_stage() -> void:
	if _viewport != null:
		return
	_viewport = SubViewport.new()
	_viewport.own_world_3d = true
	_viewport.transparent_bg = false
	_viewport.msaa_3d = Viewport.MSAA_2X
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_viewport.size = Vector2i(int(custom_minimum_size.x), int(custom_minimum_size.y))
	add_child(_viewport)

	_world_root = Node3D.new()
	_viewport.add_child(_world_root)

	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.55, 0.50, 0.44)
	sky_mat.sky_horizon_color = Color(0.86, 0.74, 0.58)
	sky_mat.ground_bottom_color = Color(0.14, 0.11, 0.09)
	sky_mat.ground_horizon_color = Color(0.32, 0.26, 0.22)
	var sky := Sky.new()
	sky.sky_material = sky_mat

	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.13, 0.10, 0.08)
	env.sky = sky
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.65, 0.60, 0.54)
	env.ambient_light_energy = 0.55
	var we := WorldEnvironment.new()
	we.environment = env
	_world_root.add_child(we)

	var key := DirectionalLight3D.new()
	key.light_color = Color(1.0, 0.94, 0.84)
	key.light_energy = 1.4
	key.rotation = Vector3(deg_to_rad(-38.0), deg_to_rad(32.0), 0.0)
	_world_root.add_child(key)

	var rim := DirectionalLight3D.new()
	rim.light_color = Color(0.72, 0.84, 1.0)
	rim.light_energy = 0.65
	rim.rotation = Vector3(deg_to_rad(-24.0), deg_to_rad(-145.0), 0.0)
	_world_root.add_child(rim)

	var cam := Camera3D.new()
	cam.fov = 34.0
	cam.position = Vector3(0.0, 0.62, 1.65)
	_world_root.add_child(cam)
	cam.look_at(Vector3(0.0, 0.46, 0.0), Vector3.UP)
	cam.current = true

	_turntable = Node3D.new()
	_world_root.add_child(_turntable)

	var plinth := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.285
	cyl.bottom_radius = 0.305
	cyl.height = 0.048
	cyl.radial_segments = 24
	plinth.mesh = cyl
	var pm := StandardMaterial3D.new()
	pm.albedo_color = CombatBoard3D.PARTY_COLOR
	pm.roughness = 0.42
	plinth.material_override = pm
	plinth.position = Vector3(0.0, 0.024, 0.0)
	_turntable.add_child(plinth)

	_figure = MeshInstance3D.new()
	_turntable.add_child(_figure)


func set_mini(model_id: String, finish_override: String = "") -> void:
	var finish := finish_override
	if finish.is_empty():
		finish = str(Settings.mini_finish) if Settings != null and "mini_finish" in Settings else "sundrop_tinted"
	if model_id == _current_id and finish == _current_finish:
		return
	_current_id = model_id
	_current_finish = finish
	if HexMultiMeshRenderer.is_headless() or _figure == null:
		return
	if model_id.is_empty():
		_figure.mesh = null
		_figure.visible = false
		return
	var loaded := MiniCatalog.load_mini(model_id)
	if loaded.is_empty():
		_figure.mesh = null
		_figure.visible = false
		return
	var fit := MiniCatalog.compute_fit(loaded)
	var mat := MiniCatalog.make_material(loaded, finish)
	_figure.mesh = loaded["mesh"]
	_figure.material_override = mat
	var s := float(fit["scale"])
	var off: Vector3 = fit["offset"]
	_figure.scale = Vector3(s, s, s)
	_figure.position = Vector3(off.x, off.y + 0.050, off.z)
	_figure.visible = true


func _process(delta: float) -> void:
	if _turntable != null and visible:
		_turntable.rotation.y += delta * _spin_speed

## Overworld "table map" view (Settings.table_map). The real HexGrid keeps all
## rules, highlights, path previews and animation; it's moved into an offscreen
## viewport drawn over an ink-and-watercolour map, and that paper is shown on a
## 3D table. The party is a 3D banner mini; rumours are wax pins. Clicks on the
## table are projected back onto the paper and handed to HexGrid.handle_pointer.
## Art rules: docs/art/style.md (ADR-0035)
class_name TableMapView
extends Node

const PAPER_SIZE := Vector2(2560, 1600)
const SHEET := Vector2(1.6, 1.0)
const DATA_TEX := 64            # hex data texture is DATA_TEX², coords offset by DATA_TEX / 2
## Room left on the paper for the title cartouche (top-left) and compass (bottom-left).
const MARGIN_LEFT := 0.15
const MARGIN_RIGHT := 0.06
const MARGIN_TOP := 0.17
const MARGIN_BOTTOM := 0.08
## Index matches HexTile.TerrainType.
const TERRAINS := ["plains", "forest", "mountain", "water", "town", "dungeon_entrance", "swamp", "desert", "road"]
const WASH := [Color(0.86, 0.86, 0.6), Color(0.52, 0.68, 0.44), Color(0.7, 0.62, 0.55), Color(0.55, 0.72, 0.82),
	Color(0.92, 0.76, 0.56), Color(0.62, 0.5, 0.5), Color(0.58, 0.66, 0.52), Color(0.98, 0.84, 0.56), Color(0.86, 0.8, 0.62)]
const DIR := "res://src/overworld/table_map/"

var hex_grid: HexGrid
var fit := {}
var ink: InkMapLayer
var _shell: VttShell
var _ink_vp: SubViewport
var _bg_vp: SubViewport
var _bg_mat: ShaderMaterial
var _map_vp: SubViewport
var _table_vp: SubViewport
var _table_rect: TextureRect
var _sheet: MeshInstance3D
var _cam: Camera3D
var _env: Environment
var _sun: DirectionalLight3D
var _lamp: OmniLight3D
var _banner: Node3D
var _pins := {}
var _seen := {}
var _signature := ""
var _bg_refresh_frames := 0
var _last_night := -1.0
var _cam_target := Vector3(-0.03, 0.0, 0.08)  # nudged so the map sits above and right of the character card
var _cam_dist := 1.42
var _cam_pitch := deg_to_rad(52.0)
var _panning := false


# ---------- pure mapping (logic-checked) ----------

## Fit the map's hex centres into the paper, leaving the margins free.
static func fit_map(coords: Array, paper: Vector2) -> Dictionary:
	var bounds := Rect2()
	var first := true
	for coord in coords:
		var p := HexUtils.hex_to_pixel(coord)
		if first:
			bounds = Rect2(p, Vector2.ZERO)
			first = false
		else:
			bounds = bounds.expand(p)
	bounds = bounds.grow(HexUtils.HEX_SIZE * 1.1)
	var usable := Rect2(paper * Vector2(MARGIN_LEFT, MARGIN_TOP), paper * Vector2(1.0 - MARGIN_LEFT - MARGIN_RIGHT, 1.0 - MARGIN_TOP - MARGIN_BOTTOM))
	var zoom := minf(usable.size.x / maxf(bounds.size.x, 1.0), usable.size.y / maxf(bounds.size.y, 1.0))
	return {"zoom": zoom, "world_center": bounds.get_center(), "paper_center": usable.get_center()}


static func world_to_paper(world: Vector2, f: Dictionary) -> Vector2:
	return (world - f.world_center) * float(f.zoom) + f.paper_center


static func paper_to_world(paper: Vector2, f: Dictionary) -> Vector2:
	return (paper - f.paper_center) / float(f.zoom) + f.world_center


## 0 unknown (blank paper), 1 rumour only (pencil + pin), 2 explored, 3 in sight.
static func ink_state(tile: HexTile, is_rumour: bool, seen: bool) -> int:
	if tile.is_visible:
		return 3
	if is_rumour and not seen:
		return 1
	if tile.is_revealed:
		return 2
	return 0


## Split visited hexes (in visit order) into runs of adjacent steps for the trail.
static func trail_runs(visited: Array) -> Array:
	var runs: Array = []
	var run: Array = []
	for coord in visited:
		if not run.is_empty() and HexUtils.get_distance(run.back(), coord) != 1:
			if run.size() > 1:
				runs.append(run)
			run = []
		run.append(coord)
	if run.size() > 1:
		runs.append(run)
	return runs


## Night factor (0 = day, 1 = night) from campaign elapsed seconds (campaign starts at 08:00).
static func night_amount(campaign_seconds: int) -> float:
	var hour := fposmod(8.0 + float(maxi(campaign_seconds, 0)) / 3600.0, 24.0)
	if hour >= 7.0 and hour < 19.0:
		return 0.0
	if hour >= 19.0 and hour < 21.0:
		return smoothstep(19.0, 21.0, hour)
	if hour >= 5.0 and hour < 7.0:
		return 1.0 - smoothstep(5.0, 7.0, hour)
	return 1.0


# ---------- setup ----------

func setup(state: Node) -> void:
	hex_grid = state.get("hex_grid")
	_shell = state.get_node_or_null("OverworldHUD/Root") as VttShell
	var camera_2d: Node = state.get("camera")
	if camera_2d != null:
		camera_2d.set_process_input(false)
		camera_2d.set_process_unhandled_input(false)
	fit = fit_map(hex_grid.tiles.keys(), PAPER_SIZE)
	_build_paper()
	_build_table()
	hex_grid.enable_paper_mode(["party"])
	get_viewport().size_changed.connect(_on_window_resized)
	_on_window_resized()


func _build_paper() -> void:
	_ink_vp = _viewport(true, SubViewport.UPDATE_ONCE)
	ink = InkMapLayer.new()
	ink.size = PAPER_SIZE
	ink.title = str(GameManager.active_campaign.get("name", ""))
	ink.R = HexUtils.HEX_SIZE * float(fit.zoom)
	ink.origin = world_to_paper(HexUtils.hex_to_pixel(Vector2i.ZERO), fit)
	for coord: Vector2i in hex_grid.tiles:
		var tile: HexTile = hex_grid.tiles[coord]
		ink.tiles[coord] = {"terrain": TERRAINS[clampi(tile.terrain, 0, TERRAINS.size() - 1)], "name": tile.location_name,
			"glyph": str(tile.custom_properties.get("glyph", "cave"))}
	_ink_vp.add_child(ink)

	_bg_vp = _viewport(false, SubViewport.UPDATE_ONCE)
	var rect := ColorRect.new()
	rect.size = PAPER_SIZE
	_bg_mat = ShaderMaterial.new()
	_bg_mat.shader = load(DIR + "paper.gdshader")
	_bg_mat.set_shader_parameter("ink_tex", _ink_vp.get_texture())
	_bg_mat.set_shader_parameter("res", PAPER_SIZE)
	var wash := PackedVector3Array()
	for c: Color in WASH:
		wash.append(Vector3(c.r, c.g, c.b))
	_bg_mat.set_shader_parameter("wash", wash)
	_bg_mat.set_shader_parameter("vignette", 0.25)
	_bg_mat.set_shader_parameter("night", 0.0)
	_bg_mat.set_shader_parameter("origin", ink.origin)
	_bg_mat.set_shader_parameter("R", ink.R)
	rect.material = _bg_mat
	_bg_vp.add_child(rect)

	# The live layer: painted paper underneath, the real HexGrid on top.
	_map_vp = _viewport(false, SubViewport.UPDATE_ALWAYS)
	var under := CanvasLayer.new()
	under.layer = -1
	var paper_rect := TextureRect.new()
	paper_rect.texture = _bg_vp.get_texture()
	paper_rect.size = PAPER_SIZE
	under.add_child(paper_rect)
	_map_vp.add_child(under)
	var cam_2d := Camera2D.new()
	cam_2d.zoom = Vector2.ONE * float(fit.zoom)
	cam_2d.position = fit.world_center - (fit.paper_center - PAPER_SIZE / 2.0) / float(fit.zoom)
	_map_vp.add_child(cam_2d)
	cam_2d.make_current()
	hex_grid.reparent(_map_vp, false)
	hex_grid.position = Vector2.ZERO


func _viewport(transparent: bool, mode: SubViewport.UpdateMode) -> SubViewport:
	var vp := SubViewport.new()
	vp.size = Vector2i(PAPER_SIZE)
	vp.transparent_bg = transparent
	vp.render_target_update_mode = mode
	add_child(vp)
	return vp


func _build_table() -> void:
	_table_vp = SubViewport.new()
	_table_vp.own_world_3d = true
	_table_vp.msaa_3d = Viewport.MSAA_4X
	_table_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_table_vp)
	var world := Node3D.new()
	_table_vp.add_child(world)

	_env = Environment.new()
	_env.background_mode = Environment.BG_COLOR
	_env.background_color = Color(0.06, 0.045, 0.035)
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.ambient_light_color = Color(0.6, 0.58, 0.55)
	_env.ambient_light_energy = 0.3
	_env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	var we := WorldEnvironment.new()
	we.environment = _env
	world.add_child(we)

	var table := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(3.6, 0.06, 2.6)
	table.mesh = box
	table.position = Vector3(0, -0.03, 0.1)
	var wood := ShaderMaterial.new()
	wood.shader = load(DIR + "wood.gdshader")
	table.material_override = wood
	world.add_child(table)

	_sheet = MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = SHEET
	plane.subdivide_width = 80
	plane.subdivide_depth = 50
	_sheet.mesh = plane
	_sheet.position = Vector3(0, 0.0015, 0)
	_sheet.rotation.y = deg_to_rad(-1.0)
	var sm := ShaderMaterial.new()
	sm.shader = load(DIR + "sheet.gdshader")
	sm.set_shader_parameter("map_tex", _map_vp.get_texture())
	_sheet.material_override = sm
	world.add_child(_sheet)

	_sun = DirectionalLight3D.new()
	_sun.light_color = Color(1.0, 0.95, 0.86)
	_sun.light_energy = 0.72
	_sun.rotation = Vector3(deg_to_rad(-58), deg_to_rad(-35), 0)
	_sun.shadow_enabled = true
	_sun.shadow_blur = 2.0
	world.add_child(_sun)

	_lamp = OmniLight3D.new()
	_lamp.light_color = Color(1.0, 0.72, 0.42)  # style.md lamp palette
	_lamp.shadow_enabled = true
	_lamp.omni_range = 1.4
	_lamp.omni_attenuation = 2.0
	world.add_child(_lamp)

	_cam = Camera3D.new()
	_cam.fov = 40.0
	world.add_child(_cam)
	_update_camera()

	_banner = TableMinis.banner()
	world.add_child(_banner)
	_update_lighting(true)

	var layer := CanvasLayer.new()
	layer.layer = -10
	add_child(layer)
	_table_rect = TextureRect.new()
	_table_rect.texture = _table_vp.get_texture()
	_table_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_table_rect.mouse_filter = Control.MOUSE_FILTER_STOP
	_table_rect.gui_input.connect(_on_table_input)
	layer.add_child(_table_rect)


func _on_window_resized() -> void:
	var size := get_viewport().get_visible_rect().size
	_table_vp.size = Vector2i(maxi(1, int(size.x)), maxi(1, int(size.y)))


func _update_camera() -> void:
	_cam.position = _cam_target + Vector3(0.0, sin(_cam_pitch), cos(_cam_pitch)) * _cam_dist
	_cam.look_at(_cam_target, Vector3.UP)


# ---------- paper <-> table ----------

func paper_to_table(paper: Vector2) -> Vector3:
	var uv := paper / PAPER_SIZE
	return _sheet.transform * Vector3((uv.x - 0.5) * SHEET.x, 0.0015, (uv.y - 0.5) * SHEET.y)


func table_to_paper(point: Vector3) -> Vector2:
	var local: Vector3 = _sheet.transform.affine_inverse() * point
	return Vector2(local.x / SHEET.x + 0.5, local.z / SHEET.y + 0.5) * PAPER_SIZE


func _ray_to_table(screen: Vector2) -> Variant:
	var o := _cam.project_ray_origin(screen)
	var n := _cam.project_ray_normal(screen)
	if absf(n.y) < 0.0001:
		return null
	var t := (0.0015 - o.y) / n.y
	return o + n * t if t > 0.0 else null


func _on_table_input(event: InputEvent) -> void:
	if ModalSurface.blocks_world():
		_panning = false
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index in [MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]:
			_panning = mb.pressed
			return
		if mb.pressed and mb.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			var hit: Variant = _ray_to_table(mb.position)
			var step := 0.88 if mb.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 0.88
			var new_dist := clampf(_cam_dist * step, 0.4, 2.0)
			if hit != null and mb.button_index == MOUSE_BUTTON_WHEEL_UP and new_dist < _cam_dist:
				_cam_target = _cam_target.lerp(Vector3(hit.x, 0.0, hit.z), 0.2)
			_cam_dist = new_dist
			_clamp_target()
			_update_camera()
			return
	if event is InputEventMouseMotion and _panning:
		var d: Vector2 = event.relative * _cam_dist * 0.0011
		_cam_target -= Vector3(d.x, 0.0, d.y)
		_clamp_target()
		_update_camera()
		return
	var click: bool = event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT
	if not (click or event is InputEventMouseMotion):
		return
	if _shell != null and not _shell.allows_world_point(event.position):
		return
	var hit: Variant = _ray_to_table(event.position)
	if hit == null:
		return
	var world := paper_to_world(table_to_paper(hit), fit)
	hex_grid.handle_pointer(world - hex_grid.position, click)


func _clamp_target() -> void:
	_cam_target.x = clampf(_cam_target.x, -SHEET.x * 0.5, SHEET.x * 0.5)
	_cam_target.z = clampf(_cam_target.z, -SHEET.y * 0.5, SHEET.y * 0.5)


# ---------- per-frame sync ----------

func _process(_delta: float) -> void:
	if hex_grid == null or not is_instance_valid(hex_grid):
		return
	_sync_map()
	if _bg_refresh_frames > 0:
		_bg_refresh_frames -= 1
		_bg_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	var party_px: Variant = hex_grid.entity_pixel("party")
	if party_px != null:
		var at := paper_to_table(world_to_paper(hex_grid.position + party_px + Vector2(-0.6, 0.06) * HexUtils.HEX_SIZE, fit))
		_banner.position = at
		_banner.rotation.y = deg_to_rad(18.0)
	_update_lighting()


func _update_lighting(force: bool = false) -> void:
	if _lamp == null or _sun == null or _env == null:
		return
	if _banner != null:
		_lamp.position = _banner.position + Vector3(0.08, 0.34, 0.10)
	var n := night_amount(GameManager.campaign_elapsed_seconds)
	if not force and is_equal_approx(n, _last_night):
		return
	_last_night = n
	_sun.light_color = Color(1.0, 0.95, 0.86).lerp(Color(0.45, 0.52, 0.80), n)
	_sun.light_energy = lerpf(0.72, 0.06, n)
	_sun.rotation = Vector3(deg_to_rad(lerpf(-58.0, -55.0, n)), deg_to_rad(lerpf(-35.0, 140.0, n)), 0.0)
	_env.ambient_light_color = Color(0.60, 0.58, 0.55).lerp(Color(0.22, 0.23, 0.33), n)
	_env.ambient_light_energy = lerpf(0.30, 0.22, n)
	_env.background_color = Color(0.06, 0.045, 0.035).lerp(Color(0.02, 0.02, 0.03), n)
	_lamp.light_energy = lerpf(0.04, 0.78, n)


func _sync_map() -> void:
	var visited: Array = []
	for location in GameManager.visited_overworld_locations:
		var c: Array = location.get("coord", [])
		if c.size() == 2:
			visited.append(Vector2i(int(c[0]), int(c[1])))
	var states := {}
	var sig := PackedStringArray()
	for coord: Vector2i in hex_grid.tiles:
		var tile: HexTile = hex_grid.tiles[coord]
		if tile.is_visible or coord in visited:
			_seen[coord] = true
		var st := ink_state(tile, GameManager.overworld_rumor_tiles.has(coord), _seen.has(coord))
		states[coord] = st
		sig.append(str(st))
	sig.append(str(visited.size()))
	var signature := "".join(sig)
	if signature == _signature:
		return
	_signature = signature
	ink.state = states
	ink.trail_runs = trail_runs(visited)
	ink.queue_redraw()
	_ink_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	var img := Image.create(DATA_TEX, DATA_TEX, false, Image.FORMAT_RGBA8)
	var off := DATA_TEX / 2
	for coord: Vector2i in states:
		var x := coord.x + off; var y := coord.y + off
		if x < 0 or y < 0 or x >= DATA_TEX or y >= DATA_TEX:
			continue
		var tile: HexTile = hex_grid.tiles[coord]
		img.set_pixel(x, y, Color8(int(tile.terrain) * 20, [0, 64, 128, 255][states[coord]], 0, 255))
	_bg_mat.set_shader_parameter("hex_data", ImageTexture.create_from_image(img))
	_bg_refresh_frames = 3
	_sync_pins(states)


func _sync_pins(states: Dictionary) -> void:
	for coord in _pins.keys():
		if states.get(coord, 0) != 1:
			_pins[coord].queue_free()
			_pins.erase(coord)
	for coord: Vector2i in states:
		if states[coord] == 1 and not _pins.has(coord):
			var pin := TableMinis.rumour_pin(hash(coord))
			pin.position = paper_to_table(world_to_paper(hex_grid.position + HexUtils.hex_to_pixel(coord) + Vector2(0.48, 0.02) * HexUtils.HEX_SIZE, fit))
			_banner.get_parent().add_child(pin)
			_pins[coord] = pin

## CombatBoard3D: raised terrain-tile 3D tabletop board for combat and dungeon rooms.
## Renders hex tiles in the style-guide palette, low/cutaway walls that never
## occlude playable cells, sculpted v6 miniatures (via MiniCatalog) with StatSculpt
## fallback, room objects from kind/material/size (never id), and highlights/routes
## from the same HexGrid state used by headless rules.
class_name CombatBoard3D
extends Node3D

signal hex_clicked(coord: Vector2i)
signal hex_hovered(coord: Vector2i)

const HEX_RADIUS := 0.577350269 # 1.0 unit across flats
const INVALID_CELL := Vector2i(99999, 99999)

const FLOOR_HEIGHT := 0.12
const WATER_HEIGHT := 0.07
const LAVA_HEIGHT := 0.09
const WALL_HEIGHT := 0.28
const WALL_HEIGHT_CUTAWAY := 0.18

## Default 1280x720 HUD rail margins: (left, top, right, bottom).
const DEFAULT_RAIL_MARGINS := Vector4(248.0, 48.0, 332.0, 76.0)

## Style guide palette colours (docs/art/style.md).
const PARTY_COLOR := Color(0.16, 0.50, 0.50)
const FOE_COLOR := Color(0.62, 0.14, 0.12)
const BRASS_COLOR := Color(0.80, 0.60, 0.26)
const LAMP_COLOR := Color(1.00, 0.72, 0.42)
const NIGHT_COLOR := Color(0.22, 0.23, 0.33)
const INK_COLOR := Color(0.17, 0.10, 0.06)

## Style guide terrain washes + board surfaces (RGB, alpha=0 matte paint).
const TERRAIN_PIGMENTS := {
	"plains": Color(0.86, 0.86, 0.60, 0),
	"forest": Color(0.52, 0.68, 0.44, 0),
	"mountain": Color(0.70, 0.62, 0.55, 0),
	"water": Color(0.55, 0.72, 0.82, 0),
	"town": Color(0.92, 0.76, 0.56, 0),
	"dungeon": Color(0.62, 0.50, 0.50, 0),
	"swamp": Color(0.58, 0.66, 0.52, 0),
	"desert": Color(0.98, 0.84, 0.56, 0),
	"road": Color(0.76, 0.68, 0.56, 0),
	"wall": Color(0.42, 0.37, 0.34, 0),
	"lava": Color(0.95, 0.40, 0.10, 0),
	"acid": Color(0.55, 0.76, 0.30, 0),
	"mud": Color(0.42, 0.33, 0.23, 0),
	"snow": Color(0.86, 0.90, 0.92, 0),
	"quicksand": Color(0.84, 0.70, 0.46, 0),
}

var _grid: HexGrid = null
var _shell: VttShell = null
var _item_lookup: Callable = Callable()
var _species_lookup: Callable = Callable()

var cells: Dictionary = {}        # Vector2i -> {kind, mat, height, glow}
var cell_light: Dictionary = {}   # Vector2i -> "bright" | "dim" | "dark"
var pieces: Array[Dictionary] = [] # {id, cell, node, pos, h, r, is_player, recipe, damage_state, hurt, hunch_deg, toppled}
var object_nodes: Array[MeshInstance3D] = []

var _camera: Camera3D = null
var _lamp: DirectionalLight3D = null
var _primary_light: OmniLight3D = null
var _env: Environment = null
var _light_grid_tex: ImageTexture = null
var _light_grid_rect := Vector4(-6.0, -6.0, 12.0, 12.0)
var _last_light_sig: String = ""
var _table_node: MeshInstance3D = null
var _terrain_root: Node3D = null
var _pieces_root: Node3D = null
var _objects_root: Node3D = null
var _overlays_root: Node3D = null

var _paint_mat: ShaderMaterial = null
var _glass_mat: ShaderMaterial = null
var _outline_mat: ShaderMaterial = null
var _wood_mat: ShaderMaterial = null
var _plinth_rim_mesh: CylinderMesh = null
var _plinth_cap_mesh: CylinderMesh = null
var _plinth_rim_mat: StandardMaterial3D = null
var _plinth_cap_mat: StandardMaterial3D = null
var _mini_materials: Array[ShaderMaterial] = []
var _piece_cache: Dictionary = {} # piece_id -> {key, node, sculpt_mat, base_h, base_r, scale_val, is_sculpt, recipe}

var _room_bounds_min := Vector3(-4.0, 0.0, -4.0)
var _room_bounds_max := Vector3(4.0, 0.0, 4.0)
var _camera_pitch_deg: float = 55.0
var _camera_zoom: float = 1.0
var _camera_pan := Vector3.ZERO
var _rail_margins := DEFAULT_RAIL_MARGINS
var _hovered_cell: Vector2i = INVALID_CELL

var _last_tiles_sig: String = ""
var _last_entities_sig: String = ""
var _last_objects_sig: String = ""
var _last_overlay_sig: String = ""
var _last_viewport_size := Vector2.ZERO
var _scene_built := false


static func hex_world(h: Vector2i) -> Vector3:
	return Vector3(HEX_RADIUS * (sqrt(3.0) * float(h.x) + sqrt(3.0) * 0.5 * float(h.y)), 0.0, HEX_RADIUS * 1.5 * float(h.y))


static func world_hex(p: Vector3) -> Vector2i:
	var q := (sqrt(3.0) / 3.0 * p.x - p.z / 3.0) / HEX_RADIUS
	var r := (2.0 / 3.0 * p.z) / HEX_RADIUS
	var s := -q - r
	var rq := roundf(q)
	var rr := roundf(r)
	var rs := roundf(s)
	var dq := absf(rq - q)
	var dr := absf(rr - r)
	var ds := absf(rs - s)
	if dq > dr and dq > ds:
		rq = -rr - rs
	elif dr > ds:
		rr = -rq - rs
	return Vector2i(int(rq), int(rr))


func _ready() -> void:
	_ensure_scene()


func _ensure_scene() -> void:
	if _scene_built:
		return
	_scene_built = true

	_paint_mat = ShaderMaterial.new()
	_paint_mat.shader = load("res://src/art/paint.gdshader")
	_glass_mat = ShaderMaterial.new()
	_glass_mat.shader = load("res://src/art/paint_glass.gdshader")
	_outline_mat = ShaderMaterial.new()
	_outline_mat.shader = load("res://src/art/outline.gdshader")
	_wood_mat = ShaderMaterial.new()
	_wood_mat.shader = load("res://src/art/wood.gdshader")
	_wood_mat.set_shader_parameter("units", 0.025)

	# Shared bevel plinth geometry + materials reused across all sculpted minis.
	_plinth_rim_mesh = CylinderMesh.new()
	_plinth_rim_mesh.top_radius = 0.285
	_plinth_rim_mesh.bottom_radius = 0.305
	_plinth_rim_mesh.height = 0.048
	_plinth_rim_mesh.radial_segments = 24
	_plinth_cap_mesh = CylinderMesh.new()
	_plinth_cap_mesh.top_radius = 0.272
	_plinth_cap_mesh.bottom_radius = 0.280
	_plinth_cap_mesh.height = 0.008
	_plinth_cap_mesh.radial_segments = 24
	_plinth_rim_mat = StandardMaterial3D.new()
	_plinth_rim_mat.albedo_color = PARTY_COLOR
	_plinth_rim_mat.roughness = 0.42
	_plinth_rim_mat.metallic = 0.08
	_plinth_cap_mat = StandardMaterial3D.new()
	_plinth_cap_mat.albedo_color = Color(0.16, 0.14, 0.13)
	_plinth_cap_mat.roughness = 0.72
	_plinth_cap_mat.metallic = 0.0

	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.55, 0.50, 0.44)
	sky_mat.sky_horizon_color = Color(0.86, 0.74, 0.58)
	sky_mat.ground_bottom_color = Color(0.14, 0.11, 0.09)
	sky_mat.ground_horizon_color = Color(0.32, 0.26, 0.22)
	var sky := Sky.new()
	sky.sky_material = sky_mat

	_env = Environment.new()
	_env.background_mode = Environment.BG_COLOR
	_env.background_color = Color(0.08, 0.05, 0.03)
	_env.sky = sky
	_env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.ambient_light_color = NIGHT_COLOR.lerp(Color(0.65, 0.60, 0.54), 0.55)
	_env.ambient_light_energy = 0.42
	_env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	var we := WorldEnvironment.new()
	we.name = "WorldEnvironment"
	we.environment = _env
	add_child(we)

	_lamp = DirectionalLight3D.new()
	_lamp.name = "TableLamp"
	_lamp.light_color = LAMP_COLOR.lerp(Color(1.0, 0.96, 0.88), 0.5)
	_lamp.light_energy = 0.85
	_lamp.rotation = Vector3(deg_to_rad(-52.0), deg_to_rad(-28.0), 0.0)
	_lamp.shadow_enabled = true
	add_child(_lamp)

	_camera = Camera3D.new()
	_camera.name = "BoardCamera"
	_camera.fov = 38.0
	_camera.near = 0.1
	_camera.far = 120.0
	add_child(_camera)
	_camera.current = true

	_pieces_root = Node3D.new()
	_pieces_root.name = "Pieces"
	add_child(_pieces_root)

	_objects_root = Node3D.new()
	_objects_root.name = "Objects"
	add_child(_objects_root)

	_overlays_root = Node3D.new()
	_overlays_root.name = "Overlays"
	add_child(_overlays_root)


## Computes Phase 4 per-instance damage thresholds from HP.
## Healthy (>50%): hurt=0, hunch=0, toppled=false.
## Bloodied (1..50%): hurt=1, hunch=12 deg, toppled=false (chipped primer + crimson rim).
## Defeated (<=0 HP): hurt=2, hunch=0, toppled=true (toppled on side + dimmed base).
static func damage_state(current_hp: int, max_hp: int) -> Dictionary:
	var mh := maxi(1, max_hp)
	if current_hp <= 0:
		return {"state": "defeated", "hurt": 2.0, "hunch_deg": 0.0, "toppled": true}
	if current_hp * 2 <= mh:
		return {"state": "bloodied", "hurt": 1.0, "hunch_deg": 12.0, "toppled": false}
	return {"state": "healthy", "hurt": 0.0, "hunch_deg": 0.0, "toppled": false}


func get_cell_light(cell: Vector2i) -> String:
	return str(cell_light.get(cell, "bright"))


func get_primary_light() -> OmniLight3D:
	return _primary_light


func get_camera() -> Camera3D:
	_ensure_scene()
	return _camera


func top_y(cell: Vector2i) -> float:
	if cells.has(cell):
		return float(cells[cell].get("height", FLOOR_HEIGHT))
	return 0.0


## Bind to a live CombatState's HexGrid + optional VttShell + item and species lookup callables.
func bind(grid: HexGrid, shell: VttShell = null, item_lookup: Callable = Callable(), species_lookup: Callable = Callable()) -> void:
	_ensure_scene()
	_grid = grid
	_shell = shell
	_item_lookup = item_lookup
	_species_lookup = species_lookup
	sync_from_grid(true)
	var vp := get_viewport()
	var vp_size := Vector2(vp.get_visible_rect().size) if vp != null else Vector2(1280, 720)
	if vp_size.x <= 1.0 or vp_size.y <= 1.0:
		vp_size = Vector2(1280, 720)
	_last_viewport_size = vp_size
	fit_camera_to_rails(vp_size, _camera_pitch_deg, _rail_margins)


## Standalone room loader (e.g., Ashvale tactical room JSON) for headless or preview use.
func load_from_room(room: Dictionary, party_defs: Array = [], monster_defs: Array = []) -> void:
	_ensure_scene()
	_grid = null
	cells.clear()
	var raw_cells: Dictionary = {}
	for c in room.get("cells", []):
		if c is Array and c.size() >= 2:
			raw_cells[Vector2i(int(c[0]), int(c[1]))] = "floor"
	for c in room.get("walls", []):
		if c is Array and c.size() >= 2:
			raw_cells[Vector2i(int(c[0]), int(c[1]))] = "wall"
	for t in room.get("cell_terrains", []):
		if t is Dictionary and t.get("position") is Array and t.position.size() >= 2:
			var surf := str(t.get("surface", "")).to_lower()
			if surf == "lava" or surf == "water":
				raw_cells[Vector2i(int(t.position[0]), int(t.position[1]))] = surf

	_compute_room_bounds(raw_cells.keys())
	var center_z := (_room_bounds_min.z + _room_bounds_max.z) * 0.5
	for h in raw_cells:
		var kind: String = raw_cells[h]
		cells[h] = _make_cell_record(h, kind, "dungeon", center_z)

	_rebuild_table_and_floor()
	_clear_children(_objects_root)
	object_nodes.clear()
	for o in room.get("objects", []):
		if o is Dictionary and not bool(o.get("removed", false)):
			var pos_arr: Variant = o.get("position")
			if pos_arr is Array and pos_arr.size() >= 2:
				_spawn_world_object(Vector2i(int(pos_arr[0]), int(pos_arr[1])), o)

	_clear_children(_pieces_root)
	_piece_cache.clear()
	_mini_materials.clear()
	pieces.clear()
	var p_spawns: Array = room.get("party_spawns", [])
	var finish := _current_mini_finish()
	for i in mini(party_defs.size(), p_spawns.size()):
		var sp: Array = p_spawns[i]
		var pdef: Dictionary = party_defs[i]
		var pmh := maxi(1, int(pdef.get("max_hp", 10)))
		var pch := int(pdef.get("current_hp", pmh))
		var dmg := damage_state(pch, pmh)
		var mini_id := str(pdef.get("mini_id", ""))
		if mini_id.is_empty() and pdef.get("character") is Character:
			mini_id = MiniCatalog.resolve_id(pdef["character"] as Character)
		var cell := Vector2i(int(sp[0]), int(sp[1]))
		if not mini_id.is_empty():
			var loaded := MiniCatalog.load_mini(mini_id)
			if not loaded.is_empty():
				_spawn_sculpt_piece("party_%d" % i, mini_id, loaded, finish, cell, 30.0, true, dmg)
				continue
		_spawn_piece("party_%d" % i, pdef, cell, PARTY_COLOR, 30.0, true, dmg)
	var m_spawns: Array = room.get("monster_spawns", [])
	for i in mini(monster_defs.size(), m_spawns.size()):
		var sp: Array = m_spawns[i]
		var mdef: Dictionary = monster_defs[i]
		var mmh := maxi(1, int(mdef.get("max_hp", 10)))
		var mch := int(mdef.get("current_hp", mmh))
		_spawn_piece("monster_%d" % i, mdef, Vector2i(int(sp[0]), int(sp[1])), FOE_COLOR, 210.0, false, damage_state(mch, mmh))

	fit_camera_to_rails(Vector2(1280, 720), _camera_pitch_deg, _rail_margins)


func _process(_delta: float) -> void:
	if _grid == null or not is_instance_valid(_grid):
		return
	var vp := get_viewport()
	if vp != null:
		var vp_size := Vector2(vp.get_visible_rect().size)
		# Frame the room in the space the table pieces leave open.
		var margins := _shell.frame_margins() if _shell != null and is_instance_valid(_shell) else _rail_margins
		if vp_size.x > 1.0 and vp_size.y > 1.0 and (vp_size.distance_to(_last_viewport_size) > 1.0 or margins != _rail_margins):
			_last_viewport_size = vp_size
			fit_camera_to_rails(vp_size, _camera_pitch_deg, margins)
	sync_from_grid(false)


func _unhandled_input(event: InputEvent) -> void:
	if not is_visible_in_tree() or _grid == null or ModalSurface.blocks_world():
		return
	if event is InputEventMouseMotion:
		var pos: Vector2 = (event as InputEventMouseMotion).position
		if _shell != null and not _shell.allows_world_point(pos):
			return
		handle_pointer(pos, false, Input.is_key_pressed(KEY_ALT))
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			if _shell != null and not _shell.allows_world_point(mb.position):
				return
			handle_pointer(mb.position, true, Input.is_key_pressed(KEY_ALT))
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			if _shell != null and not _shell.allows_world_point(mb.position):
				return
			_camera_zoom = clampf(_camera_zoom * 0.9, 0.55, 1.5)
			fit_camera_to_rails(_last_viewport_size, _camera_pitch_deg, _rail_margins)
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			if _shell != null and not _shell.allows_world_point(mb.position):
				return
			_camera_zoom = clampf(_camera_zoom * 1.1, 0.55, 1.5)
			fit_camera_to_rails(_last_viewport_size, _camera_pitch_deg, _rail_margins)
	elif event is InputEventKey:
		var key := event as InputEventKey
		if key.pressed and not key.echo and key.keycode == KEY_V:
			# Toggle between tactical 55 deg and low 35 deg camera angles.
			var next_pitch := 35.0 if _camera_pitch_deg > 45.0 else 55.0
			set_camera_angle(next_pitch, _last_viewport_size, _rail_margins)


## Force a full terrain, entity, lighting, and camera rebuild from the bound grid
## (used when DungeonState switches between the dungeon room-map and a local tactical room).
func rebuild_from_grid() -> void:
	if _grid == null or not is_instance_valid(_grid):
		return
	_last_tiles_sig = ""
	_last_entities_sig = ""
	_last_objects_sig = ""
	_last_light_sig = ""
	_last_overlay_sig = ""
	sync_from_grid(true)
	if _last_viewport_size.x > 1.0 and _last_viewport_size.y > 1.0:
		fit_camera_to_rails(_last_viewport_size, _camera_pitch_deg, _rail_margins)


func _compute_tiles_signature() -> String:
	if _grid == null:
		return ""
	var keys: Array = _grid.tiles.keys()
	keys.sort()
	var parts := PackedStringArray()
	for h in keys:
		var t: HexTile = _grid.tiles[h]
		parts.append("%d,%d:%d:%s:%d" % [
			h.x, h.y, int(t.terrain),
			str(t.custom_properties.get("surface", "")),
			1 if t.custom_properties.has("wall_height_feet") or bool(t.custom_properties.get("blocks_sight", false)) else 0,
		])
	return "|".join(parts)


## Synchronize terrain (if requested or layout changed), minis, world objects, highlights,
## path preview, hover ring, and active spotlight from the bound HexGrid.
func sync_from_grid(force_terrain: bool = false) -> void:
	if _grid == null or not is_instance_valid(_grid):
		return
	_ensure_scene()
	var tiles_sig := _compute_tiles_signature()
	var terrain_changed := force_terrain or cells.is_empty() or tiles_sig != _last_tiles_sig
	if terrain_changed:
		_last_tiles_sig = tiles_sig
		_rebuild_cells_from_grid()
		if _last_viewport_size.x > 1.0 and _last_viewport_size.y > 1.0:
			fit_camera_to_rails(_last_viewport_size, _camera_pitch_deg, _rail_margins)

	var ent_sig := _compute_entities_signature()
	if terrain_changed or ent_sig != _last_entities_sig:
		_last_entities_sig = ent_sig
		_rebuild_entities_from_grid()

	var light_sig := _compute_light_signature()
	if terrain_changed or light_sig != _last_light_sig:
		_last_light_sig = light_sig
		update_lighting_from_grid()

	var ov_sig := _compute_overlay_signature()
	if terrain_changed or ov_sig != _last_overlay_sig:
		_last_overlay_sig = ov_sig
		_rebuild_overlays_from_grid()


func _rebuild_cells_from_grid() -> void:
	cells.clear()
	_compute_room_bounds(_grid.tiles.keys())
	var center_z := (_room_bounds_min.z + _room_bounds_max.z) * 0.5
	for h in _grid.tiles:
		var tile: HexTile = _grid.tiles[h]
		var terrain_key := _terrain_key(tile.terrain)
		var surface := str(tile.custom_properties.get("surface", "")).to_lower()
		var is_wall := tile.custom_properties.has("wall_height_feet") \
			or bool(tile.custom_properties.get("blocks_sight", false)) \
			or (bool(tile.custom_properties.get("blocks_movement", false)) and surface != "lava" and surface != "water" and tile.terrain != HexTile.TerrainType.WATER)
		var kind := "floor"
		if is_wall:
			kind = "wall"
		elif surface == "lava":
			kind = "lava"
		elif surface == "water" or tile.terrain == HexTile.TerrainType.WATER:
			kind = "water"
		var mat := terrain_key
		if surface in TERRAIN_PIGMENTS:
			mat = surface
		cells[h] = _make_cell_record(h, kind, mat, center_z)
	_rebuild_table_and_floor()


func _make_cell_record(h: Vector2i, kind: String, floor_mat: String, center_z: float) -> Dictionary:
	var w := hex_world(h)
	var h_val := FLOOR_HEIGHT
	var mat := floor_mat if TERRAIN_PIGMENTS.has(floor_mat) else "dungeon"
	var glow := 0.0
	match kind:
		"wall":
			# Keep walls low overall and cut away near-camera walls so no playable cell is hidden.
			h_val = WALL_HEIGHT_CUTAWAY if w.z > center_z + 0.5 else WALL_HEIGHT
			mat = "wall"
		"lava":
			h_val = LAVA_HEIGHT
			mat = "lava"
			glow = 0.55
		"water":
			h_val = WATER_HEIGHT
			mat = "water"
	return {"kind": kind, "mat": mat, "height": h_val, "glow": glow}


func _terrain_key(t: int) -> String:
	match t:
		HexTile.TerrainType.PLAINS: return "plains"
		HexTile.TerrainType.FOREST: return "forest"
		HexTile.TerrainType.MOUNTAIN: return "mountain"
		HexTile.TerrainType.WATER: return "water"
		HexTile.TerrainType.TOWN: return "town"
		HexTile.TerrainType.DUNGEON_ENTRANCE: return "dungeon"
		HexTile.TerrainType.SWAMP: return "swamp"
		HexTile.TerrainType.DESERT: return "desert"
		HexTile.TerrainType.ROAD: return "road"
	return "dungeon"


func _compute_room_bounds(coords: Array) -> void:
	if coords.is_empty():
		_room_bounds_min = Vector3(-4.0, 0.0, -4.0)
		_room_bounds_max = Vector3(4.0, 0.0, 4.0)
		return
	var lo := Vector3(1e9, 0.0, 1e9)
	var hi := Vector3(-1e9, 0.0, -1e9)
	for h in coords:
		var w := hex_world(h)
		lo = lo.min(w)
		hi = hi.max(w)
	_room_bounds_min = lo - Vector3(HEX_RADIUS, 0.0, HEX_RADIUS)
	_room_bounds_max = hi + Vector3(HEX_RADIUS, 0.0, HEX_RADIUS)


func _rebuild_table_and_floor() -> void:
	var ctr := (_room_bounds_min + _room_bounds_max) * 0.5
	var span := _room_bounds_max - _room_bounds_min

	if _table_node != null and is_instance_valid(_table_node):
		_table_node.queue_free()
	_table_node = MeshInstance3D.new()
	_table_node.name = "WalnutTable"
	var bm := BoxMesh.new()
	bm.size = Vector3(maxf(span.x + 12.0, 20.0), 0.2, maxf(span.z + 10.0, 18.0))
	_table_node.mesh = bm
	_table_node.position = Vector3(ctr.x, -0.104, ctr.z)
	_table_node.material_override = _wood_mat
	add_child(_table_node)

	if _terrain_root != null and is_instance_valid(_terrain_root):
		_terrain_root.queue_free()
	var container := Node3D.new()
	container.name = "TerrainTiles"
	add_child(container)
	_terrain_root = container

	var pigments: Dictionary = StatSculpt.PIGMENTS.duplicate()
	for k in TERRAIN_PIGMENTS:
		pigments[k] = TERRAIN_PIGMENTS[k]

	var hex_outline := MeshForge.circle(6, HEX_RADIUS * 0.985, PI / 6.0)
	var batch: Array = []
	var lava_center := Vector3.ZERO
	var lava_count := 0
	var batch_idx := 0
	for h in cells:
		var rec: Dictionary = cells[h]
		var w := hex_world(h)
		var ht := float(rec["height"])
		var part := {
			"op": "slab",
			"mat": str(rec["mat"]),
			"sides": 6,
			"at": [w.x, 0.0, w.z],
			"outline": hex_outline,
			"levels": [[0.0, 1.0], [maxf(ht - 0.022, 0.01), 1.0], [ht, 0.94]],
			"glow": float(rec["glow"]),
		}
		batch.append(part)
		if str(rec["kind"]) == "lava":
			lava_center += w
			lava_count += 1
		if batch.size() >= MeshForge.MAX_PARTS:
			_add_terrain_batch(container, batch, pigments, batch_idx)
			batch = []
			batch_idx += 1
	if not batch.is_empty():
		_add_terrain_batch(container, batch, pigments, batch_idx)

	# One real shadowed warm light for the strongest source (style guide: <= 2-3 engine lights).
	if _grid == null:
		_set_primary_light(lava_center / float(lava_count) if lava_count > 0 else Vector3.ZERO, Color(1.0, 0.52, 0.18), 6.5, lava_count > 0)
		_paint_mat.set_shader_parameter("grid_on", 0.0)


func _set_primary_light(world_pos: Vector3, color: Color, omni_range: float, active: bool) -> void:
	if not active:
		if _primary_light != null and is_instance_valid(_primary_light):
			_primary_light.queue_free()
			_primary_light = null
		return
	if _primary_light == null or not is_instance_valid(_primary_light):
		_primary_light = OmniLight3D.new()
		_primary_light.name = "PrimarySourceLight"
		_primary_light.shadow_enabled = true
		add_child(_primary_light)
	_primary_light.light_color = color
	_primary_light.omni_range = maxf(omni_range, 2.0)
	_primary_light.light_energy = 1.25
	_primary_light.position = world_pos + Vector3(0.0, 1.15, 0.0)


func _compute_light_signature() -> String:
	if _grid == null:
		return ""
	var parts := PackedStringArray()
	var keys: Array = cells.keys()
	keys.sort()
	for h in keys:
		parts.append("%d,%d:%s" % [h.x, h.y, CombatPerception.illumination_level_at(_grid, h)])
	return "|".join(parts)


## Phase 3: drives per-cell bright/dim/dark lighting strictly from CombatPerception
## (walls block light; outside lit cells tiles darken in paint.gdshader) and places
## at most 1 real shadowed OmniLight3D on the strongest active source.
func update_lighting_from_grid() -> void:
	if _grid == null or not is_instance_valid(_grid):
		return
	_ensure_scene()
	cell_light.clear()
	var has_dark := false
	var has_dim := false
	for h in cells:
		var lvl := CombatPerception.illumination_level_at(_grid, h)
		cell_light[h] = lvl
		if lvl == "dark":
			has_dark = true
		elif lvl == "dim":
			has_dim = true

	# Collect active light sources to choose the single strongest real shadowed light + light tint.
	var sources: Array[Dictionary] = []
	for e in _grid.entities:
		var pos: Vector2i = e.get("hex_position", INVALID_CELL)
		if pos == INVALID_CELL:
			continue
		var bright := int(e.get("bright_light_radius_hexes", 0))
		var dim := maxi(int(e.get("dim_light_radius_hexes", 0)), CombatPerception.condition_dim_light_radius_hexes(e))
		var col: Color = e.get("color", LAMP_COLOR)
		for candidate in [e, e.get("monster", {}), e.get("world_object", {})]:
			var em := CombatPerception.emits_light_hexes(candidate)
			if not em.is_empty():
				bright = maxi(bright, int(em["bright"]))
				dim = maxi(dim, int(em["dim"]))
				col = em["color"]
		if e.get("world_object") is Dictionary:
			var marked := ObjectMarkRules.light_hexes(e["world_object"])
			bright = maxi(bright, int(marked.get("bright", 0)))
			dim = maxi(dim, int(marked.get("dim", 0)))
		if bright > 0 or dim > 0:
			sources.append({"cell": pos, "bright": bright, "dim": maxi(bright, dim), "color": col})
	# Lava tiles also count as warm light sources for the primary shadowed light.
	for h in cells:
		if str(cells[h].get("kind", "")) == "lava":
			sources.append({"cell": h, "bright": 2, "dim": 4, "color": Color(1.0, 0.50, 0.16)})

	var strongest: Dictionary = {}
	var best_score := -1
	for s in sources:
		var score := int(s["bright"]) * 2 + int(s["dim"])
		if score > best_score:
			best_score = score
			strongest = s
	if not strongest.is_empty():
		var w := hex_world(strongest["cell"])
		_set_primary_light(w, strongest["color"], float(strongest["dim"]) * 1.15, true)
	else:
		_set_primary_light(Vector3.ZERO, LAMP_COLOR, 0.0, false)

	# Build per-cell RGBA light grid texture:
	# rgb = painted warm/source tint * intensity; a = albedo visibility (1.0 bright, 0.45 dim, 0.0 dark).
	var pad := 1.5
	_light_grid_rect = Vector4(
		_room_bounds_min.x - pad,
		_room_bounds_min.z - pad,
		(_room_bounds_max.x - _room_bounds_min.x) + pad * 2.0,
		(_room_bounds_max.z - _room_bounds_min.z) + pad * 2.0
	)
	var n := 64
	var img := Image.create(n, n, false, Image.FORMAT_RGBAF)
	for py in n:
		for px in n:
			var wp := Vector3(
				_light_grid_rect.x + (float(px) + 0.5) / float(n) * _light_grid_rect.z,
				0.0,
				_light_grid_rect.y + (float(py) + 0.5) / float(n) * _light_grid_rect.w
			)
			var h := world_hex(wp)
			var lvl := str(cell_light.get(h, "dark" if (has_dark or has_dim) else "bright"))
			var vis := 1.0 if lvl == "bright" else (0.45 if lvl == "dim" else 0.0)
			var tint := Color(0.0, 0.0, 0.0, vis)
			if vis > 0.0:
				var c := LAMP_COLOR
				if not strongest.is_empty():
					c = strongest["color"]
				var strength := 0.55 if lvl == "bright" else 0.25
				tint = Color(c.r * strength, c.g * strength, c.b * strength, vis)
			img.set_pixel(px, py, tint)
	_light_grid_tex = ImageTexture.create_from_image(img)
	_paint_mat.set_shader_parameter("light_grid", _light_grid_tex)
	_paint_mat.set_shader_parameter("grid_rect", _light_grid_rect)
	_paint_mat.set_shader_parameter("grid_on", 1.0)
	_sync_light_grid_to_minis()
	if _env != null:
		_env.ambient_light_energy = 0.20 if has_dark else (0.30 if has_dim else 0.42)
	if _lamp != null:
		_lamp.light_energy = 0.45 if has_dark else (0.65 if has_dim else 0.85)


func _add_terrain_batch(parent: Node3D, parts: Array, pigments: Dictionary, idx_num: int) -> void:
	var built := MeshForge.build({"name": "terrain_batch_%d" % idx_num, "parts": parts}, pigments)
	var mi := MeshInstance3D.new()
	mi.name = "TerrainBatch_%d" % idx_num
	mi.mesh = built.mesh
	_apply_paint_materials(mi, false)
	mi.set_instance_shader_parameter("team_color", Vector3(0.3, 0.3, 0.3))
	parent.add_child(mi)


func _apply_paint_materials(mi: MeshInstance3D, with_outline: bool = true) -> void:
	if mi.mesh == null:
		return
	var am := mi.mesh as ArrayMesh
	for i in mi.mesh.get_surface_count():
		var sname: String = am.surface_get_name(i) if am != null else ""
		mi.set_surface_override_material(i, _glass_mat if sname == "glass" else _paint_mat)
	mi.material_overlay = _outline_mat if with_outline else null


# ---------------------------------------------------------------- entities & objects
## Phase 3: checks whether a monster at `cell` is visible to the bound grid's observer.
## Unseen enemies are never drawn and never included in `pieces` (so hover/pick ignores them).
func is_enemy_visible(monster: Dictionary, cell: Vector2i) -> bool:
	if _grid == null or _grid.perception_observer == null:
		return true
	var observer: Character = _grid.perception_observer
	var viewer_pos: Variant = CombatPerception._position(observer, _grid)
	if not (viewer_pos is Vector2i):
		return true
	if CombatPerception.can_locate_target(observer, monster, viewer_pos, cell, _grid):
		return true
	if CombatAction.has_condition(observer, "ethereal") and CombatPerception.can_perceive_target(observer, monster, viewer_pos, cell, _grid):
		return true
	return false


func _current_mini_finish() -> String:
	if Settings != null and "mini_finish" in Settings:
		var f := str(Settings.mini_finish)
		if f in MiniCatalog.FINISH_OPTIONS:
			return f
	return "sundrop_tinted"


func _sync_light_grid_to_minis() -> void:
	var on_val := 1.0 if _light_grid_tex != null else 0.0
	for mat in _mini_materials:
		if mat == null:
			continue
		if _light_grid_tex != null:
			mat.set_shader_parameter("light_grid", _light_grid_tex)
			mat.set_shader_parameter("grid_rect", _light_grid_rect)
		mat.set_shader_parameter("grid_on", on_val)


func _compute_entities_signature() -> String:
	var parts := PackedStringArray()
	parts.append("FIN:%s" % _current_mini_finish())
	if _grid.perception_observer != null:
		var obs_pos: Variant = CombatPerception._position(_grid.perception_observer, _grid)
		parts.append("OBS:%s:%s" % [_grid.perception_observer.character_id, str(obs_pos)])
	for e in _grid.entities:
		var pos: Vector2i = e.get("hex_position", INVALID_CELL)
		if e.has("world_object"):
			var wo: Dictionary = e["world_object"]
			parts.append("O:%d,%d:%s:%s:%s:%s" % [
				pos.x, pos.y,
				str(wo.get("kind", "")),
				str(wo.get("material", "")),
				str(wo.get("size", "")),
				str(wo.get("locked", false)),
			])
		elif e.get("is_player", false) and e.get("character") != null:
			var ch: Character = e["character"]
			var mid := MiniCatalog.resolve_id(ch)
			parts.append("P:%s:%d,%d:%d/%d:%s" % [str(e.get("id", "")), pos.x, pos.y, ch.current_hp, ch.max_hp, mid])
		elif e.has("monster"):
			var m: Dictionary = e["monster"]
			var vis := is_enemy_visible(m, pos)
			parts.append("M:%s:%d,%d:%d/%d:%s" % [str(e.get("id", "")), pos.x, pos.y, int(m.get("current_hp", 1)), int(m.get("max_hp", 1)), str(vis)])
	return "|".join(parts)


func _compute_objects_signature() -> String:
	var parts := PackedStringArray()
	for e in _grid.entities:
		if not e.has("world_object"):
			continue
		var pos: Vector2i = e.get("hex_position", INVALID_CELL)
		var wo: Dictionary = e["world_object"]
		parts.append("%d,%d:%s:%s:%s:%s" % [
			pos.x, pos.y,
			str(wo.get("kind", "")),
			str(wo.get("material", "")),
			str(wo.get("size", "")),
			str(wo.get("locked", false)),
		])
	return "|".join(parts)


func _rebuild_entities_from_grid() -> void:
	# Only rebuild static world objects when an object actually changes (never on actor movement).
	var obj_sig := _compute_objects_signature()
	if obj_sig != _last_objects_sig:
		_last_objects_sig = obj_sig
		_clear_children(_objects_root)
		object_nodes.clear()
		for e in _grid.entities:
			if not e.has("world_object"):
				continue
			var oh: Vector2i = e.get("hex_position", INVALID_CELL)
			if oh != INVALID_CELL:
				_spawn_world_object(oh, e["world_object"])

	# Reuse existing piece nodes in place when (piece_id, model_key) hasn't changed.
	var finish := _current_mini_finish()
	var seen_ids: Dictionary = {}
	pieces.clear()
	_mini_materials.clear()

	for e in _grid.entities:
		var h: Vector2i = e.get("hex_position", INVALID_CELL)
		if h == INVALID_CELL or e.has("world_object"):
			continue
		if e.get("is_player", false) and e.get("character") != null:
			var ch: Character = e["character"]
			var pid := str(e.get("id", ""))
			if pid.is_empty():
				pid = ch.character_id if not ch.character_id.is_empty() else ("player_%d" % pieces.size())
			var dmg := damage_state(ch.current_hp, ch.max_hp)
			var mini_id := MiniCatalog.resolve_id(ch)
			var cache_key := ("sculpt:%s:%s" % [mini_id, finish]) if not mini_id.is_empty() else ("stat:%s:%s" % [ch.race_id, ch.class_id])
			seen_ids[pid] = true
			if _reuse_cached_piece(pid, cache_key, h, 30.0, true, dmg):
				continue
			_evict_cached_piece(pid)
			if not mini_id.is_empty():
				var loaded := MiniCatalog.load_mini(mini_id)
				if not loaded.is_empty():
					_spawn_sculpt_piece(pid, mini_id, loaded, finish, h, 30.0, true, dmg, cache_key)
					continue
			var def := StatSculpt.def_from_character(ch, _item_lookup, _species_lookup)
			_spawn_piece(pid, def, h, PARTY_COLOR, 30.0, true, dmg, cache_key)
		elif e.has("monster"):
			var m: Dictionary = e["monster"]
			if not is_enemy_visible(m, h):
				continue
			var pid := str(e.get("id", ""))
			if pid.is_empty():
				pid = "monster_%d" % pieces.size()
			var max_hp := maxi(1, int(m.get("max_hp", 1)))
			var cur_hp := int(m.get("current_hp", max_hp))
			var dmg := damage_state(cur_hp, max_hp)
			var cache_key := "monster:%s:%s" % [str(m.get("id", m.get("name", ""))), str(m.get("size", "medium"))]
			seen_ids[pid] = true
			if _reuse_cached_piece(pid, cache_key, h, 210.0, false, dmg):
				continue
			_evict_cached_piece(pid)
			_spawn_piece(pid, m, h, FOE_COLOR, 210.0, false, dmg, cache_key)

	# Remove pieces that left the board or became hidden.
	var stale: Array = []
	for pid in _piece_cache.keys():
		if not seen_ids.has(pid):
			stale.append(pid)
	for pid in stale:
		_evict_cached_piece(pid)


func _evict_cached_piece(piece_id: String) -> void:
	if not _piece_cache.has(piece_id):
		return
	var cached: Dictionary = _piece_cache[piece_id]
	var node: Node = cached.get("node")
	if node != null and is_instance_valid(node):
		if node.get_parent() != null:
			node.get_parent().remove_child(node)
		node.queue_free()
	_piece_cache.erase(piece_id)


func _apply_piece_pose(node: Node3D, h: Vector2i, facing_deg: float, scale_val: float, dmg: Dictionary, sculpt_mat: ShaderMaterial = null) -> Vector3:
	var hurt := float(dmg.get("hurt", 0.0))
	var hunch_deg := float(dmg.get("hunch_deg", 0.0))
	var toppled := bool(dmg.get("toppled", false))
	var pos := hex_world(h) + Vector3(0.0, top_y(h), 0.0)
	node.position = pos
	node.rotation = Vector3(0.0, deg_to_rad(facing_deg), 0.0)
	if toppled:
		node.rotation.z = deg_to_rad(86.0)
		node.position.y += 0.14 * scale_val
	elif hunch_deg > 0.0:
		node.rotation.x = deg_to_rad(hunch_deg)
	if sculpt_mat != null:
		sculpt_mat.set_shader_parameter("hurt", hurt)
	elif node is MeshInstance3D:
		(node as MeshInstance3D).set_instance_shader_parameter("hurt", hurt)
		for child in node.get_children():
			if child is MeshInstance3D:
				(child as MeshInstance3D).set_instance_shader_parameter("hurt", hurt)
	return pos


func _reuse_cached_piece(piece_id: String, cache_key: String, h: Vector2i, facing_deg: float, is_player: bool, dmg: Dictionary) -> bool:
	if not _piece_cache.has(piece_id):
		return false
	var cached: Dictionary = _piece_cache[piece_id]
	if str(cached.get("key", "")) != cache_key:
		return false
	var node: Node3D = cached.get("node") as Node3D
	if node == null or not is_instance_valid(node):
		_piece_cache.erase(piece_id)
		return false
	var sculpt_mat: ShaderMaterial = cached.get("sculpt_mat") as ShaderMaterial
	var scale_val := float(cached.get("scale_val", 1.0))
	var pos := _apply_piece_pose(node, h, facing_deg, scale_val, dmg, sculpt_mat)
	if sculpt_mat != null:
		_mini_materials.append(sculpt_mat)
	var hurt := float(dmg.get("hurt", 0.0))
	var hunch_deg := float(dmg.get("hunch_deg", 0.0))
	var toppled := bool(dmg.get("toppled", false))
	pieces.append({
		"id": piece_id,
		"cell": h,
		"node": node,
		"pos": pos,
		"h": float(cached.get("base_h", 0.8)) * (0.35 if toppled else 1.0),
		"r": float(cached.get("base_r", 0.42)),
		"is_player": is_player,
		"recipe": cached.get("recipe", {}),
		"damage_state": str(dmg.get("state", "healthy")),
		"hurt": hurt,
		"hunch_deg": hunch_deg,
		"toppled": toppled,
	})
	return true


func _spawn_sculpt_piece(piece_id: String, mini_id: String, loaded: Dictionary, finish: String, h: Vector2i, facing_deg: float, is_player: bool, dmg: Dictionary, cache_key: String = "") -> void:
	var fit := MiniCatalog.compute_fit(loaded)
	var mat := MiniCatalog.make_material(loaded, finish)
	if mat == null:
		return
	if _light_grid_tex != null:
		mat.set_shader_parameter("light_grid", _light_grid_tex)
		mat.set_shader_parameter("grid_rect", _light_grid_rect)
		mat.set_shader_parameter("grid_on", 1.0)
	_mini_materials.append(mat)

	var root := Node3D.new()
	root.name = "Piece_%s" % (piece_id if not piece_id.is_empty() else str(pieces.size()))
	var plinth_scale := float(fit["base_r"]) / 0.30

	var rim := MeshInstance3D.new()
	rim.name = "PlinthRim"
	rim.mesh = _plinth_rim_mesh
	rim.material_override = _plinth_rim_mat
	rim.scale = Vector3(plinth_scale, 1.0, plinth_scale)
	rim.position = Vector3(0.0, 0.024, 0.0)
	root.add_child(rim)

	var cap := MeshInstance3D.new()
	cap.name = "PlinthCap"
	cap.mesh = _plinth_cap_mesh
	cap.material_override = _plinth_cap_mat
	cap.scale = Vector3(plinth_scale, 1.0, plinth_scale)
	cap.position = Vector3(0.0, 0.050, 0.0)
	root.add_child(cap)

	var fig := MeshInstance3D.new()
	fig.name = "Figure"
	fig.mesh = loaded["mesh"]
	fig.material_override = mat
	var s := float(fit["scale"])
	var off: Vector3 = fit["offset"]
	fig.scale = Vector3(s, s, s)
	fig.position = Vector3(off.x, off.y + 0.052, off.z)
	root.add_child(fig)

	var base_h := float(fit["height"]) + 0.052
	var base_r := maxf(float(fit["base_r"]) + 0.08, 0.36)
	var pos := _apply_piece_pose(root, h, facing_deg, 1.0, dmg, mat)
	_pieces_root.add_child(root)

	var hurt := float(dmg.get("hurt", 0.0))
	var hunch_deg := float(dmg.get("hunch_deg", 0.0))
	var toppled := bool(dmg.get("toppled", false))
	var recipe := {"mini_id": mini_id, "finish": finish}
	if not cache_key.is_empty() and not piece_id.is_empty():
		_piece_cache[piece_id] = {
			"key": cache_key,
			"node": root,
			"sculpt_mat": mat,
			"base_h": base_h,
			"base_r": base_r,
			"scale_val": 1.0,
			"is_sculpt": true,
			"recipe": recipe,
		}
	pieces.append({
		"id": piece_id,
		"cell": h,
		"node": root,
		"pos": pos,
		"h": base_h * (0.35 if toppled else 1.0),
		"r": base_r,
		"is_player": is_player,
		"recipe": recipe,
		"damage_state": str(dmg.get("state", "healthy")),
		"hurt": hurt,
		"hunch_deg": hunch_deg,
		"toppled": toppled,
	})


func _spawn_piece(piece_id: String, def: Dictionary, h: Vector2i, team: Color, facing_deg: float, is_player: bool, dmg: Dictionary, cache_key: String = "") -> void:
	var mi := MeshInstance3D.new()
	mi.name = "Piece_%s" % (piece_id if not piece_id.is_empty() else str(pieces.size()))
	var recipe: Dictionary
	var sculpted := AtelierSculpt.build(def)
	if sculpted.is_empty():
		recipe = StatSculpt.compile(def)
		mi.mesh = MeshForge.build(recipe, StatSculpt.PIGMENTS).mesh
	else:
		# A look.sculpt figure stands on the shared faction base, drawn as a
		# child without an outline. The recipe only carries the scale.
		recipe = {"scale": sculpted.scale, "parts": [], "sculpt": "atelier"}
		mi.mesh = sculpted.figure
		var base := MeshInstance3D.new()
		base.name = "Base"
		base.mesh = sculpted.base
		_apply_paint_materials(base, false)
		base.set_instance_shader_parameter("team_color", Vector3(team.r, team.g, team.b))
		mi.add_child(base)
	_apply_paint_materials(mi, true)
	var hurt := float(dmg.get("hurt", 0.0))
	var hunch_deg := float(dmg.get("hunch_deg", 0.0))
	var toppled := bool(dmg.get("toppled", false))
	var scale_val := float(recipe.get("scale", 1.0))
	mi.set_instance_shader_parameter("team_color", Vector3(team.r, team.g, team.b))
	var pos := _apply_piece_pose(mi, h, facing_deg, scale_val, dmg)
	_pieces_root.add_child(mi)
	var aabb: AABB = mi.mesh.get_aabb() if mi.mesh != null else AABB(Vector3(-0.3, 0, -0.3), Vector3(0.6, 1.0, 0.6))
	var base_h := maxf(aabb.end.y, 0.5)
	var base_r := 0.42 * scale_val
	if not cache_key.is_empty() and not piece_id.is_empty():
		_piece_cache[piece_id] = {
			"key": cache_key,
			"node": mi,
			"sculpt_mat": null,
			"base_h": base_h,
			"base_r": base_r,
			"scale_val": scale_val,
			"is_sculpt": false,
			"recipe": recipe,
		}
	pieces.append({
		"id": piece_id,
		"cell": h,
		"node": mi,
		"pos": pos,
		"h": base_h * (0.35 if toppled else 1.0),
		"r": base_r,
		"is_player": is_player,
		"recipe": recipe,
		"damage_state": str(dmg.get("state", "healthy")),
		"hurt": hurt,
		"hunch_deg": hunch_deg,
		"toppled": toppled,
	})


## Builds a room object recipe from kind, material, and size ONLY (never id or name).
static func object_recipe(obj: Dictionary) -> Dictionary:
	var kind := str(obj.get("kind", "")).to_lower()
	var mat_raw := str(obj.get("material", "")).to_lower()
	var size_str := str(obj.get("size", "medium")).to_lower()
	var sc := float(StatSculpt.SIZE.get(size_str, 1.0))
	var mat := "wood"
	if mat_raw in ["iron", "metal", "steel"]:
		mat = "iron"
	elif mat_raw in ["stone", "rock", "marble"]:
		mat = "pewter"
	elif mat_raw in ["bone", "ivory"]:
		mat = "bone"
	elif mat_raw in ["leather", "cloth", "burlap"]:
		mat = "leather"
	elif mat_raw in ["brass", "gold", "bronze"]:
		mat = "brass"

	var parts: Array = []
	match kind:
		"door":
			var hw := HEX_RADIUS * 0.92 * minf(sc, 1.2)
			var door_h := 0.72 * minf(sc, 1.2)
			parts.append({"op": "slab", "mat": mat, "sides": 4, "outline": [[-hw, -0.05], [hw, -0.05], [hw, 0.05], [-hw, 0.05]], "levels": [[0.0, 1.0], [door_h, 1.0]]})
			parts.append({"op": "slab", "mat": "iron", "sides": 4, "at": [0.0, door_h * 0.24, 0.0], "outline": [[-hw * 1.01, -0.06], [hw * 1.01, -0.06], [hw * 1.01, 0.06], [-hw * 1.01, 0.06]], "levels": [[0.0, 1.0], [0.045, 1.0]]})
			parts.append({"op": "slab", "mat": "iron", "sides": 4, "at": [0.0, door_h * 0.72, 0.0], "outline": [[-hw * 1.01, -0.06], [hw * 1.01, -0.06], [hw * 1.01, 0.06], [-hw * 1.01, 0.06]], "levels": [[0.0, 1.0], [0.045, 1.0]]})
			if bool(obj.get("locked", false)):
				parts.append({"op": "ellipsoid", "mat": "brass", "at": [0.18 * sc, door_h * 0.5, 0.07], "size": [0.045, 0.055, 0.03]})
		"container":
			var s := clampf(sc, 0.6, 1.4)
			parts.append({"op": "slab", "mat": mat, "sides": 4, "outline": [[-0.22 * s, -0.15 * s], [0.22 * s, -0.15 * s], [0.22 * s, 0.15 * s], [-0.22 * s, 0.15 * s]], "levels": [[0.0, 1.0], [0.22 * s, 1.0]]})
			parts.append({"op": "sweep", "mat": mat, "sides": 8, "subdivisions": 1, "flatten": 0.7, "path": [[-0.22 * s, 0.22 * s, 0.0, 0.15 * s], [0.22 * s, 0.22 * s, 0.0, 0.15 * s]]})
			parts.append({"op": "slab", "mat": "brass", "sides": 4, "at": [0.0, 0.12 * s, 0.15 * s], "outline": [[-0.03 * s, -0.01], [0.03 * s, -0.01], [0.03 * s, 0.01], [-0.03 * s, 0.01]], "levels": [[0.0, 1.0], [0.08 * s, 1.0]]})
		"remains":
			var bmat := "bone" if mat_raw.is_empty() else mat
			for i in 4:
				var cx := cos(float(i) * 1.7) * 0.15
				var cz := sin(float(i) * 2.3) * 0.12
				parts.append({"op": "ellipsoid", "mat": bmat, "at": [cx, 0.03, cz], "size": [0.12, 0.03, 0.03], "rot": [0, i * 47, 0], "pivot": [cx, 0.03, cz]})
			parts.append({"op": "ellipsoid", "mat": bmat, "at": [0.05, 0.07, 0.02], "size": [0.07, 0.07, 0.07]})
		"loose":
			var lmat := "leather" if mat_raw.is_empty() else mat
			parts.append({"op": "ellipsoid", "mat": lmat, "at": [0.0, 0.09, 0.0], "size": [0.13, 0.1, 0.12]})
			parts.append({"op": "sweep", "mat": lmat, "sides": 6, "subdivisions": 1, "path": [[0.0, 0.17, 0.0, 0.04], [0.0, 0.23, 0.0, 0.055]]})
		_:
			return {}
	return {"name": "object_%s_%s" % [kind, mat], "scale": sc, "parts": parts}


func _spawn_world_object(h: Vector2i, obj: Dictionary) -> void:
	var recipe := object_recipe(obj)
	if recipe.is_empty():
		return
	var built := MeshForge.build(recipe, StatSculpt.PIGMENTS)
	var mi := MeshInstance3D.new()
	mi.name = "Obj_%s_%d_%d" % [str(obj.get("kind", "item")), h.x, h.y]
	mi.mesh = built.mesh
	_apply_paint_materials(mi, true)
	mi.set_instance_shader_parameter("team_color", Vector3(BRASS_COLOR.r, BRASS_COLOR.g, BRASS_COLOR.b))
	mi.position = hex_world(h) + Vector3(0.0, top_y(h), 0.0)
	if str(obj.get("kind", "")).to_lower() == "door":
		var wall_dir := (hex_world(Vector2i(0, 1)) - hex_world(Vector2i(0, -1))).normalized()
		mi.rotation.y = atan2(-wall_dir.z, wall_dir.x)
	else:
		mi.rotation.y = float(abs(hash(h)) % 360) * 0.017453
	_objects_root.add_child(mi)
	object_nodes.append(mi)


# ---------------------------------------------------------------- highlights, routes, hover, spotlight
func _compute_overlay_signature() -> String:
	var parts := PackedStringArray()
	parts.append("H:%d,%d" % [_hovered_cell.x, _hovered_cell.y])
	parts.append("S:%s" % _grid._active_spotlight_key)
	var hl_keys: Array = _grid._highlighted_hexes.keys()
	hl_keys.sort()
	for k in hl_keys:
		var c: Color = _grid._highlighted_hexes[k]
		parts.append("L:%d,%d:%.2f,%.2f,%.2f,%.2f" % [k.x, k.y, c.r, c.g, c.b, c.a])
	for p in _grid.path_preview:
		if p is Vector2i:
			parts.append("P:%d,%d" % [p.x, p.y])
	return "|".join(parts)


func _rebuild_overlays_from_grid() -> void:
	_clear_children(_overlays_root)
	# 1. Highlighted hexes (movement range, attack targets, spell AoE)
	for h in _grid._highlighted_hexes:
		if not cells.has(h):
			continue
		var col: Color = _grid._highlighted_hexes[h]
		_add_hex_overlay(h, col, 0.90, 0.014)

	# 2. Path preview (brass route beads + destination marker)
	var path: Array = _grid.path_preview
	for i in path.size():
		if not (path[i] is Vector2i):
			continue
		var h: Vector2i = path[i]
		if not cells.has(h):
			continue
		var is_end := (i == path.size() - 1)
		_add_route_marker(h, is_end)

	# 3. Active piece spotlight ring (brass rim around active combatant)
	if not _grid._active_spotlight_key.is_empty():
		for pc in pieces:
			if str(pc.get("id", "")) == _grid._active_spotlight_key:
				_add_ring_overlay(pc.cell, BRASS_COLOR, 0.48, 0.022)
				break

	# 4. Hovered cell outline
	if _hovered_cell != INVALID_CELL and cells.has(_hovered_cell):
		_add_ring_overlay(_hovered_cell, Color(1.0, 0.88, 0.45, 0.9), 0.54, 0.024)


func _add_hex_overlay(h: Vector2i, color: Color, radius_scale: float, lift: float) -> void:
	var mi := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = HEX_RADIUS * radius_scale
	cyl.bottom_radius = HEX_RADIUS * radius_scale
	cyl.height = 0.012
	cyl.radial_segments = 6
	mi.mesh = cyl
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(color.r, color.g, color.b, clampf(color.a * 0.72, 0.22, 0.65))
	mi.material_override = mat
	mi.position = hex_world(h) + Vector3(0.0, top_y(h) + lift, 0.0)
	_overlays_root.add_child(mi)


func _add_route_marker(h: Vector2i, is_end: bool) -> void:
	var mi := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.16 if is_end else 0.095
	cyl.bottom_radius = 0.18 if is_end else 0.105
	cyl.height = 0.024
	cyl.radial_segments = 12
	mi.mesh = cyl
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = BRASS_COLOR if not is_end else Color(1.0, 0.85, 0.35)
	mi.material_override = mat
	mi.position = hex_world(h) + Vector3(0.0, top_y(h) + 0.022, 0.0)
	_overlays_root.add_child(mi)


func _add_ring_overlay(h: Vector2i, color: Color, radius: float, lift: float) -> void:
	var mi := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = radius - 0.035
	torus.outer_radius = radius
	torus.rings = 16
	torus.ring_segments = 6
	mi.mesh = torus
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	mi.material_override = mat
	mi.position = hex_world(h) + Vector3(0.0, top_y(h) + lift, 0.0)
	_overlays_root.add_child(mi)


# ---------------------------------------------------------------- camera framing
func set_camera_angle(pitch_deg: float, viewport_size: Vector2 = Vector2.ZERO, margins: Vector4 = DEFAULT_RAIL_MARGINS) -> void:
	_camera_pitch_deg = clampf(pitch_deg, 25.0, 75.0)
	var vp_size := viewport_size
	if vp_size.x <= 1.0 or vp_size.y <= 1.0:
		vp_size = _last_viewport_size if _last_viewport_size.x > 1.0 else Vector2(1280, 720)
	fit_camera_to_rails(vp_size, _camera_pitch_deg, margins)


## Frames the room into the free rectangle between HUD rails:
## margins = Vector4(left, top, right, bottom) in pixels.
func fit_camera_to_rails(viewport_size: Vector2 = Vector2(1280, 720), pitch_deg: float = -1.0, margins: Vector4 = DEFAULT_RAIL_MARGINS) -> void:
	_ensure_scene()
	if pitch_deg > 0.0:
		_camera_pitch_deg = clampf(pitch_deg, 25.0, 75.0)
	_rail_margins = margins
	var w := maxf(viewport_size.x, 320.0)
	var h := maxf(viewport_size.y, 240.0)
	var free_w := maxf(w - margins.x - margins.z, w * 0.25)
	var free_h := maxf(h - margins.y - margins.w, h * 0.25)

	var ctr := (_room_bounds_min + _room_bounds_max) * 0.5 + _camera_pan
	var span := _room_bounds_max - _room_bounds_min
	var pitch := deg_to_rad(_camera_pitch_deg)
	var tan_half := tan(deg_to_rad(_camera.fov) * 0.5)
	var aspect := w / h

	var room_w := span.x + 1.0
	var room_h := (span.z + 1.0) * sin(pitch) + 1.4 * cos(pitch)
	var fill := 0.88
	var dist_h := (room_w * 0.5) / maxf(tan_half * aspect * (free_w / w) * fill, 0.01)
	var dist_v := (room_h * 0.5) / maxf(tan_half * (free_h / h) * fill, 0.01)
	var dist := maxf(maxf(dist_h, dist_v), 4.5) * _camera_zoom

	var half_v := dist * tan_half
	var half_h := half_v * aspect
	var free_cx := margins.x + free_w * 0.5
	var free_cy := margins.y + free_h * 0.5
	var nx := (free_cx - w * 0.5) / (w * 0.5)
	var ny := (free_cy - h * 0.5) / (h * 0.5)

	var cam_right := Vector3(1.0, 0.0, 0.0)
	var cam_up := Vector3(0.0, cos(pitch), -sin(pitch))
	var target := ctr - cam_right * (nx * half_h) + cam_up * (ny * half_v)
	var eye := target + Vector3(0.0, sin(pitch) * dist, cos(pitch) * dist)

	_camera.h_offset = 0.0
	_camera.v_offset = 0.0
	_camera.look_at_from_position(eye, target, Vector3.UP)


## Projects all tile top centers to screen coordinates and returns their 2D bounding rect.
func get_visible_cell_bounds_2d(viewport_size: Vector2 = Vector2(1280, 720)) -> Rect2:
	_ensure_scene()
	if cells.is_empty():
		return Rect2()
	var lo := Vector2(1e9, 1e9)
	var hi := Vector2(-1e9, -1e9)
	for h in cells:
		var p := hex_world(h) + Vector3(0.0, top_y(h), 0.0)
		var sp := _project_point(p, viewport_size)
		lo = lo.min(sp)
		hi = hi.max(sp)
	return Rect2(lo, hi - lo)


# ---------------------------------------------------------------- picking
## Piece-first, then height-aware cell picking.
## Pass ignore_pieces = true (or hold Alt in-game) to pick a cell covered by a mini.
func pick_at_screen(screen_pos: Vector2, ignore_pieces: bool = false, viewport_size: Vector2 = Vector2.ZERO) -> Dictionary:
	_ensure_scene()
	var ray := _screen_ray(screen_pos, viewport_size)
	var o: Vector3 = ray["origin"]
	var d: Vector3 = ray["dir"]

	if not ignore_pieces:
		var best_piece_t := INF
		var best_piece: Dictionary = {}
		for pc in pieces:
			var hit_t := _ray_cylinder_hit(o, d, pc.pos, float(pc.r), float(pc.h))
			if hit_t > 0.0 and hit_t < best_piece_t:
				best_piece_t = hit_t
				best_piece = pc
		if not best_piece.is_empty():
			return {"cell": best_piece.cell, "hit": true, "kind": "piece", "piece_id": str(best_piece.id)}

	# Height-aware cell picking: test exact top-face plane intersection for every cell,
	# keeping the closest valid hit along the ray.
	var best_cell_t := INF
	var best_cell := INVALID_CELL
	if absf(d.y) > 1e-6:
		for h in cells:
			var yt := top_y(h)
			var t := (yt - o.y) / d.y
			if t <= 0.0 or t >= best_cell_t:
				continue
			var p := o + d * t
			if world_hex(p) == h:
				best_cell_t = t
				best_cell = h

	if best_cell != INVALID_CELL:
		return {"cell": best_cell, "hit": true, "kind": "cell", "piece_id": ""}
	return {"cell": INVALID_CELL, "hit": false, "kind": "none", "piece_id": ""}


func pick_cell(screen_pos: Vector2, ignore_pieces: bool = false, viewport_size: Vector2 = Vector2.ZERO) -> Vector2i:
	var res := pick_at_screen(screen_pos, ignore_pieces, viewport_size)
	return res["cell"] if bool(res["hit"]) else INVALID_CELL


func handle_pointer(screen_pos: Vector2, click: bool, ignore_pieces: bool = false) -> void:
	var res := pick_at_screen(screen_pos, ignore_pieces)
	if not bool(res["hit"]):
		return
	var cell: Vector2i = res["cell"]
	if click:
		if _grid == null or cell in _grid.tiles:
			hex_clicked.emit(cell)
		return
	if cell != _hovered_cell:
		_hovered_cell = cell
		if _grid != null:
			_grid._hovered_hex = cell
		hex_hovered.emit(cell)
		if _grid != null:
			_last_overlay_sig = ""


## Projects a 3D world point to 2D screen coordinates (works both inside a Viewport
## and headlessly with an explicit viewport_size).
func project_world_point(world_pos: Vector3, viewport_size: Vector2 = Vector2.ZERO) -> Vector2:
	_ensure_scene()
	return _project_point(world_pos, viewport_size)


func _project_point(world_pos: Vector3, viewport_size: Vector2) -> Vector2:
	var vp := get_viewport()
	if viewport_size.x <= 1.0 and vp != null and vp.get_visible_rect().size.x > 1.0:
		return _camera.unproject_position(world_pos)
	var size := viewport_size if viewport_size.x > 1.0 else Vector2(1280, 720)
	var local := _camera.global_transform.affine_inverse() * world_pos
	var z := -local.z
	if z <= 0.0001:
		return Vector2(-9999.0, -9999.0)
	var tan_half := tan(deg_to_rad(_camera.fov) * 0.5)
	var aspect := size.x / size.y
	var ndc_x := local.x / (z * tan_half * aspect)
	var ndc_y := local.y / (z * tan_half)
	return Vector2((ndc_x * 0.5 + 0.5) * size.x, (0.5 - ndc_y * 0.5) * size.y)


func _screen_ray(screen_pos: Vector2, viewport_size: Vector2) -> Dictionary:
	var vp := get_viewport()
	if viewport_size.x <= 1.0 and vp != null and vp.get_visible_rect().size.x > 1.0:
		return {
			"origin": _camera.project_ray_origin(screen_pos),
			"dir": _camera.project_ray_normal(screen_pos),
		}
	var size := viewport_size if viewport_size.x > 1.0 else Vector2(1280, 720)
	var ndc_x := (screen_pos.x / size.x) * 2.0 - 1.0
	var ndc_y := 1.0 - (screen_pos.y / size.y) * 2.0
	var tan_half := tan(deg_to_rad(_camera.fov) * 0.5)
	var aspect := size.x / size.y
	var local_dir := Vector3(ndc_x * tan_half * aspect, ndc_y * tan_half, -1.0).normalized()
	var xf := _camera.global_transform
	return {
		"origin": xf.origin,
		"dir": (xf.basis * local_dir).normalized(),
	}


static func _ray_cylinder_hit(o: Vector3, d: Vector3, base: Vector3, radius: float, height: float) -> float:
	var ox := o.x - base.x
	var oz := o.z - base.z
	var a := d.x * d.x + d.z * d.z
	var b := 2.0 * (ox * d.x + oz * d.z)
	var c := ox * ox + oz * oz - radius * radius
	var best_t := INF
	if a > 1e-8:
		var disc := b * b - 4.0 * a * c
		if disc >= 0.0:
			var sq := sqrt(disc)
			var t_candidates: Array[float] = [(-b - sq) / (2.0 * a), (-b + sq) / (2.0 * a)]
			for t: float in t_candidates:
				if t > 0.0 and t < best_t:
					var y: float = o.y + d.y * t
					if y >= base.y and y <= base.y + height:
						best_t = t
	# Also test top cap of cylinder (important for steep top-down camera angles).
	if absf(d.y) > 1e-6:
		var t_cap := (base.y + height - o.y) / d.y
		if t_cap > 0.0 and t_cap < best_t:
			var px := o.x + d.x * t_cap - base.x
			var pz := o.z + d.z * t_cap - base.z
			if px * px + pz * pz <= radius * radius:
				best_t = t_cap
	return best_t if best_t < INF else -1.0


static func _clear_children(node: Node) -> void:
	if node == null:
		return
	for ch in node.get_children():
		ch.queue_free()

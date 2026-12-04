## Living Tabletop MultiMesh Renderer
## Batches hex terrain (with elevation, illumination, and animated surfaces),
## pulsing tactical highlights, and drifting ambient embers/dust into three
## GPU-instanced MultiMeshInstance2D layers uploaded via RenderingServer.
class_name HexMultiMeshRenderer
extends Node2D

const SHADER_PATH := "res://src/hex/hex_tabletop.gdshader"

## Godot 4 MultiMesh 2D buffer stride:
## 8 floats (Transform2D 2x4) + 4 floats (Color RGBA) + 4 floats (Custom RGBA).
const FLOATS_PER_INSTANCE := 16

## Surface animation codes encoded in INSTANCE_CUSTOM.r for terrain pass.
const SURFACE_STANDARD := 0.0
const SURFACE_WATER := 1.0
const SURFACE_LAVA := 2.0
const SURFACE_FOREST := 3.0
const SURFACE_SWAMP_ACID := 4.0
const SURFACE_SNOW := 5.0
const SURFACE_FOG := 6.0

## Highlight styles encoded in INSTANCE_CUSTOM.r for highlight pass.
const HIGHLIGHT_TACTICAL := 0.0
const HIGHLIGHT_HOVER := 1.0
const HIGHLIGHT_ZONE := 2.0

## Ambient particle kinds encoded in INSTANCE_CUSTOM.a for ambient pass.
const AMBIENT_DUST := 0.0
const AMBIENT_EMBER := 1.0
const AMBIENT_SPORE := 2.0

## Illumination brightness factors encoded in INSTANCE_CUSTOM.b.
const ILLUMINATION_BRIGHT := 1.0
const ILLUMINATION_DIM := 0.65
const ILLUMINATION_DARK := 0.32

const MAX_AMBIENT_PARTICLES := 96

var _active := false
var _use_terrain_atlas := false

var _terrain_dirty := true
var _highlights_dirty := true
var _last_terrain_signature := 0
var _last_highlights_signature := 0

var _terrain_upload_count := 0
var _highlights_upload_count := 0
var _ambient_upload_count := 0

var _hex_mesh: ArrayMesh
var _particle_mesh: ArrayMesh

var _terrain_mmi: MultiMeshInstance2D
var _highlights_mmi: MultiMeshInstance2D
var _ambient_mmi: MultiMeshInstance2D

var _terrain_mm: MultiMesh
var _highlights_mm: MultiMesh
var _ambient_mm: MultiMesh

var _terrain_mat: ShaderMaterial
var _highlights_mat: ShaderMaterial
var _ambient_mat: ShaderMaterial


## Returns true when running in headless mode (no GPU / DisplayServer).
static func is_headless() -> bool:
	return DisplayServer.get_name() == "headless"


func _ready() -> void:
	z_index = -1
	show_behind_parent = true
	if is_headless():
		_active = false
		return
	_setup_gpu_layers()


func _exit_tree() -> void:
	_clear_gpu_references()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		_clear_gpu_references()


func _clear_gpu_references() -> void:
	_active = false
	if _terrain_mmi != null and is_instance_valid(_terrain_mmi):
		_terrain_mmi.multimesh = null
		_terrain_mmi.material = null
	if _highlights_mmi != null and is_instance_valid(_highlights_mmi):
		_highlights_mmi.multimesh = null
		_highlights_mmi.material = null
	if _ambient_mmi != null and is_instance_valid(_ambient_mmi):
		_ambient_mmi.multimesh = null
		_ambient_mmi.material = null
	_terrain_mm = null
	_highlights_mm = null
	_ambient_mm = null
	_terrain_mat = null
	_highlights_mat = null
	_ambient_mat = null
	_hex_mesh = null
	_particle_mesh = null


func _setup_gpu_layers() -> void:
	if _active:
		return
	if not ResourceLoader.exists(SHADER_PATH):
		return
	var shader := load(SHADER_PATH) as Shader
	if shader == null:
		return

	_hex_mesh = build_hex_mesh(HexUtils.HEX_SIZE - 1.0)
	_particle_mesh = build_particle_mesh(3.0)

	var terrain_tex := HexArt.get_terrain_texture()
	_use_terrain_atlas = terrain_tex != null

	# Layer 0: Terrain + Elevation + Illumination
	_terrain_mat = ShaderMaterial.new()
	_terrain_mat.shader = shader
	_terrain_mat.set_shader_parameter("layer_mode", 0)
	_terrain_mat.set_shader_parameter("use_terrain_atlas", 1.0 if _use_terrain_atlas else 0.0)
	if _use_terrain_atlas:
		_terrain_mat.set_shader_parameter("terrain_atlas", terrain_tex)

	_terrain_mm = _create_multimesh(_hex_mesh)
	_terrain_mmi = MultiMeshInstance2D.new()
	_terrain_mmi.name = "TerrainMultiMesh"
	_terrain_mmi.multimesh = _terrain_mm
	_terrain_mmi.material = _terrain_mat
	_terrain_mmi.z_index = 0
	add_child(_terrain_mmi)

	# Layer 1: Tactical Highlights & Hover Overlay
	_highlights_mat = ShaderMaterial.new()
	_highlights_mat.shader = shader
	_highlights_mat.set_shader_parameter("layer_mode", 1)

	_highlights_mm = _create_multimesh(_hex_mesh)
	_highlights_mmi = MultiMeshInstance2D.new()
	_highlights_mmi.name = "HighlightsMultiMesh"
	_highlights_mmi.multimesh = _highlights_mm
	_highlights_mmi.material = _highlights_mat
	_highlights_mmi.z_index = 1
	add_child(_highlights_mmi)

	# Layer 2: Ambient Embers / Dust / Spores
	_ambient_mat = ShaderMaterial.new()
	_ambient_mat.shader = shader
	_ambient_mat.set_shader_parameter("layer_mode", 2)

	_ambient_mm = _create_multimesh(_particle_mesh)
	_ambient_mmi = MultiMeshInstance2D.new()
	_ambient_mmi.name = "AmbientMultiMesh"
	_ambient_mmi.multimesh = _ambient_mm
	_ambient_mmi.material = _ambient_mat
	_ambient_mmi.z_index = 2
	add_child(_ambient_mmi)

	_active = true
	_terrain_dirty = true
	_highlights_dirty = true


static func _create_multimesh(mesh: ArrayMesh) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_2D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = 0
	return mm


## Returns true when GPU MultiMesh layers are initialized and rendering.
func is_active() -> bool:
	return _active


func is_terrain_dirty() -> bool:
	return _terrain_dirty


func is_highlights_dirty() -> bool:
	return _highlights_dirty


func get_terrain_upload_count() -> int:
	return _terrain_upload_count


func get_highlights_upload_count() -> int:
	return _highlights_upload_count


func get_ambient_upload_count() -> int:
	return _ambient_upload_count


func mark_terrain_dirty() -> void:
	_terrain_dirty = true


func mark_highlights_dirty() -> void:
	_highlights_dirty = true


func mark_all_dirty() -> void:
	_terrain_dirty = true
	_highlights_dirty = true


## Detects mutations performed outside HexGrid mutators (e.g. CombatPerception.configure_ambient_light
## or direct tile.custom_properties edits followed by grid.queue_redraw()).
func check_external_mutations(grid: HexGrid) -> void:
	if grid == null:
		return
	var terrain_sig := compute_terrain_signature(grid)
	if terrain_sig != _last_terrain_signature:
		_terrain_dirty = true
	var highlights_sig := compute_highlights_signature(grid)
	if highlights_sig != _last_highlights_signature:
		_highlights_dirty = true


## Uploads dirty buffers to RenderingServer. Does nothing when clean.
## Returns true if any buffer was rebuilt/uploaded.
func sync_if_dirty(grid: HexGrid) -> bool:
	if grid == null:
		return false
	if not _terrain_dirty and not _highlights_dirty:
		return false

	var did_sync := false
	if _terrain_dirty:
		_terrain_dirty = false
		_last_terrain_signature = compute_terrain_signature(grid)
		var terrain_buf := pack_terrain_buffer(grid, _use_terrain_atlas)
		var ambient_buf := pack_ambient_buffer(grid)
		if _active:
			_upload_buffer(_terrain_mm, terrain_buf)
			_upload_buffer(_ambient_mm, ambient_buf)
		_terrain_upload_count += 1
		_ambient_upload_count += 1
		did_sync = true

	if _highlights_dirty:
		_highlights_dirty = false
		_last_highlights_signature = compute_highlights_signature(grid)
		var highlights_buf := pack_highlights_buffer(grid)
		if _active:
			_upload_buffer(_highlights_mm, highlights_buf)
		_highlights_upload_count += 1
		did_sync = true

	return did_sync


static func _upload_buffer(mm: MultiMesh, buffer: PackedFloat32Array) -> void:
	if mm == null:
		return
	var count := buffer.size() / FLOATS_PER_INSTANCE
	if mm.instance_count != count:
		mm.instance_count = count
	if count > 0:
		RenderingServer.multimesh_set_buffer(mm.get_rid(), buffer)


## Build a reusable procedural pointy-top hex ArrayMesh (fan of 6 triangles).
## Vertex UVs map local hex coordinates [-1, 1] -> [0, 1] so the shader computes
## exact hexagonal edge distance, bevels, and 3x3 atlas UVs.
static func build_hex_mesh(radius: float = HexUtils.HEX_SIZE - 1.0) -> ArrayMesh:
	var vertices := PackedVector2Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()

	vertices.resize(7)
	uvs.resize(7)
	vertices[0] = Vector2.ZERO
	uvs[0] = Vector2(0.5, 0.5)

	for i in 6:
		var angle := deg_to_rad(60.0 * float(i) - 30.0)
		var dir := Vector2(cos(angle), sin(angle))
		vertices[i + 1] = dir * radius
		uvs[i + 1] = Vector2(0.5, 0.5) + dir * 0.5

	indices.resize(18)
	for i in 6:
		var base := i * 3
		indices[base] = 0
		indices[base + 1] = i + 1
		indices[base + 2] = ((i + 1) % 6) + 1

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices

	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## Build a tiny 2-triangle quad ArrayMesh for ambient ember/dust particles.
static func build_particle_mesh(radius: float = 3.0) -> ArrayMesh:
	var vertices := PackedVector2Array([
		Vector2(-radius, -radius),
		Vector2(radius, -radius),
		Vector2(radius, radius),
		Vector2(-radius, radius),
	])
	var uvs := PackedVector2Array([
		Vector2(0.0, 0.0),
		Vector2(1.0, 0.0),
		Vector2(1.0, 1.0),
		Vector2(0.0, 1.0),
	])
	var indices := PackedInt32Array([0, 1, 2, 0, 2, 3])

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices

	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## Map a HexTile's terrain and surface custom property to a shader animation code.
static func surface_code_for_tile(tile: HexTile) -> float:
	if not tile.is_revealed:
		return SURFACE_FOG
	var surface := str(tile.custom_properties.get("surface", "ground")).to_lower()
	match surface:
		"lava":
			return SURFACE_LAVA
		"acid":
			return SURFACE_SWAMP_ACID
		"snow":
			return SURFACE_SNOW
		"water":
			return SURFACE_WATER
	match tile.terrain:
		HexTile.TerrainType.WATER:
			return SURFACE_WATER
		HexTile.TerrainType.FOREST:
			return SURFACE_FOREST
		HexTile.TerrainType.SWAMP:
			return SURFACE_SWAMP_ACID
		_:
			return SURFACE_STANDARD


## Resolve smooth illumination factor [0.32..1.0] for a tile via CombatPerception.
static func illumination_factor_for_tile(grid: HexGrid, tile: HexTile) -> float:
	if not tile.is_revealed:
		return ILLUMINATION_BRIGHT
	var ambient := str(tile.custom_properties.get("ambient_illumination", "bright"))
	if ambient == "bright":
		return ILLUMINATION_BRIGHT
	var level := CombatPerception.illumination_level_at(grid, tile.coord)
	if level == "dark":
		return ILLUMINATION_DARK
	if level == "dim":
		return ILLUMINATION_DIM
	return ILLUMINATION_BRIGHT


## Encode INSTANCE_CUSTOM for a terrain tile:
##   r = surface animation code
##   g = normalized elevation [-1.0, 1.0] (elevation_feet / 30.0)
##   b = illumination factor [0.32, 0.65, 1.0]
##   a = 3x3 terrain atlas cell index (0..8), or -1.0 for solid/fog
static func encode_terrain_custom(grid: HexGrid, tile: HexTile, use_atlas: bool = true) -> Color:
	var surface_code := surface_code_for_tile(tile)
	var elevation_feet := int(tile.custom_properties.get("elevation_feet", 0))
	var elevation_norm := clampf(float(elevation_feet) / 30.0, -1.0, 1.0)
	var illumination := illumination_factor_for_tile(grid, tile)

	var atlas_cell := -1.0
	var is_blocked := bool(tile.custom_properties.get("blocks_movement", false))
	if use_atlas and tile.is_revealed and not is_blocked:
		var cell: Vector2i = HexArt.TERRAIN_CELLS.get(tile.terrain, Vector2i(0, 0))
		atlas_cell = float(cell.y * 3 + cell.x)

	return Color(surface_code, elevation_norm, illumination, atlas_cell)


## Encode instance COLOR for a terrain tile.
static func encode_terrain_color(tile: HexTile, use_atlas: bool = true) -> Color:
	if not tile.is_revealed:
		return Color(0.08, 0.08, 0.10, 0.95)
	if bool(tile.custom_properties.get("blocks_movement", false)):
		return Color(0.21, 0.22, 0.25, 1.0)

	var base_color := Color.WHITE if use_atlas else tile.get_color()
	var surface := str(tile.custom_properties.get("surface", "ground"))
	if HexGrid.SURFACE_TINTS.has(surface):
		var tint: Color = HexGrid.SURFACE_TINTS[surface]
		base_color = base_color.lerp(Color(tint.r, tint.g, tint.b, 1.0), tint.a)
	return base_color


## Pack all HexGrid tiles into a flat PackedFloat32Array for RenderingServer.multimesh_set_buffer().
static func pack_terrain_buffer(grid: HexGrid, use_atlas: bool = true) -> PackedFloat32Array:
	var count := grid.tiles.size()
	var buf := PackedFloat32Array()
	if count == 0:
		return buf
	buf.resize(count * FLOATS_PER_INSTANCE)
	var idx := 0
	for coord in grid.tiles:
		var tile: HexTile = grid.tiles[coord]
		var center := HexUtils.hex_to_pixel(coord)
		var color := encode_terrain_color(tile, use_atlas)
		var custom := encode_terrain_custom(grid, tile, use_atlas)
		_write_instance(buf, idx * FLOATS_PER_INSTANCE, center, 1.0, 1.0, color, custom)
		idx += 1
	return buf


## Pack all tactical highlights, terrain zones, ground hazards, and hover ring into a flat buffer.
static func pack_highlights_buffer(grid: HexGrid) -> PackedFloat32Array:
	var entries: Array[Dictionary] = []

	# 1. Ground hazard tints
	for coord in grid.tiles:
		var tint: Color = grid.tiles[coord].custom_properties.get("ground_hazard_tint", Color.TRANSPARENT)
		if tint.a > 0.0:
			entries.append({
				"coord": coord,
				"color": tint,
				"custom": Color(HIGHLIGHT_ZONE, 1.6, 0.08, 0.24),
			})

	# 2. Difficult terrain zones
	for coord in grid._difficult_terrain_hexes():
		if coord in grid.tiles:
			entries.append({
				"coord": coord,
				"color": Color(0.55, 0.38, 0.72, 0.85),
				"custom": Color(HIGHLIGHT_ZONE, 1.3, 0.07, 0.22),
			})

	# 3. Movement cost override zones (e.g. Plant Growth)
	for coord in grid._movement_cost_override_hexes():
		if coord in grid.tiles:
			entries.append({
				"coord": coord,
				"color": Color(0.28, 0.62, 0.34, 0.85),
				"custom": Color(HIGHLIGHT_ZONE, 1.3, 0.07, 0.22),
			})

	# 4. Tactical highlights (movement range, attack range, AoE, path preview)
	for coord in grid._highlighted_hexes:
		var color: Color = grid._highlighted_hexes[coord]
		entries.append({
			"coord": coord,
			"color": color,
			"custom": Color(HIGHLIGHT_TACTICAL, 2.4, 0.09, 0.22),
		})

	# 5. Hover outline ring
	if grid._hovered_hex in grid.tiles:
		entries.append({
			"coord": grid._hovered_hex,
			"color": grid.hover_color,
			"custom": Color(HIGHLIGHT_HOVER, 3.6, 0.10, 0.06),
		})

	var buf := PackedFloat32Array()
	if entries.is_empty():
		return buf
	buf.resize(entries.size() * FLOATS_PER_INSTANCE)
	for i in entries.size():
		var e: Dictionary = entries[i]
		var center := HexUtils.hex_to_pixel(e["coord"])
		_write_instance(buf, i * FLOATS_PER_INSTANCE, center, 1.0, 1.0, e["color"], e["custom"])
	return buf


## Pack subtle drifting ambient embers/dust/spores over revealed tiles.
static func pack_ambient_buffer(grid: HexGrid) -> PackedFloat32Array:
	var particles: Array[Dictionary] = []
	for coord in grid.tiles:
		if particles.size() >= MAX_AMBIENT_PARTICLES:
			break
		var tile: HexTile = grid.tiles[coord]
		if not tile.is_revealed:
			continue
		var surface_code := surface_code_for_tile(tile)
		var seed_val := _coord_hash(coord)
		if surface_code == SURFACE_LAVA:
			# Rising warm embers over lava tiles.
			for j in 2:
				if particles.size() >= MAX_AMBIENT_PARTICLES:
					break
				var p_seed := fmod(seed_val + float(j) * 0.37, 1.0)
				particles.append({
					"pos": HexUtils.hex_to_pixel(coord),
					"scale": 0.9 + p_seed * 0.6,
					"color": Color(1.0, 0.56 + p_seed * 0.28, 0.14, 0.82),
					"custom": Color(p_seed, 1.2 + p_seed * 0.8, 16.0, AMBIENT_EMBER),
				})
		elif surface_code == SURFACE_FOREST or surface_code == SURFACE_SWAMP_ACID:
			# Soft fireflies / spores on ~40% of forest/swamp tiles.
			if seed_val < 0.42:
				var is_acid := surface_code == SURFACE_SWAMP_ACID
				var col := Color(0.62, 0.92, 0.34, 0.55) if is_acid else Color(0.85, 0.96, 0.58, 0.48)
				particles.append({
					"pos": HexUtils.hex_to_pixel(coord),
					"scale": 0.75 + seed_val * 0.5,
					"color": col,
					"custom": Color(seed_val, 0.65 + seed_val * 0.45, 14.0, AMBIENT_SPORE),
				})
		elif seed_val < 0.16:
			# Faint tabletop dust motes on ~16% of other revealed tiles.
			particles.append({
				"pos": HexUtils.hex_to_pixel(coord),
				"scale": 0.65 + seed_val * 0.4,
				"color": Color(0.92, 0.88, 0.76, 0.22),
				"custom": Color(seed_val, 0.4 + seed_val * 0.3, 18.0, AMBIENT_DUST),
			})

	var buf := PackedFloat32Array()
	if particles.is_empty():
		return buf
	buf.resize(particles.size() * FLOATS_PER_INSTANCE)
	for i in particles.size():
		var p: Dictionary = particles[i]
		var s: float = p["scale"]
		_write_instance(buf, i * FLOATS_PER_INSTANCE, p["pos"], s, s, p["color"], p["custom"])
	return buf


static func _write_instance(
	buf: PackedFloat32Array,
	offset: int,
	pos: Vector2,
	scale_x: float,
	scale_y: float,
	color: Color,
	custom: Color
) -> void:
	# Transform2D (2x4 row-major): [xx, yx, 0, tx, xy, yy, 0, ty]
	buf[offset + 0] = scale_x
	buf[offset + 1] = 0.0
	buf[offset + 2] = 0.0
	buf[offset + 3] = pos.x
	buf[offset + 4] = 0.0
	buf[offset + 5] = scale_y
	buf[offset + 6] = 0.0
	buf[offset + 7] = pos.y
	# Color RGBA
	buf[offset + 8] = color.r
	buf[offset + 9] = color.g
	buf[offset + 10] = color.b
	buf[offset + 11] = color.a
	# Custom RGBA
	buf[offset + 12] = custom.r
	buf[offset + 13] = custom.g
	buf[offset + 14] = custom.b
	buf[offset + 15] = custom.a


static func _coord_hash(coord: Vector2i) -> float:
	var h := float((coord.x * 73856093) ^ (coord.y * 19349663))
	return absf(fmod(sin(h * 0.0001) * 43758.5453, 1.0))


## Fast integer fingerprint for terrain/illumination state so external edits
## (like CombatPerception.configure_ambient_light) are never missed.
static func compute_terrain_signature(grid: HexGrid) -> int:
	var h: int = grid.tiles.size() * 31 + grid.entities.size() * 17
	for coord in grid.tiles:
		var c: Vector2i = coord
		var tile: HexTile = grid.tiles[c]
		var tile_h: int = (c.x * 73856093) ^ (c.y * 19349663)
		tile_h ^= int(tile.terrain) * 131
		tile_h ^= (1 if tile.is_revealed else 0) * 997
		tile_h ^= int(tile.custom_properties.get("elevation_feet", 0)) * 37
		tile_h ^= (1 if bool(tile.custom_properties.get("blocks_movement", false)) else 0) * 541
		tile_h ^= str(tile.custom_properties.get("surface", "ground")).hash()
		tile_h ^= str(tile.custom_properties.get("ambient_illumination", "bright")).hash()
		h = (h * 33) ^ tile_h
	# Include light-emitting entity positions/radii so moving a torch updates illumination.
	for entity in grid.entities:
		var br: int = int(entity.get("bright_light_radius_hexes", 0))
		var dr: int = int(entity.get("dim_light_radius_hexes", 0))
		if br > 0 or dr > 0:
			var pos: Vector2i = entity.get("hex_position", Vector2i.ZERO)
			h = (h * 33) ^ ((pos.x * 911) ^ (pos.y * 353) ^ (br * 19) ^ (dr * 7))
	return h


## Fast integer fingerprint for highlight/zone/hazard/hover state.
static func compute_highlights_signature(grid: HexGrid) -> int:
	var h: int = grid._highlighted_hexes.size() * 31
	h ^= (grid._hovered_hex.x * 73856093) ^ (grid._hovered_hex.y * 19349663)
	h ^= grid.difficult_terrain_sources.size() * 193
	h ^= grid.movement_cost_override_sources.size() * 389
	for coord in grid._highlighted_hexes:
		var c: Vector2i = coord
		var col: Color = grid._highlighted_hexes[c]
		h = (h * 33) ^ ((c.x * 89) ^ (c.y * 47) ^ col.to_rgba32())
	for coord in grid.tiles:
		var c: Vector2i = coord
		var tint: Color = grid.tiles[c].custom_properties.get("ground_hazard_tint", Color.TRANSPARENT)
		if tint.a > 0.0:
			h = (h * 33) ^ ((c.x * 137) ^ (c.y * 61) ^ tint.to_rgba32())
	return h

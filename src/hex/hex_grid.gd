## Hex Grid
## Manages the grid of hex tiles, providing access by coordinate, rendering,
## and integration with HexUtils for pathfinding and queries.
class_name HexGrid
extends Node2D

const SURFACE_LABELS := {"acid": "ACID", "mud": "MUD", "snow": "SNOW", "quicksand": "QUICK", "lava": "LAVA"}
const SURFACE_TINTS := {
	"acid": Color(0.55, 0.82, 0.24, 0.58),
	"mud": Color(0.36, 0.27, 0.17, 0.62),
	"snow": Color(0.69, 0.84, 0.91, 0.65),
	"quicksand": Color(0.80, 0.62, 0.33, 0.64),
	"lava": Color(0.92, 0.24, 0.08, 0.68),
}

## Emitted when a hex tile is clicked.
signal hex_clicked(coord: Vector2i)

## Emitted when the mouse hovers over a new hex.
signal hex_hovered(coord: Vector2i)

## All tiles in the grid, keyed by axial coordinate.
var tiles: Dictionary = {}  # Dictionary[Vector2i, HexTile]

## Currently highlighted hexes (for movement range, attack range, etc.)
var _highlighted_hexes: Dictionary = {}  # Dictionary[Vector2i, Color]

## The hex the mouse is currently hovering over.
var _hovered_hex: Vector2i = Vector2i(99999, 99999)

## Outline color for the hovered hex.
var hover_color := Color(1.0, 0.85, 0.4, 0.85)

## Width of hex outlines.
var outline_width := 2.0

## Entities currently on the grid (players, monsters) to be drawn.
## Each is a Dictionary: {"hex_position": Vector2i, "color": Color, "is_player": bool}
var entities: Array[Dictionary] = []
var selected_object_id := ""

## Encounter-local perception state, keyed by exact source / observer identity.
var obscurement_sources: Dictionary = {}
var observer_locations: Dictionary = {}
var perception_participants: Array[Dictionary] = []
## Live creature records, including undiscovered monsters (render visibility is irrelevant).
var cover_participants: Array = []
var cover_plane := "material"
var remote_sensor_room_key := ""
var perception_observer: Character

## Source-keyed areas that add one movement point to each affected hex.
var difficult_terrain_sources: Dictionary = {}

## Source-keyed absolute movement costs for effects such as Plant Growth.
var movement_cost_override_sources: Dictionary = {}

var _cached_shell: VttShell
var _cached_shell_parent: Node
var _shell_looked_up := false
var _multimesh_renderer: HexMultiMeshRenderer

## Purely visual presentation overlays (never mutate rule-state `entities`).
var _visual_positions: Dictionary = {}  # entity_key -> Vector2
var _visual_offsets: Dictionary = {}    # entity_key -> Vector2
var _visual_scales: Dictionary = {}     # entity_key -> Vector2
var _flash_states: Dictionary = {}      # entity_key -> {color, time, duration}
var _dust_rings: Array[Dictionary] = [] # [{pos, time, duration}]
var _trailing_hp: Dictionary = {}       # entity_key -> float
var _active_spotlight_key: String = ""
var _anim_time: float = 0.0
var _active_animations: int = 0

## Tactile path preview and hover badge overlays.
var path_preview: Array = []
var _hover_badge_hex: Vector2i = Vector2i(99999, 99999)
var _hover_badge_text: String = ""
var _hover_badge_accent: Color = Color(0.95, 0.85, 0.55)

## Overworld table map: terrain is drawn by the ink map underneath, so the grid
## only draws highlights, path previews and the entities not shown as 3D minis.
var paper_mode := false
var paper_hidden_entity_ids: Array[String] = []


func _ready() -> void:
	# Ensure we receive input events
	set_process_input(true)
	_ensure_multimesh_renderer()


func _exit_tree() -> void:
	_multimesh_renderer = null


func _process(delta: float) -> void:
	var needs_redraw := _active_animations > 0
	var instant := TabletopPacing.is_instant()

	if not _flash_states.is_empty():
		var expired_flashes: Array[String] = []
		for key in _flash_states:
			var state: Dictionary = _flash_states[key]
			state["time"] = float(state.get("time", 0.0)) + delta
			if float(state["time"]) >= float(state.get("duration", 0.22)):
				expired_flashes.append(str(key))
		for key in expired_flashes:
			_flash_states.erase(key)
		needs_redraw = true

	if not _dust_rings.is_empty():
		var kept_rings: Array[Dictionary] = []
		for ring in _dust_rings:
			ring["time"] = float(ring.get("time", 0.0)) + delta
			if float(ring["time"]) < float(ring.get("duration", 0.24)):
				kept_rings.append(ring)
		_dust_rings = kept_rings
		needs_redraw = true

	if not _active_spotlight_key.is_empty() and not instant:
		_anim_time += delta
		needs_redraw = true

	if not entities.is_empty():
		var pace := maxf(TabletopPacing.pace_scale(), 0.1)
		for entity in entities:
			if entity.has("world_object"):
				continue
			var hp := _entity_hp(entity)
			if hp.y <= 0 or hp.x < 0:
				continue
			var key := _entity_visual_key(entity)
			if key.is_empty():
				continue
			var hp_f := float(hp.x)
			if instant or not _trailing_hp.has(key):
				_trailing_hp[key] = hp_f
				continue
			var trail_f := float(_trailing_hp[key])
			if hp_f >= trail_f:
				if trail_f != hp_f:
					_trailing_hp[key] = hp_f
					needs_redraw = true
			else:
				var rate := maxf((trail_f - hp_f) / (0.40 * pace) * 2.2, float(hp.y) * 0.35 / pace)
				var next_trail := move_toward(trail_f, hp_f, rate * delta)
				if next_trail != trail_f:
					_trailing_hp[key] = next_trail
					needs_redraw = true

	if needs_redraw:
		queue_redraw()


func _ensure_multimesh_renderer() -> void:
	if _multimesh_renderer != null and is_instance_valid(_multimesh_renderer):
		return
	var renderer := HexMultiMeshRenderer.new()
	renderer.name = "HexMultiMeshRenderer"
	renderer.z_index = -1
	renderer.show_behind_parent = true
	add_child(renderer)
	_multimesh_renderer = renderer


func get_multimesh_renderer() -> HexMultiMeshRenderer:
	return _multimesh_renderer


func mark_terrain_dirty() -> void:
	if _multimesh_renderer != null and is_instance_valid(_multimesh_renderer):
		_multimesh_renderer.mark_terrain_dirty()


func mark_highlights_dirty() -> void:
	if _multimesh_renderer != null and is_instance_valid(_multimesh_renderer):
		_multimesh_renderer.mark_highlights_dirty()


func _get_vtt_shell() -> VttShell:
	var parent := get_parent()
	if parent == null:
		_cached_shell = null
		_cached_shell_parent = null
		_shell_looked_up = false
		return null
	if not _shell_looked_up or _cached_shell_parent != parent or (_cached_shell != null and not is_instance_valid(_cached_shell)):
		_cached_shell_parent = parent
		_cached_shell = parent.find_child("Root", true, false) as VttShell
		_shell_looked_up = true
	return _cached_shell


func _unhandled_input(event: InputEvent) -> void:
	if not is_processing_input() or ModalSurface.blocks_world():
		return
	var shell := _get_vtt_shell()
	if shell != null and not shell.allows_world_point(get_viewport().get_mouse_position()):
		return
	if event is InputEventMouseMotion:
		handle_pointer(get_local_mouse_position(), false)
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			handle_pointer(get_local_mouse_position(), true)


## Hover (click = false) or left-click (click = true) at a grid-local position.
## Used by mouse input here and by views that project the grid elsewhere.
func handle_pointer(local_pos: Vector2, click: bool) -> void:
	if not is_processing_input() or ModalSurface.blocks_world():
		return
	var hex_coord := HexUtils.pixel_to_hex(local_pos)
	if click:
		if hex_coord in tiles:
			hex_clicked.emit(hex_coord)
		return
	if hex_coord != _hovered_hex:
		_hovered_hex = hex_coord
		hex_hovered.emit(hex_coord)
		mark_highlights_dirty()
		queue_redraw()


## Switch to the table map: drop the atlas/multimesh terrain and draw only overlays.
func enable_paper_mode(hidden_entity_ids: Array[String]) -> void:
	paper_mode = true
	paper_hidden_entity_ids = hidden_entity_ids
	if _multimesh_renderer != null and is_instance_valid(_multimesh_renderer):
		_multimesh_renderer.queue_free()
	_multimesh_renderer = null
	queue_redraw()


## Board-pixel position of an entity, including in-progress move animation.
func entity_pixel(entity_key: String) -> Variant:
	return _find_entity_pixel(entity_key)


func _paper_highlight(points: PackedVector2Array, color: Color) -> void:
	draw_colored_polygon(points, Color(color.r, color.g, color.b, 0.09))
	var ink := Color(color.r * 0.45, color.g * 0.45, color.b * 0.45, 0.7)
	for i in 6:
		draw_line(points[i], points[(i + 1) % 6], ink, 0.6, true)


func _draw() -> void:
	var use_multimesh := _multimesh_renderer != null and is_instance_valid(_multimesh_renderer) and _multimesh_renderer.is_active()
	if use_multimesh:
		_multimesh_renderer.check_external_mutations(self)
		_multimesh_renderer.sync_if_dirty(self)

	# Draw all tiles (or labels only when HexMultiMeshRenderer handles terrain/elevation/illumination)
	for coord in tiles:
		var tile: HexTile = tiles[coord]
		var center := HexUtils.hex_to_pixel(coord)
		var surface := str(tile.custom_properties.get("surface", "ground"))
		if not use_multimesh and not paper_mode:
			var points := _get_hex_points(center, HexUtils.HEX_SIZE - 1.0)
			if not HexArt.draw_tile(self, center, HexUtils.HEX_SIZE - 1.0, tile, points):
				_draw_hex_filled(center, HexUtils.HEX_SIZE - 1.0, tile.get_color(), tile.is_revealed)
			if tile.is_revealed and SURFACE_LABELS.has(surface):
				draw_colored_polygon(points, SURFACE_TINTS[surface])
			if bool(tile.custom_properties.get("blocks_movement", false)):
				draw_colored_polygon(points, Color(0.21, 0.22, 0.25))
			if str(tile.custom_properties.get("ambient_illumination", "bright")) == "dark":
				var illumination := CombatPerception.illumination_level_at(self, coord)
				var darkness_alpha := 0.62 if illumination == "dark" else 0.2 if illumination == "dim" else 0.0
				if darkness_alpha > 0.0:
					draw_colored_polygon(points, Color(0.015, 0.02, 0.045, darkness_alpha))
		if tile.is_revealed and SURFACE_LABELS.has(surface):
			var surface_text := str(SURFACE_LABELS[surface])
			var surface_font := ThemeDB.fallback_font
			var surface_size := surface_font.get_string_size(surface_text, HORIZONTAL_ALIGNMENT_CENTER, -1, 9)
			draw_string(surface_font, center + Vector2(-surface_size.x / 2.0, 3.0), surface_text, HORIZONTAL_ALIGNMENT_CENTER, -1, 9, Color(0.08, 0.07, 0.05))
		var elevation := int(tile.custom_properties.get("elevation_feet", 0))
		if elevation != 0 and tile.is_revealed:
			var elevation_text := "%+d ft" % elevation
			var elevation_font := ThemeDB.fallback_font
			var elevation_size := elevation_font.get_string_size(elevation_text, HORIZONTAL_ALIGNMENT_CENTER, -1, 10)
			draw_string(elevation_font, center + Vector2(-elevation_size.x / 2.0, 22.0), elevation_text, HORIZONTAL_ALIGNMENT_CENTER, -1, 10, Color(0.96, 0.91, 0.72))
		if tile.custom_properties.has("wall_height_feet") and tile.is_revealed:
			var wall_text := "%s %d ft" % [str(tile.custom_properties.get("wall_material", "stone")).capitalize(), int(tile.custom_properties["wall_height_feet"])]
			var wall_font := ThemeDB.fallback_font
			var wall_size := wall_font.get_string_size(wall_text, HORIZONTAL_ALIGNMENT_CENTER, -1, 9)
			draw_string(wall_font, center + Vector2(-wall_size.x / 2.0, -16.0), wall_text, HORIZONTAL_ALIGNMENT_CENTER, -1, 9, Color(0.8, 0.83, 0.88))
		# Draw location name if present
		if tile.is_revealed and not tile.location_name.is_empty():
			# Name rendering is handled by Label nodes; this is just the hex shape
			pass

	if not use_multimesh:
		for coord in tiles:
			var tint: Color = tiles[coord].custom_properties.get("ground_hazard_tint", Color.TRANSPARENT)
			if tint.a == 0.0: continue
			var center := HexUtils.hex_to_pixel(coord)
			var points := _get_hex_points(center, HexUtils.HEX_SIZE - 1.0)
			HexArt.draw_highlight(self, center, HexUtils.HEX_SIZE - 1.0, tint, 1.5, points)

		# Draw highlights (movement range, attack range, etc.)
		for coord in _difficult_terrain_hexes():
			if coord in tiles:
				var center := HexUtils.hex_to_pixel(coord)
				var points := _get_hex_points(center, HexUtils.HEX_SIZE - 1.0)
				HexArt.draw_highlight(self, center, HexUtils.HEX_SIZE - 1.0, Color(0.55, 0.38, 0.72, 0.38), 1.5, points)
		for coord in _movement_cost_override_hexes():
			if coord in tiles:
				var center := HexUtils.hex_to_pixel(coord)
				var points := _get_hex_points(center, HexUtils.HEX_SIZE - 1.0)
				HexArt.draw_highlight(self, center, HexUtils.HEX_SIZE - 1.0, Color(0.28, 0.62, 0.34, 0.38), 1.5, points)
		for coord in _highlighted_hexes:
			var center := HexUtils.hex_to_pixel(coord)
			var color: Color = _highlighted_hexes[coord]
			var points := _get_hex_points(center, HexUtils.HEX_SIZE - 1.0)
			if paper_mode:
				# Blank paper must stay blank: no highlight hints at unexplored hexes.
				if coord in tiles and tiles[coord].is_revealed:
					_paper_highlight(points, color)
			else:
				HexArt.draw_highlight(self, center, HexUtils.HEX_SIZE - 1.0, color, outline_width + 1.0, points)

		# Draw hover outline
		if _hovered_hex in tiles and (not paper_mode or tiles[_hovered_hex].is_revealed):
			var center := HexUtils.hex_to_pixel(_hovered_hex)
			_draw_hex_outline(center, HexUtils.HEX_SIZE - 1.0, hover_color, outline_width)

	# Draw dashed / stepping-stone move path preview beneath tokens
	_draw_path_preview_overlay()

	# Draw expanding landing dust rings beneath tokens
	for ring in _dust_rings:
		var dur := maxf(float(ring.get("duration", 0.24)), 0.01)
		var t := clampf(float(ring.get("time", 0.0)) / dur, 0.0, 1.0)
		var r_pos: Vector2 = ring.get("pos", Vector2.ZERO)
		var radius := lerpf(6.0, 18.0, t)
		var alpha := (1.0 - t) * 0.42
		draw_arc(r_pos, radius, 0.0, TAU, 20, Color(0.88, 0.82, 0.68, alpha), 1.6)

	# Draw entities
	# Objects always precede tokens, regardless of insertion order. Keep their
	# outer edge visible when an actor occupies the same space.
	# Collect actor entities per hex coordinate to detect shared spaces
	var actors_by_coord: Dictionary = {}
	for entity in entities:
		if entity.has("world_object"):
			continue
		var coord: Vector2i = entity.get("hex_position", Vector2i.ZERO)
		if not actors_by_coord.has(coord):
			actors_by_coord[coord] = []
		actors_by_coord[coord].append(entity)

	for entity in entities:
		if not entity.has("world_object"):
			continue
		var coord: Vector2i = entity.get("hex_position", Vector2i.ZERO)
		if coord not in tiles or not tiles[coord].is_revealed:
			continue
		var has_actor: bool = actors_by_coord.has(coord) and not actors_by_coord[coord].is_empty()
		var object: Dictionary = entity["world_object"]
		if not object_visible(object): continue
		var position := HexUtils.hex_to_pixel(coord)
		var marker := Rect2(position - Vector2(17, 15), Vector2(34, 30))
		var marker_color: Color = Color(0.62, 0.43, 0.22) if object.get("locked", false) else Color(0.8, 0.7, 0.4)
		if has_actor:
			# When an actor occupies the same hex, draw the object marker as a floor
			# indicator (faint fill with 2px border) so the actor token remains primary.
			draw_rect(marker, Color(marker_color.r, marker_color.g, marker_color.b, 0.35))
			draw_rect(marker, marker_color, false, 2.0)
		else:
			draw_rect(marker, marker_color)
		if bool(object.get("burning", false)):
			draw_rect(marker.grow(2), Color(1.0, 0.32, 0.08), false, 3)
			var fire_pos := position + Vector2(-12, 24 if has_actor else 27)
			draw_string(ThemeDB.fallback_font, fire_pos, "FIRE", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(1.0, 0.6, 0.2))
		if coord == _hovered_hex or str(object.get("id", "")) == selected_object_id:
			var name_text := str(object.get("name", "Object"))
			var label_size := ThemeDB.fallback_font.get_string_size(name_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12)
			# When an actor is present, offset the object label below the hex (y + 28)
			# so it does not collide with the character's HP bar (y - 22) or intent preview (y - 34).
			var label_position := object_label_position(position, label_size.x, has_actor)
			draw_rect(Rect2(label_position + Vector2(-3, -13), label_size + Vector2(6, 16)), Color(0.04, 0.04, 0.06, 0.95))
			draw_rect(Rect2(label_position + Vector2(-3, -13), label_size + Vector2(6, 16)), marker_color, false, 1.0)
			draw_string(ThemeDB.fallback_font, label_position, name_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color.WHITE)
	var coords_count := {}
	var coords_index := {}
	for entity in entities:
		if entity.has("world_object"):
			continue
		var coord: Vector2i = entity.get("hex_position", Vector2i.ZERO)
		coords_count[coord] = coords_count.get(coord, 0) + 1
	
	for entity in entities:
		if entity.has("world_object"):
			continue
		if paper_mode and str(entity.get("id", "")) in paper_hidden_entity_ids:
			continue
		var coord: Vector2i = entity.get("hex_position", Vector2i.ZERO)
		if coord in tiles:
			var tile: HexTile = tiles[coord]
			if not tile.is_revealed:
				continue
			
			var center := HexUtils.hex_to_pixel(coord)
			var count: int = coords_count[coord]
			if count > 1:
				var idx: int = coords_index.get(coord, 0)
				coords_index[coord] = idx + 1
				var angle := (2.0 * PI / count) * idx
				center += Vector2(cos(angle), sin(angle)) * 12.0

			var pos_key := _lookup_visual_key_in(_visual_positions, entity)
			var has_pos_override := not pos_key.is_empty()
			if has_pos_override:
				center = _visual_positions[pos_key]

			var offset_key := _lookup_visual_key_in(_visual_offsets, entity)
			if not offset_key.is_empty():
				center += _visual_offsets[offset_key]

			var flash_key := _lookup_visual_key_in(_flash_states, entity)
			var flash_state: Dictionary = _flash_states[flash_key] if not flash_key.is_empty() else {}
			var flash_progress := 0.0
			var flash_strength := 0.0
			if not flash_state.is_empty():
				var f_dur := maxf(float(flash_state.get("duration", 0.22)), 0.01)
				flash_progress = clampf(float(flash_state.get("time", 0.0)) / f_dur, 0.0, 1.0)
				flash_strength = 1.0 - flash_progress
				center.x += sin(flash_progress * PI * 6.0) * 3.5 * flash_strength

			# Tactile hover lift when hovering over a stationary token
			var is_hovered_token := (coord == _hovered_hex and not has_pos_override)
			if is_hovered_token:
				draw_circle(center + Vector2(0.0, 3.0), 12.0, Color(0.0, 0.0, 0.0, 0.26))
				center.y -= 3.0

			# Active-turn spotlight ring beneath token
			if not _active_spotlight_key.is_empty() and _entity_matches_key(entity, _active_spotlight_key):
				var is_player_spot: bool = bool(entity.get("is_player", false))
				var pulse := 0.5 + 0.5 * sin(_anim_time * 3.8)
				var spot_color := Color(0.96, 0.78, 0.34) if is_player_spot else Color(0.92, 0.26, 0.24)
				draw_circle(center, 18.0 + pulse * 3.0, Color(spot_color.r, spot_color.g, spot_color.b, 0.16 + 0.10 * pulse))
				draw_arc(center, 16.0 + pulse * 2.0, 0.0, TAU, 32, Color(spot_color.r, spot_color.g, spot_color.b, 0.72 + 0.22 * pulse), 2.2)
				draw_arc(center, 14.0, 0.0, TAU, 28, Color(1.0, 0.94, 0.74, 0.35 + 0.15 * pulse), 1.0)

			var scale_key := _lookup_visual_key_in(_visual_scales, entity)
			var use_scale := not scale_key.is_empty()
			var token_center := center
			if use_scale:
				draw_set_transform(center, 0.0, _visual_scales[scale_key])
				token_center = Vector2.ZERO

			if not HexArt.draw_token(self, token_center, 13.0, entity):
				var color: Color = entity.get("color", Color.WHITE)
				draw_circle(token_center, 12.0, color)
				draw_circle(token_center, 12.0, Color.BLACK, false, 2.0)

				var is_player: bool = entity.get("is_player", false)
				if not is_player:
					draw_circle(token_center, 5.0, Color.DARK_RED)
				else:
					draw_circle(token_center, 5.0, Color.WHITE)
				if bool(entity.get("is_steed", false)):
					draw_string(ThemeDB.fallback_font, token_center + Vector2(-3.5, 3.5), "S", HORIZONTAL_ALIGNMENT_LEFT, 8.0, 9, Color.BLACK)

			if use_scale:
				draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

			# Hit-flash overlay + expanding impact ring
			if not flash_state.is_empty() and flash_strength > 0.0:
				var fc: Color = flash_state.get("color", Color(1.0, 0.35, 0.30))
				draw_circle(center, 13.5, Color(fc.r, fc.g, fc.b, 0.65 * flash_strength))
				draw_arc(center, 14.5 + flash_progress * 4.5, 0.0, TAU, 24, Color(fc.r, fc.g, fc.b, 0.55 * flash_strength), 1.8)

			# --- HP bar above the token (with trailing damage ghost bar) ---
			var hp := _entity_hp(entity)
			var hp_cur: int = hp.x
			var hp_max: int = hp.y
			if hp_max > 0 and hp_cur >= 0:
				var bar_w: float = 26.0
				var bar_h: float = 4.0
				var bar_y: float = center.y - 22.0
				var bar_x: float = center.x - bar_w / 2.0
				var frac: float = clampf(float(hp_cur) / float(hp_max), 0.0, 1.0)
				var hp_key := _entity_visual_key(entity)
				var trail_val := float(hp_cur)
				if not hp_key.is_empty():
					if not _trailing_hp.has(hp_key) or float(hp_cur) > float(_trailing_hp[hp_key]) or TabletopPacing.is_instant():
						_trailing_hp[hp_key] = float(hp_cur)
					trail_val = float(_trailing_hp[hp_key])
				var trail_frac: float = clampf(trail_val / float(hp_max), 0.0, 1.0)
				# Background
				draw_rect(Rect2(bar_x, bar_y, bar_w, bar_h), Color(0.1, 0.1, 0.12, 0.85))
				# Trailing damage ghost bar (warm white/amber behind main fill)
				if trail_frac > frac:
					draw_rect(Rect2(bar_x, bar_y, bar_w * trail_frac, bar_h), Color(1.0, 0.88, 0.62, 0.92))
				# Fill (green -> yellow -> red by fraction)
				var hp_color: Color
				if frac > 0.5:
					hp_color = Color(0.3, 0.85, 0.35)
				elif frac > 0.25:
					hp_color = Color(0.95, 0.8, 0.2)
				else:
					hp_color = Color(0.9, 0.25, 0.2)
				draw_rect(Rect2(bar_x, bar_y, bar_w * frac, bar_h), hp_color)
				# Outline
				draw_rect(Rect2(bar_x, bar_y, bar_w, bar_h), Color(0.0, 0.0, 0.0, 0.9), false, 1.0)


			# Retrieve active conditions
			var entity_conditions := {}
			if entity.has("character"):
				var c: Character = entity["character"]
				entity_conditions = c.conditions
			elif entity.has("player_index"):
				var player_idx: int = entity["player_index"]
				var player_dict := PlayerManager.get_player(player_idx)
				var char_data: Character = player_dict.get("character")
				if char_data != null:
					entity_conditions = char_data.conditions
			elif entity.has("monster"):
				var m: Dictionary = entity["monster"]
				entity_conditions = m.get("conditions", {})

			# Draw condition indicators
			if not entity_conditions.is_empty():
				var cond_names = entity_conditions.keys()
				var cond_count = cond_names.size()
				for c_idx in cond_count:
					var cond_name: String = cond_names[c_idx]
					var dot_color := Color.GRAY
					match cond_name:
						"poisoned": dot_color = Color.GREEN
						"blinded": dot_color = Color.BLACK
						"stunned": dot_color = Color.YELLOW
						"prone": dot_color = Color.SADDLE_BROWN
						"hidden": dot_color = Color.DARK_ORCHID
						"dodging": dot_color = Color.SKY_BLUE
						"disengaging": dot_color = Color.AQUAMARINE
					
					var offset_angle: float = (2.0 * PI / cond_count) * c_idx
					var dot_pos := center + Vector2(cos(offset_angle), sin(offset_angle)) * 14.0
					draw_circle(dot_pos, 3.5, dot_color)
					draw_circle(dot_pos, 3.5, Color.BLACK, false, 1.0)

			# --- Enemy intent preview (P1 readability) ---
			var intent_text: String = ""
			if entity.has("monster"):
				var mdict: Dictionary = entity["monster"]
				intent_text = str(mdict.get("intent_text", ""))
			elif entity.has("intent"):
				intent_text = entity.get("intent", "")
			if not intent_text.is_empty():
				var fnt := ThemeDB.fallback_font
				var fs := 11
				var tpos := Vector2(center.x, center.y - 34.0)
				var tsize := fnt.get_string_size(intent_text, HORIZONTAL_ALIGNMENT_CENTER, -1, fs)
				# Badge background
				draw_rect(Rect2(tpos.x - tsize.x / 2.0 - 3.0, tpos.y - 2.0, tsize.x + 6.0, fs + 4.0), Color(0.08, 0.08, 0.12, 0.85))
				draw_rect(Rect2(tpos.x - tsize.x / 2.0 - 3.0, tpos.y - 2.0, tsize.x + 6.0, fs + 4.0), Color(1.0, 0.5, 0.3, 0.9), false, 1.0)
				draw_string(fnt, tpos, intent_text, HORIZONTAL_ALIGNMENT_CENTER, -1, fs, Color(1.0, 0.8, 0.6))

	# Tactical hover badge pill drawn above all tokens
	if not _hover_badge_text.is_empty() and _hover_badge_hex in tiles:
		_draw_hover_badge()


## Generate the pointy-top hex polygon vertices.
func _get_hex_points(center: Vector2, size: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in 6:
		var angle := deg_to_rad(60.0 * i - 30.0)  # Pointy-top: first vertex at -30°
		points.append(center + Vector2(cos(angle), sin(angle)) * size)
	return points


## Draw a filled hexagon.
func _draw_hex_filled(center: Vector2, size: float, color: Color, revealed: bool) -> void:
	if not revealed:
		# Fog of war: dark hex
		color = Color(0.12, 0.12, 0.15, 1.0)
	var points := _get_hex_points(center, size)
	draw_colored_polygon(points, color)
	# Subtle border
	var border_color := color.darkened(0.3)
	for i in 6:
		draw_line(points[i], points[(i + 1) % 6], border_color, 1.0)


## Draw a hex outline (no fill).
func _draw_hex_outline(center: Vector2, size: float, color: Color, width: float) -> void:
	var points := _get_hex_points(center, size)
	for i in 6:
		draw_line(points[i], points[(i + 1) % 6], color, width)


## Load the grid from an array of tile data dictionaries (from campaign JSON).
func load_from_data(tile_data_array: Array) -> void:
	tiles.clear()
	_visual_positions.clear()
	_visual_offsets.clear()
	_visual_scales.clear()
	_flash_states.clear()
	_dust_rings.clear()
	_trailing_hp.clear()
	_active_spotlight_key = ""
	path_preview.clear()
	_hover_badge_text = ""
	_hover_badge_hex = Vector2i(99999, 99999)
	for data in tile_data_array:
		var tile := HexTile.from_dict(data)
		tiles[tile.coord] = tile
	mark_terrain_dirty()
	mark_highlights_dirty()
	queue_redraw()


## Get the tile at a given coordinate, or null if none exists.
func get_tile(coord: Vector2i) -> HexTile:
	return tiles.get(coord)


## Check if a coordinate has a tile.
func object_visible(object: Dictionary) -> bool:
	return LocalRoomSearchRules.known(object, perception_observer)


func has_tile(coord: Vector2i) -> bool:
	return coord in tiles


## Add a tile to the grid.
func add_tile(tile: HexTile) -> void:
	tiles[tile.coord] = tile
	mark_terrain_dirty()
	queue_redraw()


## Remove a tile from the grid.
func remove_tile(coord: Vector2i) -> void:
	tiles.erase(coord)
	mark_terrain_dirty()
	mark_highlights_dirty()
	queue_redraw()


func clear_entities() -> void:
	entities.clear()
	mark_terrain_dirty()
	queue_redraw()


func add_entity(entity: Dictionary) -> void:
	entities.append(entity)
	mark_terrain_dirty()
	queue_redraw()


func map_to_local(coord: Vector2i) -> Vector2:
	return HexUtils.hex_to_pixel(coord)


func hex_to_pixel(coord: Vector2i) -> Vector2:
	return HexUtils.hex_to_pixel(coord)


# --- Tabletop Locomotion, Impact & Tactical Overlays (purely visual) ---

func _entity_visual_key(entity: Dictionary) -> String:
	var direct_id := str(entity.get("id", ""))
	if not direct_id.is_empty():
		return direct_id
	var direct_name := str(entity.get("name", ""))
	if not direct_name.is_empty():
		return direct_name
	if entity.has("character") and entity["character"] is Character:
		var ch: Character = entity["character"]
		if not ch.character_id.is_empty():
			return ch.character_id
		if not ch.character_name.is_empty():
			return ch.character_name
	if entity.has("monster") and entity["monster"] is Dictionary:
		var md: Dictionary = entity["monster"]
		var mid := str(md.get("instance_id", md.get("id", "")))
		if not mid.is_empty():
			return mid
		var mname := str(md.get("name", ""))
		if not mname.is_empty():
			return mname
	if entity.has("player_index"):
		return "player_%d" % int(entity["player_index"])
	if bool(entity.get("is_player", false)):
		return "party"
	return ""


func _entity_matches_key(entity: Dictionary, key: String) -> bool:
	if key.is_empty():
		return false
	if str(entity.get("id", "")) == key or str(entity.get("name", "")) == key:
		return true
	if entity.has("character") and entity["character"] is Character:
		var ch: Character = entity["character"]
		if ch.character_id == key or ch.character_name == key:
			return true
	if entity.has("monster") and entity["monster"] is Dictionary:
		var md: Dictionary = entity["monster"]
		if str(md.get("instance_id", "")) == key or str(md.get("id", "")) == key or str(md.get("name", "")) == key:
			return true
	if entity.has("player_index"):
		var pidx: int = int(entity["player_index"])
		if key == ("player_%d" % pidx) or (pidx == 0 and key == "party"):
			return true
		var p_dict := PlayerManager.get_player(pidx)
		var p_char = p_dict.get("character")
		if p_char is Character and (p_char.character_id == key or p_char.character_name == key):
			return true
	if key == "party" and bool(entity.get("is_player", false)):
		return true
	return false


func _lookup_visual_key_in(dict: Dictionary, entity: Dictionary) -> String:
	if dict.is_empty():
		return ""
	var primary := _entity_visual_key(entity)
	if not primary.is_empty() and dict.has(primary):
		return primary
	for k in dict.keys():
		if _entity_matches_key(entity, str(k)):
			return str(k)
	return ""


func _entity_hp(entity: Dictionary) -> Vector2i:
	if entity.has("character") and entity["character"] is Character:
		var ch: Character = entity["character"]
		return Vector2i(ch.current_hp, ch.max_hp)
	if entity.has("monster") and entity["monster"] is Dictionary:
		var md: Dictionary = entity["monster"]
		return Vector2i(int(md.get("current_hp", -1)), int(md.get("max_hp", -1)))
	return Vector2i(-1, -1)


func _find_entity_pixel(entity_key: String) -> Variant:
	if _visual_positions.has(entity_key):
		return _visual_positions[entity_key]
	for entity in entities:
		if entity.has("world_object"):
			continue
		if _entity_matches_key(entity, entity_key):
			return HexUtils.hex_to_pixel(entity.get("hex_position", Vector2i.ZERO))
	return null


func animate_token_path(entity_key: String, path: Array, step_seconds: float = 0.12, camera: Node = null, on_step: Callable = Callable()) -> void:
	if TabletopPacing.is_instant() or path.size() < 2 or not is_inside_tree():
		for hex in path.slice(1):
			if on_step.is_valid():
				on_step.call(hex)
		_visual_positions.erase(entity_key)
		_visual_scales.erase(entity_key)
		queue_redraw()
		return

	var pace := TabletopPacing.pace_scale()
	var step_dur := clampf(step_seconds - path.size() * 0.007, 0.065, step_seconds) * pace
	if step_dur <= 0.001:
		for hex in path.slice(1):
			if on_step.is_valid():
				on_step.call(hex)
		_visual_positions.erase(entity_key)
		_visual_scales.erase(entity_key)
		queue_redraw()
		return

	_active_animations += 1
	for i in range(path.size() - 1):
		if not is_inside_tree():
			break
		var from_hex: Vector2i = path[i]
		var to_hex: Vector2i = path[i + 1]
		var from_pixel := HexUtils.hex_to_pixel(from_hex)
		var to_pixel := HexUtils.hex_to_pixel(to_hex)

		if camera != null and is_instance_valid(camera) and camera.has_method("pan_to"):
			camera.pan_to(to_pixel, step_dur * 1.4)

		var elapsed := 0.0
		while elapsed < step_dur:
			if not is_inside_tree():
				break
			var tree := get_tree()
			if tree == null:
				break
			var t := clampf(elapsed / step_dur, 0.0, 1.0)
			var eased_t := t * t * (3.0 - 2.0 * t)
			var pos := from_pixel.lerp(to_pixel, eased_t)
			var hop_y := -sin(t * PI) * 10.0
			_visual_positions[entity_key] = pos + Vector2(0.0, hop_y)
			if t > 0.82:
				var sq := sin(((t - 0.82) / 0.18) * PI)
				_visual_scales[entity_key] = Vector2(1.0 + 0.14 * sq, 1.0 - 0.14 * sq)
			else:
				var st := sin(t * PI) * 0.06
				_visual_scales[entity_key] = Vector2(1.0 - st, 1.0 + st)
			queue_redraw()
			await tree.process_frame
			elapsed += get_process_delta_time()

		_visual_positions[entity_key] = to_pixel
		_visual_scales.erase(entity_key)
		_dust_rings.append({
			"pos": to_pixel,
			"time": 0.0,
			"duration": 0.24 * maxf(pace, 0.25),
		})
		if on_step.is_valid():
			on_step.call(to_hex)
		queue_redraw()

	_visual_positions.erase(entity_key)
	_visual_scales.erase(entity_key)
	_active_animations = maxi(0, _active_animations - 1)
	queue_redraw()


func animate_lunge(entity_key: String, target_hex: Vector2i, duration: float = 0.18) -> void:
	if TabletopPacing.is_instant() or entity_key.is_empty() or not is_inside_tree():
		return
	var origin_var: Variant = _find_entity_pixel(entity_key)
	if origin_var == null:
		return
	var origin_pixel: Vector2 = origin_var
	var target_pixel := HexUtils.hex_to_pixel(target_hex)
	var dir := target_pixel - origin_pixel
	if dir.length_squared() < 0.001:
		dir = Vector2.RIGHT
	else:
		dir = dir.normalized()

	var total_dur := duration * TabletopPacing.pace_scale()
	if total_dur <= 0.001:
		return

	_active_animations += 1
	var elapsed := 0.0
	while elapsed < total_dur:
		if not is_inside_tree():
			break
		var tree := get_tree()
		if tree == null:
			break
		var t := clampf(elapsed / total_dur, 0.0, 1.0)
		var offset := Vector2.ZERO
		if t < 0.25:
			var u := t / 0.25
			var ease_u := u * u * (3.0 - 2.0 * u)
			offset = -dir * (5.0 * ease_u)
		elif t < 0.60:
			var u := (t - 0.25) / 0.35
			var ease_u := 1.0 - pow(1.0 - u, 3.0)
			offset = (-dir * 5.0).lerp(dir * 16.0, ease_u)
		else:
			var u := (t - 0.60) / 0.40
			var ease_u := 1.0 - pow(1.0 - u, 2.0)
			offset = (dir * 16.0).lerp(Vector2.ZERO, ease_u)
		_visual_offsets[entity_key] = offset
		queue_redraw()
		await tree.process_frame
		elapsed += get_process_delta_time()

	_visual_offsets.erase(entity_key)
	_active_animations = maxi(0, _active_animations - 1)
	queue_redraw()


func flash_token(entity_key: String, color: Color = Color(1.0, 0.35, 0.30), duration: float = 0.22) -> void:
	if TabletopPacing.is_instant() or entity_key.is_empty():
		return
	var dur := maxf(duration * TabletopPacing.pace_scale(), 0.04)
	_flash_states[entity_key] = {
		"color": color,
		"time": 0.0,
		"duration": dur,
	}
	queue_redraw()


func set_active_spotlight(entity_key: String) -> void:
	if _active_spotlight_key == entity_key:
		return
	_active_spotlight_key = entity_key
	queue_redraw()


func set_hover_badge(hex: Vector2i, text: String, accent: Color = Color(0.95, 0.85, 0.55)) -> void:
	if _hover_badge_hex == hex and _hover_badge_text == text and _hover_badge_accent == accent:
		return
	_hover_badge_hex = hex
	_hover_badge_text = text
	_hover_badge_accent = accent
	queue_redraw()


func clear_hover_badge() -> void:
	if _hover_badge_text.is_empty():
		return
	_hover_badge_text = ""
	_hover_badge_hex = Vector2i(99999, 99999)
	queue_redraw()


func set_path_preview(path: Array) -> void:
	path_preview = path.duplicate()
	queue_redraw()


func clear_path_preview() -> void:
	if path_preview.is_empty():
		return
	path_preview.clear()
	queue_redraw()


func _draw_path_preview_overlay() -> void:
	var active_path: Array = []
	if not path_preview.is_empty():
		active_path = path_preview
	else:
		var path_hl_color: Color = HexHighlight.HIGHLIGHT_COLORS[HexHighlight.HighlightType.PATH]
		for coord in _highlighted_hexes:
			if _highlighted_hexes[coord] == path_hl_color:
				active_path.append(coord)
	if active_path.is_empty():
		return

	var brass := Color(0.94, 0.80, 0.42, 0.90)
	var brass_dark := Color(0.14, 0.11, 0.07, 0.85)
	for i in range(active_path.size()):
		var cur_coord: Vector2i = active_path[i]
		var cur_pos := HexUtils.hex_to_pixel(cur_coord)
		if i + 1 < active_path.size():
			var next_pos := HexUtils.hex_to_pixel(active_path[i + 1])
			var seg := next_pos - cur_pos
			var seg_len := seg.length()
			if seg_len > 1.0:
				var dir := seg / seg_len
				var perp := Vector2(-dir.y, dir.x)
				# Stepping-stone dots along segment
				for step_frac in [0.22, 0.50, 0.78]:
					var dot_pos := cur_pos.lerp(next_pos, step_frac)
					draw_circle(dot_pos, 3.2, brass_dark)
					draw_circle(dot_pos, 2.2, brass)
				# Small directional chevron at midpoint
				var mid := cur_pos.lerp(next_pos, 0.50)
				var tip := mid + dir * 4.5
				var left := mid - dir * 2.5 + perp * 3.5
				var right := mid - dir * 2.5 - perp * 3.5
				draw_line(left, tip, brass, 1.8)
				draw_line(right, tip, brass, 1.8)
		else:
			# Destination target ring
			draw_arc(cur_pos, 7.5, 0.0, TAU, 20, brass_dark, 3.0)
			draw_arc(cur_pos, 7.5, 0.0, TAU, 20, brass, 1.8)


func _draw_hover_badge() -> void:
	var fnt := ThemeDB.fallback_font
	var fs := 11
	var text_size := fnt.get_string_size(_hover_badge_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
	var pad_x := 7.0
	var pad_y := 4.0
	var pill_w := text_size.x + pad_x * 2.0
	var pill_h := float(fs) + pad_y * 2.0
	var anchor := HexUtils.hex_to_pixel(_hover_badge_hex) + Vector2(0.0, -34.0)
	var box_pos := Vector2(anchor.x - pill_w * 0.5, anchor.y - pill_h)
	var box_rect := Rect2(box_pos, Vector2(pill_w, pill_h))
	draw_rect(box_rect, Color(0.06, 0.06, 0.09, 0.92))
	draw_rect(box_rect, _hover_badge_accent, false, 1.2)
	var text_pos := Vector2(box_pos.x + pad_x, box_pos.y + pad_y + float(fs) - 2.0)
	draw_string(fnt, text_pos, _hover_badge_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0.97, 0.94, 0.86))


## Set the highlight for specific hexes (e.g., movement range).
func set_highlights(hexes: Dictionary) -> void:
	_highlighted_hexes = hexes
	mark_highlights_dirty()
	queue_redraw()


## Clear all highlights.
func clear_highlights() -> void:
	_highlighted_hexes.clear()
	mark_highlights_dirty()
	queue_redraw()


## Add a single highlight.
func add_highlight(coord: Vector2i, color: Color) -> void:
	_highlighted_hexes[coord] = color
	mark_highlights_dirty()
	queue_redraw()


## Clear a single highlighted hex (used for path-preview teardown).
func clear_highlight(coord: Vector2i) -> void:
	if _highlighted_hexes.has(coord):
		_highlighted_hexes.erase(coord)
		mark_highlights_dirty()
		queue_redraw()


## Number of currently highlighted hexes.
func get_highlight_count() -> int:
	return _highlighted_hexes.size()


## Reveal a tile (remove fog of war).
func reveal_tile(coord: Vector2i) -> void:
	if coord in tiles:
		tiles[coord].is_revealed = true
		mark_terrain_dirty()
		queue_redraw()


## Reveal all tiles within a radius of a center hex.
func reveal_radius(center: Vector2i, radius: int) -> void:
	var hexes := HexUtils.get_hexes_in_range(center, radius)
	for hex_coord in hexes:
		if hex_coord in tiles:
			tiles[hex_coord].is_revealed = true
			tiles[hex_coord].is_visible = true
	mark_terrain_dirty()
	queue_redraw()


## Reset visibility (is_visible) for all tiles. Called at start of each turn
## before recalculating what's currently visible.
func reset_visibility() -> void:
	for coord in tiles:
		tiles[coord].is_visible = false
	mark_terrain_dirty()


## Check if a hex is passable (for pathfinding callback).
func is_hex_passable(coord: Vector2i) -> bool:
	if coord not in tiles:
		return false
	if bool(tiles[coord].custom_properties.get("blocks_movement", false)):
		return false
	return tiles[coord].is_passable()


## Get the movement cost of a hex (for pathfinding callback).
func get_hex_cost(coord: Vector2i, ignore_difficult_terrain: bool = false) -> float:
	if coord not in tiles:
		return INF
	var terrain_cost: float = tiles[coord].get_movement_cost() + (1.0 if not ignore_difficult_terrain and is_difficult_terrain(coord) else 0.0)
	var override_cost := _movement_cost_override_for(coord)
	return maxf(terrain_cost, override_cost)


func add_difficult_terrain(source_id: String, coords: Array[Vector2i]) -> void:
	if source_id.is_empty():
		return
	difficult_terrain_sources[source_id] = coords.duplicate()
	mark_highlights_dirty()
	queue_redraw()


func remove_difficult_terrain(source_id: String) -> void:
	if difficult_terrain_sources.erase(source_id):
		mark_highlights_dirty()
		queue_redraw()


func add_movement_cost_override(source_id: String, coords: Array[Vector2i], cost: float) -> void:
	if source_id.is_empty() or cost <= 0.0:
		return
	var costs: Dictionary = {}
	for coord in coords:
		costs[coord] = cost
	movement_cost_override_sources[source_id] = costs
	mark_highlights_dirty()
	queue_redraw()


func remove_movement_cost_override(source_id: String) -> void:
	if movement_cost_override_sources.erase(source_id):
		mark_highlights_dirty()
		queue_redraw()


func _movement_cost_override_for(coord: Vector2i) -> float:
	var result := 0.0
	for costs in movement_cost_override_sources.values():
		result = maxf(result, float(costs.get(coord, 0.0)))
	return result


func _movement_cost_override_hexes() -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for costs in movement_cost_override_sources.values():
		for coord in costs:
			if coord not in result:
				result.append(coord)
	return result


func is_difficult_terrain(coord: Vector2i) -> bool:
	for coords in difficult_terrain_sources.values():
		if coord in coords:
			return true
	return false


func _difficult_terrain_hexes() -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for coords in difficult_terrain_sources.values():
		for coord in coords:
			if coord not in result:
				result.append(coord)
	return result


## Find a path between two hexes on this grid.
func find_path(start: Vector2i, goal: Vector2i) -> Array[Vector2i]:
	return HexUtils.find_path(start, goal, is_hex_passable, get_hex_cost)


## Get all reachable hexes from a position within a movement budget.
func get_reachable(start: Vector2i, budget: float) -> Dictionary:
	return HexUtils.get_reachable(start, budget, is_hex_passable, get_hex_cost)


## Get all tiles that are starting positions.
func get_start_tiles() -> Array[HexTile]:
	var starts: Array[HexTile] = []
	for coord in tiles:
		if tiles[coord].is_start:
			starts.append(tiles[coord])
	return starts


## Generate a simple procedural hex map (for testing or procedural campaigns).
func generate_procedural(width: int, height: int) -> void:
	tiles.clear()
	var terrain_weights := {
		HexTile.TerrainType.PLAINS: 40,
		HexTile.TerrainType.FOREST: 25,
		HexTile.TerrainType.MOUNTAIN: 15,
		HexTile.TerrainType.WATER: 10,
		HexTile.TerrainType.SWAMP: 5,
		HexTile.TerrainType.DESERT: 5,
	}

	var total_weight := 0
	for w in terrain_weights.values():
		total_weight += w

	for r in range(-height / 2, height / 2 + 1):
		var r_offset := int(floor(float(r) / 2.0))
		for q in range(-r_offset - width / 2, -r_offset + width / 2 + 1):
			var tile := HexTile.new()
			tile.coord = Vector2i(q, r)

			# Weighted random terrain selection
			var roll := randi_range(1, total_weight)
			var cumulative := 0
			for terrain_type in terrain_weights:
				cumulative += terrain_weights[terrain_type]
				if roll <= cumulative:
					tile.terrain = terrain_type
					break

			tiles[tile.coord] = tile

	# Set center tile as start
	if Vector2i.ZERO in tiles:
		tiles[Vector2i.ZERO].is_start = true
		tiles[Vector2i.ZERO].terrain = HexTile.TerrainType.TOWN
		tiles[Vector2i.ZERO].location_name = "Starting Town"

	mark_terrain_dirty()
	mark_highlights_dirty()
	queue_redraw()


static func object_label_position(hex_pixel: Vector2, label_width: float, has_actor: bool) -> Vector2:
	return hex_pixel + Vector2(-label_width / 2.0, 28.0 if has_actor else -32.0)

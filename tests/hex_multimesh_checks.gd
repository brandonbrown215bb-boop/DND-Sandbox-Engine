class_name HexMultiMeshChecks
extends RefCounted


static func run(_assert: Callable) -> void:
	_check_hex_mesh_geometry(_assert)
	_check_multimesh_buffer_layout_parity(_assert)
	_check_terrain_buffer_packing(_assert)
	_check_highlights_and_ambient_packing(_assert)
	_check_dirty_flags_and_external_mutations(_assert)
	_check_headless_safety_and_cleanup(_assert)


static func _check_hex_mesh_geometry(_assert: Callable) -> void:
	var radius := HexUtils.HEX_SIZE - 1.0
	var mesh := HexMultiMeshRenderer.build_hex_mesh(radius)
	_assert.call(mesh != null and mesh.get_surface_count() == 1, "HexMultiMesh: procedural hex mesh has 1 surface")

	var arrays := mesh.surface_get_arrays(0)
	var verts: PackedVector2Array = arrays[Mesh.ARRAY_VERTEX]
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]

	_assert.call(verts.size() == 7, "HexMultiMesh: pointy-top hex mesh has 7 vertices (center + 6 corners)")
	_assert.call(uvs.size() == 7, "HexMultiMesh: pointy-top hex mesh has 7 UVs")
	_assert.call(indices.size() == 18, "HexMultiMesh: pointy-top hex mesh has 18 indices (6 triangles)")
	_assert.call(verts[0].is_equal_approx(Vector2.ZERO), "HexMultiMesh: vertex 0 is hex center (0, 0)")
	_assert.call(uvs[0].is_equal_approx(Vector2(0.5, 0.5)), "HexMultiMesh: center UV is (0.5, 0.5)")

	# Verify pointy-top orientation: vertex 1 at -30 deg, vertex 3 at +90 deg (bottom point)
	var v0_expected := Vector2(cos(deg_to_rad(-30.0)), sin(deg_to_rad(-30.0))) * radius
	var v2_expected := Vector2(cos(deg_to_rad(90.0)), sin(deg_to_rad(90.0))) * radius
	_assert.call(verts[1].is_equal_approx(v0_expected), "HexMultiMesh: corner 0 matches pointy-top -30 deg")
	_assert.call(verts[3].is_equal_approx(v2_expected), "HexMultiMesh: corner 2 matches pointy-top +90 deg")

	var particle_mesh := HexMultiMeshRenderer.build_particle_mesh(3.0)
	var p_arrays := particle_mesh.surface_get_arrays(0)
	_assert.call((p_arrays[Mesh.ARRAY_VERTEX] as PackedVector2Array).size() == 4, "HexMultiMesh: particle quad has 4 vertices")
	_assert.call((p_arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).size() == 6, "HexMultiMesh: particle quad has 6 indices")

	var shader := load(HexMultiMeshRenderer.SHADER_PATH) as Shader
	_assert.call(shader != null, "HexMultiMesh: hex_tabletop.gdshader loads cleanly")
	if shader != null:
		var uniform_names: Array[String] = []
		for u in shader.get_shader_uniform_list():
			uniform_names.append(str(u.get("name", "")))
		_assert.call("layer_mode" in uniform_names, "HexMultiMesh: hex_tabletop.gdshader compiles and exposes layer_mode uniform")


static func _check_multimesh_buffer_layout_parity(_assert: Callable) -> void:
	# Verify our 16-float 2D MultiMesh buffer layout:
	# [xx, yx, 0, tx, xy, yy, 0, ty, r, g, b, a, cr, cg, cb, ca]
	var pos := Vector2(128.5, -64.25)
	var col := Color(0.25, 0.5, 0.75, 0.9)
	var cust := Color(2.0, 0.5, 0.32, 4.0)
	var packed := PackedFloat32Array()
	packed.resize(HexMultiMeshRenderer.FLOATS_PER_INSTANCE)
	HexMultiMeshRenderer._write_instance(packed, 0, pos, 1.5, 1.5, col, cust)

	_assert.call(packed.size() == 16, "HexMultiMesh: 2D instance buffer stride is 16 floats")
	_assert.call(
		is_equal_approx(packed[0], 1.5) and is_equal_approx(packed[3], pos.x) and is_equal_approx(packed[5], 1.5) and is_equal_approx(packed[7], pos.y),
		"HexMultiMesh: Transform2D 2x4 row-major slots match Godot layout"
	)
	_assert.call(
		is_equal_approx(packed[8], col.r) and is_equal_approx(packed[9], col.g) and is_equal_approx(packed[10], col.b) and is_equal_approx(packed[11], col.a),
		"HexMultiMesh: Color RGBA packed at offsets 8..11"
	)
	_assert.call(
		is_equal_approx(packed[12], cust.r) and is_equal_approx(packed[13], cust.g) and is_equal_approx(packed[14], cust.b) and is_equal_approx(packed[15], cust.a),
		"HexMultiMesh: INSTANCE_CUSTOM RGBA packed at offsets 12..15"
	)

	# When running with a live GPU RenderingServer (non-headless), also verify MultiMesh.buffer parity.
	if not HexMultiMeshRenderer.is_headless():
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_2D
		mm.use_colors = true
		mm.use_custom_data = true
		mm.instance_count = 1
		mm.set_instance_transform_2d(0, Transform2D(0.0, Vector2(1.5, 1.5), 0.0, pos))
		mm.set_instance_color(0, col)
		mm.set_instance_custom_data(0, cust)
		var expected := mm.buffer
		var all_match := expected.size() == packed.size()
		if all_match:
			for i in expected.size():
				if not is_equal_approx(expected[i], packed[i]):
					all_match = false
					break
		_assert.call(all_match, "HexMultiMesh: packed PackedFloat32Array matches GPU MultiMesh.buffer float-for-float")


static func _check_terrain_buffer_packing(_assert: Callable) -> void:
	var grid := HexGrid.new()

	var t_water := HexTile.new()
	t_water.coord = Vector2i(0, 0)
	t_water.terrain = HexTile.TerrainType.WATER
	t_water.is_revealed = true
	t_water.custom_properties["elevation_feet"] = 15
	grid.add_tile(t_water)

	var t_lava := HexTile.new()
	t_lava.coord = Vector2i(1, 0)
	t_lava.terrain = HexTile.TerrainType.MOUNTAIN
	t_lava.is_revealed = true
	t_lava.custom_properties["surface"] = "lava"
	t_lava.custom_properties["elevation_feet"] = -15
	grid.add_tile(t_lava)

	var t_forest := HexTile.new()
	t_forest.coord = Vector2i(2, 0)
	t_forest.terrain = HexTile.TerrainType.FOREST
	t_forest.is_revealed = true
	grid.add_tile(t_forest)

	var t_fog := HexTile.new()
	t_fog.coord = Vector2i(3, 0)
	t_fog.terrain = HexTile.TerrainType.PLAINS
	t_fog.is_revealed = false
	grid.add_tile(t_fog)

	# Configure ambient darkness + portable light at (0, 0) with bright=1, dim=2
	CombatPerception.configure_ambient_light(grid, "dark")
	grid.add_entity({"hex_position": Vector2i(0, 0), "bright_light_radius_hexes": 1, "dim_light_radius_hexes": 2})

	var buf := HexMultiMeshRenderer.pack_terrain_buffer(grid, true)
	_assert.call(buf.size() == 4 * HexMultiMeshRenderer.FLOATS_PER_INSTANCE, "HexMultiMesh: terrain buffer packs 4 tiles x 16 floats")

	# Helper to find packed instance offset by hex pixel position
	var find_offset := func(coord: Vector2i) -> int:
		var px := HexUtils.hex_to_pixel(coord)
		for i in range(0, buf.size(), HexMultiMeshRenderer.FLOATS_PER_INSTANCE):
			if is_equal_approx(buf[i + 3], px.x) and is_equal_approx(buf[i + 7], px.y):
				return i
		return -1

	var off_water: int = find_offset.call(Vector2i(0, 0))
	var off_lava: int = find_offset.call(Vector2i(1, 0))
	var off_forest: int = find_offset.call(Vector2i(2, 0))
	var off_fog: int = find_offset.call(Vector2i(3, 0))

	_assert.call(off_water >= 0 and off_lava >= 0 and off_forest >= 0 and off_fog >= 0, "HexMultiMesh: all 4 tile pixel origins encoded accurately")
	_assert.call(is_equal_approx(buf[off_water + 12], HexMultiMeshRenderer.SURFACE_WATER), "HexMultiMesh: water tile encodes SURFACE_WATER")
	_assert.call(is_equal_approx(buf[off_water + 13], 0.5), "HexMultiMesh: +15 ft elevation encodes +0.5")
	_assert.call(is_equal_approx(buf[off_water + 14], HexMultiMeshRenderer.ILLUMINATION_BRIGHT), "HexMultiMesh: tile under bright light encodes ILLUMINATION_BRIGHT")

	_assert.call(is_equal_approx(buf[off_lava + 12], HexMultiMeshRenderer.SURFACE_LAVA), "HexMultiMesh: lava surface encodes SURFACE_LAVA")
	_assert.call(is_equal_approx(buf[off_lava + 13], -0.5), "HexMultiMesh: -15 ft elevation encodes -0.5")
	_assert.call(is_equal_approx(buf[off_lava + 14], HexMultiMeshRenderer.ILLUMINATION_BRIGHT), "HexMultiMesh: tile within bright_light_radius_hexes=1 encodes bright")

	_assert.call(is_equal_approx(buf[off_forest + 12], HexMultiMeshRenderer.SURFACE_FOREST), "HexMultiMesh: forest tile encodes SURFACE_FOREST")
	_assert.call(is_equal_approx(buf[off_forest + 14], HexMultiMeshRenderer.ILLUMINATION_DIM), "HexMultiMesh: tile at distance 2 (dim radius) encodes ILLUMINATION_DIM")

	_assert.call(is_equal_approx(buf[off_fog + 12], HexMultiMeshRenderer.SURFACE_FOG), "HexMultiMesh: unrevealed tile encodes SURFACE_FOG")
	_assert.call(buf[off_fog + 15] < 0.0, "HexMultiMesh: unrevealed tile disables terrain atlas cell (-1.0)")

	# Remove light -> forest at (2, 0) becomes dark
	grid.clear_entities()
	var dark_custom := HexMultiMeshRenderer.encode_terrain_custom(grid, t_forest, true)
	_assert.call(is_equal_approx(dark_custom.b, HexMultiMeshRenderer.ILLUMINATION_DARK), "HexMultiMesh: unlit tile in dark ambient encodes ILLUMINATION_DARK")

	grid.free()


static func _check_highlights_and_ambient_packing(_assert: Callable) -> void:
	var grid := HexGrid.new()
	for q in range(3):
		var t := HexTile.new()
		t.coord = Vector2i(q, 0)
		t.terrain = HexTile.TerrainType.PLAINS
		t.is_revealed = true
		grid.add_tile(t)

	grid.get_tile(Vector2i(0, 0)).custom_properties["ground_hazard_tint"] = Color(0.9, 0.3, 0.1, 0.5)
	grid.get_tile(Vector2i(0, 0)).custom_properties["surface"] = "lava"
	grid.add_difficult_terrain("web", [Vector2i(1, 0)])
	grid.add_highlight(Vector2i(2, 0), Color(0.2, 0.7, 1.0, 0.9))
	grid._hovered_hex = Vector2i(2, 0)

	var h_buf := HexMultiMeshRenderer.pack_highlights_buffer(grid)
	# 1 hazard + 1 difficult terrain + 1 tactical highlight + 1 hover = 4 instances
	_assert.call(h_buf.size() == 4 * HexMultiMeshRenderer.FLOATS_PER_INSTANCE, "HexMultiMesh: highlights buffer packs hazard + difficult + tactical + hover (4 instances)")

	var saw_tactical := false
	var saw_hover := false
	var saw_zone := false
	for i in range(0, h_buf.size(), HexMultiMeshRenderer.FLOATS_PER_INSTANCE):
		var style := h_buf[i + 12]
		if is_equal_approx(style, HexMultiMeshRenderer.HIGHLIGHT_TACTICAL):
			saw_tactical = true
		elif is_equal_approx(style, HexMultiMeshRenderer.HIGHLIGHT_HOVER):
			saw_hover = true
		elif is_equal_approx(style, HexMultiMeshRenderer.HIGHLIGHT_ZONE):
			saw_zone = true
	_assert.call(saw_tactical and saw_hover and saw_zone, "HexMultiMesh: highlights buffer encodes tactical, hover, and zone styles")

	var a_buf := HexMultiMeshRenderer.pack_ambient_buffer(grid)
	var saw_ember := false
	for i in range(0, a_buf.size(), HexMultiMeshRenderer.FLOATS_PER_INSTANCE):
		if is_equal_approx(a_buf[i + 15], HexMultiMeshRenderer.AMBIENT_EMBER):
			saw_ember = true
			break
	_assert.call(saw_ember, "HexMultiMesh: revealed lava tile spawns AMBIENT_EMBER particles")

	grid.free()


static func _check_dirty_flags_and_external_mutations(_assert: Callable) -> void:
	var grid := HexGrid.new()
	var renderer := HexMultiMeshRenderer.new()
	grid.add_child(renderer)
	grid._multimesh_renderer = renderer

	var t := HexTile.new()
	t.coord = Vector2i.ZERO
	t.is_revealed = true
	grid.add_tile(t)

	_assert.call(renderer.is_terrain_dirty(), "HexMultiMesh: starts terrain dirty after add_tile")
	var synced_1 := renderer.sync_if_dirty(grid)
	_assert.call(synced_1, "HexMultiMesh: first sync_if_dirty returns true")
	_assert.call(not renderer.is_terrain_dirty() and not renderer.is_highlights_dirty(), "HexMultiMesh: dirty flags cleared after sync")
	_assert.call(renderer.get_terrain_upload_count() == 1 and renderer.get_highlights_upload_count() == 1, "HexMultiMesh: upload counts incremented once")

	# Unchanged frame: must NOT re-upload!
	var synced_2 := renderer.sync_if_dirty(grid)
	_assert.call(not synced_2, "HexMultiMesh: unchanged sync_if_dirty returns false (no redundant upload)")
	_assert.call(renderer.get_terrain_upload_count() == 1 and renderer.get_highlights_upload_count() == 1, "HexMultiMesh: upload counts unchanged on clean frame")

	# Highlight-only mutation: only highlights should be dirty, NOT terrain!
	grid.add_highlight(Vector2i.ZERO, Color.CYAN)
	_assert.call(renderer.is_highlights_dirty() and not renderer.is_terrain_dirty(), "HexMultiMesh: add_highlight marks only highlights dirty")
	renderer.sync_if_dirty(grid)
	_assert.call(renderer.get_terrain_upload_count() == 1 and renderer.get_highlights_upload_count() == 2, "HexMultiMesh: highlight sync does not re-upload terrain")

	# External mutation (CombatPerception.configure_ambient_light) detected via signature
	CombatPerception.configure_ambient_light(grid, "dark")
	renderer.check_external_mutations(grid)
	_assert.call(renderer.is_terrain_dirty(), "HexMultiMesh: external ambient illumination mutation detected")
	renderer.sync_if_dirty(grid)
	_assert.call(renderer.get_terrain_upload_count() == 2, "HexMultiMesh: terrain re-uploaded after ambient illumination change")

	grid.free()


static func _check_headless_safety_and_cleanup(_assert: Callable) -> void:
	var grid := HexGrid.new()
	grid._ensure_multimesh_renderer()
	var renderer := grid.get_multimesh_renderer()
	_assert.call(renderer != null, "HexMultiMesh: renderer attaches as child of HexGrid")
	_assert.call(renderer.z_index == -1 and renderer.show_behind_parent, "HexMultiMesh: renderer sits behind HexGrid tokens/labels")

	if HexMultiMeshRenderer.is_headless():
		renderer._ready()
		_assert.call(not renderer.is_active(), "HexMultiMesh: headless mode skips GPU/shader creation cleanly")
		_assert.call(renderer.get_child_count() == 0, "HexMultiMesh: headless mode creates zero MultiMeshInstance2D nodes")

	grid.free()
	_assert.call(not is_instance_valid(grid) and not is_instance_valid(renderer), "HexMultiMesh: freeing HexGrid cleanly frees HexMultiMeshRenderer")

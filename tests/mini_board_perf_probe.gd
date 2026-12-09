## Standalone GPU performance & graphical audit probe for CombatBoard3D + v6 miniatures.
## Run with real GPU rendering (no --headless):
##   .\.artifacts\tools\godot\Godot_v4.7-stable_win64_console.exe --path . res://.artifacts/perf_probe/probe.tscn
extends Node

const OUT_DIR := ".artifacts/perf_probe"


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://" + OUT_DIR))
	call_deferred("_run_probe")


func _make_char(cname: String, race_id: String, class_id: String, cur_hp: int, max_hp: int, override_id: String = "") -> Character:
	var c := Character.new()
	c.character_id = cname.to_lower().replace(" ", "_")
	c.character_name = cname
	c.race_id = race_id
	c.class_id = class_id
	c.max_hp = max_hp
	c.current_hp = cur_hp
	c.mini_override = override_id
	c.ability_scores.from_dict({"STR": 14, "DEX": 14, "CON": 14, "INT": 12, "WIS": 12, "CHA": 12})
	return c


func _build_test_grid() -> HexGrid:
	var grid := HexGrid.new()
	grid.visible = false
	for q in range(-5, 6):
		for r in range(-3, 4):
			var tile := HexTile.new()
			tile.coord = Vector2i(q, r)
			tile.terrain = HexTile.TerrainType.DUNGEON_ENTRANCE
			tile.is_revealed = true
			tile.is_visible = true
			if abs(q) == 5 or abs(r) == 3:
				tile.custom_properties["wall_height_feet"] = 10
				tile.custom_properties["blocks_sight"] = true
			elif q == 2 and (r == 0 or r == 1):
				tile.custom_properties["surface"] = "lava"
			elif q == -2 and (r == 1 or r == 2):
				tile.custom_properties["surface"] = "water"
			grid.add_tile(tile)
	return grid


func _sample_frames(count: int) -> Dictionary:
	var times: Array[float] = []
	for _i in range(count):
		var t0 := Time.get_ticks_usec()
		await get_tree().process_frame
		var dt_ms := float(Time.get_ticks_usec() - t0) / 1000.0
		times.append(dt_ms)
	times.sort()
	var sum := 0.0
	for t in times:
		sum += t
	var avg := sum / maxf(float(times.size()), 1.0)
	var p99_idx := mini(times.size() - 1, int(floor(float(times.size()) * 0.99)))
	var p99 := times[p99_idx] if not times.is_empty() else 0.0
	var max_ms := times[times.size() - 1] if not times.is_empty() else 0.0
	var draw_calls := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	var prims := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
	var vram_mb := float(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)) / (1024.0 * 1024.0)
	return {
		"avg_ms": avg,
		"p99_ms": p99,
		"max_ms": max_ms,
		"fps": 1000.0 / maxf(avg, 0.001),
		"draw_calls": draw_calls,
		"primitives": prims,
		"vram_mb": vram_mb,
	}


func _capture(vp: SubViewport, filename: String) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	var img := vp.get_texture().get_image()
	if img != null and not img.is_empty():
		var path := ProjectSettings.globalize_path("res://" + OUT_DIR + "/" + filename)
		img.save_png(path)


func _run_probe() -> void:
	print("=== MiniBoard GPU Performance & Graphical Audit Probe ===")
	var host := Node2D.new()
	add_child(host)

	var grid := _build_test_grid()
	host.add_child(grid)

	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_2X
	vp.size = Vector2i(1280, 720)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	host.add_child(vp)

	var board := CombatBoard3D.new()
	vp.add_child(board)

	# 4-hero party + 3 monsters + 2 room objects
	var party: Array[Character] = [
		_make_char("Thorin", "dwarf", "fighter", 24, 24),
		_make_char("Lyra", "elf", "wizard", 14, 14),
		_make_char("Brax", "dragonborn", "paladin", 10, 24), # bloodied
		_make_char("Vex", "tiefling", "warlock", 0, 18), # defeated / toppled
	]
	var party_cells := [Vector2i(-3, 0), Vector2i(-3, -1), Vector2i(-1, 0), Vector2i(-1, -1)]
	for i in party.size():
		grid.add_entity({
			"id": "hero_%d" % i,
			"hex_position": party_cells[i],
			"is_player": true,
			"character": party[i],
			"bright_light_radius_hexes": 3 if i == 0 else 0,
			"dim_light_radius_hexes": 6 if i == 0 else 0,
		})
	var monsters := [
		{"id": "goblin", "name": "Goblin", "size": "small", "max_hp": 7, "current_hp": 7, "ability_scores": {"STR": 8, "DEX": 14, "CON": 10, "INT": 10, "WIS": 8, "CHA": 8}, "look": {"body": "biped", "hide": "goblin", "kit": ["sword"]}},
		{"id": "orc", "name": "Orc", "size": "medium", "max_hp": 15, "current_hp": 7, "ability_scores": {"STR": 16, "DEX": 12, "CON": 16, "INT": 7, "WIS": 11, "CHA": 10}, "look": {"body": "biped", "hide": "orc", "kit": ["axe"]}},
		{"id": "skeleton", "name": "Skeleton", "size": "medium", "max_hp": 13, "current_hp": 13, "ability_scores": {"STR": 10, "DEX": 14, "CON": 15, "INT": 6, "WIS": 8, "CHA": 5}, "look": {"body": "biped", "hide": "bone", "kit": ["bow"]}},
	]
	var monster_cells := [Vector2i(1, -1), Vector2i(2, -1), Vector2i(3, 0)]
	for i in monsters.size():
		grid.add_entity({"id": "foe_%d" % i, "hex_position": monster_cells[i], "is_player": false, "monster": monsters[i]})
	grid.add_entity({"id": "door_1", "hex_position": Vector2i(0, -2), "world_object": {"kind": "door", "material": "wood", "size": "medium", "locked": true}})
	grid.add_entity({"id": "chest_1", "hex_position": Vector2i(3, 1), "world_object": {"kind": "container", "material": "wood", "size": "medium"}})

	# 1. Cold load timing
	MiniCatalog.clear_cache()
	var t_cold0 := Time.get_ticks_usec()
	board.bind(grid)
	var cold_ms := float(Time.get_ticks_usec() - t_cold0) / 1000.0
	print("[Cold Load] 4 heroes + 3 monsters + room: %.1f ms" % cold_ms)

	# Warmup frames
	await _sample_frames(10)

	# 2. Warm cached rebuild timing
	board._piece_cache.clear()
	board._clear_children(board._pieces_root)
	board._last_entities_sig = ""
	var t_warm0 := Time.get_ticks_usec()
	board.sync_from_grid(false)
	var warm_ms := float(Time.get_ticks_usec() - t_warm0) / 1000.0
	print("[Warm Cached Spawn] 4 heroes + 3 monsters: %.1f ms" % warm_ms)

	# 3. Steady-state 4-hero board performance + visual captures
	var stats_4 := await _sample_frames(60)
	print("[Steady 4-Hero Board] FPS=%.1f avg=%.2fms p99=%.2fms max=%.2fms draws=%d prims=%d VRAM=%.1fMB" % [
		stats_4.fps, stats_4.avg_ms, stats_4.p99_ms, stats_4.max_ms, stats_4.draw_calls, stats_4.primitives, stats_4.vram_mb
	])
	await _capture(vp, "01_party_55deg_tinted.png")

	board.set_camera_angle(35.0, Vector2(1280, 720))
	await _capture(vp, "02_party_35deg_tinted.png")
	board.set_camera_angle(55.0, Vector2(1280, 720))

	var settings_node := get_tree().root.get_node_or_null("Settings")
	if settings_node != null:
		settings_node.set("mini_finish", "pewter_bronze")
		board.sync_from_grid(false)
		await _capture(vp, "03_party_55deg_pewter.png")

		settings_node.set("mini_finish", "sundrop_ivory")
		board.sync_from_grid(false)
		await _capture(vp, "04_party_55deg_ivory.png")

		settings_node.set("mini_finish", "sundrop_tinted")
		board.sync_from_grid(false)

	# 4. Rapid movement & damage update hitch check (node-reuse verification)
	var hero0_node_before: Node = null
	for pc in board.pieces:
		if pc.id == "hero_0":
			hero0_node_before = pc.node
	var move_times: Array[float] = []
	for step in range(30):
		var target_cell := Vector2i(-3 + (step % 4), 0 if (step % 2 == 0) else 1)
		grid.entities[0]["hex_position"] = target_cell
		party[0].current_hp = 24 if (step % 3 == 0) else (10 if (step % 3 == 1) else 0)
		var t0 := Time.get_ticks_usec()
		board.sync_from_grid(false)
		await get_tree().process_frame
		move_times.append(float(Time.get_ticks_usec() - t0) / 1000.0)
	var hero0_node_after: Node = null
	for pc in board.pieces:
		if pc.id == "hero_0":
			hero0_node_after = pc.node
	move_times.sort()
	var reused := (hero0_node_before != null and hero0_node_before == hero0_node_after)
	print("[Rapid Move/Damage x30] node_reused=%s avg=%.2fms p99=%.2fms max=%.2fms" % [
		str(reused),
		move_times.reduce(func(a, b): return a + b, 0.0) / float(move_times.size()),
		move_times[mini(move_times.size() - 1, int(move_times.size() * 0.99))],
		move_times[move_times.size() - 1],
	])

	# 5. 12-mini stress board (all 12 core classes simultaneously)
	grid.clear_entities()
	var stress_specs := [
		["dwarf", "barbarian"], ["elf", "bard"], ["human", "cleric"], ["gnome", "druid"],
		["goliath", "fighter"], ["halfling", "monk"], ["dragonborn", "paladin"], ["half_elf", "ranger"],
		["tiefling", "rogue"], ["orc", "sorcerer"], ["half_orc", "warlock"], ["human", "wizard"],
	]
	var t_12_0 := Time.get_ticks_usec()
	for i in stress_specs.size():
		var q := -4 + (i % 6) + (0 if i < 6 else 1)
		var r := -1 if i < 6 else 1
		var c := _make_char("Hero%d" % i, stress_specs[i][0], stress_specs[i][1], 20, 20)
		grid.add_entity({"id": "stress_%d" % i, "hex_position": Vector2i(q, r), "is_player": true, "character": c})
	board.sync_from_grid(false)
	var cold12_ms := float(Time.get_ticks_usec() - t_12_0) / 1000.0
	await _sample_frames(10)
	var stats_12 := await _sample_frames(60)
	print("[Stress 12-Mini Board] load=%.1fms FPS=%.1f avg=%.2fms p99=%.2fms max=%.2fms draws=%d prims=%d VRAM=%.1fMB" % [
		cold12_ms, stats_12.fps, stats_12.avg_ms, stats_12.p99_ms, stats_12.max_ms, stats_12.draw_calls, stats_12.primitives, stats_12.vram_mb
	])
	await _capture(vp, "05_stress_12_minis.png")

	print("=== Probe Complete ===")
	MiniCatalog.clear_cache()
	get_tree().quit(0)

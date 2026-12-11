## Checks for the atelier monster path (src/art/atelier/): the board vertex
## contract, the shared faction base, cache identity, double-sided membranes
## and the CombatBoard3D spawn branch.
class_name AtelierSculptChecks
extends RefCounted

const OPTED_IN := ["goblin", "wolf", "young_red_dragon"]


static func _monsters() -> Dictionary:
	var by_id := {}
	for path in ["res://data/core/monsters/core_monsters.json", "res://data/core/monsters/srd_monsters.json"]:
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		if parsed is Array:
			for m in parsed:
				if m is Dictionary:
					by_id[str(m.get("id", ""))] = m
	return by_id


static func _is_team(c: Color) -> bool:
	return c.r > 0.99 and c.g < 0.01 and c.b > 0.99


static func run(host: Node, _assert: Callable) -> void:
	var by_id := _monsters()
	for id in OPTED_IN:
		_assert.call(by_id.has(id) and AtelierSculpt.wants(by_id[id]), "Atelier: %s opts in with look.sculpt" % id)
		if not by_id.has(id):
			return
	_assert.call(not AtelierSculpt.wants(by_id.get("bandit", {})), "Atelier: a monster without look.sculpt stays on StatSculpt")
	_assert.call(AtelierSculpt.build(by_id.get("bandit", {})).is_empty(), "Atelier: build() returns {} without look.sculpt")

	AtelierSculpt.clear_cache()
	var t0 := Time.get_ticks_usec()
	var built := {}
	for id in OPTED_IN:
		built[id] = AtelierSculpt.build(by_id[id])
	var cold_ms := float(Time.get_ticks_usec() - t0) / 1000.0
	# Measured about 0.5 s for the three here; the budget only catches a blow-up.
	_assert.call(cold_ms < 2000.0, "Atelier: cold build of 3 figures and their bases under 2 s (%.0f ms)" % cold_ms)

	_check_contract(built, by_id, _assert)
	_check_base(built, by_id, _assert)
	_check_identity(by_id, _assert)
	_check_membrane(built["young_red_dragon"].figure, _assert)
	_check_board(host, by_id, _assert)


static func _check_contract(built: Dictionary, by_id: Dictionary, _assert: Callable) -> void:
	for id in OPTED_IN:
		var fig: ArrayMesh = built[id].figure
		var ok_shape: bool = fig.get_surface_count() == 1 and fig.surface_get_name(0) == "paint"
		_assert.call(ok_shape, "Atelier: %s figure is one 'paint' surface" % id)
		var a := fig.surface_get_arrays(0)
		var colors: PackedColorArray = a[Mesh.ARRAY_COLOR]
		var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
		var uv2: PackedVector2Array = a[Mesh.ARRAY_TEX_UV2]
		var verts: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var metal := 0
		var glow := 0
		var team := 0
		var inked := 0
		var bare := 0
		var odd_ink := 0
		var low := INF
		for i in colors.size():
			if colors[i].a > 0.01:
				metal += 1
			if absf(uv[i].x - 1.0) > 0.001 or absf(uv[i].y) > 0.001:
				glow += 1
			if _is_team(colors[i]):
				team += 1
			if uv2[i].x > 0.5:
				inked += 1
			else:
				bare += 1
			if uv2[i].x != 0.0 and uv2[i].x != 1.0:
				odd_ink += 1
			low = minf(low, verts[i].y)
		_assert.call(metal == 0, "Atelier: %s has no bare-metal vertices (COLOR.a > 0: %d)" % [id, metal])
		_assert.call(glow == 0, "Atelier: %s UV is (1, 0): no added wash, no glow (%d off)" % [id, glow])
		_assert.call(team == 0, "Atelier: %s figure carries no faction sentinel (%d)" % [id, team])
		_assert.call(odd_ink == 0 and inked > 0 and bare > 0, "Atelier: %s ink is 0 or 1, with outlined and thin un-outlined parts (%d / %d)" % [id, inked, bare])
		_assert.call(low > 0.0, "Atelier: %s figure stands on the base, lowest y %.3f > 0" % [id, low])
	# Wolf mane and paw tufts are fur strands thinner than the ink cut-off.
	var wolf := (built["wolf"].figure as ArrayMesh).surface_get_arrays(0)
	var thin_fur := 0
	for f in (wolf[Mesh.ARRAY_TEX_UV2] as PackedVector2Array):
		if f.y == float(AtelierBrush.Finish.FUR) and f.x == 0.0:
			thin_fur += 1
	_assert.call(thin_fur > 1000, "Atelier: wolf fur strands carry no ink (%d vertices)" % thin_fur)


static func _check_base(built: Dictionary, by_id: Dictionary, _assert: Callable) -> void:
	for id in OPTED_IN:
		var base: ArrayMesh = built[id].base
		var size := str(by_id[id].get("size", "medium"))
		var s := float(StatSculpt.SIZE[size])
		_assert.call(is_equal_approx(float(built[id].scale), s), "Atelier: %s recipe scale is StatSculpt.SIZE[%s]" % [id, size])
		var a := base.surface_get_arrays(0)
		var colors: PackedColorArray = a[Mesh.ARRAY_COLOR]
		var verts: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		var uv2: PackedVector2Array = a[Mesh.ARRAY_TEX_UV2]
		var reach := 0.0
		var low := INF
		var near_team := 0
		var top_ring := 0
		var inked := 0
		var earth_r := AtelierSculpt.EARTH_RADIUS * AtelierSculpt.board_scale(size)
		for i in verts.size():
			var r := Vector2(verts[i].x, verts[i].z).length()
			reach = maxf(reach, r)
			low = minf(low, verts[i].y)
			if uv2[i].x != 0.0:
				inked += 1
			var c := colors[i]
			if _is_team(c):
				if normals[i].y > 0.7 and r > earth_r:
					top_ring += 1
			elif c.r > 0.8 and c.b > 0.8 and c.g < 0.2:
				near_team += 1
		_assert.call(absf(reach - 0.43 * s) < 0.01 * s, "Atelier: %s base radius %.3f matches the board's 0.43 * %.2f" % [id, reach, s])
		_assert.call(absf(low) < 0.001, "Atelier: %s base sits on y = 0 (%.4f)" % [id, low])
		_assert.call(inked == 0, "Atelier: %s base has no outline weight (%d inked)" % [id, inked])
		_assert.call(near_team == 0, "Atelier: %s base has no shaded near-magenta that would miss the team repaint (%d)" % [id, near_team])
		# A ring of faction colour must face up outside the earth disc, or the
		# faction only shows as a hairline from the board camera.
		_assert.call(top_ring >= 96, "Atelier: %s base shows an upward faction ring outside the earth (%d vertices)" % [id, top_ring])


static func _check_identity(by_id: Dictionary, _assert: Callable) -> void:
	var wolf: Dictionary = by_id["wolf"].duplicate(true)
	var renamed: Dictionary = wolf.duplicate(true)
	renamed["id"] = "totally_other"
	renamed["name"] = "Another Name"
	var a := AtelierSculpt.build(wolf)
	var b := AtelierSculpt.build(renamed)
	_assert.call(a.figure == b.figure, "Atelier: a renamed copy reuses the same figure mesh")
	var first: PackedVector3Array = (a.figure as ArrayMesh).surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	AtelierSculpt.clear_cache()
	var again: PackedVector3Array = (AtelierSculpt.build(renamed).figure as ArrayMesh).surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	_assert.call(first == again, "Atelier: a cold rebuild of a renamed copy is vertex-identical")
	var strong: Dictionary = wolf.duplicate(true)
	strong.ability_scores["STR"] = int(strong.ability_scores.get("STR", 10)) + 6
	var c := AtelierSculpt.build(strong)
	var moved: PackedVector3Array = (c.figure as ArrayMesh).surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	_assert.call(moved != again, "Atelier: STR +6 changes the figure")
	_assert.call(c.base == a.base or c.base == AtelierSculpt.build(wolf).base, "Atelier: figures of one size share one base mesh")
	var hound: Dictionary = wolf.duplicate(true)
	hound.look.sculpt["hide"] = "bone"
	_assert.call(AtelierSculpt.build(hound).base == AtelierSculpt.build(wolf).base, "Atelier: a different medium figure shares the medium base")


static func _check_membrane(fig: ArrayMesh, _assert: Callable) -> void:
	# paint.gdshader culls back faces, so each membrane point needs a face
	# turned each way or the wing vanishes from one side.
	var a := fig.surface_get_arrays(0)
	var verts: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var uv2: PackedVector2Array = a[Mesh.ARRAY_TEX_UV2]
	var at := {}
	for i in verts.size():
		if uv2[i].y != float(AtelierBrush.Finish.MEMBRANE):
			continue
		var key := Vector3i((verts[i] * 2000.0).round())
		if not at.has(key):
			at[key] = []
		at[key].append(normals[i])
	var paired := 0
	for key in at:
		var ns: Array = at[key]
		var found := false
		for n1: Vector3 in ns:
			for n2: Vector3 in ns:
				if n1.dot(n2) < -0.5:
					found = true
		if found:
			paired += 1
	_assert.call(at.size() > 100 and paired >= at.size() * 0.95, "Atelier: dragon membranes are two-sided (%d of %d points)" % [paired, at.size()])


static func _check_board(host: Node, by_id: Dictionary, _assert: Callable) -> void:
	if host == null or not host.is_inside_tree():
		_assert.call(false, "Atelier: host node is in the scene tree")
		return
	var sculpted: Dictionary = by_id["goblin"].duplicate(true)
	sculpted["max_hp"] = 7
	sculpted["current_hp"] = 2
	var plain: Dictionary = sculpted.duplicate(true)
	plain.look.erase("sculpt")
	var room := {
		"cells": [[0, 0], [1, 0], [2, 0], [0, 1], [1, 1]],
		"monster_spawns": [[0, 0], [1, 0]],
	}
	var board := CombatBoard3D.new()
	host.add_child(board)
	board.load_from_room(room, [], [sculpted, plain])
	_assert.call(board.pieces.size() == 2, "Atelier: board spawns both goblins (%d)" % board.pieces.size())
	if board.pieces.size() == 2:
		var fig := board.pieces[0].node as MeshInstance3D
		var stat := board.pieces[1].node as MeshInstance3D
		var base := fig.get_node_or_null("Base") as MeshInstance3D if fig != null else null
		_assert.call(base != null and base.material_overlay == null and fig.material_overlay != null,
			"Atelier: board figure is outlined, its shared base child is not")
		if base != null:
			_assert.call(base.mesh == AtelierSculpt.build(sculpted).base, "Atelier: board base child uses the shared base mesh")
			var team: Vector3 = base.get_instance_shader_parameter("team_color")
			_assert.call(team.is_equal_approx(Vector3(CombatBoard3D.FOE_COLOR.r, CombatBoard3D.FOE_COLOR.g, CombatBoard3D.FOE_COLOR.b)),
				"Atelier: board base carries the faction colour")
			var base_hurt: Variant = base.get_instance_shader_parameter("hurt")
			var fig_hurt: Variant = fig.get_instance_shader_parameter("hurt")
			_assert.call(base_hurt != null and fig_hurt != null and float(base_hurt) == float(fig_hurt) and float(fig_hurt) > 0.0,
				"Atelier: bloodied state reaches the base (figure %s, base %s)" % [str(fig_hurt), str(base_hurt)])
		_assert.call(stat != null and stat.get_child_count() == 0 and not (board.pieces[1].recipe.get("parts", []) as Array).is_empty(),
			"Atelier: the same goblin without look.sculpt still builds through StatSculpt")
		_assert.call(is_equal_approx(float(board.pieces[0].r), float(board.pieces[1].r)),
			"Atelier: both paths give the same pick radius for one size")
		var vp := Vector2(1280, 720)
		board.fit_camera_to_rails(vp, 55.0, CombatBoard3D.DEFAULT_RAIL_MARGINS)
		var pc: Dictionary = board.pieces[0]
		var head: Vector3 = pc.pos + Vector3(0, float(pc.h) * 0.6, 0)
		var hit := board.pick_at_screen(board.project_world_point(head, vp), false, vp)
		_assert.call(bool(hit.hit) and str(hit.kind) == "piece" and hit.cell == pc.cell,
			"Atelier: clicking an atelier mini picks its cell (%s)" % str(hit))
	board.get_parent().remove_child(board)
	board.free()

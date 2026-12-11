## SdfForge (sculpted signed-distance builds of StatSculpt recipes): carve order, outward
## normals on a smooth union, faction base kept apart from the sculpt, outline direction,
## fallback on broken recipes, and MeshForge ignoring the carve flag.
## Small hand-written recipes at a coarse voxel so the checks stay fast.
class_name SdfForgeChecks
extends RefCounted

const VOXEL := 0.02


static func run(_assert: Callable) -> void:
	SdfForge.clear_cache()
	MeshForge.clear_cache()
	_check_carve_order(_assert)
	_check_union_normals(_assert)
	_check_faction_base_apart(_assert)
	_check_outline_direction(_assert)
	_check_broken_recipe(_assert)
	_check_meshforge_ignores_carve(_assert)


static func _mouth(carve: bool) -> Dictionary:
	var mouth := {"op": "ellipsoid", "mat": "ink", "at": [0, 0.5, 0.3], "size": [0.12, 0.12, 0.08]}
	if carve:
		mouth["carve"] = true
	return {"name": "sdf-check-mouth", "parts": [
		{"op": "ellipsoid", "mat": "skin", "at": [0, 0.5, 0], "size": [0.3, 0.3, 0.3]},
		mouth,
		{"op": "sweep", "mat": "bone", "path": [[0.0, 0.62, 0.24, 0.025], [0.0, 0.56, 0.3, 0.01]]},
	]}


## Vertices whose colour matches a pigment (vertex colours are stored at reduced precision).
static func _verts_of(mesh: ArrayMesh, mat: String) -> PackedVector3Array:
	var want: Color = StatSculpt.PIGMENTS[mat]
	var out := PackedVector3Array()
	for s in mesh.get_surface_count():
		var arr := mesh.surface_get_arrays(s)
		var P: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var C: PackedColorArray = arr[Mesh.ARRAY_COLOR]
		for i in P.size():
			if absf(C[i].r - want.r) + absf(C[i].g - want.g) + absf(C[i].b - want.b) < 0.03:
				out.append(P[i])
	return out


static func _check_carve_order(_assert: Callable) -> void:
	var cut := SdfForge.build(_mouth(true), StatSculpt.PIGMENTS, VOXEL)
	var bump := SdfForge.build(_mouth(false), StatSculpt.PIGMENTS, VOXEL)
	_assert.call(str(cut.error) == "" and str(bump.error) == "", "SdfForge: mouth recipes build without error (%s / %s)" % [cut.error, bump.error])
	# The body's front surface is at z = 0.3. A carve opens a pit below it; a plain part bulges above it.
	var deepest := INF
	for v in _verts_of(cut.mesh, "ink"):
		deepest = minf(deepest, v.z)
	var shallowest := INF
	for v in _verts_of(bump.mesh, "ink"):
		shallowest = minf(shallowest, v.z)
	_assert.call(deepest < 0.245, "SdfForge: a carve part cuts a pit into the parts before it (deepest mouth vertex z=%.3f, want < 0.245)" % deepest)
	_assert.call(shallowest > 0.26, "SdfForge: without carve the same part sits on the surface (shallowest mouth vertex z=%.3f, want > 0.26)" % shallowest)
	_assert.call(_verts_of(cut.mesh, "bone").size() > 20, "SdfForge: a part listed after a carve survives the cut (the tooth)")


static func _check_union_normals(_assert: Callable) -> void:
	# Two equal balls side by side: a hard union leaves a deep crease on top at x = 0.
	var rad := 0.15
	var centres := [Vector3(-0.13, 0.4, 0), Vector3(0.13, 0.4, 0)]
	var r := {"name": "sdf-check-union", "parts": [
		{"op": "ellipsoid", "mat": "skin", "at": [-0.13, 0.4, 0], "size": [rad, rad, rad]},
		{"op": "ellipsoid", "mat": "skin", "at": [0.13, 0.4, 0], "size": [rad, rad, rad]},
	]}
	var b := SdfForge.build(r, StatSculpt.PIGMENTS, VOXEL)
	var arr: Array = (b.mesh as ArrayMesh).surface_get_arrays(0)
	var P: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var N: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var inward := 0
	for i in P.size():
		var out := false
		for c: Vector3 in centres:
			if N[i].dot(P[i] - c) > 0.0:
				out = true
		if not out:
			inward += 1
	_assert.call(P.size() > 200 and inward == 0, "SdfForge: smooth-union normals point away from the parts (%d verts, %d inward)" % [P.size(), inward])
	_assert.call(StatSculptChecks._all_triangles_match_normals(b.mesh), "SdfForge: triangle winding agrees with vertex normals")
	# Melted, not stacked: across the crease (|x| < 0.012) the surface stands above the hard union's
	# highest point there (the hard union peaks at the window edge).
	var w := 0.012
	var hard_top := 0.4 + sqrt(rad * rad - (0.13 - w) * (0.13 - w))
	var top := -INF
	for p in P:
		if absf(p.x) < w and absf(p.z) < 0.04:
			top = maxf(top, p.y)
	_assert.call(top > hard_top + 0.008, "SdfForge: overlapping parts blend into one surface at the join (crease top %.3f, hard union %.3f)" % [top, hard_top])


static func _check_faction_base_apart(_assert: Callable) -> void:
	var r := {"name": "sdf-check-base", "parts": [
		{"op": "slab", "mat": "team", "outline": MeshForge.circle(24, 0.4), "levels": [[0.0, 1.0], [0.06, 1.0]]},
		{"op": "ellipsoid", "mat": "fur", "at": [0, 0.3, 0], "size": [0.2, 0.26, 0.2]},
	]}
	var b := SdfForge.build(r, StatSculpt.PIGMENTS, VOXEL)
	var mixed := 0
	var team_tris := 0
	for s in (b.mesh as ArrayMesh).get_surface_count():
		var arr := (b.mesh as ArrayMesh).surface_get_arrays(s)
		var C: PackedColorArray = arr[Mesh.ARRAY_COLOR]
		var I: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		for t in range(0, I.size(), 3):
			var n := 0
			for k in 3:
				var c := C[I[t + k]]
				if c.r > 0.99 and c.g < 0.01 and c.b > 0.99:
					n += 1
			if n == 3:
				team_tris += 1
			elif n > 0:
				mixed += 1
	_assert.call(team_tris > 50 and mixed == 0, "SdfForge: no triangle spans the faction base and the sculpt (%d base tris, %d mixed)" % [team_tris, mixed])


static func _check_outline_direction(_assert: Callable) -> void:
	var b := SdfForge.build(_mouth(true), StatSculpt.PIGMENTS, VOXEL)
	var m: ArrayMesh = b.mesh
	var has := (m.surface_get_format(0) & Mesh.ARRAY_FORMAT_CUSTOM0) != 0
	var bad := 0
	if has:
		var arr := m.surface_get_arrays(0)
		var cu: PackedFloat32Array = arr[Mesh.ARRAY_CUSTOM0]
		for i in range(0, cu.size(), 4):
			var n := Vector3(cu[i], cu[i + 1], cu[i + 2])
			if cu[i + 3] != 2.0 or absf(n.length() - 1.0) > 0.01:
				bad += 1
	_assert.call(has and bad == 0, "SdfForge: every vertex carries a unit outline direction flagged w=2 in CUSTOM0 (bad %d)" % bad)
	var plain := MeshForge.build(_mouth(true), StatSculpt.PIGMENTS)
	_assert.call(((plain.mesh as ArrayMesh).surface_get_format(0) & Mesh.ARRAY_FORMAT_CUSTOM0) == 0, "SdfForge: MeshForge meshes carry no CUSTOM0, so the outline keeps using NORMAL")


static func _check_broken_recipe(_assert: Callable) -> void:
	var r := {"name": "sdf-check-broken", "parts": [{"op": "ellipsoid", "mat": "no_such_paint", "size": [0.1, 0.1, 0.1]}]}
	var b := SdfForge.build(r, StatSculpt.PIGMENTS, VOXEL)
	_assert.call(str(b.error).contains("sdf-check-broken") and (b.mesh as ArrayMesh).get_surface_count() > 0, "SdfForge: a broken recipe falls back to the pawn and names the recipe (%s)" % b.error)


static func _check_meshforge_ignores_carve(_assert: Callable) -> void:
	MeshForge.clear_cache()
	var a := MeshForge.build(_mouth(true), StatSculpt.PIGMENTS)
	var b := MeshForge.build(_mouth(false), StatSculpt.PIGMENTS)
	_assert.call(a.error == "" and int(a.verts) == int(b.verts), "SdfForge: MeshForge draws a carve part like any other part (%d vs %d verts)" % [a.verts, b.verts])

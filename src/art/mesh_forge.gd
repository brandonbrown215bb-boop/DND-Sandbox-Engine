## MeshForge: recipe (list of parts) -> ArrayMesh.
## Supports ellipsoid, sweep (Catmull-Rom), slab, loft, and mirror_x.
## Y is up; 1 hex = 1 unit across.
## Vertex data: COLOR = pigment (a = 1 bare metal, a = 0.5 translucent),
## UV.x = cavity/AO, UV.y = glow, UV2.x = ink outline weight (part "ink", default 1).
## A part with "shade": false casts no cavity onto other parts (big shells, face details);
## "wash": false keeps a part clean of the cavity wash itself (small painted details).
## "carve": true is read by SdfForge only (the part cuts every part listed before it);
## MeshForge draws it like any other part.
## Geometry is cached by a stable SHA-256 hash of canonical recipe parts;
## faction, damage and selection stay on the instance (shader parameters).
class_name MeshForge
extends RefCounted

const MAX_PARTS := 80
const MAX_VERTS := 60000
const OPS := ["ellipsoid", "sweep", "slab", "loft"]

static var cache: Dictionary = {}
static var last_error: String = ""

var pos := PackedVector3Array()
var nrm := PackedVector3Array()
var col := PackedColorArray()
var glow := PackedFloat32Array()
var ink := PackedFloat32Array()
var _cur_ink := 1.0
var _cur_shade := true
var _cur_wash := true
var idx := PackedInt32Array()
var bounds: Array = [] # [part_start, part_end, center, half_extents]
var _tri_marks: Dictionary = {}
var _uv := PackedVector2Array()
var _uv2 := PackedVector2Array()
## Optional CUSTOM0 (x, y, z, 2): an outline direction that differs from the shading
## normal (SdfForge's grain-free normal). Empty for MeshForge's own meshes.
var _custom := PackedFloat32Array()


static func clear_cache() -> void:
	cache.clear()
	last_error = ""


## Computes a stable, order-independent SHA-256 cache key for a recipe's geometry
## and referenced pigments. Ignores non-geometry metadata such as name/why.
static func cache_key(recipe: Dictionary, pigments: Dictionary = {}) -> String:
	var parts: Variant = recipe.get("parts", [])
	var used_mats: Dictionary = {}
	if parts is Array and not pigments.is_empty():
		for p in parts:
			if p is Dictionary:
				var mat_name := str(p.get("mat", ""))
				if not used_mats.has(mat_name) and pigments.has(mat_name):
					var c: Color = pigments[mat_name]
					used_mats[mat_name] = [c.r, c.g, c.b, c.a]
	var canonical := {
		"parts": parts,
		"mats": used_mats,
	}
	return JSON.stringify(canonical, "", true).sha256_text()


## Loads a recipe JSON file from disk. Always tags the returned dictionary with
## "name" = path so validation errors identify the broken recipe file.
static func load_recipe(path: String) -> Dictionary:
	if path.is_empty():
		return {"name": "?", "load_error": "?: empty recipe path"}
	if not FileAccess.file_exists(path):
		return {"name": path, "load_error": "%s: recipe file not found" % path}
	var text := FileAccess.get_file_as_string(path)
	var parsed: Variant = JSON.parse_string(text)
	if not (parsed is Dictionary):
		return {"name": path, "load_error": "%s: invalid JSON recipe object" % path}
	var recipe: Dictionary = (parsed as Dictionary).duplicate(true)
	recipe["name"] = path
	return recipe


## Returns {mesh, verts, error, cache_key}.
## Broken recipes return the cached fallback pawn and name the broken recipe in error.
static func build(recipe: Dictionary, pigments: Dictionary) -> Dictionary:
	var err := validate(recipe, pigments)
	last_error = err
	if err != "":
		var scale := float(recipe.get("scale", 1.0))
		if scale <= 0.0 or not is_finite(scale):
			scale = 1.0
		var fb := _build_valid(fallback_recipe(scale), pigments)
		return {
			"mesh": fb.mesh,
			"verts": fb.verts,
			"error": err,
			"cache_key": fb.cache_key,
		}
	return _build_valid(recipe, pigments)


static func _build_valid(recipe: Dictionary, pigments: Dictionary) -> Dictionary:
	var key := cache_key(recipe, pigments)
	if cache.has(key):
		return cache[key]
	var f := MeshForge.new()
	for part in recipe.parts:
		f._part(part, pigments)
		if f.pos.size() > MAX_VERTS:
			var recipe_name := _recipe_label(recipe)
			var overflow_err := "%s: vertex count %d exceeds max %d" % [recipe_name, f.pos.size(), MAX_VERTS]
			last_error = overflow_err
			var fb := _build_valid(fallback_recipe(float(recipe.get("scale", 1.0))), pigments)
			return {
				"mesh": fb.mesh,
				"verts": fb.verts,
				"error": overflow_err,
				"cache_key": fb.cache_key,
			}
	f._cavity()
	var out := {
		"mesh": f._commit(),
		"verts": f.pos.size(),
		"error": "",
		"cache_key": key,
	}
	cache[key] = out
	return out


static func _recipe_label(recipe: Dictionary) -> String:
	return str(recipe.get("name", recipe.get("source", recipe.get("file", "?"))))


static func validate(recipe: Dictionary, pigments: Dictionary) -> String:
	var recipe_name := _recipe_label(recipe)
	var load_err := str(recipe.get("load_error", ""))
	if not load_err.is_empty():
		return load_err
	if not recipe.has("parts") or not (recipe.parts is Array):
		return "%s: no parts list" % recipe_name
	if recipe.parts.is_empty():
		return "%s: empty parts list" % recipe_name
	if recipe.parts.size() > MAX_PARTS:
		return "%s: %d parts (max %d)" % [recipe_name, recipe.parts.size(), MAX_PARTS]
	for i in recipe.parts.size():
		var p: Variant = recipe.parts[i]
		if not (p is Dictionary):
			return "%s part %d: not an object" % [recipe_name, i]
		var op := str(p.get("op", ""))
		if not OPS.has(op):
			return "%s part %d: unknown op '%s'" % [recipe_name, i, op]
		var mat := str(p.get("mat", ""))
		if not pigments.has(mat):
			return "%s part %d: unknown material '%s'" % [recipe_name, i, mat]
		var sides := int(p.get("sides", 10))
		if sides < 3 or sides > 32:
			return "%s part %d: sides %d out of 3..32" % [recipe_name, i, sides]
		match op:
			"ellipsoid":
				var sz: Variant = p.get("size")
				if not (sz is Array) or sz.size() != 3:
					return "%s part %d: ellipsoid needs size[3]" % [recipe_name, i]
				if float(sz[0]) <= 0.0 or float(sz[1]) <= 0.0 or float(sz[2]) <= 0.0:
					return "%s part %d: ellipsoid size must be positive" % [recipe_name, i]
			"sweep":
				var path: Variant = p.get("path")
				if not (path is Array) or path.size() < 2:
					return "%s part %d: sweep needs 2+ path rows" % [recipe_name, i]
				for row in path:
					if not (row is Array) or row.size() < 4:
						return "%s part %d: sweep path row needs 4 values" % [recipe_name, i]
				if p.has("ref"):
					var ref: Variant = p.get("ref")
					if not (ref is Array) or ref.size() != 3 or Vector3(float(ref[0]), float(ref[1]), float(ref[2])).length_squared() < 1e-8:
						return "%s part %d: sweep ref needs a non-zero [x, y, z]" % [recipe_name, i]
			"slab":
				var outline: Variant = p.get("outline")
				if not (outline is Array) or outline.size() < 3:
					return "%s part %d: slab needs 3+ outline points" % [recipe_name, i]
				for pt in outline:
					if not (pt is Array) or pt.size() < 2:
						return "%s part %d: slab outline point needs 2 values" % [recipe_name, i]
				var levels: Variant = p.get("levels")
				if not (levels is Array) or levels.size() < 2:
					return "%s part %d: slab needs 2+ levels" % [recipe_name, i]
				for lv in levels:
					if not (lv is Array) or lv.size() < 2:
						return "%s part %d: slab level needs 2 values" % [recipe_name, i]
			"loft":
				var rings: Variant = p.get("rings")
				if not (rings is Array) or rings.size() < 2:
					return "%s part %d: loft needs 2+ rings" % [recipe_name, i]
				if not (rings[0] is Array) or rings[0].size() < 3:
					return "%s part %d: loft rings need 3+ points" % [recipe_name, i]
				var ring_len: int = rings[0].size()
				for ring in rings:
					if not (ring is Array) or ring.size() != ring_len:
						return "%s part %d: loft rings must have equal length" % [recipe_name, i]
					for pt in ring:
						if not (pt is Array) or pt.size() < 3:
							return "%s part %d: loft ring point needs 3 values" % [recipe_name, i]
	return ""


static func fallback_recipe(scale: float = 1.0) -> Dictionary:
	# A plain pewter pawn: obviously "no look yet", still the right size.
	var s := scale if (scale > 0.0 and is_finite(scale)) else 1.0
	return {
		"name": "fallback",
		"scale": s,
		"parts": [
			{
				"op": "slab",
				"mat": "team",
				"sides": 3,
				"outline": circle(20, 0.42 * s),
				"levels": [[0, 1.0], [0.07 * s, 1.0], [0.09 * s, 0.93]],
			},
			{
				"op": "sweep",
				"mat": "pewter",
				"sides": 16,
				"subdivisions": 2,
				"path": [
					[0, 0.08 * s, 0, 0.28 * s],
					[0, 0.35 * s, 0, 0.16 * s],
					[0, 0.7 * s, 0, 0.1 * s],
					[0, 0.82 * s, 0, 0.16 * s],
					[0, 0.95 * s, 0, 0.001],
				],
			},
			{
				"op": "ellipsoid",
				"mat": "pewter",
				"at": [0, 1.02 * s, 0],
				"size": [0.17 * s, 0.17 * s, 0.17 * s],
			},
		],
	}


static func circle(n: int, r: float, phase: float = 0.0) -> Array:
	var out: Array = []
	for i in n:
		var a := TAU * float(i) / float(n) + phase
		out.append([cos(a) * r, sin(a) * r])
	return out


# ---------------------------------------------------------------- parts
func _part(p: Dictionary, pigments: Dictionary) -> void:
	var start := pos.size()
	var c: Color = pigments[str(p.mat)]
	var g := float(p.get("glow", 0.0))
	_cur_ink = clampf(float(p.get("ink", 1.0)), 0.0, 1.0)
	_cur_shade = bool(p.get("shade", true))
	_cur_wash = bool(p.get("wash", true))
	match str(p.op):
		"ellipsoid":
			_ellipsoid(p, c, g)
		"sweep":
			_sweep(p, c, g)
		"slab":
			_slab(p, c, g)
		"loft":
			_loft(p, c, g)
	var end := pos.size()
	_transform(start, end, p)
	_record(start, end)
	if p.has("mirror_x"):
		var s2 := pos.size()
		var mx := float(p.mirror_x)
		var tri_start := idx.size()
		for i in range(start, end):
			var v := pos[i]
			pos.append(Vector3(2.0 * mx - v.x, v.y, v.z))
			var n := nrm[i]
			nrm.append(Vector3(-n.x, n.y, n.z))
			col.append(col[i])
			glow.append(glow[i])
			ink.append(ink[i])
		# Copy this part's triangles with flipped winding (mirroring flips handedness).
		var t0 := _tri_start_for(start)
		for t in range(t0, tri_start, 3):
			idx.append(idx[t] - start + s2)
			idx.append(idx[t + 2] - start + s2)
			idx.append(idx[t + 1] - start + s2)
		_record(s2, pos.size())


func _tri_start_for(vstart: int) -> int:
	return int(_tri_marks.get(vstart, 0))


func _begin() -> int:
	_tri_marks[pos.size()] = idx.size()
	return pos.size()


func _record(a: int, b: int) -> void:
	if b <= a:
		return
	var lo := pos[a]
	var hi := pos[a]
	for i in range(a, b):
		lo = lo.min(pos[i])
		hi = hi.max(pos[i])
	var half := (hi - lo) * 0.5
	bounds.append([a, b, (lo + hi) * 0.5, half, _cur_shade, _cur_wash])


func _transform(a: int, b: int, p: Dictionary) -> void:
	if not p.has("rot") and not p.has("at_after"):
		return
	var r: Array = p.get("rot", [0, 0, 0])
	var basis := Basis.from_euler(Vector3(deg_to_rad(float(r[0])), deg_to_rad(float(r[1])), deg_to_rad(float(r[2]))))
	var pivot := _v3(p.get("pivot", [0, 0, 0]))
	var move := _v3(p.get("at_after", [0, 0, 0]))
	for i in range(a, b):
		pos[i] = basis * (pos[i] - pivot) + pivot + move
		nrm[i] = (basis * nrm[i]).normalized()


func _v3(a: Variant) -> Vector3:
	return Vector3(float(a[0]), float(a[1]), float(a[2]))


func _add(v: Vector3, n: Vector3, c: Color, g: float) -> void:
	pos.append(v)
	nrm.append(n)
	col.append(c)
	glow.append(g)
	ink.append(_cur_ink)


## rows x sides grid, stitched into a closed tube.
func _stitch(base: int, rows: int, sides: int) -> void:
	for r in rows - 1:
		for i in sides:
			var a := base + r * sides + i
			var b := base + r * sides + (i + 1) % sides
			idx.append_array([a, b + sides, b, a, a + sides, b + sides])


func _ellipsoid(p: Dictionary, c: Color, g: float) -> void:
	var at := _v3(p.get("at", [0, 0, 0]))
	var s := _v3(p.size)
	var sides := int(p.get("sides", 14))
	var levels := int(p.get("levels", 9))
	var base := _begin()
	for l in levels + 1:
		var phi := PI * float(l) / float(levels)
		for i in sides:
			var a := TAU * float(i) / float(sides)
			var u := Vector3(sin(phi) * cos(a), cos(phi), sin(phi) * sin(a))
			_add(at + u * s, (u / s).normalized(), c, g)
	_stitch(base, levels + 1, sides)


func _catmull(rows: Array, sub: int) -> Array:
	if sub <= 1 or rows.size() < 3:
		return rows
	var out: Array = []
	for i in rows.size() - 1:
		var p0: Vector4 = rows[maxi(0, i - 1)]
		var p1: Vector4 = rows[i]
		var p2: Vector4 = rows[i + 1]
		var p3: Vector4 = rows[mini(rows.size() - 1, i + 2)]
		for j in sub:
			var t := float(j) / float(sub)
			out.append(0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t * t + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t * t * t))
	out.append(rows[-1])
	return out


func _sweep(p: Dictionary, c: Color, g: float) -> void:
	var raw: Array = []
	for r in p.path:
		raw.append(Vector4(float(r[0]), float(r[1]), float(r[2]), maxf(float(r[3]), 0.004)))
	var rows := _catmull(raw, int(p.get("subdivisions", 3)))
	var sides := int(p.get("sides", 10))
	var flat := float(p.get("flatten", 1.0))
	var n := rows.size()
	var base := _begin()
	# A fixed reference axis keeps the tube from twisting; swap it if the path runs along it.
	# A part may name its own ("ref": [0, 1, 0] for a coil lying flat, which turns through
	# both x and z and would pinch against either horizontal axis).
	var ref := Vector3(0, 0, 1)
	if p.has("ref"):
		ref = _v3(p.ref).normalized()
	else:
		for i in n - 1:
			var d: Vector4 = rows[i + 1] - rows[i]
			var dv := Vector3(d.x, d.y, d.z)
			if dv.length_squared() > 1e-10 and absf(dv.normalized().dot(ref)) > 0.97:
				ref = Vector3(1, 0, 0)
	for i in n:
		var a: Vector4 = rows[maxi(0, i - 1)]
		var b: Vector4 = rows[mini(n - 1, i + 1)]
		var tan := Vector3(b.x - a.x, b.y - a.y, b.z - a.z).normalized()
		if tan.length_squared() < 1e-10:
			tan = Vector3.UP
		var across := ref.cross(tan).normalized()
		if across.length_squared() < 1e-10:
			across = Vector3.RIGHT
		var up := tan.cross(across).normalized()
		var r: Vector4 = rows[i]
		var ctr := Vector3(r.x, r.y, r.z)
		for k in sides:
			var ang := TAU * float(k) / float(sides)
			var dir := across * cos(ang) + up * sin(ang) * flat
			var nn := (across * cos(ang) + up * sin(ang) / flat).normalized()
			_add(ctr + dir * r.w, nn, c, g)
	_stitch(base, n, sides)
	# Flat-shaded end caps so thick tubes aren't hollow and cap normals point strictly outward.
	for end: int in [0, n - 1]:
		var r: Vector4 = rows[end]
		if r.w < 0.01:
			continue
		var a: Vector4 = rows[maxi(0, end - 1)]
		var b: Vector4 = rows[mini(n - 1, end + 1)]
		var cap_n := Vector3(b.x - a.x, b.y - a.y, b.z - a.z).normalized() * (-1.0 if end == 0 else 1.0)
		if cap_n.length_squared() < 1e-10:
			cap_n = Vector3.DOWN if end == 0 else Vector3.UP
		var ci := pos.size()
		_add(Vector3(r.x, r.y, r.z), cap_n, c, g)
		var ring_start := pos.size()
		for k in sides:
			_add(pos[base + end * sides + k], cap_n, c, g)
		for k in sides:
			var i0 := ring_start + k
			var i1 := ring_start + (k + 1) % sides
			if end == 0:
				idx.append_array([ci, i0, i1])
			else:
				idx.append_array([ci, i1, i0])


## Convex outline (x,z), extruded through levels [[y, scale]...]; flat-shaded, top and bottom caps.
func _slab(p: Dictionary, c: Color, g: float) -> void:
	var at := _v3(p.get("at", [0, 0, 0]))
	var ol: Array = p.outline
	var lv: Array = p.levels
	var m := ol.size()
	_begin()
	for L in lv.size() - 1:
		var y0 := float(lv[L][0])
		var s0 := float(lv[L][1])
		var y1 := float(lv[L + 1][0])
		var s1 := float(lv[L + 1][1])
		for i in m:
			var a: Array = ol[i]
			var b: Array = ol[(i + 1) % m]
			var q0 := at + Vector3(float(a[0]) * s0, y0, float(a[1]) * s0)
			var q1 := at + Vector3(float(b[0]) * s0, y0, float(b[1]) * s0)
			var q2 := at + Vector3(float(b[0]) * s1, y1, float(b[1]) * s1)
			var q3 := at + Vector3(float(a[0]) * s1, y1, float(a[1]) * s1)
			var fn := (q1 - q0).cross(q3 - q0).normalized()
			if fn.length() < 0.5:
				fn = (q2 - q1).cross(q3 - q1).normalized()
			var mid := (q0 + q1 + q2 + q3) * 0.25 - Vector3(at.x, _mid_y(q0, q2), at.z)
			if fn.dot(mid) < 0.0:
				fn = -fn
			var k := pos.size()
			for q in [q0, q1, q2, q3]:
				_add(q, fn, c, g)
			idx.append_array([k, k + 2, k + 1, k, k + 3, k + 2])
	var ytop := float(lv[-1][0])
	var stop := float(lv[-1][1])
	var k0 := pos.size()
	for i in m:
		var a: Array = ol[i]
		_add(at + Vector3(float(a[0]) * stop, ytop, float(a[1]) * stop), Vector3.UP, c, g)
	for i in range(1, m - 1):
		idx.append_array([k0, k0 + i + 1, k0 + i])
	var ybot := float(lv[0][0])
	var sbot := float(lv[0][1])
	var k1 := pos.size()
	for i in m:
		var a: Array = ol[i]
		_add(at + Vector3(float(a[0]) * sbot, ybot, float(a[1]) * sbot), Vector3.DOWN, c, g)
	for i in range(1, m - 1):
		idx.append_array([k1, k1 + i, k1 + i + 1])


func _mid_y(a: Vector3, b: Vector3) -> float:
	return (a.y + b.y) * 0.5


## Equal-length rings joined into a tube with outward-oriented smooth normals, capped.
func _loft(p: Dictionary, c: Color, g: float) -> void:
	var rings: Array = p.rings
	var n := rings.size()
	var sides: int = rings[0].size()
	var base := _begin()
	var acc: Array[Vector3] = []
	acc.resize(n * sides)
	for r in n:
		for k in sides:
			_add(_v3(rings[r][k]), Vector3.ZERO, c, g)
			acc[r * sides + k] = Vector3.ZERO
	var t0 := idx.size()
	_stitch(base, n, sides)
	for t in range(t0, idx.size(), 3):
		var a := idx[t]
		var b := idx[t + 1]
		var d := idx[t + 2]
		var fn := (pos[d] - pos[a]).cross(pos[b] - pos[a])
		for v in [a, b, d]:
			acc[v - base] += fn
	var ctrs: Array[Vector3] = []
	for r in n:
		var cc := Vector3.ZERO
		for k in sides:
			cc += pos[base + r * sides + k]
		ctrs.append(cc / float(sides))
	for i in n * sides:
		var radial := pos[base + i] - ctrs[i / sides]
		var nn := acc[i].normalized() if acc[i].length_squared() > 1e-12 else radial.normalized()
		if nn.length_squared() < 1e-12:
			nn = Vector3.UP
		if nn.dot(radial) < 0.0:
			nn = -nn
		nrm[base + i] = nn
	# Flat-shaded end caps with exact outward normals.
	for end: int in [0, n - 1]:
		var ctr: Vector3 = ctrs[end]
		var cap_n := (ctr - ctrs[1 if end == 0 else n - 2]).normalized()
		if cap_n.length_squared() < 1e-12:
			cap_n = Vector3.DOWN if end == 0 else Vector3.UP
		var ci := pos.size()
		_add(ctr, cap_n, c, g)
		var ring_start := pos.size()
		for k in sides:
			_add(pos[base + end * sides + k], cap_n, c, g)
		for k in sides:
			var i0 := ring_start + k
			var i1 := ring_start + (k + 1) % sides
			if end == 0:
				idx.append_array([ci, i1, i0])
			else:
				idx.append_array([ci, i0, i1])


# ---------------------------------------------------------------- cavity
## Cheap cavity/AO: a vertex that sits inside or near another part's bounds is in a
## crease (neck, armpit, joint) and gets the dark wash; low vertices get ground AO.
func _cavity() -> void:
	var ao := PackedFloat32Array()
	ao.resize(pos.size())
	var top := 0.001
	for v in pos:
		top = maxf(top, v.y)
	for bi in bounds.size():
		var a: int = bounds[bi][0]
		var b: int = bounds[bi][1]
		var washed := bool(bounds[bi][5])
		for i in range(a, b):
			var v := pos[i]
			var occ := 0.0
			for bj in bounds.size():
				if bj == bi or not bool(bounds[bj][4]):
					continue
				var c: Vector3 = bounds[bj][2]
				var h: Vector3 = bounds[bj][3]
				var q := (v - c).abs() / (h + Vector3(0.05, 0.05, 0.05))
				var d := maxf(q.x, maxf(q.y, q.z))
				occ += clampf(1.25 - d, 0.0, 0.6)
			if not washed:
				occ = 0.0
			var ground := clampf(v.y / (0.18 * top), 0.0, 1.0)
			ao[i] = clampf(1.0 - occ * 0.55, 0.35, 1.0) * lerpf(0.7, 1.0, ground)
	var uv := PackedVector2Array()
	uv.resize(pos.size())
	for i in pos.size():
		uv[i] = Vector2(ao[i], glow[i])
	_uv = uv
	_uv2.resize(pos.size())
	for i in pos.size():
		_uv2[i] = Vector2(ink[i], 0.0)


func _commit() -> ArrayMesh:
	# Godot front faces are clockwise. Orient every triangle to agree with its
	# vertex normals, so ops and mirrors can't leave an inside-out face.
	for t in range(0, idx.size(), 3):
		var a := pos[idx[t]]
		var b := pos[idx[t + 1]]
		var c := pos[idx[t + 2]]
		var n := nrm[idx[t]] + nrm[idx[t + 1]] + nrm[idx[t + 2]]
		if (c - a).cross(b - a).dot(n) < 0.0:
			var tmp := idx[t + 1]
			idx[t + 1] = idx[t + 2]
			idx[t + 2] = tmp
	# surface "paint" = opaque paint, surface "glass" = translucent pigment (0 < a < 1), if any.
	var solid := PackedInt32Array()
	var glass := PackedInt32Array()
	for t in range(0, idx.size(), 3):
		var a := col[idx[t]].a
		var dst := glass if (a > 0.05 and a < 0.95) else solid
		dst.append(idx[t])
		dst.append(idx[t + 1])
		dst.append(idx[t + 2])
	var m := ArrayMesh.new()
	for which in 2:
		var list: PackedInt32Array = solid if which == 0 else glass
		if list.is_empty():
			continue
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = pos
		arr[Mesh.ARRAY_NORMAL] = nrm
		arr[Mesh.ARRAY_COLOR] = col
		arr[Mesh.ARRAY_TEX_UV] = _uv
		arr[Mesh.ARRAY_TEX_UV2] = _uv2
		arr[Mesh.ARRAY_INDEX] = list
		var flags := 0
		if _custom.size() == pos.size() * 4:
			arr[Mesh.ARRAY_CUSTOM0] = _custom
			flags = Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, flags)
		m.surface_set_name(m.get_surface_count() - 1, "glass" if which == 1 else "paint")
	return m

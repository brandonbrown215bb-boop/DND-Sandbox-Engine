## SdfForge (spike): the same recipe MeshForge reads, sculpted as one signed-distance
## field instead of stacked primitive meshes. Parts melt into each other with a smooth
## union whose radius follows each part's size, a per-pigment surface grain (fur, scale,
## stone, bark) is carved into the field, and the surface is meshed with surface nets.
## Cavity comes from the field itself (how much solid sits just above each point), so
## creases and grain grooves take the wash the way a painted mini does.
## Output matches MeshForge: COLOR = pigment, UV.x = cavity, UV.y = glow, UV2.x = ink;
## surfaces "paint" and "glass". Recipes are validated by MeshForge.validate.
class_name SdfForge
extends RefCounted

const VOXEL := 0.012
const COARSE := 16 # level-1 block, in cells
const FINE := 4 # level-2 block, in cells
const MAX_POINTS := 16_000_000
const UNSET := 1099511627776.0 # 2^40: exact in float32, so packed-array reads compare equal

enum { ELLIPSOID, TUBE, SLAB, SHEET }
enum { SMOOTH, FUR, SCALES, STONE, BARK }

## Pigment -> grain carved into the surface. Keyed by paint, never by monster.
const GRAIN := {
	"fur": FUR,
	"red_scale": SCALES,
	"scale_brass": SCALES,
	"scale_copper": SCALES,
	"scale_blue": SCALES,
	"scale_green": SCALES,
	"scale_silver": SCALES,
	"stone_grey": STONE,
	"bark": BARK,
	"horn": BARK,
}
## grain -> [amplitude, period] in board units (1 hex = 1).
const GRAIN_SHAPE := {
	FUR: [0.007, 0.085],
	SCALES: [0.0055, 0.052],
	STONE: [0.008, 0.075],
	BARK: [0.006, 0.05],
}

static var cache: Dictionary = {}
static var last_stats: Dictionary = {}


class Prim:
	var kind := 0
	var inv := Transform3D.IDENTITY
	var has_inv := false
	var mirror := false
	var mx := 0.0
	var c := Vector3.ZERO
	var r := Vector3.ONE
	var sa := PackedVector3Array()
	var sb := PackedVector3Array()
	var sm := PackedVector3Array() # segment bounding-sphere centres
	var sr := PackedFloat32Array() # and radii, for skipping far segments
	var ra := PackedFloat32Array()
	var rb := PackedFloat32Array()
	var circle_r := -1.0
	var poly := PackedVector2Array()
	var lv_y := PackedFloat32Array()
	var lv_s := PackedFloat32Array()
	var t0 := Vector3.ZERO
	var t1 := Vector3.ZERO
	var t2 := Vector3.ZERO
	var thick := 0.0
	var lo := Vector3.ZERO
	var hi := Vector3.ZERO
	var k := 0.0
	var col := Color.WHITE
	var glow := 0.0
	var ink := 1.0
	var wash := true
	var grain := 0
	var gscale := 1.0 # grain fades on thin parts (tentacles, horns) so they don't turn to pipe cleaner
	var carve := false


static func clear_cache() -> void:
	cache.clear()


## Returns {mesh, verts, error, cache_key, ms}. Broken recipes fall back exactly as MeshForge does.
static func build(recipe: Dictionary, pigments: Dictionary, voxel: float = VOXEL) -> Dictionary:
	var err := MeshForge.validate(recipe, pigments)
	if err != "":
		return MeshForge.build(recipe, pigments)
	var key := "sdf:%s:%s" % [str(voxel), MeshForge.cache_key(recipe, pigments)]
	if cache.has(key):
		return cache[key]
	var t := Time.get_ticks_usec()
	# Three fields meshed apart: the sculpt, translucent parts, and the faction-coloured
	# base (the shader swaps that colour only on an exact match, so no triangle may span it).
	var solid: Array[Prim] = []
	var glass: Array[Prim] = []
	var team: Array[Prim] = []
	for p in recipe.parts:
		for pr in _prims(p, pigments, voxel):
			var a := pr.col.a
			if pr.col.r > 0.99 and pr.col.g < 0.01 and pr.col.b > 0.99:
				team.append(pr)
			elif a > 0.05 and a < 0.95:
				glass.append(pr)
			else:
				solid.append(pr)
	var f := MeshForge.new()
	var stats := {}
	for group_i in 3:
		var group: Array[Prim] = [solid, glass, team][group_i]
		if group.is_empty():
			continue
		var s := SdfForge.new()
		var e := s._mesh(group, voxel, f)
		if e != "":
			MeshForge.last_error = "%s: %s" % [MeshForge._recipe_label(recipe), e]
			return MeshForge.build(MeshForge.fallback_recipe(float(recipe.get("scale", 1.0))), pigments)
		for k in s.stats:
			stats[k] = int(stats.get(k, 0)) + int(s.stats[k])
	var out := {
		"mesh": f._commit(),
		"verts": f.pos.size(),
		"error": "",
		"cache_key": key,
		"ms": float(Time.get_ticks_usec() - t) / 1000.0,
	}
	stats["ms"] = out.ms
	stats["verts"] = out.verts
	last_stats = stats
	cache[key] = out
	return out


# ---------------------------------------------------------------- recipe -> primitives
static func _prims(p: Dictionary, pigments: Dictionary, voxel: float) -> Array[Prim]:
	var pr := Prim.new()
	var c: Color = pigments[str(p.mat)]
	pr.col = c
	pr.glow = float(p.get("glow", 0.0))
	pr.ink = clampf(float(p.get("ink", 1.0)), 0.0, 1.0)
	pr.wash = bool(p.get("wash", true))
	pr.grain = int(GRAIN.get(str(p.mat), SMOOTH))
	pr.carve = bool(p.get("carve", false))
	var body := 0.0 # characteristic thickness, for grain fade
	var thin := voxel * 0.55
	var local_pts := PackedVector3Array()
	var pad := 0.0
	match str(p.op):
		"ellipsoid":
			pr.kind = ELLIPSOID
			pr.c = _v3(p.get("at", [0, 0, 0]))
			var s := _v3(p.size)
			pr.r = Vector3(maxf(s.x, thin), maxf(s.y, thin), maxf(s.z, thin))
			local_pts.append(pr.c - pr.r)
			local_pts.append(pr.c + pr.r)
			pr.k = 0.45 * minf(pr.r.x, minf(pr.r.y, pr.r.z))
			body = minf(pr.r.x, minf(pr.r.y, pr.r.z))
		"sweep":
			pr.kind = TUBE
			var raw: Array = []
			for row in p.path:
				raw.append(Vector4(float(row[0]), float(row[1]), float(row[2]), maxf(float(row[3]), thin)))
			var rows: Array = MeshForge.new()._catmull(raw, int(p.get("subdivisions", 3)))
			var radii: Array[float] = []
			for i in rows.size():
				var q: Vector4 = rows[i]
				local_pts.append(Vector3(q.x, q.y, q.z))
				pad = maxf(pad, q.w)
				radii.append(q.w)
				if i == 0:
					continue
				var a: Vector4 = rows[i - 1]
				pr.sa.append(Vector3(a.x, a.y, a.z))
				pr.sb.append(Vector3(q.x, q.y, q.z))
				pr.ra.append(maxf(a.w, thin))
				pr.rb.append(maxf(q.w, thin))
			if pr.sa.is_empty():
				var q: Vector4 = rows[0]
				pr.sa.append(Vector3(q.x, q.y, q.z))
				pr.sb.append(Vector3(q.x, q.y, q.z) + Vector3(0, 1e-4, 0))
				pr.ra.append(q.w)
				pr.rb.append(q.w)
			for i in pr.sa.size():
				pr.sm.append((pr.sa[i] + pr.sb[i]) * 0.5)
				pr.sr.append((pr.sb[i] - pr.sa[i]).length() * 0.5 + maxf(pr.ra[i], pr.rb[i]))
			radii.sort()
			pr.k = 0.5 * radii[radii.size() / 2]
			body = radii[radii.size() / 2]
		"slab":
			pr.kind = SLAB
			pr.c = _v3(p.get("at", [0, 0, 0]))
			var ol: Array = p.outline
			var rmin := INF
			var rmax := 0.0
			for o in ol:
				var v := Vector2(float(o[0]), float(o[1]))
				pr.poly.append(v)
				rmin = minf(rmin, v.length())
				rmax = maxf(rmax, v.length())
			if ol.size() >= 12 and rmax - rmin < 1e-4 * maxf(rmax, 1e-6):
				pr.circle_r = rmax
			var smax := 0.0
			for L in p.levels:
				pr.lv_y.append(float(L[0]))
				pr.lv_s.append(maxf(float(L[1]), 1e-4))
				smax = maxf(smax, float(L[1]))
			local_pts.append(pr.c + Vector3(-rmax * smax, pr.lv_y[0], -rmax * smax))
			local_pts.append(pr.c + Vector3(rmax * smax, pr.lv_y[-1], rmax * smax))
			var h := absf(pr.lv_y[-1] - pr.lv_y[0])
			pr.k = 0.0 if str(p.mat) == "team" else 0.18 * minf(h, rmin * smax)
			body = minf(h, rmin * smax)
		"loft":
			pr.kind = SHEET
			var rings: Array = p.rings
			pr.t0 = _v3(rings[0][0])
			pr.t1 = _v3(rings[0][1])
			pr.t2 = _v3(rings[0][2])
			var off := 0.0
			for k in 3:
				off = maxf(off, (_v3(rings[-1][k]) - _v3(rings[0][k])).length())
			pr.thick = maxf(off * 0.5, voxel * 1.1) # thinner sheets get holed by the mesher
			for v in [pr.t0, pr.t1, pr.t2]:
				local_pts.append(v)
			pad = pr.thick
			pr.k = 0.0
	pr.k = clampf(pr.k, 0.0, 0.08)
	pr.gscale = clampf(body / 0.07, 0.15, 1.0)
	# rot / pivot / at_after, as MeshForge._transform applies them
	var fwd := Transform3D.IDENTITY
	if p.has("rot") or p.has("at_after"):
		var rr: Array = p.get("rot", [0, 0, 0])
		var basis := Basis.from_euler(Vector3(deg_to_rad(float(rr[0])), deg_to_rad(float(rr[1])), deg_to_rad(float(rr[2]))))
		var pivot := _v3(p.get("pivot", [0, 0, 0]))
		var move := _v3(p.get("at_after", [0, 0, 0]))
		fwd = Transform3D(basis, -(basis * pivot) + pivot + move)
		pr.inv = fwd.affine_inverse()
		pr.has_inv = true
	var lo := Vector3(INF, INF, INF)
	var hi := -lo
	var ab := AABB(local_pts[0], Vector3.ZERO)
	for v in local_pts:
		ab = ab.expand(v)
	ab = ab.grow(pad)
	for i in 8:
		var w := fwd * ab.get_endpoint(i)
		lo = lo.min(w)
		hi = hi.max(w)
	pr.lo = lo
	pr.hi = hi
	var out: Array[Prim] = [pr]
	if p.has("mirror_x"):
		var m := _copy(pr)
		m.mirror = true
		m.mx = float(p.mirror_x)
		m.lo = Vector3(2.0 * m.mx - hi.x, lo.y, lo.z)
		m.hi = Vector3(2.0 * m.mx - lo.x, hi.y, hi.z)
		out.append(m)
	return out


static func _copy(a: Prim) -> Prim:
	var b := Prim.new()
	for prop in ["kind", "inv", "has_inv", "mirror", "mx", "c", "r", "sa", "sb", "sm", "sr", "ra", "rb", "circle_r", "poly", "lv_y", "lv_s", "t0", "t1", "t2", "thick", "lo", "hi", "k", "col", "glow", "ink", "wash", "grain", "gscale", "carve"]:
		b.set(prop, a.get(prop))
	return b


static func _v3(a: Variant) -> Vector3:
	return Vector3(float(a[0]), float(a[1]), float(a[2]))


# ---------------------------------------------------------------- distance functions
static func _round_cone(p: Vector3, a: Vector3, b: Vector3, r1: float, r2: float) -> float:
	var ba := b - a
	var l2 := ba.length_squared()
	var rr := r1 - r2
	var a2 := l2 - rr * rr
	if a2 <= 1e-12:
		return minf((p - a).length() - r1, (p - b).length() - r2)
	var il2 := 1.0 / l2
	var pa := p - a
	var y := pa.dot(ba)
	var z := y - l2
	var xv := pa * l2 - ba * y
	var x2 := xv.length_squared()
	var y2 := y * y * l2
	var z2 := z * z * l2
	var k := signf(rr) * rr * rr * x2
	if signf(z) * a2 * z2 > k:
		return sqrt(x2 + z2) * il2 - r2
	if signf(y) * a2 * y2 < k:
		return sqrt(x2 + y2) * il2 - r1
	return (sqrt(x2 * a2 * il2) + y * rr) * il2 - r1


static func _ellipsoid(p: Vector3, r: Vector3) -> float:
	var k0 := (p / r).length()
	var k1 := (p / (r * r)).length()
	if k1 < 1e-9:
		return -minf(r.x, minf(r.y, r.z))
	return k0 * (k0 - 1.0) / k1


static func _polygon(p: Vector2, v: PackedVector2Array) -> float:
	var n := v.size()
	var d := (p - v[0]).length_squared()
	var s := 1.0
	var j := n - 1
	for i in n:
		var e := v[j] - v[i]
		var w := p - v[i]
		var b := w - e * clampf(w.dot(e) / e.length_squared(), 0.0, 1.0)
		d = minf(d, b.length_squared())
		var c1 := p.y >= v[i].y
		var c2 := p.y < v[j].y
		var c3 := e.x * w.y > e.y * w.x
		if (c1 and c2 and c3) or (not c1 and not c2 and not c3):
			s = -s
		j = i
	return s * sqrt(d)


static func _triangle(p: Vector3, a: Vector3, b: Vector3, c: Vector3) -> float:
	var ba := b - a
	var pa := p - a
	var cb := c - b
	var pb := p - b
	var ac := a - c
	var pc := p - c
	var nor := ba.cross(ac)
	var inside := signf(ba.cross(nor).dot(pa)) + signf(cb.cross(nor).dot(pb)) + signf(ac.cross(nor).dot(pc))
	if inside < 2.0:
		var e1 := ba * clampf(ba.dot(pa) / ba.length_squared(), 0.0, 1.0) - pa
		var e2 := cb * clampf(cb.dot(pb) / cb.length_squared(), 0.0, 1.0) - pb
		var e3 := ac * clampf(ac.dot(pc) / ac.length_squared(), 0.0, 1.0) - pc
		return sqrt(minf(e1.length_squared(), minf(e2.length_squared(), e3.length_squared())))
	var nd := nor.dot(pa)
	return sqrt(nd * nd / nor.length_squared())


static func _prim_dist(pr: Prim, p: Vector3) -> float:
	var q := p
	if pr.mirror:
		q.x = 2.0 * pr.mx - q.x
	if pr.has_inv:
		q = pr.inv * q
	match pr.kind:
		ELLIPSOID:
			return _ellipsoid(q - pr.c, pr.r)
		TUBE:
			var d := INF
			for i in pr.sa.size():
				if (q - pr.sm[i]).length() - pr.sr[i] > d:
					continue
				d = minf(d, _round_cone(q, pr.sa[i], pr.sb[i], pr.ra[i], pr.rb[i]))
			return d
		SLAB:
			var l := q - pr.c
			var n := pr.lv_y.size()
			var y := clampf(l.y, pr.lv_y[0], pr.lv_y[n - 1])
			var s := pr.lv_s[n - 1]
			for i in n - 1:
				if y <= pr.lv_y[i + 1]:
					var span := pr.lv_y[i + 1] - pr.lv_y[i]
					var t := 0.0 if span <= 1e-9 else (y - pr.lv_y[i]) / span
					s = lerpf(pr.lv_s[i], pr.lv_s[i + 1], t)
					break
			var xz := Vector2(l.x, l.z)
			var d2 := 0.0
			if pr.circle_r > 0.0:
				d2 = xz.length() - pr.circle_r * s
			else:
				d2 = _polygon(xz / s, pr.poly) * s
			var dy := maxf(pr.lv_y[0] - l.y, l.y - pr.lv_y[n - 1])
			return minf(maxf(d2, dy), 0.0) + Vector2(maxf(d2, 0.0), maxf(dy, 0.0)).length()
		SHEET:
			return _triangle(q, pr.t0, pr.t1, pr.t2) - pr.thick
	return INF


static func _grain(kind: int, p: Vector3) -> float:
	var shape: Array = GRAIN_SHAPE[kind]
	var amp: float = shape[0]
	var w: float = TAU / float(shape[1])
	match kind:
		FUR:
			# Overlapping locks that hang downhill: rounded lobes split by sharp V grooves,
			# each lock swelling toward a lip that overhangs the one below it.
			var u := w * (p.x * 0.8 + p.z * 0.6) + 1.4 * sin(w * 0.35 * p.y + 0.9 * sin(w * 0.5 * p.x))
			var lane := floorf(u / PI)
			var lobe := absf(sin(u))
			var t := fposmod(-p.y * w * 0.13 + 0.37 * lane + 0.13 * lane * lane, 1.0)
			# swell toward the lip, then roll it under over the last fifth (a hard step aliases)
			var swell := t * (1.0 - smoothstep(0.8, 1.0, t))
			return -amp * (sqrt(lobe) * (0.3 + 0.7 * swell) * 1.4 - 0.5)
		SCALES:
			# a skewed lattice of domed scales, grooves between them take the wash
			var q := Vector3(p.x + 0.5 * p.y, p.y, p.z + 0.5 * p.x) * w
			var v := absf(sin(q.x) * sin(q.y) * sin(q.z))
			return -amp * (pow(v, 0.25) - 0.55)
		STONE:
			# dripstone strata: wavy ledges stacked up the height, with a few broad lumps
			var band := sin(w * (p.y + 0.012 * sin(0.6 * w * p.x) + 0.01 * sin(0.5 * w * p.z + 1.0)))
			var ledge := smoothstep(-0.3, 0.7, band)
			var lumps := sin(0.7 * w * p.x + sin(0.5 * w * p.y)) * sin(0.8 * w * p.z + sin(0.6 * w * p.x + 2.0))
			return -amp * (ledge + 0.45 * lumps - 0.5)
		BARK:
			var a := absf(sin(w * (p.x * 0.7 + p.z * 0.7) + 2.4 * sin(w * 0.12 * p.y)))
			var b := absf(sin(w * (p.x * 0.7 - p.z * 0.7) * 1.3 + 2.0 * sin(w * 0.1 * p.y + 0.7)))
			return -amp * (minf(a, b) * 2.0 - 0.6)
	return 0.0


# ---------------------------------------------------------------- the field
var prims: Array[Prim] = []
var all_ids := PackedInt32Array()
var fine_cand: Dictionary = {} # fine block index -> PackedInt32Array
var near_id := -1
var use_grain := true
var stats: Dictionary = {}
var org := Vector3.ZERO
var h := VOXEL
var nx := 0
var ny := 0
var nz := 0
var fbx := 0
var fby := 0
var fbz := 0


## Smooth union over the candidate parts; leaves the part nearest to p in near_id.
func _field(p: Vector3, cand: PackedInt32Array) -> float:
	var d := INF
	var near_raw := INF
	var k_near := 0.0
	near_id = -1
	for i in cand:
		var pr := prims[i]
		if pr.carve:
			# cut everything before this part (smooth subtraction); later parts sit on top
			if d == INF:
				continue
			var lbc := (pr.lo - p).max(p - pr.hi).max(Vector3.ZERO).length()
			if lbc > absf(d) + pr.k:
				continue
			var dc := -_prim_dist(pr, p)
			var kc := maxf(pr.k, 1e-6)
			var hc := clampf(0.5 + 0.5 * (dc - d) / kc, 0.0, 1.0) # smooth max(d, dc)
			var cut := lerpf(d, dc, hc) + kc * hc * (1.0 - hc)
			if dc > d:
				near_id = i
				near_raw = dc
				k_near = pr.k
			d = cut
			continue
		if near_raw < INF:
			# a part whose box is farther than the nearest part plus its blend can't change d
			var lb := (pr.lo - p).max(p - pr.hi).max(Vector3.ZERO).length()
			if lb >= near_raw + pr.k:
				continue
		var di := _prim_dist(pr, p)
		var k := minf(pr.k, k_near)
		if k > 1e-6 and d < INF:
			var hh := clampf(0.5 + 0.5 * (di - d) / k, 0.0, 1.0)
			d = lerpf(di, d, hh) - k * hh * (1.0 - hh)
		else:
			d = minf(d, di)
		if di < near_raw:
			near_raw = di
			near_id = i
			k_near = pr.k
	if near_id >= 0:
		var g := prims[near_id].grain
		if use_grain and g != SMOOTH and d < 0.05:
			d += _grain(g, p) * prims[near_id].gscale
	return d


func _cand_at(p: Vector3) -> PackedInt32Array:
	var g := (p - org) / h
	var bi := int(floor(g.x / FINE))
	var bj := int(floor(g.y / FINE))
	var bk := int(floor(g.z / FINE))
	if bi >= 0 and bj >= 0 and bk >= 0 and bi < fbx and bj < fby and bk < fbz:
		var key := (bk * fby + bj) * fbx + bi
		if fine_cand.has(key):
			return fine_cand[key]
	return all_ids


func _at(p: Vector3) -> float:
	return _field(p, _cand_at(p))


func _overlap(ids: PackedInt32Array, lo: Vector3, hi: Vector3, margin: float) -> PackedInt32Array:
	var out := PackedInt32Array()
	for i in ids:
		var pr := prims[i]
		var m := margin + pr.k
		if pr.lo.x - m <= hi.x and pr.hi.x + m >= lo.x and pr.lo.y - m <= hi.y and pr.hi.y + m >= lo.y and pr.lo.z - m <= hi.z and pr.hi.z + m >= lo.z:
			out.append(i)
	return out


func _mesh(group: Array[Prim], voxel: float, f: MeshForge) -> String:
	prims = group
	h = voxel
	all_ids.clear()
	for i in prims.size():
		all_ids.append(i)
	var lo := Vector3(INF, INF, INF)
	var hi := -lo
	var kmax := 0.0
	for pr in prims:
		lo = lo.min(pr.lo)
		hi = hi.max(pr.hi)
		kmax = maxf(kmax, pr.k)
	var grain_amp := 0.0
	for g in GRAIN_SHAPE:
		grain_amp = maxf(grain_amp, float(GRAIN_SHAPE[g][0]))
	var pad := 3.0 * h + kmax + grain_amp
	lo -= Vector3(pad, pad, pad)
	hi += Vector3(pad, pad, pad)
	var cb := int(ceil((hi.x - lo.x) / (h * COARSE)))
	var cby := int(ceil((hi.y - lo.y) / (h * COARSE)))
	var cbz := int(ceil((hi.z - lo.z) / (h * COARSE)))
	nx = cb * COARSE + 1
	ny = cby * COARSE + 1
	nz = cbz * COARSE + 1
	if nx * ny * nz > MAX_POINTS:
		return "field %dx%dx%d exceeds %d points" % [nx, ny, nz, MAX_POINTS]
	org = lo
	fbx = cb * (COARSE / FINE)
	fby = cby * (COARSE / FINE)
	fbz = cbz * (COARSE / FINE)
	var margin_extra := grain_amp + 2.0 * h
	var t0 := Time.get_ticks_usec()
	# Level 1: coarse blocks against every part; level 2: fine blocks against the coarse block's parts.
	var active_fine: Array[int] = []
	var sub := COARSE / FINE
	var r_coarse := sqrt(3.0) * 0.5 * COARSE * h
	var r_fine := sqrt(3.0) * 0.5 * FINE * h
	var coarse_live := 0
	for ck in cbz:
		for cj in cby:
			for ci in cb:
				var c_lo := org + Vector3(ci, cj, ck) * COARSE * h
				var c_hi := c_lo + Vector3.ONE * COARSE * h
				var c_ids := _overlap(all_ids, c_lo, c_hi, r_coarse + margin_extra)
				if c_ids.is_empty():
					continue
				use_grain = false
				var dc := _field((c_lo + c_hi) * 0.5, c_ids)
				use_grain = true
				if absf(dc) > r_coarse * 1.2 + grain_amp + h:
					continue
				coarse_live += 1
				for fk in sub:
					for fj in sub:
						for fi in sub:
							var f_lo := c_lo + Vector3(fi, fj, fk) * FINE * h
							var f_hi := f_lo + Vector3.ONE * FINE * h
							var f_ids := _overlap(c_ids, f_lo, f_hi, r_fine + margin_extra)
							if f_ids.is_empty():
								continue
							use_grain = false
							var df := _field((f_lo + f_hi) * 0.5, f_ids)
							use_grain = true
							if absf(df) > r_fine * 1.2 + grain_amp + h:
								continue
							var key := ((ck * sub + fk) * fby + (cj * sub + fj)) * fbx + (ci * sub + fi)
							fine_cand[key] = f_ids
							active_fine.append(key)
	var t1 := Time.get_ticks_usec()
	# Sample the grid points of every live fine block.
	var vals := PackedFloat32Array()
	vals.resize(nx * ny * nz)
	vals.fill(UNSET)
	var samples := 0
	for key in active_fine:
		var bi := key % fbx
		var bj := (key / fbx) % fby
		var bk := key / (fbx * fby)
		var ids: PackedInt32Array = fine_cand[key]
		for k in FINE + 1:
			var gz := bk * FINE + k
			for j in FINE + 1:
				var gy := bj * FINE + j
				var row := (gz * ny + gy) * nx
				for i in FINE + 1:
					var gx := bi * FINE + i
					if vals[row + gx] != UNSET:
						continue
					vals[row + gx] = _field(org + Vector3(gx, gy, gz) * h, ids)
					samples += 1
	var t2 := Time.get_ticks_usec()
	# Surface nets: one vertex per cell the surface crosses.
	var ncx := nx - 1
	var ncy := ny - 1
	var cellv := PackedInt32Array()
	cellv.resize(ncx * ncy * (nz - 1))
	cellv.fill(-1)
	var vpos := PackedVector3Array()
	var live_cells := PackedInt32Array()
	var corner := [Vector3i(0, 0, 0), Vector3i(1, 0, 0), Vector3i(0, 1, 0), Vector3i(1, 1, 0), Vector3i(0, 0, 1), Vector3i(1, 0, 1), Vector3i(0, 1, 1), Vector3i(1, 1, 1)]
	var edges := [[0, 1], [2, 3], [4, 5], [6, 7], [0, 2], [1, 3], [4, 6], [5, 7], [0, 4], [1, 5], [2, 6], [3, 7]]
	var cv := PackedFloat32Array()
	cv.resize(8)
	for key in active_fine:
		var bi := key % fbx
		var bj := (key / fbx) % fby
		var bk := key / (fbx * fby)
		for k in FINE:
			var gz := bk * FINE + k
			for j in FINE:
				var gy := bj * FINE + j
				for i in FINE:
					var gx := bi * FINE + i
					var neg := 0
					for c in 8:
						var o: Vector3i = corner[c]
						var v := vals[((gz + o.z) * ny + gy + o.y) * nx + gx + o.x]
						cv[c] = v
						if v < 0.0:
							neg += 1
					if neg == 0 or neg == 8:
						continue
					var acc := Vector3.ZERO
					var cnt := 0
					for e in edges:
						var a: int = e[0]
						var b: int = e[1]
						if (cv[a] < 0.0) == (cv[b] < 0.0):
							continue
						var t := cv[a] / (cv[a] - cv[b])
						var oa: Vector3i = corner[a]
						var ob: Vector3i = corner[b]
						acc += Vector3(oa).lerp(Vector3(ob), t)
						cnt += 1
					var cell := (gz * ncy + gy) * ncx + gx
					cellv[cell] = vpos.size()
					live_cells.append(cell)
					vpos.append(org + (Vector3(gx, gy, gz) + acc / float(cnt)) * h)
	# Quads across every crossed grid edge whose four cells all have vertices.
	var tris := PackedInt32Array()
	for cell in live_cells:
		var gx := cell % ncx
		var gy := (cell / ncx) % ncy
		var gz := cell / (ncx * ncy)
		var v0 := vals[(gz * ny + gy) * nx + gx]
		for axis in 3:
			var o := Vector3i(1, 0, 0) if axis == 0 else (Vector3i(0, 1, 0) if axis == 1 else Vector3i(0, 0, 1))
			var v1 := vals[((gz + o.z) * ny + gy + o.y) * nx + gx + o.x]
			if v1 == UNSET or (v0 < 0.0) == (v1 < 0.0):
				continue
			var u := Vector3i(0, 1, 0) if axis == 0 else Vector3i(0, 0, 1) if axis == 1 else Vector3i(1, 0, 0)
			var w := Vector3i(0, 0, 1) if axis == 0 else Vector3i(1, 0, 0) if axis == 1 else Vector3i(0, 1, 0)
			var q := [Vector3i(gx, gy, gz), Vector3i(gx, gy, gz) - u, Vector3i(gx, gy, gz) - u - w, Vector3i(gx, gy, gz) - w]
			var ids := PackedInt32Array()
			for c: Vector3i in q:
				if c.x < 0 or c.y < 0 or c.z < 0:
					break
				var vi := cellv[(c.z * ncy + c.y) * ncx + c.x]
				if vi < 0:
					break
				ids.append(vi)
			if ids.size() < 4:
				continue
			tris.append_array([ids[0], ids[1], ids[2], ids[0], ids[2], ids[3]])
	var t3 := Time.get_ticks_usec()
	# Snap onto the surface, take the field's normal, paint and cavity.
	var base := f.pos.size()
	var top := 0.001
	for p in vpos:
		top = maxf(top, p.y - lo.y)
	var e := h * 0.35
	var ao_h := [0.008, 0.022, 0.048, 0.09]
	var ao_w := [1.0, 0.75, 0.5, 0.35]
	var nrm := PackedVector3Array()
	nrm.resize(vpos.size())
	for vi in vpos.size():
		var p := vpos[vi]
		var cand := _cand_at(p)
		var n := _grad(p, cand, e)
		var d := _field(p, cand)
		if absf(d) < h:
			p -= n * d
		_field(p, cand)
		var pr := prims[near_id] if near_id >= 0 else prims[0]
		var occ := 0.0
		var wsum := 0.0
		if pr.wash:
			for s in ao_h.size():
				var hs: float = ao_h[s]
				var q := p + n * hs
				var ds := _field(q, _cand_at(q))
				occ += float(ao_w[s]) * clampf((hs - ds) / hs, 0.0, 1.0)
				wsum += float(ao_w[s])
			occ /= wsum
		var ground := clampf((p.y - lo.y) / (0.18 * top), 0.0, 1.0)
		var ao := clampf(1.0 - occ * 1.5, 0.3, 1.0) * lerpf(0.72, 1.0, ground)
		vpos[vi] = p
		nrm[vi] = n
		f.pos.append(p)
		f.nrm.append(n)
		f.col.append(pr.col)
		f.glow.append(pr.glow)
		f.ink.append(pr.ink)
		f._uv.append(Vector2(ao, pr.glow))
		f._uv2.append(Vector2(pr.ink, 0.0))
	# Outline direction: the shading normal smoothed over the mesh so the inked hull
	# clears the grain instead of poking through between fur locks and scales.
	var smooth := _smooth_normals(vpos, nrm, tris, 3)
	for vi in smooth.size():
		var sn := smooth[vi]
		f._custom.append_array([sn.x, sn.y, sn.z, 2.0])
	for t in tris:
		f.idx.append(base + t)
	var t4 := Time.get_ticks_usec()
	stats = {"ms_blocks": (t1 - t0) / 1000, "ms_samples": (t2 - t1) / 1000, "ms_nets": (t3 - t2) / 1000, "ms_verts": (t4 - t3) / 1000, "coarse_live": coarse_live, "fine_live": active_fine.size(), "samples": samples, "grid_points": nx * ny * nz, "tris": tris.size() / 3}
	return ""


func _grad(p: Vector3, cand: PackedInt32Array, e: float) -> Vector3:
	# tetrahedral 4-tap gradient
	var a := _field(p + Vector3(e, -e, -e), cand)
	var b := _field(p + Vector3(-e, -e, e), cand)
	var c := _field(p + Vector3(-e, e, -e), cand)
	var d := _field(p + Vector3(e, e, e), cand)
	var g := Vector3(e, -e, -e) * a + Vector3(-e, -e, e) * b + Vector3(-e, e, -e) * c + Vector3(e, e, e) * d
	if g.length_squared() < 1e-20:
		return Vector3.UP
	return g.normalized()


static func _smooth_normals(vpos: PackedVector3Array, nrm: PackedVector3Array, tris: PackedInt32Array, rounds: int) -> PackedVector3Array:
	var cur := nrm.duplicate()
	for r in rounds:
		var acc := cur.duplicate()
		for t in range(0, tris.size(), 3):
			var a := tris[t]
			var b := tris[t + 1]
			var c := tris[t + 2]
			var sum := cur[a] + cur[b] + cur[c]
			acc[a] += sum
			acc[b] += sum
			acc[c] += sum
		for i in acc.size():
			var v := acc[i]
			cur[i] = v.normalized() if v.length_squared() > 1e-20 else nrm[i]
	return cur

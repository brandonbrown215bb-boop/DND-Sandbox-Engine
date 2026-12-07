## Code-built miniatures for the overworld table map: the party banner and rumour pins.
## Paint goes in vertex colour (alpha 1 = bare metal). Each piece also gets an
## ink outline shell built from a smoothed copy of the same triangles.
class_name TableMinis
extends RefCounted

const PEWTER := Color(0.55, 0.57, 0.60, 1.0)
const BRASS := Color(0.80, 0.60, 0.26, 1.0)
const WAX := Color(0.62, 0.10, 0.08, 0.0)
const PARTY := Color(0.16, 0.50, 0.50, 0.0)
const INK := Color(0.17, 0.10, 0.06, 0.0)

static var _mini_mat: ShaderMaterial
static var _outline_mat: ShaderMaterial


static func _mats() -> void:
	if _mini_mat == null:
		_mini_mat = ShaderMaterial.new()
		_mini_mat.shader = load("res://src/overworld/table_map/mini.gdshader")
		_outline_mat = ShaderMaterial.new()
		_outline_mat.shader = load("res://src/overworld/table_map/outline.gdshader")


static func _tri(v: PackedVector3Array, c: PackedColorArray, a: Vector3, b: Vector3, d: Vector3, col: Color) -> void:
	v.append_array([a, b, d]); c.append_array([col, col, col])


static func cylinder(v: PackedVector3Array, c: PackedColorArray, base: Vector3, r0: float, r1: float, h: float, sides: int, col: Color, caps := true) -> void:
	for i in sides:
		var a0 := TAU * i / sides; var a1 := TAU * (i + 1) / sides
		var p0 := base + Vector3(cos(a0) * r0, 0, sin(a0) * r0); var p1 := base + Vector3(cos(a1) * r0, 0, sin(a1) * r0)
		var q0 := base + Vector3(cos(a0) * r1, h, sin(a0) * r1); var q1 := base + Vector3(cos(a1) * r1, h, sin(a1) * r1)
		_tri(v, c, p0, q0, q1, col); _tri(v, c, p0, q1, p1, col)
		if caps:
			_tri(v, c, base + Vector3(0, h, 0), q1, q0, col)
			_tri(v, c, base, p0, p1, col)


static func blob(v: PackedVector3Array, c: PackedColorArray, center: Vector3, r: Vector3, col: Color, seed: int, lumpy := 0.0) -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = seed
	var lat := 8; var lon := 14
	var bumps: Array[float] = []
	for i in lon: bumps.append(1.0 + rng.randf_range(-lumpy, lumpy))
	var pt := func(i: int, j: int) -> Vector3:
		var th := PI * i / lat; var ph := TAU * j / lon
		var k: float = bumps[j % lon] if i > lat / 2 else 1.0
		return center + Vector3(sin(th) * cos(ph) * r.x * k, cos(th) * r.y, sin(th) * sin(ph) * r.z * k)
	for i in lat:
		for j in lon:
			var a: Vector3 = pt.call(i, j); var b: Vector3 = pt.call(i + 1, j); var d: Vector3 = pt.call(i + 1, j + 1); var e: Vector3 = pt.call(i, j + 1)
			_tri(v, c, a, e, d, col); _tri(v, c, a, d, b, col)


static func _node(v: PackedVector3Array, c: PackedColorArray, outline := true) -> Node3D:
	_mats()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in v.size():
		st.set_color(c[i]); st.add_vertex(v[i])
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = _mini_mat
	if outline:
		var so := SurfaceTool.new()
		so.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in v.size():
			so.add_vertex(v[i])
		so.index()
		so.generate_normals()
		var shell := MeshInstance3D.new()
		shell.mesh = so.commit()
		shell.material_override = _outline_mat
		shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.add_child(shell)
	return mi


## Party banner: pewter hex base with a party-coloured rim, pole, cloth flag, brass finial.
static func banner() -> Node3D:
	var v := PackedVector3Array(); var c := PackedColorArray()
	cylinder(v, c, Vector3.ZERO, 0.026, 0.024, 0.006, 6, PARTY)
	cylinder(v, c, Vector3(0, 0.006, 0), 0.021, 0.019, 0.004, 6, PEWTER)
	cylinder(v, c, Vector3(-0.006, 0.01, 0), 0.0022, 0.0018, 0.105, 8, PEWTER)
	blob(v, c, Vector3(-0.006, 0.117, 0), Vector3(0.0045, 0.0045, 0.0045), BRASS, 1)
	var root := _node(v, c)
	# flag: a waved double-sided strip with cloth sag and swallowtail notch (no outline shell, too thin)
	var fv := PackedVector3Array(); var fc := PackedColorArray()
	var n := 10
	for i in n:
		var x0 := float(i) / n; var x1 := float(i + 1) / n
		var z0 := sin(x0 * 5.0) * 0.004 * x0; var z1 := sin(x1 * 5.0) * 0.004 * x1
		var sag0 := x0 * x0 * 0.009; var sag1 := x1 * x1 * 0.009
		var top0 := 0.108 - x0 * 0.004 - sag0; var top1 := 0.108 - x1 * 0.004 - sag1
		var bot0 := 0.074 + x0 * 0.007 - sag0; var bot1 := 0.074 + x1 * 0.007 - sag1
		var px0 := -0.004 + x0 * 0.052; var px1 := -0.004 + x1 * 0.052
		if i < n - 2:
			_tri(fv, fc, Vector3(px0, bot0, z0), Vector3(px0, top0, z0), Vector3(px1, top1, z1), PARTY)
			_tri(fv, fc, Vector3(px0, bot0, z0), Vector3(px1, top1, z1), Vector3(px1, bot1, z1), PARTY)
		else:
			# swallowtail notch splits the trailing two segments into upper and lower pennants
			var mid0 := lerpf(bot0, top0, 0.5)
			var t_notch := float(i - (n - 2)) / 2.0
			var notch_top0 := lerpf(mid0, top0, t_notch * 0.72)
			var notch_bot0 := lerpf(mid0, bot0, t_notch * 0.72)
			var t_notch1 := float(i + 1 - (n - 2)) / 2.0
			var mid1 := lerpf(bot1, top1, 0.5)
			var notch_top1 := lerpf(mid1, top1, t_notch1 * 0.72)
			var notch_bot1 := lerpf(mid1, bot1, t_notch1 * 0.72)
			_tri(fv, fc, Vector3(px0, notch_top0, z0), Vector3(px0, top0, z0), Vector3(px1, top1, z1), PARTY)
			_tri(fv, fc, Vector3(px0, notch_top0, z0), Vector3(px1, top1, z1), Vector3(px1, notch_top1, z1), PARTY)
			_tri(fv, fc, Vector3(px0, bot0, z0), Vector3(px0, notch_bot0, z0), Vector3(px1, notch_bot1, z1), PARTY)
			_tri(fv, fc, Vector3(px0, bot0, z0), Vector3(px1, notch_bot1, z1), Vector3(px1, bot1, z1), PARTY)
	root.add_child(_node(fv, fc, false))
	return root


## Rumour pin: a lumpy red wax seal pressed into the paper, a brass needle, a wax head.
static func rumour_pin(seed: int) -> Node3D:
	var v := PackedVector3Array(); var c := PackedColorArray()
	blob(v, c, Vector3(0, 0.0, 0), Vector3(0.016, 0.004, 0.016), WAX, seed, 0.12)
	cylinder(v, c, Vector3(0, 0.002, 0), 0.0024, 0.0024, 0.0025, 12, Color(0.5, 0.07, 0.05, 0.0))
	var needle := Basis(Vector3(0, 0, 1), deg_to_rad(-14.0))
	var tip := Vector3(0, 0.002, 0)
	var head_pos := tip + needle * Vector3(0, 0.048, 0)
	var nv := PackedVector3Array(); var nc := PackedColorArray()
	cylinder(nv, nc, Vector3.ZERO, 0.0009, 0.0009, 0.046, 6, BRASS)
	for i in nv.size():
		nv[i] = tip + needle * nv[i]
	v.append_array(nv); c.append_array(nc)
	blob(v, c, head_pos, Vector3(0.0055, 0.0055, 0.0055), Color(0.7, 0.12, 0.09, 0.0), seed + 1)
	return _node(v, c)

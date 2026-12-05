## Overworld "table map" ink layer (see docs/art/style.md).
## Draws the inked layer: glyphs, labels, faint hex grid, trail, compass, cartouche.
## Strokes are Color(0, 0, pencil, alpha); "paper" fills are white so later glyphs
## cover earlier ones. The paper shader turns this into sepia ink or graphite.
class_name InkMapLayer
extends Node2D

const S3 := 1.7320508
const TERRAINS := ["plains", "forest", "mountain", "water", "town", "dungeon_entrance", "swamp", "desert", "road"]
const PAPER := Color(1, 1, 1, 1)

var tiles := {}          # Vector2i -> {terrain, name, glyph}
var state := {}          # Vector2i -> 0 none, 1 rumor, 2 revealed, 3 visible
var trail_runs: Array = []   # Array[Array[Vector2i]]: runs of adjacent visited hexes
var size := Vector2(1920, 1080)
var origin := Vector2(960, 540)
var R := 70.0
var title := ""
var font: Font
var font_i: Font


func _ready() -> void:
	var f := SystemFont.new()
	f.font_names = PackedStringArray(["Palatino Linotype", "Book Antiqua", "Georgia", "serif"])
	font = f
	var fi := SystemFont.new()
	fi.font_names = f.font_names
	fi.font_italic = true
	font_i = fi


func hex_px(h: Vector2i) -> Vector2:
	return origin + R * Vector2(S3 * (h.x + h.y * 0.5), 1.5 * h.y)


func corner(c: Vector2, i: int, rad: float) -> Vector2:
	var a := deg_to_rad(60.0 * i - 30.0)
	return c + Vector2(cos(a), sin(a)) * rad


func stroke(st: int) -> Color:
	# rumor -> pencil, revealed-but-not-seen -> faded ink, visible -> full ink
	match st:
		1: return Color(0, 0, 1, 0.75)
		2: return Color(0, 0, 0, 0.62)
		_: return Color(0, 0, 0, 1)


func lw(m: float = 1.0) -> float:
	return maxf(1.0, R / 70.0 * 1.35 * m)


# hand-drawn wobble: subdivide and push points sideways by smooth noise of position
func wob(pts: PackedVector2Array, amp: float = 0.6) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in pts.size() - 1:
		var a := pts[i]; var b := pts[i + 1]
		var n := maxi(1, int(a.distance_to(b) / (4.0 * R / 70.0)))
		var nrm := (b - a).orthogonal().normalized()
		for k in n:
			var p := a.lerp(b, float(k) / n)
			var o := sin(p.x * 0.23 + p.y * 0.11) * 0.6 + sin(p.x * 0.07 - p.y * 0.19 + 2.0) * 0.4
			out.append(p + nrm * o * amp * R / 70.0)
	out.append(pts[pts.size() - 1])
	return out


func line(pts: PackedVector2Array, col: Color, m: float = 1.0, amp: float = 0.6) -> void:
	draw_polyline(wob(pts, amp), col, lw(m), true)


func shape(pts: PackedVector2Array, col: Color, m: float = 1.0) -> void:
	draw_colored_polygon(pts, PAPER)
	var closed := pts.duplicate()
	closed.append(pts[0])
	line(closed, col, m)


func _draw() -> void:
	var items: Array = []
	for h: Vector2i in tiles:
		var st: int = state.get(h, 0)
		if st == 0:
			continue
		var t: Dictionary = tiles[h]
		var c := hex_px(h)
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(h) ^ 0x5eed
		var glyph := str(t.get("glyph", "cave"))
		if not has_method("_" + glyph):
			glyph = "cave"
		_collect(items, str(t.terrain), glyph, c, rng, st)
	items.sort_custom(func(a, b): return a.y < b.y)
	_grid()
	_trail()
	for it in items:
		call(it.fn, it.p, it.s, it.st, it.k)
	for h: Vector2i in tiles:
		var st: int = state.get(h, 0)
		var nm := str(tiles[h].get("name", ""))
		if st > 0 and nm != "":
			_label(hex_px(h), nm, tiles[h].terrain == "dungeon_entrance", st)
	_compass(Vector2(150, size.y - 150))
	_cartouche()
	_frame()


func _scatter(rng: RandomNumberGenerator, c: Vector2, rad: float, n: int, sep: float) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for i in n * 8:
		if out.size() >= n:
			break
		var a := rng.randf() * TAU
		var d := sqrt(rng.randf()) * rad
		var p := c + Vector2(cos(a), sin(a) * 0.9) * d
		var ok := true
		for o in out:
			if o.distance_to(p) < sep:
				ok = false
				break
		if ok:
			out.append(p)
	return out


func _collect(items: Array, terrain: String, glyph: String, c: Vector2, rng: RandomNumberGenerator, st: int) -> void:
	match terrain:
		"forest":
			# conifer vs broadleaf by smooth position noise, not per tile
			var conifer := sin(c.x * 0.004 + 1.3) + sin(c.y * 0.006) > 0.4
			for p in _scatter(rng, c, R * 0.78, 12, R * 0.2):
				items.append({"y": p.y, "fn": "_conifer" if conifer else "_tree", "p": p, "s": R * rng.randf_range(0.11, 0.15), "st": st, "k": rng.randi()})
		"mountain":
			var n := rng.randi_range(3, 4)
			for i in n:
				var p := c + Vector2(rng.randf_range(-0.42, 0.42) * R, rng.randf_range(0.05, 0.5) * R - (0.12 * R if i == 0 else 0.0))
				var big := 1.0 if i == 0 else rng.randf_range(0.5, 0.78)
				items.append({"y": p.y, "fn": "_peak", "p": p, "s": R * 0.82 * big, "st": st, "k": rng.randi()})
		"plains", "road":
			for p in _scatter(rng, c, R * 0.75, 7, R * 0.26):
				items.append({"y": p.y, "fn": "_grass", "p": p, "s": R * 0.07, "st": st, "k": rng.randi()})
		"swamp":
			for p in _scatter(rng, c, R * 0.72, 5, R * 0.3):
				items.append({"y": p.y, "fn": "_reeds", "p": p, "s": R * 0.12, "st": st, "k": rng.randi()})
			for p in _scatter(rng, c, R * 0.75, 7, R * 0.22):
				items.append({"y": p.y - 1.0, "fn": "_ripple", "p": p, "s": R * 0.1, "st": st, "k": 0})
		"desert":
			items.append({"y": c.y, "fn": "_desert", "p": c, "s": R, "st": st, "k": rng.randi()})
		"water":
			for p in _scatter(rng, c, R * 0.7, 6, R * 0.28):
				items.append({"y": p.y, "fn": "_ripple", "p": p, "s": R * 0.14, "st": st, "k": 0})
		"town":
			items.append({"y": c.y, "fn": "_town", "p": c, "s": R, "st": st, "k": rng.randi()})
		"dungeon_entrance":
			items.append({"y": c.y, "fn": "_" + glyph, "p": c + Vector2(0, -R * 0.08), "s": R, "st": st, "k": rng.randi()})


# ---------- glyphs ----------
func _tree(p: Vector2, s: float, st: int, k: int) -> void:
	var col := stroke(st)
	var pts := PackedVector2Array()
	var ph := float(k % 100) * 0.1
	for i in 14:
		var a := TAU * i / 14.0
		var r := s * (1.0 + 0.13 * cos(5.0 * a + ph))
		pts.append(p + Vector2(cos(a) * r, sin(a) * r * 0.9 - s * 0.9))
	line(PackedVector2Array([p + Vector2(0, -s * 0.1), p + Vector2(0, s * 0.25)]), col, 1.0, 0.2)
	shape(pts, col)
	for i in 3:  # shade on the lamp-away side
		var a0 := 0.15 + i * 0.35
		var q0 := p + Vector2(cos(a0) * s * 0.75, sin(a0) * s * 0.65 - s * 0.9)
		line(PackedVector2Array([q0, q0 + Vector2(-s * 0.18, s * 0.12)]), col, 0.7, 0.1)


func _conifer(p: Vector2, s: float, st: int, k: int) -> void:
	var col := stroke(st)
	var h := s * 2.4
	var pts := PackedVector2Array([p + Vector2(0, -h), p + Vector2(s * 0.45, -h * 0.55), p + Vector2(s * 0.25, -h * 0.55),
		p + Vector2(s * 0.75, -h * 0.12), p + Vector2(-s * 0.75, -h * 0.12), p + Vector2(-s * 0.25, -h * 0.55), p + Vector2(-s * 0.45, -h * 0.55)])
	line(PackedVector2Array([p + Vector2(0, -h * 0.1), p + Vector2(0, s * 0.2)]), col, 1.0, 0.1)
	shape(pts, col)
	line(PackedVector2Array([p + Vector2(0, -h * 0.95), p + Vector2(s * 0.5, -h * 0.16)]), col, 0.6, 0.1)


func _peak(p: Vector2, s: float, st: int, k: int) -> void:
	var col := stroke(st)
	var rng := RandomNumberGenerator.new()
	rng.seed = k
	var w := s; var h := s * rng.randf_range(0.8, 1.0)
	var A := p + Vector2(rng.randf_range(-0.1, 0.1) * w, -h)
	var L := p + Vector2(-w * 0.5, 0); var Rb := p + Vector2(w * 0.5, 0)
	var foot := p + Vector2(w * 0.08, 0)
	var pts := PackedVector2Array([L, L.lerp(A, 0.45) + Vector2(-w * 0.03, -h * 0.02), L.lerp(A, 0.7) + Vector2(w * 0.04, 0), A,
		A.lerp(Rb, 0.35) + Vector2(w * 0.05, 0), A.lerp(Rb, 0.6) + Vector2(-w * 0.02, -h * 0.03), Rb])
	draw_colored_polygon(pts, PAPER)
	line(pts, col, 1.35)
	line(PackedVector2Array([A, A.lerp(foot, 0.4) + Vector2(w * 0.04, 0), foot]), col, 0.8)
	var n := int(6 * s / (R * 0.5)) + 3
	for i in n:  # hatch the shadow side
		var t := (i + 0.6) / float(n + 0.5)
		var a := A.lerp(foot, t); var b := A.lerp(Rb, t)
		line(PackedVector2Array([a, a.lerp(b, 0.85) + Vector2(0, h * 0.03)]), col, 0.6, 0.15)
	for i in 3:  # ground strokes
		var x := rng.randf_range(-0.7, 0.7) * w
		line(PackedVector2Array([p + Vector2(x, h * 0.03), p + Vector2(x + w * 0.16, h * 0.03)]), col, 0.6, 0.1)


func _grass(p: Vector2, s: float, st: int, k: int) -> void:
	var col := stroke(st)
	for i in 4:
		var x := (i - 1.5) * s * 0.32
		var h := s * (1.0 - absf(i - 1.5) * 0.28)
		var b := p + Vector2(x, 0)
		line(PackedVector2Array([b, b + Vector2(x * 0.35 + s * 0.08, -h)]), col, 0.65, 0.05)


func _reeds(p: Vector2, s: float, st: int, k: int) -> void:
	var col := stroke(st)
	for i in 4:
		var a := -PI / 2 + (i - 1.5) * 0.22
		var tip := p + Vector2(cos(a), sin(a)) * s * (1.0 + 0.3 * (i % 2))
		line(PackedVector2Array([p, p.lerp(tip, 0.5) + Vector2(s * 0.05 * (i - 1.5), 0), tip]), col, 0.7, 0.05)
		if i == 2:
			draw_line(tip, tip + Vector2(0, s * 0.3), col, lw(2.2), true)
	line(PackedVector2Array([p + Vector2(-s * 0.6, s * 0.08), p + Vector2(s * 0.6, s * 0.08)]), col, 0.7, 0.1)


func _ripple(p: Vector2, s: float, st: int, k: int) -> void:
	var col := stroke(st)
	var pts := PackedVector2Array()
	for i in 9:
		var t := i / 8.0
		pts.append(p + Vector2((t - 0.5) * s * 2.0, sin(t * TAU) * s * 0.12))
	draw_polyline(pts, col, lw(0.6), true)


func _desert(c: Vector2, s: float, st: int, k: int) -> void:
	var col := stroke(st)
	var rng := RandomNumberGenerator.new()
	rng.seed = k
	for i in 3:
		var p := c + Vector2(rng.randf_range(-0.4, 0.4) * s, rng.randf_range(-0.4, 0.45) * s)
		var w := s * rng.randf_range(0.3, 0.45)
		var arc := PackedVector2Array()
		for j in 9:
			var t := j / 8.0
			arc.append(p + Vector2((t - 0.5) * w, -sin(t * PI) * w * 0.28 * (1.0 - 0.4 * t)))
		line(arc, col, 0.9, 0.2)
		for j in 5:  # stipple shadow under the crest
			var t := 0.45 + j * 0.1
			draw_circle(p + Vector2((t - 0.5) * w, -sin(t * PI) * w * 0.18 + s * 0.04), lw(0.5), col)
	for i in 45:
		var a := rng.randf() * TAU; var d := sqrt(rng.randf()) * s * 0.8
		draw_circle(c + Vector2(cos(a), sin(a)) * d, lw(0.45), col)


func _house(p: Vector2, w: float, h: float, col: Color) -> void:
	var body := PackedVector2Array([p + Vector2(-w / 2, 0), p + Vector2(w / 2, 0), p + Vector2(w / 2, -h), p + Vector2(-w / 2, -h)])
	shape(body, col, 0.8)
	shape(PackedVector2Array([p + Vector2(-w * 0.62, -h), p + Vector2(w * 0.62, -h), p + Vector2(0, -h - w * 0.55)]), col, 0.8)
	draw_line(p + Vector2(-w * 0.05, 0), p + Vector2(-w * 0.05, -h * 0.5), col, lw(1.4))


func _town(c: Vector2, s: float, st: int, k: int) -> void:
	var col := stroke(st)
	var rng := RandomNumberGenerator.new()
	rng.seed = k
	# a ring wall first, then houses back to front, one spire
	var spots: Array[Vector2] = [Vector2(-0.18, -0.12), Vector2(0.17, -0.1), Vector2(-0.26, 0.08), Vector2(0.02, 0.1), Vector2(0.26, 0.1)]
	for i in spots.size():
		var p := c + spots[i] * s + Vector2(rng.randf_range(-0.03, 0.03), 0) * s
		if i == 1:
			_house(p, s * 0.12, s * 0.28, col)  # spire
			draw_line(p + Vector2(0, -s * 0.3), p + Vector2(0, -s * 0.38), col, lw(0.8))
		else:
			_house(p, s * rng.randf_range(0.14, 0.18), s * rng.randf_range(0.09, 0.12), col)


func _cave(c: Vector2, s: float, st: int, k: int) -> void:
	var col := stroke(st)
	var rock := PackedVector2Array()
	for i in 13:
		var a := PI + PI * i / 12.0
		rock.append(c + Vector2(cos(a) * s * 0.36, sin(a) * s * 0.3 * (1.0 + 0.15 * sin(i * 2.3))))
	shape(rock, col, 1.1)
	var mouth := PackedVector2Array()
	for i in 11:
		var a := PI + PI * i / 10.0
		mouth.append(c + Vector2(cos(a) * s * 0.12, sin(a) * s * 0.15))
	draw_colored_polygon(mouth, Color(col.r, col.g, col.b, col.a))
	for i in 4:
		var x := (i - 1.5) * s * 0.13 + s * 0.05
		line(PackedVector2Array([c + Vector2(x + s * 0.12, -s * 0.22), c + Vector2(x + s * 0.18, -s * 0.06)]), col, 0.6, 0.1)


func _tower(c: Vector2, s: float, st: int, k: int) -> void:
	var col := stroke(st)
	var w := s * 0.16; var h := s * 0.5
	shape(PackedVector2Array([c + Vector2(-w, 0), c + Vector2(w, 0), c + Vector2(w * 0.85, -h), c + Vector2(-w * 0.85, -h)]), col, 1.1)
	var top := PackedVector2Array()
	for i in 7:
		var x := -w * 1.05 + i * (w * 2.1 / 6.0)
		top.append(c + Vector2(x, -h - (s * 0.05 if i % 2 == 0 else 0.0)))
	line(top, col, 1.0, 0.1)
	draw_line(c + Vector2(0, -h * 0.7), c + Vector2(0, -h * 0.58), col, lw(2.2))
	for i in 5:
		var y := -h * (0.1 + i * 0.16)
		line(PackedVector2Array([c + Vector2(w * 0.25, y), c + Vector2(w * 0.85, y - s * 0.02)]), col, 0.55, 0.1)


func _ruin(c: Vector2, s: float, st: int, k: int) -> void:
	var col := stroke(st)
	var hs := [0.34, 0.2, 0.42, 0.14]
	for i in 4:
		var x := (i - 1.5) * s * 0.15
		var h: float = s * hs[i]
		var pts := PackedVector2Array([c + Vector2(x - s * 0.04, 0), c + Vector2(x + s * 0.04, 0),
			c + Vector2(x + s * 0.04, -h), c + Vector2(x + s * 0.01, -h - s * 0.03), c + Vector2(x - s * 0.04, -h + s * 0.02)])
		shape(pts, col, 0.9)
		line(PackedVector2Array([c + Vector2(x + s * 0.015, -h * 0.9), c + Vector2(x + s * 0.015, -h * 0.1)]), col, 0.5, 0.05)
	shape(PackedVector2Array([c + Vector2(s * 0.12, s * 0.06), c + Vector2(s * 0.34, s * 0.02), c + Vector2(s * 0.36, s * 0.09), c + Vector2(s * 0.14, s * 0.13)]), col, 0.8)


# ---------- map furniture ----------
func _grid() -> void:
	var seen := {}
	for h: Vector2i in tiles:
		var st: int = state.get(h, 0)
		if st < 2:
			continue
		var c := hex_px(h)
		for i in 6:
			var a := corner(c, i, R); var b := corner(c, (i + 1) % 6, R)
			var key := Vector2i(roundi((a.x + b.x) * 0.5), roundi((a.y + b.y) * 0.5))
			if seen.has(key):
				continue
			seen[key] = true
			draw_dashed_line(a, b, Color(0, 0, 0, 0.22 if st == 3 else 0.14), lw(0.6), R * 0.06, true, true)


func _trail() -> void:
	for run in trail_runs:
		_trail_run(run)


func _trail_run(trail: Array) -> void:
	if trail.size() < 2:
		return
	var pts := PackedVector2Array()
	for i in trail.size():
		var j := float(hash(trail[i]) % 1000) / 1000.0 - 0.5
		pts.append(hex_px(trail[i]) + Vector2(j, -j * 0.7) * R * 0.3 + Vector2(0, R * 0.2))
	var smooth := PackedVector2Array()
	for i in pts.size() - 1:
		var p0 := pts[maxi(i - 1, 0)]; var p1 := pts[i]; var p2 := pts[i + 1]; var p3 := pts[mini(i + 2, pts.size() - 1)]
		for k in 12:
			var t := k / 12.0
			smooth.append(0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t * t + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t * t * t))
	smooth.append(pts[pts.size() - 1])
	var dash := PackedVector2Array()
	var acc := 0.0
	var period := R * 0.22
	for i in smooth.size() - 1:
		var a := smooth[i]; var b := smooth[i + 1]
		var seg := a.distance_to(b)
		var steps := maxi(1, int(seg / 2.0))
		for k in steps:
			var p := a.lerp(b, float(k) / steps)
			var on := fmod(acc + seg * k / steps, period) < period * 0.6
			if on:
				dash.append(p)
			elif dash.size() > 1:
				draw_polyline(dash, Color(0, 0, 0, 0.9), lw(1.4), true)
				dash.clear()
			else:
				dash.clear()
		acc += seg
	if dash.size() > 1:
		draw_polyline(dash, Color(0, 0, 0, 0.9), lw(1.4), true)
	for i in range(1, trail.size() - 1):  # camp marks
		var p := pts[i]
		draw_line(p + Vector2(-1, -1) * R * 0.04, p + Vector2(1, 1) * R * 0.04, Color(0, 0, 0, 0.9), lw(1.1), true)
		draw_line(p + Vector2(-1, 1) * R * 0.04, p + Vector2(1, -1) * R * 0.04, Color(0, 0, 0, 0.9), lw(1.1), true)


func _label(c: Vector2, text: String, place: bool, st: int) -> void:
	var col := stroke(st)
	col.a = maxf(col.a, 0.88)
	var fs := int(R * (0.2 if place else 0.22))
	var f := font_i if place else font
	var s := text + ("?" if st == 1 else "")
	if not place:
		s = s.to_upper()
	var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var p := c + Vector2(-w / 2.0, R * 0.62)
	draw_string_outline(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, int(R * 0.09), PAPER)
	draw_string(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)


func _compass(at: Vector2) -> void:
	var col := Color(0, 0, 0, 0.85)
	var s := 62.0
	for i in 8:
		var a := -PI / 2 + i * PI / 4
		var len := s if i % 2 == 0 else s * 0.55
		var tip := at + Vector2(cos(a), sin(a)) * len
		var l := at + Vector2(cos(a - PI / 2), sin(a - PI / 2)) * s * 0.12
		var r := at + Vector2(cos(a + PI / 2), sin(a + PI / 2)) * s * 0.12
		draw_colored_polygon(PackedVector2Array([at, l, tip]), PAPER)
		draw_colored_polygon(PackedVector2Array([at, tip, r]), col)
		draw_polyline(PackedVector2Array([at, l, tip, r, at]), col, 1.2, true)
	draw_arc(at, s * 0.7, 0, TAU, 48, col, 1.0, true)
	draw_arc(at, s * 0.74, 0, TAU, 48, col, 0.8, true)
	draw_string(font, at + Vector2(-8, -s - 8), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, col)


func _cartouche() -> void:
	if title == "":
		return
	var col := Color(0, 0, 0, 0.9)
	var r := Rect2(60, 52, 430, 96)
	draw_rect(r, PAPER)
	draw_rect(r, col, false, 2.0)
	draw_rect(r.grow(-7), col, false, 1.0)
	var fs := 46
	var w := font_i.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_string(font_i, Vector2(r.position.x + (r.size.x - w) / 2, r.position.y + 62), title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
	var sub := "as far as the party has walked"
	var ws := font_i.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
	draw_string(font_i, Vector2(r.position.x + (r.size.x - ws) / 2, r.position.y + 85), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color(0, 0, 0, 0.7))


func _frame() -> void:
	var r := Rect2(Vector2(22, 22), size - Vector2(44, 44))
	draw_rect(r, Color(0, 0, 0, 0.85), false, 3.0)
	draw_rect(r.grow(-6), Color(0, 0, 0, 0.6), false, 1.0)

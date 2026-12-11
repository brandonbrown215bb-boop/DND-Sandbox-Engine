class_name AtelierSculpt
extends RefCounted

## Hand-sculpted monster minis, ported from the mini_atelier viewer
## (spike/mini-atelier). A monster opts in with a `look.sculpt` dictionary
## written in the atelier's own look vocabulary; everything else keeps the
## StatSculpt path. Shape comes from look.sculpt, size and STR/DEX only, never
## from the id or the name.
##
## build() returns {"figure": ArrayMesh, "base": ArrayMesh, "scale": float}.
## The base is shared: one mesh per size, whatever the figure. Its wall and
## top ring use the magenta team sentinel, so paint.gdshader repaints it with
## the instance's faction colour.

const INK := Color(0.17, 0.10, 0.06)
const BONE := Color(0.86, 0.80, 0.66)
const GOLD := Color(0.80, 0.60, 0.26)
const TEAM := Color(1, 0, 1)
const PALETTE := {
	"moss": Color(0.42, 0.55, 0.25),
	"slate": Color(0.36, 0.37, 0.42),
	"bone": BONE,
	"wax": Color(0.62, 0.10, 0.08),
	"night": Color(0.22, 0.23, 0.33),
	"forest": Color(0.52, 0.68, 0.44),
	"plains": Color(0.86, 0.86, 0.60),
	"brass": GOLD,
	"party": Color(0.16, 0.50, 0.50),
}
## Base radius in sculpt units; the board base is 0.43 * StatSculpt.SIZE.
const BASE_RADIUS := 1.414
## Depth of the base below the sculpt's ground plane, in sculpt units.
const BASE_DEPTH := 0.24
## Radius of the scenic earth disc. Smaller than the base so a ring of
## faction colour shows from above.
const EARTH_RADIUS := 1.16
const BASE_SEED := 7

static var _figures := {}
static var _bases := {}

var brush: AtelierBrush
var random := RandomNumberGenerator.new()
var shell: Color
var trim: Color
var dark: Color


## True when `def` opts into the atelier path.
static func wants(def: Dictionary) -> bool:
	var look: Variant = def.get("look", {})
	return look is Dictionary and (look as Dictionary).get("sculpt") is Dictionary


## Board scale for a size: sculpt units to board units.
static func board_scale(size: String) -> float:
	return 0.43 * float(StatSculpt.SIZE.get(size, 1.0)) / BASE_RADIUS


## Figure and shared base for `def`, or {} when `def` has no look.sculpt.
## Meshes are cached by what shapes them, so renamed copies share one mesh.
static func build(def: Dictionary) -> Dictionary:
	if not wants(def):
		return {}
	var size := str(def.get("size", "medium")).to_lower()
	if not StatSculpt.SIZE.has(size):
		size = "medium"
	var look: Dictionary = def.look.sculpt
	var scores: Variant = def.get("ability_scores", {})
	if not (scores is Dictionary):
		scores = {}
	var key := JSON.stringify([size, look, scores.get("STR", 10), scores.get("DEX", 10)], "", true)
	if not _figures.has(key):
		_figures[key] = AtelierSculpt.new().sculpt(look, scores, size)
	if not _bases.has(size):
		_bases[size] = AtelierSculpt.new().sculpt_base(size)
	return {"figure": _figures[key], "base": _bases[size], "scale": float(StatSculpt.SIZE[size])}


## Drop cached meshes (tests use this to time a cold build).
static func clear_cache() -> void:
	_figures.clear()
	_bases.clear()


func sculpt(look: Dictionary, scores: Dictionary, size: String) -> ArrayMesh:
	brush = AtelierBrush.new()
	random.seed = int(look.get("variation", 1))
	shell = PALETTE.get(look.get("hide", ""), PALETTE.night)
	trim = PALETTE.get(look.get("trim", ""), GOLD)
	dark = shell.darkened(0.56).lerp(INK, 0.23)
	var mass := clampf(0.86 + float(scores.get("STR", 10)) * 0.022, 0.9, 1.4)
	var height := clampf(0.29 + float(scores.get("DEX", 10)) * 0.019, 0.38, 0.72)
	if look.get("body") in ["biped", "quadruped"]:
		var frame := AtelierFrame.new(brush, shell, trim)
		frame.build(look, mass, height)
	else:
		_crawler(look, mass, height)
	return brush.finish(board_scale(size), BASE_DEPTH)


func sculpt_base(size: String) -> ArrayMesh:
	brush = AtelierBrush.new()
	brush.ink = 0.0
	random.seed = BASE_SEED
	_base()
	return brush.finish(board_scale(size), BASE_DEPTH)


func _crawler(look: Dictionary, mass: float, height: float) -> void:
	var rise := clampf(look.get("rise", 0), 0, 1.2)
	var chest := Vector3(0, height, 0.24)
	var head := chest + Vector3(0, rise + 0.11, 0.47)
	var pairs := clampi(look.get("leg_pairs", 3), 2, 5)
	_body(chest, head, mass)
	_face(head, look)
	for s: float in [-1.0, 1.0]:
		for i in pairs:
			_leg(chest, s, float(i) / (pairs - 1), mass)
		var shoulder := chest.lerp(head, 0.67) + Vector3(0.17 * s, -0.04, 0)
		match look.get("forelimbs", ""):
			"pincer":
				_pincer(shoulder, s)
			"sickle":
				_sickle(shoulder, s)
		var span := float(look.get("wings", 0))
		if span > 0:
			_wings(chest, s, span)
	var tail := float(look.get("tail", 0))
	if tail > 0:
		_tail(chest, tail)


func _base() -> void:
	var earth := Color(0.38, 0.32, 0.26)
	# The faction band runs from the wall over the top edge to the earth.
	for band in [[-0.24, -0.03, 1.4, INK], [-0.19, -0.155, 1.407, GOLD],
			[-0.14, -0.02, BASE_RADIUS, TEAM], [-0.04, 0.0, EARTH_RADIUS, earth]]:
		var a: float = band[0]
		var b: float = band[1]
		var r: float = band[2]
		brush.sweep([Vector3.UP * (a + 0.0001), Vector3.UP * a, Vector3.UP * lerpf(a, b, 0.23),
			Vector3.UP * lerpf(a, b, 0.8), Vector3.UP * b, Vector3.UP * (b + 0.0001)],
			[0, r - 0.02, r, r, r - 0.02, 0], band[3], 1, 0, 0.45, Vector3.RIGHT, 96)
	var spread := EARTH_RADIUS - 0.12
	for i in 115:
		var c := Vector3.RIGHT.rotated(Vector3.UP, random.randf() * TAU) * sqrt(random.randf()) * spread
		var r := random.randf_range(0.024, 0.105)
		brush.oval(c, Vector3(r, r * 0.53, r * 0.8), earth.lerp(BONE, random.randf_range(0, 0.42)), 0.2, 0, 4)
		if i % 9 == 0:
			for j in 7:
				var tip := c + Vector3(random.randf_range(-0.13, 0.13), random.randf_range(0.09, 0.25), random.randf_range(-0.13, 0.13))
				brush.arc(c, c + Vector3.UP * 0.11, tip, 0.021, PALETTE.forest.lerp(GOLD, random.randf()), 0, 0.24, 0, Vector3.RIGHT, 3)


func _body(chest: Vector3, head: Vector3, mass: float) -> void:
	brush.oval(chest + Vector3(0, 0, -0.43), Vector3(0.36 * mass, 0.29, 0.73), dark)
	for i in 6:
		var c := chest + Vector3(0, 0.04, 0.11 - i * 0.176)
		var r := mass * (0.31 + 0.09 * sin(i * 0.83))
		brush.sweep([c + Vector3.BACK * 0.19, c, c + Vector3.FORWARD * 0.10,
			c + Vector3.FORWARD * 0.15, c + Vector3.FORWARD * 0.18],
			[0, r * 0.95, r, r * 0.96, 0], shell, 0.76, 1, 0.52, Vector3.RIGHT, 36)
		for s: float in [-1, 1]:
			var root := c + Vector3(r * 0.58 * s, r * 0.6, -0.06)
			brush.arc(root, root + Vector3(s * 0.09, 0.07, -0.08), root + Vector3(s * 0.18, 0.09, -0.28), 0.055, trim)
	brush.arc(chest, chest.lerp(head, 0.5), head, 0.14, dark, 0.095, 1, 1)
	for i in 5:
		var c := chest.lerp(head, i * 0.18)
		brush.oval(c, Vector3(0.252 - i * 0.014, 0.159, 0.243), shell.lerp(trim, i * 0.08))


func _face(c: Vector3, look: Dictionary) -> void:
	var crest := float(look.get("crest", 0))
	var eye_size := float(look.get("eye_size", 1))
	var fang := float(look.get("fang", 1))
	brush.oval(c, Vector3(0.34, 0.255, 0.29), shell, 0.48)
	brush.oval(c + Vector3(0, -0.10, 0.18), Vector3(0.25, 0.15, 0.15), dark)
	for s: float in [-1, 1]:
		var eye := c + Vector3(s * 0.207 * eye_size, 0.02, 0.206)
		for layer in [[0.135, dark], [0.115, trim], [0.083, INK]]:
			var r: float = layer[0]
			brush.oval(eye, Vector3(r * eye_size, r * 1.16 * eye_size, 0.07 + (0.135 - r)), layer[1], 0.88, -s * 0.55)
		brush.oval(eye + Vector3(-0.022, 0.04, 0.108), Vector3.ONE * 0.021, BONE)
		var brow := c + Vector3(0.02 * s, 0.07, 0.285)
		brush.arc(brow, eye + Vector3(0, 0.155, 0.15), c + Vector3(0.43 * s, 0.20, 0), 0.064, shell, 0, 1.2, 1)
		var jaw := c + Vector3(s * 0.16, -0.11, 0.24)
		if fang > 0:
			brush.arc(jaw, jaw + Vector3(s * 0.08, -0.14, 0.21) * fang, jaw + Vector3(-s * 0.12, -0.22, 0.23) * fang, 0.085 * fang, BONE, 0, 1, 1)
		else:
			brush.arc(jaw, jaw + Vector3(-s * 0.24, -0.19, 0.16), jaw + Vector3(-s * 0.15, -0.32, 0.34), 0.055, trim)
		var horn := c + Vector3(s * 0.12, 0.16, 0)
		if look.get("feathers", false):
			var end := horn + Vector3(0.44 * s, 0.68, 0.13)
			var bend := horn + Vector3(0.11 * s, 0.87, 0)
			brush.arc(horn, bend, end, 0.036, trim)
			for j in 13:
				var t := 0.15 + j * 0.063
				var p := horn.lerp(bend, t).lerp(bend.lerp(end, t), t)
				var length := sin(PI * t) * 0.24
				brush.arc(p, p + Vector3(s * 0.08, 0.12, 0), p + Vector3(s * length * 0.68, length, 0.07), 0.024, BONE)
		elif crest > 0:
			brush.arc(horn, horn + Vector3(0.21 * s, crest * 0.64, 0.09), horn + Vector3(0.48 * s, crest, -0.26), 0.071, trim, 0, 0.52, 1)
			for i in 3:
				brush.arc(horn, horn + Vector3(s * 0.17, 0.17, 0), horn + Vector3(s * (0.26 + i * 0.095), crest * (1.16 - i * 0.27), -0.17), 0.042, shell)
	brush.arc(c + Vector3(0, 0, 0.31), c + Vector3(0, 0.32, 0.21), c + Vector3(0, 0.28, -0.17), 0.065, trim, 0, 0.52, 1)


func _leg(chest: Vector3, s: float, t: float, mass: float) -> void:
	var root := chest + Vector3(0.23 * s, 0, 0.06 - 0.71 * t)
	var knee := root + Vector3(s * (0.59 + 0.19 * sin(PI * t)), 0.31 + 0.2 * (1 - t), 0.23 - 0.49 * t)
	knee.y += random.randf_range(-0.07, 0.07)
	var foot := Vector3(s * (0.77 + 0.44 * sin(t * PI)), -0.012, 0.81 - 1.67 * t)
	var ankle := foot + Vector3(0.11 * s, 0.21, 0.03)
	_segment(root, knee, 0.086 * mass)
	_segment(knee, ankle, 0.074 * mass)
	brush.oval(ankle, Vector3.ONE * 0.049, dark)
	brush.arc(ankle, foot + Vector3(-s * 0.07, 0, 0), foot, 0.045, dark, 0.02)
	brush.arc(knee, knee + Vector3(0.1 * s, 0.08, 0), knee + Vector3(s * 0.14, 0.18, -0.08), 0.053, trim)


func _segment(a: Vector3, b: Vector3, r: float) -> void:
	brush.oval(a, Vector3.ONE * r, dark)
	brush.sweep([a, a.lerp(b, 0.12), a.lerp(b, 0.24), a.lerp(b, 0.61), a.lerp(b, 0.9), b],
		[r * 0.6, r * 1.18, r * 1.28, r * 0.89, r * 0.56, r * 0.38], shell, 1, 1, 0.44, Vector3.UP, 24)
	brush.oval(a.lerp(b, 0.84), Vector3.ONE * r * 0.73, trim)


func _pincer(root: Vector3, s: float) -> void:
	var elbow := root + Vector3(0.57 * s, 0.05, 0.15)
	var palm := elbow + Vector3(0.11 * s, 0.16 * s, 0.49)
	_segment(root, elbow, 0.14)
	_segment(elbow, palm, 0.16)
	brush.oval(palm, Vector3(0.31, 0.245, 0.34), shell, 0.5)
	for j in 3:
		var p := palm + Vector3(s * (j - 1) * 0.124, 0.19, 0)
		brush.arc(p + Vector3(0, -0.095, 0.21), p + Vector3(0, 0.15, 0), p + Vector3(0.12 * s, 0.09, -0.28), 0.056, trim)
	for d: float in [-1, 1]:
		var a := palm + Vector3(d * 0.135, 0, 0.11)
		var b := palm + Vector3(d * 0.41, 0, 0.47)
		var c := palm + Vector3(d * 0.066, 0.08, 0.78)
		brush.arc(a, b, c, 0.159, shell, 0, 0.86, 1)
		brush.arc(a.lerp(b, 0.7).lerp(b.lerp(c, 0.7), 0.7), b.lerp(c, 0.7), c, 0.073, BONE)
		for j in 4:
			var tooth := palm + Vector3(d * 0.135, 0, 0.33 + j * 0.076)
			brush.arc(tooth + Vector3(d * 0.05, 0, 0), tooth, tooth + Vector3(-d * 0.06, 0, 0.06), 0.043, BONE)


func _sickle(root: Vector3, s: float) -> void:
	var elbow := root + Vector3(s * 0.57, -0.33, 0.19)
	var wrist := elbow + Vector3(s * 0.33, 0.84 + s * 0.16, 0.26)
	_segment(root, elbow, 0.081)
	_segment(elbow, wrist, 0.106)
	var tip := wrist + Vector3(-s * 0.22, -0.88, 0.48)
	var bow := wrist + Vector3(s * 0.22, -0.13, 0.56)
	brush.arc(wrist, bow, tip, 0.149, trim, 0, 0.38, 1, Vector3.BACK)
	brush.arc(wrist, bow + Vector3(0, 0.08, 0.19), tip, 0.079, shell, 0, 0.55, 1)
	for i in 7:
		var t := 0.18 + i * 0.09
		var p := wrist.lerp(bow, t).lerp(bow.lerp(tip, t), t)
		brush.arc(p, p + Vector3(0, -0.08, -0.09), p + Vector3(0, -0.17, -0.15), 0.038, BONE)


func _tail(chest: Vector3, length: float) -> void:
	var prev := chest + Vector3(0, 0, -0.95)
	for i in 10:
		var a := (i + 1) * PI * 0.108
		var p := chest + Vector3(0.44 * sin(a * 0.78), length * (0.78 - 0.78 * cos(a)), -0.92 - 0.51 * sin(a) + 0.14 * a)
		_segment(prev, p, 0.165 - 0.007 * i)
		prev = p
	brush.oval(prev, Vector3(0.18, 0.18, 0.25), shell)
	brush.arc(prev, prev + Vector3(0, 0, 0.46), prev + Vector3(-0.07, -0.45, 0.51), 0.13, BONE, 0, 1, 1)


func _wings(chest: Vector3, s: float, span: float) -> void:
	var hinge := chest + Vector3(0.14 * s, 0.19, -0.05)
	for fan in 2:
		var angle := 0.90 - fan * 0.76
		var along := Vector3(s * cos(angle), sin(angle), -0.18).normalized()
		var across := Vector3(-s * sin(angle), cos(angle), 0)
		var length := span * (1.86 - 0.54 * fan)
		var width := length * 0.31
		var end := hinge + along * length
		var mid := hinge.lerp(end, 0.63)
		# Thickest near the eye spot. The trim and shell narrow at the
		# edges but rise higher than the dark undercoat on both sides.
		for layer in 3:
			var r := width * (1.0 - layer * 0.09)
			var path := [hinge, hinge.lerp(mid, 0.46), mid, mid.lerp(end, 0.36),
				mid.lerp(end, 0.69), mid.lerp(end, 0.91), end]
			var radii := [0.045, r * 0.56, r, r * 0.91, r * 0.66, r * 0.34, 0]
			brush.sweep(path, radii, [dark, trim, shell][layer], 0.09 + layer * 0.062, 0.3, 0.36, across, 48)
		for normal: Vector3 in [Vector3.BACK, Vector3.FORWARD]:
			_mark_wing(hinge, mid, end, across, width, normal)


func _mark_wing(hinge: Vector3, mid: Vector3, end: Vector3, across: Vector3,
		width: float, normal: Vector3) -> void:
	for i in range(-3, 4):
		var p := mid + across * width * i * 0.28 + normal * width * 0.18
		brush.arc(hinge, p + across * i * 0.055, end.lerp(p, absf(i) * 0.21) + normal * 0.014, 0.021, trim)
		var spot := mid.lerp(end, 0.51 - absf(i) * 0.074) + across * width * i * 0.225
		spot += normal * width * (0.147 - absf(i) * 0.019)
		brush.oval(spot, Vector3(0.033, 0.033, 0.028), BONE, 0.25, 0, 6)
	var eye := mid + normal * width * 0.17
	for layer in [[0.42, dark], [0.36, trim], [0.29, PALETTE.party], [0.19, INK], [0.09, BONE]]:
		var r: float = width * layer[0]
		brush.oval(eye, Vector3(r, r, 0.037), layer[1], 0.56)
		eye += normal * 0.021 + across * 0.013

class_name AtelierFrame
extends RefCounted

const INK := Color(0.12, 0.075, 0.055)
const BONE := Color(0.86, 0.80, 0.66)
const GOLD := Color(0.80, 0.60, 0.26)
const LEATHER := Color(0.36, 0.24, 0.14)
const SIDES := [-1.0, 1.0]

var brush: AtelierBrush
var coat := AtelierBrush.Finish.PLAIN
var skin: Color
var accent: Color


func _init(tool: AtelierBrush, hide: Color, trim: Color) -> void:
	brush = tool
	skin = hide
	accent = trim


func build(look: Dictionary, mass: float, stance: float) -> void:
	var upright: bool = look.body == "biped"
	match look.get("surface", ""):
		"fur":
			coat = AtelierBrush.Finish.FUR
		"scales":
			coat = AtelierBrush.Finish.SCALES
	var head: Vector3
	if upright:
		head = _upright(mass, stance, look.get("mantle", false), look.get("pose") == "beckon")
	else:
		brush.coating = coat
		head = _running(mass, stance, look)
	_skull(head, 1.32 if upright else 1.0, look)


func _skull(c: Vector3, k: float, look: Dictionary) -> void:
	brush.coating = coat
	var knot := float(look.get("topknot", 0))
	if knot > 0:
		var tie := c + Vector3(0, 0.38, -0.114)
		brush.oval(tie, Vector3(0.154, 0.083, 0.146), INK)
		brush.oval(tie + Vector3.UP * 0.067, Vector3(0.119, 0.054, 0.108), GOLD)
		for i in range(-3, 4):
			var bend := tie + Vector3(i * 0.048, knot, -0.14)
			var end := tie + Vector3(i * 0.074, 0.136, -0.45 + absf(i) * 0.039)
			brush.arc(tie, bend, end, 0.063, INK.lightened(0.03 * (i + 3)), 0, 1, 1)
	var length := float(look.get("muzzle", 0))
	var fang := float(look.get("fang", 0))
	var horns := float(look.get("horns", 0))
	var snout := float(look.get("snout_width", 1))
	brush.oval(c, Vector3(0.32, 0.313, 0.3) * k, skin)
	var jaw := c + Vector3(0, -0.17, 0.16) * k
	var chin := jaw + Vector3(0, -0.028, length)
	brush.arc(jaw, jaw.lerp(chin, 0.5) + Vector3.DOWN * 0.048, chin, 0.145 * k, skin, 0.115 * k, 0.66)
	brush.oval(chin, Vector3(0.154, 0.1, 0.145) * k, skin.lightened(0.08))
	brush.coating = AtelierBrush.Finish.PLAIN
	var lip := chin + Vector3(0, 0.065, 0.024) * k
	brush.oval(lip, Vector3(0.176, 0.054, 0.143) * k, INK)
	var nose := c + Vector3(0, -0.072, 0.265) * k + Vector3.BACK * length
	if length > 0:
		brush.coating = coat
		var bridge := c + Vector3(0, -0.03, 0.13)
		brush.arc(bridge, bridge.lerp(nose, 0.6), nose, 0.143 * snout, skin, 0.111 * snout, 0.75 / snout)
		if horns == 0:
			brush.coating = AtelierBrush.Finish.PLAIN
		brush.oval(nose, Vector3(0.134 * snout, 0.095, 0.09), INK if horns == 0 else skin)
	else:
		brush.arc(c + Vector3(0, 0.085, 0.25) * k, nose + Vector3.BACK * 0.18,
			nose + Vector3(0, -0.055, 0.14), 0.069 * k, skin, 0.065, 1.2)
		brush.oval(nose + Vector3(0, -0.036, 0.116), Vector3(0.109, 0.072, 0.085), skin)
	for s: float in SIDES:
		brush.coating = AtelierBrush.Finish.PLAIN
		var eye := c + Vector3(0.163 * s * sqrt(snout), 0.036, 0.25) * k
		var tilt := 0.38 * s
		brush.oval(eye, Vector3(0.108, 0.071, 0.045) * k, INK, 0.2, tilt)
		brush.oval(eye + Vector3.BACK * 0.022 * k, Vector3(0.087, 0.050, 0.041) * k, GOLD.lightened(0.25), 0.75, tilt)
		var pupil := eye + Vector3(-s * 0.016, 0.006, 0.061) * k
		brush.oval(pupil, Vector3(0.03 / (snout * snout), 0.043, 0.016) * k, INK)
		brush.oval(pupil + Vector3(-0.009, 0.025, 0.015) * k, Vector3.ONE * 0.012 * k, BONE)
		brush.arc(c + Vector3(0.016 * s, 0.048, 0.295) * k, eye + Vector3(0, 0.099, 0.065) * k,
			c + Vector3(0.35 * s, 0.15, 0.07) * k, 0.056 * k, skin.darkened(0.15), 0, 1, 0.5)
		brush.arc(eye + Vector3.DOWN * 0.115 * k, c + Vector3(0.29 * s, -0.036, 0.21) * k,
			c + Vector3(0.325 * s, -0.126, 0.076) * k, 0.063 * k, skin.lightened(0.1))
		var nostril := nose + Vector3(s * 0.066, -0.038, 0.179) if length == 0 else nose + Vector3(s * 0.065, 0.027, 0.074)
		brush.oval(nostril, Vector3(0.024, 0.018, 0.014), INK)
		if fang > 0:
			var root := lip + Vector3(0.123 * s, -0.042, 0.076) * k
			var direction := 1.0 if length == 0 else -1.0
			if direction < 0:
				root.y += 0.097
			brush.arc(root, root + Vector3(0, 0.04 * direction, 0.055),
				root + Vector3(s * 0.03, direction * fang, 0.04), 0.039, BONE)
		if look.has("ears"):
			_ear(c + Vector3(s * 0.235, 0.084, 0) * k, s, look.ears, look.get("earrings", false))
		if horns > 0:
			for j in 4:
				var plate := nose.lerp(c, 0.27 + j * 0.142) + Vector3(0, 0.073 + j * 0.037, 0)
				brush.arc(plate, plate + Vector3(0.073 * s, 0.056, 0.016),
					plate + Vector3(0.151 * s, 0.009, -0.019), 0.04, skin.lightened(0.09))
			var root := c + Vector3(s * 0.195, 0.164, -0.02)
			var bend := root + Vector3(s * 0.21, horns * 0.36, -0.18)
			var tip := root + Vector3(s * 0.24, horns, -0.52)
			brush.arc(root, bend, tip, 0.112, BONE, 0, 1, 1)
			for i in 5:
				var t := i * 0.087
				brush.oval(root.lerp(bend, t).lerp(bend.lerp(tip, t), t), Vector3.ONE * (0.133 - t * 0.038), GOLD.lerp(BONE, t))
			for i in 3:
				var cheek := c + Vector3(s * 0.21, 0.06 - i * 0.082, 0.03)
				brush.arc(cheek, cheek + Vector3(s * 0.21, 0.032, -0.09),
					cheek + Vector3(s * 0.25, 0.16 - i * 0.062, -0.26), 0.089, skin, 0, 1, 1)


func _ear(root: Vector3, s: float, ears: Array, ring: bool) -> void:
	var tip := root + Vector3(s * float(ears[0]), ears[1], -0.14)
	var fold := root.lerp(tip, 0.42) + Vector3.DOWN * 0.058
	var axis := Vector3(float(ears[1]), -s * float(ears[0]), 0).normalized()
	brush.arc(root, fold, tip, 0.151, skin, 0, 0.54, 0, axis)
	brush.arc(root + Vector3.BACK * 0.082, fold + Vector3.BACK * 0.086,
		root.lerp(tip, 0.86) + Vector3.BACK * 0.029, 0.101, LEATHER, 0, 0.22, 0, axis)
	if ring:
		var center := fold + Vector3(0, -0.118, 0.038)
		var path := []
		var radii := []
		for i in 25:
			path.append(center + Vector3.UP.rotated(Vector3.BACK, TAU * i / 24) * 0.073)
			radii.append(0.019)
		brush.sweep(path, radii, GOLD, 1, 0, 0.9, Vector3.BACK)


func _upright(mass: float, stance: float, mantle: bool, beckon: bool) -> Vector3:
	var hips := Vector3(0, stance + 0.33, -0.125)
	var lean := 1.0 if beckon else 0.0
	var chest := hips + Vector3(0.122 * lean, 0.604 - lean * 0.052, 0.135 + lean * 0.107)
	var head := chest + Vector3(0.036 * lean, 0.508, 0.174)
	brush.coating = AtelierBrush.Finish.LEATHER
	brush.sweep([hips + Vector3.DOWN * 0.32, hips + Vector3.DOWN * 0.29, hips, hips.lerp(chest, 0.75),
		chest, chest + Vector3.UP * 0.166], [0, 0.428, 0.306, 0.377 * mass, 0.4 * mass, 0.16],
		LEATHER, 0.82, 0.72, 0.18, Vector3.RIGHT, 48)
	brush.oval(hips, Vector3(0.361, 0.111, 0.296), INK)
	brush.oval(hips + Vector3.BACK * 0.29, Vector3(0.119, 0.097, 0.037), GOLD)
	brush.oval(hips + Vector3.BACK * 0.32, Vector3(0.075, 0.057, 0.022), LEATHER)
	brush.arc(hips + Vector3(-0.26, 0.017, 0.16), chest + Vector3(0, -0.12, 0.604),
		chest + Vector3(0.33, 0.095, 0.17), 0.068, INK, 0.07, 0.45)
	for i in 5:
		var t := 0.12 + i * 0.15
		var start := hips + Vector3(-0.26, 0.017, 0.16)
		var bend := chest + Vector3(0, -0.12, 0.604)
		var end := chest + Vector3(0.33, 0.095, 0.17)
		var stud := start.lerp(bend, t).lerp(bend.lerp(end, t), t)
		brush.oval(stud + Vector3.BACK * 0.044, Vector3.ONE * 0.024, GOLD)
	if mantle:
		brush.coating = AtelierBrush.Finish.WEAVE
		var collar := chest + Vector3.UP * 0.11
		var hem := hips + Vector3(-0.53 * lean, -0.48, -0.63)
		var fold := chest + Vector3(-0.21 * lean, -0.25, -0.44)
		var seam := hem.lerp(fold, 0.113)
		brush.sweep([hem, seam, fold, collar], [0.585, 0.592, 0.502, 0.345],
			accent, 0.28, 1.9, 0.14, Vector3.RIGHT, 48)
		# Repeat the hem profile for a raised, contrasting stitched border.
		var along := (fold - hem).normalized()
		brush.sweep([seam - along * 0.021, seam, seam + along * 0.021],
			[0.585, 0.617, 0.585], GOLD, 0.29, 1.9, 0.44, Vector3.RIGHT, 48)
		for i in 3:
			brush.oval(collar + Vector3.UP * i * 0.071, Vector3(0.475 - i * 0.032, 0.136, 0.421), accent.lightened(i * 0.05))
		brush.oval(collar + Vector3(-0.24, 0.003, 0.35), Vector3.ONE * 0.073, GOLD)
	brush.oval(chest + Vector3.UP * 0.21, Vector3.ONE * 0.204, skin)
	for s: float in SIDES:
		brush.coating = AtelierBrush.Finish.LEATHER
		var foot := Vector3(s * 0.455, 0.105, (0.19 + lean * 0.195) * s)
		var knee := foot + Vector3(s * 0.075, 0.355, 0.094)
		brush.arc(hips + Vector3.RIGHT * s * 0.17, knee + Vector3.UP * 0.125, knee, 0.169, LEATHER.darkened(0.37), 0.118)
		brush.oval(knee, Vector3.ONE * 0.135, LEATHER.darkened(0.35))
		brush.arc(knee, knee.lerp(foot, 0.6), foot, 0.126, LEATHER, 0.11)
		brush.oval(foot + Vector3.BACK * 0.057, Vector3(0.156, 0.122, 0.238), LEATHER.darkened(0.44))
		for i in 3:
			brush.oval(knee.lerp(foot, 0.24 + i * 0.17), Vector3(0.158, 0.056, 0.165), LEATHER.lightened(i * 0.07))
		var shoulder := chest + Vector3(s * 0.334, 0.052 * s * lean, 0.115 * s * lean)
		var elbow := shoulder + Vector3(s * 0.274, -0.28, -0.053)
		var hand := elbow + Vector3(0.128 * s, 0.23 * s, 0.386)
		if beckon:
			elbow = shoulder + Vector3(s * 0.335, -0.168, s * 0.163)
			hand = elbow + (Vector3(0.25, 0.266, 0.327) if s > 0 else Vector3(-0.32, -0.142, 0.267))
		brush.arc(shoulder, shoulder.lerp(elbow, 0.48), elbow, 0.149, LEATHER, 0.126)
		brush.oval(shoulder, Vector3(0.211, 0.169, 0.233), LEATHER.darkened(0.32))
		brush.coating = AtelierBrush.Finish.PLAIN
		brush.oval(elbow, Vector3.ONE * 0.122, skin)
		brush.arc(elbow, elbow.lerp(hand, 0.47), hand, 0.112, skin, 0.083)
		var axis := (hand - elbow).normalized()
		var cuff := elbow.lerp(hand, 0.59)
		brush.sweep([cuff - axis * 0.117, cuff - axis * 0.096, cuff + axis * 0.074, cuff + axis * 0.09],
			[0.095, 0.148, 0.126, 0.093], INK)
		for j in 2:
			var band := cuff + axis * (-0.078 + 0.13 * j)
			var r := 0.15 - j * 0.016
			brush.sweep([band - axis * 0.021, band, band + axis * 0.021], [r - 0.01, r, r - 0.01], GOLD, 1, 0, 0.77)
		brush.oval(hand, Vector3(0.127, 0.143, 0.125), skin)
		for i in 4:
			if beckon:
				var base := hand + Vector3(0.063 * s, 0.013, (i - 1.5) * 0.056)
				var upward := 1.0 if s > 0 else -0.52
				var curl := Vector3(s * 0.151, upward * (0.141 - 0.018 * i), (i - 1.5) * 0.039)
				brush.arc(base, base + curl, base + Vector3(0.074 * s, upward * (0.228 - 0.029 * i), curl.z), 0.038, skin, 0.019)
				continue
			var knuckle := hand + Vector3(s * 0.051, i * 0.061 - 0.084, 0.061)
			brush.arc(knuckle, knuckle + Vector3(0, 0, 0.127), knuckle + Vector3(-s * 0.124, -0.039, 0.088), 0.037, skin, 0.018)
		brush.oval(hand + Vector3(-s * 0.076, 0.058, 0.08), Vector3(0.065, 0.055, 0.108), skin.lightened(0.09))
	return head


func _running(mass: float, stance: float, look: Dictionary) -> Vector3:
	var rise := float(look.get("rise", 0))
	var ruff := float(look.get("ruff", 0))
	var spines := float(look.get("spines", 0))
	var span := float(look.get("membrane", 0))
	var hips := Vector3(0, stance + 0.31, -0.62)
	var chest := Vector3(0, hips.y + 0.09, 0.32)
	var head := chest + Vector3(0, 0.23 + rise, 0.52)
	var bend := chest + Vector3(0, 0.27 + rise, 0.12)
	brush.sweep([hips, hips.lerp(chest, 0.22), hips.lerp(chest, 0.48) + Vector3.UP * 0.046,
		hips.lerp(chest, 0.77), chest], [0.238 * mass, 0.25 * mass, 0.285 * mass, 0.312 * mass, 0.282 * mass],
		skin, 1.13, 0, 0.24, Vector3.RIGHT, 32)
	brush.oval(chest, Vector3(0.298 * mass, 0.41, 0.378), skin)
	brush.oval(hips, Vector3(0.29 * mass, 0.316, 0.352), skin)
	brush.arc(chest, bend, head, 0.188 * mass, skin, 0.161)
	brush.coating = AtelierBrush.Finish.PLAIN
	for i in 8:
		var t := i / 9.0
		var center := chest.lerp(bend, t).lerp(bend.lerp(head, t), t)
		var r := lerpf(0.24 * mass, 0.2, t)
		brush.oval(center + Vector3(0, -0.062, r * 0.733), Vector3(r * 0.69, 0.129, r * 0.57), accent.darkened(t * 0.22))
		if spines > 0:
			var base := center + Vector3(0, r * t, -r * (1.0 - t))
			brush.arc(base, base + Vector3(0, 0.194, -0.114), base + Vector3(0, spines * 1.45, -0.278), 0.094, accent, 0, 1, 1)
	for s: float in SIDES:
		_paws(hips, chest, s, mass, ruff > 0, float(look.get("flare", 0)))
		brush.coating = coat
		if ruff > 0:
			_mane(head, s, ruff)
		if spines > 0:
			for row in 3:
				for j in 7:
					var p := chest.lerp(hips, (j + 0.5 * (row % 2)) / 7.0)
					p += Vector3(s * (0.11 + row * 0.102), 0.31 - row * 0.068, 0)
					brush.arc(p, p + Vector3(s * 0.13, 0.18, -0.127), p + Vector3(s * 0.12, 0.111, -0.295),
						0.096, skin.lerp(accent, 0.098 * (3 - row)), 0, 0.59, 0.84)
		if span > 0:
			brush.coating = AtelierBrush.Finish.PLAIN
			_membrane(chest, s, span)
	var length := float(look.get("tail", 0))
	if length > 0:
		brush.coating = coat
		var end := hips + Vector3(length * 0.78, -0.57, -length * 0.65)
		var curve := hips + Vector3(0.25, 0.16, -length)
		if ruff > 0:
			brush.arc(hips, curve, hips.lerp(curve, 0.68).lerp(curve.lerp(end, 0.68), 0.68), 0.171, skin, 0, 1.32, 1)
			for i in 16:
				var t := 0.2 + i * 0.043
				var p := hips.lerp(curve, t).lerp(curve.lerp(end, t), t)
				var tuft := Vector3(0.138, 0.09 * sin(i * 2.47), -0.128)
				brush.arc(p, p + tuft, p.lerp(end, 0.57) + tuft, 0.116, skin.lerp(accent, t * t), 0, 1, 0.84)
		else:
			brush.arc(hips, curve, end, 0.228, skin, 0, 1, 0.75)
			brush.coating = AtelierBrush.Finish.PLAIN
			for i in 10:
				var t := i * 0.09
				var p := hips.lerp(curve, t).lerp(curve.lerp(end, t), t)
				brush.arc(p, p + Vector3.UP * 0.18, p + Vector3(0.124, (1.0 - t) * (0.25 + spines), -0.146), 0.077, accent)
	return head


func _paws(hips: Vector3, chest: Vector3, s: float, mass: float, fur: bool, flare: float) -> void:
	for front in [true, false]:
		brush.coating = coat
		var root := (chest if front else hips) + Vector3.RIGHT * s * 0.196 * mass
		var knee := root + Vector3(s * (0.124 + flare), -0.315, -0.12 if front else 0.224)
		var foot := Vector3(s * (flare + (0.419 if front else 0.391)), 0.091, root.z + (0.24 if front else -0.05) + s * 0.214)
		var hock := foot + Vector3(0, 0.224, -0.071 if front else -0.213)
		# One uninterrupted muscle profile from shoulder or haunch down to the wrist.
		var crest := root + Vector3.UP * 0.258
		var bulge := root.lerp(knee, 0.45) + Vector3(0, 0, 0.052 if front else 0.089)
		var width := (0.146 if front else 0.172) * mass
		brush.sweep([crest, crest.lerp(root, 0.4), root, bulge, bulge.lerp(knee, 0.71),
			knee, knee.lerp(hock, 0.29), knee.lerp(hock, 0.71), hock, hock.lerp(foot, 0.52), foot],
			[0, width * 0.75, width, width * 0.96, width * 0.76, 0.128, 0.116, 0.084, 0.089, 0.072, 0.081],
			skin, 1.18, 0.16, 0.21, Vector3.RIGHT, 24)
		if flare > 0:
			for i in 4:
				var p := root.lerp(knee, i * 0.284) + Vector3(s * 0.104, 0, 0)
				brush.arc(p, p + Vector3(s * 0.164, 0.062, 0.042),
					p + Vector3(s * 0.205, 0.114, -0.167), 0.107 - i * 0.012,
					skin.lerp(accent, 0.18 + i * 0.048), 0, 0.85, 1)
			for i in 3:
				var p := knee.lerp(hock, 0.24 + i * 0.24)
				var r := 0.143 - i * 0.013
				brush.oval(p, Vector3(r, 0.071, r), skin.lightened(0.024 * i))
		if fur:
			for i in 10:
				var t := i * 0.092
				var p := root.lerp(bulge, t) + Vector3(s * width * 0.49, 0.147 - t * 0.186, -0.14 + sin(i * 3.6) * 0.087)
				var flow := Vector3(s * 0.093, -0.132 - 0.058 * cos(i * 2.4), -0.14)
				brush.arc(p, p + flow * 0.51 + Vector3.RIGHT * s * 0.062, p + flow, 0.055, skin.darkened(0.08 * sin(i)), 0, 1.32, 0, Vector3.RIGHT, 4)
		var sock := skin.lerp(accent, 0.52 if fur else 0.12)
		brush.sweep([hock.lerp(knee, 0.29), hock.lerp(knee, 0.16), hock, hock.lerp(foot, 0.22),
			hock.lerp(foot, 0.57), foot], [0.07, 0.093, 0.099, 0.093, 0.082, 0.105], sock, 1.15)
		brush.oval(foot, Vector3(0.142, 0.098, 0.157), sock)
		for j in range(-1, 2):
			var toe := foot + Vector3(j * 0.086, -0.015, 0.088 + 0.035 * (1 - absi(j)))
			brush.coating = coat
			brush.oval(toe, Vector3(0.061, 0.073, 0.101), sock.lightened(0.081))
			brush.coating = AtelierBrush.Finish.PLAIN
			brush.arc(toe, toe + Vector3.BACK * 0.103, toe + Vector3(0, -0.06, 0.16), 0.044, INK if fur else BONE)


func _mane(head: Vector3, s: float, length: float) -> void:
	# Break the outline with overlapping locks that follow the neck and shoulder.
	for row in 7:
		for j in 21:
			var phase := j * 9.87 + row * 2.67 + s
			var angle := 0.062 + j * 0.139 + 0.079 * sin(phase)
			var radial := Vector3(s * sin(angle), cos(angle), 0)
			var radius := 0.219 + 0.014 * row
			var p := head + radial * radius + Vector3(0, -0.029 * row, -0.103 * row)
			var flow := Vector3(0.071 * s, -0.127 - 0.042 * row, -length) * (0.81 + 0.27 * sin(phase))
			var tip := p + radial * (0.141 + 0.048 * sin(phase * 4.2)) + flow
			var tint := (1.0 - smoothstep(-0.87, 0.35, radial.y)) * 0.81 + 0.083 * sin(phase)
			var color := skin.darkened(0.14).lerp(accent, tint)
			brush.arc(p, p + radial * 0.154 + flow * 0.37, tip, 0.042, color, 0, 1.31, 0, radial, 4)


func _membrane(chest: Vector3, s: float, span: float) -> void:
	var shoulder := chest + Vector3(s * 0.19, 0.116, -0.114)
	var wrist := shoulder + Vector3(s * 0.755, 1.06, -0.39) * span
	var elbow := shoulder + Vector3(s * 0.371, 0.39, -0.505) * span
	brush.arc(shoulder, elbow, wrist, 0.137, skin, 0.073, 1, 0.83)
	brush.arc(wrist, wrist + Vector3(0, 0.193, 0), wrist + Vector3(s * 0.114, 0.244, 0.062), 0.074, BONE)
	var ribs := [Vector3(0.83, 0.38, -0.64), Vector3(0.78, -0.45, -0.85),
		Vector3(0.49, -0.991, -0.796), Vector3(-0.059, -1.258, -0.714),
		Vector3(-0.671, -1.126, -0.391)]
	var last := []
	for offset: Vector3 in ribs:
		var end := wrist + offset * Vector3(s, 1, 1) * span
		var bend := wrist.lerp(end, 0.56) + Vector3(s * 0.094, 0.29, 0.126)
		var rib := []
		for i in 17:
			var t := i / 16.0
			rib.append(wrist.lerp(bend, t).lerp(bend.lerp(end, t), t))
		brush.arc(wrist, bend, end, 0.056, skin.lightened(0.14), 0.008, 1, 0.78)
		if not last.is_empty():
			brush.web(last, rib, skin.darkened(0.41).lerp(GOLD, 0.17), s)
		last = rib

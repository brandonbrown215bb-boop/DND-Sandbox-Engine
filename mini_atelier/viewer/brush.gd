extends RefCounted

## Each section has a centre, a radius and a shared aspect ratio. Transport the
## cross-section along a curved spine to keep the flutes from twisting.
enum Finish { PLAIN, FUR, SCALES, LEATHER, WEAVE, MEMBRANE }
var coating := Finish.PLAIN
var points := PackedVector3Array()
var pigments := PackedColorArray()
var finishes := PackedVector2Array()
var indices := PackedInt32Array()


func sweep(path: Array, radii: Array, color: Color, aspect := 1.0, flutes := 0.0,
		gloss := 0.25, axis := Vector3.RIGHT, sides := 16) -> void:
	var start := points.size()
	var across := axis
	for i in path.size():
		var tangent: Vector3 = (path[mini(i + 1, path.size() - 1)] - path[maxi(i - 1, 0)]).normalized()
		if absf(across.dot(tangent)) > 0.999:
			across = Vector3.UP if absf(tangent.y) < 0.9 else Vector3.BACK
		across = across.slide(tangent).normalized()
		var up := tangent.cross(across)
		var t := float(i) / (path.size() - 1)
		var wash := smoothstep(0.0, 0.32, t)
		for j in sides:
			var a := j * TAU / sides
			var ridge := pow(0.5 + 0.5 * cos(a * 6.0), 2.0) * flutes
			var offset := (across * cos(a) + up * sin(a) * aspect) * float(radii[i])
			points.append(path[i] + offset * (1.0 + 0.09 * ridge))
			var pigment := color.darkened(0.52 * (1.0 - wash))
			pigment = pigment.lightened(0.13 * ridge + 0.18 * pow(t, 5.0))
			pigments.append(pigment)
			finishes.append(Vector2(gloss, coating))
			if i > 0:
				var b := start + i * sides
				var u := b + j
				var v := b + (j + 1) % sides
				indices.append_array(PackedInt32Array([u - sides, u, v, u - sides, v, v - sides]))


func oval(c: Vector3, r: Vector3, color: Color, gloss := 0.25, tilt := 0.0, steps := 12) -> void:
	var path := []
	var radii := []
	for i in steps + 1:
		var a := PI * i / steps
		path.append(c - Vector3.UP.rotated(Vector3.BACK, tilt) * r.y * cos(a))
		radii.append(r.x * sin(a))
	sweep(path, radii, color, r.z / r.x, 0, gloss, Vector3.RIGHT.rotated(Vector3.BACK, tilt), steps * 2)


func arc(a: Vector3, b: Vector3, c: Vector3, width: float, color: Color,
		tip := 0.0, aspect := 1.0, flutes := 0.0, axis := Vector3.RIGHT, steps := 10) -> void:
	var path := []
	var radii := []
	for i in steps + 1:
		var t := float(i) / steps
		path.append(a.lerp(b, t).lerp(b.lerp(c, t), t))
		radii.append(lerpf(width, tip, t) * (1.0 + 0.42 * sin(t * PI)))
	sweep(path, radii, color, aspect, flutes, 0.4, axis, mini(12, steps * 2) if flutes == 0 else 24)


## Stretch scalloped panels between the curved fingers of a wing.
func web(left: Array, right: Array, color: Color, side: float) -> void:
	var start := points.size()
	for i in left.size():
		var t := float(i) / (left.size() - 1)
		for j in 17:
			var u := j / 16.0
			var billow := sin(PI * u)
			var p: Vector3 = left[i].lerp(right[i], u)
			p = p.lerp(left[0], 0.226 * billow * pow(t, 4))
			p.z -= 0.13 * billow * t
			points.append(p)
			pigments.append(color.lightened(0.24 * billow * t + 0.08 * pow(t, 9)))
			finishes.append(Vector2(0.14, Finish.MEMBRANE))
			if i and j:
				var a := start + i * 17 + j
				if side > 0:
					indices.append_array(PackedInt32Array([a, a - 17, a - 1, a - 17, a - 18, a - 1]))
				else:
					indices.append_array(PackedInt32Array([a, a - 1, a - 17, a - 17, a - 1, a - 18]))


func finish(size: float) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in points.size():
		surface.set_color(pigments[i])
		surface.set_uv(finishes[i])
		surface.add_vertex(points[i] * size)
	for index in indices:
		surface.add_index(index)
	surface.generate_normals()
	return surface.commit()

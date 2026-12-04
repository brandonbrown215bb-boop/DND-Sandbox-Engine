class_name DiceTray3D
extends Control

## Self-contained 3D Grimoire dice tray overlay.
## Renders procedural brass-inlaid obsidian polyhedra (d4, d6, d8, d10, d12, d20)
## with deterministic tumble physics that land with the exact rolled face up.
## Non-blocking (MOUSE_FILTER_IGNORE) and gracefully no-ops in headless mode.

const MAX_VISIBLE_DICE := 6
const SIM_DT := 1.0 / 120.0
const HOLD_DURATION := 1.8
const FADE_DURATION := 0.45
const TRAY_HALF_X := 2.35
const TRAY_HALF_Z := 1.25
const GRAVITY := -24.0
const LABEL_OFFSET := 0.014

# Cached polyhedron definitions: sides -> { "body_mesh": ArrayMesh, "edge_mesh": ArrayMesh, "faces": Array[Dictionary], "rest_y": float }
static var _poly_cache: Dictionary = {}

var _viewport_container: SubViewportContainer
var _viewport: SubViewport
var _dice_root: Node3D
var _badge_panel: PanelContainer
var _badge_kind: Label
var _badge_total: Label
var _badge_detail: Label

var _active_dice: Array[Dictionary] = []
var _elapsed := 0.0
var _max_roll_duration := 0.0
var _settle_elapsed := 0.0
var _fade_elapsed := 0.0
var _phase := "idle" # "idle", "rolling", "holding", "fading"
var _rng := RandomNumberGenerator.new()

var _obsidian_mat: StandardMaterial3D
var _brass_edge_mat: StandardMaterial3D
var _dropped_mat: StandardMaterial3D
var _crit_mat: StandardMaterial3D
var _fumble_mat: StandardMaterial3D


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	set_process(false)
	_rng.randomize()
	if _is_headless():
		return
	_build_materials()
	_build_viewport_scene()
	_build_badge()


func _is_headless() -> bool:
	return DisplayServer.get_name() == "headless"


func show_roll(result: Dictionary) -> void:
	if _is_headless() or _dice_root == null:
		return
	var rolls_raw: Array = result.get("rolls", [])
	if rolls_raw.is_empty():
		return
	var sides := maxi(2, int(result.get("sides", 20)))
	var roll_type := str(result.get("type", "single"))
	var total := int(result.get("total", 0))
	var kept_raw: Array = result.get("kept", [])

	var entries: Array[Dictionary] = []
	for i in rolls_raw.size():
		var is_kept := true if i >= kept_raw.size() else bool(kept_raw[i])
		entries.append({"value": int(rolls_raw[i]), "kept": is_kept})

	var visible_entries := _select_visible_entries(entries)
	_clear_active_dice()
	modulate.a = 1.0
	visible = true
	_elapsed = 0.0
	_settle_elapsed = 0.0
	_fade_elapsed = 0.0
	_max_roll_duration = 0.0
	_phase = "rolling"

	var slots := _compute_landing_slots(visible_entries.size())
	var poly_sides := _resolve_poly_sides(sides)
	var poly := _get_polyhedron(poly_sides)

	for i in visible_entries.size():
		var entry := visible_entries[i]
		var val := int(entry["value"])
		var is_kept := bool(entry["kept"])
		var is_crit := is_kept and sides == 20 and val == 20
		var is_fumble := is_kept and sides == 20 and val == 1
		var face_value := _map_value_to_face(val, poly_sides)
		var die_record := _spawn_die(poly, poly_sides, face_value, slots[i], i, visible_entries.size(), is_kept, is_crit, is_fumble)
		_active_dice.append(die_record)
		_max_roll_duration = maxf(_max_roll_duration, float(die_record["duration"]))

	_update_badge(roll_type, sides, entries, total)
	set_process(true)


func clear_tray() -> void:
	_clear_active_dice()
	_phase = "idle"
	visible = false
	modulate.a = 1.0
	set_process(false)


func _process(delta: float) -> void:
	if _phase == "idle":
		set_process(false)
		return
	if _phase == "rolling":
		_elapsed += delta
		var all_settled := true
		for die in _active_dice:
			var duration: float = die["duration"]
			var t := minf(_elapsed, duration)
			_apply_die_frame(die, t)
			if _elapsed < duration:
				all_settled = false
			elif not bool(die["settled"]):
				die["settled"] = true
				_on_die_settled(die)
		if all_settled:
			_phase = "holding"
			_settle_elapsed = 0.0
			if _badge_panel != null:
				_badge_panel.visible = true
	elif _phase == "holding":
		_settle_elapsed += delta
		_update_settled_effects(delta)
		if _settle_elapsed >= HOLD_DURATION:
			_phase = "fading"
			_fade_elapsed = 0.0
	elif _phase == "fading":
		_fade_elapsed += delta
		var alpha := clampf(1.0 - (_fade_elapsed / FADE_DURATION), 0.0, 1.0)
		modulate.a = alpha
		if _fade_elapsed >= FADE_DURATION:
			clear_tray()


func _build_materials() -> void:
	var profile := UiThemeProfile.current()
	var obsidian_base := profile.color("surface/raised") if profile != null else Color(0.09, 0.098, 0.122, 1.0)
	var brass_primary := profile.color("accent/primary") if profile != null else Color(0.776, 0.604, 0.290, 1.0)
	var brass_bright := profile.color("focus/ring") if profile != null else Color(0.941, 0.788, 0.427, 1.0)
	var crimson := profile.color("state/danger") if profile != null else Color(0.890, 0.514, 0.490, 1.0)

	_obsidian_mat = StandardMaterial3D.new()
	_obsidian_mat.albedo_color = obsidian_base.darkened(0.32)
	_obsidian_mat.metallic = 0.28
	_obsidian_mat.roughness = 0.26
	_obsidian_mat.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX

	_brass_edge_mat = StandardMaterial3D.new()
	_brass_edge_mat.albedo_color = brass_primary
	_brass_edge_mat.metallic = 0.85
	_brass_edge_mat.roughness = 0.28
	_brass_edge_mat.emission_enabled = true
	_brass_edge_mat.emission = brass_primary * 0.22
	_brass_edge_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	_dropped_mat = StandardMaterial3D.new()
	_dropped_mat.albedo_color = Color(0.20, 0.20, 0.22, 0.42)
	_dropped_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_dropped_mat.metallic = 0.05
	_dropped_mat.roughness = 0.85

	_crit_mat = _obsidian_mat.duplicate()
	_crit_mat.emission_enabled = true
	_crit_mat.emission = brass_bright
	_crit_mat.emission_energy_multiplier = 0.35

	_fumble_mat = _obsidian_mat.duplicate()
	_fumble_mat.emission_enabled = true
	_fumble_mat.emission = crimson
	_fumble_mat.emission_energy_multiplier = 0.35


func _build_viewport_scene() -> void:
	_viewport_container = SubViewportContainer.new()
	_viewport_container.name = "DiceViewportContainer"
	_viewport_container.stretch = true
	_viewport_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_viewport_container)
	_viewport_container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_viewport = SubViewport.new()
	_viewport.name = "DiceSubViewport"
	_viewport.transparent_bg = true
	_viewport.own_world_3d = true
	_viewport.gui_disable_input = true
	_viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	_viewport.msaa_3d = Viewport.MSAA_2X
	_viewport_container.add_child(_viewport)

	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.28, 0.24, 0.20, 1.0)
	env.ambient_light_energy = 0.65

	var world_env := WorldEnvironment.new()
	world_env.environment = env
	_viewport.add_child(world_env)

	var camera := Camera3D.new()
	camera.name = "TrayCamera"
	camera.fov = 34.0
	camera.near = 0.1
	camera.far = 40.0
	camera.position = Vector3(0.0, 7.6, 3.1)
	_viewport.add_child(camera)
	camera.look_at(Vector3(0.0, 0.1, 0.15), Vector3.UP)

	var key_light := DirectionalLight3D.new()
	key_light.name = "WarmBrassKey"
	key_light.light_color = Color(1.0, 0.90, 0.72, 1.0)
	key_light.light_energy = 1.7
	key_light.rotation_degrees = Vector3(-56.0, -28.0, 0.0)
	_viewport.add_child(key_light)

	var rim_light := OmniLight3D.new()
	rim_light.name = "SlateRimLight"
	rim_light.light_color = Color(0.62, 0.72, 0.88, 1.0)
	rim_light.light_energy = 1.1
	rim_light.omni_range = 16.0
	rim_light.position = Vector3(3.8, 4.2, -2.6)
	_viewport.add_child(rim_light)

	var fill_light := OmniLight3D.new()
	fill_light.name = "BrassFillLight"
	fill_light.light_color = Color(0.88, 0.68, 0.34, 1.0)
	fill_light.light_energy = 0.65
	fill_light.omni_range = 12.0
	fill_light.position = Vector3(-3.0, 2.2, 2.8)
	_viewport.add_child(fill_light)

	_dice_root = Node3D.new()
	_dice_root.name = "DiceRoot"
	_viewport.add_child(_dice_root)


func _build_badge() -> void:
	var profile := UiThemeProfile.current()
	var surface_col := profile.color("surface/overlay") if profile != null else Color(0.125, 0.137, 0.169, 1.0)
	var border_col := profile.color("border/strong") if profile != null else Color(0.475, 0.388, 0.243, 1.0)
	var text_col := profile.color("text/primary") if profile != null else Color(0.910, 0.878, 0.820, 1.0)
	var muted_col := profile.color("text/muted") if profile != null else Color(0.667, 0.631, 0.565, 1.0)

	var style := StyleBoxFlat.new()
	style.bg_color = Color(surface_col.r, surface_col.g, surface_col.b, 0.90)
	style.border_color = border_col
	style.set_border_width_all(1)
	style.set_corner_radius_all(4)
	style.content_margin_left = 12
	style.content_margin_right = 12
	style.content_margin_top = 4
	style.content_margin_bottom = 4

	var anchor := HBoxContainer.new()
	anchor.name = "BadgeAnchor"
	anchor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	anchor.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(anchor)
	anchor.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	anchor.offset_top = -38
	anchor.offset_bottom = -4

	_badge_panel = PanelContainer.new()
	_badge_panel.name = "RollReadoutBadge"
	_badge_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_badge_panel.add_theme_stylebox_override("panel", style)
	_badge_panel.visible = false
	anchor.add_child(_badge_panel)

	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 8)
	_badge_panel.add_child(row)

	_badge_kind = Label.new()
	_badge_kind.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_badge_kind.add_theme_font_size_override("font_size", 13)
	_badge_kind.add_theme_color_override("font_color", muted_col)
	row.add_child(_badge_kind)

	_badge_total = Label.new()
	_badge_total.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_badge_total.add_theme_font_size_override("font_size", 18)
	_badge_total.add_theme_color_override("font_color", text_col)
	row.add_child(_badge_total)

	_badge_detail = Label.new()
	_badge_detail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_badge_detail.add_theme_font_size_override("font_size", 12)
	_badge_detail.add_theme_color_override("font_color", muted_col)
	row.add_child(_badge_detail)


func _update_badge(roll_type: String, sides: int, entries: Array[Dictionary], total: int) -> void:
	if _badge_panel == null:
		return
	var profile := UiThemeProfile.current()
	var text_col := profile.color("text/primary") if profile != null else Color(0.910, 0.878, 0.820, 1.0)
	var gold_col := profile.color("focus/ring") if profile != null else Color(0.941, 0.788, 0.427, 1.0)
	var crimson_col := profile.color("state/danger") if profile != null else Color(0.890, 0.514, 0.490, 1.0)

	var prefix := ""
	if roll_type == "advantage":
		prefix = "ADV d%d" % sides
	elif roll_type == "disadvantage":
		prefix = "DIS d%d" % sides
	elif entries.size() > 1:
		prefix = "%dd%d" % [entries.size(), sides]
	else:
		prefix = "d%d" % sides
	_badge_kind.text = prefix

	var is_nat_20 := false
	var is_nat_1 := false
	if sides == 20:
		for e in entries:
			if bool(e["kept"]):
				if int(e["value"]) == 20:
					is_nat_20 = true
				elif int(e["value"]) == 1:
					is_nat_1 = true

	if is_nat_20:
		_badge_total.text = "NAT 20"
		_badge_total.add_theme_color_override("font_color", gold_col)
	elif is_nat_1:
		_badge_total.text = "NAT 1"
		_badge_total.add_theme_color_override("font_color", crimson_col)
	else:
		_badge_total.text = str(total)
		_badge_total.add_theme_color_override("font_color", text_col)

	var detail_parts: Array[String] = []
	if entries.size() > 1:
		var shown := mini(entries.size(), MAX_VISIBLE_DICE)
		for i in shown:
			var e := entries[i]
			detail_parts.append(str(e["value"]) if bool(e["kept"]) else "(%d)" % int(e["value"]))
		if entries.size() > MAX_VISIBLE_DICE:
			detail_parts.append("+%d" % (entries.size() - MAX_VISIBLE_DICE))
	_badge_detail.text = "· " + " ".join(detail_parts) if not detail_parts.is_empty() else ""
	_badge_detail.visible = not detail_parts.is_empty()
	_badge_panel.visible = false


func _select_visible_entries(entries: Array[Dictionary]) -> Array[Dictionary]:
	if entries.size() <= MAX_VISIBLE_DICE:
		return entries
	var kept_list: Array[Dictionary] = []
	var dropped_list: Array[Dictionary] = []
	for e in entries:
		if bool(e["kept"]):
			kept_list.append(e)
		else:
			dropped_list.append(e)
	var selected: Array[Dictionary] = []
	for e in kept_list:
		if selected.size() < MAX_VISIBLE_DICE:
			selected.append(e)
	for e in dropped_list:
		if selected.size() < MAX_VISIBLE_DICE:
			selected.append(e)
	return selected


func _compute_landing_slots(count: int) -> Array[Vector3]:
	var slots: Array[Vector3] = []
	match count:
		1:
			slots.append(Vector3(_rng.randf_range(-0.25, 0.25), 0.0, _rng.randf_range(-0.15, 0.15)))
		2:
			slots.append(Vector3(-0.85, 0.0, _rng.randf_range(-0.18, 0.18)))
			slots.append(Vector3(0.85, 0.0, _rng.randf_range(-0.18, 0.18)))
		3:
			slots.append(Vector3(-1.35, 0.0, -0.15))
			slots.append(Vector3(0.0, 0.0, 0.22))
			slots.append(Vector3(1.35, 0.0, -0.15))
		4:
			slots.append(Vector3(-1.05, 0.0, -0.58))
			slots.append(Vector3(1.05, 0.0, -0.58))
			slots.append(Vector3(-1.05, 0.0, 0.58))
			slots.append(Vector3(1.05, 0.0, 0.58))
		5:
			slots.append(Vector3(-1.45, 0.0, -0.55))
			slots.append(Vector3(0.0, 0.0, -0.60))
			slots.append(Vector3(1.45, 0.0, -0.55))
			slots.append(Vector3(-0.78, 0.0, 0.62))
			slots.append(Vector3(0.78, 0.0, 0.62))
		_:
			slots.append(Vector3(-1.48, 0.0, -0.58))
			slots.append(Vector3(0.0, 0.0, -0.58))
			slots.append(Vector3(1.48, 0.0, -0.58))
			slots.append(Vector3(-1.48, 0.0, 0.58))
			slots.append(Vector3(0.0, 0.0, 0.58))
			slots.append(Vector3(1.48, 0.0, 0.58))
	return slots


func _resolve_poly_sides(sides: int) -> int:
	if sides in [4, 6, 8, 10, 12, 20]:
		return sides
	if sides == 100:
		return 10
	if sides <= 4:
		return 4
	if sides <= 6:
		return 6
	if sides <= 8:
		return 8
	if sides <= 10:
		return 10
	if sides <= 12:
		return 12
	return 20


func _map_value_to_face(value: int, poly_sides: int) -> int:
	if value >= 1 and value <= poly_sides:
		return value
	return ((maxi(1, value) - 1) % poly_sides) + 1


func _spawn_die(poly: Dictionary, poly_sides: int, face_value: int, target_slot: Vector3, index: int, total_count: int, is_kept: bool, is_crit: bool, is_fumble: bool) -> Dictionary:
	var root := Node3D.new()
	root.name = "Die_%d_d%d" % [index, poly_sides]
	var scale_factor := 1.0 if total_count <= 2 else (0.88 if total_count <= 4 else 0.78)
	root.scale = Vector3.ONE * scale_factor
	_dice_root.add_child(root)

	var body_inst := MeshInstance3D.new()
	body_inst.mesh = poly["body_mesh"]
	body_inst.material_override = _obsidian_mat
	root.add_child(body_inst)

	var edge_inst := MeshInstance3D.new()
	edge_inst.mesh = poly["edge_mesh"]
	edge_inst.material_override = _brass_edge_mat
	root.add_child(edge_inst)

	var profile := UiThemeProfile.current()
	var brass_text := profile.color("focus/ring") if profile != null else Color(0.941, 0.788, 0.427, 1.0)
	var labels: Array[Label3D] = []
	var label_defs: Array = poly["labels"]
	var pixel_size: float = poly["label_pixel_size"]
	for ldef in label_defs:
		var lbl := Label3D.new()
		lbl.text = str(ldef["text"])
		lbl.font_size = 64
		lbl.pixel_size = pixel_size
		lbl.modulate = brass_text
		lbl.outline_modulate = Color(0.03, 0.03, 0.04, 1.0)
		lbl.outline_size = 10
		lbl.shaded = false
		lbl.double_sided = false
		lbl.position = ldef["pos"]
		lbl.basis = ldef["basis"]
		root.add_child(lbl)
		labels.append(lbl)

	var rest_y: float = float(poly["rest_y"]) * scale_factor
	var faces: Array = poly["faces"]
	var target_face: Dictionary = faces[clampi(face_value - 1, 0, faces.size() - 1)]
	var sim := _simulate_die_trajectory(target_slot, rest_y, target_face, index)

	_apply_die_frame_direct(root, sim["positions"][0], sim["quats"][0])
	return {
		"root": root,
		"body": body_inst,
		"edges": edge_inst,
		"labels": labels,
		"positions": sim["positions"],
		"quats": sim["quats"],
		"duration": sim["duration"],
		"is_kept": is_kept,
		"is_crit": is_crit,
		"is_fumble": is_fumble,
		"base_scale": scale_factor,
		"settled": false,
		"dim_progress": 0.0,
	}


func _simulate_die_trajectory(target_slot: Vector3, rest_y: float, target_face: Dictionary, index: int) -> Dictionary:
	var duration := _rng.randf_range(0.78, 0.98) + float(index) * 0.04
	var steps := maxi(24, int(ceil(duration / SIM_DT)))

	# Start from the right/bottom-right edge of the tray with an energetic arc.
	var side_sign := -1.0 if (index % 2 == 0) else 1.0
	var start_pos := Vector3(
		clampf(target_slot.x + side_sign * _rng.randf_range(1.6, 2.3), -TRAY_HALF_X, TRAY_HALF_X),
		_rng.randf_range(2.3, 3.1),
		clampf(target_slot.z + _rng.randf_range(0.9, 1.4), -TRAY_HALF_Z, TRAY_HALF_Z)
	)
	var pos := start_pos
	var vel := Vector3(
		(target_slot.x - start_pos.x) * 1.45 + _rng.randf_range(-0.9, 0.9),
		_rng.randf_range(1.2, 2.6),
		(target_slot.z - start_pos.z) * 1.45 + _rng.randf_range(-0.7, 0.7)
	)
	var q := Quaternion.from_euler(Vector3(
		_rng.randf_range(0.0, TAU),
		_rng.randf_range(0.0, TAU),
		_rng.randf_range(0.0, TAU)
	))
	var ang_vel := Vector3(
		_rng.randf_range(-13.0, 13.0),
		_rng.randf_range(-11.0, 11.0),
		_rng.randf_range(-13.0, 13.0)
	)
	if ang_vel.length() < 8.0:
		ang_vel = ang_vel.normalized() * 9.5

	var positions: Array[Vector3] = []
	var quats: Array[Quaternion] = []
	positions.resize(steps + 1)
	quats.resize(steps + 1)
	positions[0] = pos
	quats[0] = q

	for s in range(1, steps + 1):
		var frac := float(s) / float(steps)
		vel.y += GRAVITY * SIM_DT
		pos += vel * SIM_DT

		# Tray wall bounces.
		if pos.x > TRAY_HALF_X:
			pos.x = TRAY_HALF_X
			vel.x = -absf(vel.x) * 0.55
			ang_vel.z += vel.x * 1.2
		elif pos.x < -TRAY_HALF_X:
			pos.x = -TRAY_HALF_X
			vel.x = absf(vel.x) * 0.55
			ang_vel.z += vel.x * 1.2
		if pos.z > TRAY_HALF_Z:
			pos.z = TRAY_HALF_Z
			vel.z = -absf(vel.z) * 0.55
			ang_vel.x -= vel.z * 1.2
		elif pos.z < -TRAY_HALF_Z:
			pos.z = -TRAY_HALF_Z
			vel.z = absf(vel.z) * 0.55
			ang_vel.x -= vel.z * 1.2

		# Floor bounce & friction.
		if pos.y <= rest_y:
			pos.y = rest_y
			if vel.y < -0.65 and frac < 0.82:
				vel.y = -vel.y * 0.44
				vel.x *= 0.72
				vel.z *= 0.72
				ang_vel *= 0.74
			else:
				vel.y = 0.0
				vel.x *= pow(0.06, SIM_DT)
				vel.z *= pow(0.06, SIM_DT)
				ang_vel *= pow(0.03, SIM_DT)

		# Smoothly steer final resting XZ into its non-overlapping slot during the last 35%.
		if frac > 0.65:
			var pull := ((frac - 0.65) / 0.35) * 0.14
			pos.x = lerpf(pos.x, target_slot.x, pull)
			pos.z = lerpf(pos.z, target_slot.z, pull)
		if frac > 0.88:
			var damp := 1.0 - ((frac - 0.88) / 0.12)
			ang_vel *= clampf(damp, 0.0, 1.0)
			pos.y = lerpf(pos.y, rest_y, 0.35)

		var ang_speed := ang_vel.length()
		if ang_speed > 0.0001:
			var dq := Quaternion(ang_vel / ang_speed, ang_speed * SIM_DT)
			q = (dq * q).normalized()

		positions[s] = pos
		quats[s] = q

	# Guarantee exact floor contact and slot on the final keyframe.
	positions[steps] = Vector3(target_slot.x, rest_y, target_slot.z)

	# Compute exact target landing rotation so target_face normal points +Y
	# and target_face up points roughly toward -Z (camera-upright) with natural yaw.
	var target_normal: Vector3 = target_face["normal"]
	var target_up: Vector3 = target_face["up"]
	var local_right := target_up.cross(target_normal).normalized()
	var local_up := target_normal.cross(local_right).normalized()
	var b_local := Basis(local_right, local_up, target_normal)

	var yaw := _rng.randf_range(-0.34, 0.34)
	var world_up := Vector3.UP
	var world_face_up := Vector3(sin(yaw), 0.0, -cos(yaw)).normalized()
	var world_right := world_face_up.cross(world_up).normalized()
	var b_world := Basis(world_right, world_face_up, world_up)

	var q_target_end := (b_world * b_local.inverse()).get_rotation_quaternion().normalized()
	var q_sim_end := quats[steps]
	# Pre-multiply in local space: preserves world-space tumble physics identically
	# while landing on the exact rolled face at the final keyframe.
	var q_local_fix := (q_sim_end.inverse() * q_target_end).normalized()
	for s in range(steps + 1):
		quats[s] = (quats[s] * q_local_fix).normalized()

	return {"positions": positions, "quats": quats, "duration": duration}


func _apply_die_frame(die: Dictionary, t: float) -> void:
	var positions: Array[Vector3] = die["positions"]
	var quats: Array[Quaternion] = die["quats"]
	var duration: float = die["duration"]
	var max_idx := positions.size() - 1
	if max_idx <= 0:
		return
	var f_idx := clampf((t / maxf(0.001, duration)) * float(max_idx), 0.0, float(max_idx))
	var i0 := int(floor(f_idx))
	var i1 := mini(i0 + 1, max_idx)
	var alpha := f_idx - float(i0)
	var pos := positions[i0].lerp(positions[i1], alpha)
	var q := quats[i0].slerp(quats[i1], alpha)
	_apply_die_frame_direct(die["root"], pos, q)


func _apply_die_frame_direct(root: Node3D, pos: Vector3, q: Quaternion) -> void:
	root.position = pos
	root.quaternion = q


func _on_die_settled(die: Dictionary) -> void:
	var body: MeshInstance3D = die["body"]
	if bool(die["is_crit"]):
		body.material_override = _crit_mat
	elif bool(die["is_fumble"]):
		body.material_override = _fumble_mat
	elif not bool(die["is_kept"]):
		body.material_override = _dropped_mat
		var edges: MeshInstance3D = die["edges"]
		edges.visible = false
		for lbl in die["labels"]:
			(lbl as Label3D).modulate = Color(0.42, 0.40, 0.38, 0.45)


func _update_settled_effects(delta: float) -> void:
	# Subtle pulse for Nat 20 / Nat 1 dice while holding.
	for die in _active_dice:
		if bool(die["is_crit"]) or bool(die["is_fumble"]):
			var pulse := 0.30 + 0.18 * sin(_settle_elapsed * 7.5)
			var mat := (die["body"] as MeshInstance3D).material_override as StandardMaterial3D
			if mat != null:
				mat.emission_energy_multiplier = pulse
		elif not bool(die["is_kept"]):
			var root: Node3D = die["root"]
			die["dim_progress"] = minf(1.0, float(die["dim_progress"]) + delta * 4.0)
			var target_scale := float(die["base_scale"]) * lerpf(1.0, 0.88, float(die["dim_progress"]))
			root.scale = Vector3.ONE * target_scale


func _clear_active_dice() -> void:
	for die in _active_dice:
		var root: Node3D = die.get("root")
		if is_instance_valid(root):
			root.queue_free()
	_active_dice.clear()


# ---------------------------------------------------------------------------
# Procedural Polyhedra Construction (d4, d6, d8, d10, d12, d20)
# ---------------------------------------------------------------------------

static func _get_polyhedron(sides: int) -> Dictionary:
	if _poly_cache.has(sides):
		return _poly_cache[sides]
	var data: Dictionary
	match sides:
		4:
			data = _build_d4()
		6:
			data = _build_d6()
		8:
			data = _build_d8()
		10:
			data = _build_d10()
		12:
			data = _build_d12()
		_:
			data = _build_d20()
	_poly_cache[sides] = data
	return data


static func _make_label_basis(normal: Vector3, ref_up: Vector3) -> Basis:
	var z := normal.normalized()
	var u := ref_up - z * ref_up.dot(z)
	if u.length_squared() < 0.0001:
		var fallback := Vector3.UP if absf(z.y) < 0.9 else Vector3.RIGHT
		u = fallback - z * fallback.dot(z)
	u = u.normalized()
	var x := u.cross(z).normalized()
	var y := z.cross(x).normalized()
	return Basis(x, y, z)


static func _build_meshes_from_polygons(polygons: Array) -> Dictionary:
	var body_verts := PackedVector3Array()
	var body_norms := PackedVector3Array()
	var edge_verts := PackedVector3Array()
	var edge_seen: Dictionary = {}

	for poly_data in polygons:
		var raw_pts: Array = poly_data["points"]
		var center := Vector3.ZERO
		for p in raw_pts:
			center += p
		center /= float(raw_pts.size())

		var n: Vector3 = (poly_data["normal"] as Vector3).normalized()
		if n.dot(center) < 0.0:
			n = -n

		# Sort polygon vertices clockwise when viewed from +n (Godot front-face CW).
		var ref := Vector3.UP if absf(n.y) < 0.9 else Vector3.RIGHT
		var t1 := ref.cross(n).normalized()
		var t2 := n.cross(t1).normalized()
		var keyed: Array = []
		for p in raw_pts:
			var d: Vector3 = p - center
			keyed.append({"p": p, "a": atan2(d.dot(t2), d.dot(t1))})
		keyed.sort_custom(func(a, b): return float(a["a"]) > float(b["a"]))

		var pts: Array[Vector3] = []
		for item in keyed:
			pts.append(item["p"])

		# Fan triangulate with CW front-face guarantee.
		var p0 := pts[0]
		for i in range(1, pts.size() - 1):
			var p1 := pts[i]
			var p2 := pts[i + 1]
			if ((p1 - p0).cross(p2 - p0)).dot(n) > 0.0:
				var tmp := p1
				p1 = p2
				p2 = tmp
			body_verts.append(p0)
			body_verts.append(p1)
			body_verts.append(p2)
			body_norms.append(n)
			body_norms.append(n)
			body_norms.append(n)

		# Collect unique perimeter edges slightly offset outward for brass inlay.
		for i in pts.size():
			var a := pts[i]
			var b := pts[(i + 1) % pts.size()]
			var ka := "%d,%d,%d" % [roundi(a.x * 1000.0), roundi(a.y * 1000.0), roundi(a.z * 1000.0)]
			var kb := "%d,%d,%d" % [roundi(b.x * 1000.0), roundi(b.y * 1000.0), roundi(b.z * 1000.0)]
			var ek := (ka + "|" + kb) if ka < kb else (kb + "|" + ka)
			if not edge_seen.has(ek):
				edge_seen[ek] = true
				edge_verts.append(a * 1.006)
				edge_verts.append(b * 1.006)

	var body_mesh := ArrayMesh.new()
	var body_arrays := []
	body_arrays.resize(Mesh.ARRAY_MAX)
	body_arrays[Mesh.ARRAY_VERTEX] = body_verts
	body_arrays[Mesh.ARRAY_NORMAL] = body_norms
	body_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, body_arrays)

	var edge_mesh := ArrayMesh.new()
	var edge_arrays := []
	edge_arrays.resize(Mesh.ARRAY_MAX)
	edge_arrays[Mesh.ARRAY_VERTEX] = edge_verts
	edge_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_LINES, edge_arrays)

	return {"body_mesh": body_mesh, "edge_mesh": edge_mesh}


static func _format_face_number(n: int, sides: int) -> String:
	if (sides >= 10) and (n == 6 or n == 9):
		return "%d." % n
	return str(n)


static func _build_d4() -> Dictionary:
	var r := 0.72
	var verts: Array[Vector3] = [
		Vector3(1, 1, 1).normalized() * r,
		Vector3(1, -1, -1).normalized() * r,
		Vector3(-1, 1, -1).normalized() * r,
		Vector3(-1, -1, 1).normalized() * r,
	]
	var face_indices := [
		[1, 2, 3],
		[0, 2, 3],
		[0, 1, 3],
		[0, 1, 2],
	]
	var polygons: Array = []
	var labels: Array = []
	for fi in face_indices:
		var p0 := verts[fi[0]]
		var p1 := verts[fi[1]]
		var p2 := verts[fi[2]]
		var center := (p0 + p1 + p2) / 3.0
		var n := center.normalized()
		polygons.append({"points": [p0, p1, p2], "normal": n})
		# Top-reading d4: print each vertex's number near that vertex on all 3 adjacent faces.
		for vi in fi:
			var v := verts[vi]
			var lpos := center.lerp(v, 0.44) + n * LABEL_OFFSET
			var lup := (v - center).normalized()
			labels.append({
				"text": str(vi + 1),
				"pos": lpos,
				"basis": _make_label_basis(n, lup),
			})

	# For a d4, landing on value k puts vertex k-1 straight +Y (opposite face flat on floor).
	var faces: Array = []
	for vi in range(4):
		var v_up := verts[vi].normalized()
		var ref := Vector3.UP if absf(v_up.y) < 0.9 else Vector3.RIGHT
		var up_dir := (ref - v_up * ref.dot(v_up)).normalized()
		faces.append({"normal": v_up, "up": up_dir})

	var meshes := _build_meshes_from_polygons(polygons)
	return {
		"body_mesh": meshes["body_mesh"],
		"edge_mesh": meshes["edge_mesh"],
		"faces": faces,
		"labels": labels,
		"rest_y": r / 3.0,
		"label_pixel_size": 0.0038,
	}


static func _build_d6() -> Dictionary:
	var h := 0.46
	var defs := [
		{"val": 1, "n": Vector3(0, 1, 0), "u": Vector3(0, 0, -1)},
		{"val": 2, "n": Vector3(1, 0, 0), "u": Vector3(0, 1, 0)},
		{"val": 3, "n": Vector3(0, 0, 1), "u": Vector3(0, 1, 0)},
		{"val": 4, "n": Vector3(0, 0, -1), "u": Vector3(0, 1, 0)},
		{"val": 5, "n": Vector3(-1, 0, 0), "u": Vector3(0, 1, 0)},
		{"val": 6, "n": Vector3(0, -1, 0), "u": Vector3(0, 0, 1)},
	]
	var polygons: Array = []
	var faces: Array = []
	var labels: Array = []
	for d in defs:
		var n: Vector3 = d["n"]
		var u: Vector3 = d["u"]
		var r := u.cross(n).normalized()
		var c := n * h
		var pts := [c - r * h - u * h, c + r * h - u * h, c + r * h + u * h, c - r * h + u * h]
		polygons.append({"points": pts, "normal": n})
		faces.append({"normal": n, "up": u})
		labels.append({
			"text": str(d["val"]),
			"pos": c + n * LABEL_OFFSET,
			"basis": _make_label_basis(n, u),
		})
	var meshes := _build_meshes_from_polygons(polygons)
	return {
		"body_mesh": meshes["body_mesh"],
		"edge_mesh": meshes["edge_mesh"],
		"faces": faces,
		"labels": labels,
		"rest_y": h,
		"label_pixel_size": 0.0072,
	}


static func _build_d8() -> Dictionary:
	var r := 0.68
	var top := Vector3(0, r, 0)
	var bot := Vector3(0, -r, 0)
	var px := Vector3(r, 0, 0)
	var nx := Vector3(-r, 0, 0)
	var pz := Vector3(0, 0, r)
	var nz := Vector3(0, 0, -r)

	# Ordered so opposite faces sum to 9 (1 opposite 8, 2 opposite 7, 3 opposite 6, 4 opposite 5).
	var tris := [
		[top, px, pz], # 1
		[top, pz, nx], # 2
		[top, nx, nz], # 3
		[top, nz, px], # 4
		[bot, pz, nx], # 5
		[bot, px, pz], # 6
		[bot, nz, px], # 7
		[bot, nx, nz], # 8
	]
	var polygons: Array = []
	var faces: Array = []
	var labels: Array = []
	for i in tris.size():
		var pts: Array = tris[i]
		var center: Vector3 = (pts[0] + pts[1] + pts[2]) / 3.0
		var n := center.normalized()
		var u: Vector3 = (pts[0] - center).normalized()
		u = (u - n * u.dot(n)).normalized()
		polygons.append({"points": pts, "normal": n})
		faces.append({"normal": n, "up": u})
		labels.append({
			"text": str(i + 1),
			"pos": center + n * LABEL_OFFSET,
			"basis": _make_label_basis(n, u),
		})
	var meshes := _build_meshes_from_polygons(polygons)
	return {
		"body_mesh": meshes["body_mesh"],
		"edge_mesh": meshes["edge_mesh"],
		"faces": faces,
		"labels": labels,
		"rest_y": r / sqrt(3.0),
		"label_pixel_size": 0.0056,
	}


static func _build_d10() -> Dictionary:
	# Exact planar pentagonal trapezohedron.
	var h := 0.64
	var r := 0.62
	var c36 := cos(PI / 5.0)
	var z_off := h * (1.0 - c36) / (1.0 + c36)
	var top := Vector3(0.0, h, 0.0)
	var bot := Vector3(0.0, -h, 0.0)
	var upper: Array[Vector3] = []
	var lower: Array[Vector3] = []
	for i in 5:
		var a := float(i) * TAU / 5.0
		upper.append(Vector3(r * cos(a), z_off, r * sin(a)))
		var b := a + PI / 5.0
		lower.append(Vector3(r * cos(b), -z_off, r * sin(b)))

	var kites: Array = []
	# Upper 5 kites (values 1, 3, 5, 7, 9) and lower 5 kites (values 2, 4, 6, 8, 10).
	for i in 5:
		var i_next := (i + 1) % 5
		kites.append({"val": i * 2 + 1, "apex": top, "pts": [top, upper[i], lower[i], upper[i_next]]})
		kites.append({"val": i * 2 + 2, "apex": bot, "pts": [bot, lower[i], upper[i_next], lower[i_next]]})
	kites.sort_custom(func(a, b): return int(a["val"]) < int(b["val"]))

	var polygons: Array = []
	var faces: Array = []
	var labels: Array = []
	var rest_y := 0.5
	for k in kites:
		var pts: Array = k["pts"]
		var apex: Vector3 = k["apex"]
		var p0: Vector3 = pts[0]
		var p1: Vector3 = pts[1]
		var p2: Vector3 = pts[2]
		var p3: Vector3 = pts[3]
		var center: Vector3 = (p0 + p1 + p2 + p3) * 0.25
		var n: Vector3 = ((p1 - p0).cross(p3 - p0)).normalized()
		if n.dot(center) < 0.0:
			n = -n
		rest_y = absf(center.dot(n))
		var u := (apex - center)
		u = (u - n * u.dot(n)).normalized()
		polygons.append({"points": pts, "normal": n})
		faces.append({"normal": n, "up": u})
		labels.append({
			"text": _format_face_number(int(k["val"]), 10),
			"pos": center + n * LABEL_OFFSET,
			"basis": _make_label_basis(n, u),
		})
	var meshes := _build_meshes_from_polygons(polygons)
	return {
		"body_mesh": meshes["body_mesh"],
		"edge_mesh": meshes["edge_mesh"],
		"faces": faces,
		"labels": labels,
		"rest_y": rest_y,
		"label_pixel_size": 0.0052,
	}


static func _icosahedron_data(radius: float) -> Dictionary:
	var phi := (1.0 + sqrt(5.0)) * 0.5
	var raw_verts: Array[Vector3] = [
		Vector3(0, 1, phi), Vector3(0, -1, phi), Vector3(0, 1, -phi), Vector3(0, -1, -phi),
		Vector3(1, phi, 0), Vector3(-1, phi, 0), Vector3(1, -phi, 0), Vector3(-1, -phi, 0),
		Vector3(phi, 0, 1), Vector3(-phi, 0, 1), Vector3(phi, 0, -1), Vector3(-phi, 0, -1),
	]
	var verts: Array[Vector3] = []
	for v in raw_verts:
		verts.append(v.normalized() * radius)
	var edge_len := (2.0 / sqrt(1.0 + phi * phi)) * radius
	var eps := edge_len * 0.08
	var tris: Array = []
	for i in range(verts.size()):
		for j in range(i + 1, verts.size()):
			if absf(verts[i].distance_to(verts[j]) - edge_len) > eps:
				continue
			for k in range(j + 1, verts.size()):
				if absf(verts[i].distance_to(verts[k]) - edge_len) <= eps and absf(verts[j].distance_to(verts[k]) - edge_len) <= eps:
					tris.append([i, j, k])
	return {"verts": verts, "tris": tris}


static func _build_d12() -> Dictionary:
	# Dodecahedron as exact dual of the icosahedron.
	var r := 0.64
	var ico := _icosahedron_data(1.0)
	var ico_verts: Array[Vector3] = ico["verts"]
	var ico_tris: Array = ico["tris"]

	# 20 dodecahedron vertices = normalized centroids of the 20 icosahedron faces.
	var dodeca_verts: Array[Vector3] = []
	for tri in ico_tris:
		var c := (ico_verts[tri[0]] + ico_verts[tri[1]] + ico_verts[tri[2]]) / 3.0
		dodeca_verts.append(c.normalized() * r)

	# Pair opposite icosahedron vertices so opposite faces sum to 13.
	var ordered_normals: Array[int] = _order_opposite_indices(ico_verts)

	var polygons: Array = []
	var faces: Array = []
	var labels: Array = []
	var rest_y := 0.5
	for face_idx in ordered_normals.size():
		var vi := ordered_normals[face_idx]
		var n := ico_verts[vi].normalized()
		var pts: Array[Vector3] = []
		for ti in ico_tris.size():
			var tri: Array = ico_tris[ti]
			if vi in tri:
				pts.append(dodeca_verts[ti])
		var center := Vector3.ZERO
		for p in pts:
			center += p
		center /= float(pts.size())
		rest_y = absf(center.dot(n))
		var u := (pts[0] - center)
		u = (u - n * u.dot(n)).normalized()
		polygons.append({"points": pts, "normal": n})
		faces.append({"normal": n, "up": u})
		labels.append({
			"text": _format_face_number(face_idx + 1, 12),
			"pos": center + n * LABEL_OFFSET,
			"basis": _make_label_basis(n, u),
		})
	var meshes := _build_meshes_from_polygons(polygons)
	return {
		"body_mesh": meshes["body_mesh"],
		"edge_mesh": meshes["edge_mesh"],
		"faces": faces,
		"labels": labels,
		"rest_y": rest_y,
		"label_pixel_size": 0.0046,
	}


static func _build_d20() -> Dictionary:
	var r := 0.68
	var ico := _icosahedron_data(r)
	var verts: Array[Vector3] = ico["verts"]
	var tris: Array = ico["tris"]

	var tri_normals: Array[Vector3] = []
	for tri in tris:
		var c := (verts[tri[0]] + verts[tri[1]] + verts[tri[2]]) / 3.0
		tri_normals.append(c.normalized())
	var ordered := _order_opposite_indices(tri_normals)

	var polygons: Array = []
	var faces: Array = []
	var labels: Array = []
	var rest_y := 0.5
	for face_idx in ordered.size():
		var ti := ordered[face_idx]
		var tri: Array = tris[ti]
		var pts := [verts[tri[0]], verts[tri[1]], verts[tri[2]]]
		var center: Vector3 = (pts[0] + pts[1] + pts[2]) / 3.0
		var n := center.normalized()
		rest_y = absf(center.dot(n))
		var u: Vector3 = (pts[0] - center)
		u = (u - n * u.dot(n)).normalized()
		polygons.append({"points": pts, "normal": n})
		faces.append({"normal": n, "up": u})
		labels.append({
			"text": _format_face_number(face_idx + 1, 20),
			"pos": center + n * LABEL_OFFSET,
			"basis": _make_label_basis(n, u),
		})
	var meshes := _build_meshes_from_polygons(polygons)
	return {
		"body_mesh": meshes["body_mesh"],
		"edge_mesh": meshes["edge_mesh"],
		"faces": faces,
		"labels": labels,
		"rest_y": rest_y,
		"label_pixel_size": 0.0038,
	}


static func _order_opposite_indices(normals: Array[Vector3]) -> Array[int]:
	var count := normals.size()
	var used: Array[bool] = []
	used.resize(count)
	used.fill(false)
	var first_half: Array[int] = []
	var second_half: Array[int] = []
	for i in count:
		if used[i]:
			continue
		used[i] = true
		var opp := -1
		for j in range(i + 1, count):
			if not used[j] and normals[i].dot(normals[j]) < -0.95:
				opp = j
				break
		first_half.append(i)
		if opp >= 0:
			used[opp] = true
			second_half.append(opp)
	second_half.reverse()
	var result: Array[int] = []
	result.append_array(first_half)
	result.append_array(second_half)
	return result

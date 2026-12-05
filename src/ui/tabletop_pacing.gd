## Tabletop Pacing
## Shared timing, floating callouts, telegraphs, turn banners, and rest vignettes.
## Respects Settings.animation_pace ("tabletop" / "snappy" / "instant") and
## short-circuits cleanly in headless or GameManager.test_mode runs.
class_name TabletopPacing
extends RefCounted


static func is_instant() -> bool:
	if DisplayServer.get_name() == "headless":
		return true
	if GameManager != null and GameManager.test_mode:
		return true
	if Settings != null and Settings.animation_pace == "instant":
		return true
	return false


static func pace_scale() -> float:
	if is_instant():
		return 0.0
	if Settings != null and Settings.animation_pace == "snappy":
		return 0.5
	return 1.0


static func _is_skip_pressed() -> bool:
	return (
		Input.is_key_pressed(KEY_SPACE)
		or Input.is_key_pressed(KEY_ENTER)
		or Input.is_key_pressed(KEY_KP_ENTER)
		or Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)
	)


static func beat(tree: SceneTree, seconds: float, skippable: bool = true) -> void:
	if is_instant() or tree == null or seconds <= 0.0:
		return
	var duration := seconds * pace_scale()
	if duration <= 0.0:
		return
	var elapsed := 0.0
	var prev_msec := Time.get_ticks_msec()
	while elapsed < duration:
		if not is_instance_valid(tree):
			return
		await tree.process_frame
		if is_instant():
			return
		if skippable and _is_skip_pressed():
			return
		var now_msec := Time.get_ticks_msec()
		elapsed += float(now_msec - prev_msec) / 1000.0
		prev_msec = now_msec


static func hit_stop(tree: SceneTree, seconds: float = 0.05) -> void:
	if is_instant() or tree == null or seconds <= 0.0:
		return
	var duration := seconds * pace_scale()
	if duration <= 0.0:
		return
	var elapsed := 0.0
	var prev_msec := Time.get_ticks_msec()
	while elapsed < duration:
		if not is_instance_valid(tree):
			return
		await tree.process_frame
		if is_instant():
			return
		var now_msec := Time.get_ticks_msec()
		elapsed += float(now_msec - prev_msec) / 1000.0
		prev_msec = now_msec


static func spawn_floating_callout(
	parent: Node,
	world_pos: Vector2,
	text: String,
	color: Color = Color(1.0, 0.92, 0.72),
	scale_mult: float = 1.0
) -> void:
	if is_instant() or parent == null or not is_instance_valid(parent):
		return
	if text.strip_edges().is_empty():
		return
	var ps := pace_scale()
	if ps <= 0.0:
		return
	var holder := Node2D.new()
	holder.position = world_pos
	holder.z_index = 120
	holder.scale = Vector2(0.75, 0.75)
	holder.modulate.a = 0.0

	var lbl := Label.new()
	lbl.text = text
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.add_theme_font_size_override("font_size", int(round(18.0 * maxf(scale_mult, 0.5))))
	lbl.add_theme_color_override("font_color", color)
	lbl.add_theme_color_override("font_outline_color", Color(0.06, 0.05, 0.04, 0.95))
	lbl.add_theme_constant_override("outline_size", 5)
	lbl.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.65))
	lbl.add_theme_constant_override("shadow_offset_x", 1)
	lbl.add_theme_constant_override("shadow_offset_y", 2)
	var min_sz := lbl.get_minimum_size()
	lbl.position = -min_sz * 0.5
	holder.add_child(lbl)
	parent.add_child(holder)

	var total_dur := maxf(0.85 * ps, 0.08)
	var motion_tw := holder.create_tween()
	motion_tw.set_parallel(true)
	motion_tw.tween_property(holder, "position:y", world_pos.y - 36.0, total_dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	motion_tw.tween_property(holder, "modulate:a", 1.0, total_dur * 0.14).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

	var fade_tw := holder.create_tween()
	fade_tw.tween_interval(total_dur * 0.62)
	fade_tw.tween_property(holder, "modulate:a", 0.0, total_dur * 0.38).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	fade_tw.tween_callback(holder.queue_free)

	var pop_tw := holder.create_tween()
	pop_tw.tween_property(holder, "scale", Vector2(1.15, 1.15), total_dur * 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	pop_tw.tween_property(holder, "scale", Vector2.ONE, total_dur * 0.14).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


static func show_telegraph_callout(
	parent: Node,
	world_pos: Vector2,
	label: String,
	accent: Color = Color(0.95, 0.82, 0.45)
) -> void:
	if is_instant() or parent == null or not is_instance_valid(parent):
		return
	if label.strip_edges().is_empty():
		return
	var ps := pace_scale()
	if ps <= 0.0:
		return
	var target_y := world_pos.y - 34.0
	var holder := Node2D.new()
	holder.position = Vector2(world_pos.x, target_y + 6.0)
	holder.z_index = 125
	holder.modulate.a = 0.0

	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.09, 0.08, 0.07, 0.90)
	style.border_color = accent
	style.border_width_left = 4
	style.border_width_top = 1
	style.border_width_right = 1
	style.border_width_bottom = 1
	style.corner_radius_top_left = 6
	style.corner_radius_top_right = 6
	style.corner_radius_bottom_left = 6
	style.corner_radius_bottom_right = 6
	style.content_margin_left = 10.0
	style.content_margin_right = 10.0
	style.content_margin_top = 4.0
	style.content_margin_bottom = 4.0
	panel.add_theme_stylebox_override("panel", style)

	var lbl := Label.new()
	lbl.text = label
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.add_theme_font_size_override("font_size", 14)
	lbl.add_theme_color_override("font_color", Color(0.98, 0.95, 0.88))
	lbl.add_theme_color_override("font_outline_color", Color(0.05, 0.04, 0.03, 0.95))
	lbl.add_theme_constant_override("outline_size", 3)
	panel.add_child(lbl)

	var min_sz := panel.get_combined_minimum_size()
	panel.position = Vector2(-min_sz.x * 0.5, -min_sz.y)
	holder.add_child(panel)
	parent.add_child(holder)

	var fade_in := maxf(0.12 * ps, 0.03)
	var hold := maxf(0.55 * ps, 0.05)
	var fade_out := maxf(0.18 * ps, 0.04)
	var tw := holder.create_tween()
	tw.set_parallel(true)
	tw.tween_property(holder, "modulate:a", 1.0, fade_in).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(holder, "position:y", target_y, fade_in).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.chain().tween_interval(hold)
	tw.tween_property(holder, "modulate:a", 0.0, fade_out).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(holder.queue_free)


static func show_turn_banner(
	host: Node,
	title: String,
	subtitle: String = "",
	accent: Color = Color(0.92, 0.76, 0.38),
	duration: float = 0.55
) -> void:
	if is_instant() or host == null or not is_instance_valid(host):
		return
	if title.strip_edges().is_empty():
		return
	var ps := pace_scale()
	if ps <= 0.0:
		return

	var canvas := CanvasLayer.new()
	canvas.layer = 40

	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(root)

	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 0.0
	panel.anchor_bottom = 0.0
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.offset_top = 36.0
	panel.modulate.a = 0.0

	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.08, 0.07, 0.06, 0.88)
	style.border_color = accent
	style.border_width_top = 2
	style.border_width_bottom = 2
	style.border_width_left = 1
	style.border_width_right = 1
	style.corner_radius_top_left = 6
	style.corner_radius_top_right = 6
	style.corner_radius_bottom_left = 6
	style.corner_radius_bottom_right = 6
	style.content_margin_left = 26.0
	style.content_margin_right = 26.0
	style.content_margin_top = 8.0
	style.content_margin_bottom = 8.0
	panel.add_theme_stylebox_override("panel", style)

	var vbox := VBoxContainer.new()
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_theme_constant_override("separation", 2)

	var title_lbl := Label.new()
	title_lbl.text = title
	title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_lbl.add_theme_font_size_override("font_size", 20)
	title_lbl.add_theme_color_override("font_color", accent)
	title_lbl.add_theme_color_override("font_outline_color", Color(0.04, 0.03, 0.02, 0.95))
	title_lbl.add_theme_constant_override("outline_size", 4)
	vbox.add_child(title_lbl)

	if not subtitle.strip_edges().is_empty():
		var sub_lbl := Label.new()
		sub_lbl.text = subtitle
		sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		sub_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sub_lbl.add_theme_font_size_override("font_size", 13)
		sub_lbl.add_theme_color_override("font_color", Color(0.92, 0.90, 0.84))
		sub_lbl.add_theme_color_override("font_outline_color", Color(0.04, 0.03, 0.02, 0.90))
		sub_lbl.add_theme_constant_override("outline_size", 2)
		vbox.add_child(sub_lbl)

	panel.add_child(vbox)
	root.add_child(panel)
	host.add_child(canvas)

	var fade_in := maxf(0.14 * ps, 0.03)
	var hold := maxf(duration * ps, 0.05)
	var fade_out := maxf(0.20 * ps, 0.04)
	var tw := canvas.create_tween()
	tw.set_parallel(true)
	tw.tween_property(panel, "modulate:a", 1.0, fade_in).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(panel, "offset_top", 54.0, fade_in).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.chain().tween_interval(hold)
	tw.chain().set_parallel(true)
	tw.tween_property(panel, "modulate:a", 0.0, fade_out).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(panel, "offset_top", 46.0, fade_out).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(canvas.queue_free)


static func play_rest_vignette(
	host: Node,
	title: String = "Rest Complete",
	warm_color: Color = Color(0.95, 0.68, 0.30, 0.24)
) -> void:
	if is_instant() or host == null or not is_instance_valid(host):
		return
	var ps := pace_scale()
	if ps <= 0.0:
		return

	var canvas := CanvasLayer.new()
	canvas.layer = 40

	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.modulate.a = 0.0
	canvas.add_child(root)

	var vignette := Panel.new()
	vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = warm_color
	style.border_color = Color(warm_color.r, warm_color.g, warm_color.b, minf(warm_color.a * 2.2, 0.65))
	style.border_width_left = 36
	style.border_width_top = 36
	style.border_width_right = 36
	style.border_width_bottom = 36
	vignette.add_theme_stylebox_override("panel", style)
	root.add_child(vignette)

	if not title.strip_edges().is_empty():
		var center := CenterContainer.new()
		center.set_anchors_preset(Control.PRESET_FULL_RECT)
		center.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var lbl := Label.new()
		lbl.text = title
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lbl.add_theme_font_size_override("font_size", 28)
		lbl.add_theme_color_override("font_color", Color(1.0, 0.94, 0.80))
		lbl.add_theme_color_override("font_outline_color", Color(0.12, 0.07, 0.03, 0.92))
		lbl.add_theme_constant_override("outline_size", 6)
		center.add_child(lbl)
		root.add_child(center)

	host.add_child(canvas)

	var total := maxf(0.65 * ps, 0.08)
	var tw := canvas.create_tween()
	tw.tween_property(root, "modulate:a", 1.0, total * 0.28).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_interval(total * 0.34)
	tw.tween_property(root, "modulate:a", 0.0, total * 0.38).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.tween_callback(canvas.queue_free)

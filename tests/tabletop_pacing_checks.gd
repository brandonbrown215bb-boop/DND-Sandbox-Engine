class_name TabletopPacingChecks
extends RefCounted


static func run(_assert: Callable) -> void:
	# 1. Settings animation_pace defaults, valid values, and persistence round-trip.
	_assert.call(Settings.ANIMATION_PACES == ["tabletop", "snappy", "instant"], "Settings.ANIMATION_PACES defines tabletop/snappy/instant")
	_assert.call(Settings.animation_pace in Settings.ANIMATION_PACES, "Settings.animation_pace is a valid pace")

	var orig_pace := Settings.animation_pace
	var had_settings_file := FileAccess.file_exists(Settings.SETTINGS_PATH)
	var orig_file_text := ""
	if had_settings_file:
		var rf := FileAccess.open(Settings.SETTINGS_PATH, FileAccess.READ)
		if rf != null:
			orig_file_text = rf.get_as_text()
			rf.close()

	Settings.animation_pace = "snappy"
	Settings.save_settings()
	Settings.animation_pace = "tabletop"
	Settings.load_settings()
	_assert.call(Settings.animation_pace == "snappy", "Settings persists and reloads animation_pace")

	# Restore original settings state cleanly.
	Settings.animation_pace = orig_pace
	if had_settings_file:
		var wf := FileAccess.open(Settings.SETTINGS_PATH, FileAccess.WRITE)
		if wf != null:
			wf.store_string(orig_file_text)
			wf.close()
		Settings.load_settings()
	else:
		if FileAccess.file_exists(Settings.SETTINGS_PATH):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(Settings.SETTINGS_PATH))

	# 2. TabletopPacing instant detection & pace scale in headless/test_mode.
	_assert.call(TabletopPacing.is_instant(), "TabletopPacing.is_instant() is true in headless/test_mode")
	_assert.call(is_zero_approx(TabletopPacing.pace_scale()), "TabletopPacing.pace_scale() is 0.0 when instant")

	# 3. TabletopPacing helpers cleanly no-op without leaking nodes or errors.
	TabletopPacing.beat(null, 0.5, true)
	TabletopPacing.hit_stop(null, 0.05)

	var host := Node2D.new()
	TabletopPacing.spawn_floating_callout(host, Vector2(24, -12), "14", Color(1.0, 0.85, 0.4), 1.2)
	TabletopPacing.show_telegraph_callout(host, Vector2(24, -12), "Chief Skullcrush — Morningstar")
	TabletopPacing.show_turn_banner(host, "Your Turn", "Round 1")
	TabletopPacing.play_rest_vignette(host, "Short Rest Complete")
	_assert.call(host.get_child_count() == 0, "TabletopPacing visual helpers spawn zero nodes in headless/instant mode")

	# Null-safety checks.
	TabletopPacing.spawn_floating_callout(null, Vector2.ZERO, "Miss")
	TabletopPacing.show_telegraph_callout(null, Vector2.ZERO, "Goblin")
	TabletopPacing.show_turn_banner(null, "Enemy Turn")
	TabletopPacing.play_rest_vignette(null, "Long Rest")
	host.free()

	# 4. CameraController.pan_to and shake in instant mode.
	var cam := CameraController.new()
	cam.position = Vector2(10, 20)
	cam.target_position = Vector2(10, 20)
	cam.pan_to(Vector2(240, -80), 0.3)
	_assert.call(cam.position == Vector2(240, -80) and cam.target_position == Vector2(240, -80), "CameraController.pan_to snaps immediately in instant mode")
	cam.shake(6.0, 0.25)
	_assert.call(cam.offset == Vector2.ZERO, "CameraController.shake is a clean no-op in instant mode")
	cam.free()

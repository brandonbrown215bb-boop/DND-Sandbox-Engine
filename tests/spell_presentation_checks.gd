## Data-driven VFX & procedural audio presentation checks (ADR-0018 visual twin).
class_name SpellPresentationChecks
extends RefCounted


static func run(_assert: Callable) -> void:
	_check_explicit_presentation_id_invariance(_assert)
	_check_auto_derived_fallbacks(_assert)
	_check_shared_step_executor_presentation_events(_assert)
	_check_headless_play_cast_and_zero_leaks(_assert)


static func _check_explicit_presentation_id_invariance(check: Callable) -> void:
	var spell_a := {
		"id": "custom_obsidian_lance_alpha",
		"name": "Obsidian Lance",
		"school": "evocation",
		"damage_type": "force",
		"presentation": {
			"primitive": "bolt",
			"color": "#c69a4a",
			"accent_color": "#f0c96d",
			"audio_profile": "force_pulse",
			"shake": 7.5,
			"hitstop": 0.04,
		},
	}
	var spell_b := spell_a.duplicate(true)
	spell_b["id"] = "completely_renamed_beta_999"
	spell_b["name"] = "Renamed Beta"

	var plan_a := SpellPresentationRunner.resolve_plan(spell_a, [])
	var plan_b := SpellPresentationRunner.resolve_plan(spell_b, [])

	check.call(plan_a["palette_source"] == "presentation", "Explicit presentation color sets palette_source to presentation")
	check.call(plan_a["primary_color"].is_equal_approx(plan_b["primary_color"]), "Explicit primary_color is invariant to spell ID")
	check.call(plan_a["accent_color"].is_equal_approx(plan_b["accent_color"]), "Explicit accent_color is invariant to spell ID")
	check.call(plan_a["primitives"] == ["rune_circle", "bolt", "burst"], "Explicit bolt primitive resolves rune_circle + bolt + burst")
	check.call(plan_a["primitives"] == plan_b["primitives"], "Explicit primitives are invariant to spell ID")
	check.call(plan_a["audio_profile"] == "force_pulse" and plan_b["audio_profile"] == "force_pulse", "Explicit audio_profile honored regardless of ID")
	check.call(is_equal_approx(float(plan_a["shake"]), 7.5) and is_equal_approx(float(plan_b["shake"]), 7.5), "Explicit shake honored regardless of ID")
	check.call(is_equal_approx(float(plan_a["hitstop"]), 0.04) and is_equal_approx(float(plan_b["hitstop"]), 0.04), "Explicit hitstop honored regardless of ID")


static func _check_auto_derived_fallbacks(check: Callable) -> void:
	# 1. Single-target fire spell with NO presentation block
	var fire_a := {
		"id": "custom_ember_dart_01",
		"name": "Ember Dart",
		"school": "evocation",
		"damage_type": "fire",
		"target_type": "single",
	}
	var fire_b := fire_a.duplicate(true)
	fire_b["id"] = "renamed_ember_dart_99"
	var fire_plan_a := SpellPresentationRunner.resolve_plan(fire_a, [])
	var fire_plan_b := SpellPresentationRunner.resolve_plan(fire_b, [])

	check.call(fire_plan_a["palette_source"] == "damage_type:fire", "Fire spell without presentation derives fire palette")
	check.call(fire_plan_a["primitives"] == ["rune_circle", "bolt", "burst"], "Single-target spell derives rune_circle + bolt + burst")
	check.call(fire_plan_a["audio_profile"] == "fire_whoosh", "Fire spell derives fire_whoosh audio profile")
	check.call(fire_plan_a["primary_color"].is_equal_approx(fire_plan_b["primary_color"]) and fire_plan_a["primitives"] == fire_plan_b["primitives"], "Auto-derived fire plan is invariant to spell ID")

	# 2. Area cold spell with NO presentation block
	var cold_area := {
		"id": "custom_frost_nova_02",
		"name": "Frost Nova",
		"school": "evocation",
		"shape": "sphere",
		"steps": [
			{"id": "freeze", "type": "save", "target": "area", "shape": "sphere", "radius": 2, "save": "CON", "damage": "2d6", "damage_type": "cold"}
		],
	}
	var cold_plan := SpellPresentationRunner.resolve_plan(cold_area, [])
	check.call(cold_plan["palette_source"] == "damage_type:cold", "Stepped area spell derives damage_type palette from steps")
	check.call(cold_plan["primitives"] == ["rune_circle", "emanation", "burst"], "Area spell derives rune_circle + emanation + burst")
	check.call(cold_plan["audio_profile"] == "cold_shimmer", "Cold spell derives cold_shimmer audio profile")
	check.call(bool(cold_plan["is_area"]), "Area spell sets is_area flag")

	# 3. Healing spell with NO presentation block
	var heal_spell := {
		"id": "custom_vital_mending",
		"name": "Vital Mending",
		"school": "abjuration",
		"target_type": "single",
		"effects": [{"type": "heal", "amount": "1d8"}],
	}
	var heal_plan := SpellPresentationRunner.resolve_plan(heal_spell, [])
	check.call(heal_plan["palette_source"] == "heal", "Healing spell without damage_type derives heal emerald/gold palette")
	check.call(heal_plan["audio_profile"] == "heal_chime", "Healing spell derives heal_chime audio profile")
	check.call(bool(heal_plan["is_heal"]), "Healing spell sets is_heal flag")

	# 4. Utility school fallback with NO damage_type and NO presentation
	var ward_spell := {
		"id": "custom_aegis_ward",
		"name": "Aegis Ward",
		"school": "abjuration",
		"target_type": "self",
	}
	var ward_plan := SpellPresentationRunner.resolve_plan(ward_spell, [])
	check.call(ward_plan["palette_source"] == "school:abjuration", "Utility spell falls back to school palette")
	check.call(ward_plan["primitives"] == ["rune_circle", "emanation"], "Self-only spell derives rune_circle + emanation")
	check.call(ward_plan["audio_profile"] == "arcane_ward", "Abjuration spell derives arcane_ward audio profile")

	# 5. Outcome sensitivity: all-miss vs hit
	var hit_plan := SpellPresentationRunner.resolve_plan(fire_a, [{"step_kind": "attack", "outcome": "hit", "damage_type": "fire", "amount": 8}])
	var miss_plan := SpellPresentationRunner.resolve_plan(fire_a, [{"step_kind": "attack", "outcome": "miss", "damage_type": "fire", "amount": 0}])
	check.call(is_equal_approx(float(hit_plan["impact_intensity"]), 1.0) and not bool(hit_plan["all_missed_or_saved"]), "Hit event resolves full impact_intensity")
	check.call(float(miss_plan["impact_intensity"]) < 0.6 and bool(miss_plan["all_missed_or_saved"]), "Miss event softens impact_intensity for fizzle feedback")


static func _make_test_caster() -> Character:
	var scores := AbilityScores.new()
	scores.from_dict({"STR": 10, "DEX": 12, "CON": 12, "INT": 18, "WIS": 12, "CHA": 10})
	var caster := Character.new()
	caster.initialize("VFX Tester", "human", "wizard", scores, "equipment", ClassProgression.default_creation_choices("wizard", "human"))
	return caster


static func _make_test_monster(id: String, ac: int, dex_score: int, coord: Vector2i) -> Dictionary:
	return {
		"id": id,
		"monster_id": id,
		"name": id,
		"current_hp": 40,
		"max_hp": 40,
		"armor_class": ac,
		"ability_scores": {"STR": 10, "DEX": dex_score, "CON": 10, "INT": 10, "WIS": 10, "CHA": 10},
		"hex_position": coord,
		"is_alive": true,
	}


static func _check_shared_step_executor_presentation_events(check: Callable) -> void:
	seed(20261204)
	var caster := _make_test_caster()
	var attack_spell := {
		"id": "custom_vfx_ray",
		"name": "VFX Ray",
		"school": "evocation",
		"level": 0,
		"steps": [
			{"id": "bolt", "type": "attack", "attack_type": "ranged_spell", "damage": "1d8", "damage_type": "radiant"}
		],
	}

	# Guaranteed hit against AC 1 (with seeded non-1 roll)
	var hit_target := _make_test_monster("goblin_hit", 1, 10, Vector2i(2, 0))
	var hit_ctx := SpellResolutionContext.new()
	hit_ctx.caster = caster
	hit_ctx.target = hit_target
	hit_ctx.spell = attack_spell
	hit_ctx.spell_definition_id = str(attack_spell["id"])
	hit_ctx.slot_level = 0
	hit_ctx.decisions = {"monsters": [hit_target], "players": []}
	var hit_res := SharedStepExecutor.execute_spell(hit_ctx)
	var hit_events: Array = hit_res.get("presentation_events", [])
	check.call(hit_res.has("presentation_events") and hit_events.size() == 1, "SharedStepExecutor emits presentation_events for attack hit")
	if hit_events.size() == 1:
		var ev: Dictionary = hit_events[0]
		check.call(str(ev.get("step_kind", "")) == "attack", "Attack presentation_event records step_kind='attack'")
		check.call(str(ev.get("outcome", "")) == "hit", "Hit attack presentation_event records outcome='hit'")
		check.call(str(ev.get("damage_type", "")) == "radiant", "Attack presentation_event records damage_type='radiant'")
		check.call(str(ev.get("target_id", "")) == "goblin_hit", "Attack presentation_event records target_id")
		check.call(ev.get("target_coord") == Vector2i(2, 0), "Attack presentation_event records target_coord")
		check.call(int(ev.get("amount", 0)) > 0, "Hit attack presentation_event records positive damage amount")

	# Guaranteed miss against AC 99 (with seeded non-20 roll)
	seed(20261205)
	var miss_target := _make_test_monster("goblin_miss", 99, 10, Vector2i(3, -1))
	var miss_ctx := SpellResolutionContext.new()
	miss_ctx.caster = caster
	miss_ctx.target = miss_target
	miss_ctx.spell = attack_spell
	miss_ctx.spell_definition_id = str(attack_spell["id"])
	miss_ctx.slot_level = 0
	miss_ctx.decisions = {"monsters": [miss_target], "players": []}
	var miss_res := SharedStepExecutor.execute_spell(miss_ctx)
	var miss_events: Array = miss_res.get("presentation_events", [])
	check.call(miss_events.size() == 1 and str(miss_events[0].get("outcome", "")) == "miss", "Missed attack emits presentation_event with outcome='miss'")

	# Save spell: failed_save vs successful_save
	var save_spell := {
		"id": "custom_vfx_burst",
		"name": "VFX Burst",
		"school": "evocation",
		"level": 1,
		"steps": [
			{"id": "blast", "type": "save", "save": "DEX", "half_on_save": true, "damage": "2d6", "damage_type": "lightning"}
		],
	}

	seed(20261206)
	var fail_target := _make_test_monster("goblin_fail_save", 12, 1, Vector2i(1, 2))
	var fail_ctx := SpellResolutionContext.new()
	fail_ctx.caster = caster
	fail_ctx.target = fail_target
	fail_ctx.spell = save_spell
	fail_ctx.spell_definition_id = str(save_spell["id"])
	fail_ctx.slot_level = 1
	fail_ctx.decisions = {"monsters": [fail_target], "players": []}
	var fail_res := SharedStepExecutor.execute_spell(fail_ctx)
	var fail_events: Array = fail_res.get("presentation_events", [])
	check.call(fail_events.size() == 1 and str(fail_events[0].get("step_kind", "")) == "save" and str(fail_events[0].get("outcome", "")) == "failed_save" and str(fail_events[0].get("damage_type", "")) == "lightning", "Failed save emits presentation_event with outcome='failed_save' and damage_type='lightning'")

	seed(20261207)
	var pass_target := _make_test_monster("goblin_pass_save", 12, 50, Vector2i(-1, 2))
	var pass_ctx := SpellResolutionContext.new()
	pass_ctx.caster = caster
	pass_ctx.target = pass_target
	pass_ctx.spell = save_spell
	pass_ctx.spell_definition_id = str(save_spell["id"])
	pass_ctx.slot_level = 1
	pass_ctx.decisions = {"monsters": [pass_target], "players": []}
	var pass_res := SharedStepExecutor.execute_spell(pass_ctx)
	var pass_events: Array = pass_res.get("presentation_events", [])
	check.call(pass_events.size() == 1 and str(pass_events[0].get("outcome", "")) == "successful_save" and pass_events[0].get("target_coord") == Vector2i(-1, 2), "Successful save emits presentation_event with outcome='successful_save' and target_coord")


static func _check_headless_play_cast_and_zero_leaks(check: Callable) -> void:
	var orphans_before := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var runner := SpellPresentationRunner.new()
	var spell := {
		"id": "custom_headless_probe",
		"name": "Headless Probe",
		"school": "evocation",
		"damage_type": "fire",
		"target_type": "single",
	}
	var events := [{
		"step_kind": "attack",
		"outcome": "hit",
		"damage_type": "fire",
		"target_id": "dummy",
		"target_coord": Vector2i(2, -1),
		"amount": 9,
	}]
	var plan := runner.play_cast(Vector2i.ZERO, [Vector2i(2, -1)], spell, events)
	check.call(plan["palette_source"] == "damage_type:fire", "Headless play_cast returns resolved presentation plan")
	check.call(runner.recorded_cues.size() == 1, "Headless play_cast records cue deterministically")
	check.call(runner.get_child_count() == 0, "Headless play_cast skips GPU/audio child allocation")

	runner.clear_active_effects()
	runner.free()
	var orphans_after := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	check.call(orphans_after == orphans_before, "SpellPresentationRunner frees with zero orphan node leaks (%d -> %d)" % [orphans_before, orphans_after])

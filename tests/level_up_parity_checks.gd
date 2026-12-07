## Seats level through MulticlassRules.advance_level (the sheet's picker);
## companions through Character.level_up(). Both must do the same per-class
## bookkeeping, and Sorcerer/Warlock pieces must follow class level, not the
## first class picked. Regression for 2026-12-07: picker seats got 0 sorcery
## points, no Metamagic picks, 1 of 5 invocations, Lay on Hands stuck at 5.
class_name LevelUpParityChecks
extends RefCounted


static func _make(cls: String) -> Character:
	var c := Character.new()
	c.initialize("P", "human", cls, Step31Checks._scores(), "equipment", ClassProgression.default_creation_choices(cls, "human"))
	return c


static func _pick(c: Character, cls: String) -> bool:
	c.grant_pending_level_up(1)
	return bool(MulticlassRules.advance_level(c, cls, {"require_earned_opportunity": true}).get("success", false))


static func _save_errors(c: Character) -> Array:
	var dto := c.to_dict()
	return [
		Character.saved_class_levels_error(dto),
		ClassProgression.saved_choices_error(dto),
		MulticlassRules.saved_error(dto),
	].filter(func(e): return not str(e).is_empty())


static func run(_assert: Callable) -> void:
	# Single-class parity, levels 1 -> 5, pools and pending picks.
	for cls in ["barbarian", "fighter", "monk", "paladin", "ranger", "sorcerer", "warlock", "cleric"]:
		var old := _make(cls)
		var seat := _make(cls)
		while old.level < 5: old.level_up()
		var ok := true
		while seat.level < 5 and ok: ok = _pick(seat, cls)
		_assert.call(ok and seat.level == 5, "LevelUpParity: %s seat reaches level 5 through the picker" % cls)
		for pool in old.feature_uses:
			if str(pool).begins_with("college_") or not seat.has_feature(str(pool)) and pool not in ["sorcery_points", "focus_points"] and not str(pool).begins_with("free_spell_cast:"):
				continue
			_assert.call(int(seat.feature_uses.get(pool, -1)) == int(old.feature_uses[pool]), "LevelUpParity: %s pool %s matches level_up (%s vs %s)" % [cls, pool, str(seat.feature_uses.get(pool, -1)), str(old.feature_uses[pool])])
		_assert.call(seat.sorcerer_metamagic_pending == old.sorcerer_metamagic_pending and seat.warlock_invocation_pending == old.warlock_invocation_pending, "LevelUpParity: %s Metamagic/invocation picks match level_up" % cls)
		_assert.call(seat.cleric_cantrip_replacement_available == old.cleric_cantrip_replacement_available and seat.sorcerer_metamagic_replacement_available == old.sorcerer_metamagic_replacement_available and seat.warlock_invocation_replacement_available == old.warlock_invocation_replacement_available, "LevelUpParity: %s swap windows match level_up" % cls)
		_assert.call(_save_errors(seat).is_empty(), "LevelUpParity: %s level-5 seat saves cleanly: %s" % [cls, str(_save_errors(seat))])
	_assert.call(_make("sorcerer").get_sorcery_points() == 0, "LevelUpParity: level-1 Sorcerer starts with no sorcery points")

	# Fighter 1 -> Sorcerer 2: secondary Sorcerer gets points and Metamagic by Sorcerer level.
	var fs := _make("fighter")
	_pick(fs, "sorcerer")
	_assert.call(fs.sorcerer_metamagic_pending == 0 and fs.get_sorcery_points() == 0, "LevelUpParity: Sorcerer 1 multiclass has no Metamagic or points yet")
	_pick(fs, "sorcerer")
	_assert.call(fs.get_class_level("sorcerer") == 2 and fs.sorcerer_metamagic_pending == 2 and fs.get_sorcery_points() == 2, "LevelUpParity: Fighter 1 / Sorcerer 2 gets 2 Metamagic picks and 2 sorcery points (%d, %d)" % [fs.sorcerer_metamagic_pending, fs.get_sorcery_points()])
	var picks: Array[String] = ["quickened_spell", "twinned_spell"]
	_assert.call(ClassProgression.choose_sorcerer_metamagic(fs, picks), "LevelUpParity: multiclass Sorcerer can choose Metamagic")
	_assert.call(_save_errors(fs).is_empty(), "LevelUpParity: Fighter 1 / Sorcerer 2 saves cleanly: %s" % str(_save_errors(fs)))
	var fs_back := Character.new()
	fs_back.from_dict(fs.to_dict())
	_assert.call(fs_back.sorcerer_metamagic_choices.size() == 2 and fs_back.sorcerer_metamagic_pending == 0, "LevelUpParity: multiclass Metamagic survives reload")

	# Sorcerer 2 primary + Fighter 1: Metamagic capacity follows Sorcerer level, not total level 3.
	var sf := _make("sorcerer")
	_pick(sf, "sorcerer")
	_pick(sf, "fighter")
	_assert.call(sf.sorcerer_metamagic_pending == 2, "LevelUpParity: Sorcerer 2 / Fighter 1 keeps 2 Metamagic picks")
	_assert.call(_save_errors(sf).is_empty(), "LevelUpParity: Sorcerer 2 / Fighter 1 saves cleanly: %s" % str(_save_errors(sf)))

	# Warlock 1 + Fighter 1: one invocation, not total-level-2's three; the save must not refuse it.
	var wf := _make("warlock")
	_pick(wf, "fighter")
	_assert.call(WarlockRules.warlock_level(wf) == 1 and wf.warlock_invocation_pending + wf.warlock_invocations.size() == WarlockRules.invocation_capacity(1), "LevelUpParity: Warlock 1 / Fighter 1 invocation count follows Warlock level")
	_assert.call(_save_errors(wf).is_empty(), "LevelUpParity: Warlock 1 / Fighter 1 saves cleanly: %s" % str(_save_errors(wf)))

	# Fighter 1 -> Warlock 2: secondary Warlock earns invocations by Warlock level.
	var fw := _make("fighter")
	_pick(fw, "warlock")
	_pick(fw, "warlock")
	_assert.call(WarlockRules.warlock_level(fw) == 2 and fw.warlock_invocation_pending + fw.warlock_invocations.size() == WarlockRules.invocation_capacity(2), "LevelUpParity: Fighter 1 / Warlock 2 has Warlock-2 invocation capacity (%d pending)" % fw.warlock_invocation_pending)
	_assert.call(not WarlockRules.available_invocation_selections(fw).is_empty(), "LevelUpParity: secondary Warlock sees invocation options")
	_assert.call(_save_errors(fw).is_empty(), "LevelUpParity: Fighter 1 / Warlock 2 saves cleanly: %s" % str(_save_errors(fw)))

	# Fighter 1 -> Monk 2: focus points follow Monk level.
	var fm := _make("fighter")
	_pick(fm, "monk")
	_pick(fm, "monk")
	_assert.call(fm.get_max_focus_points() == 2 and fm.get_focus_points() == 2, "LevelUpParity: Fighter 1 / Monk 2 has 2 focus points (%d/%d)" % [fm.get_focus_points(), fm.get_max_focus_points()])

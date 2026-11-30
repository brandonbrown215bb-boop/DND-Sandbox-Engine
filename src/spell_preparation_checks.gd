## CXM-58: class spellcasting data, not class IDs, decides when prepared spells change.
class_name SpellPreparationChecks
extends RefCounted

static func caster(class_id: String) -> Character:
	var scores := AbilityScores.new()
	scores.from_dict({"STR": 12, "DEX": 12, "CON": 14, "INT": 14, "WIS": 16, "CHA": 16})
	var c := Character.new()
	c.initialize("%s fixture" % class_id, "human", class_id, scores)
	c.character_id = "fixture:prep:%s:%d" % [class_id, c.get_instance_id()]
	while c.level < 3:
		c.level_up()
	return c

static func _train(c: Character) -> Array[String]:
	# Keep what is already chosen and only fill open capacity, like the level-up UI.
	var current: Array = c.feature_choices.get(c.get_spellcasting_feature_id(), [])
	var ids: Array[String] = []
	for cantrips in [true, false]:
		var kind := "cantrips" if cantrips else "prepared_spells"
		var options := c.get_spell_option_ids(cantrips)
		var picked: Array[String] = []
		for id in current:
			if str(id) in options and picked.size() < c.get_spellcasting_capacity(kind): picked.append(str(id))
		for id in options:
			if picked.size() >= mini(c.get_spellcasting_capacity(kind), options.size()): break
			if id not in picked: picked.append(id)
		ids.append_array(picked)
	c.spell_choices_pending = true
	ClassProgression.choose_spell_selection(c, ids)
	return ids

static func _swap(c: Character, base: Array[String], count: int) -> Array[String]:
	var out := base.duplicate()
	var spells: Array = c.get_spell_option_ids(false).filter(func(id): return id not in base)
	var first := mini(c.get_spellcasting_capacity("cantrips"), c.get_spell_option_ids(true).size())
	for i in count:
		out[first + i] = str(spells[i])
	return out

static func run(check: Callable) -> void:
	for class_id in ["bard", "cleric", "druid", "paladin", "ranger", "sorcerer", "warlock", "wizard"]:
		var effect: Array = DataLoader.get_character_class(class_id).get("features_by_level", {}).get("1", [])
		var declared := false
		for feature in effect:
			for e in feature.get("effects", []):
				if e.get("type", "") == "spellcasting" and e.has("replacement") and e.has("replacement_count"): declared = true
		check.call(declared, "CXM-58 %s's loaded spellcasting declares its replacement cadence" % class_id)
	var druid := caster("druid")
	var prepared := _train(druid)
	druid.spell_choices_pending = true
	check.call(druid.feature_choices.get(druid.get_spellcasting_feature_id(), []) == prepared and not ClassProgression.choose_spell_selection(druid, _swap(druid, prepared, 3)), "CXM-58 outside a Long Rest window a Druid can't re-prepare several spells")
	druid.long_rest()
	var reprepared := _swap(druid, prepared, 3)
	check.call(druid.spell_choices_pending and ClassProgression.choose_spell_selection(druid, reprepared) and not druid.spell_preparation_rest_open, "CXM-58 a Long Rest lets a Druid change several prepared spells once")
	var paladin := caster("paladin")
	prepared = _train(paladin)
	paladin.long_rest()
	check.call(paladin.spell_choices_pending and not ClassProgression.choose_spell_selection(paladin, _swap(paladin, prepared, 2)), "CXM-58 a Paladin's Long Rest window refuses two replacements")
	check.call(ClassProgression.choose_spell_selection(paladin, _swap(paladin, prepared, 1)), "CXM-58 a Paladin's Long Rest window replaces one prepared spell")
	var bard := caster("bard")
	_train(bard)
	bard.long_rest()
	check.call(not bard.spell_preparation_rest_open and not bard.spell_choices_pending, "CXM-58 a Bard's Long Rest opens no preparation window; Bards swap on level-up")
	var legacy := caster("cleric").to_dict()
	legacy.erase("spell_preparation_rest_open")
	legacy["cleric_preparation_free_change"] = true
	var restored := Character.new()
	restored.from_dict(legacy)
	check.call(restored.spell_preparation_rest_open, "CXM-58 a legacy Cleric save's open Long Rest window still loads")

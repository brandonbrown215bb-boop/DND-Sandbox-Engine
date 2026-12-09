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
	_multiclass_separate_repertoires(check)


static func _pick_for_source(source: Dictionary, preferred_cantrips: Array[String] = [], preferred_spells: Array[String] = []) -> Array[String]:
	var ids: Array[String] = []
	for cantrips in [true, false]:
		var kind := "cantrips" if cantrips else "prepared_spells"
		var opts := SpellRepertoireRules.options(source, cantrips)
		var cap := mini(SpellRepertoireRules.capacity(source, kind), opts.size())
		var picked: Array[String] = []
		var prefs := preferred_cantrips if cantrips else preferred_spells
		for p in prefs:
			if p in opts and p not in picked and picked.size() < cap:
				picked.append(p)
		for o in opts:
			if picked.size() >= cap:
				break
			if o not in picked:
				picked.append(o)
		ids.append_array(picked)
	return ids


static func _multiclass_separate_repertoires(check: Callable) -> void:
	# 1. Cleric 2 / Bard 1: combined 2nd-level slots, separate WIS/CHA repertoires, own-class level cap.
	var scores := AbilityScores.new()
	scores.from_dict({"STR": 14, "DEX": 12, "CON": 14, "INT": 14, "WIS": 18, "CHA": 14})
	var mc := Character.new()
	mc.initialize("ClericBard", "human", "cleric", scores)
	mc.character_id = "fixture:cxm58:mc_cleric_bard"
	mc.level_up() # Cleric 2
	var cleric_base := _train(mc)
	var cleric_with_heal := cleric_base.duplicate()
	if "cure_wounds" not in cleric_with_heal:
		var first_spell_idx := mini(mc.get_spellcasting_capacity("cantrips"), mc.get_spell_option_ids(true).size())
		cleric_with_heal[first_spell_idx] = "cure_wounds"
		mc.long_rest()
		ClassProgression.choose_spell_selection(mc, cleric_with_heal)
	var adv := MulticlassRules.advance_level(mc, "bard", {})
	check.call(adv.get("success", false) and int(mc.spell_slots.get("2", 0)) > 0, "CXM-58 Cleric 2 / Bard 1 advances and gains combined 2nd-level spell slots")
	var sources := SpellRepertoireRules.sources(mc)
	check.call(sources.size() == 1 and str(sources[0].get("id", "")) == "bard_spellcasting" and str(sources[0].get("ability", "")) == "CHA" and int(sources[0].get("maximum_spell_level", 0)) == 1, "CXM-58 secondary Bard exposes a separate CHA repertoire capped at own-class spell level 1")
	check.call(mc.get_spellcasting_feature_id() == "cleric_spellcasting" and "cleric" in mc.get_spell_list_ids() and "bard" not in mc.get_spell_list_ids(), "CXM-58 primary Cleric chooser keeps only Cleric list without Bard bleed")
	var bard_opts := SpellRepertoireRules.options(sources[0], false)
	var has_level_2 := bard_opts.any(func(id): return int(DataLoader.get_spell(id).get("level", 0)) > 1)
	check.call(not has_level_2 and "guiding_bolt" not in bard_opts, "CXM-58 Bard 1 repertoire excludes 2nd-level spells and Cleric-only spells despite combined 2nd-level slots")
	var bard_picks := _pick_for_source(sources[0], [], ["cure_wounds", "healing_word"])
	check.call(SpellRepertoireRules.choose(mc, "bard_spellcasting", bard_picks, sources[0]), "CXM-58 Bard 1 trains its separate repertoire")
	var cure_perms := mc.get_spell_permissions("cure_wounds")
	var has_cleric_wis := cure_perms.any(func(p): return str(p.get("source_id", "")) == "cleric_spellcasting" and str(p.get("ability", "")) == "WIS")
	var has_bard_cha := cure_perms.any(func(p): return str(p.get("source_id", "")) == "bard_spellcasting" and str(p.get("ability", "")) == "CHA")
	check.call(has_cleric_wis and has_bard_cha, "CXM-58 shared spell prepared in Cleric and Bard offers distinct WIS and CHA permissions")
	var payments := SpellPermissionRules.payment_choices(mc, "cure_wounds")
	var bard_upcast := payments.any(func(row): return str(row.get("_source_permission_id", "")) == "class:bard_spellcasting" and int(row.get("_selected_spell_slot_level", 0)) == 2)
	check.call(bard_upcast, "CXM-58 Bard 1 permission can upcast its 1st-level spell using a combined 2nd-level slot")

	# Long Rest opens Cleric's window but NOT Bard's level-up window.
	mc.long_rest()
	check.call(mc.spell_preparation_rest_open and not bool(mc.spell_repertoire_state.get("bard_spellcasting", {}).get("rest_open", false)) and not SpellRepertoireRules.can_edit(mc, sources[0]), "CXM-58 Long Rest opens Cleric preparation without opening Bard's level-up repertoire")
	# Advancing Bard to level 2 opens Bard's level-up window without reopening Cleric's primary chooser.
	mc.spell_choices_pending = false
	var adv2 := MulticlassRules.advance_level(mc, "bard", {})
	var bard2 := SpellRepertoireRules.sources(mc)[0]
	check.call(adv2.get("success", false) and not mc.spell_choices_pending and SpellRepertoireRules.can_edit(mc, bard2), "CXM-58 leveling secondary Bard opens Bard's repertoire without flagging Cleric's primary chooser")

	# Save/reload round-trip + legacy multiclass save compatibility + forged-save rejection.
	var dto := mc.to_dict()
	check.call(ClassProgression.saved_choices_error(dto).is_empty(), "CXM-58 multiclass separate repertoire passes save validation")
	var reloaded := Character.new()
	reloaded.from_dict(dto)
	check.call(reloaded.feature_choices.get("bard_spellcasting", []) == mc.feature_choices.get("bard_spellcasting", []) and reloaded.get_spell_permissions("cure_wounds").size() == cure_perms.size(), "CXM-58 multiclass separate repertoire and dual permissions survive save/reload")
	var legacy_mc := dto.duplicate(true)
	legacy_mc["feature_choices"].erase("bard_spellcasting")
	legacy_mc["spell_repertoire_state"] = {}
	check.call(ClassProgression.saved_choices_error(legacy_mc).is_empty(), "CXM-58 legacy multiclass save without secondary repertoire choices still loads cleanly")
	var forged_mc := dto.duplicate(true)
	forged_mc["feature_choices"]["bard_spellcasting"] = ["guiding_bolt"]
	check.call(not ClassProgression.saved_choices_error(forged_mc).is_empty(), "CXM-58 save validation rejects foreign-list spell forged into secondary repertoire")

	# 2. Cleric 2 / Paladin 1: secondary Long Rest 1-swap cadence.
	var cp := Character.new()
	cp.initialize("ClericPaladin", "human", "cleric", scores)
	cp.character_id = "fixture:cxm58:mc_cleric_paladin"
	cp.level_up()
	_train(cp)
	MulticlassRules.advance_level(cp, "paladin", {})
	var pal_src := SpellRepertoireRules.sources(cp)[0]
	var pal_picks := _pick_for_source(pal_src)
	check.call(SpellRepertoireRules.choose(cp, "paladin_spellcasting", pal_picks, pal_src), "CXM-58 secondary Paladin trains its initial prepared spells")
	cp.long_rest()
	var pal_opts := SpellRepertoireRules.options(pal_src, false).filter(func(id): return id not in pal_picks)
	var pal_swap_two := pal_picks.duplicate()
	pal_swap_two[0] = pal_opts[0]
	pal_swap_two[1] = pal_opts[1]
	var pal_swap_one := pal_picks.duplicate()
	pal_swap_one[0] = pal_opts[0]
	check.call(bool(cp.spell_repertoire_state.get("paladin_spellcasting", {}).get("rest_open", false)) and not SpellRepertoireRules.choose(cp, "paladin_spellcasting", pal_swap_two, pal_src) and SpellRepertoireRules.choose(cp, "paladin_spellcasting", pal_swap_one, pal_src), "CXM-58 secondary Paladin Long Rest window allows one swap and refuses two")

	# 3. Fighter 2 / Bard 1: non-caster primary + secondary caster repertoire & spellcaster attunement.
	var fb := Character.new()
	fb.initialize("FighterBard", "human", "fighter", scores)
	fb.character_id = "fixture:cxm58:mc_fighter_bard"
	fb.level_up()
	MulticlassRules.advance_level(fb, "bard", {})
	var fb_sources := SpellRepertoireRules.sources(fb)
	check.call(fb.get_spellcasting_feature_id().is_empty() and fb_sources.size() == 1 and str(fb_sources[0].get("id", "")) == "bard_spellcasting", "CXM-58 Fighter 2 / Bard 1 uses only Bard's separate repertoire with no primary chooser")
	var fb_picks := _pick_for_source(fb_sources[0], [], ["healing_word"])
	check.call(SpellRepertoireRules.choose(fb, "bard_spellcasting", fb_picks, fb_sources[0]) and fb.get_spell_permissions("healing_word").any(func(p): return str(p.get("ability", "")) == "CHA"), "CXM-58 Fighter 2 / Bard 1 prepares and gets CHA permission for Bard spells")
	var caster_item := {"id": "fixture:cxm58_caster_wand", "name": "Caster Wand", "type": "magic_item", "requires_attunement": true, "attunement_prerequisite": {"spellcaster": true}}
	check.call(Inventory._attunement_prerequisite_error(caster_item, fb).is_empty(), "CXM-58 Fighter 2 / Bard 1 qualifies as a spellcaster for item attunement")

	# 4. Data-driven renamed secondary class copy (ADR-0018: no class-ID branches).
	var renamed_cls := DataLoader.get_character_class("bard").duplicate(true)
	renamed_cls["id"] = "fixture:cxm58_skald"
	renamed_cls["name"] = "Skald"
	for f in renamed_cls.get("features_by_level", {}).get("1", []):
		if str(f.get("id", "")) == "bard_spellcasting":
			f["id"] = "fixture:cxm58_skald_casting"
	DataLoader.classes["fixture:cxm58_skald"] = renamed_cls
	var skald_sources := SpellRepertoireRules.sources_for("fighter", 3, {"fighter": 2, "fixture:cxm58_skald": 1})
	check.call(skald_sources.size() == 1 and str(skald_sources[0].get("id", "")) == "fixture:cxm58_skald_casting" and str(skald_sources[0].get("ability", "")) == "CHA", "CXM-58 renamed secondary class copy works data-driven through SpellRepertoireRules")
	DataLoader.classes.erase("fixture:cxm58_skald")

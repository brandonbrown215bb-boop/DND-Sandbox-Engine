class_name MagicInitiateChecks
extends RefCounted
## CXM-60: Magic Initiate (SRD 5.2.1 p.87, Origin, Repeatable with Cleric/Druid/Wizard
## spell list parameter) and any feat declaring generic spell_choices.

const MAGIC_INITIATE := "magic_initiate"
const NEUTRAL_FEAT := "fixture:cxm60_hedge_adept"

static func _loads(data: Dictionary) -> bool:
	var before := DataLoader._load_errors.size()
	var ok: bool = DataLoader._validate_content(data, "feat", "cxm60_probe")
	DataLoader._load_errors.resize(before)
	return ok

static func _ensure_neutral_fixture() -> void:
	if DataLoader.feats.has(NEUTRAL_FEAT):
		return
	DataLoader.feats[NEUTRAL_FEAT] = {
		"id": NEUTRAL_FEAT,
		"name": "Fixture Hedge Adept",
		"category": "general",
		"prerequisite": {"level": 4},
		"repeatable": false,
		"features": [],
		"spell_choices": {
			"abilities": ["WIS", "CHA"],
			"spell_lists": ["druid"],
			"cantrips": 1,
			"spells": 1,
			"maximum_spell_level": 1,
			"free_casts": 1,
			"free_casts_per": "long_rest",
			"slot_payment_allowed": true,
			"replacement": "level",
			"replacement_count": 1,
		},
	}

static func _fresh(name: String, class_id: String, scores_dict: Dictionary) -> Character:
	var s := AbilityScores.new()
	s.from_dict(scores_dict)
	var c := Character.new()
	c.initialize(name, "human", class_id, s)
	return c

static func run(check: Callable) -> void:
	_definitions(check)
	_origin_and_background(check)
	_casting_permissions_and_focus(check)
	_repeat_and_replacement(check)
	_neutral_fixture(check)
	_saves_and_tamper(check)

static func _definitions(check: Callable) -> void:
	var feat := DataLoader.get_feat(MAGIC_INITIATE)
	var sc: Dictionary = feat.get("spell_choices", {})
	check.call(
		feat.get("category", "") == "origin"
		and bool(feat.get("repeatable", false))
		and not feat.has("effects_pending")
		and feat.get("repeatable_parameter_options", []) == ["cleric", "druid", "wizard"]
		and sc.get("abilities", []) == ["INT", "WIS", "CHA"]
		and bool(sc.get("spell_lists_from_parameter", false))
		and int(sc.get("cantrips", 0)) == 2
		and int(sc.get("spells", 0)) == 1
		and int(sc.get("maximum_spell_level", 0)) == 1
		and int(sc.get("free_casts", 0)) == 1
		and sc.get("free_casts_per", "") == "long_rest"
		and bool(sc.get("slot_payment_allowed", false))
		and sc.get("replacement", "") == "level",
		"CXM-60 Magic Initiate loads as an active repeatable Origin feat with Cleric/Druid/Wizard spell_choices"
	)
	var base := {"id": "cxm60_probe", "name": "Probe", "category": "origin", "repeatable": true, "repeatable_parameter_options": ["cleric"], "features": []}
	var bad := []
	for invalid_sc in [
		{},
		{"abilities": [], "spell_lists_from_parameter": true, "cantrips": 2, "spells": 1},
		{"abilities": ["STR", "STR"], "spell_lists_from_parameter": true, "cantrips": 2, "spells": 1},
		{"abilities": ["INT"], "spell_lists_from_parameter": true, "spell_lists": ["wizard"], "cantrips": 2, "spells": 1},
		{"abilities": ["INT"], "cantrips": 2, "spells": 1},
		{"abilities": ["INT"], "spell_lists_from_parameter": true, "cantrips": 0, "spells": 0},
		{"abilities": ["INT"], "spell_lists_from_parameter": true, "cantrips": 1, "spells": 1, "maximum_spell_level": 0},
		{"abilities": ["INT"], "spell_lists_from_parameter": true, "cantrips": 1, "spells": 1, "free_casts_per": "short_rest"},
		{"abilities": ["INT"], "spell_lists_from_parameter": true, "cantrips": 1, "spells": 1, "replacement": "rest"},
		{"abilities": ["INT"], "spell_lists_from_parameter": true, "cantrips": 1, "spells": 1, "unknown_key": true},
	]:
		var copy := base.duplicate(true)
		copy["spell_choices"] = invalid_sc
		bad.append(_loads(copy))
	var valid_copy := base.duplicate(true)
	valid_copy["spell_choices"] = {"abilities": ["INT", "WIS"], "spell_lists_from_parameter": true, "cantrips": 2, "spells": 1}
	check.call(_loads(valid_copy) and not bad.has(true), "CXM-60 feat schema rejects malformed spell_choices declarations: %s" % str(bad))

	var probe_id := "fixture:cxm60_xref_probe"
	DataLoader.feats[probe_id] = {
		"id": probe_id, "name": "Xref Probe", "category": "origin", "features": [],
		"spell_choices": {"abilities": ["INT"], "spell_lists": ["no_such_list"], "cantrips": 1, "spells": 1},
	}
	var before := DataLoader._load_errors.size()
	DataLoader._validate_cross_references()
	var added: Array = DataLoader._load_errors.slice(before)
	DataLoader._load_errors.resize(before)
	DataLoader.feats.erase(probe_id)
	check.call(added.size() >= 1 and not DataLoader.feats.has(probe_id), "CXM-60 cross-reference check rejects a spell_choices list without enough available spells")

static func _origin_and_background(check: Callable) -> void:
	var c := _fresh("MI Fighter", "fighter", {"STR": 15, "DEX": 14, "CON": 13, "INT": 14, "WIS": 12, "CHA": 10})
	var refusals := [
		FeatRules.choose_origin(c, "magic_initiate|wizard"),
		FeatRules.choose_origin(c, "magic_initiate|wizard", {"ability": "STR", "cantrips": ["fire_bolt", "ray_of_frost"], "spells": ["magic_missile"]}),
		FeatRules.choose_origin(c, "magic_initiate|wizard", {"ability": "INT", "cantrips": ["fire_bolt", "fire_bolt"], "spells": ["magic_missile"]}),
		FeatRules.choose_origin(c, "magic_initiate|wizard", {"ability": "INT", "cantrips": ["fire_bolt"], "spells": ["magic_missile"]}),
		FeatRules.choose_origin(c, "magic_initiate|wizard", {"ability": "INT", "cantrips": ["fire_bolt", "sacred_flame"], "spells": ["magic_missile"]}),
		FeatRules.choose_origin(c, "magic_initiate|wizard", {"ability": "INT", "cantrips": ["fire_bolt", "ray_of_frost"], "spells": ["cure_wounds"]}),
		FeatRules.choose_origin(c, "magic_initiate|wizard", {"ability": "INT", "cantrips": ["fire_bolt", "ray_of_frost"], "spells": ["scorching_ray"]}),
	]
	check.call(refusals.all(func(r): return not r.success) and c.origin_feat.is_empty() and c.feat_spell_choices.is_empty() and c.known_spells.is_empty(), "CXM-60 Magic Initiate refuses missing/bad ability, duplicate/short/off-list cantrips, and off-list or level-2 spells all-or-nothing")

	var ok := FeatRules.choose_origin(c, "magic_initiate|wizard", {"ability": "INT", "cantrips": ["fire_bolt", "ray_of_frost"], "spells": ["magic_missile"]})
	check.call(
		ok.success
		and c.origin_feat == "magic_initiate|wizard"
		and c.feat_spell_choices.get("origin", {}) == {"feat_id": "magic_initiate", "parameter": "wizard", "ability": "INT", "cantrips": ["fire_bolt", "ray_of_frost"], "spells": ["magic_missile"], "trained_level": 1}
		and ["fire_bolt", "ray_of_frost", "magic_missile"].all(func(sid): return sid in c.known_spells)
		and int(c.feature_uses.get("free_spell_cast:feat:magic_initiate@origin", 0)) == 1,
		"CXM-60 Origin Magic Initiate records instance spell picks, grants known_spells, and seeds 1 free cast"
	)

	var bg_scores := AbilityScores.new()
	bg_scores.from_dict({"STR": 15, "DEX": 14, "CON": 13, "INT": 12, "WIS": 13, "CHA": 10})
	var bg_fighter := Character.new()
	var f_choices := BackgroundChecks.class_choices("fighter", "human", "acolyte")
	bg_fighter.initialize("Acolyte Fighter", "human", "fighter", bg_scores.duplicate_scores(), "equipment", f_choices, "acolyte", {"abilities": {"WIS": 2, "CHA": 1}, "tools": [], "equipment": "equipment"}, {"ability": "STR", "cantrips": ["guidance", "sacred_flame"], "spells": ["bless"]})
	check.call(bg_fighter.class_id.is_empty() and bg_fighter.inventory.gold == 0, "CXM-60 invalid Origin feat spell picks on a background character refuse Character.initialize before any grant")
	bg_fighter.initialize("Acolyte Fighter", "human", "fighter", bg_scores.duplicate_scores(), "equipment", f_choices, "acolyte", {"abilities": {"WIS": 2, "CHA": 1}, "tools": [], "equipment": "equipment"}, {"ability": "WIS", "cantrips": ["guidance", "sacred_flame"], "spells": ["bless"]})
	check.call(bg_fighter.class_id == "fighter" and bg_fighter.origin_feat == "magic_initiate|cleric" and bg_fighter.feat_spell_choices.get("origin", {}).get("spells", []) == ["bless"] and bg_fighter.has_free_spell_cast("bless"), "CXM-60 Acolyte background passes explicit Magic Initiate (Cleric) picks through Character.initialize")

static func _casting_permissions_and_focus(check: Callable) -> void:
	# Non-caster Fighter: 1 free cast/Long Rest, 0 slots, WIS ability, non-Cleric cannot use Holy Symbol as focus for unpriced M spells (Shield of Faith), while Bless requires its 5+ GP Holy Symbol material item.
	var fighter := _fresh("Focus Fighter", "fighter", {"STR": 14, "DEX": 12, "CON": 14, "INT": 16, "WIS": 14, "CHA": 10})
	FeatRules.choose_origin(fighter, "magic_initiate|cleric", {"ability": "WIS", "cantrips": ["guidance", "sacred_flame"], "spells": ["shield_of_faith"]})
	fighter.inventory.unequip(Inventory.Slot.WEAPON)
	fighter.inventory.unequip(Inventory.Slot.SHIELD)
	fighter.inventory.unequip(Inventory.Slot.OFFHAND)
	fighter.inventory.add_item("holy_symbol")
	var choices_holy_only := SpellPermissionRules.payment_choices(fighter, "shield_of_faith")
	var perm_sof: Dictionary = choices_holy_only[0] if not choices_holy_only.is_empty() else {}
	var holy_focus_allowed := fighter.inventory.has_required_spell_component(DataLoader.get_spell("shield_of_faith"), str(perm_sof.get("class_id", fighter.class_id)))
	fighter.inventory.add_item("component_pouch")
	var pouch_allowed := fighter.inventory.has_required_spell_component(DataLoader.get_spell("shield_of_faith"), str(perm_sof.get("class_id", fighter.class_id)))
	check.call(choices_holy_only.size() == 1 and str(perm_sof.get("_spell_payment_kind", "")) == "free_cast" and not holy_focus_allowed and pouch_allowed, "CXM-60 non-Cleric Magic Initiate (Cleric) exposes free_cast payment only, refuses Holy Symbol focus for unpriced M spells, and accepts a Component Pouch")

	var sof_perms := fighter.get_spell_permissions("shield_of_faith")
	var sof_ability := str(sof_perms[0].get("ability", "")) if not sof_perms.is_empty() else ""
	check.call(sof_ability == "WIS" and fighter.spend_free_spell_cast("shield_of_faith", "feat:magic_initiate@origin") and not fighter.has_free_spell_cast("shield_of_faith") and SpellPermissionRules.payment_choices(fighter, "shield_of_faith").is_empty(), "CXM-60 spending the level-1 spell's free cast exhausts it on a 0-slot character")
	fighter.short_rest()
	var after_short := fighter.has_free_spell_cast("shield_of_faith")
	fighter.long_rest()
	check.call(not after_short and fighter.has_free_spell_cast("shield_of_faith"), "CXM-60 Magic Initiate free cast does not recover on Short Rest and recovers on Long Rest")

	# Slotted caster (Cleric with Magic Initiate Wizard using INT): gets both free cast AND slot payment (including upcast).
	var cleric := _fresh("Arcane Cleric", "cleric", {"STR": 10, "DEX": 12, "CON": 14, "INT": 16, "WIS": 14, "CHA": 10})
	while cleric.level < 3: cleric.level_up()
	FeatRules.choose_origin(cleric, "magic_initiate|wizard", {"ability": "INT", "cantrips": ["fire_bolt", "ray_of_frost"], "spells": ["magic_missile"]})
	var mm_choices := SpellPermissionRules.payment_choices(cleric, "magic_missile")
	var kinds := mm_choices.map(func(row): return str(row.get("_spell_payment_kind", "")))
	var slot_levels: Array[int] = []
	var slot_entry: Dictionary = {}
	for row in mm_choices:
		if str(row.get("_spell_payment_kind", "")) == "slot":
			slot_entry = row
			slot_levels.append(int(row.get("_selected_spell_slot_level", 0)))
	slot_levels.sort()
	check.call(
		"free_cast" in kinds and "slot" in kinds
		and str(slot_entry.get("_spellcasting_ability", "")) == "INT"
		and slot_levels == [1, 2],
		"CXM-60 a slotted caster with Magic Initiate gets both the 1/LR free cast and ordinary slot casting/upcasting using the feat's chosen ability"
	)

	# Pact Magic caster (Warlock): Pact slots can also cast the Magic Initiate level-1 spell.
	var warlock := _fresh("Pact Initiate", "warlock", {"STR": 8, "DEX": 14, "CON": 14, "INT": 10, "WIS": 12, "CHA": 16})
	FeatRules.choose_origin(warlock, "magic_initiate|druid", {"ability": "CHA", "cantrips": ["guidance", "produce_flame"], "spells": ["cure_wounds"]})
	var cw_kinds := SpellPermissionRules.payment_choices(warlock, "cure_wounds").map(func(row): return str(row.get("_spell_payment_kind", "")))
	check.call("free_cast" in cw_kinds and "slot" in cw_kinds, "CXM-60 Pact Magic slots can also pay for a Magic Initiate level-1 spell")

	# Ritual permission: Magic Initiate level-1 ritual spell (detect_magic) is exposed in ritual_choices.
	var ritual_fighter := _fresh("Ritual Fighter", "fighter", {"STR": 14, "DEX": 12, "CON": 14, "INT": 16, "WIS": 10, "CHA": 10})
	FeatRules.choose_origin(ritual_fighter, "magic_initiate|wizard", {"ability": "INT", "cantrips": ["fire_bolt", "ray_of_frost"], "spells": ["detect_magic"]})
	var rituals := SpellPermissionRules.ritual_choices(ritual_fighter)
	check.call(rituals.any(func(r): return str(r.get("spell_id", "")) == "detect_magic" and str(r.get("permission", {}).get("id", "")) == "feat:magic_initiate@origin"), "CXM-60 a ritual level-1 Magic Initiate spell is eligible for ritual casting")

static func _repeat_and_replacement(check: Callable) -> void:
	var c := _fresh("Double Initiate", "fighter", {"STR": 14, "DEX": 12, "CON": 14, "INT": 16, "WIS": 14, "CHA": 10})
	FeatRules.choose_origin(c, "magic_initiate|cleric", {"ability": "WIS", "cantrips": ["guidance", "sacred_flame"], "spells": ["guiding_bolt"]})
	check.call(not FeatRules.can_replace_spell(c, "origin") and not FeatRules.replace_spell(c, "origin", "guiding_bolt", "bless"), "CXM-60 spell replacement is unavailable before gaining another level")
	# Spend Origin free cast before leveling up; replacement must NOT refill it!
	c.spend_free_spell_cast("guiding_bolt", "feat:magic_initiate@origin")
	c.level_up()
	var prev_state := GameManager.current_state
	GameManager.current_state = GameManager.GameState.COMBAT
	var combat_blocked := not FeatRules.can_replace_spell(c, "origin") and not FeatRules.replace_spell(c, "origin", "guiding_bolt", "bless")
	GameManager.current_state = prev_state
	var mismatch_blocked := not FeatRules.replace_spell(c, "origin", "guidance", "bless") and not FeatRules.replace_spell(c, "origin", "guiding_bolt", "light") and not FeatRules.replace_spell(c, "origin", "guiding_bolt", "magic_missile") and not FeatRules.replace_spell(c, "origin", "guidance", "sacred_flame")
	var replaced := FeatRules.replace_spell(c, "origin", "guiding_bolt", "bless")
	var second_same_level_blocked := not FeatRules.can_replace_spell(c, "origin") and not FeatRules.replace_spell(c, "origin", "guidance", "light")
	check.call(
		combat_blocked and mismatch_blocked and replaced and second_same_level_blocked
		and "guiding_bolt" not in c.known_spells and "bless" in c.known_spells
		and int(c.feat_spell_choices["origin"]["trained_level"]) == 2
		and not c.has_free_spell_cast("bless", "feat:magic_initiate@origin"),
		"CXM-60 level-up replaces one spell of the same level on the feat's list once per level outside combat without refilling a spent free cast"
	)

	while c.level < 4: c.level_up()
	var level_options := FeatRules.options(c, "")
	var pending := ClassProgression.pending_improvements(c)
	var same_list_refused: bool = not bool(FeatRules.choose_level_feat(c, "magic_initiate|cleric", {"ability": "WIS", "cantrips": ["light", "thaumaturgy"], "spells": ["cure_wounds"]}).get("success", false))
	var wizard_taken := FeatRules.choose_level_feat(c, "magic_initiate|wizard", {"ability": "INT", "cantrips": ["fire_bolt", "ray_of_frost"], "spells": ["magic_missile"]})
	var asi := str(pending[0]) if not pending.is_empty() else ""
	var b_perms := c.get_spell_permissions("bless")
	var mm_perms := c.get_spell_permissions("magic_missile")
	check.call(
		"magic_initiate|cleric" not in level_options
		and "magic_initiate|druid" in level_options
		and "magic_initiate|wizard" in level_options
		and same_list_refused
		and bool(wizard_taken.get("success", false))
		and not c.has_free_spell_cast("bless", "feat:magic_initiate@origin")
		and c.has_free_spell_cast("magic_missile", "feat:magic_initiate@" + asi)
		and not b_perms.is_empty() and str(b_perms[0].get("ability", "")) == "WIS"
		and not mm_perms.is_empty() and str(mm_perms[0].get("ability", "")) == "INT",
		"CXM-60 repeating Magic Initiate requires a different spell list and tracks independent abilities and free-cast pools"
	)

static func _neutral_fixture(check: Callable) -> void:
	_ensure_neutral_fixture()
	var c := _fresh("Neutral Initiate", "fighter", {"STR": 15, "DEX": 14, "CON": 13, "INT": 10, "WIS": 16, "CHA": 12})
	while c.level < 4: c.level_up()
	var pending := ClassProgression.pending_improvements(c)
	var asi := str(pending[0]) if not pending.is_empty() else ""
	var took := FeatRules.choose_level_feat(c, NEUTRAL_FEAT, {"ability": "WIS", "cantrips": ["guidance"], "spells": ["cure_wounds"]})
	var dto: Dictionary = JSON.parse_string(JSON.stringify(c.to_dict()))
	var restored := Character.new()
	restored.from_dict(dto)
	check.call(
		took.success
		and c.has_free_spell_cast("cure_wounds", "feat:%s@%s" % [NEUTRAL_FEAT, asi])
		and ClassProgression.saved_choices_error(dto).is_empty()
		and restored.feat_spell_choices == c.feat_spell_choices,
		"CXM-60 a renamed neutral spell_choices feat executes and round-trips with zero ID hardcoding"
	)

static func _saves_and_tamper(check: Callable) -> void:
	var c := _fresh("Saved Initiate", "fighter", {"STR": 14, "DEX": 12, "CON": 14, "INT": 16, "WIS": 14, "CHA": 10})
	FeatRules.choose_origin(c, "magic_initiate|cleric", {"ability": "WIS", "cantrips": ["guidance", "sacred_flame"], "spells": ["bless"]})
	c.spend_free_spell_cast("bless", "feat:magic_initiate@origin")
	while c.level < 4: c.level_up()
	var asi := str(ClassProgression.pending_improvements(c)[0])
	FeatRules.choose_level_feat(c, "magic_initiate|wizard", {"ability": "INT", "cantrips": ["fire_bolt", "ray_of_frost"], "spells": ["magic_missile"]})
	var dto: Dictionary = JSON.parse_string(JSON.stringify(c.to_dict()))
	check.call(ClassProgression.saved_choices_error(dto).is_empty(), "CXM-60 a two-instance Magic Initiate character passes save preflight: %s" % ClassProgression.saved_choices_error(dto))
	var restored := Character.new()
	restored.from_dict(dto)
	check.call(
		restored.feat_spell_choices == c.feat_spell_choices
		and restored.known_spells == c.known_spells
		and not restored.has_free_spell_cast("bless", "feat:magic_initiate@origin")
		and restored.has_free_spell_cast("magic_missile", "feat:magic_initiate@" + asi),
		"CXM-60 JSON restore preserves spent and unspent Magic Initiate pools without replay"
	)

	var tampered := {}
	var d := dto.duplicate(true); d.feat_spell_choices.erase("origin"); tampered["missing_origin"] = d
	d = dto.duplicate(true); d.feat_spell_choices.erase(asi); tampered["missing_asi"] = d
	d = dto.duplicate(true); d.feat_spell_choices["ghost"] = d.feat_spell_choices["origin"].duplicate(true); tampered["stale_instance"] = d
	d = dto.duplicate(true); d.feat_spell_choices["origin"]["parameter"] = "druid"; tampered["parameter_mismatch"] = d
	d = dto.duplicate(true); d.feat_spell_choices["origin"]["ability"] = "STR"; tampered["bad_ability"] = d
	d = dto.duplicate(true); d.feat_spell_choices["origin"]["cantrips"] = ["guidance", "guidance"]; tampered["dup_cantrip"] = d
	d = dto.duplicate(true); d.feat_spell_choices["origin"]["spells"] = ["spiritual_weapon"]; d.known_spells.append("spiritual_weapon"); tampered["level_2_spell"] = d
	d = dto.duplicate(true); d.feat_spell_choices["origin"]["trained_level"] = 99; tampered["bad_trained_level"] = d
	d = dto.duplicate(true); d.known_spells.erase("bless"); tampered["missing_known_spell"] = d
	d = dto.duplicate(true); d.feature_uses["free_spell_cast:feat:magic_initiate@origin"] = 2; tampered["overfull_free_cast"] = d
	d = dto.duplicate(true); d.feature_uses["free_spell_cast:feat:magic_initiate@origin"] = -1; tampered["negative_free_cast"] = d
	d = dto.duplicate(true); d.feature_uses["free_spell_cast:feat:magic_initiate@ghost"] = 1; tampered["stale_free_pool"] = d
	var accepted := []
	for key in tampered:
		if ClassProgression.saved_choices_error(tampered[key]).is_empty(): accepted.append(key)
	check.call(accepted.is_empty(), "CXM-60 save preflight refuses forged or corrupted Magic Initiate records: accepted=%s" % str(accepted))

## Step 17 partial spells (bestow_curse, calm_emotions), Heat Metal material facts,
## and Step 17 utility spell batch (unseen_servant, druidcraft, thaumaturgy,
## elementalism, detect_thoughts).
class_name Step17PartialChecks
extends RefCounted

const P := "Step17Partial: "


static func run(_assert: Callable) -> void:
	_check_bestow_curse_per_recipient(_assert)
	_check_calm_emotions_per_recipient(_assert)
	_check_heat_metal_and_materials(_assert)
	_check_utility_spell_batch(_assert)


static func _caster(id: String, class_id: String, level: int) -> Character:
	var c := Character.new()
	c.character_id = id
	c.character_name = id
	c.race_id = "human"
	c.class_id = class_id
	c.level = level
	c.ability_scores.from_dict({"STR": 10, "DEX": 12, "CON": 14, "INT": 16, "WIS": 16, "CHA": 16})
	c.max_hp = 50
	c.current_hp = 50
	c.is_alive = true
	return c


static func _humanoid(id: String, save_penalty: int = -1000) -> Dictionary:
	return {
		"id": id,
		"name": id,
		"creature_type": "humanoid",
		"is_alive": true,
		"max_hp": 100,
		"current_hp": 100,
		"armor_class": 10,
		"ability_scores": {"STR": 10, "DEX": 10, "CON": 10, "INT": 10, "WIS": 10, "CHA": 10},
		"saving_throw_bonuses": {"STR": save_penalty, "DEX": save_penalty, "CON": save_penalty, "INT": save_penalty, "WIS": save_penalty, "CHA": save_penalty},
		"conditions": {},
		"condition_sources": {},
		"spell_effects": {},
		"influence": {"attitude": "hostile"},
	}


static func _first_source(target) -> String:
	var recs := SpellEffects.records(target)
	return str(recs.keys()[0]) if not recs.is_empty() else ""


static func _check_bestow_curse_per_recipient(_assert: Callable) -> void:
	var caster := _caster("step17-bc-caster", "wizard", 9)
	var other := _caster("step17-bc-other", "fighter", 5)
	var curse := DataLoader.get_spell("bestow_curse")
	_assert.call(not curse.is_empty() and SharedSpell.content_error(curse).is_empty(), P + "bestow_curse loads cleanly via SharedSpell")

	# Four recipients each receive a distinct curse mode (level 5+ non-Concentration slots).
	var t_wis := _humanoid("step17-bc-wis")
	var t_atk := _humanoid("step17-bc-atk")
	var t_dodge := _humanoid("step17-bc-dodge")
	var t_nec := _humanoid("step17-bc-nec")

	var s_wis := curse.duplicate(true)
	s_wis["_chosen_conditions"] = {"step17-bc-wis": "cursed_wis"}
	CombatAction.resolve_spell(caster, t_wis, s_wis, false, {}, [], 5, 5)

	var s_atk := curse.duplicate(true)
	s_atk["_chosen_conditions"] = {"step17-bc-atk": "cursed_attack_source"}
	CombatAction.resolve_spell(caster, t_atk, s_atk, false, {}, [], 5, 5)

	var s_dodge := curse.duplicate(true)
	s_dodge["_chosen_conditions"] = {"step17-bc-dodge": "cursed_dodge"}
	CombatAction.resolve_spell(caster, t_dodge, s_dodge, false, {}, [], 5, 5)

	var s_nec := curse.duplicate(true)
	s_nec["_chosen_conditions"] = {"step17-bc-nec": "cursed_necrotic"}
	CombatAction.resolve_spell(caster, t_nec, s_nec, false, {}, [], 5, 5)

	_assert.call(
		SpellEffects.recipient_mode(t_wis, _first_source(t_wis)) == "cursed_wis"
		and SpellEffects.recipient_mode(t_atk, _first_source(t_atk)) == "cursed_attack_source"
		and SpellEffects.recipient_mode(t_dodge, _first_source(t_dodge)) == "cursed_dodge"
		and SpellEffects.recipient_mode(t_nec, _first_source(t_nec)) == "cursed_necrotic",
		P + "bestow_curse stores an independent recipient_mode on each recipient's source record"
	)
	_assert.call(
		SpellEffects.has_recipient_mode(t_wis, "cursed_wis", caster.character_id)
		and not SpellEffects.has_recipient_mode(t_wis, "cursed_necrotic", caster.character_id)
		and CombatAction.save_has_disadvantage(t_wis, "WIS")
		and not CombatAction.save_has_disadvantage(t_atk, "WIS"),
		P + "WIS-cursed recipient has WIS save Disadvantage without leaking to other recipients"
	)
	_assert.call(
		CombatAction.attack_disadvantage_against(t_atk, caster)
		and not CombatAction.attack_disadvantage_against(t_atk, other)
		and not CombatAction.attack_disadvantage_against(t_wis, caster),
		P + "attack-cursed recipient has Disadvantage against caster only"
	)
	var dodge_turn := CombatAction.resolve_turn_start_marker_save(t_dodge)
	var wis_turn := CombatAction.resolve_turn_start_marker_save(t_wis)
	_assert.call(
		bool(dodge_turn.get("forced_dodge", false)) and not bool(wis_turn.get("forced_dodge", false)),
		P + "dodge-cursed recipient fails turn-start WIS save into forced Dodge; other recipients do not"
	)
	var nec_hit := CombatAction.resolve_spell_damage_occurrence(t_nec, 5, "fire", caster)
	var wis_hit := CombatAction.resolve_spell_damage_occurrence(t_wis, 5, "fire", caster)
	_assert.call(
		nec_hit.get("marker_rider_receipts", []).size() == 1 and wis_hit.get("marker_rider_receipts", []).is_empty(),
		P + "necrotic-cursed recipient takes +1d8 Necrotic from caster; other recipients do not"
	)

	# ADR-0018 renamed neutral fixture: zero spell-ID branches.
	var renamed := curse.duplicate(true)
	renamed["id"] = "step17:neutral_hex_fixture"
	renamed["name"] = "Neutral Hex Fixture"
	DataLoader.spells[renamed["id"]] = renamed
	var t_ren := _humanoid("step17-bc-renamed")
	renamed["_chosen_conditions"] = {"step17-bc-renamed": "cursed_dex"}
	CombatAction.resolve_spell(caster, t_ren, renamed, false, {}, [], 5, 5)
	_assert.call(
		SpellEffects.has_recipient_mode(t_ren, "cursed_dex", caster.character_id) and CombatAction.save_has_disadvantage(t_ren, "DEX"),
		P + "renamed bestow_curse fixture tracks per-recipient mode with zero spell-ID branches"
	)
	DataLoader.spells.erase("step17:neutral_hex_fixture")


static func _check_calm_emotions_per_recipient(_assert: Callable) -> void:
	var caster := _caster("step17-ce-caster", "bard", 5)
	var ally := _caster("step17-ce-ally", "fighter", 5)
	var bystander := _caster("step17-ce-other", "cleric", 5)
	var calm := DataLoader.get_spell("calm_emotions")
	_assert.call(not calm.is_empty() and SharedSpell.content_error(calm).is_empty(), P + "calm_emotions loads cleanly via SharedSpell")

	var a := _humanoid("step17-ce-a")
	var b := _humanoid("step17-ce-b")
	var c := _humanoid("step17-ce-c")
	CombatAction.apply_condition(a, "frightened", 10, "fear_src")

	var cast_spell := calm.duplicate(true)
	cast_spell["_chosen_conditions"] = {
		"step17-ce-a": "calmed",
		"step17-ce-b": "calmed_indifferent",
		"step17-ce-c": "calmed_indifferent",
	}
	cast_spell["_attitude_scope_ids"] = {
		"step17-ce-b": [caster.character_id],
		"step17-ce-c": [ally.character_id],
	}
	for m in [a, b, c]:
		CombatAction.resolve_spell(caster, m, cast_spell, false, {}, [], 2, 3)

	var sa := _first_source(a)
	var sb := _first_source(b)
	var sc := _first_source(c)
	_assert.call(
		SpellEffects.recipient_mode(a, sa) == "calmed"
		and SpellEffects.recipient_mode(b, sb) == "calmed_indifferent"
		and SpellEffects.recipient_mode(c, sc) == "calmed_indifferent",
		P + "calm_emotions AoE stores distinct per-recipient modes across targets"
	)
	_assert.call(
		CombatAction.has_condition(a, "calmed") and not CombatAction.has_condition(a, "frightened"),
		P + "calm_emotions option 1 suppresses Frightened on target A"
	)
	_assert.call(
		SpellEffects.recipient_attitude_scope(b, sb) == [caster.character_id]
		and SpellEffects.recipient_attitude_scope(c, sc) == [ally.character_id]
		and InfluenceRules.effective_attitude(b, caster.character_id) == "indifferent"
		and InfluenceRules.effective_attitude(b, ally.character_id) == "hostile"
		and InfluenceRules.effective_attitude(c, ally.character_id) == "indifferent"
		and InfluenceRules.effective_attitude(c, bystander.character_id) == "hostile",
		P + "calm_emotions option 2 scopes Indifferent attitude independently per recipient"
	)

	# ADR-0018 renamed neutral fixture.
	var renamed := calm.duplicate(true)
	renamed["id"] = "step17:neutral_calm_fixture"
	renamed["name"] = "Neutral Calm Fixture"
	DataLoader.spells[renamed["id"]] = renamed
	var r1 := _humanoid("step17-ce-r1")
	var r2 := _humanoid("step17-ce-r2")
	renamed["_chosen_conditions"] = {"step17-ce-r1": "calmed", "step17-ce-r2": "calmed_indifferent"}
	renamed["_attitude_scope_ids"] = {"step17-ce-r2": [caster.character_id]}
	CombatAction.resolve_spell(caster, r1, renamed, false, {}, [], 2, 3)
	CombatAction.resolve_spell(caster, r2, renamed, false, {}, [], 2, 3)
	_assert.call(
		SpellEffects.has_recipient_mode(r1, "calmed", caster.character_id)
		and SpellEffects.has_recipient_mode(r2, "calmed_indifferent", caster.character_id)
		and InfluenceRules.effective_attitude(r2, caster.character_id) == "indifferent",
		P + "renamed calm_emotions fixture tracks per-recipient mode and attitude scope"
	)
	DataLoader.spells.erase("step17:neutral_calm_fixture")


static func _check_heat_metal_and_materials(_assert: Callable) -> void:
	var heat := DataLoader.get_spell("heat_metal")
	_assert.call(
		not heat.is_empty()
		and SharedSpell.uses(heat)
		and SharedSpell.content_error(heat).is_empty()
		and SpellSupport.is_available(heat),
		P + "heat_metal loads via DataLoader, passes SharedSpell.content_error, and is available"
	)
	_assert.call(
		heat.get("physical_requirements", {}).get("allowed_materials", []) == ["metal"]
		and heat.get("granted_action", {}).get("action_cost", "") == "bonus_action"
		and heat.get("upcast", {}).get("damage_per_level", "") == "1d8",
		P + "heat_metal declares metal physical_requirements, Bonus Action granted_action, and 1d8 upcast"
	)

	# Item-level metal vs. non-metal facts.
	for metal_id in ["longsword", "rapier", "dagger", "chain_mail", "scale_mail", "shield", "crowbar", "caltrops", "ashvale_brass_key"]:
		var item := DataLoader.get_item(metal_id)
		_assert.call(
			not item.is_empty()
			and SpellEffects.is_metal_item(metal_id)
			and PhysicalFactsRules.get_material({"item_id": metal_id}) == "metal"
			and PhysicalFactsRules.evaluate_physical_eligibility({"item_id": metal_id}, heat["physical_requirements"]).eligible,
			P + "metal item '%s' is tagged is_metal/material=metal and eligible for heat_metal" % metal_id
		)
	for non_metal_id in ["quarterstaff", "club", "shortbow", "whip", "leather_armor", "wooden_staff", "lute", "backpack"]:
		var item := DataLoader.get_item(non_metal_id)
		_assert.call(
			not item.is_empty()
			and not SpellEffects.is_metal_item(non_metal_id)
			and PhysicalFactsRules.get_material({"item_id": non_metal_id}) != "metal"
			and not PhysicalFactsRules.evaluate_physical_eligibility({"item_id": non_metal_id}, heat["physical_requirements"]).eligible,
			P + "non-metal item '%s' is rejected by is_metal and heat_metal physical_requirements" % non_metal_id
		)

	# Character equipped gear detection.
	var knight := _caster("step17-knight", "fighter", 3)
	knight.inventory.add_item("longsword")
	knight.inventory.add_item("chain_mail")
	knight.inventory.equip(Inventory.Slot.WEAPON, "longsword")
	knight.inventory.equip(Inventory.Slot.BODY, "chain_mail")
	var monk := _caster("step17-monk", "monk", 3)
	monk.inventory.add_item("quarterstaff")
	monk.inventory.add_item("leather_armor")
	monk.inventory.equip(Inventory.Slot.WEAPON, "quarterstaff")
	monk.inventory.equip(Inventory.Slot.BODY, "leather_armor")
	_assert.call(
		SpellEffects.has_metal_target(knight)
		and "longsword" in SpellEffects.target_metal_gear(knight)
		and "chain_mail" in SpellEffects.target_metal_gear(knight)
		and not SpellEffects.has_metal_target(monk)
		and SpellEffects.target_metal_gear(monk).is_empty(),
		P + "Character metal-gear detection finds equipped metal sword/armor and skips wood/leather"
	)

	# Monster metal-gear facts.
	for m_metal in ["goblin", "goblin_chief", "skeleton", "bandit", "wight"]:
		var m := DataLoader.get_monster(m_metal)
		_assert.call(
			not m.is_empty() and SpellEffects.has_metal_target(m) and not SpellEffects.target_metal_gear(m).is_empty(),
			P + "monster '%s' exposes explicit metal_gear facts" % m_metal
		)
	for m_plain in ["wolf", "zombie", "giant_spider", "ooze"]:
		var m := DataLoader.get_monster(m_plain)
		_assert.call(
			not m.is_empty() and not SpellEffects.has_metal_target(m) and SpellEffects.target_metal_gear(m).is_empty(),
			P + "non-metal monster '%s' reports no metal gear" % m_plain
		)


static func _check_utility_spell_batch(_assert: Callable) -> void:
	var caster := _caster("step17-util-caster", "wizard", 5)
	var batch := ["unseen_servant", "druidcraft", "thaumaturgy", "elementalism", "detect_thoughts"]
	for spell_id in batch:
		var spell := DataLoader.get_spell(spell_id)
		_assert.call(
			not spell.is_empty()
			and SharedSpell.uses(spell)
			and SharedSpell.content_error(spell).is_empty()
			and SpellSupport.is_available(spell),
			P + "utility spell '%s' loads, passes SharedSpell.content_error, and is available" % spell_id
		)
		var cast_copy := spell.duplicate(true)
		var res := CombatAction.resolve_spell(caster, caster, cast_copy, false, {}, [], int(spell.get("level", 0)), 1)
		_assert.call(
			bool(res.get("success", false)) and res.get("utility_effect") is Dictionary and not str(res["utility_effect"].get("kind", "")).is_empty(),
			P + "utility spell '%s' resolves cleanly with structured utility_effect receipt (%s)" % [spell_id, str(res.get("utility_effect", {}))]
		)

	# Specific utility contracts.
	var thaum := DataLoader.get_spell("thaumaturgy").duplicate(true)
	thaum["_utility_mode"] = "booming_voice"
	var thaum_res := CombatAction.resolve_spell(caster, caster, thaum, false, {}, [], 0, 1)
	_assert.call(
		str(thaum_res.get("utility_effect", {}).get("mode", "")) == "booming_voice"
		and "Intimidation" in thaum_res.get("utility_effect", {}).get("social_advantage_skills", []),
		P + "thaumaturgy preserves chosen mode and Intimidation social advantage"
	)

	var servant := DataLoader.get_spell("unseen_servant")
	var stats: Dictionary = servant.get("utility_effect", {}).get("servant_stats", {})
	_assert.call(
		bool(servant.get("ritual", false)) and int(stats.get("ac", 0)) == 10 and int(stats.get("hp", 0)) == 1 and int(stats.get("strength", 0)) == 2 and not bool(stats.get("can_attack", true)),
		P + "unseen_servant preserves Ritual tag and SRD servant stats (AC 10, 1 HP, STR 2, cannot attack)"
	)

	var dt := DataLoader.get_spell("detect_thoughts")
	_assert.call(
		str(dt.get("material_component_item_id", "")) == "copper_piece"
		and bool(dt.get("concentration", false))
		and int(dt.get("utility_effect", {}).get("min_intelligence", 0)) == 4,
		P + "detect_thoughts preserves copper_piece material requirement, Concentration, and INT>=4 probe contract"
	)

	# ADR-0018 renamed neutral utility fixture + invalid utility_effect rejection.
	var renamed := DataLoader.get_spell("elementalism").duplicate(true)
	renamed["id"] = "step17:neutral_cantrip_fixture"
	renamed["name"] = "Neutral Cantrip Fixture"
	renamed["_utility_mode"] = "beckon_fire"
	var ren_res := CombatAction.resolve_spell(caster, caster, renamed, false, {}, [], 0, 1)
	_assert.call(
		SharedSpell.content_error(renamed).is_empty()
		and bool(ren_res.get("success", false))
		and str(ren_res.get("utility_effect", {}).get("mode", "")) == "beckon_fire",
		P + "renamed utility_effect fixture validates and resolves with zero spell-ID branches"
	)
	var bad_util := renamed.duplicate(true)
	bad_util["utility_effect"] = {"kind": "invalid_kind"}
	_assert.call(
		not SharedSpell.content_error(bad_util).is_empty(),
		P + "invalid utility_effect kind is rejected by SharedSpell.content_error"
	)

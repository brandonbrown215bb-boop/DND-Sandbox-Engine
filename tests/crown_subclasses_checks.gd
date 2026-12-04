## Logic, neutral-fixture, and persistence checks for Crown Level 3-5 subclasses:
## - Cleric: life_domain (Life Domain Spells, Disciple of Life, Preserve Life)
## - Ranger: hunter (Hunter's Lore, Hunter's Prey: Colossus Slayer & Horde Breaker, rest swap)
## - Rogue: thief (Fast Hands, Second-Story Work)
class_name CrownSubclassesChecks
extends RefCounted


static func _make_character(class_id: String, target_level: int = 3, scores: Dictionary = {}) -> Character:
	var base_scores := {"STR": 10, "DEX": 14, "CON": 14, "INT": 10, "WIS": 16, "CHA": 10}
	for k in scores:
		base_scores[k] = int(scores[k])
	var ability_scores := AbilityScores.new()
	ability_scores.from_dict(base_scores)
	var c := Character.new()
	c.initialize("Sub_%s" % class_id, "human", class_id, ability_scores)
	if c.character_id.is_empty():
		c.character_id = "crown_sub_%s_%d" % [class_id, c.get_instance_id()]
	while c.level < target_level:
		c.level_up()
	return c


static func _reload(dto: Dictionary) -> Character:
	var c := Character.new()
	c.from_dict(dto)
	return c


static func _last_instance_id(c: Character) -> String:
	if c.inventory.copies.backpack.is_empty():
		return ""
	return str(c.inventory.copies.backpack[-1])


static func _road_grid(coords: Array) -> HexGrid:
	var grid := HexGrid.new()
	for coord in coords:
		var tile := HexTile.new()
		tile.coord = coord
		tile.terrain = HexTile.TerrainType.ROAD
		tile.is_revealed = true
		tile.is_visible = true
		grid.add_tile(tile)
	return grid


static func run(check: Callable) -> void:
	_schema_and_neutral_fixtures(check)
	_life_domain_rules(check)
	_hunter_rules(check)
	_thief_rules(check)
	_persistence_and_tamper_preflight(check)


static func _schema_and_neutral_fixtures(check: Callable) -> void:
	# Generic vocabulary refuses malformed records at loading.
	check.call(not DataLoader._feature_content_error({"id": "bad_heal", "name": "Bad", "type": "passive", "effects": [{"type": "spell_healing_bonus", "amount": {"op": "nope"}}]}).is_empty(), "spell_healing_bonus rejects an unsupported amount formula")
	check.call(not DataLoader._feature_content_error({"id": "bad_heal_field", "name": "Bad", "type": "passive", "effects": [{"type": "spell_healing_bonus", "amount": 2, "flat_bonus": 2}]}).is_empty(), "spell_healing_bonus rejects unknown fields")
	check.call(not DataLoader._feature_content_error({"id": "bad_swap", "name": "Bad", "type": "passive", "effects": [{"type": "feature_choice", "count": 1, "allow_replacement": false, "replacement_boundary": "short_or_long_rest", "options": [{"id": "a", "name": "A", "effects": []}, {"id": "b", "name": "B", "effects": []}]}]}).is_empty(), "feature_choice rejects short_or_long_rest replacement_boundary without allow_replacement")
	check.call(not DataLoader._feature_content_error({"id": "bad_sub", "name": "Bad", "type": "passive", "effects": [{"type": "action_cost_substitution", "cost": "reaction", "actions": ["utilize"]}]}).is_empty(), "action_cost_substitution rejects an unsupported cost")
	check.call(not DataLoader._feature_content_error({"id": "bad_sub_ops", "name": "Bad", "type": "passive", "effects": [{"type": "action_cost_substitution", "cost": "bonus_action", "actions": ["dash"], "utilize_operations": ["pick_lock"]}]}).is_empty(), "action_cost_substitution rejects utilize_operations without utilize")
	check.call(not DataLoader._feature_content_error({"id": "bad_speed", "name": "Bad", "type": "passive", "effects": [{"type": "speed_equals", "mode": "climb", "equals": "climb"}]}).is_empty(), "speed_equals rejects a mode equal to itself")
	check.call(not DataLoader._feature_content_error({"id": "bad_jump", "name": "Bad", "type": "passive", "effects": [{"type": "ability_substitution", "purpose": "jump_distance", "ability": "LUCK"}]}).is_empty(), "ability_substitution rejects an unknown ability")
	check.call(not DataLoader._feature_content_error({"id": "bad_reveal", "name": "Bad", "type": "passive", "effects": [{"type": "reveal_target_traits", "traits": ["hit_points"], "while_concentration_target": {"spell_id": "bless"}}]}).is_empty(), "reveal_target_traits rejects an unrevealable trait")
	var bad_alloc := {"id": "bad_alloc", "name": "Bad", "type": "active", "executor": "class_feature", "target": "self", "action_cost": "magic_action", "resource_id": "bad_alloc", "resource_cost": 1, "effects": [], "allocation": {"mode": "fixed_total", "effect": "heal", "total_formula": 10, "max_recipients": 4, "recipient_hp_ceiling_fraction": 0.5, "recipients": {"when": {"fact": "target.not_a_fact", "eq": true}}, "unspent_policy": "forfeit", "cancel_policy": "no_payment"}}
	check.call(not DataLoader._feature_content_error(bad_alloc).is_empty(), "allocation rejects a recipients predicate with an unknown fact")

	# ADR-0018 neutral renamed fixtures: other names, numbers, classes and gates.
	var healer := _make_character("bard", 3, {"CHA": 16, "WIS": 12})
	var vital_grace := {"id": "fixture_vital_grace", "name": "Vital Grace", "type": "passive", "effects": [{"type": "spell_healing_bonus", "amount": {"op": "add", "left": 3, "right": {"op": "multiply", "left": 2, "right": {"selected_slot_level": true}}}, "requires_spell_slot": true, "cast_turn_only": true}]}
	check.call(DataLoader._feature_content_error(vital_grace).is_empty(), "Neutral spell_healing_bonus fixture loads")
	healer.features.append(vital_grace)
	check.call(CombatAction.spell_healing_bonus(healer, 2, true, true) == 7 and CombatAction.spell_healing_bonus(healer, 2, false, true) == 0 and CombatAction.spell_healing_bonus(healer, 2, true, false) == 0, "Neutral spell_healing_bonus evaluates its formula (3 + 2 x slot 2 = 7) only for a spent slot on the casting turn")

	var vital_fount := {"id": "fixture_vital_fount", "name": "Vital Fount", "type": "active", "executor": "class_feature", "target": "self", "action_cost": "bonus_action", "resource_id": "bard_bardic_inspiration", "resource_cost": 1, "effects": [],
		"allocation": {"mode": "fixed_total", "effect": "heal", "total_formula": {"op": "multiply", "left": 4, "right": {"caster_class_level": "bard"}}, "max_recipients": 3, "recipient_hp_ceiling_fraction": 0.5, "recipients": {"include_downed": false, "when": {"all": [{"fact": "target.is_bloodied", "eq": true}, {"fact": "target.actor_hex_distance_feet", "lte": 20}, {"fact": "target.creature_type", "ne": "undead"}]}}, "unspent_policy": "forfeit", "cancel_policy": "no_payment"}}
	check.call(DataLoader._feature_content_error(vital_fount).is_empty(), "Neutral allocation with recipient policy and feature-resource payment loads (%s)" % DataLoader._feature_content_error(vital_fount))
	healer.features.append(vital_fount)
	healer.feature_uses["bard_bardic_inspiration"] = 1
	healer.max_hp = 24
	healer.current_hp = 5
	var near := _make_character("fighter", 3)
	near.max_hp = 20
	near.current_hp = 3
	var far := _make_character("fighter", 3)
	far.max_hp = 20
	far.current_hp = 2
	var undead := _make_character("fighter", 3)
	undead.creature_type = "undead"
	undead.max_hp = 20
	undead.current_hp = 1
	var players := [{"character": healer, "hex_position": Vector2i(0, 0)}, {"character": near, "hex_position": Vector2i(3, 0)}, {"character": far, "hex_position": Vector2i(5, 0)}, {"character": undead, "hex_position": Vector2i(1, 0)}]
	var live := [healer, near, far, undead]
	var engine := PartyAllocationRules.new()
	var request := engine.begin(healer, "fixture_vital_fount", "", CombatTurnBudget.new(), live, players)
	var offered: Array = request.get("recipient_ids", [])
	check.call(int(request.get("total", 0)) == 12 and offered.size() == 2 and healer.character_id in offered and near.character_id in offered and int(request.get("caps", {}).get(near.character_id, 0)) == 7, "Neutral allocation pool is 4 x Bard level, offers only Bloodied non-Undead within 20 ft, capped at half max HP (request=%s)" % str(request))
	var settled := engine.settle(str(request.get("request_id", "")), healer, [{"recipient_id": healer.character_id, "amount": 7}, {"recipient_id": near.character_id, "amount": 5}], live)
	check.call(bool(settled.get("success", false)) and healer.current_hp == 12 and near.current_hp == 8 and int(healer.feature_uses.get("bard_bardic_inspiration", -1)) == 0, "Neutral allocation heals the split and spends its named shared feature resource (result=%s)" % str(settled))

	var runner := _make_character("fighter", 2, {"STR": 10, "DEX": 18})
	var stride := {"id": "fixture_rooftop_stride", "name": "Rooftop Stride", "type": "passive", "effects": [{"type": "speed_equals", "mode": "swim", "equals": "walk"}, {"type": "ability_substitution", "purpose": "jump_distance", "ability": "DEX"}]}
	var nimble := {"id": "fixture_nimble_grip", "name": "Nimble Grip", "type": "passive", "effects": [{"type": "action_cost_substitution", "cost": "bonus_action", "actions": ["dash", "utilize"], "utilize_operations": ["pick_lock"]}]}
	check.call(DataLoader._feature_content_error(stride).is_empty() and DataLoader._feature_content_error(nimble).is_empty(), "Neutral speed, ability and action-cost fixtures load")
	runner.features.append(stride)
	runner.features.append(nimble)
	check.call(runner.movement_speed_feet("swim") == runner.movement_speed_feet("walk") and runner.movement_speed_feet("climb") == 0 and runner.jump_ability() == "DEX" and runner.long_jump_feet(true) == runner.ability_scores.get_score("DEX"), "Neutral speed_equals (swim = walk) and ability_substitution (DEX jumps) apply")
	check.call(OrdinaryActionRules.cost_allowed(runner, "dash", "bonus_action") and not OrdinaryActionRules.cost_allowed(runner, "hide", "bonus_action") and OrdinaryActionRules.substitute_utilize_operations(runner, "bonus_action") == ["pick_lock"], "Neutral action_cost_substitution allows only its named actions and Utilize operations at a Bonus Action")
	var dash_cmd := CombatCommand.from_hud_for_character("ordinary_action", {"action": "dash", "cost": "bonus_action"}, runner)
	var hide_cmd := CombatCommand.from_hud_for_character("ordinary_action", {"action": "hide", "cost": "bonus_action"}, runner)
	check.call(dash_cmd != null and str(dash_cmd.payload.get("cost", "")) == "bonus_action" and hide_cmd == null, "Ordinary action commands accept only owned cost substitutions")

	var seer := _make_character("wizard", 3)
	seer.features.append({"id": "fixture_keen_focus", "name": "Keen Focus", "type": "passive", "effects": [{"type": "reveal_target_traits", "traits": ["damage_vulnerabilities"], "while_concentration_target": {"spell_id": "fixture_glimmer", "condition": "glimmered"}}]})
	var lit := {"id": "lit_1", "name": "Lit Shade", "conditions": {"glimmered": 10}, "damage_resistances": ["cold"], "damage_vulnerabilities": ["radiant"]}
	check.call(not bool(CombatAction.revealed_target_traits(seer, lit).get("known", true)), "Neutral reveal_target_traits stays hidden without the named concentration")
	seer.concentrating_on = {"spell_id": "fixture_glimmer", "targets": [lit]}
	var seen := CombatAction.revealed_target_traits(seer, lit)
	check.call(bool(seen.get("known", false)) and seen.get("damage_vulnerabilities", []) == ["radiant"] and not seen.has("damage_resistances"), "Neutral reveal_target_traits reveals only its listed traits for its own concentration target")


static func _life_domain_rules(check: Callable) -> void:
	var cleric := _make_character("cleric", 3, {"WIS": 16, "CON": 14})
	check.call(cleric.subclass_id == "life_domain", "Cleric auto-selects life_domain at level 3 when it is the single loaded Cleric subclass")
	for spell_id in ["aid", "bless", "cure_wounds", "lesser_restoration"]:
		check.call(spell_id in cleric.known_spells, "Life Domain level 3 always prepares %s" % spell_id)
	var cap_lv3 := cleric.get_spellcasting_capacity("prepared_spells")
	var chosen_lv3: Array = cleric.feature_choices.get("cleric_spellcasting", [])
	check.call(chosen_lv3.size() <= cap_lv3 + cleric.get_spellcasting_capacity("cantrips"), "Life Domain always-prepared spells do not consume ordinary Cleric preparation slots")

	# Level 5 domain spells.
	cleric.level_up()
	cleric.level_up()
	check.call(cleric.level == 5 and "mass_healing_word" in cleric.known_spells and "revivify" in cleric.known_spells, "Life Domain level 5 always prepares mass_healing_word and revivify")

	# Disciple of Life: slot cast vs free cast vs temp HP vs Ready later-turn release.
	var patient := _make_character("fighter", 5, {"CON": 16})
	patient.max_hp = 50
	patient.current_hp = 10
	seed(424242)
	var cure_spell := DataLoader.get_spell("cure_wounds").duplicate(true)
	cure_spell["_selected_spell_slot_level"] = 1
	cure_spell["_force_spell_slot"] = true
	# Compute expected roll with the same seed first for exact comparison.
	var probe_cleric := _make_character("cleric", 5, {"WIS": 16})
	probe_cleric.subclass_id = ""
	probe_cleric.features = probe_cleric.features.filter(func(f): return not str(f.get("id", "")).begins_with("life_domain_"))
	var probe_patient := _make_character("fighter", 5, {"CON": 16})
	probe_patient.max_hp = 50
	probe_patient.current_hp = 10
	seed(777111)
	var base_cure := CombatAction.resolve_spell(probe_cleric, probe_patient, cure_spell.duplicate(true), true)
	seed(777111)
	var life_cure := CombatAction.resolve_spell(cleric, patient, cure_spell.duplicate(true), true)
	check.call(int(life_cure.get("healing", 0)) == int(base_cure.get("healing", 0)) + 3, "Disciple of Life adds +3 HP (2 + level 1 slot) to Cure Wounds cast with a level 1 slot")

	# Upcast Cure Wounds with a level 2 slot -> +4 HP (2 + 2).
	probe_patient.current_hp = 5
	patient.current_hp = 5
	var upcast_cure := cure_spell.duplicate(true)
	upcast_cure["_selected_spell_slot_level"] = 2
	seed(888222)
	var base_upcast := CombatAction.resolve_spell(probe_cleric, probe_patient, upcast_cure.duplicate(true), true)
	seed(888222)
	var life_upcast := CombatAction.resolve_spell(cleric, patient, upcast_cure.duplicate(true), true)
	check.call(int(life_upcast.get("healing", 0)) == int(base_upcast.get("healing", 0)) + 4, "Disciple of Life adds +4 HP (2 + level 2 slot) when Cure Wounds is upcast at level 2 (base=%s life=%s)" % [str(base_upcast.get("healing")), str(life_upcast.get("healing"))])

	# Free cast (Magic Initiate Cleric free cast on Acolyte Cleric) does NOT trigger Disciple of Life!
	FeatRules.choose_origin(cleric, "magic_initiate|cleric", {"ability": "WIS", "cantrips": ["guidance", "sacred_flame"], "spells": ["cure_wounds"]})
	cleric.refresh_spell_selection_from_choices()
	check.call(cleric.has_free_spell_cast("cure_wounds"), "Cleric has an unused Magic Initiate free cast of Cure Wounds")
	var free_cure := DataLoader.get_spell("cure_wounds").duplicate(true)
	free_cure["_spell_payment_kind"] = "free_cast"
	free_cure["_spell_payment_source_id"] = str(cleric.free_spell_cast_feature("cure_wounds").get("feature_id", ""))
	probe_patient.current_hp = 10
	patient.current_hp = 10
	seed(999333)
	var base_free := CombatAction.resolve_spell(probe_cleric, probe_patient, cure_spell.duplicate(true), true)
	seed(999333)
	var life_free := CombatAction.resolve_spell(cleric, patient, free_cure, true)
	check.call(not cleric.has_free_spell_cast("cure_wounds") and int(life_free.get("healing", 0)) == int(base_free.get("healing", 0)), "Disciple of Life adds +0 HP when Cure Wounds is cast via Magic Initiate free cast without spending a spell slot (free_left=%s base=%s life=%s msg=%s)" % [str(cleric.has_free_spell_cast("cure_wounds")), str(base_free.get("healing")), str(life_free.get("healing")), str(life_free.get("message", ""))])

	# Ready release on a later turn does NOT gain Disciple of Life.
	var ready_host := SpellCastContext.new()
	ready_host.caster = cleric
	ready_host.incoming_slot_spent = true
	ready_host.ready_release_token = "held_turn_2"
	patient.current_hp = 10
	probe_patient.current_hp = 10
	seed(555444)
	var base_ready := CombatAction.resolve_spell(probe_cleric, probe_patient, cure_spell.duplicate(true), true)
	seed(555444)
	var ready_cure := CombatAction.resolve_spell(cleric, patient, DataLoader.get_spell("cure_wounds").duplicate(true), false, {}, [], 1, 5, ready_host)
	check.call(int(ready_cure.get("healing", 0)) == int(base_ready.get("healing", 0)), "Disciple of Life does not apply when a Readied spell releases on a later turn")

	# Preserve Life: 5 * Cleric level, Bloodied cap, downed revival, exclusions, Holy Symbol & Channel Divinity checks.
	var pl_cleric := _make_character("cleric", 3, {"WIS": 16})
	if not pl_cleric.inventory.has_item("holy_symbol"):
		pl_cleric.inventory.add_item("holy_symbol")
	pl_cleric.feature_uses["cleric_channel_divinity"] = 2
	var pl_feature := pl_cleric.get_feature("life_domain_preserve_life")
	check.call(pl_feature.has("allocation") and int(SharedStepExecutor.evaluate_actor_formula(pl_feature.allocation.total_formula, pl_cleric).get("value", 0)) == 15, "Preserve Life is an allocation whose pool equals 15 at Cleric level 3")

	# Multiclass Cleric 3 / Rogue 1 still has pool 15 (Cleric level 3 * 5), not 20!
	var mc_cleric := _make_character("cleric", 3, {"WIS": 16, "DEX": 14})
	# Native leveling can't add a second class; set an explicit allocation like a loaded multiclass save.
	mc_cleric.class_levels = {"cleric": 3, "rogue": 1}
	mc_cleric.level = 4
	check.call(mc_cleric.level == 4 and mc_cleric.get_class_level("cleric") == 3 and int(SharedStepExecutor.evaluate_actor_formula(pl_feature.allocation.total_formula, mc_cleric).get("value", 0)) == 15, "Multiclass Cleric 3 / Rogue 1 Preserve Life pool scales by Cleric level (15), not character level (20)")

	var downed_ally := _make_character("rogue", 3)
	downed_ally.max_hp = 20
	downed_ally.current_hp = 0
	downed_ally.is_alive = false
	downed_ally.death_save_failures = 2

	var bloodied_ally := _make_character("fighter", 3)
	bloodied_ally.max_hp = 22
	bloodied_ally.current_hp = 6 # half max = 11 -> cap 5

	var healthy_ally := _make_character("wizard", 3)
	healthy_ally.max_hp = 20
	healthy_ally.current_hp = 12 # > 10 -> ineligible

	var undead_ally := _make_character("fighter", 3)
	undead_ally.creature_type = "undead"
	undead_ally.max_hp = 20
	undead_ally.current_hp = 2

	var far_ally := _make_character("bard", 3)
	far_ally.max_hp = 20
	far_ally.current_hp = 2

	var entities := [
		{"character": pl_cleric, "hex_position": Vector2i(0, 0)},
		{"character": downed_ally, "hex_position": Vector2i(1, 0)},
		{"character": bloodied_ally, "hex_position": Vector2i(0, 2)},
		{"character": healthy_ally, "hex_position": Vector2i(1, 1)},
		{"character": undead_ally, "hex_position": Vector2i(0, 1)},
		{"character": far_ally, "hex_position": Vector2i(7, 0)},
	]
	pl_cleric.max_hp = 24
	pl_cleric.current_hp = 20 # healthy self
	var live := entities.map(func(e): return e.character)
	var engine := PartyAllocationRules.new()
	var request := engine.begin(pl_cleric, "life_domain_preserve_life", "", CombatTurnBudget.new(), live, entities)
	var cand_ids: Array = request.get("recipient_ids", [])
	check.call(cand_ids.size() == 2 and downed_ally.character_id in cand_ids and bloodied_ally.character_id in cand_ids and int(request.caps.get(downed_ally.character_id, 0)) == 10 and int(request.caps.get(bloodied_ally.character_id, 0)) == 5, "Preserve Life offers the downed ally and the Bloodied ally within 30 ft, capped at half max HP, excluding healthy, Undead and far targets (request=%s)" % str(request))

	# Over-cap allocation is rejected without spending Channel Divinity.
	var over_cap := engine.settle(str(request.request_id), pl_cleric, [{"recipient_id": downed_ally.character_id, "amount": 11}], live)
	check.call(not bool(over_cap.get("success", false)) and int(pl_cleric.feature_uses.get("cleric_channel_divinity", 0)) == 2 and downed_ally.current_hp == 0, "Preserve Life rejects allocation above half max HP without spending Channel Divinity")

	# Valid split allocation revives the downed ally and spends 1 Channel Divinity.
	request = engine.begin(pl_cleric, "life_domain_preserve_life", "", CombatTurnBudget.new(), live, entities)
	var ok_pl := engine.settle(str(request.request_id), pl_cleric, [{"recipient_id": downed_ally.character_id, "amount": 10}, {"recipient_id": bloodied_ally.character_id, "amount": 5}], live)
	check.call(bool(ok_pl.get("success", false)) and downed_ally.current_hp == 10 and downed_ally.is_alive and not downed_ally.has_condition("unconscious") and downed_ally.death_save_failures == 0 and bloodied_ally.current_hp == 11 and int(pl_cleric.feature_uses.get("cleric_channel_divinity", 0)) == 1, "Preserve Life restores split HP up to half max HP, revives a 0-HP ally, and spends 1 Channel Divinity (res=%s)" % str(ok_pl))

	# Missing Holy Symbol blocks Preserve Life.
	for symbol in ["holy_symbol", "amulet", "emblem", "reliquary"]:
		while pl_cleric.inventory.has_item(symbol):
			pl_cleric.inventory.remove_item(symbol)
	check.call(not bool(ClassFeature.availability(pl_cleric, pl_feature, CombatTurnBudget.new()).get("available", true)), "Preserve Life requires a Holy Symbol in inventory")


static func _hunter_rules(check: Callable) -> void:
	var ranger := _make_character("ranger", 3, {"DEX": 16, "WIS": 14})
	check.call(ranger.subclass_id == "hunter", "Ranger auto-selects hunter at level 3")
	check.call("hunter_hunters_prey" in ClassProgression.pending_feature_choices(ranger), "Level 3 Hunter starts with Hunter's Prey pending choice")

	# Hunter's Lore: mark, move mark, concentration loss, and non-owner isolation.
	var troll_a := {
		"id": "mob_a",
		"name": "Ashen Troll",
		"current_hp": 40,
		"max_hp": 40,
		"is_alive": true,
		"conditions": {},
		"damage_immunities": ["poison"],
		"condition_immunities": ["poisoned"],
		"damage_resistances": ["cold"],
		"damage_vulnerabilities": ["fire"],
	}
	var golem_b := {
		"id": "mob_b",
		"name": "Clay Sentinel",
		"current_hp": 35,
		"max_hp": 35,
		"is_alive": true,
		"conditions": {},
		"damage_immunities": ["acid", "psychic"],
		"condition_immunities": ["charmed", "frightened"],
		"damage_resistances": [],
		"damage_vulnerabilities": [],
	}
	check.call(not bool(CombatAction.revealed_target_traits(ranger, troll_a).get("known", true)), "Hunter's Lore is unknown before Hunter's Mark is applied")
	var mark_a := HuntersMarkChecks.mark(ranger, troll_a)
	var lore_a := CombatAction.revealed_target_traits(ranger, troll_a)
	check.call(bool(mark_a.get("success", false)) and bool(lore_a.get("known", false)) and lore_a.get("damage_immunities", []) == ["poison"] and lore_a.get("condition_immunities", []) == ["poisoned"] and lore_a.get("damage_resistances", []) == ["cold"] and lore_a.get("damage_vulnerabilities", []) == ["fire"], "Hunter's Lore reveals exact immunities, resistances, and vulnerabilities when the real Hunter's Mark marks a target (%s)" % str(mark_a.get("message", "")))

	var other_ranger := _make_character("ranger", 3)
	check.call(not bool(CombatAction.revealed_target_traits(other_ranger, troll_a).get("known", true)), "Another Hunter cannot read Hunter's Lore from a different Ranger's mark")

	troll_a["current_hp"] = 0
	var mark_b := SpellRetargetRules.move(ranger, golem_b, [troll_a, golem_b])
	check.call(bool(mark_b.get("success", false)) and str(mark_b.get("message", "")).contains("Hunter's Lore") and not bool(CombatAction.revealed_target_traits(ranger, troll_a).get("known", true)) and not troll_a.get("conditions", {}).has("hunters_mark") and bool(CombatAction.revealed_target_traits(ranger, golem_b).get("known", false)), "Moving Hunter's Mark immediately ends Hunter's Lore on the previous target and reveals the new target")

	SpellEffects.end_concentration(ranger, [troll_a, golem_b])
	check.call(not bool(CombatAction.revealed_target_traits(ranger, golem_b).get("known", true)) and not CombatAction.has_condition(golem_b, "hunters_mark"), "Ending Concentration on Hunter's Mark immediately ends Hunter's Lore visibility and the mark")

	# Hunter's Prey: Colossus Slayer pre-hit missing HP check, weapon damage type, once per turn, OA reset, and rest swap.
	check.call(ClassProgression.choose_feature_option(ranger, "hunter_hunters_prey", "colossus_slayer"), "Hunter chooses Colossus Slayer for Hunter's Prey")
	check.call(not bool(ClassProgression.can_replace_feature_option(ranger, "hunter_hunters_prey", "colossus_slayer", "horde_breaker").get("allowed", true)), "Hunter's Prey cannot be swapped before finishing a Short or Long Rest")

	CombatAction.advance_combat_turn(ranger, 1)
	var longbow := DataLoader.get_item("longbow").duplicate(true)
	longbow.erase("ammunition_kind") # CXM-23: this checks damage math, not ammunition; spending is covered by cxm23_checks.
	var full_ogre := {"id": "ogre_1", "name": "Ogre", "current_hp": 120, "max_hp": 120, "armor_class": 5, "is_alive": true, "conditions": {}}
	seed(12345)
	var first_hit := CombatAction.resolve_weapon_attack(ranger, full_ogre, longbow)
	check.call(bool(first_hit.get("hit", false)) and int(full_ogre.get("current_hp", 120)) < 120 and not bool(first_hit.get("target_missing_hp_before_hit", true)), "Weapon hit against full-HP target records target_missing_hp_before_hit = false even after dealing base damage")
	var first_riders := CombatAction.resolve_weapon_damage_riders(ranger, full_ogre, {}, longbow, bool(first_hit.get("crit", false)), true, first_hit)
	check.call(first_riders.is_empty(), "Colossus Slayer does not trigger on a target that had full HP before the hit")

	# Second hit on the now-wounded Ogre triggers 1d8 piercing (weapon's damage type), and a third hit on the same turn does not.
	var second_hit := CombatAction.resolve_weapon_attack(ranger, full_ogre, longbow)
	var second_riders := CombatAction.resolve_weapon_damage_riders(ranger, full_ogre, {}, longbow, bool(second_hit.get("crit", false)), true, second_hit)
	check.call(second_riders.size() == 1 and str(second_riders[0].get("damage_type", "")) == "piercing" and int(second_riders[0].get("damage", 0)) >= 1, "Colossus Slayer triggers on a wounded target and uses the weapon's damage type (piercing)")

	var third_hit := CombatAction.resolve_weapon_attack(ranger, full_ogre, longbow)
	var third_riders := CombatAction.resolve_weapon_damage_riders(ranger, full_ogre, {}, longbow, bool(third_hit.get("crit", false)), true, third_hit)
	check.call(third_riders.is_empty(), "Colossus Slayer triggers at most once per turn")

	# Advancing to a monster's turn allows Colossus Slayer on an Opportunity Attack during that turn.
	CombatAction.advance_combat_turn(null, 1)
	var scimitar := DataLoader.get_item("scimitar").duplicate(true)
	scimitar["opportunity_attack"] = true
	var oa_hit := CombatAction.resolve_weapon_attack(ranger, full_ogre, scimitar)
	var oa_riders := CombatAction.resolve_weapon_damage_riders(ranger, full_ogre, {}, scimitar, bool(oa_hit.get("crit", false)), true, oa_hit)
	check.call(oa_riders.size() == 1 and str(oa_riders[0].get("damage_type", "")) == "slashing", "Colossus Slayer resets on another combatant's turn and matches slashing weapon damage on an Opportunity Attack (hit=%s riders=%s ogre_hp=%s)" % [str(oa_hit.get("hit")), str(oa_riders), str(full_ogre.get("current_hp"))])

	# Short Rest unlocks 1 swap, blocked during COMBAT, allowed outside COMBAT, and consumed on use.
	ranger.short_rest()
	var prev_state := GameManager.current_state
	GameManager.current_state = GameManager.GameState.COMBAT
	check.call(not bool(ClassProgression.can_replace_feature_option(ranger, "hunter_hunters_prey", "colossus_slayer", "horde_breaker").get("allowed", true)), "Hunter's Prey swap is refused while in COMBAT")
	GameManager.current_state = GameManager.GameState.DUNGEON
	check.call(ClassProgression.replace_feature_option(ranger, "hunter_hunters_prey", "colossus_slayer", "horde_breaker") and ranger.feature_choices.get("hunter_hunters_prey", []) == ["horde_breaker"], "Finishing a Short Rest allows swapping Colossus Slayer to Horde Breaker")
	check.call(not bool(ClassProgression.can_replace_feature_option(ranger, "hunter_hunters_prey", "horde_breaker", "colossus_slayer").get("allowed", true)), "Swapping Hunter's Prey consumes the rest-replacement allowance until another rest finishes")
	ranger.long_rest(true)
	check.call(ClassProgression.replace_feature_option(ranger, "hunter_hunters_prey", "horde_breaker", "colossus_slayer"), "Finishing a Long Rest grants a new Hunter's Prey replacement")
	GameManager.current_state = prev_state

	# CombatActionHistory per-turn attacked target tracking for Horde Breaker.
	var history := CombatActionHistory.new()
	history.begin_turn(ranger, 1)
	check.call(not history.attacked_this_turn(ranger, full_ogre), "CombatActionHistory starts turn with no attacked targets")
	history.record_attack(ranger, full_ogre)
	check.call(history.attacked_this_turn(ranger, full_ogre) and not history.attacked_this_turn(ranger, golem_b), "CombatActionHistory records exact attacked target on the actor's turn")
	history.begin_turn(ranger, 2)
	check.call(not history.attacked_this_turn(ranger, full_ogre), "CombatActionHistory clears per-turn attacked targets when the actor starts a new turn")


static func _thief_rules(check: Callable) -> void:
	var rogue := _make_character("rogue", 3, {"STR": 10, "DEX": 18})
	check.call(rogue.subclass_id == "thief" and rogue.has_feature("thief_fast_hands") and rogue.has_feature("thief_second_story_work"), "Rogue auto-selects thief at level 3 and unlocks Fast Hands and Second-Story Work")

	# Second-Story Work: Climb speed == Walk speed, dynamic updates, zero-speed conditions, and DEX jump math.
	check.call(rogue.movement_speed_feet("walk") == 30 and rogue.movement_speed_feet("climb") == 30, "Second-Story Work grants a Climb Speed equal to walking Speed (30 ft)")
	rogue.add_modifier("stat", "speed", 2, -1) # +10 ft walk speed -> 40 ft climb speed
	check.call(rogue.movement_speed_feet("walk") == 40 and rogue.movement_speed_feet("climb") == 40, "Second-Story Work Climb Speed dynamically tracks walking Speed changes")
	rogue.modifiers.clear()
	rogue.add_condition("grappled", 1)
	check.call(rogue.movement_speed_feet("climb") == 0 and rogue.long_jump_feet(true) == 0 and rogue.high_jump_feet(true) == 0, "Grappled (Speed 0) reduces Second-Story Work Climb Speed and jump distances to 0")
	rogue.remove_condition("grappled")
	check.call(rogue.jump_ability() == "DEX" and rogue.long_jump_feet(true) == rogue.ability_scores.get_score("DEX") and rogue.long_jump_feet(false) == rogue.ability_scores.get_score("DEX") / 2 and rogue.high_jump_feet(true) == 7 and rogue.high_jump_feet(false) == 3, "Second-Story Work calculates running and standing Long/High Jump distances using DEX (ability=%s long=%d/%d high=%d/%d)" % [rogue.jump_ability(), rogue.long_jump_feet(true), rogue.long_jump_feet(false), rogue.high_jump_feet(true), rogue.high_jump_feet(false)])

	# Local room walls: Second-Story Work's Climb Speed lets the Thief climb over a 5 ft wall;
	# a character with no Climb Speed is refused the climb mode.
	var climb_room := {
		"id": "fixture:thief_wall",
		"cells": [[0, 0], [1, 0], [2, 0]],
		"walls": [[1, 0]],
		"wall_details": [{"position": [1, 0], "height_feet": 5}],
		"party_positions": {rogue.character_id: [0, 0]},
		"objects": [],
	}
	var non_climber := _make_character("fighter", 3, {"STR": 14, "DEX": 14})
	climb_room["party_positions"][non_climber.character_id] = [0, 0]
	var climb_grid := _road_grid([Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0)])
	var thief_climb := LocalRoomRules.move(climb_room, rogue, Vector2i(2, 0), climb_grid, "climb", [rogue, non_climber])
	var fighter_climb := LocalRoomRules.move(climb_room, non_climber, Vector2i(2, 0), climb_grid, "climb", [rogue, non_climber])
	climb_grid.free()
	check.call(bool(thief_climb.get("success", false)) and not bool(fighter_climb.get("success", false)), "Thief Second-Story Work climbs over a room wall while a character without Climb Speed cannot (thief=%s fighter=%s)" % [str(thief_climb.get("message", thief_climb.get("movement_cost_feet", ""))), str(fighter_climb.get("message", ""))])

	# Fast Hands Bonus Action magic item command validation (Thief allowed, non-Thief rejected).
	rogue.inventory.add_item("wand_of_magic_missiles")
	var wand_id := _last_instance_id(rogue)
	rogue.inventory.equip_instance(Inventory.Slot.HANDS, wand_id)
	var bonus_cmd := CombatCommand.from_hud_for_character("activate_magic_item", {"instance_id": wand_id, "charges": 2, "cost": "bonus_action"}, rogue)
	check.call(bonus_cmd != null and str(bonus_cmd.payload.get("cost", "")) == "bonus_action" and str(bonus_cmd.payload.get("spell", {}).get("casting_time", "")) == "bonus_action", "Thief Fast Hands validates Bonus Action Wand of Magic Missiles activation")
	var utilize_cmd := CombatCommand.from_hud_for_character("ordinary_action", {"action": "utilize", "cost": "bonus_action"}, rogue)
	check.call(utilize_cmd != null and OrdinaryActionRules.substitute_utilize_operations(rogue, "bonus_action").is_empty() and not OrdinaryActionRules.cost_allowed(rogue, "dash", "bonus_action"), "Thief Fast Hands allows any Utilize operation as a Bonus Action, but not Dash")

	non_climber.inventory.add_item("wand_of_magic_missiles")
	var fighter_wand_id := _last_instance_id(non_climber)
	non_climber.inventory.equip_instance(Inventory.Slot.HANDS, fighter_wand_id)
	var rejected_bonus_cmd := CombatCommand.from_hud_for_character("activate_magic_item", {"instance_id": fighter_wand_id, "charges": 1, "cost": "bonus_action"}, non_climber)
	var allowed_magic_cmd := CombatCommand.from_hud_for_character("activate_magic_item", {"instance_id": fighter_wand_id, "charges": 1}, non_climber)
	check.call(rejected_bonus_cmd == null and allowed_magic_cmd != null, "Non-Thief cannot forge Bonus Action magic item activation, while normal Magic action activation still succeeds")

	# Any item whose definition declares `activation` is usable, not just the Wand.
	DataLoader.items["fixture:shatter_rod"] = {"id": "fixture:shatter_rod", "name": "Fixture Shatter Rod", "type": "wand", "magical": true, "maximum_charges": 5, "activation": {"action_cost": "magic_action", "spell_id": "shatter", "minimum_charges": 2, "maximum_charges": 3}, "value": 0}
	var rod_user := _make_character("fighter", 3)
	rod_user.inventory.add_item("fixture:shatter_rod")
	var rod_id := _last_instance_id(rod_user)
	var rod_record := rod_user.inventory.get_instance(rod_id)
	rod_record["state"] = {"charges": 5}
	rod_user.inventory.update_instance(rod_record)
	var unheld_cmd := CombatCommand.from_hud_for_character("activate_magic_item", {"instance_id": rod_id, "charges": 2}, rod_user)
	rod_user.inventory.equip_instance(Inventory.Slot.HANDS, rod_id)
	var rod_cmd := CombatCommand.from_hud_for_character("activate_magic_item", {"instance_id": rod_id, "charges": 3}, rod_user)
	var under_min := CombatCommand.from_hud_for_character("activate_magic_item", {"instance_id": rod_id, "charges": 1}, rod_user)
	check.call(unheld_cmd == null and under_min == null and rod_cmd != null and str(rod_cmd.payload.spell.get("id", "")) == "shatter" and int(rod_cmd.payload.spell.get("_selected_spell_slot_level", 0)) == 3, "A non-Wand item's data activation casts its declared spell, upcast one level per charge above the minimum, only while held")
	DataLoader.items.erase("fixture:shatter_rod")

	# Search, Help (every form) and Ready accept action_cost_substitution.
	var quick := _make_character("fighter", 3)
	quick.features.append({"id": "fixture:quick_hands", "type": "passive", "effects": [{"type": "action_cost_substitution", "cost": "bonus_action", "actions": ["search", "help", "ready"]}]})
	var subst_error := OrdinaryActionRules.substitution_error({"type": "action_cost_substitution", "cost": "bonus_action", "actions": ["search", "help", "ready"]})
	var all_forms := ["search", "ready", "help_check", "help_attack", "stabilize"].all(func(a): return OrdinaryActionRules.cost_allowed(quick, a, "bonus_action"))
	var search_cmd := CombatCommand.from_hud_for_character("ordinary_action", {"action": "search", "cost": "bonus_action"}, quick)
	var dash_cmd := CombatCommand.from_hud_for_character("ordinary_action", {"action": "dash", "cost": "bonus_action"}, quick)
	check.call(subst_error.is_empty() and all_forms and search_cmd != null and str(search_cmd.payload.get("cost", "")) == "bonus_action" and dash_cmd == null, "Search, Help and Ready can be declared at a substituted cost; unlisted Dash still cannot")

	# A feature whose resource_id names itself (or a loop) reads its own uses instead of recursing forever.
	var looped := _make_character("fighter", 3)
	looped.features.append({"id": "fixture:self_pool", "type": "active", "resource_id": "fixture:self_pool", "uses": 2})
	looped.features.append({"id": "fixture:loop_a", "type": "active", "resource_id": "fixture:loop_b", "uses": 4})
	looped.features.append({"id": "fixture:loop_b", "type": "active", "resource_id": "fixture:loop_a", "uses": 3})
	check.call(looped.get_feature_max_uses("fixture:self_pool") == 2 and looped.get_feature_max_uses("fixture:loop_a") == 3, "Self-referencing or looping feature resources resolve without infinite recursion")


static func _persistence_and_tamper_preflight(check: Callable) -> void:
	# Legacy level 3+ saves with empty subclass_id remain valid for Cleric, Ranger, and Rogue.
	for cls in ["cleric", "ranger", "rogue"]:
		var legacy := _make_character(cls, 3)
		var legacy_dto := legacy.to_dict()
		legacy_dto["subclass_id"] = ""
		legacy_dto["feature_choices"].erase("hunter_hunters_prey")
		for k in legacy_dto.get("feature_uses", {}).keys():
			if str(k).begins_with(ClassProgression.FEATURE_CHOICE_SWAP_PREFIX):
				legacy_dto["feature_uses"].erase(k)
		check.call(ClassProgression.saved_choices_error(legacy_dto).is_empty(), "Legacy level 3 %s DTO with empty subclass_id passes saved_choices_error" % cls)
		var reloaded_legacy := _reload(legacy_dto)
		check.call(reloaded_legacy.subclass_id == "", "Legacy level 3 %s reloads without forcing a subclass migration" % cls)

	# Full round-trip preserves spent Channel Divinity, chosen Hunter's Prey, and rest-swap token without replay.
	var hunter := _make_character("ranger", 4)
	ClassProgression.choose_feature_option(hunter, "hunter_hunters_prey", "horde_breaker")
	hunter.short_rest()
	var hunter_dto := hunter.to_dict()
	check.call(ClassProgression.saved_choices_error(hunter_dto).is_empty(), "Saved Hunter with Horde Breaker and rest-swap token passes preflight")
	var hunter_reloaded := _reload(hunter_dto)
	check.call(hunter_reloaded.subclass_id == "hunter" and hunter_reloaded.feature_choices.get("hunter_hunters_prey", []) == ["horde_breaker"] and int(hunter_reloaded.feature_uses.get(ClassProgression.feature_choice_swap_key("hunter_hunters_prey"), 0)) == 1, "Reloaded Hunter preserves Horde Breaker selection and rest-swap allowance")

	var cleric := _make_character("cleric", 5)
	cleric.feature_uses["cleric_channel_divinity"] = 0
	var cleric_reloaded := _reload(cleric.to_dict())
	check.call(cleric_reloaded.subclass_id == "life_domain" and "revivify" in cleric_reloaded.known_spells and int(cleric_reloaded.feature_uses.get("cleric_channel_divinity", -1)) == 0, "Reloaded Life Cleric preserves domain spells and spent Channel Divinity without refilling")

	# Tampered DTOs fail preflight.
	var wrong_class := _make_character("rogue", 3).to_dict()
	wrong_class["subclass_id"] = "life_domain"
	check.call(not ClassProgression.saved_choices_error(wrong_class).is_empty(), "Tampered DTO with another class's subclass fails preflight")

	var underleveled := _make_character("ranger", 2).to_dict()
	underleveled["subclass_id"] = "hunter"
	check.call(not ClassProgression.saved_choices_error(underleveled).is_empty(), "Tampered level-2 Ranger DTO with hunter subclass fails preflight")

	var bad_prey := hunter.to_dict()
	bad_prey["feature_choices"]["hunter_hunters_prey"] = ["giant_killer"]
	check.call(not ClassProgression.saved_choices_error(bad_prey).is_empty(), "Tampered DTO with unknown Hunter's Prey option fails preflight")

	var bad_swap_count := hunter.to_dict()
	bad_swap_count["feature_uses"][ClassProgression.feature_choice_swap_key("hunter_hunters_prey")] = 2
	check.call(not ClassProgression.saved_choices_error(bad_swap_count).is_empty(), "Tampered DTO with rest-swap token > 1 fails preflight")

	var unearned_swap := _make_character("ranger", 2).to_dict()
	unearned_swap["feature_uses"][ClassProgression.feature_choice_swap_key("hunter_hunters_prey")] = 1
	check.call(not ClassProgression.saved_choices_error(unearned_swap).is_empty(), "Tampered level-2 Ranger DTO with unearned rest-swap token fails preflight")

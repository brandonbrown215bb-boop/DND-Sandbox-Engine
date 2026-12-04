class_name QuickWinsChecks
extends RefCounted

static func load_fixtures() -> void:
	Batch051Checks.load_fixtures()
	DataLoader._load_json_file("res://data/fixtures/quick_wins/items.json", "item")
	DataLoader._load_json_file("res://data/fixtures/quick_wins/feats.json", "feat")
	DataLoader._load_json_file("res://data/fixtures/quick_wins/spells.json", "spell")
	DataLoader._load_json_file("res://data/fixtures/batch_cxm_08/items.json", "item")

static func target() -> Dictionary:
	return {"id":"quick_target", "name":"Quick target", "current_hp":200, "max_hp":200, "is_alive":true, "armor_class":-100, "conditions":{}, "ability_scores":{"DEX":10}}

static func run(check: Callable) -> void:
	load_fixtures()
	check.call(DataLoader.get_load_errors().is_empty(), "Quick wins fixtures load through production validation: %s" % str(DataLoader.get_load_errors()))
	_generation(check)
	_feats(check)
	_ranges(check)
	_budget(check)
	_armor(check)
	_carrying(check)

static func _carrying(check: Callable) -> void:
	var carrier := Character.new()
	carrier.character_id = "cxm08_carrier"
	carrier.ability_scores.strength = 10
	var case_id := Batch041Checks.add_copy(carrier, "fixture:carry_case")
	var ballast := Batch041Checks.add_copy(carrier, "fixture:carry_ballast")
	var shield := Batch041Checks.add_copy(carrier, "fixture:carry_shield")
	carrier.inventory.equip_instance(Inventory.Slot.SHIELD, shield)
	var at_limit := CarryingRules.inventory_load(carrier)
	var stowed := ContainerRules.put(carrier.inventory, case_id, ballast, "main")
	check.call(stowed.success and at_limit == {"known_lb": 150.0, "unknown": 0} and CarryingRules.inventory_load(carrier) == at_limit and carrier.get_speed() == 6, "CXM-08 worn, carried and stowed copies count once, with full Speed at the carry limit")
	var giver := Character.new()
	giver.character_id = "cxm08_giver"
	var gift := Batch041Checks.add_copy(giver, "fixture:carry_case")
	var transfer := LocalRoomRules.transfer({"party_positions": {giver.character_id: [0, 0], carrier.character_id: [1, 0]}}, giver, carrier, gift)
	check.call(not transfer.success and not giver.inventory.get_instance(gift).is_empty() and carrier.inventory.get_instance(gift).is_empty(), "CXM-08 overweight room transfer leaves the exact gift with the giver")
	var pulley := Batch041Checks.add_copy(carrier, "fixture:carry_pulley")
	carrier.set_movement_speed_feet("swim", 20)
	check.call(carrier.get_speed() == 1 and carrier.movement_speed_feet("swim") == 5, "CXM-08 an already-owned overweight load caps walking and swimming at 5 feet")
	carrier.add_condition("enlarge", 2)
	check.call(CarryingRules.limits(carrier) == {"carry_lb": 300.0, "handle_lb": 600.0} and carrier.get_speed() == 6, "CXM-08 live size changes raise capacity without changing the carried copies")
	carrier.remove_condition("enlarge")
	var heavy := {"weight_lb": 450, "kind": "loose", "contents": []}
	var bare_lift := CarryingRules.handling(carrier, heavy, "lift")
	var hoist := CarryingRules.handling(carrier, heavy, "lift", pulley)
	check.call(not str(bare_lift.error).is_empty() and str(hoist.error).is_empty() and hoist.speed_feet == 5 and not CarryingRules.handling(carrier, heavy, "push", pulley).error.is_empty(), "CXM-08 the exact owned pulley multiplies lifting only, with the over-carry 5-foot cap")
	var removed := carrier.inventory.take_instance(pulley)
	check.call(not removed.is_empty() and carrier.get_speed() == 6 and not CarryingRules.handling(carrier, heavy, "lift", pulley).error.is_empty(), "CXM-08 unloading restores Speed and a removed tool cannot hoist")
	var unknown_item := Batch041Checks.add_copy(carrier, "fixture:carry_unknown")
	var legacy_copy := carrier.inventory.get_instance(unknown_item)
	legacy_copy.state.physical = {"room_id": "old_room", "object_id": "placed:" + unknown_item, "weight_lb": 1.0, "size": "Tiny", "material": "mixed"}
	carrier.inventory.update_instance(legacy_copy)
	var full_push := CarryingRules.handling(carrier, {"weight_lb": 300}, "push")
	check.call(CarryingRules.inventory_load(carrier) == {"known_lb": 150.0, "unknown": 1} and full_push.error.is_empty() and full_push.speed_feet == 5 and not CarryingRules.handling(carrier, {}, "drag").error.is_empty(), "CXM-08 a legacy stamped copy stays unmeasured, a measured load can be pushed at the exact limit, and an unmeasured target refuses")
	var beast := {"id": "fixture:carry_beast", "name": "Pack Beast", "hit_points": 11, "armor_class": 10, "speed": 8, "attacks": [], "ai_behavior": "aggressive", "size": "medium", "ability_scores": {"STR": 14}, "carrying_size_offset": 1}
	var valid_beast := DataLoader._validate_content(beast, "monster", "fixture")
	DataLoader.monsters["fixture:carry_beast"] = beast
	var spawned_limits := CarryingRules.limits({"monster_id": "fixture:carry_beast", "size": "medium", "ability_scores": {"STR": 14}})
	DataLoader.monsters.erase("fixture:carry_beast")
	check.call(valid_beast and CarryingRules.limits(beast) == {"carry_lb": 420.0, "handle_lb": 840.0} and spawned_limits == {"carry_lb": 420.0, "handle_lb": 840.0} and PhysicalFactsRules.get_size(beast) == "medium", "CXM-08 a creature's capacity size offset validates and applies on raw and spawned records while leaving its actual footprint unchanged")
	var broken_chest := {"id": "broken_chest", "kind": "container", "fixed": false, "hp": 0, "weight_lb": 25.0, "size": "small", "contents": []}
	var spilled_pack := {"id": "spilled_pack", "kind": "container", "fixed": false, "hp": 1, "copy_destroyed": true, "weight_lb": 5.0, "size": "small", "contents": []}
	check.call(not LocalRoomRules.movable_load(broken_chest) and not LocalRoomRules.movable_load(spilled_pack) and not CarryingRules.handling(carrier, broken_chest, "drag").error.is_empty(), "CXM-08 destroyed containers and spilled copy remnants cannot be moved as intact loads")
	var druid := Character.new()
	druid.character_id = "cxm08_druid"
	druid.class_id = "druid"
	druid.level = 2
	druid.features.append({"id": "druid_wild_shape", "name": "Wild Shape", "resource_id": "druid_wild_shape_uses"})
	DruidRules.learn_form(druid, "wolf")
	druid.feature_uses["druid_wild_shape_uses"] = 1
	Batch041Checks.add_copy(druid, "fixture:carry_ballast")
	var shaped := DruidRules.transform(druid, "wolf")
	var merged_load := CarryingRules.inventory_load(druid)
	var wolf_speed := druid.get_speed()
	Batch041Checks.add_copy(druid, "fixture:carry_ballast")
	Batch041Checks.add_copy(druid, "fixture:carry_ballast")
	check.call(shaped.get("success", false) and merged_load == {"known_lb": 0.0, "unknown": 0} and wolf_speed > 1 and CarryingRules.inventory_load(druid) == {"known_lb": 280.0, "unknown": 0} and druid.get_speed() == 1, "CXM-08 pre-Wild Shape gear merges, while items acquired in beast form count against beast capacity and Speed")

static func _generation(check: Callable) -> void:
	var rolled := AbilityScores.roll_generation(123456)
	check.call(rolled == AbilityScores.roll_generation(123456) and rolled.all(func(v): return v >= 3 and v <= 18), "S242 seeded 4d6-drop-lowest is repeatable and bounded")
	var assignments := ["CHA","WIS","INT","CON","DEX","STR"]
	var receipt := {"method":"random_4d6", "seed":123456, "results":rolled, "assigned_abilities":assignments}
	var dto := {"creation_choices":{"ability_generation":receipt}}
	check.call(AbilityScores.saved_generation_error(JSON.parse_string(JSON.stringify(dto))).is_empty() and AbilityScores.assign_generation(rolled, assignments).scores.STR == rolled[5], "S242 assignment and generation receipt survive JSON without rerolling")
	var actor := Batch051Checks.fresh("quick_generation_roundtrip")
	var plain_results: Array = []
	plain_results.append_array(rolled)
	actor.creation_choices["ability_generation"] = {"method":"random_4d6", "seed":123456, "results":plain_results, "assigned_abilities":assignments.duplicate()}
	var restored := Character.new()
	restored.from_dict(JSON.parse_string(JSON.stringify(actor.to_dict())))
	check.call(restored.creation_choices == actor.creation_choices, "S242 restores integer generation metadata and equal creation choices without rerolling")
	receipt.results[0] += 1
	check.call(not AbilityScores.saved_generation_error(dto).is_empty(), "S242 altered seeded rolls are refused")
	receipt.results = AbilityScores.roll_generation(123456)
	receipt.assigned_abilities[0] = "STR"
	check.call(not AbilityScores.saved_generation_error(dto).is_empty(), "S242 duplicate score assignments are refused")

static func _feats(check: Callable) -> void:
	var c := Batch051Checks.fresh("quick_feats")
	check.call("fixture:distinct_origin|arcane" in FeatRules.options(c, "origin") and FeatRules.choose_origin(c, "fixture:distinct_origin|arcane").success, "S233 parameterized Origin feats are offered and acquired")
	while c.level < 4: c.level_up()
	check.call(FeatRules.choose_level_feat(c, "fixture:distinct_origin|divine").success and "fixture:distinct_origin|arcane" not in FeatRules.options(c, "") and "fixture:distinct_origin|primal" in FeatRules.options(c, ""), "S233 repeats permit different parameters and exclude the Origin choice")
	var dto: Dictionary = JSON.parse_string(JSON.stringify(c.to_dict()))
	check.call(ClassProgression.saved_choices_error(dto).is_empty(), "S233 distinct repeats pass saved choice validation")
	for key in dto.feature_choices:
		if dto.feature_choices[key] == ["feat:fixture:distinct_origin|divine"]: dto.feature_choices[key] = ["feat:fixture:distinct_origin|arcane"]
	check.call(not FeatRules.saved_error(dto).is_empty(), "S233 save validation rejects repeated parameter across Origin and improvement")
	check.call(FeatRules.eligibility_error(c, "fixture:trained_feat", "").is_empty(), "S233 class level and named class feature qualify together")
	var gated := Batch051Checks.fresh("quick_gate")
	check.call(not FeatRules.eligibility_error(gated, "fixture:trained_feat", "").is_empty(), "S233 total level cannot substitute for required class levels")
	FeatRules.choose_origin(gated, Batch051Checks.VIGIL)
	while gated.level < 4: gated.level_up()
	check.call(FeatRules.choose_level_feat(gated, "fixture:watch_feat").success and FeatRules.saved_error(gated.to_dict()).is_empty(), "S233 named feature from an owned feat qualifies live and after save")
	var spoof := gated.to_dict()
	spoof.origin_feat = ""
	spoof["features"] = [{"id":Batch051Checks.WATCH}]
	check.call(not FeatRules.saved_error(spoof).is_empty(), "S233 arbitrary saved feature claims cannot satisfy prerequisites")
	check.call(not FeatRules.choose_level_feat(gated, "").success and not FeatRules.choose_level_feat(gated, "|arcane").success, "S233 malformed selections refuse without crashing")

static func _ranges(check: Callable) -> void:
	var c := Batch051Checks.fresh("quick_ranges")
	c.ability_scores.dexterity = 13
	var bow := DataLoader.get_item("fixture:banded_bow")
	bow.attack_distance = 5
	var long_hit := CombatAction.resolve_weapon_attack(c, target(), bow)
	check.call(CombatAction.weapon_range_hexes(bow) == 12 and bool(long_hit.activity_roll.disadvantage), "S250 authored maximum opens targeting and long range imposes Disadvantage")
	bow.attack_distance = 13
	check.call(not CombatAction.resolve_weapon_attack(c, target(), bow).get("success", true), "S250 beyond maximum refuses before rolling")
	bow.attack_distance = 4
	c.ability_scores.dexterity = 12
	var heavy := CombatAction.resolve_weapon_attack(c, target(), bow)
	check.call(bool(heavy.activity_roll.disadvantage), "S250 Heavy ranged weapon requires DEX 13")
	c.ability_scores.dexterity = 13
	var boundary := CombatAction.resolve_weapon_attack(c, target(), bow)
	check.call(not bool(boundary.activity_roll.disadvantage), "S250 normal range and Heavy threshold are inclusive")
	var thrown := DataLoader.get_item("fixture:banded_thrower")
	thrown.attack_distance = 6
	c.ability_scores.strength = 18
	c.ability_scores.dexterity = 10
	var strength_throw := CombatAction.resolve_weapon_attack(c, target(), thrown)
	c.ability_scores.strength = 10
	c.ability_scores.dexterity = 18
	var dex_throw := CombatAction.resolve_weapon_attack(c, target(), thrown)
	check.call(strength_throw.activity_roll.modifiers.map(func(m): return m.value) == dex_throw.activity_roll.modifiers.map(func(m): return m.value), "S250 thrown finesse preserves best STR or DEX selection")
	thrown.properties = ["thrown"]
	var plain_throw := CombatAction.resolve_weapon_attack(c, target(), thrown)
	check.call(plain_throw.activity_roll.modifiers[0].label == "STR", "S250 thrown weapon without finesse keeps STR even when DEX is higher")
	var melee := {"id":"fixture:heavy_melee", "name":"Heavy Melee", "type":"weapon", "properties":["heavy"], "ability":"STR", "damage":"1d6", "damage_type":"slashing", "range":1}
	c.ability_scores.strength = 12
	var weak := CombatAction.resolve_weapon_attack(c, target(), melee)
	c.ability_scores.strength = 13
	var strong := CombatAction.resolve_weapon_attack(c, target(), melee)
	check.call(weak.activity_roll.disadvantage and not strong.activity_roll.disadvantage, "S250 melee Heavy requires STR 13 independently of DEX")

static func _budget(check: Callable) -> void:
	var c := Batch051Checks.fresh("quick_budget")
	var spell := DataLoader.get_spell("fixture:budget_light")
	var victim := target()
	var first := CombatAction.resolve_spell(c, victim, spell)
	var source := str(first.get("effect_cast", {}).get("source_id", ""))
	check.call(first.get("damage", 0) == 20 and c.spell_effects.get(source, {}).get("damage_budget_total", 0) == 20, "S272 ordinary damage-only cast retains exact budget owner")
	SpellEffects.prune(c)
	var other := CombatAction.resolve_spell(c, victim, spell)
	check.call(c.spell_effects.size() == 2 and c.spell_effects[source].damage_budget_total == 20 and other.effect_cast.source_id != source, "S272 prune retains budget and same-definition casts count separately")
	var continued := spell.duplicate(true)
	continued["_effect_cast"] = first.effect_cast
	victim["damage_resistances"] = ["radiant"]
	CombatAction.resolve_spell(c, victim, continued)
	check.call(c.spell_effects[source].damage_budget_total == 30, "S272 resistance counts final damage on the exact reused source")
	victim["damage_immunities"] = ["radiant"]
	var immune := CombatAction.resolve_spell(c, victim, continued)
	check.call(immune.get("damage", -1) == 0 and c.spell_effects[source].damage_budget_total == 30, "S272 immunity contributes zero to the source budget")
	victim.erase("damage_immunities")
	var dto: Dictionary = JSON.parse_string(JSON.stringify(c.to_dict()))
	check.call(SpellEffects.saved_state_error(dto).is_empty(), "S272 partial budget is valid checkpoint state")
	var stripped := dto.duplicate(true)
	stripped.spell_effects[source].erase("source_end_rules")
	stripped.spell_effects[source].erase("damage_budget_total")
	check.call(not SpellEffects.saved_state_error(stripped).is_empty(), "S272 removing budget fields from checkpoint is refused")
	var restored := Character.new()
	restored.from_dict(dto)
	continued._effect_cast = restored.spell_effects[source]
	victim.erase("damage_resistances")
	CombatAction.resolve_spell(restored, victim, continued)
	var last := CombatAction.resolve_spell(restored, victim, continued)
	var refused := CombatAction.resolve_spell(restored, victim, continued)
	check.call(last.get("damage", 0) == 20 and not restored.spell_effects.has(source) and restored.spell_effects.size() == 1 and not refused.get("success", true), "S272 crossing 60 at 70 deals full last hit, ends only its source, and refuses stale reuse")
	var save_spell := DataLoader.get_spell("fixture:budget_light_renamed")
	var saver := target()
	saver.ability_scores.DEX = 100
	saver["damage_resistances"] = ["radiant"]
	var saved := CombatAction.resolve_spell(c, saver, save_spell)
	check.call(saved.get("saved", false) and saved.get("damage", 0) == 5 and c.spell_effects.get(str(saved.effect_cast.source_id), {}).get("damage_budget_total", 0) == 5, "S272 successful save then resistance counts five final damage")
	var ordered_target := target()
	ordered_target.conditions = {"paralyzed":1}
	var ordered := CombatAction.resolve_spell(c, ordered_target, DataLoader.get_spell("fixture:budget_ordered"))
	check.call(ordered.get("success", false) and ordered_target.current_hp == 170 and not c.spell_effects.has(str(ordered.get("effect_cast", {}).get("source_id", ""))), "S272 crossing cap preserves both damage components of the final occurrence and skips subsequent steps")
	var benefit := CombatAction.resolve_spell(c, c, DataLoader.get_spell("fixture:budget_benefit"))
	var benefit_source := str(benefit.get("effect_cast", {}).get("source_id", ""))
	check.call(c.spell_effects.get(benefit_source, {}).has("source_benefits") and SourceBenefitRules.total(c, "AC") == 2 and SpellEffects.saved_state_error(c.to_dict()).is_empty(), "S272 budget owner composes with a source benefit without blocking its payload")
	CombatAction.resolve_damage(target(), 20, "fire", {"damage_source_instance_id":benefit_source}, false, false, c)
	check.call(not c.spell_effects.has(benefit_source) and SourceBenefitRules.total(c, "AC") == 0, "S272 budget ending removes the source benefit with its counter")
	var defender := Batch051Checks.fresh("quick_counter")
	var mirror := CombatAction.resolve_spell(defender, defender, DataLoader.get_spell("fixture:budget_mirror"))
	var mirror_source := str(mirror.get("effect_cast", {}).get("source_id", ""))
	var offense := CombatAction.resolve_spell(c, defender, DataLoader.get_spell("fixture:budget_fire"))
	check.call(not defender.spell_effects.has(mirror_source) and c.spell_effects.get(str(offense.get("effect_cast", {}).get("source_id", "")), {}).get("damage_budget_total", 0) == 20, "S272 counter-damage settles its own budget independently of deferred incoming spell packets")

static func _armor(check: Callable) -> void:
	check.call(Inventory.armor_change_seconds({"type":"armor","armor_type":"light"}, true) == 60 and Inventory.armor_change_seconds({"type":"armor","armor_type":"medium"}, true) == 300 and Inventory.armor_change_seconds({"type":"armor","armor_type":"heavy"}, true) == 600 and Inventory.armor_change_seconds({"type":"armor","armor_type":"heavy"}, false) == 300, "S252 don/doff table uses campaign seconds")

	var wearer := Batch051Checks.fresh("armor_penalties")
	wearer.inventory.equip(Inventory.Slot.BODY, "chain_mail", true)
	wearer.armor_proficiencies.clear()
	wearer.ability_scores.strength = 12
	check.call(wearer.untrained_worn_armor() and wearer.armor_speed_penalty() == 2 and wearer.armor_stealth_disadvantage(), "CXM-07 untrained chain mail applies the listed worn penalties below STR 13")
	check.call(EventResolver.ability_check_roll_mode(wearer, "DEX", "Stealth", {}).disadvantage and CombatAction.save_has_disadvantage(wearer, "STR") and CombatAction.attacker_has_condition_disadvantage(wearer, "DEX"), "CXM-07 worn armor reaches checks, saves and attacks")
	var refused_cast := CombatAction.resolve_spell(wearer, target(), DataLoader.get_spell("fixture:budget_light"))
	check.call(not refused_cast.get("success", true) and refused_cast.get("refused", false), "CXM-07 untrained armor refuses a new spell before resolution")
	var original_speed := wearer.speed
	wearer.speed = 2
	wearer.set_movement_speed_feet("fly", 60)
	check.call(wearer.get_speed() == 0 and wearer.movement_speed_feet("fly") == 50, "CXM-07 Strength penalty reduces each speed independently even when walking becomes zero")
	wearer.speed = original_speed
	wearer.ability_scores.strength = 13
	wearer.armor_proficiencies.append("heavy")
	check.call(wearer.armor_speed_penalty() == 0 and not wearer.untrained_worn_armor() and wearer.armor_stealth_disadvantage(), "CXM-07 training and STR threshold clear their own penalties, not Stealth")
	wearer.inventory.unequip(Inventory.Slot.BODY)
	wearer.inventory.unequip(Inventory.Slot.WEAPON)
	wearer.inventory.unequip(Inventory.Slot.OFFHAND)
	wearer.inventory.equip(Inventory.Slot.SHIELD, "shield", true)
	var untrained_shield_ac := wearer.get_ac()
	check.call(wearer.trained_shield_bonus() == 0 and not wearer.untrained_worn_armor(), "CXM-07 untrained Shield gives no AC and does not impose armor penalties")
	wearer.armor_proficiencies.append("shields")
	wearer._recalculate_ac()
	check.call(wearer.trained_shield_bonus() == 2 and wearer.get_ac() == untrained_shield_ac + 2, "CXM-07 Shield training grants exactly one bonus to real AC")

	var invalid_item := {"id":"fixture:bad_armor", "name":"Bad armor", "type":"armor", "armor_type":"heavy", "ac":16, "strength_requirement":"13"}
	var errors_before := DataLoader._load_errors.size()
	var accepted_bad := DataLoader._validate_content(invalid_item, "item", "armor validation probe")
	DataLoader._load_errors.resize(errors_before)
	invalid_item.strength_requirement = 13
	invalid_item["stealth_disadvantage"] = "false"
	var accepted_bad_stealth := DataLoader._validate_content(invalid_item, "item", "armor validation probe")
	DataLoader._load_errors.resize(errors_before)
	invalid_item.erase("stealth_disadvantage")
	invalid_item.armor_type = "unknown"
	var accepted_bad_category := DataLoader._validate_content(invalid_item, "item", "armor validation probe")
	DataLoader._load_errors.resize(errors_before)
	check.call(not accepted_bad and not accepted_bad_stealth and not accepted_bad_category, "CXM-07 malformed armor threshold, Stealth facts and category are rejected when loaded")
	var stale := Batch051Checks.fresh("cxm07_unknown_armor")
	stale.inventory.equipped[Inventory.Slot.BODY] = "fixture:missing_armor"
	check.call(stale.untrained_worn_armor(), "CXM-07 an unknown legacy armor definition cannot silently authorize spellcasting")
	Batch070Checks.load_fixtures()
	var room_actor := Batch070Checks.actor("cxm07_armor_controls")
	var original_ac := room_actor.get_ac()
	var mage_cast := CombatAction.resolve_spell(room_actor, room_actor, DataLoader.get_spell("mage_armor"), false, {}, [], 1, 0)
	if mage_cast.get("success", false): SpellEffects.grant(room_actor, mage_cast.get("effect_cast", {}), "mage_armor", "start")
	var had_mage := SpellEffects.has_spell(room_actor, "mage_armor")
	var chain_copy := Batch041Checks.add_copy(room_actor, "chain_mail")
	var equipped := room_actor.inventory.equipment_control_equip(Inventory.Slot.BODY, chain_copy)
	check.call(equipped.success and original_ac == 13 and room_actor.get_ac() == 16 and had_mage and not SpellEffects.has_spell(room_actor, "mage_armor"), "CXM-07 actual equipment control recalculates AC and ends Mage Armor: before=%d after=%d result=%s" % [original_ac, room_actor.get_ac(), str(equipped)])
	var removed := room_actor.inventory.equipment_control_unequip(Inventory.Slot.BODY)
	check.call(removed.success and room_actor.get_ac() == 13, "CXM-07 actual armor removal restores the previous legal base: after=%d result=%s" % [room_actor.get_ac(), str(removed)])

	var swapper := Batch070Checks.actor("cxm07_swap")
	swapper.inventory.equip(Inventory.Slot.SHIELD, "shield", true)
	swapper.inventory.equip(Inventory.Slot.BODY, "chain_mail", true)
	var chain_id := swapper.inventory.equipped_instance_id(Inventory.Slot.BODY)
	var scale_id := Batch041Checks.add_copy(swapper, "scale_mail")
	var owned_before := swapper.inventory.owned_instances().map(func(r): return str(r.instance_id))
	var swap := swapper.inventory.equipment_control_equip(Inventory.Slot.BODY, scale_id)
	var owned_after := swapper.inventory.owned_instances().map(func(r): return str(r.instance_id))
	check.call(swap.success and owned_before.size() == owned_after.size() and chain_id in owned_after and scale_id in owned_after and swapper.inventory.equipped_instance_id(Inventory.Slot.BODY) == scale_id, "CXM-07 armor replacement with a worn Shield retains each exact copy once")

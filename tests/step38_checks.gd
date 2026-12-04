## Step 38 checks: CXM-45 (Store and release one exact cast / Glyph of Warding).
## Verifies declarative stored_cast preflight, atomic once-only dual payment,
## Explosive Runes & Spell Glyph immutable snapshots without premature effect,
## once-only trigger release with original DC/level/no second slot/no caster Concentration,
## duplicate/reopen refusal, >10 ft relocation ending, Dispel Magic removal,
## room checkpoint save/load round-trip (active & consumed), and ADR-0018 renamed fixture.
class_name Step38Checks
extends RefCounted

const P := "Step 38: "


static func run(_assert: Callable) -> void:
	_check_adr0018_and_policy(_assert)
	_check_preflight_and_atomic_payment(_assert)
	_check_explosive_runes_lifecycle(_assert)
	_check_spell_glyph_concentration_and_snapshot(_assert)
	_check_relocation_and_dispel(_assert)
	_check_room_checkpoint_roundtrip(_assert)
	_check_renamed_neutral_fixture(_assert)
	print("STEP38_CHECKS_COMPLETE")


static func _actor(id: String, class_id: String = "wizard", level: int = 7, int_score: int = 18) -> Character:
	var scores := AbilityScores.new()
	scores.from_dict({"STR": 10, "DEX": 14, "CON": 14, "INT": int_score, "WIS": 14, "CHA": 12})
	var c := Character.new()
	c.initialize(id, "human", class_id, scores)
	c.character_id = id
	while c.level < level:
		c.level_up()
	c.max_hp = 60
	c.current_hp = 60
	c.is_alive = true
	c.willingness = "willing"
	return c


static func _foe(id: String, hp: int = 100, pos: Vector2i = Vector2i(1, 0), dex_save: int = 0, wis_save: int = 0) -> Dictionary:
	return {
		"id": id,
		"name": id,
		"current_hp": hp,
		"max_hp": hp,
		"temp_hp": 0,
		"armor_class": 10,
		"is_alive": true,
		"creature_type": "humanoid",
		"size": "medium",
		"hex_position": pos,
		"conditions": {},
		"condition_sources": {},
		"spell_effects": {},
		"saving_throw_bonuses": {"STR": 0, "DEX": dex_save, "CON": 0, "INT": 0, "WIS": wis_save, "CHA": 0},
		"damage_resistances": [],
		"damage_immunities": [],
		"damage_vulnerabilities": [],
	}


static func _room(id: String = "step38_room") -> Dictionary:
	var cells: Array = []
	for x in range(-4, 6):
		for y in range(-4, 6):
			cells.append([x, y])
	return {
		"id": id,
		"cells": cells,
		"areas": [],
		"stored_casts": [],
		"objects": [],
	}


static func _glyph_spell(id: String = "fixture:step38_glyph_of_warding", spell_name: String = "Glyph of Warding") -> Dictionary:
	return {
		"id": id,
		"name": spell_name,
		"level": 3,
		"school": "abjuration",
		"casting_time": "hour",
		"cast_time_seconds": 3600,
		"range": 1,
		"target": "touch",
		"components": ["V", "S", "M"],
		"material": "powdered diamond worth 200+ GP, which the spell consumes",
		"material_component_item_id": "diamond_dust_200gp",
		"material_component_cost": 200,
		"material_component_consumed": true,
		"duration": "Until dispelled or triggered",
		"duration_seconds": -1,
		"stored_cast": {
			"modes": ["explosive_runes", "spell_glyph"],
			"required_cast_time_seconds": 3600,
			"max_relocation_feet": 10,
			"explosive_runes": {
				"base_dice": "5d8",
				"upcast_dice_per_level": "1d8",
				"damage_types": ["acid", "cold", "fire", "lightning", "thunder"],
				"save_ability": "DEX",
				"half_on_save": true,
				"radius_feet": 20,
			},
			"spell_glyph": {
				"max_child_level_mode": "outer_slot",
				"allowed_target_shapes": ["single", "area"],
				"no_caster_concentration": true,
				"pay_child_slot": true,
				"pay_child_materials": true,
			},
			"trigger_kinds": ["entry", "touch", "open", "approach", "proximity", "custom"],
			"default_duration_seconds": -1,
		},
	}


static func _child_conc_spell(id: String = "fixture:step38_hold_hex") -> Dictionary:
	return {
		"id": id,
		"name": "Hold Hex",
		"level": 2,
		"school": "enchantment",
		"casting_time": "action",
		"range": 12,
		"target": "single",
		"attack_type": "none",
		"save": "WIS",
		"duration": "Concentration, up to 1 minute",
		"duration_seconds": 60,
		"concentration": true,
		"effects": [
			{"type": "grant_condition", "condition": "paralyzed", "on_failed_save": true},
		],
		"execution": "shared",
	}


static func _child_material_spell(id: String = "fixture:step38_diamond_burst") -> Dictionary:
	return {
		"id": id,
		"name": "Diamond Burst",
		"level": 3,
		"school": "evocation",
		"casting_time": "action",
		"range": 12,
		"target": "area",
		"area_radius": 2,
		"attack_type": "none",
		"save": "DEX",
		"damage": "4d6",
		"damage_type": "radiant",
		"half_on_save": true,
		"components": ["V", "S", "M"],
		"material_component_item_id": "diamond_dust_200gp",
		"material_component_cost": 200,
		"material_component_consumed": true,
		"duration": "Instantaneous",
		"duration_seconds": 0,
		"execution": "shared",
	}


static func _check_adr0018_and_policy(check: Callable) -> void:
	for path in ["res://src/spells/stored_cast_rules.gd", "res://src/dungeon/local_room_areas.gd", "res://src/spells/spell_resolver.gd"]:
		var src := FileAccess.get_file_as_string(path)
		check.call(not src.contains("glyph_of_warding"), P + "ADR-0018 zero glyph_of_warding ID branch in %s" % path)

	var valid_spell := _glyph_spell()
	check.call(StoredCastRules.is_stored_cast_spell(valid_spell) and StoredCastRules.policy_error(valid_spell["stored_cast"]).is_empty(), P + "valid stored_cast policy passes validation")
	check.call(not StoredCastRules.policy_error({}).is_empty(), P + "empty stored_cast policy is rejected")
	check.call(not StoredCastRules.policy_error({"modes": ["invalid_mode"]}).is_empty(), P + "unsupported stored_cast mode is rejected")
	check.call(not StoredCastRules.policy_error({"modes": ["explosive_runes"], "explosive_runes": {"base_dice": "5d8", "damage_types": ["fire"], "save_ability": "LUCK"}}).is_empty(), P + "invalid explosive_runes save_ability is rejected")


static func _check_preflight_and_atomic_payment(check: Callable) -> void:
	var wizard := _actor("s38_preflight_wiz", "wizard", 7, 18)
	wizard.spell_slots = {"1": 4, "2": 3, "3": 1, "4": 1}
	var glyph := _glyph_spell()
	var child_mat := _child_material_spell()

	# 1. Incomplete 1-hour cast refuses and spends nothing.
	wizard.inventory.add_item("diamond_dust_200gp")
	var short_res := StoredCastRules.store_cast(wizard, glyph, {
		"mode": "explosive_runes",
		"outer_slot_level": 3,
		"damage_type": "fire",
		"cast_time_elapsed_seconds": 1800,
	})
	check.call(not bool(short_res.get("success", true)) and str(short_res.get("reason", "")) == "cast_time_incomplete" and int(wizard.spell_slots["3"]) == 1 and wizard.inventory.has_item("diamond_dust_200gp"), P + "incomplete 1-hour cast refuses and spends zero slots or diamonds")

	# 2. Interrupted cast refuses and spends nothing.
	var int_res := StoredCastRules.store_cast(wizard, glyph, {
		"mode": "explosive_runes",
		"outer_slot_level": 3,
		"damage_type": "fire",
		"interrupted": true,
	})
	check.call(not bool(int_res.get("success", true)) and str(int_res.get("reason", "")) == "cast_interrupted" and int(wizard.spell_slots["3"]) == 1 and wizard.inventory.has_item("diamond_dust_200gp"), P + "interrupted cast refuses and spends zero slots or diamonds")

	# 3. Missing 200 GP diamond refuses and spends nothing.
	var broke_wiz := _actor("s38_broke_wiz", "wizard", 7, 18)
	broke_wiz.spell_slots = {"3": 2}
	var no_mat := StoredCastRules.store_cast(broke_wiz, glyph, {
		"mode": "explosive_runes",
		"outer_slot_level": 3,
		"damage_type": "cold",
	})
	check.call(not bool(no_mat.get("success", true)) and str(no_mat.get("reason", "")) == "outer_material_missing" and int(broke_wiz.spell_slots["3"]) == 2, P + "missing 200 GP diamond refuses without spending a spell slot")

	# 4. Child spell level > outer slot level refuses and spends nothing.
	var high_child := _child_conc_spell("fixture:step38_high_child")
	high_child["level"] = 4
	var lvl_res := StoredCastRules.store_cast(wizard, glyph, {
		"mode": "spell_glyph",
		"outer_slot_level": 3,
		"child_spell": high_child,
		"child_slot_level": 4,
	})
	check.call(not bool(lvl_res.get("success", true)) and str(lvl_res.get("reason", "")) == "child_level_exceeds_outer_slot" and int(wizard.spell_slots["3"]) == 1 and int(wizard.spell_slots["4"]) == 1 and wizard.inventory.has_item("diamond_dust_200gp"), P + "child spell level > outer slot refuses without spending anything")

	# 5. Ineligible child target (self / multi-target) refuses and spends nothing.
	var self_child := _child_conc_spell("fixture:step38_self_child")
	self_child["target"] = "self"
	var self_res := StoredCastRules.store_cast(wizard, glyph, {
		"mode": "spell_glyph",
		"outer_slot_level": 3,
		"child_spell": self_child,
		"child_slot_level": 2,
	})
	check.call(not bool(self_res.get("success", true)) and str(self_res.get("reason", "")) == "ineligible_child_target" and int(wizard.spell_slots["3"]) == 1 and int(wizard.spell_slots["2"]) == 3, P + "self-only child spell is rejected without spending slots")

	var multi_child := _child_conc_spell("fixture:step38_multi_child")
	multi_child["max_targets"] = 3
	var multi_res := StoredCastRules.store_cast(wizard, glyph, {
		"mode": "spell_glyph",
		"outer_slot_level": 3,
		"child_spell": multi_child,
		"child_slot_level": 2,
	})
	check.call(not bool(multi_res.get("success", true)) and str(multi_res.get("reason", "")) == "ineligible_child_target" and int(wizard.spell_slots["3"]) == 1 and int(wizard.spell_slots["2"]) == 3, P + "multi-target non-area child spell is rejected without spending slots")

	# 6. Dual slot shortage at same level (only 1 level-3 slot for outer=3 + child=3) refuses and spends nothing.
	var same_lvl_short := StoredCastRules.store_cast(wizard, glyph, {
		"mode": "spell_glyph",
		"outer_slot_level": 3,
		"child_spell": child_mat,
		"child_slot_level": 3,
	})
	check.call(not bool(same_lvl_short.get("success", true)) and str(same_lvl_short.get("reason", "")) == "insufficient_child_slot" and int(wizard.spell_slots["3"]) == 1 and wizard.inventory.has_item("diamond_dust_200gp"), P + "insufficient dual level-3 slots refuses atomically without spending outer slot or diamond")

	# 7. Dual consumed material shortage (only 1 diamond copy when both outer and child consume diamond_dust_200gp).
	wizard.spell_slots["3"] = 2
	var mat_short := StoredCastRules.store_cast(wizard, glyph, {
		"mode": "spell_glyph",
		"outer_slot_level": 3,
		"child_spell": child_mat,
		"child_slot_level": 3,
	})
	check.call(not bool(mat_short.get("success", true)) and str(mat_short.get("reason", "")) == "child_material_missing" and int(wizard.spell_slots["3"]) == 2 and wizard.inventory.has_item("diamond_dust_200gp"), P + "single diamond copy refuses when both outer and child consume one; zero slots spent")

	# 8. Add second diamond copy -> atomic dual payment succeeds ONCE (2 slots + 2 diamonds consumed, zero premature damage).
	wizard.inventory.add_item("diamond_dust_200gp")
	var ok_dual := StoredCastRules.store_cast(wizard, glyph, {
		"mode": "spell_glyph",
		"outer_slot_level": 3,
		"child_spell": child_mat,
		"child_slot_level": 3,
		"cast_time_elapsed_seconds": 3600,
		"trigger": {"kind": "entry"},
	})
	var pay: Dictionary = ok_dual.get("payment_receipt", {})
	check.call(bool(ok_dual.get("success", false)) and int(wizard.spell_slots["3"]) == 0 and not wizard.inventory.has_item("diamond_dust_200gp") and bool(pay.get("outer_slot_spent", false)) and bool(pay.get("child_slot_spent", false)) and not str(pay.get("outer_material_consumed_id", "")).is_empty() and not str(pay.get("child_material_consumed_id", "")).is_empty() and str(pay.get("outer_material_consumed_id", "")) != str(pay.get("child_material_consumed_id", "")), P + "atomic dual payment spends outer + child slots and both distinct diamond copies once")


static func _check_explosive_runes_lifecycle(check: Callable) -> void:
	var wizard := _actor("s38_runes_wiz", "wizard", 7, 18) # prof +3, INT +4 -> DC 15
	wizard.spell_slots = {"3": 1, "4": 1}
	wizard.inventory.add_item("diamond_dust_200gp")
	var expected_dc := wizard.get_spell_save_dc()
	var glyph := _glyph_spell()
	var room := _room("s38_runes_room")

	var foe_fail := _foe("s38_foe_fail", 100, Vector2i(1, 0))
	var foe_pass := _foe("s38_foe_pass", 100, Vector2i(2, 0))
	var foe_far := _foe("s38_foe_far", 100, Vector2i(5, 0)) # 25 ft away (> 20 ft radius)

	# Upcast at level 4 -> 6d8 fire, stored without damaging nearby foes.
	var stored := StoredCastRules.store_cast(wizard, glyph, {
		"mode": "explosive_runes",
		"outer_slot_level": 4,
		"damage_type": "fire",
		"anchor_position": Vector2i(0, 0),
		"trigger": {"kind": "entry", "ignored_character_ids": [wizard.character_id]},
		"room": room,
	})
	check.call(bool(stored.get("success", false)) and int(wizard.spell_slots["4"]) == 0 and int(foe_fail["current_hp"]) == 100 and int(foe_pass["current_hp"]) == 100, P + "Explosive Runes stores upcast level-4 glyph without premature damage")
	var rec: Dictionary = stored["record"]
	check.call(str(rec.get("explosive_runes", {}).get("damage_formula", "")) == "6d8" and int(rec.get("snapshot_save_dc", 0)) == expected_dc, P + "Explosive Runes snapshots 6d8 formula and original DC %d" % expected_dc)

	# Mutate caster INT downward and drain remaining slots after storing.
	wizard.ability_scores.intelligence = 8
	wizard.spell_slots = {"3": 0, "4": 0}

	# Ignored actor does not trigger.
	var ignored_try := LocalRoomAreas.trigger_stored_casts(room, {"kind": "entry", "actor_id": wizard.character_id}, [foe_fail, foe_pass, foe_far], {"forced_damage": 24})
	check.call(ignored_try.is_empty() and str(rec["state"]) == "active" and int(foe_fail["current_hp"]) == 100, P + "excluded actor does not trigger Explosive Runes")

	# Real trigger fires ONCE using original snapshotted DC (15), not mutated caster DC.
	var releases := LocalRoomAreas.trigger_stored_casts(room, {"kind": "entry", "actor_id": "s38_foe_fail", "event_id": "evt:1"}, [foe_fail, foe_pass, foe_far], {
		"forced_damage": 24,
		"forced_save_rolls": {"s38_foe_fail": expected_dc - 1, "s38_foe_pass": expected_dc},
	})
	check.call(releases.size() == 1 and bool(releases[0].get("released", false)) and int(releases[0].get("snapshot_save_dc", 0)) == expected_dc and int(foe_fail["current_hp"]) == 76 and int(foe_pass["current_hp"]) == 88 and int(foe_far["current_hp"]) == 100 and int(wizard.spell_slots["4"]) == 0, P + "Explosive Runes releases once with original DC %d (fail 24, pass 12, out-of-range 0, no second slot)" % expected_dc)

	# Duplicate / reopen trigger cannot fire twice.
	var dup := StoredCastRules.trigger_release(rec, {"kind": "entry", "actor_id": "s38_foe_fail", "event_id": "evt:2"}, [foe_fail], {"forced_damage": 24})
	check.call(not bool(dup.get("released", true)) and str(dup.get("reason", "")) == "already_consumed_or_ended" and int(foe_fail["current_hp"]) == 76, P + "duplicate Explosive Runes trigger is refused with zero extra damage")


static func _check_spell_glyph_concentration_and_snapshot(check: Callable) -> void:
	var child_id := "fixture:step38_hold_hex"
	var child_spell := _child_conc_spell(child_id)
	DataLoader.spells[child_id] = child_spell

	var wizard := _actor("s38_sg_wiz", "wizard", 7, 18) # DC 15
	wizard.spell_slots = {"2": 1, "3": 1}
	wizard.inventory.add_item("diamond_dust_200gp")
	var original_dc := wizard.get_spell_save_dc()
	var glyph := _glyph_spell()

	var victim := _foe("s38_sg_victim", 80, Vector2i(0, 0), 0, -100) # guaranteed WIS fail

	# Store concentration child spell: pays outer lvl 3 + child lvl 2 + diamond ONCE, applies NO condition yet.
	var stored := StoredCastRules.store_cast(wizard, glyph, {
		"mode": "spell_glyph",
		"outer_slot_level": 3,
		"child_spell": child_spell,
		"child_slot_level": 2,
		"anchor_kind": "object",
		"warded_object_id": "chest_1",
		"trigger": {"kind": "open"},
	})
	check.call(bool(stored.get("success", false)) and int(wizard.spell_slots["3"]) == 0 and int(wizard.spell_slots["2"]) == 0 and not CombatAction.has_condition(victim, "paralyzed") and SpellEffects.records(victim).is_empty(), P + "Spell Glyph stores concentration child spell without premature effect")

	# Put caster on an unrelated Concentration spell, lower INT, and make caster raging (would block live casts).
	wizard.concentrating_on = {"spell_id": "bless", "effect_source": "spell:s38_sg_wiz:99", "targets": []}
	wizard.ability_scores.intelligence = 6
	CombatAction.apply_condition(wizard, "raging", 10, "test:rage")

	# Trigger the chest open on victim.
	var rec: Dictionary = stored["record"]
	var rel := StoredCastRules.trigger_release(rec, {"kind": "open", "object_id": "chest_1", "actor_id": "s38_sg_victim"}, [victim])
	check.call(bool(rel.get("released", false)) and int(rel.get("snapshot_save_dc", 0)) == original_dc and bool(rel.get("no_second_slot_spent", false)) and CombatAction.has_condition(victim, "paralyzed"), P + "Spell Glyph releases stored child spell using original DC %d and no second slot even while caster rages" % original_dc)

	# Caster's existing Concentration is undisturbed; released effect has concentration=false and full 60s duration.
	var effect_records := SpellEffects.records(victim)
	var rel_source_id := str(rel["results"][0].get("source_id", ""))
	var rel_effect: Dictionary = effect_records.get(rel_source_id, {})
	check.call(str(wizard.concentrating_on.get("spell_id", "")) == "bless" and not bool(rel_effect.get("concentration", true)) and int(rel_effect.get("remaining_seconds", 0)) == 60, P + "Spell Glyph preserves caster Concentration and runs child spell full duration (60s) without caster Concentration")

	# Ending caster's Concentration does NOT end the glyph-released effect!
	SpellEffects.end_concentration(wizard, [victim])
	check.call(CombatAction.has_condition(victim, "paralyzed") and SpellEffects.records(victim).has(rel_source_id), P + "ending caster Concentration does not terminate Spell Glyph released effect")

	# Reopen chest cannot trigger a second time.
	var reopen := StoredCastRules.trigger_release(rec, {"kind": "open", "object_id": "chest_1", "actor_id": "s38_sg_victim"}, [victim])
	check.call(not bool(reopen.get("released", true)) and str(reopen.get("reason", "")) == "already_consumed_or_ended", P + "reopening warded chest refuses duplicate Spell Glyph release")

	DataLoader.spells.erase(child_id)


static func _check_relocation_and_dispel(check: Callable) -> void:
	var wizard := _actor("s38_reloc_wiz", "wizard", 9, 18)
	wizard.spell_slots = {"3": 2, "4": 2}
	wizard.inventory.add_item("diamond_dust_200gp")
	wizard.inventory.add_item("diamond_dust_200gp")
	wizard.inventory.add_item("diamond_dust_200gp")
	var glyph := _glyph_spell()
	var room := _room("s38_reloc_room")

	# 1. Object warded at (0, 0): move 10 ft (2 hexes) -> stays active; move 15 ft (3 hexes) -> ends without triggering.
	var s1 := StoredCastRules.store_cast(wizard, glyph, {
		"mode": "explosive_runes",
		"outer_slot_level": 3,
		"damage_type": "lightning",
		"anchor_kind": "object",
		"warded_object_id": "lockbox_1",
		"anchor_position": Vector2i(0, 0),
		"trigger": {"kind": "open"},
		"room": room,
	})
	var r1: Dictionary = s1["record"]
	var move_10 := LocalRoomAreas.relocate_stored_casts(room, "lockbox_1", Vector2i(2, 0))
	check.call(move_10.size() == 1 and not bool(move_10[0].get("ended", true)) and int(move_10[0].get("distance_feet", -1)) == 10 and str(r1["state"]) == "active", P + "moving warded object 10 ft keeps stored cast active")

	var move_15 := LocalRoomAreas.relocate_stored_casts(room, "lockbox_1", Vector2i(3, 0))
	check.call(move_15.size() == 1 and bool(move_15[0].get("ended", false)) and not bool(move_15[0].get("triggered", true)) and str(r1["state"]) == "ended_relocated", P + "moving warded object >10 ft (15 ft) ends stored cast without triggering")

	var foe := _foe("s38_reloc_foe", 100, Vector2i(3, 0))
	var after_reloc := LocalRoomAreas.trigger_stored_casts(room, {"kind": "open", "object_id": "lockbox_1", "actor_id": "s38_reloc_foe"}, [foe], {"forced_damage": 20})
	check.call(after_reloc.is_empty() and int(foe["current_hp"]) == 100, P + "relocated-ended stored cast never triggers")

	# 2. Dispel Magic on level-4 glyph: level-3 dispel needs check >= 14; fail keeps active, pass ends cleanly.
	var s2 := StoredCastRules.store_cast(wizard, glyph, {
		"mode": "explosive_runes",
		"outer_slot_level": 4,
		"damage_type": "thunder",
		"anchor_position": Vector2i(1, 1),
		"trigger": {"kind": "entry"},
		"room": room,
	})
	var r2: Dictionary = s2["record"]
	var disp_fail := LocalRoomAreas.dispel_stored_casts(room, 3, func() -> int: return 13, {"id": str(r2["id"])})
	check.call(disp_fail.size() == 1 and not bool(disp_fail[0].get("dispelled", true)) and str(r2["state"]) == "active", P + "Dispel Magic check 13 < DC 14 leaves level-4 stored cast active")

	var disp_pass := LocalRoomAreas.dispel_stored_casts(room, 3, func() -> int: return 14, {"id": str(r2["id"])})
	check.call(disp_pass.size() == 1 and bool(disp_pass[0].get("dispelled", false)) and not bool(disp_pass[0].get("automatic", true)) and str(r2["state"]) == "ended_dispelled", P + "Dispel Magic check 14 >= DC 14 ends level-4 stored cast cleanly")

	# 3. Dispel Magic automatic removal when dispel slot >= outer slot level.
	var s3 := StoredCastRules.store_cast(wizard, glyph, {
		"mode": "explosive_runes",
		"outer_slot_level": 3,
		"damage_type": "acid",
		"anchor_position": Vector2i(2, 1),
		"trigger": {"kind": "entry"},
		"room": room,
	})
	var r3: Dictionary = s3["record"]
	var disp_auto := LocalRoomAreas.dispel_stored_casts(room, 3, Callable(), {"id": str(r3["id"])})
	check.call(disp_auto.size() == 1 and bool(disp_auto[0].get("dispelled", false)) and bool(disp_auto[0].get("automatic", false)) and str(r3["state"]) == "ended_dispelled", P + "level-3 Dispel Magic automatically ends level-3 stored cast")


static func _check_room_checkpoint_roundtrip(check: Callable) -> void:
	var wizard := _actor("s38_ckpt_wiz", "wizard", 7, 18)
	wizard.spell_slots = {"3": 2}
	wizard.inventory.add_item("diamond_dust_200gp")
	wizard.inventory.add_item("diamond_dust_200gp")
	var glyph := _glyph_spell()
	var room := _room("s38_ckpt_room")

	var s_active := StoredCastRules.store_cast(wizard, glyph, {
		"mode": "explosive_runes",
		"outer_slot_level": 3,
		"damage_type": "cold",
		"anchor_position": Vector2i(0, 0),
		"trigger": {"kind": "entry"},
		"room": room,
	})
	var s_consumed := StoredCastRules.store_cast(wizard, glyph, {
		"mode": "explosive_runes",
		"outer_slot_level": 3,
		"damage_type": "fire",
		"anchor_position": Vector2i(1, 0),
		"trigger": {"kind": "touch"},
		"room": room,
	})
	var active_id := str(s_active["record"]["id"])
	var consumed_id := str(s_consumed["record"]["id"])

	# Consume the second one before checkpoint save.
	var early_foe := _foe("s38_ckpt_early", 100, Vector2i(1, 0))
	var pre_rel := LocalRoomAreas.trigger_stored_casts(room, {"kind": "touch", "actor_id": "s38_ckpt_early"}, [early_foe], {"forced_damage": 16, "forced_save_rolls": {"s38_ckpt_early": 1}})
	check.call(pre_rel.size() == 1 and int(early_foe["current_hp"]) == 84, P + "pre-save touch glyph triggers once")

	# Full JSON checkpoint round-trip into a fresh room dictionary.
	var raw_json := JSON.stringify(LocalRoomAreas.serialize_stored_casts(room))
	var parsed: Variant = JSON.parse_string(raw_json)
	check.call(parsed is Array and (parsed as Array).size() == 2, P + "stored casts serialize cleanly to JSON")

	var reloaded_room := _room("s38_ckpt_room")
	var restored := LocalRoomAreas.restore_stored_casts(reloaded_room, parsed)
	check.call(bool(restored.get("success", false)) and int(restored.get("count", 0)) == 2, P + "fresh room restores both active and consumed stored casts")

	var reloaded_active := LocalRoomAreas.get_stored_cast(reloaded_room, active_id)
	var reloaded_consumed := LocalRoomAreas.get_stored_cast(reloaded_room, consumed_id)
	check.call(str(reloaded_active.get("state", "")) == "active" and str(reloaded_consumed.get("state", "")) == "consumed", P + "checkpoint round-trip preserves active vs consumed states")

	# Consumed entry still refuses trigger after reload.
	var post_foe := _foe("s38_ckpt_post", 100, Vector2i(0, 0))
	var replay_consumed := LocalRoomAreas.trigger_stored_casts(reloaded_room, {"kind": "touch", "actor_id": "s38_ckpt_post"}, [post_foe], {"forced_damage": 20})
	check.call(replay_consumed.is_empty() and int(post_foe["current_hp"]) == 100, P + "consumed stored cast cannot replay after checkpoint reload")

	# Active entry still fires ONCE after reload with original snapshotted DC, then refuses repeat.
	var fire_active := LocalRoomAreas.trigger_stored_casts(reloaded_room, {"kind": "entry", "actor_id": "s38_ckpt_post"}, [post_foe], {"forced_damage": 18, "forced_save_rolls": {"s38_ckpt_post": 1}})
	var fire_again := LocalRoomAreas.trigger_stored_casts(reloaded_room, {"kind": "entry", "actor_id": "s38_ckpt_post"}, [post_foe], {"forced_damage": 18, "forced_save_rolls": {"s38_ckpt_post": 1}})
	check.call(fire_active.size() == 1 and fire_again.is_empty() and int(post_foe["current_hp"]) == 82 and str(reloaded_active["state"]) == "consumed", P + "active stored cast fires once after checkpoint reload and refuses duplicate")


static func _check_renamed_neutral_fixture(check: Callable) -> void:
	# ADR-0018 proof: arbitrary renamed stored-cast spell with custom dice/types/relocation limit.
	var neutral_spell := {
		"id": "fixture:step38_amber_seal",
		"name": "Amber Seal",
		"level": 2,
		"school": "abjuration",
		"casting_time": "hour",
		"cast_time_seconds": 3600,
		"range": 1,
		"target": "touch",
		"components": ["V", "S"],
		"duration": "Until dispelled or triggered",
		"duration_seconds": -1,
		"stored_cast": {
			"modes": ["explosive_runes"],
			"required_cast_time_seconds": 3600,
			"max_relocation_feet": 5,
			"explosive_runes": {
				"base_dice": "3d6",
				"upcast_dice_per_level": "1d6",
				"damage_types": ["radiant", "necrotic"],
				"save_ability": "CON",
				"half_on_save": true,
				"radius_feet": 15,
			},
			"trigger_kinds": ["custom"],
			"default_duration_seconds": -1,
		},
	}
	var cleric := _actor("s38_neutral_cleric", "cleric", 5, 14)
	cleric.inventory.unequip(Inventory.Slot.SHIELD)
	cleric.spell_slots = {"2": 1, "3": 1}
	var stored := StoredCastRules.store_cast(cleric, neutral_spell, {
		"mode": "explosive_runes",
		"outer_slot_level": 3,
		"damage_type": "radiant",
		"anchor_kind": "object",
		"warded_object_id": "reliquary_1",
		"anchor_position": Vector2i(0, 0),
		"trigger": {"kind": "custom", "predicate_tag": "speaks_oath"},
	})
	check.call(bool(stored.get("success", false)) and str(stored.get("record", {}).get("explosive_runes", {}).get("damage_formula", "")) == "4d6" and str(stored.get("record", {}).get("explosive_runes", {}).get("save_ability", "")) == "CON", P + "ADR-0018 neutral fixture stores with custom 4d6 radiant CON save (reason=%s)" % str(stored.get("reason", "")))
	if not bool(stored.get("success", false)):
		return

	var rec: Dictionary = stored["record"]
	var foe := _foe("s38_neutral_foe", 60, Vector2i(0, 0))
	var wrong_tag := StoredCastRules.trigger_release(rec, {"kind": "custom", "predicate_tag": "wrong_phrase", "actor_id": "s38_neutral_foe"}, [foe], {"forced_damage": 14})
	check.call(not bool(wrong_tag.get("released", true)) and str(rec["state"]) == "active", P + "ADR-0018 neutral fixture refuses mismatched custom trigger predicate")

	var right_tag := StoredCastRules.trigger_release(rec, {"kind": "custom", "predicate_tag": "speaks_oath", "actor_id": "s38_neutral_foe"}, [foe], {"forced_damage": 14, "forced_save_rolls": {"s38_neutral_foe": 1}})
	check.call(bool(right_tag.get("released", false)) and int(foe["current_hp"]) == 46 and str(rec["state"]) == "consumed", P + "ADR-0018 neutral fixture releases once on matching custom predicate")

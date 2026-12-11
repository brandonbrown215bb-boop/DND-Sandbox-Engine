## Step 37 checks: CXM-34 (SRD 5.2.1 p.204 Potion Miscibility table and retained effects).
## Verifies all 8 d100 boundary bands (1, 2, 8, 9, 15, 16, 25, 26, 35, 36, 90, 91, 99, 100),
## distinct exact potion copies (refusing self-mix), captured roll stability (no reroll on
## continuation), a 100 on instantaneous potions working once, the in-game drink path with
## campaign-time expiry, JSON-safe checkpoint to_dict/from_dict persistence, and ADR-0018 renamed fixtures.
class_name Step37Checks
extends RefCounted

const P := "Step 37: "


static func run(_assert: Callable) -> void:
	_check_adr0018_and_table_boundaries(_assert)
	_check_distinct_exact_copies(_assert)
	_check_captured_roll_stability(_assert)
	_check_explosive_poisoned_inert_bands(_assert)
	_check_halved_normal_doubled_bands(_assert)
	_check_permanent_100_and_explicit_refusal(_assert)
	_check_checkpoint_roundtrip(_assert)
	_check_drink_mixture_in_play(_assert)
	_check_renamed_neutral_fixture(_assert)
	print("STEP37_CHECKS_COMPLETE")


static func _actor(id: String, max_hp: int = 80, current_hp: int = 40) -> Character:
	var scores := AbilityScores.new()
	scores.from_dict({"STR": 12, "DEX": 14, "CON": 14, "INT": 12, "WIS": 12, "CHA": 10})
	var c := Character.new()
	c.initialize(id, "human", "fighter", scores)
	c.character_id = id
	c.max_hp = max_hp
	c.current_hp = current_hp
	c.is_alive = true
	return c


static func _add_copy(c: Character, item_id: String) -> String:
	c.inventory.add_item(item_id)
	c.inventory.copies.sync(c.inventory)
	return str(c.inventory.copies.backpack[c.inventory.copies.backpack.size() - 1])


static func _bystander(id: String, hp: int, distance_feet: int) -> Dictionary:
	return {
		"id": id,
		"name": id,
		"current_hp": hp,
		"max_hp": hp,
		"temp_hp": 0,
		"is_alive": true,
		"distance_feet": distance_feet,
		"conditions": {},
		"condition_sources": {},
		"damage_resistances": [],
		"damage_immunities": [],
		"damage_vulnerabilities": [],
	}


static func _timed_buff_potion(id: String, stat_name: String, amount: int, duration_seconds: int = 3600) -> Dictionary:
	return {
		"id": id,
		"name": "Timed Tonic",
		"type": "consumable",
		"potion_mixing": {"mixable": true, "duration_seconds": duration_seconds},
		"effects": [
			{"type": "stat_bonus", "stat": stat_name, "amount": amount, "duration_seconds": duration_seconds},
		],
	}


static func _cleanse_potion(id: String, cond: String = "frightened") -> Dictionary:
	return {
		"id": id,
		"name": "Cleanse Draught",
		"type": "consumable",
		"potion_mixing": {"mixable": true},
		"effects": [
			{"type": "remove_condition", "condition": cond},
		],
	}


static func _check_adr0018_and_table_boundaries(check: Callable) -> void:
	var src := FileAccess.get_file_as_string("res://src/items/potion_mixing_rules.gd")
	var forbidden := [
		"\"potion_healing\"",
		"\"potion_greater_healing\"",
		"\"potion_superior_healing\"",
		"\"potion_supreme_healing\"",
		"\"antidote\"",
		"\"elixir_of_health\"",
		"\"potion_of_climbing\"",
	]
	var leaked: Array[String] = []
	for token in forbidden:
		if src.contains(token):
			leaked.append(token)
	check.call(leaked.is_empty(), P + "ADR-0018 zero potion-ID branches in potion_mixing_rules.gd (found=%s)" % str(leaked))

	var expected_boundaries := {
		1: "explosive_mixture",
		2: "poisoned",
		8: "poisoned",
		9: "inert",
		15: "inert",
		16: "one_halved",
		25: "one_halved",
		26: "both_halved",
		35: "both_halved",
		36: "both_normal",
		90: "both_normal",
		91: "one_doubled",
		99: "one_doubled",
		100: "one_permanent",
	}
	for roll in expected_boundaries:
		var got := PotionMixingRules.classify_roll(int(roll))
		check.call(got == str(expected_boundaries[roll]), P + "d100 roll %d classifies as %s (got=%s)" % [int(roll), str(expected_boundaries[roll]), got])

	check.call(PotionMixingRules.classify_roll(0).is_empty() and PotionMixingRules.classify_roll(101).is_empty(), P + "out-of-range d100 rolls (0, 101) are rejected")


static func _check_distinct_exact_copies(check: Callable) -> void:
	var mixer := _actor("s37_copies", 80, 30)
	var p1 := _add_copy(mixer, "potion_healing")
	var p2 := _add_copy(mixer, "potion_healing")
	var p3 := _add_copy(mixer, "potion_healing")
	var anti := _add_copy(mixer, "antidote")

	# Mixing a single copy with itself must be refused without consuming it.
	var self_mix := PotionMixingRules.mix_potions(mixer, p1, p1, [], {"forced_d100": 50})
	check.call(not bool(self_mix.get("success", true)) and str(self_mix.get("reason", "")) == "same_copy_refused" and mixer.inventory.copies.records.has(p1) and mixer.current_hp == 30, P + "refuses mixing one potion copy with itself")

	# Non-potion consumable (Antidote) is refused cleanly.
	var non_pot := PotionMixingRules.mix_potions(mixer, p1, anti, [], {"forced_d100": 50})
	check.call(not bool(non_pot.get("success", true)) and str(non_pot.get("reason", "")) == "not_mixable_potion" and mixer.inventory.copies.records.has(p1) and mixer.inventory.copies.records.has(anti), P + "refuses mixing a non-potion consumable")

	# Mixing two distinct equal copies (p1, p2) consumes only those two and leaves p3 intact.
	var res := PotionMixingRules.mix_potions(mixer, p1, p2, [], {"forced_d100": 50, "forced_heals": [6, 8]})
	check.call(bool(res.get("success", false)) and not mixer.inventory.copies.records.has(p1) and not mixer.inventory.copies.records.has(p2) and mixer.inventory.copies.records.has(p3) and mixer.current_hp == 44, P + "equal potion copies are independent: p1 and p2 consumed, p3 untouched")


static func _check_captured_roll_stability(check: Callable) -> void:
	var mixer := _actor("s37_capture", 80, 20)
	var p1 := _add_copy(mixer, "potion_healing")
	var p2 := _add_copy(mixer, "potion_healing")
	var p3 := _add_copy(mixer, "potion_healing")
	var p4 := _add_copy(mixer, "potion_healing")

	# Capture roll 50 in begin_mix; child continuation passes conflicting forced_d100=1 -> MUST NOT reroll!
	var begun := PotionMixingRules.begin_mix(mixer, p1, p2, {"forced_d100": 50})
	check.call(bool(begun.get("ok", false)) and int(begun["receipt"]["table_roll"]) == 50 and mixer.inventory.copies.records.has(p1) and mixer.inventory.copies.records.has(p2), P + "begin_mix captures d100=50 without premature consumption")

	var receipt: Dictionary = begun["receipt"]
	var settled := PotionMixingRules.resolve_mix(mixer, receipt, [], {"forced_d100": 1, "forced_heals": [7, 9]})
	check.call(bool(settled.get("success", false)) and int(settled.get("table_roll", 0)) == 50 and str(settled.get("band", "")) == "both_normal" and not bool(settled.get("rerolled", true)) and mixer.current_hp == 36, P + "resolve_mix honors captured roll 50 and never rerolls on continuation")

	# Duplicate settlement of same receipt is refused without extra healing or consumption.
	var dup := PotionMixingRules.resolve_mix(mixer, receipt, [], {"forced_heals": [10, 10]})
	check.call(not bool(dup.get("success", true)) and str(dup.get("reason", "")) == "already_settled" and mixer.current_hp == 36, P + "duplicate receipt settlement is refused")

	# Cancelled pending receipt spends zero potions and cannot settle.
	var begun2 := PotionMixingRules.begin_mix(mixer, p3, p4, {"forced_d100": 1})
	PotionMixingRules.cancel_mix(begun2["receipt"])
	var after_cancel := PotionMixingRules.resolve_mix(mixer, begun2["receipt"], [])
	check.call(not bool(after_cancel.get("success", true)) and str(after_cancel.get("reason", "")) == "cancelled" and mixer.inventory.copies.records.has(p3) and mixer.inventory.copies.records.has(p4), P + "cancelled receipt consumes zero potions and refuses settlement")


static func _check_explosive_poisoned_inert_bands(check: Callable) -> void:
	# Band 01: Explosive mixture (6d10 Force to mixer, 1d10 Force within 5 ft, both consumed, no healing).
	var m1 := _actor("s37_boom", 100, 80)
	var a1 := _add_copy(m1, "potion_healing")
	var a2 := _add_copy(m1, "potion_healing")
	var near_ally := _bystander("s37_near", 30, 5)
	var far_ally := _bystander("s37_far", 30, 10)
	var boom := PotionMixingRules.mix_potions(m1, a1, a2, [near_ally, far_ally], {
		"forced_d100": 1,
		"forced_mixer_damage": 33,
		"forced_nearby_damage": 6,
	})
	check.call(bool(boom.get("success", false)) and str(boom.get("band", "")) == "explosive_mixture" and m1.current_hp == 47 and int(near_ally["current_hp"]) == 24 and int(far_ally["current_hp"]) == 30 and not m1.inventory.copies.records.has(a1) and not m1.inventory.copies.records.has(a2), P + "band 01 deals 6d10 Force to mixer, 1d10 Force within 5 ft, 0 beyond 5 ft, consumes both")

	# Band 02-08: Poisoned 1 hour (test both boundaries 2 and 8).
	for roll in [2, 8]:
		var mp := _actor("s37_poison_%d" % roll, 60, 40)
		var c1 := _add_copy(mp, "potion_healing")
		var c2 := _add_copy(mp, "potion_healing")
		var pres := PotionMixingRules.mix_potions(mp, c1, c2, [], {"forced_d100": roll})
		var outcomes: Array = pres.get("lasting_outcomes", [])
		check.call(bool(pres.get("success", false)) and str(pres.get("band", "")) == "poisoned" and CombatAction.has_condition(mp, "poisoned") and mp.current_hp == 40 and outcomes.size() == 1 and int(outcomes[0]["duration_seconds"]) == 3600 and not mp.inventory.copies.records.has(c1) and not mp.inventory.copies.records.has(c2), P + "band 02-08 (roll=%d) applies Poisoned for 1 hour (3600s), no healing, consumes both" % roll)

	# Band 09-15: Both potions lose effect (test boundaries 9 and 15).
	for roll in [9, 15]:
		var mi := _actor("s37_inert_%d" % roll, 60, 25)
		var c1 := _add_copy(mi, "potion_healing")
		var c2 := _add_copy(mi, "potion_healing")
		var ires := PotionMixingRules.mix_potions(mi, c1, c2, [], {"forced_d100": roll, "forced_heals": [10, 10]})
		check.call(bool(ires.get("success", false)) and str(ires.get("band", "")) == "inert" and mi.current_hp == 25 and (ires.get("applied_effects", []) as Array).is_empty() and not mi.inventory.copies.records.has(c1) and not mi.inventory.copies.records.has(c2), P + "band 09-15 (roll=%d) loses both effects and consumes both" % roll)


static func _check_halved_normal_doubled_bands(check: Callable) -> void:
	var buff_id := "fixture:step37_timed_buff"
	var buff_def := _timed_buff_potion(buff_id, "AC", 4, 3600)
	DataLoader.items[buff_id] = buff_def

	var cleanse_id := "fixture:step37_cleanse"
	var cleanse_def := _cleanse_potion(cleanse_id, "frightened")
	DataLoader.items[cleanse_id] = cleanse_def

	# Band 16-25: One potion works at half numerical effect & half duration (boundaries 16 and 25).
	for roll in [16, 25]:
		var m := _actor("s37_one_half_%d" % roll, 80, 20)
		var p1 := _add_copy(m, "potion_healing")
		var p2 := _add_copy(m, buff_id)
		var res := PotionMixingRules.mix_potions(m, p1, p2, [], {"forced_d100": roll, "selected_potion_index": 1})
		var effs: Array = res.get("applied_effects", [])
		check.call(bool(res.get("success", false)) and str(res.get("band", "")) == "one_halved" and m.current_hp == 20 and effs.size() == 1 and int(effs[0]["amount"]) == 2 and int(effs[0]["duration_seconds"]) == 1800 and not m.inventory.copies.records.has(p1) and not m.inventory.copies.records.has(p2), P + "band 16-25 (roll=%d) applies only selected potion at half effect (2) and half duration (1800s)" % roll)

	# Band 26-35: Both potions work, numerical effects & durations halved (boundaries 26 and 35).
	for roll in [26, 35]:
		var m := _actor("s37_both_half_%d" % roll, 80, 20)
		var p1 := _add_copy(m, "potion_healing")
		var p2 := _add_copy(m, buff_id)
		var res := PotionMixingRules.mix_potions(m, p1, p2, [], {"forced_d100": roll, "forced_heals": [10, 0]})
		var effs: Array = res.get("applied_effects", [])
		check.call(bool(res.get("success", false)) and str(res.get("band", "")) == "both_halved" and m.current_hp == 25 and effs.size() == 2 and int(effs[1]["amount"]) == 2 and int(effs[1]["duration_seconds"]) == 1800, P + "band 26-35 (roll=%d) halves both healing (10->5) and timed buff (4->2, 3600->1800s)" % roll)

	# Band 36-90: Both potions work normally (boundaries 36 and 90).
	for roll in [36, 90]:
		var m := _actor("s37_normal_%d" % roll, 80, 20)
		var p1 := _add_copy(m, "potion_healing")
		var p2 := _add_copy(m, buff_id)
		var res := PotionMixingRules.mix_potions(m, p1, p2, [], {"forced_d100": roll, "forced_heals": [9, 0]})
		var effs: Array = res.get("applied_effects", [])
		check.call(bool(res.get("success", false)) and str(res.get("band", "")) == "both_normal" and m.current_hp == 29 and effs.size() == 2 and int(effs[1]["amount"]) == 4 and int(effs[1]["duration_seconds"]) == 3600, P + "band 36-90 (roll=%d) applies both potions normally" % roll)

	# Band 91-99: One potion doubled, other normal (boundaries 91 and 99).
	for roll in [91, 99]:
		var m := _actor("s37_double_%d" % roll, 80, 20)
		var p1 := _add_copy(m, "potion_healing")
		var p2 := _add_copy(m, buff_id)
		var res := PotionMixingRules.mix_potions(m, p1, p2, [], {"forced_d100": roll, "selected_potion_index": 1, "forced_heals": [7, 0]})
		var effs: Array = res.get("applied_effects", [])
		check.call(bool(res.get("success", false)) and str(res.get("band", "")) == "one_doubled" and bool(res.get("doubled_applied", false)) and m.current_hp == 27 and effs.size() == 2 and int(effs[1]["amount"]) == 8 and int(effs[1]["duration_seconds"]) == 7200, P + "band 91-99 (roll=%d) doubles selected potion (4->8, 3600->7200s) and keeps other normal (+7 HP)" % roll)

	# Band 91-99 fallback when neither potion has anything to double: both work normally.
	var mf := _actor("s37_double_none", 80, 40)
	CombatAction.apply_condition(mf, "frightened", 10, "test:fear")
	var cl1 := _add_copy(mf, cleanse_id)
	var cl2 := _add_copy(mf, cleanse_id)
	var no_dbl := PotionMixingRules.mix_potions(mf, cl1, cl2, [], {"forced_d100": 95})
	check.call(bool(no_dbl.get("success", false)) and str(no_dbl.get("band", "")) == "one_doubled" and not bool(no_dbl.get("doubled_applied", true)) and bool(no_dbl.get("fallback_normal", false)) and not CombatAction.has_condition(mf, "frightened"), P + "band 91-99 falls back to normal when neither potion has numerical effect or duration to double")

	DataLoader.items.erase(buff_id)
	DataLoader.items.erase(cleanse_id)


static func _check_permanent_100_and_explicit_refusal(check: Callable) -> void:
	# 1. Roll 100 on two Healing Potions: only one works. Healing has nothing to
	#    make permanent, so it heals once; both copies are used and nothing lingers
	#    (a refusal here would hand the player a free reroll).
	var m_refuse := _actor("s37_perm_refuse", 80, 20)
	var h1 := _add_copy(m_refuse, "potion_healing")
	var h2 := _add_copy(m_refuse, "potion_healing")
	var refused := PotionMixingRules.mix_potions(m_refuse, h1, h2, [], {"forced_d100": 100, "forced_heals": [10, 10]})
	check.call(bool(refused.get("success", false)) and int(refused.get("table_roll", 0)) == 100 and m_refuse.current_hp == 30 and not m_refuse.inventory.copies.records.has(h1) and not m_refuse.inventory.copies.records.has(h2) and (refused.get("lasting_outcomes", []) as Array).is_empty(), P + "roll 100 on two healing potions heals once, uses both, leaves nothing permanent")

	# 2. Roll 100 on a lasting-effect potion -> only selected potion works, and its effect is permanent.
	var res_id := "fixture:step37_fire_resist_potion"
	DataLoader.items[res_id] = {
		"id": res_id,
		"name": "Elixir of Hearthward",
		"type": "consumable",
		"potion_mixing": {"mixable": true, "duration_seconds": 3600},
		"effects": [
			{"type": "damage_resistance", "damage_type": "fire", "duration_seconds": 3600},
		],
	}
	var m_perm := _actor("s37_perm_ok", 80, 20)
	var ph := _add_copy(m_perm, "potion_healing")
	var pr := _add_copy(m_perm, res_id)
	var perm_res := PotionMixingRules.mix_potions(m_perm, ph, pr, [], {"forced_d100": 100, "selected_potion_index": 1})
	var outcomes: Array = perm_res.get("lasting_outcomes", [])
	check.call(bool(perm_res.get("success", false)) and str(perm_res.get("band", "")) == "one_permanent" and m_perm.current_hp == 20 and not m_perm.inventory.copies.records.has(ph) and not m_perm.inventory.copies.records.has(pr) and outcomes.size() == 1 and bool(outcomes[0]["permanent"]) and int(outcomes[0]["duration_seconds"]) == -1 and int(outcomes[0]["remaining_seconds"]) == -1 and str(outcomes[0]["payload"]["damage_type"]) == "fire", P + "roll 100 on lasting-effect potion consumes both and makes selected effect permanent")

	DataLoader.items.erase(res_id)


## The in-game path: drink_mixture keeps a poisoned mix on the character,
## campaign time ends it, and the record survives a character save.
static func _check_drink_mixture_in_play(check: Callable) -> void:
	var m := _actor("s37_play", 80, 40)
	var a := _add_copy(m, "potion_healing")
	var b := _add_copy(m, "potion_healing")
	var begun := PotionMixingRules.begin_mix(m, a, b, {"forced_d100": 5})
	var settled := PotionMixingRules.resolve_mix(m, begun["receipt"])
	for outcome in settled.get("lasting_outcomes", []): m.potion_mix_outcomes.append(outcome)
	check.call(m.has_condition("poisoned") and m.potion_mix_outcomes.size() == 1, P + "poisoned mix leaves a timed record on the mixer")
	var copy := Character.new()
	copy.from_dict(m.to_dict())
	check.call(copy.potion_mix_outcomes.size() == 1 and int(copy.potion_mix_outcomes[0]["remaining_seconds"]) == 3600, P + "mix record survives a character save")
	PotionMixingRules.advance_character(m, 1800)
	check.call(m.has_condition("poisoned") and int(m.potion_mix_outcomes[0]["remaining_seconds"]) == 1800, P + "half an hour later the mixer is still poisoned")
	var notes := PotionMixingRules.advance_character(m, 1800)
	check.call(not m.has_condition("poisoned") and m.potion_mix_outcomes.is_empty() and notes.size() == 1, P + "after an hour of campaign time the poison from the mix ends")
	var m2 := _actor("s37_play2", 80, 40)
	var c := _add_copy(m2, "potion_healing")
	var d := _add_copy(m2, "potion_healing")
	var drunk := PotionMixingRules.drink_mixture(m2, c, d)
	check.call(bool(drunk.get("success", false)) and int(drunk.get("seconds", 0)) == 6 and str(drunk.get("message", "")).contains("Potion of Healing") and not m2.inventory.copies.records.has(c) and not m2.inventory.copies.records.has(d), P + "drink_mixture uses both copies and reports the roll")


static func _check_checkpoint_roundtrip(check: Callable) -> void:
	var cond_pot_id := "fixture:step37_invis_draught"
	DataLoader.items[cond_pot_id] = {
		"id": cond_pot_id,
		"name": "Veil Draught",
		"type": "consumable",
		"potion_mixing": {"mixable": true, "duration_seconds": 3600},
		"effects": [
			{"type": "grant_condition", "condition": "invisible", "duration_seconds": 3600},
		],
	}
	var mixer := _actor("s37_ckpt_actor", 80, 50)
	var c1 := _add_copy(mixer, cond_pot_id)
	var c2 := _add_copy(mixer, "potion_healing")
	var p1 := _add_copy(mixer, "potion_healing")
	var p2 := _add_copy(mixer, "potion_healing")

	var perm_mix := PotionMixingRules.mix_potions(mixer, c1, c2, [], {"forced_d100": 100, "selected_potion_index": 0})
	var poison_mix := PotionMixingRules.mix_potions(mixer, p1, p2, [], {"forced_d100": 5})
	var combined: Array = []
	combined.append_array(perm_mix.get("lasting_outcomes", []))
	combined.append_array(poison_mix.get("lasting_outcomes", []))
	check.call(combined.size() == 2, P + "produces both permanent (100) and timed Poisoned (5) lasting outcomes")

	# JSON checkpoint save/load round-trip.
	var serialized := PotionMixingRules.serialize_outcomes(combined)
	var raw_json := JSON.stringify(serialized)
	var parsed: Variant = JSON.parse_string(raw_json)
	var restored := PotionMixingRules.restore_outcomes(parsed)
	check.call(bool(restored.get("success", false)) and (restored.get("outcomes", []) as Array).size() == 2, P + "checkpoint JSON round-trip restores lasting and permanent outcomes cleanly")

	var restored_outcomes: Array = restored["outcomes"]
	var restored_perm: Dictionary = restored_outcomes[0]
	var restored_poison: Dictionary = restored_outcomes[1]
	check.call(bool(restored_perm["permanent"]) and int(restored_perm["duration_seconds"]) == -1 and int(restored_perm["table_roll"]) == 100 and not bool(restored_poison["permanent"]) and int(restored_poison["duration_seconds"]) == 3600 and int(restored_poison["table_roll"]) == 5, P + "restored outcomes preserve integer rolls, permanence, and durations after JSON parse")

	# Reapply onto a fresh Character instance after reload without rerolling.
	var fresh_char := _actor("s37_ckpt_actor", 80, 50)
	var reapplied := PotionMixingRules.reapply_outcomes(fresh_char, restored_outcomes)
	check.call(reapplied.size() == 2 and CombatAction.has_condition(fresh_char, "invisible") and CombatAction.has_condition(fresh_char, "poisoned"), P + "reapply_outcomes restores lasting and permanent conditions on fresh Character")

	# Advance 1 hour (3600s): timed Poisoned expires, permanent Invisible survives!
	var adv := PotionMixingRules.advance_outcomes(restored_outcomes, 3600)
	check.call((adv["active"] as Array).size() == 1 and (adv["expired"] as Array).size() == 1 and bool(adv["active"][0]["permanent"]) and str(adv["expired"][0]["band"]) == "poisoned", P + "advancing 3600s expires 1-hour Poisoned while permanent 100 outcome survives")

	# Malformed checkpoint payload is explicitly rejected by saved_error.
	var bad_payload := restored_perm.duplicate(true)
	bad_payload["table_roll"] = 101
	check.call(not PotionMixingRules.saved_error(bad_payload).is_empty(), P + "saved_error rejects out-of-range table_roll in checkpoint")
	var bad_perm := restored_perm.duplicate(true)
	bad_perm["duration_seconds"] = 60
	check.call(not PotionMixingRules.saved_error(bad_perm).is_empty(), P + "saved_error rejects permanent outcome with non -1 duration_seconds")

	DataLoader.items.erase(cond_pot_id)


static func _check_renamed_neutral_fixture(check: Callable) -> void:
	# ADR-0018 proof: completely renamed neutral potions with zero hardcoded IDs.
	var amber_id := "fixture:step37_amber_tonic"
	var silver_id := "fixture:step37_silver_draught"
	DataLoader.items[amber_id] = {
		"id": amber_id,
		"name": "Amber Tonic",
		"type": "consumable",
		"tags": ["potion"],
		"duration_seconds": 600,
		"effects": [
			{"type": "stat_bonus", "stat": "speed", "amount": 10, "duration_seconds": 600},
		],
	}
	DataLoader.items[silver_id] = {
		"id": silver_id,
		"name": "Silver Draught",
		"type": "consumable",
		"category": "potion",
		"effects": [
			{"type": "movement_mode", "mode": "fly_feet", "amount": 30, "duration_seconds": 1200},
		],
	}

	var actor := _actor("s37_neutral", 60, 60)
	var a1 := _add_copy(actor, amber_id)
	var s1 := _add_copy(actor, silver_id)
	var dbl := PotionMixingRules.mix_potions(actor, a1, s1, [], {"forced_d100": 99, "selected_potion_index": 1})
	var effs: Array = dbl.get("applied_effects", [])
	check.call(bool(dbl.get("success", false)) and effs.size() == 2 and int(effs[0]["amount"]) == 10 and int(effs[0]["duration_seconds"]) == 600 and int(effs[1]["amount"]) == 60 and int(effs[1]["duration_seconds"]) == 2400, P + "ADR-0018 renamed neutral potions resolve doubling (fly 30->60 ft, 1200->2400s) without ID branches")

	var a2 := _add_copy(actor, amber_id)
	var s2 := _add_copy(actor, silver_id)
	var perm := PotionMixingRules.mix_potions(actor, a2, s2, [], {"forced_d100": 100, "selected_potion_index": 0})
	var bundle := PotionMixingRules.to_dict({"potion_mixing_state": true, "outcomes": perm.get("lasting_outcomes", []), "receipts": [perm.get("receipt", {})]})
	var roundtripped := PotionMixingRules.from_dict(JSON.parse_string(JSON.stringify(bundle)))
	check.call(bool(perm.get("success", false)) and PotionMixingRules.saved_error(roundtripped).is_empty() and bool(roundtripped["outcomes"][0]["permanent"]) and int(roundtripped["outcomes"][0]["payload"]["amount"]) == 10, P + "ADR-0018 renamed neutral potion persists permanent outcome via to_dict/from_dict")

	DataLoader.items.erase(amber_id)
	DataLoader.items.erase(silver_id)

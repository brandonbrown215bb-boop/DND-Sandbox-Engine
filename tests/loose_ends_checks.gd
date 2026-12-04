## Crown Loose Ends checks:
## - Missing SRD 2024 subclasses through level 5: College of Lore (Bard), Circle of the Land (Druid), Oath of Devotion L5 (Paladin)
## - Step 27/29 falling follow-ups via FallRules: multi-creature slow-descent (5 targets accepted, 6th / out-of-range rejected),
##   60 ft/round sustained timed descent + mid-air expiry remaining-height damage, Monk Slow Fall 5 * level Reaction reduction,
##   and ADR-0018 renamed neutral fixtures.
class_name LooseEndsChecks
extends RefCounted

const P := "LooseEnds: "


static func run(_assert: Callable) -> void:
	_check_subclasses_load_and_select(_assert)
	_check_fall_rules_multi_creature_and_descent(_assert)
	_check_fall_rules_slow_fall_reaction(_assert)
	_check_adr0018_neutral_fixtures(_assert)
	print("LOOSE_ENDS_CHECKS_COMPLETE")


static func _make_character(id: String, class_id: String, level: int = 3) -> Character:
	var scores := AbilityScores.new()
	scores.from_dict({"STR": 14, "DEX": 14, "CON": 14, "INT": 12, "WIS": 16, "CHA": 16})
	var c := Character.new()
	c.initialize(id, "human", class_id, scores)
	c.character_id = id
	while c.level < level:
		c.level_up()
	c.max_hp = 80
	c.current_hp = 80
	c.is_alive = true
	c.reaction_available = true
	return c


static func _check_subclasses_load_and_select(_assert: Callable) -> void:
	_assert.call(DataLoader.get_load_errors().is_empty(), P + "DataLoader has zero load errors: %s" % str(DataLoader.get_load_errors()))

	var lore := DataLoader.get_subclass("college_of_lore")
	var land := DataLoader.get_subclass("circle_of_the_land")
	var devotion := DataLoader.get_subclass("oath_of_devotion")
	_assert.call(not lore.is_empty() and str(lore.get("class_id", "")) == "bard", P + "college_of_lore loads for bard")
	_assert.call(not land.is_empty() and str(land.get("class_id", "")) == "druid", P + "circle_of_the_land loads for druid")
	_assert.call(not devotion.is_empty() and str(devotion.get("class_id", "")) == "paladin", P + "oath_of_devotion loads for paladin")

	# Bard: College of Lore at level 3 -> 3 bonus skill proficiencies + Cutting Words
	var bard := _make_character("le_bard", "bard", 3)
	bard.subclass_id = ""
	bard.skill_proficiencies = ["Performance", "Persuasion", "Deception"]
	_assert.call(ClassProgression.choose_subclass(bard, "college_of_lore"), P + "Bard can choose college_of_lore at level 3")
	_assert.call(bard.has_feature("college_of_lore_bonus_proficiencies"), P + "College of Lore grants Bonus Proficiencies")
	_assert.call(bard.has_feature("college_of_lore_cutting_words"), P + "College of Lore grants Cutting Words")
	_assert.call("college_of_lore_bonus_proficiencies" in ClassProgression.pending_skill_choices(bard), P + "Bonus Proficiencies appears in pending_skill_choices")
	var pick_ok := ClassProgression.choose_skill_proficiency(bard, "college_of_lore_bonus_proficiencies", ["Arcana", "History", "Nature"])
	_assert.call(pick_ok, P + "Bard can pick 3 bonus skills for College of Lore")
	_assert.call("Arcana" in bard.skill_proficiencies and "History" in bard.skill_proficiencies and "Nature" in bard.skill_proficiencies, P + "Chosen 3 College of Lore skills are granted")

	# Druid: Circle of the Land at level 3 and level 5 -> 4 land tables + Land's Aid
	var druid := _make_character("le_druid", "druid", 3)
	druid.subclass_id = ""
	_assert.call(ClassProgression.choose_subclass(druid, "circle_of_the_land"), P + "Druid can choose circle_of_the_land at level 3")
	_assert.call(druid.has_feature("circle_of_the_land_spells"), P + "Circle of the Land grants Circle of the Land Spells at level 3")
	_assert.call(druid.has_feature("circle_of_the_land_lands_aid"), P + "Circle of the Land grants Land's Aid at level 3")
	var land_spells_feat := druid.get_feature("circle_of_the_land_spells")
	var land_options: Dictionary = land_spells_feat.get("effects", [{}])[0].get("land_options", {})
	for biome in ["arid", "polar", "temperate", "tropical"]:
		_assert.call(land_options.has(biome) and land_options[biome].size() == 3, P + "Circle of the Land level 3 defines biome '%s'" % biome)
	while druid.level < 5:
		druid.level_up()
	_assert.call(druid.has_feature("circle_of_the_land_spells_5"), P + "Circle of the Land unlocks level-5 Circle spells")
	var land_spells_5 := druid.get_feature("circle_of_the_land_spells_5")
	var land_options_5: Dictionary = land_spells_5.get("effects", [{}])[0].get("land_options", {})
	_assert.call(land_options_5.get("arid", []) == ["fireball"] and land_options_5.get("polar", []) == ["sleet_storm"] and land_options_5.get("temperate", []) == ["lightning_bolt"] and land_options_5.get("tropical", []) == ["stinking_cloud"], P + "Circle of the Land level-5 biome spells match SRD 2024")
	_assert.call("fireball" in druid.known_spells, P + "Circle of the Land default level-5 spell is always prepared")

	# Paladin: Oath of Devotion preserves L3 and gains L5 always-prepared Aid + Zone of Truth
	var paladin := _make_character("le_paladin", "paladin", 3)
	paladin.subclass_id = ""
	_assert.call(ClassProgression.choose_subclass(paladin, "oath_of_devotion"), P + "Paladin can choose oath_of_devotion at level 3")
	_assert.call(paladin.has_feature("oath_of_devotion_spells") and paladin.has_feature("oath_of_devotion_sacred_weapon"), P + "Oath of Devotion preserves level-3 features")
	_assert.call("protection_from_evil_and_good" in paladin.known_spells and "shield_of_faith" in paladin.known_spells, P + "Oath of Devotion L3 spells are always prepared")
	while paladin.level < 5:
		paladin.level_up()
	_assert.call(paladin.has_feature("oath_of_devotion_spells_5"), P + "Oath of Devotion unlocks level-5 spell feature")
	_assert.call("aid" in paladin.known_spells and "zone_of_truth" in paladin.known_spells, P + "Oath of Devotion L5 always prepares Aid and Zone of Truth")


static func _check_fall_rules_multi_creature_and_descent(_assert: Callable) -> void:
	var feather_fall := DataLoader.get_spell("feather_fall")
	_assert.call(not feather_fall.is_empty(), P + "feather_fall spell record loads")

	# 6 targets rejected without spending Reaction
	var caster := _make_character("le_caster", "wizard", 5)
	var six_entries: Array = []
	for i in range(6):
		six_entries.append(FallRules.create_fall_entry(_make_character("faller_six_%d" % i, "fighter", 3), 120, 0, 30))
	var reject_six := FallRules.cast_slow_descent_reaction(caster, six_entries, feather_fall)
	_assert.call(not bool(reject_six.get("success", true)) and str(reject_six.get("reason", "")) == "too_many_targets", P + "Slow-descent Reaction rejects 6 falling creatures")
	_assert.call(caster.reaction_available, P + "Rejected 6-target cast does not spend caster Reaction")

	# Out-of-range (>60 ft) target rejected without spending Reaction
	var far_entry := FallRules.create_fall_entry(_make_character("faller_far", "fighter", 3), 120, 0, 65)
	var reject_far := FallRules.cast_slow_descent_reaction(caster, [far_entry], feather_fall)
	_assert.call(not bool(reject_far.get("success", true)) and str(reject_far.get("reason", "")) == "out_of_range", P + "Slow-descent Reaction rejects target beyond 60 ft")
	_assert.call(caster.reaction_available, P + "Rejected out-of-range cast does not spend caster Reaction")

	# 5 falling creatures within 60 ft accepted on a single Reaction cast
	var five_entries: Array = []
	for i in range(5):
		five_entries.append(FallRules.create_fall_entry(_make_character("faller_%d" % i, "fighter", 3), 180, 0, 10 * (i + 1)))
	var cast_five := FallRules.cast_slow_descent_reaction(caster, five_entries, feather_fall)
	_assert.call(bool(cast_five.get("success", false)) and int(cast_five.get("protected_count", 0)) == 5, P + "Single Reaction cast protects 5 falling creatures within 60 ft")
	_assert.call(not caster.reaction_available, P + "Successful slow-descent cast spends caster Reaction")
	_assert.call(int(cast_five.get("descent_rate_feet_per_round", 0)) == 60, P + "Descent rate is 60 ft/round")

	# Sustained timed descent: 180 ft at 60 ft/round -> 2 rounds leaves 60 ft, 3rd round lands safely on feet with 0 damage
	var step2 := FallRules.advance_round(five_entries, 2)
	_assert.call(step2.get("still_falling", []).size() == 5, P + "After 2 rounds (120 ft), all 5 creatures are still descending at 60 ft")
	_assert.call(int(five_entries[0].get("altitude_feet", -1)) == 60 and int(five_entries[0].get("remaining_duration_seconds", -1)) == 48, P + "Altitude is 60 ft with 48s remaining after 2 rounds")
	var step3 := FallRules.advance_round(five_entries, 1)
	_assert.call(step3.get("landed_safely", []).size() == 5, P + "On round 3 (180 ft total), all 5 creatures land safely before expiry")
	var first_actor: Character = five_entries[0]["actor"]
	_assert.call(int(five_entries[0].get("fall_damage_taken", -1)) == 0 and not first_actor.has_condition("prone") and first_actor.current_hp == first_actor.max_hp, P + "Safe landing deals 0 damage and leaves creature on its feet (not Prone)")

	# Mid-air expiry: falling from 700 ft with 60s duration (10 rounds * 60 ft = 600 ft covered -> 100 ft remaining -> 10d6 damage)
	var high_caster := _make_character("le_high_caster", "wizard", 5)
	var high_faller := _make_character("le_high_faller", "fighter", 5)
	high_faller.max_hp = 100
	high_faller.current_hp = 100
	var high_entry := FallRules.create_fall_entry(high_faller, 700, 0, 20)
	var high_cast := FallRules.cast_slow_descent_reaction(high_caster, [high_entry], feather_fall)
	_assert.call(bool(high_cast.get("success", false)), P + "High-altitude faller receives slow-descent Reaction")
	var expired := FallRules.advance_round([high_entry], 10, {"fixed_die_value": 3})
	_assert.call("le_high_faller" in expired.get("expired_mid_air", []), P + "Slow descent expires mid-air after 10 rounds from 700 ft")
	_assert.call(bool(high_entry.get("expired_mid_air", false)) and int(high_entry.get("remaining_drop_feet", 0)) == 100, P + "Mid-air expiry records 100 ft remaining drop")
	_assert.call(int(high_entry.get("fall_damage_taken", 0)) == 30 and high_faller.current_hp == 70, P + "Mid-air expiry deals full remaining-height damage (10d6 @ 3 = 30)")
	_assert.call(high_faller.has_condition("prone"), P + "Mid-air expiry fall damage knocks creature Prone")


static func _check_fall_rules_slow_fall_reaction(_assert: Callable) -> void:
	# Monk level 4: reduces falling damage by 5 * 4 = 20
	var monk4 := _make_character("le_monk4", "monk", 4)
	monk4.features.append({
		"id": "monk_slow_fall",
		"name": "Slow Fall",
		"type": "active",
		"action_cost": "reaction",
		"effects": [{"type": "slow_fall", "multiplier": 5, "class_id": "monk"}],
	})
	var res4 := FallRules.apply_fall_damage_reduction_reaction(monk4, 25)
	_assert.call(bool(res4.get("success", false)) and bool(res4.get("reaction_spent", false)), P + "Level-4 Monk spends Reaction for Slow Fall")
	_assert.call(int(res4.get("reduction", 0)) == 20 and int(res4.get("reduced_damage", -1)) == 5 and monk4.current_hp == 75, P + "Level-4 Monk reduces 25 fall damage by 20 to 5")
	_assert.call(monk4.has_condition("prone"), P + "Remaining >0 fall damage still applies Prone")

	# Second fall in same round rejected because Reaction is already spent
	var second_try := FallRules.apply_fall_damage_reduction_reaction(monk4, 15)
	_assert.call(not bool(second_try.get("success", true)) and str(second_try.get("reason", "")) == "no_reaction", P + "Cannot reuse Slow Fall after Reaction is spent")

	# Monk level 5: 5 * 5 = 25 reduction clamps 20 fall damage to 0 and avoids Prone
	var monk5 := _make_character("le_monk5", "monk", 5)
	monk5.features.append({
		"id": "monk_slow_fall",
		"name": "Slow Fall",
		"type": "active",
		"action_cost": "reaction",
		"effects": [{"type": "slow_fall", "multiplier": 5, "class_id": "monk"}],
	})
	var res5 := FallRules.apply_fall_damage_reduction_reaction(monk5, 20)
	_assert.call(bool(res5.get("success", false)) and int(res5.get("reduction", 0)) == 25 and int(res5.get("reduced_damage", -1)) == 0, P + "Level-5 Monk clamps 20 fall damage to 0")
	_assert.call(monk5.current_hp == 80 and not monk5.has_condition("prone"), P + "Clamped 0 fall damage deals no HP loss and avoids Prone")


static func _check_adr0018_neutral_fixtures(_assert: Callable) -> void:
	# ADR-0018 renamed neutral slow-descent spell (zero spell-ID branches)
	var neutral_spell := {
		"id": "fixture:neutral_glider_ward",
		"name": "Glider Ward",
		"slow_descent": {
			"max_targets": 2,
			"range_feet": 30,
			"descent_rate_feet_per_round": 30,
			"duration_seconds": 12,
			"condition": "feather_falling",
		},
	}
	var caster := _make_character("le_neutral_caster", "bard", 3)
	var e1 := FallRules.create_fall_entry(_make_character("le_nf_1", "fighter", 3), 60, 0, 25)
	var e2 := FallRules.create_fall_entry(_make_character("le_nf_2", "fighter", 3), 60, 0, 30)
	var e3 := FallRules.create_fall_entry(_make_character("le_nf_3", "fighter", 3), 60, 0, 15)
	var reject3 := FallRules.cast_slow_descent_reaction(caster, [e1, e2, e3], neutral_spell)
	_assert.call(not bool(reject3.get("success", true)) and str(reject3.get("reason", "")) == "too_many_targets", P + "Neutral slow-descent fixture enforces its declared max_targets=2")
	var accept2 := FallRules.cast_slow_descent_reaction(caster, [e1, e2], neutral_spell)
	_assert.call(bool(accept2.get("success", false)) and int(accept2.get("descent_rate_feet_per_round", 0)) == 30, P + "Neutral slow-descent fixture accepts 2 targets at 30 ft/round")
	var landed := FallRules.advance_round([e1, e2], 2)
	_assert.call(landed.get("landed_safely", []).size() == 2, P + "Neutral slow-descent fixture lands both creatures safely after 2 rounds (60 ft)")

	# ADR-0018 renamed non-Monk actor with generic formula-driven fall_damage_reduction (zero class-ID branches)
	var fighter4 := _make_character("le_neutral_fighter", "fighter", 4)
	fighter4.features.append({
		"id": "fixture:sky_cushion_stance",
		"name": "Sky Cushion Stance",
		"type": "active",
		"action_cost": "reaction",
		"effects": [
			{
				"type": "fall_damage_reduction",
				"amount": {
					"op": "multiply",
					"left": 5,
					"right": {"caster_level": true},
				},
			}
		],
	})
	var neutral_red := FallRules.apply_fall_damage_reduction_reaction(fighter4, 24)
	_assert.call(bool(neutral_red.get("success", false)) and str(neutral_red.get("feature_id", "")) == "fixture:sky_cushion_stance", P + "Neutral non-Monk actor triggers renamed fall_damage_reduction feature")
	_assert.call(int(neutral_red.get("reduction", 0)) == 20 and int(neutral_red.get("reduced_damage", -1)) == 4 and fighter4.current_hp == 76, P + "Neutral formula reduces 24 fall damage by 5*4=20 to 4")

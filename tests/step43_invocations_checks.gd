## Step 43: Remaining SRD 2024 Warlock Eldritch Invocations and 12 core class
## starting equipment package verification.
class_name Step43InvocationsChecks
extends RefCounted

const CORE_CLASSES := [
	"barbarian", "bard", "cleric", "druid", "fighter", "monk",
	"paladin", "ranger", "rogue", "sorcerer", "warlock", "wizard"
]


static func _warlock(at_level: int) -> Character:
	var c := Character.new()
	var scores := AbilityScores.new()
	scores.set_score("CHA", 16)
	c.initialize("Step43 Warlock", "human", "warlock", scores)
	while c.level < at_level:
		c.level_up()
	return c


static func run(_assert: Callable) -> void:
	_check_invocations_loaded(_assert)
	_check_prerequisites(_assert)
	_check_gift_of_the_depths(_assert)
	_check_lessons_of_the_first_ones(_assert)
	_check_investment_of_the_chain_master(_assert)
	_check_core_class_starting_packages(_assert)


static func _check_invocations_loaded(_assert: Callable) -> void:
	var warlock_data := DataLoader.get_character_class("warlock")
	var options: Array = warlock_data.get("eldritch_invocation_options", [])
	var ids: Array[String] = []
	for opt in options:
		ids.append(str(opt.get("id", "")))
	_assert.call("gift_of_the_depths" in ids, "Gift of the Depths loads in warlock.json eldritch_invocation_options")
	_assert.call("lessons_of_the_first_ones" in ids, "Lessons of the First Ones loads in warlock.json eldritch_invocation_options")
	_assert.call("investment_of_the_chain_master" in ids, "Investment of the Chain Master loads in warlock.json eldritch_invocation_options")


static func _check_prerequisites(_assert: Callable) -> void:
	var lvl1 := _warlock(1)
	var avail1 := WarlockRules.available_invocation_selections(lvl1)
	_assert.call(not avail1.has("gift_of_the_depths"), "Level 1 Warlock cannot select Gift of the Depths (requires level 5)")
	_assert.call(not avail1.has("lessons_of_the_first_ones"), "Level 1 Warlock cannot select Lessons of the First Ones (requires level 2)")
	_assert.call(not avail1.has("investment_of_the_chain_master"), "Level 1 Warlock cannot select Investment of the Chain Master (requires level 5 and Pact of the Chain)")

	var lvl5_no_chain := _warlock(5)
	var avail5_no_chain := WarlockRules.available_invocation_selections(lvl5_no_chain)
	_assert.call(avail5_no_chain.has("gift_of_the_depths"), "Level 5 Warlock can select Gift of the Depths")
	_assert.call(avail5_no_chain.has("lessons_of_the_first_ones"), "Level 5 Warlock can select Lessons of the First Ones")
	_assert.call(not avail5_no_chain.has("investment_of_the_chain_master"), "Level 5 Warlock without Pact of the Chain cannot select Investment of the Chain Master")
	_assert.call(not WarlockRules.choose_invocations(lvl5_no_chain, [
		"armor_of_shadows", "eldritch_mind", "fiendish_vigor", "gift_of_the_depths", "investment_of_the_chain_master"
	]), "choose_invocations rejects Investment of the Chain Master without Pact of the Chain")

	var avail5_with_chain := WarlockRules.available_invocation_selections(lvl5_no_chain, ["pact_of_the_chain"])
	_assert.call(avail5_with_chain.has("investment_of_the_chain_master"), "Level 5 Warlock with Pact of the Chain in candidate selections unlocks Investment of the Chain Master")


static func _check_gift_of_the_depths(_assert: Callable) -> void:
	var w := _warlock(5)
	_assert.call(not WarlockRules.can_breathe_medium(w, "water"), "Warlock without Gift of the Depths cannot breathe underwater")
	_assert.call(w.movement_speed_feet("swim") == 0, "Warlock without Gift of the Depths has 0 ft Swim Speed")

	var chosen := WarlockRules.choose_invocations(w, [
		"pact_of_the_blade", "armor_of_shadows", "eldritch_mind", "fiendish_vigor", "gift_of_the_depths"
	])
	_assert.call(chosen, "Level 5 Warlock selects Gift of the Depths")
	_assert.call(WarlockRules.can_breathe_medium(w, "water"), "Gift of the Depths grants underwater breathing")
	_assert.call(w.movement_speed_feet("swim") == w.movement_speed_feet("walk") and w.movement_speed_feet("swim") == 30, "Gift of the Depths grants Swim Speed equal to walking speed")
	_assert.call("water_breathing" in w.known_spells, "Gift of the Depths adds Water Breathing to known_spells")
	_assert.call(WarlockRules.has_invocation_free_cast(w, "water_breathing"), "Gift of the Depths grants a once-per-Long-Rest free cast of Water Breathing")
	_assert.call(WarlockRules.spend_invocation_free_cast(w, "water_breathing"), "Spending Gift of the Depths free Water Breathing cast succeeds once")
	_assert.call(not WarlockRules.has_invocation_free_cast(w, "water_breathing") and not WarlockRules.spend_invocation_free_cast(w, "water_breathing"), "Gift of the Depths free Water Breathing cast cannot be spent twice before Long Rest")
	WarlockRules.restore_invocation_free_casts(w, "short_rest")
	_assert.call(not WarlockRules.has_invocation_free_cast(w, "water_breathing"), "Short Rest does not recharge Gift of the Depths Water Breathing")
	WarlockRules.restore_invocation_free_casts(w, "long_rest")
	_assert.call(WarlockRules.has_invocation_free_cast(w, "water_breathing"), "Long Rest recharges Gift of the Depths Water Breathing")


static func _check_lessons_of_the_first_ones(_assert: Callable) -> void:
	var w := _warlock(2)
	var chosen := WarlockRules.choose_invocations(w, [
		"armor_of_shadows", "lessons_of_the_first_ones", "lessons_of_the_first_ones"
	])
	_assert.call(chosen, "Level 2 Warlock can take repeatable Lessons of the First Ones more than once")
	_assert.call(WarlockRules.pending_invocation_feat_slots(w).size() == 2, "Two Lessons of the First Ones picks create two pending Origin feat slots")

	var first := WarlockRules.choose_invocation_feat(w, "alert")
	_assert.call(first.get("success", false) and "alert" in FeatRules.owned(w), "Lessons of the First Ones grants Alert through FeatRules")
	_assert.call(FeatRules.initiative_benefit(w, "proficiency") and FeatRules.initiative_benefit(w, "willing_exchange"), "Alert granted by Lessons of the First Ones activates its FeatRules initiative benefits")

	var dup := WarlockRules.choose_invocation_feat(w, "alert")
	_assert.call(not dup.get("success", true), "Lessons of the First Ones rejects taking non-repeatable Origin feat Alert twice")

	var second := WarlockRules.choose_invocation_feat(w, "savage_attacker")
	_assert.call(second.get("success", false) and "savage_attacker" in FeatRules.owned(w), "Second Lessons of the First Ones slot grants Savage Attacker")
	_assert.call(WarlockRules.pending_invocation_feat_slots(w).is_empty(), "All Lessons of the First Ones feat slots are fulfilled")
	_assert.call(FeatRules.saved_error(w.to_dict()).is_empty(), "Origin feats granted by Lessons of the First Ones pass FeatRules.saved_error")


static func _check_investment_of_the_chain_master(_assert: Callable) -> void:
	var w := _warlock(5)
	var chosen := WarlockRules.choose_invocations(w, [
		"pact_of_the_chain", "armor_of_shadows", "eldritch_mind", "fiendish_vigor", "investment_of_the_chain_master"
	])
	_assert.call(chosen, "Level 5 Warlock with Pact of the Chain selects Investment of the Chain Master")

	# Cannot drop Pact of the Chain while retaining Investment of the Chain Master.
	w.warlock_invocation_replacement_available = true
	_assert.call(not WarlockRules.choose_invocations(w, [
		"mask_of_many_faces", "armor_of_shadows", "eldritch_mind", "fiendish_vigor", "investment_of_the_chain_master"
	]), "Cannot replace Pact of the Chain while keeping Investment of the Chain Master")

	# Familiar Fly / Swim Speed 40 ft and Warlock spell save DC.
	FamiliarRules.create(w, "imp", "find_familiar", "fiend")
	var familiar := FamiliarRules.character(w)
	_assert.call(familiar != null, "Pact of the Chain familiar materializes cleanly")
	_assert.call(WarlockRules.choose_familiar_movement_mode(w, "swim"), "Investment of the Chain Master accepts Swim Speed choice")
	_assert.call(not WarlockRules.choose_familiar_movement_mode(w, "burrow"), "Investment of the Chain Master rejects invalid movement mode")
	var applied := WarlockRules.apply_familiar_investment(w, familiar)
	_assert.call(applied.get("applied", false) and familiar.movement_speed_feet("swim") == 40, "Investment of the Chain Master grants familiar 40 ft Swim Speed")
	_assert.call(WarlockRules.choose_familiar_movement_mode(w, "fly"), "Investment of the Chain Master accepts Fly Speed choice")
	WarlockRules.apply_familiar_investment(w, familiar)
	_assert.call(familiar.movement_speed_feet("fly") == 40, "Investment of the Chain Master grants familiar 40 ft Fly Speed")

	# Bonus Action command Attack, Necrotic/Radiant damage, Warlock Spell Save DC, Reaction Resistance.
	_assert.call(WarlockRules.familiar_command_attack_cost(w) == "bonus_action", "Investment of the Chain Master sets familiar Attack command cost to bonus_action")
	_assert.call(WarlockRules.choose_familiar_damage_type(w, "radiant") and WarlockRules.resolve_familiar_attack_damage_type(w, "piercing") == "radiant", "Investment of the Chain Master converts familiar physical damage to Radiant")
	_assert.call(WarlockRules.choose_familiar_damage_type(w, "necrotic") and WarlockRules.resolve_familiar_attack_damage_type(w, "slashing") == "necrotic", "Investment of the Chain Master converts familiar physical damage to Necrotic")
	_assert.call(WarlockRules.resolve_familiar_attack_damage_type(w, "poison") == "poison", "Investment of the Chain Master leaves non-physical damage types unchanged")
	_assert.call(not WarlockRules.choose_familiar_damage_type(w, "force"), "Investment of the Chain Master rejects invalid familiar damage type")
	_assert.call(WarlockRules.familiar_save_dc(w, 11) == w.get_spell_save_dc() and w.get_spell_save_dc() == 14, "Investment of the Chain Master uses Warlock spell save DC (8 + 3 + 3 = 14)")

	var resist_ok := WarlockRules.grant_familiar_damage_resistance(w, familiar, 15, true)
	_assert.call(resist_ok.get("success", false) and int(resist_ok.get("damage", -1)) == 7 and resist_ok.get("reaction_spent", false), "Investment of the Chain Master Reaction halves incoming damage to familiar")
	var resist_no_rxn := WarlockRules.grant_familiar_damage_resistance(w, familiar, 15, false)
	_assert.call(not resist_no_rxn.get("success", true) and int(resist_no_rxn.get("damage", -1)) == 15, "Investment of the Chain Master Resistance requires an available Reaction")


static func _check_core_class_starting_packages(_assert: Callable) -> void:
	for class_id in CORE_CLASSES:
		var data := DataLoader.get_character_class(class_id)
		_assert.call(not data.is_empty(), "Core class '%s' loads via DataLoader" % class_id)
		var missing_items: Array[String] = []
		for item_id in data.get("starting_equipment", []):
			if DataLoader.get_item(str(item_id)).is_empty():
				missing_items.append(str(item_id))
		for alt in data.get("starting_equipment_alternatives", []):
			for item_id in alt.get("items", []):
				if DataLoader.get_item(str(item_id)).is_empty():
					missing_items.append(str(item_id))
		for slot in data.get("starting_equipment_choices", []):
			for item_id in slot.get("from", []):
				if DataLoader.get_item(str(item_id)).is_empty():
					missing_items.append(str(item_id))
		_assert.call(missing_items.is_empty(), "Core class '%s' starting equipment references only valid DataLoader items (missing: %s)" % [class_id, ", ".join(missing_items)])

		var options := ClassProgression.equipment_options(class_id)
		_assert.call("equipment" in options and options.size() >= 2, "Core class '%s' has Option A equipment and at least one alternative/gold option" % class_id)

		for opt in options:
			var choices := ClassProgression.default_creation_choices(class_id, "human")
			choices["equipment"] = opt
			var err := ClassProgression.creation_choices_error(class_id, "human", choices)
			_assert.call(err.is_empty(), "Core class '%s' option '%s' passes creation preflight (%s)" % [class_id, opt, err])
			var c := Character.new()
			c.initialize("Check %s %s" % [class_id, opt], "human", class_id, AbilityScores.new(), str(opt), choices)
			var expected_gold := ClassProgression.creation_starting_gold(class_id, choices)
			_assert.call(c.inventory.gold == expected_gold, "Core class '%s' option '%s' starts with %d GP" % [class_id, opt, expected_gold])

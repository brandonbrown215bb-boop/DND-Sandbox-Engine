## ADR-0018 checks: UI scripts resolve class & feature capabilities from loaded data,
## not hardcoded class_id or feature_id branches.
class_name UiDataDrivenChecks
extends RefCounted

const CharacterCreationScript := preload("res://src/ui/character_creation/character_creation.gd")


static func _make_character(class_id: String, level: int = 1) -> Character:
	var scores := AbilityScores.new()
	scores.from_dict({"STR": 14, "DEX": 14, "CON": 14, "INT": 14, "WIS": 14, "CHA": 14})
	var c := Character.new()
	c.initialize("Fixture %s" % class_id, "human", class_id, scores)
	c.character_id = "fixture:ui:%s:%d" % [class_id, c.get_instance_id()]
	while c.level < level:
		c.level_up()
	return c


static func _custom_character(custom_class_id: String, custom_features: Array) -> Character:
	var c := Character.new()
	c.character_name = "Custom %s" % custom_class_id
	c.character_id = "fixture:ui:custom:%s:%d" % [custom_class_id, c.get_instance_id()]
	c.race_id = "human"
	c.class_id = custom_class_id
	c.level = 5
	c.ability_scores = AbilityScores.new()
	c.ability_scores.from_dict({"STR": 14, "DEX": 14, "CON": 14, "INT": 14, "WIS": 14, "CHA": 14})
	c.features.clear()
	for feat in custom_features:
		if feat is Dictionary:
			c.features.append(feat.duplicate(true))
	return c


static func run(_assert: Callable) -> void:
	_check_character_creation_queries(_assert)
	_check_class_training_queries(_assert)
	_check_character_sheet_data_driven(_assert)
	_check_event_dialog_queries(_assert)


static func _check_character_creation_queries(_assert: Callable) -> void:
	var bard := DataLoader.get_character_class("bard")
	var cleric := DataLoader.get_character_class("cleric")
	var druid := DataLoader.get_character_class("druid")
	var monk := DataLoader.get_character_class("monk")

	_assert.call(CharacterCreationScript.uses_musical_instrument_tools(bard), "Bard data resolves musical instrument tool capability")
	_assert.call(not CharacterCreationScript.uses_musical_instrument_tools(monk), "Monk data does not report musical instrument focus capability")
	_assert.call(CharacterCreationScript.has_special_training_step(bard), "Bard data opts into Training & gear step label")
	_assert.call(CharacterCreationScript.equipment_step_title(bard) == "Step 5: Skills, Instruments and Equipment", "Bard data produces instrument equipment step title")
	_assert.call(CharacterCreationScript.tool_choice_heading(bard) == "Choose three instrument proficiencies", "Bard data produces instrument proficiency heading")
	_assert.call(CharacterCreationScript.tool_choice_placeholder(bard) == "Choose an instrument proficiency", "Bard data produces instrument proficiency placeholder")

	var cleric_choice: Dictionary = CharacterCreationScript.creation_feature_choice(cleric)
	_assert.call(str(cleric_choice.get("id", "")) == "cleric_divine_order" and CharacterCreationScript.creation_feature_choice_option_ids(cleric_choice) == ["protector", "thaumaturge"], "Cleric data resolves level-1 creation feature choice and options")
	_assert.call(CharacterCreationScript.equipment_step_title(cleric) == "Step 5: Divine Order, Skills and Equipment", "Cleric data produces Divine Order step title")
	_assert.call(CharacterCreationScript.has_special_training_step(cleric), "Cleric data opts into Training & gear step label")
	_assert.call(CharacterCreationScript.creation_feature_choice(druid).is_empty(), "Druid data does not force Primal Order during character creation")

	# ADR-0018: renamed/custom classes with matching JSON structure resolve identically.
	var renamed_minstrel := {
		"id": "skald_minstrel",
		"name": "Skald Minstrel",
		"spellcasting_focus_kinds": ["musical_instrument"],
		"tool_choices": {"pick": 2, "from": ["lute", "drum", "horn"]},
	}
	_assert.call(CharacterCreationScript.uses_musical_instrument_tools(renamed_minstrel), "Renamed musical-focus class resolves instrument tool capability")
	_assert.call(CharacterCreationScript.has_special_training_step(renamed_minstrel), "Renamed musical-focus class opts into Training & gear step")
	_assert.call(CharacterCreationScript.tool_choice_heading(renamed_minstrel) == "Choose 2 instrument proficiencies", "Renamed musical-focus class formats instrument count from data")

	var renamed_templar := {
		"id": "sun_templar",
		"name": "Sun Templar",
		"features_by_level": {
			"1": [
				{
					"id": "templar_vow",
					"name": "Sacred Vow",
					"creation_choice": true,
					"effects": [
						{
							"type": "feature_choice",
							"options": [
								{"id": "vanguard", "name": "Vanguard", "effects": [{"type": "proficiency_grant", "weapon_proficiencies": ["martial"], "armor_proficiencies": ["heavy"]}]},
								{"id": "oracle", "name": "Oracle", "effects": [{"type": "spellcasting_capacity_bonus", "kind": "cantrips", "amount": 1}]},
							],
						}
					],
				}
			]
		},
	}
	var templar_choice: Dictionary = CharacterCreationScript.creation_feature_choice(renamed_templar)
	_assert.call(str(templar_choice.get("id", "")) == "templar_vow" and CharacterCreationScript.creation_feature_choice_option_ids(templar_choice) == ["vanguard", "oracle"], "Renamed class with creation_choice resolves its level-1 feature choice without class-ID branches")
	_assert.call(CharacterCreationScript.equipment_step_title(renamed_templar) == "Step 5: Sacred Vow, Skills and Equipment", "Renamed class step title uses feature name from JSON")
	_assert.call(CharacterCreationScript.creation_feature_option_label(templar_choice["options"][0]).contains("Vanguard") and CharacterCreationScript.creation_feature_option_label(templar_choice["options"][0]).contains("Heavy Armor"), "Creation feature option label derives summary from option effects")


static func _check_class_training_queries(_assert: Callable) -> void:
	var wizard := _make_character("wizard", 1)
	var druid_l1 := _make_character("druid", 1)
	var druid_l2 := _make_character("druid", 2)
	var barb_l11 := _make_character("barbarian", 11)
	var fighter := _make_character("fighter", 1)
	var warlock_l11 := _make_character("warlock", 11)
	var sorcerer_l2 := _make_character("sorcerer", 2)

	_assert.call(ClassTraining.has_spellbook_casting(wizard), "Wizard resolves spellbook casting capability")
	_assert.call(not ClassTraining.has_wild_shape(druid_l1) and ClassTraining.has_wild_shape(druid_l2), "Druid resolves wild shape capability only once the feature is owned")
	_assert.call(ClassTraining.has_relentless_rage(barb_l11), "Level 11 Barbarian resolves Relentless Rage capability")
	_assert.call(ClassTraining.has_fighter_training(fighter) and not ClassTraining.has_fighter_training(barb_l11), "Fighter resolves fighter training capability while Barbarian uses shared weapon mastery")
	_assert.call(ClassTraining.has_invocations(warlock_l11) and ClassTraining.has_mystic_arcanum(warlock_l11), "Level 11 Warlock resolves invocations and Mystic Arcanum from feature effects")
	_assert.call(ClassTraining.has_font_of_magic(sorcerer_l2), "Level 2 Sorcerer resolves Font of Magic from feature effects")

	# ADR-0018: renamed custom classes and features resolve identically.
	var custom_archivist := _custom_character("archivist", [
		{"id": "archivist_grimoire", "name": "Grimoire", "effects": [{"type": "wizard_ritual_casting"}]},
		{"id": "archivist_mastery", "name": "Mastery", "effects": [{"type": "wizard_spell_mastery"}]},
		{"id": "archivist_signature", "name": "Signature", "effects": [{"type": "wizard_signature_spells"}]},
	])
	_assert.call(ClassTraining.has_spellbook_casting(custom_archivist) and ClassTraining.setup_hint(custom_archivist).contains("spellbook"), "Renamed spellbook class resolves spellbook capability and setup hint")

	var custom_shifter := _custom_character("forest_shifter", [
		{"id": "forest_shift", "name": "Forest Shift", "effects": [{"type": "wild_shape"}]},
	])
	_assert.call(ClassTraining.has_wild_shape(custom_shifter) and ClassTraining.setup_hint(custom_shifter).contains("Beast form"), "Renamed wild-shape feature resolves wild shape capability and setup hint")

	var custom_berserker := _custom_character("iron_berserker", [
		{"id": "undying_fury", "name": "Undying Fury", "effects": [{"type": "relentless_rage"}]},
	])
	_assert.call(ClassTraining.has_relentless_rage(custom_berserker), "Renamed relentless_rage feature resolves Relentless Rage toggle")

	var panel := ClassTraining.new()
	panel.configure(custom_berserker, func(): pass)
	var found_toggle := false
	for child in panel.get_children():
		if child is CheckBox and child.text.contains("Relentless Rage"):
			found_toggle = true
	panel.free()
	_assert.call(found_toggle, "ClassTraining renders Relentless Rage toggle for renamed feature without feature-ID branch")

	var custom_knight := _custom_character("banner_knight", [
		{"id": "knight_style", "name": "Knight Style", "resolver": "fighter_rules", "effects": []},
	])
	_assert.call(ClassTraining.has_fighter_training(custom_knight), "Renamed class with fighter_rules resolver resolves fighter training capability")

	var custom_occultist := _custom_character("star_occultist", [
		{"id": "star_boons", "name": "Star Boons", "effects": [{"type": "warlock_invocations"}]},
		{"id": "star_arcanum", "name": "Star Arcanum", "effects": [{"type": "warlock_mystic_arcanum", "spell_level": 6}]},
	])
	_assert.call(ClassTraining.has_invocations(custom_occultist) and ClassTraining.has_mystic_arcanum(custom_occultist), "Renamed occultist resolves invocations and Mystic Arcanum from effects")

	var custom_weaver := _custom_character("ley_weaver", [
		{"id": "ley_font", "name": "Ley Font", "effects": [{"type": "sorcerer_font_of_magic"}]},
		{"id": "ley_twists", "name": "Ley Twists", "effects": [{"type": "metamagic"}]},
	])
	custom_weaver.sorcerer_metamagic_pending = 2
	_assert.call(ClassTraining.has_font_of_magic(custom_weaver) and ClassTraining.has_metamagic_choices(custom_weaver), "Renamed spellweaver resolves Font of Magic and Metamagic from effects")


static func _check_character_sheet_data_driven(_assert: Callable) -> void:
	var prev_test_mode := GameManager.test_mode
	GameManager.test_mode = true

	var custom_shifter := _custom_character("forest_shifter", [
		{"id": "forest_shift", "name": "Forest Shift", "effects": [{"type": "wild_shape"}]},
	])
	CharacterSheet.show_sheet(custom_shifter)
	var has_wild_shape_btn := false
	if CharacterSheet._content != null:
		for child in CharacterSheet._content.get_children():
			if child is Button and child.text == "Use Wild Shape":
				has_wild_shape_btn = true
	_assert.call(has_wild_shape_btn, "CharacterSheet shows Wild Shape button for renamed wild_shape feature")

	var custom_knight := _custom_character("banner_knight", [
		{"id": "knight_style", "name": "Knight Style", "resolver": "fighter_rules", "effects": []},
	])
	custom_knight.fighter_training = {"styles": ["defense"], "masteries": [], "asi_spent": 0, "boon": "", "style_swap": false, "mastery_swaps": 0, "auto_indomitable": true, "auto_inspiration": false, "auto_peerless": true, "creation": false, "skills": ["Athletics", "Perception"]}
	CharacterSheet.show_sheet(custom_knight)
	var has_fighter_panel := false
	if CharacterSheet._content != null:
		for child in CharacterSheet._content.get_children():
			if child is FighterTraining:
				has_fighter_panel = true
	_assert.call(has_fighter_panel, "CharacterSheet mounts FighterTraining for renamed class with fighter_rules capability")

	CharacterSheet.close_sheet()
	CharacterSheet.teardown_for_tests()
	GameManager.test_mode = prev_test_mode


static func _check_event_dialog_queries(_assert: Callable) -> void:
	# Existing core features
	var barb := _make_character("barbarian", 3)
	_assert.call(EventDialog.ability_override_offer(barb, "DEX", "Acrobatics").is_empty(), "Primal Knowledge offer stays hidden when Barbarian is not raging")
	barb.add_condition("raging", 2)
	var barb_offer := EventDialog.ability_override_offer(barb, "DEX", "Acrobatics")
	_assert.call(str(barb_offer.get("feature_id", "")) == "barbarian_primal_knowledge" and str(barb_offer.get("ability", "")) == "STR", "Raging Barbarian resolves ability_check_override offer from feature data")

	var fighter := _make_character("fighter", 2)
	var fighter_offer := EventDialog.failed_check_bonus_die_offer(fighter)
	_assert.call(str(fighter_offer.get("feature_id", "")) == "fighter_tactical_mind" and str(fighter_offer.get("resource_id", "")) == "fighter_second_wind" and int(fighter_offer.get("sides", 0)) == 10, "Level 2 Fighter resolves Tactical Mind bonus die offer and Second Wind resource")

	var rogue := _make_character("rogue", 20)
	var rogue_offer := EventDialog.failed_check_nat20_offer(rogue)
	_assert.call(str(rogue_offer.get("feature_id", "")) == "rogue_stroke_of_luck" and str(rogue_offer.get("resource_id", "")) == "rogue_stroke_of_luck", "Level 20 Rogue resolves Stroke of Luck nat-20 offer from effect data")

	# ADR-0018: renamed/custom features with matching effects resolve without feature-ID branches.
	var custom_override := _custom_character("mystic_scout", [
		{
			"id": "feral_focus",
			"name": "Feral Focus",
			"passive_effects": [
				{"type": "ability_check_override", "ability": "WIS", "skills": ["Athletics"]},
			],
		}
	])
	var custom_override_offer := EventDialog.ability_override_offer(custom_override, "STR", "Athletics")
	_assert.call(str(custom_override_offer.get("feature_id", "")) == "feral_focus" and str(custom_override_offer.get("ability", "")) == "WIS", "Renamed ability_check_override feature resolves in EventDialog")

	var custom_bonus := _custom_character("tactician", [
		{
			"id": "cunning_insight",
			"name": "Cunning Insight",
			"effects": [
				{"type": "failed_check_bonus_die", "sides": 8, "resource_id": "insight_pool", "pay_on_success_only": true},
			],
		}
	])
	custom_bonus.feature_uses["insight_pool"] = 1
	var custom_bonus_offer := EventDialog.failed_check_bonus_die_offer(custom_bonus)
	_assert.call(str(custom_bonus_offer.get("feature_id", "")) == "cunning_insight" and int(custom_bonus_offer.get("sides", 0)) == 8 and str(custom_bonus_offer.get("resource_id", "")) == "insight_pool", "Renamed failed_check_bonus_die feature resolves in EventDialog")

	var custom_nat20 := _custom_character("fate_spinner", [
		{
			"id": "destiny_turn",
			"name": "Destiny Turn",
			"effects": [{"type": "stroke_of_luck"}],
		}
	])
	custom_nat20.feature_uses["destiny_turn"] = 1
	var custom_nat20_offer := EventDialog.failed_check_nat20_offer(custom_nat20)
	_assert.call(str(custom_nat20_offer.get("feature_id", "")) == "destiny_turn" and str(custom_nat20_offer.get("resource_id", "")) == "destiny_turn", "Renamed stroke_of_luck feature resolves in EventDialog")

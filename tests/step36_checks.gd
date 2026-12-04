## Step 36 / CXM-69 checks: Crown companion 2024 origins, stable 4-slot roster,
## level 3/4/5 progression, fragment ownership agreement, and Crown corpse knowledge.
class_name Step36Checks
extends RefCounted


static func run(_assert: Callable) -> void:
	var saved_party := PartyManager.serialize()
	var saved_players := PlayerManager.players.duplicate(true)
	var saved_active_player := PlayerManager.active_player_index
	var saved_campaign := GameManager.active_campaign.duplicate(true)
	var saved_recruited := GameManager.recruited_companions.duplicate()
	var saved_dismissed := GameManager.dismissed_companions.duplicate()
	var saved_elapsed := GameManager.campaign_elapsed_seconds

	_check_companion_origins_and_fixed_scores(_assert)
	_check_recruit_dismiss_swap_reload(_assert)
	_check_level_progression_and_subclasses(_assert)
	_check_full_party_refusal_and_fragments(_assert)
	_check_crown_corpse_knowledge(_assert)

	GameManager.active_campaign = saved_campaign
	GameManager.recruited_companions.assign(saved_recruited)
	GameManager.dismissed_companions.assign(saved_dismissed)
	GameManager.campaign_elapsed_seconds = saved_elapsed
	PlayerManager.players = saved_players
	PlayerManager.active_player_index = saved_active_player
	PartyManager.deserialize(saved_party)


static func _setup_crown_session(player_count: int = 1) -> Dictionary:
	var campaign := DataLoader.get_campaign("the_lost_crown")
	GameManager.active_campaign = campaign.duplicate(true)
	GameManager.recruited_companions.clear()
	GameManager.dismissed_companions.clear()
	PlayerManager.reset()
	PartyManager.reset()
	for idx in player_count:
		var hero := Character.new()
		var scores := AbilityScores.new()
		scores.from_dict({"STR": 16, "DEX": 12, "CON": 14, "INT": 10, "WIS": 10, "CHA": 10})
		hero.initialize("Hero %d" % (idx + 1), "human", "fighter", scores)
		hero.character_id = "step36_hero_%d" % idx
		PlayerManager.add_player("Hero %d" % (idx + 1))
		PlayerManager.set_player_character(idx, hero)
		PartyManager.register_player_character(idx, hero)
	PartyManager.initialize_campaign_companions(campaign.get("companions", {}))
	return campaign


static func _scores_dict(c: Character) -> Dictionary:
	var out := {}
	for ability in AbilityScores.ABILITIES:
		out[ability] = c.ability_scores.get_permanent_score(ability)
	return out


static func _check_companion_origins_and_fixed_scores(_assert: Callable) -> void:
	var campaign := _setup_crown_session(1)
	var expected := {
		"aldric": {
			"race_id": "dwarf",
			"class_id": "cleric",
			"background_id": "acolyte",
			"origin_feat": "magic_initiate|cleric",
			"subclass_id": "life_domain",
			"scores": {"STR": 12, "DEX": 10, "CON": 14, "INT": 10, "WIS": 16, "CHA": 10},
			"skills": ["Medicine", "Persuasion", "Insight", "Religion"],
		},
		"mira": {
			"race_id": "elf",
			"class_id": "ranger",
			"background_id": "soldier",
			"origin_feat": "savage_attacker",
			"subclass_id": "hunter",
			"scores": {"STR": 10, "DEX": 16, "CON": 12, "INT": 10, "WIS": 14, "CHA": 10},
			"skills": ["Nature", "Stealth", "Survival", "Athletics", "Intimidation", "Perception", "Insight"],
		},
		"rowan": {
			"race_id": "human",
			"class_id": "rogue",
			"background_id": "criminal",
			"origin_feat": "alert",
			"subclass_id": "thief",
			"scores": {"STR": 10, "DEX": 16, "CON": 12, "INT": 14, "WIS": 10, "CHA": 12},
			"skills": ["Acrobatics", "Deception", "Investigation", "Perception", "Sleight of Hand", "Stealth", "Insight"],
		},
	}

	var snapshots := {}
	for comp_id in expected:
		var spec: Dictionary = expected[comp_id]
		var c := PartyManager.get_companion_character(comp_id)
		_assert.call(c != null, "Step 36 initializes Crown companion %s" % comp_id)
		if c == null:
			continue
		_assert.call(
			c.race_id == spec.race_id and c.class_id == spec.class_id and c.background_id == spec.background_id and c.origin_feat == spec.origin_feat,
			"Step 36 %s keeps identity and 2024 background (%s / %s)" % [comp_id, spec.background_id, spec.origin_feat]
		)
		_assert.call(
			_scores_dict(c) == spec.scores,
			"Step 36 %s preserves exact fixed ability scores with zero double ASI" % comp_id
		)
		var has_all_skills := true
		for skill in spec.skills:
			if skill not in c.skill_proficiencies:
				has_all_skills = false
				break
		_assert.call(has_all_skills, "Step 36 %s holds expected class, background, and species skills" % comp_id)
		_assert.call(
			c.subclass_id.is_empty() and PartyManager.get_companion_planned_subclass(comp_id) == spec.subclass_id,
			"Step 36 %s defers subclass %s until subclass level 3" % [comp_id, spec.subclass_id]
		)
		var dto := c.to_dict()
		_assert.call(
			BackgroundRules.saved_error(dto).is_empty() and ClassProgression.saved_choices_error(dto).is_empty(),
			"Step 36 %s passes background and progression save validation" % comp_id
		)
		snapshots[comp_id] = {
			"id": c.character_id,
			"scores": _scores_dict(c),
			"backpack": c.inventory.backpack.size(),
			"gold": c.inventory.gold,
		}

	var mira := PartyManager.get_companion_character("mira")
	_assert.call(
		mira != null and str(SpeciesRules.get_state(mira).get("lineage", "")) == "wood_elf" and mira.speed >= 7,
		"Step 36 Mira applies Wood Elf 2024 lineage and speed"
	)
	var rowan := PartyManager.get_companion_character("rowan")
	_assert.call(
		rowan != null and SpeciesRules.has_species_origin_feat(rowan, "savage_attacker"),
		"Step 36 Rowan keeps Human Versatile origin feat alongside Criminal Alert"
	)
	var aldric_prog := PartyManager.get_companion_spell_progression("aldric")
	_assert.call(
		str(aldric_prog.get("casting_ability", "")) == "WIS" and aldric_prog.get("prepared_by_level", {}).has("3"),
		"Step 36 Aldric exposes spell progression metadata"
	)

	# Re-running initialize_campaign_companions must be a no-op (no duplicate packages or ASIs).
	PartyManager.initialize_campaign_companions(campaign.get("companions", {}))
	for comp_id in snapshots:
		var c := PartyManager.get_companion_character(comp_id)
		var snap: Dictionary = snapshots[comp_id]
		_assert.call(
			c != null and c.character_id == snap.id and _scores_dict(c) == snap.scores and c.inventory.backpack.size() == snap.backpack and c.inventory.gold == snap.gold,
			"Step 36 re-initializing campaign companions does not duplicate packages or ASIs for %s" % comp_id
		)


static func _check_recruit_dismiss_swap_reload(_assert: Callable) -> void:
	_setup_crown_session(1)
	var aldric := PartyManager.get_companion_character("aldric")
	var rowan := PartyManager.get_companion_character("rowan")
	var aldric_id := aldric.character_id
	var aldric_scores := _scores_dict(aldric)
	var aldric_items := aldric.inventory.backpack.size()
	var aldric_gold_before := aldric.inventory.gold

	_assert.call(PartyManager.recruit_companion("aldric", 0), "Step 36 recruits Aldric into open slot")
	aldric.inventory.gold = aldric_gold_before + 17
	aldric.current_hp = maxi(1, aldric.max_hp - 3)
	var expected_hp := aldric.current_hp
	var expected_gold := aldric.inventory.gold

	_assert.call(PartyManager.dismiss_companion("aldric"), "Step 36 dismisses Aldric cleanly")
	_assert.call(PartyManager.get_companion_state("aldric") == "dismissed" and PartyManager.get_companion_slot_id("aldric").is_empty(), "Step 36 clears Aldric's slot on dismiss")
	_assert.call(
		aldric.character_id == aldric_id and _scores_dict(aldric) == aldric_scores and aldric.inventory.backpack.size() == aldric_items and aldric.inventory.gold == expected_gold and aldric.current_hp == expected_hp,
		"Step 36 dismiss preserves Aldric's exact identity, scores, gear, gold, and HP"
	)

	_assert.call(PartyManager.recruit_companion("aldric", 0), "Step 36 re-recruits dismissed Aldric")
	_assert.call(
		aldric.character_id == aldric_id and _scores_dict(aldric) == aldric_scores and aldric.inventory.backpack.size() == aldric_items and aldric.inventory.gold == expected_gold and aldric.current_hp == expected_hp,
		"Step 36 re-recruit does not re-apply starting package or background ASI"
	)

	var rowan_id := rowan.character_id
	var rowan_scores := _scores_dict(rowan)
	var rowan_items := rowan.inventory.backpack.size()
	var rowan_gold := rowan.inventory.gold
	var aldric_slot := PartyManager.get_companion_slot_id("aldric")

	_assert.call(PartyManager.replace_companion("aldric", "rowan", 0), "Step 36 swaps Aldric out for Rowan in-place")
	_assert.call(
		PartyManager.get_companion_state("aldric") == "dismissed" and PartyManager.get_companion_state("rowan") == "recruited" and PartyManager.get_companion_slot_id("rowan") == aldric_slot,
		"Step 36 swap preserves slot stability without intermediate over-capacity"
	)
	_assert.call(
		rowan.character_id == rowan_id and _scores_dict(rowan) == rowan_scores and rowan.inventory.backpack.size() == rowan_items and rowan.inventory.gold == rowan_gold,
		"Step 36 swap preserves incoming Rowan's exact identity, scores, gear, and gold"
	)

	# Checkpoint serialize / deserialize round-trip.
	var saved := PartyManager.serialize()
	PartyManager.deserialize(saved)
	var restored_aldric := PartyManager.get_companion_character("aldric")
	var restored_rowan := PartyManager.get_companion_character("rowan")
	_assert.call(
		restored_aldric != null and restored_aldric.character_id == aldric_id and _scores_dict(restored_aldric) == aldric_scores and restored_aldric.inventory.gold == expected_gold and restored_aldric.inventory.backpack.size() == aldric_items and restored_aldric.background_id == "acolyte",
		"Step 36 reload preserves dismissed Aldric without re-applying ASI or starting package"
	)
	_assert.call(
		restored_rowan != null and restored_rowan.character_id == rowan_id and _scores_dict(restored_rowan) == rowan_scores and restored_rowan.inventory.gold == rowan_gold and restored_rowan.inventory.backpack.size() == rowan_items and restored_rowan.background_id == "criminal" and PartyManager.get_companion_slot_id("rowan") == aldric_slot,
		"Step 36 reload preserves active Rowan's slot, identity, scores, gear, and background"
	)


static func _check_level_progression_and_subclasses(_assert: Callable) -> void:
	_setup_crown_session(1)
	var expected_subclasses := {
		"aldric": "life_domain",
		"mira": "hunter",
		"rowan": "thief",
	}
	for comp_id in expected_subclasses:
		var c := PartyManager.get_companion_character(comp_id)
		var base_scores := _scores_dict(c)
		var base_items := c.inventory.backpack.size()

		_assert.call(PartyManager.advance_companion_level(comp_id) and c.level == 2, "Step 36 advances %s to level 2" % comp_id)
		_assert.call(c.subclass_id.is_empty(), "Step 36 keeps %s subclass empty at level 2" % comp_id)

		_assert.call(PartyManager.advance_companion_level(comp_id) and c.level == 3, "Step 36 advances %s to level 3" % comp_id)
		_assert.call(c.subclass_id == expected_subclasses[comp_id], "Step 36 activates %s subclass %s at level 3" % [comp_id, expected_subclasses[comp_id]])

		_assert.call(PartyManager.advance_companion_level(comp_id) and c.level == 4, "Step 36 advances %s to level 4" % comp_id)
		_assert.call(PartyManager.advance_companion_level(comp_id) and c.level == 5, "Step 36 advances %s to level 5" % comp_id)
		_assert.call(
			_scores_dict(c) == base_scores and c.inventory.backpack.size() == base_items and c.subclass_id == expected_subclasses[comp_id],
			"Step 36 level 3/4/5 progression keeps %s subclass, fixed scores, and zero duplicate starting gear" % comp_id
		)
		var dto := c.to_dict()
		_assert.call(
			BackgroundRules.saved_error(dto).is_empty() and ClassProgression.saved_choices_error(dto).is_empty(),
			"Step 36 level 5 %s passes save validation" % comp_id
		)

	var mira := PartyManager.get_companion_character("mira")
	var mira_species_spells: Dictionary = SpeciesRules.get_state(mira).get("granted_spells", {})
	_assert.call(
		mira_species_spells.has("longstrider") and mira_species_spells.has("pass_without_trace"),
		"Step 36 Mira gains Wood Elf level-3 and level-5 lineage spells on advancement"
	)

	var saved := PartyManager.serialize()
	PartyManager.deserialize(saved)
	for comp_id in expected_subclasses:
		var restored := PartyManager.get_companion_character(comp_id)
		_assert.call(
			restored != null and restored.level == 5 and restored.subclass_id == expected_subclasses[comp_id],
			"Step 36 reload preserves level 5 %s and subclass %s" % [comp_id, expected_subclasses[comp_id]]
		)


static func _check_full_party_refusal_and_fragments(_assert: Callable) -> void:
	_setup_crown_session(2)
	_assert.call(PartyManager.recruit_companion("aldric", 0), "Step 36 recruits Aldric into slot 2")
	_assert.call(PartyManager.recruit_companion("mira", 1), "Step 36 recruits Mira into slot 3")
	_assert.call(PartyManager.get_empty_slot_count() == 0 and PartyManager.get_active_characters().size() == 4, "Step 36 fills all 4 party slots")

	var slots_before := PartyManager.party_slots.duplicate(true)
	var rowan := PartyManager.get_companion_character("rowan")
	var rowan_scores := _scores_dict(rowan)
	var rowan_gold := rowan.inventory.gold

	_assert.call(not PartyManager.recruit_companion("rowan", 0), "Step 36 refuses recruiting Rowan when party is full")
	_assert.call(
		PartyManager.party_slots == slots_before and PartyManager.get_companion_state("rowan") == "available" and PartyManager.get_companion_character("rowan") == rowan and _scores_dict(rowan) == rowan_scores and rowan.inventory.gold == rowan_gold and "rowan" not in GameManager.recruited_companions,
		"Step 36 full-party recruit refusal mutates no seats and loses no companion data"
	)

	# Crown fragment ownership agrees with active party membership.
	var aldric := PartyManager.get_companion_character("aldric")
	aldric.inventory.add_item("crown_fragment")
	_assert.call(
		PartyManager.count_active_item("crown_fragment") == 1 and GameManager.get_campaign_objectives().any(func(line): return "(1/3)" in line),
		"Step 36 active companion's Crown fragment counts toward active party objective"
	)
	_assert.call(PartyManager.dismiss_companion("aldric"), "Step 36 dismisses fragment-holding Aldric")
	_assert.call(
		PartyManager.count_active_item("crown_fragment") == 0 and GameManager.get_campaign_objectives().any(func(line): return "(0/3)" in line) and aldric.inventory.count_item("crown_fragment") == 1,
		"Step 36 dismissed Aldric retains his Crown fragment while inactive objective count drops to 0/3"
	)
	_assert.call(PartyManager.recruit_companion("aldric", 0), "Step 36 re-recruits Aldric with his Crown fragment")
	_assert.call(
		PartyManager.count_active_item("crown_fragment") == 1 and GameManager.get_campaign_objectives().any(func(line): return "(1/3)" in line),
		"Step 36 re-recruiting Aldric restores the exact Crown fragment to the objective count"
	)


static func _check_crown_corpse_knowledge(_assert: Callable) -> void:
	GameManager.campaign_elapsed_seconds = 0
	var campaign := DataLoader.get_campaign("the_lost_crown")
	var dungeons: Dictionary = campaign.get("dungeons", {})
	var targets := [
		{"dungeon": "ruins_of_ashvale", "corpse": "fallen_guard_bones", "question": "guardian", "snippet": "wight"},
		{"dungeon": "caverns_of_gloom", "corpse": "gloom_scout_remains", "question": "chieftain", "snippet": "Skullcrush"},
		{"dungeon": "tower_of_the_lich", "corpse": "tower_adventurer_remains", "question": "lich", "snippet": "Lich King"},
	]

	for entry in targets:
		var room_def: Dictionary = dungeons.get(entry.dungeon, {}).get("tactical_rooms", {}).get("1", {})
		_assert.call(not room_def.is_empty(), "Step 36 %s defines tactical room 1" % entry.dungeon)
		var caster := Character.new()
		var scores := AbilityScores.new()
		scores.from_dict({"STR": 12, "DEX": 10, "CON": 14, "INT": 10, "WIS": 16, "CHA": 10})
		caster.initialize("Speaker", "dwarf", "cleric", scores)
		caster.character_id = "step36_speaker_%s" % entry.dungeon
		caster.known_spells.assign(["speak_with_dead"])
		caster.spell_slots = {"3": 1}
		caster.inventory.unequip(Inventory.Slot.SHIELD)
		caster.inventory.add_item("component_pouch")

		var room := LocalRoomRules.create(room_def, [caster])
		var body := LocalRoomRules.get_object(room, entry.corpse)
		_assert.call(
			not body.is_empty() and KnowledgeRules.corpse_error(body).is_empty() and KnowledgeRules.dead_questions(body).size() >= 2,
			"Step 36 %s corpse '%s' has valid authored Speak with Dead knowledge" % [entry.dungeon, entry.corpse]
		)
		# Place caster adjacent to the remains within 10 ft.
		var pos := LocalRoomRules.coord(body.get("position", [0, 0]))
		room["party_positions"][caster.character_id] = [pos.x - 1, pos.y]
		var cast := LocalRoomSpellEffects.cast(room, caster, "speak_with_dead", entry.corpse, [caster])
		_assert.call(cast.get("success", false), "Step 36 Speak with Dead succeeds on %s/%s" % [entry.dungeon, entry.corpse])
		var answer := LocalRoomDead.ask(room, caster, entry.corpse, entry.question)
		_assert.call(
			answer.get("success", false) and entry.snippet in str(answer.get("message", "")),
			"Step 36 Speak with Dead returns authored campaign answer for %s/%s" % [entry.dungeon, entry.corpse]
		)

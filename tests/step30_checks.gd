## Step 30 (CXM-61): Permanent Feature & Resource Acquisition acceptance checks.
class_name Step30Checks
extends RefCounted

const PRIMARY_ID := "fixture:cxm61_warden"
const SECONDARY_ID := "fixture:cxm61_scholar"
const COLLIDE_ID := "fixture:cxm61_collide"


static func _primary_definition() -> Dictionary:
	return {
		"id": PRIMARY_ID,
		"name": "CXM61 Warden",
		"description": "Neutral primary permanent progression consumer.",
		"hit_die": "d10",
		"primary_ability": "WIS",
		"permanent_progression": {
			"starting": [
				{
					"type": "proficiency_grant",
					"skill_proficiencies": ["Stealth"],
					"expertise": ["Stealth"],
					"armor_proficiencies": ["heavy"],
					"saving_throw_proficiencies": ["WIS"],
				},
				{"type": "equipment_grant", "item_id": "dagger", "quantity": 1},
				{
					"type": "passive_feature_grant",
					"feature": {
						"id": "cxm61_aegis_stance",
						"name": "Aegis Stance",
						"type": "passive",
						"effects": [
							{"type": "source_benefits", "benefits": [{"stat": "AC", "amount": 2}]},
						],
					},
				},
				{
					"type": "resource_pool_grant",
					"source_instance_id": "cxm61_focus_pool",
					"resource_pool": {
						"id": "cxm61_focus_def",
						"capacity_formula": {"caster_proficiency_bonus": true},
						"initial_quantity": 2,
						"recovery": {
							"long_rest_completed": {"mode": "restore_to_capacity"},
						},
					},
				},
			],
			"multiclass": [
				{"type": "proficiency_grant", "armor_proficiencies": ["light"]},
			],
			"level_hit_points": 6,
			"levels": [
				{
					"id": "warden_class_two",
					"basis": "class_level",
					"at": 2,
					"grants": [
						{
							"type": "active_feature_grant",
							"feature": {
								"id": "cxm61_mend_pulse",
								"name": "Mend Pulse",
								"type": "active",
								"executor": "class_feature",
								"action_cost": "bonus_action",
								"uses": 2,
								"uses_per": "short_rest",
								"effects": [{"type": "heal_self", "value": "1d4"}],
							},
						},
						{
							"type": "casting_source_grant",
							"id": "cxm61_ward_blessing",
							"name": "Ward Blessing",
							"mode": "free_cast",
							"ability": "WIS",
							"spells": ["bless"],
							"uses": 1,
							"uses_per": "long_rest",
						},
					],
				},
				{
					"id": "warden_total_three",
					"basis": "total_level",
					"at": 3,
					"grants": [
						{
							"type": "passive_feature_grant",
							"feature": {
								"id": "cxm61_keen_edge",
								"name": "Keen Edge",
								"type": "passive",
								"effects": [{"type": "modify_crit_range", "value": 19}],
							},
						},
						{
							"type": "casting_source_grant",
							"id": "cxm61_ward_ritual",
							"name": "Ward Ritual",
							"mode": "ritual",
							"ability": "WIS",
							"spells": ["detect_magic"],
						},
					],
				},
			],
		},
		"features_by_level": {},
	}


static func _secondary_definition() -> Dictionary:
	return {
		"id": SECONDARY_ID,
		"name": "CXM61 Scholar",
		"description": "Neutral secondary permanent progression consumer.",
		"hit_die": "d8",
		"primary_ability": "INT",
		"permanent_progression": {
			"starting": [
				{"type": "proficiency_grant", "skill_proficiencies": ["Arcana"]},
			],
			"multiclass": [
				{"type": "proficiency_grant", "skill_proficiencies": ["Arcana"]},
				{"type": "equipment_grant", "item_id": "quarterstaff", "quantity": 1},
				{
					"type": "casting_source_grant",
					"id": "cxm61_scholar_lore",
					"name": "Scholar Lore",
					"mode": "always_prepared",
					"ability": "INT",
					"spells": ["magic_missile"],
					"slot_payment_allowed": true,
				},
				{
					"type": "resource_pool_grant",
					"source_instance_id": "cxm61_scholar_dice",
					"resource_pool": {
						"id": "cxm61_scholar_dice_def",
						"capacity_formula": 2,
						"initial_quantity": 2,
						"die_size": 6,
						"spend_choice": {"minimum": 1, "maximum": 1},
						"recovery": {
							"short_rest_completed": {"mode": "restore_to_capacity"},
						},
					},
				},
			],
			"level_hit_points": 5,
			"levels": [
				{
					"id": "scholar_class_two",
					"basis": "class_level",
					"at": 2,
					"grants": [
						{
							"type": "active_feature_grant",
							"feature": {
								"id": "cxm61_scholar_bolster",
								"name": "Scholar Bolster",
								"type": "active",
								"executor": "class_feature",
								"action_cost": "bonus_action",
								"uses": 1,
								"uses_per": "long_rest",
								"effects": [{"type": "temporary_hp", "value": "1d6+2"}],
							},
						},
					],
				},
				{
					"id": "scholar_total_three",
					"basis": "total_level",
					"at": 3,
					"grants": [
						{
							"type": "passive_feature_grant",
							"feature": {
								"id": "cxm61_scholar_vigor",
								"name": "Scholar Vigor",
								"type": "passive",
								"effects": [
									{"type": "source_benefits", "benefits": [{"stat": "speed", "amount": 1}]},
								],
							},
						},
					],
				},
			],
		},
		"features_by_level": {},
	}


static func _colliding_definition() -> Dictionary:
	return {
		"id": COLLIDE_ID,
		"name": "CXM61 Collide",
		"description": "Class whose multiclass grant collides with an owned feature ID.",
		"hit_die": "d8",
		"primary_ability": "INT",
		"permanent_progression": {
			"starting": [{"type": "proficiency_grant", "skill_proficiencies": ["History"]}],
			"multiclass": [
				{"type": "equipment_grant", "item_id": "dagger", "quantity": 1},
				{
					"type": "passive_feature_grant",
					"feature": {
						"id": "cxm61_aegis_stance",
						"name": "Duplicate Stance",
						"type": "passive",
						"effects": [{"type": "modify_crit_range", "value": 19}],
					},
				},
			],
			"level_hit_points": 4,
			"levels": [],
		},
		"features_by_level": {},
	}


static func run(_assert: Callable) -> void:
	var previous_state: int = GameManager.current_state
	GameManager.current_state = GameManager.GameState.OVERWORLD
	var primary := _primary_definition()
	var secondary := _secondary_definition()
	var collide := _colliding_definition()
	DataLoader.classes[PRIMARY_ID] = primary
	DataLoader.classes[SECONDARY_ID] = secondary
	DataLoader.classes[COLLIDE_ID] = collide

	_check_validation(_assert, primary, secondary)
	var actor := _check_acquisition_and_thresholds(_assert)
	_check_atomic_refusals(_assert, actor)
	_check_persistence_and_no_replay(_assert, actor)

	DataLoader.classes.erase(PRIMARY_ID)
	DataLoader.classes.erase(SECONDARY_ID)
	DataLoader.classes.erase(COLLIDE_ID)
	GameManager.current_state = previous_state


static func _check_validation(_assert: Callable, primary: Dictionary, secondary: Dictionary) -> void:
	var validator: Node = DataLoader.get_script().new()
	var p_err := PermanentProgressionRules.definition_error(primary)
	var s_err := PermanentProgressionRules.definition_error(secondary)
	_assert.call(
		p_err.is_empty()
		and s_err.is_empty()
		and validator._validate_content(primary.duplicate(true), "class", "cxm61-primary")
		and validator._validate_content(secondary.duplicate(true), "class", "cxm61-secondary"),
		"CXM-61 neutral primary and secondary classes with passive/active/resource/casting grants pass validation (p='%s', s='%s')" % [p_err, s_err]
	)

	# Unsupported source kinds must stay explicitly rejected.
	var unsupported_cases := {
		"unknown_grant": func(d: Dictionary): d.permanent_progression.starting.append({"type": "subclass_grant", "subclass_id": "champ"}),
		"spell_slot_grant": func(d: Dictionary): d.permanent_progression.starting.append({"type": "spell_slot_grant", "level": 1}),
		"unsupported_passive_effect": func(d: Dictionary): d.permanent_progression.starting[2].feature.effects = [{"type": "spellcasting"}],
		"unsupported_casting_mode": func(d: Dictionary): d.permanent_progression.levels[0].grants[1].mode = "pact_slots",
		"non_ritual_in_ritual_mode": func(d: Dictionary): d.permanent_progression.levels[1].grants[1].spells = ["magic_missile"],
		"cooldown_pool": func(d: Dictionary): d.permanent_progression.starting[3].resource_pool.recovery = {"cooldown": {"mode": "restore_fixed", "amount": 1, "cooldown_seconds": 60}},
		"legacy_subclass": func(d: Dictionary): d["legacy_subclass"] = "champion",
		"duplicate_feature_id": func(d: Dictionary): d.permanent_progression.levels[0].grants.append(d.permanent_progression.starting[2].duplicate(true)),
		"bad_basis": func(d: Dictionary): d.permanent_progression.levels[0].basis = "encounter",
	}
	for case_name in unsupported_cases:
		var bad := primary.duplicate(true)
		unsupported_cases[case_name].call(bad)
		var err := PermanentProgressionRules.definition_error(bad)
		_assert.call(not err.is_empty(), "CXM-61 unsupported source kind stays explicitly rejected: %s (%s)" % [case_name, err])
	validator.free()


static func _check_acquisition_and_thresholds(_assert: Callable) -> Character:
	# Unidentified actor with a resource_pool_grant must refuse cleanly on initialize with zero mutation.
	var anon := Character.new()
	var scores := AbilityScores.new()
	scores.from_dict({"STR": 12, "DEX": 12, "CON": 14, "INT": 14, "WIS": 14, "CHA": 10})
	anon.initialize("Anonymous", "human", PRIMARY_ID, scores)
	_assert.call(anon.class_id.is_empty() and anon.features.is_empty() and anon.numeric_resource_pools.is_empty() and anon.inventory.backpack.is_empty(), "CXM-61 preflight refuses resource_pool_grant on unidentified character with zero mutation")

	# Level 1 primary initialization.
	var c := Character.new()
	c.character_id = "cxm61:hero_1"
	var hero_scores := AbilityScores.new()
	hero_scores.from_dict({"STR": 12, "DEX": 12, "CON": 14, "INT": 14, "WIS": 14, "CHA": 10})
	c.initialize("CXM61 Hero", "human", PRIMARY_ID, hero_scores)
	_assert.call(c.class_id == PRIMARY_ID and c.level == 1 and c.class_levels == {PRIMARY_ID: 1}, "CXM-61 primary class initializes at level 1")
	_assert.call(c.has_feature("cxm61_aegis_stance") and c.get_ac() == 13, "CXM-61 starting passive SourceBenefitRules (+2 AC over 10+1 DEX) applies immediately (ac=%d)" % c.get_ac())
	var pool_avail := ResourcePoolRules.availability(c, "cxm61_focus_pool")
	_assert.call(pool_avail.get("available", false) and int(pool_avail.get("current", 0)) == 2 and int(pool_avail.get("capacity", 0)) == 2, "CXM-61 starting numeric resource pool initialized once")
	_assert.call(not c.has_feature("cxm61_mend_pulse") and not c.has_feature("cxm61_ward_blessing") and not c.has_feature("cxm61_keen_edge"), "CXM-61 higher class/total level grants do not fire early")

	# Level 2: enter secondary class (total 2, primary 1, secondary 1).
	c.level_up()
	_assert.call(PermanentProgressionRules.advance(c, SECONDARY_ID, c.permanent_progression.duplicate(true)), "CXM-61 secondary class entry succeeds at total level 2")
	_assert.call(c.level == 2 and c.get_class_level(PRIMARY_ID) == 1 and c.get_class_level(SECONDARY_ID) == 1, "CXM-61 class levels track primary=1 and secondary=1")
	_assert.call(c.has_feature("cxm61_scholar_lore") and c.inventory.backpack.count("quarterstaff") == 1, "CXM-61 secondary multiclass casting source and gear granted")
	var mm_perms := SpellPermissionRules.for_spell(c, DataLoader.get_spell("magic_missile"))
	_assert.call(mm_perms.any(func(p): return str(p.get("source_id", "")) == "cxm61_scholar_lore" and str(p.get("ability", "")) == "INT" and bool(p.get("slot_payment_allowed", false))), "CXM-61 secondary always_prepared casting source reaches SpellPermissionRules with INT ability")
	var dice_pool: Dictionary = c.numeric_resource_pools.get("cxm61_scholar_dice", {})
	_assert.call(int(dice_pool.get("die_size", 0)) == 6 and int(dice_pool.get("current", 0)) == 2, "CXM-61 secondary dice resource pool initialized once")
	_assert.call(not c.has_feature("cxm61_mend_pulse") and not c.has_feature("cxm61_scholar_bolster") and not c.has_feature("cxm61_keen_edge") and not c.has_feature("cxm61_scholar_vigor"), "CXM-61 class_level=2 and total_level=3 grants stay locked at 1/1")

	# Level 3: primary class level 2 -> triggers primary class_level=2 AND both classes' total_level=3!
	c.level_up()
	_assert.call(PermanentProgressionRules.advance(c, PRIMARY_ID, c.permanent_progression.duplicate(true)), "CXM-61 primary class_level=2 / total_level=3 succeeds")
	_assert.call(c.level == 3 and c.get_class_level(PRIMARY_ID) == 2 and c.get_class_level(SECONDARY_ID) == 1, "CXM-61 class levels track primary=2 and secondary=1")
	_assert.call(c.has_feature("cxm61_mend_pulse") and int(c.feature_uses.get("cxm61_mend_pulse", 0)) == 2, "CXM-61 primary class_level=2 active feature acquired with uses=2")
	c.current_hp = maxi(1, c.max_hp - 5)
	var exec_res := ClassFeature.execute(c, c.get_feature("cxm61_mend_pulse"))
	_assert.call(exec_res.get("success", false) and int(c.feature_uses.get("cxm61_mend_pulse", -1)) == 1, "CXM-61 acquired active feature executes through ClassFeature and spends 1 use")
	var bless_perms := SpellPermissionRules.for_spell(c, DataLoader.get_spell("bless"))
	_assert.call(bless_perms.any(func(p): return str(p.get("source_id", "")) == "cxm61_ward_blessing" and str(p.get("kind", "")) == "innate" and bool(p.get("free_payment_allowed", false))), "CXM-61 free_cast casting source grants innate permission")
	_assert.call(c.has_free_spell_cast("bless", "cxm61_ward_blessing") and c.spend_free_spell_cast("bless", "cxm61_ward_blessing") and not c.has_free_spell_cast("bless", "cxm61_ward_blessing"), "CXM-61 free_cast casting source spends once cleanly")
	_assert.call(c.has_feature("cxm61_keen_edge") and c.crit_range == 19, "CXM-61 primary total_level=3 passive crit range applies")
	var ritual_perms := SpellPermissionRules.ritual_permissions(c, DataLoader.get_spell("detect_magic"))
	_assert.call(ritual_perms.any(func(p): return str(p.get("source_id", "")) == "cxm61_ward_ritual" and bool(p.get("ritual_only", false))), "CXM-61 ritual casting source grants ritual-only permission")
	_assert.call(c.has_feature("cxm61_scholar_vigor") and SourceBenefitRules.query(c).any(func(b): return str(b.get("definition_id", "")) == "cxm61_scholar_vigor"), "CXM-61 secondary total_level=3 passive feature fires on primary level gain")
	_assert.call(not c.has_feature("cxm61_scholar_bolster"), "CXM-61 secondary class_level=2 does NOT fire while secondary is level 1")

	# Level 4: secondary class level 2 -> triggers secondary class_level=2.
	c.level_up()
	_assert.call(PermanentProgressionRules.advance(c, SECONDARY_ID, c.permanent_progression.duplicate(true)), "CXM-61 secondary class_level=2 succeeds at total level 4")
	_assert.call(c.has_feature("cxm61_scholar_bolster") and int(c.feature_uses.get("cxm61_scholar_bolster", 0)) == 1, "CXM-61 secondary class_level=2 active feature acquired")
	return c


static func _check_atomic_refusals(_assert: Callable, c: Character) -> void:
	c.level_up()
	var before := c.to_dict().duplicate(true)

	# 1. Invalid class choice refuses with zero mutation.
	var err_unknown := PermanentProgressionRules.advance_error(c, "fixture:does_not_exist", c.permanent_progression.duplicate(true))
	_assert.call(not err_unknown.is_empty() and not PermanentProgressionRules.advance(c, "fixture:does_not_exist", c.permanent_progression.duplicate(true)) and PermanentProgressionRules.same_json(c.to_dict(), before), "CXM-61 invalid class choice refuses whole grant with zero mutation")

	# 2. Colliding permanent feature ID refuses with zero mutation (even though it also grants equipment!).
	var err_collide := PermanentProgressionRules.advance_error(c, COLLIDE_ID, c.permanent_progression.duplicate(true))
	_assert.call(not err_collide.is_empty() and not PermanentProgressionRules.advance(c, COLLIDE_ID, c.permanent_progression.duplicate(true)) and PermanentProgressionRules.same_json(c.to_dict(), before), "CXM-61 colliding feature ID refuses whole grant atomically with zero mutation")

	# 3. Full inventory refuses whole grant with zero mutation (test on fresh actor entering secondary).
	var packed := Character.new()
	packed.character_id = "cxm61:packed"
	var scores := AbilityScores.new()
	scores.from_dict({"STR": 12, "DEX": 12, "CON": 14, "INT": 14, "WIS": 14, "CHA": 10})
	packed.initialize("CXM61 Packed", "human", PRIMARY_ID, scores)
	packed.level_up()
	while packed.inventory.backpack.size() < Inventory.MAX_BACKPACK_SIZE:
		packed.inventory.add_item("dagger")
	var packed_before := packed.to_dict().duplicate(true)
	var err_fit := PermanentProgressionRules.advance_error(packed, SECONDARY_ID, packed.permanent_progression.duplicate(true))
	_assert.call(
		not err_fit.is_empty()
		and not PermanentProgressionRules.advance(packed, SECONDARY_ID, packed.permanent_progression.duplicate(true))
		and PermanentProgressionRules.same_json(packed.to_dict(), packed_before)
		and not packed.has_feature("cxm61_scholar_lore")
		and not packed.numeric_resource_pools.has("cxm61_scholar_dice"),
		"CXM-61 full inventory refuses whole grant (no features, pools, HP, or level spent)"
	)


static func _check_persistence_and_no_replay(_assert: Callable, c: Character) -> void:
	# Spend pool uses and sell/consume granted equipment before saving.
	var spend_res := ResourcePoolRules.spend(c, "cxm61_focus_pool", 1)
	_assert.call(spend_res.get("success", false) and int(spend_res.get("current", -1)) == 1, "CXM-61 spending 1 from acquired numeric resource pool succeeds")
	c.inventory.remove_item("dagger")
	c.inventory.remove_item("quarterstaff")
	_assert.call(c.inventory.backpack.count("dagger") == 0 and c.inventory.backpack.count("quarterstaff") == 0, "CXM-61 granted equipment removed (sold/consumed)")

	var dto: Dictionary = JSON.parse_string(JSON.stringify(c.to_dict()))
	_assert.call(PermanentProgressionRules.saved_error(dto).is_empty(), "CXM-61 valid character DTO passes PermanentProgressionRules.saved_error after sell/consume/spend")

	# Build a full schema-2 save DTO exercising BOTH SaveManager validation paths (players[] and party.characters{}).
	var campaign_id := str(DataLoader.campaigns.keys()[0])
	var save_data := {
		"schema_version": SaveManager.SAVE_SCHEMA_VERSION,
		"ruleset_id": SaveManager.RULESET_ID,
		"game_version": SaveManager.GAME_VERSION,
		"campaign_id": campaign_id,
		"current_state": int(GameManager.GameState.OVERWORLD),
		"defeated_monsters": [],
		"campaign_ledger": {
			"dungeon_snapshots": {},
			"completed_milestones": [],
			"cleared_dungeons": [],
			"claimed_rewards": [],
			"recruited_companions": [],
			"dismissed_companions": [],
			"visited_overworld_locations": [],
			"overworld_rumor_tiles": [],
			"animal_messenger_deliveries": [],
			"campaign_elapsed_seconds": 0,
			"next_animal_messenger_id": 1,
			"created_creatures": [],
			"next_created_creature_id": 1,
		},
		"activity_history": {},
		"party": {
			"party_slots": [{"slot_id": "slot_0", "occupied": true, "character_id": c.character_id, "is_companion": false}],
			"characters": {c.character_id: dto.duplicate(true)},
			"companion_roster": {},
			"leader_slot_id": "slot_0",
		},
		"active_dungeon_state": {},
		"players": [
			{"input_mode": PlayerManager.INPUT_MODE_SHARED, "assigned_slot_ids": ["slot_0"], "character": dto.duplicate(true)},
		],
		"current_round": 1,
		"active_player_index": 0,
	}
	var save_err: String = SaveManager._validate_save_data(save_data)
	_assert.call(save_err.is_empty(), "CXM-61 schema-2 save with both player and party DTOs passes SaveManager._validate_save_data (err=%s)" % save_err)

	# Tamper ONLY players[0].character receipt -> SaveManager must reject.
	var tampered_player := save_data.duplicate(true)
	tampered_player.players[0].character.permanent_progression.receipts.erase(PRIMARY_ID + "|starting")
	_assert.call(not SaveManager._validate_save_data(tampered_player).is_empty(), "CXM-61 SaveManager rejects tampered permanent receipt on players[] DTO path")

	# Tamper ONLY party.characters[cid] resource pool -> SaveManager must reject.
	var tampered_party := save_data.duplicate(true)
	tampered_party.party.characters[c.character_id].numeric_resource_pools.erase("cxm61_focus_pool")
	_assert.call(not SaveManager._validate_save_data(tampered_party).is_empty(), "CXM-61 SaveManager rejects missing permanent resource pool on party DTO path")

	# Tamper free-cast uses beyond maximum -> SaveManager must reject.
	var tampered_uses := save_data.duplicate(true)
	tampered_uses.party.characters[c.character_id].feature_uses["free_spell_cast:cxm61_ward_blessing"] = 5
	_assert.call(not SaveManager._validate_save_data(tampered_uses).is_empty(), "CXM-61 SaveManager rejects tampered free-cast uses on party DTO path")

	# Reload from JSON DTO: verify zero replay of equipment, pools, active uses, or free casts.
	var restored := Character.new()
	restored.from_dict(dto)
	_assert.call(restored.inventory.backpack.count("dagger") == 0 and restored.inventory.backpack.count("quarterstaff") == 0, "CXM-61 reload never recreates sold/consumed equipment")
	_assert.call(int(restored.numeric_resource_pools.get("cxm61_focus_pool", {}).get("current", -1)) == 1 and int(restored.numeric_resource_pools.get("cxm61_scholar_dice", {}).get("current", -1)) == 2, "CXM-61 reload preserves spent resource pools without duplication or refill")
	_assert.call(int(restored.feature_uses.get("cxm61_mend_pulse", -1)) == 1 and int(restored.feature_uses.get("free_spell_cast:cxm61_ward_blessing", -1)) == 0, "CXM-61 reload preserves spent active feature and free-cast uses")
	_assert.call(
		restored.has_feature("cxm61_aegis_stance")
		and restored.has_feature("cxm61_keen_edge")
		and restored.has_feature("cxm61_mend_pulse")
		and restored.has_feature("cxm61_ward_blessing")
		and restored.has_feature("cxm61_ward_ritual")
		and restored.has_feature("cxm61_scholar_lore")
		and restored.has_feature("cxm61_scholar_bolster")
		and restored.has_feature("cxm61_scholar_vigor")
		and restored.get_ac() == 13
		and restored.crit_range == 19,
		"CXM-61 reload restores all permanent passive/active/casting features and derived stats"
	)
	_assert.call(PermanentProgressionRules.same_json(restored.to_dict(), dto), "CXM-61 reloaded character DTO matches saved DTO exactly")

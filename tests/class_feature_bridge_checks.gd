## Verification checks for Step 3b: ClassFeature -> SharedStepExecutor + ResourcePoolRules bridge.
## Proves per ADR-0018 that arbitrary custom/renamed targeted and area ClassFeature IDs
## validate, spend ResourcePoolRules pools once, execute multi-step saves/damage/healing/conditions
## with per-target gating, and refuse cleanly without mutating state when invalid or out of uses.
class_name ClassFeatureBridgeChecks
extends RefCounted


static func _make_actor(actor_id: String, actor_name: String, level: int = 5) -> Character:
	var actor := Character.new()
	actor.character_id = actor_id
	actor.character_name = actor_name
	actor.class_id = "cleric"
	actor.level = level
	actor.max_hp = 40
	actor.current_hp = 40
	actor.ability_scores = AbilityScores.new()
	actor.ability_scores.strength = 10
	actor.ability_scores.dexterity = 12
	actor.ability_scores.constitution = 14
	actor.ability_scores.intelligence = 10
	actor.ability_scores.wisdom = 18
	actor.ability_scores.charisma = 12
	actor.is_alive = true
	return actor


static func _make_monster(monster_id: String, monster_name: String, hp: int, save_mod: int, pos: Vector2i = Vector2i(2, 0)) -> Dictionary:
	return {
		"id": monster_id,
		"name": monster_name,
		"max_hp": hp,
		"current_hp": hp,
		"ac": 12,
		"is_alive": true,
		"creature_type": "humanoid",
		"hex_position": pos,
		"conditions": {},
		"ability_scores": {
			"STR": 10 + save_mod * 2,
			"DEX": 10 + save_mod * 2,
			"CON": 10 + save_mod * 2,
			"INT": 10 + save_mod * 2,
			"WIS": 10 + save_mod * 2,
			"CHA": 10 + save_mod * 2,
		},
	}


static func run(_assert: Callable) -> void:
	_test_validation(_assert)
	_test_targeted_enemy_steps_and_pool(_assert)
	_test_area_steps_per_target_gates(_assert)
	_test_targeted_ally_heal_and_condition(_assert)


static func _test_validation(_assert: Callable) -> void:
	var enemy_feature := {
		"id": "arbitrary_starlight_brand_991",
		"name": "Starlight Brand",
		"type": "active",
		"executor": "class_feature",
		"target": "enemy",
		"range_feet": 30,
		"action_cost": "action",
		"dc_ability": "WIS",
		"resource_pool": {
			"id": "starlight_charges",
			"capacity_formula": 2,
			"initial_quantity": 2,
			"recovery": {"long_rest_completed": {"mode": "restore_to_capacity"}},
		},
		"steps": [
			{"id": "s_save", "type": "save", "save": "CON", "damage": "10", "damage_type": "radiant", "half_on_save": true},
			{"id": "s_blind", "type": "effect", "gate": "failed_save", "gate_step": "s_save", "effects": [{"type": "grant_condition", "condition": "blinded"}]},
		],
	}
	_assert.call(ClassFeature.content_error(enemy_feature).is_empty(), "Custom enemy-targeted stepped ClassFeature validates cleanly")

	var area_feature := {
		"id": "renamed_solar_pulse_777",
		"name": "Solar Pulse",
		"type": "active",
		"executor": "class_feature",
		"target": "area",
		"range_feet": 30,
		"area_radius_feet": 15,
		"shape": "sphere",
		"save_ability": "DEX",
		"dc_formula": 15,
		"action_cost": "action",
		"resource_pool": {
			"id": "solar_pulse_pool",
			"capacity_formula": 2,
			"initial_quantity": 2,
			"recovery": {"short_rest_completed": {"mode": "restore_to_capacity"}},
		},
		"steps": [
			{"id": "pulse_save", "type": "save", "damage": "10", "damage_type": "radiant", "half_on_save": true},
			{"id": "pulse_prone", "type": "effect", "gate": "failed_save", "gate_step": "pulse_save", "effects": [{"type": "grant_condition", "condition": "prone"}]},
		],
	}
	_assert.call(ClassFeature.content_error(area_feature).is_empty(), "Custom area stepped ClassFeature with feature-level save_ability/shape/radius validates cleanly")

	var bad_target := enemy_feature.duplicate(true)
	bad_target["target"] = "planet"
	_assert.call(not ClassFeature.content_error(bad_target).is_empty(), "Unsupported target mode is rejected")

	var bad_shape := area_feature.duplicate(true)
	bad_shape["shape"] = "triangle"
	_assert.call(not ClassFeature.content_error(bad_shape).is_empty(), "Unsupported area shape is rejected")

	var conflicting_dc := enemy_feature.duplicate(true)
	conflicting_dc["dc_formula"] = 14
	_assert.call(not ClassFeature.content_error(conflicting_dc).is_empty(), "Declaring both dc_ability and dc_formula is rejected")

	var bad_steps := enemy_feature.duplicate(true)
	bad_steps["steps"] = [
		{"id": "only_step", "type": "effect", "gate": "failed_save", "effects": [{"type": "grant_condition", "condition": "blinded"}]},
	]
	_assert.call(not ClassFeature.content_error(bad_steps).is_empty(), "Invalid gated first step is rejected by SharedStepExecutor validation")


static func _test_targeted_enemy_steps_and_pool(_assert: Callable) -> void:
	var actor := _make_actor("bridge_actor_1", "Bridge Caster", 5)
	var source_id := "src_starlight_custom_1"
	var feature := {
		"id": "arbitrary_starlight_brand_991",
		"name": "Starlight Brand",
		"type": "active",
		"executor": "class_feature",
		"target": "enemy",
		"range_feet": 30,
		"action_cost": "action",
		"dc_formula": 15,
		"resource_pool": {
			"id": "starlight_charges",
			"capacity_formula": 2,
			"initial_quantity": 2,
			"recovery": {"long_rest_completed": {"mode": "restore_to_capacity"}},
		},
		"steps": [
			{"id": "s_save", "type": "save", "save": "CON", "damage": "10", "damage_type": "radiant", "half_on_save": true},
			{"id": "s_blind", "type": "effect", "gate": "failed_save", "gate_step": "s_save", "effects": [{"type": "grant_condition", "condition": "blinded"}]},
		],
	}
	actor.features.append(feature)
	var acq := ResourcePoolRules.acquire(actor, feature, source_id)
	_assert.call(acq.get("success", false), "ResourcePoolRules acquires custom feature pool")

	var budget := CombatTurnBudget.new()
	var avail := ClassFeature.availability(actor, feature, budget, source_id)
	_assert.call(avail.get("available", false) and int(avail.get("remaining", 0)) == 2, "Custom targeted feature reports available with 2 uses")

	# Refusal on null target before spending pool or budget
	var null_res := ClassFeature.execute(actor, feature, null, budget, source_id)
	_assert.call(not null_res.get("success", false), "Enemy-targeted feature refuses null target")
	_assert.call(int(actor.numeric_resource_pools[source_id]["current"]) == 2 and budget.can_spend("action"), "Refused null-target activation mutates neither pool nor budget")

	# 1) Guaranteed failed save (save_mod -20 vs DC 15): full 10 damage + blinded condition
	var foe_fail := _make_monster("foe_fail", "Weak Foe", 30, -20)
	var res_fail := ClassFeature.execute(actor, feature, foe_fail, budget, source_id)
	_assert.call(res_fail.get("success", false), "Targeted stepped feature executes on failed save")
	_assert.call(int(actor.numeric_resource_pools[source_id]["current"]) == 1, "Resource pool spent exactly once (2 -> 1)")
	_assert.call(not budget.can_spend("action"), "Turn budget action spent once")
	_assert.call(int(foe_fail["current_hp"]) == 20, "Failed save applies full 10 damage (30 -> 20)")
	_assert.call(foe_fail.get("conditions", {}).has("blinded"), "failed_save gate applies blinded condition")

	# 2) Guaranteed successful save (save_mod +30 vs DC 15): half 5 damage, NO blinded condition
	var budget2 := CombatTurnBudget.new()
	var foe_pass := _make_monster("foe_pass", "Sturdy Foe", 30, 30)
	var res_pass := ClassFeature.execute(actor, feature, foe_pass, budget2, source_id)
	_assert.call(res_pass.get("success", false), "Targeted stepped feature executes on successful save")
	_assert.call(int(actor.numeric_resource_pools[source_id]["current"]) == 0, "Resource pool spent once more (1 -> 0)")
	_assert.call(int(foe_pass["current_hp"]) == 25, "Successful save applies half damage (30 -> 25)")
	_assert.call(not foe_pass.get("conditions", {}).has("blinded"), "failed_save gate skips blinded condition on successful save")

	# 3) Out of resources: refuses cleanly with zero mutation
	var budget3 := CombatTurnBudget.new()
	var foe_untouched := _make_monster("foe_untouched", "Untouched Foe", 30, -20)
	var res_empty := ClassFeature.execute(actor, feature, foe_untouched, budget3, source_id)
	_assert.call(not res_empty.get("success", false), "Empty resource pool refuses activation")
	_assert.call(int(actor.numeric_resource_pools[source_id]["current"]) == 0, "Empty pool remains at 0")
	_assert.call(budget3.can_spend("action"), "Turn budget is not spent on refused activation")
	_assert.call(int(foe_untouched["current_hp"]) == 30 and foe_untouched.get("conditions", {}).is_empty(), "Target HP and conditions are untouched on refused activation")


static func _test_area_steps_per_target_gates(_assert: Callable) -> void:
	var actor := _make_actor("bridge_actor_2", "Area Caster", 5)
	var source_id := "src_solar_pulse_1"
	var area_feature := {
		"id": "renamed_solar_pulse_777",
		"name": "Solar Pulse",
		"type": "active",
		"executor": "class_feature",
		"target": "area",
		"range_feet": 30,
		"area_radius_feet": 15,
		"shape": "sphere",
		"save_ability": "DEX",
		"dc_ability": "WIS", # 8 + 3 prof + 4 WIS = DC 15
		"action_cost": "action",
		"resource_pool": {
			"id": "solar_pulse_pool",
			"capacity_formula": 1,
			"initial_quantity": 1,
			"recovery": {"short_rest_completed": {"mode": "restore_to_capacity"}},
		},
		"steps": [
			{"id": "pulse_save", "type": "save", "damage": "10", "damage_type": "radiant", "half_on_save": true},
			{"id": "pulse_prone", "type": "effect", "gate": "failed_save", "gate_step": "pulse_save", "effects": [{"type": "grant_condition", "condition": "prone"}]},
		],
	}
	actor.features.append(area_feature)
	ResourcePoolRules.acquire(actor, area_feature, source_id)

	var m_fail := _make_monster("area_fail", "Clumsy Goblin", 25, -20, Vector2i(3, 0))
	var m_pass := _make_monster("area_pass", "Nimble Goblin", 25, 30, Vector2i(4, 0))
	var budget := CombatTurnBudget.new()

	var res := ClassFeature.execute(actor, area_feature, [m_fail, m_pass], budget, source_id)
	_assert.call(res.get("success", false), "Area stepped ClassFeature executes across multiple targets")
	_assert.call(int(actor.numeric_resource_pools[source_id]["current"]) == 0, "Area feature spends resource pool exactly once for all targets")
	_assert.call(int(m_fail["current_hp"]) == 15 and m_fail.get("conditions", {}).has("prone"), "Area target failing save takes full damage and receives gated prone condition")
	_assert.call(int(m_pass["current_hp"]) == 20 and not m_pass.get("conditions", {}).has("prone"), "Area target succeeding save takes half damage and skips gated prone condition")


static func _test_targeted_ally_heal_and_condition(_assert: Callable) -> void:
	var healer := _make_actor("bridge_healer", "Bridge Healer", 5)
	var ally := _make_actor("bridge_ally", "Wounded Ally", 5)
	ally.current_hp = 20
	var enemy := _make_monster("bridge_enemy", "Enemy", 20, 0)
	var source_id := "src_mending_chime_1"

	var heal_feature := {
		"id": "custom_mending_chime_404",
		"name": "Mending Chime",
		"type": "active",
		"executor": "class_feature",
		"target": "ally",
		"range_feet": 30,
		"action_cost": "bonus_action",
		"resource_pool": {
			"id": "mending_chime_pool",
			"capacity_formula": 2,
			"initial_quantity": 2,
			"recovery": {"long_rest_completed": {"mode": "restore_to_capacity"}},
		},
		"steps": [
			{
				"id": "mend_step",
				"type": "effect",
				"effects": [
					{"type": "heal", "value": "8"},
					{"type": "grant_condition", "condition": "blessed"},
				],
			},
		],
	}
	healer.features.append(heal_feature)
	ResourcePoolRules.acquire(healer, heal_feature, source_id)

	var budget := CombatTurnBudget.new()
	# Targeting an enemy with an ally-only feature refuses cleanly without mutating pool or budget
	var wrong_target := ClassFeature.execute(healer, heal_feature, enemy, budget, source_id)
	_assert.call(not wrong_target.get("success", false), "Ally-targeted feature refuses enemy target")
	_assert.call(int(healer.numeric_resource_pools[source_id]["current"]) == 2 and budget.can_spend("bonus_action"), "Refused wrong-target activation mutates neither pool nor budget")

	# Targeting wounded ally succeeds
	var res := ClassFeature.execute(healer, heal_feature, ally, budget, source_id)
	_assert.call(res.get("success", false), "Ally-targeted stepped ClassFeature succeeds on ally")
	_assert.call(int(healer.numeric_resource_pools[source_id]["current"]) == 1, "Ally feature spends resource pool once (2 -> 1)")
	_assert.call(not budget.can_spend("bonus_action"), "Ally feature spends bonus action")
	_assert.call(ally.current_hp == 28, "Ally healed by 8 HP (20 -> 28)")
	_assert.call(ally.has_condition("blessed"), "Ally receives blessed condition")

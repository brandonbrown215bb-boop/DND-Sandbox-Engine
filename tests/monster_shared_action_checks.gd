class_name MonsterSharedActionChecks
extends RefCounted

static func _make_character(id: String, hp: int, ac: int = 12, con_score: int = 10) -> Character:
	var c := Character.new()
	c.character_id = id
	c.character_name = id
	c.max_hp = hp
	c.current_hp = hp
	c.is_alive = true
	c.ability_scores.set_score("CON", con_score)
	c.ability_scores.set_score("DEX", 10 + (ac - 10) * 2)
	c.ability_scores.set_score("STR", 10)
	return c

static func _make_grid(radius: int = 4) -> HexGrid:
	var grid := HexGrid.new()
	for q in range(-radius, radius + 1):
		for r in range(-radius, radius + 1):
			if abs(q + r) <= radius:
				var coord := Vector2i(q, r)
				var tile := HexTile.new()
				tile.coord = coord
				tile.terrain = HexTile.TerrainType.PLAINS
				grid.tiles[coord] = tile
	return grid

static func run(_assert: Callable) -> void:
	_check_schema_validation(_assert)
	_check_attack_roll_with_riders_and_grapple(_assert)
	_check_multiattack_ordered_execution(_assert)
	_check_recharge_on_turn_start(_assert)
	_check_non_save_special_abilities(_assert)
	_check_ai_controller_data_driven(_assert)
	_check_loaded_crown_and_srd_monsters(_assert)

static func _check_schema_validation(_assert: Callable) -> void:
	var attack_only := {
		"id": "fixture:claw", "name": "Claw", "reach_feet": 5, "to_hit": 5, "attack_type": "melee_weapon",
		"steps": [{"id": "hit", "type": "attack", "attack_type": "melee_weapon", "to_hit": 5, "damage": "1d6+3", "damage_type": "slashing"}]
	}
	_assert.call(SharedActorAction.action_error(attack_only).is_empty(), "MSA-1 attack-only actor action (0 saves) validates cleanly")

	var self_heal := {
		"id": "fixture:mend", "name": "Mend", "target": "self",
		"steps": [{"id": "heal", "type": "effect", "target": "self", "effects": [{"type": "heal", "value": "10"}]}]
	}
	_assert.call(SharedActorAction.action_error(self_heal).is_empty(), "MSA-2 non-save self-heal actor action validates without save_dc or range_feet")

	var multi_save := {
		"id": "fixture:double_curse", "name": "Double Curse", "range_feet": 30,
		"steps": [
			{"id": "s1", "type": "save", "save": "CON", "save_dc": 13},
			{"id": "d1", "type": "damage", "damage": "4", "damage_type": "necrotic", "gate": "failed_save", "gate_step": "s1"},
			{"id": "s2", "type": "save", "save": "WIS", "save_dc": 15, "gate": "failed_save", "gate_step": "s1"},
			{"id": "e2", "type": "effect", "gate": "failed_save", "gate_step": "s2", "effects": [{"type": "grant_condition", "condition": "frightened"}]}
		]
	}
	_assert.call(SharedActorAction.action_error(multi_save).is_empty(), "MSA-3 multi-save actor action (>1 save) validates with per-step save_dc")

	var bad_recharge := self_heal.duplicate(true)
	bad_recharge["recharge_min"] = 7
	bad_recharge["recharge_die"] = 6
	_assert.call(not SharedActorAction.action_error(bad_recharge).is_empty(), "MSA-4 recharge_min exceeding recharge_die is refused")

	var orphan_die := self_heal.duplicate(true)
	orphan_die["recharge_die"] = 6
	_assert.call(not SharedActorAction.action_error(orphan_die).is_empty(), "MSA-5 recharge_die without recharge_min is refused")

	var bite := {"id": "bite", "name": "Bite", "reach_feet": 5, "steps": [{"id": "b", "type": "attack", "to_hit": 5, "damage": "4", "damage_type": "piercing"}]}
	var claw := {"id": "claw", "name": "Claw", "reach_feet": 5, "steps": [{"id": "c", "type": "attack", "to_hit": 5, "damage": "3", "damage_type": "slashing"}]}
	_assert.call(SharedActorAction.multiattack_error([{"action_id": "bite", "count": 1}, {"action_id": "claw", "count": 2}], [bite, claw]).is_empty(), "MSA-6 ordered {action_id, count} multiattack validates cleanly")
	_assert.call(not SharedActorAction.multiattack_error([{"action_id": "missing", "count": 2}], [bite, claw]).is_empty(), "MSA-7 multiattack referencing unknown action_id is refused")
	_assert.call(not SharedActorAction.multiattack_error([{"action_id": "bite", "count": 1}], [bite, claw]).is_empty(), "MSA-8 multiattack with total count < 2 is refused")

static func _check_attack_roll_with_riders_and_grapple(_assert: Callable) -> void:
	# Renamed custom monster ID (ADR-0018: zero ID branches).
	var actor := _make_character("fixture:ember_wyvern_999", 60, 15)
	var victim := _make_character("fixture:victim_a", 50, 14, 10)
	victim.add_modifier("roll", "save:CON", -30, 10)

	var venom_bite := {
		"id": "fixture:venom_bite", "name": "Venom Bite", "reach_feet": 10, "to_hit": 6, "attack_type": "melee_weapon",
		"steps": [
			{
				"id": "bite_atk", "type": "attack", "attack_type": "melee_weapon", "to_hit": 6,
				"damage": "5", "damage_type": "piercing",
				"grip": {"dc": 13, "reach": 2, "maximum_size": "medium", "body_part": "mouth", "restrained": false}
			},
			{"id": "venom_save", "type": "save", "save": "CON", "save_dc": 14, "gate": "hit", "gate_step": "bite_atk"},
			{"id": "venom_dmg", "type": "damage", "damage": "4", "damage_type": "poison", "gate": "failed_save", "gate_step": "venom_save"},
			{"id": "venom_cond", "type": "effect", "gate": "failed_save", "gate_step": "venom_save", "effects": [{"type": "grant_condition", "condition": "poisoned"}]}
		]
	}

	# Miss skips damage, grapple, save, and condition.
	var miss_res := SharedActorAction.execute(actor, victim, venom_bite, {"attack_roll_override": 2})
	_assert.call(miss_res.get("success", false) and not miss_res.get("hit", true) and victim.current_hp == 50 and not victim.has_condition("grappled") and not victim.has_condition("poisoned"), "MSA-9 missed attack-roll action deals 0 damage and skips on-hit grapple/save/condition riders")

	# Hit deals piercing + grapple + failed CON save deals poison + poisoned.
	var hit_res := SharedActorAction.execute(actor, victim, venom_bite, {"attack_roll_override": 15})
	_assert.call(hit_res.get("success", false) and hit_res.get("hit", false) and victim.current_hp == 41 and victim.has_condition("grappled") and victim.has_condition("poisoned"), "MSA-10 hitting attack-roll action applies damage, grapple, gated save, bonus damage, and condition")

	# Critical hit doubles dice expression on attack step.
	var crit_victim := _make_character("fixture:crit_victim", 50, 18)
	var crit_action := {
		"id": "fixture:crit_slash", "name": "Crit Slash", "reach_feet": 5, "to_hit": 2,
		"steps": [{"id": "s", "type": "attack", "attack_type": "melee_weapon", "to_hit": 2, "damage": "2d4+2", "damage_type": "slashing"}]
	}
	var crit_res := SharedActorAction.execute(actor, crit_victim, crit_action, {"attack_roll_override": 20})
	var dealt := 50 - crit_victim.current_hp
	_assert.call(crit_res.get("success", false) and crit_res.get("hit", false) and dealt >= 6 and dealt <= 18, "MSA-11 natural 20 always hits and rolls doubled critical dice (dealt %d)" % dealt)

static func _check_multiattack_ordered_execution(_assert: Callable) -> void:
	var actor := _make_character("fixture:multi_beast_777", 80, 14)
	var target := _make_character("fixture:multi_target", 60, 13)
	var actions := [
		{"id": "ma_bite", "name": "Bite", "reach_feet": 5, "to_hit": 6, "steps": [{"id": "b", "type": "attack", "to_hit": 6, "damage": "5", "damage_type": "piercing"}]},
		{"id": "ma_claw", "name": "Claw", "reach_feet": 5, "to_hit": 6, "steps": [{"id": "c", "type": "attack", "to_hit": 6, "damage": "3", "damage_type": "slashing"}]}
	]
	var multiattack := [
		{"action_id": "ma_bite", "count": 1},
		{"action_id": "ma_claw", "count": 2}
	]
	# First hits (12+6=18), second misses (2+6=8), third hits (14+6=20) -> 5 + 0 + 3 = 8 damage.
	var res := SharedActorAction.execute_multiattack(actor, target, multiattack, actions, {"attack_rolls": [12, 2, 14]})
	_assert.call(
		res.get("success", false) and int(res.get("attacks_made", 0)) == 3 and int(res.get("hits", 0)) == 2 and int(res.get("damage", 0)) == 8 and target.current_hp == 52,
		"MSA-12 ordered multiattack executes 1 bite + 2 claws in sequence with exact hit/miss accounting"
	)

static func _check_recharge_on_turn_start(_assert: Callable) -> void:
	var actor := _make_character("fixture:drake_555", 70, 15)
	var target := _make_character("fixture:drake_target", 60, 12)
	target.add_modifier("roll", "save:DEX", -30, 10)
	var breath := {
		"id": "fixture:ash_breath", "name": "Ash Breath", "range_feet": 15, "save_dc": 15,
		"target": "area", "shape": "cone", "size": 15, "recharge_min": 5, "recharge_die": 6,
		"steps": [
			{"id": "bsave", "type": "save", "save": "DEX", "save_dc": 15},
			{"id": "bdmg", "type": "damage", "damage": "8", "damage_type": "fire", "half_on_save": true, "gate_step": "bsave"}
		]
	}
	var monster := {"id": "fixture:drake_555", "name": "Ash Drake", "_action_actor": actor, "actions": [breath]}

	_assert.call(SharedActorAction.available(actor, breath, monster), "MSA-13 recharge ability starts available")
	var first := SharedActorAction.execute(actor, target, breath, {}, monster)
	_assert.call(first.get("success", false) and target.current_hp == 52 and not SharedActorAction.available(actor, breath, monster), "MSA-14 recharge ability executes and marks itself expended")
	var second := SharedActorAction.execute(actor, target, breath, {}, monster)
	_assert.call(not second.get("success", true) and bool(second.get("refused", false)) and target.current_hp == 52, "MSA-15 expended recharge ability refuses immediate reuse")

	var fail_receipts := SharedActorAction.recharge_turn_start(monster, [4])
	_assert.call(fail_receipts.size() == 1 and not bool(fail_receipts[0].get("recharged", true)) and not SharedActorAction.available(actor, breath, monster), "MSA-16 turn-start roll below recharge_min stays expended")

	var pass_receipts := SharedActorAction.recharge_turn_start(monster, [5])
	_assert.call(pass_receipts.size() == 1 and bool(pass_receipts[0].get("recharged", false)) and SharedActorAction.available(actor, breath, monster), "MSA-17 turn-start roll >= recharge_min restores availability")
	var third := SharedActorAction.execute(actor, target, breath, {}, monster)
	_assert.call(third.get("success", false) and target.current_hp == 44, "MSA-18 recharged ability executes cleanly again")

static func _check_non_save_special_abilities(_assert: Callable) -> void:
	var actor := _make_character("fixture:regen_fiend_42", 40, 14)
	actor.current_hp = 22
	var heal_action := {
		"id": "fixture:knit_flesh", "name": "Knit Flesh", "target": "self",
		"steps": [{"id": "h", "type": "effect", "target": "self", "effects": [{"type": "heal", "value": "10"}]}]
	}
	var buff_action := {
		"id": "fixture:iron_ward", "name": "Iron Ward", "target": "self",
		"steps": [{"id": "b", "type": "effect", "target": "self", "effects": [{"type": "temporary_hp", "value": "7"}]}]
	}
	var h_res := SharedActorAction.execute(actor, null, heal_action)
	_assert.call(h_res.get("success", false) and actor.current_hp == 32, "MSA-19 non-save self-heal special ability restores HP on actor")
	var b_res := SharedActorAction.execute(actor, null, buff_action)
	_assert.call(b_res.get("success", false) and actor.temp_hp == 7, "MSA-20 non-save self-buff special ability grants temporary HP on actor")

static func _check_ai_controller_data_driven(_assert: Callable) -> void:
	var grid := _make_grid(4)
	var pc := _make_character("Hero", 40, 14)
	var players := [{"character": pc, "hex_position": Vector2i(3, 0)}]
	var breath := {
		"id": "custom_breath", "name": "Breath", "range_feet": 15, "save_dc": 14,
		"target": "area", "shape": "cone", "size": 15, "recharge_min": 5, "recharge_die": 6,
		"steps": [{"id": "s", "type": "save", "save": "DEX", "save_dc": 14}, {"id": "d", "type": "damage", "damage": "6", "damage_type": "fire", "half_on_save": true}]
	}
	var strike := {
		"id": "custom_strike", "name": "Strike", "reach_feet": 5, "to_hit": 5,
		"steps": [{"id": "a", "type": "attack", "to_hit": 5, "damage": "4", "damage_type": "slashing"}]
	}
	var heal := {
		"id": "custom_heal", "name": "Heal", "target": "self",
		"steps": [{"id": "h", "type": "effect", "target": "self", "effects": [{"type": "heal", "value": "10"}]}]
	}
	var owner := _make_character("fixture:custom_ai_001", 40, 14)
	var monster := {
		"id": "fixture:custom_ai_001", "name": "Custom Fiend", "is_alive": true,
		"current_hp": 40, "max_hp": 40, "speed": 6, "hex_position": Vector2i(0, 0),
		"conditions": {}, "attacks": [], "_action_actor": owner,
		"actions": [strike, breath, heal],
		"multiattack": {"members": ["custom_strike", "custom_strike"]}
	}

	# At range 3 hexes (15 ft): breath is in range and recharged, heal skipped at full HP -> picks breath (idx 1).
	var d1 := AIController.get_monster_action(monster, Vector2i(0, 0), grid, players)
	_assert.call(d1.get("action") == "actor_action" and int(d1.get("action_idx", -1)) == 1, "MSA-21 AI prioritizes available recharge area action and skips self-heal at full HP")

	# Spend breath -> now at range 3 hexes, only melee strike is available -> AI approaches target!
	SharedActorAction.spend_recharge(owner, breath, monster)
	var d2 := AIController.get_monster_action(monster, Vector2i(0, 0), grid, players)
	_assert.call(d2.get("action") == "move" and HexUtils.get_distance(d2.get("move_to", Vector2i.ZERO), Vector2i(3, 0)) < 3, "MSA-22 pure SharedActorAction monster approaches target when melee action is out of range")

	# Move adjacent (2, 0) -> AI selects multiattack strike (idx 0) with multiattack flag!
	monster["hex_position"] = Vector2i(2, 0)
	var d3 := AIController.get_monster_action(monster, Vector2i(2, 0), grid, players)
	_assert.call(d3.get("action") == "actor_action" and int(d3.get("action_idx", -1)) == 0 and bool(d3.get("multiattack", false)), "MSA-23 adjacent AI selects data-driven multiattack action once recharge ability is spent")

	# Wounded monster selects self-heal action (idx 2)!
	monster["current_hp"] = 20
	var d4 := AIController.get_monster_action(monster, Vector2i(2, 0), grid, players)
	_assert.call(d4.get("action") == "actor_action" and int(d4.get("action_idx", -1)) == 2, "MSA-24 wounded AI selects non-save self-heal action")
	grid.free()

static func _check_loaded_crown_and_srd_monsters(_assert: Callable) -> void:
	for monster_id in ["goblin_chief", "wight", "young_red_dragon", "troll"]:
		var data := DataLoader.get_monster(monster_id)
		_assert.call(not data.is_empty(), "MSA-25 loaded monster '%s' exists in DataLoader" % monster_id)
		var actions: Array = data.get("actions", [])
		_assert.call(not actions.is_empty(), "MSA-26 loaded monster '%s' has data-driven actions" % monster_id)
		for action in actions:
			var err := SharedActorAction.action_error(action)
			_assert.call(err.is_empty(), "MSA-27 loaded monster '%s' action '%s' validates (%s)" % [monster_id, str(action.get("id", "")), err])
		if data.has("multiattack"):
			var m_err := SharedActorAction.multiattack_error(data.multiattack, data.get("attacks", []) + actions)
			_assert.call(m_err.is_empty(), "MSA-28 loaded monster '%s' multiattack validates (%s)" % [monster_id, m_err])

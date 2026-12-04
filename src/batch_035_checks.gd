class_name Batch035Checks
extends RefCounted

class SequenceHud extends CombatHUD:
	func add_log(_message: String, _publish_activity: bool = true) -> void:
		pass

class SequenceHost extends CombatState:
	var hits: Array = []
	var drop_first := false
	var stop_after_first := false
	func _flash_hex(_coord: Vector2i, _color: Color) -> void:
		pass
	func _execute_monster_attack(monster: Dictionary, target_name: String, attack_idx: int) -> void:
		var target := AICommand._target_character(target_name, player_entities)
		last_monster_weapon_attack_result = {}
		await super._execute_monster_attack(monster, target_name, attack_idx)
		hits.append({"target": target_name, "attack_idx": attack_idx, "result": last_monster_weapon_attack_result.duplicate(true)})
		if drop_first and hits.size() == 1:
			target.current_hp = 0
			target.is_alive = false
		if stop_after_first and hits.size() == 1:
			monster.is_alive = false

class OwnerRetestBattle extends CombatState:
	func _ready() -> void:
		hud.turn_budget = turn_budget
		hud.action_selected.connect(_on_hud_action)

static func load_fixtures() -> void:
	if not DataLoader.get_monster("fixture:b035_drainer").is_empty(): return
	DataLoader._load_json_file("res://data/fixtures/batch_035/classes/profile.json", "class")
	DataLoader._load_json_file("res://data/fixtures/batch_035/monsters/drainer.json", "monster")
	DataLoader._load_json_file("res://data/fixtures/batch_035/monsters/printed_bear.json", "monster")

static func feature(index: int) -> Dictionary:
	return DataLoader.get_character_class("fixture:b035_class").features_by_level["1"][index].duplicate(true)

static func drain_rule() -> Dictionary:
	return DataLoader.get_monster("fixture:b035_drainer").attacks[0].extra_effects[0].rule.duplicate(true)

static func run(check: Callable) -> void:
	load_fixtures()
	check.call(DataLoader.get_load_errors().is_empty(), "035 neutral profile class and max-HP creature load: %s" % str(DataLoader.get_load_errors()))
	_max_hp(check)
	_profiles(check)
	_monster_printed_attack(check)
	_physical_grips(check)
	_equipment_grips(check)
	_actor_save_action(check)
	_monster_spell_stats(check)
	_druid_form_controls(check)
	await _actor_save_host(check)
	await _monster_binding_host(check)
	await _monster_multiattack(check)
	await _monster_recharge(check)
	review_stress(check)

static func run_owner_retests(check: Callable) -> void:
	await (Engine.get_main_loop() as SceneTree).process_frame
	await _owner_drag_checks(check)
	_owner_resurgence_checks(check)

static func _owner_retest_battle(actor: Character) -> CombatState:
	var battle: CombatState = preload("res://scenes/combat.tscn").instantiate()
	battle.set_script(OwnerRetestBattle)
	(Engine.get_main_loop() as SceneTree).root.add_child(battle)
	battle.active_character = actor
	battle.active_combatant = {"is_player": true, "entity": actor}
	battle.current_player_idx = 0
	battle.player_entities = [{"character": actor, "hex_position": Vector2i.ZERO}]
	battle.turn_budget.reset(actor, battle.player_entities)
	battle.hud.update_hud(actor, battle.tracker)
	return battle


static func _owner_drag_checks(check: Callable) -> void:
	for id in ["goblin", "constrictor_snake"]:
		for blocked in [false, true]:
			var actor := Batch031Checks._character("drag_fighter", 100)
			var battle := _owner_retest_battle(actor)
			var grid := battle.hex_grid
			var start := Vector2i.ZERO
			var destination := Vector2i(1, 0)
			var victim_start := Vector2i(-1, 0)
			var witness_start := Vector2i(0, -1)
			var farther := Vector2i(2, 0)
			for coord in [start, destination, victim_start, witness_start, farther]:
				var tile := HexTile.new()
				tile.coord = coord
				tile.is_visible = true
				tile.is_revealed = true
				grid.add_tile(tile)
			CombatPerception.configure_ambient_light(grid, "bright")
			var victim := DataLoader.get_monster(id).duplicate(true)
			victim.merge({"id": "held_" + id, "hex_position": victim_start, "is_alive": true, "current_hp": 20, "reaction_available": true}, true)
			var witness := DataLoader.get_monster("goblin_minion").duplicate(true)
			witness.merge({"id": "unheld_goblin", "hex_position": witness_start, "is_alive": true, "current_hp": 20, "reaction_available": true}, true)
			battle.monster_entities = [victim, witness]
			var grip := TetherRules.bind_grip(actor, victim, 12)
			battle.combat_grips.append(grip)
			battle.remaining_speed = 6.0
			if blocked:
				grid.get_tile(start).custom_properties["blocks_movement"] = true
			battle._update_grid_entities()
			await battle._on_hex_clicked(destination)
			var label := "CXM-24 %s %s drag" % [id, "blocked" if blocked else "legal"]
			check.call(battle.player_entities[0].hex_position == (start if blocked else destination) and victim.hex_position == (victim_start if blocked else start)
				and battle.remaining_speed == (6.0 if blocked else 4.0) and battle.combat_grips == [grip]
				and TetherRules.has_source(victim, grip.source), label + " preserves the exact grip and settles both positions and movement spend")
			check.call(victim.reaction_available and witness.reaction_available == blocked and witness.hex_position == witness_start,
				label + " only lets the stationary unheld Goblin attack on a legal step")
			if not blocked:
				await battle._on_hex_clicked(farther)
				check.call(battle.player_entities[0].hex_position == farther and victim.hex_position == destination
					and battle.remaining_speed == 2.0 and battle.combat_grips == [grip] and victim.reaction_available,
					label + " continues with the same victim and cost on the next step")
			battle.free()


static func _owner_resurgence_checks(check: Callable) -> void:
	var druid := Character.new()
	druid.initialize("Resurgence retest", "human", "druid", AbilityScores.new())
	while druid.level < 5: druid.level_up()
	druid.feature_uses["druid_wild_shape_uses"] = 0
	var initial_slots := int(druid.spell_slots["1"])
	var battle := _owner_retest_battle(druid)
	var hud := battle.hud
	var old_test_mode := GameManager.test_mode
	GameManager.test_mode = true
	var first := _resurgence_menu_rows(hud)
	check.call(first.x >= 0 and first.y >= 0 and not hud.feature_list.is_item_disabled(first.x)
		and hud.feature_list.is_item_disabled(first.y), "CXM-48 Features shows only slot to Wild Shape available with an empty pool")
	if first.x >= 0 and first.y >= 0:
		hud._on_feature_selected(first.x)
		var reverse := _resurgence_menu_rows(hud)
		check.call(hud.feature_list.is_item_disabled(reverse.x) and not hud.feature_list.is_item_disabled(reverse.y)
			and int(druid.feature_uses["druid_wild_shape_uses"]) == 1 and int(druid.spell_slots["1"]) == initial_slots - 1,
			"CXM-48 Features immediately shows the reverse exchange and settles the selected slot")
		hud._on_feature_selected(reverse.y)
		var spent := _resurgence_menu_rows(hud)
		check.call(hud.feature_list.is_item_disabled(spent.x) and hud.feature_list.is_item_disabled(spent.y)
			and int(druid.feature_uses["druid_wild_shape_uses"]) == 0 and int(druid.spell_slots["1"]) == initial_slots
			and int(druid.created_spell_slots.get("1", 0)) == 1 and battle.turn_budget.can_spend("action") and battle.turn_budget.can_spend("bonus_action"),
			"CXM-48 both menu exchanges work in one turn and use neither Action nor Bonus Action")
	GameManager.test_mode = old_test_mode
	battle.free()


static func _resurgence_menu_rows(hud: CombatHUD) -> Vector2i:
	hud._show_feature_selection()
	var rows := Vector2i(-1, -1)
	for i in hud.feature_list.item_count:
		var label := hud.feature_list.get_item_text(i)
		if label.begins_with("Wild Resurgence: Slot → Wild Shape"): rows.x = i
		if label.begins_with("Wild Resurgence: Wild Shape → Level 1 Slot"): rows.y = i
	return rows


static func _monster_spell_stats(check: Callable) -> void:
	var monster := {"id": "fixture:caster", "name": "Caster", "current_hp": 20, "max_hp": 20, "is_alive": true, "ability_scores": {"STR": 10, "DEX": 10, "CON": 10, "INT": 10, "WIS": 10, "CHA": 16}, "spellcasting_ability": "CHA", "spell_save_dc": 17, "spell_attack_bonus": 11, "spells": []}
	var host := CombatState.new()
	var caster := host._make_monster_spellcaster(monster)
	var original := DataLoader.get_spell("fire_bolt")
	var spell := CombatState._monster_spell_profile(monster, original)
	check.call(caster.get_spellcasting_ability() == "CHA" and SpellPermissionRules.save_dc(caster, spell) == 17 and not original.has("_save_dc_override"), "CXM-53 monster spell profile preserves printed casting ability and DC without mutating the catalog")
	var rolls := []
	var listener := func(details: Dictionary):
		if int(details.get("sides", 0)) == 20: rolls.append(int(details.get("total", 0)))
	Dice.dice_rolled.connect(listener)
	var cast := SpellResolutionContext.new()
	cast.caster = caster
	cast.target = {"id": "fixture:spell_dummy", "name": "Dummy", "armor_class": 1000, "current_hp": 100, "max_hp": 100, "is_alive": true, "conditions": {}}
	cast.spell = spell
	cast.distance_feet = 5
	var result := SpellAttackResolver.resolve(cast)
	Dice.dice_rolled.disconnect(listener)
	check.call(not rolls.is_empty() and int(result.get("attack_roll", -1000)) - int(rolls[0]) == 11, "CXM-53 printed spell attack bonus reaches the shared spell attack resolver")
	var innate_monster := {
		"id": "fixture:innate_caster", "name": "Innate", "current_hp": 20, "max_hp": 20, "is_alive": true,
		"ability_scores": {"STR": 10, "DEX": 10, "CON": 10, "INT": 10, "WIS": 14, "CHA": 10},
		"action_resources": [{"id": "fixture:daily_bolt", "name": "Daily Fireball", "resource_pool": {"id": "fixture:daily_spell_pool", "capacity_formula": 1, "initial_quantity": 1, "recovery": {"long_rest_completed": {"mode": "restore_to_capacity"}}}}],
		"spells": [
			{"id": "fireball", "at_will": false, "resource_pool_id": "fixture:daily_spell_pool", "components": ["V", "S"], "save_dc": 15},
			{"id": "magic_missile", "at_will": true, "components": ["V", "S"]}
		],
		"spell_slots": {}
	}
	var fb_entry := SharedActorAction.spell_entry(innate_monster, "fireball")
	var fb_base := DataLoader.get_spell("fireball")
	var fb_prof := CombatState._monster_spell_profile(innate_monster, fb_base, fb_entry)
	check.call(fb_prof.components == ["V", "S"] and fb_base.components != ["V", "S"] and int(fb_prof.get("_save_dc_override", 0)) == 15, "CXM-53 monster spell entry overrides components and DC without mutating the catalog")
	var owner := CombatState._monster_action_actor(innate_monster)
	check.call(SharedActorAction.spell_available(innate_monster, fb_entry, fb_base), "CXM-53 daily monster spell is available before spending its pool")
	var paid := CombatState._spend_monster_spell_cost(innate_monster, caster, fb_base, fb_entry)
	check.call(paid.get("success", false) and not SharedActorAction.spell_available(innate_monster, fb_entry, fb_base), "CXM-53 daily monster spell spends its exact pool once")
	var mm_entry := SharedActorAction.spell_entry(innate_monster, "magic_missile")
	check.call(SharedActorAction.spell_available(innate_monster, mm_entry, DataLoader.get_spell("magic_missile")), "CXM-53 at-will monster spell is available without spell slots")
	host.free()

static func _druid_form_controls(check: Callable) -> void:
	var druid := Batch031Checks._character("fixture:b035_druid", 24)
	druid.class_id = "druid"
	druid.level = 4
	druid.features.append({"id": "druid_wild_shape", "name": "Wild Shape", "resource_id": "druid_wild_shape_uses"})
	druid.feature_uses["druid_wild_shape_uses"] = 2
	check.call(not DruidRules.is_eligible_form(druid, {"id": "swarm_of_rats", "creature_type": "swarm", "challenge_rating": 0.25}), "CXM-53 held swarms are never offered as Wild Shape forms")
	var wolf_ok := DruidRules.learn_form(druid, "wolf")
	check.call(wolf_ok, "CXM-53 Druid learns a legal Wild Shape form")
	var shaped := DruidRules.transform(druid, "wolf")
	check.call(shaped.get("success", false) and druid.get_creature_size() == "medium" and DruidRules.current_attack_profiles(druid).size() >= 1, "CXM-53 Wild Shape form exposes shared attack profiles and size")
	var reverted := DruidRules.revert(druid)
	check.call(reverted and not DruidRules.is_shaped(druid), "CXM-53 Wild Shape revert restores normal form")
	var host := CombatState.new()
	druid.wild_shape_state = {"form_id": "wolf"}
	# Verify _attack_action_swings uses form multiattack when present (or 1 when absent).
	check.call(host._attack_action_swings(druid) == 1, "CXM-53 shaped Druid uses shared extra-attack swing count")
	druid.wild_shape_state.clear()
	host.free()

static func _actor_save_action(check: Callable) -> void:
	var action := {"id": "fixture:burst", "name": "Burst", "range_feet": 20, "save_dc": 14, "steps": [{"id": "save", "type": "save", "save": "STR"}, {"id": "damage", "type": "damage", "damage": "4", "damage_type": "force", "gate": "failed_save", "gate_step": "save"}]}
	var attacker := Batch031Checks._character("fixture:action_actor", 30)
	var target := Batch031Checks._character("fixture:action_target", 30)
	target.add_condition("paralyzed", 1)
	var result := SharedActorAction.execute(attacker, target, action)
	check.call(result.get("success", false) and not result.get("saved", true) and target.current_hp == 26 and int(result.get("damage", 0)) == 4, "CXM-53 save-only actor action uses the shared ordered save and damage executor")
	var renamed := action.duplicate(true)
	renamed.id = "fixture:renamed_action"
	check.call(SharedActorAction.action_error(renamed).is_empty(), "CXM-53 renamed save action requires no registration")
	renamed.steps.append({"id": "unknown", "type": "effect", "effects": []})
	check.call(not SharedActorAction.action_error(renamed).is_empty(), "CXM-53 unsupported actor action step refuses before execution")
	var half_and_effect := {
		"id": "fixture:breath", "name": "Poison Breath", "range_feet": 15, "save_dc": 14,
		"target": "area", "shape": "cone", "size": 15,
		"steps": [
			{"id": "save", "type": "save", "save": "CON"},
			{"id": "damage", "type": "damage", "damage": "6", "damage_type": "poison", "half_on_save": true},
			{"id": "cond", "type": "effect", "gate": "failed_save", "gate_step": "save", "effects": [{"type": "grant_condition", "condition": "poisoned"}]}
		]
	}
	check.call(SharedActorAction.action_error(half_and_effect).is_empty(), "CXM-53 area save action with half_on_save and effect step validates")
	var saved_target := Batch031Checks._character("fixture:saved_target", 30)
	saved_target.ability_scores.set_score("CON", 30)
	saved_target.add_modifier("roll", "save:CON", 20, 10)
	var failed_target := Batch031Checks._character("fixture:failed_target", 30)
	failed_target.add_modifier("roll", "save:CON", -30, 10)
	var area_res := SharedActorAction.execute(attacker, [saved_target, failed_target], half_and_effect)
	check.call(area_res.get("success", false) and saved_target.current_hp == 27 and not saved_target.has_condition("poisoned") and failed_target.current_hp == 24 and failed_target.has_condition("poisoned"), "CXM-53 area save action halves damage on save and applies condition on fail")

static func _actor_save_host(check: Callable) -> void:
	var block := DataLoader.get_monster("fixture:save_actor").duplicate(true)
	block.merge({"id": "fixture:save_actor_instance", "is_alive": true, "current_hp": 10, "hex_position": Vector2i.ZERO, "conditions": {}}, true)
	var target := Batch031Checks._character("fixture:host_target", 30)
	target.add_condition("paralyzed", 1)
	var host := SequenceHost.new()
	var hud := SequenceHud.new()
	host.hud = hud
	host.hex_grid = Batch053Checks.grid()
	host.player_entities = [{"character": target, "hex_position": Vector2i(1, 0)}]
	host.monster_entities = [block]
	host.active_combatant = {"entity": block, "is_player": false}
	var owner := CombatState._monster_action_actor(block)
	var intent := AIController.get_monster_action(block, Vector2i.ZERO, host.hex_grid, host.player_entities)
	var command := AICommand.from_decision(intent, block, host.player_entities, host.hex_grid)
	check.call(command != null and command.action_type == "actor_action", "CXM-53 loaded save-only action is selected and validated by ordinary monster AI")
	await host._execute_monster_actor_action(block, target.character_name, 0)
	check.call(target.current_hp == 26, "CXM-53 ordinary monster action host executes the loaded save and damage")
	check.call(not SharedActorAction.available(owner, block.actions[0]), "CXM-53 daily action spends its exact source once")
	await host._execute_monster_actor_action(block, target.character_name, 0)
	check.call(target.current_hp == 26, "CXM-53 spent daily action cannot execute again")
	var source := SharedActorAction.resource_source(owner, block.actions[0])
	ResourcePoolRules.recover(owner, owner.features[0], source, "long_rest_completed")
	check.call(SharedActorAction.available(owner, block.actions[0]), "CXM-53 declared Long Rest restores the daily action source")
	var grid := host.hex_grid
	hud.free()
	host.free()
	grid.free()

static func _monster_recharge(check: Callable) -> void:
	var block := DataLoader.get_monster("fixture:srd_ape").duplicate(true)
	block.merge({"id": "fixture:ape_instance", "is_alive": true, "current_hp": 19, "max_hp": 19, "hex_position": Vector2i.ZERO, "conditions": {}}, true)
	var host := SequenceHost.new()
	var hud := SequenceHud.new()
	host.hud = hud
	host.hex_grid = Batch053Checks.grid()
	var target := Batch031Checks._character("fixture:ape_target", 100)
	host.player_entities = [{"character": target, "hex_position": Vector2i(2, 0)}]
	host.monster_entities = [block]
	host.active_combatant = {"entity": block, "is_player": false}
	var owner := CombatState._monster_action_actor(block)
	var source := SharedActorAction.resource_source(owner, block.attacks[1])
	await host._execute_monster_attack(block, target.character_name, 1)
	check.call(host.hits[0].result.has("attack_roll") and not SharedActorAction.available(owner, block.attacks[1]), "CXM-53 Ape Rock spends its exact source after a real attack")
	var saved := SharedActorAction.resource_snapshot(owner)
	var restored := SharedActorAction.resource_owner("monster_0", block)
	check.call(SharedActorAction.restore_resources(restored, saved) and not SharedActorAction.available(restored, block.attacks[1]), "CXM-53 actor-owned spent uses survive reconstruction")
	var room_definition: Dictionary = DataLoader.get_campaign("the_lost_crown").dungeons.ruins_of_ashvale.tactical_rooms["1"]
	var room := LocalRoomRules.create(room_definition, [target])
	room.encounter_monsters = ["fixture:srd_ape"]
	room["monster_action_pools"] = {"0": saved}
	check.call(DungeonPersistence.local_error(room).is_empty(), "CXM-53 room checkpoint validates the saved exact actor pool")
	var corrupt := room.duplicate(true)
	corrupt.monster_action_pools["0"]["fixture:rock"] = 2
	check.call(not DungeonPersistence.local_error(corrupt).is_empty(), "CXM-53 room checkpoint rejects an impossible pool balance")
	var stale := AICommand.new("attack", {"target_id": target.character_name, "attack_idx": 1})
	check.call(not stale.is_valid(block, host.player_entities, host.hex_grid), "CXM-53 spent Rock is unavailable to monster AI")
	host.pool_recovery.begin(owner, "turn_started", 1, [5])
	check.call(not SharedActorAction.available(owner, block.attacks[1]), "CXM-53 Ape Rock remains unavailable on a failed recharge")
	host.pool_recovery.begin(owner, "turn_started", 2, [6])
	check.call(SharedActorAction.available(owner, block.attacks[1]), "CXM-53 Ape Rock returns on its printed recharge roll")
	var grid := host.hex_grid
	hud.free()
	host.free()
	grid.free()

static func _monster_multiattack(check: Callable) -> void:
	for id in ["fixture:srd_black_bear", "fixture:renamed_bear"]:
		var block := DataLoader.get_monster(id).duplicate(true)
		block.merge({"id": id + ":instance", "is_alive": true, "current_hp": 19, "hex_position": Vector2i.ZERO, "conditions": {}}, true)
		var first := Batch031Checks._character(id + ":first", 100)
		var second := Batch031Checks._character(id + ":second", 100)
		var host := SequenceHost.new()
		var hud := SequenceHud.new()
		host.hud = hud
		host.hex_grid = Batch053Checks.grid()
		host.player_entities = [{"character": first, "hex_position": Vector2i(1, 0)}, {"character": second, "hex_position": Vector2i(0, 1)}]
		host.monster_entities = [block]
		host.active_combatant = {"entity": block, "is_player": false}
		host.drop_first = true
		await host._execute_monster_action_sequence(block, first.character_name, "attack", 0)
		check.call(host.hits.size() == 2 and host.hits[0].target == first.character_name and host.hits[1].target == second.character_name and host.hits[0].result.has("attack_roll") and host.hits[1].result.has("attack_roll") and host.remaining_attack_swings == 0, "CXM-53 Multiattack resolves two attacks and retargets after a creature falls")
		host.hits.clear()
		host.drop_first = false
		host.stop_after_first = true
		await host._execute_monster_action_sequence(block, second.character_name, "attack", 0)
		check.call(host.hits.size() == 1, "CXM-53 Multiattack stops when its actor is removed during the first strike")
		block.is_alive = true
		host.stop_after_first = false
		host.hits.clear()
		block.conditions["slowed"] = 10
		await host._execute_monster_action_sequence(block, second.character_name, "attack", 0)
		check.call(host.hits.size() == 1 and host.hits[0].target == second.character_name, "CXM-13 a Slowed monster makes one attack instead of its whole Multiattack (%s)" % id)
		block.conditions.erase("slowed")
		host.hits.clear()
		var alternate: Dictionary = block.attacks[0].duplicate(true)
		alternate.id = "alternate"
		block.attacks.append(alternate)
		var primary := str(block.attacks[0].id)
		block.multiattack = {"members": [[primary, "alternate"], [primary, "alternate"]], "limits": {primary: 1}}
		check.call(CombatAction.attack_sequence_error(block.multiattack, block.attacks).is_empty(), "CXM-53 Multiattack validates alternative members and per-action limits")
		await host._execute_monster_action_sequence(block, second.character_name, "attack", 0)
		check.call(host.hits.size() == 2 and host.hits[0].attack_idx == 0 and host.hits[1].attack_idx == 1, "CXM-53 Multiattack chooses another permitted member after reaching a limit")
		host.hits.clear()
		block.actions = [{"id": "burst", "name": "Burst", "range_feet": 5, "save_dc": 14, "steps": [{"id": "save", "type": "save", "save": "STR"}, {"id": "damage", "type": "damage", "damage": "4", "damage_type": "force", "gate": "failed_save", "gate_step": "save"}]}]
		block.multiattack = {"members": [primary, "burst"]}
		second.add_condition("paralyzed", 2)
		var before := second.current_hp
		await host._execute_monster_action_sequence(block, second.character_name, "attack", 0)
		check.call(host.hits.size() == 1 and before - second.current_hp == 4 + int(host.hits[0].result.get("damage", 0)), "CXM-53 one attack and one save-only member share the same action sequence")
		var grid := host.hex_grid
		hud.free()
		host.free()
		grid.free()

static func _monster_printed_attack(check: Callable) -> void:
	var source := {"name": "Renamed strike", "type": "weapon", "ability": "STR", "attack_bonus": 9, "damage": "1d4 + 3", "damage_type": "slashing", "range": 1}
	var profile := CombatState._monster_attack_profile(source)
	var attacker := CombatState._make_temp_monster_character({"id": "fixture:renamed", "name": "Renamed", "ability_scores": {"STR": 10, "DEX": 10, "CON": 10, "INT": 10, "WIS": 10, "CHA": 10}})
	var roll := attacker.make_attack_roll("STR", false, false, profile)
	check.call(roll.total - roll.natural == 9 and roll.activity_modifiers == [{"label": "Attack bonus", "value": 9}], "CXM-53 printed attack bonus controls the roll and its breakdown")
	check.call(profile.fixed_damage and profile.damage == "1d4 + 3" and not source.has("fixed_damage") and not source.has("attack_bonus_override"), "CXM-53 stat-block damage stays fixed without mutating source data")
	var fallback := CombatState._monster_attack_profile({"damage": "1d4"})
	check.call(not fallback.has("attack_bonus_override"), "CXM-53 attacks without a printed bonus retain their existing calculation")
	var created := CombatState._monster_attack_profile({"type": "weapon", "damage": "1d6+DEX"})
	check.call(not created.has("fixed_damage"), "CXM-53 created-creature ability damage remains enabled if control ends")
	var uncontrolled := CreatedCreatureRules.monster({"form_id": "skeleton", "id": "fixture:skeleton", "serial": 1, "max_hp": 13, "current_hp": 13, "position": [0, 0]})
	var skeleton := CombatState._make_temp_monster_character(uncontrolled)
	var dummy := {"id": "fixture:dummy", "name": "Dummy", "armor_class": -100, "current_hp": 1000, "max_hp": 1000, "is_alive": true, "conditions": {}}
	var hit := {}
	for attempt in 20:
		hit = CombatAction.resolve_weapon_attack(skeleton, dummy, CombatState._monster_attack_profile(uncontrolled.attacks[0]))
		if hit.get("hit", false): break
	check.call(hit.get("hit", false) and hit.get("activity_damage", {}).get("modifiers", []).has({"label": "DEX", "value": 3}), "CXM-53 uncontrolled skeleton's actual attack retains its Dexterity damage")
	var initiative := InitiativeTracker.roll_result({"ability_scores": {"DEX": 10}, "initiative_bonus": 7, "conditions": {}})
	check.call(initiative.modifier == 7 and initiative.total - int(initiative.get("rolls", [initiative.total])[0]) == 7, "CXM-53 printed monster initiative modifier is used")
	for id in ["fixture:srd_black_bear", "fixture:renamed_bear"]:
		var block := DataLoader.get_monster(id)
		check.call(not block.is_empty() and CombatAction.attack_sequence_error(block.get("multiattack"), block.get("attacks")).is_empty() and block.multiattack.members.size() == 2, "CXM-53 source and renamed Multiattack members load")
	check.call(not CombatAction.attack_sequence_error({"members": ["missing", "missing"]}, [{"id": "rend"}]).is_empty(), "CXM-53 rejects unknown Multiattack members")
	check.call(not CombatAction.attack_sequence_error({"members": ["rend", "rend"], "limits": {"rend": 1}}, [{"id": "rend"}]).is_empty(), "CXM-53 rejects limits that cannot satisfy the sequence")
	check.call(not CombatAction.attack_sequence_remaining_possible({"members": [["a", "b"], "a"], "limits": {"a": 1}}, ["a", "b"], 1, {"a": 1}), "CXM-53 preserves a limited member needed by a later strike")

static func _max_hp(check: Callable) -> void:
	var rule := drain_rule()
	var a := Batch031Checks._character("b035_hp", 40)
	var r := MaxHpSourceRules.apply(a, rule, "drainer_a:b035:hollow", 6)
	check.call(a.max_hp == 34 and a.current_hp == 34 and r.delta == -6, "035 S-130 reduction lowers maximum and clamps current HP")
	MaxHpSourceRules.apply(a, rule, "drainer_b:b035:hollow", 5)
	check.call(a.max_hp == 29 and a.max_hp_sources.size() == 2, "035 S-130 equivalent rule from a second source instance is owned separately")
	MaxHpSourceRules.remove(a, "drainer_a:b035:hollow")
	check.call(a.max_hp == 35 and a.max_hp_sources.has("drainer_b:b035:hollow"), "035 S-130 removing one equivalent source reverts only its own delta")
	MaxHpSourceRules.apply(a, rule, "drainer_b:b035:hollow", 4)
	check.call(a.max_hp == 31 and int(a.max_hp_sources["drainer_b:b035:hollow"].requested) == 9, "035 S-130 accumulating source adds to its own request")
	var receipts := MaxHpSourceRules.on_event(a, "turn_started")
	check.call(a.max_hp == 30 and receipts.size() == 1, "035 S-130 periodic reduction grows on its declared event")
	var floor_actor := Batch031Checks._character("b035_floor", 10)
	r = MaxHpSourceRules.apply(floor_actor, rule, "big:b035:hollow", 50)
	check.call(floor_actor.max_hp == 1 and r.clamped and int(floor_actor.max_hp_sources["big:b035:hollow"].applied) == -9, "035 S-130 floor clamps applied delta; requested amount is retained")
	MaxHpSourceRules.remove(floor_actor, "big:b035:hollow")
	check.call(floor_actor.max_hp == 10, "035 S-130 clamped source reverts exactly what it applied")
	var inc := {"id": "b035:bolster", "kind": "increase", "amount": 5, "raise_current": true}
	var b := Batch031Checks._character("b035_inc", 20)
	MaxHpSourceRules.apply(b, inc, "ally1:b035:bolster")
	MaxHpSourceRules.apply(b, inc, "ally1:b035:bolster")
	check.call(b.max_hp == 25 and b.current_hp == 25, "035 S-130 non-accumulating reapplication of the same source does not stack")
	MaxHpSourceRules.apply(b, inc, "ally2:b035:bolster")
	MaxHpSourceRules.remove(b, "ally1:b035:bolster")
	check.call(b.max_hp == 25 and b.current_hp == 25, "035 S-130 second equivalent increase survives the first's removal")
	var protected := Batch031Checks._character("b035_aura", 20)
	protected.aura_of_life_sources.append("aura:test")
	r = MaxHpSourceRules.apply(protected, rule, "x:b035:hollow", 5)
	check.call(not r.applied and protected.max_hp == 20, "035 S-130 maximum protection refuses reduction")
	# Save round trip, malformed DTOs and legacy load.
	var dto := a.to_dict()
	check.call(MaxHpSourceRules.saved_error(dto).is_empty(), "035 S-130 live sources produce a valid DTO")
	var back := Character.new()
	back.from_dict(dto)
	check.call(back.max_hp == a.max_hp and back.max_hp_sources == a.max_hp_sources, "035 S-130 sources restore without replaying deltas")
	for defect in ["kind", "sign", "over", "event", "field", "total"]:
		var bad := dto.duplicate(true)
		var e: Dictionary = bad.max_hp_sources["drainer_b:b035:hollow"]
		match defect:
			"kind": e.kind = "drain"
			"sign": e.applied = 3
			"over": e.applied = -999
			"event": e.cure_on = ["sunrise"]
			"field": e["extra"] = 1
			"total": bad.max_hp = -100
		check.call(not MaxHpSourceRules.saved_error(bad).is_empty(), "035 S-130 malformed saved source %s refuses" % defect)
	var legacy := dto.duplicate(true)
	legacy.erase("max_hp_sources")
	check.call(MaxHpSourceRules.saved_error(legacy).is_empty(), "035 S-130 legacy DTO without sources validates")
	# Real completed Long Rest cures declared sources before HP restoration.
	a.current_hp = 5
	RestRules.complete_long_rest([a], {"allow_in_test": true, "skip_campaign_time": true})
	check.call(a.max_hp == 40 and a.max_hp_sources.is_empty() and a.current_hp == 40, "035 S-130 real Long Rest cures the reduction and restores to the cured maximum")
	# Production monster rider consumer.
	var monster := DataLoader.get_monster("fixture:b035_drainer").duplicate(true)
	monster["id"] = "b035_live"
	var t := Batch031Checks._character("b035_victim", 30)
	var results := CombatAction.resolve_monster_attack_effects(monster, t, monster.attacks[0], {"hit": true, "damage": 6})
	check.call(t.max_hp == 24 and t.max_hp_sources.has("b035_live:b035:hollow") and results[0].receipt.delta == -6, "035 S-130 monster attack rider applies damage-dealt reduction owned by the exact creature")
	for defect in ["kind", "amount", "periodic_inc", "cure"]:
		var bad := drain_rule()
		match defect:
			"kind": bad.kind = "drain"
			"amount": bad.amount = "half"
			"periodic_inc": bad.kind = "increase"
			"cure": bad.cure_on = ["dawn"]
		check.call(not MaxHpSourceRules.validate_rule(bad).is_empty(), "035 S-130 malformed rule %s refuses" % defect)

static func _profiles(check: Callable) -> void:
	var a := Batch031Checks._character("b035_profile", 30)
	a.ability_scores.from_dict({"STR": 10, "DEX": 10, "CON": 14, "INT": 10, "WIS": 18, "CHA": 10})
	a.features.append(feature(0))
	a.features.append(feature(1))
	a.features.append(feature(2))
	a.add_condition("blessed", 999)
	var sword := DataLoader.get_item("longsword")
	var p := AttackProfileRules.apply_weapon(a, sword, {"attack_profile_damage_type": "radiant"})
	check.call(p.ability == "WIS" and str(p.damage).begins_with("1d10") and p.damage_type == "radiant" and p._attack_profile.sources.size() == 2, "035 S-126 first qualifying source replaces ability/die/chosen type")
	check.call(int(p.attack_bonus_override) == a.ability_scores.get_ability_modifier("WIS") + a.proficiency_bonus + 1 and str(p.damage).ends_with("+2"), "035 S-126 additive attack/damage bonuses apply on the replaced ability")
	check.call(DataLoader.get_item("longsword").damage == "1d8" and DataLoader.get_item("longsword").damage_type == "slashing" and not DataLoader.get_item("longsword").has("attack_bonus_override"), "035 S-126 catalog weapon record is unchanged")
	p = AttackProfileRules.apply_weapon(a, sword, {"attack_profile_damage_type": "psychic"})
	check.call(p.damage_type == "slashing", "035 S-126 an unoffered damage-type choice keeps the inherited type")
	a.remove_condition("blessed")
	p = AttackProfileRules.apply_weapon(a, sword)
	check.call(p.get("ability", "STR") != "WIS" and p.damage_type == "fire" and p._attack_profile.sources == ["b035:edge"], "035 S-126 condition-gated source drops out; the remaining source still applies")
	var bow := DataLoader.get_item("shortbow")
	p = AttackProfileRules.apply_weapon(a, bow)
	check.call(not p.has("_attack_profile") and p.damage_type == bow.damage_type, "035 S-126 unrelated weapon is inherited unchanged")
	# Real weapon attack resolution.
	a.add_condition("blessed", 999)
	var target := {"id": "b035_dummy", "name": "Dummy", "armor_class": -100, "current_hp": 500, "max_hp": 500, "is_alive": true, "conditions": {}}
	var res := CombatAction.resolve_weapon_attack(a, target, sword, false, false, {"attack_profile_damage_type": "force"})
	check.call(res.get("hit", false) and str(res.get("activity_damage", {}).get("type", "")) == "force", "035 S-126 actual weapon attack settles with the profile's chosen damage type")
	# Spell DC.
	var base := a.get_spell_save_dc()
	check.call(SpellPermissionRules.save_dc(a, {"id": "x", "school": "evocation"}) == base + 2 and SpellPermissionRules.save_dc(a, {"id": "y", "school": "enchantment"}) == base, "035 S-126 spell DC add is scoped to the qualifying school")
	var fixed := {"id": "fixture:b035_fixed", "type": "attack_profile", "source_instance_id": "b035:fixed", "scope": {"kind": "spell", "ids": ["x"]}, "replace": {"save_dc": 17}}
	a.features.append(fixed)
	check.call(SpellPermissionRules.save_dc(a, {"id": "x", "school": "evocation"}) == 19, "035 S-126 fixed DC replacement plus compatible addition apply once each")
	for defect in ["scope", "replace", "add", "spell_field", "weapon_dc", "die", "empty"]:
		var bad := feature(0)
		match defect:
			"scope": bad.scope.kind = "cantrip"
			"replace": bad.replace["range"] = 30
			"add": bad["add"] = {"attack_bonus": "lots"}
			"spell_field": bad.scope.kind = "spell"
			"weapon_dc": bad.replace["save_dc"] = 14
			"die": bad.replace.damage_die = "1d7"
			"empty": bad.erase("replace")
		check.call(not AttackProfileRules.validate_rule(bad).is_empty(), "035 S-126 malformed profile %s refuses" % defect)

## Reviewer stress cases (Batch 035 review).
static func review_stress(check: Callable) -> void:
	load_fixtures()
	var red := {"id": "rv:red", "kind": "reduction", "amount": 0}
	var inc := {"id": "rv:inc", "kind": "increase", "amount": 0, "raise_current": true}
	# ST1 two reductions under the floor: removing one restores the other's full request.
	var a := Batch031Checks._character("rv_a", 10)
	MaxHpSourceRules.apply(a, red, "x:a", 8)
	MaxHpSourceRules.apply(a, red, "y:b", 5)
	check.call(a.max_hp == 1, "035 review ST1 stacked reductions clamp at floor (max=%d)" % a.max_hp)
	MaxHpSourceRules.remove(a, "x:a")
	check.call(a.max_hp == 5, "035 review ST1 removing one clamped reduction re-honors the other's request (max=%d, want 5)" % a.max_hp)
	MaxHpSourceRules.remove(a, "y:b")
	check.call(a.max_hp == 10 and a.max_hp_sources.is_empty(), "035 review ST1 removing all reductions restores the natural maximum (max=%d)" % a.max_hp)
	# ST2 increase then over-floor reduction, removed in either order, never drifts.
	var b := Batch031Checks._character("rv_b", 10)
	MaxHpSourceRules.apply(b, inc, "s:inc", 5)
	MaxHpSourceRules.apply(b, red, "s:red", 20)
	check.call(b.max_hp == 1, "035 review ST2 reduction past increase clamps to floor (max=%d)" % b.max_hp)
	MaxHpSourceRules.remove(b, "s:inc")
	check.call(b.max_hp == 1, "035 review ST2 removing the increase keeps floor (max=%d)" % b.max_hp)
	MaxHpSourceRules.remove(b, "s:red")
	check.call(b.max_hp == 10, "035 review ST2 no drift after both removals (max=%d, want 10)" % b.max_hp)
	# ST3 increase with raise_current; removal clamps current; reduction never raises current.
	var c := Batch031Checks._character("rv_c", 20)
	MaxHpSourceRules.apply(c, inc, "c:inc", 5)
	check.call(c.max_hp == 25 and c.current_hp == 25, "035 review ST3 raise_current increase raises current by the change")
	MaxHpSourceRules.apply(c, inc, "c:inc", 3)
	check.call(c.max_hp == 25, "035 review ST3 non-accumulating increase does not stack or shrink on smaller re-apply (max=%d)" % c.max_hp)
	MaxHpSourceRules.remove(c, "c:inc")
	check.call(c.max_hp == 20 and c.current_hp == 20, "035 review ST3 removing the increase clamps current HP")
	# ST4 downed actor: increase with raise_current does not revive.
	var d := Batch031Checks._character("rv_d", 20)
	d.current_hp = 0
	MaxHpSourceRules.apply(d, inc, "d:inc", 5)
	check.call(d.current_hp == 0 and d.max_hp == 25, "035 review ST4 increase does not revive a 0-HP actor")
	# ST5 refusal before cost: protected maximum creates no entry and changes nothing.
	var e := Batch031Checks._character("rv_e", 20)
	e.aura_of_life_sources.append("aura:x")
	var r := MaxHpSourceRules.apply(e, red, "e:red", 6)
	check.call(not r.applied and e.max_hp == 20 and e.max_hp_sources.is_empty(), "035 review ST5 protected reduction is refused before any change")
	r = MaxHpSourceRules.apply(e, {"id": "bad", "kind": "reduction", "amount": -3}, "e:bad", -1)
	check.call(not r.applied and e.max_hp_sources.is_empty(), "035 review ST5 malformed rule is refused before any change")
	# ST6 legacy DTO without the field and garbage DTO.
	var f := Batch031Checks._character("rv_f", 30)
	var legacy := f.to_dict()
	legacy.erase("max_hp_sources")
	check.call(MaxHpSourceRules.saved_error(legacy).is_empty(), "035 review ST6 legacy DTO without max_hp_sources validates")
	var g := Character.new()
	g.from_dict(legacy)
	check.call(g.max_hp == 30 and g.max_hp_sources.is_empty(), "035 review ST6 legacy DTO restores natural maximum with no sources")
	var bad := legacy.duplicate(true)
	bad["max_hp_sources"] = {"z": {"rule_id": "r", "kind": "increase", "requested": 3, "applied": 9, "accumulate": false, "floor": 1, "cure_on": [], "periodic": {}, "raise_current": false}}
	check.call(not MaxHpSourceRules.saved_error(bad).is_empty(), "035 review ST6 contradictory increase DTO is refused")
	# ST7 round trip with clamped sources keeps exact removal semantics.
	var h := Batch031Checks._character("rv_h", 10)
	MaxHpSourceRules.apply(h, red, "h:a", 8)
	MaxHpSourceRules.apply(h, red, "h:b", 5)
	var dto := h.to_dict()
	check.call(MaxHpSourceRules.saved_error(dto).is_empty(), "035 review ST7 clamped DTO validates")
	var h2 := Character.new()
	h2.from_dict(dto)
	MaxHpSourceRules.remove(h2, "h:a")
	MaxHpSourceRules.remove(h2, "h:b")
	check.call(h2.max_hp == 10, "035 review ST7 reloaded clamped sources revert to natural maximum (max=%d)" % h2.max_hp)
	# ST8 periodic growth honors protection and floor; cure removes exactly.
	var k := Batch031Checks._character("rv_k", 5)
	var rule := drain_rule()
	MaxHpSourceRules.apply(k, rule, "k:drain", 3)
	for _i in 10: MaxHpSourceRules.on_event(k, "turn_started")
	check.call(k.max_hp == 1, "035 review ST8 periodic growth stops at floor (max=%d)" % k.max_hp)
	MaxHpSourceRules.on_event(k, "long_rest_completed")
	check.call(k.max_hp == 5 and k.max_hp_sources.is_empty(), "035 review ST8 cure restores exact natural maximum (max=%d)" % k.max_hp)
	# ST9 profile does not leak into an unrelated actor or the catalog after use.
	var p := Batch031Checks._character("rv_p", 20)
	p.features.append(feature(1))
	var sword := DataLoader.get_item("longsword")
	var prof := AttackProfileRules.apply_weapon(p, sword)
	var q := Batch031Checks._character("rv_q", 20)
	check.call(prof.get("damage_type") == "fire" and AttackProfileRules.apply_weapon(q, sword).get("damage_type") == "slashing" and sword.damage_type == "slashing", "035 review ST9 profile is scoped to its owner and never mutates the catalog")


static func _physical_grips(check: Callable) -> void:
	var first := {"id": "fixture:grip_a", "size": "medium", "current_hp": 10, "is_alive": true, "hex_position": Vector2i(0, 0)}
	var second := {"id": "fixture:grip_b", "size": "medium", "current_hp": 10, "is_alive": true, "hex_position": Vector2i(0, 1)}
	var victim := {"id": "fixture:grip_victim", "size": "medium", "current_hp": 10, "is_alive": true, "hex_position": Vector2i(1, 0)}
	var host := CombatState.new()
	host.combat_grips.append(TetherRules.bind_grip(first, victim, 12, 1, true))
	host.combat_grips.append(TetherRules.bind_grip(second, victim, 14))
	check.call(CombatAction.has_condition(victim, "grappled") and CombatAction.has_condition(victim, "restrained") and is_equal_approx(host._grip_drag_cost(first, victim), 1.0), "CXM-24 each grip applies its condition and the normal drag surcharge")
	check.call(not CombatAction.attack_disadvantage_against(victim, first) and not CombatAction.attack_disadvantage_against(victim, second), "CXM-24 either live grappler is exempt from the grapple disadvantage")
	victim.size = "tiny"
	check.call(is_zero_approx(host._grip_drag_cost(first, victim)), "CXM-24 a Tiny victim adds no drag surcharge")
	victim.size = "medium"
	first.hex_position = Vector2i(8, 8)
	host._enforce_grip_range()
	check.call(host.combat_grips.size() == 1 and CombatAction.has_condition(victim, "grappled") and not CombatAction.has_condition(victim, "restrained"), "CXM-24 out-of-reach only releases the matching grip's conditions")
	check.call(not CombatAction.attack_disadvantage_against(victim, second) and CombatAction.attack_disadvantage_against(victim, first), "CXM-24 a victim attacks its remaining grappler normally and has Disadvantage against another creature")
	CombatAction.apply_condition(victim, "restrained", -1)
	CombatAction.apply_condition(second, "incapacitated", 1)
	host._enforce_grip_range()
	check.call(host.combat_grips.is_empty() and not CombatAction.has_condition(victim, "grappled") and CombatAction.has_condition(victim, "restrained"), "CXM-24 incapacity releases the remaining grip and preserves unrelated restraint")
	var shielded := {"id": "fixture:no_hands", "free_hands": 0, "size": "medium"}
	check.call(not TetherRules.unarmed_control_error(shielded, victim, "grapple", 0).is_empty() and TetherRules.unarmed_control_error(shielded, victim, "shove_prone", 0).is_empty(), "CXM-24 free hands gate Grapple and still permit Shove")
	host.free()


static func _equipment_grips(check: Callable) -> void:
	var actor := Character.new()
	actor.character_id = "fixture:binding_victim"
	var net := DataLoader.get_item("net")
	var rope := DataLoader.get_item("rope")
	var net_copy := InventoryCopies.make_world_record("fixture:net_copy", "net")
	var rope_copy := InventoryCopies.make_world_record("fixture:rope_copy", "rope")
	check.call(TetherRules.bind_equipment(actor, net_copy, net.binding) and TetherRules.bind_equipment(actor, rope_copy, rope.binding), "CXM-24 net and rope bind their exact copies")
	var dto := actor.to_dict()
	check.call(TetherRules.saved_equipment_error(dto).is_empty() and SpellEffectPersistence.saved_state_error(dto).is_empty(), "CXM-24 equipment source and exact copy pass checkpoint validation")
	var broken := dto.duplicate(true)
	broken.equipment_bindings.erase("binding:fixture:net_copy")
	check.call(not TetherRules.saved_equipment_error(broken).is_empty(), "CXM-24 checkpoint rejects the missing bound net")
	broken = dto.duplicate(true)
	broken.condition_sources.restrained.erase("binding:fixture:rope_copy")
	check.call(not TetherRules.saved_equipment_error(broken).is_empty(), "CXM-24 checkpoint rejects the missing rope condition")
	var restored := Character.new()
	restored.from_dict(dto)
	check.call(TetherRules.live_equipment_bindings(restored).size() == 2 and TetherRules.remove_equipment(restored, "binding:fixture:net_copy") == net_copy and restored.has_condition("restrained") and TetherRules.live_equipment_bindings(restored).size() == 1, "CXM-24 restore keeps distinct equipment bindings and releases only the selected copy")
	check.call(not DataLoader.get_feat("grappler").is_empty() and FeatRules.definition_error(DataLoader.get_feat("grappler")).is_empty(), "CXM-24 Grappler definition is present and valid")
	var wrestler := Batch031Checks._character("fixture:grappler_pick")
	while wrestler.level < 4: wrestler.level_up()
	var previous := wrestler.ability_scores.get_permanent_score("DEX")
	var selected := FeatRules.choose_level_feat(wrestler, "grappler|DEX")
	check.call(selected.success and wrestler.ability_scores.get_permanent_score("DEX") == previous + 1 and not FeatRules.choose_level_feat(wrestler, "grappler|STR").success and TetherRules.grip_benefit(wrestler, "unarmed_hit_grip"), "CXM-24 the ordinary feat chooser grants the selected ability and exact Grappler benefits once")
	var wrestler_save := wrestler.to_dict()
	var wrestler_restore := Character.new()
	wrestler_restore.from_dict(wrestler_save)
	check.call(FeatRules.saved_error(wrestler_save).is_empty() and wrestler_restore.ability_scores.get_permanent_score("DEX") == previous + 1 and TetherRules.grip_benefit(wrestler_restore, "grip_drag_same_size_free"), "CXM-24 Grappler restores the benefit and the selected ability without granting it again")
	check.call(not DataLoader.get_monster("constrictor_snake").get("actions", []).is_empty() and not DataLoader.get_monster("giant_spider").get("actions", []).is_empty(), "CXM-24 Constrict and Web load as actor actions")


static func _monster_binding_host(check: Callable) -> void:
	for id in ["constrictor_snake", "giant_spider"]:
		var block := DataLoader.get_monster(id).duplicate(true)
		if block.get("actions", []).is_empty(): continue
		block.merge({"id": "fixture:" + id, "is_alive": true, "current_hp": 20, "hex_position": Vector2i.ZERO, "conditions": {}}, true)
		var host := SequenceHost.new()
		var hud := SequenceHud.new()
		var grid := Batch053Checks.grid()
		var victim := Batch031Checks._character("fixture:" + id + "_victim", 30)
		victim.add_condition("paralyzed", 1)
		host.hud = hud
		host.hex_grid = grid
		host.player_entities = [{"character": victim, "hex_position": Vector2i(1, 0)}]
		host.monster_entities = [block]
		host.active_combatant = {"entity": block, "is_player": false}
		CombatState._monster_action_actor(block)
		await host._execute_monster_actor_action(block, victim.character_name, 0)
		if id == "constrictor_snake":
			check.call(host.combat_grips.size() == 1 and victim.has_condition("grappled") and victim.current_hp < 30, "CXM-24 Constrict uses the normal monster save action host and binds on failure")
			var other := Batch031Checks._character("fixture:second_victim", 30)
			check.call(not TetherRules.monster_grip_available(block, block.actions[0].grip, other), "CXM-24 an occupied body part cannot grapple another creature")
		else:
			check.call(TetherRules.live_equipment_bindings(victim).size() == 1 and victim.has_condition("restrained") and victim.current_hp == 30, "CXM-24 Web creates a destructible restraint rather than damaging its victim")
			check.call(not SharedActorAction.available(block._action_actor, block.actions[0]), "CXM-24 Web spends its recharge pool")
		host.free()
		grid.free()
		hud.free()

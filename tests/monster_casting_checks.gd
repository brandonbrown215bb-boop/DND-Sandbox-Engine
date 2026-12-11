extends RefCounted
## Monster casting: AI-aimed Sphere area spells that hit real recipients,
## monster hit wards (Shield and a renamed copy), and failed-save control spells.

const Controls = preload("res://tests/step26_checks.gd")

static func run(host: Node, check: Callable) -> void:
	var prior := [GameManager.current_state, GameManager.transition_context, GameManager.test_mode, CombatAction.active_turn_serial]
	GameManager.current_state = GameManager.GameState.COMBAT
	GameManager.transition_context = {}
	GameManager.test_mode = true
	var battle: CombatState = preload("res://scenes/combat.tscn").instantiate()
	battle.set_script(Controls.MovementBattle)
	host.add_child(battle)
	for x in range(-2, 18):
		for y in range(-5, 6): Controls._tile(battle, Vector2i(x, y))
	CombatPerception.configure_ambient_light(battle.hex_grid, "bright")
	var a := ConversionBatch002Checks.actor("Monster casting A", "wizard", 5)
	var b := ConversionBatch002Checks.actor("Monster casting B", "wizard", 5)
	for pc in [a, b]:
		pc.max_hp = 500
		pc.current_hp = 500
	battle.player_entities.assign([
		{"character":a, "hex_position":Vector2i(7, 0), "owner_player_index":0},
		{"character":b, "hex_position":Vector2i(8, 0), "owner_player_index":1},
	])
	var mage := Controls._enemy(battle, "Monster casting mage", Vector2i(0, 0))
	mage.actions = []
	mage.spells = [{"id":"fire_bolt"}, {"id":"fireball"}]
	mage.spell_slots = {"3":2}
	_area(battle, a, b, mage, check)
	await _fireball(battle, a, b, mage, check)
	_wards(battle, a, check)
	await _control(battle, a, mage, check)
	battle.monster_entities.erase(mage)
	await _srd(battle, a, b, check)
	await _bonus(battle, a, b, check)
	_ac_data(battle, a, check)
	battle.queue_free()
	await host.get_tree().process_frame
	GameManager.current_state = prior[0]
	GameManager.transition_context = prior[1]
	GameManager.test_mode = prior[2]
	CombatAction.active_turn_serial = prior[3]


static func _area(battle: CombatState, a: Character, b: Character, mage: Dictionary, check: Callable) -> void:
	var live := battle._all_live_combat_entities()
	var pick := AIController._choose_area_spell(mage, mage.hex_position, battle.hex_grid, battle.player_entities, live)
	var radius := 4
	var foot := Targeting.get_sphere_targets(pick.get("center", Vector2i(99, 99)), radius, battle.hex_grid)
	check.call(str(pick.get("spell_id", "")) == "fireball" and int(pick.get("hits", 0)) == 2 and Vector2i(7, 0) in foot and Vector2i(8, 0) in foot and mage.hex_position not in foot, "Monster AI aims Fireball to catch both players and not itself")
	var decision := AIController.get_monster_action(mage, mage.hex_position, battle.hex_grid, battle.player_entities, live)
	check.call(str(decision.get("action", "")) == "cast_area_spell" and str(decision.get("spell_id", "")) == "fireball" and AICommand.from_decision(decision, mage, battle.player_entities, battle.hex_grid, live) != null, "Monster AI turn decision is a valid Fireball cast over a single-target cantrip")
	var ally := Controls._enemy(battle, "Monster casting ally", Vector2i(10, 0))
	live = battle._all_live_combat_entities()
	pick = AIController._choose_area_spell(mage, mage.hex_position, battle.hex_grid, battle.player_entities, live)
	foot = Targeting.get_sphere_targets(pick.get("center", Vector2i(99, 99)), radius, battle.hex_grid) if not pick.is_empty() else []
	check.call(pick.is_empty() or Vector2i(10, 0) not in foot, "Monster AI never centers an area spell on an ally")
	battle.monster_entities.erase(ally)
	mage.spell_slots = {"3":0}
	pick = AIController._choose_area_spell(mage, mage.hex_position, battle.hex_grid, battle.player_entities, battle._all_live_combat_entities())
	check.call(pick.is_empty(), "Monster AI does not pick an area spell it has no slot for")
	mage.spell_slots = {"3":2}


static func _fireball(battle: CombatState, a: Character, b: Character, mage: Dictionary, check: Callable) -> void:
	var bystander := Controls._enemy(battle, "Monster casting bystander", Vector2i(16, 0))
	var hp := [a.current_hp, b.current_hp, int(bystander.current_hp)]
	await battle._execute_monster_area_spell(mage, Vector2i(8, 0), "fireball")
	check.call(a.current_hp < hp[0] and b.current_hp < hp[1] and int(bystander.current_hp) == hp[2] and int(mage.spell_slots.get("3", 0)) == 1, "Monster Fireball damages every creature in the Sphere, spares those outside, and spends one slot")
	battle.monster_entities.erase(bystander)


static func _wards(battle: CombatState, a: Character, check: Callable) -> void:
	var guard := Controls._enemy(battle, "Monster casting ward", Vector2i(3, 3))
	guard.spells = [{"id":"shield"}]
	guard.spell_slots = {"1":1}
	var base := CombatAction.entity_ac(guard)
	check.call(HitWardRules.try_spend(guard, {}, false, base + 5).is_empty() and guard.reaction_available and int(guard.spell_slots["1"]) == 1, "Monster keeps Shield when +5 would not turn the hit into a miss")
	var spent := HitWardRules.try_spend(guard, {}, false, base + 4)
	check.call(str(spent.get("spell_id", "")) == "shield" and CombatAction.entity_ac(guard) == base + 5 and not guard.reaction_available and int(guard.spell_slots["1"]) == 0, "Monster casts Shield from its slots when it turns a hit into a miss")
	guard.reaction_available = true
	guard.spell_slots = {"1":1}
	check.call(HitWardRules.try_spend(guard, {}, false, base + 6).is_empty() and int(guard.spell_slots["1"]) == 1, "Monster does not re-cast Shield while its Shield is still up")
	guard.spell_slots = {"1":0}
	HitWardRules.end_monster_wards(guard)
	check.call(not CombatAction.has_condition(guard, "shield") and CombatAction.entity_ac(guard) == base, "Monster Shield ends at the start of its next turn")
	check.call(HitWardRules.try_spend(guard, {}, false, base).is_empty(), "Monster without a slot left cannot cast Shield")
	guard.spell_slots = {"1":1}
	var missile := CombatAction._resolve_magic_missile(a, guard, DataLoader.get_spell("magic_missile"), {}, 1)
	check.call(bool(missile.get("shield_used", false)) and int(missile.get("damage", -1)) == 0 and int(guard.current_hp) == 100, "Monster casts Shield to negate Magic Missile")
	# Renamed copy: a ward that isn't called shield and can't stop projectiles.
	var fixture := {"id":"monster_ward_fixture", "name":"Glimmer Ward", "level":1, "casting_time":"reaction", "target":"self", "hit_ward":{"condition":"glimmer_ward_fixture", "ac_bonus":3, "duration_rounds":1, "negates_projectiles":false}}
	DataLoader.spells["monster_ward_fixture"] = fixture
	var other := Controls._enemy(battle, "Monster casting glimmer", Vector2i(4, 3))
	other.spells = [{"id":"monster_ward_fixture"}]
	other.spell_slots = {"1":2}
	var other_base := CombatAction.entity_ac(other)
	var mm := CombatAction._resolve_magic_missile(a, other, DataLoader.get_spell("magic_missile"), {}, 1)
	check.call(not bool(mm.get("shield_used", false)) and other.reaction_available, "Monster renamed ward without negates_projectiles is not spent on Magic Missile")
	var copy := HitWardRules.try_spend(other, {}, false, other_base + 1)
	check.call(str(copy.get("name", "")) == "Glimmer Ward" and CombatAction.has_condition(other, "glimmer_ward_fixture") and CombatAction.entity_ac(other) == other_base + 3, "Monster renamed ward copy runs from its hit_ward data")
	DataLoader.spells.erase("monster_ward_fixture")
	battle.monster_entities.erase(guard)
	battle.monster_entities.erase(other)


static func _control(battle: CombatState, a: Character, mage: Dictionary, check: Callable) -> void:
	mage.spells = [{"id":"hold_person"}]
	mage.spell_slots = {"2":1}
	mage.hex_position = Vector2i(5, 0)
	var pick := AIController._choose_offensive_spell(mage, 2, true, a)
	check.call(str(pick.get("id", "")) == "hold_person", "Monster AI picks a failed-save control spell")
	a.add_modifier("roll", "save:WIS", -100, 100)
	await battle._execute_monster_spell(mage, a.character_name, "hold_person")
	check.call(a.has_condition("paralyzed") and int(mage.spell_slots.get("2", 0)) == 0, "Monster Hold Person paralyzes a player who fails the save")
	mage.spell_slots = {"2":1}
	check.call(AIController._choose_offensive_spell(mage, 2, true, a).is_empty(), "Monster AI skips a control spell whose condition the target already has")
	a.remove_condition("paralyzed")
	var fixture := DataLoader.get_spell("hold_person").duplicate(true)
	fixture["id"] = "monster_control_fixture"
	fixture["target_creature_types"] = ["dragon"]
	DataLoader.spells["monster_control_fixture"] = fixture
	mage.spells = [{"id":"monster_control_fixture"}]
	check.call(AIController._choose_offensive_spell(mage, 2, true, a).is_empty(), "Monster AI skips a control spell that can't target this creature type")
	DataLoader.spells.erase("monster_control_fixture")


static func _spawn(battle: CombatState, monster_id: String, label: String, coord: Vector2i) -> Dictionary:
	var m := DataLoader.get_monster(monster_id).duplicate(true)
	m.merge({"id":label, "name":label, "hex_position":coord, "is_alive":true, "current_hp":200, "max_hp":200, "reaction_available":true, "conditions":{}}, true)
	battle.monster_entities.append(m)
	return m


static func _srd(battle: CombatState, a: Character, b: Character, check: Callable) -> void:
	a.reaction_available = false
	b.reaction_available = false
	var coner := Controls._enemy(battle, "Monster casting cone", Vector2i(4, 0))
	coner.attacks = []
	coner.actions = []
	coner.spells = [{"id":"cone_of_cold", "at_will":true}]
	var pick := AIController._choose_area_spell(coner, coner.hex_position, battle.hex_grid, battle.player_entities, battle._all_live_combat_entities())
	check.call(str(pick.get("spell_id", "")) == "cone_of_cold" and int(pick.get("hits", 0)) == 2, "Monster AI aims Cone of Cold from itself to catch both players")
	var hp := [a.current_hp, b.current_hp]
	await battle._execute_monster_area_spell(coner, pick.get("center", Vector2i.ZERO), "cone_of_cold")
	check.call(a.current_hp < hp[0] and b.current_hp < hp[1], "Monster Cone of Cold damages every creature in the cone")
	battle.monster_entities.erase(coner)
	# SRD Mage synced from the SRD 5.2.1 text.
	var srd_mage := _spawn(battle, "mage", "Monster casting SRD mage", Vector2i(2, 4))
	var shield_entry := SharedActorAction.spell_entry(srd_mage, "shield")
	check.call(str(srd_mage.get("creature_type", "")) == "humanoid" and int(srd_mage.get("proficiency_bonus", 0)) == 3 and int(srd_mage.attacks[0].get("attack_bonus", 0)) == 6 and srd_mage.get("multiattack", {}).get("members", []).size() == 3 and shield_entry.has("resource_pool_id") and int(srd_mage.get("spell_save_dc", 0)) == 14, "SRD Mage data carries type, proficiency, attack bonus, three-burst Multiattack and Protective Magic")
	var base := CombatAction.entity_ac(srd_mage)
	var spent := 0
	for i in 4:
		srd_mage.reaction_available = true
		srd_mage.conditions.erase("shield")
		if not HitWardRules.try_spend(srd_mage, {}, false, base + 2).is_empty(): spent += 1
	check.call(spent == 3, "SRD Mage casts Shield from Protective Magic exactly 3 times a day")
	battle.monster_entities.erase(srd_mage)
	check.call(bool(DataLoader.get_monster("hobgoblin_warrior").get("pack_tactics", false)), "SRD Hobgoblin Warrior has executable Pack Tactics")
	var bear := _spawn(battle, "brown_bear", "Monster casting bear", Vector2i(6, 0))
	var claw := -1
	for i in bear.attacks.size():
		if str(bear.attacks[i].get("id", "")) == "claw": claw = i
	await battle._execute_monster_action_sequence(bear, a.character_name, "attack", claw)
	check.call(claw >= 0 and battle.attack_action_total == 2, "Picking a later Multiattack member (Claw) still runs the whole Bite-and-Claw Multiattack")
	battle.monster_entities.erase(bear)
	var wolf := _spawn(battle, "werewolf", "Monster casting werewolf", Vector2i(6, 0))
	var wd := AIController.get_monster_action(wolf, wolf.hex_position, battle.hex_grid, battle.player_entities, battle._all_live_combat_entities())
	var wid := str(wolf.attacks[int(wd.get("attack_idx", 0))].get("id", "")) if wd.has("attack_idx") else ""
	check.call(wid in AIController._multiattack_member_ids(wolf), "Werewolf AI picks a Multiattack member attack, not the non-member Bite (got %s)" % str(wd))
	battle.monster_entities.erase(wolf)
	var dragon := _spawn(battle, "adult_red_dragon", "Monster casting dragon", Vector2i(6, 0))
	var dd := AIController.get_monster_action(dragon, dragon.hex_position, battle.hex_grid, battle.player_entities, battle._all_live_combat_entities())
	check.call(str(dd.get("action", "")) != "cast_spell", "Adult Red Dragon in melee uses its Multiattack, not an at-will spell every turn (got %s)" % str(dd))
	battle.monster_entities.erase(dragon)

static func _turn(battle: CombatState, monster: Dictionary) -> void:
	battle.active_character = null
	battle.current_player_idx = -1
	battle.active_combatant = {"entity":monster, "is_player":false}
	await battle._run_monster_ai()


static func _bonus(battle: CombatState, a: Character, b: Character, check: Callable) -> void:
	a.reaction_available = false
	b.reaction_available = false
	# Lich King (SRD Mage block) starting in melee Misty Steps out from his daily uses.
	var lich := _spawn(battle, "lich_king", "Monster bonus lich", Vector2i(6, 0))
	var before := SharedActorAction.resource_snapshot(CombatState._monster_action_actor(lich))
	await _turn(battle, lich)
	var after := SharedActorAction.resource_snapshot(lich._action_actor)
	var misty := before.keys().filter(func(k): return "misty" in str(k))
	var nearest := mini(HexUtils.get_distance(lich.hex_position, Vector2i(7, 0)), HexUtils.get_distance(lich.hex_position, Vector2i(8, 0)))
	check.call(nearest >= 2 and HexUtils.get_distance(lich.hex_position, Vector2i(6, 0)) <= 6 and misty.size() == 1 and int(after[misty[0]]) == int(before[misty[0]]) - 1, "Lich King in melee casts Misty Step as a Bonus Action from his 3/day uses (at %s)" % str(lich.hex_position))
	battle.monster_entities.erase(lich)
	# Renamed copy: any Bonus Action self-teleport works from its data.
	DataLoader.spells["blink_step_fixture"] = {"id":"blink_step_fixture", "name":"Blink Step", "level":2, "casting_time":"bonus_action", "range":0, "target":"self", "effects":[{"type":"teleport", "distance":4, "requires_sight":true}], "components":["V"]}
	var blinker := Controls._enemy(battle, "Monster bonus blinker", Vector2i(6, 1))
	blinker.attacks = [{"id":"sling", "name":"Sling", "damage":"1d4", "damage_type":"bludgeoning", "range":12}]
	blinker.spells = [{"id":"blink_step_fixture", "at_will":true}]
	var hop := AIController.choose_bonus_teleport(blinker, blinker.hex_position, battle.player_entities, func(spell, dest): return TravelPlacementRules.destination_error(battle, blinker, blinker.hex_position, dest, spell, battle.hex_grid))
	check.call(str(hop.get("spell_id", "")) == "blink_step_fixture" and HexUtils.get_distance(hop.destination, Vector2i(6, 1)) <= 4, "Renamed Bonus Action teleport copy is chosen from its teleport data")
	blinker.spells = [{"id":"blink_step_fixture"}]
	check.call(AIController.choose_bonus_teleport(blinker, blinker.hex_position, battle.player_entities, func(_s, _d): return "").is_empty(), "Monster never spends a spell slot on a Bonus Action teleport")
	DataLoader.spells.erase("blink_step_fixture")
	battle.monster_entities.erase(blinker)
	# Nimble Escape: a retreating goblin Disengages, so no Opportunity Attack.
	var goblin := _spawn(battle, "goblin_chief", "Monster bonus goblin", Vector2i(6, 0))
	goblin.ai_behavior = "defensive"
	goblin.speed = 6
	a.reaction_available = true
	await _turn(battle, goblin)
	check.call(goblin.hex_position != Vector2i(6, 0) and a.reaction_available and not CombatAction.has_condition(goblin, "disengaging"), "Goblin Chief retreating from melee uses Nimble Escape to Disengage and draws no Opportunity Attack")
	a.reaction_available = false
	# Nimble Escape: a goblin in heavy obscurement Hides after acting.
	goblin.ai_behavior = "aggressive"
	goblin.hex_position = Vector2i(0, -4)
	goblin.skills = {"Stealth": 30}
	goblin.speed = 0
	battle.hex_grid.obscurement_sources["monster_bonus_fog"] = {"kind":"fog", "coords":[Vector2i(0, -4)]}
	await _turn(battle, goblin)
	check.call(CombatAction.has_condition(goblin, "hidden"), "Goblin Chief in heavy obscurement Hides with Nimble Escape after acting (%s)" % OrdinaryActionRules.hide_error(goblin, goblin.hex_position, battle.player_entities, battle.hex_grid))
	battle.hex_grid.obscurement_sources.erase("monster_bonus_fog")
	battle.monster_entities.erase(goblin)
	var spawned := {"bonus_actions":[{"ordinary":["disengage"]}], "skills":{"Stealth":6}}
	check.call(AIController.bonus_ordinary_actions(spawned) == ["disengage"], "Bonus Action ordinary options come from monster data")

	# Redirect Attack: the Chief swaps an adjacent ally into the attack.
	var chief := _spawn(battle, "goblin_chief", "Monster redirect chief", Vector2i(6, 0))
	var guard := Controls._enemy(battle, "Monster redirect guard", Vector2i(5, 0))
	guard.current_hp = 40
	var swapped := battle._try_monster_redirect_attack(a, Vector2i(7, 0), chief)
	check.call(is_same(swapped, guard) and guard.hex_position == Vector2i(6, 0) and chief.hex_position == Vector2i(5, 0) and not chief.reaction_available, "Goblin Chief Redirect Attack swaps places with an adjacent ally, who becomes the target")
	check.call(battle._try_monster_redirect_attack(a, Vector2i(7, 0), chief).is_empty(), "Redirect Attack is spent with the reaction")
	chief.reaction_available = true
	guard.hex_position = Vector2i(3, -3)
	check.call(battle._try_monster_redirect_attack(a, Vector2i(7, 0), chief).is_empty() and chief.reaction_available, "Redirect Attack needs an ally within 5 feet")
	var bodyguard := Controls._enemy(battle, "Monster redirect renamed", Vector2i(10, 2))
	bodyguard.reactions = [{"id":"bodyguard_swap_fixture", "name":"Bodyguard Swap", "redirect_attack":{"ally_sizes":["small", "medium"], "range_feet":10}}]
	guard.hex_position = Vector2i(12, 2)
	check.call(is_same(battle._try_monster_redirect_attack(a, Vector2i(7, 0), bodyguard), guard) and bodyguard.hex_position == Vector2i(12, 2), "Renamed redirect reaction copy runs from its redirect_attack data and range")
	battle.monster_entities.erase(chief)
	battle.monster_entities.erase(guard)
	battle.monster_entities.erase(bodyguard)


## Shield of Faith's +2 and Barkskin's floor come from spell data, not spell IDs.
static func _ac_data(battle: CombatState, a: Character, check: Callable) -> void:
	var base := a.get_ac()
	SpellEffects.grant(a, SpellEffects.begin_cast(a, DataLoader.get_spell("shield_of_faith")), "shield_of_faith")
	check.call(a.get_ac() == base + 2, "Shield of Faith's +2 AC comes from its grant_condition ac_bonus")
	DataLoader.spells["faith_glow_fixture"] = {"id":"faith_glow_fixture", "name":"Faith Glow", "level":1, "casting_time":"action", "target":"single", "effects":[{"type":"grant_condition", "condition":"shield_of_faith", "ac_bonus":1}]}
	var b := ConversionBatch002Checks.actor("Monster AC data B", "cleric", 3)
	var b_base := b.get_ac()
	SpellEffects.grant(b, SpellEffects.begin_cast(b, DataLoader.get_spell("faith_glow_fixture")), "shield_of_faith")
	check.call(b.get_ac() == b_base + 1, "Renamed condition-AC spell copy grants its own ac_bonus")
	SpellEffects.grant(b, SpellEffects.begin_cast(b, DataLoader.get_spell("shield_of_faith")), "shield_of_faith")
	check.call(b.get_ac() == b_base + 2, "The same AC condition from two spells doesn't stack; the larger applies")
	DataLoader.spells.erase("faith_glow_fixture")
	var target := Controls._enemy(battle, "Monster AC data target", Vector2i(3, -3))
	target.armor_class = 11
	var sof_cast := SpellEffects.begin_cast(a, DataLoader.get_spell("shield_of_faith"))
	SpellEffects.grant(target, sof_cast, "shield_of_faith")
	check.call(CombatAction.entity_ac(target) == 13, "Monster Shield of Faith adds its data ac_bonus")
	SpellEffects.remove(target, str(sof_cast.get("source_id", "")))
	var bark_cast := SpellEffects.begin_cast(a, DataLoader.get_spell("barkskin"))
	SharedSpell._grant_monster_benefits(target, bark_cast, [{"ac_floor":17}])
	check.call(CombatAction.entity_ac(target) == 17, "Monster Barkskin AC floor comes from its grant_source_benefits data")
	SpellEffects.remove(target, str(bark_cast.get("source_id", "")))
	var copy_cast := bark_cast.duplicate(true)
	copy_cast["spell_id"] = "oak_hide_fixture"
	copy_cast["source_id"] = "oak_hide_fixture_source"
	SharedSpell._grant_monster_benefits(target, copy_cast, [{"ac_floor":15}])
	check.call(CombatAction.entity_ac(target) == 15, "Renamed AC-floor copy works on a monster without the barkskin ID")
	battle.monster_entities.erase(target)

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

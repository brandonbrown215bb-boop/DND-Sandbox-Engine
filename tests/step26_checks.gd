extends RefCounted

class MovementHud extends CombatHUD:
	func request_reaction(_owner_label: String, reaction_id: String, _detail: String, _decision_prompt: String = "Use this reaction?", _ok_title: String = "", _window_title: String = "") -> bool:
		return reaction_id == "fighter_movement"

class MovementBattle extends CombatState:
	func _ready() -> void:
		hud.turn_budget = turn_budget
		hud.movement_mode_selected.connect(_on_movement_mode_selected)
		hex_grid.hex_clicked.connect(_on_hex_clicked)

	func _end_active_turn() -> void:
		pass

static func _tile(battle: CombatState, coord: Vector2i) -> void:
	var tile := HexTile.new()
	tile.coord = coord
	tile.is_visible = true
	tile.is_revealed = true
	battle.hex_grid.add_tile(tile)

static func _select(battle: CombatState, mode: String) -> bool:
	var picker := battle.hud.movement_mode_picker
	for index in picker.item_count:
		if picker.get_item_metadata(index) == mode:
			picker.select(index)
			picker.item_selected.emit(index)
			return true
	return false

static func run(host: Node, check: Callable) -> void:
	var prior := [GameManager.current_state, GameManager.transition_context, GameManager.test_mode, CombatAction.active_turn_serial]
	GameManager.current_state = GameManager.GameState.COMBAT
	GameManager.transition_context = {}
	GameManager.test_mode = true
	var actor := Batch031Checks._character("Step 26 mover", 100)
	var battle: CombatState = preload("res://scenes/combat.tscn").instantiate()
	battle.set_script(MovementBattle)
	battle.get_node("CombatHUD").set_script(MovementHud)
	host.add_child(battle)
	for x in range(10): _tile(battle, Vector2i(x, 0))
	_enemy(battle, "Whispers caster", Vector2i(9, 0))
	_tile(battle, Vector2i(1, -1))
	_tile(battle, Vector2i(2, -1))
	_tile(battle, Vector2i(3, -1))
	CombatPerception.configure_ambient_light(battle.hex_grid, "bright")
	var entry := {"character": actor, "name": actor.character_name, "hex_position": Vector2i.ZERO}
	battle.player_entities.assign([entry])
	battle.active_character = actor
	battle.active_combatant = {"entity": actor, "is_player": true}
	battle.current_player_idx = 0
	battle.remaining_speed = 6.0
	battle._reset_turn_action_economy()
	actor.inventory.unequip(Inventory.Slot.WEAPON)
	actor.inventory.unequip(Inventory.Slot.OFFHAND)
	battle._highlight_reachable()
	await _ordinary(battle, actor, entry, check)
	await _reaction_cast(battle, actor, entry, check)
	await _granted_and_push(host, battle, actor, entry, check)
	await _player_casts(battle, actor, entry, check)
	await _monster_movement(battle, entry, check)
	battle.queue_free()
	await host.get_tree().process_frame
	GameManager.current_state = prior[0]
	GameManager.transition_context = prior[1]
	GameManager.test_mode = prior[2]
	CombatAction.active_turn_serial = prior[3]

static func _ordinary(battle: CombatState, actor: Character, entry: Dictionary, check: Callable) -> void:
	var first := Vector2i(1, 0)
	var second := Vector2i(2, 0)
	battle.hex_grid.get_tile(first).terrain = HexTile.TerrainType.WATER
	battle.hex_grid.get_tile(second).terrain = HexTile.TerrainType.WATER
	battle.remaining_speed = 3.0
	check.call(_select(battle, "swim"), "Step 26 fallback Swim appears in the combat picker")
	await battle._on_hex_clicked(second)
	check.call(entry.hex_position == Vector2i.ZERO and battle.remaining_speed == 3.0, "Step 26 unaffordable fallback swimming refuses before spending")
	await battle._on_hex_clicked(first)
	check.call(entry.hex_position == first and battle.remaining_speed == 1.0, "Step 26 affordable fallback swim costs ten feet per hex")
	battle.hex_grid.get_tile(first).terrain = HexTile.TerrainType.PLAINS
	battle.hex_grid.get_tile(second).terrain = HexTile.TerrainType.PLAINS
	var cells := battle.hex_grid.tiles.keys().map(func(coord): return [coord.x, coord.y])
	var climbing_room := {"cells":cells, "walls":[[2,0]]}
	GameManager.transition_context = {"local_room":climbing_room}
	LocalRoomCombat.bind_grid(battle.hex_grid)
	battle.remaining_speed = 5.0
	_select(battle, "climb")
	await battle._on_hex_clicked(second)
	check.call(entry.hex_position == first and battle.remaining_speed == 5.0, "Step 26 fallback climb refuses a wall when its doubled vertical cost is unaffordable")
	battle.remaining_speed = 6.0
	await battle._on_hex_clicked(second)
	check.call(entry.hex_position == second and battle.remaining_speed == 0.0, "Step 26 fallback Climb spends thirty feet to move onto and clear a ten-foot wall")
	climbing_room.walls.clear()
	LocalRoomCombat.bind_grid(battle.hex_grid)
	GameManager.transition_context = {}
	battle.remaining_speed = 4.0
	actor.add_condition("prone", 20)
	battle._highlight_reachable()
	await battle._on_hex_clicked(Vector2i(3, 0))
	check.call(entry.hex_position == Vector2i(3, 0) and battle.remaining_speed == 2.0 and actor.has_condition("prone"), "Step 26 Prone movement crawls without automatically standing")
	_select(battle, "stand")
	check.call(actor.has_condition("prone") and battle.remaining_speed == 2.0, "Step 26 standing with less than half Speed refuses before spending")
	battle.remaining_speed = 6.0
	_select(battle, "stand")
	check.call(not actor.has_condition("prone") and battle.remaining_speed == 3.0, "Step 26 stand picker costs half Speed")

	entry.hex_position = Vector2i.ZERO
	battle.remaining_speed = 6.0
	battle._reset_turn_action_economy()
	_select(battle, "long_jump")
	await battle._on_hex_clicked(second)
	check.call(entry.hex_position == Vector2i.ZERO and battle.remaining_speed == 6.0, "Step 26 standing long jump uses half Strength")
	await battle._on_hex_clicked(first)
	check.call(entry.hex_position == first and battle.remaining_speed == 5.0, "Step 26 standing long jump spends distance")
	_select(battle, "walk")
	await battle._on_hex_clicked(Vector2i(3, 0))
	_select(battle, "long_jump")
	var crossing := battle.hex_grid.get_tile(Vector2i(4, 0))
	crossing.custom_properties["blocks_movement"] = true
	var landing := Vector2i(6, 0)
	await battle._on_hex_clicked(landing)
	check.call(entry.hex_position == Vector2i(3, 0) and battle.remaining_speed == 3.0, "Step 26 running leap refuses solid crossing before spending")
	crossing.custom_properties.erase("blocks_movement")
	crossing.terrain = HexTile.TerrainType.WATER
	battle.hex_grid.add_difficult_terrain("step26_landing", [landing])
	FighterChecks._seed_die(20, 1)
	var before := battle.remaining_speed
	await battle._on_hex_clicked(landing)
	check.call(entry.hex_position == landing and battle.remaining_speed == before - 3.0 and actor.has_condition("prone"), "Step 26 running jump clears water, pays its distance and falls Prone on a failed difficult landing")
	battle.hex_grid.remove_difficult_terrain("step26_landing")
	actor.remove_condition("prone")
	battle._highlight_reachable()

	GameManager.transition_context = {"local_room":{"cells":cells, "cell_elevations":[{"position":[3,0], "feet":5}]}}
	entry.hex_position = Vector2i.ZERO
	battle.remaining_speed = 6.0
	battle._reset_turn_action_economy()
	battle._highlight_reachable()
	_select(battle, "walk")
	await battle._on_hex_clicked(first)
	_select(battle, "high_jump")
	await battle._on_hex_clicked(Vector2i(3, 0))
	check.call(entry.hex_position == first and battle.remaining_speed == 5.0, "Step 26 a high jump needs an adjacent landing")
	_select(battle, "walk")
	await battle._on_hex_clicked(second)
	_select(battle, "high_jump")
	await battle._on_hex_clicked(Vector2i(3, 0))
	check.call(entry.hex_position == Vector2i(3, 0) and battle.remaining_speed == 3.0, "Step 26 running high jump reaches a five-foot ledge")
	entry.hex_position = second
	battle._reset_turn_action_economy()
	await battle._on_hex_clicked(Vector2i(3, 0))
	check.call(entry.hex_position == second and battle.remaining_speed == 3.0, "Step 26 a standing High Jump cannot reach the same ledge")
	GameManager.transition_context = {}
	entry.hex_position = landing
	battle.active_movement_mode = "walk"

	actor.features.append({"id":"fixture:jump_permission", "effects":[{"type":"always_prepared_spells", "spells":["jump"], "ability":"STR", "maximum_spell_level":1}]})
	actor.spell_slots = {"1":2}
	actor.inventory.add_item("component_pouch")
	var payments := SpellPermissionRules.payment_choices(actor, "jump")
	check.call(not payments.is_empty(), "Step 26 Jump spell has a real payment choice")
	if payments.is_empty(): return
	await battle._on_hud_action("cast_spell", {"spell":payments[0]})
	await battle._on_hex_clicked(landing)
	check.call(actor.has_condition("jumping"), "Step 26 normal spell controls grant the Jump option")
	battle.remaining_speed = 6.0
	battle._highlight_reachable()
	_select(battle, "spell_jump")
	var blocker := battle.monster_entities[0]
	blocker.hex_position = Vector2i(8, 0)
	await battle._on_hex_clicked(Vector2i(8, 0))
	check.call(entry.hex_position == landing and battle.remaining_speed == 6.0 and battle._can_use_spell_jump(), "Step 26 occupied Jump landing refuses without spending movement or the grant")
	blocker.hex_position = Vector2i(9, 0)
	await battle._on_hex_clicked(Vector2i(8, 0))
	check.call(entry.hex_position == Vector2i(8, 0) and battle.remaining_speed == 4.0 and not _select(battle, "spell_jump"), "Step 26 Jump costs ten feet and cannot be selected twice that turn")
	battle._reset_turn_action_economy()
	battle._highlight_reachable()
	check.call(_select(battle, "spell_jump"), "Step 26 a fresh recipient turn restores the active Jump grant")

static func _enemy(battle: CombatState, id: String, coord: Vector2i) -> Dictionary:
	var enemy := DataLoader.get_monster("goblin").duplicate(true)
	enemy.merge({"id":id, "name":id, "hex_position":coord, "is_alive":true, "current_hp":100, "max_hp":100, "reaction_available":true}, true)
	battle.monster_entities.append(enemy)
	return enemy

static func _reaction_cast(battle: CombatState, actor: Character, entry: Dictionary, check: Callable) -> void:
	entry.hex_position = Vector2i(1, 0)
	entry.reaction_available = true
	actor.reaction_available = true
	actor.add_modifier("roll", "save:WIS", -100, 100)
	var caster := battle.monster_entities[0]
	caster.hex_position = Vector2i.ZERO
	var attacks: Array = caster.attacks
	caster.attacks = []
	caster.spells = [{"id":"dissonant_whispers", "at_will":true}]
	var witness := _enemy(battle, "OA witness", Vector2i(1, -1))
	battle.hex_grid.get_tile(Vector2i(4, 0)).terrain = HexTile.TerrainType.PLAINS
	SpatialTriggerFlow.fixtures()
	var hazard := SpatialTriggerFlow.declaration("every_entry")
	battle._spell_zones().add_trigger_area("step26_route_hazard", str(caster.id), hazard, Vector2i(2, 0))
	var budget := battle.remaining_speed
	await battle._execute_monster_spell(caster, actor.character_name, "dissonant_whispers")
	check.call(entry.hex_position == Vector2i(6, 0) and not actor.reaction_available and not entry.reaction_available and caster.reaction_available and not witness.reaction_available and battle.remaining_speed == budget, "Step 26 monster Whispers takes the target Reaction, avoids a hazardous crossing via detour and provokes without spending turn movement (%s, target %s, caster %s, witness %s)" % [entry.hex_position, actor.reaction_available, caster.reaction_available, witness.reaction_available])
	entry.hex_position = Vector2i(1, 0)
	entry.reaction_available = true
	actor.reaction_available = true
	battle.hex_grid.get_tile(Vector2i(2, -1)).custom_properties["blocks_movement"] = true
	await battle._execute_monster_spell(caster, actor.character_name, "dissonant_whispers")
	check.call(entry.hex_position == Vector2i(1, 0) and actor.reaction_available and entry.reaction_available, "Step 26 hazard and blocked detour leave no exit and preserve the target Reaction")
	battle.hex_grid.get_tile(Vector2i(2, -1)).custom_properties.erase("blocks_movement")
	battle._remove_spell_zone("step26_route_hazard")
	caster.attacks = attacks

static func _choose_half_move(host: Node, battle: CombatState, destination: Vector2i, stale: bool) -> void:
	await host.get_tree().process_frame
	if not is_instance_valid(battle) or not battle.fighter_move_waiting: return
	if destination not in battle.fighter_move_choices:
		await battle._on_hud_action("cancel", {})
		return
	if stale: battle.hex_grid.get_tile(destination).custom_properties["blocks_movement"] = true
	await battle._on_hex_clicked(destination)
	await battle._on_hex_clicked(destination)

static func _granted_and_push(host: Node, battle: CombatState, actor: Character, entry: Dictionary, check: Callable) -> void:
	actor.features.append({"id":"champion_remarkable_athlete", "effects": [{"type": "move_after_crit", "label": "Remarkable Athlete"}]})
	entry.hex_position = Vector2i(1, 0)
	actor.reaction_available = true
	entry.reaction_available = true
	var caster := battle.monster_entities[0]
	caster.reaction_available = true
	var destination := Vector2i(3, 0)
	var budget := battle.remaining_speed
	_choose_half_move(host, battle, destination, false)
	await battle._finish_fighter_attack(caster, {}, {"crit":true}, actor)
	check.call(entry.hex_position == destination and caster.reaction_available and actor.reaction_available and battle.remaining_speed == budget, "Step 26 actual critical half-Speed choice preserves normal movement and both Reactions")
	entry.hex_position = Vector2i(1, 0)
	var hit := {"crit":true}
	_choose_half_move(host, battle, destination, true)
	await battle._finish_fighter_attack(caster, {}, hit, actor)
	battle.hex_grid.get_tile(destination).custom_properties.erase("blocks_movement")
	await battle._finish_fighter_attack(caster, {}, hit, actor)
	check.call(entry.hex_position == Vector2i(1, 0) and hit.get("critical_move_offered", false) and battle.remaining_speed == budget, "Step 26 blocked post-hit choice expires and cannot replay")
	GameManager.test_mode = true
	battle._spell_zones().add_trigger_area("step26_push_hazard", str(caster.id), SpatialTriggerFlow.declaration("every_entry"), Vector2i(2, 0))
	var hp := actor.current_hp
	var feet := await battle._push_combat_target(actor, Vector2i.ZERO)
	check.call(feet == 10 and entry.hex_position == destination and actor.current_hp == hp - 3 and caster.reaction_available and actor.reaction_available and battle.remaining_speed == budget, "Step 26 existing push crosses a declared hazard once, with no Opportunity Attack or voluntary movement charge (%s feet, %s damage, %s)" % [feet, hp - actor.current_hp, entry.hex_position])


static func _player_casts(battle: CombatState, actor: Character, entry: Dictionary, check: Callable) -> void:
	var target := battle.monster_entities[0]
	var witness := battle.monster_entities[1]
	target.hex_position = Vector2i(1, 0)
	target.saving_throw_bonuses = {"WIS":-100, "CON":-100}
	target.reaction_available = true
	witness.hex_position = Vector2i(8, 0)
	entry.hex_position = Vector2i.ZERO
	battle._remove_spell_zone("step26_push_hazard")
	battle.active_movement_mode = "walk"
	battle._reset_turn_action_economy()
	actor.features.append({"id":"fixture:movement_casts", "effects":[{"type":"always_prepared_spells", "spells":["dissonant_whispers", "thunderwave"], "ability":"STR", "maximum_spell_level":1}]})
	actor.spell_slots = {"1":2}
	var budget := battle.remaining_speed
	var payments := SpellPermissionRules.payment_choices(actor, "dissonant_whispers")
	check.call(not payments.is_empty(), "Step 26 player can select Dissonant Whispers")
	if payments.is_empty(): return
	await battle._on_hud_action("cast_spell", {"spell":payments[0]})
	await battle._on_hex_clicked(target.hex_position)
	check.call(target.hex_position == Vector2i(7, 0) and not target.reaction_available and actor.reaction_available and battle.remaining_speed == budget and actor.spell_slots["1"] == 1, "Step 26 real player Whispers moves the monster on its own Reaction, outside the caster's movement budget (%s, reaction %s, slots %s)" % [target.hex_position, target.reaction_available, actor.spell_slots])

	target.hex_position = Vector2i(1, 0)
	target.reaction_available = true
	target.damage_immunities = ["thunder"]
	battle._reset_turn_action_economy()
	battle._spell_zones().add_trigger_area("step26_thunderwave_hazard", actor.character_id, SpatialTriggerFlow.declaration("every_entry"), Vector2i(2, 0))
	payments = SpellPermissionRules.payment_choices(actor, "thunderwave")
	check.call(not payments.is_empty(), "Step 26 player can select existing Thunderwave")
	if payments.is_empty(): return
	var hp := int(target.current_hp)
	await battle._on_hud_action("cast_spell", {"spell":payments[0]})
	await battle._on_hex_clicked(Vector2i(1, 0))
	check.call(target.hex_position == Vector2i(3, 0) and int(target.current_hp) == hp - 3 and target.reaction_available and actor.reaction_available and battle.remaining_speed == budget and actor.spell_slots["1"] == 0, "Step 26 loaded Thunderwave pushes through the declared hazard once without paying movement or a Reaction (%s, %s damage, slots %s)" % [target.hex_position, hp - int(target.current_hp), actor.spell_slots])


static func _monster_movement(battle: CombatState, entry: Dictionary, check: Callable) -> void:
	var swimmer := battle.monster_entities[0]
	var start := Vector2i(2, 0)
	var water := Vector2i(1, 0)
	entry.hex_position = Vector2i.ZERO
	swimmer.hex_position = start
	swimmer.spells = []
	swimmer.ai_behavior = "aggressive"
	swimmer.attacks = [{"name":"Claw", "type":"weapon", "attack_bonus":2, "damage":"1", "damage_type":"slashing", "range":1}]
	swimmer.speed = 1
	battle._remove_spell_zone("step26_thunderwave_hazard")
	battle.hex_grid.get_tile(water).terrain = HexTile.TerrainType.WATER
	battle.hex_grid.get_tile(Vector2i(2, -1)).custom_properties["blocks_movement"] = true
	battle.hex_grid.get_tile(Vector2i(3, -1)).custom_properties["blocks_movement"] = true
	battle.active_character = null
	battle.current_player_idx = -1
	battle.active_combatant = {"entity":swimmer, "is_player":false}
	await battle._run_monster_ai()
	check.call(swimmer.hex_position == start, "Step 26 actual monster turn refuses fallback swimming when the step costs more than Speed")
	swimmer.speed = 2
	await battle._run_monster_ai()
	check.call(swimmer.hex_position == water, "Step 26 actual monster turn chooses affordable fallback swimming and can follow with its melee action")

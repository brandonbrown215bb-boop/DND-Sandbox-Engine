## Enemy AI Controller
## Implements simple behaviors (melee rush, ranged retreat, spellcasting) for monster turns.
class_name AIController
extends RefCounted


## Evaluate and return the chosen action for a monster.
## Returns {"action": String, "target_id": String, "move_to": Vector2i, "weapon_idx": int}
static func get_monster_action(monster: Dictionary, monster_coord: Vector2i, hex_grid: HexGrid, players: Array, fear_candidates: Array = [], movement_cost: Callable = Callable()) -> Dictionary:
	var all_candidates := fear_candidates if not fear_candidates.is_empty() else players
	var behavior: String = monster.get("ai_behavior", "aggressive")
	var incapacitated := CombatAction.is_incapacitated(monster)
	var speed_hexes := _monster_speed(monster)
	if incapacitated and speed_hexes <= 0:
		return {"action": "none"}
	
	# Find closest alive, perceptible, non-charmer player character
	var target_player_idx := -1
	var min_dist := 9999
	
	for i in players.size():
		var p: Dictionary = players[i]
		var char_data: Character = p.get("character")
		if char_data == null or not char_data.is_alive or char_data.current_hp <= 0:
			continue
		if CombatAction.avoids_attacking(monster, char_data):
			continue
		var p_coord: Vector2i = p.get("hex_position", Vector2i.ZERO)
		var dist := HexUtils.get_distance(monster_coord, p_coord)
		if not Targeting.has_line_of_effect(monster_coord, p_coord, hex_grid) or not CombatPerception.can_locate_target(monster, char_data, monster_coord, p_coord, hex_grid):
			continue
		if target_player_idx >= 0:
			var held: Array = monster.get("grip_parts", {}).values()
			var previous: Character = players[target_player_idx].get("character")
			if previous.character_id in held and char_data.character_id not in held: continue
			if char_data.character_id in held and previous.character_id not in held: min_dist = 9999
		if dist < min_dist:
			min_dist = dist
			target_player_idx = i

	if target_player_idx == -1:
		# No active players left to fight!
		return {"action": "none"}

	var target_player: Dictionary = players[target_player_idx]
	var target_coord: Vector2i = target_player.get("hex_position", Vector2i.ZERO)
	var target_char: Character = target_player.get("character")
	var target_id: String = target_char.character_name
	if incapacitated:
		if speed_hexes <= 0:
			return {"action": "none"}
		if behavior == "defensive" and min_dist <= 2:
			var retreat_hex := _best_retreat_step(monster, monster_coord, target_coord, min_dist, hex_grid, all_candidates, movement_cost)
			if retreat_hex != monster_coord:
				return {"action": "move", "move_to": retreat_hex}
			return {"action": "none"}
		if min_dist > 1:
			var approach_step := _next_approach_step(monster, monster_coord, target_coord, hex_grid, all_candidates, movement_cost)
			if approach_step != monster_coord:
				return {"action": "move", "move_to": approach_step}
		return {"action": "none"}

	var chosen_actor_action := _choose_actor_action(monster, target_id, players, hex_grid, all_candidates)
	if not chosen_actor_action.is_empty():
		return chosen_actor_action
	var chosen_spell: Dictionary = _choose_offensive_spell(monster, min_dist, CombatPerception.can_see_target(monster, target_char, monster_coord, target_coord, hex_grid))
	if not chosen_spell.is_empty():
		return {
			"action": "cast_spell",
			"target_id": target_id,
			"spell_id": str(chosen_spell.get("id", "")),
		}

	# Determine available attacks
	var attacks: Array = monster.get("attacks", [])
	if attacks.is_empty():
		var action_range := _best_action_range_hexes(monster)
		if action_range > 0 and speed_hexes > 0 and min_dist > action_range:
			var approach := _next_approach_step(monster, monster_coord, target_coord, hex_grid, all_candidates, movement_cost)
			if approach != monster_coord:
				return {"action": "move", "move_to": approach}
		return {"action": "none"}

	# Select best attack based on range
	var chosen_attack_idx := -1
	var preferred_range := 1
	for idx in attacks.size():
		if not SharedActorAction.available(monster.get("_action_actor"), attacks[idx]): continue
		if chosen_attack_idx < 0: chosen_attack_idx = idx
		var range_val: int = CombatAction.weapon_range_hexes(attacks[idx])
		if behavior == "defensive" and min_dist <= 2:
			if range_val > preferred_range:
				chosen_attack_idx = idx
				preferred_range = range_val
			continue
		if min_dist <= range_val:
			chosen_attack_idx = idx
			preferred_range = range_val
			break

	if chosen_attack_idx < 0: return {"action": "none"}
	var chosen_attack: Dictionary = attacks[chosen_attack_idx]
	var attack_range: int = CombatAction.weapon_range_hexes(chosen_attack)

	# A movement reduction cannot grant a move when effective speed is zero.
	if speed_hexes <= 0 and min_dist > attack_range:
		return {"action": "none"}
	# Decide movement & action based on behavior
	match behavior:
		"defensive":
			# If player is too close, try to move back and use ranged attack
			if speed_hexes > 0 and min_dist <= 2:
				var best_hex := _best_retreat_step(monster, monster_coord, target_coord, min_dist, hex_grid, all_candidates, movement_cost)
				# Move away and attack if possible
				if best_hex != monster_coord:
					if HexUtils.get_distance(best_hex, target_coord) > attack_range:
						return {"action":"move", "move_to":best_hex}
					return {
						"action": "move_attack",
						"target_id": target_id,
						"move_to": best_hex,
						"attack_idx": chosen_attack_idx
					}

			# Ranged attack if in range, else move closer
			if min_dist <= attack_range:
				return {
					"action": "attack",
					"target_id": target_id,
					"attack_idx": chosen_attack_idx
				}
			elif speed_hexes > 0:
				var step := _next_approach_step(monster, monster_coord, target_coord, hex_grid, all_candidates, movement_cost)
				if step != monster_coord:
					return {
						"action": "move",
						"move_to": step
					}

		"support":
			# For core MVP monsters: simple aggressive behavior if no heal actions
			# Aggressive rush
			pass

	# Default "aggressive": move towards player and attack
	if min_dist <= attack_range:
		return {
			"action": "attack",
			"target_id": target_id,
			"attack_idx": chosen_attack_idx
		}
	elif speed_hexes > 0:
		var step := _next_approach_step(monster, monster_coord, target_coord, hex_grid, all_candidates, movement_cost)
		if step != monster_coord:
			var new_dist := HexUtils.get_distance(step, target_coord)
			if new_dist <= attack_range:
				return {
					"action": "move_attack",
					"target_id": target_id,
					"move_to": step,
					"attack_idx": chosen_attack_idx
				}
			else:
				return {
					"action": "move",
					"move_to": step
				}

	return {"action": "none"}


static func _best_retreat_step(monster: Dictionary, monster_coord: Vector2i, target_coord: Vector2i, min_dist: int, hex_grid: HexGrid, players: Array, movement_cost: Callable) -> Vector2i:
	var best_hex := monster_coord
	var max_d := min_dist
	for n in HexUtils.get_neighbors(monster_coord):
		if not _can_move(monster, monster_coord, n, hex_grid, movement_cost):
			continue
		if CombatAction.frightened_forbids_movement_closer(monster, monster_coord, n, players):
			continue
		var d := HexUtils.get_distance(n, target_coord)
		if d > max_d:
			max_d = d
			best_hex = n
	return best_hex


static func _next_approach_step(monster: Dictionary, monster_coord: Vector2i, target_coord: Vector2i, hex_grid: HexGrid, players: Array, movement_cost: Callable) -> Vector2i:
	var can_enter := func(coord: Vector2i) -> bool: return hex_grid.has_tile(coord)
	var approach_cost := func(from_hex: Vector2i, to_hex: Vector2i) -> float:
		return 1.0 if to_hex == target_coord else float(movement_cost.call(from_hex, to_hex))
	var path := HexUtils.find_path(monster_coord, target_coord, can_enter, hex_grid.get_hex_cost, 100, approach_cost) if movement_cost.is_valid() else hex_grid.find_path(monster_coord, target_coord)
	if path.size() > 1:
		var step: Vector2i = path[1]
		if _can_move(monster, monster_coord, step, hex_grid, movement_cost) and not CombatAction.frightened_forbids_movement_closer(monster, monster_coord, step, players):
			return step
	var best_hex := monster_coord
	var best_dist := HexUtils.get_distance(monster_coord, target_coord)
	for n in HexUtils.get_neighbors(monster_coord):
		if not _can_move(monster, monster_coord, n, hex_grid, movement_cost):
			continue
		if CombatAction.frightened_forbids_movement_closer(monster, monster_coord, n, players):
			continue
		var d := HexUtils.get_distance(n, target_coord)
		if d < best_dist:
			best_dist = d
			best_hex = n
	return best_hex


static func _monster_speed(monster: Dictionary) -> int:
	if CombatAction.is_speed_zero(monster):
		return 0
	var exhaustion := int(monster.get("exhaustion_level", monster.get("conditions", {}).get("exhaustion", 0)))
	var speed := maxi(0, int(monster.get("speed", 6)) - exhaustion - (2 if not monster.get("fighter_slow_sources", []).is_empty() else 0) - SpellEffects.condition_amount(monster, "speed_reduced") + SpellEffects.condition_amount(monster, "speed_increased"))
	speed = CombatAction.marker_speed(monster, speed)
	return int(floor(float(speed) / 2.0)) if monster.get("fighter_stood_up", false) else speed


static func _action_has_heal(action: Dictionary) -> bool:
	for step in action.get("steps", []):
		if not step is Dictionary: continue
		for eff in step.get("effects", []):
			if eff is Dictionary and str(eff.get("type", "")) == "heal":
				return true
	return false


static func _is_self_action_useful(monster: Dictionary, action: Dictionary) -> bool:
	if str(action.get("target", "target")) != "self":
		return true
	if _action_has_heal(action):
		var cur_hp := int(monster.get("current_hp", 0))
		var max_hp := int(monster.get("max_hp", cur_hp))
		return max_hp > 0 and cur_hp < max_hp
	return true


static func _best_action_range_hexes(monster: Dictionary) -> int:
	var best := 0
	var owner: Character = monster.get("_action_actor")
	for action in monster.get("actions", []):
		if not action is Dictionary or not SharedActorAction.action_error(action).is_empty(): continue
		if not SharedActorAction.available(owner, action, monster): continue
		if str(action.get("target", "target")) == "self": continue
		best = maxi(best, maxi(1, int(floor(float(SharedActorAction.effective_range_feet(action)) / 5.0))))
	return best


static func _choose_actor_action(monster: Dictionary, target_id: String, players: Array, hex_grid: HexGrid, all_candidates: Array) -> Dictionary:
	var actions: Array = monster.get("actions", [])
	if actions.is_empty():
		return {}
	var owner: Character = monster.get("_action_actor")
	var multi_ids: Array[String] = []
	if monster.has("multiattack"):
		multi_ids = SharedActorAction.expand_multiattack(monster.get("multiattack", {}))
	var first_multi_id := multi_ids[0] if not multi_ids.is_empty() else ""
	var best_idx := -1
	var best_score := -1
	var best_is_multi := false
	for index in actions.size():
		var action: Variant = actions[index]
		if not action is Dictionary: continue
		if not SharedActorAction.available(owner, action, monster): continue
		if not _is_self_action_useful(monster, action): continue
		var payload := {"target_id": target_id, "action_idx": index}
		if not AICommand.new("actor_action", payload).is_valid(monster, players, hex_grid, all_candidates):
			continue
		var score := 10
		if action.has("recharge_min") or action.has("resource_pool_id"):
			score += 30
		if str(action.get("target", "target")) == "area":
			score += 20
		if str(action.get("target", "target")) == "self" and _action_has_heal(action):
			score += 25
		var is_multi := not first_multi_id.is_empty() and str(action.get("id", "")) == first_multi_id
		if is_multi:
			score += 15
		if score > best_score:
			best_score = score
			best_idx = index
			best_is_multi = is_multi
	if best_idx < 0:
		return {}
	var chosen := {"action": "actor_action", "target_id": target_id, "action_idx": best_idx}
	if best_is_multi:
		chosen["multiattack"] = true
	return chosen


static func _can_move(monster: Dictionary, from_hex: Vector2i, to_hex: Vector2i, grid: HexGrid, movement_cost: Callable) -> bool:
	if movement_cost.is_valid():
		return float(movement_cost.call(from_hex, to_hex)) <= float(_monster_speed(monster))
	return grid.is_hex_passable(to_hex)


static func _is_charm_caster(monster: Dictionary, character_id: String) -> bool:
	return CombatAction.is_charmed_by(monster, character_id)


static func _choose_offensive_spell(monster: Dictionary, distance: int, target_visible: bool = true) -> Dictionary:
	var best: Dictionary = {}
	var best_level := -1
	var monster_blinded := not target_visible
	for known in monster.get("spells", []):
		var spell_id := str(known.get("id", ""))
		var spell_data: Dictionary = DataLoader.get_spell(spell_id)
		if spell_data.is_empty() or str(spell_data.get("casting_time", "action")) == "reaction":
			continue
		if monster_blinded and bool(spell_data.get("requires_target_sight", false)):
			continue
		if str(spell_data.get("target", "single")) not in ["single", "multi"]:
			continue
		if not spell_data.has("damage") and not SpellProjectileResolver.is_projectile(spell_data) and str(spell_data.get("attack_type", "none")) == "none":
			continue
		if distance > int(spell_data.get("range", 0)):
			continue
		if not SharedActorAction.spell_available(monster, known, spell_data):
			continue
		var spell_level := int(spell_data.get("level", 0))
		if spell_level > best_level:
			best = spell_data
			best_level = spell_level
	return best

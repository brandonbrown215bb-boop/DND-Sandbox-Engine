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
	var chosen_spell: Dictionary = _choose_offensive_spell(monster, min_dist, CombatPerception.can_see_target(monster, target_char, monster_coord, target_coord, hex_grid), target_char)
	# An at-will spell doesn't replace a Multiattack that can already reach the target.
	if not chosen_spell.is_empty() and bool(SharedActorAction.spell_entry(monster, str(chosen_spell.get("id", ""))).get("at_will", false)) and _multiattack_reaches(monster, min_dist):
		chosen_spell = {}
	var area_pick := _choose_area_spell(monster, monster_coord, hex_grid, players, all_candidates)
	if not area_pick.is_empty() and (int(area_pick.hits) >= 2 or (monster.get("attacks", []).is_empty() and int(area_pick.level) >= int(chosen_spell.get("level", -1)))):
		return {"action": "cast_area_spell", "target_coord": area_pick.center, "spell_id": area_pick.spell_id}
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

	# Select best attack based on range; Multiattack members first so a member
	# attack in range starts the whole Multiattack.
	var chosen_attack_idx := -1
	var preferred_range := 1
	var members := _multiattack_member_ids(monster)
	var order: Array = range(attacks.size()).filter(func(i): return str(attacks[i].get("id", "")) in members)
	order.append_array(range(attacks.size()).filter(func(i): return i not in order))
	for idx in order:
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


## Best Sphere area spell center: most living players caught, never the caster
## or another monster. Returns {} or {spell_id, center, hits, level}.
static func _choose_area_spell(monster: Dictionary, monster_coord: Vector2i, hex_grid: HexGrid, players: Array, all_candidates: Array) -> Dictionary:
	var best := {}
	var player_hexes: Array[Vector2i] = []
	for p in players:
		var c: Character = p.get("character")
		if c != null and c.is_alive and c.current_hp > 0 and not CombatAction.avoids_attacking(monster, c): player_hexes.append(p.get("hex_position", Vector2i.ZERO))
	if player_hexes.is_empty(): return best
	var ally_hexes: Array[Vector2i] = [monster_coord]
	for p in players:
		var c: Character = p.get("character")
		if c != null and c.is_alive and CombatAction.avoids_attacking(monster, c): ally_hexes.append(p.get("hex_position", Vector2i.ZERO))
	for e in all_candidates:
		if e is Dictionary and not e.has("character") and not is_same(e, monster) and bool(e.get("is_alive", false)) and e.get("hex_position") is Vector2i: ally_hexes.append(e.hex_position)
	for known in monster.get("spells", []):
		var spell_id := str(known.get("id", ""))
		var spell_data: Dictionary = DataLoader.get_spell(spell_id)
		if spell_data.is_empty() or str(spell_data.get("target", "")) not in ["area", "cone"] or not SharedSpell.uses(spell_data) or str(spell_data.get("casting_time", "action")) == "reaction": continue
		if not spell_data.has("damage") or not SharedActorAction.spell_available(monster, known, spell_data): continue
		var shape: Dictionary = SpellCastTargeting._area_selection_for_spell(null, spell_data)
		if not shape.get("success", false): continue
		var level := int(known.get("slot_level", spell_data.get("level", 0)))
		var centers: Array[Vector2i] = []
		if str(shape.get("shape", "")) == "sphere":
			for ph in player_hexes:
				for h in HexUtils.get_hexes_in_range(ph, int(shape.get("radius", 0))):
					if h not in centers and hex_grid.has_tile(h): centers.append(h)
		else:
			for d in HexUtils.DIRECTIONS: centers.append(monster_coord + d)
			for ph in player_hexes:
				if ph not in centers: centers.append(ph)
		for center in centers:
			var area := AICommand.area_footprint(spell_data, monster_coord, center, hex_grid)
			if area.is_empty(): continue
			var footprint: Array = area.hexes
			if ally_hexes.any(func(a): return a in footprint): continue
			var hits := player_hexes.filter(func(h): return h in footprint and not CoverRules.blocks_target(area.cover_from, h, hex_grid)).size()
			if hits == 0: continue
			if best.is_empty() or hits > int(best.hits) or (hits == int(best.hits) and level > int(best.level)):
				best = {"spell_id":spell_id, "center":center, "hits":hits, "level":level}
	return best


## Ordinary actions (disengage, hide, dash...) the monster's data lets it take as a Bonus Action.
static func bonus_ordinary_actions(monster: Dictionary) -> Array:
	var out := []
	for entry in monster.get("bonus_actions", []):
		if entry is Dictionary:
			for option in entry.get("ordinary", []):
				if str(option) not in out: out.append(str(option))
	return out


## A Bonus Action self-teleport the monster can cast right now from at-will or
## daily uses (never a slot), aimed out of melee: {spell_id, destination} or {}.
## `destination_error` is Callable(spell: Dictionary, destination: Vector2i) -> String.
static func choose_bonus_teleport(monster: Dictionary, coord: Vector2i, players: Array, destination_error: Callable) -> Dictionary:
	var live := players.filter(func(p): return OrdinaryActionRules._alive(p.get("character", p)))
	if not live.any(func(p): return HexUtils.get_distance(coord, p.get("hex_position", coord)) <= 1): return {}
	var reach := 1
	for attack in monster.get("attacks", []): reach = maxi(reach, CombatAction.weapon_range_hexes(attack))
	for known in monster.get("spells", []):
		var data: Dictionary = DataLoader.get_spell(str(known.get("id", "")))
		if data.has("damage") or not str(data.get("save", "")).is_empty(): reach = maxi(reach, int(data.get("range", 0)))
	if reach <= 1: return {}
	for known in monster.get("spells", []):
		if not (bool(known.get("at_will", false)) or known.has("resource_pool_id")): continue
		var spell: Dictionary = DataLoader.get_spell(str(known.get("id", "")))
		if str(spell.get("casting_time", "")) != "bonus_action" or str(spell.get("target", "")) != "self": continue
		if TravelPlacementRules.teleport_effects(spell).is_empty() or not SharedActorAction.spell_available(monster, known, spell): continue
		var distance := TravelPlacementRules.range_hexes(spell)
		var best := coord
		var best_score := -INF
		for candidate in HexUtils.get_hexes_in_range(coord, distance):
			var nearest := 999
			for p in live: nearest = mini(nearest, HexUtils.get_distance(candidate, p.get("hex_position", candidate)))
			if nearest < 2 or not str(destination_error.call(spell, candidate)).is_empty(): continue
			# Out of melee but still within the monster's best reach; then farther is safer.
			var score := float(mini(nearest, reach)) - (100.0 if nearest > reach else 0.0)
			if score > best_score:
				best_score = score
				best = candidate
		if best != coord: return {"spell_id": str(known.get("id", "")), "destination": best}
	return {}


static func _multiattack_member_ids(monster: Dictionary) -> Array:
	var out := []
	for member in monster.get("multiattack", {}).get("members", []):
		for id in ([member] if member is String else member if member is Array else []):
			if str(id) not in out: out.append(str(id))
	return out


static func _multiattack_reaches(monster: Dictionary, distance: int) -> bool:
	var members := _multiattack_member_ids(monster)
	for attack in monster.get("attacks", []):
		if str(attack.get("id", "")) in members and distance <= CombatAction.weapon_range_hexes(attack): return true
	return false


## Condition a single-target save spell grants on a failed save, or "".
static func _failed_save_condition(spell_data: Dictionary) -> String:
	if not spell_data.has("save"): return ""
	for effect in spell_data.get("effects", []):
		if effect is Dictionary and str(effect.get("type", "")) == "grant_condition" and bool(effect.get("on_failed_save", false)):
			return str(effect.get("condition", ""))
	return ""


static func _choose_offensive_spell(monster: Dictionary, distance: int, target_visible: bool = true, target: Character = null) -> Dictionary:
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
		var control := _failed_save_condition(spell_data)
		if not spell_data.has("damage") and not SpellProjectileResolver.is_projectile(spell_data) and str(spell_data.get("attack_type", "none")) == "none" and control.is_empty():
			continue
		if not control.is_empty() and not spell_data.has("damage") and target != null and (target.has_condition(control) or CombatAction.is_immune_to_condition(target, control)):
			continue
		var creature_types: Array = spell_data.get("target_creature_types", [])
		if target != null and not creature_types.is_empty() and target.get_creature_type() not in creature_types:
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

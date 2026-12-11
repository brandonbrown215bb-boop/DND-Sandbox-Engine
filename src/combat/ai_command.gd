## Validated monster intent entering the combat domain.
## AI may choose an action, but combat state is the authority that accepts only
## a legal action, target, weapon index, and one-step movement destination.
class_name AICommand
extends RefCounted

const TYPES := ["attack", "move", "move_attack", "cast_spell", "cast_area_spell", "actor_action", "none"]

var action_type: String
var payload: Dictionary


func _init(kind: String, data: Dictionary = {}) -> void:
	action_type = kind
	payload = data.duplicate(true)


static func from_decision(decision: Dictionary, monster: Dictionary, players: Array, grid: HexGrid, fear_candidates: Array = [], movement_cost: Callable = Callable()) -> AICommand:
	var kind := str(decision.get("action", "none"))
	if kind not in TYPES:
		return null
	var command := AICommand.new(kind, decision)
	if not command.is_valid(monster, players, grid, fear_candidates, false, movement_cost):
		return null
	return command


func is_valid(monster: Dictionary, players: Array, grid: HexGrid, fear_candidates: Array = [], ignore_attack_resource: bool = false, movement_cost: Callable = Callable()) -> bool:
	var all_candidates := fear_candidates if not fear_candidates.is_empty() else players
	if action_type == "none":
		return true
	if monster.is_empty() or grid == null or not bool(monster.get("is_alive", true)) or int(monster.get("current_hp", 1)) <= 0:
		return false
	if action_type in ["attack", "move_attack", "cast_spell", "actor_action"] and CombatAction.is_incapacitated(monster):
		return false
	if action_type == "actor_action":
		var target_id_val := str(payload.get("target_id", ""))
		var target_char := _target_character(target_id_val, players)
		var target_pos: Variant = _target_position(target_id_val, players)
		var index := int(payload.get("action_idx", -1))
		var actions: Array = monster.get("actions", [])
		if target_char == null or not target_pos is Vector2i or CombatAction.is_charmed_by(monster, target_char) or index < 0 or index >= actions.size(): return false
		var action: Dictionary = actions[index]
		var origin: Vector2i = monster.get("hex_position", Vector2i.ZERO)
		if action.has("grip"):
			if TetherRules.grip_size(target_char) > int(PhysicalFactsRules.SIZE_RANKS.get(action.grip.get("maximum_size", "medium"), 3)) or not TetherRules.monster_grip_available(monster, action.grip, target_char): return false
		if (action.has("grip") or action.has("binding_item")) and not CombatPerception.can_see_target(monster, target_char, origin, target_pos, grid): return false
		if not SharedActorAction.action_error(action).is_empty() or not SharedActorAction.available(monster.get("_action_actor"), action) or not SharedActorAction.in_range(action, origin, target_pos) or not Targeting.has_line_of_effect(origin, target_pos, grid) or not CombatAction.can_locate_target(monster, target_char, origin, target_pos, grid): return false
	if action_type in ["attack", "move_attack"]:
		var target_id_val := str(payload.get("target_id", ""))
		if target_id_val.is_empty() or not _has_living_target(target_id_val, players):
			return false
		var target_char := _target_character(target_id_val, players)
		if target_char != null and CombatAction.is_charmed_by(monster, target_char):
			return false
		var target_pos: Variant = _target_position(target_id_val, players)
		if target_char != null and target_pos is Vector2i and not CombatAction.can_locate_target(monster, target_char, monster.get("hex_position", Vector2i.ZERO), target_pos, grid):
			return false
		var attack_idx_val := int(payload.get("attack_idx", -1))
		var attacks: Array = monster.get("attacks", [])
		if attack_idx_val < 0 or attack_idx_val >= attacks.size():
			return false
		if not ignore_attack_resource and not SharedActorAction.available(monster.get("_action_actor"), attacks[attack_idx_val]): return false
		for effect in attacks[attack_idx_val].get("extra_effects", []):
			if effect.get("type") == "grip_on_hit" and not TetherRules.monster_grip_available(monster, effect, target_char): return false
		var attack_origin: Vector2i = payload.get("move_to", monster.get("hex_position", Vector2i.ZERO)) if action_type == "move_attack" else monster.get("hex_position", Vector2i.ZERO)
		if not Targeting.has_line_of_effect(attack_origin, target_pos, grid) or not Targeting.has_line_of_sight(attack_origin, target_pos, grid) or HexUtils.get_distance(attack_origin, target_pos) > CombatAction.weapon_range_hexes(attacks[attack_idx_val]):
			return false
	if action_type == "cast_spell":
		var target_id_val := str(payload.get("target_id", ""))
		if target_id_val.is_empty() or not _has_living_target(target_id_val, players):
			return false
		var target_char := _target_character(target_id_val, players)
		if target_char != null and CombatAction.is_charmed_by(monster, target_char):
			return false
		var target_pos: Variant = _target_position(target_id_val, players)
		if target_char != null and target_pos is Vector2i and not CombatAction.can_locate_target(monster, target_char, monster.get("hex_position", Vector2i.ZERO), target_pos, grid):
			return false
		var spell_id_val := str(payload.get("spell_id", ""))
		var spell_data: Dictionary = DataLoader.get_spell(spell_id_val)
		if spell_data.is_empty() or str(spell_data.get("casting_time", "action")) == "reaction":
			return false
		if str(spell_data.get("target", "single")) not in ["single", "multi"]:
			return false
		var known_entry := SharedActorAction.spell_entry(monster, spell_id_val)
		if not SharedActorAction.spell_available(monster, known_entry, spell_data):
			return false
		var target_position: Variant = _target_position(target_id_val, players)
		if target_position == null or not target_position is Vector2i:
			return false
		var spell_dist := HexUtils.get_distance(monster.get("hex_position", Vector2i.ZERO), target_position)
		if spell_dist > int(spell_data.get("range", 0)):
			return false
		if not Targeting.has_line_of_sight(monster.get("hex_position", Vector2i.ZERO), target_position, grid):
			return false
		if bool(spell_data.get("requires_target_sight", false)) and not CombatPerception.can_see_target(monster, target_char, monster.get("hex_position", Vector2i.ZERO), target_position, grid):
			return false
	if action_type == "cast_area_spell":
		var spell_id_val := str(payload.get("spell_id", ""))
		var spell_data: Dictionary = DataLoader.get_spell(spell_id_val)
		if spell_data.is_empty() or not SharedSpell.uses(spell_data) or str(spell_data.get("casting_time", "action")) == "reaction": return false
		if str(spell_data.get("target", "")) not in ["area", "cone"]: return false
		var known_area_entry := SharedActorAction.spell_entry(monster, spell_id_val)
		if not SharedActorAction.spell_available(monster, known_area_entry, spell_data): return false
		var center_val: Variant = payload.get("target_coord", null)
		if not center_val is Vector2i or area_footprint(spell_data, monster.get("hex_position", Vector2i.ZERO), center_val, grid).is_empty(): return false
	if action_type in ["move", "move_attack"]:
		if FighterRules.monster_speed(monster) <= 0:
			return false
		var move_to_val: Variant = payload.get("move_to", null)
		if not move_to_val is Vector2i:
			return false
		var current: Variant = monster.get("hex_position", Vector2i.ZERO)
		if not current is Vector2i or HexUtils.get_distance(current, move_to_val) != 1:
			return false
		if movement_cost.is_valid():
			if float(movement_cost.call(current, move_to_val)) > float(FighterRules.monster_speed(monster)): return false
		elif not grid.is_hex_passable(move_to_val):
			return false
		if CombatAction.frightened_forbids_movement_closer(monster, current, move_to_val, all_candidates):
			return false
	return true


func target_id() -> String:
	return str(payload.get("target_id", ""))


func attack_idx() -> int:
	return int(payload.get("attack_idx", -1))


func spell_id() -> String:
	return str(payload.get("spell_id", ""))


## Monster area footprint. Sphere: `aim` is the center (in range and sight).
## Cone and self-origin Line: shaped from `origin` toward `aim`. Returns
## {"hexes": Array[Vector2i], "cover_from": Vector2i}, or {} if unsupported.
static func area_footprint(spell_data: Dictionary, origin: Vector2i, aim: Vector2i, grid: HexGrid) -> Dictionary:
	var shape: Dictionary = SpellCastTargeting._area_selection_for_spell(null, spell_data)
	if not shape.get("success", false) or grid == null or not grid.has_tile(aim): return {}
	match str(shape.get("shape", "")):
		"sphere":
			if HexUtils.get_distance(origin, aim) > int(spell_data.get("range", 0)) or not Targeting.has_line_of_sight(origin, aim, grid): return {}
			return {"hexes": Targeting.get_sphere_targets(aim, int(shape.get("radius", 0)), grid), "cover_from": aim}
		"cone":
			if aim == origin: return {}
			var cone := Targeting.get_cone_targets(origin, aim, int(shape.get("size", 0)), grid)
			cone.erase(origin)
			return {"hexes": cone, "cover_from": origin}
		"line":
			if aim == origin or str(shape.get("origin", "")) != "self": return {}
			return {"hexes": Targeting.get_self_line_targets(origin, aim, int(shape.get("size", 0)), grid), "cover_from": origin}
	return {}


func target_coord() -> Vector2i:
	return payload.get("target_coord", Vector2i.ZERO)


func move_to() -> Vector2i:
	return payload.get("move_to", Vector2i.ZERO)


func can_execute_attack(monster: Dictionary, players: Array, grid: HexGrid, attack_origin: Vector2i) -> bool:
	if action_type not in ["attack", "move_attack"] or not bool(monster.get("is_alive", true)) or int(monster.get("current_hp", 1)) <= 0 or CombatAction.is_incapacitated(monster):
		return false
	var target := target_id()
	if target.is_empty() or not _has_living_target(target, players):
		return false
	var target_char := _target_character(target, players)
	var target_pos: Variant = _target_position(target, players)
	if target_char == null or not target_pos is Vector2i or CombatAction.is_charmed_by(monster, target_char):
		return false
	if not CombatAction.can_locate_target(monster, target_char, attack_origin, target_pos, grid):
		return false
	var attacks: Array = monster.get("attacks", [])
	var index := attack_idx()
	return Targeting.has_line_of_effect(attack_origin, target_pos, grid) and Targeting.has_line_of_sight(attack_origin, target_pos, grid) and index >= 0 and index < attacks.size() and SharedActorAction.available(monster.get("_action_actor"), attacks[index]) and HexUtils.get_distance(attack_origin, target_pos) <= CombatAction.weapon_range_hexes(attacks[index])


static func _has_living_target(target_id_value: String, players: Array) -> bool:
	for player in players:
		var character: Character = player.get("character")
		if character != null and character.is_alive and character.current_hp > 0 and character.character_name == target_id_value:
			return true
	return false


static func _target_position(target_id_value: String, players: Array) -> Variant:
	for player in players:
		var character: Character = player.get("character")
		if character != null and character.is_alive and character.current_hp > 0 and character.character_name == target_id_value:
			return player.get("hex_position", Vector2i.ZERO)
	return null


static func _target_character(target_id_value: String, players: Array) -> Character:
	for player in players:
		var character: Character = player.get("character")
		if character != null and character.is_alive and character.current_hp > 0 and character.character_name == target_id_value:
			return character
	return null

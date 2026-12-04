## Touch delivery changes range origin, never the caster or its resources.
class_name FamiliarSpellDelivery
extends RefCounted

static func creature(owner: Character, players: Array[Dictionary], require_reaction: bool = true, grid: HexGrid = null) -> Dictionary:
	if owner == null or not owner.is_alive or CombatAction.is_incapacitated(owner): return {}
	var policy := FamiliarRules.remote_policy()
	if policy.is_empty(): return {}
	var bond := FamiliarRules.state(owner)
	if bond.is_empty() or bool(bond.get("pocket", false)): return {}
	var owner_entity: Dictionary = {}
	var familiar_entity: Dictionary = {}
	for entity in players:
		if entity.get("character") == owner: owner_entity = entity
		if entity.get("is_familiar", false) and entity.get("familiar_owner") == owner:
			var candidate: Character = entity.get("character")
			if candidate != null and candidate.character_id == str(bond.get("creature_id", "")): familiar_entity = entity
	if owner_entity.is_empty() or familiar_entity.is_empty(): return {}
	var familiar: Character = familiar_entity.get("character")
	if not familiar.is_alive or familiar.current_hp <= 0: return {}
	if bool(policy.get("same_plane", false)) and BorrowedSenses.plane(owner, grid) != BorrowedSenses.plane(familiar, grid): return {}
	if bool(policy.get("requires_conscious_sensor", false)) and CombatAction.is_incapacitated(familiar): return {}
	if require_reaction and policy.get("delivery", {}).get("sensor_cost") == "reaction" and not familiar.reaction_available: return {}
	if not BorrowedSenses.within(owner_entity, familiar_entity, int(policy.link_range_feet)): return {}
	return familiar_entity

static func eligible(spell: Dictionary) -> bool:
	var policy := FamiliarRules.remote_policy()
	return not policy.is_empty() and str(spell.get("range_kind", "")) == str(policy.delivery.cast_permission) \
		and not bool(spell.get("_metamagic_distant", false)) and not bool(spell.get("_magic_item_activation", false))

static func origin(owner: Character, players: Array[Dictionary], spell: Dictionary, fallback: Vector2i, grid: HexGrid) -> Vector2i:
	var entity := creature(owner, players, true, grid)
	if entity.is_empty() or CombatAction.actor_id(entity.character) != spell.get("_familiar_sensor"): return fallback
	return entity.hex_position

static func validate(cast: SpellCastContext) -> bool:
	cast.delivery_character = null
	if not bool(cast.spell.get("_familiar_delivery", false)): return true
	if not eligible(cast.spell):
		cast.hud.add_log("Familiar delivery requires a supported Touch spell at its normal range.")
		return false
	var policy := FamiliarRules.remote_policy()
	var entity := creature(cast.caster, cast.players, true, cast.grid)
	if entity.is_empty() or CombatAction.actor_id(entity.character) != cast.spell.get("_familiar_sensor"):
		cast.hud.add_log("Touch delivery needs the selected familiar on your plane within %d feet with its Reaction available." % int(policy.link_range_feet))
		return false
	var origin_hex: Vector2i = entity["hex_position"]
	var targets: Array[Vector2i] = [cast.target_coord]
	targets.append_array(cast.extra_target_coords)
	if cast.additional_target_coord != FamiliarRules.ABSENT:
		targets.append(cast.additional_target_coord)
	for target in targets:
		if not cast.grid.has_tile(target) or HexUtils.get_distance(origin_hex, target) * 5 > int(policy.delivery.reach_feet) or not Targeting.has_line_of_effect(origin_hex, target, cast.grid):
			cast.hud.add_log("The familiar needs a clear path within %d feet of each target." % int(policy.delivery.reach_feet))
			return false
		for entry in cast.players + cast.monsters:
			if entry.get("hex_position") != target: continue
			if BorrowedSenses.plane(entry.get("character", entry), cast.grid) != BorrowedSenses.plane(entity.character, cast.grid) or not BorrowedSenses.within(entity, entry, int(policy.delivery.reach_feet)):
				cast.hud.add_log("That target is out of the familiar's reach.")
				return false
	cast.delivery_character = entity["character"]
	cast.spell_origin = origin_hex
	return true

static func commit(cast: SpellCastContext) -> void:
	if cast.delivery_character == null or FamiliarRules.remote_policy().get("delivery", {}).get("sensor_cost") != "reaction": return
	cast.delivery_character.reaction_available = false
	cast.hud.add_log("%s uses its Reaction to deliver %s." % [cast.delivery_character.character_name, str(cast.spell.get("name", "the Touch spell"))])
	cast.delivery_character = null

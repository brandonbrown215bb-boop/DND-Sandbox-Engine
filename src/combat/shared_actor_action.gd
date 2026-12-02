## Non-spell actor actions use the same ordered step executor as spells.
## Supports single-target and area save, damage, half_on_save, and effect steps.
class_name SharedActorAction
extends RefCounted

const ACTION_FIELDS := ["id", "name", "range_feet", "save_dc", "steps", "resource_pool_id", "target", "shape", "radius", "size", "grip", "binding_item"]
const STEP_FIELDS := ["id", "type", "target", "save", "damage", "damage_type", "half_on_save", "effects", "gate", "gate_step"]
const AREA_SHAPES := ["sphere", "cone", "line", "cube"]

static func action_error(action: Variant) -> String:
	if not action is Dictionary: return "actor action must be an object"
	for key in action:
		if key not in ACTION_FIELDS: return "actor action contains an unsupported field"
	if not action.get("id") is String or str(action.id).is_empty() or not action.get("name") is String or str(action.name).is_empty(): return "actor action requires id and name"
	if not ResourcePoolRules._integer(action.get("range_feet"), 0, 1200) or int(action.range_feet) % 5 != 0: return "actor action range_feet must be a multiple of five"
	if not ResourcePoolRules._integer(action.get("save_dc"), 1, 40): return "actor action requires a fixed save DC"
	if action.has("grip") and (action.get("target", "target") != "target" or not TetherRules.monster_grip_policy_error(action.grip).is_empty()):
		return "actor action has an invalid grip"
	if action.has("binding_item") and (not action.binding_item is String or DataLoader.get_item(str(action.binding_item)).get("binding", {}).get("application") != "created"):
		return "actor action requires a created binding item"
	if action.has("resource_pool_id") and (not action.resource_pool_id is String or str(action.resource_pool_id).is_empty()): return "actor action resource_pool_id must name a pool"
	var action_target := str(action.get("target", "target"))
	if action_target not in ["target", "area"]: return "actor action target must be target or area"
	if action_target == "area":
		var shape := str(action.get("shape", ""))
		if shape not in AREA_SHAPES: return "actor action area requires a supported shape"
		var extent_key := "radius" if shape == "sphere" else "size"
		if not ResourcePoolRules._integer(action.get(extent_key), 5, 120) or int(action.get(extent_key)) % 5 != 0:
			return "actor action area %s must be a positive multiple of five" % extent_key
	elif int(action.get("range_feet", 0)) < 5:
		return "actor action range_feet must be at least 5"
	var error := SharedStepExecutor.validate_steps(action.get("steps"), "spell")
	if not error.is_empty(): return error
	var save_count := 0
	for step in action.steps:
		if step.type not in ["save", "damage", "effect"]: return "actor action supports save, damage, and effect steps only"
		for key in step:
			if key not in STEP_FIELDS: return "actor action step contains an unsupported field"
		var step_target := str(step.get("target", "target"))
		if step_target not in ["target", action_target]: return "actor action step target is unsupported"
		if step.type == "save":
			save_count += 1
			if step.has("damage") or step.has("damage_type") or step.has("half_on_save"): return "actor action save and damage must be separate steps"
		elif step.type == "damage":
			if step.has("half_on_save") and not step.half_on_save is bool: return "actor action half_on_save must be a boolean"
			if not step.get("damage") is String and not step.get("damage") is int and not step.get("damage") is float:
				return "actor action damage requires a fixed dice formula"
		elif step.type == "effect":
			if not step.get("effects") is Array or step.effects.is_empty(): return "actor action effect step requires effects"
	if save_count != 1: return "actor action requires one save step"
	return ""

static func resource_source(actor: Character, action: Dictionary) -> String:
	var pool_id := str(action.get("resource_pool_id", ""))
	if pool_id.is_empty(): return ""
	var sources := ResourcePoolRules.source_instance_ids(actor, pool_id)
	return sources[0] if sources.size() == 1 else ""

static func available(actor: Character, action: Dictionary) -> bool:
	if not action.has("resource_pool_id"): return true
	var source := resource_source(actor, action)
	return not source.is_empty() and bool(ResourcePoolRules.availability(actor, source).get("available", false))

static func spell_entry(monster: Dictionary, spell_id: String) -> Dictionary:
	for known in monster.get("spells", []):
		if known is Dictionary and str(known.get("id", "")) == spell_id:
			return known
	return {}

static func spell_available(monster: Dictionary, known: Dictionary, spell_data: Dictionary) -> bool:
	if known.is_empty() or spell_data.is_empty(): return false
	if known.has("resource_pool_id"): return available(monster.get("_action_actor"), known)
	if bool(known.get("at_will", false)): return true
	var level := int(spell_data.get("level", 0))
	return level <= 0 or int(monster.get("spell_slots", {}).get(str(level), 0)) > 0

static func resource_owner(actor_id: String, definition: Dictionary) -> Character:
	var actor := Character.new()
	actor.character_id = actor_id
	actor.character_name = str(definition.get("name", actor_id))
	actor.ability_scores.from_dict(definition.get("ability_scores", {}))
	actor.proficiency_bonus = int(definition.get("proficiency_bonus", 2))
	actor.features.assign(definition.get("action_resources", []).duplicate(true))
	for feature in actor.features:
		ResourcePoolRules.acquire(actor, feature, "%s:%s" % [actor_id, str(feature.id)])
	return actor

static func resource_snapshot(actor: Character) -> Dictionary:
	var out := {}
	for feature in actor.features:
		var source := "%s:%s" % [actor.character_id, str(feature.id)]
		if actor.numeric_resource_pools.has(source): out[str(feature.id)] = int(actor.numeric_resource_pools[source].current)
	return out

static func resource_snapshot_error(actor: Character, snapshot: Variant) -> String:
	if actor == null or not snapshot is Dictionary or snapshot.size() != actor.features.size(): return "invalid monster action pool snapshot"
	for feature in actor.features:
		var id := str(feature.id)
		var source := "%s:%s" % [actor.character_id, id]
		if not actor.numeric_resource_pools.has(source) or not ResourcePoolRules._integer(snapshot.get(id), 0, int(actor.numeric_resource_pools[source].capacity)): return "invalid monster action pool balance"
	return ""

static func restore_resources(actor: Character, snapshot: Variant) -> bool:
	if not resource_snapshot_error(actor, snapshot).is_empty(): return false
	for feature in actor.features:
		var id := str(feature.id)
		actor.numeric_resource_pools["%s:%s" % [actor.character_id, id]].current = int(snapshot[id])
	return true

static func in_range(action: Dictionary, origin: Vector2i, target_pos: Vector2i) -> bool:
	var dist_feet := HexUtils.get_distance(origin, target_pos) * 5
	if str(action.get("target", "target")) == "area" and str(action.get("shape", "")) in ["cone", "line"]:
		return origin != target_pos and dist_feet <= int(action.get("size", action.get("range_feet", 15)))
	return dist_feet <= int(action.get("range_feet", 5))

static func area_hexes(action: Dictionary, origin: Vector2i, target_pos: Vector2i, hex_grid: HexGrid) -> Array[Vector2i]:
	if str(action.get("target", "target")) != "area": return [target_pos]
	var shape := str(action.get("shape", ""))
	var cells_val := maxi(1, int(floor(float(action.get("radius" if shape == "sphere" else "size", 5)) / 5.0)))
	match shape:
		"sphere": return Targeting.get_sphere_targets(target_pos, cells_val, hex_grid)
		"cone": return Targeting.get_cone_targets(origin, target_pos, cells_val, hex_grid)
		"cube": return Targeting.get_cube_targets(origin, target_pos, cells_val, hex_grid)
		"line": return Targeting.get_self_line_targets(origin, target_pos, cells_val, hex_grid)
	return [target_pos]

static func execute(actor: Character, target, action: Dictionary, decisions: Dictionary = {}) -> Dictionary:
	var error := action_error(action)
	if not error.is_empty(): return {"success": false, "refused": true, "message": error}
	var targets: Array = target if target is Array else [target]
	return SharedStepExecutor.execute_steps(action.steps, Adapter.new(actor, targets, action, decisions))

class Adapter extends RefCounted:
	var actor: Character
	var targets: Array
	var action: Dictionary
	var decisions: Dictionary
	func _init(source: Character, recipients: Array, definition: Dictionary, choices: Dictionary) -> void:
		actor = source
		targets = recipients
		action = definition
		decisions = choices
	func get_context_name() -> String: return "spell"
	func get_step_targets(_step: Dictionary) -> Array: return targets
	func is_target_eligible(_step: Dictionary, recipient) -> bool: return recipient != null
	func is_primary_target(recipient) -> bool: return not targets.is_empty() and is_same(recipient, targets[0])
	func get_target_name(recipient) -> String: return recipient.character_name if recipient is Character else str(recipient.get("name", "Target"))
	func resolve_save_step(step: Dictionary, recipient, _i, _target_idx, _results, _damage, _messages, _hit, _has_attack, _saved, _has_save, _outcomes, _targets, _step_damage) -> Dictionary:
		var ability := str(step.save)
		var dc := int(action.save_dc)
		var total := -1000 if CombatAction.save_auto_fails(recipient, ability) else (int(recipient.saving_throw_test_to_dc(ability, dc, false, false, decisions).get("total", 0)) if recipient is Character else BarbarianRules.roll_monster_save(recipient, ability, actor, false, false, decisions))
		return {"success": true, "saved": total >= dc, "dc": dc, "total": total, "message": "%s saves %d against DC %d." % [get_target_name(recipient), total, dc]}
	func _recipient_saved(recipient, results: Array, gate_ref: Variant = null) -> bool:
		var last := results.size() - 1
		if gate_ref is int: last = mini(last, int(gate_ref))
		elif gate_ref is String:
			for index in results.size():
				if str(results[index].get("step_id", "")) == gate_ref:
					last = index
					break
		for index in range(last, -1, -1):
			var prior: Dictionary = results[index]
			if str(prior.get("type", "")) != "save": continue
			for outcome in prior.get("target_outcomes", []):
				if is_same(outcome.get("target"), recipient) and not bool(outcome.get("skipped", false)):
					return bool(outcome.get("saved", outcome.get("result", {}).get("saved", false)))
		return false
	func resolve_damage_step(step: Dictionary, recipient, _i, _target_idx, results, _damage, _messages, _hit, _has_attack, _saved, _has_save, _outcomes, _targets, _step_damage) -> Dictionary:
		var amount := Dice.parse_dice_string(str(step.damage))
		if bool(step.get("half_on_save", false)) and _recipient_saved(recipient, results, step.get("gate_step", null)):
			amount = floori(amount * 0.5)
		var result := CombatAction.resolve_damage(recipient, amount, str(step.damage_type), decisions, false, false, actor)
		result["success"] = true
		result["message"] = "%s takes %d %s damage." % [get_target_name(recipient), int(result.get("damage", 0)), str(step.damage_type)]
		return result
	func resolve_effect_step(step: Dictionary, recipient, step_results: Array = []) -> Dictionary:
		var effects: Array = step.get("effects", [])
		if effects.is_empty(): return {"success": false}
		var effect_cast := {"source_id": "%s:%s" % [actor.character_id, str(action.id)], "caster_id": actor.character_id, "spell_id": str(action.id), "spell_name": str(action.name), "remaining_seconds": 60}
		var res := {"success": true, "hit": true, "effect_cast": effect_cast}
		if step.has("gate_step"): res["_effect_gate_step"] = step.gate_step
		return SharedSpell.apply_custom_effects(actor, recipient, effects, res, 0, step_results, self)
	func finalize_result(result: Dictionary) -> Dictionary: return result

## Non-spell actor actions use the same ordered step executor as spells.
## Supports attack-roll actions (with on-hit riders/grapple), save/damage/effect
## multi-step special abilities, self-targeted buffs/heals, inline recharge rolls,
## and data-driven multiattack sequences.
class_name SharedActorAction
extends RefCounted

const ACTION_FIELDS := [
	"id", "name", "range_feet", "reach_feet", "save_dc", "to_hit", "attack_type",
	"steps", "resource_pool_id", "recharge_min", "recharge_die",
	"target", "shape", "radius", "size", "grip", "binding_item",
	"on_damage_max_hp_source", "on_slay_delayed_undead"
]
const STEP_FIELDS := [
	"id", "type", "target", "attack_type", "to_hit", "reach_feet", "range_feet",
	"save", "save_dc", "damage", "damage_type", "half_on_save",
	"effects", "gate", "gate_step", "grip"
]
const AREA_SHAPES := ["sphere", "cone", "line", "cube"]
const ATTACK_TYPES := ["melee_weapon", "ranged_weapon", "melee_spell", "ranged_spell", "melee", "ranged"]
const RECHARGE_DICE := [4, 6, 8, 10, 12, 20]

static func action_error(action: Variant) -> String:
	if not action is Dictionary: return "actor action must be an object"
	for key in action:
		if key not in ACTION_FIELDS: return "actor action contains an unsupported field"
	if not action.get("id") is String or str(action.id).is_empty() or not action.get("name") is String or str(action.name).is_empty(): return "actor action requires id and name"
	if action.has("range_feet") and (not ResourcePoolRules._integer(action.get("range_feet"), 0, 1200) or int(action.range_feet) % 5 != 0):
		return "actor action range_feet must be a multiple of five"
	if action.has("reach_feet") and (not ResourcePoolRules._integer(action.get("reach_feet"), 5, 120) or int(action.reach_feet) % 5 != 0):
		return "actor action reach_feet must be a positive multiple of five"
	if action.has("save_dc") and not ResourcePoolRules._integer(action.get("save_dc"), 1, 40):
		return "actor action requires a fixed save DC"
	if action.has("to_hit") and not ResourcePoolRules._integer(action.get("to_hit"), -20, 40):
		return "actor action to_hit must be a bounded integer"
	if action.has("attack_type") and (not action.attack_type is String or str(action.attack_type) not in ATTACK_TYPES):
		return "actor action attack_type is unsupported"
	if action.has("recharge_die"):
		if not action.has("recharge_min"):
			return "actor action recharge_die requires recharge_min"
		if not ResourcePoolRules._integer(action.get("recharge_die"), 4, 20) or int(action.recharge_die) not in RECHARGE_DICE:
			return "actor action recharge_die must be a standard die size"
	if action.has("recharge_min"):
		var die := int(action.get("recharge_die", 6))
		if not ResourcePoolRules._integer(action.get("recharge_min"), 2, die):
			return "actor action recharge_min must be between 2 and recharge_die"
	if action.has("grip") and (action.get("target", "target") != "target" or not TetherRules.monster_grip_policy_error(action.grip).is_empty()):
		return "actor action has an invalid grip"
	if action.has("binding_item") and (not action.binding_item is String or DataLoader.get_item(str(action.binding_item)).get("binding", {}).get("application") != "created"):
		return "actor action requires a created binding item"
	if action.has("resource_pool_id") and (not action.resource_pool_id is String or str(action.resource_pool_id).is_empty()): return "actor action resource_pool_id must name a pool"
	# A save-delivered drain (Wight Life Drain): the damage this action deals
	# lowers the recipient's Hit Point maximum through the shared max-HP source.
	if action.has("on_damage_max_hp_source"):
		var drain_rule: Variant = action.on_damage_max_hp_source
		if not drain_rule is Dictionary or str(drain_rule.get("kind", "")) != "reduction" or str(drain_rule.get("amount", "")) != "damage_dealt":
			return "actor action on_damage_max_hp_source must be a damage_dealt reduction"
		var drain_error := MaxHpSourceRules.validate_rule(drain_rule)
		if not drain_error.is_empty(): return "actor action on_damage_max_hp_source: %s" % drain_error
	if action.has("on_slay_delayed_undead"):
		var undead_error := DelayedUndeadRules.validate_rule(action.on_slay_delayed_undead)
		if not undead_error.is_empty(): return "actor action on_slay_delayed_undead: %s" % undead_error
	var action_target := str(action.get("target", "target"))
	if action_target not in ["target", "area", "self"]: return "actor action target must be target, area, or self"
	if action_target == "area":
		var shape := str(action.get("shape", ""))
		if shape not in AREA_SHAPES: return "actor action area requires a supported shape"
		var extent_key := "radius" if shape == "sphere" else "size"
		if not ResourcePoolRules._integer(action.get(extent_key), 5, 120) or int(action.get(extent_key)) % 5 != 0:
			return "actor action area %s must be a positive multiple of five" % extent_key
	elif action_target == "target":
		var effective_range := int(action.get("range_feet", action.get("reach_feet", 0)))
		if effective_range < 5:
			return "actor action range_feet or reach_feet must be at least 5"
	var error := SharedStepExecutor.validate_steps(action.get("steps"), "actor_action")
	if not error.is_empty(): return error
	for step in action.steps:
		if step.type not in ["attack", "save", "damage", "effect"]: return "actor action supports attack, save, damage, and effect steps only"
		for key in step:
			if key not in STEP_FIELDS: return "actor action step contains an unsupported field"
		var step_target := str(step.get("target", action_target))
		if step_target not in ["target", "self", action_target]: return "actor action step target is unsupported"
		if step.type == "attack":
			var atk_type := str(step.get("attack_type", action.get("attack_type", "melee_weapon")))
			if atk_type not in ATTACK_TYPES:
				return "actor action attack step requires a supported attack_type"
			if step.has("grip") and not TetherRules.monster_grip_policy_error(step.grip).is_empty():
				return "actor action attack step has an invalid grip"
		elif step.type == "save":
			var dc_val: Variant = step.get("save_dc", action.get("save_dc", null))
			if not ResourcePoolRules._integer(dc_val, 1, 40):
				return "actor action save step requires a fixed save DC"
			if step.has("damage") or step.has("damage_type") or step.has("half_on_save"): return "actor action save and damage must be separate steps"
		elif step.type == "damage":
			if step.has("half_on_save") and not step.half_on_save is bool: return "actor action half_on_save must be a boolean"
			if not step.get("damage") is String and not step.get("damage") is int and not step.get("damage") is float:
				return "actor action damage requires a fixed dice formula"
		elif step.type == "effect":
			if not step.get("effects") is Array or step.effects.is_empty(): return "actor action effect step requires effects"
	return ""

static func multiattack_error(multiattack: Variant, actions: Variant) -> String:
	if not actions is Array:
		return "multiattack requires an actions array"
	if multiattack is Dictionary and multiattack.has("members"):
		return CombatAction.attack_sequence_error(multiattack, actions)
	var entries: Variant = null
	if multiattack is Array:
		entries = multiattack
	elif multiattack is Dictionary:
		if multiattack.size() == 1 and multiattack.has("entries"):
			entries = multiattack.entries
		elif multiattack.size() == 1 and multiattack.has("sequence"):
			entries = multiattack.sequence
		else:
			return "multiattack must be an array of {action_id, count} entries or a {members} object"
	else:
		return "multiattack must be an array or object"
	if not entries is Array or entries.is_empty() or entries.size() > 20:
		return "multiattack requires 1 to 20 ordered entries"
	var ids := {}
	for entry in actions:
		if not entry is Dictionary:
			return "multiattack actions must be objects"
		var id := str(entry.get("id", ""))
		if id.is_empty() or ids.has(id):
			return "multiattack actions require unique non-empty IDs"
		ids[id] = true
	var total_count := 0
	for item in entries:
		if not item is Dictionary:
			return "multiattack entry must be an object"
		for key in item:
			if key not in ["action_id", "count"]:
				return "multiattack entry contains an unsupported field"
		var action_id := str(item.get("action_id", ""))
		if not item.get("action_id") is String or action_id.is_empty() or not ids.has(action_id):
			return "multiattack entry action_id must name a declared action"
		if not ResourcePoolRules._integer(item.get("count"), 1, 20):
			return "multiattack entry count must be a positive integer from 1 to 20"
		total_count += int(item.count)
	if total_count < 2 or total_count > 20:
		return "multiattack total action count must be between 2 and 20"
	return ""

## Applies an action's on_damage_max_hp_source to every Character it damaged.
## damaged_by_target maps recipient -> damage actually taken.
static func apply_damage_drain(action: Dictionary, monster: Dictionary, damaged_by_target: Dictionary, skip: Variant = null) -> Array[String]:
	var messages: Array[String] = []
	var has_drain := action.get("on_damage_max_hp_source") is Dictionary
	var has_delayed_undead := action.get("on_slay_delayed_undead") is Dictionary
	if not has_drain and not has_delayed_undead: return messages
	var rule: Dictionary = action.on_damage_max_hp_source if has_drain else {}
	var source_id := "%s:%s" % [str(monster.get("id", monster.get("name", "monster"))), str(rule.get("id", ""))]
	for recipient in damaged_by_target:
		if not recipient is Character or is_same(recipient, skip) or int(damaged_by_target[recipient]) <= 0: continue
		if has_drain:
			var drained := MaxHpSourceRules.apply(recipient, rule, source_id, int(damaged_by_target[recipient]))
			if bool(drained.get("applied", false)):
				messages.append("%s's Hit Point maximum is now %d." % [recipient.character_name, recipient.max_hp])
		if has_delayed_undead and CorpseRules.is_dead(recipient):
			var scheduled := DelayedUndeadRules.schedule(recipient, monster, action.on_slay_delayed_undead)
			if bool(scheduled.get("scheduled", false)):
				messages.append("%s's remains will rise as %s unless restored or destroyed." % [recipient.character_name, str(DataLoader.get_monster(str(action.on_slay_delayed_undead.monster_id)).get("name", action.on_slay_delayed_undead.monster_id))])
	return messages


static func expand_multiattack(multiattack: Variant) -> Array[String]:
	var expanded: Array[String] = []
	if multiattack is Dictionary and multiattack.has("members"):
		for member in multiattack.get("members", []):
			if member is String and not str(member).is_empty():
				expanded.append(str(member))
			elif member is Array and not member.is_empty():
				expanded.append(str(member[0]))
		return expanded
	var entries: Array = []
	if multiattack is Array:
		entries = multiattack
	elif multiattack is Dictionary:
		if multiattack.get("entries") is Array:
			entries = multiattack.entries
		elif multiattack.get("sequence") is Array:
			entries = multiattack.sequence
	for item in entries:
		if not item is Dictionary: continue
		var action_id := str(item.get("action_id", ""))
		var count := int(item.get("count", 0))
		if action_id.is_empty() or count <= 0: continue
		for _i in count:
			expanded.append(action_id)
	return expanded

static func resource_source(actor: Character, action: Dictionary) -> String:
	var pool_id := str(action.get("resource_pool_id", ""))
	if pool_id.is_empty(): return ""
	var sources := ResourcePoolRules.source_instance_ids(actor, pool_id)
	return sources[0] if sources.size() == 1 else ""

static func _recharge_map(actor: Character, monster: Dictionary = {}, create: bool = false) -> Dictionary:
	if not monster.is_empty():
		if not monster.has("_action_recharge") and create:
			monster["_action_recharge"] = {}
		return monster.get("_action_recharge", {})
	if actor != null:
		if not actor.has_meta("_action_recharge") and create:
			actor.set_meta("_action_recharge", {})
		if actor.has_meta("_action_recharge"):
			var meta_val: Variant = actor.get_meta("_action_recharge")
			if meta_val is Dictionary: return meta_val
	return {}

static func is_recharged(actor: Character, action: Dictionary, monster: Dictionary = {}) -> bool:
	if not action.has("recharge_min"):
		return true
	var action_id := str(action.get("id", ""))
	if action_id.is_empty():
		return false
	if not monster.is_empty() and monster.has("_action_recharge"):
		var monster_map: Dictionary = monster["_action_recharge"]
		if monster_map.has(action_id):
			return bool(monster_map[action_id])
	if actor != null and actor.has_meta("_action_recharge"):
		var actor_map: Variant = actor.get_meta("_action_recharge")
		if actor_map is Dictionary and actor_map.has(action_id):
			return bool(actor_map[action_id])
	return true

static func spend_recharge(actor: Character, action: Dictionary, monster: Dictionary = {}) -> void:
	if not action.has("recharge_min"):
		return
	var action_id := str(action.get("id", ""))
	if action_id.is_empty():
		return
	if not monster.is_empty():
		if not monster.has("_action_recharge"):
			monster["_action_recharge"] = {}
		monster["_action_recharge"][action_id] = false
	if actor != null:
		var actor_map: Dictionary = actor.get_meta("_action_recharge", {}) if actor.has_meta("_action_recharge") else {}
		actor_map[action_id] = false
		actor.set_meta("_action_recharge", actor_map)

static func try_recharge(actor: Character, action: Dictionary, monster: Dictionary = {}, test_roll: int = -1) -> Dictionary:
	if not action.has("recharge_min"):
		return {"checked": false, "recharged": true}
	var action_id := str(action.get("id", ""))
	if is_recharged(actor, action, monster):
		return {"checked": false, "action_id": action_id, "recharged": true}
	var die := int(action.get("recharge_die", 6))
	var minimum := int(action.get("recharge_min", 5))
	var roll := test_roll if test_roll >= 1 else Dice.roll(die, actor)
	var recharged := roll >= minimum
	if recharged:
		if not monster.is_empty():
			if not monster.has("_action_recharge"):
				monster["_action_recharge"] = {}
			monster["_action_recharge"][action_id] = true
		if actor != null:
			var actor_map: Dictionary = actor.get_meta("_action_recharge", {}) if actor.has_meta("_action_recharge") else {}
			actor_map[action_id] = true
			actor.set_meta("_action_recharge", actor_map)
	return {"checked": true, "action_id": action_id, "roll": roll, "minimum": minimum, "die": die, "recharged": recharged}

static func recharge_turn_start(monster: Dictionary, test_rolls: Array = []) -> Array[Dictionary]:
	var receipts: Array[Dictionary] = []
	var actor: Character = monster.get("_action_actor")
	var rolls := test_rolls.duplicate()
	for action in monster.get("actions", []):
		if not action is Dictionary or not action.has("recharge_min"): continue
		if is_recharged(actor, action, monster): continue
		var forced := int(rolls.pop_front()) if not rolls.is_empty() else -1
		receipts.append(try_recharge(actor, action, monster, forced))
	return receipts

static func available(actor: Character, action: Dictionary, monster: Dictionary = {}) -> bool:
	if not is_recharged(actor, action, monster):
		return false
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
	if known.has("resource_pool_id"):
		# Per-day spell pools live on the monster's action actor; build it on first use.
		if monster.get("_action_actor") == null and monster.has("action_resources"): CombatState._monster_action_actor(monster)
		return monster.get("_action_actor") != null and available(monster.get("_action_actor"), known, monster)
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

static func effective_range_feet(action: Dictionary) -> int:
	if str(action.get("target", "target")) == "self":
		return 0
	if str(action.get("target", "target")) == "area" and str(action.get("shape", "")) in ["cone", "line"]:
		return int(action.get("size", action.get("range_feet", 15)))
	if action.has("range_feet"):
		return int(action.get("range_feet", 5))
	return int(action.get("reach_feet", 5))

static func in_range(action: Dictionary, origin: Vector2i, target_pos: Vector2i) -> bool:
	if str(action.get("target", "target")) == "self":
		return true
	var dist_feet := HexUtils.get_distance(origin, target_pos) * 5
	if str(action.get("target", "target")) == "area" and str(action.get("shape", "")) in ["cone", "line"]:
		return origin != target_pos and dist_feet <= int(action.get("size", action.get("range_feet", 15)))
	return dist_feet <= effective_range_feet(action)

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

static func execute(actor: Character, target, action: Dictionary, decisions: Dictionary = {}, monster: Dictionary = {}) -> Dictionary:
	var error := action_error(action)
	if not error.is_empty(): return {"success": false, "refused": true, "message": error}
	if not is_recharged(actor, action, monster):
		return {"success": false, "refused": true, "message": "%s is not available." % str(action.get("name", action.get("id", "Action")))}
	var targets: Array = [actor] if str(action.get("target", "target")) == "self" else (target if target is Array else ([target] if target != null else []))
	var result := SharedStepExecutor.execute_steps(action.steps, Adapter.new(actor, targets, action, decisions, monster))
	if result.get("success", false) and action.has("recharge_min"):
		spend_recharge(actor, action, monster)
	return result

static func execute_multiattack(actor: Character, target, multiattack: Variant, actions: Array, decisions: Dictionary = {}, monster: Dictionary = {}) -> Dictionary:
	var error := multiattack_error(multiattack, actions)
	if not error.is_empty():
		return {"success": false, "refused": true, "message": error}
	var by_id := {}
	for action in actions:
		if action is Dictionary and action.has("id"):
			by_id[str(action.id)] = action
	var sequence := expand_multiattack(multiattack)
	var executions: Array[Dictionary] = []
	var messages: Array[String] = []
	var total_damage := 0
	var hits := 0
	for action_id in sequence:
		if actor == null or not actor.is_alive or CombatAction.is_incapacitated(actor):
			break
		var action: Dictionary = by_id.get(action_id, {})
		if action.is_empty():
			continue
		var res := execute(actor, target, action, decisions, monster)
		executions.append({"action_id": action_id, "result": res})
		if res.get("success", false):
			total_damage += int(res.get("damage", 0))
			if bool(res.get("hit", false)):
				hits += 1
		var msg := str(res.get("message", "")).strip_edges()
		if not msg.is_empty():
			messages.append(msg)
	return {
		"success": not executions.is_empty(),
		"attacks_made": executions.size(),
		"hits": hits,
		"damage": total_damage,
		"executions": executions,
		"message": "\n".join(messages)
	}

static func _roll_damage_amount(formula: String, critical: bool) -> int:
	var amount := Dice.parse_dice_string(formula)
	if not critical:
		return amount
	var expr := RegEx.new()
	expr.compile("([1-9][0-9]*)d([0-9]+)")
	var m := expr.search(formula.replace(" ", ""))
	if m != null:
		amount += Dice.parse_dice_string("%sd%s" % [m.get_string(1), m.get_string(2)])
	return amount

class Adapter extends RefCounted:
	var actor: Character
	var targets: Array
	var action: Dictionary
	var decisions: Dictionary
	var monster: Dictionary
	func _init(source: Character, recipients: Array, definition: Dictionary, choices: Dictionary, monster_state: Dictionary = {}) -> void:
		actor = source
		targets = recipients
		action = definition
		decisions = choices
		monster = monster_state
	func get_context_name() -> String: return "actor_action"
	func get_step_targets(step: Dictionary) -> Array:
		if str(step.get("target", action.get("target", "target"))) == "self":
			return [actor]
		return targets
	func is_target_eligible(_step: Dictionary, recipient) -> bool: return recipient != null
	func is_primary_target(recipient) -> bool: return not targets.is_empty() and is_same(recipient, targets[0])
	func get_target_name(recipient) -> String: return recipient.character_name if recipient is Character else str(recipient.get("name", "Target"))
	func _next_attack_roll() -> int:
		if decisions.get("attack_rolls") is Array and not decisions["attack_rolls"].is_empty():
			return int(decisions["attack_rolls"].pop_front())
		if decisions.has("attack_roll_override"):
			return int(decisions["attack_roll_override"])
		return Dice.roll(20, actor)
	func _target_ac(recipient) -> int:
		if recipient is Character:
			return recipient.get_ac()
		return SpellEffects.effective_ac(recipient, int(recipient.get("armor_class", 10))) + HitWardRules.ac_bonus(recipient)
	func resolve_attack_step(step: Dictionary, recipient, _i, _target_idx, results, _damage, _messages, _hit, _has_attack, _saved, _has_save, _outcomes, _targets, _step_damage, _is_first_attack = false) -> Dictionary:
		var to_hit := int(step.get("to_hit", action.get("to_hit", 0)))
		var roll := _next_attack_roll()
		var target_ac := _target_ac(recipient)
		var critical := roll == 20
		var hit := critical or (roll != 1 and (roll + to_hit) >= target_ac)
		var total := roll + to_hit
		var res := {
			"success": true,
			"hit": hit,
			"critical": critical,
			"attack_roll": roll,
			"to_hit": to_hit,
			"total": total,
			"target_ac": target_ac,
			"damage": 0,
			"resolved": 0
		}
		var parts: Array[String] = []
		if hit:
			parts.append("%s hits %s (%d vs AC %d%s)." % [actor.character_name, get_target_name(recipient), total, target_ac, ", CRITICAL" if critical else ""])
			if step.has("damage"):
				var dmg_amount := SharedActorAction._roll_damage_amount(str(step.damage), critical)
				var dmg_res := CombatAction.resolve_damage(recipient, dmg_amount, str(step.damage_type), decisions, critical, false, actor)
				res.merge(dmg_res, true)
				res["success"] = true
				res["hit"] = true
				res["critical"] = critical
				parts.append("%s takes %d %s damage." % [get_target_name(recipient), int(dmg_res.get("damage", 0)), str(step.damage_type)])
			var grip: Variant = step.get("grip", action.get("grip", null))
			if grip is Dictionary:
				var max_rank := int(PhysicalFactsRules.SIZE_RANKS.get(grip.get("maximum_size", "medium"), 3))
				var recipient_rank := TetherRules.grip_size(recipient) if recipient is Character else int(PhysicalFactsRules.SIZE_RANKS.get(str(recipient.get("size", "medium")).to_lower(), 3))
				if recipient_rank <= max_rank:
					if recipient is Character:
						recipient.add_condition("grappled", 10)
						if bool(grip.get("restrained", false)):
							recipient.add_condition("restrained", 10)
					else:
						var conds: Dictionary = recipient.get("conditions", {})
						conds["grappled"] = 10
						if bool(grip.get("restrained", false)):
							conds["restrained"] = 10
						recipient["conditions"] = conds
					res["grappled"] = true
					parts.append("%s is Grappled%s." % [get_target_name(recipient), " and Restrained" if bool(grip.get("restrained", false)) else ""])
			if step.has("effects") and step.effects is Array and not step.effects.is_empty():
				res["effect_cast"] = {"source_id": "%s:%s" % [actor.character_id, str(action.id)], "caster_id": actor.character_id, "spell_id": str(action.id), "spell_name": str(action.name), "remaining_seconds": 60}
				res = SharedSpell.apply_custom_effects(actor, recipient, step.effects, res, 0, results, self)
		else:
			parts.append("%s misses %s (%d vs AC %d)." % [actor.character_name, get_target_name(recipient), total, target_ac])
		res["message"] = " ".join(parts)
		return res
	func resolve_save_step(step: Dictionary, recipient, _i, _target_idx, _results, _damage, _messages, _hit, _has_attack, _saved, _has_save, _outcomes, _targets, _step_damage) -> Dictionary:
		var ability := str(step.save)
		var dc := int(step.get("save_dc", action.get("save_dc", 10)))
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
	func _recipient_attack_critical(recipient, results: Array, gate_ref: Variant = null) -> bool:
		var last := results.size() - 1
		if gate_ref is int: last = mini(last, int(gate_ref))
		elif gate_ref is String:
			for index in results.size():
				if str(results[index].get("step_id", "")) == gate_ref:
					last = index
					break
		for index in range(last, -1, -1):
			var prior: Dictionary = results[index]
			if str(prior.get("type", "")) != "attack": continue
			for outcome in prior.get("target_outcomes", []):
				if is_same(outcome.get("target"), recipient) and not bool(outcome.get("skipped", false)):
					return bool(outcome.get("critical", outcome.get("result", {}).get("critical", false)))
		return false
	func resolve_damage_step(step: Dictionary, recipient, _i, _target_idx, results, _damage, _messages, _hit, _has_attack, _saved, _has_save, _outcomes, _targets, _step_damage) -> Dictionary:
		var critical := str(step.get("gate", "always")) == "hit" and _recipient_attack_critical(recipient, results, step.get("gate_step", null))
		var amount := SharedActorAction._roll_damage_amount(str(step.damage), critical)
		if bool(step.get("half_on_save", false)) and _recipient_saved(recipient, results, step.get("gate_step", null)):
			amount = floori(amount * 0.5)
		var result := CombatAction.resolve_damage(recipient, amount, str(step.damage_type), decisions, critical, false, actor)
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

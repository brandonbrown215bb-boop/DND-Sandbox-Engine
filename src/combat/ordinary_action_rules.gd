## Ordinary combat actions. Costs belong to CombatState, never HUD payloads.
class_name OrdinaryActionRules
extends RefCounted

const ACTIONS := ["help_check", "ready", "dash", "disengage", "dodge", "hide", "help_attack", "stabilize", "search", "utilize", "study", "influence"]
const LABELS := {"help_check":"Help a skill/tool check", "ready":"Ready", "dash":"Dash", "disengage":"Disengage", "dodge":"Dodge", "hide":"Hide", "help_attack":"Help an attack", "stabilize":"Help: stabilize", "search":"Search", "utilize":"Utilize a room object", "study":"Study a room source", "influence":"Influence a creature"}
const HIDE_SOURCE := "ordinary_action:hide"
## Actions an `action_cost_substitution` may name. `magic_item` is activating a
## held magic item that normally takes the Magic action. `help` covers every Help
## form (check, attack, stabilize).
const SUBSTITUTABLE_ACTIONS := ["dash", "disengage", "dodge", "hide", "utilize", "study", "influence", "magic_item", "search", "help", "ready"]
const HELP_FORMS := ["help_check", "help_attack", "stabilize"]
const SUBSTITUTE_COSTS := ["bonus_action"]
const COST_LABELS := {"action":"Action", "bonus_action":"Bonus Action", "magic_action":"Magic Action", "hasted_action":"Haste action"}


## Generic `action_cost_substitution`: owned effects that let named actions be
## taken at another cost.
static func substitute_costs(actor, action: String) -> Array[String]:
	var costs: Array[String] = []
	if not actor is Character: return costs
	var key := "help" if action in HELP_FORMS else action
	for effect in actor.get_feature_effects("action_cost_substitution"):
		if key in effect.get("actions", []) and str(effect.get("cost", "")) not in costs:
			costs.append(str(effect.get("cost", "")))
	# A live spell source the actor holds can grant the same substitution (Expeditious Retreat).
	for record in SpellEffects.records(actor).values():
		var granted: Variant = record.get("action_cost_substitution") if record is Dictionary else null
		if granted is Dictionary and key in granted.get("actions", []) and str(granted.get("cost", "")) not in costs and record.get("conditions", []).any(func(c): return CombatAction.has_condition(actor, str(c))):
			costs.append(str(granted.get("cost", "")))
	return costs


static func cost_allowed(actor, action: String, cost: String, default_cost: String = "action") -> bool:
	return cost == default_cost or cost in substitute_costs(actor, action)


## Utilize operations allowed at this substituted cost; empty means all of them.
static func substitute_utilize_operations(actor, cost: String) -> Array:
	var operations: Array = []
	if not actor is Character: return operations
	for effect in actor.get_feature_effects("action_cost_substitution"):
		if "utilize" not in effect.get("actions", []) or str(effect.get("cost", "")) != cost: continue
		var listed: Array = effect.get("utilize_operations", [])
		if listed.is_empty(): return []
		for operation in listed:
			if operation not in operations: operations.append(operation)
	return operations


static func substitution_error(effect: Dictionary) -> String:
	for field in effect:
		if field not in ["type", "cost", "actions", "utilize_operations"]: return "action_cost_substitution contains an unsupported field"
	if str(effect.get("cost", "")) not in SUBSTITUTE_COSTS: return "action_cost_substitution cost must be bonus_action"
	var actions: Variant = effect.get("actions", [])
	if not actions is Array or actions.is_empty(): return "action_cost_substitution needs actions"
	var seen: Array = []
	for action in actions:
		if not action is String or action not in SUBSTITUTABLE_ACTIONS or action in seen: return "action_cost_substitution actions must be distinct supported actions"
		seen.append(action)
	var operations: Variant = effect.get("utilize_operations", [])
	if not operations is Array: return "action_cost_substitution utilize_operations must be a list"
	for operation in operations:
		if not operation is String or operation not in CombatUtilizeRules.ACTIONS: return "action_cost_substitution utilize_operations must name Utilize operations"
	if not operations.is_empty() and "utilize" not in actions: return "action_cost_substitution utilize_operations requires utilize"
	return ""


static func remove_hidden(actor) -> void:
	if actor is Character:
		actor.remove_condition("hidden")
		actor.combat_hide_dc = 0
	elif actor is Dictionary:
		actor.get("conditions", {}).erase("hidden")
		actor.get("condition_sources", {}).erase("hidden")
		actor.erase("combat_hide_dc")


static func hide_error(actor, origin: Vector2i, enemies: Array, grid: HexGrid) -> String:
	if grid == null or not grid.has_tile(origin): return "There is no represented hiding place here."
	var obscured := CombatAction.has_condition(actor, "fog_cloud_obscured") or CombatAction.has_condition(actor, "darkness_obscured") or CombatPerception.illumination_level_at(grid, origin) == "dark"
	for area in grid.obscurement_sources.values():
		if origin in area.get("coords", []): obscured = true
	# Only actual intervening Three-Quarters/Total Cover supplies this location gate.
	var behind_cover := false
	for enemy in enemies:
		var subject = enemy.get("character", enemy)
		if not _alive(subject): continue
		var position: Vector2i = enemy.get("hex_position", Vector2i.ZERO)
		if CoverRules.degree(position, origin, grid) >= 2: behind_cover = true
		if CombatPerception.can_see_before_hide(subject, actor, position, origin, grid):
			return "You must be out of every enemy's sight to Hide."
	if not obscured and not behind_cover: return "Hide requires heavy obscurement or Three-Quarters/Total Cover."
	return ""


static func hide(actor, context: Dictionary) -> Dictionary:
	var check: Dictionary
	if actor is Character:
		check = EventResolver.resolve_skill_check(actor, {"ability":"DEX", "skill":"Stealth", "dc":15}, {}, context)
	else:
		check = EventResolver.resolve_monster_ability_check(actor, "DEX", "Stealth", 15, 0, {}, context)
	if bool(check.get("success", false)):
		CombatAction.apply_condition(actor, "hidden", -1, HIDE_SOURCE)
		if actor is Character: actor.combat_hide_dc = int(check.total)
		else: actor["combat_hide_dc"] = int(check.total)
	return check


static func search(actor: Character, origin: Vector2i, enemies: Array, grid: HexGrid, context: Dictionary) -> Dictionary:
	# One actual Perception check; no list of undiscovered targets is exposed.
	var check := EventResolver.resolve_skill_check(actor, {"ability":"WIS", "skill":"Perception", "sense":"hearing", "dc":0}, {}, context)
	var found := 0
	for enemy in enemies:
		var target = enemy.get("character", enemy)
		var dc: int = target.combat_hide_dc if target is Character else int(target.get("combat_hide_dc", 0))
		var position: Vector2i = enemy.get("hex_position", Vector2i.ZERO)
		# Reuse the represented 60-foot hearing boundary; no sound propagation
		# around corners or through walls is inferred. Deafened auto-fails.
		if dc <= 0 or not _alive(target) or not CombatAction.has_condition(target, "hidden") or not CombatNoiseRules.can_hear(actor, origin, position, grid, CombatNoiseRules.VERBAL_SOUND, target, LocalRoomCombat.room()): continue
		var total := int(check.get("total", -99))
		# A mark like Hunter's Mark gives its caster Advantage to find that creature:
		# roll the second d20 for this creature only and keep the higher total.
		if not bool(check.get("auto_failed", false)) and total < dc and CombatAction.has_find_advantage(actor, target, "Perception"):
			var second := EventResolver.resolve_skill_check(actor, {"ability":"WIS", "skill":"Perception", "sense":"hearing", "dc":0}, {}, context)
			total = maxi(total, int(second.get("total", -99)))
		if not bool(check.get("auto_failed", false)) and total >= dc:
			remove_hidden(target)
			CombatPerception.reveal_location(actor, target, position, grid)
			found += 1
	return {"check":check, "found":found}


static func start_turn(actor, enemies: Array) -> void:
	if actor is Character:
		actor.remove_condition("dodging")
	else:
		actor.get("conditions", {}).erase("dodging")
		actor.get("condition_sources", {}).erase("dodging")
	var id := CombatAction.actor_id(actor)
	for enemy in enemies:
		if str(enemy.get("familiar_helped_by", "")) == id: enemy.erase("familiar_helped_by")


static func _alive(actor) -> bool:
	return actor.is_alive if actor is Character else bool(actor.get("is_alive", false))

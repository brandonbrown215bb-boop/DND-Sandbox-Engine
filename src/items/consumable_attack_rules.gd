## CXM-33: Data-driven thrown consumable attacks, Net bindings, Healer's Kit
## stabilization, and Healing Potion drink/administer rules.
## Zero item-ID branches: every rule reads item JSON properties directly.
class_name ConsumableAttackRules
extends RefCounted


static func spec(item: Dictionary) -> Dictionary:
	var raw: Variant = item.get("consumable_attack", {})
	return raw if raw is Dictionary else {}


static func kind(item: Dictionary) -> String:
	return str(spec(item).get("kind", ""))


static func substitution_units(item: Dictionary) -> int:
	return CombatChildActions.units(item)


static func is_healing_potion(item: Dictionary) -> bool:
	return kind(item) == "healing_potion"


static func is_stabilize_kit(item: Dictionary) -> bool:
	return kind(item) == "stabilize_kit"


static func save_dc(actor: Character, item: Dictionary) -> int:
	if actor == null:
		return 10
	var dc_ability := str(spec(item).get("dc_ability", "DEX")).to_upper()
	if dc_ability not in AbilityScores.ABILITIES:
		dc_ability = "DEX"
	return 8 + actor.proficiency_bonus + actor.ability_scores.get_ability_modifier(dc_ability)


static func is_size_eligible(target: Variant, item: Dictionary) -> bool:
	var max_size := str(spec(item).get("max_target_size", "")).to_lower()
	if max_size.is_empty():
		return true
	var max_rank := int(PhysicalFactsRules.SIZE_RANKS.get(max_size, 4))
	var target_rank := int(PhysicalFactsRules.SIZE_RANKS.get(PhysicalFactsRules.get_size(target), 3))
	return target_rank <= max_rank


## Create an Attack-action unit session (e.g., 2 units for Extra Attack).
static func create_attack_session(actor: Character, total_units: int, turn_serial: int = -1) -> Dictionary:
	var units := maxi(1, total_units)
	return {
		"actor_id": actor.character_id if actor != null else "",
		"total_units": units,
		"remaining_units": units,
		"turn_serial": turn_serial,
		"spent_substitutions": [],
	}


## Preflight a consumable Attack-unit substitution without spending copy or unit.
static func begin_substitution(actor: Character, session: Dictionary, instance_id: String) -> Dictionary:
	if actor == null or actor.is_dead() or CombatAction.is_incapacitated(actor):
		return {"ok": false, "reason": "actor_unable", "message": "Actor cannot take actions."}
	if session.is_empty() or str(session.get("actor_id", "")) != actor.character_id:
		return {"ok": false, "reason": "invalid_session", "message": "Attack session does not belong to this actor."}
	var record := _owned_copy(actor, instance_id)
	if record.is_empty():
		return {"ok": false, "reason": "missing_copy", "message": "Exact item copy is not in inventory."}
	var item := DataLoader.get_item(str(record.get("definition_id", "")))
	var units := substitution_units(item)
	if units <= 0:
		return {"ok": false, "reason": "not_substitutable", "message": "That item cannot replace an Attack unit."}
	if int(session.get("remaining_units", 0)) < units:
		return {"ok": false, "reason": "insufficient_units", "message": "Not enough remaining Attack units."}
	return {
		"ok": true,
		"pending": {
			"actor_id": actor.character_id,
			"instance_id": instance_id,
			"definition_id": str(record.get("definition_id", "")),
			"units": units,
			"turn_serial": int(session.get("turn_serial", -1)),
			"active": true,
			"cancelled": false,
		},
	}


## Cancel a pending substitution: spends zero item copies and zero Attack units.
static func cancel_substitution(pending: Dictionary) -> Dictionary:
	if not pending.is_empty():
		pending["active"] = false
		pending["cancelled"] = true
	return {"cancelled": true, "units_spent": 0, "copy_consumed": false}


static func _owned_copy(actor: Character, instance_id: String) -> Dictionary:
	if actor == null or instance_id.is_empty():
		return {}
	actor.inventory.copies.sync(actor.inventory)
	var record: Variant = actor.inventory.copies.records.get(instance_id, {})
	return record if record is Dictionary else {}


static func _validate_pending(actor: Character, session: Dictionary, pending: Dictionary, instance_id: String, required_units: int) -> String:
	if not pending.is_empty():
		if bool(pending.get("cancelled", false)) or not bool(pending.get("active", false)):
			return "cancelled_or_stale"
		if str(pending.get("actor_id", "")) != actor.character_id or str(pending.get("instance_id", "")) != instance_id:
			return "stale_pending"
		if not session.is_empty() and int(pending.get("turn_serial", -1)) != int(session.get("turn_serial", -1)):
			return "stale_turn"
	if not session.is_empty():
		if str(session.get("actor_id", "")) != actor.character_id:
			return "invalid_session"
		if int(session.get("remaining_units", 0)) < required_units:
			return "insufficient_units"
	return ""


static func _target_alive(target: Variant) -> bool:
	if target is Character:
		return not target.is_dead()
	if target is Dictionary:
		return bool(target.get("is_alive", true)) and int(target.get("current_hp", target.get("hp", 1))) > 0
	return false


static func _creature_type(target: Variant) -> String:
	if target is Character:
		return target.get_creature_type().to_lower()
	if target is Dictionary:
		return str(target.get("creature_type", target.get("type", ""))).to_lower()
	return ""


static func _resolve_save(target: Variant, ability: String, dc: int, options: Dictionary) -> Dictionary:
	var total := 0
	if options.has("forced_save_roll"):
		total = int(options["forced_save_roll"])
	elif target is Character:
		var res: Dictionary = target.make_saving_throw(ability)
		total = int(res.get("total", 0))
	elif target is Dictionary:
		var scores: Dictionary = target.get("ability_scores", {})
		var mod := AbilityScores.get_modifier(int(scores.get(ability, 10)))
		total = Dice.roll(20) + mod
	return {"total": total, "dc": dc, "saved": total >= dc}


## Resolve a thrown consumable that substitutes 1 Attack unit and forces a save
## (Acid, Holy Water, Alchemist's Fire, Oil, or any renamed item with the same spec).
static func resolve_thrown_item(actor: Character, target: Variant, instance_id: String, session: Dictionary = {}, pending: Dictionary = {}, options: Dictionary = {}) -> Dictionary:
	if actor == null or actor.is_dead() or CombatAction.is_incapacitated(actor):
		return {"success": false, "reason": "actor_unable", "message": "Actor cannot throw an item."}
	if target == null or not _target_alive(target):
		return {"success": false, "reason": "invalid_target", "message": "Target must be a living creature."}
	var record := _owned_copy(actor, instance_id)
	if record.is_empty():
		return {"success": false, "reason": "missing_copy", "message": "Exact item copy is not in inventory."}
	var item := DataLoader.get_item(str(record.get("definition_id", "")))
	var item_spec := spec(item)
	if str(item_spec.get("kind", "")) != "thrown_save":
		return {"success": false, "reason": "unsupported_item", "message": "That item is not a thrown save consumable."}
	var units := substitution_units(item)
	var pending_err := _validate_pending(actor, session, pending, instance_id, units)
	if not pending_err.is_empty():
		return {"success": false, "reason": pending_err, "message": "Attack substitution is cancelled, stale, or lacks units."}
	var max_range := int(item_spec.get("range_hexes", 4))
	if options.has("distance_hexes") and int(options["distance_hexes"]) > max_range:
		return {"success": false, "reason": "out_of_range", "message": "Target is out of thrown range."}

	# Atomic commit: spend Attack unit (if substituting) and consume exact copy.
	var units_spent := 0
	if not session.is_empty() and units > 0:
		session["remaining_units"] = int(session.get("remaining_units", 0)) - units
		units_spent = units
		var spent: Array = session.get("spent_substitutions", [])
		spent.append(instance_id)
		session["spent_substitutions"] = spent
	if not pending.is_empty():
		pending["active"] = false
	var consumed := false
	if bool(item_spec.get("consume", true)):
		var removed := actor.inventory.remove_exact(instance_id, "destruction")
		consumed = not removed.is_empty()

	var dc := save_dc(actor, item)
	var save_ability := str(item_spec.get("save_ability", "DEX")).to_upper()
	var allowed_types: Array = item_spec.get("target_creature_types", [])
	if not allowed_types.is_empty():
		var target_type := _creature_type(target)
		var matched := false
		for allowed in allowed_types:
			if str(allowed).to_lower() == target_type:
				matched = true
				break
		if not matched:
			return {
				"success": true,
				"consumed": consumed,
				"consumed_instance_id": instance_id,
				"units_spent": units_spent,
				"remaining_units": int(session.get("remaining_units", 0)) if not session.is_empty() else 0,
				"save_dc": dc,
				"save_ability": save_ability,
				"saved": true,
				"unaffected": true,
				"damage": 0,
				"damage_type": str(item_spec.get("damage_type", "")),
				"condition_applied": "",
			}

	var save := _resolve_save(target, save_ability, dc, options)
	var dealt := 0
	var damage_type := str(item_spec.get("damage_type", ""))
	var applied_condition := ""
	if not bool(save.saved):
		var formula := str(item_spec.get("damage", ""))
		if not formula.is_empty():
			var rolled: int = int(options["forced_damage"]) if options.has("forced_damage") else Dice.parse_dice_string(formula, {}, actor)
			var settlement := CombatAction.resolve_damage(target, maxi(0, rolled), damage_type)
			dealt = int(settlement.get("damage", 0))
		var cond := str(item_spec.get("apply_condition", ""))
		if not cond.is_empty():
			CombatAction.apply_condition(target, cond, int(item_spec.get("condition_duration", 10)), "item:" + instance_id)
			applied_condition = cond

	return {
		"success": true,
		"consumed": consumed,
		"consumed_instance_id": instance_id,
		"units_spent": units_spent,
		"remaining_units": int(session.get("remaining_units", 0)) if not session.is_empty() else 0,
		"save_dc": dc,
		"save_ability": save_ability,
		"save_total": int(save.total),
		"saved": bool(save.saved),
		"unaffected": false,
		"damage": dealt,
		"damage_type": damage_type,
		"condition_applied": applied_condition,
		"fire_coating_damage": int(item_spec.get("fire_coating_damage", 0)) if not bool(save.saved) else 0,
		"fire_coating_seconds": int(item_spec.get("fire_coating_seconds", 0)) if not bool(save.saved) else 0,
	}


## Resolve a thrown Net (or any binding item with kind == "thrown_net"):
## substitutes 1 Attack unit, checks size eligibility, forces DEX save, binds exact copy
## as Restrained tether source, and deals 0 ordinary weapon damage.
static func resolve_net_throw(actor: Character, target: Variant, instance_id: String, session: Dictionary = {}, pending: Dictionary = {}, options: Dictionary = {}) -> Dictionary:
	if actor == null or actor.is_dead() or CombatAction.is_incapacitated(actor):
		return {"success": false, "reason": "actor_unable", "message": "Actor cannot throw a binding item."}
	if target == null or not _target_alive(target):
		return {"success": false, "reason": "invalid_target", "message": "Target must be a living creature."}
	var record := _owned_copy(actor, instance_id)
	if record.is_empty():
		return {"success": false, "reason": "missing_copy", "message": "Exact binding copy is not in inventory."}
	var item := DataLoader.get_item(str(record.get("definition_id", "")))
	var item_spec := spec(item)
	var binding_policy: Dictionary = item.get("binding", {})
	if str(item_spec.get("kind", "")) != "thrown_net" or binding_policy.is_empty():
		return {"success": false, "reason": "unsupported_item", "message": "That item is not a thrown binding."}
	var units := substitution_units(item)
	var pending_err := _validate_pending(actor, session, pending, instance_id, units)
	if not pending_err.is_empty():
		return {"success": false, "reason": pending_err, "message": "Attack substitution is cancelled, stale, or lacks units."}
	var max_range := int(binding_policy.get("range", item_spec.get("range_hexes", 3)))
	if options.has("distance_hexes") and int(options["distance_hexes"]) > max_range:
		return {"success": false, "reason": "out_of_range", "message": "Target is out of binding range."}
	if not is_size_eligible(target, item):
		return {"success": false, "reason": "target_too_large", "message": "Target is too large to be restrained by this binding."}

	# Atomic commit: spend 1 Attack unit and release exact copy from inventory.
	var units_spent := 0
	if not session.is_empty() and units > 0:
		session["remaining_units"] = int(session.get("remaining_units", 0)) - units
		units_spent = units
		var spent: Array = session.get("spent_substitutions", [])
		spent.append(instance_id)
		session["spent_substitutions"] = spent
	if not pending.is_empty():
		pending["active"] = false
	var thrown_copy := actor.inventory.take_instance(instance_id, "drop")
	if thrown_copy.is_empty():
		return {"success": false, "reason": "missing_copy", "message": "Could not take exact binding copy."}

	var dc := save_dc(actor, item)
	var save_ability := str(item_spec.get("save_ability", "DEX")).to_upper()
	var save := _resolve_save(target, save_ability, dc, options)
	var bound := false
	var source_id := "binding:" + instance_id
	if not bool(save.saved):
		bound = TetherRules.bind_equipment(target, thrown_copy, binding_policy)
	return {
		"success": true,
		"restrained": bound,
		"source_id": source_id,
		"copy": thrown_copy,
		"damage": 0,
		"save_dc": dc,
		"save_ability": save_ability,
		"save_total": int(save.total),
		"saved": bool(save.saved),
		"units_spent": units_spent,
		"remaining_units": int(session.get("remaining_units", 0)) if not session.is_empty() else 0,
	}


static func rescue_net(actor: Variant, victim: Variant, source_id: String, ability: String = "STR", context: Dictionary = {}) -> Dictionary:
	if (actor is Character) == (victim is Character):
		return TetherRules.resolve_equipment_check(actor, victim, source_id, ability, context)
	var record: Dictionary = TetherRules.live_equipment_bindings(victim).get(source_id, {})
	if record.is_empty() or CombatAction.is_incapacitated(actor):
		return {"success": false, "message": "That binding is unavailable."}
	var policy: Dictionary = DataLoader.get_item(str(record.copy.definition_id)).get("binding", {})
	if not policy.get("escape", {}).has(ability) or not bool(policy.get("rescue", false)):
		return {"success": false, "message": "That check cannot free this binding."}
	var dc := int(policy.escape[ability])
	var skill: String = TetherRules.ESCAPES.get(ability, "Athletics")
	var check: Dictionary = EventResolver.resolve_skill_check(actor, {"ability": ability, "skill": skill, "dc": dc}, {}, context) if actor is Character else EventResolver.resolve_monster_ability_check(actor, ability, skill, dc, 0, {}, context)
	var total := int(check.get("total", 0))
	var success := total >= dc
	var destroyed: bool = ability in policy.get("break_on", [])
	var copy := TetherRules.remove_equipment(victim, source_id, destroyed) if success else {}
	return {
		"success": success,
		"copy": copy,
		"total": total,
		"dc": dc,
		"message": "%s the binding (%d vs DC %d)." % ["Frees" if success else "Fails to free", total, dc],
	}


static func cut_net(actor: Character, victim: Variant, source_id: String) -> Dictionary:
	return TetherRules.cut_equipment(actor, victim, source_id)


## Healer's Kit (or any item declaring kind == "stabilize_kit"):
## spends 1 of 10 charges ONLY on a living Unconscious 0-HP creature to stabilize it.
static func use_stabilize_kit(actor: Character, target: Variant, instance_id: String, options: Dictionary = {}) -> Dictionary:
	if actor == null or actor.is_dead() or CombatAction.is_incapacitated(actor):
		return {"success": false, "reason": "actor_unable", "message": "Actor cannot use a healer's kit."}
	var record := _owned_copy(actor, instance_id)
	if record.is_empty():
		return {"success": false, "reason": "missing_copy", "message": "Exact kit copy is not in inventory."}
	var item := DataLoader.get_item(str(record.get("definition_id", "")))
	var item_spec := spec(item)
	if str(item_spec.get("kind", "")) != "stabilize_kit":
		return {"success": false, "reason": "unsupported_item", "message": "That item is not a stabilization kit."}
	var max_range := int(item_spec.get("range_hexes", 1))
	if options.has("distance_hexes") and int(options["distance_hexes"]) > max_range:
		return {"success": false, "reason": "out_of_range", "message": "Target must be within 5 feet."}
	if not (target is Character):
		return {"success": false, "reason": "invalid_target", "message": "Target must be a creature."}
	if target.is_dead():
		return {"success": false, "reason": "target_dead", "message": "A Healer's Kit cannot stabilize a dead creature."}
	if target.current_hp > 0 or not target.is_downed():
		return {"success": false, "reason": "target_conscious", "message": "Target is not Unconscious at 0 HP."}
	if target.is_stable:
		return {"success": false, "reason": "already_stable", "message": "Target is already stable."}
	var charge_cost := maxi(1, int(item_spec.get("charge_cost", 1)))
	var current_charges := int(record.get("state", {}).get("charges", 0))
	if current_charges < charge_cost:
		return {"success": false, "reason": "no_charges", "message": "The Healer's Kit has no uses remaining."}
	if not actor.inventory.spend_instance_charges(instance_id, charge_cost):
		return {"success": false, "reason": "charge_spend_failed", "message": "Could not spend a Healer's Kit use."}
	var stabilized: bool = target.stabilize()
	var updated := _owned_copy(actor, instance_id)
	return {
		"success": stabilized,
		"stabilized": stabilized,
		"instance_id": instance_id,
		"charges_spent": charge_cost,
		"charges_remaining": int(updated.get("state", {}).get("charges", 0)),
	}


## Healing Potions (all 4 grades, or any item declaring kind == "healing_potion"):
## Bonus Action to drink (self) or administer to an adjacent (5 ft / 1 hex) living target.
## Consumes exact copy and applies healing once. Keeps Antidote distinct (refused here).
static func use_healing_potion(actor: Character, target: Variant, instance_id: String, budget: CombatTurnBudget = null, options: Dictionary = {}) -> Dictionary:
	if actor == null or actor.is_dead() or CombatAction.is_incapacitated(actor):
		return {"success": false, "reason": "actor_unable", "message": "Actor cannot use a potion."}
	var record := _owned_copy(actor, instance_id)
	if record.is_empty():
		return {"success": false, "reason": "missing_copy", "message": "Exact potion copy is not in inventory."}
	var item := DataLoader.get_item(str(record.get("definition_id", "")))
	var item_spec := spec(item)
	if str(item_spec.get("kind", "")) != "healing_potion":
		return {"success": false, "reason": "not_healing_potion", "message": "That item is not a Healing Potion."}
	var cost := CombatTurnBudget.budget_kind(str(item.get("action_cost", item_spec.get("action_cost", "bonus_action"))))
	if budget != null and not budget.can_spend(cost):
		return {"success": false, "reason": "no_bonus_action", "message": "Requires an available Bonus Action."}
	if not (target is Character):
		return {"success": false, "reason": "invalid_target", "message": "Target must be a character."}
	if target.is_dead():
		return {"success": false, "reason": "target_dead", "message": "Cannot administer a potion to a dead creature."}
	var is_self: bool = (target == actor)
	if is_self and not bool(item_spec.get("allow_self", true)):
		return {"success": false, "reason": "self_disallowed", "message": "Cannot drink this item yourself."}
	if not is_self:
		if not bool(item_spec.get("allow_other", true)):
			return {"success": false, "reason": "other_disallowed", "message": "Cannot administer this item to another creature."}
		var max_range := int(item_spec.get("range_hexes", 1))
		if int(options.get("distance_hexes", 1)) > max_range:
			return {"success": false, "reason": "out_of_range", "message": "Target must be within 5 feet to administer a potion."}
	var heal_formula := ""
	for eff in item.get("effects", []):
		if eff is Dictionary and str(eff.get("type", "")) == "heal":
			heal_formula = str(eff.get("value", ""))
			break
	if heal_formula.is_empty():
		return {"success": false, "reason": "no_heal_effect", "message": "Potion has no heal effect."}

	# Atomic commit: spend Bonus Action, consume exact copy, heal once.
	if budget != null:
		budget.spend(cost)
	var removed := actor.inventory.remove_exact(instance_id, "destruction")
	if removed.is_empty():
		return {"success": false, "reason": "missing_copy", "message": "Exact potion copy could not be consumed."}
	var rolled: int = int(options["forced_heal"]) if options.has("forced_heal") else Dice.parse_dice_string(heal_formula, {}, actor)
	var healed: int = target.heal(maxi(1, rolled))
	return {
		"success": true,
		"action_cost": cost,
		"mode": "drink" if is_self else "administer",
		"consumed_instance_id": instance_id,
		"heal_formula": heal_formula,
		"rolled": rolled,
		"healed": healed,
		"target_hp": target.current_hp,
	}

## Single spell attacks, attack reactions and settled damage.
class_name SpellAttackResolver
extends RefCounted

static func _attack_distance_hexes(cast: SpellResolutionContext) -> int:
	var spell_attack_distance := maxi(0, cast.distance_feet)
	return maxi(1, int(ceil(float(spell_attack_distance) / 5.0))) if cast.distance_feet >= 0 else int(cast.spell.get("range", 1))


static func resolve(cast: SpellResolutionContext) -> Dictionary:
	# Standard spell attack roll
	var tracks_resolution_windows := SharedSpell.uses(cast.spell)
	if tracks_resolution_windows:
		SpellDamageRolls.begin_resolution_occurrence(cast, "spell_attack")
		SpellDamageRolls.record_resolution_window(cast, "before_roll")
	var spell_stat := SpellPermissionRules.selected_ability(cast.spell, cast.caster.get_spellcasting_ability())
	var spell_attack_distance := maxi(0, cast.distance_feet)
	var spell_attack_hexes := _attack_distance_hexes(cast)
	var perception := CombatPerception.attack_visibility(cast.caster, cast.target, spell_attack_distance, cast.decisions)
	cast.decisions["perception_handles_blindness"] = true
	var spell_attack_advantage := TetherRules.grip_advantage(cast.caster, cast.target) or FighterRules.attack_advantage(cast.caster, cast.target) or CombatAction.attack_target_grants_advantage(cast.target, spell_attack_hexes, true) or CombatAction.is_outlined_for(cast.target, cast.caster) or cast.caster.has_condition("innate_sorcery") or bool(perception.advantage)
	spell_attack_advantage = spell_attack_advantage or CombatAction.has_condition(cast.target, "reckless_attack")
	var spell_attack_disadvantage := bool(perception.disadvantage) or CombatAction.is_blurred_against(cast.target, cast.caster, spell_attack_distance) or CombatAction.attack_target_imposes_disadvantage(cast.target, spell_attack_hexes, bool(perception.target_sees_attacker)) or CombatAction.attacker_has_condition_disadvantage(cast.caster, spell_stat, cast.decisions) or CombatAction.attack_disadvantage_against(cast.caster, cast.target)
	if cast.caster.get_creature_type() in CombatAction.protected_creature_types_for_target(cast.target):
		spell_attack_disadvantage = true
	if CombatAction.consume_attack_against_markers(cast.target):
		spell_attack_advantage = true
	var helped_attack := CombatAction.consume_attack_help(cast.target, cast.caster)
	spell_attack_advantage = spell_attack_advantage or helped_attack
	if cast.target is Character and cast.target.has_feature("rogue_elusive") and not CombatAction.is_incapacitated(cast.target):
		spell_attack_advantage = false
	var attack_decisions := cast.decisions.duplicate()
	if cast.spell.has("_spell_attack_bonus_override"): attack_decisions["_attack_bonus_override"] = int(cast.spell._spell_attack_bonus_override)
	var attack_result := cast.caster.make_attack_roll(spell_stat, spell_attack_advantage, spell_attack_disadvantage, {}, attack_decisions)
	CombatAction.reveal_hidden_attacker(cast.caster)
	
	var target_ac := 10
	if cast.target is Character:
		target_ac = cast.target.get_ac()
	elif cast.target is Dictionary:
		target_ac = SpellEffects.effective_ac(cast.target, int(cast.target.get("armor_class", 10)) + (2 if CombatAction.has_condition(cast.target, "shield_of_faith") else 0))
	target_ac += CoverRules.bonus(cast.decisions, cast.spell)
	CombatAction.apply_blade_ward_attack_penalty(cast.target, cast.caster, attack_result)

	var is_crit := bool(attack_result["is_crit"])
	var is_hit: bool = is_crit or (not attack_result["is_miss"] and attack_result["total"] >= target_ac)
	var reaction_msg := ""
	var seeking_spell_used := false
	if not is_hit and bool(cast.decisions.get("metamagic:seeking", false)) and cast.caster.get_class_level("sorcerer") > 0 and "seeking_spell" in cast.caster.sorcerer_metamagic_choices:
		var seeking_cost_decisions := {"metamagic:arcane_apotheosis": bool(cast.decisions.get("metamagic:arcane_apotheosis", false))}
		if SorcererRules.spend_metamagic_cost(cast.caster, 1, seeking_cost_decisions):
			seeking_spell_used = true
			attack_result = cast.caster.make_attack_roll(spell_stat, spell_attack_advantage, spell_attack_disadvantage, {}, attack_decisions)
			CombatAction.apply_blade_ward_attack_penalty(cast.target, cast.caster, attack_result)
			is_crit = bool(attack_result["is_crit"])
			is_hit = is_crit or (not attack_result["is_miss"] and attack_result["total"] >= target_ac)
			reaction_msg += "[color=magenta]Seeking Spell rerolls the missed spell attack; the new roll stands.[/color]\n"
	var stroke_of_luck_used := false
	if not is_hit and bool(cast.decisions.get("stroke_of_luck", false)) and cast.caster.has_feature("rogue_stroke_of_luck"):
		var stroke_result := RogueRules.apply_stroke_of_luck_to_attack(cast.caster, attack_result, true)
		if bool(stroke_result.get("used", false)):
			stroke_of_luck_used = true
			attack_result = stroke_result.get("result", attack_result)
			is_crit = bool(attack_result.get("is_crit", false))
			is_hit = is_crit or (not bool(attack_result.get("is_miss", false)) and int(attack_result.get("total", 0)) >= target_ac)
			reaction_msg += "[color=gold]Stroke of Luck turns the failed spell attack into a 20.[/color]\n"
	var attack_inspiration := BardicInspirationRules.apply_to_attack_result(cast.caster, attack_result, target_ac, bool(cast.decisions.get("bardic_inspiration_attack", cast.decisions.get("bardic_inspiration", false))))
	if attack_inspiration.get("used", false):
		is_hit = bool(attack_inspiration["success"])
		reaction_msg += str(attack_inspiration.get("message", "")) + "\n"
	if is_hit and (CombatAction.is_unconscious(cast.target) or CombatAction.is_paralyzed(cast.target)) and spell_attack_hexes <= 1:
		is_crit = true
		attack_result["is_crit"] = true
	if tracks_resolution_windows:
		SpellDamageRolls.record_resolution_window(cast, "after_natural", {
			"roll_natural": int(attack_result.get("natural", 0)),
			"roll_modifier": int(attack_result.get("modifier", 0)),
			"roll_total": int(attack_result.get("total", 0)),
		})
		SpellDamageRolls.record_resolution_window(cast, "provisional_outcome", {
			"roll_natural": int(attack_result.get("natural", 0)),
			"roll_modifier": int(attack_result.get("modifier", 0)),
			"roll_total": int(attack_result.get("total", 0)),
			"target_ac": target_ac,
			"provisional_hit": is_hit,
			"provisional_critical": is_crit,
		})

	# Shared attacks may wait here for the owner's exact source choice. Native
	# rerolls and bonuses above are already settled and are captured once.
	if SharedSpell.uses(cast.spell) and SpellDamageRolls.has_attack_bonus_choice_host(cast.decisions):
		var allow_numeric_bonus := not is_hit and not bool(attack_result.get("is_miss", false)) and not is_crit and int(attack_result.get("natural", 0)) != 1
		var allow_hit_adjustments := is_hit and not is_crit and not bool(attack_result.get("is_miss", false))
		var bonus_options := SpellDamageRolls.attack_choice_options(cast.caster, "shared_spell_attack", is_hit, allow_numeric_bonus, allow_hit_adjustments, attack_result, spell_stat, target_ac, str(cast.spell.get("id", "")))
		if not bonus_options.is_empty():
			var captured := {
				"attack_result": attack_result.duplicate(true), "original_target_ac": target_ac,
				"original_attack_result": attack_result.duplicate(true),
				"provisional_hit": is_hit,
				"spell_attack_advantage": spell_attack_advantage,
				"spell_attack_disadvantage": spell_attack_disadvantage,
				"reaction_msg": reaction_msg, "seeking_spell_used": seeking_spell_used,
				"stroke_of_luck_used": stroke_of_luck_used, "spell_cast": cast,
			}
			var pending_choice := SpellDamageRolls.create_weapon_attack_bonus_request(cast.caster, cast.target, captured, bonus_options, cast.decisions, "shared_spell_attack")
			SpellDamageRolls.publish_resolution_windows(cast, pending_choice)
			return pending_choice
	return _finish_attack(cast, attack_result, target_ac, spell_attack_advantage, spell_attack_disadvantage, reaction_msg, seeking_spell_used, stroke_of_luck_used, {})


static func resume_numeric_bonus(record: Dictionary, selected: Dictionary) -> Dictionary:
	var captured: Dictionary = record.get("context", {})
	var cast: SpellResolutionContext = captured.get("spell_cast")
	if cast == null:
		return {"success": false, "refused": true, "message": "The captured spell attack is no longer available."}
	var attack_result: Dictionary = captured.get("attack_result", {}).duplicate(true)
	if not selected.is_empty() and str(selected.get("resolution", "")) not in ["outcome_override", "attack_total_adjustment", "defending_ac_adjustment", "test_reroll"]:
		var bonus := int(selected.get("bonus_amount", selected.get("amount", 0)))
		attack_result["total"] = int(attack_result.get("total", 0)) + bonus
		attack_result["post_roll_bonus"] = bonus
		attack_result["post_roll_bonus_source"] = str(selected.get("source_instance_id", ""))
		if str(selected.get("bonus_kind", "numeric")) == "die":
			var bonus_roll: Dictionary = selected.get("bonus_roll", {})
			var bonus_terms: Array = attack_result.get("bonus_dice_terms", [])
			bonus_terms.append({
				"count": 1, "sides": int(selected.get("die_size", 0)),
				"results": bonus_roll.get("rolls", []).duplicate(true),
				"kept": bonus_roll.get("kept", []).duplicate(true),
				"label": str(selected.get("label", "Spell Attack Bonus")), "subtotal": bonus,
			})
			attack_result["bonus_dice_terms"] = bonus_terms
			attack_result["post_roll_bonus_die"] = bonus_roll.duplicate(true)
	return _finish_attack(cast, attack_result, int(captured.get("original_target_ac", 10)), bool(captured.get("spell_attack_advantage", false)), bool(captured.get("spell_attack_disadvantage", false)), str(captured.get("reaction_msg", "")), bool(captured.get("seeking_spell_used", false)), bool(captured.get("stroke_of_luck_used", false)), selected)


static func _finish_attack(cast: SpellResolutionContext, attack_result: Dictionary, original_target_ac: int, spell_attack_advantage: bool, spell_attack_disadvantage: bool, reaction_msg: String, seeking_spell_used: bool, stroke_of_luck_used: bool, selected_bonus: Dictionary) -> Dictionary:
	var tracks_resolution_windows := SharedSpell.uses(cast.spell)
	var spell_attack_hexes := _attack_distance_hexes(cast)
	cast.decisions["_shared_component_id"] = str(cast.spell.get("component_id", "%s:1" % str(cast.spell.get("damage_type", "fire"))))
	var original_attack_result: Dictionary = attack_result.duplicate(true)
	var target_ac := original_target_ac
	if str(selected_bonus.get("resolution", "")) == "outcome_override":
		attack_result["outcome_override"] = str(selected_bonus.get("outcome", ""))
		attack_result["outcome_override_source"] = str(selected_bonus.get("source_instance_id", ""))
		attack_result["outcome_override_domain"] = str(selected_bonus.get("domain", "shared_spell_attack"))
		attack_result["outcome_override_stage"] = str(selected_bonus.get("stage", "provisional_outcome"))
	var is_crit := bool(attack_result.get("is_crit", false))
	var override_outcome := str(attack_result.get("outcome_override", ""))
	# Settle native reactions from the numeric roll before applying the explicit
	# outcome. In particular, a forced miss must not consume Peerless Aim.
	var is_hit: bool = is_crit or (not bool(attack_result.get("is_miss", false)) and int(attack_result.get("total", 0)) >= target_ac)
	if is_hit and (CombatAction.is_unconscious(cast.target) or CombatAction.is_paralyzed(cast.target)) and spell_attack_hexes <= 1:
		is_crit = true
		attack_result["is_crit"] = true
	# Shield can be cast even when the triggering attack is a critical hit;
	# the Reaction still raises AC against any later attacks this turn.
	if is_hit and cast.target is Character:
		var shield_payment := SpellPermissionRules.spend_reaction(cast.target, "shield", cast.decisions) if cast.target.reaction_available and CombatAction._reaction_accepted("shield", cast.decisions) else {}
		if not shield_payment.is_empty():
			cast.target.add_condition("shield", 1)
			var ward_events: Array = shield_payment.get("ward_events", [])
			target_ac = cast.target.get_ac() + CoverRules.bonus(cast.decisions, cast.spell)
			is_hit = is_crit or attack_result["total"] >= target_ac
			reaction_msg = "[color=cyan]%s casts Shield as a reaction! AC increases to %d.[/color]\n" % [cast.target.character_name, target_ac]
			for ward_ev in ward_events:
				if not str(ward_ev.get("message", "")).is_empty():
					reaction_msg += "[color=cyan]%s[/color]\n" % str(ward_ev["message"])

	is_hit = FighterRules.peerless_aim(cast.caster, is_hit)
	if override_outcome in ["hit", "miss"]:
		is_hit = override_outcome == "hit"
		if not is_hit:
			is_crit = false
			attack_result["is_crit"] = false
		elif (CombatAction.is_unconscious(cast.target) or CombatAction.is_paralyzed(cast.target)) and spell_attack_hexes <= 1:
			is_crit = true
			attack_result["is_crit"] = true
	var adjustment_operation := str(selected_bonus.get("resolution", ""))
	if adjustment_operation in ["attack_total_adjustment", "defending_ac_adjustment"]:
		var adjusted := SpellDamageRolls.apply_attack_result_adjustment(attack_result, target_ac, selected_bonus)
		attack_result = adjusted.get("attack_result", attack_result)
		target_ac = int(adjusted.get("target_ac", target_ac))
		is_hit = is_crit or (not bool(attack_result.get("is_miss", false)) and int(attack_result.get("total", 0)) >= target_ac)
	var adjustment_cost_paid := false
	var selected_payment_receipt: Dictionary = {}
	if not selected_bonus.is_empty() and str(selected_bonus.get("resolution", "")) != "test_reroll":
		var payment_policy := "pay_on_choice" if str(selected_bonus.get("resolution", "")) == "outcome_override" else str(selected_bonus.get("payment_policy", "pay_on_choice"))
		if payment_policy not in SpellDamageRolls.FAILED_SAVE_BONUS_PAYMENT_POLICIES:
			return {"success": false, "refused": true, "message": "The selected attack bonus policy is unsupported."}
		var payment_selection := selected_bonus.duplicate(true)
		payment_selection["payment_policy"] = payment_policy
		var payment_reservation := SpellDamageRolls.begin_selected_payment(cast.caster, payment_selection)
		if not bool(payment_reservation.get("success", false)):
			return {"success": false, "refused": true, "message": str(payment_reservation.get("message", "The selected attack source cannot reserve its payment."))}
		var payment := SpellDamageRolls.finish_selected_payment(cast.caster, payment_selection, is_hit, str(payment_reservation.get("reservation_id", "")))
		if not bool(payment.get("success", false)):
			return {"success": false, "refused": true, "message": str(payment.get("message", "The selected attack source cannot pay."))}
		selected_payment_receipt = payment
		adjustment_cost_paid = str(payment.get("state", "")) == "committed"
	if cast.spatial_host != null and cast.spatial_host.action_history != null:
		cast.spatial_host.action_history.record_attack(cast.caster, cast.target)
	var adjustment_receipt := SpellDamageRolls.attack_adjustment_receipt(selected_bonus, original_attack_result, original_target_ac, attack_result, target_ac, is_hit, is_crit, adjustment_cost_paid, {"domain": "shared_spell_attack", "ability": SpellPermissionRules.selected_ability(cast.spell, cast.caster.get_spellcasting_ability()), "spell_id": str(cast.spell.get("id", "")), "advantage": spell_attack_advantage, "disadvantage": spell_attack_disadvantage})
	var token_replaced := bool(attack_result.get("roll_token_replaced", false))
	var token_id := str(attack_result.get("roll_token_id", ""))
	var token_value := int(attack_result.get("roll_token_value", 0))
	var numeric_margin_fields := {}
	if attack_result.has("natural") and attack_result.has("total"):
		# S-092 outcome overrides and S-095 numeric adjustments change final hit
		# independently. Keep the adjusted numeric margin beside the final outcome.
		numeric_margin_fields = {
			"numeric_margin": int(attack_result["total"]) - target_ac,
			"attack_target_ac": target_ac,
		}
	if attack_result.get("post_roll_reroll", {}) is Dictionary and not attack_result.get("post_roll_reroll", {}).is_empty():
		numeric_margin_fields["post_roll_reroll"] = attack_result["post_roll_reroll"].duplicate(true)
	if not is_hit:
		FighterRules.record_miss(cast.caster, cast.target)
		var avoided_damage := SpellDamageRolls.avoided_spell_damage(cast, "miss")
		if (avoided_damage or cast.spell.has("miss_damage_scale") or cast.spell.has("damage_scale_by_outcome")) and (cast.spell.has("damage") or not cast.spell.get("damage_components", []).is_empty()):
			if tracks_resolution_windows:
				var miss_window_fields := {
					"roll_natural": int(attack_result.get("natural", 0)),
					"roll_modifier": int(attack_result.get("modifier", 0)),
					"roll_total": int(attack_result.get("total", 0)),
					"target_ac": target_ac,
					"final_hit": false,
					"critical": false,
				}
				if not adjustment_receipt.is_empty(): miss_window_fields["attack_adjustment"] = adjustment_receipt.duplicate(true)
				var miss_override_receipt := _outcome_override_receipt(selected_bonus, override_outcome)
				if not miss_override_receipt.is_empty(): miss_window_fields["roll_outcome_override"] = miss_override_receipt
				SpellDamageRolls.record_resolution_window(cast, "pre_damage", miss_window_fields)
			var components: Array = cast.spell.get("damage_components", [])
			var primary: Dictionary = components[0] if not components.is_empty() else {}
			var primary_spell := cast.spell if primary.is_empty() else {"damage": primary.get("damage", "0"), "level": cast.spell.get("level", 0), "upcast": primary.get("upcast", cast.spell.get("upcast", {}))}
			var miss_damage_str := SpellDamageRolls.spell_damage_formula(cast.caster, primary_spell, cast.slot_level)
			var miss_damage_details := SpellDamageRolls._roll_spell_damage(cast.caster, miss_damage_str, 1, cast.decisions, cast.spell.get("damage_dice_policy", {}))
			var remaining_policy: Dictionary = cast.spell.get("damage_dice_policy", {}).duplicate()
			SpellSaveResolver._consume_dice_policy(remaining_policy, miss_damage_details)
			var extra_packets: Array[Dictionary] = []
			for component in components.slice(1):
				var component_spell := {"damage": component.get("damage", "0"), "level": cast.spell.get("level", 0), "upcast": component.get("upcast", cast.spell.get("upcast", {}))}
				var formula := SpellDamageRolls.spell_damage_formula(cast.caster, component_spell, cast.slot_level)
				var component_decisions := cast.decisions.duplicate()
				component_decisions.erase("spell_damage_context")
				var component_details := SpellDamageRolls._roll_spell_damage(cast.caster, formula, 1, component_decisions, remaining_policy)
				SpellSaveResolver._consume_dice_policy(remaining_policy, component_details)
				extra_packets.append({"component_id": str(component.get("id", component.get("damage_type", "untyped"))), "details": component_details, "type": str(component.get("damage_type", "untyped")), "label": str(component.get("label", "Damage")), "formula": formula})
			var miss_base := {
				"success": true, "hit": false, "slot_level": cast.slot_level,
				"target_ac": target_ac, "attack_roll": int(attack_result.get("total", 0)),
				"attack_advantage": spell_attack_advantage,
				"attack_disadvantage": spell_attack_disadvantage,
				"metamagic_used": seeking_spell_used, "stroke_of_luck_used": stroke_of_luck_used,
				"roll_token_replaced": token_replaced,
				"message": reaction_msg + "Spell misses for half damage: {damage} %s damage." % cast.spell.get("damage_type", "fire")
			}
			for field in numeric_margin_fields: miss_base[field] = numeric_margin_fields[field]
			if not selected_bonus.is_empty():
				miss_base["selected_payment"] = selected_payment_receipt.duplicate(true)
				if not adjustment_receipt.is_empty():
					miss_base["attack_adjustment_receipt"] = adjustment_receipt.duplicate(true)
					miss_base["original_attack_result"] = original_attack_result.duplicate(true)
					miss_base["original_target_ac"] = original_target_ac
				elif override_outcome in ["hit", "miss"]:
					_apply_outcome_override_metadata(miss_base, selected_bonus)
				else:
					_apply_post_roll_bonus_metadata(miss_base, selected_bonus)
					miss_base["post_roll_bonus_paid"] = adjustment_cost_paid
			if token_replaced:
				miss_base["roll_token_id"] = token_id
				miss_base["roll_token_value"] = token_value
			if tracks_resolution_windows:
				miss_base["_resolution_context"] = cast
			var miss_scale := 0.5 if avoided_damage else SharedSpell.authored_damage_scale(cast.spell, "miss", float(cast.spell.get("miss_damage_scale", 0.0)))
			if avoided_damage: miss_base["suppress_avoided_spell_effects"] = true
			SharedSpell.record_damage_scale(miss_base, cast.spell, "miss", miss_scale)
			if avoided_damage: miss_base["damage_scale_decision"] = {"outcome": "miss", "scale": 0.5, "source": "avoided_spell_damage", "rounding": "floor_after_bonus_before_typed_settlement"}
			return SpellDamageRolls._finish_spell_damage(cast.caster, cast.target, miss_damage_details, CombatAction.spell_damage_bonus(cast.caster, cast.spell), miss_scale, str(primary.get("damage_type", cast.spell.get("damage_type", "fire"))), cast.decisions, miss_base, 1, extra_packets, cast.spell.get("damage_reductions", []), cast.spell.get("damage_bypasses", []))
		var miss_out := {"success": true, "hit": false, "slot_level": cast.slot_level, "target_ac": target_ac, "attack_roll": attack_result["total"], "attack_advantage": spell_attack_advantage, "attack_disadvantage": spell_attack_disadvantage, "metamagic_used": seeking_spell_used, "stroke_of_luck_used": stroke_of_luck_used, "roll_token_replaced": token_replaced, "message": reaction_msg + "Spell missed! Ranged spell attack %d vs AC %d" % [attack_result["total"], target_ac]}
		if avoided_damage: miss_out["suppress_avoided_spell_effects"] = true
		for field in numeric_margin_fields: miss_out[field] = numeric_margin_fields[field]
		if not selected_bonus.is_empty():
			miss_out["selected_payment"] = selected_payment_receipt.duplicate(true)
			if not adjustment_receipt.is_empty():
				miss_out["attack_adjustment_receipt"] = adjustment_receipt.duplicate(true)
				miss_out["original_attack_result"] = original_attack_result.duplicate(true)
				miss_out["original_target_ac"] = original_target_ac
			elif override_outcome in ["hit", "miss"]:
				_apply_outcome_override_metadata(miss_out, selected_bonus)
			else:
				_apply_post_roll_bonus_metadata(miss_out, selected_bonus)
				miss_out["post_roll_bonus_paid"] = adjustment_cost_paid
		if tracks_resolution_windows and not adjustment_receipt.is_empty():
			# This branch has no damage roll, so it never reaches _finish_spell_damage,
			# which normally publishes the settled pre-damage receipt. Keep the
			# selected adjustment inspectable in the same ordered result windows.
			SpellDamageRolls.record_resolution_window(cast, "pre_damage", {
				"roll_natural": int(attack_result.get("natural", 0)),
				"roll_modifier": int(attack_result.get("modifier", 0)),
				"roll_total": int(attack_result.get("total", 0)),
				"target_ac": target_ac,
				"final_hit": false,
				"critical": false,
				"attack_adjustment": adjustment_receipt.duplicate(true),
			})
		if token_replaced:
			miss_out["roll_token_id"] = token_id
			miss_out["roll_token_value"] = token_value
		SpellDamageRolls.publish_resolution_windows(cast, miss_out)
		return miss_out

	if tracks_resolution_windows:
		var hit_window_fields := {
			"roll_natural": int(attack_result.get("natural", 0)),
			"roll_modifier": int(attack_result.get("modifier", 0)),
			"roll_total": int(attack_result.get("total", 0)),
			"target_ac": target_ac,
			"final_hit": true,
			"critical": bool(attack_result.get("is_crit", false)),
		}
		if not adjustment_receipt.is_empty(): hit_window_fields["attack_adjustment"] = adjustment_receipt.duplicate(true)
		var hit_override_receipt := _outcome_override_receipt(selected_bonus, override_outcome)
		if not hit_override_receipt.is_empty(): hit_window_fields["roll_outcome_override"] = hit_override_receipt
		SpellDamageRolls.record_resolution_window(cast, "pre_damage", hit_window_fields)
	var damage_str := SpellDamageRolls.spell_damage_formula(cast.caster, cast.spell, cast.slot_level)
	var damage_type: String = cast.spell.get("damage_type", "fire")
	var exploding := SpellDamageRolls.exploding_policy(cast.caster, cast.spell)
	var rolled_damage_formula := "%s + %s" % [damage_str, damage_str] if bool(attack_result["is_crit"]) else damage_str
	var damage_details := SpellDamageRolls._roll_exploding_damage(cast.caster, rolled_damage_formula, exploding) if not exploding.is_empty() else SpellDamageRolls._roll_spell_damage(cast.caster, damage_str, 2 if attack_result["is_crit"] else 1, cast.decisions, cast.spell.get("damage_dice_policy", {}))
	var authored_scale := SharedSpell.authored_damage_scale(cast.spell, "hit", 1.0)
	var damage_scale := authored_scale

	# Uncanny Dodge halves the settled roll, including any selected rerolls.
	if cast.target is Character and cast.target.reaction_available and not CombatAction.is_incapacitated(cast.target) and (cast.target.has_feature("uncanny_dodge") or cast.target.has_feature("rogue_uncanny_dodge")) and CombatAction._reaction_accepted("uncanny_dodge", cast.decisions):
		cast.target.reaction_available = false
		damage_scale *= 0.5
		reaction_msg += "[color=cyan]%s uses Uncanny Dodge as a reaction to halve incoming damage![/color]\n" % cast.target.character_name
	var attack_critical := bool(attack_result["is_crit"]) or ((CombatAction.is_unconscious(cast.target) or CombatAction.is_paralyzed(cast.target)) and spell_attack_hexes <= 1)
	cast.decisions["damage_result_multiplier"] = cast.spell.get("damage_result_multiplier", {})
	var attack_damage_packets := CombatAction._roll_attack_damage_packets(cast.caster, cast.spell.get("_conjure_minor_elementals_bonus_packets", []), [attack_critical])
	cast.decisions["damage_is_critical"] = attack_critical
	cast.decisions["critical"] = attack_critical
	var hit_base := {
		"success": true, "hit": true, "slot_level": cast.slot_level, "target_ac": target_ac, "attack_roll": attack_result["total"], "attack_advantage": spell_attack_advantage, "attack_disadvantage": spell_attack_disadvantage, "metamagic_used": seeking_spell_used,
		"crit": attack_critical,
		"critical": attack_critical,
		"stroke_of_luck_used": stroke_of_luck_used,
		"roll_token_replaced": token_replaced,
		"effect_cast": cast.effect_cast,
		"message": reaction_msg + "Spell Hit! Dealing {damage} %s damage." % damage_type
	}
	SharedSpell.record_damage_scale(hit_base, cast.spell, "hit", authored_scale)
	for field in numeric_margin_fields: hit_base[field] = numeric_margin_fields[field]
	if tracks_resolution_windows:
		hit_base["_resolution_context"] = cast
	if not selected_bonus.is_empty():
		hit_base["selected_payment"] = selected_payment_receipt.duplicate(true)
		if not adjustment_receipt.is_empty():
			hit_base["attack_adjustment_receipt"] = adjustment_receipt.duplicate(true)
			hit_base["original_attack_result"] = original_attack_result.duplicate(true)
			hit_base["original_target_ac"] = original_target_ac
		elif override_outcome in ["hit", "miss"]:
			_apply_outcome_override_metadata(hit_base, selected_bonus)
		else:
			_apply_post_roll_bonus_metadata(hit_base, selected_bonus)
			hit_base["post_roll_bonus_paid"] = adjustment_cost_paid
	if token_replaced:
		hit_base["roll_token_id"] = token_id
		hit_base["roll_token_value"] = token_value
	var res := SpellDamageRolls._finish_spell_damage(cast.caster, cast.target, damage_details, CombatAction.spell_damage_bonus(cast.caster, cast.spell), damage_scale, damage_type, cast.decisions, hit_base, 1, attack_damage_packets, cast.spell.get("damage_reductions", []), cast.spell.get("damage_bypasses", []))
	cast.decisions.erase("damage_is_critical")
	cast.decisions.erase("critical")
	return res


static func _apply_post_roll_bonus_metadata(result: Dictionary, selected_bonus: Dictionary) -> void:
	result["post_roll_bonus"] = int(selected_bonus.get("bonus_amount", selected_bonus.get("amount", 0)))
	result["post_roll_bonus_source"] = str(selected_bonus.get("source_instance_id", ""))
	if selected_bonus.get("bonus_roll", {}) is Dictionary and not selected_bonus.get("bonus_roll", {}).is_empty():
		result["post_roll_bonus_die"] = selected_bonus["bonus_roll"].duplicate(true)
		result["formula_source_die"] = {"source_instance_id":str(selected_bonus.get("source_instance_id", "")), "owner_id":str(selected_bonus.get("source_owner_id", "")), "pool_definition_id":str(selected_bonus.get("pool_definition_id", "")), "sides":int(selected_bonus.bonus_roll.get("sides", 0)), "face":int(selected_bonus.bonus_roll.get("total", 0))}


static func _apply_outcome_override_metadata(result: Dictionary, selected: Dictionary) -> void:
	result["attack_outcome_override"] = str(selected.get("outcome", ""))
	result["attack_outcome_override_source"] = str(selected.get("source_instance_id", ""))
	result["attack_outcome_override_feature_id"] = str(selected.get("feature_id", ""))
	result["attack_outcome_override_pool_definition_id"] = str(selected.get("pool_definition_id", ""))
	result["attack_outcome_override_owner_id"] = str(selected.get("source_owner_id", ""))
	result["attack_outcome_override_domain"] = str(selected.get("domain", "shared_spell_attack"))
	result["attack_outcome_override_stage"] = str(selected.get("stage", "provisional_outcome"))
	result["attack_outcome_override_cost_paid"] = true


static func _outcome_override_receipt(selected: Dictionary, outcome: String) -> Dictionary:
	if str(selected.get("resolution", "")) != "outcome_override" or outcome not in ["hit", "miss"]:
		return {}
	return {
		"outcome": outcome,
		"source_instance_id": str(selected.get("source_instance_id", "")),
		"feature_id": str(selected.get("feature_id", "")),
		"pool_definition_id": str(selected.get("pool_definition_id", "")),
		"owner_id": str(selected.get("source_owner_id", "")),
		"domain": str(selected.get("domain", "shared_spell_attack")),
		"stage": str(selected.get("stage", "provisional_outcome")),
		"cost_paid": true,
	}



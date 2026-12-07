## Metamagic and spell resources, spent at their existing cast boundaries.
class_name SpellCastResources
extends RefCounted

static func revalidate_selection(cast: SpellCastContext) -> bool:
	# Recheck after asynchronous choices, before any resource or held Reaction.
	if cast.ready_release_token.is_empty() and cast.caster.untrained_worn_armor():
		cast.hud.add_log("You cannot cast spells while wearing armor you lack training in.")
		cast.clear_pending(SpellCastContext.CLEAR_ACTION | SpellCastContext.CLEAR_SPELL)
		return false
	if not SharedSpell.weapon_attack_effect(cast.spell).is_empty():
		var weapon := DataLoader.get_item(str(cast.spell.get("_true_strike_weapon_id", ""))).duplicate(true)
		weapon["_ammunition_weapon_copy"] = str(cast.spell.get("_ammunition_weapon_copy", ""))
		var ammo_error := AmmunitionRules.attack_error(cast.caster, weapon)
		if not ammo_error.is_empty():
			cast.hud.add_log(ammo_error)
			return false
	var noise_error := CombatNoiseRules.spell_host_error(cast.spell, cast)
	if not noise_error.is_empty():
		cast.hud.add_log(noise_error)
		cast.clear_pending(SpellCastContext.CLEAR_ACTION | SpellCastContext.CLEAR_SPELL)
		return false
	var noise_source_error := CombatNoiseRules.capture_target_origin(cast)
	if not noise_source_error.is_empty():
		cast.hud.add_log(noise_source_error)
		cast.clear_pending(SpellCastContext.CLEAR_ACTION | SpellCastContext.CLEAR_SPELL)
		return false
	LocalRoomCombat.bind_grid(cast.grid)
	var coords: Array = [cast.target_coord]
	coords.append_array(cast.command_selection)
	if cast.additional_target_coord != Vector2i(9999, 9999): coords.append(cast.additional_target_coord)
	var caster_position: Vector2i = cast.players[cast.player_index].get("hex_position", Vector2i.ZERO)
	cast.spell_origin = SpellGrantedActions.origin(cast.caster, cast.spell, caster_position)
	if not BorrowedSenses.validate_cast_origin(cast): return false
	var origin := cast.spell_origin
	var remote := cast.spell.has("_borrowed_origin") or bool(cast.spell.get("_familiar_delivery", false))
	for coord in coords:
		if remote:
			var in_range := Targeting.is_in_range(origin, coord, SpellCastTargeting._spell_target_range(cast, cast.spell))
			if coord != cast.target_coord and (str(cast.spell.get("id", "")) == "chain_lightning" or coord == cast.additional_target_coord):
				in_range = SpellCastTargeting._valid_additional_spell_target(cast, cast.target_coord, coord, cast.spell)
			if not in_range or not SpellCastTargeting._spell_target_visible_to_active_character(cast, coord, cast.spell):
				cast.hud.add_log("The selected target is no longer reachable or perceptible from this spell origin.")
				return false
		if CoverRules.blocks_target(origin, coord, cast.grid):
			cast.hud.add_log("Total Cover blocks this spell target.")
			cast.clear_pending(SpellCastContext.CLEAR_ACTION | SpellCastContext.CLEAR_SPELL)
			return false
	if not cast.ready_release_token.is_empty():
		return cast.ready_release_guard.is_valid() and cast.ready_release_guard.call()
	var profile_error := AttackProfileRules.cast_error(cast.caster, cast.spell)
	if not profile_error.is_empty():
		cast.hud.add_log(profile_error)
		cast.clear_pending(SpellCastContext.CLEAR_ACTION | SpellCastContext.CLEAR_SPELL)
		return false
	if cast.commit_guard.is_valid() and not cast.commit_guard.call():
		cast.hud.add_log("The parent action or its remaining units are no longer available.")
		cast.clear_pending(SpellCastContext.CLEAR_ACTION | SpellCastContext.CLEAR_SPELL)
		return false
	if not SpellCastChoices.revalidate_creation(cast): return false
	# Special legacy casts retain their existing authority; ordinary commands carry an ID.
	if not cast.spell.has("_source_permission_id"): return true
	if SpellPermissionRules.selection_valid(cast.caster, cast.spell): return true
	cast.hud.add_log("The selected spell source or payment is no longer available.")
	cast.clear_pending(SpellCastContext.CLEAR_ACTION | SpellCastContext.CLEAR_SPELL)
	if cast.highlight_reachable.is_valid(): cast.highlight_reachable.call()
	return false

static func commit_metamagic(cast: SpellCastContext) -> bool:
	if not revalidate_selection(cast): return false
	var metamagic_cost_to_commit := 0
	var free_selections := 0
	for kind in ["quickened", "distant", "transmuted", "subtle", "twinned"]:
		if bool(cast.spell.get("_metamagic_" + kind, false)) and bool(cast.spell.get("_metamagic_" + kind + "_free", false)): free_selections += 1
	if free_selections > 0 and (free_selections > 1 or not cast.caster.has_feature("sorcerer_arcane_apotheosis") or not cast.caster.has_condition("innate_sorcery") or bool(cast.caster.feature_uses.get("sorcerer_arcane_apotheosis_used_this_turn", false))):
		cast.hud.add_log("The selected free Metamagic use is no longer available.")
		cast.clear_pending(SpellCastContext.CLEAR_ACTION | SpellCastContext.CLEAR_SPELL)
		if cast.highlight_reachable.is_valid(): cast.highlight_reachable.call()
		return false
	metamagic_cost_to_commit += SorcererRules.QUICKENED_SPELL_COST if bool(cast.spell.get("_metamagic_quickened", false)) else 0
	metamagic_cost_to_commit += 1 if bool(cast.spell.get("_metamagic_distant", false)) else 0
	metamagic_cost_to_commit += 1 if bool(cast.spell.get("_metamagic_transmuted", false)) else 0
	metamagic_cost_to_commit += 1 if bool(cast.spell.get("_metamagic_subtle", false)) else 0
	metamagic_cost_to_commit += SorcererRules.TWINNED_SPELL_COST if bool(cast.spell.get("_metamagic_twinned", false)) else 0
	var metamagic_free_costs := SorcererRules.QUICKENED_SPELL_COST * int(bool(cast.spell.get("_metamagic_quickened_free", false))) + int(bool(cast.spell.get("_metamagic_distant_free", false))) + int(bool(cast.spell.get("_metamagic_transmuted_free", false))) + int(bool(cast.spell.get("_metamagic_subtle_free", false)))
	metamagic_free_costs += int(bool(cast.spell.get("_metamagic_twinned_free", false)))
	var spell_points_to_commit := 0
	if cast.spell.get("_spell_payment_kind", "") == "points":
		var permission := SpellPermissionRules.selected_permission(cast.caster, cast.spell)
		if permission.get("point_payment", {}).get("resource_id", "") == "sorcery_points":
			spell_points_to_commit = SpellPermissionRules.point_payment_cost(permission, int(cast.spell.get("level", 0)))
	if cast.caster.get_class_level("sorcerer") > 0 and cast.caster.get_sorcery_points() < spell_points_to_commit + maxi(0, metamagic_cost_to_commit - metamagic_free_costs):
		cast.hud.add_log("You do not have enough Sorcery Points for the selected Metamagic options.")
		cast.clear_pending(SpellCastContext.CLEAR_ACTION)
		cast.clear_pending(SpellCastContext.CLEAR_SPELL)
		cast.clear_pending(SpellCastContext.CLEAR_INTERVENTION)
		cast.clear_pending(SpellCastContext.CLEAR_WISH)
		cast.highlight_reachable.call()
		return false
	if bool(cast.spell.get("_metamagic_quickened", false)):
		var quickened_cost_decisions := {"metamagic:arcane_apotheosis": bool(cast.spell.get("_metamagic_quickened_free", false))}
		if not SorcererRules.spend_metamagic_cost(cast.caster, SorcererRules.QUICKENED_SPELL_COST, quickened_cost_decisions):
			cast.hud.add_log("Quickened Spell needs 2 Sorcery Points or an unused Arcane Apotheosis use.")
			cast.clear_pending(SpellCastContext.CLEAR_ACTION)
			cast.clear_pending(SpellCastContext.CLEAR_SPELL)
			cast.clear_pending(SpellCastContext.CLEAR_INTERVENTION)
			cast.clear_pending(SpellCastContext.CLEAR_WISH)
			cast.highlight_reachable.call()
			return false
		cast.hud.add_log("Quickened Spell casts this spell as a Bonus Action.")
	if bool(cast.spell.get("_metamagic_distant", false)):
		var distant_cost_decisions := {"metamagic:arcane_apotheosis": bool(cast.spell.get("_metamagic_distant_free", false))}
		if not SorcererRules.spend_metamagic_cost(cast.caster, 1, distant_cost_decisions):
			cast.hud.add_log("Distant Spell needs 1 Sorcery Point or an unused Arcane Apotheosis use.")
			cast.clear_pending(SpellCastContext.CLEAR_ACTION)
			cast.clear_pending(SpellCastContext.CLEAR_SPELL)
			cast.clear_pending(SpellCastContext.CLEAR_INTERVENTION)
			cast.clear_pending(SpellCastContext.CLEAR_WISH)
			cast.highlight_reachable.call()
			return false
	if bool(cast.spell.get("_metamagic_transmuted", false)):
		var transmuted_cost_decisions := {"metamagic:arcane_apotheosis": bool(cast.spell.get("_metamagic_transmuted_free", false))}
		if not SorcererRules.spend_metamagic_cost(cast.caster, 1, transmuted_cost_decisions):
			cast.hud.add_log("Transmuted Spell needs 1 Sorcery Point or an unused Arcane Apotheosis use.")
			cast.clear_pending(SpellCastContext.CLEAR_ACTION)
			cast.clear_pending(SpellCastContext.CLEAR_SPELL)
			cast.clear_pending(SpellCastContext.CLEAR_INTERVENTION)
			cast.clear_pending(SpellCastContext.CLEAR_WISH)
			cast.highlight_reachable.call()
			return false
		cast.hud.add_log("Transmuted Spell changes %s damage to %s." % [str(cast.spell.get("_metamagic_original_damage_type", "elemental")), str(cast.spell.get("damage_type", "elemental"))])
	if bool(cast.spell.get("_metamagic_subtle", false)):
		var subtle_cost_decisions := {"metamagic:arcane_apotheosis": bool(cast.spell.get("_metamagic_subtle_free", false))}
		if not SorcererRules.spend_metamagic_cost(cast.caster, 1, subtle_cost_decisions):
			cast.hud.add_log("Subtle Spell needs 1 Sorcery Point or an unused Arcane Apotheosis use.")
			cast.clear_pending(SpellCastContext.CLEAR_ACTION)
			cast.clear_pending(SpellCastContext.CLEAR_SPELL)
			cast.clear_pending(SpellCastContext.CLEAR_INTERVENTION)
			cast.clear_pending(SpellCastContext.CLEAR_WISH)
			cast.highlight_reachable.call()
			return false
		cast.hud.add_log("Subtle Spell removes %s from the casting." % ", ".join(cast.spell.get("_metamagic_subtle_removed_components", [])))
	if bool(cast.spell.get("_metamagic_twinned", false)):
		var twinned_cost_decisions := {"metamagic:arcane_apotheosis": bool(cast.spell.get("_metamagic_twinned_free", false))}
		if not SorcererRules.spend_metamagic_cost(cast.caster, SorcererRules.TWINNED_SPELL_COST, twinned_cost_decisions):
			cast.hud.add_log("Twinned Spell needs 1 Sorcery Point or an unused Arcane Apotheosis use.")
			cast.clear_pending(SpellCastContext.CLEAR_ACTION)
			cast.clear_pending(SpellCastContext.CLEAR_SPELL)
			cast.clear_pending(SpellCastContext.CLEAR_INTERVENTION)
			cast.clear_pending(SpellCastContext.CLEAR_WISH)
			cast.highlight_reachable.call()
			return false
		cast.hud.add_log("Twinned Spell raises the effective level by one and adds a target.")
	return true


static func commit_spell_resource(cast: SpellCastContext) -> bool:
	if bool(cast.spell.get("_granted_action", false)):
		# A spell-granted action pays only its action (spent with the cast).
		if not SpellGrantedActions.commit(cast.caster, cast.spell):
			cast.hud.add_log("That spell-granted action is no longer available.")
			cast.clear_pending(SpellCastContext.CLEAR_ACTION | SpellCastContext.CLEAR_SPELL)
			cast.highlight_reachable.call()
			return false
		cast.spell_level = int(cast.spell.get("level", 0))
		cast.slot_level_used = int(cast.spell.get("_selected_spell_slot_level", cast.spell_level))
		cast.incoming_slot_spent = false
		return true
	if not revalidate_selection(cast): return false
	var payment_permission := SpellPermissionRules.selected_permission(cast.caster, cast.spell)
	if cast.divine_intervention:
		if not cast.turn_budget.can_spend("magic_action") or not cast.caster.use_feature("cleric_divine_intervention"):
			cast.hud.add_log("Divine Intervention is unavailable or you have no Magic action.")
			cast.clear_pending(SpellCastContext.CLEAR_INTERVENTION)
			cast.clear_pending(SpellCastContext.CLEAR_ACTION)
			cast.highlight_reachable.call()
			return false
		var recovery_rests := ClericRules.apply_greater_intervention_cooldown(cast.caster, "wish" if cast.divine_intervention_wish else str(cast.spell.get("id", "")))
		if recovery_rests > 0:
			cast.hud.add_log("Wish locks Divine Intervention for %d Long Rests." % recovery_rests)
	# Deduct spell slot if leveled spell
	cast.spell_level = int(cast.spell.get("level", 0))
	cast.slot_level_used = cast.spell_level
	cast.incoming_slot_spent = false
	var magic_item_activation := bool(cast.spell.get("_magic_item_activation", false))
	if magic_item_activation:
		var instance_id := str(cast.spell.get("_magic_item_instance_id", ""))
		var charges := int(cast.spell.get("_magic_item_charges", 0))
		var activation := cast.caster.inventory.held_activation(instance_id)
		var item_name := str(activation.get("name", "magic item"))
		var slot_level := Inventory.activation_slot_level(activation, charges)
		if cast.spell.has("_test_magic_item_destruction_roll"):
			cast.caster.inventory.forced_last_charge_roll = int(cast.spell["_test_magic_item_destruction_roll"])
		if activation.is_empty() or str(activation.spell_id) != str(cast.spell.get("id", "")) or charges < int(activation.minimum_charges) or charges > int(activation.maximum_charges) or int(cast.spell.get("_selected_spell_slot_level", 0)) != slot_level or not cast.caster.inventory.spend_instance_charges(instance_id, charges):
			cast.caster.inventory.forced_last_charge_roll = 0
			cast.hud.add_log("The %s no longer has the selected charges available." % item_name)
			cast.clear_pending(SpellCastContext.CLEAR_ACTION)
			cast.clear_pending(SpellCastContext.CLEAR_SPELL)
			cast.highlight_reachable.call()
			return false
		cast.slot_level_used = slot_level
		# Last-charge aftermath (the Wand's d20 crumble) is the item's declared
		# last_charge_aftermath, settled inside spend_instance_charges.
		var receipt: Dictionary = cast.caster.inventory.last_charge_receipt
		if receipt.is_empty():
			cast.hud.add_log("The %s expended %d charge%s." % [item_name, charges, "" if charges == 1 else "s"])
		elif bool(receipt.get("destroyed", false)):
			cast.hud.add_log("The %s expends its last charge and is destroyed." % item_name)
		elif receipt.has("roll"):
			cast.hud.add_log("The %s expended its last charge (roll %d)." % [item_name, int(receipt.roll)])
		else:
			cast.hud.add_log("The %s expended its last charge." % item_name)
	var created_slot_paid := false
	var selected_item_payment := str(cast.spell.get("_spell_payment_kind", "")) == "item_charges"
	if selected_item_payment:
		var permission := SpellPermissionRules.selected_permission(cast.caster, cast.spell)
		var copy_id := str(permission.source_id)
		# Review R1: spend through the exact-copy boundary so S-060 last-charge aftermath settles once.
		if not cast.caster.inventory.spend_instance_charges(copy_id, int(permission.charge_cost)):
			cast.hud.add_log("The selected item no longer has the charges this spell needs.")
			cast.clear_pending(SpellCastContext.CLEAR_ACTION)
			cast.clear_pending(SpellCastContext.CLEAR_SPELL)
			cast.highlight_reachable.call()
			return false
	if cast.spell_level > 0 and not selected_item_payment and not cast.divine_intervention and not magic_item_activation:
		var spell_id := str(cast.spell.get("id", ""))
		var selected_payment := str(cast.spell.get("_spell_payment_kind", ""))
		var selected_payment_source := str(cast.spell.get("_spell_payment_source_id", ""))
		if selected_payment == "points":
			var selected_permission := {}
			for permission in SpellPermissionRules.for_spell(cast.caster, cast.spell):
				if str(permission.get("id", "")) == str(cast.spell.get("_source_permission_id", "")):
					selected_permission = permission
					break
			if not SpellPermissionRules.spend_points(cast.caster, selected_permission, cast.spell_level):
				cast.hud.add_log("The selected spell-point payment is no longer available.")
				cast.clear_pending(SpellCastContext.CLEAR_ACTION)
				cast.highlight_reachable.call()
				return false
			var point_cost := SpellPermissionRules.point_payment_cost(selected_permission, cast.spell_level)
			var point_resource := str(selected_permission.get("point_payment", {}).get("resource_id", "points"))
			cast.hud.add_log("%s spent %d %s to cast %s." % [cast.caster.character_name, point_cost, point_resource, cast.spell.get("name", spell_id)])
			selected_payment = "points_paid"
		var use_free_cast := (selected_payment == "free_cast" or (selected_payment.is_empty() and cast.caster.has_free_spell_cast(spell_id))) and not bool(cast.spell.get("_force_spell_slot", false))
		if selected_payment == "points_paid":
			cast.slot_level_used = cast.spell_level
		elif selected_payment == "free_cast" and bool(cast.spell.get("_arcanum_payment", false)):
			use_free_cast = true
			cast.slot_level_used = WarlockRules.arcanum_cast_level(cast.caster, spell_id)
			if cast.slot_level_used <= 0 or not WarlockRules.spend_arcanum_cast(cast.caster, spell_id):
				use_free_cast = false
				cast.hud.add_log("That Mystic Arcanum payment is no longer available.")
				cast.clear_pending(SpellCastContext.CLEAR_ACTION)
				cast.highlight_reachable.call()
				return false
		elif use_free_cast:
			if not cast.caster.spend_free_spell_cast(spell_id, selected_payment_source):
				cast.hud.add_log("[color=orange]No free cast remains for %s.[/color]" % cast.spell.get("name", "this spell"))
				cast.clear_pending(SpellCastContext.CLEAR_ACTION)
				cast.highlight_reachable.call()
				return false
			cast.hud.add_log("%s used its free Long Rest cast of %s." % [cast.caster.character_name, cast.spell.get("name", "this spell")])
		elif selected_payment.is_empty() and WarlockRules.arcanum_cast_level(cast.caster, spell_id) > 0:
			cast.slot_level_used = WarlockRules.arcanum_cast_level(cast.caster, spell_id)
			if not WarlockRules.spend_arcanum_cast(cast.caster, spell_id):
				cast.hud.add_log("[color=orange]That Mystic Arcanum cast has already been used.[/color]")
				cast.clear_pending(SpellCastContext.CLEAR_ACTION)
				cast.highlight_reachable.call()
				return false
			cast.hud.add_log("%s used the level %d Mystic Arcanum for %s." % [cast.caster.character_name, cast.slot_level_used, cast.spell.get("name", "this spell")])
		elif cast.caster.class_id == "warlock" and cast.spell_level > 5:
			cast.hud.add_log("[color=orange]This spell needs an available Mystic Arcanum.[/color]")
			cast.clear_pending(SpellCastContext.CLEAR_ACTION)
			cast.highlight_reachable.call()
			return false
		else:
			var slot_result := CombatAction.spend_spell_slot(cast.caster, cast.spell, int(cast.spell.get("_selected_spell_slot_level", 0)))
			if not slot_result.get("success", false):
				cast.hud.add_log("[color=orange]%s[/color]" % slot_result.get("message", "No spell slots remaining!"))
				cast.clear_pending(SpellCastContext.CLEAR_ACTION)
				cast.highlight_reachable.call()
				return false
			cast.slot_level_used = int(slot_result.get("slot_level", cast.spell_level))
			cast.incoming_slot_spent = not bool(slot_result.get("slot_recalled", false))
			cast.incoming_slot_pool_id = str(slot_result.get("slot_pool_id", "ordinary"))
			created_slot_paid = bool(slot_result.get("created_slot", false))
			if slot_result.get("slot_recalled", false):
				cast.hud.add_log("[color=cyan]%s's Boon of Spell Recall preserves the level %d slot.[/color]" % [cast.caster.character_name, int(slot_result.get("slot_level", cast.spell_level))])
			else:
				cast.hud.add_log("%s expended a level %d spell slot." % [cast.caster.character_name, int(slot_result.get("slot_level", cast.spell_level))])
	if str(cast.spell.get("id", "")) == "black_tentacles":
		var black_tentacles_duration_rounds := 10
		if cast.slot_level_used >= 5:
			cast.spell["concentration"] = false
			black_tentacles_duration_rounds = 4800 if cast.slot_level_used <= 6 else 14400 if cast.slot_level_used <= 8 else -1
		if bool(cast.spell.get("_metamagic_extended", false)) and black_tentacles_duration_rounds > 0:
			black_tentacles_duration_rounds = mini(black_tentacles_duration_rounds * 2, 14400)
		cast.spell["_black_tentacles_duration_rounds"] = black_tentacles_duration_rounds
	if SharedSpell.uses(cast.spell) and cast.spell.has("duration_by_slot"):
		var slot_tier := SharedSpell.apply_slot_duration(cast.spell, cast.slot_level_used)
		if not slot_tier.is_empty(): cast.hud.add_log("Level %d slot: %s." % [cast.slot_level_used, "lasts until dispelled, no Concentration" if int(slot_tier.duration_seconds) == -1 else "%d minutes%s" % [int(slot_tier.duration_seconds) / 60, ", Concentration" if bool(slot_tier.concentration) else ", no Concentration"]])
	if cast.spell_level > 0:
		SorcererRules.mark_spell_cast_this_turn(cast.caster, cast.spell)
	if bool(cast.spell.get("_metamagic_quickened", false)):
		cast.caster.feature_uses["sorcerer_quickened_spell_cast_this_turn"] = true
	cast.payment_receipt = CastInterruptionRules.payment_receipt(cast.caster, cast.spell, {"slot_level":cast.slot_level_used,"slot_pool_id":cast.incoming_slot_pool_id,"slot_recalled":not cast.incoming_slot_spent,"created_slot":created_slot_paid} if cast.incoming_slot_spent or cast.spell.get("_spell_payment_kind", "") == "slot" else {}, payment_permission)
	if "V" in cast.spell.get("components", []): CombatAction.reveal_hidden_attacker(cast.caster)
	FamiliarSpellDelivery.commit(cast)
	# Slow-style: a spell with a Somatic component fails 25% of the time; its slot and action are still spent.
	if "S" in cast.spell.get("components", []) and CombatAction.has_marker(cast.caster, "somatic_failure"):
		var gesture_roll := int(cast.spell.get("_test_somatic_failure_roll", Dice.roll(4, cast.caster)))
		if gesture_roll == 1:
			cast.hud.add_log("[color=orange]%s's gestures are too slow; %s fails.[/color]" % [cast.caster.character_name, str(cast.spell.get("name", "the spell"))])
			if cast.spend_action_cost.is_valid() and cast.action_cost_for_command.is_valid():
				cast.spend_action_cost.call(str(cast.action_cost_for_command.call("cast_spell", {"spell": cast.spell})))
			cast.clear_pending(SpellCastContext.CLEAR_ACTION | SpellCastContext.CLEAR_SPELL)
			cast.highlight_reachable.call()
			return false
	return true



## Cast-time Material payment, shared by normal casting and Ready's held cast.
static func commit_material_components(cast: SpellCastContext) -> void:
	if cast.material_components_paid: return
	cast.material_components_paid = true
	if bool(cast.spell.get("_ignore_material_components", false)) or not bool(cast.spell.get("material_component_consumed", false)) or cast.component_item_id.is_empty(): return
	if not cast.component_instance_id.is_empty(): cast.caster.inventory.take_instance(cast.component_instance_id, "destruction")
	else: cast.caster.inventory.remove_item(cast.component_item_id)
	cast.hud.add_log("%s consumes %s." % [cast.spell.get("name", "The spell"), DataLoader.get_item(cast.component_item_id).get("name", cast.component_item_id)])

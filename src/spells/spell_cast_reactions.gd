## Cast-wide reaction choices, Metamagic and effect preparation.
class_name SpellCastReactions
extends RefCounted

static func _collect_spell_cast_reactions(cast: SpellCastContext) -> void:
	cast.reaction_decisions = {}
	if bool(cast.spell.get("_metamagic_twinned", false)):
		cast.reaction_decisions["metamagic:twinned"] = true
		if bool(cast.spell.get("_metamagic_twinned_free", false)):
			cast.reaction_decisions["metamagic:arcane_apotheosis"] = true
	if bool(cast.spell.get("_metamagic_distant", false)):
		cast.reaction_decisions["metamagic:distant"] = true
		if bool(cast.spell.get("_metamagic_distant_free", false)):
			cast.reaction_decisions["metamagic:arcane_apotheosis"] = true
	if bool(cast.spell.get("_metamagic_transmuted", false)):
		cast.reaction_decisions["metamagic:transmuted"] = true
		if bool(cast.spell.get("_metamagic_transmuted_free", false)):
			cast.reaction_decisions["metamagic:arcane_apotheosis"] = true
	if bool(cast.spell.get("_metamagic_seeking", false)):
		cast.reaction_decisions["metamagic:seeking"] = true
		if bool(cast.spell.get("_metamagic_seeking_free", false)):
			cast.reaction_decisions["metamagic:arcane_apotheosis"] = true
	var apotheosis_already_assigned := bool(cast.spell.get("_metamagic_distant_free", false)) or bool(cast.spell.get("_metamagic_transmuted_free", false)) or bool(cast.spell.get("_metamagic_seeking_free", false)) or bool(cast.spell.get("_metamagic_quickened_free", false)) or bool(cast.spell.get("_metamagic_twinned_free", false))
	cast.apotheosis_available = cast.caster.has_feature("sorcerer_arcane_apotheosis") and cast.caster.has_condition("innate_sorcery") and not bool(cast.caster.feature_uses.get("sorcerer_arcane_apotheosis_used_this_turn", false)) and not apotheosis_already_assigned
	cast.apotheosis_assigned = apotheosis_already_assigned
	cast.quickened_selected = bool(cast.spell.get("_metamagic_quickened", false))
	cast.twinned_selected = bool(cast.spell.get("_metamagic_twinned", false))
	var already_selected_metamagic := int(cast.quickened_selected) + int(cast.twinned_selected) + int(bool(cast.reaction_decisions.get("metamagic:distant", false))) + int(bool(cast.reaction_decisions.get("metamagic:transmuted", false))) + int(bool(cast.reaction_decisions.get("metamagic:seeking", false)))
	var quickened_combo_allowed_at_innate := (not cast.quickened_selected or cast.caster.has_condition("innate_sorcery")) and (not cast.twinned_selected or cast.caster.has_condition("innate_sorcery"))
	if not bool(cast.spell.get("_produce_flame_hurl", false)) and cast.caster.has_feature("sorcerer_metamagic") and "empowered_spell" in cast.caster.sorcerer_metamagic_choices and already_selected_metamagic < 2 and quickened_combo_allowed_at_innate and (cast.caster.get_sorcery_points() > 0 or cast.apotheosis_available) and _spell_has_damage_payload(cast.spell):
		var empowered_free := cast.apotheosis_available
		var empowered_prompt := "Use Arcane Apotheosis to make this Metamagic free?" if empowered_free else "Spend 1 Sorcery Point to reroll selected damage dice (up to your Charisma modifier, minimum one). New rolls must stand."
		if await cast.hud.request_reaction(cast.owner_label, "metamagic:empowered", empowered_prompt, "Use Empowered Spell?", "Empower Spell", "Empowered Spell — %s" % cast.owner_label):
			cast.reaction_decisions["metamagic:empowered"] = true
			if empowered_free:
				cast.reaction_decisions["metamagic:arcane_apotheosis"] = true
				cast.apotheosis_assigned = true
	var prior_metamagic_count := int(cast.quickened_selected) + int(cast.twinned_selected) + int(bool(cast.reaction_decisions.get("metamagic:distant", false))) + int(bool(cast.reaction_decisions.get("metamagic:transmuted", false))) + int(bool(cast.reaction_decisions.get("metamagic:seeking", false))) + int(bool(cast.reaction_decisions.get("metamagic:empowered", false)))
	var heightened_combo_allowed := (prior_metamagic_count == 0 or (cast.caster.has_condition("innate_sorcery") and prior_metamagic_count < 2) or (prior_metamagic_count == 1 and bool(cast.reaction_decisions.get("metamagic:empowered", false)))) and quickened_combo_allowed_at_innate
	if cast.caster.has_feature("sorcerer_metamagic") and "heightened_spell" in cast.caster.sorcerer_metamagic_choices and heightened_combo_allowed and (cast.caster.get_sorcery_points() >= 2 or (cast.apotheosis_available and not cast.apotheosis_assigned)) and CombatAction.spell_requires_saving_throw(cast.spell) and cast.spell.get("target", "") == "single":
		var heightened_free := cast.apotheosis_available and not cast.apotheosis_assigned
		var heightened_prompt := "Use Arcane Apotheosis to make this Metamagic free?" if heightened_free else "Spend 2 Sorcery Points to give one target Disadvantage on its saving throw."
		if await cast.hud.request_reaction(cast.owner_label, "metamagic:heightened", heightened_prompt, "Use Heightened Spell?", "Heighten Spell", "Heightened Spell — %s" % cast.owner_label):
			cast.reaction_decisions["metamagic:heightened"] = true
			if heightened_free:
				cast.reaction_decisions["metamagic:arcane_apotheosis"] = true
	cast.spell_attack_available = _spell_has_attack(cast.spell)
	if cast.caster.has_feature("rogue_stroke_of_luck") and int(cast.caster.feature_uses.get("rogue_stroke_of_luck", 0)) > 0 and cast.spell_attack_available:
		if await cast.hud.request_reaction(cast.owner_label, "stroke_of_luck", "If this spell attack misses, turn the first missed d20 into a 20? The use is spent only if it misses.", "Use Stroke of Luck?", "Turn a Miss into 20", "Stroke of Luck — %s" % cast.owner_label):
			cast.reaction_decisions["stroke_of_luck"] = true

	cast.targets = []
	var active_position: Vector2i = cast.players[cast.player_index].get("hex_position", Vector2i.ZERO)
	var counterspell_context: Dictionary = {"decisions": {}, "observers": []} if bool(cast.spell.get("_skip_counterspell", false)) else await cast.collect_counterspell_decisions.call(cast.caster, cast.spell, active_position, cast.caster)
	cast.counterspell_observers = counterspell_context.get("observers", [])
	cast.counterspell_decisions = counterspell_context.get("decisions", {})
	for decision_key in cast.reaction_decisions:
		cast.counterspell_decisions[decision_key] = cast.reaction_decisions[decision_key]
	if cast.spell_attack_available:
		cast.counterspell_decisions.merge(await cast.collect_attack_inspiration_decision.call(cast.caster), true)
	cast.counterspell_pending = true


# A cast has one interruption window, including when its area is empty.
static func interrupt_before_effects(cast: SpellCastContext) -> bool:
	if cast.counterspell_observers.is_empty(): return false
	var context := SpellResolutionContext.new()
	context.caster = cast.caster
	context.spell = cast.spell
	context.spell_definition_id = str(cast.spell.get("id", ""))
	context.slot_level = cast.slot_level_used
	context.spatial_host = cast
	context.decisions = cast.counterspell_decisions
	context.observers = cast.counterspell_observers
	context.incoming_slot_spent = cast.incoming_slot_spent
	context.incoming_slot_key = str(cast.slot_level_used)
	context.incoming_slot_pool_id = cast.incoming_slot_pool_id
	CastInterruptionRules.reserve_cast_payment(context, cast.spell)
	var result := CastInterruptionRules.resolve_cancellation(context)
	cast.counterspell_observers.clear()
	cast.counterspell_decisions.erase("observed_cast_responses")
	if not result.get("countered", false): return false
	SpellCastResources.commit_material_components(cast)
	var event := {"actor_id":SpellEffects.caster_id(cast.caster), "spell_id":str(cast.spell.id)}
	SpellEffects.consume_spell(cast.caster, "sanctuary", "cast", event)
	if str(cast.spell.id) != "invisibility": SpellEffects.consume_spell(cast.caster, "invisibility", "cast", event)
	if cast.spell.get("concentration", false) and cast.end_concentration.is_valid(): cast.end_concentration.call(cast.caster)
	cast.interrupted = true
	cast.successful = false
	cast.hud.add_log(str(result.get("message", "")))
	return true


static func choose_preparation_options(cast: SpellCastContext) -> void:
	await _choose_authored_recipient_exemptions(cast)
	if bool(cast.reaction_decisions.get("metamagic:empowered", false)):
		cast.counterspell_decisions["defer_empowered"] = true
	if cast.target_type in ["area", "cone"]:
		cast.counterspell_decisions["spell_damage_context"] = {}
	var chosen_metamagic_count := int(cast.quickened_selected) + int(cast.twinned_selected) + int(bool(cast.reaction_decisions.get("metamagic:distant", false))) + int(bool(cast.reaction_decisions.get("metamagic:transmuted", false))) + int(bool(cast.reaction_decisions.get("metamagic:seeking", false))) + int(bool(cast.reaction_decisions.get("metamagic:empowered", false))) + int(bool(cast.reaction_decisions.get("metamagic:heightened", false)))
	var careful_combo_allowed := chosen_metamagic_count == 0 or (cast.caster.has_condition("innate_sorcery") and chosen_metamagic_count < 2)
	if cast.caster.has_feature("sorcerer_metamagic") and "careful_spell" in cast.caster.sorcerer_metamagic_choices and CombatAction.spell_requires_saving_throw(cast.spell) and careful_combo_allowed and (cast.caster.get_sorcery_points() > 0 or (cast.apotheosis_available and not cast.apotheosis_assigned)):
		var careful_candidates: Array[Dictionary] = []
		for target_hex in cast.targets:
			for player_entity in cast.players:
				var player_character: Character = player_entity["character"]
				if player_entity["hex_position"] == target_hex and player_character.is_alive:
					var player_id := SorcererRules.careful_spell_target_id(player_character)
					if not player_id.is_empty():
						careful_candidates.append({"id": player_id, "name": player_character.character_name})
					break
			for monster_entity in cast.monsters:
				if monster_entity["hex_position"] == target_hex and monster_entity["is_alive"]:
					var monster_id := SorcererRules.careful_spell_target_id(monster_entity)
					if not monster_id.is_empty():
						careful_candidates.append({"id": monster_id, "name": str(monster_entity.get("name", "Creature"))})
					break
		if not careful_candidates.is_empty():
			var careful_free := cast.apotheosis_available and not cast.apotheosis_assigned
			var careful_prompt := "Use Arcane Apotheosis to make this Metamagic free?" if careful_free else "Spend 1 Sorcery Point to choose creatures that automatically succeed on this spell's save."
			if await cast.hud.request_reaction(cast.owner_label, "metamagic:careful", careful_prompt, "Use Careful Spell?", "Careful Spell", "Careful Spell — %s" % cast.owner_label):
				var careful_ids := await cast.hud.request_sorcerer_careful_spell_targets(cast.caster, careful_candidates)
				if not careful_ids.is_empty():
					var careful_cost_decisions := {"metamagic:arcane_apotheosis": careful_free}
					if SorcererRules.spend_metamagic_cost(cast.caster, 1, careful_cost_decisions):
						cast.reaction_decisions["metamagic:careful"] = true
						cast.reaction_decisions["metamagic:careful_targets"] = careful_ids
						cast.counterspell_decisions["metamagic:careful"] = true
						cast.counterspell_decisions["metamagic:careful_targets"] = careful_ids
						if careful_free:
							cast.reaction_decisions["metamagic:arcane_apotheosis"] = true
							cast.counterspell_decisions["metamagic:arcane_apotheosis"] = true
							cast.apotheosis_assigned = true
					else:
						cast.hud.add_log("[color=orange]Careful Spell could not spend a Sorcery Point.[/color]")

	var extended_combo_count := chosen_metamagic_count + int(bool(cast.reaction_decisions.get("metamagic:careful", false)))
	var extended_combo_allowed := extended_combo_count == 0 or (cast.caster.has_condition("innate_sorcery") and extended_combo_count < 2)
	if SorcererRules.can_extend_spell(cast.caster, cast.spell) and extended_combo_allowed and (cast.caster.get_sorcery_points() > 0 or (cast.apotheosis_available and not cast.apotheosis_assigned)):
		var extended_free := cast.apotheosis_available and not cast.apotheosis_assigned
		var extended_prompt := "Use Arcane Apotheosis to make this Metamagic free?" if extended_free else "Spend 1 Sorcery Point to double this spell's duration (up to 24 hours) and gain Advantage on Concentration saves for it."
		if await cast.hud.request_reaction(cast.owner_label, "metamagic:extended", extended_prompt, "Use Extended Spell?", "Extend Spell", "Extended Spell — %s" % cast.owner_label):
			var extended_cost_decisions := {"metamagic:arcane_apotheosis": extended_free}
			if SorcererRules.spend_metamagic_cost(cast.caster, 1, extended_cost_decisions):
				cast.replace_spell(SorcererRules.apply_extended_spell(cast.spell))
				cast.reaction_decisions["metamagic:extended"] = true
				cast.counterspell_decisions["metamagic:extended"] = true
				if extended_free:
					cast.reaction_decisions["metamagic:arcane_apotheosis"] = true
					cast.counterspell_decisions["metamagic:arcane_apotheosis"] = true
					cast.apotheosis_assigned = true


			else:
				cast.hud.add_log("[color=orange]Extended Spell could not spend a Sorcery Point.[/color]")



static func _prepare_spell_cast_effects(cast: SpellCastContext) -> void:
	if cast.ready_release_token.is_empty(): await choose_preparation_options(cast)
	SpellCastResources.commit_material_components(cast)

	# If spell requires concentration, handle existing concentration
	if SpellEffects.manages(cast.spell):
		cast.spell["_effect_cast"] = SpellEffects.begin_cast(cast.caster, cast.spell)
		SpellEffects.start_damage_budget(cast.caster, cast.spell["_effect_cast"])
	var identify_casting := str(cast.spell.get("id", "")) == "identify"
	if identify_casting:
		cast.spell["_effect_cast"]["concentration"] = true
	if cast.spell.get("concentration", false) or identify_casting:
		cast.end_concentration.call(cast.caster)
		cast.caster.concentrating_on = {
			"spell_id": cast.spell["id"],
			"effects": cast.spell.get("effects", []),
			"targets": [],
			"extended_spell": bool(cast.spell.get("_metamagic_extended", false))
		}
		if SpellEffects.manages(cast.spell):
			cast.caster.concentrating_on["effect_source"] = cast.spell["_effect_cast"]["source_id"]
			cast.caster.concentrating_on["save_dc"] = cast.spell["_effect_cast"]["save_dc"]
		SpellGrantedActions.capture(cast.caster, cast.spell, maxi(cast.slot_level_used, int(cast.spell.get("_selected_spell_slot_level", 0))))
		SpellEncounterLifecycle.capture_concentration_lifetime(cast)
		if not SpellEffects.manages(cast.spell) and not cast.caster.concentrating_on.has("save_dc"):
			cast.caster.concentrating_on["save_dc"] = SpellPermissionRules.save_dc(cast.caster, cast.spell)


static func _choose_authored_recipient_exemptions(cast: SpellCastContext) -> void:
	cast.recipient_exemption_selection.clear()
	var declaration: Variant = cast.spell.get("recipient_exemption_choice", {})
	if not declaration is Dictionary or declaration.is_empty() or cast.hud == null:
		return
	var context: Dictionary = cast.spell.get("save_context", {})
	if str(declaration.get("stage", "")) != "before_target_saves" or str(declaration.get("save_ability", "")).to_upper() != str(cast.spell.get("save", "")).to_upper():
		return
	for context_field in ["cause_id", "purpose_id", "origin_effect_id"]:
		if str(declaration.get(context_field, "")) != str(context.get(context_field, "")):
			return
	var candidates: Array[Dictionary] = []
	var offered_actors: Dictionary = {}
	var original_caster := cast.caster
	var original_invocation := cast.invocation_id
	var original_spell := cast.spell.duplicate(true)
	var seen_ids: Dictionary = {}
	for target_hex in cast.targets:
		for player_entity in cast.players:
			var player_character: Character = player_entity.get("character")
			if player_entity.get("hex_position") != target_hex or player_character == null or not player_character.is_alive:
				continue
			var player_id := SorcererRules.careful_spell_target_id(player_character)
			if not player_id.is_empty() and not seen_ids.has(player_id):
				seen_ids[player_id] = true
				offered_actors[player_id] = player_character
				candidates.append({"id": player_id, "name": player_character.character_name})
		for monster_entity in cast.monsters:
			if monster_entity.get("hex_position") != target_hex or not bool(monster_entity.get("is_alive", false)):
				continue
			var monster_id := SorcererRules.careful_spell_target_id(monster_entity)
			if not monster_id.is_empty() and not seen_ids.has(monster_id):
				seen_ids[monster_id] = true
				offered_actors[monster_id] = monster_entity
				candidates.append({"id": monster_id, "name": str(monster_entity.get("name", "Creature"))})
	if candidates.is_empty():
		return
	var limit := int(declaration.get("selection_limit", 0))
	var selected := await cast.hud.request_sorcerer_careful_spell_targets(cast.caster, candidates, limit, "Choose up to %d actual target(s) to exempt from this spell's damage" % limit)
	if cast.caster != original_caster or cast.invocation_id != original_invocation or cast.spell != original_spell or not SpellDamageRolls._host_contains(cast.players,cast.monsters,original_caster):
		return
	var valid_ids: Array[String] = []
	var live_target_hexes: Dictionary = {}
	for target_hex in cast.targets:
		live_target_hexes[target_hex] = true
	for player_entity in cast.players:
		var player_character: Character = player_entity.get("character")
		if player_character == null or not player_character.is_alive or not live_target_hexes.has(player_entity.get("hex_position")):
			continue
		var player_id := SorcererRules.careful_spell_target_id(player_character)
		if not player_id.is_empty() and player_id not in valid_ids and SpellDamageRolls._is_canonical_actor(offered_actors.get(player_id),player_character):
			valid_ids.append(player_id)
	for monster_entity in cast.monsters:
		if not bool(monster_entity.get("is_alive", false)) or not live_target_hexes.has(monster_entity.get("hex_position")):
			continue
		var monster_id := SorcererRules.careful_spell_target_id(monster_entity)
		if not monster_id.is_empty() and monster_id not in valid_ids and SpellDamageRolls._is_canonical_actor(offered_actors.get(monster_id),monster_entity):
			valid_ids.append(monster_id)
	var accepted: Array[String] = []
	for target_id in selected:
		if target_id in valid_ids and target_id not in accepted and accepted.size() < limit:
			accepted.append(target_id)
	var selection := {"selection_id": str(declaration.get("selection_id", "")), "spell_definition_id": str(cast.spell.get("id", "")), "caster_id": cast.caster.character_id, "eligible_recipient_ids": valid_ids, "recipient_ids": accepted}
	var selected_actors: Array = []
	for recipient_id in accepted: selected_actors.append(offered_actors[recipient_id])
	cast.recipient_exemption_selection={"receipt":selection.duplicate(true),"caster":original_caster,"invocation_id":original_invocation,"declaration":declaration.duplicate(true),"save_context":context.duplicate(true),"recipients":selected_actors}
	cast.reaction_decisions["recipient_damage_exemption_selection"] = selection
	cast.counterspell_decisions["recipient_damage_exemption_selection"] = selection.duplicate(true)


static func _spell_has_damage_payload(spell_data: Dictionary) -> bool:
	if spell_data.has("damage") or SpellProjectileResolver.is_projectile(spell_data):
		return true
	for step in spell_data.get("steps", []):
		if step is Dictionary and step.has("damage"):
			return true
	return false


static func _spell_has_attack(spell_data: Dictionary) -> bool:
	if str(spell_data.get("attack_type", "none")) in ["ranged_spell", "melee_spell"] or SpellProjectileResolver.view(spell_data).has("damage_per_ray"):
		return true
	for step in spell_data.get("steps", []):
		if step is Dictionary and (step.get("type", "") == "attack" or str(step.get("attack_type", "none")) in ["ranged_spell", "melee_spell"]):
			return true
	return false

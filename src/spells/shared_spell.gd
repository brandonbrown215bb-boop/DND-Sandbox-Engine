## JSON-only ordinary spells. Reuses the existing cast, roll and source lifecycle.
## This contract describes supported operations, never executable mod scripts.
class_name SharedSpell
extends RefCounted

const CONDITIONS := ["disguised", "aura_masked", "breathe_water", "blinded", "deafened", "frightened", "poisoned", "prone", "restrained", "stunned", "paralyzed", "incapacitated", "invisible", "blessed", "baned", "shield_of_faith", "speed_reduced", "healing_prevented", "opportunity_attack_blocked", "next_attack_disadvantage", "invisibility_suppressed", "charmed", "blurred", "outlined", "unconscious", "speed_zero", "enfeebled", "enthralled", "veiled", "comprehending", "tongues", "calmed", "calmed_indifferent", "cursed_str", "cursed_dex", "cursed_con", "cursed_int", "cursed_wis", "cursed_cha", "cursed_attack_source", "cursed_dodge", "cursed_necrotic", "hunters_mark", "location_known", "hexed_str", "hexed_dex", "hexed_con", "hexed_int", "hexed_wis", "hexed_cha", "fleet_footed", "breath_weapon", "nauseated", "hasted", "slowed", "ignited", "mirror_images", "enlarge", "reduce", "fleeing", "gaseous", "blinking", "ethereal", "feather_falling", "guided", "empowered_weapons", "phantasm", "blade_ward", "guidance", "jumping", "see_invisibility", "shillelagh", "starry_wisp", "speed_increased", "darkvision", "truesight", "detect_magic", "mage_armor", "detect_evil_and_good", "detect_poison_and_disease", "protection_from_poison", "resistance_spell", "protection_from_energy", "protection_from_evil_and_good", "beacon_of_hope", "enhanced_str", "enhanced_dex", "enhanced_int", "enhanced_wis", "enhanced_cha", "regenerate", "alter_self_natural_slashing", "alter_self_natural_piercing", "alter_self_natural_bludgeoning", "life_warded", "resilient_sphere", "pack_braced", "nondetected"]
## Conditions whose consumer reads an authored magnitude (hexes) from the source record.
const AMOUNT_CONDITIONS := {"speed_reduced": [1, 12], "speed_increased": [1, 12]}
const ABILITIES := ["STR", "DEX", "CON", "INT", "WIS", "CHA"]
## Optional grant_condition expiry: a caster-owned turn boundary plus a count of
## the caster's turns, e.g. "until the end of your next turn" is caster_turn_end/2.
const CONDITION_EXPIRY_BOUNDARIES := {"caster_turn_start": "start", "caster_turn_end": "end", "target_turn_start": "recipient_start", "target_turn_end": "recipient_end"}

static func condition_expiry_error(expiry) -> String:
	if not expiry is Dictionary or expiry.size() != 2 or not expiry.has("boundary") or not expiry.has("turns"):
		return "Condition expiry requires exactly boundary and turns."
	if str(expiry["boundary"]) not in CONDITION_EXPIRY_BOUNDARIES: return "Unsupported condition expiry boundary."
	if not _integer(expiry["turns"], 1, 10): return "Condition expiry turns must be an integer from 1 to 10."
	return ""

const EFFECTS := ["heal", "temporary_hp", "grant_condition", "remove_condition", "area_selection", "grant_source_benefits", "grant_damage_link", "grant_damage_response", "create_actor", "actor_projection", "suppress_item_magic", "bind_tether", "max_hp_source", "settle_death", "destroy_object", "weapon_attack", "push", "reaction_move", "end_spells", "ordinary_action", "stabilize", "corpse_action", "grant_ward", "full_heal", "teleport", "create_berries", "command", "grant_suggestion"]
const STEP_FIELDS := ["id", "type", "gate", "gate_step", "target", "shape", "radius", "size", "attack_type", "damage", "damage_type", "damage_components", "component_id", "scaling", "upcast", "save", "half_on_save", "save_context", "damage_scale_by_outcome", "damage_dice_policy", "damage_result_multiplier", "damage_reductions", "damage_bypasses", "recipient_exemption_choice", "effects", "incoming_negation", "incoming_negation_rule", "physical_requirements", "spatial_requirements"]
const STEP_TYPES := ["attack", "save", "damage", "effect"]
const STEP_GATES := ["always", "hit", "miss", "failed_save", "successful_save"]
const FIELDS := ["shape_shift", "containment_targeting", "object_mark", "requires_target_see_or_hear", "outlines_objects", "id", "name", "description", "execution", "level", "casting_time", "range", "range_kind", "range_by_character_level_feet", "target", "base_targets", "attack_type", "damage", "damage_type", "bonus_damage_creature_types", "bonus_damage_dice", "component_id", "scaling", "upcast", "save", "half_on_save", "save_exit_placement", "save_context", "damage_scale_by_outcome", "damage_dice_policy", "damage_result_multiplier", "damage_reductions", "damage_bypasses", "recipient_exemption_choice", "attack_unit_substitution", "requires_target_sight", "target_creature_types", "target_creature_type_exclusions", "target_sizes", "ignore_cover_on_save", "ignore_cover", "effects", "concentration", "duration", "duration_seconds", "repeat_save", "repeat_save_schedule", "repeat_save_interval_seconds", "repeat_save_stages", "repeat_save_dc_progression", "targets_objects", "ignites_objects", "area_radius", "cone_size", "end_on_target_damage", "end_on_any_damage", "end_on_party_damage", "source_end_rules", "components", "material", "material_component_item_id", "material_component_cost", "material_component_consumed", "consumed_material_item_id", "material_component_item_ids", "material_component_exact", "material_component_role", "required_weapon_kinds", "ritual", "rules_source", "rules_status", "rules_completeness", "school", "classes", "source", "trigger", "steps", "formula_inputs", "interruption_policy", "failure_policy", "empty_effect_policy", "cast_settlement", "cancellation_rule", "stopping_cost_policy", "incoming_negation_rule", "physical_requirements", "spatial_requirements", "zero_hp_aftermath", "end_aftermath", "attitude_toward_caster", "reaction_trigger", "effect_noise", "projectiles", "delayed_damage", "damage_type_options", "exploding_dice", "save_disadvantage_creature_types", "area_object_push", "leap_on_matching_dice", "save_advantage_if_fighting_target", "area_creature_choice", "save_auto_success_traits", "end_on_shake_action", "area_save_requires_sight", "duration_by_slot", "retarget", "damage_ability_bonus", "granted_action", "zone", "repeat_save_on_damage", "on_damage_repeat_save", "after_hit", "post_hit_cast", "save_advantage_sizes", "willing_target_skips_save", "repeat_save_out_of_sight", "end_at_zero_hp", "combat_castable", "combat_unavailable_reason", "allows_downed_target", "corpse_action", "target_must_have_zero_hp", "revival_window_seconds", "preserves_caster_invisibility", "requires_living_target", "requires_willing_party_target", "requires_unarmored_target", "requires_nonmagical_weapon_target", "bypasses_resilient_sphere", "destroys_resilient_sphere", "cast_targets_clear_on_cast", "area_target_limit", "target_selection_mode", "chain_targeting", "accepts_extra_targets", "requires_unoccupied_space", "choice_schema", "utility_effect", "grants_senses", "auto_fail_save_creature_types", "protected_creature_types", "dispels_darkness_in_area", "damage_type_choices", "damage_components", "area_point_count", "area_height_feet"] # Batch 065: reaction_trigger is validated by ReactionTriggers.spell_trigger_error.

static func damage_dice_policy_error(value: Variant) -> String:
	if not value is Dictionary or value.is_empty():
		return "Damage dice policy must be a nonempty object."
	for field in value:
		if field not in ["remove", "maximize", "sides", "apply_to_critical"]:
			return "Damage dice policy contains unsupported field '%s'." % str(field)
	for field in ["remove", "maximize"]:
		if value.has(field) and not _integer(value[field], 0, 20):
			return "Damage dice policy %s must be an integer from 0 through 20." % field
	if value.has("sides") and value["sides"] not in [4, 6, 8, 10, 12, 20]:
		return "Damage dice policy sides must be a supported die size."
	if value.has("apply_to_critical") and not value["apply_to_critical"] is bool:
		return "Damage dice policy apply_to_critical must be Boolean."
	if int(value.get("remove", 0)) == 0 and int(value.get("maximize", 0)) == 0:
		return "Damage dice policy must remove or maximize at least one die."
	return ""

static func damage_multiplier_error(value: Variant) -> String:
	if not value is Dictionary or value.is_empty():
		return "Damage result multiplier must be a nonempty object."
	for field in value:
		if field not in ["numerator", "denominator", "rounding", "exclude_critical"]:
			return "Damage result multiplier contains unsupported field '%s'." % str(field)
	if not _integer(value.get("numerator", null), 0, 20) or not _integer(value.get("denominator", 1), 1, 20) or str(value.get("rounding", "floor")) not in ["floor", "ceil", "nearest"]:
		return "Damage result multiplier requires an integer numerator, positive denominator and supported rounding."
	if value.has("exclude_critical") and not value["exclude_critical"] is bool:
		return "Damage result multiplier exclude_critical must be Boolean."
	return ""

static func healing_reroll_policy_error(value: Variant) -> String:
	if not value is Dictionary or value.is_empty(): return "Healing reroll policy must be a nonempty object."
	for field in value:
		if field not in ["count", "selection", "keep", "sides", "cost"]: return "Healing reroll policy contains unsupported field '%s'." % str(field)
	if not _integer(value.get("count", null), 1, 20): return "Healing reroll count must be an integer from 1 through 20."
	if str(value.get("selection", "lowest")) not in ["lowest", "highest"]: return "Healing reroll selection must be lowest or highest."
	if str(value.get("keep", "new")) not in ["new", "higher", "lower"]: return "Healing reroll keep must be new, higher or lower."
	if value.has("sides") and value["sides"] not in [4, 6, 8, 10, 12, 20]: return "Healing reroll sides must be a supported die size."
	if value.has("cost"):
		var cost: Variant = value["cost"]
		if not cost is Dictionary or cost.size() != 2 or not cost.has("source_instance_id") or not cost.has("amount") or not cost["source_instance_id"] is String or str(cost["source_instance_id"]).is_empty() or not _integer(cost["amount"], 1, 100):
			return "Healing reroll cost requires an exact source_instance_id and amount from 1 through 100."
	return ""

## Generic creature traits that make a save automatically succeed
## (e.g. creatures that don't sleep or are immune to Exhaustion vs. magical sleep).
## "fighting_caster_side": the target is an opposed initiative combatant of the
## caster (SpellSaveResolver.is_fighting_caster_side); needs the cast context.
const SAVE_AUTO_SUCCESS_TRAITS := ["magical_sleep_immunity", "fighting_caster_side"]

static func save_auto_success(spell: Dictionary, target, cast = null) -> bool:
	for trait_id in spell.get("save_auto_success_traits", []):
		if str(trait_id) == "magical_sleep_immunity" and CombatAction.is_immune_to_magical_sleep(target): return true
		if str(trait_id) == "fighting_caster_side" and cast != null and SpellSaveResolver.is_fighting_caster_side(cast, target): return true
	return false

const SOURCE_END_EVENTS := ["attack", "cast", "movement", "status", "equipment", "range", "damage"]
const SOURCE_END_RULE_FIELDS := ["event", "actor", "school", "spell_id", "action", "status", "equipment", "state", "paid_slot_level", "maximum_range_feet", "except_source_id", "damage_budget"]

static func save_context_error(value: Variant) -> String:
	if not value is Dictionary or value.size() != 3:
		return "save_context requires cause_id, purpose_id, and origin_effect_id."
	for field in ["cause_id", "purpose_id", "origin_effect_id"]:
		var token: Variant = value.get(field, null)
		if not token is String or not str(token).is_valid_identifier() or str(token) != str(token).to_lower():
			return "save_context.%s must be a lowercase identifier." % field
	return ""

## The condition a grant_condition effect applies: its fixed condition, or the
## cast's validated pick from condition_options ("" when no legal pick exists).
## A per-target pick in spell._chosen_conditions (keyed by target id) wins.
static func chosen_condition(effect: Dictionary, spell: Dictionary, target = null) -> String:
	if not effect.has("condition_options"): return str(effect.get("condition", ""))
	var pick := str(spell.get("_chosen_condition", ""))
	var target_id := str(target.character_id) if target is Character else (str(target.get("id", "")) if target is Dictionary else "")
	var per_target: Variant = spell.get("_chosen_conditions", {})
	if per_target is Dictionary and not target_id.is_empty() and per_target.has(target_id): pick = str(per_target[target_id])
	return pick if pick in effect["condition_options"] else ""

## Options asked once per affected creature (choice_per_target) instead of once per cast.
static func per_target_condition_choices(spell: Dictionary) -> Array:
	var out := []
	for effect in spell.get("effects", []):
		if effect is Dictionary and str(effect.get("type", "")) == "grant_condition" and bool(effect.get("choice_per_target", false)) and effect.get("condition_options") is Array:
			for option in effect["condition_options"]:
				if option not in out: out.append(option)
	return out

## Every caster-choosable condition authored on a spell's grant effects, in order.
static func condition_choices(spell: Dictionary) -> Array:
	var out := []
	for effect in spell.get("effects", []):
		if effect is Dictionary and str(effect.get("type", "")) in ["grant_condition", "remove_condition"] and effect.get("condition_options") is Array:
			for option in effect["condition_options"]:
				if option not in out: out.append(option)
	return out

## True when the cast's condition choice ends a condition (offer only ones the target has).
static func condition_choice_removes(spell: Dictionary) -> bool:
	return spell.get("effects", []).any(func(e): return e is Dictionary and str(e.get("type", "")) == "remove_condition" and e.get("condition_options") is Array)

static func uses(spell: Dictionary) -> bool:
	return spell.get("execution", "") == "shared"

static func _validate_single_effect(effect: Variant) -> String:
	if not effect is Dictionary or effect.get("type", "") not in EFFECTS:
		return "Unsupported shared effect operation."
	var kind := str(effect["type"])
	var allowed := ["type", "on_spell_hit", "on_failed_save", "rider_by_outcome", "when"]
	if effect.has("when") and not effect["when"] is Dictionary: return "Shared effect when must be a predicate object."
	if kind in ["heal", "temporary_hp"]:
		allowed.append_array(["value", "ability_bonus_from_caster", "dice_policy", "result_multiplier", "reroll_policy"])
		if kind == "temporary_hp":
			allowed.append("maximize_if_invocation")
			if effect.has("maximize_if_invocation") and (not effect["maximize_if_invocation"] is String or str(effect["maximize_if_invocation"]).is_empty()):
				return "temporary_hp maximize_if_invocation must be a nonempty string."
		if not _formula(effect.get("value")) and not effect.get("value") is Dictionary: return "Shared healing/temporary HP requires a valid value."
		if effect.has("ability_bonus_from_caster") and not effect["ability_bonus_from_caster"] is bool: return "ability_bonus_from_caster must be Boolean."
		if effect.has("dice_policy"):
			var dice_error := damage_dice_policy_error(effect["dice_policy"])
			if not dice_error.is_empty(): return dice_error
			if effect["dice_policy"].has("apply_to_critical"): return "Healing dice policies cannot declare apply_to_critical."
		if effect.has("reroll_policy"):
			if kind != "heal": return "Authored healing rerolls are supported only for heal effects."
			if effect.get("value") is Dictionary: return "Authored healing rerolls require a dice expression."
			var reroll_error := healing_reroll_policy_error(effect["reroll_policy"])
			if not reroll_error.is_empty(): return reroll_error
		if effect.has("result_multiplier"):
			var multiplier_error := damage_multiplier_error(effect["result_multiplier"])
			if not multiplier_error.is_empty(): return multiplier_error
			if effect["result_multiplier"].has("exclude_critical"): return "Healing result multipliers cannot declare exclude_critical."
	elif kind == "reaction_move":
		allowed.append_array(["avoid_danger", "provokes"])
		if effect.keys().any(func(key): return str(key) not in ["type", "on_failed_save", "avoid_danger", "provokes"]) or effect.get("on_failed_save") != true or not effect.get("avoid_danger") is bool or not effect.get("provokes") is bool:
			return "Shared reaction_move requires on_failed_save and explicit avoid_danger and provokes flags."
	elif kind == "push":
		# Forced movement away from the spell origin (SpellEffectApplication._apply_push), in hexes.
		allowed.append("distance")
		if not _integer(effect.get("distance"), 1, 24): return "Shared push requires an integer distance of 1..24 hexes."
	elif kind == "weapon_attack":
		allowed.append_array(["ability", "weapon", "damage_type_options", "extra_damage"])
		if str(effect.get("ability", "")) != "spellcasting": return "Shared weapon attacks currently support only the spellcasting ability."
		if str(effect.get("weapon", "")) != "equipped_proficient_material": return "Shared weapon attacks require weapon equipped_proficient_material."
		var type_options: Variant = effect.get("damage_type_options", ["weapon"])
		if not type_options is Array or type_options.is_empty() or not type_options.all(func(value): return value is String and not str(value).is_empty()) or "weapon" not in type_options: return "Shared weapon attack damage_type_options must be strings including weapon."
		if effect.has("extra_damage"):
			var extra: Variant = effect["extra_damage"]
			if not extra is Dictionary or str(extra.get("type", "")).is_empty() or not extra.get("by_character_level") is Dictionary or extra["by_character_level"].is_empty(): return "Shared weapon attack extra_damage needs type and by_character_level."
			for level_key in extra["by_character_level"]:
				if not str(level_key).is_valid_int() or not _formula(extra["by_character_level"][level_key]): return "Shared weapon attack extra_damage bands need integer levels and dice formulas."
	elif kind == "grant_source_benefits":
		if effect.size() != 2: return "Source benefit grants accept only type and benefits."
		allowed.append("benefits")
		var error := SourceBenefitRules.benefits_error(effect.get("benefits"))
		if not error.is_empty(): return error
	elif kind == "create_actor":
		for key in effect:
			if str(key) not in ["type", "template", "placement", "options", "count_choice", "mix", "material_targets", "end_aftermath"]: return "Created actor effects accept only type, template, options, count_choice, mix, material_targets, end_aftermath and placement."
		allowed.append_array(["template", "placement", "options", "count_choice", "mix", "material_targets", "end_aftermath"])
		if effect.has("end_aftermath"):
			var aftermath_error := SourceEndAftermathRules.validate(effect.end_aftermath)
			if not aftermath_error.is_empty(): return aftermath_error
		var options_error := CreatedActorRules.options_error(effect) # Batch 054: S-155.
		if not options_error.is_empty(): return options_error
		var material_error := MaterialTargetRules.error(effect) # Batch 059: S-155.
		if not material_error.is_empty(): return material_error
		var template_error := CreatedActorRules.template_error(effect.get("template"))
		if not template_error.is_empty(): return template_error
		if effect.has("placement"):
			var placement_error := PlacementRules.policy_error(effect.placement) # Batch 053: S-122.
			if not placement_error.is_empty(): return placement_error
	elif kind == "bind_tether":
		allowed.append_array(["condition", "range_hexes", "escape", "capacity", "rescue", "hp", "anchor"]) # S-168/169 object anchors reuse existing room records.
		var tether_error := TetherRules.effect_error(effect)
		if not tether_error.is_empty(): return tether_error
	elif kind == "suppress_item_magic":
		allowed.append_array(["properties", "mode"])
		var magic_error := MagicPropertyRules.effect_error(effect)
		if not magic_error.is_empty(): return magic_error
	elif kind == "actor_projection":
		allowed.append_array(["forms", "retain", "equipment"])
		var projection_error := ActorProjectionRules.effect_error(effect)
		if not projection_error.is_empty(): return projection_error
	elif kind == "max_hp_source":
		# Batch 071 (S-130/S-131): a cast-owned maximum-HP source on any creature target.
		if effect.size() != 2 or not effect.has("rule"): return "Maximum-HP source effects accept only type and rule."
		allowed.append("rule")
		var rule_error := MaxHpSourceRules.validate_rule(effect.get("rule"))
		if not rule_error.is_empty(): return rule_error
		if str(effect.rule.get("amount", "")) == "damage_dealt": return "Spell maximum-HP sources need a fixed amount."
	elif kind == "settle_death":
		# Batch 073 (S-119): explicit death/destruction without damage.
		if effect.size() != 2 or not effect.has("policy"): return "Explicit death effects accept only type and policy."
		allowed.append("policy")
		var death_error := ZeroHpAftermathRules.explicit_policy_error(effect.get("policy"))
		if not death_error.is_empty(): return death_error
	elif kind == "destroy_object":
		# Batch 081 (#45 follow-up): explicit object destruction, separate from creature death.
		if effect.size() != 2 or not effect.has("policy"): return "Object destruction effects accept only type and policy."
		allowed.append("policy")
		var object_error := ObjectDestructionRules.policy_error(effect.get("policy"))
		if not object_error.is_empty(): return object_error
	elif kind == "grant_damage_link":
		if effect.size() != 2: return "Damage link grants accept only type and policy."
		allowed.append("policy")
		var link_error := DamageLinkRules.link_error(effect.get("policy"))
		if not link_error.is_empty(): return link_error
	elif kind == "grant_damage_response":
		if effect.size() != 2: return "Damage response grants accept only type and policy."
		allowed.append("policy")
		var response_error := DamageResponseRules.policy_error(effect.get("policy"))
		if not response_error.is_empty(): return response_error
	elif kind == "ordinary_action":
		# The caster immediately takes Dash, Disengage or Dodge (no extra action spent).
		allowed.append("action")
		if str(effect.get("action", "")) not in ["dash", "disengage", "dodge"]: return "ordinary_action must be dash, disengage or dodge."
	elif kind == "end_spells":
		# Ends spell sources on the target: automatically up to the slot level,
		# otherwise with a spellcasting check against DC 10 + that spell's level.
		allowed.append_array(["check_above_slot", "areas"])
		if effect.has("check_above_slot") and not effect["check_above_slot"] is bool: return "end_spells check_above_slot must be a boolean."
		if effect.has("areas") and not effect["areas"] is bool: return "end_spells areas must be a boolean."
	elif kind == "stabilize":
		pass
	elif kind == "corpse_action":
		allowed.append("action")
		if str(effect.get("action", "")) not in ["revive", "preserve"]:
			return "corpse_action must be revive or preserve."
	elif kind == "grant_ward":
		allowed.append("ward")
		if str(effect.get("ward", "")) not in ["death_ward", "sanctuary", "heroism", "magic_weapon"]:
			return "grant_ward must be death_ward, sanctuary, heroism or magic_weapon."
	elif kind == "command":
		pass # The caster's one-word order comes from the cast (spell._command_choice).
	elif kind == "grant_suggestion":
		allowed.append_array(["max_words", "requires_charmed"])
		if effect.has("max_words") and not _integer(effect["max_words"], 1, 100):
			return "grant_suggestion max_words must be an integer from 1 to 100."
		if effect.has("requires_charmed") and not effect["requires_charmed"] is bool:
			return "grant_suggestion requires_charmed must be Boolean."
	elif kind == "create_berries":
		# Goodberry: the caster carries edible berries on this cast's record.
		allowed.append("count")
		if not _integer(effect.get("count", null), 1, 20): return "create_berries count must be 1-20."
	elif kind == "teleport":
		# Self teleport (Misty Step): resolved by SpellCastMovement before effects apply.
		allowed.append_array(["distance", "requires_sight"])
		var teleport_error := TravelPlacementRules.spell_error({"effects": [effect]})
		if not teleport_error.is_empty(): return teleport_error
	elif kind == "full_heal":
		allowed.append_array(["remove_conditions", "allow_stand_reaction"])
		if effect.has("remove_conditions"):
			var remove_list: Variant = effect["remove_conditions"]
			if not remove_list is Array or remove_list.any(func(c): return not c is String or str(c) not in CONDITIONS):
				return "full_heal remove_conditions must list supported conditions."
		if effect.has("allow_stand_reaction") and not effect["allow_stand_reaction"] is bool:
			return "full_heal allow_stand_reaction must be Boolean."
	elif kind in ["grant_condition", "remove_condition"]:
		# A caster-chosen condition (e.g. Blinded or Deafened) is authored as condition_options
		# instead of condition; the cast stores the pick in spell._chosen_condition.
		if effect.has("condition_options"):
			allowed.append("condition_options")
			var options: Variant = effect["condition_options"]
			if effect.has("condition") or not options is Array or options.size() < 2 or options.size() > 9: return "condition_options needs two to nine conditions and replaces condition."
			var seen_options := []
			for option in options:
				if not option is String or option in seen_options or option not in CONDITIONS or AMOUNT_CONDITIONS.has(option): return "condition_options entries must be distinct supported conditions without amounts."
				seen_options.append(option)
			# choice_per_target: area casts ask once per affected creature after the area resolves.
			if kind == "grant_condition" and effect.has("choice_per_target"):
				allowed.append("choice_per_target")
				if not effect["choice_per_target"] is bool: return "choice_per_target must be a boolean."
		else:
			allowed.append("condition")
			if effect.get("condition", "") not in CONDITIONS: return "Unsupported shared condition."
		if kind == "grant_condition" and effect.has("ac_bonus"):
			allowed.append("ac_bonus")
			if not effect["ac_bonus"] is int and not (effect["ac_bonus"] is float and effect["ac_bonus"] == floor(effect["ac_bonus"])) or absi(int(effect["ac_bonus"])) > 10: return "ac_bonus must be an integer from -10 to 10."
		if kind == "grant_condition" and effect.has("source_damage_rider"):
			allowed.append("source_damage_rider")
			var rider_error := source_damage_rider_error(effect["source_damage_rider"])
			if not rider_error.is_empty(): return rider_error
		if kind == "grant_condition" and effect.has("holder_weapon_damage_rider"):
			allowed.append("holder_weapon_damage_rider")
			var holder_error := source_damage_rider_error(effect["holder_weapon_damage_rider"])
			if not holder_error.is_empty(): return holder_error.replace("source_damage_rider", "holder_weapon_damage_rider")
			if str(effect["holder_weapon_damage_rider"].get("trigger", "")) != "attack_roll_hit": return "holder_weapon_damage_rider triggers on attack_roll_hit."
		if kind == "grant_condition" and effect.has("check_advantage_to_find"):
			allowed.append("check_advantage_to_find")
			var skills: Variant = effect["check_advantage_to_find"]
			if not skills is Array or skills.is_empty() or skills.any(func(s): return str(s) not in ["Perception", "Survival"]): return "check_advantage_to_find lists Perception and/or Survival."
		if kind == "grant_condition" and effect.has("action_cost_substitution"):
			allowed.append("action_cost_substitution")
			var sub: Variant = effect["action_cost_substitution"]
			if not sub is Dictionary or sub.keys().any(func(k): return str(k) not in ["actions", "cost"]) or not sub.get("actions") is Array or sub["actions"].is_empty() or sub["actions"].any(func(a): return str(a) not in OrdinaryActionRules.SUBSTITUTABLE_ACTIONS and str(a) != "attack") or str(sub.get("cost", "")) not in ["bonus_action", "reaction", "hasted_action"]: return "action_cost_substitution lists ordinary actions and a bonus_action, reaction or hasted_action cost."
		if kind == "grant_condition" and effect.has("on_end_conditions"):
			allowed.append("on_end_conditions")
			var on_end: Variant = effect["on_end_conditions"]
			if not on_end is Array or on_end.is_empty() or on_end.any(func(c): return str(c) not in CONDITIONS and str(c) not in ["speed_zero", "incapacitated"]): return "on_end_conditions lists conditions applied for one turn when the source ends."
		if kind == "grant_condition" and effect.has("turn_start_damage"):
			allowed.append("turn_start_damage")
			var tick_error := turn_start_damage_error(effect["turn_start_damage"])
			if not tick_error.is_empty(): return tick_error
		if kind == "grant_condition" and effect.has("escape_check"):
			allowed.append("escape_check")
			var esc: Variant = effect["escape_check"]
			if not esc is Dictionary or esc.keys().any(func(k): return str(k) not in ["ability", "skill"]) or str(esc.get("ability", "")) not in ["STR", "DEX", "INT"] or not esc.get("skill", "") is String: return "escape_check needs ability STR/DEX/INT and a skill."
		if kind == "grant_condition" and effect.has("observer_inspection"):
			allowed.append("observer_inspection")
			var insp_error := observer_inspection_error(effect["observer_inspection"])
			if not insp_error.is_empty(): return insp_error
		if kind == "grant_condition" and effect.has("target_only_perception"):
			allowed.append("target_only_perception")
			if not effect["target_only_perception"] is bool: return "target_only_perception must be a boolean."
		if kind == "grant_condition" and effect.has("drops_held_items"):
			allowed.append("drops_held_items")
			if not effect["drops_held_items"] is bool: return "drops_held_items must be a boolean."
		if kind == "grant_condition" and effect.has("turn_end_roll"):
			allowed.append("turn_end_roll")
			var roll: Variant = effect["turn_end_roll"]
			if not roll is Dictionary or roll.keys().any(func(k): return str(k) not in ["die", "min", "condition"]) or not _integer(roll.get("die"), 2, 20) or not _integer(roll.get("min"), 1, 20) or int(roll.get("min", 0)) > int(roll.get("die", 0)) or str(roll.get("condition", "")) not in CONDITIONS: return "turn_end_roll needs die, min and a supported condition."
		if kind == "grant_condition" and effect.has("remains_after_end"):
			allowed.append("remains_after_end")
			if not effect["remains_after_end"] is bool: return "remains_after_end must be a boolean."
		if kind == "grant_condition" and effect.has("decoys"):
			allowed.append("decoys")
			if not _integer(effect["decoys"], 1, 10): return "decoys must be an integer from 1 to 10."
		if kind == "grant_condition" and effect.has("caster_knows_location"):
			allowed.append("caster_knows_location")
			if not effect["caster_knows_location"] is bool: return "caster_knows_location must be a boolean."
		if kind == "grant_condition" and effect.has("expiry"):
			allowed.append("expiry")
			var expiry_error := condition_expiry_error(effect["expiry"])
			if not expiry_error.is_empty(): return expiry_error
		var amount_range: Array = AMOUNT_CONDITIONS.get(str(effect.get("condition", "")), [])
		if kind == "grant_condition" and not amount_range.is_empty():
			allowed.append("amount")
			if not _integer(effect.get("amount"), int(amount_range[0]), int(amount_range[1])): return "Shared %s requires an integer amount %d..%d." % [effect.condition, amount_range[0], amount_range[1]]
	else:
		allowed.append_array(["shape", "radius", "size"])
		if effect.get("shape", "") == "line":
			# A caster-originating line (e.g. a 100-foot bolt), or a placed line between two
			# chosen points (area_point_count 2, e.g. a wall): length in hexes, one hex wide.
			allowed.append("origin")
			if effect.has("origin") and effect.get("origin", "") != "self": return "Shared line areas originate from self or join two chosen points."
			if not _integer(effect.get("size"), 1, 40): return "Shared line areas require a length of 1..40 hexes."
		elif effect.get("shape", "") == "square":
			# A cube anchored on a point within range (its footprint in feet), not caster-adjacent.
			allowed.erase("size"); allowed.erase("radius"); allowed.append("size_feet")
			if not _integer(effect.get("size_feet"), 5, 60) or int(effect["size_feet"]) % 5 != 0: return "Shared square areas require size_feet 5..60 in 5-foot steps."
		elif effect.get("shape", "") not in ["sphere", "cone", "cube"]: return "Unsupported shared area shape."
		var geometry_key := "radius" if effect["shape"] == "sphere" else "size_feet" if effect["shape"] == "square" else "size"
		if not _integer(effect.get(geometry_key), 1, 100): return "Shared areas require the shape's radius/size in hexes."
	for key in effect:
		if key not in allowed: return "Unsupported field '%s' for shared %s." % [key, kind]
	for gate in ["on_spell_hit", "on_failed_save"]:
		if effect.has(gate) and not effect[gate] is bool: return "Shared effect gates must be Boolean."
	if effect.has("rider_by_outcome"):
		var map_error := validate_outcome_map(effect["rider_by_outcome"], ["hit", "miss"], "rider_by_outcome", true)
		if not map_error.is_empty():
			map_error = validate_outcome_map(effect["rider_by_outcome"], ["success", "failure"], "rider_by_outcome", true)
		if not map_error.is_empty(): return map_error
	return ""

static func validate_outcome_map(value: Variant, outcomes: Array, label: String, boolean_values: bool = false) -> String:
	if not value is Dictionary or value.size() != outcomes.size():
		return "%s must explicitly map every outcome: %s." % [label, str(outcomes)]
	for outcome in outcomes:
		if not value.has(outcome): return "%s is missing '%s'." % [label, outcome]
		var entry: Variant = value[outcome]
		if boolean_values:
			if not entry is bool: return "%s values must be Boolean." % label
		elif not ((entry is int or entry is float) and not entry is bool and is_finite(float(entry)) and float(entry) >= 0.0 and float(entry) <= 1.0):
			return "%s values must be finite scales from 0 through 1." % label
	for key in value:
		if not outcomes.has(str(key)): return "%s has unsupported outcome '%s'." % [label, str(key)]
	return ""

static func outcome_domain_for_delivery(attack: bool) -> Array:
	return ["hit", "miss"] if attack else ["success", "failure"]

static func _apply_authored_healing_rerolls(caster: Character, details: Dictionary, policy: Dictionary) -> Dictionary:
	var candidates: Array[Dictionary] = []
	var dice := Dice.selectable_dice(details)
	for index in dice.size():
		var die: Dictionary = dice[index]
		if not policy.has("sides") or int(die.get("sides", 0)) == int(policy["sides"]):
			candidates.append({"index": index, "value": int(die.get("value", 0))})
	var selection := str(policy.get("selection", "lowest"))
	candidates.sort_custom(func(left: Dictionary, right: Dictionary) -> bool:
		if int(left.value) == int(right.value): return int(left.index) < int(right.index)
		return int(left.value) < int(right.value) if selection == "lowest" else int(left.value) > int(right.value)
	)
	var selected: Array[int] = []
	for candidate in candidates.slice(0, mini(int(policy.get("count", 1)), candidates.size())):
		selected.append(int(candidate.index))
	if selected.is_empty(): return {"details": details, "receipt": {"selected": [], "rerolls": [], "paid": false}}
	var cost: Dictionary = policy.get("cost", {})
	var payment_receipt: Dictionary = {}
	if not cost.is_empty():
		var payment := ResourcePoolRules.spend(caster, str(cost.get("source_instance_id", "")), int(cost.get("amount", 0)))
		if not bool(payment.get("success", false)):
			return {"details": details, "receipt": {"selected": [], "rerolls": [], "paid": false, "payment_refused": true, "source_instance_id": str(cost.get("source_instance_id", "")), "cost_amount": int(cost.get("amount", 0)), "payment": payment.duplicate(true)}}
		payment_receipt = payment.duplicate(true)
	var rerolled := Dice.reroll_selected_dice(details, selected, int(policy.get("count", 1)), caster, str(policy.get("keep", "new")))
	if not bool(rerolled.get("success", false)):
		return {"details": details, "receipt": {"selected": [], "rerolls": [], "paid": not cost.is_empty(), "source_instance_id": str(cost.get("source_instance_id", "")), "cost_amount": int(cost.get("amount", 0)), "payment": payment_receipt}}
	return {"details": rerolled.details, "receipt": {"selected": selected, "rerolls": rerolled.get("rerolls", []), "paid": not cost.is_empty(), "source_instance_id": str(cost.get("source_instance_id", "")), "cost_amount": int(cost.get("amount", 0)), "payment": payment_receipt}}

static func authored_damage_scale(payload: Dictionary, outcome: String, default_scale: float) -> float:
	var mapping: Variant = payload.get("damage_scale_by_outcome", {})
	return float(mapping[outcome]) if mapping is Dictionary and mapping.has(outcome) else default_scale

static func record_damage_scale(result: Dictionary, payload: Dictionary, outcome: String, scale: float) -> void:
	if payload.has("damage_scale_by_outcome"):
		result["damage_scale_decision"] = {"outcome": outcome, "scale": scale, "source": "authored_map", "rounding": "floor_after_bonus_before_typed_settlement"}

static func _steps_error(spell: Dictionary) -> String:
	var raw_steps: Variant = spell.get("steps", [])
	if raw_steps is Array:
		for step in raw_steps:
			if not step is Dictionary:
				continue
			if step.has("damage_dice_policy"):
				var dice_error := damage_dice_policy_error(step["damage_dice_policy"])
				if not dice_error.is_empty(): return dice_error
			if step.has("damage_result_multiplier"):
				var multiplier_error := damage_multiplier_error(step["damage_result_multiplier"])
				if not multiplier_error.is_empty(): return multiplier_error
			if step.has("physical_requirements"):
				var phys_error := PhysicalFactsRules.physical_requirements_error(step["physical_requirements"])
				if not phys_error.is_empty(): return phys_error
			if step.has("spatial_requirements"):
				var space_error := PhysicalFactsRules.spatial_requirements_error(step["spatial_requirements"])
				if not space_error.is_empty(): return space_error
	var err := SharedStepExecutor.validate_steps(spell.get("steps", []), "spell")
	if not err.is_empty():
		return err
	var has_condition_grant := false
	for step in spell.get("steps", []):
		if step is Dictionary and step.has("effects") and step["effects"] is Array:
			for eff in step["effects"]:
				if eff is Dictionary and eff.get("type", "") == "grant_condition":
					has_condition_grant = true
	if has_condition_grant and not spell.has("duration_seconds"):
		return "Condition grants require duration_seconds."
	return ""

## Sides of the spell's base damage die ("3d8" -> 8), or 0 when the damage has no die.
static func damage_die_sides(spell: Dictionary) -> int:
	var found := RegEx.create_from_string("\\d*d(\\d+)").search(str(spell.get("damage", "")))
	return int(found.get_string(1)) if found != null else 0


static func content_error(spell: Dictionary) -> String:
	if spell.has("shape_shift") and not spell.shape_shift is bool: return "shape_shift must be a boolean."
	if spell.has("effect_noise"):
		var noise_error := CombatNoiseRules.error(spell.effect_noise)
		if not noise_error.is_empty(): return noise_error
		if spell.effect_noise.has("origin") and spell.effect_noise.origin not in ["caster", "target"]: return "Spell effect sound origin must be caster or target."
		if spell.effect_noise.get("origin", "caster") == "target" and str(spell.get("target", "single")) not in ["single", "single_ally"]: return "Target-origin spell sound needs one selected target."
		if spell.get("casting_time", "action") == "reaction": return "Reaction spell effect sound needs a supported completion host."
	var cover_error := CoverRules.exemption_error(spell)
	if not cover_error.is_empty(): return cover_error
	if spell.has("containment_targeting"):
		var containment_error := ContainmentRules.targeting_error(spell.containment_targeting)
		if not containment_error.is_empty(): return containment_error
	if has_effect(spell, "grant_source_benefits"):
		if spell.has("steps") or spell.has("repeat_save") or str(spell.get("target", "")) not in ["self", "single", "single_ally", "multi"] or spell.has("save") or spell.get("attack_type", "none") != "none" or spell.has("damage") or spell.get("effects", []).size() != 1:
			return "Source benefit carriers require a flat automatic cast with one grant effect."
	if has_effect(spell, "create_actor") or has_effect(spell, "actor_projection") or has_effect(spell, "suppress_item_magic"):
		if spell.has("steps") or spell.has("repeat_save") or spell.get("target", "") != "self" or spell.has("save") or spell.get("attack_type", "none") != "none" or spell.has("damage") or spell.get("effects", []).size() != 1:
			return "Source carriers require a flat automatic self-cast with one grant effect."
	if spell.get("execution", "") != "shared":
		return "Unknown spell execution; use 'shared' for ordinary JSON spells."
	for key in spell:
		if str(key) not in FIELDS and not str(key).begins_with("_"):
			return "Unsupported shared spell field '%s'." % str(key)
	var input_error := SpellFormulaInputs.content_error(spell)
	if not input_error.is_empty(): return input_error
	if spell.has("save_context"):
		var context_error := save_context_error(spell["save_context"])
		if not context_error.is_empty(): return context_error
	if str(spell.get("id", "")).is_empty() or str(spell.get("name", "")).is_empty():
		return "Shared spells require an id and name."
	if not _integer(spell.get("level"), 0, 9) or not _integer(spell.get("range"), 0, 1056):
		return "Shared spells require integer level (0-9) and range in hexes (0-1056, one mile)."
	if spell.has("source_end_rules"):
		var end_error := source_end_rules_error(spell.get("source_end_rules"))
		if not end_error.is_empty(): return end_error
	if spell.has("end_aftermath"):
		var aftermath_error := SourceEndAftermathRules.validate(spell["end_aftermath"])
		if not aftermath_error.is_empty(): return aftermath_error
	if spell.has("damage_dice_policy"):
		var dice_error := damage_dice_policy_error(spell["damage_dice_policy"])
		if not dice_error.is_empty(): return dice_error
	if spell.has("damage_result_multiplier"):
		var multiplier_error := damage_multiplier_error(spell["damage_result_multiplier"])
	if spell.get("casting_time", "action") not in ["action", "bonus_action", "reaction", "minute", "hour"] or (not str(spell.get("trigger", "")).is_empty() and not spell.has("after_hit") and not spell.has("post_hit_cast")):
		return "Shared spells support Action, Bonus Action, Reaction, minute or hour casts."
	if spell.get("casting_time", "action") == "reaction" and not spell.has("cancellation_rule") and not spell.has("stopping_cost_policy") and not spell.has("reaction_trigger"):
		return "Shared reaction spells require a cancellation_rule, stopping_cost_policy or reaction_trigger." # Batch 065: or a data-declared trigger.
	if spell.has("interruption_policy"):
		if not spell["interruption_policy"] is String: return "interruption_policy must be commit or refund."
		var p_err := CastInterruptionRules.settlement_policy_error(spell["interruption_policy"])
		if not p_err.is_empty(): return p_err
	if spell.has("failure_policy"):
		if not spell["failure_policy"] is String: return "failure_policy must be commit or refund."
		var p_err := CastInterruptionRules.settlement_policy_error(spell["failure_policy"])
		if not p_err.is_empty(): return p_err
	if spell.has("empty_effect_policy"):
		if not spell["empty_effect_policy"] is String: return "empty_effect_policy must be commit or refund."
		var p_err := CastInterruptionRules.settlement_policy_error(spell["empty_effect_policy"])
		if not p_err.is_empty(): return p_err
	if spell.has("cast_settlement"):
		var p_err := CastInterruptionRules.settlement_policy_error(spell["cast_settlement"])
		if not p_err.is_empty(): return p_err
	if spell.has("cancellation_rule"):
		var c_err := CastInterruptionRules.cancellation_rule_error(spell["cancellation_rule"])
		if not c_err.is_empty(): return c_err
	if spell.has("stopping_cost_policy"):
		var s_err := CastInterruptionRules.stopping_cost_policy_error(spell["stopping_cost_policy"])
		if not s_err.is_empty(): return s_err
	if spell.has("incoming_negation_rule"):
		var n_err := CastInterruptionRules.incoming_negation_rule_error(spell["incoming_negation_rule"])
		if not n_err.is_empty(): return n_err
	if spell.has("physical_requirements"):
		var phys_err := PhysicalFactsRules.physical_requirements_error(spell["physical_requirements"])
		if not phys_err.is_empty(): return phys_err
	if spell.has("spatial_requirements"):
		var space_err := PhysicalFactsRules.spatial_requirements_error(spell["spatial_requirements"])
		if not space_err.is_empty(): return space_err
	if spell.has("save_exit_placement"):
		var exit_error := SaveExitPlacementRules.policy_error(spell["save_exit_placement"])
		if not exit_error.is_empty(): return exit_error
		if spell.has("steps") or spell.get("target", "single") != "single" or not spell.has("save") or spell.get("attack_type", "none") != "none" or spell.has("targets_objects") or spell.has("repeat_save") or spell.has("repeat_save_schedule") or spell.has("repeat_save_stages") or spell.has("recipient_exemption_choice"):
			return "save_exit_placement currently supports only a flat single-target saving throw without repeat saves or recipient exemptions."
	if spell.has("attack_unit_substitution"):
		var substitution: Variant = spell["attack_unit_substitution"]
		if spell.get("casting_time", "action") != "action" or not substitution is Dictionary or substitution.size() != 1 or not _integer(substitution.get("units", null), 1, 2):
			return "attack_unit_substitution requires an Action spell and an object containing units 1 or 2."
	if spell.get("target", "single") not in ["single", "single_ally", "self", "multi", "area", "cone"]:
		return "Unsupported shared target selector."
	if spell.has("steps"):
		if spell.has("damage_reductions") or spell.has("damage_bypasses"):
			return "Ordered damage policies must be declared on their exact damage step."
		if spell.has("damage_scale_by_outcome"):
			return "Ordered damage outcome maps must belong to an attack or save step."
		if spell.has("recipient_exemption_choice"):
			return "Recipient exemption choices must be declared on a flat shared spell."
		var steps_err := _steps_error(spell)
		if not steps_err.is_empty():
			return steps_err
		var contains_save_step := false
		for step in spell.get("steps", []):
			if step is Dictionary and str(step.get("type", "")) == "save": contains_save_step = true
			if step is Dictionary and step.has("save_context"):
				if str(step.get("type", "")) != "save": return "save_context may only be declared on a save step."
				var step_context_error := save_context_error(step["save_context"])
				if not step_context_error.is_empty(): return step_context_error
		if spell.has("save_context") and not contains_save_step:
			return "Spell-level save_context requires at least one save step."
	else:
		if spell.has("save_context") and not spell.has("save"):
			return "save_context requires saving-throw delivery."
		if spell.get("attack_type", "none") not in ["none", "ranged_spell", "melee_spell"]:
			return "Unsupported shared attack delivery."
		if spell.has("save") and spell["save"] not in ABILITIES:
			return "Shared saving throws require an ability."
		if spell.has("save") and spell.get("attack_type", "none") != "none":
			return "Choose either attack or saving-throw delivery."
		if spell.has("recipient_exemption_choice"):
			var exemption: Variant = spell.get("recipient_exemption_choice")
			var context: Dictionary = spell.get("save_context", {})
			if not exemption is Dictionary or exemption.size() != 7 or not str(exemption.get("selection_id", "")).is_valid_identifier() or not _integer(exemption.get("selection_limit", null), 1, 20) or str(exemption.get("stage", "")) != "before_target_saves":
				return "recipient_exemption_choice requires an ID, bounded selection limit and before_target_saves stage."
			for field in exemption:
				if field not in ["selection_id", "selection_limit", "stage", "save_ability", "cause_id", "purpose_id", "origin_effect_id"]: return "recipient_exemption_choice contains an unsupported field."
			if not spell.has("save") or str(exemption.get("save_ability", "")).to_upper() != str(spell.get("save", "")).to_upper() or str(exemption.get("cause_id", "")) != str(context.get("cause_id", "")) or str(exemption.get("purpose_id", "")) != str(context.get("purpose_id", "")) or str(exemption.get("origin_effect_id", "")) != str(context.get("origin_effect_id", "")):
				return "recipient_exemption_choice eligibility must match the spell's exact saving-throw context."
		if spell.has("damage_scale_by_outcome"):
			if not spell.has("save") and spell.get("attack_type", "none") == "none": return "damage_scale_by_outcome requires attack or save delivery."
			if not spell.has("damage"): return "damage_scale_by_outcome requires a damage payload."
			var scale_error := validate_outcome_map(spell["damage_scale_by_outcome"], outcome_domain_for_delivery(spell.get("attack_type", "none") != "none"), "damage_scale_by_outcome")
			if not scale_error.is_empty(): return scale_error
		if spell.has("damage") and (not _formula(spell["damage"]) or spell.get("damage_type", "") not in DataLoader.VALID_DAMAGE_TYPES):
			return "Shared damage requires a valid formula and damage type."
		if spell.has("component_id") and (not spell["component_id"] is String or str(spell["component_id"]).is_empty()):
			return "Damage component_id must be a nonempty string."
		if spell.has("damage_reductions") or spell.has("damage_bypasses"):
			if not spell.has("damage"):
				return "Flat damage policies require a typed damage payload."
			var policy_ids: Array[String] = [str(spell.get("component_id", "%s:1" % str(spell.get("damage_type", ""))))]
			var damage_policy_error := SharedStepExecutor.validate_damage_policy(spell.get("damage_reductions", []), spell.get("damage_bypasses", []), policy_ids)
			if not damage_policy_error.is_empty(): return damage_policy_error
		if spell.get("attack_type", "none") != "none" and not spell.has("damage") and not spell.has("projectiles"):
			return "Shared attack spells require a damage payload."
	if spell.has("projectiles"):
		var projectile_error := SpellProjectileResolver.block_error(spell["projectiles"], int(spell.get("level", 0)))
		if not projectile_error.is_empty(): return projectile_error
		if spell.has("damage") or spell.has("steps") or spell.has("save") or spell.has("scaling") or spell.has("upcast") or not spell.get("effects", []).is_empty(): return "Projectile spells carry their damage, count and scaling inside projectiles."
		if str(spell.get("damage_type", "")).is_empty(): return "Projectile spells need a damage_type."
		var wants_attack := str(spell["projectiles"].get("delivery", "")) == "spell_attack"
		if wants_attack != (str(spell.get("attack_type", "none")) in ["ranged_spell", "melee_spell"]): return "Projectile delivery must match attack_type."
	if spell.has("delayed_damage"):
		var delayed_error := delayed_damage_error(spell)
		if not delayed_error.is_empty(): return delayed_error
	if spell.has("damage_type_options") or spell.has("exploding_dice"):
		var choice_error := damage_choice_error(spell)
		if not choice_error.is_empty(): return choice_error
	if spell.has("area_object_push"):
		var push: Variant = spell["area_object_push"]
		if str(spell.get("target", "single")) != "area" or not push is Dictionary or push.keys().any(func(k): return str(k) not in ["distance", "scope"]): return "area_object_push requires an area spell and only distance/scope fields."
		if not _integer(push.get("distance"), 1, 24) or str(push.get("scope", "")) != "unsecured": return "area_object_push requires scope unsecured and an integer distance of 1..24 hexes."
	if spell.has("leap_on_matching_dice"):
		var leap: Variant = spell["leap_on_matching_dice"]
		if str(spell.get("target", "single")) != "single" or str(spell.get("attack_type", "none")) not in ["ranged_spell", "melee_spell"] or damage_die_sides(spell) <= 0: return "leap_on_matching_dice requires a single-target spell attack with a damage die."
		if not leap is Dictionary or leap.keys().any(func(k): return str(k) not in ["range", "max_leaps"]): return "leap_on_matching_dice only allows range/max_leaps fields."
		if not _integer(leap.get("range"), 1, 60): return "leap_on_matching_dice range must be an integer of 1..60 hexes."
		var max_leaps: Variant = leap.get("max_leaps", "slot_level")
		if not (str(max_leaps) == "slot_level" and max_leaps is String) and not _integer(max_leaps, 1, 9): return "leap_on_matching_dice max_leaps must be slot_level or an integer of 1..9."
	if spell.has("protected_creature_types"):
		var protected: Variant = spell["protected_creature_types"]
		if not protected is Array or protected.is_empty() or protected.any(func(t): return not t is String or t not in CreatedActorRules.CREATURE_TYPES):
			return "protected_creature_types must be a nonempty list of known creature types."
	for type_key in ["save_disadvantage_creature_types", "auto_fail_save_creature_types"]:
		if not spell.has(type_key): continue
		var types: Variant = spell[type_key]
		if not spell.has("save") or not types is Array or types.is_empty(): return "%s requires a saving throw and a nonempty creature-type list." % type_key
		var seen_types := []
		for creature_type in types:
			if not creature_type is String or creature_type in seen_types or creature_type not in CreatedActorRules.CREATURE_TYPES: return "%s entries must be distinct known creature types." % type_key
			seen_types.append(creature_type)
	# These need dedicated handlers; a shared label must never enable a no-op.
	for key in ["damage_per_dart", "damage_per_ray", "summoned_creature", "condition_on_failed_save"]:
		if spell.has(key):
			return "Shared spells do not support '%s'; use a dedicated handler." % key
	if spell.has("save_auto_success_traits"):
		var traits: Variant = spell["save_auto_success_traits"]
		if not traits is Array or traits.is_empty() or not spell.has("save"): return "save_auto_success_traits requires a save and a nonempty trait list."
		for trait_id in traits:
			if str(trait_id) not in SAVE_AUTO_SUCCESS_TRAITS: return "Unsupported save auto-success trait '%s'." % str(trait_id)
	if (spell.get("area_creature_choice", false) is bool and spell.get("area_creature_choice", false) or spell.get("area_save_requires_sight", false) is bool and spell.get("area_save_requires_sight", false)) and str(spell.get("target", "")) != "area": return "Area creature choice and area sight gates require an area spell."
	for key in ["dispels_darkness_in_area", "concentration", "half_on_save", "requires_target_sight", "requires_target_see_or_hear", "outlines_objects", "targets_objects", "ignites_objects", "end_on_target_damage", "end_on_any_damage", "end_on_party_damage", "ritual", "material_component_consumed", "material_component_exact", "ignore_cover_on_save", "save_advantage_if_fighting_target", "area_creature_choice", "end_on_shake_action", "area_save_requires_sight", "damage_ability_bonus", "willing_target_skips_save", "repeat_save_out_of_sight", "end_at_zero_hp", "combat_castable", "allows_downed_target", "target_must_have_zero_hp", "preserves_caster_invisibility", "requires_living_target", "requires_willing_party_target", "requires_unarmored_target", "requires_nonmagical_weapon_target", "bypasses_resilient_sphere", "destroys_resilient_sphere", "cast_targets_clear_on_cast", "chain_targeting", "accepts_extra_targets"]:
		if spell.has(key) and not spell[key] is bool:
			return "Shared '%s' must be Boolean." % key
	if spell.has("corpse_action") and str(spell["corpse_action"]) not in ["revive", "preserve"]:
		return "Shared corpse_action must be revive or preserve."
	if spell.has("revival_window_seconds") and not _integer(spell["revival_window_seconds"], 1, 8640000):
		return "Shared revival_window_seconds must be 1-8640000."
	if spell.has("area_target_limit") and not _integer(spell["area_target_limit"], 1, 100):
		return "Shared area_target_limit must be 1-100."
	if spell.has("damage_type_choices") and (not spell.damage_type_choices is Array or spell.damage_type_choices.is_empty() or spell.damage_type_choices.any(func(t): return str(t) not in DataLoader.VALID_DAMAGE_TYPES)):
		return "damage_type_choices must list known damage types."
	if spell.has("choice_schema") and not spell["choice_schema"] is Dictionary:
		return "Shared choice_schema must be an object."
	if spell.has("attitude_toward_caster") and str(spell["attitude_toward_caster"]) not in KnowledgeRules.ATTITUDES:
		return "Shared attitude_toward_caster must be friendly, indifferent or hostile."
	if spell.has("utility_effect"):
		var util_err := utility_effect_error(spell["utility_effect"])
		if not util_err.is_empty(): return util_err
	# -1: lasts until its repeat save ends it (Power Word Stun).
	if spell.has("duration_seconds") and not _integer(spell["duration_seconds"], 1, 8640000) and not (spell.has("repeat_save") and _integer(spell["duration_seconds"], -1, -1)):
		return "Shared duration_seconds must be 1-8640000, or -1 with a repeat save."
	var retarget_rule_error := retarget_error(spell)
	if not retarget_rule_error.is_empty(): return retarget_rule_error
	var granted_rule_error := SpellGrantedActions.rule_error(spell)
	if not granted_rule_error.is_empty(): return granted_rule_error
	var mark_error := ObjectMarkRules.error(spell)
	if not mark_error.is_empty(): return mark_error
	var zone_rule_error := SharedZones.zone_error(spell)
	if not zone_rule_error.is_empty(): return zone_rule_error
	var after_hit_rule_error := after_hit_error(spell)
	if not after_hit_rule_error.is_empty(): return after_hit_rule_error
	var post_hit_rule_error := post_hit_cast_error(spell)
	if not post_hit_rule_error.is_empty(): return post_hit_rule_error
	var bonus_dmg_error := bonus_damage_error(spell)
	if not bonus_dmg_error.is_empty(): return bonus_dmg_error
	if spell.has("repeat_save_on_damage") and (not spell.has("repeat_save") or not spell["repeat_save_on_damage"] is Dictionary or spell["repeat_save_on_damage"].keys().any(func(k): return str(k) != "advantage") or not spell["repeat_save_on_damage"].get("advantage", false) is bool):
		return "repeat_save_on_damage needs a repeat_save and accepts only advantage (Boolean)."
	if spell.has("on_damage_repeat_save"):
		var odrs_err := SpellEffects.on_damage_repeat_save_error(spell["on_damage_repeat_save"])
		if not odrs_err.is_empty(): return odrs_err
	if bool(spell.get("repeat_save_out_of_sight", false)) and not spell.has("repeat_save"):
		return "repeat_save_out_of_sight needs a repeat_save."
	if spell.has("save_advantage_sizes") and (not spell.has("save") or not spell["save_advantage_sizes"] is Array or spell["save_advantage_sizes"].is_empty() or spell["save_advantage_sizes"].any(func(s): return str(s) not in ["tiny", "small", "medium", "large", "huge", "gargantuan"])):
		return "save_advantage_sizes needs a save and a list of creature sizes."
	if spell.has("duration_by_slot"):
		var slot_error := duration_by_slot_error(spell)
		if not slot_error.is_empty(): return slot_error
	if spell.has("repeat_save") and spell["repeat_save"] not in ABILITIES:
		return "Shared repeat_save requires an ability."
	if spell.has("repeat_save_schedule") and str(spell["repeat_save_schedule"]) not in ["target_turn_end", "elapsed_seconds"]:
		return "repeat_save_schedule must be target_turn_end or elapsed_seconds."
	if spell.has("repeat_save_schedule") and not spell.has("repeat_save"):
		return "Repeat-save schedules require a repeat_save ability."
	if spell.has("repeat_save_schedule") and str(spell["repeat_save_schedule"]) == "elapsed_seconds" and not _integer(spell.get("repeat_save_interval_seconds", null), 1, 86400):
		return "Elapsed repeat saves require a 1-86400 second interval."
	if spell.has("repeat_save_interval_seconds") and (not spell.has("repeat_save_schedule") or str(spell.get("repeat_save_schedule", "")) != "elapsed_seconds" or not _integer(spell["repeat_save_interval_seconds"], 1, 86400)):
		return "repeat_save_interval_seconds requires an elapsed_seconds schedule."
	if spell.has("repeat_save_stages"):
		var stages_error := repeat_save_stages_error(spell["repeat_save_stages"])
		if not stages_error.is_empty(): return stages_error
		if not spell.has("repeat_save"): return "Repeat-save stages require a repeat_save ability."
		var initial_condition := ""
		for effect in spell.get("effects", []):
			if effect is Dictionary and str(effect.get("type", "")) == "grant_condition":
				initial_condition = str(effect.get("condition", ""))
				break
		if initial_condition.is_empty() or initial_condition != str(spell["repeat_save_stages"][0].get("condition", "")):
			return "The first repeat-save stage must match the spell's granted condition."
	if spell.has("repeat_save_dc_progression"):
		var progression: Variant = spell["repeat_save_dc_progression"]
		if not progression is Dictionary or progression.is_empty(): return "repeat_save_dc_progression must be a nonempty object."
		for key in progression:
			if key not in ["increase_on", "amount", "maximum", "reset_on_success"]: return "Unsupported repeat-save DC progression field '%s'." % str(key)
		if str(progression.get("increase_on", "")) not in ["attempt", "failure"] or not _integer(progression.get("amount", null), 1, 20) or not _integer(progression.get("maximum", null), 0, 100) or progression.get("reset_on_success", null) is not bool:
			return "repeat_save_dc_progression requires increase_on, amount, maximum and reset_on_success."
		if not spell.has("repeat_save"): return "Repeat-save DC progression requires a repeat_save ability."
	if not spell.get("effects", []) is Array or not spell.get("upcast", {}) is Dictionary or not spell.get("scaling", {}) is Dictionary:
		return "Shared effects must be an array; upcast and scaling must be objects."
	for threshold in spell.get("scaling", {}):
		if int(spell["level"]) != 0 or not str(threshold).is_valid_int() or int(threshold) < 1 or int(threshold) > 20 or not _formula(spell["scaling"][threshold]):
			return "Invalid shared damage scaling."
	for key in spell.get("upcast", {}):
		if key in ["damage_per_level", "healing_dice_per_level"]:
			if not spell["upcast"][key] is String or not _dice_formula(spell["upcast"][key]): return "Shared upcast dice must be a plain dice expression."
		elif key in ["starting_level", "levels_per_increment", "additional_targets_per_level", "temporary_hp_per_level", "healing_per_level", "area_radius_increase"]:
			if not _integer(spell["upcast"][key], 0, 100): return "Invalid shared upcast amount."
		elif key == "bonus_by_slot_level":
			var bonus_map: Variant = spell["upcast"][key]
			if not bonus_map is Dictionary or bonus_map.is_empty(): return "Invalid shared upcast bonus_by_slot_level."
			for slot_key in bonus_map:
				if not str(slot_key).is_valid_int() or not _integer(bonus_map[slot_key], 0, 10): return "Invalid shared upcast bonus_by_slot_level entry."
		else:
			return "Unsupported shared upcast operation '%s'." % key
	var upcast: Dictionary = spell.get("upcast", {})
	if (upcast.has("damage_per_level") or not spell.get("scaling", {}).is_empty()) and not spell.has("damage") and not spell.has("damage_components") and not spell.has("steps"):
		return "Damage scaling requires a damage payload."
	if spell.has("damage_components"):
		# One save or attack, several typed damage rolls (each may carry its own upcast).
		var components: Variant = spell.damage_components
		if spell.has("damage") or not components is Array or components.is_empty() or components.size() > 4: return "damage_components lists 1-4 typed rolls and replaces damage."
		for component in components:
			if not component is Dictionary or component.keys().any(func(k): return str(k) not in ["damage", "damage_type", "upcast", "label", "id"]): return "Each damage component has damage, damage_type and an optional upcast."
			if not _formula(component.get("damage", null)) or str(component.get("damage_type", "")) not in DataLoader.VALID_DAMAGE_TYPES: return "Each damage component needs a dice formula and a known damage type."
			if component.has("upcast") and (not component.upcast is Dictionary or (component.upcast.has("damage_per_level") and not _dice_formula(str(component.upcast.damage_per_level)))): return "A damage component upcast needs a damage_per_level die."
	if spell.has("area_point_count"):
		# Several area centers chosen at once; a creature in more than one is affected once.
		var line_shape: bool = spell.get("effects", []).any(func(e): return e is Dictionary and str(e.get("type", "")) == "area_selection" and str(e.get("shape", "")) == "line" and not e.has("origin"))
		if str(spell.get("target", "")) != "area" or not _integer(spell.area_point_count, 2, 4) or (line_shape and int(spell.area_point_count) != 2): return "area_point_count is 2-4 area centers (exactly 2 for a line)."
	if spell.has("area_height_feet") and not _integer(spell.area_height_feet, 1, 1000): return "area_height_feet must be 1-1000."
	if spell.get("effects", []).any(func(e): return e is Dictionary and str(e.get("type", "")) == "area_selection" and str(e.get("shape", "")) == "line" and not e.has("origin")) and int(spell.get("area_point_count", 1)) != 2:
		return "A placed line joins exactly two chosen points (area_point_count 2)."
	if (upcast.has("healing_per_level") or upcast.has("healing_dice_per_level")) and not has_effect(spell, "heal"):
		return "Healing upcasts require a healing payload."
	if upcast.has("temporary_hp_per_level") and not has_effect(spell, "temporary_hp"):
		return "Temporary HP upcasts require a Temporary HP payload."
	if upcast.has("healing_per_level") and upcast.has("healing_dice_per_level"):
		return "Choose fixed or dice healing upcasts, not both."
	if (upcast.has("healing_per_level") or upcast.has("healing_dice_per_level") or upcast.has("temporary_hp_per_level")) and int(upcast.get("levels_per_increment", 1)) != 1:
		return "Healing and Temporary HP upcasts increment every slot level."
	if spell.has("base_targets") and not _integer(spell["base_targets"], 1, 100):
		return "Shared base_targets must be 1-100."
	for key in ["area_radius", "cone_size"]:
		if spell.has(key) and not _integer(spell[key], 1, 100): return "Shared geometry must use positive hex counts."
	for key in ["target_creature_types", "target_creature_type_exclusions", "target_sizes", "components"]:
		if spell.has(key) and (not spell[key] is Array or not spell[key].all(func(value): return value is String)):
			return "Shared '%s' must be an array of strings." % key
	var has_payload: bool = spell.has("projectiles") or spell.has("damage") or spell.has("damage_components") or spell.has("steps") or spell.has("cancellation_rule") or spell.has("stopping_cost_policy") or spell.has("incoming_negation_rule") or spell.has("physical_requirements") or spell.has("spatial_requirements") or spell.has("utility_effect") or (str(spell.get("empty_effect_policy", "")) in ["commit", "refund"])
	var timed := false
	var areas := 0
	var reaction_moves := 0
	for effect in spell.get("effects", []):
		if effect is Dictionary and effect.has("when"): return "Shared effect predicates must be inside ordered steps."
		if effect is Dictionary and effect.get("value") is Dictionary: return "Shared formula objects must be inside ordered steps."
		var eff_err := _validate_single_effect(effect)
		if not eff_err.is_empty(): return eff_err
		if effect is Dictionary and effect.has("rider_by_outcome"):
			if spell.has("steps"): return "Ordered rider outcome maps must belong to an attack or save step."
			if not spell.has("save") and spell.get("attack_type", "none") == "none": return "rider_by_outcome requires attack or save delivery."
			var domain := outcome_domain_for_delivery(spell.get("attack_type", "none") != "none")
			var rider_error := validate_outcome_map(effect["rider_by_outcome"], domain, "rider_by_outcome", true)
			if not rider_error.is_empty(): return rider_error
		var kind := str(effect.get("type", ""))
		if kind == "reaction_move":
			reaction_moves += 1
			if reaction_moves > 1 or not spell.has("save") or spell.has("steps") or spell.get("target", "single") not in ["single", "single_ally", "single_enemy"]:
				return "Shared reaction_move requires one flat save effect on a creature target."
		if kind == "bind_tether":
			if (str(effect.get("anchor", "character")) != "object" and not bool(spell.get("concentration", false))) or spell.get("target", "single") not in ["single", "single_enemy", "single_ally"]: return "Character tethers require concentration; object tethers need an individual creature target."
			if int(spell.get("base_targets", 1)) > int(effect.get("capacity", 1)): return "Tether base_targets exceeds its capacity."
		if kind in ["grant_condition", "grant_source_benefits", "grant_damage_link", "grant_damage_response", "create_actor", "actor_projection", "suppress_item_magic", "bind_tether", "max_hp_source", "grant_ward"]: timed = true
		elif kind == "area_selection": areas += 1
		has_payload = has_payload or kind != "area_selection"
		if bool(effect.get("on_spell_hit", false)) and spell.get("attack_type", "none") == "none" and not spell.has("steps"): return "on_spell_hit requires attack delivery."
		if bool(effect.get("on_failed_save", false)) and not spell.has("save") and not spell.has("steps"): return "on_failed_save requires save delivery."
	# A granted_action spell may only establish Concentration; its action carries the payload.
	if not has_payload and not spell.has("granted_action") and not spell.has("zone") and not spell.has("object_mark"): return "Shared spells require an executable payload."
	if areas > 1 or (areas > 0 and spell.get("target", "single") not in ["area", "cone"]):
		return "Shared area geometry requires one area/cone selector."
	if spell.get("target", "single") in ["area", "cone"] and not has_effect(spell, "area_selection"):
		return "Shared area spells require an area_selection effect."
	# Ordered steps can grant the timed condition too (Power Word Stun's HP branch).
	for step in spell.get("steps", []):
		if step is Dictionary and step.get("effects", []) is Array:
			for step_effect in step.get("effects", []):
				if step_effect is Dictionary and str(step_effect.get("type", "")) in ["grant_condition", "grant_source_benefits", "max_hp_source", "grant_ward"]: timed = true
	if timed and not spell.has("duration_seconds"): return "Condition grants require duration_seconds."
	# A granted_action or timed utility_effect spell may concentrate to maintain its ongoing utility.
	var timed_utility := spell.has("utility_effect") and spell.has("duration_seconds")
	if ((bool(spell.get("concentration", false)) and not spell.has("granted_action") and not spell.has("zone") and not timed_utility) or spell.has("repeat_save")) and not timed: return "Concentration/repeat saves require a timed condition grant."
	return ""

const UTILITY_EFFECT_KINDS := ["sensory_cantrip", "servant", "thought_probe", "floating_disk"]

static func utility_effect_error(value: Variant) -> String:
	if not value is Dictionary or value.is_empty():
		return "utility_effect must be a nonempty object."
	for key in value:
		if str(key) not in ["kind", "modes", "social_advantage_skills", "range_feet", "min_intelligence", "deep_probe_save", "servant_stats", "disk_stats", "forecast"]:
			return "Unsupported utility_effect field '%s'." % str(key)
	if str(value.get("kind", "")) not in UTILITY_EFFECT_KINDS:
		return "utility_effect kind must be one of %s." % ", ".join(UTILITY_EFFECT_KINDS)
	if value.has("modes"):
		var modes: Variant = value["modes"]
		if not modes is Array or modes.is_empty() or modes.any(func(m): return not m is String or str(m).strip_edges().is_empty()):
			return "utility_effect modes must be a nonempty list of strings."
	if value.has("social_advantage_skills"):
		var skills: Variant = value["social_advantage_skills"]
		if not skills is Array or skills.is_empty() or skills.any(func(s): return not s is String or str(s) not in DataLoader.VALID_SKILLS):
			return "utility_effect social_advantage_skills must list valid skills."
	if value.has("range_feet") and not _integer(value["range_feet"], 5, 1000):
		return "utility_effect range_feet must be an integer from 5 to 1000."
	if value.has("min_intelligence") and not _integer(value["min_intelligence"], 1, 30):
		return "utility_effect min_intelligence must be an integer from 1 to 30."
	if value.has("deep_probe_save") and str(value["deep_probe_save"]) not in ABILITIES:
		return "utility_effect deep_probe_save must be a valid ability."
	if value.has("servant_stats"):
		var stats: Variant = value["servant_stats"]
		if not stats is Dictionary or stats.is_empty():
			return "utility_effect servant_stats must be a nonempty object."
		for skey in stats:
			if str(skey) not in ["ac", "hp", "strength", "max_range_feet", "can_attack"]:
				return "Unsupported servant_stats field '%s'." % str(skey)
		if stats.has("ac") and not _integer(stats["ac"], 1, 30): return "servant_stats ac must be 1..30."
		if stats.has("hp") and not _integer(stats["hp"], 1, 100): return "servant_stats hp must be 1..100."
		if stats.has("strength") and not _integer(stats["strength"], 1, 30): return "servant_stats strength must be 1..30."
		if stats.has("max_range_feet") and not _integer(stats["max_range_feet"], 5, 1000): return "servant_stats max_range_feet must be 5..1000."
		if stats.has("can_attack") and not stats["can_attack"] is bool: return "servant_stats can_attack must be Boolean."
	if value.has("disk_stats"):
		var disk_err := FloatingDiskRules.stats_error(value["disk_stats"])
		if not disk_err.is_empty(): return disk_err
	if str(value.get("kind", "")) == "floating_disk" and not value.has("disk_stats"):
		return "floating_disk utility_effect requires disk_stats."
	if value.has("forecast"):
		var fc: Variant = value["forecast"]
		if not fc is Dictionary or fc.is_empty(): return "utility_effect forecast must be a nonempty object."
		for fkey in fc:
			if str(fkey) not in ["mode", "hours"]: return "Unsupported utility_effect forecast field '%s'." % str(fkey)
		if fc.has("mode") and (not fc["mode"] is String or str(fc["mode"]).strip_edges().is_empty()): return "utility_effect forecast mode must be a nonempty string."
		if fc.has("hours") and not _integer(fc["hours"], 1, 168): return "utility_effect forecast hours must be 1..168."
	return ""

## Higher-slot duration tiers: [{min_slot, duration_seconds (-1 = until dispelled), concentration}],
## ascending min_slot above the spell's level. The highest tier at or below the slot applies.
## A source-owned damage rider rides on the granted condition's source record:
## only the record's caster adds it, and only while the condition is held.
## `attack_roll_hit` adds it to that caster's attack-roll hits (weapon or spell)
## even if the hit's own damage was stopped; `damage` adds it whenever that
## caster's attack or spell damages the target.
const DAMAGE_RIDER_TRIGGERS := ["attack_roll_hit", "damage"]

## Batch 008: damage the holder takes at the start of each of its turns while it
## holds the source's condition, scaled per slot level above the spell's; an
## optional save after the damage ends the source on a success (Searing Smite).
static func turn_start_damage_error(tick: Variant) -> String:
	if not tick is Dictionary or tick.keys().any(func(k): return str(k) not in ["damage", "damage_type", "per_level", "then_save", "anchor_range_feet"]): return "turn_start_damage accepts damage, damage_type, per_level, then_save and anchor_range_feet."
	if not _dice_formula(str(tick.get("damage", ""))) or str(tick.get("damage_type", "")) not in CreatedActorRules.DAMAGE_TYPES: return "turn_start_damage needs a dice formula and a known damage type."
	if tick.has("per_level") and not _dice_formula(str(tick.per_level)): return "turn_start_damage per_level must be a dice formula."
	if tick.has("then_save") and str(tick.then_save) not in ABILITIES: return "turn_start_damage then_save must be an ability."
	if tick.has("anchor_range_feet") and (not _integer(tick.anchor_range_feet, 5, 120) or int(tick.anchor_range_feet) % 5 != 0): return "turn_start_damage anchor_range_feet must be 5..120 in 5-foot steps."
	return ""


static func observer_inspection_error(insp: Variant) -> String:
	if not insp is Dictionary or insp.keys().any(func(k): return str(k) not in ["ability", "skill", "physical_reveals", "dismissible"]): return "observer_inspection accepts ability, skill, physical_reveals and dismissible."
	if str(insp.get("ability", "")) not in ["INT", "WIS"] or not insp.get("skill", "") is String or str(insp.get("skill", "")).strip_edges().is_empty(): return "observer_inspection needs ability INT/WIS and a non-empty skill."
	if insp.has("physical_reveals") and not insp["physical_reveals"] is bool: return "observer_inspection physical_reveals must be a boolean."
	if insp.has("dismissible") and not insp["dismissible"] is bool: return "observer_inspection dismissible must be a boolean."
	return ""

## Batch 008 / CXM-15: `after_hit` / `post_hit_cast` makes a Bonus Action spell
## castable only right after its caster hits a creature with a qualifying attack:
## "melee_or_unarmed", "weapon", or "pact_weapon". The hit's target receives the payload.
const AFTER_HIT_KINDS := ["melee_or_unarmed", "weapon", "pact_weapon"]
const POST_HIT_SLOT_POOLS := ["any", "pact"]

static func post_hit_rule(spell: Dictionary) -> Dictionary:
	if spell.has("post_hit_cast") and spell["post_hit_cast"] is Dictionary:
		return spell["post_hit_cast"]
	if spell.has("after_hit") and spell["after_hit"] is Dictionary:
		return spell["after_hit"]
	return {}

static func is_post_hit_cast(spell: Dictionary) -> bool:
	return not post_hit_rule(spell).is_empty()

static func after_hit_error(spell: Dictionary) -> String:
	if not spell.has("after_hit"): return ""
	var rule: Variant = spell["after_hit"]
	if not rule is Dictionary or rule.keys().any(func(k): return str(k) not in ["attack", "slot_pool", "joins_hit"]) or str(rule.get("attack", "")) not in AFTER_HIT_KINDS: return "after_hit needs attack melee_or_unarmed, weapon or pact_weapon."
	if rule.has("slot_pool") and str(rule["slot_pool"]) not in POST_HIT_SLOT_POOLS: return "after_hit slot_pool must be any or pact."
	if rule.has("joins_hit") and not rule["joins_hit"] is bool: return "after_hit joins_hit must be Boolean."
	if str(spell.get("casting_time", "")) != "bonus_action" or str(spell.get("target", "")) != "single": return "after_hit spells are single-target Bonus Action casts."
	if spell.has("steps") or spell.has("projectiles") or str(spell.get("attack_type", "none")) != "none": return "after_hit spells resolve a flat damage/save payload."
	return ""

static func post_hit_cast_error(spell: Dictionary) -> String:
	if not spell.has("post_hit_cast"): return ""
	var rule: Variant = spell["post_hit_cast"]
	if not rule is Dictionary or rule.keys().any(func(k): return str(k) not in ["attack", "slot_pool", "joins_hit"]) or str(rule.get("attack", "")) not in AFTER_HIT_KINDS:
		return "post_hit_cast needs attack melee_or_unarmed, weapon or pact_weapon."
	if rule.has("slot_pool") and str(rule["slot_pool"]) not in POST_HIT_SLOT_POOLS:
		return "post_hit_cast slot_pool must be any or pact."
	if rule.has("joins_hit") and not rule["joins_hit"] is bool:
		return "post_hit_cast joins_hit must be Boolean."
	if str(spell.get("casting_time", "")) != "bonus_action" or str(spell.get("target", "")) != "single":
		return "post_hit_cast spells are single-target Bonus Action casts."
	if spell.has("steps") or spell.has("projectiles") or str(spell.get("attack_type", "none")) != "none":
		return "post_hit_cast spells resolve a flat damage/save payload."
	return ""

static func bonus_damage_error(spell: Dictionary) -> String:
	if not spell.has("bonus_damage_creature_types") and not spell.has("bonus_damage_dice"):
		return ""
	if not spell.has("damage"):
		return "bonus_damage_creature_types requires a damage payload."
	var types: Variant = spell.get("bonus_damage_creature_types", [])
	if not types is Array or types.is_empty():
		return "bonus_damage_creature_types must be a nonempty array of creature types."
	for creature_type in types:
		if not creature_type is String or str(creature_type) not in CreatedActorRules.CREATURE_TYPES:
			return "bonus_damage_creature_types entries must be known creature types."
	var bonus_dice: Variant = spell.get("bonus_damage_dice", 1)
	if not _integer(bonus_dice, 1, 10) and not (bonus_dice is String and _dice_formula(str(bonus_dice))):
		return "bonus_damage_dice must be an integer 1..10 or a dice formula."
	return ""

static func doubled_dice_formula(formula: String) -> String:
	var pattern := RegEx.create_from_string("(\\d+)[dD](\\d+)")
	var out := formula
	var matches := pattern.search_all(formula)
	for i in range(matches.size() - 1, -1, -1):
		var m := matches[i]
		var replacement := "%dd%s" % [int(m.get_string(1)) * 2, m.get_string(2)]
		out = out.substr(0, m.get_start()) + replacement + out.substr(m.get_end())
	return out

static func _simplify_same_die_formula(formula: String) -> String:
	var compact := formula.replace(" ", "")
	var parts := compact.split("+", false)
	if parts.size() <= 1:
		return compact
	var total_dice := 0
	var sides := ""
	var pattern := RegEx.create_from_string("^(\\d+)[dD](\\d+)$")
	for part in parts:
		var m := pattern.search(part)
		if m == null:
			return formula
		if sides.is_empty():
			sides = m.get_string(2)
		elif sides != m.get_string(2):
			return formula
		total_dice += int(m.get_string(1))
	return "%dd%s" % [total_dice, sides] if total_dice > 0 and not sides.is_empty() else formula

static func post_hit_damage_formula(caster: Character, target, spell: Dictionary, slot_level: int, critical: bool = false) -> String:
	var formula := SpellDamageRolls.spell_damage_formula(caster, spell, slot_level)
	var bonus_types: Array = spell.get("bonus_damage_creature_types", [])
	if not bonus_types.is_empty() and target != null:
		var creature_type: String = target.get_creature_type() if target is Character else (str(target.get("creature_type", "")) if target is Dictionary else "")
		if creature_type.to_lower() in bonus_types:
			var bonus_spec: Variant = spell.get("bonus_damage_dice", 1)
			if bonus_spec is String and _dice_formula(str(bonus_spec)):
				formula += " + " + str(bonus_spec)
			else:
				var sides := damage_die_sides(spell)
				var extra_count := int(bonus_spec)
				if sides > 0 and extra_count > 0:
					formula += " + %dd%d" % [extra_count, sides]
	formula = _simplify_same_die_formula(formula)
	if critical:
		formula = doubled_dice_formula(formula)
	return formula

static func source_damage_rider_error(rider: Variant) -> String:
	if not rider is Dictionary: return "source_damage_rider must be an object."
	for key in rider:
		if str(key) not in ["dice", "damage_type", "label", "trigger"]: return "source_damage_rider accepts only dice, damage_type, label and trigger."
	if not _dice_formula(str(rider.get("dice", ""))): return "source_damage_rider needs a dice formula."
	if str(rider.get("damage_type", "")) not in CreatedActorRules.DAMAGE_TYPES: return "source_damage_rider needs a known damage type."
	if str(rider.get("trigger", "")) not in DAMAGE_RIDER_TRIGGERS: return "source_damage_rider trigger must be attack_roll_hit or damage."
	return ""

## `retarget`: once the marked creature drops to 0 HP, the caster may spend the
## declared action cost to move this source to a new creature it can see within
## the spell's range, keeping the same Concentration.
static func retarget_error(spell: Dictionary) -> String:
	if not spell.has("retarget"): return ""
	var rule: Variant = spell["retarget"]
	if not rule is Dictionary or rule.keys().any(func(k): return str(k) not in ["when", "action_cost"]): return "retarget accepts only when and action_cost."
	if str(rule.get("when", "")) != "target_at_zero_hp": return "retarget when must be target_at_zero_hp."
	if str(rule.get("action_cost", "")) not in ["bonus_action", "action", "magic_action"]: return "retarget action_cost must be bonus_action, action or magic_action."
	if not bool(spell.get("concentration", false)) or str(spell.get("target", "")) != "single": return "retarget needs a single-target Concentration spell."
	return ""

static func duration_by_slot_error(spell: Dictionary) -> String:
	var tiers: Variant = spell.get("duration_by_slot")
	if not tiers is Array or tiers.is_empty() or tiers.size() > 9: return "duration_by_slot requires one through nine tiers."
	var previous := int(spell.get("level", 0))
	for tier in tiers:
		if not tier is Dictionary: return "Each duration_by_slot tier must be an object."
		for field in tier:
			if str(field) not in ["min_slot", "duration_seconds", "concentration"]: return "Unsupported duration_by_slot field '%s'." % str(field)
		if not _integer(tier.get("min_slot", null), previous + 1, 9): return "duration_by_slot min_slot must ascend above the spell level, up to 9."
		previous = int(tier["min_slot"])
		var seconds: Variant = tier.get("duration_seconds", null)
		if not ((seconds is int or seconds is float) and float(seconds) == floor(float(seconds)) and (int(seconds) == -1 or (int(seconds) >= 1 and int(seconds) <= 172800))): return "duration_by_slot duration_seconds must be -1 or 1-172800."
		if not tier.get("concentration", null) is bool: return "duration_by_slot concentration must be Boolean."
	return ""

## The tier for a slot level, or {} when the base duration applies.
static func duration_tier_for_slot(spell: Dictionary, slot_level: int) -> Dictionary:
	var chosen: Dictionary = {}
	for tier in spell.get("duration_by_slot", []):
		if tier is Dictionary and slot_level >= int(tier.get("min_slot", 99)): chosen = tier
	return chosen

## Applies a slot tier to a new source record (direct CombatAction.resolve_spell callers).
static func apply_slot_duration_to_record(record: Dictionary, spell: Dictionary, slot_level: int) -> void:
	if record.is_empty(): return
	record["duration_slot_level"] = slot_level
	var tier := duration_tier_for_slot(spell, slot_level)
	if tier.is_empty(): return
	record["concentration"] = bool(tier["concentration"])
	if int(tier["duration_seconds"]) == -1:
		record["remaining_seconds"] = -1
		record["until_dispelled"] = true
	else:
		record["remaining_seconds"] = int(tier["duration_seconds"])
		record.erase("until_dispelled")

## Applies a slot tier to a per-cast spell copy (duration, concentration, until-dispelled flag).
static func apply_slot_duration(spell: Dictionary, slot_level: int) -> Dictionary:
	spell["_duration_slot_level"] = slot_level
	var tier := duration_tier_for_slot(spell, slot_level)
	if tier.is_empty(): return tier
	spell["concentration"] = bool(tier["concentration"])
	var seconds := int(tier["duration_seconds"])
	if seconds == -1:
		spell["_until_dispelled"] = true
		spell["duration_seconds"] = 86400 # Placeholder for timers; the record carries until_dispelled.
	else:
		spell["duration_seconds"] = seconds
	spell["_duration_tier_min_slot"] = int(tier["min_slot"])
	return tier


static func repeat_save_stages_error(value: Variant) -> String:
	if not value is Array or value.is_empty() or value.size() > 8:
		return "Repeat-save stages require one through eight stage records."
	for stage in value:
		if not stage is Dictionary or stage.is_empty(): return "Each repeat-save stage must be an object."
		for field in stage:
			if str(field) not in ["condition", "successes_required", "minimum_margin", "on_failure", "on_success", "reset_successes_on_failure", "final"]: return "Unsupported repeat-save stage field '%s'." % str(field)
		# A final stage asks for no further saves; it lasts until the source ends.
		if stage.has("final") and (not stage["final"] is bool or (bool(stage["final"]) and (stage.has("successes_required") or stage.has("on_failure") or stage.has("on_success") or stage.has("minimum_margin")))): return "A final repeat-save stage declares only its condition."
		if bool(stage.get("final", false)):
			if str(stage.get("condition", "")) not in CONDITIONS: return "Repeat-save stage requires a supported condition."
			continue
		if str(stage.get("on_success", "advance")) not in ["advance", "end"]: return "Repeat-save stage on_success must be advance or end."
		if str(stage.get("condition", "")) not in CONDITIONS or not _integer(stage.get("successes_required", null), 1, 20) or not _integer(stage.get("minimum_margin", 0), 0, 100) or str(stage.get("on_failure", "stay")) not in ["stay", "advance", "end"] or (stage.has("reset_successes_on_failure") and not stage["reset_successes_on_failure"] is bool):
			return "Repeat-save stage requires a supported condition, success count, margin and failure route."
	return ""

static func source_end_rules_error(value: Variant) -> String:
	if not value is Array or value.size() > 16: return "source_end_rules must be an array of at most 16 rules."
	var damage_budget_count := 0
	for rule in value:
		if not rule is Dictionary or str(rule.get("event", "")) not in SOURCE_END_EVENTS: return "Each source end rule requires a supported event."
		for field in rule:
			if str(field) not in SOURCE_END_RULE_FIELDS: return "Source end rule contains an unsupported field."
		if str(rule.get("actor", "any")) not in ["any", "caster", "recipient"]: return "Source end rule actor must be any, caster or recipient."
		for field in ["school", "spell_id", "action", "status", "equipment", "state", "except_source_id"]:
			if rule.has(field) and (not rule[field] is String or str(rule[field]).is_empty()): return "Source end rule '%s' must be a non-empty string." % field
		if rule.has("paid_slot_level") and not _integer(rule["paid_slot_level"], 0, 9): return "Source end rule paid_slot_level must be 0-9."
		if rule.has("maximum_range_feet") and not _integer(rule["maximum_range_feet"], 0, 10000): return "Source end rule maximum_range_feet must be 0-10000."
		if rule.has("damage_budget"):
			damage_budget_count += 1
			if damage_budget_count > 1 or not _integer(rule["damage_budget"], 1, 2000000): return "A source may declare one positive integer damage_budget."
			if rule.size() != 2: return "damage_budget rules support only event and damage_budget."
		if rule.has("except_source_id") and (str(rule.get("event", "")) != "damage" or (str(rule["except_source_id"]) != "this_source" and not str(rule["except_source_id"]).begins_with("spell:"))): return "except_source_id is a damage-only exact source exception."
		if (rule.has("school") or rule.has("spell_id") or rule.has("paid_slot_level")) and str(rule.get("event", "")) != "cast": return "School, spell_id and paid_slot_level filters require a cast event."
		if rule.has("action") and str(rule.get("event", "")) != "attack": return "The action filter requires an attack event."
		if rule.has("status") and str(rule.get("event", "")) != "status": return "The status filter requires a status event."
		if (rule.has("equipment") or rule.has("state")) and str(rule.get("event", "")) != "equipment": return "Equipment and state filters require an equipment event."
		if rule.has("maximum_range_feet") and str(rule.get("event", "")) != "range": return "maximum_range_feet requires a range event."
		if rule.has("damage_budget") and str(rule.get("event", "")) != "damage": return "damage_budget requires a damage event."
	return ""


## A prevention bypass may cross the spell-level Resilient Sphere gate only
## for an ordered shared spell whose steps do nothing beyond typed damage.
## Component settlement still applies prevention to every unselected component.
static func allows_damage_prevention_bypass(spell: Dictionary) -> bool:
	if not uses(spell):
		return false
	var top_effects: Variant = spell.get("effects", [])
	if not top_effects is Array or not top_effects.is_empty():
		return false
	for key in ["damage", "damage_type", "attack_type", "save", "half_on_save", "concentration", "duration", "repeat_save", "recipient_exemption_choice"]:
		if spell.has(key):
			return false
	var steps: Variant = spell.get("steps", [])
	if not steps is Array or steps.is_empty():
		return false
	var has_prevention_bypass := false
	for step_variant in steps:
		if not step_variant is Dictionary:
			return false
		var step: Dictionary = step_variant
		if str(step.get("type", "")) not in ["save", "attack", "damage"]:
			return false
		var components: Variant = step.get("damage_components", [])
		if not components is Array or components.is_empty() or step.has("effects"):
			return false
		for key in step:
			if str(key) not in ["id", "type", "gate", "gate_step", "save", "attack_type", "half_on_save", "damage_components", "damage_reductions", "damage_bypasses"]:
				return false
		for bypass in step.get("damage_bypasses", []):
			if bypass is Dictionary and "prevention" in bypass.get("layers", []):
				has_prevention_bypass = true
	return has_prevention_bypass

## Actor-only reductions must already be available before the cast pays.
## Settlement still evaluates live values after any pending roll choice.
static func damage_policy_availability_error(spell: Dictionary, caster: Character) -> String:
	if not uses(spell): return ""
	var payloads: Array = [spell]
	payloads.append_array(spell.get("steps", []))
	for payload in payloads:
		for reduction in payload.get("damage_reductions", []):
			var amount: Variant = reduction.get("amount", 0)
			if amount is Dictionary and not SharedStepExecutor.evaluate_actor_formula(amount, caster).get("success", false):
				return "The authored damage reduction formula is unavailable."
	return ""


static func _integer(value: Variant, minimum: int, maximum: int) -> bool:
	return (value is int or value is float) and is_finite(float(value)) and float(value) == floor(float(value)) and float(value) >= minimum and float(value) <= maximum

static func _formula(value: Variant) -> bool:
	if value is int or value is float: return _integer(value, 0, 999)
	if not value is String: return false
	var expression := RegEx.new()
	expression.compile("^([0-9]{1,3}|[1-9][0-9]?d(4|6|8|10|12|20))([+][0-9]{1,3})?$")
	return expression.search(str(value).replace(" ", "")) != null

static func _dice_formula(value: String) -> bool:
	var expression := RegEx.new()
	expression.compile("^[1-9][0-9]?d(4|6|8|10|12|20)$")
	return expression.search(value.replace(" ", "")) != null

## Generic weapon-attack payload (for example a cantrip that swings the
## material-component weapon with the caster's spellcasting ability).
static func weapon_attack_effect(spell: Dictionary) -> Dictionary:
	if not uses(spell): return {}
	for effect in spell.get("effects", []):
		if effect is Dictionary and str(effect.get("type", "")) == "weapon_attack": return effect
	return {}


static func weapon_attack_extra_formula(effect: Dictionary, character_level: int) -> String:
	var bands: Dictionary = effect.get("extra_damage", {}).get("by_character_level", {})
	var best_level := -1
	var formula := ""
	for level_key in bands:
		var threshold := int(str(level_key))
		if character_level >= threshold and threshold > best_level:
			best_level = threshold
			formula = str(bands[level_key])
	return formula


static func has_effect(spell: Dictionary, kind: String) -> bool:
	if not uses(spell): return false
	var effects: Variant = spell.get("effects", [])
	if effects is Array and effects.any(func(effect): return effect is Dictionary and effect.get("type", "") == kind):
		return true
	var steps: Variant = spell.get("steps", [])
	if not steps is Array: return false
	for step in steps:
		if step is Dictionary and step.get("effects", []) is Array and step.get("effects", []).any(func(effect): return effect is Dictionary and effect.get("type", "") == kind):
			return true
	return false

static func manages(spell: Dictionary) -> bool:
	return (SpellEffects.damage_budget_cap(spell) > 0 or has_effect(spell, "grant_condition") or has_effect(spell, "grant_ward") or has_effect(spell, "grant_source_benefits") or has_effect(spell, "grant_damage_link") or has_effect(spell, "grant_damage_response") or has_effect(spell, "create_actor") or has_effect(spell, "actor_projection") or has_effect(spell, "suppress_item_magic") or has_effect(spell, "bind_tether") or has_effect(spell, "max_hp_source")) and content_error(spell).is_empty()

static func _create_step_cast(cast: SpellResolutionContext, target, step_spell: Dictionary) -> SpellResolutionContext:
	var step_cast := SpellResolutionContext.new()
	step_cast.caster = cast.caster
	step_cast.target = target
	step_cast.spell = step_spell
	step_cast.decisions = cast.decisions
	step_cast.spatial_host = cast.spatial_host
	step_cast.observers = cast.observers
	step_cast.slot_level = cast.slot_level
	step_cast.distance_feet = cast.distance_feet
	step_cast.effect_cast = cast.effect_cast
	# A step attack is a new resolver context for its target, but it is still
	# part of the exact parent cast/action and must retain those canonical IDs.
	step_cast.invocation_id = cast.invocation_id
	step_cast.spell_definition_id = cast.spell_definition_id
	step_cast.action_id = cast.action_id
	step_cast.action_invocation_id = cast.action_invocation_id
	step_cast.parent_source_id = cast.parent_source_id
	step_cast.item_definition_id = cast.item_definition_id
	step_cast.item_instance_id = cast.item_instance_id
	step_cast.item_copy_validated = cast.item_copy_validated
	step_cast.source_definition_id = cast.source_definition_id
	step_cast.source_instance_id = cast.source_instance_id
	step_cast.source_owner_id = cast.source_owner_id
	step_cast.originating_step_id = str(step_spell.get("_origin_effect_id", ""))
	step_cast.incoming_slot_spent = cast.incoming_slot_spent
	step_cast.incoming_slot_key = cast.incoming_slot_key
	step_cast.incoming_slot_pool_id = cast.incoming_slot_pool_id
	step_cast.has_damage_payload = step_spell.has("damage") or not step_spell.get("damage_components", []).is_empty()
	return step_cast

static func _resolve_steps(cast: SpellResolutionContext, start_step_index: int = 0, prior_state: Dictionary = {}) -> Dictionary:
	return SharedStepExecutor.execute_spell(cast, start_step_index, prior_state)


static func resume_pending_steps(caster: Character, target, settled_result: Dictionary, decisions: Dictionary, ordered_cont: Dictionary) -> Dictionary:
	return SharedStepExecutor.resume_spell_steps(caster, target, settled_result, decisions, ordered_cont)

static func resume_pending_occurrence(caster: Character, target, settled_result: Dictionary, decisions: Dictionary, ordered_cont: Dictionary, settlement: Dictionary = {}) -> Dictionary:
	return SharedStepExecutor.resume_spell_steps_occurrence(caster, target, settled_result, decisions, ordered_cont, settlement)

static func resolve(cast: SpellResolutionContext) -> Dictionary:
	if bool(cast.spell.get("requires_living_target", false)):
		var target_is_alive: bool = cast.target.is_alive if cast.target is Character else (bool(cast.target.get("is_alive", false)) if cast.target is Dictionary else false)
		if not target_is_alive:
			return {"success": false, "message": "%s requires a living creature target." % str(cast.spell.get("name", "This spell"))}
	if cast.spell.has("steps"):
		return _resolve_steps(cast)
	cast.has_damage_payload = cast.spell.has("damage") or not cast.spell.get("damage_components", []).is_empty()
	var result: Dictionary
	var fallback_policy := {}
	if cast.spell.get("effects", []).size() == 1 and not cast.has_damage_payload and not cast.spell.has("save") and cast.spell.get("attack_type", "none") == "none":
		for effect in cast.spell.get("effects", []):
			if effect is Dictionary and effect.get("type", "") == "settle_death" and ZeroHpAftermathRules.fallback_applies(cast.target, effect.policy):
				fallback_policy = effect.policy
				break
	if not fallback_policy.is_empty():
		# A declared damage fallback is an ordinary spell damage occurrence. This
		# retains optional zero-HP choices, damage links, history and typed receipts.
		var fallback: Dictionary = fallback_policy.fallback
		var roll := SpellDamageRolls._roll_spell_damage(cast.caster, str(fallback.damage), 1, cast.decisions)
		var fallback_result := {"success": true, "hit": true, "damage": 0, "effect_cast": cast.effect_cast, "message": str(cast.spell["name"]) + " resolves.", "settle_death": {"applied": false, "fallback": true, "damage_pipeline": true, "policy_id": str(fallback_policy.id), "rolled": int(roll.get("final_total", 0)), "damage_type": str(fallback.damage_type)}}
		result = SpellDamageRolls._finish_spell_damage(cast.caster, cast.target, roll, 0, 1.0, str(fallback.damage_type), cast.decisions, fallback_result, 1, [], cast.spell.get("damage_reductions", []), cast.spell.get("damage_bypasses", []))
	elif cast.spell.has("save"):
		result = SpellSaveResolver.resolve(cast)
	elif cast.spell.get("attack_type", "none") != "none":
		result = SpellAttackResolver.resolve(cast)
	elif cast.has_damage_payload:
		var is_post_hit := is_post_hit_cast(cast.spell)
		var join_crit := is_post_hit and bool(cast.decisions.get("post_hit_critical", false)) and bool(post_hit_rule(cast.spell).get("joins_hit", true))
		var formula := post_hit_damage_formula(cast.caster, cast.target, cast.spell, cast.slot_level, join_crit) if (is_post_hit or cast.spell.has("bonus_damage_creature_types")) else SpellDamageRolls.spell_damage_formula(cast.caster, cast.spell, cast.slot_level)
		var roll := SpellDamageRolls._roll_spell_damage(cast.caster, formula, 1, cast.decisions, cast.spell.get("damage_dice_policy", {}))
		cast.decisions["damage_result_multiplier"] = cast.spell.get("damage_result_multiplier", {})
		cast.decisions["_shared_component_id"] = str(cast.spell.get("component_id", "%s:1" % str(cast.spell["damage_type"])))
		result = SpellDamageRolls._finish_spell_damage(cast.caster, cast.target, roll, CombatAction.spell_damage_bonus(cast.caster, cast.spell), 1.0, str(cast.spell["damage_type"]), cast.decisions, {"success": true, "hit": true, "damage_formula": formula, "damage_type": str(cast.spell["damage_type"]), "effect_cast": cast.effect_cast, "message": "%s deals {damage} %s damage." % [cast.spell["name"], cast.spell["damage_type"]]}, 1, [], cast.spell.get("damage_reductions", []), cast.spell.get("damage_bypasses", []))
		result["damage_formula"] = formula
		result["damage_type"] = str(cast.spell["damage_type"])
	else:
		result = {"success": true, "hit": true, "damage": 0, "effect_cast": cast.effect_cast, "message": str(cast.spell["name"]) + " resolves."}
	result["slot_level"] = cast.slot_level
	result["effect_cast"] = cast.effect_cast
	result["_incoming_slot_spent"] = cast.incoming_slot_spent
	result["_cast_turn"] = cast.spatial_host == null or cast.spatial_host.ready_release_token.is_empty()
	return apply(cast.caster, cast.target, cast.spell, result, cast.spatial_host, cast.decisions)

static func prior_avoided_spell_effects(target, step_results: Array, gate_ref: Variant = null) -> bool:
	var last := step_results.size() - 1
	if gate_ref is int: last = mini(last, int(gate_ref))
	elif gate_ref is String:
		for index in step_results.size():
			if str(step_results[index].get("step_id", "")) == gate_ref:
				last = index
				break
	for index in range(last, -1, -1):
		var prior: Dictionary = step_results[index]
		if str(prior.get("type", "")) not in ["attack", "save"]: continue
		for outcome in prior.get("target_outcomes", []):
			if is_same(outcome.get("target"), target) and not bool(outcome.get("skipped", false)):
				return bool(outcome.get("result", {}).get("suppress_avoided_spell_effects", false))
	return false

static func apply_custom_effects(caster: Character, target, effects: Array, result: Dictionary, slot_level: int, step_results: Array = [], adapter: Object = null, spell: Dictionary = {}, host: SpellCastContext = null, decisions: Dictionary = {}) -> Dictionary:
	if bool(result.get("suppress_avoided_spell_effects", false)): return result
	if not result.has("attack_roll") and not result.has("save_total") and prior_avoided_spell_effects(target, step_results, result.get("_effect_gate_step", null)): return result
	var incoming_slot_spent := bool(result.get("_incoming_slot_spent", false))
	var cast_turn := bool(result.get("_cast_turn", true))
	if adapter != null:
		var context = adapter.get("cast")
		if context != null:
			if spell.is_empty(): spell = context.spell
			if host == null: host = context.spatial_host
			decisions = context.decisions
			incoming_slot_spent = bool(context.incoming_slot_spent)
			if host != null and not host.ready_release_token.is_empty():
				cast_turn = false
	elif host != null:
		if not result.has("_incoming_slot_spent"):
			incoming_slot_spent = host.incoming_slot_spent
		if not host.ready_release_token.is_empty():
			cast_turn = false
	var effect_source := str(result.get("effect_cast", {}).get("source_id", decisions.get("damage_source_instance_id", "")))
	# The final hit may have ended this source before its persistent grants run.
	if SpellEffects.damage_budget_cap(spell) > 0 and not caster.spell_effects.has(effect_source): return result
	var messages: Array[String] = []
	var target_name: String = target.character_name if target is Character else str(target.get("name", "Target"))
	var outcome := ("hit" if bool(result.get("hit", false)) else "miss") if result.has("hit") else (("success" if bool(result.get("saved", false)) else "failure") if result.has("saved") else "")
	if effects.any(func(effect): return effect is Dictionary and effect.has("rider_by_outcome")):
		for effect in effects:
			if effect is Dictionary and effect.has("rider_by_outcome") and (outcome.is_empty() or not effect["rider_by_outcome"].has(outcome)):
				return {"success": false, "refused": true, "error": "Authored rider outcome is unavailable."}
	for effect in effects:
		if not effect is Dictionary: continue
		if effect.has("rider_by_outcome"):
			var eligible := bool(effect["rider_by_outcome"][outcome])
			var rider_decisions: Array = result.get("rider_decisions", [])
			rider_decisions.append({"effect": str(effect.get("type", "")), "outcome": outcome, "eligible": eligible, "source": "authored_map"})
			result["rider_decisions"] = rider_decisions
			if not eligible: continue
		if bool(effect.get("on_spell_hit", false)) and not result.get("hit", false): continue
		if bool(effect.get("on_failed_save", false)) and result.get("saved", true): continue
		if effect.has("when") and (adapter == null or not SharedStepExecutor.evaluate_predicate(effect["when"], adapter, target, step_results)): continue
		match str(effect.get("type", "")):
			"heal", "temporary_hp":
				var formula_value = effect.get("value", "0")
				# JSON decodes integral numbers as floats; the dice parser expects
				# integer text rather than e.g. "5.0" for an accepted fixed value.
				var formula := str(int(formula_value)) if formula_value is int or formula_value is float else str(formula_value) if not formula_value is Dictionary else ""
				var amount := 0
				if formula_value is Dictionary:
					var evaluated := SharedStepExecutor.evaluate_formula(formula_value, adapter, target, step_results)
					if not result.has("formula_reads"): result["formula_reads"] = []
					result["formula_reads"].append({"formula":formula_value.duplicate(true), "receipt":evaluated.duplicate(true)})
					if not evaluated.get("success", false): continue
					amount = int(evaluated["value"])
				else:
					var rolled := Dice.parse_dice_details(formula, {}, caster, effect.get("dice_policy", {}))
					amount = int(rolled.get("final_total", 0))
					if effect.has("reroll_policy"):
						var reroll_result := {"details": rolled, "receipt": {"selected": [], "rerolls": [], "paid": false}}
						if CombatAction.has_condition(target, "beacon_of_hope"):
							reroll_result["receipt"]["skipped_reason"] = "beacon_maximizes_healing"
						else:
							reroll_result = _apply_authored_healing_rerolls(caster, rolled, effect["reroll_policy"])
						rolled = reroll_result.get("details", rolled)
						amount = int(rolled.get("final_total", amount))
						var reroll_receipts: Array = result.get("healing_rerolls", [])
						reroll_receipts.append(reroll_result.get("receipt", {}).duplicate(true))
						result["healing_rerolls"] = reroll_receipts
					if effect["type"] == "heal":
						amount = SpellEffects.maximize_healing(target, amount, Dice.maximum_dice_string(formula, {}, effect.get("dice_policy", {})))
					elif effect["type"] == "temporary_hp" and effect.has("maximize_if_invocation") and caster != null and WarlockRules.has_invocation(caster, str(effect["maximize_if_invocation"])):
						amount = Dice.maximum_dice_string(formula, {}, effect.get("dice_policy", {}))
				if bool(effect.get("ability_bonus_from_caster", false)): amount += caster.ability_scores.get_ability_modifier(SpellPermissionRules.selected_ability(spell, caster.get_spellcasting_ability()))
				if effect.has("result_multiplier"):
					var multiplier: Dictionary = effect["result_multiplier"]
					var adjusted := Dice.apply_damage_multiplier(amount, int(multiplier.get("numerator", 1)), int(multiplier.get("denominator", 1)), str(multiplier.get("rounding", "floor")))
					if not adjusted.get("success", false): continue
					amount = int(adjusted.value)
				amount = maxi(0, amount)
				if effect["type"] == "temporary_hp":
					if target is Character:
						target.temp_hp = maxi(target.temp_hp, amount)
						result["temporary_hp"] = target.temp_hp
					else:
						target["temp_hp"] = maxi(int(target.get("temp_hp", 0)), amount)
						result["temporary_hp"] = int(target.get("temp_hp", 0))
					messages.append("%s gains %d Temporary Hit Points." % [target_name, amount])
				else:
					if caster != null and amount > 0:
						amount += CombatAction.spell_healing_bonus(caster, slot_level, incoming_slot_spent, cast_turn)
					var healed := 0
					if target is Character: healed = target.heal(amount)
					elif not CombatAction.is_healing_suppressed(target):
						healed = mini(amount, maxi(0, int(target.get("max_hp", 0)) - int(target.get("current_hp", 0))))
						target["current_hp"] = int(target.get("current_hp", 0)) + healed
						if healed > 0: target["is_alive"] = true
					result["healing"] = int(result.get("healing", 0)) + healed
					messages.append("%s regains %d Hit Points." % [target_name, healed])
			"grant_source_benefits":
				var resolved := SourceBenefitRules.resolved_benefits(effect.benefits, slot_level, int(spell.get("level", 1)))
				if target is Character and SourceBenefitRules.grant(target, result.get("effect_cast", {}), resolved, slot_level):
					messages.append("%s gains source-owned benefits." % target_name)
				elif target is Dictionary and _grant_monster_benefits(target, result.get("effect_cast", {}), resolved):
					messages.append("%s gains source-owned benefits." % target_name)
			"create_actor":
				if target is Character and target == caster:
					if spell.has("_placement") and PlacementRules.decode(spell._placement).is_empty():
						# Batch 053 S-122: authored "spend" policy with no legal space: the cost stays paid, nothing is created.
						result["created_actors"] = {"created": false, "no_space": true}
						messages.append("There is no legal space; %s creates nothing." % str(spell.get("name", "the spell")))
						continue
					# Batch 054 S-155: the cast's chosen template/count; refused choices create nothing.
					var factory: Dictionary = spell.get("_factory", {}) if spell.get("_factory", {}) is Dictionary else {}
					var chosen := CreatedActorRules._template(spell, str(factory.get("template_id", "")))
					if chosen.is_empty(): chosen = effect.template
					var made := CreatedActorRules.create(target, result.get("effect_cast", {}), chosen, slot_level, spell, int(factory.get("count", -1)), factory.get("mix", {}) if factory.get("mix", {}) is Dictionary else {})
					if made.get("created", false):
						result["created_actors"] = made
						messages.append("%s creates %d %s." % [target_name, int(made.count), "creatures" if made.has("mix") else str(chosen.name)])
			"actor_projection":
				if target is Character and target == caster:
					var projected := ActorProjectionRules.apply(target, result.get("effect_cast", {}), effect, slot_level, spell, str(spell.get("_projection_form_id", "")), str(spell.get("_projection_equipment", "")), host)
					result["projection"] = projected
					if projected.get("projected", false): messages.append("%s takes the %s form." % [target_name, str(projected.form_id)])
					else: messages.append("%s cannot take that form: %s." % [target_name, str(projected.get("reason", ""))])
			"bind_tether":
				var bound := TetherRules.apply(caster, target, result.get("effect_cast", {}), effect, spell)
				result["tether"] = bound
				if bound.get("bound", false): messages.append("%s is tethered." % target_name)
			"suppress_item_magic":
				if target is Character and target == caster:
					var muted := MagicPropertyRules.apply(target, result.get("effect_cast", {}), effect)
					result["magic_suppression"] = muted
					if muted.get("applied", false): messages.append("%s's magic is %s on %d item%s." % [target_name, "destroyed" if muted.mode == "destroy" else "suppressed", muted.copies.size(), "" if muted.copies.size() == 1 else "s"])
					else: messages.append("%s: %s" % [target_name, str(muted.get("reason", ""))])
			"max_hp_source":
				var changed := MaxHpSourceRules.grant_from_cast(target, result.get("effect_cast", {}), effect.rule, slot_level)
				result["max_hp_source"] = changed
				var conc_targets: Variant = caster.concentrating_on.get("targets", null)
				if changed.get("applied", false) and conc_targets is Array and str(caster.concentrating_on.get("effect_source", "")) == str(result.get("effect_cast", {}).get("source_id", "")) and not conc_targets.has(target):
					conc_targets.append(target) # Concentration end reaches the exact monster record that holds the source.
				if changed.get("applied", false): messages.append("%s's Hit Point maximum is now %d." % [target_name, int(changed.max_hp_after)] + (" %s dies." % target_name if bool(changed.get("zero_limit_death", false)) else ""))
				else: messages.append("%s's Hit Point maximum is unchanged (%s)." % [target_name, str(changed.get("reason", "refused")).replace("_", " ")])
			"settle_death":
				var settled: Dictionary = result.get("settle_death", {})
				if bool(settled.get("damage_pipeline", false)) and str(settled.get("policy_id", "")) == str(effect.policy.id):
					# The captured fallback already settled, possibly after an owned
					# damage choice. Never retest its now-lower HP or roll it again.
					settled["damage"] = int(result.get("damage", 0))
					settled["rolled"] = int(result.get("damage_roll", {}).get("final_total", settled.get("rolled", 0)))
				else:
					settled = ZeroHpAftermathRules.settle_explicit(target, effect.policy, effect_source, caster, decisions)
				result["settle_death"] = settled
				if settled.get("applied", false):
					result["killed"] = true
					messages.append("%s %s outright (%s)." % [target_name, "is destroyed" if str(settled.outcome) == "destruction" else "dies", str(settled.remains)])
				elif settled.get("fallback", false):
					# Batch 081: the policy's declared fallback damage replaced death.
					if not bool(settled.get("damage_pipeline", false)):
						result["damage"] = int(result.get("damage", 0)) + int(settled.damage)
						var receipt: Dictionary = settled.get("receipt", {})
						result["resolved"] = int(result.get("resolved", 0)) + int(receipt.get("resolved", 0))
						result.get_or_add("damage_components", []).append({"type": str(settled.damage_type), "raw": int(settled.rolled), "resolved": int(receipt.get("resolved", 0)), "receipt": receipt})
					result["killed"] = target.is_dead() if target is Character else not bool(target.get("is_alive", true))
					messages.append("%s takes %d %s damage instead of dying." % [target_name, int(settled.damage), str(settled.damage_type)])
				else: messages.append("%s: %s" % [target_name, str(settled.get("reason", "no effect"))])
			"destroy_object":
				var wrecked := ObjectDestructionRules.destroy(target, effect.policy, effect_source)
				result["destroy_object"] = wrecked
				if wrecked.get("applied", false): messages.append("%s is destroyed." % target_name)
				else: messages.append("%s: %s" % [target_name, str(wrecked.get("reason", "no effect"))])
			"grant_damage_link":
				if DamageLinkRules.grant(target, result.get("effect_cast", {}), effect.policy):
					messages.append("%s gains a source-owned damage link." % target_name)
			"grant_damage_response":
				if DamageResponseRules.grant(target, result.get("effect_cast", {}), effect.policy):
					messages.append("%s gains a source-owned damage response." % target_name)
			"grant_condition":
				var granted_condition := chosen_condition(effect, spell, target)
				if granted_condition.is_empty():
					messages.append("No condition was chosen for %s." % target_name)
					continue
				if effect.has("expiry"):
					var expiry: Dictionary = effect["expiry"]
					SpellEffects.grant(target, result.get("effect_cast", {}), granted_condition, CONDITION_EXPIRY_BOUNDARIES[str(expiry["boundary"])], int(expiry["turns"]) * 6)
				else:
					SpellEffects.grant(target, result.get("effect_cast", {}), granted_condition)
				if effect.has("amount"): SpellEffects.set_condition_amount(target, result.get("effect_cast", {}), granted_condition, int(effect["amount"]))
				SpellEffectApplication.condition_setup(target, granted_condition, spell)
				if effect.has("condition_options"):
					SpellEffects.set_recipient_mode(target, result.get("effect_cast", {}), granted_condition)
				if spell.has("granted_action"):
					SpellGrantedActions.capture_recipient(SpellEffects.records(target).get(str(result.get("effect_cast", {}).get("source_id", "")), {}), spell)
				if spell.has("retarget"):
					var retarget_record: Dictionary = SpellEffects.records(target).get(str(result.get("effect_cast", {}).get("source_id", "")), {})
					if not retarget_record.is_empty(): retarget_record["granted_condition"] = granted_condition
				if effect.has("on_end_conditions"):
					var end_record: Dictionary = SpellEffects.records(target).get(str(result.get("effect_cast", {}).get("source_id", "")), {})
					if not end_record.is_empty(): end_record["on_end_conditions"] = effect["on_end_conditions"].duplicate()
				if bool(effect.get("remains_after_end", false)):
					var remain_record: Dictionary = SpellEffects.records(target).get(str(result.get("effect_cast", {}).get("source_id", "")), {})
					if not remain_record.is_empty():
						var remain: Array = remain_record.get("remains_after_end", [])
						if granted_condition not in remain: remain.append(granted_condition)
						remain_record["remains_after_end"] = remain
				if effect.has("turn_end_roll") or bool(effect.get("drops_held_items", false)):
					var roll_record: Dictionary = SpellEffects.records(target).get(str(result.get("effect_cast", {}).get("source_id", "")), {})
					if not roll_record.is_empty() and effect.has("turn_end_roll"): roll_record["turn_end_roll"] = effect["turn_end_roll"].duplicate(true)
					# A creature that drops what it holds: the combat host settles monster items.
					if bool(effect.get("drops_held_items", false)) and target is Dictionary and CombatAction.has_condition(target, granted_condition): target["drop_held_items_pending"] = true
				if effect.has("turn_start_damage") or effect.has("escape_check") or effect.has("decoys") or effect.has("observer_inspection") or bool(effect.get("target_only_perception", false)):
					var tick_record: Dictionary = SpellEffects.records(target).get(str(result.get("effect_cast", {}).get("source_id", "")), {})
					if not tick_record.is_empty():
						if effect.has("turn_start_damage"):
							tick_record["turn_start_damage"] = effect["turn_start_damage"].duplicate(true)
							if effect["turn_start_damage"].has("anchor_range_feet"):
								var anchor: Variant = spell.get("_phantasm_anchor", target.get("hex_position", null) if target is Dictionary else null)
								if anchor is Vector2i: tick_record["anchor_hex"] = [anchor.x, anchor.y]
								elif anchor is Array and anchor.size() == 2: tick_record["anchor_hex"] = [int(anchor[0]), int(anchor[1])]
						if effect.has("escape_check"): tick_record["escape_check"] = effect["escape_check"].duplicate(true)
						if effect.has("decoys"): tick_record["decoys"] = int(effect["decoys"])
						if effect.has("observer_inspection"):
							tick_record["observer_inspection"] = effect["observer_inspection"].duplicate(true)
							tick_record["discovered_by"] = []
							var appearance := str(spell.get("_disguise_appearance", "")).strip_edges()
							if not appearance.is_empty(): tick_record["appearance"] = appearance
						if bool(effect.get("target_only_perception", false)):
							tick_record["target_only_perception"] = true
						tick_record["tick_slot_level"] = int(result.get("slot_level", spell.get("level", 1)))
				if effect.has("action_cost_substitution"):
					var sub_record: Dictionary = SpellEffects.records(target).get(str(result.get("effect_cast", {}).get("source_id", "")), {})
					if not sub_record.is_empty(): sub_record["action_cost_substitution"] = effect["action_cost_substitution"].duplicate(true)
				if effect.has("holder_weapon_damage_rider"):
					var holder_record: Dictionary = SpellEffects.records(target).get(str(result.get("effect_cast", {}).get("source_id", "")), {})
					if not holder_record.is_empty(): holder_record["holder_weapon_rider"] = effect["holder_weapon_damage_rider"].duplicate(true)
				if effect.has("source_damage_rider") or effect.has("check_advantage_to_find") or bool(effect.get("caster_knows_location", false)):
					var marked_record: Dictionary = SpellEffects.records(target).get(str(result.get("effect_cast", {}).get("source_id", "")), {})
					if not marked_record.is_empty():
						if effect.has("source_damage_rider"): marked_record["damage_rider"] = effect["source_damage_rider"].duplicate(true)
						if effect.has("check_advantage_to_find"): marked_record["find_advantage_skills"] = effect["check_advantage_to_find"].duplicate()
						if bool(effect.get("caster_knows_location", false)): marked_record["caster_knows_location"] = true
				# "Indifferent about creatures of your choice": the caster's chosen ids ride on the source record.
				# A Dictionary scope holds a separate choice per affected creature; an Array is one shared choice.
				var scope: Variant = spell.get("_attitude_scope_ids", null)
				if scope is Dictionary:
					var scope_target_id := str(target.character_id) if target is Character else (str(target.get("id", "")) if target is Dictionary else "")
					scope = scope.get(scope_target_id, [])
				if scope is Array and CombatAction.condition_rule(granted_condition, "attitude_indifferent"):
					SpellEffects.set_recipient_mode(target, result.get("effect_cast", {}), granted_condition, scope)
				if CombatAction.has_condition(target, granted_condition): messages.append("%s is %s." % [target_name, granted_condition])
			"remove_condition":
				var ended := chosen_condition(effect, spell, target)
				if ended.is_empty() or (effect.has("condition_options") and not CombatAction.has_condition(target, ended)):
					messages.append("%s has no chosen condition to end." % target_name)
					continue
				if target is Character: target.remove_condition(ended)
				else:
					target.get("conditions", {}).erase(ended)
					target.get("condition_sources", {}).erase(ended)
				SpellEffects.prune(target)
				messages.append("%s's %s condition ends." % [target_name, ended])
			"ordinary_action":
				if host != null and host.apply_ordinary_effect.is_valid() and target == caster:
					host.apply_ordinary_effect.call(str(effect["action"]))
				else:
					messages.append("%s's %s isn't taken outside the combat turn." % [target_name, str(effect["action"]).capitalize()])
			"end_spells":
				var ending_room: Dictionary = host.ground_room if host != null and host.ground_room is Dictionary else {}
				messages.append_array(end_spells_on(caster, target, slot_level, spell, bool(effect.get("check_above_slot", true)), ending_room, bool(effect.get("areas", false))))
			"stabilize":
				if not target is Character or target.current_hp != 0 or target.is_dead():
					result["success"] = false
					result["hit"] = false
					result["message"] = "%s requires a living, not-dead creature at 0 Hit Points." % str(spell.get("name", "This spell"))
					return result
				target.stabilize()
				result["stable"] = true
				messages.append("%s is Stable and no longer makes Death Saving Throws." % target.character_name)
			"corpse_action":
				var corpse_kind := str(effect.get("action", ""))
				if corpse_kind == "revive":
					var revive_res := CorpseRules.revive(target, int(GameManager.campaign_elapsed_seconds))
					revive_res["slot_level"] = slot_level
					revive_res["effect_cast"] = result.get("effect_cast", {})
					return revive_res
				elif corpse_kind == "preserve":
					CorpseRules.preserve(target, int(GameManager.campaign_elapsed_seconds))
					messages.append("%s’s remains are preserved for 10 days." % target_name)
			"command":
				var order := {"action": str(spell.get("_command_choice", "halt")), "caster_id": str(caster.character_id), "spell_id": str(spell.get("id", ""))}
				if target is Character: target.combat_command = order
				elif target is Dictionary: target["combat_command"] = order
				messages.append("%s must %s on its next turn." % [target_name, str(order["action"]).capitalize()])
			"create_berries":
				if SpellEffects.grant_goodberries(caster, result.get("effect_cast", {}), int(effect["count"])):
					messages.append("%d berries appear in %s's hand. Eating one is a Bonus Action and restores 1 Hit Point." % [int(effect["count"]), caster.character_name])
			"grant_ward":
				var ward_kind := str(effect.get("ward", ""))
				var ward_cast: Dictionary = result.get("effect_cast", {})
				if ward_kind == "death_ward":
					SpellEffects.grant_death_ward(target, ward_cast)
					messages.append("%s is protected by %s." % [target_name, str(spell.get("name", "Death Ward"))])
				elif ward_kind == "sanctuary":
					SpellEffects.grant_sanctuary(target, ward_cast)
					messages.append("%s is warded by %s." % [target_name, str(spell.get("name", "Sanctuary"))])
				elif ward_kind == "heroism":
					if target is not Character:
						result["success"] = false
						result["hit"] = false
						result["message"] = "%s requires a willing living party character." % str(spell.get("name", "Heroism"))
						return result
					var ward_source := str(ward_cast.get("source_id", ""))
					var existing_benefits: Array = target.spell_effects.get(ward_source, {}).get("source_benefits", []).duplicate(true) if not ward_source.is_empty() else []
					var temp_per_turn := maxi(0, AbilityScores.get_modifier(caster.ability_scores.get_score(SpellPermissionRules.selected_ability(spell, caster.get_spellcasting_ability()))))
					SpellEffects.grant_heroism(target, ward_cast, temp_per_turn)
					if not existing_benefits.is_empty() and target.spell_effects.has(ward_source):
						target.spell_effects[ward_source]["source_benefits"] = existing_benefits
					result["temporary_hp_per_turn"] = temp_per_turn
					messages.append("%s is immune to Frightened and gains %d Temporary Hit Points at the start of each turn while %s concentrates." % [target.character_name, temp_per_turn, caster.character_name])
				elif ward_kind == "magic_weapon":
					if target is not Character:
						result["success"] = false
						result["hit"] = false
						result["message"] = "%s needs a willing party character holding the target weapon." % str(spell.get("name", "Magic Weapon"))
						return result
					var magic_weapon_id := str(spell.get("_magic_weapon_id", ""))
					if magic_weapon_id.is_empty():
						result["success"] = false
						result["hit"] = false
						result["message"] = "%s needs a selected nonmagical equipped weapon." % str(spell.get("name", "Magic Weapon"))
						return result
					var magic_weapon_bonus := mini(3, 1 + floori(float(slot_level - 2) / 2.0))
					SpellEffects.grant_magic_weapon(target, ward_cast, magic_weapon_id, magic_weapon_bonus)
					result["weapon_id"] = magic_weapon_id
					result["weapon_bonus"] = magic_weapon_bonus
					messages.append("%s's %s becomes magical with a +%d bonus to attack and damage rolls while %s concentrates." % [target.character_name, DataLoader.get_item(magic_weapon_id).get("name", magic_weapon_id), magic_weapon_bonus, caster.character_name])
			"full_heal":
				var full_healed := 0
				if target is Character:
					if not CombatAction.can_receive_power_word_heal(target):
						result["success"] = false
						result["hit"] = false
						result["message"] = "%s cannot revive a dead creature." % str(spell.get("name", "Power Word Heal"))
						return result
					full_healed = target.heal(target.max_hp)
					for cond in effect.get("remove_conditions", []):
						target.remove_condition(str(cond))
					if bool(effect.get("allow_stand_reaction", false)) and bool(decisions.get("power_word_heal_stand", false)):
						CombatAction.stand_after_power_word_heal(target)
				elif target is Dictionary:
					var old_hp := int(target.get("current_hp", 0))
					target["current_hp"] = int(target.get("max_hp", old_hp))
					full_healed = maxi(0, int(target["current_hp"]) - old_hp)
					var target_conds: Dictionary = target.get("conditions", {})
					for cond in effect.get("remove_conditions", []):
						target_conds.erase(str(cond))
					target["conditions"] = target_conds
				result["healing"] = int(result.get("healing", 0)) + full_healed
				messages.append("%s regains all Hit Points from %s." % [target_name, str(spell.get("name", "the spell"))])
			"grant_suggestion":
				if bool(effect.get("requires_charmed", true)) and CombatAction.is_immune_to_condition(target, "charmed"):
					result["suggestion"] = {"success": false, "immune": true, "message": "%s is immune to being charmed." % target_name}
					messages.append(str(result["suggestion"]["message"]))
				else:
					var suggestion_text := str(decisions.get("suggestion_text", spell.get("_suggestion_text", "")))
					var suggestion_task: Variant = decisions.get("suggestion_task", spell.get("_suggestion_task", {}))
					var max_words := int(effect.get("max_words", KnowledgeRules.SUGGESTION_WORDS))
					var suggestion_source := str(result.get("effect_cast", {}).get("source_id", ""))
					var suggestion_res := KnowledgeRules.suggest_to_entity(target, SpellEffects.caster_id(caster), suggestion_text, suggestion_task if suggestion_task is Dictionary else {}, suggestion_source, max_words)
					result["suggestion"] = suggestion_res
					if suggestion_res.get("success", false):
						messages.append("%s is compelled by %s." % [target_name, str(spell.get("name", "the suggestion"))])
					elif not str(suggestion_res.get("message", "")).is_empty():
						messages.append(str(suggestion_res["message"]))
	if not messages.is_empty():
		result["message"] = str(result.get("message", "")) + " " + " ".join(messages)
	return result

## Dispel-style ending: every spell source on the target at or below the slot
## level ends; each higher one ends on a spellcasting check (DC 10 + its level).
## The ending cast's own source is never touched. Returns log lines.
static func end_spells_on(caster: Character, target, slot_level: int, spell: Dictionary, check_above_slot: bool = true, room: Dictionary = {}, areas: bool = false) -> Array[String]:
	var lines: Array[String] = []
	if target == null: return lines
	if target is Dictionary and target.has("spell_area_source"):
		return end_spell_area(caster, str(target.spell_area_source), slot_level, spell, check_above_slot)
	var target_name: String = target.character_name if target is Character else str(target.get("name", "The target"))
	if target is Dictionary and bool(target.get("is_object", false)) and target.get("world_object") is Dictionary:
		# Dispel Magic on an exact object ends its spell marks (Continual Flame, ...).
		var object: Dictionary = target["world_object"]
		var object_ability := str(spell.get("_spellcasting_ability", caster.get_spellcasting_ability() if caster != null else "INT"))
		var object_modifier := AbilityScores.get_modifier(caster.ability_scores.get_score(object_ability)) if caster != null else 0
		var before := ObjectMarkRules.marks(object).duplicate(true)
		var lock: Variant = object.get("magical_lock")
		if lock is Dictionary and lock.has("spell_id") and lock.get("active", true): before.append(lock.duplicate(true))
		var gone := ObjectMarkRules.dispel(object, slot_level, func(): return Dice.roll(20, caster) + object_modifier if check_above_slot else -99)
		for record in before:
			var mark_name := str(DataLoader.get_spell(str(record.get("spell_id", ""))).get("name", record.get("spell_id", "A spell")))
			lines.append("%s %s on %s." % [mark_name, "ends" if gone.has(record) else "resists the ending", target_name])
		# With areas, room spell areas warding this exact object end too (Alarm on a door).
		if areas and not room.is_empty():
			for area in room.get("areas", []).duplicate():
				var area_spell := DataLoader.get_spell(str(area.get("spell_id", "")))
				if str(area.get("warded_object_id", "")) != str(object.get("id", "")) or area_spell.is_empty(): continue
				var area_level := int(area.get("slot_level", area_spell.get("level", 0)))
				var area_name := str(area_spell.get("name", "A spell"))
				if area_level > slot_level:
					var area_roll := Dice.roll(20, caster) + object_modifier if check_above_slot else -99
					if area_roll < 10 + area_level:
						lines.append("%s on %s resists the ending." % [area_name, target_name])
						continue
				LocalRoomAreas.remove(room, str(area.get("id", "")))
				lines.append("%s on %s ends." % [area_name, target_name])
		if lines.is_empty(): lines.append("No spell on %s ends." % target_name)
		return lines
	var own_source := str(spell.get("_effect_cast", {}).get("source_id", ""))
	var ability := str(spell.get("_spellcasting_ability", caster.get_spellcasting_ability() if caster != null else "INT"))
	var modifier := AbilityScores.get_modifier(caster.ability_scores.get_score(ability)) if caster != null else 0
	var ended := 0
	for source in SpellEffects.records(target).keys():
		var record: Dictionary = SpellEffects.records(target).get(source, {})
		var spell_id := str(record.get("spell_id", ""))
		if str(source) == own_source or spell_id.is_empty() or DataLoader.get_spell(spell_id).is_empty(): continue
		var level := int(record.get("cast_level", DataLoader.get_spell(spell_id).get("level", 0)))
		var name := str(DataLoader.get_spell(spell_id).get("name", spell_id))
		if level > slot_level:
			if not check_above_slot: continue
			var roll := Dice.roll(20, caster) + modifier
			if roll < 10 + level:
				lines.append("%s resists the ending of %s (%d vs DC %d)." % [name, target_name, roll, 10 + level])
				continue
			lines.append("%s's check ends %s on %s (%d vs DC %d)." % [caster.character_name if caster != null else "The caster", name, target_name, roll, 10 + level])
		else:
			lines.append("%s ends on %s." % [name, target_name])
		SpellEffects.remove(target, str(source), "dispelled")
		ended += 1
	if ended > 0: SpellEffects.prune(target)
	elif lines.is_empty(): lines.append("No spell on %s ends." % target_name)
	return lines


## True when the spell's end_spells effect can target an ongoing spell area.
static func ends_areas(spell: Dictionary) -> bool:
	return uses(spell) and spell.get("effects", []).any(func(e): return e is Dictionary and str(e.get("type", "")) == "end_spells" and bool(e.get("areas", false)))


## A resolution target standing for one spell area (Dispel Magic on a magical effect).
static func spell_area_target(source_id: String) -> Dictionary:
	var zones := SharedZones.host()
	var zone: Dictionary = zones.active_spell_zones.get(source_id, {}) if zones != null else {}
	var area_name := str(DataLoader.get_spell(str(zone.get("spell_id", ""))).get("name", "The spell area"))
	return {"name": area_name, "spell_area_source": source_id, "is_object": true, "is_alive": true, "current_hp": 1, "max_hp": 1, "conditions": {}, "damage_resistances": [], "damage_immunities": []}


## Ends one spell area like any other spell source: automatically at or below
## the slot level, otherwise on a spellcasting check against DC 10 + its level.
static func end_spell_area(caster: Character, source_id: String, slot_level: int, spell: Dictionary, check_above_slot: bool = true) -> Array[String]:
	var zones := SharedZones.host()
	if zones == null or not zones.active_spell_zones.has(source_id): return ["That spell area is already gone."]
	var zone: Dictionary = zones.active_spell_zones[source_id]
	var area_name := str(DataLoader.get_spell(str(zone.get("spell_id", ""))).get("name", "The spell area"))
	var level := zones.spell_area_level(source_id)
	if level > slot_level:
		if not check_above_slot: return ["%s is too strong to end." % area_name]
		var ability := str(spell.get("_spellcasting_ability", caster.get_spellcasting_ability() if caster != null else "INT"))
		var modifier := AbilityScores.get_modifier(caster.ability_scores.get_score(ability)) if caster != null else 0
		var roll := Dice.roll(20, caster) + modifier
		if roll < 10 + level: return ["%s resists the ending (%d vs DC %d)." % [area_name, roll, 10 + level]]
		zones.end_spell_area(source_id)
		return ["%s's check ends %s (%d vs DC %d)." % [caster.character_name if caster != null else "The caster", area_name, roll, 10 + level]]
	zones.end_spell_area(source_id)
	return ["%s ends." % area_name]


## Applied once after attack/save and any awaited Empowered damage settlement.
static func apply(caster: Character, target, spell: Dictionary, result: Dictionary, host: SpellCastContext = null, decisions: Dictionary = {}) -> Dictionary:
	if result.get("recipient_negated", false) or result.get("shared_effects_applied", false) or not result.get("success", false) or result.get("sanctuary_blocked", false) or result.has("damage_request") or result.has("save_bonus_request") or result.has("weapon_attack_bonus_request") or result.has("save_exit_request"):
		return result
	result["shared_effects_applied"] = true
	var effects := SpellDamageRolls.spell_effects_for_slot_level(spell, int(result.get("slot_level", spell.get("level", 0))))
	var applied := apply_custom_effects(caster, target, effects, result, int(result.get("slot_level", spell.get("level", 0))), result.get("step_results", []), null, spell, host, decisions)
	if spell.has("utility_effect") and spell["utility_effect"] is Dictionary:
		var util: Dictionary = spell["utility_effect"]
		var chosen_mode := str(spell.get("_utility_mode", decisions.get("utility_mode", "")))
		var modes: Array = util.get("modes", [])
		if chosen_mode.is_empty() and not modes.is_empty():
			chosen_mode = str(modes[0])
		applied["utility_effect"] = {
			"kind": str(util.get("kind", "")),
			"mode": chosen_mode,
			"modes": modes.duplicate(),
			"social_advantage_skills": util.get("social_advantage_skills", []).duplicate(),
			"range_feet": int(util.get("range_feet", int(spell.get("range", 0)) * 5)),
		}
		if util.has("servant_stats"):
			applied["utility_effect"]["servant_stats"] = util["servant_stats"].duplicate(true)
		if util.has("disk_stats"):
			applied["utility_effect"]["disk_stats"] = util["disk_stats"].duplicate(true)
			var disk_origin: Vector2i = host.target_coord if host != null else Vector2i.ZERO
			var disk_record := FloatingDiskRules.create_disk(caster, spell, disk_origin)
			if not disk_record.is_empty():
				applied["utility_effect"]["disk"] = disk_record
		if util.has("forecast") and util["forecast"] is Dictionary:
			var fc_rule: Dictionary = util["forecast"]
			var fc_mode := str(fc_rule.get("mode", ""))
			if fc_mode.is_empty() or chosen_mode == fc_mode:
				var place: Variant = decisions.get("place", spell.get("_forecast_place", null))
				if not place is Dictionary:
					if target is Dictionary and target.has("forecast"): place = target
					elif LocalRoomCombat.room() is Dictionary and not LocalRoomCombat.room().is_empty(): place = LocalRoomCombat.room()
					else: place = {}
				var now_sec := int(decisions.get("now_seconds", GameManager.campaign_elapsed_seconds))
				var fc_res := KnowledgeRules.forecast(place, now_sec, int(fc_rule.get("hours", 24)) * 3600)
				applied["forecast"] = fc_res
				applied["utility_effect"]["forecast"] = fc_res
	return applied


const DELAYED_DAMAGE_TRIGGERS := ["end_of_target_next_turn"]


## Delayed damage: a hit schedules a second roll on the target (SRD Acid Arrow). Scales with upcast.damage_per_level like the initial damage; misses never schedule it.
static func delayed_damage_error(spell: Dictionary) -> String:
	var delayed: Variant = spell.get("delayed_damage")
	if not delayed is Dictionary: return "delayed_damage must be an object."
	for key in delayed:
		if key not in ["damage", "damage_type", "trigger"]: return "Unsupported delayed_damage field '%s'." % key
	if str(spell.get("attack_type", "none")) not in ["ranged_spell", "melee_spell"] or not spell.has("damage") or spell.has("steps") or spell.has("projectiles"):
		return "delayed_damage requires a single spell attack with a damage payload."
	if not delayed.get("damage") is String or not _dice_formula(delayed["damage"]): return "delayed_damage.damage must be a plain dice expression."
	if str(delayed.get("damage_type", "")) not in DataLoader.VALID_DAMAGE_TYPES: return "delayed_damage needs a valid damage_type."
	if str(delayed.get("trigger", "")) not in DELAYED_DAMAGE_TRIGGERS: return "Unsupported delayed_damage trigger."
	return ""


## Caster-chosen damage type (picked at cast time by SpellCastChoices) and exploding
## damage dice (SRD Sorcerous Burst): a die of `sides` that rolls its maximum adds
## another, up to `max_extra` extra dice per cast. Single spell attacks only.
static func damage_choice_error(spell: Dictionary) -> String:
	# A granted_action carries the chosen type to its own damaging payload (Dragon's Breath).
	var granted_choice := spell.has("granted_action") and spell.has("damage_type_options") and not spell.has("exploding_dice")
	if not granted_choice and (str(spell.get("attack_type", "none")) not in ["ranged_spell", "melee_spell"] or not spell.has("damage") or spell.has("steps") or spell.has("projectiles")):
		return "damage_type_options and exploding_dice require a single spell attack with a damage payload."
	if spell.has("damage_type_options"):
		var options: Variant = spell["damage_type_options"]
		if not options is Array or options.size() < 2: return "damage_type_options needs at least two damage types."
		var seen := []
		for option in options:
			if not option is String or option in seen or option not in DataLoader.VALID_DAMAGE_TYPES or option == "none": return "damage_type_options entries must be distinct valid damage types."
			seen.append(option)
		if not granted_choice and str(spell.get("damage_type", "")) not in options: return "damage_type must be one of damage_type_options."
	if spell.has("exploding_dice"):
		var policy: Variant = spell["exploding_dice"]
		if not policy is Dictionary: return "exploding_dice must be an object."
		for key in policy:
			if key not in ["sides", "max_extra"]: return "Unsupported exploding_dice field '%s'." % key
		if not _integer(policy.get("sides"), 2, 100) or not int(policy["sides"]) in [4, 6, 8, 10, 12, 20]: return "exploding_dice.sides must be a standard die size."
		if not str(spell["damage"]).replace(" ", "").contains("d%d" % int(policy["sides"])): return "exploding_dice.sides must match the damage dice."
		var limit: Variant = policy.get("max_extra")
		if not (limit is String and limit == "spellcasting_modifier") and not _integer(limit, 0, 20): return "exploding_dice.max_extra must be 'spellcasting_modifier' or an integer."
	return ""


## A monster keeps shared source benefits on its spell record; only the parts
## monsters read (ac_floor and stat AC through effective_ac) apply.
static func _grant_monster_benefits(target: Dictionary, cast: Dictionary, benefits: Array) -> bool:
	var source := str(cast.get("source_id", ""))
	if source.is_empty() or not SourceBenefitRules.benefits_error(benefits).is_empty(): return false
	var record: Dictionary = SpellEffects.records(target).get(source, cast).duplicate(true)
	record["source_benefits"] = benefits.duplicate(true)
	if not record.has("conditions"): record["conditions"] = []
	SpellEffects.records(target)[source] = record
	target["spell_effects"] = SpellEffects.records(target)
	return true

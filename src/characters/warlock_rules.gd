## Saved Warlock invocation and Mystic Arcanum progression.
class_name WarlockRules
extends RefCounted

## Warlock class level (multiclass-safe); 0 when the character has no Warlock levels.
static func warlock_level(c: Character) -> int:
	return 0 if c == null else maxi(0, c.get_class_level("warlock"))


static func invocation_capacity(at_level: int) -> int:
	var table: Dictionary = DataLoader.get_character_class("warlock").get("eldritch_invocations_by_level", {})
	var capacity := 0
	for key in table:
		if int(key) <= at_level:
			capacity = maxi(capacity, int(table[key]))
	return capacity


static func invocation_options(c: Character) -> Array:
	return DataLoader.get_character_class("warlock").get("eldritch_invocation_options", [])


static func has_invocation(c: Character, invocation_id: String) -> bool:
	if c == null or warlock_level(c) <= 0:
		return false
	for selection_id in c.warlock_invocations:
		if str(selection_id).split(":")[0] == invocation_id:
			return true
	return false


## The first effect of this type granted by any owned feature or invocation
## ({} if none). Pact behavior reads these, never the invocation's ID.
static func granted(c: Character, effect_type: String) -> Dictionary:
	if c == null: return {}
	var found := c.get_feature_effects(effect_type)
	return found[0] if not found.is_empty() else {}


static func _known_damage_cantrips(c: Character, attack_roll_only: bool = false) -> Array[String]:
	var result: Array[String] = []
	for spell_id in c.known_spells:
		var spell := DataLoader.get_spell(spell_id)
		if int(spell.get("level", -1)) != 0 or not (spell.has("damage") or SpellProjectileResolver.is_projectile(spell)):
			continue
		if attack_roll_only and str(spell.get("attack_type", "none")) not in ["ranged_spell", "melee_spell"]:
			continue
		result.append(spell_id)
	return result


static func available_invocation_selections(c: Character, candidate_selections: Array[String] = []) -> Array[String]:
	var choices: Array[String] = []
	if c == null or warlock_level(c) <= 0:
		return choices
	for option in invocation_options(c):
		var option_id := str(option.get("id", ""))
		var spells_available := true
		for effect in option.get("effects", []):
			if str(effect.get("type", "")) in ["spell_free_cast", "always_prepared_spells"]:
				for spell_id in effect.get("spells", []):
					if not SpellSupport.is_available(DataLoader.get_spell(str(spell_id))):
						spells_available = false
		if not spells_available and option_id not in c.warlock_invocations:
			continue
		if warlock_level(c) < int(option.get("minimum_level", 1)):
			continue
		var requires: Array = option.get("requires_invocations", [])
		var has_requirements := true
		for required_id in requires:
			var has_req: bool = c.warlock_invocations.any(func(value): return str(value).split(":")[0] == str(required_id)) or candidate_selections.any(func(value): return str(value).split(":")[0] == str(required_id))
			if not has_req:
				has_requirements = false
		if not has_requirements:
			continue
		if bool(option.get("choose_damage_cantrip", false)):
			var cantrips := _known_damage_cantrips(c, bool(option.get("requires_attack_roll", false)))
			for spell_id in cantrips:
				var selection_id := "%s:%s" % [option_id, spell_id]
				# Keep existing choices in the list so a level-up can retain them.
				if selection_id not in c.warlock_invocations:
					choices.append(selection_id)
				else:
					choices.append(selection_id)
		else:
			choices.append(option_id)
	return choices


static func _invocation_option(c: Character, option_id: String) -> Dictionary:
	for option in invocation_options(c):
		if str(option.get("id", "")) == option_id:
			return option
	return {}


static func choose_invocations(c: Character, selection_ids: Array[String]) -> bool:
	if c == null or warlock_level(c) <= 0 or selection_ids.size() != invocation_capacity(warlock_level(c)):
		return false
	var allowed := available_invocation_selections(c, selection_ids)
	var seen_counts: Dictionary = {}
	for selection_id in selection_ids:
		if selection_id not in allowed:
			return false
		var option := _invocation_option(c, selection_id.split(":")[0])
		var allow_repeat := bool(option.get("repeatable", false)) and not bool(option.get("choose_damage_cantrip", false))
		if seen_counts.has(selection_id) and not allow_repeat:
			return false
		seen_counts[selection_id] = int(seen_counts.get(selection_id, 0)) + 1
	var old_counts: Dictionary = {}
	for old_id in c.warlock_invocations:
		old_counts[old_id] = int(old_counts.get(old_id, 0)) + 1
	var removed := 0
	for old_id in old_counts:
		var kept := int(seen_counts.get(old_id, 0))
		if kept < int(old_counts[old_id]):
			removed += int(old_counts[old_id]) - kept
	if removed > 1 or (removed > 0 and not c.warlock_invocation_replacement_available):
		return false
	# Do not allow a dependent invocation to survive removal of its prerequisite.
	for selection_id in selection_ids:
		var option := _invocation_option(c, selection_id.split(":")[0])
		for required_id in option.get("requires_invocations", []):
			if not selection_ids.any(func(value): return str(value).split(":")[0] == str(required_id)):
				return false
	c.warlock_invocations = selection_ids.duplicate()
	c.warlock_invocation_pending = 0
	c.warlock_invocation_replacement_available = false
	for effect in selected_invocation_effects(c):
		if str(effect.get("type", "")) == "spell_free_cast" and not bool(effect.get("at_will", false)):
			var inv_id := str(effect.get("invocation_id", "warlock_invocation"))
			var max_uses := int(effect.get("uses", 1))
			for spell_id in effect.get("spells", []):
				var pool := _invocation_free_cast_pool(inv_id, str(spell_id))
				if not c.feature_uses.has(pool):
					c.feature_uses[pool] = max_uses
	ClassProgression.apply_feature_choice_grants(c)
	c.refresh_spell_selection_from_choices()
	return true


static func selected_invocation_effects(c: Character) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if c == null or warlock_level(c) <= 0:
		return result
	for selection_id in c.warlock_invocations:
		var parts := str(selection_id).split(":", false, 1)
		var option_id := parts[0]
		for option in invocation_options(c):
			if str(option.get("id", "")) != option_id:
				continue
			for declared in option.get("effects", []):
				var effect: Dictionary = declared.duplicate(true)
				effect["invocation_id"] = option_id
				if parts.size() > 1:
					effect["spell_ids"] = [parts[1]]
					effect["invocation_selection"] = selection_id
				result.append(effect)
	return result


static func arcanum_spells(c: Character, spell_level: int) -> Array[String]:
	var result: Array[String] = []
	if c == null or warlock_level(c) <= 0:
		return result
	var ids: Array = DataLoader.get_character_class("warlock").get("mystic_arcanum_spell_ids", {}).get(str(spell_level), [])
	for spell_id in ids:
		var spell := DataLoader.get_spell(str(spell_id))
		if not spell.is_empty() and int(spell.get("level", -1)) == spell_level and (SpellSupport.is_available(spell) or spell_id in c.warlock_mystic_arcanum.values()):
			result.append(str(spell_id))
	return result


static func choose_mystic_arcanum(c: Character, spell_level: int, spell_id: String) -> bool:
	if c == null or warlock_level(c) <= 0 or spell_id not in arcanum_spells(c, spell_level):
		return false
	var key := str(spell_level)
	var is_new_choice := spell_level in c.warlock_arcanum_pending_levels
	var is_replacement := c.warlock_mystic_arcanum.has(key) and c.warlock_arcanum_replacement_available
	if not is_new_choice and not is_replacement:
		return false
	if spell_id in c.warlock_mystic_arcanum.values():
		return false
	c.warlock_mystic_arcanum[key] = spell_id
	c.warlock_arcanum_uses[key] = 1
	if is_new_choice:
		c.warlock_arcanum_pending_levels.erase(spell_level)
	else:
		c.warlock_arcanum_replacement_available = false
	if spell_id not in c.known_spells:
		c.known_spells.append(spell_id)
	return true


static func arcanum_cast_level(c: Character, spell_id: String) -> int:
	if c == null or warlock_level(c) <= 0:
		return 0
	for key in c.warlock_mystic_arcanum:
		if str(c.warlock_mystic_arcanum[key]) == spell_id and int(c.warlock_arcanum_uses.get(str(key), 0)) > 0:
			return int(key)
	return 0


static func spend_arcanum_cast(c: Character, spell_id: String) -> bool:
	var spell_level := arcanum_cast_level(c, spell_id)
	if spell_level <= 0:
		return false
	c.warlock_arcanum_uses[str(spell_level)] = 0
	return true


## Dark One's Blessing: Temporary HP gained when reducing an enemy to 0 HP.
static func dark_ones_blessing_temp_hp(c: Character) -> int:
	if c == null:
		return 0
	return maxi(1, warlock_level(c) + c.ability_scores.get_ability_modifier("CHA"))


static func apply_dark_ones_blessing(c: Character) -> int:
	if c == null or not c.has_feature("fiend_dark_ones_blessing"):
		return 0
	var thp := dark_ones_blessing_temp_hp(c)
	if thp > c.temp_hp:
		c.temp_hp = thp
	return thp


## Dark One's Own Luck: Add 1d10 to a failed check or save, uses = max(1, CHA) per Long Rest.
static func dark_ones_own_luck(c: Character, total: int, dc: int = -1) -> Dictionary:
	if c == null or not c.has_feature("fiend_dark_ones_own_luck"):
		return {"total": total, "bonus": 0, "spent": false}
	var pool := "fiend_dark_ones_own_luck"
	if int(c.feature_uses.get(pool, 0)) <= 0:
		return {"total": total, "bonus": 0, "spent": false}
	var bonus := Dice.roll(10, c)
	c.use_feature(pool)
	var new_total := total + bonus
	return {"total": new_total, "bonus": bonus, "spent": true}


## Fiendish Resilience: Choose damage resistance (any except Force).
static func choose_fiendish_resilience(c: Character, damage_type: String) -> bool:
	if c == null or not c.has_feature("fiend_fiendish_resilience"):
		return false
	var valid_types := ["acid", "bludgeoning", "cold", "fire", "lightning", "necrotic", "piercing", "poison", "psychic", "radiant", "slashing", "thunder"]
	if damage_type not in valid_types:
		return false
	c.fiendish_resilience_type = damage_type
	return true


static func has_fiendish_resilience(c: Character, damage_type: String) -> bool:
	if c == null or not c.has_feature("fiend_fiendish_resilience") or damage_type == "force":
		return false
	var active_type := c.fiendish_resilience_type if not c.fiendish_resilience_type.is_empty() else "fire"
	return damage_type == active_type


## Hurl Through Hell: Transport target through the Lower Planes on attack hit.
static func resolve_hurl_through_hell(attacker: Character, target_entity) -> Dictionary:
	if attacker == null or not attacker.has_feature("fiend_hurl_through_hell") or target_entity == null:
		return {"success": false, "damage": 0, "message": "Hurl Through Hell is unavailable."}
	var pool := "fiend_hurl_through_hell"
	var has_use := int(attacker.feature_uses.get(pool, 1)) > 0
	if not has_use:
		var slot_spent := false
		for slot_lvl in [5, 4, 3, 2, 1]:
			var key := str(slot_lvl)
			if int(attacker.spell_slots.get(key, 0)) > 0:
				attacker.spell_slots[key] -= 1
				slot_spent = true
				break
		if not slot_spent:
			return {"success": false, "damage": 0, "message": "No uses or Pact Magic spell slots remain for Hurl Through Hell."}
	else:
		attacker.feature_uses[pool] = 0

	var creature_type := ""
	if target_entity is Character:
		creature_type = target_entity.get_creature_type()
	elif target_entity is Dictionary:
		creature_type = str(target_entity.get("creature_type", ""))

	var is_fiend := creature_type == "fiend"
	var actual := 0
	if not is_fiend:
		var rolled := Dice.parse_dice_string("8d10")
		var settlement := CombatAction.resolve_damage(target_entity, rolled, "psychic")
		actual = int(settlement.get("damage", 0))

	if target_entity is Character:
		target_entity.add_condition("incapacitated", 1)
	elif target_entity is Dictionary:
		var conds: Dictionary = target_entity.get("conditions", {})
		conds["incapacitated"] = 1
		target_entity["conditions"] = conds

	var target_name: String = target_entity.character_name if target_entity is Character else str(target_entity.get("name", "Target"))
	var msg := "Hurl Through Hell deals %d psychic damage to %s and incapacitates it." % [actual, target_name] if not is_fiend else "Hurl Through Hell incapacitates %s; as a Fiend, it takes no psychic damage." % target_name
	return {
		"success": true,
		"damage": actual,
		"damage_formula": "8d10" if not is_fiend else "0",
		"damage_type": "psychic",
		"is_fiend": is_fiend,
		"message": msg
	}


static func recharge_hurl_through_hell_with_slot(c: Character) -> bool:
	if c == null or not c.has_feature("fiend_hurl_through_hell"):
		return false
	var pool := "fiend_hurl_through_hell"
	if int(c.feature_uses.get(pool, 1)) > 0:
		return false
	for slot_lvl in [5, 4, 3, 2, 1]:
		var key := str(slot_lvl)
		if int(c.spell_slots.get(key, 0)) > 0:
			c.spell_slots[key] -= 1
			c.feature_uses[pool] = 1
			return true
	return false


## Pact of the Blade: bond the melee weapon in the main hand as the pact weapon.
static func bond_pact_weapon(c: Character) -> Dictionary:
	if granted(c, "pact_weapon").is_empty(): return {"success": false, "message": "Only a character with a pact weapon can bond one."}
	var weapon_id := c.inventory.get_weapon()
	var weapon := DataLoader.get_item(weapon_id)
	if weapon_id.is_empty() or str(weapon.get("type", "")) != "weapon" or int(weapon.get("range", 1)) > 1:
		return {"success": false, "message": "Hold a melee weapon in your main hand to bond it."}
	c.pact_weapon_copy_id = c.inventory.attacking_copy_id(weapon_id)
	return {"success": true, "seconds": int(granted(c, "pact_weapon").get("bond_seconds", 60)), "message": "%s bonds %s as their pact weapon." % [c.character_name, str(weapon.get("name", weapon_id))]}


## The weapon being used is the pact weapon: the bonded copy, or any held melee weapon if nothing is bonded.
static func is_pact_weapon(c: Character, weapon_data: Dictionary) -> bool:
	if granted(c, "pact_weapon").is_empty(): return false
	if str(weapon_data.get("type", "")) != "weapon" or int(weapon_data.get("range", 1)) > 1: return false
	var weapon_id := str(weapon_data.get("id", ""))
	if c.pact_weapon_copy_id.is_empty():
		return weapon_id in [c.inventory.get_weapon(), c.inventory.get_equipped(Inventory.Slot.OFFHAND)]
	return c.inventory.attacking_copy_id(weapon_id) == c.pact_weapon_copy_id


## Pact weapon damage type: normal (empty) or one of the effect's damage_type_options.
static func choose_pact_weapon_damage_type(c: Character, damage_type: String) -> bool:
	var pact := granted(c, "pact_weapon")
	if pact.is_empty():
		return false
	if not damage_type.is_empty() and damage_type not in pact.get("damage_type_options", []):
		return false
	c.pact_weapon_damage_type = damage_type
	return true


## Data-driven post-hit rider spec for Pact-slot smites (reads owned feature effects, never an invocation ID).
static func eldritch_smite_spec(c: Character) -> Dictionary:
	if c == null:
		return {}
	for effect in c.get_feature_effects("post_hit_rider"):
		if str(effect.get("slot_pool", "")) == "pact" or str(effect.get("attack", "")) == "pact_weapon":
			return effect.duplicate(true)
	var legacy := granted(c, "eldritch_smite")
	if legacy.is_empty():
		return {}
	var spec := {
		"name": str(legacy.get("name", "Eldritch Smite")),
		"attack": str(legacy.get("attack", "pact_weapon")),
		"slot_pool": str(legacy.get("slot_pool", "pact")),
		"base_dice": int(legacy.get("base_dice", 1)),
		"dice_per_slot_level": int(legacy.get("dice_per_slot_level", 1)),
		"die_sides": int(legacy.get("die_sides", 8)),
		"damage_type": str(legacy.get("damage_type", "force")),
		"joins_hit": bool(legacy.get("joins_hit", true)),
		"condition": str(legacy.get("condition", "prone")),
		"max_target_size": str(legacy.get("max_target_size", "huge")),
	}
	return spec


## Eldritch Smite: expend Pact Magic slot on pact weapon hit for (1 + slot_level)d8 force damage and prone.
## Backed by CombatAction.resolve_post_hit_rider (CXM-15).
static func resolve_eldritch_smite(attacker: Character, target_entity, slot_level: int = -1, hit_context: Dictionary = {}) -> Dictionary:
	if attacker == null or target_entity == null:
		return {"success": false, "damage": 0, "message": "Eldritch Smite is unavailable."}
	var spec := eldritch_smite_spec(attacker)
	if spec.is_empty():
		return {"success": false, "damage": 0, "message": "Eldritch Smite is unavailable."}
	return CombatAction.resolve_post_hit_rider(attacker, target_entity, spec, hit_context, {"slot_level": slot_level, "slot_pool": str(spec.get("slot_pool", "pact"))})


## Lifedrinker: expends one Hit Die to heal 1d8 + CON modifier.
static func resolve_lifedrinker_heal(c: Character) -> Dictionary:
	if c == null or not has_invocation(c, "lifedrinker"):
		return {"success": false, "healed": 0, "message": "Lifedrinker is unavailable."}
	var hit_die_sides := c._parse_hit_die(DataLoader.get_character_class("warlock").get("hit_die", "d8"))
	var con_mod := c.ability_scores.get_ability_modifier("CON")
	var roll := Dice.roll(hit_die_sides, c)
	var heal_amount := maxi(1, roll + con_mod)
	var actual := c.heal(heal_amount)
	return {
		"success": true,
		"roll": roll,
		"healed": actual,
		"message": "Lifedrinker heals %s for %d HP (roll %d + CON %d)." % [c.character_name, actual, roll, con_mod]
	}


## Repelling Blast: push target 10 feet (2 hexes) away on hit with cantrip.
static func has_repelling_blast(c: Character, cantrip_id: String = "") -> bool:
	if c == null or warlock_level(c) <= 0 or not has_invocation(c, "repelling_blast"):
		return false
	if cantrip_id.is_empty():
		return true
	for val in c.warlock_invocations:
		var parts := str(val).split(":", false, 1)
		if parts[0] == "repelling_blast" and (parts.size() == 1 or parts[1] == cantrip_id):
			return true
	return false


## Data-driven breathing medium check (e.g. underwater breathing from Gift of the Depths).
static func can_breathe_medium(c: Character, medium: String) -> bool:
	if c == null or medium.is_empty():
		return false
	if medium == "air":
		return true
	if medium == "water" and c.has_condition("breathe_water"):
		return true
	for effect in c.get_feature_effects("breathing_medium"):
		if str(effect.get("medium", "")) == medium:
			return true
	return false


static func _invocation_free_cast_pool(invocation_id: String, spell_id: String) -> String:
	return "invocation_free_cast:%s:%s" % [invocation_id, spell_id]


## Data-driven spell_free_cast lookup for selected invocations (including once-per-rest casts).
static func invocation_free_cast_spec(c: Character, spell_id: String) -> Dictionary:
	if c == null or spell_id.is_empty():
		return {}
	for effect in selected_invocation_effects(c):
		if str(effect.get("type", "")) != "spell_free_cast":
			continue
		if spell_id not in effect.get("spells", []):
			continue
		var spec := effect.duplicate(true)
		var inv_id := str(effect.get("invocation_id", "warlock_invocation"))
		spec["resource_id"] = "" if bool(effect.get("at_will", false)) else _invocation_free_cast_pool(inv_id, spell_id)
		return spec
	return {}


static func has_invocation_free_cast(c: Character, spell_id: String) -> bool:
	var spec := invocation_free_cast_spec(c, spell_id)
	if spec.is_empty():
		return false
	if bool(spec.get("at_will", false)):
		return true
	var pool := str(spec.get("resource_id", ""))
	return int(c.feature_uses.get(pool, int(spec.get("uses", 1)))) > 0


static func spend_invocation_free_cast(c: Character, spell_id: String) -> bool:
	var spec := invocation_free_cast_spec(c, spell_id)
	if spec.is_empty():
		return false
	if bool(spec.get("at_will", false)):
		return true
	var pool := str(spec.get("resource_id", ""))
	var remaining := int(c.feature_uses.get(pool, int(spec.get("uses", 1))))
	if remaining <= 0:
		return false
	c.feature_uses[pool] = remaining - 1
	return true


static func restore_invocation_free_casts(c: Character, rest_kind: String = "long_rest") -> void:
	if c == null:
		return
	for effect in selected_invocation_effects(c):
		if str(effect.get("type", "")) != "spell_free_cast" or bool(effect.get("at_will", false)):
			continue
		var uses_per := str(effect.get("uses_per", "long_rest"))
		if rest_kind == "short_rest" and uses_per not in ["short_rest", "short_or_long_rest"]:
			continue
		var inv_id := str(effect.get("invocation_id", "warlock_invocation"))
		var max_uses := int(effect.get("uses", 1))
		for spell_id in effect.get("spells", []):
			c.feature_uses[_invocation_free_cast_pool(inv_id, str(spell_id))] = max_uses


## Data-driven feat-grant invocation slots (e.g. Lessons of the First Ones -> Origin feat).
static func invocation_feat_grant_slots(c: Character) -> Array[Dictionary]:
	var slots: Array[Dictionary] = []
	if c == null:
		return slots
	var counts := {}
	for effect in selected_invocation_effects(c):
		if str(effect.get("type", "")) != "feat_grant_choice":
			continue
		var inv_id := str(effect.get("invocation_id", "warlock_invocation"))
		var category := str(effect.get("category", "origin"))
		var count := maxi(1, int(effect.get("count", 1)))
		for _i in range(count):
			var idx := int(counts.get(inv_id, 0))
			counts[inv_id] = idx + 1
			slots.append({
				"slot_id": "invocation_feat:%s:%d" % [inv_id, idx],
				"invocation_id": inv_id,
				"category": category,
			})
	return slots


static func pending_invocation_feat_slots(c: Character) -> Array[Dictionary]:
	var pending: Array[Dictionary] = []
	if c == null:
		return pending
	for slot in invocation_feat_grant_slots(c):
		if not c.feature_choices.has(str(slot.slot_id)):
			pending.append(slot)
	return pending


static func invocation_feat_options(c: Character, category: String = "origin") -> Array[String]:
	if c == null:
		return []
	return FeatRules.options(c, category)


static func choose_invocation_feat(c: Character, feat_id: String, picks: Dictionary = {}) -> Dictionary:
	var pending := pending_invocation_feat_slots(c)
	if pending.is_empty():
		return {"success": false, "message": "No invocation feat choice is pending."}
	var slot: Dictionary = pending[0]
	var slot_id := str(slot.slot_id)
	var category := str(slot.category)
	var picked := FeatRules.selection(feat_id)
	var chosen_id := str(picked.feat_id)
	var parameter := str(picked.parameter)
	var error := FeatRules.eligibility_error(c, chosen_id, category, parameter)
	if error.is_empty():
		error = FeatRules.proficiency_picks_error(c, chosen_id, picks)
	if error.is_empty():
		error = FeatRules.spell_picks_error(chosen_id, parameter, picks)
	if not error.is_empty():
		return {"success": false, "message": error}
	c.feature_choices[slot_id] = [FeatRules.PREFIX + chosen_id + ("|" + parameter if not parameter.is_empty() else "")]
	FeatRules._grant_picks(c, chosen_id, slot_id, picks)
	FeatRules._grant_spells(c, chosen_id, parameter, slot_id, picks)
	OwnedFeatureSources.sync(c)
	return {"success": true, "slot_id": slot_id, "feat_id": feat_id, "message": "%s gained." % FeatRules.label(feat_id)}


## Data-driven familiar investment helpers (reads granted `familiar_investment` effect).
static func familiar_investment_spec(owner: Character) -> Dictionary:
	return granted(owner, "familiar_investment")


static func choose_familiar_movement_mode(owner: Character, mode: String) -> bool:
	var spec := familiar_investment_spec(owner)
	if spec.is_empty() or mode not in spec.get("movement_modes", []):
		return false
	owner.feature_uses["familiar_investment_movement_mode"] = mode
	return true


static func apply_familiar_investment(owner: Character, familiar: Character) -> Dictionary:
	var spec := familiar_investment_spec(owner)
	if spec.is_empty() or familiar == null:
		return {"applied": false}
	var modes: Array = spec.get("movement_modes", [])
	var chosen_mode := str(owner.feature_uses.get("familiar_investment_movement_mode", ""))
	if chosen_mode.is_empty() or chosen_mode not in modes:
		chosen_mode = str(modes[0]) if not modes.is_empty() else ""
	var speed_feet := int(spec.get("movement_speed_feet", 40))
	if not chosen_mode.is_empty() and speed_feet > 0:
		familiar.movement_speeds_feet[chosen_mode] = maxi(int(familiar.movement_speeds_feet.get(chosen_mode, 0)), speed_feet)
	var save_dc := familiar_save_dc(owner, 0)
	if save_dc > 0:
		familiar.feature_uses["familiar_save_dc_override"] = save_dc
	return {
		"applied": true,
		"movement_mode": chosen_mode,
		"movement_speed_feet": speed_feet,
		"save_dc": save_dc,
	}


static func familiar_save_dc(owner: Character, base_dc: int = 0) -> int:
	var spec := familiar_investment_spec(owner)
	if not spec.is_empty() and bool(spec.get("use_owner_spell_save_dc", false)):
		return owner.get_spell_save_dc()
	return base_dc


static func familiar_command_attack_cost(owner: Character) -> String:
	var spec := familiar_investment_spec(owner)
	return str(spec.get("command_attack_action_cost", "")) if not spec.is_empty() else ""


static func choose_familiar_damage_type(owner: Character, damage_type: String) -> bool:
	var spec := familiar_investment_spec(owner)
	if spec.is_empty():
		return false
	if not damage_type.is_empty() and damage_type not in spec.get("damage_type_options", []):
		return false
	owner.feature_uses["familiar_investment_damage_type"] = damage_type
	return true


static func resolve_familiar_attack_damage_type(owner: Character, base_damage_type: String) -> String:
	var spec := familiar_investment_spec(owner)
	if spec.is_empty():
		return base_damage_type
	var chosen := str(owner.feature_uses.get("familiar_investment_damage_type", ""))
	if chosen.is_empty() or chosen not in spec.get("damage_type_options", []):
		return base_damage_type
	var replaces: Array = spec.get("replaces_damage_types", [])
	if replaces.is_empty() or base_damage_type in replaces:
		return chosen
	return base_damage_type


static func grant_familiar_damage_resistance(owner: Character, familiar_entity, incoming_damage: int, owner_reaction_available: bool = true) -> Dictionary:
	var spec := familiar_investment_spec(owner)
	if spec.is_empty() or not bool(spec.get("resistance_reaction", false)):
		return {"success": false, "damage": incoming_damage, "reaction_spent": false, "resistance_granted": false}
	if owner == null or not owner.is_alive or CombatAction.is_incapacitated(owner) or not owner_reaction_available or familiar_entity == null:
		return {"success": false, "damage": incoming_damage, "reaction_spent": false, "resistance_granted": false}
	var halved := floori(float(maxi(0, incoming_damage)) / 2.0)
	return {"success": true, "damage": halved, "reaction_spent": true, "resistance_granted": true}

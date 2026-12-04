## Bounded production rules for Druid Wild Shape.
## Form statistics stay data-driven; only the rules that change Character state live here.
class_name DruidRules
extends RefCounted

const KNOWN_FORMS_CHOICE_ID := "druid_wild_shape_forms"
const FORM_REPLACEMENT_RESOURCE_ID := "druid_wild_shape_form_replacement"
const WILD_COMPANION_FORM_KEY := "druid_wild_companion_form"


static func wild_companion_forms() -> Array[Dictionary]:
	var forms: Array[Dictionary] = []
	for form in DataLoader.get_character_class("druid").get("wild_shape_forms", []):
		if form.get("wild_companion", false): forms.append(form.duplicate(true))
	return forms


static func wild_companion_state(character: Character) -> Dictionary:
	if character == null or character.class_id != "druid" or not character.has_feature("druid_wild_companion"):
		return {}
	var form_id := str(character.feature_uses.get(WILD_COMPANION_FORM_KEY, ""))
	var form := form_data(form_id)
	if not form.get("wild_companion", false):
		return {}
	if bool(FamiliarRules.state(character).get("pocket", false)):
		return {}
	return form


static func nature_magician_options(character: Character) -> Array[Dictionary]:
	var options: Array[Dictionary] = []
	if character == null or character.class_id != "druid" or character.level < 20 or not character.has_feature("druid_nature_magician") or character.feature_uses.get("druid_nature_magician", 0) <= 0:
		return options
	var wild_shape_uses := int(character.feature_uses.get("druid_wild_shape_uses", 0))
	var slot_table: Dictionary = DataLoader.get_character_class("druid").get("spell_slots_by_character_level", {})
	var capacities: Array = slot_table.get(str(character.level), [])
	for uses in range(1, mini(4, wild_shape_uses) + 1):
		var spell_level := uses * 2
		if spell_level > 9 or spell_level > capacities.size():
			continue
		var capacity := int(capacities[spell_level - 1])
		var available := int(character.spell_slots.get(str(spell_level), 0))
		if capacity > available:
			options.append({"uses": uses, "spell_level": spell_level})
	return options


static func use_nature_magician(character: Character, uses: int) -> Dictionary:
	var option: Dictionary = {}
	for candidate in nature_magician_options(character):
		if int(candidate.get("uses", 0)) == uses:
			option = candidate
			break
	if option.is_empty() or not character.use_feature("druid_nature_magician"):
		return {"success": false, "message": "Nature Magician is unavailable or cannot create that spell slot."}
	var wild_key := "druid_wild_shape_uses"
	character.feature_uses[wild_key] = int(character.feature_uses.get(wild_key, 0)) - uses
	var slot_key := str(option["spell_level"])
	character.spell_slots[slot_key] = int(character.spell_slots.get(slot_key, 0)) + 1
	return {"success": true, "uses": uses, "spell_level": int(option["spell_level"]), "message": "Nature Magician converts %d Wild Shape use%s into a level %d spell slot." % [uses, "" if uses == 1 else "s", int(option["spell_level"])]}


static func summon_wild_companion(character: Character, form_id: String, cost: String) -> Dictionary:
	if character == null or character.class_id != "druid" or not character.has_feature("druid_wild_companion"):
		return {"success": false, "message": "Wild Companion is unavailable."}
	if not character.is_alive or CombatAction.is_incapacitated(character):
		return {"success": false, "message": "You cannot summon a familiar right now."}
	var form := form_data(form_id)
	if not form.get("wild_companion", false):
		return {"success": false, "message": "Choose a supported familiar form."}
	if cost == "wild_shape":
		if int(character.feature_uses.get("druid_wild_shape_uses", 0)) <= 0 or not character.use_feature("druid_wild_shape"):
			return {"success": false, "message": "No Wild Shape uses remain."}
	elif cost == "spell_slot":
		var slot_level := 0
		for key in character.spell_slots:
			if int(character.spell_slots[key]) > 0 and (slot_level == 0 or int(key) < slot_level):
				slot_level = int(key)
		if not SpellSlotRules.spend(character, "ordinary", slot_level):
			return {"success": false, "message": "No spell slots remain."}
	else:
		return {"success": false, "message": "Choose a spell slot or Wild Shape use."}
	FamiliarRules.create(character, form_id)
	return {"success": true, "form": form, "message": "Wild Companion summons a Fey %s." % str(form.name)}


static func form_options(character: Character) -> Array[Dictionary]:
	var options: Array[Dictionary] = []
	if character == null:
		return options
	for form_id in known_form_ids(character):
		var form := form_data(form_id)
		if not form.is_empty() and is_eligible_form(character, form):
			options.append(form)
	return options


static func eligible_form_options(character: Character) -> Array[Dictionary]:
	var options: Array[Dictionary] = []
	if character == null or character.class_id != "druid" or character.get_class_level("druid") < 2:
		return options
	var class_data := DataLoader.get_character_class("druid")
	for form in class_data.get("wild_shape_forms", []):
		if not form is Dictionary or not is_eligible_form(character, form):
			continue
		options.append(form)
	return options


static func is_eligible_form(character: Character, form: Dictionary) -> bool:
	return character != null and character.class_id == "druid" and form_allowed_at_level(form, character.get_class_level("druid"))


static func form_allowed_at_level(form: Dictionary, level: int) -> bool:
	if level < 2: return false
	if str(form.get("creature_type", "")).to_lower() != "beast" or bool(form.get("is_swarm", false)):
		return false
	var max_cr := 0.25 if level < 4 else (0.5 if level < 8 else 1.0)
	var cr := float(form.get("challenge_rating", 99.0))
	return cr >= 0.0 and cr <= max_cr and (level >= 8 or int(form.get("fly_speed_feet", form.get("fly_speed", 0))) == 0)


static func known_form_capacity(character: Character) -> int:
	if character == null or character.class_id != "druid": return 0
	var level := character.get_class_level("druid")
	return form_capacity_at_level(level) if level >= 2 else 0


static func form_capacity_at_level(level: int) -> int:
	return 4 if level < 4 else (6 if level < 8 else 8)


static func saved_choices_error(dto: Dictionary, class_id: String, level: int) -> String:
	var uses: Dictionary = dto.get("feature_uses", {}) if dto.get("feature_uses", {}) is Dictionary else {}
	var choices: Dictionary = dto.feature_choices if dto.has("feature_choices") else {}
	if not choices.has(KNOWN_FORMS_CHOICE_ID) and not uses.has(FORM_REPLACEMENT_RESOURCE_ID): return ""
	if class_id != "druid" or level < 2: return "Wild Shape choices require Druid level 2"
	var known: Variant = choices.get(KNOWN_FORMS_CHOICE_ID, [])
	if not known is Array or known.size() > form_capacity_at_level(level): return "Wild Shape known forms exceed the class limit"
	var seen := {}
	for id in known:
		if not id is String or seen.has(id) or not form_allowed_at_level(form_data(id), level): return "Wild Shape known form is invalid or duplicated"
		seen[id] = true
	if not Character._saved_integer(uses.get(FORM_REPLACEMENT_RESOURCE_ID, 0), 0, 1): return "Wild Shape Long Rest replacement is invalid"
	return ""


static func known_form_ids(character: Character) -> Array[String]:
	var ids: Array[String] = []
	if character == null:
		return ids
	var saved: Variant = character.feature_choices.get(KNOWN_FORMS_CHOICE_ID, [])
	if not saved is Array:
		return ids
	for value in saved:
		if ids.size() >= known_form_capacity(character):
			break
		var id := str(value)
		var form := form_data(id)
		if not id.is_empty() and id not in ids and not form.is_empty() and is_eligible_form(character, form):
			ids.append(id)
	return ids


static func pending_known_form_count(character: Character) -> int:
	return maxi(0, known_form_capacity(character) - known_form_ids(character).size())


static func learn_form(character: Character, form_id: String) -> bool:
	if character == null or character.class_id != "druid" or pending_known_form_count(character) <= 0:
		return false
	if form_id in known_form_ids(character):
		return false
	var form := form_data(form_id)
	if form.is_empty() or not is_eligible_form(character, form):
		return false
	var choices := known_form_ids(character)
	choices.append(form_id)
	character.feature_choices[KNOWN_FORMS_CHOICE_ID] = choices
	return true


static func replace_known_form(character: Character, old_form_id: String, new_form_id: String) -> bool:
	if character == null or character.class_id != "druid" or known_form_ids(character).is_empty():
		return false
	if int(character.feature_uses.get(FORM_REPLACEMENT_RESOURCE_ID, 0)) < 1:
		return false
	var choices := known_form_ids(character)
	var index := choices.find(old_form_id)
	var replacement := form_data(new_form_id)
	if index < 0 or old_form_id == new_form_id or replacement.is_empty() or not is_eligible_form(character, replacement):
		return false
	if new_form_id in choices:
		return false
	choices[index] = new_form_id
	character.feature_choices[KNOWN_FORMS_CHOICE_ID] = choices
	character.feature_uses[FORM_REPLACEMENT_RESOURCE_ID] = int(character.feature_uses[FORM_REPLACEMENT_RESOURCE_ID]) - 1
	return true


static func wild_resurgence_state(character: Character) -> Dictionary:
	if character == null or character.class_id != "druid" or not character.has_feature("druid_wild_resurgence"):
		return {}
	var wild_uses := int(character.feature_uses.get("druid_wild_shape_uses", 0))
	if wild_uses <= 0:
		if int(character.feature_uses.get("druid_wild_resurgence", 0)) <= 0:
			return {}
		var sources := SpellSlotRules.pool_rows(character).filter(func(row): return int(row.remaining) > 0)
		var levels: Array[int] = []
		for row in sources:
			if int(row.level) not in levels:
				levels.append(int(row.level))
		levels.sort()
		return {"mode": "slot_to_wild_shape", "spell_slots": levels, "slot_sources": sources} if not sources.is_empty() else {}
	if bool(character.feature_uses.get("druid_wild_resurgence_long_rest_used", false)) or not SpellSlotRules.can_create(character, 1, 1):
		return {}
	return {"mode": "wild_shape_to_slot", "spell_level": 1}


static func use_wild_resurgence(character: Character, slot_level: int = 0, slot_pool_id: String = "ordinary") -> Dictionary:
	var state := wild_resurgence_state(character)
	if state.is_empty():
		return {"success": false, "message": "Wild Resurgence is not available right now."}
	var mode := str(state.get("mode", ""))
	if mode == "slot_to_wild_shape":
		var allowed_slots: Array = state.get("spell_slots", [])
		if slot_level not in allowed_slots:
			return {"success": false, "message": "Choose an available spell slot."}
		if not SpellSlotRules.spend(character, slot_pool_id, slot_level):
			return {"success": false, "message": "The selected spell slot is no longer available."}
		character.feature_uses["druid_wild_shape_uses"] = 1
		character.feature_uses["druid_wild_resurgence"] = 0
		return {"success": true, "mode": mode, "slot_level": slot_level, "message": "Wild Resurgence restores one Wild Shape use by spending a level %d spell slot." % slot_level}
	if mode == "wild_shape_to_slot" and slot_level == 0:
		if not character.use_feature("druid_wild_shape"):
			return {"success": false, "message": "No Wild Shape uses remain."}
		SpellSlotRules.create(character, 1)
		character.feature_uses["druid_wild_resurgence_long_rest_used"] = true
		return {"success": true, "mode": mode, "slot_level": 1, "message": "Wild Resurgence restores a level 1 spell slot by spending one Wild Shape use."}
	return {"success": false, "message": "Wild Resurgence option is invalid."}


static func form_data(form_id: String) -> Dictionary:
	for form in DataLoader.get_character_class("druid").get("wild_shape_forms", []):
		if form is Dictionary and str(form.get("id", "")) == form_id:
			return form.duplicate(true)
	return {}


static func validate_form(character: Character, form_id: String) -> Dictionary:
	if character == null or character.class_id != "druid" or not character.has_feature("druid_wild_shape"):
		return {"success": false, "message": "Only a Druid with Wild Shape can transform."}
	for form in form_options(character):
		if str(form.get("id", "")) == form_id:
			return {"success": true, "form": form}
	return {"success": false, "message": "That Beast form is not one of your eligible learned forms."}


static func equipment_options(character: Character, form: Dictionary, host: SpellCastContext = null) -> Array:
	var options := ["merged"]
	if worn_error(character, form).is_empty(): options.append("worn")
	if not drop_plan(character, form, host).has("error"): options.append("dropped")
	return options


static func worn_error(character: Character, form: Dictionary) -> String:
	character.inventory.copies.sync(character.inventory)
	if character.inventory.copies.equipped.is_empty(): return ""
	return "" if equipment_body_fits(character, form) else "That form cannot wear your current equipment."


static func equipment_body_fits(character: Character, form: Dictionary) -> bool:
	var native_size := str(DataLoader.get_race(character.race_id).get("size", "medium")).to_lower()
	return form.get("wear_ordinary_equipment", false) and native_size == form.get("size", "")


static func drop_plan(character: Character, form: Dictionary, host: SpellCastContext) -> Dictionary:
	var plan := FormEquipmentGroundRules.plan(character, host, true)
	if not plan.has("error") and plan.slots.size() != character.inventory.copies.equipped.size() and not worn_error(character, form).is_empty():
		return {"error": "Equipment that cannot be removed would not fit this form."}
	return plan


static func transform(character: Character, form_id: String, equipment: String = "merged", host: SpellCastContext = null) -> Dictionary:
	var validation := validate_form(character, form_id)
	if not validation.get("success", false):
		return validation
	if not character.is_alive or CombatAction.is_incapacitated(character):
		return {"success": false, "message": "You cannot use Wild Shape right now."}
	var lock_error := ActorProjectionRules.shape_change_error(character)
	if not lock_error.is_empty(): return {"success": false, "message": lock_error}
	if ActorProjectionRules.is_projected(character) or not ActorProjectionRules.spell_shape_source(character).is_empty():
		return {"success": false, "message": "You are already in another form."}
	var form: Dictionary = validation.form
	var error := ActorProjectionRules.space_error(character, str(form.size), host)
	var ground_plan: Dictionary = {}
	if error.is_empty():
		match equipment:
			"worn": error = worn_error(character, form)
			"dropped":
				ground_plan = drop_plan(character, form, host)
				error = str(ground_plan.get("error", ""))
			"merged": pass
			_: error = "Choose a legal equipment policy."
	if not error.is_empty(): return {"success": false, "message": error}
	if not character.use_feature("druid_wild_shape"):
		return {"success": false, "message": "No Wild Shape uses remain."}
	if is_shaped(character): revert(character)
	var original := ActorProjectionRules.body_snapshot(character)
	var receipt := ActorProjectionRules._route_equipment(character, equipment, ground_plan, true)
	character.wild_shape_state = {
		"form_id": form_id,
		"original_ability_scores": original.ability_scores,
		"original_speed": original.speed,
		"original_movement_speeds": original.movement_speeds,
		"equipment_mode": equipment,
		"merged_copies": receipt.merged,
		"dropped_copies": receipt.dropped,
		"remaining_seconds": character.get_class_level("druid") * 1800,
	}
	ActorProjectionRules.apply_body(character, form.ability_scores, floori(float(form.speed_feet) / 5.0), true)
	character.movement_speeds_feet.clear()
	for mode in ["climb", "swim", "fly", "burrow"]:
		character.set_movement_speed_feet(mode, int(form.get("%s_speed_feet" % mode, form.get("fly_speed", 0) if mode == "fly" else 0)))
	for feature in form.get("action_resources", []):
		if feature is Dictionary and not str(feature.get("id", "")).is_empty():
			ResourcePoolRules.acquire(character, feature, "wild_shape:%s:%s" % [form_id, str(feature.id)])
	var granted := character.get_class_level("druid")
	if granted > character.temp_hp:
		character.temp_hp = granted
	return {"success": true, "form": form, "temporary_hp": character.temp_hp, "granted": granted}


static func revert(character: Character) -> bool:
	if not is_shaped(character):
		return false
	var state := character.wild_shape_state
	ActorProjectionRules.restore_body(character, {
		"ability_scores": state.get("original_ability_scores", {}),
		"speed": state.get("original_speed", character.speed),
		"movement_speeds": state.get("original_movement_speeds", {}),
	})
	for source_id in character.numeric_resource_pools.keys().duplicate():
		if str(source_id).begins_with("wild_shape:"):
			character.numeric_resource_pools.erase(source_id)
	character.wild_shape_state.clear()
	character._recalculate_ac()
	return true


static func advance_time(character: Character, seconds: int) -> void:
	if not is_shaped(character) or seconds <= 0: return
	var remaining := int(character.wild_shape_state.get("remaining_seconds", character.get_class_level("druid") * 1800)) - seconds
	if remaining <= 0:
		revert(character)
	else:
		character.wild_shape_state["remaining_seconds"] = remaining


static func restore_saved_form(character: Character, saved_state: Variant) -> void:
	character.wild_shape_state.clear()
	if not saved_state is Dictionary or saved_state.is_empty():
		return
	var form_id := str(saved_state.get("form_id", ""))
	var form := form_data(form_id)
	var original_scores: Variant = saved_state.get("original_ability_scores", {})
	var original_speed: Variant = saved_state.get("original_speed", null)
	if character.class_id != "druid" or form.is_empty() or not original_scores is Dictionary or original_scores.size() != 6 or not (original_speed is int or original_speed is float):
		if original_scores is Dictionary and original_scores.size() == 6:
			var restored_scores := AbilityScores.new()
			restored_scores.from_dict(original_scores)
			character.ability_scores = restored_scores
		if original_speed is int or original_speed is float:
			character.speed = maxi(0, int(original_speed))
		return
	character.wild_shape_state = saved_state.duplicate(true)
	if not character.wild_shape_state.has("remaining_seconds"):
		character.wild_shape_state["remaining_seconds"] = character.get_class_level("druid") * 1800
	if not character.wild_shape_state.has("original_movement_speeds"):
		character.wild_shape_state["original_movement_speeds"] = {}


static func saved_error(dto: Dictionary) -> String:
	var state: Variant = dto.get("wild_shape_state", {})
	if not state is Dictionary: return "invalid saved Wild Shape state"
	if state.is_empty(): return ""
	# Earlier saves have no timer or drop receipt. Keep their saved body and gear.
	if not state.has("remaining_seconds"): return ""
	var form_id := str(state.get("form_id", ""))
	var level := int(dto.get("class_levels", {}).get("druid", dto.get("level", 0)))
	var form := form_data(form_id)
	if dto.get("class_id", "") != "druid" or level < 2 or form.is_empty(): return "invalid saved Wild Shape source"
	if not Character._saved_integer(state.remaining_seconds, 1, level * 1800):
		return "invalid saved Wild Shape duration"
	var scores: Variant = state.get("original_ability_scores")
	if not scores is Dictionary or scores.size() != 6 or AbilityScores.ABILITIES.any(func(a): return not Character._saved_integer(scores.get(a), 1, 30)):
		return "invalid saved original Wild Shape scores"
	if not Character._saved_integer(state.get("original_speed"), 0, 60):
		return "invalid saved original Wild Shape speed"
	var movement: Variant = state.get("original_movement_speeds")
	if not movement is Dictionary or movement.values().any(func(n): return not Character._saved_integer(n, 0, 600)):
		return "invalid saved original Wild Shape movement"
	var policy := str(state.get("equipment_mode", ""))
	if policy not in ActorProjectionRules.EQUIPMENT: return "invalid saved Wild Shape equipment policy"
	for key in ["merged_copies", "dropped_copies"]:
		var ids: Variant = state.get(key, [])
		if not ids is Array or ids.size() > Inventory.MAX_BACKPACK_SIZE + Inventory.Slot.size() or ids.any(func(id): return not id is String or id.is_empty()):
			return "invalid saved Wild Shape equipment copies"
		if ids.size() != ActorProjectionRules._unique(ids).size() or (key != policy + "_copies" and not ids.is_empty()):
			return "saved Wild Shape equipment disagrees with the chosen policy"
	return ""


static func is_shaped(character: Character) -> bool:
	return character != null and not character.wild_shape_state.is_empty()


static func current_form(character: Character) -> Dictionary:
	return form_data(str(character.wild_shape_state.get("form_id", ""))) if is_shaped(character) else {}


static func current_attack_profiles(character: Character) -> Array[Dictionary]:
	var form := current_form(character)
	var out: Array[Dictionary] = []
	for attack in form.get("attacks", []):
		if not attack is Dictionary: continue
		var profile := {
			"id": str(attack.get("id", "wild_shape_%s_%s" % [str(form.get("id", "beast")), str(attack.get("name", "attack")).to_snake_case()])),
			"name": str(attack.get("name", "Beast Attack")),
			"type": "weapon",
			"weapon_type": "simple",
			"ability": str(attack.get("ability", "STR")),
			"attack_bonus_override": int(attack.get("attack_bonus", 0)),
			"damage": str(attack.get("damage", "1d4")),
			"damage_type": str(attack.get("damage_type", "bludgeoning")),
			"range": maxi(1, int(ceil(float(attack.get("range_feet", 5)) / 5.0))),
			"fixed_damage": bool(attack.get("fixed_damage", false)),
			"long_range": maxi(1, ceili(float(attack.get("long_range_feet", attack.get("range_feet", 5))) / 5.0)),
			"is_ranged": bool(attack.get("ranged", false)),
			"properties": [],
			"wild_shape_attack": attack.duplicate(true)
		}
		if attack.has("resource_pool_id"): profile["resource_pool_id"] = str(attack.resource_pool_id)
		out.append(profile)
	return out


static func current_attack_profile(character: Character) -> Dictionary:
	var profiles := current_attack_profiles(character)
	return profiles[0] if not profiles.is_empty() else {}


static func current_multiattack(character: Character) -> Dictionary:
	var multi: Variant = current_form(character).get("multiattack", {})
	return multi.duplicate(true) if multi is Dictionary else {}


static func current_actions(character: Character) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for action in current_form(character).get("actions", []):
		if action is Dictionary: out.append(action.duplicate(true))
	return out


static func form_action_available(character: Character, entry: Dictionary) -> bool:
	return SharedActorAction.available(character, entry)


static func pack_tactics_advantage(character: Character, target: Dictionary, allies: Array) -> bool:
	if "pack_tactics" not in current_form(character).get("traits", []):
		return false
	var target_hex: Vector2i = target.get("hex_position", Vector2i.ZERO)
	for ally in allies:
		var ally_character: Character = ally.get("character")
		if ally_character == null or ally_character == character or not ally_character.is_alive or CombatAction.is_incapacitated(ally_character):
			continue
		if HexUtils.get_distance(target_hex, ally.get("hex_position", Vector2i.ZERO)) <= 1:
			return true
	return false


static func apply_attack_effects(character: Character, target: Dictionary, weapon: Dictionary, result: Dictionary) -> void:
	if not bool(result.get("hit", false)) or not weapon.has("wild_shape_attack") or not target.get("is_alive", false):
		return
	var attack: Dictionary = weapon.get("wild_shape_attack", {})
	var bonus_formula := str(attack.get("bonus_damage", ""))
	if not bonus_formula.is_empty():
		var bonus_type := str(attack.get("bonus_damage_type", "poison"))
		var rolled := Dice.parse_dice_string(bonus_formula, {}, character)
		var actual := int(CombatAction.resolve_damage(target, rolled, bonus_type)["damage"])
		result["damage"] = int(result.get("damage", 0)) + actual
		result.get_or_add("damage_components", []).append({"label": "%s (%s)" % [str(attack.get("name", "Beast attack")), bonus_type.capitalize()], "value": actual, "type": bonus_type, "formula": bonus_formula})
		result["message"] = str(result.get("message", "")) + " %s adds %d %s damage." % [str(attack.get("name", "Beast attack")), actual, bonus_type]
	if not target.get("is_alive", false):
		return
	var knock_prone_size := str(attack.get("knock_prone_size", ""))
	if not knock_prone_size.is_empty() and _size_rank(str(target.get("size", "medium"))) <= _size_rank(knock_prone_size):
		var conditions: Dictionary = target.get("conditions", {})
		conditions["prone"] = 1
		target["conditions"] = conditions
		result["message"] = str(result.get("message", "")) + " The target is knocked Prone."


static func _size_rank(size: String) -> int:
	return {"tiny": 0, "small": 1, "medium": 2, "large": 3, "huge": 4, "gargantuan": 5}.get(size.to_lower(), 2)


static func armor_class(character: Character) -> int:
	var form := current_form(character)
	if form.is_empty():
		return -1
	var ac := int(form.get("armor_class", 10)) + character.trained_shield_bonus()
	if not character.worn_armor_id().is_empty():
		ac = maxi(ac, character._equipment_base_ac())
	return SpellEffects.effective_ac(character, ac + character.get_modifier("stat", "AC") + SourceBenefitRules.total(character, "AC") + character.inventory.magic_item_saving_bonus(character.character_id) + (5 if character.has_condition("shield") else 0))


static func can_cast_spells(character: Character) -> bool:
	return not is_shaped(character) or character.class_id == "druid" and character.get_class_level("druid") >= 18 and character.has_feature("druid_beast_spells")


static func can_cast_spell(character: Character, spell_data: Dictionary) -> bool:
	if not can_cast_spells(character):
		return false
	if not is_shaped(character):
		return true
	return Inventory.material_is_substitutable(spell_data)


static func ignores_free_material_components(character: Character, spell_data: Dictionary) -> bool:
	return is_shaped(character) and character.class_id == "druid" and character.get_class_level("druid") >= 18 and character.has_feature("druid_beast_spells") and can_cast_spell(character, spell_data)


static func revert_for_incapacitation(character: Character) -> void:
	if is_shaped(character) and (CombatAction.is_incapacitated(character) or not character.is_alive):
		revert(character)

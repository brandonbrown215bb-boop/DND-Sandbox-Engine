## Batch 051 (card Q-20261021-004820-aaf1): ordinary feat acquisition.
## SRD 5.2.1 p.83: a background gives a specified Origin feat at creation.
## SRD 5.2.1 class "Ability Score Improvement" features (e.g. p.29): you gain the
## Ability Score Improvement feat or another feat of your choice for which you qualify.
## SRD 5.2.1 p.87 "Parts of a Feat": every feat has a category; you must meet
## its prerequisite (a level, an ability score); a feat can be taken only once
## unless it is Repeatable.
class_name FeatRules
extends RefCounted

const CATEGORIES := ["origin", "general", "fighting_style", "epic_boon"]
const PREFIX := "feat:"

static func definition_error(data: Dictionary) -> String:
	if "|" in str(data.get("id", "")): return "Feat ids cannot contain '|'"
	if str(data.get("category", "")) not in CATEGORIES: return "Feat category must be origin, general, fighting_style or epic_boon"
	if data.has("initiative"):
		var initiative: Variant = data.initiative
		if not initiative is Dictionary or initiative.is_empty(): return "Feat initiative must be an object"
		for key in initiative:
			if str(key) not in ["proficiency", "willing_exchange"] or not initiative[key] is bool: return "Feat initiative supports boolean proficiency and willing_exchange only"
	if data.has("repeatable") and not data.repeatable is bool: return "Feat repeatable must be a boolean"
	if data.has("effects_pending") and not data.effects_pending is bool: return "Feat effects_pending must be a boolean"
	if data.has("weapon_damage_roll_choice"):
		var policy: Variant = data.weapon_damage_roll_choice
		if not policy is Dictionary or policy.size() != 2 or not FeatureModeRules._int(policy.get("rolls", null), 2, 2) or policy.get("uses_per", "") != "turn": return "weapon_damage_roll_choice requires two rolls once per turn"
	if bool(data.get("repeatable", false)) and not data.get("features", []).is_empty(): return "A repeatable feat cannot own mode/upgrade features (their ids would collide)"
	var pre: Variant = data.get("prerequisite", {})
	if not pre is Dictionary: return "Feat prerequisite must be an object"
	for key in pre:
		if str(key) not in ["level", "abilities_any", "class_levels", "features_any"]: return "Feat prerequisite contains an unsupported requirement"
	if pre.has("level") and not FeatureModeRules._int(pre.level, 1, 20): return "Feat prerequisite level must be 1-20"
	if pre.has("abilities_any"):
		var any: Variant = pre.abilities_any
		if not any is Dictionary or any.is_empty(): return "Feat abilities_any must map abilities to minimum scores"
		for ability in any:
			if str(ability) not in AbilityScores.ABILITIES or not FeatureModeRules._int(any[ability], 1, 30): return "Feat abilities_any must map abilities to minimum scores"
	if pre.has("class_levels"):
		var classes: Variant = pre.class_levels
		if not classes is Dictionary or classes.is_empty(): return "Feat class_levels must map class ids to minimum levels"
		for class_id in classes:
			if DataLoader.get_character_class(str(class_id)).is_empty() or not FeatureModeRules._int(classes[class_id], 1, 20): return "Feat class_levels contains an invalid class or level"
	if pre.has("features_any"):
		var features: Variant = pre.features_any
		if not features is Array or features.is_empty(): return "Feat features_any must be a non-empty list"
		for feature_id in features:
			if not feature_id is String or str(feature_id).is_empty(): return "Feat features_any entries must be feature ids"
	if data.has("fighting_style") != (str(data.get("category", "")) == "fighting_style"): return "Only Fighting Style feats declare fighting_style, and they must"
	if data.has("fighting_style") and str(data.fighting_style) not in FighterRules.STYLES: return "fighting_style must be a supported style"
	if data.has("grip_benefits"):
		var benefits: Variant = data.grip_benefits
		if not benefits is Array or benefits.is_empty() or benefits.size() != DataLoader._unique_count(benefits) or benefits.any(func(benefit): return benefit not in ["unarmed_hit_grip", "grip_attack_advantage", "grip_drag_same_size_free"]):
			return "grip_benefits contains an unsupported benefit"
	if data.has("ability_increase"):
		if data.get("category") != "general": return "ability_increase requires a General feat"
		var increase: Variant = data.ability_increase
		if not increase is Array or increase.is_empty() or data.has("repeatable_parameter_options") or bool(data.get("repeatable", false)) or increase.size() != DataLoader._unique_count(increase) or increase.any(func(ability): return ability not in AbilityScores.ABILITIES):
			return "ability_increase must list distinct abilities for a one-time +1 choice"
	if data.has("repeatable_parameter_options"):
		var parameters: Variant = data.repeatable_parameter_options
		if not bool(data.get("repeatable", false)) or not parameters is Array or parameters.is_empty(): return "repeatable_parameter_options requires a repeatable feat and a non-empty list"
		var seen := {}
		for parameter in parameters:
			if not parameter is String or str(parameter).is_empty() or "|" in str(parameter) or seen.has(str(parameter)): return "Repeatable feat parameters must be unique non-empty strings without '|'"
			seen[str(parameter)] = true
	if data.has("proficiency_choices"):
		var choice: Variant = data.proficiency_choices
		if not choice is Dictionary or not FeatureModeRules._int(choice.get("pick", null), 1, 20): return "proficiency_choices requires a pick of 1-20"
		for key in choice:
			if str(key) not in ["pick", "skills", "tools"]: return "proficiency_choices supports pick, skills and tools only"
		var skills: Variant = choice.get("skills", [])
		var tools: Variant = choice.get("tools", [])
		if not skills is Array or not tools is Array or skills.size() + tools.size() < int(choice.pick): return "proficiency_choices must offer at least pick skills or tools"
		if skills.any(func(v): return not v is String or v not in DataLoader.VALID_SKILLS) or skills.size() != DataLoader._unique_count(skills): return "proficiency_choices skills must be distinct valid skills"
		if tools.any(func(v): return not v is String or str(v).is_empty()) or tools.size() != DataLoader._unique_count(tools): return "proficiency_choices tools must be distinct tool ids"
	if data.has("spell_choices"):
		var sc: Variant = data.spell_choices
		if not sc is Dictionary or sc.is_empty(): return "spell_choices must be an object"
		for key in sc:
			if str(key) not in ["abilities", "spell_lists", "spell_lists_from_parameter", "cantrips", "spells", "maximum_spell_level", "free_casts", "free_casts_per", "slot_payment_allowed", "replacement", "replacement_count"]: return "spell_choices contains an unsupported key '%s'" % str(key)
		var abilities: Variant = sc.get("abilities", [])
		if not abilities is Array or abilities.is_empty() or abilities.size() != DataLoader._unique_count(abilities) or abilities.any(func(a): return not a is String or str(a) not in AbilityScores.ABILITIES): return "spell_choices abilities must list distinct ability scores"
		var from_param := bool(sc.get("spell_lists_from_parameter", false))
		if sc.has("spell_lists_from_parameter") and not sc.spell_lists_from_parameter is bool: return "spell_choices spell_lists_from_parameter must be a boolean"
		if from_param:
			if sc.has("spell_lists") or data.get("repeatable_parameter_options", []).is_empty(): return "spell_lists_from_parameter requires repeatable_parameter_options and no fixed spell_lists"
		else:
			var lists: Variant = sc.get("spell_lists", [])
			if not lists is Array or lists.is_empty() or lists.size() != DataLoader._unique_count(lists) or lists.any(func(l): return not l is String or str(l).is_empty()): return "spell_choices spell_lists must list distinct spell list ids"
		var cantrips_n: Variant = sc.get("cantrips", 0)
		var spells_n: Variant = sc.get("spells", 0)
		if not FeatureModeRules._int(cantrips_n, 0, 4) or not FeatureModeRules._int(spells_n, 0, 4) or int(cantrips_n) + int(spells_n) < 1: return "spell_choices must request 1-8 cantrips or leveled spells"
		var max_lvl: Variant = sc.get("maximum_spell_level", 1 if int(spells_n) > 0 else 0)
		if not FeatureModeRules._int(max_lvl, 1 if int(spells_n) > 0 else 0, 9): return "spell_choices maximum_spell_level is invalid"
		if sc.has("free_casts") and not FeatureModeRules._int(sc.free_casts, 0, 10): return "spell_choices free_casts must be 0-10"
		if sc.has("free_casts_per") and str(sc.free_casts_per) != "long_rest": return "spell_choices free_casts_per supports long_rest only"
		if sc.has("slot_payment_allowed") and not sc.slot_payment_allowed is bool: return "spell_choices slot_payment_allowed must be a boolean"
		if sc.has("replacement") and str(sc.replacement) not in ["level", "none"]: return "spell_choices replacement must be level or none"
		if sc.has("replacement_count") and not FeatureModeRules._int(sc.replacement_count, 1, 4): return "spell_choices replacement_count must be 1-4"
	return ""

## G4: feats with "proficiency_choices" grant chosen skills/tools per acquisition.
## Each acquisition is its own instance ("origin" or the Ability Score
## Improvement feature it replaced) and owns its picks as feat:<id>@<instance>.
const ORIGIN_INSTANCE := "origin"

static func source_id(feat_id: String, instance: String) -> String:
	return "feat:%s@%s" % [feat_id, instance]

static func proficiency_picks_error(c: Character, feat_id: String, picks: Dictionary) -> String:
	var choice: Dictionary = DataLoader.get_feat(feat_id).get("proficiency_choices", {})
	if choice.is_empty(): return "" if picks.is_empty() or (picks.get("skills", []).is_empty() and picks.get("tools", []).is_empty()) else "%s grants no proficiency choices." % DataLoader.get_feat(feat_id).get("name", feat_id)
	var skills: Variant = picks.get("skills", [])
	var tools: Variant = picks.get("tools", [])
	if not skills is Array or not tools is Array or skills.size() + tools.size() != int(choice.pick): return "Choose %d skills or tools for %s." % [int(choice.pick), DataLoader.get_feat(feat_id).get("name", feat_id)]
	var seen := []
	for skill in skills:
		if not skill is String or skill not in choice.get("skills", []) or skill in seen: return "Choose distinct skills from the feat's list."
		if skill in c.skill_proficiencies: return "You already have %s proficiency." % skill
		seen.append(skill)
	for tool in tools:
		if not tool is String or tool not in choice.get("tools", []) or tool in seen: return "Choose distinct tools from the feat's list."
		if tool in c.tool_proficiencies: return "You already have %s proficiency." % DataLoader.get_item(tool).get("name", tool)
		seen.append(tool)
	return ""

static func _grant_picks(c: Character, feat_id: String, instance: String, picks: Dictionary) -> void:
	if DataLoader.get_feat(feat_id).get("proficiency_choices", {}).is_empty(): return
	var record := {"feat_id": feat_id, "skills": [], "tools": []}
	for skill in picks.get("skills", []):
		record.skills.append(str(skill))
		c.skill_proficiencies.append(str(skill))
	for tool in picks.get("tools", []):
		record.tools.append(str(tool))
		ClassProgression.grant_tool_proficiency(c, str(tool), source_id(feat_id, instance))
	c.feat_proficiency_choices[instance] = record

## CXM-60: feat spell choices (SRD 5.2.1 p.87 Magic Initiate).
static func spell_lists_for(feat_id: String, parameter: String) -> Array:
	var choice: Dictionary = DataLoader.get_feat(feat_id).get("spell_choices", {})
	if choice.is_empty(): return []
	if bool(choice.get("spell_lists_from_parameter", false)):
		return [parameter] if not parameter.is_empty() else []
	return choice.get("spell_lists", []).duplicate()

static func spell_options(feat_id: String, parameter: String, cantrips: bool, supported_only: bool = true) -> Array[String]:
	var out: Array[String] = []
	var choice: Dictionary = DataLoader.get_feat(feat_id).get("spell_choices", {})
	var lists := spell_lists_for(feat_id, parameter)
	if choice.is_empty() or lists.is_empty(): return out
	var max_level := int(choice.get("maximum_spell_level", 1))
	for spell in DataLoader.get_spell_list_options(lists):
		var lvl := int(spell.get("level", -1))
		if (cantrips and lvl != 0) or (not cantrips and (lvl < 1 or lvl > max_level)): continue
		if supported_only and not SpellSupport.is_available(spell): continue
		var sid := str(spell.get("id", ""))
		if not sid.is_empty() and sid not in out: out.append(sid)
	out.sort()
	return out

static func default_spell_picks(feat_id: String, parameter: String, scores: AbilityScores = null) -> Dictionary:
	var choice: Dictionary = DataLoader.get_feat(feat_id).get("spell_choices", {})
	if choice.is_empty(): return {}
	var abilities: Array = choice.get("abilities", [])
	var chosen_ability := str(abilities[0]) if not abilities.is_empty() else "INT"
	if scores != null:
		var best_score := -999
		for ability in abilities:
			var sc := scores.get_permanent_score(str(ability))
			if sc > best_score:
				best_score = sc
				chosen_ability = str(ability)
	var cantrips := spell_options(feat_id, parameter, true, true).slice(0, int(choice.get("cantrips", 0)))
	var spells := spell_options(feat_id, parameter, false, true).slice(0, int(choice.get("spells", 0)))
	return {"ability": chosen_ability, "cantrips": cantrips, "spells": spells}

static func spell_picks_error(feat_id: String, parameter: String, picks: Dictionary, supported_only: bool = true) -> String:
	var feat := DataLoader.get_feat(feat_id)
	var choice: Dictionary = feat.get("spell_choices", {})
	for key in picks:
		if str(key) not in ["skills", "tools", "ability", "cantrips", "spells", "feat_id", "parameter", "trained_level"]:
			return "Unsupported feat choice field '%s'." % str(key)
	if choice.is_empty():
		var c_val: Variant = picks.get("cantrips", [])
		var s_val: Variant = picks.get("spells", [])
		var has_spell_keys: bool = not str(picks.get("ability", "")).is_empty() or not (c_val is Array and c_val.is_empty()) or not (s_val is Array and s_val.is_empty())
		return "%s grants no spell choices." % feat.get("name", feat_id) if has_spell_keys else ""
	var ability: Variant = picks.get("ability", "")
	if not ability is String or str(ability) not in choice.get("abilities", []):
		return "Choose a spellcasting ability (%s) for %s." % [", ".join(choice.get("abilities", [])), label(feat_id + ("|" + parameter if not parameter.is_empty() else ""))]
	var cantrips: Variant = picks.get("cantrips", [])
	var spells: Variant = picks.get("spells", [])
	var want_cantrips := int(choice.get("cantrips", 0))
	var want_spells := int(choice.get("spells", 0))
	if not cantrips is Array or cantrips.size() != want_cantrips:
		return "Choose %d cantrip%s for %s." % [want_cantrips, "" if want_cantrips == 1 else "s", label(feat_id + ("|" + parameter if not parameter.is_empty() else ""))]
	if not spells is Array or spells.size() != want_spells:
		return "Choose %d level %d spell%s for %s." % [want_spells, int(choice.get("maximum_spell_level", 1)), "" if want_spells == 1 else "s", label(feat_id + ("|" + parameter if not parameter.is_empty() else ""))]
	var legal_cantrips := spell_options(feat_id, parameter, true, supported_only)
	var seen_cantrips := {}
	for cid in cantrips:
		if not cid is String or str(cid) not in legal_cantrips or seen_cantrips.has(str(cid)):
			return "Choose distinct available cantrips from the %s spell list." % parameter.capitalize()
		seen_cantrips[str(cid)] = true
	var legal_spells := spell_options(feat_id, parameter, false, supported_only)
	var seen_spells := {}
	for sid in spells:
		if not sid is String or str(sid) not in legal_spells or seen_spells.has(str(sid)):
			return "Choose distinct available spells from the %s spell list." % parameter.capitalize()
		seen_spells[str(sid)] = true
	return ""

static func _grant_spells(c: Character, feat_id: String, parameter: String, instance: String, picks: Dictionary) -> void:
	var choice: Dictionary = DataLoader.get_feat(feat_id).get("spell_choices", {})
	if choice.is_empty(): return
	var cantrips: Array = []
	for cid in picks.get("cantrips", []): cantrips.append(str(cid))
	var spells: Array = []
	for sid in picks.get("spells", []): spells.append(str(sid))
	c.feat_spell_choices[instance] = {
		"feat_id": feat_id,
		"parameter": parameter,
		"ability": str(picks.get("ability", "")),
		"cantrips": cantrips,
		"spells": spells,
		"trained_level": maxi(1, c.level),
	}
	var free_casts := int(choice.get("free_casts", 0))
	if free_casts > 0:
		c.feature_uses[Character._free_spell_cast_resource_id(source_id(feat_id, instance))] = free_casts
	c.refresh_spell_selection_from_choices()

static func spell_ids(c: Character) -> Array[String]:
	var out: Array[String] = []
	if c == null: return out
	for instance in c.feat_spell_choices:
		var record: Variant = c.feat_spell_choices[instance]
		if not record is Dictionary: continue
		for sid in record.get("cantrips", []) + record.get("spells", []):
			if str(sid) not in out and not DataLoader.get_spell(str(sid)).is_empty(): out.append(str(sid))
	return out

static func permissions(c: Character, spell: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if c == null or spell.is_empty(): return out
	var sid := str(spell.get("id", ""))
	var lvl := int(spell.get("level", -1))
	for instance in c.feat_spell_choices:
		var record: Variant = c.feat_spell_choices[instance]
		if not record is Dictionary: continue
		var feat_id := str(record.get("feat_id", ""))
		var parameter := str(record.get("parameter", ""))
		var ability := str(record.get("ability", "")).to_upper()
		var choice: Dictionary = DataLoader.get_feat(feat_id).get("spell_choices", {})
		if choice.is_empty() or ability not in AbilityScores.ABILITIES: continue
		var lists := spell_lists_for(feat_id, parameter)
		var src := source_id(feat_id, str(instance))
		var feat_label := label(feat_id + ("|" + parameter if not parameter.is_empty() else ""))
		if lvl == 0 and sid in record.get("cantrips", []) and sid in spell_options(feat_id, parameter, true, false) and SpellPermissionRules._components_allowed(spell, choice):
			var perm := SpellPermissionRules._permission(src, "feat", ability, spell, {"maximum_spell_level": 0, "spell_lists": lists, "slot_payment_allowed": false, "free_payment_allowed": false, "ritual_allowed": false})
			perm["id"] = src
			perm["label"] = feat_label
			out.append(perm)
		elif lvl > 0 and lvl <= int(choice.get("maximum_spell_level", 1)) and sid in record.get("spells", []) and sid in spell_options(feat_id, parameter, false, false) and SpellPermissionRules._components_allowed(spell, choice):
			var allows_slots := bool(choice.get("slot_payment_allowed", false))
			var perm := SpellPermissionRules._permission(src, "feat", ability, spell, {
				"maximum_spell_level": 9 if allows_slots else int(choice.get("maximum_spell_level", 1)),
				"spell_lists": lists,
				"slot_payment_allowed": allows_slots,
				"free_payment_allowed": int(choice.get("free_casts", 0)) > 0,
				"ritual_allowed": true,
			})
			perm["id"] = src
			perm["label"] = feat_label
			out.append(perm)
	return out

static func free_cast_feature(c: Character, spell_id: String, preferred_source_id: String = "") -> Dictionary:
	if c == null or spell_id.is_empty(): return {}
	for instance in c.feat_spell_choices:
		var record: Variant = c.feat_spell_choices[instance]
		if not record is Dictionary or spell_id not in record.get("spells", []): continue
		var feat_id := str(record.get("feat_id", ""))
		var choice: Dictionary = DataLoader.get_feat(feat_id).get("spell_choices", {})
		var free_casts := int(choice.get("free_casts", 0))
		if free_casts <= 0: continue
		var src := source_id(feat_id, str(instance))
		if not preferred_source_id.is_empty() and preferred_source_id != src: continue
		var pool := Character._free_spell_cast_resource_id(src)
		if int(c.feature_uses.get(pool, free_casts)) > 0:
			return {"feature_id": src, "resource_id": pool, "effect": {"uses": free_casts, "uses_per": str(choice.get("free_casts_per", "long_rest"))}}
	return {}

static func restore_free_cast(c: Character, spell_id: String, preferred_source_id: String = "") -> bool:
	if c == null or spell_id.is_empty(): return false
	for instance in c.feat_spell_choices:
		var record: Variant = c.feat_spell_choices[instance]
		if not record is Dictionary or spell_id not in record.get("spells", []): continue
		var feat_id := str(record.get("feat_id", ""))
		var choice: Dictionary = DataLoader.get_feat(feat_id).get("spell_choices", {})
		var free_casts := int(choice.get("free_casts", 0))
		if free_casts <= 0: continue
		var src := source_id(feat_id, str(instance))
		if not preferred_source_id.is_empty() and preferred_source_id != src: continue
		var pool := Character._free_spell_cast_resource_id(src)
		c.feature_uses[pool] = mini(free_casts, int(c.feature_uses.get(pool, 0)) + 1)
		return true
	return false

static func on_long_rest(c: Character) -> void:
	if c == null: return
	for instance in c.feat_spell_choices:
		var record: Variant = c.feat_spell_choices[instance]
		if not record is Dictionary: continue
		var feat_id := str(record.get("feat_id", ""))
		var choice: Dictionary = DataLoader.get_feat(feat_id).get("spell_choices", {})
		var free_casts := int(choice.get("free_casts", 0))
		if free_casts > 0 and str(choice.get("free_casts_per", "long_rest")) == "long_rest":
			c.feature_uses[Character._free_spell_cast_resource_id(source_id(feat_id, str(instance)))] = free_casts

static func can_replace_spell(c: Character, instance: String) -> bool:
	if c == null or GameManager.current_state == GameManager.GameState.COMBAT or not c.feat_spell_choices.has(instance): return false
	var record: Variant = c.feat_spell_choices[instance]
	if not record is Dictionary: return false
	var choice: Dictionary = DataLoader.get_feat(str(record.get("feat_id", ""))).get("spell_choices", {})
	return str(choice.get("replacement", "none")) == "level" and int(record.get("trained_level", c.level)) < c.level

static func replace_spell(c: Character, instance: String, old_spell_id: String, new_spell_id: String) -> bool:
	if not can_replace_spell(c, instance) or old_spell_id.is_empty() or new_spell_id.is_empty() or old_spell_id == new_spell_id: return false
	var record: Dictionary = c.feat_spell_choices[instance]
	var feat_id := str(record.get("feat_id", ""))
	var parameter := str(record.get("parameter", ""))
	var cantrips: Array = record.get("cantrips", []).duplicate()
	var spells: Array = record.get("spells", []).duplicate()
	if old_spell_id in cantrips:
		if new_spell_id in cantrips or new_spell_id not in spell_options(feat_id, parameter, true, true): return false
		cantrips[cantrips.find(old_spell_id)] = new_spell_id
	elif old_spell_id in spells:
		var old_lvl := int(DataLoader.get_spell(old_spell_id).get("level", -1))
		var new_lvl := int(DataLoader.get_spell(new_spell_id).get("level", -2))
		if new_spell_id in spells or old_lvl != new_lvl or new_spell_id not in spell_options(feat_id, parameter, false, true): return false
		spells[spells.find(old_spell_id)] = new_spell_id
	else:
		return false
	record["cantrips"] = cantrips
	record["spells"] = spells
	record["trained_level"] = c.level
	c.feat_spell_choices[instance] = record
	if SpellPermissionRules.for_spell(c, DataLoader.get_spell(old_spell_id)).is_empty():
		c.known_spells.erase(old_spell_id)
	c.refresh_spell_selection_from_choices()
	return true

## Skills and tools a feat instance owns (used to keep them when other sources go).
static func owns_skill(c: Character, skill: String) -> bool:
	for record in c.feat_proficiency_choices.values():
		if record is Dictionary and skill in record.get("skills", []): return true
	return false

## Feats owned through choices: the creation origin feat and level-up feat picks.
static func chosen(origin_feat: String, feature_choices: Variant) -> Array[String]:
	var out: Array[String] = []
	if not origin_feat.is_empty(): out.append(str(selection(origin_feat).feat_id))
	if feature_choices is Dictionary:
		for id in feature_choices:
			var picked: Variant = feature_choices[id]
			if picked is Array and picked.size() == 1 and picked[0] is String and str(picked[0]).begins_with(PREFIX): out.append(str(selection(str(picked[0]).trim_prefix(PREFIX)).feat_id))
	return out

static func owned(c: Character) -> Array[String]:
	var out: Array[String] = []
	for id in DataLoader.get_race(c.race_id).get("feats", []): out.append(str(id))
	out.append_array(chosen(c.origin_feat, c.feature_choices))
	return out

## Why this feat cannot be taken now ("" when it can). category="" means any.
static func initiative_benefit(c: Character, benefit: String) -> bool:
	if c == null: return false
	for id in owned(c):
		if bool(DataLoader.get_feat(id).get("initiative", {}).get(benefit, false)): return true
	return false

static func weapon_damage_roll_choice(c: Character) -> Dictionary:
	if c == null: return {}
	for id in owned(c):
		var feat := DataLoader.get_feat(id)
		if feat.has("weapon_damage_roll_choice"):
			return {"id": id, "name": str(feat.get("name", id))}
	return {}

static func eligibility_error(c: Character, feat_id: String, category: String, parameter: String = "") -> String:
	var feat := DataLoader.get_feat(feat_id)
	if feat.is_empty(): return "Unknown feat."
	if not category.is_empty() and str(feat.get("category", "")) != category: return "%s is not a %s feat." % [feat.get("name", feat_id), category.replace("_", " ")]
	var parameters: Array = feat.get("ability_increase", feat.get("repeatable_parameter_options", []))
	if not parameters.is_empty() and parameter not in parameters: return "Choose a valid distinct option for %s." % feat.get("name", feat_id)
	if parameters.is_empty() and not parameter.is_empty(): return "%s has no repeatable parameter." % feat.get("name", feat_id)
	if not bool(feat.get("repeatable", false)) and feat_id in owned(c): return "You already have %s." % feat.get("name", feat_id)
	if not parameters.is_empty() and _chosen_parameter(c, feat_id, parameter): return "You already chose that %s option." % feat.get("name", feat_id)
	if feat.has("fighting_style") and FighterRules.has_style(c, str(feat.fighting_style)): return "You already have the %s Fighting Style." % feat.get("name", feat_id)
	var pre: Dictionary = feat.get("prerequisite", {})
	if c.level < int(pre.get("level", 1)): return "%s requires level %d." % [feat.get("name", feat_id), int(pre.level)]
	for class_id in pre.get("class_levels", {}):
		var required_level := int(pre.class_levels[class_id])
		if c.get_class_level(str(class_id)) < required_level: return "%s requires %s level %d." % [feat.get("name", feat_id), str(class_id).capitalize(), required_level]
	if pre.has("features_any") and not pre.features_any.any(func(feature_id): return c.has_feature(str(feature_id))): return "%s requires one of: %s." % [feat.get("name", feat_id), ", ".join(pre.features_any)]
	if pre.has("abilities_any"):
		var met := false
		for ability in pre.abilities_any:
			if c.ability_scores.get_permanent_score(str(ability)) >= int(pre.abilities_any[ability]): met = true
		if not met: return "%s requires %s." % [feat.get("name", feat_id), " or ".join(pre.abilities_any.keys().map(func(a): return "%s %d+" % [a, int(pre.abilities_any[a])]))]
	return ""

static func options(c: Character, category: String) -> Array[String]:
	var out: Array[String] = []
	var ids: Array = DataLoader.feats.keys()
	ids.sort()
	for id in ids:
		var feat: Dictionary = DataLoader.get_feat(str(id))
		if feat.get("effects_pending", false) == true: continue # CXM-04: a background can grant it, but its rules aren't built, so it isn't offered as a pick.
		var parameters: Array = feat.get("ability_increase", feat.get("repeatable_parameter_options", []))
		if parameters.is_empty():
			if eligibility_error(c, str(id), category).is_empty(): out.append(str(id))
		else:
			for parameter in parameters:
				if eligibility_error(c, str(id), category, str(parameter)).is_empty(): out.append("%s|%s" % [id, parameter])
	return out

## Character creation: the Origin feat, once, before the character joins the party.
static func choose_origin(c: Character, feat_id: String, picks: Dictionary = {}) -> Dictionary:
	if not c.origin_feat.is_empty(): return {"success": false, "message": "An Origin feat is already chosen."}
	var picked := selection(feat_id)
	var error := eligibility_error(c, picked.feat_id, "origin", picked.parameter)
	if error.is_empty(): error = proficiency_picks_error(c, picked.feat_id, picks)
	if error.is_empty(): error = spell_picks_error(picked.feat_id, picked.parameter, picks)
	if not error.is_empty(): return {"success": false, "message": error}
	c.origin_feat = feat_id
	_grant_picks(c, picked.feat_id, ORIGIN_INSTANCE, picks)
	_grant_spells(c, picked.feat_id, picked.parameter, ORIGIN_INSTANCE, picks)
	OwnedFeatureSources.sync(c)
	return {"success": true, "message": "%s gained." % label(feat_id)}

## Level-up: spend one pending Ability Score Improvement on a feat instead.
static func choose_level_feat(c: Character, feat_id: String, picks: Dictionary = {}) -> Dictionary:
	var pending := ClassProgression.pending_improvements(c)
	if pending.is_empty(): return {"success": false, "message": "No Ability Score Improvement is waiting."}
	var picked := selection(feat_id)
	var chosen_id := str(picked.feat_id)
	var parameter := str(picked.parameter)
	var error := eligibility_error(c, chosen_id, "", parameter)
	if error.is_empty(): error = proficiency_picks_error(c, chosen_id, picks)
	if error.is_empty(): error = spell_picks_error(chosen_id, parameter, picks)
	if not error.is_empty(): return {"success": false, "message": error}
	c.feature_choices[pending[0]] = [PREFIX + chosen_id + ("|" + parameter if not parameter.is_empty() else "")]
	_grant_picks(c, chosen_id, pending[0], picks)
	_grant_spells(c, chosen_id, parameter, pending[0], picks)
	if parameter in DataLoader.get_feat(chosen_id).get("ability_increase", []):
		var score := c.ability_scores.get_permanent_score(parameter)
		if score < 20: c.ability_scores.set_score(parameter, score + 1)
	if c.class_id == "fighter": c.fighter_training["asi_spent"] = int(c.fighter_training.get("asi_spent", 0)) + 1
	OwnedFeatureSources.sync(c)
	return {"success": true, "message": "%s gained." % label(feat_id)}

static func _chosen_parameter(c: Character, feat_id: String, parameter: String) -> bool:
	if not c.origin_feat.is_empty() and selection(c.origin_feat) == {"feat_id": feat_id, "parameter": parameter}: return true
	for choice in c.feature_choices.values():
		if not choice is Array: continue
		for picked in choice:
			var text := str(picked)
			if text.begins_with(PREFIX + feat_id + "|") and text.trim_prefix(PREFIX + feat_id + "|") == parameter: return true
	return false

## Save check: chosen feats exist, fit their slot and are not duplicated.
static func saved_error(dto: Dictionary) -> String:
	var origin: Variant = dto.get("origin_feat", "")
	if not origin is String: return "Origin feat is invalid"
	if not origin.is_empty() and str(DataLoader.get_feat(str(selection(origin).feat_id)).get("category", "")) != "origin": return "Origin feat '%s' is unknown or not an Origin feat" % origin
	var level := int(dto.get("level", 1))
	var seen := {}
	for id in DataLoader.get_race(str(dto.get("race_id", ""))).get("feats", []): seen[str(id)] = true
	var choices: Variant = dto.get("feature_choices", {})
	var picks := _chosen_records(origin, choices)
	for picked in picks:
		var feat_id := str(picked.get("feat_id", ""))
		var parameter := str(picked.get("parameter", ""))
		var feat := DataLoader.get_feat(feat_id)
		if feat.is_empty(): return "Chosen feat '%s' is unknown" % feat_id
		var pre: Dictionary = feat.get("prerequisite", {})
		if level < int(pre.get("level", 1)): return "Chosen feat '%s' needs a higher level" % feat_id
		var saved_levels: Variant = dto.get("class_levels", {str(dto.get("class_id", "")): level})
		if not saved_levels is Dictionary: return "Chosen feat class levels are invalid"
		if saved_levels.is_empty(): saved_levels = {str(dto.get("class_id", "")): level}
		for class_id in pre.get("class_levels", {}):
			if int(saved_levels.get(str(class_id), 0)) < int(pre.class_levels[class_id]): return "Chosen feat '%s' class prerequisite is not met" % feat_id
		if pre.has("features_any"):
			var has_required := false
			for feature_id in pre.features_any:
				if _saved_has_feature(dto, str(feature_id)): has_required = true
			if not has_required: return "Chosen feat '%s' feature prerequisite is not met" % feat_id
		var parameters: Array = feat.get("ability_increase", feat.get("repeatable_parameter_options", []))
		if not parameters.is_empty() and parameter not in parameters: return "Chosen feat '%s' parameter is invalid" % feat_id
		if parameters.is_empty() and not parameter.is_empty(): return "Chosen feat '%s' has an unexpected parameter" % feat_id
		if pre.has("abilities_any"):
			var saved_scores: Variant = dto.get("ability_scores", {})
			if not saved_scores is Dictionary: return "Chosen feat ability scores are invalid"
			for value in saved_scores.values():
				if not (value is int or value is float) or not is_finite(float(value)) or float(value) != floorf(float(value)): return "Chosen feat ability scores are invalid"
			var scores := AbilityScores.new()
			scores.from_dict(saved_scores) # The saved permanent scores, without projected/item bonuses.
			var met := false
			for ability in pre.abilities_any:
				if scores.get_permanent_score(str(ability)) >= int(pre.abilities_any[ability]): met = true
			if not met: return "Chosen feat '%s' ability prerequisite is not met" % feat_id
		var identity := feat_id + ("|" + parameter if not parameter.is_empty() else "")
		if (not bool(feat.get("repeatable", false)) and seen.has(feat_id)) or (not parameters.is_empty() and seen.has(identity)): return "Feat '%s' is taken more than once" % feat_id
		seen[feat_id] = true
		seen[identity] = true
	var prof_error := saved_proficiency_error(dto)
	return prof_error if not prof_error.is_empty() else saved_spell_error(dto)

static func saved_spell_error(dto: Dictionary) -> String:
	var records: Variant = dto.get("feat_spell_choices", {})
	if not records is Dictionary: return "Feat spell choices are not an object"
	var instances := {}
	var origin := str(dto.get("origin_feat", "")) if dto.get("origin_feat", "") is String else ""
	if not origin.is_empty(): instances[ORIGIN_INSTANCE] = selection(origin)
	var choices: Variant = dto.get("feature_choices", {})
	if choices is Dictionary:
		for key in choices:
			var value: Variant = choices[key]
			if value is Array and value.size() == 1 and value[0] is String and str(value[0]).begins_with(PREFIX):
				instances[str(key)] = selection(str(value[0]).trim_prefix(PREFIX))
	var known: Variant = dto.get("known_spells", [])
	var uses: Variant = dto.get("feature_uses", {})
	if not known is Array or not uses is Dictionary: return "Feat spell lists or uses are invalid"
	var level := int(dto.get("level", 1))
	var owned_free_pools := {}
	for instance in instances:
		var spec: Dictionary = instances[instance]
		var feat_id := str(spec.get("feat_id", ""))
		var choice: Dictionary = DataLoader.get_feat(feat_id).get("spell_choices", {})
		if not choice.is_empty() and not records.has(instance): return "Feat '%s' spell choices are missing" % feat_id
	for instance in records:
		var record: Variant = records[instance]
		if not instance is String or not instances.has(instance) or not record is Dictionary: return "Feat spell choice is stale"
		var spec: Dictionary = instances[instance]
		var feat_id := str(spec.get("feat_id", ""))
		var parameter := str(spec.get("parameter", ""))
		var choice: Dictionary = DataLoader.get_feat(feat_id).get("spell_choices", {})
		if choice.is_empty() or record.size() != 6: return "Feat spell choice does not match its feat"
		for key in record:
			if str(key) not in ["feat_id", "parameter", "ability", "cantrips", "spells", "trained_level"]: return "Feat spell choice contains an invalid field"
		if str(record.get("feat_id", "")) != feat_id or str(record.get("parameter", "")) != parameter: return "Feat spell choice identity mismatches owned feat"
		var trained: Variant = record.get("trained_level", null)
		if not FeatureModeRules._int(trained, 1, maxi(1, level)): return "Feat spell choice trained_level is invalid"
		var pick_err := spell_picks_error(feat_id, parameter, record, false)
		if not pick_err.is_empty(): return pick_err
		for sid in record.get("cantrips", []) + record.get("spells", []):
			if str(sid) not in known: return "Feat chosen spell '%s' is missing from known_spells" % str(sid)
		var free_casts := int(choice.get("free_casts", 0))
		if free_casts > 0:
			var pool := Character._free_spell_cast_resource_id(source_id(feat_id, instance))
			owned_free_pools[pool] = free_casts
			if uses.has(pool) and not FeatureModeRules._int(uses[pool], 0, free_casts): return "Feat free cast count is invalid"
	for pool_key in uses:
		if str(pool_key).begins_with("free_spell_cast:feat:") and not owned_free_pools.has(str(pool_key)):
			return "Feat free cast pool is stale"
	return ""

## G4 save check: every proficiency-choice feat instance has exactly its picks,
## each pick is held, no two instances pick the same thing, and every feat tool
## source names a recorded pick. Saves without the key hold no such feat.
static func saved_proficiency_error(dto: Dictionary) -> String:
	var records: Variant = dto.get("feat_proficiency_choices", {})
	if not records is Dictionary: return "Feat proficiency choices are not an object"
	var instances := {}
	var origin := str(dto.get("origin_feat", "")) if dto.get("origin_feat", "") is String else ""
	if not origin.is_empty(): instances[ORIGIN_INSTANCE] = str(selection(origin).feat_id)
	var choices: Variant = dto.get("feature_choices", {})
	if choices is Dictionary:
		for key in choices:
			var value: Variant = choices[key]
			if value is Array and value.size() == 1 and value[0] is String and str(value[0]).begins_with(PREFIX): instances[str(key)] = str(selection(str(value[0]).trim_prefix(PREFIX)).feat_id)
	var skills: Variant = dto.get("skill_proficiencies", [])
	var tools: Variant = dto.get("tool_proficiencies", [])
	var sources: Variant = dto.get("tool_proficiency_sources", {})
	if not skills is Array or not tools is Array or not sources is Dictionary: return "Feat proficiency lists are invalid"
	for instance in instances:
		var feat_id: String = instances[instance]
		if not DataLoader.get_feat(feat_id).get("proficiency_choices", {}).is_empty() and not records.has(instance): return "Feat '%s' proficiency choices are missing" % feat_id
	var picked := []
	var owned_sources := {}
	for instance in records:
		var record: Variant = records[instance]
		if not instance is String or not instances.has(instance) or not record is Dictionary or str(record.get("feat_id", "")) != instances[instance]: return "Feat proficiency choice is stale"
		var choice: Dictionary = DataLoader.get_feat(instances[instance]).get("proficiency_choices", {})
		var r_skills: Variant = record.get("skills", [])
		var r_tools: Variant = record.get("tools", [])
		if choice.is_empty() or record.size() != 3 or not r_skills is Array or not r_tools is Array or r_skills.size() + r_tools.size() != int(choice.pick): return "Feat proficiency choice does not match its feat"
		for skill in r_skills:
			if not skill is String or skill not in choice.get("skills", []) or skill in picked or skill not in skills: return "Feat skill proficiency is invalid, duplicated or missing"
			picked.append(skill)
		for tool in r_tools:
			var source := source_id(instances[instance], instance)
			if not tool is String or tool not in choice.get("tools", []) or tool in picked or tool not in tools or not sources.get(tool, []) is Array or source not in sources.get(tool, []): return "Feat tool proficiency is invalid, duplicated or unowned"
			picked.append(tool)
			owned_sources[tool + "\n" + source] = true
	for tool in sources:
		if not sources[tool] is Array: continue
		for source in sources[tool]:
			if str(source).begins_with("feat:") and not owned_sources.has(str(tool) + "\n" + str(source)): return "Feat tool proficiency source is stale"
	return ""

static func _chosen_records(origin_feat: String, feature_choices: Variant) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not origin_feat.is_empty(): out.append(selection(origin_feat))
	if feature_choices is Dictionary:
		for value in feature_choices.values():
			if not value is Array or value.size() != 1 or not value[0] is String or not str(value[0]).begins_with(PREFIX): continue
			out.append(selection(str(value[0]).trim_prefix(PREFIX)))
	return out

static func _saved_has_feature(dto: Dictionary, required_id: String) -> bool:
	for feature in FeatureModeRules.declared_features(dto):
		if str(feature.get("id", "")) == required_id: return true
	return false

static func selection(value: String) -> Dictionary:
	var parts := value.split("|", true)
	if parts.size() > 2 or parts[0].is_empty() or (parts.size() == 2 and parts[1].is_empty()): return {"feat_id": "", "parameter": ""}
	return {"feat_id": str(parts[0]), "parameter": str(parts[1]) if parts.size() == 2 else ""}

static func label(value: String) -> String:
	var picked := selection(value)
	var name := str(DataLoader.get_feat(picked.feat_id).get("name", picked.feat_id))
	return name + (" (%s)" % str(picked.parameter).capitalize() if not str(picked.parameter).is_empty() else "")

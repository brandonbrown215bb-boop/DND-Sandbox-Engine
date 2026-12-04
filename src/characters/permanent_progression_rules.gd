## Opt-in permanent class acquisition. Receipts are restored, never executed on load.
class_name PermanentProgressionRules
extends RefCounted

const PROFICIENCIES := ["skill_proficiencies", "tool_proficiencies", "weapon_proficiencies", "armor_proficiencies", "saving_throw_proficiencies"]
const XP_THRESHOLDS := [0, 300, 900, 2700, 6500, 14000, 23000, 34000, 48000, 64000, 85000, 100000, 120000, 140000, 165000, 195000, 225000, 265000, 305000, 355000]
const CLASS_BASES := ["class", "class_level"]
const TOTAL_BASES := ["character", "total_level"]
const CASTING_SOURCE_MODES := ["always_prepared", "ritual", "free_cast"]
const CASTING_SOURCE_FIELDS := ["type", "id", "name", "mode", "ability", "spells", "uses", "uses_per", "slot_payment_allowed", "ritual_allowed", "maximum_spell_level"]
const FREE_CAST_CADENCES := ["short_rest", "long_rest", "short_or_long_rest"]

static func definition_error(data: Dictionary, resolve_references: bool = true) -> String:
	if not data.has("permanent_progression"): return ""
	if "|" in str(data.get("id", "")): return "Progression class ID cannot contain a receipt delimiter."
	if resolve_references and (not DataLoader.get_subclasses_for_class(str(data.get("id", ""))).is_empty() or not str(data.get("legacy_subclass", "")).is_empty()): return "Subclass progression is unavailable in this host."
	for field in PROFICIENCIES + ["starting_equipment", "starting_equipment_choices", "starting_equipment_alternatives", "skill_choices", "tool_choices", "spell_slots_by_character_level", "spell_slots_by_level", "pact_magic_by_level"]:
		if (not data.get(field, []) is Array and not data.get(field, []) is Dictionary) or not data.get(field, []).is_empty(): return "Permanent progression replaces native acquisition/slot fields."
	if not data.get("features_by_level", {}) is Dictionary: return "Invalid progression features."
	for features in data.get("features_by_level", {}).values():
		if not features is Array: return "Invalid progression feature level."
		for feature in features:
			if not feature is Dictionary or feature.get("type", "") != "passive" or feature.has("resource_pool"): return "This progression host supports passive proficiency choices only."
			if not feature.get("effects", []) is Array or not feature.get("passive_effects", []) is Array: return "Invalid progression effects."
			for effect in feature.get("effects", []) + feature.get("passive_effects", []):
				if not effect is Dictionary or effect.get("type", "") != "feature_choice": return "This progression host supports passive proficiency choices only."
				if not effect.get("options", []) is Array: return "Invalid progression options."
				for option in effect.get("options", []):
					if not option is Dictionary or not option.get("effects", []) is Array: return "Invalid progression option effects."
					var option_error := grants_error(option.get("effects", []), resolve_references)
					if not option_error.is_empty(): return option_error
					for grant in option.get("effects", []):
						if not grant is Dictionary or grant.get("type", "") != "proficiency_grant": return "Unsupported progression choice payload."
						for field in grant:
							if field not in ["type", "weapon_proficiencies", "armor_proficiencies", "skill_proficiencies"]: return "Progression choices support weapon, armor and skill proficiencies only."
	var p: Variant = data.permanent_progression
	if not p is Dictionary or p.size() != 4 or not p.has_all(["starting", "multiclass", "levels", "level_hit_points"]): return "Permanent progression requires starting, multiclass, levels and level_hit_points."
	if not ResourcePoolRules._integer(p.level_hit_points, 1, 20): return "Invalid permanent level HP."
	for boundary in ["starting", "multiclass"]:
		var error := grants_error(p[boundary], resolve_references)
		if not error.is_empty(): return error
	if not p.levels is Array or p.levels.size() > 80: return "Progression levels must be a bounded array."
	var ids: Array = []
	for entry in p.levels:
		if not entry is Dictionary or entry.size() != 4 or not entry.has_all(["id", "basis", "at", "grants"]): return "Invalid progression level entry."
		if not entry.id is String or entry.id.is_empty() or "|" in entry.id or entry.id in ids: return "Progression entry IDs must be distinct."
		ids.append(entry.id)
		if entry.basis not in CLASS_BASES + TOTAL_BASES or not ResourcePoolRules._integer(entry.at, 1, 20): return "Invalid progression level boundary."
		var error := grants_error(entry.grants, resolve_references)
		if not error.is_empty(): return error
	for boundary in ["starting", "multiclass"]:
		var dup_error := _duplicate_grant_ids_error(p[boundary], p.levels)
		if not dup_error.is_empty(): return dup_error
	return ""

static func _duplicate_grant_ids_error(boundary_grants: Array, levels: Array) -> String:
	var seen_features := {}
	var seen_pools := {}
	var all_grants: Array = boundary_grants.duplicate()
	for entry in levels:
		all_grants.append_array(entry.grants)
	for grant in all_grants:
		var fid := _grant_feature_id(grant)
		if not fid.is_empty():
			if seen_features.has(fid): return "Duplicate permanent feature source ID '%s'." % fid
			seen_features[fid] = true
		var pid := _grant_pool_source_id(grant)
		if not pid.is_empty():
			if seen_pools.has(pid): return "Duplicate permanent resource pool source ID '%s'." % pid
			seen_pools[pid] = true
	return ""

static func _grant_feature_id(grant: Dictionary) -> String:
	match str(grant.get("type", "")):
		"passive_feature_grant", "active_feature_grant":
			var feature: Variant = grant.get("feature", {})
			return str(feature.get("id", "")) if feature is Dictionary else ""
		"casting_source_grant":
			return str(grant.get("id", ""))
	return ""

static func _grant_pool_source_id(grant: Dictionary) -> String:
	match str(grant.get("type", "")):
		"resource_pool_grant":
			return str(grant.get("source_instance_id", ""))
		"active_feature_grant":
			var feature: Variant = grant.get("feature", {})
			if feature is Dictionary and feature.has("resource_pool"):
				return str(feature.get("source_instance_id", feature.get("id", "")))
	return ""

static func _grant_pool_definition(grant: Dictionary) -> Dictionary:
	match str(grant.get("type", "")):
		"resource_pool_grant":
			return {"resource_pool": grant.resource_pool}
		"active_feature_grant":
			var feature: Variant = grant.get("feature", {})
			if feature is Dictionary and feature.has("resource_pool"):
				return feature
	return {}

static func _passive_feature_grant_error(grant: Dictionary) -> String:
	if grant.size() != 2 or not grant.has("feature") or not grant.feature is Dictionary:
		return "Passive feature grant requires a feature object."
	var feature: Dictionary = grant.feature
	var fid: Variant = feature.get("id", "")
	var fname: Variant = feature.get("name", "")
	if not fid is String or str(fid).strip_edges().is_empty() or "|" in str(fid):
		return "Passive feature grant requires a valid nonempty ID."
	if not fname is String or str(fname).strip_edges().is_empty():
		return "Passive feature grant requires a nonempty name."
	if str(feature.get("type", "")) != "passive":
		return "Passive feature grant requires feature type 'passive'."
	if feature.has("resource_pool"):
		return "Passive feature grant cannot declare resource_pool; use resource_pool_grant."
	if not feature.get("effects", []) is Array or not feature.get("passive_effects", []) is Array:
		return "Passive feature grant effects must be arrays."
	var all_effects: Array = feature.get("effects", []) + feature.get("passive_effects", [])
	if all_effects.is_empty() or all_effects.size() > 8:
		return "Passive feature grant requires one to eight supported passive effects."
	for effect in all_effects:
		if not effect is Dictionary:
			return "Passive feature effect must be an object."
		match str(effect.get("type", "")):
			"source_benefits":
				var b_err := SourceBenefitRules.benefits_error(effect.get("benefits"))
				if not b_err.is_empty(): return b_err
			"modify_crit_range":
				if not ResourcePoolRules._integer(effect.get("value"), 15, 20):
					return "Passive crit range requires an integer value from 15 to 20."
			"extra_attack":
				if not ResourcePoolRules._integer(effect.get("count", 1), 1, 4):
					return "Passive extra_attack requires an integer count from 1 to 4."
			"max_hp_per_level":
				if not ResourcePoolRules._integer(effect.get("amount", 1), 1, 10):
					return "Passive max_hp_per_level requires an integer amount from 1 to 10."
			var unsupported:
				return "Unsupported passive feature effect '%s'." % unsupported
	return ""

static func _resource_pool_supported_error(pool_def: Dictionary) -> String:
	var def_err := ResourcePoolRules.definition_error(pool_def)
	if not def_err.is_empty(): return def_err
	var pool: Dictionary = pool_def.resource_pool
	if pool.has("capture_policy") or pool.has("upgrade_policy"):
		return "Captured-dice pools are unsupported in permanent progression."
	var recovery: Dictionary = pool.get("recovery", {})
	for trigger in recovery:
		if trigger in ResourcePoolRules.CAMPAIGN_RECOVERY_TRIGGERS:
			return "Campaign-time pool recovery '%s' is unsupported in permanent progression." % str(trigger)
	return ""

static func _active_feature_grant_error(grant: Dictionary) -> String:
	if grant.size() != 2 or not grant.has("feature") or not grant.feature is Dictionary:
		return "Active feature grant requires a feature object."
	var feature: Dictionary = grant.feature
	var fid: Variant = feature.get("id", "")
	var fname: Variant = feature.get("name", "")
	if not fid is String or str(fid).strip_edges().is_empty() or "|" in str(fid):
		return "Active feature grant requires a valid nonempty ID."
	if not fname is String or str(fname).strip_edges().is_empty():
		return "Active feature grant requires a nonempty name."
	if str(feature.get("type", "")) != "active" or str(feature.get("executor", "")) != "class_feature":
		return "Active feature grant requires an active class_feature executor."
	var content_err := ClassFeature.content_error(feature)
	if not content_err.is_empty(): return content_err
	if feature.has("resource_pool"):
		var pool_err := _resource_pool_supported_error(feature)
		if not pool_err.is_empty(): return pool_err
		var sid := str(feature.get("source_instance_id", feature.get("id", "")))
		if sid.strip_edges().is_empty() or "|" in sid:
			return "Active feature resource pool requires a valid source_instance_id."
	return ""

static func _resource_pool_grant_error(grant: Dictionary) -> String:
	if grant.size() != 3 or not grant.has_all(["source_instance_id", "resource_pool"]):
		return "Resource pool grant requires source_instance_id and resource_pool."
	var sid: Variant = grant.get("source_instance_id", "")
	if not sid is String or str(sid).strip_edges().is_empty() or "|" in str(sid):
		return "Resource pool grant requires a valid nonempty source_instance_id."
	if not grant.resource_pool is Dictionary:
		return "Resource pool grant requires a resource_pool object."
	return _resource_pool_supported_error({"resource_pool": grant.resource_pool})

static func _casting_source_grant_error(grant: Dictionary, resolve_references: bool) -> String:
	for field in grant:
		if str(field) not in CASTING_SOURCE_FIELDS:
			return "Casting source grant contains unsupported field '%s'." % str(field)
	var sid: Variant = grant.get("id", "")
	var sname: Variant = grant.get("name", "")
	if not sid is String or str(sid).strip_edges().is_empty() or "|" in str(sid):
		return "Casting source grant requires a valid nonempty ID."
	if not sname is String or str(sname).strip_edges().is_empty():
		return "Casting source grant requires a nonempty name."
	var mode: Variant = grant.get("mode", "")
	if not mode is String or str(mode) not in CASTING_SOURCE_MODES:
		return "Unsupported casting source mode '%s'." % str(mode)
	var ability: Variant = grant.get("ability", "")
	if not ability is String or str(ability) not in AbilityScores.ABILITIES:
		return "Casting source grant requires a valid spellcasting ability."
	var spells: Variant = grant.get("spells", null)
	if not spells is Array or spells.is_empty() or spells.size() > 16:
		return "Casting source grant requires one to sixteen spells."
	var seen := {}
	for spell_id in spells:
		if not spell_id is String or str(spell_id).is_empty() or seen.has(spell_id):
			return "Casting source grant contains an invalid or duplicate spell ID."
		seen[spell_id] = true
		if resolve_references:
			var spell := DataLoader.get_spell(str(spell_id))
			if spell.is_empty():
				return "Casting source grant references unknown spell '%s'." % str(spell_id)
			if str(mode) == "ritual" and (not bool(spell.get("ritual", false)) or int(spell.get("level", 0)) < 1):
				return "Ritual casting source requires level 1+ ritual spells ('%s')." % str(spell_id)
	if str(mode) == "free_cast":
		if not ResourcePoolRules._integer(grant.get("uses"), 1, 20):
			return "Free-cast casting source requires uses from 1 to 20."
		if grant.has("uses_per") and (not grant.uses_per is String or str(grant.uses_per) not in FREE_CAST_CADENCES):
			return "Free-cast casting source has an unsupported recovery cadence."
	else:
		if grant.has("uses") or grant.has("uses_per"):
			return "Only free_cast casting sources accept uses or uses_per."
	if grant.has("slot_payment_allowed") and not grant.slot_payment_allowed is bool:
		return "Casting source slot_payment_allowed must be boolean."
	if grant.has("ritual_allowed") and not grant.ritual_allowed is bool:
		return "Casting source ritual_allowed must be boolean."
	if grant.has("maximum_spell_level") and not ResourcePoolRules._integer(grant.maximum_spell_level, 0, 9):
		return "Casting source maximum_spell_level must be an integer from 0 to 9."
	return ""

static func _casting_source_feature(grant: Dictionary) -> Dictionary:
	var mode := str(grant.get("mode", ""))
	var effect := {
		"spells": grant.get("spells", []).duplicate(),
		"ability": str(grant.get("ability", "INT")),
		"maximum_spell_level": int(grant.get("maximum_spell_level", 9)),
	}
	match mode:
		"always_prepared":
			effect["type"] = "always_prepared_spells"
			effect["slot_payment_allowed"] = bool(grant.get("slot_payment_allowed", true))
			effect["ritual_allowed"] = bool(grant.get("ritual_allowed", false))
		"ritual":
			effect["type"] = "always_prepared_spells"
			effect["ritual_only"] = true
			effect["ritual_allowed"] = true
			effect["slot_payment_allowed"] = false
		"free_cast":
			effect["type"] = "spell_free_cast"
			effect["uses"] = int(grant.get("uses", 1))
			effect["uses_per"] = str(grant.get("uses_per", "long_rest"))
			effect["slot_payment_allowed"] = bool(grant.get("slot_payment_allowed", false))
			effect["ritual_allowed"] = bool(grant.get("ritual_allowed", false))
	return {
		"id": str(grant.get("id", "")),
		"name": str(grant.get("name", "")),
		"type": "passive",
		"effects": [effect],
	}

static func grants_error(grants: Variant, resolve_references: bool = true) -> String:
	if not grants is Array or grants.size() > 32: return "Permanent grants must be a bounded array."
	for grant in grants:
		if not grant is Dictionary: return "Permanent grant must be an object."
		match grant.get("type", ""):
			"proficiency_grant":
				if grant.size() < 2: return "Empty proficiency grant."
				for field in grant:
					if field == "type": continue
					if field not in PROFICIENCIES + ["expertise"] or not grant[field] is Array or grant[field].is_empty() or grant[field].size() > 30: return "Invalid proficiency field."
					var seen: Array = []
					for value in grant[field]:
						if not value is String or value.is_empty() or value in seen: return "Invalid or duplicate proficiency."
						seen.append(value)
						if field in ["skill_proficiencies", "expertise"] and value not in DataLoader.VALID_SKILLS: return "Unknown skill."
						if field == "armor_proficiencies" and value not in ["light", "medium", "heavy", "shields"]: return "Unknown armor proficiency."
						if resolve_references and field == "weapon_proficiencies" and value not in ["simple", "martial"] and DataLoader.get_item(value).get("type", "") != "weapon": return "Unknown weapon proficiency."
						if field == "saving_throw_proficiencies" and value not in AbilityScores.ABILITIES: return "Unknown saving throw."
						if resolve_references and field == "tool_proficiencies" and DataLoader.get_item(value).get("type", "") != "tool": return "Unknown tool."
			"equipment_grant":
				if grant.size() != 3 or not grant.has_all(["item_id", "quantity"]) or not grant.item_id is String or grant.item_id.is_empty() or (resolve_references and DataLoader.get_item(grant.item_id).is_empty()) or not ResourcePoolRules._integer(grant.quantity, 1, 20): return "Invalid equipment grant."
			"ability_delta":
				if grant.size() != 4 or not grant.has_all(["ability", "amount", "maximum"]) or grant.ability not in AbilityScores.ABILITIES or not ResourcePoolRules._integer(grant.amount, 1, 10) or not ResourcePoolRules._integer(grant.maximum, 1, 30): return "Invalid permanent ability delta."
			"max_hp_delta":
				if grant.size() != 2 or not ResourcePoolRules._integer(grant.get("amount"), 1, 100): return "Invalid permanent HP delta."
			"passive_feature_grant":
				var err := _passive_feature_grant_error(grant)
				if not err.is_empty(): return err
			"active_feature_grant":
				var err := _active_feature_grant_error(grant)
				if not err.is_empty(): return err
			"resource_pool_grant":
				var err := _resource_pool_grant_error(grant)
				if not err.is_empty(): return err
			"casting_source_grant":
				var err := _casting_source_grant_error(grant, resolve_references)
				if not err.is_empty(): return err
			var unsupported_type:
				return "Unsupported permanent grant '%s'." % str(unsupported_type)
	return ""

static func enabled(class_id: String) -> bool:
	return DataLoader.get_character_class(class_id).has("permanent_progression")

## Reconstruct the required acquisition receipts from the actual ordered level choices.
static func expected_receipts(history: Array) -> Dictionary:
	var receipts := {}
	var allocation := {}
	for index in history.size():
		var id: String = history[index]
		allocation[id] = int(allocation.get(id, 0)) + 1
		var p: Dictionary = DataLoader.get_character_class(id).permanent_progression
		if int(allocation[id]) == 1:
			var boundary := "starting" if index == 0 else "multiclass"
			receipts[id + "|" + boundary] = {"class_id":id, "boundary":boundary, "character_level":index+1, "class_level":1, "grants":p[boundary].duplicate(true)}
		for owned_id in allocation:
			var owned: Dictionary = DataLoader.get_character_class(owned_id).permanent_progression
			for entry in owned.levels:
				var key: String = owned_id + "|level:" + entry.id
				var value := int(allocation[owned_id]) if entry.basis in CLASS_BASES else index+1
				if value >= int(entry.at) and not receipts.has(key):
					receipts[key] = {"class_id":owned_id, "boundary":entry.basis, "character_level":index+1, "class_level":allocation[owned_id], "grants":entry.grants.duplicate(true)}
	return receipts

static func saved_error(dto: Dictionary) -> String:
	var state: Variant = dto.get("permanent_progression", {})
	if not enabled(str(dto.get("class_id", ""))):
		return "Unexpected permanent progression state." if not state is Dictionary or not state.is_empty() else ""
	var allocation_error := Character.saved_class_levels_error(dto)
	if not allocation_error.is_empty(): return allocation_error
	if not state is Dictionary or state.size() != 3 or not state.has_all(["history", "receipts", "pending_levels"]): return "Permanent progression state is missing or malformed."
	if not state.history is Array or state.history.is_empty() or state.history.size() != int(dto.get("level", 0)) or state.history.size() > 20 or state.history[0] != dto.get("class_id"): return "Invalid ordered class history."
	if not ResourcePoolRules._integer(state.pending_levels, 0, 20-state.history.size()): return "Invalid pending progression levels."
	var allocation := {}
	for id in state.history:
		if not id is String or not enabled(id) or not definition_error(DataLoader.get_character_class(id)).is_empty(): return "Progression class is unavailable."
		if id != dto.class_id and not DataLoader.get_character_class(id).get("features_by_level", {}).is_empty(): return "Secondary native features are unavailable in this progression host."
		allocation[id] = int(allocation.get(id, 0)) + 1
	if allocation.size() > 12: return "Too many progression classes."
	if int(dto.get("proficiency_bonus", 0)) != 2 + int((state.history.size()-1)/4): return "Permanent proficiency bonus disagrees with character level."
	var saved_allocation: Dictionary = dto.get("class_levels", {})
	if saved_allocation.size() != allocation.size(): return "Progression history disagrees with class allocation."
	for id in allocation:
		if int(saved_allocation.get(id, -1)) != int(allocation[id]): return "Progression history disagrees with class allocation."
	if not state.receipts is Dictionary or not same_json(state.receipts, expected_receipts(state.history)): return "Permanent acquisition receipts are missing or changed."
	var saved_pools: Variant = dto.get("numeric_resource_pools", {})
	var saved_uses: Variant = dto.get("feature_uses", {})
	var owner_id := str(dto.get("character_id", ""))
	for receipt in state.receipts.values():
		for grant in receipt.grants:
			match str(grant.get("type", "")):
				"proficiency_grant":
					for field in PROFICIENCIES:
						if not dto.get(field, []) is Array: return "Malformed permanent proficiency array."
						for value in grant.get(field, []):
							if value not in dto.get(field, []): return "Missing permanent proficiency."
					for skill in grant.get("expertise", []):
						if skill not in dto.get("skill_proficiencies", []): return "Permanent expertise requires its proficiency."
				"resource_pool_grant":
					if not saved_pools is Dictionary: return "Malformed permanent resource pools."
					var sid := str(grant.get("source_instance_id", ""))
					var pool: Variant = saved_pools.get(sid, null)
					if not pool is Dictionary or str(pool.get("owner_id", "")) != owner_id or str(pool.get("source_instance_id", "")) != sid or str(pool.get("definition_id", "")) != str(grant.get("resource_pool", {}).get("id", "")):
						return "Missing or inconsistent permanent resource pool '%s'." % sid
				"active_feature_grant":
					var feature: Dictionary = grant.get("feature", {})
					if feature.has("resource_pool"):
						if not saved_pools is Dictionary: return "Malformed permanent resource pools."
						var sid := str(feature.get("source_instance_id", feature.get("id", "")))
						var pool: Variant = saved_pools.get(sid, null)
						if not pool is Dictionary or str(pool.get("owner_id", "")) != owner_id or str(pool.get("source_instance_id", "")) != sid or str(pool.get("definition_id", "")) != str(feature.get("resource_pool", {}).get("id", "")):
							return "Missing or inconsistent active feature resource pool '%s'." % sid
					else:
						if not saved_uses is Dictionary: return "Malformed permanent feature uses."
						var use_key := str(feature.get("resource_id", feature.get("id", "")))
						if saved_uses.has(use_key) and not ResourcePoolRules._integer(saved_uses[use_key], 0, ResourcePoolRules.MAX_CAPACITY):
							return "Invalid permanent active feature uses for '%s'." % use_key
				"casting_source_grant":
					if str(grant.get("mode", "")) == "free_cast":
						if not saved_uses is Dictionary: return "Malformed permanent feature uses."
						var free_key := Character._free_spell_cast_resource_id(str(grant.get("id", "")))
						if not saved_uses.has(free_key) or not ResourcePoolRules._integer(saved_uses[free_key], 0, int(grant.get("uses", 1))):
							return "Missing or invalid permanent free-cast uses for '%s'." % str(grant.get("id", ""))
	return ""

static func initialize(c: Character) -> void:
	c.class_levels = {c.class_id:1}
	c.permanent_progression = {"history":[c.class_id], "receipts":{}, "pending_levels":0}
	_apply_new(c)

static func request_level(c: Character) -> bool:
	if not saved_error(c.to_dict()).is_empty() or c.level + int(c.permanent_progression.pending_levels) >= 20: return false
	c.permanent_progression.pending_levels += 1
	return true


static func award_xp(c: Character, amount: int) -> Dictionary:
	if c == null or amount <= 0 or not enabled(c.class_id) or c.xp < 0 or not saved_error(c.to_dict()).is_empty():
		return {"success": false, "message": "XP could not be awarded to this character."}
	var before := c.xp
	c.xp = mini(2147483647, c.xp + amount)
	var threshold_level := level_for_xp(c.xp)
	var eligible_pending := maxi(0, mini(20, threshold_level) - c.level)
	var old_pending := int(c.permanent_progression.get("pending_levels", 0))
	c.permanent_progression.pending_levels = mini(20 - c.level, maxi(old_pending, eligible_pending))
	return {"success": true, "xp_awarded": c.xp - before, "xp_total": c.xp, "threshold_level": threshold_level, "pending_levels": int(c.permanent_progression.pending_levels)}


static func level_for_xp(total_xp: int) -> int:
	var result := 1
	for index in XP_THRESHOLDS.size():
		if total_xp < int(XP_THRESHOLDS[index]): break
		result = index + 1
	return result

static func available_classes(c: Character) -> Array[String]:
	var out: Array[String] = []
	if c == null or not enabled(c.class_id): return out
	var current_classes: Dictionary = c.class_levels if not c.class_levels.is_empty() else {c.class_id: 1}
	for id in DataLoader.classes:
		var data := DataLoader.get_character_class(id)
		var already_acquired := current_classes.has(id)
		var entry_error := "" if already_acquired else multiclass_prerequisite_error(c, id)
		if enabled(id) and definition_error(data).is_empty() and entry_error.is_empty() and (already_acquired or data.get("features_by_level", {}).is_empty()): out.append(id)
	out.sort()
	return out


## Requirement for adding a new class. Existing class levels remain eligible if
## a score later falls; the gate applies when the first level is entered.
static func multiclass_prerequisite_error(c: Character, proposed_class_id: String) -> String:
	if c == null or c.class_levels.has(proposed_class_id) or (c.class_levels.is_empty() and c.class_id == proposed_class_id): return ""
	var current_classes: Array = c.class_levels.keys() if not c.class_levels.is_empty() else [c.class_id]
	var classes: Array = [proposed_class_id]
	for current_id in current_classes:
		if str(current_id) not in classes: classes.append(str(current_id))
	for class_id in classes:
		var data := DataLoader.get_character_class(str(class_id))
		var requirement: Dictionary = data.get("multiclass_prerequisite", {"all": [str(data.get("primary_ability", ""))]})
		for ability in requirement.get("all", []):
			var score := entry_score(c, str(ability))
			if score < 13: return "%s requires %s 13 (current score %d)." % [str(data.get("name", class_id)), str(ability), score]
		var any_abilities: Array = requirement.get("any", [])
		if not any_abilities.is_empty() and not any_abilities.any(func(ability): return entry_score(c, str(ability)) >= 13):
			var scores: Array[String] = []
			for ability in any_abilities: scores.append("%s %d" % [str(ability), entry_score(c, str(ability))])
			return "%s requires one of these scores to be 13: %s." % [str(data.get("name", class_id)), ", ".join(scores)]
	return ""

## The actor's own permanent score. Actor projection and Wild Shape replace the
## live AbilityScores object with form scores; the entry gate reads the
## recorded originals instead (SRD 5.2.1 multiclassing uses your own scores).
static func entry_score(c: Character, ability: String) -> int:
	var key := ability.to_upper().left(3)
	var projection := ActorProjectionRules.active(c)
	var original: Variant = projection.record.projection.get("original", {}).get("ability_scores", {}) if not projection.is_empty() else c.wild_shape_state.get("original_ability_scores", {})
	if original is Dictionary and original.has(key): return int(original[key])
	return c.ability_scores.get_permanent_score(key)

static func preflight_initial_error(c: Character, p_class_id: String, scores: AbilityScores) -> String:
	if c == null: return "Character is required."
	var definition := DataLoader.get_character_class(p_class_id)
	var def_err := definition_error(definition)
	if not def_err.is_empty(): return def_err
	var initial := expected_receipts([p_class_id])
	if not can_fit(c, initial): return "Granted equipment will not fit in the backpack."
	return _preflight_receipts_error(c, [p_class_id], initial, scores)

static func advance_error(c: Character, class_id: String, captured_state: Dictionary) -> String:
	if c == null: return "Character is required."
	if GameManager.current_state == GameManager.GameState.COMBAT: return "Cannot advance class levels during combat."
	if c.permanent_progression != captured_state: return "Progression state changed before confirmation."
	var saved_err := saved_error(c.to_dict())
	if not saved_err.is_empty(): return saved_err
	if int(c.permanent_progression.get("pending_levels", 0)) <= 0: return "No pending level entitlements available."
	if c.level >= 20: return "Character has already reached maximum level."
	if class_id not in available_classes(c):
		var data := DataLoader.get_character_class(class_id)
		if data.is_empty() or not enabled(class_id): return "Selected class is not enabled for permanent progression."
		var def_err := definition_error(data)
		if not def_err.is_empty(): return def_err
		var prereq_err := multiclass_prerequisite_error(c, class_id)
		if not prereq_err.is_empty(): return prereq_err
		if not c.class_levels.has(class_id) and not data.get("features_by_level", {}).is_empty():
			return "Secondary native features are unavailable in this progression host."
		return "Selected class is unavailable."
	if not c.class_levels.has(class_id) and c.class_levels.size() >= 12: return "Too many progression classes."
	var history: Array = c.permanent_progression.history.duplicate()
	history.append(class_id)
	var receipts := expected_receipts(history)
	if not can_fit(c, receipts): return "Granted equipment will not fit in the backpack."
	return _preflight_receipts_error(c, history, receipts, c.ability_scores)

static func _preflight_receipts_error(c: Character, history: Array, receipts: Dictionary, base_scores: AbilityScores) -> String:
	var existing_receipts: Dictionary = c.permanent_progression.get("receipts", {})
	var target_allocation := {}
	for id in history:
		target_allocation[id] = int(target_allocation.get(id, 0)) + 1
	var probe := Character.new()
	probe.character_id = c.character_id
	probe.class_id = str(history[0])
	probe.class_levels = target_allocation
	probe.level = history.size()
	probe.proficiency_bonus = 2 + int((history.size() - 1) / 4)
	probe.ability_scores = base_scores.duplicate_scores() if base_scores != null else AbilityScores.new()
	var seen_features := {}
	var seen_pools := {}
	for key in receipts:
		if existing_receipts.has(key): continue
		for grant in receipts[key].grants:
			var gtype := str(grant.get("type", ""))
			if gtype == "ability_delta":
				var amount := mini(int(grant.amount), maxi(0, int(grant.maximum) - probe.ability_scores.get_permanent_score(grant.ability)))
				if amount > 0:
					probe.ability_scores.set_score(grant.ability, probe.ability_scores.get_permanent_score(grant.ability) + amount)
			var fid := _grant_feature_id(grant)
			if not fid.is_empty():
				if c.has_feature(fid) or seen_features.has(fid):
					return "Permanent feature '%s' is already owned." % fid
				seen_features[fid] = true
			var pid := _grant_pool_source_id(grant)
			if not pid.is_empty():
				if c.character_id.strip_edges().is_empty():
					return "A permanent resource pool requires an identified owning character."
				if c.numeric_resource_pools.has(pid) or seen_pools.has(pid):
					return "Permanent resource pool source '%s' is already owned." % pid
				var pool_def := _grant_pool_definition(grant)
				var def_err := _resource_pool_supported_error(pool_def)
				if not def_err.is_empty(): return def_err
				var cap_res := SharedStepExecutor.evaluate_actor_formula(pool_def.resource_pool.capacity_formula, probe)
				if not cap_res.get("success", false) or not ResourcePoolRules._integer(cap_res.get("value", null), 0, ResourcePoolRules.MAX_CAPACITY):
					return "Permanent resource pool capacity must resolve to an integer from 0 to 100."
				if int(pool_def.resource_pool.initial_quantity) > int(cap_res.value):
					return "Permanent resource pool initial quantity exceeds capacity."
				if pool_def.resource_pool.has("die_size") and not ResourcePoolRules.evaluate_die_size(pool_def.resource_pool.die_size, probe).get("success", false):
					return "Permanent resource pool die progression is unavailable."
				seen_pools[pid] = true
	return ""

static func advance(c: Character, class_id: String, captured_state: Dictionary) -> bool:
	if not advance_error(c, class_id, captured_state).is_empty(): return false
	c.level += 1
	c.class_levels[class_id] = int(c.class_levels.get(class_id, 0)) + 1
	if not HitDiceRules.add_class_level(c, class_id):
		c.level -= 1
		c.class_levels[class_id] = int(c.class_levels[class_id]) - 1
		return false
	c.permanent_progression.history.append(class_id)
	c.permanent_progression.pending_levels -= 1
	c.proficiency_bonus = 2 + int((c.level-1)/4)
	var p: Dictionary = DataLoader.get_character_class(class_id).permanent_progression
	var hp_gain := maxi(1, int(p.level_hit_points) + AbilityScores.get_modifier(c.ability_scores.get_permanent_score("CON"))) + c._max_hp_per_level_amount()
	c.max_hp += hp_gain
	if c.is_alive and not c.is_dead(): c.current_hp = c.max_hp
	_apply_new(c)
	if class_id == c.class_id: c._unlock_features_for_level(c.get_class_level())
	c._recalculate_ac()
	return true

static func can_fit(c: Character, receipts: Dictionary) -> bool:
	var count := 0
	for key in receipts:
		if c.permanent_progression.get("receipts", {}).has(key): continue
		for grant in receipts[key].grants:
			if grant.type == "equipment_grant": count += int(grant.quantity)
	return c.inventory.backpack.size() + count <= Inventory.MAX_BACKPACK_SIZE

static func _apply_new(c: Character) -> void:
	var expected := expected_receipts(c.permanent_progression.history)
	for key in expected:
		if c.permanent_progression.receipts.has(key): continue
		for grant in expected[key].grants:
			match grant.type:
				"proficiency_grant":
					for field in PROFICIENCIES:
						var values: Array = c.get(field)
						for value in grant.get(field, []):
							if value not in values: values.append(value)
					for skill in grant.get("expertise", []):
						if skill not in c.skill_proficiencies: c.skill_proficiencies.append(skill)
				"equipment_grant":
					for _copy in int(grant.quantity): c.inventory.add_item(grant.item_id)
				"ability_delta":
					var hp_before := c.current_hp
					var was_dead := c.is_dead() or not c.is_alive
					var amount := mini(int(grant.amount), maxi(0, int(grant.maximum)-c.ability_scores.get_permanent_score(grant.ability)))
					if amount > 0: ClassProgression.increase_score(c, grant.ability, amount)
					if was_dead: c.current_hp = hp_before
				"max_hp_delta":
					c.max_hp += int(grant.amount)
					if c.is_alive and not c.is_dead(): c.current_hp += int(grant.amount)
				"passive_feature_grant":
					var feature: Dictionary = grant.feature.duplicate(true)
					if not c.has_feature(str(feature.id)):
						c.features.append(feature)
						c._apply_passive_feature(feature, true)
				"active_feature_grant":
					var feature: Dictionary = grant.feature.duplicate(true)
					if not c.has_feature(str(feature.id)):
						c.features.append(feature)
						if feature.has("resource_pool"):
							var sid := str(feature.get("source_instance_id", feature.id))
							if not c.numeric_resource_pools.has(sid):
								ResourcePoolRules.acquire(c, feature, sid)
						else:
							var pool := str(feature.get("resource_id", feature.id))
							if not c.feature_uses.has(pool):
								c.feature_uses[pool] = c.get_feature_max_uses(pool)
				"resource_pool_grant":
					var sid := str(grant.source_instance_id)
					if not c.numeric_resource_pools.has(sid):
						ResourcePoolRules.acquire(c, {"resource_pool": grant.resource_pool}, sid)
				"casting_source_grant":
					var feature := _casting_source_feature(grant)
					if not c.has_feature(str(feature.id)):
						c.features.append(feature)
						c._apply_passive_feature(feature, true)
		c.permanent_progression.receipts[key] = expected[key].duplicate(true)

## Rebuild permanently acquired feature definitions on restore without replaying
## one-time grants, refilling uses, or duplicating resource pools.
static func restore_features(c: Character) -> void:
	if c == null or not enabled(c.class_id) or c.permanent_progression.is_empty(): return
	var receipts: Variant = c.permanent_progression.get("receipts", {})
	if not receipts is Dictionary: return
	for receipt in receipts.values():
		if not receipt is Dictionary or not receipt.get("grants", []) is Array: continue
		for grant in receipt.grants:
			if not grant is Dictionary: continue
			match str(grant.get("type", "")):
				"passive_feature_grant":
					var feature: Dictionary = grant.get("feature", {}).duplicate(true)
					if not feature.is_empty() and not c.has_feature(str(feature.get("id", ""))):
						c.features.append(feature)
						c._apply_passive_feature(feature, false)
				"active_feature_grant":
					var feature: Dictionary = grant.get("feature", {}).duplicate(true)
					if not feature.is_empty() and not c.has_feature(str(feature.get("id", ""))):
						c.features.append(feature)
				"casting_source_grant":
					var feature := _casting_source_feature(grant)
					if not str(feature.get("id", "")).is_empty() and not c.has_feature(str(feature.id)):
						c.features.append(feature)
						c._apply_passive_feature(feature, false)

static func retains(c: Character, field: String, value: String) -> bool:
	for receipt in c.permanent_progression.get("receipts", {}).values():
		for grant in receipt.grants:
			if grant.type == "proficiency_grant" and (value in grant.get(field, []) or (field == "skill_proficiencies" and value in grant.get("expertise", []))): return true
	return false

static func expertise(c: Character, skill: String) -> bool:
	return retains(c, "expertise", skill)


## Godot's Dictionary equality distinguishes JSON floats from integral runtime values.
## Compare the same plain JSON representation after validating the bounded state.
static func same_json(a: Variant, b: Variant) -> bool:
	return JSON.parse_string(JSON.stringify(a)) == JSON.parse_string(JSON.stringify(b))

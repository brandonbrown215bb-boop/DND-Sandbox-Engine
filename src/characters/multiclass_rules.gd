## CXM-63 / S-234: secondary class acquisition and multiclassing through total
## level 5 (and up to 20). Uses PermanentProgressionRules permanent-13 entry
## gates, HitDiceRules per-class Hit Dice, SpellSlotRules combined + Pact Magic
## slot progression, non-stacking Extra Attack and non-stacking base AC, and
## SpeciesRules total-level trait sync.
class_name MulticlassRules
extends RefCounted

const STATE_KEY := "multiclass_state"
const MAX_TOTAL_LEVEL := 20

## SRD 5.2.1 p.25 restricted multiclass proficiencies fallback when class JSON
## does not yet declare an explicit "multiclass_proficiencies" block.
const SRD_MULTICLASS_PROFICIENCIES := {
	"barbarian": {"armor": ["shields"], "weapons": ["martial"]},
	"bard": {"armor": ["light"], "skill_pick": 1, "skill_from": "any", "tool_pick": 1, "tool_from_class_choices": true},
	"cleric": {"armor": ["light", "medium", "shields"]},
	"druid": {"armor": ["light", "shields"]},
	"fighter": {"armor": ["light", "medium", "shields"], "weapons": ["martial"]},
	"monk": {},
	"paladin": {"armor": ["light", "medium", "shields"], "weapons": ["martial"]},
	"ranger": {"armor": ["light", "medium", "shields"], "weapons": ["martial"], "skill_pick": 1, "skill_from_class_choices": true},
	"rogue": {"armor": ["light"], "tools": ["thieves_tools"], "skill_pick": 1, "skill_from_class_choices": true},
	"sorcerer": {},
	"warlock": {"armor": ["light"]},
	"wizard": {},
}


static func multiclass_proficiencies(class_id: String) -> Dictionary:
	var data := DataLoader.get_character_class(class_id)
	if data.is_empty():
		return {}
	if data.get("multiclass_proficiencies") is Dictionary:
		return data["multiclass_proficiencies"]
	return SRD_MULTICLASS_PROFICIENCIES.get(class_id, {})


static func class_allocation(c: Character) -> Dictionary:
	if c == null or c.class_id.is_empty():
		return {}
	if not c.class_levels.is_empty():
		return c.class_levels.duplicate(true)
	return {c.class_id: maxi(1, c.level)}


static func is_multiclassed(c: Character) -> bool:
	return class_allocation(c).size() > 1


static func prerequisite_error(c: Character, target_class_id: String) -> String:
	if c == null or c.class_id.is_empty():
		return "Character has no primary class."
	if GameManager.current_state == GameManager.GameState.COMBAT:
		return "Cannot gain a class level during combat."
	if c.level >= MAX_TOTAL_LEVEL:
		return "Character is already at maximum level."
	var data := DataLoader.get_character_class(target_class_id)
	if data.is_empty():
		return "Unknown class '%s'." % target_class_id
	if PermanentProgressionRules.enabled(target_class_id):
		return "Class '%s' uses permanent progression fixtures." % target_class_id
	# Existing classes remain eligible even if a score later dropped below 13.
	var alloc := class_allocation(c)
	if alloc.has(target_class_id):
		return ""
	if alloc.size() >= 12:
		return "Maximum number of classes reached."
	for cur_id in alloc:
		var cur_data := DataLoader.get_character_class(str(cur_id))
		if cur_data.is_empty():
			return "Current class '%s' is unavailable." % str(cur_id)
		var cur_req: Dictionary = cur_data.get("multiclass_prerequisite", {"all": [str(cur_data.get("primary_ability", ""))]})
		for a in cur_req.get("all", []) + cur_req.get("any", []):
			if str(a).to_upper().left(3) not in AbilityScores.ABILITIES:
				return "Current class '%s' has no valid prerequisite ability." % str(cur_id)
	var target_req: Dictionary = data.get("multiclass_prerequisite", {"all": [str(data.get("primary_ability", ""))]})
	for a in target_req.get("all", []) + target_req.get("any", []):
		if str(a).to_upper().left(3) not in AbilityScores.ABILITIES:
			return "Class '%s' has no valid prerequisite ability." % target_class_id
	return PermanentProgressionRules.multiclass_prerequisite_error(c, target_class_id)


static func available_classes(c: Character) -> Array[String]:
	var out: Array[String] = []
	if c == null or c.class_id.is_empty() or c.level >= MAX_TOTAL_LEVEL:
		return out
	for id in DataLoader.classes:
		var cid := str(id)
		if cid in ["familiar", "created_actor", "created_creature"]:
			continue
		if prerequisite_error(c, cid).is_empty():
			out.append(cid)
	out.sort()
	return out


static func skill_options_for_entry(c: Character, target_class_id: String) -> Array[String]:
	var profs := multiclass_proficiencies(target_class_id)
	if int(profs.get("skill_pick", 0)) <= 0:
		return []
	var pool: Array = []
	if str(profs.get("skill_from", "")) == "any":
		pool = DataLoader.VALID_SKILLS
	elif bool(profs.get("skill_from_class_choices", false)):
		pool = DataLoader.get_character_class(target_class_id).get("skill_choices", {}).get("from", [])
	elif profs.get("skill_from") is Array:
		pool = profs["skill_from"]
	var out: Array[String] = []
	for s in pool:
		var sk := str(s)
		if sk in DataLoader.VALID_SKILLS and (c == null or sk not in c.skill_proficiencies):
			out.append(sk)
	return out


static func tool_options_for_entry(c: Character, target_class_id: String) -> Array[String]:
	var profs := multiclass_proficiencies(target_class_id)
	if int(profs.get("tool_pick", 0)) <= 0:
		return []
	var pool: Array = []
	if bool(profs.get("tool_from_class_choices", false)):
		pool = DataLoader.get_character_class(target_class_id).get("tool_choices", {}).get("from", [])
	elif profs.get("tool_from") is Array:
		pool = profs["tool_from"]
	var out: Array[String] = []
	for t in pool:
		var tid := str(t)
		if not tid.is_empty() and DataLoader.get_item(tid).get("type", "") == "tool" and (c == null or tid not in c.tool_proficiencies):
			out.append(tid)
	return out


## Gain a level in target_class_id (either primary or a secondary class).
## options: {"hp_mode": "average"|"roll", "skill": String, "tool": String, "subclass_id": String, "require_earned_opportunity": bool}
static func advance_level(c: Character, target_class_id: String, options: Dictionary = {}) -> Dictionary:
	var require_earned := bool(options.get("require_earned_opportunity", false))
	if require_earned and (c == null or c.pending_level_ups <= 0):
		return {"success": false, "message": "No earned level-up available. Reach a campaign milestone first."}
	var err := prerequisite_error(c, target_class_id)
	if not err.is_empty():
		return {"success": false, "message": err}
	var target_data := DataLoader.get_character_class(target_class_id)
	var alloc := class_allocation(c)
	var is_new_class := not alloc.has(target_class_id)
	var new_class_level := int(alloc.get(target_class_id, 0)) + 1

	# Validate multiclass skill/tool choices on first entry into a secondary class.
	var chosen_skill := str(options.get("skill", ""))
	var chosen_tool := str(options.get("tool", ""))
	if is_new_class:
		var skill_opts := skill_options_for_entry(c, target_class_id)
		if not skill_opts.is_empty():
			if chosen_skill.is_empty():
				chosen_skill = skill_opts[0]
			elif chosen_skill not in skill_opts:
				return {"success": false, "message": "Invalid multiclass skill choice '%s'." % chosen_skill}
		var tool_opts := tool_options_for_entry(c, target_class_id)
		if not tool_opts.is_empty():
			if chosen_tool.is_empty():
				chosen_tool = tool_opts[0]
			elif chosen_tool not in tool_opts:
				return {"success": false, "message": "Invalid multiclass tool choice '%s'." % chosen_tool}

	# Ensure explicit class_levels and HitDice pools exist before mutating.
	if c.class_levels.is_empty():
		c.class_levels = {c.class_id: c.level}
	if c.hit_dice_pools.is_empty():
		HitDiceRules.initialize_acquired_levels(c)

	var state := _ensure_state(c)
	var previous_maxima := c.level_up_snapshot()

	# 1. Advance total level, class allocation, PB, and Hit Dice.
	c.level += 1
	c.class_levels[target_class_id] = new_class_level
	if not HitDiceRules.add_class_level(c, target_class_id):
		c.level -= 1
		if new_class_level == 1:
			c.class_levels.erase(target_class_id)
		else:
			c.class_levels[target_class_id] = new_class_level - 1
		return {"success": false, "message": "Could not add Hit Die for %s." % target_class_id}
	c.proficiency_bonus = 2 + int(floor(float(c.level - 1) / 4.0))

	# 2. Later-level HP gain (NEVER first-level max HP a second time!).
	var sides := HitDiceRules.class_hit_die_sides(target_class_id)
	if sides <= 0:
		sides = 8
	var base_hp := Dice.roll(sides, c) if str(options.get("hp_mode", "average")) == "roll" else int(sides / 2) + 1
	var con_mod := AbilityScores.get_modifier(c.ability_scores.get_permanent_score("CON"))
	var hp_gain := maxi(1, base_hp + con_mod) + c._max_hp_per_level_amount()
	c.max_hp += hp_gain
	if c.is_alive and not c.is_dead():
		c.current_hp = c.max_hp

	# 3. Restricted multiclass proficiencies on first secondary class entry (NO gear, NO saving throws).
	var granted_profs := {"armor": [], "weapons": [], "skills": [], "tools": []}
	if is_new_class:
		var profs := multiclass_proficiencies(target_class_id)
		for armor in profs.get("armor", []):
			var a := str(armor)
			if a not in c.armor_proficiencies:
				c.armor_proficiencies.append(a)
				granted_profs["armor"].append(a)
		for weapon in profs.get("weapons", []):
			var w := str(weapon)
			if w not in c.weapon_proficiencies:
				c.weapon_proficiencies.append(w)
				granted_profs["weapons"].append(w)
		for tool_id in profs.get("tools", []):
			var tid := str(tool_id)
			if not tid.is_empty() and DataLoader.get_item(tid).get("type", "") == "tool" and tid not in c.tool_proficiencies:
				c.tool_proficiencies.append(tid)
				granted_profs["tools"].append(tid)
		if not chosen_skill.is_empty() and chosen_skill not in c.skill_proficiencies:
			c.skill_proficiencies.append(chosen_skill)
			granted_profs["skills"].append(chosen_skill)
		if not chosen_tool.is_empty() and chosen_tool not in c.tool_proficiencies:
			c.tool_proficiencies.append(chosen_tool)
			granted_profs["tools"].append(chosen_tool)

	# 4. Unlock class features at new_class_level (and subclass features if applicable).
	var gained_features := _unlock_class_level_features(c, target_class_id, new_class_level, true)
	var chosen_sub := str(options.get("subclass_id", ""))
	if not chosen_sub.is_empty() and new_class_level >= int(target_data.get("subclass_level", 3)):
		choose_subclass(c, target_class_id, chosen_sub)

	# 5. Enforce non-stacking Extra Attack across all classes.
	recompute_extra_attacks(c)

	# 6. Update combined spellcasting + Pact Magic slots & spellbook learning.
	update_spell_slots(c)
	var cast_effect := _class_spellcasting_effect(target_class_id, new_class_level)
	if not cast_effect.is_empty() and target_class_id == c.class_id and not bool(cast_effect.get("separate_repertoire", false)):
		c.spell_choices_pending = true
	if _has_spellbook_equipment(target_data):
		c.wizard_spellbook_pending += 6 if new_class_level == 1 else 2
	# Same per-class bookkeeping as the single-class level_up(): pool top-ups,
	# sorcery/focus points, Metamagic/invocation picks and swap windows.
	c.apply_class_level_gain(target_class_id, new_class_level, previous_maxima)

	# 7. Sync total-character-level species grants (including Dwarf +1 HP per total level, level 3/5 spells/traits).
	SpeciesRules.sync_for_level(c)

	# 8. Recalculate non-stacking base AC.
	c._recalculate_ac()

	# 9. Consume earned opportunity (when gated) and record durable receipt.
	if require_earned:
		c.pending_level_ups = maxi(0, c.pending_level_ups - 1)
	state["history"].append(target_class_id)
	var receipt_key := "%s|%d" % [target_class_id, new_class_level]
	state["receipts"][receipt_key] = {
		"class_id": target_class_id,
		"class_level": new_class_level,
		"character_level": c.level,
		"hp_gain": hp_gain,
		"proficiencies": granted_profs,
		"features": gained_features,
	}

	return {
		"success": true,
		"class_id": target_class_id,
		"class_level": new_class_level,
		"total_level": c.level,
		"hp_gain": hp_gain,
		"proficiencies": granted_profs,
		"features": gained_features,
	}


static func choose_subclass(c: Character, target_class_id: String, subclass_id: String) -> bool:
	if c == null or target_class_id.is_empty() or subclass_id.is_empty():
		return false
	var sub := DataLoader.get_subclass(subclass_id)
	if sub.is_empty() or str(sub.get("class_id", "")) != target_class_id:
		return false
	var cls_data := DataLoader.get_character_class(target_class_id)
	var cls_level := c.get_class_level(target_class_id)
	if cls_level < int(cls_data.get("subclass_level", 3)):
		return false
	if target_class_id == c.class_id:
		return ClassProgression.choose_subclass(c, subclass_id)
	var state := _ensure_state(c)
	var subs: Dictionary = state.get("subclasses", {})
	if subs.has(target_class_id) and not str(subs[target_class_id]).is_empty():
		return false
	subs[target_class_id] = subclass_id
	state["subclasses"] = subs
	for lvl in range(1, cls_level + 1):
		_unlock_source_features(c, sub, lvl, true)
	recompute_extra_attacks(c)
	c._recalculate_ac()
	return true


static func secondary_subclass_id(c: Character, target_class_id: String) -> String:
	if c == null:
		return ""
	if target_class_id == c.class_id:
		return c.subclass_id
	var state: Variant = c.creation_choices.get(STATE_KEY, {})
	if state is Dictionary and state.get("subclasses") is Dictionary:
		return str(state["subclasses"].get(target_class_id, ""))
	return ""


## Non-stacking Extra Attack (SRD 5.2.1 p.25): taking Extra Attack from multiple
## classes does not stack. Only higher-tier features (e.g. Fighter's Two Extra
## Attacks) exceed 1 extra attack.
static func recompute_extra_attacks(c: Character) -> int:
	if c == null:
		return 0
	var per_class_max := {}
	var best_single := 0
	for feature in c.features:
		if str(feature.get("type", "")) != "passive":
			continue
		var owner_cls := str(feature.get("_owner_class_id", c.class_id))
		for effect in c._feature_effects(feature):
			if str(effect.get("type", "")) == "extra_attack":
				var cnt := int(effect.get("count", 1))
				per_class_max[owner_cls] = int(per_class_max.get(owner_cls, 0)) + cnt
	for cls_key in per_class_max:
		best_single = maxi(best_single, int(per_class_max[cls_key]))
	c.extra_attacks = best_single
	return best_single


## Rebuild secondary class features after Character.from_dict() without
## replaying HP, proficiencies, gear, or refilling spent pools.
static func sync_after_restore(c: Character) -> void:
	if c == null or c.class_levels.is_empty():
		return
	var normalized := {}
	for raw_cid in c.class_levels:
		normalized[str(raw_cid)] = int(c.class_levels[raw_cid])
	c.class_levels = normalized
	for raw_cid in c.class_levels:
		var cid := str(raw_cid)
		if cid == c.class_id:
			continue
		var cls_lvl := int(c.class_levels[raw_cid])
		for lvl in range(1, cls_lvl + 1):
			_unlock_class_level_features(c, cid, lvl, false)
	recompute_extra_attacks(c)
	SpeciesRules.restore_state(c)
	c._recalculate_ac()


static func saved_error(dto: Dictionary) -> String:
	var alloc_err := Character.saved_class_levels_error(dto)
	if not alloc_err.is_empty():
		return alloc_err
	var fc: Variant = dto.get("creation_choices", {})
	if not fc is Dictionary or not fc.has(STATE_KEY):
		return ""
	var state: Variant = fc[STATE_KEY]
	if not state is Dictionary:
		return "Multiclass state must be an object."
	var history: Variant = state.get("history", [])
	if not history is Array or history.size() != int(dto.get("level", 0)):
		return "Multiclass history length disagrees with character level."
	return ""


static func class_summary(c: Character) -> String:
	var alloc := class_allocation(c)
	var parts: Array[String] = []
	var keys: Array = alloc.keys()
	keys.sort()
	for cid in keys:
		var cname := str(DataLoader.get_character_class(str(cid)).get("name", cid))
		parts.append("%s %d" % [cname, int(alloc[cid])])
	return " / ".join(parts)


static func _ensure_state(c: Character) -> Dictionary:
	if not c.creation_choices.get(STATE_KEY) is Dictionary:
		var initial_history: Array = []
		for _i in maxi(1, c.level):
			initial_history.append(c.class_id)
		c.creation_choices[STATE_KEY] = {
			"history": initial_history,
			"subclasses": {},
			"receipts": {},
		}
	return c.creation_choices[STATE_KEY]


static func _unlock_class_level_features(c: Character, target_class_id: String, cls_level: int, acquiring: bool) -> Array[String]:
	var gained: Array[String] = []
	var cls_data := DataLoader.get_character_class(target_class_id)
	gained.append_array(_unlock_source_features(c, cls_data, cls_level, acquiring, target_class_id))
	var sub_id := secondary_subclass_id(c, target_class_id)
	if not sub_id.is_empty():
		gained.append_array(_unlock_source_features(c, DataLoader.get_subclass(sub_id), cls_level, acquiring, target_class_id))
	return gained


static func _unlock_source_features(c: Character, source: Dictionary, cls_level: int, acquiring: bool, owner_class_id: String = "") -> Array[String]:
	var gained: Array[String] = []
	if source.is_empty():
		return gained
	var owner_id := owner_class_id if not owner_class_id.is_empty() else str(source.get("class_id", source.get("id", "")))
	for raw_feature in source.get("features_by_level", {}).get(str(cls_level), []):
		if not raw_feature is Dictionary:
			continue
		var fid := str(raw_feature.get("id", ""))
		if fid.is_empty() or c.has_feature(fid):
			continue
		var granted: Dictionary = raw_feature.duplicate(true)
		granted["_owner_class_id"] = owner_id
		c.features.append(granted)
		gained.append(fid)
		c._apply_passive_feature(granted, acquiring)
		if acquiring and str(granted.get("type", "")) in ["active", "triggered", "resource", "mode_choice"]:
			var pool := str(granted.get("resource_id", fid))
			if not c.feature_uses.has(pool):
				c.feature_uses[pool] = c.get_feature_max_uses(pool)
	return gained


static func _has_spellbook_equipment(class_data: Dictionary) -> bool:
	if "spellbook" in class_data.get("starting_equipment", []):
		return true
	for alt in class_data.get("starting_equipment_alternatives", []):
		if alt is Dictionary and "spellbook" in alt.get("items", []):
			return true
	return false


static func _class_spellcasting_effect(class_id: String, max_level: int) -> Dictionary:
	var data := DataLoader.get_character_class(class_id)
	for lvl_key in data.get("features_by_level", {}):
		if int(lvl_key) > max_level:
			continue
		for feat in data.features_by_level[lvl_key]:
			if not feat is Dictionary:
				continue
			for eff in feat.get("effects", []):
				if eff is Dictionary and str(eff.get("type", "")) == "spellcasting":
					return eff
	return {}


## Data-driven SRD 5.2.1 combined ordinary spell slots (full + half round-up).
## Works with both padded 9-slot tables and compact tables, with zero class-ID branches.
static func combined_spell_slots(c: Character) -> Dictionary:
	if c == null:
		return {}
	var alloc := class_allocation(c)
	var ordinary_sources: Array[Dictionary] = []
	for raw_cid in alloc:
		var cid := str(raw_cid)
		var cls_lvl := int(alloc[raw_cid])
		var mode := _slot_contribution_mode(cid)
		if not mode.is_empty():
			ordinary_sources.append({"class_id": cid, "class_level": cls_lvl, "mode": mode})
	if ordinary_sources.is_empty():
		return {}
	if ordinary_sources.size() == 1:
		return _class_level_slots(str(ordinary_sources[0]["class_id"]), int(ordinary_sources[0]["class_level"]))
	var caster_level := 0
	for src in ordinary_sources:
		var lvl := int(src["class_level"])
		match str(src["mode"]):
			"full": caster_level += lvl
			"half_up": caster_level += int(ceil(float(lvl) / 2.0))
			"half_down": caster_level += int(floor(float(lvl) / 2.0))
			"third_down": caster_level += int(floor(float(lvl) / 3.0))
	caster_level = clampi(caster_level, 0, 20)
	if caster_level <= 0:
		return {}
	var counts: Array = SpellSlotRules.MULTICLASS_SLOTS[caster_level]
	var out := {}
	for i in counts.size():
		if int(counts[i]) > 0:
			out[str(i + 1)] = int(counts[i])
	return out


static func update_spell_slots(c: Character) -> void:
	if c == null:
		return
	var ordinary := combined_spell_slots(c)
	var pact := SpellSlotRules.pact_maximum(c)
	if not ordinary.is_empty():
		c.spell_slots = ordinary
		c.pact_spell_slots = pact
	elif not pact.is_empty():
		if c.class_id == "warlock" and c.created_spell_slots.is_empty():
			c.spell_slots = pact
			c.pact_spell_slots = {}
		else:
			c.spell_slots = {}
			c.pact_spell_slots = pact
	else:
		c.spell_slots = {}
		c.pact_spell_slots = {}
	for key in c.created_spell_slots:
		c.spell_slots[str(key)] = int(c.spell_slots.get(str(key), 0)) + int(c.created_spell_slots[key])


static func _trimmed_row(row: Array) -> Array[int]:
	var out: Array[int] = []
	for v in row:
		out.append(int(v))
	while not out.is_empty() and out[out.size() - 1] == 0:
		out.pop_back()
	return out


static func _class_level_slots(class_id: String, class_level: int) -> Dictionary:
	var table: Dictionary = DataLoader.get_character_class(class_id).get("spell_slots_by_character_level", {})
	var row: Variant = table.get(str(class_level), [])
	var out := {}
	if row is Array:
		for i in row.size():
			if int(row[i]) > 0:
				out[str(i + 1)] = int(row[i])
	return out


static func _slot_contribution_mode(class_id: String) -> String:
	var data := DataLoader.get_character_class(class_id)
	if not data.get("pact_magic_by_level", {}).is_empty():
		return ""
	var table: Variant = data.get("spell_slots_by_character_level", {})
	if not table is Dictionary or table.is_empty():
		return ""
	var full_ok := true
	var half_up_ok := true
	for lvl in range(1, 6):
		var raw_row: Variant = table.get(str(lvl), [])
		if not raw_row is Array:
			return ""
		var trimmed := _trimmed_row(raw_row)
		var exp_full := _trimmed_row(SpellSlotRules.MULTICLASS_SLOTS[lvl])
		var exp_half := _trimmed_row(SpellSlotRules.MULTICLASS_SLOTS[int(ceil(float(lvl) / 2.0))])
		if trimmed != exp_full:
			full_ok = false
		if trimmed != exp_half:
			half_up_ok = false
	if full_ok:
		return "full"
	if half_up_ok:
		return "half_up"
	return ""

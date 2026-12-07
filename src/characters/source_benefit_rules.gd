## Bounded reusable projections; the carrier owns identity and lifetime.
class_name SourceBenefitRules
extends RefCounted

const MOVEMENT_SPEED_KEYS := ["fly_feet", "climb_feet", "swim_feet", "burrow_feet"]
const MOVEMENT_FLAG_KEYS := ["climb_equal_speed", "swim_equal_speed", "fly_equal_speed", "water_walk", "levitate", "climb_ceilings"]
## Single true-valued benefit flags, queried with has_flag().
const FLAG_BENEFITS := ["ignore_difficult_terrain", "escape_nonmagical_restraints"]

static func _is_int_in_range(value: Variant, low: int, high: int) -> bool:
	return (value is int or value is float) and is_finite(float(value)) and float(value) == floorf(float(value)) and float(value) >= low and float(value) <= high

static func benefits_error(value: Variant) -> String:
	if not value is Array or value.is_empty() or value.size() > 8:
		return "Source benefits require one to eight stat additions."
	var seen := {}
	for benefit in value:
		if not benefit is Dictionary or benefit.is_empty():
			return "Source benefit entries must be non-empty objects."
		if benefit.has("stat"):
			if benefit.get("stat", "") not in ["AC", "speed"]:
				return "Source benefits support only AC and speed additions."
			for key in benefit:
				if str(key) not in ["stat", "amount", "upcast_amount", "base_slot_level"]:
					return "Source benefit contains an unsupported field."
			if not _is_int_in_range(benefit.get("amount"), 1, 10):
				return "Source benefit amounts must be integers from 1 to 10."
			if benefit.has("upcast_amount") and not _is_int_in_range(benefit.get("upcast_amount"), 0, 10):
				return "Source benefit upcast_amount must be an integer from 0 to 10."
			if benefit.has("base_slot_level") and not _is_int_in_range(benefit.get("base_slot_level"), 1, 9):
				return "Source benefit base_slot_level must be an integer from 1 to 9."
			var stat_key := "stat:" + str(benefit.stat)
			if seen.has(stat_key): return "Duplicate source benefit stat."
			seen[stat_key] = true
		elif benefit.has("ac_floor"):
			if benefit.size() != 1:
				return "Source benefit ac_floor accepts no other fields."
			if not _is_int_in_range(benefit.get("ac_floor"), 1, 30):
				return "Source benefit ac_floor must be an integer from 1 to 30."
			if seen.has("ac_floor"): return "Duplicate source benefit ac_floor."
			seen["ac_floor"] = true
		elif benefit.has("movement_modes"):
			if benefit.size() != 1:
				return "Source benefit movement_modes accepts no other fields."
			var modes: Variant = benefit.get("movement_modes")
			if not modes is Dictionary or modes.is_empty():
				return "Source benefit movement_modes must be a non-empty object."
			for mode_key in modes:
				var mk := str(mode_key)
				if mk in MOVEMENT_SPEED_KEYS:
					var feet: Variant = modes[mode_key]
					if not _is_int_in_range(feet, 5, 120) or int(feet) % 5 != 0:
						return "Source benefit movement speed must be a multiple of 5 from 5 to 120."
				elif mk in MOVEMENT_FLAG_KEYS:
					if not modes[mode_key] is bool or not bool(modes[mode_key]):
						return "Source benefit movement mode flags must be true."
				else:
					return "Source benefit movement_modes contains an unsupported mode."
			if seen.has("movement_modes"): return "Duplicate source benefit movement_modes."
			seen["movement_modes"] = true
		elif benefit.has("condition_immunities"):
			for key in benefit:
				if str(key) not in ["condition_immunities", "magical_only"]:
					return "Source benefit condition_immunities contains an unsupported field."
			var conds: Variant = benefit.get("condition_immunities")
			if not conds is Array or conds.is_empty() or conds.size() > 16:
				return "Source benefit condition_immunities must list 1 to 16 conditions."
			var seen_conds := {}
			for cond in conds:
				if not cond is String or str(cond).strip_edges().is_empty() or str(cond) != str(cond).to_lower():
					return "Source benefit condition_immunities entries must be lowercase condition names."
				if seen_conds.has(str(cond)):
					return "Duplicate condition in source benefit condition_immunities."
				seen_conds[str(cond)] = true
			if benefit.has("magical_only") and not benefit.get("magical_only") is bool:
				return "Source benefit magical_only must be a boolean."
			var imm_key := "condition_immunities:" + ("magical" if bool(benefit.get("magical_only", false)) else "all")
			if seen.has(imm_key): return "Duplicate source benefit condition_immunities."
			seen[imm_key] = true
		elif benefit.size() == 1 and str(benefit.keys()[0]) in FLAG_BENEFITS:
			var flag := str(benefit.keys()[0])
			if not benefit[flag] is bool or not bool(benefit[flag]):
				return "Source benefit %s must be true." % flag
			if seen.has(flag): return "Duplicate source benefit %s." % flag
			seen[flag] = true
		else:
			return "Source benefit contains an unsupported field."
	return ""

static func resolved_benefits(benefits: Variant, slot_level: int, spell_level: int = 1) -> Array:
	if not benefits is Array: return []
	var out: Array = []
	for benefit in benefits:
		if not benefit is Dictionary: continue
		if benefit.has("stat"):
			var amount := int(benefit.get("amount", 0))
			if benefit.has("upcast_amount"):
				var base := int(benefit.get("base_slot_level", spell_level))
				amount += maxi(0, slot_level - base) * int(benefit.get("upcast_amount", 0))
			out.append({"stat": str(benefit.get("stat", "")), "amount": amount})
		elif benefit.has("ac_floor"):
			out.append({"ac_floor": int(benefit.get("ac_floor", 0))})
		elif benefit.has("movement_modes") and benefit.get("movement_modes") is Dictionary:
			var modes := {}
			for mk in benefit.get("movement_modes"):
				var key := str(mk)
				if key in MOVEMENT_SPEED_KEYS:
					modes[key] = int(benefit.get("movement_modes")[mk])
				else:
					modes[key] = bool(benefit.get("movement_modes")[mk])
			out.append({"movement_modes": modes})
		elif benefit.has("condition_immunities") and benefit.get("condition_immunities") is Array:
			var conds: Array = []
			for c in benefit.get("condition_immunities"):
				conds.append(str(c))
			var entry := {"condition_immunities": conds}
			if bool(benefit.get("magical_only", false)):
				entry["magical_only"] = true
			out.append(entry)
		elif benefit.size() == 1 and str(benefit.keys()[0]) in FLAG_BENEFITS:
			out.append({str(benefit.keys()[0]): bool(benefit.values()[0])})
	return out

static func _normalize_benefits(benefits: Variant) -> Array:
	if not benefits is Array: return []
	var out: Array = []
	for benefit in benefits:
		if not benefit is Dictionary: continue
		if benefit.has("stat"):
			var entry := {"stat": str(benefit.get("stat", "")), "amount": int(benefit.get("amount", 0))}
			if benefit.has("upcast_amount"): entry["upcast_amount"] = int(benefit.get("upcast_amount", 0))
			if benefit.has("base_slot_level"): entry["base_slot_level"] = int(benefit.get("base_slot_level", 1))
			out.append(entry)
		elif benefit.has("ac_floor"):
			out.append({"ac_floor": int(benefit.get("ac_floor", 0))})
		elif benefit.has("movement_modes") and benefit.get("movement_modes") is Dictionary:
			var modes := {}
			for mk in benefit.get("movement_modes"):
				var key := str(mk)
				if key in MOVEMENT_SPEED_KEYS:
					modes[key] = int(benefit.get("movement_modes")[mk])
				else:
					modes[key] = bool(benefit.get("movement_modes")[mk])
			out.append({"movement_modes": modes})
		elif benefit.has("condition_immunities") and benefit.get("condition_immunities") is Array:
			var conds: Array = []
			for c in benefit.get("condition_immunities"):
				conds.append(str(c))
			var entry := {"condition_immunities": conds}
			if bool(benefit.get("magical_only", false)):
				entry["magical_only"] = true
			out.append(entry)
		elif benefit.size() == 1 and str(benefit.keys()[0]) in FLAG_BENEFITS:
			out.append({str(benefit.keys()[0]): bool(benefit.values()[0])})
	return out

static func query(actor: Character) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if actor == null or actor.character_id.is_empty(): return result
	actor.inventory.copies.sync(actor.inventory)
	for copy_id in actor.inventory.copies.equipped.values():
		if ActorProjectionRules.merged(actor, str(copy_id)): continue # S-164 merged copies are suppressed.
		var copy: Dictionary = actor.inventory.copies.records.get(copy_id, {})
		var item := DataLoader.get_item(str(copy.get("definition_id", "")))
		var attuned_ok: bool = not bool(item.get("requires_attunement", false)) or copy.get("state", {}).get("attuned_to", "") == actor.character_id
		if item.has("source_benefits") and attuned_ok and ActiveTimeRules.benefits_on(copy) and MagicPropertyRules.active(actor, str(copy_id), "source_benefits"):
			_append(result, actor, "item", str(copy_id), str(item.id), item.source_benefits)
		# S-210: completed attachment sets on this worn exact host copy.
		if attuned_ok and MagicPropertyRules.active(actor, str(copy_id), "attachment_sets"):
			for done in AttachmentRules.complete_sets(copy):
				_append(result, actor, "item_set", "%s:%s" % [str(copy_id), str(done.set_id)], str(item.id), done.benefits)
	for feature in actor.features:
		for effect in actor._feature_effects(feature):
			if effect.get("type", "") == "source_benefits":
				_append(result, actor, "progression", "progression:" + JSON.stringify([actor.character_id, feature.id]), str(feature.id), effect.get("benefits"))
		var choice := ClassProgression.feature_choice_effect(actor, str(feature.get("id", "")))
		var selections: Array = actor.feature_choices.get(str(feature.get("id", "")), [])
		for index in selections.size():
			for option in choice.get("options", []):
				if option.get("id", "") != selections[index]: continue
				for effect in option.get("effects", []):
					if effect.get("type", "") == "source_benefits":
						var identity := "progression:" + JSON.stringify([actor.character_id, feature.id, option.id, index])
						_append(result, actor, "progression", identity, str(option.id), effect.get("benefits"))
	for carrier in FeatureModeRules.carriers(actor):
		_append(result, actor, "mode", carrier.source_instance_id, carrier.definition_id, carrier.benefits)
	for source in actor.spell_effects:
		var record: Dictionary = actor.spell_effects[source]
		var spell := DataLoader.get_spell(str(record.get("spell_id", "")))
		var slot_lvl := int(record.get("slot_level", spell.get("level", 1)))
		if int(record.get("remaining_seconds", 0)) > 0 and record.has("source_benefits"):
			var normalized := _normalize_benefits(record.get("source_benefits", []))
			for effect in spell.get("effects", []):
				if effect.get("type", "") == "grant_source_benefits" and normalized == resolved_benefits(effect.get("benefits"), slot_lvl, int(spell.get("level", 1))):
					_append(result, actor, "cast", str(source), str(spell.id), normalized, str(record.get("caster_id", actor.character_id)))
		elif not record.has("source_benefits") and not SharedSpell.uses(spell) and (not record.has("remaining_seconds") or int(record.get("remaining_seconds", 0)) != 0):
			for effect in spell.get("effects", []):
				if effect.get("type", "") == "grant_source_benefits":
					var projected := resolved_benefits(effect.get("benefits"), slot_lvl, int(spell.get("level", 1)))
					_append(result, actor, "spell", str(source), str(spell.id), projected, str(record.get("caster_id", actor.character_id)))
	return result

static func _append(result: Array[Dictionary], actor: Character, kind: String, source: String, definition: String, benefits: Variant, owner_id: String = "") -> void:
	if benefits_error(benefits).is_empty():
		result.append({"owner_id": actor.character_id if owner_id.is_empty() else owner_id, "recipient_id":actor.character_id, "source_instance_id":source, "kind":kind, "definition_id":definition, "benefits":benefits.duplicate(true)})

static func total(actor: Character, stat: String) -> int:
	var amount := 0
	for carrier in query(actor):
		for benefit in carrier.benefits:
			if str(benefit.get("stat", "")) == stat: amount += int(benefit.get("amount", 0))
	return amount

static func ac_floor(actor: Character) -> int:
	var best := 0
	for carrier in query(actor):
		for benefit in carrier.benefits:
			if benefit.has("ac_floor"):
				best = maxi(best, int(benefit.get("ac_floor", 0)))
	return best

static func movement_mode_feet(actor: Character, mode: String) -> int:
	if actor == null or mode.is_empty(): return 0
	var key := "%s_feet" % mode
	var best := 0
	for carrier in query(actor):
		for benefit in carrier.benefits:
			var modes: Variant = benefit.get("movement_modes", null)
			if modes is Dictionary and modes.has(key):
				best = maxi(best, int(modes.get(key, 0)))
	return best

static func movement_mode_equals_walk(actor: Character, mode: String) -> bool:
	if actor == null or mode.is_empty(): return false
	var key := "%s_equal_speed" % mode
	for carrier in query(actor):
		for benefit in carrier.benefits:
			var modes: Variant = benefit.get("movement_modes", null)
			if modes is Dictionary and bool(modes.get(key, false)):
				return true
	return false

static func has_movement_mode(actor: Character, mode: String) -> bool:
	if actor == null or mode.is_empty(): return false
	var equal_key := "%s_equal_speed" % mode
	var feet_key := "%s_feet" % mode
	for carrier in query(actor):
		for benefit in carrier.benefits:
			var modes: Variant = benefit.get("movement_modes", null)
			if not modes is Dictionary: continue
			if bool(modes.get(mode, false)) or bool(modes.get(equal_key, false)) or int(modes.get(feet_key, 0)) > 0:
				return true
	return false

static func ignores_difficult_terrain(actor) -> bool:
	return has_flag(actor, "ignore_difficult_terrain")

## A single-flag benefit (FLAG_BENEFITS) from any active carrier.
static func has_flag(actor, flag: String) -> bool:
	if not actor is Character: return false
	for carrier in query(actor):
		for benefit in carrier.benefits:
			if bool(benefit.get(flag, false)):
				return true
	return false

static func _benefits_grant_condition_immunity(benefits: Variant, condition: String, source: String) -> bool:
	if not benefits is Array: return false
	for benefit in benefits:
		if not benefit is Dictionary or not benefit.has("condition_immunities"): continue
		var conds: Variant = benefit.get("condition_immunities", [])
		if conds is Array and condition in conds:
			if not bool(benefit.get("magical_only", false)) or SpellEffects.is_spell_source(source):
				return true
	return false

static func is_immune_to_condition(target, condition: String, source: String = "") -> bool:
	if target == null or condition.is_empty(): return false
	if target is Character:
		for carrier in query(target):
			if _benefits_grant_condition_immunity(carrier.benefits, condition, source):
				return true
		return false
	if target is Dictionary:
		for record in target.get("spell_effects", {}).values():
			if not record is Dictionary: continue
			var spell := DataLoader.get_spell(str(record.get("spell_id", "")))
			var slot_lvl := int(record.get("slot_level", spell.get("level", 1)))
			if int(record.get("remaining_seconds", 0)) > 0 and record.has("source_benefits"):
				if _benefits_grant_condition_immunity(record.get("source_benefits"), condition, source):
					return true
			elif not record.has("source_benefits") and not SharedSpell.uses(spell) and (not record.has("remaining_seconds") or int(record.get("remaining_seconds", 0)) != 0):
				for effect in spell.get("effects", []):
					if effect.get("type", "") == "grant_source_benefits":
						var projected := resolved_benefits(effect.get("benefits"), slot_lvl, int(spell.get("level", 1)))
						if _benefits_grant_condition_immunity(projected, condition, source):
							return true
	return false

static func spell_has_declared_benefits(spell_id: String) -> bool:
	if spell_id.is_empty(): return false
	var spell := DataLoader.get_spell(spell_id)
	for effect in spell.get("effects", []):
		if effect is Dictionary and effect.get("type", "") == "grant_source_benefits":
			return true
	return false

static func spell_movement_modes(spell: Dictionary) -> Dictionary:
	var out := {}
	for effect in spell.get("effects", []):
		if not effect is Dictionary or effect.get("type", "") != "grant_source_benefits": continue
		for benefit in effect.get("benefits", []):
			if benefit is Dictionary and benefit.get("movement_modes") is Dictionary:
				out.merge(benefit.get("movement_modes"), true)
	return out

static func can_dismiss(actor: Character, source: String) -> bool:
	return query(actor).any(func(carrier): return carrier.kind == "cast" and carrier.source_instance_id == source)

static func dismiss(actor: Character, source: String) -> bool:
	if not can_dismiss(actor, source): return false
	if actor.concentrating_on.get("effect_source", "") == source:
		SpellEffects.end_concentration(actor, [actor])
	else:
		SpellEffects.remove(actor, source)
	return true

static func grant(actor: Character, cast: Dictionary, benefits: Array, slot_level: int = 0) -> bool:
	var caster_id := str(cast.get("caster_id", ""))
	if actor == null or actor.character_id.is_empty() or caster_id.is_empty() or not benefits_error(benefits).is_empty() or str(cast.get("source_id", "")).is_empty(): return false
	var source := str(cast.source_id)
	if (actor.spell_effects.has(source) and not SpellEffects.can_add_budget_payload(actor, cast, "source_benefits")): return false
	var record := SpellEffects.payload_record(actor, cast)
	if slot_level > 0: record["slot_level"] = slot_level
	record["source_benefits"] = benefits.duplicate(true)
	record["recipient_id"] = actor.character_id
	var concentration := {"effect_source":source, "spell_id":str(cast.get("spell_id", ""))} if bool(cast.get("concentration", false)) and caster_id == actor.character_id else {}
	var serial_limit := maxi(actor.spell_cast_serial, 1) if caster_id != actor.character_id else actor.spell_cast_serial
	if not saved_cast_error({"character_id":actor.character_id, "spell_cast_serial":serial_limit, "spell_effects":{source:record}, "spell_concentration":concentration}).is_empty(): return false
	actor.spell_effects[source] = record
	return true

static func saved_cast_error(dto: Dictionary) -> String:
	for record in dto.get("spell_effects", {}).values():
		if not record is Dictionary: return "Invalid source carrier record."
		var spell := DataLoader.get_spell(str(record.get("spell_id", "")))
		var declared: Array = []
		for effect in spell.get("effects", []):
			if effect.get("type", "") == "grant_source_benefits": declared = effect.get("benefits", [])
		# Records saved before a spell moved to shared data carry no benefit list; they load as legacy records.
		if record.has("source_benefits"):
			var caster_id := str(record.get("caster_id", ""))
			var prefix := "spell:%s:" % caster_id
			var identity := str(record.get("source_id", ""))
			var serial := identity.trim_prefix(prefix)
			var self_cast := caster_id == str(dto.get("character_id", ""))
			if caster_id.is_empty() or not identity.begins_with(prefix) or not serial.is_valid_int() or str(int(serial)) != serial or int(serial) < 1 or (self_cast and int(serial) > int(dto.get("spell_cast_serial", 0))):
				return "Saved source carrier has an invalid cast identity."
			var expected := resolved_benefits(declared, int(record.get("slot_level", spell.get("level", 1))), int(spell.get("level", 1)))
			if not benefits_error(record.get("source_benefits")).is_empty() or _normalize_benefits(record.get("source_benefits")) != expected or int(record.get("remaining_seconds", 0)) > int(spell.get("duration_seconds", 0)) * 2 or record.get("concentration") != spell.get("concentration", false) or record.get("conditions", []) != []:
				return "Saved source benefits differ from the owned cast definition."
			if record.has("recipient_id") and str(record.get("recipient_id", "")) != str(dto.get("character_id", "")):
				return "Saved source carrier recipient does not match the character."
			if bool(record.get("concentration", false)) and self_cast and (dto.get("spell_concentration", {}).get("effect_source", "") != identity or dto.get("spell_concentration", {}).get("spell_id", "") != spell.get("id", "")):
				return "Saved source carrier lacks its matching concentration."
	var concentration: Dictionary = dto.get("spell_concentration", {})
	var conc_spell := DataLoader.get_spell(str(concentration.get("spell_id", "")))
	if SharedSpell.has_effect(conc_spell, "grant_source_benefits") and str(conc_spell.get("target", "self")) == "self":
		var held: Dictionary = dto.get("spell_effects", {}).get(str(concentration.get("effect_source", "")), {})
		if not bool(held.get("concentration", false)) or held.get("spell_id", "") != concentration.get("spell_id", "") or held.get("caster_id", "") != dto.get("character_id", ""):
			return "Saved concentration lacks its matching self-cast source carrier."
	return ""

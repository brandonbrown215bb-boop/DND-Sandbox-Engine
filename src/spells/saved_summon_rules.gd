## Generic data-driven saved-summon contract (ADR-0018).
## Spells declare a `saved_summon` block instead of registering spell IDs in code.
class_name SavedSummonRules
extends RefCounted

const KINDS := ["bonded_mount", "animate_remains", "animated_object"]
const ABILITIES := ["STR", "DEX", "CON", "INT", "WIS", "CHA"]

static func is_saved_summon(spell: Dictionary) -> bool:
	return spell.get("saved_summon") is Dictionary

static func spec(spell: Dictionary) -> Dictionary:
	var block: Variant = spell.get("saved_summon", {})
	return block if block is Dictionary else {}

static func kind(spell: Dictionary) -> String:
	return str(spec(spell).get("kind", ""))

static func is_steed_spell(spell: Dictionary) -> bool:
	return kind(spell) == "bonded_mount" and content_error(spell).is_empty()

static func is_remains_summon(spell: Dictionary) -> bool:
	return kind(spell) == "animate_remains" and content_error(spell).is_empty()

static func is_animated_object_spell(spell: Dictionary) -> bool:
	return kind(spell) == "animated_object" and content_error(spell).is_empty()

static func uses_concentration_marker(spell: Dictionary) -> bool:
	return is_animated_object_spell(spell) and bool(spell.get("concentration", false))

static func _positive_int(value: Variant, minimum: int, maximum: int) -> bool:
	if not (value is int or value is float): return false
	var f := float(value)
	return is_finite(f) and f == floorf(f) and int(value) >= minimum and int(value) <= maximum

static func content_error(spell: Dictionary) -> String:
	var block: Variant = spell.get("saved_summon", null)
	if not block is Dictionary:
		return "saved_summon must be an object."
	var summon_kind := str(block.get("kind", ""))
	if summon_kind not in KINDS:
		return "saved_summon kind '%s' is not supported." % summon_kind
	if summon_kind == "bonded_mount":
		var arrival_error := SummonArrivalRules.data_error(spell)
		if not arrival_error.is_empty():
			return arrival_error
		var summon: Variant = spell.get("summoned_creature", null)
		if not summon is Dictionary or str(summon.get("kind", "")) != "otherworldly_steed":
			return "bonded_mount requires a summoned_creature block with kind 'otherworldly_steed'."
		var forms: Variant = summon.get("forms", null)
		var types: Variant = summon.get("creature_types", null)
		if not forms is Array or forms.is_empty() or not types is Array or types.is_empty():
			return "bonded_mount requires non-empty forms and creature_types lists."
		var scores: Variant = summon.get("ability_scores", null)
		if not scores is Dictionary:
			return "bonded_mount requires ability_scores."
		for ability in ABILITIES:
			if not _positive_int(scores.get(ability, null), 1, 30):
				return "bonded_mount ability_scores.%s is invalid." % ability
		if block.has("min_level") and not _positive_int(block.get("min_level"), 1, 20):
			return "bonded_mount min_level must be between 1 and 20."
		return ""
	if summon_kind == "animate_remains":
		if not _positive_int(block.get("control_duration_seconds", 86400), 6, 864000):
			return "animate_remains control_duration_seconds is invalid."
		if not _positive_int(block.get("cast_time_seconds", 60), 6, 86400):
			return "animate_remains cast_time_seconds is invalid."
		if not _positive_int(block.get("max_renew_targets", 4), 1, 20):
			return "animate_remains max_renew_targets is invalid."
		if not _positive_int(block.get("command_range_hexes", 12), 1, 200):
			return "animate_remains command_range_hexes is invalid."
		var forms: Variant = block.get("forms", null)
		if not forms is Dictionary or str(forms.get("bones", "")) not in CreatedCreatureRules.FORMS or str(forms.get("corpse", "")) not in CreatedCreatureRules.FORMS:
			return "animate_remains requires valid forms.bones and forms.corpse entries."
		return ""
	if summon_kind == "animated_object":
		if not bool(spell.get("concentration", false)):
			return "animated_object requires concentration: true."
		var duration := int(block.get("duration_seconds", SpellEffects.parse_duration_seconds(spell)))
		if not _positive_int(duration, 6, 86400):
			return "animated_object duration_seconds is invalid."
		if not _positive_int(block.get("command_range_hexes", 100), 1, 200):
			return "animated_object command_range_hexes is invalid."
		var sizes: Variant = block.get("sizes", AnimatedObjectRules.SIZES)
		if not sizes is Array or sizes.is_empty():
			return "animated_object sizes must be a non-empty list."
		for size in sizes:
			if str(size).to_lower() not in AnimatedObjectRules.SIZES:
				return "animated_object size '%s' is not supported." % str(size)
		if block.has("size_weights"):
			var weights: Variant = block.get("size_weights")
			if not weights is Dictionary: return "animated_object size_weights must be an object."
			for size in sizes:
				if not _positive_int(weights.get(str(size).to_lower(), null), 1, 10):
					return "animated_object size_weights.%s is invalid." % str(size)
		if block.has("size_hp"):
			var hps: Variant = block.get("size_hp")
			if not hps is Dictionary: return "animated_object size_hp must be an object."
			for size in sizes:
				if not _positive_int(hps.get(str(size).to_lower(), null), 1, 500):
					return "animated_object size_hp.%s is invalid." % str(size)
		return ""
	return "saved_summon is not supported."

static func spell_for_record(record: Dictionary) -> Dictionary:
	var spell_id := str(record.get("source_spell", ""))
	if spell_id.is_empty(): return {}
	return DataLoader.get_spell(spell_id)

static func record_kind(record: Dictionary) -> String:
	var explicit := str(record.get("summon_kind", ""))
	if explicit in KINDS:
		return explicit
	var spell := spell_for_record(record)
	if not spell.is_empty():
		return kind(spell)
	return ""

static func is_animated_object_record(record: Dictionary) -> bool:
	return record_kind(record) == "animated_object"

static func is_remains_record(record: Dictionary) -> bool:
	return record_kind(record) == "animate_remains"

static func known_spells_of_kind(caster: Character, target_kind: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if caster == null: return result
	for spell_id in caster.known_spells:
		var spell := DataLoader.get_spell(str(spell_id))
		if kind(spell) == target_kind and content_error(spell).is_empty():
			result.append(spell)
	return result

static func find_known_spell(caster: Character, target_kind: String) -> Dictionary:
	var matches := known_spells_of_kind(caster, target_kind)
	if not matches.is_empty():
		return matches[0]
	for spell in DataLoader.spells.values():
		if spell is Dictionary and kind(spell) == target_kind and content_error(spell).is_empty():
			return spell
	return {}

static func steed_spell(state: Dictionary) -> Dictionary:
	var spell_id := str(state.get("source_spell", ""))
	if not spell_id.is_empty():
		var loaded := DataLoader.get_spell(spell_id)
		if not loaded.is_empty():
			return loaded
	for spell in DataLoader.spells.values():
		if spell is Dictionary and is_steed_spell(spell):
			return spell
	return {}

static func command_range_hexes(record: Dictionary) -> int:
	var spell := spell_for_record(record)
	var block := spec(spell)
	if block.has("command_range_hexes"):
		return int(block["command_range_hexes"])
	return 100 if is_animated_object_record(record) else 12

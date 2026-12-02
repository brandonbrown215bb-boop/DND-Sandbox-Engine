## Spell marks on one exact room/combat object (CXM-44/51): Continual Flame's
## light and similar "touch an object" spells. The marks are saved on the object
## itself, so they survive room return and saving, and each remembers the spell
## level that made it so Dispel Magic can end it.
class_name ObjectMarkRules
extends RefCounted

const MAX_MARKS := 8
const KEYS := ["light", "message"]


## Content check for a spell's `object_mark` declaration.
static func error(spell: Dictionary) -> String:
	if not spell.has("object_mark"): return ""
	var mark: Variant = spell["object_mark"]
	if not mark is Dictionary or mark.is_empty() or mark.keys().any(func(k): return str(k) not in KEYS): return "object_mark accepts only %s." % ", ".join(KEYS)
	if not bool(spell.get("targets_objects", false)) or str(spell.get("target", "single")) != "single" or spell.has("damage") or spell.has("save") or spell.get("attack_type", "none") != "none":
		return "object_mark needs a single-target targets_objects spell with no damage, save or attack."
	if mark.has("message") and (not mark["message"] is Dictionary or mark["message"].keys() != ["max_words"] or not SharedSpell._integer(mark["message"].get("max_words"), 1, 100)): return "object_mark message needs max_words from 1 to 100."
	if mark.has("light") and _light_error(mark["light"]): return "object_mark light needs bright_feet and a dim_feet (total radius) at least as large."
	return ""


static func _light_error(light: Variant) -> bool:
	return not light is Dictionary or light.keys().any(func(k): return str(k) not in ["bright_feet", "dim_feet"]) or not SharedSpell._integer(light.get("bright_feet"), 0, 1000) or not SharedSpell._integer(light.get("dim_feet"), 1, 1000) or int(light.dim_feet) < int(light.bright_feet)


## Can this object take a mark? An unattended object that isn't worn or carried.
static func eligible(object: Dictionary) -> bool:
	return CombatObjectRules.can_target(object) and not bool(object.get("removed", false)) and int(object.get("hp", 1)) > 0 and not bool(object.get("worn", false)) and not bool(object.get("carried", false)) and str(object.get("worn_by", "")).is_empty() and str(object.get("carried_by", "")).is_empty()


static func marks(object: Dictionary) -> Array:
	var list: Variant = object.get("spell_marks", [])
	return list if list is Array else []


static func apply(object: Dictionary, caster: Character, spell: Dictionary, slot_level: int) -> Dictionary:
	if not eligible(object): return {"success": false, "message": "That object can't hold the spell."}
	var list := marks(object).duplicate(true)
	if list.size() >= MAX_MARKS: return {"success": false, "message": "That object already carries too many spells."}
	var record := {"spell_id": str(spell.get("id", "")), "caster_id": caster.character_id, "level": maxi(int(spell.get("level", 0)), slot_level)}
	var declared: Dictionary = spell["object_mark"]
	if declared.has("light"): record["light"] = declared["light"].duplicate()
	if declared.has("message"):
		var words := str(spell.get("_message_text", "")).strip_edges().split(" ", false)
		if words.is_empty(): return {"success": false, "message": "There is no message to implant."}
		record["message"] = " ".join(words.slice(0, int(declared["message"]["max_words"])))
	list.append(record)
	object["spell_marks"] = list
	return {"success": true, "record": record, "message": "%s now carries %s." % [str(object.get("name", "The object")), str(spell.get("name", "a spell"))]}


## The brightest light any mark gives, as {bright, dim} hex radii; {} if none.
static func light_hexes(object: Dictionary) -> Dictionary:
	var bright := 0
	var dim := 0
	for record in marks(object):
		var light: Variant = record.get("light") if record is Dictionary else null
		if light is Dictionary:
			bright = maxi(bright, int(ceil(int(light.get("bright_feet", 0)) / 5.0)))
			dim = maxi(dim, int(ceil(int(light.get("dim_feet", 0)) / 5.0)))
	return {"bright": bright, "dim": dim} if dim > 0 else {}


## Magic Mouth: the object speaks each stored message once, then those marks are gone.
static func take_messages(object: Dictionary) -> Array[String]:
	var spoken: Array[String] = []
	var kept: Array = []
	for record in marks(object):
		if record is Dictionary and record.has("message"): spoken.append(str(record["message"]))
		else: kept.append(record)
	if spoken.is_empty(): return spoken
	if kept.is_empty(): object.erase("spell_marks")
	else: object["spell_marks"] = kept
	return spoken


## Dispel Magic on an object: each mark of level <= slot ends; a higher one ends
## when its check (the caller's spellcasting check total) meets 10 + its level.
## `check_total` is called once per higher mark, so each is an independent roll.
static func dispel(object: Dictionary, slot_level: int, check_total: Callable) -> Array[Dictionary]:
	var ended: Array[Dictionary] = []
	var kept: Array = []
	for record in marks(object):
		if not record is Dictionary: continue
		var level := int(record.get("level", 0))
		if level <= slot_level or int(check_total.call()) >= 10 + level: ended.append(record)
		else: kept.append(record)
	if kept.is_empty(): object.erase("spell_marks")
	else: object["spell_marks"] = kept
	return ended


## Saved-object validation: marks are a short list of records with a level.
static func saved_error(object: Dictionary) -> String:
	if not object.has("spell_marks"): return ""
	var list: Variant = object["spell_marks"]
	if not list is Array or list.size() > MAX_MARKS: return "object spell marks are malformed"
	for record in list:
		if not record is Dictionary or str(record.get("spell_id", "")).is_empty() or str(record.get("caster_id", "")).is_empty() or not SharedSpell._integer(record.get("level"), 0, 9): return "object spell mark needs a spell, caster and level"
		if record.has("light") and _light_error(record["light"]): return "object spell mark light is invalid"
		if record.has("message") and (not record["message"] is String or str(record["message"]).is_empty() or str(record["message"]).length() > 800): return "object spell mark message is invalid"
	return ""

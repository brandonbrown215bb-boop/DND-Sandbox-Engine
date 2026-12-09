## Spell marks on one exact room/combat object (CXM-44/51): Continual Flame's
## light and similar "touch an object" spells. The marks are saved on the object
## itself, so they survive room return and saving, and each remembers the spell
## level that made it so Dispel Magic can end it.
class_name ObjectMarkRules
extends RefCounted

const MAX_MARKS := 8
const KEYS := ["light", "message", "lock", "release_lock", "script"]


## Content check for a spell's `object_mark` declaration.
static func error(spell: Dictionary) -> String:
	if not spell.has("object_mark"): return ""
	var mark: Variant = spell["object_mark"]
	if not mark is Dictionary or mark.is_empty() or mark.keys().any(func(k): return str(k) not in KEYS): return "object_mark accepts only %s." % ", ".join(KEYS)
	if not bool(spell.get("targets_objects", false)) or str(spell.get("target", "single")) not in ["single", "point"] or spell.has("damage") or spell.has("save") or spell.get("attack_type", "none") != "none":
		return "object_mark needs a single-target or point targets_objects spell with no damage, save or attack."
	if mark.has("message"):
		var message: Variant = mark.message
		if not message is Dictionary or message.keys().any(func(key): return key not in ["max_words", "sense_range_feet"]) or not SharedSpell._integer(message.get("max_words"), 1, 100) or (message.has("sense_range_feet") and not SharedSpell._integer(message.sense_range_feet, 5, 100)):
			return "object_mark message needs max_words and an optional sense_range_feet."
	if mark.has("lock") and (mark.size() != 1 or not SharedSpell._integer(mark.lock, 1, 600)):
		return "object_mark lock needs password duration in seconds."
	if mark.has("release_lock") and (mark.size() != 1 or not SharedSpell._integer(mark.release_lock, 1, 3600)):
		return "object_mark release_lock needs suppression duration in seconds."
	if mark.has("light") and _light_error(mark["light"]): return "object_mark light needs bright_feet and a dim_feet (total radius) at least as large."
	if mark.has("script") and _script_policy_error(mark["script"]): return "object_mark script needs max_chars (1..4000), duration_seconds (1..31536000) and optional dispel_erases_original."
	return ""


static func _script_policy_error(script: Variant) -> bool:
	if not script is Dictionary or script.keys().any(func(k): return str(k) not in ["max_chars", "duration_seconds", "dispel_erases_original"]): return true
	if not SharedSpell._integer(script.get("max_chars"), 1, 4000) or not SharedSpell._integer(script.get("duration_seconds"), 1, 31536000): return true
	if script.has("dispel_erases_original") and not script["dispel_erases_original"] is bool: return true
	return false


static func _light_error(light: Variant, is_saved: bool = false) -> bool:
	var allowed := ["bright_feet", "dim_feet", "coverable", "covered"] if is_saved else ["bright_feet", "dim_feet", "coverable", "duration_seconds", "single_active_per_caster"]
	if not light is Dictionary or light.keys().any(func(k): return str(k) not in allowed): return true
	if not SharedSpell._integer(light.get("bright_feet"), 0, 1000) or not SharedSpell._integer(light.get("dim_feet"), 1, 1000) or int(light.dim_feet) < int(light.bright_feet): return true
	if light.has("coverable") and not light["coverable"] is bool: return true
	if is_saved and light.has("covered") and not light["covered"] is bool: return true
	if not is_saved:
		if light.has("duration_seconds") and not SharedSpell._integer(light["duration_seconds"], 1, 31536000): return true
		if light.has("single_active_per_caster") and not light["single_active_per_caster"] is bool: return true
	return false


## Can this object take a mark? An unattended object that isn't worn or carried.
static func eligible(object: Dictionary) -> bool:
	return CombatObjectRules.can_target(object) and not bool(object.get("removed", false)) and int(object.get("hp", 1)) > 0 and not bool(object.get("worn", false)) and not bool(object.get("carried", false)) and str(object.get("worn_by", "")).is_empty() and str(object.get("carried_by", "")).is_empty()


static func marks(object: Dictionary) -> Array:
	var list: Variant = object.get("spell_marks", [])
	return list if list is Array else []


static func target_error(object: Dictionary, spell: Dictionary) -> String:
	if not eligible(object): return "That object can't hold the spell."
	var declared: Dictionary = spell.object_mark
	if declared.has("lock") or declared.has("release_lock"):
		if str(object.get("kind", "")) not in ["door", "container"]: return "Choose a door or container."
		if declared.has("lock") and object.get("open", false): return "Close it before warding it."
		if declared.has("release_lock"):
			var held_shut: bool = CombatObjectRules.is_locked(object) or object.get("barred", false) or object.get("stuck", false) or object.get("jammed", false)
			if object.get("open", false) or not held_shut: return "Choose an object held shut by a lock, bar, or jam."
		return ""
	if marks(object).size() >= MAX_MARKS: return "That object already carries too many spells."
	if declared.has("message"):
		var message := str(spell.get("_message_text", "")).strip_edges()
		if message.is_empty() or message.length() > 800: return "Enter a message of 800 characters or fewer."
		if declared.message.has("sense_range_feet") and spell.get("_message_trigger", "touch") not in ["touch", "approach", "sound"]:
			return "Choose a supported visual or audible trigger."
	if declared.has("script"):
		var max_chars := int(declared.script.max_chars)
		var true_text := str(spell.get("_script_true_text", "")).strip_edges()
		if true_text.is_empty() or true_text.length() > max_chars: return "Enter hidden script text of %d characters or fewer." % max_chars
		var cover_text := str(spell.get("_script_cover_text", "")).strip_edges()
		if cover_text.length() > max_chars: return "Cover script text must be %d characters or fewer." % max_chars
		var readers: Variant = spell.get("_script_readers", [])
		if not readers is Array or readers.size() > 50 or readers.any(func(r): return not r is String or str(r).strip_edges().is_empty()):
			return "Designated readers must be a list of creature IDs."
	return ""


static func clear_caster_marks(caster_id: String, spell_id: String, room: Dictionary = {}, party: Array = []) -> int:
	var removed := 0
	if caster_id.is_empty() or spell_id.is_empty(): return 0
	for obj in room.get("objects", []):
		if obj is Dictionary:
			removed += _erase_caster_marks_on(obj, caster_id, spell_id)
	var seen_owners: Dictionary = {}
	for member in party:
		if not member is Character or member.inventory == null: continue
		if seen_owners.has(member.character_id): continue
		seen_owners[member.character_id] = true
		for record in member.inventory.owned_instances():
			var state: Dictionary = record.get("state", {})
			if not state.has("spell_marks"): continue
			var copy_state: Dictionary = state.duplicate(true)
			var count := _erase_caster_marks_on(copy_state, caster_id, spell_id)
			if count > 0:
				var updated: Dictionary = record.duplicate(true)
				updated["state"] = copy_state
				member.inventory.update_instance(updated)
				removed += count
	return removed


static func _erase_caster_marks_on(target: Dictionary, caster_id: String, spell_id: String) -> int:
	var list := marks(target)
	if list.is_empty(): return 0
	var kept: Array = []
	var removed := 0
	for record in list:
		if record is Dictionary and str(record.get("caster_id", "")) == caster_id and str(record.get("spell_id", "")) == spell_id:
			removed += 1
		else:
			kept.append(record)
	if removed > 0:
		if kept.is_empty(): target.erase("spell_marks")
		else: target["spell_marks"] = kept
	return removed


static func _build_light_mark(declared_light: Dictionary, record: Dictionary) -> void:
	record["light"] = {
		"bright_feet": int(declared_light.get("bright_feet", 0)),
		"dim_feet": int(declared_light.get("dim_feet", 0)),
		"coverable": bool(declared_light.get("coverable", true)),
		"covered": false,
	}
	if declared_light.has("duration_seconds"):
		record["expires_at_seconds"] = int(GameManager.campaign_elapsed_seconds) + int(declared_light["duration_seconds"])


static func apply(object: Dictionary, caster: Character, spell: Dictionary, slot_level: int, room: Dictionary = {}, party: Array = []) -> Dictionary:
	var target_problem := target_error(object, spell)
	if not target_problem.is_empty(): return {"success": false, "message": target_problem}
	var declared: Dictionary = spell.object_mark
	if declared.has("lock"):
		CombatObjectRules.apply_arcane_lock(object, caster.character_id, str(spell.get("_lock_password", "")), spell.get("_lock_users", []))
		object.magical_lock["password_seconds"] = int(declared.lock)
		object.magical_lock["dc_bonus"] = 0
		object.magical_lock["spell_id"] = str(spell.id)
		object.magical_lock["level"] = maxi(int(spell.level), slot_level)
		return {"success": true, "message": "%s is magically locked." % object.name}
	if declared.has("release_lock"):
		return CombatObjectRules.apply_knock(object, int(GameManager.campaign_elapsed_seconds), int(declared.release_lock))
	if declared.has("light") and bool(declared["light"].get("single_active_per_caster", false)):
		clear_caster_marks(caster.character_id, str(spell.get("id", "")), room, party)
		_erase_caster_marks_on(object, caster.character_id, str(spell.get("id", "")))
	var list := marks(object).duplicate(true)
	var record := {"spell_id": str(spell.get("id", "")), "caster_id": caster.character_id, "level": maxi(int(spell.get("level", 0)), slot_level)}
	if declared.has("light"): _build_light_mark(declared["light"], record)
	if declared.has("message"):
		var words := str(spell.get("_message_text", "")).replace("\n", " ").replace("\r", " ").replace("\t", " ").strip_edges().split(" ", false)
		if words.is_empty(): return {"success": false, "message": "There is no message to implant."}
		record["message"] = " ".join(words.slice(0, int(declared["message"]["max_words"])))
		if declared.message.has("sense_range_feet") and spell.has("_message_trigger"):
			record["trigger"] = str(spell._message_trigger)
			record["sense_range_feet"] = int(declared.message.sense_range_feet)
			record["repeat"] = bool(spell.get("_message_repeat", false))
	if declared.has("script"):
		var true_text := str(spell.get("_script_true_text", "")).strip_edges()
		var cover_text := str(spell.get("_script_cover_text", "")).strip_edges()
		if cover_text.is_empty(): cover_text = "unintelligible magical script"
		var readers: Array[String] = []
		for reader_id in spell.get("_script_readers", []):
			var clean := str(reader_id).strip_edges()
			if not clean.is_empty() and clean not in readers: readers.append(clean)
		record["script"] = {
			"true_text": true_text,
			"cover_text": cover_text,
			"designated_readers": readers,
			"expires_at_seconds": int(GameManager.campaign_elapsed_seconds) + int(declared.script.duration_seconds),
			"dispel_erases_original": bool(declared.script.get("dispel_erases_original", true)),
		}
	list.append(record)
	object["spell_marks"] = list
	return {"success": true, "record": record, "message": "%s now carries %s." % [str(object.get("name", "The object")), str(spell.get("name", "a spell"))]}


## Applies a light object_mark to one exact owned inventory copy.
static func apply_inventory_copy(owner: Character, copy_id: String, caster: Character, spell: Dictionary, slot_level: int = 0, room: Dictionary = {}, party: Array = []) -> Dictionary:
	if owner == null or owner.inventory == null or caster == null:
		return {"success": false, "message": "Choose a valid carrier and caster."}
	var spell_err := error(spell)
	if not spell_err.is_empty() or not spell.get("object_mark", {}).has("light"):
		return {"success": false, "message": "Choose a supported light object-mark spell."}
	var item_record := owner.inventory.get_instance(copy_id)
	if item_record.is_empty():
		return {"success": false, "message": "That exact item copy is not carried."}
	var declared_light: Dictionary = spell.object_mark.light
	var members: Array = party.duplicate()
	if owner not in members: members.append(owner)
	if caster not in members: members.append(caster)
	if bool(declared_light.get("single_active_per_caster", false)):
		clear_caster_marks(caster.character_id, str(spell.get("id", "")), room, members)
		item_record = owner.inventory.get_instance(copy_id)
	var state: Dictionary = item_record.get("state", {}).duplicate(true)
	var list := marks(state).duplicate(true)
	if list.size() >= MAX_MARKS:
		return {"success": false, "message": "That object already carries too many spells."}
	var mark_record := {"spell_id": str(spell.get("id", "")), "caster_id": caster.character_id, "level": maxi(int(spell.get("level", 0)), slot_level)}
	_build_light_mark(declared_light, mark_record)
	list.append(mark_record)
	state["spell_marks"] = list
	var updated := item_record.duplicate(true)
	updated["state"] = state
	owner.inventory.update_instance(updated)
	var item_name := str(DataLoader.get_item(str(item_record.get("definition_id", ""))).get("name", "The object"))
	return {"success": true, "copy_id": copy_id, "record": mark_record, "message": "%s [%s] now carries %s." % [item_name, copy_id, str(spell.get("name", "a spell"))]}


## Covers or uncovers a light mark on a room/combat object.
static func toggle_light_cover(object: Dictionary, spell_id: String = "") -> Dictionary:
	var list := marks(object).duplicate(true)
	for index in list.size():
		var record: Variant = list[index]
		if not record is Dictionary or not record.get("light") is Dictionary: continue
		if not spell_id.is_empty() and str(record.get("spell_id", "")) != spell_id: continue
		var light: Dictionary = record["light"]
		if not bool(light.get("coverable", true)):
			return {"success": false, "message": "That light cannot be covered."}
		var now_covered := not bool(light.get("covered", false))
		light["covered"] = now_covered
		record["light"] = light
		list[index] = record
		object["spell_marks"] = list
		return {"success": true, "covered": now_covered, "spell_id": str(record.get("spell_id", "")), "message": "Light is now %s." % ("covered" if now_covered else "uncovered")}
	return {"success": false, "message": "That object has no light spell to cover."}


## Covers or uncovers a light mark on an exact owned inventory copy.
static func toggle_inventory_light_cover(owner: Character, copy_id: String, spell_id: String = "") -> Dictionary:
	if owner == null or owner.inventory == null:
		return {"success": false, "message": "No carrier inventory is available."}
	var item_record := owner.inventory.get_instance(copy_id)
	if item_record.is_empty():
		return {"success": false, "message": "That exact item copy is not carried."}
	var state: Dictionary = item_record.get("state", {}).duplicate(true)
	var res := toggle_light_cover(state, spell_id)
	if not bool(res.get("success", false)): return res
	var updated := item_record.duplicate(true)
	updated["state"] = state
	owner.inventory.update_instance(updated)
	return res


## Dismisses a caster's active light mark(s) for a spell across room objects and party inventories.
static func dismiss_caster_light(caster_id: String, spell_id: String, room: Dictionary = {}, party: Array = []) -> int:
	return clear_caster_marks(caster_id, spell_id, room, party)


## The brightest uncovered, unexpired light any mark gives, as {bright, dim} hex radii; {} if none.
static func light_hexes(object: Dictionary, now: int = -1) -> Dictionary:
	var clock := int(GameManager.campaign_elapsed_seconds) if now < 0 else now
	var bright := 0
	var dim := 0
	for record in marks(object):
		if not record is Dictionary: continue
		if record.has("expires_at_seconds") and clock >= int(record["expires_at_seconds"]): continue
		var light: Variant = record.get("light")
		if light is Dictionary and not bool(light.get("covered", false)):
			bright = maxi(bright, int(ceil(int(light.get("bright_feet", 0)) / 5.0)))
			dim = maxi(dim, int(ceil(int(light.get("dim_feet", 0)) / 5.0)))
	return {"bright": bright, "dim": dim} if dim > 0 else {}


## Uncovered, unexpired light from marks on an owned inventory copy record.
static func inventory_light_hexes(record: Dictionary, owner: Character = null, now: int = -1) -> Dictionary:
	if owner != null and ActorProjectionRules.merged(owner, str(record.get("instance_id", ""))): return {}
	var state: Variant = record.get("state")
	if not state is Dictionary or not state.has("spell_marks"): return {}
	return light_hexes(state, now)


## Saved-state validation for inventory copy `spell_marks`.
static func inventory_marks_error(state: Dictionary) -> String:
	return saved_error(state)


## A one-shot message is consumed on settlement. Repeating marks need a new event.
static func take_messages(object: Dictionary, event: String = "touch", matches: Callable = Callable()) -> Array[String]:
	var spoken: Array[String] = []
	var kept: Array = []
	for record in marks(object):
		if record is Dictionary and record.has("message") and record.get("trigger", "touch") == event and (not matches.is_valid() or matches.call(record)):
			spoken.append(str(record.message))
			if record.get("repeat", false): kept.append(record)
		else: kept.append(record)
	if spoken.is_empty(): return spoken
	if kept.is_empty(): object.erase("spell_marks")
	else: object["spell_marks"] = kept
	return spoken


static func room_approach(room: Dictionary, grid: HexGrid, actor: Character, from: Vector2i, to: Vector2i) -> Array[String]:
	var spoken: Array[String] = []
	for object in room.get("objects", []):
		if marks(object).is_empty() or not eligible(object) or not ContainmentRules.relation(room, "object", str(object.id)).is_empty() or PhysicalFactsRules.get_plane(actor, room) != PhysicalFactsRules.get_plane(object, room): continue
		var origin := LocalRoomRules.coord(object.position)
		spoken.append_array(take_messages(object, "approach", func(mark):
			var span := int(mark.sense_range_feet)
			var seen_now := HexUtils.get_distance(origin, to) * 5 <= span and Targeting.has_line_of_sight(origin, to, grid)
			var seen_before := HexUtils.get_distance(origin, from) * 5 <= span and Targeting.has_line_of_sight(origin, from, grid)
			return seen_now and not seen_before and not actor.has_condition("invisible")))
	return spoken


static func room_sound(room: Dictionary, grid: HexGrid, origin: Vector2i, source, noise: Dictionary) -> Array[String]:
	var spoken: Array[String] = []
	for object in room.get("objects", []):
		if marks(object).is_empty() or not eligible(object) or not ContainmentRules.relation(room, "object", str(object.id)).is_empty(): continue
		var at := LocalRoomRules.coord(object.position)
		spoken.append_array(take_messages(object, "sound", func(mark):
			var bounded := noise.duplicate()
			bounded.range_feet = mini(int(noise.range_feet), int(mark.sense_range_feet))
			return CombatNoiseRules.can_hear(object, origin, at, grid, bounded, source, room, "", source is Dictionary, true)))
	return spoken


## Reads an illusory script mark on `object` as `reader` (Character, monster Dictionary, or ID String).
## Caster, designated readers, and creatures with Truesight see `true_text`; others see `cover_text`.
static func read_script(object: Dictionary, reader, now: int = -1) -> Dictionary:
	var clock := int(GameManager.campaign_elapsed_seconds) if now < 0 else now
	var reader_id: String = str(reader.character_id) if reader is Character else (str(reader.get("id", reader.get("combat_id", ""))) if reader is Dictionary else str(reader))
	var has_truesight := (reader is Character or reader is Dictionary) and CombatAction.has_condition(reader, "truesight")
	for record in marks(object):
		if not record is Dictionary or not record.get("script") is Dictionary: continue
		var script: Dictionary = record["script"]
		if clock >= int(script.get("expires_at_seconds", 0)):
			return {"has_script": true, "expired": true, "sees_true": false, "text": "", "reason": "expired"}
		if reader_id == str(record.get("caster_id", "")):
			return {"has_script": true, "expired": false, "sees_true": true, "text": str(script.true_text), "reason": "caster"}
		if reader_id in script.get("designated_readers", []):
			return {"has_script": true, "expired": false, "sees_true": true, "text": str(script.true_text), "reason": "designated"}
		if has_truesight:
			return {"has_script": true, "expired": false, "sees_true": true, "text": str(script.true_text), "reason": "truesight"}
		return {"has_script": true, "expired": false, "sees_true": false, "text": str(script.cover_text), "reason": "illusion"}
	return {"has_script": false, "expired": false, "sees_true": false, "text": "", "reason": "none"}


## Dispel Magic on an object: each mark of level <= slot ends; a higher one ends
## when its check (the caller's spellcasting check total) meets 10 + its level.
## `check_total` is called once per higher mark, so each is an independent roll.
static func dispel(object: Dictionary, slot_level: int, check_total: Callable) -> Array[Dictionary]:
	var ended: Array[Dictionary] = []
	var lock: Variant = object.get("magical_lock")
	if lock is Dictionary and lock.has("spell_id") and lock.get("active", true):
		var level := int(lock.level)
		if level <= slot_level or int(check_total.call()) >= 10 + level:
			ended.append(lock)
			object.erase("magical_lock")
	var kept: Array = []
	for record in marks(object):
		if not record is Dictionary: continue
		var level := int(record.get("level", 0))
		if level <= slot_level or int(check_total.call()) >= 10 + level:
			var ended_copy: Dictionary = record.duplicate(true)
			if record.get("script") is Dictionary and bool(record.script.get("dispel_erases_original", false)):
				ended_copy["erased_original"] = true
			ended.append(ended_copy)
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
		if record.has("light") and _light_error(record["light"], true): return "object spell mark light is invalid"
		if record.has("expires_at_seconds") and not SharedSpell._integer(record["expires_at_seconds"], 0, 9007199254740991): return "object spell mark expiry is invalid"
		if record.has("message") and (not record["message"] is String or str(record["message"]).is_empty() or str(record["message"]).length() > 800): return "object spell mark message is invalid"
		if record.has("trigger") and (not record.has("message") or record.trigger not in ["touch", "approach", "sound"] or not record.get("repeat") is bool or not SharedSpell._integer(record.get("sense_range_feet"), 5, 100)):
			return "object spell mark trigger is invalid"
		if record.has("script"):
			var s: Variant = record["script"]
			if not s is Dictionary or not s.get("true_text") is String or str(s.true_text).is_empty() or str(s.true_text).length() > 4000: return "object spell mark script true_text is invalid"
			if not s.get("cover_text") is String or str(s.cover_text).is_empty() or str(s.cover_text).length() > 4000: return "object spell mark script cover_text is invalid"
			if not s.get("designated_readers") is Array or s.designated_readers.size() > 50 or s.designated_readers.any(func(r): return not r is String or str(r).is_empty()): return "object spell mark script readers are invalid"
			if not SharedSpell._integer(s.get("expires_at_seconds"), 0, 9007199254740991) or not s.get("dispel_erases_original") is bool: return "object spell mark script expiry or dispel flag is invalid"
	return ""

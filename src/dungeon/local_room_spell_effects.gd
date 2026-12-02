## Exploration-only spells described by a `room_effect` block in their JSON.
## The room menu lists every known spell that has one; nothing here knows a
## spell ID. Each effect type is one generic world operation.
##   message_exchange  {max_words}            another living party member, any distance
##   end_curses        {}                     party member in range; uses the spell's
##                                            removes_conditions / breaks_cursed_item_attunement /
##                                            ends_curses_on_creatures fields
##   repair_corrosion  {slot: "body"}         party member in range; clears worn-armor corrosion
##   create_objects    {objects: [...]}       loose objects on free cells in range
##   question_remains  {}                     recorded remains in range (see KnowledgeRules)
## Room effects are unavailable in combat unless also_in_combat is true
## (end_curses only: SpellEffectApplication ends curses on combat targets).
class_name LocalRoomSpellEffects
extends RefCounted

const TARGETS := {
	"message_exchange": "other_party_member",
	"end_curses": "party_member",
	"repair_corrosion": "party_member",
	"create_objects": "self",
	"question_remains": "remains",
}
const OBJECT_KEYS := ["id_prefix", "name", "food_or_drink", "food_servings", "spoils_after_seconds", "water_gallons", "capacity_gallons"]


## "" when the spell's room_effect is something this file can run.
static func content_error(spell: Dictionary) -> String:
	var effect: Variant = spell.get("room_effect")
	if not effect is Dictionary or not TARGETS.has(str(effect.get("type", ""))):
		return "room_effect needs a type: %s." % ", ".join(TARGETS.keys())
	if effect.has("also_in_combat") and (not effect.also_in_combat is bool or str(effect.type) != "end_curses"):
		return "also_in_combat is true/false and only end_curses has a combat path."
	match str(effect.type):
		"message_exchange":
			if not _int_in(effect.get("max_words"), 1, 1000): return "message_exchange needs max_words (1-1000)."
		"repair_corrosion":
			if str(effect.get("slot", "")) != "body": return "repair_corrosion supports slot \"body\" (worn armor) only."
		"create_objects":
			var objects: Variant = effect.get("objects")
			if not objects is Array or objects.is_empty(): return "create_objects needs a non-empty objects list."
			for object in objects:
				if not object is Dictionary or str(object.get("id_prefix", "")).strip_edges().is_empty() or str(object.get("name", "")).strip_edges().is_empty():
					return "Each created object needs id_prefix and name."
				for key in object.keys():
					if str(key) not in OBJECT_KEYS: return "Created objects don't support \"%s\"." % str(key)
				for key in ["food_servings", "water_gallons", "capacity_gallons"]:
					if object.has(key) and not _number_in(object[key], 0.0, 100000.0): return "Created object %s must be a non-negative number." % key
				if object.has("food_or_drink") and not object.food_or_drink is bool: return "food_or_drink must be true or false."
				if object.has("spoils_after_seconds") and not _int_in(object.spoils_after_seconds, 1, 31536000): return "spoils_after_seconds must be 1 second to 1 year."
	return ""


static func target_kind(spell: Dictionary) -> String:
	return str(TARGETS.get(str(spell.get("room_effect", {}).get("type", "")), ""))


## Known spells with a runnable room_effect for one kind of target.
static func known(caster: Character, kind: String) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	if caster == null: return found
	for spell_id in caster.known_spells:
		var spell := DataLoader.get_spell(str(spell_id))
		if spell.has("room_effect") and content_error(spell).is_empty() and SpellSupport.is_available(spell) and target_kind(spell) == kind:
			found.append(spell)
	return found


## Whether the room menu should offer this spell on this party member.
static func offers(spell: Dictionary, caster: Character, target: Character) -> bool:
	if target == null: return false
	match str(spell.room_effect.type):
		"message_exchange": return target != caster and target.is_alive
		"end_curses": return _curse_count(spell, target) > 0
		"repair_corrosion": return ItemCorrosionRules.armor_penalty(target) > 0
	return true


## Cast a room_effect spell. target: a Character for party targets, an object
## id for remains, ignored for self. Nothing is spent unless it succeeds.
static func cast(state: Dictionary, caster: Character, spell_id: String, target, party: Array) -> Dictionary:
	var spell := DataLoader.get_spell(spell_id)
	if not spell.has("room_effect"): return LocalRoomRules.failure("That spell has no room effect.")
	var data_error := content_error(spell)
	if not data_error.is_empty(): return LocalRoomRules.failure(data_error)
	var caster_error := LocalRoomRules._room_spell_caster_error(caster, spell)
	if not caster_error.is_empty(): return LocalRoomRules.failure(caster_error)
	var spell_name := str(spell.get("name", spell_id))
	var effect: Dictionary = spell.room_effect
	var result := {}
	match target_kind(spell):
		"remains":
			return LocalRoomDead.cast(state, caster, spell, str(target))
		"self":
			result = _create_objects(state, caster, spell, effect)
		_:
			var reach := _reach_error(state, caster, target, spell, party)
			if not reach.is_empty(): return LocalRoomRules.failure(reach)
			match str(effect.type):
				"message_exchange": result = {"success": true, "message": "%s casts %s to %s." % [caster.character_name, spell_name, target.character_name], "exchange": {"max_words": int(effect.max_words)}}
				"end_curses": result = _end_curses(caster, target, spell)
				"repair_corrosion": result = _repair(caster, target, spell)
	if not result.get("success", false): return result
	var spent := CombatAction.spend_spell_slot(caster, spell) if int(spell.get("level", 0)) > 0 else {"success": true, "slot_level": 0}
	if not spent.get("success", false):
		return LocalRoomRules.failure(str(spent.get("message", "No spell slot remains.")))
	var commit: Callable = result.get("_commit", Callable())
	if commit.is_valid():
		var committed: Dictionary = commit.call(int(spent.get("slot_level", spell.get("level", 0))))
		result.merge(committed, true)
		result.erase("_commit")
	result["seconds"] = ClassProgression._spell_casting_time_seconds(spell)
	return result


# --- targets ---------------------------------------------------------------

static func _reach_error(state: Dictionary, caster: Character, target, spell: Dictionary, party: Array) -> String:
	if not target is Character or target not in party: return "Choose a party member in this room."
	if not offers(spell, caster, target):
		match str(spell.room_effect.type):
			"message_exchange": return "Choose another living party member."
			"end_curses": return "There is no curse on them to remove."
			"repair_corrosion": return "There's no corrosion on their armor to mend."
	if str(spell.room_effect.type) == "message_exchange": return "" # any distance
	var positions: Dictionary = state.get("party_positions", {})
	if not positions.has(caster.character_id) or not positions.has(target.character_id): return "The caster and target must be in this room."
	var gap := HexUtils.get_distance(LocalRoomRules.coord(positions[caster.character_id]), LocalRoomRules.coord(positions[target.character_id]))
	if gap > CombatAction.spell_range_in_hexes(spell, caster.level):
		return "%s needs a touch; move next to them." % str(spell.get("name", "That spell")) if int(spell.get("range", 1)) <= 1 else "They're out of range."
	return ""


# --- end_curses ------------------------------------------------------------

static func _curse_count(spell: Dictionary, target: Character) -> int:
	var count := 0
	for condition in spell.get("removes_conditions", []):
		if target.has_condition(str(condition)): count += 1
	if bool(spell.get("ends_curses_on_creatures", false)) and not target.item_curses.is_empty(): count += 1
	if bool(spell.get("breaks_cursed_item_attunement", false)):
		target.inventory.copies.sync(target.inventory)
		if target.inventory.copies.records.values().any(func(record): return CurseRules.is_cursed(record) and str(record.state.get("attuned_to", "")) == target.character_id): count += 1
	return count


static func _end_curses(caster: Character, target: Character, spell: Dictionary) -> Dictionary:
	var spell_name := str(spell.get("name", "The spell"))
	return {"success": true, "_commit": func(slot_level: int) -> Dictionary:
		var ended := 0
		for condition in spell.get("removes_conditions", []):
			if target.has_condition(str(condition)):
				target.remove_condition(str(condition))
				ended += 1
		if bool(spell.get("breaks_cursed_item_attunement", false)):
			ended += target.inventory.break_cursed_item_attunements(target.character_id)
		var resisted := 0
		if bool(spell.get("ends_curses_on_creatures", false)):
			var declared := CurseRules.break_with(target, str(spell.id), slot_level)
			ended += declared.broken.size() + declared.lingering_ended.size()
			resisted = declared.refused.size()
		var message := "%s casts %s on %s: %d curse effect%s end." % [caster.character_name, spell_name, target.character_name, ended, "" if ended == 1 else "s"]
		if resisted > 0: message += " %d resist this casting." % resisted
		return {"message": message}}


# --- repair_corrosion ------------------------------------------------------

static func _repair(caster: Character, target: Character, spell: Dictionary) -> Dictionary:
	target.inventory.copies.sync(target.inventory)
	var worn := str(target.inventory.copies.equipped.get(Inventory.Slot.BODY, ""))
	if worn.is_empty(): return LocalRoomRules.failure("They aren't wearing armor.")
	if ItemCorrosionRules.points(target, worn) <= 0: return LocalRoomRules.failure("There's no corrosion on their armor to mend.")
	return {"success": true, "_commit": func(_slot_level: int) -> Dictionary:
		var mended := ItemCorrosionRules.repair(target, worn)
		return {"message": "%s casts %s. %s" % [caster.character_name, str(spell.get("name", "")), str(mended.get("message", ""))]}}


# --- create_objects --------------------------------------------------------

static func _create_objects(state: Dictionary, caster: Character, spell: Dictionary, effect: Dictionary) -> Dictionary:
	var origin_value: Variant = state.get("party_positions", {}).get(caster.character_id, null)
	if not origin_value is Array: return LocalRoomRules.failure("The caster must be in the local room.")
	var wanted: Array = effect.objects
	if state.get("objects", []).size() + wanted.size() > 200: return LocalRoomRules.failure("This room has no object capacity.")
	var origin := LocalRoomRules.coord(origin_value)
	var reach := CombatAction.spell_range_in_hexes(spell, caster.level)
	var taken: Dictionary = {}
	for object in state.get("objects", []):
		if not bool(object.get("removed", false)): taken[LocalRoomRules.coord(object["position"])] = true
	var free: Array[Vector2i] = []
	for cell in state.get("cells", []):
		var spot := LocalRoomRules.coord(cell)
		var gap := HexUtils.get_distance(origin, spot)
		if gap >= 1 and gap <= reach and not taken.has(spot): free.append(spot)
	if free.is_empty(): return LocalRoomRules.failure("There is no free spot in range.")
	free.sort_custom(func(a, b): return HexUtils.get_distance(origin, a) < HexUtils.get_distance(origin, b))
	var serial := 1
	while wanted.any(func(o): return not LocalRoomRules.get_object(state, "%s_%d" % [str(o.id_prefix), serial]).is_empty()): serial += 1
	var names: Array[String] = []
	for o in wanted: names.append(str(o.name))
	return {"success": true, "message": "%s casts %s: %s." % [caster.character_name, str(spell.get("name", "")), ", ".join(names)], "_commit": func(_slot_level: int) -> Dictionary:
		var now := int(GameManager.campaign_elapsed_seconds)
		for i in wanted.size():
			var o: Dictionary = wanted[i]
			var spot: Vector2i = free[mini(i, free.size() - 1)]
			var made := {"id": "%s_%d" % [str(o.id_prefix), serial], "kind": "loose", "name": str(o.name), "position": [spot.x, spot.y], "contents": []}
			for key in ["food_or_drink", "food_servings", "water_gallons", "capacity_gallons"]:
				if o.has(key): made[key] = o[key]
			if o.has("spoils_after_seconds"): made["food_spoils_at_seconds"] = now + int(o.spoils_after_seconds)
			state["objects"].append(made)
		return {}}


static func _int_in(value: Variant, low: int, high: int) -> bool:
	return (value is int or (value is float and value == floorf(value))) and int(value) >= low and int(value) <= high


static func _number_in(value: Variant, low: float, high: float) -> bool:
	return (value is int or value is float) and float(value) >= low and float(value) <= high

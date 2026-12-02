## Acid damage to one exact nonmagical weapon, ammunition or armor copy.
## Each hit adds one point (-1 to that weapon's damage, or -1 to armor AC);
## five points destroy the copy. Ammunition is destroyed outright.
## Mending clears an armor copy's points. Weapon points stay.
class_name ItemCorrosionRules
extends RefCounted

const DESTROYED_AT := 5


static func eligible_error(character: Character, copy_id: String) -> String:
	var record := character.inventory.get_instance(copy_id)
	if record.is_empty(): return "That item copy is not here."
	var item := DataLoader.get_item(str(record.get("definition_id", "")))
	if str(item.get("type", "")) not in ["weapon", "armor", "ammunition"]: return "Only weapons, armor and ammunition corrode."
	if item.has("rarity") or bool(item.get("magical", false)): return "Magic items don't corrode."
	return ""


static func points(character: Character, copy_id: String) -> int:
	return int(character.inventory.get_instance(copy_id).get("state", {}).get("corrosion", 0))


static func corrode(character: Character, copy_id: String) -> Dictionary:
	var error := eligible_error(character, copy_id)
	if not error.is_empty(): return {"success": false, "message": error}
	var record := character.inventory.get_instance(copy_id)
	var item := DataLoader.get_item(str(record["definition_id"]))
	var level := int(record["state"].get("corrosion", 0)) + 1
	if str(item.get("type", "")) == "ammunition" or level >= DESTROYED_AT:
		character.inventory.remove_exact(copy_id, "destruction")
		return {"success": true, "destroyed": true, "level": level, "message": "%s is eaten away." % str(item.get("name", "The item"))}
	record["state"]["corrosion"] = level
	character.inventory.update_instance(record)
	return {"success": true, "destroyed": false, "level": level, "message": "%s corrodes (-%d)." % [str(item.get("name", "The item")), level]}


## Mending: removes an armor copy's corrosion. Weapons stay corroded.
static func repair(character: Character, copy_id: String) -> Dictionary:
	var record := character.inventory.get_instance(copy_id)
	if record.is_empty(): return {"success": false, "message": "That item copy is not here."}
	var item := DataLoader.get_item(str(record.get("definition_id", "")))
	if int(record.get("state", {}).get("corrosion", 0)) <= 0: return {"success": false, "message": "Nothing to mend."}
	if str(item.get("type", "")) != "armor": return {"success": false, "message": "Mending can't undo this damage."}
	record["state"].erase("corrosion")
	character.inventory.update_instance(record)
	return {"success": true, "message": "%s is mended." % str(item.get("name", "The armor"))}


static func weapon_penalty(character: Character, weapon_id: String) -> int:
	var copy_id := character.inventory.attacking_copy_id(weapon_id)
	return 0 if copy_id.is_empty() else points(character, copy_id)


static func armor_penalty(character: Character) -> int:
	character.inventory.copies.sync(character.inventory)
	var copy_id := str(character.inventory.copies.equipped.get(Inventory.Slot.BODY, ""))
	return 0 if copy_id.is_empty() else points(character, copy_id)


static func state_error(state: Dictionary) -> String:
	if not state.has("corrosion"): return ""
	var value: Variant = state["corrosion"]
	if (not value is int and not value is float) or float(value) != floorf(float(value)) or int(value) < 1 or int(value) >= DESTROYED_AT: return "item corrosion is invalid"
	return ""

## Acid damage to one exact nonmagical weapon, ammunition or armor copy.
## Each hit adds one point (-1 to that weapon's attack rolls, or -1 to the AC the armor offers).
## A weapon is destroyed at five points; armor when its offered AC would reach 10.
## Ammunition is destroyed outright. Mending clears either (SRD 5.2.1 Gray Ooze).
class_name ItemCorrosionRules
extends RefCounted

const DESTROYED_AT := 5
## Highest point count any saved armor copy can hold (plate: AC 18 is destroyed at 8 points).
const MAX_SAVED_POINTS := 9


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
	var is_armor := str(item.get("type", "")) == "armor"
	var destroyed := (int(item.get("ac", 10)) - level <= 10) if is_armor else level >= DESTROYED_AT
	if str(item.get("type", "")) == "ammunition" or destroyed:
		character.inventory.remove_exact(copy_id, "destruction")
		return {"success": true, "destroyed": true, "level": level, "message": "%s is eaten away." % str(item.get("name", "The item"))}
	record["state"]["corrosion"] = level
	character.inventory.update_instance(record)
	return {"success": true, "destroyed": false, "level": level, "message": "%s corrodes (-%d)." % [str(item.get("name", "The item")), level]}


## Mending: removes an armor or weapon copy's corrosion.
static func repair(character: Character, copy_id: String) -> Dictionary:
	var record := character.inventory.get_instance(copy_id)
	if record.is_empty(): return {"success": false, "message": "That item copy is not here."}
	var item := DataLoader.get_item(str(record.get("definition_id", "")))
	if int(record.get("state", {}).get("corrosion", 0)) <= 0: return {"success": false, "message": "Nothing to mend."}
	if str(item.get("type", "")) not in ["armor", "weapon"]: return {"success": false, "message": "Mending can't undo this damage."}
	record["state"].erase("corrosion")
	character.inventory.update_instance(record)
	return {"success": true, "message": "%s is mended." % str(item.get("name", "The item"))}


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
	if (not value is int and not value is float) or float(value) != floorf(float(value)) or int(value) < 1 or int(value) > MAX_SAVED_POINTS: return "item corrosion is invalid"
	return ""


## Reads any data-driven `on_hit_weapon_corrosion` policy declared on a target monster.
## Never branches on monster ID or ability ID (ADR-0018).
static func on_hit_policy(target_entity) -> Dictionary:
	if not target_entity is Dictionary: return {}
	if target_entity.get("on_hit_weapon_corrosion") is Dictionary:
		return target_entity["on_hit_weapon_corrosion"]
	var abilities: Array = target_entity.get("special_abilities", [])
	if abilities.is_empty() and not str(target_entity.get("id", "")).is_empty():
		var def := DataLoader.get_monster(str(target_entity["id"]))
		if def.get("special_abilities") is Array:
			abilities = def["special_abilities"]
	for ab in abilities:
		if ab is Dictionary and ab.get("on_hit_weapon_corrosion") is Dictionary:
			return ab["on_hit_weapon_corrosion"]
	return {}


## Applies data-driven weapon/ammunition corrosion when an attacker hits a corrosive target.
static func corrode_on_weapon_hit(attacker: Character, target_entity, weapon_data: Dictionary, damage_dealt: int) -> Dictionary:
	if attacker == null or attacker.inventory == null or weapon_data.is_empty(): return {}
	var policy := on_hit_policy(target_entity)
	if policy.is_empty(): return {}
	if bool(policy.get("require_damage", true)) and damage_dealt <= 0:
		return {"corroded": false, "reason": "no_damage"}
	if bool(policy.get("nonmagical_only", true)) and (bool(weapon_data.get("magical", false)) or weapon_data.has("rarity")):
		return {"corroded": false, "reason": "magical"}
	var props: Array = weapon_data.get("properties", [])
	var is_ammo_weapon := ("ammunition" in props) or not str(weapon_data.get("ammunition_kind", "")).is_empty()
	if is_ammo_weapon:
		if bool(policy.get("destroy_ammunition", true)):
			return {"corroded": true, "ammunition_destroyed": true, "message": "The nonmagical ammunition is eaten away on impact."}
		return {"corroded": false, "reason": "ranged_exempt"}
	if not bool(policy.get("corrode_melee_weapons", true)):
		return {}
	if str(weapon_data.get("type", "")) != "weapon":
		return {}
	var copy_id := attacker.inventory.attacking_copy_id(str(weapon_data.get("id", "")))
	if copy_id.is_empty():
		return {}
	var res := corrode(attacker, copy_id)
	if not bool(res.get("success", false)):
		return {"corroded": false, "reason": str(res.get("message", ""))}
	return {
		"corroded": true,
		"copy_id": copy_id,
		"destroyed": bool(res.get("destroyed", false)),
		"level": int(res.get("level", 0)),
		"message": str(res.get("message", "")),
	}

## Bounded spell interaction with authored, unattended combat-room objects.
class_name CombatObjectRules
extends RefCounted

static func at(grid: HexGrid, position: Vector2i, observer = null) -> Dictionary:
	var objects := all_at(grid, position, observer)
	return objects[0] if not objects.is_empty() else {}


static func all_at(grid: HexGrid, position: Vector2i, observer = null) -> Array[Dictionary]:
	var objects: Array[Dictionary] = []
	if grid == null:
		return objects
	for entity in grid.entities:
		if entity.get("world_object") is Dictionary and entity.get("hex_position", Vector2i.ZERO) == position:
			var object: Dictionary = entity["world_object"]
			if observer != null and not LocalRoomSearchRules.known(object, observer): continue
			if not bool(object.get("removed", false)) and int(object.get("hp", 1)) > 0:
				objects.append(object)
	return objects


static func target_key(object: Dictionary) -> String:
	var instance_id := str(object.get("instance_id", ""))
	return instance_id if not instance_id.is_empty() else str(object.get("id", ""))


static func by_key(grid: HexGrid, position: Vector2i, key: String, observer = null) -> Dictionary:
	for object in all_at(grid, position, observer):
		if target_key(object) == key:
			return object
	return {}


static func make_dropped_item(record: Dictionary, position: Vector2i, source_id: String) -> Dictionary:
	var instance_id := str(record.get("instance_id", ""))
	var definition_id := str(record.get("definition_id", ""))
	var item := DataLoader.get_item(definition_id)
	if instance_id.is_empty() or item.is_empty():
		return {}
	var object := _make_item_object(record, source_id, false, false, position)
	# Keep the whole copy, including nested cargo/attachments and source stamps.
	object["contents"] = [record.duplicate(true)]
	object["copy_state"] = object.contents[0].state
	return object


static func make_owned_item(record: Dictionary, source_id: String, worn: bool, position: Vector2i) -> Dictionary:
	return _make_item_object(record, source_id, true, worn, position)


static func _make_item_object(record: Dictionary, source_id: String, carried: bool, worn: bool, position: Vector2i) -> Dictionary:
	var instance_id := str(record.get("instance_id", ""))
	var definition_id := str(record.get("definition_id", ""))
	var item := DataLoader.get_item(definition_id)
	if instance_id.is_empty() or item.is_empty():
		return {}
	var item_state: Dictionary = record.get("state", {})
	var physical := RoomMeasurements.known_fields(item_state.get("physical", {}), definition_id) # S-032: legacy stamps stay unknown.
	var item_hp := int(item_state.get("combat_object_hp", physical.get("hp", item.get("object_hp", 1))))
	var object := {
		"id": ("carried:" if carried else "dropped:") + instance_id,
		"instance_id": instance_id,
		"kind": "loose",
		"name": str(item.get("name", definition_id)),
		"item_id": definition_id,
		"definition_id": definition_id,
		"copy_state": record.get("state", {}).duplicate(true),
		"fixed": bool(item.get("fixed", false)),
		"hp": item_hp,
		"max_hp": maxi(item_hp, int(physical.get("max_hp", item.get("object_hp", 1)))),
		"magical": bool(item.get("magical", false)) or item.has("rarity"),
		"carried": carried,
		"worn": worn,
		"carried_by": source_id if carried else "",
		"worn_by": source_id if worn else "",
		"source": source_id,
		"removed": false,
		"position": [position.x, position.y],
	}
	# Absence is an unknown physical fact, not a one-pound Tiny object.
	for field in ["material", "size", "thickness_inches"]:
		if item.has(field): object[field] = item[field]
	var known_mass: Variant = QuantityRules.known_mass_lb(record) if QuantityRules.has_measured(record) else item.get("weight", null)
	if known_mass != null: object["weight_lb"] = known_mass
	for field in ["material", "size", "weight_lb", "fixed"]:
		if field == "weight_lb" and QuantityRules.has_measured(record): continue
		if physical.has(field): object[field] = physical[field]
	return object


static func owned_item_record_at(players: Array[Dictionary], position: Vector2i, instance_id: String) -> Dictionary:
	for player in players:
		if player.get("hex_position", Vector2i.ZERO) != position:
			continue
		var character: Character = player.get("character")
		if character == null:
			continue
		var record := character.inventory.get_instance(instance_id)
		if not record.is_empty():
			return {"character": character, "record": record}
	return {}


static func sync_owned_item_object(character: Character, instance_id: String, object: Dictionary) -> void:
	if character == null:
		return
	var record := character.inventory.get_instance(instance_id)
	if record.is_empty():
		return
	var state: Dictionary = record.get("state", {}).duplicate(true)
	state["combat_object_hp"] = int(object.get("hp", object.get("max_hp", 1)))
	record["state"] = state
	character.inventory.update_instance(record)


static func can_target(object: Dictionary) -> bool:
	if not ContainmentRules.internal_location(object).is_empty(): return false
	return not object.is_empty() and not bool(object.get("removed", false)) and int(object.get("hp", 1)) > 0


static func can_take_spell_damage(object: Dictionary, internal_authorized: bool = false) -> bool:
	var present := not object.is_empty() and not bool(object.get("removed", false)) and int(object.get("hp", 1)) > 0
	return present and (internal_authorized or can_target(object)) and not is_magical(object) and not bool(object.get("worn", false)) and not bool(object.get("carried", false)) and str(object.get("worn_by", "")).is_empty() and str(object.get("carried_by", "")).is_empty()


static func is_magical(object: Dictionary) -> bool:
	if bool(object.get("magical", object.get("is_magical", false))):
		return true
	if str(object.get("kind", "")) != "loose":
		return false
	var contents: Array = object.get("contents", [])
	if contents.size() != 1:
		return false
	var definition_id := str(contents[0].get("definition_id", "")) if contents[0] is Dictionary else ""
	return not definition_id.is_empty() and bool(DataLoader.get_item(definition_id).get("magical", false))


static func make_resolution_target(object: Dictionary) -> Dictionary:
	var target := object.duplicate(true)
	target["world_object"] = object
	target["is_object"] = true
	target["current_hp"] = int(object.get("hp", 1))
	target["max_hp"] = int(object.get("max_hp", object.get("hp", 1)))
	target["is_alive"] = true
	target["conditions"] = target.get("conditions", {}).duplicate(true)
	if is_outlined(object): target["conditions"]["outlined"] = 99
	target["damage_resistances"] = target.get("damage_resistances", []).duplicate()
	target["damage_immunities"] = target.get("damage_immunities", []).duplicate()
	return target


static func sync_resolution_target(object: Dictionary, target: Dictionary) -> void:
	if not ContainmentRules.internal_location(object).is_empty(): return
	object["hp"] = maxi(0, int(target.get("current_hp", object.get("hp", 1))))
	settle_destruction(object)


static func apply_damage(object: Dictionary, amount: int, damage_type: String, internal_authorized: bool = false) -> int:
	if not can_take_spell_damage(object, internal_authorized) or amount <= 0:
		return 0
	var resolved := amount
	if damage_type in object.get("damage_immunities", []):
		resolved = 0
	elif damage_type in object.get("damage_resistances", []):
		resolved = int(floor(float(resolved) / 2.0))
	if damage_type in object.get("damage_vulnerabilities", []):
		resolved *= 2
	var threshold := int(object.get("damage_threshold", 0))
	if threshold > 0 and resolved < threshold:
		resolved = 0
	var coating := GroundHazardRules.take_fire_coating(object, damage_type, resolved)
	if damage_type in object.get("damage_resistances", []): coating = floori(coating / 2.0)
	if damage_type in object.get("damage_vulnerabilities", []): coating *= 2
	var damage := mini(resolved + coating, int(object.get("hp", 1)))
	object["hp"] = maxi(0, int(object.get("hp", 1)) - damage)
	settle_destruction(object)
	if object.has("tethers"):
		TetherRules.reconcile_object_anchor(object)
	return damage


## A destroyed exact copy cannot remain takeable; its cargo/parts spill in place.
static func settle_destruction(object: Dictionary) -> void:
	if int(object.get("hp", 1)) > 0: return
	object["burning"] = false
	object.erase("burning_next_tick_seconds")
	if str(object.get("kind", "")) == "loose" and not object.get("contents", []).is_empty():
		var spilled: Array = []
		for record in object.contents:
			for compartment in record.get("state", {}).get("contents", {}).values(): spilled.append_array(compartment)
			spilled.append_array(record.get("state", {}).get("attached", {}).values())
		object["copy_destroyed"] = true
		object["contents"] = spilled
		object["removed"] = spilled.is_empty()
		if not spilled.is_empty(): object["kind"] = "container"
	if str(object.get("kind", "")) in ["door", "container"]:
		object["open"] = true
		object["locked"] = false
	ContainmentRules.settle_object_destruction(object)
	if object.has("tethers"):
		TetherRules.reconcile_object_anchor(object)



static func resolve_area_object_damage(caster: Character, object: Dictionary, spell_data: Dictionary, slot_level: int) -> Dictionary:
	if not can_take_spell_damage(object):
		return {"success": false, "damage": 0, "message": "That object is not an eligible unattended nonmagical object."}
	var total_damage := 0
	var components: Array[String] = []
	var declared: Array = spell_data.get("damage_components", [])
	if not declared.is_empty():
		for component_index in declared.size():
			var component: Dictionary = declared[component_index]
			var component_spell := {"damage": str(component.get("damage", "0")), "level": int(spell_data.get("level", 0)), "upcast": component.get("upcast", spell_data.get("upcast", {}))}
			var formula := SpellDamageRolls.spell_damage_formula(caster, component_spell, slot_level)
			var roll := SpellDamageRolls._roll_spell_damage(caster, formula, 1, {})
			var amount := int(roll.get("final_total", 0))
			if component_index == 0:
				amount += CombatAction.spell_damage_bonus(caster, spell_data)
			var damage_type := str(component.get("damage_type", "fire"))
			var dealt := apply_damage(object, amount, damage_type)
			total_damage += dealt
			components.append("%d %s" % [dealt, damage_type.capitalize()])
	elif spell_data.has("damage") and not str(spell_data.get("damage", "")).is_empty() and str(spell_data.get("damage", "")) != "0":
		var formula := SpellDamageRolls.spell_damage_formula(caster, spell_data, slot_level)
		var roll := SpellDamageRolls._roll_spell_damage(caster, formula, 1, {})
		var amount := int(roll.get("final_total", 0)) + CombatAction.spell_damage_bonus(caster, spell_data)
		var damage_type := str(spell_data.get("damage_type", "untyped"))
		var dealt := apply_damage(object, amount, damage_type)
		total_damage += dealt
		components.append("%d %s" % [dealt, damage_type.capitalize()])
	var ignited := false
	if bool(spell_data.get("ignites_objects", false)):
		ignited = ignite(object)
	var spell_name := str(spell_data.get("name", "The spell"))
	var obj_name := str(object.get("name", "The object"))
	var message := ""
	if total_damage > 0:
		message = "%s takes %s damage." % [obj_name, " and ".join(components)]
	elif not components.is_empty():
		message = "%s is undamaged by %s." % [obj_name, spell_name]
	if ignited:
		if message.is_empty():
			message = "%s catches fire." % obj_name
		else:
			message += " It catches fire."
	return {"success": total_damage > 0 or ignited, "damage": total_damage, "ignited": ignited, "message": message}


static func resolve_meteor_swarm(caster: Character, object: Dictionary, spell_data: Dictionary, slot_level: int) -> Dictionary:
	return resolve_area_object_damage(caster, object, spell_data, slot_level)


static func is_flammable(object: Dictionary) -> bool:
	if object.has("flammable"):
		return bool(object["flammable"])
	return str(object.get("material", "")).to_lower() in ["wood", "paper", "cloth", "plant", "leather"]


## A spell lights flammable objects if it says so, or if the fire type was
## picked (Sorcerous Burst's chosen damage type is written into damage_type).
## Faerie Fire outlines objects too. The outline is saved on the object and
## counts only while its caster still concentrates on that same cast.
static func is_outlined(object: Dictionary) -> bool:
	var by: Variant = object.get("outlined_by")
	if not by is Dictionary or str(by.get("source_id", "")).is_empty(): return false
	for member in PartyManager.characters.values():
		if member.character_id == str(by.get("caster_id", "")):
			return member.is_alive and str(member.concentrating_on.get("effect_source", "")) == str(by["source_id"])
	return false


static func outline(object: Dictionary, caster: Character, source_id: String) -> bool:
	if not can_target(object) or source_id.is_empty() or bool(object.get("worn", false)) or bool(object.get("carried", false)): return false
	object["outlined_by"] = {"caster_id": caster.character_id, "source_id": source_id}
	return true


static func spell_ignites(spell: Dictionary) -> bool:
	return bool(spell.get("ignites_objects", false)) or (bool(spell.get("targets_objects", false)) and spell.has("damage_type_options") and str(spell.get("damage_type", "")) == "fire")


static func ignite(object: Dictionary) -> bool:
	if not can_target(object) or not is_flammable(object) or bool(object.get("carried", false)) or bool(object.get("worn", false)):
		return false
	if not bool(object.get("burning", false)):
		object["burning_next_tick_seconds"] = int(GameManager.campaign_elapsed_seconds) + 6
	object["burning"] = true
	return true


static func extinguish(object: Dictionary) -> bool:
	if object.is_empty() or not bool(object.get("burning", false)):
		return false
	object["burning"] = false
	object.erase("burning_next_tick_seconds")
	return true

static func is_magical_locked(object: Dictionary, now_seconds: int = -1, user_id: String = "") -> bool:
	if not object.has("magical_lock"):
		return false
	var mlock: Variant = object["magical_lock"]
	if mlock is bool:
		return bool(mlock)
	if mlock is Dictionary:
		if not bool(mlock.get("active", true)):
			return false
		var current_time := now_seconds if now_seconds >= 0 else (int(GameManager.campaign_elapsed_seconds) if GameManager != null else 0)
		var suppressed_until := int(mlock.get("suppressed_until", 0))
		if suppressed_until > current_time:
			return false
		if not user_id.is_empty():
			if str(mlock.get("caster_id", "")) == user_id:
				return false
			var designated: Array = mlock.get("designated_users", [])
			if user_id in designated:
				return false
		return true
	return false


static func effective_lock_dc(object: Dictionary, now_seconds: int = -1) -> int:
	var base_dc := int(object.get("lock_dc", 15))
	if is_magical_locked(object, now_seconds):
		var bonus := 10
		if object.get("magical_lock") is Dictionary:
			bonus = int(object["magical_lock"].get("dc_bonus", 10))
		return base_dc + bonus
	return base_dc


static func effective_break_dc(object: Dictionary, now_seconds: int = -1) -> int:
	var base_dc := int(object.get("break_dc", object.get("lock_dc", 15)))
	if is_magical_locked(object, now_seconds):
		var bonus := 10
		if object.get("magical_lock") is Dictionary:
			bonus = int(object["magical_lock"].get("dc_bonus", 10))
		return base_dc + bonus
	return base_dc


static func is_locked(object: Dictionary, now_seconds: int = -1, user_id: String = "") -> bool:
	if bool(object.get("locked", false)):
		return true
	return is_magical_locked(object, now_seconds, user_id)


static func is_passable(object: Dictionary, now_seconds: int = -1, user_id: String = "") -> bool:
	var kind := str(object.get("kind", ""))
	if kind not in ["door", "barrier"]:
		return true
	if int(object.get("hp", 1)) <= 0:
		return true
	if kind == "barrier":
		return false
	if not bool(object.get("open", false)):
		return false
	if bool(object.get("stuck", false)) or bool(object.get("jammed", false)) or bool(object.get("barred", false)):
		return false
	return true


static func apply_knock(object: Dictionary, now_seconds: int = -1, suppression_seconds: int = 600) -> Dictionary:
	var current_time := now_seconds if now_seconds >= 0 else (int(GameManager.campaign_elapsed_seconds) if GameManager != null else 0)
	if is_magical_locked(object, current_time):
		if object.get("magical_lock") is Dictionary:
			object["magical_lock"]["suppressed_until"] = current_time + suppression_seconds
		else:
			object["magical_lock"] = {
				"active": true,
				"suppressed_until": current_time + suppression_seconds,
				"dc_bonus": 10
			}
		return {
			"success": true,
			"suppressed_magical_lock": true,
			"unlocked": false,
			"message": "The magical lock is suppressed for %d seconds." % suppression_seconds
		}
	
	var unlocked_anything := false
	if bool(object.get("locked", false)):
		object["locked"] = false
		unlocked_anything = true
	elif bool(object.get("barred", false)):
		object["barred"] = false
		unlocked_anything = true
	elif bool(object.get("stuck", false)) or bool(object.get("jammed", false)):
		object["stuck"] = false
		object["jammed"] = false
		unlocked_anything = true
	
	return {
		"success": true,
		"suppressed_magical_lock": false,
		"unlocked": unlocked_anything,
		"message": "The obstacle is unlocked or unbarred." if unlocked_anything else "Nothing was locked."
	}


static func apply_arcane_lock(object: Dictionary, caster_id: String = "", password: String = "", designated_users: Array = []) -> Dictionary:
	object["magical_lock"] = {
		"active": true,
		"caster_id": caster_id,
		"password": password,
		"designated_users": designated_users.duplicate(),
		"dc_bonus": 10,
		"suppressed_until": 0
	}
	return {"success": true, "message": "Arcane Lock applied."}


static func bar(object: Dictionary) -> bool:
	if bool(object.get("open", false)):
		return false
	object["barred"] = true
	return true


static func unbar(object: Dictionary) -> bool:
	object["barred"] = false
	return true


static func jam(object: Dictionary) -> bool:
	if bool(object.get("open", false)):
		return false
	object["stuck"] = true
	object["jammed"] = true
	return true


static func unjam(object: Dictionary) -> bool:
	object["stuck"] = false
	object["jammed"] = false
	return true


static func close_unheld(object: Dictionary) -> bool:
	if not bool(object.get("held", false)) and bool(object.get("open", false)):
		object["open"] = false
		return true
	return false



## Unsecured = present, nonmagical-agnostic, not fixed, not worn or carried, and small enough
## to sit entirely inside one hex of an area (Tiny/Small/Medium or unknown size).
static func is_unsecured_single_hex(object: Dictionary) -> bool:
	if bool(object.get("removed", false)) or int(object.get("hp", 1)) <= 0: return false
	if bool(object.get("fixed", false)) or bool(object.get("secured", false)): return false
	if bool(object.get("worn", false)) or bool(object.get("carried", false)) or not str(object.get("worn_by", "")).is_empty() or not str(object.get("carried_by", "")).is_empty(): return false
	return str(object.get("size", "medium")).to_lower() in ["tiny", "small", "medium", "t", "s", "m"]


## Pushes every unsecured object found on the area hexes straight away from origin.
## Returns [{object, from, to}] for each object that moved. Creature hexes block.
static func push_area_objects(grid: HexGrid, area_hexes: Array, origin: Vector2i, distance: int, blocked: Array[Vector2i] = []) -> Array:
	var moved: Array = []
	var seen: Array = []
	var queued: Array = []
	for hex in area_hexes:
		for object in all_at(grid, hex):
			if object in seen: continue
			seen.append(object)
			if is_unsecured_single_hex(object): queued.append([object, hex])
	for entry in queued:
		var object: Dictionary = entry[0]
		var start: Vector2i = entry[1]
		var to := Targeting.get_pushed_position(start, origin, distance, grid, blocked)
		if to == start: continue
		object["position"] = [to.x, to.y]
		for entity in grid.entities:
			if entity.get("world_object") is Dictionary and is_same(entity["world_object"], object): entity["hex_position"] = to
		moved.append({"object": object, "from": start, "to": to})
	return moved

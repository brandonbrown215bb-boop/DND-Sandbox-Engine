## Daily food and water hazards for characters tracked by the campaign clock.
class_name SurvivalRules
extends RefCounted


static func settle_day(character: Character, day_end_seconds: int) -> void:
	if character == null or not character.is_alive:
		return
	var food_need := food_need_for_character(character)
	var water_need := water_need_for_character(character)
	var food_eaten := character.food_eaten_today_pounds
	var water_drank := character.water_drank_today_gallons
	var legacy_food_day := food_eaten <= 0.0 and character.nourishment_until_seconds >= day_end_seconds
	var legacy_water_day := water_drank <= 0.0 and character.hydration_until_seconds >= day_end_seconds
	if food_eaten >= food_need or legacy_food_day:
		character.days_without_food = 0
		character.remove_exhaustion_recovery_blocker("malnutrition")
	elif food_eaten <= 0.0:
		character.days_without_food += 1
		if character.days_without_food >= 5:
			character.gain_exhaustion("malnutrition")
	else:
		character.days_without_food = 0
		if food_eaten < food_need * 0.5 and not bool(character.saving_throw_test_to_dc("CON", 10).get("success", false)):
			character.gain_exhaustion("malnutrition")
	if water_drank >= water_need or legacy_water_day:
		character.remove_exhaustion_recovery_blocker("dehydration")
	elif water_drank < water_need * 0.5:
		character.gain_exhaustion("dehydration")
	character.food_eaten_today_pounds = 0.0
	character.water_drank_today_gallons = 0.0


## Before a day settles, each character eats and drinks from what they carry,
## opening a sealed adventuring pack only when no loose supplies are left.
## Returns Chronicle lines for anyone who still went short.
static func eat_and_drink_from_supplies(character: Character) -> Array[String]:
	var notes: Array[String] = []
	if character == null or not character.is_alive or CombatAction.is_incapacitated(character):
		return notes
	var inv := character.inventory
	var food_need := food_need_for_character(character)
	if character.food_eaten_today_pounds < food_need:
		if _supply_ids(inv, "food").is_empty():
			_open_pack_with(inv, "rations")
		for id in _supply_ids(inv, "food"):
			if character.food_eaten_today_pounds >= food_need - 0.0001:
				break
			inv.consume_ration_portion(id, character, minf(1.0, (food_need - character.food_eaten_today_pounds) / food_need))
		if character.food_eaten_today_pounds < food_need - 0.0001:
			notes.append("%s has no food left in their pack." % character.character_name)
	var water_need := water_need_for_character(character)
	if character.water_drank_today_gallons < water_need:
		if _supply_ids(inv, "water").is_empty():
			_open_pack_with(inv, "waterskin")
		for id in _supply_ids(inv, "water"):
			var missing_pints := (water_need - character.water_drank_today_gallons) * 8.0
			if missing_pints <= 0.0001:
				break
			var record: Dictionary = inv.copies.records.get(id, {})
			var sip := QuantityRules.floor_step(minf(missing_pints, QuantityRules.amount(record)), "pints")
			if sip > 0.0:
				QuantityRules.consume(inv, id, sip, character, false, true)
		if character.water_drank_today_gallons < water_need * 0.5:
			notes.append(("%s is out of water. Refill waterskins in town." if carries_water_container(character) else "%s has no waterskin. Buy one in town.") % character.character_name)
	return notes


## At a town well: drink a full day's water (which lets thirst Exhaustion heal
## on the next Long Rest) and fill every carried water container.
static func refill_water(character: Character) -> int:
	var filled := 0
	if character == null:
		return filled
	if character.is_alive:
		character.record_water_intake(maxf(0.0, water_need_for_character(character) - character.water_drank_today_gallons))
	var inv := character.inventory
	inv.copies.sync(inv)
	for id in inv.copies.backpack:
		var record: Dictionary = inv.copies.records.get(id, {}).duplicate(true)
		var p := QuantityRules.policy(str(record.get("definition_id", "")))
		if str(p.get("substance", "")) != "water" or QuantityRules.amount(record) >= float(p.get("capacity", 0.0)) - 0.0001:
			continue
		var state: Dictionary = record.get("state", {})
		state["quantity"] = QuantityRules.typed_value(float(p.get("capacity", 0.0)), str(p.get("unit", "pints")))
		record["state"] = state
		if inv.update_instance(record):
			filled += 1
	return filled


## True when the character carries a water container, loose or inside a sealed pack.
static func carries_water_container(character: Character) -> bool:
	for item_id in character.inventory.backpack:
		var item := DataLoader.get_item(str(item_id))
		if str(item.get("measured", {}).get("substance", "")) == "water":
			return true
		for entry in item.get("pack_contents", []):
			if entry is Dictionary and str(QuantityRules.policy(str(entry.get("item_id", ""))).get("substance", "")) == "water":
				return true
	return false


static func _supply_ids(inv: Inventory, kind: String) -> Array[String]:
	var ids: Array[String] = []
	inv.copies.sync(inv)
	for id in inv.copies.backpack:
		var record: Dictionary = inv.copies.records.get(id, {})
		var definition := str(record.get("definition_id", ""))
		if kind == "food" and definition == "rations":
			ids.append(str(id))
		elif kind == "water" and str(QuantityRules.policy(definition).get("substance", "")) == "water" and QuantityRules.amount(record) > 0.0001:
			ids.append(str(id))
	return ids


static func _open_pack_with(inv: Inventory, item_id: String) -> void:
	inv.copies.sync(inv)
	for id in inv.copies.backpack.duplicate():
		var definition := str(inv.copies.records.get(id, {}).get("definition_id", ""))
		for entry in DataLoader.get_item(definition).get("pack_contents", []):
			if entry is Dictionary and str(entry.get("item_id", "")) == item_id:
				if bool(inv.expand_pack_instance(str(id)).get("success", false)):
					return


static func food_need_for_size(size: String) -> float:
	match size.to_lower():
		"tiny": return 0.25
		"small", "medium": return 1.0
		"large": return 4.0
		"huge": return 16.0
		"gargantuan": return 64.0
	return 1.0


static func water_need_for_size(size: String) -> float:
	return food_need_for_size(size)


static func food_need_for_character(character: Character) -> float:
	return food_need_for_size(str(DataLoader.get_race(character.race_id).get("size", "medium")))


static func water_need_for_character(character: Character) -> float:
	return water_need_for_size(str(DataLoader.get_race(character.race_id).get("size", "medium")))


static func saved_state_error(character_data: Dictionary) -> String:
	for field in ["food_eaten_today_pounds", "water_drank_today_gallons"]:
		if not character_data.has(field):
			continue
		var amount: Variant = character_data[field]
		if not amount is int and not amount is float:
			return "saved food or water intake is invalid"
		if not is_finite(float(amount)) or float(amount) < 0.0 or not is_equal_approx(float(amount) * 16.0, roundf(float(amount) * 16.0)):
			return "saved food or water intake is invalid"
	return ""

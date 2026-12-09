## Shared portable-light radius and cumulative active fuel rules (S-197 / CXM-09).
class_name LightSourceRules
extends RefCounted

const KEYS := ["bright_radius_feet", "dim_radius_feet", "duration_seconds", "fuel_item_id", "fuel_kind", "enclosed", "hoodable", "hooded_bright_radius_feet", "hooded_dim_radius_feet"]


static func _whole(value: Variant, minimum: int = 0, maximum: int = 31536000) -> bool:
	return (value is int or value is float) and is_finite(float(value)) and float(value) == floorf(float(value)) and int(value) >= minimum and int(value) <= maximum


static func _owner_unable(inventory: Inventory) -> bool:
	if inventory == null or inventory.owner_character_ref == null:
		return false
	var owner: Variant = inventory.owner_character_ref.get_ref()
	return owner is Character and (not owner.is_alive or CombatAction.is_incapacitated(owner))


static func policy(definition_id: String) -> Dictionary:
	var raw: Variant = DataLoader.get_item(definition_id).get("light_source", {})
	return raw if raw is Dictionary else {}


static func uses_external_fuel(light_source: Dictionary) -> bool:
	return not str(light_source.get("fuel_item_id", "")).is_empty() or not str(light_source.get("fuel_kind", "")).is_empty()


static func definition_error(item: Dictionary) -> String:
	if not item.has("light_source"):
		return ""
	var raw: Variant = item.get("light_source")
	if not raw is Dictionary:
		return "light_source must be a dictionary"
	var ls: Dictionary = raw
	if ls.keys().any(func(k): return str(k) not in KEYS):
		return "light_source contains an unsupported field"
	if not _whole(ls.get("bright_radius_feet"), 0, 1000) or not _whole(ls.get("dim_radius_feet"), 0, 1000):
		return "light_source radii must be non-negative whole numbers"
	if int(ls.get("dim_radius_feet", 0)) < int(ls.get("bright_radius_feet", 0)):
		return "light_source dim_radius_feet must be at least bright_radius_feet"
	if not _whole(ls.get("duration_seconds"), 1, 31536000):
		return "light_source duration_seconds must be a positive whole number"
	if ls.has("fuel_item_id") and (not ls.get("fuel_item_id") is String or str(ls.get("fuel_item_id")).strip_edges().is_empty()):
		return "light_source fuel_item_id must be a nonempty string"
	if ls.has("fuel_kind") and (not ls.get("fuel_kind") is String or str(ls.get("fuel_kind")).strip_edges().is_empty()):
		return "light_source fuel_kind must be a nonempty string"
	if ls.has("enclosed") and not ls.get("enclosed") is bool:
		return "light_source enclosed must be a boolean"
	if ls.has("hoodable") and not ls.get("hoodable") is bool:
		return "light_source hoodable must be a boolean"
	if ls.has("hooded_bright_radius_feet") or ls.has("hooded_dim_radius_feet"):
		if not bool(ls.get("hoodable", false)):
			return "hooded radii require hoodable: true"
		if ls.has("hooded_bright_radius_feet") and not _whole(ls.get("hooded_bright_radius_feet"), 0, 1000):
			return "light_source hooded_bright_radius_feet must be a non-negative whole number"
		if ls.has("hooded_dim_radius_feet") and not _whole(ls.get("hooded_dim_radius_feet"), 0, 1000):
			return "light_source hooded_dim_radius_feet must be a non-negative whole number"
		var hb := int(ls.get("hooded_bright_radius_feet", 0))
		var hd := int(ls.get("hooded_dim_radius_feet", 5))
		if hd < hb:
			return "light_source hooded_dim_radius_feet must be at least hooded_bright_radius_feet"
	return ""


static func record_error(record: Variant) -> String:
	if not record is Dictionary:
		return "light source record is malformed"
	var rec: Dictionary = record
	var state_var: Variant = rec.get("state")
	if not state_var is Dictionary:
		return "light source state is malformed"
	var state: Dictionary = state_var
	if not state.has("light_source_lit") and not state.has("light_source_remaining_seconds") and not state.has("light_source_hooded"):
		return ""
	var ls := policy(str(rec.get("definition_id", "")))
	if ls.is_empty():
		return "light source state is saved on an item without a light_source policy"
	if state.has("light_source_lit") and not state.get("light_source_lit") is bool:
		return "light_source_lit must be a boolean"
	if state.has("light_source_hooded") and (not state.get("light_source_hooded") is bool or not bool(ls.get("hoodable", false))):
		return "light_source_hooded must be a boolean on a hoodable light"
	var max_seconds := int(ls.get("duration_seconds", 0))
	if state.has("light_source_remaining_seconds"):
		if not _whole(state.get("light_source_remaining_seconds"), 0, max_seconds):
			return "light_source_remaining_seconds is invalid"
	if bool(state.get("light_source_lit", false)):
		if not state.has("light_source_remaining_seconds") or int(state.get("light_source_remaining_seconds", 0)) <= 0:
			return "a lit light source must have positive remaining burn time"
	return ""


static func is_lit(record: Dictionary) -> bool:
	var state: Dictionary = record.get("state", {})
	return bool(state.get("light_source_lit", false)) and int(state.get("light_source_remaining_seconds", 0)) > 0


## A hoodable lantern with its hood down gives only Dim Light in 5 feet.
static func is_hooded(record: Dictionary) -> bool:
	return bool(record.get("state", {}).get("light_source_hooded", false)) and bool(policy(str(record.get("definition_id", ""))).get("hoodable", false))


static func remaining_seconds(record: Dictionary) -> int:
	var state: Dictionary = record.get("state", {})
	var ls := policy(str(record.get("definition_id", "")))
	if ls.is_empty():
		return 0
	if state.has("light_source_remaining_seconds"):
		return maxi(0, int(state.get("light_source_remaining_seconds", 0)))
	return 0 if uses_external_fuel(ls) else maxi(0, int(ls.get("duration_seconds", 0)))


static func describe(record: Dictionary) -> String:
	var ls := policy(str(record.get("definition_id", "")))
	if ls.is_empty():
		return ""
	var rem := remaining_seconds(record)
	return "Light: %s%s (%d/%d s)." % ["lit" if is_lit(record) else "unlit", ", hood down" if is_hooded(record) else "", rem, int(ls.get("duration_seconds", 0))]


static func bright_radius_hexes(record: Dictionary, owner: Character = null) -> int:
	if owner != null and ActorProjectionRules.merged(owner, str(record.get("instance_id", ""))): return 0
	var marked := ObjectMarkRules.inventory_light_hexes(record, owner)
	return maxi(_radius_hexes(record, "bright_radius_feet"), int(marked.get("bright", 0)))


static func dim_radius_hexes(record: Dictionary, owner: Character = null) -> int:
	if owner != null and ActorProjectionRules.merged(owner, str(record.get("instance_id", ""))): return 0
	var marked := ObjectMarkRules.inventory_light_hexes(record, owner)
	return maxi(_radius_hexes(record, "dim_radius_feet"), int(marked.get("dim", 0)))


static func _radius_hexes(record: Dictionary, radius_key: String) -> int:
	if not is_lit(record):
		return 0
	var light_source := policy(str(record.get("definition_id", "")))
	if is_hooded(record):
		var hooded_feet := int(light_source.get("hooded_bright_radius_feet", 0)) if radius_key == "bright_radius_feet" else int(light_source.get("hooded_dim_radius_feet", 5))
		return int(ceil(float(maxi(0, hooded_feet)) / 5.0))
	var feet := maxi(0, int(light_source.get(radius_key, 0)))
	return int(ceil(float(feet) / 5.0))


static func _matches_fuel(light_source: Dictionary, fuel_record: Dictionary) -> bool:
	var fuel_def := str(fuel_record.get("definition_id", ""))
	var want_id := str(light_source.get("fuel_item_id", ""))
	var want_kind := str(light_source.get("fuel_kind", ""))
	if not want_id.is_empty() and fuel_def == want_id:
		if QuantityRules.has_measured(fuel_record):
			return QuantityRules.amount(fuel_record) > QuantityRules.EPSILON
		return true
	if not want_kind.is_empty():
		var m := QuantityRules.policy(fuel_def)
		if not m.is_empty() and str(m.get("fuel_kind", "")) == want_kind:
			return QuantityRules.amount(fuel_record) > QuantityRules.EPSILON
		var item := DataLoader.get_item(fuel_def)
		if str(item.get("fuel_kind", "")) == want_kind and not QuantityRules.has_measured(fuel_record):
			return true
	return false


static func _fuel_usable_for_needed(fuel_record: Dictionary, max_seconds: int, current_seconds: int) -> bool:
	var needed := max_seconds - current_seconds
	if needed <= 0:
		return false
	var chosen_def := str(fuel_record.get("definition_id", ""))
	var m_policy := QuantityRules.policy(chosen_def)
	if not m_policy.is_empty():
		var unit := str(m_policy.get("unit", ""))
		var per_unit := float(m_policy.get("fuel_seconds_per_unit", max_seconds))
		var avail := QuantityRules.amount(fuel_record)
		if avail <= QuantityRules.EPSILON:
			return false
		if unit in QuantityRules.WHOLE_UNITS:
			return needed >= int(roundf(per_unit))
		var exact_units := minf(avail, float(needed) / per_unit)
		var snapped_units := QuantityRules.snap(exact_units, unit)
		if snapped_units * per_unit > float(needed) + 0.5:
			snapped_units = QuantityRules.floor_step(exact_units, unit)
		return snapped_units > QuantityRules.EPSILON
	var whole_seconds := int(DataLoader.get_item(chosen_def).get("fuel_seconds", max_seconds))
	return current_seconds <= 0 or needed >= whole_seconds


static func fuel_candidates(inventory: Inventory, light_id: String) -> Array:
	var out: Array = []
	if inventory == null:
		return out
	var light_rec := inventory.get_instance(light_id)
	var ls := policy(str(light_rec.get("definition_id", "")))
	if ls.is_empty() or not uses_external_fuel(ls):
		return out
	var pack := inventory.backpack_instances()
	for idx in pack.size():
		var cand: Dictionary = pack[idx]
		var cid := str(cand.get("instance_id", ""))
		if cid == light_id:
			continue
		if _matches_fuel(ls, cand):
			out.append({"record": cand, "ordinal": idx + 1})
	return out


static func can_refuel(inventory: Inventory, light_id: String) -> bool:
	return not refuel_options(inventory, light_id).is_empty()


static func can_light(inventory: Inventory, light_id: String) -> bool:
	if inventory == null or _owner_unable(inventory):
		return false
	var light_rec := inventory.get_instance(light_id)
	var ls := policy(str(light_rec.get("definition_id", "")))
	if ls.is_empty() or is_lit(light_rec):
		return false
	if remaining_seconds(light_rec) > 0:
		return true
	return uses_external_fuel(ls) and not refuel_options(inventory, light_id).is_empty()


static func refuel_options(inventory: Inventory, light_id: String) -> Array:
	var out: Array = []
	if inventory == null or _owner_unable(inventory):
		return out
	var light_rec := inventory.get_instance(light_id)
	var ls := policy(str(light_rec.get("definition_id", "")))
	if ls.is_empty() or not uses_external_fuel(ls):
		return out
	var max_seconds := int(ls.get("duration_seconds", 0))
	var cur_seconds := remaining_seconds(light_rec)
	if max_seconds - cur_seconds <= 0:
		return out
	for entry in fuel_candidates(inventory, light_id):
		var cand: Dictionary = entry.get("record", {})
		if not _fuel_usable_for_needed(cand, max_seconds, cur_seconds):
			continue
		var cid := str(cand.get("instance_id", ""))
		out.append({
			"light_id": light_id,
			"fuel_id": cid,
			"label": "Refuel with %s" % InventoryCopies.display_name(cand, int(entry.get("ordinal", 1)))
		})
	return out


static func refuel_from_option(inventory: Inventory, light_id: String, option: Dictionary) -> Dictionary:
	if str(option.get("light_id", "")) != light_id:
		return {"success": false, "seconds": 0, "message": "The selected light source changed; nothing was spent."}
	return refuel(inventory, light_id, str(option.get("fuel_id", "")))


static func _missing_fuel_label(ls: Dictionary) -> String:
	var want_id := str(ls.get("fuel_item_id", ""))
	if not want_id.is_empty():
		return str(DataLoader.get_item(want_id).get("name", want_id))
	return str(ls.get("fuel_kind", "fuel"))


static func refuel(inventory: Inventory, light_id: String, fuel_id: String = "") -> Dictionary:
	if inventory == null:
		return {"success": false, "seconds": 0, "message": "No inventory is available."}
	if _owner_unable(inventory):
		return {"success": false, "seconds": 0, "message": "That character cannot handle a light source now."}
	inventory.copies.sync(inventory)
	if light_id not in inventory.copies.backpack:
		return {"success": false, "seconds": 0, "message": "Carry that light source in your backpack to refuel it."}
	var light_rec: Dictionary = inventory.copies.records.get(light_id, {}).duplicate(true)
	var light_def := str(light_rec.get("definition_id", ""))
	var light_item := DataLoader.get_item(light_def)
	var light_name := str(light_item.get("name", light_def))
	var ls := policy(light_def)
	if ls.is_empty() or not uses_external_fuel(ls):
		return {"success": false, "seconds": 0, "message": "%s does not take external fuel." % light_name}
	var max_seconds := int(ls.get("duration_seconds", 0))
	var current_seconds := remaining_seconds(light_rec)
	var needed_seconds := max_seconds - current_seconds
	if needed_seconds <= 0:
		return {"success": false, "seconds": 0, "message": "%s is already full of fuel." % light_name}
	var chosen: Dictionary = {}
	for entry in fuel_candidates(inventory, light_id):
		var rec: Dictionary = entry.get("record", {})
		if fuel_id.is_empty():
			if _fuel_usable_for_needed(rec, max_seconds, current_seconds):
				chosen = rec
				break
			elif chosen.is_empty():
				chosen = rec
		elif str(rec.get("instance_id", "")) == fuel_id:
			chosen = rec
			break
	if chosen.is_empty():
		return {"success": false, "seconds": 0, "message": "%s needs one %s to light." % [light_name, _missing_fuel_label(ls)]}
	var chosen_id := str(chosen.get("instance_id", ""))
	var chosen_def := str(chosen.get("definition_id", ""))
	var m_policy := QuantityRules.policy(chosen_def)
	var added_seconds := 0
	if not m_policy.is_empty():
		var unit := str(m_policy.get("unit", ""))
		var per_unit := float(m_policy.get("fuel_seconds_per_unit", max_seconds))
		var avail := QuantityRules.amount(chosen)
		var units_to_spend := 0.0
		if unit in QuantityRules.WHOLE_UNITS:
			if needed_seconds < int(roundf(per_unit)):
				return {"success": false, "seconds": 0, "message": "%s still holds unburned fuel; burn it or pour from a fractional fuel container before adding a whole %s." % [light_name, unit.trim_suffix("s")]}
			units_to_spend = 1.0
			added_seconds = mini(needed_seconds, int(roundf(per_unit)))
		else:
			var exact_units := minf(avail, float(needed_seconds) / per_unit)
			var snapped_units := QuantityRules.snap(exact_units, unit)
			if snapped_units * per_unit > float(needed_seconds) + 0.5:
				snapped_units = QuantityRules.floor_step(exact_units, unit)
			if snapped_units <= QuantityRules.EPSILON:
				return {"success": false, "seconds": 0, "message": "%s cannot accept another fuel increment right now." % light_name}
			units_to_spend = snapped_units
			added_seconds = mini(needed_seconds, maxi(1, int(roundf(units_to_spend * per_unit))))
		var spent := QuantityRules.consume(inventory, chosen_id, units_to_spend, null, true)
		if not bool(spent.get("success", false)):
			return {"success": false, "seconds": 0, "message": str(spent.get("message", "Fuel could not be spent."))}
	else:
		var whole_seconds := int(DataLoader.get_item(chosen_def).get("fuel_seconds", max_seconds))
		if current_seconds > 0 and needed_seconds < whole_seconds:
			return {"success": false, "seconds": 0, "message": "%s still holds unburned fuel; use its remaining fuel before consuming another flask." % light_name}
		if inventory.remove_exact(chosen_id, "destruction").is_empty():
			return {"success": false, "seconds": 0, "message": "The selected fuel copy is no longer carried."}
		added_seconds = mini(needed_seconds, whole_seconds)
	var updated_light := inventory.get_instance(light_id)
	if updated_light.is_empty():
		return {"success": false, "seconds": 0, "message": "%s is no longer carried." % light_name}
	var state: Dictionary = updated_light.get("state", {}).duplicate(true)
	state["light_source_remaining_seconds"] = current_seconds + added_seconds
	updated_light["state"] = state
	inventory.update_instance(updated_light)
	return {
		"success": true,
		"seconds": 6,
		"added_seconds": added_seconds,
		"remaining_seconds": current_seconds + added_seconds,
		"message": "Refueled %s (+%s, now %s)." % [light_name, ModeControls.duration_label(added_seconds), ModeControls.duration_label(current_seconds + added_seconds)]
	}


static func light(inventory: Inventory, id: String, fuel_id: String = "") -> Dictionary:
	if inventory == null:
		return {"success": false, "message": "No inventory is available."}
	if _owner_unable(inventory):
		return {"success": false, "message": "That character cannot light an item right now."}
	inventory.copies.sync(inventory)
	if id not in inventory.copies.backpack:
		return {"success": false, "message": "Item is not in the backpack."}
	var record: Dictionary = inventory.copies.records.get(id, {}).duplicate(true)
	var definition := str(record.get("definition_id", ""))
	var item := DataLoader.get_item(definition)
	var light_source := policy(definition)
	if light_source.is_empty():
		return {"success": false, "message": "This item is not a light source."}
	var state: Dictionary = record.get("state", {}).duplicate(true)
	var name := str(item.get("name", definition))
	if bool(state.get("light_source_lit", false)) and int(state.get("light_source_remaining_seconds", 0)) > 0:
		return {"success": false, "message": "%s is already lit." % name}
	var rem := remaining_seconds(record)
	if uses_external_fuel(light_source):
		if rem <= 0:
			var fueled := refuel(inventory, id, fuel_id)
			if not bool(fueled.get("success", false)):
				return {"success": false, "message": str(fueled.get("message", "%s has no fuel." % name))}
			record = inventory.get_instance(id)
			if record.is_empty():
				return {"success": false, "message": "%s is no longer carried." % name}
			state = record.get("state", {}).duplicate(true)
			rem = int(state.get("light_source_remaining_seconds", 0))
	else:
		if rem <= 0:
			return {"success": false, "message": "%s is burned out." % name}
	state["light_source_lit"] = true
	state["light_source_remaining_seconds"] = rem
	record["state"] = state
	inventory.update_instance(record)
	var msg := "%s is lit and sheds Bright Light for %d feet and Dim Light for an additional %d feet (%s remaining)." % [
		name,
		int(light_source.get("bright_radius_feet", 0)),
		maxi(0, int(light_source.get("dim_radius_feet", 0)) - int(light_source.get("bright_radius_feet", 0))),
		ModeControls.duration_label(rem)
	]
	return {
		"success": true,
		"item_id": definition,
		"instance_id": id,
		"consumed": false,
		"remaining_seconds": rem,
		"message": msg,
		"results": [{"message": msg}]
	}


## Lower or raise the hood (a Bonus Action; the caller spends it).
static func toggle_hood(inventory: Inventory, id: String) -> Dictionary:
	if inventory == null: return {"success": false, "message": "No inventory is available."}
	if _owner_unable(inventory): return {"success": false, "message": "That character cannot handle a light source now."}
	var record := inventory.get_instance(id)
	var definition := str(record.get("definition_id", ""))
	var name := str(DataLoader.get_item(definition).get("name", definition))
	if record.is_empty() or not bool(policy(definition).get("hoodable", false)):
		return {"success": false, "message": "%s has no hood." % name}
	var state: Dictionary = record.get("state", {}).duplicate(true)
	var lowered := not bool(state.get("light_source_hooded", false))
	state["light_source_hooded"] = lowered
	record["state"] = state
	inventory.update_instance(record)
	return {"success": true, "hooded": lowered, "message": "%s's hood is %s." % [name, "lowered (Dim Light in 5 feet only)" if lowered else "raised"]}


static func extinguish(inventory: Inventory, id: String) -> Dictionary:
	if inventory == null:
		return {"success": false, "seconds": 0, "message": "No inventory is available."}
	if _owner_unable(inventory):
		return {"success": false, "seconds": 0, "message": "That character cannot extinguish a light source now."}
	var record := inventory.get_instance(id)
	if record.is_empty():
		return {"success": false, "seconds": 0, "message": "Carry that light source to extinguish it."}
	var definition := str(record.get("definition_id", ""))
	var name := str(DataLoader.get_item(definition).get("name", definition))
	if not is_lit(record):
		return {"success": false, "seconds": 0, "message": "%s is not lit." % name}
	var state: Dictionary = record.get("state", {}).duplicate(true)
	var rem := maxi(0, int(state.get("light_source_remaining_seconds", 0)))
	state["light_source_lit"] = false
	record["state"] = state
	inventory.update_instance(record)
	return {
		"success": true,
		"seconds": 6,
		"remaining_seconds": rem,
		"message": "%s is extinguished (%s fuel remaining)." % [name, ModeControls.duration_label(rem)]
	}


static func tick_record(record: Dictionary, elapsed_seconds: int) -> Dictionary:
	var updated := record.duplicate(true)
	var state: Dictionary = updated.get("state", {}).duplicate(true)
	if not bool(state.get("light_source_lit", false)):
		return updated
	var remaining := maxi(0, int(state.get("light_source_remaining_seconds", 0)) - maxi(0, elapsed_seconds))
	state["light_source_remaining_seconds"] = remaining
	if remaining == 0:
		state["light_source_lit"] = false
	updated["state"] = state
	return updated


static func dropped_record(dropped: Dictionary) -> Dictionary:
	var contents: Variant = dropped.get("contents", [])
	if contents is Array and contents.size() == 1 and contents[0] is Dictionary:
		return contents[0]
	if dropped.has("copy_state") and dropped.get("copy_state") is Dictionary:
		return {"instance_id": str(dropped.get("instance_id", "")), "definition_id": str(dropped.get("definition_id", "")), "state": dropped.get("copy_state")}
	return dropped


static func tick_dropped_object(dropped: Dictionary, elapsed_seconds: int) -> Dictionary:
	var updated := dropped.duplicate(true)
	var contents: Variant = updated.get("contents", [])
	if contents is Array and contents.size() == 1 and contents[0] is Dictionary:
		var ticked := tick_record(contents[0], elapsed_seconds)
		updated["contents"] = [ticked]
		updated["copy_state"] = ticked.get("state", {}).duplicate(true)
		return updated
	if updated.has("state") and updated.get("state") is Dictionary:
		return tick_record(updated, elapsed_seconds)
	return updated


static func advance_inventory(inventory: Inventory, elapsed_seconds: int) -> void:
	if inventory == null or elapsed_seconds <= 0:
		return
	for record in inventory.owned_instances():
		if is_lit(record):
			inventory.update_instance(tick_record(record, elapsed_seconds))


static func advance_rooms(room_states: Array, elapsed_seconds: int) -> void:
	if elapsed_seconds <= 0:
		return
	for room_state in room_states:
		if not room_state is Dictionary:
			continue
		for object in room_state.get("objects", []):
			if not object is Dictionary or bool(object.get("removed", false)):
				continue
			var contents: Variant = object.get("contents", [])
			if not contents is Array:
				continue
			for idx in contents.size():
				if contents[idx] is Dictionary and is_lit(contents[idx]):
					contents[idx] = tick_record(contents[idx], elapsed_seconds)

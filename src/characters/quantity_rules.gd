## S-197 / CXM-09: measured portions, units distinct from purchase lots,
## partial/clamped/refused transfers, room supply stocks and empty-vessel survival.
class_name QuantityRules
extends RefCounted

const UNITS := ["gallons", "pints", "ounces", "pounds", "sheets", "days", "flasks", "uses"]
const WHOLE_UNITS := ["sheets", "flasks", "uses"]
const LIQUID_OUNCES := {"gallons": 128.0, "pints": 16.0, "ounces": 1.0}
const KEYS := [
	"unit", "capacity", "initial", "retain_empty", "substance",
	"fuel_kind", "fuel_seconds_per_unit", "unit_weight", "empty_weight",
	"weight_basis", "legacy_quantity_state"
]
const STOCK_KEYS := ["unit", "substance", "amount", "capacity"]
const EPSILON := 0.00001


static func policy(definition_id: String) -> Dictionary:
	var raw: Variant = DataLoader.get_item(definition_id).get("measured", {})
	return raw if raw is Dictionary else {}


static func has_measured(record: Dictionary) -> bool:
	return not policy(str(record.get("definition_id", ""))).is_empty()


static func _number(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(float(value))


static func _whole(value: Variant, minimum: int = 0, maximum: int = 31536000) -> bool:
	return _number(value) and float(value) == floorf(float(value)) and int(value) >= minimum and int(value) <= maximum


static func unit_subdivisions(unit: String) -> float:
	if unit in WHOLE_UNITS:
		return 1.0
	if unit == "gallons":
		return 2048.0
	if unit == "pints":
		return 256.0
	return 16.0


static func step_valid(value: Variant, unit: String) -> bool:
	if not _number(value) or unit not in UNITS:
		return false
	var n := float(value)
	if n < -EPSILON or n > 1000000.0:
		return false
	var div := unit_subdivisions(unit)
	return is_equal_approx(n * div, roundf(n * div))


static func snap(value: float, unit: String) -> float:
	var div := unit_subdivisions(unit)
	return maxf(0.0, roundf(value * div) / div)


static func floor_step(value: float, unit: String) -> float:
	var div := unit_subdivisions(unit)
	return maxf(0.0, floorf(value * div + EPSILON) / div)


static func typed_value(value: float, unit: String) -> Variant:
	var snapped := snap(value, unit)
	return int(roundf(snapped)) if unit in WHOLE_UNITS else snapped


static func format_amount(value: float) -> String:
	return str(int(roundf(value))) if is_equal_approx(value, roundf(value)) else ("%.8f" % value).rstrip("0").rstrip(".")


static func _actor_unable(inventory: Inventory, target: Character = null) -> bool:
	if target != null and (not target.is_alive or CombatAction.is_incapacitated(target)):
		return true
	if inventory != null and inventory.owner_character_ref != null:
		var owner: Variant = inventory.owner_character_ref.get_ref()
		if owner is Character and (not owner.is_alive or CombatAction.is_incapacitated(owner)):
			return true
	return false


static func definition_error(item: Dictionary) -> String:
	if item.has("purchase_quantity") and not _whole(item.get("purchase_quantity"), 1, 100000):
		return "purchase_quantity must be a positive whole number"
	if not item.has("measured"):
		return ""
	var raw: Variant = item.get("measured")
	if not raw is Dictionary:
		return "measured policy must be a dictionary"
	var p: Dictionary = raw
	if p.keys().any(func(k): return str(k) not in KEYS):
		return "measured policy contains an unsupported field"
	var unit := str(p.get("unit", ""))
	if unit not in UNITS:
		return "measured unit must be a supported unit"
	if not step_valid(p.get("capacity"), unit) or float(p.get("capacity", 0.0)) <= EPSILON:
		return "measured capacity must be a positive valid unit amount"
	var capacity := snap(float(p.get("capacity")), unit)
	var retain_empty := false
	if p.has("retain_empty"):
		if not p.get("retain_empty") is bool:
			return "measured retain_empty must be a boolean"
		retain_empty = bool(p.get("retain_empty"))
	if p.has("initial"):
		if not step_valid(p.get("initial"), unit):
			return "measured initial amount is invalid"
		var init_val := snap(float(p.get("initial")), unit)
		if init_val > capacity + EPSILON or (not retain_empty and init_val <= EPSILON):
			return "measured initial amount is out of bounds"
	if p.has("substance") and (not p.get("substance") is String or str(p.get("substance")).strip_edges().is_empty()):
		return "measured substance must be a nonempty string"
	if p.has("fuel_kind") != p.has("fuel_seconds_per_unit"):
		return "measured fuel_kind and fuel_seconds_per_unit must be declared together"
	if p.has("fuel_kind"):
		if not p.get("fuel_kind") is String or str(p.get("fuel_kind")).strip_edges().is_empty():
			return "measured fuel_kind must be a nonempty string"
		if not _whole(p.get("fuel_seconds_per_unit"), 1, 31536000):
			return "measured fuel_seconds_per_unit must be a positive whole number"
	if p.has("unit_weight") and (not _number(p.get("unit_weight")) or float(p.get("unit_weight")) < 0.0):
		return "measured unit_weight must be a non-negative number"
	if p.has("empty_weight"):
		if not _number(p.get("empty_weight")) or float(p.get("empty_weight")) < 0.0:
			return "measured empty_weight must be a non-negative number"
		if not p.has("unit_weight") and not retain_empty:
			return "measured empty_weight requires unit_weight or retain_empty"
	if p.has("weight_basis"):
		if str(p.get("weight_basis")) != "full" or p.has("unit_weight") or not item.has("weight"):
			return "measured weight_basis must be 'full' on an item with a full weight and no unit_weight"
	if p.has("legacy_quantity_state") and str(p.get("legacy_quantity_state")) != "full":
		return "measured legacy_quantity_state must be 'full'"
	return ""


static func initial_amount(p: Dictionary) -> Variant:
	var unit := str(p.get("unit", "uses"))
	var raw := float(p.get("initial", p.get("capacity", 0.0)))
	return typed_value(raw, unit)


static func initialize_record_state(definition_id: String, state: Dictionary) -> void:
	var p := policy(definition_id)
	if not p.is_empty() and not state.has("quantity"):
		state["quantity"] = initial_amount(p)


static func restore_legacy_quantity(record: Dictionary) -> void:
	var state: Variant = record.get("state")
	if not state is Dictionary:
		return
	var state_dict: Dictionary = state
	var p := policy(str(record.get("definition_id", "")))
	if not p.is_empty() and not state_dict.has("quantity") and str(p.get("legacy_quantity_state", "")) == "full":
		state_dict["quantity"] = typed_value(float(p.get("capacity", 0.0)), str(p.get("unit", "uses")))
	var contents: Variant = state_dict.get("contents", {})
	if contents is Dictionary:
		for children in contents.values():
			if children is Array:
				for child in children:
					if child is Dictionary:
						restore_legacy_quantity(child)
	var attached: Variant = state_dict.get("attached", {})
	if attached is Dictionary:
		for child in attached.values():
			if child is Dictionary:
				restore_legacy_quantity(child)


static func amount(record: Dictionary) -> float:
	var p := policy(str(record.get("definition_id", "")))
	if p.is_empty():
		return 0.0
	var state: Dictionary = record.get("state", {})
	if not state.has("quantity"):
		if str(p.get("legacy_quantity_state", "")) == "full":
			return snap(float(p.get("capacity", 0.0)), str(p.get("unit", "uses")))
		return 0.0
	var raw: Variant = state.get("quantity")
	return snap(float(raw), str(p.get("unit", "uses"))) if _number(raw) else 0.0


static func record_error(record: Variant) -> String:
	if not record is Dictionary:
		return "measured item record is malformed"
	var rec: Dictionary = record
	var state_var: Variant = rec.get("state")
	if not state_var is Dictionary:
		return "measured item state is malformed"
	var state: Dictionary = state_var
	var p := policy(str(rec.get("definition_id", "")))
	if p.is_empty():
		if state.has("quantity"):
			return "measured quantity is saved on an item without a measured policy"
		return ""
	var unit := str(p.get("unit", ""))
	if not state.has("quantity"):
		if str(p.get("legacy_quantity_state", "")) == "full":
			return ""
		return "measured item is missing its quantity state"
	var q_var: Variant = state.get("quantity")
	if not step_valid(q_var, unit):
		return "measured item quantity is invalid for its unit"
	var q := float(q_var)
	var cap := float(p.get("capacity", 0.0))
	if q < -EPSILON or q > cap + EPSILON:
		return "measured item quantity is out of capacity bounds"
	if q <= EPSILON and not bool(p.get("retain_empty", false)):
		return "exhausted non-vessel measured copy cannot remain saved"
	return ""


static func room_stock_error(object: Dictionary) -> String:
	if not object.has("measured_stock"):
		return ""
	if object.has("water_gallons") or object.has("capacity_gallons") or object.has("food_servings"):
		return "object measured_stock cannot be combined with water_gallons or food_servings"
	var raw: Variant = object.get("measured_stock")
	if not raw is Dictionary:
		return "object measured_stock is malformed"
	var stock: Dictionary = raw
	if stock.keys().any(func(k): return str(k) not in STOCK_KEYS):
		return "object measured_stock has an unsupported field"
	var unit := str(stock.get("unit", ""))
	var substance := str(stock.get("substance", "")).strip_edges()
	if unit not in UNITS or substance.is_empty():
		return "object measured_stock unit or substance is invalid"
	if not step_valid(stock.get("capacity"), unit) or float(stock.get("capacity", 0.0)) <= EPSILON:
		return "object measured_stock capacity is invalid"
	if not step_valid(stock.get("amount"), unit):
		return "object measured_stock amount is invalid"
	var amt := float(stock.get("amount"))
	var cap := float(stock.get("capacity"))
	if amt < -EPSILON or amt > cap + EPSILON:
		return "object measured_stock exceeds capacity"
	return ""


static func known_mass_lb(record: Dictionary) -> Variant:
	var definition_id := str(record.get("definition_id", ""))
	var item := DataLoader.get_item(definition_id)
	var p := policy(definition_id)
	if p.is_empty():
		return PhysicalFactsRules._known_measure(item.get("weight", null))
	var q := amount(record)
	if p.has("unit_weight"):
		return float(p.get("empty_weight", 0.0)) + q * float(p.get("unit_weight", 0.0))
	if str(p.get("weight_basis", "")) == "full":
		if is_equal_approx(q, float(p.get("capacity", 0.0))) and item.has("weight"):
			return PhysicalFactsRules._known_measure(item.get("weight", null))
		return null
	if q <= EPSILON and p.has("empty_weight"):
		return float(p.get("empty_weight", 0.0))
	return PhysicalFactsRules._known_measure(item.get("weight", null))


static func label_suffix(record: Dictionary) -> String:
	var p := policy(str(record.get("definition_id", "")))
	if p.is_empty():
		return ""
	var unit := str(p.get("unit", ""))
	return " (%s/%s %s)" % [format_amount(amount(record)), format_amount(float(p.get("capacity", 0.0))), unit]


static func describe(record: Dictionary) -> String:
	var p := policy(str(record.get("definition_id", "")))
	if p.is_empty():
		return ""
	var unit := str(p.get("unit", ""))
	var substance := str(p.get("substance", ""))
	var sub_text := (" of " + substance) if not substance.is_empty() else ""
	return "Quantity: %s/%s %s%s." % [format_amount(amount(record)), format_amount(float(p.get("capacity", 0.0))), unit, sub_text]


static func can_convert(from_unit: String, to_unit: String) -> bool:
	if from_unit == to_unit and from_unit in UNITS:
		return true
	return from_unit in LIQUID_OUNCES and to_unit in LIQUID_OUNCES


static func convert_units(value: float, from_unit: String, to_unit: String) -> float:
	if from_unit == to_unit:
		return value
	if from_unit in LIQUID_OUNCES and to_unit in LIQUID_OUNCES:
		return value * float(LIQUID_OUNCES[from_unit]) / float(LIQUID_OUNCES[to_unit])
	return -1.0


static func consume_error(inventory: Inventory, instance_id: String, requested: float, target: Character = null, strict: bool = true) -> String:
	if inventory == null:
		return "No inventory is available."
	if _actor_unable(inventory, target):
		return "That character cannot use supplies now."
	inventory.copies.sync(inventory)
	if instance_id not in inventory.copies.backpack:
		return "Carry that item in your backpack to use a portion."
	var record: Dictionary = inventory.copies.records.get(instance_id, {})
	var definition_id := str(record.get("definition_id", ""))
	var item := DataLoader.get_item(definition_id)
	var p := policy(definition_id)
	if p.is_empty():
		return "That item has no measured portions."
	var unit := str(p.get("unit", ""))
	if not _number(requested) or requested <= EPSILON or not step_valid(requested, unit):
		return "Choose a valid %s portion." % unit
	var available := amount(record)
	var item_name := str(item.get("name", definition_id))
	if available <= EPSILON:
		return "%s is empty." % item_name
	if strict and requested > available + EPSILON:
		return "%s has only %s %s remaining." % [item_name, format_amount(available), unit]
	var spent := snap(minf(requested, available), unit)
	if spent <= EPSILON or not step_valid(spent, unit):
		return "That portion cannot be measured from %s." % item_name
	return ""


static func consume(inventory: Inventory, instance_id: String, requested: float, target: Character = null, strict: bool = true, skip_actor_check: bool = false) -> Dictionary:
	if inventory == null:
		return {"success": false, "seconds": 0, "message": "No inventory is available."}
	if not skip_actor_check and _actor_unable(inventory, target):
		return {"success": false, "seconds": 0, "message": "That character cannot use supplies now."}
	inventory.copies.sync(inventory)
	if instance_id not in inventory.copies.backpack:
		return {"success": false, "seconds": 0, "message": "Carry that item in your backpack to use a portion."}
	var record: Dictionary = inventory.copies.records.get(instance_id, {}).duplicate(true)
	var definition_id := str(record.get("definition_id", ""))
	var item := DataLoader.get_item(definition_id)
	var p := policy(definition_id)
	if p.is_empty():
		return {"success": false, "seconds": 0, "message": "That item has no measured portions."}
	var unit := str(p.get("unit", ""))
	if not _number(requested) or requested <= EPSILON or not step_valid(requested, unit):
		return {"success": false, "seconds": 0, "message": "Choose a valid %s portion." % unit}
	var substance := str(p.get("substance", ""))
	var available := amount(record)
	var item_name := str(item.get("name", definition_id))
	if available <= EPSILON:
		return {"success": false, "seconds": 0, "message": "%s is empty." % item_name}
	if strict and requested > available + EPSILON:
		return {"success": false, "seconds": 0, "message": "%s has only %s %s remaining." % [item_name, format_amount(available), unit]}
	var spent := snap(minf(requested, available), unit)
	if spent <= EPSILON or not step_valid(spent, unit):
		return {"success": false, "seconds": 0, "message": "That portion cannot be measured from %s." % item_name}
	var remaining := snap(maxf(0.0, available - spent), unit)
	var retain_empty := bool(p.get("retain_empty", false))
	var retained := true
	if remaining <= EPSILON and not retain_empty:
		if inventory.remove_exact(instance_id, "destruction").is_empty():
			return {"success": false, "seconds": 0, "message": "%s is no longer carried." % item_name}
		retained = false
	else:
		var state: Dictionary = record.get("state", {}).duplicate(true)
		state["quantity"] = typed_value(remaining, unit)
		record["state"] = state
		if not inventory.update_instance(record):
			return {"success": false, "seconds": 0, "message": "%s could not be updated." % item_name}
	if target != null:
		if substance == "food":
			if unit == "pounds":
				target.record_food_intake(spent)
			elif unit == "days":
				target.record_food_intake(SurvivalRules.food_need_for_character(target) * spent)
		elif substance == "water" and unit in LIQUID_OUNCES:
			target.record_water_intake(convert_units(spent, unit, "gallons"))
	return {
		"success": true,
		"seconds": 6,
		"spent": typed_value(spent, unit),
		"remaining": typed_value(remaining, unit),
		"unit": unit,
		"retained": retained,
		"message": "Used %s %s from %s (%s %s remaining)." % [format_amount(spent), unit, item_name, format_amount(remaining), unit]
	}


static func _compatible_policies(src_policy: Dictionary, dst_policy: Dictionary) -> String:
	if src_policy.is_empty() or dst_policy.is_empty():
		return "Both items must declare measured capacities."
	var src_sub := str(src_policy.get("substance", ""))
	var dst_sub := str(dst_policy.get("substance", ""))
	if src_sub != dst_sub:
		return "Those containers hold different substances."
	var src_unit := str(src_policy.get("unit", ""))
	var dst_unit := str(dst_policy.get("unit", ""))
	if src_sub.is_empty() and src_unit != dst_unit:
		return "Those measured items use incompatible units."
	if not can_convert(src_unit, dst_unit):
		return "Cannot convert %s into %s." % [src_unit, dst_unit]
	return ""


static func _recipient_carry_error(inventory: Inventory, updated_copy: Dictionary, source_inv: Inventory = null, src_before: Dictionary = {}, src_after: Dictionary = {}, src_retained: bool = true) -> String:
	var owner: Variant = inventory.owner_character_ref.get_ref() if inventory.owner_character_ref != null else null
	if not owner is Character:
		return ""
	var actor: Character = owner
	var capacity := CarryingRules.limits(actor)
	if capacity.is_empty():
		return ""
	var current_copy := inventory.get_instance(str(updated_copy.get("instance_id", "")))
	var before_mass: Variant = known_mass_lb(current_copy) if not current_copy.is_empty() else 0.0
	var after_mass: Variant = known_mass_lb(updated_copy)
	var delta := (float(after_mass) if after_mass != null else 0.0) - (float(before_mass) if before_mass != null else 0.0)
	if source_inv == inventory and not src_before.is_empty():
		var sb: Variant = known_mass_lb(src_before)
		var sa: Variant = null if not src_retained else known_mass_lb(src_after)
		delta += (float(sa) if sa != null else 0.0) - (float(sb) if sb != null else 0.0)
	if delta <= EPSILON:
		return ""
	var total := float(CarryingRules.inventory_load(actor).get("known_lb", 0.0)) + delta
	if total > float(capacity.get("carry_lb", 0.0)) + EPSILON:
		return "That would exceed your %s lb. carrying capacity." % str(capacity.get("carry_lb", 0.0))
	return ""


static func transfer(source_inv: Inventory, source_id: String, dest_inv: Inventory, dest_id: String, requested: float = -1.0, overflow_policy: String = "clamp") -> Dictionary:
	if source_inv == null or dest_inv == null:
		return {"success": false, "seconds": 0, "message": "Select valid source and destination inventories."}
	if _actor_unable(source_inv):
		return {"success": false, "seconds": 0, "message": "That character cannot handle containers now."}
	if overflow_policy not in ["clamp", "refuse"]:
		return {"success": false, "seconds": 0, "message": "Unsupported overflow policy."}
	if source_inv == dest_inv and source_id == dest_id:
		return {"success": false, "seconds": 0, "message": "Choose a different destination container."}
	source_inv.copies.sync(source_inv)
	dest_inv.copies.sync(dest_inv)
	if source_id not in source_inv.copies.backpack or dest_id not in dest_inv.copies.backpack:
		return {"success": false, "seconds": 0, "message": "Both measured items must be carried in a backpack."}
	var src_rec: Dictionary = source_inv.copies.records.get(source_id, {}).duplicate(true)
	var dst_rec: Dictionary = dest_inv.copies.records.get(dest_id, {}).duplicate(true)
	var src_def := str(src_rec.get("definition_id", ""))
	var dst_def := str(dst_rec.get("definition_id", ""))
	var src_policy := policy(src_def)
	var dst_policy := policy(dst_def)
	var compat_error := _compatible_policies(src_policy, dst_policy)
	if not compat_error.is_empty():
		return {"success": false, "seconds": 0, "message": compat_error}
	var src_unit := str(src_policy.get("unit", ""))
	var dst_unit := str(dst_policy.get("unit", ""))
	var src_name := str(DataLoader.get_item(src_def).get("name", src_def))
	var dst_name := str(DataLoader.get_item(dst_def).get("name", dst_def))
	var src_avail := amount(src_rec)
	if src_avail <= EPSILON:
		return {"success": false, "seconds": 0, "message": "%s is empty." % src_name}
	var want_src := src_avail if requested < 0.0 else requested
	if not _number(want_src) or want_src <= EPSILON or not step_valid(want_src, src_unit) or want_src > src_avail + EPSILON:
		return {"success": false, "seconds": 0, "message": "Choose a valid %s transfer amount up to %s." % [src_unit, format_amount(src_avail)]}
	want_src = snap(want_src, src_unit)
	var want_dst := convert_units(want_src, src_unit, dst_unit)
	if want_dst <= EPSILON or not step_valid(want_dst, dst_unit):
		return {"success": false, "seconds": 0, "message": "That portion does not fit %s's %s increments." % [dst_name, dst_unit]}
	var dst_avail := amount(dst_rec)
	var dst_cap := snap(float(dst_policy.get("capacity", 0.0)), dst_unit)
	var dst_space := snap(maxf(0.0, dst_cap - dst_avail), dst_unit)
	if dst_space <= EPSILON:
		return {"success": false, "seconds": 0, "message": "%s is already full." % dst_name}
	var moved_dst := want_dst
	var moved_src := want_src
	if want_dst > dst_space + EPSILON:
		if overflow_policy == "refuse":
			return {"success": false, "seconds": 0, "message": "That transfer exceeds %s's remaining capacity (%s %s free)." % [dst_name, format_amount(dst_space), dst_unit]}
		moved_dst = floor_step(dst_space, dst_unit)
		var back_src := floor_step(convert_units(moved_dst, dst_unit, src_unit), src_unit)
		moved_dst = convert_units(back_src, src_unit, dst_unit)
		if back_src <= EPSILON or moved_dst <= EPSILON or not step_valid(back_src, src_unit) or not step_valid(moved_dst, dst_unit):
			return {"success": false, "seconds": 0, "message": "%s cannot accept another valid %s increment." % [dst_name, src_unit]}
		moved_src = snap(back_src, src_unit)
		moved_dst = snap(moved_dst, dst_unit)
	var new_src := snap(maxf(0.0, src_avail - moved_src), src_unit)
	var new_dst := snap(minf(dst_cap, dst_avail + moved_dst), dst_unit)
	var src_retained := new_src > EPSILON or bool(src_policy.get("retain_empty", false))
	var src_after := src_rec.duplicate(true)
	var src_state: Dictionary = src_after.get("state", {}).duplicate(true)
	src_state["quantity"] = typed_value(new_src, src_unit)
	src_after["state"] = src_state
	var dst_after := dst_rec.duplicate(true)
	var dst_state: Dictionary = dst_after.get("state", {}).duplicate(true)
	dst_state["quantity"] = typed_value(new_dst, dst_unit)
	dst_after["state"] = dst_state
	var carry_err := _recipient_carry_error(dest_inv, dst_after, source_inv, src_rec, src_after, src_retained)
	if not carry_err.is_empty():
		return {"success": false, "seconds": 0, "message": carry_err}
	if not src_retained:
		if source_inv.remove_exact(source_id, "destruction").is_empty():
			return {"success": false, "seconds": 0, "message": "%s is no longer carried." % src_name}
	else:
		if not source_inv.update_instance(src_after):
			return {"success": false, "seconds": 0, "message": "%s is no longer carried." % src_name}
	var live_dst := dest_inv.get_instance(dest_id)
	if not live_dst.is_empty():
		var live_state: Dictionary = live_dst.get("state", {}).duplicate(true)
		live_state["quantity"] = typed_value(new_dst, dst_unit)
		live_dst["state"] = live_state
		dest_inv.update_instance(live_dst)
	var overflow_src := snap(maxf(0.0, want_src - moved_src), src_unit)
	return {
		"success": true,
		"seconds": 6,
		"moved_source": typed_value(moved_src, src_unit),
		"moved_destination": typed_value(moved_dst, dst_unit),
		"overflow_source": typed_value(overflow_src, src_unit),
		"source_remaining": typed_value(new_src, src_unit),
		"destination_amount": typed_value(new_dst if not live_dst.is_empty() else 0.0, dst_unit),
		"source_retained": src_retained,
		"destination_retained": not live_dst.is_empty(),
		"message": "Transferred %s %s from %s into %s (%s/%s %s)." % [format_amount(moved_src), src_unit, src_name, dst_name, format_amount(new_dst), format_amount(dst_cap), dst_unit]
	}


static func _room_stock_descriptor(object: Dictionary) -> Dictionary:
	if object.has("water_gallons"):
		var amt := float(object.get("water_gallons", 0.0))
		var cap := float(object.get("capacity_gallons", amt))
		return {"kind": "water_gallons", "unit": "gallons", "substance": "water", "amount": amt, "capacity": cap}
	if object.get("measured_stock") is Dictionary:
		var stock: Dictionary = object.get("measured_stock")
		return {
			"kind": "measured_stock",
			"unit": str(stock.get("unit", "")),
			"substance": str(stock.get("substance", "")),
			"amount": float(stock.get("amount", 0.0)),
			"capacity": float(stock.get("capacity", 0.0))
		}
	if object.has("food_servings"):
		return {"error": "This food supply is recorded in servings without a measured weight conversion."}
	return {"error": "Choose an open measured supply."}


static func _write_room_stock(object: Dictionary, descriptor: Dictionary, new_amount: float) -> void:
	var unit := str(descriptor.get("unit", "gallons"))
	if str(descriptor.get("kind", "")) == "water_gallons":
		object["water_gallons"] = snap(new_amount, unit)
	else:
		var stock: Dictionary = object.get("measured_stock", {}).duplicate(true)
		stock["amount"] = typed_value(new_amount, unit)
		object["measured_stock"] = stock


static func _room_access_error(state: Dictionary, object_id: String, actor: Character) -> Dictionary:
	if actor == null or not actor.is_alive or CombatAction.is_incapacitated(actor):
		return {"error": "That character cannot handle supplies now."}
	if ContainmentRules.involved(state, "object", object_id) or not ContainmentRules.relation(state, "character", actor.character_id).is_empty():
		return {"error": "Release the contained occupants before handling supplies."}
	var object := LocalRoomRules.get_object(state, object_id, actor)
	if object.is_empty() or bool(object.get("removed", false)) or int(object.get("hp", 1)) <= 0 or bool(object.get("magical", false)):
		return {"error": "Choose a present, nonmagical supply container."}
	if str(object.get("kind", "")) == "container" and not bool(object.get("open", false)):
		return {"error": "Open the container first."}
	var pos_val: Variant = state.get("party_positions", {}).get(actor.character_id, null)
	if not pos_val is Array or PhysicalFactsRules.get_plane(actor, state) != PhysicalFactsRules.get_plane(object, state):
		return {"error": "Move next to the supply first."}
	var origin := LocalRoomRules.coord(pos_val)
	var target_pos := LocalRoomRules.coord(object.get("position", [-999, -999]))
	var obj_alt := int(object.get("altitude_feet", LocalRoomRules.elevation_feet(state, target_pos)))
	if SummonArrivalRules.body_distance(target_pos, origin, PhysicalFactsRules.get_size(actor)) > 1 or absi(LocalRoomRules.altitude_feet(state, actor.character_id) - obj_alt) > 5:
		return {"error": "Move within 5 feet of the supply first."}
	return {"object": object}


static func room_can_interact(object: Dictionary) -> bool:
	return object.has("water_gallons") or object.has("measured_stock") or object.has("food_servings")


static func fill_from_room(state: Dictionary, object_id: String, actor: Character, vessel_id: String, requested_vessel_units: float = -1.0, overflow_policy: String = "clamp") -> Dictionary:
	if overflow_policy not in ["clamp", "refuse"]:
		return LocalRoomRules.failure("Unsupported overflow policy.")
	var access := _room_access_error(state, object_id, actor)
	if access.has("error"):
		return LocalRoomRules.failure(str(access.get("error", "")))
	var object: Dictionary = access.get("object", {})
	if not object.get("contamination", []).is_empty():
		return LocalRoomRules.failure("The supply is contaminated; purify it first.")
	var desc := _room_stock_descriptor(object)
	if desc.has("error"):
		return LocalRoomRules.failure(str(desc.get("error", "")))
	actor.inventory.copies.sync(actor.inventory)
	if vessel_id not in actor.inventory.copies.backpack:
		return LocalRoomRules.failure("Select a carried container in your backpack.")
	var vessel: Dictionary = actor.inventory.copies.records.get(vessel_id, {}).duplicate(true)
	var v_def := str(vessel.get("definition_id", ""))
	var v_policy := policy(v_def)
	var stock_policy := {"unit": str(desc.get("unit", "")), "substance": str(desc.get("substance", ""))}
	var compat_error := _compatible_policies(stock_policy, v_policy)
	if not compat_error.is_empty():
		return LocalRoomRules.failure(compat_error)
	var s_unit := str(desc.get("unit", ""))
	var v_unit := str(v_policy.get("unit", ""))
	var s_avail := snap(float(desc.get("amount", 0.0)), s_unit)
	if s_avail <= EPSILON:
		return LocalRoomRules.failure("There is no %s remaining in %s." % [str(desc.get("substance", "supply")), str(object.get("name", "the container"))])
	var v_name := str(DataLoader.get_item(v_def).get("name", v_def))
	var v_avail := amount(vessel)
	var v_cap := snap(float(v_policy.get("capacity", 0.0)), v_unit)
	var v_space := snap(maxf(0.0, v_cap - v_avail), v_unit)
	if v_space <= EPSILON:
		return LocalRoomRules.failure("%s is already full." % v_name)
	var max_from_stock_v := convert_units(s_avail, s_unit, v_unit)
	var want_v := minf(v_space, max_from_stock_v) if requested_vessel_units < 0.0 else requested_vessel_units
	if not _number(want_v) or want_v <= EPSILON or not step_valid(want_v, v_unit):
		return LocalRoomRules.failure("Choose a valid %s amount." % v_unit)
	if requested_vessel_units >= 0.0 and want_v > max_from_stock_v + EPSILON and overflow_policy == "refuse":
		return LocalRoomRules.failure("%s does not have that much %s remaining." % [str(object.get("name", "The supply")), str(desc.get("substance", "stock"))])
	if requested_vessel_units >= 0.0 and want_v > v_space + EPSILON and overflow_policy == "refuse":
		return LocalRoomRules.failure("That amount exceeds %s's remaining capacity." % v_name)
	var moved_v := floor_step(minf(want_v, minf(v_space, max_from_stock_v)), v_unit)
	var moved_s := floor_step(convert_units(moved_v, v_unit, s_unit), s_unit)
	moved_v = convert_units(moved_s, s_unit, v_unit)
	if moved_v <= EPSILON or moved_s <= EPSILON or not step_valid(moved_v, v_unit) or not step_valid(moved_s, s_unit):
		return LocalRoomRules.failure("Not enough %s remains for one valid increment." % str(desc.get("substance", "supply")))
	moved_v = snap(moved_v, v_unit)
	moved_s = snap(moved_s, s_unit)
	var new_v := snap(minf(v_cap, v_avail + moved_v), v_unit)
	var v_state: Dictionary = vessel.get("state", {}).duplicate(true)
	v_state["quantity"] = typed_value(new_v, v_unit)
	vessel["state"] = v_state
	var carry_err := _recipient_carry_error(actor.inventory, vessel)
	if not carry_err.is_empty():
		return LocalRoomRules.failure(carry_err)
	if not actor.inventory.update_instance(vessel):
		return LocalRoomRules.failure("%s is no longer carried." % v_name)
	var new_s := snap(maxf(0.0, s_avail - moved_s), s_unit)
	_write_room_stock(object, desc, new_s)
	return {
		"success": true,
		"seconds": 6,
		"moved_vessel": typed_value(moved_v, v_unit),
		"moved_stock": typed_value(moved_s, s_unit),
		"vessel_amount": typed_value(new_v, v_unit),
		"stock_remaining": typed_value(new_s, s_unit),
		"message": "%s fills %s with %s %s from %s (%s/%s %s)." % [actor.character_name, v_name, format_amount(moved_v), v_unit, str(object.get("name", "the supply")), format_amount(new_v), format_amount(v_cap), v_unit]
	}


static func pour_into_room(state: Dictionary, object_id: String, actor: Character, vessel_id: String, requested_vessel_units: float = -1.0, overflow_policy: String = "clamp") -> Dictionary:
	if overflow_policy not in ["clamp", "refuse"]:
		return LocalRoomRules.failure("Unsupported overflow policy.")
	var access := _room_access_error(state, object_id, actor)
	if access.has("error"):
		return LocalRoomRules.failure(str(access.get("error", "")))
	var object: Dictionary = access.get("object", {})
	var desc := _room_stock_descriptor(object)
	if desc.has("error"):
		return LocalRoomRules.failure(str(desc.get("error", "")))
	if str(desc.get("kind", "")) == "water_gallons" and not object.has("capacity_gallons"):
		return LocalRoomRules.failure("That supply has no declared capacity to receive more water.")
	actor.inventory.copies.sync(actor.inventory)
	if vessel_id not in actor.inventory.copies.backpack:
		return LocalRoomRules.failure("Select a carried container in your backpack.")
	var vessel: Dictionary = actor.inventory.copies.records.get(vessel_id, {}).duplicate(true)
	var v_def := str(vessel.get("definition_id", ""))
	var v_policy := policy(v_def)
	var stock_policy := {"unit": str(desc.get("unit", "")), "substance": str(desc.get("substance", ""))}
	var compat_error := _compatible_policies(v_policy, stock_policy)
	if not compat_error.is_empty():
		return LocalRoomRules.failure(compat_error)
	var v_unit := str(v_policy.get("unit", ""))
	var s_unit := str(desc.get("unit", ""))
	var v_name := str(DataLoader.get_item(v_def).get("name", v_def))
	var v_avail := amount(vessel)
	if v_avail <= EPSILON:
		return LocalRoomRules.failure("%s is empty." % v_name)
	var s_avail := snap(float(desc.get("amount", 0.0)), s_unit)
	var s_cap := snap(float(desc.get("capacity", 0.0)), s_unit)
	var s_space := snap(maxf(0.0, s_cap - s_avail), s_unit)
	if s_space <= EPSILON:
		return LocalRoomRules.failure("%s is already full." % str(object.get("name", "The container")))
	var want_v := v_avail if requested_vessel_units < 0.0 else requested_vessel_units
	if not _number(want_v) or want_v <= EPSILON or not step_valid(want_v, v_unit) or want_v > v_avail + EPSILON:
		return LocalRoomRules.failure("Choose a valid %s amount up to %s." % [v_unit, format_amount(v_avail)])
	var want_s := convert_units(want_v, v_unit, s_unit)
	if want_s > s_space + EPSILON and overflow_policy == "refuse":
		return LocalRoomRules.failure("That amount exceeds %s's remaining capacity." % str(object.get("name", "the container")))
	var moved_s := floor_step(minf(want_s, s_space), s_unit)
	var moved_v := floor_step(convert_units(moved_s, s_unit, v_unit), v_unit)
	moved_s = convert_units(moved_v, v_unit, s_unit)
	if moved_v <= EPSILON or moved_s <= EPSILON or not step_valid(moved_v, v_unit) or not step_valid(moved_s, s_unit):
		return LocalRoomRules.failure("%s cannot accept another valid increment." % str(object.get("name", "The container")))
	moved_v = snap(moved_v, v_unit)
	moved_s = snap(moved_s, s_unit)
	var new_v := snap(maxf(0.0, v_avail - moved_v), v_unit)
	var v_retained := true
	if new_v <= EPSILON and not bool(v_policy.get("retain_empty", false)):
		if actor.inventory.remove_exact(vessel_id, "destruction").is_empty():
			return LocalRoomRules.failure("%s is no longer carried." % v_name)
		v_retained = false
	else:
		var v_state: Dictionary = vessel.get("state", {}).duplicate(true)
		v_state["quantity"] = typed_value(new_v, v_unit)
		vessel["state"] = v_state
		actor.inventory.update_instance(vessel)
	var new_s := snap(minf(s_cap, s_avail + moved_s), s_unit)
	_write_room_stock(object, desc, new_s)
	return {
		"success": true,
		"seconds": 6,
		"moved_vessel": typed_value(moved_v, v_unit),
		"moved_stock": typed_value(moved_s, s_unit),
		"vessel_remaining": typed_value(new_v, v_unit),
		"stock_amount": typed_value(new_s, s_unit),
		"vessel_retained": v_retained,
		"message": "%s pours %s %s from %s into %s (%s/%s %s)." % [actor.character_name, format_amount(moved_v), v_unit, v_name, str(object.get("name", "the container")), format_amount(new_s), format_amount(s_cap), s_unit]
	}


static func _candidate_portions(available: float, unit: String) -> Array[float]:
	var steps: Array[float] = []
	var candidates: Array = [1.0, available] if unit in WHOLE_UNITS else [0.25, 0.5, 1.0, available * 0.5, available]
	for raw in candidates:
		var val := snap(float(raw), unit)
		if val <= EPSILON or val > available + EPSILON or not step_valid(val, unit):
			continue
		if not steps.any(func(existing: float): return is_equal_approx(existing, val)):
			steps.append(val)
	return steps


static func portion_options(inventory: Inventory, instance_id: String, target: Character = null) -> Array:
	var result: Array = []
	if inventory == null or _actor_unable(inventory, target):
		return result
	var record := inventory.get_instance(instance_id)
	var definition_id := str(record.get("definition_id", ""))
	var p := policy(definition_id)
	if p.is_empty() or not DataLoader.get_item(definition_id).get("effects", []).is_empty():
		return result
	var unit := str(p.get("unit", ""))
	var avail := amount(record)
	for val in _candidate_portions(avail, unit):
		result.append({"instance_id": instance_id, "amount": val, "label": "Use %s %s" % [format_amount(val), unit]})
	return result


static func consume_option(inventory: Inventory, instance_id: String, target: Character, option: Dictionary) -> Dictionary:
	if str(option.get("instance_id", "")) != instance_id:
		return {"success": false, "seconds": 0, "message": "The selected item changed; nothing was used."}
	return consume(inventory, instance_id, float(option.get("amount", 0.0)), target, true)


static func pour_options(inventory: Inventory, source_id: String) -> Array:
	var result: Array = []
	if inventory == null or _actor_unable(inventory):
		return result
	var src := inventory.get_instance(source_id)
	var src_policy := policy(str(src.get("definition_id", "")))
	var avail := amount(src)
	if src_policy.is_empty() or avail <= EPSILON:
		return result
	var src_unit := str(src_policy.get("unit", ""))
	var pack := inventory.backpack_instances()
	for idx in pack.size():
		var dst: Dictionary = pack[idx]
		var dst_id := str(dst.get("instance_id", ""))
		if dst_id == source_id:
			continue
		var dst_policy := policy(str(dst.get("definition_id", "")))
		if not _compatible_policies(src_policy, dst_policy).is_empty():
			continue
		var dst_unit := str(dst_policy.get("unit", ""))
		var dst_space := snap(maxf(0.0, float(dst_policy.get("capacity", 0.0)) - amount(dst)), dst_unit)
		if dst_space <= EPSILON:
			continue
		var dst_label := InventoryCopies.display_name(dst, idx + 1)
		for val in _candidate_portions(avail, src_unit):
			var dst_val := convert_units(val, src_unit, dst_unit)
			if dst_val <= EPSILON or not step_valid(dst_val, dst_unit):
				continue
			if dst_val > dst_space + EPSILON:
				var clamped_src := floor_step(convert_units(floor_step(dst_space, dst_unit), dst_unit, src_unit), src_unit)
				if clamped_src <= EPSILON or not step_valid(clamped_src, src_unit):
					continue
			var suffix := " (clamps to capacity)" if dst_val > dst_space + EPSILON else ""
			result.append({
				"source_id": source_id,
				"dest_id": dst_id,
				"amount": val,
				"label": "Pour %s %s -> %s%s" % [format_amount(val), src_unit, dst_label, suffix]
			})
	return result


static func pour_option(inventory: Inventory, source_id: String, option: Dictionary) -> Dictionary:
	if str(option.get("source_id", "")) != source_id:
		return {"success": false, "seconds": 0, "message": "The selected source changed; nothing was transferred."}
	return transfer(inventory, source_id, inventory, str(option.get("dest_id", "")), float(option.get("amount", -1.0)), "clamp")


static func pour_refusal(inventory: Inventory, source_id: String) -> Dictionary:
	if inventory == null:
		return {"success": false, "seconds": 0, "message": "No inventory is available."}
	if _actor_unable(inventory):
		return {"success": false, "seconds": 0, "message": "That character cannot handle containers now."}
	var src := inventory.get_instance(source_id)
	if not has_measured(src):
		return {"success": false, "seconds": 0, "message": "Select a measured container to pour from."}
	if amount(src) <= EPSILON:
		return {"success": false, "seconds": 0, "message": "%s is empty." % str(DataLoader.get_item(str(src.get("definition_id", ""))).get("name", "Container"))}
	return {"success": false, "seconds": 0, "message": "Carry another compatible container with free capacity."}


static func room_fill_options(state: Dictionary, object_id: String, actor: Character) -> Array:
	var result: Array = []
	var access := _room_access_error(state, object_id, actor)
	if access.has("error"):
		return result
	var object: Dictionary = access.get("object", {})
	if not object.get("contamination", []).is_empty():
		return result
	var desc := _room_stock_descriptor(object)
	if desc.has("error") or float(desc.get("amount", 0.0)) <= EPSILON:
		return result
	var s_unit := str(desc.get("unit", ""))
	var s_avail := snap(float(desc.get("amount", 0.0)), s_unit)
	var stock_policy := {"unit": s_unit, "substance": str(desc.get("substance", ""))}
	var pack := actor.inventory.backpack_instances()
	for idx in pack.size():
		var dst: Dictionary = pack[idx]
		var dst_id := str(dst.get("instance_id", ""))
		var dst_policy := policy(str(dst.get("definition_id", "")))
		if not _compatible_policies(stock_policy, dst_policy).is_empty():
			continue
		var v_unit := str(dst_policy.get("unit", ""))
		var space := snap(maxf(0.0, float(dst_policy.get("capacity", 0.0)) - amount(dst)), v_unit)
		if space <= EPSILON:
			continue
		var max_v := minf(space, convert_units(s_avail, s_unit, v_unit))
		var label_name := InventoryCopies.display_name(dst, idx + 1)
		for val in _candidate_portions(space, v_unit):
			var moved_v := floor_step(minf(val, max_v), v_unit)
			var moved_s := floor_step(convert_units(moved_v, v_unit, s_unit), s_unit)
			if moved_v <= EPSILON or moved_s <= EPSILON or not step_valid(moved_s, s_unit):
				continue
			result.append({"object_id": object_id, "vessel_id": dst_id, "amount": val, "label": "Fill %s (+%s %s)" % [label_name, format_amount(val), v_unit]})
	return result


static func fill_from_room_option(state: Dictionary, object_id: String, actor: Character, option: Dictionary) -> Dictionary:
	if str(option.get("object_id", "")) != object_id:
		return LocalRoomRules.failure("The selected room supply changed.")
	return fill_from_room(state, object_id, actor, str(option.get("vessel_id", "")), float(option.get("amount", -1.0)), "clamp")


static func room_pour_options(state: Dictionary, object_id: String, actor: Character) -> Array:
	var result: Array = []
	var access := _room_access_error(state, object_id, actor)
	if access.has("error"):
		return result
	var object: Dictionary = access.get("object", {})
	var desc := _room_stock_descriptor(object)
	if desc.has("error"):
		return result
	if str(desc.get("kind", "")) == "water_gallons" and not object.has("capacity_gallons"):
		return result
	var s_unit := str(desc.get("unit", ""))
	var s_space := snap(maxf(0.0, float(desc.get("capacity", 0.0)) - float(desc.get("amount", 0.0))), s_unit)
	if s_space <= EPSILON:
		return result
	var stock_policy := {"unit": s_unit, "substance": str(desc.get("substance", ""))}
	var pack := actor.inventory.backpack_instances()
	for idx in pack.size():
		var src: Dictionary = pack[idx]
		var src_id := str(src.get("instance_id", ""))
		var src_policy := policy(str(src.get("definition_id", "")))
		if not _compatible_policies(src_policy, stock_policy).is_empty():
			continue
		var v_unit := str(src_policy.get("unit", ""))
		var avail := amount(src)
		if avail <= EPSILON:
			continue
		var label_name := InventoryCopies.display_name(src, idx + 1)
		for val in _candidate_portions(avail, v_unit):
			var moved_s := floor_step(minf(convert_units(val, v_unit, s_unit), s_space), s_unit)
			var moved_v := floor_step(convert_units(moved_s, s_unit, v_unit), v_unit)
			if moved_s <= EPSILON or moved_v <= EPSILON or not step_valid(moved_s, s_unit):
				continue
			result.append({"object_id": object_id, "vessel_id": src_id, "amount": val, "label": "Pour %s %s from %s" % [format_amount(val), v_unit, label_name]})
	return result


static func pour_into_room_option(state: Dictionary, object_id: String, actor: Character, option: Dictionary) -> Dictionary:
	if str(option.get("object_id", "")) != object_id:
		return LocalRoomRules.failure("The selected room container changed.")
	return pour_into_room(state, object_id, actor, str(option.get("vessel_id", "")), float(option.get("amount", -1.0)), "clamp")

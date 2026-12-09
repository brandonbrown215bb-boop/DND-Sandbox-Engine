## Inventory
## Manages a character's items and equipment slots.
class_name Inventory
extends RefCounted

## Equipment slot names.
enum Slot {
	WEAPON,
	SHIELD,
	HEAD,
	BODY,
	HANDS,
	FEET,
	RING_1,
	RING_2,
	OFFHAND,
}

## Equipped items: Slot -> item_id (String).
var equipped: Dictionary = {}

## Backpack items: Array of item_id strings.
var backpack: Array[String] = []

## Gold/currency.
var gold: int = 0

## Catalog projections above remain compatible; copies retain individual state.
var copies := InventoryCopies.new()
## S-060 receipt of the latest real spend; transient, not saved.
var last_charge_receipt: Dictionary = {}
## Test-only injection of the declared aftermath roll for the next spend.
var forced_last_charge_roll: int = 0
## Runtime owner link used only to publish actual equipment changes.
var owner_character_ref: WeakRef

## Maximum backpack size.
const MAX_BACKPACK_SIZE := 40

func _publish_equipment_change(definition_id: String, state: String, instance_id: String) -> void:
	var owner_character = owner_character_ref.get_ref() if owner_character_ref != null else null
	if owner_character != null:
		SpellEffects.publish_event(owner_character, {"type": "equipment", "actor_id": SpellEffects.caster_id(owner_character), "equipment": definition_id, "state": state, "instance_id": instance_id})
		if owner_character is Character:
			OwnedFeatureSources.sync(owner_character) # Exact equipped copies own their features.
			if owner_character.class_id not in ["familiar", "created_actor", "created_creature"] and str(DataLoader.get_item(definition_id).get("type", "")) in ["armor", "shield"]: owner_character._recalculate_ac()


func _sync_owned_features() -> void:
	var owner_character = owner_character_ref.get_ref() if owner_character_ref != null else null
	if owner_character is Character: OwnedFeatureSources.sync(owner_character) # Batch 049: attuned copies own their features.


## Add an item to the backpack.
func add_item(item_id: String) -> bool:
	copies.sync(self)
	var item_data := DataLoader.get_item(item_id)
	if item_data.is_empty():
		push_warning("[Inventory] Unknown item, cannot add: %s" % item_id)
		return false
	if backpack.size() >= MAX_BACKPACK_SIZE:
		push_warning("[Inventory] Backpack full, cannot add: %s" % item_id)
		return false
	_add_single_item(item_id)
	return true


## Add a reward bundle whole or not at all, so a full backpack never loses part
## of it. "gold_N" entries pay coins directly (dungeon loot shorthand); unknown
## item IDs are skipped like add_item.
func grant_bundle(entries: Array) -> Dictionary:
	copies.sync(self)
	var items: Array[String] = []
	var gold_paid := 0
	for entry in entries:
		var id := str(entry)
		if id.begins_with("gold_"):
			gold_paid += maxi(0, id.substr(5).to_int())
		elif DataLoader.get_item(id).is_empty():
			push_warning("[Inventory] Unknown reward item skipped: %s" % id)
		else:
			items.append(id)
	if backpack.size() + items.size() > MAX_BACKPACK_SIZE:
		return {"success": false, "needed": items.size(), "free": MAX_BACKPACK_SIZE - backpack.size()}
	for id in items:
		_add_single_item(id)
	gold += gold_paid
	return {"success": true, "items": items, "gold": gold_paid}


func _add_single_item(item_id: String) -> void:
	backpack.append(item_id)
	var record := copies.create(item_id)
	copies.records[record["instance_id"]] = record
	copies.backpack.append(record["instance_id"])


func _pack_content_ids(item_data: Dictionary) -> Array[String]:
	var result: Array[String] = []
	var contents: Variant = item_data.get("pack_contents", [])
	if not contents is Array:
		return result
	for entry in contents:
		if not entry is Dictionary:
			return []
		var child_id := str(entry.get("item_id", ""))
		var quantity := int(entry.get("quantity", 0))
		if child_id.is_empty() or DataLoader.get_item(child_id).is_empty() or quantity < 1 or quantity > MAX_BACKPACK_SIZE:
			return []
		for _index in quantity:
			result.append(child_id)
	return result


func expand_pack_instance(instance_id: String) -> Dictionary:
	copies.sync(self)
	var record: Dictionary = copies.records.get(instance_id, {})
	var item_id := str(record.get("definition_id", ""))
	var pack_contents := _pack_content_ids(DataLoader.get_item(item_id))
	if pack_contents.is_empty():
		return {"success": false, "message": "This item is not an expandable pack."}
	var backpack_index := copies.backpack.find(instance_id)
	if backpack_index < 0:
		return {"success": false, "message": "The pack must be in the backpack."}
	if backpack.size() - 1 + pack_contents.size() > MAX_BACKPACK_SIZE:
		return {"success": false, "message": "There is not enough backpack space to expand this pack."}
	backpack.remove_at(backpack_index)
	copies.backpack.remove_at(backpack_index)
	copies.records.erase(instance_id)
	for child_item_id in pack_contents:
		_add_single_item(child_item_id)
	return {"success": true, "contents_added": pack_contents.size(), "message": "%s expanded into %d supplies." % [DataLoader.get_item(item_id).get("name", item_id), pack_contents.size()]}


## Remove an item from the backpack (first occurrence).
func remove_item(item_id: String) -> bool:
	copies.sync(self)
	var idx := backpack.find(item_id)
	if idx >= 0:
		if bool(copies.records.get(copies.backpack[idx], {}).get("state", {}).get("cursed_attunement", false)):
			return false
		copies.records.erase(copies.backpack[idx])
		copies.backpack.remove_at(idx)
		backpack.remove_at(idx)
		return true
	return false


## Check if the backpack contains a specific item.
func has_item(item_id: String) -> bool:
	return item_id in backpack


## Count how many of a specific item are in the backpack.
func count_item(item_id: String) -> int:
	var count := 0
	for item in backpack:
		if item == item_id:
			count += 1
	return count


## Check for a specific consumed spell component that meets its listed value.
func has_spell_component(item_id: String, minimum_value: int) -> bool:
	if not has_item(item_id):
		return false
	return int(DataLoader.get_item(item_id).get("value", 0)) >= minimum_value


## One spell's Material requirement read from its data (CXM-10).
## - item_ids: the accepted exact item definitions (any one of them)
## - min_worth_gp: minimum worth; compared against an item's
##   `material_worth_gp` when it has one, else its `value` (worth isn't price)
## - consumed: the cast destroys the copy
## - exact: a pouch or focus can't stand in (cost, consumed or authored exact)
## - role: "held" (accessed with a hand) or "worn" (an equipped ring/worn copy)
static func spell_material_requirement(spell_data: Dictionary) -> Dictionary:
	var item_ids: Array = []
	for item_id in spell_data.get("material_component_item_ids", []):
		if not str(item_id).is_empty() and str(item_id) not in item_ids: item_ids.append(str(item_id))
	var primary := str(spell_data.get("material_component_item_id", spell_data.get("consumed_material_item_id", "")))
	if not primary.is_empty() and primary not in item_ids: item_ids.push_front(primary)
	var sensor_focus := str(spell_data.get("_remote_sensor_focus", ""))
	if sensor_focus in item_ids: item_ids = [sensor_focus]
	var consumed := bool(spell_data.get("material_component_consumed", false))
	var min_worth := float(spell_data.get("material_component_cost", 0))
	var role := str(spell_data.get("material_component_role", "held"))
	var exact := consumed or min_worth > 0.0 or bool(spell_data.get("material_component_exact", false)) or role == "worn"
	return {"item_ids": item_ids, "min_worth_gp": min_worth, "consumed": consumed, "exact": exact, "role": role}


## Whether a component pouch or a permitted focus may replace this spell's
## Material component: only when it is neither priced, consumed nor exact.
static func material_is_substitutable(spell_data: Dictionary) -> bool:
	return not bool(spell_material_requirement(spell_data)["exact"])


static func material_worth_gp(item: Dictionary) -> float:
	return float(item.get("material_worth_gp", item.get("value", 0)))


## Return the owned copy that can satisfy a priced, consumed or exact Material
## component. Matching by copy lets the cast consume the right item later.
## A worn-role material must be an equipped (worn) copy, never a carried one.
func required_spell_component_instance(spell_data: Dictionary) -> String:
	var requirement := spell_material_requirement(spell_data)
	if not bool(requirement["exact"]) or requirement["item_ids"].is_empty():
		return ""
	copies.sync(self)
	var pool: Array = []
	if str(requirement["role"]) == "worn":
		for slot in [Slot.RING_1, Slot.RING_2, Slot.HEAD, Slot.BODY]:
			if not str(copies.equipped.get(slot, "")).is_empty(): pool.append(copies.equipped[slot])
	else:
		pool = copies.backpack
	for instance_id in pool:
		var item_id := str(copies.records.get(instance_id, {}).get("definition_id", ""))
		if item_id in requirement["item_ids"] and material_worth_gp(DataLoader.get_item(item_id)) >= float(requirement["min_worth_gp"]):
			return str(instance_id)
	return ""


## The item definition a cast will name and consume: the matched copy's
## definition, else the spell's first listed item.
func required_spell_component_item_id(spell_data: Dictionary, instance_id: String = "") -> String:
	if not instance_id.is_empty():
		var definition := str(copies.records.get(instance_id, {}).get("definition_id", ""))
		if not definition.is_empty(): return definition
	var item_ids: Array = spell_material_requirement(spell_data)["item_ids"]
	return "" if item_ids.is_empty() else str(item_ids[0])


## A carried or equipped component pouch, or a focus whose item data declares
## a `spellcasting_focus_kind` the class accepts. A weapon focus (a focus
## Quarterstaff) counts only while held; see held_spellcasting_focus.
## True when the character carries the item or another form of it (a Holy Symbol
## may be an Amulet, Emblem or Reliquary): the same non-empty focus kind.
func has_focus_form(item_id: String) -> bool:
	if has_item(item_id): return true
	var kind := str(DataLoader.get_item(item_id).get("spellcasting_focus_kind", ""))
	if kind.is_empty(): return false
	var item_ids: Array = backpack.duplicate()
	item_ids.append_array(equipped.values())
	return item_ids.any(func(id): return str(DataLoader.get_item(str(id)).get("spellcasting_focus_kind", "")) == kind)


func has_spellcasting_focus(class_id: String) -> bool:
	var item_ids: Array = backpack.duplicate()
	item_ids.append_array(equipped.values())
	for item_id in item_ids:
		if str(DataLoader.get_item(str(item_id)).get("type", "")) == "weapon" and str(item_id) not in equipped.values():
			continue
		if _is_compatible_spellcasting_focus(str(item_id), class_id):
			return true
	return false


func _is_compatible_spellcasting_focus(item_id: String, class_id: String) -> bool:
	if item_id.is_empty():
		return false
	var item := DataLoader.get_item(item_id)
	if bool(item.get("component_pouch", false)):
		return true
	var kind := str(item.get("spellcasting_focus_kind", ""))
	var kinds: Variant = DataLoader.get_character_class(class_id).get("spellcasting_focus_kinds", [])
	return not kind.is_empty() and kinds is Array and kind in kinds


## Return the equipped (held) weapon-slot item whose data declares a
## `spellcasting_focus_kind` that the class's `spellcasting_focus_kinds` list
## accepts. Carried or stowed copies are not held and never count here.
func held_spellcasting_focus(class_id: String) -> String:
	var kinds: Variant = DataLoader.get_character_class(class_id).get("spellcasting_focus_kinds", [])
	if not kinds is Array or kinds.is_empty():
		return ""
	for slot in [Slot.WEAPON, Slot.OFFHAND]:
		var item_id := str(equipped.get(slot, ""))
		if item_id.is_empty():
			continue
		var kind := str(DataLoader.get_item(item_id).get("spellcasting_focus_kind", ""))
		if not kind.is_empty() and kind in kinds:
			return item_id
	return ""


## Spell components and a spellcasting focus or pouch need one usable hand.
## Equipped weapons and a shield occupy their normal hands; a two-handed
## weapon occupies both. The cast can be attempted only when a hand is free.
func available_spellcasting_hands() -> int:
	var occupied := 0
	var weapon_id := str(equipped.get(Slot.WEAPON, ""))
	if not weapon_id.is_empty():
		occupied += 2 if "two_handed" in DataLoader.get_item(weapon_id).get("properties", []) else 1
	if not str(equipped.get(Slot.SHIELD, "")).is_empty():
		occupied += 1
	if not str(equipped.get(Slot.OFFHAND, "")).is_empty():
		occupied += 1
	var hand_item := str(equipped.get(Slot.HANDS, ""))
	if not hand_item.is_empty() and str(DataLoader.get_item(hand_item).get("type", "")) in ItemTypeRules.HELD_TYPES:
		occupied += 1
	return maxi(0, 2 - occupied)


## Context-matched tool bonuses apply to checks while the copy is carried.
## Equal bonuses do not stack; the best matching tool is used.
func skill_tool_bonus(skill: String, context: String) -> int:
	if skill.is_empty() or context.is_empty():
		return 0
	var best_bonus := 0
	var item_ids: Array = backpack.duplicate()
	item_ids.append_array(equipped.values())
	for item_id in item_ids:
		for effect in DataLoader.get_item(str(item_id)).get("effects", []):
			if not effect is Dictionary or str(effect.get("type", "")) != "skill_bonus":
				continue
			if str(effect.get("skill", "")).to_lower() != skill.to_lower() or str(effect.get("context", "")) != context:
				continue
			best_bonus = maxi(best_bonus, int(effect.get("bonus", 0)))
	return best_bonus


## Resolve one task-specific tool benefit from an exact carried tool copy.
## Check context can select an authored match, but never supplies its own bonus.
func skill_check_context_bonus(ability: String, skill: String, check_context: Dictionary) -> Dictionary:
	var empty := {
		"bonus": 0,
		"tool_item_id": "",
		"tool_instance_id": "",
		"tool_location": {},
		"tool_effect_id": "",
		"origin_event_id": str(check_context.get("origin_event_id", "")),
		"origin_check_id": str(check_context.get("origin_check_id", "")),
	}
	var task_id := str(check_context.get("task_id", ""))
	var purpose_id := str(check_context.get("purpose_id", ""))
	var required_tool_id := str(check_context.get("required_tool_id", ""))
	var origin_event_id := str(check_context.get("origin_event_id", ""))
	var origin_check_id := str(check_context.get("origin_check_id", ""))
	if ability.is_empty() or skill.is_empty() or task_id.is_empty() or purpose_id.is_empty() or required_tool_id.is_empty() or origin_event_id.is_empty() or origin_check_id.is_empty():
		return empty
	copies.sync(self)
	var best := empty.duplicate(true)
	for instance_id in copies.backpack + copies.equipped.values():
		var item_instance: Dictionary = copies.records.get(instance_id, {})
		var item_id := str(item_instance.get("definition_id", ""))
		if item_id != required_tool_id:
			continue
		var item := DataLoader.get_item(item_id)
		if str(item.get("type", "")) != "tool":
			continue
		for effect_value in item.get("effects", []):
			if not effect_value is Dictionary or str(effect_value.get("type", "")) != "skill_check_context_bonus":
				continue
			var effect: Dictionary = effect_value
			if str(effect.get("ability", "")).to_upper() != ability.to_upper() or str(effect.get("skill", "")).to_lower() != skill.to_lower():
				continue
			if str(effect.get("task_id", "")) != task_id or str(effect.get("purpose_id", "")) != purpose_id or str(effect.get("required_tool_id", "")) != item_id:
				continue
			if str(effect.get("source_event_id", "")) != origin_event_id or str(effect.get("source_check_id", "")) != origin_check_id:
				continue
			var candidate := {
				"bonus": int(effect.get("bonus", 0)),
				"tool_item_id": item_id,
				"tool_instance_id": str(instance_id),
				"tool_location": _context_tool_location(str(instance_id)),
				"tool_effect_id": str(effect.get("id", "")),
				"origin_event_id": origin_event_id,
				"origin_check_id": origin_check_id,
			}
			if int(candidate["bonus"]) > int(best["bonus"]) or (int(candidate["bonus"]) == int(best["bonus"]) and str(candidate["tool_instance_id"]) < str(best["tool_instance_id"])):
				best = candidate
	return best


func _context_tool_location(instance_id: String) -> Dictionary:
	var backpack_index := copies.backpack.find(instance_id)
	if backpack_index >= 0:
		return {"kind": "backpack", "index": backpack_index}
	for slot in copies.equipped:
		if str(copies.equipped[slot]) == instance_id:
			return {"kind": "equipped", "slot": int(slot)}
	return {}


## Check Material requirements and hand use without spending or consuming items.
func has_required_spell_component(spell_data: Dictionary, class_id: String = "") -> bool:
	var components: Array = spell_data.get("components", [])
	var ignore_material := bool(spell_data.get("_ignore_material_components", false))
	var has_material := "M" in components and not ignore_material
	var has_somatic := "S" in components
	if has_material and not SharedSpell.weapon_attack_effect(spell_data).is_empty():
		# The equipped weapon is this spell's Material component; its hand also
		# performs the Somatic component. Proficiency is checked by cast validation.
		var weapon := DataLoader.get_item(get_weapon())
		return str(weapon.get("type", "")) == "weapon" and int(weapon.get("value", 0)) > 0
	var requirement := spell_material_requirement(spell_data)
	var exact_material := has_material and bool(requirement["exact"])
	if (has_material or has_somatic) and not exact_material and not held_spellcasting_focus(class_id).is_empty():
		# A held focus replaces unpriced, unconsumed Material components, and that
		# hand can also perform their Somatic component. This project's existing
		# focus-hand policy also permits Somatic-only casts; that extra permission
		# is a house ruling, not the Material rule's same-hand clause.
		# Priced or consumed materials retain exact-copy and free-hand requirements.
		return true
	# A worn material (Warding Bond's ring) is not handled, so only Somatic
	# then needs the free hand.
	var worn_material := exact_material and str(requirement["role"]) == "worn"
	var needs_hand := (has_material and not worn_material) or has_somatic
	if needs_hand and available_spellcasting_hands() < 1:
		return false
	if exact_material:
		return not required_spell_component_instance(spell_data).is_empty()
	if has_material and not has_spellcasting_focus(class_id):
		return false
	return true


## Consume a mechanics-backed consumable on a character. Unsupported imported
## records stay in the backpack but cannot mutate gameplay state.
func consume(item_id: String, target: Character) -> Dictionary:
	if target == null or not has_item(item_id):
		return {"success": false, "message": "Item is not available to use."}
	var item_data := DataLoader.get_item(item_id)
	if str(item_data.get("type", "")) != "consumable":
		return {"success": false, "message": "That item cannot be consumed."}
	var effects: Array = item_data.get("effects", [])
	if effects.is_empty():
		return {"success": false, "message": "%s has no implemented effect yet." % item_data.get("name", item_id)}
	for effect in effects:
		if not EventResolver.is_effect_supported(str(effect.get("type", ""))):
			return {"success": false, "message": "%s has an unsupported effect." % item_data.get("name", item_id)}
	if target.is_dead(): return {"success": false, "message": "Ordinary consumables cannot revive a dead party member."}
	var results := EventResolver.apply_effects(target, effects)
	if results.is_empty():
		return {"success": false, "message": "%s had no effect." % item_data.get("name", item_id)}
	remove_item(item_id)
	return {"success": true, "item_id": item_id, "results": results, "message": "%s used." % item_data.get("name", item_id)}


## Return whether an item is valid for a slot and owned by this inventory.
## Starting equipment may use the explicit allow_unowned path during character
## creation; normal gameplay must equip items from the backpack.
func can_equip(slot: Slot, item_id: String, allow_unowned: bool = false) -> bool:
	var item_data := DataLoader.get_item(item_id)
	if item_data.is_empty():
		return false
	var item_type := str(item_data.get("type", ""))
	var valid_slot := -1
	match item_type:
		"weapon": valid_slot = slot if slot in [Slot.WEAPON, Slot.OFFHAND] else -1
		"shield": valid_slot = Slot.SHIELD
		"armor": valid_slot = Slot.BODY
		"helmet": valid_slot = Slot.HEAD
		"ring": valid_slot = slot if slot in [Slot.RING_1, Slot.RING_2] else -1
		"wand": valid_slot = Slot.HANDS
		"staff", "rod": valid_slot = Slot.HANDS # Batch 048: held like a wand.
		"wondrous": valid_slot = ItemTypeRules.worn_slot(item_data) # Batch 048: only a declared worn place.
	if valid_slot != slot:
		return false
	var equipped_copy := str(copies.equipped.get(slot, ""))
	if bool(copies.records.get(equipped_copy, {}).get("state", {}).get("cursed_attunement", false)) and not CurseRules.removal_allowed(copies.records.get(equipped_copy, {})):
		return false
	if slot == Slot.OFFHAND:
		if "light" not in item_data.get("properties", []) or is_slot_equipped(Slot.SHIELD) or "light" not in DataLoader.get_item(get_weapon()).get("properties", []):
			return false
	if item_type == "weapon" and "two_handed" in item_data.get("properties", []) and (is_slot_equipped(Slot.SHIELD) or is_slot_equipped(Slot.OFFHAND)):
		return false
	if slot == Slot.WEAPON and is_slot_equipped(Slot.OFFHAND) and "light" not in item_data.get("properties", []):
		return false
	if slot == Slot.SHIELD and is_slot_equipped(Slot.OFFHAND):
		return false
	if slot == Slot.SHIELD and "two_handed" in DataLoader.get_item(get_weapon()).get("properties", []):
		return false
	return allow_unowned or item_id in backpack or equipped.get(slot, "") == item_id


## Equip an item to a compatible slot. Returns the previously equipped item (or
## empty string) and leaves state unchanged when validation fails.
func equip(slot: Slot, item_id: String, allow_unowned: bool = false) -> String:
	copies.sync(self)
	var wearer = owner_character_ref.get_ref() if owner_character_ref != null else null
	if wearer != null and not ActorProjectionRules.equip_error(wearer).is_empty(): return ""
	if not can_equip(slot, item_id, allow_unowned):
		return ""
	var previous := str(equipped.get(slot, ""))
	if previous == item_id: return ""
	var index := backpack.find(item_id)
	if index >= 0:
		if not equip_instance(slot, copies.backpack[index]): return ""
	elif allow_unowned:
		var record := copies.create(item_id)
		var old_id := str(copies.equipped.get(slot, ""))
		if not old_id.is_empty():
			backpack.append(previous)
			copies.backpack.append(old_id)
		copies.records[record["instance_id"]] = record
		copies.equipped[slot] = record["instance_id"]
		equipped[slot] = item_id
		_publish_equipment_change(item_id, "equipped", str(record["instance_id"]))
	return previous


## Unequip an item from a slot, moving it to the backpack.
func unequip(slot: Slot) -> String:
	copies.sync(self)
	var item_id: String = equipped.get(slot, "")
	if not item_id.is_empty():
		var instance_id := str(copies.equipped.get(slot, ""))
		if bool(copies.records.get(instance_id, {}).get("state", {}).get("cursed_attunement", false)) and not CurseRules.removal_allowed(copies.records.get(instance_id, {})):
			push_warning("[Inventory] A cursed attuned item cannot be removed before its curse is broken.")
			return ""
		if backpack.size() >= MAX_BACKPACK_SIZE:
			push_warning("[Inventory] Backpack full, cannot unequip: %s" % item_id)
			return ""
		equipped.erase(slot)
		backpack.append(item_id)
		_publish_equipment_change(item_id, "unequipped", instance_id)
		copies.sync(self) # Batch 049: this path moves only the slot arrays; settle the ledger, then the owned features.
		_sync_owned_features()
	return item_id


## Get the item equipped in a slot (empty string if nothing).
func get_equipped(slot: Slot) -> String:
	return equipped.get(slot, "")


## Check if a slot has an item equipped.
func is_slot_equipped(slot: Slot) -> bool:
	return slot in equipped and not equipped[slot].is_empty()


## Get the weapon item ID (shortcut).
func get_weapon() -> String:
	return get_equipped(Slot.WEAPON)


## The equipped copy (main or off hand) of this weapon definition; "" if none.
func attacking_copy_id(weapon_id: String) -> String:
	copies.sync(self)
	for slot in [Slot.WEAPON, Slot.OFFHAND]:
		var copy_id := str(copies.equipped.get(slot, ""))
		if not copy_id.is_empty() and str(copies.records.get(copy_id, {}).get("definition_id", "")) == weapon_id: return copy_id
	return ""


## Get the armor item ID (body slot, shortcut).
func get_armor() -> String:
	return get_equipped(Slot.BODY)


## Get all equipped item IDs as an array.
func get_all_equipped() -> Array[String]:
	var items: Array[String] = []
	for slot in equipped:
		if not equipped[slot].is_empty():
			items.append(equipped[slot])
	return items


## Calculate total AC bonus from equipped armor/shield.
## Requires access to DataLoader for item stats.
func calculate_ac_bonus() -> int:
	var bonus := 0
	for slot in equipped:
		var item_id: String = equipped[slot]
		if item_id.is_empty():
			continue
		var item_data: Dictionary = DataLoader.get_item(item_id)
		bonus += int(item_data.get("ac_bonus", 0))
	return bonus


func attune_instance(instance_id: String, character_id: String) -> Dictionary:
	copies.sync(self)
	var record: Dictionary = copies.records.get(instance_id, {})
	if record.is_empty() or (instance_id not in copies.backpack and instance_id not in copies.equipped.values()):
		return {"success": false, "message": "That item is not in this character's inventory."}
	var item := DataLoader.get_item(str(record.get("definition_id", "")))
	if not bool(item.get("requires_attunement", false)):
		return {"success": false, "message": "This item does not require attunement."}
	var wearer: Variant = owner_character_ref.get_ref() if owner_character_ref != null else null
	var prerequisite_error := _attunement_prerequisite_error(item, wearer)
	if not prerequisite_error.is_empty():
		return {"success": false, "message": prerequisite_error}
	var state: Dictionary = record.get("state", {})
	if bool(state.get("degraded", false)) and state.get("magical", null) == false: # Review 072: a copy whose last charge ended all its magic is no longer a magic item.
		return {"success": false, "message": "That copy has lost its magic."}
	var current_owner := str(state.get("attuned_to", ""))
	if current_owner == character_id:
		return {"success": false, "message": "This copy is already attuned to this character."}
	if not current_owner.is_empty():
		return {"success": false, "message": "This copy is attuned to someone else."}
	var attuned_count := 0
	for owned_record in copies.records.values() + ContainerRules.contained_records(self):
		if str(owned_record.get("state", {}).get("attuned_to", "")) == character_id:
			attuned_count += 1
			if str(owned_record.get("definition_id", "")) == str(record.get("definition_id", "")) and str(record.get("definition_id", "")) == "ring_of_protection":
				return {"success": false, "message": "A character can be attuned to only one Ring of Protection at a time."}
	var lingering := CurseRules.attune_error(owner_character_ref.get_ref() if owner_character_ref != null else null)
	if not lingering.is_empty():
		return {"success": false, "message": lingering}
	if attuned_count >= 3:
		return {"success": false, "message": "A character can be attuned to no more than three items."}
	state["attuned_to"] = character_id
	if bool(item.get("cursed", false)):
		state["cursed_attunement"] = true
	record["state"] = state
	copies.records[instance_id] = record
	_sync_owned_features()
	return {"success": true, "message": "Attunement takes 1 hour. %s is attuned." % item.get("name", "The item"), "seconds": 3600}


static func _attunement_prerequisite_error(item: Dictionary, wearer: Variant) -> String:
	var requirement: Variant = item.get("attunement_prerequisite", {})
	if not requirement is Dictionary or requirement.is_empty():
		return ""
	if wearer == null or not wearer is Character:
		return "The item's attunement prerequisite can't be checked for this wearer."
	var class_levels: Dictionary = wearer.class_levels if wearer.class_levels is Dictionary and not wearer.class_levels.is_empty() else {wearer.class_id: 1}
	var any_classes: Array = requirement.get("classes_any", [])
	if not any_classes.is_empty() and not any_classes.any(func(class_id): return int(class_levels.get(str(class_id), 0)) > 0):
		var names: Array[String] = []
		for class_id in any_classes:
			var name := str(DataLoader.get_character_class(str(class_id)).get("name", str(class_id).capitalize()))
			if name not in names: names.append(name)
		var choices := " or ".join(names) if names.size() < 2 else "%s, or %s" % [", ".join(names.slice(0, names.size() - 1)), names[-1]]
		return "This item requires a %s to attune it." % choices if names.size() == 1 else "This item requires one of these classes: %s." % choices
	if bool(requirement.get("spellcaster", false)) and str(wearer.get_spellcasting_feature_id()).is_empty() and SpellRepertoireRules.sources(wearer).is_empty():
		return "This item can be attuned to only by a spellcaster."
	return ""


func unattune_instance(instance_id: String, character_id: String, break_curse: bool = false) -> Dictionary:
	copies.sync(self)
	var record: Dictionary = copies.records.get(instance_id, {})
	if record.is_empty() or str(record.get("state", {}).get("attuned_to", "")) != character_id:
		return {"success": false, "message": "This item is not attuned to this character."}
	var state: Dictionary = record.get("state", {})
	if bool(state.get("cursed_attunement", false)) and not break_curse:
		return {"success": false, "message": "The curse prevents voluntary unattunement. Remove Curse can break this attunement."}
	state.erase("attuned_to")
	state.erase("cursed_attunement")
	record["state"] = state
	copies.records[instance_id] = record
	_sync_owned_features()
	return {"success": true, "message": "The item is no longer attuned."}


func break_cursed_item_attunements(character_id: String) -> int:
	copies.sync(self)
	var broken := 0
	for instance_id in copies.records.keys():
		var record: Dictionary = copies.records[instance_id]
		var state: Dictionary = record.get("state", {})
		if str(state.get("attuned_to", "")) != character_id or not bool(state.get("cursed_attunement", false)):
			continue
		# S-202: a declared curse breaks only through CurseRules' exact requirements.
		if not CurseRules.policy(str(record.get("definition_id", ""))).is_empty():
			continue
		state.erase("attuned_to")
		state.erase("cursed_attunement")
		record["state"] = state
		copies.records[instance_id] = record
		broken += 1
	if broken > 0: _sync_owned_features()
	return broken


func has_equipped_attuned_item(definition_id: String, character_id: String) -> bool:
	copies.sync(self)
	for instance_id in copies.equipped.values():
		var record: Dictionary = copies.records.get(instance_id, {})
		var holder = owner_character_ref.get_ref() if owner_character_ref != null else null
		if holder != null and ActorProjectionRules.merged(holder, str(instance_id)): continue
		if holder != null and not MagicPropertyRules.active(holder, str(instance_id), "item_effects"): continue # Review 044 R2.
		if str(record.get("definition_id", "")) == definition_id and str(record.get("state", {}).get("attuned_to", "")) == character_id:
			return true
	return false


func magic_item_saving_bonus(character_id: String) -> int:
	return 1 if has_equipped_attuned_item("ring_of_protection", character_id) else 0


func magic_item_aura_instances() -> Array[Dictionary]:
	copies.sync(self)
	var result: Array[Dictionary] = []
	for instance_id in copies.backpack + copies.equipped.values():
		var record: Dictionary = copies.records.get(instance_id, {})
		var item := DataLoader.get_item(str(record.get("definition_id", "")))
		if bool(item.get("magical", false)) or item.has("rarity"):
			result.append({"instance_id": str(instance_id), "item_id": str(record.get("definition_id", "")), "name": str(item.get("name", "Magic item"))})
	return result


func recover_daily_charges() -> void:
	copies.sync(self)
	for instance_id in copies.records.keys():
		var record: Dictionary = copies.records[instance_id]
		var item: Dictionary = DataLoader.get_item(str(record.get("definition_id", "")))
		var recovery: Dictionary = item.get("charge_recovery", {})
		if str(recovery.get("cadence", "")) != "dawn":
			continue
		var state: Dictionary = record.get("state", {})
		if bool(state.get("degraded", false)):
			continue
		var maximum := int(item.get("maximum_charges", 0))
		var amount := Dice.parse_dice_string(str(recovery.expression)) if recovery.has("expression") else Dice.roll(int(recovery.get("maximum", 0)) - int(recovery.get("minimum", 0)) + 1) + int(recovery.get("minimum", 0)) - 1
		state["charges"] = mini(maximum, int(state.get("charges", 0)) + amount)
		record["state"] = state
		copies.records[instance_id] = record


## Add a list of starting equipment items.
func add_starting_equipment(item_ids: Array) -> void:
	for item_id in item_ids:
		# Try to auto-equip weapons and armor
		var item_data: Dictionary = DataLoader.get_item(item_id)
		var item_type: String = item_data.get("type", "")
		var auto_equipped := false

		match item_type:
			"weapon":
				if not is_slot_equipped(Slot.WEAPON):
					if "two_handed" in item_data.get("properties", []) and is_slot_equipped(Slot.SHIELD):
						unequip(Slot.SHIELD)
					if can_equip(Slot.WEAPON, item_id, true):
						equip(Slot.WEAPON, item_id, true)
						auto_equipped = true
			"shield":
				if not is_slot_equipped(Slot.SHIELD) and can_equip(Slot.SHIELD, item_id, true):
					equip(Slot.SHIELD, item_id, true)
					auto_equipped = true
			"armor":
				if not is_slot_equipped(Slot.BODY):
					equip(Slot.BODY, item_id, true)
					auto_equipped = true
			"helmet":
				if not is_slot_equipped(Slot.HEAD):
					equip(Slot.HEAD, item_id, true)
					auto_equipped = true

		if not auto_equipped:
			add_item(item_id)
	_stow_typed_starting_items()


## Starting items go into a carried compartment that names their item type
## (a Quiver's Arrows), so a kit's ammunition doesn't fill the backpack.
## Untyped compartments (a Backpack's main space) are left for the player.
func _stow_typed_starting_items() -> void:
	for host in backpack_instances():
		var comps := ContainerRules.compartments(str(host.definition_id))
		for compartment_id in comps:
			if not comps[compartment_id].has("item_types"):
				continue
			for child in backpack_instances():
				if ContainerRules.put_error(self, str(host.instance_id), str(child.instance_id), compartment_id).is_empty():
					ContainerRules.put(self, str(host.instance_id), str(child.instance_id), compartment_id)


## Serialize to dictionary.
func to_dict() -> Dictionary:
	var equipped_dict := {}
	for slot in equipped:
		equipped_dict[Slot.keys()[slot]] = equipped[slot]

	return {
		"equipped": equipped_dict,
		"backpack": backpack.duplicate(),
		"gold": gold,
		"copies": copies.serialize(self),
	}


## Deserialize from dictionary.
func from_dict(data: Dictionary) -> void:
	var copy_error := InventoryCopies.saved_error(data)
	if not copy_error.is_empty():
		push_error(copy_error)
		return
	backpack.clear()
	equipped.clear()

	var equipped_data: Dictionary = data.get("equipped", {})
	for slot_name in equipped_data:
		var slot_idx := Slot.keys().find(slot_name)
		if slot_idx >= 0:
			equipped[slot_idx] = equipped_data[slot_name]

	var bp: Array = data.get("backpack", [])
	for item_id in bp:
		backpack.append(str(item_id))

	gold = int(data.get("gold", 0))
	copies.restore(self, data.get("copies", {}))


func backpack_instances() -> Array[Dictionary]:
	copies.sync(self)
	var result: Array[Dictionary] = []
	for id in copies.backpack: result.append(copies.records[id].duplicate(true))
	return result


func owned_instances() -> Array[Dictionary]:
	copies.sync(self)
	var result: Array[Dictionary] = []
	for id in copies.backpack + copies.equipped.values():
		if copies.records.has(id):
			result.append(copies.records[id].duplicate(true))
	return result


func get_instance(id: String) -> Dictionary:
	copies.sync(self)
	return copies.records.get(id, {}).duplicate(true)


## Data-driven `activation` of the exact copy held in HANDS: the definition's
## activation block plus `name`, `charges` (what the copy has now) and
## `slot_level_for` base. Returns {} unless the copy is held and the block
## names a loaded spell with a sane charge range.
func held_activation(instance_id: String) -> Dictionary:
	if instance_id.is_empty() or equipped_instance_id(Slot.HANDS) != instance_id: return {}
	var record := get_instance(instance_id)
	var definition := DataLoader.get_item(str(record.get("definition_id", "")))
	var block: Variant = definition.get("activation", {})
	if not block is Dictionary or block.is_empty(): return {}
	var spell := DataLoader.get_spell(str(block.get("spell_id", "")))
	var minimum := int(block.get("minimum_charges", 1))
	var maximum := int(block.get("maximum_charges", minimum))
	if spell.is_empty() or minimum < 1 or maximum < minimum: return {}
	var result: Dictionary = block.duplicate(true)
	result["name"] = str(definition.get("name", record.get("definition_id", "")))
	result["action_cost"] = str(block.get("action_cost", "magic_action"))
	result["minimum_charges"] = minimum
	result["maximum_charges"] = maximum
	result["charges"] = int(record.get("state", {}).get("charges", 0))
	result["spell_level"] = int(spell.get("level", 0))
	return result


## Slot level an activation casts at: the spell's level, one higher per charge
## above the minimum.
static func activation_slot_level(activation: Dictionary, charges: int) -> int:
	return int(activation.get("spell_level", 0)) + charges - int(activation.get("minimum_charges", 1))


func update_instance(record: Dictionary) -> bool:
	copies.sync(self)
	var instance_id := str(record.get("instance_id", ""))
	var current: Dictionary = copies.records.get(instance_id, {})
	if current.is_empty() or not record.get("state") is Dictionary or str(current.get("definition_id", "")) != str(record.get("definition_id", "")):
		return false
	copies.records[instance_id] = record.duplicate(true)
	return true


## Spend charges from one exact owned magic-item copy.
func spend_instance_charges(instance_id: String, amount: int, defer_aftermath := false) -> bool:
	copies.sync(self)
	if amount <= 0 or instance_id not in copies.backpack and instance_id not in copies.equipped.values():
		return false
	var record: Dictionary = copies.records.get(instance_id, {})
	var state: Dictionary = record.get("state", {}).duplicate(true)
	if record.is_empty() or int(state.get("charges", 0)) < amount:
		return false
	var charges_before := int(state["charges"])
	state["charges"] = charges_before - amount
	record["state"] = state
	copies.records[instance_id] = record
	if not defer_aftermath: finish_instance_charge_spend(instance_id, charges_before, int(state["charges"]))
	return true


func finish_instance_charge_spend(instance_id: String, charges_before: int, charges_after: int) -> void:
	last_charge_receipt = LastChargeRules.settle(self, instance_id, charges_before, charges_after, forced_last_charge_roll)
	forced_last_charge_roll = 0


## S-162: the removal causes an exact copy can leave its holder by. Source data
## (exclusive_bond loss_causes) decides which of them dispose linked mates.
const REMOVAL_CAUSES := ["give", "stow", "drop", "sale", "destruction", "projection"]

## S-162: the one shared exact-copy removal. Every give, stow, drop, sale,
## destruction and projection path passes its cause here; an unknown cause or
## a copy that is not removable refuses with {} and changes nothing.
func remove_exact(instance_id: String, cause: String) -> Dictionary:
	if cause not in REMOVAL_CAUSES: return {}
	if cause == "destruction": return destroy_instance(instance_id)
	return take_instance(instance_id, cause)

## Destroy one exact item copy, whether it is carried or equipped.
func destroy_instance(instance_id: String) -> Dictionary:
	copies.sync(self)
	if not copies.records.has(instance_id):
		return {}
	var record: Dictionary = copies.records[instance_id].duplicate(true)
	var slot_to_clear := -1
	for slot in copies.equipped:
		if str(copies.equipped[slot]) == instance_id:
			slot_to_clear = int(slot)
			break
	if slot_to_clear >= 0:
		copies.equipped.erase(slot_to_clear)
		equipped.erase(slot_to_clear)
		_publish_equipment_change(str(record.get("definition_id", "")), "destroyed", instance_id)
	else:
		var index := copies.backpack.find(instance_id)
		if index >= 0:
			copies.backpack.remove_at(index)
			backpack.remove_at(index)
	copies.records.erase(instance_id)
	# Review 043 R3: an ordinary container's destruction spills its exact contents to the holder.
	if record.get("state", {}).get("contents") is Dictionary:
		var left := {}
		for key in record.state.contents:
			for child in record.state.contents[key]:
				if not receive_instance(child): left[key] = left.get(key, []) + [child]
		if left.is_empty(): record.state.erase("contents")
		else: record.state["contents"] = left
	WorkRules.on_removed(record)
	CurseRules.on_removed(owner_character_ref.get_ref() if owner_character_ref != null else null, record)
	BondRules.on_copy_removed(owner_character_ref.get_ref() if owner_character_ref != null else null, [instance_id], "destruction")
	return record


func equipped_instance_id(slot: Slot) -> String:
	copies.sync(self)
	return str(copies.equipped.get(slot, ""))


## Remove an equipped copy from this inventory while preserving its saved state.
func drop_equipped_instance(slot: Slot) -> Dictionary:
	var removed := drop_equipped_instances([slot])
	return removed[0] if not removed.is_empty() else {}


## Validate and detach the whole batch before removal hooks can destroy linked gear.
func drop_equipped_instances(slots: Array, backpack_ids: Array = []) -> Array[Dictionary]:
	copies.sync(self)
	var removed: Array[Dictionary] = []
	var selected := {}
	var owner = owner_character_ref.get_ref() if owner_character_ref != null else null
	for slot in slots:
		var id := str(copies.equipped.get(slot, ""))
		if id.is_empty() or selected.has(id): return []
		selected[id] = true
	for id in backpack_ids:
		if id not in copies.backpack or selected.has(id): return []
		selected[id] = true
	for id in selected:
		var record: Dictionary = copies.records.get(id, {})
		if record.is_empty() or (CurseRules.is_cursed(record) and not CurseRules.removal_allowed(record)): return []
	for id in selected:
		OwnedFeatureSources.stamp_copy(owner, copies.records[id])
		var record: Dictionary = copies.records[id].duplicate(true)
		WorkRules.on_removed(record)
		removed.append(record)
	for slot in slots:
		copies.equipped.erase(slot)
		equipped.erase(slot)
	for index in range(copies.backpack.size() - 1, -1, -1):
		if copies.backpack[index] in backpack_ids:
			copies.backpack.remove_at(index)
			backpack.remove_at(index)
	for id in selected: copies.records.erase(id)
	for record in removed:
		_publish_equipment_change(str(record.definition_id), "dropped", str(record.instance_id))
		CurseRules.on_removed(owner, record)
	BondRules.on_copy_removed(owner, removed.map(func(r): return str(r.instance_id)), "drop")
	return removed


func receive_instance(record: Dictionary) -> bool:
	copies.sync(self)
	var id := str(record.get("instance_id", ""))
	var definition := str(record.get("definition_id", ""))
	if id.is_empty() or copies.records.has(id) or DataLoader.get_item(definition).is_empty() or not record.get("state") is Dictionary or backpack.size() >= MAX_BACKPACK_SIZE:
		return false
	copies.records[id] = record.duplicate(true)
	InventoryCopies.restore_legacy_charges(copies.records[id])
	copies.backpack.append(id)
	backpack.append(definition)
	return true


## `cause` is empty only for moves that keep the copy (attach); consumption passes "destruction" (S-162 review).
func take_instance(id: String, cause := "") -> Dictionary:
	copies.sync(self)
	var index := copies.backpack.find(id)
	if index < 0: return {}
	if bool(copies.records.get(id, {}).get("state", {}).get("cursed_attunement", false)):
		return {}
	var record: Dictionary = copies.records[id].duplicate(true)
	WorkRules.on_removed(record)
	backpack.remove_at(index)
	copies.backpack.remove_at(index)
	copies.records.erase(id)
	BondRules.on_copy_removed(owner_character_ref.get_ref() if owner_character_ref != null else null, [id], cause)
	return record


func transfer_instance(id: String, destination: Inventory) -> bool:
	if destination == null or destination == self: return false
	copies.sync(self)
	if bool(copies.records.get(id, {}).get("state", {}).get("cursed_attunement", false)):
		return false
	if id not in copies.backpack or destination.backpack.size() >= MAX_BACKPACK_SIZE or destination.get_instance(id) != {}: return false
	var record: Dictionary = copies.records[id].duplicate(true)
	WorkRules.on_removed(record)
	if not destination.receive_instance(record): return false
	remove_exact(id, "give")
	return true


func equip_instance(slot: Slot, id: String) -> bool:
	copies.sync(self)
	if id not in copies.backpack: return false
	var wearer = owner_character_ref.get_ref() if owner_character_ref != null else null
	if wearer != null and not ActorProjectionRules.equip_error(wearer).is_empty(): return false
	var definition := str(copies.records[id]["definition_id"])
	if not can_equip(slot, definition): return false
	var previous := str(copies.equipped.get(slot, ""))
	var index := copies.backpack.find(id)
	copies.backpack.remove_at(index)
	backpack.remove_at(index)
	if not previous.is_empty():
		copies.backpack.append(previous)
		backpack.append(str(copies.records[previous]["definition_id"]))
		_publish_equipment_change(str(copies.records[previous]["definition_id"]), "unequipped", previous)
	copies.equipped[slot] = id
	equipped[slot] = definition
	_publish_equipment_change(definition, "equipped", id)
	return true


static func armor_change_seconds(item: Dictionary, donning: bool) -> int:
	if str(item.get("type", "")) == "shield": return 6
	if str(item.get("type", "")) != "armor": return 0
	var armor_type := str(item.get("armor_type", "light"))
	if donning:
		return {"light": 60, "medium": 300, "heavy": 600}.get(armor_type, 0)
	return {"light": 60, "medium": 60, "heavy": 300}.get(armor_type, 0)


func equipment_control_equip(slot: Slot, id: String, combat_state = null) -> Dictionary:
	var record := get_instance(id)
	var item := DataLoader.get_item(str(record.get("definition_id", "")))
	if item.is_empty() or not can_equip(slot, str(record.get("definition_id", ""))): return {"success": false, "seconds": 0, "message": "That item cannot use this slot."}
	var is_combat := combat_state != null
	var armor_type := str(item.get("armor_type", ""))
	if is_combat and str(item.get("type", "")) == "armor" and armor_type in ["medium", "heavy"]:
		return {"success": false, "seconds": 0, "message": "You cannot don Medium or Heavy armor during combat."}
	var is_shield := str(item.get("type", "")) == "shield"
	if is_shield and is_combat and not combat_state._can_spend_action_cost("action"):
		return {"success": false, "seconds": 0, "message": "No Action is available to don a Shield."}
	var previous := DataLoader.get_item(get_equipped(slot))
	var seconds := (0 if is_shield and is_combat else armor_change_seconds(previous, false) + armor_change_seconds(item, true))
	if not equip_instance(slot, id): return {"success": false, "seconds": 0, "message": "The equipment changed before it could be donned."}
	if is_shield and is_combat: combat_state._spend_action_cost("action")
	return {"success": true, "seconds": seconds, "message": "Equipped %s%s." % [str(item.get("name", "item")), " (Action spent)" if is_shield and is_combat else " (%d seconds)" % seconds if seconds > 0 else ""]}


func equipment_control_unequip(slot: Slot, combat_state = null) -> Dictionary:
	var item := DataLoader.get_item(get_equipped(slot))
	if item.is_empty(): return {"success": false, "seconds": 0, "message": "Nothing is equipped in that slot."}
	var is_combat := combat_state != null
	var is_shield := str(item.get("type", "")) == "shield"
	if is_shield and is_combat and not combat_state._can_spend_action_cost("action"):
		return {"success": false, "seconds": 0, "message": "No Action is available to doff a Shield."}
	var seconds := 0 if is_shield and is_combat else armor_change_seconds(item, false)
	if unequip(slot).is_empty(): return {"success": false, "seconds": 0, "message": "That item could not be removed; equipment unchanged."}
	if is_shield and is_combat: combat_state._spend_action_cost("action")
	return {"success": true, "seconds": seconds, "message": "Unequipped %s%s." % [str(item.get("name", "item")), " (Action spent)" if is_shield and is_combat else " (%d seconds)" % seconds if seconds > 0 else ""]}


func consume_instance(id: String, target: Character) -> Dictionary:
	if QuantityRules._actor_unable(self, target):
		return {"success": false, "message": "That character cannot use an item right now."}
	copies.sync(self)
	if id not in copies.backpack: return {"success": false, "message": "Item is not in the backpack."}
	var holder: Character = owner_character_ref.get_ref() if owner_character_ref != null else null
	if holder != null and ActorProjectionRules.merged(holder, id):
		return {"success": false, "message": "That item is merged into your form."}
	var definition := str(copies.records[id]["definition_id"])
	var item := DataLoader.get_item(definition)
	var light_source: Dictionary = item.get("light_source", {})
	if not light_source.is_empty():
		return LightSourceRules.light(self, id)
	var effects: Array = item.get("effects", [])
	if target == null or str(item.get("type", "")) != "consumable" or effects.is_empty():
		if QuantityRules.has_measured(copies.records[id]):
			return QuantityRules.consume(self, id, 1.0, target, true)
		return {"success": false, "message": "This item has no supported use."}
	for effect in effects:
		if not EventResolver.is_effect_supported(str(effect.get("type", ""))):
			return {"success": false, "message": "This item has an unsupported effect."}
	if QuantityRules.has_measured(copies.records[id]):
		var consume_err := QuantityRules.consume_error(self, id, 1.0, target, true)
		if not consume_err.is_empty():
			return {"success": false, "message": consume_err}
		var measured_results := EventResolver.apply_effects(target, effects)
		if measured_results.is_empty():
			return {"success": false, "message": "Item had no effect."}
		var spent := QuantityRules.consume(self, id, 1.0, target, true, true)
		return {"success": true, "results": measured_results, "message": str(spent.get("message", "%s used." % item.get("name", definition)))}
	var results := EventResolver.apply_effects(target, effects)
	if results.is_empty(): return {"success": false, "message": "Item had no effect."}
	remove_exact(id, "destruction")
	return {"success": true, "results": results, "message": "%s used." % item.get("name", definition)}


func consume_ration_portion(id: String, target: Character, daily_fraction: float) -> Dictionary:
	copies.sync(self)
	if id not in copies.backpack:
		return {"success": false, "message": "That ration copy is not in the backpack."}
	var record: Dictionary = copies.records[id].duplicate(true)
	if str(record.get("definition_id", "")) != "rations":
		return {"success": false, "message": "Choose a ration copy."}
	if target == null or not target.is_alive or CombatAction.is_incapacitated(target):
		return {"success": false, "message": "That character cannot eat now."}
	if not is_finite(daily_fraction) or daily_fraction <= 0.0 or daily_fraction > 1.0:
		return {"success": false, "message": "Choose a ration portion from one quarter-day up to one full day."}
	var item_state: Dictionary = record.get("state", {}).duplicate(true)
	var saved_fraction: Variant = item_state.get("food_remaining_daily_fraction", 1.0)
	if (not saved_fraction is int and not saved_fraction is float) or not is_finite(float(saved_fraction)) or float(saved_fraction) <= 0.0 or float(saved_fraction) > 1.0:
		return {"success": false, "message": "That ration copy has invalid saved portions."}
	var remaining_fraction := float(saved_fraction)
	var consumed_fraction := minf(daily_fraction, remaining_fraction)
	if consumed_fraction <= 0.0:
		return {"success": false, "message": "That ration copy is empty."}
	var consumed_pounds := SurvivalRules.food_need_for_character(target) * consumed_fraction
	item_state["food_remaining_daily_fraction"] = maxf(0.0, remaining_fraction - consumed_fraction)
	record["state"] = item_state
	if item_state["food_remaining_daily_fraction"] <= 0.0001:
		take_instance(id, "destruction")
	else:
		update_instance(record)
	target.record_food_intake(consumed_pounds)
	return {"success": true, "consumed_fraction": consumed_fraction, "consumed_pounds": consumed_pounds, "remaining_fraction": float(item_state["food_remaining_daily_fraction"]), "message": "%s eats %s of a day's ration (%s lb)." % [target.character_name, _ration_fraction_text(consumed_fraction), _quantity_text(consumed_pounds)]}


func _ration_fraction_text(fraction: float) -> String:
	if is_equal_approx(fraction, 1.0): return "a full day"
	if is_equal_approx(fraction, 0.5): return "half"
	if is_equal_approx(fraction, 0.25): return "a quarter"
	return "%.2f of a day" % fraction


func _quantity_text(quantity: float) -> String:
	return str(int(roundf(quantity))) if is_equal_approx(quantity, roundf(quantity)) else "%.2f" % quantity

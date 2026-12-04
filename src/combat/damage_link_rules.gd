## Source-owned, linked incoming-damage split and redirection.
class_name DamageLinkRules
extends RefCounted

const LINK_FIELD := "damage_link"

static func link_error(value: Variant) -> String:
	if not value is Dictionary or value.is_empty(): return "Damage link must be a nonempty object."
	for key in value:
		if str(key) not in ["operation", "share_percent", "rounding", "fallback", "require_willing", "measure", "max_range_feet", "require_worn_item_id", "end_on_caster_zero_hp", "end_on_recast", "max_depth"]:
			return "Damage link has unsupported field '%s'." % str(key)
	var operation := str(value.get("operation", ""))
	if operation not in ["split", "redirect", "copy"]: return "Damage link operation must be split, redirect or copy."
	var percent: Variant = value.get("share_percent", 100 if operation == "copy" else null)
	if not (percent is int or percent is float) or percent is bool or not is_finite(float(percent)) or float(percent) != float(int(percent)) or int(percent) < 1 or int(percent) > 100: return "Damage link share_percent must be an integer from 1 through 100."
	if operation == "split" and int(percent) >= 100: return "A split must leave damage with the original recipient."
	if str(value.get("rounding", "floor")) not in ["floor", "ceil"]: return "Damage link rounding must be floor or ceil."
	if str(value.get("fallback", "keep_original")) not in ["keep_original", "refuse"]: return "Damage link fallback must be keep_original or refuse."
	if value.has("require_willing") and not value["require_willing"] is bool: return "Damage link require_willing must be Boolean."
	if value.has("measure") and str(value["measure"]) not in ["resolved", "hp_loss"]: return "Damage link measure must be resolved or hp_loss."
	if value.has("max_range_feet"):
		var rng: Variant = value["max_range_feet"]
		if not (rng is int or rng is float) or rng is bool or not is_finite(float(rng)) or float(rng) != float(int(rng)) or int(rng) < 1 or int(rng) > 5280:
			return "Damage link max_range_feet must be an integer from 1 through 5280."
	if value.has("require_worn_item_id") and (not value["require_worn_item_id"] is String or str(value["require_worn_item_id"]).is_empty()):
		return "Damage link require_worn_item_id must be a nonempty string."
	if value.has("end_on_caster_zero_hp") and not value["end_on_caster_zero_hp"] is bool:
		return "Damage link end_on_caster_zero_hp must be Boolean."
	if value.has("end_on_recast") and not value["end_on_recast"] is bool:
		return "Damage link end_on_recast must be Boolean."
	if value.has("max_depth"):
		var md: Variant = value["max_depth"]
		if not (md is int or md is float) or md is bool or not is_finite(float(md)) or float(md) != float(int(md)) or int(md) < 1 or int(md) > 8:
			return "Damage link max_depth must be an integer from 1 through 8."
	return ""

static func grant(target, cast: Dictionary, policy: Dictionary) -> bool:
	if target == null or cast.is_empty() or not (target is Character or target is Dictionary): return false
	var err := link_error(policy)
	if not err.is_empty(): return false
	var source := str(cast.get("source_id", ""))
	var owner := str(cast.get("caster_id", ""))
	var target_id := _actor_id(target)
	if source.is_empty() or owner.is_empty() or target_id.is_empty() or target_id == owner: return false
	var caster_actor = PartyManager.characters.get(owner)
	var worn_item := str(policy.get("require_worn_item_id", ""))
	if not worn_item.is_empty():
		if caster_actor == null or not _is_wearing_item(caster_actor, worn_item) or not _is_wearing_item(target, worn_item):
			return false
	if bool(policy.get("end_on_recast", false)):
		_end_prior_recast_links(owner, target, str(cast.get("spell_id", "")), source)
	var record: Dictionary = SpellEffects.records(target).get(source, cast.duplicate(true))
	record["recipient_id"] = target_id
	record[LINK_FIELD] = policy.duplicate(true)
	SpellEffects.records(target)[source] = record
	if target is Dictionary: target["spell_effects"] = SpellEffects.records(target)
	return true

static func settle(target, amount: int, damage_type: String, decisions: Dictionary, source_character: Character, occurrence_id: int, bypass_layers: Array, original_raw_amount: int, reduction_prevented: int) -> Dictionary:
	if amount <= 0 or target == null or bool(decisions.get("_damage_link_child", false)):
		return {"handled": false}
	var candidates := _links(target)
	if candidates.is_empty(): return {"handled": false}
	var wanted := str(decisions.get("damage_link_source_instance_id", ""))
	var selected: Dictionary = {}
	if not wanted.is_empty():
		for option in candidates:
			if str(option.get("source_id", "")) == wanted: selected = option; break
		if selected.is_empty():
			var missing_fallback := str(decisions.get("damage_link_fallback", "keep_original"))
			return {"handled": true, "refused_choice": true, "fallback": missing_fallback if missing_fallback in ["keep_original", "refuse"] else "keep_original", "recipient_receipts": []}
	else:
		selected = candidates[0]
	if not _link_is_eligible(selected, target, decisions):
		var ineligible_policy: Dictionary = selected.get("record", {}).get(LINK_FIELD, {})
		return {"handled": true, "refused_choice": true, "fallback": str(ineligible_policy.get("fallback", "keep_original")), "recipient_receipts": []}
	if bool(decisions.get("damage_link_declined", false)):
		var declined_policy: Dictionary = selected.get("record", {}).get(LINK_FIELD, {})
		return {"handled": true, "declined": true, "fallback": str(declined_policy.get("fallback", "keep_original")), "recipient_receipts": []}
	var record: Dictionary = selected["record"]
	var link: Dictionary = record[LINK_FIELD]
	var linked_actor = selected["linked_actor"]
	if str(link.get("operation", "")) == "copy":
		return _settle_copy(target, amount, damage_type, decisions, source_character, occurrence_id, bypass_layers, original_raw_amount, reduction_prevented, selected)
	var source_penalty := 0 if bool(decisions.get("_damage_response_child", false)) else CombatAction.damage_source_penalty(amount, source_character)
	amount -= source_penalty
	var pct := int(link["share_percent"])
	var transferred := int(floor(float(amount * pct) / 100.0))
	if str(link.get("rounding", "floor")) == "ceil" and (amount * pct) % 100 != 0: transferred += 1
	transferred = mini(amount, transferred)
	var primary_amount := amount - transferred
	var child_decisions := decisions.duplicate()
	child_decisions["_damage_link_child"] = true
	child_decisions.erase("damage_link_source_instance_id")
	child_decisions.erase("damage_link_declined")
	child_decisions["damage_source_instance_id"] = str(decisions.get("damage_source_instance_id", source_character.character_id if source_character != null else ""))
	var receipts: Array[Dictionary] = []
	if primary_amount > 0:
		var primary := CombatAction.resolve_damage(target, primary_amount, damage_type, child_decisions, false, false, source_character, occurrence_id, bypass_layers, primary_amount, 0)
		primary["actor_id"] = _actor_id(target)
		primary["role"] = "original"
		receipts.append(primary)
	if transferred > 0:
		# The original target keeps its aftermath; a linked share is ordinary damage.
		var linked_decisions := child_decisions.duplicate()
		linked_decisions.erase("zero_hp_aftermath")
		var linked := CombatAction.resolve_damage(linked_actor, transferred, damage_type, linked_decisions, false, false, source_character, occurrence_id, bypass_layers, transferred, 0)
		linked["actor_id"] = _actor_id(linked_actor)
		linked["role"] = "linked"
		linked["link_source_instance_id"] = str(selected["source_id"])
		receipts.append(linked)
	var total := _sum(receipts, "damage")
	var resolved := _sum(receipts, "resolved")
	var absorbed := _sum(receipts, "absorbed")
	var hp_loss := _sum(receipts, "hp_loss")
	var prevented := maxi(0, original_raw_amount - resolved)
	var primary_receipt: Dictionary = receipts[0] if not receipts.is_empty() and str(receipts[0].get("role", "")) == "original" else receipts[0] if not receipts.is_empty() else {}
	var combined := primary_receipt.duplicate(true)
	combined["countereffect_receipts"] = [] # Consequences belong to recipient receipts.
	combined.merge({"damage": total, "raw": maxi(0, original_raw_amount), "resolved": resolved, "prevented": prevented, "reduction_prevented": maxi(0, reduction_prevented), "absorbed": absorbed, "hp_loss": hp_loss,
		"ward_absorbed": _sum(receipts, "ward_absorbed"), "temp_hp_absorbed": _sum(receipts, "temp_hp_absorbed"), "recipient_receipts": receipts.duplicate(true), "source_roll_penalty": source_penalty,
		"damage_source_actor_id": str(decisions.get("damage_source_actor_id", source_character.character_id if source_character != null else "")),
		"damage_source_instance_id": str(decisions.get("damage_source_instance_id", source_character.character_id if source_character != null else "")),
		"damage_occurrence_id": occurrence_id,
		"damage_link": {"operation": str(link["operation"]), "source_instance_id": str(selected["source_id"]), "linked_actor_id": _actor_id(linked_actor), "share_percent": pct, "amount_transferred": transferred, "amount_retained": primary_amount, "rounding": str(link.get("rounding", "floor")), "receipts": receipts.duplicate(true)}} , true)
	return {"handled": true, "receipt": combined}

## One aftermath entry per actual recipient of this occurrence, across its typed
## components. Empty means the caller should retain its ordinary unlinked path.
static func recipient_settlements(target, result: Dictionary, monsters: Array = []) -> Array[Dictionary]:
	var components: Array = result.get("damage_components", [])
	var has_link := false
	for component in components:
		var receipt: Dictionary = component.get("receipt", component)
		if not receipt.get("recipient_receipts", []).is_empty(): has_link = true
		if not receipt.get("countereffect_receipts", []).is_empty(): has_link = true
	if not has_link: return []
	var entries: Array[Dictionary] = []
	for component in components:
		var receipt: Dictionary = component.get("receipt", component)
		var recipients: Array = receipt.get("recipient_receipts", [])
		if recipients.is_empty(): recipients = [{"actor_id": _actor_id(target), "resolved": receipt.get("resolved", 0), "damage": receipt.get("hp_loss", 0), "role": "original", "knocked_out": bool(receipt.get("knocked_out", false))}]
		for recipient in recipients:
			var actor = target if str(recipient.get("role", "")) == "original" else PartyManager.characters.get(str(recipient.get("actor_id", "")))
			if actor == null: continue
			var entry: Dictionary = {}
			for existing in entries:
				if existing["actor"] == actor and not existing.has("occurrence"): entry = existing; break
			if entry.is_empty():
				entry = {"actor": actor, "resolved": 0, "damage": 0}
				entries.append(entry)
			entry["resolved"] += int(recipient.get("resolved", 0))
			entry["damage"] += int(recipient.get("hp_loss", recipient.get("damage", 0)))
			entry["knocked_out"] = bool(entry.get("knocked_out", false)) or bool(recipient.get("knocked_out", false))
		_collect_counter_settlements(receipt, entries, target, monsters)
	return entries

static func _collect_counter_settlements(receipt: Dictionary, entries: Array[Dictionary], target, monsters: Array) -> void:
	# Linked children retain their own consequences; never charge their parent
	# aggregate to the original target a second time.
	for recipient in receipt.get("recipient_receipts", []):
		_collect_counter_settlements(recipient, entries, target, monsters)
	for consequence in receipt.get("countereffect_receipts", []):
		if not consequence.has("damage_receipt"): continue
		var child: Dictionary = consequence.damage_receipt
		var actor = consequence.get("recipient_actor")
		if actor == null and str(consequence.get("recipient_id", "")) == _actor_id(target): actor = target
		if actor == null:
			for monster in monsters:
				if str(monster.get("id", "")) == str(consequence.get("recipient_id", "")): actor = monster; break
		if actor == null: continue
		if child.get("recipient_receipts", []).is_empty():
			var entry: Dictionary = {}
			for existing in entries:
				if is_same(existing.actor, actor) and int(existing.get("occurrence", -1)) == int(child.get("damage_occurrence_id", 0)): entry = existing; break
			if entry.is_empty():
				entry = {"actor": actor, "resolved": 0, "damage": 0, "occurrence": int(child.get("damage_occurrence_id", 0)), "source_actor": PartyManager.characters.get(str(consequence.get("reacting_actor_id", "")))}
				entries.append(entry)
			entry.resolved += int(child.get("resolved", 0))
			entry.damage += int(child.get("hp_loss", 0))
			entry["knocked_out"] = bool(entry.get("knocked_out", false)) or bool(child.get("knocked_out", false))
		else:
			for recipient in child.recipient_receipts:
				var linked_actor = actor if str(recipient.get("role", "")) == "original" else PartyManager.characters.get(str(recipient.get("actor_id", "")))
				if linked_actor == null: continue
				var entry: Dictionary = {}
				for existing in entries:
					if is_same(existing.actor, linked_actor) and int(existing.get("occurrence", -1)) == int(child.get("damage_occurrence_id", 0)): entry = existing; break
				if entry.is_empty():
					entry = {"actor": linked_actor, "resolved": 0, "damage": 0, "occurrence": int(child.get("damage_occurrence_id", 0)), "source_actor": PartyManager.characters.get(str(consequence.get("reacting_actor_id", "")))}
					entries.append(entry)
				entry.resolved += int(recipient.get("resolved", 0))
				entry.damage += int(recipient.get("hp_loss", 0))
				entry["knocked_out"] = bool(entry.get("knocked_out", false)) or bool(recipient.get("knocked_out", false))
		_collect_counter_settlements(child, entries, target, monsters)

static func _links(target) -> Array[Dictionary]:
	var records := SpellEffects.records(target)
	var target_id := _actor_id(target)
	var out: Array[Dictionary] = []
	for source in records:
		var record: Variant = records[source]
		if not record is Dictionary or not record.get(LINK_FIELD) is Dictionary: continue
		if str(record.get("recipient_id", "")) != target_id: continue
		if str(record.get("source_id", source)) != str(source): continue
		if not str(source).begins_with("spell:%s:" % str(record.get("caster_id", ""))): continue
		var caster_id := str(record.get("caster_id", ""))
		var linked_actor = PartyManager.characters.get(caster_id)
		var policy: Dictionary = record[LINK_FIELD]
		if not link_error(policy).is_empty(): continue
		out.append({"source_id": str(source), "record": record, "linked_actor": linked_actor})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return str(a.source_id) < str(b.source_id))
	return out

static func _link_is_eligible(option: Dictionary, target, decisions: Dictionary) -> bool:
	var linked_actor = option.get("linked_actor")
	if linked_actor == null or linked_actor == target: return false
	var players: Variant = decisions.get("players", null)
	var monsters: Variant = decisions.get("monsters", null)
	if players is Array and not _contains_actor(players, linked_actor): return false
	if monsters is Array and not players is Array and not _contains_actor(monsters, linked_actor): return false
	var policy: Dictionary = option.get("record", {}).get(LINK_FIELD, {})
	if bool(policy.get("require_willing", false)) and (not linked_actor is Character or linked_actor.willingness != "willing"): return false
	return true

static func _contains_actor(entries: Array, actor) -> bool:
	for entry in entries:
		var candidate = entry.get("character", entry) if entry is Dictionary else entry
		if candidate == actor: return true
	return false

static func _actor_id(actor) -> String:
	return str(actor.character_id) if actor is Character else str(actor.get("id", "")) if actor is Dictionary else ""

static func _sum(receipts: Array[Dictionary], key: String) -> int:
	var total := 0
	for receipt in receipts: total += int(receipt.get(key, 0))
	return total

static func _settle_copy(target, amount: int, damage_type: String, decisions: Dictionary, source_character: Character, occurrence_id: int, bypass_layers: Array, original_raw_amount: int, reduction_prevented: int, selected: Dictionary) -> Dictionary:
	var source_id := str(selected["source_id"])
	var record: Dictionary = selected["record"]
	var link: Dictionary = record[LINK_FIELD]
	var linked_actor = selected["linked_actor"]
	if not _enforce_copy_conditions(target, source_id, linked_actor, link, decisions):
		return {"handled": false}
	var cause: Dictionary = decisions.get("_damage_cause", {})
	var used: Dictionary = cause.get("used", {})
	var copy_key := "damage_link_copy|%s|%s" % [_actor_id(target), source_id]
	var copy_depth := int(decisions.get("_damage_link_copy_depth", 0))
	var max_depth := int(link.get("max_depth", 1))
	var pct := int(link.get("share_percent", 100))
	var measure := str(link.get("measure", "resolved"))
	var source_penalty := 0 if bool(decisions.get("_damage_response_child", false)) else CombatAction.damage_source_penalty(amount, source_character)
	var primary_input := maxi(0, amount - source_penalty)
	var primary_decisions := decisions.duplicate()
	primary_decisions["_damage_link_child"] = true
	primary_decisions.erase("damage_link_source_instance_id")
	primary_decisions.erase("damage_link_declined")
	primary_decisions["damage_source_instance_id"] = str(decisions.get("damage_source_instance_id", source_character.character_id if source_character != null else ""))
	if used.has(copy_key) or copy_depth >= max_depth:
		var limited_primary := CombatAction.resolve_damage(target, primary_input, damage_type, primary_decisions, false, false, source_character, occurrence_id, bypass_layers, original_raw_amount, reduction_prevented)
		limited_primary["actor_id"] = _actor_id(target)
		limited_primary["role"] = "original"
		limited_primary["source_roll_penalty"] = source_penalty
		limited_primary["damage_link"] = {
			"operation": "copy",
			"source_instance_id": source_id,
			"linked_actor_id": _actor_id(linked_actor),
			"share_percent": pct,
			"measure": measure,
			"amount_copied": 0,
			"amount_transferred": 0,
			"amount_retained": int(limited_primary.get("resolved", 0)),
			"rounding": str(link.get("rounding", "floor")),
			"limited": true,
			"limit_reason": "source_already_used" if used.has(copy_key) else "max_depth",
			"depth": copy_depth + 1,
			"receipts": [limited_primary.duplicate(true)],
		}
		return {"handled": true, "receipt": limited_primary}
	if cause.has("used"):
		cause["used"][copy_key] = true
	var primary := CombatAction.resolve_damage(target, primary_input, damage_type, primary_decisions, false, false, source_character, occurrence_id, bypass_layers, original_raw_amount, reduction_prevented)
	primary["actor_id"] = _actor_id(target)
	primary["role"] = "original"
	primary["source_roll_penalty"] = source_penalty
	var receipts: Array[Dictionary] = [primary]
	var measured := int(primary.get(measure, 0))
	var copied := int(floor(float(measured * pct) / 100.0))
	if str(link.get("rounding", "floor")) == "ceil" and (measured * pct) % 100 != 0:
		copied += 1
	if copied > 0 and SpellEffects.records(target).has(source_id) and _enforce_copy_conditions(target, source_id, linked_actor, link, decisions):
		var linked_decisions := decisions.duplicate()
		linked_decisions.erase("_damage_link_child")
		linked_decisions.erase("damage_link_source_instance_id")
		linked_decisions.erase("damage_link_declined")
		linked_decisions.erase("zero_hp_aftermath")
		linked_decisions["_damage_link_copy_depth"] = copy_depth + 1
		linked_decisions["_damage_response_child"] = true
		linked_decisions["damage_is_critical"] = false
		linked_decisions["damage_source_actor_id"] = str(decisions.get("damage_source_actor_id", source_character.character_id if source_character != null else ""))
		linked_decisions["damage_source_instance_id"] = source_id
		var linked := CombatAction.resolve_damage(linked_actor, copied, damage_type, linked_decisions, false, false, source_character, WardRules.next_damage_occurrence_id(), bypass_layers, copied, 0)
		linked["actor_id"] = _actor_id(linked_actor)
		linked["role"] = "linked"
		linked["link_source_instance_id"] = source_id
		receipts.append(linked)
		if bool(link.get("end_on_caster_zero_hp", false)) and not CombatAction.is_alive_entity(linked_actor):
			SpellEffects.remove(target, source_id, "caster_zero_hp", {"caster_id": _actor_id(linked_actor)})
	else:
		copied = 0
	var combined := primary.duplicate(true)
	combined["countereffect_receipts"] = [] # Consequences belong to recipient receipts.
	combined["recipient_receipts"] = receipts.duplicate(true)
	combined["damage_source_actor_id"] = str(decisions.get("damage_source_actor_id", source_character.character_id if source_character != null else ""))
	combined["damage_source_instance_id"] = str(decisions.get("damage_source_instance_id", source_character.character_id if source_character != null else ""))
	combined["damage_occurrence_id"] = occurrence_id
	combined["damage_link"] = {
		"operation": "copy",
		"source_instance_id": source_id,
		"linked_actor_id": _actor_id(linked_actor),
		"share_percent": pct,
		"measure": measure,
		"amount_copied": copied,
		"amount_transferred": copied,
		"amount_retained": int(primary.get("resolved", 0)),
		"rounding": str(link.get("rounding", "floor")),
		"depth": copy_depth + 1,
		"receipts": receipts.duplicate(true),
	}
	return {"handled": true, "receipt": combined}

static func _enforce_copy_conditions(target, source_id: String, linked_actor, link: Dictionary, decisions: Dictionary) -> bool:
	if bool(link.get("end_on_caster_zero_hp", false)) and not CombatAction.is_alive_entity(linked_actor):
		SpellEffects.remove(target, source_id, "caster_zero_hp", {"caster_id": _actor_id(linked_actor)})
		return false
	var worn_item := str(link.get("require_worn_item_id", ""))
	if not worn_item.is_empty():
		if not _is_wearing_item(target, worn_item) or not _is_wearing_item(linked_actor, worn_item):
			SpellEffects.remove(target, source_id, "equipment_removed", {"equipment": worn_item})
			return false
	var max_range := int(link.get("max_range_feet", 0))
	if max_range > 0:
		var dist := _distance_between_feet(target, linked_actor, decisions)
		if dist > max_range:
			SpellEffects.remove(target, source_id, "out_of_range", {"distance_feet": dist, "maximum_range_feet": max_range})
			return false
	return true

static func _end_prior_recast_links(owner: String, new_target, spell_id: String, new_source_id: String) -> void:
	if spell_id.is_empty(): return
	var candidates: Array = PartyManager.characters.values().duplicate()
	if new_target not in candidates:
		candidates.append(new_target)
	var new_target_id := _actor_id(new_target)
	for actor in candidates:
		if actor == null: continue
		for existing_source in SpellEffects.records(actor).keys().duplicate():
			var sid := str(existing_source)
			if sid == new_source_id: continue
			var rec: Dictionary = SpellEffects.records(actor).get(sid, {})
			if not rec.get(LINK_FIELD) is Dictionary: continue
			if str(rec.get("spell_id", "")) != spell_id: continue
			var rec_caster := str(rec.get("caster_id", ""))
			var rec_recipient := str(rec.get("recipient_id", ""))
			if rec_caster == owner or rec_recipient == owner or rec_recipient == new_target_id or rec_caster == new_target_id:
				SpellEffects.remove(actor, sid, "recast", {"caster_id": owner, "spell_id": spell_id, "new_source_id": new_source_id})

static func _is_wearing_item(actor, item_id: String) -> bool:
	if item_id.is_empty(): return true
	if not actor is Character or actor.inventory == null: return false
	actor.inventory.copies.sync(actor.inventory)
	for slot in [Inventory.Slot.RING_1, Inventory.Slot.RING_2, Inventory.Slot.HEAD, Inventory.Slot.BODY]:
		var instance_id := str(actor.inventory.copies.equipped.get(slot, ""))
		if instance_id.is_empty(): continue
		if str(actor.inventory.copies.records.get(instance_id, {}).get("definition_id", "")) == item_id:
			return true
	return false

static func _distance_between_feet(a, b, decisions: Dictionary) -> int:
	if decisions.has("link_distance_feet"):
		return int(decisions["link_distance_feet"])
	if decisions.has("distance_feet"):
		return int(decisions["distance_feet"])
	var hex_a: Variant = _actor_hex(a, decisions)
	var hex_b: Variant = _actor_hex(b, decisions)
	if hex_a is Vector2i and hex_b is Vector2i:
		return HexUtils.get_distance(hex_a, hex_b) * 5
	return 0

static func _actor_hex(actor, decisions: Dictionary) -> Variant:
	if actor is Dictionary and actor.get("hex_position") is Vector2i:
		return actor["hex_position"]
	for list_key in ["players", "monsters"]:
		var entries: Variant = decisions.get(list_key, [])
		if not entries is Array: continue
		for entry in entries:
			if entry is Dictionary and (entry.get("character") == actor or entry == actor):
				if entry.get("hex_position") is Vector2i: return entry["hex_position"]
				if entry.get("hex") is Vector2i: return entry["hex"]
	return null

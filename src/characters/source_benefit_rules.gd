## Bounded reusable projections; the carrier owns identity and lifetime.
class_name SourceBenefitRules
extends RefCounted

static func benefits_error(value: Variant) -> String:
	if not value is Array or value.is_empty() or value.size() > 8:
		return "Source benefits require one to eight stat additions."
	var seen := {}
	for benefit in value:
		if not benefit is Dictionary or benefit.get("stat", "") not in ["AC", "speed"]:
			return "Source benefits support only AC and speed additions."
		for key in benefit:
			if str(key) not in ["stat", "amount", "upcast_amount", "base_slot_level"]:
				return "Source benefit contains an unsupported field."
		var amount: Variant = benefit.get("amount")
		if not (amount is int or amount is float) or not is_finite(float(amount)) or float(amount) != floorf(float(amount)) or float(amount) < 1 or float(amount) > 10:
			return "Source benefit amounts must be integers from 1 to 10."
		if benefit.has("upcast_amount"):
			var up: Variant = benefit.get("upcast_amount")
			if not (up is int or up is float) or not is_finite(float(up)) or float(up) != floorf(float(up)) or float(up) < 0 or float(up) > 10:
				return "Source benefit upcast_amount must be an integer from 0 to 10."
		if benefit.has("base_slot_level"):
			var base: Variant = benefit.get("base_slot_level")
			if not (base is int or base is float) or not is_finite(float(base)) or float(base) != floorf(float(base)) or float(base) < 1 or float(base) > 9:
				return "Source benefit base_slot_level must be an integer from 1 to 9."
		if seen.has(benefit.stat): return "Duplicate source benefit stat."
		seen[benefit.stat] = true
	return ""

static func resolved_benefits(benefits: Variant, slot_level: int, spell_level: int = 1) -> Array:
	if not benefits is Array: return []
	var out: Array = []
	for benefit in benefits:
		if not benefit is Dictionary: continue
		var amount := int(benefit.get("amount", 0))
		if benefit.has("upcast_amount"):
			var base := int(benefit.get("base_slot_level", spell_level))
			amount += maxi(0, slot_level - base) * int(benefit.get("upcast_amount", 0))
		out.append({"stat": str(benefit.get("stat", "")), "amount": amount})
	return out

static func query(actor: Character) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if actor == null or actor.character_id.is_empty(): return result
	actor.inventory.copies.sync(actor.inventory)
	for copy_id in actor.inventory.copies.equipped.values():
		if ActorProjectionRules.merged(actor, str(copy_id)): continue # S-164 merged copies are suppressed.
		var copy: Dictionary = actor.inventory.copies.records.get(copy_id, {})
		var item := DataLoader.get_item(str(copy.get("definition_id", "")))
		var attuned_ok: bool = not bool(item.get("requires_attunement", false)) or copy.get("state", {}).get("attuned_to", "") == actor.character_id
		if item.has("source_benefits") and attuned_ok and ActiveTimeRules.benefits_on(copy) and MagicPropertyRules.active(actor, str(copy_id), "source_benefits"):
			_append(result, actor, "item", str(copy_id), str(item.id), item.source_benefits)
		# S-210: completed attachment sets on this worn exact host copy.
		if attuned_ok and MagicPropertyRules.active(actor, str(copy_id), "attachment_sets"):
			for done in AttachmentRules.complete_sets(copy):
				_append(result, actor, "item_set", "%s:%s" % [str(copy_id), str(done.set_id)], str(item.id), done.benefits)
	for feature in actor.features:
		for effect in actor._feature_effects(feature):
			if effect.get("type", "") == "source_benefits":
				_append(result, actor, "progression", "progression:" + JSON.stringify([actor.character_id, feature.id]), str(feature.id), effect.get("benefits"))
		var choice := ClassProgression.feature_choice_effect(actor, str(feature.get("id", "")))
		var selections: Array = actor.feature_choices.get(str(feature.get("id", "")), [])
		for index in selections.size():
			for option in choice.get("options", []):
				if option.get("id", "") != selections[index]: continue
				for effect in option.get("effects", []):
					if effect.get("type", "") == "source_benefits":
						var identity := "progression:" + JSON.stringify([actor.character_id, feature.id, option.id, index])
						_append(result, actor, "progression", identity, str(option.id), effect.get("benefits"))
	for carrier in FeatureModeRules.carriers(actor):
		_append(result, actor, "mode", carrier.source_instance_id, carrier.definition_id, carrier.benefits)
	for source in actor.spell_effects:
		var record: Dictionary = actor.spell_effects[source]
		if int(record.get("remaining_seconds", 0)) > 0 and record.has("source_benefits"):
			var spell := DataLoader.get_spell(str(record.get("spell_id", "")))
			var slot_lvl := int(record.get("slot_level", spell.get("level", 1)))
			for effect in spell.get("effects", []):
				if effect.get("type", "") == "grant_source_benefits" and record.get("source_benefits", []) == resolved_benefits(effect.get("benefits"), slot_lvl, int(spell.get("level", 1))):
					_append(result, actor, "cast", str(source), str(spell.id), record.get("source_benefits"), str(record.get("caster_id", actor.character_id)))
	return result

static func _append(result: Array[Dictionary], actor: Character, kind: String, source: String, definition: String, benefits: Variant, owner_id: String = "") -> void:
	if benefits_error(benefits).is_empty():
		result.append({"owner_id": actor.character_id if owner_id.is_empty() else owner_id, "recipient_id":actor.character_id, "source_instance_id":source, "kind":kind, "definition_id":definition, "benefits":benefits.duplicate(true)})

static func total(actor: Character, stat: String) -> int:
	var amount := 0
	for carrier in query(actor):
		for benefit in carrier.benefits:
			if benefit.stat == stat: amount += int(benefit.amount)
	return amount

static func can_dismiss(actor: Character, source: String) -> bool:
	return query(actor).any(func(carrier): return carrier.kind == "cast" and carrier.source_instance_id == source)

static func dismiss(actor: Character, source: String) -> bool:
	if not can_dismiss(actor, source): return false
	if actor.concentrating_on.get("effect_source", "") == source:
		SpellEffects.end_concentration(actor, [actor])
	else:
		SpellEffects.remove(actor, source)
	return true

static func grant(actor: Character, cast: Dictionary, benefits: Array, slot_level: int = 0) -> bool:
	var caster_id := str(cast.get("caster_id", ""))
	if actor == null or actor.character_id.is_empty() or caster_id.is_empty() or not benefits_error(benefits).is_empty() or str(cast.get("source_id", "")).is_empty(): return false
	var source := str(cast.source_id)
	if (actor.spell_effects.has(source) and not SpellEffects.can_add_budget_payload(actor, cast, "source_benefits")): return false
	var record := SpellEffects.payload_record(actor, cast)
	if slot_level > 0: record["slot_level"] = slot_level
	record["source_benefits"] = benefits.duplicate(true)
	record["recipient_id"] = actor.character_id
	var concentration := {"effect_source":source, "spell_id":str(cast.get("spell_id", ""))} if bool(cast.get("concentration", false)) and caster_id == actor.character_id else {}
	var serial_limit := maxi(actor.spell_cast_serial, 1) if caster_id != actor.character_id else actor.spell_cast_serial
	if not saved_cast_error({"character_id":actor.character_id, "spell_cast_serial":serial_limit, "spell_effects":{source:record}, "spell_concentration":concentration}).is_empty(): return false
	actor.spell_effects[source] = record
	return true

static func saved_cast_error(dto: Dictionary) -> String:
	for record in dto.get("spell_effects", {}).values():
		if not record is Dictionary: return "Invalid source carrier record."
		var spell := DataLoader.get_spell(str(record.get("spell_id", "")))
		var declared: Array = []
		for effect in spell.get("effects", []):
			if effect.get("type", "") == "grant_source_benefits": declared = effect.get("benefits", [])
		if record.has("source_benefits") or not declared.is_empty():
			var caster_id := str(record.get("caster_id", ""))
			var prefix := "spell:%s:" % caster_id
			var identity := str(record.get("source_id", ""))
			var serial := identity.trim_prefix(prefix)
			var self_cast := caster_id == str(dto.get("character_id", ""))
			if caster_id.is_empty() or not identity.begins_with(prefix) or not serial.is_valid_int() or str(int(serial)) != serial or int(serial) < 1 or (self_cast and int(serial) > int(dto.get("spell_cast_serial", 0))):
				return "Saved source carrier has an invalid cast identity."
			var expected := resolved_benefits(declared, int(record.get("slot_level", spell.get("level", 1))), int(spell.get("level", 1)))
			if not benefits_error(record.get("source_benefits")).is_empty() or record.get("source_benefits") != expected or int(record.get("remaining_seconds", 0)) > int(spell.get("duration_seconds", 0)) or record.get("concentration") != spell.get("concentration", false) or record.get("conditions", []) != []:
				return "Saved source benefits differ from the owned cast definition."
			if record.has("recipient_id") and str(record.get("recipient_id", "")) != str(dto.get("character_id", "")):
				return "Saved source carrier recipient does not match the character."
			if bool(record.get("concentration", false)) and self_cast and (dto.get("spell_concentration", {}).get("effect_source", "") != identity or dto.get("spell_concentration", {}).get("spell_id", "") != spell.get("id", "")):
				return "Saved source carrier lacks its matching concentration."
	var concentration: Dictionary = dto.get("spell_concentration", {})
	var conc_spell := DataLoader.get_spell(str(concentration.get("spell_id", "")))
	if SharedSpell.has_effect(conc_spell, "grant_source_benefits") and str(conc_spell.get("target", "self")) == "self":
		var held: Dictionary = dto.get("spell_effects", {}).get(str(concentration.get("effect_source", "")), {})
		if not bool(held.get("concentration", false)) or held.get("spell_id", "") != concentration.get("spell_id", "") or held.get("caster_id", "") != dto.get("character_id", ""):
			return "Saved concentration lacks its matching self-cast source carrier."
	return ""

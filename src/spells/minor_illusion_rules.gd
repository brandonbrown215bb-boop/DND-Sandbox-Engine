## Combat-grid marker for any spell with an `illusion` block in its JSON
## ({forms, rounds, prompt}; range and concentration come from the spell).
## Each observer who looks into it separately can see through it: one Investigation
## check per observer against the caster's spell save DC, or by touching it.
class_name MinorIllusionRules
extends RefCounted

const RANGE_HEXES := 6 # 30 feet.
const DURATION_ROUNDS := 10 # One minute at six seconds per round.
const IMAGE_MAX_CUBE_FEET := 5
const FORMS := ["sound", "image", "image_and_sound"]


## "" when the spell's illusion block is usable.
static func content_error(spell: Dictionary) -> String:
	var block: Variant = spell.get("illusion")
	if not block is Dictionary: return "illusion must be an object."
	var forms: Variant = block.get("forms")
	if not forms is Array or forms.is_empty() or forms.any(func(f): return str(f) not in FORMS): return "illusion forms must be some of %s." % ", ".join(FORMS)
	var rounds: Variant = block.get("rounds")
	if not (rounds is int or (rounds is float and rounds == floorf(rounds))) or int(rounds) < 1 or int(rounds) > 14400: return "illusion rounds must be 1-14400."
	if str(block.get("prompt", "")).strip_edges().is_empty(): return "illusion needs a prompt."
	return ""


static func is_illusion(spell: Dictionary) -> bool:
	return spell.has("illusion") and content_error(spell).is_empty()


static func create_illusion(position: Vector2i, caster_id: String, caster_name: String, form: String, description: String, cast_round: int, spell: Dictionary, save_dc: int = 0) -> Dictionary:
	if not is_illusion(spell) or form not in spell.illusion.forms or description.strip_edges().is_empty():
		return {}
	var spell_id := str(spell.get("id", ""))
	var rules: Dictionary = spell.illusion
	return {
		"position": [position.x, position.y],
		"caster_id": caster_id,
		"caster_name": caster_name,
		"form": form,
		"description": description.strip_edges(),
		"cast_round": cast_round,
		"rounds_remaining": int(rules["rounds"]),
		"spell_id": spell_id,
		"save_dc": save_dc,
		"discovered_by": [],
	}


static func tick(illusion: Dictionary) -> Dictionary:
	var updated := illusion.duplicate(true)
	updated["rounds_remaining"] = maxi(0, int(updated.get("rounds_remaining", 0)) - 1)
	return {"active": int(updated["rounds_remaining"]) > 0, "illusion": updated}


static func seen_through_by(illusion: Dictionary, observer_id: String) -> bool:
	return observer_id in illusion.get("discovered_by", [])


## One observer's Investigation total against the illusion's DC. Success is remembered for that observer only.
static func investigate(illusion: Dictionary, observer_id: String, check_total: int) -> bool:
	if seen_through_by(illusion, observer_id): return true
	if check_total < int(illusion.get("save_dc", 0)): return false
	var seen: Array = illusion.get("discovered_by", []).duplicate()
	seen.append(observer_id)
	illusion["discovered_by"] = seen
	return true


## Touching or walking into the image shows it isn't there (sounds can't be touched).
static func touch(illusion: Dictionary, observer_id: String) -> bool:
	if str(illusion.get("form", "")) == "sound": return false
	return investigate(illusion, observer_id, int(illusion.get("save_dc", 0)))


# --- Creature illusions (Disguise Self / Phantasmal Force) ------------------

static func _entity_id(entity) -> String:
	if entity is Character: return entity.character_id
	if entity is Dictionary: return str(entity.get("id", entity.get("combat_id", "")))
	return str(entity)


## First active SpellEffects record on `target` that carries `observer_inspection`.
static func disguise_record(target) -> Dictionary:
	var records := SpellEffects.records(target)
	for source_id in records:
		var record: Variant = records[source_id]
		if record is Dictionary and record.get("observer_inspection") is Dictionary:
			var conds: Array = record.get("conditions", [])
			if conds.is_empty() or conds.any(func(c): return CombatAction.has_condition(target, str(c))):
				return {"source_id": str(source_id), "record": record}
	return {}


## True when `observer` (an entity or observer_id String) has seen through `target`'s disguise.
static func has_seen_through_disguise(target, observer) -> bool:
	var found := disguise_record(target)
	if found.is_empty(): return true
	var record: Dictionary = found["record"]
	var obs_id := _entity_id(observer)
	if obs_id == str(record.get("caster_id", "")) or obs_id in record.get("discovered_by", []):
		return true
	if (observer is Character or observer is Dictionary) and CombatAction.has_condition(observer, "truesight"):
		return true
	return false


static func _mark_disguise_discovered(record: Dictionary, observer_id: String) -> void:
	var seen: Array = record.get("discovered_by", []).duplicate()
	if observer_id not in seen:
		seen.append(observer_id)
	record["discovered_by"] = seen


## Study action to inspect a disguised creature (ability/skill check vs caster's spell save DC).
## Per-observer disbelief: only the inspecting observer learns it is an illusion.
static func inspect_disguise(target, observer, check_total: int = -1) -> Dictionary:
	var found := disguise_record(target)
	if found.is_empty(): return {"seen_through": false, "reason": "no_disguise"}
	var record: Dictionary = found["record"]
	var obs_id := _entity_id(observer)
	if obs_id in record.get("discovered_by", []):
		return {"seen_through": true, "reason": "already_known", "observer_id": obs_id, "dc": int(record.get("save_dc", 10))}
	if (observer is Character or observer is Dictionary) and CombatAction.has_condition(observer, "truesight"):
		_mark_disguise_discovered(record, obs_id)
		return {"seen_through": true, "reason": "truesight", "observer_id": obs_id, "dc": int(record.get("save_dc", 10))}
	var dc := int(record.get("save_dc", 10))
	var rule: Dictionary = record["observer_inspection"]
	var total := check_total
	if total < 0:
		if observer is Character:
			total = int(EventResolver.resolve_skill_check(observer, {"ability": str(rule.ability), "skill": str(rule.skill), "dc": dc, "use_primal_knowledge": false}).get("total", 0))
		elif observer is Dictionary:
			total = int(EventResolver.resolve_monster_ability_check(observer, str(rule.ability), str(rule.skill), dc).get("total", 0))
	var succeeded := total >= dc
	if succeeded:
		_mark_disguise_discovered(record, obs_id)
	return {"seen_through": succeeded, "reason": "investigation" if succeeded else "failed_check", "observer_id": obs_id, "total": total, "dc": dc}


## Physical inspection of a disguise whose data declares `physical_reveals: true`.
## Reveals the illusion to that observer only without requiring an Investigation check.
static func physically_inspect_disguise(target, observer) -> Dictionary:
	var found := disguise_record(target)
	if found.is_empty(): return {"seen_through": false, "reason": "no_disguise"}
	var record: Dictionary = found["record"]
	var obs_id := _entity_id(observer)
	if not bool(record["observer_inspection"].get("physical_reveals", false)):
		return {"seen_through": false, "reason": "physical_holds", "observer_id": obs_id}
	_mark_disguise_discovered(record, obs_id)
	return {"seen_through": true, "reason": "physical_inspection", "observer_id": obs_id}


## Dismisses a caster's own dismissible disguise source early.
static func dismiss_disguise(caster: Character, target = null) -> Dictionary:
	var holder = target if target != null else caster
	if caster == null or holder == null: return {"dismissed": false, "reason": "no_target"}
	var found := disguise_record(holder)
	if found.is_empty(): return {"dismissed": false, "reason": "no_disguise"}
	var record: Dictionary = found["record"]
	if not bool(record["observer_inspection"].get("dismissible", false)):
		return {"dismissed": false, "reason": "not_dismissible"}
	if str(record.get("caster_id", "")) != caster.character_id:
		return {"dismissed": false, "reason": "not_caster"}
	var source_id := str(found["source_id"])
	SpellEffects.remove(holder, source_id, "dismissed", {"caster_id": caster.character_id})
	return {"dismissed": true, "source_id": source_id}


## True when `observer` can perceive a `target_only_perception` illusion on `target`
## (only the affected target itself perceives a mind-rooted phantasm).
static func can_perceive_phantasm(target, observer) -> bool:
	var target_id := _entity_id(target)
	var obs_id := _entity_id(observer)
	for source_id in SpellEffects.records(target):
		var record: Variant = SpellEffects.records(target)[source_id]
		if record is Dictionary and bool(record.get("target_only_perception", false)):
			var conds: Array = record.get("conditions", [])
			if conds.is_empty() or conds.any(func(c): return CombatAction.has_condition(target, str(c))):
				return not target_id.is_empty() and obs_id == target_id
	return false


## True when a located `turn_start_damage` phantasm is within `anchor_range_feet`
## of the affected entity's current hex (or when no anchor was recorded).
static func phantasm_in_range(entity, record: Dictionary, entity_hex: Variant = null) -> bool:
	var tick: Variant = record.get("turn_start_damage", {})
	if not tick is Dictionary or not tick.has("anchor_range_feet") or not record.has("anchor_hex"):
		return true
	var anchor_raw: Variant = record["anchor_hex"]
	if not anchor_raw is Array or anchor_raw.size() != 2:
		return true
	var anchor := Vector2i(int(anchor_raw[0]), int(anchor_raw[1]))
	var pos: Variant = entity_hex
	if pos == null and entity is Dictionary:
		pos = entity.get("hex_position", null)
	if not pos is Vector2i:
		return true
	return HexUtils.get_distance(pos, anchor) * 5 <= int(tick["anchor_range_feet"])

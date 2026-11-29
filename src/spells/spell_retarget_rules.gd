## Shared `retarget` (SC-20): a single-target Concentration spell whose target
## dropped to 0 HP can be moved to a new creature the caster can see within the
## spell's range, for the declared action cost. The Concentration, its source
## record (remaining time, rider data) and the original payment carry over; the
## move never recasts or pays a slot. Hunter's Mark declares it; Hex can reuse it.
class_name SpellRetargetRules
extends RefCounted


## The concentrating spell's definition when it declares `retarget`, else {}.
static func spell_for(caster: Character) -> Dictionary:
	if caster == null: return {}
	var spell := DataLoader.get_spell(str(caster.concentrating_on.get("spell_id", "")))
	return spell if spell.get("retarget") is Dictionary and SharedSpell.retarget_error(spell).is_empty() else {}


static func granted_conditions(spell: Dictionary) -> Array[String]:
	var conditions: Array[String] = []
	for effect in spell.get("effects", []):
		if effect is Dictionary and str(effect.get("type", "")) == "grant_condition" and not str(effect.get("condition", "")).is_empty():
			conditions.append(str(effect.condition))
	return conditions


static func _down(target) -> bool:
	if target == null: return true
	if target is Character: return target.current_hp <= 0 or target.is_dead()
	return int(target.get("current_hp", 0)) <= 0 or not bool(target.get("is_alive", true))


## True when the move is open: no live creature still holds this source.
static func open(caster: Character) -> bool:
	if spell_for(caster).is_empty(): return false
	var source := str(caster.concentrating_on.get("effect_source", ""))
	if source.is_empty(): return false
	for target in caster.concentrating_on.get("targets", []):
		if not _down(target) and SpellEffects.records(target).has(source): return false
	return true


static func action_cost(caster: Character) -> String:
	return str(spell_for(caster).get("retarget", {}).get("action_cost", "bonus_action"))


## Why this creature can't take the mark ("" when it can). `can_see` and
## `distance_feet` come from the host's live board.
static func target_error(caster: Character, target, can_see: bool, distance_feet: int) -> String:
	var spell := spell_for(caster)
	if spell.is_empty(): return "You are not concentrating on a spell you can move."
	if target == null or _down(target): return "Choose a creature that still has Hit Points."
	if target is Character and target == caster: return "Choose another creature."
	if not can_see: return "You must see the new target."
	if distance_feet < 0 or distance_feet > int(spell.get("range", 0)) * 5: return "The new target is out of range."
	return ""


## Move the source to `new_target`. `known_targets` are the host's creatures
## (old holders may already be gone from concentrating_on). Paying is the host's job.
static func move(caster: Character, new_target, known_targets: Array) -> Dictionary:
	var spell := spell_for(caster)
	if spell.is_empty() or not open(caster): return {"success": false, "message": "%s can move only after its target drops to 0 Hit Points." % str(spell.get("name", "The spell"))}
	var source := str(caster.concentrating_on.get("effect_source", ""))
	var holders: Array = []
	var template: Dictionary = {}
	for target in caster.concentrating_on.get("targets", []) + known_targets + [caster]:
		if target == null or target in holders: continue
		var record: Dictionary = SpellEffects.records(target).get(source, {})
		if record.is_empty(): continue
		holders.append(target)
		if template.is_empty() or target != caster: template = record.duplicate(true)
	if template.is_empty(): template = caster.spell_effects.get(source, {}).duplicate(true)
	if template.is_empty(): return {"success": false, "message": "The spell's source record is gone."}
	template["source_id"] = source
	template.erase("recipient_id")
	template["conditions"] = []
	# A caster-chosen condition (Hex's ability) rides on the record; fixed ones come from the definition.
	var moved_conditions: Array[String] = granted_conditions(spell)
	if moved_conditions.is_empty() and not str(template.get("granted_condition", "")).is_empty(): moved_conditions = [str(template.granted_condition)]
	var rider: Variant = template.get("damage_rider", null)
	var find_skills: Variant = template.get("find_advantage_skills", null)
	for holder in holders:
		if not (holder is Character and holder == caster): SpellEffects.remove(holder, source, "retargeted")
	for condition in moved_conditions:
		SpellEffects.grant(new_target, template, condition)
	var record: Dictionary = SpellEffects.records(new_target).get(source, {})
	if record.is_empty(): return {"success": false, "message": "The new target can't be marked."}
	if rider != null: record["damage_rider"] = rider
	if find_skills != null: record["find_advantage_skills"] = find_skills
	if not moved_conditions.is_empty(): record["granted_condition"] = moved_conditions[0]
	caster.concentrating_on["targets"] = [new_target]
	var name: String = new_target.character_name if new_target is Character else str(new_target.get("name", "the target"))
	var message := "%s moves %s to %s." % [caster.character_name, str(spell.get("name", "the mark")), name]
	var revealed := CombatAction.revealed_target_traits(caster, new_target)
	if bool(revealed.get("known", false)):
		message += " %s reveals %s." % [" and ".join(revealed.get("sources", [])), str(revealed.get("summary", ""))]
	return {"success": true, "message": message, "target": new_target}

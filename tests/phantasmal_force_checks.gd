## Phantasmal Force as shared data (2026-12-07): INT save, a target-only
## "phantasm" that deals 2d8 psychic once a round while Concentration lasts,
## and an INT (Investigation) Study check that ends it. A renamed copy works.
## Limits: the damage lands at the start of the target's turn (not the caster's)
## and doesn't check distance to a placed 10-foot cube.
class_name PhantasmalForceChecks
extends RefCounted

const P := "Phantasmal Force: "


static func _record(target, spell_id: String) -> Dictionary:
	for source in SpellEffects.records(target):
		if str(SpellEffects.records(target)[source].get("spell_id", "")) == spell_id: return SpellEffects.records(target)[source]
	return {}


static func _cast(caster: Character, target, spell: Dictionary) -> Dictionary:
	var paid := spell.duplicate(true)
	if SpellEffects.manages(paid): paid["_effect_cast"] = SpellEffects.begin_cast(caster, paid)
	return CombatAction.resolve_spell(caster, target, paid, false, {}, [], 2, 6)


static func run(check: Callable) -> void:
	var spell := DataLoader.get_spell("phantasmal_force")
	check.call(SharedSpell.uses(spell) and SharedSpell.content_error(spell).is_empty() and SpellSupport.is_available(spell), P + "loads as available shared data (%s)" % SharedSpell.content_error(spell))
	var wizard := ConversionBatch002Checks.actor("pf_wizard", "wizard", 3)
	var dupe := HuntersMarkChecks.monster("pf_dupe", Vector2i(2, 0))
	dupe["saving_throw_bonuses"] = {"INT": -100}
	var cast := _cast(wizard, dupe, spell)
	var record := _record(dupe, "phantasmal_force")
	check.call(bool(cast.get("success", false)) and CombatAction.has_condition(dupe, "phantasm") and int(dupe.current_hp) == 200, P + "a failed INT save leaves a phantasm and no damage yet (%s)" % str(cast.get("message", "")))
	check.call(record.get("turn_start_damage", {}).get("damage", "") == "2d8" and record.get("turn_start_damage", {}).get("damage_type", "") == "psychic", P + "the phantasm ticks 2d8 psychic")
	var escape_source := CombatState._record_escape_source(dupe)
	check.call(record.get("escape_check", {}).get("ability", "") == "INT" and record.get("escape_check", {}).get("skill", "") == "Investigation" and str(SpellEffects.records(dupe).get(escape_source, {}).get("spell_id", "")) == "phantasmal_force", P + "the Study check is an INT (Investigation) escape on the phantasm's source")
	var sharp := HuntersMarkChecks.monster("pf_sharp", Vector2i(2, 0))
	sharp["saving_throw_bonuses"] = {"INT": 100}
	_cast(wizard, sharp, spell)
	check.call(not CombatAction.has_condition(sharp, "phantasm"), P + "a successful save leaves nothing")
	var restrained := DataLoader.get_spell("ensnaring_strike").duplicate(true)
	var bad := spell.duplicate(true)
	bad["effects"][0]["escape_check"] = {"ability": "CHA", "skill": "Persuasion"}
	check.call(not SharedSpell.content_error(bad).is_empty() and not restrained.is_empty(), P + "escape checks still refuse an unsupported ability")
	var copy := spell.duplicate(true)
	copy["id"] = "pf_renamed_mind_trap"
	copy["name"] = "Mind Trap"
	DataLoader.spells[copy.id] = copy
	var other := HuntersMarkChecks.monster("pf_other", Vector2i(2, 0))
	other["saving_throw_bonuses"] = {"INT": -100}
	_cast(wizard, other, DataLoader.get_spell(copy.id))
	check.call(CombatAction.has_condition(other, "phantasm") and not _record(other, copy.id).get("escape_check", {}).is_empty(), P + "a renamed copy works the same")
	DataLoader.spells.erase(copy.id)

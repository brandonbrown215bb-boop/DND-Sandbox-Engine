## Conversion batch 003: Mind Spike and Lesser Restoration as shared data.
## Mind Spike's failed save grants a per-caster known location
## (caster_knows_location); Lesser Restoration ends one chosen condition
## from remove_condition.condition_options.
class_name ConversionBatch003Checks
extends RefCounted

const P := "Conversion 003: "


static func _resolve(caster: Character, target, spell_id: String, extra: Dictionary = {}) -> Dictionary:
	var spell := DataLoader.get_spell(spell_id).duplicate(true)
	spell.merge(extra, true)
	return CombatAction.resolve_spell(caster, target, spell, false, {}, [], int(spell.get("level", 1)), 5)


static func run(check: Callable) -> void:
	for id in ["mind_spike", "lesser_restoration"]:
		var spell := DataLoader.get_spell(id)
		check.call(SharedSpell.uses(spell) and SharedSpell.content_error(spell).is_empty() and SpellSupport.is_available(spell), P + "%s loads as available shared data" % id)
	_mind_spike(check)
	_lesser_restoration(check)
	print("CONVERSION_BATCH_003_CHECKS_COMPLETE")


static func _mind_spike(check: Callable) -> void:
	var caster := ConversionBatch002Checks.actor("c003_spiker", "wizard", 5)
	var other := ConversionBatch002Checks.actor("c003_other", "wizard", 5)
	var g := PerceptionChecks.grid()
	var failed := PerceptionChecks.target()
	failed["id"] = "c003_failed"
	failed["saving_throw_bonuses"] = {"WIS": -100}
	var r := _resolve(caster, failed, "mind_spike")
	check.call(bool(r.get("success", false)) and int(failed.current_hp) < 200 and int(failed.current_hp) >= 200 - 24 and CombatAction.has_condition(failed, "location_known"), P + "Mind Spike failed save deals 3d8 Psychic and marks the target (hp=%d)" % int(failed.current_hp))
	check.call(CombatAction.knows_location_by_source(caster, failed) and not CombatAction.knows_location_by_source(other, failed), P + "only the caster knows the marked creature's location")
	failed["conditions"]["invisible"] = 10
	var here := Vector2i.ZERO
	var there: Vector2i = failed.hex_position
	check.call(CombatPerception.can_see_target(caster, failed, here, there, g) and not CombatPerception.can_see_target(other, failed, here, there, g), P + "Invisible gives the marked creature no benefit against the caster only")
	failed["conditions"]["hidden"] = 10
	check.call(CombatPerception.can_locate_target(caster, failed, here, there, g), P + "the marked creature can't be hidden from the caster")
	var saved := PerceptionChecks.target()
	saved["id"] = "c003_saved"
	saved["saving_throw_bonuses"] = {"WIS": 100}
	_resolve(caster, saved, "mind_spike")
	check.call(int(saved.current_hp) < 200 and int(saved.current_hp) >= 200 - 12 and not CombatAction.has_condition(saved, "location_known") and not CombatAction.knows_location_by_source(caster, saved), P + "a successful save takes half damage and leaves no location knowledge (hp=%d)" % int(saved.current_hp))
	var upcast := PerceptionChecks.target()
	upcast["id"] = "c003_upcast"
	upcast["saving_throw_bonuses"] = {"WIS": -100}
	var up := DataLoader.get_spell("mind_spike").duplicate(true)
	CombatAction.resolve_spell(caster, upcast, up, false, {}, [], 4, 5)
	check.call(200 - int(upcast.current_hp) >= 5, P + "a level-4 Mind Spike rolls 5d8 (lost=%d)" % (200 - int(upcast.current_hp)))
	g.free()


static func _lesser_restoration(check: Callable) -> void:
	var cleric := ConversionBatch002Checks.actor("c003_cleric", "cleric", 3)
	var patient := ConversionBatch002Checks.actor("c003_patient", "fighter", 3)
	patient.add_condition("poisoned", 10)
	patient.add_condition("blinded", 10)
	_resolve(cleric, patient, "lesser_restoration", {"_chosen_condition": "poisoned"})
	check.call(not patient.has_condition("poisoned") and patient.has_condition("blinded"), P + "Lesser Restoration ends only the chosen condition")
	_resolve(cleric, patient, "lesser_restoration", {"_chosen_condition": "deafened"})
	check.call(patient.has_condition("blinded"), P + "choosing a condition the target lacks ends nothing else")
	_resolve(cleric, patient, "lesser_restoration", {"_chosen_condition": "prone"})
	check.call(patient.has_condition("blinded"), P + "a condition outside the list is refused")
	var spell := DataLoader.get_spell("lesser_restoration")
	check.call(SharedSpell.condition_choice_removes(spell) and SharedSpell.condition_choices(spell) == ["blinded", "deafened", "paralyzed", "poisoned"] and str(spell.casting_time) == "bonus_action" and int(spell.range) == 1, P + "Lesser Restoration is a Bonus Action touch with the four SRD conditions")

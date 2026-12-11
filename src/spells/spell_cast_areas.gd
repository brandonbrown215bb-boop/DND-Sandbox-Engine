## Area-spell creation after target resolution.
class_name SpellCastAreas
extends RefCounted

static func _create_spell_cast_areas(cast: SpellCastContext) -> void:
	var prior_zones: Array = cast.areas.active_spell_zones.keys()
	if bool(cast.spell.get("dispels_darkness_in_area", false)):
		# The burst still resolves if its sphere contains no creatures; it can
		# independently dispel overlapping magical Darkness.
		cast.successful = not cast.interrupted
		if cast.successful:
			var dispelled := SpellZoneTerrain.dispel_darkness_in_area(cast.areas, cast.targets)
			if dispelled > 0:
				cast.hud.add_log("%s dispels %d magical Darkness area%s." % [str(cast.spell.get("name", "The spell")), dispelled, "" if dispelled == 1 else "s"])
	if str(cast.spell.get("id", "")) == "beacon_of_hope" and cast.targets.is_empty():
		cast.successful = true
	# A shared zone is a valid cast even when no creature starts in it.
	if SharedZones.has_zone(cast.spell) and not cast.interrupted:
		cast.successful = true
	SpellEffects.reconcile(SpellEncounterLifecycle._casters(cast), cast.areas._spell_effect_targets())
	if SharedZones.has_zone(cast.spell) and cast.successful:
		await SharedZones.create(cast)
	for id in cast.areas.active_spell_zones:
		if id in prior_zones: continue
		var zone: Dictionary = cast.areas.active_spell_zones[id]
		if zone.has("save_dc"): zone["save_dc"] = SpellPermissionRules.save_dc(cast.caster, cast.spell)
		if bool(zone.get("shared_zone", false)):
			zone["spellcasting_ability"] = SpellPermissionRules.selected_ability(cast.spell, cast.caster.get_spellcasting_ability())



	if cast.caster.concentrating_on.get("spell_id", "") == cast.spell.get("id", "") and cast.caster.concentrating_on.has("save_dc"):
		cast.caster.concentrating_on["save_dc"] = SpellPermissionRules.save_dc(cast.caster, cast.spell)

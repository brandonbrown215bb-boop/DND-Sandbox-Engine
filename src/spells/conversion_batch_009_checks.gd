## Conversion batch 009 (combat one-offs, part 2): Feather Fall, Enlarge/Reduce,
## Fear, Blink and Gaseous Form as shared data with generic markers.
class_name ConversionBatch009Checks
extends RefCounted

const P := "Conversion 009: "
const IDS := ["feather_fall", "enlarge/reduce", "fear", "blink", "gaseous_form"]


static func run(check: Callable) -> void:
	for id in IDS:
		var spell := DataLoader.get_spell(id)
		check.call(SharedSpell.uses(spell) and SharedSpell.content_error(spell).is_empty() and SpellSupport.is_available(spell), P + "%s loads as available shared data (%s)" % [id, SharedSpell.content_error(spell)])
	_validation(check)
	_enlarge_reduce(check)
	_fear(check)
	_blink(check)
	_gaseous(check)
	_feather_fall(check)
	print("CONVERSION_BATCH_009_CHECKS_COMPLETE")


static func _cast(caster: Character, target, spell_id: String, choice: String = "", slot: int = 0) -> Dictionary:
	SpellEffects.end_concentration(caster, caster.concentrating_on.get("targets", []))
	var spell := DataLoader.get_spell(spell_id).duplicate(true)
	if not choice.is_empty(): spell["_chosen_condition"] = choice
	caster.concentrating_on = {"spell_id": spell_id, "effects": [], "targets": [target]}
	var result := CombatAction.resolve_spell(caster, target, spell, false, {}, [], maxi(slot, int(spell.get("level", 1))), 5)
	for source in SpellEffects.records(target):
		if str(SpellEffects.records(target)[source].get("spell_id", "")) == spell_id: caster.concentrating_on["effect_source"] = str(source)
	return result


static func _validation(check: Callable) -> void:
	var blink := DataLoader.get_spell("blink").duplicate(true)
	blink["effects"][0]["turn_end_roll"]["min"] = 9
	check.call(not SharedSpell.content_error(blink).is_empty(), P + "turn_end_roll refuses a minimum above its die")
	var fear := DataLoader.get_spell("fear").duplicate(true)
	fear.erase("repeat_save")
	check.call(not SharedSpell.content_error(fear).is_empty(), P + "repeat_save_out_of_sight needs a repeat_save")
	var renamed := DataLoader.get_spell("gaseous_form").duplicate(true)
	renamed["id"] = "fixture:c009_mist"
	check.call(SharedSpell.content_error(renamed).is_empty(), P + "a renamed gaseous definition validates without an ID branch")


static func _enlarge_reduce(check: Callable) -> void:
	var wizard := ConversionBatch002Checks.actor("c009_sizer", "wizard", 5)
	var fighter := ConversionBatch002Checks.actor("c009_big", "fighter", 5)
	var size := PhysicalFactsRules.get_size(fighter)
	var cast := _cast(wizard, fighter, "enlarge/reduce", "enlarge")
	check.call(bool(cast.get("success", false)) and fighter.has_condition("enlarge") and PhysicalFactsRules.get_size(fighter) == "large" and size == "medium", P + "Enlarge makes a willing Medium ally Large without a save")
	check.call(CombatAction.save_has_advantage(fighter, "STR") and fighter.has_ability_check_advantage("STR") and not CombatAction.save_has_advantage(fighter, "WIS"), P + "Enlarge gives Advantage on STR checks and saves only")
	var shrinker := ConversionBatch002Checks.actor("c009_shrinker", "wizard", 5)
	var goblin := HuntersMarkChecks.monster("c009_small", Vector2i(1, 0))
	goblin["size"] = "small"
	goblin["saving_throw_bonuses"] = {"CON": -100}
	_cast(shrinker, goblin, "enlarge/reduce", "reduce")
	check.call(CombatAction.has_condition(goblin, "reduce") and PhysicalFactsRules.get_size(goblin) == "tiny" and CombatAction.save_has_disadvantage(goblin, "STR") and CombatAction.check_has_marker_disadvantage(goblin, "STR"), P + "a failed CON save Reduces the Small goblin to Tiny with STR Disadvantage")
	var sturdy := HuntersMarkChecks.monster("c009_sturdy", Vector2i(1, 0))
	sturdy["saving_throw_bonuses"] = {"CON": 100}
	_cast(ConversionBatch002Checks.actor("c009_shrinker2", "wizard", 5), sturdy, "enlarge/reduce", "reduce")
	check.call(not CombatAction.has_condition(sturdy, "reduce"), P + "an unwilling creature's successful CON save means no effect")
	var big_damage := []
	var small_damage := []
	var plain := ConversionBatch002Checks.actor("c009_plain", "fighter", 5)
	var weapon := {"id": "c009_club", "name": "Test Club", "type": "weapon", "damage": "1", "damage_type": "bludgeoning", "properties": []}
	for _i in 6:
		var t := HuntersMarkChecks.monster("c009_dummy", Vector2i(1, 0))
		var hit := CombatAction.resolve_weapon_attack(fighter, t, weapon.duplicate(true), true, false, {})
		if bool(hit.get("hit", false)): big_damage.append(200 - int(t.current_hp))
		var t2 := HuntersMarkChecks.monster("c009_dummy2", Vector2i(1, 0))
		var hit2 := CombatAction.resolve_weapon_attack(plain, t2, weapon.duplicate(true), true, false, {})
		if bool(hit2.get("hit", false)): small_damage.append(200 - int(t2.current_hp))
	check.call(not big_damage.is_empty() and not small_damage.is_empty() and big_damage.max() > small_damage.min(), P + "an enlarged weapon deals extra 1d4 damage (%s vs %s)" % [str(big_damage), str(small_damage)])
	SpellEffects.end_concentration(wizard, [fighter])
	check.call(not fighter.has_condition("enlarge") and PhysicalFactsRules.get_size(fighter) == "medium", P + "ending Concentration restores normal size")


static func _fear(check: Callable) -> void:
	var bard := ConversionBatch002Checks.actor("c009_scary", "bard", 5)
	var goblin := HuntersMarkChecks.monster("c009_scared", Vector2i(1, 0))
	goblin["saving_throw_bonuses"] = {"WIS": -100}
	goblin["held_items"] = ["scimitar"]
	_cast(bard, goblin, "fear")
	check.call(CombatAction.has_condition(goblin, "frightened") and CombatAction.has_marker(goblin, "flees_source") and bool(goblin.get("drop_held_items_pending", false)), P + "a failed WIS save Frightens the goblin, makes it flee and drop what it holds")
	check.call(bool(DataLoader.get_spell("fear").get("repeat_save_out_of_sight", false)) and SpellEncounterLifecycle.sees_record_caster(null, goblin, {}), P + "the repeat save waits until the goblin is out of the caster's sight (no host: treated as in sight)")


static func _blink(check: Callable) -> void:
	var wizard := ConversionBatch002Checks.actor("c009_blinker", "wizard", 5)
	var cast := CombatAction.resolve_spell(wizard, wizard, DataLoader.get_spell("blink").duplicate(true), false, {}, [], 3, 0)
	var record: Dictionary = {}
	for source in wizard.spell_effects:
		if str(wizard.spell_effects[source].get("spell_id", "")) == "blink": record = wizard.spell_effects[source]
	check.call(bool(cast.get("success", false)) and wizard.has_condition("blinking") and record.get("turn_end_roll", {}).get("condition", "") == "ethereal", P + "Blink marks the caster with a d6 4+ Ethereal roll each turn end")
	var goblin := HuntersMarkChecks.monster("c009_seeker", Vector2i(1, 0))
	wizard.add_condition("ethereal", 1)
	check.call(CombatPerception.on_other_plane(goblin, wizard) and not CombatPerception.on_other_plane(wizard, wizard), P + "an Ethereal creature is on another plane from the goblin")
	wizard.remove_condition("ethereal")


static func _gaseous(check: Callable) -> void:
	var wizard := ConversionBatch002Checks.actor("c009_mister", "wizard", 5)
	var rogue := ConversionBatch002Checks.actor("c009_mist", "rogue", 5)
	_cast(wizard, rogue, "gaseous_form")
	check.call(rogue.has_condition("gaseous") and rogue.movement_speed_feet("walk") == 0 and rogue.movement_speed_feet("fly") == 10 and PhysicalFactsRules.has_hover(rogue), P + "Gaseous Form leaves only a hovering 10-foot Fly Speed")
	check.call(rogue.resist_damage(10, "slashing") == 5 and rogue.resist_damage(10, "fire") == 10 and CombatAction.is_immune_to_condition(rogue, "prone") and CombatAction.save_has_advantage(rogue, "CON") and not CombatAction.save_has_advantage(rogue, "WIS"), P + "the mist resists physical damage, can't be Prone and has Advantage on STR/DEX/CON saves")
	var goblin := HuntersMarkChecks.monster("c009_mist_target", Vector2i(1, 0))
	var swing := CombatAction.resolve_weapon_attack(rogue, goblin, {"id": "dagger", "type": "weapon", "damage": "1d4", "damage_type": "piercing", "properties": ["finesse"]}, true, false, {})
	var spell := CombatAction.resolve_spell(rogue, goblin, DataLoader.get_spell("fire_bolt").duplicate(true), false, {}, [], 0, 5)
	check.call(bool(swing.get("refused", false)) and not bool(spell.get("success", true)) and int(goblin.current_hp) == 200, P + "a gaseous creature can't attack or cast spells")
	rogue.take_damage(rogue.current_hp + 5)
	CombatAction._end_damage_broken_spell_effects(rogue, true)
	check.call(not rogue.has_condition("gaseous"), P + "dropping to 0 HP ends Gaseous Form")


static func _feather_fall(check: Callable) -> void:
	var wizard := ConversionBatch002Checks.actor("c009_feather", "sorcerer", 3)
	var known: Array = wizard.feature_choices.get(wizard.get_spellcasting_feature_id(), []).duplicate()
	if "feather_fall" not in known: known.append("feather_fall")
	wizard.feature_choices[wizard.get_spellcasting_feature_id()] = known
	wizard.refresh_spell_selection_from_choices()
	var ally := ConversionBatch002Checks.actor("c009_faller", "fighter", 3)
	var event := ReactionTriggers.make_event("on_creature_falls", wizard, ally, 30, true)
	var offers := ReactionTriggers.offers(wizard, event).filter(func(o): return str(o.id) == "feather_fall")
	check.call(offers.size() == 1, P + "a seen ally falling within 60 feet offers Feather Fall")
	if offers.is_empty(): return
	var paid := ReactionTriggers.confirm(wizard, offers[0], event, true, SpellPermissionRules.payment_choices(wizard, "feather_fall")[0])
	var cast := CombatAction.resolve_spell(wizard, ally, paid.spell, false, {}, [], 1, 30)
	check.call(bool(cast.get("success", false)) and ally.has_condition("feather_falling") and not wizard.reaction_available, P + "Feather Fall spends the Reaction and slows the ally's fall")
	wizard.reaction_available = true
	check.call(ReactionTriggers.offers(wizard, ReactionTriggers.make_event("on_creature_falls", wizard, ally, 65, true)).filter(func(o): return str(o.id) == "feather_fall").is_empty(), P + "no Feather Fall beyond 60 feet")

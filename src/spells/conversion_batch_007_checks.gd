## Conversion batch 007 (action economy): Haste and Slow as shared data with
## hasted/slowed time markers, a Haste action cost and an on-end lethargy.
class_name ConversionBatch007Checks
extends RefCounted

const P := "Conversion 007: "


static func _cast(caster: Character, target, spell_id: String) -> void:
	SpellEffects.end_concentration(caster, caster.concentrating_on.get("targets", []))
	var spell := DataLoader.get_spell(spell_id).duplicate(true)
	caster.concentrating_on = {"spell_id": spell_id, "effects": [], "targets": [target]}
	CombatAction.resolve_spell(caster, target, spell, false, {}, [], 3, 5)
	for source in SpellEffects.records(target):
		if str(SpellEffects.records(target)[source].get("spell_id", "")) == spell_id: caster.concentrating_on["effect_source"] = str(source)


static func run(check: Callable) -> void:
	for id in ["haste", "slow"]:
		var spell := DataLoader.get_spell(id)
		check.call(SharedSpell.uses(spell) and SharedSpell.content_error(spell).is_empty() and SpellSupport.is_available(spell), P + "%s loads as available shared data" % id)
	_haste(check)
	_slow(check)
	print("CONVERSION_BATCH_007_CHECKS_COMPLETE")


static func _haste(check: Callable) -> void:
	var wizard := ConversionBatch002Checks.actor("c007_hastener", "wizard", 5)
	var fighter := ConversionBatch002Checks.actor("c007_hasted", "fighter", 5)
	var ac := fighter.get_ac()
	var speed := fighter.get_speed()
	_cast(wizard, fighter, "haste")
	check.call(fighter.has_condition("hasted") and fighter.get_ac() == ac + 2 and fighter.get_speed() == speed * 2 and CombatAction.save_has_advantage(fighter, "DEX") and not CombatAction.save_has_advantage(fighter, "STR"), P + "Haste gives +2 AC, double Speed and Advantage on DEX saves (AC %d->%d, speed %d->%d)" % [ac, fighter.get_ac(), speed, fighter.get_speed()])
	var budget := CombatTurnBudget.new()
	budget.reset(fighter, [])
	check.call(budget.can_spend("hasted_action") and "hasted_action" in OrdinaryActionRules.substitute_costs(fighter, "dash") and "hasted_action" in OrdinaryActionRules.substitute_costs(fighter, "utilize") and not "hasted_action" in OrdinaryActionRules.substitute_costs(fighter, "dodge"), P + "the Haste action is offered only for Dash, Disengage, Hide and Utilize (not Dodge)")
	check.call(budget.spend("hasted_action") and not budget.can_spend("hasted_action") and budget.can_spend("action") and budget.can_spend("bonus_action"), P + "spending the Haste action leaves the normal Action and Bonus Action")
	SpellEffects.end_concentration(wizard, [fighter])
	check.call(not fighter.has_condition("hasted") and fighter.get_ac() == ac and CombatAction.is_incapacitated(fighter) and fighter.get_speed() == 0, P + "when Haste ends the target is Incapacitated with Speed 0 (lethargy)")
	fighter.tick_conditions()
	check.call(not CombatAction.is_incapacitated(fighter) and fighter.get_speed() == speed, P + "the lethargy ends at the end of its next turn")
	var later := ConversionBatch002Checks.actor("c007_cleared", "fighter", 5)
	_cast(wizard, later, "haste")
	SpellEffects.finish_encounter([wizard], [later])
	check.call(not CombatAction.is_incapacitated(later), P + "encounter cleanup ends Haste without leaving lethargy behind")


static func _slow(check: Callable) -> void:
	var wizard := ConversionBatch002Checks.actor("c007_slower", "wizard", 5)
	var goblin := HuntersMarkChecks.monster("c007_slowed", Vector2i(1, 0))
	goblin["armor_class"] = 15
	goblin["speed"] = 6
	goblin["saving_throw_bonuses"] = {"WIS": -100, "DEX": 3}
	_cast(wizard, goblin, "slow")
	check.call(CombatAction.has_condition(goblin, "slowed") and SpellEffects.effective_ac(goblin, 15) == 13 and FighterRules.monster_speed(goblin) == 3 and CombatAction.blocks_opportunity_attack(goblin), P + "a failed save Slows the goblin: -2 AC, half Speed, no opportunity attacks")
	check.call(int(BarbarianRules.roll_monster_save_result(goblin, "DEX").get("modifier", 0)) == 1, P + "the Slowed goblin takes -2 on DEX saves (+3 -> +1)")
	var fighter := ConversionBatch002Checks.actor("c007_slow_fighter", "fighter", 5)
	var budget := CombatTurnBudget.new()
	_cast(wizard, fighter, "slow")
	if not fighter.has_condition("slowed"): fighter.add_condition("slowed", -1)
	budget.reset(fighter, [])
	check.call(not fighter.reaction_available and CombatAction.has_marker(fighter, "single_attack") and CombatAction.has_marker(fighter, "somatic_failure"), P + "a Slowed character has no Reaction, one attack and Somatic risk")
	budget.spend("bonus_action")
	check.call(not budget.can_spend("action") and not budget.can_spend("magic_action"), P + "after a Bonus Action a Slowed character has no Action left")
	budget.reset(fighter, [])
	budget.spend("action")
	check.call(not budget.can_spend("bonus_action"), P + "after an Action a Slowed character has no Bonus Action left")

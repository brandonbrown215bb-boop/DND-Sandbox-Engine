## Conversion batch 005 (granted actions): Hex, Expeditious Retreat, Dragon's
## Breath, Call Lightning and Flame Blade as shared data.
class_name ConversionBatch005Checks
extends RefCounted

const P := "Conversion 005: "


## Direct resolution doesn't own Concentration, so mirror SpellCastReactions.
static func _cast(caster: Character, target, spell_id: String, slot: int, extra: Dictionary = {}) -> Dictionary:
	SpellEffects.end_concentration(caster, caster.concentrating_on.get("targets", []))
	var spell := DataLoader.get_spell(spell_id).duplicate(true)
	spell.merge(extra, true)
	spell["_selected_spell_slot_level"] = slot
	caster.concentrating_on = {"spell_id": spell_id, "effects": [], "targets": [] if (target is Character and target == caster) else [target]}
	var result := CombatAction.resolve_spell(caster, target, spell, false, {}, [], slot, 5)
	for source in SpellEffects.records(target):
		var record: Dictionary = SpellEffects.records(target)[source]
		if str(record.get("caster_id", "")) == SpellEffects.caster_id(caster) and str(record.get("spell_id", "")) == spell_id:
			caster.concentrating_on["effect_source"] = str(source)
	SpellGrantedActions.capture(caster, spell, slot)
	return result


static func run(check: Callable) -> void:
	for id in ["hex", "expeditious_retreat", "dragons_breath", "call_lightning", "flame_blade"]:
		var spell := DataLoader.get_spell(id)
		check.call(SharedSpell.uses(spell) and SharedSpell.content_error(spell).is_empty() and SpellSupport.is_available(spell), P + "%s loads as available shared data" % id)
	_hex(check)
	_expeditious_retreat(check)
	_dragons_breath(check)
	_call_lightning(check)
	_flame_blade(check)
	print("CONVERSION_BATCH_005_CHECKS_COMPLETE")


static func _hex(check: Callable) -> void:
	var warlock := ConversionBatch002Checks.actor("c005_hexer", "warlock", 5)
	var other := ConversionBatch002Checks.actor("c005_other", "fighter", 5)
	var victim := HuntersMarkChecks.monster("c005_hexed", Vector2i(1, 0))
	_cast(warlock, victim, "hex", 1, {"_chosen_condition": "hexed_wis"})
	check.call(CombatAction.has_condition(victim, "hexed_wis") and CombatAction.check_has_marker_disadvantage(victim, "WIS") and not CombatAction.save_has_disadvantage(victim, "WIS") and not CombatAction.check_has_marker_disadvantage(victim, "STR"), P + "Hex gives Disadvantage on the chosen ability's checks only, not its saves")
	var hit := HuntersMarkChecks.weapon_hit(warlock, victim)
	var necrotic: Array = hit.get("damage_components", []).filter(func(c): return str(c.get("type", "")) == "necrotic")
	check.call(not hit.is_empty() and necrotic.size() == 1 and int(necrotic[0].get("value", 0)) >= 1, P + "the hexer's weapon hit adds 1d6 Necrotic (%s)" % str(necrotic))
	var other_hit := HuntersMarkChecks.weapon_hit(other, victim)
	check.call(other_hit.get("damage_components", []).filter(func(c): return str(c.get("type", "")) == "necrotic").is_empty(), P + "another attacker's hit adds nothing")
	victim["current_hp"] = 0
	victim["is_alive"] = false
	var next := HuntersMarkChecks.monster("c005_next", Vector2i(2, 0))
	var moved := SpellRetargetRules.move(warlock, next, [victim, next])
	check.call(bool(moved.get("success", false)) and CombatAction.has_condition(next, "hexed_wis") and str(SpellRetargetRules.action_cost(warlock)) == "bonus_action", P + "moving Hex carries the chosen ability to the new creature")
	SpellEffects.end_concentration(warlock, warlock.concentrating_on.get("targets", []))


static func _expeditious_retreat(check: Callable) -> void:
	var wizard := ConversionBatch002Checks.actor("c005_runner", "wizard", 3)
	check.call(not "bonus_action" in OrdinaryActionRules.substitute_costs(wizard, "dash"), P + "without the spell, Dash has no Bonus Action cost")
	var r := _cast(wizard, wizard, "expeditious_retreat", 1)
	check.call(wizard.has_condition("fleet_footed") and "bonus_action" in OrdinaryActionRules.substitute_costs(wizard, "dash") and not "bonus_action" in OrdinaryActionRules.substitute_costs(wizard, "dodge") and str(r.get("message", "")).contains("Dash"), P + "Expeditious Retreat grants Dash (only) as a Bonus Action; outside a turn host the immediate Dash is reported, not taken")
	SpellEffects.end_concentration(wizard, [])
	check.call(not "bonus_action" in OrdinaryActionRules.substitute_costs(wizard, "dash"), P + "ending Concentration removes the Bonus Action Dash")


static func _dragons_breath(check: Callable) -> void:
	var wizard := ConversionBatch002Checks.actor("c005_dragon_caster", "wizard", 5)
	var ally := ConversionBatch002Checks.actor("c005_breather", "fighter", 5)
	_cast(wizard, ally, "dragons_breath", 3, {"damage_type": "cold"})
	var entries := SpellGrantedActions.available(ally)
	check.call(ally.has_condition("breath_weapon") and entries.size() == 1 and SpellGrantedActions.available(wizard).is_empty(), P + "Dragon's Breath gives the touched creature, not the caster, its breath action")
	var payload := SpellGrantedActions.entry_payload(entries[0]) if not entries.is_empty() else {}
	check.call(str(payload.get("damage_type", "")) == "cold" and str(payload.get("target", "")) == "cone" and int(payload.get("_save_dc_override", 0)) == SpellPermissionRules.save_dc(wizard, DataLoader.get_spell("dragons_breath")) and int(payload.get("_selected_spell_slot_level", 0)) == 3 and str(entries[0].cost) == "magic_action", P + "the breath is a Magic action Cone of the chosen type at the caster's DC and level-3 slot")
	check.call(SpellDamageRolls.spell_damage_formula(ally, payload, 3).contains("1d6"), P + "a level-3 breath adds 1d6 (%s)" % SpellDamageRolls.spell_damage_formula(ally, payload, 3))
	SpellEffects.end_concentration(wizard, [ally])
	check.call(SpellGrantedActions.available(ally).is_empty(), P + "the breath ends with the caster's Concentration")


static func _call_lightning(check: Callable) -> void:
	var druid := ConversionBatch002Checks.actor("c005_stormcaller", "druid", 5)
	var target := HuntersMarkChecks.monster("c005_struck", Vector2i(3, 0))
	target["saving_throw_bonuses"] = {"DEX": -100}
	_cast(druid, target, "call_lightning", 4)
	var struck := 200 - int(target.current_hp)
	check.call(struck >= 4 and struck <= 40, P + "the casting bolt deals 4d10 Lightning at slot 4 (lost=%d)" % struck)
	var entries := SpellGrantedActions.available(druid)
	check.call(entries.size() == 1 and int(entries[0].slot) == 4 and str(entries[0].cost) == "magic_action", P + "the caster can call another bolt with a Magic action at the captured slot")
	var payload := SpellGrantedActions.entry_payload(entries[0]) if not entries.is_empty() else {}
	check.call(str(payload.get("damage", "")) == "3d10" and str(payload.get("target", "")) == "area" and payload.get("components", ["x"]).is_empty() and not bool(payload.get("concentration", true)), P + "the bolt payload repeats the spell's own area save without components or Concentration")
	SpellEffects.end_concentration(druid, [])
	druid.concentrating_on = {}
	check.call(SpellGrantedActions.available(druid).is_empty(), P + "no bolts after Concentration ends")


static func _flame_blade(check: Callable) -> void:
	var druid := ConversionBatch002Checks.actor("c005_blade", "druid", 5)
	_cast(druid, druid, "flame_blade", 2)
	var entries := SpellGrantedActions.available(druid)
	check.call(entries.size() == 1 and SpellGrantedActions.label(entries[0]) == "Flame Blade attack", P + "Flame Blade offers its attack on the casting turn")
	var payload := SpellGrantedActions.entry_payload(entries[0]) if not entries.is_empty() else {}
	var modifier := druid.ability_scores.get_ability_modifier(druid.get_spellcasting_ability())
	check.call(str(payload.get("attack_type", "")) == "melee_spell" and int(payload.get("range", 0)) == 1 and SpellDamageRolls.spell_damage_formula(druid, payload, 2) == "3d6 + %d" % modifier, P + "the blade is a melee spell attack for 3d6 + the spellcasting modifier (%s)" % SpellDamageRolls.spell_damage_formula(druid, payload, 2))
	var target := HuntersMarkChecks.monster("c005_burned", Vector2i(1, 0))
	target["armor_class"] = -100
	CombatAction.resolve_spell(druid, target, payload, false, {}, [], 2, 5)
	var burned := 200 - int(target.current_hp)
	check.call(burned >= 3 + modifier and burned <= 36 + modifier, P + "a blade hit deals 3d6 (doubled on a crit) + modifier Fire (lost=%d)" % burned)
	SpellEffects.end_concentration(druid, [])
	druid.concentrating_on = {}

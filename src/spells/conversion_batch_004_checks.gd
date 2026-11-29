## Conversion batch 004: Dispel Magic (shared end_spells) and Vampiric Touch
## (ordered attack + heal-from-damage, shared repeat_attack).
class_name ConversionBatch004Checks
extends RefCounted

const P := "Conversion 004: "


static func _bless(caster: Character, target, slot: int) -> String:
	CombatAction.resolve_spell(caster, target, DataLoader.get_spell("bless").duplicate(true), false, {}, [], slot, 5)
	for source in SpellEffects.records(target):
		if str(SpellEffects.records(target)[source].get("caster_id", "")) == SpellEffects.caster_id(caster): return str(source)
	return ""


static func _dispel(caster: Character, target, slot: int) -> Dictionary:
	return CombatAction.resolve_spell(caster, target, DataLoader.get_spell("dispel_magic").duplicate(true), false, {}, [], slot, 5)


static func run(check: Callable) -> void:
	for id in ["dispel_magic", "vampiric_touch"]:
		var spell := DataLoader.get_spell(id)
		check.call(SharedSpell.uses(spell) and SharedSpell.content_error(spell).is_empty() and SpellSupport.is_available(spell), P + "%s loads as available shared data" % id)
	_dispel_magic(check)
	_vampiric_touch(check)
	print("CONVERSION_BATCH_004_CHECKS_COMPLETE")


static func _dispel_magic(check: Callable) -> void:
	var low_caster := ConversionBatch002Checks.actor("c004_low", "cleric", 5)
	var high_caster := ConversionBatch002Checks.actor("c004_high", "cleric", 9)
	var wizard := ConversionBatch002Checks.actor("c004_dispeller", "wizard", 5)
	var patient := ConversionBatch002Checks.actor("c004_patient", "fighter", 5)
	var low := _bless(low_caster, patient, 1)
	var high := _bless(high_caster, patient, 4)
	check.call(not low.is_empty() and not high.is_empty() and int(SpellEffects.records(patient)[low].get("cast_level", 0)) == 1 and int(SpellEffects.records(patient)[high].get("cast_level", 0)) == 4, P + "effect records keep the level each spell was cast at")
	FighterChecks._seed_die(20, 1)
	_dispel(wizard, patient, 3)
	check.call(not SpellEffects.records(patient).has(low) and SpellEffects.records(patient).has(high), P + "Dispel Magic ends a level-1 spell and a failed check keeps the level-4 one")
	FighterChecks._seed_die(20, 20)
	_dispel(wizard, patient, 3)
	check.call(not SpellEffects.records(patient).has(high) and not patient.has_condition("blessed"), P + "a passed DC 14 spellcasting check ends the level-4 spell")
	var again := _bless(high_caster, patient, 4)
	FighterChecks._seed_die(20, 1)
	_dispel(wizard, patient, 4)
	check.call(not again.is_empty() and not SpellEffects.records(patient).has(again), P + "a level-4 Dispel Magic ends a level-4 spell without a check")
	var bare := ConversionBatch002Checks.actor("c004_bare", "fighter", 5)
	var r := _dispel(wizard, bare, 3)
	check.call(bool(r.get("success", false)) and str(r.get("message", "")).contains("No spell"), P + "dispelling a creature with no spells reports that nothing ends")


static func _vampiric_touch(check: Callable) -> void:
	var wizard := ConversionBatch002Checks.actor("c004_vampire", "wizard", 5)
	wizard.current_hp = 1
	var target := HuntersMarkChecks.monster("c004_victim", Vector2i(1, 0))
	target["armor_class"] = -100
	var r := CombatAction.resolve_spell(wizard, target, DataLoader.get_spell("vampiric_touch").duplicate(true), false, {}, [], 3, 5)
	var dealt := 200 - int(target.current_hp)
	check.call(bool(r.get("success", false)) and dealt >= 3 and dealt <= 18 and wizard.current_hp == 1 + dealt / 2, P + "Vampiric Touch deals 3d6 Necrotic and heals half the damage dealt (dealt=%d hp=%d)" % [dealt, wizard.current_hp])
	var resistant := HuntersMarkChecks.monster("c004_resistant", Vector2i(1, 0))
	resistant["armor_class"] = -100
	resistant["damage_resistances"] = ["necrotic"]
	wizard.current_hp = 1
	CombatAction.resolve_spell(wizard, resistant, DataLoader.get_spell("vampiric_touch").duplicate(true), false, {}, [], 3, 5)
	var resisted := 200 - int(resistant.current_hp)
	check.call(wizard.current_hp == 1 + resisted / 2, P + "healing reads the damage actually dealt after resistance (dealt=%d hp=%d)" % [resisted, wizard.current_hp])
	# Granted repeat: not on the casting turn, then once on a later turn, with no slot spent.
	var spell := DataLoader.get_spell("vampiric_touch")
	wizard.concentrating_on = {"spell_id": "vampiric_touch", "effects": [], "targets": []}
	SpellGrantedActions.capture(wizard, spell, 4)
	check.call(SpellGrantedActions.available(wizard).is_empty(), P + "the repeat attack isn't offered on the casting turn")
	CombatAction.advance_combat_turn(wizard)
	var entries := SpellGrantedActions.available(wizard)
	check.call(entries.size() == 1 and str(entries[0].cost) == "magic_action" and int(entries[0].slot) == 4 and SpellGrantedActions.label(entries[0]) == "Vampiric Touch again", P + "a later turn offers Vampiric Touch again for a Magic action at the captured slot")
	var slots_before := wizard.spell_slots.duplicate(true)
	var again := HuntersMarkChecks.monster("c004_again", Vector2i(1, 0))
	again["armor_class"] = -100
	wizard.current_hp = 1
	var payload := SpellGrantedActions.entry_payload(entries[0])
	check.call(SpellGrantedActions.commit(wizard, payload) and bool(payload.get("_granted_action", false)) and payload.get("components", ["x"]).is_empty() and not bool(payload.get("concentration", true)) and str(payload.casting_time) == "action", P + "the payload costs a Magic action with no components or new Concentration")
	CombatAction.resolve_spell(wizard, again, payload, false, {}, [], 4, 5)
	var repeat_dealt := 200 - int(again.current_hp)
	check.call(repeat_dealt >= 4 and repeat_dealt <= 24 and wizard.current_hp == 1 + repeat_dealt / 2 and wizard.spell_slots == slots_before, P + "the repeat rolls 4d6 at the captured slot, heals, and spends no slot (dealt=%d)" % repeat_dealt)
	check.call(SpellGrantedActions.available(wizard).is_empty() and not SpellGrantedActions.commit(wizard, payload), P + "the repeat is once per turn")
	wizard.concentrating_on = {}
	check.call(SpellGrantedActions.available(wizard).is_empty(), P + "ending Concentration closes the repeat")

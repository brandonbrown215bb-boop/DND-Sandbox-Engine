## Conversion batch 008 (combat one-offs): Hideous Laughter's damage-triggered
## repeat save, Hellish Rebuke's reaction, post-hit smites (Searing, Shining,
## Ensnaring Strike) and Mirror Image decoys as shared data.
class_name ConversionBatch008Checks
extends RefCounted

const P := "Conversion 008: "
const IDS := ["tashas_hideous_laughter", "hellish_rebuke", "searing_smite", "shining_smite", "ensnaring_strike", "mirror_image"]


static func run(check: Callable) -> void:
	for id in IDS:
		var spell := DataLoader.get_spell(id)
		check.call(SharedSpell.uses(spell) and SharedSpell.content_error(spell).is_empty() and SpellSupport.is_available(spell), P + "%s loads as available shared data (%s)" % [id, SharedSpell.content_error(spell)])
	_validation(check)
	_laughter(check)
	_rebuke(check)
	_smites(check)
	_mirror_image(check)
	print("CONVERSION_BATCH_008_CHECKS_COMPLETE")


static func _validation(check: Callable) -> void:
	var smite := DataLoader.get_spell("searing_smite").duplicate(true)
	smite["casting_time"] = "action"
	check.call(not SharedSpell.content_error(smite).is_empty(), P + "after_hit requires a Bonus Action single-target cast")
	var tick := DataLoader.get_spell("searing_smite").duplicate(true)
	tick["effects"][0]["turn_start_damage"]["then_save"] = "LUCK"
	check.call(not SharedSpell.content_error(tick).is_empty(), P + "turn_start_damage refuses an unknown save ability")
	var laugh := DataLoader.get_spell("tashas_hideous_laughter").duplicate(true)
	laugh.erase("repeat_save")
	check.call(not SharedSpell.content_error(laugh).is_empty(), P + "repeat_save_on_damage needs a repeat_save")
	var renamed := DataLoader.get_spell("mirror_image").duplicate(true)
	renamed["id"] = "fixture:c008_decoys"
	check.call(SharedSpell.content_error(renamed).is_empty(), P + "a renamed decoy definition validates without an ID branch")


static func _laughter(check: Callable) -> void:
	var wizard := ConversionBatch002Checks.actor("c008_laugher", "wizard", 5)
	var goblin := HuntersMarkChecks.monster("c008_laughing", Vector2i(1, 0))
	goblin["saving_throw_bonuses"] = {"WIS": -100}
	ConversionBatch007Checks._cast(wizard, goblin, "tashas_hideous_laughter")
	check.call(CombatAction.has_condition(goblin, "prone") and CombatAction.is_incapacitated(goblin), P + "a failed WIS save leaves the goblin Prone and Incapacitated")
	check.call(not CombatAction.stand_after_power_word_heal(goblin) and CombatAction.has_condition(goblin, "prone"), P + "a laughing creature can't end Prone on itself")
	CombatAction.resolve_spell_damage_occurrence(goblin, 3, "fire", wizard)
	var saves := CombatAction.last_damage_repeat_saves.duplicate()
	check.call(saves.size() == 1 and not bool(saves[0].get("saved", true)) and CombatAction.is_incapacitated(goblin), P + "taking damage triggers another WIS save; a failure keeps the spell (%s)" % str(saves))
	goblin["saving_throw_bonuses"] = {"WIS": 100}
	CombatAction.resolve_spell_damage_occurrence(goblin, 3, "fire", wizard)
	check.call(bool(CombatAction.last_damage_repeat_saves[0].get("saved", false)) and not CombatAction.is_incapacitated(goblin) and CombatAction.has_condition(goblin, "prone"), P + "a successful damage save ends the spell; Prone remains until the creature stands")
	var spell := DataLoader.get_spell("tashas_hideous_laughter")
	check.call(int(spell.get("upcast", {}).get("additional_targets_per_level", 0)) == 1 and bool(spell.get("repeat_save_on_damage", {}).get("advantage", false)), P + "higher slots add a target; damage-triggered saves have Advantage")


static func _rebuke(check: Callable) -> void:
	var w := Batch065Checks.warlock("c008_rebuker")
	var fid := w.get_spellcasting_feature_id()
	var chosen: Array = w.feature_choices.get(fid, []).duplicate()
	if "hellish_rebuke" not in chosen: chosen.append("hellish_rebuke")
	w.feature_choices[fid] = chosen
	w.refresh_spell_selection_from_choices()
	var goblin := HuntersMarkChecks.monster("c008_rebuked", Vector2i(2, 0))
	goblin["saving_throw_bonuses"] = {"DEX": -100}
	var event := ReactionTriggers.make_event("on_damaged_by_creature", w, goblin, 30, true)
	var offers := ReactionTriggers.offers(w, event).filter(func(o): return str(o.id) == "hellish_rebuke")
	check.call(offers.size() == 1, P + "taking damage from a seen goblin within 60 feet offers Hellish Rebuke")
	if offers.is_empty(): return
	var choices := SpellPermissionRules.payment_choices(w, "hellish_rebuke")
	var paid := ReactionTriggers.confirm(w, offers[0], event, true, choices[0])
	var hp := int(goblin.current_hp)
	var cast := CombatAction.resolve_spell(w, goblin, paid.spell, false, {}, [], int(paid.get("slot_level", 1)), 30)
	check.call(bool(cast.get("success", false)) and int(goblin.current_hp) < hp and not w.reaction_available, P + "the rebuke spends the Reaction and burns the goblin (%d -> %d)" % [hp, int(goblin.current_hp)])
	var far := ReactionTriggers.make_event("on_damaged_by_creature", w, goblin, 65, true)
	w.reaction_available = true
	check.call(ReactionTriggers.offers(w, far).filter(func(o): return str(o.id) == "hellish_rebuke").is_empty(), P + "no rebuke beyond 60 feet")


static func _paid(caster: Character, id: String, slot: int) -> Dictionary:
	var spell := DataLoader.get_spell(id).duplicate(true)
	spell["_after_hit_paid"] = true
	spell["_selected_spell_slot_level"] = slot
	if SpellEffects.manages(spell): spell["_effect_cast"] = SpellEffects.begin_cast(caster, spell)
	return spell


static func _smites(check: Callable) -> void:
	var paladin := ConversionBatch002Checks.actor("c008_paladin", "paladin", 5)
	var goblin := HuntersMarkChecks.monster("c008_smitten", Vector2i(1, 0))
	var plain := CombatAction.resolve_spell(paladin, goblin, DataLoader.get_spell("searing_smite").duplicate(true), false, {}, [], 1, 5)
	check.call(not bool(plain.get("success", false)) and int(goblin.current_hp) == 200, P + "a smite can't be cast from the spell menu without a hit (%s)" % str(plain.get("message", "")))
	var searing := CombatAction.resolve_spell(paladin, goblin, _paid(paladin, "searing_smite", 2), false, {}, [], 2, 0)
	var record: Dictionary = {}
	for source in SpellEffects.records(goblin):
		if str(SpellEffects.records(goblin)[source].get("spell_id", "")) == "searing_smite": record = SpellEffects.records(goblin)[source]
	check.call(bool(searing.get("success", false)) and int(goblin.current_hp) < 200 and CombatAction.has_condition(goblin, "ignited") and record.get("turn_start_damage", {}).get("then_save", "") == "CON" and int(record.get("tick_slot_level", 0)) == 2, P + "Searing Smite adds fire damage and ignites the target with a CON-save tick at the paid slot")
	var shining_target := HuntersMarkChecks.monster("c008_shining", Vector2i(1, 0))
	var shining := CombatAction.resolve_spell(paladin, shining_target, _paid(paladin, "shining_smite", 2), false, {}, [], 2, 0)
	check.call(bool(shining.get("success", false)) and int(shining_target.current_hp) < 200 and CombatAction.has_condition(shining_target, "outlined") and CombatAction.is_outlined_for(shining_target, paladin) and not CombatAction.is_invisible(shining_target), P + "Shining Smite adds radiant damage; attacks against the target have Advantage")
	var ranger := ConversionBatch002Checks.actor("c008_ranger", "ranger", 5)
	var brute := HuntersMarkChecks.monster("c008_ensnared", Vector2i(1, 0))
	brute["saving_throw_bonuses"] = {"STR": -100}
	var ensnare := CombatAction.resolve_spell(ranger, brute, _paid(ranger, "ensnaring_strike", 1), false, {}, [], 1, 0)
	var vines: Dictionary = {}
	for source in SpellEffects.records(brute):
		if str(SpellEffects.records(brute)[source].get("spell_id", "")) == "ensnaring_strike": vines = SpellEffects.records(brute)[source]
	check.call(bool(ensnare.get("success", false)) and CombatAction.has_condition(brute, "restrained") and int(brute.current_hp) == 200 and vines.has("escape_check") and vines.get("turn_start_damage", {}).get("damage_type", "") == "piercing", P + "Ensnaring Strike Restrains on a failed STR save with an escape check and a piercing tick, no damage on the hit")
	var large := HuntersMarkChecks.monster("c008_large", Vector2i(1, 0))
	large["size"] = "large"
	check.call(PhysicalFactsRules.get_size(large).to_lower() in DataLoader.get_spell("ensnaring_strike").get("save_advantage_sizes", []), P + "a Large target is in the save-Advantage sizes")


static func _mirror_image(check: Callable) -> void:
	var wizard := ConversionBatch002Checks.actor("c008_mirror", "wizard", 5)
	var cast := CombatAction.resolve_spell(wizard, wizard, DataLoader.get_spell("mirror_image").duplicate(true), false, {}, [], 2, 0)
	var goblin := HuntersMarkChecks.monster("c008_attacker", Vector2i(1, 0))
	check.call(bool(cast.get("success", false)) and wizard.has_condition("mirror_images"), P + "Mirror Image creates three duplicates")
	CombatAction.test_decoy_rolls = [1, 2, 1]
	var miss := CombatAction.resolve_decoy_hit(wizard, goblin, 5)
	CombatAction.test_decoy_rolls = [1, 4, 2]
	var hit := CombatAction.resolve_decoy_hit(wizard, goblin, 5)
	check.call(not bool(miss.get("diverted", true)) and bool(hit.get("diverted", false)) and int(hit.get("remaining", 0)) == 2, P + "no d6 of 3+ hits you; any 3+ hits a duplicate instead and destroys it")
	goblin["conditions"]["blinded"] = 1
	var blind := CombatAction.resolve_decoy_hit(wizard, goblin, 5)
	goblin["conditions"].erase("blinded")
	goblin["senses"] = {"truesight": 30}
	var seer := CombatAction.resolve_decoy_hit(wizard, goblin, 5)
	goblin.erase("senses")
	check.call(bool(blind.get("unaffected", false)) and bool(seer.get("unaffected", false)), P + "a Blinded attacker or one with Truesight in range ignores the duplicates")
	CombatAction.test_decoy_rolls = [6, 6, 5]
	CombatAction.resolve_decoy_hit(wizard, goblin, 5)
	CombatAction.resolve_decoy_hit(wizard, goblin, 5)
	CombatAction.test_decoy_rolls.clear()
	check.call(not wizard.has_condition("mirror_images") and SpellEffects.records(wizard).values().all(func(r): return str(r.get("spell_id", "")) != "mirror_image"), P + "the spell ends when the last duplicate is destroyed")

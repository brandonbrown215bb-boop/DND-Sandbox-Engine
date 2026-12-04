## CXM-19: Guiding Bolt, Divine Favor and marks run on shared data, not spell IDs.
class_name RiderChecks
extends RefCounted

static func run(check: Callable) -> void:
	var bolt := DataLoader.get_spell("guiding_bolt")
	var bolt_effect: Dictionary = bolt.get("effects", [{}])[0]
	check.call(str(bolt.get("execution", "")) == "shared" and str(bolt_effect.get("condition", "")) == "guided" and bool(bolt_effect.get("on_spell_hit", false)) and str(bolt_effect.get("expiry", {}).get("boundary", "")) == "caster_turn_end", "CXM-19 Guiding Bolt loads as shared data marking the target on a hit until the end of the caster's next turn")
	var target := ClericChecks.monster("goblin")
	target["conditions"]["guided"] = 2
	check.call(CombatAction.consume_attack_against_markers(target) and not CombatAction.has_condition(target, "guided") and not CombatAction.consume_attack_against_markers(target), "CXM-19 a guided target grants Advantage to one attack roll, then the marker is used up")
	target["conditions"]["guiding_bolt"] = 2
	check.call(CombatAction.consume_attack_against_markers(target) and not CombatAction.has_condition(target, "guiding_bolt"), "CXM-19 a legacy saved guiding_bolt marker still grants and spends its Advantage")
	var paladin := Batch031Checks._character("rider_paladin")
	var favor := DataLoader.get_spell("divine_favor")
	check.call(str(favor.get("execution", "")) == "shared" and CombatAction.holder_weapon_riders(paladin).is_empty(), "CXM-19 Divine Favor loads as shared data and grants nothing before it is cast")
	var cast := CombatAction.resolve_spell(paladin, paladin, favor.duplicate(true))
	var riders := CombatAction.holder_weapon_riders(paladin)
	check.call(cast.get("success", false) and riders.size() == 1 and riders[0].formula == "1d4" and riders[0].type == "radiant", "CXM-19 casting Divine Favor gives the caster's weapon hits one 1d4 Radiant packet: %s" % str(riders))
	CombatAction.resolve_spell(paladin, paladin, favor.duplicate(true))
	check.call(CombatAction.holder_weapon_riders(paladin).size() == 1, "CXM-19 a second Divine Favor cast doesn't stack a second rider")
	var renamed := favor.duplicate(true)
	renamed["id"] = "fixture:sunblade_prayer"
	renamed["effects"][0]["holder_weapon_damage_rider"]["damage_type"] = "fire"
	check.call(SharedSpell.content_error(renamed).is_empty(), "CXM-19 a renamed holder weapon rider validates without a spell-ID branch")
	var bad := renamed.duplicate(true)
	bad["effects"][0]["holder_weapon_damage_rider"]["trigger"] = "damage"
	check.call(not SharedSpell.content_error(bad).is_empty(), "CXM-19 a holder weapon rider must trigger on an attack-roll hit")
	for source in paladin.spell_effects.keys(): SpellEffects.remove(paladin, str(source), "test")
	check.call(CombatAction.holder_weapon_riders(paladin).is_empty(), "CXM-19 ending Divine Favor removes its weapon rider")
	var marked := ClericChecks.monster("goblin")
	var warlock := Batch031Checks._character("rider_warlock")
	marked["conditions"]["hexed_str"] = 10
	marked["spell_effects"] = {"spell:hex:1": {"caster_id": SpellEffects.caster_id(warlock), "spell_id": "hex", "conditions": ["hexed_str"], "damage_rider": {"dice": "1d6", "damage_type": "necrotic", "label": "Hex", "trigger": "attack_roll_hit"}}}
	check.call(SharedStepExecutor._target_marked_by(marked, warlock).get("value", false) and not SharedStepExecutor._target_marked_by(marked, paladin).get("value", true), "CXM-19 marked_by_actor reads a Hex mark from its own caster only")

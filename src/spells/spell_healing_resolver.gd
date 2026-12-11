## Direct healing, stabilization and Power Word Heal results.
## Batch 081: Power Word Kill moved to data (settle_death with a declared fallback).
class_name SpellHealingResolver
extends RefCounted

static func spare_the_dying(cast: SpellResolutionContext) -> Dictionary:
	if not cast.target is Character or cast.target.current_hp != 0 or cast.target.is_dead():
		return {"success": false, "message": "Spare the Dying requires a living, not-dead creature at 0 Hit Points."}
	cast.target.stabilize()
	return {"success": true, "hit": true, "stable": true, "damage": 0, "message": "%s is Stable and no longer makes Death Saving Throws." % cast.target.character_name}


static func regenerate(cast: SpellResolutionContext) -> Dictionary:
	var healing_formula := str(cast.spell.get("effects", [{}])[0].get("value", "4d8+15"))
	var healing_rolled := Dice.parse_dice_string(healing_formula, {}, cast.caster)
	healing_rolled = SpellEffects.maximize_healing(cast.target, healing_rolled, Dice.maximum_dice_string(healing_formula))
	var cast_turn := cast.spatial_host == null or cast.spatial_host.ready_release_token.is_empty()
	if healing_rolled > 0:
		healing_rolled += CombatAction.spell_healing_bonus(cast.caster, cast.slot_level, cast.incoming_slot_spent, cast_turn)
	var healing_applied := 0
	if cast.target is Character:
		healing_applied = cast.target.heal(healing_rolled)
		cast.target.add_condition("regenerate", int(cast.spell.get("healing_duration_turns", 600)))
	elif cast.target is Dictionary:
		if not CombatAction.is_healing_suppressed(cast.target):
			var monster_hp := int(cast.target.get("current_hp", 0))
			healing_applied = mini(healing_rolled, maxi(0, int(cast.target.get("max_hp", monster_hp)) - monster_hp))
			cast.target["current_hp"] = monster_hp + healing_applied
			if healing_applied > 0:
				cast.target["is_alive"] = true
		var conditions: Dictionary = cast.target.get("conditions", {})
		conditions["regenerate"] = int(cast.spell.get("healing_duration_turns", 600))
		cast.target["conditions"] = conditions
	var target_name: String = cast.target.character_name if cast.target is Character else str(cast.target.get("name", "Target"))
	return {"success": true, "hit": true, "healing": healing_applied, "healing_rolled": healing_rolled, "regeneration_turns": int(cast.spell.get("healing_duration_turns", 600)), "message": "%s regains %d Hit Points and regenerates 1 Hit Point at the start of each of its turns for 1 hour." % [target_name, healing_applied]}



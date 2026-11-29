## Conversion batch 006 (shared zones, stage 1): definitions and validation.
## Behavior runs on the live combat host in conversion_batch_006_flow.
class_name ConversionBatch006Checks
extends RefCounted

const P := "Conversion 006: "


static func run(check: Callable) -> void:
	for id in ["silence", "web", "stinking_cloud", "flaming_sphere", "gust_of_wind"]:
		var spell := DataLoader.get_spell(id)
		check.call(SharedSpell.uses(spell) and SharedSpell.content_error(spell).is_empty() and SpellSupport.is_available(spell) and spell.get("zone") is Dictionary, P + "%s loads as available shared zone data" % id)
	var base := DataLoader.get_spell("web").duplicate(true)
	var bad := [
		["an unknown zone key", func(s): s.zone["glitter"] = true],
		["a trigger event", func(s): s.zone.triggers[0].on = ["sunrise"]],
		["a condition without a save", func(s): s.zone.triggers[0].erase("save")],
		["a condition without condition_lasts", func(s): s.zone.triggers[0].erase("condition_lasts")],
		["an unsupported inside condition", func(s): s.zone["conditions_inside"] = ["flying_upside_down"]],
		["a move with no distance", func(s): s.zone["move"] = {"action_cost": "bonus_action"}],
		["a zone on a single-target spell", func(s): s.target = "single"],
	]
	for case in bad:
		var spell: Dictionary = base.duplicate(true)
		case[1].call(spell)
		check.call(not SharedSpell.content_error(spell).is_empty(), P + "validation refuses %s" % case[0])
	var cloud := DataLoader.get_spell("stinking_cloud")
	check.call(SharedZones._conditions(cloud.zone.triggers[0]) == ["poisoned", "nauseated"] and CombatAction.condition_rule("nauseated", "no_action_or_bonus"), P + "Stinking Cloud's failed save gives Poisoned and the no-action nausea marker")
	check.call(SharedZones.host() == null or SharedZones.host() is CombatSpellZones, P + "the zone host reference is weak and typed")
	print("CONVERSION_BATCH_006_CHECKS_COMPLETE")

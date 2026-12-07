## Spells moved off the native allowlist onto shared data (2026-12-07). Each
## must validate as shared, be castable without SpellSupport.AVAILABLE_SLICES,
## and a renamed copy must validate and be castable the same way (ADR-0018).
class_name NativeConversionChecks
extends RefCounted

const P := "NativeConversion: "
const CONVERTED := ["grease", "spike_growth", "cloud_of_daggers", "fog_cloud", "entangle", "darkness", "sleet_storm",
	"chain_lightning", "fly", "freedom_of_movement", "heal", "spider_climb", "water_walk",
	"blade_ward", "guidance", "jump", "longstrider", "see_invisibility", "shillelagh", "starry_wisp",
	"detect_magic", "darkvision", "true_seeing", "mage_armor",
	"heroism", "barkskin", "levitate",
	"detect_evil_and_good", "detect_poison_and_disease", "protection_from_poison", "resistance",
	"charm_monster", "animal_friendship"]


static func run(check: Callable) -> void:
	for id in CONVERTED:
		var spell := DataLoader.get_spell(id)
		check.call(id not in SpellSupport.AVAILABLE_SLICES and SharedSpell.uses(spell) and SharedSpell.content_error(spell).is_empty() and SpellSupport.is_available(spell), P + "%s is shared data, not allowlisted (%s)" % [id, SharedSpell.content_error(spell)])
		var copy := spell.duplicate(true)
		copy["id"] = "renamed_" + id
		copy["name"] = "Renamed " + str(spell.get("name", id))
		check.call(SharedSpell.content_error(copy).is_empty() and SpellSupport.is_available(copy), P + "a renamed %s validates and is castable" % id)
	# Upcast radius growth reads the data, not the ID.
	var fog := DataLoader.get_spell("fog_cloud").duplicate(true)
	fog["id"] = "renamed_fog"
	check.call(SharedZones._spell_radius_hexes(fog, 3) == SharedZones._spell_radius_hexes(fog, 1) + 8, P + "renamed Fog Cloud grows 20 feet per slot level")
	_movement_copies(check)


## Renamed movement spells grant the same benefits: no ID is consulted.
static func _movement_copies(check: Callable) -> void:
	for pair in [["spider_climb", "climb_ceilings"], ["freedom_of_movement", "escape_nonmagical_restraints"], ["water_walk", "water_walk"]]:
		var spell := DataLoader.get_spell(str(pair[0])).duplicate(true)
		spell["id"] = "renamed_move_" + str(pair[0])
		DataLoader.spells[spell.id] = spell
		var c := Character.new()
		c.initialize("Mover", "human", "wizard", AbilityScores.new(), "gold", {})
		c.character_id = "renamed_mover_" + str(pair[0])
		var cast := SpellEffects.begin_cast(c, spell)
		var benefits: Array = spell.effects[0].benefits
		var granted := SourceBenefitRules.grant(c, cast, benefits)
		var flag := str(pair[1])
		var has := SourceBenefitRules.has_movement_mode(c, flag) or SourceBenefitRules.has_flag(c, flag)
		check.call(granted and has, P + "renamed %s grants %s" % [pair[0], flag])
		if str(pair[0]) == "freedom_of_movement":
			check.call(SourceBenefitRules.ignores_difficult_terrain(c) and c.movement_speed_feet("swim") == c.movement_speed_feet("walk"), P + "renamed Freedom of Movement ignores difficult terrain and swims at walking speed")
		DataLoader.spells.erase(spell.id)

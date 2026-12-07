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
	"charm_monster", "animal_friendship",
	"blight", "mass_cure_wounds", "protection_from_energy", "protection_from_evil_and_good",
	"beacon_of_hope", "enhance_ability",
	"misty_step", "aid", "power_word_stun",
	"goodberry",
	"disintegrate", "sunburst",
	"regenerate", "alter_self",
	"command",
	"cloudkill"]
## Spells moved off the allowlist onto a world-hook data block (not shared execution).
const HOOKED := {"light": "marker", "dancing_lights": "marker", "mage_hand": "marker", "prestidigitation": "marker", "produce_flame": "marker", "purify_food_and_drink": "room_effect", "create_or_destroy_water": "room_effect", "animal_messenger": "max_message_words"}


static func run(check: Callable) -> void:
	for id in CONVERTED:
		var spell := DataLoader.get_spell(id)
		check.call(id not in SpellSupport.AVAILABLE_SLICES and SharedSpell.uses(spell) and SharedSpell.content_error(spell).is_empty() and SpellSupport.is_available(spell), P + "%s is shared data, not allowlisted (%s)" % [id, SharedSpell.content_error(spell)])
		var copy := spell.duplicate(true)
		copy["id"] = "renamed_" + id
		copy["name"] = "Renamed " + str(spell.get("name", id))
		check.call(SharedSpell.content_error(copy).is_empty() and SpellSupport.is_available(copy), P + "a renamed %s validates and is castable" % id)
	for id in HOOKED:
		var hooked := DataLoader.get_spell(id)
		var block := str(HOOKED[id])
		var renamed := hooked.duplicate(true)
		renamed["id"] = "renamed_" + id
		check.call(id not in SpellSupport.AVAILABLE_SLICES and hooked.has(block) and SpellSupport.is_available(hooked) and SpellSupport.is_available(renamed), P + "%s runs from its %s block and a renamed copy is castable" % [id, block])
	check.call(SpellCastMarkers.marker_kind({"marker": {"kind": "hand_flame"}}) == "hand_flame" and not SpellCastMarkers.marker_error({"marker": {"kind": "bogus"}}).is_empty(), P + "marker kinds are read from data and unknown kinds are refused")
	# Upcast radius growth reads the data, not the ID.
	var fog := DataLoader.get_spell("fog_cloud").duplicate(true)
	fog["id"] = "renamed_fog"
	check.call(SharedZones._spell_radius_hexes(fog, 3) == SharedZones._spell_radius_hexes(fog, 1) + 8, P + "renamed Fog Cloud grows 20 feet per slot level")
	_movement_copies(check)
	_protection_copies(check)
	_command_copy(check)


## A renamed Command still gives its one-word order on a failed save.
static func _command_copy(check: Callable) -> void:
	var order := DataLoader.get_spell("command").duplicate(true)
	order["id"] = "renamed_bark_order"
	order["_command_choice"] = "grovel"
	var c := Character.new()
	c.initialize("Orderer", "human", "cleric", AbilityScores.new(), "gold", {})
	c.character_id = "renamed_orderer"
	var foe := {"id": "renamed_order_foe", "name": "Foe", "is_alive": true, "current_hp": 10, "max_hp": 10, "creature_type": "humanoid", "conditions": {}, "condition_sources": {}, "spell_effects": {}, "saving_throw_bonuses": {"WIS": -100}}
	var result := CombatAction.resolve_spell(c, foe, order, false, {}, [], 1, 2)
	check.call(result.get("success", false) and str(foe.get("combat_command", {}).get("action", "")) == "grovel", P + "renamed Command orders a creature that fails its save")


## Renamed Protection spells protect while granted and stop when the source ends.
static func _protection_copies(check: Callable) -> void:
	var energy := DataLoader.get_spell("protection_from_energy").duplicate(true)
	energy["id"] = "renamed_energy_ward"
	energy[str(energy.choice_schema.store_key)] = "fire"
	var evil := DataLoader.get_spell("protection_from_evil_and_good").duplicate(true)
	evil["id"] = "renamed_planar_ward"
	DataLoader.spells[energy.id] = energy
	DataLoader.spells[evil.id] = evil
	var c := Character.new()
	c.initialize("Warded", "human", "fighter", AbilityScores.new(), "gold", {})
	c.character_id = "renamed_warded"
	for spell in [energy, evil]:
		var cast := SpellEffects.begin_cast(c, spell)
		var condition := str(spell.effects[0].condition)
		SpellEffects.grant(c, cast, condition)
		SpellEffectApplication.condition_setup(c, condition, spell)
	check.call(c.resist_damage(10, "fire") == 5 and "fiend" in CombatAction.protected_creature_types_for_target(c), P + "renamed Protection spells grant fire resistance and planar protection")
	for source in SpellEffects.records(c).keys().duplicate():
		SpellEffects.remove(c, str(source), "concentration_ended")
	check.call(c.resist_damage(10, "fire") == 10 and CombatAction.protected_creature_types_for_target(c).is_empty(), P + "ending renamed Protection spells removes both protections")
	DataLoader.spells.erase(energy.id)
	DataLoader.spells.erase(evil.id)
	# Renamed Enhance Ability: the per-target pick is the granted condition.
	var enhance := DataLoader.get_spell("enhance_ability").duplicate(true)
	enhance["id"] = "renamed_knack"
	enhance["_chosen_conditions"] = {c.character_id: "enhanced_dex"}
	var picked := SharedSpell.chosen_condition(enhance.effects[0], enhance, c)
	SpellEffects.grant(c, SpellEffects.begin_cast(c, enhance), picked)
	check.call(picked == "enhanced_dex" and SpellEffectBenefits.has_enhance_ability_advantage(c, "DEX") and not SpellEffectBenefits.has_enhance_ability_advantage(c, "STR"), P + "renamed Enhance Ability grants Advantage on the chosen ability only")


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

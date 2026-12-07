## Spells moved off the native allowlist onto shared data (2026-12-07). Each
## must validate as shared, be castable without SpellSupport.AVAILABLE_SLICES,
## and a renamed copy must validate and be castable the same way (ADR-0018).
class_name NativeConversionChecks
extends RefCounted

const P := "NativeConversion: "
const CONVERTED := ["conjure_fey", "disguise_self", "nystuls_magic_aura", "nondetection", "wind_wall", "grease", "spike_growth", "cloud_of_daggers", "fog_cloud", "entangle", "darkness", "sleet_storm",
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
	"cloudkill",
	"moonbeam",
	"spirit_guardians",
	"black_tentacles",
	"meteor_swarm", "flame_strike", "ice_storm",
	"wall_of_fire",
	"aura_of_life",
	"antilife_shell",
	"plant_growth",
	"resilient_sphere",
	"conjure_woodland_beings",
	"conjure_minor_elementals",
	"conjure_animals",
	"conjure_celestial",
	"conjure_elemental",
	"counterspell"]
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
	await _moonbeam_copy(check)
	_shared_room_save(check)
	await _guardians_copy(check)
	await _tentacles_copy(check)
	await _wall_copy(check)
	await _life_copy(check)
	await _shell_copy(check)
	await _overgrowth_copy(check)
	_sphere_copy(check)
	await _woodland_copy(check)
	await _elementals_copy(check)
	await _pack_copy(check)
	await _pillar_copy(check)
	await _spirit_copy(check)
	_hidden_copy(check)
	_champion_copies(check)
	_monk_sorcerer_copies(check)
	_counterspell_copy(check)
	_aura_mask_copies(check)
	await _fey_copy(check)


## Champion features renamed onto another class still work from their effects.
static func _champion_copies(check: Callable) -> void:
	var subclass := DataLoader.get_subclass("champion")
	var renamed: Array = []
	for feature in _all_feature_dicts(subclass):
		if str(feature.get("id", "")).begins_with("champion_"):
			var copy: Dictionary = feature.duplicate(true)
			copy["id"] = "renamed_" + str(feature.id).trim_prefix("champion_")
			renamed.append(copy)
	var hero := Character.new()
	hero.initialize("Renamed Hero", "human", "rogue", AbilityScores.new())
	hero.character_id = "renamed_hero"
	for copy in renamed: hero.features.append(copy)
	hero.max_hp = 40
	hero.current_hp = 15
	hero.heroic_inspiration = false
	var healed := FighterRules.start_turn(hero)
	check.call(renamed.size() >= 4 and hero.death_save_revive_minimum() == 18 and hero.extra_fighting_styles() == 1 and hero.has_feature_effect("initiative_advantage") and hero.has_feature_effect("move_after_crit"), P + "renamed Champion features keep revive range, extra style, initiative and crit movement")
	check.call(hero.heroic_inspiration and healed == 5 + hero.ability_scores.get_ability_modifier("CON") and hero.current_hp == 15 + healed, P + "renamed Heroic Warrior and Survivor refresh Inspiration and heal while Bloodied")


## Monk and Sorcerer features renamed onto another class work from their effects.
static func _monk_sorcerer_copies(check: Callable) -> void:
	var hero := Character.new()
	hero.initialize("Renamed Adept", "human", "rogue", AbilityScores.new())
	hero.character_id = "renamed_adept"
	var before_type := str(CombatAction.unarmed_attack_profile(hero).get("damage_type", ""))
	var before_energy := CombatAction._damage_reduction_expands_all_types(hero)
	for source in [DataLoader.get_character_class("monk"), DataLoader.get_character_class("sorcerer")]:
		for feature in _all_feature_dicts(source):
			if str(feature.id) in ["monk_empowered_strikes", "monk_deflect_energy", "sorcerer_sorcery_points"]:
				var copy: Dictionary = feature.duplicate(true)
				copy["id"] = "renamed_" + str(feature.id)
				hero.features.append(copy)
	check.call(before_type == "bludgeoning" and str(CombatAction.unarmed_attack_profile(hero).get("damage_type", "")) == "force" and not before_energy and CombatAction._damage_reduction_expands_all_types(hero) and hero.has_feature_effect("sorcery_points"), P + "renamed Empowered Strikes, Deflect Energy and Sorcery Points work from their effects")


## A renamed Counterspell stops a cast whose caster fails the Constitution
## save, and the stopped caster keeps the slot it spent.
static func _counterspell_copy(check: Callable) -> void:
	var spell := DataLoader.get_spell("counterspell").duplicate(true)
	spell["id"] = "renamed_spellbreak"
	DataLoader.spells[spell.id] = spell
	var stopper := _wizard("Break Wizard")
	stopper.reaction_available = true
	SpellPermissionChecks.grant_slot_permission(stopper, [spell.id])
	var foe := _wizard("Foe Wizard")
	foe.add_modifier("roll", "save:CON", -1000, 4)
	foe.spell_slots["1"] = 0
	var incoming := DataLoader.get_spell("magic_missile")
	var cast := SpellResolutionContext.new()
	cast.caster = foe
	cast.target = stopper
	cast.spell = incoming
	cast.spell_definition_id = str(incoming.id)
	cast.slot_level = 1
	cast.incoming_slot_spent = true
	cast.incoming_slot_key = "1"
	cast.incoming_slot_pool_id = "ordinary"
	cast.observers = [stopper]
	var choices := SpellPermissionRules.payment_choices(stopper, spell.id)
	cast.decisions = {"stopping_spell:%s" % stopper.character_name: spell, SpellPermissionRules.reaction_key(stopper, spell.id): choices[0] if not choices.is_empty() else {}}
	CastInterruptionRules.reserve_cast_payment(cast, incoming)
	var result := CastInterruptionRules.resolve_cancellation(cast)
	check.call(bool(result.get("canceled", false)) and bool(result.get("incoming_spell_slot_refunded", false)) and int(foe.spell_slots["1"]) == 1 and not stopper.reaction_available, P + "renamed Counterspell stops a failed-save cast and refunds the stopped caster's slot")
	DataLoader.spells.erase(spell.id)


## Renamed Disguise Self and Nystul's Magic Aura apply their conditions; the
## masked aura hides a magical target from Detect Magic.
static func _aura_mask_copies(check: Callable) -> void:
	var caster := _wizard("Mask Wizard")
	var friend := _wizard("Mask Friend")
	var grid := HexGrid.new()
	grid.generate_procedural(6, 6)
	var masked := []
	for id in ["disguise_self", "nystuls_magic_aura"]:
		var spell := DataLoader.get_spell(id).duplicate(true)
		spell["id"] = "renamed_" + id
		spell.erase("material")
		DataLoader.spells[spell.id] = spell
		var target: Character = caster if str(spell.get("target", "")) == "self" else friend
		var result := CombatAction.resolve_spell(caster, target, spell, false, {}, [], int(spell.level), 1)
		masked.append(bool(result.get("success", false)))
		DataLoader.spells.erase(spell.id)
	var aura := DetectionRules.detect_magic_aura(caster, friend, Vector2i.ZERO, Vector2i(1, 0), grid)
	check.call(masked == [true, true] and CombatAction.has_condition(caster, "disguised") and CombatAction.has_condition(friend, "aura_masked") and not bool(aura.get("detected", true)), P + "renamed Disguise Self and Magic Aura apply, and the masked aura reads as nonmagical")
	grid.free()


## A renamed Conjure Fey takes up its space, strikes a creature beside it when it
## appears and after it teleports, and the Frightened ends at the caster's next turn.
static func _fey_copy(check: Callable) -> void:
	var spell := DataLoader.get_spell("conjure_fey").duplicate(true)
	spell["id"] = "renamed_glimmer"
	DataLoader.spells[spell.id] = spell
	var caster := _wizard("Glimmer Caster")
	var hit_on_appear := false
	var frightened := false
	var blocked := false
	var hit_after_move := false
	var cleared := false
	for attempt in 6:
		var foe := {"id": "glimmer_foe", "name": "Ogre", "hex_position": Vector2i(1, 0), "current_hp": 500, "max_hp": 500, "armor_class": -100, "is_alive": true, "conditions": {}, "condition_sources": {}}
		var far_foe := {"id": "glimmer_far", "name": "Orc", "hex_position": Vector2i(5, 0), "current_hp": 500, "max_hp": 500, "armor_class": -100, "is_alive": true, "conditions": {}, "condition_sources": {}}
		var grid := SharedZonesUnificationChecks._make_grid()
		var players: Array[Dictionary] = [{"character": caster, "hex_position": Vector2i(-6, 0)}]
		var monsters: Array[Dictionary] = [foe, far_foe]
		var zones := SharedZonesUnificationChecks._make_zones(grid, players, monsters)
		zones.collect_attack_decision = func(_a): return {}
		zones.collect_shield_decision = func(_a, _b, _c): return {}
		var source := await _placed_cast(spell, caster, players, zones, Vector2i(0, 0), 6)
		var zone: Dictionary = zones.active_spell_zones.get(source, {})
		if int(foe.current_hp) < 500 and int(far_foe.current_hp) == 500:
			hit_on_appear = true
			frightened = CombatAction.has_condition(foe, "frightened")
			blocked = zones.occupied_by_creature_or_space(Vector2i(0, 0)) and not zones.occupied_by_creature_or_space(Vector2i(0, 2))
			CombatAction.active_turn_serial += 1
			var before := int(far_foe.current_hp)
			await SharedZones.move(zones, zone, Vector2i(4, 0), Vector2i(-6, 0))
			hit_after_move = zone.get("center") == Vector2i(4, 0) and int(far_foe.current_hp) < before
			SharedZones.expire_strike_conditions(zones, caster)
			cleared = not CombatAction.has_condition(foe, "frightened")
		SharedZonesUnificationChecks.teardown(zones, grid)
		if hit_on_appear and hit_after_move: break
	check.call(hit_on_appear and frightened and blocked and hit_after_move and cleared, P + "renamed Conjure Fey occupies its space, strikes on appearing and after teleporting, and the fright ends on the caster's turn")
	DataLoader.spells.erase(spell.id)


static func _wizard(name: String) -> Character:
	var scores := AbilityScores.new()
	scores.from_dict({"STR": 10, "DEX": 14, "CON": 14, "INT": 16, "WIS": 12, "CHA": 10})
	var caster := Character.new()
	caster.initialize(name, "human", "wizard", scores)
	caster.character_id = name.to_lower().replace(" ", "_")
	caster.max_hp = 30
	caster.current_hp = 30
	caster.spell_slots = {"1": 4, "2": 3, "3": 2}
	return caster


static func _all_feature_dicts(value) -> Array:
	var found: Array = []
	if value is Dictionary:
		if value.has("id") and value.has("effects"): found.append(value)
		for v in value.values(): found.append_array(_all_feature_dicts(v))
	elif value is Array:
		for v in value: found.append_array(_all_feature_dicts(v))
	return found


## A renamed Wall of Fire burns the side away from its caster, spares the
## caster's side, and burns a creature that walks into it.
static func _wall_copy(check: Callable) -> void:
	var spell := DataLoader.get_spell("wall_of_fire").duplicate(true)
	spell["id"] = "renamed_firewall"
	DataLoader.spells[spell.id] = spell
	var caster := Character.new()
	caster.initialize("Wall Caster", "human", "wizard", AbilityScores.new())
	caster.character_id = "wall_caster"
	var friend := Character.new()
	friend.initialize("Wall Friend", "human", "fighter", AbilityScores.new())
	friend.character_id = "wall_friend"
	var beyond := {"id": "wall_beyond", "name": "Orc", "hex_position": Vector2i(2, 0), "current_hp": 90, "max_hp": 90, "is_alive": true, "conditions": {}, "condition_sources": {}}
	var walker := {"id": "wall_walker", "name": "Goblin", "hex_position": Vector2i(0, 0), "current_hp": 90, "max_hp": 90, "is_alive": true, "conditions": {}, "condition_sources": {}}
	var grid := SharedZonesUnificationChecks._make_grid()
	var players: Array[Dictionary] = [{"character": caster, "hex_position": Vector2i(-3, 0)}, {"character": friend, "hex_position": Vector2i(-1, 0)}]
	var monsters: Array[Dictionary] = [beyond, walker]
	var zones := SharedZonesUnificationChecks._make_zones(grid, players, monsters)
	caster.concentrating_on = {"spell_id": spell.id}
	var cast := SpellCastContext.new()
	cast.caster = caster
	cast.spell = spell
	cast.areas = zones
	cast.hud = zones.hud
	cast.players = players
	cast.player_index = 0
	cast.target_coord = Vector2i(0, -2)
	cast.targets.assign(HexUtils.hex_line(Vector2i(0, -2), Vector2i(0, 2)))
	cast.slot_level_used = 4
	var source: String = await SharedZones.create(cast)
	var zone: Dictionary = zones.active_spell_zones.get(source, {})
	var friend_hp := friend.current_hp
	await SharedZones.trigger(zones, beyond, Vector2i(2, 0), "end_turn")
	await SharedZones.trigger(zones, friend, Vector2i(-1, 0), "end_turn")
	await SharedZones.trigger(zones, walker, Vector2i(0, 0), "enter")
	check.call(not zone.is_empty() and int(beyond.current_hp) < 90 and friend.current_hp == friend_hp, P + "renamed Wall of Fire burns only the side away from its caster")
	check.call(int(walker.current_hp) < 90, P + "renamed Wall of Fire burns a creature entering it")
	SharedZonesUnificationChecks.teardown(zones, grid)
	DataLoader.spells.erase(spell.id)


## A renamed Black Tentacles grabs creatures in its square when it appears,
## leaves those who save alone, and a 5th-level casting needs no Concentration.
static func _tentacles_copy(check: Callable) -> void:
	var spell := DataLoader.get_spell("black_tentacles").duplicate(true)
	spell["id"] = "renamed_grasp"
	DataLoader.spells[spell.id] = spell
	var caster := Character.new()
	caster.initialize("Grasp Caster", "human", "wizard", AbilityScores.new())
	caster.character_id = "grasp_caster"
	var weak := {"id": "grasp_weak", "name": "Kobold", "hex_position": Vector2i(1, 0), "current_hp": 60, "max_hp": 60, "is_alive": true, "saving_throw_bonuses": {"STR": -40}, "conditions": {}, "condition_sources": {}}
	var strong := {"id": "grasp_strong", "name": "Ogre", "hex_position": Vector2i(2, 0), "current_hp": 60, "max_hp": 60, "is_alive": true, "saving_throw_bonuses": {"STR": 40}, "conditions": {}, "condition_sources": {}}
	var grid := SharedZonesUnificationChecks._make_grid()
	var players: Array[Dictionary] = [{"character": caster, "hex_position": Vector2i(-3, 0)}]
	var monsters: Array[Dictionary] = [weak, strong]
	var zones := SharedZonesUnificationChecks._make_zones(grid, players, monsters)
	var cast_spell := spell.duplicate(true)
	SharedSpell.apply_slot_duration(cast_spell, 5)
	var cast := SpellCastContext.new()
	cast.caster = caster
	cast.spell = cast_spell
	cast.areas = zones
	cast.hud = zones.hud
	cast.players = players
	cast.player_index = 0
	cast.target_coord = Vector2i(1, 0)
	cast.slot_level_used = 5
	var source: String = await SharedZones.create(cast)
	var zone: Dictionary = zones.active_spell_zones.get(source, {})
	check.call(int(weak.current_hp) < 60 and CombatAction.has_condition(weak, "restrained") and int(strong.current_hp) == 60 and not CombatAction.has_condition(strong, "restrained"), P + "renamed Black Tentacles grabs and crushes only creatures that fail")
	check.call(not bool(zone.get("concentration", true)) and int(zone.get("rounds_remaining", 0)) == 4800, P + "renamed Black Tentacles cast at 5th level lasts 8 hours without Concentration")
	zones._remove_spell_zone(source)
	check.call(not CombatAction.has_condition(weak, "restrained"), P + "ending the renamed Black Tentacles frees its creatures")
	SharedZonesUnificationChecks.teardown(zones, grid)
	DataLoader.spells.erase(spell.id)


## A renamed Spirit Guardians follows its caster, spares the creatures it
## designated, deals the chosen damage type and halves enemies' speed.
static func _guardians_copy(check: Callable) -> void:
	var spell := DataLoader.get_spell("spirit_guardians").duplicate(true)
	spell["id"] = "renamed_wardens"
	DataLoader.spells[spell.id] = spell
	var caster := Character.new()
	caster.initialize("Warden Caster", "human", "cleric", AbilityScores.new())
	caster.character_id = "warden_caster"
	var friend := Character.new()
	friend.initialize("Warden Friend", "human", "fighter", AbilityScores.new())
	friend.character_id = "warden_friend"
	friend.add_modifier("roll", "save:WIS", -100, 10)
	var foe := {"id": "warden_foe", "name": "Ghoul", "hex_position": Vector2i(-1, 0), "current_hp": 60, "max_hp": 60, "is_alive": true, "saving_throw_bonuses": {"WIS": -20}, "conditions": {}, "condition_sources": {}}
	var far := {"id": "warden_far", "name": "Ghast", "hex_position": Vector2i(3, 0), "current_hp": 60, "max_hp": 60, "is_alive": true, "saving_throw_bonuses": {"WIS": -20}, "conditions": {}, "condition_sources": {}}
	var grid := SharedZonesUnificationChecks._make_grid()
	var players: Array[Dictionary] = [{"character": caster, "hex_position": Vector2i(-3, 0)}, {"character": friend, "hex_position": Vector2i(-2, 0)}]
	var monsters: Array[Dictionary] = [foe, far]
	var zones := SharedZonesUnificationChecks._make_zones(grid, players, monsters)
	caster.concentrating_on = {"spell_id": spell.id}
	var cast_spell := spell.duplicate(true)
	cast_spell["_zone_exempt_target_ids"] = [caster.character_id, foe.id]
	cast_spell["_chosen_damage_type"] = "necrotic"
	var cast := SpellCastContext.new()
	cast.caster = caster
	cast.spell = cast_spell
	cast.areas = zones
	cast.hud = zones.hud
	cast.players = players
	cast.player_index = 0
	cast.target_coord = Vector2i(-3, 0)
	cast.slot_level_used = 3
	var source: String = await SharedZones.create(cast)
	var zone: Dictionary = zones.active_spell_zones.get(source, {})
	var friend_hp := friend.current_hp
	await SharedZones.trigger(zones, friend, Vector2i(-2, 0), "end_turn")
	await SharedZones.trigger(zones, foe, Vector2i(-1, 0), "end_turn")
	check.call(not zone.is_empty() and str(zone.get("damage_type", "")) == "necrotic" and friend.current_hp < friend_hp and int(foe.current_hp) == 60, P + "renamed Spirit Guardians spares only the creatures it designated")
	check.call(SharedZones.halves_speed_at(zones, friend, Vector2i(-2, 0)) and not SharedZones.halves_speed_at(zones, foe, Vector2i(-1, 0)), P + "renamed Spirit Guardians halves speed for undesignated creatures only")
	players[0]["hex_position"] = Vector2i(0, 0)
	await SharedZones.follow_caster(zones, caster, Vector2i(-3, 0), Vector2i(0, 0))
	check.call(zone.center == Vector2i(0, 0) and int(far.current_hp) < 60, P + "renamed Spirit Guardians follows its caster onto a creature")
	SharedZonesUnificationChecks.teardown(zones, grid)
	DataLoader.spells.erase(spell.id)


static func _aura_cast(spell: Dictionary, caster: Character, players: Array[Dictionary], zones: CombatSpellZones, slot: int) -> String:
	caster.concentrating_on = {"spell_id": spell.id}
	var cast := SpellCastContext.new()
	cast.caster = caster
	cast.spell = spell.duplicate(true)
	cast.areas = zones
	cast.hud = zones.hud
	cast.players = players
	cast.player_index = 0
	cast.target_coord = players[0].hex_position
	cast.slot_level_used = slot
	return await SharedZones.create(cast)


## A renamed Conjure Woodland Beings hurts foes it sweeps onto or that end a
## turn in it, spares allies, and grants a Bonus Action Disengage.
static func _woodland_copy(check: Callable) -> void:
	var spell := DataLoader.get_spell("conjure_woodland_beings").duplicate(true)
	spell["id"] = "renamed_thicket"
	DataLoader.spells[spell.id] = spell
	var caster := Character.new()
	caster.initialize("Thicket Caster", "human", "druid", AbilityScores.new())
	caster.character_id = "thicket_caster"
	var friend := Character.new()
	friend.initialize("Thicket Friend", "human", "fighter", AbilityScores.new())
	friend.character_id = "thicket_friend"
	var foe := {"id": "thicket_foe", "name": "Bandit", "hex_position": Vector2i(3, 0), "current_hp": 80, "max_hp": 80, "is_alive": true, "saving_throw_bonuses": {"WIS": -100}, "conditions": {}, "condition_sources": {}}
	var grid := SharedZonesUnificationChecks._make_grid()
	var players: Array[Dictionary] = [{"character": caster, "hex_position": Vector2i(0, 0)}, {"character": friend, "hex_position": Vector2i(-1, 0)}]
	var monsters: Array[Dictionary] = [foe]
	var zones := SharedZonesUnificationChecks._make_zones(grid, players, monsters)
	var source := await _aura_cast(spell, caster, players, zones, 4)
	var friend_hp := friend.current_hp
	await SharedZones.trigger(zones, friend, Vector2i(-1, 0), "end_turn")
	players[0]["hex_position"] = Vector2i(1, 0)
	await SharedZones.follow_caster(zones, caster, Vector2i(0, 0), Vector2i(1, 0))
	check.call(not source.is_empty() and int(foe.current_hp) < 80 and friend.current_hp == friend_hp, P + "renamed Conjure Woodland Beings hurts a foe it sweeps onto and spares allies")
	check.call(SharedZones.grants_bonus_disengage(caster), P + "renamed Conjure Woodland Beings grants a Bonus Action Disengage")
	SharedZonesUnificationChecks.teardown(zones, grid)
	DataLoader.spells.erase(spell.id)


## A renamed Conjure Minor Elementals adds its chosen-type dice to hits on
## creatures in the aura and makes the aura Difficult Terrain for enemies.
static func _elementals_copy(check: Callable) -> void:
	var spell := DataLoader.get_spell("conjure_minor_elementals").duplicate(true)
	spell["id"] = "renamed_motes"
	DataLoader.spells[spell.id] = spell
	var caster := Character.new()
	caster.initialize("Mote Caster", "human", "wizard", AbilityScores.new())
	caster.character_id = "mote_caster"
	var near := {"id": "mote_near", "name": "Goblin", "hex_position": Vector2i(2, 0), "current_hp": 20, "max_hp": 20, "is_alive": true, "conditions": {}, "condition_sources": {}}
	var far := {"id": "mote_far", "name": "Wolf", "hex_position": Vector2i(6, 0), "current_hp": 20, "max_hp": 20, "is_alive": true, "conditions": {}, "condition_sources": {}}
	var grid := SharedZonesUnificationChecks._make_grid()
	var players: Array[Dictionary] = [{"character": caster, "hex_position": Vector2i(0, 0)}]
	var monsters: Array[Dictionary] = [near, far]
	var zones := SharedZonesUnificationChecks._make_zones(grid, players, monsters)
	var source := await _aura_cast(spell, caster, players, zones, 5)
	var zone: Dictionary = zones.active_spell_zones.get(source, {})
	zone["_test_damage_type"] = "cold"
	var packet: Dictionary = await SpellZoneConjurations._attack_rider_damage_choice(zones, caster, near)
	var none: Dictionary = await SpellZoneConjurations._attack_rider_damage_choice(zones, caster, far)
	check.call(str(packet.get("type", "")) == "cold" and str(packet.get("formula", "")).contains("2d8") and str(packet.get("formula", "")).contains("1d8") and none.is_empty(), P + "renamed Conjure Minor Elementals adds upcast chosen-type dice only inside its aura")
	check.call(is_equal_approx(SharedZones.enemy_extra_movement_cost(zones, Vector2i(1, 0), "mote_near"), 1.0) and is_zero_approx(SharedZones.enemy_extra_movement_cost(zones, Vector2i(1, 0), "mote_caster")), P + "renamed Conjure Minor Elementals is Difficult Terrain for enemies only")
	SharedZonesUnificationChecks.teardown(zones, grid)
	DataLoader.spells.erase(spell.id)


static func _placed_cast(spell: Dictionary, caster: Character, players: Array[Dictionary], zones: CombatSpellZones, center: Vector2i, slot: int) -> String:
	caster.concentrating_on = {"spell_id": spell.id}
	var cast := SpellCastContext.new()
	cast.caster = caster
	cast.spell = spell.duplicate(true)
	cast.areas = zones
	cast.hud = zones.hud
	cast.players = players
	cast.player_index = 0
	cast.target_coord = center
	cast.slot_level_used = slot
	var source: String = await SharedZones.create(cast)
	caster.concentrating_on["%s_source_id" % spell.id] = source
	return source


## A renamed Conjure Animals mauls enemies near the pack but not allies, braces
## its caster's Strength saves nearby, and moves free once after the caster moves.
static func _pack_copy(check: Callable) -> void:
	var spell := DataLoader.get_spell("conjure_animals").duplicate(true)
	spell["id"] = "renamed_pack"
	DataLoader.spells[spell.id] = spell
	var caster := Character.new()
	caster.initialize("Pack Caster", "human", "druid", AbilityScores.new())
	caster.character_id = "pack_caster"
	var friend := Character.new()
	friend.initialize("Pack Friend", "human", "fighter", AbilityScores.new())
	friend.character_id = "pack_friend"
	var foe := {"id": "pack_foe", "name": "Boar", "hex_position": Vector2i(3, 1), "current_hp": 80, "max_hp": 80, "is_alive": true, "saving_throw_bonuses": {"DEX": -100}, "conditions": {}, "condition_sources": {}}
	var grid := SharedZonesUnificationChecks._make_grid()
	var players: Array[Dictionary] = [{"character": caster, "hex_position": Vector2i(1, 0)}, {"character": friend, "hex_position": Vector2i(3, -1)}]
	var monsters: Array[Dictionary] = [foe]
	var zones := SharedZonesUnificationChecks._make_zones(grid, players, monsters)
	var source := await _placed_cast(spell, caster, players, zones, Vector2i(2, 0), 3)
	var friend_hp := friend.current_hp
	await SharedZones.trigger(zones, friend, Vector2i(3, -1), "end_turn")
	await SharedZones.trigger(zones, foe, Vector2i(3, 1), "end_turn")
	check.call(not source.is_empty() and int(foe.current_hp) < 80 and friend.current_hp == friend_hp, P + "renamed Conjure Animals hurts an enemy near the pack, not an ally")
	check.call(CombatAction.has_condition(caster, "pack_braced") and CombatAction.save_has_advantage(caster, "STR"), P + "renamed Conjure Animals gives its nearby caster Advantage on Strength saves")
	CombatAction.active_turn_serial += 1
	var before_move := SharedZones.movable_for(zones, caster).is_empty()
	players[0]["hex_position"] = Vector2i(0, 0)
	await SharedZones.follow_caster(zones, caster, Vector2i(1, 0), Vector2i(0, 0))
	var movable := SharedZones.movable_for(zones, caster)
	var moved := "" if movable.is_empty() else await SharedZones.move(zones, movable, Vector2i(-3, 0), Vector2i(0, 0))
	check.call(before_move and SharedZones.move_cost(zones.active_spell_zones.get(source, {})) == "free" and not moved.is_empty() and SharedZones.movable_for(zones, caster).is_empty(), P + "renamed Conjure Animals moves free once, only after its caster moves")
	SharedZonesUnificationChecks.teardown(zones, grid)
	DataLoader.spells.erase(spell.id)


## A renamed Conjure Celestial heals allies and sears enemies when it appears.
static func _pillar_copy(check: Callable) -> void:
	var spell := DataLoader.get_spell("conjure_celestial").duplicate(true)
	spell["id"] = "renamed_pillar"
	DataLoader.spells[spell.id] = spell
	var caster := Character.new()
	caster.initialize("Pillar Caster", "human", "cleric", AbilityScores.new())
	caster.character_id = "pillar_caster"
	var friend := Character.new()
	friend.initialize("Pillar Friend", "human", "fighter", AbilityScores.new())
	friend.character_id = "pillar_friend"
	friend.current_hp = 1
	var foe := {"id": "pillar_foe", "name": "Ghoul", "hex_position": Vector2i(1, 0), "current_hp": 90, "max_hp": 90, "is_alive": true, "saving_throw_bonuses": {"DEX": -100}, "conditions": {}, "condition_sources": {}}
	var grid := SharedZonesUnificationChecks._make_grid()
	var players: Array[Dictionary] = [{"character": caster, "hex_position": Vector2i(-6, 0)}, {"character": friend, "hex_position": Vector2i(-1, 0)}]
	var monsters: Array[Dictionary] = [foe]
	var zones := SharedZonesUnificationChecks._make_zones(grid, players, monsters)
	var source := await _placed_cast(spell, caster, players, zones, Vector2i(0, 0), 7)
	check.call(not source.is_empty() and friend.current_hp > 1 and int(foe.current_hp) < 90, P + "renamed Conjure Celestial heals an ally and sears an enemy when it appears")
	SharedZonesUnificationChecks.teardown(zones, grid)
	DataLoader.spells.erase(spell.id)


## A renamed Conjure Elemental restrains one creature at a time with the chosen
## element until it saves at the start of its turn, then can take another.
static func _spirit_copy(check: Callable) -> void:
	var spell := DataLoader.get_spell("conjure_elemental").duplicate(true)
	spell["id"] = "renamed_spirit"
	spell["_chosen_damage_type"] = "cold"
	DataLoader.spells[spell.id] = spell
	var caster := Character.new()
	caster.initialize("Spirit Caster", "human", "wizard", AbilityScores.new())
	caster.character_id = "spirit_caster"
	var first := {"id": "spirit_first", "name": "Orc", "hex_position": Vector2i(1, 0), "current_hp": 200, "max_hp": 200, "is_alive": true, "saving_throw_bonuses": {"DEX": -100}, "conditions": {}, "condition_sources": {}}
	var second := {"id": "spirit_second", "name": "Orc Two", "hex_position": Vector2i(-1, 0), "current_hp": 200, "max_hp": 200, "is_alive": true, "saving_throw_bonuses": {"DEX": -100}, "conditions": {}, "condition_sources": {}}
	var grid := SharedZonesUnificationChecks._make_grid()
	var players: Array[Dictionary] = [{"character": caster, "hex_position": Vector2i(-5, 0)}]
	var monsters: Array[Dictionary] = [first, second]
	var zones := SharedZonesUnificationChecks._make_zones(grid, players, monsters)
	var source := await _placed_cast(spell, caster, players, zones, Vector2i(0, 0), 5)
	var zone: Dictionary = zones.active_spell_zones.get(source, {})
	await SharedZones.trigger(zones, first, Vector2i(1, 0), "start_turn")
	await SharedZones.trigger(zones, second, Vector2i(-1, 0), "start_turn")
	check.call(str(zone.get("damage_type", "")) == "cold" and int(first.current_hp) < 200 and CombatAction.has_condition(first, "restrained") and int(second.current_hp) == 200 and not CombatAction.has_condition(second, "restrained"), P + "renamed Conjure Elemental restrains one creature at a time with the chosen element")
	CombatAction.active_turn_serial += 1
	zones.tracker.current_round += 1
	first["saving_throw_bonuses"] = {"DEX": 100}
	await SharedZones.trigger(zones, first, Vector2i(1, 0), "start_turn")
	await SharedZones.trigger(zones, second, Vector2i(-1, 0), "start_turn")
	check.call(not CombatAction.has_condition(first, "restrained") and CombatAction.has_condition(second, "restrained"), P + "renamed Conjure Elemental frees a creature that saves, then can hold another")
	zones._remove_spell_zone(source)
	check.call(not CombatAction.has_condition(second, "restrained"), P + "renamed Conjure Elemental's hold ends with the spell")
	SharedZonesUnificationChecks.teardown(zones, grid)
	DataLoader.spells.erase(spell.id)


## A renamed Nondetection hides its target from divination-style detection.
static func _hidden_copy(check: Callable) -> void:
	var spell := DataLoader.get_spell("nondetection").duplicate(true)
	spell["id"] = "renamed_veilward"
	spell.erase("material_component_item_id")
	spell.erase("material_component_cost")
	spell.erase("material_component_consumed")
	DataLoader.spells[spell.id] = spell
	var caster := Character.new()
	caster.initialize("Ward Caster", "human", "wizard", AbilityScores.new())
	caster.character_id = "ward_caster"
	var friend := Character.new()
	friend.initialize("Ward Friend", "human", "rogue", AbilityScores.new())
	friend.character_id = "ward_friend"
	var before := DetectionRules.is_nondetected(friend)
	var result := CombatAction.resolve_spell(caster, friend, spell, false, {}, [], 3, 1)
	check.call(not before and bool(result.get("success", false)) and DetectionRules.is_nondetected(friend), P + "renamed Nondetection hides its target from detection")
	DataLoader.spells.erase(spell.id)


## A renamed Resilient Sphere encloses a creature that fails its save, and
## the enclosed creature can't be damaged from outside.
static func _sphere_copy(check: Callable) -> void:
	var spell := DataLoader.get_spell("resilient_sphere").duplicate(true)
	spell["id"] = "renamed_bubble"
	DataLoader.spells[spell.id] = spell
	var caster := Character.new()
	caster.initialize("Bubble Caster", "human", "wizard", AbilityScores.new())
	caster.character_id = "bubble_caster"
	var foe := {"id": "bubble_foe", "name": "Orc", "size": "medium", "hex_position": Vector2i(2, 0), "current_hp": 30, "max_hp": 30, "is_alive": true, "saving_throw_bonuses": {"DEX": -100}, "conditions": {}, "condition_sources": {}}
	var result := CombatAction.resolve_spell(caster, foe, spell, false, {}, [], 4, 2)
	var hp := int(foe.current_hp)
	CombatAction.resolve_spell_damage_occurrence(foe, 10, "fire", caster)
	check.call(bool(result.get("success", false)) and CombatAction.has_condition(foe, "resilient_sphere") and int(foe.current_hp) == hp, P + "renamed Resilient Sphere encloses a creature that fails and blocks damage to it")
	DataLoader.spells.erase(spell.id)


## A renamed Plant Growth makes every foot cost 4 and outlasts its casting.
static func _overgrowth_copy(check: Callable) -> void:
	var spell := DataLoader.get_spell("plant_growth").duplicate(true)
	spell["id"] = "renamed_overgrowth"
	DataLoader.spells[spell.id] = spell
	var caster := Character.new()
	caster.initialize("Grow Caster", "human", "druid", AbilityScores.new())
	caster.character_id = "grow_caster"
	var grid := SharedZonesUnificationChecks._make_grid()
	var players: Array[Dictionary] = [{"character": caster, "hex_position": Vector2i(-3, 0)}]
	var monsters: Array[Dictionary] = []
	var zones := SharedZonesUnificationChecks._make_zones(grid, players, monsters)
	var cast := SpellCastContext.new()
	cast.caster = caster
	cast.spell = spell.duplicate(true)
	cast.areas = zones
	cast.hud = zones.hud
	cast.players = players
	cast.player_index = 0
	cast.target_coord = Vector2i(0, 0)
	cast.slot_level_used = 3
	var source: String = await SharedZones.create(cast)
	var zone: Dictionary = zones.active_spell_zones.get(source, {})
	check.call(not zone.is_empty() and int(zone.get("rounds_remaining", 0)) == -1 and is_equal_approx(grid._movement_cost_override_for(Vector2i(1, 0)), 4.0), P + "renamed Plant Growth costs 4 feet per foot and lasts after the cast")
	zones._remove_spell_zone(source)
	check.call(is_zero_approx(grid._movement_cost_override_for(Vector2i(1, 0))), P + "renamed Plant Growth overgrowth clears with its zone")
	SharedZonesUnificationChecks.teardown(zones, grid)
	DataLoader.spells.erase(spell.id)


## A renamed Antilife Shell holds living creatures back (not undead), blocks
## melee across its edge, and collapses when its caster shoves it into one.
static func _shell_copy(check: Callable) -> void:
	var spell := DataLoader.get_spell("antilife_shell").duplicate(true)
	spell["id"] = "renamed_lifeshell"
	DataLoader.spells[spell.id] = spell
	var caster := Character.new()
	caster.initialize("Shell Caster", "human", "druid", AbilityScores.new())
	caster.character_id = "shell_caster"
	var ogre := {"id": "shell_ogre", "name": "Ogre", "creature_type": "giant", "hex_position": Vector2i(3, 0), "current_hp": 60, "max_hp": 60, "is_alive": true, "conditions": {}, "condition_sources": {}}
	var zombie := {"id": "shell_zombie", "name": "Zombie", "creature_type": "undead", "hex_position": Vector2i(-3, 0), "current_hp": 20, "max_hp": 20, "is_alive": true, "conditions": {}, "condition_sources": {}}
	var grid := SharedZonesUnificationChecks._make_grid()
	var players: Array[Dictionary] = [{"character": caster, "hex_position": Vector2i(0, 0)}]
	var monsters: Array[Dictionary] = [ogre, zombie]
	var zones := SharedZonesUnificationChecks._make_zones(grid, players, monsters)
	caster.concentrating_on = {"spell_id": spell.id}
	var ended := [false]
	zones.end_concentration = func(_c): ended[0] = true
	var cast := SpellCastContext.new()
	cast.caster = caster
	cast.spell = spell.duplicate(true)
	cast.areas = zones
	cast.hud = zones.hud
	cast.players = players
	cast.player_index = 0
	cast.target_coord = Vector2i(0, 0)
	cast.slot_level_used = 5
	var source: String = await SharedZones.create(cast)
	var claw := {"range": 1, "properties": []}
	check.call(not source.is_empty() and zones._repel_zone_blocks_crossing(ogre, Vector2i(3, 0), Vector2i(2, 0)) and not zones._repel_zone_blocks_crossing(zombie, Vector2i(-3, 0), Vector2i(-2, 0)), P + "renamed Antilife Shell keeps out a living creature but not an undead one")
	check.call(zones._repel_zone_blocks_melee(ogre, Vector2i(3, 0), Vector2i(2, 0), claw) and not zones._repel_zone_blocks_melee(ogre, Vector2i(3, 0), Vector2i(2, 0), {"range": 1, "properties": ["reach"]}), P + "renamed Antilife Shell blocks melee across its edge but not reach")
	players[0]["hex_position"] = Vector2i(-1, 0)
	await SharedZones.follow_caster(zones, caster, Vector2i(0, 0), Vector2i(-1, 0))
	var moved_ok: bool = not ended[0] and zones.active_spell_zones.get(source, {}).get("center", Vector2i(9, 9)) == Vector2i(-1, 0)
	players[0]["hex_position"] = Vector2i(1, 0)
	await SharedZones.follow_caster(zones, caster, Vector2i(-1, 0), Vector2i(1, 0))
	check.call(moved_ok and ended[0], P + "renamed Antilife Shell moves with its caster and collapses when pushed onto a living creature")
	SharedZonesUnificationChecks.teardown(zones, grid)
	DataLoader.spells.erase(spell.id)


## A renamed Aura of Life wards only the caster's side: necrotic Resistance,
## a protected Hit Point maximum and 1 HP at the start of a turn at 0 HP.
static func _life_copy(check: Callable) -> void:
	var spell := DataLoader.get_spell("aura_of_life").duplicate(true)
	spell["id"] = "renamed_lifeward"
	DataLoader.spells[spell.id] = spell
	var caster := Character.new()
	caster.initialize("Life Caster", "human", "paladin", AbilityScores.new())
	caster.character_id = "life_caster"
	var friend := Character.new()
	friend.initialize("Life Friend", "human", "fighter", AbilityScores.new())
	friend.character_id = "life_friend"
	var foe := {"id": "life_foe", "name": "Wight", "hex_position": Vector2i(-1, 0), "current_hp": 60, "max_hp": 60, "is_alive": true, "conditions": {}, "condition_sources": {}}
	var grid := SharedZonesUnificationChecks._make_grid()
	var players: Array[Dictionary] = [{"character": caster, "hex_position": Vector2i(-3, 0)}, {"character": friend, "hex_position": Vector2i(-2, 0)}]
	var monsters: Array[Dictionary] = [foe]
	var zones := SharedZonesUnificationChecks._make_zones(grid, players, monsters)
	caster.concentrating_on = {"spell_id": spell.id}
	var cast := SpellCastContext.new()
	cast.caster = caster
	cast.spell = spell.duplicate(true)
	cast.areas = zones
	cast.hud = zones.hud
	cast.players = players
	cast.player_index = 0
	cast.target_coord = Vector2i(-3, 0)
	cast.slot_level_used = 4
	var source: String = await SharedZones.create(cast)
	check.call(not source.is_empty() and CombatAction.marker_resists(friend, "necrotic") and CombatAction.marker_resists(caster, "necrotic") and not CombatAction.marker_resists(foe, "necrotic"), P + "renamed Aura of Life gives necrotic Resistance to allies only")
	check.call(MaxHpSourceRules.is_protected(friend) and not MaxHpSourceRules.is_protected(foe), P + "renamed Aura of Life protects allies' Hit Point maximum")
	friend.current_hp = 0
	await SharedZones.trigger(zones, friend, Vector2i(-2, 0), "start_turn")
	var healed_once := friend.current_hp == 1
	await SharedZones.trigger(zones, friend, Vector2i(-2, 0), "start_turn")
	foe["current_hp"] = 0
	await SharedZones.trigger(zones, foe, Vector2i(-1, 0), "start_turn")
	check.call(healed_once and friend.current_hp == 1 and int(foe.current_hp) == 0, P + "renamed Aura of Life lifts an ally at 0 HP to 1 HP, once a turn, not a foe")
	zones._remove_spell_zone(source)
	check.call(not CombatAction.marker_resists(friend, "necrotic") and not MaxHpSourceRules.is_protected(friend), P + "renamed Aura of Life wards end with the zone")
	SharedZonesUnificationChecks.teardown(zones, grid)
	DataLoader.spells.erase(spell.id)


## A shared zone carried into a room saves by its data, not a per-spell
## validator: a renamed Moonbeam upcast to 3rd level reloads cleanly.
static func _shared_room_save(check: Callable) -> void:
	var spell := DataLoader.get_spell("moonbeam").duplicate(true)
	spell["id"] = "renamed_room_beam"
	DataLoader.spells[spell.id] = spell
	var definition: Dictionary = DataLoader.get_campaign("the_lost_crown")["dungeons"]["ruins_of_ashvale"]["tactical_rooms"]["1"]
	var prior_context := GameManager.transition_context.duplicate()
	var caster := Character.new()
	caster.initialize("Room Beam", "human", "druid", AbilityScores.new())
	caster.character_id = "room_beam_caster"
	var source_id := "zone:%s:%s:1" % [spell.id, caster.character_id]
	caster.concentrating_on = {"spell_id": spell.id, "%s_source_id" % spell.id: source_id, "targets": []}
	var room_state := LocalRoomRules.create(definition, [caster])
	GameManager.transition_context = {"local_room": room_state}
	var zone := {"spell_id": spell.id, "source_id": source_id, "caster_id": caster.character_id, "shared_zone": true, "center": Vector2i.ZERO, "coords": [Vector2i.ZERO], "radius_hexes": 1, "rounds_remaining": 8, "concentration": true, "slot_level": 3, "save_dc": 13, "damage_formula": "2d10 + 1d10"}
	LocalRoomCombat.capture_spell_zones([{"character": caster}], {source_id: zone})
	var room_dto: Dictionary = JSON.parse_string(JSON.stringify(room_state))
	var error := DungeonPersistence.local_error(room_dto)
	check.call(room_dto.get("areas", []).size() == 1 and error.is_empty(), P + "a room holding a renamed upcast Moonbeam saves and reloads (%s)" % error)
	GameManager.transition_context = prior_context
	DataLoader.spells.erase(spell.id)


## A renamed Moonbeam burns creatures when it appears and when it moves onto
## them, and a failed save reverts a shape-shifter until it leaves.
static func _moonbeam_copy(check: Callable) -> void:
	var spell := DataLoader.get_spell("moonbeam").duplicate(true)
	spell["id"] = "renamed_beam"
	DataLoader.spells[spell.id] = spell
	var caster := Character.new()
	caster.initialize("Beam Caster", "human", "druid", AbilityScores.new(), "gold", {})
	caster.character_id = "beam_caster"
	var shifter := Character.new()
	shifter.initialize("Beam Shifter", "human", "druid", AbilityScores.new())
	shifter.character_id = "beam_shifter"
	while shifter.level < 2: shifter.level_up()
	DruidRules.learn_form(shifter, "wolf")
	var first := {"id": "beam_goblin", "name": "Goblin", "hex_position": Vector2i(1, 0), "current_hp": 60, "max_hp": 60, "is_alive": true, "saving_throw_bonuses": {"CON": -20}, "conditions": {}, "condition_sources": {}}
	var second := {"id": "beam_orc", "name": "Orc", "hex_position": Vector2i(3, 0), "current_hp": 60, "max_hp": 60, "is_alive": true, "saving_throw_bonuses": {"CON": -20}, "conditions": {}, "condition_sources": {}}
	var grid := SharedZonesUnificationChecks._make_grid()
	var players: Array[Dictionary] = [{"character": caster, "hex_position": Vector2i(-3, 0)}, {"character": shifter, "hex_position": Vector2i(-1, -1)}]
	var monsters: Array[Dictionary] = [first, second]
	var zones := SharedZonesUnificationChecks._make_zones(grid, players, monsters)
	caster.concentrating_on = {"spell_id": spell.id}
	var cast := SpellCastContext.new()
	cast.caster = caster
	cast.spell = spell
	cast.areas = zones
	cast.hud = zones.hud
	cast.players = players
	cast.player_index = 0
	cast.target_coord = Vector2i(1, 0)
	cast.slot_level_used = 2
	var source: String = await SharedZones.create(cast)
	var zone: Dictionary = zones.active_spell_zones.get(source, {})
	check.call(not zone.is_empty() and int(first.current_hp) < 60 and int(second.current_hp) == 60, P + "renamed Moonbeam burns a creature inside when it appears")
	await SharedZones.move(zones, zone, Vector2i(3, 0), Vector2i(-3, 0))
	check.call(int(second.current_hp) < 60, P + "renamed Moonbeam burns a creature its Cylinder moves onto")
	var shaped := bool(DruidRules.transform(shifter, "wolf").get("success", false))
	zone["save_dc"] = 99
	players[1]["hex_position"] = Vector2i(3, 1)
	await SharedZones.trigger(zones, shifter, Vector2i(3, 1), "enter")
	check.call(shaped and not DruidRules.is_shaped(shifter) and shifter.has_condition("shape_shift_locked") and not ActorProjectionRules.shape_change_error(shifter).is_empty(), P + "renamed Moonbeam reverts a shape-shifter and locks its shape inside")
	players[1]["hex_position"] = Vector2i(-3, 1)
	SharedZones.refresh_inside(zones)
	check.call(not shifter.has_condition("shape_shift_locked"), P + "leaving the renamed Moonbeam lifts the shape lock")
	SharedZonesUnificationChecks.teardown(zones, grid)
	DataLoader.spells.erase(spell.id)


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

## ADR-0018 checks for data-driven saved summons (Find Steed, Animate Objects, Animate Dead).
## Verifies AVAILABLE_SLICES retirement, creation, persistence/save-load, control/expiry,
## and renamed-copy execution without spell-ID branches.
class_name SavedSummonChecks
extends RefCounted

const P := "SavedSummon: "

static func run(check: Callable) -> void:
	# 1. Core saved-summon spells are retired from AVAILABLE_SLICES and validated via saved_summon data.
	var prev_state := GameManager.current_state
	GameManager.current_state = GameManager.GameState.DUNGEON
	for spell_id in ["find_steed", "animate_objects", "animate_dead"]:
		var spell := DataLoader.get_spell(spell_id)
		var err := SavedSummonRules.content_error(spell)
		check.call(spell_id not in SpellSupport.AVAILABLE_SLICES and SavedSummonRules.is_saved_summon(spell) and err.is_empty() and SpellSupport.is_available(spell),
			P + "%s uses saved_summon data, is absent from AVAILABLE_SLICES, and is available (err='%s')" % [spell_id, err])
	# Malformed saved_summon blocks refuse availability.
	var bogus := {"id": "sandbox:bad_summon", "name": "Bad Summon", "saved_summon": {"kind": "bogus_kind"}}
	check.call(not SpellSupport.is_available(bogus) and not SavedSummonRules.content_error(bogus).is_empty(),
		P + "unknown saved_summon kind is refused by SpellSupport")
	var missing_conc := {"id": "sandbox:bad_anim", "name": "Bad Anim", "concentration": false, "saved_summon": {"kind": "animated_object", "duration_seconds": 60, "command_range_hexes": 100}}
	check.call(not SpellSupport.is_available(missing_conc), P + "animated_object without concentration is refused")

	_check_renamed_steed(check)
	_check_renamed_animate_dead(check)
	_check_renamed_animate_objects(check)

	GameManager.current_state = prev_state


static func _check_renamed_steed(check: Callable) -> void:
	var renamed := DataLoader.get_spell("find_steed").duplicate(true)
	renamed["id"] = "sandbox:renamed_steed"
	renamed["name"] = "Spectral Mount"
	DataLoader.spells[renamed["id"]] = renamed

	check.call(SpellSupport.is_available(renamed) and SavedSummonRules.is_steed_spell(renamed),
		P + "renamed bonded_mount copy is available without AVAILABLE_SLICES")

	var paladin := Character.new()
	paladin.initialize("Renamed Rider", "human", "paladin", AbilityScores.new())
	paladin.character_id = "fixture:renamed_rider"
	for _i in 4:
		paladin.level_up()

	var created := PaladinRules.create_find_steed_state(paladin, renamed, 4, "celestial", "elk")
	var state: Dictionary = created.get("state", {})
	check.call(created.get("success", false) and state.get("source_spell") == "sandbox:renamed_steed" and int(state.get("armor_class", 0)) == 14 and int(state.get("max_hp", 0)) == 45 and int(state.get("fly_speed_feet", 0)) == 60,
		P + "renamed bonded_mount creates level-4 steed with source_spell and flying speed")

	# Damage, mount, save/load round-trip and validation.
	PaladinRules.update_find_steed_hit_points(paladin, 22)
	PaladinRules.set_find_steed_mounted(paladin, true)
	var dto: Dictionary = JSON.parse_string(JSON.stringify(paladin.to_dict()))
	check.call(PaladinRules.saved_steed_error(dto).is_empty(),
		P + "renamed bonded_mount checkpoint passes saved_steed_error")

	var reloaded := Character.new()
	reloaded.from_dict(dto)
	var reloaded_state := PaladinRules.find_steed_state(reloaded)
	check.call(reloaded_state.get("source_spell") == "sandbox:renamed_steed" and int(reloaded_state.get("current_hp", 0)) == 22 and PaladinRules.find_steed_is_mounted(reloaded),
		P + "renamed bonded_mount survives save/load with HP and mounted state intact")

	# Tampered source_spell rejects save preflight.
	var bad_dto := dto.duplicate(true)
	bad_dto["feature_uses"][PaladinRules.FIND_STEED_STATE_KEY]["source_spell"] = "sandbox:unknown_spell"
	check.call(not PaladinRules.saved_steed_error(bad_dto).is_empty(),
		P + "bonded_mount with unknown source_spell rejects checkpoint preflight")

	# 0 HP dismisses steed cleanly.
	PaladinRules.update_find_steed_hit_points(reloaded, 0)
	check.call(PaladinRules.find_steed_state(reloaded).is_empty(),
		P + "renamed bonded_mount at 0 HP is dismissed")

	DataLoader.spells.erase(renamed["id"])


static func _check_renamed_animate_dead(check: Callable) -> void:
	var old_records := GameManager.created_creatures.duplicate(true)
	var old_next := GameManager.next_created_creature_id
	var old_time := GameManager.campaign_elapsed_seconds
	var old_state := GameManager.current_state
	var old_dungeon := GameManager.active_dungeon_state

	var renamed := DataLoader.get_spell("animate_dead").duplicate(true)
	renamed["id"] = "sandbox:renamed_dead"
	renamed["name"] = "Raise Thrall"
	renamed["saved_summon"]["control_duration_seconds"] = 3600
	DataLoader.spells[renamed["id"]] = renamed

	GameManager.created_creatures.clear()
	GameManager.next_created_creature_id = 1
	GameManager.campaign_elapsed_seconds = 0
	GameManager.active_dungeon_state = {"dungeon_id": "ruins_of_ashvale"}

	GameManager.current_state = GameManager.GameState.COMBAT
	check.call(not SpellSupport.is_available(renamed), P + "renamed animate_remains is blocked in combat via combat_castable=false")
	GameManager.current_state = GameManager.GameState.DUNGEON
	check.call(SpellSupport.is_available(renamed), P + "renamed animate_remains is available while exploring")

	var caster := Character.new()
	caster.initialize("Renamed Necromancer", "human", "cleric", AbilityScores.new())
	caster.character_id = "fixture:renamed_necro"
	caster.known_spells.assign([renamed["id"]])
	caster.spell_slots = {"3": 2}
	caster.inventory.unequip(Inventory.Slot.SHIELD)
	caster.inventory.add_item("component_pouch")

	var room := {
		"id": "fixture:renamed_dead_room",
		"cells": [[0, 0], [1, 0], [2, 0], [0, 1], [1, 1]],
		"walls": [],
		"party_positions": {caster.character_id: [0, 0]},
		"objects": [{
			"id": "pile_1", "name": "Ancient bones", "kind": "remains", "position": [1, 0],
			"size": "Medium", "body_creature_type": "humanoid", "remains": "bones",
			"preserved_until": 0, "hp": 10, "contents": [],
		}],
	}

	var cast := CreatedCreatureRules.animate(room, caster, [caster], "pile_1", renamed)
	var rec: Dictionary = GameManager.created_creatures[0] if not GameManager.created_creatures.is_empty() else {}
	check.call(cast.get("success", false) and rec.get("source_spell") == "sandbox:renamed_dead" and rec.get("summon_kind") == "animate_remains" and int(rec.get("control_until", 0)) == 3660,
		P + "renamed animate_remains creates Skeleton using authored 3600s control duration")

	GameManager.campaign_elapsed_seconds = 60
	rec["current_hp"] = 8
	var copy: Array = JSON.parse_string(JSON.stringify(GameManager.created_creatures))
	check.call(CreatedCreatureRules.saved_error(copy, 2, 60).is_empty(),
		P + "renamed animate_remains record passes JSON save/load preflight with authored interval")

	var bad_copy: Array = copy.duplicate(true)
	bad_copy[0]["control_until"] = 60 + 86400
	check.call(not CreatedCreatureRules.saved_error(bad_copy, 2, 60).is_empty(),
		P + "renamed animate_remains rejects mismatched control interval on checkpoint preflight")

	# Renewal extends control by authored 3600s and keeps HP/ID.
	var renew_ids: Array[String] = [str(rec["id"])]
	var renewed := CreatedCreatureRules.renew(room, caster, renew_ids, renamed)
	check.call(renewed.get("success", false) and int(rec["current_hp"]) == 8 and int(rec["control_until"]) == 3720,
		P + "renamed animate_remains renews control by authored interval without healing")

	# Expiry makes creature uncontrolled & hostile without deleting it.
	GameManager.campaign_elapsed_seconds = 3720
	check.call(not CreatedCreatureRules.controlled(rec) and CreatedCreatureRules.hostile_in_room(room) and int(rec["existence_until"]) == -1,
		P + "renamed animate_remains control expires at authored boundary and turns hostile in room")

	DataLoader.spells.erase(renamed["id"])
	GameManager.created_creatures.assign(old_records)
	GameManager.next_created_creature_id = old_next
	GameManager.campaign_elapsed_seconds = old_time
	GameManager.current_state = old_state
	GameManager.active_dungeon_state = old_dungeon


static func _check_renamed_animate_objects(check: Callable) -> void:
	var old_records := GameManager.created_creatures.duplicate(true)
	var old_next := GameManager.next_created_creature_id
	var old_time := GameManager.campaign_elapsed_seconds
	var old_state := GameManager.current_state
	var old_dungeon := GameManager.active_dungeon_state
	var old_party := PartyManager.characters.duplicate()

	var renamed := DataLoader.get_spell("animate_objects").duplicate(true)
	renamed["id"] = "sandbox:renamed_objects"
	renamed["name"] = "Awaken Relics"
	renamed["duration_seconds"] = 120
	renamed["saved_summon"]["duration_seconds"] = 120
	DataLoader.spells[renamed["id"]] = renamed

	check.call(SpellSupport.is_available(renamed) and SpellEffects.is_persisted_area_marker(renamed),
		P + "renamed animated_object copy is available and recognized as a persisted concentration marker")

	GameManager.created_creatures.clear()
	GameManager.next_created_creature_id = 1
	GameManager.campaign_elapsed_seconds = 100
	GameManager.current_state = GameManager.GameState.DUNGEON

	var scores := AbilityScores.new()
	scores.from_dict({"STR": 10, "DEX": 12, "CON": 14, "INT": 18, "WIS": 12, "CHA": 10})
	var caster := Character.new()
	caster.initialize("Renamed Animator", "human", "wizard", scores)
	caster.character_id = "fixture:renamed_anim"
	caster.known_spells.assign([renamed["id"]])
	caster.spell_slots = {"5": 2}
	PartyManager.characters[caster.character_id] = caster

	var room := {
		"id": "fixture:renamed_obj_room",
		"cells": [[0, 0], [1, 0], [2, 0], [0, 1]],
		"walls": [],
		"party_positions": {caster.character_id: [0, 0]},
		"objects": [{
			"id": "chair_1", "name": "Oak Chair", "kind": "prop", "position": [1, 0],
			"size": "medium", "fixed": false, "hp": 12, "ac": 15, "contents": [],
		}],
	}
	GameManager.active_dungeon_state = {"dungeon_id": "ruins_of_ashvale", "local_rooms": {room["id"]: room}}

	var ids: Array[String] = ["chair_1"]
	var cast := AnimatedObjectRules.cast_room(room, caster, [caster], ids, renamed)
	var rec: Dictionary = GameManager.created_creatures[0] if not GameManager.created_creatures.is_empty() else {}
	check.call(cast.get("success", false) and rec.get("source_spell") == "sandbox:renamed_objects" and rec.get("summon_kind") == "animated_object" and int(rec.get("existence_until", 0)) == 220 and bool(room["objects"][0].get("removed", false)),
		P + "renamed animated_object animates room object with authored 120s duration")

	# Command feature & save/load preflight (record, links, and caster spell_effects/concentration).
	var cmd := CreatedCreatureRules.command_feature(caster, "animated_attack")
	var records_copy: Array = JSON.parse_string(JSON.stringify(GameManager.created_creatures))
	var caster_dto: Dictionary = JSON.parse_string(JSON.stringify(caster.to_dict()))
	var chars_map := {caster.character_id: caster_dto}
	var err_rec := CreatedCreatureRules.saved_error(records_copy, 2, 100)
	var err_links := AnimatedObjectRules.saved_links_error(records_copy, [room], chars_map)
	var err_effects := SpellEffects.saved_state_error(caster_dto)
	check.call(not cmd.is_empty() and err_rec.is_empty() and err_links.is_empty() and err_effects.is_empty(),
		P + "renamed animated_object exposes command feature and passes full checkpoint validation (rec='%s' links='%s' eff='%s')" % [err_rec, err_links, err_effects])

	# Ending concentration reverts the animated object back to its room object.
	SpellEffects.end_concentration(caster, [caster])
	check.call(GameManager.created_creatures.is_empty() and not bool(room["objects"][0].get("removed", true)) and not room["objects"][0].has("animation_id"),
		P + "ending concentration on renamed animated_object reverts the object cleanly")

	# Recast and verify time expiry reverts via reconcile().
	var recast := AnimatedObjectRules.cast_room(room, caster, [caster], ids, renamed)
	GameManager.campaign_elapsed_seconds = 220
	AnimatedObjectRules.reconcile()
	check.call(recast.get("success", false) and GameManager.created_creatures.is_empty() and not bool(room["objects"][0].get("removed", true)),
		P + "renamed animated_object expires at authored duration and reverts on reconcile")

	DataLoader.spells.erase(renamed["id"])
	PartyManager.characters = old_party
	GameManager.created_creatures.assign(old_records)
	GameManager.next_created_creature_id = old_next
	GameManager.campaign_elapsed_seconds = old_time
	GameManager.current_state = old_state
	GameManager.active_dungeon_state = old_dungeon

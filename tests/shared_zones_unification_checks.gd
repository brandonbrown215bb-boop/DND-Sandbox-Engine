## Step 3a: SharedZones unification + room/save persistence checks.
## Proves per ADR-0018 that a renamed/custom zone spell ID works end-to-end
## (combat zone, terrain, obscurement, triggers, aura follow, ally exemption,
## room transfer, room hazards, save validation, and cleanup) with ZERO spell-ID branches.
class_name SharedZonesUnificationChecks
extends RefCounted

const P := "SharedZones unification: "


static func _make_grid() -> HexGrid:
	var grid := HexGrid.new()
	for q in range(-4, 5):
		for r in range(-4, 5):
			var coord := Vector2i(q, r)
			if HexUtils.get_distance(Vector2i.ZERO, coord) <= 4:
				var tile := HexTile.new()
				tile.coord = coord
				grid.tiles[coord] = tile
	return grid


static func _make_room(grid: HexGrid, caster: Character, victim: Character) -> Dictionary:
	var cells: Array = []
	for coord in grid.tiles.keys():
		cells.append([coord.x, coord.y])
	return {
		"id": "shared_zones_test_room",
		"name": "Shared Zones Test Room",
		"cells": cells,
		"objects": [],
		"areas": [],
		"party_positions": {
			caster.character_id: [-2, 0],
			victim.character_id: [-1, 0],
		},
		"party_altitudes": {
			caster.character_id: 0,
			victim.character_id: 0,
		},
		"party_altitude_modes": {
			caster.character_id: "ground",
			victim.character_id: "ground",
		},
	}


static func _make_zones(grid: HexGrid, players: Array[Dictionary], monsters: Array[Dictionary]) -> CombatSpellZones:
	var hud := CombatHUD.new()
	var tracker := InitiativeTracker.new()
	tracker.current_round = 1
	var zones := CombatSpellZones.new()
	zones.collect_save_decisions = func(_a, _b, _c): return {}
	zones.collect_attack_decision = func(_a, _b, _c): return {}
	zones.collect_shield_decision = func(_a, _b, _c): return {}
	zones.check_concentration = func(_t, _d): pass
	zones.end_concentration = func(c):
		zones.end_area_concentration(c)
		c.concentrating_on.clear()
	zones.enemy_defeated = func(_t, _c): pass
	zones.refresh_grid = func(): pass
	zones.highlight_reachable = func(): pass
	zones.bind_encounter(grid, hud, tracker, players, monsters)
	return zones


## Break the fixture's callable/node cycles so nothing leaks at exit.
static func teardown(zones: CombatSpellZones, grid: HexGrid) -> void:
	var hud_node := zones.hud
	for field in ["collect_save_decisions", "collect_attack_decision", "collect_shield_decision", "check_concentration", "end_concentration", "enemy_defeated", "refresh_grid", "highlight_reachable"]:
		zones.set(field, Callable())
	zones.hex_grid = null
	zones.hud = null
	zones.tracker = null
	zones.player_entities.clear()
	zones.monster_entities.clear()
	zones.active_spell_zones.clear()
	SharedZones.bind(null)
	if hud_node != null: hud_node.free()
	for tile in grid.tiles.values():
		if tile is Object and not tile is RefCounted: tile.free()
	grid.tiles.clear()
	grid.free()


static func run(_assert: Callable) -> void:
	# 1. Schema validation for unified SharedZones fields & saved_state_error.
	var custom_id := "fixture_mire_veil_zone"
	var custom_spell := {
		"id": custom_id,
		"name": "Mire Veil",
		"execution": "shared",
		"level": 2,
		"school": "conjuration",
		"casting_time": "action",
		"range": 12,
		"target": "area",
		"attack_type": "none",
		"duration": "Concentration, up to 1 minute",
		"duration_seconds": 60,
		"concentration": true,
		"components": ["V", "S"],
		"effects": [{"type": "area_selection", "shape": "sphere", "radius": 1}],
		"zone": {
			"difficult_terrain": true,
			"obscured": "heavy",
			"obscurement_kind": "magical_darkness",
			"persist_in_room": true,
			"save_marker": true,
			"triggers": [
				{
					"on": ["enter", "end_turn"],
					"save": "DEX",
					"damage": "2d4",
					"damage_type": "necrotic",
					"half_on_save": false,
					"condition": "prone",
					"condition_lasts": "persistent",
				},
				{
					"on": ["move"],
					"damage": "1d4",
					"damage_type": "piercing",
				},
			],
			"room_hazard": {
				"on": ["enter", "end_turn"],
				"save": "DEX",
				"damage": "2d4",
				"damage_type": "necrotic",
				"condition": "prone",
				"condition_duration": 99,
				"trigger_limit": 100,
			},
			"room_zone_transfer": {
				"area_condition": "darkness_obscured",
				"radius_hexes": 1,
				"trigger_limit": 100,
			},
		},
	}
	_assert.call(SharedZones.content_error(custom_spell).is_empty() and SharedSpell.content_error(custom_spell).is_empty(), P + "custom unified zone spell passes content_error validation")

	var bad_obs := custom_spell.duplicate(true)
	bad_obs.zone["obscurement_kind"] = "glitter_mist"
	_assert.call(not SharedZones.content_error(bad_obs).is_empty(), P + "rejects invalid obscurement_kind")

	var bad_hazard := custom_spell.duplicate(true)
	bad_hazard.zone["room_hazard"] = {"on": ["enter"], "damage": "1d4", "damage_type": "invalid_type"}
	_assert.call(not SharedZones.content_error(bad_hazard).is_empty(), P + "rejects invalid room_hazard damage_type")

	var bad_transfer := custom_spell.duplicate(true)
	bad_transfer.zone["room_zone_transfer"] = {"footprint_mode": "triangle"}
	_assert.call(not SharedZones.content_error(bad_transfer).is_empty(), P + "rejects invalid room_zone_transfer footprint_mode")

	_assert.call(not SharedZones.saved_state_error({}).is_empty(), P + "saved_state_error rejects empty record")
	_assert.call(not SharedZones.saved_state_error({"spell_id": custom_id, "caster_id": "c1", "obscurement_kind": "smoke"}).is_empty(), P + "saved_state_error rejects invalid obscurement_kind")

	# 2. Core zone spells carry valid unified SharedZones metadata.
	for core_id in ["grease", "spike_growth", "entangle", "fog_cloud", "darkness", "cloud_of_daggers", "sleet_storm"]:
		var core_spell := DataLoader.get_spell(core_id)
		_assert.call(SharedZones.has_zone(core_spell) and SharedZones.content_error(core_spell).is_empty() and SharedZones.persists_in_room(core_spell), P + "core spell %s has valid unified SharedZones metadata" % core_id)
	_assert.call(SharedZones.obscurement_kind(DataLoader.get_spell("fog_cloud")) == "fog" and SharedZones.obscurement_kind(DataLoader.get_spell("darkness")) == "magical_darkness", P + "core obscurement spells declare fog and magical_darkness kinds")

	# 3. End-to-end lifecycle for renamed/custom zone spell ID (ZERO spell-ID branches).
	var aura_id := "fixture_sanctuary_aura_zone"
	var aura_spell := {
		"id": aura_id,
		"name": "Sanctuary Aura",
		"execution": "shared",
		"level": 3,
		"school": "conjuration",
		"casting_time": "action",
		"range": 0,
		"target": "self",
		"attack_type": "none",
		"duration": "Concentration, up to 1 minute",
		"duration_seconds": 60,
		"concentration": true,
		"components": ["V", "S"],
		"area_radius": 1,
		"effects": [],
		"zone": {
			"difficult_terrain": true,
			"aura_follow_caster": true,
			"exempt_allies": true,
			"triggers": [
				{
					"on": ["enter"],
					"save": "WIS",
					"damage": "2d6",
					"damage_type": "radiant",
					"half_on_save": true,
				},
			],
		},
	}
	_assert.call(SharedZones.content_error(aura_spell).is_empty(), P + "aura_follow_caster + exempt_allies custom spell passes validation")

	DataLoader.spells[custom_id] = custom_spell
	DataLoader.spells[aura_id] = aura_spell
	var prior_context: Dictionary = GameManager.transition_context.duplicate(true)
	var prior_elapsed := int(GameManager.campaign_elapsed_seconds)
	var prior_party: Dictionary = PartyManager.characters.duplicate()

	var caster := Character.new()
	var caster_scores := AbilityScores.new()
	caster_scores.intelligence = 20
	caster_scores.dexterity = 10
	caster.initialize("Mire Caster", "human", "wizard", caster_scores)
	caster.character_id = "sz_caster"
	caster.level = 5
	caster.max_hp = 40
	caster.current_hp = 40
	caster.is_alive = true

	var ally := Character.new()
	var ally_scores := AbilityScores.new()
	ally_scores.dexterity = 1
	ally.initialize("Test Ally", "human", "fighter", ally_scores)
	ally.character_id = "sz_ally"
	# A natural 20 would otherwise just meet the fixture DC.
	ally.add_modifier("roll", "save:DEX", -100, 10)
	ally.level = 5
	ally.max_hp = 50
	ally.current_hp = 50
	ally.is_alive = true

	PartyManager.characters[caster.character_id] = caster
	PartyManager.characters[ally.character_id] = ally

	var enemy := {
		"id": "sz_enemy_0",
		"name": "Bog Goblin",
		"hex_position": Vector2i(3, 0),
		"current_hp": 40,
		"max_hp": 40,
		"is_alive": true,
		"saving_throw_bonuses": {"DEX": -20, "WIS": -20},
		"conditions": {},
		"condition_sources": {},
	}
	var grid := _make_grid()
	var players: Array[Dictionary] = [
		{"character": caster, "hex_position": Vector2i(-2, 0)},
		{"character": ally, "hex_position": Vector2i(-1, 0)},
	]
	var monsters: Array[Dictionary] = [enemy]
	var zones := _make_zones(grid, players, monsters)
	var room := _make_room(grid, caster, ally)
	GameManager.campaign_elapsed_seconds = 120
	GameManager.transition_context["local_room"] = room

	# Cast custom zone via SpellCastAreas (dispatches through SharedZones FIRST).
	caster.concentrating_on = {"spell_id": custom_id, "save_dc": 18}
	var cast := SpellCastContext.new()
	cast.caster = caster
	cast.spell = custom_spell
	cast.areas = zones
	cast.hud = zones.hud
	cast.players = players
	cast.player_index = 0
	cast.target_coord = Vector2i(1, 0)
	cast.targets = Targeting.get_sphere_targets(Vector2i(1, 0), 1, grid)
	cast.slot_level_used = 2
	cast.interrupted = false
	SpellCastAreas._create_spell_cast_areas(cast)

	var source_id := str(caster.concentrating_on.get("%s_source_id" % custom_id, ""))
	var active_zone: Dictionary = zones.active_spell_zones.get(source_id, {})
	_assert.call(not source_id.is_empty() and bool(active_zone.get("shared_zone", false)), P + "custom spell ID creates shared zone via SpellCastAreas")
	_assert.call(grid.is_difficult_terrain(Vector2i(1, 0)), P + "custom zone applies difficult terrain on HexGrid")
	_assert.call(grid.obscurement_sources.has(source_id) and str(grid.obscurement_sources[source_id].get("kind", "")) == "magical_darkness", P + "custom zone registers magical_darkness obscurement source")
	_assert.call(SpellEffects.is_persisted_area_marker(custom_spell) and SpellEffects.saved_state_error(caster.to_dict()).is_empty(), P + "custom zone save_marker passes SpellEffects.saved_state_error")

	# Combat entry + move trigger on enemy.
	var hp_before_enter := int(enemy["current_hp"])
	enemy["hex_position"] = Vector2i(1, 0)
	SharedZones.trigger(zones, enemy, Vector2i(1, 0), "enter")
	SharedZones.refresh_inside(zones)
	_assert.call(int(enemy["current_hp"]) < hp_before_enter and enemy.get("conditions", {}).has("prone") and enemy.get("conditions", {}).has("darkness_obscured"), P + "custom zone combat entry deals damage, applies prone and obscurement condition")

	var hp_before_move := int(enemy["current_hp"])
	SharedZones.trigger(zones, enemy, Vector2i(0, 0), "move")
	_assert.call(int(enemy["current_hp"]) < hp_before_move, P + "custom zone combat move trigger deals per-step damage")

	# Capture combat zone into local room.
	LocalRoomCombat.capture_spell_zones(players, zones.active_spell_zones)
	var room_areas: Array = room.get("areas", [])
	_assert.call(room_areas.size() == 1 and str(room_areas[0].get("spell_id", "")) == custom_id and bool(room_areas[0].get("shared_zone", false)) and bool(room_areas[0].get("difficult_terrain", false)) and bool(room_areas[0].get("heavily_obscured", false)) and str(room_areas[0].get("obscurement_kind", "")) == "magical_darkness", P + "custom zone captures cleanly into local room with terrain, obscurement and room_hazard")
	_assert.call(SharedZones.saved_state_error(room_areas[0]).is_empty(), P + "captured custom room area passes SharedZones.saved_state_error")

	# Local room hazard on enter & end_turn without spell-ID branches.
	var ally_hp_before := ally.current_hp
	ally.remove_condition("prone")
	var enter_outcomes := LocalRoomRules.resolve_area_entries([room_areas[0]], ally)
	_assert.call(enter_outcomes.size() == 1 and int(enter_outcomes[0].get("damage", 0)) > 0 and ally.current_hp < ally_hp_before and ally.has_condition("prone"), P + "custom zone room_hazard resolves on LocalRoomRules.resolve_area_entries")

	# Advance 6 seconds to next turn and verify end_turn_area_saves triggers custom room_hazard.
	GameManager.campaign_elapsed_seconds += 6
	room["party_positions"][ally.character_id] = [1, 0]
	var ally_hp_before_end := ally.current_hp
	var end_outcomes := LocalRoomRules.end_turn_area_saves(room, ally)
	_assert.call(end_outcomes.size() == 1 and int(end_outcomes[0].get("damage", 0)) > 0 and ally.current_hp < ally_hp_before_end, P + "custom zone room_hazard resolves on LocalRoomRules.end_turn_area_saves")

	# Restore from local room back into combat.
	zones.active_spell_zones.clear()
	grid.remove_difficult_terrain(source_id)
	grid.obscurement_sources.erase(source_id)
	var restored := LocalRoomCombat.restore_spell_zones(players)
	_assert.call(restored.has(source_id) and bool(restored[source_id].get("shared_zone", false)) and str(restored[source_id].get("obscurement_kind", "")) == "magical_darkness", P + "custom zone restores cleanly from local room into combat")
	zones.active_spell_zones = restored
	SharedZones.apply_restored_zones(zones)
	_assert.call(grid.is_difficult_terrain(Vector2i(1, 0)) and grid.obscurement_sources.has(source_id), P + "restored custom zone re-applies difficult terrain and obscurement on HexGrid")

	# Concentration cleanup removes combat zone, grid flags, inside conditions, and persisted room area.
	zones.end_area_concentration(caster)
	_assert.call(not zones.active_spell_zones.has(source_id) and not grid.is_difficult_terrain(Vector2i(1, 0)) and not grid.obscurement_sources.has(source_id) and not enemy.get("conditions", {}).has("darkness_obscured") and room.get("areas", []).is_empty(), P + "ending concentration cleans up custom combat zone, grid flags, conditions and room area")

	# 4. Aura follow caster + exempt_allies check on custom aura spell ID.
	caster.concentrating_on = {"spell_id": aura_id, "save_dc": 18}
	var aura_cast := SpellCastContext.new()
	aura_cast.caster = caster
	aura_cast.spell = aura_spell
	aura_cast.areas = zones
	aura_cast.hud = zones.hud
	aura_cast.players = players
	aura_cast.player_index = 0
	aura_cast.target_coord = Vector2i(-2, 0)
	aura_cast.slot_level_used = 3
	aura_cast.interrupted = false
	var aura_source: String = await SharedZones.create(aura_cast)
	_assert.call(not aura_source.is_empty() and not grid.is_difficult_terrain(Vector2i(-2, 0)), P + "exempt_allies aura does not slow allies via global difficult terrain")
	_assert.call(SharedZones.enemy_extra_movement_cost(zones, Vector2i(-2, 0), "sz_enemy_0") == 1.0 and SharedZones.enemy_extra_movement_cost(zones, Vector2i(-2, 0), ally.character_id) == 0.0, P + "exempt_allies aura adds extra movement cost only for enemies")

	var ally_hp_aura := ally.current_hp
	SharedZones.trigger(zones, ally, Vector2i(-2, 0), "enter")
	_assert.call(ally.current_hp == ally_hp_aura, P + "exempt_allies aura skips allies on enter trigger")

	enemy["hex_position"] = Vector2i(0, 0)
	var enemy_hp_aura := int(enemy["current_hp"])
	players[0]["hex_position"] = Vector2i(-1, 0)
	SharedZones.follow_caster(zones, caster, Vector2i(-2, 0), Vector2i(-1, 0))
	_assert.call(zones.active_spell_zones[aura_source].get("center") == Vector2i(-1, 0) and int(enemy["current_hp"]) < enemy_hp_aura, P + "aura_follow_caster moves with caster and triggers on newly swept enemies")

	# Restore global state and break all RefCounted/Node cycles cleanly.
	zones.end_area_concentration(caster)
	var hud_node := zones.hud
	zones.collect_save_decisions = Callable()
	zones.collect_attack_decision = Callable()
	zones.collect_shield_decision = Callable()
	zones.check_concentration = Callable()
	zones.end_concentration = Callable()
	zones.enemy_defeated = Callable()
	zones.refresh_grid = Callable()
	zones.highlight_reachable = Callable()
	zones.hex_grid = null
	zones.hud = null
	zones.tracker = null
	zones.player_entities.clear()
	zones.monster_entities.clear()
	zones.active_spell_zones.clear()
	SharedZones.bind(null)
	if hud_node != null: hud_node.free()
	if grid != null:
		for tile in grid.tiles.values():
			if tile is Object and not tile is RefCounted:
				tile.free()
		grid.tiles.clear()
		grid.free()
	DataLoader.spells.erase(custom_id)
	DataLoader.spells.erase(aura_id)
	GameManager.transition_context = prior_context
	GameManager.campaign_elapsed_seconds = prior_elapsed
	PartyManager.characters = prior_party
	print("SHARED_ZONES_UNIFICATION_CHECKS_COMPLETE")

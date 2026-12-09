## Step 16 / CXM-37: shared zone spells and renamed-copy proofs (ADR-0018).
class_name Step16ZonesChecks
extends RefCounted


static func _char(id: String, cls: String = "druid", level: int = 5) -> Character:
	var c := Character.new()
	var scores := AbilityScores.new()
	scores.from_dict({"STR": 10, "DEX": 12, "CON": 14, "INT": 14, "WIS": 18, "CHA": 10})
	c.initialize(id, "human", cls, scores)
	c.character_id = id
	c.character_name = id
	c.level = level
	c.max_hp = 50
	c.current_hp = 50
	c.is_alive = true
	return c


static func _grid(radius: int = 8) -> HexGrid:
	var grid := HexGrid.new()
	for q in range(-radius, radius + 1):
		for r in range(-radius, radius + 1):
			var coord := Vector2i(q, r)
			if HexUtils.get_distance(Vector2i.ZERO, coord) <= radius:
				var tile := HexTile.new()
				tile.coord = coord
				tile.terrain = HexTile.TerrainType.PLAINS
				grid.add_tile(tile)
	return grid


static func _setup_combat(players: Array[Dictionary], monsters: Array[Dictionary]) -> Dictionary:
	var state := CombatState.new()
	var grid := _grid(8)
	var hud := CombatHUD.new()
	var tracker := InitiativeTracker.new()
	state.hex_grid = grid
	state.hud = hud
	state.tracker = tracker
	state.player_entities.assign(players)
	state.monster_entities.assign(monsters)
	var zones := state._spell_zones()
	SharedZones.bind(zones)
	return {"state": state, "grid": grid, "hud": hud, "tracker": tracker, "zones": zones}


static func _cleanup_combat(ctx: Dictionary) -> void:
	ctx.state.free()
	ctx.grid.free()
	ctx.hud.free()


static func _cast_ctx(ctx: Dictionary, caster: Character, player_idx: int, spell: Dictionary, target_coord: Vector2i, targets: Array = [], slot_level: int = -1) -> SpellCastContext:
	var cast := SpellCastContext.new()
	cast.caster = caster
	cast.player_index = player_idx
	cast.spell = spell
	cast.target_coord = target_coord
	cast.targets = targets
	cast.slot_level_used = slot_level if slot_level >= 0 else int(spell.get("level", 1))
	cast.areas = ctx.zones
	cast.hud = ctx.hud
	cast.players = ctx.state.player_entities
	cast.monsters = ctx.state.monster_entities
	return cast


static func _register_renamed(base_id: String, new_id: String, new_name: String) -> Dictionary:
	var copy := DataLoader.get_spell(base_id).duplicate(true)
	copy["id"] = new_id
	copy["name"] = new_name
	DataLoader.spells[new_id] = copy
	return copy


static func run(check: Callable) -> void:
	# 1. All playable CXM-37 zone spells load as valid shared zone data blocks.
	var zone_spells := [
		"pass_without_trace", "moonbeam", "conjure_animals", "spirit_guardians",
		"web", "entangle", "grease", "spike_growth", "sleet_storm", "stinking_cloud",
		"flaming_sphere", "gust_of_wind", "plant_growth", "fog_cloud", "darkness",
		"cloud_of_daggers", "silence", "daylight", "wind_wall", "wall_of_fire",
		"black_tentacles", "cloudkill", "aura_of_life", "antilife_shell",
	]
	for spell_id in zone_spells:
		var spell := DataLoader.get_spell(spell_id)
		var err := SharedSpell.content_error(spell)
		check.call(SharedSpell.uses(spell) and SharedZones.has_zone(spell) and err.is_empty() and SpellSupport.is_available(spell),
			"Step 16: '%s' is available shared zone data with zero contract errors (err='%s')" % [spell_id, err])

	# 2. Pass without Trace (and renamed copy) runs as a 30-ft following ally aura.
	await _test_pass_without_trace_aura(check, "pass_without_trace", false)
	var renamed_veil := _register_renamed("pass_without_trace", "sandbox:veil_aura_copy", "Shadow Shroud")
	await _test_pass_without_trace_aura(check, "sandbox:veil_aura_copy", true)
	DataLoader.spells.erase(renamed_veil.id)

	# 3. Renamed-copy combat zone behaviors: terrain, move triggers, aura speed halving, trigger caps, darkness dispersal.
	await _test_renamed_combat_zones(check)

	# 4. Renamed-copy room persistence, hazards, side footprint, shape-shift lock, escape check, fog dispersal.
	await _test_renamed_room_zones(check)


static func _test_pass_without_trace_aura(check: Callable, spell_id: String, is_renamed: bool) -> void:
	var tag := "renamed" if is_renamed else "core"
	var caster := _char("pwt_caster_" + tag, "druid", 5)
	var near_ally := _char("pwt_near_" + tag, "rogue", 5)
	var far_ally := _char("pwt_far_" + tag, "fighter", 5)
	var enemy := {"id": "goblin_1", "name": "Goblin", "hex_position": Vector2i(1, 0), "current_hp": 12, "max_hp": 12, "is_alive": true, "conditions": {}, "condition_sources": {}}
	var ctx := _setup_combat([
		{"character": caster, "hex_position": Vector2i.ZERO},
		{"character": near_ally, "hex_position": Vector2i(2, 0)},
		{"character": far_ally, "hex_position": Vector2i(7, 0)},
	], [enemy])
	var spell := DataLoader.get_spell(spell_id)
	caster.concentrating_on = {"spell_id": spell_id}
	var cast := _cast_ctx(ctx, caster, 0, spell, Vector2i.ZERO)
	var source_id := await SharedZones.create(cast)
	check.call(not source_id.is_empty(), "Step 16 (%s): Pass without Trace creates a shared aura zone" % tag)
	check.call(caster.has_condition("veiled") and near_ally.has_condition("veiled") and not far_ally.has_condition("veiled") and not CombatAction.has_condition(enemy, "veiled"),
		"Step 16 (%s): aura grants veiled only to caster and allies within 30 ft" % tag)
	# Move caster to (4, 0): near_ally at (2, 0) stays in 30 ft, far_ally at (7, 0) enters 30 ft.
	ctx.state.player_entities[0]["hex_position"] = Vector2i(4, 0)
	await SharedZones.follow_caster(ctx.zones, caster, Vector2i.ZERO, Vector2i(4, 0))
	check.call(near_ally.has_condition("veiled") and far_ally.has_condition("veiled"),
		"Step 16 (%s): aura follows moving caster and veils newly reached ally" % tag)
	# Move caster to (-5, 0): both allies are now > 30 ft away and lose veiled.
	ctx.state.player_entities[0]["hex_position"] = Vector2i(-5, 0)
	await SharedZones.follow_caster(ctx.zones, caster, Vector2i(4, 0), Vector2i(-5, 0))
	check.call(caster.has_condition("veiled") and not near_ally.has_condition("veiled") and not far_ally.has_condition("veiled"),
		"Step 16 (%s): allies left outside 30 ft lose veiled" % tag)
	# Ending Concentration removes zone and veiled from caster.
	ctx.zones.end_area_concentration(caster)
	check.call(not ctx.zones.active_spell_zones.has(source_id) and not caster.has_condition("veiled"),
		"Step 16 (%s): ending concentration clears aura zone and veiled" % tag)
	_cleanup_combat(ctx)


static func _test_renamed_combat_zones(check: Callable) -> void:
	var thorns := _register_renamed("spike_growth", "sandbox:thorns_copy", "Bramble Patch")
	var briars := _register_renamed("plant_growth", "sandbox:briars_copy", "Tanglewood")
	var guardians := _register_renamed("spirit_guardians", "sandbox:guardians_copy", "Radiant Choir")
	var shadow := _register_renamed("darkness", "sandbox:shadow_globe_copy", "Void Shroud")

	var caster := _char("rz_caster", "druid", 5)
	var ally := _char("rz_ally", "fighter", 5)
	var enemy := {"id": "orc_1", "name": "Orc", "hex_position": Vector2i(2, 0), "current_hp": 40, "max_hp": 40, "is_alive": true, "ability_scores": {"WIS": 8, "DEX": 10, "CON": 10, "STR": 14}, "conditions": {}, "condition_sources": {}}
	var ctx := _setup_combat([
		{"character": caster, "hex_position": Vector2i.ZERO},
		{"character": ally, "hex_position": Vector2i(1, 0)},
	], [enemy])

	# A. Renamed Spike Growth: Difficult Terrain + per-hex move damage (not capped to once per turn) + concentration cleanup.
	caster.concentrating_on = {"spell_id": thorns.id}
	var thorns_src := await SharedZones.create(_cast_ctx(ctx, caster, 0, thorns, Vector2i(2, 0), [Vector2i(2, 0), Vector2i(3, 0)]))
	check.call(ctx.grid.is_difficult_terrain(Vector2i(2, 0)) and ctx.grid.get_hex_cost(Vector2i(2, 0)) == 2.0,
		"Step 16: renamed Spike Growth marks Difficult Terrain")
	var hp_before := int(enemy.current_hp)
	var step1 := await SharedZones.trigger(ctx.zones, enemy, Vector2i(2, 0), "move")
	var step2 := await SharedZones.trigger(ctx.zones, enemy, Vector2i(3, 0), "move")
	check.call(step1.size() == 1 and step2.size() == 1 and int(enemy.current_hp) < hp_before,
		"Step 16: renamed Spike Growth triggers damage on every movement step without once-per-turn cap")
	ctx.zones.end_area_concentration(caster)
	check.call(not ctx.zones.active_spell_zones.has(thorns_src) and not ctx.grid.is_difficult_terrain(Vector2i(2, 0)),
		"Step 16: renamed Spike Growth cleans up Difficult Terrain on concentration end")

	# B. Renamed Plant Growth: 4x movement cost multiplier + outlasts_spell (no expiry rounds).
	var briars_src := await SharedZones.create(_cast_ctx(ctx, caster, 0, briars, Vector2i(2, 0), [Vector2i(2, 0)]))
	var briars_zone: Dictionary = ctx.zones.active_spell_zones.get(briars_src, {})
	check.call(ctx.grid.get_hex_cost(Vector2i(2, 0)) == 4.0 and int(briars_zone.get("rounds_remaining", 0)) == -1,
		"Step 16: renamed Plant Growth sets 4x movement cost and outlasts_spell")
	ctx.zones._remove_spell_zone(briars_src)
	check.call(ctx.grid.get_hex_cost(Vector2i(2, 0)) == 1.0, "Step 16: removing renamed Plant Growth restores movement cost")

	# C. Renamed Spirit Guardians: follows caster, exempts allies, halves enemy speed, enforces once-per-turn cap.
	caster.concentrating_on = {"spell_id": guardians.id}
	var guard_src := await SharedZones.create(_cast_ctx(ctx, caster, 0, guardians, Vector2i.ZERO))
	check.call(SharedZones.halves_speed_at(ctx.zones, enemy, Vector2i(2, 0)) and not SharedZones.halves_speed_at(ctx.zones, ally, Vector2i(1, 0)),
		"Step 16: renamed Spirit Guardians halves enemy speed and exempts allies")
	var first_hit := await SharedZones.trigger(ctx.zones, enemy, Vector2i(2, 0), "enter")
	var second_hit := await SharedZones.trigger(ctx.zones, enemy, Vector2i(2, 0), "end_turn")
	check.call(first_hit.size() == 1 and second_hit.is_empty(),
		"Step 16: renamed Spirit Guardians enforces once-per-turn trigger cap across enter and end_turn")
	ctx.zones.end_area_concentration(caster)
	check.call(not ctx.zones.active_spell_zones.has(guard_src), "Step 16: renamed Spirit Guardians cleans up on concentration end")

	# D. Renamed Darkness: disperses overlapping light markers on create and is dispelled by Daylight/Sunburst.
	ctx.zones.light_spell_markers["torch_bearer"] = {"position": [2, 0]}
	caster.concentrating_on = {"spell_id": shadow.id}
	var shadow_src := await SharedZones.create(_cast_ctx(ctx, caster, 0, shadow, Vector2i(2, 0), [Vector2i(2, 0)]))
	check.call(not ctx.zones.light_spell_markers.has("torch_bearer") and SpellZoneTerrain.light_is_dispersed_by_darkness(ctx.zones.active_spell_zones, Vector2i(2, 0), 2),
		"Step 16: renamed Darkness disperses overlapping light markers generically")
	var dispelled := SpellZoneTerrain.dispel_darkness_in_area(ctx.zones, [Vector2i(2, 0)])
	check.call(dispelled == 1 and not ctx.zones.active_spell_zones.has(shadow_src),
		"Step 16: dispel_darkness_in_area dispels renamed magical darkness zone")

	_cleanup_combat(ctx)
	for sid in [thorns.id, briars.id, guardians.id, shadow.id]:
		DataLoader.spells.erase(sid)


static func _test_renamed_room_zones(check: Callable) -> void:
	var flame := _register_renamed("wall_of_fire", "sandbox:flame_curtain_copy", "Flame Curtain")
	var moon := _register_renamed("moonbeam", "sandbox:silver_pillar_copy", "Silver Pillar")
	var vines := _register_renamed("black_tentacles", "sandbox:grasping_vines_copy", "Grasping Vines")
	var mist := _register_renamed("fog_cloud", "sandbox:mist_bank_copy", "Mist Bank")

	var caster := _char("rm_caster", "wizard", 7)
	var victim := _char("rm_victim", "druid", 5)
	var prev_party := PartyManager.characters.duplicate()
	PartyManager.characters[caster.character_id] = caster
	PartyManager.characters[victim.character_id] = victim
	var prev_time := GameManager.campaign_elapsed_seconds
	GameManager.campaign_elapsed_seconds = 120

	var cells: Array = []
	for x in range(0, 6):
		cells.append([x, 0])
	var room := {
		"id": "step16_test_room",
		"cells": cells,
		"areas": [],
		"objects": [],
		"party_positions": {caster.character_id: [0, 0], victim.character_id: [1, 0]},
	}

	# A. Renamed Wall of Fire: capture_to_room preserves dangerous_footprint, contains() uses it generically, enter vs end_turn keys stay separate.
	var flame_src := "zone:%s:%s:1" % [flame.id, caster.character_id]
	caster.concentrating_on = {"spell_id": flame.id, "%s_source_id" % flame.id: flame_src}
	var flame_zone := {
		"source_id": flame_src, "spell_id": flame.id, "caster_id": caster.character_id, "shared_zone": true,
		"center": Vector2i(2, 0), "coords": [Vector2i(2, 0)], "dangerous_coords": [Vector2i(2, 0), Vector2i(3, 0)],
		"radius_hexes": 1, "concentration": true, "rounds_remaining": 10, "save_dc": 15, "slot_level": 4, "damage_formula": "5d8",
	}
	var cap_flame := SharedZones.capture_to_room(room, [caster, victim], flame_zone, flame_src)
	var flame_area: Dictionary = cap_flame.get("area", {})
	check.call(cap_flame.get("success", false) and flame_area.has("dangerous_footprint"),
		"Step 16: capture_to_room preserves dangerous_footprint for renamed side_hazard zone")
	check.call(not LocalRoomAreas.contains(flame_area, Vector2i(3, 0), true) and LocalRoomAreas.contains(flame_area, Vector2i(3, 0), false),
		"Step 16: LocalRoomAreas.contains uses dangerous_footprint generically without wall_of_fire ID check")
	var entered_wall := LocalRoomAreas.enter(room, victim.character_id, Vector2i(1, 0), Vector2i(2, 0), GameManager.campaign_elapsed_seconds)
	var enter_out := SharedZones.resolve_room_hazard(flame_area, victim, "enter", [caster, victim])
	var end_out := SharedZones.resolve_room_hazard(flame_area, victim, "end_turn", [caster, victim])
	var dup_end := SharedZones.resolve_room_hazard(flame_area, victim, "end_turn", [caster, victim])
	check.call(entered_wall.size() == 1 and int(enter_out.get("damage", 0)) > 0 and int(end_out.get("damage", 0)) > 0 and dup_end.is_empty(),
		"Step 16: renamed side_hazard room zone separates enter and end_turn once-per-turn keys")

	# B. Renamed Moonbeam: locks_shape_shift reverts Wild Shape on fail and clears on leave.
	victim.current_hp = victim.max_hp
	victim.is_alive = true
	var moon_src := "zone:%s:%s:2" % [moon.id, caster.character_id]
	caster.concentrating_on = {"spell_id": moon.id, "%s_source_id" % moon.id: moon_src}
	var moon_area := {
		"id": "moon_copy:1", "spell_id": moon.id, "caster_id": caster.character_id,
		"concentration_source_id": moon_src, "shared_zone": true,
		"center": [4, 0], "footprint": [[4, 0]], "radius_hexes": 1,
		"expires_at_seconds": GameManager.campaign_elapsed_seconds + 60,
		"trigger_limit": 100, "save_dc": 99, "damage_formula": "1d4",
	}
	room["areas"] = [moon_area]
	victim.wild_shape_state = {"form_id": "wolf", "form_name": "Wolf"}
	var moon_out := SharedZones.resolve_room_hazard(moon_area, victim, "enter", [caster, victim])
	check.call(bool(moon_out.get("shape_reverted", false)) and victim.has_condition("shape_shift_locked"),
		"Step 16: renamed Moonbeam room hazard reverts shape-shift and applies shape_shift_locked")
	LocalRoomAreas.leave(room, victim, Vector2i(4, 0), Vector2i(5, 0))
	check.call(not victim.has_condition("shape_shift_locked"),
		"Step 16: LocalRoomAreas.leave clears shape_shift_locked for renamed zone")

	# C. Renamed Black Tentacles: escape_room_zone uses zone.escape_check and once-per-turn enter ledger works generically.
	var vines_src := "zone:%s:%s:3" % [vines.id, caster.character_id]
	var vines_area := {
		"id": "vines_copy:1", "spell_id": vines.id, "caster_id": caster.character_id,
		"concentration_source_id": vines_src, "shared_zone": true,
		"center": [2, 0], "footprint": [[2, 0]], "radius_hexes": 1,
		"expires_at_seconds": GameManager.campaign_elapsed_seconds + 60,
		"trigger_limit": 100, "save_dc": 1, "damage_formula": "1d4",
	}
	room["areas"] = [vines_area]
	room["party_positions"][victim.character_id] = [2, 0]
	CombatAction.apply_condition(victim, "restrained", 99, vines_src)
	var esc := SharedZones.escape_room_zone(room, victim, true)
	check.call(esc.get("success", false) and not victim.has_condition("restrained"),
		"Step 16: SharedZones.escape_room_zone escapes a renamed escape_check zone")
	var first_enter := LocalRoomAreas.enter(room, victim.character_id, Vector2i(1, 0), Vector2i(2, 0), GameManager.campaign_elapsed_seconds)
	var second_enter := LocalRoomAreas.enter(room, victim.character_id, Vector2i(1, 0), Vector2i(2, 0), GameManager.campaign_elapsed_seconds)
	check.call(first_enter.size() == 1 and second_enter.is_empty(),
		"Step 16: LocalRoomAreas.enter enforces once-per-turn cap for renamed room_hazard zone")

	# D. Renamed Fog Cloud: capture_to_room + is_fog_area recognizes it and Create or Destroy Water disperses it.
	var mist_src := "zone:%s:%s:4" % [mist.id, caster.character_id]
	caster.concentrating_on = {"spell_id": mist.id, "%s_source_id" % mist.id: mist_src}
	room["areas"] = []
	var mist_zone := {
		"source_id": mist_src, "spell_id": mist.id, "caster_id": caster.character_id, "shared_zone": true,
		"center": Vector2i(2, 0), "coords": [Vector2i(2, 0)], "radius_hexes": 1,
		"concentration": true, "rounds_remaining": 100, "obscurement_kind": "fog", "heavily_obscured": true,
	}
	var cap_mist := SharedZones.capture_to_room(room, [caster, victim], mist_zone, mist_src)
	var mist_area: Dictionary = cap_mist.get("area", {})
	check.call(cap_mist.get("success", false) and SharedZones.is_fog_area(mist_area), "Step 16: SharedZones.is_fog_area recognizes renamed fog zone")
	caster.spell_slots = {"1": 1}
	caster.known_spells.assign(["create_or_destroy_water"])
	caster.inventory.add_item("component_pouch")
	var clear_res := LocalRoomRules.create_or_destroy_water_area(room, "clear_fog", Vector2i(2, 0), caster, [caster, victim])
	check.call(clear_res.get("success", false) and room["areas"].is_empty() and caster.concentrating_on.is_empty(),
		"Step 16: Create or Destroy Water clears renamed fog zone and ends caster concentration (%s)" % str(clear_res.get("message", "")))

	GameManager.campaign_elapsed_seconds = prev_time
	PartyManager.characters = prev_party
	for sid in [flame.id, moon.id, vines.id, mist.id]:
		DataLoader.spells.erase(sid)

class_name SourceBenefitExpansionChecks
extends RefCounted

const CUSTOM_SPELL_ID := "fixture:sbe_custom_aegis"


static func _make_actor(id: String, name: String) -> Character:
	var c := Character.new()
	var scores := AbilityScores.new()
	scores.strength = 10
	scores.dexterity = 10
	scores.constitution = 12
	scores.intelligence = 16
	scores.wisdom = 14
	scores.charisma = 12
	c.initialize(name, "human", "wizard", scores)
	c.character_id = id
	c.spell_slots["3"] = 2
	c.known_spells.append(CUSTOM_SPELL_ID)
	return c


static func run(check: Callable) -> void:
	# 1. Core SRD spells declare grant_source_benefits in JSON.
	for spell_id in ["fly", "spider_climb", "water_walk", "levitate", "freedom_of_movement", "barkskin", "heroism"]:
		check.call(SourceBenefitRules.spell_has_declared_benefits(spell_id), "SBE: SRD spell '%s' declares grant_source_benefits" % spell_id)

	# 2. Validation accepts valid expanded projections and refuses malformed ones.
	var valid_payload := [
		{"stat": "AC", "amount": 1},
		{"ac_floor": 17},
		{"movement_modes": {"fly_feet": 50, "climb_equal_speed": true, "swim_equal_speed": true, "water_walk": true, "levitate": true}},
		{"condition_immunities": ["frightened"]},
		{"condition_immunities": ["paralyzed", "restrained"], "magical_only": true},
		{"ignore_difficult_terrain": true},
	]
	check.call(SourceBenefitRules.benefits_error(valid_payload).is_empty(), "SBE: valid expanded source_benefits payload passes benefits_error")

	var invalid_payloads := [
		[{"ac_floor": 0}],
		[{"ac_floor": 31}],
		[{"ac_floor": 16.5}],
		[{"ac_floor": true}],
		[{"ac_floor": 17, "extra": 1}],
		[{"ac_floor": 16}, {"ac_floor": 17}],
		[{"movement_modes": {}}],
		[{"movement_modes": {"fly_feet": 7}}],
		[{"movement_modes": {"fly_feet": 0}}],
		[{"movement_modes": {"water_walk": false}}],
		[{"movement_modes": {"teleport": true}}],
		[{"movement_modes": {"water_walk": true}}, {"movement_modes": {"levitate": true}}],
		[{"condition_immunities": []}],
		[{"condition_immunities": ["Frightened"]}],
		[{"condition_immunities": ["frightened", "frightened"]}],
		[{"condition_immunities": ["frightened"], "magical_only": "yes"}],
		[{"ignore_difficult_terrain": false}],
		[{"ignore_difficult_terrain": true}, {"ignore_difficult_terrain": true}],
	]
	for bad in invalid_payloads:
		check.call(not SourceBenefitRules.benefits_error(bad).is_empty(), "SBE: malformed source_benefits rejected: %s" % str(bad))

	# 3. ADR-0018 proof: a renamed/custom spell ID grants all expanded projections with zero spell-ID branches.
	var custom_spell := {
		"id": CUSTOM_SPELL_ID,
		"name": "Custom Aegis",
		"level": 3,
		"school": "transmutation",
		"casting_time": "action",
		"range": 6,
		"target": "single_ally",
		"attack_type": "none",
		"duration": "10 minutes",
		"duration_seconds": 600,
		"concentration": false,
		"execution": "shared",
		"effects": [
			{
				"type": "grant_source_benefits",
				"benefits": [
					{"ac_floor": 17},
					{"movement_modes": {"fly_feet": 50, "climb_equal_speed": true, "swim_equal_speed": true, "water_walk": true, "levitate": true}},
					{"condition_immunities": ["frightened"]},
					{"condition_immunities": ["paralyzed", "restrained"], "magical_only": true},
					{"ignore_difficult_terrain": true},
				],
			}
		],
	}
	check.call(SharedSpell.content_error(custom_spell).is_empty(), "SBE: custom renamed spell validates through SharedSpell.content_error: %s" % SharedSpell.content_error(custom_spell))
	var had_prev := DataLoader.spells.has(CUSTOM_SPELL_ID)
	var prev_spell: Dictionary = DataLoader.spells.get(CUSTOM_SPELL_ID, {})
	DataLoader.spells[CUSTOM_SPELL_ID] = custom_spell

	var caster := _make_actor("sbe_caster", "SBE Caster")
	var target := _make_actor("sbe_target", "SBE Target")
	var base_ac := target.get_ac()
	var walk_feet := target.movement_speed_feet("walk")
	check.call(base_ac < 17 and target.movement_speed_feet("fly") == 0 and target.movement_speed_feet("climb") == 0 and target.movement_speed_feet("swim") == 0, "SBE: target starts below AC 17 with no special movement modes")

	var cast_result := SpellResolver.resolve(caster, target, custom_spell, true)
	var source_id := str(cast_result.get("effect_cast", {}).get("source_id", ""))
	check.call(cast_result.get("success", false) and not source_id.is_empty(), "SBE: custom renamed spell resolves through SpellResolver")

	# AC floor
	check.call(target.get_ac() == 17, "SBE: renamed spell grants ac_floor 17 without spell-ID branches (ac=%d)" % target.get_ac())
	target.base_ac = 19
	check.call(target.get_ac() == 19, "SBE: ac_floor does not lower an already-higher AC (ac=%d)" % target.get_ac())
	target.base_ac = base_ac

	# Movement speeds & modes
	check.call(target.movement_speed_feet("fly") == 50, "SBE: renamed spell grants fly_feet 50 (fly=%d)" % target.movement_speed_feet("fly"))
	check.call(target.movement_speed_feet("climb") == walk_feet, "SBE: renamed spell grants climb_equal_speed (%d == %d)" % [target.movement_speed_feet("climb"), walk_feet])
	check.call(target.movement_speed_feet("swim") == walk_feet, "SBE: renamed spell grants swim_equal_speed (%d == %d)" % [target.movement_speed_feet("swim"), walk_feet])
	check.call(SourceBenefitRules.has_movement_mode(target, "water_walk") and SourceBenefitRules.has_movement_mode(target, "levitate"), "SBE: renamed spell grants water_walk and levitate modes")
	check.call(SourceBenefitRules.ignores_difficult_terrain(target), "SBE: renamed spell grants ignore_difficult_terrain")

	# LocalRoomRules movement modes (water_walk, levitate, difficult terrain)
	var room_def := {
		"id": "sbe_room",
		"name": "SBE Room",
		"cells": [[-1, 0], [0, 0], [1, 0], [2, 0]],
		"cell_terrains": [{"position": [0, 0], "surface": "water"}],
		"cell_ceilings": [{"position": [-1, 0], "feet": 25}, {"position": [0, 0], "feet": 25}, {"position": [1, 0], "feet": 25}, {"position": [2, 0], "feet": 25}],
		"party_positions": {target.character_id: [-1, 0]},
	}
	var room_state := LocalRoomRules.create(room_def, [target])
	room_state["party_positions"] = {target.character_id: [-1, 0]}
	room_state["cell_terrains"] = [{"position": [0, 0], "surface": "water"}]
	room_state["cell_ceilings"] = [{"position": [-1, 0], "feet": 25}, {"position": [0, 0], "feet": 25}, {"position": [1, 0], "feet": 25}]
	var grid := HexGrid.new()
	for pos in [Vector2i(-1, 0), Vector2i(0, 0), Vector2i(1, 0)]:
		var tile := HexTile.new()
		tile.coord = pos
		tile.terrain = HexTile.TerrainType.WATER if pos == Vector2i(0, 0) else HexTile.TerrainType.ROAD
		tile.custom_properties["blocks_movement"] = pos == Vector2i(0, 0)
		grid.add_tile(tile)
	grid.add_difficult_terrain("sbe_diff", [Vector2i(1, 0)])
	var walk_over_water := LocalRoomRules.move(room_state, target, Vector2i(0, 0), grid, "walk")
	var difficult_step := LocalRoomRules.move(room_state, target, Vector2i(1, 0), grid, "walk")
	var levitate_up := LocalRoomRules.change_levitation_altitude(room_state, target, 10)
	check.call(walk_over_water.get("success", false), "SBE: renamed spell water_walk crosses water on foot in LocalRoomRules")
	check.call(difficult_step.get("success", false) and int(difficult_step.get("movement_cost_feet", 0)) == 5, "SBE: renamed spell ignore_difficult_terrain removes difficult terrain surcharge (cost=%s)" % str(difficult_step.get("movement_cost_feet", -1)))
	check.call(levitate_up.get("success", false) and LocalRoomRules.can_stay_aloft(target), "SBE: renamed spell levitate changes altitude and stays aloft in LocalRoomRules")
	grid.free()

	# Condition immunities (unconditional vs magical_only)
	check.call(CombatAction.is_immune_to_condition(target, "frightened"), "SBE: renamed spell grants unconditional frightened immunity")
	CombatAction.apply_condition(target, "frightened", 3, "nonmagical:roar")
	check.call(not target.has_condition("frightened"), "SBE: unconditional frightened immunity blocks nonmagical fear")
	CombatAction.apply_condition(target, "paralyzed", 3, "spell:enemy:1")
	CombatAction.apply_condition(target, "restrained", 3, "spell:enemy:2")
	check.call(not target.has_condition("paralyzed") and not target.has_condition("restrained"), "SBE: magical_only immunity blocks spell-sourced paralyzed and restrained")
	CombatAction.apply_condition(target, "restrained", 3, "net:trap")
	check.call(target.has_condition("restrained"), "SBE: magical_only immunity does not block nonmagical restraint")
	target.remove_condition("restrained")

	# Save / load round-trip and tamper rejection
	var dto: Dictionary = JSON.parse_string(JSON.stringify(target.to_dict()))
	var cast_err := SourceBenefitRules.saved_cast_error(dto)
	var state_err := SpellEffects.saved_state_error(dto)
	check.call(cast_err.is_empty() and state_err.is_empty(), "SBE: saved expanded source_benefits passes checkpoint validation (cast='%s' state='%s')" % [cast_err, state_err])
	var restored := Character.new()
	restored.from_dict(dto)
	check.call(restored.get_ac() == 17 and restored.movement_speed_feet("fly") == 50 and restored.movement_speed_feet("climb") == walk_feet and SourceBenefitRules.has_movement_mode(restored, "water_walk") and SourceBenefitRules.has_movement_mode(restored, "levitate") and SourceBenefitRules.ignores_difficult_terrain(restored) and CombatAction.is_immune_to_condition(restored, "frightened"), "SBE: reload preserves all expanded source_benefits projections")

	var tampered := dto.duplicate(true)
	tampered.spell_effects[source_id].source_benefits[0].ac_floor = 20
	check.call(not SourceBenefitRules.saved_cast_error(tampered).is_empty(), "SBE: tampered saved ac_floor fails saved_cast_error")

	# Dismissal cleanly ends all projections
	check.call(SourceBenefitRules.dismiss(target, source_id), "SBE: custom renamed source benefit cast can be dismissed")
	check.call(target.get_ac() == base_ac and target.movement_speed_feet("fly") == 0 and target.movement_speed_feet("climb") == 0 and not SourceBenefitRules.has_movement_mode(target, "water_walk") and not SourceBenefitRules.ignores_difficult_terrain(target) and not CombatAction.is_immune_to_condition(target, "frightened"), "SBE: dismissing cast removes all expanded projections")

	if had_prev:
		DataLoader.spells[CUSTOM_SPELL_ID] = prev_spell
	else:
		DataLoader.spells.erase(CUSTOM_SPELL_ID)

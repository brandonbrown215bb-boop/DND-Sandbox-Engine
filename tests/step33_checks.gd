## Step 33 verification checks: CXM-29 (Selective barriers & crossings: Tiny Hut,
## Wind Wall, Magic Circle) and CXM-56 (Combat containment: Swallow, Extradimensional
## Space, Following Cargo), plus ADR-0018 neutral renamed fixtures.
class_name Step33Checks
extends RefCounted


static func run(_assert: Callable) -> void:
	_check_adr0018_and_shared_zone_schema(_assert)
	_check_tiny_hut_barrier(_assert)
	_check_wind_wall_barrier(_assert)
	_check_magic_circle_barrier(_assert)
	_check_swallow_containment(_assert)
	_check_extradimensional_space(_assert)
	_check_following_cargo(_assert)
	_check_neutral_renamed_fixtures(_assert)


static func _make_creature(cid: String, size_name: String = "medium", ctype: String = "humanoid", hp: int = 30, pos: Vector2i = Vector2i.ZERO) -> Dictionary:
	return {
		"id": cid,
		"name": cid.capitalize(),
		"size": size_name,
		"creature_type": ctype,
		"current_hp": hp,
		"max_hp": hp,
		"is_alive": true,
		"hex_position": pos,
		"ability_scores": {"STR": 12, "DEX": 12, "CON": 12, "INT": 12, "WIS": 12, "CHA": 12},
		"conditions": {},
		"condition_sources": {},
	}


static func _check_adr0018_and_shared_zone_schema(_assert: Callable) -> void:
	var barrier_src := FileAccess.get_file_as_string("res://src/spells/barrier_rules.gd")
	var contain_src := FileAccess.get_file_as_string("res://src/combat/containment_rules.gd")
	var forbidden := [
		"\"tiny_hut\"", "\"leomunds_tiny_hut\"", "\"wind_wall\"", "\"magic_circle\"",
		"\"giant_frog\"", "\"rope_trick\"", "\"floating_disk\"", "\"tensers_floating_disk\"",
	]
	var leaked: Array[String] = []
	for token in forbidden:
		if barrier_src.contains(token) or contain_src.contains(token):
			leaked.append(token)
	_assert.call(leaked.is_empty(), "Step33 ADR-0018: BarrierRules and CombatContainmentRules have zero spell/creature ID branches (found=%s)" % str(leaked))

	# SharedZones declarative barrier schema validation.
	var valid_spell := {
		"id": "neutral_ward_zone",
		"name": "Neutral Ward Zone",
		"level": 3,
		"target": "area",
		"duration_seconds": 3600,
		"effects": [{"type": "area_selection", "shape": "sphere", "radius": 2}],
		"zone": {
			"barrier": {
				"mode": "encapsulation",
				"snapshot_initial_occupants": true,
				"block_excluded_creatures": true,
				"blocks_spells_up_to_level": 3,
			},
		},
	}
	_assert.call(SharedZones.zone_error(valid_spell).is_empty(), "Step33: SharedZones accepts valid declarative barrier policy")
	var bad_spell := valid_spell.duplicate(true)
	bad_spell["zone"]["barrier"]["unknown_key"] = true
	_assert.call(not SharedZones.zone_error(bad_spell).is_empty(), "Step33: SharedZones rejects unknown barrier policy key")

	var valid_saved := {
		"spell_id": "neutral_ward_zone",
		"caster_id": "caster_1",
		"barrier": {"mode": "circle", "filtered_creature_types": ["fiend"], "reversed": true},
	}
	_assert.call(SharedZones.saved_state_error(valid_saved).is_empty(), "Step33: SharedZones.saved_state_error accepts valid barrier")
	var bad_saved := valid_saved.duplicate(true)
	bad_saved["barrier"] = {"mode": "invalid_mode"}
	_assert.call(not SharedZones.saved_state_error(bad_saved).is_empty(), "Step33: SharedZones.saved_state_error rejects invalid barrier mode")


static func _check_tiny_hut_barrier(_assert: Callable) -> void:
	var policy := {
		"mode": "encapsulation",
		"snapshot_initial_occupants": true,
		"max_permitted_creatures": 9,
		"permitted_sizes": ["tiny", "small", "medium"],
		"block_excluded_creatures": true,
		"block_unpermitted_objects": true,
		"blocks_spells_up_to_level": 3,
		"end_on_caster_leave": true,
		"single_instance_per_caster": true,
	}
	var footprint := [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1)]
	var caster := _make_creature("caster_a", "medium", "humanoid", 30, Vector2i(0, 0))
	var ally := _make_creature("ally_1", "medium", "humanoid", 30, Vector2i(1, 0))
	var large_mount := _make_creature("horse_1", "large", "beast", 30, Vector2i(0, 1))
	var intruder := _make_creature("bandit_1", "medium", "humanoid", 20, Vector2i(3, 0))
	var permitted_arrow := {"id": "arrow_inside_1", "kind": "arrow", "hex_position": Vector2i(0, 0)}
	var outside_arrow := {"id": "arrow_outside_1", "kind": "arrow", "hex_position": Vector2i(3, 0)}

	var active_barriers := {}
	var hut := BarrierRules.create_barrier("hut_a_1", "caster_a", policy, footprint, {
		"group_key": "dome_group",
		"active_barriers": active_barriers,
		"initial_creatures": [caster, ally, large_mount, intruder],
		"initial_objects": [permitted_arrow, outside_arrow],
	})
	_assert.call(bool(hut.get("ok", false)) and "caster_a" in hut.permitted_creature_ids and "ally_1" in hut.permitted_creature_ids, "Step33 TinyHut: snapshots caster and permitted Medium creature inside dome")
	_assert.call("horse_1" in hut.excluded_initial_creature_ids and "bandit_1" in hut.excluded_initial_creature_ids, "Step33 TinyHut: excludes Large creature and outside creature from snapshot")
	_assert.call("arrow_inside_1" in hut.permitted_object_ids and "arrow_outside_1" not in hut.permitted_object_ids, "Step33 TinyHut: snapshots only objects inside dome")

	# Permitted creature & object cross freely.
	var ally_cross := BarrierRules.evaluate_creature_crossing(hut, ally, Vector2i(1, 0), Vector2i(2, 0), {"movement_cost_feet": 5})
	_assert.call(bool(ally_cross.allowed) and int(ally_cross.spent_distance_feet) == 5, "Step33 TinyHut: permitted creature crosses freely")
	var inside_proj := BarrierRules.evaluate_projectile_crossing(hut, permitted_arrow, Vector2i(0, 0), Vector2i(3, 0))
	_assert.call(bool(inside_proj.allowed), "Step33 TinyHut: permitted object crosses freely")

	# Excluded creature & outside object blocked with zero distance/payload spent.
	var bandit_cross := BarrierRules.evaluate_creature_crossing(hut, intruder, Vector2i(3, 0), Vector2i(1, 0), {"movement_cost_feet": 10})
	_assert.call(not bool(bandit_cross.allowed) and int(bandit_cross.spent_distance_feet) == 0 and not bool(bandit_cross.spent_payload), "Step33 TinyHut: excluded creature blocked and spends 0 distance/payload")
	var outside_proj := BarrierRules.evaluate_projectile_crossing(hut, outside_arrow, Vector2i(3, 0), Vector2i(0, 0))
	_assert.call(not bool(outside_proj.allowed) and not bool(outside_proj.spent_payload), "Step33 TinyHut: unpermitted object blocked across boundary")

	# Spell level <= 3 blocked across boundary; level 4+ allowed; internal spell allowed.
	var lvl3 := BarrierRules.evaluate_spell_crossing(hut, {"level": 3}, Vector2i(3, 0), Vector2i(0, 0), 3)
	_assert.call(not bool(lvl3.allowed) and str(lvl3.reason) == "spell_level_blocked" and not bool(lvl3.spent_payload), "Step33 TinyHut: blocks level 3 spell across boundary without spending payload")
	var lvl4 := BarrierRules.evaluate_spell_crossing(hut, {"level": 4}, Vector2i(3, 0), Vector2i(0, 0), 4)
	_assert.call(bool(lvl4.allowed), "Step33 TinyHut: allows level 4+ spell across boundary")
	var internal_lvl1 := BarrierRules.evaluate_spell_crossing(hut, {"level": 1}, Vector2i(0, 0), Vector2i(1, 0), 1)
	_assert.call(bool(internal_lvl1.allowed), "Step33 TinyHut: allows spell cast entirely inside dome")

	# Second caster's dome stays active when caster_a recasts.
	var hut_b := BarrierRules.create_barrier("hut_b_1", "caster_b", policy, [Vector2i(5, 5)], {
		"group_key": "dome_group",
		"active_barriers": active_barriers,
	})
	var hut_a2 := BarrierRules.create_barrier("hut_a_2", "caster_a", policy, footprint, {
		"group_key": "dome_group",
		"active_barriers": active_barriers,
		"initial_creatures": [caster],
	})
	_assert.call(not bool(hut.active) and str(hut.ended_reason) == "recast" and "hut_a_1" in hut_a2.collapsed_source_ids, "Step33 TinyHut: recasting collapses caster's own prior dome")
	_assert.call(bool(hut_b.active), "Step33 TinyHut: recasting does NOT collapse another caster's dome")

	# Caster leaving collapses dome immediately.
	var leave_res := BarrierRules.evaluate_creature_crossing(hut_a2, caster, Vector2i(0, 0), Vector2i(2, 0), {"movement_cost_feet": 10})
	_assert.call(bool(leave_res.allowed) and bool(leave_res.barrier_ended) and not bool(hut_a2.active) and str(hut_a2.ended_reason) == "caster_left", "Step33 TinyHut: caster leaving ends dome immediately")


static func _check_wind_wall_barrier(_assert: Callable) -> void:
	var policy := {
		"mode": "wall",
		"deflects_projectile_kinds": ["arrow", "bolt", "ordinary_projectile"],
		"allows_projectile_kinds": ["boulder", "siege_projectile"],
		"disperses_gas": true,
		"blocks_flying_sizes": ["tiny", "small"],
	}
	var wall := BarrierRules.create_barrier("wall_1", "caster_w", policy, [Vector2i(2, 0), Vector2i(2, 1)])
	var arrow := BarrierRules.evaluate_projectile_crossing(wall, {"kind": "arrow"}, Vector2i(0, 0), Vector2i(4, 0))
	_assert.call(not bool(arrow.allowed) and bool(arrow.deflected) and not bool(arrow.spent_payload), "Step33 WindWall: deflects arrow crossing wall")
	var bolt := BarrierRules.evaluate_projectile_crossing(wall, {"kind": "bolt"}, Vector2i(0, 0), Vector2i(4, 0))
	_assert.call(not bool(bolt.allowed) and bool(bolt.deflected), "Step33 WindWall: deflects crossbow bolt")
	var boulder := BarrierRules.evaluate_projectile_crossing(wall, {"kind": "boulder"}, Vector2i(0, 0), Vector2i(4, 0))
	_assert.call(bool(boulder.allowed) and not bool(boulder.deflected), "Step33 WindWall: allows boulder through wall")
	var siege := BarrierRules.evaluate_projectile_crossing(wall, {"kind": "siege_projectile"}, Vector2i(0, 0), Vector2i(4, 0))
	_assert.call(bool(siege.allowed), "Step33 WindWall: allows heavy siege projectile through wall")

	var gas := BarrierRules.evaluate_gas_crossing(wall, {"gas": true}, [Vector2i(1, 0), Vector2i(2, 0)])
	_assert.call(not bool(gas.allowed) and bool(gas.dispersed), "Step33 WindWall: disperses gas/vapor overlapping wall")

	var sprite := _make_creature("sprite_1", "tiny", "fey")
	var hawk := _make_creature("hawk_1", "small", "beast")
	var eagle := _make_creature("eagle_1", "medium", "beast")
	var tiny_fly := BarrierRules.evaluate_creature_crossing(wall, sprite, Vector2i(0, 0), Vector2i(4, 0), {"movement_mode": "fly", "movement_cost_feet": 20})
	_assert.call(not bool(tiny_fly.allowed) and int(tiny_fly.spent_distance_feet) == 0, "Step33 WindWall: blocks Tiny flying creature with 0 distance spent")
	var small_fly := BarrierRules.evaluate_creature_crossing(wall, hawk, Vector2i(0, 0), Vector2i(4, 0), {"movement_mode": "fly", "movement_cost_feet": 20})
	_assert.call(not bool(small_fly.allowed) and int(small_fly.spent_distance_feet) == 0, "Step33 WindWall: blocks Small flying creature")
	var small_walk := BarrierRules.evaluate_creature_crossing(wall, hawk, Vector2i(0, 0), Vector2i(4, 0), {"movement_mode": "walk", "movement_cost_feet": 20})
	_assert.call(bool(small_walk.allowed), "Step33 WindWall: allows Small walking creature")
	var med_fly := BarrierRules.evaluate_creature_crossing(wall, eagle, Vector2i(0, 0), Vector2i(4, 0), {"movement_mode": "fly", "movement_cost_feet": 20})
	_assert.call(bool(med_fly.allowed), "Step33 WindWall: allows Medium flying creature")


static func _check_magic_circle_barrier(_assert: Callable) -> void:
	var policy := {
		"mode": "circle",
		"filtered_creature_types": ["fiend", "undead", "celestial", "elemental", "fey"],
		"reversed": false,
		"planar_crossing_save": {"ability": "CHA", "dc": 15},
	}
	var circle_coords := [Vector2i(0, 0), Vector2i(1, 0)]
	var normal_circle := BarrierRules.create_barrier("mc_1", "cleric_1", policy, circle_coords, {"save_dc": 15})
	var fiend := _make_creature("imp_1", "tiny", "fiend")
	var human := _make_creature("guard_1", "medium", "humanoid")

	var fiend_in := BarrierRules.evaluate_creature_crossing(normal_circle, fiend, Vector2i(2, 0), Vector2i(0, 0), {"movement_cost_feet": 10})
	_assert.call(not bool(fiend_in.allowed) and int(fiend_in.spent_distance_feet) == 0, "Step33 MagicCircle: normal circle blocks Fiend entering with 0 distance spent")
	var human_in := BarrierRules.evaluate_creature_crossing(normal_circle, human, Vector2i(2, 0), Vector2i(0, 0), {"movement_cost_feet": 10})
	_assert.call(bool(human_in.allowed), "Step33 MagicCircle: normal circle allows Humanoid entering")

	# Reversed circle traps filtered type inside and gates teleportation behind CHA save.
	var reversed_circle := BarrierRules.create_barrier("mc_rev", "cleric_1", policy, circle_coords, {"reversed": true, "save_dc": 15})
	var fiend_enter_rev := BarrierRules.evaluate_creature_crossing(reversed_circle, fiend, Vector2i(2, 0), Vector2i(0, 0), {"movement_cost_feet": 10})
	_assert.call(bool(fiend_enter_rev.allowed), "Step33 MagicCircle: reversed circle allows Fiend to enter")
	var fiend_exit_walk := BarrierRules.evaluate_creature_crossing(reversed_circle, fiend, Vector2i(0, 0), Vector2i(2, 0), {"movement_cost_feet": 10})
	_assert.call(not bool(fiend_exit_walk.allowed) and str(fiend_exit_walk.reason) == "creature_type_trapped_inside" and int(fiend_exit_walk.spent_distance_feet) == 0, "Step33 MagicCircle: reversed circle traps Fiend inside against physical exit")
	var tp_fail := BarrierRules.evaluate_creature_crossing(reversed_circle, fiend, Vector2i(0, 0), Vector2i(3, 0), {"movement_mode": "teleport", "forced_save_roll": 10})
	_assert.call(not bool(tp_fail.allowed) and bool(tp_fail.save_required) and not bool(tp_fail.saved) and int(tp_fail.spent_distance_feet) == 0, "Step33 MagicCircle: reversed circle blocks Fiend teleport on failed CHA save")
	var tp_pass := BarrierRules.evaluate_creature_crossing(reversed_circle, fiend, Vector2i(0, 0), Vector2i(3, 0), {"movement_mode": "teleport", "forced_save_roll": 16})
	_assert.call(bool(tp_pass.allowed) and bool(tp_pass.save_required) and bool(tp_pass.saved), "Step33 MagicCircle: reversed circle allows Fiend teleport on succeeded CHA save")


static func _check_swallow_containment(_assert: Callable) -> void:
	var policy := {
		"capacity": 1,
		"max_size": "small",
		"requires_own_grapple": true,
		"replaces_grapple": true,
		"conditions_while_swallowed": ["blinded", "restrained"],
		"total_cover": true,
		"disabled_attacks_while_occupied": ["bite"],
		"internal_damage": {"formula": "2d4", "damage_type": "acid"},
		"disgorge_damage_threshold": 10,
		"disgorge_on_death": true,
		"exit_range_feet": 5,
		"exit_condition": "prone",
	}
	var frog := _make_creature("frog_1", "medium", "beast", 18, Vector2i(2, 2))
	var halfling := _make_creature("halfling_1", "small", "humanoid", 24, Vector2i(2, 3))
	var goblin := _make_creature("goblin_2", "small", "humanoid", 12, Vector2i(3, 2))
	var human := _make_creature("human_1", "medium", "humanoid", 30, Vector2i(2, 1))
	var state := CombatContainmentRules.create_swallow_state("swallow:frog_1", "frog_1", policy)

	# Refuses without own grapple and refuses Medium target.
	var no_grapple := CombatContainmentRules.attempt_swallow(state, frog, halfling, {})
	_assert.call(not bool(no_grapple.success) and str(no_grapple.reason) == "requires_own_grapple", "Step33 Swallow: refuses target not grappled by swallower")
	var too_big := CombatContainmentRules.attempt_swallow(state, frog, human, {"grappled_by_id": "frog_1"})
	_assert.call(not bool(too_big.success) and str(too_big.reason) == "target_too_large", "Step33 Swallow: refuses Medium target for Small-or-smaller swallow")

	# Succeeds on own grappled Small target: replaces grapple, applies Blinded/Restrained/Total Cover, disables Bite.
	halfling["conditions"]["grappled"] = -1
	halfling["grappled_by_id"] = "frog_1"
	var ok := CombatContainmentRules.attempt_swallow(state, frog, halfling, {"grappled_by_id": "frog_1"})
	_assert.call(bool(ok.success) and bool(ok.replaced_grapple) and not CombatAction.has_condition(halfling, "grappled"), "Step33 Swallow: replaces grapple on swallow")
	_assert.call(CombatAction.has_condition(halfling, "blinded") and CombatAction.has_condition(halfling, "restrained") and CombatContainmentRules.has_total_cover(state, "halfling_1"), "Step33 Swallow: applies Blinded, Restrained, and Total Cover")
	_assert.call(CombatContainmentRules.is_attack_disabled(state, "bite") and not CombatContainmentRules.is_attack_disabled(state, "slam"), "Step33 Swallow: disables Bite while occupied")

	# Refuses second occupant (capacity 1).
	var cap_res := CombatContainmentRules.attempt_swallow(state, frog, goblin, {"grappled_by_id": "frog_1"})
	_assert.call(not bool(cap_res.success) and str(cap_res.reason) == "at_capacity", "Step33 Swallow: enforces capacity 1")

	# Start-of-turn internal Acid damage.
	var acid := CombatContainmentRules.process_swallow_turn_start(state, halfling, {"forced_damage": 6})
	_assert.call(bool(acid.applied) and int(acid.damage) == 6 and str(acid.damage_type) == "acid" and int(halfling.current_hp) == 18, "Step33 Swallow: deals start-of-turn internal Acid damage")

	# Damage threshold triggers disgorge -> adjacent 5 ft hex Prone, clears Blinded/Restrained, re-enables Bite.
	var thresh := CombatContainmentRules.record_internal_damage_to_swallower(state, frog, 12)
	_assert.call(bool(thresh.triggered_disgorge), "Step33 Swallow: internal damage threshold triggers disgorge")
	var disgorge := CombatContainmentRules.disgorge_occupants(state, Vector2i(2, 2), {"halfling_1": halfling})
	_assert.call(disgorge.released.size() == 1 and HexUtils.get_distance(Vector2i(2, 2), disgorge.released[0].coord) == 1, "Step33 Swallow: disgorges occupant to adjacent 5 ft hex")
	_assert.call(CombatAction.has_condition(halfling, "prone") and not CombatAction.has_condition(halfling, "blinded") and not CombatAction.has_condition(halfling, "restrained") and not CombatContainmentRules.is_attack_disabled(state, "bite"), "Step33 Swallow: disgorged occupant is Prone without Blinded/Restrained and Bite re-enabled")

	# Death disgorge + blocked exit deferred release check.
	CombatContainmentRules.attempt_swallow(state, frog, goblin, {"grappled_by_id": "frog_1"})
	var all_neighbors := HexUtils.get_neighbors(Vector2i(2, 2))
	var blocked_death := CombatContainmentRules.on_swallower_death(state, Vector2i(2, 2), {"goblin_2": goblin}, {"blocked_coords": all_neighbors})
	_assert.call(bool(blocked_death.deferred) and bool(state.release_pending) and int(blocked_death.remaining_count) == 1, "Step33 Swallow: blocked corpse exit defers release safely without losing occupant")
	var open_death := CombatContainmentRules.on_swallower_death(state, Vector2i(2, 2), {"goblin_2": goblin}, {})
	_assert.call(not bool(open_death.deferred) and open_death.released.size() == 1 and CombatAction.has_condition(goblin, "prone"), "Step33 Swallow: corpse disgorges occupant to 5 ft hex Prone once space is open")


static func _check_extradimensional_space(_assert: Callable) -> void:
	var policy := {
		"capacity": 8,
		"max_size": "medium",
		"has_rope_toggle": true,
		"rope_pulled_up_default": false,
		"window_barrier": {
			"mode": "window",
			"blocks_all_spells": true,
			"blocks_attacks_across": true,
			"blocks_line_of_sight_across": true,
		},
		"exit_range_feet": 5,
	}
	var space := CombatContainmentRules.create_space_state("space_1", "wiz_1", Vector2i(4, 4), policy)
	for i in range(8):
		var m := _make_creature("ally_%d" % i, "medium")
		var adm := CombatContainmentRules.admit_to_space(space, m)
		_assert.call(bool(adm.success), "Step33 RopeTrick: admits Medium creature %d/8" % (i + 1))
	var ninth := CombatContainmentRules.admit_to_space(space, _make_creature("ally_9", "medium"))
	_assert.call(not bool(ninth.success) and str(ninth.reason) == "at_capacity", "Step33 RopeTrick: refuses 9th creature over 8-creature cap")

	# Rope pull-up toggle & size check on a fresh space.
	var space2 := CombatContainmentRules.create_space_state("space_2", "wiz_1", Vector2i(4, 4), policy)
	var ogre := CombatContainmentRules.admit_to_space(space2, _make_creature("ogre_1", "large"))
	_assert.call(not bool(ogre.success) and str(ogre.reason) == "creature_too_large", "Step33 RopeTrick: refuses Large creature")
	CombatContainmentRules.set_rope_pulled_up(space2, true)
	var pulled := CombatContainmentRules.admit_to_space(space2, _make_creature("rogue_1", "medium"))
	_assert.call(not bool(pulled.success) and str(pulled.reason) == "rope_pulled_up", "Step33 RopeTrick: pulled-up rope prevents outside entry")
	CombatContainmentRules.set_rope_pulled_up(space2, false)
	var dropped := CombatContainmentRules.admit_to_space(space2, _make_creature("rogue_1", "medium"))
	_assert.call(bool(dropped.success), "Step33 RopeTrick: dropping rope re-enables entry")

	# Window barrier blocks attacks, spells, and LOS across boundary, allows same-side.
	var atk_across := CombatContainmentRules.evaluate_window_crossing(space2, "attack", {"kind": "arrow"}, false, true)
	var spell_across := CombatContainmentRules.evaluate_window_crossing(space2, "spell", {"level": 5}, true, false)
	var los_across := CombatContainmentRules.evaluate_window_crossing(space2, "los", {}, false, true)
	var spell_inside := CombatContainmentRules.evaluate_window_crossing(space2, "spell", {"level": 2}, true, true)
	_assert.call(not bool(atk_across.allowed) and not bool(spell_across.allowed) and not bool(los_across.clear), "Step33 RopeTrick: window blocks attacks, spells, and LOS across boundary")
	_assert.call(bool(spell_inside.allowed), "Step33 RopeTrick: allows spells cast entirely inside space")

	# Safe release on end.
	var ended := CombatContainmentRules.end_space(space2, {})
	_assert.call(not bool(space2.active) and ended.released.size() == 1 and int(ended.remaining_count) == 0, "Step33 RopeTrick: safely releases occupants when space ends")


static func _check_following_cargo(_assert: Callable) -> void:
	var policy := {
		"max_weight_lb": 500.0,
		"follow_distance_feet": 20,
		"max_range_feet": 100,
		"max_elevation_gap_feet": 10,
		"hover_height_feet": 3,
		"drop_cargo_on_end": true,
	}
	var disk := CombatContainmentRules.create_cargo_state("disk_1", "wiz_1", Vector2i(0, 0), policy, 0)
	var chest := CombatContainmentRules.load_cargo_item(disk, {"id": "chest_1", "weight_lb": 350.0})
	var crate := CombatContainmentRules.load_cargo_item(disk, {"id": "crate_1", "weight_lb": 150.0})
	var over := CombatContainmentRules.load_cargo_item(disk, {"id": "anvil_1", "weight_lb": 10.0})
	var unknown := CombatContainmentRules.load_cargo_item(disk, {"id": "mystery_box"})
	_assert.call(bool(chest.success) and bool(crate.success) and is_equal_approx(float(disk.current_weight_lb), 500.0), "Step33 FloatingDisk: loads up to exact 500 lb capacity")
	_assert.call(not bool(over.success) and str(over.reason) == "exceeds_weight_capacity", "Step33 FloatingDisk: refuses overweight item without mutating cargo")
	_assert.call(not bool(unknown.success) and str(unknown.reason) == "unknown_weight", "Step33 FloatingDisk: refuses unknown weight")

	# Stationary within 20 ft; follows when > 20 ft away.
	var stay := CombatContainmentRules.update_follow_position(disk, Vector2i(4, 0), 0)
	_assert.call(bool(stay.active) and not bool(stay.moved) and disk.coord == Vector2i(0, 0), "Step33 FloatingDisk: remains stationary within 20 ft")
	var follow := CombatContainmentRules.update_follow_position(disk, Vector2i(8, 0), 0)
	_assert.call(bool(follow.active) and bool(follow.moved) and HexUtils.get_distance(disk.coord, Vector2i(8, 0)) * 5 <= 20, "Step33 FloatingDisk: follows caster to stay within 20 ft")

	# Elevation gap > 10 ft causes disk to lag behind.
	var gap_res := CombatContainmentRules.update_follow_position(disk, Vector2i(14, 0), 0, {"gaps_by_coord": {Vector2i(6, 0): 15}})
	_assert.call(bool(gap_res.active) and bool(gap_res.blocked_by_gap) and bool(gap_res.lagging), "Step33 FloatingDisk: lags when blocked by >10 ft gap")

	# Caster moving >100 ft away ends disk and drops exact cargo cleanly (no duplicates).
	var too_far := CombatContainmentRules.update_follow_position(disk, Vector2i(30, 0), 0)
	_assert.call(not bool(too_far.active) and bool(too_far.ended) and str(too_far.reason) == "exceeded_max_range", "Step33 FloatingDisk: ends when caster moves >100 ft away")
	_assert.call(too_far.dropped_items.size() == 2 and disk.cargo.is_empty(), "Step33 FloatingDisk: drops exact 2 cargo items cleanly on end with zero duplicates")


static func _check_neutral_renamed_fixtures(_assert: Callable) -> void:
	# Neutral renamed barrier fixture (proves zero spell-ID dependence).
	var neutral_barrier_policy := {
		"mode": "encapsulation",
		"snapshot_initial_occupants": true,
		"block_excluded_creatures": true,
		"blocks_spells_up_to_level": 2,
		"end_on_caster_leave": true,
	}
	var ward := BarrierRules.create_barrier("crystalline_ward_v9", "arcanist_9", neutral_barrier_policy, [Vector2i(0, 0)], {
		"initial_creatures": [_make_creature("arcanist_9", "medium", "humanoid", 25, Vector2i(0, 0))],
	})
	var blocked_spell := BarrierRules.evaluate_spell_crossing(ward, {"id": "spark_bolt_v9", "level": 2}, Vector2i(2, 0), Vector2i(0, 0), 2)
	var passed_spell := BarrierRules.evaluate_spell_crossing(ward, {"id": "lance_v9", "level": 3}, Vector2i(2, 0), Vector2i(0, 0), 3)
	_assert.call(not bool(blocked_spell.allowed) and bool(passed_spell.allowed), "Step33 ADR-0018: neutral renamed barrier fixture enforces level-2 cutoff without spell IDs")

	# Neutral renamed containment fixtures (proves zero monster/spell ID dependence).
	var amber_pod := CombatContainmentRules.create_swallow_state("amber_pod_swallow_v9", "ooze_v9", {
		"capacity": 1,
		"max_size": "tiny",
		"requires_own_grapple": true,
		"replaces_grapple": true,
		"conditions_while_swallowed": ["restrained"],
		"total_cover": true,
		"disabled_attacks_while_occupied": ["pseudopod"],
		"internal_damage": {"formula": "1d4", "damage_type": "acid"},
		"disgorge_on_death": true,
		"exit_range_feet": 5,
		"exit_condition": "prone",
	})
	var sprite := _make_creature("wisp_v9", "tiny", "fey", 10, Vector2i(0, 0))
	var pod_ok := CombatContainmentRules.attempt_swallow(amber_pod, "ooze_v9", sprite, {"grappled_by_id": "ooze_v9"})
	_assert.call(bool(pod_ok.success) and CombatContainmentRules.is_attack_disabled(amber_pod, "pseudopod"), "Step33 ADR-0018: neutral renamed swallow fixture works without monster IDs")

	var tethered_sled := CombatContainmentRules.create_cargo_state("tethered_sled_v9", "arcanist_9", Vector2i(0, 0), {
		"max_weight_lb": 200.0,
		"follow_distance_feet": 15,
		"max_range_feet": 60,
		"max_elevation_gap_feet": 5,
		"drop_cargo_on_end": true,
	})
	var sled_load := CombatContainmentRules.load_cargo_item(tethered_sled, {"id": "ore_sack_v9", "weight_lb": 120.0})
	var sled_end := CombatContainmentRules.update_follow_position(tethered_sled, Vector2i(15, 0), 0)
	_assert.call(bool(sled_load.success) and bool(sled_end.ended) and sled_end.dropped_items.size() == 1, "Step33 ADR-0018: neutral renamed cargo fixture works without spell IDs")

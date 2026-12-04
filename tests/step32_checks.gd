## Step 32 verification checks: CXM-64 — Five-mile travel stages, terrain caps,
## road bonuses, slowest-member adjustment, mounts/Phantom Steed/Floating Disk,
## forced march, marching order, once-per-stage activities, and mid-stage
## interruption settlement.
class_name Step32Checks
extends RefCounted

const BASE_SCORES := {"STR": 12, "DEX": 12, "CON": 12, "INT": 12, "WIS": 14, "CHA": 10}


static func _make_char(cname: String, cid: String, race_id: String = "human", class_id: String = "fighter", score_overrides: Dictionary = {}) -> Character:
	var c := Character.new()
	var scores := BASE_SCORES.duplicate()
	for k in score_overrides:
		scores[k] = score_overrides[k]
	var s := AbilityScores.new()
	s.from_dict(scores)
	var choices := ClassProgression.default_creation_choices(class_id, race_id)
	c.initialize(cname, race_id, class_id, s, "equipment", choices)
	c.character_id = cid
	return c


static func run(_assert: Callable) -> void:
	_check_paces_and_elapsed_time(_assert)
	_check_terrain_aliases_caps_and_roads(_assert)
	_check_slowest_member_and_blocked_travel(_assert)
	_check_mounts_special_speeds_and_forced_march(_assert)
	_check_marching_order(_assert)
	_check_once_per_stage_activities(_assert)
	_check_mid_stage_interruption_and_clock(_assert)


static func _check_paces_and_elapsed_time(_assert: Callable) -> void:
	var fast := TravelRules.calculate_stage({"distance_miles": 5.0, "pace": "fast", "terrain": "grassland"})
	_assert.call(
		bool(fast.get("valid", false))
		and int(fast.get("elapsed_seconds", 0)) == 4500
		and is_equal_approx(float(fast.get("effective_mph", 0.0)), 4.0)
		and is_equal_approx(float(fast.get("miles_per_day", 0.0)), 30.0)
		and int(fast.get("passive_perception_modifier", 0)) == -5
		and bool(fast.get("perception_disadvantage", false))
		and not bool(fast.get("stealth_allowed", true)),
		"Step32: Fast pace 5mi = 4500s (4 mph, 30 mi/day, -5 Passive Perception, Perception Disadvantage, no Stealth)"
	)

	var normal := TravelRules.calculate_stage({"distance_miles": 5.0, "pace": "normal", "terrain": "grassland"})
	_assert.call(
		bool(normal.get("valid", false))
		and int(normal.get("elapsed_seconds", 0)) == 6000
		and is_equal_approx(float(normal.get("effective_mph", 0.0)), 3.0)
		and is_equal_approx(float(normal.get("miles_per_day", 0.0)), 24.0)
		and int(normal.get("passive_perception_modifier", -1)) == 0
		and not bool(normal.get("perception_disadvantage", true))
		and not bool(normal.get("stealth_allowed", true)),
		"Step32: Normal pace 5mi = 6000s (3 mph, 24 mi/day)"
	)

	var slow := TravelRules.calculate_stage({"distance_miles": 5.0, "pace": "slow", "terrain": "grassland"})
	_assert.call(
		bool(slow.get("valid", false))
		and int(slow.get("elapsed_seconds", 0)) == 9000
		and is_equal_approx(float(slow.get("effective_mph", 0.0)), 2.0)
		and is_equal_approx(float(slow.get("miles_per_day", 0.0)), 18.0)
		and bool(slow.get("stealth_allowed", false)),
		"Step32: Slow pace 5mi = 9000s (2 mph, 18 mi/day, Stealth allowed)"
	)

	var bad_pace := TravelRules.calculate_stage({"distance_miles": 5.0, "pace": "ludicrous", "terrain": "grassland"})
	_assert.call(not bool(bad_pace.get("valid", true)), "Step32: unsupported pace is refused")
	_assert.call(TravelRules.stage_elapsed_seconds(5.0, "normal", "plains") == 6000, "Step32: stage_elapsed_seconds helper returns exact seconds")


static func _check_terrain_aliases_caps_and_roads(_assert: Callable) -> void:
	_assert.call(TravelRules.normalize_terrain("plains") == "grassland", "Step32: plains aliases to grassland")
	_assert.call(TravelRules.normalize_terrain("town") == "urban", "Step32: town aliases to urban")
	_assert.call(TravelRules.normalize_terrain("dungeon") == "underdark", "Step32: dungeon aliases to underdark")
	_assert.call(TravelRules.normalize_terrain("dungeon_entrance") == "underdark", "Step32: dungeon_entrance aliases to underdark")
	for canonical in ["forest", "hills", "mountain", "swamp", "desert", "arctic", "coastal"]:
		_assert.call(TravelRules.normalize_terrain(canonical) == canonical, "Step32: canonical terrain '%s' preserved" % canonical)

	# Swamp and mountain cap Fast down to Slow (9000s for 5 mi).
	var swamp_fast := TravelRules.calculate_stage({"distance_miles": 5.0, "pace": "fast", "terrain": "swamp"})
	_assert.call(
		str(swamp_fast.get("effective_pace", "")) == "slow"
		and bool(swamp_fast.get("pace_capped_by_terrain", false))
		and int(swamp_fast.get("elapsed_seconds", 0)) == 9000,
		"Step32: off-road swamp caps Fast pace to Slow (9000s)"
	)
	var mtn_normal := TravelRules.calculate_stage({"distance_miles": 5.0, "pace": "normal", "terrain": "mountain"})
	_assert.call(
		str(mtn_normal.get("effective_pace", "")) == "slow"
		and int(mtn_normal.get("elapsed_seconds", 0)) == 9000,
		"Step32: off-road mountain caps Normal pace to Slow (9000s)"
	)

	# Forest caps Fast down to Normal (6000s).
	var forest_fast := TravelRules.calculate_stage({"distance_miles": 5.0, "pace": "fast", "terrain": "forest"})
	_assert.call(
		str(forest_fast.get("effective_pace", "")) == "normal"
		and bool(forest_fast.get("pace_capped_by_terrain", false))
		and int(forest_fast.get("elapsed_seconds", 0)) == 6000,
		"Step32: off-road forest caps Fast pace to Normal (6000s)"
	)

	# Road restores Fast pace even through swamp or mountain.
	var swamp_road := TravelRules.calculate_stage({"distance_miles": 5.0, "pace": "fast", "terrain": "swamp", "on_road": true})
	_assert.call(
		str(swamp_road.get("effective_pace", "")) == "fast"
		and not bool(swamp_road.get("pace_capped_by_terrain", true))
		and bool(swamp_road.get("on_road", false))
		and int(swamp_road.get("elapsed_seconds", 0)) == 4500,
		"Step32: road restores Fast pace (4500s) through swamp"
	)
	var road_tile := TravelRules.calculate_stage({"distance_miles": 5.0, "pace": "fast", "terrain": "road"})
	_assert.call(
		str(road_tile.get("terrain", "")) == "grassland"
		and bool(road_tile.get("on_road", false))
		and int(road_tile.get("elapsed_seconds", 0)) == 4500,
		"Step32: road terrain resolves to on-road grassland at Fast pace"
	)


static func _check_slowest_member_and_blocked_travel(_assert: Callable) -> void:
	var fast_member := _make_char("Stride", "c_fast", "human", "fighter")
	var slow_member := _make_char("Stout", "c_slow", "human", "fighter")
	slow_member.speed = 5 # 25 ft walking speed
	var calc := TravelRules.calculate_stage({"distance_miles": 5.0, "pace": "normal", "terrain": "plains", "party": [fast_member, slow_member]})
	_assert.call(
		bool(calc.get("valid", false))
		and bool(calc.get("slowed_by_member", false))
		and int(calc.get("party_speed_feet", 0)) == 25
		and str(calc.get("slowest_actor_id", "")) == "c_slow"
		and is_equal_approx(float(calc.get("effective_mph", 0.0)), 2.5)
		and int(calc.get("elapsed_seconds", 0)) == 7200,
		"Step32: slowest 25ft member scales Normal 3 mph -> 2.5 mph (7200s for 5 mi)"
	)

	var immobilized := _make_char("Rooted", "c_zero", "human", "fighter")
	immobilized.speed = 0
	var blocked := TravelRules.calculate_stage({"distance_miles": 5.0, "pace": "normal", "terrain": "plains", "party": [fast_member, immobilized]})
	_assert.call(not bool(blocked.get("valid", true)), "Step32: 0ft party member blocks overland travel")


static func _check_mounts_special_speeds_and_forced_march(_assert: Callable) -> void:
	var rider := _make_char("Rider", "c_rider", "human", "wizard", {"CON": 10})
	var party := [rider]
	var state := TravelRules.create_state(party, "normal")

	# Phantom Steed: 10 mph normal -> 1800s for 5 miles; expires after 3600s (two 5-mile stages).
	var ps := TravelRules.activate_special_speed(state, "phantom_steed")
	_assert.call(bool(ps.get("success", false)), "Step32: Phantom Steed activates")
	var s1 := TravelRules.begin_stage(state, {"distance_miles": 5.0, "pace": "normal", "terrain": "plains", "party": party})
	_assert.call(bool(s1.get("success", false)) and int(s1["stage"]["elapsed_seconds"]) == 1800, "Step32: Phantom Steed 5mi normal = 1800s (10 mph)")
	var r1 := TravelRules.complete_stage(state, party, false)
	_assert.call(int(r1.get("settled_seconds", 0)) == 1800 and int(state["special_speeds"]["phantom_steed"]["remaining_seconds"]) == 1800, "Step32: Phantom Steed tracks 1800s remaining after first stage")

	# Activate Floating Disk alongside Phantom Steed -> caps speed back down to 3 mph (6000s for 5 mi) and expires both after 1h.
	TravelRules.activate_special_speed(state, "floating_disk")
	var s2 := TravelRules.begin_stage(state, {"distance_miles": 5.0, "pace": "normal", "terrain": "plains", "party": party})
	_assert.call(
		bool(s2.get("success", false))
		and bool(s2["stage"].get("capped_by_floating_disk", false))
		and is_equal_approx(float(s2["stage"].get("effective_mph", 0.0)), 3.0)
		and int(s2["stage"]["elapsed_seconds"]) == 6000,
		"Step32: Floating Disk caps Phantom Steed down to 3 mph (6000s)"
	)
	var r2 := TravelRules.complete_stage(state, party, false)
	var expired_ids: Array[String] = []
	for ev in r2.get("special_speed_events", []):
		if str(ev.get("type", "")) == "special_speed_expired":
			expired_ids.append(str(ev.get("id", "")))
	_assert.call("phantom_steed" in expired_ids and "floating_disk" in expired_ids, "Step32: Phantom Steed and Floating Disk expire after cumulative 1-hour limit")

	# Riding Horse: 8 mph Fast gallop for 1 hour (3600s), then falls back to 4 mph.
	var mount_state := TravelRules.create_state(party, "fast")
	TravelRules.activate_special_speed(mount_state, "riding_horse")
	var m1 := TravelRules.begin_stage(mount_state, {"distance_miles": 8.0, "pace": "fast", "terrain": "plains", "party": party})
	_assert.call(bool(m1.get("success", false)) and bool(m1["stage"].get("mount_gallop_used", false)) and int(m1["stage"]["elapsed_seconds"]) == 3600, "Step32: Riding Horse Fast gallop covers 8mi in 3600s (8 mph)")
	var mr1 := TravelRules.complete_stage(mount_state, party, false)
	_assert.call(bool(mount_state["special_speeds"]["riding_horse"].get("gallop_exhausted", false)) and not mr1.get("special_speed_events", []).is_empty(), "Step32: Riding Horse gallop exhausts after 1 hour")
	var m2 := TravelRules.begin_stage(mount_state, {"distance_miles": 5.0, "pace": "fast", "terrain": "plains", "party": party})
	_assert.call(bool(m2.get("success", false)) and bool(m2["stage"].get("mount_gallop_exhausted", false)) and int(m2["stage"]["elapsed_seconds"]) == 4500, "Step32: exhausted mount falls back to 4 mph Fast pace (4500s for 5 mi)")
	TravelRules.complete_stage(mount_state, party, false)

	# Forced march past 8 hours (28,800s): 9th hour DC 11 fail -> Exhaustion 1; 10th hour DC 12 pass -> stays 1; no duplicate check on partial hour.
	var march_state := TravelRules.create_state(party, "normal")
	rider.exhaustion_level = 0
	var fm0 := TravelRules.settle_forced_march(march_state, party, 28800, {"c_rider": false})
	_assert.call(fm0.is_empty() and rider.exhaustion_level == 0, "Step32: 8 hours of travel triggers zero Forced March checks")
	var fm1 := TravelRules.settle_forced_march(march_state, party, 3600, {"c_rider": false})
	_assert.call(fm1.size() == 1 and int(fm1[0]["dc"]) == 11 and rider.exhaustion_level == 1, "Step32: 9th hour triggers DC 11 Forced March save and applies Exhaustion on failure")
	var fm_partial := TravelRules.settle_forced_march(march_state, party, 1800, {"c_rider": false})
	_assert.call(fm_partial.is_empty() and rider.exhaustion_level == 1, "Step32: partial 9.5h travel does not re-trigger hour 9 Forced March")
	var fm2 := TravelRules.settle_forced_march(march_state, party, 1800, {"c_rider": true})
	_assert.call(fm2.size() == 1 and int(fm2[0]["dc"]) == 12 and rider.exhaustion_level == 1, "Step32: 10th hour triggers DC 12 Forced March save and keeps Exhaustion unchanged on success")
	TravelRules.reset_daily_travel(march_state)
	_assert.call(int(march_state.get("travel_seconds_today", -1)) == 0 and int(march_state.get("forced_march_hours_checked", -1)) == 0, "Step32: reset_daily_travel clears daily travel clock and Forced March counter")


static func _check_marching_order(_assert: Callable) -> void:
	var a := _make_char("Aldric", "p1")
	var b := _make_char("Mira", "p2")
	var c := _make_char("Rowan", "p3")
	var d := _make_char("Vex", "p4")
	var party := [a, b, c, d]
	var state := TravelRules.create_state(party)
	var def_order: Dictionary = state["marching_order"]
	_assert.call(def_order["front"] == ["p1"] and def_order["middle"] == ["p2", "p3"] and def_order["rear"] == ["p4"], "Step32: default marching order assigns front/middle/rear for 4-character party")

	var valid := TravelRules.set_marching_order(state, {"front": ["p1", "p2"], "middle": ["p3"], "rear": ["p4"]}, party)
	_assert.call(bool(valid.get("valid", false)) and state["marching_order"]["front"] == ["p1", "p2"], "Step32: valid custom marching order persists")

	var dup := TravelRules.set_marching_order(state, {"front": ["p1", "p1"], "middle": ["p2", "p3"], "rear": ["p4"]}, party)
	_assert.call(not bool(dup.get("valid", true)), "Step32: duplicate actor in marching order refused")

	var missing := TravelRules.set_marching_order(state, {"front": ["p1"], "middle": ["p2"], "rear": ["p3"]}, party)
	_assert.call(not bool(missing.get("valid", true)), "Step32: missing active party member in marching order refused")

	var outsider := TravelRules.set_marching_order(state, {"front": ["p1"], "middle": ["p2", "p3"], "rear": ["ghost"]}, party)
	_assert.call(not bool(outsider.get("valid", true)), "Step32: non-party actor in marching order refused")

	# Sync removes departed member p4 and keeps p1/p2/p3 in their ranks.
	var synced := TravelRules.sync_marching_order(state, [a, b, c])
	_assert.call(synced["front"] == ["p1", "p2"] and synced["middle"] == ["p3"] and synced["rear"].is_empty(), "Step32: sync_marching_order drops inactive members while preserving existing ranks")


static func _check_once_per_stage_activities(_assert: Callable) -> void:
	var ranger := _make_char("Ranger", "c_ranger", "human", "ranger", {"WIS": 16}) # +3 WIS
	var scout := _make_char("Scout", "c_scout", "human", "rogue", {"WIS": 12}) # +1 WIS
	var weak_wis := _make_char("Fumble", "c_weak", "human", "fighter", {"WIS": 6}) # -2 WIS
	var party := [ranger, scout, weak_wis]
	var state := TravelRules.create_state(party, "fast")

	# Begin a 5-mile plains stage at Fast pace.
	var started := TravelRules.begin_stage(state, {"distance_miles": 5.0, "pace": "fast", "terrain": "plains", "party": party})
	_assert.call(bool(started.get("success", false)), "Step32: stage begins cleanly for travel activities")

	# Forage food: 1d6 + WIS (+3), roll 4 -> 7 pounds.
	var forage_res := TravelRules.settle_activity(state, ranger, "forage", {"resource": "food", "roll_override": 15, "yield_roll": 4})
	_assert.call(
		bool(forage_res.get("success", false))
		and bool(forage_res.get("check_success", false))
		and str(forage_res.get("resource", "")) == "food"
		and str(forage_res.get("unit", "")) == "pounds"
		and int(forage_res.get("yield_amount", 0)) == 7,
		"Step32: Forage success yields 1d6 + WIS (4 + 3 = 7) pounds of food"
	)

	# Duplicate activity on same stage refused; same actor second activity refused.
	var dup_forage := TravelRules.settle_activity(state, scout, "forage", {"roll_override": 15})
	_assert.call(not bool(dup_forage.get("success", true)), "Step32: duplicate Forage on same stage refused")
	var dup_actor := TravelRules.settle_activity(state, ranger, "navigate", {"roll_override": 15})
	_assert.call(not bool(dup_actor.get("success", true)), "Step32: same actor cannot settle a second activity on the same stage")

	# Search / Watch at Fast pace applies -5 Passive Perception and Disadvantage (min of 18, 4 -> 4).
	var expected_passive := 10 + scout.get_skill_check_modifier("Perception", "WIS") - 5
	var watch_res := TravelRules.settle_activity(state, scout, "watch", {"dc": 12, "roll_override": 18, "roll_override_second": 4})
	_assert.call(
		bool(watch_res.get("success", false))
		and int(watch_res.get("passive_perception", -99)) == expected_passive
		and bool(watch_res.get("perception_disadvantage", false))
		and int(watch_res["check"].get("roll", 0)) == 4,
		"Step32: Fast pace Search/Watch applies -5 Passive Perception and Disadvantage on Perception"
	)

	# Navigate failure marks party lost.
	var nav_fail := TravelRules.settle_activity(state, weak_wis, "navigate", {"dc": 15, "roll_override": 2})
	_assert.call(
		bool(nav_fail.get("success", false))
		and not bool(nav_fail.get("check_success", true))
		and bool(nav_fail.get("lost", false))
		and bool(state["active_stage"].get("lost", false)),
		"Step32: failed Navigate marks travel stage lost"
	)

	# Stealth refused at Fast pace.
	var stealth_fast := TravelRules.settle_activity(state, scout, "stealth", {"roll_override": 15})
	_assert.call(not bool(stealth_fast.get("success", true)), "Step32: Stealth activity refused at Fast pace")
	TravelRules.complete_stage(state, party, false)

	# Forage minimum 1 clamp with negative WIS (-2) + roll 1 -> 1 gallon of water; Road navigate auto-succeeds; Slow allows Stealth.
	var state2 := TravelRules.create_state(party, "slow")
	TravelRules.begin_stage(state2, {"distance_miles": 5.0, "pace": "slow", "terrain": "forest", "on_road": true, "party": party})
	var water_min := TravelRules.settle_activity(state2, weak_wis, "forage", {"resource": "water", "roll_override": 18, "yield_roll": 1})
	_assert.call(
		bool(water_min.get("success", false))
		and bool(water_min.get("check_success", false))
		and str(water_min.get("resource", "")) == "water"
		and str(water_min.get("unit", "")) == "gallons"
		and int(water_min.get("yield_amount", 0)) == 1,
		"Step32: Forage water yield clamps to minimum 1 gallon when 1d6 + WIS <= 0"
	)
	var nav_road := TravelRules.settle_activity(state2, ranger, "navigate")
	_assert.call(bool(nav_road.get("success", false)) and bool(nav_road.get("auto_success", false)) and not bool(nav_road.get("lost", true)), "Step32: Navigate on a road auto-succeeds")
	var stealth_slow := TravelRules.settle_activity(state2, scout, "stealth", {"dc": 10, "roll_override": 14})
	_assert.call(bool(stealth_slow.get("success", false)) and bool(stealth_slow.get("check_success", false)), "Step32: Stealth activity succeeds at Slow pace")
	TravelRules.complete_stage(state2, party, false)


static func _check_mid_stage_interruption_and_clock(_assert: Callable) -> void:
	var traveler := _make_char("Traveler", "c_trav", "human", "fighter")
	var party := [traveler]
	var state := TravelRules.create_state(party, "normal")
	TravelRules.activate_special_speed(state, "phantom_steed")
	var clock_before := GameManager.campaign_elapsed_seconds

	# 5-mile stage on Phantom Steed at Normal pace = 1800s (10 mph). Interrupt at 2.0 miles -> exact 720s settled!
	var started := TravelRules.begin_stage(state, {"distance_miles": 5.0, "pace": "normal", "terrain": "plains", "party": party})
	_assert.call(bool(started.get("success", false)) and int(started["stage"]["planned_seconds"]) == 1800, "Step32: interruption test stage planned for 1800s")

	var interrupted := TravelRules.interrupt_stage(state, {"elapsed_miles": 2.0, "reason": "ambush"}, party, true)
	_assert.call(
		bool(interrupted.get("success", false))
		and str(interrupted.get("status", "")) == "interrupted"
		and is_equal_approx(float(interrupted.get("settled_miles", 0.0)), 2.0)
		and int(interrupted.get("settled_seconds", 0)) == 720
		and is_equal_approx(float(interrupted.get("remaining_miles", 0.0)), 3.0)
		and int(interrupted.get("remaining_seconds", 0)) == 1080
		and GameManager.campaign_elapsed_seconds == clock_before + 720
		and int(state["special_speeds"]["phantom_steed"]["remaining_seconds"]) == 2880,
		"Step32: mid-stage interruption settles only actual 2.0mi / 720s to campaign clock and mount timer"
	)

	# Post-interruption guards: cannot settle activity, interrupt again, or complete the same stage.
	var late_act := TravelRules.settle_activity(state, traveler, "forage", {"roll_override": 18})
	_assert.call(not bool(late_act.get("success", true)), "Step32: activity settlement refused on interrupted stage")
	var dup_int := TravelRules.interrupt_stage(state, {"elapsed_miles": 1.0}, party, true)
	_assert.call(not bool(dup_int.get("success", true)) and GameManager.campaign_elapsed_seconds == clock_before + 720, "Step32: duplicate interruption refused without double-advancing clock")
	var dup_comp := TravelRules.complete_stage(state, party, true)
	_assert.call(not bool(dup_comp.get("success", true)) and GameManager.campaign_elapsed_seconds == clock_before + 720, "Step32: completing an interrupted stage refused without double-advancing clock")

	GameManager.campaign_elapsed_seconds = clock_before

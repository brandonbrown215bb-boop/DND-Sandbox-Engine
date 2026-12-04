## Five-mile overland travel stages, terrain caps, mounts, marching order, and
## once-per-stage travel activities (D&D 2024 SRD 5.2.1, CXM-64).
class_name TravelRules
extends RefCounted

const DEFAULT_STAGE_MILES := 5.0
const STANDARD_WALK_SPEED_FEET := 30.0
const SECONDS_PER_HOUR := 3600
const DAILY_SAFE_TRAVEL_SECONDS := 28800 # 8 hours before Forced March checks.
const PHANTOM_STEED_DURATION_SECONDS := 3600
const FLOATING_DISK_DURATION_SECONDS := 3600
const MOUNT_GALLOP_LIMIT_SECONDS := 3600
const MARCHING_RANKS: Array[String] = ["front", "middle", "rear"]

## Approved Crown terrain aliases -> canonical SRD 2024 terrain names.
const TERRAIN_ALIASES := {
	"plains": "grassland",
	"town": "urban",
	"dungeon": "underdark",
	"dungeon_entrance": "underdark",
	"road": "grassland",
}

const CANONICAL_TERRAINS: Array[String] = [
	"grassland",
	"urban",
	"underdark",
	"forest",
	"hills",
	"mountain",
	"swamp",
	"desert",
	"arctic",
	"coastal",
]

const PACES := {
	"fast": {
		"id": "fast",
		"mph": 4.0,
		"miles_per_day": 30.0,
		"feet_per_minute": 400,
		"passive_perception_modifier": -5,
		"perception_disadvantage": true,
		"stealth_allowed": false,
		"rank": 2,
	},
	"normal": {
		"id": "normal",
		"mph": 3.0,
		"miles_per_day": 24.0,
		"feet_per_minute": 300,
		"passive_perception_modifier": 0,
		"perception_disadvantage": false,
		"stealth_allowed": false,
		"rank": 1,
	},
	"slow": {
		"id": "slow",
		"mph": 2.0,
		"miles_per_day": 18.0,
		"feet_per_minute": 200,
		"passive_perception_modifier": 0,
		"perception_disadvantage": false,
		"stealth_allowed": true,
		"rank": 0,
	},
}

## Canonical terrain pace caps and default Survival DCs (SRD 5.2.1).
const TERRAIN_RULES := {
	"grassland": {"max_pace": "fast", "difficult": false, "forage_dc": 10, "navigate_dc": 5},
	"urban": {"max_pace": "fast", "difficult": false, "forage_dc": 15, "navigate_dc": 5},
	"coastal": {"max_pace": "fast", "difficult": false, "forage_dc": 10, "navigate_dc": 5},
	"forest": {"max_pace": "normal", "difficult": false, "forage_dc": 10, "navigate_dc": 15},
	"hills": {"max_pace": "normal", "difficult": false, "forage_dc": 15, "navigate_dc": 10},
	"desert": {"max_pace": "normal", "difficult": false, "forage_dc": 20, "navigate_dc": 10},
	"underdark": {"max_pace": "normal", "difficult": false, "forage_dc": 20, "navigate_dc": 15},
	"swamp": {"max_pace": "slow", "difficult": true, "forage_dc": 15, "navigate_dc": 15},
	"mountain": {"max_pace": "slow", "difficult": true, "forage_dc": 20, "navigate_dc": 15},
	"arctic": {"max_pace": "slow", "difficult": true, "forage_dc": 20, "navigate_dc": 15},
}

## Special travel speeds, mounts, and cargo followers.
const SPECIAL_SPEED_PROFILES := {
	"phantom_steed": {
		"id": "phantom_steed",
		"speed_feet": 100,
		"mph_by_pace": {"slow": 7.0, "normal": 10.0, "fast": 13.0},
		"duration_seconds": PHANTOM_STEED_DURATION_SECONDS,
		"is_mount": true,
		"is_cargo_cap": false,
	},
	"floating_disk": {
		"id": "floating_disk",
		"speed_feet": 30,
		"max_mph_by_pace": {"slow": 2.0, "normal": 3.0, "fast": 4.0},
		"duration_seconds": FLOATING_DISK_DURATION_SECONDS,
		"max_load_lb": 500,
		"is_mount": false,
		"is_cargo_cap": true,
	},
	"riding_horse": {
		"id": "riding_horse",
		"speed_feet": 60,
		"mph_by_pace": {"slow": 2.0, "normal": 3.0, "fast": 8.0},
		"gallop_limit_seconds": MOUNT_GALLOP_LIMIT_SECONDS,
		"is_mount": true,
		"is_cargo_cap": false,
	},
	"warhorse": {
		"id": "warhorse",
		"speed_feet": 60,
		"mph_by_pace": {"slow": 2.0, "normal": 3.0, "fast": 8.0},
		"gallop_limit_seconds": MOUNT_GALLOP_LIMIT_SECONDS,
		"is_mount": true,
		"is_cargo_cap": false,
	},
	"pony": {
		"id": "pony",
		"speed_feet": 40,
		"mph_by_pace": {"slow": 2.0, "normal": 3.0, "fast": 5.0},
		"gallop_limit_seconds": MOUNT_GALLOP_LIMIT_SECONDS,
		"is_mount": true,
		"is_cargo_cap": false,
	},
	"draft_horse": {
		"id": "draft_horse",
		"speed_feet": 40,
		"mph_by_pace": {"slow": 2.0, "normal": 3.0, "fast": 5.0},
		"gallop_limit_seconds": MOUNT_GALLOP_LIMIT_SECONDS,
		"is_mount": true,
		"is_cargo_cap": false,
	},
}


static func create_state(party: Array = [], pace: String = "normal") -> Dictionary:
	var normalized_pace := normalize_pace(pace)
	if normalized_pace.is_empty():
		normalized_pace = "normal"
	return {
		"pace": normalized_pace,
		"marching_order": default_marching_order(party),
		"travel_seconds_today": 0,
		"forced_march_hours_checked": 0,
		"total_miles_traveled": 0.0,
		"stage_counter": 0,
		"active_stage": {},
		"special_speeds": {},
		"stage_history": [],
	}


static func normalize_terrain(terrain_name: String) -> String:
	var key := terrain_name.to_lower().strip_edges()
	if TERRAIN_ALIASES.has(key):
		return str(TERRAIN_ALIASES[key])
	if key in CANONICAL_TERRAINS:
		return key
	return "grassland"


static func is_road_terrain(terrain_name: String, on_road: bool = false) -> bool:
	return on_road or terrain_name.to_lower().strip_edges() == "road"


static func normalize_pace(pace: String) -> String:
	var key := pace.to_lower().strip_edges()
	return key if PACES.has(key) else ""


static func pace_info(pace: String) -> Dictionary:
	var key := normalize_pace(pace)
	if key.is_empty():
		return {}
	return PACES[key].duplicate(true)


static func terrain_info(terrain_name: String, on_road: bool = false, overrides: Dictionary = {}) -> Dictionary:
	var road := is_road_terrain(terrain_name, on_road)
	var canonical := normalize_terrain(terrain_name)
	var base: Dictionary = TERRAIN_RULES.get(canonical, TERRAIN_RULES["grassland"]).duplicate(true)
	if overrides.has(canonical) and overrides[canonical] is Dictionary:
		base.merge(overrides[canonical], true)
	elif overrides.has("max_pace") or overrides.has("forage_dc") or overrides.has("navigate_dc"):
		base.merge(overrides, true)
	var max_pace := "fast" if road else str(base.get("max_pace", "fast"))
	if normalize_pace(max_pace).is_empty():
		max_pace = "normal"
	return {
		"raw_terrain": terrain_name.to_lower().strip_edges(),
		"terrain": canonical,
		"on_road": road,
		"max_pace": max_pace,
		"difficult": false if road else bool(base.get("difficult", false)),
		"forage_dc": int(base.get("forage_dc", 15)),
		"navigate_dc": 0 if road else int(base.get("navigate_dc", 10)),
	}


static func effective_pace_for_terrain(requested_pace: String, terrain_name: String, on_road: bool = false, overrides: Dictionary = {}) -> Dictionary:
	var req := normalize_pace(requested_pace)
	if req.is_empty():
		return {"valid": false, "error": "Unsupported travel pace '%s'." % requested_pace}
	var t_info := terrain_info(terrain_name, on_road, overrides)
	var max_pace := str(t_info.get("max_pace", "fast"))
	var req_rank := int(PACES[req]["rank"])
	var max_rank := int(PACES[max_pace]["rank"])
	var eff := max_pace if req_rank > max_rank else req
	return {
		"valid": true,
		"requested_pace": req,
		"effective_pace": eff,
		"capped": eff != req,
		"terrain": str(t_info["terrain"]),
		"raw_terrain": str(t_info["raw_terrain"]),
		"on_road": bool(t_info["on_road"]),
		"max_pace": max_pace,
		"difficult": bool(t_info["difficult"]),
		"forage_dc": int(t_info["forage_dc"]),
		"navigate_dc": int(t_info["navigate_dc"]),
	}


static func party_slowest_speed_feet(party: Array) -> Dictionary:
	if party.is_empty():
		return {"speed_feet": int(STANDARD_WALK_SPEED_FEET), "slowest_actor_id": "", "blocked": false, "reason": ""}
	var slowest := 999999
	var slowest_id := ""
	var counted := 0
	for member in party:
		var feet := -1
		var actor_id := ""
		if member is Character:
			if not member.is_alive:
				continue
			feet = member.movement_speed_feet("walk")
			actor_id = _actor_key(member)
		elif member is Dictionary:
			if not bool(member.get("is_alive", true)):
				continue
			feet = int(member.get("speed_feet", member.get("walk_feet", int(STANDARD_WALK_SPEED_FEET))))
			actor_id = str(member.get("character_id", member.get("id", "")))
		else:
			continue
		counted += 1
		if feet < slowest:
			slowest = feet
			slowest_id = actor_id
	if counted == 0:
		return {"speed_feet": 0, "slowest_actor_id": "", "blocked": true, "reason": "No living travelers in the party."}
	if slowest <= 0:
		return {"speed_feet": 0, "slowest_actor_id": slowest_id, "blocked": true, "reason": "A party member has 0 ft walking speed and cannot travel."}
	return {"speed_feet": slowest, "slowest_actor_id": slowest_id, "blocked": false, "reason": ""}


static func calculate_stage(config: Dictionary) -> Dictionary:
	var distance_miles := float(config.get("distance_miles", DEFAULT_STAGE_MILES))
	if not is_finite(distance_miles) or distance_miles <= 0.0:
		return {"valid": false, "error": "Travel stage distance must be positive."}

	var requested_pace := str(config.get("pace", "normal"))
	var raw_terrain := str(config.get("terrain", "grassland"))
	var on_road := bool(config.get("on_road", false))
	var terrain_overrides: Dictionary = config.get("terrain_overrides", {})
	var pace_res := effective_pace_for_terrain(requested_pace, raw_terrain, on_road, terrain_overrides)
	if not bool(pace_res.get("valid", false)):
		return pace_res

	var eff_pace := str(pace_res["effective_pace"])
	var pace_data: Dictionary = PACES[eff_pace]
	var base_mph := float(pace_data["mph"])

	var party: Array = config.get("party", [])
	var speed_info := party_slowest_speed_feet(party) if not config.has("party_speed_feet") else {
		"speed_feet": int(config["party_speed_feet"]),
		"slowest_actor_id": "",
		"blocked": int(config["party_speed_feet"]) <= 0,
		"reason": "Party speed is 0 ft." if int(config["party_speed_feet"]) <= 0 else "",
	}
	if bool(speed_info.get("blocked", false)):
		return {"valid": false, "error": str(speed_info.get("reason", "Party cannot travel."))}

	var slowest_feet := int(speed_info["speed_feet"])
	var effective_mph := base_mph
	var slowed_by_member := false
	if float(slowest_feet) < STANDARD_WALK_SPEED_FEET:
		effective_mph = base_mph * (float(slowest_feet) / STANDARD_WALK_SPEED_FEET)
		slowed_by_member = true

	var special_speeds: Dictionary = config.get("special_speeds", {})
	var active_mount_id := ""
	var mount_gallop_used := false
	var mount_gallop_exhausted := false
	var capped_by_floating_disk := false

	# Resolve active mount / Phantom Steed speed bonuses.
	var mount_entry := _pick_active_mount(special_speeds)
	if not mount_entry.is_empty():
		active_mount_id = str(mount_entry.get("id", ""))
		var mph_map: Dictionary = mount_entry.get("mph_by_pace", {})
		var mount_mph := float(mph_map.get(eff_pace, base_mph))
		var gallop_limit := int(mount_entry.get("gallop_limit_seconds", 0))
		if eff_pace == "fast" and gallop_limit > 0:
			var gallop_used := int(mount_entry.get("gallop_seconds", 0))
			if gallop_used >= gallop_limit:
				mount_gallop_exhausted = true
				mount_mph = base_mph # Standard fast pace once the mount's 1-hour gallop is spent.
			else:
				mount_gallop_used = true
		# Difficult off-road terrain halves mount travel speed just like foot caps.
		if bool(pace_res["difficult"]) and not bool(pace_res["on_road"]):
			mount_mph = minf(mount_mph, float(mph_map.get("slow", base_mph)))
		effective_mph = mount_mph
		slowed_by_member = false

	# Floating Disk follows at 30 ft (caps party speed to standard foot pace when active).
	var disk_entry: Dictionary = special_speeds.get("floating_disk", {})
	if not disk_entry.is_empty() and bool(disk_entry.get("active", false)) and int(disk_entry.get("remaining_seconds", 0)) > 0:
		var disk_caps: Dictionary = disk_entry.get("max_mph_by_pace", SPECIAL_SPEED_PROFILES["floating_disk"]["max_mph_by_pace"])
		var disk_max := float(disk_caps.get(eff_pace, base_mph))
		if effective_mph > disk_max:
			effective_mph = disk_max
			capped_by_floating_disk = true

	if effective_mph <= 0.0:
		return {"valid": false, "error": "Effective travel speed is zero."}

	var elapsed_seconds := maxi(1, roundi((distance_miles / effective_mph) * float(SECONDS_PER_HOUR)))
	return {
		"valid": true,
		"distance_miles": distance_miles,
		"requested_pace": str(pace_res["requested_pace"]),
		"effective_pace": eff_pace,
		"pace_capped_by_terrain": bool(pace_res["capped"]),
		"terrain": str(pace_res["terrain"]),
		"raw_terrain": str(pace_res["raw_terrain"]),
		"on_road": bool(pace_res["on_road"]),
		"difficult_terrain": bool(pace_res["difficult"]),
		"max_pace": str(pace_res["max_pace"]),
		"forage_dc": int(pace_res["forage_dc"]),
		"navigate_dc": int(pace_res["navigate_dc"]),
		"base_mph": base_mph,
		"effective_mph": effective_mph,
		"miles_per_day": float(pace_data["miles_per_day"]),
		"elapsed_seconds": elapsed_seconds,
		"party_speed_feet": slowest_feet,
		"slowest_actor_id": str(speed_info.get("slowest_actor_id", "")),
		"slowed_by_member": slowed_by_member,
		"active_mount_id": active_mount_id,
		"mount_gallop_used": mount_gallop_used,
		"mount_gallop_exhausted": mount_gallop_exhausted,
		"capped_by_floating_disk": capped_by_floating_disk,
		"passive_perception_modifier": int(pace_data["passive_perception_modifier"]),
		"perception_disadvantage": bool(pace_data["perception_disadvantage"]),
		"stealth_allowed": bool(pace_data["stealth_allowed"]),
	}


static func stage_elapsed_seconds(
	distance_miles: float = DEFAULT_STAGE_MILES,
	pace: String = "normal",
	terrain: String = "grassland",
	on_road: bool = false,
	party: Array = [],
	options: Dictionary = {}
) -> int:
	var config := options.duplicate(true)
	config["distance_miles"] = distance_miles
	config["pace"] = pace
	config["terrain"] = terrain
	config["on_road"] = on_road
	if not party.is_empty():
		config["party"] = party
	var calc := calculate_stage(config)
	return int(calc.get("elapsed_seconds", 0)) if bool(calc.get("valid", false)) else 0


static func activate_special_speed(travel_state: Dictionary, kind: String, config: Dictionary = {}) -> Dictionary:
	var key := kind.to_lower().strip_edges()
	var profile: Dictionary = SPECIAL_SPEED_PROFILES.get(key, {}).duplicate(true)
	if profile.is_empty() and config.is_empty():
		return {"success": false, "error": "Unknown special travel speed '%s'." % kind}
	profile.merge(config, true)
	profile["id"] = str(profile.get("id", key))
	profile["active"] = true
	profile["elapsed_seconds"] = 0
	if profile.has("duration_seconds"):
		profile["remaining_seconds"] = int(profile["duration_seconds"])
	if profile.has("gallop_limit_seconds"):
		profile["gallop_seconds"] = 0
		profile["gallop_exhausted"] = false
	var map: Dictionary = travel_state.get("special_speeds", {})
	map[key] = profile
	travel_state["special_speeds"] = map
	return {"success": true, "id": key, "entry": profile.duplicate(true)}


static func deactivate_special_speed(travel_state: Dictionary, kind: String) -> bool:
	var key := kind.to_lower().strip_edges()
	var map: Dictionary = travel_state.get("special_speeds", {})
	if not map.has(key):
		return false
	map.erase(key)
	travel_state["special_speeds"] = map
	return true


static func advance_special_speeds(travel_state: Dictionary, elapsed_seconds: int, effective_pace: String) -> Array[Dictionary]:
	var events: Array[Dictionary] = []
	if elapsed_seconds <= 0:
		return events
	var map: Dictionary = travel_state.get("special_speeds", {})
	for key in map.keys():
		var entry: Dictionary = map[key]
		if not bool(entry.get("active", false)):
			continue
		entry["elapsed_seconds"] = int(entry.get("elapsed_seconds", 0)) + elapsed_seconds
		if entry.has("remaining_seconds"):
			var before := int(entry["remaining_seconds"])
			var after := maxi(0, before - elapsed_seconds)
			entry["remaining_seconds"] = after
			if after == 0 and before > 0:
				entry["active"] = false
				events.append({
					"type": "special_speed_expired",
					"id": str(entry.get("id", key)),
					"elapsed_seconds": int(entry["elapsed_seconds"]),
				})
		if entry.has("gallop_limit_seconds") and effective_pace == "fast":
			var limit := int(entry["gallop_limit_seconds"])
			var prev_gallop := int(entry.get("gallop_seconds", 0))
			var new_gallop := prev_gallop + elapsed_seconds
			entry["gallop_seconds"] = new_gallop
			if new_gallop >= limit and prev_gallop < limit:
				entry["gallop_exhausted"] = true
				events.append({
					"type": "mount_gallop_exhausted",
					"id": str(entry.get("id", key)),
					"gallop_seconds": new_gallop,
				})
		map[key] = entry
	travel_state["special_speeds"] = map
	return events


static func settle_forced_march(
	travel_state: Dictionary,
	party: Array,
	elapsed_seconds: int,
	save_overrides: Dictionary = {}
) -> Array[Dictionary]:
	var results: Array[Dictionary] = []
	if elapsed_seconds <= 0:
		return results
	var total_today := int(travel_state.get("travel_seconds_today", 0)) + elapsed_seconds
	travel_state["travel_seconds_today"] = total_today
	if total_today <= DAILY_SAFE_TRAVEL_SECONDS:
		return results
	var hours_past_eight := floori(float(total_today - DAILY_SAFE_TRAVEL_SECONDS) / float(SECONDS_PER_HOUR))
	var already_checked := int(travel_state.get("forced_march_hours_checked", 0))
	if hours_past_eight <= already_checked:
		return results
	for hour_index in range(already_checked + 1, hours_past_eight + 1):
		var dc := 10 + hour_index
		for member in party:
			if not (member is Character):
				continue
			var ch: Character = member
			if not ch.is_alive:
				continue
			var actor_id := _actor_key(ch)
			var passed := false
			var save_result: Dictionary = {}
			if save_overrides.has(actor_id):
				var override_val: Variant = save_overrides[actor_id]
				if override_val is bool:
					passed = bool(override_val)
					save_result = {"success": passed, "dc": dc, "overridden": true}
				elif override_val is int:
					var mod: int = ch.ability_scores.get_ability_modifier("CON") - ch.exhaustion_level * 2
					passed = (int(override_val) + mod) >= dc
					save_result = {"success": passed, "roll": int(override_val), "modifier": mod, "total": int(override_val) + mod, "dc": dc, "overridden": true}
			else:
				save_result = ch.saving_throw_test_to_dc("CON", dc)
				passed = bool(save_result.get("success", false))
			if not passed:
				ch.gain_exhaustion("forced_march")
			results.append({
				"actor_id": actor_id,
				"character_name": ch.character_name,
				"hour_past_eight": hour_index,
				"dc": dc,
				"success": passed,
				"exhaustion_level": ch.exhaustion_level,
				"save_result": save_result,
			})
	travel_state["forced_march_hours_checked"] = hours_past_eight
	return results


static func reset_daily_travel(travel_state: Dictionary) -> void:
	travel_state["travel_seconds_today"] = 0
	travel_state["forced_march_hours_checked"] = 0
	var map: Dictionary = travel_state.get("special_speeds", {})
	for key in map.keys():
		var entry: Dictionary = map[key]
		if entry.has("gallop_limit_seconds"):
			entry["gallop_seconds"] = 0
			entry["gallop_exhausted"] = false
			map[key] = entry
	travel_state["special_speeds"] = map


## Marching order: front, middle, rear slots for active party members.
static func default_marching_order(party: Array) -> Dictionary:
	var order := {"front": [], "middle": [], "rear": []}
	var ids := _party_actor_ids(party)
	var n := ids.size()
	if n == 0:
		return order
	if n == 1:
		order["front"].append(ids[0])
	elif n == 2:
		order["front"].append(ids[0])
		order["rear"].append(ids[1])
	else:
		order["front"].append(ids[0])
		for i in range(1, n - 1):
			order["middle"].append(ids[i])
		order["rear"].append(ids[n - 1])
	return order


static func validate_marching_order(order: Dictionary, party: Array) -> Dictionary:
	var expected_ids := _party_actor_ids(party)
	var normalized := {"front": [], "middle": [], "rear": []}
	for key in order.keys():
		if str(key) not in MARCHING_RANKS:
			return {"valid": false, "error": "Unknown marching rank '%s'." % str(key), "order": normalized}
	var seen: Dictionary = {}
	for rank in MARCHING_RANKS:
		var slot_list: Variant = order.get(rank, [])
		if not (slot_list is Array):
			return {"valid": false, "error": "Marching rank '%s' must be an array." % rank, "order": normalized}
		for raw_id in slot_list:
			var actor_id := str(raw_id).strip_edges()
			if actor_id.is_empty():
				return {"valid": false, "error": "Empty actor ID in marching rank '%s'." % rank, "order": normalized}
			if actor_id not in expected_ids:
				return {"valid": false, "error": "Actor '%s' is not in the active party." % actor_id, "order": normalized}
			if seen.has(actor_id):
				return {"valid": false, "error": "Duplicate actor '%s' in marching order." % actor_id, "order": normalized}
			seen[actor_id] = rank
			normalized[rank].append(actor_id)
	for actor_id in expected_ids:
		if not seen.has(actor_id):
			return {"valid": false, "error": "Active party member '%s' is missing from marching order." % actor_id, "order": normalized}
	return {"valid": true, "error": "", "order": normalized}


static func set_marching_order(travel_state: Dictionary, order: Dictionary, party: Array) -> Dictionary:
	var check := validate_marching_order(order, party)
	if not bool(check.get("valid", false)):
		return check
	travel_state["marching_order"] = check["order"]
	return check


static func sync_marching_order(travel_state: Dictionary, party: Array) -> Dictionary:
	var expected_ids := _party_actor_ids(party)
	var current: Dictionary = travel_state.get("marching_order", {})
	var synced := {"front": [], "middle": [], "rear": []}
	var placed: Dictionary = {}
	for rank in MARCHING_RANKS:
		for raw_id in current.get(rank, []):
			var actor_id := str(raw_id)
			if actor_id in expected_ids and not placed.has(actor_id):
				synced[rank].append(actor_id)
				placed[actor_id] = true
	for actor_id in expected_ids:
		if placed.has(actor_id):
			continue
		if synced["front"].is_empty():
			synced["front"].append(actor_id)
		elif synced["rear"].is_empty():
			synced["rear"].append(actor_id)
		else:
			synced["middle"].append(actor_id)
	travel_state["marching_order"] = synced
	return synced


## Begin a new five-mile (or custom) travel stage.
static func begin_stage(travel_state: Dictionary, config: Dictionary) -> Dictionary:
	var existing: Dictionary = travel_state.get("active_stage", {})
	if not existing.is_empty() and str(existing.get("status", "")) == "active":
		return {"success": false, "error": "A travel stage is already active; complete or interrupt it first."}
	var stage_config := config.duplicate(true)
	if not stage_config.has("pace"):
		stage_config["pace"] = str(travel_state.get("pace", "normal"))
	if not stage_config.has("special_speeds"):
		stage_config["special_speeds"] = travel_state.get("special_speeds", {})
	var calc := calculate_stage(stage_config)
	if not bool(calc.get("valid", false)):
		return {"success": false, "error": str(calc.get("error", "Invalid travel stage."))}
	var next_id := int(travel_state.get("stage_counter", 0)) + 1
	travel_state["stage_counter"] = next_id
	var stage_id := str(config.get("stage_id", "stage-%d" % next_id))
	var stage := calc.duplicate(true)
	stage["stage_id"] = stage_id
	stage["status"] = "active"
	stage["planned_miles"] = float(calc["distance_miles"])
	stage["planned_seconds"] = int(calc["elapsed_seconds"])
	stage["settled_miles"] = 0.0
	stage["settled_seconds"] = 0
	stage["settled_activities"] = {}
	stage["settled_actors"] = []
	stage["lost"] = false
	travel_state["active_stage"] = stage
	return {"success": true, "stage": stage.duplicate(true)}


## Settle one travel activity (forage, navigate, search/watch, stealth) once per stage.
static func settle_activity(
	travel_state: Dictionary,
	actor: Character,
	activity: String,
	options: Dictionary = {}
) -> Dictionary:
	var stage: Dictionary = travel_state.get("active_stage", {})
	if stage.is_empty():
		return {"success": false, "error": "No active travel stage."}
	var status := str(stage.get("status", ""))
	if status != "active":
		return {"success": false, "error": "Cannot settle activity on a %s travel stage." % status}
	if actor == null or not actor.is_alive:
		return {"success": false, "error": "Activity requires a living character."}

	var act := activity.to_lower().strip_edges()
	if act == "watch":
		act = "search"
	if act not in ["forage", "navigate", "search", "stealth"]:
		return {"success": false, "error": "Unsupported travel activity '%s'." % activity}

	var actor_id := _actor_key(actor)
	var settled_actors: Array = stage.get("settled_actors", [])
	var settled_activities: Dictionary = stage.get("settled_activities", {})
	if actor_id in settled_actors:
		return {"success": false, "error": "%s has already settled an activity on this travel stage." % actor.character_name}
	if settled_activities.has(act):
		return {"success": false, "error": "Activity '%s' has already been settled on this travel stage." % act}

	var result := {
		"success": true,
		"stage_id": str(stage.get("stage_id", "")),
		"actor_id": actor_id,
		"character_name": actor.character_name,
		"activity": act,
		"terrain": str(stage.get("terrain", "grassland")),
		"effective_pace": str(stage.get("effective_pace", "normal")),
	}

	match act:
		"forage":
			var dc := int(options.get("dc", stage.get("forage_dc", 15)))
			var check := _resolve_travel_check(actor, "WIS", "Survival", dc, false, options)
			var resource := "water" if str(options.get("resource", "food")).to_lower() == "water" else "food"
			var unit := "gallons" if resource == "water" else "pounds"
			var check_passed := bool(check.get("success", false))
			var yield_amount := 0
			var yield_die := 0
			var wis_mod := actor.ability_scores.get_ability_modifier("WIS")
			if check_passed:
				yield_die = clampi(int(options.get("yield_roll", Dice.roll(6, actor))), 1, 6)
				yield_amount = maxi(1, yield_die + wis_mod)
			result["check"] = check
			result["check_success"] = check_passed
			result["dc"] = dc
			result["resource"] = resource
			result["unit"] = unit
			result["yield_die"] = yield_die
			result["wis_modifier"] = wis_mod
			result["yield_amount"] = yield_amount
		"navigate":
			if bool(stage.get("on_road", false)):
				result["check"] = {"success": true, "auto_success": true, "dc": 0}
				result["check_success"] = true
				result["dc"] = 0
				result["lost"] = false
				result["auto_success"] = true
			else:
				var dc := int(options.get("dc", stage.get("navigate_dc", 10)))
				var check := _resolve_travel_check(actor, "WIS", "Survival", dc, false, options)
				var check_passed := bool(check.get("success", false))
				result["check"] = check
				result["check_success"] = check_passed
				result["dc"] = dc
				result["lost"] = not check_passed
				result["auto_success"] = false
				if not check_passed:
					stage["lost"] = true
		"search":
			var dc := int(options.get("dc", 12))
			var pace_disadv := bool(stage.get("perception_disadvantage", false))
			var passive_mod := int(stage.get("passive_perception_modifier", 0))
			var perception_mod := actor.get_skill_check_modifier("Perception", actor.get_skill_check_ability("WIS", "Perception"))
			var passive_perception := 10 + perception_mod + passive_mod
			var check := _resolve_travel_check(actor, "WIS", "Perception", dc, pace_disadv, options)
			result["check"] = check
			result["check_success"] = bool(check.get("success", false))
			result["dc"] = dc
			result["passive_perception"] = passive_perception
			result["passive_perception_modifier"] = passive_mod
			result["perception_disadvantage"] = pace_disadv
		"stealth":
			if not bool(stage.get("stealth_allowed", false)):
				return {"success": false, "error": "Stealth travel activity is only allowed at a Slow pace."}
			var dc := int(options.get("dc", 12))
			var check := _resolve_travel_check(actor, "DEX", "Stealth", dc, false, options)
			result["check"] = check
			result["check_success"] = bool(check.get("success", false))
			result["dc"] = dc

	settled_actors.append(actor_id)
	settled_activities[act] = result.duplicate(true)
	stage["settled_actors"] = settled_actors
	stage["settled_activities"] = settled_activities
	travel_state["active_stage"] = stage
	return result


## Settle an interrupted mid-stage event using ONLY actual elapsed distance/time.
static func interrupt_stage(
	travel_state: Dictionary,
	interruption: Dictionary,
	party: Array = [],
	advance_clock: bool = false,
	save_overrides: Dictionary = {}
) -> Dictionary:
	var stage: Dictionary = travel_state.get("active_stage", {})
	if stage.is_empty() or str(stage.get("status", "")) != "active":
		return {"success": false, "error": "No active travel stage to interrupt."}
	var planned_miles := float(stage.get("planned_miles", DEFAULT_STAGE_MILES))
	var planned_seconds := int(stage.get("planned_seconds", 0))
	var settled_miles := 0.0
	var settled_seconds := 0

	if interruption.has("elapsed_seconds"):
		settled_seconds = clampi(int(interruption["elapsed_seconds"]), 0, planned_seconds)
		var ratio := float(settled_seconds) / float(planned_seconds) if planned_seconds > 0 else 0.0
		settled_miles = planned_miles * ratio
	elif interruption.has("elapsed_miles"):
		settled_miles = clampf(float(interruption["elapsed_miles"]), 0.0, planned_miles)
		var ratio := settled_miles / planned_miles if planned_miles > 0.0 else 0.0
		settled_seconds = roundi(float(planned_seconds) * ratio)
	elif interruption.has("elapsed_fraction"):
		var ratio := clampf(float(interruption["elapsed_fraction"]), 0.0, 1.0)
		settled_miles = planned_miles * ratio
		settled_seconds = roundi(float(planned_seconds) * ratio)
	else:
		settled_miles = planned_miles * 0.5
		settled_seconds = roundi(float(planned_seconds) * 0.5)

	return _finalize_stage(
		travel_state,
		stage,
		"interrupted",
		settled_miles,
		settled_seconds,
		str(interruption.get("reason", "event")),
		party,
		advance_clock,
		save_overrides
	)


## Complete an active travel stage once, settling its full planned time and distance.
static func complete_stage(
	travel_state: Dictionary,
	party: Array = [],
	advance_clock: bool = false,
	save_overrides: Dictionary = {}
) -> Dictionary:
	var stage: Dictionary = travel_state.get("active_stage", {})
	if stage.is_empty() or str(stage.get("status", "")) != "active":
		return {"success": false, "error": "No active travel stage to complete."}
	return _finalize_stage(
		travel_state,
		stage,
		"completed",
		float(stage.get("planned_miles", DEFAULT_STAGE_MILES)),
		int(stage.get("planned_seconds", 0)),
		"",
		party,
		advance_clock,
		save_overrides
	)


static func _finalize_stage(
	travel_state: Dictionary,
	stage: Dictionary,
	final_status: String,
	settled_miles: float,
	settled_seconds: int,
	interruption_reason: String,
	party: Array,
	advance_clock: bool,
	save_overrides: Dictionary
) -> Dictionary:
	var planned_miles := float(stage.get("planned_miles", DEFAULT_STAGE_MILES))
	var planned_seconds := int(stage.get("planned_seconds", 0))
	stage["status"] = final_status
	stage["settled_miles"] = settled_miles
	stage["settled_seconds"] = settled_seconds
	stage["remaining_miles"] = maxf(0.0, planned_miles - settled_miles)
	stage["remaining_seconds"] = maxi(0, planned_seconds - settled_seconds)
	if not interruption_reason.is_empty():
		stage["interruption_reason"] = interruption_reason

	travel_state["total_miles_traveled"] = float(travel_state.get("total_miles_traveled", 0.0)) + settled_miles
	var special_events := advance_special_speeds(travel_state, settled_seconds, str(stage.get("effective_pace", "normal")))
	var forced_march := settle_forced_march(travel_state, party, settled_seconds, save_overrides)
	var notifications: Array[Dictionary] = []
	if advance_clock and settled_seconds > 0:
		notifications = GameManager.advance_campaign_time(settled_seconds)

	travel_state["active_stage"] = stage
	var history: Array = travel_state.get("stage_history", [])
	history.append({
		"stage_id": str(stage.get("stage_id", "")),
		"status": final_status,
		"terrain": str(stage.get("terrain", "grassland")),
		"effective_pace": str(stage.get("effective_pace", "normal")),
		"settled_miles": settled_miles,
		"settled_seconds": settled_seconds,
	})
	travel_state["stage_history"] = history
	return {
		"success": true,
		"stage_id": str(stage.get("stage_id", "")),
		"status": final_status,
		"settled_miles": settled_miles,
		"settled_seconds": settled_seconds,
		"remaining_miles": float(stage["remaining_miles"]),
		"remaining_seconds": int(stage["remaining_seconds"]),
		"travel_seconds_today": int(travel_state.get("travel_seconds_today", 0)),
		"total_miles_traveled": float(travel_state.get("total_miles_traveled", 0.0)),
		"special_speed_events": special_events,
		"forced_march_results": forced_march,
		"notifications": notifications,
		"stage": stage.duplicate(true),
	}


static func _resolve_travel_check(
	actor: Character,
	default_ability: String,
	skill: String,
	dc: int,
	force_disadvantage: bool,
	options: Dictionary
) -> Dictionary:
	var ability := actor.get_skill_check_ability(default_ability, skill)
	var modifier := actor.get_skill_check_modifier(skill, ability)
	if options.has("roll_override"):
		var rolls: Array[int] = []
		var chosen := 1
		if force_disadvantage and options.has("roll_override_second"):
			var r1 := int(options["roll_override"])
			var r2 := int(options["roll_override_second"])
			rolls = [r1, r2]
			chosen = mini(r1, r2)
		else:
			chosen = int(options["roll_override"])
			rolls = [chosen]
		var total := chosen + modifier
		return {
			"success": total >= dc,
			"roll": chosen,
			"rolls": rolls,
			"modifier": modifier,
			"total": total,
			"dc": dc,
			"ability": ability,
			"skill": skill,
			"disadvantage": force_disadvantage,
			"roll_mode": "disadvantage" if force_disadvantage else "normal",
		}
	if force_disadvantage:
		var d20 := Dice.roll_with_disadvantage_details(20, actor)
		var roll := int(d20.get("total", 1))
		var total := roll + modifier
		return {
			"success": total >= dc,
			"roll": roll,
			"rolls": d20.get("rolls", [roll]),
			"modifier": modifier,
			"total": total,
			"dc": dc,
			"ability": ability,
			"skill": skill,
			"disadvantage": true,
			"roll_mode": "disadvantage",
		}
	return EventResolver.resolve_skill_check(
		actor,
		{"ability": default_ability, "skill": skill, "dc": dc},
		options.get("decisions", {}),
		options.get("authored_context", {})
	)


static func _pick_active_mount(special_speeds: Dictionary) -> Dictionary:
	var best: Dictionary = {}
	var best_speed := -1
	for key in special_speeds:
		var entry: Variant = special_speeds[key]
		if not (entry is Dictionary):
			continue
		if not bool(entry.get("active", false)) or not bool(entry.get("is_mount", false)):
			continue
		if entry.has("remaining_seconds") and int(entry["remaining_seconds"]) <= 0:
			continue
		var spd := int(entry.get("speed_feet", 0))
		if spd > best_speed:
			best_speed = spd
			best = entry
	return best


static func _party_actor_ids(party: Array) -> Array[String]:
	var ids: Array[String] = []
	for member in party:
		var actor_id := ""
		if member is Character:
			if not member.is_alive:
				continue
			actor_id = _actor_key(member)
		elif member is Dictionary:
			if not bool(member.get("is_alive", true)):
				continue
			actor_id = str(member.get("character_id", member.get("id", "")))
		elif member is String:
			actor_id = member.strip_edges()
		if not actor_id.is_empty() and actor_id not in ids:
			ids.append(actor_id)
	return ids


static func _actor_key(actor: Character) -> String:
	return actor.character_id if not actor.character_id.is_empty() else actor.character_name

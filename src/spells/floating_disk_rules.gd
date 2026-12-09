## Data-driven rules for floating force-disk spells (Step 17 / CXM-51).
## Behavior comes from `utility_effect.disk_stats` on the spell definition, never a spell ID.
class_name FloatingDiskRules
extends RefCounted

const STATS_KEYS := [
	"capacity_lb",
	"diameter_feet",
	"hover_feet",
	"follow_distance_feet",
	"max_leash_feet",
	"max_elevation_change_feet",
]


static func stats_error(stats: Variant) -> String:
	if not stats is Dictionary or stats.is_empty():
		return "utility_effect disk_stats must be a nonempty object."
	for key in stats:
		if str(key) not in STATS_KEYS:
			return "Unsupported disk_stats field '%s'." % str(key)
	if not SharedSpell._integer(stats.get("capacity_lb"), 1, 100000):
		return "disk_stats capacity_lb must be an integer from 1 to 100000."
	if stats.has("diameter_feet") and not SharedSpell._integer(stats["diameter_feet"], 1, 100):
		return "disk_stats diameter_feet must be 1..100."
	if stats.has("hover_feet") and not SharedSpell._integer(stats["hover_feet"], 0, 100):
		return "disk_stats hover_feet must be 0..100."
	if stats.has("follow_distance_feet") and not SharedSpell._integer(stats["follow_distance_feet"], 5, 500):
		return "disk_stats follow_distance_feet must be 5..500."
	if stats.has("max_leash_feet") and not SharedSpell._integer(stats["max_leash_feet"], 5, 1000):
		return "disk_stats max_leash_feet must be 5..1000."
	if stats.has("max_elevation_change_feet") and not SharedSpell._integer(stats["max_elevation_change_feet"], 1, 100):
		return "disk_stats max_elevation_change_feet must be 1..100."
	return ""


static func create_disk(caster: Character, spell: Dictionary, position: Vector2i = Vector2i.ZERO, now: int = -1) -> Dictionary:
	var util: Dictionary = spell.get("utility_effect", {}) if spell.get("utility_effect") is Dictionary else {}
	var stats: Dictionary = util.get("disk_stats", {}) if util.get("disk_stats") is Dictionary else {}
	if str(util.get("kind", "")) != "floating_disk" or not stats_error(stats).is_empty():
		return {}
	var clock := int(GameManager.campaign_elapsed_seconds) if now < 0 else now
	var duration := int(spell.get("duration_seconds", 3600))
	return {
		"spell_id": str(spell.get("id", "")),
		"spell_name": str(spell.get("name", "Floating Disk")),
		"caster_id": caster.character_id if caster != null else "",
		"active": true,
		"position": [position.x, position.y],
		"capacity_lb": int(stats.get("capacity_lb", 500)),
		"diameter_feet": int(stats.get("diameter_feet", 3)),
		"hover_feet": int(stats.get("hover_feet", 3)),
		"follow_distance_feet": int(stats.get("follow_distance_feet", 20)),
		"max_leash_feet": int(stats.get("max_leash_feet", 100)),
		"max_elevation_change_feet": int(stats.get("max_elevation_change_feet", 10)),
		"loaded_lb": 0.0,
		"cargo": [],
		"created_at_seconds": clock,
		"expires_at_seconds": clock + maxi(1, duration),
	}


static func is_expired(disk: Dictionary, now: int = -1) -> bool:
	if disk.is_empty() or not bool(disk.get("active", false)):
		return true
	var clock := int(GameManager.campaign_elapsed_seconds) if now < 0 else now
	return clock >= int(disk.get("expires_at_seconds", 0))


static func load_cargo(disk: Dictionary, label: String, weight_lb: float, item_id: String = "", now: int = -1) -> Dictionary:
	if is_expired(disk, now):
		return {"success": false, "ended": true, "reason": "expired", "message": "The floating disk has already ended."}
	if weight_lb < 0.0 or not is_finite(weight_lb):
		return {"success": false, "ended": false, "message": "Cargo weight must be non-negative."}
	var new_total := float(disk.get("loaded_lb", 0.0)) + weight_lb
	var capacity := float(disk.get("capacity_lb", 500))
	var cargo: Array = disk.get("cargo", []).duplicate(true)
	cargo.append({"label": label, "item_id": item_id, "weight_lb": weight_lb})
	if new_total > capacity:
		disk["active"] = false
		disk["loaded_lb"] = 0.0
		disk["cargo"] = []
		return {
			"success": false,
			"ended": true,
			"reason": "overweight",
			"dropped_cargo": cargo,
			"message": "%s exceeds its %d lb capacity; the disk ends and everything falls to the ground." % [str(disk.get("spell_name", "The disk")), int(capacity)],
		}
	disk["cargo"] = cargo
	disk["loaded_lb"] = new_total
	return {"success": true, "ended": false, "loaded_lb": new_total, "remaining_lb": capacity - new_total}


static func unload_cargo(disk: Dictionary, index: int) -> Dictionary:
	var cargo: Array = disk.get("cargo", [])
	if not bool(disk.get("active", false)) or index < 0 or index >= cargo.size():
		return {"success": false, "message": "No cargo entry at that index."}
	var removed: Dictionary = cargo[index]
	cargo.remove_at(index)
	var total := 0.0
	for entry in cargo:
		total += float(entry.get("weight_lb", 0.0))
	disk["cargo"] = cargo
	disk["loaded_lb"] = total
	return {"success": true, "removed": removed, "loaded_lb": total}


static func follow_caster(disk: Dictionary, caster_pos: Vector2i, elevation_change_feet: int = 0, now: int = -1) -> Dictionary:
	if is_expired(disk, now):
		var dropped: Array = disk.get("cargo", []).duplicate(true)
		disk["active"] = false
		disk["cargo"] = []
		disk["loaded_lb"] = 0.0
		return {"active": false, "moved": false, "ended": true, "reason": "expired", "dropped_cargo": dropped}
	var pos_arr: Array = disk.get("position", [0, 0])
	var disk_pos := Vector2i(int(pos_arr[0]), int(pos_arr[1]))
	var dist_feet := HexUtils.get_distance(disk_pos, caster_pos) * 5
	var max_leash := int(disk.get("max_leash_feet", 100))
	if dist_feet > max_leash:
		var dropped: Array = disk.get("cargo", []).duplicate(true)
		disk["active"] = false
		disk["cargo"] = []
		disk["loaded_lb"] = 0.0
		return {"active": false, "moved": false, "ended": true, "reason": "leash_broken", "dropped_cargo": dropped}
	var follow_feet := int(disk.get("follow_distance_feet", 20))
	if dist_feet <= follow_feet:
		return {"active": true, "moved": false, "ended": false, "position": disk_pos}
	var max_elev := int(disk.get("max_elevation_change_feet", 10))
	if absi(elevation_change_feet) >= max_elev:
		return {"active": true, "moved": false, "ended": false, "blocked_by_elevation": true, "position": disk_pos}
	var follow_hexes := maxi(1, int(floor(float(follow_feet) / 5.0)))
	var new_pos := _step_within(disk_pos, caster_pos, follow_hexes)
	disk["position"] = [new_pos.x, new_pos.y]
	return {"active": true, "moved": new_pos != disk_pos, "ended": false, "position": new_pos}


static func _step_within(from: Vector2i, to: Vector2i, max_hexes: int) -> Vector2i:
	var current := from
	var guard := 0
	while HexUtils.get_distance(current, to) > max_hexes and guard < 100:
		guard += 1
		var best := current
		var best_dist := HexUtils.get_distance(current, to)
		for neighbor in HexUtils.get_neighbors(current):
			var d := HexUtils.get_distance(neighbor, to)
			if d < best_dist:
				best_dist = d
				best = neighbor
		if best == current:
			break
		current = best
	return current

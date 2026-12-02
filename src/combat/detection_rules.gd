## Fact-limited detection, barrier thresholds, and masking (CXM-39).
class_name DetectionRules
extends RefCounted

static func actor_plane(actor) -> String:
	if actor == null: return "material"
	if actor is Character: return str(actor.get("plane") if actor.get("plane") != null else "material").to_lower()
	if actor is Dictionary: return str(actor.get("plane", "material")).to_lower()
	return "material"

static func same_plane(observer, target) -> bool:
	return actor_plane(observer) == actor_plane(target)

static func barrier_blocks_detection(origin: Vector2i, target_hex: Vector2i, hex_grid: HexGrid, lead_only: bool = false) -> bool:
	if hex_grid == null: return false
	for cell in Targeting.line_cells(origin, target_hex):
		if cell == origin or not hex_grid.has_tile(cell): continue
		var props: Dictionary = hex_grid.get_tile(cell).custom_properties
		var material := str(props.get("barrier_material", "")).to_lower()
		var thickness := float(props.get("barrier_thickness_inches", 0.0))
		if bool(props.get("lead_lined", false)) or (material == "lead" and thickness > 0.0):
			return true
		if lead_only: continue
		if bool(props.get("blocks_detection", false)):
			return true
		if material == "metal" and thickness >= 1.0:
			return true
		if material in ["stone", "dirt", "wood"] and thickness >= 12.0:
			return true
	return false

static func is_nondetected(target) -> bool:
	if target == null: return false
	if SpellEffects.has_spell(target, "nondetection") or CombatAction.has_condition(target, "nondetected"):
		return true
	return target is Dictionary and bool(target.get("nondetected", false))

static func nystul_mask_type(target) -> String:
	if target == null: return ""
	for record in SpellEffects.records(target).values():
		if record is Dictionary and str(record.get("spell_id", "")) == "nystuls_magic_aura" and not str(record.get("mask_creature_type", "")).is_empty():
			return str(record.mask_creature_type).to_lower()
	if target is Dictionary and not str(target.get("nystuls_mask_type", "")).is_empty():
		return str(target.nystuls_mask_type).to_lower()
	return ""

static func effective_creature_type(target) -> String:
	var masked := nystul_mask_type(target)
	if not masked.is_empty(): return masked
	if target is Character: return target.creature_type.to_lower()
	if target is Dictionary: return str(target.get("creature_type", "")).to_lower()
	return ""

static func nystul_false_aura(target) -> Dictionary:
	if target == null: return {}
	for record in SpellEffects.records(target).values():
		if record is Dictionary and str(record.get("spell_id", "")) == "nystuls_magic_aura" and record.get("false_aura") is Dictionary:
			return record.false_aura
	if target is Dictionary and target.get("false_aura") is Dictionary:
		return target.false_aura
	return {}

static func detect_magic_aura(observer, target, observer_hex: Vector2i, target_hex: Vector2i, hex_grid: HexGrid, range_hexes: int = 6) -> Dictionary:
	if target == null or not same_plane(observer, target) or HexUtils.get_distance(observer_hex, target_hex) > range_hexes:
		return {"detected": false}
	if barrier_blocks_detection(observer_hex, target_hex, hex_grid) or is_nondetected(target):
		return {"detected": false}
	var fake := nystul_false_aura(target)
	if not fake.is_empty():
		if str(fake.get("mode", "")) == "nonmagical":
			return {"detected": false}
		return {"detected": true, "school": str(fake.get("school", "unknown"))}
	var records := SpellEffects.records(target)
	for record in records.values():
		if record is Dictionary and not str(record.get("spell_id", "")).is_empty():
			var spell := DataLoader.get_spell(str(record.spell_id))
			var school := str(spell.get("school", "")).to_lower()
			return {"detected": true, "school": school if not school.is_empty() else "unknown"}
	if target is Dictionary and bool(target.get("magical", false)):
		var school := str(target.get("school", "")).to_lower()
		return {"detected": true, "school": school if not school.is_empty() else "unknown"}
	return {"detected": false}

static func find_traps_summary(observer, traps: Array, observer_hex: Vector2i, hex_grid: HexGrid, range_hexes: int = 24) -> Dictionary:
	var natures: Array[String] = []
	for trap in traps:
		if not trap is Dictionary: continue
		if not same_plane(observer, trap) or is_nondetected(trap): continue
		var trap_hex: Vector2i = trap.get("hex_position", observer_hex)
		if HexUtils.get_distance(observer_hex, trap_hex) > range_hexes: continue
		if barrier_blocks_detection(observer_hex, trap_hex, hex_grid): continue
		var nature := str(trap.get("nature", "unknown"))
		if nature.is_empty(): nature = "unknown"
		if nature not in natures: natures.append(nature)
	return {"present": not natures.is_empty(), "natures": natures}

static func locate_nearest(observer, candidates: Array, observer_hex: Vector2i, hex_grid: HexGrid, range_hexes: int = 200) -> Dictionary:
	var best: Dictionary = {}
	var best_dist := 999999
	for candidate in candidates:
		if not candidate is Dictionary: continue
		var entity: Variant = candidate.get("entity", candidate)
		if not same_plane(observer, entity) or is_nondetected(entity): continue
		var target_hex: Vector2i = candidate.get("hex_position", Vector2i.ZERO)
		var dist := HexUtils.get_distance(observer_hex, target_hex)
		if dist > range_hexes or barrier_blocks_detection(observer_hex, target_hex, hex_grid, true): continue
		if dist < best_dist:
			best_dist = dist
			best = {"found": true, "target_id": str(candidate.get("id", "")), "direction": target_hex - observer_hex, "distance_feet": dist * 5}
	return best if not best.is_empty() else {"found": false, "reason": "unknown"}

static func detect_thoughts_probe(observer, target, observer_hex: Vector2i, target_hex: Vector2i, hex_grid: HexGrid, deep_probe: bool = false, save_dc: int = 13, decisions: Dictionary = {}) -> Dictionary:
	if target == null or not same_plane(observer, target) or HexUtils.get_distance(observer_hex, target_hex) > 6:
		return {"detected": false, "thoughts": "unknown"}
	if barrier_blocks_detection(observer_hex, target_hex, hex_grid) or is_nondetected(target):
		return {"detected": false, "thoughts": "unknown"}
	var int_score: int = int(target.ability_scores.get_score("INT")) if target is Character else int(target.get("ability_scores", {}).get("INT", 10))
	var langs: Array = target.get("languages", []) if target is Dictionary else []
	if int_score <= 3 or (target is Dictionary and target.has("languages") and langs.is_empty()):
		return {"detected": false, "thoughts": "none"}
	if not deep_probe:
		var surface := str(target.get("surface_thoughts", "unknown")) if target is Dictionary else "unknown"
		return {"detected": true, "mode": "surface", "thoughts": surface if not surface.is_empty() else "unknown"}
	var total := -1000 if CombatAction.save_auto_fails(target, "WIS") else (int(target.saving_throw_test_to_dc("WIS", save_dc, false, false, decisions).get("total", 0)) if target is Character else BarbarianRules.roll_monster_save(target, "WIS", observer, false, false, decisions))
	if total >= save_dc:
		return {"detected": true, "mode": "probe_resisted", "saved": true, "aware_of_intrusion": true, "thoughts": "unknown"}
	var deep := str(target.get("deep_thoughts", "unknown")) if target is Dictionary else "unknown"
	return {"detected": true, "mode": "probe", "saved": false, "aware_of_intrusion": true, "thoughts": deep if not deep.is_empty() else "unknown"}

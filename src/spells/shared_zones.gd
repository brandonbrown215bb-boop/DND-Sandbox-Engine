## Shared `zone` (stage 1, combat only): a shared area spell leaves a zone on its
## cast area for its Concentration/duration. The zone can make its cells
## Difficult Terrain or Heavily Obscured, put conditions/immunities on creatures
## inside, block Verbal casting inside, and run triggers (entry, turn start,
## turn end) that resolve a save, damage, a condition and/or a push on the
## creature. A caster can move or redirect it through the Features menu.
## Zones live in CombatSpellZones.active_spell_zones with `shared_zone: true`;
## they end with the encounter and aren't carried into rooms or saves.
class_name SharedZones
extends RefCounted

const EVENTS := ["enter", "start_turn", "end_turn"]
const KEYS := ["light", "dispels_darkness", "difficult_terrain", "obscured", "conditions_inside", "damage_immunities_inside", "blocks_verbal", "gas", "disperses_gas", "escape_check", "triggers", "move"]
const TRIGGER_KEYS := ["on", "near", "save", "damage", "damage_type", "half_on_save", "upcast", "condition", "condition_lasts", "push"]
const LASTS := ["while_inside", "turn_end"]

## The encounter's zone host, bound when combat starts (static queries read it).
## A weakref, like LocatedSourceEndRules, so the host can still be freed.
static var _current: WeakRef = null

static func bind(zones: CombatSpellZones) -> void:
	_current = weakref(zones)

static func host() -> CombatSpellZones:
	return _current.get_ref() if _current != null else null


## A trigger's condition(s): a single id or a list.
static func _conditions(trigger: Dictionary) -> Array[String]:
	var out: Array[String] = []
	var value: Variant = trigger.get("condition", [])
	for c in (value if value is Array else [value]): out.append(str(c))
	return out


static func rule(spell: Dictionary) -> Dictionary:
	return spell.get("zone", {}) if spell.get("zone") is Dictionary else {}


static func zone_error(spell: Dictionary) -> String:
	if not spell.has("zone"): return ""
	var z: Variant = spell["zone"]
	if not z is Dictionary or z.keys().any(func(k): return str(k) not in KEYS): return "zone accepts only %s." % ", ".join(KEYS)
	if str(spell.get("target", "")) not in ["area", "cone"] or not SharedSpell.has_effect(spell, "area_selection"): return "A zone needs an area spell with area_selection."
	if not bool(spell.get("concentration", false)) and not spell.has("duration_seconds"): return "A zone needs Concentration or duration_seconds."
	if z.has("light"):
		var light: Variant = z.light
		if not light is Dictionary or light.keys().any(func(k): return str(k) not in ["bright_feet", "dim_feet"]) or not SharedSpell._integer(light.get("bright_feet"), 0, 1000) or not SharedSpell._integer(light.get("dim_feet"), 1, 1000) or int(light.dim_feet) < int(light.bright_feet): return "zone light needs bright_feet and a dim_feet (total radius) at least as large."
	for flag in ["difficult_terrain", "blocks_verbal", "gas", "disperses_gas", "dispels_darkness"]:
		if z.has(flag) and not z[flag] is bool: return "zone %s must be a boolean." % flag
	if z.has("obscured") and str(z.obscured) != "heavy": return "zone obscured supports only heavy."
	for list_key in ["conditions_inside", "damage_immunities_inside"]:
		if z.has(list_key) and (not z[list_key] is Array or z[list_key].is_empty()): return "zone %s must be a non-empty list." % list_key
	for condition in z.get("conditions_inside", []):
		if str(condition) not in SharedSpell.CONDITIONS: return "Unsupported zone condition '%s'." % str(condition)
	for damage_type in z.get("damage_immunities_inside", []):
		if str(damage_type) not in DataLoader.VALID_DAMAGE_TYPES: return "Unsupported zone damage immunity '%s'." % str(damage_type)
	if z.has("escape_check") and (not z.escape_check is Dictionary or str(z.escape_check.get("ability", "")) not in ["STR", "DEX"] or not z.escape_check.get("skill", "") is String): return "zone escape_check needs ability STR/DEX and a skill."
	for trigger in z.get("triggers", []):
		if not trigger is Dictionary or trigger.keys().any(func(k): return str(k) not in TRIGGER_KEYS): return "zone triggers accept only %s." % ", ".join(TRIGGER_KEYS)
		if not trigger.get("on") is Array or trigger.on.is_empty() or trigger.on.any(func(e): return str(e) not in EVENTS): return "zone trigger on lists enter, start_turn or end_turn."
		if trigger.has("save") and str(trigger.save) not in ["STR", "DEX", "CON", "INT", "WIS", "CHA"]: return "zone trigger save must be an ability."
		if trigger.has("damage") and (not trigger.damage is String or not SharedSpell._formula(trigger.damage) or str(trigger.get("damage_type", "")) not in DataLoader.VALID_DAMAGE_TYPES): return "zone trigger damage needs a dice formula and a damage_type."
		if trigger.has("condition") and (_conditions(trigger).is_empty() or _conditions(trigger).any(func(c): return c not in SharedSpell.CONDITIONS) or not trigger.has("save") or str(trigger.get("condition_lasts", "")) not in LASTS): return "zone trigger condition (one or a list) needs a save and condition_lasts while_inside or turn_end."
		if trigger.has("push") and (not trigger.has("save") or not SharedSpell._integer(trigger.push, 1, 24)): return "zone trigger push needs a save and 1..24 hexes."
		if trigger.has("near") and not SharedSpell._integer(trigger.near, 1, 12): return "zone trigger near must be 1..12 hexes."
		if trigger.has("upcast") and (not trigger.has("damage") or not trigger.upcast is Dictionary or not SharedSpell._dice_formula(str(trigger.upcast.get("damage_per_level", "")))): return "zone trigger upcast needs damage and a damage_per_level die."
		if not (trigger.has("damage") or trigger.has("condition") or trigger.has("push")): return "zone triggers need damage, a condition or a push."
	if z.has("move"):
		var m: Variant = z.move
		if not m is Dictionary or m.keys().any(func(k): return str(k) not in ["action_cost", "distance", "ram", "same_turn", "redirect"]): return "zone move accepts only action_cost, distance, ram, same_turn and redirect."
		if str(m.get("action_cost", "")) not in ["bonus_action", "magic_action", "action"]: return "zone move action_cost must be bonus_action, magic_action or action."
		if not bool(m.get("redirect", false)) and not SharedSpell._integer(m.get("distance"), 1, 24): return "zone move needs a distance of 1..24 hexes unless it redirects."
	return ""


## Create the zone on the cast's area cells. Returns its source id ("" if none).
static func create(cast: SpellCastContext) -> String:
	var z := rule(cast.spell)
	var zones: CombatSpellZones = cast.areas
	if z.is_empty() or zones == null or cast.targets.is_empty(): return ""
	zones._spell_zone_serial += 1
	var source_id := "zone:%s:%s:%d" % [str(cast.spell.id), cast.caster.character_id, zones._spell_zone_serial]
	var seconds := int(cast.spell.get("duration_seconds", 60))
	var origin: Vector2i = cast.players[cast.player_index].get("hex_position", Vector2i.ZERO) if cast.player_index >= 0 and cast.player_index < cast.players.size() else cast.target_coord
	var zone := {
		"source_id": source_id, "spell_id": str(cast.spell.id), "caster_id": cast.caster.character_id, "shared_zone": true,
		"coords": cast.targets.duplicate(), "center": cast.target_coord, "origin": origin, "direction": cast.target_coord,
		"concentration": bool(cast.spell.get("concentration", false)), "rounds_remaining": maxi(1, int(ceil(seconds / 6.0))),
		"save_dc": SpellPermissionRules.save_dc(cast.caster, cast.spell), "slot_level": cast.slot_level_used,
		"moved_turn": CombatAction.active_turn_serial, "triggered": {}, "granted": [], "turn_end": {},
	}
	zones.active_spell_zones[source_id] = zone
	if bool(cast.caster.concentrating_on.get("spell_id", "") == cast.spell.id): cast.caster.concentrating_on["%s_source_id" % str(cast.spell.id)] = source_id
	_apply_area_flags(zones, zone)
	if bool(z.get("disperses_gas", false)): _disperse_gas(zones, zone)
	if bool(z.get("dispels_darkness", false)):
		var dispelled := SpellZoneTerrain.dispel_darkness_in_area(zones, cast.targets)
		if dispelled > 0: zones.hud.add_log("%s dispels %d magical Darkness area%s." % [str(cast.spell.get("name", "The light")), dispelled, "" if dispelled == 1 else "s"])
	refresh_inside(zones)
	zones.hud.add_log("[color=olive]%s fills its area.[/color]" % str(cast.spell.get("name", "The spell")))
	zones.refresh_grid.call()
	return source_id


static func _apply_area_flags(zones: CombatSpellZones, zone: Dictionary) -> void:
	var z := rule(DataLoader.get_spell(str(zone.spell_id)))
	var source_id := str(zone.source_id)
	var cells: Array[Vector2i] = []
	cells.assign(zone.coords)
	zone["coords"] = cells
	zones.hex_grid.remove_difficult_terrain(source_id)
	if bool(z.get("difficult_terrain", false)): zones.hex_grid.add_difficult_terrain(source_id, cells)
	if str(z.get("obscured", "")) == "heavy":
		zone["obscurement_kind"] = "fog"
		zones.hex_grid.obscurement_sources[source_id] = {"kind": "fog", "coords": zone.coords, "caster_id": zone.caster_id}


static func _disperse_gas(zones: CombatSpellZones, zone: Dictionary) -> void:
	for other_id in zones.active_spell_zones.keys().duplicate():
		var other: Dictionary = zones.active_spell_zones.get(other_id, {})
		if str(other_id) == str(zone.source_id) or not bool(other.get("shared_zone", false)) or not bool(rule(DataLoader.get_spell(str(other.spell_id))).get("gas", false)): continue
		if other.coords.any(func(c): return c in zone.coords):
			zones.hud.add_log("[color=gray]%s disperses %s.[/color]" % [str(DataLoader.get_spell(str(zone.spell_id)).get("name", "The wind")), str(DataLoader.get_spell(str(other.spell_id)).get("name", "the gas"))])
			var caster := zones._spell_zone_caster(other)
			if caster != null and str(caster.concentrating_on.get("spell_id", "")) == str(other.spell_id): zones.end_concentration.call(caster)
			else: zones._remove_spell_zone(str(other_id))


## Light a shared zone sheds from its center, as {bright, dim} radii in hexes.
static func light_hexes(zone: Dictionary) -> Dictionary:
	if not bool(zone.get("shared_zone", false)): return {}
	var light: Variant = rule(DataLoader.get_spell(str(zone.get("spell_id", "")))).get("light")
	if not light is Dictionary: return {}
	return {"bright": int(ceil(int(light.bright_feet) / 5.0)), "dim": int(ceil(int(light.dim_feet) / 5.0))}


## Cleanup when the zone ends: its granted conditions end with it.
static func on_removed(zones: CombatSpellZones, zone: Dictionary) -> void:
	for target in zones._spell_effect_targets():
		var conditions: Array = rule(DataLoader.get_spell(str(zone.get("spell_id", "")))).get("conditions_inside", []).duplicate()
		for trigger in rule(DataLoader.get_spell(str(zone.get("spell_id", "")))).get("triggers", []):
			conditions.append_array(_conditions(trigger))
		if not conditions.is_empty(): CombatAction.remove_condition_source(target, str(zone.source_id), conditions)


## Conditions while inside (and trigger conditions that last while inside) follow positions.
static func refresh_inside(zones: CombatSpellZones) -> void:
	if zones == null: return
	for zone in zones.active_spell_zones.values():
		if not bool(zone.get("shared_zone", false)): continue
		var z := rule(DataLoader.get_spell(str(zone.spell_id)))
		var lasting: Array = []
		for trigger in z.get("triggers", []):
			if str(trigger.get("condition_lasts", "")) == "while_inside": lasting.append_array(_conditions(trigger))
		for target in zones._spell_effect_targets():
			var inside: bool = zones._spell_zone_target_hex(target) in zone.coords
			for condition in z.get("conditions_inside", []):
				if inside: CombatAction.apply_condition(target, str(condition), -1, str(zone.source_id))
				else: CombatAction.remove_condition_source(target, str(zone.source_id), [str(condition)])
			if not inside and not lasting.is_empty(): CombatAction.remove_condition_source(target, str(zone.source_id), lasting)


## Resolve this zone event for one creature (entry or its own turn boundary).
static func trigger(zones: CombatSpellZones, target, coord: Vector2i, event: String) -> Array[Dictionary]:
	var results: Array[Dictionary] = []
	for zone in zones.active_spell_zones.values().duplicate():
		if not bool(zone.get("shared_zone", false)): continue
		var spell := DataLoader.get_spell(str(zone.spell_id))
		var z := rule(spell)
		var target_id := zones._spell_zone_target_id(target)
		if event == "end_turn":
			var expiring: Array = zone.turn_end.get(target_id, [])
			if not expiring.is_empty():
				CombatAction.remove_condition_source(target, str(zone.source_id), expiring)
				zone.turn_end.erase(target_id)
		for index in z.get("triggers", []).size():
			var t: Dictionary = z.triggers[index]
			if event not in t.on: continue
			var reach_ok: bool = HexUtils.get_distance(coord, zone.center) <= int(t.near) if t.has("near") else coord in zone.coords
			if not reach_ok: continue
			# The first time per turn for each creature (entering and starting there share it).
			var key := "%s:%d" % [target_id, index]
			if str(zone.triggered.get(key, "")) == zones._current_spell_trigger_turn(): continue
			zone.triggered[key] = zones._current_spell_trigger_turn()
			results.append(await _resolve(zones, zone, spell, t, target))
	return results


static func _resolve(zones: CombatSpellZones, zone: Dictionary, spell: Dictionary, t: Dictionary, target) -> Dictionary:
	var caster := zones._spell_zone_caster(zone)
	if caster == null: return {}
	var target_name: String = target.character_name if target is Character else str(target.get("name", "The creature"))
	var spell_name := str(spell.get("name", "the zone"))
	var dc := int(zone.save_dc)
	var result := {"success": true, "saved": false, "spell_id": str(zone.spell_id)}
	if t.has("save"):
		var ability := str(t.save)
		var total := 0
		var auto_fail := CombatAction.save_auto_fails(target, ability)
		if not auto_fail:
			var adv := CombatAction.save_has_advantage(target, ability)
			var dis := CombatAction.save_has_disadvantage(target, ability)
			total = int(target.saving_throw_test_to_dc(ability, dc, adv, dis).get("total", 0)) if target is Character else BarbarianRules.roll_monster_save(target, ability, null, adv, dis)
		result["saved"] = not auto_fail and total >= dc
		result["save_total"] = total
		zones.hud.add_log("%s %s the %s %s save (%d vs DC %d)." % [target_name, "succeeds on" if result.saved else "fails", spell_name, ability, total, dc])
	var saved := bool(result.saved)
	if t.has("damage") and not (saved and not bool(t.get("half_on_save", false))):
		var formula := SpellDamageRolls.spell_damage_formula(caster, {"damage": t.damage, "level": spell.get("level", 1), "upcast": t.get("upcast", spell.get("upcast", {}))}, int(zone.slot_level))
		var amount := int(Dice.parse_dice_details(formula, {}, caster).get("final_total", 0))
		if saved: amount = int(floor(amount / 2.0))
		var damage_result := CombatAction.resolve_spell_damage_occurrence(target, amount, str(t.damage_type), caster)
		var dealt := int(damage_result.get("resolved", 0))
		result["damage"] = dealt
		zones.hud.add_log("[color=red]%s takes %d %s damage from %s.[/color]" % [target_name, dealt, str(t.damage_type).capitalize(), spell_name])
		if target is Character:
			if dealt > 0: await zones.check_concentration.call(target, dealt)
			if not target.is_alive: zones.end_concentration.call(target)
		elif int(target.get("current_hp", 0)) <= 0 and bool(target.get("is_alive", true)):
			target["is_alive"] = false
			zones.tracker.remove_combatant(str(target.get("id", "")))
			zones.enemy_defeated.call(target, caster)
	if not saved and t.has("condition"):
		for condition in _conditions(t):
			CombatAction.apply_condition(target, condition, -1, str(zone.source_id))
			if str(t.condition_lasts) == "turn_end":
				var target_id := zones._spell_zone_target_id(target)
				var list: Array = zone.turn_end.get(target_id, [])
				if condition not in list: list.append(condition)
				zone.turn_end[target_id] = list
		zones.hud.add_log("%s is %s." % [target_name, " and ".join(_conditions(t))])
	if not saved and t.has("push"):
		_push(zones, zone, target, int(t.push))
	zones.refresh_grid.call()
	return result


static func _push(zones: CombatSpellZones, zone: Dictionary, target, hexes: int) -> void:
	var start := zones._spell_zone_target_hex(target)
	var occupied: Array[Vector2i] = []
	for entry in zones.player_entities + zones.monster_entities:
		var hex: Vector2i = entry.get("hex_position", Vector2i.ZERO)
		if hex != start: occupied.append(hex)
	var destination := Targeting.get_pushed_position(start, zone.origin, hexes, zones.hex_grid, occupied)
	if destination == start: return
	for entry in zones.player_entities:
		if entry.get("character") == target: entry["hex_position"] = destination
	if target is Dictionary: target["hex_position"] = destination
	zones.hud.add_log("%s is pushed %d feet." % [target.character_name if target is Character else str(target.get("name", "The creature")), HexUtils.get_distance(start, destination) * 5])


# --- Queries used by combat rules -------------------------------------------

static func _zones_at(target) -> Array:
	var out: Array = []
	var current := host()
	if current == null or target == null: return out
	var hex := current._spell_zone_target_hex(target)
	for zone in current.active_spell_zones.values():
		if bool(zone.get("shared_zone", false)) and hex in zone.get("coords", []): out.append(zone)
	return out


## Damage immunity a creature has while inside a zone (Silence's Thunder).
static func immune_inside(target, damage_type: String) -> bool:
	for zone in _zones_at(target):
		if damage_type in rule(DataLoader.get_spell(str(zone.spell_id))).get("damage_immunities_inside", []): return true
	return false


## True when a caster inside a zone can't cast a spell with a Verbal component.
static func verbal_blocked(caster, spell: Dictionary) -> bool:
	if "V" not in spell.get("components", []): return false
	for zone in _zones_at(caster):
		if bool(rule(DataLoader.get_spell(str(zone.spell_id))).get("blocks_verbal", false)): return true
	return false


## The zone a restrained creature can escape with an ability check, else {}.
static func escape_zone(zones: CombatSpellZones, source_id: String) -> Dictionary:
	var zone: Dictionary = zones.active_spell_zones.get(source_id, {})
	if not bool(zone.get("shared_zone", false)): return {}
	var check: Variant = rule(DataLoader.get_spell(str(zone.spell_id))).get("escape_check", null)
	return zone if check is Dictionary else {}


# --- Moving / redirecting ----------------------------------------------------

## The caster's movable zone (from its current Concentration), else {}.
static func movable_for(zones: CombatSpellZones, caster: Character) -> Dictionary:
	if zones == null or caster == null: return {}
	var spell_id := str(caster.concentrating_on.get("spell_id", ""))
	var zone: Dictionary = zones.active_spell_zones.get(str(caster.concentrating_on.get("%s_source_id" % spell_id, "")), {})
	if not bool(zone.get("shared_zone", false)): return {}
	var m: Dictionary = rule(DataLoader.get_spell(spell_id)).get("move", {})
	if m.is_empty(): return {}
	if not bool(m.get("same_turn", false)) and int(zone.get("moved_turn", -1)) == CombatAction.active_turn_serial: return {}
	return zone


static func move_cost(zone: Dictionary) -> String:
	var cost := str(rule(DataLoader.get_spell(str(zone.spell_id))).get("move", {}).get("action_cost", "bonus_action"))
	return "magic_action" if cost == "magic_action" else cost


static func move_label(zone: Dictionary) -> String:
	var m: Dictionary = rule(DataLoader.get_spell(str(zone.spell_id))).get("move", {})
	return "%s %s" % ["Redirect" if bool(m.get("redirect", false)) else "Move", str(DataLoader.get_spell(str(zone.spell_id)).get("name", "zone"))]


## Move (or redirect) the zone toward `destination`. Returns a log message, "" when refused.
static func move(zones: CombatSpellZones, zone: Dictionary, destination: Vector2i, caster_hex: Vector2i) -> String:
	var spell := DataLoader.get_spell(str(zone.spell_id))
	var m: Dictionary = rule(spell).get("move", {})
	if not zones.hex_grid.has_tile(destination): return ""
	if bool(m.get("redirect", false)):
		if destination == caster_hex: return ""
		var length: int = zone.coords.size()
		zone["origin"] = caster_hex
		zone["direction"] = destination
		zone["coords"] = Targeting.get_self_line_targets(caster_hex, destination, maxi(1, length), zones.hex_grid)
	else:
		var center: Vector2i = zone.center
		if HexUtils.get_distance(center, destination) > int(m.distance): return ""
		var stop := destination
		if bool(m.get("ram", false)):
			for cell in HexUtils.hex_line(center, destination):
				if cell == center: continue
				var occupant = zones._spell_target_at_hex(cell)
				if occupant != null:
					zone["moved_turn"] = CombatAction.active_turn_serial
					for t in rule(spell).get("triggers", []):
						if t.has("save"): await _resolve(zones, zone, spell, t, occupant)
					break
				stop = cell
		var shift: Vector2i = stop - center
		zone["center"] = stop
		zone["coords"] = zone.coords.map(func(c): return c + shift)
	zone["moved_turn"] = CombatAction.active_turn_serial
	_apply_area_flags(zones, zone)
	if bool(rule(spell).get("disperses_gas", false)): _disperse_gas(zones, zone)
	refresh_inside(zones)
	zones.refresh_grid.call()
	return "%s %s." % [str(spell.get("name", "The zone")), "changes direction" if bool(m.get("redirect", false)) else "moves"]

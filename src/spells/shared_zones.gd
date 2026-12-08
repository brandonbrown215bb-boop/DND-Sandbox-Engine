## Shared `zone`: declarative combat zones and room/save persistence.
## A zone spell declares its terrain, obscurement, inside conditions/immunities,
## triggers (enter, start_turn, end_turn, move), movement/redirect, aura follow,
## ally exemption, and room persistence/hazard behavior in JSON without spell-ID branches.
class_name SharedZones
extends RefCounted

## appear: creatures in the area when the zone is created.
const EVENTS := ["appear", "enter", "start_turn", "end_turn", "move"]
const KEYS := [
	"light", "dispels_darkness", "difficult_terrain", "obscured", "obscurement_kind",
	"conditions_inside", "damage_immunities_inside", "blocks_verbal", "gas", "disperses_gas",
	"escape_check", "triggers", "move", "persist_in_room", "save_marker", "room_hazard",
	"aura_follow_caster", "exempt_allies", "airborne_exempt", "room_zone_transfer", "barrier", "drift", "halves_speed", "side_hazard", "allies_only", "repels", "movement_cost_multiplier", "outlasts_spell", "caster_bonus_disengage", "attack_rider", "caster_near", "occupies_space", "strike",
]
const TRIGGER_KEYS := ["on", "near", "save", "damage", "damage_type", "half_on_save", "upcast", "condition", "condition_lasts", "push", "locks_shape_shift", "side", "heal", "at_zero_hp", "affects", "heal_adds_ability_mod", "unless_zone_holds", "only_if_held", "releases_on_save"]
## until_zone_ends: kept wherever the creature goes, removed when the zone ends.
const LASTS := ["while_inside", "turn_end", "persistent", "until_zone_ends"]
const OBSCUREMENT_KINDS := ["fog", "magical_darkness"]
const ROOM_HAZARD_KEYS := ["on", "save", "damage", "damage_type", "half_on_save", "upcast", "condition", "condition_duration", "condition_uses_source", "trigger_limit", "once_per_turn", "locks_shape_shift", "releases_on_save"]
const ROOM_TRANSFER_KEYS := ["enabled", "footprint_mode", "height_feet", "dim_light", "douses_exposed_flames", "trigger_limit", "area_condition", "radius_hexes"]

## The encounter's zone host, bound when combat starts (static queries read it).
## A weakref, like LocatedSourceEndRules, so the host can still be freed.
static var _current: WeakRef = null

static func bind(zones: CombatSpellZones) -> void:
	_current = weakref(zones)

static func host() -> CombatSpellZones:
	return _current.get_ref() if _current != null else null


## A trigger's or hazard's condition(s): a single id or a list.
static func _conditions(spec: Dictionary) -> Array[String]:
	var out: Array[String] = []
	var value: Variant = spec.get("condition", [])
	for c in (value if value is Array else [value]):
		if not str(c).is_empty():
			out.append(str(c))
	return out


static func rule(spell: Dictionary) -> Dictionary:
	return spell.get("zone", {}) if spell.get("zone") is Dictionary else {}


static func has_zone(spell: Dictionary) -> bool:
	return not rule(spell).is_empty()


static func barrier_rule(spell: Dictionary) -> Dictionary:
	var z := rule(spell)
	return z.get("barrier", {}) if z.get("barrier") is Dictionary else {}


static func persists_in_room(spell: Dictionary) -> bool:
	var z := rule(spell)
	if z.is_empty(): return false
	if bool(z.get("persist_in_room", false)): return true
	var transfer: Variant = z.get("room_zone_transfer", null)
	return transfer is Dictionary and bool(transfer.get("enabled", true))


static func uses_save_marker(spell: Dictionary) -> bool:
	var z := rule(spell)
	if z.is_empty(): return false
	if z.has("save_marker"): return bool(z.get("save_marker", false))
	return persists_in_room(spell) and bool(spell.get("concentration", false))


static func obscurement_kind(spell: Dictionary) -> String:
	var z := rule(spell)
	if z.has("obscurement_kind"): return str(z.get("obscurement_kind", ""))
	return "fog" if str(z.get("obscured", "")) == "heavy" else ""


static func is_heavily_obscured(spell: Dictionary) -> bool:
	var z := rule(spell)
	return str(z.get("obscured", "")) == "heavy" or not obscurement_kind(spell).is_empty()


static func content_error(spell: Dictionary) -> String:
	return zone_error(spell)


static func _room_hazard_error(hazard: Variant) -> String:
	if not hazard is Dictionary or hazard.is_empty():
		return "zone room_hazard must be a non-empty object."
	if hazard.keys().any(func(k): return str(k) not in ROOM_HAZARD_KEYS):
		return "zone room_hazard accepts only %s." % ", ".join(ROOM_HAZARD_KEYS)
	if hazard.has("on"):
		if not hazard.on is Array or hazard.on.is_empty() or hazard.on.any(func(e): return str(e) not in EVENTS or str(e) == "appear"):
			return "zone room_hazard on lists enter, start_turn, end_turn or move."
	if hazard.has("save") and str(hazard.save) not in ["STR", "DEX", "CON", "INT", "WIS", "CHA"]:
		return "zone room_hazard save must be an ability."
	if hazard.has("damage") and (not hazard.damage is String or not SharedSpell._formula(hazard.damage) or str(hazard.get("damage_type", "")) not in DataLoader.VALID_DAMAGE_TYPES):
		return "zone room_hazard damage needs a dice formula and a damage_type."
	for flag in ["half_on_save", "condition_uses_source", "once_per_turn", "locks_shape_shift", "releases_on_save"]:
		if hazard.has(flag) and not hazard[flag] is bool:
			return "zone room_hazard %s must be a boolean." % flag
	if bool(hazard.get("locks_shape_shift", false)) and not hazard.has("save"):
		return "zone room_hazard locks_shape_shift needs a save."
	if bool(hazard.get("releases_on_save", false)) and not hazard.has("save"):
		return "zone room_hazard releases_on_save needs a save."
	if hazard.has("condition"):
		var conds := _conditions(hazard)
		if conds.is_empty() or conds.any(func(c): return c not in SharedSpell.CONDITIONS):
			return "zone room_hazard condition must be a supported condition id or list."
	if hazard.has("condition_duration") and not SharedSpell._integer(hazard.condition_duration, -1, 1000):
		return "zone room_hazard condition_duration must be -1..1000."
	if hazard.has("trigger_limit") and not SharedSpell._integer(hazard.trigger_limit, 1, 10000):
		return "zone room_hazard trigger_limit must be 1..10000."
	if hazard.has("upcast") and (not hazard.has("damage") or not hazard.upcast is Dictionary or not SharedSpell._dice_formula(str(hazard.upcast.get("damage_per_level", "")))):
		return "zone room_hazard upcast needs damage and a damage_per_level die."
	if not (hazard.has("damage") or hazard.has("condition")):
		return "zone room_hazard needs damage or a condition."
	return ""


static func _has_area_selection(spell: Dictionary) -> bool:
	for eff in spell.get("effects", []):
		if eff is Dictionary and str(eff.get("type", "")) == "area_selection":
			return true
	return false


static func zone_error(spell: Dictionary) -> String:
	if not spell.has("zone"): return ""
	var z: Variant = spell["zone"]
	if not z is Dictionary or z.keys().any(func(k): return str(k) not in KEYS): return "zone accepts only %s." % ", ".join(KEYS)
	var is_aura := bool(z.get("aura_follow_caster", false))
	var target_kind := str(spell.get("target", ""))
	if is_aura:
		if target_kind not in ["self", "area", "cone"]:
			return "An aura_follow_caster zone needs a self, area or cone spell."
	else:
		var has_area_shape := _has_area_selection(spell) or (not SharedSpell.uses(spell) and (spell.has("area_radius") or spell.has("area_shape")))
		if target_kind not in ["area", "cone"] or not has_area_shape:
			return "A zone needs an area spell with area_selection."
	if not bool(spell.get("concentration", false)) and not spell.has("duration_seconds") and not bool(z.get("outlasts_spell", false)): return "A zone needs Concentration or duration_seconds."
	if z.has("light"):
		var light: Variant = z.light
		if not light is Dictionary or light.keys().any(func(k): return str(k) not in ["bright_feet", "dim_feet"]) or not SharedSpell._integer(light.get("bright_feet"), 0, 1000) or not SharedSpell._integer(light.get("dim_feet"), 1, 1000) or int(light.dim_feet) < int(light.bright_feet): return "zone light needs bright_feet and a dim_feet (total radius) at least as large."
	for flag in ["difficult_terrain", "blocks_verbal", "gas", "disperses_gas", "dispels_darkness", "persist_in_room", "save_marker", "aura_follow_caster", "exempt_allies", "airborne_exempt", "halves_speed", "allies_only", "outlasts_spell", "caster_bonus_disengage"]:
		if z.has(flag) and not z[flag] is bool: return "zone %s must be a boolean." % flag
	if z.has("obscured") and str(z.obscured) != "heavy": return "zone obscured supports only heavy."
	if z.has("obscurement_kind") and str(z.obscurement_kind) not in OBSCUREMENT_KINDS:
		return "zone obscurement_kind supports only %s." % ", ".join(OBSCUREMENT_KINDS)
	for list_key in ["conditions_inside", "damage_immunities_inside"]:
		if z.has(list_key) and (not z[list_key] is Array or z[list_key].is_empty()): return "zone %s must be a non-empty list." % list_key
	for condition in z.get("conditions_inside", []):
		if str(condition) not in SharedSpell.CONDITIONS: return "Unsupported zone condition '%s'." % str(condition)
	for damage_type in z.get("damage_immunities_inside", []):
		if str(damage_type) not in DataLoader.VALID_DAMAGE_TYPES: return "Unsupported zone damage immunity '%s'." % str(damage_type)
	if z.has("escape_check") and (not z.escape_check is Dictionary or str(z.escape_check.get("ability", "")) not in ["STR", "DEX"] or not z.escape_check.get("skill", "") is String): return "zone escape_check needs ability STR/DEX and a skill."
	if z.has("room_hazard"):
		var hazard_err := _room_hazard_error(z.room_hazard)
		if not hazard_err.is_empty(): return hazard_err
	if z.has("barrier"):
		var barrier_err := BarrierRules.policy_error(z.barrier)
		if not barrier_err.is_empty(): return barrier_err
	if z.has("room_zone_transfer"):
		var transfer: Variant = z.room_zone_transfer
		if not transfer is Dictionary or transfer.keys().any(func(k): return str(k) not in ROOM_TRANSFER_KEYS):
			return "zone room_zone_transfer accepts only %s." % ", ".join(ROOM_TRANSFER_KEYS)
		for flag in ["enabled", "dim_light", "douses_exposed_flames"]:
			if transfer.has(flag) and not transfer[flag] is bool:
				return "zone room_zone_transfer %s must be a boolean." % flag
		if transfer.has("footprint_mode") and str(transfer.footprint_mode) not in ["coords", "radius"]:
			return "zone room_zone_transfer footprint_mode must be coords or radius."
		if transfer.has("height_feet") and not SharedSpell._integer(transfer.height_feet, 1, 1000):
			return "zone room_zone_transfer height_feet must be 1..1000."
		if transfer.has("trigger_limit") and not SharedSpell._integer(transfer.trigger_limit, 1, 10000):
			return "zone room_zone_transfer trigger_limit must be 1..10000."
		if transfer.has("radius_hexes") and not SharedSpell._integer(transfer.radius_hexes, 0, 20):
			return "zone room_zone_transfer radius_hexes must be 0..20."
		if transfer.has("area_condition") and (not transfer.area_condition is String or str(transfer.area_condition).is_empty()):
			return "zone room_zone_transfer area_condition must be a non-empty string."
	for trigger in z.get("triggers", []):
		if not trigger is Dictionary or trigger.keys().any(func(k): return str(k) not in TRIGGER_KEYS): return "zone triggers accept only %s." % ", ".join(TRIGGER_KEYS)
		if not trigger.get("on") is Array or trigger.on.is_empty() or trigger.on.any(func(e): return str(e) not in EVENTS): return "zone trigger on lists enter, start_turn, end_turn or move."
		if trigger.has("save") and str(trigger.save) not in ["STR", "DEX", "CON", "INT", "WIS", "CHA"]: return "zone trigger save must be an ability."
		if trigger.has("damage") and (not trigger.damage is String or not SharedSpell._formula(trigger.damage) or str(trigger.get("damage_type", "")) not in DataLoader.VALID_DAMAGE_TYPES): return "zone trigger damage needs a dice formula and a damage_type."
		if trigger.has("condition") and (_conditions(trigger).is_empty() or _conditions(trigger).any(func(c): return c not in SharedSpell.CONDITIONS) or not trigger.has("save") or str(trigger.get("condition_lasts", "")) not in LASTS): return "zone trigger condition (one or a list) needs a save and condition_lasts while_inside, turn_end or persistent."
		if trigger.has("push") and (not trigger.has("save") or not SharedSpell._integer(trigger.push, 1, 24)): return "zone trigger push needs a save and 1..24 hexes."
		if trigger.has("near") and not SharedSpell._integer(trigger.near, 1, 12): return "zone trigger near must be 1..12 hexes."
		if trigger.has("upcast") and (not (trigger.has("damage") or trigger.has("heal")) or not trigger.upcast is Dictionary or not SharedSpell._dice_formula(str(trigger.upcast.get("damage_per_level", "")))): return "zone trigger upcast needs damage and a damage_per_level die."
		if trigger.has("locks_shape_shift") and (not trigger.locks_shape_shift is bool or not trigger.has("save")): return "zone trigger locks_shape_shift is a boolean that needs a save."
		if trigger.has("heal") and (not (SharedSpell._integer(trigger.heal, 1, 100) or (trigger.heal is String and SharedSpell._dice_formula(trigger.heal))) or trigger.has("save") or trigger.has("damage")): return "zone trigger heal is 1..100 Hit Points or a dice formula, with no save or damage."
		if trigger.has("heal_adds_ability_mod") and (not trigger.heal_adds_ability_mod is bool or not trigger.has("heal")): return "zone trigger heal_adds_ability_mod is a boolean that needs heal."
		if trigger.has("affects") and str(trigger.affects) not in ["allies", "enemies"]: return "zone trigger affects must be allies or enemies."
		# unless_zone_holds: skipped while the zone holds anyone with its condition. only_if_held: runs
		# only for a creature holding the zone's `condition`, wherever it is; releases_on_save ends it.
		for flag in ["unless_zone_holds", "only_if_held", "releases_on_save"]:
			if trigger.has(flag) and not trigger[flag] is bool: return "zone trigger %s must be a boolean." % flag
		if bool(trigger.get("releases_on_save", false)) and not trigger.has("save"): return "zone trigger releases_on_save needs a save."

		if trigger.has("at_zero_hp") and (not trigger.at_zero_hp is bool or not trigger.has("heal")): return "zone trigger at_zero_hp is a boolean that needs heal."
		if not (trigger.has("damage") or trigger.has("condition") or trigger.has("push") or trigger.has("heal")): return "zone triggers need damage, a condition, a push or heal."
	if z.has("side_hazard"):
		# One side of a wall burns: cells within `distance` hexes, facing away from or toward the caster.
		var side: Variant = z.side_hazard
		if not side is Dictionary or side.keys().any(func(k): return str(k) not in ["distance", "faces"]) or not SharedSpell._integer(side.get("distance"), 1, 6) or str(side.get("faces", "")) not in ["away_from_caster", "toward_caster"]: return "zone side_hazard needs a distance of 1..6 and faces away_from_caster or toward_caster."
	for trigger in z.get("triggers", []):
		if trigger.has("side") and (not trigger.side is bool or not z.has("side_hazard") or trigger.has("near")): return "zone trigger side needs a side_hazard (and no near)."
	if z.has("caster_near"):
		# The caster holds a condition while it is within `within` hexes of the zone's center.
		var cn: Variant = z.caster_near
		if not cn is Dictionary or cn.keys().any(func(k): return str(k) not in ["within", "condition"]) or not SharedSpell._integer(cn.get("within"), 0, 6) or str(cn.get("condition", "")) not in SharedSpell.CONDITIONS: return "zone caster_near needs within 0..6 hexes and a supported condition."
	if z.has("attack_rider"):
		# The caster's hits on creatures inside deal extra damage of a type chosen from damage_type_choices.
		var ar: Variant = z.attack_rider
		if not ar is Dictionary or ar.keys().any(func(k): return str(k) not in ["damage", "upcast"]) or not SharedSpell._dice_formula(str(ar.get("damage", ""))): return "zone attack_rider needs a damage die (and an optional upcast)."
		if ar.has("upcast") and (not ar.upcast is Dictionary or not SharedSpell._dice_formula(str(ar.upcast.get("damage_per_level", "")))): return "zone attack_rider upcast needs a damage_per_level die."
		if not spell.get("damage_type_choices") is Array: return "zone attack_rider needs damage_type_choices on the spell."
	if z.has("occupies_space") and not z.occupies_space is bool: return "zone occupies_space must be a boolean."
	if z.has("strike"):
		# A spirit in the zone makes one spell attack against a creature the caster picks within
		# `reach` hexes of its center, when it appears and/or after it moves; a hit adds `condition`
		# until the start of the caster's next turn.
		var st: Variant = z.strike
		if not st is Dictionary or st.keys().any(func(k): return str(k) not in ["on", "attack", "reach", "damage", "damage_type", "adds_ability_mod", "upcast", "condition"]): return "zone strike accepts only on, attack, reach, damage, damage_type, adds_ability_mod, upcast and condition."
		if not st.get("on") is Array or st.on.is_empty() or st.on.any(func(e): return str(e) not in ["appear", "moved"]): return "zone strike on lists appear and/or moved."
		if str(st.get("attack", "")) not in ["melee_spell", "ranged_spell"] or not SharedSpell._integer(st.get("reach"), 1, 24): return "zone strike needs a melee_spell or ranged_spell attack and a reach of 1..24 hexes."
		if not SharedSpell._dice_formula(str(st.get("damage", ""))) or str(st.get("damage_type", "")) not in DataLoader.VALID_DAMAGE_TYPES: return "zone strike needs a damage die and a damage_type."
		if st.has("adds_ability_mod") and not st.adds_ability_mod is bool: return "zone strike adds_ability_mod must be a boolean."
		if st.has("upcast") and (not st.upcast is Dictionary or not SharedSpell._dice_formula(str(st.upcast.get("damage_per_level", "")))): return "zone strike upcast needs a damage_per_level die."
		if st.has("condition") and str(st.condition) not in SharedSpell.CONDITIONS: return "zone strike condition is unsupported."
	if z.has("movement_cost_multiplier") and not SharedSpell._integer(z.movement_cost_multiplier, 2, 8): return "zone movement_cost_multiplier must be 2..8 (each foot costs that many)."
	if z.has("repels"):
		# Holds affected creatures back: they can't cross its edge (nor melee across it).
		var rp: Variant = z.repels
		if not rp is Dictionary or rp.keys().any(func(k): return str(k) not in ["exempt_creature_types", "blocks_melee_across", "ends_if_forced_through"]): return "zone repels accepts only exempt_creature_types, blocks_melee_across and ends_if_forced_through."
		if not rp.get("exempt_creature_types", []) is Array or rp.get("exempt_creature_types", []).any(func(t): return not t is String): return "zone repels exempt_creature_types must list creature types."
		for flag in ["blocks_melee_across", "ends_if_forced_through"]:
			if rp.has(flag) and not rp[flag] is bool: return "zone repels %s must be a boolean." % flag
	if z.has("drift"):
		# Moves `distance` hexes directly away from the caster at the start of each caster turn.
		if not z.drift is Dictionary or z.drift.keys().any(func(k): return str(k) != "distance") or not SharedSpell._integer(z.drift.get("distance"), 1, 12): return "zone drift needs only a distance of 1..12 hexes."
	if z.has("move"):
		var m: Variant = z.move
		if not m is Dictionary or m.keys().any(func(k): return str(k) not in ["action_cost", "distance", "ram", "same_turn", "redirect"]): return "zone move accepts only action_cost, distance, ram, same_turn and redirect."
		if str(m.get("action_cost", "")) not in ["bonus_action", "magic_action", "action", "after_caster_moves"]: return "zone move action_cost must be bonus_action, magic_action, action or after_caster_moves."
		if not bool(m.get("redirect", false)) and not SharedSpell._integer(m.get("distance"), 1, 24): return "zone move needs a distance of 1..24 hexes unless it redirects."
	return ""


## Validate a persisted room area or saved zone record. Returns "" when valid.
static func saved_state_error(record: Dictionary) -> String:
	if not record is Dictionary or record.is_empty():
		return "saved zone record must be a non-empty object."
	if not record.get("spell_id") is String or str(record.get("spell_id", "")).is_empty():
		return "saved zone requires a spell_id."
	if not record.get("caster_id") is String or str(record.get("caster_id", "")).is_empty():
		return "saved zone requires a caster_id."
	if record.has("center"):
		var c: Variant = record.center
		var valid_center: bool = c is Vector2i or (c is Array and c.size() == 2 and SharedSpell._integer(c[0], -10000, 10000) and SharedSpell._integer(c[1], -10000, 10000))
		if not valid_center:
			return "saved zone center must be a coordinate pair."
	if record.has("radius_hexes") and not SharedSpell._integer(record.radius_hexes, 0, 20):
		return "saved zone radius_hexes must be 0..20."
	if record.has("expires_at_seconds") and not SharedSpell._integer(record.expires_at_seconds, 1, 2147483647):
		return "saved zone expires_at_seconds must be a positive integer."
	if record.has("save_dc") and not SharedSpell._integer(record.save_dc, 0, 100):
		return "saved zone save_dc must be 0..100."
	if record.has("slot_level") and not SharedSpell._integer(record.slot_level, 0, 9):
		return "saved zone slot_level must be 0..9."
	if record.has("footprint"):
		var fp: Variant = record.footprint
		if not fp is Array or fp.is_empty() or fp.size() > 200:
			return "saved zone footprint must be a non-empty coordinate list."
		for cell in fp:
			if not cell is Array or cell.size() != 2 or not SharedSpell._integer(cell[0], -10000, 10000) or not SharedSpell._integer(cell[1], -10000, 10000):
				return "saved zone footprint contains an invalid coordinate."
	if record.has("obscurement_kind") and str(record.obscurement_kind) not in OBSCUREMENT_KINDS:
		return "saved zone obscurement_kind is invalid."
	for flag in ["difficult_terrain", "heavily_obscured", "requires_concentration", "shared_zone", "exempt_allies", "aura_follow_caster", "airborne_exempt", "dim_light", "douses_exposed_flames"]:
		if record.has(flag) and not record[flag] is bool:
			return "saved zone %s must be a boolean." % flag
	if record.has("room_hazard"):
		var hazard_err := _room_hazard_error(record.room_hazard)
		if not hazard_err.is_empty(): return hazard_err
	if record.has("barrier"):
		var barrier_err := BarrierRules.policy_error(record.barrier)
		if not barrier_err.is_empty(): return barrier_err
	return ""


static func _spell_radius_hexes(spell: Dictionary, slot_level: int) -> int:
	var z := rule(spell)
	var transfer: Dictionary = z.get("room_zone_transfer", {}) if z.get("room_zone_transfer") is Dictionary else {}
	var base := int(transfer.get("radius_hexes", spell.get("area_radius", 0)))
	if base <= 0:
		for eff in spell.get("effects", []):
			if eff is Dictionary and str(eff.get("type", "")) == "area_selection":
				base = int(eff.get("radius", 0))
				break
	var upcast: Dictionary = spell.get("upcast", {}) if spell.get("upcast") is Dictionary else {}
	if upcast.has("area_radius_increase"):
		var start_level := int(upcast.get("starting_level", spell.get("level", 1)))
		base += maxi(0, slot_level - start_level) * int(upcast.get("area_radius_increase", 0))
	return maxi(0, base)


static func _compute_coords(cast: SpellCastContext, z: Dictionary, center: Vector2i, radius_hexes: int) -> Array[Vector2i]:
	var zones: CombatSpellZones = cast.areas
	var out: Array[Vector2i] = []
	if bool(z.get("aura_follow_caster", false)) and zones != null and zones.hex_grid != null:
		return Targeting.get_sphere_targets(center, maxi(1, radius_hexes), zones.hex_grid)
	if not cast.targets.is_empty():
		out.assign(cast.targets.duplicate())
		return out
	if zones == null or zones.hex_grid == null or not zones.hex_grid.has_tile(center):
		return out
	for eff in cast.spell.get("effects", []):
		if eff is Dictionary and str(eff.get("type", "")) == "area_selection":
			var shape := str(eff.get("shape", "sphere"))
			if shape == "square":
				return Targeting.get_square_targets(center, int(eff.get("size_feet", 10)), zones.hex_grid)
			if shape == "point":
				return [center]
			if shape == "sphere":
				return Targeting.get_sphere_targets(center, maxi(radius_hexes, int(eff.get("radius", 1))), zones.hex_grid)
	if radius_hexes > 0:
		return Targeting.get_sphere_targets(center, radius_hexes, zones.hex_grid)
	return [center]


static func _primary_damage_formula(caster: Character, spell: Dictionary, slot_level: int) -> String:
	var z := rule(spell)
	var hazard: Dictionary = z.get("room_hazard", {}) if z.get("room_hazard") is Dictionary else {}
	if hazard.has("damage"):
		var spec := {"damage": hazard.damage, "level": spell.get("level", 1), "upcast": hazard.get("upcast", spell.get("upcast", {}))}
		return SpellDamageRolls.spell_damage_formula(caster, spec, slot_level)
	for t in z.get("triggers", []):
		if t is Dictionary and t.has("damage"):
			var spec := {"damage": t.damage, "level": spell.get("level", 1), "upcast": t.get("upcast", spell.get("upcast", {}))}
			return SpellDamageRolls.spell_damage_formula(caster, spec, slot_level)
	if spell.has("damage"):
		return SpellDamageRolls.spell_damage_formula(caster, spell, slot_level)
	return ""


## Create the zone on the cast's area cells. Returns its source id ("" if none).
static func create(cast: SpellCastContext) -> String:
	var z := rule(cast.spell)
	var zones: CombatSpellZones = cast.areas
	if z.is_empty() or zones == null: return ""
	var origin: Vector2i = cast.players[cast.player_index].get("hex_position", Vector2i.ZERO) if cast.player_index >= 0 and cast.player_index < cast.players.size() else cast.target_coord
	var is_aura := bool(z.get("aura_follow_caster", false))
	var center: Vector2i = origin if is_aura else cast.target_coord
	var radius_hexes := _spell_radius_hexes(cast.spell, cast.slot_level_used)
	var coords := _compute_coords(cast, z, center, radius_hexes)
	if coords.is_empty(): return ""
	zones._spell_zone_serial += 1
	var spell_id := str(cast.spell.id)
	var source_id := "zone:%s:%s:%d" % [spell_id, cast.caster.character_id, zones._spell_zone_serial]
	var seconds := SpellEffects.parse_duration_seconds(cast.spell)
	if bool(cast.spell.get("_metamagic_extended", false)) and seconds > 0:
		seconds = mini(seconds * 2, 86400)
	var rounds := -1 if seconds < 0 or bool(z.get("outlasts_spell", false)) else maxi(1, int(ceil(seconds / 6.0)))
	if bool(cast.spell.get("concentration", false)):
		rounds = SpellEncounterLifecycle.captured_rounds(cast.caster, spell_id, rounds)
	var transfer: Dictionary = z.get("room_zone_transfer", {}) if z.get("room_zone_transfer") is Dictionary else {}
	var zone := {
		"source_id": source_id, "spell_id": spell_id, "caster_id": cast.caster.character_id, "shared_zone": true,
		"coords": coords, "center": center, "origin": origin, "direction": cast.target_coord,
		"radius_hexes": radius_hexes, "radius_feet": radius_hexes * 5,
		"concentration": bool(cast.spell.get("concentration", false)), "rounds_remaining": rounds,
		"save_dc": SpellPermissionRules.save_dc(cast.caster, cast.spell), "slot_level": cast.slot_level_used,
		"moved_turn": CombatAction.active_turn_serial, "triggered": {}, "granted": [], "turn_end": {},
		"aura_follow_caster": is_aura,
		"exempt_allies": bool(z.get("exempt_allies", false)),
		"airborne_exempt": bool(z.get("airborne_exempt", false)),
	}
	var damage_formula := _primary_damage_formula(cast.caster, cast.spell, cast.slot_level_used)
	if not damage_formula.is_empty():
		zone["damage_formula"] = damage_formula
	if z.get("attack_rider") is Dictionary:
		var ar: Dictionary = z.attack_rider
		zone["attack_damage_formula"] = SpellDamageRolls.spell_damage_formula(cast.caster, {"damage": ar.damage, "level": cast.spell.get("level", 1), "upcast": ar.get("upcast", {})}, cast.slot_level_used)
		zone["damage_type_choices"] = cast.spell.get("damage_type_choices", []).duplicate()
	if cast.spell.get("_zone_exempt_target_ids") is Array:
		# The caster designated creatures the zone leaves alone (replaces the ally default).
		zone["exempt_target_ids"] = cast.spell._zone_exempt_target_ids.map(func(id): return str(id))
	if str(cast.spell.get("_chosen_damage_type", "")) in cast.spell.get("damage_type_choices", []):
		zone["damage_type"] = str(cast.spell._chosen_damage_type)
	if is_heavily_obscured(cast.spell):
		zone["heavily_obscured"] = true
		zone["obscurement_kind"] = obscurement_kind(cast.spell)
	if z.get("side_hazard") is Dictionary:
		zone["dangerous_coords"] = _side_cells(zones, coords, origin, z.side_hazard)
	if transfer.has("height_feet"): zone["height_feet"] = int(transfer.height_feet)
	if transfer.has("dim_light"): zone["dim_light"] = bool(transfer.dim_light)
	if transfer.has("douses_exposed_flames"): zone["douses_exposed_flames"] = bool(transfer.douses_exposed_flames)
	if z.get("barrier") is Dictionary and not z.barrier.is_empty():
		var barrier_state := BarrierRules.create_barrier(source_id, cast.caster.character_id, z.barrier, coords, {
			"save_dc": int(zone.save_dc),
			"group_key": spell_id,
		})
		if bool(barrier_state.get("ok", false)):
			zone["barrier"] = barrier_state
	zones.active_spell_zones[source_id] = zone
	if str(cast.caster.concentrating_on.get("spell_id", "")) == spell_id:
		cast.caster.concentrating_on["%s_source_id" % spell_id] = source_id
		cast.caster.concentrating_on["duration_rounds_remaining"] = rounds
		if zones.tracker != null:
			cast.caster.concentrating_on["duration_started_round"] = zones.tracker.current_round
		if uses_save_marker(cast.spell):
			var effect_source := str(cast.caster.concentrating_on.get("effect_source", ""))
			if effect_source.is_empty():
				var marker := SpellEffects.begin_cast(cast.caster, cast.spell)
				effect_source = str(marker.get("source_id", ""))
				cast.caster.concentrating_on["effect_source"] = effect_source
				SpellEffects.records(cast.caster)[effect_source] = marker
			if SpellEffects.records(cast.caster).has(effect_source) and rounds > 0:
				SpellEffects.records(cast.caster)[effect_source]["remaining_seconds"] = rounds * 6
	_apply_area_flags(zones, zone)
	if bool(z.get("disperses_gas", false)): _disperse_gas(zones, zone)
	if bool(z.get("dispels_darkness", false)):
		var dispelled := SpellZoneTerrain.dispel_darkness_in_area(zones, coords)
		if dispelled > 0: zones.hud.add_log("%s dispels %d magical Darkness area%s." % [str(cast.spell.get("name", "The light")), dispelled, "" if dispelled == 1 else "s"])
	if str(zone.get("obscurement_kind", "")) == "magical_darkness":
		_disperse_lights_in_darkness(zones, zone)
	refresh_inside(zones)
	zones.hud.add_log("[color=olive]%s fills its area.[/color]" % str(cast.spell.get("name", "The spell")))
	if z.get("triggers", []).any(func(t): return "appear" in t.get("on", [])):
		for coord in coords:
			var occupant = zones._spell_target_at_hex(coord)
			if occupant != null: await _trigger_zone(zones, zone, occupant, coord, "appear")
		refresh_inside(zones)
	if "appear" in z.get("strike", {}).get("on", []):
		zone["spellcasting_ability"] = SpellPermissionRules.selected_ability(cast.spell, cast.caster.get_spellcasting_ability())
		await strike(zones, zone, str(cast.spell.get("_test_strike_target_id", "")))
	zones.refresh_grid.call()
	if zones.highlight_reachable.is_valid():
		zones.highlight_reachable.call()
	return source_id


## Cells within the side hazard's distance of the wall, on the chosen side of it.
static func _side_cells(zones: CombatSpellZones, wall: Array, caster_hex: Vector2i, side: Dictionary) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if zones == null or zones.hex_grid == null: return out
	var away := str(side.get("faces", "away_from_caster")) == "away_from_caster"
	for cell in wall:
		for candidate in Targeting.get_sphere_targets(cell, int(side.distance), zones.hex_grid):
			if candidate in wall or candidate in out: continue
			var nearest: Vector2i = wall[0]
			for w in wall:
				if HexUtils.get_distance(candidate, w) < HexUtils.get_distance(candidate, nearest): nearest = w
			var beyond := HexUtils.get_distance(caster_hex, candidate) - HexUtils.get_distance(caster_hex, nearest)
			if (away and beyond > 0) or (not away and beyond < 0): out.append(candidate)
	return out


static func _apply_area_flags(zones: CombatSpellZones, zone: Dictionary) -> void:
	if zones == null or zones.hex_grid == null: return
	var spell := DataLoader.get_spell(str(zone.get("spell_id", "")))
	var z := rule(spell)
	var source_id := str(zone.source_id)
	var cells: Array[Vector2i] = []
	cells.assign(zone.coords)
	zone["coords"] = cells
	zones.hex_grid.remove_difficult_terrain(source_id)
	if bool(z.get("difficult_terrain", false)) and not bool(z.get("exempt_allies", false)):
		zones.hex_grid.add_difficult_terrain(source_id, cells)
	zones.hex_grid.remove_movement_cost_override(source_id)
	if z.has("movement_cost_multiplier"):
		zones.hex_grid.add_movement_cost_override(source_id, cells, float(z.movement_cost_multiplier))
	var obs_kind := str(zone.get("obscurement_kind", obscurement_kind(spell)))
	if not obs_kind.is_empty():
		zone["obscurement_kind"] = obs_kind
		zone["heavily_obscured"] = true
		zones.hex_grid.obscurement_sources[source_id] = {"kind": obs_kind, "coords": zone.coords, "caster_id": zone.caster_id}


static func _disperse_gas(zones: CombatSpellZones, zone: Dictionary) -> void:
	for other_id in zones.active_spell_zones.keys().duplicate():
		var other: Dictionary = zones.active_spell_zones.get(other_id, {})
		if str(other_id) == str(zone.source_id): continue
		var other_spell := DataLoader.get_spell(str(other.get("spell_id", "")))
		if not bool(rule(other_spell).get("gas", false)): continue
		if other.get("coords", []).any(func(c): return c in zone.coords):
			zones.hud.add_log("[color=gray]%s disperses %s.[/color]" % [str(DataLoader.get_spell(str(zone.spell_id)).get("name", "The wind")), str(other_spell.get("name", "the gas"))])
			var caster := zones._spell_zone_caster(other)
			if caster != null and str(caster.concentrating_on.get("spell_id", "")) == str(other.spell_id): zones.end_concentration.call(caster)
			else: zones._remove_spell_zone(str(other_id))


static func is_magical_darkness_zone(zone: Dictionary) -> bool:
	if not zone is Dictionary or zone.is_empty(): return false
	if str(zone.get("obscurement_kind", "")) == "magical_darkness": return true
	var spell := DataLoader.get_spell(str(zone.get("spell_id", "")))
	if obscurement_kind(spell) == "magical_darkness": return true
	return str(zone.get("spell_id", "")) == "darkness"


static func is_fog_area(area: Dictionary) -> bool:
	if not area is Dictionary or area.is_empty(): return false
	if str(area.get("obscurement_kind", "")) == "fog": return true
	var spell := DataLoader.get_spell(str(area.get("spell_id", "")))
	var z := rule(spell)
	if obscurement_kind(spell) == "fog" and bool(z.get("gas", false)): return true
	return str(area.get("spell_id", "")) == "fog_cloud"


static func _disperse_lights_in_darkness(zones: CombatSpellZones, zone: Dictionary) -> void:
	if zones == null: return
	var center: Vector2i = zone.get("center", Vector2i.ZERO)
	var radius_hexes := int(zone.get("radius_hexes", 0))
	for caster_id in zones.light_spell_markers.keys().duplicate():
		var marker: Dictionary = zones.light_spell_markers[caster_id]
		var position: Array = marker.get("position", [0, 0])
		var light_center := Vector2i(int(position[0]), int(position[1]))
		if SpellZoneTerrain.light_is_dispersed_by_darkness(zones.active_spell_zones, light_center, LightRules.DIM_RADIUS_HEXES):
			zones.light_spell_markers.erase(caster_id)
	for caster_id in zones.produce_flame_markers.keys().duplicate():
		var flame: Dictionary = zones.produce_flame_markers[caster_id]
		var flame_position: Array = flame.get("position", [0, 0])
		var flame_center := Vector2i(int(flame_position[0]), int(flame_position[1]))
		if HexUtils.get_distance(center, flame_center) <= radius_hexes + ProduceFlameRules.DIM_LIGHT_RADIUS_HEXES:
			zones.produce_flame_markers.erase(caster_id)
	for caster_id in zones.dancing_light_sets.keys().duplicate():
		var light_set: Dictionary = zones.dancing_light_sets[caster_id]
		var overlaps := false
		for position_value in light_set.get("positions", []):
			var dancing_light_center := Vector2i(int(position_value[0]), int(position_value[1]))
			if HexUtils.get_distance(center, dancing_light_center) <= radius_hexes + DancingLightsRules.DIM_LIGHT_RADIUS_HEXES:
				overlaps = true
				break
		if overlaps:
			var light_caster := zones._spell_zone_caster({"caster_id": str(caster_id)})
			if light_caster != null and SpellCastMarkers.marker_kind(str(light_caster.concentrating_on.get("spell_id", ""))) == "floating_lights":
				zones.end_concentration.call(light_caster)
			else:
				zones.dancing_light_sets.erase(caster_id)


## Light a shared zone sheds from its center, as {bright, dim} radii in hexes.
static func light_hexes(zone: Dictionary) -> Dictionary:
	if not bool(zone.get("shared_zone", false)): return {}
	var light: Variant = rule(DataLoader.get_spell(str(zone.get("spell_id", "")))).get("light")
	if not light is Dictionary: return {}
	return {"bright": int(ceil(int(light.bright_feet) / 5.0)), "dim": int(ceil(int(light.dim_feet) / 5.0))}


## Creatures the zone leaves alone: the caster's designations when it made them,
## otherwise its allies for an exempt_allies zone.
static func _unaffected(zones: CombatSpellZones, zone: Dictionary, z: Dictionary, target) -> bool:
	if bool(z.get("allies_only", false)) and not _is_ally_of_caster(zones, zone, target):
		return true
	if zone.get("exempt_target_ids") is Array:
		return zones._spell_zone_target_id(target) in zone.exempt_target_ids
	return bool(zone.get("exempt_allies", z.get("exempt_allies", false))) and _is_ally_of_caster(zones, zone, target)


## Conditions an `until_zone_ends` trigger grants (what the zone "holds" a creature with).
static func _held_condition_names(z: Dictionary) -> Array[String]:
	var names: Array[String] = []
	for t in z.get("triggers", []):
		if str(t.get("condition_lasts", "")) == "until_zone_ends":
			for c in _conditions(t):
				if c not in names: names.append(c)
	return names


## Creatures currently held by this zone (holding one of its until_zone_ends conditions from it).
static func _held_conditions(zones: CombatSpellZones, zone: Dictionary, z: Dictionary) -> Array:
	var names := _held_condition_names(z)
	var out: Array = []
	if names.is_empty(): return out
	for target in zones._spell_effect_targets():
		if target is Dictionary and not bool(target.get("is_alive", true)): continue
		if target is Character and not target.is_alive: continue
		for c in names:
			if zones._has_spell_condition_source(target, str(zone.source_id), c):
				out.append(target)
				break
	return out


## True when the caster's concentration spell is a zone that lets it take the
## Disengage action as a Bonus Action (`caster_bonus_disengage`).
static func grants_bonus_disengage(caster: Character) -> bool:
	if caster == null or caster.concentrating_on.is_empty(): return false
	return bool(rule(DataLoader.get_spell(str(caster.concentrating_on.get("spell_id", "")))).get("caster_bonus_disengage", false))


## True when a `halves_speed` zone makes this creature pay double to move at `coord`.
static func halves_speed_at(zones: CombatSpellZones, target, coord: Vector2i) -> bool:
	if zones == null or target == null: return false
	for zone in zones.active_spell_zones.values():
		if not bool(zone.get("shared_zone", false)) or coord not in zone.get("coords", []): continue
		var z := rule(DataLoader.get_spell(str(zone.get("spell_id", ""))))
		if bool(z.get("halves_speed", false)) and not _unaffected(zones, zone, z, target): return true
	return false


static func _is_ally_of_caster(zones: CombatSpellZones, zone: Dictionary, target) -> bool:
	if target == null: return false
	var caster := zones._spell_zone_caster(zone) if zones != null else null
	if target is Character:
		if caster != null and target == caster: return true
		if zones != null and caster != null:
			var caster_is_player := zones.player_entities.any(func(e): return e.get("character") == caster)
			var target_is_player := zones.player_entities.any(func(e): return e.get("character") == target)
			return caster_is_player and target_is_player
	return false


static func _zone_area_condition(z: Dictionary) -> String:
	var transfer: Variant = z.get("room_zone_transfer", null)
	return str(transfer.get("area_condition", "")) if transfer is Dictionary else ""


## Cleanup when the zone ends: its granted conditions end with it.
static func on_removed(zones: CombatSpellZones, zone: Dictionary) -> void:
	var strike_condition := str(rule(DataLoader.get_spell(str(zone.get("spell_id", "")))).get("strike", {}).get("condition", ""))
	if not strike_condition.is_empty():
		for target in zone.get("frightened_targets", []): CombatAction.remove_condition_source(target, str(zone.source_id), [strike_condition])
	var z := rule(DataLoader.get_spell(str(zone.get("spell_id", ""))))
	var conditions: Array = z.get("conditions_inside", []).duplicate()
	var area_cond := _zone_area_condition(z)
	if not area_cond.is_empty() and area_cond not in conditions:
		conditions.append(area_cond)
	for trigger in z.get("triggers", []):
		if str(trigger.get("condition_lasts", "")) != "persistent":
			conditions.append_array(_conditions(trigger))
		if bool(trigger.get("locks_shape_shift", false)): conditions.append("shape_shift_locked")
	if z.get("caster_near") is Dictionary: conditions.append(str(z.caster_near.condition))
	for target in zones._spell_effect_targets():
		if not conditions.is_empty():
			CombatAction.remove_condition_source(target, str(zone.source_id), conditions)


## Conditions while inside (and trigger conditions that last while inside) follow positions.
static func refresh_inside(zones: CombatSpellZones) -> void:
	if zones == null: return
	for zone in zones.active_spell_zones.values():
		if not bool(zone.get("shared_zone", false)): continue
		var z := rule(DataLoader.get_spell(str(zone.spell_id)))
		var inside_conditions: Array = z.get("conditions_inside", []).duplicate()
		var area_cond := _zone_area_condition(z)
		if not area_cond.is_empty() and area_cond not in inside_conditions:
			inside_conditions.append(area_cond)
		var lasting: Array = []
		for trigger in z.get("triggers", []):
			if str(trigger.get("condition_lasts", "")) == "while_inside": lasting.append_array(_conditions(trigger))
			if bool(trigger.get("locks_shape_shift", false)): lasting.append("shape_shift_locked")
		if z.get("caster_near") is Dictionary:
			var near_caster := zones._spell_zone_caster(zone)
			if near_caster != null:
				var near_condition := str(z.caster_near.condition)
				if HexUtils.get_distance(zones._spell_zone_target_hex(near_caster), zone.center) <= int(z.caster_near.within):
					CombatAction.apply_condition(near_caster, near_condition, -1, str(zone.source_id))
				else:
					CombatAction.remove_condition_source(near_caster, str(zone.source_id), [near_condition])
		for target in zones._spell_effect_targets():
			var inside: bool = zones._spell_zone_target_hex(target) in zone.coords
			var exempt := _unaffected(zones, zone, z, target)
			for condition in inside_conditions:
				if inside and not exempt:
					CombatAction.apply_condition(target, str(condition), -1, str(zone.source_id))
				else:
					CombatAction.remove_condition_source(target, str(zone.source_id), [str(condition)])
			if (not inside or exempt) and not lasting.is_empty():
				CombatAction.remove_condition_source(target, str(zone.source_id), lasting)


## Follow a moving caster for any `aura_follow_caster` shared zones.
static func follow_caster(zones: CombatSpellZones, target, from_hex: Vector2i, to_hex: Vector2i) -> Array[Dictionary]:
	var results: Array[Dictionary] = []
	if zones == null or from_hex == to_hex or not target is Character: return results
	for zone in zones.active_spell_zones.values().duplicate():
		if not bool(zone.get("shared_zone", false)): continue
		var caster := zones._spell_zone_caster(zone)
		if caster != target: continue
		zone["caster_moved_turn"] = CombatAction.active_turn_serial
		if not bool(zone.get("aura_follow_caster", false)):
			refresh_inside(zones)
			continue
		if zones._repel_forced_through(zone, caster, from_hex, to_hex):
			# Moving would shove a held-back creature through the edge: the spell ends.
			zones.hud.add_log("[color=yellow]%s collapses as %s pushes it into a creature.[/color]" % [str(DataLoader.get_spell(str(zone.spell_id)).get("name", "The zone")), caster.character_name])
			zones.end_concentration.call(caster)
			continue
		var old_coords: Array = zone.get("coords", []).duplicate()
		var radius := maxi(1, int(zone.get("radius_hexes", 3)))
		var new_coords := Targeting.get_sphere_targets(to_hex, radius, zones.hex_grid)
		zone["center"] = to_hex
		zone["origin"] = to_hex
		zone["coords"] = new_coords
		_apply_area_flags(zones, zone)
		var spell := DataLoader.get_spell(str(zone.spell_id))
		var z := rule(spell)
		for coord in new_coords:
			if coord in old_coords: continue
			var occupant = zones._spell_target_at_hex(coord)
			if occupant == null or _unaffected(zones, zone, z, occupant): continue
			var occupant_id := zones._spell_zone_target_id(occupant)
			for index in z.get("triggers", []).size():
				var t: Dictionary = z.triggers[index]
				if "enter" not in t.on: continue
				var key := "%s:%d" % [occupant_id, index]
				if str(zone.triggered.get(key, "")) == zones._current_spell_trigger_turn(): continue
				zone.triggered[key] = zones._current_spell_trigger_turn()
				results.append(await _resolve(zones, zone, spell, t, occupant))
		refresh_inside(zones)
	return results


## Resolve this zone event for one creature (entry, movement step, or turn boundary).
static func trigger(zones: CombatSpellZones, target, coord: Vector2i, event: String, airborne: bool = false) -> Array[Dictionary]:
	var results: Array[Dictionary] = []
	for zone in zones.active_spell_zones.values().duplicate():
		if not bool(zone.get("shared_zone", false)): continue
		results.append_array(await _trigger_zone(zones, zone, target, coord, event, airborne))
	return results


static func _trigger_zone(zones: CombatSpellZones, zone: Dictionary, target, coord: Vector2i, event: String, airborne: bool = false) -> Array[Dictionary]:
	var results: Array[Dictionary] = []
	var spell := DataLoader.get_spell(str(zone.spell_id))
	var z := rule(spell)
	if airborne and event == "enter" and bool(zone.get("airborne_exempt", z.get("airborne_exempt", false))):
		return results
	if _unaffected(zones, zone, z, target):
		return results
	var target_id := zones._spell_zone_target_id(target)
	if event == "end_turn":
		var expiring: Array = zone.turn_end.get(target_id, [])
		if not expiring.is_empty():
			CombatAction.remove_condition_source(target, str(zone.source_id), expiring)
			zone.turn_end.erase(target_id)
	# Who the zone holds as this event starts (a hold made now waits for a later turn).
	var held := _held_conditions(zones, zone, z)
	for index in z.get("triggers", []).size():
		var t: Dictionary = z.triggers[index]
		if event not in t.on: continue
		if t.has("affects") and (str(t.affects) == "allies") != _is_ally_of_caster(zones, zone, target): continue
		if bool(t.get("unless_zone_holds", false)) and not held.is_empty(): continue
		var holds_target := held.any(func(h): return h == target)
		if bool(t.get("only_if_held", false)) and not holds_target: continue
		var reach_ok: bool = true if bool(t.get("only_if_held", false)) else (coord in zone.get("dangerous_coords", []) if bool(t.get("side", false)) else HexUtils.get_distance(coord, zone.center) <= int(t.near) if t.has("near") else coord in zone.coords)
		if not reach_ok: continue
		if event != "move":
			# The first time per turn for each creature (entering and starting/ending share it).
			var key := "%s:%d" % [target_id, index]
			if str(zone.triggered.get(key, "")) == zones._current_spell_trigger_turn(): continue
			zone.triggered[key] = zones._current_spell_trigger_turn()
		results.append(await _resolve(zones, zone, spell, t, target))
	return results


## Shared `drift` zones the caster owns move directly away from it at the start
## of its turn; a creature whose space the zone moves into triggers `enter`.
## True when a shared zone that occupies its space sits at `coord`.
static func space_taken(zones: CombatSpellZones, coord: Vector2i) -> bool:
	for zone in zones.active_spell_zones.values():
		if bool(zone.get("shared_zone", false)) and zone.get("center") == coord and bool(rule(DataLoader.get_spell(str(zone.spell_id))).get("occupies_space", false)): return true
	return false


## The zone's spirit attacks one creature the caster picks within its reach.
static func strike(zones: CombatSpellZones, zone: Dictionary, chosen_id: String = "") -> Dictionary:
	var spell := DataLoader.get_spell(str(zone.spell_id))
	var st: Dictionary = rule(spell).get("strike", {})
	var caster := zones._spell_zone_caster(zone)
	if st.is_empty() or caster == null: return {}
	var targets := zones._spell_targets_within(zone.center, int(st.reach)).filter(func(t): return str(t.id) != caster.character_id)
	if targets.is_empty(): return {}
	var target_id := chosen_id if targets.any(func(t): return str(t.id) == chosen_id) else str(targets[0].id)
	if targets.size() > 1 and target_id != chosen_id:
		target_id = await zones.hud.request_zone_strike_target(targets, str(spell.get("name", "The spirit")))
	var target = zones._spell_zone_target_by_id(target_id)
	if target == null: return {}
	var attack := spell.duplicate(true)
	for key in ["execution", "zone", "effects", "area_radius", "requires_unoccupied_space", "area_height_feet"]: attack.erase(key)
	attack["target"] = "single"
	attack["attack_type"] = str(st.attack)
	attack["damage"] = str(st.damage)
	attack["damage_type"] = str(st.damage_type)
	if st.has("upcast"): attack["upcast"] = st.upcast
	attack["_skip_counterspell"] = true
	attack["_spellcasting_ability"] = str(zone.get("spellcasting_ability", caster.get_spellcasting_ability()))
	if bool(st.get("adds_ability_mod", false)):
		attack["_spell_damage_bonus_override"] = caster.ability_scores.get_ability_modifier(attack["_spellcasting_ability"])
	return await SpellZoneConjurations._resolve_conjure_fey_attack(zones, zone, target, attack, str(st.get("condition", "")))


## Conditions a zone strike added end at the start of the caster's next turn.
static func expire_strike_conditions(zones: CombatSpellZones, caster: Character) -> void:
	for zone in zones.active_spell_zones.values():
		if not bool(zone.get("shared_zone", false)) or str(zone.get("caster_id", "")) != caster.character_id: continue
		var condition := str(rule(DataLoader.get_spell(str(zone.spell_id))).get("strike", {}).get("condition", ""))
		for target in zone.get("frightened_targets", []):
			if not condition.is_empty(): CombatAction.remove_condition_source(target, str(zone.source_id), [condition])
		zone["frightened_targets"] = []


static func drift_for_caster(zones: CombatSpellZones, caster: Character, caster_hex: Vector2i) -> void:
	for zone in zones.active_spell_zones.values().duplicate():
		if not bool(zone.get("shared_zone", false)) or str(zone.get("caster_id", "")) != caster.character_id: continue
		var spell := DataLoader.get_spell(str(zone.spell_id))
		var drift: Dictionary = rule(spell).get("drift", {})
		if drift.is_empty(): continue
		var turn := zones._current_spell_trigger_turn()
		if str(zone.get("last_move_turn", "")) == turn: continue
		var center: Vector2i = zone.center
		var destination := center
		var best := HexUtils.get_distance(caster_hex, center)
		for direction in HexUtils.DIRECTIONS:
			var candidate: Vector2i = center + direction * int(drift.distance)
			if HexUtils.get_distance(caster_hex, candidate) > best:
				best = HexUtils.get_distance(caster_hex, candidate)
				destination = candidate
		var old_coords: Array = zone.coords.duplicate()
		var shift: Vector2i = destination - center
		zone["center"] = destination
		zone["coords"] = zone.coords.map(func(c): return c + shift)
		zone["last_move_turn"] = turn
		_apply_area_flags(zones, zone)
		zones.hud.add_log("[color=olive]%s drifts %d feet away from %s.[/color]" % [str(spell.get("name", "The zone")), int(drift.distance) * 5, caster.character_name])
		for coord in zone.coords:
			if coord in old_coords: continue
			var occupant = zones._spell_target_at_hex(coord)
			if occupant != null: await _trigger_zone(zones, zone, occupant, coord, "enter")
		refresh_inside(zones)
	zones.refresh_grid.call()


static func _resolve(zones: CombatSpellZones, zone: Dictionary, spell: Dictionary, t: Dictionary, target) -> Dictionary:
	var caster := zones._spell_zone_caster(zone)
	if caster == null: return {}
	var target_name: String = target.character_name if target is Character else str(target.get("name", "The creature"))
	var spell_name := str(spell.get("name", "the zone"))
	var dc := int(zone.save_dc)
	var result := {"success": true, "saved": false, "spell_id": str(zone.spell_id)}
	if t.has("heal"):
		# Healing triggers: a living creature regains Hit Points (at_zero_hp: only at 0 HP).
		var current: int = target.current_hp if target is Character else int(target.get("current_hp", 0))
		var living: bool = (target.is_alive or target.death_save_failures < 3) if target is Character else bool(target.get("is_alive", true))
		if not living or (bool(t.get("at_zero_hp", false)) and current > 0): return {}
		var amount := int(t.heal) if not t.heal is String else int(Dice.parse_dice_details(SpellDamageRolls.spell_damage_formula(caster, {"damage": t.heal, "level": spell.get("level", 1), "upcast": t.get("upcast", {})}, int(zone.slot_level)), {}, caster).get("final_total", 0))
		if bool(t.get("heal_adds_ability_mod", false)):
			amount += caster.ability_scores.get_ability_modifier(str(zone.get("spellcasting_ability", caster.get_spellcasting_ability())))
		amount = maxi(0, amount)
		var restored: int = 0
		if target is Character:
			restored = target.heal(amount)
		elif not CombatAction.is_healing_suppressed(target):
			var before := int(target.get("current_hp", 0))
			target["current_hp"] = mini(int(target.get("max_hp", before)), before + amount)
			restored = int(target.current_hp) - before
		if restored > 0:
			zones.hud.add_log("[color=green]%s restores %d Hit Point%s to %s.[/color]" % [spell_name, restored, "" if restored == 1 else "s", target_name])
		result["healing"] = restored
		zones.refresh_grid.call()
		return result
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
	var was_shape_shifted := target is Character and ActorProjectionRules.is_shape_shifted(target)
	if t.has("damage") and not (saved and not bool(t.get("half_on_save", false))):
		var formula := SpellDamageRolls.spell_damage_formula(caster, {"damage": t.damage, "level": spell.get("level", 1), "upcast": t.get("upcast", spell.get("upcast", {}))}, int(zone.slot_level))
		var amount := int(Dice.parse_dice_details(formula, {}, caster).get("final_total", 0))
		if saved: amount = int(floor(amount / 2.0))
		var damage_type := str(zone.get("damage_type", t.damage_type))
		var damage_result := CombatAction.resolve_spell_damage_occurrence(target, amount, damage_type, caster)
		var dealt := int(damage_result.get("resolved", 0))
		result["damage"] = dealt
		zones.hud.add_log("[color=red]%s takes %d %s damage from %s.[/color]" % [target_name, dealt, damage_type.capitalize(), spell_name])
		if target is Character:
			if dealt > 0: await zones.check_concentration.call(target, dealt)
			if not target.is_alive: zones.end_concentration.call(target)
		elif int(target.get("current_hp", 0)) <= 0 and bool(target.get("is_alive", true)):
			target["is_alive"] = false
			zones.tracker.remove_combatant(str(target.get("id", "")))
			zones.enemy_defeated.call(target, caster)
	if saved and bool(t.get("releases_on_save", false)):
		CombatAction.remove_condition_source(target, str(zone.source_id), _held_condition_names(rule(spell)))
		zones.hud.add_log("%s breaks free of %s." % [target_name, spell_name])
	if not saved and t.has("condition"):
		var lasts := str(t.get("condition_lasts", "while_inside"))
		for condition in _conditions(t):
			if lasts == "persistent":
				CombatAction.apply_condition(target, condition, 99)
			else:
				CombatAction.apply_condition(target, condition, -1, str(zone.source_id))
				if lasts == "turn_end":
					var target_id := zones._spell_zone_target_id(target)
					var list: Array = zone.turn_end.get(target_id, [])
					if condition not in list: list.append(condition)
					zone.turn_end[target_id] = list
		zones.hud.add_log("%s is %s." % [target_name, " and ".join(_conditions(t))])
	if not saved and t.has("push"):
		_push(zones, zone, target, int(t.push))
	if not saved and bool(t.get("locks_shape_shift", false)) and was_shape_shifted:
		# A shape-shifted creature reverts and can't shape-shift again until it leaves.
		ActorProjectionRules.end_shape(target)
		CombatAction.apply_condition(target, "shape_shift_locked", -1, str(zone.source_id))
		zones.hud.add_log("[color=yellow]%s reverts to its true form and can't shape-shift until it leaves %s.[/color]" % [target_name, spell_name])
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


## Extra movement cost for enemies in `exempt_allies` difficult-terrain shared zones.
static func enemy_extra_movement_cost(zones: CombatSpellZones, coord: Vector2i, mover_id: String = "") -> float:
	if zones == null: return 0.0
	for zone in zones.active_spell_zones.values():
		if not bool(zone.get("shared_zone", false)): continue
		var z := rule(DataLoader.get_spell(str(zone.get("spell_id", ""))))
		if not bool(z.get("difficult_terrain", false)) or not bool(zone.get("exempt_allies", z.get("exempt_allies", false))):
			continue
		if coord not in zone.get("coords", []): continue
		var is_ally := false
		for entity in zones.player_entities:
			var ch: Character = entity.get("character")
			if ch != null and ch.character_id == mover_id:
				is_ally = true
				break
		if zone.get("exempt_target_ids") is Array: is_ally = mover_id in zone.exempt_target_ids
		if not is_ally:
			return 1.0
	return 0.0


# --- Moving / redirecting ----------------------------------------------------

## The caster's movable zone (from its current Concentration), else {}.
static func movable_for(zones: CombatSpellZones, caster: Character) -> Dictionary:
	if zones == null or caster == null: return {}
	var spell_id := str(caster.concentrating_on.get("spell_id", ""))
	var zone: Dictionary = zones.active_spell_zones.get(str(caster.concentrating_on.get("%s_source_id" % spell_id, "")), {})
	if not bool(zone.get("shared_zone", false)): return {}
	var m: Dictionary = rule(DataLoader.get_spell(spell_id)).get("move", {})
	if m.is_empty(): return {}
	if str(m.get("action_cost", "")) == "after_caster_moves":
		# Free, once per turn, after the caster has moved this turn.
		var serial := CombatAction.active_turn_serial
		return zone if int(zone.get("caster_moved_turn", -1)) == serial and int(zone.get("caster_move_used_turn", -1)) != serial else {}
	if not bool(m.get("same_turn", false)) and int(zone.get("moved_turn", -1)) == CombatAction.active_turn_serial: return {}
	return zone


## True when the caster concentrates on a shared zone (legacy native zone UI stays hidden).
static func concentration_is_shared(caster: Character) -> bool:
	var zones := host()
	if zones == null or caster == null: return false
	var spell_id := str(caster.concentrating_on.get("spell_id", ""))
	return bool(zones.active_spell_zones.get(str(caster.concentrating_on.get("%s_source_id" % spell_id, "")), {}).get("shared_zone", false))


static func move_cost(zone: Dictionary) -> String:
	var cost := str(rule(DataLoader.get_spell(str(zone.spell_id))).get("move", {}).get("action_cost", "bonus_action"))
	if cost == "after_caster_moves": return "free"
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
		if bool(rule(spell).get("occupies_space", false)) and zones.occupied_by_creature_or_space(destination): return ""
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
		var old_coords: Array = zone.coords.duplicate()
		zone["center"] = stop
		zone["coords"] = zone.coords.map(func(c): return c + shift)
		if not bool(m.get("ram", false)):
			# The area moving into a creature's space counts as the creature entering it.
			for coord in zone.coords:
				if coord in old_coords: continue
				var occupant = zones._spell_target_at_hex(coord)
				if occupant != null: await _trigger_zone(zones, zone, occupant, coord, "enter")
	zone["moved_turn"] = CombatAction.active_turn_serial
	if str(m.get("action_cost", "")) == "after_caster_moves": zone["caster_move_used_turn"] = CombatAction.active_turn_serial
	_apply_area_flags(zones, zone)
	if bool(rule(spell).get("disperses_gas", false)): _disperse_gas(zones, zone)
	refresh_inside(zones)
	if "moved" in rule(spell).get("strike", {}).get("on", []): await strike(zones, zone)
	zones.refresh_grid.call()
	return "%s %s." % [str(spell.get("name", "The zone")), "changes direction" if bool(m.get("redirect", false)) else "moves"]


# --- Room <-> Combat Persistence & Local Room Hazards ------------------------

static func _character_by_id(players: Array, character_id: String) -> Character:
	if character_id.is_empty(): return null
	for player in players:
		var character: Character = player.get("character") if player is Dictionary else player as Character
		if character != null and character.character_id == character_id:
			return character
	return null


static func _derive_room_hazard(spell: Dictionary) -> Dictionary:
	var z := rule(spell)
	if z.get("room_hazard") is Dictionary and not z.room_hazard.is_empty():
		return z.room_hazard.duplicate(true)
	for t in z.get("triggers", []):
		if not t is Dictionary: continue
		if not (t.has("damage") or t.has("condition")): continue
		var h: Dictionary = {"on": t.get("on", ["enter", "end_turn"]).duplicate()}
		if t.has("save"): h["save"] = str(t.save)
		if t.has("damage"):
			h["damage"] = str(t.damage)
			h["damage_type"] = str(t.damage_type)
			if t.has("half_on_save"): h["half_on_save"] = bool(t.half_on_save)
			if t.has("upcast"): h["upcast"] = t.upcast.duplicate(true)
		if t.has("condition"):
			h["condition"] = t.condition
			h["condition_uses_source"] = str(t.get("condition_lasts", "")) != "persistent"
		if bool(t.get("locks_shape_shift", false)):
			h["locks_shape_shift"] = true
		if bool(t.get("releases_on_save", false)):
			h["releases_on_save"] = true
		return h
	return {}


## Transfer a live combat zone into the saved local room state.
static func capture_to_room(state: Dictionary, players: Array, zone: Dictionary, source_id: String) -> Dictionary:
	if state.is_empty() or zone.is_empty(): return {"success": false, "message": "Missing room or zone."}
	var spell_id := str(zone.get("spell_id", ""))
	var spell := DataLoader.get_spell(spell_id)
	var z := rule(spell)
	if z.is_empty() or not persists_in_room(spell):
		return {"success": false, "message": "Spell zone does not persist in rooms."}
	var remaining_seconds := maxi(0, int(zone.get("rounds_remaining", 0)) * 6)
	if remaining_seconds <= 0:
		return {"success": false, "message": "Zone has no remaining duration."}
	var caster_id := str(zone.get("caster_id", ""))
	var caster := _character_by_id(players, caster_id)
	if caster == null:
		return {"success": false, "message": "Caster not found."}
	var requires_concentration := bool(zone.get("concentration", bool(spell.get("concentration", false))))
	if requires_concentration and (str(caster.concentrating_on.get("spell_id", "")) != spell_id or str(caster.concentrating_on.get("%s_source_id" % spell_id, "")) != source_id):
		return {"success": false, "message": "Caster is not concentrating on this zone."}
	if requires_concentration:
		var effect_source := str(caster.concentrating_on.get("effect_source", ""))
		if effect_source.is_empty():
			var marker := SpellEffects.begin_cast(caster, spell)
			effect_source = str(marker["source_id"])
			SpellEffects.records(caster)[effect_source] = marker
			caster.concentrating_on["effect_source"] = effect_source
		if SpellEffects.records(caster).has(effect_source):
			SpellEffects.records(caster)[effect_source]["remaining_seconds"] = remaining_seconds
	LocalRoomAreas.remove_concentration(state, caster_id, spell_id, source_id)
	var transfer: Dictionary = z.get("room_zone_transfer", {}) if z.get("room_zone_transfer") is Dictionary else {}
	var center: Vector2i = zone.get("center", Vector2i.ZERO)
	var radius_hexes := int(zone.get("radius_hexes", _spell_radius_hexes(spell, int(zone.get("slot_level", spell.get("level", 1))))))
	var details: Dictionary = {
		"concentration_source_id": source_id,
		"shared_zone": true,
	}
	var footprint_mode := str(transfer.get("footprint_mode", "coords"))
	if footprint_mode != "radius":
		details["requires_concentration"] = requires_concentration
		var footprint: Array = []
		for cell in zone.get("coords", []):
			if cell is Vector2i:
				footprint.append([cell.x, cell.y])
		if not footprint.is_empty():
			details["footprint"] = footprint
	if zone.has("dangerous_coords"):
		var dangerous_footprint: Array = []
		for cell in zone.get("dangerous_coords", []):
			if cell is Vector2i:
				dangerous_footprint.append([cell.x, cell.y])
		if not dangerous_footprint.is_empty():
			details["dangerous_footprint"] = dangerous_footprint
	if bool(z.get("difficult_terrain", false)):
		details["difficult_terrain"] = true
	if is_heavily_obscured(spell):
		details["heavily_obscured"] = true
		details["obscurement_kind"] = str(zone.get("obscurement_kind", obscurement_kind(spell)))
	var hazard := _derive_room_hazard(spell)
	if not hazard.is_empty():
		details["room_hazard"] = hazard
	if hazard.has("save") or z.has("escape_check"):
		details["save_dc"] = int(zone.get("save_dc", SpellPermissionRules.save_dc(caster, spell)))
	var has_damage := hazard.has("damage") or spell.has("damage")
	if has_damage:
		details["slot_level"] = int(zone.get("slot_level", spell.get("level", 1)))
		var damage_formula := str(zone.get("damage_formula", _primary_damage_formula(caster, spell, int(zone.get("slot_level", spell.get("level", 1))))))
		if not damage_formula.is_empty():
			details["damage_formula"] = damage_formula
	if transfer.has("height_feet"):
		details["height_feet"] = int(zone.get("height_feet", transfer.get("height_feet", 40)))
	if bool(transfer.get("dim_light", false)):
		details["dim_light"] = true
	if bool(transfer.get("douses_exposed_flames", false)):
		details["douses_exposed_flames"] = true
	if bool(zone.get("aura_follow_caster", z.get("aura_follow_caster", false))):
		details["aura_follow_caster"] = true
	if bool(zone.get("exempt_allies", z.get("exempt_allies", false))):
		details["exempt_allies"] = true
	if bool(zone.get("airborne_exempt", z.get("airborne_exempt", false))):
		details["airborne_exempt"] = true
	var barrier_spec := barrier_rule(spell)
	if not barrier_spec.is_empty():
		details["barrier"] = barrier_spec.duplicate(true)
	var trigger_limit := int(transfer.get("trigger_limit", hazard.get("trigger_limit", 100 if not hazard.is_empty() else 1)))
	var result := LocalRoomAreas.add(state, spell_id, caster_id, center, radius_hexes, remaining_seconds, trigger_limit, details)
	if result.get("success", false) and bool(details.get("douses_exposed_flames", false)):
		for object in state.get("objects", []):
			if object is Dictionary and bool(object.get("burning", false)) and LocalRoomAreas.contains(result["area"], LocalRoomRules.coord(object.get("position", [0, 0]))):
				object["burning"] = false
				object.erase("burning_next_tick_seconds")
	return result


## Restore a saved room area back into an encounter's combat zone dictionary.
static func restore_from_room(state: Dictionary, players: Array, area: Dictionary, now: int) -> Dictionary:
	if state.is_empty() or not area is Dictionary: return {}
	var spell_id := str(area.get("spell_id", ""))
	var spell := DataLoader.get_spell(spell_id)
	var z := rule(spell)
	if not bool(area.get("shared_zone", false)) and not persists_in_room(spell):
		return {}
	var caster_id := str(area.get("caster_id", ""))
	var source_id := str(area.get("concentration_source_id", ""))
	var caster := _character_by_id(players, caster_id)
	var requires_concentration := bool(area.get("requires_concentration", bool(spell.get("concentration", true))))
	if caster == null or source_id.is_empty():
		return {}
	if requires_concentration and (str(caster.concentrating_on.get("spell_id", "")) != spell_id or str(caster.concentrating_on.get("%s_source_id" % spell_id, "")) != source_id):
		return {}
	var remaining_seconds := int(area.get("expires_at_seconds", 0)) - now
	if remaining_seconds <= 0:
		return {}
	var center := LocalRoomRules.coord(area.get("center", [0, 0]))
	var radius := int(area.get("radius_hexes", 0))
	var coords: Array[Vector2i] = []
	if area.has("footprint"):
		for cell in area.get("footprint", []):
			var cell_coord := LocalRoomRules.coord(cell)
			if state.get("cells", []).any(func(room_cell): return LocalRoomRules.coord(room_cell) == cell_coord):
				coords.append(cell_coord)
	else:
		for cell in state.get("cells", []):
			var cell_coord := LocalRoomRules.coord(cell)
			if HexUtils.get_distance(center, cell_coord) <= radius:
				coords.append(cell_coord)
	if coords.is_empty():
		return {}
	if requires_concentration:
		var effect_source := str(caster.concentrating_on.get("effect_source", ""))
		if SpellEffects.records(caster).has(effect_source):
			SpellEffects.records(caster)[effect_source]["remaining_seconds"] = remaining_seconds
	var zone := {
		"source_id": source_id,
		"spell_id": spell_id,
		"caster_id": caster_id,
		"shared_zone": true,
		"center": center,
		"origin": center,
		"direction": center,
		"coords": coords,
		"radius_hexes": radius,
		"radius_feet": radius * 5,
		"concentration": requires_concentration,
		"rounds_remaining": maxi(1, int(ceil(float(remaining_seconds) / 6.0))),
		"save_dc": int(area.get("save_dc", SpellPermissionRules.save_dc(caster, spell))),
		"slot_level": int(area.get("slot_level", spell.get("level", 1))),
		"moved_turn": CombatAction.active_turn_serial,
		"triggered": {},
		"granted": [],
		"turn_end": {},
		"aura_follow_caster": bool(area.get("aura_follow_caster", z.get("aura_follow_caster", false))),
		"exempt_allies": bool(area.get("exempt_allies", z.get("exempt_allies", false))),
		"airborne_exempt": bool(area.get("airborne_exempt", z.get("airborne_exempt", false))),
	}
	if area.has("damage_formula"): zone["damage_formula"] = str(area["damage_formula"])
	if bool(area.get("heavily_obscured", is_heavily_obscured(spell))):
		zone["heavily_obscured"] = true
		zone["obscurement_kind"] = str(area.get("obscurement_kind", obscurement_kind(spell)))
	if area.has("height_feet"): zone["height_feet"] = int(area["height_feet"])
	if bool(area.get("dim_light", false)): zone["dim_light"] = true
	if bool(area.get("douses_exposed_flames", false)): zone["douses_exposed_flames"] = true
	if area.has("dangerous_footprint"):
		var dangerous: Array[Vector2i] = []
		for cell in area.get("dangerous_footprint", []):
			dangerous.append(LocalRoomRules.coord(cell))
		zone["dangerous_coords"] = dangerous
	var restored_barrier: Variant = area.get("barrier", barrier_rule(spell))
	if restored_barrier is Dictionary and not restored_barrier.is_empty():
		var barrier_state := BarrierRules.create_barrier(source_id, caster_id, restored_barrier, coords, {
			"save_dc": int(zone.save_dc),
			"group_key": spell_id,
		})
		if bool(barrier_state.get("ok", false)):
			zone["barrier"] = barrier_state
	return zone


## Apply grid terrain/obscurement flags and inside conditions for restored shared zones.
static func apply_restored_zones(zones: CombatSpellZones) -> void:
	if zones == null: return
	for zone in zones.active_spell_zones.values():
		if bool(zone.get("shared_zone", false)):
			_apply_area_flags(zones, zone)
	refresh_inside(zones)


## Declarative room hazard spec from the room area record or its spell definition.
static func room_hazard_spec(area: Dictionary) -> Dictionary:
	if not area is Dictionary: return {}
	if area.get("room_hazard") is Dictionary and not area.room_hazard.is_empty():
		return area.room_hazard
	var spell := DataLoader.get_spell(str(area.get("spell_id", "")))
	if spell.is_empty(): return {}
	return _derive_room_hazard(spell)


## Resolve a declarative room hazard on enter, move, start_turn or end_turn.
static func resolve_room_hazard(area: Dictionary, character: Character, event: String, party: Array = []) -> Dictionary:
	if character == null or not character.is_alive or not area is Dictionary:
		return {}
	var spec := room_hazard_spec(area)
	if spec.is_empty(): return {}
	var events: Array = spec.get("on", ["enter", "end_turn"])
	if event not in events: return {}
	if bool(area.get("exempt_allies", false)):
		if character.character_id == str(area.get("caster_id", "")) or character in party:
			return {}
	var spell_id := str(area.get("spell_id", ""))
	var spell := DataLoader.get_spell(spell_id)
	var z := rule(spell)
	var once_per_turn := bool(spec.get("once_per_turn", event != "move"))
	if once_per_turn:
		var turn_index := int(floor(float(GameManager.campaign_elapsed_seconds) / 6.0))
		# LocalRoomAreas.enter already records check_turn_by_character for enter events.
		if event != "enter":
			var checked_turns: Dictionary = area.get("check_turn_by_character", {})
			var separate_end_turn := area.has("dangerous_footprint") or z.has("side_hazard")
			var key := "%s:end" % character.character_id if separate_end_turn and event == "end_turn" else character.character_id
			if int(checked_turns.get(key, -1)) == turn_index:
				return {}
			checked_turns[key] = turn_index
			area["check_turn_by_character"] = checked_turns
	var outcome := {"spell_id": spell_id, "event": event}
	var saved := false
	if spec.has("save"):
		var dc := int(area.get("save_dc", 0))
		var save_res := character.saving_throw_test_to_dc(str(spec.save), dc)
		saved = bool(save_res.get("success", false))
		outcome["save_total"] = int(save_res.get("total", 0))
		outcome["save_dc"] = dc
		outcome["saved"] = saved
	var was_shaped := ActorProjectionRules.is_shape_shifted(character)
	if spec.has("damage") and not (saved and not bool(spec.get("half_on_save", false))):
		var formula := str(area.get("damage_formula", spec.damage))
		var caster := _character_by_id(party, str(area.get("caster_id", "")))
		var rolled := Dice.parse_dice_string(formula, {}, caster if caster != null else character)
		var amount := int(floor(float(rolled) / 2.0)) if saved else rolled
		var dmg_res := CombatAction.resolve_damage(character, amount, str(spec.damage_type))
		var resolved := int(dmg_res.get("resolved", 0))
		outcome["damage"] = resolved
		outcome["damage_type"] = str(spec.damage_type)
		outcome["damage_formula"] = formula
		if resolved > 0:
			SpellEncounterLifecycle._check_concentration_save(null, character, resolved)
	var source_id := str(area.get("concentration_source_id", ""))
	if saved and bool(spec.get("releases_on_save", false)) and not source_id.is_empty():
		var rel_conds := _conditions(spec)
		if not rel_conds.is_empty():
			CombatAction.remove_condition_source(character, source_id, rel_conds)
	if not saved and spec.has("condition"):
		var conds := _conditions(spec)
		var duration := int(spec.get("condition_duration", 99))
		var cond_source := source_id if bool(spec.get("condition_uses_source", false)) else ""
		for cond in conds:
			if cond_source.is_empty():
				CombatAction.apply_condition(character, cond, duration)
			else:
				CombatAction.apply_condition(character, cond, duration, cond_source)
		outcome["condition"] = conds[0] if conds.size() == 1 else ", ".join(conds)
	elif spec.has("condition"):
		outcome["condition"] = ""
	if bool(spec.get("locks_shape_shift", false)):
		var reverted := false
		if not saved and was_shaped:
			ActorProjectionRules.end_shape(character)
			reverted = true
			if not source_id.is_empty():
				CombatAction.apply_condition(character, "shape_shift_locked", 99, source_id)
		outcome["shape_reverted"] = reverted
	return outcome


## Generic cleanup for persisted room area conditions when concentration ends or area is removed.
static func remove_room_area_conditions(area: Dictionary) -> void:
	if not area is Dictionary: return
	var source_id := str(area.get("concentration_source_id", ""))
	if source_id.is_empty(): return
	var conds: Array[String] = []
	var spec := room_hazard_spec(area)
	for c in _conditions(spec):
		if c not in conds: conds.append(c)
	if bool(spec.get("locks_shape_shift", false)) and "shape_shift_locked" not in conds:
		conds.append("shape_shift_locked")
	var z := rule(DataLoader.get_spell(str(area.get("spell_id", ""))))
	for c in z.get("conditions_inside", []):
		if str(c) not in conds: conds.append(str(c))
	var area_cond := _zone_area_condition(z)
	if not area_cond.is_empty() and area_cond not in conds:
		conds.append(area_cond)
	for t in z.get("triggers", []):
		if t is Dictionary and str(t.get("condition_lasts", "")) != "persistent":
			for c in _conditions(t):
				if c not in conds: conds.append(c)
		if t is Dictionary and bool(t.get("locks_shape_shift", false)) and "shape_shift_locked" not in conds:
			conds.append("shape_shift_locked")
	if z.has("escape_check") and "restrained" not in conds:
		conds.append("restrained")
	for character in PartyManager.characters.values():
		if character is Character:
			if not conds.is_empty():
				CombatAction.remove_condition_source(character, source_id, conds)
			if character.condition_sources.get("moonbeam_shape_lock", {}).has("%s:shape_lock" % source_id):
				CombatAction.remove_condition_source(character, "%s:shape_lock" % source_id, ["moonbeam_shape_lock"])


## Clear while-inside and shape-lock conditions when a character leaves a persisted room area.
static func on_room_leave(state: Dictionary, character: Character, from: Vector2i, to: Vector2i) -> void:
	if character == null or from == to: return
	for area in state.get("areas", []):
		if not area is Dictionary: continue
		if not LocalRoomAreas.contains(area, from) or LocalRoomAreas.contains(area, to): continue
		var source_id := str(area.get("concentration_source_id", ""))
		if source_id.is_empty(): continue
		var z := rule(DataLoader.get_spell(str(area.get("spell_id", ""))))
		var spec := room_hazard_spec(area)
		var conds: Array[String] = []
		if bool(spec.get("locks_shape_shift", false)) and "shape_shift_locked" not in conds:
			conds.append("shape_shift_locked")
		for t in z.get("triggers", []):
			if t is Dictionary and bool(t.get("locks_shape_shift", false)) and "shape_shift_locked" not in conds:
				conds.append("shape_shift_locked")
		if not conds.is_empty():
			CombatAction.remove_condition_source(character, source_id, conds)
		if character.condition_sources.get("moonbeam_shape_lock", {}).has("%s:shape_lock" % source_id):
			CombatAction.remove_condition_source(character, "%s:shape_lock" % source_id, ["moonbeam_shape_lock"])


## Escape a restrained condition held by any persisted room zone that declares `escape_check`.
static func escape_room_zone(state: Dictionary, character: Character, require_inside: bool = false) -> Dictionary:
	if character == null or not character.is_alive or CombatAction.is_incapacitated(character):
		return LocalRoomRules.failure("That character cannot escape.")
	if not character.has_condition("restrained"):
		return LocalRoomRules.failure("That character is not Restrained here.")
	var position_value: Variant = state.get("party_positions", {}).get(character.character_id, null)
	if require_inside and not position_value is Array:
		return LocalRoomRules.failure("That character is not Restrained here.")
	for area in state.get("areas", []):
		if not area is Dictionary: continue
		if require_inside and not LocalRoomAreas.contains(area, LocalRoomRules.coord(position_value)):
			continue
		var source_id := str(area.get("concentration_source_id", ""))
		if source_id.is_empty() or not character.condition_sources.get("restrained", {}).has(source_id):
			continue
		var spell := DataLoader.get_spell(str(area.get("spell_id", "")))
		var escape_spec: Variant = rule(spell).get("escape_check", null)
		if not escape_spec is Dictionary or escape_spec.is_empty():
			continue
		var dc := int(area.get("save_dc", 0))
		var spell_name := str(spell.get("name", "the zone"))
		var skill := str(escape_spec.get("skill", "Athletics"))
		var check := EventResolver.resolve_skill_check(character, {
			"ability": str(escape_spec.get("ability", "STR")),
			"skill": skill,
			"context": "escaping %s" % spell_name,
			"dc": dc,
		})
		if bool(check.get("success", false)):
			CombatAction.remove_condition_source(character, source_id, ["restrained"])
		return {
			"success": true,
			"seconds": 6,
			"message": "%s %s the %s escape check (%d vs DC %d)." % [character.character_name, "escapes %s" % spell_name if check.get("success", false) else "remains Restrained", skill, int(check.get("total", 0)), dc],
			"escape_check": check,
		}
	return LocalRoomRules.failure("No active zone is holding this character.")

## Shared `granted_action`: while a Concentration spell lasts, its holder can
## take a declared action that resolves a payload through the ordinary spell
## targeting and resolution path, without a new slot, components, Concentration
## or Counterspell. The holder is the concentrating caster ("caster") or a
## creature holding the spell's source record ("recipient", e.g. a willing
## creature given a breath weapon). The payload uses the captured slot level;
## a recipient's payload also keeps the caster's save DC and cast-time choices.
class_name SpellGrantedActions
extends RefCounted

const HOLDERS := ["caster", "recipient"]
const COSTS := ["action", "magic_action", "bonus_action"]
## Payload fields an author may set; everything else comes from the spell.
const PAYLOAD_KEYS := ["target", "range", "area_radius", "cone_size", "attack_type", "damage", "damage_type", "save", "half_on_save", "upcast", "effects", "steps", "damage_ability_bonus", "requires_target_sight", "ignore_cover", "targets_objects"]
## Cast-time details that never carry into a granted payload.
const META_ONLY := ["granted_action", "retarget", "duration", "duration_seconds", "duration_by_slot", "concentration", "damage_type_options", "material", "material_component_cost", "material_component_item_id", "material_component_consumed", "consumed_material_item_id", "material_component_item_ids", "material_component_exact", "material_component_role", "ritual", "repeat_save"]
## The casting's resolution, replaced when the rule declares its own `spell`
## payload. Without one, the action resolves the spell's own payload again.
const RESOLUTION := ["effects", "steps", "attack_type", "damage", "damage_type", "save", "half_on_save", "upcast", "area_radius", "cone_size", "damage_ability_bonus"]


static func rule(spell: Dictionary) -> Dictionary:
	return spell.get("granted_action", {}) if spell.get("granted_action") is Dictionary else {}


static func rule_error(spell: Dictionary) -> String:
	if not spell.has("granted_action"): return ""
	var r: Variant = spell["granted_action"]
	if not r is Dictionary or r.keys().any(func(k): return str(k) not in ["holder", "action_cost", "same_turn", "label", "spell", "anchor"]): return "granted_action accepts only holder, action_cost, same_turn, label, spell and anchor."
	if r.has("anchor") and (not r["anchor"] is Dictionary or r["anchor"].keys().any(func(k): return str(k) != "move") or not SharedSpell._integer(r["anchor"].get("move"), 0, 24) or str(r.get("holder", "")) != "caster" or str(spell.get("target", "")) != "single"): return "granted_action anchor is {move: 0..24 hexes} on a caster-held, single-target spell."
	if str(r.get("holder", "")) not in HOLDERS: return "granted_action holder must be caster or recipient."
	if str(r.get("action_cost", "")) not in COSTS: return "granted_action action_cost must be action, magic_action or bonus_action."
	if r.has("same_turn") and not r["same_turn"] is bool: return "granted_action same_turn must be a boolean."
	if r.has("label") and (not r["label"] is String or str(r["label"]).is_empty()): return "granted_action label must be a non-empty string."
	if r.has("spell") and (not r["spell"] is Dictionary or r["spell"].is_empty() or r["spell"].keys().any(func(k): return str(k) not in PAYLOAD_KEYS)): return "granted_action spell lists payload fields only (%s)." % ", ".join(PAYLOAD_KEYS)
	if not bool(spell.get("concentration", false)): return "granted_action needs a Concentration spell."
	if str(r.holder) == "recipient" and not SharedSpell.has_effect(spell, "grant_condition"): return "A recipient granted_action needs a grant_condition that carries the source."
	var payload_error := SharedSpell.content_error(payload(spell, int(spell.get("level", 1))))
	return "" if payload_error.is_empty() else "granted_action payload: " + payload_error


## The payload resolved by the granted action at this slot level.
static func payload(spell: Dictionary, slot_level: int, choices: Dictionary = {}) -> Dictionary:
	var r := rule(spell)
	var p := spell.duplicate(true)
	for key in META_ONLY: p.erase(key)
	if r.has("spell"):
		for key in RESOLUTION: p.erase(key)
	for key in r.get("spell", {}): p[key] = r["spell"][key].duplicate(true) if r["spell"][key] is Dictionary or r["spell"][key] is Array else r["spell"][key]
	p["casting_time"] = "bonus_action" if str(r.get("action_cost", "")) == "bonus_action" else "action"
	p["concentration"] = false
	p["components"] = []
	if not p.has("effects") and not p.has("steps"): p["effects"] = []
	p["_granted_action"] = true
	p["_skip_counterspell"] = true
	p["_selected_spell_slot_level"] = maxi(int(spell.get("level", 1)), slot_level)
	if r.has("anchor"):
		# The payload reaches from the anchored point: its own range plus the move.
		p["range"] = int(p.get("range", 1)) + int(r.anchor.get("move", 0))
		p["_anchor_origin"] = true
	if choices.has("damage_type"): p["damage_type"] = str(choices.damage_type)
	if choices.has("save_dc"): p["_save_dc_override"] = int(choices.save_dc)
	return p


## Called when the casting establishes Concentration (caster-held actions).
static func capture(caster: Character, spell: Dictionary, slot_level: int) -> void:
	var r := rule(spell)
	if r.is_empty() or str(r.get("holder", "")) != "caster": return
	caster.concentrating_on["granted_slot_level"] = maxi(int(spell.get("level", 1)), slot_level)
	if not bool(r.get("same_turn", false)): caster.concentrating_on["granted_used_turn"] = CombatAction.active_turn_serial


## Called when the source is granted to a recipient (recipient-held actions).
static func capture_recipient(record: Dictionary, spell: Dictionary) -> void:
	var r := rule(spell)
	if r.is_empty() or str(r.get("holder", "")) != "recipient" or record.is_empty(): return
	if spell.has("damage_type_options") and spell.has("damage_type"): record["granted_damage_type"] = str(spell.damage_type)
	if not bool(r.get("same_turn", false)): record["granted_used_turn"] = CombatAction.active_turn_serial


## The granted actions the actor can take right now.
static func available(actor: Character) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if actor == null: return out
	var serial := CombatAction.active_turn_serial
	var own := DataLoader.get_spell(str(actor.concentrating_on.get("spell_id", "")))
	var own_rule := rule(own)
	if not own_rule.is_empty() and str(own_rule.get("holder", "")) == "caster" and rule_error(own).is_empty():
		if bool(own_rule.get("same_turn", false)) or int(actor.concentrating_on.get("granted_used_turn", -1)) != serial:
			out.append({"key": "caster:" + str(own.id), "spell": own, "slot": int(actor.concentrating_on.get("granted_slot_level", own.get("level", 1))), "choices": {}, "cost": _cost(own_rule)})
	for source in SpellEffects.records(actor):
		var record: Dictionary = SpellEffects.records(actor)[source]
		var spell := DataLoader.get_spell(str(record.get("spell_id", "")))
		var r := rule(spell)
		if r.is_empty() or str(r.get("holder", "")) != "recipient" or not rule_error(spell).is_empty(): continue
		if not record.get("conditions", []).any(func(c): return CombatAction.has_condition(actor, str(c))): continue
		if not bool(r.get("same_turn", false)) and int(record.get("granted_used_turn", -1)) == serial: continue
		var choices := {"save_dc": int(record.get("save_dc", 0))}
		if record.has("granted_damage_type"): choices["damage_type"] = str(record.granted_damage_type)
		out.append({"key": "source:" + str(source), "spell": spell, "slot": int(record.get("cast_level", spell.get("level", 1))), "choices": choices, "cost": _cost(r)})
	return out


static func _cost(r: Dictionary) -> String:
	return "bonus_action" if str(r.get("action_cost", "")) == "bonus_action" else "magic_action"


static func label(entry: Dictionary) -> String:
	var r := rule(entry.get("spell", {}))
	return str(r.get("label", str(entry.spell.get("name", "Spell")) + " action"))


static func find(actor: Character, key: String) -> Dictionary:
	for entry in available(actor):
		if str(entry.key) == key: return entry
	return {}


## The spell payload for this entry, tagged with its key so payment can mark it used.
static func entry_payload(entry: Dictionary) -> Dictionary:
	var p := payload(entry.spell, int(entry.slot), entry.get("choices", {}))
	p["_granted_action_key"] = str(entry.key)
	return p


## Payment boundary: the action is still offered, then mark it used this turn.
static func commit(actor: Character, spell: Dictionary) -> bool:
	var key := str(spell.get("_granted_action_key", ""))
	if key.is_empty() or find(actor, key).is_empty(): return false
	if key.begins_with("caster:"):
		actor.concentrating_on["granted_used_turn"] = CombatAction.active_turn_serial
	else:
		var record: Dictionary = SpellEffects.records(actor).get(key.trim_prefix("source:"), {})
		if record.is_empty(): return false
		record["granted_used_turn"] = CombatAction.active_turn_serial
	return true


# --- Anchored point (Spiritual Weapon's floating force) ---------------------
## The anchor lives on the caster's Concentration record, so it ends with it.

static func anchors(spell: Dictionary) -> bool:
	return rule(spell).has("anchor") or bool(spell.get("_anchor_origin", false))


## Where an anchored payload measures range from (fallback: the caster).
static func origin(caster: Character, spell: Dictionary, fallback: Vector2i) -> Vector2i:
	if caster == null or not bool(spell.get("_anchor_origin", false)): return fallback
	var at: Variant = caster.concentrating_on.get("anchor")
	return Vector2i(int(at[0]), int(at[1])) if at is Array and at.size() == 2 else fallback


## After an anchored spell or its granted action resolves, the point settles
## next to the target, on the side it came from.
static func settle_anchor(caster: Character, spell: Dictionary, from: Vector2i, target: Vector2i) -> void:
	if caster == null or not anchors(spell) or caster.concentrating_on.is_empty(): return
	if str(caster.concentrating_on.get("spell_id", "")) != str(spell.get("id", "")): return
	var line := HexUtils.hex_line(from, target)
	var spot: Vector2i = line[line.size() - 2] if line.size() >= 2 else from
	caster.concentrating_on["anchor"] = [spot.x, spot.y]


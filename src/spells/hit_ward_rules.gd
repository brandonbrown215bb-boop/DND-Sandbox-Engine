class_name HitWardRules
extends RefCounted
## Data-driven "hit ward" reactions (Shield, or any renamed copy). A spell whose
## data declares `hit_ward` is offered as a Reaction before a hit settles; casting
## it grants the declared condition, which adds `ac_bonus` to AC (including the
## triggering attack) and, with `negates_projectiles`, blocks projectile spells
## whose `projectiles.shield_negates` is true. No spell ID is special-cased.

const KEYS := ["condition", "ac_bonus", "duration_rounds", "negates_projectiles"]

static func block_error(block: Variant) -> String:
	if not block is Dictionary: return "hit_ward must be an object."
	for key in block:
		if str(key) not in KEYS: return "hit_ward has unknown key '%s'." % str(key)
	if not block.get("condition") is String or str(block.condition).is_empty(): return "hit_ward needs a condition name."
	if not ResourcePoolRules._integer(block.get("ac_bonus"), 0, 30): return "hit_ward ac_bonus must be an integer 0-30."
	if not ResourcePoolRules._integer(block.get("duration_rounds", 1), 1, 100): return "hit_ward duration_rounds must be an integer 1-100."
	if block.has("negates_projectiles") and not block.negates_projectiles is bool: return "hit_ward negates_projectiles must be true or false."
	return ""


## Every loaded spell ID that declares a hit_ward, in stable order. Not cached:
## a few hundred dictionary lookups is cheap and can never go stale.
static func ward_ids() -> Array[String]:
	var out: Array[String] = []
	for id in DataLoader.spells:
		var spell: Variant = DataLoader.spells[id]
		if spell is Dictionary and spell.get("hit_ward") is Dictionary:
			out.append(str(id))
	out.sort()
	return out


static func ward(spell_id: String) -> Dictionary:
	var block: Variant = DataLoader.get_spell(spell_id).get("hit_ward", {})
	return block if block is Dictionary else {}


## Ward spells this character could cast as a Reaction right now.
static func offer_ids(target: Character) -> Array[String]:
	var out: Array[String] = []
	if target == null or not target.reaction_available: return out
	for id in ward_ids():
		if not SpellPermissionRules.payment_choices(target, id).is_empty():
			out.append(id)
	return out


## Spend the first accepted, payable ward. Returns {} when none is spent, else
## {spell_id, name, ward, payment, ward_events}. The condition is granted here.
## `require_negates` skips wards that can't stop projectile spells (Magic Missile).
## A monster target (Dictionary) casts a ward from its own spell list only when it
## changes the outcome: `attack_total` must miss the warded AC, or the ward must
## negate the projectile spell. Pass attack_total -1 for a hit the ward can't undo.
static func try_spend(target: Variant, decisions: Dictionary, require_negates := false, attack_total := -1) -> Dictionary:
	if target is Dictionary: return _monster_spend(target, require_negates, attack_total)
	if not target is Character or not target.reaction_available: return {}
	for id in ward_ids():
		if require_negates and not bool(ward(id).get("negates_projectiles", false)): continue
		if not CombatAction._reaction_accepted(id, decisions): continue
		var payment := SpellPermissionRules.spend_reaction(target, id, decisions)
		if payment.is_empty(): continue
		var block := ward(id)
		target.add_condition(str(block.condition), int(block.get("duration_rounds", 1)))
		return {"spell_id": id, "name": str(DataLoader.get_spell(id).get("name", id)), "ward": block, "payment": payment, "ward_events": payment.get("ward_events", [])}
	return {}


static func _monster_spend(monster: Dictionary, require_negates: bool, attack_total: int) -> Dictionary:
	if not bool(monster.get("reaction_available", true)) or not bool(monster.get("is_alive", true)) or CombatAction.is_incapacitated(monster): return {}
	for known in monster.get("spells", []):
		if not known is Dictionary: continue
		var id := str(known.get("id", ""))
		var block := ward(id)
		if block.is_empty() or block_error(block) != "": continue
		if require_negates and not bool(block.get("negates_projectiles", false)): continue
		if CombatAction.has_condition(monster, str(block.condition)): continue
		if not require_negates and (attack_total < 0 or attack_total >= CombatAction.entity_ac(monster) + int(block.ac_bonus)): continue
		var spell := DataLoader.get_spell(id)
		if not SharedActorAction.spell_available(monster, known, spell) or SharedZones.verbal_blocked(monster, spell): continue
		var level := int(spell.get("level", 0))
		if known.has("resource_pool_id"):
			if not CombatState._spend_monster_spell_cost(monster, null, spell, known).get("success", false): continue
		elif not bool(known.get("at_will", false)) and level > 0:
			var slots: Dictionary = monster.get("spell_slots", {})
			slots[str(level)] = int(slots.get(str(level), 0)) - 1
			monster["spell_slots"] = slots
		monster["reaction_available"] = false
		CombatAction.apply_condition(monster, str(block.condition), int(block.get("duration_rounds", 1)), "hit_ward:%s" % id)
		return {"spell_id": id, "name": str(spell.get("name", id)), "ward": block, "payment": {}, "ward_events": []}
	return {}


## A monster's ward lasts until the start of its next turn: drop the ones it cast.
static func end_monster_wards(monster: Dictionary) -> void:
	var conditions: Dictionary = monster.get("conditions", {})
	for id in ward_ids():
		var cond := str(ward(id).get("condition", ""))
		if CombatAction.has_condition_source(monster, "hit_ward:%s" % id):
			conditions.erase(cond)
			var sources: Dictionary = monster.get("condition_sources", {})
			if sources.get(cond) is Dictionary: sources[cond].erase("hit_ward:%s" % id)


## AC added by active ward conditions (one bonus per distinct condition).
static func ac_bonus(actor: Variant) -> int:
	if not actor is Dictionary and (not actor is Object or not actor.has_method("has_condition")): return 0
	var seen := {}
	var total := 0
	for id in ward_ids():
		var block := ward(id)
		var cond := str(block.get("condition", ""))
		if cond.is_empty() or seen.has(cond) or not CombatAction.has_condition(actor, cond): continue
		seen[cond] = true
		total += int(block.get("ac_bonus", 0))
	return total


## True when an active ward condition blocks shield-negated projectiles.
static func blocks_projectiles(actor: Variant) -> bool:
	if not actor is Dictionary and (not actor is Object or not actor.has_method("has_condition")): return false
	for id in ward_ids():
		var block := ward(id)
		if bool(block.get("negates_projectiles", false)) and CombatAction.has_condition(actor, str(block.get("condition", ""))):
			return true
	return false

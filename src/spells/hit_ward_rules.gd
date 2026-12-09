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
static func try_spend(target: Variant, decisions: Dictionary, require_negates := false) -> Dictionary:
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


## AC added by active ward conditions (one bonus per distinct condition).
static func ac_bonus(actor: Variant) -> int:
	if not actor is Object or not actor.has_method("has_condition"): return 0
	var seen := {}
	var total := 0
	for id in ward_ids():
		var block := ward(id)
		var cond := str(block.get("condition", ""))
		if cond.is_empty() or seen.has(cond) or not actor.has_condition(cond): continue
		seen[cond] = true
		total += int(block.get("ac_bonus", 0))
	return total


## True when an active ward condition blocks shield-negated projectiles.
static func blocks_projectiles(actor: Variant) -> bool:
	if not actor is Object or not actor.has_method("has_condition"): return false
	for id in ward_ids():
		var block := ward(id)
		if bool(block.get("negates_projectiles", false)) and actor.has_condition(str(block.get("condition", ""))):
			return true
	return false

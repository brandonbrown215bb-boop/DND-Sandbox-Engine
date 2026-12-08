## familiar_pact with familiar_attack: the owner gives up one attack so the familiar can make one of its own.
class_name FamiliarChainRules
extends RefCounted


## The familiar's melee attack as a weapon profile; {} if its form has no melee attack.
static func profile(form_id: String) -> Dictionary:
	var attacks: Array = FamiliarRules.form_data(form_id).get("attacks", [])
	if attacks.is_empty(): return {}
	var attack: Dictionary = attacks[0]
	if int(attack.get("range", 1)) > 1: return {}
	var ability := str(attack.get("ability", "STR"))
	var result := {"id": "familiar_%s_attack" % form_id, "name": str(attack.get("name", "Attack")), "type": "weapon", "weapon_type": "simple", "ability": ability, "damage_type": str(attack.get("damage_type", "bludgeoning")), "range": 1, "properties": []}
	if attack.has("attack_bonus"):
		result["attack_bonus_override"] = int(attack["attack_bonus"])
		result["damage"] = str(attack.get("damage", "1"))
		result["fixed_damage"] = true
	else:
		result["damage"] = "%s+%s" % [str(attack.get("damage", "1")), ability]
	if attack.get("hit_damage") is Array and not attack["hit_damage"].is_empty():
		result["hit_damage"] = attack["hit_damage"].duplicate(true)
	var extra: Array = attack.get("extra_effects", []).duplicate(true) if attack.get("extra_effects") is Array else []
	if not str(attack.get("bonus_damage", "")).is_empty():
		extra.append({"type": "bonus_damage", "damage": str(attack["bonus_damage"]), "damage_type": str(attack.get("bonus_damage_type", result["damage_type"]))})
	if not extra.is_empty():
		result["extra_effects"] = extra
	return result


## Why the owner can't hand an attack to the familiar right now ("" when they can).
static func error(owner: Character, familiar_entity: Dictionary, swings_left: int) -> String:
	if not bool(WarlockRules.granted(owner, "familiar_pact").get("familiar_attack", false)): return "Only a character whose familiar pact allows it can do this."
	if swings_left < 1: return "Take the Attack action first; the familiar borrows one of its attacks."
	if familiar_entity.is_empty() or not bool(familiar_entity.get("reaction_available", false)): return "Your familiar isn't here or has already used its Reaction."
	var familiar: Character = familiar_entity.get("character")
	if familiar == null or not familiar.is_alive or CombatAction.is_incapacitated(familiar): return "Your familiar can't act."
	if profile(str(familiar_entity.get("familiar_form_id", ""))).is_empty(): return "That familiar has no melee attack."
	return ""

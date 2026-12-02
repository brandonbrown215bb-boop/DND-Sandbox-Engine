## Combat-grid marker for any spell with an `illusion` block in its JSON
## ({forms, rounds, prompt}; range and concentration come from the spell).
## Each observer who looks into it separately can see through it: one Investigation
## check per observer against the caster's spell save DC, or by touching it.
class_name MinorIllusionRules
extends RefCounted

const RANGE_HEXES := 6 # 30 feet.
const DURATION_ROUNDS := 10 # One minute at six seconds per round.
const IMAGE_MAX_CUBE_FEET := 5
const FORMS := ["sound", "image", "image_and_sound"]


## "" when the spell's illusion block is usable.
static func content_error(spell: Dictionary) -> String:
	var block: Variant = spell.get("illusion")
	if not block is Dictionary: return "illusion must be an object."
	var forms: Variant = block.get("forms")
	if not forms is Array or forms.is_empty() or forms.any(func(f): return str(f) not in FORMS): return "illusion forms must be some of %s." % ", ".join(FORMS)
	var rounds: Variant = block.get("rounds")
	if not (rounds is int or (rounds is float and rounds == floorf(rounds))) or int(rounds) < 1 or int(rounds) > 14400: return "illusion rounds must be 1-14400."
	if str(block.get("prompt", "")).strip_edges().is_empty(): return "illusion needs a prompt."
	return ""


static func is_illusion(spell: Dictionary) -> bool:
	return spell.has("illusion") and content_error(spell).is_empty()


static func create_illusion(position: Vector2i, caster_id: String, caster_name: String, form: String, description: String, cast_round: int, spell: Dictionary, save_dc: int = 0) -> Dictionary:
	if not is_illusion(spell) or form not in spell.illusion.forms or description.strip_edges().is_empty():
		return {}
	var spell_id := str(spell.get("id", ""))
	var rules: Dictionary = spell.illusion
	return {
		"position": [position.x, position.y],
		"caster_id": caster_id,
		"caster_name": caster_name,
		"form": form,
		"description": description.strip_edges(),
		"cast_round": cast_round,
		"rounds_remaining": int(rules["rounds"]),
		"spell_id": spell_id,
		"save_dc": save_dc,
		"discovered_by": [],
	}


static func tick(illusion: Dictionary) -> Dictionary:
	var updated := illusion.duplicate(true)
	updated["rounds_remaining"] = maxi(0, int(updated.get("rounds_remaining", 0)) - 1)
	return {"active": int(updated["rounds_remaining"]) > 0, "illusion": updated}


static func seen_through_by(illusion: Dictionary, observer_id: String) -> bool:
	return observer_id in illusion.get("discovered_by", [])


## One observer's Investigation total against the illusion's DC. Success is remembered for that observer only.
static func investigate(illusion: Dictionary, observer_id: String, check_total: int) -> bool:
	if seen_through_by(illusion, observer_id): return true
	if check_total < int(illusion.get("save_dc", 0)): return false
	var seen: Array = illusion.get("discovered_by", []).duplicate()
	seen.append(observer_id)
	illusion["discovered_by"] = seen
	return true


## Touching or walking into the image shows it isn't there (sounds can't be touched).
static func touch(illusion: Dictionary, observer_id: String) -> bool:
	if str(illusion.get("form", "")) == "sound": return false
	return investigate(illusion, observer_id, int(illusion.get("save_dc", 0)))

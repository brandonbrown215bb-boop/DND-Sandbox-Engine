## Combat-grid marker for the image and sound illusions (Minor Illusion, Silent Image, Major Image).
## Each observer who looks into it separately can see through it: one Investigation
## check per observer against the caster's spell save DC, or by touching it.
class_name MinorIllusionRules
extends RefCounted

const RANGE_HEXES := 6 # 30 feet.
const DURATION_ROUNDS := 10 # One minute at six seconds per round.
const IMAGE_MAX_CUBE_FEET := 5
const TIMED := {
	"minor_illusion": {"range_hexes": 6, "rounds": 10, "forms": ["sound", "image"], "concentration": false},
	"silent_image": {"range_hexes": 12, "rounds": 100, "forms": ["image"], "concentration": true},
	"major_image": {"range_hexes": 24, "rounds": 100, "forms": ["image", "image_and_sound"], "concentration": true},
}


static func create_illusion(position: Vector2i, caster_id: String, caster_name: String, form: String, description: String, cast_round: int, spell_id: String = "minor_illusion", save_dc: int = 0) -> Dictionary:
	var rules: Dictionary = TIMED.get(spell_id, {})
	if rules.is_empty() or form not in rules["forms"] or description.strip_edges().is_empty():
		return {}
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

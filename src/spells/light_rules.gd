## Bounded combat representation for the Light cantrip.
class_name LightRules
extends RefCounted

const BRIGHT_RADIUS_FEET := 20
const DIM_RADIUS_FEET := 40
const BRIGHT_RADIUS_HEXES := 4
const DIM_RADIUS_HEXES := 8
const DURATION_ROUNDS := 600 # One hour at six seconds per combat round.

static func create_marker(position: Vector2i, caster_id: String, caster_name: String, spell: Dictionary = {}) -> Dictionary:
	var light_cfg: Dictionary = spell.get("object_mark", {}).get("light", {}) if spell.get("object_mark") is Dictionary and spell.get("object_mark", {}).get("light") is Dictionary else {}
	var bright_feet := int(light_cfg.get("bright_feet", BRIGHT_RADIUS_FEET))
	var dim_feet := int(light_cfg.get("dim_feet", DIM_RADIUS_FEET))
	var duration_seconds := int(light_cfg.get("duration_seconds", spell.get("duration_seconds", DURATION_ROUNDS * 6)))
	return {
		"position": [position.x, position.y],
		"caster_id": caster_id,
		"caster_name": caster_name,
		"spell_id": str(spell.get("id", "light")),
		"bright_hexes": int(ceil(float(maxi(0, bright_feet)) / 5.0)),
		"dim_hexes": int(ceil(float(maxi(0, dim_feet)) / 5.0)),
		"rounds_remaining": maxi(1, int(ceil(float(duration_seconds) / 6.0))),
	}

## Completely covering the object with something opaque blocks the light.
static func bright_hexes(marker: Dictionary) -> int:
	return 0 if bool(marker.get("covered", false)) else int(marker.get("bright_hexes", BRIGHT_RADIUS_HEXES))


static func dim_hexes(marker: Dictionary) -> int:
	return 0 if bool(marker.get("covered", false)) else int(marker.get("dim_hexes", DIM_RADIUS_HEXES))


static func toggle_cover(marker: Dictionary) -> bool:
	marker["covered"] = not bool(marker.get("covered", false))
	return bool(marker["covered"])


static func tick(marker: Dictionary) -> Dictionary:
	var updated := marker.duplicate(true)
	updated["rounds_remaining"] = maxi(0, int(updated.get("rounds_remaining", 0)) - 1)
	return {"active": int(updated["rounds_remaining"]) > 0, "marker": updated}

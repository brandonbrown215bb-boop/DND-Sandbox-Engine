## Transient local delivery for the Message cantrip.
## Content is never written to the campaign activity log or save data.
class_name MessageRules
extends RefCounted

const RANGE_HEXES := 24 # 120 feet on the combat grid.
const DURATION_ROUNDS := 1


static func create_exchange(caster_id: String, target_id: String, message: String, reply: String = "") -> Dictionary:
	return {
		"caster_id": caster_id,
		"target_id": target_id,
		"message": message.strip_edges(),
		"reply": reply.strip_edges(),
		"rounds_remaining": DURATION_ROUNDS,
	}


static func activity_summary(caster_name: String, target_name: String) -> String:
	return "%s sends a private Message to %s." % [caster_name, target_name]


## Combat whisper spells declare "message_exchange": {"max_words": N}; 0 means no limit.
## "" when the block is usable.
static func exchange_error(spell: Dictionary) -> String:
	var block: Variant = spell.get("message_exchange")
	if not block is Dictionary: return "message_exchange must be an object."
	var words: Variant = block.get("max_words", 0)
	if not (words is int or (words is float and words == floorf(words))) or int(words) < 0 or int(words) > 1000: return "message_exchange max_words must be 0-1000 (0 = no limit)."
	return ""


static func is_exchange(spell: Dictionary) -> bool:
	return spell.has("message_exchange") and exchange_error(spell).is_empty()

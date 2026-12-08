## Message delivery, Sending reply blocking, cross-plane delivery history,
## and data-driven Telepathic Bond links (CXM-40).
## Private message content is never written to the campaign activity log or save data.
class_name MessageRules
extends RefCounted

const RANGE_HEXES := 24 # 120 feet on the combat grid.
const DURATION_ROUNDS := 1
const DEFAULT_SENDING_BLOCK_SECONDS := 28800 # 8 hours (SRD 5.2.1)
const MAX_BLOCKS := 200
const MAX_DELIVERIES := 200
const MAX_BONDS := 32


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


static func word_count(text: String) -> int:
	var words := text.strip_edges().split(" ", false)
	return words.size()


static func cap_words(text: String, max_words: int) -> String:
	var words := text.strip_edges().split(" ", false)
	if max_words <= 0 or words.size() <= max_words:
		return " ".join(words)
	return " ".join(words.slice(0, max_words))


static func _int_in(value: Variant, low: int, high: int) -> bool:
	return (value is int or (value is float and value == floorf(value))) and int(value) >= low and int(value) <= high


## Combat whisper spells declare "message_exchange": {"max_words": N, "allow_npc_targets"?: bool};
## 0 means no word limit. Returns "" when the block is usable.
static func exchange_error(spell: Dictionary) -> String:
	var block: Variant = spell.get("message_exchange")
	if not block is Dictionary:
		return "message_exchange must be an object."
	for key in block.keys():
		if str(key) not in ["max_words", "allow_npc_targets"]:
			return "message_exchange does not support \"%s\"." % str(key)
	if not _int_in(block.get("max_words", 0), 0, 1000):
		return "message_exchange max_words must be 0-1000 (0 = no limit)."
	if block.has("allow_npc_targets") and not block.allow_npc_targets is bool:
		return "message_exchange allow_npc_targets must be boolean."
	return ""


static func is_exchange(spell: Dictionary) -> bool:
	return spell.has("message_exchange") and exchange_error(spell).is_empty()


## Telepathic Bond spells declare room_effect.type == "telepathic_bond".
static func telepathic_bond_error(spell: Dictionary) -> String:
	var effect: Variant = spell.get("room_effect")
	if not effect is Dictionary or str(effect.get("type", "")) != "telepathic_bond":
		return "telepathic_bond must be a room_effect with type \"telepathic_bond\"."
	for key in effect.keys():
		if str(key) not in ["type", "max_targets", "duration_seconds", "require_language", "require_willing", "same_plane_only"]:
			return "telepathic_bond does not support \"%s\"." % str(key)
	if not _int_in(effect.get("max_targets", 0), 2, 16):
		return "telepathic_bond needs max_targets (2-16)."
	if not _int_in(effect.get("duration_seconds", 0), 1, 86400):
		return "telepathic_bond needs duration_seconds (1-86400)."
	for flag in ["require_language", "require_willing", "same_plane_only"]:
		if effect.has(flag) and not effect[flag] is bool:
			return "telepathic_bond %s must be boolean." % flag
	return ""


static func actor_id(actor: Variant) -> String:
	if actor is Character:
		return actor.character_id
	if actor is Dictionary:
		return str(actor.get("id", ""))
	return ""


static func actor_name(actor: Variant) -> String:
	if actor is Character:
		return actor.character_name
	if actor is Dictionary:
		return str(actor.get("name", actor.get("id", "Creature")))
	return "Creature"


static func is_alive_actor(actor: Variant) -> bool:
	if actor is Character:
		return actor.is_alive
	if actor is Dictionary:
		return bool(actor.get("is_alive", true)) and int(actor.get("current_hp", 1)) > 0
	return false


static func is_willing_actor(actor: Variant) -> bool:
	if actor is Character:
		return str(actor.willingness) != "unwilling"
	if actor is Dictionary:
		return bool(actor.get("willing", true)) and str(actor.get("willingness", "willing")) != "unwilling"
	return false


static func actor_plane(actor: Variant, spatial_context: Dictionary, fallback_plane: String = "material") -> String:
	if actor is Character:
		return PhysicalFactsRules.get_plane(actor, spatial_context)
	if actor is Dictionary:
		if actor.has("plane") and not str(actor.get("plane", "")).strip_edges().is_empty():
			return str(actor.get("plane"))
		return fallback_plane
	return fallback_plane


# --- Sending reply blocking & captured cross-plane delivery -----------------

static func is_blocked(caster: Character, target_id: String, now_seconds: int) -> bool:
	if caster == null or target_id.is_empty():
		return false
	var blocks: Variant = caster.message_history.get("blocks", {})
	if not blocks is Dictionary or not blocks.has(target_id):
		return false
	return now_seconds < int(blocks[target_id])


static func block_until(caster: Character, target_id: String) -> int:
	if caster == null or target_id.is_empty():
		return 0
	var blocks: Variant = caster.message_history.get("blocks", {})
	return int(blocks.get(target_id, 0)) if blocks is Dictionary else 0


static func block_sender(caster: Character, target_id: String, now_seconds: int, duration_seconds: int = DEFAULT_SENDING_BLOCK_SECONDS) -> Dictionary:
	if caster == null or target_id.is_empty() or duration_seconds <= 0:
		return {"success": false, "message": "Cannot record a message block without a sender, target, and duration."}
	var blocks: Dictionary = caster.message_history.get("blocks", {}) if caster.message_history.get("blocks", {}) is Dictionary else {}
	var until := now_seconds + duration_seconds
	blocks[target_id] = until
	caster.message_history["blocks"] = blocks
	return {"success": true, "target_id": target_id, "until_seconds": until}


static func find_delivery(caster: Character, cast_id: String) -> Dictionary:
	if caster == null or cast_id.is_empty():
		return {}
	var deliveries: Variant = caster.message_history.get("deliveries", [])
	if not deliveries is Array:
		return {}
	for entry in deliveries:
		if entry is Dictionary and str(entry.get("cast_id", "")) == cast_id:
			return entry
	return {}


static func _record_delivery(caster: Character, entry: Dictionary) -> void:
	if caster == null or str(entry.get("cast_id", "")).is_empty():
		return
	var deliveries: Array = caster.message_history.get("deliveries", []) if caster.message_history.get("deliveries", {}) is Array else []
	deliveries.append(entry)
	while deliveries.size() > MAX_DELIVERIES:
		deliveries.pop_front()
	caster.message_history["deliveries"] = deliveries


## Resolves remote message delivery (e.g. Sending):
## - Replaying a recorded cast_id returns the captured outcome without rerolling or repaying.
## - Active target block causes the spell to fail and notifies the caster.
## - Cross-plane delivery rolls once against cross_plane_failure_percent (e.g. 5%).
## - Authored NPC targets may return an authored reply and/or block future Sendings for block_duration_seconds.
static func resolve_remote_delivery(caster: Character, target: Variant, spell: Dictionary, now_seconds: int, spatial_context: Dictionary = {}, options: Dictionary = {}) -> Dictionary:
	var effect: Dictionary = spell.get("room_effect", {})
	var spell_name := str(spell.get("name", spell.get("id", "Sending")))
	var max_words := int(effect.get("max_words", 25))
	var block_duration := int(effect.get("block_duration_seconds", 0))
	var fail_percent := int(effect.get("cross_plane_failure_percent", 0))
	var target_id := actor_id(target)
	var target_name := actor_name(target)
	var cast_id := str(options.get("cast_id", "")).strip_edges()

	if not cast_id.is_empty():
		var prior := find_delivery(caster, cast_id)
		if not prior.is_empty():
			var ok := bool(prior.get("delivered", false))
			return {
				"success": ok,
				"delivered": ok,
				"blocked": bool(prior.get("blocked", false)),
				"cross_plane": bool(prior.get("cross_plane", false)),
				"cross_plane_failed": bool(prior.get("cross_plane", false)) and not ok and not bool(prior.get("blocked", false)),
				"roll": int(prior.get("roll", 0)),
				"remembered": true,
				"message": "Remembered %s delivery to %s (%s)." % [spell_name, target_name, "delivered" if ok else ("blocked" if bool(prior.get("blocked", false)) else "failed across planes")],
			}

	if is_blocked(caster, target_id, now_seconds):
		var blocked_entry := {
			"cast_id": cast_id,
			"target_id": target_id,
			"delivered": false,
			"blocked": true,
			"cross_plane": false,
			"roll": 0,
			"at_seconds": now_seconds,
		}
		_record_delivery(caster, blocked_entry)
		return {
			"success": false,
			"delivered": false,
			"blocked": true,
			"slot_spent": true,
			"message": "%s has blocked your %s; the spell fails." % [target_name, spell_name],
		}

	var caster_plane := PhysicalFactsRules.get_plane(caster, spatial_context)
	var target_plane := actor_plane(target, spatial_context, caster_plane)
	var cross_plane := caster_plane != target_plane
	var roll := 0
	if cross_plane and fail_percent > 0:
		roll = int(options.get("roll", randi_range(1, 100)))
		if roll <= fail_percent:
			var failed_entry := {
				"cast_id": cast_id,
				"target_id": target_id,
				"delivered": false,
				"blocked": false,
				"cross_plane": true,
				"roll": roll,
				"at_seconds": now_seconds,
			}
			_record_delivery(caster, failed_entry)
			return {
				"success": false,
				"delivered": false,
				"blocked": false,
				"cross_plane": true,
				"cross_plane_failed": true,
				"roll": roll,
				"slot_spent": true,
				"message": "Your %s fails to reach %s across the planes." % [spell_name, target_name],
			}

	var delivered_entry := {
		"cast_id": cast_id,
		"target_id": target_id,
		"delivered": true,
		"blocked": false,
		"cross_plane": cross_plane,
		"roll": roll,
		"at_seconds": now_seconds,
	}
	_record_delivery(caster, delivered_entry)

	var blocked_after := false
	var npc_reply := ""
	if target is Dictionary:
		if target.has("reply") and not str(target.get("reply", "")).strip_edges().is_empty():
			npc_reply = cap_words(str(target.get("reply", "")), max_words)
		if (bool(target.get("blocks_sending", false)) or bool(options.get("recipient_blocks", false))) and block_duration > 0:
			block_sender(caster, target_id, now_seconds, block_duration)
			blocked_after = true
	elif bool(options.get("recipient_blocks", false)) and block_duration > 0:
		block_sender(caster, target_id, now_seconds, block_duration)
		blocked_after = true

	var result := {
		"success": true,
		"delivered": true,
		"blocked": false,
		"cross_plane": cross_plane,
		"roll": roll,
		"blocked_after": blocked_after,
		"message": "%s casts %s to %s." % [caster.character_name, spell_name, target_name],
		"exchange": {
			"max_words": max_words,
			"block_duration_seconds": block_duration,
			"target_id": target_id,
			"target_name": target_name,
			"is_npc": target is Dictionary,
		},
	}
	if not npc_reply.is_empty():
		result["npc_reply"] = npc_reply
	return result


# --- Telepathic Bond --------------------------------------------------------

static func create_telepathic_bond(caster: Character, targets: Array, spell: Dictionary, now_seconds: int, spatial_context: Dictionary = {}) -> Dictionary:
	var err := telepathic_bond_error(spell)
	if not err.is_empty():
		return {"success": false, "message": err}
	if caster == null or not caster.is_alive:
		return {"success": false, "message": "The caster must be alive."}
	var effect: Dictionary = spell.room_effect
	var max_targets := int(effect.get("max_targets", 8))
	var duration_seconds := int(effect.get("duration_seconds", 3600))
	var require_language := bool(effect.get("require_language", true))
	var require_willing := bool(effect.get("require_willing", true))
	var same_plane_only := bool(effect.get("same_plane_only", true))

	if targets.size() < 2:
		return {"success": false, "message": "Choose at least two creatures to link."}
	if targets.size() > max_targets:
		return {"success": false, "message": "Choose at most %d creatures." % max_targets}

	var member_ids: Array[String] = []
	var member_names: Array[String] = []
	var seen: Dictionary = {}
	for target in targets:
		var tid := actor_id(target)
		var tname := actor_name(target)
		if tid.is_empty() or seen.has(tid):
			return {"success": false, "message": "Choose each recipient once."}
		if not is_alive_actor(target):
			return {"success": false, "message": "%s is not alive." % tname}
		if require_willing and not is_willing_actor(target):
			return {"success": false, "message": "%s is not willing to join the bond." % tname}
		if require_language and CommunicationRules.known_languages(target).is_empty():
			return {"success": false, "message": "%s cannot communicate in any language and cannot join the bond." % tname}
		seen[tid] = true
		member_ids.append(tid)
		member_names.append(tname)

	var bond := {
		"bond_id": "%s:%s:%d" % [str(spell.get("id", "telepathic_bond")), caster.character_id, now_seconds],
		"spell_id": str(spell.get("id", "")),
		"caster_id": caster.character_id,
		"member_ids": member_ids,
		"until_seconds": now_seconds + duration_seconds,
		"same_plane_only": same_plane_only,
	}

	var has_npc := false
	for target in targets:
		if target is Character:
			_store_bond_on_character(target, bond, now_seconds)
		else:
			has_npc = true
	if has_npc and not spatial_context.is_empty():
		var room_bonds: Array = spatial_context.get("telepathic_bonds", []) if spatial_context.get("telepathic_bonds", []) is Array else []
		room_bonds.append(bond.duplicate(true))
		spatial_context["telepathic_bonds"] = room_bonds

	return {
		"success": true,
		"bond": bond,
		"message": "%s links %s with %s." % [caster.character_name, ", ".join(member_names), str(spell.get("name", "Telepathic Bond"))],
	}


static func _store_bond_on_character(character: Character, bond: Dictionary, now_seconds: int) -> void:
	var existing: Array = character.message_history.get("telepathic_bonds", []) if character.message_history.get("telepathic_bonds", []) is Array else []
	var kept: Array = []
	for entry in existing:
		if entry is Dictionary and int(entry.get("until_seconds", 0)) > now_seconds and str(entry.get("bond_id", "")) != str(bond.bond_id):
			kept.append(entry)
	kept.append(bond.duplicate(true))
	while kept.size() > MAX_BONDS:
		kept.pop_front()
	character.message_history["telepathic_bonds"] = kept


static func share_telepathic_bond(speaker: Variant, listener: Variant, now_seconds: int, spatial_context: Dictionary = {}) -> Dictionary:
	var speaker_id := actor_id(speaker)
	var listener_id := actor_id(listener)
	if speaker_id.is_empty() or listener_id.is_empty() or speaker_id == listener_id:
		return {}
	var candidates: Array = []
	for actor in [speaker, listener]:
		if actor is Character:
			var bonds: Variant = actor.message_history.get("telepathic_bonds", [])
			if bonds is Array:
				candidates.append_array(bonds)
	var context_bonds: Variant = spatial_context.get("telepathic_bonds", [])
	if context_bonds is Array:
		candidates.append_array(context_bonds)

	var default_plane := PhysicalFactsRules.get_plane(speaker, spatial_context) if speaker is Character else (PhysicalFactsRules.get_plane(listener, spatial_context) if listener is Character else "material")
	var speaker_plane := actor_plane(speaker, spatial_context, default_plane)
	var listener_plane := actor_plane(listener, spatial_context, default_plane)
	for bond in candidates:
		if not bond is Dictionary:
			continue
		if now_seconds >= int(bond.get("until_seconds", 0)):
			continue
		var members: Variant = bond.get("member_ids", [])
		if not members is Array or speaker_id not in members or listener_id not in members:
			continue
		if bool(bond.get("same_plane_only", true)) and speaker_plane != listener_plane:
			continue
		return bond
	return {}


# --- Save / DTO validation --------------------------------------------------

static func saved_history_error(data: Dictionary) -> String:
	if not data.has("message_history"):
		return ""
	var history: Variant = data.get("message_history")
	if not history is Dictionary:
		return "Saved message history is malformed."
	for key in history.keys():
		if str(key) not in ["blocks", "deliveries", "telepathic_bonds"]:
			return "Saved message history contains an unsupported key."
	if history.has("blocks"):
		var blocks: Variant = history.get("blocks")
		if not blocks is Dictionary or blocks.size() > MAX_BLOCKS:
			return "Saved message blocks are malformed."
		for target_id in blocks.keys():
			if not target_id is String or str(target_id).strip_edges().is_empty() or not _int_in(blocks[target_id], 0, 2000000000):
				return "Saved message block entries must map non-empty target IDs to valid timestamps."
	if history.has("deliveries"):
		var deliveries: Variant = history.get("deliveries")
		if not deliveries is Array or deliveries.size() > MAX_DELIVERIES:
			return "Saved message deliveries are malformed."
		var seen_casts := {}
		for entry in deliveries:
			if not entry is Dictionary:
				return "Saved message delivery entry must be an object."
			var cid := str(entry.get("cast_id", "")).strip_edges()
			var tid := str(entry.get("target_id", "")).strip_edges()
			if cid.is_empty() or seen_casts.has(cid) or tid.is_empty():
				return "Saved message deliveries must have unique cast IDs and a target ID."
			if not entry.get("delivered") is bool or not entry.get("blocked") is bool or not entry.get("cross_plane") is bool:
				return "Saved message delivery flags must be booleans."
			if not _int_in(entry.get("roll", -1), 0, 100) or not _int_in(entry.get("at_seconds", -1), 0, 2000000000):
				return "Saved message delivery roll and timestamp must be valid integers."
			seen_casts[cid] = true
	if history.has("telepathic_bonds"):
		var bonds: Variant = history.get("telepathic_bonds")
		if not bonds is Array or bonds.size() > MAX_BONDS:
			return "Saved telepathic bonds are malformed."
		var seen_bonds := {}
		for bond in bonds:
			if not bond is Dictionary:
				return "Saved telepathic bond must be an object."
			var bid := str(bond.get("bond_id", "")).strip_edges()
			if bid.is_empty() or seen_bonds.has(bid) or str(bond.get("spell_id", "")).strip_edges().is_empty() or str(bond.get("caster_id", "")).strip_edges().is_empty():
				return "Saved telepathic bond requires unique bond_id, spell_id, and caster_id."
			var members: Variant = bond.get("member_ids")
			if not members is Array or members.size() < 2 or members.size() > 16:
				return "Saved telepathic bond requires 2-16 member IDs."
			var seen_members := {}
			for member_id in members:
				if not member_id is String or str(member_id).strip_edges().is_empty() or seen_members.has(member_id):
					return "Saved telepathic bond members must be unique non-empty strings."
				seen_members[member_id] = true
			if not _int_in(bond.get("until_seconds", -1), 0, 2000000000) or not bond.get("same_plane_only") is bool:
				return "Saved telepathic bond expiry and plane rule are invalid."
			seen_bonds[bid] = true
	return ""

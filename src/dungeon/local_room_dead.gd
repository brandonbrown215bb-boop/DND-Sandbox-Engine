## Questioning recorded remains (Speak with Dead and any spell with a question_remains room_effect) in a local room (CXM-41).
## The 10-day mark and the live question session are saved on the remains
## object itself. Answers come only from the remains' authored `knowledge`.
class_name LocalRoomDead
extends RefCounted


static func _body(room: Dictionary, caster: Character, id: String) -> Dictionary:
	var body := LocalRoomRules.get_object(room, id, caster)
	if body.is_empty() or str(body.get("kind", "")) != "remains" or bool(body.get("removed", false)) or body.get("remains") == "destroyed": return {}
	return body


static func session_active(body: Dictionary, caster: Character, now_seconds: int) -> bool:
	var session: Variant = body.get("speak_session")
	return caster != null and session is Dictionary and str(session.get("caster_id", "")) == caster.character_id and now_seconds - int(session.get("started", -KnowledgeRules.DEAD_SECONDS)) < KnowledgeRules.DEAD_SECONDS


## Reached through LocalRoomSpellEffects for any spell whose room_effect is question_remains.
static func cast(room: Dictionary, caster: Character, spell: Dictionary, id: String) -> Dictionary:
	var error := LocalRoomRules._room_spell_caster_error(caster, spell)
	if not error.is_empty(): return LocalRoomRules.failure(error)
	var body := _body(room, caster, id)
	if body.is_empty(): return LocalRoomRules.failure("Choose available recorded remains.")
	if not room.get("party_positions", {}).has(caster.character_id): return LocalRoomRules.failure("The caster must be in this room.")
	var origin := LocalRoomRules.coord(room["party_positions"][caster.character_id])
	var position := LocalRoomRules.coord(body["position"])
	if HexUtils.get_distance(origin, position) > int(spell.get("range", 2)) or not LocalRoomBodies._clear_path(room, origin, position): return LocalRoomRules.failure("Move within 10 feet of the remains.")
	var now := int(GameManager.campaign_elapsed_seconds) + 6
	var probe := body.duplicate(true)
	var started := KnowledgeRules.start_dead_session(probe, now)
	if not started.get("success", false): return LocalRoomRules.failure(str(started.get("message", "The remains can't answer.")))
	var slot := CombatAction.spend_spell_slot(caster, spell)
	if not slot.get("success", false): return LocalRoomRules.failure(str(slot.get("message", "No spell slot remains.")))
	var session := KnowledgeRules.start_dead_session(body, now)
	session["caster_id"] = caster.character_id
	body["speak_session"] = session
	return {"success": true, "seconds": 6, "message": "The remains stir and can answer up to five questions over the next 10 minutes."}


static func ask(room: Dictionary, caster: Character, id: String, question_id: String) -> Dictionary:
	var body := _body(room, caster, id)
	var now := int(GameManager.campaign_elapsed_seconds)
	if body.is_empty() or not session_active(body, caster, now): return LocalRoomRules.failure("No one is speaking with these remains right now.")
	var answer := KnowledgeRules.ask_dead(body.speak_session, body, question_id, now)
	if answer.get("refused", false): return LocalRoomRules.failure(str(answer.message))
	return {"success": bool(answer.get("success", false)), "unknown": bool(answer.get("unknown", false)), "seconds": 0 if answer.get("repeat", false) else 6, "message": str(answer.message)}

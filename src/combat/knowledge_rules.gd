## Authored answers and divination history (CXM-41).
## Every answer comes from authored data; anything not authored is explicit
## unknown. There is no conversation log and no universal GM.
class_name KnowledgeRules
extends RefCounted

const OMENS := ["weal", "woe", "weal_and_woe", "indifference"]
const AUGURY_MAX_MINUTES := 30
const DEAD_QUESTIONS := 5
const DEAD_SECONDS := 600
const DEAD_REUSE_SECONDS := 864000
const DAY_SECONDS := 86400
const SUGGESTION_WORDS := 25
const ATTITUDES := ["friendly", "indifferent", "hostile"]


static func unknown(reason: String = "") -> Dictionary:
	return {"success": false, "unknown": true, "message": "Unknown: %s" % (reason if not reason.is_empty() else "no authored answer is available.")}


static func _refuse(reason: String) -> Dictionary:
	return {"success": false, "refused": true, "message": reason}


# --- Augury -----------------------------------------------------------------

## course: {id, minutes, omen}. A course with no authored omen stays unknown.
## cast_id identifies this cast: replaying it returns the saved result and never
## rerolls. Each cast after the first before a Long Rest has a cumulative 25%
## chance (25, 50, 75...) of a random reading instead of the real one.
## `rolls` may hold "chance" (1-100) and "omen" (index) for fixed results.
static func augury(actor: Character, cast_id: String, course: Dictionary, rolls: Dictionary = {}, max_minutes: int = AUGURY_MAX_MINUTES, random_step_percent: int = 25) -> Dictionary:
	if actor == null or cast_id.is_empty(): return _refuse("Augury needs a caster and a cast.")
	var history: Array = actor.divination_history.get("augury", [])
	for entry in history:
		if str(entry.get("cast_id", "")) == cast_id:
			return {"success": true, "omen": str(entry.omen), "remembered": true, "message": "Omen: %s" % str(entry.omen).replace("_", " ")}
	if course.is_empty() or str(course.get("omen", "")) not in OMENS:
		return unknown("that course of action has no authored omen.")
	var limit := maxi(1, max_minutes)
	if int(course.get("minutes", 0)) < 1 or int(course.minutes) > limit:
		return _refuse("Augury covers a course of action within the next %d minutes." % limit)
	var prior := history.size()
	var random_reading := false
	if prior > 0 and random_step_percent > 0:
		var chance := int(rolls.get("chance", randi_range(1, 100)))
		random_reading = chance <= mini(100, random_step_percent * prior)
	var omen := str(course.omen)
	if random_reading:
		omen = OMENS[int(rolls.get("omen", randi() % OMENS.size())) % OMENS.size()]
	history.append({"cast_id": cast_id, "course_id": str(course.get("id", "")), "omen": omen, "random": random_reading})
	actor.divination_history["augury"] = history
	return {"success": true, "omen": omen, "message": "Omen: %s" % omen.replace("_", " ")}


static func history_error(data: Dictionary) -> String:
	if not data.has("divination_history"): return ""
	var history: Variant = data.divination_history
	if not history is Dictionary: return "Saved divination history is malformed."
	var casts: Variant = history.get("augury", [])
	if not casts is Array or casts.size() > 200: return "Saved Augury history is malformed."
	var seen := {}
	for entry in casts:
		if not entry is Dictionary or str(entry.get("cast_id", "")).is_empty() or seen.has(entry.cast_id) or str(entry.get("omen", "")) not in OMENS:
			return "Saved Augury casts must be unique with a valid omen."
		seen[entry.cast_id] = true
	return ""


## Saved suggestions live on the creature that was told: a list of records.
static func suggestions_error(data: Dictionary) -> String:
	if not data.has("suggestions"): return ""
	var records: Variant = data.suggestions
	if not records is Array or records.size() > 50: return "Saved suggestions are malformed."
	for record in records:
		if not record is Dictionary or str(record.get("caster_id", "")).is_empty() or str(record.get("recipient_id", "")).is_empty() or str(record.get("task_id", "")).is_empty() or str(record.get("ended", "")) not in ["", "completed", "damaged", "expired"]:
			return "A saved suggestion needs caster, recipient, task and a valid ending."
	return ""


static func saved_error(data: Dictionary) -> String:
	var reason := history_error(data)
	if not reason.is_empty(): return reason
	reason = suggestions_error(data)
	if not reason.is_empty(): return reason
	return social_aftermath_error(data)


static func social_aftermath_error(data: Dictionary) -> String:
	var uses: Variant = data.get("feature_uses", {})
	if not uses is Dictionary: return ""
	if uses.has("charm_aftermath"):
		var records: Variant = uses.get("charm_aftermath")
		if not records is Array or records.size() > 100: return "Saved charm aftermath is malformed."
		for entry in records:
			if not entry is Dictionary or str(entry.get("caster_id", "")).strip_edges().is_empty():
				return "A saved charm aftermath record needs a caster."
			if entry.has("at_seconds") and not ResourcePoolRules._integer(entry.at_seconds, 0, 2000000000):
				return "A saved charm aftermath timestamp is invalid."
	if uses.has("attitude_overrides"):
		var overrides: Variant = uses.get("attitude_overrides")
		if not overrides is Dictionary or overrides.size() > 100: return "Saved attitude overrides are malformed."
		for actor_id in overrides:
			if not actor_id is String or str(actor_id).strip_edges().is_empty() or str(overrides[actor_id]) not in ATTITUDES:
				return "Saved attitude overrides must map actor IDs to friendly, indifferent or hostile."
	return ""


## The 10-day mark is saved on the corpse object itself.
static func corpse_error(object: Dictionary) -> String:
	if not object.has("spoken_with_seconds") and not object.has("speak_session"): return ""
	if str(object.get("kind", "")) != "remains": return "Only remains can be questioned."
	if not object.has("spoken_with_seconds") or not ResourcePoolRules._integer(object.spoken_with_seconds, 0, 2000000000): return "A corpse's questioning time is invalid."
	if object.has("speak_session"):
		var session: Variant = object.speak_session
		if not session is Dictionary or not ResourcePoolRules._integer(session.get("started"), 0, 2000000000) or not session.get("asked") is Array or session.asked.size() > DEAD_QUESTIONS or str(session.get("caster_id", "")).is_empty() or str(session.get("corpse_id", "")) != str(object.get("id", "")):
			return "A corpse's question session is invalid."
	return ""


# --- Speak with Dead --------------------------------------------------------

## corpse: {id, undead?, has_mouth? (default true), spoken_with_seconds?, knowledge:{question_id:answer}}.
## Starting marks the corpse; it can't be questioned again for 10 days.
static func start_dead_session(corpse: Dictionary, now_seconds: int) -> Dictionary:
	if corpse.is_empty() or str(corpse.get("id", "")).is_empty(): return _refuse("Choose a corpse.")
	if bool(corpse.get("undead", false)) or str(corpse.get("body_creature_type", "")) == "undead": return _refuse("An undead creature can't be questioned.")
	if not bool(corpse.get("has_mouth", true)): return _refuse("The corpse needs a mouth.")
	if corpse.has("spoken_with_seconds") and now_seconds - int(corpse.spoken_with_seconds) < DEAD_REUSE_SECONDS:
		return _refuse("This corpse was questioned within the last 10 days.")
	corpse["spoken_with_seconds"] = now_seconds
	return {"success": true, "corpse_id": str(corpse.id), "started": now_seconds, "asked": []}


static func ask_dead(session: Dictionary, corpse: Dictionary, question_id: String, now_seconds: int) -> Dictionary:
	if session.is_empty() or str(session.get("corpse_id", "")) != str(corpse.get("id", "")): return _refuse("That is not the corpse you are speaking with.")
	if now_seconds - int(session.started) >= DEAD_SECONDS: return _refuse("The corpse falls silent.")
	var repeat: bool = question_id in session.asked
	if not repeat and session.asked.size() >= DEAD_QUESTIONS: return _refuse("The corpse has answered five questions.")
	if not repeat: session.asked.append(question_id)
	var answers: Variant = corpse.get("knowledge", {})
	var entry: Variant = answers.get(question_id) if answers is Dictionary else null
	var text := str(entry.get("answer", "")) if entry is Dictionary else (str(entry) if entry != null else "")
	if text.is_empty(): return unknown("the corpse doesn't know.")
	return {"success": true, "message": text, "repeat": repeat}


## Authored questions the player can pick: knowledge is {id: {question, answer}}.
static func dead_questions(corpse: Dictionary) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var answers: Variant = corpse.get("knowledge", {})
	if not answers is Dictionary: return result
	for id in answers:
		var entry: Variant = answers[id]
		if entry is Dictionary and not str(entry.get("question", "")).is_empty(): result.append({"id": str(id), "question": str(entry.question)})
	return result


# --- Plants and forecasts ---------------------------------------------------

## source: {facts:[{at_seconds, text}]}. Only facts from the last window (default 24 hours).
static func past_day_facts(source: Dictionary, now_seconds: int, window_seconds: int = DAY_SECONDS) -> Dictionary:
	var texts: Array[String] = []
	var limit := maxi(1, window_seconds)
	for fact in source.get("facts", []):
		if not fact is Dictionary: continue
		var age := now_seconds - int(fact.get("at_seconds", -limit * 100))
		if age >= 0 and age <= limit: texts.append(str(fact.get("text", "")))
	return {"success": true, "facts": texts} if not texts.is_empty() else unknown("nothing happened here that it noticed.")


## place: {forecast:[{from_seconds, text}]}. Looks ahead from now (default 24 hours).
static func forecast(place: Dictionary, now_seconds: int, horizon_seconds: int = DAY_SECONDS) -> Dictionary:
	var limit := maxi(1, horizon_seconds)
	for entry in place.get("forecast", []):
		if not entry is Dictionary: continue
		var ahead := int(entry.get("from_seconds", -1)) - now_seconds
		if ahead >= 0 and ahead <= limit: return {"success": true, "message": str(entry.text)}
	return unknown("no authored forecast for this place.")


# --- Suggestion -------------------------------------------------------------

## task: {id, harmful?, achievable?}. A sentence or two (25 words), safe and
## achievable. Returns the record the caster keeps until it ends.
static func suggest(caster_id: String, recipient_id: String, text: String, task: Dictionary, max_words: int = SUGGESTION_WORDS) -> Dictionary:
	var limit := maxi(1, max_words)
	var words := text.strip_edges().split(" ", false)
	if words.is_empty() or words.size() > limit: return _refuse("A suggestion is at most %d words." % limit)
	if task.is_empty() or str(task.get("id", "")).strip_edges().is_empty(): return unknown("that suggestion isn't a task the creature can act on.")
	if bool(task.get("harmful", false)): return _refuse("A suggestion that would harm the creature fails.")
	if not bool(task.get("achievable", true)): return _refuse("The creature can't actually do that.")
	return {"success": true, "caster_id": caster_id, "recipient_id": recipient_id, "task_id": str(task.id), "ended": ""}


## Keep the record on the creature that was told, so it survives saving.
static func suggest_to(recipient: Character, caster_id: String, text: String, task: Dictionary, max_words: int = SUGGESTION_WORDS) -> Dictionary:
	return suggest_to_entity(recipient, caster_id, text, task, "", max_words)


## Store a validated suggestion on a Character or monster Dictionary, optionally
## linked to a SpellEffects source_id so damage/expiry/dispel ends it.
static func suggest_to_entity(recipient, caster_id: String, text: String, task: Dictionary, source_id: String = "", max_words: int = SUGGESTION_WORDS) -> Dictionary:
	if recipient == null: return _refuse("Suggestion needs a recipient.")
	var recipient_id: String = str(recipient.character_id) if recipient is Character else (str(recipient.get("id", "")) if recipient is Dictionary else "")
	var record := suggest(caster_id, recipient_id, text, task, max_words)
	if not record.get("success", false): return record
	if not source_id.is_empty(): record["source_id"] = source_id
	if recipient is Character:
		recipient.suggestions.append(record)
	elif recipient is Dictionary:
		var list: Array = recipient.get("suggestions", [])
		list.append(record)
		recipient["suggestions"] = list
	return record


## End any active suggestions on target bound to this spell source_id.
static func end_suggestions_for_source(target, source_id: String, end_reason: String) -> Array:
	var ended: Array = []
	if target == null or source_id.is_empty(): return ended
	var records: Variant = target.suggestions if target is Character else target.get("suggestions", []) if target is Dictionary else []
	if not records is Array: return ended
	var event := "damaged" if end_reason == "damage" else ("completed" if end_reason == "completed" else "expired")
	for record in records:
		if record is Dictionary and str(record.get("source_id", "")) == source_id and str(record.get("ended", "")).is_empty():
			suggestion_event(record, event)
			ended.append(record)
	return ended


# --- Charm aftermath and per-actor attitudes --------------------------------

static func charm_aftermath_records(target) -> Array:
	if target is Character:
		var list: Variant = target.feature_uses.get("charm_aftermath", [])
		return list if list is Array else []
	if target is Dictionary:
		var list: Variant = target.get("charm_aftermath", [])
		return list if list is Array else []
	return []


static func record_charm_awareness(target, caster_id: String, source_id: String = "", spell_id: String = "", end_reason: String = "", at_seconds: int = -1) -> Dictionary:
	if target == null or caster_id.strip_edges().is_empty(): return {}
	var entry := {
		"caster_id": caster_id,
		"source_id": source_id,
		"spell_id": spell_id,
		"end_reason": end_reason,
		"at_seconds": at_seconds if at_seconds >= 0 else int(GameManager.campaign_elapsed_seconds),
	}
	var list := charm_aftermath_records(target).duplicate(true)
	list.append(entry)
	while list.size() > 100: list.pop_front()
	if target is Character:
		target.feature_uses["charm_aftermath"] = list
	elif target is Dictionary:
		target["charm_aftermath"] = list
	return entry


static func knows_was_charmed_by(target, caster_id: String) -> bool:
	if target == null or caster_id.strip_edges().is_empty(): return false
	for entry in charm_aftermath_records(target):
		if entry is Dictionary and str(entry.get("caster_id", "")) == caster_id:
			return true
	return false


static func attitude_overrides(target) -> Dictionary:
	if target is Character:
		var map: Variant = target.feature_uses.get("attitude_overrides", {})
		return map if map is Dictionary else {}
	if target is Dictionary:
		var map: Variant = target.get("attitude_overrides", {})
		return map if map is Dictionary else {}
	return {}


static func set_attitude_override(target, toward_id: String, attitude: String) -> bool:
	if target == null or toward_id.strip_edges().is_empty() or attitude not in ATTITUDES: return false
	var map := attitude_overrides(target).duplicate(true)
	map[toward_id] = attitude
	if target is Character:
		target.feature_uses["attitude_overrides"] = map
	elif target is Dictionary:
		target["attitude_overrides"] = map
	return true


## The suggestion ends on completion, on damage to the recipient, or on expiry.
static func suggestion_event(record: Dictionary, event: String) -> Dictionary:
	if not record.get("ended", "").is_empty() or event not in ["completed", "damaged", "expired"]: return record
	record["ended"] = event
	return record


## An objective is awarded only to the suggested recipient, for the suggested
## task, once its child task is actually finished.
static func suggestion_award(record: Dictionary, claimant_id: String, task_id: String, child_finished: bool) -> bool:
	return str(record.get("ended", "")) == "completed" and claimant_id == str(record.get("recipient_id", "")) and task_id == str(record.get("task_id", "")) and child_finished

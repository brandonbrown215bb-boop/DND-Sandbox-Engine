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
static func augury(actor: Character, cast_id: String, course: Dictionary, rolls: Dictionary = {}) -> Dictionary:
	if actor == null or cast_id.is_empty(): return _refuse("Augury needs a caster and a cast.")
	var history: Array = actor.divination_history.get("augury", [])
	for entry in history:
		if str(entry.get("cast_id", "")) == cast_id:
			return {"success": true, "omen": str(entry.omen), "remembered": true, "message": "Omen: %s" % str(entry.omen).replace("_", " ")}
	if course.is_empty() or str(course.get("omen", "")) not in OMENS:
		return unknown("that course of action has no authored omen.")
	if int(course.get("minutes", 0)) < 1 or int(course.minutes) > AUGURY_MAX_MINUTES:
		return _refuse("Augury covers a course of action within the next 30 minutes.")
	var prior := history.size()
	var random_reading := false
	if prior > 0:
		var chance := int(rolls.get("chance", randi_range(1, 100)))
		random_reading = chance <= mini(100, 25 * prior)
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
	return reason if not reason.is_empty() else suggestions_error(data)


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

## source: {facts:[{at_seconds, text}]}. Only facts from the last 24 hours.
static func past_day_facts(source: Dictionary, now_seconds: int) -> Dictionary:
	var texts: Array[String] = []
	for fact in source.get("facts", []):
		if not fact is Dictionary: continue
		var age := now_seconds - int(fact.get("at_seconds", -DAY_SECONDS * 100))
		if age >= 0 and age <= DAY_SECONDS: texts.append(str(fact.get("text", "")))
	return {"success": true, "facts": texts} if not texts.is_empty() else unknown("nothing happened here that it noticed.")


## place: {forecast:[{from_seconds, text}]}. Looks 24 hours ahead from now.
static func forecast(place: Dictionary, now_seconds: int) -> Dictionary:
	for entry in place.get("forecast", []):
		if not entry is Dictionary: continue
		var ahead := int(entry.get("from_seconds", -1)) - now_seconds
		if ahead >= 0 and ahead <= DAY_SECONDS: return {"success": true, "message": str(entry.text)}
	return unknown("no authored forecast for this place.")


# --- Suggestion -------------------------------------------------------------

## task: {id, harmful?, achievable?}. A sentence or two (25 words), safe and
## achievable. Returns the record the caster keeps until it ends.
static func suggest(caster_id: String, recipient_id: String, text: String, task: Dictionary) -> Dictionary:
	var words := text.strip_edges().split(" ", false)
	if words.is_empty() or words.size() > SUGGESTION_WORDS: return _refuse("A suggestion is at most 25 words.")
	if task.is_empty(): return unknown("that suggestion isn't a task the creature can act on.")
	if bool(task.get("harmful", false)): return _refuse("A suggestion that would harm the creature fails.")
	if not bool(task.get("achievable", true)): return _refuse("The creature can't actually do that.")
	return {"success": true, "caster_id": caster_id, "recipient_id": recipient_id, "task_id": str(task.id), "ended": ""}


## Keep the record on the creature that was told, so it survives saving.
static func suggest_to(recipient: Character, caster_id: String, text: String, task: Dictionary) -> Dictionary:
	var record := suggest(caster_id, recipient.character_id, text, task)
	if record.get("success", false): recipient.suggestions.append(record)
	return record


## The suggestion ends on completion, on damage to the recipient, or on expiry.
static func suggestion_event(record: Dictionary, event: String) -> Dictionary:
	if not record.get("ended", "").is_empty() or event not in ["completed", "damaged", "expired"]: return record
	record["ended"] = event
	return record


## An objective is awarded only to the suggested recipient, for the suggested
## task, once its child task is actually finished.
static func suggestion_award(record: Dictionary, claimant_id: String, task_id: String, child_finished: bool) -> bool:
	return str(record.get("ended", "")) == "completed" and claimant_id == str(record.get("recipient_id", "")) and task_id == str(record.get("task_id", "")) and child_finished

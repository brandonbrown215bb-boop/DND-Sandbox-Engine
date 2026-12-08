## Eligibility for spoken, written, signed, and telepathic exchanges between represented actors.
class_name CommunicationRules
extends RefCounted

const DEFAULT_RANGE_FEET := 30
const SPOKEN_SOUND := {"volume":"whisper", "range_feet":DEFAULT_RANGE_FEET}
const FALLBACK_STANDARD_LANGUAGES := ["Common Sign Language", "Draconic", "Dwarvish", "Elvish", "Giant", "Gnomish", "Goblin", "Halfling", "Orc"]
const FALLBACK_RARE_LANGUAGES := ["Abyssal", "Celestial", "Deep Speech", "Druidic", "Infernal", "Primordial", "Sylvan", "Thieves' Cant", "Undercommon"]
const FALLBACK_PRIMORDIAL_DIALECTS := ["Aquan", "Auran", "Ignan", "Terran"]
const FALLBACK_SIGNED_LANGUAGES := ["Common Sign Language"]


static func _languages_table() -> Dictionary:
	return DataLoader.get_languages_table() if DataLoader != null else {}


static func standard_languages() -> Array[String]:
	var result: Array[String] = []
	var raw: Variant = _languages_table().get("standard_choices", FALLBACK_STANDARD_LANGUAGES)
	if raw is Array:
		for entry in raw:
			result.append(str(entry))
	return result


static func rare_languages() -> Array[String]:
	var result: Array[String] = []
	var raw: Variant = _languages_table().get("rare_choices", FALLBACK_RARE_LANGUAGES)
	if raw is Array:
		for entry in raw:
			result.append(str(entry))
	return result


static func primordial_dialects() -> Array[String]:
	var result: Array[String] = []
	var raw: Variant = _languages_table().get("primordial_dialects", FALLBACK_PRIMORDIAL_DIALECTS)
	if raw is Array:
		for entry in raw:
			result.append(str(entry))
	return result


static func signed_languages() -> Array[String]:
	var result: Array[String] = []
	var raw: Variant = _languages_table().get("signed_languages", FALLBACK_SIGNED_LANGUAGES)
	if raw is Array:
		for entry in raw:
			result.append(str(entry))
	return result


static func creation_language_count() -> int:
	var creation: Variant = _languages_table().get("creation", {})
	if creation is Dictionary and creation.has("choose_standard"):
		return maxi(0, int(creation.get("choose_standard", 2)))
	return 2


static func fixed_languages(race_id: String, class_id: String) -> Array[String]:
	var result: Array[String] = []
	var creation: Variant = _languages_table().get("creation", {})
	var fixed: Variant = creation.get("fixed", ["Common"]) if creation is Dictionary else ["Common"]
	if fixed is Array:
		for lang in fixed:
			var name := str(lang)
			if not name.is_empty() and name not in result:
				result.append(name)
	var race_data: Dictionary = DataLoader.get_race(race_id) if DataLoader != null and not race_id.is_empty() else {}
	for lang in race_data.get("languages", []):
		var name := str(lang)
		if name != "Choice" and not name.is_empty() and name not in result:
			result.append(name)
	for lang in class_secret_languages(class_id):
		var name := str(lang)
		if not name.is_empty() and name not in result:
			result.append(name)
	return result


static func available_creation_languages(race_id: String = "", class_id: String = "") -> Array[String]:
	var fixed := fixed_languages(race_id, class_id)
	var result: Array[String] = []
	for lang in standard_languages():
		if lang not in fixed:
			result.append(lang)
	return result


static func default_creation_languages(race_id: String = "", class_id: String = "") -> Array[String]:
	var available := available_creation_languages(race_id, class_id)
	var count := creation_language_count()
	var result: Array[String] = []
	for i in mini(count, available.size()):
		result.append(available[i])
	return result


static func creation_languages_error(chosen: Variant, race_id: String = "", class_id: String = "") -> String:
	var count := creation_language_count()
	if not chosen is Array or chosen.size() != count:
		return "Choose %d distinct Standard languages." % count
	var allowed := available_creation_languages(race_id, class_id)
	var seen: Dictionary = {}
	for entry in chosen:
		if not entry is String or str(entry).strip_edges().is_empty():
			return "Each chosen language must be a Standard language."
		var name := str(entry)
		if seen.has(name):
			return "Choose %d distinct Standard languages." % count
		if name not in allowed:
			return "%s is not an available Standard creation language." % name
		seen[name] = true
	return ""


static func _is_primordial(language: String) -> bool:
	return language == "Primordial" or language in primordial_dialects()


static func languages_match(lang_a: String, lang_b: String) -> bool:
	if lang_a.is_empty() or lang_b.is_empty():
		return false
	if lang_a == lang_b:
		return true
	return _is_primordial(lang_a) and _is_primordial(lang_b)


static func secret_script_rule(language: String) -> Dictionary:
	var scripts: Variant = _languages_table().get("secret_scripts", {})
	if scripts is Dictionary and scripts.has(language) and scripts[language] is Dictionary:
		return scripts[language]
	if language == "Druidic":
		return {"hidden": true, "notice_dc": 15, "magic_literal_only": true}
	return {}


static func known_languages(actor: Variant) -> Array:
	if actor is Character:
		return actor.known_languages
	if actor is Dictionary:
		var declared: Variant = actor.get("languages", [])
		return declared if declared is Array else []
	return []


## Languages a class teaches at level 1 (secret languages, never granted by species).
static func class_secret_languages(class_id: String) -> Array:
	match class_id:
		"druid": return ["Druidic"]
		"rogue": return ["Thieves' Cant"]
	return []


static func saved_languages_error(data: Dictionary) -> String:
	if not data.has("known_languages"):
		return ""
	var languages: Variant = data.get("known_languages")
	if not languages is Array or languages.size() > 64:
		return "Known languages must be an array of at most 64 entries."
	var seen: Dictionary = {}
	for language in languages:
		if not language is String or str(language).strip_edges().is_empty() or str(language).length() > 80 or seen.has(language):
			return "Known language entries must be unique, nonempty strings."
		seen[language] = true
	return ""


static func definition_languages_error(data: Dictionary) -> String:
	if not data.has("languages"):
		return ""
	var languages: Variant = data.get("languages")
	if not languages is Array or languages.size() > 64:
		return "Declared creature languages must be an array of at most 64 entries."
	var seen: Dictionary = {}
	for language in languages:
		if not language is String or str(language).strip_edges().is_empty() or str(language).length() > 80 or seen.has(language):
			return "Declared creature languages must be unique, nonempty strings."
		seen[language] = true
	return ""


static func shared_language(speaker: Variant, listener: Variant) -> String:
	var listener_languages: Array = known_languages(listener)
	var spoken: Array = known_languages(speaker)
	for language in spoken:
		var spoken_name := str(language)
		for heard in listener_languages:
			if languages_match(spoken_name, str(heard)):
				return spoken_name
	# Comprehend Languages / Tongues: the listener understands any language it hears.
	if not spoken.is_empty() and (_condition(listener, "comprehending") or _condition(listener, "tongues")):
		return str(spoken[0])
	# Tongues on the speaker: anyone who knows at least one language understands them.
	if _condition(speaker, "tongues") and not listener_languages.is_empty():
		return str(listener_languages[0])
	return ""


static func knows_language(actor: Variant, language: String) -> bool:
	for known in known_languages(actor):
		if languages_match(str(known), language):
			return true
	return false


## Read a written message or inscription.
## record: {language: String, text: String, hidden?: bool, notice_dc?: int}
## options: {touching?: bool (default true), int_check_total?: int (default -1)}
## Comprehend Languages reads literal meaning only while touching the surface.
## Tongues applies to spoken languages only and does not read unknown writing.
## Secret hidden scripts (e.g. Druidic) are auto-read by speakers; others need
## an Intelligence check >= notice_dc (15) to notice the message's presence, and
## still cannot decipher it without magic.
static func read_written(reader: Variant, record: Dictionary, options: Dictionary = {}) -> Dictionary:
	if reader == null or not _alive(reader):
		return {"noticed": false, "understood": false, "text": "", "reason": "The reader cannot read right now."}
	if _condition(reader, "blinded"):
		return {"noticed": false, "understood": false, "text": "", "reason": "The reader cannot see the writing."}
	var language := str(record.get("language", "")).strip_edges()
	var text := str(record.get("text", ""))
	if language.is_empty() or text.is_empty():
		return {"noticed": false, "understood": false, "text": "", "reason": "There is no readable writing here."}
	var script_rule := secret_script_rule(language)
	var is_hidden := bool(record.get("hidden", script_rule.get("hidden", false)))
	var notice_dc := int(record.get("notice_dc", script_rule.get("notice_dc", 15)))
	var touching := bool(options.get("touching", true))
	var int_check_total := int(options.get("int_check_total", -1))
	if knows_language(reader, language):
		return {"noticed": true, "understood": true, "literal_only": false, "language": language, "text": text, "reason": ""}
	if is_hidden:
		var noticed := int_check_total >= notice_dc
		if not noticed:
			return {"noticed": false, "understood": false, "language": language, "text": "", "reason": "You notice nothing unusual."}
		if _condition(reader, "comprehending") and touching:
			return {"noticed": true, "understood": true, "literal_only": true, "language": language, "text": text, "reason": ""}
		return {"noticed": true, "understood": false, "deciphered": false, "language": language, "text": "", "reason": "You spot a hidden %s message, but cannot decipher it without magic." % language}
	if _condition(reader, "comprehending"):
		if touching:
			return {"noticed": true, "understood": true, "literal_only": true, "language": language, "text": text, "reason": ""}
		return {"noticed": true, "understood": false, "language": language, "text": "", "reason": "Comprehend Languages requires touching the written surface."}
	return {"noticed": true, "understood": false, "language": language, "text": "", "reason": "You cannot read %s." % language}


static func inscription_error(object: Dictionary) -> String:
	if not object.has("inscription"):
		return ""
	var record: Variant = object.get("inscription")
	if not record is Dictionary:
		return "Object inscription must be an object."
	var language := str(record.get("language", "")).strip_edges()
	var text := str(record.get("text", "")).strip_edges()
	if language.is_empty() or language.length() > 80 or text.is_empty() or text.length() > 2000:
		return "Object inscription needs a non-empty language and text."
	if record.has("hidden") and not record.hidden is bool:
		return "Object inscription hidden flag must be boolean."
	if record.has("notice_dc") and (not (record.notice_dc is int or (record.notice_dc is float and record.notice_dc == floorf(record.notice_dc))) or int(record.notice_dc) < 1 or int(record.notice_dc) > 40):
		return "Object inscription notice_dc must be 1-40."
	return ""


## Signed communication (e.g. Common Sign Language): visual, works while silenced
## or deafened, fails if either actor is blinded or on a different plane.
static func sign_eligibility_error(signer: Variant, observer: Variant, signer_position: Vector2i, observer_position: Vector2i, grid: HexGrid, spatial_context: Dictionary, range_feet: int = DEFAULT_RANGE_FEET) -> String:
	if signer == null or not _alive(signer) or _incapacitated(signer):
		return "The signer cannot sign now."
	if observer == null or not _alive(observer) or _incapacitated(observer) or _condition(observer, "blinded"):
		return "The observer cannot see signs."
	if range_feet < 1 or range_feet > DEFAULT_RANGE_FEET:
		return "The signing range is invalid."
	var shared_signed := ""
	for lang in signed_languages():
		if knows_language(signer, lang) and (knows_language(observer, lang) or _condition(observer, "comprehending") or _condition(observer, "tongues")):
			shared_signed = lang
			break
	if shared_signed.is_empty():
		return "The actors do not share a signed language."
	if PhysicalFactsRules.get_plane(signer, spatial_context) != PhysicalFactsRules.get_plane(observer, spatial_context):
		return "The actors are on different planes."
	if grid == null or not grid.has_tile(signer_position) or not grid.has_tile(observer_position):
		return "Signing has no represented line of sight."
	if HexUtils.get_distance(signer_position, observer_position) * 5 > range_feet or not Targeting.has_line_of_sight(signer_position, observer_position, grid):
		return "The observer cannot see the signer across this distance or obstruction."
	return ""


## Telepathic communication through an active Telepathic Bond.
## Works over any distance on the same plane regardless of shared language,
## even while Silenced or Deafened.
static func can_communicate_telepathically(speaker: Variant, listener: Variant, now_seconds: int, spatial_context: Dictionary = {}) -> Dictionary:
	if speaker == null or not _alive(speaker) or listener == null or not _alive(listener):
		return {"ok": false, "reason": "Both creatures must be alive to communicate telepathically."}
	var bond := MessageRules.share_telepathic_bond(speaker, listener, now_seconds, spatial_context)
	if bond.is_empty():
		return {"ok": false, "reason": "The creatures do not share an active same-plane telepathic bond."}
	return {"ok": true, "bond_id": str(bond.get("bond_id", "")), "spell_id": str(bond.get("spell_id", ""))}


static func speaker_error(speaker: Variant) -> String:
	if speaker == null or not _alive(speaker) or _incapacitated(speaker):
		return "The speaker cannot speak now."
	if _condition(speaker, "silenced"):
		return "The speaker cannot make a sound."
	if known_languages(speaker).is_empty():
		return "The speaker has no declared spoken language."
	return ""


static func eligibility_error(speaker: Variant, listener: Variant, speaker_position: Vector2i, listener_position: Vector2i, grid: HexGrid, spatial_context: Dictionary, range_feet: int = DEFAULT_RANGE_FEET) -> String:
	var reason: String = speaker_error(speaker)
	if not reason.is_empty():
		return reason
	if listener == null or not _alive(listener) or _incapacitated(listener) or _condition(listener, "deafened") or _condition(listener, "silenced"):
		return "The listener cannot hear speech."
	if range_feet < 1 or range_feet > DEFAULT_RANGE_FEET:
		return "The communication range is invalid."
	var language: String = shared_language(speaker, listener)
	if language.is_empty():
		return "The listener does not understand a language the speaker knows."
	if PhysicalFactsRules.get_plane(speaker, spatial_context) != PhysicalFactsRules.get_plane(listener, spatial_context):
		return "The actors are on different planes."
	if grid == null or not grid.has_tile(speaker_position) or not grid.has_tile(listener_position):
		return "Speech has no represented sound route."
	if not CombatNoiseRules.can_hear(listener, listener_position, speaker_position, grid, {"volume":"whisper", "range_feet":range_feet}, speaker, spatial_context):
		return "The listener cannot hear the speaker across this distance or obstruction."
	return ""


static func can_communicate(speaker: Variant, listener: Variant, speaker_position: Vector2i, listener_position: Vector2i, grid: HexGrid, spatial_context: Dictionary, range_feet: int = DEFAULT_RANGE_FEET) -> bool:
	return eligibility_error(speaker, listener, speaker_position, listener_position, grid, spatial_context, range_feet).is_empty()


static func _alive(actor: Variant) -> bool:
	return bool(actor.get("is_alive", true)) and int(actor.get("current_hp", 1)) > 0 if actor is Dictionary else actor.is_alive if actor is Character else false


static func _incapacitated(actor: Variant) -> bool:
	return CombatAction.is_incapacitated(actor)


static func _condition(actor: Variant, condition: String) -> bool:
	return CombatPerception._has_condition(actor, condition)

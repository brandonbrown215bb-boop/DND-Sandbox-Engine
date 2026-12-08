## CXM-41 checks: authored answers and divination history.
class_name Cxm41Checks
extends RefCounted

static func _caster() -> Character:
	var c := Character.new()
	c.initialize("CXM41 Seer", "human", "cleric", AbilityScores.new(), "gold", {})
	return c


static func run(check: Callable) -> void:
	_augury(check)
	_dead(check)
	_facts(check)
	_suggestion(check)
	_saved(check)
	_room_dead(check)
	_room_spell_rename(check)
	_augury_spell_data(check)
	_forecast_and_plants_data(check)
	_suggestion_spell_data(check)
	_attitudes_and_charm_aftermath(check)


static func _augury(check: Callable) -> void:
	var seer := _caster()
	var course := {"id": "open_door", "minutes": 10, "omen": "woe"}
	check.call(KnowledgeRules.augury(seer, "a", {}).get("unknown", false), "CXM-41 Augury about an unauthored course stays unknown and spends no history")
	check.call(seer.divination_history.is_empty(), "CXM-41 unknown Augury leaves no history")
	check.call(KnowledgeRules.augury(seer, "a", {"id": "x", "minutes": 45, "omen": "weal"}).get("refused", false), "CXM-41 Augury refuses a course longer than 30 minutes")
	check.call(KnowledgeRules.augury(seer, "a", course).omen == "woe", "CXM-41 first Augury is always the real omen")
	var again := KnowledgeRules.augury(seer, "a", course, {"chance": 1, "omen": 0})
	check.call(again.get("remembered", false) and again.omen == "woe" and seer.divination_history.augury.size() == 1, "CXM-41 replaying the same cast returns the saved omen without rerolling")
	var second := KnowledgeRules.augury(seer, "b", course, {"chance": 25, "omen": 0})
	check.call(second.omen == "weal" and seer.divination_history.augury[1].random, "CXM-41 second cast gives a random reading on a roll of 25 or less")
	var clean := KnowledgeRules.augury(seer, "c", course, {"chance": 51, "omen": 0})
	check.call(clean.omen == "woe" and not seer.divination_history.augury[2].random, "CXM-41 third cast is 50% and a roll of 51 keeps the real omen")
	var restored := _caster()
	restored.from_dict(seer.to_dict())
	check.call(restored.divination_history == seer.divination_history, "CXM-41 Augury history survives save and load")
	var malformed := seer.to_dict()
	malformed["divination_history"] = {"augury": [{"cast_id": "z", "omen": "bad"}]}
	check.call(not KnowledgeRules.history_error(malformed).is_empty(), "CXM-41 a malformed Augury record fails save preflight")
	seer.long_rest()
	check.call(seer.divination_history.is_empty(), "CXM-41 a Long Rest clears Augury history")


static func _dead(check: Callable) -> void:
	var corpse := {"id": "sentry", "knowledge": {"killer": {"question": "Who killed you?", "answer": "A hooded woman."}}}
	var session := KnowledgeRules.start_dead_session(corpse, 1000)
	check.call(session.get("success", false), "CXM-41 Speak with Dead starts on a corpse with a mouth")
	check.call(KnowledgeRules.ask_dead(session, corpse, "killer", 1100).message == "A hooded woman.", "CXM-41 the corpse gives its authored answer")
	check.call(KnowledgeRules.ask_dead(session, corpse, "vault", 1100).get("unknown", false), "CXM-41 an unauthored question stays unknown")
	check.call(KnowledgeRules.ask_dead(session, {"id": "other"}, "killer", 1100).get("refused", false), "CXM-41 a different corpse can't use the session")
	for i in 3: KnowledgeRules.ask_dead(session, corpse, "q%d" % i, 1200)
	check.call(KnowledgeRules.ask_dead(session, corpse, "killer", 1200).get("repeat", false), "CXM-41 repeating an answered question is free")
	check.call(KnowledgeRules.ask_dead(session, corpse, "extra", 1200).get("refused", false), "CXM-41 the sixth question is refused")
	check.call(KnowledgeRules.dead_questions(corpse).size() == 1, "CXM-41 authored questions are listed for the picker")
	var fresh := KnowledgeRules.start_dead_session({"id": "late", "knowledge": {}}, 0)
	check.call(KnowledgeRules.ask_dead(fresh, {"id": "late", "knowledge": {}}, "q", 600).get("refused", false), "CXM-41 the corpse is silent after 10 minutes")
	check.call(KnowledgeRules.start_dead_session(corpse, 1000 + 863999).get("refused", false), "CXM-41 the same corpse can't be questioned again within 10 days")
	check.call(KnowledgeRules.start_dead_session(corpse, 1000 + 864000).get("success", false), "CXM-41 the same corpse can be questioned after 10 days")
	check.call(KnowledgeRules.start_dead_session({"id": "z", "undead": true}, 0).get("refused", false) and KnowledgeRules.start_dead_session({"id": "h", "has_mouth": false}, 0).get("refused", false), "CXM-41 undead and mouthless corpses are refused")


static func _facts(check: Callable) -> void:
	var tree := {"facts": [{"at_seconds": 1000, "text": "Old"}, {"at_seconds": 200000, "text": "A rider passed."}]}
	var recent := KnowledgeRules.past_day_facts(tree, 250000)
	check.call(recent.facts == ["A rider passed."], "CXM-41 a plant reports only the past day's facts")
	check.call(KnowledgeRules.past_day_facts({}, 5).get("unknown", false), "CXM-41 a plant with no authored facts stays unknown")
	var place := {"forecast": [{"from_seconds": 100, "text": "Clear skies."}]}
	check.call(KnowledgeRules.forecast(place, 0).message == "Clear skies." and KnowledgeRules.forecast(place, 200000).get("unknown", false) and KnowledgeRules.forecast({}, 0).get("unknown", false), "CXM-41 forecast covers the next 24 hours only and is unknown elsewhere")


static func _suggestion(check: Callable) -> void:
	var task := {"id": "fetch_water"}
	var long_text := " ".join(PackedStringArray(range(26).map(func(i): return "w")))
	check.call(KnowledgeRules.suggest("c", "r", long_text, task).get("refused", false), "CXM-41 a 26-word suggestion is refused")
	check.call(KnowledgeRules.suggest("c", "r", "Fetch water.", {"id": "x", "harmful": true}).get("refused", false) and KnowledgeRules.suggest("c", "r", "Fly home.", {"id": "y", "achievable": false}).get("refused", false), "CXM-41 harmful or impossible suggestions are refused")
	check.call(KnowledgeRules.suggest("c", "r", "Fetch water.", {}).get("unknown", false), "CXM-41 an unrepresented task stays unknown")
	var record := KnowledgeRules.suggest("c", "r", "Fetch water from the well.", task)
	check.call(not KnowledgeRules.suggestion_award(record, "r", "fetch_water", true), "CXM-41 an unfinished suggestion awards nothing")
	KnowledgeRules.suggestion_event(record, "completed")
	check.call(not KnowledgeRules.suggestion_award(record, "other", "fetch_water", true) and not KnowledgeRules.suggestion_award(record, "r", "fetch_water", false), "CXM-41 wrong recipient or unfinished child task can't award")
	check.call(KnowledgeRules.suggestion_award(record, "r", "fetch_water", true), "CXM-41 the real recipient finishing the task awards it")
	var hurt := KnowledgeRules.suggest("c", "r", "Fetch water.", task)
	KnowledgeRules.suggestion_event(hurt, "damaged")
	KnowledgeRules.suggestion_event(hurt, "completed")
	check.call(hurt.ended == "damaged" and not KnowledgeRules.suggestion_award(hurt, "r", "fetch_water", true), "CXM-41 damage ends the suggestion and it can't be completed afterwards")


static func _saved(check: Callable) -> void:
	var target := _caster()
	target.character_id = "cxm41-target"
	var record := KnowledgeRules.suggest_to(target, "caster", "Fetch water from the well.", {"id": "fetch_water"})
	KnowledgeRules.suggestion_event(record, "damaged")
	var restored := _caster()
	restored.from_dict(target.to_dict())
	check.call(restored.suggestions.size() == 1 and restored.suggestions[0].ended == "damaged", "CXM-41 a suggestion is saved on the creature that was told, with its ending")
	var bad := target.to_dict()
	bad["suggestions"] = [{"caster_id": "c", "recipient_id": "r", "task_id": "t", "ended": "bogus"}]
	check.call(not KnowledgeRules.saved_error(bad).is_empty(), "CXM-41 a malformed saved suggestion fails save preflight")
	check.call(KnowledgeRules.suggest_to(target, "c", "x", {"id": "y", "harmful": true}).get("refused", false) and target.suggestions.size() == 1, "CXM-41 a refused suggestion is not stored")
	check.call(KnowledgeRules.corpse_error({"kind": "remains", "spoken_with_seconds": 5}).is_empty() and not KnowledgeRules.corpse_error({"kind": "remains", "spoken_with_seconds": -1}).is_empty() and not KnowledgeRules.corpse_error({"kind": "door", "spoken_with_seconds": 5}).is_empty(), "CXM-41 a corpse's questioning time is validated on the corpse itself")


static func _room_dead(check: Callable) -> void:
	GameManager.campaign_elapsed_seconds = 0
	var caster := _caster()
	caster.character_id = "cxm41:speaker"
	caster.known_spells.assign(["speak_with_dead"])
	caster.spell_slots = {"3": 1}
	caster.inventory.unequip(Inventory.Slot.SHIELD)
	caster.inventory.add_item("component_pouch")
	var knowledge := {"killer": {"question": "Who killed you?", "answer": "A hooded woman."}}
	var room := {"id": "cxm41:room", "cells": [[0,0],[1,0],[2,0],[3,0],[4,0]], "walls": [], "party_positions": {caster.character_id: [0,0]}, "objects": [
		{"id": "near", "name": "Sentry remains", "kind": "remains", "position": [1,0], "size": "Medium", "body_creature_type": "humanoid", "remains": "bones", "hp": 10, "contents": [], "knowledge": knowledge},
		{"id": "far", "name": "Far remains", "kind": "remains", "position": [4,0], "size": "Medium", "body_creature_type": "humanoid", "remains": "bones", "hp": 10, "contents": []},
		{"id": "ghoul", "name": "Ghoul remains", "kind": "remains", "position": [1,0], "size": "Medium", "body_creature_type": "undead", "remains": "bones", "hp": 10, "contents": []}]}
	check.call(not LocalRoomDead.ask(room, caster, "near", "killer").get("success", true), "CXM-41 no questions can be asked before the spell is cast")
	check.call(not LocalRoomSpellEffects.cast(room, caster, "speak_with_dead", "far", [caster]).get("success", true) and caster.spell_slots["3"] == 1, "CXM-41 remains out of range are refused without spending the slot")
	check.call(not LocalRoomSpellEffects.cast(room, caster, "speak_with_dead", "ghoul", [caster]).get("success", true) and caster.spell_slots["3"] == 1, "CXM-41 undead remains are refused without spending the slot")
	var cast := LocalRoomSpellEffects.cast(room, caster, "speak_with_dead", "near", [caster])
	check.call(cast.get("success", false) and caster.spell_slots["3"] == 0 and KnowledgeRules.corpse_error(room.objects[0]).is_empty(), "CXM-41 casting spends the slot and saves the mark and session on the remains")
	var answer := LocalRoomDead.ask(room, caster, "near", "killer")
	check.call(answer.get("success", false) and answer.message == "A hooded woman." and answer.seconds == 6, "CXM-41 the remains give their authored answer")
	check.call(LocalRoomDead.ask(room, caster, "near", "killer").seconds == 0, "CXM-41 asking the same question again is free")
	check.call(LocalRoomDead.ask(room, caster, "near", "vault").get("unknown", false), "CXM-41 an unauthored question stays unknown")
	var other := _caster()
	other.character_id = "cxm41:other"
	check.call(not LocalRoomDead.ask(room, other, "near", "killer").get("success", true), "CXM-41 only the caster can question the remains")
	caster.spell_slots["3"] = 1
	check.call(not LocalRoomSpellEffects.cast(room, caster, "speak_with_dead", "near", [caster]).get("success", true), "CXM-41 the same remains can't be questioned again within 10 days")
	GameManager.campaign_elapsed_seconds = 700
	check.call(not LocalRoomDead.ask(room, caster, "near", "killer").get("success", true), "CXM-41 the remains fall silent after 10 minutes")
	GameManager.campaign_elapsed_seconds = 0


## ADR-0018: room spells come from their room_effect data, not their IDs.
## Each one is copied under a made-up ID; the copy must still be offered,
## cast, spend its slot and stay out of combat.
static func _room_spell_rename(check: Callable) -> void:
	GameManager.campaign_elapsed_seconds = 0
	var added: Array[String] = []
	for original_id in ["sending", "remove_curse", "mending", "create_food_and_water", "speak_with_dead"]:
		var copy := DataLoader.get_spell(original_id).duplicate(true)
		copy["id"] = "renamed_%s" % original_id
		copy["name"] = "Renamed %s" % original_id
		DataLoader.spells[copy.id] = copy
		added.append(str(copy.id))
	var caster := _caster()
	caster.character_id = "cxm41:renamer"
	caster.known_spells.assign(added)
	caster.spell_slots = {"3": 5}
	caster.inventory.unequip(Inventory.Slot.SHIELD)
	caster.inventory.add_item("component_pouch")
	var friend := _caster()
	friend.character_id = "cxm41:friend"
	friend.add_condition("cursed", 100)
	var party: Array = [caster, friend]
	var room := {"id": "cxm41:rename_room", "cells": [[0,0],[1,0],[2,0],[3,0],[0,1],[1,1]], "walls": [], "party_positions": {caster.character_id: [0,0], friend.character_id: [1,0]}, "objects": [
		{"id": "bones", "name": "Old bones", "kind": "remains", "position": [0,1], "size": "Medium", "body_creature_type": "humanoid", "remains": "bones", "hp": 10, "contents": [], "knowledge": {"who": {"question": "Who are you?", "answer": "A guard."}}}]}
	var listed := LocalRoomSpellEffects.known(caster, "other_party_member").map(func(sp): return sp.id) + LocalRoomSpellEffects.known(caster, "party_member").map(func(sp): return sp.id) + LocalRoomSpellEffects.known(caster, "self").map(func(sp): return sp.id) + LocalRoomSpellEffects.known(caster, "remains").map(func(sp): return sp.id)
	check.call(added.all(func(id): return id in listed), "ADR-0018 renamed room spells are still offered in the room menu")
	var sent := LocalRoomSpellEffects.cast(room, caster, "renamed_sending", friend, party)
	var lifted := LocalRoomSpellEffects.cast(room, caster, "renamed_remove_curse", friend, party)
	var fed := LocalRoomSpellEffects.cast(room, caster, "renamed_create_food_and_water", null, party)
	var spoke := LocalRoomSpellEffects.cast(room, caster, "renamed_speak_with_dead", "bones", party)
	check.call(sent.get("success", false) and int(sent.get("exchange", {}).get("max_words", 0)) == 25 and lifted.get("success", false) and not friend.has_condition("cursed") and fed.get("success", false) and not LocalRoomRules.get_object(room, "conjured_food_1").is_empty() and spoke.get("success", false) and LocalRoomDead.ask(room, caster, "bones", "who").get("message", "") == "A guard." and caster.spell_slots["3"] == 1, "ADR-0018 renamed Sending, Remove Curse, Create Food and Water and Speak with Dead cast from data and each spend one slot")
	var mend_copy := DataLoader.get_spell("renamed_mending")
	check.call(LocalRoomSpellEffects.target_kind(mend_copy) == "party_member" and not LocalRoomSpellEffects.offers(mend_copy, caster, friend), "ADR-0018 renamed Mending targets party armor and is only offered when there is corrosion")
	var broken := DataLoader.get_spell("renamed_sending").duplicate(true)
	broken["id"] = "renamed_broken_room_spell"
	broken["room_effect"] = {"type": "teleport_everyone"}
	check.call(not SpellSupport.is_available(broken) and not LocalRoomSpellEffects.content_error(broken).is_empty(), "ADR-0018 an unknown room_effect type is unavailable instead of silently casting")
	var previous_state = GameManager.current_state
	GameManager.current_state = GameManager.GameState.COMBAT
	var in_combat := SpellSupport.is_available(DataLoader.get_spell("renamed_sending")) or SpellSupport.is_available(DataLoader.get_spell("magic_mouth"))
	var curse_in_combat := SpellSupport.is_available(DataLoader.get_spell("renamed_remove_curse"))
	GameManager.current_state = previous_state
	check.call(curse_in_combat, "ADR-0018 a renamed Remove Curse (also_in_combat) stays castable in combat")
	check.call(not in_combat and SpellSupport.is_available(DataLoader.get_spell("renamed_sending")) and SpellSupport.is_available(DataLoader.get_spell("magic_mouth")), "Room spells and one-minute casts are unavailable in combat but available while exploring")
	for id in added: DataLoader.spells.erase(id)


static func _augury_spell_data(check: Callable) -> void:
	GameManager.campaign_elapsed_seconds = 0
	var augury_spell := DataLoader.get_spell("augury")
	check.call(not augury_spell.is_empty() and LocalRoomSpellEffects.content_error(augury_spell).is_empty() and SpellSupport.is_available(augury_spell), "CXM-41 Augury loads with a valid divine_omen room_effect and is available while exploring")
	var prev_state = GameManager.current_state
	GameManager.current_state = GameManager.GameState.COMBAT
	var combat_avail := SpellSupport.is_available(augury_spell)
	GameManager.current_state = prev_state
	check.call(not combat_avail, "CXM-41 Augury is unavailable in combat")
	var seer := _caster()
	seer.level = 3
	seer.class_levels = {"cleric": 3}
	seer.character_id = "cxm41:augur"
	seer.known_spells.assign(["augury"])
	seer.feature_choices[seer.get_spellcasting_feature_id()] = ["augury"]
	seer.spell_slots = {"2": 2}
	seer.inventory.unequip(Inventory.Slot.SHIELD)
	seer.inventory.add_item("divinatory_tokens_25gp")
	var room := {
		"id": "cxm41:augury_room",
		"cells": [[0, 0], [1, 0]],
		"walls": [],
		"party_positions": {seer.character_id: [0, 0]},
		"objects": [],
		"courses": [
			{"id": "enter_crypt", "minutes": 15, "omen": "woe"},
			{"id": "long_journey", "minutes": 60, "omen": "weal"},
		],
	}
	var unk := LocalRoomSpellEffects.cast(room, seer, "augury", {"id": "unauthored", "minutes": 10}, [seer])
	check.call(unk.get("unknown", false) and seer.spell_slots["2"] == 2 and seer.divination_history.is_empty(), "CXM-41 casting Augury on an unauthored course stays unknown and spends no slot or history")
	var too_long := LocalRoomSpellEffects.cast(room, seer, "augury", "long_journey", [seer])
	check.call(not too_long.get("success", true) and seer.spell_slots["2"] == 2 and seer.divination_history.is_empty(), "CXM-41 casting Augury on a >30 min course is refused without spending a slot")
	var first := LocalRoomSpellEffects.cast(room, seer, "augury", {"course_id": "enter_crypt", "cast_id": "aug-1"}, [seer])
	check.call(first.get("success", false) and first.get("omen") == "woe" and seer.spell_slots["2"] == 1 and int(first.get("seconds", 0)) == 60, "CXM-41 casting Augury through room_effect spends a slot, advances 60s and returns the authored omen")
	var replay := LocalRoomSpellEffects.cast(room, seer, "augury", {"course_id": "enter_crypt", "cast_id": "aug-1", "rolls": {"chance": 1, "omen": 0}}, [seer])
	check.call(replay.get("remembered", false) and replay.get("omen") == "woe" and seer.spell_slots["2"] == 1, "CXM-41 replaying an Augury cast_id returns the saved omen without spending a slot or rerolling")
	var second := LocalRoomSpellEffects.cast(room, seer, "augury", {"course_id": "enter_crypt", "cast_id": "aug-2", "rolls": {"chance": 25, "omen": 0}}, [seer])
	check.call(second.get("success", false) and second.get("omen") == "weal" and seer.spell_slots["2"] == 0, "CXM-41 second Augury cast applies the cumulative 25% random omen chance")
	# Ritual cast spends no slot and adds 10 minutes (660s total).
	var ritual_cast := LocalRoomSpellEffects.cast(room, seer, "augury", {"course_id": "enter_crypt", "cast_id": "aug-3", "ritual": true, "rolls": {"chance": 90, "omen": 0}}, [seer])
	check.call(ritual_cast.get("success", false) and ritual_cast.get("omen") == "woe" and seer.spell_slots["2"] == 0 and int(ritual_cast.get("seconds", 0)) == 660, "CXM-41 ritual Augury spends no slot and adds 10 minutes to casting time")
	# ADR-0018 renamed copy works identically without spell-ID branches.
	var renamed := augury_spell.duplicate(true)
	renamed["id"] = "cxm41:renamed_augury"
	renamed["name"] = "Bone Casting"
	DataLoader.spells[renamed.id] = renamed
	seer.long_rest()
	seer.known_spells.assign([renamed.id])
	seer.spell_slots = {"2": 1}
	var ren_res := LocalRoomSpellEffects.cast(room, seer, renamed.id, {"course_id": "enter_crypt", "cast_id": "ren-1"}, [seer])
	check.call(SpellSupport.is_available(renamed) and ren_res.get("success", false) and ren_res.get("omen") == "woe" and seer.spell_slots["2"] == 0, "ADR-0018 renamed Augury copy casts from room_effect data without ID branches")
	var bad := renamed.duplicate(true)
	bad["room_effect"] = {"type": "divine_omen", "max_minutes": 0}
	check.call(not LocalRoomSpellEffects.content_error(bad).is_empty() and not SpellSupport.is_available(bad), "ADR-0018 invalid divine_omen max_minutes fails validation")
	DataLoader.spells.erase(renamed.id)


static func _forecast_and_plants_data(check: Callable) -> void:
	GameManager.campaign_elapsed_seconds = 1000
	var druid := Character.new()
	druid.initialize("CXM41 Druid", "human", "druid", AbilityScores.new(), "gold", {})
	druid.character_id = "cxm41:druid"
	druid.inventory.unequip(Inventory.Slot.SHIELD)
	druid.inventory.add_item("component_pouch")
	var dc_spell := DataLoader.get_spell("druidcraft").duplicate(true)
	check.call(SharedSpell.content_error(dc_spell).is_empty() and SpellSupport.is_available(dc_spell), "CXM-41 Druidcraft passes validation with forecast data")
	var place := {"forecast": [{"from_seconds": 5000, "text": "Storm front by dusk."}]}
	dc_spell["_utility_mode"] = "predict_weather"
	dc_spell["_forecast_place"] = place
	var res := CombatAction.resolve_spell(druid, druid, dc_spell, false, {}, [], 0, 1)
	check.call(res.get("success", false) and res.get("forecast", {}).get("success", false) and res.get("forecast", {}).get("message") == "Storm front by dusk.", "CXM-41 Druidcraft predict_weather reads authored 24-hour forecast through data")
	var dc_unk := DataLoader.get_spell("druidcraft").duplicate(true)
	dc_unk["_utility_mode"] = "predict_weather"
	dc_unk["_forecast_place"] = {}
	var res_unk := CombatAction.resolve_spell(druid, druid, dc_unk, false, {}, [], 0, 1)
	check.call(res_unk.get("success", false) and res_unk.get("forecast", {}).get("unknown", false), "CXM-41 Druidcraft predict_weather returns explicit unknown when place has no authored forecast")
	var dc_blossom := DataLoader.get_spell("druidcraft").duplicate(true)
	dc_blossom["_utility_mode"] = "blossom"
	dc_blossom["_forecast_place"] = place
	var res_blossom := CombatAction.resolve_spell(druid, druid, dc_blossom, false, {}, [], 0, 1)
	check.call(res_blossom.get("success", false) and not res_blossom.has("forecast"), "CXM-41 non-forecast utility mode does not run forecast")
	# Renamed copy of Druidcraft.
	var ren_dc := DataLoader.get_spell("druidcraft").duplicate(true)
	ren_dc["id"] = "cxm41:renamed_weather_cantrip"
	ren_dc["name"] = "Sky Whisper"
	ren_dc["_utility_mode"] = "predict_weather"
	ren_dc["_forecast_place"] = place
	var ren_dc_res := CombatAction.resolve_spell(druid, druid, ren_dc, false, {}, [], 0, 1)
	check.call(SharedSpell.content_error(ren_dc).is_empty() and ren_dc_res.get("forecast", {}).get("message") == "Storm front by dusk.", "ADR-0018 renamed forecast cantrip resolves through utility_effect.forecast without ID branches")
	var bad_fc := ren_dc.duplicate(true)
	bad_fc["utility_effect"]["forecast"] = {"mode": "predict_weather", "hours": 999}
	check.call(not SharedSpell.content_error(bad_fc).is_empty(), "ADR-0018 invalid utility_effect.forecast hours fails validation")
	# Speak with Plants (past_day_facts room_effect) + renamed copy.
	var plants_spell := DataLoader.get_spell("speak_with_plants")
	check.call(not plants_spell.is_empty() and LocalRoomSpellEffects.content_error(plants_spell).is_empty() and SpellSupport.is_available(plants_spell), "CXM-41 Speak with Plants loads with past_day_facts room_effect")
	GameManager.campaign_elapsed_seconds = 250000
	druid.known_spells.assign(["speak_with_plants"])
	druid.spell_slots = {"3": 2}
	var grove := {
		"id": "cxm41:grove",
		"cells": [[0, 0]],
		"walls": [],
		"party_positions": {druid.character_id: [0, 0]},
		"objects": [],
		"facts": [
			{"at_seconds": 1000, "text": "Ancient march."},
			{"at_seconds": 200000, "text": "Goblins passed at dawn."},
		],
	}
	var plant_res := LocalRoomSpellEffects.cast(grove, druid, "speak_with_plants", null, [druid])
	check.call(plant_res.get("success", false) and plant_res.get("facts") == ["Goblins passed at dawn."] and druid.spell_slots["3"] == 1, "CXM-41 Speak with Plants returns only past-24h authored facts and spends a slot")
	var empty_grove := grove.duplicate(true)
	empty_grove["facts"] = []
	var plant_unk := LocalRoomSpellEffects.cast(empty_grove, druid, "speak_with_plants", null, [druid])
	check.call(plant_unk.get("unknown", false) and druid.spell_slots["3"] == 1, "CXM-41 Speak with Plants stays unknown and spends no slot when unauthored")
	var ren_plants := plants_spell.duplicate(true)
	ren_plants["id"] = "cxm41:renamed_plant_speech"
	ren_plants["name"] = "Root Whisper"
	DataLoader.spells[ren_plants.id] = ren_plants
	druid.known_spells.assign([ren_plants.id])
	var ren_plant_res := LocalRoomSpellEffects.cast(grove, druid, ren_plants.id, null, [druid])
	check.call(ren_plant_res.get("success", false) and ren_plant_res.get("facts") == ["Goblins passed at dawn."] and druid.spell_slots["3"] == 0, "ADR-0018 renamed Speak with Plants copy casts from room_effect data")
	DataLoader.spells.erase(ren_plants.id)
	GameManager.campaign_elapsed_seconds = 0


static func _suggestion_spell_data(check: Callable) -> void:
	var caster := Character.new()
	caster.initialize("CXM41 Enchanter", "human", "wizard", AbilityScores.new(), "gold", {})
	caster.ability_scores.intelligence = 30
	caster.character_id = "cxm41:enchanter"
	var ally := Character.new()
	ally.initialize("CXM41 Ally", "human", "fighter", AbilityScores.new(), "gold", {})
	ally.character_id = "cxm41:ally"
	var sug_spell := DataLoader.get_spell("suggestion")
	check.call(not sug_spell.is_empty() and SharedSpell.uses(sug_spell) and SharedSpell.content_error(sug_spell).is_empty() and SpellSupport.is_available(sug_spell), "CXM-41 Suggestion loads as shared data and passes validation")
	# Failed save on a monster applies Charmed + Suggestion linked to source_id.
	var guard := {"id": "cxm41:guard", "name": "Guard", "creature_type": "humanoid", "current_hp": 30, "max_hp": 30, "is_alive": true, "conditions": {}, "condition_sources": {}, "spell_effects": {}, "saving_throw_bonuses": {"WIS": -100}}
	var cast_spell := sug_spell.duplicate(true)
	cast_spell["_suggestion_text"] = "Unlock the north gate and step aside."
	cast_spell["_suggestion_task"] = {"id": "unlock_north_gate"}
	var res := CombatAction.resolve_spell(caster, guard, cast_spell, false, {}, [], 2, 30)
	var sug_rec: Dictionary = res.get("suggestion", {})
	check.call(not res.get("saved", true) and guard.get("conditions", {}).has("charmed") and sug_rec.get("success", false) and guard.get("suggestions", []).size() == 1 and not str(sug_rec.get("source_id", "")).is_empty(), "CXM-41 Suggestion applies Charmed and stores a source-linked suggestion on a failed save")
	# Party damage ends Suggestion and transitions the suggestion record to "damaged".
	CombatAction.resolve_damage(guard, 1, "slashing", {}, false, false, ally)
	check.call(not guard.get("conditions", {}).has("charmed") and guard.suggestions[0].ended == "damaged" and not KnowledgeRules.suggestion_award(guard.suggestions[0], "cxm41:guard", "unlock_north_gate", true), "CXM-41 party damage ends Suggestion and marks its linked suggestion damaged")
	# Charmed-immune creature is immune to Suggestion.
	var construct := {"id": "cxm41:golem", "name": "Golem", "creature_type": "construct", "current_hp": 40, "max_hp": 40, "is_alive": true, "conditions": {}, "condition_sources": {}, "spell_effects": {}, "condition_immunities": ["charmed"], "saving_throw_bonuses": {"WIS": -100}}
	var immune_res := CombatAction.resolve_spell(caster, construct, cast_spell.duplicate(true), false, {}, [], 2, 30)
	check.call(immune_res.get("suggestion", {}).get("immune", false) and construct.get("suggestions", []).is_empty(), "CXM-41 a creature immune to Charmed is immune to Suggestion")
	# Harmful / >25-word suggestion is refused and stores nothing.
	var bad_guard := {"id": "cxm41:bad_guard", "name": "Guard", "creature_type": "humanoid", "current_hp": 30, "max_hp": 30, "is_alive": true, "conditions": {}, "condition_sources": {}, "spell_effects": {}, "saving_throw_bonuses": {"WIS": -100}}
	var harmful_spell := sug_spell.duplicate(true)
	harmful_spell["_suggestion_text"] = "Walk off the cliff."
	harmful_spell["_suggestion_task"] = {"id": "cliff", "harmful": true}
	var harmful_res := CombatAction.resolve_spell(caster, bad_guard, harmful_spell, false, {}, [], 2, 30)
	check.call(harmful_res.get("suggestion", {}).get("refused", false) and bad_guard.get("suggestions", []).is_empty(), "CXM-41 harmful Suggestion is refused and stores no suggestion")
	# Dispel / expiry transitions suggestion on a Character target to "expired".
	var target_char := _caster()
	target_char.character_id = "cxm41:suggested_char"
	target_char.ability_scores.wisdom = 1
	var char_res := CombatAction.resolve_spell(caster, target_char, cast_spell.duplicate(true), false, {}, [], 2, 30)
	var char_source := str(char_res.get("suggestion", {}).get("source_id", ""))
	check.call(target_char.suggestions.size() == 1 and not char_source.is_empty(), "CXM-41 Suggestion stores its source-linked record on a Character target")
	SpellEffects.remove(target_char, char_source, "dispelled")
	check.call(target_char.suggestions[0].ended == "expired", "CXM-41 dispelling Suggestion marks its linked suggestion expired")
	# ADR-0018 renamed copy of Suggestion works identically.
	var ren_sug := sug_spell.duplicate(true)
	ren_sug["id"] = "cxm41:renamed_suggestion"
	ren_sug["name"] = "Compelling Whisper"
	DataLoader.spells[ren_sug.id] = ren_sug
	var ren_target := {"id": "cxm41:ren_guard", "name": "Guard", "creature_type": "humanoid", "current_hp": 30, "max_hp": 30, "is_alive": true, "conditions": {}, "condition_sources": {}, "spell_effects": {}, "saving_throw_bonuses": {"WIS": -100}}
	ren_sug["_suggestion_text"] = "Open the vault."
	ren_sug["_suggestion_task"] = {"id": "open_vault"}
	var ren_res := CombatAction.resolve_spell(caster, ren_target, ren_sug, false, {}, [], 2, 30)
	check.call(SharedSpell.content_error(ren_sug).is_empty() and ren_res.get("suggestion", {}).get("success", false) and ren_target.get("suggestions", []).size() == 1, "ADR-0018 renamed Suggestion copy applies grant_suggestion without ID branches")
	CombatAction.resolve_damage(ren_target, 1, "slashing", {}, false, false, ally)
	check.call(ren_target.suggestions[0].ended == "damaged", "ADR-0018 damage ends renamed Suggestion copy and marks its record damaged")
	var broken_sug := sug_spell.duplicate(true)
	broken_sug["effects"] = [{"type": "grant_suggestion", "max_words": 0, "on_failed_save": true}]
	check.call(not SharedSpell.content_error(broken_sug).is_empty(), "ADR-0018 invalid grant_suggestion max_words fails validation")
	DataLoader.spells.erase(ren_sug.id)


static func _attitudes_and_charm_aftermath(check: Callable) -> void:
	GameManager.campaign_elapsed_seconds = 500
	var caster := Character.new()
	caster.initialize("CXM41 Charmer", "human", "bard", AbilityScores.new(), "gold", {})
	caster.ability_scores.charisma = 30
	caster.character_id = "cxm41:charmer"
	var ally := Character.new()
	ally.initialize("CXM41 Bystander", "human", "fighter", AbilityScores.new(), "gold", {})
	ally.character_id = "cxm41:bystander"
	var cp := DataLoader.get_spell("charm_person")
	var cm := DataLoader.get_spell("charm_monster")
	check.call(SharedSpell.content_error(cp).is_empty() and cp.get("attitude_toward_caster") == "friendly" and SharedSpell.content_error(cm).is_empty() and cm.get("attitude_toward_caster") == "friendly", "CXM-41 Charm Person and Charm Monster declare data-driven Friendly attitude and end_aftermath")
	var guard := {"id": "cxm41:hostile_guard", "name": "Hostile Guard", "creature_type": "humanoid", "current_hp": 30, "max_hp": 30, "is_alive": true, "conditions": {}, "condition_sources": {}, "spell_effects": {}, "saving_throw_bonuses": {"WIS": -100}, "influence": {"attitude": "hostile"}}
	var res := CombatAction.resolve_spell(caster, guard, cp.duplicate(true), false, {}, [], 1, 30)
	check.call(not res.get("saved", true) and InfluenceRules.effective_attitude(guard, caster.character_id) == "friendly" and InfluenceRules.effective_attitude(guard, ally.character_id) == "hostile" and guard.influence.attitude == "hostile", "CXM-41 Charm Person makes a Hostile creature Friendly toward the caster only without mutating its base profile")
	# Suppressing Charmed (Calm Emotions) suppresses the Charm's Friendly attitude.
	CombatAction.apply_condition(guard, "calmed", 10, "test:calm")
	check.call(InfluenceRules.effective_attitude(guard, caster.character_id) == "hostile", "CXM-41 suppressing Charmed suppresses Charm Person's Friendly attitude")
	CombatAction.remove_condition_source(guard, "test:calm", ["calmed"])
	check.call(InfluenceRules.effective_attitude(guard, caster.character_id) == "friendly", "CXM-41 removing suppression restores Friendly attitude while Charm Person lasts")
	# Ending Charm Person by party damage restores Hostile attitude and records Charm awareness.
	check.call(not KnowledgeRules.knows_was_charmed_by(guard, caster.character_id), "CXM-41 target does not have Charm aftermath awareness before the spell ends")
	CombatAction.resolve_damage(guard, 1, "slashing", {}, false, false, ally)
	check.call(InfluenceRules.effective_attitude(guard, caster.character_id) == "hostile" and KnowledgeRules.knows_was_charmed_by(guard, caster.character_id) and not KnowledgeRules.knows_was_charmed_by(guard, ally.character_id), "CXM-41 when Charm Person ends on damage, attitude reverts and target knows it was Charmed by the caster")
	# Ending Charm Monster by expiry also records Charm awareness.
	var ogre := {"id": "cxm41:ogre", "name": "Ogre", "creature_type": "giant", "current_hp": 50, "max_hp": 50, "is_alive": true, "conditions": {}, "condition_sources": {}, "spell_effects": {}, "saving_throw_bonuses": {"WIS": -100}, "influence": {"attitude": "hostile"}}
	CombatAction.resolve_spell(caster, ogre, cm.duplicate(true), false, {}, [], 4, 30)
	check.call(InfluenceRules.effective_attitude(ogre, caster.character_id) == "friendly", "CXM-41 Charm Monster makes a non-Humanoid Friendly toward the caster")
	for sid in SpellEffects.records(ogre).keys():
		SpellEffects.remove(ogre, str(sid), "expired")
	check.call(InfluenceRules.effective_attitude(ogre, caster.character_id) == "hostile" and KnowledgeRules.knows_was_charmed_by(ogre, caster.character_id), "CXM-41 when Charm Monster expires, attitude reverts and target knows it was Charmed")
	# ADR-0018 renamed Charm copy with both aware_of_charm and set_attitude: hostile aftermath.
	var ren_charm := cp.duplicate(true)
	ren_charm["id"] = "cxm41:renamed_charm_hostile"
	ren_charm["name"] = "Beguiling Glamour"
	ren_charm["end_aftermath"] = [{"id": "glamour_aftermath", "reasons": ["expired", "damage", "dispelled", "source_removed"], "effects": [{"type": "aware_of_charm"}, {"type": "set_attitude", "attitude": "hostile"}]}]
	DataLoader.spells[ren_charm.id] = ren_charm
	check.call(SharedSpell.content_error(ren_charm).is_empty(), "ADR-0018 renamed charm with aware_of_charm and set_attitude aftermath passes validation")
	var merchant := {"id": "cxm41:merchant", "name": "Merchant", "creature_type": "humanoid", "current_hp": 20, "max_hp": 20, "is_alive": true, "conditions": {}, "condition_sources": {}, "spell_effects": {}, "saving_throw_bonuses": {"WIS": -100}, "influence": {"attitude": "indifferent"}}
	CombatAction.resolve_spell(caster, merchant, ren_charm.duplicate(true), false, {}, [], 1, 30)
	check.call(InfluenceRules.effective_attitude(merchant, caster.character_id) == "friendly" and InfluenceRules.effective_attitude(merchant, ally.character_id) == "indifferent", "ADR-0018 renamed charm grants Friendly attitude toward caster only")
	for sid in SpellEffects.records(merchant).keys():
		SpellEffects.remove(merchant, str(sid), "expired")
	check.call(KnowledgeRules.knows_was_charmed_by(merchant, caster.character_id) and InfluenceRules.effective_attitude(merchant, caster.character_id) == "hostile" and InfluenceRules.effective_attitude(merchant, ally.character_id) == "indifferent", "ADR-0018 renamed charm aftermath records awareness and shifts attitude toward caster to Hostile while leaving others Indifferent")
	# Character persistence + malformed save preflight for charm_aftermath and attitude_overrides.
	var pc := _caster()
	pc.character_id = "cxm41:charmed_pc"
	pc.ability_scores.wisdom = 1
	CombatAction.resolve_spell(caster, pc, ren_charm.duplicate(true), false, {}, [], 1, 30)
	for sid in SpellEffects.records(pc).keys():
		SpellEffects.remove(pc, str(sid), "dispelled")
	var restored := _caster()
	restored.from_dict(pc.to_dict())
	check.call(KnowledgeRules.knows_was_charmed_by(restored, caster.character_id) and InfluenceRules.effective_attitude(restored, caster.character_id) == "hostile", "CXM-41 Character charm_aftermath and attitude_overrides survive save and load")
	var bad_save := pc.to_dict()
	bad_save["feature_uses"]["attitude_overrides"] = {caster.character_id: "furious"}
	check.call(not KnowledgeRules.saved_error(bad_save).is_empty(), "CXM-41 malformed saved attitude_overrides fails save preflight")
	var bad_aftermath_save := pc.to_dict()
	bad_aftermath_save["feature_uses"]["charm_aftermath"] = [{"caster_id": ""}]
	check.call(not KnowledgeRules.saved_error(bad_aftermath_save).is_empty(), "CXM-41 malformed saved charm_aftermath fails save preflight")
	# Validation rejects invalid attitude_toward_caster and set_attitude.
	var bad_att := ren_charm.duplicate(true)
	bad_att["attitude_toward_caster"] = "adoring"
	check.call(not SharedSpell.content_error(bad_att).is_empty(), "ADR-0018 invalid attitude_toward_caster fails validation")
	var bad_end := ren_charm.duplicate(true)
	bad_end["end_aftermath"] = [{"id": "bad", "reasons": ["expired"], "effects": [{"type": "set_attitude", "attitude": "enraged"}]}]
	check.call(not SharedSpell.content_error(bad_end).is_empty(), "ADR-0018 invalid end_aftermath set_attitude fails validation")
	DataLoader.spells.erase(ren_charm.id)
	GameManager.campaign_elapsed_seconds = 0

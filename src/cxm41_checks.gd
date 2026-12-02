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
	check.call(not LocalRoomDead.cast(room, caster, "far").get("success", true) and caster.spell_slots["3"] == 1, "CXM-41 remains out of range are refused without spending the slot")
	check.call(not LocalRoomDead.cast(room, caster, "ghoul").get("success", true) and caster.spell_slots["3"] == 1, "CXM-41 undead remains are refused without spending the slot")
	var cast := LocalRoomDead.cast(room, caster, "near")
	check.call(cast.get("success", false) and caster.spell_slots["3"] == 0 and KnowledgeRules.corpse_error(room.objects[0]).is_empty(), "CXM-41 casting spends the slot and saves the mark and session on the remains")
	var answer := LocalRoomDead.ask(room, caster, "near", "killer")
	check.call(answer.get("success", false) and answer.message == "A hooded woman." and answer.seconds == 6, "CXM-41 the remains give their authored answer")
	check.call(LocalRoomDead.ask(room, caster, "near", "killer").seconds == 0, "CXM-41 asking the same question again is free")
	check.call(LocalRoomDead.ask(room, caster, "near", "vault").get("unknown", false), "CXM-41 an unauthored question stays unknown")
	var other := _caster()
	other.character_id = "cxm41:other"
	check.call(not LocalRoomDead.ask(room, other, "near", "killer").get("success", true), "CXM-41 only the caster can question the remains")
	caster.spell_slots["3"] = 1
	check.call(not LocalRoomDead.cast(room, caster, "near").get("success", true), "CXM-41 the same remains can't be questioned again within 10 days")
	GameManager.campaign_elapsed_seconds = 700
	check.call(not LocalRoomDead.ask(room, caster, "near", "killer").get("success", true), "CXM-41 the remains fall silent after 10 minutes")
	GameManager.campaign_elapsed_seconds = 0

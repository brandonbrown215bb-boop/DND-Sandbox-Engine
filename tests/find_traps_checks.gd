## Find Traps is a `sense_traps` room effect: it reports armed traps within
## range and sight and the kind of harm, never their position. Fired traps and
## traps behind a full wall don't register. A renamed copy works the same.
class_name FindTrapsChecks
extends RefCounted

const P := "FindTraps: "


static func _trap(id: String, at: Array, state := "armed", damage_type := "bludgeoning") -> Dictionary:
	return {"id": id, "name": "Plate " + id, "kind": "trap", "position": at, "fixed": true, "hp": 1, "max_hp": 1, "contents": [],
		"discovery": {"dc": 13, "sense": "sight", "range_feet": 30},
		"trap": {"trigger": "ground_entry", "damage": 4, "damage_type": damage_type, "disarm_dc": 15, "reset": "revisit"}, "trap_state": state}


static func _room(caster: Character, objects: Array, walls: Array = []) -> Dictionary:
	var cells := []
	for q in range(0, 8): cells.append([q, 0])
	return {"id": "find_traps:room", "cells": cells, "walls": walls, "party_positions": {caster.character_id: [0, 0]}, "objects": objects}


static func _cleric(spell_id: String) -> Character:
	var c := Character.new()
	c.initialize("Trap Finder", "human", "cleric", AbilityScores.new(), "gold", {})
	while c.level < 3: c.level_up()
	c.character_id = "find_traps:cleric"
	c.known_spells.assign([spell_id])
	return c


static func run(check: Callable) -> void:
	var spell := DataLoader.get_spell("find_traps")
	check.call(LocalRoomSpellEffects.content_error(spell).is_empty() and SpellSupport.is_available(spell), P + "data is a valid, castable room effect")
	var cleric := _cleric("find_traps")
	check.call(LocalRoomSpellEffects.known(cleric, "self").any(func(s): return str(s.id) == "find_traps"), P + "the room menu offers it as a self cast")

	cleric.spell_slots = {"2": 1}
	var room := _room(cleric, [_trap("near", [3, 0]), _trap("spent", [4, 0], "fired", "piercing")])
	var res := LocalRoomSpellEffects.cast(room, cleric, "find_traps", cleric, [cleric])
	check.call(res.get("success", false) and int(res.get("traps_sensed", 0)) == 1 and res.natures == ["bludgeoning harm"] and int(cleric.spell_slots["2"]) == 0, P + "senses the armed trap, ignores the fired one, spends a slot (%s)" % str(res.get("message", "")))
	check.call(not "[3" in str(res.get("message", "")) and str(LocalRoomRules.get_object(room, "near").get("trap_state", "")) == "armed" and not LocalRoomRules.get_object(room, "near").has("discovered"), P + "reveals nothing about position and changes no trap")

	cleric.spell_slots = {"2": 1}
	var walled := _room(cleric, [_trap("hidden", [5, 0])], [[2, 0]])
	var blind := LocalRoomSpellEffects.cast(walled, cleric, "find_traps", cleric, [cleric])
	check.call(blind.get("success", false) and int(blind.get("traps_sensed", -1)) == 0, P + "a trap behind a full wall isn't sensed")

	cleric.spell_slots = {}
	var broke := LocalRoomSpellEffects.cast(_room(cleric, [_trap("near", [3, 0])]), cleric, "find_traps", cleric, [cleric])
	check.call(not broke.get("success", true), P + "no slot, no cast")

	var copy := spell.duplicate(true)
	copy["id"] = "find_traps_renamed_snare_sense"
	copy["name"] = "Snare Sense"
	DataLoader.spells[copy.id] = copy
	var other := _cleric(copy.id)
	other.spell_slots = {"2": 1}
	var renamed := LocalRoomSpellEffects.cast(_room(other, [_trap("near", [2, 0], "armed", "slashing")]), other, copy.id, other, [other])
	check.call(renamed.get("success", false) and renamed.natures == ["slashing harm"], P + "a renamed copy works the same")
	DataLoader.spells.erase(copy.id)

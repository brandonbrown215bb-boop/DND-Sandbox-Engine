## Step 20 (CXM-40) leftovers: creation languages, written/signed languages,
## Sending reply blocking & cross-plane capture, NPC message targets,
## Telepathic Bond, and ADR-0018 renamed-copy proofs.
class_name Step20LanguagesChecks
extends RefCounted


static func run(check: Callable) -> void:
	_run_creation_languages(check)
	_run_written_and_signed(check)
	_run_sending_blocking_and_cross_plane(check)
	_run_npc_message_targets(check)
	_run_telepathic_bond(check)
	_run_renamed_copies(check)


static func _hero(class_id: String, level: int, spell_id: String = "", race_id: String = "human") -> Character:
	var c := Character.new()
	c.initialize("Hero %s" % class_id, race_id, class_id, AbilityScores.new())
	c.level = level
	c.character_id = "step20:%s:%d" % [class_id, randi()]
	if not spell_id.is_empty():
		if spell_id not in c.known_spells:
			c.known_spells.append(spell_id)
		var sc_id := c.get_spellcasting_feature_id()
		if not sc_id.is_empty():
			var picks: Array = c.feature_choices.get(sc_id, []).duplicate()
			if spell_id not in picks:
				picks.append(spell_id)
			c.feature_choices[sc_id] = picks
		if class_id == "wizard" and spell_id not in c.wizard_spellbook:
			c.wizard_spellbook.append(spell_id)
	return c


static func _room(caster: Character) -> Dictionary:
	return {
		"id": "step20_room",
		"cells": [[0, 0], [1, 0], [2, 0], [3, 0], [4, 0], [10, 0]],
		"party_positions": {caster.character_id: [0, 0]},
		"objects": [],
		"npcs": [],
	}


static func _run_creation_languages(check: Callable) -> void:
	var table := DataLoader.get_languages_table()
	check.call(not table.is_empty() and CommunicationRules.creation_language_count() == 2, "Step20 languages.json loads with 2 chosen Standard languages")
	check.call("Elvish" in CommunicationRules.standard_languages() and "Druidic" in CommunicationRules.rare_languages(), "Step20 languages table separates Standard and Rare languages")

	var human := Character.new()
	human.initialize("Linguist", "human", "fighter", AbilityScores.new(), "equipment", {"languages": ["Elvish", "Dwarvish"]})
	check.call(human.class_id == "fighter" and "Common" in human.known_languages and "Elvish" in human.known_languages and "Dwarvish" in human.known_languages, "Step20 creation grants Common plus the 2 chosen Standard languages")

	# Round-trip through save DTO
	var dto := human.to_dict()
	check.call(CommunicationRules.saved_languages_error(dto).is_empty(), "Step20 saved languages pass DTO validation")
	var restored := Character.new()
	restored.from_dict(dto)
	check.call(restored.known_languages == human.known_languages, "Step20 chosen languages survive save/restore")

	# Invalid creation choices are refused before mutating the character
	var dup := Character.new()
	dup.initialize("Dup", "human", "fighter", AbilityScores.new(), "equipment", {"languages": ["Elvish", "Elvish"]})
	var rare := Character.new()
	rare.initialize("Rare", "human", "fighter", AbilityScores.new(), "equipment", {"languages": ["Elvish", "Abyssal"]})
	var one_only := Character.new()
	one_only.initialize("One", "human", "fighter", AbilityScores.new(), "equipment", {"languages": ["Elvish"]})
	var elf_dup := Character.new()
	elf_dup.initialize("ElfDup", "elf", "fighter", AbilityScores.new(), "equipment", {"languages": ["Elvish", "Dwarvish"]})
	check.call(dup.class_id.is_empty() and rare.class_id.is_empty() and one_only.class_id.is_empty() and elf_dup.class_id.is_empty(), "Step20 invalid creation language picks (duplicate, rare, wrong count, or already-known species language) refuse cleanly")

	# Primordial dialects understand each other
	var aquan := {"languages": ["Aquan"]}
	var terran := {"languages": ["Terran"]}
	check.call(CommunicationRules.shared_language(aquan, terran) == "Aquan", "Step20 Primordial dialects (Aquan/Terran) are mutually intelligible")


static func _run_written_and_signed(check: Callable) -> void:
	var human := _hero("fighter", 1)
	var elf := _hero("fighter", 1, "", "elf")
	var druid := _hero("druid", 1)

	var elvish_note := {"language": "Elvish", "text": "Meet beneath the old oak."}
	var elf_reads := CommunicationRules.read_written(elf, elvish_note)
	var human_reads := CommunicationRules.read_written(human, elvish_note)
	check.call(elf_reads.understood and elf_reads.text == "Meet beneath the old oak." and not human_reads.understood and str(human_reads.text).is_empty(), "Step20 speakers read written languages while non-speakers do not see hidden text")

	# Tongues is spoken-only, NOT written; Comprehend Languages reads literal writing ONLY while touching
	human.add_condition("tongues", 600)
	var tongues_reads := CommunicationRules.read_written(human, elvish_note, {"touching": true})
	human.remove_condition("tongues")
	human.add_condition("comprehending", 600)
	var comp_far := CommunicationRules.read_written(human, elvish_note, {"touching": false})
	var comp_touch := CommunicationRules.read_written(human, elvish_note, {"touching": true})
	human.remove_condition("comprehending")
	check.call(not tongues_reads.understood and not comp_far.understood and comp_touch.understood and comp_touch.literal_only, "Step20 Tongues does not read writing; Comprehend Languages reads literal text only while touching")

	# Druidic hidden message: Druid auto-reads; non-Druid needs INT 15 to notice and still can't decipher without magic
	var druidic_mark := {"language": "Druidic", "text": "Beware the hollow root."}
	var druid_reads := CommunicationRules.read_written(druid, druidic_mark)
	var miss_notice := CommunicationRules.read_written(human, druidic_mark, {"int_check_total": 14})
	var spot_only := CommunicationRules.read_written(human, druidic_mark, {"int_check_total": 15})
	human.add_condition("comprehending", 600)
	var spot_magic := CommunicationRules.read_written(human, druidic_mark, {"int_check_total": 15, "touching": true})
	human.remove_condition("comprehending")
	check.call(druid_reads.noticed and druid_reads.understood and druid_reads.text == "Beware the hollow root.", "Step20 Druids automatically spot and read Druidic")
	check.call(not miss_notice.noticed and not miss_notice.understood and spot_only.noticed and not spot_only.understood and str(spot_only.text).is_empty(), "Step20 non-Druids need INT 15 to notice Druidic and still cannot decipher it without magic")
	check.call(spot_magic.noticed and spot_magic.understood and spot_magic.literal_only, "Step20 Comprehend Languages deciphers a noticed Druidic message literally while touching")

	# Local room object inscription + persistence validation
	var room := _room(human)
	room["objects"].append({"id": "rune_pillar", "kind": "loose", "name": "Rune Pillar", "position": [1, 0], "inscription": elvish_note})
	human.add_condition("comprehending", 600)
	var inspect_near := LocalRoomRules.interact(room, "rune_pillar", "inspect", human)
	room["party_positions"][human.character_id] = [4, 0]
	var read_far := LocalRoomRules.read_inscription(room, "rune_pillar", human)
	human.remove_condition("comprehending")
	check.call(inspect_near.get("inscription", {}).get("understood", false) and not read_far.get("understood", true), "Step20 room object inspection checks touch distance for Comprehend Languages")
	check.call(CommunicationRules.inscription_error(room.objects[0]).is_empty() and not CommunicationRules.inscription_error({"inscription": {"language": "", "text": "x"}}).is_empty(), "Step20 inscription validation accepts valid inscriptions and rejects malformed ones")

	# Common Sign Language: visual, works while silenced/deafened, fails when blinded
	var signer := Character.new()
	signer.initialize("Signer", "human", "fighter", AbilityScores.new(), "equipment", {"languages": ["Common Sign Language", "Elvish"]})
	var observer := Character.new()
	observer.initialize("Observer", "human", "fighter", AbilityScores.new(), "equipment", {"languages": ["Common Sign Language", "Dwarvish"]})
	var grid := PerceptionChecks.grid()
	signer.add_condition("silenced", 60)
	observer.add_condition("deafened", 60)
	var sign_ok := CommunicationRules.sign_eligibility_error(signer, observer, Vector2i(0, 0), Vector2i(2, 0), grid, {})
	observer.add_condition("blinded", 60)
	var sign_blind := CommunicationRules.sign_eligibility_error(signer, observer, Vector2i(0, 0), Vector2i(2, 0), grid, {})
	grid.free()
	check.call(sign_ok.is_empty() and not sign_blind.is_empty(), "Step20 Common Sign Language works while silenced/deafened and fails when observer is blinded")


static func _run_sending_blocking_and_cross_plane(check: Callable) -> void:
	var wizard := _hero("wizard", 5, "sending")
	var ally := _hero("fighter", 5)
	var room := _room(wizard)
	var party := [wizard, ally]

	# Cross-plane 5% failure captured per cast_id and survives save/reload without reroll or repay
	wizard.spell_slots = {"3": 2}
	wizard.feature_uses["plane"] = "material"
	ally.feature_uses["plane"] = "ethereal"
	var fail_cast := LocalRoomSpellEffects.cast(room, wizard, "sending", ally, party, {"cast_id": "send-cross-1", "roll": 5, "now_seconds": 1000})
	check.call(not fail_cast.get("success", true) and bool(fail_cast.get("cross_plane_failed", false)) and wizard.spell_slots["3"] == 1, "Step20 cross-plane Sending fails on roll <= 5 and spends its slot")

	# Save and restore wizard, then replay same cast_id: must return remembered failure without rerolling or spending slot
	var saved_dto := wizard.to_dict()
	check.call(MessageRules.saved_history_error(saved_dto).is_empty(), "Step20 saved message_history passes validation")
	var reloaded := Character.new()
	reloaded.from_dict(saved_dto)
	var replay := LocalRoomSpellEffects.cast(room, reloaded, "sending", ally, [reloaded, ally], {"cast_id": "send-cross-1", "roll": 99, "now_seconds": 1010})
	check.call(bool(replay.get("remembered", false)) and not replay.get("success", true) and reloaded.spell_slots["3"] == 1, "Step20 replaying Sending cast_id after reload returns captured outcome without reroll or slot spend")

	# Roll 6 succeeds across planes, and recipient blocks sender for 8 hours (28800s)
	var ok_cast := LocalRoomSpellEffects.cast(room, reloaded, "sending", ally, [reloaded, ally], {"cast_id": "send-cross-2", "roll": 6, "now_seconds": 2000, "recipient_blocks": true})
	check.call(ok_cast.get("success", false) and bool(ok_cast.get("blocked_after", false)) and MessageRules.is_blocked(reloaded, ally.character_id, 2000 + 28799), "Step20 cross-plane Sending succeeds on roll 6 and recipient block lasts 8 hours")

	# Reload after block: still blocked within 8 hours, unblocked at +28800s
	ally.feature_uses["plane"] = "material"
	var blocked_dto := reloaded.to_dict()
	var reloaded2 := Character.new()
	reloaded2.from_dict(blocked_dto)
	reloaded2.spell_slots = {"3": 2}
	var blocked_attempt := LocalRoomSpellEffects.cast(room, reloaded2, "sending", ally, [reloaded2, ally], {"cast_id": "send-blocked-1", "now_seconds": 2000 + 3600})
	var after_block := LocalRoomSpellEffects.cast(room, reloaded2, "sending", ally, [reloaded2, ally], {"cast_id": "send-after-8h", "now_seconds": 2000 + 28800})
	check.call(not blocked_attempt.get("success", true) and bool(blocked_attempt.get("blocked", false)) and after_block.get("success", false), "Step20 Sending 8h reply block survives reload, fails while active, and clears after 8 hours")

	# Malformed message_history fails validation
	var bad_dto := {"message_history": {"blocks": {"": -5}}}
	check.call(not MessageRules.saved_history_error(bad_dto).is_empty(), "Step20 malformed message_history is rejected by save validation")


static func _run_npc_message_targets(check: Callable) -> void:
	var wizard := _hero("wizard", 5, "sending")
	var room := _room(wizard)
	var long_reply := " ".join(range(1, 31).map(func(n): return "word%d" % n))
	var guard_npc := {"id": "npc_guard_1", "name": "Gate Guard", "is_alive": true, "intelligence": 10, "familiar": true, "languages": ["Common"], "reply": long_reply, "blocks_sending": true}
	var stranger_npc := {"id": "npc_stranger", "name": "Stranger", "is_alive": true, "intelligence": 10, "familiar": false}
	var beast_npc := {"id": "npc_ooze", "name": "Mindless Ooze", "is_alive": true, "intelligence": 0, "familiar": true}
	wizard.spell_slots = {"3": 2}

	var refused_stranger := LocalRoomSpellEffects.cast(room, wizard, "sending", stranger_npc, [wizard], {"now_seconds": 5000})
	var refused_ooze := LocalRoomSpellEffects.cast(room, wizard, "sending", beast_npc, [wizard], {"now_seconds": 5000})
	check.call(not refused_stranger.get("success", true) and not refused_ooze.get("success", true) and wizard.spell_slots["3"] == 2, "Step20 unfamiliar or 0-INT NPCs are refused before spending a slot")

	var sent_npc := LocalRoomSpellEffects.cast(room, wizard, "sending", guard_npc, [wizard], {"now_seconds": 5000})
	check.call(sent_npc.get("success", false) and MessageRules.word_count(str(sent_npc.get("npc_reply", ""))) == 25 and MessageRules.is_blocked(wizard, "npc_guard_1", 5001), "Step20 Sending reaches a familiar NPC, caps authored reply at 25 words, and applies NPC reply block")

	var msg := DataLoader.get_spell("message")
	check.call(MessageRules.is_exchange(msg) and bool(msg.message_exchange.get("allow_npc_targets", false)), "Step20 Message cantrip enables allow_npc_targets in data")


static func _run_telepathic_bond(check: Callable) -> void:
	var bond_spell := DataLoader.get_spell("telepathic_bond")
	check.call(SpellSupport.is_available(bond_spell) and LocalRoomSpellEffects.content_error(bond_spell).is_empty(), "Step20 Telepathic Bond is available from its room_effect data block")

	var wizard := _hero("wizard", 9, "telepathic_bond")
	var ally := _hero("fighter", 5)
	ally.known_languages.assign(["Abyssal"])
	var unwilling := _hero("fighter", 5)
	unwilling.willingness = "unwilling"
	var mute := {"id": "npc_mute", "name": "Mute Construct", "is_alive": true, "languages": [], "willing": true, "position": [1, 0]}
	var npc_ally := {"id": "npc_sage", "name": "Hermit Sage", "is_alive": true, "languages": ["Draconic"], "willing": true, "position": [2, 0]}
	var room := _room(wizard)
	room["party_positions"][ally.character_id] = [1, 0]
	room["party_positions"][unwilling.character_id] = [1, 0]

	# Refusals before payment: unwilling, no-language, out-of-range, no slot
	wizard.spell_slots = {"5": 1}
	var bad_unwilling := LocalRoomSpellEffects.cast(room, wizard, "telepathic_bond", [wizard, unwilling], [wizard, ally, unwilling], {"now_seconds": 100})
	var bad_mute := LocalRoomSpellEffects.cast(room, wizard, "telepathic_bond", [wizard, mute], [wizard, ally], {"now_seconds": 100})
	room["party_positions"][ally.character_id] = [10, 0] # 50 ft > 30 ft range
	var bad_range := LocalRoomSpellEffects.cast(room, wizard, "telepathic_bond", [wizard, ally], [wizard, ally], {"now_seconds": 100})
	check.call(not bad_unwilling.get("success", true) and not bad_mute.get("success", true) and not bad_range.get("success", true) and wizard.spell_slots["5"] == 1, "Step20 Telepathic Bond refuses unwilling, languageless, and out-of-range targets without spending a slot")

	# Valid cast linking wizard (Common), ally (Abyssal), and NPC (Draconic) as a ritual (no slot spent)
	room["party_positions"][ally.character_id] = [1, 0]
	var cast := LocalRoomSpellEffects.cast(room, wizard, "telepathic_bond", [wizard, ally, npc_ally], [wizard, ally], {"now_seconds": 100, "ritual": true})
	check.call(cast.get("success", false) and wizard.spell_slots["5"] == 1 and int(cast.get("seconds", 0)) == 606, "Step20 Telepathic Bond casts as a ritual without spending a slot")

	# Telepathy works with no shared language, even while silenced & deafened, and with linked NPC
	wizard.add_condition("silenced", 60)
	ally.add_condition("deafened", 60)
	var comm_ally := CommunicationRules.can_communicate_telepathically(wizard, ally, 1000, room)
	var comm_npc := CommunicationRules.can_communicate_telepathically(wizard, npc_ally, 1000, room)
	# Fails across planes and after 1-hour expiry (100 + 3600 = 3700)
	ally.feature_uses["plane"] = "feywild"
	var comm_cross_plane := CommunicationRules.can_communicate_telepathically(wizard, ally, 1000, room)
	ally.feature_uses.erase("plane")
	var comm_expired := CommunicationRules.can_communicate_telepathically(wizard, ally, 3700, room)
	check.call(comm_ally.ok and comm_npc.ok and not comm_cross_plane.ok and not comm_expired.ok, "Step20 Telepathic Bond links across languages/silence on same plane, fails across planes and after 1 hour")

	# Active bond survives save/restore
	var dto := wizard.to_dict()
	check.call(MessageRules.saved_history_error(dto).is_empty(), "Step20 saved telepathic bond passes DTO validation")
	var restored := Character.new()
	restored.from_dict(dto)
	check.call(CommunicationRules.can_communicate_telepathically(restored, ally, 1000, room).ok, "Step20 active Telepathic Bond survives save/restore")


static func _run_renamed_copies(check: Callable) -> void:
	# ADR-0018: renamed Sending copy works identically from room_effect data
	var sending_copy := DataLoader.get_spell("sending").duplicate(true)
	sending_copy["id"] = "whisper_across_miles"
	sending_copy["name"] = "Whisper Across Miles"
	DataLoader.spells[sending_copy.id] = sending_copy
	var wizard := _hero("wizard", 5, "whisper_across_miles")
	wizard.spell_slots = {"3": 2}
	var room := _room(wizard)
	var npc := {"id": "npc_courier", "name": "Courier", "is_alive": true, "intelligence": 10, "familiar": true, "reply": "On my way.", "blocks_sending": true}
	var cast_send := LocalRoomSpellEffects.cast(room, wizard, "whisper_across_miles", npc, [wizard], {"now_seconds": 9000})
	var blocked_send := LocalRoomSpellEffects.cast(room, wizard, "whisper_across_miles", npc, [wizard], {"now_seconds": 9060})
	check.call(SpellSupport.is_available(sending_copy) and cast_send.get("success", false) and str(cast_send.get("npc_reply", "")) == "On my way." and bool(blocked_send.get("blocked", false)), "ADR-0018 renamed Sending copy runs NPC targets and 8h reply blocking from data")
	DataLoader.spells.erase(sending_copy.id)

	# ADR-0018: renamed Telepathic Bond copy works identically from room_effect data
	var bond_copy := DataLoader.get_spell("telepathic_bond").duplicate(true)
	bond_copy["id"] = "mind_web"
	bond_copy["name"] = "Mind Web"
	DataLoader.spells[bond_copy.id] = bond_copy
	var caster := _hero("wizard", 9, "mind_web")
	caster.spell_slots = {"5": 1}
	var partner := _hero("fighter", 5)
	partner.known_languages.assign(["Sylvan"])
	var bond_room := _room(caster)
	bond_room["party_positions"][partner.character_id] = [1, 0]
	var cast_bond := LocalRoomSpellEffects.cast(bond_room, caster, "mind_web", [caster, partner], [caster, partner], {"now_seconds": 500})
	check.call(SpellSupport.is_available(bond_copy) and cast_bond.get("success", false) and CommunicationRules.can_communicate_telepathically(caster, partner, 600, bond_room).ok, "ADR-0018 renamed Telepathic Bond copy links actors from data")
	DataLoader.spells.erase(bond_copy.id)

	# Malformed blocks are unavailable
	var bad_bond := bond_copy.duplicate(true)
	bad_bond["room_effect"]["max_targets"] = 1
	var bad_msg := DataLoader.get_spell("message").duplicate(true)
	bad_msg["message_exchange"] = {"max_words": 0, "allow_npc_targets": "yes"}
	check.call(not SpellSupport.is_available(bad_bond) and not SpellSupport.is_available(bad_msg), "ADR-0018 malformed telepathic_bond and message_exchange blocks are unavailable")

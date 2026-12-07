## CXM-30 checks: single-target cantrips against exact room objects.
class_name Cxm30Checks
extends RefCounted

static func _room(caster: Character) -> Dictionary:
	var objects := [
		{"id": "crate_a", "name": "Crate A", "kind": "loose", "position": [2, 0], "hp": 40, "max_hp": 40, "contents": []},
		{"id": "crate_b", "name": "Crate B", "kind": "loose", "position": [2, 0], "hp": 40, "max_hp": 40, "contents": []},
		{"id": "magic_crate", "name": "Magic crate", "kind": "loose", "position": [2, 0], "hp": 40, "max_hp": 40, "contents": [], "magical": true},
		{"id": "worn_cloak", "name": "Worn cloak", "kind": "loose", "position": [2, 0], "hp": 40, "max_hp": 40, "contents": [], "worn": true}]
	return {"id": "cxm30:room", "cells": [[0, 0], [1, 0], [2, 0], [3, 0]], "walls": [], "party_positions": {caster.character_id: [0, 0]}, "objects": objects}


static func _hero(klass: String, level: int, spell: String) -> Character:
	var c := Character.new()
	c.initialize("CXM30 " + klass, "human", klass, AbilityScores.new(), "gold", {})
	while c.level < level: c.level_up()
	c.character_id = "cxm30:" + klass
	c.known_spells.assign([spell])
	c.ability_scores.charisma = 30
	return c


static func run(check: Callable) -> void:
	for pair in [["sorcerer", 1, "sorcerous_burst"], ["warlock", 5, "eldritch_blast"]]:
		var spell_id: String = pair[2]
		var spell := DataLoader.get_spell(spell_id)
		check.call(LocalRoomSharedSpells.object_spell(spell), "CXM-30 %s can target room objects" % spell_id)
		var caster := _hero(pair[0], pair[1], spell_id)
		var room := _room(caster)
		var grid := PerceptionChecks.grid()
		var party := [caster]
		check.call(not LocalRoomSharedSpells.cast_object(room, caster, spell_id, "magic_crate", party, grid).get("success", false), "CXM-30 %s refuses a magical object" % spell_id)
		check.call(not LocalRoomSharedSpells.cast_object(room, caster, spell_id, "worn_cloak", party, grid).get("success", false), "CXM-30 %s refuses a worn object" % spell_id)
		var hurt := false
		var attempts := 0
		while attempts < 40 and not hurt:
			attempts += 1
			LocalRoomSharedSpells.cast_object(room, caster, spell_id, "crate_a", party, grid)
			hurt = int(LocalRoomRules.get_object(room, "crate_a").hp) < 40
		check.call(hurt, "CXM-30 %s eventually damages the chosen object (%d casts)" % [spell_id, attempts])
		check.call(int(LocalRoomRules.get_object(room, "crate_b").hp) == 40 and int(LocalRoomRules.get_object(room, "magic_crate").hp) == 40, "CXM-30 %s leaves the other objects in the same cell untouched" % spell_id)
		grid.free()
	var fire := DataLoader.get_spell("sorcerous_burst").duplicate(true)
	check.call(not CombatObjectRules.spell_ignites(fire), "CXM-30 Sorcerous Burst on its default acid doesn't light anything")
	fire["damage_type"] = "fire"
	check.call(CombatObjectRules.spell_ignites(fire), "CXM-30 Sorcerous Burst set to fire lights flammable objects")
	var brazier := {"id": "wood_box", "name": "Wood box", "kind": "loose", "material": "wood", "hp": 20, "max_hp": 20, "contents": []}
	check.call(CombatObjectRules.ignite(brazier) and brazier.burning, "CXM-30 a wooden object catches fire")
	check.call(not CombatObjectRules.ignite({"id": "worn", "material": "wood", "hp": 5, "max_hp": 5, "worn": true}), "CXM-30 a worn wooden object doesn't")


## CXM-36: Vicious Mockery needs a target you can see OR hear.
static func run_hearing(check: Callable) -> void:
	var mockery := DataLoader.get_spell("vicious_mockery")
	check.call(bool(mockery.get("requires_target_see_or_hear", false)) and SharedSpell.content_error(mockery).is_empty(), "CXM-36 Vicious Mockery is data-marked see-or-hear and still validates")
	var bard := _hero("bard", 1, "vicious_mockery")
	var goblin := Character.new()
	goblin.initialize("CXM36 Goblin", "human", "fighter", AbilityScores.new(), "gold", {})
	var grid := PerceptionChecks.grid()
	var decisions := {"spell_visibility": {"grid": grid, "caster_position": Vector2i(0, 0), "target_position": Vector2i(2, 0)}}
	check.call(CombatAction.validate_spell_target(bard, goblin, mockery, 10, decisions).get("success", false), "CXM-36 Mockery works on a target in plain view")
	bard.add_condition("blinded", 10)
	check.call(CombatAction.validate_spell_target(bard, goblin, mockery, 10, decisions).get("success", false), "CXM-36 a blinded bard can still hear the target and mock it")
	bard.add_condition("deafened", 10)
	check.call(not CombatAction.validate_spell_target(bard, goblin, mockery, 10, decisions).get("success", true), "CXM-36 a blinded and deafened bard can't")
	bard.remove_condition("blinded")
	check.call(CombatAction.validate_spell_target(bard, goblin, mockery, 10, decisions).get("success", false), "CXM-36 a deafened bard who can see the target can still mock it")
	grid.free()


## CXM-36: Starry Wisp glow and Faerie Fire outlining objects.
static func run_light(check: Callable) -> void:
	check.call(CombatPerception.condition_dim_light_radius_hexes({"conditions": {"starry_wisp": 2}}) == 2 and CombatPerception.condition_dim_light_radius_hexes({"conditions": {}}) == 0, "CXM-36 a Starry Wisp mark sheds Dim Light in a 10-foot radius")
	var caster := _hero("bard", 1, "faerie_fire")
	caster.concentrating_on = {"spell_id": "faerie_fire", "effect_source": "ff:1", "targets": []}
	PartyManager.characters["cxm36:bard"] = caster
	var crate := {"id": "ff_crate", "name": "Crate", "kind": "loose", "position": [2, 0], "hp": 20, "max_hp": 20, "contents": []}
	var worn := {"id": "ff_worn", "name": "Cloak", "kind": "loose", "position": [2, 0], "hp": 20, "max_hp": 20, "contents": [], "worn": true}
	check.call(CombatObjectRules.outline(crate, caster, "ff:1") and not CombatObjectRules.outline(worn, caster, "ff:1"), "CXM-36 Faerie Fire outlines an unattended object but not a worn one")
	check.call(CombatObjectRules.is_outlined(crate) and CombatObjectRules.make_resolution_target(crate).conditions.has("outlined"), "CXM-36 an outlined object counts as outlined while the caster concentrates")
	check.call(CombatAction.is_outlined_for(CombatObjectRules.make_resolution_target(crate), caster) and not CombatAction.is_outlined_for(CombatObjectRules.make_resolution_target(worn), caster), "CXM-36 attacks on an outlined object get Advantage; others don't")
	var grid := PerceptionChecks.grid()
	CombatPerception.configure_ambient_light(grid, "dark")
	grid.entities.append({"hex_position": Vector2i(2, 0), "world_object": crate})
	check.call(CombatPerception.illumination_level_at(grid, Vector2i(3, 0)) == "dim" and CombatPerception.illumination_level_at(grid, Vector2i(6, 0)) == "dark", "CXM-36 an outlined object sheds Dim Light 10 feet and no farther")
	caster.concentrating_on = {}
	check.call(not CombatObjectRules.is_outlined(crate) and not CombatObjectRules.make_resolution_target(crate).conditions.has("outlined") and CombatPerception.illumination_level_at(grid, Vector2i(3, 0)) == "dark", "CXM-36 ending concentration ends the outline and its light")
	PartyManager.characters.erase("cxm36:bard")
	grid.free()



## CXM-36: the hooded lantern's hood.
static func run_hood(check: Callable) -> void:
	var scout := Character.new()
	scout.initialize("CXM36 Scout", "human", "fighter", AbilityScores.new(), "gold", {})
	var lamp := Batch041Checks.add_copy(scout, "lantern_hooded")
	var torch := Batch041Checks.add_copy(scout, "torch")
	Batch041Checks.add_copy(scout, "oil_flask")
	scout.inventory.consume_instance(lamp, scout)
	var open := scout.inventory.get_instance(lamp)
	check.call(LightSourceRules.bright_radius_hexes(open) == 6 and LightSourceRules.dim_radius_hexes(open) == 12, "CXM-36 an open hooded lantern is Bright 30 ft and Dim 60 ft")
	var lowered := LightSourceRules.toggle_hood(scout.inventory, lamp)
	var dark := scout.inventory.get_instance(lamp)
	check.call(lowered.success and lowered.hooded and LightSourceRules.is_hooded(dark) and LightSourceRules.bright_radius_hexes(dark) == 0 and LightSourceRules.dim_radius_hexes(dark) == 1 and LightSourceRules.is_lit(dark), "CXM-36 lowering the hood leaves only Dim Light in 5 feet and the lantern stays lit")
	check.call(LightSourceRules.record_error(dark).is_empty(), "CXM-36 a hooded lantern saves cleanly")
	var raised := LightSourceRules.toggle_hood(scout.inventory, lamp)
	check.call(raised.success and not raised.hooded and LightSourceRules.bright_radius_hexes(scout.inventory.get_instance(lamp)) == 6, "CXM-36 raising the hood restores the full light")
	check.call(not LightSourceRules.toggle_hood(scout.inventory, torch).success, "CXM-36 a torch has no hood")


## CXM-36: covering the Light cantrip's object.
static func run_cover(check: Callable) -> void:
	var marker := LightRules.create_marker(Vector2i(2, 0), "c", "Caster")
	check.call(LightRules.bright_hexes(marker) == 4 and LightRules.dim_hexes(marker) == 8, "CXM-36 an uncovered Light sheds Bright 20 ft and Dim 20 ft more")
	check.call(LightRules.toggle_cover(marker) and LightRules.bright_hexes(marker) == 0 and LightRules.dim_hexes(marker) == 0, "CXM-36 covering the object blocks all of its light")
	check.call(not LightRules.toggle_cover(marker) and LightRules.bright_hexes(marker) == 4, "CXM-36 uncovering it restores the light")
	var grid := PerceptionChecks.grid()
	CombatPerception.configure_ambient_light(grid, "dark")
	marker["covered"] = true
	grid.add_entity({"hex_position": Vector2i(2, 0), "bright_light_radius_hexes": LightRules.bright_hexes(marker), "dim_light_radius_hexes": LightRules.dim_hexes(marker)})
	check.call(CombatPerception.illumination_level_at(grid, Vector2i(3, 0)) == "dark", "CXM-36 a covered Light leaves the room dark")
	grid.free()


## CXM-40: Comprehend Languages and Tongues widen who can understand whom.
static func run_languages(check: Callable) -> void:
	for spell_id in ["comprehend_languages", "tongues"]:
		var spell := DataLoader.get_spell(spell_id)
		check.call(SharedSpell.uses(spell) and SharedSpell.content_error(spell).is_empty() and SpellSupport.is_available(spell), "CXM-40 %s is available shared data" % spell_id)
	var elf := _hero("wizard", 1, "comprehend_languages")
	var druid := _hero("druid", 1, "tongues")
	var rogue := _hero("rogue", 1, "tongues")
	var human := Character.new()
	human.initialize("Plain human", "human", "fighter", AbilityScores.new())
	var tiefling := Character.new()
	tiefling.initialize("Plain tiefling", "tiefling", "fighter", AbilityScores.new())
	check.call("Common" in human.known_languages and not ("Choice" in human.known_languages) and "Druidic" in druid.known_languages and "Thieves' Cant" in rogue.known_languages and not ("Druidic" in human.known_languages), "CXM-40 new characters start with Common, their species languages and their class's secret language")
	var elvish := Character.new()
	elvish.initialize("Plain elf", "elf", "fighter", AbilityScores.new())
	check.call("Elvish" in elvish.known_languages, "CXM-40 an elf starts knowing Elvish")
	var foreigner := {"languages": ["Abyssal"]}
	check.call(CommunicationRules.shared_language(foreigner, human).is_empty() and CommunicationRules.shared_language(human, foreigner).is_empty(), "CXM-40 without magic nobody shares a language with an Abyssal speaker")
	human.add_condition("comprehending", 600)
	check.call(CommunicationRules.shared_language(foreigner, human) == "Abyssal" and CommunicationRules.shared_language(human, foreigner).is_empty(), "CXM-40 Comprehend Languages lets the caster understand but not answer")
	human.remove_condition("comprehending")
	human.add_condition("tongues", 600)
	check.call(CommunicationRules.shared_language(foreigner, human) == "Abyssal" and not CommunicationRules.shared_language(human, {"languages": ["Abyssal"]}).is_empty() , "CXM-40 Tongues lets the target understand and be understood")
	var mute := {"languages": []}
	check.call(CommunicationRules.shared_language(human, mute).is_empty(), "CXM-40 Tongues does not reach a creature that knows no language")


## CXM-40: Magic Mouth stores a message on one object; Sending is paid for and capped at 25 words.
static func run_messages(check: Callable) -> void:
	var mouth := DataLoader.get_spell("magic_mouth")
	check.call(SharedSpell.uses(mouth) and SharedSpell.content_error(mouth).is_empty() and SpellSupport.is_available(mouth) and LocalRoomSharedSpells.object_spell(mouth), "CXM-40 Magic Mouth is available shared object data")
	var wizard := _hero("wizard", 1, "magic_mouth")
	wizard.spell_slots = {"2": 1}
	wizard.known_spells.append("sending")
	Batch041Checks.add_copy(wizard, "jade_dust_10gp")
	wizard.inventory.add_item("component_pouch")
	var room := _room(wizard)
	room["party_positions"][wizard.character_id] = [1, 0]
	var grid := PerceptionChecks.grid()
	var party := [wizard]
	var long_line := " ".join(range(1, 31).map(func(n): return "w%d" % n))
	var blank := LocalRoomSharedSpells.cast_object(room, wizard, "magic_mouth", "crate_a", party, grid)
	check.call(not blank.get("success", true) or ObjectMarkRules.marks(LocalRoomRules.get_object(room, "crate_a")).is_empty(), "CXM-40 Magic Mouth with no message implants nothing")
	wizard.spell_slots = {"2": 1}
	var cast := LocalRoomSharedSpells.cast_object(room, wizard, "magic_mouth", "crate_a", party, grid, {"_message_text": long_line})
	var crate := LocalRoomRules.get_object(room, "crate_a")
	var stored := str(ObjectMarkRules.marks(crate)[0].get("message", "")) if not ObjectMarkRules.marks(crate).is_empty() else ""
	check.call(cast.get("success", false) and stored.split(" ").size() == 25 and ObjectMarkRules.marks(LocalRoomRules.get_object(room, "crate_b")).is_empty() and ObjectMarkRules.saved_error(crate).is_empty(), "CXM-40 Magic Mouth keeps 25 words on that one crate (%s)" % str(cast.get("message", "")))
	LocalRoomRules.spoken_messages.clear()
	LocalRoomRules.interact(room, "crate_b", "inspect", wizard)
	var quiet := LocalRoomRules.spoken_messages.size()
	LocalRoomRules.interact(room, "crate_a", "inspect", wizard)
	var spoke := LocalRoomRules.spoken_messages.duplicate()
	LocalRoomRules.spoken_messages.clear()
	LocalRoomRules.interact(room, "crate_a", "inspect", wizard)
	check.call(quiet == 0 and spoke == [stored] and LocalRoomRules.spoken_messages.is_empty() and ObjectMarkRules.marks(LocalRoomRules.get_object(room, "crate_a")).is_empty(), "CXM-40 touching the crate makes it speak once, and other objects stay quiet")
	var friend := _hero("fighter", 1, "")
	friend.character_id = "sending_friend"
	var no_slot := LocalRoomSpellEffects.cast(room, wizard, "sending", friend, [wizard, friend])
	wizard.spell_slots = {"3": 1}
	var sent := LocalRoomSpellEffects.cast(room, wizard, "sending", friend, [wizard, friend])
	var to_self := LocalRoomSpellEffects.cast(room, wizard, "sending", wizard, [wizard, friend])
	check.call(not no_slot.get("success", true) and sent.get("success", false) and int(sent.exchange.max_words) == 25 and wizard.spell_slots["3"] == 0 and not to_self.get("success", true), "CXM-40 Sending costs a level 3 slot, is capped at 25 words and needs someone else")
	grid.free()

## CXM-42: image illusions are seen through one observer at a time.
static func run_illusions(check: Callable) -> void:
	for spell_id in ["minor_illusion", "silent_image", "major_image"]:
		check.call(SpellSupport.is_available(DataLoader.get_spell(spell_id)) and MinorIllusionRules.is_illusion(DataLoader.get_spell(spell_id)), "CXM-42 %s is available as a located illusion" % spell_id)
	var image := MinorIllusionRules.create_illusion(Vector2i(2, 0), "caster", "Caster", "image", "A knight", 1, DataLoader.get_spell("silent_image"), 14)
	var no_sound := MinorIllusionRules.create_illusion(Vector2i(2, 0), "caster", "Caster", "sound", "A growl", 1, DataLoader.get_spell("silent_image"), 14)
	var minor_sound := MinorIllusionRules.create_illusion(Vector2i(2, 0), "caster", "Caster", "sound", "A growl", 1, DataLoader.get_spell("minor_illusion"), 12)
	check.call(not image.is_empty() and no_sound.is_empty() and not minor_sound.is_empty() and int(image.rounds_remaining) == 100 and int(minor_sound.rounds_remaining) == 10, "CXM-42 Silent Image is image-only and lasts 10 minutes; Minor Illusion allows sound and lasts 1")
	var failed := MinorIllusionRules.investigate(image, "alice", 13)
	var passed := MinorIllusionRules.investigate(image, "bob", 14)
	check.call(not failed and passed and not MinorIllusionRules.seen_through_by(image, "alice") and MinorIllusionRules.seen_through_by(image, "bob"), "CXM-42 one observer seeing through does not help anyone else")
	var touched := MinorIllusionRules.touch(image, "alice")
	check.call(touched and MinorIllusionRules.seen_through_by(image, "alice") and not MinorIllusionRules.touch(minor_sound, "alice"), "CXM-42 touching an image shows it is not there, but a sound can't be touched")
	var ticks := MinorIllusionRules.tick(minor_sound)
	check.call(ticks.active and int(ticks.illusion.rounds_remaining) == 9 and MinorIllusionRules.seen_through_by(ticks.illusion, "alice") == false, "CXM-42 time passes without changing who has seen through it")

## CXM-54: Pact of the Chain teaches Find Familiar for free and lends the familiar one attack.
static func run_chain(check: Callable) -> void:
	var warlock := _hero("warlock", 1, "")
	warlock.known_spells.clear()
	check.call(WarlockRules.choose_invocations(warlock, ["pact_of_the_chain"]) and WarlockRules.has_invocation(warlock, "pact_of_the_chain"), "CXM-54 a level 1 warlock can take Pact of the Chain")
	warlock.spell_slots = {}
	Batch041Checks.add_copy(warlock, "incense_10gp")
	warlock.inventory.add_item("component_pouch")
	var room := _room(warlock)
	room["party_positions"][warlock.character_id] = [0, 0]
	var party := [warlock]
	var normal := LocalRoomFamiliars.cast_find_familiar(room, warlock, party, "imp", "fiend", false)
	var familiar_state := FamiliarRules.state(warlock)
	check.call(normal.get("success", false) and "find_familiar" in warlock.known_spells and str(familiar_state.get("form_id", "")) == "imp" and str(familiar_state.get("creature_type", "")) == "fiend" and FamiliarRules.saved_error(warlock.to_dict()).is_empty(), "CXM-54 Chain casts Find Familiar with no spell slot and may pick the Imp (%s)" % str(normal.get("message", "")))
	var plain := _hero("wizard", 1, "find_familiar")
	plain.spell_slots = {"1": 1}
	Batch041Checks.add_copy(plain, "incense_10gp")
	plain.inventory.add_item("component_pouch")
	var plain_room := _room(plain)
	plain_room["party_positions"][plain.character_id] = [0, 0]
	var refused := LocalRoomFamiliars.cast_find_familiar(plain_room, plain, [plain], "imp", "fiend", false)
	check.call(not refused.get("success", true), "CXM-54 without Pact of the Chain the special forms stay locked")
	var imp_attack := FamiliarChainRules.profile("imp")
	var cat_attack := FamiliarChainRules.profile("cat")
	check.call(not imp_attack.is_empty() and not cat_attack.is_empty() and bool(cat_attack.get("fixed_damage", false)) and int(cat_attack.get("attack_bonus_override", 0)) == 4, "CXM-54 the familiar's own attack becomes a weapon profile")
	var ready := {"reaction_available": true, "character": FamiliarRules.character(warlock), "familiar_form_id": "imp"}
	var spent := {"reaction_available": false, "character": FamiliarRules.character(warlock), "familiar_form_id": "imp"}
	check.call(FamiliarChainRules.error(warlock, ready, 1).is_empty() and not FamiliarChainRules.error(warlock, ready, 0).is_empty() and not FamiliarChainRules.error(warlock, spent, 1).is_empty() and not FamiliarChainRules.error(plain, ready, 1).is_empty(), "CXM-54 the borrowed attack needs the Attack action, an unspent Reaction and the pact")

## ADR-0018: the familiar spell is found by its remote_link (sensor_kind familiar), not its ID.
static func run_familiar_rename(check: Callable) -> void:
	var copy := DataLoader.get_spell("find_familiar").duplicate(true)
	copy["id"] = "bound_spirit"
	copy["name"] = "Bound Spirit"
	DataLoader.spells["bound_spirit"] = copy
	var wizard := _hero("wizard", 1, "bound_spirit")
	wizard.spell_slots = {"1": 1}
	Batch041Checks.add_copy(wizard, "incense_10gp")
	wizard.inventory.add_item("component_pouch")
	var room := _room(wizard)
	room["party_positions"][wizard.character_id] = [0, 0]
	var form_id := str(DruidRules.wild_companion_forms()[0]["id"])
	var cast := LocalRoomFamiliars.cast_find_familiar(room, wizard, [wizard], form_id, "fey", false)
	var record := FamiliarRules.state(wizard)
	check.call(FamiliarRules.familiar_spell_id(wizard) == "bound_spirit" and cast.get("success", false) and str(record.get("origin", "")) == "bound_spirit", "ADR-0018 a renamed Find Familiar copy summons a familiar (%s)" % str(cast.get("message", "")))
	check.call(FamiliarRules.saved_error(wizard.to_dict()).is_empty() and not FamiliarRules.remote_policy(wizard).is_empty(), "ADR-0018 the renamed familiar saves and keeps its senses link")
	var stranger := _hero("wizard", 1, "magic_missile")
	check.call(FamiliarRules.familiar_spell_id(stranger).is_empty(), "ADR-0018 without a familiar spell there is nothing to cast")
	DataLoader.spells.erase("bound_spirit")


## ADR-0018: the combat whisper comes from message_exchange data, not the spell ID.
static func run_message_rename(check: Callable) -> void:
	var copy := DataLoader.get_spell("message").duplicate(true)
	copy["id"] = "renamed_message"
	check.call(SpellSupport.is_available(copy) and MessageRules.is_exchange(copy) and int(copy.message_exchange.max_words) == 0, "ADR-0018 a renamed Message is available and still opens an unlimited whisper exchange")
	var capped := copy.duplicate(true)
	capped["message_exchange"] = {"max_words": 25}
	var broken := copy.duplicate(true)
	broken["message_exchange"] = {"max_words": -3}
	check.call(MessageRules.is_exchange(capped) and not SpellSupport.is_available(broken) and not MessageRules.is_exchange(DataLoader.get_spell("sending")), "ADR-0018 message word caps come from data, a bad cap is unavailable, and room-only Sending has no combat whisper")


## ADR-0018: illusion stats come from the spell's illusion block, not its ID.
static func run_illusion_rename(check: Callable) -> void:
	var copy := DataLoader.get_spell("major_image").duplicate(true)
	copy["id"] = "renamed_major_image"
	DataLoader.spells[copy.id] = copy
	var made := MinorIllusionRules.create_illusion(Vector2i(1, 0), "caster", "Caster", "image_and_sound", "A dragon roars", 1, copy, 15)
	var refused := MinorIllusionRules.create_illusion(Vector2i(1, 0), "caster", "Caster", "sound", "Just a roar", 1, copy, 15)
	check.call(SpellSupport.is_available(copy) and not made.is_empty() and int(made.rounds_remaining) == 100 and str(made.spell_id) == "renamed_major_image" and refused.is_empty(), "ADR-0018 a renamed Major Image is available, uses its data forms and lasts its data rounds")
	var broken := copy.duplicate(true)
	broken["illusion"] = {"forms": ["smell"], "rounds": 10, "prompt": "x"}
	check.call(not SpellSupport.is_available(broken) and MinorIllusionRules.create_illusion(Vector2i.ZERO, "c", "C", "smell", "x", 1, broken).is_empty(), "ADR-0018 an illusion with an unknown form is unavailable")
	DataLoader.spells.erase(copy.id)


## ADR-0018: pact behavior comes from the invocation's effects, not its ID.
## Both pacts are copied under made-up IDs; the copies must still work.
static func run_pact_rename(check: Callable) -> void:
	var options: Array = DataLoader.get_character_class("warlock")["eldritch_invocation_options"]
	var added: Array = []
	for original_id in ["pact_of_the_chain", "pact_of_the_blade"]:
		for option in options.duplicate():
			if str(option.get("id", "")) == original_id:
				var copy: Dictionary = option.duplicate(true)
				copy["id"] = "renamed_%s" % original_id
				options.append(copy)
				added.append(copy)
	var warlock := _hero("warlock", 1, "")
	warlock.known_spells.clear()
	warlock.character_id = "cxm30:renamed_chain"
	var chose := WarlockRules.choose_invocations(warlock, ["renamed_pact_of_the_chain"])
	warlock.spell_slots = {}
	Batch041Checks.add_copy(warlock, "incense_10gp")
	warlock.inventory.add_item("component_pouch")
	var room := _room(warlock)
	room["party_positions"][warlock.character_id] = [0, 0]
	var cast := LocalRoomFamiliars.cast_find_familiar(room, warlock, [warlock], "imp", "fiend", false)
	var ready := {"reaction_available": true, "character": FamiliarRules.character(warlock), "familiar_form_id": "imp"}
	check.call(chose and not WarlockRules.has_invocation(warlock, "pact_of_the_chain") and cast.get("success", false) and "find_familiar" in warlock.known_spells and "imp" in FamiliarRules.pact_forms(warlock) and FamiliarChainRules.error(warlock, ready, 1).is_empty(), "ADR-0018 a renamed Pact of the Chain still grants free Find Familiar, its forms and the borrowed attack (%s)" % str(cast.get("message", "")))
	var blade := _hero("warlock", 1, "")
	blade.character_id = "cxm30:renamed_blade"
	var chose_blade := WarlockRules.choose_invocations(blade, ["renamed_pact_of_the_blade"])
	blade.inventory.add_item("longsword")
	blade.inventory.equip(Inventory.Slot.WEAPON, "longsword")
	var bonded := WarlockRules.bond_pact_weapon(blade)
	var sword := DataLoader.get_item("longsword")
	warlock = blade
	check.call(chose_blade and bonded.get("success", false) and int(bonded.get("seconds", 0)) == 60 and WarlockRules.is_pact_weapon(warlock, sword) and WarlockRules.choose_pact_weapon_damage_type(warlock, "radiant") and not WarlockRules.choose_pact_weapon_damage_type(warlock, "fire"), "ADR-0018 a renamed Pact of the Blade still bonds, counts as the pact weapon and offers only its data damage types")
	for copy in added: options.erase(copy)

## CXM-37: Pass without Trace is a shared spell granting a flat Stealth bonus.
static func run_veil(check: Callable) -> void:
	var spell := DataLoader.get_spell("pass_without_trace")
	check.call(SharedSpell.uses(spell) and SharedSpell.content_error(spell).is_empty() and SpellSupport.is_available(spell), "CXM-37 Pass without Trace is available shared data")
	var rogue := _hero("rogue", 1, "pass_without_trace")
	var plain := EventResolver.resolve_skill_check(rogue, {"ability": "DEX", "skill": "Stealth", "dc": 15})
	rogue.add_condition("veiled", 600)
	var veiled := EventResolver.resolve_skill_check(rogue, {"ability": "DEX", "skill": "Stealth", "dc": 15})
	check.call(int(veiled.base_modifier) - int(plain.base_modifier) == 10, "CXM-37 a veiled creature adds +10 to Stealth checks")
	var other := EventResolver.resolve_skill_check(rogue, {"ability": "WIS", "skill": "Perception", "dc": 10})
	rogue.remove_condition("veiled")
	var other_plain := EventResolver.resolve_skill_check(rogue, {"ability": "WIS", "skill": "Perception", "dc": 10})
	check.call(int(other.base_modifier) == int(other_plain.base_modifier), "CXM-37 the bonus applies to Stealth only")


## CXM-44: Daylight is a shared zone that sheds light and dispels Darkness.
static func run_daylight(check: Callable) -> void:
	var spell := DataLoader.get_spell("daylight")
	check.call(SharedSpell.uses(spell) and SharedSpell.content_error(spell).is_empty() and SpellSupport.is_available(spell), "CXM-44 Daylight is available shared data")
	var lit := SharedZones.light_hexes({"shared_zone": true, "spell_id": "daylight"})
	check.call(lit.get("bright", 0) == 12 and lit.get("dim", 0) == 24, "CXM-44 Daylight is Bright 60 ft and Dim to 120 ft")
	check.call(SharedZones.light_hexes({"spell_id": "daylight"}).is_empty() and SharedZones.light_hexes({"shared_zone": true, "spell_id": "fireball"}).is_empty(), "CXM-44 only a live shared light zone sheds light")


## CXM-44/51: Continual Flame marks an exact object, which then sheds light.
static func run_marks(check: Callable) -> void:
	var spell := DataLoader.get_spell("continual_flame")
	check.call(SharedSpell.uses(spell) and SharedSpell.content_error(spell).is_empty() and SpellSupport.is_available(spell) and LocalRoomSharedSpells.object_spell(spell), "CXM-44 Continual Flame is available shared object data")
	var wizard := _hero("wizard", 1, "continual_flame")
	wizard.spell_slots = {"2": 1}
	var dust := Batch041Checks.add_copy(wizard, "ruby_dust_50gp")
	var room := _room(wizard)
	room["party_positions"][wizard.character_id] = [1, 0] # touch range
	var grid := PerceptionChecks.grid()
	var party := [wizard]
	var cast := LocalRoomSharedSpells.cast_object(room, wizard, "continual_flame", "crate_a", party, grid)
	var crate := LocalRoomRules.get_object(room, "crate_a")
	check.call(cast.get("success", false) and ObjectMarkRules.marks(crate).size() == 1 and wizard.spell_slots["2"] == 0, "CXM-44 casting marks the chosen crate and spends the slot (%s)" % str(cast.get("message", "")))
	check.call(wizard.inventory.get_instance(dust).is_empty(), "CXM-44 the ruby dust is consumed")
	check.call(ObjectMarkRules.marks(LocalRoomRules.get_object(room, "crate_b")).is_empty(), "CXM-44 other objects in the cell are untouched")
	check.call(ObjectMarkRules.light_hexes(crate) == {"bright": 4, "dim": 8}, "CXM-44 the marked object sheds torch light (Bright 20 ft, Dim 40 ft)")
	check.call(ObjectMarkRules.saved_error(crate).is_empty() and not ObjectMarkRules.saved_error({"spell_marks": [{"spell_id": "x"}]}).is_empty(), "CXM-44 the mark is validated when saved")
	CombatPerception.configure_ambient_light(grid, "dark")
	grid.entities.append({"hex_position": Vector2i(-3, 0), "world_object": crate})
	check.call(CombatPerception.illumination_level_at(grid, Vector2i(0, 0)) == "bright" and CombatPerception.illumination_level_at(grid, Vector2i(4, 0)) == "dim" and CombatPerception.illumination_level_at(grid, Vector2i(8, 0)) == "dark", "CXM-44 the room is bright near the flame, dim farther, dark beyond 40 feet")
	var failed := ObjectMarkRules.dispel(crate.duplicate(true), 1, func(): return 1)
	check.call(failed.is_empty(), "CXM-44 a level-1 Dispel can't end a level-2 flame without a good check")
	var kept := crate.duplicate(true)
	check.call(ObjectMarkRules.dispel(kept, 1, func(): return 12).size() == 1 and ObjectMarkRules.marks(kept).is_empty(), "CXM-44 a check of 10 + level ends it")
	check.call(ObjectMarkRules.dispel(crate, 2, func(): return 1).size() == 1 and ObjectMarkRules.light_hexes(crate).is_empty(), "CXM-44 a slot of the flame's level ends it outright and the light goes")
	grid.free()


## CXM-51: Spiritual Weapon's force is an anchored point its bonus-action strike reaches from.
static func run_spiritual_weapon(check: Callable) -> void:
	var original := DataLoader.get_spell("spiritual_weapon")
	check.call(SharedSpell.uses(original) and SharedSpell.content_error(original).is_empty() and SpellSupport.is_available(original), "CXM-51 Spiritual Weapon is available shared data (%s)" % SharedSpell.content_error(original))
	var spell := original.duplicate(true)
	spell["id"] = "renamed_weapon"
	DataLoader.spells[spell.id] = spell
	var cleric := _hero("cleric", 1, "renamed_weapon")
	cleric.character_id = "cxm51:cleric"
	cleric.concentrating_on = {"spell_id": "renamed_weapon", "effects": [], "targets": []}
	SpellGrantedActions.capture(cleric, spell, 3)
	check.call(SpellGrantedActions.available(cleric).is_empty(), "CXM-51 the bonus-action strike isn't offered on the casting turn")
	SpellGrantedActions.settle_anchor(cleric, spell, Vector2i(0, 0), Vector2i(4, 0))
	check.call(cleric.concentrating_on.get("anchor", []) == [3, 0], "CXM-51 casting leaves the force next to its target, on the caster's side")
	CombatAction.active_turn_serial += 1
	var offered := SpellGrantedActions.available(cleric)
	check.call(offered.size() == 1 and str(offered[0].cost) == "bonus_action", "CXM-51 on a later turn a renamed Spiritual Weapon offers its strike as a Bonus Action")
	var payload := SpellGrantedActions.entry_payload(offered[0])
	check.call(int(payload.range) == 5 and SpellGrantedActions.origin(cleric, payload, Vector2i(0, 0)) == Vector2i(3, 0) and int(payload._selected_spell_slot_level) == 3 and str(payload.attack_type) == "melee_spell", "CXM-51 the strike reaches 25 feet from the force (move 20 + 5), keeps the cast's slot level and is a melee spell attack")
	SpellGrantedActions.settle_anchor(cleric, payload, Vector2i(3, 0), Vector2i(3, 5))
	check.call(cleric.concentrating_on.get("anchor", []) == [3, 4], "CXM-51 after striking, the force settles next to the new target")
	check.call(SpellGrantedActions.origin(cleric, original, Vector2i(9, 9)) == Vector2i(9, 9), "CXM-51 the cast itself still measures from the caster")
	cleric.concentrating_on = {}
	check.call(SpellGrantedActions.origin(cleric, payload, Vector2i(1, 1)) == Vector2i(1, 1), "CXM-51 when Concentration ends the force is gone")
	var bad := spell.duplicate(true)
	bad.granted_action["anchor"] = {"move": 99}
	check.call(not SpellGrantedActions.rule_error(bad).is_empty(), "CXM-51 an out-of-range anchor move is rejected")
	DataLoader.spells.erase(spell.id)


## CXM-13: Haste's extra action can be the Attack action, one attack only.
static func run_haste_attack(check: Callable) -> void:
	var haste := DataLoader.get_spell("haste")
	var substitution: Dictionary = haste.effects[0].get("action_cost_substitution", {})
	check.call(SharedSpell.content_error(haste).is_empty() and "attack" in substitution.get("actions", []) and str(substitution.get("cost", "")) == "hasted_action", "CXM-13 Haste data lists Attack for its extra action and still validates")
	var bad := haste.duplicate(true)
	bad.effects[0]["action_cost_substitution"] = {"actions": ["cast_fireball"], "cost": "hasted_action"}
	check.call(not SharedSpell.content_error(bad).is_empty(), "CXM-13 an unknown substituted action is rejected")
	var fighter := _hero("fighter", 1, "")
	fighter.character_id = "cxm13:hasted"
	var host := CombatState.new()
	host.turn_budget.reset(fighter)
	check.call(host._attack_action_cost(fighter) == "action", "CXM-13 the ordinary Attack action pays with the Action first")
	host.turn_budget.action_available = false
	check.call(host._attack_action_cost(fighter).is_empty(), "CXM-13 with no Action and no Haste there's no Attack")
	fighter.features.append({"id": "fixture:limited_attack", "name": "Limited attack", "type": "passive", "effects": [{"type": "action_cost_substitution", "actions": ["attack", "dash"], "cost": "hasted_action"}]})
	host.turn_budget.hasted_actions = 1
	check.call(host._attack_action_cost(fighter) == "hasted_action", "CXM-13 a granted hasted_action can pay for an Attack")
	host._begin_attack_action(fighter)
	check.call(host.remaining_attack_swings == 1 and host.attack_action_total == 1 and host.turn_budget.hasted_actions == 0 and host._attack_action_cost(fighter).is_empty(), "CXM-13 that Attack allows exactly one attack and spends the extra action")
	host.free()


## CXM-44: Dispel Magic can target an ongoing spell area ("a magical effect").
static func run_dispel_areas(check: Callable) -> void:
	var dispel := DataLoader.get_spell("dispel_magic").duplicate(true)
	var renamed := dispel.duplicate(true)
	renamed["id"] = "renamed_dispel"
	check.call(SharedSpell.content_error(dispel).is_empty() and SharedSpell.ends_areas(dispel) and SharedSpell.ends_areas(renamed) and not SharedSpell.ends_areas(DataLoader.get_spell("fireball")), "CXM-44 Dispel Magic (and a renamed copy) can target spell areas from data")
	var bad := dispel.duplicate(true)
	bad["effects"] = [{"type": "end_spells", "areas": "yes"}]
	check.call(not SharedSpell.content_error(bad).is_empty(), "CXM-44 a non-boolean areas flag is rejected")
	var grid := PerceptionChecks.grid()
	var zones := CombatSpellZones.new()
	zones.hex_grid = grid
	SharedZones.bind(zones)
	var cloud_caster := _hero("wizard", 1, "stinking_cloud")
	cloud_caster.character_id = "cxm44:cloud_caster"
	cloud_caster.concentrating_on = {"spell_id": "stinking_cloud"}
	zones.player_entities = [{"character": cloud_caster, "hex_position": Vector2i(0, 4)}]
	zones.end_concentration = func(c): c.concentrating_on = {}
	var cloud_copy := DataLoader.get_spell("stinking_cloud").duplicate(true)
	cloud_copy["id"] = "renamed_cloud"
	DataLoader.spells[cloud_copy.id] = cloud_copy
	zones.active_spell_zones["zone:low"] = {"source_id": "zone:low", "spell_id": "stinking_cloud", "caster_id": cloud_caster.character_id, "coords": [Vector2i(2, 0), Vector2i(3, 0)], "slot_level": 3, "shared_zone": true, "concentration": true}
	zones.active_spell_zones["zone:high"] = {"source_id": "zone:high", "spell_id": "renamed_cloud", "caster_id": "someone_else", "coords": [Vector2i(3, 0), Vector2i(4, 0)], "slot_level": 9, "shared_zone": true, "concentration": true}
	check.call(zones.spell_areas_at(Vector2i(2, 0)) == ["zone:low"] and zones.spell_areas_at(Vector2i(3, 0)).size() == 2 and zones.spell_areas_at(Vector2i(4, 0)) == ["zone:high"] and zones.spell_areas_at(Vector2i(7, 7)).is_empty(), "CXM-44 spell areas are found by the hex they cover, renamed spells included")
	var weak := _hero("wizard", 1, "dispel_magic")
	weak.ability_scores.intelligence = 1
	weak.ability_scores.wisdom = 1
	weak.ability_scores.charisma = 1
	var resisted := SharedSpell.end_spell_area(weak, "zone:high", 3, dispel, true)
	var too_strong := SharedSpell.end_spell_area(weak, "zone:high", 3, dispel, false)
	check.call(zones.active_spell_zones.has("zone:high") and str(resisted[0]).contains("resists") and str(too_strong[0]).contains("too strong"), "CXM-44 a level-9 area survives a level-3 Dispel that fails its DC 19 check, and with checks off it isn't tried")
	var result := CombatAction.resolve_spell(weak, SharedSpell.spell_area_target("zone:low"), dispel, false, {}, [], 3, 10)
	check.call(result.get("success", false) and not zones.active_spell_zones.has("zone:low") and cloud_caster.concentrating_on.is_empty() and zones.active_spell_zones.has("zone:high"), "CXM-44 a real Dispel cast ends a level-3 Stinking Cloud outright, ends its caster's Concentration, and leaves the other area (%s)" % str(result.get("message", "")))
	DataLoader.spells.erase(cloud_copy.id)
	grid.free()


## CXM-44: Dispel Magic can pick an exact marked object in a room.
static func run_dispel_object(check: Callable) -> void:
	var dispel := DataLoader.get_spell("dispel_magic")
	check.call(SharedSpell.content_error(dispel).is_empty() and LocalRoomSharedSpells.object_spell(dispel), "CXM-44 Dispel Magic still validates and can target room objects")
	var wizard := _hero("wizard", 1, "dispel_magic")
	wizard.spell_slots = {"3": 1}
	var room := _room(wizard)
	room["party_positions"][wizard.character_id] = [1, 0]
	var flame := DataLoader.get_spell("continual_flame")
	var crate := LocalRoomRules.get_object(room, "crate_a")
	var other := LocalRoomRules.get_object(room, "crate_b")
	ObjectMarkRules.apply(crate, wizard, flame, 2)
	ObjectMarkRules.apply(other, wizard, flame, 2)
	var grid := PerceptionChecks.grid()
	var cast := LocalRoomSharedSpells.cast_object(room, wizard, "dispel_magic", "crate_a", [wizard], grid)
	check.call(cast.get("success", false) and ObjectMarkRules.marks(crate).is_empty() and wizard.spell_slots["3"] == 0, "CXM-44 Dispel Magic ends the flame on the chosen object and spends the slot (%s)" % str(cast.get("message", "")))
	check.call(ObjectMarkRules.marks(other).size() == 1, "CXM-44 the other crate in the cell keeps its flame")
	check.call(ObjectMarkRules.light_hexes(crate).is_empty() and not ObjectMarkRules.light_hexes(other).is_empty(), "CXM-44 only the dispelled object loses its light")
	var ward := DataLoader.get_spell("alarm").duplicate(true)
	ward["id"] = "renamed_ward"
	DataLoader.spells[ward.id] = ward
	room["areas"] = [
		{"id": "renamed_ward:1", "spell_id": "renamed_ward", "caster_id": "cxm44:warder", "center": [2, 0], "radius_hexes": 0, "expires_at_seconds": 99999999, "trigger_limit": 1, "triggered_by": {}, "warded_object_id": "crate_a", "slot_level": 1},
		{"id": "renamed_ward:2", "spell_id": "renamed_ward", "caster_id": "cxm44:warder", "center": [2, 0], "radius_hexes": 0, "expires_at_seconds": 99999999, "trigger_limit": 1, "triggered_by": {}, "warded_object_id": "crate_b", "slot_level": 1}]
	wizard.spell_slots = {"3": 1}
	var lifted := LocalRoomSharedSpells.cast_object(room, wizard, "dispel_magic", "crate_a", [wizard], grid)
	var left: Array = room.areas.map(func(area): return str(area.id))
	check.call(lifted.get("success", false) and left == ["renamed_ward:2"], "CXM-44 in a room, Dispel on a warded object also ends the (renamed) Alarm-style ward on it, and only that one (%s)" % str(lifted.get("message", "")))
	DataLoader.spells.erase(ward.id)
	grid.free()

## Step 21 leftovers (CXM-42 + 54 + 57):
## - Disguise Self: per-observer Investigation, physical inspection, Truesight, dismissal
## - Phantasmal Force: target-only perception and located 10-foot cube anchor range
## - Illusory Script: object_mark.script, designated/Truesight readers, expiry, Dispel erasing original
## - Pact of the Chain: Sphinx of Wonder & Venomous Snake forms + attack profiles + save validation
## - Delayed Zombie creation: Wight Life Drain max_hp->0, 24h rise, cancel, 12 cap, reload safety
## Every piece includes a renamed-copy check (ADR-0018).
class_name Step21LeftoversChecks
extends RefCounted

const P := "Step21Leftovers: "


static func run(check: Callable) -> void:
	_disguise_self(check)
	_phantasmal_force(check)
	_illusory_script(check)
	_familiar_forms(check)
	_delayed_zombie(check)


static func _wizard(id: String, level: int = 3) -> Character:
	var c := ConversionBatch002Checks.actor(id, "wizard", level)
	c.ability_scores.intelligence = 16
	return c


static func _cast_shared(caster: Character, target, spell: Dictionary, slot_level: int = -1) -> Dictionary:
	var paid := spell.duplicate(true)
	if SpellEffects.manages(paid):
		paid["_effect_cast"] = SpellEffects.begin_cast(caster, paid)
	var use_slot := int(spell.get("level", 1)) if slot_level < 0 else slot_level
	return CombatAction.resolve_spell(caster, target, paid, false, {}, [], use_slot, 1)


# --- 1. Disguise Self (CXM-42) ---------------------------------------------

static func _disguise_self(check: Callable) -> void:
	var spell := DataLoader.get_spell("disguise_self")
	check.call(SharedSpell.uses(spell) and SharedSpell.content_error(spell).is_empty() and str(spell.get("rules_status", "")) == "2024-gameplay", P + "Disguise Self validates as shared 2024 gameplay data")

	var bad := spell.duplicate(true)
	bad["effects"][0]["observer_inspection"] = {"ability": "CHA", "skill": "Deception"}
	check.call(not SharedSpell.content_error(bad).is_empty(), P + "observer_inspection refuses unsupported ability")

	var caster := _wizard("s21_disguise_caster")
	var cast_spell := spell.duplicate(true)
	cast_spell["_disguise_appearance"] = "Tall guard captain in brass armor"
	var res := _cast_shared(caster, caster, cast_spell, 1)
	var found := MinorIllusionRules.disguise_record(caster)
	check.call(bool(res.get("success", false)) and CombatAction.has_condition(caster, "disguised") and not found.is_empty() and str(found.record.get("appearance", "")) == "Tall guard captain in brass armor", P + "Disguise Self records observer_inspection and appearance")

	var dc := int(found.record.get("save_dc", 13))
	var obs_fail := _wizard("s21_obs_fail")
	var obs_pass := _wizard("s21_obs_pass")
	var obs_touch := _wizard("s21_obs_touch")
	var obs_true := _wizard("s21_obs_true")
	obs_true.add_condition("truesight", 10)

	var r_fail := MinorIllusionRules.inspect_disguise(caster, obs_fail, dc - 1)
	var r_pass := MinorIllusionRules.inspect_disguise(caster, obs_pass, dc)
	check.call(not bool(r_fail.get("seen_through", true)) and not MinorIllusionRules.has_seen_through_disguise(caster, obs_fail), P + "failed Investigation does not pierce Disguise Self")
	check.call(bool(r_pass.get("seen_through", false)) and MinorIllusionRules.has_seen_through_disguise(caster, obs_pass) and not MinorIllusionRules.has_seen_through_disguise(caster, obs_fail), P + "Disguise Self disbelief is per-observer")

	var r_touch := MinorIllusionRules.physically_inspect_disguise(caster, obs_touch)
	check.call(bool(r_touch.get("seen_through", false)) and MinorIllusionRules.has_seen_through_disguise(caster, obs_touch) and not MinorIllusionRules.has_seen_through_disguise(caster, obs_fail), P + "physical inspection reveals Disguise Self to that observer only")
	check.call(MinorIllusionRules.has_seen_through_disguise(caster, obs_true), P + "Truesight sees through Disguise Self automatically")

	var wrong_dismiss := MinorIllusionRules.dismiss_disguise(obs_pass, caster)
	check.call(not bool(wrong_dismiss.get("dismissed", true)) and CombatAction.has_condition(caster, "disguised"), P + "non-caster cannot dismiss Disguise Self")
	var dismissed := MinorIllusionRules.dismiss_disguise(caster)
	check.call(bool(dismissed.get("dismissed", false)) and not CombatAction.has_condition(caster, "disguised"), P + "caster can dismiss Disguise Self early")

	# Renamed copy (ADR-0018)
	var copy := spell.duplicate(true)
	copy["id"] = "s21_renamed_guise_veil"
	copy["name"] = "Guise Veil"
	DataLoader.spells[copy.id] = copy
	var caster2 := _wizard("s21_disguise_copy_caster")
	var res2 := _cast_shared(caster2, caster2, DataLoader.get_spell(copy.id), 1)
	var touch2 := MinorIllusionRules.physically_inspect_disguise(caster2, obs_touch)
	var dism2 := MinorIllusionRules.dismiss_disguise(caster2)
	check.call(bool(res2.get("success", false)) and bool(touch2.get("seen_through", false)) and bool(dism2.get("dismissed", false)) and not CombatAction.has_condition(caster2, "disguised"), P + "renamed Disguise Self copy inspects and dismisses identically")
	DataLoader.spells.erase(copy.id)


# --- 2. Phantasmal Force (CXM-42) ------------------------------------------

static func _phantasmal_force(check: Callable) -> void:
	var spell := DataLoader.get_spell("phantasmal_force")
	check.call(SharedSpell.uses(spell) and SharedSpell.content_error(spell).is_empty(), P + "Phantasmal Force validates with target_only_perception and anchor_range_feet")

	var bad := spell.duplicate(true)
	bad["effects"][0]["turn_start_damage"]["anchor_range_feet"] = 7
	check.call(not SharedSpell.content_error(bad).is_empty(), P + "turn_start_damage rejects non-5ft-multiple anchor_range_feet")

	var wizard := _wizard("s21_pf_wizard")
	var dupe := HuntersMarkChecks.monster("s21_pf_dupe", Vector2i(2, 0))
	dupe["saving_throw_bonuses"] = {"INT": -100}
	var bystander := _wizard("s21_pf_bystander")

	var cast := _cast_shared(wizard, dupe, spell, 2)
	var record := {}
	for src in SpellEffects.records(dupe):
		if str(SpellEffects.records(dupe)[src].get("spell_id", "")) == "phantasmal_force":
			record = SpellEffects.records(dupe)[src]
	check.call(bool(cast.get("success", false)) and record.get("anchor_hex", []) == [2, 0] and bool(record.get("target_only_perception", false)), P + "Phantasmal Force anchors to target hex and flags target_only_perception")
	check.call(MinorIllusionRules.can_perceive_phantasm(dupe, dupe) and not MinorIllusionRules.can_perceive_phantasm(dupe, bystander), P + "only the affected target perceives Phantasmal Force")

	dupe["hex_position"] = Vector2i(3, 0) # 5 ft from anchor
	check.call(MinorIllusionRules.phantasm_in_range(dupe, record), P + "Phantasmal Force deals damage when target is within 10 ft of anchor")
	dupe["hex_position"] = Vector2i(6, 0) # 20 ft from anchor
	check.call(not MinorIllusionRules.phantasm_in_range(dupe, record), P + "Phantasmal Force deals no damage when target moves beyond 10 ft of anchor")

	# Renamed copy (ADR-0018)
	var copy := spell.duplicate(true)
	copy["id"] = "s21_renamed_mind_phantom"
	copy["name"] = "Mind Phantom"
	DataLoader.spells[copy.id] = copy
	var dupe2 := HuntersMarkChecks.monster("s21_pf_dupe2", Vector2i(1, 1))
	dupe2["saving_throw_bonuses"] = {"INT": -100}
	_cast_shared(wizard, dupe2, DataLoader.get_spell(copy.id), 2)
	var rec2 := {}
	for src in SpellEffects.records(dupe2):
		if str(SpellEffects.records(dupe2)[src].get("spell_id", "")) == copy.id:
			rec2 = SpellEffects.records(dupe2)[src]
	dupe2["hex_position"] = Vector2i(5, 1)
	check.call(MinorIllusionRules.can_perceive_phantasm(dupe2, dupe2) and not MinorIllusionRules.can_perceive_phantasm(dupe2, bystander) and not MinorIllusionRules.phantasm_in_range(dupe2, rec2), P + "renamed Phantasmal Force copy keeps target-only perception and anchor range")
	DataLoader.spells.erase(copy.id)


# --- 3. Illusory Script (CXM-42) -------------------------------------------

static func _illusory_script(check: Callable) -> void:
	var spell := DataLoader.get_spell("illusory_script")
	var prev_state := GameManager.current_state
	GameManager.current_state = GameManager.GameState.DUNGEON
	check.call(SharedSpell.uses(spell) and SharedSpell.content_error(spell).is_empty() and SpellSupport.is_available(spell), P + "Illusory Script loads as shared object_mark.script spell in exploration")
	GameManager.current_state = GameManager.GameState.COMBAT
	check.call(not SpellSupport.is_available(spell), P + "Illusory Script (1 minute) is unavailable in combat")
	GameManager.current_state = prev_state

	var bad := spell.duplicate(true)
	bad["object_mark"]["script"]["duration_seconds"] = 0
	check.call(not ObjectMarkRules.error(bad).is_empty(), P + "object_mark.script refuses non-positive duration_seconds")

	var caster := _wizard("s21_script_caster")
	var ally := _wizard("s21_script_ally")
	var stranger := _wizard("s21_script_stranger")
	var trueseer := _wizard("s21_script_trueseer")
	trueseer.add_condition("truesight", 10)
	var parchment := {"id": "parchment_1", "name": "Parchment", "kind": "note", "position": [1, 0], "hp": 1}

	var prev_clock := GameManager.campaign_elapsed_seconds
	GameManager.campaign_elapsed_seconds = 1000
	var cast_spell := spell.duplicate(true)
	cast_spell["_script_true_text"] = "Meet at the sunken gate at midnight."
	cast_spell["_script_cover_text"] = "Grocery list: turnips and oats."
	cast_spell["_script_readers"] = [ally.character_id]
	var applied := ObjectMarkRules.apply(parchment, caster, cast_spell, 1)
	check.call(bool(applied.get("success", false)) and ObjectMarkRules.saved_error(parchment).is_empty(), P + "Illusory Script marks unattended parchment and passes saved_error")

	var r_caster := ObjectMarkRules.read_script(parchment, caster, 1000)
	var r_ally := ObjectMarkRules.read_script(parchment, ally, 1000)
	var r_stranger := ObjectMarkRules.read_script(parchment, stranger, 1000)
	var r_true := ObjectMarkRules.read_script(parchment, trueseer, 1000)
	check.call(bool(r_caster.sees_true) and r_caster.text == "Meet at the sunken gate at midnight.", P + "caster reads the true script")
	check.call(bool(r_ally.sees_true) and r_ally.text == "Meet at the sunken gate at midnight.", P + "designated reader reads the true script")
	check.call(not bool(r_stranger.sees_true) and r_stranger.text == "Grocery list: turnips and oats.", P + "undesignated reader sees only the cover text")
	check.call(bool(r_true.sees_true) and r_true.text == "Meet at the sunken gate at midnight.", P + "Truesight reveals the true script")

	var r_expired := ObjectMarkRules.read_script(parchment, ally, 1000 + 864000)
	check.call(bool(r_expired.get("expired", false)) and not bool(r_expired.get("sees_true", true)), P + "Illusory Script expires after 10 days")

	var bad_saved := parchment.duplicate(true)
	bad_saved["spell_marks"][0]["script"]["true_text"] = ""
	check.call(not ObjectMarkRules.saved_error(bad_saved).is_empty(), P + "malformed saved script mark refuses saved_error")

	var ended := ObjectMarkRules.dispel(parchment, 3, func(): return 20)
	check.call(ended.size() == 1 and bool(ended[0].get("erased_original", false)) and not bool(ObjectMarkRules.read_script(parchment, caster, 1000).get("has_script", true)), P + "Dispel Magic erases both the illusion and original script")

	# Renamed copy (ADR-0018)
	var copy := spell.duplicate(true)
	copy["id"] = "s21_renamed_cipher_ink"
	copy["name"] = "Cipher Ink"
	DataLoader.spells[copy.id] = copy
	var scroll := {"id": "scroll_2", "name": "Scroll", "kind": "note", "position": [2, 0], "hp": 1}
	var copy_cast := DataLoader.get_spell(copy.id).duplicate(true)
	copy_cast["_script_true_text"] = "Secret vault code 42"
	copy_cast["_script_cover_text"] = "Blank ledger"
	copy_cast["_script_readers"] = [ally.character_id]
	var copy_res := ObjectMarkRules.apply(scroll, caster, copy_cast, 1)
	check.call(bool(copy_res.get("success", false)) and ObjectMarkRules.read_script(scroll, ally, 1000).text == "Secret vault code 42" and ObjectMarkRules.read_script(scroll, stranger, 1000).text == "Blank ledger", P + "renamed Illusory Script copy hides and reveals text identically")
	DataLoader.spells.erase(copy.id)
	GameManager.campaign_elapsed_seconds = prev_clock


# --- 4. Venomous Snake & Sphinx of Wonder familiar forms (CXM-54) ----------

static func _familiar_forms(check: Callable) -> void:
	var warlock := ConversionBatch002Checks.actor("s21_chain_warlock", "warlock", 1)
	var chose := WarlockRules.choose_invocations(warlock, ["pact_of_the_chain"])
	var extra := FamiliarRules.pact_forms(warlock)
	check.call(chose and "sphinx_of_wonder" in extra and "venomous_snake" in extra, P + "Pact of the Chain includes sphinx_of_wonder and venomous_snake")
	check.call(FamiliarRules.form_known("sphinx_of_wonder") and FamiliarRules.form_known("venomous_snake"), P + "FamiliarRules recognizes sphinx_of_wonder and venomous_snake")

	var room := {"id": "s21_room", "cells": [[0, 0], [1, 0], [2, 0], [3, 0]], "walls": [], "party_positions": {warlock.character_id: [0, 0]}, "objects": [], "encounter_cleared": true}
	var prev_state := GameManager.current_state
	GameManager.current_state = GameManager.GameState.DUNGEON
	warlock.inventory.add_item("component_pouch")

	# Summon Sphinx of Wonder
	Batch041Checks.add_copy(warlock, "incense_10gp")
	var sphinx_res := LocalRoomFamiliars.cast_find_familiar(room, warlock, [warlock], "sphinx_of_wonder", "fey")
	var sphinx := FamiliarRules.character(warlock)
	var sphinx_prof := FamiliarChainRules.profile("sphinx_of_wonder")
	check.call(bool(sphinx_res.get("success", false)) and sphinx != null and sphinx.creature_type == "celestial" and sphinx.movement_speed_feet("fly") == 40 and CombatPerception._darkvision_range_feet(sphinx) == 60, P + "Sphinx of Wonder summons as Tiny Celestial with 40 ft Fly and 60 ft Darkvision")
	check.call(sphinx != null and "radiant" in sphinx.feature_uses.get("damage_resistances", []) and int(sphinx_prof.get("attack_bonus_override", 0)) == 5 and sphinx_prof.get("extra_effects", []).size() == 1, P + "Sphinx of Wonder retains resistances and +5 Rend with 2d6 Radiant")
	check.call(FamiliarRules.saved_error(warlock.to_dict()).is_empty(), P + "Sphinx of Wonder familiar passes saved_error")

	# Summon Venomous Snake
	Batch041Checks.add_copy(warlock, "incense_10gp")
	var snake_res := LocalRoomFamiliars.cast_find_familiar(room, warlock, [warlock], "venomous_snake", "fey")
	var snake := FamiliarRules.character(warlock)
	var snake_prof := FamiliarChainRules.profile("venomous_snake")
	check.call(bool(snake_res.get("success", false)) and snake != null and snake.creature_type == "beast" and snake.movement_speed_feet("swim") == 30 and int(snake.feature_uses.get("creature_blindsight_range_feet", 0)) == 10, P + "Venomous Snake summons as Tiny Beast with 30 ft Swim and 10 ft Blindsight")
	check.call(int(snake_prof.get("attack_bonus_override", 0)) == 4 and str(snake_prof.get("damage_type", "")) == "piercing" and snake_prof.get("extra_effects", []).size() == 1, P + "Venomous Snake retains +4 Bite with 1d6 Poison")
	check.call(FamiliarRules.saved_error(warlock.to_dict()).is_empty(), P + "Venomous Snake familiar passes saved_error")

	# Renamed copy (ADR-0018): renamed invocation + renamed monster form
	var custom_form := FamiliarRules.form_data("venomous_snake").duplicate(true)
	custom_form["id"] = "s21_renamed_viper"
	custom_form["name"] = "Jade Viper"
	DataLoader.monsters[custom_form.id] = custom_form
	var options: Array = DataLoader.get_character_class("warlock").get("eldritch_invocation_options", [])
	var renamed_inv := {"id": "s21_renamed_chain", "name": "Serpent Pact", "minimum_level": 1, "effects": [{"type": "familiar_pact", "grants_spell": "find_familiar", "free_cast": true, "extra_forms": [custom_form.id], "familiar_attack": true}]}
	options.append(renamed_inv)
	var warlock2 := ConversionBatch002Checks.actor("s21_chain_copy_warlock", "warlock", 1)
	var chose2 := WarlockRules.choose_invocations(warlock2, [renamed_inv.id])
	warlock2.inventory.add_item("component_pouch")
	Batch041Checks.add_copy(warlock2, "incense_10gp")
	room["party_positions"][warlock2.character_id] = [2, 0]
	var copy_res := LocalRoomFamiliars.cast_find_familiar(room, warlock2, [warlock2], custom_form.id, "fey")
	check.call(chose2 and bool(copy_res.get("success", false)) and FamiliarRules.character(warlock2) != null and FamiliarRules.saved_error(warlock2.to_dict()).is_empty() and not FamiliarChainRules.profile(custom_form.id).is_empty(), P + "renamed Pact of the Chain and renamed familiar form summon, attack and validate")
	options.erase(renamed_inv)
	DataLoader.monsters.erase(custom_form.id)
	GameManager.current_state = prev_state


# --- 5. Delayed Zombie Creation (CXM-57) -----------------------------------

static func _delayed_zombie(check: Callable) -> void:
	var wight := DataLoader.get_monster("wight")
	var drain: Dictionary = wight.get("actions", [{}])[0]
	check.call(SharedActorAction.action_error(drain).is_empty() and drain.has("on_slay_delayed_undead") and drain.get("on_damage_max_hp_source", {}).has("zero_limit"), P + "Wight Life Drain validates with zero_limit and on_slay_delayed_undead")

	var bad_action := drain.duplicate(true)
	bad_action["on_slay_delayed_undead"] = {"delay_seconds": 0, "monster_id": "zombie", "creature_types": ["humanoid"], "max_controlled": 12}
	check.call(not SharedActorAction.action_error(bad_action).is_empty(), P + "on_slay_delayed_undead refuses non-positive delay_seconds")
	bad_action["on_slay_delayed_undead"] = {"delay_seconds": 86400, "monster_id": "not_a_real_monster", "creature_types": ["humanoid"], "max_controlled": 12}
	check.call(not SharedActorAction.action_error(bad_action).is_empty(), P + "on_slay_delayed_undead refuses unknown monster_id")

	var prev_clock := GameManager.campaign_elapsed_seconds
	GameManager.campaign_elapsed_seconds = 5000

	# Slaying a Humanoid via Life Drain drops max_hp to 0 and schedules 24h Zombie
	var victim := _wizard("s21_drain_victim", 1)
	victim.max_hp = 6
	victim.current_hp = 6
	var wight_inst := {"id": "wight_0", "combat_id": "wight_0", "monster_id": "wight", "name": "Wight"}
	var msgs := SharedActorAction.apply_damage_drain(drain, wight_inst, {victim: 6})
	check.call(victim.max_hp == 0 and CorpseRules.is_dead(victim) and victim.corpse_state.has("delayed_undead") and int(victim.corpse_state.delayed_undead.rise_at_seconds) == 5000 + 86400 and msgs.size() >= 2, P + "Wight Life Drain slays at max_hp 0 and schedules 24h Zombie")

	# Non-humanoid is not eligible
	var construct := _wizard("s21_construct_victim", 1)
	construct.creature_type = "construct"
	construct.max_hp = 6
	construct.current_hp = 6
	SharedActorAction.apply_damage_drain(drain, wight_inst, {construct: 6})
	check.call(CorpseRules.is_dead(construct) and not construct.corpse_state.has("delayed_undead"), P + "non-Humanoid slain by Life Drain does not schedule Zombie")

	# Save/load checkpoint preserves exact timer without restarting it
	var dto := victim.to_dict()
	check.call(CorpseRules.saved_error(dto).is_empty() and CorpseRules.saved_clock_error(dto, 5000).is_empty(), P + "pending delayed_undead passes CorpseRules save validation")
	var bad_dto := dto.duplicate(true)
	bad_dto["corpse_state"]["delayed_undead"]["scheduled_at_seconds"] = 999999
	check.call(not CorpseRules.saved_clock_error(bad_dto, 5000).is_empty(), P + "future delayed_undead schedule fails clock preflight")
	var reloaded := Character.new()
	reloaded.from_dict(dto)
	check.call(int(reloaded.corpse_state.get("delayed_undead", {}).get("rise_at_seconds", 0)) == 5000 + 86400, P + "reload retains exact 24h rise deadline without restarting timer")

	# Before 24h: still pending; at 24h: rises once as Zombie under control
	var early := DelayedUndeadRules.check_due(reloaded, 5000 + 86399)
	check.call(not bool(early.get("risen", true)) and str(early.get("status", "")) == "pending", P + "delayed Zombie stays pending 1 second before deadline")
	var controlled: Array = []
	var risen := DelayedUndeadRules.check_due(reloaded, 5000 + 86400, controlled)
	var duplicate_check := DelayedUndeadRules.check_due(reloaded, 5000 + 90000, controlled)
	check.call(bool(risen.get("risen", false)) and bool(risen.get("controlled", false)) and str(risen.get("monster_id", "")) == "zombie" and controlled.size() == 1, P + "delayed Zombie rises at 24h under controller")
	check.call(not bool(duplicate_check.get("risen", true)) and bool(duplicate_check.get("already_settled", false)) and "transformed_undead" in reloaded.corpse_state.get("recovery_restrictions", []), P + "risen Zombie never duplicates and marks corpse transformed_undead")
	check.call(CorpseRules.saved_error(reloaded.to_dict()).is_empty() and CorpseRules.saved_clock_error(reloaded.to_dict(), 5000 + 86400).is_empty(), P + "risen delayed_undead passes save validation")

	# Control cap (12): 13th rises uncontrolled
	var thirteenth := _wizard("s21_cap_victim", 1)
	thirteenth.max_hp = 5
	thirteenth.current_hp = 5
	SharedActorAction.apply_damage_drain(drain, wight_inst, {thirteenth: 5})
	var full_cap: Array = ["z1", "z2", "z3", "z4", "z5", "z6", "z7", "z8", "z9", "z10", "z11", "z12"]
	var capped := DelayedUndeadRules.check_due(thirteenth, 5000 + 86400, full_cap)
	check.call(bool(capped.get("risen", false)) and not bool(capped.get("controlled", true)) and full_cap.size() == 12, P + "13th delayed Zombie respects the 12-zombie control cap")

	# Cancellations: body destruction, Gentle Repose, revival
	var dusted := _wizard("s21_dust_victim", 1)
	dusted.max_hp = 5
	dusted.current_hp = 5
	SharedActorAction.apply_damage_drain(drain, wight_inst, {dusted: 5})
	dusted.corpse_state["remains"] = "dust"
	var dust_res := DelayedUndeadRules.check_due(dusted, 5000 + 86400)
	check.call(not bool(dust_res.get("risen", true)) and str(dust_res.get("reason", "")) == "remains_destroyed", P + "destroying the body cancels delayed Zombie creation")

	var reposed := _wizard("s21_repose_victim", 1)
	reposed.max_hp = 5
	reposed.current_hp = 5
	SharedActorAction.apply_damage_drain(drain, wight_inst, {reposed: 5})
	CorpseRules.preserve(reposed, 5010)
	var repose_res := DelayedUndeadRules.check_due(reposed, 5000 + 86400)
	check.call(not bool(repose_res.get("risen", true)) and str(repose_res.get("reason", "")) == "protected_from_undeath", P + "Gentle Repose blocks delayed Zombie creation")

	var revived := _wizard("s21_revive_victim", 1)
	revived.max_hp = 5
	revived.current_hp = 5
	SharedActorAction.apply_damage_drain(drain, wight_inst, {revived: 5})
	MaxHpSourceRules.remove(revived, "wight_0:wight_life_drain")
	var rev_res := CorpseRules.revive(revived, 5030)
	check.call(bool(rev_res.get("success", false)) and not revived.corpse_state.has("delayed_undead"), P + "restoring the target to life cancels delayed Zombie creation")

	# Renamed copy (ADR-0018): renamed action & renamed undead monster
	var custom_undead := DataLoader.get_monster("zombie").duplicate(true)
	custom_undead["id"] = "s21_renamed_shambler"
	custom_undead["name"] = "Ash Shambler"
	DataLoader.monsters[custom_undead.id] = custom_undead
	var renamed_action := drain.duplicate(true)
	renamed_action["id"] = "s21_renamed_soul_siphon"
	renamed_action["name"] = "Soul Siphon"
	renamed_action["on_damage_max_hp_source"]["id"] = "s21_siphon_drain"
	renamed_action["on_slay_delayed_undead"]["monster_id"] = custom_undead.id
	renamed_action["on_slay_delayed_undead"]["delay_seconds"] = 3600
	var v2 := _wizard("s21_renamed_drain_victim", 1)
	v2.max_hp = 5
	v2.current_hp = 5
	SharedActorAction.apply_damage_drain(renamed_action, {"id": "s21_dread_lord", "name": "Dread Lord"}, {v2: 5})
	var r2 := DelayedUndeadRules.check_due(v2, 5000 + 3600)
	check.call(bool(r2.get("risen", false)) and str(r2.get("monster_id", "")) == custom_undead.id, P + "renamed slaying action and renamed undead monster rise without ID branches")
	DataLoader.monsters.erase(custom_undead.id)
	GameManager.campaign_elapsed_seconds = prev_clock

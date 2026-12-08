class_name CastLifetimeChecks
extends RefCounted

const FREE := "fixture:lifetime_free"
const FOCUS := "fixture:lifetime_focus"
const PLAIN := "fixture:lifetime_plain"

static func load_fixtures() -> void:
	if not DataLoader.get_spell(FREE).is_empty(): return
	DataLoader._load_json_file("res://data/fixtures/cast_lifetimes/spells.json", "spell")
	DataLoader._load_json_file("res://data/fixtures/cast_lifetimes/classes.json", "class")

static func features() -> Array:
	return DataLoader.get_character_class("fixture:lifetime_profiles").get("features_by_level", {}).get("1", []).duplicate(true)

static func run(check: Callable) -> void:
	load_fixtures()
	check.call(DataLoader.get_load_errors().is_empty(), "S-141 lifetime fixtures load through production validation: %s" % str(DataLoader.get_load_errors()))
	var caster := Batch031Checks._character("lifetime_checks")
	caster.features.append_array(features())
	var before := DataLoader.get_spell(FOCUS).duplicate(true)
	var invocation := Batch085Checks.invocation(FOCUS)
	var focused := AttackProfileRules.apply_cast(caster, invocation)
	check.call(int(focused.duration_seconds) == 18 and focused.concentration and focused.school == "abjuration" and AttackProfileRules.cast_error(caster, focused).is_empty(), "S-141 one invocation combines a shorter duration, concentration and existing school change")
	check.call(focused._cast_profile.ignored == [{"source": "lifetime:rival", "field": "duration_seconds"}, {"source": "lifetime:rival", "field": "concentration"}], "S-141 each lifetime field keeps its first replacement, recording later conflicts")
	var unbound := AttackProfileRules.apply_cast(caster, Batch085Checks.invocation(FREE))
	var plain := AttackProfileRules.apply_cast(caster, Batch085Checks.invocation(PLAIN))
	check.call(int(unbound.duration_seconds) == 120 and not unbound.concentration and not plain.has("_cast_profile") and int(plain.duration_seconds) == 60 and not plain.concentration, "S-141 an extended nonconcentration cast and an unrelated cast retain separate lifetimes")
	check.call(AttackProfileRules.apply_cast(caster, focused) == focused and DataLoader.get_spell(FOCUS) == before, "S-141 lifetime transformations apply once without catalog mutation")
	var extended := SorcererRules.apply_extended_spell(unbound)
	var extended_result := CombatAction.resolve_spell(caster, caster, extended)
	var extended_source := str(extended_result.get("effect_cast", {}).get("source_id", ""))
	check.call(extended_result.get("success", false) and int(caster.spell_effects.get(extended_source, {}).get("remaining_seconds", 0)) == 240 and not caster.spell_effects.get(extended_source, {}).get("concentration", true) and SpellEffects.saved_state_error(caster.to_dict()).is_empty(), "S-141 native Extended Spell captures the already-transformed duration without restoring catalog concentration")
	var carrier := invocation.duplicate(true)
	carrier["effects"] = [{"type": "grant_source_benefits", "benefits": [{"stat": "AC", "amount": 2}]}]
	check.call(not AttackProfileRules.cast_error(caster, AttackProfileRules.apply_cast(caster, carrier)).is_empty(), "S-141 source-benefit carriers refuse lifetime changes before their stricter saved-definition contract can fail after payment")
	caster.features = caster.features.filter(func(f): return str(f.get("source_instance_id", "")) != "lifetime:held")
	check.call(not AttackProfileRules.cast_error(caster, focused).is_empty(), "S-141 removing the selected lifetime owner invalidates a pending cast")
	var base_rule: Dictionary = features()[2]
	for value in [0, -1, 86401, 1.5, "18", true]:
		var bad := base_rule.duplicate(true)
		bad.replace.duration_seconds = value
		check.call(not AttackProfileRules.validate_rule(bad).is_empty(), "S-141 malformed duration %s refuses" % str(value))
	var bad := base_rule.duplicate(true)
	bad.replace.concentration = "false"
	check.call(not AttackProfileRules.validate_rule(bad).is_empty(), "S-141 concentration must be Boolean")
	bad = base_rule.duplicate(true)
	bad.scope = {"kind": "weapon"}
	check.call(not AttackProfileRules.validate_rule(bad).is_empty(), "S-141 weapon profiles cannot change spell lifetimes")
	caster.features.assign([{"id": "native-lifetime", "type": "attack_profile", "source_instance_id": "native-lifetime", "scope": {"kind": "spell", "ids": ["heroism", "magic_missile"]}, "replace": {"duration_seconds": 120}}])
	for id in ["heroism", "magic_missile"]:
		check.call(not AttackProfileRules.cast_error(caster, AttackProfileRules.apply_cast(caster, Batch085Checks.invocation(id))).is_empty(), "S-141 unsupported lifetime host %s refuses explicitly" % id)
	_native_concentration_lifetimes(check)
	_recipient_benefits(check)


# CXM-21: native concentration owners take their lifetime from the actual cast.
static func _native_concentration_lifetimes(check: Callable) -> void:
	var caster := Batch031Checks._character("native_lifetime")
	var tracker := InitiativeTracker.new()
	var cast := SpellCastContext.new()
	cast.caster = caster
	cast.tracker = tracker
	var catalog := DataLoader.get_spell("protection_from_energy").duplicate(true)
	cast.spell = SorcererRules.apply_extended_spell(catalog)
	cast.slot_level_used = 4
	caster.concentrating_on = {"spell_id": "protection_from_energy", "targets": []}
	SpellEncounterLifecycle.capture_concentration_lifetime(cast)
	# Shared (managed) spells keep the doubled lifetime on their own effect record.
	check.call(int(cast.spell.get("duration_seconds", 0)) == 7200 and int(caster.concentrating_on.get("cast_level", 0)) == 4 and DataLoader.get_spell("protection_from_energy") == catalog, "CXM-21 Extended Protection from Energy captures 2 hours and the paid level-4 slot without touching the catalog")
	cast.spell = DataLoader.get_spell("antilife_shell").duplicate(true)
	cast.slot_level_used = 5
	caster.concentrating_on = {"spell_id": "antilife_shell", "targets": []}
	SpellEncounterLifecycle.capture_concentration_lifetime(cast)
	check.call(SpellEncounterLifecycle.captured_rounds(caster, "antilife_shell", 10) == 600 and SpellEncounterLifecycle.captured_rounds(caster, "spirit_guardians", 100) == 100, "CXM-21 Antilife Shell's zone reads its captured 1-hour lifetime; a different spell keeps its fallback")
	cast.spell = DataLoader.get_spell("bless").duplicate(true)
	cast.slot_level_used = 2
	caster.concentrating_on = {"spell_id": "bless", "targets": []}
	SpellEncounterLifecycle.capture_concentration_lifetime(cast)
	check.call(not caster.concentrating_on.has("duration_rounds_remaining") and int(caster.concentrating_on.get("cast_level", 0)) == 2, "CXM-21 managed spell records keep their own timer but still record the paid level")
	# A native (non-shared) 1-minute concentration spell record.
	cast.spell = DataLoader.get_spell("resilient_sphere").duplicate(true)
	cast.spell.erase("execution")
	cast.slot_level_used = 4
	caster.concentrating_on = {"spell_id": "resilient_sphere", "targets": []}
	tracker.current_round = 1
	SpellEncounterLifecycle.capture_concentration_lifetime(cast)
	SpellEncounterLifecycle._tick_concentration_duration(cast, caster)
	var same_round_kept := int(caster.concentrating_on.get("duration_rounds_remaining", 0)) == 10
	for round_number in range(2, 11):
		tracker.current_round = round_number
		SpellEncounterLifecycle._tick_concentration_duration(cast, caster)
	var held_through_round_10 := not caster.concentrating_on.is_empty()
	tracker.current_round = 11
	SpellEncounterLifecycle._tick_concentration_duration(cast, caster)
	check.call(same_round_kept and held_through_round_10 and caster.concentrating_on.is_empty(), "CXM-21 one generic tick ends a 1-minute native concentration at the caster's turn ten rounds later, not on the cast round")

	# CXM-21: Native concentration spells (Extended Spell and renamed copies) capture
	# seconds/rounds/level, age on the campaign clock, survive save/reload, and reject forged saves.
	var shell := DataLoader.get_spell("antilife_shell").duplicate(true)
	cast.spell = SorcererRules.apply_extended_spell(shell)
	cast.slot_level_used = 5
	caster.concentrating_on = {"spell_id": "antilife_shell", "targets": [], "extended_spell": true}
	tracker.current_round = 1
	SpellEncounterLifecycle.capture_concentration_lifetime(cast)
	check.call(int(caster.concentrating_on.get("remaining_seconds", 0)) == 7200 and int(caster.concentrating_on.get("duration_rounds_remaining", 0)) == 1200 and int(caster.concentrating_on.get("cast_level", 0)) == 5, "CXM-21 Extended Antilife Shell captures 7200s, 1200 rounds, and paid slot level 5")

	# Renamed native concentration spell proves ADR-0018 data-driven behavior (no spell-ID branches).
	var renamed := DataLoader.get_spell("antilife_shell").duplicate(true)
	renamed["id"] = "fixture:cxm21_renamed_native"
	renamed["name"] = "Renamed Native Concentration"
	renamed["level"] = 4
	renamed["duration_seconds"] = 60
	DataLoader.spells[renamed["id"]] = renamed
	cast.spell = renamed.duplicate(true)
	cast.slot_level_used = 4
	caster.concentrating_on = {"spell_id": renamed["id"], "targets": [], "save_dc": 15}
	SpellEncounterLifecycle.capture_concentration_lifetime(cast)
	SpellEffects.advance_time([caster], 24)
	check.call(int(caster.concentrating_on.get("remaining_seconds", 0)) == 36 and int(caster.concentrating_on.get("duration_rounds_remaining", 0)) == 6, "CXM-21 campaign-clock aging decrements native concentration seconds and rounds in sync")
	var saved_dto := caster.to_dict()
	var saved_conc: Dictionary = saved_dto.get("spell_concentration", {})
	check.call(SpellEffects.saved_state_error(saved_dto).is_empty() and str(saved_conc.get("spell_id", "")) == renamed["id"] and int(saved_conc.get("remaining_seconds", 0)) == 36 and int(saved_conc.get("cast_level", 0)) == 4 and not saved_conc.has("targets"), "CXM-21 native concentration serializes plain lifetime/level without targets and passes save validation")
	var restored := Character.new()
	restored.from_dict(saved_dto)
	check.call(str(restored.concentrating_on.get("spell_id", "")) == renamed["id"] and int(restored.concentrating_on.get("remaining_seconds", 0)) == 36 and int(restored.concentrating_on.get("duration_rounds_remaining", 0)) == 6 and int(restored.concentrating_on.get("cast_level", 0)) == 4, "CXM-21 native concentration restores exact remaining seconds, rounds, and paid level")
	SpellEffects.advance_time([restored], 36)
	check.call(restored.concentrating_on.is_empty(), "CXM-21 restored native concentration expires on the campaign clock when its remaining time elapses")

	# Forged/stripped native concentration records refuse preflight; legacy empty records remain valid.
	var forged_missing := saved_dto.duplicate(true)
	forged_missing["spell_concentration"].erase("remaining_seconds")
	var forged_over := saved_dto.duplicate(true)
	forged_over["spell_concentration"]["remaining_seconds"] = 9999
	var forged_rounds := saved_dto.duplicate(true)
	forged_rounds["spell_concentration"]["duration_rounds_remaining"] = 99
	var forged_level := saved_dto.duplicate(true)
	forged_level["spell_concentration"]["cast_level"] = 1
	var forged_transient := saved_dto.duplicate(true)
	forged_transient["spell_concentration"]["ready_token"] = "stale"
	var legacy_empty := saved_dto.duplicate(true)
	legacy_empty.erase("spell_concentration")
	check.call(
		not SpellEffects.saved_state_error(forged_missing).is_empty()
		and not SpellEffects.saved_state_error(forged_over).is_empty()
		and not SpellEffects.saved_state_error(forged_rounds).is_empty()
		and not SpellEffects.saved_state_error(forged_level).is_empty()
		and not SpellEffects.saved_state_error(forged_transient).is_empty()
		and SpellEffects.saved_state_error(legacy_empty).is_empty(),
		"CXM-21 save validation rejects stripped/forged native concentration and preserves legacy saves"
	)

	# Incapacitated caster loses unmanaged native concentration on reconcile.
	caster.add_condition("stunned", 1)
	SpellEffects.reconcile([caster], [caster])
	check.call(caster.concentrating_on.is_empty(), "CXM-21 Incapacitated caster loses unmanaged native concentration on reconcile")
	caster.remove_condition("stunned")
	DataLoader.spells.erase(renamed["id"])


static func _recipient_benefits(check: Callable) -> void:
	var caster := Batch031Checks._character("benefit_caster")
	var ally := Batch031Checks._character("benefit_ally")
	var ally_base_ac := ally.get_ac()
	var ally_base_speed := ally.get_speed()
	var ally_spell := {
		"id": "fixture:ally_benefit", "name": "Ally Benefit", "level": 1, "range": 6,
		"target": "single_ally", "casting_time": "action", "duration_seconds": 3600,
		"concentration": false, "execution": "shared",
		"effects": [{"type": "grant_source_benefits", "benefits": [{"stat": "AC", "amount": 2, "upcast_amount": 1, "base_slot_level": 1}, {"stat": "speed", "amount": 2}]}]
	}
	check.call(SharedSpell.content_error(ally_spell).is_empty(), "CXM-20 nonself grant_source_benefits with upcast scaling validates")
	DataLoader.spells["fixture:ally_benefit"] = ally_spell
	var result := CombatAction.resolve_spell(caster, ally, ally_spell, false, {}, [], 3)
	var source_id := str(result.get("effect_cast", {}).get("source_id", ""))
	var queried := SourceBenefitRules.query(ally)
	check.call(result.get("success", false) and ally.get_ac() == ally_base_ac + 4 and ally.get_speed() == ally_base_speed + 2 and queried.size() == 1 and queried[0].owner_id == caster.character_id and queried[0].recipient_id == ally.character_id, "CXM-20 nonself grant_source_benefits applies upcast AC and speed to ally with exact owner/recipient")
	var ally_dto := ally.to_dict()
	check.call(SourceBenefitRules.saved_cast_error(ally_dto).is_empty(), "CXM-20 nonself grant_source_benefits passes checkpoint validation")
	var forged_dto := ally_dto.duplicate(true)
	forged_dto.spell_effects[source_id].source_benefits[0].amount = 9
	check.call(not SourceBenefitRules.saved_cast_error(forged_dto).is_empty(), "CXM-20 forged nonself source benefits fail checkpoint validation")
	DataLoader.spells.erase("fixture:ally_benefit")

	var aid_rule := {"id": "fixture:aid_upcast", "kind": "increase", "amount": 5, "upcast_amount": 5, "base_slot_level": 2, "raise_current": true, "combine": "highest"}
	check.call(MaxHpSourceRules.validate_rule(aid_rule).is_empty(), "CXM-20 upcast max_hp_source rule validates")
	var hp_before := ally.max_hp
	var cur_before := ally.current_hp
	var aid_cast := {"source_id": "spell:%s:99" % caster.character_id, "caster_id": caster.character_id, "spell_id": "aid", "remaining_seconds": 28800, "concentration": false, "conditions": []}
	var aid_receipt := MaxHpSourceRules.grant_from_cast(ally, aid_cast, aid_rule, 3)
	check.call(aid_receipt.get("applied", false) and ally.max_hp == hp_before + 10 and ally.current_hp == cur_before + 10, "CXM-20 slot-3 Aid-style max_hp_source grants +10 max and current HP")
	MaxHpSourceRules.remove(ally, aid_cast.source_id)
	check.call(ally.max_hp == hp_before, "CXM-20 removing upcast max_hp_source reverts only its own delta")

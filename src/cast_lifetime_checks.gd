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
	check.call(int(caster.concentrating_on.get("duration_rounds_remaining", 0)) == 1200 and int(caster.concentrating_on.get("cast_level", 0)) == 4 and DataLoader.get_spell("protection_from_energy") == catalog, "CXM-21 Extended Protection from Energy captures 2 hours and the paid level-4 slot without touching the catalog")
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
	cast.spell = DataLoader.get_spell("resilient_sphere").duplicate(true)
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

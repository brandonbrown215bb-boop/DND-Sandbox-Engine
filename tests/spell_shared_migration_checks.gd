## ADR-0018 checks for Move #5a: AVAILABLE_SLICES retirement & generic spell hooks.
class_name SpellSharedMigrationChecks
extends RefCounted

static func run(check: Callable) -> void:
	# 1. No execution="shared" or room_effect/illusion/message_exchange spell remains in AVAILABLE_SLICES.
	var duplicated_shared: Array[String] = []
	for slice_id in SpellSupport.AVAILABLE_SLICES:
		var def := DataLoader.get_spell(str(slice_id))
		if def.is_empty():
			continue
		if SharedSpell.uses(def) or def.has("room_effect") or def.has("illusion") or def.has("message_exchange") or SavedSummonRules.is_saved_summon(def):
			duplicated_shared.append(str(slice_id))
	check.call(duplicated_shared.is_empty(), "AVAILABLE_SLICES contains zero shared/room_effect/illusion/message_exchange duplicates (found: %s)" % str(duplicated_shared))

	# 2. All 9 newly converted core spells are valid shared spells and absent from AVAILABLE_SLICES.
	var converted_core := [
		"spare_the_dying", "false_life", "death_ward", "sanctuary",
		"magic_weapon", "invisibility", "revivify", "gentle_repose", "power_word_heal",
	]
	for spell_id in converted_core:
		var spell := DataLoader.get_spell(spell_id)
		var err := SharedSpell.content_error(spell)
		check.call(SharedSpell.uses(spell) and err.is_empty() and spell_id not in SpellSupport.AVAILABLE_SLICES,
			"Converted core spell '%s' uses shared execution with no contract errors and is retired from AVAILABLE_SLICES (err='%s')" % [spell_id, err])

	# 3. Declarative combat_castable: false blocks combat casting for a renamed/custom ID.
	var prev_state := GameManager.current_state
	GameManager.current_state = GameManager.GameState.COMBAT
	var custom_exploration_only := {
		"id": "sandbox:custom_out_of_combat",
		"name": "Custom Ritual",
		"execution": "shared",
		"level": 1,
		"range": 1,
		"target": "self",
		"casting_time": "action",
		"combat_castable": false,
		"combat_unavailable_reason": "Custom Ritual requires calm exploration.",
		"effects": [{"type": "temporary_hp", "value": "5"}],
	}
	var avail_combat := SpellSupport.availability(custom_exploration_only)
	check.call(not avail_combat.get("available", true) and avail_combat.get("reason", "") == "Custom Ritual requires calm exploration.",
		"Renamed/custom spell with combat_castable=false is blocked in combat with its authored reason")
	GameManager.current_state = GameManager.GameState.DUNGEON
	var avail_explore := SpellSupport.availability(custom_exploration_only)
	check.call(avail_explore.get("available", false), "Renamed/custom spell with combat_castable=false is available while exploring")
	GameManager.current_state = prev_state

	# Set up reusable characters for custom-ID resolution tests.
	var caster := Character.new()
	caster.character_id = "mig_caster"
	caster.character_name = "Migration Cleric"
	caster.class_id = "cleric"
	caster.level = 5
	caster.ability_scores.wisdom = 16
	caster.max_hp = 30
	caster.current_hp = 30
	caster.is_alive = true

	var ally := Character.new()
	ally.character_id = "mig_ally"
	ally.character_name = "Migration Ally"
	ally.class_id = "fighter"
	ally.level = 5
	ally.max_hp = 40
	ally.current_hp = 0
	ally.is_alive = false
	ally.is_stable = false
	ally.death_save_failures = 0

	# 4. Renamed/custom stabilize spell + allows_downed_target.
	var custom_stabilize := {
		"id": "sandbox:custom_stabilize",
		"name": "Custom Stabilize",
		"execution": "shared",
		"level": 0,
		"range": 3,
		"target": "single",
		"casting_time": "action",
		"allows_downed_target": true,
		"target_must_have_zero_hp": true,
		"effects": [{"type": "stabilize"}],
	}
	check.call(SharedSpell.content_error(custom_stabilize).is_empty(), "Custom stabilize spell passes SharedSpell validation")
	check.call(SpellCastTargeting.can_target_downed(ally, custom_stabilize), "Custom stabilize spell can target downed ally via allows_downed_target")
	var stab_res := SpellResolver.resolve(caster, ally, custom_stabilize)
	check.call(stab_res.get("success", false) and stab_res.get("stable", false) and ally.is_stable,
		"Custom stabilize spell stabilizes a 0-HP ally without any spell-ID branch")

	# 5. Renamed/custom full_heal spell restores full HP and removes listed conditions.
	ally.current_hp = 5
	ally.is_alive = true
	ally.add_condition("frightened", 5)
	ally.add_condition("poisoned", 5)
	var custom_full_heal := {
		"id": "sandbox:custom_full_heal",
		"name": "Custom Full Heal",
		"execution": "shared",
		"level": 9,
		"range": 12,
		"target": "single",
		"casting_time": "action",
		"allows_downed_target": true,
		"effects": [{"type": "full_heal", "remove_conditions": ["frightened", "poisoned"], "allow_stand_reaction": true}],
	}
	var heal_res := SpellResolver.resolve(caster, ally, custom_full_heal)
	check.call(heal_res.get("success", false) and ally.current_hp == ally.max_hp and not ally.has_condition("frightened") and not ally.has_condition("poisoned"),
		"Custom full_heal spell restores full HP and clears authored conditions without any spell-ID branch")

	# 6. Renamed/custom grant_ward spells (death_ward, sanctuary, heroism).
	var custom_death_ward := {
		"id": "sandbox:custom_death_ward",
		"name": "Custom Death Ward",
		"execution": "shared",
		"level": 4,
		"range": 1,
		"target": "single",
		"casting_time": "action",
		"duration_seconds": 28800,
		"effects": [{"type": "grant_ward", "ward": "death_ward"}],
	}
	var dw_res := SpellResolver.resolve(caster, ally, custom_death_ward)
	check.call(dw_res.get("success", false) and SpellEffects.has_spell(ally, "death_ward"),
		"Custom death_ward spell grants source-owned ward without any spell-ID branch")

	var custom_heroism := {
		"id": "sandbox:custom_heroism",
		"name": "Custom Heroism",
		"execution": "shared",
		"level": 1,
		"range": 1,
		"target": "single_ally",
		"casting_time": "action",
		"concentration": true,
		"duration_seconds": 60,
		"effects": [{"type": "grant_ward", "ward": "heroism"}],
	}
	var hero_res := SpellResolver.resolve(caster, ally, custom_heroism)
	check.call(hero_res.get("success", false) and int(hero_res.get("temporary_hp_per_turn", 0)) == 3,
		"Custom heroism spell grants ward and computes temporary_hp_per_turn without any spell-ID branch")

	# 7. Renamed/custom invisibility spell (grant_condition: invisible + requires_living_target).
	var custom_invis := {
		"id": "sandbox:custom_invis",
		"name": "Custom Cloak",
		"execution": "shared",
		"level": 2,
		"range": 1,
		"target": "single",
		"casting_time": "action",
		"concentration": true,
		"duration_seconds": 3600,
		"preserves_caster_invisibility": true,
		"requires_living_target": true,
		"effects": [{"type": "grant_condition", "condition": "invisible"}],
	}
	var invis_res := SpellResolver.resolve(caster, ally, custom_invis)
	check.call(invis_res.get("success", false) and CombatAction.has_condition(ally, "invisible"),
		"Custom invisibility spell grants invisible condition via shared execution")

	# 8. Renamed/custom corpse_action spells (preserve + revive).
	var dead_ally := Character.new()
	dead_ally.character_id = "mig_dead"
	dead_ally.character_name = "Fallen Ally"
	dead_ally.class_id = "fighter"
	dead_ally.level = 5
	dead_ally.max_hp = 30
	dead_ally.current_hp = 0
	dead_ally.is_alive = false
	dead_ally.death_save_failures = 3
	CorpseRules.mark_dead(dead_ally, "combat", "intact")

	var custom_preserve := {
		"id": "sandbox:custom_preserve",
		"name": "Custom Preserve",
		"execution": "shared",
		"level": 2,
		"range": 1,
		"target": "single",
		"casting_time": "action",
		"corpse_action": "preserve",
		"duration_seconds": 864000,
		"effects": [{"type": "corpse_action", "action": "preserve"}],
	}
	var pres_res := SpellResolver.resolve(caster, dead_ally, custom_preserve)
	check.call(pres_res.get("success", false), "Custom corpse_action=preserve spell succeeds without any spell-ID branch")

	var custom_revive := {
		"id": "sandbox:custom_revive",
		"name": "Custom Revive",
		"execution": "shared",
		"level": 3,
		"range": 1,
		"target": "single",
		"casting_time": "action",
		"corpse_action": "revive",
		"effects": [{"type": "corpse_action", "action": "revive"}],
	}
	var rev_res := SpellResolver.resolve(caster, dead_ally, custom_revive)
	check.call(rev_res.get("success", false) and dead_ally.is_alive and dead_ally.current_hp == 1,
		"Custom corpse_action=revive spell revives dead ally at 1 HP without any spell-ID branch")

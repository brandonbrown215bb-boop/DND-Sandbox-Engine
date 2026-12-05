## Step 39 checks: CXM-12 (on_damage_repeat_save), CXM-16 (DamageLinkRules copy / Warding Bond),
## and CXM-17 (DamageResponseRules origin counter_heal / Vampiric Touch), including ADR-0018 renamed fixtures.
class_name Step39Checks
extends RefCounted

const P := "Step 39: "


static func run(_assert: Callable) -> void:
	_cxm12_damage_repeat_save(_assert)
	_cxm16_warding_bond_copy(_assert)
	_cxm17_vampiric_touch_heal(_assert)
	print("STEP39_CHECKS_COMPLETE")


static func _actor(id: String, class_id: String = "fighter", level: int = 5, hp: int = 60) -> Character:
	var scores := AbilityScores.new()
	scores.from_dict({"STR": 16, "DEX": 14, "CON": 14, "INT": 16, "WIS": 16, "CHA": 12})
	var c := Character.new()
	c.initialize(id, "human", class_id, scores)
	c.character_id = id
	while c.level < level:
		c.level_up()
	c.max_hp = hp
	c.current_hp = hp
	c.is_alive = true
	c.willingness = "willing"
	return c


static func _monster(id: String, hp: int = 200) -> Dictionary:
	return {
		"id": id,
		"name": id,
		"current_hp": hp,
		"max_hp": hp,
		"temp_hp": 0,
		"armor_class": -100,
		"is_alive": true,
		"conditions": {},
		"condition_sources": {},
		"spell_effects": {},
		"saving_throw_bonuses": {},
		"damage_resistances": [],
		"damage_immunities": [],
		"damage_vulnerabilities": [],
		"hex_position": Vector2i(1, 0),
	}


static func _wear_ring(c: Character, item_id: String = "platinum_ring_50gp") -> void:
	c.inventory.add_item(item_id)
	c.inventory.equip(Inventory.Slot.RING_1, item_id)


static func _clear_effects(target) -> void:
	for source in SpellEffects.records(target).keys().duplicate():
		SpellEffects.remove(target, str(source), "test_cleanup")


static func _cxm12_damage_repeat_save(check: Callable) -> void:
	SpellEffects.clear_damage_repeat_save_history()
	check.call(SpellEffects.on_damage_repeat_save_error({"ability": "WIS", "advantage": true, "prevent_self_end_prone": true}).is_empty(), P + "CXM-12 valid on_damage_repeat_save passes validation")
	check.call(not SpellEffects.on_damage_repeat_save_error({}).is_empty(), P + "CXM-12 empty on_damage_repeat_save is rejected")
	check.call(not SpellEffects.on_damage_repeat_save_error({"ability": "LUCK"}).is_empty(), P + "CXM-12 unknown ability is rejected")
	check.call(not SpellEffects.on_damage_repeat_save_error({"ability": "WIS", "unknown_field": true}).is_empty(), P + "CXM-12 unsupported field is rejected")

	# Neutral renamed fixture (ADR-0018: no spell ID branch).
	var fixture_id := "fixture:step39_giggle_hex"
	var fixture := {
		"id": fixture_id,
		"name": "Giggle Hex",
		"level": 1,
		"school": "enchantment",
		"casting_time": "action",
		"range": 6,
		"target": "single",
		"attack_type": "none",
		"save": "WIS",
		"duration": "Concentration, up to 1 minute",
		"duration_seconds": 60,
		"concentration": true,
		"repeat_save": "WIS",
		"on_damage_repeat_save": {"ability": "WIS", "advantage": true, "prevent_self_end_prone": true},
		"effects": [
			{"type": "grant_condition", "condition": "prone", "on_failed_save": true, "remains_after_end": true},
			{"type": "grant_condition", "condition": "incapacitated", "on_failed_save": true},
		],
		"execution": "shared",
	}
	DataLoader.spells[fixture_id] = fixture

	var caster := _actor("s39_c12_caster", "wizard", 5)
	var victim := _monster("s39_c12_victim", 100)
	victim["saving_throw_bonuses"] = {"WIS": -100}

	var cast := SpellEffects.begin_cast(caster, fixture)
	var source_id := str(cast["source_id"])
	SpellEffects.grant(victim, cast, "prone")
	SpellEffects.grant(victim, cast, "incapacitated")
	SpellEffects.records(victim)[source_id]["remains_after_end"] = ["prone"]
	# Sibling Prone source to verify success removes only this source.
	CombatAction.apply_condition(victim, "prone", 10, "sibling:trip")

	check.call(SpellEffects.prevents_self_end_prone(victim), P + "CXM-12 active prevent_self_end_prone blocks self-ending Prone")
	check.call(SpellEffects.repeat_save_due(victim, source_id, "target_turn_end"), P + "CXM-12 independent turn-end repeat save schedule is active")

	# Zero settled damage does not trigger a save.
	SpellEffects.publish_event(victim, {"type": "damage", "resolved": 0, "damage_occurrence_id": 93900})
	check.call(SpellEffects.last_damage_repeat_saves.is_empty(), P + "CXM-12 zero settled damage triggers no repeat save")

	# First qualifying damage occurrence fails save -> source stays active, Advantage was used.
	SpellEffects.publish_event(victim, {"type": "damage", "resolved": 5, "damage_type": "fire", "damage_occurrence_id": 93901})
	var saves := SpellEffects.last_damage_repeat_saves.duplicate(true)
	check.call(saves.size() == 1 and bool(saves[0].get("advantage", false)) and str(saves[0].get("ability", "")) == "WIS" and not bool(saves[0].get("saved", true)) and SpellEffects.records(victim).has(source_id), P + "CXM-12 qualifying damage triggers one WIS save with Advantage; failure retains source")
	check.call(SpellEffects.repeat_save_due(victim, source_id, "target_turn_end"), P + "CXM-12 failed damage save preserves independent turn-end save")

	# Duplicate publish for the SAME occurrence_id must not reroll or fire a second save.
	SpellEffects.publish_event(victim, {"type": "damage", "resolved": 5, "damage_type": "fire", "damage_occurrence_id": 93901})
	check.call(SpellEffects.last_damage_repeat_saves.is_empty(), P + "CXM-12 duplicate event for same damage occurrence never triggers a second save")

	# Real CombatAction.resolve_damage packet with passing WIS save ends ONLY this source and preserves sibling Prone.
	victim["saving_throw_bonuses"] = {"WIS": 100}
	CombatAction.resolve_damage(victim, 4, "slashing", {}, false, false, caster, 93902)
	var pass_saves := SpellEffects.last_damage_repeat_saves.duplicate(true)
	check.call(pass_saves.size() == 1 and bool(pass_saves[0].get("saved", false)) and bool(pass_saves[0].get("ended", false)), P + "CXM-12 real settled damage packet triggers passing Advantage save and ends source")
	check.call(not SpellEffects.records(victim).has(source_id) and not CombatAction.has_condition(victim, "incapacitated") and CombatAction.has_condition(victim, "prone") and SpellEffects.has_grant(victim, "sibling:trip", "prone"), P + "CXM-12 success removes only this source; sibling Prone remains")
	check.call(not SpellEffects.prevents_self_end_prone(victim), P + "CXM-12 ending source clears self-end-Prone block")

	DataLoader.spells.erase(fixture_id)
	SpellEffects.clear_damage_repeat_save_history()


static func _cxm16_warding_bond_copy(check: Callable) -> void:
	var wb := DataLoader.get_spell("warding_bond")
	check.call(SharedSpell.uses(wb) and SharedSpell.content_error(wb).is_empty(), P + "CXM-16 warding_bond loads as valid shared spell (%s)" % SharedSpell.content_error(wb))
	check.call(DamageLinkRules.link_error({"operation": "copy", "share_percent": 100, "max_range_feet": 60, "require_worn_item_id": "platinum_ring_50gp", "end_on_caster_zero_hp": true, "end_on_recast": true, "max_depth": 1}).is_empty(), P + "CXM-16 copy policy validates cleanly")
	check.call(not DamageLinkRules.link_error({"operation": "copy", "measure": "invalid"}).is_empty(), P + "CXM-16 copy policy rejects unknown measure")
	check.call(not DamageLinkRules.link_error({"operation": "copy", "max_depth": 0}).is_empty(), P + "CXM-16 copy policy rejects max_depth 0")

	var cleric := _actor("s39_c16_cleric", "cleric", 5, 50)
	var fighter := _actor("s39_c16_fighter", "fighter", 5, 50)
	var ally2 := _actor("s39_c16_ally2", "fighter", 5, 50)
	var foe := _actor("s39_c16_foe", "fighter", 5, 50)
	PartyManager.characters[cleric.character_id] = cleric
	PartyManager.characters[fighter.character_id] = fighter
	PartyManager.characters[ally2.character_id] = ally2

	var wb_policy: Dictionary = wb["effects"][0]["policy"]
	# Worn rings required on BOTH caster and target.
	var cast_no_rings := SpellEffects.begin_cast(cleric, wb)
	check.call(not DamageLinkRules.grant(fighter, cast_no_rings, wb_policy), P + "CXM-16 Warding Bond refuses grant without worn platinum rings")
	_wear_ring(cleric)
	check.call(not DamageLinkRules.grant(fighter, cast_no_rings, wb_policy), P + "CXM-16 Warding Bond refuses grant when target lacks worn ring")
	_wear_ring(fighter)
	_wear_ring(ally2)
	var cast_ok := SpellEffects.begin_cast(cleric, wb)
	var wb_source := str(cast_ok["source_id"])
	check.call(DamageLinkRules.grant(fighter, cast_ok, wb_policy) and SpellEffects.records(fighter).has(wb_source), P + "CXM-16 Warding Bond grants copy link when both wear rings")

	# Resistance on target + independent resistance on caster; target damage is NOT reduced again.
	fighter.feature_uses["damage_resistances"] = ["fire"]
	cleric.feature_uses["damage_resistances"] = ["fire"]
	var r_fire := CombatAction.resolve_damage(fighter, 10, "fire", {"players": [cleric, fighter], "link_distance_feet": 15}, false, false, foe, 93910, [], 10)
	check.call(fighter.current_hp == 45 and cleric.current_hp == 48 and int(r_fire.get("resolved", 0)) == 5 and int(r_fire.get("damage_link", {}).get("amount_copied", -1)) == 5 and r_fire.get("recipient_receipts", []).size() == 2, P + "CXM-16 target takes resisted 5 without splitting; caster copies 5 and applies own fire resistance (2)")

	# Target immunity -> 0 settled -> 0 copied.
	fighter.feature_uses["damage_immunities"] = ["poison"]
	var cleric_hp_before := cleric.current_hp
	var r_imm := CombatAction.resolve_damage(fighter, 12, "poison", {"players": [cleric, fighter], "link_distance_feet": 15}, false, false, foe, 93911, [], 12)
	check.call(fighter.current_hp == 45 and cleric.current_hp == cleric_hp_before and int(r_imm.get("damage_link", {}).get("amount_copied", -1)) == 0, P + "CXM-16 immune target copies 0 damage to caster")

	# Target Temp HP absorbs damage -> resolved is still 7 -> caster takes 7 and settles own HP/Concentration.
	fighter.temp_hp = 10
	cleric.current_hp = 40
	var r_temp := CombatAction.resolve_damage(fighter, 7, "cold", {"players": [cleric, fighter], "link_distance_feet": 20}, false, false, foe, 93912, [], 7)
	var settlements := DamageLinkRules.recipient_settlements(fighter, {"damage_components": [{"receipt": r_temp}]})
	check.call(fighter.temp_hp == 3 and fighter.current_hp == 45 and cleric.current_hp == 33 and settlements.size() == 2, P + "CXM-16 TempHP-absorbed resolved damage copies once to caster and emits independent recipient settlements")
	fighter.temp_hp = 0

	# Range > 60 ft ends link and stops copying.
	cleric_hp_before = cleric.current_hp
	CombatAction.resolve_damage(fighter, 6, "cold", {"players": [cleric, fighter], "link_distance_feet": 65}, false, false, foe, 93913, [], 6)
	check.call(not SpellEffects.records(fighter).has(wb_source) and cleric.current_hp == cleric_hp_before and fighter.current_hp == 39, P + "CXM-16 exceeding 60 ft ends Warding Bond and prevents copy")

	# Recast on another ally ends prior link.
	var cast_re1 := SpellEffects.begin_cast(cleric, wb)
	var src_re1 := str(cast_re1["source_id"])
	DamageLinkRules.grant(fighter, cast_re1, wb_policy)
	var cast_re2 := SpellEffects.begin_cast(cleric, wb)
	var src_re2 := str(cast_re2["source_id"])
	DamageLinkRules.grant(ally2, cast_re2, wb_policy)
	check.call(not SpellEffects.records(fighter).has(src_re1) and SpellEffects.records(ally2).has(src_re2), P + "CXM-16 recasting Warding Bond ends prior link")

	# Caster drops to 0 HP from copied damage -> link ends immediately.
	cleric.current_hp = 4
	CombatAction.resolve_damage(ally2, 6, "cold", {"players": [cleric, ally2], "link_distance_feet": 10}, false, false, foe, 93914, [], 6)
	check.call(cleric.current_hp == 0 and not SpellEffects.records(ally2).has(src_re2), P + "CXM-16 caster dropping to 0 HP ends Warding Bond")

	# Removing worn ring ends link and stops copying.
	cleric.current_hp = 40
	cleric.is_alive = true
	var cast_ring := SpellEffects.begin_cast(cleric, wb)
	var src_ring := str(cast_ring["source_id"])
	DamageLinkRules.grant(fighter, cast_ring, wb_policy)
	fighter.inventory.unequip(Inventory.Slot.RING_1)
	cleric_hp_before = cleric.current_hp
	CombatAction.resolve_damage(fighter, 5, "cold", {"players": [cleric, fighter], "link_distance_feet": 10}, false, false, foe, 93915, [], 5)
	check.call(not SpellEffects.records(fighter).has(src_ring) and cleric.current_hp == cleric_hp_before, P + "CXM-16 unequipping worn ring ends Warding Bond without copying")
	_wear_ring(fighter)

	# Reciprocal two-source copy cannot infinite-loop (bounded by causal depth).
	cleric.current_hp = 50
	fighter.current_hp = 50
	var no_recast_policy := wb_policy.duplicate(true)
	no_recast_policy["end_on_recast"] = false
	var cast_ab := SpellEffects.begin_cast(cleric, wb)
	var cast_ba := SpellEffects.begin_cast(fighter, wb)
	DamageLinkRules.grant(fighter, cast_ab, no_recast_policy)
	DamageLinkRules.grant(cleric, cast_ba, no_recast_policy)
	var r_loop := CombatAction.resolve_damage(fighter, 8, "cold", {"players": [cleric, fighter], "link_distance_feet": 10}, false, false, foe, 93916, [], 8)
	var linked_rec: Dictionary = r_loop.get("recipient_receipts", [{}, {}])[1]
	check.call(fighter.current_hp == 42 and cleric.current_hp == 42 and bool(linked_rec.get("damage_link", {}).get("limited", false)), P + "CXM-16 reciprocal two-source copy terminates cleanly at causal depth limit with no infinite loop")
	_clear_effects(fighter)
	_clear_effects(cleric)

	# Neutral renamed fixture (ADR-0018: no warding_bond ID branch) with 50% hp_loss copy.
	var fx_id := "fixture:step39_blood_echo"
	var fx := {
		"id": fx_id,
		"name": "Blood Echo",
		"level": 2,
		"school": "necromancy",
		"casting_time": "action",
		"range": 1,
		"target": "single",
		"attack_type": "none",
		"duration": "1 minute",
		"duration_seconds": 60,
		"concentration": false,
		"execution": "shared",
		"effects": [{"type": "grant_damage_link", "policy": {"operation": "copy", "share_percent": 50, "rounding": "floor", "measure": "hp_loss", "max_depth": 1}}],
	}
	DataLoader.spells[fx_id] = fx
	check.call(SharedSpell.content_error(fx).is_empty(), P + "CXM-16 neutral renamed copy fixture validates without ID branch")
	cleric.current_hp = 50
	fighter.current_hp = 50
	fighter.temp_hp = 5
	var fx_cast := SpellEffects.begin_cast(cleric, fx)
	DamageLinkRules.grant(fighter, fx_cast, fx["effects"][0]["policy"])
	CombatAction.resolve_damage(fighter, 10, "cold", {"players": [cleric, fighter]}, false, false, foe, 93917, [], 10)
	# Fighter loses 5 TempHP + 5 HP (hp_loss == 5); 50% floor of 5 == 2 copied to cleric.
	check.call(fighter.temp_hp == 0 and fighter.current_hp == 45 and cleric.current_hp == 48, P + "CXM-16 neutral renamed copy fixture copies floor(50% of hp_loss) without reducing target")
	_clear_effects(fighter)
	DataLoader.spells.erase(fx_id)
	PartyManager.characters.erase(cleric.character_id)
	PartyManager.characters.erase(fighter.character_id)
	PartyManager.characters.erase(ally2.character_id)


static func _cxm17_vampiric_touch_heal(check: Callable) -> void:
	check.call(DamageResponseRules.policy_error({"kind": "counter_heal", "trigger_side": "origin", "damage_type": "necrotic", "stage": "settled", "measure": "resolved", "numerator": 1, "denominator": 2, "rounding": "floor", "recipient": "self", "feedback": "once_per_source_per_root", "max_depth": 1}).is_empty(), P + "CXM-17 origin counter_heal policy validates cleanly")
	check.call(not DamageResponseRules.policy_error({"kind": "counter_damage", "trigger_side": "origin", "damage_type": "necrotic", "response_type": "necrotic", "stage": "settled", "measure": "resolved", "numerator": 1, "denominator": 2, "rounding": "floor", "recipient": "self", "feedback": "once_per_source_per_root", "max_depth": 1}).is_empty(), P + "CXM-17 counter_damage rejects trigger_side origin")
	check.call(not DamageResponseRules.policy_error({"kind": "counter_heal", "trigger_side": "sideways", "damage_type": "necrotic", "stage": "settled", "measure": "resolved", "numerator": 1, "denominator": 2, "rounding": "floor", "recipient": "self", "feedback": "once_per_source_per_root", "max_depth": 1}).is_empty(), P + "CXM-17 unknown trigger_side is rejected")

	var vt := DataLoader.get_spell("vampiric_touch")
	check.call(SharedSpell.uses(vt) and SharedSpell.content_error(vt).is_empty(), P + "CXM-17 vampiric_touch loads as valid shared spell (%s)" % SharedSpell.content_error(vt))

	var wizard := _actor("s39_c17_wizard", "wizard", 5, 50)
	PartyManager.characters[wizard.character_id] = wizard

	# Initial cast of Vampiric Touch: hits for 3d6 necrotic, heals floor(dealt / 2).
	var victim := _monster("s39_c17_victim", 200)
	wizard.current_hp = 10
	FighterChecks._seed_die(20, 15) # the attack roll can otherwise miss and flake this check
	CombatAction.resolve_spell(wizard, victim, vt.duplicate(true), false, {}, [], 3, 5)
	var dealt := 200 - int(victim["current_hp"])
	check.call(dealt >= 3 and dealt <= 18 and wizard.current_hp == 10 + dealt / 2, P + "CXM-17 Vampiric Touch deals 3d6 necrotic and heals floor(dealt/2) (dealt=%d hp=%d)" % [dealt, wizard.current_hp])

	# Deterministic odd-damage rounding (9 necrotic -> floor(9/2) = 4, not 5).
	wizard.current_hp = 10
	var odd_victim := _monster("s39_c17_odd", 200)
	var r_odd := CombatAction.resolve_damage(odd_victim, 9, "necrotic", {}, false, false, wizard, 93920)
	check.call(int(r_odd.get("resolved", 0)) == 9 and wizard.current_hp == 14, P + "CXM-17 odd settled necrotic damage (9) heals floor(9/2)=4 (hp=%d)" % wizard.current_hp)

	# Resistance: raw 9 -> resisted 4 -> heals floor(4/2)=2 (never raw roll fraction 4).
	var resistant := _monster("s39_c17_resistant", 200)
	resistant["damage_resistances"] = ["necrotic"]
	wizard.current_hp = 10
	var r_res := CombatAction.resolve_damage(resistant, 9, "necrotic", {}, false, false, wizard, 93921)
	check.call(int(r_res.get("resolved", 0)) == 4 and wizard.current_hp == 12, P + "CXM-17 heals from resisted necrotic (4 -> +2), not raw roll 9 (hp=%d)" % wizard.current_hp)

	# Immunity: raw 9 -> settled 0 -> heals 0.
	var immune := _monster("s39_c17_immune", 200)
	immune["damage_immunities"] = ["necrotic"]
	wizard.current_hp = 10
	var r_imm := CombatAction.resolve_damage(immune, 9, "necrotic", {}, false, false, wizard, 93922)
	check.call(int(r_imm.get("resolved", 0)) == 0 and int(immune["current_hp"]) == 200 and wizard.current_hp == 10, P + "CXM-17 heals 0 against necrotic immunity")

	# Miss: nat 1 -> 0 damage -> heals 0.
	var dodger := _monster("s39_c17_dodger", 200)
	dodger["armor_class"] = 100
	wizard.current_hp = 10
	FighterChecks._seed_die(20, 1)
	CombatAction.resolve_spell(wizard, dodger, vt.duplicate(true), false, {}, [], 3, 5)
	check.call(int(dodger["current_hp"]) == 200 and wizard.current_hp == 10, P + "CXM-17 Vampiric Touch heals 0 on miss")

	# Temp HP on target: necrotic damage absorbed by Temp HP still counts as resolved necrotic damage.
	var shielded := _monster("s39_c17_shielded", 200)
	shielded["temp_hp"] = 20
	wizard.current_hp = 10
	CombatAction.resolve_damage(shielded, 9, "necrotic", {}, false, false, wizard, 93923)
	check.call(int(shielded["temp_hp"]) == 11 and int(shielded["current_hp"]) == 200 and wizard.current_hp == 14, P + "CXM-17 Temp HP absorption still yields resolved necrotic damage (9 -> +4 heal)")

	# Repeat attack on later turn via SpellGrantedActions.
	var active_source := ""
	for src in SpellEffects.records(wizard):
		if str(SpellEffects.records(wizard)[src].get("spell_id", "")) == "vampiric_touch":
			active_source = str(src)
	wizard.concentrating_on = {"spell_id": "vampiric_touch", "effect_source": active_source, "targets": []}
	SpellGrantedActions.capture(wizard, vt, 4)
	CombatAction.advance_combat_turn(wizard)
	var entries := SpellGrantedActions.available(wizard)
	var repeat_victim := _monster("s39_c17_repeat", 200)
	wizard.current_hp = 10
	var payload := SpellGrantedActions.entry_payload(entries[0])
	SpellGrantedActions.commit(wizard, payload)
	CombatAction.resolve_spell(wizard, repeat_victim, payload, false, {}, [], 4, 5)
	var repeat_dealt := 200 - int(repeat_victim["current_hp"])
	check.call(repeat_dealt >= 4 and repeat_dealt <= 24 and wizard.current_hp == 10 + repeat_dealt / 2, P + "CXM-17 repeat Vampiric Touch (4d6) heals floor(dealt/2) (dealt=%d hp=%d)" % [repeat_dealt, wizard.current_hp])
	SpellEffects.end_concentration(wizard, [wizard])
	check.call(SpellGrantedActions.available(wizard).is_empty() and SpellEffects.records(wizard).is_empty(), P + "CXM-17 ending Concentration removes origin counter_heal and closes repeat action")

	# Neutral renamed fixture (ADR-0018: no vampiric_touch ID branch).
	var fx_id := "fixture:step39_crimson_siphon"
	var fx := {
		"id": fx_id,
		"name": "Crimson Siphon",
		"level": 2,
		"school": "evocation",
		"casting_time": "action",
		"range": 6,
		"target": "single",
		"duration": "1 minute",
		"duration_seconds": 60,
		"concentration": false,
		"execution": "shared",
		"steps": [
			{
				"id": "aura",
				"type": "effect",
				"target": "self",
				"effects": [
					{
						"type": "grant_damage_response",
						"policy": {
							"kind": "counter_heal",
							"trigger_side": "origin",
							"damage_type": "radiant",
							"stage": "settled",
							"measure": "resolved",
							"numerator": 1,
							"denominator": 2,
							"rounding": "floor",
							"recipient": "self",
							"feedback": "once_per_source_per_root",
							"max_depth": 1,
						},
					},
				],
			},
			{
				"id": "strike",
				"type": "attack",
				"target": "target",
				"attack_type": "ranged_spell",
				"damage": "2d6",
				"damage_type": "radiant",
			},
		],
	}
	DataLoader.spells[fx_id] = fx
	check.call(SharedSpell.content_error(fx).is_empty(), P + "CXM-17 neutral renamed origin counter_heal fixture validates without ID branch (%s)" % SharedSpell.content_error(fx))
	var fx_victim := _monster("s39_c17_fx_victim", 200)
	wizard.current_hp = 10
	CombatAction.resolve_spell(wizard, fx_victim, fx.duplicate(true), false, {}, [], 2, 10)
	var fx_dealt := 200 - int(fx_victim["current_hp"])
	check.call(fx_dealt >= 2 and fx_dealt <= 12 and wizard.current_hp == 10 + fx_dealt / 2, P + "CXM-17 neutral renamed radiant fixture heals floor(dealt/2) via origin counter_heal (dealt=%d hp=%d)" % [fx_dealt, wizard.current_hp])

	_clear_effects(wizard)
	DataLoader.spells.erase(fx_id)
	PartyManager.characters.erase(wizard.character_id)

## SC-20 Hunter's Mark: shared definition, per-hit Force rider, retarget,
## Favored Enemy free casts, find-check Advantage and Ranger feature consumers.
class_name HuntersMarkChecks
extends RefCounted

const P := "SC-20 Hunter's Mark: "


static func ranger(id: String, level: int = 3) -> Character:
	return ConversionBatch002Checks.actor(id, "ranger", level)


static func monster(id: String, hex: Vector2i, hp: int = 200) -> Dictionary:
	var m := CrownSc07Support08Flow._target(id, hex)
	m["armor_class"] = 1
	m["current_hp"] = hp
	m["max_hp"] = hp
	return m


## Direct resolution doesn't own Concentration, so mirror SpellCastReactions.
static func mark(caster: Character, target, slot_level: int = 1) -> Dictionary:
	SpellEffects.end_concentration(caster, caster.concentrating_on.get("targets", []))
	var result := CombatAction.resolve_spell(caster, target, DataLoader.get_spell("hunters_mark").duplicate(true), false, {}, [], slot_level, 5)
	for source in SpellEffects.records(target):
		var record: Dictionary = SpellEffects.records(target)[source]
		if str(record.get("caster_id", "")) == SpellEffects.caster_id(caster) and str(record.get("spell_id", "")) == "hunters_mark":
			caster.concentrating_on = {"spell_id": "hunters_mark", "effects": [], "targets": [target], "effect_source": str(source), "save_dc": int(record.get("save_dc", 0))}
	return result


static func weapon_hit(caster: Character, target: Dictionary, want_crit: bool = false, damage: String = "1") -> Dictionary:
	for _i in 200:
		if want_crit: FighterChecks._seed_die(20, 20)
		var hp := int(target.current_hp)
		var r := CombatAction.resolve_weapon_attack(caster, target, {"id": "fixture:club", "type": "weapon", "damage": damage, "damage_type": "bludgeoning", "ability": "STR", "range": 1, "attack_bonus": 50})
		if bool(r.get("hit", false)) and bool(r.get("crit", false)) == want_crit:
			r["_hp_lost"] = hp - int(target.current_hp)
			return r
	return {}


static func force(result: Dictionary, key: String = "damage_components") -> Array:
	return result.get(key, []).filter(func(c): return str(c.get("type", "")) == "force" or str(c.get("label", "")) == "Hunter's Mark")


static func _source(caster: Character) -> String:
	return str(caster.concentrating_on.get("effect_source", ""))


static func run(check: Callable) -> void:
	_definition(check)
	_rider(check)
	_retarget(check)
	_payment_and_duration(check)
	_consumers(check)


static func _definition(check: Callable) -> void:
	var spell := DataLoader.get_spell("hunters_mark")
	check.call(SharedSpell.uses(spell) and SharedSpell.content_error(spell).is_empty() and SpellSupport.is_available(spell), P + "loads as shared data and is castable (%s)" % SharedSpell.content_error(spell))
	check.call(str(spell.casting_time) == "bonus_action" and int(spell.range) == 18 and bool(spell.concentration) and int(spell.duration_seconds) == 3600 and bool(spell.requires_target_sight) and not spell.has("damage"), P + "Bonus Action, 90 feet, Concentration up to 1 hour, a creature you can see, and no cast-time damage")
	var bad := spell.duplicate(true)
	bad["effects"][0]["source_damage_rider"]["trigger"] = "whenever"
	var bad_retarget := spell.duplicate(true)
	bad_retarget["retarget"] = {"when": "target_at_zero_hp", "action_cost": "reaction"}
	check.call(not SharedSpell.content_error(bad).is_empty() and not SharedSpell.content_error(bad_retarget).is_empty(), P + "unknown rider triggers and retarget costs are refused at load")
	# Renamed neutral copy: nothing keys off the spell ID.
	var renamed := spell.duplicate(true)
	renamed["id"] = "fixture:quarry_sigil"
	renamed["effects"][0]["source_damage_rider"] = {"dice": "1d4", "damage_type": "psychic", "label": "Sigil", "trigger": "attack_roll_hit"}
	DataLoader.spells[renamed.id] = renamed
	var c := ranger("sc20-renamed")
	var t := monster("sc20-renamed-t", Vector2i(1, 0))
	CombatAction.resolve_spell(c, t, renamed.duplicate(true), false, {}, [], 1, 5)
	var hit := weapon_hit(c, t)
	var sigil: Array = hit.get("damage_components", []).filter(func(x): return str(x.get("type", "")) == "psychic")
	check.call(sigil.size() == 1 and int(sigil[0].value) >= 1 and int(sigil[0].value) <= 4 and int(hit._hp_lost) == 1 + int(sigil[0].value), P + "a renamed copy with different dice and type works through the same data (%s)" % str(hit.get("damage_components", [])))
	DataLoader.spells.erase(renamed.id)


static func _rider(check: Callable) -> void:
	var r := ranger("sc20-ranger")
	var other := ranger("sc20-other")
	var t := monster("sc20-a", Vector2i(1, 0))
	var cast := mark(r, t)
	var record: Dictionary = SpellEffects.records(t).get(_source(r), {})
	check.call(bool(cast.get("success", false)) and CombatAction.has_condition(t, "hunters_mark") and str(record.get("damage_rider", {}).get("damage_type", "")) == "force" and int(t.current_hp) == 200, P + "the cast marks the target with a source-owned record and deals no damage itself")
	var hit := weapon_hit(r, t)
	var packets: Array = force(hit)
	check.call(packets.size() == 1 and int(packets[0].value) >= 1 and int(packets[0].value) <= 6 and int(hit.damage) == int(hit._hp_lost) and int(hit.damage) == 1 + int(packets[0].value), P + "a weapon hit adds one 1d6 Force packet inside the hit total (%s)" % str(hit.get("damage_components", [])))
	var crit := weapon_hit(r, t, true)
	var crit_terms: Array = crit.get("activity_damage", {}).get("dice_terms", []).filter(func(term): return str(term.get("label", "")).contains("Hunter's Mark"))
	check.call(force(crit).size() == 1 and crit_terms.size() == 2 and int(force(crit)[0].value) >= 2, P + "a critical hit doubles the Hunter's Mark dice (%s)" % str(crit_terms))
	var theirs := weapon_hit(other, t)
	check.call(force(theirs).is_empty() and int(theirs._hp_lost) == 1, P + "another creature's hit on the marked target adds nothing")
	# Unlike a curse, the mark doesn't need the hit's own damage to land.
	t["damage_immunities"] = ["bludgeoning"]
	var blocked := weapon_hit(r, t)
	check.call(force(blocked).size() == 1 and int(blocked._hp_lost) == int(force(blocked)[0].value) and int(blocked._hp_lost) >= 1, P + "a hit whose weapon damage is stopped still deals the Force damage (%s)" % str(blocked.get("damage_components", [])))
	t.erase("damage_immunities")
	t["damage_resistances"] = ["force"]
	var resisted := weapon_hit(r, t, false, "0")
	check.call(force(resisted).size() == 1 and int(resisted._hp_lost) == int(force(resisted)[0].value) and int(resisted._hp_lost) <= 3, P + "Force resistance halves the packet like any damage")
	t.erase("damage_resistances")
	# Spell attack hits count; save spells and plain damage don't.
	var spell_hit := SpellDamageRolls._finish_spell_damage(r, t, {"final_total": 4, "dice_terms": []}, 0, 1.0, "fire", {}, {"success": true, "hit": true, "attack_roll": 20, "message": "{damage}"})
	var save_spell := SpellDamageRolls._finish_spell_damage(r, t, {"final_total": 4, "dice_terms": []}, 0, 1.0, "fire", {}, {"success": true, "hit": true, "message": "{damage}"})
	var plain := CombatAction.resolve_spell_damage_occurrence(t, 4, "fire", r)
	check.call(force(spell_hit, "additional_damage_components").size() == 1 and force(save_spell, "additional_damage_components").is_empty() and not plain.has("marker_rider_receipts"), P + "spell attack hits add the packet; save spells and zone damage do not")
	# Foe Slayer's declared die replaces the rider die.
	r.features.append({"id": "fixture:foe_slayer", "type": "passive", "effects": [{"type": "spell_damage_dice_override", "spell_id": "hunters_mark", "dice": "7"}]})
	var slayer := weapon_hit(r, t)
	check.call(force(slayer).size() == 1 and int(force(slayer)[0].value) == 7, P + "spell_damage_dice_override (Foe Slayer) changes the rider die")
	SpellEffects.end_concentration(r, [t])
	var after := weapon_hit(r, t)
	check.call(force(after).is_empty() and not CombatAction.has_condition(t, "hunters_mark"), P + "ending Concentration removes the mark and its damage")


static func _retarget(check: Callable) -> void:
	var r := ranger("sc20-move")
	var a := monster("sc20-move-a", Vector2i(1, 0), 10)
	var b := monster("sc20-move-b", Vector2i(2, 0))
	mark(r, a)
	check.call(not SpellRetargetRules.open(r) and not bool(SpellRetargetRules.move(r, b, [a, b]).get("success", true)), P + "the mark can't move while its target still has Hit Points")
	a["current_hp"] = 0
	a["is_alive"] = false
	CombatAction.remove_condition_source(a, _source(r), ["hunters_mark"])
	SpellEffects.reconcile([r], [a, b])
	check.call(str(r.concentrating_on.get("spell_id", "")) == "hunters_mark" and SpellRetargetRules.open(r), P + "Concentration survives the target dropping, and the move opens")
	check.call(not SpellRetargetRules.target_error(r, b, false, 10).is_empty() and not SpellRetargetRules.target_error(r, b, true, 95).is_empty() and not SpellRetargetRules.target_error(r, a, true, 5).is_empty() and SpellRetargetRules.target_error(r, b, true, 90).is_empty(), P + "the new target must be seen, within 90 feet and not at 0 HP")
	var source := _source(r)
	var moved := SpellRetargetRules.move(r, b, [a, b])
	var record: Dictionary = SpellEffects.records(b).get(source, {})
	check.call(bool(moved.get("success", false)) and CombatAction.has_condition(b, "hunters_mark") and not SpellEffects.records(a).has(source) and record.has("damage_rider") and int(record.get("remaining_seconds", 0)) == 3600 and r.concentrating_on.get("targets", []) == [b] and str(r.concentrating_on.get("effect_source", "")) == source, P + "moving keeps the same source, timer, rider and Concentration (%s)" % str(moved.get("message", "")))
	check.call(not SpellRetargetRules.open(r) and force(weapon_hit(r, b)).size() == 1, P + "the moved mark adds damage to the new target and closes the move")
	# Encounter end: an open, unmoved mark ends instead of following the party.
	var r2 := ranger("sc20-end")
	var c := monster("sc20-end-c", Vector2i(1, 0), 5)
	mark(r2, c)
	c["current_hp"] = 0
	SpellEffects.finish_encounter([r2], [c])
	check.call(r2.concentrating_on.is_empty(), P + "an unmoved mark ends with the encounter")


static func _payment_and_duration(check: Callable) -> void:
	var r := ranger("sc20-pay", 5)
	var kinds: Array = SpellPermissionRules.payment_choices(r, "hunters_mark").map(func(row): return str(row.get("_spell_payment_kind", "")))
	check.call("free_cast" in kinds and "slot" in kinds, P + "Favored Enemy offers a free cast beside slot payment (%s)" % str(kinds))
	var spell := DataLoader.get_spell("hunters_mark")
	check.call(int(SharedSpell.duration_tier_for_slot(spell, 2).get("duration_seconds", 3600)) == 3600 and int(SharedSpell.duration_tier_for_slot(spell, 3).get("duration_seconds", 0)) == 28800 and int(SharedSpell.duration_tier_for_slot(spell, 4).get("duration_seconds", 0)) == 28800 and int(SharedSpell.duration_tier_for_slot(spell, 5).get("duration_seconds", 0)) == 86400, P + "slot 3-4 lasts 8 hours and 5+ lasts 24 hours")
	var t := monster("sc20-pay-t", Vector2i(1, 0))
	mark(r, t, 3)
	check.call(int(SpellEffects.records(t).get(_source(r), {}).get("remaining_seconds", 0)) == 28800, P + "a level-3 cast records 8 hours")


static func _consumers(check: Callable) -> void:
	var r := ranger("sc20-uses")
	var other := ranger("sc20-uses-other")
	var t := monster("sc20-uses-t", Vector2i(1, 0))
	mark(r, t)
	# Precise Hunter style advantage reads "your" mark only.
	check.call(CombatAction.condition_owned_by(t, "hunters_mark", r) and not CombatAction.condition_owned_by(t, "hunters_mark", other), P + "the mark belongs to its caster (Precise Hunter, marked_by_actor)")
	# Advantage on Perception to find the marked creature: only that creature, only for its caster.
	check.call(CombatAction.has_find_advantage(r, t, "Perception") and CombatAction.has_find_advantage(r, t, "Survival") and not CombatAction.has_find_advantage(other, t, "Perception") and not CombatAction.has_find_advantage(r, t, "Stealth"), P + "the caster has find Advantage on Perception/Survival against its mark only")
	# Relentless Hunter keeps the existing concentration_protection effect.
	var veteran := ranger("sc20-veteran", 13)
	check.call(veteran.get_feature_effects("concentration_protection").any(func(e): return "hunters_mark" in e.get("spells", [])), P + "Relentless Hunter still names Hunter's Mark for concentration protection")

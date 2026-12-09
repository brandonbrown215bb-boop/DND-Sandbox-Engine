class_name HitWardChecks
extends RefCounted
## Shield runs from its `hit_ward` data block (ADR-0018): no allowlist entry and
## no spell-ID branch. A renamed copy with different numbers must be offered,
## spend the Reaction, add its own AC and block Magic Missile the same way.

const P := "HitWard: "


static func _hero(name: String) -> Character:
	var c := Character.new()
	var scores := AbilityScores.new()
	scores.from_dict({"STR": 10, "DEX": 10, "CON": 12, "INT": 16, "WIS": 10, "CHA": 10})
	c.initialize(name, "human", "wizard", scores)
	return c


static func _free_cast(c: Character, spell_id: String) -> void:
	var fid := "fixture:hit_ward_%s" % spell_id
	c.features.append({"id": fid, "type": "passive", "effects": [{"type": "spell_free_cast", "spells": [spell_id], "ability": "INT", "uses": 2}]})
	c.feature_uses["free_spell_cast:%s" % fid] = 2


static func run(check: Callable) -> void:
	var shield := DataLoader.get_spell("shield")
	check.call(shield.get("hit_ward") is Dictionary and HitWardRules.block_error(shield["hit_ward"]).is_empty(), P + "loaded Shield carries a valid hit_ward block")
	check.call("shield" not in SpellSupport.AVAILABLE_SLICES and SpellSupport.AVAILABLE_SLICES.is_empty() and SpellSupport.is_available(shield), P + "Shield is available from data and the spell allowlist is empty")

	var plain := _hero("Plain wizard")
	var base_ac := plain.get_ac()
	plain.add_condition("shield", 1)
	check.call(plain.get_ac() == base_ac + 5, P + "the shield condition adds Shield's declared +5 AC (%d -> %d)" % [base_ac, plain.get_ac()])

	check.call(not HitWardRules.block_error({"condition": "x", "ac_bonus": 99}).is_empty()
		and not HitWardRules.block_error({"condition": "", "ac_bonus": 5}).is_empty()
		and not HitWardRules.block_error({"condition": "x", "ac_bonus": 5, "bogus": 1}).is_empty(), P + "malformed hit_ward blocks are rejected")

	# Renamed copy with different numbers.
	var copy := shield.duplicate(true)
	copy["id"] = "hit_ward_fixture_barrier"
	copy["name"] = "Arcane Barrier"
	copy["hit_ward"] = {"condition": "arcane_barrier_ward", "ac_bonus": 3, "duration_rounds": 1, "negates_projectiles": true}
	DataLoader.spells[copy.id] = copy
	var warded := _hero("Barrier wizard")
	_free_cast(warded, copy.id)
	var offers := HitWardRules.offer_ids(warded)
	check.call(copy.id in offers and SpellSupport.is_available(copy), P + "a renamed hit-ward spell is offered and castable without code changes (%s)" % str(offers))

	var ac_before := warded.get_ac()
	var choice := SpellPermissionRules.payment_choices(warded, copy.id)[0]
	var spent := HitWardRules.try_spend(warded, {copy.id: true, SpellPermissionRules.reaction_key(warded, copy.id): choice, "shield": false})
	check.call(str(spent.get("spell_id", "")) == copy.id and warded.has_condition("arcane_barrier_ward") and not warded.has_condition("shield")
		and warded.get_ac() == ac_before + 3 and not warded.reaction_available, P + "the renamed ward spends the Reaction and adds its own +3 AC (%d -> %d)" % [ac_before, warded.get_ac()])

	var declined := _hero("Declining wizard")
	_free_cast(declined, copy.id)
	check.call(HitWardRules.try_spend(declined, {copy.id: false, "shield": false}).is_empty() and declined.reaction_available, P + "a declined ward spends nothing")

	var caster := _hero("Missile caster")
	var target := _hero("Missile target")
	_free_cast(target, copy.id)
	var mm_choice := SpellPermissionRules.payment_choices(target, copy.id)[0]
	var hp_before := target.current_hp
	var missile := CombatAction.resolve_spell(caster, target, DataLoader.get_spell("magic_missile"), false, {copy.id: true, SpellPermissionRules.reaction_key(target, copy.id): mm_choice, "shield": false})
	check.call(bool(missile.get("shield_used", false)) and target.current_hp == hp_before and target.has_condition("arcane_barrier_ward"), P + "the renamed ward blocks Magic Missile (%s)" % str(missile.get("message", "")))
	var again := CombatAction.resolve_spell(caster, target, DataLoader.get_spell("magic_missile"), false, {})
	check.call(bool(again.get("shield_blocked", false)) and target.current_hp == hp_before, P + "an active renamed ward keeps blocking later Magic Missiles")

	# Weapon attacks: the renamed ward fires on the first non-crit hit, by its own name.
	var attacker := _hero("Ward attacker")
	var blade_target := _hero("Blade target")
	blade_target.max_hp = 500
	blade_target.current_hp = 500
	_free_cast(blade_target, copy.id)
	var blade_ac := blade_target.get_ac()
	var dagger := DataLoader.get_item("dagger")
	var ward_msg := ""
	for _i in range(80):
		if not blade_target.reaction_available: break
		var choice_w := SpellPermissionRules.payment_choices(blade_target, copy.id)
		if choice_w.is_empty(): break
		var r := CombatAction.resolve_weapon_attack(attacker, blade_target, dagger, false, false, {copy.id: true, SpellPermissionRules.reaction_key(blade_target, copy.id): choice_w[0]})
		ward_msg = str(r.get("message", ""))
	check.call(not blade_target.reaction_available and blade_target.has_condition("arcane_barrier_ward") and blade_target.get_ac() == blade_ac + 3 and ward_msg.contains("Arcane Barrier"),
		P + "a weapon hit triggers the renamed ward by name and raises AC by its +3 (%s)" % ward_msg.left(120))

	# A ward without negates_projectiles is never spent on Magic Missile.
	var weak := copy.duplicate(true)
	weak["id"] = "hit_ward_fixture_weak"
	weak["hit_ward"] = {"condition": "weak_ward", "ac_bonus": 2, "duration_rounds": 1, "negates_projectiles": false}
	DataLoader.spells[weak.id] = weak
	var weak_target := _hero("Weak ward target")
	weak_target.max_hp = 500
	weak_target.current_hp = 500
	_free_cast(weak_target, weak.id)
	var weak_hp := weak_target.current_hp
	CombatAction.resolve_spell(caster, weak_target, DataLoader.get_spell("magic_missile"), false, {})
	check.call(weak_target.reaction_available and not weak_target.has_condition("weak_ward") and weak_target.current_hp < weak_hp,
		P + "a non-negating ward isn't spent on Magic Missile and the darts still hit")
	DataLoader.spells.erase(weak.id)

	DataLoader.spells.erase(copy.id)
	check.call(copy.id not in HitWardRules.ward_ids(), P + "ward list refreshes when spell data changes")

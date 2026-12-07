## Feature post-hit riders come from data (`post_hit_rider` effects), not an
## invocation ID. Eldritch Smite is one; a renamed copy on another class must be
## offered and resolve the same way. Offers respect the pool, the attack kind
## and once-per-turn. Live combat offers them after a hit (2026-12-07; before
## that nothing in play offered Eldritch Smite at all).
class_name PostHitRiderChecks
extends RefCounted


static func run(check: Callable) -> void:
	var data := DataLoader.get_character_class("warlock")
	var smite: Dictionary = {}
	for option in data.get("eldritch_invocation_options", []):
		if str(option.get("id", "")) == "eldritch_smite": smite = option
	var effect_types: Array = smite.get("effects", []).map(func(e): return str(e.get("type", "")))
	check.call(effect_types == ["post_hit_rider"], "PostHitRider: Eldritch Smite invocation is a plain post_hit_rider effect (%s)" % str(effect_types))

	var warlock := Step35Checks._char("Rider Warlock", "human", "warlock", {"STR": 14, "DEX": 12, "CON": 14, "INT": 10, "WIS": 10, "CHA": 16}, 5)
	var chosen: Array[String] = ["pact_of_the_blade", "armor_of_shadows", "fiendish_vigor", "thirsting_blade", "eldritch_smite"]
	WarlockRules.choose_invocations(warlock, chosen)
	warlock.inventory.add_item("longsword")
	warlock.inventory.equip(Inventory.Slot.WEAPON, "longsword")
	WarlockRules.bond_pact_weapon(warlock)
	warlock.pact_spell_slots = {"3": 2}
	var sword := DataLoader.get_item("longsword").duplicate(true)
	var bow := DataLoader.get_item("shortbow").duplicate(true)
	var foe := Step35Checks._foe("Rider Ogre", 300, "giant", "large")
	var hit := {"hit": true, "crit": false}
	var offers := CombatState.post_hit_rider_offers(warlock, foe, sword, hit)
	check.call(offers.size() == 1 and str(offers[0].get("name", "")) == "Eldritch Smite", "PostHitRider: pact-weapon hit offers Eldritch Smite")
	check.call(CombatState.post_hit_rider_offers(warlock, foe, bow, hit).is_empty(), "PostHitRider: non-pact weapon hit offers nothing")
	check.call(CombatState.post_hit_rider_offers(warlock, foe, sword, {"hit": false}).is_empty(), "PostHitRider: a miss offers nothing")
	var res := CombatAction.resolve_post_hit_rider(warlock, foe, offers[0], {"hit": true, "crit": false, "attacker": warlock, "target": foe, "weapon_data": sword}, {"slot_pool": "pact"})
	check.call(bool(res.get("success", false)) and str(res.get("damage_formula", "")) == "4d8" and str(res.get("damage_type", "")) == "force" and int(warlock.pact_spell_slots.get("3", 0)) == 1, "PostHitRider: data Eldritch Smite deals 4d8 force on a level-3 Pact slot")
	warlock.feature_uses[CombatState._post_hit_rider_marker(offers[0])] = CombatAction.active_turn_serial
	check.call(CombatState.post_hit_rider_offers(warlock, foe, sword, hit).is_empty(), "PostHitRider: once-per-turn rider isn't offered twice in a turn")
	warlock.feature_uses.erase(CombatState._post_hit_rider_marker(offers[0]))
	warlock.pact_spell_slots = {"3": 0}
	check.call(CombatState.post_hit_rider_offers(warlock, foe, sword, hit).is_empty(), "PostHitRider: no Pact slot, no offer")

	# Renamed copy on a Fighter, paid from ordinary slots, any weapon.
	var fighter := Step35Checks._char("Rider Fighter", "human", "fighter", {"STR": 16, "DEX": 12, "CON": 14, "INT": 10, "WIS": 10, "CHA": 10}, 1)
	fighter.features.append({"id": "test_storm_brand", "name": "Storm Brand", "type": "passive", "effects": [{"type": "post_hit_rider", "name": "Storm Brand", "attack": "weapon", "slot_pool": "spell", "base_dice": 2, "dice_per_slot_level": 0, "die_sides": 6, "damage_type": "lightning", "joins_hit": true}]})
	fighter.spell_slots = {"1": 1}
	var axe := DataLoader.get_item("handaxe").duplicate(true)
	var foe2 := Step35Checks._foe("Rider Bandit", 300)
	var renamed := CombatState.post_hit_rider_offers(fighter, foe2, axe, hit)
	check.call(renamed.size() == 1 and str(renamed[0].get("name", "")) == "Storm Brand", "PostHitRider: renamed copy on another class is offered")
	var renamed_res := CombatAction.resolve_post_hit_rider(fighter, foe2, renamed[0], {"hit": true, "crit": true, "attacker": fighter, "target": foe2, "weapon_data": axe}, {"slot_pool": "spell"})
	check.call(bool(renamed_res.get("success", false)) and str(renamed_res.get("damage_formula", "")) == "4d6" and str(renamed_res.get("damage_type", "")) == "lightning" and int(fighter.spell_slots.get("1", 0)) == 0, "PostHitRider: renamed copy doubles on a crit and spends an ordinary slot")

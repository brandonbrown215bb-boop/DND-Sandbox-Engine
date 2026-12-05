## CXM-70 catalog promotion: the eight Crown encounter monsters that have an
## SRD 5.2.1 stat block now load those numbers, and the generic pieces they
## needed (hit_damage packets, knock_prone, pack_tactics, save-delivered
## max-HP drain) work for a renamed copy with no monster-ID branch.
class_name Cxm70Checks
extends RefCounted


static func run(_assert: Callable) -> void:
	_check_srd_stat_pins(_assert)
	_check_hit_damage_packets(_assert)
	_check_knock_prone(_assert)
	_check_pack_tactics(_assert)
	_check_save_drain_action(_assert)
	_check_catalog_batches(_assert)


## Catalog batches 1–4 (Steps 40–43): SRD facts that used to be wrong in the
## loaded catalog and now play differently.
static func _check_catalog_batches(_assert: Callable) -> void:
	var mw := DataLoader.get_spell("magic_weapon")
	_assert.call(mw.get("casting_time") == "bonus_action" and not bool(mw.get("concentration", true)), "Catalog: Magic Weapon is a Bonus Action with no Concentration")
	_assert.call(int(DataLoader.get_spell("ray_of_sickness").get("range", 0)) == 12 and int(DataLoader.get_spell("spiritual_weapon").get("range", 0)) == 12, "Catalog: Ray of Sickness and Spiritual Weapon reach 60 feet")
	for ritual_id in ["augury", "comprehend_languages", "speak_with_animals", "unseen_servant", "water_walk", "phantom_steed"]:
		_assert.call(bool(DataLoader.get_spell(ritual_id).get("ritual", false)), "Catalog: %s can be cast as a Ritual" % ritual_id)
	_assert.call("bard" in DataLoader.get_spell("phantasmal_force").get("classes", []) and "sorcerer" in DataLoader.get_spell("flaming_sphere").get("classes", []), "Catalog: Phantasmal Force and Flaming Sphere carry their SRD class lists")
	_assert.call(float(DataLoader.get_item("plate_armor").get("weight", 0)) == 65.0 and float(DataLoader.get_item("explorers_pack").get("weight", 0)) == 55.0 and float(DataLoader.get_item("thieves_tools").get("weight", 0)) == 1.0, "Catalog: armor, packs and tools carry their SRD weight")
	_assert.call(is_equal_approx(float(DataLoader.get_item("torch").get("value", 0)), 0.01) and is_equal_approx(float(DataLoader.get_item("rations").get("value", 0)), 0.5), "Catalog: Torch and Rations carry SRD prices")
	var imp_packets: Array = CombatAction.monster_hit_damage(DataLoader.get_monster("imp").get("attacks", [{}])[0]).get("packets", [])
	_assert.call(imp_packets.size() == 1 and imp_packets[0].type == "poison" and imp_packets[0].formula == "2d6", "Catalog: older bonus_damage riders (Imp Sting +2d6 poison) now reach the hit")
	var renamed := {"id": "cxm70_hill_brute", "name": "Hill Brute"}
	var big := _target("Big")
	CombatAction.resolve_monster_attack_effects(renamed, big, {"extra_effects": [{"type": "knock_prone", "size_limit": "large"}]}, {"hit": true})
	_assert.call(big.has_condition("prone"), "Catalog: knock_prone honors the older size_limit key")
	var steady := _target("Steady")
	steady.ability_scores.from_dict({"STR": 30, "DEX": 10, "CON": 10, "INT": 10, "WIS": 10, "CHA": 10})
	CombatAction.resolve_monster_attack_effects(renamed, steady, {"extra_effects": [{"type": "knock_prone", "dc": 1, "save": "STR"}]}, {"hit": true})
	_assert.call(not steady.has_condition("prone"), "Catalog: a knock_prone save lets the target keep its footing")
	var myriad: Array = DataLoader.get_character_class("warlock").get("eldritch_invocation_options", []).filter(func(o): return str(o.get("id", "")) == "master_of_myriad_forms")
	_assert.call(myriad.size() == 1 and int(myriad[0].get("minimum_level", 0)) == 5 and myriad[0].effects[0].spells == ["alter_self"], "Catalog: Master of Myriad Forms offers at-will Alter Self from Warlock 5")


static func _target(cname: String) -> Character:
	var c := Step31Checks._make_char(cname, "human", "fighter")
	c.max_hp = 200
	c.current_hp = 200
	return c


static func _check_srd_stat_pins(_assert: Callable) -> void:
	# id: [AC, HP formula, first attack damage, xp]
	var pins := {
		"goblin": [15, "3d6", "1d6 + 2", 50],
		"skeleton": [14, "2d8 + 4", "1d6 + 3", 50],
		"zombie": [8, "2d8 + 6", "1d8 + 1", 50],
		"wolf": [12, "2d8 + 2", "1d6 + 2", 50],
		"bandit": [12, "2d8 + 2", "1d6 + 1", 25],
		"giant_spider": [14, "4d10 + 4", "1d8 + 3", 200],
		"ooze": [9, "3d8 + 9", "2d8 + 1", 100],
		"wight": [14, "11d8 + 33", "1d8 + 2", 700],
	}
	for monster_id in pins:
		var m := DataLoader.get_monster(monster_id)
		var pin: Array = pins[monster_id]
		var ok: bool = not m.is_empty() and int(m.get("armor_class", 0)) == pin[0] and str(m.get("hit_points", "")) == pin[1] and str(m.get("attacks", [{}])[0].get("damage", "")) == pin[2] and int(m.get("xp", 0)) == pin[3] and str(m.get("source", "")) == "SRD 5.2.1"
		_assert.call(ok, "CXM-70 Crown %s loads its SRD 5.2.1 AC/HP/attack/XP" % monster_id)
	var ooze := DataLoader.get_monster("ooze")
	_assert.call("acid" in ooze.get("damage_resistances", []) and ooze.get("damage_immunities", []).is_empty() and "restrained" in ooze.get("condition_immunities", []), "CXM-70 Gray Ooze resists acid/cold/fire instead of being immune")
	var wight := DataLoader.get_monster("wight")
	_assert.call(SharedActorAction.multiattack_error(wight.get("multiattack", {}), wight.get("attacks", []) + wight.get("actions", [])).is_empty() and int(wight.multiattack.get("limits", {}).get("life_drain", 0)) == 1, "CXM-70 Wight Multiattack allows at most one Life Drain")
	_assert.call(DataLoader.get_load_errors().is_empty(), "CXM-70 promoted monsters load without errors")


static func _check_hit_damage_packets(_assert: Callable) -> void:
	var renamed := {"id": "cxm70_venom_lurker", "name": "Venom Lurker", "hit_points": "10", "armor_class": 10, "speed": 6, "ability_scores": {"STR": 10, "DEX": 10, "CON": 10, "INT": 10, "WIS": 10, "CHA": 10}, "conditions": {}, "is_alive": true}
	var attack := {"id": "fang", "name": "Fang", "damage": "1d4", "damage_type": "piercing", "range": 1, "attack_bonus_override": 100, "hit_damage": [{"formula": "2d6", "type": "poison"}, {"formula": "1d4", "type": "slashing", "requires_advantage": true}]}
	var profile := CombatState._monster_attack_profile(attack)
	var extra := CombatAction.monster_hit_damage(profile)
	_assert.call(extra.get("packets", []).size() == 2, "CXM-70 hit_damage packets project for a renamed monster")
	var attacker := CombatState._make_temp_monster_character(renamed)
	var plain_target := _target("Plain")
	var favored_target := _target("Favored")
	FighterChecks._seed_die(20, 15) # a natural 1 misses even at +100
	var plain := CombatAction.resolve_weapon_attack(attacker, plain_target, profile, false, false, {}, extra)
	var plain_types: Array = plain.get("damage_components", []).map(func(c): return str(c.get("type", "")))
	_assert.call(bool(plain.get("hit", false)) and "poison" in plain_types and plain_types.count("slashing") == 0, "CXM-70 a hit adds the poison packet; the Advantage-only packet stays off without Advantage")
	FighterChecks._seed_die(20, 15)
	var favored := CombatAction.resolve_weapon_attack(attacker, favored_target, profile, true, false, {}, extra)
	var favored_types: Array = favored.get("damage_components", []).map(func(c): return str(c.get("type", "")))
	_assert.call("poison" in favored_types and "slashing" in favored_types, "CXM-70 the Advantage-only packet applies when the roll had Advantage")


static func _check_knock_prone(_assert: Callable) -> void:
	var renamed := {"id": "cxm70_ridge_hound", "name": "Ridge Hound"}
	var medium := _target("Medium")
	CombatAction.resolve_monster_attack_effects(renamed, medium, {"extra_effects": [{"type": "knock_prone", "max_size": "medium"}]}, {"hit": true})
	_assert.call(medium.has_condition("prone"), "CXM-70 knock_prone drops a Medium target Prone on a hit")
	var too_big := _target("TooBig")
	CombatAction.resolve_monster_attack_effects(renamed, too_big, {"extra_effects": [{"type": "knock_prone", "max_size": "small"}]}, {"hit": true})
	_assert.call(not too_big.has_condition("prone"), "CXM-70 knock_prone ignores targets above its max size")
	var missed := _target("Missed")
	CombatAction.resolve_monster_attack_effects(renamed, missed, {"extra_effects": [{"type": "knock_prone", "max_size": "medium"}]}, {"hit": false})
	_assert.call(not missed.has_condition("prone"), "CXM-70 knock_prone needs a hit")


static func _check_pack_tactics(_assert: Callable) -> void:
	var hunter := {"id": "cxm70_hunter", "pack_tactics": true, "is_alive": true, "conditions": {}, "hex_position": Vector2i(0, 0)}
	var ally := {"id": "cxm70_ally", "is_alive": true, "conditions": {}, "hex_position": Vector2i(3, 0)}
	var target_pos := Vector2i(4, 0)
	_assert.call(CombatAction.monster_pack_tactics(hunter, target_pos, [hunter, ally]), "CXM-70 pack_tactics grants Advantage with an ally next to the target")
	ally["conditions"] = {"incapacitated": 1}
	_assert.call(not CombatAction.monster_pack_tactics(hunter, target_pos, [hunter, ally]), "CXM-70 an Incapacitated ally gives no Pack Tactics")
	ally["conditions"] = {}
	ally["hex_position"] = Vector2i(8, 0)
	_assert.call(not CombatAction.monster_pack_tactics(hunter, target_pos, [hunter, ally]), "CXM-70 a distant ally gives no Pack Tactics")
	_assert.call(not CombatAction.monster_pack_tactics({"id": "loner", "hex_position": Vector2i(0, 0)}, target_pos, [ally]), "CXM-70 monsters without pack_tactics never gain it")


static func _check_save_drain_action(_assert: Callable) -> void:
	var action := {"id": "cxm70_soul_sip", "name": "Soul Sip", "reach_feet": 5, "save_dc": 13,
		"steps": [{"id": "sip_save", "type": "save", "save": "CON", "save_dc": 13}, {"id": "sip_damage", "type": "damage", "damage": "6", "damage_type": "necrotic", "gate": "failed_save", "gate_step": "sip_save"}],
		"on_damage_max_hp_source": {"id": "cxm70_sip", "kind": "reduction", "amount": "damage_dealt", "accumulate": true, "combine": "sum", "cure_on": ["long_rest_completed"]}}
	_assert.call(SharedActorAction.action_error(action).is_empty(), "CXM-70 a renamed save-delivered drain action validates")
	var bad := action.duplicate(true)
	bad.on_damage_max_hp_source.amount = 5
	_assert.call(not SharedActorAction.action_error(bad).is_empty(), "CXM-70 a drain rule without damage_dealt is refused")
	var victim := _target("Victim")
	var before := victim.max_hp
	var messages := SharedActorAction.apply_damage_drain(action, {"id": "cxm70_sipper"}, {victim: 6})
	_assert.call(victim.max_hp == before - 6 and messages.size() == 1, "CXM-70 the drain lowers the Hit Point maximum by the damage taken")
	SharedActorAction.apply_damage_drain(action, {"id": "cxm70_sipper"}, {victim: 4})
	_assert.call(victim.max_hp == before - 10, "CXM-70 repeated drains accumulate")
	var spared := _target("Spared")
	SharedActorAction.apply_damage_drain(action, {"id": "cxm70_sipper"}, {spared: 0})
	_assert.call(spared.max_hp == 200, "CXM-70 a successful save (no damage) drains nothing")
	var wight_drain: Dictionary = DataLoader.get_monster("wight").get("actions", [{}])[0]
	_assert.call(SharedActorAction.action_error(wight_drain).is_empty() and wight_drain.get("on_damage_max_hp_source", {}).get("cure_on", []) == ["long_rest_completed"], "CXM-70 Wight Life Drain is a CON-save action whose drain lasts until a Long Rest")

## Logic checks for the second subclass batch: Berserker (Frenzy), Draconic
## Sorcery (Resilience, Draconic Spells) and Evoker (Evocation Savant, Potent
## Cantrip), plus the shared Savant picks that Abjurer and Diviner now use.
class_name SubclassBatch2Checks
extends RefCounted

const P := "Subclasses 2: "


static func _make(class_id: String, target_level: int, scores: Dictionary = {}, subclass_id: String = "") -> Character:
	var base := {"STR": 16, "DEX": 14, "CON": 14, "INT": 16, "WIS": 10, "CHA": 16}
	base.merge(scores, true)
	var ability_scores := AbilityScores.new()
	ability_scores.from_dict(base)
	var c := Character.new()
	c.initialize("Sub2_%s" % class_id, "human", class_id, ability_scores)
	c.character_id = "sub2_%s_%d" % [class_id, c.get_instance_id()]
	if not subclass_id.is_empty(): c.subclass_id = subclass_id
	while c.level < target_level:
		c.level_up()
	return c


static func run(check: Callable) -> void:
	_validation(check)
	_berserker(check)
	_draconic(check)
	_evoker(check)
	_other_savants(check)
	randomize() # The seeded HP and cantrip rolls above mustn't fix the dice for later checks.
	print("SUBCLASS_BATCH_2_CHECKS_COMPLETE")


static func _validation(check: Callable) -> void:
	for id in ["berserker", "draconic_sorcery", "evoker"]:
		var data := DataLoader.get_subclass(id)
		var count := 0
		for key in data.get("features_by_level", {}):
			for feature in data.features_by_level[key]:
				count += 1
				check.call(DataLoader._feature_content_error(feature).is_empty(), P + "%s feature %s validates (%s)" % [id, str(feature.id), DataLoader._feature_content_error(feature)])
		check.call(count > 0, P + "%s loads with its features" % id)
	var frenzy: Dictionary = DataLoader.get_subclass("berserker").features_by_level["3"][0].duplicate(true)
	frenzy["id"] = "fixture:sub2_fury"
	frenzy["effects"][0]["id"] = "fixture_fury"
	check.call(DataLoader._feature_content_error(frenzy).is_empty(), P + "a renamed Frenzy-shaped rider validates without an ID branch")
	var bad := frenzy.duplicate(true)
	bad["effects"][0]["attack_ability"] = "LUCK"
	check.call(not DataLoader._feature_content_error(bad).is_empty(), P + "rider attack_ability refuses a non-ability")
	bad = frenzy.duplicate(true)
	bad["effects"][0]["requires_attacker_conditions"] = []
	check.call(not DataLoader._feature_content_error(bad).is_empty(), P + "rider requires_attacker_conditions refuses an empty list")
	check.call(not DataLoader._feature_content_error({"id": "bad_hp", "name": "Bad", "type": "passive", "effects": [{"type": "max_hp_per_level", "amount": 9}]}).is_empty(), P + "max_hp_per_level refuses an out-of-range amount")
	check.call(not DataLoader._feature_content_error({"id": "bad_book", "name": "Bad", "type": "passive", "effects": [{"type": "spellbook_school_grant", "school": "cooking", "initial_count": 2, "initial_max_level": 2, "per_new_slot_level": 1}]}).is_empty(), P + "spellbook_school_grant refuses an unknown school")


## Reckless + Rage first STR hit on the barbarian's own turn.
static func _hit(attacker: Character, target: Dictionary, weapon: Dictionary) -> Dictionary:
	for _i in 12:
		var result := CombatAction.resolve_weapon_attack(attacker, target, weapon.duplicate(true))
		if bool(result.get("hit", false)): return result
	return {}


static func _berserker(check: Callable) -> void:
	var barb := _make("barbarian", 3)
	check.call(barb.subclass_id == "berserker" and barb.has_feature("berserker_frenzy"), P + "a level 3 Barbarian gets Path of the Berserker and Frenzy")
	var axe := DataLoader.get_item("greataxe").duplicate(true)
	var ogre := {"id": "sub2_ogre", "name": "Ogre", "current_hp": 300, "max_hp": 300, "armor_class": 5, "is_alive": true, "conditions": {}}
	CombatAction.advance_combat_turn(barb, 1)
	var plain := _hit(barb, ogre, axe)
	check.call(not plain.is_empty() and CombatAction.resolve_weapon_damage_riders(barb, ogre, {}, axe, bool(plain.get("crit", false)), true, plain).is_empty(), P + "no Frenzy without Rage and Reckless Attack")
	barb.add_condition("raging", 2)
	CombatAction.advance_combat_turn(barb, 1)
	var not_reckless := _hit(barb, ogre, axe)
	check.call(CombatAction.resolve_weapon_damage_riders(barb, ogre, {}, axe, bool(not_reckless.get("crit", false)), true, not_reckless).is_empty(), P + "Rage alone doesn't trigger Frenzy")
	CombatAction.advance_combat_turn(barb, 1)
	CombatAction.activate_reckless_attack(barb)
	var first := _hit(barb, ogre, axe)
	var riders := CombatAction.resolve_weapon_damage_riders(barb, ogre, {}, axe, bool(first.get("crit", false)), true, first)
	var crit := bool(first.get("crit", false))
	check.call(riders.size() == 1 and str(riders[0].get("damage_type", "")) == "slashing" and int(riders[0].get("damage", 0)) >= (4 if crit else 2) and int(riders[0].get("damage", 0)) <= (24 if crit else 12), P + "raging and reckless, the first Strength hit adds 2d6 of the weapon's type (%s)" % str(riders))
	var second := _hit(barb, ogre, axe)
	check.call(CombatAction.resolve_weapon_damage_riders(barb, ogre, {}, axe, bool(second.get("crit", false)), true, second).is_empty(), P + "Frenzy applies only to the first hit each turn")
	CombatAction.advance_combat_turn(null, 1)
	barb.add_condition("reckless_attack", 2)
	var off_turn := _hit(barb, ogre, axe)
	check.call(CombatAction.resolve_weapon_damage_riders(barb, ogre, {}, axe, bool(off_turn.get("crit", false)), true, off_turn).is_empty(), P + "no Frenzy on someone else's turn")
	CombatAction.advance_combat_turn(barb, 1)
	barb.add_condition("reckless_attack", 2)
	var bow := DataLoader.get_item("longbow").duplicate(true)
	bow.erase("ammunition_kind") # CXM-23: this checks damage math, not ammunition; spending is covered by cxm23_checks.
	var shot := _hit(barb, ogre, bow)
	check.call(not shot.is_empty() and CombatAction.resolve_weapon_damage_riders(barb, ogre, {}, bow, bool(shot.get("crit", false)), true, shot).is_empty(), P + "a Dexterity attack doesn't trigger Frenzy")
	var rider := ClassProgression.selected_feature_effects_of_type(_make("barbarian", 9), "weapon_damage_rider").filter(func(e): return str(e.get("id", "")) == "frenzy")
	check.call(rider.size() == 1 and str(rider[0].dice_by_level["9"]) == "3d6", P + "Frenzy dice follow the Rage Damage bonus (3d6 at level 9)")


static func _draconic(check: Callable) -> void:
	var scores := {"DEX": 14, "CHA": 16, "CON": 14}
	var dragon := _make("sorcerer", 2, scores)
	var plain := _make("sorcerer", 2, scores, "fixture:sub2_none")
	seed(4242)
	var before := dragon.max_hp
	dragon.level_up()
	var dragon_gain := dragon.max_hp - before
	seed(4242)
	before = plain.max_hp
	plain.level_up()
	var plain_gain := plain.max_hp - before
	check.call(dragon.subclass_id == "draconic_sorcery" and dragon_gain == plain_gain + 3 and dragon.current_hp == dragon.max_hp, P + "reaching level 3 grants Draconic Sorcery and +3 max HP (%d vs %d)" % [dragon_gain, plain_gain])
	seed(99)
	before = dragon.max_hp
	dragon.level_up()
	dragon_gain = dragon.max_hp - before
	seed(99)
	before = plain.max_hp
	plain.level_up()
	plain_gain = plain.max_hp - before
	check.call(dragon_gain == plain_gain + 1, P + "each later Sorcerer level adds 1 more max HP (%d vs %d)" % [dragon_gain, plain_gain])
	check.call(dragon.get_ac() == 15 and plain.get_ac() == 12, P + "unarmored, Draconic AC is 10 + DEX + CHA (%d vs %d)" % [dragon.get_ac(), plain.get_ac()])
	check.call(["alter_self", "chromatic_orb", "command", "dragons_breath"].all(func(id): return id in dragon.known_spells) and "fear" not in dragon.known_spells, P + "Draconic Spells are always prepared at level 3")
	dragon.level_up()
	check.call("fear" in dragon.known_spells and "fly" in dragon.known_spells, P + "Fear and Fly join the prepared list at level 5")
	var hp := dragon.max_hp
	var reloaded := Character.new()
	reloaded.from_dict(dragon.to_dict())
	check.call(reloaded.max_hp == hp and reloaded.subclass_id == "draconic_sorcery" and reloaded.get_ac() == 15 and "fly" in reloaded.known_spells, P + "a reload keeps the max HP, AC and prepared Draconic Spells without granting them again")
	# An old save that crosses level 3 late still gets the subclass's earlier features.
	var late := _make("barbarian", 2)
	late.level = 3
	late.level_up()
	check.call(late.subclass_id == "berserker" and late.has_feature("berserker_frenzy"), P + "an auto-picked subclass backfills its level 3 features when picked later")


static func _evoker(check: Callable) -> void:
	var wiz := _make("wizard", 3)
	check.call(wiz.subclass_id.is_empty() and ClassProgression.school_spellbook_pending(wiz).is_empty(), P + "a Wizard still chooses its subclass")
	check.call(ClassProgression.choose_subclass(wiz, "evoker"), P + "a level 3 Wizard can choose Evoker")
	var owed := ClassProgression.school_spellbook_pending(wiz)
	check.call(str(owed.get("school", "")) == "evocation" and int(owed.get("pending", 0)) == 2 and int(owed.get("above_cap_allowed", -1)) == 0, P + "Evocation Savant owes two free Evocation spells (%s)" % str(owed))
	var options := ClassProgression.school_spellbook_options(wiz)
	check.call(not options.is_empty() and options.all(func(id): return str(DataLoader.get_spell(id).get("school", "")).to_lower() == "evocation" and int(DataLoader.get_spell(id).get("level", 0)) in [1, 2]), P + "the free picks list only level 1-2 Evocation spells")
	var free_picks: Array[String] = []
	for id in options:
		if free_picks.size() < 2 and id not in wiz.wizard_spellbook: free_picks.append(id)
	var book_before := wiz.wizard_spellbook.size()
	var pending_before := wiz.wizard_spellbook_pending
	check.call(not ClassProgression.choose_school_spellbook(wiz, ["mage_armor"] as Array[String]), P + "a non-Evocation spell is refused")
	check.call(ClassProgression.choose_school_spellbook(wiz, free_picks) and wiz.wizard_spellbook.size() == book_before + 2 and wiz.wizard_spellbook_pending == pending_before and int(ClassProgression.school_spellbook_pending(wiz).pending) == 0, P + "two free Evocation spells go in the spellbook without using ordinary picks")
	wiz.level_up()
	wiz.level_up()
	owed = ClassProgression.school_spellbook_pending(wiz)
	check.call(int(owed.pending) == 1 and int(owed.above_cap_allowed) == 1, P + "gaining level 3 slots owes one more free Evocation spell")
	var third: Array[String] = []
	for id in ClassProgression.school_spellbook_options(wiz):
		if int(DataLoader.get_spell(id).get("level", 0)) == 3: third.append(id)
	check.call(not third.is_empty() and ClassProgression.choose_school_spellbook(wiz, [third[0]] as Array[String]), P + "the new free pick can be a level 3 Evocation spell (%s)" % str(third))
	var reloaded := Character.new()
	reloaded.from_dict(wiz.to_dict())
	check.call(int(ClassProgression.school_spellbook_pending(reloaded).pending) == 0 and third[0] in reloaded.wizard_spellbook if not third.is_empty() else false, P + "a reload keeps the free picks recorded")
	# Potent Cantrip: a missed cantrip and a saved-against cantrip still deal half.
	var miss_target := HuntersMarkChecks.monster("sub2_far", Vector2i(1, 0))
	miss_target["armor_class"] = 99
	seed(31)
	var bolt := CombatAction.resolve_spell(wiz, miss_target, DataLoader.get_spell("fire_bolt").duplicate(true), false, {}, [], 0, 5)
	check.call(not bool(bolt.get("hit", true)) and int(miss_target.current_hp) < 200, P + "Potent Cantrip: a missed Fire Bolt still deals half damage (hp %d)" % int(miss_target.current_hp))
	var plain_wiz := _make("wizard", 3)
	var plain_target := HuntersMarkChecks.monster("sub2_far2", Vector2i(1, 0))
	plain_target["armor_class"] = 99
	seed(31)
	CombatAction.resolve_spell(plain_wiz, plain_target, DataLoader.get_spell("fire_bolt").duplicate(true), false, {}, [], 0, 5)
	check.call(int(plain_target.current_hp) == 200, P + "without Potent Cantrip a missed Fire Bolt deals nothing")


static func _other_savants(check: Callable) -> void:
	for pair in [["abjurer", "abjuration"], ["diviner", "divination"]]:
		var wiz := _make("wizard", 3)
		ClassProgression.choose_subclass(wiz, str(pair[0]))
		var owed := ClassProgression.school_spellbook_pending(wiz)
		check.call(str(owed.get("school", "")) == str(pair[1]) and int(owed.get("pending", 0)) == 2, P + "%s now owes two free %s spells" % [pair[0], pair[1]])

## Step 31 verification checks: CXM-04 (Backgrounds), CXM-62 (Nine 2024 SRD
## Species + Total-Level 3/5 Grants), and CXM-63 (Multiclassing through Total
## Level 5). Zero species-ID branches, zero script errors, zero exit leaks.
class_name Step31Checks
extends RefCounted

const BASE_SCORES := {"STR": 14, "DEX": 14, "CON": 14, "INT": 14, "WIS": 14, "CHA": 14}


static func _scores(overrides: Dictionary = {}) -> AbilityScores:
	var d := BASE_SCORES.duplicate()
	for k in overrides:
		d[k] = overrides[k]
	var s := AbilityScores.new()
	s.from_dict(d)
	return s


static func _make_char(cname: String, race_id: String, class_id: String, score_overrides: Dictionary = {}, bg_id: String = "", bg_choices: Dictionary = {}, species_choices: Dictionary = {}, origin_feat_picks: Variant = null) -> Character:
	var c := Character.new()
	var choices := ClassProgression.default_creation_choices(class_id, race_id)
	if not bg_id.is_empty():
		var taken: Array = DataLoader.get_background(bg_id).get("skills", []) + DataLoader.get_race(race_id).get("proficiencies", [])
		var contract: Dictionary = DataLoader.get_character_class(class_id).get("skill_choices", {})
		choices["skills"] = contract.get("from", []).filter(func(sk): return sk not in taken).slice(0, int(contract.get("pick", 0)))
	c.initialize(cname, race_id, class_id, _scores(score_overrides), "equipment", choices, bg_id, bg_choices, origin_feat_picks)
	if SpeciesRules.is_2024_species(race_id) or not species_choices.is_empty():
		SpeciesRules.apply_creation(c, species_choices)
	return c


static func run(_assert: Callable) -> void:
	_check_srd_2024_species(_assert)
	_check_dwarf_and_orc(_assert)
	_check_zero_species_id_branches(_assert)
	_check_backgrounds_cxm04(_assert)
	_check_multiclass_cxm63(_assert)
	_check_multiclass_earned_gate(_assert)
	_check_multiclass_druid_features(_assert)
	_check_ui_panels_no_leaks(_assert)


static func _check_srd_2024_species(_assert: Callable) -> void:
	_assert.call(DataLoader.get_load_errors().is_empty(), "Step31: DataLoader loads all species/backgrounds with zero errors: %s" % str(DataLoader.get_load_errors()))
	var expected_nine := ["dragonborn", "dwarf", "elf", "gnome", "goliath", "halfling", "human", "orc", "tiefling"]
	_assert.call(SpeciesRules.srd_2024_species_ids() == expected_nine, "Step31: all 9 SRD 2024 species load cleanly: %s" % str(SpeciesRules.srd_2024_species_ids()))
	_assert.call(bool(DataLoader.get_race("half-elf").get("legacy", false)) and bool(DataLoader.get_race("half-orc").get("legacy", false)), "Step31: legacy 2014 half-elf and half-orc remain preserved and tagged legacy")

	# Dragonborn: Gold ancestry -> Fire resistance, Breath Weapon (1d10 -> 2d10 at total level 5), Draconic Flight at total level 5.
	var db := _make_char("Goldborn", "dragonborn", "fighter", {"CON": 14}, "", {}, {"size": "medium", "lineage": "gold"})
	_assert.call("fire" in SpeciesRules.species_resistances(db) and db.has_feature("dragonborn_breath_weapon") and not db.has_feature("dragonborn_draconic_flight"), "Step31: Dragonborn level 1 has ancestry resistance + Breath Weapon, no early Draconic Flight")
	var bw1 := SpeciesRules.activate_feature(db, "dragonborn_breath_weapon", {"shape": "cone_15"})
	_assert.call(bw1.get("success", false) and bw1.get("damage") == "1d10" and bw1.get("damage_type") == "fire" and int(bw1.get("save_dc", 0)) == 8 + 2 + 2 and int(bw1.get("remaining_uses", -1)) == 1, "Step31: Dragonborn level 1 Breath Weapon deals 1d10 fire DC 12 and spends 1 PB use")
	# Level up across mixed classes (Fighter 1 -> Fighter 2 -> Wizard 1 -> Wizard 2 -> Paladin 1 = total 5)
	MulticlassRules.advance_level(db, "fighter")
	MulticlassRules.advance_level(db, "wizard")
	MulticlassRules.advance_level(db, "wizard")
	_assert.call(db.level == 4 and not db.has_feature("dragonborn_draconic_flight"), "Step31: Dragonborn total level 4 still has no early Draconic Flight")
	MulticlassRules.advance_level(db, "paladin")
	_assert.call(db.level == 5 and db.proficiency_bonus == 3 and db.has_feature("dragonborn_draconic_flight"), "Step31: Dragonborn total level 5 unlocks Draconic Flight across mixed classes")
	var bw5 := SpeciesRules.activate_feature(db, "dragonborn_breath_weapon", {"shape": "line_30x5"})
	_assert.call(bw5.get("success", false) and bw5.get("damage") == "2d10" and int(bw5.get("save_dc", 0)) == 8 + 2 + 3, "Step31: Dragonborn total level 5 Breath Weapon scales to 2d10 and DC 13")
	var flight := SpeciesRules.activate_feature(db, "dragonborn_draconic_flight")
	_assert.call(flight.get("success", false) and db.movement_speed_feet("fly") == db.movement_speed_feet("walk") and not SpeciesRules.activate_feature(db, "dragonborn_draconic_flight").get("success", true), "Step31: Dragonborn Draconic Flight grants fly=walk once per Long Rest")

	# Elf (Drow + Wood Elf): lineage overrides + total-level 3 & 5 spells across mixed classes.
	var drow := _make_char("Drowblade", "elf", "fighter", {}, "", {}, {"size": "medium", "lineage": "drow", "spellcasting_ability": "CHA", "skill": "Insight"})
	_assert.call(drow.darkvision_feet == 120 and "dancing_lights" in drow.known_spells and "faerie_fire" not in drow.known_spells and "Insight" in drow.skill_proficiencies, "Step31: Drow gets 120ft darkvision, Dancing Lights, Keen Senses skill, no early level-3 spell")
	MulticlassRules.advance_level(drow, "wizard")
	_assert.call(drow.level == 2 and "faerie_fire" not in drow.known_spells, "Step31: Drow level 2 still has no level-3 spell")
	MulticlassRules.advance_level(drow, "wizard")
	_assert.call(drow.level == 3 and "faerie_fire" in drow.known_spells and "darkness" not in drow.known_spells, "Step31: Drow total level 3 grants Faerie Fire regardless of class split")
	# Cast Faerie Fire using a spell slot first -> must NOT consume the free Long Rest cast!
	var slot_cast := SpeciesRules.cast_species_spell(drow, "faerie_fire", true, 1)
	_assert.call(slot_cast.get("success", false) and bool(slot_cast.get("used_slot", false)) and int(slot_cast.get("free_remaining", 0)) == 1, "Step31: casting species spell with a slot preserves the free Long Rest use")
	var free_cast := SpeciesRules.cast_species_spell(drow, "faerie_fire", false)
	_assert.call(free_cast.get("success", false) and not bool(free_cast.get("used_slot", true)) and int(free_cast.get("free_remaining", -1)) == 0, "Step31: free species spell cast consumes the free use")
	MulticlassRules.advance_level(drow, "fighter")
	MulticlassRules.advance_level(drow, "rogue")
	_assert.call(drow.level == 5 and "darkness" in drow.known_spells, "Step31: Drow total level 5 grants Darkness across Fighter 2/Wizard 2/Rogue 1")

	var wood := _make_char("Woodstrider", "elf", "ranger", {}, "", {}, {"size": "medium", "lineage": "wood_elf", "spellcasting_ability": "WIS", "skill": "Survival"})
	_assert.call(wood.speed == 7 and "druidcraft" in wood.known_spells, "Step31: Wood Elf gets 35ft speed (7 tiles) and Druidcraft")

	# Gnome: Forest Gnome & Rock Gnome Clockwork Devices.
	var fgnome := _make_char("ForestGnome", "gnome", "wizard", {}, "", {}, {"size": "small", "lineage": "forest", "spellcasting_ability": "INT"})
	_assert.call(SpeciesRules.effective_size(fgnome) == "small" and "minor_illusion" in fgnome.known_spells and "speak_with_animals" in fgnome.known_spells and int(fgnome.feature_uses.get("species_spell:speak_with_animals", 0)) == fgnome.proficiency_bonus, "Step31: Forest Gnome gets Minor Illusion and Speak with Animals PB/Long Rest")
	var rgnome := _make_char("RockGnome", "gnome", "wizard", {}, "", {}, {"size": "small", "lineage": "rock", "spellcasting_ability": "INT"})
	_assert.call("mending" in rgnome.known_spells and "prestidigitation" in rgnome.known_spells and rgnome.has_feature("gnome_clockwork_device"), "Step31: Rock Gnome gets Mending, Prestidigitation, and Clockwork Device")
	_assert.call(SpeciesRules.activate_feature(rgnome, "gnome_clockwork_device", {"effect": "ignite"}).get("success", false) and SpeciesRules.activate_feature(rgnome, "gnome_clockwork_device", {"effect": "music"}).get("success", false) and SpeciesRules.activate_feature(rgnome, "gnome_clockwork_device", {"effect": "toy"}).get("success", false), "Step31: Rock Gnome can create up to 3 Tiny clockwork devices")
	_assert.call(not SpeciesRules.activate_feature(rgnome, "gnome_clockwork_device", {"effect": "extra"}).get("success", true) and SpeciesRules.dismantle_clockwork_device(rgnome, 0) and SpeciesRules.activate_feature(rgnome, "gnome_clockwork_device", {"effect": "extra"}).get("success", false), "Step31: Rock Gnome 4th device refused until one is dismantled")

	# Goliath: 35ft speed, Giant Ancestry PB/LR, Large Form at total level 5 with space check.
	var gol := _make_char("CloudGiant", "goliath", "fighter", {}, "", {}, {"size": "medium", "lineage": "cloud"})
	_assert.call(gol.speed == 7 and gol.has_feature("goliath_clouds_jaunt") and int(gol.feature_uses.get("goliath_clouds_jaunt", 0)) == 2 and not gol.has_feature("goliath_large_form"), "Step31: Goliath has 35ft speed, Giant Ancestry PB pool, no early Large Form")
	var jaunt := SpeciesRules.activate_feature(gol, "goliath_clouds_jaunt")
	_assert.call(jaunt.get("success", false) and int(jaunt.get("range_feet", 0)) == 30 and int(jaunt.get("remaining_uses", -1)) == 1, "Step31: Goliath Cloud's Jaunt spends 1 PB use and returns 30ft teleport")
	for _i in 4:
		MulticlassRules.advance_level(gol, "fighter")
	_assert.call(gol.level == 5 and gol.has_feature("goliath_large_form"), "Step31: Goliath level 5 unlocks Large Form")
	var tight := SpeciesRules.activate_feature(gol, "goliath_large_form", {"has_space": false})
	_assert.call(not tight.get("success", true) and int(gol.feature_uses.get("goliath_large_form", 0)) == 1, "Step31: Goliath Large Form refuses without space and keeps its use")
	var grown := SpeciesRules.activate_feature(gol, "goliath_large_form", {"has_space": true})
	_assert.call(grown.get("success", false) and SpeciesRules.effective_size(gol) == "large" and gol.get_speed() == 9, "Step31: Goliath Large Form shifts size to Large and adds +10ft speed")

	# Halfling: Small + all 4 traits.
	var half := _make_char("Nimblefoot", "halfling", "rogue")
	_assert.call(SpeciesRules.effective_size(half) == "small" and half.has_feature("halfling_brave") and half.has_feature("halfling_luck") and half.has_feature("halfling_nimbleness") and half.has_feature("halfling_naturally_stealthy"), "Step31: Halfling grants Brave, Luck, Nimbleness, and Naturally Stealthy")

	# Human: Small size choice + Skillful + Versatile extra Origin feat + Resourceful Heroic Inspiration on Long Rest.
	var hum := _make_char("Versatile", "human", "fighter", {}, "soldier", {"abilities": {"STR": 2, "CON": 1}, "tools": ["dice_set"], "equipment": "gold"}, {"size": "small", "skill": "Stealth", "origin_feat": "alert"})
	_assert.call(SpeciesRules.effective_size(hum) == "small" and "Stealth" in hum.skill_proficiencies and hum.origin_feat == "savage_attacker" and SpeciesRules.has_species_origin_feat(hum, "alert"), "Step31: Human supports Small size, Skillful, and Versatile extra Origin feat alongside background feat")
	hum.heroic_inspiration = false
	SpeciesRules.on_long_rest(hum)
	_assert.call(hum.heroic_inspiration, "Step31: Human Resourceful grants Heroic Inspiration on Long Rest")

	# Tiefling: Size choice + Infernal legacy resistance + Thaumaturgy + level 3/5 spells.
	var tief := _make_char("Infernal", "tiefling", "warlock", {}, "", {}, {"size": "small", "lineage": "infernal", "spellcasting_ability": "CHA"})
	_assert.call(SpeciesRules.effective_size(tief) == "small" and "fire" in SpeciesRules.species_resistances(tief) and "thaumaturgy" in tief.known_spells and "fire_bolt" in tief.known_spells and "hellish_rebuke" not in tief.known_spells, "Step31: Tiefling Infernal starts with Small size, Fire resistance, Thaumaturgy, Fire Bolt")
	MulticlassRules.advance_level(tief, "sorcerer")
	MulticlassRules.advance_level(tief, "sorcerer")
	_assert.call(tief.level == 3 and "hellish_rebuke" in tief.known_spells and "darkness" not in tief.known_spells, "Step31: Tiefling total level 3 grants Hellish Rebuke across Warlock 1/Sorcerer 2")
	MulticlassRules.advance_level(tief, "warlock")
	MulticlassRules.advance_level(tief, "sorcerer")
	_assert.call(tief.level == 5 and "darkness" in tief.known_spells, "Step31: Tiefling total level 5 grants Darkness across Warlock 2/Sorcerer 3")


static func _check_dwarf_and_orc(_assert: Callable) -> void:
	# Dwarf +1 HP per total level across mixed classes (Fighter 1 -> Wizard 1 -> Rogue 1 -> Cleric 1 -> Fighter 2).
	var dwarf := _make_char("Ironbeard", "dwarf", "fighter", {"CON": 14})
	# Fighter 1: 10 + 2 (CON) + 1 (Dwarf) = 13
	_assert.call(dwarf.max_hp == 13 and "poison" in SpeciesRules.species_resistances(dwarf) and dwarf.darkvision_feet == 120, "Step31: Dwarf Fighter 1 starts with +1 Dwarven Toughness HP (13) and Poison resistance")
	# Stonecunning refuses off stone, works on stone.
	_assert.call(not SpeciesRules.activate_feature(dwarf, "dwarf_stonecunning", {"on_stone": false}).get("success", true) and SpeciesRules.activate_feature(dwarf, "dwarf_stonecunning", {"on_stone": true}).get("success", false), "Step31: Dwarf Stonecunning requires stone surface")
	# Level 2 Wizard (+4 avg + 2 CON + 1 Dwarf = +7 -> 20)
	MulticlassRules.advance_level(dwarf, "wizard", {"hp_mode": "average"})
	_assert.call(dwarf.max_hp == 20, "Step31: Dwarf +1 HP applies on secondary Wizard level (20, got %d)" % dwarf.max_hp)
	# Level 3 Rogue (+5 avg + 2 CON + 1 Dwarf = +8 -> 28)
	MulticlassRules.advance_level(dwarf, "rogue", {"hp_mode": "average"})
	_assert.call(dwarf.max_hp == 28, "Step31: Dwarf +1 HP applies on secondary Rogue level (28, got %d)" % dwarf.max_hp)
	# Level 4 Cleric (+5 avg + 2 CON + 1 Dwarf = +8 -> 36)
	MulticlassRules.advance_level(dwarf, "cleric", {"hp_mode": "average"})
	_assert.call(dwarf.max_hp == 36, "Step31: Dwarf +1 HP applies on secondary Cleric level (36, got %d)" % dwarf.max_hp)
	# Level 5 Fighter (+6 avg + 2 CON + 1 Dwarf = +9 -> 45)
	MulticlassRules.advance_level(dwarf, "fighter", {"hp_mode": "average"})
	_assert.call(dwarf.level == 5 and dwarf.max_hp == 45, "Step31: Dwarf +1 HP applies across all 5 mixed levels (45, got %d)" % dwarf.max_hp)
	# Repeated sync never double-grants Dwarf HP!
	SpeciesRules.sync_for_level(dwarf)
	_assert.call(dwarf.max_hp == 45, "Step31: repeated SpeciesRules.sync_for_level never double-grants Dwarf HP")

	# Orc: Adrenaline Rush (Dash + Temp HP = PB, PB uses per Short/Long Rest) + Relentless Endurance (zero_hp_replacement).
	var orc := _make_char("Grom", "orc", "fighter", {"CON": 14})
	_assert.call(orc.darkvision_feet == 120 and orc.has_feature("orc_adrenaline_rush") and orc.has_feature("orc_relentless_endurance"), "Step31: Orc starts with Darkvision 120ft, Adrenaline Rush, and Relentless Endurance")
	var rush1 := SpeciesRules.activate_feature(orc, "orc_adrenaline_rush")
	_assert.call(rush1.get("success", false) and bool(rush1.get("dashed", false)) and orc.temp_hp == orc.proficiency_bonus and int(rush1.get("remaining_uses", -1)) == 1, "Step31: Orc Adrenaline Rush grants Dash + Temp HP equal to PB and spends 1 use")
	var rush2 := SpeciesRules.activate_feature(orc, "orc_adrenaline_rush")
	var rush3 := SpeciesRules.activate_feature(orc, "orc_adrenaline_rush")
	_assert.call(rush2.get("success", false) and not rush3.get("success", true), "Step31: Orc Adrenaline Rush caps at PB uses before rest")
	SpeciesRules.on_short_rest(orc)
	_assert.call(int(orc.feature_uses.get("orc_adrenaline_rush", 0)) == orc.proficiency_bonus, "Step31: Orc Adrenaline Rush recovers on Short Rest")

	# Relentless Endurance via real Character.take_damage -> SharedStepExecutor.resolve_zero_hp_replacement!
	orc.temp_hp = 0
	orc.current_hp = 5
	var facts := {}
	orc.take_damage(10, false, false, facts)
	_assert.call(orc.current_hp == 1 and orc.is_alive and bool(facts.get("zero_hp_replacement_saved", false)), "Step31: Orc Relentless Endurance drops to 1 HP instead of 0 HP via zero_hp_replacement")
	# Second drop to 0 HP before Long Rest MUST NOT trigger again!
	var facts2 := {}
	orc.take_damage(5, false, false, facts2)
	_assert.call(orc.current_hp == 0 and not bool(facts2.get("zero_hp_replacement_saved", false)), "Step31: Orc Relentless Endurance does not trigger a second time before Long Rest")
	# Long Rest restores Relentless Endurance!
	orc.is_alive = true
	orc.current_hp = orc.max_hp
	SpeciesRules.on_long_rest(orc)
	orc.current_hp = 5
	var facts3 := {}
	orc.take_damage(8, false, false, facts3)
	_assert.call(orc.current_hp == 1 and bool(facts3.get("zero_hp_replacement_saved", false)), "Step31: Orc Relentless Endurance restores after Long Rest")
	# Massive damage (outright death) bypasses Relentless Endurance!
	SpeciesRules.on_long_rest(orc)
	orc.current_hp = 5
	var facts_massive := {}
	orc.take_damage(5 + orc.max_hp, false, false, facts_massive)
	_assert.call(orc.current_hp == 0 and not bool(facts_massive.get("zero_hp_replacement_saved", false)), "Step31: massive damage outright death bypasses Orc Relentless Endurance")


static func _check_zero_species_id_branches(_assert: Callable) -> void:
	# Clone elf + Dwarf max_hp_per_level + Human long_rest_heroic_inspiration under a brand-new species ID!
	var custom: Dictionary = DataLoader.get_race("elf").duplicate(true)
	custom["id"] = "fixture:step31_starborn"
	custom["name"] = "Starborn"
	custom["max_hp_per_level"] = 1
	custom["long_rest_heroic_inspiration"] = true
	custom["size_options"] = ["medium", "small"]
	DataLoader.races["fixture:step31_starborn"] = custom
	var star := _make_char("Nova", "fixture:step31_starborn", "fighter", {"CON": 14}, "", {}, {"size": "small", "lineage": "drow", "spellcasting_ability": "INT", "skill": "Perception"})
	_assert.call(SpeciesRules.effective_size(star) == "small" and star.max_hp == 13 and star.darkvision_feet == 120 and "dancing_lights" in star.known_spells, "Step31: custom renamed species ID resolves size, per-level HP, darkvision, and lineage cantrip with zero species-ID branches")
	MulticlassRules.advance_level(star, "wizard", {"hp_mode": "average"})
	MulticlassRules.advance_level(star, "wizard", {"hp_mode": "average"})
	_assert.call(star.level == 3 and star.max_hp == 27 and "faerie_fire" in star.known_spells, "Step31: custom renamed species ID resolves total-level 3 spell and per-level HP across mixed classes")
	star.heroic_inspiration = false
	SpeciesRules.on_long_rest(star)
	_assert.call(star.heroic_inspiration, "Step31: custom renamed species ID resolves Long Rest Heroic Inspiration purely from data")
	DataLoader.races.erase("fixture:step31_starborn")


static func _check_backgrounds_cxm04(_assert: Callable) -> void:
	# All 4 SRD backgrounds: +2/+1 & +1/+1/+1, Magic Initiate picks, Soldier Gaming Set, kit vs 50 GP, no legacy species ASI stacking.
	var mi_cleric_picks := {"ability": "WIS", "cantrips": ["guidance", "sacred_flame"], "spells": ["bless"]}
	var acolyte := _make_char("Acolyte", "human", "fighter", {"STR": 14, "WIS": 14, "CHA": 12}, "acolyte", {"abilities": {"WIS": 2, "CHA": 1}, "tools": [], "equipment": "equipment"}, {"size": "medium", "skill": "Stealth", "origin_feat": "alert"}, mi_cleric_picks)
	_assert.call(acolyte.background_id == "acolyte" and acolyte.ability_scores.get_permanent_score("WIS") == 16 and acolyte.ability_scores.get_permanent_score("CHA") == 13 and acolyte.ability_scores.get_permanent_score("STR") == 14 and acolyte.origin_feat == "magic_initiate|cleric" and "bless" in acolyte.known_spells, "Step31 CXM-04: Acolyte applies +2/+1 with no Human +1 stacking and fixes Magic Initiate (Cleric)")

	var mi_wizard_picks := {"ability": "INT", "cantrips": ["fire_bolt", "mage_hand"], "spells": ["shield"]}
	var sage := _make_char("Sage", "human", "fighter", {"CON": 14, "INT": 14, "WIS": 12}, "sage", {"abilities": {"CON": 1, "INT": 1, "WIS": 1}, "tools": [], "equipment": "gold"}, {"size": "medium", "skill": "Stealth", "origin_feat": "alert"}, mi_wizard_picks)
	var fighter_gold := ClassProgression.creation_starting_gold("fighter", {"equipment": "equipment"})
	_assert.call(sage.ability_scores.get_permanent_score("CON") == 15 and sage.ability_scores.get_permanent_score("INT") == 15 and sage.ability_scores.get_permanent_score("WIS") == 13 and sage.inventory.gold == fighter_gold + 50 and "shield" in sage.known_spells, "Step31 CXM-04: Sage +1/+1/+1 with 50 GP grants exact gold and Magic Initiate (Wizard)")

	var crim := _make_char("Crim", "elf", "rogue", {"DEX": 14, "INT": 14}, "criminal", {"abilities": {"DEX": 2, "INT": 1}, "tools": [], "equipment": "equipment"}, {"size": "medium", "lineage": "high_elf", "spellcasting_ability": "INT", "skill": "Insight"})
	_assert.call(crim.origin_feat == "alert" and crim.ability_scores.get_permanent_score("DEX") == 16 and crim.ability_scores.get_permanent_score("INT") == 15 and "Stealth" in crim.skill_proficiencies, "Step31 CXM-04: Criminal applies +2/+1 with no legacy Elf +2 DEX/+1 INT stacking and grants Alert")

	var sold := _make_char("Sold", "human", "wizard", {"STR": 14, "CON": 14}, "soldier", {"abilities": {"STR": 2, "CON": 1}, "tools": ["dragonchess_set"], "equipment": "equipment"}, {"size": "medium", "skill": "Athletics", "origin_feat": "alert"})
	_assert.call(sold.origin_feat == "savage_attacker" and "dragonchess_set" in sold.tool_proficiencies and sold.inventory.count_item("dragonchess_set") == 1, "Step31 CXM-04: Soldier matches chosen Gaming Set in proficiencies and kit A")
	# Double-initialize guard (no double-grant on stale confirm).
	var snap_before := JSON.stringify(sold.to_dict())
	sold.initialize("Dup", "human", "wizard", _scores(), "equipment", {}, "soldier", {"abilities": {"STR": 2, "CON": 1}, "tools": ["dice_set"], "equipment": "gold"})
	_assert.call(JSON.stringify(sold.to_dict()) == snap_before, "Step31 CXM-04: confirmed character refuses re-initialization and never double-grants")


static func _check_multiclass_cxm63(_assert: Callable) -> void:
	# 1. Permanent-13 entry gate (all & any, current & new class, existing class after score drop).
	var low_int := _make_char("LowIntFighter", "dwarf", "fighter", {"STR": 14, "DEX": 10, "INT": 12})
	_assert.call(not MulticlassRules.prerequisite_error(low_int, "wizard").is_empty() and not MulticlassRules.advance_level(low_int, "wizard").get("success", true), "Step31 CXM-63: Fighter with INT 12 cannot multiclass into Wizard")
	var low_primary := _make_char("WeakFighter", "dwarf", "fighter", {"STR": 12, "DEX": 12, "INT": 16})
	_assert.call(not MulticlassRules.prerequisite_error(low_primary, "wizard").is_empty(), "Step31 CXM-63: Fighter with STR 12 & DEX 12 fails current-class any-13 gate when entering Wizard")
	var dex_fighter := _make_char("DexFighter", "dwarf", "fighter", {"STR": 10, "DEX": 14, "INT": 14})
	_assert.call(MulticlassRules.prerequisite_error(dex_fighter, "wizard").is_empty(), "Step31 CXM-63: Fighter with DEX 14 satisfies Fighter any(STR/DEX) 13 gate")
	var half_pal := _make_char("HalfPal", "dwarf", "fighter", {"STR": 14, "CHA": 12})
	_assert.call(not MulticlassRules.prerequisite_error(half_pal, "paladin").is_empty(), "Step31 CXM-63: Paladin requires ALL of STR 13 and CHA 13")
	# Existing class remains advanceable even if score drops below 13!
	dex_fighter.ability_scores.set_score("DEX", 10)
	_assert.call(MulticlassRules.prerequisite_error(dex_fighter, "fighter").is_empty() and MulticlassRules.advance_level(dex_fighter, "fighter").get("success", false), "Step31 CXM-63: already-owned class remains advanceable even after score drops below 13")

	# 2. Restricted proficiencies, NO starting gear, NO gold, NO extra saving throw proficiencies.
	var wiz := _make_char("WizToFighter", "human", "wizard", {"STR": 14, "INT": 14})
	var gear_before := wiz.inventory.backpack.size()
	var gold_before := wiz.inventory.gold
	var saves_before := wiz.saving_throw_proficiencies.duplicate()
	var adv := MulticlassRules.advance_level(wiz, "fighter")
	_assert.call(adv.get("success", false) and "medium" in wiz.armor_proficiencies and "shields" in wiz.armor_proficiencies and "heavy" not in wiz.armor_proficiencies and "martial" in wiz.weapon_proficiencies, "Step31 CXM-63: Wizard->Fighter grants restricted light/medium/shields/martial proficiencies (no heavy)")
	_assert.call(wiz.inventory.backpack.size() == gear_before and wiz.inventory.gold == gold_before and wiz.saving_throw_proficiencies == saves_before, "Step31 CXM-63: secondary class grants zero starting gear, zero gold, and zero saving throw proficiencies")

	# 3. Combined Spellcasting (Full + Half round-up) + per-class Hit Dice through total level 5.
	var gish := _make_char("Gish", "human", "wizard", {"STR": 14, "INT": 14, "CHA": 14})
	MulticlassRules.advance_level(gish, "wizard") # Wiz 2
	MulticlassRules.advance_level(gish, "paladin") # Wiz 2 / Pal 1 -> CL 2 + ceil(1/2)=1 = 3 -> 4/2
	_assert.call(gish.level == 3 and gish.spell_slots == {"1": 4, "2": 2}, "Step31 CXM-63: Wizard 2 / Paladin 1 has combined caster level 3 slots (4x1st, 2x2nd): %s" % str(gish.spell_slots))
	MulticlassRules.advance_level(gish, "paladin") # Wiz 2 / Pal 2 -> CL 2 + ceil(2/2)=1 = 3 -> 4/2
	MulticlassRules.advance_level(gish, "paladin") # Wiz 2 / Pal 3 -> CL 2 + ceil(3/2)=2 = 4 -> 4/3
	_assert.call(gish.level == 5 and gish.spell_slots == {"1": 4, "2": 3}, "Step31 CXM-63: Wizard 2 / Paladin 3 has combined caster level 4 slots (4x1st, 3x2nd): %s" % str(gish.spell_slots))
	_assert.call(HitDiceRules.remaining_pool(gish, "wizard") == 2 and HitDiceRules.remaining_pool(gish, "paladin") == 3 and int(gish.hit_dice_pools["wizard"]["die_size"]) == 6 and int(gish.hit_dice_pools["paladin"]["die_size"]) == 10, "Step31 CXM-63: per-class Hit Dice pools track 2d6 Wizard + 3d10 Paladin separately")
	# Secondary Paladin level 3 subclass choice!
	var pal_subs := DataLoader.get_subclasses_for_class("paladin")
	if not pal_subs.is_empty():
		_assert.call(MulticlassRules.choose_subclass(gish, "paladin", str(pal_subs[0]["id"])) and MulticlassRules.secondary_subclass_id(gish, "paladin") == str(pal_subs[0]["id"]), "Step31 CXM-63: secondary class chooses subclass at secondary class level 3")

	# 4. Mixed Ordinary + Pact Magic (Wizard 3 / Warlock 2).
	var lockwiz := _make_char("LockWiz", "human", "wizard", {"INT": 14, "CHA": 14})
	MulticlassRules.advance_level(lockwiz, "wizard")
	MulticlassRules.advance_level(lockwiz, "wizard")
	MulticlassRules.advance_level(lockwiz, "warlock")
	MulticlassRules.advance_level(lockwiz, "warlock")
	_assert.call(lockwiz.level == 5 and lockwiz.spell_slots == {"1": 4, "2": 2} and lockwiz.pact_spell_slots == {"1": 2}, "Step31 CXM-63: Wizard 3 / Warlock 2 keeps ordinary slots {1:4,2:2} and Pact slots {1:2} separate: ord=%s pact=%s" % [str(lockwiz.spell_slots), str(lockwiz.pact_spell_slots)])

	# 5. Non-stacking Extra Attack (Fighter 5 / Barbarian 5 -> extra_attacks == 1, NOT 2).
	var mart := _make_char("DualMartial", "human", "fighter", {"STR": 16, "CON": 14})
	for _i in 4: MulticlassRules.advance_level(mart, "fighter")
	for _i in 5: MulticlassRules.advance_level(mart, "barbarian")
	_assert.call(mart.level == 10 and mart.extra_attacks == 1, "Step31 CXM-63: Extra Attack from Fighter 5 + Barbarian 5 does not stack (extra_attacks=%d)" % mart.extra_attacks)

	# 6. Non-stacking Unarmored Base AC (Barbarian 1 / Monk 1 -> 10+DEX+CON or 10+DEX+WIS = 15, NOT 18).
	var unarm := _make_char("BarbMonk", "dwarf", "barbarian", {"STR": 14, "DEX": 14, "CON": 16, "WIS": 16})
	unarm.inventory.unequip(Inventory.Slot.BODY)
	unarm.inventory.unequip(Inventory.Slot.SHIELD)
	MulticlassRules.advance_level(unarm, "monk")
	_assert.call(unarm.get_ac() == 15, "Step31 CXM-63: Barbarian + Monk Unarmored Defense do not stack (expected 15, got %d)" % unarm.get_ac())

	# 7. Save/load round-trip retains all multiclass + species entitlements with zero validation errors and zero replay.
	var live_dto: Dictionary = lockwiz.to_dict()
	var dto: Dictionary = JSON.parse_string(JSON.stringify(live_dto))
	var val_errs := [
		Character.saved_class_levels_error(dto),
		HitDiceRules.saved_state_error(dto),
		Character.saved_pact_spell_slots_error(live_dto),
		ClassProgression.saved_choices_error(dto),
		SpeciesRules.saved_error(dto),
		MulticlassRules.saved_error(dto),
	].filter(func(e): return not str(e).is_empty())
	_assert.call(val_errs.is_empty(), "Step31 CXM-63: multiclass save DTO passes all save validators: %s" % str(val_errs))
	var restored := Character.new()
	restored.from_dict(dto)
	MulticlassRules.sync_after_restore(restored)
	_assert.call(restored.level == 5 and restored.class_levels == {"wizard": 3, "warlock": 2} and restored.spell_slots == {"1": 4, "2": 2} and restored.pact_spell_slots == {"1": 2} and restored.max_hp == lockwiz.max_hp and HitDiceRules.remaining_pool(restored, "warlock") == 2, "Step31 CXM-63: save/load round-trip retains class levels, Hit Dice, ordinary & Pact slots, and HP without replaying grants")


static func _check_multiclass_druid_features(_assert: Callable) -> void:
	# Druid features key off Druid levels, not the first class.
	var fd := _make_char("FighterDruid", "human", "fighter", {"STR": 14, "WIS": 14})
	MulticlassRules.advance_level(fd, "druid")
	MulticlassRules.advance_level(fd, "druid")
	_assert.call(fd.class_id == "fighter" and fd.get_class_level("druid") == 2 and fd.has_feature("druid_wild_shape"), "Step31 multiclass Druid: Fighter 1 / Druid 2 has Wild Shape")
	var options := DruidRules.eligible_form_options(fd)
	_assert.call(not options.is_empty(), "Step31 multiclass Druid: a non-Druid-first character gets Wild Shape form options")
	var learned := false
	for form in options:
		if DruidRules.learn_form(fd, str(form.get("id", ""))):
			learned = true
			break
	var known := DruidRules.known_form_ids(fd)
	var shaped := DruidRules.validate_form(fd, known[0]) if not known.is_empty() else {}
	_assert.call(learned and bool(shaped.get("success", false)), "Step31 multiclass Druid: can learn a form and Wild Shape into it (%s)" % str(shaped.get("message", "")))
	var loaded := Character.new()
	loaded.from_dict(JSON.parse_string(JSON.stringify(fd.to_dict())))
	_assert.call(DruidRules.known_form_ids(loaded) == known and ClassProgression.saved_choices_error(JSON.parse_string(JSON.stringify(fd.to_dict()))).is_empty(), "Step31 multiclass Druid: known forms survive save and load")


static func _check_multiclass_earned_gate(_assert: Callable) -> void:
	# Playtest regression: level-1 Goliath Sorcerer with WIS >= 13 and no earned level-up
	# must be refused by gated advance_level and must not see an active MulticlassAdvanceButton.
	var gol_sorc := _make_char("GoliathSorc", "goliath", "sorcerer", {"WIS": 14, "CHA": 16}, "", {}, {"size": "medium", "lineage": "cloud"})
	var hp_before := gol_sorc.max_hp
	_assert.call(gol_sorc.level == 1 and gol_sorc.pending_level_ups == 0, "Step31 Gate: new Goliath Sorcerer starts at level 1 with 0 pending level-ups")
	var blocked := MulticlassRules.advance_level(gol_sorc, "cleric", {"require_earned_opportunity": true})
	_assert.call(not bool(blocked.get("success", true)) and gol_sorc.level == 1 and gol_sorc.max_hp == hp_before and gol_sorc.class_levels.is_empty(), "Step31 Gate: advance_level with require_earned_opportunity refuses when pending_level_ups == 0 without mutating character")

	var panel := ClassTraining.new()
	panel.configure(gol_sorc, func(): pass)
	_assert.call(panel.find_child("MulticlassAdvanceButton", true, false) == null and panel.find_child("MulticlassClassPicker", true, false) == null, "Step31 Gate: ClassTraining hides MulticlassAdvanceButton when pending_level_ups == 0")

	# Grant 1 earned level-up, verify persistence + SaveManager validation, then spend it once.
	gol_sorc.grant_pending_level_up(1)
	_assert.call(gol_sorc.pending_level_ups == 1, "Step31 Gate: grant_pending_level_up(1) sets pending_level_ups to 1")
	var live_dto := gol_sorc.to_dict()
	var dto: Dictionary = JSON.parse_string(JSON.stringify(live_dto))
	_assert.call(int(dto.get("pending_level_ups", -1)) == 1 and SaveManager._validate_character_data(dto, 0).is_empty(), "Step31 Gate: pending_level_ups serializes cleanly and passes SaveManager validation")
	var legacy_dto := dto.duplicate(true)
	legacy_dto.erase("pending_level_ups")
	_assert.call(SaveManager._validate_character_data(legacy_dto, 0).is_empty(), "Step31 Gate: legacy save omitting pending_level_ups remains valid")
	var bad_neg := dto.duplicate(true)
	bad_neg["pending_level_ups"] = -1
	var bad_hi := dto.duplicate(true)
	bad_hi["pending_level_ups"] = 21
	_assert.call(not SaveManager._validate_character_data(bad_neg, 0).is_empty() and not SaveManager._validate_character_data(bad_hi, 0).is_empty(), "Step31 Gate: SaveManager rejects tampered negative or >20 pending_level_ups")
	var restored := Character.new()
	restored.from_dict(dto)
	_assert.call(restored.pending_level_ups == 1, "Step31 Gate: Character.from_dict restores pending_level_ups")
	var legacy_restored := Character.new()
	legacy_restored.from_dict(legacy_dto)
	_assert.call(legacy_restored.pending_level_ups == 0, "Step31 Gate: legacy save without pending_level_ups restores to 0")

	panel.configure(gol_sorc, func(): pass)
	_assert.call(panel.find_child("MulticlassAdvanceButton", true, false) != null and panel.find_child("MulticlassEarnedLabel", true, false) != null, "Step31 Gate: ClassTraining exposes MulticlassAdvanceButton once an earned level-up is granted")
	panel.free()

	var ok := MulticlassRules.advance_level(gol_sorc, "cleric", {"require_earned_opportunity": true})
	_assert.call(bool(ok.get("success", false)) and gol_sorc.level == 2 and gol_sorc.class_levels == {"sorcerer": 1, "cleric": 1} and gol_sorc.pending_level_ups == 0, "Step31 Gate: spending earned level-up advances into Cleric 1 / Sorcerer 1 and decrements pending_level_ups to 0")
	var blocked2 := MulticlassRules.advance_level(gol_sorc, "cleric", {"require_earned_opportunity": true})
	_assert.call(not bool(blocked2.get("success", true)) and gol_sorc.level == 2, "Step31 Gate: second gated advance is refused once pending_level_ups returns to 0")

	# Multiclassed character calling level_up() earns a pending level-up instead of dropping the milestone.
	gol_sorc.level_up()
	_assert.call(gol_sorc.pending_level_ups == 1 and gol_sorc.level == 2, "Step31 Gate: Character.level_up() on multiclassed character grants a pending level-up")


static func _check_ui_panels_no_leaks(_assert: Callable) -> void:
	# Instantiate ClassTraining panel, configure on a multiclassed 2024 species character, verify controls, then free cleanly!
	var hero := _make_char("PanelHero", "dragonborn", "fighter", {"STR": 14, "INT": 14}, "", {}, {"size": "medium", "lineage": "gold"})
	MulticlassRules.advance_level(hero, "wizard")
	var panel := ClassTraining.new()
	panel.configure(hero, func(): pass)
	var summary := panel.find_child("MulticlassSummary", true, false)
	var sp_summary := panel.find_child("SpeciesTraitsSummary", true, false)
	_assert.call(summary != null and sp_summary != null and panel.find_child("MulticlassAdvanceButton", true, false) == null, "Step31 UI: ClassTraining shows MulticlassSummary and SpeciesTraitsSummary while hiding MulticlassAdvanceButton without earned level-ups")
	hero.grant_pending_level_up(1)
	panel.configure(hero, func(): pass)
	var picker := panel.find_child("MulticlassClassPicker", true, false)
	var adv_btn := panel.find_child("MulticlassAdvanceButton", true, false)
	_assert.call(picker != null and adv_btn != null, "Step31 UI: ClassTraining builds MulticlassClassPicker and MulticlassAdvanceButton when pending_level_ups > 0")
	_assert.call(picker != null and str(picker.get_item_metadata(picker.selected)) == hero.class_id, "Step31 UI: earned level-up picker defaults to the character's own class, not the alphabetically first class")
	panel.free()

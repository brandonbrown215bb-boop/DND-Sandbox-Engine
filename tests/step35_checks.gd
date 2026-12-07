## Step 35 checks (CXM-15 POSTHIT + CXM-18 DEFLECT):
## Verifies generic data-driven post_hit_cast / post_hit_rider, Divine/Searing/Shining Smite,
## Ensnaring Strike, Paladin free Smite, Pact-only Eldritch Smite, Monk Deflect Attacks
## (reduction, 0-damage gate, sight/Total Cover/5ft/60ft/WIS DC/2xMA+DEX triggering type),
## Goliath Stone's Endurance shared incoming Reaction window, and renamed-copy ADR-0018 proofs.
class_name Step35Checks
extends RefCounted

const P := "Step 35: "


static func _char(name_str: String, race_id: String, class_id: String, scores: Dictionary, target_level: int = 1) -> Character:
	var s := AbilityScores.new()
	s.from_dict(scores)
	var c := Character.new()
	c.initialize(name_str, race_id, class_id, s)
	c.character_id = "step35_%s_%d" % [name_str.to_lower().replace(" ", "_"), c.get_instance_id()]
	while c.level < target_level:
		c.level_up()
	c.reaction_available = true
	return c


static func _foe(name_str: String, hp: int = 200, creature_type: String = "humanoid", size: String = "medium", pos: Vector2i = Vector2i(1, 0)) -> Dictionary:
	return {
		"id": "step35_%s_%d" % [name_str.to_lower().replace(" ", "_"), randi()],
		"name": name_str,
		"current_hp": hp,
		"max_hp": hp,
		"armor_class": 1,
		"is_alive": true,
		"creature_type": creature_type,
		"size": size,
		"hex_position": pos,
		"conditions": {},
		"saving_throw_bonuses": {"STR": 0, "DEX": 0, "CON": 0, "INT": 0, "WIS": 0, "CHA": 0},
	}


static func _grid_with_tiles(coords: Array[Vector2i], tile_props: Dictionary = {}) -> HexGrid:
	var grid := HexGrid.new()
	for coord in coords:
		var tile := HexTile.new()
		tile.coord = coord
		if tile_props.has(coord):
			tile.custom_properties = tile_props[coord].duplicate(true)
		grid.tiles[coord] = tile
	return grid


static func run(_assert: Callable) -> void:
	_check_post_hit_data_and_unconditional_refusal(_assert)
	_check_divine_smite_and_free_cast(_assert)
	_check_searing_shining_ensnaring(_assert)
	_check_eldritch_smite_pact_only(_assert)
	_check_deflect_attacks(_assert)
	_check_stones_endurance_shared_window(_assert)
	_check_adr0018_renamed_copies(_assert)
	print("STEP35_CHECKS_COMPLETE")


static func _check_post_hit_data_and_unconditional_refusal(check: Callable) -> void:
	for spell_id in ["divine_smite", "searing_smite", "shining_smite", "ensnaring_strike"]:
		var spell := DataLoader.get_spell(spell_id)
		check.call(SharedSpell.uses(spell) and SharedSpell.is_post_hit_cast(spell) and SharedSpell.content_error(spell).is_empty(), P + "%s is a valid shared post_hit_cast spell (%s)" % [spell_id, SharedSpell.content_error(spell)])
	var paladin := _char("Unconditional Paladin", "human", "paladin", {"STR": 16, "DEX": 10, "CON": 14, "INT": 10, "WIS": 10, "CHA": 16}, 3)
	paladin.spell_slots["1"] = 2
	var foe := _foe("Dummy")
	var direct := CombatAction.resolve_spell(paladin, foe, DataLoader.get_spell("divine_smite").duplicate(true), false, {}, [], 1, 0)
	check.call(not bool(direct.get("success", true)) and int(foe.current_hp) == 200 and int(paladin.spell_slots["1"]) == 2, P + "unconditional Divine Smite cast without a hit is refused and spends no slot")
	var miss_ctx := {"hit": false, "crit": false, "attacker": paladin, "target": foe, "weapon_data": DataLoader.get_item("longsword").duplicate(true)}
	var on_miss := CombatAction.resolve_post_hit_cast(paladin, foe, DataLoader.get_spell("divine_smite"), miss_ctx, {"slot_level": 1})
	check.call(not bool(on_miss.get("success", true)) and str(on_miss.get("reason", "")) == "no_qualifying_hit" and int(paladin.spell_slots["1"]) == 2, P + "post_hit_cast refuses on a missed attack without spending a slot")
	var ranged_ctx := {"hit": true, "crit": false, "attacker": paladin, "target": foe, "weapon_data": DataLoader.get_item("shortbow").duplicate(true)}
	var on_ranged := CombatAction.resolve_post_hit_cast(paladin, foe, DataLoader.get_spell("divine_smite"), ranged_ctx, {"slot_level": 1})
	check.call(not bool(on_ranged.get("success", true)) and str(on_ranged.get("reason", "")) == "non_qualifying_attack" and int(paladin.spell_slots["1"]) == 2, P + "melee_or_unarmed Divine Smite refuses a ranged weapon hit without spending a slot")


static func _check_divine_smite_and_free_cast(check: Callable) -> void:
	var paladin := _char("Smite Paladin", "human", "paladin", {"STR": 16, "DEX": 10, "CON": 14, "INT": 10, "WIS": 10, "CHA": 16}, 5)
	paladin.spell_slots = {"1": 2, "2": 1}
	var undead := _foe("Skeleton", 300, "undead")
	var sword := DataLoader.get_item("longsword").duplicate(true)
	sword["attack_bonus_override"] = 100
	sword["attack_distance"] = 1
	# Free 1/LR Paladin's Smite via weapon attack post_hit_cast decision
	var free_hit := {}
	for _attempt in 20:
		free_hit = CombatAction.resolve_weapon_attack(paladin, undead, sword, true, false, {
			"post_hit_cast": {"spell_id": "divine_smite", "free_cast": true, "slot_level": 1}
		})
		if bool(free_hit.get("hit", false)):
			break
	check.call(bool(free_hit.get("hit", false)) and bool(free_hit.get("post_hit_cast", {}).get("success", false)) and int(paladin.spell_slots["1"]) == 2 and not paladin.has_free_spell_cast("divine_smite"), P + "Paladin free 1/LR Divine Smite joins hit without spending a slot")
	var has_radiant_comp: bool = free_hit.get("damage_components", []).any(func(c): return str(c.get("type", "")) == "radiant" and int(c.get("hit_occurrence_id", 0)) == int(free_hit.get("damage_occurrence_id", -1)))
	check.call(has_radiant_comp, P + "Divine Smite damage joins the same hit with radiant type and hit provenance")
	# Repeated free cast refuses
	var repeat_free := CombatAction.resolve_post_hit_cast(paladin, undead, DataLoader.get_spell("divine_smite"), {"hit": true, "crit": false, "attacker": paladin, "target": undead, "weapon_data": sword}, {"free_cast": true})
	check.call(not bool(repeat_free.get("success", true)) and str(repeat_free.get("reason", "")) == "no_free_cast", P + "second free Divine Smite refuses before Long Rest")
	# Crit + slot 2 + Undead => (2 + 1 + 1) * 2 = 8d8 radiant
	var crit_smite := CombatAction.resolve_post_hit_cast(paladin, undead, DataLoader.get_spell("divine_smite"), {"hit": true, "crit": true, "attacker": paladin, "target": undead, "weapon_data": sword}, {"slot_level": 2})
	check.call(bool(crit_smite.get("success", false)) and str(crit_smite.get("damage_formula", "")) == "8d8" and str(crit_smite.get("damage_type", "")) == "radiant" and int(paladin.spell_slots["2"]) == 0, P + "crit upcast Divine Smite against Undead doubles to 8d8 radiant and spends slot 2")


static func _check_searing_shining_ensnaring(check: Callable) -> void:
	var paladin := _char("Elemental Paladin", "human", "paladin", {"STR": 16, "DEX": 10, "CON": 14, "INT": 10, "WIS": 10, "CHA": 16}, 5)
	paladin.spell_slots = {"1": 2, "2": 2}
	var sword := DataLoader.get_item("longsword").duplicate(true)
	var foe1 := _foe("Bandit A", 200)
	# Searing Smite on crit: slot 2 => base 1d6 + 1d6 upcast = 2d6, doubled on crit => 4d6 fire; recurring tick stays independent
	var searing := CombatAction.resolve_post_hit_cast(paladin, foe1, DataLoader.get_spell("searing_smite"), {"hit": true, "crit": true, "attacker": paladin, "target": foe1, "weapon_data": sword}, {"slot_level": 2})
	check.call(bool(searing.get("success", false)) and str(searing.get("damage_formula", "")) == "4d6" and str(searing.get("damage_type", "")) == "fire" and CombatAction.has_condition(foe1, "ignited") and int(paladin.spell_slots["2"]) == 1, P + "Searing Smite doubles initial fire dice on crit (4d6) and keeps independent ignited tick")
	# Shining Smite on melee hit: 2d6 radiant + outlined
	var foe2 := _foe("Bandit B", 200)
	var shining := CombatAction.resolve_post_hit_cast(paladin, foe2, DataLoader.get_spell("shining_smite"), {"hit": true, "crit": false, "attacker": paladin, "target": foe2, "weapon_data": sword}, {"slot_level": 2})
	check.call(bool(shining.get("success", false)) and str(shining.get("damage_formula", "")) == "2d6" and str(shining.get("damage_type", "")) == "radiant" and CombatAction.has_condition(foe2, "outlined") and int(paladin.spell_slots["2"]) == 0, P + "Shining Smite deals 2d6 radiant and applies outlined condition")
	# Ensnaring Strike: qualifies on ranged weapon hit, refuses unarmed strike, applies independent restrained + tick
	var ranger := _char("Ensnaring Ranger", "human", "ranger", {"STR": 12, "DEX": 16, "CON": 14, "INT": 10, "WIS": 16, "CHA": 10}, 5)
	ranger.spell_slots = {"1": 2}
	var bow := DataLoader.get_item("shortbow").duplicate(true)
	var unarmed := {"id": "unarmed_strike", "type": "unarmed", "damage": "1", "damage_type": "bludgeoning"}
	var foe3 := _foe("Orc", 200)
	foe3["saving_throw_bonuses"]["STR"] = -100
	var ensnare_unarmed := CombatAction.resolve_post_hit_cast(ranger, foe3, DataLoader.get_spell("ensnaring_strike"), {"hit": true, "crit": false, "attacker": ranger, "target": foe3, "weapon_data": unarmed}, {"slot_level": 1})
	check.call(not bool(ensnare_unarmed.get("success", true)) and int(ranger.spell_slots["1"]) == 2, P + "Ensnaring Strike refuses unarmed strike without spending slot")
	var ensnare_bow := CombatAction.resolve_post_hit_cast(ranger, foe3, DataLoader.get_spell("ensnaring_strike"), {"hit": true, "crit": false, "attacker": ranger, "target": foe3, "weapon_data": bow}, {"slot_level": 1})
	check.call(bool(ensnare_bow.get("success", false)) and CombatAction.has_condition(foe3, "restrained") and int(ranger.spell_slots["1"]) == 1, P + "Ensnaring Strike works on ranged weapon hit and applies Restrained")


static func _check_eldritch_smite_pact_only(check: Callable) -> void:
	var warlock := _char("Pact Smiter", "human", "warlock", {"STR": 14, "DEX": 12, "CON": 14, "INT": 10, "WIS": 10, "CHA": 16}, 5)
	var chosen_inv: Array[String] = ["pact_of_the_blade", "armor_of_shadows", "fiendish_vigor", "thirsting_blade", "eldritch_smite"]
	WarlockRules.choose_invocations(warlock, chosen_inv)
	warlock.inventory.add_item("longsword")
	warlock.inventory.equip(Inventory.Slot.WEAPON, "longsword")
	WarlockRules.bond_pact_weapon(warlock)
	var sword := DataLoader.get_item("longsword").duplicate(true)
	var bow := DataLoader.get_item("shortbow").duplicate(true)
	var foe := _foe("Ogre", 300, "giant", "large")
	# Multiclass scenario: ordinary slots ONLY (0 pact slots) => MUST REFUSE!
	warlock.class_levels = {"warlock": 5, "wizard": 2}
	warlock.level = 7  # allocation must sum to total level or get_class_level() refuses it
	warlock.spell_slots = {"1": 3}
	warlock.pact_spell_slots = {"3": 0}
	var ord_only := CombatAction.resolve_eldritch_smite(warlock, foe, -1, {"hit": true, "crit": false, "attacker": warlock, "target": foe, "weapon_data": sword})
	check.call(not bool(ord_only.get("success", true)) and str(ord_only.get("reason", "")) == "no_pact_slot" and int(warlock.spell_slots["1"]) == 3, P + "Eldritch Smite refuses ordinary spell slots when no Pact slots remain")
	# Non-qualifying hit (miss and non-pact weapon) => refuses without spending Pact slot
	warlock.pact_spell_slots = {"3": 2}
	var miss_es := CombatAction.resolve_eldritch_smite(warlock, foe, 3, {"hit": false, "crit": false, "attacker": warlock, "target": foe, "weapon_data": sword})
	var bow_es := CombatAction.resolve_eldritch_smite(warlock, foe, 3, {"hit": true, "crit": false, "attacker": warlock, "target": foe, "weapon_data": bow})
	check.call(not bool(miss_es.get("success", true)) and not bool(bow_es.get("success", true)) and int(warlock.pact_spell_slots["3"]) == 2, P + "Eldritch Smite refuses miss or non-pact weapon hit without spending Pact slot")
	# Qualifying crit hit with Pact slot 3 => (1 + 3) * 2 = 8d8 force, knocks Large foe Prone, spends Pact slot only
	var crit_es := CombatAction.resolve_eldritch_smite(warlock, foe, 3, {"hit": true, "crit": true, "attacker": warlock, "target": foe, "weapon_data": sword})
	check.call(bool(crit_es.get("success", false)) and str(crit_es.get("damage_formula", "")) == "8d8" and str(crit_es.get("damage_type", "")) == "force" and bool(crit_es.get("knocked_prone", false)) and CombatAction.has_condition(foe, "prone") and int(warlock.pact_spell_slots["3"]) == 1 and int(warlock.spell_slots["1"]) == 3, P + "Eldritch Smite crit spends Pact slot only, doubles to 8d8 force, and knocks Large target Prone")
	# Gargantuan target is NOT knocked prone
	var titan := _foe("Kraken", 500, "monstrosity", "gargantuan")
	var garg_es := CombatAction.resolve_eldritch_smite(warlock, titan, 3, {"hit": true, "crit": false, "attacker": warlock, "target": titan, "weapon_data": sword})
	check.call(bool(garg_es.get("success", false)) and str(garg_es.get("damage_formula", "")) == "4d8" and not bool(garg_es.get("knocked_prone", true)) and not CombatAction.has_condition(titan, "prone"), P + "Eldritch Smite deals 4d8 force to Gargantuan target without knocking it Prone")


static func _check_deflect_attacks(check: Callable) -> void:
	var monk := _char("Deflect Monk", "human", "monk", {"STR": 10, "DEX": 16, "CON": 14, "INT": 10, "WIS": 16, "CHA": 10}, 5)
	monk.base_ac = -100
	monk.max_hp = 200
	monk.current_hp = 200
	var attacker := _char("Archer", "human", "fighter", {"STR": 14, "DEX": 14, "CON": 12, "INT": 10, "WIS": 10, "CHA": 10}, 1)
	# 1. Non-zero remaining damage: reduces damage, spends Reaction, but 0-damage gate refuses redirect & spends 0 Focus
	var focus_before := monk.get_focus_points()
	var heavy_hit := {}
	for _attempt in 20:
		monk.reaction_available = true
		heavy_hit = CombatAction.resolve_weapon_attack(attacker, monk, {"damage": "100", "damage_type": "piercing", "attack_bonus_override": 100}, true, false, {"deflect_attacks": true})
		if bool(heavy_hit.get("hit", false)):
			break
	check.call(bool(heavy_hit.get("hit", false)) and not bool(heavy_hit.get("deflected", true)) and not monk.reaction_available and int(heavy_hit.get("damage", 100)) < 100, P + "Deflect Attacks reduces heavy hit damage by 1d10+DEX+level and spends Reaction")
	var victim := _foe("Target", 100, "humanoid", "medium", Vector2i(1, 0))
	victim["saving_throw_bonuses"]["DEX"] = -100
	var refused_nonzero := CombatAction.resolve_deflect_redirect(monk, victim, "piercing", {"reduced_to_zero": false, "remaining_damage": 50})
	check.call(not bool(refused_nonzero.get("success", true)) and str(refused_nonzero.get("reason", "")) == "not_reduced_to_zero" and monk.get_focus_points() == focus_before, P + "Deflect redirect refuses when damage was not reduced to 0 and spends no Focus")

	# 2. Reduced to 0: spatial gates (Total Cover, Sight, 5ft melee / 60ft ranged) refuse without spending Focus
	var coords: Array[Vector2i] = []
	for x in range(0, 15):
		coords.append(Vector2i(x, 0))
	var cover_grid := _grid_with_tiles(coords, {Vector2i(1, 0): {"cover": "total"}})
	var cover_refused := CombatAction.resolve_deflect_redirect(monk, victim, "piercing", {
		"reduced_to_zero": true, "is_ranged": true, "grid": cover_grid, "origin": Vector2i(0, 0), "target_position": Vector2i(2, 0)
	})
	check.call(not bool(cover_refused.get("success", true)) and str(cover_refused.get("reason", "")) == "total_cover" and monk.get_focus_points() == focus_before, P + "Deflect redirect refuses Total Cover target and spends no Focus")

	var sight_grid := _grid_with_tiles(coords, {Vector2i(1, 0): {"blocks_sight": true}})
	var sight_refused := CombatAction.resolve_deflect_redirect(monk, victim, "piercing", {
		"reduced_to_zero": true, "is_ranged": true, "grid": sight_grid, "origin": Vector2i(0, 0), "target_position": Vector2i(2, 0), "can_see": false
	})
	check.call(not bool(sight_refused.get("success", true)) and monk.get_focus_points() == focus_before, P + "Deflect redirect refuses unseen target and spends no Focus")

	var open_grid := _grid_with_tiles(coords)
	var melee_far := CombatAction.resolve_deflect_redirect(monk, victim, "slashing", {
		"reduced_to_zero": true, "is_ranged": false, "grid": open_grid, "origin": Vector2i(0, 0), "target_position": Vector2i(2, 0)
	})
	var ranged_far := CombatAction.resolve_deflect_redirect(monk, victim, "piercing", {
		"reduced_to_zero": true, "is_ranged": true, "grid": open_grid, "origin": Vector2i(0, 0), "target_position": Vector2i(13, 0)
	})
	check.call(not bool(melee_far.get("success", true)) and str(melee_far.get("reason", "")) == "out_of_range" and not bool(ranged_far.get("success", true)) and str(ranged_far.get("reason", "")) == "out_of_range" and monk.get_focus_points() == focus_before, P + "Deflect redirect enforces 5 ft melee and 60 ft ranged limits without spending Focus")

	# 3. Valid 60 ft ranged redirect: spends 1 Focus, WIS DC = 8 + 3 + 3 = 14, 2xMA(d8)+DEX(3) of triggering damage type
	var ranged_ok := CombatAction.resolve_deflect_redirect(monk, victim, "piercing", {
		"reduced_to_zero": true, "is_ranged": true, "grid": open_grid, "origin": Vector2i(0, 0), "target_position": Vector2i(12, 0)
	})
	check.call(bool(ranged_ok.get("success", false)) and int(ranged_ok.get("dc", 0)) == 14 and str(ranged_ok.get("damage_type", "")) == "piercing" and int(ranged_ok.get("damage", 0)) >= 5 and int(ranged_ok.get("damage", 0)) <= 19 and monk.get_focus_points() == focus_before - 1, P + "Deflect 60 ft redirect spends 1 Focus, uses Monk WIS DC 14, and deals 2xMA+DEX triggering damage type")

	# 4. Valid 5 ft melee redirect with inline attack decision
	var melee_victim := _foe("Melee Target", 100, "humanoid", "medium", Vector2i(1, 0))
	melee_victim["saving_throw_bonuses"]["DEX"] = -100
	var melee_deflect := {}
	for _attempt in 20:
		monk.reaction_available = true
		melee_deflect = CombatAction.resolve_weapon_attack(attacker, monk, {"type": "weapon", "damage": "1", "damage_type": "slashing", "attack_bonus_override": 100}, true, false, {
			"deflect_attacks": true,
			"deflect_redirect": {"target": melee_victim, "grid": open_grid, "origin": Vector2i(0, 0), "target_position": Vector2i(1, 0)}
		})
		if bool(melee_deflect.get("hit", false)):
			break
	check.call(bool(melee_deflect.get("deflected", false)) and bool(melee_deflect.get("deflect_redirect", {}).get("success", false)) and str(melee_deflect.get("deflect_redirect", {}).get("damage_type", "")) == "slashing" and int(melee_victim.current_hp) < 100, P + "Inline 5 ft melee Deflect Attacks reduces to 0 and redirects triggering slashing damage")
	cover_grid.free()
	sight_grid.free()
	open_grid.free()


static func _check_stones_endurance_shared_window(check: Callable) -> void:
	var goliath := _char("Stone Goliath", "goliath", "fighter", {"STR": 16, "DEX": 10, "CON": 16, "INT": 10, "WIS": 10, "CHA": 10}, 3)
	SpeciesRules.apply_creation(goliath, {"lineage": "stone"})
	goliath.base_ac = -100
	goliath.max_hp = 100
	goliath.current_hp = 100
	var opts := CombatAction.incoming_damage_reduction_options(goliath, "fire")
	check.call(opts.size() == 1 and str(opts[0].get("feature_id", "")) == "goliath_stones_endurance" and str(opts[0].get("dice", "")) == "1d12" and str(opts[0].get("ability", "")) == "CON", P + "Goliath Stone's Endurance appears in the shared incoming damage-reduction Reaction window")
	var uses_before := int(goliath.feature_uses.get("goliath_stones_endurance", 0))
	var dmg_receipt := CombatAction.resolve_damage(goliath, 20, "fire", {"goliath_stones_endurance": true})
	var rr: Dictionary = dmg_receipt.get("damage_reduction_reaction", {})
	check.call(bool(rr.get("applied", false)) and int(rr.get("reduction", 0)) >= 4 and int(rr.get("reduction", 0)) <= 15 and int(dmg_receipt.get("resolved", 20)) == 20 - int(rr.get("prevented", 0)) and not goliath.reaction_available and int(goliath.feature_uses.get("goliath_stones_endurance", 0)) == uses_before - 1, P + "Stone's Endurance reduces incoming damage by 1d12+CON, spends Reaction and 1 use")
	# Shared window with Monk: spending Reaction on Stone's Endurance prevents Deflect Attacks on the same turn
	var stone_monk := _char("Stone Monk", "goliath", "monk", {"STR": 10, "DEX": 16, "CON": 16, "INT": 10, "WIS": 14, "CHA": 10}, 3)
	SpeciesRules.apply_creation(stone_monk, {"lineage": "stone"})
	var shared_opts := CombatAction.incoming_damage_reduction_options(stone_monk, "bludgeoning")
	check.call(shared_opts.size() == 2, P + "Stone Goliath Monk sees both Deflect Attacks and Stone's Endurance in the same Reaction window")
	CombatAction.apply_damage_reduction_reaction(stone_monk, 20, "bludgeoning", {"damage_reduction_reaction": "goliath_stones_endurance"})
	check.call(not stone_monk.reaction_available and CombatAction.incoming_damage_reduction_options(stone_monk, "bludgeoning").is_empty(), P + "spending the shared Reaction on Stone's Endurance closes the window for Deflect Attacks")


static func _check_adr0018_renamed_copies(check: Callable) -> void:
	# 1. Renamed post_hit_cast spell (no ID branch)
	var solar_brand := {
		"id": "fixture:solar_brand",
		"name": "Solar Brand",
		"description": "Renamed post-hit smite fixture.",
		"level": 1,
		"school": "evocation",
		"casting_time": "bonus_action",
		"post_hit_cast": {"attack": "melee_or_unarmed", "joins_hit": true},
		"range": 0,
		"target": "single",
		"attack_type": "none",
		"damage": "2d6",
		"damage_type": "fire",
		"bonus_damage_creature_types": ["undead"],
		"bonus_damage_dice": 1,
		"upcast": {"starting_level": 1, "damage_per_level": "1d6"},
		"components": ["V"],
		"duration": "Instantaneous",
		"execution": "shared",
	}
	check.call(SharedSpell.content_error(solar_brand).is_empty(), P + "ADR-0018 renamed post_hit_cast spell validates without an ID branch (%s)" % SharedSpell.content_error(solar_brand))
	var caster := _char("Brand Caster", "human", "paladin", {"STR": 16, "DEX": 10, "CON": 14, "INT": 10, "WIS": 10, "CHA": 16}, 3)
	caster.spell_slots["1"] = 2
	var undead := _foe("Wight", 200, "undead")
	var unconditional := CombatAction.resolve_spell(caster, undead, solar_brand.duplicate(true), false, {}, [], 1, 0)
	check.call(not bool(unconditional.get("success", true)) and int(caster.spell_slots["1"]) == 2, P + "ADR-0018 renamed post_hit_cast spell refuses unconditional cast")
	var sword := DataLoader.get_item("longsword").duplicate(true)
	var brand_res := CombatAction.resolve_post_hit_cast(caster, undead, solar_brand, {"hit": true, "crit": true, "attacker": caster, "target": undead, "weapon_data": sword}, {"slot_level": 1})
	check.call(bool(brand_res.get("success", false)) and str(brand_res.get("damage_formula", "")) == "6d6" and str(brand_res.get("damage_type", "")) == "fire" and int(caster.spell_slots["1"]) == 1, P + "ADR-0018 renamed post_hit_cast spell doubles to 6d6 fire on Undead crit and spends slot")

	# 2. Renamed post_hit_rider feature (no ID branch)
	var rider_spec := {
		"name": "Void Cleave",
		"attack": "melee_or_unarmed",
		"slot_pool": "pact",
		"base_dice": 1,
		"dice_per_slot_level": 1,
		"die_sides": 6,
		"damage_type": "necrotic",
		"joins_hit": true,
		"condition": "prone",
		"max_target_size": "large",
	}
	var lock := _char("Void Blade", "human", "warlock", {"STR": 14, "DEX": 12, "CON": 14, "INT": 10, "WIS": 10, "CHA": 16}, 5)
	var void_foe := _foe("Cultist", 100, "humanoid", "medium")
	var void_res := CombatAction.resolve_post_hit_rider(lock, void_foe, rider_spec, {"hit": true, "crit": false, "attacker": lock, "target": void_foe, "weapon_data": sword}, {"slot_pool": "pact"})
	check.call(bool(void_res.get("success", false)) and str(void_res.get("damage_formula", "")) == "4d6" and str(void_res.get("damage_type", "")) == "necrotic" and CombatAction.has_condition(void_foe, "prone"), P + "ADR-0018 renamed post_hit_rider resolves via Pact slot with necrotic damage and Prone")

	# 3. Renamed damage_reduction_reaction + redirect feature (no species/class ID branch)
	var warden := _char("Jade Warden", "human", "fighter", {"STR": 14, "DEX": 14, "CON": 14, "INT": 10, "WIS": 16, "CHA": 10}, 4)
	warden.features.append({
		"id": "fixture:jade_ward",
		"name": "Jade Ward",
		"type": "triggered",
		"action_cost": "reaction",
		"effects": [{
			"type": "damage_reduction_reaction",
			"dice": "1d8",
			"ability": "WIS",
			"add_level": true,
			"redirect": {
				"focus_cost": 0,
				"melee_range_feet": 5,
				"ranged_range_feet": 60,
				"save_ability": "DEX",
				"dc_ability": "WIS",
				"damage_dice_source": "fixed",
				"damage_die": "1d6",
				"damage_dice_count": 2,
				"damage_ability": "WIS",
				"requires_sight": true,
				"forbid_total_cover": true,
			}
		}]
	})
	var warden_opts := CombatAction.incoming_damage_reduction_options(warden, "cold")
	check.call(warden_opts.size() == 1 and str(warden_opts[0].get("feature_id", "")) == "fixture:jade_ward", P + "ADR-0018 renamed damage_reduction_reaction feature is discovered without class/species ID branch")
	var reduced := CombatAction.apply_damage_reduction_reaction(warden, 5, "cold", {"fixture:jade_ward": true})
	check.call(bool(reduced.get("applied", false)) and bool(reduced.get("reduced_to_zero", false)) and bool(reduced.get("can_redirect", false)), P + "ADR-0018 renamed damage_reduction_reaction reduces to 0 and unlocks redirect")
	var cold_victim := _foe("Frost Imp", 100, "fiend", "small")
	cold_victim["saving_throw_bonuses"]["DEX"] = -100
	var jade_redir := CombatAction.resolve_deflect_redirect(warden, cold_victim, "cold", {"reduced_to_zero": true, "is_ranged": true, "distance_feet": 30})
	check.call(bool(jade_redir.get("success", false)) and str(jade_redir.get("damage_type", "")) == "cold" and int(jade_redir.get("damage", 0)) >= 5, P + "ADR-0018 renamed damage_reduction_reaction redirect deals triggering cold damage")

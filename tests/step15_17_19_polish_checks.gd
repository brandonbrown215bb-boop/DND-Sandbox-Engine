## Wave 2 Slice 3 checks:
## - Step 15 (CXM-36): hooded lantern hood radii, Light spell cover, Light on exact room & owned object copies
## - Step 17 (CXM-13/44/51): Tenser's Floating Disk, Rock Gnome Tinker devices (clockwork toy, fire starter, music box)
## - Step 19 (CXM-22/31): Sacred Weapon light & radiant damage option, nonmagical weapon corrosion on hitting oozes
class_name Step151719PolishChecks
extends RefCounted

const P := "Step15/17/19: "


static func run(_assert: Callable) -> void:
	_check_step15_hood_cover_and_object_light(_assert)
	_check_step17_floating_disk_and_rock_gnome(_assert)
	_check_step19_sacred_weapon_and_ooze_corrosion(_assert)


static func _hero(id: String, race_id: String, class_id: String, level: int = 3) -> Character:
	var c := Character.new()
	c.initialize(id, race_id, class_id, AbilityScores.new(), "gold", {})
	for _lvl in range(1, level):
		c.level_up()
	c.level = maxi(c.level, level)
	c.character_id = id
	c.character_name = id
	c.ability_scores.from_dict({"STR": 16, "DEX": 14, "CON": 14, "INT": 16, "WIS": 16, "CHA": 18})
	c.max_hp = 60
	c.current_hp = 60
	c.is_alive = true
	return c


static func _room_for(party: Array) -> Dictionary:
	var positions := {}
	for i in party.size():
		positions[party[i].character_id] = [i, 0]
	return {
		"id": "step15:room",
		"cells": [[0, 0], [1, 0], [2, 0], [3, 0], [4, 0], [5, 0], [6, 0]],
		"walls": [],
		"party_positions": positions,
		"objects": [
			{"id": "crate_a", "name": "Crate A", "kind": "loose", "position": [1, 0], "hp": 20, "max_hp": 20, "contents": []},
			{"id": "crate_b", "name": "Crate B", "kind": "loose", "position": [1, 0], "hp": 20, "max_hp": 20, "contents": []},
		],
	}


static func _check_step15_hood_cover_and_object_light(_assert: Callable) -> void:
	# 1. Hooded lantern data-driven hood radii + renamed copy
	var lantern_def := DataLoader.get_item("lantern_hooded")
	_assert.call(
		LightSourceRules.definition_error(lantern_def).is_empty()
		and bool(lantern_def.get("light_source", {}).get("hoodable", false))
		and int(lantern_def.get("light_source", {}).get("hooded_dim_radius_feet", -1)) == 5,
		P + "lantern_hooded declares data-driven hoodable radii and validates cleanly"
	)
	var renamed_lamp := lantern_def.duplicate(true)
	renamed_lamp["id"] = "step15:renamed_shutter_lamp"
	renamed_lamp["name"] = "Shutter Lamp"
	renamed_lamp["light_source"]["hooded_bright_radius_feet"] = 5
	renamed_lamp["light_source"]["hooded_dim_radius_feet"] = 10
	DataLoader.items[renamed_lamp["id"]] = renamed_lamp
	_assert.call(LightSourceRules.definition_error(renamed_lamp).is_empty(), P + "renamed hoodable lantern with custom hooded radii validates")
	var bad_lamp := renamed_lamp.duplicate(true)
	bad_lamp["light_source"]["hoodable"] = false
	_assert.call(not LightSourceRules.definition_error(bad_lamp).is_empty(), P + "hooded radii without hoodable: true are rejected")

	var scout := _hero("step15:scout", "human", "fighter", 1)
	var lamp_id := Batch041Checks.add_copy(scout, renamed_lamp["id"])
	Batch041Checks.add_copy(scout, "oil_flask")
	var lit := LightSourceRules.light(scout.inventory, lamp_id)
	var lowered := LightSourceRules.toggle_hood(scout.inventory, lamp_id)
	var hooded_rec := scout.inventory.get_instance(lamp_id)
	_assert.call(
		bool(lit.get("success", false)) and bool(lowered.get("success", false))
		and LightSourceRules.bright_radius_hexes(hooded_rec, scout) == 1
		and LightSourceRules.dim_radius_hexes(hooded_rec, scout) == 2
		and LightSourceRules.is_lit(hooded_rec),
		P + "renamed hoodable lantern uses its JSON hooded_bright/dim radii when lowered"
	)
	LightSourceRules.toggle_hood(scout.inventory, lamp_id)
	var raised_rec := scout.inventory.get_instance(lamp_id)
	_assert.call(
		LightSourceRules.bright_radius_hexes(raised_rec, scout) == 6
		and LightSourceRules.dim_radius_hexes(raised_rec, scout) == 12,
		P + "raising the hood restores full Bright/Dim radii"
	)
	DataLoader.items.erase(renamed_lamp["id"])

	# 2. Light spell data-driven object_mark + cover + exact room object copy
	var light_spell := DataLoader.get_spell("light")
	_assert.call(
		SpellSupport.is_available(light_spell)
		and ObjectMarkRules.error(light_spell).is_empty()
		and LocalRoomSharedSpells.object_spell(light_spell),
		P + "Light spell exposes validated object_mark light data and is eligible for room object casting"
	)
	var wizard := _hero("step15:wizard", "human", "wizard", 1)
	wizard.known_spells.assign(["light"])
	wizard.inventory.add_item("component_pouch")
	var ally := _hero("step15:ally", "human", "fighter", 1)
	var dagger_a := Batch041Checks.add_copy(ally, "dagger")
	var dagger_b := Batch041Checks.add_copy(ally, "dagger")
	var room := _room_for([wizard, ally])
	var grid := PerceptionChecks.grid()
	CombatPerception.configure_ambient_light(grid, "dark")

	var cast_room := LocalRoomSharedSpells.cast_object(room, wizard, "light", "crate_a", [wizard, ally], grid)
	var crate_a := LocalRoomRules.get_object(room, "crate_a")
	var crate_b := LocalRoomRules.get_object(room, "crate_b")
	_assert.call(
		bool(cast_room.get("success", false))
		and ObjectMarkRules.light_hexes(crate_a) == {"bright": 4, "dim": 8}
		and ObjectMarkRules.light_hexes(crate_b).is_empty()
		and ObjectMarkRules.saved_error(crate_a).is_empty(),
		P + "Light cast on exact room object marks only crate_a with Bright 20 ft / Dim 40 ft"
	)
	grid.entities.append({"hex_position": Vector2i(1, 0), "world_object": crate_a})
	_assert.call(CombatPerception.illumination_level_at(grid, Vector2i(2, 0)) == "bright", P + "uncovered Light-marked crate illuminates nearby hexes")
	var cov_room := ObjectMarkRules.toggle_light_cover(crate_a)
	_assert.call(
		bool(cov_room.get("success", false)) and bool(cov_room.get("covered", false))
		and ObjectMarkRules.light_hexes(crate_a).is_empty()
		and CombatPerception.illumination_level_at(grid, Vector2i(2, 0)) == "dark",
		P + "covering Light-marked room object blocks all of its light"
	)
	ObjectMarkRules.toggle_light_cover(crate_a)
	_assert.call(CombatPerception.illumination_level_at(grid, Vector2i(2, 0)) == "bright", P + "uncovering Light-marked room object restores its light")

	# 3. Light cast on exact owned inventory copy + single_active_per_caster clears prior crate mark
	var cast_inv := LocalRoomSharedSpells.cast_inventory_object(room, wizard, "light", ally, dagger_a, [wizard, ally], grid)
	var rec_a := ally.inventory.get_instance(dagger_a)
	var rec_b := ally.inventory.get_instance(dagger_b)
	_assert.call(
		bool(cast_inv.get("success", false))
		and ObjectMarkRules.light_hexes(crate_a).is_empty()
		and LightSourceRules.bright_radius_hexes(rec_a, ally) == 4
		and LightSourceRules.dim_radius_hexes(rec_a, ally) == 8
		and LightSourceRules.dim_radius_hexes(rec_b, ally) == 0
		and ObjectMarkRules.inventory_marks_error(rec_a.get("state", {})).is_empty(),
		P + "Light cast on exact owned inventory copy lights only dagger_a and clears prior room Light"
	)
	var cov_inv := ObjectMarkRules.toggle_inventory_light_cover(ally, dagger_a)
	_assert.call(
		bool(cov_inv.get("success", false)) and bool(cov_inv.get("covered", false))
		and LightSourceRules.dim_radius_hexes(ally.inventory.get_instance(dagger_a), ally) == 0,
		P + "covering Light on owned inventory copy blocks its emitted light"
	)
	ObjectMarkRules.toggle_inventory_light_cover(ally, dagger_a)
	_assert.call(
		LightSourceRules.bright_radius_hexes(ally.inventory.get_instance(dagger_a), ally) == 4,
		P + "uncovering Light on owned inventory copy restores its emitted light"
	)
	var future_now := int(GameManager.campaign_elapsed_seconds) + 3601
	_assert.call(
		ObjectMarkRules.inventory_light_hexes(ally.inventory.get_instance(dagger_a), ally, future_now).is_empty(),
		P + "Light on owned inventory copy expires after 1 hour (3600s)"
	)

	# 4. ADR-0018 renamed Light copy with custom radii
	var renamed_light := light_spell.duplicate(true)
	renamed_light["id"] = "step15:renamed_glow"
	renamed_light["name"] = "Renamed Glow"
	renamed_light["object_mark"]["light"]["bright_feet"] = 10
	renamed_light["object_mark"]["light"]["dim_feet"] = 20
	DataLoader.spells[renamed_light["id"]] = renamed_light
	wizard.known_spells.append(renamed_light["id"])
	var marker_ren := LightRules.create_marker(Vector2i(0, 0), wizard.character_id, wizard.character_name, renamed_light)
	_assert.call(
		LightRules.bright_hexes(marker_ren) == 2 and LightRules.dim_hexes(marker_ren) == 4
		and LightRules.toggle_cover(marker_ren) and LightRules.dim_hexes(marker_ren) == 0,
		P + "renamed Light copy uses data radii in LightRules and respects cover"
	)
	var ren_inv := LocalRoomSharedSpells.cast_inventory_object(room, wizard, renamed_light["id"], ally, dagger_b, [wizard, ally], grid)
	_assert.call(
		bool(ren_inv.get("success", false))
		and LightSourceRules.bright_radius_hexes(ally.inventory.get_instance(dagger_b), ally) == 2
		and LightSourceRules.dim_radius_hexes(ally.inventory.get_instance(dagger_b), ally) == 4,
		P + "ADR-0018 renamed Light copy marks exact inventory copy with its data radii"
	)
	DataLoader.spells.erase(renamed_light["id"])
	grid.free()


static func _check_step17_floating_disk_and_rock_gnome(_assert: Callable) -> void:
	# 1. Tenser's Floating Disk
	var disk_spell := DataLoader.get_spell("tensers_floating_disk")
	_assert.call(
		not disk_spell.is_empty()
		and SharedSpell.uses(disk_spell)
		and SharedSpell.content_error(disk_spell).is_empty()
		and SpellSupport.is_available(disk_spell)
		and bool(disk_spell.get("ritual", false)),
		P + "tensers_floating_disk is validated shared data with Ritual tag"
	)
	var wizard := _hero("step17:wizard", "human", "wizard", 3)
	var cast_res := CombatAction.resolve_spell(wizard, wizard, disk_spell.duplicate(true), false, {}, [], 1, 10)
	var disk: Dictionary = cast_res.get("utility_effect", {}).get("disk", {})
	_assert.call(
		bool(cast_res.get("success", false))
		and str(cast_res.get("utility_effect", {}).get("kind", "")) == "floating_disk"
		and int(disk.get("capacity_lb", 0)) == 500
		and int(disk.get("follow_distance_feet", 0)) == 20
		and int(disk.get("max_leash_feet", 0)) == 100,
		P + "tensers_floating_disk creates a 500 lb disk with 20 ft follow and 100 ft leash"
	)
	var load1 := FloatingDiskRules.load_cargo(disk, "Iron Chest", 300.0)
	var load2 := FloatingDiskRules.load_cargo(disk, "Coin Sack", 200.0)
	_assert.call(bool(load1.get("success", false)) and bool(load2.get("success", false)) and float(disk.get("loaded_lb", 0.0)) == 500.0, P + "disk holds up to 500 lb cleanly")
	var still_near := FloatingDiskRules.follow_caster(disk, Vector2i(4, 0))
	_assert.call(bool(still_near.get("active", false)) and not bool(still_near.get("moved", true)), P + "disk stays immobile while caster is within 20 feet")
	var blocked_cliff := FloatingDiskRules.follow_caster(disk, Vector2i(8, 0), 10)
	_assert.call(bool(blocked_cliff.get("blocked_by_elevation", false)) and not bool(blocked_cliff.get("moved", true)), P + "disk cannot cross a 10-foot elevation change")
	var followed := FloatingDiskRules.follow_caster(disk, Vector2i(8, 0), 5)
	_assert.call(bool(followed.get("moved", false)) and HexUtils.get_distance(followed["position"], Vector2i(8, 0)) <= 4, P + "disk follows caster to stay within 20 feet on <10 ft terrain")
	var overweight := FloatingDiskRules.load_cargo(disk, "Extra Brick", 1.0)
	_assert.call(
		not bool(overweight.get("success", true)) and bool(overweight.get("ended", false))
		and str(overweight.get("reason", "")) == "overweight"
		and overweight.get("dropped_cargo", []).size() == 3,
		P + "exceeding 500 lb ends the disk and drops all cargo"
	)
	var disk2 := FloatingDiskRules.create_disk(wizard, disk_spell, Vector2i(0, 0), 100)
	FloatingDiskRules.load_cargo(disk2, "Crate", 50.0, "", 100)
	var snapped := FloatingDiskRules.follow_caster(disk2, Vector2i(21, 0), 0, 100)
	_assert.call(
		bool(snapped.get("ended", false)) and str(snapped.get("reason", "")) == "leash_broken" and snapped.get("dropped_cargo", []).size() == 1,
		P + "moving more than 100 feet away ends the disk and drops cargo"
	)

	# ADR-0018 renamed Floating Disk copy + invalid disk_stats rejection
	var renamed_disk := disk_spell.duplicate(true)
	renamed_disk["id"] = "step17:renamed_force_tray"
	renamed_disk["name"] = "Force Tray"
	renamed_disk["utility_effect"]["disk_stats"]["capacity_lb"] = 100
	renamed_disk["utility_effect"]["disk_stats"]["max_leash_feet"] = 40
	var ren_res := CombatAction.resolve_spell(wizard, wizard, renamed_disk, false, {}, [], 1, 10)
	var ren_d: Dictionary = ren_res.get("utility_effect", {}).get("disk", {})
	_assert.call(
		SharedSpell.content_error(renamed_disk).is_empty()
		and int(ren_d.get("capacity_lb", 0)) == 100
		and bool(FloatingDiskRules.load_cargo(ren_d, "Boulder", 101.0).get("ended", false)),
		P + "ADR-0018 renamed floating_disk spell uses its JSON disk_stats with zero spell-ID branches"
	)
	var bad_disk := renamed_disk.duplicate(true)
	bad_disk["utility_effect"]["disk_stats"]["capacity_lb"] = 0
	_assert.call(not SharedSpell.content_error(bad_disk).is_empty(), P + "invalid disk_stats capacity_lb is rejected")

	# 2. Rock Gnome Tinker devices (clockwork_toy, fire_starter, music_box)
	var rgnome := Step31Checks._make_char("RockGnomeS17", "gnome", "wizard", {}, "", {}, {"size": "small", "lineage": "rock", "spellcasting_ability": "INT"})
	rgnome.character_id = "step17:rgnome"
	var ally := _hero("step17:toucher", "human", "fighter", 1)
	var d_toy := SpeciesRules.activate_feature(rgnome, "gnome_clockwork_device", {"device_type": "clockwork_toy", "now_seconds": 1000})
	var d_fire := SpeciesRules.activate_feature(rgnome, "gnome_clockwork_device", {"device_type": "fire_starter", "now_seconds": 1000})
	var d_music := SpeciesRules.activate_feature(rgnome, "gnome_clockwork_device", {"device_type": "music_box", "now_seconds": 1000})
	var d_bad := SpeciesRules.activate_feature(rgnome, "gnome_clockwork_device", {"device_type": "laser_cannon", "now_seconds": 1000})
	_assert.call(
		bool(d_toy.get("success", false)) and bool(d_fire.get("success", false)) and bool(d_music.get("success", false))
		and not bool(d_bad.get("success", true))
		and str(d_toy.get("device", {}).get("device_type", "")) == "clockwork_toy"
		and str(d_fire.get("device", {}).get("device_type", "")) == "fire_starter"
		and str(d_music.get("device", {}).get("device_type", "")) == "music_box",
		P + "Rock Gnome creates clockwork_toy, fire_starter, and music_box presets and refuses unknown types"
	)
	var fire_id := str(d_fire.get("device_id", ""))
	var toy_id := str(d_toy.get("device_id", ""))
	var act := SpeciesRules.activate_clockwork_device(rgnome, fire_id, ally, 1200)
	_assert.call(
		bool(act.get("success", false))
		and str(act.get("action_cost", "")) == "bonus_action"
		and str(act.get("toucher_id", "")) == ally.character_id
		and str(act.get("effect", "")) == "light_or_snuff_flame"
		and int(act.get("activations", 0)) == 1,
		P + "any toucher can activate an exact Rock Gnome device as a Bonus Action to fire its fixed effect"
	)
	_assert.call(
		SpeciesRules.dismantle_clockwork_device(rgnome, fire_id)
		and not bool(SpeciesRules.activate_clockwork_device(rgnome, fire_id, ally, 1300).get("success", true))
		and bool(SpeciesRules.activate_clockwork_device(rgnome, toy_id, ally, 1300).get("success", false)),
		P + "dismantling by exact device_id removes only that device while siblings stay active"
	)
	_assert.call(
		not bool(SpeciesRules.activate_clockwork_device(rgnome, toy_id, ally, 1000 + 28800).get("success", true)),
		P + "clockwork devices expire after 8 hours (28800s)"
	)

	# ADR-0018 renamed clockwork_device feature copy
	var tinker_copy := _hero("step17:renamed_tinker", "human", "wizard", 1)
	tinker_copy.features.append({
		"id": "step17:renamed_tinker_gizmo",
		"name": "Renamed Gizmo",
		"type": "active",
		"effects": [{
			"type": "clockwork_device",
			"max_devices": 2,
			"ac": 6,
			"hp": 2,
			"duration_seconds": 3600,
			"toucher_action_cost": "bonus_action",
			"device_presets": {
				"spark_box": {"name": "Spark Box", "effect": "spark_flame", "description": "Sparks a tiny flame."}
			},
		}],
	})
	var ren_dev := SpeciesRules.activate_feature(tinker_copy, "step17:renamed_tinker_gizmo", {"device_type": "spark_box", "now_seconds": 500})
	var ren_act := SpeciesRules.activate_clockwork_device(tinker_copy, str(ren_dev.get("device_id", "")), ally, 600)
	_assert.call(
		bool(ren_dev.get("success", false)) and bool(ren_act.get("success", false))
		and str(ren_act.get("effect", "")) == "spark_flame",
		P + "ADR-0018 renamed clockwork_device feature creates and activates its data preset with zero feature-ID branches"
	)


## Retry until the attack hits: a natural 1 misses even AC 1, and misses have no side effects here.
static func _hit(attacker, target, weapon: Dictionary, crit: bool, adv: bool, decisions: Dictionary) -> Dictionary:
	var result: Dictionary = {}
	for _i in range(60):
		result = CombatAction.resolve_weapon_attack(attacker, target, weapon, crit, adv, decisions.duplicate(true))
		if bool(result.get("hit", false)): return result
	return result


static func _check_step19_sacred_weapon_and_ooze_corrosion(_assert: Callable) -> void:
	# 1. Sacred Weapon: CHA attack bonus, light (Bright 20 / Dim 40), optional Radiant damage, exact copy only
	var paladin := _hero("step19:paladin", "human", "paladin", 3)
	ClassProgression.choose_subclass(paladin, "oath_of_devotion")
	var sword_a := Batch041Checks.add_copy(paladin, "longsword")
	var sword_b := Batch041Checks.add_copy(paladin, "longsword")
	paladin.inventory.equip_instance(Inventory.Slot.WEAPON, sword_a)
	paladin.add_condition("sacred_weapon", 100)

	var grid := PerceptionChecks.grid()
	# The shared test grid stops at x=8; add the 9-hex probe tile so it reads the dark ambient.
	var far_tile := HexTile.new()
	far_tile.coord = Vector2i(9, 0)
	grid.add_tile(far_tile)
	CombatPerception.configure_ambient_light(grid, "dark")
	grid.entities.append({"hex_position": Vector2i(0, 0), "character": paladin})
	_assert.call(
		CombatAction.active_weapon_enhancement_light_hexes(paladin) == {"bright": 4, "dim": 8}
		and CombatPerception.illumination_level_at(grid, Vector2i(3, 0)) == "bright"
		and CombatPerception.illumination_level_at(grid, Vector2i(6, 0)) == "dim"
		and CombatPerception.illumination_level_at(grid, Vector2i(9, 0)) == "dark",
		P + "Sacred Weapon sheds Bright Light 20 ft and Dim Light 40 ft total"
	)

	var dummy := {
		"id": "step19:dummy",
		"name": "Target Dummy",
		"is_alive": true,
		"max_hp": 200,
		"current_hp": 200,
		"armor_class": 1,
		"ability_scores": {"STR": 10, "DEX": 10, "CON": 10, "INT": 10, "WIS": 10, "CHA": 10},
		"conditions": {},
	}
	var longsword := DataLoader.get_item("longsword")
	var hit_radiant := _hit(paladin, dummy, longsword, false, false, {"weapon_damage_type": "radiant"})
	var hit_normal := _hit(paladin, dummy, longsword, false, false, {})
	_assert.call(
		bool(hit_radiant.get("hit", false)) and str(hit_radiant.get("damage_type", "")) == "radiant"
		and bool(hit_normal.get("hit", false)) and str(hit_normal.get("damage_type", "")) == "slashing",
		P + "Sacred Weapon can choose Radiant damage or keep its normal Slashing damage type"
	)
	# Switch to sibling identical copy: must NOT get Radiant or Sacred Weapon bonus
	paladin.inventory.equip_instance(Inventory.Slot.WEAPON, sword_b)
	var hit_sibling := _hit(paladin, dummy, longsword, false, false, {"weapon_damage_type": "radiant"})
	_assert.call(
		str(hit_sibling.get("damage_type", "")) == "slashing",
		P + "sibling identical longsword copy does not inherit Sacred Weapon's Radiant option"
	)
	paladin.remove_condition("sacred_weapon")
	_assert.call(
		CombatAction.active_weapon_enhancement_light_hexes(paladin).is_empty()
		and CombatPerception.illumination_level_at(grid, Vector2i(3, 0)) == "dark",
		P + "ending Sacred Weapon extinguishes its light"
	)

	# ADR-0018 renamed weapon_enhancement feature
	var mystic := _hero("step19:mystic", "human", "fighter", 3)
	var m_sword := Batch041Checks.add_copy(mystic, "longsword")
	mystic.inventory.equip_instance(Inventory.Slot.WEAPON, m_sword)
	mystic.features.append({
		"id": "step19:renamed_sunblade",
		"name": "Sunblade",
		"type": "active",
		"effects": [{
			"type": "grant_condition",
			"condition": "sunblade_active",
			"duration": 10,
			"weapon_enhancement": {
				"attack_bonus_ability": "WIS",
				"attack_bonus_min": 1,
				"optional_damage_types": ["fire"],
				"light": {"bright_feet": 15, "dim_feet": 30},
			},
		}],
	})
	mystic.add_condition("sunblade_active", 10)
	var hit_fire := _hit(mystic, dummy, longsword, false, false, {"weapon_damage_type": "fire"})
	_assert.call(
		CombatAction.active_weapon_enhancement_light_hexes(mystic) == {"bright": 3, "dim": 6}
		and str(hit_fire.get("damage_type", "")) == "fire",
		P + "ADR-0018 renamed weapon_enhancement feature grants its JSON light radii and optional damage type"
	)
	grid.free()

	# 2. Nonmagical weapon corrosion when hitting oozes (exact weapon copy + magical exemption + renamed monster)
	var fighter := _hero("step19:fighter", "human", "fighter", 3)
	var mace_a := Batch041Checks.add_copy(fighter, "mace")
	var mace_b := Batch041Checks.add_copy(fighter, "mace")
	fighter.inventory.equip_instance(Inventory.Slot.WEAPON, mace_a)
	var mace := DataLoader.get_item("mace")
	var ooze := DataLoader.get_monster("gray_ooze").duplicate(true)
	ooze["is_alive"] = true
	ooze["max_hp"] = 500
	ooze["current_hp"] = 500
	ooze["armor_class"] = 1
	ooze["conditions"] = {}

	var corr1 := _hit(fighter, ooze, mace, false, false, {})
	_assert.call(
		bool(corr1.get("hit", false))
		and bool(corr1.get("weapon_corrosion", {}).get("corroded", false))
		and ItemCorrosionRules.points(fighter, mace_a) == 1
		and ItemCorrosionRules.points(fighter, mace_b) == 0,
		P + "hitting Gray Ooze corrodes only the exact attacking nonmagical weapon copy (-1)"
	)
	# Misses (natural 1) and zero-damage hits (the corrosion penalty lowers damage)
	# don't corrode, so attack until the fifth corrosion point lands.
	for _i in range(400):
		if fighter.inventory.get_instance(mace_a).is_empty(): break
		CombatAction.resolve_weapon_attack(fighter, ooze, mace, false, false, {})
	_assert.call(
		fighter.inventory.get_instance(mace_a).is_empty()
		and not fighter.inventory.get_instance(mace_b).is_empty()
		and ItemCorrosionRules.points(fighter, mace_b) == 0,
		P + "5th hit on Gray Ooze destroys only the corroded copy while the sibling copy stays intact"
	)

	# Magical weapon (e.g. Sacred Weapon) is immune to ooze corrosion
	paladin.inventory.equip_instance(Inventory.Slot.WEAPON, sword_a)
	paladin.add_condition("sacred_weapon", 100)
	var pudding := DataLoader.get_monster("black_pudding").duplicate(true)
	pudding["is_alive"] = true
	pudding["max_hp"] = 500
	pudding["current_hp"] = 500
	pudding["armor_class"] = 1
	pudding["conditions"] = {}
	var sacred_hit := _hit(paladin, pudding, longsword, false, false, {"weapon_damage_type": "radiant"})
	_assert.call(
		bool(sacred_hit.get("hit", false))
		and not bool(sacred_hit.get("weapon_corrosion", {}).get("corroded", true))
		and str(sacred_hit.get("weapon_corrosion", {}).get("reason", "")) == "magical"
		and ItemCorrosionRules.points(paladin, sword_a) == 0,
		P + "Sacred Weapon counts as magical and does not corrode when hitting Black Pudding"
	)

	# ADR-0018 renamed corrosive monster copy (zero monster-ID or ability-ID branches)
	fighter.inventory.equip_instance(Inventory.Slot.WEAPON, mace_b)
	var renamed_slime := {
		"id": "step19:renamed_acid_slime",
		"name": "Acid Slime",
		"is_alive": true,
		"max_hp": 500,
		"current_hp": 500,
		"armor_class": 1,
		"ability_scores": {"STR": 10, "DEX": 10, "CON": 10, "INT": 1, "WIS": 6, "CHA": 1},
		"conditions": {},
		"special_abilities": [{
			"id": "step19:custom_acid_coat",
			"name": "Acid Coat",
			"on_hit_weapon_corrosion": {
				"nonmagical_only": true,
				"require_damage": true,
				"destroy_ammunition": true,
				"corrode_melee_weapons": true,
			},
		}],
	}
	var ren_corr := _hit(fighter, renamed_slime, mace, false, false, {})
	_assert.call(
		bool(ren_corr.get("weapon_corrosion", {}).get("corroded", false))
		and ItemCorrosionRules.points(fighter, mace_b) == 1,
		P + "ADR-0018 renamed corrosive monster corrodes exact nonmagical weapon copy via JSON data block"
	)

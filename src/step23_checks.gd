extends RefCounted


static func druid(level: int, id: String) -> Character:
	var actor := Character.new()
	actor.initialize(id, "human", "druid", AbilityScores.new())
	actor.character_id = id
	while actor.level < level: actor.level_up()
	return actor


static func run(check: Callable) -> void:
	var actor := druid(2, "wild_shape_checkpoint")
	var ids := func(): return DruidRules.eligible_form_options(actor).map(func(form): return form.id)
	check.call(ids.call().size() == 39 and "wolf" in ids.call() and "black_bear" not in ids.call() and "eagle" not in ids.call(), "CXM-55 Druid 2 exposes all 39 legal staged Beasts")
	var wolf := DruidRules.form_data("wolf")
	check.call(not DruidRules.is_eligible_form(actor, wolf.merged({"creature_type": "fiend"}, true)) and not DruidRules.is_eligible_form(actor, wolf.merged({"is_swarm": true}, true)) and not DruidRules.is_eligible_form(actor, wolf.merged({"fly_speed_feet": 10}, true)), "CXM-55 low-CR non-Beasts, swarms and fliers are refused")
	for id in ["wolf", "rat", "riding_horse", "spider"]: DruidRules.learn_form(actor, id)
	check.call(DruidRules.known_form_ids(actor).size() == 4 and not DruidRules.learn_form(actor, "goat") and not DruidRules.replace_known_form(actor, "rat", "goat"), "CXM-55 Druid 2 learns four and must rest before replacing one")
	actor.long_rest()
	check.call(DruidRules.replace_known_form(actor, "rat", "goat") and not DruidRules.replace_known_form(actor, "spider", "cat"), "CXM-55 a completed Long Rest permits exactly one replacement")
	var level_two := DruidRules.transform(actor, "wolf")
	check.call(level_two.success and actor.temp_hp == 2 and int(actor.feature_uses.druid_wild_shape_uses) == 1, "CXM-55 Druid 2 becomes a learned Wolf for one use and 2 Temporary HP")
	DruidRules.advance_time(actor, 3600)
	check.call(not DruidRules.is_shaped(actor) and int(actor.feature_uses.druid_wild_shape_uses) == 1, "CXM-55 Druid 2 reverts after an hour without refilling its spent use")
	actor.long_rest()
	actor.level_up()
	actor.level_up()
	check.call(ids.call().size() == 46 and "black_bear" in ids.call() and "eagle" not in ids.call(), "CXM-55 Druid 4 exposes all 46 legal staged Beasts")
	check.call(DruidRules.learn_form(actor, "ape") and DruidRules.learn_form(actor, "black_bear") and not DruidRules.learn_form(actor, "cat") and DruidRules.known_form_ids(actor).size() == 6, "CXM-55 leveling to Druid 4 allows exactly two additional known forms")

	var split := druid(4, "split_druid")
	split.class_levels = {"druid": 2, "fighter": 2}
	check.call(DruidRules.eligible_form_options(split).size() == 39 and DruidRules.known_form_capacity(split) == 4, "CXM-55 Wild Shape uses Druid class level for both eligibility and saved choices")

	var host := SpellCastContext.new()
	host.ground_room = FormEquipmentGroundChecks.room([actor])
	var before_uses := int(actor.feature_uses.druid_wild_shape_uses)
	var initial_armor := Batch041Checks.add_copy(actor, "leather_armor")
	actor.inventory.equip_instance(Inventory.Slot.BODY, initial_armor)
	var refused_size := DruidRules.transform(actor, "riding_horse", "merged", host)
	var refused_worn := DruidRules.transform(actor, "wolf", "worn", host)
	check.call(not refused_size.success and not refused_worn.success and int(actor.feature_uses.druid_wild_shape_uses) == before_uses, "CXM-55 insufficient space and incompatible equipment refuse before a Wild Shape use")

	actor.temp_hp = 25
	actor.add_modifier("roll", "save:CON", -100, 10)
	check.call(DruidRules.transform(actor, "wolf", "merged", host).success, "CXM-55 legal known form transforms in a represented room")
	var area := {"spell_id": "moonbeam", "save_dc": 30, "damage_formula": "2d10", "concentration_source_id": "test:beam", "footprint": [[0, 0]]}
	host.ground_room.areas.append(area)
	var hit := LocalRoomRules._resolve_local_moonbeam_save(area, actor)
	check.call(hit.shape_reverted and not DruidRules.is_shaped(actor) and actor.has_condition("moonbeam_shape_lock"), "CXM-55 failed Moonbeam save forces reversion and locks shape changes")
	var blocked := DruidRules.transform(actor, "wolf", "merged", host)
	check.call(not blocked.success and int(actor.feature_uses.druid_wild_shape_uses) == before_uses - 1, "CXM-55 Moonbeam refuses a new shape before spending a use")
	LocalRoomAreas.leave(host.ground_room, actor, Vector2i.ZERO, Vector2i(1, 0))
	check.call(not actor.has_condition("moonbeam_shape_lock") and DruidRules.transform(actor, "wolf", "merged", host).success, "CXM-55 leaving that Moonbeam allows the next legal shape")
	DruidRules.advance_time(actor, 7199)
	check.call(DruidRules.is_shaped(actor), "CXM-55 Druid 4 form lasts until two hours")
	DruidRules.advance_time(actor, 1)
	check.call(not DruidRules.is_shaped(actor), "CXM-55 Druid 4 form expires at two hours")
	familiar_shapes(check)
	spell_shapes(check)
	checkpoint(check, actor)


static func familiar_shapes(check: Callable) -> void:
	var owner := druid(2, "movement_form_owner")
	var summoned := DruidRules.summon_wild_companion(owner, "seahorse", "wild_shape")
	var seahorse := FamiliarRules.character(owner)
	check.call(summoned.success and seahorse.get_creature_type() == "fey" and seahorse.movement_speed_feet("walk") == 5 and seahorse.movement_speed_feet("swim") == 20, "CXM-55 a newly offered Wild Companion uses its SRD movement and the Fey bond")
	for form_id in ["imp", "quasit"]:
		FamiliarRules.create(owner, form_id, "find_familiar", "fiend")
		var familiar := FamiliarRules.character(owner)
		var old_scores := familiar.ability_scores.to_dict()
		var old_hp := familiar.current_hp
		var appearance := "raven" if form_id == "imp" else "toad"
		var mode := "fly" if form_id == "imp" else "swim"
		var speed := 60 if form_id == "imp" else 40
		var shifted := FamiliarRules.change_movement_form(familiar, appearance)
		var copy := Character.new()
		copy.from_dict(JSON.parse_string(JSON.stringify(owner.to_dict())))
		var loaded := FamiliarRules.character(copy)
		check.call(shifted and FamiliarRules.saved_error(copy.to_dict()).is_empty() and loaded.movement_speed_feet(mode) == speed and loaded.ability_scores.to_dict() == old_scores and loaded.current_hp == old_hp and loaded.get_creature_type() == "fiend", "CXM-55 %s form survives owner reconstruction and changes only printed speeds" % form_id)
		check.call(ActorProjectionRules.end_shape(loaded) and FamiliarRules.selected_movement_form(loaded).is_empty(), "CXM-55 shared reversion clears the exact familiar form source")


static func spell_shapes(check: Callable) -> void:
	var caster := ConversionBatch002Checks.actor("shape_caster", "wizard", 5)
	var target := druid(2, "shape_target")
	target.temp_hp = 25
	target.add_modifier("roll", "save:CON", -100, 10)
	ConversionBatch009Checks._cast(caster, target, "gaseous_form")
	check.call(ActorProjectionRules.is_shape_shifted(target) and target.movement_speed_feet("fly") == 10, "CXM-55 a production Gaseous Form grant is recognized as a shape")
	var area := {"save_dc": 30, "damage_formula": "2d10", "concentration_source_id": "test:beam"}
	var hit := LocalRoomRules._resolve_local_moonbeam_save(area, target)
	check.call(hit.shape_reverted and not target.has_condition("gaseous") and target.has_condition("moonbeam_shape_lock"), "CXM-55 Moonbeam removes Gaseous Form from the exact recipient")
	var refused := CombatAction.resolve_spell(caster, target, DataLoader.get_spell("gaseous_form"), false, {}, [], 3, 5)
	check.call(refused.get("refused", false) and not target.has_condition("gaseous"), "CXM-55 the source-owned area lock also refuses a spell shape")


static func checkpoint(check: Callable, actor: Character) -> void:
	var prior_mode := GameManager.test_mode
	GameManager.test_mode = true
	GameManager.active_campaign = DataLoader.get_campaign("the_lost_crown")
	GameManager.game_in_progress = true
	var slot := "cxm55_wild_shape"
	PlayerManager.reset()
	PlayerManager.add_player("Wild Shape")
	PlayerManager.set_player_character(0, actor)
	PartyManager.sync_from_player_manager()
	for policy in ["worn", "merged", "dropped"]:
		actor.long_rest()
		actor.current_hp = actor.max_hp - 1
		actor.spell_slots["1"] = 1
		var exact := Batch041Checks.add_copy(actor, "leather_armor")
		actor.inventory.equip_instance(Inventory.Slot.BODY, exact)
		var gear := actor.inventory.get_instance(exact)
		var carried := Batch041Checks.add_copy(actor, "leather_armor")
		var carried_gear := actor.inventory.get_instance(carried)
		var original := actor.ability_scores.to_dict()
		var host := SpellCastContext.new()
		host.ground_room = FormEquipmentGroundChecks.room([actor])
		var room := Room.new()
		room.id = 0
		room.coord = Vector2i.ZERO
		room.type = Room.RoomType.ENTRANCE
		room.is_visited = true
		GameManager.current_state = GameManager.GameState.DUNGEON
		GameManager.active_dungeon_state = {
			"dungeon_id": "ruins_of_ashvale", "rooms": {Vector2i.ZERO: room}, "party_position": Vector2i.ZERO,
			"save_checkpoint": true, "local_rooms": {"0": host.ground_room},
		}
		var shaped := DruidRules.transform(actor, "ape", policy, host)
		check.call(shaped.success and actor.temp_hp == 4 and actor.get_creature_type() == "humanoid" and actor.ability_scores.get_score("WIS") == original.WIS and not DruidRules.can_cast_spells(actor), "CXM-55 Ape uses retained Druid stats and exact %s equipment" % policy)
		if not shaped.success: continue
		check.call((actor.worn_armor_id() == "leather_armor" and actor.get_ac() > int(shaped.form.armor_class)) == (policy == "worn") and (not FormEquipmentGroundChecks.find(host.ground_room, exact).is_empty()) == (policy == "dropped"), "CXM-55 chosen equipment behavior applies immediately for %s" % policy)
		CombatAction.resolve_damage(actor, 5, "radiant")
		var hp := actor.current_hp
		var uses := int(actor.feature_uses.druid_wild_shape_uses)
		var stable_id := actor.character_id
		var restored := SaveManager.save_game(slot) and SaveManager.load_game(slot)
		check.call(restored, "CXM-55 dungeon entrance checkpoint accepts active %s form" % policy)
		if not restored: continue
		actor = PartyManager.characters.get(stable_id)
		var saved_room: Dictionary = GameManager.active_dungeon_state.local_rooms["0"]
		check.call(actor == PlayerManager.get_player(0).character and DruidRules.current_form(actor).get("id") == "ape" and ActorProjectionRules.equipment_policy(actor) == policy, "CXM-55 reload restores the same actor and selected form/equipment source")
		var reverted := DruidRules.revert(actor)
		check.call(reverted and actor.ability_scores.to_dict() == original and actor.current_hp == hp and int(actor.spell_slots["1"]) == 1 and int(actor.feature_uses.druid_wild_shape_uses) == uses, "CXM-55 reversion preserves real HP, spell slots and remaining Wild Shape uses")
		if policy == "dropped":
			check.call(actor.inventory.get_instance(exact).is_empty() and FormEquipmentGroundChecks.find(saved_room, exact).get("contents", []) == [gear] and FormEquipmentGroundChecks.find(saved_room, carried).get("contents", []) == [carried_gear], "CXM-55 reversion leaves the exact dropped copy on checkpoint ground")
		else:
			check.call(actor.inventory.get_instance(exact) == gear and actor.inventory.equipped_instance_id(Inventory.Slot.BODY) == exact, "CXM-55 reversion keeps the exact %s equipment copy" % policy)
		check.call(SaveManager.save_game(slot) and SaveManager.load_game(slot) and not DruidRules.is_shaped(PartyManager.characters.get(stable_id)), "CXM-55 normal form also survives a supported checkpoint")
		actor = PartyManager.characters.get(stable_id, actor)
	GameManager.active_dungeon_state.clear()
	GameManager.current_state = GameManager.GameState.OVERWORLD
	actor.long_rest()
	var world_shape := DruidRules.transform(actor, "wolf")
	var world_saved := bool(world_shape.success) and SaveManager.save_game(slot) and SaveManager.load_game(slot)
	var world_actor: Character = PlayerManager.get_player(0).get("character")
	check.call(world_saved and DruidRules.current_form(world_actor).get("id") == "wolf" and world_actor == PartyManager.characters.get(actor.character_id), "CXM-55 the overworld checkpoint also restores the active form and canonical actor")
	SaveManager.delete_save(slot)
	GameManager.game_in_progress = false
	GameManager.test_mode = prior_mode

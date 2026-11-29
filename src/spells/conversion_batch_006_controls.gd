## Conversion batch 006 through the real combat menus and the live zone host:
## Web, Stinking Cloud, Gust of Wind, Silence and Flaming Sphere as shared zones.
class_name ConversionBatch006Controls
extends RefCounted


static func _wait(h: Node, combat: Node) -> void:
	for _f in 90:
		if combat.pending_action_type.is_empty() and not combat.resolving_player_action and not combat._cast_in_progress: break
		await h.get_tree().process_frame


static func _cast(h: Node, combat: Node, caster: Character, spell_id: String, coord: Vector2i) -> void:
	CombatAction.advance_combat_turn(caster)
	h._p_focus(combat, caster)
	await combat._on_hud_action("cast_spell", {"spell": h._menu_spell(combat, spell_id)})
	await combat._on_hex_clicked(coord)
	await _wait(h, combat)


static func _zone(combat: Node, spell_id: String) -> Dictionary:
	for zone in combat.active_spell_zones.values():
		if bool(zone.get("shared_zone", false)) and str(zone.get("spell_id", "")) == spell_id: return zone
	return {}


static func _feature(combat: Node, id: String) -> int:
	combat.hud._show_feature_selection()
	for index in combat.hud.features_registered.size():
		if str(combat.hud.features_registered[index].get("id", "")) == id: return index
	return -1


static func run(h: Node) -> void:
	h._enter_test("conversion_batch_006_flow")
	h._setup_world()
	var wizard: Character = h._class_seat(0, "Zone Wizard", "wizard")
	while wizard.level < 5: wizard.level_up()
	wizard.known_spells.assign(["web", "stinking_cloud", "flaming_sphere"])
	h._own_class_spells(wizard)
	wizard.spell_slots = {"1": 4, "2": 4, "3": 3}
	h._ready_spell_components(wizard)
	var ranger: Character = h._class_seat(1, "Wind Ranger", "ranger")
	while ranger.level < 5: ranger.level_up()
	ranger.known_spells.assign(["silence", "gust_of_wind"])
	h._own_class_spells(ranger)
	ranger.spell_slots = {"1": 4, "2": 4}
	h._ready_spell_components(ranger)
	GameManager.current_state = GameManager.GameState.COMBAT
	GameManager.transition_context = {"terrain": "plains", "monster_ids": ["goblin", "goblin"]}
	var combat: Node = await h._spawn_scene("res://scenes/combat.tscn", 0.5)
	for entry in combat.player_entities:
		entry["hex_position"] = {wizard: Vector2i(-3, 0), ranger: Vector2i(-4, 3)}.get(entry.character, Vector2i(-1, -3))
	var a: Dictionary = combat.monster_entities[0]
	var b: Dictionary = combat.monster_entities[1]
	for mob in [a, b]:
		mob["max_hp"] = 300
		mob["current_hp"] = 300
		mob["saving_throw_bonuses"] = {"DEX": -100, "CON": -100, "STR": -100}
	a["hex_position"] = Vector2i(2, 0)
	b["hex_position"] = Vector2i(0, 0)
	combat._update_grid_entities()
	GameManager.test_mode = true

	# Web: Difficult Terrain; the goblin starting its turn there is Restrained and can break free.
	await _cast(h, combat, wizard, "web", Vector2i(2, 0))
	var web := _zone(combat, "web")
	h._assert(not web.is_empty() and Vector2i(2, 0) in web.coords and combat.hex_grid.difficult_terrain_sources.has(str(web.get("source_id", ""))) and int(wizard.spell_slots["2"]) == 3, "Menu Web fills a 20-foot square of Difficult Terrain for one level-2 slot")
	await combat._resolve_spell_zone_start_turn(a, a.hex_position)
	h._assert(CombatAction.has_condition(a, "restrained"), "A goblin starting its turn in the Web fails its save and is Restrained")
	await combat._resolve_spell_zone_start_turn(a, a.hex_position)
	h._assert(CombatAction.has_condition(a, "restrained"), "The Web triggers only once per turn")
	a["ability_scores"] = {"STR": 60}
	h._assert(combat._try_monster_escape_restrained_zone(a) and not CombatAction.has_condition(a, "restrained"), "The Restrained goblin uses its action to break free with Strength (Athletics)")

	# Stinking Cloud (replaces the Web's Concentration): nausea at turn start, gone at turn end.
	await _cast(h, combat, wizard, "stinking_cloud", Vector2i(0, 0))
	var cloud := _zone(combat, "stinking_cloud")
	h._assert(_zone(combat, "web").is_empty() and not combat.hex_grid.difficult_terrain_sources.has(str(web.get("source_id", ""))) and not cloud.is_empty() and combat.hex_grid.obscurement_sources.has(str(cloud.get("source_id", ""))), "Menu Stinking Cloud ends the Web with its Concentration and fills a Heavily Obscured sphere")
	await combat._resolve_spell_zone_start_turn(b, b.hex_position)
	h._assert(CombatAction.has_condition(b, "poisoned") and CombatAction.has_condition(b, "nauseated") and not CombatAction.conditions_with_consequence(b, "no_action_or_bonus").is_empty(), "A goblin starting its turn in the cloud is Poisoned and can't take an Action or Bonus Action")
	await combat._resolve_spell_zone_end_turn(b, b.hex_position)
	h._assert(not CombatAction.has_condition(b, "poisoned") and not CombatAction.has_condition(b, "nauseated"), "The nausea ends at the end of that goblin's turn")

	# Silence: Deafened and Thunder-immune inside; no Verbal spells there.
	await _cast(h, combat, ranger, "silence", Vector2i(-3, 0))
	h._assert(wizard.has_condition("deafened") and CombatAction.is_immune_to_damage(wizard, "thunder") and not CombatAction.is_immune_to_damage(a, "thunder"), "Menu Silence deafens the Wizard inside it and gives only those inside Thunder immunity")
	var slots_before := int(wizard.spell_slots["2"])
	await _cast(h, combat, wizard, "flaming_sphere", Vector2i(1, 0))
	h._assert(int(wizard.spell_slots["2"]) == slots_before and _zone(combat, "flaming_sphere").is_empty() and combat.hud.log_text.get_parsed_text().contains("No sound can be made"), "Inside the Silence, the Wizard can't cast Flaming Sphere's Verbal component")

	# Gust of Wind (replaces the Silence): pushes the goblin, disperses the cloud, then redirects.
	combat._end_concentration(ranger)
	h._assert(not wizard.has_condition("deafened") and _zone(combat, "silence").is_empty() and not CombatAction.is_immune_to_damage(wizard, "thunder"), "Ending the Ranger's Concentration removes the Silence, its Deafened and its Thunder immunity")
	var b_start: Vector2i = b.hex_position
	await _cast(h, combat, ranger, "gust_of_wind", Vector2i(0, 0))
	var gust := _zone(combat, "gust_of_wind")
	h._assert(not gust.is_empty() and int(ranger.spell_slots["2"]) == 2, "Menu Gust of Wind blasts a Line from the Ranger for a second level-2 slot")
	h._assert(_zone(combat, "stinking_cloud").is_empty() and str(wizard.concentrating_on.get("spell_id", "")) != "stinking_cloud", "The gust disperses the Stinking Cloud, ending the Wizard's Concentration")
	h._assert(HexUtils.get_distance(b.hex_position, Vector2i(-4, 3)) > HexUtils.get_distance(b_start, Vector2i(-4, 3)), "A goblin in the Line fails its Strength save and is pushed away (%s -> %s)" % [str(b_start), str(b.hex_position)])
	h._assert(_feature(combat, "shared_zone_move") < 0, "The gust can't be redirected on the casting turn")
	CombatAction.advance_combat_turn(ranger)
	h._p_focus(combat, ranger)
	var redirect := _feature(combat, "shared_zone_move")
	h._assert(redirect >= 0 and combat.hud.feature_list.get_item_text(redirect).begins_with("Redirect Gust of Wind"), "A later turn's Features menu offers Redirect Gust of Wind")
	var old_coords: Array = gust.coords.duplicate()
	if redirect >= 0:
		combat.hud._on_feature_selected(redirect)
		await h.get_tree().process_frame
		await combat._on_hex_clicked(Vector2i(-4, 4))
	h._assert(gust.coords != old_coords and not combat.turn_budget.can_spend("bonus_action"), "Redirecting the Line changes its cells for the Bonus Action")

	# Flaming Sphere: end-of-turn heat near it, then a Bonus Action roll that rams a goblin.
	a["hex_position"] = Vector2i(2, 0)
	combat._update_grid_entities()
	await _cast(h, combat, wizard, "flaming_sphere", Vector2i(1, 0))
	var sphere := _zone(combat, "flaming_sphere")
	h._assert(not sphere.is_empty() and sphere.center == Vector2i(1, 0), "Menu Flaming Sphere appears at its point")
	var hp_before := int(a.current_hp)
	var heat: Array = await combat._resolve_spell_zone_end_turn(a, a.hex_position)
	h._assert(int(a.current_hp) < hp_before, "A goblin ending its turn within 5 feet takes Fire damage (lost=%d)" % (hp_before - int(a.current_hp)))
	var move := _feature(combat, "shared_zone_move")
	h._assert(move >= 0 and combat.hud.feature_list.get_item_text(move).begins_with("Move Flaming Sphere"), "The same turn's Features menu offers Move Flaming Sphere")
	hp_before = int(b.current_hp)
	if move >= 0:
		combat.hud._on_feature_selected(move)
		await h.get_tree().process_frame
		await combat._on_hex_clicked(b.hex_position)
	h._assert(int(b.current_hp) < hp_before and sphere.center != b.hex_position and not combat.turn_budget.can_spend("bonus_action"), "Rolling the sphere into a goblin makes it save, stops the sphere and spends the Bonus Action")
	h._teardown_scene(combat)
	h._exit_test()

## Automated regression checks for the 2026-12-04 playtest bugs (Steps 22, 28, 29).
class_name PlaytestRegressionChecks
extends RefCounted

const DUNGEON_SCENE := preload("res://scenes/dungeon.tscn")


static func run(_assert: Callable) -> void:
	_check_counterspell_chronicle_actor(_assert)
	_check_local_room_layout_and_hit_die_refresh(_assert)
	_check_ordinary_arena_cleanup_no_room_crash(_assert)
	_check_goblin_chief_non_save_actor_actions(_assert)
	_check_spell_effects_reconcile_missing_concentration(_assert)


static func _check_counterspell_chronicle_actor(_assert: Callable) -> void:
	var past_activity := ActivityHistory.prepare_snapshot(ActivityHistory.serialize())
	var past_state := GameManager.current_state
	GameManager.current_state = GameManager.GameState.COMBAT
	ActivityHistory.clear()

	# 1. Monster/target caster ("Lich King") resists player ("Aldric") Counterspell.
	var lich := _make_caster("Lich King", "wizard", 30, 14)
	var aldric := _make_caster("Aldric", "wizard", 10, 1)
	_grant_counterspell(aldric)

	var ctx := SpellResolutionContext.new()
	ctx.caster = lich
	ctx.spell = DataLoader.get_spell("fireball").duplicate(true)
	ctx.spell_definition_id = "fireball"
	ctx.slot_level = 3
	ctx.observers = [aldric]
	ctx.decisions = {"counterspell:Aldric": true}

	var result := CastInterruptionRules.resolve_cancellation(ctx)
	_assert.call(result.is_empty(), "Playtest Step 29: successful Counterspell save lets the cast continue")
	_assert.call(
		str(ctx.decisions.get("counterspell_saved_by", "")) == "Lich King",
		"Playtest Step 29: counterspell_saved_by credits the saving caster ('Lich King'), not the Counterspell caster ('Aldric')"
	)

	# 2. Player ("Elara") resists enemy ("Lich King") Counterspell through SpellCastReactions + Chronicle log.
	var elara := _make_caster("Elara", "wizard", 30, 16)
	var lich_observer := _make_caster("Lich King", "wizard", 12, 1)
	_grant_counterspell(lich_observer)

	var log_hud := CombatHUD.new()
	var log_label := RichTextLabel.new()
	log_hud.add_child(log_label)
	log_hud.log_text = log_label

	var cast := SpellCastContext.new()
	cast.caster = elara
	cast.spell = DataLoader.get_spell("fireball").duplicate(true)
	cast.slot_level_used = 3
	cast.hud = log_hud
	cast.counterspell_observers = [lich_observer]
	cast.counterspell_decisions = {"counterspell:Lich King": true}

	var interrupted := SpellCastReactions.interrupt_before_effects(cast)
	_assert.call(not interrupted, "Playtest Step 29: Elara's successful CON save prevents interruption")
	_assert.call(
		str(cast.counterspell_decisions.get("counterspell_saved_by", "")) == "Elara",
		"Playtest Step 29: SpellCastReactions records 'Elara' as the creature that resisted Counterspell"
	)

	# Publish through the same Chronicle path used by SpellCastResults._finish_spell_cast / CombatState.
	if cast.counterspell_decisions.has("counterspell_saved_by"):
		log_hud.add_log("[color=yellow]%s resists Counterspell; the spell continues.[/color]" % str(cast.counterspell_decisions["counterspell_saved_by"]))

	var entries: Array = ActivityHistory.get_records()
	var found_elara := false
	var found_wrong_actor := false
	for entry in entries:
		var summary := str(entry.get("summary", ""))
		if "Elara resists Counterspell" in summary:
			found_elara = true
		if "Lich King resists Counterspell" in summary:
			found_wrong_actor = true
	_assert.call(
		found_elara and not found_wrong_actor,
		"Playtest Step 29: Chronicle credits Elara (saving caster) and never Lich King (Counterspell caster)"
	)

	log_hud.free()
	ActivityHistory.apply_prepared_snapshot(past_activity)
	GameManager.current_state = past_state


static func _check_local_room_layout_and_hit_die_refresh(_assert: Callable) -> void:
	var past_clock := GameManager.campaign_elapsed_seconds
	var past_campaign: Dictionary = GameManager.active_campaign
	var past_dungeon: Dictionary = GameManager.active_dungeon_state
	var past_ledger := SaveManager._serialize_campaign_ledger()
	var past_activity := ActivityHistory.prepare_snapshot(ActivityHistory.serialize())
	var past_state := GameManager.current_state
	var past_transition: Dictionary = GameManager.transition_context
	var past_in_progress := GameManager.game_in_progress
	var past_test_mode := GameManager.test_mode

	PlayerManager.reset()
	PartyManager.reset()
	GameManager.test_mode = true
	GameManager.game_in_progress = true
	GameManager.active_campaign = DataLoader.get_campaign("the_lost_crown")
	GameManager.current_state = GameManager.GameState.DUNGEON
	GameManager.active_dungeon_state = {}
	GameManager.transition_context = {"dungeon_id": "ruins_of_ashvale"}
	if "enter_dungeon_1" not in GameManager.completed_milestones:
		GameManager.completed_milestones.append("enter_dungeon_1")
	GameManager.campaign_elapsed_seconds = 0

	var cleric := _register_member("Playtest Cleric", "human", "cleric")
	var scout := _register_member("Playtest Scout", "human", "fighter")
	scout.current_hp = mini(5, scout.max_hp - 5)
	scout.inventory.add_item("caltrops")
	scout.inventory.copies.sync(scout.inventory)

	var tree := Engine.get_main_loop() as SceneTree
	var dungeon: DungeonState = DUNGEON_SCENE.instantiate()
	tree.root.add_child(dungeon)

	var side := Vector2i.ZERO
	for coord in dungeon.rooms:
		if dungeon.rooms[coord].positioned_trap:
			side = coord
			break
	if side == Vector2i.ZERO and not dungeon.rooms.is_empty():
		side = dungeon.rooms.keys()[0]

	dungeon.hex_grid.hex_clicked.emit(side)
	var view: LocalRoomView = dungeon.local_view
	_assert.call(view != null and view.panel != null and view.panel_scroll != null, "Playtest Step 22: LocalRoomView mounts inside a ScrollContainer")

	if view != null and view.panel != null and view.panel_scroll != null:
		var shell := view.hud.get_node_or_null("Root") as VttShell
		var item_row := view.panel.find_child("RoomItemRow", true, false) as Container
		var item_action_row := view.panel.find_child("RoomItemActionRow", true, false) as Container

		# Step 28: Inventory row and item action row wrap cleanly (no horizontal clip at 1280px or 2560px).
		_assert.call(
			item_row is HFlowContainer and item_action_row is HFlowContainer,
			"Playtest Step 28: RoomItemRow and RoomItemActionRow use HFlowContainer so buttons wrap instead of overflowing horizontally"
		)
		_assert.call(
			view.panel_scroll.horizontal_scroll_mode == ScrollContainer.SCROLL_MODE_DISABLED,
			"Playtest Step 28: LocalRoomScroll constrains children horizontally to the dock width"
		)

		if shell != null:
			shell.set_anchors_preset(Control.PRESET_TOP_LEFT)
		for width: float in [1280.0, 2560.0]:
			var height := 720.0 if width < 2000.0 else 1440.0
			if shell != null:
				shell.size = Vector2(width, height)
				shell.notification(Control.NOTIFICATION_RESIZED)
			view._update_panel_height()
			var middle_width := width - 72.0 - (380.0 if width > 1600.0 else 320.0)
			var panel_min_x := view.panel.get_combined_minimum_size().x
			var use_btn_min_x := view.use_item_button.get_combined_minimum_size().x
			_assert.call(
				panel_min_x <= middle_width,
				"Playtest Step 28: LocalRoomActions minimum width (%.1f) fits within %.0fpx dock (%.1fpx available) without clipping Use" % [panel_min_x, width, middle_width]
			)
			_assert.call(
				use_btn_min_x > 0.0 and use_btn_min_x <= middle_width,
				"Playtest Step 28: inventory Use button minimum width (%.1f) fits inside %.0fpx viewport" % [use_btn_min_x, width]
			)

		# Step 22b: At default 1280x720, LocalRoomScroll leaves clear room for the hex board and stays inside the viewport.
		if shell != null:
			shell.size = Vector2(1280.0, 720.0)
			shell.notification(Control.NOTIFICATION_RESIZED)
		view._update_panel_height()
		var scroll_min_y := view.panel_scroll.custom_minimum_size.y
		var remaining_for_board := 720.0 - 48.0 - scroll_min_y - 24.0
		_assert.call(
			scroll_min_y >= 180.0 and scroll_min_y <= 300.0 and remaining_for_board >= 350.0,
			"Playtest Step 22: at 1280x720, LocalRoomScroll height (%.1fpx) keeps the room board visible (~%.1fpx) and lower controls scrollable" % [scroll_min_y, remaining_for_board]
		)

		# Step 22a: Spending a Hit Die immediately refreshes the party rail HP without waiting for another room action.
		var flush_calls := {"count": 0}
		var original_flush := view.flush
		view.flush = func():
			flush_calls.count += 1
			if original_flush.is_valid():
				original_flush.call()

		var hp_before := scout.current_hp
		var rail_before := _party_rail_hp_text(shell, scout)
		RestRules.begin_hit_dice_spending([scout], view.hud)
		var modal: Node = RestRules._active_hit_dice_modal
		var spend_buttons: Dictionary = modal.get_meta("spend_buttons", {}) if modal != null and is_instance_valid(modal) else {}
		var spend_btn: Button = spend_buttons.get("fighter") as Button
		_assert.call(spend_btn != null, "Playtest Step 22: Hit Die modal opened for damaged Scout")
		if spend_btn != null:
			spend_btn.pressed.emit()
			var hp_after := scout.current_hp
			var rail_after := _party_rail_hp_text(shell, scout)
			var sidebar_text := _sidebar_hp_text(view.hud, scout)
			_assert.call(
				hp_after > hp_before,
				"Playtest Step 22: spending a Hit Die healed Scout (%d -> %d)" % [hp_before, hp_after]
			)
			_assert.call(
				flush_calls.count >= 1,
				"Playtest Step 22: spending a Hit Die immediately flushed room state"
			)
			_assert.call(
				rail_before == ("%d/%d" % [hp_before, scout.max_hp]) and rail_after == ("%d/%d" % [hp_after, scout.max_hp]) and ("HP: %d / %d" % [hp_after, scout.max_hp]) in sidebar_text,
				"Playtest Step 22: party rail HP refreshed immediately after Hit Die ('%s' -> '%s', sidebar '%s')" % [rail_before, rail_after, sidebar_text]
			)
		view.flush = original_flush
		_room_pieces_checks(_assert, view, shell, cleric, scout)

	RestRules.reset_windows()
	if dungeon.local_view != null:
		dungeon.local_view.stop()
		var rest_row: Node = dungeon.hud.btn_rest.get_parent()
		_assert.call(rest_row.get_parent() == dungeon.hud.find_child("DockBox", true, false).get_child(0) and (not dungeon.hud.get_node("Root") is VttShell or dungeon.hud.get_node("Root").pack == null), "Table pieces (step 4): leaving the room puts the dock's own row back and takes the pack away")
	# Free queued Hit Die overlays and panel_scroll synchronously so headless exit has 0 leaks.
	for child in dungeon.hud.get_children():
		if child.is_queued_for_deletion():
			dungeon.hud.remove_child(child)
			child.free()
	var dock_box := dungeon.hud.find_child("DockBox", true, false)
	if dock_box != null and dock_box.get_child_count() > 0:
		var margin := dock_box.get_child(0)
		for child in margin.get_children():
			if child.is_queued_for_deletion():
				margin.remove_child(child)
				child.free()
	tree.root.remove_child(dungeon)
	dungeon.free()

	PartyManager.reset()
	PlayerManager.reset()
	GameManager.campaign_elapsed_seconds = past_clock
	GameManager.active_campaign = past_campaign
	GameManager.active_dungeon_state = past_dungeon
	SaveManager._apply_campaign_ledger(past_ledger)
	ActivityHistory.apply_prepared_snapshot(past_activity)
	GameManager.current_state = past_state
	GameManager.transition_context = past_transition
	GameManager.game_in_progress = past_in_progress
	GameManager.test_mode = past_test_mode


## UI direction step 4: the room's controls as lists and a pack strip. The old
## rows still run the rules; these checks prove the lists reach them.
static func _room_pieces_checks(_assert: Callable, view: LocalRoomView, shell: VttShell, cleric: Character, scout: Character) -> void:
	var prior := RoomVerbs.open_in_tests
	RoomVerbs.open_in_tests = true
	var holder := view.panel_scroll.get_parent() as Control
	_assert.call(holder.clip_contents and holder.size == Vector2.ZERO and view.room_dock.is_visible_in_tree() and view.panel.is_visible_in_tree(), "Table pieces (step 4): the old room rows sit in a zero-size clipped holder (still visible, so their popups open) and the card shows the room dock")
	if shell != null:
		shell._process(0.0)
		_assert.call(shell.card.get_combined_minimum_size().y < 200.0, "Table pieces (step 4): the card stays small in a room (%.0f px tall)" % shell.card.get_combined_minimum_size().y)
	RoomVerbs.open_self(view, Vector2(300, 300))
	var list := VerbList.live
	var labels: Array = list.rows.map(func(row): return str(row.label)) if list != null else []
	_assert.call("Search" in labels and "Search by: Look ▸" in labels and "Help a check" in labels, "Table pieces (step 4): your own list holds Search, its sense and Help a check (%s)" % ", ".join(labels.slice(0, 8)))
	if list != null:
		list.choose(labels.find("Search by: Look ▸"))
		var senses := VerbList.live
		if senses != null:
			senses.choose(1)
		var back := VerbList.live
		_assert.call(view.search_sense.selected == 1 and back != null and back.rows.any(func(row): return str(row.label) == "Search by: Listen ▸"), "Table pieces (step 4): a choice row opens its options, sets the old picker and comes back to the list")
	if shell != null:
		shell._on_medallion_clicked(scout)
	else:
		RoomVerbs.pick_actor(view, scout)
	_assert.call(view.actor() == scout and (shell == null or shell.active_character == scout), "Table pieces (step 4): clicking a medallion in a room makes that character the one acting")
	var caltrops := -1
	for index in view.items.item_count:
		if "Caltrops" in view.items.get_item_text(index): caltrops = index
	RoomVerbs.open_item(view, caltrops, Vector2(300, 500))
	var item_labels: Array = VerbList.live.rows.map(func(row): return str(row.label)) if VerbList.live != null else []
	_assert.call(caltrops >= 0 and "Use" in item_labels and "Give" in item_labels and "Eat ¼ day" not in item_labels and "Wait 8 hours" not in item_labels, "Table pieces (step 4): a pack item lists what it can do, hides what it can't, and leaves your own verbs out (%s)" % ", ".join(item_labels))
	RoomVerbs.open_ally(view, cleric, Vector2(300, 300))
	var ally := VerbList.live
	_assert.call(ally != null and str(ally.rows[0].label) == "Act as Playtest Cleric", "Table pieces (step 4): an ally's list starts with acting as them")
	if ally != null:
		ally.choose(0)
	_assert.call(view.actor() == cleric, "Table pieces (step 4): Act as switches who is acting")
	if view.objects.item_count > 0:
		view.objects.select(0)
		view.refresh()
		RoomVerbs.open_object(view, Vector2(300, 300))
		var object_labels: Array = VerbList.live.rows.map(func(row): return str(row.label)) if VerbList.live != null else []
		_assert.call("Inspect" in object_labels and "End Turn" not in object_labels and "Search" not in object_labels, "Table pieces (step 4): an object's list holds that object's verbs only (%s)" % ", ".join(object_labels))
	if shell != null:
		view.room_dock.toggle_pack()
		view.pack_strip._process(0.0)
		shell._place_pieces()
		_assert.call(shell.pack == view.pack_strip and view.pack_strip.visible and view.pack_strip.chips().size() == view.items.item_count and shell.frame_margins().w >= shell.size.y - view.pack_strip.position.y, "Table pieces (step 4): I opens the pack strip above the card, one chip per item, and the board frames above it")
		view.room_dock.toggle_pack()
	VerbList.close_live()
	RoomVerbs.open_in_tests = prior


static func _grant_counterspell(actor: Character) -> void:
	actor.known_spells.assign(["counterspell"])
	actor.features.assign([
		{"id": "fixture:playtest_counterspell", "effects": [{"type": "always_prepared_spells", "spells": ["counterspell"], "ability": "INT"}]}
	])
	actor.spell_slots = {"3": 1}
	actor.reaction_available = true


static func _make_caster(actor_name: String, class_id: String, con_score: int, int_score: int) -> Character:
	var scores := AbilityScores.new()
	scores.from_dict({"STR": 10, "DEX": 12, "CON": con_score, "INT": int_score, "WIS": 10, "CHA": 10})
	var c := Character.new()
	c.initialize(actor_name, "human", class_id, scores)
	for _i in range(4):
		c.level_up()
	return c


static func _register_member(actor_name: String, race_id: String, class_id: String) -> Character:
	var idx := PlayerManager.add_player(actor_name)
	var scores := AbilityScores.new()
	for ability in AbilityScores.ABILITIES:
		scores.set_score(ability, 14)
	var member := Character.new()
	member.initialize(actor_name, race_id, class_id, scores)
	member.level_up()
	member.level_up()
	PlayerManager.set_player_character(idx, member)
	PartyManager.register_player_character(idx, member)
	return member


static func _party_rail_hp_text(shell: VttShell, target: Character) -> String:
	if shell == null or shell.party_list == null:
		return ""
	for box in shell.party_list.get_children():
		if box.is_queued_for_deletion():
			continue
		var matched := false
		for portrait in box.find_children("*", "PartyPortrait", true, false):
			if (portrait as PartyPortrait).character == target:
				matched = true
				break
		if not matched:
			continue
		for child in box.get_children():
			if child is Label and "/" in (child as Label).text:
				return (child as Label).text
	return ""


static func _sidebar_hp_text(hud: DungeonHUD, target: Character) -> String:
	if hud == null or hud.player_list_container == null:
		return ""
	for card in hud.player_list_container.get_children():
		if card.is_queued_for_deletion():
			continue
		var labels := card.find_children("*", "Label", true, false)
		var matches_target := false
		for lbl in labels:
			if target.character_name in (lbl as Label).text:
				matches_target = true
				break
		if matches_target:
			for lbl in labels:
				var txt := (lbl as Label).text
				if txt.begins_with("HP:"):
					return txt
	return ""


static func _check_ordinary_arena_cleanup_no_room_crash(_assert: Callable) -> void:
	var past_transition: Dictionary = GameManager.transition_context
	var empty_room := {}
	GameManager.transition_context = {"local_room": empty_room}

	var zones := CombatSpellZones.new()
	zones.ground_fire_deadlines["fire_1"] = {"owner": "hero", "round": 1, "room_deadline": 120}
	zones.finish_ground_fire()
	_assert.call(
		zones.ground_fire_deadlines.is_empty(),
		"Crown playtest: finish_ground_fire clears ground_fire_deadlines even without a local room"
	)
	_assert.call(
		empty_room.is_empty(),
		"Crown playtest: finish_ground_fire does not mutate an empty local_room dict with an areas key"
	)

	var hero := _make_caster("Arena Hero", "fighter", 14, 10)
	LocalRoomCombat.capture([{"character": hero, "hex_position": Vector2i(1, 1)}], [], [])
	_assert.call(true, "Crown playtest: LocalRoomCombat.capture handles an empty local_room without crashing")

	GameManager.transition_context = {"local_room": {"areas": []}}
	LocalRoomCombat.capture([{"character": hero, "hex_position": Vector2i(1, 1)}], [], [])
	_assert.call(true, "Crown playtest: LocalRoomCombat.capture ignores a partial local_room lacking party_positions")

	GameManager.transition_context = past_transition


static func _check_goblin_chief_non_save_actor_actions(_assert: Callable) -> void:
	var past_activity := ActivityHistory.prepare_snapshot(ActivityHistory.serialize())
	var past_state := GameManager.current_state
	GameManager.current_state = GameManager.GameState.COMBAT

	var cs := CombatState.new()
	var grid := HexGrid.new()
	grid.generate_procedural(6, 6)
	var log_hud := CombatHUD.new()
	var log_label := RichTextLabel.new()
	log_hud.add_child(log_label)
	log_hud.log_text = log_label
	cs.hud = log_hud
	cs.hex_grid = grid

	var hero := _make_caster("Chief Target", "fighter", 14, 10)
	hero.reaction_available = false
	var chief := DataLoader.get_monster("goblin_chief").duplicate(true)
	chief["id"] = "goblin_chief_0"
	chief["current_hp"] = 25
	chief["max_hp"] = 25
	chief["is_alive"] = true
	chief["hex_position"] = Vector2i(2, 3)
	chief["conditions"] = {}

	cs.player_entities = [{"character": hero, "name": hero.character_name, "hex_position": Vector2i(2, 2)}]
	cs.monster_entities = [chief]
	cs.active_combatant = {"is_player": false, "entity": chief}

	var strike_idx := -1
	var rally_idx := -1
	for i in range(chief.get("actions", []).size()):
		var act_id := str(chief["actions"][i].get("id", ""))
		if act_id == "morningstar_strike":
			strike_idx = i
		elif act_id == "rally_cry":
			rally_idx = i
	_assert.call(strike_idx >= 0 and rally_idx >= 0, "Crown playtest: goblin_chief exposes morningstar_strike and rally_cry actions")

	if strike_idx >= 0:
		cs._execute_monster_actor_action(chief, hero.character_name, strike_idx)
		_assert.call(
			not log_label.text.is_empty(),
			"Crown playtest: goblin_chief morningstar_strike executes without save-step index crash"
		)

	if rally_idx >= 0:
		cs._execute_monster_actor_action(chief, hero.character_name, rally_idx)
		_assert.call(
			int(chief.get("temp_hp", 0)) == 5,
			"Crown playtest: goblin_chief rally_cry grants 5 temporary HP to the monster dict"
		)
		_assert.call(
			not SharedActorAction.is_recharged(chief.get("_action_actor"), chief["actions"][rally_idx], chief),
			"Crown playtest: goblin_chief rally_cry spends its recharge after executing"
		)

	log_hud.free()
	grid.free()
	cs.free()
	ActivityHistory.apply_prepared_snapshot(past_activity)
	GameManager.current_state = past_state


static func _check_spell_effects_reconcile_missing_concentration(_assert: Callable) -> void:
	var caster := _make_caster("Reconcile Caster", "wizard", 12, 14)
	var target := _make_caster("Reconcile Target", "fighter", 14, 10)
	target.spell_effects["actor_action:test"] = {
		"source_id": "actor_action:test",
		"spell_id": "rally_cry",
		"remaining_seconds": 60,
		"conditions": ["blessed"],
	}
	target.conditions["blessed"] = 10
	target.condition_sources["blessed"] = {"actor_action:test": 10}

	SpellEffects.reconcile([caster], [target])
	_assert.call(
		target.spell_effects.has("actor_action:test"),
		"Crown playtest: SpellEffects.reconcile tolerates records missing concentration and caster_id keys"
	)

	SpellEffects.grant(target, {"source_id": "actor_action:grant_test", "spell_id": "test_effect", "remaining_seconds": 60}, "poisoned")
	_assert.call(
		target.spell_effects.has("actor_action:grant_test") and target.spell_effects["actor_action:grant_test"].has("concentration"),
		"Crown playtest: SpellEffects.grant defaults missing concentration key to false"
	)

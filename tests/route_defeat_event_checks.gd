## Automated regression checks for route, defeat transition, and EventDialog layering bugs.
class_name RouteDefeatEventChecks
extends RefCounted

const OVERWORLD_SCENE := preload("res://scenes/overworld.tscn")
const DUNGEON_SCENE := preload("res://scenes/dungeon.tscn")


static func run(_assert: Callable) -> void:
	_check_companion_aware_party_wipe(_assert)
	_check_queued_overlapping_defeat_transition(_assert)
	_check_event_dialog_canvas_layer_and_cleanup(_assert)


static func _check_companion_aware_party_wipe(_assert: Callable) -> void:
	var past_campaign: Dictionary = GameManager.active_campaign
	PlayerManager.reset()
	PartyManager.reset()

	# 1-seat player dies while no companions are registered in PartyManager -> fallback still reports wiped.
	var seat_idx := PlayerManager.add_player("Lead")
	var lead := _make_character("Lead", "human", "fighter")
	lead.current_hp = 0
	lead.is_alive = false
	PlayerManager.set_player_character(seat_idx, lead)
	_assert.call(
		PlayerManager.is_party_wiped(),
		"Route/Defeat: is_party_wiped() falls back to players when PartyManager has no active characters"
	)

	# Register lead and recruit a living companion (Aldric) into PartyManager.
	PartyManager.register_player_character(seat_idx, lead)
	var campaign: Dictionary = DataLoader.get_campaign("the_lost_crown")
	PartyManager.initialize_campaign_companions(campaign.get("companions", {}))
	var recruited := PartyManager.recruit_companion("aldric")
	var aldric := PartyManager.get_companion_character("aldric")
	_assert.call(
		recruited and aldric != null and aldric.is_alive,
		"Route/Defeat: Aldric recruited and alive in PartyManager"
	)
	_assert.call(
		not PlayerManager.is_party_wiped(),
		"Route/Defeat: is_party_wiped() is false when lead seat is dead but companion Aldric is alive"
	)

	# Kill Aldric as well -> now all active party members are dead -> wiped.
	aldric.current_hp = 0
	aldric.is_alive = false
	_assert.call(
		PlayerManager.is_party_wiped(),
		"Route/Defeat: is_party_wiped() is true when both lead seat and all active companions are dead"
	)

	PartyManager.reset()
	PlayerManager.reset()
	GameManager.active_campaign = past_campaign


static func _check_queued_overlapping_defeat_transition(_assert: Callable) -> void:
	var past_state := GameManager.current_state
	var past_context: Dictionary = GameManager.transition_context
	var past_in_progress := GameManager.game_in_progress
	var past_overlay := GameManager._transition_overlay
	var past_has_queued := GameManager._has_queued_transition
	var past_queued_state := GameManager._queued_state
	var past_queued_context: Dictionary = GameManager._queued_context

	# Simulate an active transition overlay (as when DUNGEON/OVERWORLD fade-in is still running).
	var dummy_overlay := CanvasLayer.new()
	GameManager.add_child(dummy_overlay)
	GameManager._transition_overlay = dummy_overlay
	GameManager._has_queued_transition = false
	GameManager._queued_state = GameManager.GameState.MAIN_MENU
	GameManager._queued_context = {}
	GameManager.current_state = GameManager.GameState.DUNGEON
	GameManager.game_in_progress = true

	_assert.call(
		GameManager.is_transitioning(),
		"Route/Defeat: GameManager reports transitioning while overlay is active"
	)

	# Overlapping end_game(false) -> change_state(DEFEAT) must queue instead of dropping.
	GameManager.end_game(false, "The party was defeated in the dungeon.")
	_assert.call(
		GameManager._has_queued_transition and GameManager._queued_state == GameManager.GameState.DEFEAT,
		"Route/Defeat: overlapping DEFEAT transition is queued instead of dropped"
	)
	_assert.call(
		str(GameManager._queued_context.get("reason", "")) == "The party was defeated in the dungeon.",
		"Route/Defeat: queued DEFEAT transition preserves its context"
	)

	# Finish the active overlay and dispatch the queued transition.
	GameManager.remove_child(dummy_overlay)
	dummy_overlay.free()
	GameManager._transition_overlay = null

	var dispatched := GameManager._dispatch_queued_transition()
	_assert.call(
		dispatched and not GameManager._has_queued_transition,
		"Route/Defeat: queued DEFEAT transition dispatches and clears the queue"
	)
	_assert.call(
		GameManager.current_state == GameManager.GameState.DEFEAT,
		"Route/Defeat: dispatching queued transition enters GameState.DEFEAT"
	)

	# Synchronously clean up the new transition overlay created by change_state(DEFEAT).
	if is_instance_valid(GameManager._transition_overlay):
		var created_overlay := GameManager._transition_overlay
		GameManager._transition_overlay = null
		if created_overlay.get_parent() == GameManager:
			GameManager.remove_child(created_overlay)
		created_overlay.free()

	# Also verify exit_combat("defeat") routes directly to DEFEAT.
	GameManager.current_state = GameManager.GameState.COMBAT
	GameManager.transition_context = {"return_state": GameManager.GameState.OVERWORLD}
	GameManager.game_in_progress = true
	GameManager.exit_combat("defeat")
	_assert.call(
		GameManager.current_state == GameManager.GameState.DEFEAT,
		"Route/Defeat: exit_combat('defeat') routes directly to GameState.DEFEAT"
	)
	if is_instance_valid(GameManager._transition_overlay):
		var defeat_overlay := GameManager._transition_overlay
		GameManager._transition_overlay = null
		if defeat_overlay.get_parent() == GameManager:
			GameManager.remove_child(defeat_overlay)
		defeat_overlay.free()

	GameManager.current_state = past_state
	GameManager.transition_context = past_context
	GameManager.game_in_progress = past_in_progress
	GameManager._transition_overlay = past_overlay
	GameManager._has_queued_transition = past_has_queued
	GameManager._queued_state = past_queued_state
	GameManager._queued_context = past_queued_context


static func _check_event_dialog_canvas_layer_and_cleanup(_assert: Callable) -> void:
	var past_campaign: Dictionary = GameManager.active_campaign
	var past_dungeon: Dictionary = GameManager.active_dungeon_state
	var past_state := GameManager.current_state
	var past_context: Dictionary = GameManager.transition_context
	var past_in_progress := GameManager.game_in_progress
	var past_test_mode := GameManager.test_mode
	var past_activity := ActivityHistory.prepare_snapshot(ActivityHistory.serialize())
	var past_ledger := SaveManager._serialize_campaign_ledger()

	PlayerManager.reset()
	PartyManager.reset()
	GameManager.test_mode = true
	GameManager.game_in_progress = true
	GameManager.active_campaign = DataLoader.get_campaign("the_lost_crown")
	if "enter_dungeon_1" not in GameManager.completed_milestones:
		GameManager.completed_milestones.append("enter_dungeon_1")

	var idx := PlayerManager.add_player("Scout")
	var scout := _make_character("Scout", "human", "fighter")
	PlayerManager.set_player_character(idx, scout)
	PartyManager.register_player_character(idx, scout)

	var tree := Engine.get_main_loop() as SceneTree
	var simple_event := {
		"id": "route_check_event",
		"name": "Waystone Shrine",
		"description": "A quiet shrine sits beside the road.",
		"type": "normal",
		"effects": [],
	}

	# 1. Overworld EventDialog mounts on a CanvasLayer above OverworldHUD and cleans up when freed.
	GameManager.current_state = GameManager.GameState.OVERWORLD
	GameManager.transition_context = {}
	var overworld: OverworldState = OVERWORLD_SCENE.instantiate()
	tree.root.add_child(overworld)
	overworld._trigger_event_ui(simple_event)

	var ow_dialog: EventDialog = GameManager.active_event_dialog as EventDialog
	var ow_layer: CanvasLayer = ow_dialog.get_parent() as CanvasLayer if ow_dialog != null else null
	_assert.call(
		ow_dialog != null and ow_layer != null and ow_layer.layer >= 20 and ow_layer.layer > overworld.hud.layer,
		"Route/EventDialog: Overworld EventDialog mounts on CanvasLayer above HUD (layer=%d, hud=%d)" % [
			ow_layer.layer if ow_layer != null else -1,
			overworld.hud.layer,
		]
	)
	if ow_dialog != null:
		ow_layer.remove_child(ow_dialog)
		ow_dialog.free()
		_assert.call(
			ow_layer.is_queued_for_deletion(),
			"Route/EventDialog: Overworld EventDialogLayer queues for cleanup when dialog exits"
		)
	if ow_layer != null and is_instance_valid(ow_layer):
		if ow_layer.get_parent() != null:
			ow_layer.get_parent().remove_child(ow_layer)
		ow_layer.free()
	tree.root.remove_child(overworld)
	overworld.free()

	# 2. Dungeon EventDialog mounts on a CanvasLayer above DungeonHUD and cleans up when freed.
	GameManager.current_state = GameManager.GameState.DUNGEON
	GameManager.active_dungeon_state = {}
	GameManager.transition_context = {"dungeon_id": "ruins_of_ashvale"}
	var dungeon: DungeonState = DUNGEON_SCENE.instantiate()
	tree.root.add_child(dungeon)
	var sample_room: Room = dungeon.rooms.values()[0] if not dungeon.rooms.is_empty() else Room.new()
	dungeon._trigger_dungeon_event_ui(simple_event, sample_room)

	var dg_dialog: EventDialog = GameManager.active_event_dialog as EventDialog
	var dg_layer: CanvasLayer = dg_dialog.get_parent() as CanvasLayer if dg_dialog != null else null
	_assert.call(
		dg_dialog != null and dg_layer != null and dg_layer.layer >= 20 and dg_layer.layer > dungeon.hud.layer,
		"Route/EventDialog: Dungeon EventDialog mounts on CanvasLayer above HUD (layer=%d, hud=%d)" % [
			dg_layer.layer if dg_layer != null else -1,
			dungeon.hud.layer,
		]
	)
	if dg_dialog != null:
		dg_layer.remove_child(dg_dialog)
		dg_dialog.free()
		_assert.call(
			dg_layer.is_queued_for_deletion(),
			"Route/EventDialog: Dungeon EventDialogLayer queues for cleanup when dialog exits"
		)
	if dg_layer != null and is_instance_valid(dg_layer):
		if dg_layer.get_parent() != null:
			dg_layer.get_parent().remove_child(dg_layer)
		dg_layer.free()
	tree.root.remove_child(dungeon)
	dungeon.free()

	PartyManager.reset()
	PlayerManager.reset()
	GameManager.active_campaign = past_campaign
	GameManager.active_dungeon_state = past_dungeon
	GameManager.current_state = past_state
	GameManager.transition_context = past_context
	GameManager.game_in_progress = past_in_progress
	GameManager.test_mode = past_test_mode
	SaveManager._apply_campaign_ledger(past_ledger)
	ActivityHistory.apply_prepared_snapshot(past_activity)


static func _make_character(actor_name: String, race_id: String, class_id: String) -> Character:
	var scores := AbilityScores.new()
	for ability in AbilityScores.ABILITIES:
		scores.set_score(ability, 14)
	var member := Character.new()
	member.initialize(actor_name, race_id, class_id, scores)
	return member

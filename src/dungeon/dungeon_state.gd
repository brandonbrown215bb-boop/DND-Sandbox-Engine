## Dungeon State Controller
## Manages room-by-room exploration during dungeon crawls, handling events and boss encounters.
class_name DungeonState
extends Node2D

@onready var hex_grid: HexGrid = $HexGrid
@onready var hud: DungeonHUD = $DungeonHUD
@onready var camera: Camera2D = get_node_or_null("Camera2D")
@onready var event_dialog_scene := preload("res://scenes/ui/event_dialog.tscn")

var dungeon_id: String = ""
var dungeon_data: Dictionary = {}
var rooms: Dictionary = {} # Vector2i -> Room
var party_position := Vector2i.ZERO
var boss_defeated := false
## Room whose encounter is currently in combat. It remains uncleared until victory.
var pending_combat_room_id: int = -1
var local_rooms: Dictionary = {}
var local_room_id: String = ""
var local_view: LocalRoomView
var exit_button: Button
var _is_animating_move: bool = false


## The quest note's heading: the dungeon, and the room you're in.
func place_name() -> String:
	var dungeon := str(dungeon_data.get("name", dungeon_id.capitalize()))
	if is_instance_valid(local_view):
		var room := str(local_view.state.get("name", ""))
		return dungeon if room.is_empty() else "%s · %s" % [dungeon, room]
	return dungeon + (" · entrance" if party_position == Vector2i.ZERO else "")

func _exit_tree() -> void:
	_is_animating_move = false


func _ready() -> void:
	# Connect grid click signals
	hex_grid.hex_clicked.connect(_on_room_clicked)

	# Wire the dungeon HUD's system row (Rest/Save/Menu/Settings/Sheet).
	# No End Turn — the dungeon is not turn-based. Real BaseHUD split, not a
	# hidden button (the BtnEndTurn node no longer exists in dungeon.tscn).
	hud.rest_pressed.connect(_on_rest_pressed)
	hud.save_pressed.connect(_on_save_pressed)
	hud.menu_pressed.connect(_on_menu_pressed)
	hud.settings_pressed.connect(_on_settings_pressed)
	hud.sheet_pressed.connect(_on_sheet_pressed)
	exit_button = Button.new()
	exit_button.text = "Leave dungeon"
	exit_button.pressed.connect(func():
		if not _is_animating_move and party_position == Vector2i.ZERO and local_view == null:
			_save_dungeon_state_to_manager()
			GameManager.exit_dungeon())
	hud.btn_rest.get_parent().add_child(exit_button)

	# Center the hex grid in the visible area to the left of the sidebar
	hex_grid.position = Vector2.ZERO

	# Get active dungeon ID from GameManager context or existing state
	if not GameManager.active_dungeon_state.is_empty():
		dungeon_id = GameManager.active_dungeon_state.get("dungeon_id", "")
	else:
		dungeon_id = GameManager.transition_context.get("dungeon_id", "ruins_of_ashvale")
	
	# Fetch details from active campaign
	var campaign = GameManager.active_campaign
	var dungeons: Dictionary = campaign.get("dungeons", {})
	dungeon_data = dungeons.get(dungeon_id, {})

	if dungeon_data.is_empty():
		push_error("[DungeonState] Dungeon configuration not found for: %s" % dungeon_id)
		GameManager.exit_dungeon()
		return

	# Setup HUD
	hud.clear_logs()
	hud.add_log("[color=purple]Entered Dungeon: %s[/color]" % dungeon_data.get("name", dungeon_id))
	hud.add_log(dungeon_data.get("description", ""))

	var is_restored := false
	if not GameManager.active_dungeon_state.is_empty() and GameManager.active_dungeon_state.get("dungeon_id") == dungeon_id:
		rooms.clear()
		var saved_rooms = GameManager.active_dungeon_state.get("rooms", [])
		if saved_rooms is Array:
			for room_data in saved_rooms:
				if room_data is Dictionary:
					var restored_room := Room.from_dict(room_data)
					rooms[restored_room.coord] = restored_room
		elif saved_rooms is Dictionary:
			# Scene transitions keep the in-memory active dungeon state between
			# scenes. SaveManager converts this runtime dictionary to Room DTOs
			# before writing disk saves, but a normal combat return must be able to
			# consume the live Room values without dropping the encounter map.
			for room_value in saved_rooms.values():
				if room_value is Room:
					rooms[room_value.coord] = room_value
				elif room_value is Dictionary:
					var restored_room := Room.from_dict(room_value)
					rooms[restored_room.coord] = restored_room
		else:
			rooms = {}
		var saved_position = GameManager.active_dungeon_state.get("party_position", Vector2i.ZERO)
		if saved_position is Array and saved_position.size() >= 2:
			party_position = Vector2i(int(saved_position[0]), int(saved_position[1]))
		elif saved_position is Vector2i:
			party_position = saved_position
		else:
			party_position = Vector2i.ZERO
		boss_defeated = GameManager.active_dungeon_state.get("boss_defeated", false)
		local_rooms = GameManager.active_dungeon_state.get("local_rooms", {}).duplicate(true)
		local_room_id = str(GameManager.active_dungeon_state.get("local_room_id", ""))
		pending_combat_room_id = int(GameManager.active_dungeon_state.get("pending_combat_room_id", -1))
		is_restored = true
	else:
		# Generate rooms
		rooms = DungeonGenerator.generate_dungeon(dungeon_data)
		party_position = Vector2i.ZERO
		var already_cleared := dungeon_id in GameManager.cleared_dungeons
		if already_cleared:
			# A cleared dungeon is still visitable, but its one-time encounters and
			# rewards cannot be replayed after the active state was discarded.
			for room in rooms.values():
				room.is_cleared = true
				room.is_revealed = true
			boss_defeated = true
		else:
			# Trigger Milestone Enter if specified
			var milestone_enter = dungeon_data.get("milestone_enter")
			if milestone_enter != null:
				GameManager.check_milestone(str(milestone_enter))
			boss_defeated = false
		pending_combat_room_id = -1
		_save_dungeon_state_to_manager()
		if already_cleared:
			hud.add_log("[color=yellow]This dungeon has already been cleared. Its rewards cannot be claimed again.[/color]")

	# Map rooms to HexGrid
	_build_tactical_rooms_grid()
	
	# Process combat result if returning from combat
	var combat_result: String = GameManager.transition_context.get("combat_result", "")
	if not combat_result.is_empty():
		GameManager.transition_context["combat_result"] = ""
		_handle_combat_result(combat_result)
	elif _clear_reward_pending():
		hud.add_log("[color=yellow]The dungeon reward is still unclaimed. Make backpack space, then click the boss room to claim it.[/color]")
	var reward_message := str(GameManager.transition_context.get("event_reward_message", ""))
	if not reward_message.is_empty():
		hud.add_log(reward_message)

	_highlight_accessible_rooms()
	if not local_room_id.is_empty():
		_enter_local_room(local_room_id)
	_configure_board_view()
	hud.update_hud()


func _get_board_3d() -> CombatBoard3D:
	return get_node_or_null("Board3DLayer/Board3DViewportContainer/Board3DViewport/CombatBoard3D") as CombatBoard3D


func _configure_board_view() -> void:
	var board_layer := get_node_or_null("Board3DLayer") as CanvasLayer
	var board_viewport := get_node_or_null("Board3DLayer/Board3DViewportContainer/Board3DViewport") as SubViewport
	var board_3d := _get_board_3d()
	if board_layer == null or board_viewport == null or board_3d == null:
		return
	var enable_3d := not HexMultiMeshRenderer.is_headless()
	if enable_3d:
		hex_grid.visible = false
		hex_grid.set_process_input(false)
		hex_grid.set_process_unhandled_input(false)
		board_layer.visible = true
		board_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		board_3d.set_process(true)
		board_3d.set_process_unhandled_input(true)
		var shell := hud.get_node_or_null("Root") as VttShell if hud != null else null
		board_3d.bind(hex_grid, shell, DataLoader.get_item, DataLoader.get_race)
		if not board_3d.hex_clicked.is_connected(_on_board_3d_clicked):
			board_3d.hex_clicked.connect(_on_board_3d_clicked)
	else:
		board_layer.visible = false
		board_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
		board_3d.set_process(false)
		board_3d.set_process_unhandled_input(false)


func _on_board_3d_clicked(coord: Vector2i) -> void:
	if hex_grid != null:
		hex_grid.hex_clicked.emit(coord)


func _build_tactical_rooms_grid() -> void:
	hex_grid.tiles.clear()
	for coord in rooms:
		var room: Room = rooms[coord]
		var tile := HexTile.new()
		tile.coord = coord
		
		# Map RoomType to a visual terrain representation
		match room.type:
			Room.RoomType.ENTRANCE:
				tile.terrain = HexTile.TerrainType.TOWN
				tile.location_name = "Entrance"
			Room.RoomType.COMBAT:
				tile.terrain = HexTile.TerrainType.SWAMP
				tile.location_name = "Encounter"
			Room.RoomType.TRAP:
				tile.terrain = HexTile.TerrainType.ROAD
				tile.location_name = "Event Room"
			Room.RoomType.LOOT:
				tile.terrain = HexTile.TerrainType.DESERT
				tile.location_name = "Chest"
			Room.RoomType.BOSS:
				tile.terrain = HexTile.TerrainType.DUNGEON_ENTRANCE
				tile.location_name = "Boss Room"
			_:
				tile.terrain = HexTile.TerrainType.PLAINS
				tile.location_name = "Empty Room"

		tile.is_revealed = room.is_revealed or room.is_visited or (coord == Vector2i.ZERO)
		tile.is_visible = true
		hex_grid.add_tile(tile)


func _update_party_token() -> void:
	if hex_grid == null or local_view != null:
		return
	hex_grid.clear_entities()
	var p_data := PlayerManager.get_active_player()
	var members := PartyManager.get_active_characters()
	var leader: Character = members[0] if not members.is_empty() else null
	var entity := {
		"id": "party",
		"hex_position": party_position,
		"color": p_data.get("color", Color(0.35, 0.72, 0.98)),
		"is_player": true,
		"player_index": PlayerManager.active_player_index,
	}
	if leader != null:
		entity["character"] = leader
	hex_grid.add_entity(entity)


func _highlight_accessible_rooms() -> void:
	hex_grid.clear_highlights()
	_update_party_token()
	
	# Can move to any adjacent room that is already generated
	var neighbors := HexUtils.get_neighbors(party_position)
	var highlights := {}
	
	# Draw active player position
	highlights[party_position] = HexHighlight.HIGHLIGHT_COLORS[HexHighlight.HighlightType.SELECTED]

	for neighbor in neighbors:
		if neighbor in rooms:
			# Reveal adjacent rooms (fog of war lift)
			var room: Room = rooms[neighbor]
			room.is_revealed = true
			hex_grid.reveal_tile(neighbor)
			highlights[neighbor] = HexHighlight.HIGHLIGHT_COLORS[HexHighlight.HighlightType.MOVEMENT]

	hex_grid.set_highlights(highlights)
	_save_dungeon_state_to_manager()


func _on_room_clicked(coord: Vector2i) -> void:
	if _is_animating_move:
		return
	if local_view != null:
		local_view.click(coord)
		return
	if coord == party_position:
		var current: Room = rooms.get(coord)
		if current == null: return
		if _clear_reward_pending() and current.type == Room.RoomType.BOSS: _clear_dungeon_successfully()
		elif current.positioned_trap: _enter_local_room(str(current.id))
		elif current.type in [Room.RoomType.LOOT, Room.RoomType.TRAP] and not current.is_cleared: _resolve_room_encounter(current)
		elif dungeon_data.get("tactical_rooms", {}).has(str(current.id)): _enter_local_room(str(current.id))
		return

	# Must be neighbor room
	var dist := HexUtils.get_distance(party_position, coord)
	if dist > 1 or coord not in rooms:
		return

	var departing: Room = rooms[party_position]
	var source: Dictionary = local_rooms.get(str(departing.id), {})
	if source.get("containment_occupants", []).any(func(r): return r.container_kind == "character" or r.occupant_kind == "character"):
		var arriving: Room = rooms[coord]
		var target_id := str(arriving.id)
		var definition: Dictionary = dungeon_data.get("tactical_rooms", {}).get(target_id, {})
		if definition.is_empty():
			hud.add_log("Contained groups need a represented destination room.")
			return
		var destination: Dictionary = local_rooms.get(target_id, {})
		if destination.is_empty(): destination = LocalRoomRules.create(definition, PartyManager.get_active_characters())
		var transfer := ContainmentRules.transfer_party(source, destination, PartyManager.get_active_characters())
		if not transfer.success: hud.add_log(transfer.message); return
		local_rooms[target_id] = destination
	var from_coord := party_position
	var room: Room = rooms[coord]
	if not TabletopPacing.is_instant():
		_animate_and_enter_room(from_coord, coord, room)
		return

	# Move party position
	party_position = coord
	room.is_visited = true

	
	# Update highlights
	_highlight_accessible_rooms()

	GameManager.advance_campaign_time(60)
	# Resolve Room encounter
	_resolve_room_encounter(room)


func _animate_and_enter_room(from_coord: Vector2i, coord: Vector2i, room: Room) -> void:
	_is_animating_move = true
	hex_grid.clear_highlights()
	await hex_grid.animate_token_path("party", [from_coord, coord], 0.12, camera)
	if not is_inside_tree():
		_is_animating_move = false
		return

	party_position = coord
	room.is_visited = true
	_highlight_accessible_rooms()
	GameManager.advance_campaign_time(60)

	var dest_pos := hex_grid.map_to_local(coord)
	var needs_beat := false
	if room.positioned_trap or dungeon_data.get("tactical_rooms", {}).has(str(room.id)):
		TabletopPacing.spawn_floating_callout(hex_grid, dest_pos, "Entering Room", Color(0.95, 0.85, 0.55))
		needs_beat = true
	elif not room.is_cleared:
		match room.type:
			Room.RoomType.COMBAT:
				TabletopPacing.spawn_floating_callout(hex_grid, dest_pos, "Encounter!", Color(1.0, 0.45, 0.35))
				needs_beat = true
			Room.RoomType.BOSS:
				TabletopPacing.spawn_floating_callout(hex_grid, dest_pos, "Boss Chamber!", Color(0.90, 0.55, 1.0))
				needs_beat = true
			Room.RoomType.TRAP:
				TabletopPacing.spawn_floating_callout(hex_grid, dest_pos, "Event!", Color(1.0, 0.78, 0.32))
				needs_beat = true
			Room.RoomType.LOOT:
				TabletopPacing.spawn_floating_callout(hex_grid, dest_pos, "Treasure!", Color(0.95, 0.85, 0.40))
				needs_beat = true

	if needs_beat:
		await TabletopPacing.beat(get_tree(), 0.20)
	_is_animating_move = false
	if not is_inside_tree():
		return
	_resolve_room_encounter(room)


func _resolve_room_encounter(room: Room) -> void:
	if room.positioned_trap or dungeon_data.get("tactical_rooms", {}).has(str(room.id)):
		_enter_local_room(str(room.id))
		return
	if room.is_cleared:
		hud.add_log("This room is empty and cleared.")
		return

	var tile_terrain := "plains"
	var current_tile := hex_grid.get_tile(party_position)
	if current_tile != null:
		tile_terrain = current_tile.get_terrain_name()

	match room.type:
		Room.RoomType.COMBAT:
			hud.add_log("[color=red]Monsters spotted! Prepare for battle.[/color]")
			_begin_room_combat(room)
			GameManager.enter_combat(room.monster_ids, false, GameManager.GameState.DUNGEON, tile_terrain)
			
		Room.RoomType.TRAP:
			var table_id := str(dungeon_data.get("event_table", ""))
			var event_data := EventSystem.get_table_event(table_id if not table_id.is_empty() else "dungeon_events", room.event_id)
			if not event_data.is_empty():
				_trigger_dungeon_event_ui(event_data, room)
			else:
				hud.add_log("This room's event is unavailable.")

		Room.RoomType.LOOT:
			hud.add_log("[color=green]You found a treasure chest![/color]")
			# A refused chest stays uncleared; returning to the room retries it.
			if _deliver_reward(room.loot_item_ids):
				room.is_cleared = true
				_save_dungeon_state_to_manager()
				hud.update_hud()

		Room.RoomType.BOSS:
			hud.add_log("[color=purple]Entering the Boss Chamber! The guardian awaits.[/color]")
			_begin_room_combat(room)
			var boss: Dictionary = dungeon_data.get("boss", {})
			GameManager.enter_combat(room.monster_ids, false, GameManager.GameState.DUNGEON, tile_terrain, {}, "", {"monster_overrides": {0: boss}})

		_:
			room.is_cleared = true
			_save_dungeon_state_to_manager()


func _trigger_dungeon_event_ui(event_data: Dictionary, room: Room) -> void:
	var recipient: Character = PlayerManager.get_active_player().get("character")
	if recipient == null or is_instance_valid(GameManager.active_event_dialog):
		return
	var dialog_layer := CanvasLayer.new()
	dialog_layer.name = "EventDialogLayer"
	dialog_layer.layer = 30
	add_child(dialog_layer)
	var dialog: EventDialog = event_dialog_scene.instantiate()
	dialog_layer.add_child(dialog)
	dialog.tree_exited.connect(func():
		if is_instance_valid(dialog_layer) and not dialog_layer.is_queued_for_deletion():
			dialog_layer.queue_free()
	, CONNECT_ONE_SHOT)
	dialog.popup_event(recipient, event_data)
	
	dialog.event_resolved.connect(func(result: Dictionary):
		hud.add_log(result.get("message", "Trap resolved."))
		hud.update_hud()
		if PlayerManager.is_party_wiped():
			_handle_defeat()
			return
		if bool(result.get("cancelled", false)):
			return
		
		# Check if trap triggered combat
		var next_combat: Array = result.get("monsters", [])
		if not next_combat.is_empty():
			var tile_terrain := "plains"
			var current_tile := hex_grid.get_tile(party_position)
			if current_tile != null:
				tile_terrain = current_tile.get_terrain_name()
			_begin_room_combat(room)
			if not GameManager.enter_event_combat(result, recipient, GameManager.GameState.DUNGEON, tile_terrain):
				pending_combat_room_id = -1
				_save_dungeon_state_to_manager()
				hud.add_log("This encounter is unavailable.")
			return
		
		room.is_cleared = true
		_save_dungeon_state_to_manager()
	, CONNECT_ONE_SHOT)


func _handle_combat_result(combat_result: String) -> void:
	if combat_result == "victory":
		hud.add_log("Victory in battle!")
		var completed_room := _complete_pending_combat()
		if completed_room != null and completed_room.type == Room.RoomType.BOSS:
			_clear_dungeon_successfully()
	elif combat_result == "defeat":
		pending_combat_room_id = -1
		_save_dungeon_state_to_manager()
		_handle_defeat()
	else:
		pending_combat_room_id = -1
		_save_dungeon_state_to_manager()


## Record the room being resolved without consuming the encounter.
## This is written before the scene transition so the authoritative state knows
## which room must be completed when combat returns with a victory result.
func _begin_room_combat(room: Room) -> void:
	pending_combat_room_id = room.id
	_save_dungeon_state_to_manager()


## Apply the only combat result that clears a dungeon room. Defeat leaves the
## pending room intact, so the unresolved encounter cannot be skipped.
func _complete_pending_combat() -> Room:
	if pending_combat_room_id < 0:
		return null
	var completed_room: Room = null
	for room in rooms.values():
		if room is Room and room.id == pending_combat_room_id:
			completed_room = room
			break
	if completed_room == null:
		push_error("[DungeonState] Pending combat room %d was not found." % pending_combat_room_id)
		return null
	completed_room.is_cleared = true
	if local_rooms.has(str(completed_room.id)):
		local_rooms[str(completed_room.id)]["encounter_cleared"] = true
	if completed_room.type == Room.RoomType.BOSS:
		boss_defeated = true
	pending_combat_room_id = -1
	_save_dungeon_state_to_manager()
	return completed_room


func _clear_reward_pending() -> bool:
	return boss_defeated and not dungeon_id.is_empty() and dungeon_id not in GameManager.cleared_dungeons


func _handle_defeat() -> void:
	hud.add_log("[color=red]Party was wiped. Opening defeat screen...[/color]")
	hex_grid.set_process_input(false)
	GameManager.end_game(false, "The party was defeated in the dungeon.")


func _clear_dungeon_successfully() -> void:
	if dungeon_id.is_empty() or dungeon_id in GameManager.cleared_dungeons:
		hud.add_log("This dungeon has already been cleared. No duplicate rewards granted.")
		await get_tree().create_timer(1.0).timeout
		GameManager.exit_dungeon()
		return
	if not _pay_clear_reward():
		return # boss stays defeated and the clear unrecorded; clicking the boss room retries
	hud.add_log("[color=green]DUNGEON CLEARED SUCCESSFULLY![/color]")

	# Trigger Milestone Clear if specified
	var milestone_clear = dungeon_data.get("milestone_clear")
	if milestone_clear != null:
		GameManager.check_milestone(str(milestone_clear))

	# Return to overworld
	await get_tree().create_timer(3.0).timeout
	GameManager.exit_dungeon()


## Pay the clear reward, then record the clear. Nothing is recorded unless the
## whole reward was delivered, and a recorded clear never pays again.
func _pay_clear_reward() -> bool:
	if dungeon_id.is_empty() or dungeon_id in GameManager.cleared_dungeons:
		return false
	var entries: Array = []
	for loot_item in dungeon_data.get("loot", []):
		entries.append(str(loot_item.get("item_id", "")))
	if entries.is_empty():
		entries = ["crown_fragment"]
	if not _deliver_reward(entries.filter(func(id): return not id.is_empty())):
		return false
	return GameManager.mark_dungeon_cleared(dungeon_id)


## Give a whole reward bundle to the first active member with room for it.
## Pays nothing when nobody has room.
func _deliver_reward(entries: Array) -> bool:
	var members: Array = PartyManager.get_active_characters()
	if members.is_empty():
		members = [PlayerManager.get_active_player().get("character")]
	for member in members:
		var receipt: Dictionary = member.inventory.grant_bundle(entries)
		if not receipt.success:
			continue
		if receipt.gold > 0:
			_log("%s received %d gold!" % [member.character_name, receipt.gold])
		for id in receipt.items:
			_log("%s received %s!" % [member.character_name, DataLoader.get_item(id).get("name", id)])
		return true
	_log("[color=yellow]No one has backpack room for this reward. Make space, then click this room to claim it.[/color]")
	return false


func _log(text: String) -> void:
	if hud != null: hud.add_log(text) # null when lifecycle tests build the state without its scene


## --- System-row handlers (mirror OverworldState) ---

func _on_rest_pressed() -> void:
	if _is_animating_move:
		return
	if local_view != null:
		hud.add_log("Return to the entrance before resting.")
		return
	if RestRules.is_rest_window_open():
		return
	RestRules.open_rest_choice_dialog(hud, func(chosen_rest_type: String) -> void:
		if chosen_rest_type.is_empty():
			return
		var command := PlayerCommand.rest(chosen_rest_type)
		if command != null:
			_execute_rest_command(command)
	, {"local_view": local_view})


func _execute_rest_command(command: PlayerCommand) -> void:
	if command == null or not command.is_valid() or _is_animating_move:
		return
	if local_view != null:
		hud.add_log("Return to the entrance before resting.")
		return
	if command.rest_type() == "short_rest":
		var short_res := RestRules.complete_short_rest(
			PartyManager.get_active_characters(),
			{"source": "dungeon", "local_view": local_view},
			hud,
			Callable(),
			func(final_out: Dictionary) -> void:
				for rec in final_out.get("recoveries", []):
					if rec is Dictionary and not str(rec.get("message", "")).is_empty():
						hud.add_log("[color=cyan]%s[/color]" % str(rec["message"]))
				hud.update_hud()
		)
		if not bool(short_res.get("success", false)):
			hud.add_log("[color=orange]%s[/color]" % str(short_res.get("message", "Cannot rest right now.")))
			return
		hud.add_log("[color=cyan]The party takes a Short Rest (1 hour). Short-rest features recovered.[/color]")
		hud.update_hud()
		TabletopPacing.play_rest_vignette(self, "Short Rest")
		if hex_grid != null:
			TabletopPacing.spawn_floating_callout(hex_grid, hex_grid.map_to_local(party_position), "+HP / Short Rest", Color(0.55, 0.90, 1.0))
		return
	var long_res := RestRules.complete_long_rest(
		PartyManager.get_active_characters(),
		{"source": "dungeon", "local_view": local_view}
	)
	if not bool(long_res.get("success", false)):
		hud.add_log("[color=orange]%s[/color]" % str(long_res.get("message", "Cannot rest right now.")))
		return
	hud.add_log("[color=green]The party makes camp and rests. HP, spell slots, and feature uses restored.[/color]")
	hud.update_hud()
	TabletopPacing.play_rest_vignette(self, "Long Rest")
	if hex_grid != null:
		TabletopPacing.spawn_floating_callout(hex_grid, hex_grid.map_to_local(party_position), "+HP / Restored", Color(0.55, 0.95, 0.65))

func _on_save_pressed() -> void:
	if not GameManager.game_in_progress:
		hud.add_log("[color=orange]Nothing to save yet.[/color]")
		return
	var ok := SaveManager.save_game("quicksave")
	if ok:
		hud.add_log("[color=green]Game saved.[/color]")
	else:
		hud.add_log("[color=red]Save failed (see logs).[/color]")

func _on_menu_pressed() -> void:
	hud.add_log("[color=yellow]Returning to main menu...[/color]")
	hex_grid.set_process_input(false)
	GameManager.return_to_menu()

func _on_settings_pressed() -> void:
	Settings.open_settings(self)

func _on_sheet_pressed() -> void:
	CharacterSheet.show_active()

## Heal and restore the whole party (no gold cost). Mirrors ShopUI/OverworldState.
func _rest_party() -> void:
	for char_data in PartyManager.get_active_characters():
		if char_data == null:
			continue
		char_data.long_rest()

func _save_dungeon_state_to_manager() -> void:
	if exit_button != null:
		exit_button.disabled = party_position != Vector2i.ZERO or local_view != null
	GameManager.active_dungeon_state = {
		"dungeon_id": dungeon_id,
		"rooms": rooms,
		"party_position": party_position,
		"boss_defeated": boss_defeated,
		"pending_combat_room_id": pending_combat_room_id,
		"save_checkpoint": party_position == Vector2i.ZERO and local_view == null,
		"local_rooms": local_rooms,
		"local_room_id": local_room_id,
	}

	GameManager.remember_dungeon()


func _enter_local_room(id: String) -> void:
	var room: Room = rooms.get(party_position)
	var positioned := room != null and room.positioned_trap and str(room.id) == id
	var definition: Dictionary = dungeon_data.get("positioned_trap_room", {}) if positioned else dungeon_data.get("tactical_rooms", {}).get(id, {})
	var members := PartyManager.get_active_characters()
	if definition.is_empty() or members.is_empty(): return
	if local_view != null: local_view.stop()
	if not local_rooms.has(id):
		local_rooms[id] = LocalRoomRules.create(definition, members)
		if positioned or dungeon_id in GameManager.cleared_dungeons: local_rooms[id]["encounter_cleared"] = true
	elif positioned and local_room_id != id:
		PositionedTrapRules.revisit(local_rooms[id])
	# New companions may join between visits; reserve an unoccupied spawn for them.
	var positions: Dictionary = local_rooms[id]["party_positions"]
	var altitudes: Dictionary = local_rooms[id].get("party_altitudes", {}).duplicate(true)
	var altitude_modes: Dictionary = local_rooms[id].get("party_altitude_modes", {}).duplicate(true)
	var ids: Array = members.map(func(character): return character.character_id)
	for old_id in positions.keys():
		if old_id not in ids:
			positions.erase(old_id)
			altitudes.erase(old_id)
			altitude_modes.erase(old_id)
	for member in members:
		if not positions.has(member.character_id):
			for spawn in definition["party_spawns"]:
				if not positions.values().any(func(position): return LocalRoomRules.coord(position) == LocalRoomRules.coord(spawn)):
					positions[member.character_id] = spawn.duplicate()
					break
		if not altitudes.has(member.character_id):
			altitudes[member.character_id] = LocalRoomRules.elevation_feet(local_rooms[id], LocalRoomRules.coord(positions[member.character_id]))
		if not altitude_modes.has(member.character_id):
			altitude_modes[member.character_id] = "ground"
	local_rooms[id]["party_altitudes"] = altitudes
	local_rooms[id]["party_altitude_modes"] = altitude_modes
	local_room_id = id
	local_view = LocalRoomView.new()
	local_view.leave_requested.connect(_leave_local_room, CONNECT_DEFERRED)
	local_view.encounter_requested.connect(_local_encounter, CONNECT_DEFERRED)
	local_view.start(local_rooms[id], members, hex_grid, hud, _save_dungeon_state_to_manager)
	var board_3d := _get_board_3d()
	if board_3d != null and board_3d.is_visible_in_tree():
		board_3d.rebuild_from_grid()
	_save_dungeon_state_to_manager()


func _leave_local_room() -> void:
	if not ContainmentRules.relation(local_view.state, "character", local_view.actor().character_id).is_empty():
		hud.add_log("An internal occupant cannot use the room exit.")
		return
	var position := LocalRoomRules.coord(local_view.state["party_positions"][local_view.actor().character_id])
	var at_exit := false
	for exit_position in local_view.state["exits"]:
		if position == LocalRoomRules.coord(exit_position): at_exit = true
	if not at_exit:
		hud.add_log("Move the selected character to the entrance space to return to the room map.")
		return
	local_view.stop()
	local_view = null
	local_room_id = ""
	hex_grid.clear_entities()
	_build_tactical_rooms_grid()
	_highlight_accessible_rooms()
	var board_3d := _get_board_3d()
	if board_3d != null and board_3d.is_visible_in_tree():
		board_3d.rebuild_from_grid()
	_save_dungeon_state_to_manager()


func _local_encounter() -> void:
	if VesselProjectionRules.actors(local_view.characters).any(func(a): return local_view.state.get("created_actor_positions", {}).has(a.character_id)):
		hud.add_log("Return projected vessels before entering an encounter.")
		return
	if ContainmentRules.active(local_view.state):
		hud.add_log("Contained bodies cannot enter an encounter yet.")
		return
	var state: Dictionary = local_view.state
	var hostile_created := CreatedCreatureRules.hostile_in_room(state)
	if bool(state.get("encounter_cleared", false)) and not hostile_created: return
	var position := LocalRoomRules.coord(state["party_positions"][local_view.actor().character_id])
	if position.x <= 0 and not hostile_created:
		hud.add_log("Pass the temple door before approaching the guardian.")
		return
	var room: Room = rooms[party_position]
	_begin_room_combat(room)
	CheckHelpRules.clear_room(local_view.characters)
	GameManager.enter_combat([] if bool(state.get("encounter_cleared", false)) else state["encounter_monsters"], false, GameManager.GameState.DUNGEON, "road", state)

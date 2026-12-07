## Overworld State Controller
## Manages turn-by-turn exploration, hex movement, Fog of War, and event triggers.
class_name OverworldState
extends Node2D

@onready var hex_grid: HexGrid = $HexGrid
@onready var overworld_map: OverworldMap = $OverworldMap
@onready var hud: OverworldHUD = $OverworldHUD
@onready var event_dialog_scene := preload("res://scenes/ui/event_dialog.tscn")
@onready var shop_scene := preload("res://scenes/ui/shop.tscn")
@onready var camera: Camera2D = $Camera2D

# Active player turn state
var current_player_idx: int = 0
var remaining_speed: float = 0.0
var has_moved_this_turn: bool = false
var has_resolved_tile: bool = false
var companion_roster_open: bool = false
var _is_animating_move: bool = false

# Pathfinding visual highlights
var reachable_hexes: Dictionary = {}
var current_hovered_path: Array[Vector2i] = []
var town_events: Array[Dictionary] = []
var travel_state: Dictionary = TravelRules.create_state()
var _travel_day_full_reported := false


func _ready() -> void:
	# Set references
	overworld_map.hex_grid_path = hex_grid.get_path()

	# Connect grid signals
	hex_grid.hex_clicked.connect(_on_hex_clicked)
	hex_grid.hex_hovered.connect(_on_hex_hovered)
	hud.end_turn_pressed.connect(_on_end_turn_pressed)
	hud.rest_pressed.connect(_on_rest_pressed)
	hud.save_pressed.connect(_on_save_pressed)
	hud.menu_pressed.connect(_on_menu_pressed)
	hud.settings_pressed.connect(_on_settings_pressed)
	hud.sheet_pressed.connect(_on_sheet_pressed)
	hud.btn_town.get_popup().id_pressed.connect(_on_town_service_pressed)
	hud.companion_roster_visibility_changed.connect(_on_companion_roster_visibility_changed)

	# Generate map from campaign
	overworld_map.generate_map()
	if Settings.table_map and not HexMultiMeshRenderer.is_headless():
		var table_view := TableMapView.new()
		table_view.name = "TableMapView"
		add_child(table_view)
		table_view.setup.call_deferred(self)
	
	# Start Player turns
	if not OverworldMap.preserves_player_positions():
		PlayerManager.start_game()
	
	if PlayerManager.is_party_wiped():
		_handle_party_wiped()
		return
	_update_grid_entities()
	TravelRules.sync_marching_order(travel_state, _get_party_characters())
	var initial_location := hex_grid.get_tile(PartyManager.get_exploration_position())
	GameManager.record_overworld_location(PartyManager.get_exploration_position(), initial_location.location_name if initial_location != null else "")
	_start_player_turn()
	var saved_turn: Dictionary = GameManager.transition_context.get("overworld_turn", {})
	if not saved_turn.is_empty():
		remaining_speed = float(saved_turn["remaining_speed"])
		has_moved_this_turn = bool(saved_turn["has_moved"])
		has_resolved_tile = true
		_recalculate_reachable()
	var reward_message := str(GameManager.transition_context.get("event_reward_message", ""))
	if not reward_message.is_empty():
		hud.add_log(reward_message)

	# Clear loaded/returned transition flags
	if GameManager.transition_context.get("returning_from_dungeon", false):
		GameManager.transition_context["returning_from_dungeon"] = false
	if GameManager.is_loading_save:
		GameManager.is_loading_save = false


func _exit_tree() -> void:
	_is_animating_move = false


func _update_grid_entities() -> void:
	hex_grid.clear_entities()
	var player_count := PlayerManager.get_player_count()
	for i in player_count:
		var p_data := PlayerManager.get_player(i)
		hex_grid.add_entity({
			"id": "party",
			"hex_position": p_data.get("hex_position", Vector2i.ZERO),
			"color": p_data.get("color", Color.WHITE),
			"is_player": true,
			"player_index": i
		})


func _start_player_turn() -> void:

	current_player_idx = PlayerManager.active_player_index
	var player := PlayerManager.get_active_player()
	var char_data: Character = player.get("character")
	
	if char_data == null:
		push_error("[OverworldState] Active player character is null!")
		return

	# Reset turn actions
	remaining_speed = float(char_data.get_speed())
	has_moved_this_turn = false
	has_resolved_tile = false

	# Update Fog of War for player's new turn position
	FogOfWar.update_visibility(hex_grid)

	# Center camera on player
	var pos := PartyManager.get_exploration_position()
	camera.center_on(hex_grid.map_to_local(pos))
	_update_town_services()

	# Highlight reachable tiles
	_recalculate_reachable()

	# Refresh HUD
	hud.update_hud()
	hud.add_log("[color=yellow]Round %d · %s's turn[/color]" % [PlayerManager.current_round, char_data.character_name])


## The quest note's heading: the town or place the party stands in, else the terrain.
func place_name() -> String:
	var tile := hex_grid.get_tile(PartyManager.get_exploration_position())
	if tile == null:
		return ""
	return tile.location_name if not tile.location_name.is_empty() else tile.get_terrain_name().capitalize()


## Party travel facts for the card out of combat.
func travel_facts() -> String:
	var left := TravelRules.DAILY_SAFE_TRAVEL_SECONDS - int(travel_state.get("travel_seconds_today", 0))
	if left <= 0:
		return "No safe travel left today"
	var hours := snappedf(left / 3600.0, 0.5)
	return "%s h travel left" % (str(int(hours)) if is_equal_approx(hours, floorf(hours)) else str(hours))


func _recalculate_reachable() -> void:
	var pos := PartyManager.get_exploration_position()
	
	# Use HexGrid's reachability wrapper
	reachable_hexes = hex_grid.get_reachable(pos, remaining_speed)
	# Ordinary moves stop at the 8-hour travel day, so clicking never starts a Forced March.
	var hours_left := TravelRules.DAILY_SAFE_TRAVEL_SECONDS - int(travel_state.get("travel_seconds_today", 0))
	var capped := false
	for hex in reachable_hexes.keys():
		if hex != pos and path_travel_seconds(hex_grid.find_path(pos, hex)) > hours_left:
			reachable_hexes.erase(hex)
			capped = true
	if capped and reachable_hexes.keys().all(func(hex): return hex == pos) and not _travel_day_full_reported:
		_travel_day_full_reported = true
		hud.add_log("[color=orange]The party has traveled as far as it can today (8 hours). End the turn to make camp.[/color]")
	elif not capped:
		_travel_day_full_reported = false

	# Highlight on grid
	hex_grid.clear_highlights()
	
	var highlights := {}
	for hex in reachable_hexes:
		# Don't highlight player's own tile
		if hex == pos: continue
		highlights[hex] = HexHighlight.HIGHLIGHT_COLORS[HexHighlight.HighlightType.MOVEMENT]

	hex_grid.set_highlights(highlights)


func _on_hex_clicked(coord: Vector2i) -> void:
	if companion_roster_open or _is_animating_move:
		return
	var command := PlayerCommand.move(coord)
	if command == null:
		return
	_execute_move_command(command)


func _execute_move_command(command: PlayerCommand) -> void:
	if companion_roster_open or _is_animating_move:
		return
	var coord := command.target_hex()
	if coord not in reachable_hexes or coord == PartyManager.get_exploration_position():
		return

	var path := hex_grid.find_path(PartyManager.get_exploration_position(), coord)
	if path.is_empty():
		return

	# Perform movement step-by-step or instantly
	var cost: float = reachable_hexes[coord]
	remaining_speed -= cost
	has_moved_this_turn = true

	if not TabletopPacing.is_instant() and path.size() >= 2:
		_animate_and_finish_move(coord, path, cost)
		return

	_commit_move_state(coord, path, cost)
	_resolve_destination_tile(coord)


func _commit_move_state(coord: Vector2i, path: Array[Vector2i], _cost: float) -> void:
	# Update player position
	PartyManager.move_exploration_party(coord)
	_update_grid_entities()
	var travel_receipt := _advance_hex_travel_time(path)
	var visited_tile := hex_grid.get_tile(coord)
	GameManager.record_overworld_location(coord, visited_tile.location_name if visited_tile != null else "")
	_update_town_services()

	# Recalculate Vision
	FogOfWar.update_visibility(hex_grid)

	var elapsed_sec := int(travel_receipt.get("elapsed_seconds", 0))
	var place := "the %s" % HexTile.TerrainType.keys()[visited_tile.terrain].to_lower().replace("_", " ") if visited_tile != null else "a new hex"
	if visited_tile != null and not visited_tile.location_name.is_empty():
		place = visited_tile.location_name
	var minutes := roundi(float(elapsed_sec) / 60.0)
	var duration := ""
	if minutes >= 60:
		duration = " (%d hour%s)" % [roundi(minutes / 60.0), "" if roundi(minutes / 60.0) == 1 else "s"]
	elif minutes > 0:
		duration = " (%d minutes)" % minutes
	hud.add_log("%s travels to %s%s." % [PlayerManager.get_active_player()["character"].character_name, place, duration])

	# Update HUD
	hud.update_hud()


func _party_vision_radius() -> int:
	var best := FogOfWar.DEFAULT_VISION_RADIUS
	var player_count := PlayerManager.get_player_count()
	for i in player_count:
		var char_data: Character = PlayerManager.get_player(i).get("character")
		if char_data == null:
			continue
		var vision_radius := FogOfWar.vision_radius_for(char_data)
		best = maxi(best, vision_radius)
	return best


func _animate_and_finish_move(coord: Vector2i, path: Array[Vector2i], cost: float) -> void:
	_is_animating_move = true
	current_hovered_path.clear()
	hex_grid.clear_highlights()

	var vision_radius := _party_vision_radius()
	var on_step := func(step_hex: Vector2i) -> void:
		if is_instance_valid(hex_grid):
			hex_grid.reveal_radius(step_hex, vision_radius)

	await hex_grid.animate_token_path("party", path, 0.13, camera, on_step)
	if not is_inside_tree():
		_is_animating_move = false
		return

	_commit_move_state(coord, path, cost)

	var tile := hex_grid.get_tile(coord)
	if tile == null:
		_is_animating_move = false
		return

	var dest_pos := hex_grid.map_to_local(coord)
	if tile.terrain == HexTile.TerrainType.DUNGEON_ENTRANCE:
		var dungeon_label := tile.location_name if not tile.location_name.is_empty() else "Dungeon"
		TabletopPacing.spawn_floating_callout(hex_grid, dest_pos, dungeon_label, Color(0.85, 0.65, 1.0))
		await TabletopPacing.beat(get_tree(), 0.22)
		_is_animating_move = false
		if not is_inside_tree():
			return
		_resolve_destination_tile(coord)
		return

	if tile.terrain == HexTile.TerrainType.TOWN:
		var town_label := tile.location_name if not tile.location_name.is_empty() else "Town"
		TabletopPacing.spawn_floating_callout(hex_grid, dest_pos, town_label, Color(0.95, 0.85, 0.45))
		await TabletopPacing.beat(get_tree(), 0.22)
		_is_animating_move = false
		if not is_inside_tree():
			return
		_resolve_destination_tile(coord)
		return

	var event := EventSystem.trigger_event_for_tile(tile)
	if not event.is_empty():
		var event_label := tile.location_name if not tile.location_name.is_empty() else "Encounter!"
		TabletopPacing.spawn_floating_callout(hex_grid, dest_pos, event_label, Color(1.0, 0.78, 0.32))
		await TabletopPacing.beat(get_tree(), 0.22)
		_is_animating_move = false
		if not is_inside_tree():
			return
		_trigger_event_ui(event)
		return

	_is_animating_move = false
	has_resolved_tile = true
	_recalculate_reachable()


func _on_hex_hovered(coord: Vector2i) -> void:
	if companion_roster_open or _is_animating_move:
		return
	# Clear previous path drawing
	current_hovered_path.clear()
	
	if coord in reachable_hexes and coord != PartyManager.get_exploration_position():
		var path := hex_grid.find_path(PartyManager.get_exploration_position(), coord)
		current_hovered_path = path

	# Re-render highlights
	_recalculate_reachable()
	
	# Overlay path highlights if any
	for p_coord in current_hovered_path:
		if p_coord == PartyManager.get_exploration_position(): continue
		hex_grid.add_highlight(p_coord, HexHighlight.HIGHLIGHT_COLORS[HexHighlight.HighlightType.PATH])


func _resolve_destination_tile(coord: Vector2i) -> void:
	var tile := hex_grid.get_tile(coord)
	if tile == null: return

	# 1. Check if it's a dungeon entrance
	if tile.terrain == HexTile.TerrainType.DUNGEON_ENTRANCE:
		hud.add_log("[color=purple]Stumbled upon a Dungeon entrance: %s![/color]" % tile.location_name)
		# Trigger entering dungeon state
		GameManager.enter_dungeon(tile.dungeon_id)
		return

	# Town arrivals roll like other terrain. The Town menu is also available on demand.
	if tile.terrain == HexTile.TerrainType.TOWN:
		hud.add_log("[color=green]Entered Town: %s![/color]" % tile.location_name)
		var refilled := 0
		for member in _get_party_characters():
			refilled += SurvivalRules.refill_water(member)
		if refilled > 0:
			hud.add_log("The party refills %d waterskin%s at the well." % [refilled, "" if refilled == 1 else "s"])

	# 3. Trigger random event based on terrain table
	var event := EventSystem.trigger_event_for_tile(tile)
	if not event.is_empty():
		_trigger_event_ui(event)
	elif tile.terrain == HexTile.TerrainType.TOWN:
		_trigger_shop_ui(tile.location_name)
	else:
		has_resolved_tile = true
		_recalculate_reachable()


func _trigger_event_ui(event_data: Dictionary) -> void:
	var recipient: Character = PlayerManager.get_active_player().get("character")
	if recipient == null or is_instance_valid(GameManager.active_event_dialog):
		return
	var origin := PartyManager.get_exploration_position()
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
	
	# Block grid clicks until event is closed
	hex_grid.set_process_input(false)
	
	dialog.event_resolved.connect(func(result: Dictionary):
		hex_grid.set_process_input(true)
		has_resolved_tile = true
		
		# Log result
		var msg: String = result.get("message", "Event resolved.")
		hud.add_log("[color=light_blue]%s[/color]" % msg)
		_apply_event_world_effects(result.get("world_effects", []), origin)
		if PlayerManager.is_party_wiped():
			_handle_party_wiped()
			return
		var shop: Dictionary = result.get("shop", {})
		if not shop.is_empty():
			var tile := hex_grid.get_tile(PartyManager.get_exploration_position())
			_trigger_shop_ui(tile.location_name if tile != null else "", shop)
			return
		
		# Check if event triggered combat
		var next_state_combat: Array = result.get("monsters", [])
		if not next_state_combat.is_empty():
			# Enter combat!
			var tile_terrain := "plains"
			var current_tile := hex_grid.get_tile(PartyManager.get_exploration_position())
			if current_tile != null:
				tile_terrain = current_tile.get_terrain_name()
			var turn := {"remaining_speed": remaining_speed, "has_moved": has_moved_this_turn}
			if GameManager.enter_event_combat(result, recipient, GameManager.GameState.OVERWORLD, tile_terrain, turn):
				return
			hud.add_log("This encounter is unavailable.")

		# Check milestone check triggers if any
		var milestone_trigger: String = result.get("milestone", "")
		if not milestone_trigger.is_empty():
			GameManager.check_milestone(milestone_trigger)

		# Refresh HUD and highlights
		hud.update_hud()
		_recalculate_reachable()
	, CONNECT_ONE_SHOT)


func _apply_event_world_effects(effects: Array, origin: Vector2i) -> void:
	var location := origin
	for effect in effects:
		match effect.get("type", ""):
			"teleport_random":
				var destination: Variant = _represented_travel_destination(effect, location)
				if destination is Vector2i:
					location = destination
				else:
					hud.add_log("The teleport has no legal destination on this map.")
			"return_to_origin":
				location = origin
			"reveal_map":
				var radius := maxi(0, int(effect.get("radius", 0)))
				for coord in hex_grid.tiles:
					if HexUtils.get_distance(location, coord) <= radius:
						GameManager.overworld_rumor_tiles[coord] = true
						hex_grid.reveal_tile(coord)
	if location != origin:
		PartyManager.move_exploration_party(location)
		_update_grid_entities()
		var tile := hex_grid.get_tile(location)
		GameManager.record_overworld_location(location, tile.location_name)
		camera.center_on(hex_grid.map_to_local(location))
		_update_town_services()
	if not effects.is_empty():
		FogOfWar.update_visibility(hex_grid)


## Resolve travel only onto an actual tile on the current map. Explicit event
## coordinates are honored only when legal; random-location events choose from
## the same live, plane-aware legal candidates. Never synthesize a coordinate.
func _represented_travel_destination(result: Dictionary, from_location: Variant = null) -> Variant:
	if hex_grid == null or hex_grid.tiles.is_empty(): return null
	var origin: Vector2i = from_location if from_location is Vector2i else PartyManager.get_exploration_position()
	var state := _represented_travel_placement_state()
	var plane := str(state.get("plane", PhysicalFactsRules.DEFAULT_PLANE))
	var max_range := 0
	for cell in hex_grid.tiles:
		max_range = maxi(max_range, HexUtils.get_distance(origin, cell))
	var explicit: Variant = result.get("destination", result.get("destination_coord", null))
	if result.has("destination") or result.has("destination_coord"):
		if not explicit is Array or explicit.size() != 2 or not explicit.all(func(value): return CreatedActorRules._int(value, -2147483648, 2147483647)): return null
		var destination := Vector2i(int(explicit[0]), int(explicit[1]))
		return destination if _travel_tile_plane(destination) == plane and PlacementRules.legal_error(state, origin, destination, "medium", max_range).is_empty() else null
	var candidates := PlacementRules.candidates(state, origin, "medium", max_range).filter(func(cell: Vector2i) -> bool: return _travel_tile_plane(cell) == plane)
	if candidates.is_empty(): return null
	return candidates.pick_random()


func _represented_travel_placement_state() -> Dictionary:
	var origin := PartyManager.get_exploration_position()
	var players: Array = []
	for index in PlayerManager.get_player_count():
		var data: Dictionary = PlayerManager.get_player(index)
		var character: Character = data.get("character")
		if character != null:
			players.append({"character": character, "hex_position": data.get("hex_position", origin), "is_alive": character.is_alive})
	var plane := PhysicalFactsRules.get_plane(players[0].get("character") if not players.is_empty() else null, GameManager.transition_context)
	if players.is_empty() or players.any(func(entry: Dictionary) -> bool: return PhysicalFactsRules.get_plane(entry.get("character"), GameManager.transition_context) != plane):
		return {"_placement_grid": hex_grid, "_placement_players": players, "plane": "", "room": {}}
	return {"_placement_grid": hex_grid, "_placement_players": players, "plane": plane, "room": {}}


func _travel_tile_plane(coord: Vector2i) -> String:
	var tile: HexTile = hex_grid.get_tile(coord) if hex_grid != null else null
	if tile == null: return ""
	return str(tile.custom_properties.get("plane", GameManager.transition_context.get("plane", PhysicalFactsRules.DEFAULT_PLANE))).to_lower().strip_edges()


func _update_town_services() -> void:
	var tile := hex_grid.get_tile(PartyManager.get_exploration_position())
	var at_town := tile != null and tile.terrain == HexTile.TerrainType.TOWN
	hud.btn_town.visible = at_town
	if not at_town:
		return
	var menu := hud.btn_town.get_popup()
	menu.clear()
	menu.add_item("General Store", 0)
	town_events.clear()
	var table_id := tile.event_table_id if not tile.event_table_id.is_empty() else EventSystem.get_table_for_terrain(tile.get_terrain_name())
	for event_id in GameManager.active_campaign.get("map", {}).get("town_services", []):
		var event := EventSystem.get_table_event(table_id, str(event_id))
		if not event.is_empty():
			town_events.append(event)
			menu.add_item(str(event.get("name", event_id)), town_events.size())


func _on_town_service_pressed(index: int) -> void:
	if companion_roster_open or _is_animating_move or is_instance_valid(GameManager.active_event_dialog):
		return
	var tile := hex_grid.get_tile(PartyManager.get_exploration_position())
	if tile == null or tile.terrain != HexTile.TerrainType.TOWN:
		return
	if index == 0:
		_trigger_shop_ui(tile.location_name)
	elif index > 0 and index <= town_events.size():
		_trigger_event_ui(town_events[index - 1])


func _trigger_shop_ui(town_name: String, offer: Dictionary = {}) -> void:
	var shop: ShopUI = shop_scene.instantiate()
	shop.host = self
	hud.add_child(shop)
	shop.setup_shop(town_name, offer)
	
	# Block grid clicks until shop is closed
	hex_grid.set_process_input(false)
	
	shop.closed.connect(func():
		hex_grid.set_process_input(true)
		has_resolved_tile = true
		_recalculate_reachable()
		hud.update_hud()
	)


func _on_end_turn_pressed() -> void:
	if companion_roster_open or _is_animating_move:
		return
	var command := PlayerCommand.simple("end_turn")
	if command == null:
		return
	_execute_end_turn_command(command)


func _execute_end_turn_command(_command: PlayerCommand) -> void:
	if companion_roster_open or _is_animating_move:
		return
	# Clear active player path/reach highlights
	hex_grid.clear_highlights()
	
	# Pass turn to next player
	var new_round := PlayerManager.next_turn()
	if new_round:
		TravelRules.reset_daily_travel(travel_state)
		report_animal_messenger_notifications(GameManager.advance_campaign_time(86400))
	_start_player_turn()


func report_animal_messenger_notifications(notifications: Array[Dictionary]) -> void:
	for notification in notifications:
		var delivery: Dictionary = notification.get("delivery", {})
		if str(notification.get("status", "")) == "delivered":
			hud.add_log("[color=cyan]The messenger reaches %s and delivers its message to %s: “%s”[/color]" % [delivery.get("destination_name", "the destination"), delivery.get("recipient", "the recipient"), delivery.get("message", "")])
		elif str(notification.get("status", "")) == "returned":
			hud.add_log("[color=orange]The messenger cannot reach %s before the spell ends. The message is lost and the Beast returns.[/color]" % delivery.get("destination_name", "the destination"))


## Wilderness rest (Phase 2 gap): rest the party for free, then a Stealth check
## decides whether the camp is discovered. Resting restores HP, spell slots, and
## per-rest feature uses (same recovery as the paid tavern rest in ShopUI).
## A Stealth check (best stealthy party member) vs a DC scaled by party size
## determines if the night passes safely. Failing means a surprise encounter.
func _on_rest_pressed() -> void:
	if companion_roster_open or _is_animating_move or RestRules.is_rest_window_open():
		return
	RestRules.open_rest_choice_dialog(hud, func(chosen_rest_type: String) -> void:
		if chosen_rest_type.is_empty():
			return
		var command := PlayerCommand.rest(chosen_rest_type)
		if command != null:
			_execute_rest_command(command)
	, {"companion_roster_open": companion_roster_open})


func _execute_rest_command(command: PlayerCommand) -> void:
	if command == null or not command.is_valid() or companion_roster_open or _is_animating_move:
		return
	if command.rest_type() == "short_rest":
		var party := _get_party_characters()
		var short_res := RestRules.complete_short_rest(
			party,
			{"source": "overworld", "companion_roster_open": companion_roster_open},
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
		report_animal_messenger_notifications(short_res.get("notifications", []))
		hud.add_log("[color=cyan]The party takes a Short Rest (1 hour). Short-rest features recovered.[/color]")
		hud.update_hud()
		_recalculate_reachable()
		TabletopPacing.play_rest_vignette(self, "Rested")
		if hex_grid != null:
			TabletopPacing.spawn_floating_callout(hex_grid, hex_grid.map_to_local(PartyManager.get_exploration_position()), "+HP / Restored", Color(0.55, 0.95, 0.65))
		return
	var long_res := RestRules.complete_long_rest(
		_get_party_characters(),
		{"source": "overworld", "companion_roster_open": companion_roster_open}
	)
	if not bool(long_res.get("success", false)):
		hud.add_log("[color=orange]%s[/color]" % str(long_res.get("message", "Cannot rest right now.")))
		return
	TravelRules.reset_daily_travel(travel_state)
	report_animal_messenger_notifications(long_res.get("notifications", []))
	hud.add_log("[color=green]The party makes camp and rests. HP, spell slots, and feature uses restored.[/color]")
	hud.update_hud()
	_recalculate_reachable()
	TabletopPacing.play_rest_vignette(self, "Rested")
	if hex_grid != null:
		TabletopPacing.spawn_floating_callout(hex_grid, hex_grid.map_to_local(PartyManager.get_exploration_position()), "+HP / Restored", Color(0.55, 0.95, 0.65))

	var shelter := CampShelterRules.find(_get_party_characters())
	if not shelter.is_empty():
		hud.add_log("[color=green]%s raises %s as a ritual. Nothing can get in; the night passes peacefully.[/color]" % [shelter.character.character_name, str(shelter.spell.get("name", "a shelter"))])
		return
	# Ambush check: the most stealthy party member tries to keep the camp quiet.
	var dc := _compute_ambush_dc()
	var best_stealth := _party_best_stealth_mod()
	var best_char := _party_best_stealth_character()
	var roll := 0
	var total := 0
	if best_char != null:
		var stealth_check := EventResolver.resolve_skill_check(best_char, {"ability": "DEX", "skill": "Stealth", "dc": dc})
		roll = int(stealth_check.get("roll", 0))
		best_stealth = int(stealth_check.get("modifier", best_stealth))
		total = int(stealth_check.get("total", roll + best_stealth))
	else:
		hud.add_log("Nobody is able to keep watch over the camp.")
		return
	hud.add_log("[color=yellow]Stealth check: %d (rolled %d + %d) vs DC %d.[/color]" % [total, roll, best_stealth, dc])

	if total >= dc:
		hud.add_log("[color=green]The camp stays hidden. The night passes peacefully.[/color]")
	else:
		var ambush_pool := ["goblin", "wolf", "bandit", "giant_spider", "skeleton"]
		var count := randi_range(2, 3)
		var monsters: Array[String] = []
		for i in count:
			monsters.append(ambush_pool.pick_random())
		var tile_terrain := "plains"
		var current_tile := hex_grid.get_tile(PartyManager.get_exploration_position())
		if current_tile != null:
			tile_terrain = current_tile.get_terrain_name()
		hud.add_log("[color=red]Ambush! A %s pack stalks the camp![/color]" % tile_terrain)
		GameManager.enter_combat(monsters, true, GameManager.GameState.OVERWORLD, tile_terrain)


## Ambush Stealth DC: base 12, +1 per extra party member (more people = noisier).
func _compute_ambush_dc() -> int:
	var party_size := PlayerManager.get_player_count()
	return 12 + maxi(0, party_size - 1)


## Best party Stealth bonus (DEX mod + proficiency/expertise if Stealth-trained), over
## all alive characters. Used as the static part of the ambush Stealth check.
func _party_best_stealth_mod() -> int:
	var best_char := _party_best_stealth_character()
	if best_char == null:
		return 0
	return best_char.get_skill_check_modifier("Stealth", best_char.get_skill_check_ability("DEX", "Stealth"))


func _party_best_stealth_character() -> Character:
	var best := -999
	var best_char: Character = null
	var count := PlayerManager.get_player_count()
	for i in count:
		var char_data: Character = PlayerManager.get_player(i).get("character")
		if char_data == null or not char_data.is_alive:
			continue
		var mod := char_data.get_skill_check_modifier("Stealth", char_data.get_skill_check_ability("DEX", "Stealth"))
		if mod > best:
			best = mod
			best_char = char_data
	return best_char


func _get_party_characters() -> Array[Character]:
	var out: Array[Character] = []
	for char_data in PartyManager.get_active_characters():
		if char_data != null and char_data not in out:
			out.append(char_data)
	var player_count := PlayerManager.get_player_count()
	for i in player_count:
		var char_data: Character = PlayerManager.get_player(i).get("character")
		if char_data != null and char_data not in out:
			out.append(char_data)
	return out


func set_travel_pace(pace: String) -> Dictionary:
	var normalized := TravelRules.normalize_pace(pace)
	if normalized.is_empty():
		return {"success": false, "error": "Unsupported travel pace '%s'." % pace}
	travel_state["pace"] = normalized
	return {"success": true, "pace": normalized}


func set_marching_order(order: Dictionary) -> Dictionary:
	return TravelRules.set_marching_order(travel_state, order, _get_party_characters())


func perform_travel_activity(actor: Character, activity: String, options: Dictionary = {}) -> Dictionary:
	return TravelRules.settle_activity(travel_state, actor, activity, options)


## Estimated travel seconds for a map path at the current pace (same stage timing as the move itself).
func path_travel_seconds(path: Array) -> int:
	var miles_per_hex := float(GameManager.active_campaign.get("map", {}).get("miles_per_hex", TravelRules.DEFAULT_STAGE_MILES))
	var pace := str(travel_state.get("pace", "normal"))
	var party := _get_party_characters()
	var total := 0
	for i in range(1, path.size()):
		var tile := hex_grid.get_tile(path[i]) if hex_grid != null else null
		var terrain_name := tile.get_terrain_name() if tile != null else "plains"
		var on_road := tile != null and (tile.terrain == HexTile.TerrainType.ROAD or bool(tile.custom_properties.get("road", false)))
		total += TravelRules.stage_elapsed_seconds(miles_per_hex, pace, terrain_name, on_road, party)
	return total


func _advance_hex_travel_time(path: Array[Vector2i]) -> Dictionary:
	if path.size() <= 1:
		return {"elapsed_seconds": 0, "stages": []}
	var party := _get_party_characters()
	TravelRules.sync_marching_order(travel_state, party)
	var miles_per_hex := float(GameManager.active_campaign.get("map", {}).get("miles_per_hex", TravelRules.DEFAULT_STAGE_MILES))
	var pace := str(travel_state.get("pace", "normal"))
	var total_elapsed := 0
	var stages: Array[Dictionary] = []
	for i in range(1, path.size()):
		var tile := hex_grid.get_tile(path[i]) if hex_grid != null else null
		var terrain_name := tile.get_terrain_name() if tile != null else "plains"
		var on_road := tile != null and (tile.terrain == HexTile.TerrainType.ROAD or bool(tile.custom_properties.get("road", false)))
		var stage_cfg := {
			"distance_miles": miles_per_hex,
			"pace": pace,
			"terrain": terrain_name,
			"on_road": on_road,
			"party": party,
		}
		var started := TravelRules.begin_stage(travel_state, stage_cfg)
		if bool(started.get("success", false)):
			var receipt := TravelRules.complete_stage(travel_state, party, true)
			total_elapsed += int(receipt.get("settled_seconds", 0))
			report_animal_messenger_notifications(receipt.get("notifications", []))
			stages.append(receipt)
		else:
			var fallback_sec := TravelRules.stage_elapsed_seconds(miles_per_hex, pace, terrain_name, on_road)
			if fallback_sec > 0:
				total_elapsed += fallback_sec
				report_animal_messenger_notifications(GameManager.advance_campaign_time(fallback_sec))
	return {"elapsed_seconds": total_elapsed, "stages": stages}


## Heal and restore the whole party (no gold cost). Mirrors ShopUI._on_rest_pressed.
func _rest_party() -> void:
	for char_data in _get_party_characters():
		char_data.long_rest()



## Manual save from the overworld HUD.
func _on_save_pressed() -> void:
	var command := PlayerCommand.simple("save")
	if command == null:
		return
	_execute_save_command(command)


func _execute_save_command(_command: PlayerCommand) -> void:
	if not GameManager.game_in_progress:
		hud.add_log("[color=orange]Nothing to save yet.[/color]")
		return
	var ok := SaveManager.save_game("quicksave")
	if ok:
		hud.add_log("[color=green]Game saved.[/color]")
	else:
		hud.add_log("[color=red]Save failed (see logs).[/color]")


## Quit to main menu from the overworld HUD.
func _on_menu_pressed() -> void:
	var command := PlayerCommand.simple("menu")
	if command == null:
		return
	_execute_menu_command(command)


func _execute_menu_command(_command: PlayerCommand) -> void:
	hud.add_log("[color=yellow]Returning to main menu...[/color]")
	hex_grid.set_process_input(false)
	GameManager.return_to_menu()


## Open the settings / pause overlay (save/load anywhere + options).
func _on_settings_pressed() -> void:
	var command := PlayerCommand.simple("settings")
	if command == null:
		return
	_execute_settings_command(command)


func _execute_settings_command(_command: PlayerCommand) -> void:
	Settings.open_settings(self)


func _on_sheet_pressed() -> void:
	var command := PlayerCommand.simple("sheet")
	if command == null:
		return
	_execute_sheet_command(command)


func _execute_sheet_command(_command: PlayerCommand) -> void:
	CharacterSheet.show_active()


func _on_companion_roster_visibility_changed(is_open: bool) -> void:
	companion_roster_open = is_open
	hex_grid.set_process_input(not is_open)
	if is_open:
		current_hovered_path.clear()
		hex_grid.clear_highlights()
	else:
		_recalculate_reachable()


func _handle_party_wiped() -> void:
	hud.add_log("[color=red]Party was wiped. Opening defeat screen...[/color]")
	hex_grid.set_process_input(false)
	if hud.btn_end_turn != null:
		hud.btn_end_turn.disabled = true
	GameManager.end_game(false, "The party was defeated.")

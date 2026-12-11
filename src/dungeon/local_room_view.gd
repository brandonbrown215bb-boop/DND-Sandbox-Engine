## Input and HUD for an authored local room; rules and saved data stay separate.
class_name LocalRoomView
extends RefCounted

signal leave_requested
signal encounter_requested
signal save_exit_choice_completed(choice: String)
var state: Dictionary
var characters: Array
var grid: HexGrid
var hud: DungeonHUD
var flush: Callable
var last_action_result: Dictionary = {}
var room_strike_pending := false
var panel_scroll: ScrollContainer
var panel: VBoxContainer
var _shell_root: Control
var actors: OptionButton
var movement_modes: OptionButton
var objects: OptionButton
var contents: OptionButton
var items: OptionButton
var recipients: OptionButton
var slots: OptionButton
var action_row: HFlowContainer
var familiar_summon_row: HFlowContainer
var familiar_presence_row: HFlowContainer
var body_row: HFlowContainer
var body_targets: OptionButton
var created_row: HFlowContainer
var created_targets: OptionButton
var mode_row: HFlowContainer # Batch 062
var mode_offers: OptionButton
var mode_popup_serial := 0
var tether_popup_serial := 0
var exact_choice_serial := 0 # Batch 068
var exact_choice_menu: PopupMenu
var containment_serial := 0
var containment_row: HFlowContainer
var containment_item_rows: Array = []
var item_lifecycle_row: HFlowContainer
var item_lifecycle_offers: OptionButton
var item_lifecycle_serial := 0
var aftermath_row: HFlowContainer
var expand_pack_button: Button
var ration_quarter_button: Button
var ration_half_button: Button
var ration_full_button: Button
var attune_button: Button
var unattune_button: Button
var stow_button: Button
var retrieve_button: Button
var attach_button: Button
var detach_button: Button
var activate_button: Button
var pause_button: Button
var use_item_button: Button
var mix_potion_button: Button
var extinguish_light_button: Button
var hood_light_button: Button
var refuel_button: Button
var use_portion_button: Button
var pour_button: Button
var use_tool_button: Button
var encounter_button: Button
var pending_teleport_spell := ""
var pending_remote_sensor: Dictionary = {}
var pending_water_area_mode := ""
var pending_anchor_move_choice: Dictionary = {}
var pending_anchor_move_id := ""
var pending_room_creation: Dictionary = {}
var pending_save_exit: Dictionary = {}
var save_exit_serial := 0
var save_exit_cancel_button: Button
var search_button: Button
var pending_search: Dictionary = {}
var pending_ground_item: Dictionary = {}
var slow_crossing: CheckButton
var breath_status: Label
var search_sense: OptionButton
var help_choices: OptionButton
var help_recipients: OptionButton
var help_modes: OptionButton
var help_button: Button
var study_topics: OptionButton
var study_button: Button
var knowledge: RichTextLabel
# UI direction step 4: the old rows sit in a clipped holder; RoomVerbs shows them
# as lists, with a dock row on the card and a pack strip.
var room_map_button: Button
var unequip_button: Button
var object_verbs_start := 1 << 30
var room_dock: Control
var pack_strip: Control
var _dock_margin: Node
var _room_stack: Control

func start(room: Dictionary, party: Array, room_grid: HexGrid, room_hud: DungeonHUD, save_callback: Callable) -> void:
	state = room
	LocalRoomAreas.expire(state, int(GameManager.campaign_elapsed_seconds))
	for message in LocalRoomRules.advance_burning_objects(state, int(GameManager.campaign_elapsed_seconds)):
		room_hud.add_log(message)
	characters = party
	for character: Character in characters:
		character.condition_consequence_handler = _on_condition_consequence
	CreatedCreatureRules.enter_room(state, characters)
	for message in SolidRoomPassage.reconcile(state, characters): room_hud.add_log(message)
	for message in LocalRoomRules.reconcile_flight_altitudes(state, characters): room_hud.add_log(message)
	grid = room_grid
	hud = room_hud
	flush = save_callback
	var margin := hud.find_child("DockBox", true, false).get_child(0)
	var system_row := margin.get_child(0)
	_dock_margin = margin
	_room_stack = VBoxContainer.new()
	_room_stack.name = "RoomStack"
	margin.add_child(_room_stack)
	room_dock = RoomVerbs.RoomDock.new(self)
	_room_stack.add_child(room_dock)
	# The old controls keep running every rule call (and the checks drive them),
	# but nothing draws, clicks or tabs into them: a zero-size clipped holder.
	# Hidden parents would stop their popups from opening, so this isn't hide().
	var holder := Control.new()
	holder.name = "RoomControlsHolder"
	holder.clip_contents = true
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
	holder.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	_room_stack.add_child(holder)
	panel_scroll = ScrollContainer.new()
	panel_scroll.name = "LocalRoomScroll"
	panel_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	panel_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	holder.add_child(panel_scroll)
	panel_scroll.size = Vector2(640, 300)
	panel = VBoxContainer.new()
	panel.name = "LocalRoomActions"
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel_scroll.add_child(panel)
	system_row.reparent(panel)
	_shell_root = hud.get_node_or_null("Root") as Control
	if _shell_root is VttShell:
		pack_strip = RoomVerbs.PackStrip.new(self)
		_shell_root.add_child(pack_strip)
		_shell_root.pack = pack_strip
		_shell_root.pick_actor = func(member: Character): RoomVerbs.pick_actor(self, member)
		_shell_root.help_text = "Click a space to move; click an object, an ally or yourself for what you can do. F: yourself Â· I: pack."
		room_dock.pack = pack_strip
	if _shell_root != null and not _shell_root.resized.is_connected(_update_panel_height):
		_shell_root.resized.connect(_update_panel_height)
	_update_panel_height()
	if not hud.child_entered_tree.is_connected(_on_hud_child_entered_tree):
		hud.child_entered_tree.connect(_on_hud_child_entered_tree)
	var instructions := Label.new()
	instructions.text = "Click a space to move, or choose an object to interact. Each hex is five feet."
	instructions.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	panel.add_child(instructions)
	var party_row := HFlowContainer.new()
	party_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_child(party_row)
	actors = OptionButton.new()
	actors.fit_to_longest_item = false
	actors.clip_text = true
	actors.custom_minimum_size.x = 100
	for character in characters: actors.add_item(character.character_name)
	party_row.add_child(actors)
	actors.item_selected.connect(func(_index):
		pending_search.clear()
		pending_room_creation.clear()
		if not pending_save_exit.is_empty():
			save_exit_serial += 1
			_finish_save_exit_choice("")
		refresh())
	movement_modes = OptionButton.new()
	movement_modes.custom_minimum_size.x = 100
	movement_modes.set_meta("verb_label", "Move by")
	party_row.add_child(movement_modes)
	slow_crossing = CheckButton.new()
	slow_crossing.text = "Slow crossing"
	party_row.add_child(slow_crossing)
	breath_status = Label.new()
	party_row.add_child(breath_status)
	search_button = _add_button(party_row, "Search", _begin_search)
	search_button.name = "RoomSearch"
	search_sense = OptionButton.new()
	search_sense.name = "RoomSearchSense"
	search_sense.set_meta("verb_label", "Search by")
	search_sense.add_item("Look"); search_sense.set_item_metadata(0, "sight")
	search_sense.add_item("Listen"); search_sense.set_item_metadata(1, "hearing")
	search_sense.add_item("Medicine"); search_sense.set_item_metadata(2, "medicine")
	search_sense.add_item("Survival"); search_sense.set_item_metadata(3, "survival")
	party_row.add_child(search_sense)
	search_sense.item_selected.connect(func(_index): pending_search.clear(); refresh())
	var help_row := HFlowContainer.new()
	panel.add_child(help_row)
	help_choices = OptionButton.new()
	help_choices.name = "RoomHelpProficiency"
	help_choices.set_meta("verb_label", "Help with")
	help_row.add_child(help_choices)
	help_recipients = OptionButton.new()
	help_recipients.name = "RoomHelpRecipient"
	help_recipients.set_meta("verb_label", "Help whom")
	for member in characters:
		help_recipients.add_item(member.character_name)
		help_recipients.set_item_metadata(help_recipients.item_count - 1, member)
	help_row.add_child(help_recipients)
	help_modes = OptionButton.new()
	help_modes.name = "RoomHelpMode"
	help_modes.set_meta("verb_label", "Help how")
	help_modes.add_item("Physical")
	help_modes.set_item_metadata(0, "physical")
	help_modes.add_item("Verbal")
	help_modes.set_item_metadata(1, "verbal")
	help_row.add_child(help_modes)
	help_button = _add_button(help_row, "Help a check", func():
		if help_choices.selected < 0: return
		var choice: Dictionary = help_choices.get_item_metadata(help_choices.selected)
		pending_search.clear()
		pending_teleport_spell = ""
		pending_remote_sensor.clear()
		pending_water_area_mode = ""
		pending_anchor_move_id = ""
		pending_anchor_move_choice = {}
		pending_room_creation.clear()
		_result(CheckHelpRules.grant_room(state, actor(), help_recipients.get_item_metadata(help_recipients.selected), choice.kind, choice.name, characters, grid, str(help_modes.get_item_metadata(help_modes.selected)) == "verbal")))
	help_button.name = "RoomHelp"
	movement_modes.item_selected.connect(func(_index): refresh())
	room_map_button = _add_button(party_row, "Room map", func():
		if not ContainmentRules.relation(state, "character", actor().character_id).is_empty(): hud.add_log("An internal occupant cannot use the room exit.")
		else: leave_requested.emit())
	encounter_button = _add_button(party_row, "Face the guardian", func():
		if ContainmentRules.active(state): hud.add_log("Contained bodies cannot enter an encounter yet.")
		else: encounter_requested.emit())
	objects = OptionButton.new()
	objects.fit_to_longest_item = false
	objects.clip_text = true
	objects.custom_minimum_size.x = 160
	party_row.add_child(objects)
	objects.item_selected.connect(func(_index): refresh())
	var study_row := HFlowContainer.new()
	panel.add_child(study_row)
	study_topics = OptionButton.new()
	study_topics.name = "RoomStudyTopics"
	study_topics.set_meta("verb_label", "Study")
	study_topics.custom_minimum_size.x = 160
	study_topics.fit_to_longest_item = false
	study_topics.clip_text = true
	study_row.add_child(study_topics)
	study_button = _add_button(study_row, "Study", _study)
	study_button.name = "RoomStudy"
	knowledge = RichTextLabel.new()
	knowledge.name = "RoomKnowledge"
	knowledge.bbcode_enabled = false
	knowledge.fit_content = false
	knowledge.scroll_active = true
	knowledge.custom_minimum_size.y = 72
	knowledge.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	knowledge.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	panel.add_child(knowledge)
	containment_row = HFlowContainer.new()
	containment_row.name = "RoomContainment"
	panel.add_child(containment_row)
	action_row = HFlowContainer.new()
	panel.add_child(action_row)
	familiar_summon_row = HFlowContainer.new()
	panel.add_child(familiar_summon_row)
	familiar_presence_row = HFlowContainer.new()
	panel.add_child(familiar_presence_row)
	body_row = HFlowContainer.new()
	panel.add_child(body_row)
	created_row = HFlowContainer.new()
	panel.add_child(created_row)
	mode_row = HFlowContainer.new()
	mode_row.name = "RoomModeRow"
	panel.add_child(mode_row)
	item_lifecycle_row = HFlowContainer.new()
	item_lifecycle_row.name = "RoomItemLifecycle"
	panel.add_child(item_lifecycle_row)
	aftermath_row = HFlowContainer.new()
	aftermath_row.name = "RoomSourceEndChildren"
	panel.add_child(aftermath_row)
	var item_row := HFlowContainer.new()
	item_row.name = "RoomItemRow"
	item_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_child(item_row)
	var item_action_row := HFlowContainer.new()
	item_action_row.name = "RoomItemActionRow"
	item_action_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	containment_item_rows = [item_row, item_action_row]
	panel.add_child(item_action_row)
	items = OptionButton.new()
	items.fit_to_longest_item = false
	items.clip_text = true
	items.custom_minimum_size.x = 180
	item_row.add_child(items)
	items.item_selected.connect(func(_index): _refresh_item_actions())
	slots = OptionButton.new()
	slots.fit_to_longest_item = false
	slots.clip_text = true
	slots.custom_minimum_size.x = 100
	for slot in Inventory.Slot.keys(): slots.add_item(slot.capitalize())
	slots.set_meta("verb_label", "Slot")
	item_row.add_child(slots)
	_add_button(item_row, "Equip", func():
		_result(actor().inventory.equipment_control_equip(slots.selected, _selected(items))))
	unequip_button = _add_button(item_row, "Unequip", func():
		_result(actor().inventory.equipment_control_unequip(slots.selected)))
	use_item_button = _add_button(item_row, "Use", func():
		var instance := _selected(items)
		if not GroundHazardRules.policy(actor().inventory.get_instance(instance)).is_empty():
			_choose_ground_patch("deploy", instance)
			return
		var result := actor().inventory.consume_instance(instance, actor())
		result["seconds"] = 6 if result.get("success", false) else 0
		_result(result))
	mix_potion_button = _add_button(item_row, "Mix with…", func(): _mix_selected_potion())
	_add_button(item_action_row, "Recover hazard", func(): _choose_ground_patch("recover"))
	_add_button(item_action_row, "Ignite oil", func(): _choose_ground_patch("ignite"))
	_add_button(item_row, "Place", func(): _result(LocalRoomRules.place(state, actor(), _selected(items))))
	recipients = OptionButton.new()
	recipients.fit_to_longest_item = false
	recipients.clip_text = true
	recipients.custom_minimum_size.x = 100
	for character in characters: recipients.add_item(character.character_name)
	recipients.set_meta("verb_label", "Give to")
	item_row.add_child(recipients)
	_add_button(item_row, "Give", func():
		_result(LocalRoomRules.transfer(state, actor(), characters[recipients.selected], _selected(items))))
	_add_button(item_action_row, "Inspect item", func():
		var record := actor().inventory.get_instance(_selected(items))
		var definition := DataLoader.get_item(str(record.get("definition_id", "")))
		var extra: Array[String] = [RoomMeasurements.describe_item(str(record.get("definition_id", "")))]
		var q_desc := QuantityRules.describe(record)
		if not q_desc.is_empty(): extra.append(q_desc)
		var l_desc := LightSourceRules.describe(record)
		if not l_desc.is_empty(): extra.append(l_desc)
		hud.add_log("%s: %s %s" % [definition.get("name", "Item"), definition.get("description", "No details are recorded."), " ".join(extra)]))
	ration_quarter_button = _add_button(item_action_row, "Eat ¼ day", func(): _result(actor().inventory.consume_ration_portion(_selected(items), actor(), 0.25)))
	ration_half_button = _add_button(item_action_row, "Eat ½ day", func(): _result(actor().inventory.consume_ration_portion(_selected(items), actor(), 0.5)))
	ration_full_button = _add_button(item_action_row, "Eat full day", func(): _result(actor().inventory.consume_ration_portion(_selected(items), actor(), 1.0)))
	expand_pack_button = _add_button(item_action_row, "Expand pack", func():
		var result := actor().inventory.expand_pack_instance(_selected(items))
		result["seconds"] = 6 if result.get("success", false) else 0
		_result(result))
	attune_button = _add_button(item_action_row, "Attune (1 hour)", func():
		_result(actor().inventory.attune_instance(_selected(items), actor().character_id)))
	unattune_button = _add_button(item_action_row, "Unattune", func():
		_result(actor().inventory.unattune_instance(_selected(items), actor().character_id)))
	# S-196: stow the exact selected copy, or take the last stowed copy out of the selected container.
	# Batch 068: with two or more eligible compartments/contents the player picks the exact one.
	stow_button = _add_button(item_action_row, "Stow", func():
		var child := _selected(items)
		choose_exact("Stow in which compartment?", ContainerRules.stow_options(actor().inventory, child), func(o): return ContainerRules.stow_into(actor().inventory, child, o), func(): return ContainerRules.stow(actor().inventory, child)))
	retrieve_button = _add_button(item_action_row, "Take out", func():
		var host := _selected(items)
		choose_exact("Take out which copy?", ContainerRules.content_options(actor().inventory, host), func(o): return ContainerRules.take_out(actor().inventory, o), func(): return ContainerRules.retrieve_last(actor().inventory, host)))
	# S-210: attach the selected part to a socket, or detach the selected host's last part.
	attach_button = _add_button(item_action_row, "Attach", func():
		var part := _selected(items)
		choose_exact("Attach to which socket?", AttachmentRules.socket_options(actor().inventory, part), func(o): return AttachmentRules.attach_into(actor().inventory, part, o), func(): return AttachmentRules.attach_any(actor().inventory, part)))
	# S-064: start or pause the selected copy's cumulative active time.
	activate_button = _add_button(item_action_row, "Activate", func(): _result(ActiveTimeRules.activate(actor(), _selected(items), int(GameManager.campaign_elapsed_seconds))))
	pause_button = _add_button(item_action_row, "Pause", func(): _result(ActiveTimeRules.pause(actor(), _selected(items))))
	# S-197 / CXM-09: cumulative active fuel and measured portions.
	extinguish_light_button = _add_button(item_action_row, "Extinguish light", func(): _result(LightSourceRules.extinguish(actor().inventory, _selected(items))))
	hood_light_button = _add_button(item_action_row, "Hood up/down", func(): _result(LightSourceRules.toggle_hood(actor().inventory, _selected(items))))
	refuel_button = _add_button(item_action_row, "Refuel", func():
		var light_id := _selected(items)
		choose_exact("Refuel with which fuel?", LightSourceRules.refuel_options(actor().inventory, light_id), func(o): return LightSourceRules.refuel_from_option(actor().inventory, _selected(items), o), func(): return LightSourceRules.refuel(actor().inventory, _selected(items)), true))
	use_portion_button = _add_button(item_action_row, "Use portion", func():
		var selected_id := _selected(items)
		choose_exact("Use how much?", QuantityRules.portion_options(actor().inventory, selected_id, actor()), func(o): return QuantityRules.consume_option(actor().inventory, _selected(items), actor(), o), func(): return QuantityRules.consume(actor().inventory, _selected(items), 1.0, actor()), true))
	pour_button = _add_button(item_action_row, "Pour", func():
		var source_id := _selected(items)
		choose_exact("Pour into which container?", QuantityRules.pour_options(actor().inventory, source_id), func(o): return QuantityRules.pour_option(actor().inventory, _selected(items), o), func(): return QuantityRules.pour_refusal(actor().inventory, _selected(items)), true))
	use_tool_button = _add_button(item_action_row, "Use tool", func(): _use_tool())
	# S-066: start, join or stop qualified work on the selected copy.
	_add_button(item_action_row, "Start work", func(): _result(WorkRules.start(actor(), _selected(items))))
	# Batch 074: offer every other member's active work; the pick is rechecked (site proximity included) when confirmed.
	_add_button(item_action_row, "Join work", func():
		var helper := actor()
		choose_exact("Join whose work?", WorkRules.join_options(helper, characters), func(o): return WorkRules.join(helper, o.worker, str(o.instance_id)), func(): return {"success": false, "message": "Nobody nearby has work underway to join."}, true))
	# Batch 074: wait in place; the campaign clock (work, recovery, durations) advances 8 hours.
	_add_button(item_action_row, "Wait 8 hours", func(): _result({"success": true, "seconds": 28800, "message": "%s waits 8 hours." % actor().character_name}))
	_add_button(item_action_row, "Stop work", func(): _result(WorkRules.stop(actor(), _selected(items))))
	# S-169: free the selected character from a tether by a check or by cutting it.
	_add_button(item_action_row, "Rescue", func(): _tether_action("check"))
	_add_button(item_action_row, "Cut tether", func(): _tether_action("strike"))
	# S-168: escape an exact tether outside combat.
	_add_button(item_action_row, "Escape tether", func(): _tether_action("escape"))
	detach_button = _add_button(item_action_row, "Detach", func():
		var host := _selected(items)
		choose_exact("Detach which part?", AttachmentRules.part_options(actor().inventory, host), func(o): return AttachmentRules.detach_part(actor().inventory, o), func(): return AttachmentRules.detach_last(actor().inventory, host)))
	for child in item_action_row.get_children():
		if child is Button and child.text in ["Recover hazard", "Ignite oil", "Join work", "Wait 8 hours", "Escape tether"]:
			child.set_meta(RoomVerbs.SELF_META, true)
	for character: Character in characters: character._apply_condition_consequences()
	refresh()
	hud.add_log("%s — click a space to move; click an object, an ally or yourself for what you can do. Each hex is five feet." % state.get("name", "Room"))

func actor() -> Character:
	return characters[actors.selected]

## S-196/S-210 (Batch 068): offer every eligible exact option. No option runs
## `none` (which only reports the refusal); one option applies directly; two or
## more open a PopupMenu. Dismissing spends nothing; the pick is revalidated by
## `apply`, and a replayed or superseded pick (serial) is ignored.
func choose_exact(title: String, options: Array, apply: Callable, none: Callable, always_menu := false) -> void:
	exact_choice_serial += 1
	var serial := exact_choice_serial
	if options.is_empty():
		_result(none.call())
		return
	if options.size() == 1 and not always_menu: # Batch 074: a join is always offered, then confirmed.
		_result(apply.call(options[0]))
		return
	var chooser := actor()
	var menu := PopupMenu.new()
	menu.name = "ExactChoiceMenu"
	menu.title = title
	for option in options: menu.add_item(str(option.get("label", "Option")))
	panel.add_child(menu)
	exact_choice_menu = menu
	menu.id_pressed.connect(func(index):
		if serial == exact_choice_serial and index >= 0 and index < options.size():
			exact_choice_serial += 1
			if actor() != chooser: _result({"success": false, "message": "The acting character changed; nothing was moved."})
			else: _result(apply.call(options[index]))
		else: hud.add_log("That choice is no longer open; nothing was moved.")
		menu.queue_free())
	menu.popup_hide.connect(func():
		if exact_choice_menu == menu: exact_choice_menu = null
		menu.queue_free())
	ModalSurface.show_title(menu)
	menu.popup_centered(Vector2i(480, 180))

func _tether_action(mode: String) -> void:
	tether_popup_serial += 1
	var serial := tether_popup_serial
	var rescuer := actor()
	var victim: Character = rescuer if mode == "escape" else characters[recipients.selected]
	if rescuer == null or victim == null: return
	var bindings := TetherRules.binding(victim, characters)
	if mode != "escape": bindings = bindings.filter(func(b): return TetherRules.rescue_error(rescuer, victim, characters, mode, str(b.relation)).is_empty())
	var equipment := TetherRules.live_equipment_bindings(victim)
	for source in equipment:
		var item := DataLoader.get_item(str(equipment[source].copy.definition_id))
		if mode == "strike":
			bindings.append({"relation": source, "route": "cut", "label": "Cut " + str(item.name)})
		elif mode == "escape" or item.binding.get("rescue", false):
			for ability in item.binding.escape:
				bindings.append({"relation": source, "route": ability, "label": "%s against %s" % [TetherRules.ESCAPES[ability], item.name]})
	if bindings.is_empty():
		_result({"success": false, "message": "No eligible tether is selected."})
		return
	if bindings.size() == 1:
		_tether_selected(rescuer, victim, mode, str(bindings[0].relation), str(bindings[0].get("route", "")))
		return
	var menu := PopupMenu.new()
	menu.title = "Choose tether to escape" if mode == "escape" else "Choose tether to rescue"
	for binding in bindings:
		if binding.has("route"):
			menu.add_item(str(binding.label))
		else:
			menu.add_item("%s · %s" % [DataLoader.get_spell(str(binding.tether.spell_id)).get("name", "Tether"), binding.relation])
	panel.add_child(menu)
	menu.id_pressed.connect(func(index):
		if serial == tether_popup_serial and index >= 0 and index < bindings.size():
			tether_popup_serial += 1
			_tether_selected(rescuer, victim, mode, str(bindings[index].relation), str(bindings[index].get("route", "")))
		menu.queue_free())
	menu.popup_hide.connect(func(): menu.queue_free())
	ModalSurface.show_title(menu)
	menu.popup_centered(Vector2i(480, 180))

func _tether_selected(rescuer: Character, victim: Character, mode: String, relation: String, route: String = "") -> void:
	if actor() != rescuer or (mode != "escape" and characters[recipients.selected] != victim): return
	if not route.is_empty():
		var positions: Dictionary = state.get("party_positions", {})
		if not positions.has(rescuer.character_id) or not positions.has(victim.character_id): return
		var destination := LocalRoomRules.coord(positions[victim.character_id])
		if HexUtils.get_distance(LocalRoomRules.coord(positions[rescuer.character_id]), destination) > 1:
			_result({"success": false, "message": "The binding is out of reach."})
			return
		var result := TetherRules.cut_equipment(rescuer, victim, relation) if route == "cut" else TetherRules.resolve_equipment_check(rescuer, victim, relation, route)
		var copy: Dictionary = result.get("copy", {})
		if not copy.is_empty(): state.objects.append(LocalRoomRules.placed_item(state, copy, destination))
		GameManager.remember_dungeon()
		_result(result)
		return
	_result(TetherRules.escape(victim, characters, 0, relation) if mode == "escape" else TetherRules.rescue(rescuer, victim, characters, mode, relation))

func _selected(selector: OptionButton) -> String:
	return str(selector.get_item_metadata(selector.selected)) if selector.selected >= 0 else ""


func _body_target() -> Character:
	var selected := _selected(body_targets)
	for member in characters:
		if member.character_id == selected: return member
	return null


func _refresh_bodies() -> void:
	var previous := _selected(body_targets) if body_targets != null else ""
	for child in body_row.get_children():
		body_row.remove_child(child)
		child.queue_free()
	body_row.visible = characters.any(func(member): return member.current_hp <= 0) or "revivify" in actor().known_spells or "gentle_repose" in actor().known_spells
	if not body_row.visible: return
	body_targets = OptionButton.new()
	body_targets.name = "RecoveryTarget"
	for member in characters:
		body_targets.add_item(member.character_name)
		body_targets.set_item_metadata(body_targets.item_count - 1, member.character_id)
		if member.character_id == previous: body_targets.select(body_targets.item_count - 1)
	body_row.add_child(body_targets)
	body_targets.item_selected.connect(func(_index): _refresh_bodies())
	var target := _body_target()
	if target == null: return
	var status := Label.new()
	status.name = "RecoveryStatus"
	status.text = CorpseRules.status(target, int(GameManager.campaign_elapsed_seconds))
	body_row.add_child(status)
	var willingness := CheckBox.new()
	willingness.name = "RevivalWillingness"
	willingness.text = "Accept revival"
	willingness.button_pressed = target.revival_willing
	body_row.add_child(willingness)
	willingness.toggled.connect(func(accepted): target.revival_willing = accepted; flush.call())
	for spell_id in ["revivify", "gentle_repose"]:
		if spell_id not in actor().known_spells: continue
		var recovery_spell_id: String = spell_id
		_add_button(body_row, DataLoader.get_spell(spell_id)["name"], func():
			_result(LocalRoomBodies.cast(state, actor(), _body_target(), characters, recovery_spell_id)))
		if spell_id == "gentle_repose":
			_add_button(body_row, "Gentle Repose ritual (10 min)", func():
				_result(LocalRoomBodies.cast(state, actor(), _body_target(), characters, "gentle_repose", true)))


func _refresh_item_actions() -> void:
	if expand_pack_button == null or items == null:
		return
	var can_act := actor().is_alive and not CombatAction.is_incapacitated(actor())
	var record := actor().inventory.get_instance(_selected(items))
	var definition := DataLoader.get_item(str(record.get("definition_id", "")))
	var is_ration := str(record.get("definition_id", "")) == "rations"
	ration_quarter_button.disabled = not can_act or not is_ration
	ration_half_button.disabled = not can_act or not is_ration
	ration_full_button.disabled = not can_act or not is_ration
	expand_pack_button.disabled = not can_act or definition.get("pack_contents", []).is_empty()
	var item_state: Dictionary = record.get("state", {})
	attune_button.disabled = not can_act or not bool(definition.get("requires_attunement", false)) or not str(item_state.get("attuned_to", "")).is_empty()
	unattune_button.disabled = not can_act or str(item_state.get("attuned_to", "")) != actor().character_id
	if use_item_button != null: use_item_button.disabled = not can_act or record.is_empty()
	if mix_potion_button != null: mix_potion_button.disabled = not can_act or not PotionMixingRules.is_mixable_potion(definition) or _mix_partners(str(record.get("instance_id", ""))).is_empty()
	if detach_button != null: detach_button.disabled = not can_act or AttachmentRules.attached(actor().inventory, str(record.get("instance_id", ""))).is_empty()
	if retrieve_button != null: retrieve_button.disabled = not can_act or ContainerRules.contents(actor().inventory, str(record.get("instance_id", ""))).is_empty()
	if extinguish_light_button != null: extinguish_light_button.disabled = not can_act or not LightSourceRules.is_lit(record)
	if hood_light_button != null: hood_light_button.disabled = not can_act or not bool(LightSourceRules.policy(str(record.get("definition_id", ""))).get("hoodable", false))
	if refuel_button != null: refuel_button.disabled = not can_act or not LightSourceRules.can_refuel(actor().inventory, str(record.get("instance_id", "")))
	if use_portion_button != null: use_portion_button.disabled = not can_act or QuantityRules.portion_options(actor().inventory, str(record.get("instance_id", "")), actor()).is_empty()
	if use_tool_button != null: use_tool_button.disabled = not can_act or ToolRules.hand_tasks(str(record.get("definition_id", ""))).is_empty()
	if pour_button != null: pour_button.disabled = not can_act or not QuantityRules.has_measured(record) or QuantityRules.amount(record) <= QuantityRules.EPSILON

func _choose_ground_patch(action: String, instance: String = "") -> void:
	if not pending_ground_item.is_empty():
		pending_ground_item.clear()
		hud.add_log("Ground selection canceled.")
		return
	pending_ground_item = {"actor": actor(), "room": state, "action": action, "instance": instance}
	hud.add_log("Choose the ground hex. Press the same control to cancel.")


func click(position: Vector2i) -> void:
	if not pending_ground_item.is_empty():
		var request := pending_ground_item
		pending_ground_item = {}
		if not is_same(request.actor, actor()) or not is_same(request.room, state) or not state.party_positions.has(actor().character_id): return
		var origin := LocalRoomRules.coord(state.party_positions[actor().character_id])
		var altitude := LocalRoomRules.altitude_feet(state, actor().character_id)
		var result := GroundHazardRules.deploy(state, actor(), str(request.instance), origin, altitude, position) if request.action == "deploy" else GroundHazardRules.patch_action(state, actor(), origin, altitude, position, str(request.action))
		_result(result)
		return
	if not pending_search.is_empty():
		var request := pending_search
		pending_search = {}
		if not is_same(request.actor, actor()) or not is_same(request.room, state): refresh(); return
		if str(request.sense) in ["medicine", "survival"]:
			var source_field := "medical_search" if str(request.sense) == "medicine" else "tracks_search"
			var snapshots: Array = request.get("clue_sources", [])
			for snapshot in snapshots:
				if LocalRoomRules.coord(snapshot.position) != position: continue
				var live := LocalRoomRules.get_object(state, str(snapshot.id))
				var stale := live.is_empty()
				if not stale:
					stale = LocalRoomRules.coord(live.position) != position or live.get(source_field, {}) != snapshot.get(source_field, {})
					stale = stale or bool(live.get("removed", false)) or int(live.get("hp", 1)) <= 0
					if str(request.sense) == "medicine":
						stale = stale or str(live.get("remains", "destroyed")) == "destroyed"
						stale = stale or int(GameManager.campaign_elapsed_seconds) > int(snapshot.medical_search.get("recent_until_seconds", -1))
					stale = stale or not ContainmentRules.relation(state, "object", str(live.id)).is_empty()
					stale = stale or PhysicalFactsRules.get_plane(live, state) != PhysicalFactsRules.get_plane(actor(), state)
				if stale:
					_result(LocalRoomRules.failure("That Search clue source is stale. Choose Search again."))
					return
		_result(LocalRoomSearchRules.search(state, actor(), position, grid, characters, str(request.sense)))
		return
	if not pending_anchor_move_id.is_empty():
		if pending_anchor_move_choice.has("vessel"):
			var choice := pending_anchor_move_choice
			pending_anchor_move_id = ""
			pending_anchor_move_choice = {}
			if not is_same(choice.room, state) or not is_same(choice.actor, actor()) or choice.serial != containment_serial or choice.position != ContainmentRules.location(state, "character", choice.vessel.character_id, characters) or choice.rows != state.get("containment_occupants", []):
				_result(LocalRoomRules.failure("That vessel movement choice changed."))
				return
			_result(VesselProjectionRules.move(state, actor(), choice.vessel, position, grid, characters))
			return
		var anchor := LocalRoomRules.get_object(state, pending_anchor_move_id)
		pending_anchor_move_id = ""
		var choice := pending_anchor_move_choice
		pending_anchor_move_choice = {}
		if not choice.is_empty() and (not is_same(choice.body, anchor) or not is_same(choice.room, state) or not is_same(choice.actor, actor()) or choice.serial != containment_serial or choice.position != anchor.get("position") or choice.policy != ContainmentRules.policy(anchor) or choice.rows != state.get("containment_occupants", [])):
			_result(LocalRoomRules.failure("That container movement choice changed. Choose again."))
			return
		_result(TetherRules.move_object_anchor(anchor, state, position, characters))
		refresh()
		return
	if not state.get("containment_occupants", []).is_empty():
		_result(LocalRoomRules.move(state, actor(), position, grid, "walk", characters))
		return
	if not pending_save_exit.is_empty():
		var options: Array = pending_save_exit.get("options", [])
		var ids: Array = pending_save_exit.get("ids", [])
		var index := options.find(position)
		if index < 0 or index + 1 >= ids.size():
			hud.add_log("That exit is no longer offered. Choose a highlighted room hex or cancel.")
			return
		_finish_save_exit_choice(str(ids[index + 1]))
		return
	if not pending_room_creation.is_empty():
		LocalRoomCreated.choose_destination(self, position)
		return
	if not pending_water_area_mode.is_empty():
		var mode := pending_water_area_mode
		pending_water_area_mode = ""
		_result(LocalRoomRules.create_or_destroy_water_area(state, mode, position, actor(), characters))
		return
	if not pending_remote_sensor.is_empty():
		var selection := pending_remote_sensor
		pending_remote_sensor = {}
		if selection.caster != actor(): return
		var caster: Character = selection.caster
		var spell: Dictionary = selection.spell
		var error := RoomRemoteSensor.position_error(state, caster, spell, position, grid)
		if not error.is_empty():
			_result(LocalRoomRules.failure(error))
			return
		_choose_timed_payment(caster, spell, func(payment):
			return RoomRemoteSensor.start(state, caster, payment, str(selection.sense), position, grid))
		return
	if not pending_teleport_spell.is_empty():
		var spell_id := pending_teleport_spell
		pending_teleport_spell = ""
		_result(LocalRoomRules.cast_teleport(state, spell_id, actor(), position, grid, characters))
		return
	var object := LocalRoomRules.object_at(state, position)
	if not object.is_empty():
		for index in objects.item_count:
			if _object_id(index) == str(object["id"]):
				objects.select(index)
				refresh()
				if RoomVerbs.may_open(self): RoomVerbs.open_object(self, RoomVerbs.anchor(self))
				return
	if RoomVerbs.may_open(self):
		for member: Character in characters:
			var spot: Variant = state.get("party_positions", {}).get(member.character_id)
			if spot == null or LocalRoomRules.coord(spot) != position or not ContainmentRules.relation(state, "character", member.character_id).is_empty(): continue
			if member == actor(): RoomVerbs.open_self(self, RoomVerbs.anchor(self))
			else: RoomVerbs.open_ally(self, member, RoomVerbs.anchor(self))
			return
	var mode := str(movement_modes.get_item_metadata(movement_modes.selected)) if movement_modes != null and movement_modes.item_count > 0 else "walk"
	_result(LocalRoomRules.move(state, actor(), position, grid, mode, characters, slow_crossing.button_pressed))


func choose_save_exit(options: Array, ids: Array) -> String:
	if options.is_empty() or ids.size() != options.size() + 1: return ""
	pending_search.clear()
	save_exit_serial += 1
	var mine := save_exit_serial
	pending_save_exit = {"options": options.duplicate(), "ids": ids.duplicate(), "actor_id": actor().character_id}
	var highlights: Dictionary = {}
	for option in options: highlights[option] = HexHighlight.HIGHLIGHT_COLORS[HexHighlight.HighlightType.SPELL]
	grid.set_highlights(highlights)
	var paused_controls: Array = []
	for control in panel.find_children("*", "BaseButton", true, false):
		paused_controls.append({"control": control, "disabled": control.disabled})
		control.disabled = true
	save_exit_cancel_button = _add_button(action_row, "Cancel exit", func(): _finish_save_exit_choice(""))
	hud.add_log("Choose a highlighted legal room hex for the required exit, or cancel.")
	var answer: String = await save_exit_choice_completed
	for paused in paused_controls:
		if is_instance_valid(paused.control): paused.control.disabled = paused.disabled
	if mine != save_exit_serial: return ""
	save_exit_serial += 1
	return answer


func _finish_save_exit_choice(answer: String) -> void:
	if pending_save_exit.is_empty(): return
	pending_save_exit.clear()
	grid.clear_highlights()
	if save_exit_cancel_button != null:
		save_exit_cancel_button.queue_free()
		save_exit_cancel_button = null
	save_exit_choice_completed.emit(answer)

func _object_id(index: int) -> String:
	return str(objects.get_item_metadata(index))

func refresh() -> void:
	hud.btn_sheet.disabled = not RoomTimedCast.pending.is_empty()
	for button in panel.find_children("*", "Button", true, false):
		if button.has_meta("timed_cast_disabled"):
			button.disabled = false
			button.remove_meta("timed_cast_disabled")
	pending_search.clear()
	grid.perception_observer = actor()
	breath_status.text = "" if actor().breath.is_empty() else ("Breath · %d s" % int(actor().breath.remaining) if int(actor().breath.remaining) > 0 else "Suffocating")
	ContainmentUI.refresh(self)
	_refresh_source_end_children()
	LocalRoomCreated.refresh(self)
	LocalRoomModes.refresh(self) # Batch 062: owned modes outside combat.
	ItemLifecycleUI.refresh_room(self)
	if movement_modes != null:
		var selected_mode := "walk"
		if movement_modes.item_count > 0 and movement_modes.selected >= 0: selected_mode = str(movement_modes.get_item_metadata(movement_modes.selected))
		movement_modes.clear()
		for mode in ["walk", "climb", "swim", "fly", "levitate"]:
			if LocalRoomRules.movement_speed_feet(actor(), mode) <= 0: continue
			movement_modes.add_item(mode.capitalize())
			movement_modes.set_item_metadata(movement_modes.item_count - 1, mode)
			if mode == selected_mode: movement_modes.select(movement_modes.item_count - 1)
		if movement_modes.selected < 0 and movement_modes.item_count > 0: movement_modes.select(0)
	grid.tiles.clear()
	grid.cover_plane = PhysicalFactsRules.get_plane(state)
	grid.remote_sensor_room_key = RoomRemoteSensor.room_key(state)
	grid.clear_entities()
	grid.clear_highlights()
	for cell in state["cells"]:
		var tile := HexTile.new()
		tile.coord = LocalRoomRules.coord(cell)
		tile.terrain = HexTile.TerrainType.WATER if LocalRoomRules.surface_at(state, tile.coord) == "water" else HexTile.TerrainType.ROAD
		tile.is_visible = true
		tile.is_revealed = true
		tile.custom_properties["blocks_movement"] = not LocalRoomRules.passable(state, tile.coord)
		tile.custom_properties["ground_hazard_tint"] = GroundHazardRules.tint(state, tile.coord)
		tile.custom_properties["surface"] = LocalRoomRules.surface_at(state, tile.coord)
		tile.custom_properties["blocks_sight"] = LocalRoomRules.blocks_sight(state, tile.coord)
		tile.custom_properties["blocks_sound"] = LocalRoomRules.blocks_sound(state, tile.coord)
		tile.custom_properties["cover"] = CoverRules.room_degree(state, tile.coord)
		tile.custom_properties["ambient_illumination"] = state.get("ambient_light", "bright")
		tile.custom_properties["elevation_feet"] = LocalRoomRules.elevation_feet(state, tile.coord)
		tile.custom_properties["ceiling_feet"] = LocalRoomRules.ceiling_feet(state, tile.coord)
		if tile.custom_properties["blocks_movement"] and LocalRoomRules.has_wall(state, tile.coord):
			tile.custom_properties["wall_height_feet"] = LocalRoomRules.wall_height_feet(state, tile.coord)
			tile.custom_properties["wall_material"] = LocalRoomRules.wall_material(state, tile.coord)
		grid.add_tile(tile)
	for character in characters:
		if not ContainmentRules.relation(state, "character", character.character_id).is_empty(): continue
		grid.add_entity({"hex_position": LocalRoomRules.coord(state["party_positions"][character.character_id]), "character": character, "is_player": true, "color": Color(0.6, 0.8, 1.0)})
		for record in character.inventory.owned_instances():
			var bright := LightSourceRules.bright_radius_hexes(record, character)
			var dim := LightSourceRules.dim_radius_hexes(record, character)
			if dim > 0: grid.add_entity({"hex_position":LocalRoomRules.coord(state.party_positions[character.character_id]), "is_physical_light_source":true, "color":Color(1.0, 0.78, 0.36), "light_instance_id":str(record.instance_id), "bright_light_radius_hexes":bright, "dim_light_radius_hexes":dim})
	for character in characters:
		if PaladinRules.find_steed_state(character).is_empty(): continue
		var steed_position := LocalRoomRules.find_steed_position(state, character, characters)
		if steed_position != Vector2i(9999, 9999):
			grid.add_entity({"hex_position": steed_position, "is_player": true, "is_steed": true, "name": "%s's Steed" % character.character_name, "color": Color(0.62, 0.43, 0.28)})
	for character in characters:
		var familiar_position := LocalRoomFamiliars.ensure_position(state, character, characters)
		if familiar_position != FamiliarRules.ABSENT:
			grid.add_entity({"hex_position": familiar_position, "character": FamiliarRules.character(character), "is_player": true, "is_familiar": true, "color": Color(0.55, 0.9, 0.65)})
	for owner in characters:
		for id in owner.item_projections:
			var projected := ItemProjectionRules.actor(owner, str(id))
			var position: Variant = state.get("created_actor_positions", {}).get(ItemProjectionRules.actor_id(str(id)), null)
			if projected != null and projected.is_alive and position is Array:
				grid.add_entity({"hex_position": LocalRoomRules.coord(position), "character": projected, "name": projected.character_name, "is_player": true, "is_created_actor": true, "color": Color(0.7, 0.6, 0.4)})
		for created in CreatedActorRules.actors(owner):
			var created_position: Variant = state.get("created_actor_positions", {}).get(created.character_id, null)
			if created_position is Array and created_position.size() == 2:
				grid.add_entity({"hex_position": LocalRoomRules.coord(created_position), "character": created, "name": created.character_name, "is_player": true, "is_created_actor": true, "color": Color(0.4, 0.8, 0.55)})
	for record in CreatedCreatureRules.room_records(state):
		grid.add_entity({"hex_position": LocalRoomRules.coord(record["position"]), "character": CreatedCreatureRules.character(record), "name": "%s %s" % [record["form_id"], record["serial"]], "is_player": CreatedCreatureRules.controlled(record), "color": Color(0.4, 0.8, 0.55) if CreatedCreatureRules.controlled(record) else Color.RED})
	if ContainmentRules.relation(state, "character", actor().character_id).is_empty(): grid.add_highlight(LocalRoomRules.coord(state["party_positions"][actor().character_id]), HexHighlight.HIGHLIGHT_COLORS[HexHighlight.HighlightType.SELECTED])
	for exit in state["exits"]:
		grid.add_highlight(LocalRoomRules.coord(exit), HexHighlight.HIGHLIGHT_COLORS[HexHighlight.HighlightType.MOVEMENT])
	if not bool(state.get("encounter_cleared", false)):
		for index in state["encounter_monsters"].size():
			var monster := DataLoader.get_monster(str(state["encounter_monsters"][index])).duplicate(true)
			monster["monster_id"] = monster["id"]
			grid.add_entity({"hex_position": LocalRoomRules.coord(state["monster_spawns"][index]), "monster": monster, "is_player": false, "color": Color.RED})
	var selected := _selected(objects)
	objects.clear()
	for object in state["objects"]:
		if bool(object.get("removed", false)) or not ContainmentRules.relation(state, "object", str(object.id)).is_empty(): continue
		var obj_pos := LocalRoomRules.coord(object["position"])
		grid.add_entity({"hex_position": obj_pos, "world_object": object, "color": Color(0.85, 0.69, 0.39)})
		if str(object.get("kind", "")) == "loose":
			for rec in object.get("contents", []):
				if rec is Dictionary and LightSourceRules.dim_radius_hexes(rec) > 0:
					grid.add_entity({"hex_position": obj_pos, "is_physical_light_source": true, "color": Color(1.0, 0.78, 0.36), "light_instance_id": str(rec.get("instance_id", "")), "bright_light_radius_hexes": LightSourceRules.bright_radius_hexes(rec), "dim_light_radius_hexes": LightSourceRules.dim_radius_hexes(rec)})
		if not LocalRoomSearchRules.known(object, actor()): continue
		objects.add_item("%s%s" % [object["name"], " [locked]" if object.get("locked", false) else ""])
		objects.set_item_metadata(objects.item_count - 1, object["id"])
		if selected == str(object["id"]): objects.select(objects.item_count - 1)
	grid.selected_object_id = _object_id(objects.selected) if objects.selected >= 0 else ""
	grid.perception_participants = grid.entities.filter(func(entity): return entity.get("character") is Character)
	LocalRoomSearchRules.sync_obscurement(state, grid, actor())
	objects.tooltip_text = objects.get_item_text(objects.selected) if objects.selected >= 0 else ""
	for child in action_row.get_children():
		action_row.remove_child(child)
		child.queue_free()
	object_verbs_start = 1 << 30
	# Shared spells revalidate containment crossings; encounter transfer still needs S-172.
	var melded: bool = state.get("solid_occupants", {}).has(actor().character_id)
	var occupied: bool = not state.get("containment_occupants", []).is_empty() or melded
	search_button.disabled = occupied or not actor().is_alive or CombatAction.is_incapacitated(actor()) or not pending_save_exit.is_empty()
	var previous_help: Variant = help_choices.get_item_metadata(help_choices.selected) if help_choices.selected >= 0 else {}
	help_choices.clear()
	for choice in CheckHelpRules.options(actor()):
		help_choices.add_item(str(choice.name))
		help_choices.set_item_metadata(help_choices.item_count - 1, choice)
		if choice == previous_help: help_choices.select(help_choices.item_count - 1)
	help_button.disabled = search_button.disabled or help_choices.item_count == 0
	var previous_topic := _selected(study_topics)
	study_topics.clear()
	var study_source := LocalRoomRules.get_object(state, _selected(objects), actor())
	if StudyRules.object_error(study_source).is_empty():
		for topic in study_source.get("study", []):
			study_topics.add_item("%s (%s)" % [str(topic.question), str(topic.skill)])
			study_topics.set_item_metadata(study_topics.item_count - 1, str(topic.id))
			if str(topic.id) == previous_topic: study_topics.select(study_topics.item_count - 1)
	for topic in StudyRules.recollection_topics(state):
		var recollection_id := "recollection:%s" % str(topic.id)
		study_topics.add_item("Recall: %s (%s)" % [str(topic.question), str(topic.skill)])
		study_topics.set_item_metadata(study_topics.item_count - 1, recollection_id)
		if recollection_id == previous_topic: study_topics.select(study_topics.item_count - 1)
	study_button.disabled = search_button.disabled or study_topics.item_count == 0
	study_topics.tooltip_text = study_topics.get_item_text(study_topics.selected) if study_topics.selected >= 0 else "Unknown: this source has no authored Study questions."
	var learned := StudyRules.answers(state, actor())
	var medical_learned: Array[String] = []
	var track_clues: Array[String] = []
	for object in state.get("objects", []):
		if actor().character_id in object.get("medical_discovered_by", []): medical_learned.append(str(object.medical_search.information))
		if actor().character_id in object.get("tracks_discovered_by", []): track_clues.append(str(object.tracks_search.information))
	var knowledge_lines := learned.duplicate()
	knowledge_lines.append_array(medical_learned)
	knowledge_lines.append_array(track_clues)
	knowledge.text = "Knowledge: " + "\n".join(knowledge_lines) if not knowledge_lines.is_empty() else "Knowledge: no answers learned here."
	for row in [familiar_summon_row, familiar_presence_row, body_row, created_row, mode_row, item_lifecycle_row, aftermath_row] + containment_item_rows: row.visible = not occupied
	if occupied and ContainmentRules.relation(state, "character", actor().character_id).is_empty() and not VesselProjectionRules.actors([actor()]).is_empty(): item_lifecycle_row.show()
	_refresh_shared_spells()
	if occupied:
		if melded:
			_add_button(action_row, "Exit stone", func(): _result(SolidRoomPassage.leave(state, actor(), characters)))
		encounter_button.disabled = true
		grid.queue_redraw()
		return
	if _refresh_timed_cast(): return
	for movement_spell in actor().known_spells:
		if not SourceBenefitRules.spell_movement_modes(DataLoader.get_spell(movement_spell)).is_empty() and SpellSupport.is_available(DataLoader.get_spell(movement_spell)):
			var selected_movement_spell: String = movement_spell
			_add_button(action_row, "Cast %s" % str(DataLoader.get_spell(selected_movement_spell).get("name", selected_movement_spell)), func():
				_result(LocalRoomRules.cast_movement_spell(state, selected_movement_spell, actor(), characters)))
	if not WarlockRules.granted(actor(), "pact_weapon").is_empty():
		_add_button(action_row, "Bond pact weapon", func():
			var bonded := WarlockRules.bond_pact_weapon(actor())
			_result({"success": bonded.get("success", false), "seconds": int(bonded.get("seconds", 0)), "message": bonded.get("message", "")}))
	for room_spell in LocalRoomSpellEffects.known(actor(), "self"):
		var self_spell_id := str(room_spell.id)
		_add_button(action_row, "Cast %s" % str(room_spell.get("name", self_spell_id)), func():
			_result(LocalRoomSpellEffects.cast(state, actor(), self_spell_id, actor(), characters)))
	if RoomTimedCast.pending.is_empty():
		for spell in LocalRoomSpellEffects.known(actor(), "remote_sensor"):
			for sense in spell.room_effect.focus_by_sense:
				var option := str(sense)
				var focus: String = spell.room_effect.focus_by_sense[sense]
				var pick := _add_button(action_row, "%s (%s)" % [spell.name, option], func():
					pending_search.clear()
					pending_teleport_spell = ""
					pending_water_area_mode = ""
					pending_anchor_move_id = ""
					pending_anchor_move_choice.clear()
					pending_room_creation.clear()
					pending_remote_sensor = {"caster": actor(), "spell": spell, "sense": option}
					hud.add_log("Choose a visible space, or an obvious space just beyond a door or corner.")
					var highlights := {}
					for coord in grid.tiles:
						if RoomRemoteSensor.position_error(state, actor(), spell, coord, grid).is_empty():
							highlights[coord] = HexHighlight.HIGHLIGHT_COLORS[HexHighlight.HighlightType.SPELL]
					grid.set_highlights(highlights))
				pick.disabled = actor().inventory.required_spell_component_instance(RoomRemoteSensor.sense_spell(spell, focus)).is_empty()
		var sensor := BorrowedSenses.fixed_viewpoint(actor(), grid)
		if not sensor.is_empty():
			var name: String = DataLoader.get_spell(sensor.record.spell_id).name
			_add_button(action_row, "Switch %s sense (%s)" % [name, sensor.record.remote_sensor.sense], func():
				var sense := BorrowedSenses.switch_sense(actor(), str(sensor.source), grid)
				if not sense.is_empty(): _result({"success": true, "seconds": 6, "message": "You can now %s through the sensor." % sense}))
			if sensor.record.remote_sensor.sense == "see":
				_add_button(action_row, "Look through %s" % name, func(): _look_through_remote_sensor())
		for spell in LocalRoomSpellEffects.known(actor(), "participants"):
			_add_rest_benefit_picker(spell)
		for spell in LocalRoomSpellEffects.known(actor(), "identify"):
			_add_identify_picker(spell)
	for kind in ["party_member", "other_party_member"]:
		for room_spell in LocalRoomSpellEffects.known(actor(), kind):
			for member: Character in characters:
				if not LocalRoomSpellEffects.offers(room_spell, actor(), member): continue
				var party_spell_id := str(room_spell.id)
				var chosen := member
				_add_button(action_row, "%s → %s" % [str(room_spell.get("name", party_spell_id)), member.character_name], func():
					if ClassProgression._spell_casting_time_seconds(room_spell) > 6 and room_spell.room_effect.type == "repair_corrosion":
						_result(LocalRoomSpellEffects.start_timed(state, actor(), room_spell, [chosen], grid))
						return
					var cast := LocalRoomSpellEffects.cast(state, actor(), party_spell_id, chosen, characters)
					_result(cast)
					if cast.get("success", false) and cast.has("exchange"):
						var exchange: Dictionary = await hud.request_message_exchange(actor().character_name, chosen.character_name, -1, int(cast.exchange.max_words))
						if not exchange.get("success", false): hud.add_log("The message was not sent."))
			if str(room_spell.room_effect.type) == "message_exchange" and bool(room_spell.room_effect.get("allow_npc_targets", false)):
				for npc in state.get("npcs", []):
					if not npc is Dictionary or not LocalRoomSpellEffects.offers(room_spell, actor(), npc): continue
					var npc_spell_id := str(room_spell.id)
					var chosen_npc: Dictionary = npc
					_add_button(action_row, "%s → %s" % [str(room_spell.get("name", npc_spell_id)), MessageRules.actor_name(chosen_npc)], func():
						var cast := LocalRoomSpellEffects.cast(state, actor(), npc_spell_id, chosen_npc, characters)
						_result(cast)
						if cast.has("npc_reply"):
							hud.add_log("%s replies: \"%s\"" % [MessageRules.actor_name(chosen_npc), str(cast.npc_reply)]))
	for bond_spell in LocalRoomSpellEffects.known(actor(), "telepathic_bond"):
		var bond_spell_id := str(bond_spell.id)
		var willing_party: Array = characters.filter(func(c: Character): return c.is_alive and MessageRules.is_willing_actor(c) and not CommunicationRules.known_languages(c).is_empty())
		if willing_party.size() >= 2:
			_add_button(action_row, "%s (party)" % str(bond_spell.get("name", bond_spell_id)), func():
				_result(LocalRoomSpellEffects.cast(state, actor(), bond_spell_id, willing_party, characters)))
	if not LocalRoomSpellEffects.first_known(actor(), "water_object").is_empty():
		_add_button(action_row, "Create Water Rain", func():
			pending_search.clear()
			pending_water_area_mode = "rain"
			hud.add_log("Choose the center of the 30-foot rain cube."))
		_add_button(action_row, "Destroy Fog", func():
			pending_search.clear()
			pending_water_area_mode = "clear_fog"
			hud.add_log("Choose the center of the 30-foot cube to clear of fog."))
	for row in [familiar_summon_row, familiar_presence_row]:
		for child in row.get_children():
			row.remove_child(child)
			child.queue_free()
	var chain_pact := not WarlockRules.granted(actor(), "familiar_pact").is_empty()
	var familiar_spell_id := FamiliarRules.familiar_spell_id(actor())
	familiar_summon_row.visible = actor().has_feature("druid_wild_companion") or not familiar_spell_id.is_empty() or chain_pact
	familiar_presence_row.visible = not FamiliarRules.state(actor()).is_empty()
	if actor().has_feature("druid_wild_companion"):
		var familiar_forms := OptionButton.new()
		for form in DruidRules.wild_companion_forms():
			familiar_forms.add_item(str(form.get("name", form["id"])))
			familiar_forms.set_item_metadata(familiar_forms.item_count - 1, form["id"])
		familiar_summon_row.add_child(familiar_forms)
		var shape_summon := _add_button(familiar_summon_row, "Familiar: Wild Shape use", func():
			_result(LocalRoomFamiliars.summon(state, actor(), characters, _selected(familiar_forms), "wild_shape")))
		shape_summon.disabled = int(actor().feature_uses.get("druid_wild_shape_uses", 0)) <= 0
		var slot_summon := _add_button(familiar_summon_row, "Familiar: spell slot", func():
			_result(LocalRoomFamiliars.summon(state, actor(), characters, _selected(familiar_forms), "spell_slot")))
		slot_summon.disabled = not actor().spell_slots.values().any(func(value): return int(value) > 0)
	if not familiar_spell_id.is_empty() or chain_pact:
		var spell_forms := OptionButton.new()
		for form in DruidRules.wild_companion_forms():
			spell_forms.add_item(str(form.get("name", form["id"])))
			spell_forms.set_item_metadata(spell_forms.item_count - 1, form["id"])
		if chain_pact:
			for chain_form in FamiliarRules.pact_forms(actor()):
				spell_forms.add_item(str(DataLoader.get_monster(chain_form).get("name", chain_form)))
				spell_forms.set_item_metadata(spell_forms.item_count - 1, chain_form)
		familiar_summon_row.add_child(spell_forms)
		var creature_types := OptionButton.new()
		for type in ["celestial", "fey", "fiend"]:
			creature_types.add_item(type.capitalize())
			creature_types.set_item_metadata(creature_types.item_count - 1, type)
		familiar_summon_row.add_child(creature_types)
		_add_button(familiar_summon_row, "%s (1 hour)" % str(DataLoader.get_spell(familiar_spell_id if not familiar_spell_id.is_empty() else FamiliarRules.catalog_familiar_spell_id()).get("name", "Find Familiar")), func():
			_result(LocalRoomFamiliars.cast_find_familiar(state, actor(), characters, _selected(spell_forms), _selected(creature_types))))
		_add_button(familiar_summon_row, "%s ritual (70 min)" % str(DataLoader.get_spell(familiar_spell_id if not familiar_spell_id.is_empty() else FamiliarRules.catalog_familiar_spell_id()).get("name", "Find Familiar")), func():
			_result(LocalRoomFamiliars.cast_find_familiar(state, actor(), characters, _selected(spell_forms), _selected(creature_types), true)))
	var familiar_state := FamiliarRules.state(actor())
	_refresh_bodies()
	if not familiar_state.is_empty():
		var familiar_status := Label.new()
		familiar_status.text = "Familiar %d/%d HP%s" % [int(familiar_state["current_hp"]), int(familiar_state["max_hp"]), " · dismissed" if bool(familiar_state["pocket"]) else ""]
		familiar_presence_row.add_child(familiar_status)
		var presence_mode := "recall" if bool(familiar_state["pocket"]) else "dismiss"
		_add_button(familiar_presence_row, "Recall familiar" if presence_mode == "recall" else "Dismiss familiar", func():
			_result(LocalRoomFamiliars.change_presence(state, actor(), characters, presence_mode)))
		_add_button(familiar_presence_row, "Release familiar", func():
			_result(LocalRoomFamiliars.change_presence(state, actor(), characters, "release")))
	var steed_state := PaladinRules.find_steed_state(actor())
	if not steed_state.is_empty() and int(steed_state.get("current_hp", 0)) > 0:
		var mounted := bool(steed_state.get("mounted", false))
		_add_button(action_row, "Dismount Steed" if mounted else "Mount Steed", func():
			_result(LocalRoomRules.toggle_find_steed_mount(state, actor(), characters)))
	for spell_id in SpellPermissionRules.spell_ids(actor()):
		var travel := DataLoader.get_spell(str(spell_id))
		if travel.get("target") != "self" or not SpellSupport.is_available(travel) or TravelPlacementRules.range_hexes(travel) < 1: continue
		_add_button(action_row, str(travel.name), func():
			pending_search.clear()
			pending_teleport_spell = str(travel.id)
			hud.add_log("Choose a destination for %s within %d feet." % [travel.name, TravelPlacementRules.range_hexes(travel) * 5])
			refresh())
	if not pending_teleport_spell.is_empty():
		_add_button(action_row, "Cancel teleport", func():
			pending_teleport_spell = ""
			refresh())
	if CombatAction.has_marker(actor(), "gaseous_movement"):
		_add_button(action_row, "End Gaseous Form (Magic)", func(): _result(LocalRoomRules.end_gaseous_form(actor())))
	var actor_altitude := LocalRoomRules.altitude_feet(state, actor().character_id)
	var actor_floor := LocalRoomRules.elevation_feet(state, LocalRoomRules.coord(state["party_positions"][actor().character_id]))
	if actor().movement_speed_feet("fly") > 0 or actor_altitude > actor_floor:
		var altitude_label := Label.new()
		var room_ceiling := LocalRoomRules.ceiling_feet(state, LocalRoomRules.coord(state["party_positions"][actor().character_id]))
		altitude_label.text = "Altitude: %d ft · ceiling %d ft" % [actor_altitude, room_ceiling]
		action_row.add_child(altitude_label)
		if actor().movement_speed_feet("fly") > 0:
			var rise_button := _add_button(action_row, "Fly up 5 ft", func(): _result(LocalRoomRules.change_flight_altitude(state, actor(), 5)))
			rise_button.disabled = actor_altitude + 10 > LocalRoomRules.ceiling_feet(state, LocalRoomRules.coord(state["party_positions"][actor().character_id]))
			var descend_button := _add_button(action_row, "Fly down 5 ft", func(): _result(LocalRoomRules.change_flight_altitude(state, actor(), -5)))
			descend_button.disabled = actor_altitude <= actor_floor
		if SourceBenefitRules.has_movement_mode(actor(), "levitate"):
			var rise_button := _add_button(action_row, "Levitate up 5 ft", func(): _result(LocalRoomRules.change_levitation_altitude(state, actor(), 5)))
			rise_button.disabled = actor_altitude + 10 > LocalRoomRules.ceiling_feet(state, LocalRoomRules.coord(state["party_positions"][actor().character_id]))
			var descend_button := _add_button(action_row, "Levitate down 5 ft", func(): _result(LocalRoomRules.change_levitation_altitude(state, actor(), -5)))
			descend_button.disabled = actor_altitude - 5 < actor_floor
	_add_button(action_row, "End Turn", func(): _result(LocalRoomRules.end_local_turn(state, actor())))
	if actor().has_condition("restrained"):
		var has_tentacle_source := false
		var has_entangle_source := false
		for source_id in actor().condition_sources.get("restrained", {}):
			for area in state.get("areas", []):
				if str(area.get("spell_id", "")) == "black_tentacles" and str(area.get("concentration_source_id", "")) == str(source_id):
					has_tentacle_source = true
					break
				if str(area.get("spell_id", "")) == "entangle" and str(area.get("concentration_source_id", "")) == str(source_id):
					has_entangle_source = true
					break
		if has_tentacle_source:
			_add_button(action_row, "Escape (Athletics)", func(): _result(LocalRoomRules.escape_black_tentacles(state, actor())))
		if has_entangle_source:
			_add_button(action_row, "Escape Entangle (Athletics)", func(): _result(LocalRoomRules.escape_entangle(state, actor())))
		if SourceBenefitRules.has_flag(actor(), "escape_nonmagical_restraints") and not CombatAction.nonmagical_restraint_sources(actor()).is_empty():
			_add_button(action_row, "Escape restraint (5 ft)", func(): _result(LocalRoomRules.escape_nonmagical_restraint(actor())))
	var object := LocalRoomRules.get_object(state, _selected(objects))
	object_verbs_start = action_row.get_child_count()
	if not object.is_empty():
		for spell in LocalRoomSpellEffects.known(actor(), "solid_host"):
			if SolidRoomPassage.entry_error(state, actor(), object, spell, grid).is_empty():
				_add_button(action_row, "%s into %s" % [spell.name, object.name], func(): _result(SolidRoomPassage.enter(state, actor(), object, spell, grid)))
		_add_button(action_row, "Inspect", func(): _interact("inspect"))
		if object.get("kind") == "trap" and object.get("trap_state") != "disarmed" and int(object.get("hp", 1)) > 0:
			_add_button(action_row, "Disarm trap", func(): _tool_operation("disarm_trap"))
		if LocalRoomRules.movable_load(object):
			_add_button(action_row, "Move load", func(): _move_load(object))
		if not object.get("tethers", {}).is_empty() and not bool(object.get("fixed", false)):
			_add_button(action_row, "Move tether anchor", func():
				pending_search.clear()
				pending_anchor_move_id = str(object.get("id", ""))
				pending_anchor_move_choice = ContainmentUI.movement_choice(self, object)
				hud.add_log("Choose a room hex for %s." % str(object.get("name", "the anchor"))))
		if str(object.get("kind", "")) == "barrier" and int(object.get("hp", 0)) > 0:
			_add_button(action_row, "Strike barrier", func(): _interact("strike"))
		if CombatObjectRules.can_take_spell_damage(object):
			var spell_ids := actor().known_spells.duplicate()
			for ritual in SpellPermissionRules.ritual_choices(actor()):
				var ritual_id := str(ritual.get("spell_id", ""))
				if not ritual_id.is_empty() and ritual_id not in spell_ids: spell_ids.append(ritual_id)
			for spell_id in spell_ids:
				var object_spell := DataLoader.get_spell(str(spell_id))
				if not LocalRoomSharedSpells.object_spell(object_spell): continue
				if spell_id not in actor().known_spells and not object_spell.get("object_mark", {}).has("message"): continue
				_add_object_spell_control(object, object_spell)
		if bool(object.get("food_or_drink", false)) and not bool(object.get("magical", false)) and not object.get("contamination", []).is_empty() and not LocalRoomSpellEffects.first_known(actor(), "supply_object").is_empty():
			_add_button(action_row, "Purify Food", func():
				_result(LocalRoomRules.purify_food_and_drink(state, str(object["id"]), actor())))
		if str(object.get("kind", "")) == "container" and bool(object.get("food_or_drink", false)) and not LocalRoomSpellEffects.first_known(actor(), "water_object").is_empty():
			_add_button(action_row, "Create Water", func():
				_result(LocalRoomRules.create_or_destroy_water(state, str(object["id"]), "create", actor())))
			if float(object.get("water_gallons", 0.0)) > 0.0:
				_add_button(action_row, "Destroy Water", func():
					_result(LocalRoomRules.create_or_destroy_water(state, str(object["id"]), "destroy", actor())))
		if bool(object.get("food_or_drink", false)) and not bool(object.get("magical", false)):
			if float(object.get("food_servings", 0.0)) > 0.0:
				var daily_food_need := SurvivalRules.food_need_for_character(actor())
				_add_button(action_row, "Eat ¼ day", func(): _result(LocalRoomRules.eat_food(state, str(object["id"]), actor(), daily_food_need * 0.25)))
				_add_button(action_row, "Eat ½ day", func(): _result(LocalRoomRules.eat_food(state, str(object["id"]), actor(), daily_food_need * 0.5)))
				_add_button(action_row, "Eat full day", func(): _result(LocalRoomRules.eat_food(state, str(object["id"]), actor(), daily_food_need)))
			if float(object.get("water_gallons", 0.0)) > 0.0:
				var daily_water_need := SurvivalRules.water_need_for_character(actor())
				_add_button(action_row, "Drink ¼ day", func(): _result(LocalRoomRules.drink_water(state, str(object["id"]), actor(), daily_water_need * 0.25)))
				_add_button(action_row, "Drink ½ day", func(): _result(LocalRoomRules.drink_water(state, str(object["id"]), actor(), daily_water_need * 0.5)))
				_add_button(action_row, "Drink full day", func(): _result(LocalRoomRules.drink_water(state, str(object["id"]), actor(), daily_water_need)))
		if QuantityRules.room_can_interact(object):
			var supply_id := str(object["id"])
			var supply_name := str(object.get("name", "supply"))
			var supply_room := state
			_add_button(action_row, "Fill container", func():
				choose_exact("Fill from %s" % supply_name, QuantityRules.room_fill_options(supply_room, supply_id, actor()), func(o):
					if not is_same(state, supply_room): return LocalRoomRules.failure("That room is no longer open.")
					return QuantityRules.fill_from_room_option(supply_room, _selected(objects), actor(), o), func(): return QuantityRules.fill_from_room(state, _selected(objects), actor(), _selected(items)), true))
			_add_button(action_row, "Pour into", func():
				choose_exact("Pour into %s" % supply_name, QuantityRules.room_pour_options(supply_room, supply_id, actor()), func(o):
					if not is_same(state, supply_room): return LocalRoomRules.failure("That room is no longer open.")
					return QuantityRules.pour_into_room_option(supply_room, _selected(objects), actor(), o), func(): return QuantityRules.pour_into_room(state, _selected(objects), actor(), _selected(items)), true))
		if not SpellCastMarkers.known_marker_spell(actor(), "minor_trick").is_empty():
			if float(object.get("volume_cubic_feet", 1001.0)) <= 1.0:
				_add_button(action_row, "Clean", func():
					_result(LocalRoomRules.prestidigitation(state, str(object["id"]), "clean", actor())))
				_add_button(action_row, "Soil", func():
					_result(LocalRoomRules.prestidigitation(state, str(object["id"]), "soil", actor())))
			_add_button(action_row, "Warm", func():
				_result(LocalRoomRules.prestidigitation(state, str(object["id"]), "warm", actor())))
			_add_button(action_row, "Cool", func():
				_result(LocalRoomRules.prestidigitation(state, str(object["id"]), "cool", actor())))
		if bool(object.get("burning", false)):
			_add_button(action_row, "Extinguish", func(): _interact("extinguish"))
		if str(object.get("kind", "")) == "door":
			for spell in LocalRoomSpellEffects.known(actor(), "wardable_object"):
				_add_object_alarm_control(object, spell)
		if str(object.get("kind", "")) in ["door", "container"]:
			_add_button(action_row, "Close" if object.get("open", false) else "Open", func(): _interact("close" if object.get("open", false) else "open"))
			var magic: Variant = object.get("magical_lock")
			if magic is Dictionary and magic.get("active", true) and not str(magic.get("password", "")).is_empty():
				var password := LineEdit.new()
				password.placeholder_text = "Password"
				password.secret = true
				password.max_length = 80
				action_row.add_child(password)
				_add_button(action_row, "Speak password", func(): _interact("speak_password", password.text))
			if object.get("lockable", false):
				_add_button(action_row, "Unlock" if object.get("locked", false) else "Lock", func(): _interact("unlock" if object.get("locked", false) else "lock"))
			# CXM-32: each button lists the owned tool copies whose task does that operation.
			if CombatObjectRules.is_locked(object) and not bool(object.get("open", false)):
				_add_button(action_row, "Pick lock", func(): _tool_operation("pick_lock"))
				_add_button(action_row, "Pry", func(): _tool_operation("pry"))
			if not bool(object.get("open", false)) and not bool(object.get("stuck", false)) and not bool(object.get("jammed", false)) and not ToolRules.operation_options(actor(), "seal").is_empty():
				_add_button(action_row, "Seal", func(): _tool_operation("seal"))
			if not bool(object.get("open", false)) and (CombatObjectRules.is_locked(object) or bool(object.get("barred", false)) or bool(object.get("stuck", false)) or bool(object.get("jammed", false))):
				_add_button(action_row, "Force open", func(): _interact("force_open"))
			if bool(object.get("barred", false)):
				_add_button(action_row, "Unbar", func(): _interact("unbar"))
			elif bool(object.get("barrable", false)) and not bool(object.get("open", false)):
				_add_button(action_row, "Bar", func(): _interact("bar"))
		if SpellEffects.goodberry_count_for_party(characters) > 0:
			_add_button(action_row, "Eat Goodberry", func(): _result(LocalRoomRules.eat_goodberry(characters, actor())))
		contents = OptionButton.new()
		contents.fit_to_longest_item = false
		contents.clip_text = true
		contents.custom_minimum_size.x = 120
		for record in object["contents"]:
			contents.add_item(InventoryCopies.display_name(record, contents.item_count + 1))
			contents.set_item_metadata(contents.item_count - 1, record["instance_id"])
		action_row.add_child(contents)
		var take_button := _add_button(action_row, "Take", func(): _interact("take", _selected(contents)))
		take_button.disabled = contents.item_count == 0
		if str(object.get("kind", "")) == "container": _add_button(action_row, "Put", func(): _interact("put", _selected(items)))
	var selected_item_id := _selected(items)
	items.clear()
	var selected_item_index := -1
	for record in actor().inventory.backpack_instances():
		items.add_item(InventoryCopies.display_name(record, items.item_count + 1))
		items.set_item_metadata(items.item_count - 1, record["instance_id"])
		if str(record["instance_id"]) == selected_item_id:
			selected_item_index = items.item_count - 1
	if items.item_count > 0:
		items.select(selected_item_index if selected_item_index >= 0 else 0)
	_refresh_item_actions()
	encounter_button.text = "Face hostile Undead" if CreatedCreatureRules.hostile_in_room(state) else "Face the guardian"
	encounter_button.disabled = ContainmentRules.active(state) or bool(state.get("encounter_cleared", false)) and not CreatedCreatureRules.hostile_in_room(state)
	hud.btn_rest.disabled = true
	hud.update_hud()
	if _shell_root is VttShell: _shell_root.active_character = actor()
	grid.queue_redraw()

func _add_member_checks(row: Control, label: String, caster: Character, include_caster := false) -> Dictionary:
	var caption := Label.new()
	caption.text = label
	row.add_child(caption)
	var choices := {}
	for member: Character in characters:
		if member.is_dead() or (member == caster and not include_caster): continue
		var choice := CheckBox.new()
		choice.text = member.character_name
		row.add_child(choice)
		choices[member.character_id] = choice
	return choices


func _checked_ids(choices: Dictionary) -> Array:
	return choices.keys().filter(func(id): return choices[id].button_pressed)


func _add_object_alarm_control(object: Dictionary, spell: Dictionary) -> void:
	var caster := actor()
	var room := state
	var mode := OptionButton.new()
	mode.add_item("Bell alert")
	mode.add_item("Mental alert")
	action_row.add_child(mode)
	var choices := _add_member_checks(action_row, "Permitted creatures", caster, true)
	var start := func(ritual: bool):
		var permitted := _checked_ids(choices)
		var alert := "audible" if mode.selected == 0 else "mental"
		var apply := func(payment: Dictionary):
			if not is_same(room, state) or actor() != caster or not is_same(LocalRoomRules.get_object(state, str(object.id), caster), object):
				return LocalRoomRules.failure("The caster or warded object changed.")
			return LocalRoomRules.start_alarm(room, str(object.id), alert, caster, characters, grid, payment, ritual, permitted)
		if ritual: _choose_timed_ritual(caster, spell, apply)
		else: _choose_timed_payment(caster, spell, apply)
	if not SpellPermissionRules.payment_choices(caster, str(spell.id)).is_empty():
		_add_button(action_row, str(spell.name), func(): start.call(false))
	if not SpellPermissionRules.ritual_permissions(caster, spell).is_empty():
		_add_button(action_row, "Ritual %s" % spell.name, func(): start.call(true))


func _add_object_spell_control(object: Dictionary, spell: Dictionary) -> void:
	var caster := actor()
	var room := state
	var mark: Dictionary = spell.get("object_mark", {})
	var id := str(object.id)
	if mark.has("lock"):
		if ObjectMarkRules.target_error(object, spell) != "": return
		var password := LineEdit.new()
		password.placeholder_text = "Optional password"
		password.secret = true
		password.max_length = 80
		action_row.add_child(password)
		var users := _add_member_checks(action_row, "Allow access", caster)
		_add_button(action_row, str(spell.name), func():
			_result(LocalRoomSharedSpells.cast_object(room, caster, str(spell.id), id, characters, grid, {"_lock_password": password.text.strip_edges(), "_lock_users": _checked_ids(users)})))
	elif mark.has("message"):
		if not ObjectMarkRules.eligible(object): return
		var trigger := OptionButton.new()
		trigger.add_item("See a creature approach")
		trigger.set_item_metadata(0, "approach")
		trigger.add_item("Hear a sound")
		trigger.set_item_metadata(1, "sound")
		action_row.add_child(trigger)
		var repeat := CheckBox.new()
		repeat.text = "Repeat message"
		action_row.add_child(repeat)
		var configure := func(ritual: bool):
			var extras := {"_message_trigger": trigger.get_item_metadata(trigger.selected), "_message_repeat": repeat.button_pressed}
			var line: String = await hud.request_text(str(spell.name), "Enter the message to speak when triggered.", "Implant", int(mark.message.max_words))
			if line.is_empty(): return
			extras["_message_text"] = line
			var apply := func(payment: Dictionary):
				if not is_same(room, state) or actor() != caster or not is_same(LocalRoomRules.get_object(state, id, caster), object):
					return LocalRoomRules.failure("The caster or marked object changed.")
				return LocalRoomSharedSpells.start_message_mark(room, caster, payment, object, grid, extras, ritual)
			if ritual: _choose_timed_ritual(caster, spell, apply)
			else: _choose_timed_payment(caster, spell, apply)
		if not SpellPermissionRules.payment_choices(caster, str(spell.id)).is_empty():
			_add_button(action_row, str(spell.name), func(): configure.call(false))
		if not SpellPermissionRules.ritual_permissions(caster, spell).is_empty():
			_add_button(action_row, "Ritual %s" % spell.name, func(): configure.call(true))
	else:
		if mark.has("release_lock") and ObjectMarkRules.target_error(object, spell) != "": return
		_add_button(action_row, str(spell.name), func():
			_result(LocalRoomSharedSpells.cast_object(room, caster, str(spell.id), id, characters, grid)))


func _move_load(object: Dictionary) -> void:
	var owner := actor()
	var room := state
	var from := LocalRoomRules.coord(object.position)
	var position: Array = room.get("party_positions", {}).get(owner.character_id, [])
	var size := PhysicalFactsRules.get_size(owner)
	if position.is_empty() or SummonArrivalRules.body_distance(from, LocalRoomRules.coord(position), size) != 1:
		_result(LocalRoomRules.failure("Stand next to the load first."))
		return
	var origin := LocalRoomRules.coord(position)
	var tool_id := _selected(items)
	var actions := [{"operation": "push", "tool": "", "label": "Push"}, {"operation": "drag", "tool": "", "label": "Drag"}, {"operation": "lift", "tool": "", "label": "Lift"}]
	if CarryingRules.lift_multiplier(owner, tool_id) > 1:
		actions.append({"operation": "lift", "tool": tool_id, "label": "Hoist"})
	var options := []
	var refusal := "There is no nearby space for that load."
	for action in actions:
		var handling := CarryingRules.handling(owner, object, action.operation, action.tool)
		if not str(handling.error).is_empty():
			refusal = str(handling.error)
			continue
		var directions := ["east", "northeast", "northwest", "west", "southwest", "southeast"]
		for index in directions.size():
			var destination := HexUtils.get_neighbor(from, index)
			var distance := SummonArrivalRules.body_distance(destination, origin, size)
			if distance == 0 or (action.operation != "push" and distance > 1): continue
			if not LocalRoomRules.passable(room, destination): continue
			var error := LocalRoomRules.shift_load_error(room, owner, object, from, destination, action.operation, action.tool, characters)
			if not error.is_empty():
				if error not in ["Another object occupies that space.", "Choose a neighboring space within reach."]: refusal = error
				continue
			options.append({"label": "%s %s" % [action.label, directions[index]], "destination": destination, "operation": action.operation, "tool": action.tool})
	choose_exact("Move %s" % str(object.get("name", "load")), options, func(option):
		if not is_same(state, room): return LocalRoomRules.failure("That room is no longer open.")
		return LocalRoomRules.shift_load(room, owner, object, from, option.destination, option.operation, option.tool, characters),
		func(): return LocalRoomRules.failure(refusal), true)


func _tool_operation(action: String) -> void:
	var options := ToolRules.operation_options(actor(), action)
	var owner := actor()
	var room := state
	var id := _selected(objects)
	choose_exact("%s with which tool?" % action.replace("_", " ").capitalize(), options, func(o):
		if not is_same(state, room): return LocalRoomRules.failure("That room is no longer open.")
		return CombatNoiseRules.room_interact(room, owner, characters, grid, id, action, str(o.instance_id)),
		func(): return CombatNoiseRules.room_interact(room, owner, characters, grid, id, action))

## CXM-32: the selected tool's own Utilize tasks (plain checks and Tinker output).
func _use_tool() -> void:
	var owner := actor()
	var instance_id := _selected(items)
	var record := owner.inventory.get_instance(instance_id)
	var options := []
	for t in ToolRules.hand_tasks(str(record.get("definition_id", ""))):
		options.append({"label": "%s (DC %d)%s" % [t.name, int(t.dc), " — not yet playable" if t.has("blocked") else ""], "task_id": str(t.id)})
	var room := state
	choose_exact("Use %s" % DataLoader.get_item(str(record.get("definition_id", ""))).get("name", "tool"), options, func(o):
		if not is_same(state, room): return LocalRoomRules.failure("That room is no longer open.")
		return ToolRules.use(owner, instance_id, str(o.task_id), LocalRoomSearchRules.check_context(room, owner, grid, characters)),
		func(): return LocalRoomRules.failure("That item has no tool tasks to use here."), true)

func _interact(action: String, instance_id: String = "") -> void:
	if room_strike_pending: return
	var owner := actor()
	var id := _selected(objects)
	var result := CombatNoiseRules.room_interact(state, owner, characters, grid, id, action, instance_id, action == "strike")
	if result.has("room_strike"):
		room_strike_pending = true
		var captured: Dictionary = result.room_strike
		var attack: Dictionary = captured.attack
		while attack.has("whole_damage_request"):
			var request: Dictionary = attack.whole_damage_request
			var answer := await _room_whole_damage_choice(request)
			var stale := CombatNoiseRules.room_strike_error(state, owner, characters, id, captured)
			if answer == "cancel" or not stale.is_empty():
				CombatAction.cancel_whole_damage(attack)
				var stopped := CombatNoiseRules.abort_room_strike(state, owner, characters, grid, captured, stale if not stale.is_empty() else "The room closed before the strike finished.")
				room_strike_pending = false
				if is_instance_valid(panel) and panel.is_inside_tree(): _result(stopped)
				else: GameManager.advance_campaign_time(int(stopped.get("seconds", 0)))
				return
			attack = CombatAction.resume_whole_damage(attack, answer)
		result = CombatNoiseRules.finish_room_strike(state, owner, characters, grid, id, captured, attack)
		room_strike_pending = false
	_result(result)

## Other potion copies in the actor's backpack that can be mixed with this one.
func _mix_partners(instance_id: String) -> Array[String]:
	var partners: Array[String] = []
	if instance_id.is_empty(): return partners
	var inventory := actor().inventory
	inventory.copies.sync(inventory)
	for other_id in inventory.copies.backpack:
		if str(other_id) == instance_id: continue
		var other := DataLoader.get_item(str(inventory.copies.records.get(other_id, {}).get("definition_id", "")))
		if PotionMixingRules.is_mixable_potion(other): partners.append(str(other_id))
	return partners


func _mix_selected_potion() -> void:
	var first := _selected(items)
	var partners := _mix_partners(first)
	if partners.is_empty():
		_result({"success": false, "message": "You need a second potion to mix with this one."})
		return
	var second := partners[0]
	if partners.size() > 1 and not GameManager.test_mode:
		var menu := PopupMenu.new()
		menu.title = "Mix with which potion?"
		for index in partners.size():
			var record := actor().inventory.get_instance(partners[index])
			menu.add_item(str(DataLoader.get_item(str(record.get("definition_id", ""))).get("name", "Potion")), index)
		panel.add_child(menu)
		var choice := {"done": false, "index": -1}
		menu.id_pressed.connect(func(index): choice.index = index; choice.done = true)
		menu.popup_hide.connect(func(): choice.done = true)
		ModalSurface.show_title(menu)
		menu.popup_centered(Vector2i(360, 200))
		while not choice.done and is_instance_valid(menu) and is_instance_valid(panel) and panel.is_inside_tree():
			await panel.get_tree().process_frame
		if is_instance_valid(menu): menu.queue_free()
		if int(choice.index) < 0 or not is_instance_valid(panel) or not panel.is_inside_tree(): return
		second = partners[int(choice.index)]
	var mixer := actor()
	var here := LocalRoomRules.coord(state.get("party_positions", {}).get(mixer.character_id, [0, 0]))
	var nearby: Array = []
	for other in characters:
		if other == null or other == mixer or not other.is_alive: continue
		var at := LocalRoomRules.coord(state.get("party_positions", {}).get(other.character_id, [9999, 9999]))
		if maxi(absi(at.x - here.x), absi(at.y - here.y)) <= 1: nearby.append(other)
	_result(PotionMixingRules.drink_mixture(mixer, first, second, nearby))


func _room_whole_damage_choice(request: Dictionary) -> String:
	if GameManager.test_mode: return "decline" if request.phase == "offer" else "first"
	var menu := PopupMenu.new()
	menu.title = "%s: roll weapon damage twice?" % str(request.name) if request.phase == "offer" else "%s: choose a complete weapon roll" % str(request.name)
	if request.phase == "offer":
		menu.add_item("Use", 0)
		menu.add_item("Save for later", 1)
	else:
		menu.add_item("First: %s (%s)" % [request.totals[0], CombatAction.whole_damage_roll_label(request.rolls[0])], 0)
		menu.add_item("Second: %s (%s)" % [request.totals[1], CombatAction.whole_damage_roll_label(request.rolls[1])], 1)
	panel.add_child(menu)
	var decision := {"done": false, "index": -1}
	menu.id_pressed.connect(func(index): decision.index = index; decision.done = true)
	menu.popup_hide.connect(func(): decision.done = true)
	ModalSurface.show_title(menu)
	menu.popup_centered(Vector2i(480, 180))
	while not decision.done and is_instance_valid(menu) and is_instance_valid(panel) and panel.is_inside_tree():
		await panel.get_tree().process_frame
	var detached := not is_instance_valid(panel) or not panel.is_inside_tree()
	if is_instance_valid(menu): menu.queue_free()
	if detached: return "cancel"
	return ("use" if decision.index == 0 else "decline") if request.phase == "offer" else ("second" if decision.index == 1 else "first")


func _study() -> void:
	if study_button.disabled: return
	pending_search.clear()
	pending_teleport_spell = ""
	pending_remote_sensor.clear()
	pending_water_area_mode = ""
	pending_anchor_move_id = ""
	pending_anchor_move_choice = {}
	pending_room_creation.clear()
	var topic_id := _selected(study_topics)
	if topic_id.begins_with("recollection:"):
		_result(StudyRules.room_recollection(state, actor(), topic_id.trim_prefix("recollection:"), grid, characters))
	else:
		_result(StudyRules.room_study(state, actor(), _selected(objects), topic_id, grid, characters))


func _begin_search() -> void:
	if not pending_search.is_empty():
		pending_search.clear()
		refresh()
		return
	if search_button.disabled: return
	pending_teleport_spell = ""
	pending_remote_sensor.clear()
	pending_water_area_mode = ""
	pending_anchor_move_id = ""
	pending_anchor_move_choice = {}
	pending_room_creation.clear()
	refresh()
	var sense := str(search_sense.get_item_metadata(search_sense.selected))
	var clue_sources: Array = []
	var source_field := "medical_search" if sense == "medicine" else "tracks_search"
	if sense in ["medicine", "survival"]:
		for object in state.get("objects", []):
			if object.has(source_field):
				var snapshot: Dictionary = {"id":str(object.id), "position":object.position.duplicate()}
				snapshot[source_field] = object[source_field].duplicate(true)
				clue_sources.append(snapshot)
	pending_search = {"actor":actor(), "room":state, "sense":sense, "clue_sources":clue_sources}
	var origin := LocalRoomRules.coord(state.party_positions[actor().character_id])
	var highlights := {}
	for position in grid.tiles:
		if HexUtils.get_distance(origin, position) * 5 <= LocalRoomSearchRules.RANGE_FEET: highlights[position] = HexHighlight.HIGHLIGHT_COLORS[HexHighlight.HighlightType.SPELL]
	grid.set_highlights(highlights)
	hud.add_log("Search: choose a room space within 60 feet, or click Search again to cancel.")

func _refresh_timed_cast() -> bool:
	var timer := RoomTimedCast.pending
	if timer.is_empty() or timer.caster != actor(): return false
	for button in panel.find_children("*", "Button", true, false):
		if button is OptionButton or button.disabled or button.get_parent() == panel.get_child(0) or button.text == "Room map": continue
		button.disabled = true
		button.set_meta("timed_cast_disabled", true)
	_add_button(action_row, "Finish %s (%d seconds left)" % [timer.spell.name, maxi(0, int(timer.end) - GameManager.campaign_elapsed_seconds)], func():
		if not is_same(timer, RoomTimedCast.pending): return
		_result({"success": true, "seconds": maxi(0, int(timer.end) - GameManager.campaign_elapsed_seconds)}))
	_add_button(action_row, "Cancel %s" % timer.spell.name, func():
		if not is_same(timer, RoomTimedCast.pending): return
		RoomTimedCast.cancel("canceled")
		_result({}))
	grid.queue_redraw()
	return true


func _choose_timed_ritual(caster: Character, spell: Dictionary, apply: Callable) -> void:
	var permissions := SpellPermissionRules.ritual_permissions(caster, spell)
	var ritual_only := permissions.filter(func(permission): return bool(permission.ritual_only))
	if ritual_only.size() == 1: permissions = ritual_only
	var options := []
	for permission in permissions:
		options.append({"label": str(permission.source_id), "permission_id": str(permission.id)})
	choose_exact("Ritual source for %s" % spell.name, options, func(option):
		var selected := spell.duplicate(true)
		selected["_room_ritual_permission"] = option.permission_id
		return apply.call(selected),
		func(): return LocalRoomRules.failure("No ritual source is available."))


func _add_identify_picker(spell: Dictionary) -> void:
	var caster := actor()
	var row := VBoxContainer.new()
	action_row.add_child(row)
	var targets := OptionButton.new()
	targets.name = "IdentifyTargets"
	row.add_child(targets)
	for member: Character in characters:
		if member.is_dead(): continue
		targets.add_item(member.character_name)
		targets.set_item_metadata(targets.item_count - 1, member)
	for record in caster.inventory.owned_instances():
		var item := DataLoader.get_item(str(record.definition_id))
		targets.add_item(str(item.get("name", record.definition_id)))
		targets.set_item_metadata(targets.item_count - 1, str(record.instance_id))
	if not SpellPermissionRules.payment_choices(caster, str(spell.id)).is_empty():
		_add_button(row, "Start %s" % spell.name, func():
			if targets.selected < 0: return
			var target: Variant = targets.get_item_metadata(targets.selected)
			_choose_timed_payment(caster, spell, func(payment):
				return LocalRoomSpellEffects.start_identification(state, caster, payment, target, grid, false)))
	if not SpellPermissionRules.ritual_permissions(caster, spell).is_empty():
		_add_button(row, "Start %s ritual" % spell.name, func():
			if targets.selected < 0: return
			var target: Variant = targets.get_item_metadata(targets.selected)
			_choose_timed_ritual(caster, spell, func(ritual_spell):
				return LocalRoomSpellEffects.start_identification(state, caster, ritual_spell, target, grid, true)))


func _add_rest_benefit_picker(spell: Dictionary) -> void:
	var caster := actor()
	var row := VBoxContainer.new()
	action_row.add_child(row)
	var choices: Dictionary = {}
	for member: Character in characters:
		var choice := CheckBox.new()
		choice.text = member.character_name
		var error := LocalRoomSpellEffects.rest_target_error(spell, member)
		choice.disabled = not error.is_empty()
		choice.tooltip_text = error
		row.add_child(choice)
		choices[member] = choice
	_add_button(row, "Start %s" % spell.name, func():
		var selected := []
		for member in choices:
			if choices[member].button_pressed and not choices[member].disabled: selected.append(member)
		_choose_timed_payment(caster, spell, func(payment):
			return LocalRoomSpellEffects.start_timed(state, caster, payment, selected, grid)))


func _look_through_remote_sensor() -> void:
	var sensor := BorrowedSenses.fixed_viewpoint(actor(), grid)
	if sensor.is_empty() or sensor.record.remote_sensor.sense != "see": return
	var visible := {}
	for coord in grid.tiles:
		if CombatPerception._can_see(sensor.actor, null, sensor.position, coord, grid):
			visible[coord] = HexHighlight.HIGHLIGHT_COLORS[HexHighlight.HighlightType.SPELL]
	grid.set_highlights(visible)
	var subjects: Array[String] = []
	for entry in grid.entities:
		var subject = entry.get("character", entry.get("monster", entry.get("world_object")))
		if entry.has("world_object") and not LocalRoomSearchRules.known(entry.world_object, actor()): continue
		if subject == null or BorrowedSenses.plane(subject, grid) != BorrowedSenses.plane(actor(), grid): continue
		if not visible.has(entry.hex_position) or not CombatPerception._can_see(sensor.actor, subject, sensor.position, entry.hex_position, grid): continue
		var seen_name: String = subject.character_name if subject is Character else str(subject.get("name", ""))
		if not seen_name.is_empty(): subjects.append(seen_name)
	hud.add_log("Through the sensor you see %s." % (", ".join(subjects) if not subjects.is_empty() else "no creatures or objects"))


func _choose_timed_payment(caster: Character, spell: Dictionary, apply: Callable) -> void:
	var options := []
	for payment in SpellPermissionRules.payment_choices(caster, str(spell.id)):
		var kind := str(payment.get("_spell_payment_kind", ""))
		var label := "%s level %d slot" % [str(payment.get("_spell_slot_pool_id", "")).capitalize(), int(payment.get("_selected_spell_slot_level", 0))] if kind == "slot" else kind.replace("_", " ").capitalize()
		var source: Array = payment.get("_source_permissions", [])
		var source_label := str(source[0].get("label", "")) if not source.is_empty() and source[0] is Dictionary else ""
		options.append({"label": label + (" · " + source_label if not source_label.is_empty() else ""), "payment": payment})
	choose_exact("Cast %s using" % spell.name, options, func(option): return apply.call(option.payment),
		func(): return LocalRoomRules.failure("No casting payment is available."))


func _refresh_shared_spells() -> void:
	var selected_serial := containment_serial
	var selected_caster := actor()
	var selected_room := state
	var selected_relations: Array = state.get("containment_occupants", []).duplicate()
	var selected_containers: Array = selected_relations.map(func(r): return ContainmentRules.entity(state, characters, r.container_kind, r.container_id))
	var target_bodies := {}
	var spells := OptionButton.new()
	spells.name = "RoomSharedSpells"
	for spell_id in actor().known_spells:
		var spell := DataLoader.get_spell(str(spell_id))
		var mark: Dictionary = spell.get("object_mark", {})
		if mark.has("lock") or mark.has("release_lock") or mark.has("message"): continue
		if not LocalRoomSharedSpells.party_spell(spell) and not LocalRoomSharedSpells.object_spell(spell): continue
		spells.add_item(str(spell["name"]))
		spells.set_item_metadata(spells.item_count - 1, str(spell_id))
	if spells.item_count == 0:
		spells.free()
		return
	var row := VBoxContainer.new()
	var label := Label.new()
	label.text = "Spells"
	row.add_child(label)
	row.add_child(spells)
	var targets := OptionButton.new()
	targets.name = "RoomSharedSpellTargets"
	row.add_child(targets)
	var refresh_targets := func():
		targets.clear()
		target_bodies.clear()
		var spell := DataLoader.get_spell(str(spells.get_item_metadata(spells.selected)))
		if LocalRoomSharedSpells.party_spell(spell):
			for character: Character in characters:
				if character.is_dead() or (spell.get("target", "single") == "self" and character != actor()): continue
				if not ContainmentRules.target_error(actor(), character, spell, state, characters).is_empty(): continue
				targets.add_item(character.character_name)
				targets.set_item_metadata(targets.item_count - 1, "party:" + character.character_id)
				target_bodies["party:" + character.character_id] = character
		if LocalRoomSharedSpells.object_spell(spell):
			for object in state["objects"]:
				if not LocalRoomSearchRules.known(object, actor()): continue
				if not CombatObjectRules.can_take_spell_damage(object, true) or not ContainmentRules.target_error(actor(), object, spell, state, characters).is_empty(): continue
				targets.add_item(str(object["name"]))
				targets.set_item_metadata(targets.item_count - 1, "object:" + str(object["id"]))
				target_bodies["object:" + str(object["id"])] = object
	spells.item_selected.connect(func(_index): refresh_targets.call())
	refresh_targets.call()
	_add_button(row, "Cast", func():
		if not pending_save_exit.is_empty(): return
		if targets.selected < 0: return
		if selected_serial != containment_serial or actor() != selected_caster or not is_same(state, selected_room): return
		var current_relations: Array = state.get("containment_occupants", [])
		var relations_current := current_relations.size() == selected_relations.size()
		for i in mini(current_relations.size(), selected_relations.size()):
			var r: Dictionary = selected_relations[i]
			if not is_same(current_relations[i], r) or not is_same(ContainmentRules.entity(state, characters, r.container_kind, r.container_id), selected_containers[i]): relations_current = false
		var selected_id := str(targets.get_item_metadata(targets.selected))
		var selected_kind := "character" if selected_id.begins_with("party:") else "object"
		if not relations_current or not is_same(target_bodies.get(selected_id), ContainmentRules.entity(state, characters, selected_kind, selected_id.substr(selected_id.find(":") + 1))):
			_result(LocalRoomRules.failure("That exact spell target or containment source changed. Choose again."))
			return
		var spell_id := str(spells.get_item_metadata(spells.selected))
		var selected_spell := DataLoader.get_spell(spell_id)
		if not CreatedActorRules._effect(selected_spell).is_empty():
			LocalRoomCreated.begin_creation(self, spell_id)
			return
		var target_id := str(targets.get_item_metadata(targets.selected))
		if target_id.begins_with("object:"):
			_result(LocalRoomSharedSpells.cast_object(state, actor(), spell_id, target_id.trim_prefix("object:"), characters, grid))
		else:
			for character: Character in characters:
				if character.character_id == target_id.trim_prefix("party:"):
					if selected_spell.has("save_exit_placement"):
						_result(await LocalRoomSharedSpells.cast_with_save_exit(state, actor(), spell_id, character, characters, grid, Callable(self, "choose_save_exit")))
					else:
						_result(LocalRoomSharedSpells.cast(state, actor(), spell_id, character, characters, grid))
					break)
	action_row.add_child(row)


func _result(result: Dictionary) -> void:
	last_action_result = result
	var spoken_messages := LocalRoomRules.spoken_messages.duplicate()
	LocalRoomRules.spoken_messages.clear()
	spoken_messages.append_array(result.get("spoken_messages", []))
	for alert in result.get("ward_alerts", []):
		if not alert.heard_by.is_empty(): hud.add_log(str(alert.message))
		spoken_messages.append_array(alert.get("spoken_messages", []))
	for spoken in spoken_messages:
		hud.add_log("[color=cyan]A mouth appears and says: \"%s\"[/color]" % spoken)
	for trap in result.get("trap_outcomes", []): hud.add_log(str(trap.message))
	var acting_body: Character = result.get("acting_body", actor())
	for outcome in result.get("spatial_outcomes", []) + result.get("end_turn_outcomes", []).filter(func(value): return value.get("hazard_kind", "") == "trigger_damage"):
		if outcome.has("saved"): hud.add_log(GroundHazardRules.save_message(acting_body, outcome))
		if int(outcome.resolved) > 0: hud.add_log("%s takes %d %s damage (%s)." % [acting_body.character_name, int(outcome.get("resolved", outcome.damage)), str(outcome.damage_type), str(outcome.trigger_event)])
	for outcome in result.get("heat_outcomes", []):
		hud.add_log("%s takes %d Fire damage from the hot surface (%s)." % [acting_body.character_name, int(outcome.get("damage", 0)), str(outcome.get("damage_formula", ""))])
	for outcome in result.get("spike_growth_outcomes", []):
		hud.add_log("%s takes %d Piercing damage from Spike Growth (%s)." % [acting_body.character_name, int(outcome.get("damage", 0)), str(outcome.get("damage_formula", "2d4"))])
	for outcome in result.get("end_turn_outcomes", []):
		if str(outcome.get("spell_id", "")) == "surface_heat":
			hud.add_log("%s takes %d Fire damage from the hot surface (%s)." % [acting_body.character_name, int(outcome.get("damage", 0)), str(outcome.get("damage_formula", ""))])
		elif str(outcome.get("spell_id", "")) == "wall_of_fire":
			hud.add_log("%s takes %d Fire damage from Wall of Fire (%s)." % [acting_body.character_name, int(outcome.get("damage", 0)), str(outcome.get("damage_formula", "5d8"))])
		elif str(outcome.get("spell_id", "")) == "cloud_of_daggers":
			hud.add_log("%s takes %d Slashing damage from Cloud of Daggers (%s)." % [acting_body.character_name, int(outcome.get("damage", 0)), str(outcome.get("damage_formula", "4d4"))])
		elif str(outcome.get("spell_id", "")) == "grease":
			var grease_turn_text := "succeeds" if bool(outcome.get("saved", false)) else "fails and falls Prone"
			hud.add_log("%s %s the Grease end-of-turn Dexterity save (%d vs DC %d)." % [acting_body.character_name, grease_turn_text, int(outcome.get("save_total", 0)), int(outcome.get("save_dc", 0))])
		elif str(outcome.get("spell_id", "")) == "sleet_storm":
			var storm_turn_text := "succeeds" if bool(outcome.get("saved", false)) else "fails and falls Prone"
			hud.add_log("%s %s the Sleet Storm end-of-turn Dexterity save (%d vs DC %d)." % [acting_body.character_name, storm_turn_text, int(outcome.get("save_total", 0)), int(outcome.get("save_dc", 0))])
		elif str(outcome.get("spell_id", "")) == "moonbeam":
			var moonbeam_turn_text := "succeeds" if bool(outcome.get("saved", false)) else "fails"
			hud.add_log("%s %s the Moonbeam Constitution save (%d vs DC %d) and takes %d Radiant damage (%s)." % [acting_body.character_name, moonbeam_turn_text, int(outcome.get("save_total", 0)), int(outcome.get("save_dc", 0)), int(outcome.get("damage", 0)), str(outcome.get("damage_formula", "2d10"))])
		elif str(outcome.get("spell_id", "")) == "black_tentacles":
			var turn_save_text := "succeeds" if bool(outcome.get("saved", false)) else "fails, takes %d Bludgeoning damage, and is Restrained" % int(outcome.get("damage", 0))
			hud.add_log("%s %s the Black Tentacles end-of-turn Strength save (%d vs DC %d)." % [acting_body.character_name, turn_save_text, int(outcome.get("save_total", 0)), int(outcome.get("save_dc", 0))])
	for outcome in LocalRoomRules.resolve_area_entries(result.get("entered_areas", []), acting_body):
		if str(outcome.get("spell_id", "")) == "wall_of_fire":
			hud.add_log("%s takes %d Fire damage from Wall of Fire (%s)." % [acting_body.character_name, int(outcome.get("damage", 0)), str(outcome.get("damage_formula", "5d8"))])
		elif str(outcome.get("spell_id", "")) == "cloud_of_daggers":
			hud.add_log("%s takes %d Slashing damage from Cloud of Daggers (%s)." % [acting_body.character_name, int(outcome.get("damage", 0)), str(outcome.get("damage_formula", "4d4"))])
		elif str(outcome.get("spell_id", "")) == "grease":
			var grease_text := "succeeds" if bool(outcome.get("saved", false)) else "fails and falls Prone"
			hud.add_log("%s %s the Grease Dexterity save (%d vs DC %d)." % [acting_body.character_name, grease_text, int(outcome.get("save_total", 0)), int(outcome.get("save_dc", 0))])
		elif str(outcome.get("spell_id", "")) == "sleet_storm":
			var storm_text := "succeeds" if bool(outcome.get("saved", false)) else "fails and falls Prone"
			hud.add_log("%s %s the Sleet Storm Dexterity save (%d vs DC %d)." % [acting_body.character_name, storm_text, int(outcome.get("save_total", 0)), int(outcome.get("save_dc", 0))])
		elif str(outcome.get("spell_id", "")) == "moonbeam":
			var moonbeam_text := "succeeds" if bool(outcome.get("saved", false)) else "fails"
			var reverted_text := "; reverts from Wild Shape and cannot shape-shift until leaving" if bool(outcome.get("shape_reverted", false)) else ""
			hud.add_log("%s %s the Moonbeam Constitution save (%d vs DC %d), takes %d Radiant damage (%s)%s." % [acting_body.character_name, moonbeam_text, int(outcome.get("save_total", 0)), int(outcome.get("save_dc", 0)), int(outcome.get("damage", 0)), str(outcome.get("damage_formula", "2d10")), reverted_text])
		elif str(outcome.get("spell_id", "")) == "black_tentacles":
			var tentacle_text := "succeeds" if bool(outcome.get("saved", false)) else "fails, takes %d Bludgeoning damage, and is Restrained" % int(outcome.get("damage", 0))
			hud.add_log("%s %s the Black Tentacles Strength save (%d vs DC %d)." % [acting_body.character_name, tentacle_text, int(outcome.get("save_total", 0)), int(outcome.get("save_dc", 0))])
	var recovered: Array = []
	for notification in GameManager.advance_campaign_time(int(result.get("seconds", 0))):
		if notification.has("message"): hud.add_log(str(notification.message))
		recovered.append_array(notification.get("rest_benefit_recipients", []))
	if result.get("breath_turn_end", false) and BreathRules.end_turn(acting_body, BreathRules.room_medium(state, acting_body)):
		hud.add_log("%s gains 1 Exhaustion from suffocation." % acting_body.character_name)
	for fire_message in LocalRoomRules.advance_burning_objects(state, int(GameManager.campaign_elapsed_seconds)):
		hud.add_log(fire_message)
	for message in SolidRoomPassage.reconcile(state, characters): hud.add_log(message)
	for fall_message in LocalRoomRules.reconcile_flight_altitudes(state, characters):
		hud.add_log(fall_message)
	hud.add_log(str(result.get("message", "")))
	flush.call()
	refresh()
	if not recovered.is_empty(): RestRules.begin_hit_dice_spending(recovered, hud)

func _refresh_source_end_children() -> void:
	if aftermath_row == null: return
	for widget in aftermath_row.get_children():
		aftermath_row.remove_child(widget)
		widget.queue_free()
	var requests := LocatedSourceEndRules.observe(state, characters)
	for request in requests:
		var invocation := str(request.invocation)
		var child_id := str(request.child_id)
		_add_button(aftermath_row, "Continue: " + child_id, func():
			var result := LocatedSourceEndRules.answer(state, invocation, child_id, true, characters)
			_result({"success": result.get("success", false), "message": "Source-end child: " + child_id}))
		_add_button(aftermath_row, "Cancel: " + child_id, func():
			var result := LocatedSourceEndRules.answer(state, invocation, child_id, false, characters)
			_result({"success": result.get("success", false), "message": "Source-end child canceled: " + child_id}))
	aftermath_row.visible = not requests.is_empty()

func stop() -> void:
	if not RoomTimedCast.pending.is_empty() and is_same(state, RoomTimedCast.pending.room):
		RoomTimedCast.cancel("the party left the room")
		for notice in RoomTimedCast.take_notices(): hud.add_log(str(notice.message))
	pending_search.clear()
	CheckHelpRules.clear_room(characters)
	for character: Character in characters:
		if character.condition_consequence_handler == _on_condition_consequence:
			character.condition_consequence_handler = Callable()
	containment_serial += 1
	exact_choice_serial += 1
	save_exit_serial += 1
	_finish_save_exit_choice("")
	item_lifecycle_serial += 1
	if is_instance_valid(_shell_root) and _shell_root.resized.is_connected(_update_panel_height):
		_shell_root.resized.disconnect(_update_panel_height)
	if is_instance_valid(_shell_root) and _shell_root is VttShell:
		_shell_root.pack = null
		_shell_root.pick_actor = Callable()
		_shell_root.help_text = ""
	if is_instance_valid(pack_strip):
		pack_strip.get_parent().remove_child(pack_strip)
		pack_strip.queue_free()
	pack_strip = null
	VerbList.close_live()
	_shell_root = null
	if is_instance_valid(hud) and hud.child_entered_tree.is_connected(_on_hud_child_entered_tree):
		hud.child_entered_tree.disconnect(_on_hud_child_entered_tree)
	hud.btn_rest.disabled = false
	hud.btn_sheet.disabled = false
	if is_instance_valid(panel_scroll) and is_instance_valid(panel):
		panel.get_child(0).reparent(_dock_margin if is_instance_valid(_dock_margin) else panel_scroll.get_parent())
		panel_scroll.get_parent().remove_child(panel_scroll)
		panel_scroll.queue_free()
	elif is_instance_valid(panel):
		panel.get_child(0).reparent(panel.get_parent())
		panel.get_parent().remove_child(panel)
		panel.queue_free()
	panel_scroll = null
	if is_instance_valid(_room_stack):
		_room_stack.get_parent().remove_child(_room_stack)
		_room_stack.queue_free()
	_room_stack = null
	room_dock = null


func _update_panel_height() -> void:
	if panel_scroll == null or not is_instance_valid(panel_scroll):
		return
	var available_height := _shell_root.size.y if is_instance_valid(_shell_root) and _shell_root.size.y > 0.0 else 720.0
	panel_scroll.custom_minimum_size.y = clampf(floorf(available_height * 0.27), 160.0, 300.0)


func _on_hud_child_entered_tree(node: Node) -> void:
	if node == null or (not str(node.name).begins_with("HitDiceRecoveryModalOverlay") and not node.has_meta("spend_buttons")):
		return
	var spend_buttons: Variant = node.get_meta("spend_buttons", {})
	if spend_buttons is Dictionary:
		for button in spend_buttons.values():
			if button is BaseButton and not button.pressed.is_connected(_on_hit_die_spent):
				button.pressed.connect(_on_hit_die_spent)


func _on_hit_die_spent() -> void:
	if not is_instance_valid(panel) or not is_instance_valid(hud):
		return
	if flush.is_valid():
		flush.call()
	refresh()


func _on_condition_consequence(character: Character, consequence: String) -> void:
	if consequence == "incapacitated" and not RoomTimedCast.pending.is_empty() and RoomTimedCast.pending.caster == character:
		RoomTimedCast.cancel("the caster was incapacitated")
	if consequence == "incapacitated" and not character.concentrating_on.is_empty():
		SpellEffects.end_concentration(character, characters)
	if consequence != "unconscious": return
	var position: Variant = state.get("party_positions", {}).get(character.character_id)
	if not position is Array: return
	for slot in [Inventory.Slot.WEAPON, Inventory.Slot.SHIELD, Inventory.Slot.OFFHAND]:
		if character.inventory.equipped_instance_id(slot).is_empty(): continue
		if state.objects.size() >= 200:
			hud.add_log("There is no room for another dropped item here.")
			return
		var copy := character.inventory.drop_equipped_instance(slot)
		if copy.is_empty(): continue
		var object := LocalRoomRules.placed_item(state, copy, LocalRoomRules.coord(position))
		var old := LocalRoomRules.get_object(state, str(object.id))
		if old.is_empty(): state.objects.append(object)
		else:
			old.clear(); old.merge(object)

func _add_button(row: Container, label: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = label
	button.pressed.connect(callback)
	row.add_child(button)
	return button

class_name RestRules
extends RefCounted

const SHORT_REST_SECONDS := 3600
const LONG_REST_SECONDS := 28800
const SUPPORTED_REST_TYPES := ["short_rest", "long_rest"]
const SUPPORTED_TRIGGERS := ["short_rest_completed", "long_rest_completed", "spell_cast_completed"]
const SUPPORTED_BUDGET_FORMULAS := ["half_class_level_ceil", "half_class_level_floor", "class_level", "flat"]

static var _active_rest_choice_modal: Control = null
static var _active_recovery_modal: Control = null
static var _active_hit_dice_modal: Control = null
static var _hit_dice_queue: Array[Character] = []
static var _hit_dice_actor_index: int = 0
static var _hit_dice_epoch: int = 0
static var _active_recovery_window: Dictionary = {}
static var _pending_recovery_queue: Array[Dictionary] = []
static var _pending_recovery_results: Array[Dictionary] = []
static var _pending_recovery_host: Node = null
static var _pending_recovery_finished: Callable = Callable()
static var _pending_rest_event: Dictionary = {}
static var _pending_pool_recoveries: Array[Dictionary] = []
static var _window_epoch: int = 0
static var _next_event_serial: int = 0


static func is_rest_window_open() -> bool:
	if _active_rest_choice_modal != null and is_instance_valid(_active_rest_choice_modal):
		return true
	if _active_recovery_modal != null and is_instance_valid(_active_recovery_modal):
		return true
	if _active_hit_dice_modal != null and is_instance_valid(_active_hit_dice_modal):
		return true
	if not _active_recovery_window.is_empty() and not bool(_active_recovery_window.get("settled", true)):
		return true
	return false


static func get_active_rest_choice_modal() -> Control:
	if _active_rest_choice_modal != null and is_instance_valid(_active_rest_choice_modal):
		return _active_rest_choice_modal
	return null


static func get_active_recovery_modal() -> Control:
	if _active_recovery_modal != null and is_instance_valid(_active_recovery_modal):
		return _active_recovery_modal
	return null


static func get_active_recovery_window() -> Dictionary:
	if _active_recovery_window.is_empty():
		return {}
	return _active_recovery_window.duplicate(true)


static func reset_windows() -> void:
	if _active_rest_choice_modal != null and is_instance_valid(_active_rest_choice_modal):
		_active_rest_choice_modal.queue_free()
	_active_rest_choice_modal = null
	if _active_recovery_modal != null and is_instance_valid(_active_recovery_modal):
		_active_recovery_modal.queue_free()
	_active_recovery_modal = null
	if _active_hit_dice_modal != null and is_instance_valid(_active_hit_dice_modal):
		_active_hit_dice_modal.queue_free()
	_active_hit_dice_modal = null
	_hit_dice_queue.clear()
	_hit_dice_actor_index = 0
	_hit_dice_epoch += 1
	_active_recovery_window.clear()
	_pending_recovery_queue.clear()
	_pending_recovery_results.clear()
	_pending_recovery_host = null
	_pending_recovery_finished = Callable()
	_pending_rest_event.clear()
	_pending_pool_recoveries.clear()


static func eligible_participants(candidates: Array) -> Array[Character]:
	var result: Array[Character] = []
	for entry in candidates:
		if not (entry is Character):
			continue
		var c: Character = entry
		if c.is_dead() or c.current_hp <= 0:
			continue
		if c.class_id in ["familiar", "steed"]:
			continue
		if c not in result:
			result.append(c)
	return result


static func can_complete_rest(rest_type: String, participants: Array, context: Dictionary = {}) -> Dictionary:
	if rest_type not in SUPPORTED_REST_TYPES:
		return {"allowed": false, "reason": "unsupported_rest_type", "message": "Unsupported rest type."}
	if GameManager != null and GameManager.current_state == GameManager.GameState.COMBAT and not bool(context.get("allow_in_test", false)):
		return {"allowed": false, "reason": "combat_active", "message": "Cannot rest during active combat."}
	if context.get("local_view", null) != null:
		return {"allowed": false, "reason": "dungeon_local_room_active", "message": "Return to the entrance before resting."}
	if bool(context.get("companion_roster_open", false)):
		return {"allowed": false, "reason": "companion_roster_open", "message": "Close the companion roster before resting."}
	if is_rest_window_open() and not bool(context.get("ignore_open_window", false)):
		return {"allowed": false, "reason": "rest_window_open", "message": "A rest decision is already in progress."}
	var living := eligible_participants(participants)
	if living.is_empty():
		return {"allowed": false, "reason": "no_living_participants", "message": "No conscious party members can take a rest."}
	return {"allowed": true, "reason": "", "participants": living}


static func open_rest_choice_dialog(host_parent: Node, on_selected: Callable, context: Dictionary = {}) -> Dictionary:
	if host_parent == null or not is_instance_valid(host_parent):
		return {"opened": false, "reason": "invalid_host"}
	if bool(context.get("companion_roster_open", false)):
		return {"opened": false, "reason": "companion_roster_open"}
	if context.get("local_view", null) != null:
		return {"opened": false, "reason": "dungeon_local_room_active"}
	if is_rest_window_open():
		return {"opened": false, "reason": "rest_window_open"}

	var overlay := ColorRect.new()
	overlay.name = "RestChoiceModalOverlay"
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.color = Color(0, 0, 0, 0)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(center)

	var panel := PanelContainer.new()
	panel.name = "RestChoicePanel"
	panel.custom_minimum_size = Vector2(420, 220)
	center.add_child(panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 20)
	margin.add_theme_constant_override("margin_right", 20)
	margin.add_theme_constant_override("margin_top", 18)
	margin.add_theme_constant_override("margin_bottom", 18)
	panel.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	margin.add_child(vbox)

	# UI direction step 5: two choices on a paper sheet, no rules paragraph.
	vbox.add_child(PaperTheme.title("Make camp"))

	var btn_short := Button.new()
	btn_short.name = "BtnShortRest"
	btn_short.text = "Short rest · 1 hour\nSpend Hit Dice; short-rest features come back"
	vbox.add_child(btn_short)

	var btn_long := Button.new()
	btn_long.name = "BtnLongRest"
	btn_long.text = "Long rest · 8 hours\nFull HP, spell slots and features"
	vbox.add_child(btn_long)
	for choice in [btn_short, btn_long]:
		choice.alignment = HORIZONTAL_ALIGNMENT_LEFT
		choice.custom_minimum_size = Vector2(380, 66)

	var btn_cancel := Button.new()
	btn_cancel.name = "BtnCancelRest"
	btn_cancel.text = "Not now · Esc"
	btn_cancel.size_flags_horizontal = Control.SIZE_SHRINK_END
	vbox.add_child(btn_cancel)

	overlay.set_meta("btn_short_rest", btn_short)
	overlay.set_meta("btn_long_rest", btn_long)
	overlay.set_meta("btn_cancel", btn_cancel)

	_active_rest_choice_modal = overlay
	host_parent.add_child(overlay)

	var settle_choice := func(choice: String) -> void:
		if _active_rest_choice_modal == overlay:
			_active_rest_choice_modal = null
		if is_instance_valid(overlay):
			overlay.queue_free()
		if on_selected.is_valid():
			on_selected.call(choice)

	btn_short.pressed.connect(func(): settle_choice.call("short_rest"))
	btn_long.pressed.connect(func(): settle_choice.call("long_rest"))
	btn_cancel.pressed.connect(func(): settle_choice.call(""))
	ModalSurface.install(center, func(): settle_choice.call(""))

	return {"opened": true, "modal": overlay}


static func is_hit_dice_window_open() -> bool:
	return not _hit_dice_queue.is_empty()


static func begin_hit_dice_spending(participants: Array, host_parent: Node) -> void:
	if host_parent == null or not is_instance_valid(host_parent):
		return
	_hit_dice_queue.clear()
	for character in eligible_participants(participants):
		if character.current_hp >= character.max_hp:
			continue
		var has_dice := false
		for class_id in character.hit_dice_pools:
			if HitDiceRules.remaining_pool(character, str(class_id)) > 0:
				has_dice = true
				break
		if has_dice:
			_hit_dice_queue.append(character)
	_hit_dice_actor_index = 0
	_hit_dice_epoch += 1
	_show_hit_dice_actor(host_parent, _hit_dice_epoch)


static func _show_hit_dice_actor(host_parent: Node, epoch: int) -> void:
	if epoch != _hit_dice_epoch or host_parent == null or not is_instance_valid(host_parent):
		return
	while _hit_dice_actor_index < _hit_dice_queue.size():
		var actor: Character = _hit_dice_queue[_hit_dice_actor_index]
		if actor != null and not actor.is_dead() and actor.current_hp > 0 and actor.current_hp < actor.max_hp:
			var available := false
			for class_id in actor.hit_dice_pools:
				if HitDiceRules.remaining_pool(actor, str(class_id)) > 0:
					available = true
					break
			if available:
				_open_hit_dice_actor_modal(host_parent, actor, epoch)
				return
		_hit_dice_actor_index += 1
	_finish_hit_dice_queue()


static func _open_hit_dice_actor_modal(host_parent: Node, actor: Character, epoch: int) -> void:
	if _active_hit_dice_modal != null and is_instance_valid(_active_hit_dice_modal):
		_active_hit_dice_modal.queue_free()
	var overlay := ColorRect.new()
	overlay.name = "HitDiceRecoveryModalOverlay"
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.color = Color(0, 0, 0, 0)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(420, 200)
	center.add_child(panel)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 18)
	panel.add_child(margin)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	margin.add_child(box)
	box.add_child(PaperTheme.title("%s: Hit Dice" % actor.character_name))
	var hp_label := Label.new()
	hp_label.text = "HP %d / %d · click a die to roll it (+ CON)" % [actor.current_hp, actor.max_hp]
	box.add_child(hp_label)
	var spend_buttons: Dictionary = {}
	# One die per remaining Hit Die; any die of a pool spends from that pool.
	for class_id_variant in actor.hit_dice_pools.keys():
		var class_id := str(class_id_variant)
		var count := HitDiceRules.remaining_pool(actor, class_id)
		if count <= 0:
			continue
		var pool: Dictionary = actor.hit_dice_pools[class_id]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		box.add_child(row)
		var pool_label := Label.new()
		pool_label.text = str(DataLoader.get_character_class(class_id).get("name", class_id))
		pool_label.custom_minimum_size.x = 110
		row.add_child(pool_label)
		var dice: Array[Button] = []
		for die_index in count:
			var die := Button.new()
			die.name = "SpendHitDie_%s" % class_id if die_index == 0 else "SpendHitDie_%s_%d" % [class_id, die_index + 1]
			die.text = "d%d" % int(pool.die_size)
			die.tooltip_text = "Roll a d%d Hit Die and add your CON modifier" % int(pool.die_size)
			die.custom_minimum_size = Vector2(52, 52)
			row.add_child(die)
			dice.append(die)
		var button: Button = dice[0]
		spend_buttons[class_id] = button
		var selected_class_id := class_id
		for extra in dice.slice(1):
			extra.pressed.connect(func(): button.pressed.emit())
		button.pressed.connect(func() -> void:
			if _active_hit_dice_modal != overlay or epoch != _hit_dice_epoch or _hit_dice_actor_index >= _hit_dice_queue.size() or _hit_dice_queue[_hit_dice_actor_index] != actor:
				return
			if actor.is_dead() or actor.current_hp <= 0 or actor.current_hp >= actor.max_hp:
				_hit_dice_actor_index += 1
				_active_hit_dice_modal = null
				overlay.queue_free()
				_show_hit_dice_actor(host_parent, epoch)
				return
			var result := HitDiceRules.spend(actor, selected_class_id)
			if result.get("success", false):
				if host_parent.has_method("add_log"):
					host_parent.call("add_log", "[color=cyan]%s spends a d%d Hit Die and regains %d HP (%d rolled + CON).[/color]" % [actor.character_name, int(result.die_size), int(result.healing), int(result.roll)])
				if actor.current_hp >= actor.max_hp:
					_hit_dice_actor_index += 1
				if _active_hit_dice_modal == overlay:
					_active_hit_dice_modal = null
				overlay.queue_free()
				_show_hit_dice_actor(host_parent, epoch)
			else:
				_active_hit_dice_modal = null
				overlay.queue_free()
				_show_hit_dice_actor(host_parent, epoch)
		)
		if not overlay.has_meta("first_spend_button"):
			overlay.set_meta("first_spend_button", button)
	overlay.set_meta("spend_buttons", spend_buttons)
	var stop := Button.new()
	stop.name = "StopSpendingHitDice"
	stop.text = "Done · Esc"
	stop.size_flags_horizontal = Control.SIZE_SHRINK_END
	box.add_child(stop)
	overlay.set_meta("stop_button", stop)
	ModalSurface.install(center, func(): stop.pressed.emit())
	_active_hit_dice_modal = overlay
	host_parent.add_child(overlay)
	stop.pressed.connect(func() -> void:
		if _active_hit_dice_modal != overlay or epoch != _hit_dice_epoch:
			return
		_hit_dice_actor_index += 1
		_active_hit_dice_modal = null
		overlay.queue_free()
		_show_hit_dice_actor(host_parent, epoch)
	)


static func _finish_hit_dice_queue() -> void:
	if _active_hit_dice_modal != null and is_instance_valid(_active_hit_dice_modal):
		_active_hit_dice_modal.queue_free()
	_active_hit_dice_modal = null
	_hit_dice_queue.clear()
	_hit_dice_actor_index = 0


static func complete_short_rest(
	participants: Array,
	context: Dictionary = {},
	host_parent: Node = null,
	decision_provider: Callable = Callable(),
	on_finished: Callable = Callable()
) -> Dictionary:
	var eligibility := can_complete_rest("short_rest", participants, context)
	if not bool(eligibility.get("allowed", false)):
		return {
			"success": false,
			"reason": str(eligibility.get("reason", "refused")),
			"message": str(eligibility.get("message", "Short Rest refused.")),
		}
	var start := start_rest("short_rest", eligibility["participants"], context)
	if not bool(start.get("success", false)):
		return start
	var session: Dictionary = start["active_rest"]
	var elapsed := advance_rest(session, SHORT_REST_SECONDS, context)
	if not bool(elapsed.get("success", false)) or str(session.get("status", "")) != "completed":
		return {"success": false, "reason": "rest_not_completed", "message": "Short Rest did not complete."}
	var living: Array[Character] = eligibility["participants"]
	var notifications: Array[Dictionary] = elapsed.get("notifications", [])

	_next_event_serial += 1
	var event := {
		"event_id": "rest_completed:%d" % _next_event_serial,
		"rest_type": "short_rest",
		"trigger": "short_rest_completed",
		"source": str(context.get("source", "party_rest")),
		"elapsed_seconds": SHORT_REST_SECONDS,
		"campaign_elapsed_seconds": GameManager.campaign_elapsed_seconds if GameManager != null else SHORT_REST_SECONDS,
		"participants": living,
	}
	var pool_recoveries: Array[Dictionary] = elapsed.get("pool_recoveries", [])

	var candidates: Array[Dictionary] = []
	for character in living:
		var char_candidates := find_rest_slot_recovery_candidates(character, "short_rest_completed")
		for cand in char_candidates:
			candidates.append(cand)

	if candidates.is_empty():
		var empty_out := {
			"success": true,
			"rest_type": "short_rest",
			"elapsed_seconds": SHORT_REST_SECONDS,
			"event": event,
			"recoveries": [],
			"pool_recoveries": pool_recoveries,
			"notifications": notifications,
			"pending_recovery": false,
		}
		if host_parent != null and is_instance_valid(host_parent):
			begin_hit_dice_spending(living, host_parent)
		if on_finished.is_valid():
			on_finished.call(empty_out)
		return empty_out

	if decision_provider.is_valid():
		var recoveries: Array[Dictionary] = []
		for cand in candidates:
			var win := open_recovery_window(cand["character"], cand["feature"], cand["effect"], event)
			if not bool(win.get("opened", false)):
				continue
			var decision: Variant = decision_provider.call(get_active_recovery_window())
			var settled := settle_recovery_window(decision)
			recoveries.append(settled)
			if not settled.get("success", false):
				settle_recovery_window({"declined":true})
		var sync_out := {
			"success": true,
			"rest_type": "short_rest",
			"elapsed_seconds": SHORT_REST_SECONDS,
			"event": event,
			"recoveries": recoveries,
			"pool_recoveries": pool_recoveries,
			"notifications": notifications,
			"pending_recovery": false,
		}
		if host_parent != null and is_instance_valid(host_parent):
			begin_hit_dice_spending(living, host_parent)
		if on_finished.is_valid():
			on_finished.call(sync_out)
		return sync_out

	if host_parent != null and is_instance_valid(host_parent):
		_pending_recovery_queue.clear()
		for cand in candidates:
			_pending_recovery_queue.append(cand)
		_pending_recovery_results.clear()
		_pending_recovery_host = host_parent
		_pending_recovery_finished = on_finished
		_pending_rest_event = event
		_pending_pool_recoveries = pool_recoveries
		_advance_interactive_recovery_queue(notifications)
		return {
			"success": true,
			"rest_type": "short_rest",
			"elapsed_seconds": SHORT_REST_SECONDS,
			"event": event,
			"recoveries": _pending_recovery_results,
			"pool_recoveries": pool_recoveries,
			"notifications": notifications,
			"pending_recovery": is_rest_window_open(),
			"active_window": get_active_recovery_window(),
		}

	# Non-UI caller without a synchronous decision_provider: open the first window
	# so the caller can inspect `get_active_recovery_window()` and invoke `settle_recovery_window(...)`.
	var first_cand := candidates[0]
	open_recovery_window(first_cand["character"], first_cand["feature"], first_cand["effect"], event)
	return {
		"success": true,
		"rest_type": "short_rest",
		"elapsed_seconds": SHORT_REST_SECONDS,
		"event": event,
		"recoveries": [],
		"pool_recoveries": pool_recoveries,
		"notifications": notifications,
		"pending_recovery": true,
		"active_window": get_active_recovery_window(),
	}


static func _advance_interactive_recovery_queue(notifications: Array[Dictionary] = []) -> void:
	while not _pending_recovery_queue.is_empty():
		var next_cand: Dictionary = _pending_recovery_queue.pop_front()
		var win := open_recovery_window(next_cand["character"], next_cand["feature"], next_cand["effect"], _pending_rest_event)
		if not bool(win.get("opened", false)):
			continue
		if _pending_recovery_host != null and is_instance_valid(_pending_recovery_host):
			_open_slot_recovery_modal(_pending_recovery_host, _active_recovery_window, notifications)
			return
	var done_callback := _pending_recovery_finished
	var recovery_host := _pending_recovery_host
	var final_out := {
		"success": true,
		"rest_type": "short_rest",
		"elapsed_seconds": SHORT_REST_SECONDS,
		"event": _pending_rest_event,
		"recoveries": _pending_recovery_results.duplicate(true),
		"pool_recoveries": _pending_pool_recoveries.duplicate(true),
		"notifications": notifications,
		"pending_recovery": false,
	}
	_pending_recovery_host = null
	_pending_recovery_finished = Callable()
	_pending_pool_recoveries.clear()
	var completed_party: Array = _pending_rest_event.get("participants", [])
	if recovery_host != null and is_instance_valid(recovery_host):
		begin_hit_dice_spending(completed_party, recovery_host)
	if done_callback.is_valid():
		done_callback.call(final_out)


static func has_trance(character: Character) -> bool:
	return character != null and required_rest_duration_seconds(character, "long_rest") < LONG_REST_SECONDS


static func required_rest_duration_seconds(character: Character, rest_type: String) -> int:
	if rest_type == "short_rest":
		return SHORT_REST_SECONDS
	if rest_type == "long_rest":
		if character == null:
			return LONG_REST_SECONDS
		var duration := LONG_REST_SECONDS
		var sources: Array = []
		sources.append_array(DataLoader.get_race(character.race_id).get("traits", []))
		sources.append_array(character.features)
		for entry in sources:
			if not entry is Dictionary or not bool(entry.get("enabled", true)):
				continue
			for effect in entry.get("effects", []) + entry.get("passive_effects", []):
				if not effect is Dictionary:
					continue
				var custom_seconds := int(effect.get("long_rest_duration_seconds", 0))
				if custom_seconds > 0:
					duration = mini(duration, custom_seconds)
		return duration
	return SHORT_REST_SECONDS


static func _apply_rest_benefits_to_character(character: Character, rest_type: String) -> Array[Dictionary]:
	if character == null or character.is_dead():
		return []
	var trigger := rest_type + "_completed"
	MaxHpSourceRules.on_event(character, trigger)
	if rest_type == "short_rest":
		character.short_rest()
	elif rest_type == "long_rest":
		character.long_rest(true)
		if character.current_hp > 0:
			for key in character.feature_uses.keys():
				if str(key).begins_with("rest_benefit_lock:"): character.feature_uses.erase(key)
	SharedStepExecutor.reset_zero_hp_history(character, trigger)
	return _recover_numeric_pools([character], trigger)


static func start_rest(rest_type: String, participants: Array, context: Dictionary = {}) -> Dictionary:
	var eligibility := can_complete_rest(rest_type, participants, context)
	if not bool(eligibility.get("allowed", false)):
		return {
			"success": false,
			"reason": str(eligibility.get("reason", "refused")),
			"message": str(eligibility.get("message", "Rest refused.")),
		}
	var living: Array[Character] = eligibility["participants"]
	for character in living:
		if not RoomTimedCast.pending.is_empty() and (character == RoomTimedCast.pending.caster or character in RoomTimedCast.pending.subjects):
			RoomTimedCast.cancel("a casting participant started a rest")
		WorkRules.interrupt_participant(character, rest_type)
		SpellEffects.publish_event(character, {"type": "status", "actor_id": SpellEffects.caster_id(character), "status": rest_type + "_started"})
		SpellEffects.publish_event(character, {"type": "status", "actor_id": SpellEffects.caster_id(character), "status": "rest_started"})

	_next_event_serial += 1
	var participant_states: Dictionary = {}
	for character in living:
		var req := required_rest_duration_seconds(character, rest_type)
		var participant_key := character.character_id
		if participant_key.is_empty() or participant_states.has(participant_key):
			participant_key = "rest_actor:%d" % character.get_instance_id()
		participant_states[participant_key] = {
			"character": character,
			"required_seconds": req,
			"completed": false,
			"completed_at_seconds": 0,
		}

	var active_rest := {
		"rest_id": "rest_session:%d" % _next_event_serial,
		"rest_type": rest_type,
		"status": "in_progress",
		"start_campaign_seconds": GameManager.campaign_elapsed_seconds if GameManager != null else 0,
		"elapsed_seconds": 0,
		"participants": participant_states,
		"living": living,
		"context": context.duplicate(true),
		"interrupted": false,
		"interrupt_reason": "",
		"completed_characters": [],
		"pool_recoveries": [],
	}
	return {"success": true, "active_rest": active_rest}


static func advance_rest(active_rest: Dictionary, elapsed_seconds: int, context: Dictionary = {}) -> Dictionary:
	if str(active_rest.get("status", "")) != "in_progress":
		return {"success": false, "message": "Rest session is not in progress."}

	var step_seconds := maxi(0, elapsed_seconds)
	active_rest["elapsed_seconds"] = int(active_rest.get("elapsed_seconds", 0)) + step_seconds
	var total_elapsed: int = active_rest["elapsed_seconds"]

	var notifications: Array[Dictionary] = []
	if GameManager != null and not bool(context.get("skip_campaign_time", false)) and not bool(active_rest.get("context", {}).get("skip_campaign_time", false)):
		notifications = GameManager.advance_campaign_time(step_seconds)

	var newly_completed: Array[Character] = []
	var step_pool_recoveries: Array[Dictionary] = []
	var all_pool_recoveries: Array[Dictionary] = []
	for existing_rec in active_rest.get("pool_recoveries", []):
		if existing_rec is Dictionary:
			all_pool_recoveries.append(existing_rec)
	var participant_states: Dictionary = active_rest.get("participants", {})
	var rest_type: String = str(active_rest.get("rest_type", "short_rest"))

	for cid in participant_states:
		var p_data: Dictionary = participant_states[cid]
		if bool(p_data.get("completed", false)):
			continue
		var req: int = int(p_data.get("required_seconds", SHORT_REST_SECONDS))
		if total_elapsed >= req:
			p_data["completed"] = true
			p_data["completed_at_seconds"] = total_elapsed
			var c: Character = p_data.get("character")
			if c != null:
				newly_completed.append(c)
				for rec in _apply_rest_benefits_to_character(c, rest_type):
					step_pool_recoveries.append(rec)
					all_pool_recoveries.append(rec)
				var comp_list: Array = active_rest.get("completed_characters", [])
				comp_list.append(c)
				active_rest["completed_characters"] = comp_list
	active_rest["pool_recoveries"] = all_pool_recoveries

	var all_done := true
	for cid in participant_states:
		if not bool(participant_states[cid].get("completed", false)):
			all_done = false
			break

	if all_done:
		active_rest["status"] = "completed"

	return {
		"success": true,
		"status": active_rest["status"],
		"elapsed_seconds": total_elapsed,
		"newly_completed": newly_completed,
		"pool_recoveries": step_pool_recoveries,
		"all_completed": all_done,
		"notifications": notifications,
	}


static func interrupt_rest(active_rest: Dictionary, cause: String = "combat") -> Dictionary:
	if str(active_rest.get("status", "")) != "in_progress":
		return {"success": false, "message": "Rest session is not in progress."}
	active_rest["status"] = "interrupted"
	active_rest["interrupted"] = true
	active_rest["interrupt_reason"] = cause
	var incomplete: Array[Character] = []
	var participant_states: Dictionary = active_rest.get("participants", {})
	for cid in participant_states:
		if not bool(participant_states[cid].get("completed", false)):
			var c: Character = participant_states[cid].get("character")
			if c != null:
				incomplete.append(c)
	return {
		"success": true,
		"interrupted": true,
		"cause": cause,
		"elapsed_seconds": int(active_rest.get("elapsed_seconds", 0)),
		"incomplete_participants": incomplete,
		"completed_participants": active_rest.get("completed_characters", []),
	}


static func complete_long_rest(participants: Array, context: Dictionary = {}) -> Dictionary:
	var start := start_rest("long_rest", participants, context)
	if not bool(start.get("success", false)):
		return start
	var session: Dictionary = start["active_rest"]
	var living: Array[Character] = session["living"]
	var party_rest_seconds := 0
	for c in living:
		party_rest_seconds = maxi(party_rest_seconds, required_rest_duration_seconds(c, "long_rest"))
	if party_rest_seconds <= 0:
		party_rest_seconds = LONG_REST_SECONDS
	var adv := advance_rest(session, party_rest_seconds, context)
	_next_event_serial += 1
	var event := {
		"event_id": "rest_completed:%d" % _next_event_serial,
		"rest_type": "long_rest",
		"trigger": "long_rest_completed",
		"source": str(context.get("source", "party_rest")),
		"elapsed_seconds": party_rest_seconds,
		"campaign_elapsed_seconds": GameManager.campaign_elapsed_seconds if GameManager != null else party_rest_seconds,
		"participants": living,
	}
	var pool_recoveries: Array[Dictionary] = session.get("pool_recoveries", [])
	return {
		"success": true,
		"rest_type": "long_rest",
		"elapsed_seconds": party_rest_seconds,
		"event": event,
		"pool_recoveries": pool_recoveries,
		"notifications": adv.get("notifications", []),
	}


static func _recover_numeric_pools(participants: Array[Character], trigger: String) -> Array[Dictionary]:
	var recovered: Array[Dictionary] = []
	for character in participants:
		if character == null or character.is_dead() or character.current_hp <= 0:
			continue
		var seen_source_instances: Dictionary = {}
		for feature in character.features:
			if not feature is Dictionary:
				continue
			if not feature.has("resource_pool") or not feature["resource_pool"] is Dictionary:
				continue
			var definition: Dictionary = feature
			var pool_definition: Dictionary = definition["resource_pool"]
			var recovery: Variant = pool_definition.get("recovery", {})
			if not recovery is Dictionary or not recovery.has(trigger):
				continue
			var definition_id := str(pool_definition.get("id", ""))
			for source_instance_id in ResourcePoolRules.source_instance_ids(character, definition_id):
				if seen_source_instances.has(source_instance_id):
					continue
				seen_source_instances[source_instance_id] = true
				var result := ResourcePoolRules.recover(character, definition, source_instance_id, trigger)
				if result.get("success", false):
					recovered.append(result)
	return recovered


static func compute_recovery_budget(character: Character, effect: Dictionary) -> int:
	if character == null:
		return 0
	var class_source := str(effect.get("class_level_source", "self")).strip_edges()
	var cls_level := character.get_class_level(class_source)
	if cls_level <= 0:
		return 0
	var formula := str(effect.get("budget_formula", "half_class_level_ceil"))
	match formula:
		"half_class_level_ceil":
			return maxi(1, int(ceil(float(cls_level) / 2.0)))
		"half_class_level_floor":
			return floori(float(cls_level) / 2.0)
		"class_level":
			return cls_level
		"flat":
			return maxi(1, int(effect.get("flat_budget", 1)))
		_:
			return 0


static func eligible_missing_slots(character: Character, effect: Dictionary, event: Dictionary = {}) -> Dictionary:
	if character == null:
		return {}
	var budget := compute_recovery_budget(character, effect)
	if budget <= 0:
		return {}
	var min_slot_level := maxi(1, int(effect.get("min_slot_level", 1)))
	var max_slot_level := clampi(int(effect.get("max_slot_level", 5)), min_slot_level, 9)
	if bool(effect.get("lower_than_paid_slot", false)):
		var paid_slot_level := int(event.get("paid_slot_level", 0))
		if paid_slot_level <= 1: return {}
		max_slot_level = mini(max_slot_level, paid_slot_level - 1)
	if max_slot_level < min_slot_level: return {}
	var slot_pool_id := str(event.get("paid_slot_pool_id", effect.get("slot_pool", SpellSlotRules.default_pool_id(character))))
	if bool(effect.get("lower_than_paid_slot", false)) and int(event.get("paid_slot_level", 0)) <= 1: return {}
	if bool(effect.get("lower_than_paid_slot", false)) and str(event.get("paid_slot_pool_id", "")).is_empty(): return {}
	var max_slots := SpellSlotRules.recovery_maximum(character, slot_pool_id)
	var missing := {}
	for lvl in range(min_slot_level, max_slot_level + 1):
		if lvl > budget:
			continue
		var key := str(lvl)
		var max_count := int(max_slots.get(key, 0))
		var cur_count := SpellSlotRules.recovery_remaining(character, slot_pool_id, int(key))
		var diff := max_count - cur_count
		if diff > 0:
			missing[key] = diff
	if bool(effect.get("lowest_eligible_slot", false)) and not missing.is_empty():
		var eligible_levels: Array[int] = []
		for key in missing: eligible_levels.append(int(key))
		eligible_levels.sort()
		var lowest := eligible_levels[0]
		for key in missing.keys():
			if int(key) != lowest: missing.erase(key)
	return missing


static func eligible_missing_resource_pools(character: Character, effect: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	var allowed: Array = effect.get("recoverable_pool_ids", [])
	var excluded: Array = effect.get("excluded_resource_pool_ids", [])
	if character == null: return out
	var legacy_id := str(effect.get("recoverable_feature_use", ""))
	if not legacy_id.is_empty() and character.feature_uses.has(legacy_id):
		var maximum := character.get_feature_max_uses(legacy_id)
		var current := int(character.feature_uses[legacy_id])
		if current >= 0 and current < maximum:
			out["feature-use:%s" % legacy_id] = {"definition_id":legacy_id,"current":current,"capacity":maximum,"missing":maximum-current,"feature_use":true}
	for source_id_variant in character.numeric_resource_pools.keys():
		var source_id := str(source_id_variant)
		var pool: Dictionary = character.numeric_resource_pools[source_id]
		var definition_id := str(pool.get("definition_id", ""))
		if definition_id not in allowed or definition_id in excluded or pool.has("die_size"): continue
		var current := int(pool.get("current", -1))
		var capacity := int(pool.get("capacity", -1))
		if current < 0 or capacity <= current or str(pool.get("owner_id", "")) != character.character_id or str(pool.get("source_instance_id", "")) != source_id: continue
		out[source_id] = {"definition_id":definition_id,"current":current,"capacity":capacity,"missing":capacity-current}
	return out


static func find_rest_slot_recovery_candidates(character: Character, trigger: String = "short_rest_completed", event: Dictionary = {}) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if character == null or character.is_dead() or character.current_hp <= 0:
		return out
	for feature in character.features:
		if not (feature is Dictionary):
			continue
		var feature_id := str(feature.get("id", ""))
		var pool_id := str(feature.get("resource_id", feature_id))
		var cost := maxi(1, int(feature.get("resource_cost", 1)))
		var remaining := int(character.feature_uses.get(pool_id, 0))
		if int(character.feature_uses.get("short_rest_recharge_used:%s" % feature_id, 0)) > 0 or remaining < cost:
			continue
		for effect in feature.get("effects", []):
			if not (effect is Dictionary) or str(effect.get("type", "")) != "rest_slot_recovery":
				continue
			if str(effect.get("trigger", "short_rest_completed")) != trigger:
				continue
			var missing := eligible_missing_slots(character, effect, event)
			var missing_pools := eligible_missing_resource_pools(character, effect)
			if missing.is_empty() and missing_pools.is_empty():
				continue
			out.append({
				"character": character,
				"feature": feature,
				"effect": effect,
				"missing_by_level": missing,
				"missing_pools": missing_pools,
				"budget": compute_recovery_budget(character, effect),
			})
	return out


## A completed paid spell result carries its exact selected slot pool/level into
## recovery choices. No caster-level or sibling-pool inference is performed.
static func queue_spell_result_recovery(character: Character, result: Dictionary, paid_slot_level: int, paid_slot_pool_id: String, host_parent: Node) -> void:
	if character == null or host_parent == null or not is_instance_valid(host_parent) or paid_slot_level < 1 or paid_slot_pool_id not in ["ordinary", "pact"] or is_rest_window_open(): return
	var event := {
		"event_id":"spell_result:%s:%d" % [character.character_id, _window_epoch + 1],
		"trigger":"spell_cast_completed",
		"paid_slot_level":paid_slot_level,
		"paid_slot_pool_id":paid_slot_pool_id,
		"result":result.duplicate(true),
	}
	var candidates := find_rest_slot_recovery_candidates(character, "spell_cast_completed", event)
	if candidates.is_empty(): return
	_pending_recovery_queue = candidates
	_pending_recovery_results.clear()
	_pending_pool_recoveries.clear()
	_pending_recovery_host = host_parent
	_pending_rest_event = event
	_pending_recovery_finished = Callable()
	_advance_interactive_recovery_queue()


static func open_recovery_window(character: Character, feature: Dictionary, effect: Dictionary, event: Dictionary = {}) -> Dictionary:
	if character == null or character.is_dead() or character.current_hp <= 0:
		return {"opened": false, "reason": "invalid_character"}
	var feature_id := str(feature.get("id", ""))
	var pool_id := str(feature.get("resource_id", feature_id))
	var cost := maxi(1, int(feature.get("resource_cost", 1)))
	if int(character.feature_uses.get("short_rest_recharge_used:%s" % feature_id, 0)) > 0 or int(character.feature_uses.get(pool_id, 0)) < cost:
		return {"opened": false, "reason": "no_uses_remaining"}
	var budget := compute_recovery_budget(character, effect)
	if budget <= 0:
		return {"opened": false, "reason": "zero_budget"}
	var missing := eligible_missing_slots(character, effect, event)
	var missing_pools := eligible_missing_resource_pools(character, effect)
	if missing.is_empty() and missing_pools.is_empty():
		return {"opened": false, "reason": "no_eligible_missing_slots"}
	var min_slot_level := maxi(1, int(effect.get("min_slot_level", 1)))
	var max_slot_level := clampi(int(effect.get("max_slot_level", 5)), min_slot_level, 9)
	var slot_pool_id := str(event.get("paid_slot_pool_id", effect.get("slot_pool", SpellSlotRules.default_pool_id(character))))
	if bool(effect.get("lower_than_paid_slot", false)) and (int(event.get("paid_slot_level", 0)) <= 1 or str(event.get("paid_slot_pool_id", "")).is_empty()):
		return {"opened":false,"reason":"missing_paid_slot_result"}

	_window_epoch += 1
	var request_id := "rest_slot_recovery:%d" % _window_epoch
	_active_recovery_window = {
		"request_id": request_id,
		"epoch": _window_epoch,
		"event_id": str(event.get("event_id", "")),
		"trigger": str(effect.get("trigger", "short_rest_completed")),
		"character": character,
		"owner_id": character.get_instance_id(),
		"character_id": character.character_id,
		"character_name": character.character_name,
		"feature_id": feature_id,
		"feature_name": str(feature.get("name", feature_id)),
		"pool_id": pool_id,
		"resource_cost": cost,
		"effect": effect.duplicate(true),
		"budget": budget,
		"min_slot_level": min_slot_level,
		"max_slot_level": max_slot_level,
		"missing_by_level": missing.duplicate(true),
		"missing_pools": missing_pools.duplicate(true),
		"pool_before": character.numeric_resource_pools.duplicate(true),
		"slot_pool_id": slot_pool_id,
		"slot_counts_at_open": _slot_counts(character, slot_pool_id, missing),
		"slot_capacity_at_open": SpellSlotRules.recovery_maximum(character, slot_pool_id),
		"feature_at_open": feature.duplicate(true),
		"paid_slot_level": int(event.get("paid_slot_level", 0)),
		"settled": false,
	}
	return {"opened": true, "window": _active_recovery_window.duplicate(true)}


static func _slot_counts(character: Character, pool_id: String, levels: Dictionary) -> Dictionary:
	var counts := {}
	for key in levels:
		counts[key] = SpellSlotRules.recovery_remaining(character, pool_id, int(key))
	return counts


static func _normalize_selected_slots(raw_selection: Variant) -> Dictionary:
	var counts := {}
	if raw_selection is Dictionary:
		var dict_sel: Dictionary = raw_selection
		for raw_key in dict_sel:
			var key_str := str(raw_key).strip_edges()
			if not key_str.is_valid_int():
				return {"ok": false, "error": "invalid_slot_level", "message": "Slot level must be an integer."}
			var lvl := int(key_str)
			var raw_val: Variant = dict_sel[raw_key]
			if typeof(raw_val) == TYPE_BOOL or not (raw_val is int or raw_val is float) or float(raw_val) != float(int(raw_val)):
				return {"ok": false, "error": "invalid_slot_count", "message": "Slot count must be an integer."}
			var count := int(raw_val)
			if count < 0:
				return {"ok": false, "error": "negative_slot_count", "message": "Slot count cannot be negative."}
			if count == 0:
				continue
			counts[str(lvl)] = int(counts.get(str(lvl), 0)) + count
		return {"ok": true, "counts": counts}
	elif raw_selection is Array:
		var arr_sel: Array = raw_selection
		for item in arr_sel:
			if typeof(item) == TYPE_BOOL or not (item is int or item is float) or float(item) != float(int(item)):
				return {"ok": false, "error": "invalid_slot_level", "message": "Slot level must be an integer."}
			var lvl := int(item)
			if lvl <= 0:
				return {"ok": false, "error": "invalid_slot_level", "message": "Slot level must be positive."}
			counts[str(lvl)] = int(counts.get(str(lvl), 0)) + 1
		return {"ok": true, "counts": counts}
	return {"ok": false, "error": "invalid_selection_format", "message": "Slot selection must be a Dictionary or Array."}


static func validate_slot_selection(window: Dictionary, decision: Variant) -> Dictionary:
	if window.is_empty() or bool(window.get("settled", true)):
		return {"valid": false, "error": "stale_or_closed_window", "message": "Recovery window is closed or already settled."}
	if not (decision is Dictionary):
		return {"valid": false, "error": "invalid_decision", "message": "Recovery decision must be a Dictionary."}
	var dec: Dictionary = decision
	if dec.has("epoch") and int(dec.get("epoch", -1)) != int(window.get("epoch", -2)):
		return {"valid": false, "error": "stale_epoch", "message": "Recovery decision epoch does not match the active window."}
	if dec.has("request_id") and str(dec.get("request_id", "")) != str(window.get("request_id", "")):
		return {"valid": false, "error": "stale_request_id", "message": "Recovery decision request_id does not match the active window."}

	var character: Character = window.get("character")
	if character == null:
		return {"valid": false, "error": "invalid_character", "message": "The recovery owner is unavailable."}
	if dec.has("actor") and dec.get("actor") != character:
		return {"valid": false, "error": "wrong_actor", "message": "Only the owning character can settle this recovery window."}
	if dec.has("owner_id") and str(dec.get("owner_id", "")) != str(window.get("owner_id", -1)):
		return {"valid": false, "error": "wrong_actor", "message": "Owner ID mismatch for recovery window."}
	if dec.has("feature_id") and str(dec.get("feature_id", "")) != str(window.get("feature_id", "")):
		return {"valid": false, "error": "wrong_feature", "message": "Feature ID mismatch for recovery window."}

	if bool(dec.get("declined", false)) or str(dec.get("action", "")) == "decline":
		return {"valid": true, "declined": true, "selected_slots": {}, "budget_spent": 0}

	if character.is_dead() or character.current_hp <= 0:
		return {"valid": false, "error": "invalid_character", "message": "Character cannot recover resources."}

	var pool_id := str(window.get("pool_id", ""))
	var cost := int(window.get("resource_cost", 1))
	if character.get_feature(str(window.get("feature_id", ""))) != window.get("feature_at_open", {}):
		return {"valid": false, "error": "stale_feature", "message": "The recovery feature changed while the picker was open."}
	if int(character.feature_uses.get(pool_id, 0)) < cost:
		return {"valid": false, "error": "no_uses_remaining", "message": "No feature uses remaining."}

	if not dec.has("selected_slots"):
		return {"valid": false, "error": "missing_selected_slots", "message": "Confirming slot recovery requires selected_slots."}
	var normalized := _normalize_selected_slots(dec.get("selected_slots"))
	if not bool(normalized.get("ok", false)):
		return {
			"valid": false,
			"error": str(normalized.get("error", "invalid_selection")),
			"message": str(normalized.get("message", "Invalid slot selection.")),
		}
	var counts: Dictionary = normalized["counts"]
	var selected_pools: Variant = dec.get("selected_pools", {})
	if not selected_pools is Dictionary:
		return {"valid": false, "error": "invalid_pool_selection", "message": "Resource-pool selection must map exact sources to quantities."}
	if counts.is_empty() and selected_pools.is_empty():
		return {"valid": false, "error": "empty_selection", "message": "Choose at least one eligible expended resource or decline recovery."}

	var min_slot_level := int(window.get("min_slot_level", 1))
	var max_slot_level := int(window.get("max_slot_level", 5))
	var budget := int(window.get("budget", 0))
	if compute_recovery_budget(character, window.get("effect", {})) != budget:
		return {"valid":false,"error":"stale_budget","message":"The recovery budget changed while the picker was open."}
	var slot_pool_id := str(window.get("slot_pool_id", "ordinary"))
	var max_slots := SpellSlotRules.recovery_maximum(character, slot_pool_id)
	var total_level_sum := 0
	var missing_by_level: Dictionary = window.get("missing_by_level", {})
	var lowest_level := 0
	if bool(window.get("effect", {}).get("lowest_eligible_slot", false)) and not missing_by_level.is_empty():
		var levels: Array[int] = []
		for available_level in missing_by_level: levels.append(int(available_level))
		levels.sort()
		lowest_level = levels[0]
	var paid_slot_level := int(window.get("paid_slot_level", 0))

	for key in counts:
		var lvl := int(key)
		var req_count := int(counts[key])
		if lvl < min_slot_level or lvl > max_slot_level:
			return {
				"valid": false,
				"error": "slot_level_ineligible",
				"message": "Slot level %d is outside the eligible range (%d-%d)." % [lvl, min_slot_level, max_slot_level],
			}
		if lowest_level > 0 and lvl != lowest_level:
			return {"valid":false,"error":"not_lowest_eligible","message":"Only the lowest eligible spell slot can be recovered."}
		if bool(window.get("effect", {}).get("lower_than_paid_slot", false)) and (paid_slot_level <= 1 or lvl >= paid_slot_level):
			return {"valid":false,"error":"not_lower_than_paid","message":"Recovered slot must be lower than the exact paid slot."}
		var max_for_lvl := int(max_slots.get(key, 0))
		var cur_for_lvl := SpellSlotRules.recovery_remaining(character, slot_pool_id, int(key))
		var missing_for_lvl := maxi(0, max_for_lvl - cur_for_lvl)
		if int(window.get("slot_counts_at_open", {}).get(key, cur_for_lvl)) != cur_for_lvl:
			return {"valid":false,"error":"stale_slot_pool","message":"Spell-slot quantities changed while recovery was open."}
		if req_count > missing_for_lvl:
			return {
				"valid": false,
				"error": "slot_not_expended",
				"message": "Cannot recover %d level-%d slot(s); only %d expended." % [req_count, lvl, missing_for_lvl],
			}
		if not missing_by_level.has(key) or max_for_lvl != int(window.get("slot_capacity_at_open", {}).get(key, 0)):
			return {"valid": false, "error": "slot_not_offered", "message": "That spell slot is no longer an offered recovery option."}
		total_level_sum += lvl * req_count
	var offered_pools: Dictionary = window.get("missing_pools", {})
	for source_id_variant in selected_pools:
		var source_id := str(source_id_variant)
		var quantity_variant: Variant = selected_pools[source_id_variant]
		if not ResourcePoolRules._integer(quantity_variant, 1, ResourcePoolRules.MAX_CAPACITY):
			return {"valid":false,"error":"invalid_pool_quantity","message":"Pool recovery quantity must be a positive integer."}
		if not offered_pools.has(source_id):
			return {"valid":false,"error":"pool_not_offered","message":"The selected exact pool is not eligible for this recovery."}
		var offer: Dictionary = offered_pools[source_id]
		if offer.get("feature_use", false):
			if source_id_variant != source_id or str(offer.definition_id) == pool_id or int(character.feature_uses.get(offer.definition_id, -1)) != int(offer.current) or character.get_feature_max_uses(str(offer.definition_id)) != int(offer.capacity):
				return {"valid":false,"error":"stale_pool","message":"The selected feature resource changed while recovery was open."}
			if int(quantity_variant) > int(offer.missing):
				return {"valid":false,"error":"pool_over_capacity","message":"Selected recovery exceeds the feature resource capacity."}
			total_level_sum += int(quantity_variant)
			continue
		var owned := ResourcePoolRules._owned_pool(character, source_id)
		if owned.is_empty() or owned.has("die_size") or source_id_variant != source_id or str(owned.get("definition_id", "")) != str(offer.definition_id) or int(owned.get("current", -1)) != int(offer.current) or int(owned.get("capacity", -1)) != int(offer.capacity):
			return {"valid":false,"error":"stale_pool","message":"The selected exact pool changed while recovery was open."}
		if int(quantity_variant) > int(offer.missing):
			return {"valid":false,"error":"pool_over_capacity","message":"Selected recovery exceeds the exact pool's remaining capacity."}
		var effect: Dictionary = window.get("effect", {})
		if str(offer.definition_id) not in effect.get("recoverable_pool_ids", []) or str(offer.definition_id) in effect.get("excluded_resource_pool_ids", []):
			return {"valid":false,"error":"pool_excluded","message":"The exact pool is excluded from recovery."}
		total_level_sum += int(quantity_variant)

	if total_level_sum > budget:
		return {
			"valid": false,
			"error": "budget_exceeded",
			"message": "Selected slot levels (%d) exceed recovery budget (%d)." % [total_level_sum, budget],
		}

	return {
		"valid": true,
		"declined": false,
		"selected_slots": counts,
		"selected_pools": selected_pools.duplicate(true),
		"budget_spent": total_level_sum,
		"budget_max": budget,
	}


static func settle_recovery_window(decision: Variant) -> Dictionary:
	var check := validate_slot_selection(_active_recovery_window, decision)
	if not bool(check.get("valid", false)):
		return {
			"success": false,
			"error": str(check.get("error", "invalid_selection")),
			"message": str(check.get("message", "Invalid recovery selection.")),
		}

	var character: Character = _active_recovery_window["character"]
	var feature_id := str(_active_recovery_window.get("feature_id", ""))
	var feature_name := str(_active_recovery_window.get("feature_name", feature_id))
	var budget := int(_active_recovery_window.get("budget", 0))

	if bool(check.get("declined", false)):
		_active_recovery_window["settled"] = true
		_active_recovery_window.clear()
		return {
			"success": true,
			"declined": true,
			"character_name": character.character_name,
			"feature_id": feature_id,
			"feature_name": feature_name,
			"restored_slots": {},
			"budget_spent": 0,
			"budget_max": budget,
			"message": "%s declines %s." % [character.character_name, feature_name],
		}

	if not character.use_feature(feature_id):
		return {
			"success": false,
			"error": "use_feature_failed",
			"message": "No uses remaining for %s." % feature_name,
		}

	var counts: Dictionary = check["selected_slots"]
	var pool_selections: Dictionary = check.get("selected_pools", {})
	var slot_pool_id := str(_active_recovery_window.get("slot_pool_id", "ordinary"))
	var summary_parts: Array[String] = []
	var sorted_keys := counts.keys()
	sorted_keys.sort_custom(func(a, b): return int(a) < int(b))
	for key in sorted_keys:
		var count := int(counts[key])
		for index in count: SpellSlotRules.restore(character, slot_pool_id, int(key))
		summary_parts.append("%d×L%s" % [count, key])
	var pool_receipts: Array[Dictionary] = []
	for source_id in pool_selections:
		var offer: Dictionary = _active_recovery_window.get("missing_pools", {}).get(source_id, {})
		if offer.get("feature_use", false):
			var quantity := int(pool_selections[source_id])
			character.feature_uses[offer.definition_id] = int(offer.current) + quantity
			pool_receipts.append({"definition_id":offer.definition_id,"recovered":quantity,"current":int(character.feature_uses[offer.definition_id])})
			summary_parts.append("%d %s" % [quantity, str(offer.definition_id).replace("_", " ")])
			continue
		var pool_receipt := ResourcePoolRules.recover_selected_quantity(character, str(source_id), str(offer.get("definition_id", "")), int(pool_selections[source_id]), int(offer.get("current", -1)), int(offer.get("capacity", -1)))
		if not pool_receipt.get("success", false):
			return {"success":false,"error":"stale_pool","message":str(pool_receipt.get("message", "Pool recovery refused."))}
		pool_receipts.append(pool_receipt)

	var budget_spent := int(check.get("budget_spent", 0))
	_active_recovery_window["settled"] = true
	_active_recovery_window.clear()

	return {
		"success": true,
		"declined": false,
		"character_name": character.character_name,
		"feature_id": feature_id,
		"feature_name": feature_name,
		"restored_slots": counts.duplicate(true),
		"restored_pools": pool_receipts,
		"budget_spent": budget_spent,
		"budget_max": budget,
		"message": "%s uses %s to recover %s (%d/%d budget)." % [
			character.character_name,
			feature_name,
			", ".join(summary_parts),
			budget_spent,
			budget,
		],
	}


static func _open_slot_recovery_modal(host_parent: Node, window: Dictionary, notifications: Array[Dictionary] = []) -> void:
	if _active_recovery_modal != null and is_instance_valid(_active_recovery_modal):
		_active_recovery_modal.queue_free()
		_active_recovery_modal = null

	var character: Character = window["character"]
	var feature_name := str(window.get("feature_name", "Arcane Recovery"))
	var budget := int(window.get("budget", 1))
	var max_slot_level := int(window.get("max_slot_level", 5))
	var missing_by_level: Dictionary = window.get("missing_by_level", {})
	var missing_pools: Dictionary = window.get("missing_pools", {})

	var overlay := ColorRect.new()
	overlay.name = "SlotRecoveryModalOverlay"
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.color = Color(0.0, 0.0, 0.0, 0.7)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(center)

	var panel := PanelContainer.new()
	panel.name = "SlotRecoveryPanel"
	panel.custom_minimum_size = Vector2(520, 360)
	center.add_child(panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 20)
	margin.add_theme_constant_override("margin_right", 20)
	margin.add_theme_constant_override("margin_top", 18)
	margin.add_theme_constant_override("margin_bottom", 18)
	panel.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	margin.add_child(vbox)

	var title := Label.new()
	title.name = "TitleLabel"
	title.text = "%s — %s" % [feature_name, character.character_name]
	title.horizontal_alignment = HorizontalAlignment.HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(title)

	var desc := Label.new()
	desc.name = "DescriptionLabel"
	desc.text = "Choose eligible expended slots or pool uses within the %d-point budget." % budget
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(desc)

	var budget_label := Label.new()
	budget_label.name = "BudgetLabel"
	vbox.add_child(budget_label)

	var rows_vbox := VBoxContainer.new()
	rows_vbox.name = "SlotRowsContainer"
	rows_vbox.add_theme_constant_override("separation", 6)
	vbox.add_child(rows_vbox)

	var selected_counts := {}
	var row_controls := {}
	var selected_pools := {}
	var pool_controls := {}
	var level_keys := missing_by_level.keys()
	level_keys.sort_custom(func(a, b): return int(a) < int(b))
	for key in level_keys:
		selected_counts[str(key)] = 0

	var btn_confirm := Button.new()
	btn_confirm.name = "BtnConfirmRecovery"
	btn_confirm.text = "Confirm Recovery"

	var btn_decline := Button.new()
	btn_decline.name = "BtnDeclineRecovery"
	btn_decline.text = "Skip / Decline"

	var refresh_ui := func() -> void:
		var spent := 0
		for k in selected_counts:
			spent += int(k) * int(selected_counts[k])
		for source_id in selected_pools:
			spent += int(selected_pools[source_id])
		budget_label.text = "Selected Recovery Budget: %d / %d" % [spent, budget]
		var chosen := not selected_counts.is_empty() and selected_counts.values().any(func(q): return int(q) > 0)
		chosen = chosen or selected_pools.values().any(func(q): return int(q) > 0)
		btn_confirm.disabled = not chosen or spent > budget
		for k in row_controls:
			var lvl := int(k)
			var count := int(selected_counts.get(k, 0))
			var max_missing := int(missing_by_level.get(k, 0))
			var ctrl: Dictionary = row_controls[k]
			var lbl: Label = ctrl["label"]
			var btn_sub: Button = ctrl["btn_sub"]
			var btn_add: Button = ctrl["btn_add"]
			lbl.text = "Level %d Slots: %d / %d expended selected" % [lvl, count, max_missing]
			btn_sub.disabled = count <= 0
			btn_add.disabled = count >= max_missing or (spent + lvl) > budget
		for source_id in pool_controls:
			var ctrl: Dictionary = pool_controls[source_id]
			var count := int(selected_pools.get(source_id, 0))
			var offer: Dictionary = missing_pools[source_id]
			var btn_sub: Button = ctrl["btn_sub"]
			var btn_add: Button = ctrl["btn_add"]
			ctrl["label"].text = "%s — %d / %d uses selected" % [str(offer.definition_id), count, int(offer.missing)]
			btn_sub.disabled = count <= 0
			btn_add.disabled = count >= int(offer.missing) or (spent + 1) > budget

	for key in level_keys:
		var k_str := str(key)
		var hbox := HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 8)
		rows_vbox.add_child(hbox)

		var row_label := Label.new()
		row_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hbox.add_child(row_label)

		var btn_sub := Button.new()
		btn_sub.name = "BtnSubLevel%s" % k_str
		btn_sub.text = "-"
		btn_sub.custom_minimum_size = Vector2(36, 0)
		hbox.add_child(btn_sub)

		var btn_add := Button.new()
		btn_add.name = "BtnAddLevel%s" % k_str
		btn_add.text = "+"
		btn_add.custom_minimum_size = Vector2(36, 0)
		hbox.add_child(btn_add)

		row_controls[k_str] = {"label": row_label, "btn_sub": btn_sub, "btn_add": btn_add}
		overlay.set_meta("btn_sub_level_%s" % k_str, btn_sub)
		overlay.set_meta("btn_add_level_%s" % k_str, btn_add)

		btn_sub.pressed.connect(func():
			selected_counts[k_str] = maxi(0, int(selected_counts.get(k_str, 0)) - 1)
			refresh_ui.call()
		)
		btn_add.pressed.connect(func():
			var max_m := int(missing_by_level.get(k_str, 0))
			var cur_s := 0
			for sk in selected_counts:
				cur_s += int(sk) * int(selected_counts[sk])
			for pool_key in selected_pools: cur_s += int(selected_pools[pool_key])
			if int(selected_counts.get(k_str, 0)) < max_m and (cur_s + int(k_str)) <= budget:
				selected_counts[k_str] = int(selected_counts.get(k_str, 0)) + 1
				refresh_ui.call()
		)
	var pool_source_ids: Array = missing_pools.keys()
	pool_source_ids.sort()
	for source_id_variant in pool_source_ids:
		var source_id := str(source_id_variant)
		selected_pools[source_id] = 0
		var offer: Dictionary = missing_pools[source_id]
		var hbox := HBoxContainer.new()
		hbox.name = "PoolRecoveryRow_%d" % pool_controls.size()
		rows_vbox.add_child(hbox)
		var row_label := Label.new()
		row_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hbox.add_child(row_label)
		var btn_sub := Button.new()
		btn_sub.name = "BtnSubPool%d" % pool_controls.size()
		btn_sub.text = "-"
		hbox.add_child(btn_sub)
		var btn_add := Button.new()
		btn_add.name = "BtnAddPool%d" % pool_controls.size()
		btn_add.text = "+"
		hbox.add_child(btn_add)
		pool_controls[source_id] = {"label":row_label,"btn_sub":btn_sub,"btn_add":btn_add}
		var meta_source_id := source_id.replace(":", "_").replace("/", "_").replace("-", "_").replace(".", "_")
		overlay.set_meta("btn_sub_pool_%s" % meta_source_id, btn_sub)
		overlay.set_meta("btn_add_pool_%s" % meta_source_id, btn_add)
		btn_sub.pressed.connect(func():
			selected_pools[source_id] = maxi(0, int(selected_pools.get(source_id, 0)) - 1)
			refresh_ui.call()
		)
		btn_add.pressed.connect(func():
			var cur_spent := 0
			for slot_key in selected_counts: cur_spent += int(slot_key) * int(selected_counts[slot_key])
			for pool_key in selected_pools: cur_spent += int(selected_pools[pool_key])
			if int(selected_pools.get(source_id, 0)) < int(offer.missing) and cur_spent < budget:
				selected_pools[source_id] = int(selected_pools.get(source_id, 0)) + 1
				refresh_ui.call()
		)

	var status := Label.new()
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(status)

	var actions_hbox := HBoxContainer.new()
	actions_hbox.add_theme_constant_override("separation", 12)
	actions_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_child(actions_hbox)
	actions_hbox.add_child(btn_confirm)
	actions_hbox.add_child(btn_decline)

	overlay.set_meta("btn_confirm", btn_confirm)
	overlay.set_meta("btn_decline", btn_decline)
	overlay.set_meta("budget_label", budget_label)
	overlay.set_meta("selected_counts", selected_counts)
	overlay.set_meta("selected_pools", selected_pools)

	refresh_ui.call()
	_active_recovery_modal = overlay
	host_parent.add_child(overlay)

	btn_confirm.pressed.connect(func():
		if _active_recovery_modal != overlay:
			return
		var res := settle_recovery_window({
			"epoch": window.get("epoch", -1),
			"request_id": window.get("request_id", ""),
			"owner_id": window.get("owner_id", 0),
			"selected_slots": selected_counts.duplicate(true),
			"selected_pools": selected_pools.duplicate(true),
		})
		if not bool(res.get("success", false)):
			status.text = str(res.get("message", "Recovery is unavailable."))
			return
		_pending_recovery_results.append(res)
		_active_recovery_modal = null
		overlay.queue_free()
		_advance_interactive_recovery_queue(notifications)
	)

	btn_decline.pressed.connect(func():
		if _active_recovery_modal != overlay:
			return
		var res := settle_recovery_window({
			"epoch": window.get("epoch", -1),
			"request_id": window.get("request_id", ""),
			"owner_id": window.get("owner_id", 0),
			"declined": true,
		})
		_pending_recovery_results.append(res)
		_active_recovery_modal = null
		overlay.queue_free()
		_advance_interactive_recovery_queue(notifications)
	)

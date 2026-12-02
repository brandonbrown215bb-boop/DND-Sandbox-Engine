## BaseHUD — shared foundation for all gameplay HUDs.
## Owns the system-button signals (Rest / Save / Menu / Settings / Sheet) and
## the log plumbing so Combat / Overworld / Dungeon share one implementation
## and one contract. The dungeon deliberately does NOT get end_turn_pressed —
## it is not turn-based, so it must not inherit a turn-based End Turn affordance.
##
## Pattern H from UI_OVERHAUL_RESEARCH.md. Replaces the old
## "DungeonHUD extends OverworldHUD and hides btn_end_turn" smell with a real
## shared base class.
class_name BaseHUD
extends CanvasLayer

## System-row signals shared by every mode.
signal rest_pressed
signal save_pressed
signal menu_pressed
signal settings_pressed
signal sheet_pressed

## Set by each subclass in _ready to its own log RichTextLabel.
var log_text: RichTextLabel

func _enter_tree() -> void:
	child_entered_tree.connect(func(child):
		if child is Window: ModalSurface.watch_window(child)
	)

## Clear the log panel.
func clear_logs() -> void:
	if log_text != null:
		log_text.text = ""

## Append a line to the log and auto-scroll.
func add_log(msg: String, publish_activity: bool = true) -> void:
	if log_text == null:
		return
	log_text.text += msg + "\n"
	var regex := RegEx.new()
	regex.compile("\\[[^\\]]*\\]")
	var plain := regex.sub(msg, "", true).strip_edges()
	if publish_activity and not plain.is_empty():
		ActivityHistory.publish({"category": "combat" if GameManager.current_state == GameManager.GameState.COMBAT else "world", "kind": "narrative", "title": "Combat" if GameManager.current_state == GameManager.GameState.COMBAT else "Expedition", "summary": plain, "visibility": "public", "payload": {}})
	var scroll = log_text.get_v_scroll_bar()
	if scroll:
		scroll.value = scroll.max_value

## Hot-seat private message with an optional reply. max_words > 0 keeps only that many words of each.
func request_message_exchange(caster_name: String, target_name: String, target_owner_index: int, max_words: int = 0) -> Dictionary:
	if GameManager.test_mode:
		return {"success": true, "message": "A test whisper.", "reply": ""}
	var seat_label := "Seat %d" % (target_owner_index + 1) if target_owner_index >= 0 else "the receiving player"
	var composer := ConfirmationDialog.new()
	composer.title = "Message · %s" % caster_name
	composer.dialog_text = "Write the whisper for %s. It will not appear in the Chronicle." % target_name
	composer.ok_button_text = "Send Whisper"
	composer.cancel_button_text = "Cancel"
	var message_input := TextEdit.new()
	message_input.custom_minimum_size = Vector2(440, 120)
	message_input.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	composer.add_child(message_input)
	add_child(composer)
	ModalSurface.watch_window(composer)
	var message_decision := {"done": false, "sent": false}
	composer.confirmed.connect(func():
		message_decision["sent"] = true
		message_decision["done"] = true
	)
	composer.canceled.connect(func(): message_decision["done"] = true)
	composer.close_requested.connect(func(): message_decision["done"] = true)
	composer.popup_centered(Vector2i(500, 270))
	while not message_decision["done"]:
		await get_tree().process_frame
	var message := _limit_words(str(message_input.text).strip_edges(), max_words)
	composer.queue_free()
	if not bool(message_decision["sent"]):
		return {"success": false}

	var handoff_to_target := ConfirmationDialog.new()
	handoff_to_target.title = "Pass to %s" % seat_label
	handoff_to_target.dialog_text = "Pass the screen to %s. Continue only when they are ready to read the whisper." % seat_label
	handoff_to_target.ok_button_text = "Continue"
	handoff_to_target.cancel_button_text = "Cancel Cast"
	add_child(handoff_to_target)
	ModalSurface.watch_window(handoff_to_target)
	var target_ready := {"done": false, "accepted": false}
	handoff_to_target.confirmed.connect(func():
		target_ready["accepted"] = true
		target_ready["done"] = true
	)
	handoff_to_target.canceled.connect(func(): target_ready["done"] = true)
	handoff_to_target.close_requested.connect(func(): target_ready["done"] = true)
	handoff_to_target.popup_centered(Vector2i(440, 180))
	while not target_ready["done"]:
		await get_tree().process_frame
	handoff_to_target.queue_free()
	if not bool(target_ready["accepted"]):
		return {"success": false}

	var recipient_dialog := ConfirmationDialog.new()
	recipient_dialog.title = "Private Message for %s" % target_name
	recipient_dialog.dialog_text = message
	recipient_dialog.ok_button_text = "Reply"
	recipient_dialog.cancel_button_text = "No Reply"
	var reply_input := TextEdit.new()
	reply_input.placeholder_text = "Optional whisper reply"
	reply_input.custom_minimum_size = Vector2(440, 100)
	reply_input.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	recipient_dialog.add_child(reply_input)
	add_child(recipient_dialog)
	ModalSurface.watch_window(recipient_dialog)
	var recipient_decision := {"done": false, "replied": false}
	recipient_dialog.confirmed.connect(func():
		recipient_decision["replied"] = true
		recipient_decision["done"] = true
	)
	recipient_dialog.canceled.connect(func(): recipient_decision["done"] = true)
	recipient_dialog.close_requested.connect(func(): recipient_decision["done"] = true)
	recipient_dialog.popup_centered(Vector2i(500, 280))
	while not recipient_decision["done"]:
		await get_tree().process_frame
	var reply := _limit_words(str(reply_input.text).strip_edges(), max_words) if recipient_decision["replied"] else ""
	recipient_dialog.queue_free()
	if reply.is_empty():
		return {"success": true, "message": message, "reply": ""}

	var handoff_to_caster := ConfirmationDialog.new()
	handoff_to_caster.title = "Pass back to %s" % caster_name
	handoff_to_caster.dialog_text = "Pass the screen back to %s to deliver the reply." % caster_name
	handoff_to_caster.ok_button_text = "Continue"
	add_child(handoff_to_caster)
	ModalSurface.watch_window(handoff_to_caster)
	var caster_ready := {"done": false}
	handoff_to_caster.confirmed.connect(func(): caster_ready["done"] = true)
	handoff_to_caster.canceled.connect(func(): caster_ready["done"] = true)
	handoff_to_caster.close_requested.connect(func(): caster_ready["done"] = true)
	handoff_to_caster.popup_centered(Vector2i(440, 170))
	while not caster_ready["done"]:
		await get_tree().process_frame
	handoff_to_caster.queue_free()
	var reply_dialog := AcceptDialog.new()
	reply_dialog.title = "Whisper Reply for %s" % caster_name
	reply_dialog.dialog_text = "%s replies:\n\n%s" % [target_name, reply]
	add_child(reply_dialog)
	ModalSurface.watch_window(reply_dialog)
	var reply_read := {"done": false}
	reply_dialog.confirmed.connect(func(): reply_read["done"] = true)
	reply_dialog.close_requested.connect(func(): reply_read["done"] = true)
	reply_dialog.popup_centered(Vector2i(440, 220))
	while not reply_read["done"]:
		await get_tree().process_frame
	reply_dialog.queue_free()
	return {"success": true, "message": message, "reply": reply}


static func _limit_words(text: String, max_words: int) -> String:
	if max_words <= 0: return text
	var words := text.split(" ", false)
	return text if words.size() <= max_words else " ".join(words.slice(0, max_words))

## One private line of text from the player, trimmed to max_words (0 = no limit); "" when cancelled.
func request_text(title: String, prompt: String, ok_text: String, max_words: int = 0) -> String:
	if GameManager.test_mode:
		return "A test message."
	var composer := ConfirmationDialog.new()
	composer.title = title
	composer.dialog_text = prompt
	composer.ok_button_text = ok_text
	var text_input := TextEdit.new()
	text_input.custom_minimum_size = Vector2(440, 120)
	text_input.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	composer.add_child(text_input)
	add_child(composer)
	ModalSurface.watch_window(composer)
	var decision := {"done": false, "sent": false}
	composer.confirmed.connect(func():
		decision["sent"] = true
		decision["done"] = true)
	composer.canceled.connect(func(): decision["done"] = true)
	composer.close_requested.connect(func(): decision["done"] = true)
	composer.popup_centered(Vector2i(500, 270))
	while not decision["done"]:
		await get_tree().process_frame
	var text := _limit_words(str(text_input.text).strip_edges(), max_words) if bool(decision["sent"]) else ""
	composer.queue_free()
	return text

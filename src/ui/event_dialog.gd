## Event Dialog UI
## Renders standard, skill-check, choice, and chain events, displaying rolls and resolved outcomes.
class_name EventDialog
extends PanelContainer

signal event_resolved(result: Dictionary)

const ABILITY_DISPLAY_NAMES := {
	"STR": "Strength",
	"DEX": "Dexterity",
	"CON": "Constitution",
	"INT": "Intelligence",
	"WIS": "Wisdom",
	"CHA": "Charisma",
}


static func _feature_all_effects(feature: Dictionary) -> Array:
	var all_effects: Array = []
	all_effects.append_array(feature.get("effects", []))
	all_effects.append_array(feature.get("passive_effects", []))
	return all_effects


static func _resource_id_by_effect(character: Character, effect_type: String) -> String:
	if character == null:
		return ""
	for feature in character.features:
		for effect in _feature_all_effects(feature):
			if effect is Dictionary and str(effect.get("type", "")) == effect_type:
				return str(feature.get("resource_id", feature.get("id", "")))
	return ""


static func ability_override_offer(character: Character, default_ability: String, skill: String) -> Dictionary:
	if character == null:
		return {}
	for feature in character.features:
		for effect in _feature_all_effects(feature):
			if not effect is Dictionary or str(effect.get("type", "")) != "ability_check_override":
				continue
			if skill not in effect.get("skills", []):
				continue
			var condition := str(effect.get("condition", ""))
			var excluded := str(effect.get("unless_condition", ""))
			if (not condition.is_empty() and not character.has_condition(condition)) or (not excluded.is_empty() and character.has_condition(excluded)):
				continue
			var override_ability := str(effect.get("ability", default_ability))
			if override_ability != default_ability:
				return {
					"feature_id": str(feature.get("id", "")),
					"feature_name": str(feature.get("name", "Ability Override")),
					"ability": override_ability,
				}
	return {}


static func failed_check_bonus_die_offer(character: Character) -> Dictionary:
	if character == null:
		return {}
	for feature in character.features:
		for effect in _feature_all_effects(feature):
			if effect is Dictionary and str(effect.get("type", "")) == "failed_check_bonus_die":
				var resource_id := str(effect.get("resource_id", feature.get("resource_id", feature.get("id", ""))))
				if not resource_id.is_empty() and int(character.feature_uses.get(resource_id, 0)) > 0:
					return {
						"feature_id": str(feature.get("id", "")),
						"feature_name": str(feature.get("name", "Bonus Die")),
						"resource_id": resource_id,
						"sides": int(effect.get("sides", 10)),
						"pay_on_success_only": bool(effect.get("pay_on_success_only", true)),
						"native_hook": "",
					}
		if str(feature.get("resolver", "")) == "fighter_rules" and str(feature.get("name", "")).to_lower() == "tactical mind":
			var resource_id := str(feature.get("resource_id", ""))
			if resource_id.is_empty():
				resource_id = _resource_id_by_effect(character, "heal_self")
			if not resource_id.is_empty() and int(character.feature_uses.get(resource_id, 0)) > 0:
				return {
					"feature_id": str(feature.get("id", "")),
					"feature_name": str(feature.get("name", "Tactical Mind")),
					"resource_id": resource_id,
					"sides": 10,
					"pay_on_success_only": true,
					"native_hook": "tactical_mind",
				}
	return {}


static func failed_check_nat20_offer(character: Character) -> Dictionary:
	if character == null:
		return {}
	for feature in character.features:
		for effect in _feature_all_effects(feature):
			if effect is Dictionary and str(effect.get("type", "")) in ["stroke_of_luck", "failed_check_natural_20"]:
				var resource_id := str(effect.get("resource_id", feature.get("resource_id", feature.get("id", ""))))
				if not resource_id.is_empty() and int(character.feature_uses.get(resource_id, 0)) > 0:
					return {
						"feature_id": str(feature.get("id", "")),
						"feature_name": str(feature.get("name", "Stroke of Luck")),
						"resource_id": resource_id,
					}
	return {}

# Node references
@onready var title_label: Label = $MarginContainer/VBoxContainer/TitleLabel
@onready var desc_label: RichTextLabel = $MarginContainer/VBoxContainer/DescLabel
@onready var choice_container: VBoxContainer = $MarginContainer/VBoxContainer/ChoiceContainer
@onready var roll_section: VBoxContainer = $MarginContainer/VBoxContainer/RollSection
@onready var roll_result_lbl: Label = $MarginContainer/VBoxContainer/RollSection/RollResultLabel
@onready var btn_roll: Button = $MarginContainer/VBoxContainer/RollSection/BtnRoll
@onready var btn_close: Button = $MarginContainer/VBoxContainer/BtnClose
@onready var btn_cancel: Button = $MarginContainer/VBoxContainer/BtnCancel

# Current event tracking
var active_character: Character
var event: Dictionary
var chosen_option: Dictionary
var last_skill_check_result: Dictionary = {}
var _combat: Dictionary = {}
var _shop: Dictionary = {}
var _world_effects: Array[Dictionary] = []
var _next_event: Dictionary = {}
var _completed := false

# Pending skill-check payload, so the roll button can rebind to a stable handler.
var _pending_check_data: Dictionary = {}
var _pending_option_or_event: Dictionary = {}
var _pending_authored_context: Dictionary = {}
var _primal_knowledge_choice: CheckBox
var _familiar_help_choice: CheckBox
var _popup_generation: int = 0
var _active_ability_bonus_menu: PopupMenu
var _active_ability_bonus_decision: Dictionary = {}
var _active_reroll_keep_menu: PopupMenu
var _active_reroll_keep_decision: Dictionary = {}


func _ready() -> void:
	ModalSurface.install(self, func():
		if btn_cancel.visible: _on_cancel_pressed()
		elif btn_close.visible: _on_close_pressed()
	, true)
	theme_type_variation = "OverlayPanel"
	btn_close.visible = false
	btn_close.pressed.connect(_on_close_pressed)
	btn_cancel.pressed.connect(_on_cancel_pressed)
	roll_section.visible = false


func _exit_tree() -> void:
	if GameManager.active_event_dialog == self:
		GameManager.active_event_dialog = null
	_cancel_ability_bonus_prompt()
	SpellDamageRolls.cancel_ability_check_requests_for_host(self)
	var parent_node := get_parent()
	if parent_node != null:
		for sibling in parent_node.get_children():
			if sibling is ModalSurface and sibling.content == self:
				sibling.queue_free()


## Initialize and show the dialog for an event.
func popup_event(character: Character, event_data: Dictionary) -> void:
	active_character = character
	_combat = {}
	_shop = {}
	_world_effects.clear()
	_completed = false
	GameManager.active_event_dialog = self
	_show_event(event_data)


func _show_event(event_data: Dictionary) -> void:
	_popup_generation += 1
	_cancel_ability_bonus_prompt()
	SpellDamageRolls.cancel_ability_check_requests_for_host(self)
	event = event_data.duplicate(true)
	var incoming_event_id := str(event.get("id", ""))
	var loaded_event: Dictionary = DataLoader.get_event_record(incoming_event_id)
	if not loaded_event.is_empty():
		event = loaded_event.get("event", {}).duplicate(true)
	last_skill_check_result.clear()
	chosen_option = {}
	_pending_authored_context.clear()
	_next_event = {}
	
	title_label.text = event.get("name", "An Event Occurs")
	desc_label.text = event.get("description", "")
	
	# Clear choices and reset UI state from potential previous events in a chain
	for child in choice_container.get_children():
		choice_container.remove_child(child)
		child.queue_free()

	choice_container.visible = true
	roll_section.visible = false
	btn_close.visible = false
	btn_cancel.visible = false
	btn_close.text = "Close"
	btn_roll.disabled = false
	roll_result_lbl.text = ""

	# Handle event types
	var event_type: String = event.get("type", "normal")
	
	match event_type:
		"choice":
			_build_choice_buttons()
		"skill_check":
			_setup_skill_check_section(event, str(event.get("id", "")))
		"loot":
			_resolve_loot_event()
		"chain":
			_resolve_chain_event()
		"combat":
			_resolve_direct_combat_event()
		"shop":
			_shop = event.get("data", {}).duplicate(true)
			_shop["name"] = title_label.text
			btn_close.text = "Browse wares"
			btn_close.visible = true
			btn_cancel.text = "Leave"
			btn_cancel.visible = true
		_: # normal / event check fallback
			_resolve_simple_event()


func _build_choice_buttons() -> void:
	var choices: Array = event.get("choices", [])
	for option in choices:
		var btn := Button.new()
		btn.text = option.get("text", "Option")
		
		# Check if the player has enough gold (if required)
		var cond: Dictionary = option.get("condition", {})
		if not cond.is_empty():
			if cond.get("type", "") == "has_gold":
				var gold_needed = int(cond.get("amount", 0))
				if active_character.inventory.gold < gold_needed:
					btn.disabled = true
					btn.text += " (Requires %d gold)" % gold_needed

		btn.pressed.connect(func():
			_on_choice_selected(option)
		)
		choice_container.add_child(btn)


func _on_choice_selected(option: Dictionary) -> void:
	if _completed or not choice_container.visible or not option in event.get("choices", []):
		return
	var condition: Dictionary = option.get("condition", {})
	if condition.get("type") == "has_gold" and active_character.inventory.gold < int(condition.get("amount", 0)):
		return
	var command := PlayerCommand.event_choice(option)
	if command == null:
		return
	option = command.payload["option"]
	chosen_option = option
	choice_container.hide()
	
	# Check if this choice requires a skill check
	var check_data: Dictionary = option.get("check", {})
	if not check_data.is_empty():
		_setup_skill_check_section(option, str(event.get("id", "")))
	else:
		desc_label.text = _apply_branch(option, "You proceed.")
		_show_finish_button()


func _setup_skill_check_section(option_or_event: Dictionary, origin_event_id: String = "") -> void:
	# Hide choice buttons
	choice_container.visible = false
	roll_section.visible = true
	if is_instance_valid(_familiar_help_choice):
		_familiar_help_choice.queue_free()
		_familiar_help_choice = null
	if is_instance_valid(_primal_knowledge_choice):
		_primal_knowledge_choice.queue_free()
		_primal_knowledge_choice = null

	var check_data: Dictionary = option_or_event.get("check", {}).duplicate(true)
	_pending_authored_context.clear()
	var check_id := str(check_data.get("id", ""))
	var authoritative: Dictionary = {}
	if check_data.has("check_context"):
		authoritative = DataLoader.get_event_check_record(origin_event_id, check_id)
		var authoritative_check: Dictionary = authoritative.get("check", {})
		var declared_context: Variant = authoritative_check.get("check_context", {})
		if authoritative.is_empty() or not declared_context is Dictionary or declared_context.is_empty():
			_refuse_unverified_check()
			return
		check_data = authoritative_check
		option_or_event = authoritative.get("check_owner", {})
		_pending_authored_context = declared_context.duplicate(true)
		_pending_authored_context["origin_event_id"] = origin_event_id
		_pending_authored_context["origin_check_id"] = check_id
		_pending_authored_context["source_table_id"] = str(authoritative.get("table_id", ""))
	else:
		if not check_id.is_empty():
			authoritative = DataLoader.get_event_check_record(origin_event_id, check_id)
			if not authoritative.is_empty():
				check_data = authoritative.get("check", check_data).duplicate(true)
				option_or_event = authoritative.get("check_owner", option_or_event).duplicate(true)
				_pending_authored_context = check_data.get("check_context", {}).duplicate(true)
				_pending_authored_context.merge({"origin_event_id": origin_event_id, "origin_check_id": check_id, "source_table_id": str(authoritative.get("table_id", ""))})
	# Persist the check payload and bind a stable handler. A one-shot lambda
	# (CONNECT_ONE_SHOT) breaks when a chained event re-opens the dialog -- the
	# button stays visible but never fires. Disconnect any prior binding first
	# so re-popups don't stack duplicate handlers.
	_pending_check_data = check_data
	_pending_option_or_event = option_or_event
	var default_ability := str(check_data.get("ability", "STR"))
	var skill := str(check_data.get("skill", ""))
	if FamiliarRules.skill_help_available(active_character, check_data):
		_familiar_help_choice = CheckBox.new()
		_familiar_help_choice.text = "Ask familiar to Help (%s Advantage)" % skill
		_familiar_help_choice.button_pressed = false
		_familiar_help_choice.toggled.connect(func(enabled: bool): _pending_check_data["request_familiar_help"] = enabled)
		roll_section.add_child(_familiar_help_choice)
		roll_section.move_child(_familiar_help_choice, 0)
	var override_offer := ability_override_offer(active_character, default_ability, skill)
	if not override_offer.is_empty() and active_character.get_skill_check_ability(default_ability, skill) == str(override_offer["ability"]):
		_primal_knowledge_choice = CheckBox.new()
		var ability_label := str(ABILITY_DISPLAY_NAMES.get(str(override_offer["ability"]), str(override_offer["ability"])))
		_primal_knowledge_choice.text = "%s: use %s" % [str(override_offer["feature_name"]), ability_label]
		_primal_knowledge_choice.button_pressed = bool(check_data.get("use_primal_knowledge", true))
		_primal_knowledge_choice.toggled.connect(func(enabled: bool):
			_pending_check_data["use_primal_knowledge"] = enabled
			_refresh_skill_check_label()
		)
		roll_section.add_child(_primal_knowledge_choice)
		roll_section.move_child(_primal_knowledge_choice, 0)
	_refresh_skill_check_label()
	if btn_roll.pressed.is_connected(_on_btn_roll_pressed):
		btn_roll.pressed.disconnect(_on_btn_roll_pressed)
	btn_roll.pressed.connect(_on_btn_roll_pressed)


func _refuse_unverified_check() -> void:
	_pending_check_data.clear()
	_pending_option_or_event.clear()
	_pending_authored_context.clear()
	btn_roll.disabled = true
	roll_section.visible = true
	choice_container.visible = false
	roll_result_lbl.text = "This check is unavailable because its authored event and check could not be verified."
	btn_close.visible = true
	btn_close.text = "Close"


func _refresh_skill_check_label() -> void:
	var skill := str(_pending_check_data.get("skill", ""))
	var ability := active_character.get_skill_check_ability(str(_pending_check_data.get("ability", "STR")), skill, bool(_pending_check_data.get("use_primal_knowledge", true)))
	var modifier := active_character.get_skill_check_modifier(skill, ability)
	btn_roll.text = "Roll %s Check (DC %d) [%s]" % [ability, int(_pending_check_data.get("dc", 10)), AbilityScores.format_modifier(modifier)]


func _on_btn_roll_pressed() -> void:
	if _completed or not roll_section.visible or btn_roll.disabled:
		return
	var command := PlayerCommand.event_roll()
	if command == null:
		return
	_perform_roll(_pending_check_data, _pending_option_or_event, _pending_authored_context)


func _perform_roll(check_data: Dictionary, option_or_event: Dictionary, authored_context: Dictionary = {}) -> void:
	var roll_generation := _popup_generation
	var roll_owner: Character = active_character
	if roll_owner == null or not is_inside_tree():
		return
	check_data = check_data.duplicate(true)
	option_or_event = option_or_event.duplicate(true)
	authored_context = authored_context.duplicate(true)
	if bool(check_data.get("request_familiar_help", false)) and not FamiliarRules.skill_help_available(roll_owner, check_data):
		roll_result_lbl.text = "Your familiar cannot Help now. Clear that choice to roll without its assistance."
		return
	btn_roll.disabled = true
	
	# Roll dice
	var result := EventResolver.resolve_skill_check(roll_owner, check_data, {}, authored_context)
	if not result["success"] and roll_owner.feature_uses.has("bardic_inspiration_die"):
		var die := str(roll_owner.feature_uses.get("bardic_inspiration_die", "1d6"))
		var inspiration_dialog := ConfirmationDialog.new()
		inspiration_dialog.title = "Bardic Inspiration — %s" % roll_owner.character_name
		inspiration_dialog.dialog_text = "Check failed: %d vs DC %d. Roll %s and add it to this check?" % [result["total"], result["dc"], die]
		inspiration_dialog.ok_button_text = "Use Inspiration"
		inspiration_dialog.cancel_button_text = "Keep Result"
		add_child(inspiration_dialog)
		var inspiration_decision := {"done": false, "accepted": false}
		inspiration_dialog.confirmed.connect(func(): inspiration_decision["accepted"] = true; inspiration_decision["done"] = true)
		inspiration_dialog.canceled.connect(func(): inspiration_decision["done"] = true)
		inspiration_dialog.close_requested.connect(func(): inspiration_decision["done"] = true)
		if GameManager.test_mode:
			inspiration_decision["done"] = true
		else:
			inspiration_dialog.popup_centered(Vector2i(460, 200))
		while not inspiration_decision["done"]:
			await get_tree().process_frame
		inspiration_dialog.queue_free()
		if not _is_current_roll(roll_generation, roll_owner):
			return
		var inspiration := BardicInspirationRules.apply_to_test(roll_owner, int(result["total"])-int(result.get("authored_floor_adjustment",0)), int(result["dc"]), bool(inspiration_decision["accepted"]))
		if inspiration.get("used", false):
			result["total"] = int(inspiration["total"])+int(result.get("authored_floor_adjustment",0))
			result["success"] = bool(inspiration["success"])
			result["inspiration_bonus"] = int(inspiration["bonus"])
			result["check_bonus_dice"].append({"source": "bardic_inspiration", "label": "Bardic Inspiration", "sides": int(str(inspiration.get("die", "1d6")).trim_prefix("1d")), "value": int(inspiration["bonus"]), "roll": inspiration.get("roll_details", {}).duplicate(true), "included_in_modifier": false, "applied_before_total_floor": false, "payment_already_settled": true})
	var bonus_die_offer := failed_check_bonus_die_offer(roll_owner) if not result["success"] else {}
	if not bonus_die_offer.is_empty():
		var offer_name := str(bonus_die_offer["feature_name"])
		var offer_sides := int(bonus_die_offer["sides"])
		var offer_resource_id := str(bonus_die_offer["resource_id"])
		var offer_resource_name := str(roll_owner.get_feature(offer_resource_id).get("name", offer_resource_id))
		var pay_on_success_only := bool(bonus_die_offer["pay_on_success_only"])
		var dialog := ConfirmationDialog.new()
		dialog.title = "%s — %s" % [offer_name, roll_owner.character_name]
		dialog.dialog_text = ("Check failed: %d vs DC %d. Add 1d%d? Spend one %s only if it succeeds." % [result["total"], result["dc"], offer_sides, offer_resource_name]) if pay_on_success_only else ("Check failed: %d vs DC %d. Add 1d%d?" % [result["total"], result["dc"], offer_sides])
		dialog.ok_button_text = "Use %s" % offer_name
		dialog.cancel_button_text = "Keep Result"
		add_child(dialog)
		var decision := {"done": false, "accepted": false}
		dialog.confirmed.connect(func(): decision["accepted"] = true; decision["done"] = true)
		dialog.canceled.connect(func(): decision["done"] = true)
		dialog.close_requested.connect(func(): decision["done"] = true)
		if GameManager.test_mode:
			decision["done"] = true
		else:
			dialog.popup_centered(Vector2i(460, 200))
		while not decision["done"]:
			await get_tree().process_frame
		dialog.queue_free()
		if not _is_current_roll(roll_generation, roll_owner):
			return
		if decision["accepted"]:
			var bonus_roll: Dictionary = {}
			if str(bonus_die_offer.get("native_hook", "")) == "tactical_mind":
				bonus_roll = FighterRules.tactical_mind(roll_owner, int(result["total"]), result["dc"], true)
			else:
				var rolled: Dictionary = Dice.roll_single_details(offer_sides, roll_owner)
				var rolled_value := int(rolled.get("total", 0))
				var paid_now := not pay_on_success_only and roll_owner.use_feature(offer_resource_id)
				bonus_roll = {"total": int(result["total"]) + rolled_value, "bonus": rolled_value, "roll_details": rolled, "spent": paid_now}
			result["total"] = int(bonus_roll["total"])
			result["modifier"] += int(bonus_roll["bonus"])
			result["check_bonus_dice"].append({
				"source": str(bonus_die_offer["feature_id"]),
				"label": offer_name,
				"sides": offer_sides,
				"value": int(bonus_roll["bonus"]),
				"roll": bonus_roll.get("roll_details", {}).duplicate(true),
				"included_in_modifier": true,
				"applied_before_total_floor": false,
				"payment_already_settled": bool(bonus_roll.get("spent", false)),
				"deferred_resource_id": offer_resource_id if pay_on_success_only else "",
			})
			result["success"] = result["total"] >= result["dc"]
	CheckFloorRules.finish(result)
	var stroke_note := ""
	var nat20_offer := failed_check_nat20_offer(roll_owner) if not result["success"] else {}
	if not nat20_offer.is_empty():
		var nat20_name := str(nat20_offer["feature_name"])
		var nat20_resource_id := str(nat20_offer["resource_id"])
		var stroke_dialog := ConfirmationDialog.new()
		stroke_dialog.title = "%s — %s" % [nat20_name, roll_owner.character_name]
		stroke_dialog.dialog_text = "Check failed: %d vs DC %d. Turn the d20 into a 20?" % [result["total"], result["dc"]]
		stroke_dialog.ok_button_text = "Use %s" % nat20_name
		stroke_dialog.cancel_button_text = "Keep Result"
		add_child(stroke_dialog)
		var stroke_decision := {"done": false, "accepted": false}
		stroke_dialog.confirmed.connect(func(): stroke_decision["accepted"] = true; stroke_decision["done"] = true)
		stroke_dialog.canceled.connect(func(): stroke_decision["done"] = true)
		stroke_dialog.close_requested.connect(func(): stroke_decision["done"] = true)
		if GameManager.test_mode:
			stroke_decision["done"] = true
		else:
			stroke_dialog.popup_centered(Vector2i(460, 200))
		while not stroke_decision["done"]:
			await get_tree().process_frame
		stroke_dialog.queue_free()
		if not _is_current_roll(roll_generation, roll_owner):
			return
		var stroke_result := RogueRules.apply_stroke_of_luck(roll_owner, result, bool(stroke_decision["accepted"]))
		if not stroke_result.get("used", false) and bool(stroke_decision["accepted"]) and roll_owner.use_feature(nat20_resource_id):
			var adjusted := result.duplicate(true)
			adjusted["natural_roll"] = 20
			adjusted["total"] = 20 + int(adjusted.get("modifier", 0))
			adjusted["success"] = int(adjusted["total"]) >= int(adjusted.get("dc", 0))
			stroke_result = {"used": true, "result": adjusted}
		if stroke_result.get("used", false):
			result = stroke_result["result"]
			result.erase("authored_floor_adjustment")
			result["roll"] = int(result["natural_roll"])
			CheckFloorRules.finish(result)
			result["stroke_of_luck_used"] = true
			stroke_note = " (%s)" % nat20_name
	if not GameManager.test_mode and not authored_context.is_empty():
		var post_roll_options := SpellDamageRolls.ability_check_post_roll_options(roll_owner, result)
		if not post_roll_options.is_empty():
			var request := SpellDamageRolls.create_ability_check_post_roll_request(roll_owner, result, self)
			if bool(request.get("success", false)):
				roll_result_lbl.text = "Rolled: %d + %d = %d vs DC %d. Choose one owned check change or decline." % [result["natural_roll"], result["modifier"], result["total"], result["dc"]]
				var selected_offer_id := await _request_ability_check_bonus_choice(post_roll_options, int(result["total"]), int(result["dc"]))
				if not _is_current_roll(roll_generation, roll_owner):
					return
				var settlement := SpellDamageRolls.settle_ability_check_post_roll(roll_owner, request, selected_offer_id)
				if bool(settlement.get("success", false)):
					result = settlement["check_result"]
					var selected_offer: Dictionary = {}
					for available_offer in post_roll_options:
						if str(available_offer.get("offer_id", "")) == selected_offer_id:
							selected_offer = available_offer
							break
					if str(selected_offer.get("selection_policy", "mandatory_new")) == "choose_old_or_new" and not result.get("post_roll_reroll", {}).is_empty():
						var kept_result := await _request_reroll_keep_choice()
						if not _is_current_roll(roll_generation, roll_owner):
							return
						if kept_result == "old":
							var reroll_receipt: Dictionary = result.get("post_roll_reroll", {}).duplicate(true)
							var new_test := result.duplicate(true)
							new_test.erase("post_roll_reroll")
							new_test.erase("post_roll_reroll_source")
							new_test.erase("post_roll_reroll_cost_paid")
							var original_check: Dictionary = reroll_receipt.get("original", {}).get("complete_check_result", {}).duplicate(true)
							original_check["post_roll_reroll"] = reroll_receipt
							original_check["post_roll_reroll"]["kept"] = "old"
							original_check["post_roll_reroll"]["new_test"] = new_test
							original_check["ability_check_bonus_resolved"] = true
							original_check["ability_check_reroll_resolved"] = true
							original_check["post_roll_reroll_source"] = str(reroll_receipt.get("source_instance_id", ""))
							original_check["post_roll_reroll_cost_paid"] = true
							result = original_check
				else:
					return
	var inspiration_note := " + Bardic Inspiration %d" % int(result.get("inspiration_bonus", 0)) if result.has("inspiration_bonus") else ""
	var post_roll_note := " + owned bonus %d" % int(result.get("post_roll_bonus", 0)) if result.has("post_roll_bonus") else ""
	if not _is_current_roll(roll_generation, roll_owner):
		return
	CheckFloorRules.finish(result)
	if bool(result.get("success", false)):
		for bonus in result.get("check_bonus_dice", []):
			if bonus is Dictionary and not bool(bonus.get("payment_already_settled", true)) and not str(bonus.get("deferred_resource_id", "")).is_empty() and int(bonus.get("value", 0)) > 0:
				bonus["payment_already_settled"] = roll_owner.use_feature(str(bonus["deferred_resource_id"]))
				if not bonus.payment_already_settled:
					result["total"] -= int(bonus.value)
					result["modifier"] -= int(bonus.value)
					result["check_bonus_dice"].erase(bonus)
					CheckFloorRules.finish(result)
				break
	last_skill_check_result = result.duplicate(true)
	roll_result_lbl.text = "Rolled: %d + %d%s%s = %d!%s" % [result["natural_roll"], result["modifier"], inspiration_note, post_roll_note, result["total"], stroke_note]
	if not result.get("floor_sources", []).is_empty():
		roll_result_lbl.text += " (raw d20 %d; effective %d; subtotal %d; floor adjustment %d)" % [result.raw_natural_roll, result.natural_roll, result.pre_floor_subtotal, result.authored_floor_adjustment]
	if bool(result.get("familiar_help", false)):
		roll_result_lbl.text += " (Familiar Help: Advantage)"
	
	# Animate color briefly
	if result["success"]:
		roll_result_lbl.add_theme_color_override("font_color", Color.GREEN)
		_resolve_check_outcome(option_or_event.get("success", {}), option_or_event.get("reward", {}))
	else:
		roll_result_lbl.add_theme_color_override("font_color", Color.RED)
		_resolve_check_outcome(option_or_event.get("failure", {}), option_or_event.get("reward", {}))


func _request_ability_check_bonus_choice(options: Array[Dictionary], total: int, dc: int) -> String:
	var choices: Array[String] = [""]
	var labels := {"": "Decline"}
	for option in options:
		var offer_id := str(option.get("offer_id", ""))
		var source_id := str(option.get("source_instance_id", ""))
		if source_id.is_empty() or offer_id.is_empty():
			continue
		choices.append(offer_id)
		var action_label := ""
		if str(option.get("operation_kind", "")) == "mandatory_reroll":
			var scope := "reroll the kept natural d20" if str(option.get("reroll_mode", "")) == "natural_only" else "reroll the whole test"
			var dice_policy := "keep captured bonus dice" if str(option.get("bonus_dice_policy", "")) == "keep" else "reroll captured bonus dice"
			var kept_policy := "choose old or new" if str(option.get("selection_policy", "mandatory_new")) == "choose_old_or_new" else "new result stands"
			var mode_note := str(option.get("new_roll_mode", "captured"))
			var level_note := " +%d captured level bonus" % int(option.get("level_bonus", 0)) if int(option.get("level_bonus", 0)) != 0 else ""
			action_label = "%s; %s; %s mode%s; %s" % [scope, dice_policy, mode_note, level_note, kept_policy]
		else:
			var policy := str(option.get("payment_policy", "pay_on_choice"))
			var payment_note := "paid only if this converts to success" if policy == "pay_on_converted_success" else "paid when chosen"
			var bonus_label := "roll d%d" % int(option.get("die_size", 0)) if str(option.get("bonus_kind", "numeric")) == "die" else "+%d" % int(option.get("amount", 0))
			action_label = "%s on this check; %s" % [bonus_label, payment_note]
		labels[offer_id] = "%s — %s (%d use%s)" % [str(option.get("label", source_id)), action_label, int(option.get("cost", 0)), "" if int(option.get("cost", 0)) == 1 else "s"]
	if choices.size() <= 1:
		return ""
	var menu := PopupMenu.new()
	_active_ability_bonus_menu = menu
	menu.title = "Ability check: %d vs DC %d" % [total, dc]
	for index in choices.size():
		menu.add_item(str(labels.get(choices[index], choices[index])), index)
	add_child(menu)
	var decision := {"selected": -1, "done": false}
	_active_ability_bonus_decision = decision
	menu.id_pressed.connect(func(id: int):
		decision["selected"] = id
		decision["done"] = true
	)
	menu.popup_hide.connect(func(): decision["done"] = true)
	ModalSurface.show_title(menu)
	menu.popup_centered(Vector2i(420, 200))
	var timeout_at_msec := Time.get_ticks_msec() + 30000
	while not decision["done"] and Time.get_ticks_msec() < timeout_at_msec and is_inside_tree():
		await get_tree().process_frame
	if is_instance_valid(menu):
		menu.queue_free()
	if _active_ability_bonus_menu == menu:
		_active_ability_bonus_menu = null
	if _active_ability_bonus_decision == decision:
		_active_ability_bonus_decision = {}
	var selected := int(decision["selected"])
	return choices[selected] if selected > 0 and selected < choices.size() else ""


func _request_reroll_keep_choice() -> String:
	var menu := PopupMenu.new()
	_active_reroll_keep_menu = menu
	menu.title = "Keep the original or rerolled check?"
	menu.add_item("Keep original check", 0)
	menu.add_item("Keep new check", 1)
	add_child(menu)
	var decision := {"selected": -1, "done": false}
	_active_reroll_keep_decision = decision
	menu.id_pressed.connect(func(id: int): decision["selected"] = id; decision["done"] = true)
	menu.popup_hide.connect(func(): decision["done"] = true)
	ModalSurface.show_title(menu)
	menu.popup_centered(Vector2i(360, 120))
	var timeout_at_msec := Time.get_ticks_msec() + 30000
	while not decision["done"] and Time.get_ticks_msec() < timeout_at_msec and is_inside_tree():
		if not menu.visible:
			await get_tree().process_frame
			continue
		await get_tree().process_frame
	if is_instance_valid(menu):
		menu.queue_free()
	if _active_reroll_keep_menu == menu:
		_active_reroll_keep_menu = null
	if _active_reroll_keep_decision == decision:
		_active_reroll_keep_decision = {}
	return "new" if int(decision["selected"]) == 1 else "old"


func _is_current_roll(generation: int, roll_owner: Character) -> bool:
	return is_inside_tree() and generation == _popup_generation and active_character == roll_owner


func _cancel_ability_bonus_prompt() -> void:
	if not _active_ability_bonus_decision.is_empty():
		_active_ability_bonus_decision["done"] = true
	if not _active_reroll_keep_decision.is_empty():
		_active_reroll_keep_decision["done"] = true
	if is_instance_valid(_active_reroll_keep_menu):
		_active_reroll_keep_menu.hide()
		_active_reroll_keep_menu.queue_free()
	_active_reroll_keep_menu = null
	_active_reroll_keep_decision = {}
	if is_instance_valid(_active_ability_bonus_menu):
		_active_ability_bonus_menu.hide()
		_active_ability_bonus_menu.queue_free()
	_active_ability_bonus_menu = null
	_active_ability_bonus_decision = {}


func _resolve_check_outcome(outcome_data: Dictionary, reward: Dictionary) -> void:
	var generation := _popup_generation
	var owner := active_character
	var desc := _apply_branch(outcome_data, "Outcome resolved.", reward)
	# Wait a small delay to see the roll, then show outcome
	await get_tree().create_timer(1.2).timeout
	if not _is_current_roll(generation, owner) or _completed:
		return
	roll_section.visible = false
	desc_label.text = desc
	_show_finish_button()


func _resolve_loot_event() -> void:
	var branch := event.duplicate(true)
	var effects: Array = branch.get("effects", [])
	if effects.is_empty() and event.has("success_loot"):
		# Construct list from shorthand success_loot keys
		var items: Array = event.get("success_loot", [])
		for it in items:
			if it.begins_with("gold_"):
				effects.append({"type": "gold", "value": it.substr(5).to_int()})
			else:
				effects.append({"type": "give_item", "item_id": it})
		branch["effects"] = effects
	desc_label.text = _apply_branch(branch, "You found something!")
	_show_finish_button()


func _resolve_chain_event() -> void:
	_next_event = EventChain.get_chain_event(event)
	desc_label.text = _apply_branch(event, "")
	_show_finish_button()
	if not _next_event.is_empty():
		btn_close.text = "Next event..."


func _resolve_direct_combat_event() -> void:
	var combat_data: Dictionary = event.get("data", {})
	_capture_combat(combat_data.get("monsters", []), bool(combat_data.get("surprise", false)), event.get("reward", {}))
	desc_label.text = event.get("description", "Combat is triggered!") + "\nPrepare to fight!"
	_show_finish_button()


func _resolve_simple_event() -> void:
	desc_label.text = _apply_branch(event, "")
	_show_finish_button()


func _apply_branch(branch: Dictionary, default_text: String, inherited_reward: Dictionary = {}) -> String:
	var desc: String = branch.get("description", default_text)
	var results := EventResolver.apply_effects(active_character, branch.get("effects", []))
	for res in results:
		desc += "\n" + res.get("message", "")
		match res.get("type", ""):
			"start_combat":
				_capture_combat(res.get("monster_ids", []), bool(res.get("surprise", false)), branch.get("reward", inherited_reward))
			"teleport_random", "return_to_origin", "reveal_map":
				_world_effects.append(res)
	return desc


func _capture_combat(monsters: Array, surprise: bool, reward: Dictionary) -> void:
	if monsters.is_empty():
		return
	var item_id := str(reward.get("item_id", ""))
	var reward_items: Array[String] = []
	if reward.get("type", "") == "give_item" and not DataLoader.get_item(item_id).is_empty():
		reward_items.append(item_id)
	_combat = {"monsters": monsters.duplicate(), "surprise": surprise, "reward_items": reward_items}


func _show_finish_button() -> void:
	btn_close.visible = true
	if not _combat.is_empty():
		btn_close.text = "Enter Combat"
		var reward_items: Array = _combat.get("reward_items", [])
		if not reward_items.is_empty():
			var item_id: String = reward_items[0]
			desc_label.text += "\nWin to earn %s." % DataLoader.get_item(item_id).get("name", item_id)
			btn_cancel.text = "Cancel bounty"
			btn_cancel.visible = true


func _on_cancel_pressed() -> void:
	if not btn_cancel.visible or _completed:
		return
	_combat.clear()
	_shop.clear()
	_finish_event(true)


func _on_close_pressed() -> void:
	if _completed or not btn_close.visible:
		return
	if not _next_event.is_empty():
		_show_event(_next_event)
		return
	_finish_event()


func _finish_event(cancelled: bool = false) -> void:
	_completed = true
	if GameManager.active_event_dialog == self:
		GameManager.active_event_dialog = null
	var result := {
		"message": title_label.text + " resolved.",
		"cancelled": cancelled,
		"monsters": _combat.get("monsters", []),
		"surprise": _combat.get("surprise", false),
		"reward_items": _combat.get("reward_items", []),
		"world_effects": _world_effects.duplicate(true),
		"teleported": _world_effects.any(func(effect): return effect.type == "teleport_random"),
		"shop": _shop,
		"check_result": last_skill_check_result.duplicate(true),
	}
	event_resolved.emit(result)
	queue_free()

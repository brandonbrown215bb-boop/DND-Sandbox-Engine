## Shop UI Controller
## Handles browsing and purchasing items from town merchants and resting at the tavern.
class_name ShopUI
extends PanelContainer

signal closed

@onready var title_label: Label = $MarginContainer/VBoxContainer/Header/TitleLabel
@onready var location_label: Label = $MarginContainer/VBoxContainer/Header/LocationLabel
@onready var player_selector: OptionButton = $MarginContainer/VBoxContainer/Header/HBoxContainer/PlayerSelector
@onready var gold_label: Label = $MarginContainer/VBoxContainer/Header/HBoxContainer/GoldLabel

@onready var item_list: ItemList = $MarginContainer/VBoxContainer/Body/HBoxContainer/ItemListContainer/ItemList
@onready var item_name_label: Label = $MarginContainer/VBoxContainer/Body/HBoxContainer/DetailContainer/ItemNameLabel
@onready var item_desc_label: RichTextLabel = $MarginContainer/VBoxContainer/Body/HBoxContainer/DetailContainer/ItemDescLabel
@onready var price_label: Label = $MarginContainer/VBoxContainer/Body/HBoxContainer/DetailContainer/PriceLabel
@onready var btn_buy: Button = $MarginContainer/VBoxContainer/Body/HBoxContainer/DetailContainer/BtnBuy

@onready var btn_rest: Button = $MarginContainer/VBoxContainer/Footer/BtnRest
@onready var btn_close: Button = $MarginContainer/VBoxContainer/Footer/BtnClose

# Current state
var active_player_index: int = 0
var active_character: Character = null
var items_data: Array = []
var selected_item_idx: int = -1
var sell_selector: OptionButton
var btn_sell: Button
var authored_offer: Dictionary = {}
## UI direction step 5: a merchant's ledger. Shoppers are buttons, not a
## dropdown; the shopper's pack is a list on the right. The old dropdowns stay
## hidden as the selection they always were, so the buy and sell paths are unchanged.
var shopper_buttons: Array[Button] = []
var pack_list: ItemList
## Who hears about purchases and rests. The overworld lays the shop on its HUD
## layer (so the camera can't move it) and names itself here.
var host: Node

const TAVERN_REST_COST := 10
const SHOP_ITEM_TYPES := ["weapon", "armor", "shield", "consumable", "spell_component"]


func _ready() -> void:
	ModalSurface.install(self, _on_close_pressed, true)
	theme_type_variation = "OverlayPanel"
	# Connect buttons
	player_selector.item_selected.connect(_on_player_selected)
	item_list.item_selected.connect(_on_item_selected)
	btn_buy.pressed.connect(_on_buy_pressed)
	btn_rest.pressed.connect(_on_rest_pressed)
	btn_close.pressed.connect(_on_close_pressed)
	custom_minimum_size = Vector2(980, 540)
	title_label.text = "Merchant & Tavern"
	var header_row := player_selector.get_parent() as HBoxContainer
	header_row.get_child(0).hide()  # "Shopper:" label
	player_selector.hide()
	var columns := $MarginContainer/VBoxContainer/Body/HBoxContainer as HBoxContainer
	var pack_column := VBoxContainer.new()
	pack_column.name = "PackColumn"
	pack_column.custom_minimum_size.x = 260
	columns.add_child(pack_column)
	var pack_heading := Label.new()
	pack_heading.name = "PackHeading"
	pack_heading.text = "Your pack"
	pack_column.add_child(pack_heading)
	pack_list = ItemList.new()
	pack_list.name = "PackList"
	pack_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pack_list.item_selected.connect(func(index: int):
		sell_selector.select(index)
		_update_sell_button())
	pack_column.add_child(pack_list)
	sell_selector = OptionButton.new()
	sell_selector.hide()
	pack_column.add_child(sell_selector)
	btn_sell = Button.new()
	btn_sell.name = "BtnSell"
	btn_sell.text = "Sell"
	btn_sell.pressed.connect(_on_sell_pressed)
	pack_column.add_child(btn_sell)
	item_desc_label.scroll_active = false
	item_desc_label.fit_content = true
	btn_buy.theme_type_variation = "PrimaryButton"
	btn_close.text = "Leave · Esc"

	# Fetch buyable items
	_populate_items()

	# Set up player selector
	_populate_players()
	_update_player_data()


func setup_shop(town_name: String, offer: Dictionary = {}) -> void:
	authored_offer = offer.duplicate(true)
	if not authored_offer.is_empty():
		title_label.text = str(authored_offer.get("name", "Merchant"))
	location_label.text = town_name
	btn_rest.visible = authored_offer.is_empty()
	_populate_items()
	_update_rest_button_label()


func _populate_players() -> void:
	player_selector.clear()
	var player_count := PlayerManager.get_player_count()
	for i in player_count:
		var p := PlayerManager.get_player(i)
		var char_data: Character = p.get("character")
		if char_data != null:
			player_selector.add_item("%s (%s)" % [char_data.character_name, DataLoader.get_character_class(char_data.class_id).get("name", "Class")], i)
	
	active_player_index = PlayerManager.active_player_index
	player_selector.select(active_player_index)
	var header_row := player_selector.get_parent()
	for button in shopper_buttons:
		button.queue_free()
	shopper_buttons.clear()
	for i in player_selector.item_count:
		var p := PlayerManager.get_player(player_selector.get_item_id(i))
		var char_data: Character = p.get("character")
		var shopper := Button.new()
		shopper.name = "Shopper%d" % (i + 1)
		shopper.text = char_data.character_name if char_data != null else "Seat %d" % (i + 1)
		shopper.toggle_mode = true
		shopper.theme_type_variation = "PaperTab"
		shopper.tooltip_text = "Shop as %s" % shopper.text
		var index := i
		shopper.pressed.connect(func():
			player_selector.select(index)
			_on_player_selected(player_selector.get_item_id(index)))
		header_row.add_child(shopper)
		header_row.move_child(shopper, 1 + i)
		shopper_buttons.append(shopper)
	_mark_shopper()


func _mark_shopper() -> void:
	for i in shopper_buttons.size():
		shopper_buttons[i].set_pressed_no_signal(player_selector.get_item_id(i) == active_player_index)


func _update_player_data() -> void:
	var p := PlayerManager.get_player(active_player_index)
	active_character = p.get("character")
	if active_character != null:
		gold_label.text = "%s's gold: %d gp" % [active_character.character_name, active_character.inventory.gold]
	else:
		gold_label.text = "Gold: 0 gp"
	_mark_shopper()
	
	_update_buy_button_state()
	_update_rest_button_label()
	_refresh_sell_choices()


func _populate_items() -> void:
	item_list.clear()
	items_data.clear()
	selected_item_idx = -1

	var all_items := DataLoader.get_all_items() if authored_offer.is_empty() else Array(authored_offer.get("items", [])).map(func(id): return DataLoader.get_item(str(id)))
	for item in all_items:
		if not _is_buyable_item(item):
			continue
		items_data.append(item)

	# Sort by type and value
	items_data.sort_custom(func(a, b):
		var type_a: String = a.get("type", "")
		var type_b: String = b.get("type", "")
		if type_a != type_b:
			return type_a < type_b
		return int(a.get("value", 0)) < int(b.get("value", 0))
	)

	for item in items_data:
		var name_str: String = item.get("name", "Unnamed Item")
		var val := _purchase_price(item)
		item_list.add_item("%s (%d gp)" % [name_str, val])

	if not items_data.is_empty():
		item_list.select(0)
		_on_item_selected(0)
	else:
		item_name_label.text = "No items available"
		item_desc_label.text = ""
		price_label.text = ""
		btn_buy.disabled = true


func _is_buyable_item(item: Dictionary) -> bool:
	var type := str(item.get("type", ""))
	if int(item.get("value", 0)) <= 0:
		return false
	if not authored_offer.is_empty():
		return item.get("id", "") in authored_offer.get("items", [])
	if type not in SHOP_ITEM_TYPES:
		return false
	if type != "consumable":
		return true
	var effects = item.get("effects", [])
	if not effects is Array or effects.is_empty():
		return false
	for effect in effects:
		if not effect is Dictionary or not EventResolver.is_effect_supported(str(effect.get("type", ""))):
			return false
	return true


func _purchase_price(item: Dictionary) -> int:
	return maxi(1, roundi(int(item.get("value", 0)) * float(authored_offer.get("price_modifier", 1.0))))


func _on_player_selected(index: int) -> void:
	active_player_index = index
	_update_player_data()


func _on_item_selected(index: int) -> void:
	selected_item_idx = index
	var item: Dictionary = items_data[index]

	item_name_label.text = item.get("name", "Unnamed Item")
	price_label.text = "Cost: %d gp" % _purchase_price(item)
	
	# Build details
	var desc: String = item.get("description", "")
	var type: String = item.get("type", "")
	desc += "\n\n[color=#%s]" % PaperTheme.PENCIL.to_html(false)
	desc += "Type: %s\n" % type.capitalize()
	if type == "weapon":
		desc += "Damage: %s (%s)\n" % [item.get("damage", "1d4"), item.get("damage_type", "bludgeoning")]
		desc += "Ability: %s\n" % item.get("ability", "STR")
		desc += "Range: %s hex(es)\n" % item.get("range", 1)
	elif type == "armor":
		desc += "Base AC: %s\n" % item.get("ac", 10)
		desc += "Armor Type: %s\n" % item.get("armor_type", "light").capitalize()
		if item.get("stealth_disadvantage", false):
			desc += "Stealth Check: Disadvantage\n"
	elif type == "shield":
		desc += "AC Bonus: +%s\n" % item.get("ac_bonus", 2)
	desc += "[/color]"
	
	item_desc_label.text = desc
	_update_buy_button_state()


func _update_buy_button_state() -> void:
	if active_character == null or selected_item_idx < 0:
		btn_buy.disabled = true
		return

	var item: Dictionary = items_data[selected_item_idx]
	var cost := _purchase_price(item)

	if active_character.inventory.gold < cost:
		btn_buy.disabled = true
		btn_buy.text = "Need %d more gp" % (cost - active_character.inventory.gold)
	elif active_character.inventory.backpack.size() >= Inventory.MAX_BACKPACK_SIZE:
		btn_buy.disabled = true
		btn_buy.text = "Pack is full"
	else:
		btn_buy.disabled = false
		btn_buy.text = "Buy for %d gp" % cost


func _update_rest_button_label() -> void:
	if active_character == null:
		btn_rest.disabled = true
		return
		
	var player_count := PlayerManager.get_player_count()
	var total_cost := player_count * TAVERN_REST_COST
	btn_rest.text = "Rest at Tavern (%d gp total)" % total_cost

	var needs_healing := false
	for i in player_count:
		var char_data: Character = PlayerManager.get_player(i).get("character")
		if char_data != null and char_data.current_hp < char_data.max_hp:
			needs_healing = true
			break
	
	if active_character.inventory.gold < total_cost:
		btn_rest.disabled = true
	elif not needs_healing:
		btn_rest.disabled = true
		btn_rest.text = "Rest at Tavern (Already Full HP)"
	else:
		btn_rest.disabled = false


func _on_buy_pressed() -> void:
	if active_character == null or selected_item_idx < 0: return

	var item: Dictionary = items_data[selected_item_idx]
	var item_id: String = item.get("id", "")
	var command := PlayerCommand.inventory_buy(active_player_index, item_id)
	if command == null or not _is_buyable_item(item):
		return
	item_id = str(command.payload["item_id"])
	var cost := _purchase_price(item)

	# Add the item before charging so a failed inventory mutation cannot consume gold.
	if active_character.inventory.gold < cost: return
	if not active_character.inventory.add_item(item_id):
		return
	active_character.inventory.gold -= cost

	# Print success log to overworld HUD
	var parent_node = host if is_instance_valid(host) else get_parent()
	if parent_node != null:
		var hud = parent_node.get("hud")
		if hud != null and hud.has_method("add_log"):
			var item_name: String = item.get("name", item_id)
			hud.add_log("[color=green]%s bought %s for %d gold.[/color]" % [active_character.character_name, item_name, cost])

	print("[Shop] %s bought %s. Gold remaining: %d" % [active_character.character_name, item_id, active_character.inventory.gold])
	
	_update_player_data()


func _refresh_sell_choices() -> void:
	if sell_selector == null: return
	sell_selector.clear()
	if active_character != null:
		for record in active_character.inventory.backpack_instances():
			var item := DataLoader.get_item(str(record["definition_id"]))
			if not _is_buyable_item(item) or item.get("quest_item", false): continue
			sell_selector.add_item("%s — %d gp" % [InventoryCopies.display_name(record, sell_selector.item_count + 1), int(item["value"]) / 2])
			sell_selector.set_item_metadata(sell_selector.item_count - 1, record["instance_id"])
	if pack_list != null:
		pack_list.clear()
		for i in sell_selector.item_count:
			pack_list.add_item(sell_selector.get_item_text(i))
		if sell_selector.item_count > 0:
			sell_selector.select(0)
			pack_list.select(0)
	_update_sell_button()


func _update_sell_button() -> void:
	btn_sell.disabled = sell_selector.item_count == 0 or sell_selector.selected < 0
	if btn_sell.disabled:
		btn_sell.text = "Nothing to sell" if sell_selector.item_count == 0 else "Sell"
		return
	var record := active_character.inventory.get_instance(str(sell_selector.get_item_metadata(sell_selector.selected))) if active_character != null else {}
	btn_sell.text = "Sell for %d gp" % (int(DataLoader.get_item(str(record.get("definition_id", ""))).get("value", 0)) / 2)


func _on_sell_pressed() -> void:
	if active_character == null or sell_selector.selected < 0: return
	var id := str(sell_selector.get_item_metadata(sell_selector.selected))
	var record := active_character.inventory.get_instance(id)
	if record.is_empty(): return
	var item := DataLoader.get_item(str(record["definition_id"]))
	if not _is_buyable_item(item) or item.get("quest_item", false): return
	if active_character.inventory.remove_exact(id, "sale").is_empty(): return
	active_character.inventory.gold += int(item["value"]) / 2
	_update_player_data()


func _on_rest_pressed() -> void:
	if active_character == null or not authored_offer.is_empty() or btn_rest.disabled: return
	var command := PlayerCommand.inventory_rest()
	if command == null:
		return

	var player_count := PlayerManager.get_player_count()
	var total_cost := player_count * TAVERN_REST_COST

	active_character.inventory.gold -= total_cost
	
	# Heal all players and reset stats/spells/uses
	for i in player_count:
		var char_data: Character = PlayerManager.get_player(i).get("character")
		if char_data != null:
			char_data.current_hp = char_data.max_hp
			char_data.is_alive = true
			# Reset features
			for f_id in char_data.feature_uses:
				for f in char_data.features:
					if f.get("id", "") == f_id:
						char_data.feature_uses[f_id] = f.get("uses", 1)
						break
			# Reset spell slots
			char_data._update_spell_slots()
	var messenger_notifications := GameManager.advance_campaign_time(28800)

	var parent_node = host if is_instance_valid(host) else get_parent()
	if parent_node != null:
		if parent_node.has_method("report_animal_messenger_notifications"):
			parent_node.call("report_animal_messenger_notifications", messenger_notifications)
		var hud = parent_node.get("hud")
		if hud != null and hud.has_method("add_log"):
			hud.add_log("[color=green]Party rested at the Tavern. HP, spell slots, and feature uses fully restored![/color]")

	print("[Shop] Party rested. Restored all resources.")
	_update_player_data()


func _on_close_pressed() -> void:
	closed.emit()
	queue_free()

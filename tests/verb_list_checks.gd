class_name VerbListChecks
extends RefCounted

## UI direction step 1 (docs/planning/ui-direction.md): the verb list.
## Protects the parts most likely to break: one live list, number keys skip
## greyed rows, a board click while a list is open only closes it, and the
## target-first attack really hands the engine the click on that creature.

class VerbHud extends CombatHUD:
	func _request_popup_choice(_prompt: String, options: Array[String], _labels: Dictionary) -> String:
		return options[0] if not options.is_empty() else ""

class VerbBattle extends CombatState:
	func _ready() -> void:
		hud.turn_budget = turn_budget
		hex_grid.hex_clicked.connect(_on_hex_clicked)

	func _end_active_turn() -> void:
		pass


static func run(host: Node, check: Callable) -> void:
	_pure(check)
	_pieces_pure(check)
	await _widget(host, check)
	await _wire(host, check)
	await _combat(host, check)
	await _modals(host, check)


static func _pure(check: Callable) -> void:
	check.call(CombatVerbs.clean_label("Extinguish Torch [copy_7] (Action) [Unavailable]") == "Extinguish Torch", "Verb list: old list labels lose copy ids and cost suffixes")
	check.call(CombatVerbs.bracket_reason("Shield (Lvl 1) — Wizard (INT) [Reaction only]") == "Reaction only", "Verb list: a greyed spell keeps its reason")
	check.call(CombatVerbs.spell_detail({"level": 1, "_spell_payment_kind": "slot", "_spell_slot_pool_id": "pact"}) == "1st Pact slot", "Verb list: spell rows say which slot pays")
	check.call(CombatVerbs.cost_group("bonus_action") == "bonus" and CombatVerbs.cost_group("magic_action") == "action", "Verb list: costs file under the right coin")
	var friendly := ["bless", "guidance", "cure_wounds", "shield_of_faith"].all(func(id): return not CombatVerbs.is_hostile(DataLoader.get_spell(id)))
	var hostile := ["sacred_flame", "guiding_bolt", "hold_person", "fireball"].all(func(id): return CombatVerbs.is_hostile(DataLoader.get_spell(id)))
	check.call(friendly and hostile, "Verb list: enemy lists get attack/save/damage spells and ally lists get the rest, read from spell data")


## Step 2 (table pieces): the card reads slots and resources from data, and the
## map's End button predicts the same seat (and day roll) next_turn() picks.
static func _pieces_pure(check: Callable) -> void:
	var scores := AbilityScores.new()
	for ability in AbilityScores.ABILITIES:
		scores.set_score(ability, 14)
	var cleric := Character.new()
	cleric.initialize("Card cleric", "human", "cleric", scores)
	cleric.level_up()
	cleric.level_up()
	var maximum := int(SpellSlotRules.recovery_maximum(cleric, "ordinary").get("1", 0))
	check.call(maximum > 0 and CharacterCard.slot_line(cleric).begins_with("1st " + "●".repeat(maximum)), "Table pieces: the card shows spell slots as pips per level (%s)" % CharacterCard.slot_line(cleric))
	SpellSlotRules.spend(cleric, "ordinary", 1)
	check.call(CharacterCard.slot_line(cleric).begins_with("1st " + "●".repeat(maximum - 1) + "○"), "Table pieces: a spent slot shows as an empty pip")
	var fighter := Character.new()
	fighter.initialize("Card fighter", "human", "fighter", scores)
	fighter.level_up()
	var with_uses := fighter.features.filter(func(feature): return fighter.feature_uses.get(str(feature.get("id", "")), null) is int)
	check.call(not with_uses.is_empty() and str(with_uses[0].get("name", "")) in CharacterCard.resource_line(fighter), "Table pieces: class resources come from the character's own features and uses (%s)" % CharacterCard.resource_line(fighter))
	check.call(CharacterCard.pips(2, 3) == "●●○", "Table pieces: pips fill from the left")
	var supplies := CharacterCard.supply_line(fighter)
	check.call(supplies.begins_with("Food ") and CharacterCard.hit_dice_text(fighter) == "Hit Dice 2/2", "Travel card: out of combat the card lists supplies and Hit Dice (%s)" % supplies)

	var saved := [PlayerManager.players.duplicate(), PlayerManager.active_player_index, PlayerManager.first_player_index, PlayerManager.current_round]
	var seats: Array[Dictionary] = []
	for index in 3:
		var member := Character.new()
		member.initialize("Seat %d" % index, "human", "fighter", scores)
		seats.append({"name": "Seat %d" % index, "character": member, "joined": true})
	PlayerManager.players.assign(seats)
	PlayerManager.active_player_index = 0
	PlayerManager.first_player_index = 0
	var agrees := true
	for _turn in 4:
		var peek := PlayerManager.peek_next_turn()
		var new_round := PlayerManager.next_turn()
		agrees = agrees and int(peek.index) == PlayerManager.active_player_index and bool(peek.new_round) == new_round
	check.call(agrees, "Table pieces: the map's End button names the seat next_turn() passes to and says when the day ends")
	PlayerManager.players.assign(saved[0])
	PlayerManager.active_player_index = saved[1]
	PlayerManager.first_player_index = saved[2]
	PlayerManager.current_round = saved[3]


## Step 3: the initiative wire. Swaps before round 1 are a drag (or a list) on
## the wire, and only the owner who can swap drags, only onto an ally.
static func _wire(host: Node, check: Callable) -> void:
	var owner := Batch031Checks._character("Wire owner", 30)
	var ally := Batch031Checks._character("Wire ally", 30)
	var renamed: Dictionary = DataLoader.get_feat("alert").duplicate(true)
	renamed.id = "fixture:wire_exchange"
	DataLoader.feats[renamed.id] = renamed
	owner.origin_feat = renamed.id
	var tracker := InitiativeTracker.new()
	tracker.add_combatant("owner", "Wire owner", true, owner, 4, 10)
	tracker.add_combatant("enemy", "Goblin", false, DataLoader.get_monster("goblin").duplicate(true), 10, 10)
	tracker.add_combatant("ally", "Wire ally", true, ally, 17, 10)
	var options := tracker.exchange_options()
	check.call(options.keys() == ["owner"] and options.owner == ["ally"], "Initiative wire: only an owner who can swap is offered, and only with allies (%s)" % str(options))
	var surface := Control.new()
	surface.size = Vector2(1280, 720)
	host.add_child(surface)
	var wire := InitiativeWire.new()
	surface.add_child(wire)
	wire.size = Vector2(900, 120)
	var chosen: Array = []
	var waiter := func(): chosen.append(await wire.request_exchange(tracker, options))
	waiter.call()
	await host.get_tree().process_frame
	var order := wire.shown_entries().map(func(entry): return str(entry.id))
	check.call(order == ["ally", "enemy", "owner"] and wire._start.visible, "Initiative wire: before round 1 the wire shows the order round 1 will run, with Start")
	var entries := wire.shown_entries()
	check.call(wire._drag_from(Vector2.ZERO, entries[0]) == null and not wire._can_drop_on(Vector2.ZERO, {"initiative_owner": "owner"}, entries[1]), "Initiative wire: an ally without the feat doesn't drag, and nobody drops onto a monster")
	wire._drop_on(Vector2.ZERO, {"initiative_owner": "owner"}, entries[0])
	await host.get_tree().process_frame
	check.call(chosen.size() == 1 and chosen[0] == {"owner": "owner", "target": "ally"} and not wire._start.visible, "Initiative wire: dropping the owner onto an ally asks for that swap")
	chosen.clear()
	waiter.call()
	await host.get_tree().process_frame
	wire._on_medallion_clicked(owner, wire._entry("owner"))
	var list := VerbList.live
	check.call(list != null and str(list.rows[0].label) == "Swap with Wire ally", "Initiative wire: clicking (or Enter on) the owner lists allies to swap with")
	if list != null:
		list.choose(0)
	await host.get_tree().process_frame
	check.call(chosen.size() == 1 and chosen[0] == {"owner": "owner", "target": "ally"}, "Initiative wire: picking from that list asks for the same swap")
	chosen.clear()
	waiter.call()
	await host.get_tree().process_frame
	wire._start.pressed.emit()
	await host.get_tree().process_frame
	check.call(chosen.size() == 1 and chosen[0] == {}, "Initiative wire: Start ends the swaps")
	var token := tracker.begin_exchange("owner")
	tracker.settle_exchange(token, {}, false)
	check.call(tracker.exchange_options().is_empty(), "Initiative wire: an owner offered once isn't offered again")
	VerbList.close_live()
	surface.queue_free()
	await host.get_tree().process_frame


static func _key(list: VerbList, keycode: int) -> void:
	var event := InputEventKey.new()
	event.keycode = keycode
	event.pressed = true
	list._input(event)


static func _widget(host: Node, check: Callable) -> void:
	var surface := Control.new()
	surface.size = Vector2(1280, 720)
	host.add_child(surface)
	var ran: Array[int] = []
	var previews: Array[String] = []
	var rows: Array[Dictionary] = [
		{"label": "First", "run": func(): ran.append(1)},
		{"label": "Greyed", "disabled": true, "reason": "not now", "run": func(): ran.append(2)},
		{"label": "Third", "run": func(): ran.append(3), "preview": func(): previews.append("on"), "unpreview": func(): previews.append("off")},
	]
	var list := VerbList.open(surface, "Goblin", "15 ft", rows, Vector2(400, 300))
	_key(list, KEY_2)
	check.call(ran.is_empty() and VerbList.live == list, "Verb list: a number key on a greyed row does nothing and keeps the list open")
	_key(list, KEY_3)
	check.call(ran == [3] and VerbList.live == null, "Verb list: a number key runs that row and closes the list")
	var first := VerbList.open(surface, "One", "", rows, Vector2(400, 300))
	first._start_preview(2)
	var second := VerbList.open(surface, "Two", "", rows, Vector2(1270, 300))
	check.call(VerbList.live == second and first.is_queued_for_deletion() and previews == ["on", "off"], "Verb list: opening a second list closes the first and ends its preview")
	check.call(second.position.x + second.size.x <= 1280.0 and second.position.x >= 0.0, "Verb list: a list opened near the right edge flips to stay on screen")
	_key(second, KEY_ESCAPE)
	check.call(VerbList.live == null and ran == [3], "Verb list: Esc closes without running anything")
	surface.queue_free()
	await host.get_tree().process_frame


static func _tile(battle: CombatState, coord: Vector2i) -> void:
	var tile := HexTile.new()
	tile.coord = coord
	tile.is_visible = true
	tile.is_revealed = true
	battle.hex_grid.add_tile(tile)


static func _enemy(battle: CombatState, id: String, coord: Vector2i) -> Dictionary:
	var enemy := DataLoader.get_monster("goblin").duplicate(true)
	enemy.merge({"id": id, "name": id, "hex_position": coord, "is_alive": true, "current_hp": 100, "max_hp": 100, "armor_class": 1, "reaction_available": true}, true)
	battle.monster_entities.append(enemy)
	return enemy


static func _combat(host: Node, check: Callable) -> void:
	var prior := [GameManager.current_state, GameManager.transition_context, GameManager.test_mode, CombatAction.active_turn_serial, CombatVerbs.open_in_tests]
	GameManager.current_state = GameManager.GameState.COMBAT
	GameManager.transition_context = {}
	GameManager.test_mode = true
	CombatVerbs.open_in_tests = true
	var actor := Batch031Checks._character("Verb fighter", 40)
	var battle: CombatState = preload("res://scenes/combat.tscn").instantiate()
	battle.set_script(VerbBattle)
	battle.get_node("CombatHUD").set_script(VerbHud)
	host.add_child(battle)
	for x in range(8): _tile(battle, Vector2i(x, 0))
	var near := _enemy(battle, "Near goblin", Vector2i(1, 0))
	var far := _enemy(battle, "Far goblin", Vector2i(6, 0))
	CombatPerception.configure_ambient_light(battle.hex_grid, "bright")
	var entry := {"character": actor, "name": actor.character_name, "hex_position": Vector2i.ZERO}
	battle.player_entities.assign([entry])
	battle.active_character = actor
	battle.active_combatant = {"entity": actor, "is_player": true}
	battle.current_player_idx = 0
	battle.remaining_speed = 6.0
	battle._reset_turn_action_economy()
	actor.inventory.unequip(Inventory.Slot.WEAPON)
	actor.inventory.unequip(Inventory.Slot.OFFHAND)
	battle.hud.update_hud(actor, battle.tracker)
	battle._highlight_reachable()

	var hud: CombatHUD = battle.hud
	var board_box := battle.get_node("Board3DLayer/Board3DViewportContainer") as SubViewportContainer
	check.call(board_box.mouse_filter != Control.MOUSE_FILTER_IGNORE, "3D board: the viewport container takes mouse input, or no click or hover ever reaches the board")
	check.call(hud.coin_tray != null and hud.coin_tray.visible and not hud.action_panel.visible, "Verb list: combat shows the coin tray instead of the old button grid")
	var shell := hud.get_node("Root") as VttShell
	shell._process(0.0)
	check.call(shell.card.character == actor and shell.card.movement.y > 0 and shell.card.is_ancestor_of(hud.coin_tray), "Table pieces: the card shows the actor with movement and carries the coins")
	check.call(not shell.activity_panel.visible and not shell.allows_world_point(shell.card.get_global_rect().get_center()), "Table pieces: the journal starts closed and the card blocks board clicks under it")
	battle.tracker.clear()
	battle.tracker.add_combatant("actor", actor.character_name, true, actor, 15, 10)
	battle.tracker.add_combatant(str(near.id), str(near.name), false, near, 12, 10)
	battle.tracker.add_combatant(str(far.id), str(far.name), false, far, 8, 10)
	battle.tracker.active_index = 0
	shell._process(0.0)
	shell.wire._process(0.0)
	var hung := shell.wire.find_children("*", "PartyMedallion", true, false)
	check.call(shell.wire.tracker == battle.tracker and not shell.party_list.visible and hung.size() == 1 and hung[0].character == actor and hung[0].is_current, "Initiative wire: in combat the party hangs on the wire (actor current) and the left column hides")
	check.call(shell.wire._slots.size() == 3 and not shell._context.visible and shell.framing_rect().position.y >= shell.wire.position.y + shell.wire.size.y, "Initiative wire: every combatant hangs on the wire, the top bar is gone and the board frames below the wire")
	var other := Batch031Checks._character("Card ally", 30)
	shell.inspect(other)
	shell._process(0.0)
	check.call(shell.card.character == other and shell.card.viewing_other and shell.card.movement.y < 0, "Table pieces: clicking a medallion shows that character on the card, look only")
	shell.inspect(null)
	shell._process(0.0)
	check.call(shell.card.character == actor and not shell.card.viewing_other, "Table pieces: back returns the card to whoever is acting")
	shell.inspect(other)
	shell.active_character = other
	shell._process(0.0)
	shell.active_character = actor
	shell._process(0.0)
	check.call(shell.card.character == actor, "Table pieces: a new actor clears a look-only card")
	var unarmed := CombatAction.unarmed_attack_profile(actor)
	var odds := CombatVerbs.hit_estimate(actor, unarmed, {"armor_class": 30})
	var easy := CombatVerbs.hit_estimate(actor, unarmed, {"armor_class": 1})
	check.call(int(odds.need) == 20 and int(odds.chance) == 5 and int(easy.need) == 2 and int(easy.chance) == 95, "Hit odds: a nat 20 always hits and a nat 1 always misses (%s / %s)" % [odds, easy])
	var mid := CombatVerbs.hit_estimate(actor, unarmed, {"armor_class": 15})
	check.call(int(mid.ac) == 15 and int(mid.need) == 15 - int(mid.bonus) and int(mid.chance) == (21 - int(mid.need)) * 5, "Hit odds: need = AC − attack bonus, chance counts the d20 faces (%s)" % mid)
	check.call(" hits on " in str(CombatVerbs.attack_row(battle, near, near.hex_position).detail), "Hit odds: the Attack row shows the roll needed")
	var far_row := CombatVerbs.attack_row(battle, far, far.hex_position)
	check.call(far_row.disabled and "out of reach" in str(far_row.reason), "Verb list: Attack on a creature out of reach is greyed with the reason")
	var action_rows := CombatVerbs.coin_rows(battle, "action")
	check.call(not action_rows.is_empty() and str(action_rows[0].label) == "Attack…", "Verb list: the Action coin starts with Attack")
	check.call(CombatVerbs.coin_rows(battle, "bonus").all(func(row): return str(row.get("cost", "bonus")) == "bonus"), "Verb list: the Bonus coin lists only bonus-action verbs")

	await battle._on_hex_clicked(Vector2i.ZERO)
	var self_list := VerbList.live
	check.call(self_list != null and self_list.rows.any(func(row): return str(row.label) == "Dodge"), "Verb list: clicking yourself lists self verbs such as Dodge")
	await battle._on_hex_clicked(Vector2i(3, 0))
	check.call(VerbList.live == null and entry.hex_position == Vector2i.ZERO, "Verb list: a board click while a list is open only closes it")

	await battle._on_hex_clicked(near.hex_position)
	var target_list := VerbList.live
	check.call(target_list != null and str(target_list.rows[0].label).begins_with("Attack") and not target_list.rows[0].disabled, "Verb list: clicking an adjacent enemy offers Attack first")
	if target_list != null:
		var before := int(near.current_hp)
		target_list.choose(0)
		for _frame in 240:
			if battle.pending_action_type.is_empty() and not battle.resolving_player_action and not battle.turn_budget.can_spend("action"):
				break
			await host.get_tree().process_frame
		check.call(not battle.turn_budget.can_spend("action") and battle.pending_action_type.is_empty(), "Verb list: choosing Attack resolves the attack on that creature and spends the Action")
		check.call(int(near.current_hp) <= before and int(far.current_hp) == 100, "Verb list: the attack lands on the clicked creature, not another")

	VerbList.close_live()
	CombatVerbs._tab_target_id = ""
	CombatVerbs.cycle(battle, 1, false)
	var first_tab := CombatVerbs._tab_target_id
	var first_open := VerbList.live != null
	CombatVerbs.cycle(battle, 1, false)
	var second_tab := CombatVerbs._tab_target_id
	CombatVerbs.cycle(battle, 1, false)
	check.call(first_open and first_tab == str(near.id) and second_tab == str(far.id) and CombatVerbs._tab_target_id == str(near.id) and VerbList.live != null, "Tab: cycles enemies nearest first, wraps around, and opens each one's list (%s, %s)" % [first_tab, second_tab])
	CombatVerbs.cycle(battle, -1, false)
	check.call(CombatVerbs._tab_target_id == str(far.id), "Tab: stepping back goes the other way")
	var mate := Batch031Checks._character("Tab ally", 30)
	battle.player_entities.append({"character": mate, "name": mate.character_name, "hex_position": Vector2i(0, 1)})
	CombatVerbs.cycle(battle, 1, true)
	shell._process(0.0)
	var looked := shell.card.character
	CombatVerbs.cycle(battle, 1, true)
	shell._process(0.0)
	check.call(looked == mate and shell.card.character == actor and not shell.card.viewing_other, "Shift+Tab: steps the card through the party and back to the actor")
	VerbList.close_live()
	battle.queue_free()
	await host.get_tree().process_frame
	GameManager.current_state = prior[0]
	GameManager.transition_context = prior[1]
	GameManager.test_mode = prior[2]
	CombatAction.active_turn_serial = prior[3]
	CombatVerbs.open_in_tests = prior[4]


## Step 5 (modals on paper): sheet pages, the shared paper look, rest and Hit
## Dice dialogs, shop shoppers and pack, roster seat buttons.
static func _modals(host: Node, check: Callable) -> void:
	check.call(PaperTheme.ink_for(UiThemeProfile.current().color("text/primary")) == PaperTheme.INK and PaperTheme.ink_for(UiThemeProfile.current().color("state/danger")) == PaperTheme.RED_INK and PaperTheme.ink_for(UiThemeProfile.current().color("state/success")) == PaperTheme.GREEN_INK, "Modals: light text meant for dark panels becomes ink on paper, danger red ink, success green ink")
	check.call(PaperTheme.ink_bbcode("a [color=orange]b[/color]") == "a [color=#%s]b[/color]" % PaperTheme.RED_INK.to_html(false), "Modals: BBCode colours in code-built text become ink too")

	var scores := AbilityScores.new()
	for ability in AbilityScores.ABILITIES:
		scores.set_score(ability, 14)
	var fighter := Character.new()
	fighter.initialize("Sheet fighter", "human", "fighter", scores)
	fighter.level_up()
	CharacterSheet.show_sheet(fighter)
	await host.get_tree().process_frame
	var stats := CharacterSheet.page_sections("stats")
	var growth := CharacterSheet.page_sections("growth")
	var revival := CharacterSheet._content.find_child("RevivalWillingness", true, false) as Control
	var grid := CharacterSheet._content.find_child("AbilityGrid", true, false) as GridContainer
	check.call(CharacterSheet.page == "stats" and not stats.is_empty() and stats.all(func(node): return node.visible) and growth.all(func(node): return not node.visible), "Modals: the sheet opens on Stats with the other pages hidden")
	check.call(grid != null and grid.get_child_count() == 6 and grid.get_index() < 4, "Modals: ability scores and saves are six cells near the top of Stats (above the fold)")
	CharacterSheet.show_page("growth")
	check.call(revival != null and revival.visible and stats.all(func(node): return not node.visible), "Modals: the Growth page holds the standing choices and hides Stats")
	var key := InputEventKey.new()
	key.keycode = KEY_2
	key.pressed = true
	CharacterSheet._unhandled_input(key)
	check.call(CharacterSheet.page == "gear" and CharacterSheet.page_sections("gear").all(func(node): return node.visible), "Modals: number keys switch sheet pages")
	CharacterSheet._populate(fighter)
	check.call(CharacterSheet.page == "gear" and CharacterSheet.page_sections("stats").all(func(node): return not node.visible), "Modals: a sheet refresh (a choice taken) stays on the open page")
	var paper_content := CharacterSheet._layer.get_children().filter(func(node): return node is CenterContainer)[0] as Control
	check.call(paper_content.theme == PaperTheme.theme() and paper_content.find_children("*", "GrimoireFrame", true, false).is_empty(), "Modals: the sheet is laid on paper with no gold frame")
	CharacterSheet.close_sheet()
	check.call(CharacterSheet.page == "stats", "Modals: the sheet reopens on Stats")
	CharacterSheet.teardown_for_tests()

	var picked := {"choice": "unset"}
	var opened := RestRules.open_rest_choice_dialog(host, func(choice: String): picked.choice = choice)
	var rest_modal: Control = opened.get("modal")
	await host.get_tree().process_frame
	var rest_text := ""
	for label in rest_modal.find_children("*", "Label", true, false):
		rest_text += label.text
	check.call(rest_modal.find_child("BtnShortRest", true, false) != null and not rest_text.contains("advances campaign time") and rest_modal.find_children("*", "ModalSurface", true, false).size() == 1, "Modals: the rest choice is two buttons on a paper sheet, without the rules paragraph")
	(rest_modal.get_meta("btn_cancel") as Button).pressed.emit()
	check.call(picked.choice == "" and not RestRules.is_rest_window_open(), "Modals: Not now closes the rest choice without resting")
	await host.get_tree().process_frame

	fighter.current_hp = 1
	var pool_before := HitDiceRules.remaining_pool(fighter, "fighter")
	RestRules.begin_hit_dice_spending([fighter], host)
	var dice_modal: Node = RestRules._active_hit_dice_modal
	var dice: Array = dice_modal.find_children("SpendHitDie_fighter*", "Button", true, false) if dice_modal != null else []
	check.call(pool_before >= 2 and dice.size() == pool_before, "Modals: Hit Dice show one die per remaining die (%d of %d)" % [dice.size(), pool_before])
	if dice.size() >= 2:
		(dice[dice.size() - 1] as Button).pressed.emit()
		check.call(HitDiceRules.remaining_pool(fighter, "fighter") == pool_before - 1, "Modals: clicking any die of a pool spends one die from it")
	RestRules._finish_hit_dice_queue()
	await host.get_tree().process_frame

	PlayerManager.reset()
	var poor := Character.new()
	poor.initialize("Poor shopper", "human", "fighter", scores)
	poor.inventory.gold = 0
	var rich := Character.new()
	rich.initialize("Rich shopper", "human", "fighter", scores)
	rich.inventory.gold = 500
	for buyer in [poor, rich]:
		PlayerManager.set_player_character(PlayerManager.add_player(buyer.character_name), buyer)
	PlayerManager.active_player_index = 0
	var shop := (load("res://scenes/ui/shop.tscn") as PackedScene).instantiate() as ShopUI
	host.add_child(shop)
	await host.get_tree().process_frame
	check.call(shop.shopper_buttons.size() == 2 and not shop.player_selector.visible and shop.shopper_buttons[0].button_pressed, "Modals: shoppers are one button per seat, not a dropdown")
	check.call(shop.btn_buy.disabled and shop.btn_buy.text.begins_with("Need "), "Modals: a buy you can't afford says how much gold is missing")
	shop.shopper_buttons[1].pressed.emit()
	check.call(shop.active_character == rich and shop.shopper_buttons[1].button_pressed and not shop.shopper_buttons[0].button_pressed and not shop.btn_buy.disabled and shop.btn_buy.text.begins_with("Buy for "), "Modals: pressing a shopper switches the buyer and the buy button")
	check.call(shop.pack_list.item_count == shop.sell_selector.item_count, "Modals: the shopper's pack list mirrors what can be sold")
	shop.queue_free()
	PlayerManager.reset()

	var roster := CompanionRosterPanel.new()
	var seats := OptionButton.new()
	for index in 3:
		seats.add_item("Seat %d" % (index + 1), index)
	var heard := {"index": -1}
	seats.item_selected.connect(func(index: int): heard.index = index)
	var row := roster._seat_row("Played by seat", seats, true)
	(row.find_child("Seat3", true, false) as Button).pressed.emit()
	check.call(seats.selected == 2 and heard.index == 2 and not seats.visible, "Modals: a roster seat button drives the seat choice it replaces")
	var solo := OptionButton.new()
	solo.add_item("Seat 1", 0)
	var solo_row := roster._seat_row("Played by seat", solo, false)
	check.call(not solo_row.visible, "Modals: with one seat there is no seat choice to show")
	solo_row.free()
	row.free()
	roster.free()
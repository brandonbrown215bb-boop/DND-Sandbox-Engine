extends RefCounted

const Controls = preload("res://tests/step26_checks.gd")
const Fall = preload("res://tests/step27_checks.gd")

static func run(host: Node, check: Callable) -> void:
	var prior := [GameManager.current_state, GameManager.transition_context, GameManager.test_mode, CombatAction.active_turn_serial]
	GameManager.current_state = GameManager.GameState.COMBAT
	GameManager.transition_context = {}
	GameManager.test_mode = true
	var battle: CombatState = preload("res://scenes/combat.tscn").instantiate()
	battle.set_script(Controls.MovementBattle)
	host.add_child(battle)
	battle.hud.action_selected.connect(battle._on_hud_action)
	for x in range(17):
		for y in range(-2, 3): Controls._tile(battle, Vector2i(x, y))
	CombatPerception.configure_ambient_light(battle.hex_grid, "bright")
	var actor := ConversionBatch002Checks.actor("Step 29 caster", "wizard", 5)
	var watcher := ConversionBatch002Checks.actor("Step 29 other seat", "wizard", 5)
	for pc in [actor, watcher]:
		pc.max_hp = 500
		pc.current_hp = 500
		pc.inventory.unequip(Inventory.Slot.WEAPON)
		pc.inventory.unequip(Inventory.Slot.OFFHAND)
	battle.player_entities.assign([
		{"character":actor, "hex_position":Vector2i(1, 0), "owner_player_index":0},
		{"character":watcher, "hex_position":Vector2i(4, 0), "owner_player_index":1},
	])
	var enemy := Controls._enemy(battle, "Step 29 enemy", Vector2i(2, 0))
	enemy.current_hp = 500
	enemy.max_hp = 500
	enemy.spells = [{"id":"magic_missile"}]
	var attack: Dictionary = enemy.attacks[0]
	attack["attack_bonus_override"] = 100
	attack["damage"] = "4"
	await _rebuke(battle, actor, enemy, check)
	await _counter_and_shield(battle, actor, watcher, enemy, check)
	await _area_and_monster(battle, actor, watcher, enemy, check)
	await _fall(battle, actor, watcher, enemy, check)
	battle.queue_free()
	await host.get_tree().process_frame
	GameManager.current_state = prior[0]
	GameManager.transition_context = prior[1]
	GameManager.test_mode = prior[2]
	CombatAction.active_turn_serial = prior[3]


static func _permission(actor: Character, spells: Array) -> void:
	actor.known_spells.assign(spells)
	actor.features.assign([
		{"id":"fixture:step29_spellcasting", "effects":[{"type":"always_prepared_spells", "spells":spells, "ability":"INT"}]},
		{"id":"fixture:step29_innate", "effects":[{"type":"spell_free_cast", "spells":spells, "ability":"CHA", "uses":8}]},
	])


# Drive the real ConfirmationDialog and source picker. Emit a stale duplicate
# input as well, while the same control is still visible.
static func _respond(battle: CombatState, action: Callable, title: String, answer: String, payment_text: String = "", before_payment: Callable = Callable()) -> Array:
	var state := {"done":false, "selected_payment":false}
	var run := func():
		await action.call()
		state.done = true
	GameManager.test_mode = false
	run.call()
	var seen := []
	for frame in range(600):
		if state.done: break
		for child in battle.hud.get_children():
			if not child is Window or not child.visible or child.is_queued_for_deletion(): continue
			if child is ConfirmationDialog:
				seen.append(str(child.dialog_text))
				if title in child.dialog_text and answer != "decline":
					child.confirmed.emit()
					child.confirmed.emit()
				else:
					child.canceled.emit()
			elif child is PopupMenu and "choose a source and payment" in child.title:
				if answer == "cancel":
					child.hide()
					continue
				if before_payment.is_valid(): before_payment.call()
				for index in child.item_count:
					if payment_text in child.get_item_text(index):
						state.selected_payment = true
						child.id_pressed.emit(child.get_item_id(index))
						child.hide()
						break
				if child.visible: child.hide()
		await battle.get_tree().process_frame
	GameManager.test_mode = true
	assert(state.done, "Step 29 combat command did not resume")
	if answer in ["accept", "stale"]: assert(state.selected_payment, "Step 29 did not select " + payment_text)
	return seen


static func _rebuke(battle: CombatState, actor: Character, enemy: Dictionary, check: Callable) -> void:
	_permission(actor, ["hellish_rebuke"])
	actor.spell_slots = {"1":4}
	actor.pact_spell_slots = {"2":2}
	var attack := battle._execute_monster_attack.bind(enemy, actor.character_name, 0)
	var hp := actor.current_hp
	var enemy_hp := int(enemy.current_hp)
	seed(3929)
	var seen := await _respond(battle, attack, "Hellish Rebuke", "accept", "Pact Magic level 2")
	var hit := battle.last_monster_weapon_attack_result
	check.call(seen.size() == 1 and actor.current_hp == hp - int(hit.get("damage", 0)) and actor.current_hp < hp and enemy.current_hp < enemy_hp and not actor.reaction_available and actor.pact_spell_slots["2"] == 1 and actor.spell_slots["1"] == 4, "Step 29 actual weapon damage offers Seat 1 Rebuke once and pays only the selected Pact slot")
	enemy.spells = [{"id":"magic_missile", "at_will":true}]
	var missile := battle._execute_monster_spell.bind(enemy, actor.character_name, "magic_missile")
	for answer in ["decline", "cancel", "stale"]:
		actor.reaction_available = true
		hp = actor.current_hp
		enemy_hp = enemy.current_hp
		var move := func(): enemy.hex_position = Vector2i(14, 0)
		seen = await _respond(battle, missile, "Hellish Rebuke", answer, "Ordinary level 1", move if answer == "stale" else Callable())
		check.call(seen.size() == 1 and hp - actor.current_hp in range(6, 16) and enemy.current_hp == enemy_hp and actor.reaction_available and actor.spell_slots["1"] == 4 and actor.pact_spell_slots["2"] == 1, "Step 29 %s Rebuke resumes exactly one real Magic Missile and preserves all reaction payments" % answer)
	enemy.hex_position = Vector2i(2, 0)
	for refusal in ["blinded", "Silence", "reaction spent", "range"]:
		actor.reaction_available = refusal != "reaction spent"
		if refusal == "blinded": actor.add_condition("blinded", 20)
		if refusal == "range": enemy.hex_position = Vector2i(14, 0)
		if refusal == "Silence":
			enemy.hex_position = Vector2i(8, 0)
			var zones := battle._spell_zones()
			SharedZones.bind(zones)
			zones.active_spell_zones["step29_silence"] = {"shared_zone":true, "spell_id":"silence", "coords":[battle.player_entities[0].hex_position]}
		hp = actor.current_hp
		seen = await _respond(battle, missile, "Hellish Rebuke", "decline")
		check.call(seen.is_empty() and hp - actor.current_hp in range(6, 16) and actor.spell_slots["1"] == 4, "Step 29 real spell damage omits Rebuke with %s" % refusal)
		if refusal == "blinded": actor.remove_condition("blinded")
		if refusal == "Silence":
			battle._spell_zones().active_spell_zones.erase("step29_silence")
			enemy.hex_position = Vector2i(2, 0)
	enemy.hex_position = Vector2i(2, 0)
	actor.reaction_available = true


static func _counter_and_shield(battle: CombatState, actor: Character, watcher: Character, enemy: Dictionary, check: Callable) -> void:
	_permission(actor, ["shield"])
	_permission(watcher, ["counterspell"])
	actor.spell_slots = {"1":2}
	actor.pact_spell_slots.clear()
	watcher.spell_slots = {"3":4, "4":2}
	var missile := battle._execute_monster_spell.bind(enemy, actor.character_name, "magic_missile")
	enemy.saving_throw_bonuses = {"CON":-100}
	for paid in [true, false]:
		enemy.spells = [{"id":"magic_missile", "at_will":not paid, "slot_level":1}]
		enemy.spell_slots = {"1":1 if paid else 0}
		watcher.reaction_available = true
		var hp := actor.current_hp
		var before := int(watcher.spell_slots["4"])
		var seen := await _respond(battle, missile, "Counterspell", "accept", "Ordinary level 4")
		check.call(seen.any(func(title): return "Counterspell" in title) and actor.current_hp == hp and enemy.spell_slots["1"] == (1 if paid else 0) and watcher.spell_slots["4"] == before - 1 and watcher.spell_slots["3"] == 4 and not watcher.reaction_available, "Step 29 Counterspell spends the selected level 4 slot once and interrupts %s Magic Missile" % ("and refunds slotted" if paid else "at-will"))
	for answer in ["decline", "cancel", "stale", "accept", "componentless", "unseen", "spent"]:
		watcher.reaction_available = answer != "spent"
		if answer == "unseen": watcher.add_condition("blinded", 20)
		battle.player_entities[1].hex_position = Vector2i(4, 0)
		enemy.saving_throw_bonuses = {"CON":100 if answer == "accept" else -100}
		enemy.spells = [{"id":"magic_missile"}]
		if answer == "componentless": enemy.spells[0]["components"] = []
		enemy.spell_slots = {"1":1}
		var hp := actor.current_hp
		var before := int(watcher.spell_slots["3"])
		var move := func(): battle.player_entities[1].hex_position = Vector2i(15, 0)
		var eligible: bool = answer not in ["componentless", "unseen", "spent"]
		var dice: Array[int] = []
		var count_dice := func(d):
			if d.sides == 4: dice.append(int(d.total))
		Dice.dice_rolled.connect(count_dice)
		var seen := await _respond(battle, missile, "Counterspell", answer if eligible else "decline", "Ordinary level 3", move if answer == "stale" else Callable())
		Dice.dice_rolled.disconnect(count_dice)
		var offered := seen.any(func(title): return "Counterspell" in title)
		var damage := int(dice.reduce(func(sum, die): return sum + die + 1, 0))
		check.call(offered == eligible and dice.size() == 3 and hp - actor.current_hp == damage and enemy.spell_slots["1"] == 0 and watcher.spell_slots["3"] == before - int(answer == "accept") and watcher.reaction_available == (answer not in ["accept", "spent"]), "Step 29 %s Counterspell lets one real cast settle with the right costs" % answer)
		if answer == "unseen": watcher.remove_condition("blinded")
	watcher.reaction_available = false
	actor.reaction_available = true
	enemy.spells = [{"id":"magic_missile", "at_will":true}]
	var hp := actor.current_hp
	var shield_seen := await _respond(battle, missile, "Shield", "accept", "Ordinary level 1")
	check.call(shield_seen.size() == 1 and actor.current_hp == hp and actor.spell_slots["1"] == 1 and not actor.reaction_available, "Step 29 existing Shield HUD still blocks Magic Missile and spends the defender's slot and Reaction once")


static func _area_and_monster(battle: CombatState, actor: Character, watcher: Character, enemy: Dictionary, check: Callable) -> void:
	_permission(actor, ["fireball"])
	_permission(watcher, ["counterspell"])
	actor.inventory.add_item("component_pouch")
	actor.spell_slots = {"3":2}
	watcher.spell_slots = {"3":2}
	watcher.reaction_available = true
	actor.add_modifier("roll", "save:CON", -100, 20)
	Fall._activate(battle, actor, 0)
	_select_spell(battle, actor, "fireball")
	var counter_seen := await _respond(battle, battle._on_hex_clicked.bind(Vector2i(14, 0)), "Counterspell", "accept", "Ordinary level 3")
	check.call(counter_seen.size() == 1 and actor.spell_slots["3"] == 2 and not battle.turn_budget.action_available and watcher.spell_slots["3"] == 1 and not watcher.reaction_available, "Step 29 the other seat interrupts an empty Fireball from the real spell menu, preserving the original slot and using the Action")
	var lich := DataLoader.get_monster("lich_king").duplicate(true)
	lich.merge({"hex_position":Vector2i(3, 0), "is_alive":true, "current_hp":100, "max_hp":100, "reaction_available":true}, true)
	battle.monster_entities.append(lich)
	Fall._activate(battle, actor, 0)
	_select_spell(battle, actor, "fireball")
	await battle._on_hex_clicked(Vector2i(14, 0))
	check.call(int(SharedActorAction.resource_snapshot(lich._action_actor).get("lich_king:protective_magic", -1)) == 2 and not lich.reaction_available and actor.spell_slots["3"] == 2 and not battle.turn_budget.action_available, "Step 29 the loaded Lich King pays one Protective Magic use and its Reaction to Counterspell a real player cast")
	battle.monster_entities.pop_back()
	_permission(watcher, ["hellish_rebuke"])
	watcher.spell_slots = {"1":2}
	watcher.reaction_available = true
	battle.player_entities[1].hex_position = Vector2i(7, 0)
	enemy.hex_position = Vector2i(8, 0)
	enemy.spell_slots = {"1":1}
	enemy.spells = [{"id":"hellish_rebuke"}]
	enemy.reaction_available = true
	var actor_hp := actor.current_hp
	var watcher_hp := watcher.current_hp
	var enemy_hp := int(enemy.current_hp)
	Fall._activate(battle, actor, 0)
	_select_spell(battle, actor, "fireball")
	var seen := await _respond(battle, battle._on_hex_clicked.bind(enemy.hex_position), "Hellish Rebuke", "accept", "Ordinary level 1")
	check.call(seen.size() == 1 and actor.spell_slots["3"] == 1 and not battle.turn_budget.action_available and watcher.current_hp < watcher_hp and enemy.current_hp < enemy_hp, "Step 29 one player HUD Fireball pays its Action and slot once and damages both recipients")
	check.call(not watcher.reaction_available and watcher.spell_slots["1"] == 1 and not enemy.reaction_available and enemy.spell_slots["1"] == 0 and actor.current_hp < actor_hp, "Step 29 the other seat and monster each Rebuke the actual area caster using their own Reaction and slot")


static func _select_spell(battle: CombatState, actor: Character, spell_id: String) -> void:
	battle.hud.update_hud(actor, battle.tracker)
	battle.hud._show_spell_selection()
	for index in battle.hud.spells_registered.size():
		var row: Dictionary = battle.hud.spells_registered[index]
		if row.get("id") == spell_id and row.get("_spell_payment_kind") == "slot":
			battle.hud.spell_list.item_selected.emit(index)
			break


static func _fall(battle: CombatState, actor: Character, watcher: Character, enemy: Dictionary, check: Callable) -> void:
	_permission(watcher, ["feather_fall"])
	watcher.inventory = Inventory.new()
	watcher.spell_slots = {"1":2}
	enemy.reaction_available = false
	enemy.hex_position = Vector2i(16, 0)
	battle.player_entities[1].hex_position = Vector2i(0, 0)
	var ledge := Vector2i(12, 0)
	var landing := Vector2i(13, 0)
	var entry := battle.player_entities[0]
	GameManager.transition_context = {"local_room":{"id":"step29", "cells":battle.hex_grid.tiles.keys().map(func(c): return [c.x,c.y]),
		"walls":[], "objects":[], "ceiling_feet":50, "cell_elevations":[{"position":[12,0], "feet":30}], "party_positions":{}}}
	LocalRoomCombat.bind_grid(battle.hex_grid)
	for answer in ["no material", "cancel", "accept"]:
		if answer == "cancel": watcher.inventory.add_item("component_pouch")
		watcher.reaction_available = true
		entry.hex_position = ledge
		entry.altitude_feet = 30
		actor.remove_condition("prone")
		Fall._activate(battle, actor, 0)
		var hp := actor.current_hp
		var dice: Array[int] = []
		var count_dice := func(d):
			if d.sides == 6: dice.append(int(d.total))
		Dice.dice_rolled.connect(count_dice)
		var seen := await _respond(battle, battle._on_hex_clicked.bind(landing), "Feather Fall", answer, "Ordinary level 1")
		Dice.dice_rolled.disconnect(count_dice)
		var protected: bool = answer == "accept"
		var damage := int(dice.reduce(func(sum, die): return sum + die, 0))
		check.call(dice.size() == (0 if protected else 3) and actor.current_hp == hp - damage, "Step 29 the fall rolls exactly its original damage dice once or lands protected")
		check.call(seen.size() == (0 if answer == "no material" else 1) and entry.hex_position == landing and entry.altitude_feet == 0 and (actor.current_hp == hp if protected else hp - actor.current_hp in range(3, 19)) and watcher.spell_slots["1"] == 2 - int(protected) and watcher.reaction_available != protected and not actor.has_condition("feather_falling"), "Step 29 Feather Fall %s at the real ledge 60 feet away and settles one landing" % answer)

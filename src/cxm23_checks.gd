## CXM-23 checks for the combat-side pieces: optional Push, Loading per shot,
## catalog ammunition and creature-authored mastery.
class_name Cxm23Checks
extends RefCounted

class StubHud extends CombatHUD:
	var answer := false
	var asked := 0
	var lines: Array[String] = []
	func request_reaction(_owner_label: String, _reaction_id: String, _detail: String, _decision_prompt: String = "", _ok_title: String = "", _window_title: String = "") -> bool:
		asked += 1
		return answer
	func add_log(msg: String, _publish_activity: bool = true) -> void:
		lines.append(msg)

static func _character(name: String, klass: String, scores_dict: Dictionary = {"STR": 16, "DEX": 14, "CON": 14, "INT": 10, "WIS": 10, "CHA": 10}) -> Character:
	var scores := AbilityScores.new()
	scores.from_dict(scores_dict)
	var c := Character.new()
	c.initialize(name, "human", klass, scores)
	return c

static func run(check: Callable) -> void:
	await _push(check)
	_loading(check)
	_ammunition(check)
	_creature_mastery(check)

static func _push(check: Callable) -> void:
	var fighter := _character("CXM23 Pusher", "fighter")
	var c := CombatState.new()
	var hud := StubHud.new()
	c.hud = hud
	c.hex_grid = Batch053Checks.grid()
	c.active_character = fighter
	c.player_entities = [{"character": fighter, "hex_position": Vector2i.ZERO}]
	var foe := {"id": "cxm23_foe", "name": "Foe", "is_alive": true, "current_hp": 10, "size": "medium", "hex_position": Vector2i(1, 0), "conditions": {}}
	var giant := {"id": "cxm23_giant", "name": "Giant", "is_alive": true, "current_hp": 10, "size": "huge", "hex_position": Vector2i(-1, 0), "conditions": {}}
	c.monster_entities = [foe, giant]
	hud.answer = false
	var declined: int = await c._offer_push_mastery(fighter, foe, Vector2i.ZERO)
	check.call(hud.asked == 1 and declined == 0 and foe.hex_position == Vector2i(1, 0), "CXM-23 Push asks first; declining leaves the target in reach")
	hud.answer = true
	var pushed: int = await c._offer_push_mastery(fighter, foe, Vector2i.ZERO)
	check.call(hud.asked == 2 and pushed > 0 and HexUtils.get_distance(Vector2i.ZERO, foe.hex_position) > 1, "CXM-23 accepting Push moves the target away (%d ft)" % pushed)
	var asked_before := hud.asked
	var huge: int = await c._offer_push_mastery(fighter, giant, Vector2i.ZERO)
	check.call(hud.asked == asked_before and huge == 0, "CXM-23 Push never asks about a Huge target")
	var grid := c.hex_grid
	hud.free()
	c.free()
	grid.free()

static func _loading(check: Callable) -> void:
	var fighter := _character("CXM23 Crossbow", "fighter")
	for i in 4:
		fighter.level_up()
	var c := CombatState.new()
	check.call(c._attack_action_swings(fighter) == 2, "CXM-23 a level-5 Fighter's Attack action keeps two swings regardless of weapon")
	check.call(c._loading_key(fighter, DataLoader.get_item("longsword")).is_empty() and not c._loading_key(fighter, DataLoader.get_item("heavy_crossbow")).is_empty(), "CXM-23 only Loading weapons get a shot key")
	c.remaining_attack_swings = 1
	c.attack_action_loading_fired = ["heavy_crossbow#a"]
	check.call(c._loading_blocked("heavy_crossbow#a") and not c._loading_blocked("hand_crossbow#b") and not c._loading_blocked(""), "CXM-23 a fired Loading copy refuses its second shot; other weapons still swing")
	c.remaining_attack_swings = 0
	check.call(not c._loading_blocked("heavy_crossbow#a"), "CXM-23 a new Attack action may fire the Loading weapon again")
	c.free()

static func _ammunition(check: Callable) -> void:
	var missing: Array = []
	for item in DataLoader.items.values():
		if not item is Dictionary or str(item.get("type", "")) != "weapon" or not item.has("ammunition_kind"):
			continue
		var kind := str(item.ammunition_kind)
		if not DataLoader.items.values().any(func(piece): return piece is Dictionary and str(piece.get("type", "")) == "ammunition" and str(piece.get("ammunition_kind", "")) == kind and not str(piece.get("id", "")).begins_with("fixture:")):
			missing.append(str(item.id))
	check.call(missing.is_empty(), "CXM-23 every ammunition weapon has a catalog ammunition piece (%s)" % str(missing))
	var srd := ["shortbow", "longbow", "light_crossbow", "hand_crossbow", "heavy_crossbow", "sling", "musket", "pistol", "blowgun"]
	check.call(srd.all(func(id): return "ammunition" in DataLoader.get_item(id).get("properties", []) and DataLoader.get_item(id).has("ammunition_kind")), "CXM-23 all nine SRD ammunition weapons declare the property and a kind")
	var rogue := _character("CXM23 Archer", "rogue")
	check.call(AmmunitionRules.options(rogue, DataLoader.get_item("shortbow")).size() >= 20, "CXM-23 a starting Rogue's shortbow finds its kit arrows")
	check.call(AmmunitionRules.options(rogue, DataLoader.get_item("light_crossbow")).is_empty(), "CXM-23 arrows do not feed a crossbow")

static func _creature_mastery(check: Callable) -> void:
	FighterRules.reset_creature_effects()
	var target := _character("CXM23 Target", "fighter")
	var brute := _character("CXM23 Brute", "fighter", {"STR": 16, "DEX": 10, "CON": 14, "INT": 6, "WIS": 10, "CHA": 6})
	var monster := {"id": "cxm23_ogre", "name": "Ogre"}
	var hit := {"hit": true, "damage": 3, "attack_roll": 15}
	check.call(not FighterRules.creature_attack_error({"mastery": "cleave"}).is_empty() and not FighterRules.creature_attack_error({"mastery": "vex", "mastery_dc": 0}).is_empty() and FighterRules.creature_attack_error({"mastery": "topple", "mastery_dc": 12}).is_empty(), "CXM-23 creature mastery accepts graze/push/sap/slow/topple/vex only")
	FighterRules.apply_creature_mastery(monster, brute, target, {"mastery": "vex"}, hit)
	check.call(FighterRules.take_creature_vex("cxm23_ogre", target) and not FighterRules.take_creature_vex("cxm23_ogre", target), "CXM-23 creature Vex grants one Advantage against that target")
	FighterRules.apply_creature_mastery(monster, brute, target, {"mastery": "vex"}, hit)
	FighterRules.creature_end_turn("cxm23_ogre")
	FighterRules.creature_end_turn("cxm23_ogre")
	check.call(not FighterRules.take_creature_vex("cxm23_ogre", target), "CXM-23 creature Vex expires after the monster's next turn")
	FighterRules.apply_creature_mastery(monster, brute, target, {"mastery": "sap"}, hit)
	check.call(FighterRules.take_creature_sap(target) and not FighterRules.take_creature_sap(target), "CXM-23 creature Sap gives one Disadvantage to the target's next attack")
	FighterRules.apply_creature_mastery(monster, brute, target, {"mastery": "sap"}, hit)
	FighterRules.creature_start_turn("cxm23_ogre")
	check.call(not FighterRules.take_creature_sap(target), "CXM-23 creature Sap ends when the monster's next turn starts")
	var speed := target.get_speed()
	FighterRules.apply_creature_mastery(monster, brute, target, {"mastery": "slow"}, hit)
	var slowed := target.get_speed()
	FighterRules.creature_start_turn("cxm23_ogre")
	check.call(slowed == speed - 2 and target.get_speed() == speed, "CXM-23 creature Slow cuts 10 ft until the monster's next turn (%d -> %d)" % [speed, slowed])
	FighterRules.apply_creature_mastery(monster, brute, target, {"mastery": "topple", "mastery_dc": 99}, hit)
	check.call(target.has_condition("prone"), "CXM-23 creature Topple knocks Prone on a failed CON save")
	target.remove_condition("prone")
	var hp := target.current_hp
	var graze := FighterRules.apply_creature_mastery(monster, brute, target, {"mastery": "graze", "ability": "STR", "damage_type": "slashing"}, {"hit": false, "attack_roll": 4})
	check.call(int(graze.get("damage", 0)) == 3 and target.current_hp == hp - 3, "CXM-23 creature Graze deals its ability modifier on a miss")
	check.call(bool(FighterRules.apply_creature_mastery(monster, brute, target, {"mastery": "push"}, hit).get("push", false)), "CXM-23 creature Push asks the host to move a Medium target")
	check.call(FighterRules.apply_creature_mastery(monster, brute, target, {}, hit).get("mastery", "x") == "", "CXM-23 a creature attack without mastery does nothing")
	FighterRules.reset_creature_effects()

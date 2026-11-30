## CXM-32/52 checks: data-driven tool use (SRD 5.2.1 p.93-94) and the one
## selected tool output (Tinker's scrap assembly).
class_name Cxm32Checks
extends RefCounted

const SRD_TOOLS := ["alchemists_supplies", "brewers_supplies", "calligraphers_supplies", "carpenters_tools", "cartographers_tools", "cobblers_tools", "cooks_utensils", "glassblowers_tools", "jewelers_tools", "leatherworkers_tools", "masons_tools", "painters_supplies", "potters_tools", "smiths_tools", "tinkers_tools", "weavers_tools", "woodcarvers_tools", "disguise_kit", "forgery_kit", "herbalism_kit", "navigators_tools", "poisoners_kit", "thieves_tools", "bagpipes", "drum", "dulcimer", "flute", "horn", "lute", "lyre", "pan_flute", "shawm", "viol", "dice_set", "dragonchess_set", "playing_card_set", "three_dragon_ante_set"]

static func _character(name: String, scores_dict: Dictionary = {"STR": 10, "DEX": 14, "CON": 10, "INT": 10, "WIS": 10, "CHA": 10}) -> Character:
	var scores := AbilityScores.new()
	scores.from_dict(scores_dict)
	var c := Character.new()
	c.initialize(name, "human", "fighter", scores)
	c.character_id = name.to_snake_case()
	c.skill_proficiencies.clear()
	c.tool_proficiencies.clear()
	c.tool_proficiency_sources.clear()
	return c

static func _copy(c: Character, item_id: String) -> String:
	c.inventory.add_item(item_id)
	for record in c.inventory.backpack_instances():
		if str(record.definition_id) == item_id: return str(record.instance_id)
	return ""

static func _room(c: Character) -> Dictionary:
	var definition: Dictionary = DataLoader.get_campaign("the_lost_crown")["dungeons"]["ruins_of_ashvale"]["tactical_rooms"]["1"]
	var room := LocalRoomRules.create(definition, [c])
	room["party_positions"][c.character_id] = [-1, 0]
	var door := LocalRoomRules.get_object(room, "door")
	door["lockable"] = true
	door["locked"] = true
	door["open"] = false
	return room

static func run(check: Callable) -> void:
	_data(check)
	_check_terms(check)
	_room_operations(check)
	_hand_tasks(check)
	_tinker_output(check)
	print("CXM32_TOOL_CHECKS_COMPLETE")

static func _data(check: Callable) -> void:
	var missing := SRD_TOOLS.filter(func(id): return ToolRules.policy(id).is_empty())
	check.call(missing.is_empty(), "CXM-32 every SRD tool, instrument and gaming set loads a tool_use policy (missing: %s)" % ", ".join(missing))
	check.call(str(ToolRules.policy("thieves_tools").ability) == "DEX" and int(ToolRules.task("thieves_tools", "pick_lock").dc) == 15 and int(ToolRules.task("smiths_tools", "pry").dc) == 20 and str(ToolRules.policy("lute").ability) == "CHA", "CXM-32 tool abilities and DCs come from the SRD entries")
	var good := {"id": "x", "type": "tool", "tool_use": {"ability": "DEX", "tasks": [{"id": "a", "name": "A", "dc": 10}]}}
	check.call(ToolRules.policy_error(good).is_empty(), "CXM-32 a minimal tool_use validates")
	var bad := [
		{"id": "x", "type": "weapon", "tool_use": good.tool_use},
		{"id": "x", "type": "tool", "tool_use": {"ability": "LUCK", "tasks": [{"id": "a", "name": "A", "dc": 10}]}},
		{"id": "x", "type": "tool", "tool_use": {"ability": "DEX", "tasks": [{"id": "a", "name": "A", "dc": 10}, {"id": "a", "name": "B", "dc": 10}]}},
		{"id": "x", "type": "tool", "tool_use": {"ability": "DEX", "tasks": [{"id": "a", "name": "A", "dc": 10, "skills": ["Lockpicking"]}]}},
		{"id": "x", "type": "tool", "tool_use": {"ability": "DEX", "tasks": [{"id": "a", "name": "A", "dc": 10, "operation": "explode"}]}},
		{"id": "x", "type": "tool", "tool_use": {"ability": "DEX", "tasks": [{"id": "a", "name": "A", "dc": 10, "operation": "pry", "blocked": "no"}]}},
		{"id": "x", "type": "tool", "tool_use": {"ability": "DEX", "tasks": [{"id": "a", "name": "A", "dc": 10, "creates": {"item_id": "y"}}]}},
	]
	check.call(bad.all(func(item): return not ToolRules.policy_error(item).is_empty()), "CXM-32 tool_use rejects non-tools, unknown abilities/skills/operations, duplicate tasks, mixed outcomes and lifetime-less outputs")

static func _check_terms(check: Callable) -> void:
	var rogue := _character("Tool Terms")
	var lute := _copy(rogue, "lute")
	var t := ToolRules.task("lute", "play_known_tune")
	var plain: Dictionary = ToolRules.roll(rogue, lute, "play_known_tune", 1)
	check.call(int(plain.modifier) == 0 and str(plain.roll_mode) == "normal" and not bool(plain.tool_check.proficient), "CXM-32 an unproficient tool check is the bare ability (CHA +0), no Advantage")
	rogue.skill_proficiencies.append("Performance")
	var skill_only: Dictionary = ToolRules.roll(rogue, lute, "play_known_tune", 1)
	check.call(int(skill_only.modifier) == 0 and str(skill_only.roll_mode) == "normal", "CXM-32 skill proficiency alone adds neither PB nor Advantage to a tool check")
	ClassProgression.grant_tool_proficiency(rogue, "flute", "class:fighter")
	var wrong_variant: Dictionary = ToolRules.roll(rogue, lute, "play_known_tune", 1)
	check.call(int(wrong_variant.modifier) == 0 and str(wrong_variant.roll_mode) == "normal", "CXM-32 Flute proficiency is not Lute proficiency")
	ClassProgression.grant_tool_proficiency(rogue, "lute", "class:fighter")
	var both: Dictionary = ToolRules.roll(rogue, lute, "play_known_tune", 1)
	check.call(int(both.modifier) == rogue.proficiency_bonus and str(both.roll_mode) == "advantage" and str(both.tool_check.advantage_skill) == "Performance", "CXM-32 tool + listed skill proficiency: +PB and Advantage")
	rogue.skill_proficiencies.erase("Performance")
	var tool_only: Dictionary = ToolRules.roll(rogue, lute, "play_known_tune", 1)
	check.call(int(tool_only.modifier) == rogue.proficiency_bonus and str(tool_only.roll_mode) == "normal", "CXM-32 tool proficiency alone: +PB, no Advantage")
	check.call(t.get("skills", []) == ["Performance"], "CXM-32 instrument tasks name Performance as their skill")

static func _room_operations(check: Callable) -> void:
	var thief := _character("Lock Worker")
	var room := _room(thief)
	var door := LocalRoomRules.get_object(room, "door")
	var none := LocalRoomRules.interact(room, "door", "pick_lock", thief)
	check.call(not bool(none.success) and int(none.get("seconds", 0)) == 0 and bool(door.locked), "CXM-32 picking a lock without Thieves' Tools is refused unpaid")
	_copy(thief, "smiths_tools")
	var wrong := LocalRoomRules.interact(room, "door", "pick_lock", thief)
	check.call(not bool(wrong.success) and int(wrong.get("seconds", 0)) == 0, "CXM-32 the wrong tool (Smith's Tools) can't pick a lock")
	var picks := _copy(thief, "thieves_tools")
	door["lock_dc"] = 40
	var failed := LocalRoomRules.interact(room, "door", "pick_lock", thief, picks)
	check.call(not bool(failed.success) and int(failed.seconds) == 6 and bool(door.locked) and str(failed.check.get("tool_instance_id", "")) == picks, "CXM-32 a failed pick still costs the attempt and leaves the exact door locked")
	door["lock_dc"] = 1
	var picked := LocalRoomRules.interact(room, "door", "pick_lock", thief, picks)
	check.call(bool(picked.success) and not bool(door.locked) and not bool(door.get("open", false)), "CXM-32 a successful pick unlocks the actual door (it stays closed)")
	var sealed := LocalRoomRules.interact(room, "door", "seal", thief)
	check.call(not bool(sealed.success) and int(sealed.get("seconds", 0)) == 0, "CXM-32 Smith's Tools can't seal; only Carpenter's Tools list that task")
	_copy(thief, "carpenters_tools")
	door["seal_dc"] = 1
	sealed = LocalRoomRules.interact(room, "door", "seal", thief)
	check.call(bool(sealed.success) and bool(door.get("stuck", false)), "CXM-32 Carpenter's Tools seal the closed door shut")
	var options := ToolRules.operation_options(thief, "pry")
	check.call(options.size() == 2 and options.any(func(o): return o.item_id == "carpenters_tools") and options.any(func(o): return o.item_id == "smiths_tools"), "CXM-32 both prying tools are offered as exact copies")

static func _hand_tasks(check: Callable) -> void:
	var c := _character("Hand Worker")
	var picks := _copy(c, "thieves_tools")
	var trap := ToolRules.use(c, picks, "disarm_trap")
	check.call(not bool(trap.success) and int(trap.seconds) == 0 and str(trap.message).contains("CXM-65"), "CXM-32 Disarm a trap is listed but refused before any roll until traps exist")
	var lock := ToolRules.use(c, picks, "pick_lock")
	check.call(not bool(lock.success) and int(lock.seconds) == 0, "CXM-32 room operations aren't usable from the tool's own menu")
	var herbs := _copy(c, "herbalism_kit")
	var plant := ToolRules.use(c, herbs, "identify_plant")
	check.call(int(plant.seconds) == 6 and plant.has("check") and int(plant.check.dc) == 10, "CXM-32 a plain tool task rolls once against its listed DC and costs the Utilize time")
	var gone := ToolRules.use(c, "not-a-copy", "identify_plant")
	check.call(not bool(gone.success) and int(gone.seconds) == 0, "CXM-32 a stale or missing tool copy is refused unpaid")

static func _tinker_output(check: Callable) -> void:
	var c := _character("Scrap Tinker")
	var kit := _copy(c, "tinkers_tools")
	var before := c.inventory.count_item("tinker_scrap_item")
	FighterChecks._seed_die(20, 1)
	var flop := ToolRules.use(c, kit, "assemble_scrap")
	check.call(not bool(flop.success) and int(flop.seconds) == 6 and c.inventory.count_item("tinker_scrap_item") == before, "CXM-52 a failed scrap assembly spends the attempt and makes nothing")
	FighterChecks._seed_die(20, 20)
	var made := ToolRules.use(c, kit, "assemble_scrap")
	var copy := c.inventory.get_instance(str(made.get("created_instance_id", "")))
	var now := int(GameManager.campaign_elapsed_seconds)
	check.call(bool(made.success) and c.inventory.count_item("tinker_scrap_item") == before + 1 and int(copy.state.get("expires_at_seconds", -1)) == now + 60, "CXM-52 a successful scrap assembly creates exactly one Tiny item with a one-minute deadline")
	ToolRules.prune_expired([c], [], now + 59)
	check.call(c.inventory.count_item("tinker_scrap_item") == before + 1, "CXM-52 the scrap item survives until its minute is up")
	var messages := ToolRules.prune_expired([c], [], now + 60)
	check.call(c.inventory.count_item("tinker_scrap_item") == before and messages.size() == 1, "CXM-52 the scrap item falls apart at one minute")
	var room := {"objects": [{"id": "pile", "kind": "loose", "contents": [{"instance_id": "s1", "definition_id": "tinker_scrap_item", "state": {"expires_at_seconds": 5}}]}]}
	ToolRules.prune_expired([], [room], 5)
	check.call(room.objects[0].contents.is_empty() and bool(room.objects[0].get("removed", false)), "CXM-52 a dropped scrap item also falls apart in the room")
	check.call(ToolRules.policy("tinkers_tools").tasks.size() == 1 and ToolRules.policy("smiths_tools").tasks.all(func(t): return not t.has("creates")), "CXM-52 Craft lists grant no products; only the written scrap assembly creates anything")

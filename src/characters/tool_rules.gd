class_name ToolRules
extends RefCounted
## CXM-32/52: data-driven tool use (SRD 5.2.1 p.93-94).
##
## A tool item declares `tool_use`:
##   {"ability": "DEX", "tasks": [{"id", "name", "dc", "skills"?, "operation"?,
##     "creates"?, "blocked"?}]}
## Using a tool is an ability check with the tool's ability. Proficiency with
## that exact tool adds PB; if you are also proficient in one of the task's
## listed skills you have Advantage too. Owning a tool is not proficiency, and
## proficiency without the copy in hand does nothing.
##
## Task outcome kinds (exactly one, or none for a plain check):
## - "operation": a room-object operation the room host performs on success
##   ("pick_lock", "pry", "seal"). These are offered on the object, not in the
##   tool's own menu.
## - "creates": {"item_id", "lifetime_seconds"}: success puts one new copy in the
##   backpack that falls apart at the deadline (Tinker's scrap assembly).
## - "blocked": a reason string. The task is listed but refused before any time
##   or roll is spent, because the world host it needs doesn't exist yet.
## A task with none of these is a plain check: roll, report, nothing else changes.
##
## Craft lists stay description text. They grant and select no products.

const ABILITIES := ["STR", "DEX", "CON", "INT", "WIS", "CHA"]
const OPERATIONS := ["pick_lock", "pry", "seal", "disarm_trap"]
const SKILLS := ["Acrobatics", "Animal Handling", "Arcana", "Athletics", "Deception", "History", "Insight", "Intimidation", "Investigation", "Medicine", "Nature", "Perception", "Performance", "Persuasion", "Religion", "Sleight of Hand", "Stealth", "Survival"]
const UTILIZE_SECONDS := 6


static func policy(item_id: String) -> Dictionary:
	var p: Variant = DataLoader.get_item(item_id).get("tool_use", {})
	return p if p is Dictionary else {}


static func task(item_id: String, task_id: String) -> Dictionary:
	for t in policy(item_id).get("tasks", []):
		if t is Dictionary and str(t.get("id", "")) == task_id: return t
	return {}


static func policy_error(item: Dictionary) -> String:
	var p: Variant = item.get("tool_use")
	if str(item.get("type", "")) != "tool": return "tool_use is only valid on a tool"
	if not p is Dictionary or p.keys().any(func(k): return str(k) not in ["ability", "tasks"]): return "tool_use must be {ability, tasks}"
	if str(p.get("ability", "")) not in ABILITIES: return "tool_use ability must be one of %s" % ", ".join(ABILITIES)
	var tasks: Variant = p.get("tasks")
	if not tasks is Array or tasks.is_empty(): return "tool_use needs at least one task"
	var seen := {}
	for t in tasks:
		if not t is Dictionary or t.keys().any(func(k): return str(k) not in ["id", "name", "dc", "skills", "operation", "creates", "blocked"]): return "tool_use task has an unknown field"
		var id := str(t.get("id", ""))
		if id.is_empty() or seen.has(id): return "tool_use task ids must be unique and non-empty"
		seen[id] = true
		if str(t.get("name", "")).is_empty(): return "tool_use task %s needs a name" % id
		var dc: Variant = t.get("dc")
		if not (dc is int or dc is float) or float(dc) != floorf(float(dc)) or int(dc) < 1 or int(dc) > 40: return "tool_use task %s needs a whole dc 1-40" % id
		var skills: Variant = t.get("skills", [])
		if not skills is Array or skills.any(func(s): return str(s) not in SKILLS): return "tool_use task %s lists an unknown skill" % id
		var kinds := ["operation", "creates", "blocked"].filter(func(k): return t.has(k))
		if kinds.size() > 1: return "tool_use task %s may declare only one of operation, creates, blocked" % id
		if t.has("operation") and str(t.operation) not in OPERATIONS: return "tool_use task %s operation must be one of %s" % [id, ", ".join(OPERATIONS)]
		if t.has("blocked") and (not t.blocked is String or str(t.blocked).is_empty()): return "tool_use task %s blocked must be a reason" % id
		if t.has("creates"):
			var c: Variant = t.creates
			if not c is Dictionary or c.keys().any(func(k): return str(k) not in ["item_id", "lifetime_seconds"]) or str(c.get("item_id", "")).is_empty(): return "tool_use task %s creates must be {item_id, lifetime_seconds}" % id
			var life: Variant = c.get("lifetime_seconds")
			if not (life is int or life is float) or float(life) != floorf(float(life)) or int(life) < 1: return "tool_use task %s creates needs a whole positive lifetime_seconds" % id
	return ""


## Exact owned copy (backpack or equipped) of a tool with a tool_use policy.
static func owned_copy(character: Character, instance_id: String) -> Dictionary:
	if character == null or instance_id.is_empty(): return {}
	for record in character.inventory.owned_instances():
		if str(record.instance_id) == instance_id and not policy(str(record.definition_id)).is_empty(): return record
	return {}


## Every (copy, task) pair this character can attempt for a room operation.
static func operation_options(character: Character, operation: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if character == null: return result
	for record in character.inventory.owned_instances():
		var item_id := str(record.definition_id)
		for t in policy(item_id).get("tasks", []):
			if str(t.get("operation", "")) == operation:
				result.append({"instance_id": str(record.instance_id), "item_id": item_id, "task_id": str(t.id), "label": "%s: %s" % [DataLoader.get_item(item_id).get("name", item_id), t.name]})
	return result


## Tasks the tool's own "Use" menu offers (not room operations).
static func hand_tasks(item_id: String) -> Array:
	return policy(item_id).get("tasks", []).filter(func(t): return t is Dictionary and not t.has("operation"))


static func is_proficient(character: Character, tool_id: String) -> bool:
	return character != null and tool_id in character.tool_proficiencies


## The check terms the resolver applies for `check_data.tool_check`.
## PB only for exact tool proficiency; Advantage only with tool AND skill proficiency.
static func check_terms(character: Character, tool_check: Dictionary) -> Dictionary:
	var tool_id := str(tool_check.get("tool_id", ""))
	var proficient := is_proficient(character, tool_id)
	var skill := ""
	if proficient:
		for s in tool_check.get("skills", []):
			if str(s) in character.skill_proficiencies: skill = str(s); break
	return {"tool_id": tool_id, "proficient": proficient, "bonus": character.proficiency_bonus if proficient else 0, "advantage": not skill.is_empty(), "advantage_skill": skill}


## SRD gear like the Crowbar: an owned copy's `check_advantage` effect grants
## Advantage on checks of its listed abilities for its listed purposes.
## Returns the granting item id, or "".
static func purpose_advantage_item(character: Character, ability: String, purpose: String) -> String:
	if character == null or purpose.is_empty(): return ""
	for record in character.inventory.owned_instances():
		for effect in DataLoader.get_item(str(record.definition_id)).get("effects", []):
			if effect is Dictionary and str(effect.get("type", "")) == "check_advantage" and purpose in effect.get("purposes", []) and ability.to_upper() in effect.get("abilities", []):
				return str(record.definition_id)
	return ""


## Build the resolver check for one task of an exact copy.
static func check_data(item_id: String, t: Dictionary, dc: int, instance_id: String) -> Dictionary:
	return {"ability": str(policy(item_id).ability), "skill": "", "tool_id": item_id, "dc": dc, "tool_check": {"tool_id": item_id, "instance_id": instance_id, "task_id": str(t.id), "skills": t.get("skills", []).duplicate()}}


## Why this copy/task can't be attempted right now ("" when it can). Nothing is spent.
static func attempt_error(character: Character, instance_id: String, task_id: String) -> String:
	if character == null or not character.is_alive or CombatAction.is_incapacitated(character): return "That character cannot use a tool now."
	var record := owned_copy(character, instance_id)
	if record.is_empty(): return "Carry that exact tool to use it."
	var t := task(str(record.definition_id), task_id)
	if t.is_empty(): return "That tool has no such task."
	if t.has("blocked"): return "%s isn't playable yet: %s" % [t.name, t.blocked]
	if t.has("creates") and DataLoader.get_item(str(t.creates.item_id)).is_empty(): return "%s needs a loaded '%s' item definition." % [t.name, t.creates.item_id]
	if t.has("creates") and character.inventory.backpack.size() >= Inventory.MAX_BACKPACK_SIZE: return "Your backpack is full."
	return ""


## Roll one tool task. Returns the resolver result plus tool receipt fields.
static func roll(character: Character, instance_id: String, task_id: String, dc: int, context: Dictionary = {}) -> Dictionary:
	var record := owned_copy(character, instance_id)
	var item_id := str(record.definition_id)
	var t := task(item_id, task_id)
	var check := EventResolver.resolve_skill_check(character, check_data(item_id, t, dc, instance_id), {}, context)
	check["tool_item_id"] = item_id
	check["tool_instance_id"] = instance_id
	check["tool_task_id"] = task_id
	return check


## The tool's own Utilize: plain checks and created outputs. Room operations go
## through LocalRoomRules.interact instead.
static func use(character: Character, instance_id: String, task_id: String, context: Dictionary = {}) -> Dictionary:
	var error := attempt_error(character, instance_id, task_id)
	if error.is_empty() and task(str(owned_copy(character, instance_id).definition_id), task_id).has("operation"): error = "Use that task on the object it works on."
	if not error.is_empty(): return {"success": false, "seconds": 0, "message": error}
	var item_id := str(owned_copy(character, instance_id).definition_id)
	var t := task(item_id, task_id)
	var check := roll(character, instance_id, task_id, int(t.dc), context)
	var head := "%s — %s: %d vs DC %d" % [character.character_name, t.name, int(check.total), int(check.dc)]
	if not bool(check.success): return {"success": false, "seconds": UTILIZE_SECONDS, "check": check, "message": head + ". Failed."}
	var result := {"success": true, "seconds": UTILIZE_SECONDS, "check": check, "message": head + ". Success."}
	if t.has("creates"):
		var made := create_output(character, str(t.creates.item_id), int(t.creates.lifetime_seconds))
		result["created_instance_id"] = made
		result["message"] += " %s made a %s; it falls apart in %d seconds." % [character.character_name, DataLoader.get_item(str(t.creates.item_id)).get("name", "thing"), int(t.creates.lifetime_seconds)]
	return result


## One new copy with a fixed deadline on the campaign clock.
static func create_output(character: Character, item_id: String, lifetime_seconds: int) -> String:
	if not character.inventory.add_item(item_id): return ""
	var made: Dictionary = character.inventory.backpack_instances()[-1]
	made.state["expires_at_seconds"] = int(GameManager.campaign_elapsed_seconds) + lifetime_seconds
	character.inventory.update_instance(made)
	return str(made.instance_id)


## Remove copies whose deadline has passed: carried copies and copies lying in rooms.
static func prune_expired(characters: Array, rooms: Array, now: int) -> Array[String]:
	var messages: Array[String] = []
	for c in characters:
		if not c is Character: continue
		for record in c.inventory.owned_instances():
			if _expired(record, now):
				c.inventory.destroy_instance(str(record.instance_id))
				messages.append("%s's %s falls apart." % [c.character_name, DataLoader.get_item(str(record.definition_id)).get("name", "item")])
	for room in rooms:
		if not room is Dictionary: continue
		for object in room.get("objects", []):
			var contents: Array = object.get("contents", [])
			var kept := contents.filter(func(r): return not _expired(r, now))
			if kept.size() == contents.size(): continue
			object["contents"] = kept
			if str(object.get("kind", "")) == "loose" and kept.is_empty(): object["removed"] = true
	return messages


static func _expired(record: Variant, now: int) -> bool:
	return record is Dictionary and record.get("state") is Dictionary and record.state.has("expires_at_seconds") and now >= int(record.state.expires_at_seconds)

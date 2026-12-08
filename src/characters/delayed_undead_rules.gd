## Data-driven delayed undead creation from slaying actions (CXM-57).
##
## A monster action may declare `on_slay_delayed_undead`:
##   {delay_seconds, monster_id, creature_types, max_controlled}
## When that action slays an eligible creature, a pending record is stored on
## `character.corpse_state["delayed_undead"]`. Revival clears `corpse_state`,
## body destruction/dust and Gentle Repose cancel rising, and once risen the
## record marks `status = "risen"` and adds `transformed_undead` so reloads and
## repeated clock advances never duplicate the undead or restart the timer.
class_name DelayedUndeadRules
extends RefCounted

const RULE_KEYS := ["delay_seconds", "monster_id", "creature_types", "max_controlled"]
const STATUSES := ["pending", "risen", "cancelled"]
const RECORD_KEYS := [
	"corpse_id", "monster_id", "controller_id", "scheduled_at_seconds",
	"rise_at_seconds", "max_controlled", "status", "cancel_reason",
	"risen_at_seconds", "controlled", "created_actor_id",
]


static func validate_rule(rule: Variant) -> String:
	if not rule is Dictionary: return "on_slay_delayed_undead must be an object"
	for key in rule:
		if str(key) not in RULE_KEYS: return "on_slay_delayed_undead has unknown field '%s'" % str(key)
	if not CorpseRules._integer(rule.get("delay_seconds", null), 1) or int(rule.delay_seconds) > 31536000:
		return "on_slay_delayed_undead delay_seconds must be 1..31536000"
	var monster_id := str(rule.get("monster_id", ""))
	if not rule.get("monster_id") is String or monster_id.is_empty() or DataLoader.get_monster(monster_id).is_empty():
		return "on_slay_delayed_undead monster_id must name a loaded monster"
	var types: Variant = rule.get("creature_types")
	if not types is Array or types.is_empty() or types.any(func(t): return not t is String or str(t).strip_edges().is_empty()):
		return "on_slay_delayed_undead creature_types must be a non-empty list of creature types"
	if not CorpseRules._integer(rule.get("max_controlled", null), 1) or int(rule.max_controlled) > 100:
		return "on_slay_delayed_undead max_controlled must be 1..100"
	return ""


static func _creature_type(target) -> String:
	if target is Character:
		return str(target.feature_uses.get("creature_type", target.creature_type)).to_lower()
	if target is Dictionary:
		return str(target.get("creature_type", target.get("type", ""))).to_lower()
	return ""


## Schedules delayed undead creation on a slain Character's corpse_state.
## Returns {scheduled: bool, reason/record}. Never overwrites an existing entry.
static func schedule(character: Character, controller: Dictionary, rule: Dictionary, now: int = -1) -> Dictionary:
	if character == null or not CorpseRules.is_dead(character) or character.corpse_state.is_empty():
		return {"scheduled": false, "reason": "not_dead"}
	var err := validate_rule(rule)
	if not err.is_empty():
		return {"scheduled": false, "reason": err}
	var ctype := _creature_type(character)
	var allowed: Array = rule.get("creature_types", []).map(func(t): return str(t).to_lower())
	if ctype not in allowed:
		return {"scheduled": false, "reason": "ineligible_creature_type"}
	if str(character.corpse_state.get("remains", "")) in ["dust", "destroyed"]:
		return {"scheduled": false, "reason": "remains_destroyed"}
	if character.corpse_state.has("delayed_undead"):
		return {"scheduled": false, "reason": "already_scheduled"}
	var clock := int(GameManager.campaign_elapsed_seconds) if now < 0 else now
	if CorpseRules.protected_from_undeath(character, clock):
		return {"scheduled": false, "reason": "protected_from_undeath"}
	var controller_id := str(controller.get("combat_id", controller.get("id", controller.get("monster_id", "unknown"))))
	var record := {
		"corpse_id": str(character.corpse_state.get("corpse_id", "")),
		"monster_id": str(rule["monster_id"]),
		"controller_id": controller_id,
		"scheduled_at_seconds": clock,
		"rise_at_seconds": clock + int(rule["delay_seconds"]),
		"max_controlled": int(rule["max_controlled"]),
		"status": "pending",
	}
	character.corpse_state["delayed_undead"] = record
	return {"scheduled": true, "record": record.duplicate(true)}


## Explicitly cancels a pending delayed undead creation (e.g. body destroyed).
static func cancel(character: Character, reason: String) -> bool:
	if character == null or character.corpse_state.is_empty() or not character.corpse_state.has("delayed_undead"):
		return false
	var record: Dictionary = character.corpse_state["delayed_undead"]
	if str(record.get("status", "")) != "pending":
		return false
	record["status"] = "cancelled"
	record["cancel_reason"] = reason
	return true


## Resolves or cancels a pending delayed undead entry at `now` seconds.
## `controlled_ids` is an optional caller-owned Array of active undead IDs
## controlled by this controller; when full (>= max_controlled), the undead
## rises uncontrolled instead of exceeding the cap.
static func check_due(character: Character, now: int, controlled_ids: Array = []) -> Dictionary:
	if character == null or character.corpse_state.is_empty() or not character.corpse_state.has("delayed_undead"):
		return {"risen": false, "status": "none"}
	var record: Dictionary = character.corpse_state["delayed_undead"]
	var status := str(record.get("status", ""))
	if status != "pending":
		return {"risen": false, "status": status, "already_settled": true}
	if not CorpseRules.is_dead(character):
		cancel(character, "revived")
		return {"risen": false, "status": "cancelled", "reason": "revived"}
	if str(character.corpse_state.get("remains", "")) in ["dust", "destroyed"]:
		cancel(character, "remains_destroyed")
		return {"risen": false, "status": "cancelled", "reason": "remains_destroyed"}
	if CorpseRules.protected_from_undeath(character, now):
		cancel(character, "protected_from_undeath")
		return {"risen": false, "status": "cancelled", "reason": "protected_from_undeath"}
	if now < int(record.get("rise_at_seconds", 0)):
		return {"risen": false, "status": "pending", "remaining_seconds": int(record["rise_at_seconds"]) - now}
	var monster_id := str(record.get("monster_id", ""))
	var template := DataLoader.get_monster(monster_id)
	if template.is_empty():
		cancel(character, "missing_monster_template")
		return {"risen": false, "status": "cancelled", "reason": "missing_monster_template"}
	var actor_id := "%s:undead" % str(record.get("corpse_id", character.character_id))
	var max_ctrl := int(record.get("max_controlled", 12))
	var controlled := controlled_ids.size() < max_ctrl
	if controlled and actor_id not in controlled_ids:
		controlled_ids.append(actor_id)
	record["status"] = "risen"
	record["risen_at_seconds"] = now
	record["controlled"] = controlled
	record["created_actor_id"] = actor_id
	var restrictions: Array = character.corpse_state.get("recovery_restrictions", [])
	if "transformed_undead" not in restrictions:
		restrictions.append("transformed_undead")
		character.corpse_state["recovery_restrictions"] = restrictions
	var spawned := template.duplicate(true)
	spawned["id"] = actor_id
	spawned["monster_id"] = monster_id
	spawned["source_corpse_id"] = str(record["corpse_id"])
	spawned["controller_id"] = str(record["controller_id"]) if controlled else ""
	spawned["is_alive"] = true
	return {
		"risen": true,
		"status": "risen",
		"controlled": controlled,
		"controller_id": str(record["controller_id"]) if controlled else "",
		"monster_id": monster_id,
		"created_actor_id": actor_id,
		"monster": spawned,
	}


static func saved_error(body: Dictionary) -> String:
	if not body.has("delayed_undead"): return ""
	var record: Variant = body["delayed_undead"]
	if not record is Dictionary: return "delayed undead record is malformed"
	for key in record:
		if str(key) not in RECORD_KEYS: return "delayed undead record has unknown field"
	if str(record.get("corpse_id", "")) != str(body.get("corpse_id", "")) or str(record.get("corpse_id", "")).is_empty():
		return "delayed undead corpse_id does not match corpse"
	var monster_id := str(record.get("monster_id", ""))
	if monster_id.is_empty() or DataLoader.get_monster(monster_id).is_empty():
		return "delayed undead monster_id is unknown"
	if not record.get("controller_id") is String or str(record["controller_id"]).is_empty():
		return "delayed undead controller_id is invalid"
	if not CorpseRules._integer(record.get("scheduled_at_seconds", null), 0) or not CorpseRules._integer(record.get("rise_at_seconds", null), 1):
		return "delayed undead clock is invalid"
	if int(record["rise_at_seconds"]) <= int(record["scheduled_at_seconds"]):
		return "delayed undead rise time must be after scheduled time"
	if not CorpseRules._integer(record.get("max_controlled", null), 1) or int(record["max_controlled"]) > 100:
		return "delayed undead max_controlled is invalid"
	var status := str(record.get("status", ""))
	if status not in STATUSES: return "delayed undead status is invalid"
	if status == "risen":
		if not CorpseRules._integer(record.get("risen_at_seconds", null), int(record["rise_at_seconds"])):
			return "delayed undead risen time is invalid"
		if not record.get("controlled") is bool or not record.get("created_actor_id") is String or str(record["created_actor_id"]).is_empty():
			return "delayed undead risen record is incomplete"
	return ""


static func saved_clock_error(body: Dictionary, now: int) -> String:
	if not body.has("delayed_undead") or not body["delayed_undead"] is Dictionary: return ""
	var record: Dictionary = body["delayed_undead"]
	if int(record.get("scheduled_at_seconds", 0)) > now:
		return "delayed undead schedule is ahead of campaign time"
	if str(record.get("status", "")) == "risen" and int(record.get("risen_at_seconds", 0)) > now:
		return "delayed undead risen time is ahead of campaign time"
	return ""

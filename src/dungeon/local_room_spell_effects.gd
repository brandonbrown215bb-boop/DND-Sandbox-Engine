## Exploration-only spells described by a `room_effect` block in their JSON.
## The room menu lists every known spell that has one; nothing here knows a
## spell ID. Each effect type is one generic world operation.
##   message_exchange  {max_words}            another living party member, any distance
##   end_curses        {}                     party member in range; uses the spell's
##                                            removes_conditions / breaks_cursed_item_attunement /
##                                            ends_curses_on_creatures fields
##   repair_corrosion  {slot: "body"}         party member in range; clears worn-armor corrosion
##   create_objects    {objects: [...]}       loose objects on free cells in range
##   question_remains  {}                     recorded remains in range (see KnowledgeRules)
##   sense_traps       {}                     self; reports whether armed traps lie within range
##                                            and sight, and the kind of harm, never where
##   purify_supplies   {}                     food/drink objects within the spell's
##                                            area_radius_feet lose poison and disease
##   shape_water       {}                     open water containers (create/destroy) and
##                                            rain / fog-clearing cubes in range
## Room effects are unavailable in combat unless also_in_combat is true
## (end_curses only: SpellEffectApplication ends curses on combat targets).
class_name LocalRoomSpellEffects
extends RefCounted

const TARGETS := {
	"message_exchange": "other_party_member",
	"telepathic_bond": "telepathic_bond",
	"end_curses": "party_member",
	"repair_corrosion": "party_member",
	"rest_benefits": "participants",
	"identify_report": "identify",
	"object_alarm": "wardable_object",
	"remote_sensor": "remote_sensor",
	"enter_solid": "solid_host",
	"create_objects": "self",
	"question_remains": "remains",
	"sense_traps": "self",
	"purify_supplies": "supply_object",
	"shape_water": "water_object",
	"divine_omen": "self",
	"past_day_facts": "self",
	"weather_forecast": "self",
}
const OBJECT_KEYS := ["id_prefix", "name", "food_or_drink", "food_servings", "spoils_after_seconds", "water_gallons", "capacity_gallons"]


## "" when the spell's room_effect is something this file can run.
static func content_error(spell: Dictionary) -> String:
	var effect: Variant = spell.get("room_effect")
	if not effect is Dictionary or not TARGETS.has(str(effect.get("type", ""))):
		return "room_effect needs a type: %s." % ", ".join(TARGETS.keys())
	if effect.has("also_in_combat") and (not effect.also_in_combat is bool or str(effect.type) not in ["end_curses", "identify_report"]):
		return "Only effects with an existing combat path may declare also_in_combat."
	match str(effect.type):
		"message_exchange":
			for key in effect.keys():
				if str(key) not in ["type", "max_words", "allow_npc_targets", "cross_plane_failure_percent", "block_duration_seconds"]:
					return "message_exchange does not support \"%s\"." % str(key)
			if not _int_in(effect.get("max_words"), 1, 1000): return "message_exchange needs max_words (1-1000)."
			if effect.has("allow_npc_targets") and not effect.allow_npc_targets is bool: return "message_exchange allow_npc_targets must be boolean."
			if effect.has("cross_plane_failure_percent") and not _int_in(effect.cross_plane_failure_percent, 0, 100): return "message_exchange cross_plane_failure_percent must be 0-100."
			if effect.has("block_duration_seconds") and not _int_in(effect.block_duration_seconds, 0, 604800): return "message_exchange block_duration_seconds must be 0-604800."
		"telepathic_bond":
			return MessageRules.telepathic_bond_error(spell)
		"sense_traps":
			if effect.keys().any(func(k): return k != "type") or not _int_in(spell.get("range"), 1, 200): return "sense_traps takes no options and needs a spell range."
		"purify_supplies":
			if effect.keys().any(func(k): return k != "type") or not _int_in(spell.get("area_radius_feet"), 5, 60): return "purify_supplies takes no options and needs area_radius_feet."
		"shape_water":
			if effect.keys().any(func(k): return k != "type") or not _int_in(spell.get("range"), 1, 200): return "shape_water takes no options and needs a spell range."
		"divine_omen":
			if effect.keys().any(func(k): return str(k) not in ["type", "max_minutes", "cumulative_random_percent"]): return "divine_omen accepts only max_minutes and cumulative_random_percent."
			if effect.has("max_minutes") and not _int_in(effect.get("max_minutes"), 1, 1440): return "divine_omen max_minutes must be 1-1440."
			if effect.has("cumulative_random_percent") and not _int_in(effect.get("cumulative_random_percent"), 0, 100): return "divine_omen cumulative_random_percent must be 0-100."
		"past_day_facts", "weather_forecast":
			if effect.keys().any(func(k): return str(k) not in ["type", "hours"]): return "%s accepts only hours." % str(effect.type)
			if effect.has("hours") and not _int_in(effect.get("hours"), 1, 168): return "%s hours must be 1-168." % str(effect.type)
		"repair_corrosion":
			if str(effect.get("slot", "")) != "body": return "repair_corrosion supports slot \"body\" (worn armor) only."
		"remote_sensor":
			return RoomRemoteSensor.content_error(spell)
		"enter_solid":
			if effect.keys().any(func(k): return k not in ["type", "material"]) or effect.get("material") != "stone" or not _int_in(spell.get("duration_seconds"), 1, 86400):
				return "Solid entry requires stone and a bounded duration."
		"object_alarm":
			if not _int_in(spell.get("duration_seconds"), 1, 86400) or ClassProgression._spell_casting_time_seconds(spell) <= 6:
				return "An object alarm needs a duration and a timed cast."
			if not _int_in(effect.get("mental_range_feet"), 1, 5280) or not _int_in(effect.get("audible_radius_feet"), 1, 5280) or not _int_in(effect.get("audible_duration_seconds"), 1, 60):
				return "An object alarm needs bounded sound and mental delivery."
		"rest_benefits":
			if not _int_in(effect.get("max_targets"), 1, 5) or ClassProgression._spell_casting_time_seconds(spell) <= 6:
				return "Rest benefits need a timed cast and one to five targets."
			if not effect.get("lock", "") is String or str(effect.get("lock", "")).strip_edges().is_empty():
				return "Rest benefits need a shared Long Rest lock key."
			if not _int_in(effect.get("healing_d8"), 1, 20) or not _int_in(effect.get("upcast_d8", 0), 0, 5):
				return "Rest benefits need valid healing dice."
		"create_objects":
			var objects: Variant = effect.get("objects")
			if not objects is Array or objects.is_empty(): return "create_objects needs a non-empty objects list."
			for object in objects:
				if not object is Dictionary or str(object.get("id_prefix", "")).strip_edges().is_empty() or str(object.get("name", "")).strip_edges().is_empty():
					return "Each created object needs id_prefix and name."
				for key in object.keys():
					if str(key) not in OBJECT_KEYS: return "Created objects don't support \"%s\"." % str(key)
				for key in ["food_servings", "water_gallons", "capacity_gallons"]:
					if object.has(key) and not _number_in(object[key], 0.0, 100000.0): return "Created object %s must be a non-negative number." % key
				if object.has("food_or_drink") and not object.food_or_drink is bool: return "food_or_drink must be true or false."
				if object.has("spoils_after_seconds") and not _int_in(object.spoils_after_seconds, 1, 31536000): return "spoils_after_seconds must be 1 second to 1 year."
	return ""


static func target_kind(spell: Dictionary) -> String:
	return str(TARGETS.get(str(spell.get("room_effect", {}).get("type", "")), ""))


## The first known spell with a runnable room_effect for this target kind, or {}.
static func first_known(caster: Character, kind: String) -> Dictionary:
	var found := known(caster, kind)
	return found[0] if not found.is_empty() else {}


## Known spells with a runnable room_effect for one kind of target.
static func known(caster: Character, kind: String) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	if caster == null: return found
	var ids := SpellPermissionRules.spell_ids(caster) if kind in ["participants", "identify", "wardable_object", "remote_sensor"] else caster.known_spells.duplicate()
	if kind in ["identify", "wardable_object"]:
		for spell_id in caster.wizard_spellbook:
			if spell_id not in ids: ids.append(spell_id)
	for spell_id in ids:
		var spell := DataLoader.get_spell(str(spell_id))
		if spell.has("room_effect") and content_error(spell).is_empty() and SpellSupport.is_available(spell) and target_kind(spell) == kind:
			found.append(spell)
	return found


## Whether the room menu should offer this spell on this target (Character or NPC Dictionary).
static func offers(spell: Dictionary, caster: Character, target) -> bool:
	if target == null: return false
	match str(spell.room_effect.type):
		"message_exchange":
			if target is Character:
				return target != caster and target.is_alive
			if target is Dictionary and bool(spell.room_effect.get("allow_npc_targets", false)):
				return _npc_message_target_error(target).is_empty()
			return false
		"end_curses": return target is Character and _curse_count(spell, target) > 0
		"repair_corrosion": return target is Character and (ItemCorrosionRules.armor_penalty(target) > 0 or ItemCorrosionRules.points(target, str(target.inventory.copies.equipped.get(Inventory.Slot.WEAPON, ""))) > 0)
	return true


static func _npc_message_target_error(target: Dictionary) -> String:
	if str(target.get("id", "")).strip_edges().is_empty() or str(target.get("name", "")).strip_edges().is_empty():
		return "Choose a represented creature."
	if not MessageRules.is_alive_actor(target):
		return "Choose a living creature."
	if int(target.get("intelligence", 10)) < 1:
		return "That creature cannot understand a message."
	if target.has("familiar") and not bool(target.familiar):
		return "You must be familiar with the target creature."
	return ""


static func rest_target_error(spell: Dictionary, target: Character) -> String:
	if target == null or target.is_dead(): return "Choose a living recipient."
	if target.feature_uses.has("rest_benefit_lock:" + str(spell.room_effect.lock)):
		return "%s needs a Long Rest before receiving this spell again." % target.character_name
	return ""


static func start_timed(state: Dictionary, caster: Character, spell: Dictionary, targets: Array, grid: HexGrid) -> Dictionary:
	var error := content_error(spell)
	if not error.is_empty(): return LocalRoomRules.failure(error)
	match target_kind(spell):
		"participants":
			if targets.is_empty() or targets.size() > int(spell.room_effect.max_targets):
				return LocalRoomRules.failure("Choose one to %d recipients." % int(spell.room_effect.max_targets))
			var distinct := {}
			for target: Character in targets:
				if distinct.has(target.character_id): return LocalRoomRules.failure("Choose each recipient once.")
				distinct[target.character_id] = true
				error = rest_target_error(spell, target)
				if not error.is_empty(): return LocalRoomRules.failure(error)
			return RoomTimedCast.start(state, caster, spell, targets, grid,
				func(remaining, slot): return _rest_benefits(spell, remaining, slot),
				func(): return "")
		"party_member":
			if spell.room_effect.type != "repair_corrosion" or targets.size() != 1:
				return LocalRoomRules.failure("Choose a supported timed effect.")
			var target: Character = targets[0]
			var worn := target.inventory.equipped_instance_id(Inventory.Slot.BODY)
			var check := func() -> String:
				if worn.is_empty() or target.inventory.equipped_instance_id(Inventory.Slot.BODY) != worn or ItemCorrosionRules.points(target, worn) <= 0:
					return "the exact worn armor is unavailable"
				return ""
			return RoomTimedCast.start(state, caster, spell, targets, grid,
				func(_remaining, _slot):
					var repaired := _repair(caster, target, spell)
					if not repaired.get("success", false): return repaired
					var result: Dictionary = repaired._commit.call(0)
					result["success"] = true
					return result, check)
	return LocalRoomRules.failure("Choose a supported timed effect.")


static func _rest_benefits(spell: Dictionary, targets: Array, slot: int) -> Dictionary:
	var effect: Dictionary = spell.room_effect
	var dice := int(effect.healing_d8) + maxi(0, slot - int(spell.level)) * int(effect.get("upcast_d8", 0))
	var healed: Array[String] = []
	var recipients: Array[Character] = []
	for target: Character in targets:
		if not rest_target_error(spell, target).is_empty(): continue
		var amount := Dice.parse_dice_string("%dd8" % dice, {}, target)
		var gained := target.heal(amount)
		target.short_rest(true)
		target.feature_uses["rest_benefit_lock:" + str(effect.lock)] = 1
		recipients.append(target)
		healed.append("%s healed %d HP (%dd8 rolled %d)" % [target.character_name, gained, dice, amount])
	if recipients.is_empty(): return LocalRoomRules.failure("No recipient can receive the spell.")
	return {"success": true, "rest_benefit_recipients": recipients, "message": "%s: %s. Short Rest benefits granted." % [spell.name, ", ".join(healed)]}


static func start_identification(state: Dictionary, caster: Character, spell: Dictionary, target, grid: HexGrid, ritual: bool) -> Dictionary:
	if target_kind(spell) != "identify": return LocalRoomRules.failure("Choose a spell with an identification effect.")
	if target is Character:
		return RoomTimedCast.start(state, caster, spell, [target], grid,
			func(_targets, _slot):
				var names := IdentifyRules.ongoing_spell_names(target)
				return {"success": true, "message": "%s is affected by %s." % [target.character_name, "no tracked ongoing spells" if names.is_empty() else ", ".join(names)]},
			func(): return "", ritual)
	var item_id := str(target)
	var item_copy := caster.inventory.get_instance(item_id)
	var definition := DataLoader.get_item(str(item_copy.get("definition_id", "")))
	if definition.is_empty(): return LocalRoomRules.failure("Choose an exact carried item to identify.")
	return RoomTimedCast.start(state, caster, spell, [caster], grid,
		func(_targets, _slot):
			return {"success": true, "message": IdentifyRules.item_report(definition, caster.inventory.get_instance(item_id).get("state", {}))},
		func(): return "the exact carried item is unavailable" if caster.inventory.get_instance(item_id).is_empty() else "", ritual)


## Cast a room_effect spell. target: a Character (or NPC Dictionary for
## message_exchange, Array for telepathic_bond), an object id for remains,
## ignored for self. Nothing is spent unless it succeeds (or a blocked/failed
## remote message spends its slot as ruled by SRD 5.2.1).
static func cast(state: Dictionary, caster: Character, spell_id: String, target, party: Array, options: Dictionary = {}) -> Dictionary:
	var spell := DataLoader.get_spell(spell_id)
	if not spell.has("room_effect"): return LocalRoomRules.failure("That spell has no room effect.")
	var data_error := content_error(spell)
	if target_kind(spell) in ["participants", "identify"]: return LocalRoomRules.failure("Choose recipients and start the timed cast.")
	if not data_error.is_empty(): return LocalRoomRules.failure(data_error)
	var ritual := (target is Dictionary and bool(target.get("ritual", false))) or bool(options.get("ritual", false))
	if ritual and not bool(spell.get("ritual", false)): return LocalRoomRules.failure("%s cannot be cast as a ritual." % str(spell.get("name", spell_id)))
	var caster_error := LocalRoomRules._room_spell_caster_error(caster, spell, ritual)
	if not caster_error.is_empty(): return LocalRoomRules.failure(caster_error)
	var effect: Dictionary = spell.room_effect
	var result := {}
	var now := int(options.get("now_seconds", int(GameManager.campaign_elapsed_seconds) if GameManager != null else 0))
	match target_kind(spell):
		"remains":
			return LocalRoomDead.cast(state, caster, spell, str(target))
		"self":
			match str(effect.type):
				"sense_traps": result = _sense_traps(state, caster, spell)
				"divine_omen": result = _divine_omen(state, caster, spell, target, effect)
				"past_day_facts": result = _past_day_facts(state, caster, spell, target, effect)
				"weather_forecast": result = _weather_forecast(state, caster, spell, target, effect)
				_: result = _create_objects(state, caster, spell, effect)
		"telepathic_bond":
			var targets: Array = target if target is Array else []
			var bond_reach := _telepathic_bond_reach_error(state, caster, targets, spell)
			if not bond_reach.is_empty(): return LocalRoomRules.failure(bond_reach)
			var preview := MessageRules.create_telepathic_bond(caster, targets, spell, now, {})
			if not preview.get("success", false): return LocalRoomRules.failure(str(preview.get("message", "Could not forge telepathic bond.")))
			# Undo preview side effects? Wait: check slot first instead of mutating!
			var slot_check := {"success": true, "slot_level": 0}
			if int(spell.get("level", 0)) > 0 and not ritual:
				slot_check = CombatAction.spend_spell_slot(caster, spell)
				if not slot_check.get("success", false):
					# Remove the preview bond if slot payment failed.
					_remove_bond_id(targets, str(preview.bond.bond_id))
					return LocalRoomRules.failure(str(slot_check.get("message", "No spell slot remains.")))
			if targets.any(func(t): return t is Dictionary):
				var room_bonds: Array = state.get("telepathic_bonds", []) if state.get("telepathic_bonds", []) is Array else []
				room_bonds.append(preview.bond.duplicate(true))
				state["telepathic_bonds"] = room_bonds
			preview["seconds"] = ClassProgression._spell_casting_time_seconds(spell) + (600 if ritual else 0)
			preview["ritual"] = ritual
			return preview
		_:
			var reach := _reach_error(state, caster, target, spell, party)
			if not reach.is_empty(): return LocalRoomRules.failure(reach)
			match str(effect.type):
				"message_exchange":
					var cast_id := str(options.get("cast_id", "")).strip_edges()
					if not cast_id.is_empty() and not MessageRules.find_delivery(caster, cast_id).is_empty():
						var remembered := MessageRules.resolve_remote_delivery(caster, target, spell, now, state, options)
						remembered["seconds"] = 0
						return remembered
					var spent_msg := CombatAction.spend_spell_slot(caster, spell) if int(spell.get("level", 0)) > 0 else {"success": true, "slot_level": 0}
					if not spent_msg.get("success", false):
						return LocalRoomRules.failure(str(spent_msg.get("message", "No spell slot remains.")))
					var delivered := MessageRules.resolve_remote_delivery(caster, target, spell, now, state, options)
					delivered["seconds"] = ClassProgression._spell_casting_time_seconds(spell)
					return delivered
				"end_curses": result = _end_curses(caster, target, spell)
				"repair_corrosion": result = _repair(caster, target, spell)
	if not result.get("success", false): return result
	if bool(result.get("remembered", false)):
		result["seconds"] = 0
		return result
	var spent := {"success": true, "slot_level": int(spell.get("level", 0))} if ritual or int(spell.get("level", 0)) <= 0 else CombatAction.spend_spell_slot(caster, spell)
	if not spent.get("success", false):
		return LocalRoomRules.failure(str(spent.get("message", "No spell slot remains.")))
	var commit: Callable = result.get("_commit", Callable())
	if commit.is_valid():
		var committed: Dictionary = commit.call(int(spent.get("slot_level", spell.get("level", 0))))
		result.merge(committed, true)
		result.erase("_commit")
	result["seconds"] = ClassProgression._spell_casting_time_seconds(spell) + (600 if ritual else 0)
	return result


static func _telepathic_bond_reach_error(state: Dictionary, caster: Character, targets: Array, spell: Dictionary) -> String:
	if targets.size() < 2: return "Choose at least two creatures to link."
	var positions: Dictionary = state.get("party_positions", {})
	var caster_pos_val: Variant = positions.get(caster.character_id, null)
	if not caster_pos_val is Array: return ""
	var caster_pos := LocalRoomRules.coord(caster_pos_val)
	var reach := CombatAction.spell_range_in_hexes(spell, caster.level)
	for target in targets:
		var tpos_val: Variant = null
		if target is Character:
			tpos_val = positions.get(target.character_id, null)
		elif target is Dictionary and target.has("position"):
			tpos_val = target.get("position")
		if tpos_val is Array and HexUtils.get_distance(caster_pos, LocalRoomRules.coord(tpos_val)) > reach:
			return "%s is out of range for %s." % [MessageRules.actor_name(target), str(spell.get("name", "Telepathic Bond"))]
	return ""


static func _remove_bond_id(targets: Array, bond_id: String) -> void:
	for target in targets:
		if target is Character and target.message_history.has("telepathic_bonds"):
			var kept: Array = []
			for entry in target.message_history["telepathic_bonds"]:
				if entry is Dictionary and str(entry.get("bond_id", "")) != bond_id:
					kept.append(entry)
			target.message_history["telepathic_bonds"] = kept


# --- targets ---------------------------------------------------------------

static func _reach_error(state: Dictionary, caster: Character, target, spell: Dictionary, party: Array) -> String:
	if str(spell.room_effect.type) == "message_exchange":
		if target is Dictionary:
			if not bool(spell.room_effect.get("allow_npc_targets", false)):
				return "Choose another living party member."
			return _npc_message_target_error(target)
		if not target is Character or target not in party:
			return "Choose a party member or familiar creature."
		if not offers(spell, caster, target):
			return "Choose another living party member."
		return "" # any distance
	if not target is Character or target not in party: return "Choose a party member in this room."
	if not offers(spell, caster, target):
		match str(spell.room_effect.type):
			"end_curses": return "There is no curse on them to remove."
			"repair_corrosion": return "There's no corrosion on their armor to mend."
	var positions: Dictionary = state.get("party_positions", {})
	if not positions.has(caster.character_id) or not positions.has(target.character_id): return "The caster and target must be in this room."
	var gap := HexUtils.get_distance(LocalRoomRules.coord(positions[caster.character_id]), LocalRoomRules.coord(positions[target.character_id]))
	if gap > CombatAction.spell_range_in_hexes(spell, caster.level):
		return "%s needs a touch; move next to them." % str(spell.get("name", "That spell")) if int(spell.get("range", 1)) <= 1 else "They're out of range."
	return ""


# --- end_curses ------------------------------------------------------------

static func _curse_count(spell: Dictionary, target: Character) -> int:
	var count := 0
	for condition in spell.get("removes_conditions", []):
		if target.has_condition(str(condition)): count += 1
	if bool(spell.get("ends_curses_on_creatures", false)) and not target.item_curses.is_empty(): count += 1
	if bool(spell.get("breaks_cursed_item_attunement", false)):
		target.inventory.copies.sync(target.inventory)
		if target.inventory.copies.records.values().any(func(record): return CurseRules.is_cursed(record) and str(record.state.get("attuned_to", "")) == target.character_id): count += 1
	return count


static func _end_curses(caster: Character, target: Character, spell: Dictionary) -> Dictionary:
	var spell_name := str(spell.get("name", "The spell"))
	return {"success": true, "_commit": func(slot_level: int) -> Dictionary:
		var ended := 0
		for condition in spell.get("removes_conditions", []):
			if target.has_condition(str(condition)):
				target.remove_condition(str(condition))
				ended += 1
		if bool(spell.get("breaks_cursed_item_attunement", false)):
			ended += target.inventory.break_cursed_item_attunements(target.character_id)
		var resisted := 0
		if bool(spell.get("ends_curses_on_creatures", false)):
			var declared := CurseRules.break_with(target, str(spell.id), slot_level)
			ended += declared.broken.size() + declared.lingering_ended.size()
			resisted = declared.refused.size()
		var message := "%s casts %s on %s: %d curse effect%s end." % [caster.character_name, spell_name, target.character_name, ended, "" if ended == 1 else "s"]
		if resisted > 0: message += " %d resist this casting." % resisted
		return {"message": message}}


# --- repair_corrosion ------------------------------------------------------

static func _repair(caster: Character, target: Character, spell: Dictionary) -> Dictionary:
	target.inventory.copies.sync(target.inventory)
	# Worn armor first; if it's fine, the wielded weapon. One copy per casting.
	var worn := str(target.inventory.copies.equipped.get(Inventory.Slot.BODY, ""))
	if worn.is_empty() or ItemCorrosionRules.points(target, worn) <= 0:
		worn = str(target.inventory.copies.equipped.get(Inventory.Slot.WEAPON, ""))
	if worn.is_empty() or ItemCorrosionRules.points(target, worn) <= 0: return LocalRoomRules.failure("There's no corrosion on their armor or weapon to mend.")
	return {"success": true, "_commit": func(_slot_level: int) -> Dictionary:
		var mended := ItemCorrosionRules.repair(target, worn)
		return {"message": "%s casts %s. %s" % [caster.character_name, str(spell.get("name", "")), str(mended.get("message", ""))]}}


# --- create_objects --------------------------------------------------------

static func _create_objects(state: Dictionary, caster: Character, spell: Dictionary, effect: Dictionary) -> Dictionary:
	var origin_value: Variant = state.get("party_positions", {}).get(caster.character_id, null)
	if not origin_value is Array: return LocalRoomRules.failure("The caster must be in the local room.")
	var wanted: Array = effect.objects
	if state.get("objects", []).size() + wanted.size() > 200: return LocalRoomRules.failure("This room has no object capacity.")
	var origin := LocalRoomRules.coord(origin_value)
	var reach := CombatAction.spell_range_in_hexes(spell, caster.level)
	var taken: Dictionary = {}
	for object in state.get("objects", []):
		if not bool(object.get("removed", false)): taken[LocalRoomRules.coord(object["position"])] = true
	var free: Array[Vector2i] = []
	for cell in state.get("cells", []):
		var spot := LocalRoomRules.coord(cell)
		var gap := HexUtils.get_distance(origin, spot)
		if gap >= 1 and gap <= reach and not taken.has(spot): free.append(spot)
	if free.is_empty(): return LocalRoomRules.failure("There is no free spot in range.")
	free.sort_custom(func(a, b): return HexUtils.get_distance(origin, a) < HexUtils.get_distance(origin, b))
	var serial := 1
	while wanted.any(func(o): return not LocalRoomRules.get_object(state, "%s_%d" % [str(o.id_prefix), serial]).is_empty()): serial += 1
	var names: Array[String] = []
	for o in wanted: names.append(str(o.name))
	return {"success": true, "message": "%s casts %s: %s." % [caster.character_name, str(spell.get("name", "")), ", ".join(names)], "_commit": func(_slot_level: int) -> Dictionary:
		var now := int(GameManager.campaign_elapsed_seconds)
		for i in wanted.size():
			var o: Dictionary = wanted[i]
			var spot: Vector2i = free[mini(i, free.size() - 1)]
			var made := {"id": "%s_%d" % [str(o.id_prefix), serial], "kind": "loose", "name": str(o.name), "position": [spot.x, spot.y], "contents": []}
			for key in ["food_or_drink", "food_servings", "water_gallons", "capacity_gallons"]:
				if o.has(key): made[key] = o[key]
			if o.has("spoils_after_seconds"): made["food_spoils_at_seconds"] = now + int(o.spoils_after_seconds)
			state["objects"].append(made)
		return {}}


## Armed traps within range and line of sight: presence and kind of harm only.
## Nothing is marked or revealed on the map.
static func _sense_traps(state: Dictionary, caster: Character, spell: Dictionary) -> Dictionary:
	var origin_value: Variant = state.get("party_positions", {}).get(caster.character_id, null)
	if not origin_value is Array: return LocalRoomRules.failure("The caster must be in the local room.")
	var origin := LocalRoomRules.coord(origin_value)
	var reach := CombatAction.spell_range_in_hexes(spell, caster.level)
	var natures: Array[String] = []
	for object in state.get("objects", []):
		if object.get("kind") != "trap" or object.get("trap_state", "armed") != "armed" or bool(object.get("removed", false)) or int(object.get("hp", 1)) <= 0: continue
		if not PositionedTrapRules.object_error(object).is_empty(): continue
		var spot := LocalRoomRules.coord(object.position)
		if HexUtils.get_distance(origin, spot) > reach: continue
		if not HexUtils.has_line_of_sight(origin, spot, func(cell): return cell != spot and LocalRoomRules.blocks_sight(state, cell)): continue
		var nature := "%s harm" % str(object.trap.damage_type)
		if nature not in natures: natures.append(nature)
	var spell_name := str(spell.get("name", ""))
	var message := "%s casts %s: no trap in sight." % [caster.character_name, spell_name] if natures.is_empty() else "%s casts %s and senses a trap nearby (%s), but not where." % [caster.character_name, spell_name, ", ".join(natures)]
	return {"success": true, "message": message, "traps_sensed": natures.size(), "natures": natures}


static func _divine_omen(state: Dictionary, caster: Character, spell: Dictionary, target, effect: Dictionary) -> Dictionary:
	var max_minutes := int(effect.get("max_minutes", KnowledgeRules.AUGURY_MAX_MINUTES))
	var random_step := int(effect.get("cumulative_random_percent", 25))
	var course: Dictionary = {}
	var cast_id := ""
	var rolls: Dictionary = {}
	if target is Dictionary:
		cast_id = str(target.get("cast_id", ""))
		if target.get("rolls") is Dictionary: rolls = target.rolls
		if target.get("course") is Dictionary: course = target.course
		elif target.has("course_id"):
			for entry in state.get("courses", []):
				if entry is Dictionary and str(entry.get("id", "")) == str(target.course_id):
					course = entry
					break
		else:
			course = target
	elif target is String and not target.is_empty():
		for entry in state.get("courses", []):
			if entry is Dictionary and str(entry.get("id", "")) == target:
				course = entry
				break
	if not cast_id.is_empty():
		for entry in caster.divination_history.get("augury", []):
			if entry is Dictionary and str(entry.get("cast_id", "")) == cast_id:
				return KnowledgeRules.augury(caster, cast_id, course, rolls, max_minutes, random_step)
	if course.is_empty() or str(course.get("omen", "")) not in KnowledgeRules.OMENS:
		return KnowledgeRules.unknown("that course of action has no authored omen.")
	if int(course.get("minutes", 0)) < 1 or int(course.minutes) > max_minutes:
		return LocalRoomRules.failure("%s covers a course of action within the next %d minutes." % [str(spell.get("name", "Augury")), max_minutes])
	var auto_id := cast_id.is_empty()
	return {"success": true, "_commit": func(_slot_level: int) -> Dictionary:
		var final_id := cast_id
		if auto_id:
			caster.spell_cast_serial += 1
			final_id = "omen:%s:%d" % [SpellEffects.caster_id(caster), caster.spell_cast_serial]
		return KnowledgeRules.augury(caster, final_id, course, rolls, max_minutes, random_step)}


static func _past_day_facts(state: Dictionary, caster: Character, spell: Dictionary, target, effect: Dictionary) -> Dictionary:
	var hours := int(effect.get("hours", 24))
	var source: Dictionary = state
	if target is Dictionary and target.has("facts"):
		source = target
	elif target is String and not target.is_empty():
		source = LocalRoomRules.get_object(state, target)
	var res := KnowledgeRules.past_day_facts(source, int(GameManager.campaign_elapsed_seconds), hours * 3600)
	if not res.get("success", false): return res
	var facts: Array = res.get("facts", [])
	return {"success": true, "facts": facts, "message": "%s casts %s: %s" % [caster.character_name, str(spell.get("name", "")), " ".join(facts)]}


static func _weather_forecast(state: Dictionary, caster: Character, spell: Dictionary, target, effect: Dictionary) -> Dictionary:
	var hours := int(effect.get("hours", 24))
	var place: Dictionary = target if target is Dictionary and target.has("forecast") else state
	var res := KnowledgeRules.forecast(place, int(GameManager.campaign_elapsed_seconds), hours * 3600)
	if not res.get("success", false): return res
	return {"success": true, "forecast": res, "message": "%s casts %s: %s" % [caster.character_name, str(spell.get("name", "")), str(res.get("message", ""))]}


static func _int_in(value: Variant, low: int, high: int) -> bool:
	return (value is int or (value is float and value == floorf(value))) and int(value) >= low and int(value) <= high


static func _number_in(value: Variant, low: float, high: float) -> bool:
	return (value is int or value is float) and float(value) >= low and float(value) <= high

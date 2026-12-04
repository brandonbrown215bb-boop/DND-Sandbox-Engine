extends RefCounted
class_name RoomTimedCast

static var pending: Dictionary = {}
static var notices: Array[Dictionary] = []


static func start(room: Dictionary, caster: Character, spell: Dictionary, subjects: Array, grid: HexGrid, finish: Callable, check: Callable, ritual := false) -> Dictionary:
	if not pending.is_empty():
		return LocalRoomRules.failure("Finish or cancel the cast already in progress.")
	if RestRules.is_rest_window_open():
		return LocalRoomRules.failure("Finish the current recovery choice first.")
	var error := LocalRoomRules._room_spell_caster_error(caster, spell, ritual)
	if not error.is_empty(): return LocalRoomRules.failure(error)
	if caster.has_condition("raging"): return LocalRoomRules.failure("Rage prevents casting.")
	if not is_same(room, GameManager.active_dungeon_state.get("local_rooms", {}).get(str(GameManager.active_dungeon_state.get("local_room_id", "")))) or WorkRules.location(caster.character_id).is_empty():
		return LocalRoomRules.failure("The caster needs a represented position in this room.")
	var duration := ClassProgression._spell_casting_time_seconds(spell)
	if ritual:
		var permissions := SpellPermissionRules.ritual_permissions(caster, spell)
		var chosen := str(spell.get("_room_ritual_permission", ""))
		if not chosen.is_empty():
			permissions = permissions.filter(func(permission): return str(permission.id) == chosen)
		else:
			var ritual_only := permissions.filter(func(permission): return bool(permission.ritual_only))
			if ritual_only.size() == 1: permissions = ritual_only
		if permissions.size() != 1: return LocalRoomRules.failure("Choose one eligible ritual source.")
		duration = mini(86400, duration + clampi(int(permissions[0].get("ritual_time_seconds", 600)), 600, 86400))
	var session := {"room": room, "caster": caster, "spell": spell.duplicate(true), "subjects": subjects.duplicate(), "grid": grid,
		"end": GameManager.campaign_elapsed_seconds + duration, "finish": finish, "check": check, "ritual": ritual,
		"participant_range": spell.get("room_effect", {}).get("type") == "rest_benefits"}
	for subject in subjects:
		if not _in_range(session, subject, true): return LocalRoomRules.failure("Choose targets within range and with a clear path.")
	error = str(check.call())
	if not error.is_empty(): return LocalRoomRules.failure(error)
	var paid := {"slot_level": 0}
	if not ritual and int(spell.get("level", 0)) > 0:
		paid = SpellPermissionRules.spend_cast(caster, str(spell.id), spell, true)
		if paid.is_empty(): return LocalRoomRules.failure("That casting source or payment is no longer available.")
	session["payment"] = paid.get("payment", {})
	session["material"] = caster.inventory.required_spell_component_instance(spell)
	session["slot_level"] = int(paid.get("slot_level", 0))
	session["slot_recalled"] = bool(paid.get("slot_recalled", false))
	pending = session
	WorkRules.interrupt_participant(caster, "spellcasting")
	LocalRoomAreas.remove_concentration(room, caster.character_id, str(caster.concentrating_on.get("spell_id", "")), str(caster.concentrating_on.get("effect_source", "")))
	SpellEffects.end_concentration(caster, PartyManager.characters.values())
	return {"success": true, "message": "%s starts casting %s (%d seconds)." % [caster.character_name, spell.name, duration]}


static func _in_range(session: Dictionary, subject, at_start := false) -> bool:
	var room: Dictionary = session.room
	var caster: Character = session.caster
	var from := WorkRules.location(caster.character_id)
	if from.is_empty(): return false
	var origin := LocalRoomRules.coord(from.position)
	var destination: Vector2i
	if subject is Vector2i and session.spell.get("room_effect", {}).get("type") == "remote_sensor":
		return RoomRemoteSensor.position_error(room, caster, session.spell, subject, session.grid, at_start).is_empty()
	if subject is Character:
		var at := WorkRules.location(subject.character_id)
		if PartyManager.characters.get(subject.character_id) != subject or at.is_empty() or at.dungeon_id != from.dungeon_id or at.room_id != from.room_id or subject.is_dead(): return false
		if PhysicalFactsRules.get_plane(subject, room) != PhysicalFactsRules.get_plane(caster, room): return false
		destination = LocalRoomRules.coord(at.position)
		var gap := HexUtils.get_distance(origin, destination)
		var rise := absi(LocalRoomRules.altitude_feet(room, caster.character_id) - LocalRoomRules.altitude_feet(room, subject.character_id))
		if maxi(gap, ceili(rise / 5.0)) > CombatAction.spell_range_in_hexes(session.spell, caster.level): return false
	else:
		var object := LocalRoomRules.get_object(room, str(subject.id), caster)
		if object.is_empty() or not is_same(subject, object) or bool(object.get("removed", false)): return false
		if PhysicalFactsRules.get_plane(object, room) != PhysicalFactsRules.get_plane(caster, room) or not ContainmentRules.relation(room, "object", str(object.id)).is_empty(): return false
		destination = LocalRoomRules.coord(object.position)
		var object_height := int(object.get("altitude_feet", LocalRoomRules.elevation_feet(room, destination)))
		var rise := absi(LocalRoomRules.altitude_feet(room, caster.character_id) - object_height)
		if rise > CombatAction.spell_range_in_hexes(session.spell, caster.level) * 5: return false
	return Targeting.is_in_range(origin, destination, CombatAction.spell_range_in_hexes(session.spell, caster.level)) and ((session.participant_range and not at_start) or Targeting.has_line_of_effect(origin, destination, session.grid))


static func observe(room: Dictionary) -> void:
	if pending.is_empty() or not is_same(room, pending.room): return
	var caster: Character = pending.caster
	var dungeon: Dictionary = GameManager.active_dungeon_state
	var active_room: Dictionary = dungeon.get("local_rooms", {}).get(str(dungeon.get("local_room_id", "")), {})
	if not is_same(room, active_room) or WorkRules.location(caster.character_id).is_empty() or caster.current_hp <= 0 or CombatAction.is_incapacitated(caster) or not caster.concentrating_on.is_empty() or caster.has_condition("raging"):
		cancel("the caster can no longer concentrate here")
		return
	if not DruidRules.can_cast_spells(caster) or not caster.inventory.has_required_spell_component(pending.spell, caster.class_id) or (not str(pending.material).is_empty() and caster.inventory.get_instance(str(pending.material)).is_empty()):
		cancel("the caster lost a required spell component")
		return
	for subject in pending.subjects.duplicate():
		if _in_range(pending, subject): continue
		if not pending.participant_range:
			cancel("the required target left range")
			return
		pending.subjects.erase(subject)
		notices.append({"message": "%s left casting range and can no longer benefit." % subject.character_name})
	if pending.subjects.is_empty():
		cancel("no eligible target stayed in range")
		return
	var error := str(pending.check.call())
	if not error.is_empty(): cancel(error)


static func _settle(session: Dictionary, outcome: String) -> void:
	var context := SpellResolutionContext.new()
	context.caster = session.caster
	context.spell = session.spell
	context.decisions["cast_payment_receipt"] = session.payment
	CastInterruptionRules.settle_cast_outcome(context, outcome)
	var payment: Dictionary = session.payment
	if payment.get("kind") == "item_charges" and not bool(payment.get("refunded", false)):
		var inventory: Inventory = context.caster.inventory
		var id := str(payment.source_id)
		var charges := int(inventory.get_instance(id).get("state", {}).get("charges", 0))
		inventory.finish_instance_charge_spend(id, charges + int(payment.amount), charges)


static func cancel(reason: String) -> void:
	if pending.is_empty(): return
	var session := pending
	pending = {}
	_settle(session, "interrupted")
	notices.append({"message": "%s interrupted (%s)." % [session.spell.name, reason]})


static func on_damage(actor: Character, amount: int) -> void:
	if pending.is_empty() or pending.caster != actor: return
	var dc := clampi(floori(amount / 2.0), 10, 30)
	var save := actor.saving_throw_test_to_dc("CON", dc)
	if not bool(save.get("success", false)): cancel("concentration was lost")


static func complete_due() -> void:
	if pending.is_empty(): return
	observe(pending.room)
	if pending.is_empty() or GameManager.campaign_elapsed_seconds < int(pending.end): return
	var session := pending
	pending = {}
	var caster: Character = session.caster
	if not str(session.material).is_empty() and caster.inventory.get_instance(str(session.material)).is_empty():
		_settle(session, "interrupted")
		notices.append({"message": "%s interrupted (the required component is missing)." % session.spell.name})
		return
	var result: Dictionary = session.finish.call(session.subjects, session.slot_level)
	var success := bool(result.get("success", false))
	_settle(session, "success" if success else "failed")
	if success:
		if bool(session.spell.get("material_component_consumed", false)) and not str(session.material).is_empty(): caster.inventory.take_instance(str(session.material), "destruction")
		if session.payment.get("kind") == "slot" and not session.slot_recalled and not bool(session.payment.get("refunded", false)):
			WardRules.on_slot_spell_cast(caster, session.spell, session.slot_level)
	notices.append(result)


static func take_notices() -> Array[Dictionary]:
	var result := notices
	notices = []
	return result

## CXM-71 headless half: the Crown route rules hold for 1, 2, 3 and 4 local
## seats. Each seat count fills the four-member party (seats + companions),
## keeps every member owned by a real seat, earns the four milestones once
## (level 1 -> 5), pays each dungeon's fragment once, needs all three fragments
## plus the Lich King for victory, and only wipes when every member is down.
## The live normal-play journey is still owner playtest work.
class_name Cxm71SeatRouteChecks
extends RefCounted

const CLASSES := ["fighter", "wizard", "cleric", "rogue"]
const COMPANIONS := ["aldric", "mira", "rowan"]
const DUNGEONS := ["ruins_of_ashvale", "caverns_of_gloom", "tower_of_the_lich"]


static func run(_assert: Callable) -> void:
	var saved := {
		"campaign": GameManager.active_campaign,
		"milestones": GameManager.completed_milestones.duplicate(),
		"cleared": GameManager.cleared_dungeons.duplicate(),
		"claimed": GameManager.claimed_rewards.duplicate(),
		"defeated": GameManager.defeated_monsters.duplicate(),
		"recruited": GameManager.recruited_companions.duplicate(),
	}
	for seats in [1, 2, 3, 4]:
		_check_seat_count(_assert, seats)
	_check_daily_supplies(_assert)
	PartyManager.reset()
	PlayerManager.reset()
	GameManager.active_campaign = saved.campaign
	GameManager.completed_milestones.assign(saved.milestones)
	GameManager.cleared_dungeons.assign(saved.cleared)
	GameManager.claimed_rewards.assign(saved.claimed)
	GameManager.defeated_monsters.assign(saved.defeated)
	GameManager.recruited_companions.assign(saved.recruited)


static func _check_seat_count(_assert: Callable, seats: int) -> void:
	var tag := "CXM-71 %d-seat" % seats
	PlayerManager.reset()
	PartyManager.reset()
	GameManager.active_campaign = DataLoader.get_campaign("the_lost_crown")
	GameManager.completed_milestones.clear()
	GameManager.cleared_dungeons.clear()
	GameManager.claimed_rewards.clear()
	GameManager.defeated_monsters.clear()
	GameManager.recruited_companions.clear()

	var seat_characters: Array[Character] = []
	for i in seats:
		var idx := PlayerManager.add_player("Seat %d" % (i + 1))
		var hero := Step31Checks._make_char("Seat%dHero" % (i + 1), "human", CLASSES[i])
		PlayerManager.set_player_character(idx, hero)
		PartyManager.register_player_character(idx, hero)
		seat_characters.append(hero)
	PartyManager.initialize_campaign_companions(GameManager.active_campaign.get("companions", {}))
	var recruited_all := true
	for c in 4 - seats:
		recruited_all = PartyManager.recruit_companion(COMPANIONS[c], c % seats) and recruited_all
	var party: Array[Character] = PartyManager.get_active_characters()
	_assert.call(recruited_all and party.size() == 4, "%s party fills four members with %d companion(s)" % [tag, 4 - seats])
	if 4 - seats < COMPANIONS.size():
		var spare: String = COMPANIONS[4 - seats]
		_assert.call(not PartyManager.recruit_companion(spare, 0) and PartyManager.get_active_characters().size() == 4, "%s a full party refuses %s without losing anyone" % [tag, spare])

	var owners_ok := true
	for slot in PartyManager.party_slots:
		if bool(slot.get("occupied", false)):
			var owner := PlayerManager.get_player_for_party_slot(str(slot.get("slot_id", "")))
			owners_ok = owners_ok and owner >= 0 and owner < seats
	_assert.call(owners_ok, "%s every party member is owned by a real seat" % tag)

	# Four milestones, each once: every member ends at total level 5.
	var first_pass := true
	for milestone in GameManager.get_milestones():
		first_pass = GameManager.check_milestone(str(milestone.get("trigger", ""))) and first_pass
	var replay_refused := true
	for milestone in GameManager.get_milestones():
		replay_refused = not GameManager.check_milestone(str(milestone.get("trigger", ""))) and replay_refused
	var levels_ok := true
	for member in PartyManager.get_active_characters():
		levels_ok = levels_ok and member.level + member.pending_level_ups == 5
	_assert.call(first_pass and replay_refused and GameManager.completed_milestones.size() == 4, "%s earns each of the four milestones exactly once" % tag)
	_assert.call(levels_ok, "%s every member reaches level 5 (earned or pending) after four milestones" % tag)

	# Each dungeon clear pays its fragment once to the party, not once per seat.
	for dungeon_id in DUNGEONS:
		if GameManager.mark_dungeon_cleared(dungeon_id) and GameManager.claim_reward("%s_fragment" % dungeon_id):
			party[0].inventory.add_item("crown_fragment")
		GameManager.mark_dungeon_cleared(dungeon_id)
		if GameManager.claim_reward("%s_fragment" % dungeon_id):
			party[0].inventory.add_item("crown_fragment")
	_assert.call(PartyManager.count_active_item("crown_fragment") == 3, "%s three dungeon clears pay exactly three fragments" % tag)
	_assert.call(not GameManager.are_win_conditions_met(), "%s three fragments alone do not win" % tag)
	GameManager.defeated_monsters.append("lich_king")
	_assert.call(GameManager.are_win_conditions_met(), "%s three fragments plus the Lich King defeat wins" % tag)

	# Wipe only when every member (seat heroes and companions) is down.
	for hero in seat_characters:
		hero.current_hp = 0
		hero.is_alive = false
	_assert.call(PlayerManager.is_party_wiped() == (seats == 4), "%s all seat heroes down %s a wipe" % [tag, "is" if seats == 4 else "with companions standing is not"])
	for member in PartyManager.get_active_characters():
		member.current_hp = 0
		member.is_alive = false
	_assert.call(PlayerManager.is_party_wiped(), "%s every member down is a wipe" % tag)


## Playtest 2026-12-04: the party silently stacked Exhaustion because nothing
## drank and the Waterskin held no water. Dawn now eats/drinks from carried
## supplies (opening a sealed pack if needed); towns refill waterskins.
static func _check_daily_supplies(_assert: Callable) -> void:
	var skin_policy := QuantityRules.policy("waterskin")
	_assert.call(str(skin_policy.get("substance", "")) == "water" and float(skin_policy.get("capacity", 0)) == 4.0, "Survival: the core Waterskin is a measured 4-pint water container")
	var priest := Step31Checks._make_char("PriestKit", "human", "cleric")
	priest.inventory.backpack.clear()
	priest.inventory.add_item("priests_pack")
	_assert.call(not SurvivalRules.carries_water_container(priest), "Survival: a Priest's Pack alone carries no water container, so campaign start must supply a Waterskin")
	var packed := Step31Checks._make_char("PackedTraveler", "human", "fighter")
	packed.inventory.backpack.clear()
	packed.inventory.add_item("explorers_pack")
	_assert.call(SurvivalRules.carries_water_container(packed), "Survival: a sealed Explorer's Pack counts as carrying a Waterskin")
	var notes := SurvivalRules.eat_and_drink_from_supplies(packed)
	_assert.call(packed.inventory.count_item("explorers_pack") == 0 and packed.food_eaten_today_pounds >= 1.0 and packed.water_drank_today_gallons >= 0.5 and notes.is_empty(), "Survival: dawn opens a sealed pack, eats a full ration and drinks the waterskin")
	SurvivalRules.settle_day(packed, 86400)
	_assert.call(packed.exhaustion_level == 0, "Survival: a character with a packed waterskin and rations gains no Exhaustion for the day")
	var empty_notes := SurvivalRules.eat_and_drink_from_supplies(packed)
	_assert.call(empty_notes.any(func(note): return "out of water" in note), "Survival: an empty waterskin the next dawn is reported instead of drunk silently")
	SurvivalRules.settle_day(packed, 2 * 86400)
	var exhaustion_lines := ActivityHistory.get_records().filter(func(record): return str(record.get("title", "")) == "Exhaustion" and "PackedTraveler" in str(record.get("summary", "")))
	_assert.call(packed.exhaustion_level == 1 and not exhaustion_lines.is_empty(), "Survival: going without water adds one Exhaustion level and says so in the Chronicle")
	_assert.call("dehydration" in packed.exhaustion_recovery_blockers, "Survival: thirst Exhaustion blocks Long Rest recovery until the character drinks a full day's water")
	_assert.call(SurvivalRules.refill_water(packed) == 1 and "dehydration" not in packed.exhaustion_recovery_blockers, "Survival: a town well gives a full drink (so thirst Exhaustion can heal) and refills the empty waterskin")
	_assert.call(SurvivalRules.eat_and_drink_from_supplies(packed).all(func(note): return "out of water" not in note), "Survival: after a town refill the next dawn has water again")

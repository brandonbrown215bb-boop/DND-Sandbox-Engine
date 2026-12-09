## Combat Action Resolver
## Implements D&D 5e combat mechanics: attack rolls, spellcasting, healing, and AC protection.
class_name CombatAction
extends RefCounted

static var active_turn_serial: int = 0
static var active_turn_actor_id: int = 0
## Per-source, per-option hit locks live only for the active combat session.
static var bounded_hit_rider_locks: Dictionary = {}
## These locks survive other actors' turns and clear only at the owner's next turn start.
static var bounded_owner_turn_rider_locks: Dictionary = {}
static var active_combat_round: int = 0
static var bounded_round_rider_locks: Dictionary = {}
static var weapon_rider_rolls: Dictionary = {}
static var weapon_rider_roll_serial: int = 0
static var whole_damage_requests: Dictionary = {}
static var whole_damage_request_serial: int = 0


static func advance_combat_turn(actor: Character = null, round_number: int = -1) -> void:
	bounded_hit_rider_locks.clear()
	weapon_rider_rolls.clear()
	if round_number >= 0 and round_number != active_combat_round:
		bounded_round_rider_locks.clear()
	if round_number >= 0:
		active_combat_round = round_number
	active_turn_serial += 1
	active_turn_actor_id = actor.get_instance_id() if actor != null else 0
	if actor != null: MaxHpSourceRules.on_event(actor, "turn_started")
	if actor != null: FeatureModeRules.on_event(actor, "turn_start")

## A room strike takes its own six-second action outside initiative.
static func begin_room_weapon_turn() -> void:
	bounded_hit_rider_locks.clear()
	weapon_rider_rolls.clear()
	active_turn_serial += 1
	active_turn_actor_id = 0


static func reset_bounded_owner_turn_rider_locks() -> void:
	bounded_owner_turn_rider_locks.clear()
	bounded_round_rider_locks.clear()
	weapon_rider_rolls.clear()
	active_combat_round = 0


static func start_bounded_owner_turn_interval(actor: Character) -> void:
	if actor == null or actor.character_id.is_empty():
		return
	bounded_owner_turn_rider_locks.erase(actor.character_id)


## Generic `spell_healing_bonus`: extra healing added to a spell's restored HP.
## `amount` is a shared formula (it may read `selected_slot_level`);
## `requires_spell_slot` and `cast_turn_only` gate when it applies.
static func spell_healing_bonus(caster: Character, slot_level: int, incoming_slot_spent: bool, cast_turn: bool = true) -> int:
	if caster == null:
		return 0
	var effects: Array = []
	for feature in caster.features:
		effects.append_array(caster._feature_effects(feature))
	effects.append_array(ClassProgression.selected_feature_effects(caster))
	var total := 0
	for effect in effects:
		if not effect is Dictionary or str(effect.get("type", "")) != "spell_healing_bonus":
			continue
		if bool(effect.get("requires_spell_slot", false)) and (not incoming_slot_spent or slot_level < 1):
			continue
		if bool(effect.get("cast_turn_only", false)) and not cast_turn:
			continue
		var context := SpellResolutionContext.new()
		context.caster = caster
		context.slot_level = slot_level
		var value := SharedStepExecutor.evaluate_formula(effect.get("amount", 0), SharedStepExecutor.SpellAdapter.new(context), null, [])
		if bool(value.get("success", false)):
			total += maxi(0, int(value.get("value", 0)))
	return total


## Invisibility affects attacks only when the opposing creature cannot perceive
## the invisible creature. Occupied hexes remain legal targets in this game;
## an unperceived target imposes the normal attack disadvantage.
static func is_invisible(entity, include_hidden: bool = true) -> bool:
	if SpellEffects.has_spell(entity, "faerie_fire") or has_condition(entity, "outlined"):
		return false
	if entity is Character:
		return (entity.has_condition("invisible") or (include_hidden and entity.has_condition("hidden"))) and not entity.has_condition("starry_wisp") and not entity.has_condition("invisibility_suppressed")
	if entity is Dictionary:
		var conditions: Dictionary = entity.get("conditions", {})
		return (conditions.has("invisible") or (include_hidden and conditions.has("hidden"))) and not conditions.has("starry_wisp") and not conditions.has("invisibility_suppressed")
	return false


static func reveal_hidden_attacker(attacker: Character) -> void:
	if attacker.has_condition("hidden"): attacker.remove_condition("hidden")
	var actual: Variant = attacker.feature_uses.get("monster_source")
	if actual is Dictionary and has_condition(actual, "hidden"):
		actual.get("conditions", {}).erase("hidden")
		actual.get("condition_sources", {}).erase("hidden")
		SpellEffects.publish_event(actual, {"type":"status", "actor_id":actor_id(actual), "status":"hidden", "state":"removed"})


static func is_unconscious(entity) -> bool:
	if entity is Character:
		return entity.has_condition("unconscious")
	if entity is Dictionary:
		return entity.get("conditions", {}).has("unconscious")
	return false


## Shared SRD consequences queried by the same generic consumers for a
## Character or a monster dictionary. Non-SRD markers stay in the same query
## owners, but are deliberately not listed as SRD condition definitions.
const CONDITION_RULES := {
	"blinded": {"attack_disadvantage": true, "attacks_against_advantage": true, "sight_check_auto_fail": true},
	"charmed": {"cannot_attack_source": true, "cannot_damage_source": true, "source_social_advantage": true},
	"deafened": {"hearing_check_auto_fail": true},
	"frightened": {"attack_disadvantage_in_sight": true, "check_disadvantage_in_sight": true, "cannot_approach_source": true},
	"grappled": {"speed_zero": true},
	"incapacitated": {"incapacitated": true, "ends_concentration": true},
	"invisible": {"attacks_against_disadvantage": true, "attacks_advantage": true},
	"paralyzed": {"incapacitated": true, "speed_zero": true, "save_auto_fail_str_dex": true, "attacks_against_advantage": true, "nearby_hit_critical": true},
	"petrified": {"incapacitated": true, "speed_zero": true, "save_auto_fail_str_dex": true, "attacks_against_advantage": true, "all_damage_resistance": true, "poison_immunity": true},
	"poisoned": {"attack_disadvantage": true, "check_disadvantage": true},
	"prone": {"attack_disadvantage": true, "nearby_attacks_against_advantage": true, "distant_attacks_against_disadvantage": true},
	"restrained": {"speed_zero": true, "attack_disadvantage": true, "attacks_against_advantage": true, "dex_save_disadvantage": true},
	"stunned": {"incapacitated": true, "save_auto_fail_str_dex": true, "attacks_against_advantage": true},
	"unconscious": {"incapacitated": true, "speed_zero": true, "save_auto_fail_str_dex": true, "attacks_against_advantage": true, "nearby_hit_critical": true, "prone": true, "drop_held_items": true},
	"exhaustion": {"check_penalty_per_level": -2, "attack_penalty_per_level": -2, "save_penalty_per_level": -2, "speed_penalty_per_level": -5},
}
## Non-SRD spell-effect markers queried through the same consequence owners.
## "ray_of_enfeeblement" is the legacy marker name kept so older saves keep
## their penalties; new shared definitions grant the neutral "enfeebled".
const MARKER_RULES := {
	"enfeebled": {"str_d20_disadvantage": true, "damage_roll_penalty_d8": true},
	"ray_of_enfeeblement": {"str_d20_disadvantage": true, "damage_roll_penalty_d8": true},
	"enthralled": {"perception_penalty_10": true},
	# Phantasmal Force: a label only; its damage and Study check live on the spell record.
	"phantasm": {},
	# Pass without Trace: a flat bonus per skill (see marker_skill_bonus).
	"veiled": {"skill_check_bonus": {"Stealth": 10}},
	# Calm-style markers: suppress_<condition> both suppresses an existing
	# condition and blocks new ones while the marker lasts; attitude_indifferent
	# makes a Hostile Influence attitude read Indifferent and ends on damage.
	"calmed": {"suppress_charmed": true, "suppress_frightened": true},
	"calmed_indifferent": {"attitude_indifferent": true, "ends_on_damage": true, "ends_on_seen_ally_damage": true},
	# Curse-style markers. check_save_disadvantage_<abl>: Disadvantage on that
	# ability's checks and saves. attack_disadvantage_vs_source: Disadvantage on
	# attacks against the record's caster. turn_start_save_or_dodge: a save at
	# the start of each turn in combat or take the Dodge action. source_damage_rider:
	# the record's caster adds rider dice (MARKER_RIDERS) when it deals damage.
	"cursed_str": {"check_save_disadvantage_str": true},
	"cursed_dex": {"check_save_disadvantage_dex": true},
	"cursed_con": {"check_save_disadvantage_con": true},
	"cursed_int": {"check_save_disadvantage_int": true},
	"cursed_wis": {"check_save_disadvantage_wis": true},
	"cursed_cha": {"check_save_disadvantage_cha": true},
	"cursed_attack_source": {"attack_disadvantage_vs_source": true},
	"cursed_dodge": {"turn_start_save_or_dodge": true},
	"cursed_necrotic": {"source_damage_rider": true},
	# Hex-style markers: Disadvantage on that ability's checks only (not saves).
	"hexed_str": {"check_disadvantage_str": true},
	"hexed_dex": {"check_disadvantage_dex": true},
	"hexed_con": {"check_disadvantage_con": true},
	"hexed_int": {"check_disadvantage_int": true},
	"hexed_wis": {"check_disadvantage_wis": true},
	"hexed_cha": {"check_disadvantage_cha": true},
	# Stinking Cloud-style: the creature can't take an action or a Bonus Action.
	"nauseated": {"no_action_or_bonus": true},
	# Haste/Slow-style time markers; numeric parts live in MARKER_NUMBERS.
	"hasted": {"dex_save_advantage": true, "extra_limited_action": true},
	"slowed": {"no_reactions": true, "action_or_bonus": true, "single_attack": true, "somatic_failure": true},
	# Batch 009 markers. Size-change markers keep the names PhysicalFactsRules
	# already reads for size; weapon_damage_d4_* adjusts weapon attack damage.
	"enlarge": {"check_save_advantage_str": true, "weapon_damage_d4_bonus": true},
	"reduce": {"check_save_disadvantage_str": true, "weapon_damage_d4_penalty": true},
	# Fear-style: on its turn the holder Dashes away from the source's caster.
	"fleeing": {"flees_source": true},
	# Gaseous Form-style: misty body.
	"gaseous": {"resist_physical": true, "suppress_prone": true, "save_advantage_str": true, "save_advantage_dex": true, "save_advantage_con": true, "no_attacks_or_spells": true, "gaseous_movement": true},
	# Blink-style: on the Ethereal Plane; creatures elsewhere can't see, locate or target it.
	"ethereal": {"untargetable": true},
	"blinking": {},
	# Feather Fall-style: the next landing deals no falling damage and ends the source.
	"feather_falling": {"no_fall_damage": true},
	# Guiding Bolt-style: the next attack roll against the holder has Advantage
	# and uses the marker up. "guiding_bolt" is the legacy save name.
	"guided": {"next_attack_against_advantage": true},
	"guiding_bolt": {"next_attack_against_advantage": true},
	# Divine Favor-style: the holder's own record carries holder_weapon_rider.
	"empowered_weapons": {},
	# Aura of Life-style: resist_<type> grants Resistance to that damage type;
	# max_hp_protected stops Hit Point maximum reductions.
	"life_warded": {"resist_necrotic": true, "max_hp_protected": true},
	# Conjure Animals-style: Advantage on Strength saves near a summoned pack.
	"pack_braced": {"save_advantage_str": true},
}

## Numeric marker consequences: AC, a save bonus per ability and a Speed multiplier.
const MARKER_NUMBERS := {
	"hasted": {"ac": 2, "speed_multiplier": 2.0},
	"slowed": {"ac": -2, "save": {"DEX": -2}, "speed_multiplier": 0.5},
}

static func marker_ac_bonus(entity) -> int:
	var total := 0
	for marker in MARKER_NUMBERS:
		if has_condition(entity, marker): total += int(MARKER_NUMBERS[marker].get("ac", 0))
	return total

static func marker_save_bonus(entity, ability: String) -> int:
	var total := 0
	for marker in MARKER_NUMBERS:
		if has_condition(entity, marker): total += int(MARKER_NUMBERS[marker].get("save", {}).get(ability.to_upper(), 0))
	return total

static func marker_speed(entity, speed: int) -> int:
	var multiplier := 1.0
	for marker in MARKER_NUMBERS:
		if has_condition(entity, marker): multiplier *= float(MARKER_NUMBERS[marker].get("speed_multiplier", 1.0))
	return int(floor(speed * multiplier))

static func has_marker(entity, consequence: String) -> bool:
	return entity != null and not conditions_with_consequence(entity, consequence).is_empty()

## Data for markers carrying source_damage_rider / turn_start_save_or_dodge.
const MARKER_RIDERS := {"cursed_necrotic": {"dice": "1d8", "damage_type": "necrotic", "label": "Curse"}}
const MARKER_TURN_SAVES := {"cursed_dodge": {"ability": "WIS"}}

## Caster ids of the spell records that granted a marker with this consequence.
static func marker_source_ids(entity, consequence: String) -> Array[String]:
	var ids: Array[String] = []
	if entity == null: return ids
	for condition in conditions_with_consequence(entity, consequence):
		for record in SpellEffects.records(entity).values():
			if record is Dictionary and condition in record.get("conditions", []):
				var owner := str(record.get("caster_id", ""))
				if not owner.is_empty() and owner not in ids: ids.append(owner)
	return ids

## True when a marker gives the attacker Disadvantage on attacks against this target.
static func attack_disadvantage_against(attacker, target) -> bool:
	if attacker == null or target == null: return false
	var target_id := actor_id(target)
	return TetherRules.grip_attack_disadvantage(attacker, target) or (not target_id.is_empty() and target_id in marker_source_ids(attacker, "attack_disadvantage_vs_source"))

## Disadvantage on ability checks of this ability from check_save_disadvantage markers.
static func check_has_marker_disadvantage(entity, ability: String) -> bool:
	return save_has_marker_disadvantage(entity, ability) or (not ability.is_empty() and not conditions_with_consequence(entity, "check_disadvantage_" + ability.to_lower()).is_empty())

## Disadvantage on saving throws of this ability from check_save_disadvantage markers.
static func save_has_marker_disadvantage(entity, ability: String) -> bool:
	return not ability.is_empty() and not conditions_with_consequence(entity, "check_save_disadvantage_" + ability.to_lower()).is_empty()

## Rider packets for an attack-roll hit or spell damage occurrence, rolled once.
## A critical hit doubles the rider dice. Callers settle them in the same damage
## occurrence after the primary damage, and only when it already dealt damage.
static func marker_rider_packets(target, source_character: Character, critical: bool = false, attack_roll_hit: bool = false) -> Array[Dictionary]:
	var packets: Array[Dictionary] = []
	for rider in marker_damage_riders(target, source_character, attack_roll_hit):
		var formula := str(rider.dice)
		var detail := Dice.parse_dice_details(formula, {}, source_character)
		if critical:
			var critical_detail := Dice.parse_dice_details(formula, {}, source_character)
			detail["final_total"] = int(detail.get("final_total", 0)) + int(critical_detail.get("final_total", 0))
			for term in critical_detail.get("dice_terms", []):
				var labeled: Dictionary = term.duplicate(true)
				labeled["label"] = "Critical %s" % str(labeled.get("label", "damage die"))
				detail["dice_terms"].append(labeled)
		packets.append({"details": detail, "formula": formula, "type": str(rider.damage_type), "label": str(rider.label), "component_id": "marker_rider:%s" % str(rider.condition), "marker_condition": str(rider.condition), "requires_prior_damage": bool(rider.get("requires_prior_damage", true)), "unscaled": true})
	return packets

## Direct spell damage outside SpellDamageRolls (zone ticks): the primary packet
## and any marker rider packets the caster owes, settled in one occurrence.
static func resolve_spell_damage_occurrence(target, amount: int, damage_type: String, caster: Character) -> Dictionary:
	var occurrence_id := WardRules.next_damage_occurrence_id()
	var decisions := DamageResponseRules.begin({}, occurrence_id, caster)
	var receipt := resolve_damage(target, amount, damage_type, decisions, false, false, caster, occurrence_id)
	var rider_receipts: Array = []
	for packet in marker_rider_packets(target, caster):
		if int(receipt.get("resolved", 0)) <= 0: break
		var rider := resolve_damage(target, int(packet.details.get("final_total", 0)), str(packet.type), decisions, false, false, caster, occurrence_id)
		rider["label"] = str(packet.label)
		rider["damage_type"] = str(packet.type)
		rider_receipts.append(rider)
		for key in ["damage", "raw", "resolved", "hp_loss", "absorbed", "temp_hp_absorbed", "ward_absorbed"]:
			receipt[key] = int(receipt.get(key, 0)) + int(rider.get(key, 0))
		for key in ["hp_after", "temp_hp_after", "is_alive_after"]:
			receipt[key] = rider.get(key, receipt.get(key))
		receipt["knocked_out"] = bool(receipt.get("knocked_out", false)) or bool(rider.get("knocked_out", false))
	if not rider_receipts.is_empty(): receipt["marker_rider_receipts"] = rider_receipts
	return receipt

## Rider damage owed when source deals damage to a marked target: [{dice, damage_type, label, condition}].
## True when the target's condition is "yours": a spell source record from this
## actor grants it. A condition no spell record grants (an ordinary one) counts
## for anyone.
static func condition_owned_by(target, condition: String, actor: Character) -> bool:
	var granting: Array = SpellEffects.records(target).values().filter(func(r): return r is Dictionary and condition in r.get("conditions", []))
	if granting.is_empty(): return true
	var owner_id := SpellEffects.caster_id(actor)
	return granting.any(func(r): return str(r.get("caster_id", "")) == owner_id)


## True when the actor's own spell source on this target grants Advantage on
## checks of this skill made to find it (SharedSpell check_advantage_to_find).
static func has_find_advantage(actor: Character, target, skill: String) -> bool:
	if actor == null or target == null: return false
	var owner_id := SpellEffects.caster_id(actor)
	for record in SpellEffects.records(target).values():
		if record is Dictionary and str(record.get("caster_id", "")) == owner_id and skill in record.get("find_advantage_skills", []) and record.get("conditions", []).any(func(c): return has_condition(target, str(c))):
			return true
	return false


## True when this observer's own spell source on the target says the caster
## always knows its location (SharedSpell caster_knows_location): the target
## can't be Hidden from that observer and Invisible gives it no benefit against it.
static func knows_location_by_source(observer, target) -> bool:
	if not observer is Character or target == null: return false
	var owner_id := SpellEffects.caster_id(observer)
	for record in SpellEffects.records(target).values():
		if record is Dictionary and bool(record.get("caster_knows_location", false)) and str(record.get("caster_id", "")) == owner_id and record.get("conditions", []).any(func(c): return has_condition(target, str(c))):
			return true
	return false


static func marker_damage_riders(target, source_character: Character, attack_roll_hit: bool = false) -> Array[Dictionary]:
	var riders: Array[Dictionary] = []
	if target == null or source_character == null: return riders
	var source_id := SpellEffects.caster_id(source_character)
	# Data riders (SharedSpell source_damage_rider) ride on the granting source record.
	for record in SpellEffects.records(target).values():
		if not record is Dictionary or not record.has("damage_rider") or str(record.get("caster_id", "")) != source_id: continue
		var data: Dictionary = record["damage_rider"]
		var held: Array = record.get("conditions", []).filter(func(c): return has_condition(target, str(c)))
		if held.is_empty(): continue
		var on_hit := str(data.get("trigger", "")) == "attack_roll_hit"
		if on_hit and not attack_roll_hit: continue
		var dice := str(data.get("dice", ""))
		for effect in source_character.get_feature_effects("spell_damage_dice_override"):
			if str(effect.get("spell_id", "")) == str(record.get("spell_id", "")): dice = str(effect.get("dice", dice))
		riders.append({"dice": dice, "damage_type": str(data.get("damage_type", "")), "label": str(data.get("label", record.get("spell_id", ""))), "condition": str(held[0]), "requires_prior_damage": not on_hit})
	for condition in conditions_with_consequence(target, "source_damage_rider"):
		for record in SpellEffects.records(target).values():
			if record is Dictionary and condition in record.get("conditions", []) and str(record.get("caster_id", "")) == source_id and MARKER_RIDERS.has(condition):
				var rider: Dictionary = MARKER_RIDERS[condition].duplicate()
				rider["condition"] = condition
				riders.append(rider)
				break
	return riders

## Start-of-turn marker save in combat. Returns {forced_dodge, saved, total, dc, condition} or {} when none applies.
static func resolve_turn_start_marker_save(entity) -> Dictionary:
	for condition in conditions_with_consequence(entity, "turn_start_save_or_dodge"):
		for record in SpellEffects.records(entity).values():
			if record is Dictionary and condition in record.get("conditions", []):
				var ability := str(MARKER_TURN_SAVES.get(condition, {}).get("ability", "WIS"))
				var dc := int(record.get("save_dc", 10))
				var total: int = int(entity.saving_throw_test_to_dc(ability, dc).get("total", 0)) if entity is Character else BarbarianRules.roll_monster_save(entity, ability)
				return {"forced_dodge": total < dc, "saved": total >= dc, "total": total, "dc": dc, "ability": ability, "condition": condition}
	return {}

## True when a marker on the entity suppresses (and grants immunity to) the
## condition. Reads raw marker storage so suppression never recurses.
static func marker_suppresses(entity, condition: String) -> bool:
	if entity == null or condition.is_empty() or MARKER_RULES.has(condition):
		return false
	var raw: Dictionary = entity.conditions if entity is Character else (entity.get("conditions", {}) if entity is Dictionary else {})
	for marker in MARKER_RULES:
		if raw.has(marker) and bool(MARKER_RULES[marker].get("suppress_" + condition, false)):
			return true
	return false

## Flat penalty to Wisdom (Perception) checks and Passive Perception from
## any condition/marker carrying the perception_penalty_10 consequence (not stacking).
static func perception_penalty(entity) -> int:
	return -10 if not conditions_with_consequence(entity, "perception_penalty_10").is_empty() else 0

static func condition_rule(condition: String, consequence: String) -> bool:
	return bool(CONDITION_RULES.get(condition, MARKER_RULES.get(condition, {})).get(consequence, false))

## Flat skill-check bonuses carried by markers (rules with `skill_check_bonus`).
static func marker_skill_bonus(entity, skill: String) -> int:
	var total := 0
	for marker in MARKER_RULES:
		var bonus: Variant = MARKER_RULES[marker].get("skill_check_bonus")
		if bonus is Dictionary and has_condition(entity, str(marker)): total += int(bonus.get(skill, 0))
	return total


static func conditions_with_consequence(entity, consequence: String) -> Array[String]:
	var matches: Array[String] = []
	for condition in CONDITION_RULES.keys() + MARKER_RULES.keys():
		if condition_rule(str(condition), consequence) and has_condition(entity, str(condition)):
			matches.append(str(condition))
	return matches


static func is_incapacitated(entity) -> bool:
	return not conditions_with_consequence(entity, "incapacitated").is_empty()


static func is_speed_zero(entity, ignore_restrained: bool = false) -> bool:
	for condition in CONDITION_RULES:
		if ignore_restrained and condition == "restrained":
			continue
		if condition_rule(str(condition), "speed_zero") and has_condition(entity, str(condition)):
			return true
	if has_condition(entity, "resilient_sphere") or has_condition(entity, "power_word_stun_speed_zero") or has_condition(entity, "speed_zero"):
		return true
	return false


static func save_auto_fails(entity, ability: String) -> bool:
	if ability.to_upper() not in ["STR", "DEX"]:
		return false
	return not conditions_with_consequence(entity, "save_auto_fail_str_dex").is_empty()


## Dodge ends when lost; curing the disabling condition cannot restore it.
static func end_invalid_dodge(entity) -> void:
	if not has_condition(entity, "dodging"): return
	var speed: int = entity.get_speed() if entity is Character else FighterRules.monster_speed(entity)
	if not is_incapacitated(entity) and speed > 0: return
	if entity is Character: entity.remove_condition("dodging")
	else:
		entity.get("conditions", {}).erase("dodging")
		entity.get("condition_sources", {}).erase("dodging")


static func dodge_active(entity) -> bool:
	end_invalid_dodge(entity)
	return has_condition(entity, "dodging")


static func save_has_advantage(entity, ability: String) -> bool:
	if save_has_marker_advantage(entity, ability): return true
	return ability.to_upper() == "DEX" and (dodge_active(entity) or has_marker(entity, "dex_save_advantage"))


## Batch 009: Advantage from markers on saves (save_advantage_<abl>) and on
## checks and saves (check_save_advantage_<abl>).
static func save_has_marker_advantage(entity, ability: String) -> bool:
	var a := ability.to_lower()
	return not a.is_empty() and (has_marker(entity, "save_advantage_" + a) or has_marker(entity, "check_save_advantage_" + a))


static func check_has_marker_advantage(entity, ability: String) -> bool:
	return not ability.is_empty() and has_marker(entity, "check_save_advantage_" + ability.to_lower())


## Batch 009: Bludgeoning/Piercing/Slashing Resistance from a marker.
static func marker_resists(entity, damage_type: String) -> bool:
	if damage_type in ["bludgeoning", "piercing", "slashing"] and has_marker(entity, "resist_physical"): return true
	return not damage_type.is_empty() and has_marker(entity, "resist_" + damage_type)


static func save_has_disadvantage(entity, ability: String) -> bool:
	var upper := ability.to_upper()
	if entity is Character and upper in ["STR", "DEX"] and entity.untrained_worn_armor(): return true
	if upper == "DEX" and condition_rule("restrained", "dex_save_disadvantage") and has_condition(entity, "restrained"):
		return true
	if upper == "STR" and not conditions_with_consequence(entity, "str_d20_disadvantage").is_empty():
		return true
	if save_has_marker_disadvantage(entity, upper):
		return true
	return false


static func attack_target_grants_advantage(target_entity, attack_distance_hexes: int = 1, perception_handles_blindness: bool = false) -> bool:
	for condition in conditions_with_consequence(target_entity, "attacks_against_advantage"):
		if condition == "blinded" and perception_handles_blindness: continue
		if has_condition(target_entity, condition):
			return true
	if has_condition(target_entity, "prone") and attack_distance_hexes <= 1:
		return true
	return false


static func attack_target_imposes_disadvantage(target_entity, attack_distance_hexes: int = 1, sees_attacker: bool = true) -> bool:
	if has_condition(target_entity, "prone") and attack_distance_hexes > 1:
		return true
	if dodge_active(target_entity) and sees_attacker:
		return true
	return false


static func attacker_has_condition_disadvantage(attacker, ability: String = "", decisions: Dictionary = {}) -> bool:
	if attacker is Character and ability.to_upper() in ["STR", "DEX"] and attacker.untrained_worn_armor(): return true
	for condition in conditions_with_consequence(attacker, "attack_disadvantage"):
		if condition == "blinded" and bool(decisions.get("perception_handles_blindness", false)): continue
		if has_condition(attacker, condition):
			return true
	if has_condition(attacker, "frightened") and not bool(decisions.get("frightened_source_out_of_sight", false)):
		return true
	if ability.to_upper() == "STR" and not conditions_with_consequence(attacker, "str_d20_disadvantage").is_empty():
		return true
	if has_condition(attacker, "vicious_mockery_disadvantage") or has_condition(attacker, "next_attack_disadvantage"):
		return true
	var attack_target_id := str(decisions.get("attack_target_id", ""))
	if not attack_target_id.is_empty() and attack_target_id in marker_source_ids(attacker, "attack_disadvantage_vs_source"):
		return true
	return false


static func actor_id(entity) -> String:
	if entity is Character:
		return SpellEffects.caster_id(entity)
	if entity is Dictionary:
		if entity.get("character") is Character:
			return actor_id(entity["character"])
		return str(entity.get("character_id", entity.get("id", ""))).strip_edges()
	return ""


static func _append_unique_id(out: Array[String], value: String) -> void:
	var trimmed := value.strip_edges()
	if not trimmed.is_empty() and trimmed not in ["ordinary", "turn_undead", "abjure_foes"] and trimmed not in out:
		out.append(trimmed)


static func charmer_ids(entity) -> Array[String]:
	var ids: Array[String] = []
	if entity == null or marker_suppresses(entity, "charmed"):
		return ids
	if entity is Dictionary:
		for raw_id in entity.get("animal_friendship_caster_ids", []):
			_append_unique_id(ids, str(raw_id))
	if not has_condition(entity, "charmed"):
		return ids
	if entity is Dictionary:
		_append_unique_id(ids, str(entity.get("charmer_id", "")))
		for raw_id in entity.get("charmer_ids", []):
			_append_unique_id(ids, str(raw_id))
	elif entity is Character:
		_append_unique_id(ids, str(entity.feature_uses.get("charmer_id", "")))
		var charmer_list: Variant = entity.feature_uses.get("charmer_ids", [])
		if charmer_list is Array:
			for raw_id in charmer_list:
				_append_unique_id(ids, str(raw_id))
	for record in SpellEffects.records(entity).values():
		if record is Dictionary and "charmed" in record.get("conditions", []):
			_append_unique_id(ids, str(record.get("caster_id", "")))
	var sources: Dictionary = entity.condition_sources if entity is Character else entity.get("condition_sources", {}) if entity is Dictionary else {}
	var charm_grants: Variant = sources.get("charmed", {})
	if charm_grants is Dictionary:
		for source_key in charm_grants.keys():
			var key_str := str(source_key)
			_append_unique_id(ids, condition_source_actor_id(entity, key_str))
	return ids


static func is_charmed_by(entity, target_actor_or_id) -> bool:
	var charmers := charmer_ids(entity)
	if charmers.is_empty():
		return false
	if target_actor_or_id is String:
		return str(target_actor_or_id).strip_edges() in charmers
	var tid := actor_id(target_actor_or_id)
	if not tid.is_empty() and tid in charmers:
		return true
	if target_actor_or_id is Character and not target_actor_or_id.character_name.is_empty() and target_actor_or_id.character_name in charmers:
		return true
	if target_actor_or_id is Dictionary:
		var inner_char: Variant = target_actor_or_id.get("character")
		if inner_char is Character and (inner_char.character_id in charmers or inner_char.character_name in charmers):
			return true
		var name_str := str(target_actor_or_id.get("name", "")).strip_edges()
		if not name_str.is_empty() and name_str in charmers:
			return true
	return false


## A creature won't choose to attack its charmer or anyone it is currently
## Indifferent toward (Calm Emotions' attitude marker and its chosen scope).
static func avoids_attacking(entity, target) -> bool:
	if is_charmed_by(entity, target): return true
	var tid: String = str(target).strip_edges() if target is String else actor_id(target)
	return not tid.is_empty() and InfluenceRules.indifferent_toward(entity, tid)


static func frightened_source_ids(entity) -> Array[String]:
	var ids: Array[String] = []
	if not has_condition(entity, "frightened"):
		return ids
	if entity is Dictionary:
		_append_unique_id(ids, str(entity.get(PaladinRules.ABJURE_FOES_CASTER_ID, "")))
		_append_unique_id(ids, str(entity.get("frightened_source_id", "")))
		for raw_id in entity.get("frightened_source_ids", []):
			_append_unique_id(ids, str(raw_id))
	elif entity is Character:
		_append_unique_id(ids, str(entity.feature_uses.get("frightened_source_id", "")))
		var source_list: Variant = entity.feature_uses.get("frightened_source_ids", [])
		if source_list is Array:
			for raw_id in source_list:
				_append_unique_id(ids, str(raw_id))
	for record in SpellEffects.records(entity).values():
		if record is Dictionary and "frightened" in record.get("conditions", []):
			_append_unique_id(ids, str(record.get("caster_id", "")))
	var sources: Dictionary = entity.condition_sources if entity is Character else entity.get("condition_sources", {}) if entity is Dictionary else {}
	var fear_grants: Variant = sources.get("frightened", {})
	if fear_grants is Dictionary:
		for source_key in fear_grants.keys():
			var key_str := str(source_key)
			_append_unique_id(ids, condition_source_actor_id(entity, key_str))
	return ids


## Managed grants carry their actor identity explicitly. Only old native spell
## grants encode it in the key; a raw actor ID may itself contain colons.
static func condition_source_actor_id(entity, source: String) -> String:
	if entity is Dictionary and entity.get("turn_undead_casters", {}).has(source):
		return str(entity.turn_undead_casters[source])
	var record: Dictionary = SpellEffects.records(entity).get(source, {})
	if not record.is_empty(): return str(record.get("caster_id", ""))
	if source.begins_with("spell:"):
		var serial_at := source.rfind(":")
		return source.substr(6, serial_at - 6) if serial_at > 6 else ""
	var prefix := source.get_slice(":", 0)
	if ":" in source and not DataLoader.get_spell(prefix).is_empty():
		return source.substr(prefix.length() + 1)
	return source


static func frightened_source_positions(entity, candidate_entities: Array) -> Array[Vector2i]:
	var positions: Array[Vector2i] = []
	if not has_condition(entity, "frightened"):
		return positions
	if entity is Dictionary and entity.get("frightened_source_position") is Vector2i:
		positions.append(entity["frightened_source_position"])
	var source_ids := frightened_source_ids(entity)
	if source_ids.is_empty():
		return positions
	for candidate in candidate_entities:
		if not candidate is Dictionary:
			continue
		var candidate_char: Variant = candidate.get("character")
		var is_alive: bool = candidate_char.is_alive if candidate_char is Character else bool(candidate.get("is_alive", true))
		if not is_alive:
			continue
		var cid := actor_id(candidate)
		var cname: String = str(candidate_char.character_name) if candidate_char is Character else str(candidate.get("name", ""))
		var raw_id := str(candidate.get("id", ""))
		if (not cid.is_empty() and cid in source_ids) or (not cname.is_empty() and cname in source_ids) or (not raw_id.is_empty() and raw_id in source_ids):
			var pos: Variant = candidate.get("hex_position")
			if pos is Vector2i and pos not in positions:
				positions.append(pos)
	return positions


static func frightened_forbids_movement_closer(entity, origin: Vector2i, destination: Vector2i, candidate_entities: Array) -> bool:
	for source_pos in frightened_source_positions(entity, candidate_entities):
		if HexUtils.get_distance(destination, source_pos) < HexUtils.get_distance(origin, source_pos):
			return true
	return false


static func is_frightened_source_in_sight(entity, origin: Vector2i, candidate_entities: Array, grid: HexGrid = null) -> bool:
	if not has_condition(entity, "frightened"):
		return false
	var source_ids := frightened_source_ids(entity)
	if frightened_source_positions(entity, candidate_entities).is_empty():
		return source_ids.is_empty()
	for candidate in candidate_entities:
		if not candidate is Dictionary:
			continue
		var actor: Variant = candidate.get("character", candidate)
		var pos: Variant = candidate.get("hex_position")
		if not pos is Vector2i:
			continue
		var ids := [actor_id(candidate), str(candidate.get("name", "")), str(candidate.get("id", ""))]
		if actor is Character:
			ids.append(actor.character_name)
		for id in ids:
			if str(id) in source_ids and (grid == null or is_visible_source_to(entity, actor, origin, pos, grid)):
				return true
	return false


## Current AC of a player Character or monster Dictionary, before cover.
static func entity_ac(target) -> int:
	if target is Character: return target.get_ac()
	if target is Dictionary: return SpellEffects.effective_ac(target, int(target.get("armor_class", 10)) + (2 if has_condition(target, "shield_of_faith") else 0)) + HitWardRules.ac_bonus(target)
	return 10


static func has_condition(entity, condition: String) -> bool:
	if entity is Character:
		return entity.has_condition(condition)
	if entity is Dictionary:
		var conds: Dictionary = entity.get("conditions", {})
		if condition == "prone" and conds.has("unconscious") and not is_immune_to_condition(entity, "prone"):
			return not marker_suppresses(entity, "prone")
		return conds.has(condition) and not marker_suppresses(entity, condition)
	return false


static func is_visible_source_to(entity, source, origin: Vector2i, source_coord: Vector2i, grid: HexGrid) -> bool:
	if entity == null or source == null or grid == null:
		return false
	return CombatPerception.can_see_target(entity, source, origin, source_coord, grid)


static func can_locate_target(observer, target, origin: Vector2i, target_coord: Vector2i, grid: HexGrid) -> bool:
	return CombatPerception.can_locate_target(observer, target, origin, target_coord, grid)


static func is_immune_to_condition(entity, condition: String) -> bool:
	if entity == null or condition.is_empty():
		return false
	if condition == "poisoned" and has_condition(entity, "petrified"):
		return true
	if marker_suppresses(entity, condition):
		return true
	if SourceBenefitRules.is_immune_to_condition(entity, condition):
		return true
	if entity is Dictionary:
		return condition in entity.get("condition_immunities", [])
	if entity is not Character:
		return false
	var race: Dictionary = DataLoader.get_race(entity.race_id)
	for race_trait in race.get("traits", []):
		for effect in race_trait.get("effects", []):
			if str(effect.get("type", "")) == "immunity" and str(effect.get("condition", "")) == condition:
				return true
	for feature in entity.features:
		for effect in feature.get("effects", []) + feature.get("passive_effects", []):
			if str(effect.get("type", "")) == "immunity" and str(effect.get("condition", "")) == condition:
				return true
	return false


static func is_immune_to_magical_sleep(entity) -> bool:
	if entity is Dictionary:
		var immunities: Array = entity.get("condition_immunities", [])
		return bool(entity.get("does_not_sleep", false)) or "magical_sleep" in immunities or "exhaustion" in immunities
	if entity is not Character:
		return false
	var race: Dictionary = DataLoader.get_race(entity.race_id)
	for race_trait in race.get("traits", []):
		for effect in race_trait.get("effects", []):
			if str(effect.get("type", "")) == "immunity" and str(effect.get("condition", "")) in ["magical_sleep", "exhaustion"]:
				return true
	for feature in entity.features:
		for effect in feature.get("effects", []) + feature.get("passive_effects", []):
			if str(effect.get("type", "")) == "immunity" and str(effect.get("condition", "")) in ["magical_sleep", "exhaustion"]:
				return true
	return false


static func is_paralyzed(entity) -> bool:
	return has_condition(entity, "paralyzed")


static func is_same_character(left, right) -> bool:
	return left is Character and right is Character and left == right


static func resolve_hold_monster_repeat_save(target, save_dc: int, source: String = "") -> Dictionary:
	if not has_condition(target, "paralyzed"):
		return {"success": false, "message": "The target is not held by Hold Monster."}
	var total := 0
	if target is Character:
		total = int(target.saving_throw_test_to_dc("WIS", save_dc).get("total", 0))
	elif target is Dictionary:
		total = BarbarianRules.roll_monster_save(target, "WIS")
	var saved := total >= save_dc
	if saved:
		if not source.is_empty():
			SpellEffects.remove(target, source)
		elif target is Character:
			target.remove_condition("paralyzed")
		elif target is Dictionary:
			target.get("conditions", {}).erase("paralyzed")
			target.get("condition_sources", {}).erase("paralyzed")
	return {"success": true, "saved": saved, "total": total, "save_dc": save_dc}

## Batch 008: decoys on a spell-effect record (Mirror Image's duplicates). When
## an attack roll hits the holder, roll a d6 per remaining decoy; any 3+ means a
## decoy is hit instead and destroyed. An attacker that is Blinded or has
## Blindsight/Truesight in range is unaffected. The source ends with its last decoy.
## Checks may queue exact d6 faces in test_decoy_rolls.
static var test_decoy_rolls: Array = []

static func resolve_decoy_hit(target_entity, attacker, distance_feet: int) -> Dictionary:
	if target_entity == null: return {}
	for source in SpellEffects.records(target_entity).keys():
		var record: Dictionary = SpellEffects.records(target_entity).get(source, {})
		var remaining := int(record.get("decoys", 0))
		if remaining <= 0: continue
		if attacker != null and (has_condition(attacker, "blinded") or CombatPerception._has_blindsight(attacker, distance_feet) or CombatPerception._has_truesight(attacker, distance_feet)):
			return {"diverted": false, "unaffected": true, "remaining": remaining}
		var faces: Array = []
		for _i in remaining:
			faces.append(int(test_decoy_rolls.pop_front()) if not test_decoy_rolls.is_empty() else Dice.roll(6))
		if not faces.any(func(f): return int(f) >= 3):
			return {"diverted": false, "faces": faces, "remaining": remaining}
		remaining -= 1
		record["decoys"] = remaining
		var spell_name := str(DataLoader.get_spell(str(record.get("spell_id", ""))).get("name", "A decoy"))
		var holder: String = target_entity.character_name if target_entity is Character else str(target_entity.get("name", "the target"))
		var message := "The attack strikes one of %s's %s duplicates instead (%d left)." % [holder, spell_name, remaining]
		if remaining <= 0:
			SpellEffects.remove(target_entity, str(source), "decoys_destroyed")
			message += " %s ends." % spell_name
		return {"diverted": true, "faces": faces, "remaining": remaining, "source_id": str(source), "message": message}
	return {}

## Batch 008: damage-triggered repeat saves made by the latest damage (for checks and logs).
static var last_damage_repeat_saves: Array[Dictionary] = []

static func is_alive_entity(entity) -> bool:
	if entity is Character: return entity.is_alive and entity.current_hp > 0
	return entity is Dictionary and bool(entity.get("is_alive", true)) and int(entity.get("current_hp", 1)) > 0

static func resolve_condition_spell_repeat_save(target, source: String, advantage: bool = false) -> Dictionary:
	var record: Dictionary = SpellEffects.records(target).get(source, {})
	var spell_id := str(record.get("spell_id", ""))
	var shared_spell := DataLoader.get_spell(spell_id)
	if SharedSpell.uses(shared_spell):
		if not shared_spell.has("repeat_save") or record.get("conditions", []).is_empty() or SpellEffects.repeat_save_stage_final(target, source):
			return {"success": false}
		var shared_dc := int(record["save_dc"]) + int(record.get("repeat_save_dc_adjustment", 0))
		var shared_ability := str(shared_spell["repeat_save"])
		var shared_total: int = int(target.saving_throw_test_to_dc(shared_ability, shared_dc, advantage).get("total", 0)) if target is Character else BarbarianRules.roll_monster_save(target, shared_ability, null, advantage)
		var shared_saved := shared_total >= shared_dc
		var progress := SpellEffects.record_shared_repeat_save(target, source, shared_saved, shared_total, shared_dc)
		return {"success": true, "saved": shared_saved, "total": shared_total, "save_dc": shared_dc, "spell_id": spell_id, "source_id": source, "caster_id": str(record.get("caster_id", "")), "recipient_id": str(record.get("recipient_id", SpellEffects.caster_id(target) if target is Character else target.get("id", ""))), "purpose_id": str(record.get("repeat_save_purpose", "repeat_save")), "save_context": record.get("repeat_save_context", {}).duplicate(true), "attempt": int(progress.get("attempt", 0)), "stage_index": int(progress.get("stage_index", -1)), "stage_successes": int(progress.get("stage_successes", 0)), "dc_adjustment": int(progress.get("dc_adjustment", 0)), "ended": bool(progress.get("ended", false))}
	if spell_id not in ["hold_person", "hold_monster", "ray_of_enfeeblement", "power_word_stun", "blindness/deafness", "sunburst"] or (spell_id not in ["power_word_stun", "blindness/deafness", "sunburst"] and not bool(record.get("concentration", false))):
		return {"success": false}
	var ability := str(DataLoader.get_spell(spell_id).get("repeat_save_ability", DataLoader.get_spell(spell_id).get("save", "WIS")))
	var dc := int(record["save_dc"])
	var total: int = int(target.saving_throw_test_to_dc(ability, dc).get("total", 0)) if target is Character else BarbarianRules.roll_monster_save(target, ability)
	var saved := total >= dc
	if saved:
		SpellEffects.remove(target, source, "repeat_save_succeeded", {"ability": ability, "total": total, "dc": dc})
		return {"success": true, "saved": true, "total": total, "save_dc": dc, "spell_id": spell_id}
	if spell_id == "sunburst":
		# Sunburst's one-minute duration is measured on the affected creature's
		# turns; a caster-owned round timer could expire before that creature acts.
		SpellEffects._advance(target, source, 6)
		return {"success": true, "saved": false, "total": total, "save_dc": dc, "spell_id": spell_id}
	return {"success": true, "saved": false, "total": total, "save_dc": dc, "spell_id": spell_id}


static func can_perceive_invisible(entity, distance_feet: int) -> bool:
	if entity == null or distance_feet < 0: return false
	if CombatPerception._has_blindsight(entity, distance_feet): return true
	return not has_condition(entity, "blinded") and (CombatPerception._has_truesight(entity, distance_feet) or has_condition(entity, "see_invisibility"))


## Shared "blurred" condition (or a legacy Blur record): attacks against the
## bearer have Disadvantage unless the attacker perceives it by Blindsight/Truesight.
static func is_blurred_against(target, attacker, distance_feet: int) -> bool:
	return (SpellEffects.has_spell(target, "blur") or has_condition(target, "blurred")) and not can_perceive_blur(attacker, distance_feet)


## Shared "outlined" condition (or a legacy Faerie Fire record): attacks against
## the bearer have Advantage when the attacker can see (is not Blinded).
static func is_outlined_for(target, attacker) -> bool:
	if not (SpellEffects.has_spell(target, "faerie_fire") or has_condition(target, "outlined")): return false
	return attacker == null or not has_condition(attacker, "blinded")


static func can_perceive_blur(entity, distance_feet: int) -> bool:
	return CombatPerception._has_blindsight(entity, distance_feet) or (not has_condition(entity, "blinded") and CombatPerception._has_truesight(entity, distance_feet))


static func spell_target_is_visible_to(caster: Character, target, spell_data: Dictionary, distance_feet: int) -> bool:
	if not bool(spell_data.get("requires_target_sight", false)) or not is_invisible(target):
		return true
	return distance_feet >= 0 and can_perceive_invisible(caster, distance_feet)


static func spell_range_in_hexes(spell_data: Dictionary, character_level: int) -> int:
	var range_hexes := maxi(0, int(spell_data.get("range", 6)))
	var range_table: Dictionary = spell_data.get("range_by_character_level_feet", {})
	for threshold in range_table:
		if str(threshold).is_valid_int() and character_level >= int(threshold):
			range_hexes = maxi(range_hexes, int(ceil(float(range_table[threshold]) / 5.0)))
	return range_hexes


## Apply one already-validated movement step for either a player or monster.
## Path legality and opportunity attacks stay with CombatState, while this
## boundary owns the shared position mutation and result shape.
static func resolve_movement_step(entity_dict: Dictionary, from_hex: Vector2i, to_hex: Vector2i, movement_kind: String = "movement", slow_crossing: bool = false) -> Dictionary:
	if entity_dict.is_empty() or not entity_dict.has("hex_position"):
		return {"success": false, "from": from_hex, "to": to_hex, "message": "Movement needs a positioned entity."}
	if entity_dict["hex_position"] != from_hex:
		return {"success": false, "from": from_hex, "to": to_hex, "message": "Movement path is stale."}
	entity_dict["hex_position"] = to_hex
	entity_dict["_spatial_movement_event"] = SpatialTriggerRules.next_event()
	entity_dict["_spatial_movement_from"] = from_hex
	entity_dict["_spatial_movement_kind"] = movement_kind
	entity_dict["_spatial_slow_crossing"] = slow_crossing
	var mover: Variant = entity_dict.get("character", null)
	if mover is Character:
		SpellEffects.publish_event(mover, {"type": "movement", "actor_id": SpellEffects.caster_id(mover), "from": [from_hex.x, from_hex.y], "to": [to_hex.x, to_hex.y], "distance_feet": HexUtils.get_distance(from_hex, to_hex) * 5})
	else:
		var mover_id := str(entity_dict.get("id", ""))
		if not mover_id.is_empty():
			SpellEffects.publish_event(entity_dict, {"type": "movement", "actor_id": mover_id, "from": [from_hex.x, from_hex.y], "to": [to_hex.x, to_hex.y], "distance_feet": HexUtils.get_distance(from_hex, to_hex) * 5})
	if entity_dict.get("is_created_creature", false):
		var record := CreatedCreatureRules.get_record(entity_dict["character"].character_id)
		if not record.is_empty(): record["position"] = [to_hex.x, to_hex.y]
	return {"success": true, "from": from_hex, "to": to_hex, "message": "Movement step resolved."}


## Apply a condition through the same Character/monster and immunity boundary.
static func apply_condition(target, condition: String, duration: int, source: String = "") -> void:
	if target is Character:
		if SourceBenefitRules.is_immune_to_condition(target, condition, source):
			return
		if is_immune_to_condition(target, condition):
			return
		target.add_condition(condition, duration, source)
	elif target is Dictionary and SourceBenefitRules.is_immune_to_condition(target, condition, source):
		return
	elif target is Dictionary and condition == "frightened" and SpellEffectBenefits.has_heroism_ward(target):
		return
	elif target is Dictionary and not is_immune_to_condition(target, condition):
		if condition == "hidden": target["concealment_revision"] = int(target.get("concealment_revision", 0)) + 1
		var conditions: Dictionary = target.get("conditions", {})
		var sources: Dictionary = target.get("condition_sources", {})
		if not source.is_empty() or sources.has(condition):
			var grants: Dictionary = sources.get(condition, {}) if conditions.has(condition) else {}
			if grants.is_empty() and conditions.has(condition):
				grants["ordinary"] = int(conditions[condition])
			var source_id := source if not source.is_empty() else "ordinary"
			var previous := int(grants.get(source_id, duration))
			grants[source_id] = -1 if duration == -1 or previous == -1 else maxi(previous, duration)
			sources[condition] = grants
			target["condition_sources"] = sources
			conditions[condition] = int(grants.values().max())
		else:
			conditions[condition] = maxi(int(conditions.get(condition, 0)), duration)
		target["conditions"] = conditions
		end_invalid_dodge(target)
		if is_incapacitated(target):
			var incapacitated_hook: Variant = target.get("_condition_consequence_handler")
			if incapacitated_hook is Callable and incapacitated_hook.is_valid(): incapacitated_hook.call(target, "incapacitated")
		if condition == "unconscious":
			var consequence_hook: Variant = target.get("_condition_consequence_handler")
			if consequence_hook is Callable and consequence_hook.is_valid():
				consequence_hook.call(target, "unconscious")
	if has_condition(target, condition):
		var subject_id := SpellEffects.caster_id(target) if target is Character else str(target.get("id", "")) if target is Dictionary else ""
		SpellEffects.publish_event(target, {"type": "status", "actor_id": subject_id, "status": condition, "state": "applied", "source_instance_id": source})


## Resolve spell effects that explicitly occur only after a successful attack hit.
## Non-hit spell effects remain in CombatState's normal effect dispatch.
static func apply_spell_hit_effects(target, spell_data: Dictionary, resolution: Dictionary, source_id: String = "") -> Array[Dictionary]:
	var results: Array[Dictionary] = []
	if target == null or not bool(resolution.get("hit", false)):
		return results
	for effect in spell_data.get("effects", []):
		if not effect is Dictionary or not bool(effect.get("on_spell_hit", false)):
			continue
		if str(effect.get("type", "")) == "prevent_healing":
			if source_id.is_empty():
				continue
			var source_turns := maxi(2, int(effect.get("source_turns", 2)))
			if target is Character:
				target.healing_suppression_sources[source_id] = maxi(int(target.healing_suppression_sources.get(source_id, 0)), source_turns)
			elif target is Dictionary:
				var suppression_sources: Dictionary = target.get("healing_suppression_sources", {}).duplicate(true)
				suppression_sources[source_id] = maxi(int(suppression_sources.get(source_id, 0)), source_turns)
				target["healing_suppression_sources"] = suppression_sources
			results.append({"type": "prevent_healing", "source_id": source_id, "source_turns": source_turns})
			continue
		var condition := str(effect.get("condition", ""))
		if str(effect.get("type", "")) != "grant_condition" or condition.is_empty():
			continue
		var duration := maxi(1, int(effect.get("duration", 1)))
		if SpellEffects.manages(spell_data) and not resolution.get("effect_cast", {}).is_empty():
			SpellEffects.grant(target, resolution["effect_cast"], condition, "end", 12)
		else:
			apply_condition(target, condition, duration)
		results.append({"condition": condition, "duration": duration})
	return results


## Apply spell conditions that occur only after a failed saving throw.
static func apply_spell_failed_save_effects(target, spell_data: Dictionary, resolution: Dictionary) -> Array[Dictionary]:
	var results: Array[Dictionary] = []
	if SpellEffects.manages(spell_data) and not resolution.get("effect_cast", {}).is_empty():
		return results # Already applied once by the shared save settlement.
	if target == null or bool(resolution.get("saved", false)):
		return results
	for effect in spell_data.get("effects", []):
		if not effect is Dictionary or not bool(effect.get("on_failed_save", false)):
			continue
		if str(effect.get("type", "")) == "command":
			results.append({"type": "command"})
			continue
		if str(effect.get("type", "")) != "grant_condition":
			continue
		var condition := str(effect.get("condition", ""))
		if condition.is_empty():
			continue
		if str(resolution.get("caster_creature_type", "")) in protected_creature_types_for_target(target) and condition in ["charmed", "frightened"]:
			continue
		var duration := maxi(1, int(effect.get("duration", 1)))
		apply_condition(target, condition, duration)
		results.append({"condition": condition, "duration": duration})
	return results


static func protected_creature_types_for_target(target) -> Array:
	var protected_types: Array = []
	var sources: Dictionary = {}
	if target is Character:
		sources = target.protection_from_evil_and_good_sources
	elif target is Dictionary:
		sources = target.get("protection_from_evil_and_good_sources", {})
	var all_types: Array = sources.values()
	if has_condition(target, "protection_from_evil_and_good"):
		for record in SpellEffects.records(target).values():
			if record is Dictionary and "protection_from_evil_and_good" in record.get("conditions", []):
				all_types.append(DataLoader.get_spell(str(record.get("spell_id", ""))).get("protected_creature_types", []))
	for source_types in all_types:
		if source_types is Array:
			for protected_type in source_types:
				if protected_type not in protected_types:
					protected_types.append(protected_type)
	return protected_types


## True while a hit spell effect prevents this target from regaining Hit Points.
static func is_healing_suppressed(target) -> bool:
	if has_condition(target, "healing_prevented"): return true
	if target is Character:
		return not target.healing_suppression_sources.is_empty()
	if target is Dictionary:
		return not target.get("healing_suppression_sources", {}).is_empty()
	return false


## Remove one caster-owned healing restriction at the end of that caster's turn.
static func tick_healing_suppression_for_source(target, source_id: String) -> void:
	if source_id.is_empty():
		return
	var sources: Dictionary = {}
	if target is Character:
		sources = target.healing_suppression_sources.duplicate(true)
	elif target is Dictionary:
		sources = target.get("healing_suppression_sources", {}).duplicate(true)
	else:
		return
	if not sources.has(source_id):
		return
	var turns_left := int(sources[source_id]) - 1
	if turns_left <= 0:
		sources.erase(source_id)
	else:
		sources[source_id] = turns_left
	if target is Character:
		target.healing_suppression_sources = sources
	elif target is Dictionary:
		target["healing_suppression_sources"] = sources


## CXM-19: a next_attack_against_advantage marker gives the next attack roll
## against its holder Advantage and is used up by that roll, whoever attacks.
static func consume_attack_against_markers(target) -> bool:
	var used := false
	for condition in conditions_with_consequence(target, "next_attack_against_advantage"):
		used = true
		SpellEffects.consume_condition(target, condition)
		if not has_condition(target, condition): continue
		# Legacy unsourced marker from an older save.
		if target is Character:
			target.remove_condition(condition)
		elif target is Dictionary:
			target.get("conditions", {}).erase(condition)
			target.get("condition_sources", {}).erase(condition)
	return used


## Weapon-hit packets carried by spell records the attacker holds on itself.
static func holder_weapon_riders(attacker) -> Array[Dictionary]:
	var riders: Array[Dictionary] = []
	var seen_spells := {}
	for record in SpellEffects.records(attacker).values():
		if not record is Dictionary or not record.has("holder_weapon_rider"): continue
		if record.get("conditions", []).filter(func(c): return has_condition(attacker, str(c))).is_empty(): continue
		# Two casts of the same spell don't combine; one rider applies.
		if seen_spells.has(str(record.get("spell_id", ""))): continue
		seen_spells[str(record.get("spell_id", ""))] = true
		var data: Dictionary = record["holder_weapon_rider"]
		riders.append({"formula": str(data.get("dice", "")), "type": str(data.get("damage_type", "")), "label": str(data.get("label", record.get("spell_id", "")))})
	return riders


static func blocks_opportunity_attack(target) -> bool:
	if has_marker(target, "no_reactions"): return true
	if has_condition(target, "opportunity_attack_blocked"): return true
	if target is Character:
		return target.has_condition("shocking_grasp")
	if target is Dictionary:
		return target.get("conditions", {}).has("shocking_grasp")
	return false


## Help applies to the next actual attack roll, including spell attacks.
static func consume_attack_help(target, attacker: Character = null) -> bool:
	if not target is Dictionary or str(target.get("familiar_helped_by", "")).is_empty(): return false
	if attacker != null and str(target.familiar_helped_by) == actor_id(attacker): return false
	target.erase("familiar_helped_by")
	return true


## Blade Ward penalizes every attack roll against the protected creature while
## its concentration-bound condition remains active.
static func apply_blade_ward_attack_penalty(target, attacker: Character, attack_result: Dictionary) -> int:
	var warded: bool = false
	if target is Character:
		warded = target.has_condition("blade_ward")
	elif target is Dictionary:
		warded = target.get("conditions", {}).has("blade_ward")
	if not warded or attacker == null:
		return 0
	var penalty := Dice.roll(4, attacker)
	attack_result["total"] = int(attack_result.get("total", 0)) - penalty
	var modifiers: Array = attack_result.get("activity_modifiers", [])
	modifiers.append({"label": "Blade Ward", "value": -penalty})
	attack_result["activity_modifiers"] = modifiers
	var bonus_terms: Array = attack_result.get("bonus_dice_terms", [])
	bonus_terms.append({"count": 1, "sides": 4, "results": [penalty], "kept": [true], "label": "Blade Ward penalty", "subtotal": -penalty})
	attack_result["bonus_dice_terms"] = bonus_terms
	return penalty


static func clear_shocking_grasp(target) -> void:
	# Exact target-start grants are independent of other copies of the condition.
	if target is Dictionary:
		for ending in target.get("target_start_conditions", []):
			remove_condition_source(target, str(ending.source), [str(ending.condition)])
		target.erase("target_start_conditions")
	if target is Character:
		target.remove_condition("shocking_grasp")
	elif target is Dictionary:
		var conditions: Dictionary = target.get("conditions", {})
		conditions.erase("shocking_grasp")
		target["conditions"] = conditions
		var sources: Dictionary = target.get("condition_sources", {})
		sources.erase("shocking_grasp")
		target["condition_sources"] = sources


## Bounded source bookkeeping for overlapping combat monster conditions.
static func has_condition_source(target: Dictionary, source: String) -> bool:
	for grants in target.get("condition_sources", {}).values():
		if grants.has(source):
			return true
	return false


static func remove_condition_source(target, source: String, condition_names: Array) -> void:
	end_invalid_dodge(target)
	var sources: Dictionary = target.condition_sources if target is Character else target.get("condition_sources", {})
	var conditions: Dictionary = target.conditions if target is Character else target.get("conditions", {})
	for condition in condition_names:
		if not conditions.has(condition):
			sources.erase(condition)
			continue
		if not sources.has(condition):
			# Compatibility with an already-marked target without source metadata.
			conditions.erase(condition)
			continue
		var grants: Dictionary = sources[condition]
		grants.erase(source)
		if grants.is_empty():
			sources.erase(condition)
			conditions.erase(condition)
		else:
			conditions[condition] = int(grants.values().max())
	if target is Dictionary:
		target["conditions"] = conditions
		target["condition_sources"] = sources


static func nonmagical_restraint_sources(target: Character) -> Array[String]:
	var result: Array[String] = []
	if target == null or not target.has_condition("restrained"):
		return result
	var sources: Dictionary = target.condition_sources.get("restrained", {})
	if sources.is_empty():
		result.append("ordinary")
		return result
	for source_value in sources:
		var source := str(source_value)
		if not SpellEffects.is_spell_source(source):
			result.append(source)
	return result


static func escape_nonmagical_restraint(target: Character) -> bool:
	if target == null:
		return false
	var sources := nonmagical_restraint_sources(target)
	if sources.is_empty():
		return false
	for source in sources:
		if target.equipment_bindings.has(source):
			var copy := TetherRules.remove_equipment(target, source)
			if DataLoader.get_item(str(copy.get("definition_id", ""))).get("binding", {}).get("application") != "created":
				target.inventory.receive_instance(copy)
		else:
			remove_condition_source(target, source, ["restrained"])
	return not target.has_condition("restrained")


static func tick_condition_sources(target) -> void:
	var sources: Dictionary = target.condition_sources if target is Character else target.get("condition_sources", {})
	var conditions: Dictionary = target.conditions if target is Character else target.get("conditions", {})
	for condition in sources.keys():
		var grants: Dictionary = sources[condition]
		# A full condition removal (for example a cleansing spell) clears sources.
		if not conditions.has(condition):
			sources.erase(condition)
			continue
		for source in grants.keys():
			if SpellEffects.records(target).has(source):
				continue
			if int(grants[source]) == -1:
				continue
			grants[source] = int(grants[source]) - 1
			if int(grants[source]) <= 0:
				grants.erase(source)
		if grants.is_empty():
			sources.erase(condition)
			conditions.erase(condition)
		else:
			conditions[condition] = int(grants.values().max())
	if target is Dictionary:
		target["conditions"] = conditions
		target["condition_sources"] = sources


static func is_immune_to_damage(target, damage_type: String) -> bool:
	if SharedZones.immune_inside(target, damage_type): return true
	if target == null or damage_type.is_empty():
		return false
	if damage_type == "poison" and has_condition(target, "petrified"):
		return true
	if target is Dictionary:
		return damage_type in target.get("damage_immunities", [])
	if target is not Character:
		return false
	if target.class_id == "created_creature":
		if damage_type == "poison":
			return true
		if damage_type == "psychic" and str(target.feature_uses.get("created_form_id", "")) == "animated_object":
			return true
	var custom_immunities: Variant = target.feature_uses.get("damage_immunities", [])
	if custom_immunities is Array and damage_type in custom_immunities:
		return true
	return false


## One typed settlement path; reductions/saves resolve before calling it.
## CombatState keeps concentration prompts and positional/death presentation.
static func resolve_damage(target, amount: int, damage_type: String, reaction_decisions: Dictionary = {}, bypass_resistance: bool = false, preserve_turning: bool = false, source_character: Character = null, damage_occurrence_id: int = 0, bypass_layers: Array = [], original_raw_amount: int = -1, reduction_prevented: int = 0) -> Dictionary:
	if damage_occurrence_id <= 0: damage_occurrence_id = WardRules.next_damage_occurrence_id()
	reaction_decisions = DamageResponseRules.begin(reaction_decisions, damage_occurrence_id, source_character)
	var linked := DamageLinkRules.settle(target, amount, damage_type, reaction_decisions, source_character, damage_occurrence_id, bypass_layers, original_raw_amount if original_raw_amount >= 0 else amount, reduction_prevented)
	if bool(linked.get("handled", false)):
		if linked.has("receipt"): return linked["receipt"]
		if str(linked.get("fallback", "keep_original")) == "refuse":
			return {"damage": 0, "raw": maxi(0, amount), "resolved": 0, "prevented": maxi(0, amount), "absorbed": 0, "hp_loss": 0, "damage_link_refused": true, "recipient_receipts": []}
		# Declined and stale choices keep the original recipient damage intact.
	var source_is_target := is_same_character(source_character, target)
	if ((has_condition(target, "resilient_sphere") and not source_is_target) or (source_character != null and has_condition(source_character, "resilient_sphere") and not source_is_target)) and not bypass_layers.has("prevention"):
		var blocked_raw := maxi(0, original_raw_amount if original_raw_amount >= 0 else amount)
		var blocked_receipt := {"damage": 0, "raw": blocked_raw, "prevented": blocked_raw, "reduction_prevented": maxi(0, reduction_prevented), "absorbed": 0, "resolved": 0, "hp_loss": 0, "blocked_by_resilient_sphere": true, "bypassed_layers": bypass_layers.duplicate()}
		_record_settled_damage_history(target, source_character, blocked_receipt, reaction_decisions)
		_finalize_damage_responses(target, source_character, damage_type, blocked_receipt, reaction_decisions, damage_occurrence_id)
		return blocked_receipt
	var resolved := maxi(0, amount)
	var enfeeblement_penalty := 0
	if resolved > 0 and not bool(reaction_decisions.get("_damage_link_child", false)) and not bool(reaction_decisions.get("_damage_response_child", false)):
		enfeeblement_penalty = damage_source_penalty(resolved, source_character)
		resolved -= enfeeblement_penalty
	var response_raw := maxi(0, original_raw_amount if original_raw_amount >= 0 else amount)
	var incoming_replacement := DamageResponseRules.replacements(target, "incoming", resolved, response_raw, damage_type, reaction_decisions)
	resolved = int(incoming_replacement.remaining)
	var reaction_reduction := {}
	if resolved > 0 and target is Character and not bool(reaction_decisions.get("_damage_reduction_reaction_checked", false)) and not bool(reaction_decisions.get("_damage_link_child", false)) and not bool(reaction_decisions.get("_damage_response_child", false)):
		reaction_reduction = apply_damage_reduction_reaction(target, resolved, damage_type, reaction_decisions, false)
		if bool(reaction_reduction.get("applied", false)):
			resolved = int(reaction_reduction.get("after", resolved))
			reduction_prevented += int(reaction_reduction.get("prevented", 0))
	var resistance_spell_reduction := 0
	if resolved > 0 and not bypass_layers.has("resistance") and target is Character and target.has_condition("resistance_spell") and target.resistance_last_turn_serial != active_turn_serial and target.resistance_damage_type == damage_type:
		resistance_spell_reduction = mini(resolved, Dice.roll(4, target))
		resolved -= resistance_spell_reduction
		target.resistance_last_turn_serial = active_turn_serial
	elif resolved > 0 and not bypass_layers.has("resistance") and target is Dictionary:
		var target_conditions: Dictionary = target.get("conditions", {})
		if target_conditions.has("resistance_spell") and int(target.get("resistance_last_turn_serial", -1)) != active_turn_serial and str(target.get("resistance_damage_type", "")) == damage_type:
			resistance_spell_reduction = mini(resolved, Dice.roll(4))
			resolved -= resistance_spell_reduction
			target["resistance_last_turn_serial"] = active_turn_serial
	if target is Character:
		if not bypass_resistance and not bypass_layers.has("resistance"):
			resolved = target.resist_damage(resolved, damage_type)
		var char_vulns: Variant = target.feature_uses.get("damage_vulnerabilities", [])
		if (target.class_id == "created_creature" and damage_type == "bludgeoning" and str(target.feature_uses.get("created_form_id", "")) == "skeleton") or (char_vulns is Array and damage_type in char_vulns):
			resolved *= 2
	elif target is Dictionary:
		if not bypass_resistance and not bypass_layers.has("resistance") and (has_condition(target, "petrified") or marker_resists(target, damage_type) or damage_type in target.get("damage_resistances", []) or str(target.get("protection_from_energy_type", "")) == damage_type or (damage_type == "poison" and target.get("conditions", {}).has("protection_from_poison")) or (damage_type == "necrotic" and not target.get("aura_of_life_sources", []).is_empty())):
			resolved = int(floor(float(resolved) / 2.0))
		if damage_type in target.get("damage_vulnerabilities", []):
			resolved *= 2
	else:
		return {"damage": 0, "resolved": 0}
	var ward_res := {"absorbed": 0, "remaining_damage": resolved, "projected": false, "pool_id": "", "owner_id": "", "ward_remaining_hp": 0, "message": ""}
	if not bypass_layers.has("ward"):
		ward_res = WardRules.absorb_damage(target, resolved, reaction_decisions, damage_occurrence_id)
	resolved = int(ward_res.get("remaining_damage", resolved))
	if resolved > 0 and not bypass_layers.has("immunity") and is_immune_to_damage(target, damage_type):
		resolved = 0
	var resolved_replacement := DamageResponseRules.replacements(target, "resolved", resolved, response_raw, damage_type, reaction_decisions)
	resolved = int(resolved_replacement.remaining)
	var coating := GroundHazardRules.take_fire_coating(target, damage_type, resolved)
	if coating > 0:
		var extra := coating
		if not bypass_resistance and not bypass_layers.has("resistance"):
			if target is Character: extra = target.resist_damage(coating, "fire")
			elif has_condition(target, "petrified") or marker_resists(target, "fire") or "fire" in target.get("damage_resistances", []) or target.get("protection_from_energy_type", "") == "fire":
				extra = floori(coating / 2.0)
		var vulnerabilities: Array = target.feature_uses.get("damage_vulnerabilities", []) if target is Character else target.get("damage_vulnerabilities", [])
		resolved += extra * (2 if "fire" in vulnerabilities else 1)
	var actual := 0
	var death_ward_prevented := false
	var undead_fortitude_saved := false
	var is_alive_before: bool = target.is_alive if target is Character else bool(target.get("is_alive", true))
	var created_hp_before: int = target.current_hp if target is Character else int(target.get("current_hp", 0))
	var created_temp_hp_before: int = target.temp_hp if target is Character else int(target.get("temp_hp", 0))
	if target is Character:
		var ward_hp_damage := maxi(0, resolved - target.temp_hp)
		if target.current_hp > 0 and ward_hp_damage >= target.current_hp and SpellEffects.has_spell(target, "death_ward"):
			var hp_before_ward: int = target.current_hp
			target.absorb_temporary_hp(resolved)
			target.current_hp = 1
			target.is_alive = true
			actual = hp_before_ward - 1
			death_ward_prevented = true
			SpellEffects.consume_spell(target, "death_ward", "depleted", {"source_instance_id": str(reaction_decisions.get("damage_source_instance_id", ""))})
		else:
			var damage_facts := {
				"hp_before": created_hp_before,
				"damage": resolved,
				"damage_type": damage_type,
				"critical": bool(reaction_decisions.get("damage_is_critical", false)),
				"decisions": reaction_decisions,
			}
			actual = target.take_damage(resolved, bool(reaction_decisions.get("relentless_rage_bardic_inspiration", false)), bool(reaction_decisions.get("damage_is_critical", false)), damage_facts)
			if bool(damage_facts.get("zero_hp_replacement_saved", false)):
				undead_fortitude_saved = true
				actual = maxi(0, created_hp_before - int(damage_facts.get("replacement_hp", target.current_hp)))
	elif resolved > 0:
		var monster_hp := int(target.get("current_hp", 0))
		var monster_temp_hp := int(target.get("temp_hp", 0))
		var monster_hp_damage := maxi(0, resolved - monster_temp_hp)
		if monster_hp > 0 and monster_hp_damage >= monster_hp and SpellEffects.has_spell(target, "death_ward"):
			target["temp_hp"] = maxi(0, monster_temp_hp - resolved)
			target["current_hp"] = 1
			target["is_alive"] = true
			actual = monster_hp - 1
			death_ward_prevented = true
			SpellEffects.consume_spell(target, "death_ward", "depleted", {"source_instance_id": str(reaction_decisions.get("damage_source_instance_id", ""))})
		else:
			var absorbed := mini(resolved, maxi(0, monster_temp_hp))
			if absorbed > 0:
				target["temp_hp"] = monster_temp_hp - absorbed
			var hp_damage := resolved - absorbed
			var new_hp := monster_hp - hp_damage
			if monster_hp > 0 and new_hp <= 0:
				target["current_hp"] = 0
				reaction_decisions["zero_hp_outright_death"] = hp_damage >= monster_hp + int(target.get("max_hp", 0))
				var replaced := resolve_zero_hp_replacement(target, monster_hp, resolved, damage_type, bool(reaction_decisions.get("damage_is_critical", false)), reaction_decisions)
				if replaced:
					undead_fortitude_saved = true
					actual = maxi(0, monster_hp - int(target.get("current_hp", 1)))
				else:
					target["current_hp"] = 0
					target["is_alive"] = false
					actual = mini(hp_damage, maxi(0, monster_hp))
			else:
				actual = mini(hp_damage, maxi(0, monster_hp))
				target["current_hp"] = new_hp
				if int(target["current_hp"]) <= 0:
					target["is_alive"] = false
	var aftermath_receipt := ZeroHpAftermathRules.settle(target, created_hp_before, is_alive_before, damage_type, reaction_decisions, source_character)
	if target is Character: ContainmentRules.settle_character_loss(target)
	if target is Character and target.feature_uses.get("created_form_id", "") == "animated_object": AnimatedObjectRules.damage(target, created_hp_before, maxi(0, resolved - created_temp_hp_before))
	if resolved > 0:
		_end_damage_broken_spell_effects(target, source_character != null and not source_character.character_id.is_empty(), {"actor_id": source_character.character_id if source_character != null else "", "source_instance_id": str(reaction_decisions.get("damage_source_instance_id", source_character.character_id if source_character != null else "")), "resolved": resolved, "damage_occurrence_id": damage_occurrence_id, "damage_type": damage_type})
		if source_character != null:
			var damage_cause := {"actor_id": source_character.character_id, "source_instance_id": str(reaction_decisions.get("damage_source_instance_id", source_character.character_id))}
			SpellEffects.consume_spell(source_character, "sanctuary", "damage", damage_cause)
			SpellEffects.consume_spell(source_character, "invisibility", "damage", damage_cause)
	if resolved > 0 and ((target is Dictionary and has_condition_source(target, RogueRules.CUNNING_KNOCKOUT_SOURCE)) or (target is Character and target.condition_sources.get("unconscious", {}).has(RogueRules.CUNNING_KNOCKOUT_SOURCE))):
		remove_condition_source(target, RogueRules.CUNNING_KNOCKOUT_SOURCE, ["unconscious"])
		if target is Dictionary: target.erase("rogue_cunning_knock_out_dc")
		else: target.feature_uses.erase("rogue_cunning_knock_out_dc")
	# Temporary HP still counts as taking damage, even with no HP loss.
	if resolved > 0:
		if not preserve_turning:
			ClericRules.clear_turning_after_damage(target)
		elif target is Dictionary:
			PaladinRules.clear_abjure_foes_after_damage(target)
	var hp_after: int = target.current_hp if target is Character else int(target.get("current_hp", 0))
	var temp_hp_after: int = target.temp_hp if target is Character else int(target.get("temp_hp", 0))
	var is_alive_after: bool = target.is_alive if target is Character else bool(target.get("is_alive", true))
	var temp_hp_absorbed: int = maxi(0, created_temp_hp_before - temp_hp_after)
	var is_crit: bool = bool(reaction_decisions.get("damage_is_critical", false))
	var receipt_raw := maxi(0, original_raw_amount if original_raw_amount >= 0 else amount) + coating
	var receipt := {
		"damage": actual,
		"raw": receipt_raw,
		"prevented": maxi(0, receipt_raw - resolved),
		"reduction_prevented": maxi(0, reduction_prevented),
		"bypassed_layers": bypass_layers.duplicate(),
		"absorbed": int(ward_res.get("absorbed", 0)) + temp_hp_absorbed,
		# This receipt is captured at this settlement boundary. `actual` may
		# include damage absorbed by Temporary HP or exceed remaining HP.
		"hp_loss": maxi(0, maxi(0, created_hp_before) - maxi(0, hp_after)),
		"resolved": resolved,
		"ward_absorbed": int(ward_res.get("absorbed", 0)),
		"ward_pool_id": str(ward_res.get("ward_pool_id", "")),
		"ward_owner_id": str(ward_res.get("ward_owner_id", "")),
		"ward_remaining_hp": int(ward_res.get("ward_remaining_hp", 0)),
		"ward_projected": bool(ward_res.get("projected", false)),
		"ward_message": str(ward_res.get("message", "")),
		"temp_hp_absorbed": temp_hp_absorbed,
		"hp_before": created_hp_before,
		"hp_after": hp_after,
		"temp_hp_before": created_temp_hp_before,
		"temp_hp_after": temp_hp_after,
		"is_alive_before": is_alive_before,
		"is_alive_after": is_alive_after,
		"knocked_out": resolved > 0 and hp_after <= 0,
		"critical": is_crit,
		"damage_is_critical": is_crit,
		"source_roll_penalty": enfeeblement_penalty,
		"resistance_spell_reduction": resistance_spell_reduction,
		"death_ward_prevented": death_ward_prevented,
		"undead_fortitude_saved": undead_fortitude_saved,
		"zero_hp_replacement_saved": undead_fortitude_saved
	}
	receipt["zero_hp_receipt"] = reaction_decisions.get("zero_hp_receipt", {}).duplicate(true)
	reaction_decisions.erase("zero_hp_receipt")
	receipt["zero_hp_aftermath"] = aftermath_receipt
	if not reaction_reduction.is_empty():
		receipt["damage_reduction_reaction"] = reaction_reduction.duplicate(true)
	receipt["replacement_receipts"] = incoming_replacement.receipts + resolved_replacement.receipts
	receipt["replacement_absorbed"] = int(incoming_replacement.replaced) + int(resolved_replacement.replaced)
	receipt["absorbed"] += int(receipt["replacement_absorbed"])
	var spell_host: Variant = reaction_decisions.get("spell_damage_host")
	if spell_host is SpellCastContext and resolved > 0 and source_character == spell_host.caster and (target is Character or target is Dictionary):
		var existing: int = spell_host.creature_damage_events.find_custom(func(event): return is_same(event.target, target))
		if existing < 0: spell_host.creature_damage_events.append({"target":target, "amount":resolved})
		else: spell_host.creature_damage_events[existing].amount += resolved
	_record_settled_damage_history(target, source_character, receipt, reaction_decisions)
	if not bool(reaction_decisions.get("_defer_damage_budget", false)):
		settle_damage_budget(source_character, target, int(receipt.get("resolved", 0)), reaction_decisions)
	_finalize_damage_responses(target, source_character, damage_type, receipt, reaction_decisions, damage_occurrence_id)
	if target is Dictionary:
		var damage_hook: Variant = target.get("_damage_consequence_handler")
		if damage_hook is Callable and damage_hook.is_valid(): damage_hook.call(target, receipt, damage_occurrence_id)
	return receipt


static func settle_damage_budget(source_character: Character, target, amount: int, reaction_decisions: Dictionary) -> void:
	var budget_recipients: Array = [target]
	for entity in reaction_decisions.get("players", []):
		if entity is Dictionary and entity.get("character") is Character: budget_recipients.append(entity.character)
	budget_recipients.append_array(reaction_decisions.get("monsters", []))
	SpellEffects.record_damage_budget(source_character, str(reaction_decisions.get("damage_source_instance_id", "")), amount, target.character_id if target is Character else str(target.get("id", "")) if target is Dictionary else "", budget_recipients)


static func _finalize_damage_responses(target, source_character: Character, damage_type: String, receipt: Dictionary, reaction_decisions: Dictionary, damage_occurrence_id: int) -> void:
	receipt["root_occurrence_id"] = reaction_decisions["_damage_cause"].root
	receipt["damage_occurrence_id"] = damage_occurrence_id
	var origin = reaction_decisions.get("_damage_origin", source_character)
	if not reaction_decisions.has("_damage_origin"):
		var origin_id := str(reaction_decisions.get("damage_source_actor_id", ""))
		for entity in reaction_decisions.get("monsters", []):
			if entity is Dictionary and str(entity.get("id", "")) == origin_id: origin = entity; break
	receipt["countereffect_receipts"] = DamageResponseRules.counters(target, origin, damage_type, receipt, reaction_decisions)


static func damage_source_penalty(amount: int, source: Character) -> int:
	return mini(maxi(0, amount), Dice.roll(8, source)) if amount > 0 and source != null and not conditions_with_consequence(source, "damage_roll_penalty_d8").is_empty() else 0


static func _record_settled_damage_history(target, source: Character, receipt: Dictionary, decisions: Dictionary) -> void:
	if not target is Character: return
	var source_actor_id := source.character_id if source != null else str(decisions.get("damage_source_actor_id", ""))
	if source_actor_id.is_empty(): return
	var at_seconds := int(GameManager.campaign_elapsed_seconds)
	var source_instance_id := str(decisions.get("damage_source_instance_id", source_actor_id))
	if source_instance_id.is_empty():
		source_instance_id = source_actor_id
	target.record_recent_damage(source_actor_id, source_instance_id, int(receipt.get("raw", 0)), int(receipt.get("prevented", 0)), int(receipt.get("absorbed", 0)), int(receipt.get("resolved", 0)), int(receipt.get("hp_loss", 0)), at_seconds)
	var history: Variant = decisions.get("combat_history", null)
	if history is CombatActionHistory and source != null:
		history.record_damage(target, source, source_instance_id, receipt)


static func get_zero_hp_replacement_rule(target) -> Dictionary:
	return SharedStepExecutor.get_zero_hp_replacement_rule(target)


static func resolve_zero_hp_replacement(target, hp_before: int, damage: int, damage_type: String, critical: bool, decisions: Dictionary = {}) -> bool:
	return SharedStepExecutor.resolve_zero_hp_replacement(target, hp_before, damage, damage_type, critical, decisions)


## Remove every marker carrying the consequence from the entity (all its grants).
static func end_markers_with(target, consequence: String) -> Array[String]:
	var ended := conditions_with_consequence(target, consequence)
	for marker in ended:
		var marker_sources: Dictionary = (target.condition_sources if target is Character else target.get("condition_sources", {})).get(marker, {})
		var marker_ids: Array = marker_sources.keys()
		if marker_ids.is_empty(): marker_ids = ["ordinary"]
		for marker_source in marker_ids:
			remove_condition_source(target, str(marker_source), [marker])
	return ended


static func _end_damage_broken_spell_effects(target, party_damage: bool = true, cause: Dictionary = {}) -> void:
	if target == null:
		return
	var prior_odrs_count := SpellEffects.last_damage_repeat_saves.size()
	var prior_odrs_last: Dictionary = SpellEffects.last_damage_repeat_saves[prior_odrs_count - 1] if prior_odrs_count > 0 else {}
	SpellEffects.publish_event(target, {"type": "damage"}.merged(cause, true))
	for source in SpellEffects.records(target).keys():
		var record: Dictionary = SpellEffects.records(target)[source]
		if SpellEffects._has_end_rule_for_event(record, "damage"):
			continue
		if bool(record.get("end_on_any_damage", false)) or (party_damage and bool(record.get("end_on_target_damage", false))):
			SpellEffects.remove(target, str(source), "damage", cause)
	end_markers_with(target, "ends_on_damage")
	# Batch 008 / CXM-12: mirror SpellEffects on_damage_repeat_save receipts and
	# only run legacy repeat_save_on_damage for sources not already handled.
	last_damage_repeat_saves.clear()
	var handled_repeat_sources: Array[String] = []
	var after_odrs_count := SpellEffects.last_damage_repeat_saves.size()
	var start_idx := prior_odrs_count
	if after_odrs_count < prior_odrs_count or (after_odrs_count > 0 and after_odrs_count == prior_odrs_count and not is_same(SpellEffects.last_damage_repeat_saves[after_odrs_count - 1], prior_odrs_last)):
		start_idx = 0
	for idx in range(start_idx, after_odrs_count):
		var entry: Dictionary = SpellEffects.last_damage_repeat_saves[idx]
		last_damage_repeat_saves.append(entry)
		var sid := str(entry.get("source_id", ""))
		if not sid.is_empty():
			handled_repeat_sources.append(sid)
	if not is_alive_entity(target):
		for source in SpellEffects.records(target).keys():
			if bool(DataLoader.get_spell(str(SpellEffects.records(target)[source].get("spell_id", ""))).get("end_at_zero_hp", false)):
				SpellEffects.remove(target, str(source), "zero_hp")
	if is_alive_entity(target):
		for source in SpellEffects.records(target).keys():
			if str(source) in handled_repeat_sources:
				continue
			var damaged_record: Dictionary = SpellEffects.records(target).get(source, {})
			if damaged_record.has("on_damage_repeat_save"):
				continue
			var rule: Variant = DataLoader.get_spell(str(damaged_record.get("spell_id", ""))).get("repeat_save_on_damage", null)
			if rule is Dictionary:
				var damage_save := resolve_condition_spell_repeat_save(target, str(source), bool(rule.get("advantage", false)))
				if bool(damage_save.get("success", false)): last_damage_repeat_saves.append(damage_save)
	DamageWitnessRules.on_damage(target)
	if not party_damage or not target is Dictionary:
		return
	var sources: Dictionary = target.get("condition_sources", {}).get("charmed", {})
	var friendship_sources: Array[String] = []
	var friendship_caster_ids: Array = target.get("animal_friendship_caster_ids", []).duplicate()
	for source_id in sources:
		if str(source_id).begins_with("animal_friendship:"):
			friendship_sources.append(str(source_id))
	for source_id in friendship_sources:
		remove_condition_source(target, source_id, ["charmed"])
		friendship_caster_ids.erase(str(source_id).trim_prefix("animal_friendship:"))
	if friendship_sources.size() > 0:
		target["animal_friendship_caster_ids"] = friendship_caster_ids


## Resolve Lay on Hands against a living or downed allied character.
## The caller supplies the amount requested; the pool and missing HP cap it.
static func resolve_lay_on_hands(caster: Character, target: Character, requested_amount: int, conditions_to_remove: Array[String] = []) -> Dictionary:
	if caster == null or target == null or requested_amount < 0:
		return {"success": false, "healing": 0, "conditions_removed": [], "message": "Lay on Hands needs a valid target."}
	if target.is_dead():
		return {"success": false, "healing": 0, "conditions_removed": [], "message": "%s is dead and cannot be restored by Lay on Hands." % target.character_name}
	var pool := int(caster.feature_uses.get("paladin_lay_on_hands", 0))
	var remove_cost := 0
	var unique_conditions: Array[String] = []
	for condition in conditions_to_remove:
		var eligible := condition == "poisoned" and caster.has_feature("paladin_lay_on_hands") or condition in PaladinRules.RESTORING_TOUCH_CONDITIONS and caster.has_feature("paladin_restoring_touch")
		if not eligible or not target.conditions.has(condition) or condition in unique_conditions:
			return {"success": false, "healing": 0, "conditions_removed": [], "message": "Lay on Hands cannot remove that condition from the target."}
		unique_conditions.append(condition)
	remove_cost = unique_conditions.size() * 5
	if pool < remove_cost:
		return {"success": false, "healing": 0, "conditions_removed": [], "message": "Lay on Hands needs 5 healing-pool points per condition removed."}
	var missing := maxi(0, target.max_hp - target.current_hp)
	var healing_request := mini(requested_amount, mini(pool - remove_cost, missing))
	var healing := target.heal(healing_request) if healing_request > 0 else 0
	if healing <= 0 and unique_conditions.is_empty():
		var message := "%s can't regain Hit Points right now." % target.character_name if is_healing_suppressed(target) else "%s has no wounds or eligible conditions Lay on Hands can restore." % target.character_name
		return {"success": false, "healing": 0, "conditions_removed": [], "message": message}
	for condition in unique_conditions:
		target.remove_condition(condition)
	if healing > 0:
		target.is_alive = true
	caster.feature_uses["paladin_lay_on_hands"] = pool - remove_cost - healing
	var message := "%s restores %d hit points to %s." % [caster.character_name, healing, target.character_name] if healing > 0 else "%s uses Lay on Hands on %s." % [caster.character_name, target.character_name]
	if not unique_conditions.is_empty():
		message += " Removes %s." % ", ".join(unique_conditions)
	return {"success": true, "healing": healing, "conditions_removed": unique_conditions, "message": message}


## Resolve a monk bonus unarmed strike through the normal weapon attack boundary.
static func resolve_unarmed_attack(attacker: Character, target_entity, decisions: Dictionary = {}) -> Dictionary:
	if attacker == null or target_entity == null:
		return {"hit": false, "damage": 0, "message": "Unarmed Strike needs a valid target."}
	return resolve_weapon_attack(attacker, target_entity, unarmed_attack_profile(attacker), false, false, decisions)


static func unarmed_attack_profile(attacker: Character) -> Dictionary:
	if attacker == null:
		return {}
	for damage_type in ["slashing", "piercing", "bludgeoning"]:
		if attacker.has_condition("alter_self_natural_%s" % damage_type):
			var spell_ability := attacker.get_spellcasting_ability()
			return {
				"id": "alter_self_natural_weapons", "type": "weapon", "weapon_type": "simple", "properties": [], "_unarmed_strike": true,
				"ability": spell_ability, "damage": "1d6+%s" % spell_ability,
				"damage_type": damage_type, "range": 1,
			}
	var martial_arts := attacker.can_use_martial_arts()
	var damage_die := attacker.get_martial_arts_die() if martial_arts else "1"
	var damage_type := "force" if attacker.has_feature_effect("empowered_strikes") else "bludgeoning"
	return {
		"id": "unarmed_strike", "type": "weapon", "weapon_type": "simple", "properties": [], "_unarmed_strike": true,
		"ability": "DEX" if martial_arts and attacker.ability_scores.get_score("DEX") >= attacker.ability_scores.get_score("STR") else "STR",
		"damage": damage_die + "+DEX" if martial_arts and attacker.ability_scores.get_score("DEX") >= attacker.ability_scores.get_score("STR") else damage_die + "+STR",
		"damage_type": damage_type,
		"range": 1,
	}


## Resolve the two unarmed strikes granted by Monk Flurry of Blows.
static func resolve_stunning_strike(attacker: Character, target: Dictionary, decisions: Dictionary = {}) -> Dictionary:
	if attacker == null or not attacker.has_feature_effect("stunning_strike") or int(target.get("current_hp", 0)) <= 0 or int(attacker.feature_uses.get("stunning_strike_used", 0)) > 0 or attacker.get_focus_points() < 1:
		return {"success": false, "message": "Stunning Strike is unavailable."}
	attacker.spend_focus_points(1)
	attacker.feature_uses["stunning_strike_used"] = 1
	var dc := 8 + attacker.proficiency_bonus + attacker.ability_scores.get_ability_modifier("WIS")
	var total := BarbarianRules.roll_monster_save(target, "CON", null, false, false, decisions)
	var failed := total < dc
	var conditions: Dictionary = target.get("conditions", {})
	if failed and "stunned" not in target.get("condition_immunities", []):
		# Separate source-bound status from ordinary duration-based spell stuns.
		target["stunning_strike_stunned"] = true
		var stun_sources: Array = target.get("stunning_strike_stun_sources", [])
		if attacker.get_instance_id() not in stun_sources:
			stun_sources.append(attacker.get_instance_id())
		target["stunning_strike_stun_sources"] = stun_sources
		if not conditions.has("stunned"):
			conditions["stunned"] = 99
			target["stunning_strike_owns_condition"] = true
	elif not failed:
		target["stunning_strike_advantage"] = true
		var slow_sources: Array = target.get("stunning_strike_slow_sources", [])
		if attacker.get_instance_id() not in slow_sources:
			slow_sources.append(attacker.get_instance_id())
		target["stunning_strike_slow_sources"] = slow_sources
		if not target.has("stunning_strike_speed"):
			target["stunning_strike_speed"] = int(target.get("speed", 6))
			target["speed"] = int(floor(float(target.get("speed", 6)) / 2.0))
		target["stunning_strike_advantage_source"] = attacker.get_instance_id()
	target["stunning_strike_source"] = attacker.get_instance_id()
	target["conditions"] = conditions
	var outcome := "Stunned" if target.get("stunning_strike_stunned", false) else ("immune to Stunned" if failed else "slowed; next attack has Advantage")
	return {"success": true, "save_total": total, "dc": dc, "stunned": target.get("stunning_strike_stunned", false), "message": "Stunning Strike: %s (%d vs DC %d), until the Monk's next turn." % [outcome, total, dc]}


## CXM-18: Shared incoming damage-reduction Reaction window (Monk Deflect Attacks,
## Goliath Stone's Endurance, and any renamed feature declaring `damage_reduction_reaction`).
static func _damage_reduction_expands_all_types(target: Character) -> bool:
	if target == null:
		return false
	if not target.get_feature_effects("damage_reduction_expand_types").is_empty():
		return true
	for feature in target.features:
		if not feature is Dictionary:
			continue
		if not Character.feature_record_effect(feature, "deflect_energy").is_empty():
			return true
		for eff in feature.get("effects", []):
			if eff is Dictionary and str(eff.get("reaction", "")) == "deflect_energy":
				return true
	return false


static func _default_deflect_redirect_rule() -> Dictionary:
	return {
		"focus_cost": 1,
		"melee_range_feet": 5,
		"ranged_range_feet": 60,
		"save_ability": "DEX",
		"dc_ability": "WIS",
		"damage_dice_source": "martial_arts_die",
		"damage_dice_count": 2,
		"damage_ability": "DEX",
		"requires_sight": true,
		"forbid_total_cover": true,
	}


static func _damage_reduction_options_from_features(target: Character) -> Array[Dictionary]:
	var options: Array[Dictionary] = []
	if target == null:
		return options
	var expands_all := _damage_reduction_expands_all_types(target)
	for feature in target.features:
		if not feature is Dictionary:
			continue
		var feature_id := str(feature.get("id", ""))
		var feature_name := str(feature.get("name", feature_id))
		var has_limited_uses := feature.has("uses_expression") or (feature.has("uses") and str(feature.get("uses_per", "")) in ["long_rest", "short_rest"])
		var uses_pool := str(feature.get("resource_id", feature_id)) if has_limited_uses else ""
		for eff in feature.get("effects", []):
			if not eff is Dictionary:
				continue
			var eff_type := str(eff.get("type", ""))
			if eff_type == "damage_reduction_reaction":
				var types: Array = []
				if not expands_all and eff.get("damage_types") is Array:
					types = eff["damage_types"].duplicate()
				var decision_key := str(eff.get("decision_key", feature_id))
				var redirect_spec: Dictionary = eff.get("redirect", {}).duplicate(true) if eff.get("redirect") is Dictionary else {}
				options.append({
					"id": feature_id,
					"feature_id": feature_id,
					"name": feature_name,
					"decision_key": decision_key,
					"dice": str(eff.get("dice", "1d10")),
					"ability": str(eff.get("ability", "CON")),
					"add_level": bool(eff.get("add_level", false)),
					"damage_types": types,
					"uses_pool": uses_pool,
					"redirect": redirect_spec,
				})
			elif eff_type == "reaction" and str(eff.get("reaction", "")) == "deflect_attacks":
				options.append({
					"id": feature_id,
					"feature_id": feature_id,
					"name": feature_name,
					"decision_key": "deflect_attacks",
					"dice": "1d10",
					"ability": "DEX",
					"add_level": true,
					"damage_types": [] if expands_all else ["bludgeoning", "piercing", "slashing"],
					"uses_pool": "",
					"redirect": _default_deflect_redirect_rule(),
				})
	return options


static func incoming_damage_reduction_options(target: Character, damage_type: String, has_physical_additional: bool = false) -> Array[Dictionary]:
	var eligible: Array[Dictionary] = []
	if target == null or not target.is_alive or not target.reaction_available or is_incapacitated(target):
		return eligible
	var normalized_type := damage_type.to_lower()
	for option in _damage_reduction_options_from_features(target):
		var uses_pool := str(option.get("uses_pool", ""))
		if not uses_pool.is_empty() and int(target.feature_uses.get(uses_pool, 0)) <= 0:
			continue
		var allowed_types: Array = option.get("damage_types", [])
		if not allowed_types.is_empty():
			var matches_type := normalized_type in allowed_types
			if not matches_type and has_physical_additional:
				matches_type = allowed_types.any(func(t): return str(t) in ["bludgeoning", "piercing", "slashing"])
			if not matches_type:
				continue
		eligible.append(option)
	return eligible


static func _damage_reduction_decision_matches(option: Dictionary, reaction_decisions: Dictionary) -> bool:
	var generic: Variant = reaction_decisions.get("damage_reduction_reaction", null)
	if generic is bool and generic:
		return true
	if generic is String and (generic == str(option.get("id", "")) or generic == str(option.get("feature_id", "")) or generic == str(option.get("decision_key", ""))):
		return true
	if generic is Dictionary and not generic.is_empty():
		var wanted := str(generic.get("feature_id", generic.get("id", "")))
		if wanted.is_empty() or wanted == str(option.get("id", "")) or wanted == str(option.get("feature_id", "")) or wanted == str(option.get("decision_key", "")):
			return true
	var dkey := str(option.get("decision_key", ""))
	if not dkey.is_empty() and bool(reaction_decisions.get(dkey, false)):
		return true
	var fid := str(option.get("feature_id", ""))
	if not fid.is_empty() and bool(reaction_decisions.get(fid, false)):
		return true
	if fid == "goliath_stones_endurance" and bool(reaction_decisions.get("stones_endurance", false)):
		return true
	return false


static func apply_damage_reduction_reaction(target: Character, rolled_damage: int, damage_type: String, reaction_decisions: Dictionary, has_physical_additional: bool = false) -> Dictionary:
	var options := incoming_damage_reduction_options(target, damage_type, has_physical_additional)
	if options.is_empty():
		return {"applied": false, "before": rolled_damage, "after": rolled_damage, "prevented": 0, "reduced_to_zero": false, "can_redirect": false}
	var chosen: Dictionary = {}
	for option in options:
		if _damage_reduction_decision_matches(option, reaction_decisions):
			chosen = option
			break
	if chosen.is_empty():
		return {"applied": false, "before": rolled_damage, "after": rolled_damage, "prevented": 0, "reduced_to_zero": false, "can_redirect": false}
	target.reaction_available = false
	var uses_pool := str(chosen.get("uses_pool", ""))
	if not uses_pool.is_empty():
		target.feature_uses[uses_pool] = maxi(0, int(target.feature_uses.get(uses_pool, 0)) - 1)
	var die_roll := Dice.parse_dice_string(str(chosen.get("dice", "1d10")), {}, target)
	var ability_mod := target.ability_scores.get_ability_modifier(str(chosen.get("ability", "DEX"))) if not str(chosen.get("ability", "")).is_empty() else 0
	var level_bonus := target.level if bool(chosen.get("add_level", false)) else 0
	var reduction := maxi(0, die_roll + ability_mod + level_bonus)
	var after := maxi(0, rolled_damage - reduction)
	var prevented := mini(rolled_damage, reduction)
	var redirect_rule: Dictionary = chosen.get("redirect", {})
	var can_redirect := after == 0 and not redirect_rule.is_empty()
	var label := str(chosen.get("name", "Damage Reduction"))
	return {
		"applied": true,
		"feature_id": str(chosen.get("feature_id", "")),
		"decision_key": str(chosen.get("decision_key", "")),
		"name": label,
		"dice_roll": die_roll,
		"ability_mod": ability_mod,
		"level_bonus": level_bonus,
		"reduction": reduction,
		"prevented": prevented,
		"before": rolled_damage,
		"after": after,
		"reduced_to_zero": after == 0,
		"can_redirect": can_redirect,
		"redirect_rule": redirect_rule.duplicate(true),
		"message": "%s uses %s to reduce damage by %d. " % [target.character_name, label, prevented],
	}


static func resolve_damage_redirect(actor: Character, target, damage_type: String, rule: Dictionary, context: Dictionary = {}) -> Dictionary:
	if actor == null or target == null or rule.is_empty():
		return {"success": false, "damage": 0, "refused": true, "reason": "unavailable", "message": "Damage redirection is unavailable."}
	if context.has("reduced_to_zero") and not bool(context["reduced_to_zero"]):
		return {"success": false, "damage": 0, "refused": true, "reason": "not_reduced_to_zero", "message": "Damage must be reduced to 0 before redirecting."}
	if context.has("remaining_damage") and int(context["remaining_damage"]) > 0:
		return {"success": false, "damage": 0, "refused": true, "reason": "not_reduced_to_zero", "message": "Damage must be reduced to 0 before redirecting."}
	if not is_alive_entity(target):
		return {"success": false, "damage": 0, "refused": true, "reason": "target_not_alive", "message": "Redirect target must be alive."}
	var is_ranged := bool(context.get("is_ranged", int(context.get("attack_range", 1)) > 1))
	var max_range_feet := int(rule.get("ranged_range_feet", 60)) if is_ranged else int(rule.get("melee_range_feet", 5))
	var distance_feet := -1
	if context.has("distance_feet"):
		distance_feet = int(context["distance_feet"])
	elif context.has("origin") and context.has("target_position"):
		distance_feet = HexUtils.get_distance(context["origin"], context["target_position"]) * 5
	if distance_feet >= 0 and distance_feet > max_range_feet:
		return {"success": false, "damage": 0, "refused": true, "reason": "out_of_range", "message": "Redirect target is beyond %d feet." % max_range_feet}
	var grid: HexGrid = context.get("grid", null) as HexGrid
	var origin: Vector2i = context.get("origin", Vector2i.ZERO)
	var target_pos: Vector2i = context.get("target_position", target.get("hex_position", Vector2i.ZERO) if target is Dictionary else Vector2i.ZERO)
	if bool(rule.get("forbid_total_cover", true)):
		if bool(context.get("total_cover", false)) or (grid != null and CoverRules.blocks_target(origin, target_pos, grid, CoverRules.source_plane(actor, grid))):
			return {"success": false, "damage": 0, "refused": true, "reason": "total_cover", "message": "Redirect target has Total Cover."}
	if bool(rule.get("requires_sight", true)):
		if (context.has("can_see") and not bool(context["can_see"])) or (grid != null and not CombatPerception.can_see_target(actor, target, origin, target_pos, grid)):
			return {"success": false, "damage": 0, "refused": true, "reason": "not_visible", "message": "Redirect target must be visible."}
	var focus_cost := int(rule.get("focus_cost", 1))
	if focus_cost > 0 and not actor.spend_focus_points(focus_cost):
		return {"success": false, "damage": 0, "refused": true, "reason": "insufficient_focus", "message": "Not enough Focus Points to redirect."}
	var dc_ability := str(rule.get("dc_ability", "WIS"))
	var dc := 8 + actor.proficiency_bonus + actor.ability_scores.get_ability_modifier(dc_ability)
	var save_ability := str(rule.get("save_ability", "DEX"))
	var save := 0
	var cover_bonus := 0
	if grid != null and save_ability == "DEX":
		var deg := CoverRules.degree(origin, target_pos, grid, CoverRules.source_plane(actor, grid))
		cover_bonus = 2 if deg == 1 else (5 if deg == 2 else 0)
	if target is Character:
		save = target.saving_throw_to_dc(save_ability, dc) + cover_bonus
	elif target is Dictionary:
		save = BarbarianRules.roll_monster_save(target, save_ability) + cover_bonus
	var rolled := 0
	if save < dc:
		var dice_count := maxi(1, int(rule.get("damage_dice_count", 2)))
		var die_expr := actor.get_martial_arts_die() if str(rule.get("damage_dice_source", "martial_arts_die")) == "martial_arts_die" else str(rule.get("damage_die", "1d6"))
		for _i in dice_count:
			rolled += Dice.parse_dice_string(die_expr, {}, actor)
		var dmg_ability := str(rule.get("damage_ability", "DEX"))
		if not dmg_ability.is_empty():
			rolled += actor.ability_scores.get_ability_modifier(dmg_ability)
		rolled = maxi(0, rolled)
	var settlement := resolve_damage(target, rolled, damage_type, {}, false, false, actor) if rolled > 0 else {"damage": 0, "resolved": 0}
	var damage := int(settlement.get("damage", 0))
	var target_name: String = target.character_name if target is Character else str(target.get("name", "target"))
	return {
		"success": true,
		"damage": damage,
		"rolled": rolled,
		"damage_type": damage_type,
		"save_total": save,
		"dc": dc,
		"saved": save >= dc,
		"focus_spent": focus_cost,
		"message": "Deflect Attacks redirects %d %s damage to %s (%s %d vs DC %d)." % [damage, damage_type, target_name, save_ability, save, dc],
	}


static func resolve_deflect_redirect(monk: Character, target, damage_type: String, context: Dictionary = {}) -> Dictionary:
	if monk == null or target == null:
		return {"success": false, "damage": 0, "refused": true}
	var rule: Dictionary = context.get("redirect_rule", {}) if context.get("redirect_rule") is Dictionary else {}
	if rule.is_empty():
		for option in _damage_reduction_options_from_features(monk):
			if not option.get("redirect", {}).is_empty():
				rule = option["redirect"]
				break
	if rule.is_empty():
		return {"success": false, "damage": 0, "refused": true, "reason": "no_redirect_feature"}
	return resolve_damage_redirect(monk, target, damage_type, rule, context)


## Costs belong to the validated command, not to individual strikes.
static func resolve_flurry_of_blows(attacker: Character, target_entity) -> Array[Dictionary]:
	var results: Array[Dictionary] = []
	var strike_count := 3 if attacker != null and attacker.has_feature_effect("heightened_focus") else 2
	for strike_index in strike_count:
		if target_entity is Character and not target_entity.is_alive:
			break
		if target_entity is Dictionary and not target_entity.get("is_alive", true):
			break
		results.append(resolve_unarmed_attack(attacker, target_entity))
		if target_entity is Dictionary and int(target_entity.get("current_hp", 0)) <= 0:
			target_entity["is_alive"] = false
	return results


static func spell_grants_condition(spell_data: Dictionary, condition: String) -> bool:
	if str(spell_data.get("condition_on_failed_save", "")) == condition:
		return true
	for effect in spell_data.get("effects", []):
		if effect is Dictionary and str(effect.get("type", "")) == "grant_condition" and (str(effect.get("condition", "")) == condition or condition in effect.get("condition_options", [])) and bool(effect.get("on_failed_save", false)):
			return true
	return false


## Activate Barbarian Reckless Attack for the current turn.
## The marker lasts through the rest of the round so monster attacks gain
## advantage, then CombatState clears it when the barbarian's next turn starts.
static func activate_reckless_attack(attacker: Character) -> Dictionary:
	if attacker == null or not attacker.has_feature("barbarian_reckless_attack"):
		return {"success": false, "message": "Reckless Attack is unavailable."}
	if int(attacker.feature_uses.get("barbarian_reckless_attack_used_this_turn", 0)) > 0:
		return {"success": false, "message": "Reckless Attack was already chosen this turn."}
	attacker.feature_uses["barbarian_reckless_attack_used_this_turn"] = 1
	attacker.add_condition("reckless_attack", 2)
	return {"success": true, "message": "%s attacks recklessly until their next turn." % attacker.character_name}


## Detect nearby celestial, fiend, and undead monster records for Paladin Divine Sense.
## Monster creature types come from curated production data, never name matching.
static func resolve_divine_sense(caster: Character, monsters: Array, origin: Vector2i, max_distance: int = 12, current_round: int = 0, refreshing: bool = false) -> Dictionary:
	const FEATURE_ID := "paladin_channel_divinity_divine_sense"
	if caster == null or not caster.has_feature(FEATURE_ID):
		return {"success": false, "target_ids": [], "message": "Divine Sense is unavailable."}
	var detection_types: Array = ["celestial", "fiend", "undead"]
	var duration_rounds := 100
	var feature_data: Dictionary = caster.get_feature(FEATURE_ID)
	for effect in feature_data.get("effects", []):
		if effect.get("type", "") == "divine_sense":
			if effect.get("creature_types", []) is Array:
				detection_types = effect.get("creature_types", [])
			duration_rounds = maxi(1, int(effect.get("duration_minutes", 10)) * 10)
			break
	var target_ids: Array[String] = []
	var target_labels: Array[String] = []
	for monster in monsters:
		if not monster is Dictionary or not monster.get("is_alive", true):
			continue
		var creature_type := str(monster.get("creature_type", ""))
		if creature_type not in detection_types:
			continue
		if HexUtils.get_distance(origin, monster.get("hex_position", Vector2i.ZERO)) > max_distance:
			continue
		var target_id := str(monster.get("id", ""))
		if target_id.is_empty():
			continue
		target_ids.append(target_id)
		var target_position: Vector2i = monster.get("hex_position", Vector2i.ZERO)
		target_labels.append("%s (%s) at %s" % [monster.get("name", target_id), creature_type, target_position])
	caster.feature_uses["paladin_divine_sense_targets"] = target_ids
	if not refreshing:
		caster.feature_uses["paladin_divine_sense_expires_round"] = current_round + duration_rounds
	return {"success": true, "target_ids": target_ids, "labels": target_labels, "message": "Divine Sense detects: %s." % ", ".join(target_labels) if not target_labels.is_empty() else "Divine Sense detects no nearby celestial, fiend, or undead."}


## Grant one captured, hour-long die for a failed D20 Test.
static func resolve_bardic_inspiration(caster: Character, target: Character, distance_feet: int = 0) -> Dictionary:
	if not BardicInspirationRules.can_receive(caster, target, distance_feet) or not caster.has_feature("bard_bardic_inspiration"):
		return {"success": false, "message": "Bardic Inspiration needs another valid ally."}
	if BardicInspirationRules.has_die(target):
		return {"success": false, "message": "%s already has Bardic Inspiration." % target.character_name}
	if not caster.use_feature("bard_bardic_inspiration"):
		return {"success": false, "message": "%s has no Bardic Inspiration uses remaining." % caster.character_name}
	var die := "1d6"
	var feature := caster.get_feature("bard_bardic_inspiration")
	for effect in feature.get("effects", []):
		if effect.get("type", "") != "bardic_inspiration":
			continue
		var die_by_level: Dictionary = effect.get("die_by_level", {})
		var threshold := 0
		for key in die_by_level:
			if int(key) <= caster.level and int(key) > threshold:
				threshold = int(key)
		if threshold > 0:
			die = str(die_by_level[str(threshold)])
		else:
			die = str(effect.get("die", die))
	target.feature_uses["bardic_inspiration_die"] = die
	target.feature_uses["bardic_inspiration_source"] = caster.character_name
	target.feature_uses["bardic_inspiration_seconds_remaining"] = 3600
	return {"success": true, "die": die, "message": "%s grants %s Bardic Inspiration (%s)." % [caster.character_name, target.character_name, die]}


## Mark a monster for a ranger's concentration-bound Favored Foe feature.
static func resolve_favored_foe_mark(attacker: Character, target_entity: Dictionary) -> Dictionary:
	if attacker == null or target_entity.is_empty() or not attacker.has_feature("ranger_favored_foe"):
		return {"success": false, "message": "Favored Foe needs a valid ranger and target."}
	var target_id := str(target_entity.get("id", ""))
	if target_id.is_empty():
		return {"success": false, "message": "Favored Foe target has no stable combat identity."}
	var conditions: Dictionary = target_entity.get("conditions", {})
	conditions["favored_foe"] = 10
	target_entity["conditions"] = conditions
	attacker.feature_uses["ranger_favored_foe_target_id"] = target_id
	attacker.concentrating_on = {
		"spell_id": "ranger_favored_foe",
		"targets": [],
		"effects": []
	}
	return {"success": true, "target_id": target_id, "message": "%s marks %s as a Favored Foe." % [attacker.character_name, target_entity.get("name", "the target")]}


## Resolve the once-per-turn bonus damage from an active Favored Foe mark.
static func resolve_favored_foe_damage(attacker: Character, target_entity: Dictionary) -> Dictionary:
	if attacker == null or target_entity.is_empty() or not attacker.has_feature("ranger_favored_foe"):
		return {"success": false, "damage": 0, "message": "No Favored Foe damage applies."}
	var target_id := str(target_entity.get("id", ""))
	if str(attacker.feature_uses.get("ranger_favored_foe_target_id", "")) != target_id:
		return {"success": false, "damage": 0, "message": "Target is not the ranger's Favored Foe."}
	if not target_entity.get("conditions", {}).has("favored_foe") or int(attacker.feature_uses.get("ranger_favored_foe_used_this_turn", 0)) > 0:
		return {"success": false, "damage": 0, "message": "Favored Foe damage is unavailable this turn."}
	var dice := "1d4"
	if attacker.level >= 14:
		dice = "1d8"
	elif attacker.level >= 6:
		dice = "1d6"
	var rolled := Dice.parse_dice_string(dice)
	var actual := int(resolve_damage(target_entity, rolled, "", {}, false, false, attacker)["damage"])
	attacker.feature_uses["ranger_favored_foe_used_this_turn"] = 1
	return {"success": true, "damage": actual, "dice": dice, "message": "Favored Foe deals +%d %s damage." % [actual, dice]}


const REVEALABLE_TRAITS := ["damage_immunities", "condition_immunities", "damage_resistances", "damage_vulnerabilities"]

## Generic `reveal_target_traits`: while the target is one of the observer's
## current concentration targets for `while_concentration_target.spell_id` and
## carries its `condition`, the observer knows the listed defensive traits.
static func revealed_target_traits(observer: Character, target_entity) -> Dictionary:
	if observer == null or target_entity == null:
		return {"known": false}
	var traits: Array[String] = []
	var sources: Array[String] = []
	var effects: Array[Dictionary] = []
	for feature in observer.features:
		for feature_effect in observer._feature_effects(feature):
			if feature_effect is Dictionary and str(feature_effect.get("type", "")) == "reveal_target_traits":
				var named: Dictionary = feature_effect.duplicate()
				named["feature_name"] = str(feature.get("name", feature.get("id", "")))
				effects.append(named)
	for effect in effects:
		var gate: Dictionary = effect.get("while_concentration_target", {})
		if str(observer.concentrating_on.get("spell_id", "")) != str(gate.get("spell_id", "")):
			continue
		if not observer.concentrating_on.get("targets", []).any(func(t): return is_same(t, target_entity)):
			continue
		if not str(gate.get("condition", "")).is_empty() and not has_condition(target_entity, str(gate.get("condition", ""))):
			continue
		for trait_name in effect.get("traits", []):
			if str(trait_name) not in traits: traits.append(str(trait_name))
		if str(effect.feature_name) not in sources: sources.append(str(effect.feature_name))
	if traits.is_empty():
		return {"known": false}
	var values := {}
	for trait_name in REVEALABLE_TRAITS:
		values[trait_name] = [] as Array[String]
	if target_entity is Dictionary:
		for trait_name in REVEALABLE_TRAITS:
			for item in target_entity.get(trait_name, []):
				var s := str(item)
				if not s.is_empty() and s not in values[trait_name]: values[trait_name].append(s)
	elif target_entity is Character:
		for item in DataLoader.get_race(target_entity.race_id).get("damage_resistances", []):
			var s := str(item)
			if not s.is_empty() and s not in values.damage_resistances: values.damage_resistances.append(s)
		if not target_entity.protection_from_energy_type.is_empty() and target_entity.protection_from_energy_type not in values.damage_resistances:
			values.damage_resistances.append(target_entity.protection_from_energy_type)
	var labels := {"damage_immunities": "Damage Immunities", "condition_immunities": "Condition Immunities", "damage_resistances": "Resistances", "damage_vulnerabilities": "Vulnerabilities"}
	var sections: Array[String] = []
	var result := {"known": true, "sources": sources}
	for trait_name in REVEALABLE_TRAITS:
		if trait_name not in traits: continue
		result[trait_name] = values[trait_name]
		if not values[trait_name].is_empty():
			sections.append("%s (%s)" % [labels[trait_name], ", ".join(values[trait_name])])
	result["summary"] = "; ".join(sections) if not sections.is_empty() else "none of the revealed traits"
	return result


## Resolve a basic weapon attack.
## Returns a result dictionary describing the hit, miss, crit, damage, and logs.
static func shillelagh_damage_die(character_level: int) -> String:
	if character_level >= 17:
		return "2d6"
	if character_level >= 11:
		return "1d12"
	if character_level >= 5:
		return "1d10"
	return "1d8"


static func true_strike_bonus_damage(character_level: int) -> String:
	if character_level >= 17:
		return "3d6"
	if character_level >= 11:
		return "2d6"
	if character_level >= 5:
		return "1d6"
	return ""


## Authored bands override the old single hex range for all targeting hosts.
## Melee weapons with Thrown keep their melee reach and ability at close range.
static func weapon_range_hexes(weapon: Dictionary) -> int:
	if int(weapon.get("long_range_feet", 0)) > 0:
		return int(weapon.long_range_feet) / 5
	return maxi(int(weapon.get("range", 1)), int(weapon.get("thrown_range", 0)))


static func attack_sequence_error(sequence: Variant, attacks: Variant) -> String:
	if not sequence is Dictionary or not sequence.get("members") is Array or sequence.members.size() < 2 or sequence.members.size() > 20:
		return "multiattack requires two to twenty attack member IDs"
	for key in sequence:
		if key not in ["members", "limits"]: return "multiattack contains an unknown field"
	if not attacks is Array: return "multiattack requires attacks"
	var ids := []
	for attack in attacks:
		if not attack is Dictionary: return "multiattack attacks must be objects"
		var id := str(attack.get("id", ""))
		if id.is_empty() or id in ids: return "multiattack attacks require unique IDs"
		ids.append(id)
	for member in sequence.members:
		var options: Array = [member] if member is String else member if member is Array else []
		if options.is_empty(): return "multiattack member requires attack options"
		var seen := []
		for option in options:
			if not option is String or option not in ids or option in seen: return "multiattack member does not name unique attacks"
			seen.append(option)
	var limits: Variant = sequence.get("limits", {})
	if not limits is Dictionary: return "multiattack limits must be an object"
	for id in limits:
		if id not in ids or not ResourcePoolRules._integer(limits[id], 1, sequence.members.size()): return "multiattack limit requires an attack ID and positive count"
	if not attack_sequence_remaining_possible(sequence, ids, 0, {}):
		return "multiattack limits cannot satisfy every member"
	return ""


static func attack_sequence_remaining_possible(sequence: Dictionary, ids: Array, start: int, used: Dictionary) -> bool:
	var members: Array = sequence.members
	var limits: Dictionary = sequence.get("limits", {})
	var slots: Array = []
	for id in ids:
		for unused in maxi(0, int(limits.get(id, members.size())) - int(used.get(id, 0))):
			slots.append(id)
	var assigned := []
	assigned.resize(slots.size())
	assigned.fill(-1)
	for index in range(start, members.size()):
		if not _assign_attack_sequence_member(index, members, slots, assigned, {}): return false
	return true


static func _assign_attack_sequence_member(index: int, members: Array, slots: Array, assigned: Array, seen: Dictionary) -> bool:
	var member: Variant = members[index]
	var options: Array = [member] if member is String else member
	for slot in slots.size():
		if slots[slot] not in options or seen.has(slot): continue
		seen[slot] = true
		if int(assigned[slot]) < 0 or _assign_attack_sequence_member(int(assigned[slot]), members, slots, assigned, seen):
			assigned[slot] = index
			return true
	return false


static func resolve_weapon_attack(attacker: Character, target_entity, weapon_data: Dictionary, advantage: bool = false, disadvantage: bool = false, reaction_decisions: Dictionary = {}, additional_damage: Dictionary = {}) -> Dictionary:
	if attacker == null or is_incapacitated(attacker):
		return {"success":false, "hit":false, "refused":true, "damage":0, "message":"An Incapacitated creature cannot attack."}
	var visibility: Dictionary = reaction_decisions.get("spell_visibility", reaction_decisions.get("weapon_visibility", {}))
	var grid: HexGrid = visibility.get("grid")
	if grid != null:
		var observer: Variant = visibility.get("observer", attacker)
		var origin: Vector2i = visibility["caster_position"]
		var destination: Vector2i = visibility["target_position"]
		if CoverRules.blocks_target(origin, destination, grid) or not Targeting.has_line_of_sight(origin, destination, grid) or not CombatPerception.can_locate_target(observer, target_entity, origin, destination, grid):
			return {"hit": false, "refused": true, "message": "The target's location is unknown or obstructed."}
		weapon_data = weapon_data.duplicate(true)
		weapon_data["attack_distance"] = HexUtils.get_distance(origin, destination)
	var containment_error := ContainmentRules.target_error(attacker, target_entity, weapon_data)
	if not containment_error.is_empty(): return {"success": false, "hit": false, "damage": 0, "message": containment_error}
	if is_charmed_by(attacker, target_entity):
		return {"success": false, "hit": false, "damage": 0, "charmed_blocked": true, "message": "%s cannot attack their charmer." % attacker.character_name}
	weapon_data = weapon_data.duplicate(true)
	weapon_data["_damage_two_hands"] = attacker.inventory.get_equipped(Inventory.Slot.SHIELD).is_empty() and attacker.inventory.get_equipped(Inventory.Slot.OFFHAND).is_empty()
	# S-250: authored range bands are in feet. Existing fixtures that only carry
	# a hex range keep their old behavior; production ranged weapons can declare
	# both bands without converting feet to board cells in the catalog.
	var distance_hexes := int(weapon_data.get("attack_distance", weapon_data.get("range", 1)))
	var distance_feet := int(weapon_data.get("attack_distance_feet", distance_hexes * 5))
	var normal_range := int(weapon_data.get("normal_range_feet", 0))
	var long_range := int(weapon_data.get("long_range_feet", 0))
	if normal_range > 0 and long_range > 0:
		if distance_feet > long_range:
			return {"success": false, "hit": false, "damage": 0, "message": "That target is beyond this weapon's maximum range."}
		if distance_feet > normal_range:
			disadvantage = true
	if has_condition(attacker, "resilient_sphere") or has_condition(target_entity, "resilient_sphere"):
		return {"hit": false, "damage": 0, "blocked_by_resilient_sphere": true, "message": "The attack cannot pass through Resilient Sphere."}
	var magic_weapon_bonus := SpellEffects.magic_weapon_bonus(attacker, str(weapon_data.get("id", "")))
	if magic_weapon_bonus > 0:
		weapon_data["magical"] = true
	var sacred_enhancement := active_weapon_enhancement(attacker, weapon_data)
	if not sacred_enhancement.is_empty():
		weapon_data["magical"] = true
		var chosen_enh_type := str(reaction_decisions.get("weapon_damage_type", reaction_decisions.get("sacred_weapon_damage_type", ""))).to_lower()
		var allowed_enh_types: Array = sacred_enhancement.get("optional_damage_types", [])
		if not chosen_enh_type.is_empty() and chosen_enh_type in allowed_enh_types:
			weapon_data["damage_type"] = chosen_enh_type
	elif attacker.has_condition("sacred_weapon") and not attacker.sacred_weapon_copy_id.is_empty() and attacker.inventory.attacking_copy_id(str(weapon_data.get("id", ""))) == attacker.sacred_weapon_copy_id:
		weapon_data["magical"] = true
	var item_bonus := MagicPropertyRules.weapon_copy_bonus(attacker, str(weapon_data.get("id", ""))) # Batch 080: exact copy's authored +N.
	if not item_bonus.is_empty():
		weapon_data["_item_weapon_bonus"] = item_bonus
		if not bool(item_bonus.magical) and magic_weapon_bonus <= 0: weapon_data["magical"] = false
	var ammunition_error := AmmunitionRules.commit(attacker, weapon_data)
	if not ammunition_error.is_empty(): return {"success":false, "hit":false, "damage":0, "refused":true, "message":ammunition_error}
	if SpellEffects.has_spell(target_entity, "sanctuary"):
		var sanctuary_dc := _spell_effect_save_dc(target_entity, "sanctuary", attacker.get_spell_save_dc())
		var sanctuary_save := int(attacker.saving_throw_test_to_dc("WIS", sanctuary_dc, false, false, reaction_decisions).get("total", 0))
		if sanctuary_save < sanctuary_dc:
			return {"hit": false, "damage": 0, "sanctuary_blocked": true, "sanctuary_save_total": sanctuary_save, "sanctuary_save_dc": sanctuary_dc, "message": "%s fails the Wisdom save against Sanctuary and loses the attack." % attacker.character_name}
	SpellEffects.consume_spell(attacker, "sanctuary", "attack", {"actor_id": attacker.character_id, "action": "attack"})
	if attacker.creature_type in protected_creature_types_for_target(target_entity):
		disadvantage = true
	BarbarianRules.maintain_rage(attacker)
	if attacker.has_condition("shillelagh"):
		if str(weapon_data.get("id", "")) != attacker.shillelagh_weapon_id:
			attacker.remove_condition("shillelagh")
			attacker.shillelagh_weapon_id = ""
		elif attacker.shillelagh_copy_id.is_empty() or attacker.inventory.attacking_copy_id(attacker.shillelagh_weapon_id) == attacker.shillelagh_copy_id:
			weapon_data["ability"] = attacker.get_spellcasting_ability()
			weapon_data["damage"] = shillelagh_damage_die(attacker.level)
			weapon_data["damage"] += "+" + str(weapon_data["ability"])
			weapon_data["damage_type"] = str(reaction_decisions.get("shillelagh_damage_type", weapon_data.get("damage_type", "bludgeoning")))
			weapon_data["magical"] = true
	if weapon_data.get("type", "") == "weapon" and not weapon_data.has("wild_shape_attack"):
		var properties: Array = weapon_data.get("properties", [])
		if "finesse" in properties and not bool(weapon_data.get("_true_strike", false)) and not attacker.has_condition("shillelagh"):
			weapon_data["ability"] = "DEX" if attacker.ability_scores.get_score("DEX") > attacker.ability_scores.get_score("STR") else "STR"
		var damage := str(weapon_data.get("damage", "1"))
		if "versatile" in properties and attacker.inventory.get_equipped(Inventory.Slot.SHIELD).is_empty() and attacker.inventory.get_equipped(Inventory.Slot.OFFHAND).is_empty():
			# CXM-23: the two-handed die is the weapon's own versatile_damage.
			var die := str(weapon_data.get("versatile_damage", ""))
			if not die.is_empty():
				damage = damage.replace(damage.split("+")[0].strip_edges(), die)
		weapon_data["damage"] = damage
		# Heavy weapons are harder to use when the relevant physical ability is
		# below 13. Thrown attacks keep the weapon's normal ability selection.
		if "heavy" in properties:
			var heavy_ability := "DEX" if "ranged" in properties else "STR"
			if attacker.ability_scores.get_score(heavy_ability) < 13:
				disadvantage = true
	if WarlockRules.is_pact_weapon(attacker, weapon_data):
		weapon_data["ability"] = str(WarlockRules.granted(attacker, "pact_weapon").get("attack_ability", "CHA"))
	if attacker.can_use_martial_arts() and (attacker.is_monk_weapon(weapon_data) or weapon_data.get("id", "") == "unarmed_strike"):
		if attacker.ability_scores.get_score("DEX") > attacker.ability_scores.get_score("STR") and not bool(weapon_data.get("_true_strike", false)):
			weapon_data["ability"] = "DEX"
		var current_die := str(weapon_data.get("damage", "1d4")).split("+")[0].strip_edges()
		if current_die.begins_with("1d") and current_die.substr(2).to_int() < attacker.get_martial_arts_die().substr(2).to_int():
			weapon_data["damage"] = attacker.get_martial_arts_die()
		if not ["STR", "DEX", "CON", "INT", "WIS", "CHA"].any(func(token): return token in str(weapon_data.get("damage", ""))):
			weapon_data["damage"] = str(weapon_data.get("damage", "1d6")) + "+" + str(weapon_data.get("ability", "STR"))
	if bool(weapon_data.get("_true_strike", false)) and not attacker.has_condition("shillelagh"):
		var weapon_die := str(weapon_data.get("damage", "1d4")).split("+")[0].strip_edges()
		weapon_data["damage"] = weapon_die + "+" + str(weapon_data.get("ability", attacker.get_spellcasting_ability()))
	weapon_data = AttackProfileRules.apply_weapon(attacker, weapon_data, reaction_decisions)
	# Ordinary catalog weapons carry dice, not the wielder's ability bonus.
	# Add it only after all ability overrides, leaving stat-block profiles alone.
	if weapon_data.get("type", "") == "weapon" and not weapon_data.has("wild_shape_attack") and not bool(weapon_data.get("fixed_damage", false)):
		var formula := str(weapon_data.get("damage", "1"))
		if "d" in formula.to_lower() and not ["STR", "DEX", "CON", "INT", "WIS", "CHA"].any(func(token): return token in formula.to_upper()):
			weapon_data["damage"] = formula + "+" + str(weapon_data.get("ability", "STR"))
	var attack_distance_hexes := int(weapon_data.get("attack_distance", weapon_data.get("range", 1)))
	if target_entity is Dictionary and target_entity.has("stunning_strike_advantage"):
		advantage = true
		target_entity.erase("stunning_strike_advantage")
	if attack_target_grants_advantage(target_entity, attack_distance_hexes, true):
		advantage = true
	if has_condition(target_entity, "reckless_attack"):
		advantage = true
	if consume_attack_against_markers(target_entity):
		advantage = true
	var attack_distance_feet := maxi(0, attack_distance_hexes * 5)
	var perception := CombatPerception.attack_visibility(attacker, target_entity, attack_distance_feet, reaction_decisions)
	if attack_target_imposes_disadvantage(target_entity, attack_distance_hexes, bool(perception.target_sees_attacker)): disadvantage = true
	reaction_decisions = reaction_decisions.duplicate()
	reaction_decisions["perception_handles_blindness"] = true
	reaction_decisions["attack_target_id"] = actor_id(target_entity)
	var invisible_attack_advantage := bool(perception.advantage)
	var unseen_target_disadvantage := bool(perception.disadvantage)
	var blur_target_disadvantage := is_blurred_against(target_entity, attacker, attack_distance_feet)
	var ability: String = weapon_data.get("ability", "STR")
	if ability == "STR" and attacker.has_condition("reckless_attack"):
		advantage = true
	advantage = FighterRules.attack_advantage(attacker, target_entity) or is_outlined_for(target_entity, attacker) or invisible_attack_advantage or advantage
	if target_entity is Dictionary:
		var target_conditions: Dictionary = target_entity.get("conditions", {})
		for feature in attacker.features:
			for effect in attacker._feature_effects(feature):
				if effect.get("type", "") == "attack_advantage_against_condition" and target_conditions.has(str(effect.get("condition", ""))) and condition_owned_by(target_entity, str(effect.get("condition", "")), attacker):
					advantage = true
	if target_entity is Character and target_entity.has_feature("rogue_elusive") and not is_incapacitated(target_entity):
		# Elusive cancels Advantage sources against the Rogue unless incapacitated.
		advantage = false
	var brutal_effects: Array[String] = []
	# These penalties are applied by make_attack_roll too; eligibility must see
	# them before it commits the one Brutal Strike attack, even for direct callers.
	advantage = advantage or TetherRules.grip_advantage(attacker, target_entity)
	disadvantage = disadvantage or attack_disadvantage_against(attacker, target_entity) or attacker_has_condition_disadvantage(attacker, ability, reaction_decisions) or unseen_target_disadvantage or blur_target_disadvantage
	var requested_brutal: Variant = reaction_decisions.get("barbarian_brutal_strike_effects", [])
	if requested_brutal is Array:
		for effect in requested_brutal:
			if effect is String:
				brutal_effects.append(effect)
	if not brutal_effects.is_empty() and BarbarianRules.commit_brutal_strike(attacker, weapon_data, disadvantage, brutal_effects):
		# Brutal Strike trades every source of Advantage on this roll.
		advantage = false
	else:
		brutal_effects.clear()

	# Resolve the comparison target before any terminal outcome so even natural
	# misses carry the same authoritative activity shape as ordinary attacks.
	var target_ac := entity_ac(target_entity)

	target_ac += CoverRules.bonus(reaction_decisions, weapon_data)

	# Roll attack
	var helped_attack := consume_attack_help(target_entity, attacker)
	advantage = advantage or helped_attack
	# CXM-23: a creature's Sap gives this character's next attack roll Disadvantage.
	disadvantage = FighterRules.take_creature_sap(attacker) or disadvantage
	var attack_result := attacker.make_attack_roll(ability, advantage, disadvantage, weapon_data, reaction_decisions)
	reveal_hidden_attacker(attacker)
	SpellEffects.consume_spell(attacker, "invisibility", "attack", {"actor_id": attacker.character_id, "action": "attack"})
	if magic_weapon_bonus > 0:
		attack_result["total"] = int(attack_result.get("total", 0)) + magic_weapon_bonus
		attack_result["activity_modifiers"].append({"label": "Magic Weapon", "value": magic_weapon_bonus})
	if not sacred_enhancement.is_empty():
		var enh_ability := str(sacred_enhancement.get("attack_bonus_ability", "CHA"))
		var enh_min := int(sacred_enhancement.get("attack_bonus_min", 1))
		var sacred_bonus := maxi(enh_min, attacker.ability_scores.get_ability_modifier(enh_ability))
		attack_result["total"] = int(attack_result.get("total", 0)) + sacred_bonus
		attack_result["activity_modifiers"].append({"label": str(sacred_enhancement.get("_feature_name", "Sacred Weapon")), "value": sacred_bonus})
	elif attacker.has_condition("sacred_weapon") and not attacker.sacred_weapon_copy_id.is_empty() and attacker.inventory.attacking_copy_id(str(weapon_data.get("id", ""))) == attacker.sacred_weapon_copy_id:
		var sacred_bonus := maxi(1, attacker.ability_scores.get_ability_modifier("CHA"))
		attack_result["total"] = int(attack_result.get("total", 0)) + sacred_bonus
		attack_result["activity_modifiers"].append({"label": "Sacred Weapon", "value": sacred_bonus})
	var item_attack := int(weapon_data.get("_item_weapon_bonus", {}).get("attack", 0))
	if item_attack > 0:
		attack_result["total"] = int(attack_result.get("total", 0)) + item_attack
		attack_result["activity_modifiers"].append({"label": "Weapon bonus", "value": item_attack})
	apply_blade_ward_attack_penalty(target_entity, attacker, attack_result)
	var stroke_result := RogueRules.apply_stroke_of_luck_to_attack(attacker, attack_result, bool(reaction_decisions.get("stroke_of_luck", false)))
	attack_result = stroke_result.get("result", attack_result)
	var sundering_bonus := BarbarianRules.consume_sundering_bonus(attacker, target_entity) if target_entity is Dictionary else false
	if sundering_bonus:
		attack_result["total"] = int(attack_result.get("total", 0)) + 5
		attack_result["activity_modifiers"].append({"label": "Sundering Blow", "value": 5})
	var irresistible_ability := ClassProgression.epic_boon_ability(attacker, "irresistible_offense")
	var irresistible_damage := int(attacker.ability_scores.get_score(irresistible_ability)) if not irresistible_ability.is_empty() else 0
	var bardic_bonus := 0
	var bardic_message := ""
	var bardic_die := ""
	var bardic_result := BardicInspirationRules.apply_to_attack_result(attacker, attack_result, target_ac, bool(reaction_decisions.get("bardic_inspiration_attack", reaction_decisions.get("bardic_inspiration", false))))
	if bardic_result.get("used", false):
		bardic_bonus = int(bardic_result.get("bonus", 0))
		bardic_die = str(bardic_result.get("die", "1d6"))
		bardic_message = " [color=cyan]%s[/color]" % bardic_result.get("message", "Bardic Inspiration")
	var provisional_hit: bool = bool(attack_result["is_crit"]) or (not bool(attack_result["is_miss"]) and int(attack_result["total"]) >= target_ac)
	if not provisional_hit and attacker.heroic_inspiration and attacker.fighter_training.get("auto_inspiration", false):
		attacker.heroic_inspiration = false
		var reroll := Dice.roll(20)
		attack_result["total"] += reroll - int(attack_result["natural"])
		attack_result["natural"] = reroll
		for i in attack_result["roll_kept"].size():
			attack_result["roll_kept"][i] = false
		attack_result["roll_results"].append(reroll)
		attack_result["roll_kept"].append(true)
		attack_result["is_crit"] = reroll >= attacker.crit_range
		attack_result["is_miss"] = reroll == 1
		provisional_hit = bool(attack_result["is_crit"]) or (not bool(attack_result["is_miss"]) and int(attack_result["total"]) >= target_ac)

	var captured := {
		"attacker": attacker, "target": target_entity, "weapon_data": weapon_data,
		"reaction_decisions": reaction_decisions, "additional_damage": additional_damage,
		"original_target_ac": target_ac,
		"crit_range": attacker.crit_range,
		"ability": ability, "attack_result": attack_result, "magic_weapon_bonus": magic_weapon_bonus,
		"stroke_result": stroke_result, "sundering_bonus": sundering_bonus,
		"irresistible_damage": irresistible_damage, "bardic_bonus": bardic_bonus,
		"bardic_message": bardic_message, "bardic_die": bardic_die, "brutal_effects": brutal_effects
	}
	if bool(reaction_decisions.get("allow_weapon_attack_bonus", false)) and attacker is Character and (target_entity is Dictionary or target_entity is Character) and not bool(stroke_result.get("used", false)):
		captured["provisional_hit"] = provisional_hit
		var allow_numeric_bonus := not provisional_hit and int(attack_result.get("natural", 0)) != 1 and not bool(attack_result.get("is_crit", false)) and not bool(attack_result.get("is_miss", false))
		var allow_hit_adjustments := provisional_hit and not bool(attack_result.get("is_crit", false)) and not bool(attack_result.get("is_miss", false))
		var bonus_options := SpellDamageRolls.attack_choice_options(attacker, "weapon_attack", provisional_hit, allow_numeric_bonus, allow_hit_adjustments, attack_result, ability, target_ac)
		if allow_numeric_bonus:
			bonus_options.append_array(PartyInterventionRules.options(attacker, reaction_decisions.get("players", [])))
		if not bonus_options.is_empty():
			var pending := SpellDamageRolls.create_weapon_attack_bonus_request(attacker, target_entity, captured, bonus_options, reaction_decisions)
			if bool(pending.get("success", false)):
				return pending
	return _settle_weapon_attack_context(captured)


static func _settle_weapon_attack_context(context: Dictionary) -> Dictionary:
	if has_marker(context["attacker"], "no_attacks_or_spells"):
		return {"hit": false, "refused": true, "attack_roll": 0, "target_ac": 0, "message": "%s can't attack in this form." % context["attacker"].character_name}
	var attacker: Character = context["attacker"]
	var target_entity = context["target"]
	var weapon_data: Dictionary = context["weapon_data"]
	var reaction_decisions: Dictionary = context["reaction_decisions"]
	var additional_damage: Dictionary = context["additional_damage"]
	var ability: String = str(context["ability"])
	var attack_result: Dictionary = context["attack_result"]
	var original_attack_result: Dictionary = attack_result.duplicate(true)
	var original_target_ac: int = int(context.get("original_target_ac", 0))
	var target_ac: int = int(context["original_target_ac"])
	var magic_weapon_bonus: int = int(context["magic_weapon_bonus"])
	var stroke_result: Dictionary = context["stroke_result"]
	var sundering_bonus: bool = bool(context["sundering_bonus"])
	var irresistible_damage: int = int(context["irresistible_damage"]) if int(attack_result.get("natural",0))==20 else 0
	var bardic_bonus: int = int(context["bardic_bonus"])
	var bardic_message: String = str(context["bardic_message"])
	var bardic_die: String = str(context["bardic_die"])
	var brutal_effects: Array[String] = context["brutal_effects"]
	var selected_bonus: Dictionary = context.get("selected_bonus", {})
	var override_outcome := ""
	if not selected_bonus.is_empty() and str(selected_bonus.get("resolution", "")) == "outcome_override":
		override_outcome = str(selected_bonus.get("outcome", ""))
		attack_result["outcome_override"] = override_outcome
		attack_result["outcome_override_source"] = str(selected_bonus.get("source_instance_id", ""))
		attack_result["outcome_override_domain"] = str(selected_bonus.get("domain", "weapon_attack"))
		attack_result["outcome_override_stage"] = str(selected_bonus.get("stage", "provisional_outcome"))
	elif not selected_bonus.is_empty() and str(selected_bonus.get("resolution", "")) not in ["attack_total_adjustment", "defending_ac_adjustment", "test_reroll"]:
		var bonus_amount := int(selected_bonus.get("bonus_amount", selected_bonus.get("amount", 0)))
		attack_result["total"] = int(attack_result.get("total", 0)) + bonus_amount
		if str(selected_bonus.get("bonus_kind", "numeric")) == "die":
			var bonus_roll: Dictionary = selected_bonus.get("bonus_roll", {})
			var bonus_terms: Array = attack_result.get("bonus_dice_terms", [])
			bonus_terms.append({
				"count": 1, "sides": int(selected_bonus.get("die_size", 0)),
				"results": bonus_roll.get("rolls", []).duplicate(true),
				"kept": bonus_roll.get("kept", []).duplicate(true),
				"label": str(selected_bonus.get("label", "Attack Bonus")),
				"subtotal": bonus_amount,
			})
			attack_result["bonus_dice_terms"] = bonus_terms
			attack_result["post_roll_bonus_die"] = bonus_roll.duplicate(true)
			attack_result["post_roll_bonus_source"] = str(selected_bonus.get("source_instance_id", ""))
		else:
			var attack_modifiers: Array = attack_result.get("activity_modifiers", [])
			attack_modifiers.append({"label": str(selected_bonus.get("label", "Weapon Attack Bonus")), "value": bonus_amount})
			attack_result["activity_modifiers"] = attack_modifiers
	var is_crit := bool(attack_result["is_crit"])
	if selected_bonus.get("post_roll_reroll", {}) is Dictionary and not selected_bonus.get("post_roll_reroll", {}).is_empty():
		attack_result["post_roll_reroll"] = selected_bonus["post_roll_reroll"].duplicate(true)
	# Native reactions and Peerless Aim see the actual roll outcome. Apply the
	# selected override afterward so its synthetic miss cannot spend a native use.
	var is_hit: bool = is_crit or (not attack_result["is_miss"] and attack_result["total"] >= target_ac)
	if is_hit and (is_unconscious(target_entity) or is_paralyzed(target_entity)) and int(weapon_data.get("attack_distance", weapon_data.get("range", 1))) <= 1:
		is_crit = true
		attack_result["is_crit"] = true
	var reaction_msg := ""
	if stroke_result.get("used", false):
		reaction_msg = "[color=gold]Stroke of Luck turns the failed attack roll into a 20.[/color] "

	# Hit-ward reaction (Shield) for a Player Character target
	if is_hit and not is_crit:
		var shield_payment := HitWardRules.try_spend(target_entity, reaction_decisions, false, int(attack_result["total"]) - CoverRules.bonus(reaction_decisions, weapon_data))
		if not shield_payment.is_empty():
			target_ac = entity_ac(target_entity) + CoverRules.bonus(reaction_decisions, weapon_data)
			is_hit = attack_result["total"] >= target_ac
			reaction_msg = "[color=cyan]%s casts %s as a reaction! AC increases to %d.[/color]\n" % [target_entity.character_name if target_entity is Character else str(target_entity.get("name", "The creature")), shield_payment.name, target_ac]
			var shield_ward: Array = shield_payment.get("ward_events", [])
			for ward_ev in shield_ward:
				if not str(ward_ev.get("message", "")).is_empty():
					reaction_msg += "%s\n" % str(ward_ev["message"])

	var before_peerless := is_hit
	is_hit = FighterRules.peerless_aim(attacker, is_hit)
	if is_hit and not before_peerless:
		reaction_msg += "Peerless Aim turns the miss into a hit. "
	if override_outcome in ["hit", "miss"]:
		is_hit = override_outcome == "hit"
		if not is_hit:
			is_crit = false
			attack_result["is_crit"] = false
		elif (is_unconscious(target_entity) or is_paralyzed(target_entity)) and int(weapon_data.get("attack_distance", weapon_data.get("range", 1))) <= 1:
			is_crit = true
			attack_result["is_crit"] = true
	var adjustment_operation := str(selected_bonus.get("resolution", ""))
	if adjustment_operation in ["attack_total_adjustment", "defending_ac_adjustment"]:
		var adjusted := SpellDamageRolls.apply_attack_result_adjustment(attack_result, target_ac, selected_bonus)
		attack_result = adjusted.get("attack_result", attack_result)
		target_ac = int(adjusted.get("target_ac", target_ac))
		is_hit = is_crit or (not bool(attack_result.get("is_miss", false)) and int(attack_result.get("total", 0)) >= target_ac)
	# Batch 008: decoys (Mirror Image) can take a hit meant for their holder.
	if is_hit:
		var decoy := resolve_decoy_hit(target_entity, reaction_decisions.get("weapon_visibility", {}).get("observer", attacker), int(weapon_data.get("attack_distance", weapon_data.get("range", 1))) * 5)
		attack_result["decoy"] = decoy
		if bool(decoy.get("diverted", false)):
			is_hit = false
			is_crit = false
			attack_result["is_crit"] = false
			reaction_msg += "[color=cyan]%s[/color] " % str(decoy.get("message", ""))

	var token_replaced := bool(attack_result.get("roll_token_replaced", false))
	var adjustment_cost_paid := false
	var selected_payment_receipt: Dictionary = {}
	if not selected_bonus.is_empty() and str(selected_bonus.get("resolution", "")) != "test_reroll":
		var policy := "pay_on_choice" if override_outcome in ["hit", "miss"] else str(selected_bonus.get("payment_policy", "pay_on_choice"))
		var payment_selection := selected_bonus.duplicate(true)
		payment_selection["payment_policy"] = policy
		var payment_reservation := SpellDamageRolls.begin_selected_payment(attacker, payment_selection)
		if not bool(payment_reservation.get("success", false)):
			return {"hit": false, "attack_roll": int(attack_result.get("total", 0)) - int(selected_bonus.get("bonus_amount", selected_bonus.get("amount", 0))), "target_ac": target_ac, "refused": true, "message": str(payment_reservation.get("message", "Selected attack bonus source could not reserve its payment."))}
		var payment := SpellDamageRolls.finish_selected_payment(attacker, payment_selection, is_hit, str(payment_reservation.get("reservation_id", "")))
		if not bool(payment.get("success", false)):
			return {"hit": false, "attack_roll": int(attack_result.get("total", 0)) - int(selected_bonus.get("bonus_amount", selected_bonus.get("amount", 0))), "target_ac": target_ac, "refused": true, "message": str(payment.get("message", "Selected attack bonus source could not pay."))}
		selected_payment_receipt = payment
		adjustment_cost_paid = str(payment.get("state", "")) == "committed"
	if not is_hit:
		var miss := {
			"hit": false,
			"attack_roll": attack_result["total"],
			"target_ac": target_ac,
			"roll_token_replaced": token_replaced,
			"activity_roll": _attack_activity_roll(attack_result, target_ac, false),
			"activity_damage": {},
			"can_divine_smite": false,
			"divine_smite_eligible": false,
			"decoy": attack_result.get("decoy", {}),
			"message": reaction_msg + "Miss! Attack roll %d vs AC %d" % [attack_result["total"], target_ac]
		}
		if token_replaced:
			miss["roll_token_id"] = str(attack_result.get("roll_token_id", ""))
			miss["roll_token_value"] = int(attack_result.get("roll_token_value", 0))
		if not selected_bonus.is_empty():
			miss["selected_payment"] = selected_payment_receipt.duplicate(true)
			if adjustment_operation in ["attack_total_adjustment", "defending_ac_adjustment"]:
				var adjustment_receipt := SpellDamageRolls.attack_adjustment_receipt(selected_bonus, original_attack_result, original_target_ac, attack_result, target_ac, false, false, adjustment_cost_paid, {"domain": "weapon_attack", "ability": ability, "weapon": weapon_data})
				miss["attack_adjustment_receipt"] = adjustment_receipt
				miss["original_attack_result"] = original_attack_result.duplicate(true)
				miss["original_target_ac"] = original_target_ac
				miss["activity_roll"]["attack_adjustment_receipt"] = adjustment_receipt.duplicate(true)
			elif override_outcome in ["hit", "miss"]:
				miss["attack_outcome_override"] = override_outcome
				miss["attack_outcome_override_source"] = str(selected_bonus.get("source_instance_id", ""))
				miss["attack_outcome_override_feature_id"] = str(selected_bonus.get("feature_id", ""))
				miss["attack_outcome_override_pool_definition_id"] = str(selected_bonus.get("pool_definition_id", ""))
				miss["attack_outcome_override_owner_id"] = attacker.character_id
				miss["attack_outcome_override_domain"] = str(selected_bonus.get("domain", "weapon_attack"))
				miss["attack_outcome_override_stage"] = str(selected_bonus.get("stage", "provisional_outcome"))
				miss["attack_outcome_override_cost_paid"] = true
				miss["activity_roll"]["outcome_override"] = {
					"outcome": override_outcome,
					"source_instance_id": str(selected_bonus.get("source_instance_id", "")),
					"feature_id": str(selected_bonus.get("feature_id", "")),
					"pool_definition_id": str(selected_bonus.get("pool_definition_id", "")),
					"owner_id": attacker.character_id,
					"domain": str(selected_bonus.get("domain", "weapon_attack")),
					"stage": str(selected_bonus.get("stage", "provisional_outcome")),
					"cost_paid": true,
				}
			else:
				if str(selected_bonus.get("resolution", "")) == "test_reroll":
					miss["post_roll_reroll"] = selected_bonus.get("post_roll_reroll", {}).duplicate(true)
				else:
					miss["post_roll_bonus"] = int(selected_bonus.get("bonus_amount", selected_bonus.get("amount", 0)))
					miss["post_roll_bonus_source"] = str(selected_bonus.get("source_instance_id", ""))
					if selected_bonus.get("bonus_roll", {}) is Dictionary:
						miss["post_roll_bonus_die"] = selected_bonus.get("bonus_roll", {}).duplicate(true)
		FighterRules.apply_mastery(attacker, target_entity, weapon_data, miss)
		if sundering_bonus:
			miss["sundering_bonus"] = 5
		_record_attack_history(reaction_decisions, attacker, target_entity)
		return miss

	var hit_stage := {"attacker": attacker, "target_entity": target_entity, "weapon_data": weapon_data, "reaction_decisions": reaction_decisions, "additional_damage": additional_damage, "ability": ability, "attack_result": attack_result, "original_attack_result": original_attack_result, "original_target_ac": original_target_ac, "target_ac": target_ac, "magic_weapon_bonus": magic_weapon_bonus, "stroke_result": stroke_result, "sundering_bonus": sundering_bonus, "irresistible_damage": irresistible_damage, "bardic_bonus": bardic_bonus, "bardic_message": bardic_message, "bardic_die": bardic_die, "brutal_effects": brutal_effects, "selected_bonus": selected_bonus, "override_outcome": override_outcome, "is_crit": is_crit, "is_hit": is_hit, "reaction_msg": reaction_msg, "before_peerless": before_peerless, "adjustment_operation": adjustment_operation, "token_replaced": token_replaced, "adjustment_cost_paid": adjustment_cost_paid, "selected_payment_receipt": selected_payment_receipt}
	hit_stage["next_hit_grant"] = attacker.take_oldest_next_melee_hit_grant(int(GameManager.campaign_elapsed_seconds)) if _is_melee_weapon_attack(weapon_data) else {}
	# S-127: an authored hit-window damage-type choice pauses here, after the
	# final hit and every pre-damage payment, and before any damage is rolled.
	var profile_choice := AttackProfileRules.hit_window_request(attacker, weapon_data, reaction_decisions, hit_stage)
	if not profile_choice.is_empty():
		return profile_choice
	return _settle_weapon_attack_hit(hit_stage)


## Hit stage of a weapon attack: damage, riders and settlement for a final hit.
static func _whole_damage_request(stage: Dictionary, phase: String, choice: Dictionary, candidates: Array = []) -> Dictionary:
	whole_damage_request_serial += 1
	var id := whole_damage_request_serial
	if phase == "offer": stage["whole_damage_root_id"] = id
	whole_damage_requests[id] = {"stage": stage, "phase": phase, "choice": choice, "turn": active_turn_serial, "candidates": candidates}
	var request := {"id": id, "phase": phase, "name": str(choice.get("name", "Damage roll"))}
	if phase == "choose":
		request["totals"] = [int(candidates[0].final_total), int(candidates[1].final_total)]
		request["rolls"] = [candidates[0].dice_terms.duplicate(true), candidates[1].dice_terms.duplicate(true)]
	return {"hit": true, "pending": true, "whole_damage_request": request}

static func whole_damage_roll_label(terms: Array) -> String:
	var labels: Array[String] = []
	for term in terms:
		var values: Array[String] = []
		for index in term.get("results", []).size():
			if index >= term.get("kept", []).size() or bool(term.kept[index]): values.append(str(term.results[index]))
		labels.append("%s: %s" % [str(term.get("label", "die")), ", ".join(values)])
	return "; ".join(labels)

static func _roll_whole_weapon_damage(stage: Dictionary) -> Dictionary:
	var attacker: Character = stage.attacker
	var weapon: Dictionary = stage.weapon_data
	var ability := str(stage.ability)
	var mod := attacker.ability_scores.get_ability_modifier(ability)
	if bool(weapon.get("fixed_damage", false)): mod = 0
	if (weapon.get("light_extra", false) and not FighterRules.has_style(attacker, "two_weapon_fighting")) or weapon.get("cleave_extra", false): mod = mini(0, mod)
	var modifiers := {"STR": mod, "DEX": mod, "CON": mod, "INT": mod, "WIS": mod, "CHA": mod}
	var formula := str(weapon.get("damage", "1d4"))
	var detail := Dice.parse_dice_details(formula, modifiers, attacker)
	detail["final_total"] = int(detail.final_total) + FighterRules.weapon_damage(attacker, weapon, detail)
	if bool(stage.is_crit):
		var critical := Dice.parse_dice_details(_critical_dice_formula(formula), {}, attacker)
		detail["final_total"] += int(critical.final_total) + FighterRules.weapon_damage(attacker, weapon, critical)
		for term in critical.dice_terms:
			term["label"] = "Critical %s" % str(term.get("label", "damage die"))
			detail.dice_terms.append(term)
	return detail

static func resume_whole_damage(request: Dictionary, answer: String) -> Dictionary:
	var id := int(request.get("whole_damage_request", {}).get("id", 0))
	if not whole_damage_requests.has(id): return {"hit": false, "refused": true, "message": "This damage choice was already settled."}
	var record: Dictionary = whole_damage_requests[id]
	whole_damage_requests.erase(id)
	var stage: Dictionary = record.stage
	var attacker: Character = stage.attacker
	if int(record.turn) != active_turn_serial:
		return {"hit": false, "refused": true, "message": "The damage choice belongs to an earlier combat turn."}
	if record.phase == "offer":
		stage["whole_damage_offered"] = true
		var current := FeatRules.weapon_damage_roll_choice(attacker)
		var lock := JSON.stringify(["whole_damage", attacker.get_instance_id(), str(record.choice.id)])
		if answer == "use" and int(record.turn) == active_turn_serial and current.get("id", "") == record.choice.id and not bounded_hit_rider_locks.has(lock):
			bounded_hit_rider_locks[lock] = true
			return _whole_damage_request(stage, "choose", current, [_roll_whole_weapon_damage(stage), _roll_whole_weapon_damage(stage)])
	else:
		var index := 1 if answer == "second" else 0
		stage["whole_damage_detail"] = record.candidates[index]
		stage["whole_damage_candidates"] = record.candidates
		stage["whole_damage_selected"] = index
	return _settle_weapon_attack_hit(stage)

static func cancel_whole_damage(request: Dictionary) -> void:
	whole_damage_requests.erase(int(request.get("whole_damage_request", {}).get("id", 0)))

static func _settle_weapon_attack_hit(stage: Dictionary) -> Dictionary:
	var attacker: Character = stage["attacker"]
	var target_entity = stage["target_entity"]
	var weapon_data: Dictionary = stage["weapon_data"]
	var reaction_decisions: Dictionary = stage["reaction_decisions"]
	var additional_damage: Dictionary = stage["additional_damage"]
	var ability: String = stage["ability"]
	var attack_result: Dictionary = stage["attack_result"]
	var original_attack_result: Dictionary = stage["original_attack_result"]
	var original_target_ac: int = stage["original_target_ac"]
	var target_ac: int = stage["target_ac"]
	var magic_weapon_bonus: int = stage["magic_weapon_bonus"]
	var stroke_result: Dictionary = stage["stroke_result"]
	var sundering_bonus: bool = stage["sundering_bonus"]
	var irresistible_damage: int = stage["irresistible_damage"]
	var bardic_bonus: int = stage["bardic_bonus"]
	var bardic_message: String = stage["bardic_message"]
	var bardic_die: String = stage["bardic_die"]
	var brutal_effects: Array[String] = stage["brutal_effects"]
	var selected_bonus: Dictionary = stage["selected_bonus"]
	var override_outcome: String = stage["override_outcome"]
	var is_crit: bool = stage["is_crit"]
	var is_hit: bool = stage["is_hit"]
	var reaction_msg: String = stage["reaction_msg"]
	var before_peerless: bool = stage["before_peerless"]
	var adjustment_operation: String = stage["adjustment_operation"]
	var token_replaced: bool = stage["token_replaced"]
	var adjustment_cost_paid: bool = stage["adjustment_cost_paid"]
	var selected_payment_receipt: Dictionary = stage["selected_payment_receipt"]
	var whole_choice := FeatRules.weapon_damage_roll_choice(attacker)
	var whole_lock := JSON.stringify(["whole_damage", attacker.get_instance_id(), str(whole_choice.get("id", ""))])
	if bool(reaction_decisions.get("allow_whole_damage_choice", false)) and not stage.has("whole_damage_offered") and not whole_choice.is_empty() and not bounded_hit_rider_locks.has(whole_lock) and str(weapon_data.get("type", "")) == "weapon" and not bool(weapon_data.get("_unarmed_strike", false)) and not weapon_data.has("wild_shape_attack") and _critical_dice_formula(str(weapon_data.get("damage", ""))) != "0":
		return _whole_damage_request(stage, "offer", whole_choice)
	# Capture and consume a matching source-owned grant after the final hit/miss
	# outcome, but before base damage can down the target. The snapshot travels
	# with this synchronous resolution, so a later activation cannot be consumed
	# by an older hit completion.
	var next_hit_grant: Dictionary = stage.get("next_hit_grant", {})

	# Roll damage
	var damage_str: String = weapon_data.get("damage", "1d4")
	var damage_type: String = weapon_data.get("damage_type", "bludgeoning")
	if attacker is Character and WarlockRules.is_pact_weapon(attacker, weapon_data) and not attacker.pact_weapon_damage_type.is_empty() and not bool(weapon_data.get("_true_strike", false)):
		damage_type = attacker.pact_weapon_damage_type
	
	var mod := attacker.ability_scores.get_ability_modifier(ability)
	if bool(weapon_data.get("fixed_damage", false)):
		mod = 0
	if weapon_data.get("light_extra", false) and not FighterRules.has_style(attacker, "two_weapon_fighting"):
		mod = mini(0, mod)
	if weapon_data.get("cleave_extra", false):
		mod = mini(0, mod)
	var modifiers := {"STR": mod, "DEX": mod, "CON": mod, "INT": mod, "WIS": mod, "CHA": mod}
	
	var captured_whole := stage.has("whole_damage_detail")
	var damage_detail: Dictionary = stage["whole_damage_detail"] if captured_whole else Dice.parse_dice_details(damage_str, modifiers, attacker)
	var damage_roll := int(damage_detail.get("final_total", 0)) + (0 if captured_whole else FighterRules.weapon_damage(attacker, weapon_data, damage_detail))
	var additional_damage_packets: Array[Dictionary] = []
	var packet_inputs: Array = []
	if not str(additional_damage.get("formula", "")).is_empty():
		packet_inputs.append(additional_damage)
	for packet in additional_damage.get("packets", []):
		if packet is Dictionary and not str(packet.get("formula", "")).is_empty():
			# Stat-block "plus 1d4 if the attack roll had Advantage" packets.
			if bool(packet.get("requires_advantage", false)) and not bool(attack_result.get("advantage", false)): continue
			packet_inputs.append(packet)
	if not next_hit_grant.is_empty():
		packet_inputs.append({"fixed_amount": int(next_hit_grant.get("amount", 2)), "type": str(next_hit_grant.get("damage_type", "fire")), "label": "Next melee hit"})
	if str(weapon_data.get("type", "")) == "weapon":
		packet_inputs.append_array(holder_weapon_riders(attacker))
	# Marker riders (a curse's extra damage) are hit packets: doubled on a crit, settled last.
	for rider in marker_damage_riders(target_entity, attacker, true):
		packet_inputs.append({"formula": str(rider.dice), "type": str(rider.damage_type), "label": str(rider.label), "marker_condition": str(rider.condition), "requires_prior_damage": bool(rider.get("requires_prior_damage", true))})
	var additional_damage_roll := 0
	for packet_value in packet_inputs:
		var packet: Dictionary = packet_value
		var formula := str(packet.get("formula", ""))
		var detail: Dictionary = {}
		var packet_roll := int(packet.get("fixed_amount", 0))
		if not formula.is_empty():
			detail = Dice.parse_dice_details(formula, {}, attacker)
			packet_roll = int(detail.get("final_total", 0)) + FighterRules.weapon_damage(attacker, weapon_data, detail)
		if attack_result["is_crit"] and not formula.is_empty():
			var critical_detail: Dictionary = Dice.parse_dice_details(formula, {}, attacker)
			packet_roll += int(critical_detail.get("final_total", 0)) + FighterRules.weapon_damage(attacker, weapon_data, critical_detail)
			for critical_term in critical_detail.get("dice_terms", []):
				var labeled_critical_term: Dictionary = critical_term.duplicate(true)
				labeled_critical_term["label"] = "Critical %s" % str(labeled_critical_term.get("label", "damage die"))
				detail["dice_terms"].append(labeled_critical_term)
		additional_damage_roll += packet_roll
		additional_damage_packets.append({"packet": packet, "detail": detail, "roll": packet_roll})
	damage_roll += additional_damage_roll
	if irresistible_damage > 0:
		damage_roll += irresistible_damage
		damage_detail["modifiers"].append({"label": "Boon of Irresistible Offense", "value": irresistible_damage})
	if damage_type in ["bludgeoning", "piercing", "slashing"] and attacker is Character:
		var physical_modifier := attacker.get_modifier("stat", "damage:physical")
		damage_roll += physical_modifier
		if physical_modifier != 0:
			damage_detail["modifiers"].append({"label": "Physical damage", "value": physical_modifier})
	if attacker is Character and ability == "STR" and attacker.has_condition("raging"):
		var rage_bonus := attacker.get_modifier("stat", "damage:rage")
		damage_roll += rage_bonus
		if rage_bonus != 0:
			damage_detail["modifiers"].append({"label": "Rage damage", "value": rage_bonus})
	
	# Crits double damage dice
	if attack_result["is_crit"] and not captured_whole:
		# Roll damage dice a second time
		var critical_detail: Dictionary = Dice.parse_dice_details(_critical_dice_formula(damage_str), {}, attacker)
		damage_roll += int(critical_detail.get("final_total", 0)) + FighterRules.weapon_damage(attacker, weapon_data, critical_detail)
		for critical_term in critical_detail.get("dice_terms", []):
			var labeled_term: Dictionary = critical_term.duplicate(true)
			labeled_term["label"] = "Critical %s" % str(labeled_term.get("label", "damage die"))
			damage_detail["dice_terms"].append(labeled_term)
	if magic_weapon_bonus > 0:
		damage_roll += magic_weapon_bonus
		damage_detail["modifiers"].append({"label": "Magic Weapon", "value": magic_weapon_bonus})
	var item_damage := int(weapon_data.get("_item_weapon_bonus", {}).get("damage", 0))
	if item_damage > 0:
		damage_roll += item_damage
		damage_detail["modifiers"].append({"label": "Weapon bonus", "value": item_damage})
	var corroded := ItemCorrosionRules.weapon_penalty(attacker, str(weapon_data.get("id", "")))
	if corroded > 0:
		damage_roll -= corroded
		damage_detail["modifiers"].append({"label": "Corroded weapon", "value": -corroded})
	# Batch 009: enlarged weapons deal an extra 1d4 (doubled on a crit); reduced ones 1d4 less, never below 1.
	var size_dice := 2 if bool(attack_result.get("is_crit", false)) else 1
	if has_marker(attacker, "weapon_damage_d4_bonus"):
		var size_bonus := 0
		for _d in size_dice: size_bonus += Dice.roll(4, attacker)
		damage_roll += size_bonus
		damage_detail["modifiers"].append({"label": "Enlarged", "value": size_bonus})
	elif has_marker(attacker, "weapon_damage_d4_penalty"):
		var size_penalty := mini(Dice.roll(4, attacker), maxi(0, damage_roll - 1))
		damage_roll -= size_penalty
		damage_detail["modifiers"].append({"label": "Reduced", "value": -size_penalty})
	var brutal_damage := 0
	var brutal_dice := ""
	if not brutal_effects.is_empty():
		brutal_dice = BarbarianRules.brutal_strike_dice(attacker)
		var brutal_detail: Dictionary = Dice.parse_dice_details(brutal_dice, {}, attacker)
		brutal_damage = int(brutal_detail.get("final_total", 0)) + FighterRules.weapon_damage(attacker, weapon_data, brutal_detail)
		if attack_result["is_crit"]:
			var critical_brutal: Dictionary = Dice.parse_dice_details(brutal_dice, {}, attacker)
			brutal_damage += int(critical_brutal.get("final_total", 0)) + FighterRules.weapon_damage(attacker, weapon_data, critical_brutal)
			for term in critical_brutal.get("dice_terms", []):
				var critical_term: Dictionary = term.duplicate(true)
				critical_term["label"] = "Critical Brutal Strike"
				brutal_detail["dice_terms"].append(critical_term)
		damage_roll += brutal_damage
		for term in brutal_detail.get("dice_terms", []):
			var brutal_term: Dictionary = term.duplicate(true)
			brutal_term["label"] = "Brutal Strike"
			damage_detail["dice_terms"].append(brutal_term)

	var weapon_component_damage := maxi(0, damage_roll - additional_damage_roll)
	var rolled_damage := damage_roll
	var target_missing_hp_before_hit := false
	if target_entity is Character:
		target_missing_hp_before_hit = target_entity.current_hp < target_entity.max_hp
	elif target_entity is Dictionary:
		target_missing_hp_before_hit = int(target_entity.get("current_hp", 0)) < int(target_entity.get("max_hp", 0))
	var mitigation: Array[Dictionary] = []
	var deflected := false
	var damage_reduction_receipt := {}
	var deflect_redirect_receipt := {}
	var has_physical_additional := additional_damage_packets.any(func(entry: Dictionary) -> bool: return str(entry["packet"].get("type", "")) in ["bludgeoning", "piercing", "slashing"])
	if target_entity is Character:
		damage_reduction_receipt = apply_damage_reduction_reaction(target_entity, damage_roll, damage_type, reaction_decisions, has_physical_additional)
		if bool(damage_reduction_receipt.get("applied", false)):
			damage_roll = int(damage_reduction_receipt["after"])
			deflected = bool(damage_reduction_receipt.get("reduced_to_zero", false)) and not damage_reduction_receipt.get("redirect_rule", {}).is_empty()
			mitigation.append({"label": str(damage_reduction_receipt.get("name", "Deflect Attacks")), "from": rolled_damage, "to": damage_roll})
			reaction_msg += str(damage_reduction_receipt.get("message", ""))
			if reaction_decisions.has("deflect_redirect") and reaction_decisions["deflect_redirect"] is Dictionary:
				var redir_req: Dictionary = reaction_decisions["deflect_redirect"].duplicate(false)
				redir_req["reduced_to_zero"] = bool(damage_reduction_receipt.get("reduced_to_zero", false))
				redir_req["remaining_damage"] = damage_roll
				redir_req["redirect_rule"] = damage_reduction_receipt.get("redirect_rule", {})
				if not redir_req.has("is_ranged"):
					redir_req["is_ranged"] = not _is_melee_weapon_attack(weapon_data)
				deflect_redirect_receipt = resolve_deflect_redirect(target_entity, redir_req.get("target"), damage_type, redir_req)
				if bool(deflect_redirect_receipt.get("success", false)):
					reaction_msg += str(deflect_redirect_receipt.get("message", "")) + " "
	# Uncanny Dodge Reaction
	if target_entity is Character and target_entity.reaction_available and (target_entity.has_feature("uncanny_dodge") or target_entity.has_feature("rogue_uncanny_dodge")) and _reaction_accepted("uncanny_dodge", reaction_decisions):
		target_entity.reaction_available = false
		damage_roll = int(floor(float(damage_roll) / 2.0))
		mitigation.append({"label": "Uncanny Dodge", "from": rolled_damage, "to": damage_roll})
		reaction_msg += "[color=cyan]%s uses Uncanny Dodge as a reaction to halve the incoming damage![/color]\n" % target_entity.character_name

	var before_resistance := damage_roll
	# Apply attack-level mitigation before settling each damage type. When a
	# reaction reduces the combined hit, the reduction comes off the weapon
	# component first; any remainder reduces the additional component.
	var weapon_component_after_reactions := mini(weapon_component_damage, damage_roll)
	var remaining_additional_after_reactions := maxi(0, damage_roll - weapon_component_after_reactions)
	var bypass_weapon_resistance := ClassProgression.has_epic_boon(attacker, "irresistible_offense") and damage_type in ["bludgeoning", "piercing", "slashing"]
	var weapon_damage_decisions := reaction_decisions.duplicate()
	weapon_damage_decisions["_damage_reduction_reaction_checked"] = true
	weapon_damage_decisions["damage_is_critical"] = bool(attack_result["is_crit"])
	if weapon_data.get("zero_hp_aftermath") is Dictionary:
		weapon_damage_decisions["zero_hp_aftermath"] = weapon_data["zero_hp_aftermath"]
		weapon_damage_decisions["zero_hp_aftermath_carrier"] = AftermathSuccessorRules.carrier_for_weapon(weapon_data)
	var damage_occurrence_id := WardRules.next_damage_occurrence_id()
	weapon_damage_decisions = DamageResponseRules.begin(weapon_damage_decisions, damage_occurrence_id, attacker)
	var weapon_settlement := resolve_damage(target_entity, weapon_component_after_reactions, damage_type, weapon_damage_decisions, bypass_weapon_resistance, false, attacker, damage_occurrence_id)
	var additional_settlements: Array[Dictionary] = []
	var additional_actual_dealt := 0
	var additional_resolved := 0
	var total_ward_absorbed := int(weapon_settlement.get("ward_absorbed", 0))
	if not str(weapon_settlement.get("ward_message", "")).is_empty():
		reaction_msg += "[color=cyan]%s[/color] " % str(weapon_settlement["ward_message"])
	for entry in additional_damage_packets:
		var packet: Dictionary = entry["packet"]
		var component := mini(int(entry["roll"]), remaining_additional_after_reactions)
		remaining_additional_after_reactions -= component
		var settlement: Dictionary = {"resolved": 0, "damage": 0}
		var dealt_damage_so_far := int(weapon_settlement.get("resolved", 0)) + additional_resolved > 0
		if component > 0 and not str(packet.get("type", "")).is_empty() and (dealt_damage_so_far or not bool(packet.get("requires_prior_damage", false))):
			settlement = resolve_damage(target_entity, component, str(packet["type"]), weapon_damage_decisions, false, false, attacker, damage_occurrence_id)
		additional_settlements.append(settlement)
		additional_actual_dealt += int(settlement.get("damage", 0))
		additional_resolved += int(settlement.get("resolved", 0))
		total_ward_absorbed += int(settlement.get("ward_absorbed", 0))
		if not str(settlement.get("ward_message", "")).is_empty():
			reaction_msg += "[color=cyan]%s[/color] " % str(settlement["ward_message"])
	damage_roll = int(weapon_settlement["resolved"]) + additional_resolved
	var actual_dealt := int(weapon_settlement["damage"]) + additional_actual_dealt
	if damage_roll != before_resistance:
		mitigation.append({"label": "Damage Mitigation", "from": before_resistance, "to": damage_roll})

	var crit_prefix := "CRITICAL HIT! " if attack_result["is_crit"] else ""
	damage_detail["rolled_total"] = rolled_damage
	damage_detail["final_total"] = rolled_damage
	damage_detail["resolved_total"] = damage_roll
	damage_detail["applied"] = actual_dealt
	damage_detail["type"] = damage_type
	damage_detail["mitigation"] = mitigation
	for entry in additional_damage_packets:
		var packet: Dictionary = entry["packet"]
		for term in entry["detail"].get("dice_terms", []):
			var labeled_term: Dictionary = term.duplicate(true)
			labeled_term["label"] = str(packet.get("label", "Additional damage")) + " — " + str(labeled_term.get("label", "damage die"))
			damage_detail["dice_terms"].append(labeled_term)
	if not additional_damage_packets.is_empty():
		damage_detail["rolled_total"] = rolled_damage
		damage_detail["resolved_total"] = damage_roll
		damage_detail["applied"] = actual_dealt
	if not str(additional_damage.get("formula", "")).is_empty():
		damage_detail["additional_damage_formula"] = str(additional_damage.get("formula", ""))
		damage_detail["additional_damage_type"] = str(additional_damage.get("type", ""))
	var damage_components: Array[Dictionary] = [{"label": "%s damage" % damage_type.capitalize(), "value": int(weapon_settlement["damage"]), "type": damage_type, "receipt": weapon_settlement.duplicate(true)}]
	for index in additional_settlements.size():
		var settlement: Dictionary = additional_settlements[index]
		var packet: Dictionary = additional_damage_packets[index]["packet"]
		if settlement.has("raw"):
			damage_components.append({"label": str(packet.get("label", "%s damage" % str(packet.get("type", "")).capitalize())), "value": int(settlement["damage"]), "type": str(packet.get("type", "")), "formula": str(packet.get("formula", "")), "receipt": settlement.duplicate(true)})
	var damage_message := "Dealing %d %s damage." % [actual_dealt, damage_type] if additional_damage_packets.is_empty() else "Dealing %d damage." % actual_dealt
	var result := {
		"hit": true,
		"crit": attack_result["is_crit"],
		"stroke_of_luck_used": bool(stroke_result.get("used", false)),
		"roll_token_replaced": token_replaced,
		"damage": actual_dealt,
		"resolved": damage_roll,
		"ward_absorbed": total_ward_absorbed,
		"ward_remaining_hp": int(weapon_settlement.get("ward_remaining_hp", 0)),
		"ward_projected": bool(weapon_settlement.get("ward_projected", false)),
		"damage_type": damage_type,
		"damage_occurrence_id": damage_occurrence_id,
		"deflected": deflected,
		"damage_reduction_reaction": damage_reduction_receipt,
		"deflect_redirect": deflect_redirect_receipt,
		"attack_roll": attack_result["total"],
		"target_ac": target_ac,
		"bardic_bonus": bardic_bonus,
		"bardic_die": bardic_die,
		"activity_roll": _attack_activity_roll(attack_result, target_ac, true),
		"activity_damage": damage_detail,
		"damage_components": damage_components,
		"consumed_next_hit_grant": next_hit_grant.duplicate(true),
		"target_missing_hp_before_hit": target_missing_hp_before_hit,
		"message": reaction_msg + bardic_message + "%sHit! (%d vs AC %d) %s" % [crit_prefix, attack_result["total"], target_ac, damage_message]
	}
	if captured_whole:
		result["whole_damage_rolls"] = stage.whole_damage_candidates
		result["whole_damage_selected"] = stage.whole_damage_selected
	if stage.has("whole_damage_root_id"): result["whole_damage_completion_id"] = stage.whole_damage_root_id
	if not selected_payment_receipt.is_empty(): result["selected_payment"] = selected_payment_receipt.duplicate(true)
	if adjustment_operation in ["attack_total_adjustment", "defending_ac_adjustment"]:
		var adjustment_receipt := SpellDamageRolls.attack_adjustment_receipt(selected_bonus, original_attack_result, original_target_ac, attack_result, target_ac, true, is_crit, adjustment_cost_paid, {"domain": "weapon_attack", "ability": ability, "weapon": weapon_data})
		result["attack_adjustment_receipt"] = adjustment_receipt
		result["original_attack_result"] = original_attack_result.duplicate(true)
		result["original_target_ac"] = original_target_ac
		result["activity_roll"]["attack_adjustment_receipt"] = adjustment_receipt.duplicate(true)
	if token_replaced:
		result["roll_token_id"] = str(attack_result.get("roll_token_id", ""))
		result["roll_token_value"] = int(attack_result.get("roll_token_value", 0))
	if not selected_bonus.is_empty():
		if adjustment_operation in ["attack_total_adjustment", "defending_ac_adjustment"]:
			pass
		elif override_outcome in ["hit", "miss"]:
			result["attack_outcome_override"] = override_outcome
			result["attack_outcome_override_source"] = str(selected_bonus.get("source_instance_id", ""))
			result["attack_outcome_override_feature_id"] = str(selected_bonus.get("feature_id", ""))
			result["attack_outcome_override_pool_definition_id"] = str(selected_bonus.get("pool_definition_id", ""))
			result["attack_outcome_override_owner_id"] = attacker.character_id
			result["attack_outcome_override_domain"] = str(selected_bonus.get("domain", "weapon_attack"))
			result["attack_outcome_override_stage"] = str(selected_bonus.get("stage", "provisional_outcome"))
			result["attack_outcome_override_cost_paid"] = true
			result["activity_roll"]["outcome_override"] = {
				"outcome": override_outcome,
				"source_instance_id": str(selected_bonus.get("source_instance_id", "")),
				"feature_id": str(selected_bonus.get("feature_id", "")),
				"pool_definition_id": str(selected_bonus.get("pool_definition_id", "")),
				"owner_id": attacker.character_id,
				"domain": str(selected_bonus.get("domain", "weapon_attack")),
				"stage": str(selected_bonus.get("stage", "provisional_outcome")),
				"cost_paid": true,
			}
		else:
			if str(selected_bonus.get("resolution", "")) == "test_reroll":
				result["post_roll_reroll"] = selected_bonus.get("post_roll_reroll", {}).duplicate(true)
			else:
				result["post_roll_bonus"] = int(selected_bonus.get("bonus_amount", selected_bonus.get("amount", 0)))
				result["post_roll_bonus_source"] = str(selected_bonus.get("source_instance_id", ""))
				if selected_bonus.get("bonus_roll", {}) is Dictionary:
					result["post_roll_bonus_die"] = selected_bonus.get("bonus_roll", {}).duplicate(true)
	if not additional_damage_packets.is_empty():
		result["message"] += " Includes %s." % ", ".join(additional_damage_packets.map(func(entry: Dictionary) -> String: return "%d %s" % [int(additional_settlements[additional_damage_packets.find(entry)].get("damage", 0)), str(entry["packet"].get("type", "damage"))]))
	if str(weapon_data.get("type", "")) == "weapon":
		weapon_rider_roll_serial += 1
		result["weapon_rider_roll_id"] = weapon_rider_roll_serial
		weapon_rider_rolls[weapon_rider_roll_serial] = {"actor": attacker, "target": target_entity, "result": result, "weapon_id": str(weapon_data.get("id", "")), "weapon": weapon_data.duplicate(true), "critical": is_crit, "target_missing_hp_before_hit": target_missing_hp_before_hit, "parent": str(reaction_decisions.get("parent_action", {}).get("action_id", "opportunity_attack" if bool(weapon_data.get("opportunity_attack", false)) else "weapon_attack")), "causal_parent":reaction_decisions.get("parent_action", {}).duplicate(true), "used": {}}
	FighterRules.apply_mastery(attacker, target_entity, weapon_data, result)
	var weapon_corrosion := ItemCorrosionRules.corrode_on_weapon_hit(attacker, target_entity, weapon_data, actual_dealt)
	if not weapon_corrosion.is_empty():
		result["weapon_corrosion"] = weapon_corrosion
		if bool(weapon_corrosion.get("corroded", false)) and not str(weapon_corrosion.get("message", "")).is_empty():
			result["message"] += " %s" % str(weapon_corrosion["message"])
	if not brutal_effects.is_empty() and target_entity is Dictionary:
		var brutal_result := BarbarianRules.apply_brutal_strike_effects(attacker, target_entity, brutal_effects)
		result["barbarian_brutal_strike"] = brutal_result
		result["damage"] = actual_dealt
		result["damage_components"].append({"label": "Brutal Strike", "value": brutal_damage, "type": damage_type, "formula": BarbarianRules.brutal_strike_dice(attacker)})
		result["message"] += " %s adds %s." % [str(brutal_result.get("message", "Brutal Strike")), brutal_dice]
	if sundering_bonus:
		result["sundering_bonus"] = 5

	# CXM-15: Generic post-hit cast & post-hit rider trigger wiring
	var eligible_post_hit: Array[String] = eligible_post_hit_spells(attacker, target_entity, weapon_data, result)
	var can_smite: bool = "divine_smite" in eligible_post_hit
	result["eligible_post_hit_spells"] = eligible_post_hit
	result["can_divine_smite"] = can_smite
	result["divine_smite_eligible"] = can_smite
	var post_hit_ctx := {
		"hit": true,
		"crit": bool(attack_result["is_crit"]),
		"attacker": attacker,
		"target": target_entity,
		"weapon_data": weapon_data,
		"damage_occurrence_id": damage_occurrence_id,
	}
	if reaction_decisions.has("post_hit_cast") and reaction_decisions["post_hit_cast"] != null:
		var ph_decision = reaction_decisions["post_hit_cast"]
		if ph_decision is Callable:
			ph_decision = ph_decision.call(attacker, target_entity, result)
		if ph_decision is Dictionary and not ph_decision.is_empty():
			var ph_spell: Dictionary = ph_decision["spell"] if ph_decision.get("spell") is Dictionary else DataLoader.get_spell(str(ph_decision.get("spell_id", "")))
			var ph_reactions: Dictionary = ph_decision.get("reactions", reaction_decisions)
			var ph_observers: Array = ph_decision.get("observers", [])
			var ph_res := resolve_post_hit_cast(attacker, target_entity, ph_spell, post_hit_ctx, ph_decision, ph_reactions, ph_observers)
			result["post_hit_cast"] = ph_res
			if str(ph_spell.get("id", "")) == "divine_smite":
				result["divine_smite"] = ph_res
			if bool(ph_res.get("success", false)):
				_merge_post_hit_damage(result, target_entity, ph_res, str(ph_spell.get("name", "Post-Hit Spell")))
	elif can_smite and reaction_decisions.has("divine_smite") and reaction_decisions["divine_smite"] != null:
		var smite_spell: Dictionary = DataLoader.get_spell("divine_smite")
		var smite_decision = reaction_decisions["divine_smite"]
		if smite_decision is Callable:
			smite_decision = smite_decision.call(attacker, target_entity, result)
		if smite_decision is bool and smite_decision:
			var free_cast: bool = attacker.has_free_spell_cast("divine_smite")
			var slot_level: int = 1 if free_cast else get_spell_slot_level(attacker, smite_spell)
			smite_decision = {"free_cast": free_cast, "slot_level": slot_level}
		if smite_decision is Dictionary and not smite_decision.is_empty():
			var smite_reactions: Dictionary = smite_decision.get("reactions", {}) if smite_decision.has("reactions") else reaction_decisions
			var smite_res := resolve_post_hit_cast(attacker, target_entity, smite_spell, post_hit_ctx, smite_decision, smite_reactions)
			result["divine_smite"] = smite_res
			result["post_hit_cast"] = smite_res
			if smite_res.get("success", false):
				_merge_post_hit_damage(result, target_entity, smite_res, str(smite_spell.get("name", "Divine Smite")))
	if reaction_decisions.has("post_hit_rider") and reaction_decisions["post_hit_rider"] != null:
		var rider_decision = reaction_decisions["post_hit_rider"]
		if rider_decision is Callable:
			rider_decision = rider_decision.call(attacker, target_entity, result)
		if rider_decision is Dictionary and not rider_decision.is_empty():
			var rider_spec: Dictionary = rider_decision.get("spec", {})
			var rider_res := resolve_post_hit_rider(attacker, target_entity, rider_spec, post_hit_ctx, rider_decision)
			result["post_hit_rider"] = rider_res
			if bool(rider_res.get("success", false)):
				_merge_post_hit_damage(result, target_entity, rider_res, str(rider_spec.get("name", "Post-Hit Rider")))
	_record_attack_history(reaction_decisions, attacker, target_entity)
	var attack_event := {"type": "attack", "actor_id": SpellEffects.caster_id(attacker), "recipient_id": SpellEffects.caster_id(target_entity) if target_entity is Character else str(target_entity.get("id", "")) if target_entity is Dictionary else "", "action": "attack", "weapon_id": str(weapon_data.get("id", "")), "hit": bool(result.get("hit", false))}
	SpellEffects.publish_event(attacker, attack_event)
	SpellEffects.publish_event(target_entity, attack_event)
	# S-104: a settled hit may open its owner's declared mode-switch window.
	result["mode_switch_windows"] = FeatureModeRules.on_event(attacker, "hit")
	return result


static func _record_attack_history(decisions: Dictionary, attacker, target) -> void:
	var history: Variant = decisions.get("combat_history", null)
	if history is CombatActionHistory:
		history.record_attack(attacker, target)


## Reads any active data-driven `weapon_enhancement` block from the attacker's features
## whose declared condition is active (and, for Sacred Weapon, matches the exact imbued weapon copy).
static func active_weapon_enhancement(attacker: Character, weapon_data: Dictionary = {}) -> Dictionary:
	if attacker == null or attacker.inventory == null:
		return {}
	var weapon_id := str(weapon_data.get("id", ""))
	var attacking_copy := attacker.inventory.attacking_copy_id(weapon_id) if not weapon_id.is_empty() else ""
	for feature in attacker.features:
		if not feature is Dictionary: continue
		for effect in feature.get("effects", []):
			if not effect is Dictionary or not effect.get("weapon_enhancement") is Dictionary: continue
			var cond := str(effect.get("condition", ""))
			if cond.is_empty() or not attacker.has_condition(cond): continue
			if cond == "sacred_weapon":
				if attacker.sacred_weapon_copy_id.is_empty(): continue
				if attacker.inventory.get_instance(attacker.sacred_weapon_copy_id).is_empty(): continue
				if not weapon_data.is_empty() and attacking_copy != attacker.sacred_weapon_copy_id: continue
			elif not attacker.sacred_weapon_copy_id.is_empty() and not weapon_data.is_empty() and attacking_copy != attacker.sacred_weapon_copy_id:
				continue
			var enh: Dictionary = effect["weapon_enhancement"].duplicate(true)
			enh["_feature_name"] = str(feature.get("name", "Weapon Enhancement"))
			enh["_condition"] = cond
			return enh
	return {}


## Bright/dim hex radii shed by an active data-driven weapon enhancement (e.g. Sacred Weapon).
static func active_weapon_enhancement_light_hexes(attacker: Character) -> Dictionary:
	var enh := active_weapon_enhancement(attacker)
	if enh.is_empty() or not enh.get("light") is Dictionary:
		return {}
	if not attacker.sacred_weapon_copy_id.is_empty() and ActorProjectionRules.merged(attacker, attacker.sacred_weapon_copy_id):
		return {}
	var light: Dictionary = enh["light"]
	var bright := int(ceil(float(maxi(0, int(light.get("bright_feet", 0)))) / 5.0))
	var dim := int(ceil(float(maxi(0, int(light.get("dim_feet", 0)))) / 5.0))
	return {"bright": bright, "dim": dim} if dim > 0 else {}

static func weapon_profile_for_hit(attacker: Character, target, receipt: Dictionary) -> Dictionary:
	var roll: Dictionary = weapon_rider_rolls.get(int(receipt.get("weapon_rider_roll_id", 0)), {})
	if roll.is_empty() or roll.actor != attacker or not is_same(roll.target, target) or not is_same(roll.result, receipt) or not bool(receipt.get("hit", false)):
		return {}
	return roll.weapon


static func resume_weapon_attack_bonus(record: Dictionary, selected: Dictionary, stroke: Dictionary = {}) -> Dictionary:
	var context: Dictionary = record.get("context", {}).duplicate(true)
	if context.is_empty():
		return {"hit": false, "refused": true, "message": "The captured weapon attack is no longer available."}
	context["attacker"] = record.get("caster")
	context["target"] = record.get("target")
	context["reaction_decisions"] = record.get("context", {}).get("reaction_decisions", {}).duplicate(false)
	context["selected_bonus"] = selected.duplicate(true)
	if not stroke.is_empty():
		context["attack_result"] = stroke.get("result", context.get("attack_result", {})).duplicate(true)
		context["stroke_result"] = stroke.duplicate(true)
	var settled := _settle_weapon_attack_context(context)
	settled["weapon_attack_bonus_settled"] = true
	return settled


## Convert the final attack comparison into the immutable roll payload contract.
static func _attack_activity_roll(attack_result: Dictionary, target_ac: int, is_hit: bool) -> Dictionary:
	var results: Array = attack_result.get("roll_results", [attack_result.get("natural", 0)]).duplicate()
	var kept: Array = attack_result.get("roll_kept", [true]).duplicate()
	var dice_terms: Array = [{
		"count": results.size(),
		"sides": 20,
		"results": results,
		"kept": kept,
		"label": "d20",
		"subtotal": int(attack_result.get("natural", 0)),
	}]
	for bonus_term in attack_result.get("bonus_dice_terms", []):
		dice_terms.append(bonus_term.duplicate(true))
	var formula_parts: Array[String] = ["2d20kh1" if bool(attack_result.get("advantage", false)) else ("2d20kl1" if bool(attack_result.get("disadvantage", false)) else "1d20")]
	for modifier in attack_result.get("activity_modifiers", []):
		formula_parts.append("%+d" % int(modifier.get("value", 0)))
	for bonus_term in attack_result.get("bonus_dice_terms", []):
		formula_parts.append("+ %dd%d" % [int(bonus_term.get("count", 1)), int(bonus_term.get("sides", 0))])
	var final_total := int(attack_result.get("total", 0))
	var roll_receipt := {
		"formula": " ".join(formula_parts),
		"dice_terms": dice_terms,
		"modifiers": attack_result.get("activity_modifiers", []).duplicate(true),
		"natural_total": int(attack_result.get("natural", 0)),
		"advantage": bool(attack_result.get("advantage", false)),
		"disadvantage": bool(attack_result.get("disadvantage", false)),
		"final_total": final_total,
		"comparison": {
			"kind": "armor_class",
			"target": target_ac,
			"margin": final_total - target_ac,
			"result": "hit" if is_hit else "miss",
		},
	}
	if attack_result.get("post_roll_reroll", {}) is Dictionary and not attack_result.get("post_roll_reroll", {}).is_empty():
		roll_receipt["post_roll_reroll"] = attack_result["post_roll_reroll"].duplicate(true)
	return roll_receipt


## Resolve production monster attack riders after the base attack hits.
## Monster data stays declarative; this boundary owns saves, conditions, and
## persistent target damage so AI and player-triggered fixtures share behavior.
## Stat-block "plus X damage" on a hit: attack.hit_damage is a list of
## {formula, type, label?, requires_advantage?} packets settled with the hit.
static func monster_hit_damage(attack: Dictionary) -> Dictionary:
	var packets: Array = []
	for packet in attack.get("hit_damage", []):
		if packet is Dictionary and not str(packet.get("formula", "")).is_empty():
			var entry: Dictionary = packet.duplicate(true)
			if not entry.has("label"): entry["label"] = "%s damage" % str(entry.get("type", "extra")).capitalize()
			packets.append(entry)
	# Older catalog entries write the same thing as an extra_effects
	# {"type": "bonus_damage", "damage", "damage_type"} rider.
	for effect in attack.get("extra_effects", []):
		if effect is Dictionary and str(effect.get("type", "")) == "bonus_damage" and not str(effect.get("damage", "")).is_empty():
			var damage_type := str(effect.get("damage_type", "none"))
			packets.append({"formula": str(effect.damage), "type": damage_type, "label": "%s damage" % damage_type.capitalize()})
	return {"packets": packets} if not packets.is_empty() else {}


## Pack Tactics as data: a monster with "pack_tactics": true has Advantage when
## another living, non-Incapacitated monster is within 5 feet of the target.
static func monster_pack_tactics(monster: Dictionary, target_pos: Vector2i, monsters: Array) -> bool:
	if not bool(monster.get("pack_tactics", false)): return false
	for ally in monsters:
		if not ally is Dictionary or is_same(ally, monster) or not bool(ally.get("is_alive", false)) or is_incapacitated(ally): continue
		if ally.get("hex_position") is Vector2i and HexUtils.get_distance(ally.hex_position, target_pos) <= 1:
			return true
	return false


static func resolve_monster_attack_effects(monster: Dictionary, target: Character, attack_data: Dictionary, attack_result: Dictionary, reaction_decisions: Dictionary = {}, source_character: Character = null) -> Array[Dictionary]:
	var results: Array[Dictionary] = []
	if monster.is_empty() or target == null or not attack_result.get("hit", false):
		return results
	for effect in attack_data.get("extra_effects", []):
		var effect_type := str(effect.get("type", ""))
		match effect_type:
			"poison_save", "restrain", "paralyze_save":
				var save_ability := str(effect.get("save", "CON"))
				var dc := int(effect.get("dc", 10))
				var save_total := target.saving_throw_to_dc(save_ability, dc, false, false, reaction_decisions)
				if save_total >= dc:
					results.append({"type": effect_type, "success": true, "message": "%s resists %s (%d vs DC %d)." % [target.character_name, effect_type.replace("_", " "), save_total, dc]})
					continue
				var duration := maxi(1, int(effect.get("duration", 1)))
				if effect_type == "poison_save":
					target.add_condition("poisoned", duration)
					var poison_damage := Dice.parse_dice_string(str(effect.get("damage", "1d6")))
					var poison_receipt := resolve_damage(target, poison_damage, "poison", reaction_decisions, false, false, source_character, WardRules.next_damage_occurrence_id())
					var actual_poison := int(poison_receipt["damage"])
					results.append({"type": effect_type, "success": false, "damage": actual_poison, "resolved": int(poison_receipt.get("resolved", 0)), "damage_components": [{"type": "poison", "value": actual_poison, "receipt": poison_receipt}], "message": "%s is poisoned and takes %d poison damage." % [target.character_name, actual_poison]})
				elif effect_type == "restrain":
					target.add_condition("restrained", duration)
					results.append({"type": effect_type, "success": false, "message": "%s is restrained for %d turn(s)." % [target.character_name, duration]})
				else:
					target.add_condition("paralyzed", duration)
					results.append({"type": effect_type, "success": false, "message": "%s is paralyzed for %d turn(s)." % [target.character_name, duration]})
			"corrode_armor":
				target.inventory.copies.sync(target.inventory)
				var worn_copy := str(target.inventory.copies.equipped.get(Inventory.Slot.BODY, ""))
				if not worn_copy.is_empty() and ItemCorrosionRules.eligible_error(target, worn_copy).is_empty():
					var corroded_armor := ItemCorrosionRules.corrode(target, worn_copy)
					results.append({"type": effect_type, "success": true, "message": "%s's armor: %s" % [target.character_name, str(corroded_armor.get("message", ""))]})
					continue
				target.add_modifier("stat", "AC", -1, int(effect.get("duration", 10)))
				results.append({"type": effect_type, "success": true, "message": "%s's armor corrodes (-1 AC)." % target.character_name})
			"knock_prone", "prone":
				# Wolf Bite: a hit knocks a target of max_size (or size_limit) or
				# smaller Prone. An optional save/dc lets the target resist.
				var max_size := str(effect.get("max_size", effect.get("size_limit", "medium"))).to_lower()
				var sizes := PhysicalFactsRules.VALID_SIZES.map(func(s): return str(s).to_lower())
				if target.current_hp <= 0 or sizes.find(PhysicalFactsRules.get_size(target).to_lower()) > sizes.find(max_size) or target.has_condition("prone"):
					continue
				if effect.has("dc"):
					var prone_dc := int(effect.dc)
					var prone_save := target.saving_throw_to_dc(str(effect.get("save", "STR")), prone_dc, false, false, reaction_decisions)
					if prone_save >= prone_dc:
						results.append({"type": effect_type, "success": true, "message": "%s keeps their footing (%d vs DC %d)." % [target.character_name, prone_save, prone_dc]})
						continue
				target.add_condition("prone", 99)
				results.append({"type": effect_type, "success": true, "message": "%s is knocked Prone." % target.character_name})
			"max_hp_source":
				var source_rule: Dictionary = effect.get("rule", {})
				var amount := int(attack_result.get("damage", 0)) if str(source_rule.get("amount", "")) == "damage_dealt" else -1
				var source_id := "%s:%s" % [str(monster.get("id", monster.get("name", "monster"))), str(source_rule.get("id", ""))]
				var change := MaxHpSourceRules.apply(target, source_rule, source_id, amount)
				results.append({"type": effect_type, "success": true, "receipt": change, "message": "%s's Hit Point maximum is now %d." % [target.character_name, target.max_hp]})
			"reduce_max_hp":
				var reduction := int(attack_result.get("damage", 0))
				if str(effect.get("value", "")) != "damage_dealt":
					reduction = int(effect.get("value", reduction))
				if MaxHpSourceRules.is_protected(target):
					results.append({"type": effect_type, "success": true, "value": 0, "message": "%s's Aura of Life prevents its Hit Point maximum from being reduced." % target.character_name})
				else:
					target.max_hp = maxi(1, target.max_hp - maxi(0, reduction))
					target.current_hp = mini(target.current_hp, target.max_hp)
					results.append({"type": effect_type, "success": true, "value": reduction, "message": "%s loses %d maximum hit point(s)." % [target.character_name, reduction]})
	if not target.last_save_note.is_empty():
		for result in results:
			result["message"] += " " + target.last_save_note
	return results


## Extract dice only: critical hits never repeat ability or flat modifiers.
static func _critical_dice_formula(formula: String) -> String:
	var pattern := RegEx.new()
	pattern.compile("[+-]?\\s*[0-9]*[dD][0-9]+")
	var terms: Array[String] = []
	for match_result in pattern.search_all(formula):
		terms.append(match_result.get_string().strip_edges())
	return "+".join(terms) if not terms.is_empty() else "0"


static func _merge_post_hit_damage(result: Dictionary, target_entity, post_hit_res: Dictionary, label: String) -> void:
	var added_dmg: int = int(post_hit_res.get("damage", 0))
	if added_dmg > 0:
		result["damage"] = int(result.get("damage", 0)) + added_dmg
		ClericRules.clear_turning_after_damage(target_entity)
	var detail: Dictionary = result.get("activity_damage", {})
	var ph_detail: Dictionary = post_hit_res.get("activity_damage", {})
	if not ph_detail.is_empty():
		for term in ph_detail.get("dice_terms", []):
			var labeled: Dictionary = term.duplicate(true)
			labeled["label"] = "%s — %s" % [label, str(labeled.get("label", "d8"))]
			detail.get_or_add("dice_terms", []).append(labeled)
		for field in ["rolled_total", "resolved_total", "applied"]:
			detail[field] = int(detail.get(field, 0)) + int(ph_detail.get(field, added_dmg))
		detail["final_total"] = int(detail.get("rolled_total", 0))
		detail.get_or_add("mitigation", []).append_array(ph_detail.get("mitigation", []))
	var dmg_type := str(post_hit_res.get("damage_type", ""))
	if added_dmg > 0 or not dmg_type.is_empty():
		result.get_or_add("damage_components", []).append({
			"label": label,
			"value": added_dmg,
			"type": dmg_type,
			"formula": str(post_hit_res.get("damage_formula", "")),
			"hit_occurrence_id": result.get("damage_occurrence_id", 0),
			"critical": bool(result.get("crit", false)),
		})
	result["message"] = str(result.get("message", "")) + " " + str(post_hit_res.get("message", ""))


## CXM-15: Check whether an attack's weapon profile satisfies a post-hit attack kind.
static func post_hit_attack_qualifies(attacker: Character, weapon_data: Dictionary, attack_kind: String) -> bool:
	match attack_kind:
		"melee_or_unarmed":
			return _is_melee_weapon_attack(weapon_data)
		"weapon":
			if str(weapon_data.get("id", "")) == "unarmed_strike":
				return false
			return str(weapon_data.get("type", "")) == "weapon" or not str(weapon_data.get("damage", "")).is_empty()
		"pact_weapon":
			return attacker != null and WarlockRules.is_pact_weapon(attacker, weapon_data)
	return false


## CXM-15: Return every shared post-hit spell the attacker can cast on this qualifying hit.
static func eligible_post_hit_spells(attacker: Character, target_entity, weapon_data: Dictionary, hit_result: Dictionary) -> Array[String]:
	var ids: Array[String] = []
	if attacker == null or not bool(hit_result.get("hit", false)) or not is_alive_entity(target_entity):
		return ids
	if attacker.untrained_worn_armor() or is_incapacitated(attacker) or attacker.has_condition("raging"):
		return ids
	var candidate_ids: Array[String] = []
	for sid in SpellPermissionRules.spell_ids(attacker):
		if sid not in candidate_ids:
			candidate_ids.append(sid)
	for sid in attacker.known_spells:
		if sid not in candidate_ids:
			candidate_ids.append(sid)
	for spell_id in candidate_ids:
		var spell := DataLoader.get_spell(spell_id)
		if not SharedSpell.uses(spell) or not SharedSpell.is_post_hit_cast(spell) or not SpellSupport.is_available(spell):
			continue
		var rule := SharedSpell.post_hit_rule(spell)
		if not post_hit_attack_qualifies(attacker, weapon_data, str(rule.get("attack", ""))):
			continue
		if not DruidRules.can_cast_spell(attacker, spell):
			continue
		if not attacker.inventory.has_required_spell_component(spell, attacker.class_id):
			continue
		var slot_pool := str(rule.get("slot_pool", "any"))
		var has_payment := attacker.has_free_spell_cast(spell_id)
		if not has_payment:
			if slot_pool == "pact":
				has_payment = SpellSlotRules.available(attacker, maxi(1, int(spell.get("level", 1))), "pact")
			else:
				has_payment = get_spell_slot_level(attacker, spell) > 0
		if has_payment:
			ids.append(spell_id)
	return ids


static func _spend_pact_slot(caster: Character, min_level: int, requested_level: int = -1) -> int:
	if caster == null:
		return 0
	if requested_level >= min_level and SpellSlotRules.remaining(caster, "pact", requested_level) > 0:
		if SpellSlotRules.spend(caster, "pact", requested_level):
			return requested_level
		return 0
	if requested_level > 0 and requested_level < min_level:
		return 0
	for lvl in range(maxi(1, min_level), 10):
		if SpellSlotRules.remaining(caster, "pact", lvl) > 0:
			if SpellSlotRules.spend(caster, "pact", lvl):
				return lvl
	return 0


## CXM-15: Generic data-driven post-hit spell cast (Divine/Searing/Shining Smite,
## Ensnaring Strike, and any renamed SharedSpell with post_hit_cast / after_hit).
static func resolve_post_hit_cast(caster: Character, target_entity, spell_data: Dictionary, hit_context: Dictionary, payment: Dictionary = {}, reaction_decisions: Dictionary = {}, reaction_observers: Array = []) -> Dictionary:
	if caster == null or target_entity == null or spell_data.is_empty():
		return {"success": false, "damage": 0, "refused": true, "message": "Post-hit cast requires a caster, target, and spell."}
	if not SharedSpell.uses(spell_data) or not SharedSpell.is_post_hit_cast(spell_data):
		return {"success": false, "damage": 0, "refused": true, "message": "%s is not a shared post-hit spell." % str(spell_data.get("name", "This spell"))}
	if not SharedSpell.content_error(spell_data).is_empty():
		return {"success": false, "damage": 0, "refused": true, "message": SharedSpell.content_error(spell_data)}
	if not bool(hit_context.get("hit", false)):
		return {"success": false, "damage": 0, "refused": true, "reason": "no_qualifying_hit", "message": "%s requires a qualifying hit." % str(spell_data.get("name", "This spell"))}
	if hit_context.has("attacker") and hit_context["attacker"] != caster:
		return {"success": false, "damage": 0, "refused": true, "reason": "wrong_attacker", "message": "%s can only be cast on your own hit." % str(spell_data.get("name", "This spell"))}
	if hit_context.has("target") and not is_same(hit_context["target"], target_entity):
		return {"success": false, "damage": 0, "refused": true, "reason": "wrong_target", "message": "%s must target the creature you hit." % str(spell_data.get("name", "This spell"))}
	var rule := SharedSpell.post_hit_rule(spell_data)
	var weapon_data: Dictionary = hit_context.get("weapon_data", {}) if hit_context.get("weapon_data") is Dictionary else {}
	if not weapon_data.is_empty() and not post_hit_attack_qualifies(caster, weapon_data, str(rule.get("attack", ""))):
		return {"success": false, "damage": 0, "refused": true, "reason": "non_qualifying_attack", "message": "%s cannot be cast after this attack type." % str(spell_data.get("name", "This spell"))}
	if is_incapacitated(caster) or caster.untrained_worn_armor() or caster.has_condition("raging") or not DruidRules.can_cast_spell(caster, spell_data):
		return {"success": false, "damage": 0, "refused": true, "message": "You cannot cast %s in this state." % str(spell_data.get("name", "this spell"))}
	if not caster.inventory.has_required_spell_component(spell_data, caster.class_id):
		return {"success": false, "damage": 0, "refused": true, "message": "%s's components are unavailable." % str(spell_data.get("name", "This spell"))}

	var spell_id := str(spell_data.get("id", ""))
	var min_level := maxi(1, int(spell_data.get("level", 1)))
	var requested_slot := int(payment.get("slot_level", 0))
	var is_free := bool(payment.get("free_cast", false))
	var already_paid := bool(payment.get("already_paid", false))
	var slot_pool := str(payment.get("slot_pool", rule.get("slot_pool", "any")))
	var bounded_level := maxi(min_level, requested_slot) if requested_slot > 0 else min_level
	var incoming_slot_spent := false

	if already_paid:
		bounded_level = maxi(min_level, requested_slot)
	elif is_free:
		if not caster.spend_free_spell_cast(spell_id):
			return {"success": false, "damage": 0, "refused": true, "reason": "no_free_cast", "message": "No free %s cast remains before a Long Rest." % str(spell_data.get("name", spell_id))}
		bounded_level = min_level
	elif slot_pool == "pact":
		var pact_level := _spend_pact_slot(caster, min_level, requested_slot if requested_slot > 0 else -1)
		if pact_level <= 0:
			return {"success": false, "damage": 0, "refused": true, "reason": "no_pact_slot", "message": "No Pact Magic spell slots remain for %s." % str(spell_data.get("name", spell_id))}
		bounded_level = pact_level
		incoming_slot_spent = true
	else:
		var slot_result := spend_spell_slot(caster, spell_data, requested_slot)
		if not slot_result.get("success", false):
			return {"success": false, "damage": 0, "refused": true, "reason": "no_slot", "message": str(slot_result.get("message", "No spell slots remain."))}
		bounded_level = int(slot_result.get("slot_level", min_level))
		incoming_slot_spent = not bool(slot_result.get("slot_recalled", false))

	var critical := bool(hit_context.get("crit", hit_context.get("critical", false)))
	var cast_spell: Dictionary = spell_data.duplicate(true)
	cast_spell["_after_hit_paid"] = true
	cast_spell["_post_hit_paid"] = true
	cast_spell["_selected_spell_slot_level"] = bounded_level
	cast_spell["_incoming_slot_spent"] = incoming_slot_spent
	if SpellEffects.manages(cast_spell) and not cast_spell.has("_effect_cast"):
		cast_spell["_effect_cast"] = SpellEffects.begin_cast(caster, cast_spell)
		cast_spell["_effect_cast"]["cast_level"] = bounded_level

	var cast_decisions: Dictionary = reaction_decisions.duplicate()
	cast_decisions["post_hit_critical"] = critical
	cast_decisions["damage_is_critical"] = critical
	if not weapon_data.is_empty():
		cast_decisions["weapon_damage_profile"] = weapon_data
	if hit_context.has("damage_occurrence_id"):
		cast_decisions["hit_occurrence_id"] = hit_context["damage_occurrence_id"]

	var res := resolve_spell(caster, target_entity, cast_spell, false, cast_decisions, reaction_observers, bounded_level, 0)
	res["cast_committed"] = true
	res["post_hit_cast"] = true
	res["spell_id"] = spell_id
	res["slot_level"] = bounded_level
	res["free_cast"] = is_free
	res["critical"] = critical
	res["hit_occurrence_id"] = hit_context.get("damage_occurrence_id", 0)
	if not res.has("damage_type"):
		res["damage_type"] = str(spell_data.get("damage_type", ""))
	if not res.has("damage_formula") and spell_data.has("damage"):
		res["damage_formula"] = SharedSpell.post_hit_damage_formula(caster, target_entity, spell_data, bounded_level, critical and bool(rule.get("joins_hit", true)))
	return res


## CXM-15: Generic data-driven post-hit feature rider (Pact-slot-only Eldritch Smite
## and any renamed feature declaring `post_hit_rider`).
static func resolve_post_hit_rider(attacker: Character, target_entity, rider_spec: Dictionary, hit_context: Dictionary = {}, payment: Dictionary = {}) -> Dictionary:
	if attacker == null or target_entity == null or rider_spec.is_empty():
		return {"success": false, "damage": 0, "refused": true, "message": "Post-hit rider is unavailable."}
	var label := str(rider_spec.get("name", "Post-Hit Rider"))
	if not hit_context.is_empty():
		if not bool(hit_context.get("hit", false)):
			return {"success": false, "damage": 0, "refused": true, "reason": "no_qualifying_hit", "message": "%s requires a qualifying hit." % label}
		if hit_context.has("attacker") and hit_context["attacker"] != attacker:
			return {"success": false, "damage": 0, "refused": true, "reason": "wrong_attacker", "message": "%s can only trigger on your own hit." % label}
		if hit_context.has("target") and not is_same(hit_context["target"], target_entity):
			return {"success": false, "damage": 0, "refused": true, "reason": "wrong_target", "message": "%s must target the creature you hit." % label}
		var weapon_data: Dictionary = hit_context.get("weapon_data", {}) if hit_context.get("weapon_data") is Dictionary else {}
		if not weapon_data.is_empty():
			var attack_kind := str(rider_spec.get("attack", ""))
			if not attack_kind.is_empty() and not post_hit_attack_qualifies(attacker, weapon_data, attack_kind):
				return {"success": false, "damage": 0, "refused": true, "reason": "non_qualifying_attack", "message": "%s requires a qualifying %s hit." % [label, attack_kind]}

	var slot_pool := str(payment.get("slot_pool", rider_spec.get("slot_pool", "pact")))
	var requested_slot := int(payment.get("slot_level", -1))
	var spent_slot_level := 0
	if slot_pool == "pact":
		spent_slot_level = _spend_pact_slot(attacker, 1, requested_slot)
		if spent_slot_level <= 0:
			return {"success": false, "damage": 0, "refused": true, "reason": "no_pact_slot", "message": "No Pact Magic spell slots remain for %s." % label}
	else:
		var slot_res := spend_spell_slot(attacker, {"level": 1}, maxi(0, requested_slot))
		if not bool(slot_res.get("success", false)):
			return {"success": false, "damage": 0, "refused": true, "reason": "no_slot", "message": "No spell slots remain for %s." % label}
		spent_slot_level = int(slot_res.get("slot_level", 1))

	var base_dice := int(rider_spec.get("base_dice", 1))
	var per_level := int(rider_spec.get("dice_per_slot_level", 1))
	var die_sides := int(rider_spec.get("die_sides", 8))
	var dice_count := maxi(1, base_dice + per_level * spent_slot_level)
	var critical := bool(hit_context.get("crit", hit_context.get("critical", false)))
	if critical and bool(rider_spec.get("joins_hit", true)):
		dice_count *= 2
	var formula := "%dd%d" % [dice_count, die_sides]
	var damage_type := str(rider_spec.get("damage_type", "force"))
	var damage_detail := Dice.parse_dice_details(formula, {}, attacker)
	var rolled_damage := int(damage_detail.get("final_total", 0))
	var settlement := resolve_damage(target_entity, rolled_damage, damage_type, {"damage_is_critical": critical}, false, false, attacker)
	var actual := int(settlement.get("damage", 0))
	var resolved := int(settlement.get("resolved", 0))
	damage_detail["rolled_total"] = rolled_damage
	damage_detail["applied"] = actual
	damage_detail["resolved_total"] = resolved
	damage_detail["type"] = damage_type
	damage_detail["mitigation"] = [{"label": "%s mitigation" % label, "from": rolled_damage, "to": resolved}] if resolved != rolled_damage else []

	var condition := str(rider_spec.get("condition", ""))
	var condition_applied := false
	if not condition.is_empty():
		var size := str(target_entity.get("size", "medium")).to_lower() if target_entity is Dictionary else (str(DataLoader.get_race(target_entity.race_id).get("size", "medium")).to_lower() if target_entity is Character else "medium")
		var max_size := str(rider_spec.get("max_target_size", "huge")).to_lower()
		var size_order := ["tiny", "small", "medium", "large", "huge", "gargantuan"]
		var target_idx := size_order.find(size)
		if target_idx < 0:
			target_idx = 5 if size == "g" else 2
		var max_idx := size_order.find(max_size)
		if max_idx < 0:
			max_idx = 4
		if target_idx <= max_idx:
			if target_entity is Character:
				target_entity.add_condition(condition, 99)
				condition_applied = true
			elif target_entity is Dictionary and condition not in target_entity.get("condition_immunities", []):
				var conds: Dictionary = target_entity.get("conditions", {})
				conds[condition] = 99
				target_entity["conditions"] = conds
				condition_applied = true

	var target_name: String = target_entity.character_name if target_entity is Character else str(target_entity.get("name", "Target"))
	var cond_msg := " and knocks it Prone" if (condition == "prone" and condition_applied) else (" and applies %s" % condition if condition_applied else "")
	return {
		"success": true,
		"post_hit_rider": true,
		"name": label,
		"damage": actual,
		"activity_damage": damage_detail,
		"damage_formula": formula,
		"damage_type": damage_type,
		"slot_level": spent_slot_level,
		"slot_pool": slot_pool,
		"critical": critical,
		"hit_occurrence_id": hit_context.get("damage_occurrence_id", 0),
		"knocked_prone": condition == "prone" and condition_applied,
		"condition_applied": condition_applied,
		"message": "%s deals %d %s damage to %s%s using a level %d %s slot." % [label, actual, damage_type, target_name, cond_msg, spent_slot_level, "Pact" if slot_pool == "pact" else "spell"],
	}


## Apply Divine Smite after a confirmed melee hit; backed by the shared post_hit_cast contract (CXM-15).
static func resolve_divine_smite(caster: Character, target_entity, slot_level: int = 0, free_cast: bool = false, critical: bool = false, reaction_decisions: Dictionary = {}, reaction_observers: Array = []) -> Dictionary:
	if caster == null or target_entity == null:
		return {"success": false, "damage": 0, "message": "Divine Smite is unavailable."}
	var spell_data := DataLoader.get_spell("divine_smite")
	if spell_data.is_empty():
		return {"success": false, "damage": 0, "message": "Divine Smite has no spell record."}
	if "divine_smite" not in caster.known_spells and not caster.has_free_spell_cast("divine_smite"):
		return {"success": false, "damage": 0, "message": "Divine Smite is unavailable."}
	var hit_ctx := {
		"hit": true,
		"crit": critical,
		"attacker": caster,
		"target": target_entity,
	}
	var weapon_profile: Variant = reaction_decisions.get("weapon_damage_profile", {})
	if weapon_profile is Dictionary and not weapon_profile.is_empty():
		hit_ctx["weapon_data"] = weapon_profile
	var payment := {"free_cast": free_cast, "slot_level": slot_level}
	return resolve_post_hit_cast(caster, target_entity, spell_data, hit_ctx, payment, reaction_decisions, reaction_observers)


## Eldritch Smite: expend a Pact Magic slot on a pact weapon hit for (1 + slot_level)d8 force damage and knock prone.
static func resolve_eldritch_smite(attacker: Character, target_entity, slot_level: int = -1, hit_context: Dictionary = {}) -> Dictionary:
	return WarlockRules.resolve_eldritch_smite(attacker, target_entity, slot_level, hit_context)


## Hurl Through Hell: transport target through the Lower Planes on hit.
static func resolve_hurl_through_hell(attacker: Character, target_entity) -> Dictionary:
	return WarlockRules.resolve_hurl_through_hell(attacker, target_entity)


## Validate the entity selected for a spell before spending a slot or action.
## Self and ally-only spells must not silently resolve against an invalid target.
static func validate_spell_target(caster: Character, target_entity, spell_data: Dictionary, distance_feet: int = -1, decisions: Dictionary = {}) -> Dictionary:
	if caster == null or spell_data.is_empty():
		return {"success": false, "message": "Spell needs a valid caster and spell record."}
	var containment_error := ContainmentRules.target_error(caster, target_entity, spell_data)
	if not containment_error.is_empty(): return {"success": false, "message": containment_error}
	# Batch 065: a reaction spell already paid by ReactionTriggers.confirm is its boundary.
	# Review 065: the flag is runtime-only; a catalog record that declares it never counts as paid.
	var trigger_paid := bool(spell_data.get("_reaction_trigger_paid", false)) and not DataLoader.get_spell(str(spell_data.get("id", ""))).has("_reaction_trigger_paid")
	if str(spell_data.get("casting_time", "action")) == "reaction" and not trigger_paid:
		return {"success": false, "message": "%s resolves only through its reaction boundary." % spell_data.get("name", "This spell")}
	# Batch 008 / CXM-15: a post_hit_cast / after_hit spell is cast only from a qualifying hit boundary.
	var catalog_spell := DataLoader.get_spell(str(spell_data.get("id", "")))
	var post_hit_paid := (bool(spell_data.get("_after_hit_paid", false)) and not catalog_spell.has("_after_hit_paid")) or (bool(spell_data.get("_post_hit_paid", false)) and not catalog_spell.has("_post_hit_paid"))
	if SharedSpell.is_post_hit_cast(spell_data) and not post_hit_paid:
		return {"success": false, "message": "%s is cast right after you hit a creature." % spell_data.get("name", "This spell")}
	var recovery_spell_id := str(spell_data.get("id", ""))
	if target_entity is Character and target_entity.is_dead() and recovery_spell_id not in ["revivify", "gentle_repose"]:
		return {"success": false, "message": "A dead party member requires revival magic before ordinary creature spells can affect it."}
	if recovery_spell_id in ["revivify", "gentle_repose"]:
		var recovery_error := CorpseRules.target_error(target_entity if target_entity is Character else null, recovery_spell_id, int(GameManager.campaign_elapsed_seconds))
		if not recovery_error.is_empty(): return {"success": false, "message": recovery_error}
	var target_type := str(spell_data.get("target", "single"))
	var required_creature_types: Array = spell_data.get("target_creature_types", [])
	if not required_creature_types.is_empty():
		var target_creature_type := ""
		if target_entity is Character:
			target_creature_type = target_entity.get_creature_type()
		elif target_entity is Dictionary:
			target_creature_type = str(target_entity.get("creature_type", ""))
		if target_creature_type not in required_creature_types:
			return {"success": false, "message": "%s can only target %s." % [spell_data.get("name", "This spell"), ", ".join(required_creature_types)]}
	var required_sizes: Array = spell_data.get("target_sizes", [])
	if not required_sizes.is_empty():
		var target_size := str(target_entity.get("size", "")).to_lower() if target_entity is Dictionary else str(DataLoader.get_race(target_entity.race_id).get("size", "medium")).to_lower() if target_entity is Character else ""
		var allowed_sizes: Array[String] = []
		for size in required_sizes:
			allowed_sizes.append(str(size).to_lower())
		if target_size not in allowed_sizes:
			return {"success": false, "message": "%s needs a %s target." % [spell_data.get("name", "This spell"), " or ".join(allowed_sizes)]}
	var excluded_creature_types: Array = spell_data.get("target_creature_type_exclusions", [])
	if not excluded_creature_types.is_empty():
		var excluded_target_type := ""
		if target_entity is Character:
			excluded_target_type = target_entity.get_creature_type()
		elif target_entity is Dictionary:
			excluded_target_type = str(target_entity.get("creature_type", ""))
		if excluded_target_type in excluded_creature_types:
			return {"success": false, "message": "%s has no effect on %s." % [spell_data.get("name", "This spell"), excluded_target_type + "s"]}
	var visibility: Dictionary = decisions.get("spell_visibility", {})
	var grid: HexGrid = visibility.get("grid")
	if grid != null and target_type in ["single", "single_ally", "multi"]:
		var observer: Variant = visibility.get("observer", caster)
		var here: Vector2i = visibility.get("caster_position", Vector2i.ZERO)
		var there: Vector2i = visibility.get("target_position", Vector2i.ZERO)
		var effect_origin: Vector2i = visibility.get("effect_origin", here)
		if not Targeting.has_line_of_effect(effect_origin, there, grid) or not CombatPerception.can_locate_target(observer, target_entity, here, there, grid):
			return {"success": false, "message": "The target's location is unknown or obstructed."}
		if bool(spell_data.get("requires_target_sight", false)) and not CombatPerception.can_see_target(observer, target_entity, here, there, grid):
			return {"success": false, "message": "%s requires a target you can see." % spell_data.get("name", "This spell")}
		if bool(spell_data.get("requires_target_see_or_hear", false)) and not CombatPerception.can_see_target(observer, target_entity, here, there, grid) and not CombatPerception.can_hear_target(observer, target_entity, here, there, grid):
			return {"success": false, "message": "%s needs a target you can see or hear." % spell_data.get("name", "This spell")}
	elif target_type in ["single", "single_ally", "multi"] and not spell_target_is_visible_to(caster, target_entity, spell_data, distance_feet):
		return {"success": false, "message": "%s requires a target you can see." % spell_data.get("name", "This spell")}
	var spell_id := str(spell_data.get("id", ""))
	var target_is_caster := is_same_character(target_entity, caster)
	var attacks_or_damages: bool = SpellCastReactions._spell_has_attack(spell_data) or SpellCastReactions._spell_has_damage_payload(spell_data) or not spell_data.get("damage_components", []).is_empty()
	if not target_is_caster and attacks_or_damages and is_charmed_by(caster, target_entity):
		return {"success": false, "charmed_blocked": true, "message": "%s cannot attack or damage their charmer." % caster.character_name}
	var damage_prevention_bypass := SharedSpell.allows_damage_prevention_bypass(spell_data)
	if ((has_condition(target_entity, "resilient_sphere") and not target_is_caster and not bool(spell_data.get("bypasses_resilient_sphere", false))) or (has_condition(caster, "resilient_sphere") and not target_is_caster)) and not damage_prevention_bypass:
		return {"success": false, "message": "Resilient Sphere blocks the spell's effect across its barrier."}
	var required_weapon_kinds: Array = spell_data.get("required_weapon_kinds", [])
	if not required_weapon_kinds.is_empty() and FighterRules.weapon_kind(DataLoader.get_item(caster.inventory.get_weapon())) not in required_weapon_kinds:
		return {"success": false, "message": "%s needs a %s equipped in your weapon hand." % [spell_data.get("name", "This spell"), " or ".join(required_weapon_kinds.map(func(k): return str(DataLoader.get_item(str(k)).get("name", k))))]}
	match target_type:
		"self":
			if not target_entity is Character or target_entity != caster:
				return {"success": false, "message": "%s can only target its caster." % spell_data.get("name", "This spell")}
		"single_ally":
			if not target_entity is Character:
				return {"success": false, "message": "%s needs a living ally target." % spell_data.get("name", "This spell")}
	return {"success": true}


## Resolve casting a spell.
## Supports single-target, healing, and saving-throw based spells.
static func resolve_spell(caster: Character, target_entity, spell_data: Dictionary, deduct_slot: bool = false, reaction_decisions: Dictionary = {}, reaction_observers: Array = [], slot_level_override: int = 0, distance_feet: int = -1, owned_cast_context: SpellCastContext = null) -> Dictionary:
	return SpellResolver.resolve(caster, target_entity, spell_data, deduct_slot, reaction_decisions, reaction_observers, slot_level_override, distance_feet, owned_cast_context)


static func _slot_key_for_spell(caster: Character, spell_level: int, spell_data: Dictionary = {}) -> String:
	var available_keys: Array[int] = []
	var pool_id := str(spell_data.get("_spell_slot_pool_id", SpellSlotRules.default_pool_id(caster)))
	for row in SpellSlotRules.pool_rows(caster):
		if str(row.pool_id) == pool_id and int(row.level) >= spell_level and int(row.remaining) > 0:
			available_keys.append(int(row.level))
	available_keys.sort()
	if not available_keys.is_empty():
		return str(available_keys[0])
	return str(spell_level)


static func _resolve_magic_missile(caster: Character, target_entity, spell_data: Dictionary, reaction_decisions: Dictionary = {}, slot_level: int = 0) -> Dictionary:
	return SpellProjectileResolver._resolve_magic_missile(caster, target_entity, spell_data, reaction_decisions, slot_level)


static func magic_missile_dart_count(spell_data: Dictionary, slot_level: int = 0) -> int:
	return SpellProjectileResolver.magic_missile_dart_count(spell_data, slot_level)


static func _resolve_scorching_ray(caster: Character, target_entity, spell_data: Dictionary, reaction_decisions: Dictionary, slot_level: int = 0, distance_feet: int = -1) -> Dictionary:
	return SpellProjectileResolver._resolve_scorching_ray(caster, target_entity, spell_data, reaction_decisions, slot_level, distance_feet)


static func _roll_attack_damage_packets(caster: Character, choices: Array, critical_hits: Array) -> Array[Dictionary]:
	var packets: Array[Dictionary] = []
	for index in mini(choices.size(), critical_hits.size()):
		var choice: Variant = choices[index]
		if not choice is Dictionary:
			continue
		var formula := str(choice.get("formula", ""))
		if formula.is_empty():
			continue
		packets.append({"details": _roll_spell_damage(caster, formula, 2 if bool(critical_hits[index]) else 1, {}), "type": str(choice.get("type", "acid")), "label": str(choice.get("label", "Additional attack damage")), "formula": formula})
	return packets


static func scorching_ray_count(caster: Character, spell_data: Dictionary, slot_level: int = 0) -> int:
	return SpellProjectileResolver.scorching_ray_count(caster, spell_data, slot_level)


static func spell_damage_bonus(caster: Character, spell_data: Dictionary) -> int:
	if spell_data.has("_spell_damage_bonus_override"):
		return int(spell_data["_spell_damage_bonus_override"])
	if caster == null or bool(spell_data.get("_wish_duplicate", false)) or int(spell_data.get("level", -1)) != 0:
		return 0
	var class_data := DataLoader.get_character_class(caster.class_id)
	if str(spell_data.get("id", "")) not in class_data.get("spell_list_ids", []):
		return 0
	var bonus := 0
	for effect in ClassProgression.selected_feature_effects_of_type(caster, "spell_damage_bonus"):
		if int(effect.get("spell_level", -1)) != 0 or str(effect.get("spell_list", "")) != caster.class_id:
			continue
		if effect.has("spell_ids") and str(spell_data.get("id", "")) not in effect["spell_ids"]:
			continue
		bonus += maxi(0, caster.ability_scores.get_ability_modifier(str(effect.get("ability", "WIS"))))
	return bonus


static func spell_range_bonus_feet(caster: Character, spell_data: Dictionary) -> int:
	if caster == null or int(spell_data.get("level", -1)) != 0:
		return 0
	var class_data := DataLoader.get_character_class(caster.class_id)
	if str(spell_data.get("id", "")) not in class_data.get("spell_list_ids", []):
		return 0
	var bonus := 0
	for effect in ClassProgression.selected_feature_effects_of_type(caster, "spell_range_bonus"):
		if int(effect.get("spell_level", -1)) != 0 or str(effect.get("spell_list", "")) != caster.class_id or (not str(effect.get("requires_feature", "")).is_empty() and not caster.has_feature(str(effect.get("requires_feature", "")))):
			continue
		if effect.has("spell_ids") and str(spell_data.get("id", "")) not in effect["spell_ids"]:
			continue
		if int(spell_data.get("range", 0)) * 5 < int(effect.get("minimum_range_feet", 0)):
			continue
		var range_table: Dictionary = effect.get("bonus_feet_by_level", {})
		for key in range_table:
			if int(key) <= caster.level:
				bonus = maxi(bonus, int(range_table[key]))
		if effect.has("bonus_feet_per_level"):
			bonus = maxi(bonus, int(effect.get("bonus_feet_per_level", 0)) * caster.level)
	return bonus


static func resolve_weapon_damage_riders(attacker: Character, target: Dictionary, damage_type_choices: Dictionary = {}, weapon_data: Dictionary = {}, critical_hit: bool = false, qualifying_hit: bool = true, attack_receipt: Dictionary = {}) -> Array[Dictionary]:
	var applied: Array[Dictionary] = []
	if not qualifying_hit or attacker == null or target.is_empty() or not target.get("is_alive", true):
		return applied
	var roll: Dictionary = weapon_rider_rolls.get(int(attack_receipt.get("weapon_rider_roll_id", 0)), {})
	if not roll.is_empty() and (roll.actor != attacker or not is_same(roll.target, target) or not is_same(roll.result, attack_receipt) or str(roll.weapon_id) != str(weapon_data.get("id", ""))):
		roll = {}
	# A supplied receipt must belong to this actual settled hit in the current turn.
	if not attack_receipt.is_empty() and (roll.is_empty() or not bool(attack_receipt.get("hit", false))):
		return applied
	if not roll.is_empty():
		if bool(roll.get("riders_settled", false)):
			return applied
		# Completion belongs to the hit even if no option currently qualifies.
		# Later activation or replenishment cannot reopen that old hit.
		roll["riders_settled"] = true
		weapon_data = roll.weapon
		critical_hit = bool(roll.critical)
	var target_was_missing_hp := int(target.get("current_hp", 0)) < int(target.get("max_hp", 0))
	if not roll.is_empty() and roll.has("target_missing_hp_before_hit"):
		target_was_missing_hp = bool(roll.get("target_missing_hp_before_hit", false))
	elif attack_receipt.has("target_missing_hp_before_hit"):
		target_was_missing_hp = bool(attack_receipt.get("target_missing_hp_before_hit", false))
	for effect in ClassProgression.selected_feature_effects_of_type(attacker, "weapon_damage_rider"):
		if str(effect.get("trigger", "")) != "weapon_attack_hit":
			continue
		if bool(effect.get("requires_target_missing_hp", false)) and not target_was_missing_hp:
			continue
		if bool(effect.get("melee_only", false)) and int(weapon_data.get("range", 1)) > 1:
			continue
		if bool(effect.get("own_turn_only", false)) and active_turn_actor_id != attacker.get_instance_id():
			continue
		if bool(effect.get("first_round_only", false)) and active_combat_round != 1:
			continue
		if effect.get("requires_attacker_conditions", []).any(func(c): return not attacker.has_condition(str(c))):
			continue
		if effect.has("attack_ability") and str(weapon_data.get("ability", "STR")) != str(effect["attack_ability"]):
			continue
		if bool(effect.get("optional", false)) and not damage_type_choices.has(str(effect.get("id", ""))):
			continue
		var use_limit := str(effect.get("use_limit", ""))
		var lock_key := ""
		var owner_turn_lock := false
		var use_cost := 1
		var grant: Dictionary = {}
		var payment_waived := false
		var replacement_payment_source := ""
		var replacement_payment_quantity := 0
		var replacement_payment_receipt: Dictionary = {}
		if not use_limit.is_empty():
			if str(weapon_data.get("type", "")) != "weapon":
				continue
			var target_id := _weapon_rider_target_id(target)
			var source_id := str(effect.get("source_instance_id", ""))
			var option_id := str(effect.get("id", ""))
			if source_id.is_empty() or option_id.is_empty() or (use_limit == "once_per_target_per_combat_turn" and target_id.is_empty()):
				continue
			var pool_definition_id := str(effect.get("resource_pool_definition_id", ""))
			var pool := ResourcePoolRules.availability(attacker, source_id)
			if pool_definition_id.is_empty() or str(ResourcePoolRules._owned_pool(attacker, source_id).get("definition_id", "")) != pool_definition_id:
				continue
			grant = _weapon_rider_active_grant(attacker, source_id)
			if effect.has("payment_waiver") and not roll.is_empty() and not grant.is_empty() and str(effect.payment_waiver.parent) == str(roll.parent):
				use_cost = 0
				payment_waived = true
			if effect.has("payment_replacement"):
				var replacement: Dictionary = effect.payment_replacement
				replacement_payment_quantity = int(replacement.get("quantity", 0))
				for candidate_source in ResourcePoolRules.source_instance_ids(attacker, str(replacement.get("pool_id", ""))):
					if str(candidate_source) == source_id:
						continue
					var candidate := ResourcePoolRules.availability(attacker, candidate_source)
					var candidate_pool := ResourcePoolRules._owned_pool(attacker, candidate_source)
					if bool(candidate.get("available", false)) and int(candidate.get("current", 0)) >= replacement_payment_quantity and str(candidate_pool.get("definition_id", "")) == str(replacement.get("pool_id", "")):
						replacement_payment_source = candidate_source
						break
				if replacement_payment_source.is_empty():
					continue
				use_cost = 0
			if use_cost > 0 and not pool.get("available", false):
				continue
			if use_limit == "once_per_owner_turn_interval":
				if attacker.character_id.is_empty():
					continue
				owner_turn_lock = true
				lock_key = _bounded_owner_turn_rider_lock_key(source_id, option_id)
				var owner_locks: Dictionary = bounded_owner_turn_rider_locks.get(attacker.character_id, {})
				if owner_locks.has(lock_key):
					continue
			elif use_limit == "once_per_round":
				if active_combat_round < 1:
					continue
				lock_key = JSON.stringify([attacker.get_instance_id(), source_id, option_id, active_combat_round])
				if bounded_round_rider_locks.has(lock_key):
					continue
			elif use_limit == "once_per_roll":
				lock_key = JSON.stringify([source_id, option_id])
				if roll.is_empty() or roll.used.has(lock_key):
					continue
			elif use_limit == "once_per_active_instance":
				if grant.is_empty() or option_id in grant.get("used_rider_options", []) or grant.get("used_rider_options", []).size() >= 100:
					continue
			else:
				lock_key = _bounded_hit_rider_lock_key(attacker.character_id, source_id, option_id, active_turn_serial, target_id if use_limit == "once_per_target_per_combat_turn" else "")
				if bounded_hit_rider_locks.has(lock_key):
					continue
		var marker := "%s_%s_used_this_turn" % [str(effect.get("id", "weapon_damage_rider")), attacker.class_id]
		var once_per_turn: bool = bool(effect.get("once_per_turn", effect.get("uses_per", "") == "turn"))
		var turn_token := maxi(1, active_turn_serial)
		if use_limit.is_empty() and once_per_turn and int(attacker.feature_uses.get(marker, 0)) == turn_token:
			continue
		var dice_table: Dictionary = effect.get("dice_by_level", {})
		var eligible_levels: Array[int] = []
		for level_key in dice_table:
			if int(level_key) <= attacker.level:
				eligible_levels.append(int(level_key))
		eligible_levels.sort()
		if eligible_levels.is_empty():
			continue
		var formula := str(dice_table[str(eligible_levels[-1])])
		if critical_hit and "d" in formula:
			var parts := formula.split("d", false, 1)
			formula = "%dd%s" % [int(parts[0]) * 2, parts[1]]
		var options: Array = effect.get("damage_type_options", [])
		var default_type := str(effect.get("damage_type", "radiant"))
		if default_type == "weapon":
			default_type = str(attack_receipt.get("damage_type", weapon_data.get("damage_type", "bludgeoning")))
			if default_type.is_empty() or default_type == "weapon":
				default_type = "bludgeoning"
		var damage_type := str(damage_type_choices.get(str(effect.get("id", "")), default_type))
		if not options.is_empty() and damage_type not in options:
			continue
		if not use_limit.is_empty():
			if not replacement_payment_source.is_empty():
				replacement_payment_receipt = ResourcePoolRules.spend(attacker, replacement_payment_source, replacement_payment_quantity)
				if not replacement_payment_receipt.get("success", false):
					continue
			elif use_cost > 0:
				var spend := ResourcePoolRules.spend(attacker, str(effect.get("source_instance_id", "")), use_cost)
				if not spend.get("success", false):
					continue
			if owner_turn_lock:
				var owner_locks: Dictionary = bounded_owner_turn_rider_locks.get(attacker.character_id, {})
				owner_locks[lock_key] = true
				bounded_owner_turn_rider_locks[attacker.character_id] = owner_locks
			elif use_limit == "once_per_round":
				bounded_round_rider_locks[lock_key] = true
			elif use_limit == "once_per_roll":
				roll.used[lock_key] = true
			elif use_limit == "once_per_active_instance":
				if not grant.has("used_rider_options"): grant["used_rider_options"] = []
				grant.used_rider_options.append(str(effect.id))
			else:
				bounded_hit_rider_locks[lock_key] = true
		var rider_detail := Dice.parse_dice_details(formula, {}, attacker)
		var rolled := int(rider_detail.final_total) + FighterRules.weapon_damage(attacker, weapon_data, rider_detail)
		var actual := int(resolve_damage(target, rolled, damage_type, {}, false, false, attacker)["damage"])
		if once_per_turn:
			attacker.feature_uses[marker] = turn_token
		applied.append({"damage": actual, "damage_type": damage_type, "formula": formula, "name": str(effect.get("name", str(effect.get("id", "Damage rider")).capitalize())), "feature_id": str(effect.get("feature_id", "cleric_blessed_strikes")), "source_instance_id": str(effect.get("source_instance_id", "")), "option_id": str(effect.get("id", "")), "use_limit": use_limit, "payment_waived": payment_waived, "pool_cost": use_cost if not use_limit.is_empty() else 0, "payment_source_instance_id": replacement_payment_source, "replacement_payment": replacement_payment_receipt.duplicate(true), "grant_instance_id": str(grant.get("grant_instance_id", "")), "roll_id": int(attack_receipt.get("weapon_rider_roll_id", 0))})
	return applied


static func _weapon_rider_active_grant(actor: Character, source_id: String) -> Dictionary:
	for modifier in actor.modifiers:
		if str(modifier.get("owner_id", "")) == actor.character_id and str(modifier.get("source_instance_id", "")) == source_id and not str(modifier.get("grant_instance_id", "")).is_empty() and int(modifier.get("expires_at_seconds", 0)) > int(GameManager.campaign_elapsed_seconds):
			return modifier
	return {}


static func _weapon_rider_target_id(target: Dictionary) -> String:
	return str(target.get("character_id", target.get("id", ""))).strip_edges()


static func _is_melee_weapon_attack(weapon_data: Dictionary) -> bool:
	if str(weapon_data.get("type", "")) != "weapon":
		return false
	var properties: Array = weapon_data.get("properties", [])
	return "ranged" not in properties and "ammunition" not in properties


static func _bounded_hit_rider_lock_key(owner_id: String, source_id: String, option_id: String, turn_serial: int, target_id: String) -> String:
	return JSON.stringify([owner_id, source_id, option_id, turn_serial, target_id])


static func _bounded_owner_turn_rider_lock_key(source_id: String, option_id: String) -> String:
	return JSON.stringify([source_id, option_id])


static func resolve_spell_cast_riders(caster: Character, spell_data: Dictionary, action_cost: String, damage_dealt: int = 0, recipient = null) -> Array[Dictionary]:
	var applied: Array[Dictionary] = []
	if caster == null:
		return applied
	var class_data := DataLoader.get_character_class(caster.class_id)
	if int(spell_data.get("level", -1)) != 0 or str(spell_data.get("id", "")) not in class_data.get("spell_list_ids", []):
		return applied
	for effect in ClassProgression.selected_feature_effects_of_type(caster, "spell_cast_temporary_hp"):
		if int(effect.get("spell_level", -1)) != 0 or str(effect.get("spell_list", "")) != caster.class_id or not caster.has_feature(str(effect.get("requires_feature", ""))):
			continue
		if bool(effect.get("requires_damage", false)) and (damage_dealt <= 0 or recipient == null):
			continue
		if not bool(effect.get("requires_damage", false)) and action_cost != str(effect.get("action_cost", "magic_action")):
			continue
		var beneficiary = recipient if recipient != null else caster
		var amount := maxi(0, caster.ability_scores.get_ability_modifier(str(effect.get("ability", "WIS"))) * int(effect.get("multiplier", 1)))
		if beneficiary is Character:
			beneficiary.temp_hp = maxi(beneficiary.temp_hp, amount)
		elif beneficiary is Dictionary:
			beneficiary["temp_hp"] = maxi(int(beneficiary.get("temp_hp", 0)), amount)
		applied.append({"granted": amount})
	return applied


static func _resolve_words_power_spell(caster: Character, target_entity, spell_data: Dictionary, reaction_decisions: Dictionary = {}) -> Dictionary:
	return SpellHealingResolver._resolve_words_power_spell(caster, target_entity, spell_data, reaction_decisions)


static func can_receive_power_word_heal(target: Character) -> bool:
	return target != null and not target.is_dead()


static func stand_after_power_word_heal(target) -> bool:
	if not has_condition(target, "prone") or is_incapacitated(target):
		return false
	if target is Character and target.reaction_available:
		target.remove_condition("prone")
		target.reaction_available = false
		return true
	if target is Dictionary and bool(target.get("reaction_available", true)):
		target.get("conditions", {}).erase("prone")
		target["reaction_available"] = false
		return true
	return false


static func spend_spell_slot(caster: Character, spell_data: Dictionary, requested_slot_level: int = 0) -> Dictionary:
	var spell_level: int = int(spell_data.get("level", 0))
	if spell_level <= 0:
		return {"success": true, "slot_level": 0}
	if caster.class_id == "warlock" and spell_level > 5:
		return {"success": false, "message": "Warlock spells above level 5 require Mystic Arcanum."}
	var pool_id := str(spell_data.get("_spell_slot_pool_id", SpellSlotRules.default_pool_id(caster)))
	var slot_key := _slot_key_for_spell(caster, spell_level, spell_data)
	if requested_slot_level > 0:
		slot_key = str(requested_slot_level)
		if requested_slot_level < spell_level or SpellSlotRules.remaining(caster, pool_id, requested_slot_level) <= 0:
			return {"success": false, "message": "No level %d spell slot is available for this cast." % requested_slot_level}
	var current_slots := SpellSlotRules.remaining(caster, pool_id, int(slot_key))
	if current_slots <= 0:
		return {"success": false, "message": "No level %d spell slots remaining!" % spell_level}
	if ClassProgression.has_epic_boon(caster, "spell_recall") and int(slot_key) <= 4 and Dice.roll(4) == int(slot_key):
		return {"success": true, "slot_level": int(slot_key), "slot_pool_id":pool_id, "slot_recalled": true}
	var created_slot := pool_id == "ordinary" and int(caster.created_spell_slots.get(slot_key, 0)) > 0
	if not SpellSlotRules.spend(caster, pool_id, int(slot_key)):
		return {"success": false, "message": "No level %d spell slots remaining!" % spell_level}
	return {"success": true, "slot_level": int(slot_key), "slot_pool_id":pool_id, "created_slot":created_slot}


static func get_spell_slot_level(caster: Character, spell_data: Dictionary) -> int:
	var spell_level := int(spell_data.get("level", 0))
	if spell_level <= 0:
		return 0
	return int(_slot_key_for_spell(caster, spell_level, spell_data))


## Resolve the base damage formula after cantrip upgrades and generic slot scaling.
## Spells use `scaling` for character-level thresholds and
## `upcast.damage_per_level` for each slot level above `upcast.starting_level`.
static func spell_damage_formula(caster: Character, spell_data: Dictionary, slot_level: int = 0) -> String:
	return SpellDamageRolls.spell_damage_formula(caster, spell_data, slot_level)


static func spell_delayed_damage_for_resolution(caster: Character, spell_data: Dictionary, resolution: Dictionary) -> Dictionary:
	return SpellDamageRolls.spell_delayed_damage_for_resolution(caster, spell_data, resolution)


static func spell_requires_saving_throw(spell_data: Dictionary) -> bool:
	if not str(spell_data.get("save", "")).strip_edges().is_empty():
		return true
	for step in spell_data.get("steps", []):
		if step is Dictionary and (step.get("type", "") == "save" or not str(step.get("save", "")).strip_edges().is_empty()):
			return true
	return false


static func _spell_effect_save_dc(target, spell_id: String, fallback: int) -> int:
	for record in SpellEffects.records(target).values():
		if str(record.get("spell_id", "")) == spell_id:
			return int(record.get("save_dc", fallback))
	return fallback


static func _spell_directly_damages_target(spell_data: Dictionary) -> bool:
	if str(spell_data.get("attack_type", "none")) != "none":
		return true
	if SpellProjectileResolver.is_projectile(spell_data):
		return true
	return spell_data.has("damage") and not str(spell_data.get("damage_type", "")).is_empty()


static func _spell_is_area_effect(spell_data: Dictionary) -> bool:
	if str(spell_data.get("target", "")) in ["area", "cone", "emanation"]:
		return true
	return int(spell_data.get("area_radius", 0)) > 0 or int(spell_data.get("area_radius_feet", 0)) > 0 or int(spell_data.get("cone_size", 0)) > 0 or int(spell_data.get("emanation_radius_feet", 0)) > 0 or int(spell_data.get("emanation_radius_hexes", 0)) > 0


## Apply slot scaling declared for healing effects before CombatState dispatches them.
static func spell_effects_for_slot_level(spell_data: Dictionary, slot_level: int) -> Array:
	return SpellDamageRolls.spell_effects_for_slot_level(spell_data, slot_level)


static func _roll_spell_damage(caster: Character, formula: String, repetitions: int, decisions: Dictionary) -> Dictionary:
	return SpellDamageRolls._roll_spell_damage(caster, formula, repetitions, decisions)


static func _roll_sorcerous_burst_damage(caster: Character, formula: String, explode_on: int, ability: String) -> Dictionary:
	return SpellDamageRolls._roll_sorcerous_burst_damage(caster, formula, explode_on, ability)


static func _resolve_sorcerous_burst_explosions(caster: Character, details: Dictionary) -> Dictionary:
	return SpellDamageRolls._resolve_sorcerous_burst_explosions(caster, details)


static func _can_empower(caster: Character, decisions: Dictionary) -> bool:
	return SpellDamageRolls._can_empower(caster, decisions)


static func _apply_empowered_spell(caster: Character, details: Dictionary, decisions: Dictionary) -> Dictionary:
	return SpellDamageRolls._apply_empowered_spell(caster, details, decisions)
static func _finish_spell_damage(caster: Character, target, details: Dictionary, bonus: int, scale: float, damage_type: String, decisions: Dictionary, result: Dictionary, condition_duration: int = 1, additional_damage_packets: Array[Dictionary] = []) -> Dictionary:
	return SpellDamageRolls._finish_spell_damage(caster, target, details, bonus, scale, damage_type, decisions, result, condition_duration, additional_damage_packets)


static func finish_pending_spell_damage(caster: Character, target, result: Dictionary, decisions: Dictionary) -> Dictionary:
	if not result.has("damage_request"):
		return result
	# The caller supplies only the owner's answer; every other fact comes from the
	# registered request, so a copied/stale payload can not redirect or replace it.
	var answer := {}
	if decisions.has("metamagic:empowered_dice"):
		answer["metamagic:empowered_dice"] = decisions["metamagic:empowered_dice"]
	if decisions.has("zero_hp_source"):
		answer["zero_hp_source"] = decisions["zero_hp_source"]
	var settlement := SpellDamageRolls.settle_pending_request(caster, target, result, answer)
	if not settlement.get("valid", false):
		if bool(settlement.get("no_op", false)):
			return result
		var err_msg: String = str(settlement.get("error", "Request validation failed."))
		push_warning("[CombatAction] finish_pending_spell_damage refused: %s" % err_msg)
		return {"success": false, "refused": true, "error": err_msg, "message": err_msg}

	for key in ["empowered_sp_spent", "empowered_remaining_dice"]:
		if answer.has(key):
			decisions[key] = answer[key]
	var record: Dictionary = settlement["record"]
	var working_result: Dictionary = settlement["result"]
	result.erase("damage_request")
	result.erase("ordered_continuation")

	var ordered_cont = record.get("ordered_continuation")
	if ordered_cont is Dictionary:
		if working_result.has("damage_request"):
			SpellDamageRolls.attach_continuation(str(working_result.damage_request.request_id), ordered_cont, ordered_cont.get("cast"))
			return working_result
		return SharedSpell.resume_pending_steps(record["caster"], record["target"], working_result, record["decisions"], ordered_cont)
	var projectile_cast: SpellResolutionContext = record.get("projectile_cast")
	if projectile_cast != null:
		if working_result.has("damage_request"):
			SpellDamageRolls.attach_projectile_cast(working_result, projectile_cast)
		else:
			working_result["cast_settlement"] = CastInterruptionRules.settle_cast_outcome(projectile_cast, CastInterruptionRules.result_outcome(projectile_cast.spell, working_result))
	return working_result


static func finish_pending_concentration_choice(caster: Character, target, result: Dictionary, answer: Dictionary) -> Dictionary:
	if not result.has("concentration_request"):
		return result
	var settlement := SpellDamageRolls.settle_pending_concentration_request(caster, target, result, answer)
	if not settlement.get("valid", false):
		if bool(settlement.get("no_op", false)):
			return result
		var err_msg: String = str(settlement.get("error", "Request validation failed."))
		push_warning("[CombatAction] finish_pending_concentration_choice refused: %s" % err_msg)
		return {"success": false, "refused": true, "error": err_msg, "message": err_msg}

	var record: Dictionary = settlement["record"]
	var ordered_cont = record.get("ordered_continuation")
	result.erase("concentration_request")
	result.erase("ordered_continuation")

	if bool(settlement.get("has_next_request", false)):
		var next_req_id: String = settlement["next_request_id"]
		result["concentration_request"] = {
			"request_id": next_req_id,
			"target": record["target"],
			"dc": settlement["next_dc"],
			"roll": settlement["next_roll"],
			"feature": settlement["next_feature"],
			"save_test": settlement["save_test"]
		}
		if ordered_cont is Dictionary:
			result["ordered_continuation"] = ordered_cont
		return result

	if ordered_cont is Dictionary:
		return SharedStepExecutor.resume_spell_steps_occurrence(record["caster"], record["target"], result, record["decisions"], ordered_cont, settlement)
	return result



static func _reaction_accepted(reaction_id: String, decisions: Dictionary) -> bool:
	# Existing direct resolver callers retain the deterministic automatic policy.
	# CombatState supplies an explicit decision map for owner-facing prompts.
	return bool(decisions.get(reaction_id, true))


static func evaluate_physical_eligibility(target, filter: Dictionary) -> Dictionary:
	return PhysicalFactsRules.evaluate_physical_eligibility(target, filter)


static func is_space_available(grid: HexGrid, position: Vector2i, size: String = "medium", plane: String = PhysicalFactsRules.DEFAULT_PLANE, context: Dictionary = {}) -> Dictionary:
	return PhysicalFactsRules.is_space_available(grid, position, size, plane, context)


static func calculate_movement_step_cost(actor, mode: String, terrain_type: String = "normal", surface: String = "ground", context: Dictionary = {}) -> Dictionary:
	return PhysicalFactsRules.calculate_movement_step_cost(actor, mode, terrain_type, surface, context)


static func attempt_movement_step(actor, mode: String, from_pos: Vector2i, to_pos: Vector2i, current_budget_feet: int, grid: HexGrid, surface: String = "ground", terrain_type: String = "normal", context: Dictionary = {}) -> Dictionary:
	return PhysicalFactsRules.attempt_movement_step(actor, mode, from_pos, to_pos, current_budget_feet, grid, surface, terrain_type, context)

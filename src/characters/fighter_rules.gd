## SRD 5.2.1 Fighter training and progression. Character owns saved choices;
## combat owns positions, prompts and the turn budget.
class_name FighterRules
extends RefCounted

const STYLES := ["defense", "archery", "great_weapon_fighting", "two_weapon_fighting"]
const ASI_LEVELS := [4, 6, 8, 12, 14, 16]
## Mastery properties an item's `mastery` field may name. The weapon's own
## data picks one (CXM-23); nothing here is keyed by weapon ID.
const MASTERY_PROPERTIES := ["cleave", "graze", "nick", "push", "sap", "slow", "topple", "vex"]

## Automatic Fighter training skills; with the G2 picker they are the
## preselected class picks (SRD 5.2.1 Core Fighter Traits: choose 2).
const DEFAULT_SKILLS := ["Athletics", "Perception"]

static func mastery_capacity(level: int) -> int:
	return 6 if level >= 16 else (5 if level >= 10 else (4 if level >= 4 else 3))

static func saved_training_error(dto: Dictionary) -> String:
	if dto.get("class_id", "") != "fighter" or not dto.has("fighter_training"):
		return ""
	var training: Variant = dto["fighter_training"]
	if not training is Dictionary:
		return "Fighter training is not an object"
	if training.is_empty():
		return ""
	var level := int(dto.get("level", 1))
	for field in ["styles", "masteries", "skills"]:
		if not training.get(field, []) is Array:
			return "Fighter %s is not an array" % field
		var seen := []
		for value in training.get(field, []):
			if not value is String or value in seen:
				return "Fighter %s contains invalid or duplicate choices" % field
			seen.append(value)
			if field == "styles" and value not in STYLES:
				return "Unknown Fighter fighting style"
			if field == "masteries" and value not in available_weapons():
				return "Unknown Fighter mastery weapon"
			if field == "skills" and value not in DataLoader.get_character_class("fighter").get("skill_choices", {}).get("from", []):
				return "Unknown Fighter skill"
	var subclass_id := str(dto.get("subclass_id", "champion" if level >= 3 else ""))
	if training.get("styles", []).size() > (2 if level >= 7 and subclass_id == "champion" else 1) or training.get("masteries", []).size() > mastery_capacity(level) or training.get("skills", []).size() != 2:
		return "Fighter training exceeds level capacity"
	for field in ["asi_spent", "mastery_swaps"]:
		var value: Variant = training.get(field, 0)
		if not (value is int or value is float) or float(value) != float(int(value)) or int(value) < 0:
			return "Invalid Fighter training count"
	var earned := 0
	for threshold in ASI_LEVELS:
		if level >= threshold:
			earned += 1
	# New saves validate exact base/subclass entitlements in ClassProgression.
	# Only older aggregate-only saves depend on the original Fighter level table.
	if (not dto.has("feature_choices") and int(training.get("asi_spent", 0)) > earned) or int(training.get("mastery_swaps", 0)) > 3:
		return "Fighter training count exceeds entitlement"
	if training.get("boon", "") not in ["", "combat_prowess", "irresistible_offense"] or (not str(training.get("boon", "")).is_empty() and level < 19):
		return "Invalid Fighter Epic Boon"
	if training.has("boon_ability") and (not training["boon_ability"] is String or training["boon_ability"] not in AbilityScores.ABILITIES or str(training.get("boon", "")).is_empty()):
		return "Invalid Fighter Epic Boon ability"
	for field in ["creation", "style_swap", "auto_indomitable", "auto_inspiration", "auto_peerless", "inspiration_any_die"]:
		if training.has(field) and not training[field] is bool:
			return "Invalid Fighter preference"
	if training.get("tactical_master", "weapon") not in ["weapon", "push", "sap", "slow"]:
		return "Invalid Tactical Master choice"
	# PR C: recorded class picks are the training skills (the same two SRD slots).
	var choices: Variant = dto.get("creation_choices", {})
	if choices is Dictionary and choices.has("skills"):
		var picks: Variant = choices["skills"]
		if not picks is Array or picks.size() != 2 or training.get("skills", []).size() != 2 or picks.any(func(skill): return skill not in training.get("skills", [])):
			return "Fighter class skill picks disagree with Fighter training"
	return ""

static func initialize_training(c: Character) -> void:
	if c.class_id != "fighter":
		return
	if c.fighter_training.is_empty():
		c.fighter_training = {"styles": ["defense"], "masteries": ["longsword", "greatsword", "longbow"], "asi_spent": 0, "boon": "", "style_swap": true, "mastery_swaps": 3, "auto_indomitable": true, "auto_inspiration": false, "auto_peerless": true, "creation": true, "skills": DEFAULT_SKILLS.duplicate()}
	for field in ["asi_spent", "mastery_swaps"]:
		c.fighter_training[field] = int(c.fighter_training.get(field, 0))

## Load-time check for the weapon fields mastery and property routes read.
## Returns "" when the definition is usable.
static func weapon_definition_error(weapon: Dictionary) -> String:
	if weapon.has("mastery") and str(weapon.get("mastery", "")) not in MASTERY_PROPERTIES:
		return "unknown weapon mastery '%s'" % str(weapon.get("mastery", ""))
	if weapon.has("weapon_kind") and (not weapon["weapon_kind"] is String or str(weapon["weapon_kind"]).strip_edges().is_empty()):
		return "weapon_kind must be a nonempty string"
	if weapon.has("weapon_type") and str(weapon.get("weapon_type", "")) not in ["simple", "martial"]:
		return "weapon_type must be simple or martial"
	var properties: Variant = weapon.get("properties", [])
	if not properties is Array:
		return "weapon properties must be an array"
	if "reach" in properties and "ranged" not in properties and int(weapon.get("range", 1)) < 2:
		return "a Reach weapon needs range 2 or more"
	return ""

## The weapon kind a mastery choice trains: an authored `weapon_kind`
## (a renamed or variant copy) or the item's own ID.
static func weapon_kind(weapon: Dictionary) -> String:
	var kind := str(weapon.get("weapon_kind", ""))
	return kind if not kind.is_empty() else str(weapon.get("id", ""))

## The weapon's own mastery property: its authored field, else the loaded
## definition of its kind (covers partial attack dicts and variant copies).
static func weapon_mastery_property(weapon: Dictionary) -> String:
	if weapon.has("mastery"):
		return str(weapon["mastery"])
	return str(DataLoader.get_item(weapon_kind(weapon)).get("mastery", ""))

static func choose_skills(c: Character, first: String, second: String) -> bool:
	var legal: Array = DataLoader.get_character_class("fighter").get("skill_choices", {}).get("from", [])
	if c.class_id != "fighter" or not c.fighter_training.get("creation", false) or first == second or first not in legal or second not in legal:
		return false
	if FeatRules.owns_skill(c, first) or FeatRules.owns_skill(c, second):
		return false # G4: a feat instance (Skilled) already owns that skill.
	var racial: Array = DataLoader.get_race(c.race_id).get("proficiencies", []) + DataLoader.get_background(c.background_id).get("skills", [])
	if c.creation_choices.has("skills") and (first in racial or second in racial):
		return false # PR C: a recorded class pick may not duplicate a species (CXM-04: or background) skill.
	for old in c.fighter_training.get("skills", []):
		if old not in racial and not FeatRules.owns_skill(c, str(old)):
			c.skill_proficiencies.erase(str(old))
	for skill in [first, second]:
		if skill not in c.skill_proficiencies:
			c.skill_proficiencies.append(skill)
	c.fighter_training["skills"] = [first, second]
	if c.creation_choices.has("skills"):
		c.creation_choices["skills"] = [first, second] # PR C: class picks follow the swap.
	return true

static func has_style(c: Character, style: String) -> bool:
	if c == null:
		return false
	if c.class_id == "fighter" and style in c.fighter_training.get("styles", []):
		return true
	for feat_id in FeatRules.owned(c):
		if str(DataLoader.get_feat(feat_id).get("fighting_style", "")) == style:
			return true
	for effect in ClassProgression.selected_feature_effects_of_type(c, "fighting_style"):
		if str(effect.get("style", "")) == style:
			return true
	return false

static func choose_style(c: Character, style: String, replace_index: int = -1) -> bool:
	if c.class_id != "fighter" or style not in STYLES:
		return false
	var styles: Array = c.fighter_training.get("styles", []).duplicate()
	if style in styles or has_style(c, style):
		return false
	if replace_index >= 0:
		if replace_index >= styles.size() or not c.fighter_training.get("style_swap", false):
			return false
		styles[replace_index] = style
		c.fighter_training["style_swap"] = false
	elif styles.size() < 1 + c.extra_fighting_styles():
		styles.append(style)
	else:
		return false
	c.fighter_training["styles"] = styles
	return true

static func available_weapons() -> Array[String]:
	# Every loaded weapon kind with a mastery property; variant copies
	# (an authored weapon_kind pointing elsewhere) train through their kind.
	var ids: Array[String] = []
	for item in DataLoader.items.values():
		if item is Dictionary and str(item.get("type", "")) == "weapon" and str(item.get("mastery", "")) in MASTERY_PROPERTIES and weapon_kind(item) == str(item.get("id", "")):
			ids.append(str(item.get("id", "")))
	ids.sort()
	return ids

## Weapon kinds this character may train: proficient ones (SRD: "kinds of
## weapons with which you have proficiency"), and melee only where the
## granting effect says so (Barbarian).
static func eligible_mastery_weapons(c: Character) -> Array[String]:
	var melee_only := bool(c.get_feature_effect("weapon_mastery").get("melee_only", false))
	var result: Array[String] = []
	for id in available_weapons():
		var definition := DataLoader.get_item(id)
		if melee_only and ("ranged" in definition.get("properties", []) or "ammunition" in definition.get("properties", [])):
			continue
		if c.is_proficient_with_weapon(definition):
			result.append(id)
	return result

static func weapon_mastery_capacity(c: Character) -> int:
	return c.get_weapon_mastery_capacity()

static func choose_mastery(c: Character, weapon_id: String, replace_index: int = -1) -> bool:
	if not c.has_feature_effect("weapon_mastery") or weapon_id not in eligible_mastery_weapons(c):
		return false
	var choices: Array = c.weapon_masteries.duplicate()
	if weapon_id in choices:
		return false
	if replace_index >= 0:
		var long_rest_swaps := int(c.feature_uses.get("weapon_mastery_swaps", 0))
		# A long-rest allowance takes precedence over the legacy Fighter creation
		# counter. Character.long_rest() mirrors its single allowance into the
		# legacy field, so it must not accidentally expose old creation charges.
		var creation_swaps := int(c.fighter_training.get("mastery_swaps", 0)) if c.class_id == "fighter" and c.fighter_training.get("creation", false) and not c.feature_uses.has("weapon_mastery_swaps") else 0
		if replace_index >= choices.size() or maxi(creation_swaps, long_rest_swaps) <= 0:
			return false
		choices[replace_index] = weapon_id
		if creation_swaps > 0:
			c.fighter_training["mastery_swaps"] = creation_swaps - 1
		else:
			c.feature_uses["weapon_mastery_swaps"] = long_rest_swaps - 1
			if c.class_id == "fighter":
				c.fighter_training["mastery_swaps"] = long_rest_swaps - 1
	elif choices.size() < weapon_mastery_capacity(c):
		choices.append(weapon_id)
	else:
		return false
	c.weapon_masteries.assign(choices)
	if c.class_id == "fighter":
		c.fighter_training["masteries"] = choices.duplicate()
	return true

static func pending_asi(c: Character) -> int:
	return ClassProgression.pending_improvements(c).size() if c.class_id == "fighter" else 0

static func improve_scores(c: Character, first: String, second: String) -> bool:
	return c.class_id == "fighter" and ClassProgression.improve_scores(c, first, second)

static func choose_boon(c: Character, ability: String) -> bool:
	return c.class_id == "fighter" and ClassProgression.choose_epic_boon(c, "fighter_epic_boon", "combat_prowess", ability)

static func _increase_score(c: Character, ability: String, amount: int) -> void:
	ClassProgression.increase_score(c, ability, amount)

static func mastery(c: Character, weapon: Dictionary) -> String:
	var id := weapon_kind(weapon)
	var trained: Array = c.weapon_masteries
	# Keep compatibility with the Fighter's pre-existing saved training field,
	# which is still written by its training UI and older integrations.
	if c.class_id == "fighter":
		trained = c.fighter_training.get("masteries", c.weapon_masteries)
	var own := weapon_mastery_property(weapon)
	if not c.has_feature_effect("weapon_mastery") or id not in trained or own.is_empty():
		return ""
	var selected := str(c.fighter_training.get("tactical_master", "weapon"))
	if c.has_feature("fighter_tactical_master") and selected in ["push", "sap", "slow"]:
		return selected
	return own

static func tactical_mind(c: Character, total: int, dc: int, defer_payment: bool = false) -> Dictionary:
	if total >= dc or not c.has_feature("fighter_tactical_mind") or int(c.feature_uses.get("fighter_second_wind", 0)) <= 0:
		return {"total": total, "bonus": 0, "spent": false}
	var roll_details: Dictionary = Dice.roll_single_details(10, c)
	var bonus := int(roll_details.get("total", 0))
	var spent := not defer_payment and total + bonus >= dc and c.use_feature("fighter_second_wind")
	return {"total": total + bonus, "bonus": bonus, "roll_details": roll_details, "spent": spent}

static func refund_tactical_mind(c: Character, settled_payment: bool = true) -> bool:
	if not settled_payment or c == null or not c.has_feature("fighter_tactical_mind"):
		return false
	var second_wind := c.get_feature("fighter_second_wind")
	var cap := int(second_wind.get("max_uses", 4)) if not second_wind.is_empty() else 4
	var current := int(c.feature_uses.get("fighter_second_wind", 0))
	if current >= cap:
		return false
	c.feature_uses["fighter_second_wind"] = current + 1
	return true

static func start_turn(c: Character) -> int:
	c.feature_uses.erase("fighter_action_surge_used")
	c.feature_uses.erase("fighter_peerless_used")
	c.feature_uses.erase("epic_boon_combat_prowess_used")
	c.feature_uses.erase("fighter_light_used")
	c.feature_uses.erase("fighter_cleave_used")
	# A miss on the previous turn remains valid until this turn ends.
	c.fighter_studied_previous = c.fighter_studied_targets.duplicate()
	if c.has_feature_effect("heroic_inspiration_each_turn"):
		c.heroic_inspiration = true
	# Bloodied (at or below half HP, above 0): regain base + ability modifier at turn start.
	for effect in c.get_feature_effects("bloodied_turn_regain"):
		if c.current_hp > 0 and c.current_hp <= c.max_hp / 2:
			return c.heal(maxi(0, int(effect.get("base", 0)) + c.ability_scores.get_ability_modifier(str(effect.get("ability", "CON")))))
	return 0

static func end_turn(c: Character) -> void:
	for id in c.fighter_studied_previous:
		c.fighter_studied_targets.erase(id)
	c.fighter_studied_previous.clear()

static func target_key(target: Variant) -> String:
	return str(target.get_instance_id()) if target is Character else str(target.get("id", ""))

static func attack_advantage(c: Character, target: Variant) -> bool:
	var key := target_key(target)
	var advantage := key in c.fighter_studied_targets
	c.fighter_studied_targets.erase(key)
	c.fighter_studied_previous.erase(key)
	return advantage

static func record_miss(c: Character, target: Variant) -> void:
	if c.has_feature("fighter_studied_attacks"):
		var key := target_key(target)
		if key not in c.fighter_studied_targets:
			c.fighter_studied_targets.append(key)

static func peerless_aim(c: Character, hit: bool) -> bool:
	if not hit and ClassProgression.has_epic_boon(c, "combat_prowess") and (c.class_id != "fighter" or c.fighter_training.get("auto_peerless", true)) and not c.feature_uses.get("epic_boon_combat_prowess_used", c.feature_uses.get("fighter_peerless_used", false)):
		c.feature_uses["epic_boon_combat_prowess_used"] = true
		c.feature_uses["fighter_peerless_used"] = true
		return true
	return hit


## A visible preselected policy lets Inspiration cover any owned die without
## making synchronous rules resolvers own a popup or a suspended transaction.
static func inspire_die(c: Character, sides: int, value: int) -> int:
	if c != null and c.heroic_inspiration and c.fighter_training.get("inspiration_any_die", false) and value <= sides / 2:
		c.heroic_inspiration = false
		c.fighter_training["inspiration_any_die"] = false
		return randi_range(1, sides)
	return value

static func weapon_damage(c: Character, weapon: Dictionary, detail: Dictionary) -> int:
	var two_hands := bool(weapon.get("_damage_two_hands", c.inventory.get_equipped(Inventory.Slot.SHIELD).is_empty() and c.inventory.get_equipped(Inventory.Slot.OFFHAND).is_empty()))
	var properties: Array = weapon.get("properties", [])
	var is_two_handed := "two_handed" in properties or "two-handed" in properties or "versatile" in properties
	var thrown_attack := "thrown" in properties and int(weapon.get("attack_distance", 1)) > int(weapon.get("range", 1))
	var gain := 0
	if has_style(c, "great_weapon_fighting") and two_hands and "ranged" not in properties and not thrown_attack and is_two_handed:
		for term in detail.get("dice_terms", []):
			if str(term.get("label", "")).begins_with("-"):
				continue
			var rolls: Array = term.get("results", [])
			for i in rolls.size():
				if i < term.get("kept", []).size() and not term["kept"][i]:
					continue
				if rolls[i] < 3:
					gain += 3 - int(rolls[i])
					term["subtotal"] = int(term.get("subtotal", 0)) + 3 - int(rolls[i])
					rolls[i] = 3
	return gain

static func apply_mastery(c: Character, target: Variant, weapon: Dictionary, result: Dictionary) -> void:
	if not target is Dictionary:
		return
	var property := mastery(c, weapon)
	result["mastery"] = property
	if not result.get("hit", false):
		record_miss(c, target)
		if property == "graze":
			var amount := maxi(0, c.ability_scores.get_ability_modifier(str(weapon.get("ability", "STR"))))
			var damage_type := str(weapon.get("damage_type", "slashing"))
			var bypass := ClassProgression.has_epic_boon(c, "irresistible_offense") and damage_type in ["bludgeoning", "piercing", "slashing"]
			var actual := int(CombatAction.resolve_damage(target, amount, damage_type, {}, bypass)["damage"])
			result["damage"] = actual
			result["damage_type"] = damage_type
			result["damage_components"] = [{"label": "Graze", "value": actual, "type": damage_type}]
			result["message"] += " Graze deals %d %s damage." % [actual, damage_type]
		return
	if property == "vex" and int(result.get("damage", 0)) > 0:
		var key := target_key(target)
		if key not in c.fighter_studied_targets:
			c.fighter_studied_targets.append(key)
		c.fighter_studied_previous.erase(key)
	elif property == "sap":
		var sources: Array = target.get("fighter_sap_sources", [])
		if c.get_instance_id() not in sources:
			sources.append(c.get_instance_id())
		target["fighter_sap_sources"] = sources
	elif property == "slow" and int(result.get("damage", 0)) > 0:
		var sources: Array = target.get("fighter_slow_sources", [])
		if c.get_instance_id() not in sources:
			sources.append(c.get_instance_id())
		target["fighter_slow_sources"] = sources
	elif property == "topple":
		var dc := 8 + c.proficiency_bonus + c.ability_scores.get_ability_modifier(str(weapon.get("ability", "STR")))
		var total := BarbarianRules.roll_monster_save(target, "CON", c)
		if total < dc and "prone" not in target.get("condition_immunities", []):
			var conditions: Dictionary = target.get("conditions", {})
			conditions["prone"] = 99
			target["conditions"] = conditions
		result["message"] += " Topple: CON %d vs DC %d." % [total, dc]

static func clear_source_effects(c: Character, monsters: Array) -> void:
	for monster in monsters:
		for field in ["fighter_sap_sources", "fighter_slow_sources"]:
			var sources: Array = monster.get(field, [])
			sources.erase(c.get_instance_id())
			if sources.is_empty():
				monster.erase(field)

static func monster_speed(monster: Dictionary) -> int:
	if CombatAction.is_speed_zero(monster):
		return 0
	var exhaustion := int(monster.get("exhaustion_level", monster.get("conditions", {}).get("exhaustion", 0)))
	var speed := maxi(0, int(monster.get("speed", 6)) - exhaustion - (2 if not monster.get("fighter_slow_sources", []).is_empty() else 0) - SpellEffects.condition_amount(monster, "speed_reduced") + SpellEffects.condition_amount(monster, "speed_increased"))
	speed = CombatAction.marker_speed(monster, speed)
	return int(floor(float(speed) / 2.0)) if monster.get("fighter_stood_up", false) else speed

## CXM-23 creature mastery: a monster attack may author `mastery` (graze, push,
## sap, slow, topple or vex) and optional `mastery_dc`. Cleave and Nick need
## extra-attack routing and are refused at load. Effects on player characters
## are transient combat state keyed by the source monster's combat id; nothing
## is saved. Push movement is performed by the combat host.
const CREATURE_MASTERIES := ["graze", "push", "sap", "slow", "topple", "vex"]
static var creature_effects: Dictionary = {}

static func creature_attack_error(attack: Dictionary) -> String:
	if not attack.has("mastery"):
		return ""
	if str(attack["mastery"]) not in CREATURE_MASTERIES:
		return "creature attack mastery must be one of %s" % ", ".join(CREATURE_MASTERIES)
	if attack.has("mastery_dc") and (not (attack["mastery_dc"] is int or attack["mastery_dc"] is float) or float(attack["mastery_dc"]) != floorf(float(attack["mastery_dc"])) or int(attack["mastery_dc"]) < 1):
		return "creature attack mastery_dc must be a positive whole number"
	return ""

static func reset_creature_effects() -> void:
	creature_effects.clear()

static func _creature_record(monster_id: String) -> Dictionary:
	if not creature_effects.has(monster_id):
		creature_effects[monster_id] = {"sap": [], "slow": [], "vex": {}}
	return creature_effects[monster_id]

## Apply a creature attack's authored mastery to a player target. Returns
## {"mastery", "message", "push"}; "push" asks the host to move the target.
static func apply_creature_mastery(monster: Dictionary, attacker: Character, target: Character, attack: Dictionary, result: Dictionary) -> Dictionary:
	var property := str(attack.get("mastery", ""))
	var outcome := {"mastery": property, "message": "", "push": false}
	if property.is_empty() or target == null or monster.is_empty():
		return outcome
	var monster_id := str(monster.get("id", ""))
	var key := target_key(target)
	var ability := str(attack.get("ability", "STR"))
	var modifier := attacker.ability_scores.get_ability_modifier(ability) if attacker != null else 0
	if not result.get("hit", false):
		if property == "graze" and bool(result.has("attack_roll")) and not bool(result.get("refused", false)):
			var damage_type := str(attack.get("damage_type", "slashing"))
			var actual := int(CombatAction.resolve_damage(target, maxi(0, modifier), damage_type)["damage"])
			outcome["damage"] = actual
			outcome["message"] = "Graze deals %d %s damage to %s." % [actual, damage_type, target.character_name]
		return outcome
	var record := _creature_record(monster_id)
	match property:
		"vex":
			if int(result.get("damage", 0)) > 0:
				record["vex"][key] = 2 # survives this turn's end and the next one
				outcome["message"] = "Vex: %s has Advantage on its next attack against %s." % [str(monster.get("name", "The creature")), target.character_name]
		"sap":
			if key not in record["sap"]:
				record["sap"].append(key)
			outcome["message"] = "Sap: %s has Disadvantage on its next attack roll." % target.character_name
		"slow":
			if int(result.get("damage", 0)) > 0 and key not in record["slow"]:
				record["slow"].append(key)
				outcome["message"] = "Slow: %s's Speed drops by 10 feet." % target.character_name
		"topple":
			var proficiency := attacker.proficiency_bonus if attacker != null else 2
			var dc := int(attack.get("mastery_dc", 8 + proficiency + modifier))
			var total := target.saving_throw_to_dc("CON", dc)
			if total < dc:
				target.add_condition("prone", 99)
			outcome["message"] = "Topple: %s CON %d vs DC %d%s." % [target.character_name, total, dc, "" if total >= dc else ", knocked Prone"]
		"push":
			outcome["push"] = PhysicalFactsRules.get_size(target).to_lower() not in ["huge", "gargantuan"]
	return outcome

## Sap and Slow from this monster end when its next turn starts.
static func creature_start_turn(monster_id: String) -> void:
	if creature_effects.has(monster_id):
		creature_effects[monster_id]["sap"] = []
		creature_effects[monster_id]["slow"] = []

## Vex lasts until the end of the monster's next turn.
static func creature_end_turn(monster_id: String) -> void:
	if not creature_effects.has(monster_id):
		return
	var vex: Dictionary = creature_effects[monster_id]["vex"]
	for key in vex.keys():
		vex[key] = int(vex[key]) - 1
		if int(vex[key]) <= 0:
			vex.erase(key)

## Consume a Vex this monster holds against the target (Advantage on one attack).
static func take_creature_vex(monster_id: String, target: Character) -> bool:
	var vex: Dictionary = creature_effects.get(monster_id, {}).get("vex", {})
	return target != null and vex.erase(target_key(target))

## Consume one Sap on this character (Disadvantage on its next attack roll).
static func take_creature_sap(c: Character) -> bool:
	if c == null:
		return false
	var key := target_key(c)
	for record in creature_effects.values():
		if key in record["sap"]:
			for other in creature_effects.values():
				other["sap"].erase(key)
			return true
	return false

## Speed lost (in 5-foot squares) to creature Slow; overlapping sources don't stack.
static func creature_slow_penalty(c: Character) -> int:
	var key := target_key(c)
	for record in creature_effects.values():
		if key in record["slow"]:
			return 2
	return 0

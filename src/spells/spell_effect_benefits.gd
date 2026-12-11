## Spell-specific grants and benefit queries; lifetime and removal remain in SpellEffects.
class_name SpellEffectBenefits
extends RefCounted

static func grant_aid(target: Character, cast: Dictionary, amount: int) -> bool:
	if target == null or target.is_dead() or amount <= 0 or SpellEffects.has_spell(target, "aid"):
		return false
	var source := str(cast.get("source_id", ""))
	if source.is_empty():
		return false
	var record: Dictionary = cast.duplicate(true)
	record["conditions"] = []
	record["aid_hp_bonus"] = amount
	target.spell_effects[source] = record
	target.max_hp += amount
	target.current_hp += amount
	if target.current_hp > 0:
		target.is_alive = true
		target.death_save_successes = 0
		target.death_save_failures = 0
	return true


static func grant_barkskin(target, cast: Dictionary, ac_floor: int = 17) -> bool:
	if target == null or ac_floor <= 0:
		return false
	var source := str(cast.get("source_id", ""))
	if source.is_empty():
		return false
	var record: Dictionary = cast.duplicate(true)
	record["spell_id"] = "barkskin"
	record["remaining_seconds"] = maxi(1, int(record.get("remaining_seconds", 3600)))
	record["expiry_phase"] = str(record.get("expiry_phase", "start"))
	record["conditions"] = []
	record["ac_floor"] = ac_floor
	SpellEffects.records(target)[source] = record
	if target is Dictionary:
		target["spell_effects"] = SpellEffects.records(target)
	return true


static func grant_beacon_of_hope(target, cast: Dictionary) -> bool:
	if target == null:
		return false
	var source := str(cast.get("source_id", ""))
	if source.is_empty():
		return false
	SpellEffects.grant(target, cast, "beacon_of_hope")
	return CombatAction.has_condition(target, "beacon_of_hope")


static func grant_death_ward(target, cast: Dictionary) -> bool:
	if target == null:
		return false
	var source := str(cast.get("source_id", ""))
	if source.is_empty():
		return false
	for existing_source in SpellEffects.records(target).keys().duplicate():
		if str(SpellEffects.records(target)[existing_source].get("spell_id", "")) == "death_ward":
			SpellEffects.remove(target, str(existing_source))
	var record: Dictionary = cast.duplicate(true)
	record["spell_id"] = "death_ward"
	record["conditions"] = []
	SpellEffects.records(target)[source] = record
	if target is Dictionary:
		target["spell_effects"] = SpellEffects.records(target)
	return true


static func grant_goodberries(caster: Character, cast: Dictionary, count: int) -> bool:
	if caster == null or count <= 0:
		return false
	var source := str(cast.get("source_id", ""))
	if source.is_empty():
		return false
	var record: Dictionary = cast.duplicate(true)
	record["conditions"] = []
	record["berries_remaining"] = count
	caster.spell_effects[source] = record
	return true


static func grant_sanctuary(target, cast: Dictionary) -> bool:
	if target == null:
		return false
	var source := str(cast.get("source_id", ""))
	if source.is_empty():
		return false
	for existing_source in SpellEffects.records(target).keys().duplicate():
		if str(SpellEffects.records(target)[existing_source].get("spell_id", "")) == "sanctuary":
			SpellEffects.remove(target, str(existing_source))
	var record: Dictionary = cast.duplicate(true)
	record["spell_id"] = "sanctuary"
	record["conditions"] = []
	SpellEffects.records(target)[source] = record
	if target is Dictionary:
		target["spell_effects"] = SpellEffects.records(target)
	return true


static func grant_heroism(target: Character, cast: Dictionary, temporary_hp: int) -> bool:
	if target == null:
		return false
	var source := str(cast.get("source_id", ""))
	if source.is_empty():
		return false
	for existing_source in target.spell_effects.keys().duplicate():
		if target.spell_effects[existing_source].has("temporary_hp_per_turn"):
			SpellEffects.remove(target, str(existing_source))
	var record: Dictionary = cast.duplicate(true)
	record["spell_id"] = str(cast.get("spell_id", "heroism"))
	record["conditions"] = []
	record["temporary_hp_per_turn"] = maxi(0, temporary_hp)
	target.spell_effects[source] = record
	return true


static func grant_enhance_ability(target, cast: Dictionary, ability: String) -> bool:
	if target == null or ability.to_upper() not in ["STR", "DEX", "INT", "WIS", "CHA"]:
		return false
	var source := str(cast.get("source_id", ""))
	if source.is_empty():
		return false
	var record: Dictionary = cast.duplicate(true)
	record["spell_id"] = "enhance_ability"
	record["ability"] = ability.to_upper()
	record["conditions"] = []
	SpellEffects.records(target)[source] = record
	if target is Dictionary:
		target["spell_effects"] = SpellEffects.records(target)
	return true


static func grant_magic_weapon(target: Character, cast: Dictionary, weapon_id: String, bonus: int) -> bool:
	if target == null or weapon_id.is_empty() or bonus <= 0:
		return false
	var source := str(cast.get("source_id", ""))
	if source.is_empty():
		return false
	for existing_source in target.spell_effects.keys().duplicate():
		if str(target.spell_effects[existing_source].get("spell_id", "")) == "magic_weapon":
			SpellEffects.remove(target, str(existing_source))
	var record: Dictionary = cast.duplicate(true)
	record["spell_id"] = "magic_weapon"
	record["weapon_id"] = weapon_id
	record["copy_id"] = target.inventory.attacking_copy_id(weapon_id)
	record["weapon_bonus"] = bonus
	record["conditions"] = []
	target.spell_effects[source] = record
	return true


static func goodberry_count(caster: Character) -> int:
	if caster == null:
		return 0
	var count := 0
	for record in caster.spell_effects.values():
		if record is Dictionary and record.has("berries_remaining"):
			count += maxi(0, int(record.get("berries_remaining", 0)))
	return count


static func goodberry_count_for_party(casters: Array) -> int:
	var count := 0
	for caster in casters:
		count += SpellEffects.goodberry_count(caster as Character)
	return count


static func consume_goodberry_from_party(casters: Array) -> bool:
	var selected_caster: Character = null
	var selected_source := ""
	var soonest_expiry := 2147483647
	for candidate in casters:
		if candidate is not Character:
			continue
		for source_value in candidate.spell_effects.keys():
			var source := str(source_value)
			var record: Dictionary = candidate.spell_effects[source]
			if not record.has("berries_remaining") or int(record.get("berries_remaining", 0)) <= 0:
				continue
			var expiry := int(record.get("remaining_seconds", 0))
			if expiry < soonest_expiry:
				soonest_expiry = expiry
				selected_caster = candidate
				selected_source = source
	if selected_caster == null or selected_source.is_empty():
		return false
	var selected_record: Dictionary = selected_caster.spell_effects[selected_source]
	selected_record["berries_remaining"] = int(selected_record["berries_remaining"]) - 1
	if int(selected_record["berries_remaining"]) <= 0:
		selected_caster.spell_effects.erase(selected_source)
	return true


## A Heroism-style ward (frightened immunity, temp HP each turn) on the target.
static func has_heroism_ward(target) -> bool:
	for record in SpellEffects.records(target).values():
		if record is Dictionary and record.has("temporary_hp_per_turn"):
			return true
	return false


static func apply_turn_start(target) -> void:
	if target is not Character:
		return
	for record in SpellEffects.records(target).values():
		if record.has("temporary_hp_per_turn"):
			target.temp_hp = maxi(target.temp_hp, maxi(0, int(record.get("temporary_hp_per_turn", 0))))


static func has_enhance_ability_advantage(target, ability: String) -> bool:
	if CombatAction.has_condition(target, "enhanced_" + ability.to_lower()):
		return true
	for record in SpellEffects.records(target).values():
		if str(record.get("spell_id", "")) == "enhance_ability" and str(record.get("ability", "")).to_upper() == ability.to_upper():
			return true
	return false


static func magic_weapon_bonus(target, weapon_id: String) -> int:
	for record in SpellEffects.records(target).values():
		if str(record.get("spell_id", "")) == "magic_weapon" and str(record.get("weapon_id", "")) == weapon_id:
			var copy_id := str(record.get("copy_id", ""))
			if not copy_id.is_empty() and target is Character and target.inventory.attacking_copy_id(weapon_id) != copy_id: continue
			return int(record.get("weapon_bonus", 0))
	return 0


static func maximize_healing(target, rolled_amount: int, maximum_amount: int) -> int:
	return maxi(rolled_amount, maximum_amount) if CombatAction.has_condition(target, "beacon_of_hope") else rolled_amount


static func effective_ac(target, base_ac: int) -> int:
	var result := base_ac + CombatAction.marker_ac_bonus(target) + condition_ac_bonus(target)
	var floor_ac := 0
	for record in SpellEffects.records(target).values():
		if not record is Dictionary: continue
		# Legacy saved native records carry ac_floor directly.
		floor_ac = maxi(floor_ac, int(record.get("ac_floor", 0)))
		# Characters read source benefits through SourceBenefitRules; monsters here.
		if target is Dictionary and int(record.get("remaining_seconds", 1)) > 0:
			for benefit in record.get("source_benefits", []):
				if benefit is Dictionary:
					floor_ac = maxi(floor_ac, int(benefit.get("ac_floor", 0)))
					if str(benefit.get("stat", "")) == "AC": result += int(benefit.get("amount", 0))
	return maxi(result, floor_ac) if floor_ac > 0 else result


## AC from `grant_condition` effects with `ac_bonus` (Shield of Faith) while the
## granting record's condition is held. The same condition never stacks.
static func condition_ac_bonus(target) -> int:
	var by_condition := {}
	for record in SpellEffects.records(target).values():
		if not record is Dictionary: continue
		var spell := DataLoader.get_spell(str(record.get("spell_id", "")))
		for effect in spell.get("effects", []):
			if not effect is Dictionary or str(effect.get("type", "")) != "grant_condition" or not effect.has("ac_bonus"): continue
			var condition := str(effect.get("condition", ""))
			if condition in record.get("conditions", []) and CombatAction.has_condition(target, condition):
				by_condition[condition] = maxi(int(by_condition.get(condition, -99)), int(effect.ac_bonus))
	var total := 0
	for amount in by_condition.values(): total += int(amount)
	return total


static func end_mage_armor_if_armored(target) -> void:
	for source in SpellEffects.records(target).keys().duplicate():
		if SpellEffects.has_grant(target, str(source), "mage_armor"):
			SpellEffects.remove(target, str(source))



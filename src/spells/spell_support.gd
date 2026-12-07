## Executable gameplay slices; registry membership alone does not enable a cast.
class_name SpellSupport
extends RefCounted

const AVAILABLE_SLICES := [
	"animate_dead",
	"animate_objects",
	"aid", "alter_self", "animal_friendship", "animal_messenger", "antilife_shell", "aura_of_life", "beacon_of_hope", "blade_ward", "detect_magic", "detect_evil_and_good", "detect_poison_and_disease", "goodberry",
	"barkskin", "black_tentacles", "blight", "charm_monster", "cloud_of_daggers", "cloudkill", "command", "counterspell",
	"conjure_animals", "conjure_celestial", "dancing_lights", "disintegrate",
	"entangle", "find_steed", "fog_cloud", "darkness", "darkvision", "see_invisibility", "true_seeing", "conjure_elemental", "conjure_fey", "conjure_minor_elementals", "conjure_woodland_beings",
	"grease", "guidance", "heal", "heroism",
	"enhance_ability", "light", "mass_cure_wounds",
	"jump", "longstrider", "mage_armor", "mage_hand", "meteor_swarm", "chain_lightning", "fly", "levitate", "spider_climb", "freedom_of_movement", "water_walk", "wall_of_fire",
	"misty_step", "moonbeam", "plant_growth",
	"power_word_stun", "prestidigitation", "produce_flame", "protection_from_energy",
	"protection_from_evil_and_good", "protection_from_poison", "purify_food_and_drink", "create_or_destroy_water",
	"regenerate", "resilient_sphere",
	"resistance", "shield", "shillelagh", "starry_wisp",
	"sleet_storm", "spike_growth", "spirit_guardians", "sunburst",
]

static func _combat_block_reason(spell: Dictionary) -> String:
	if GameManager.current_state != GameManager.GameState.COMBAT:
		return ""
	var source := spell
	if not spell.has("combat_castable"):
		var registered := DataLoader.get_spell(str(spell.get("id", "")))
		if registered.has("combat_castable"):
			source = registered
	if not bool(source.get("combat_castable", true)):
		return str(source.get("combat_unavailable_reason", "%s can only be cast while exploring." % str(spell.get("name", "That spell"))))
	return ""

static func availability(spell: Dictionary) -> Dictionary:
	if spell.has("room_effect"):
		var room_error := LocalRoomSpellEffects.content_error(spell)
		if not room_error.is_empty(): return {"available": false, "reason": room_error}
		if GameManager.current_state == GameManager.GameState.COMBAT and not bool(spell.room_effect.get("also_in_combat", false)):
			return {"available": false, "reason": "%s is cast while exploring a local room." % str(spell.get("name", "That spell"))}
		return {"available": true, "reason": ""}
	if spell.has("message_exchange") and not spell.has("execution"):
		var exchange_error := MessageRules.exchange_error(spell)
		return {"available": exchange_error.is_empty(), "reason": exchange_error}
	if spell.has("camp_shelter") and not spell.has("execution"):
		# Raised as a ritual when the party makes camp (CampShelterRules).
		var shelter_error: String = CampShelterRules.content_error(spell)
		if shelter_error.is_empty(): shelter_error = _combat_block_reason(spell)
		return {"available": shelter_error.is_empty(), "reason": shelter_error}
	if FamiliarRules.is_familiar_spell(spell) and not spell.has("execution"):
		# Familiar spells are cast through the local-room familiar hook.
		var familiar_combat_block := _combat_block_reason(spell)
		return {"available": familiar_combat_block.is_empty(), "reason": familiar_combat_block}
	if spell.has("illusion") and not spell.has("execution"):
		var illusion_error := MinorIllusionRules.content_error(spell)
		return {"available": illusion_error.is_empty(), "reason": illusion_error}
	if spell.has("execution"):
		var error := SharedSpell.content_error(spell)
		var mark: Variant = spell.get("object_mark", {})
		if error.is_empty() and GameManager.current_state == GameManager.GameState.COMBAT and (mark.has("lock") or mark.has("release_lock")):
			return {"available": false, "reason": "Use the local room object controls."}
		var shared_combat_block := _combat_block_reason(spell)
		if error.is_empty() and not shared_combat_block.is_empty():
			return {"available": false, "reason": shared_combat_block}
		if error.is_empty() and str(spell.get("casting_time", "action")) in ["minute", "hour"] and GameManager.current_state == GameManager.GameState.COMBAT:
			return {"available": false, "reason": "%s takes longer than a turn to cast; cast it while exploring." % str(spell.get("name", "That spell"))}
		return {"available": error.is_empty(), "reason": error}
	# Preserve the public resolver's legacy raw-record callers for converted IDs.
	# New authored definitions still need the validated shared contract.
	var combat_block := _combat_block_reason(spell)
	if not combat_block.is_empty():
		return {"available": false, "reason": combat_block}
	if SharedSpell.uses(DataLoader.get_spell(str(spell.get("id", "")))):
		return {"available": true, "reason": ""}
	if str(spell.get("id", "")) in AVAILABLE_SLICES:
		return {"available": true, "reason": ""}
	return {"available": false, "reason": "Casting %s is not supported yet." % str(spell.get("name", "this spell"))}

static func is_available(spell: Dictionary) -> bool:
	return bool(availability(spell)["available"])

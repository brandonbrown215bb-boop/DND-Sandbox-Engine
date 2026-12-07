## Camp shelters (Leomund's Tiny Hut, or any spell with a `camp_shelter` block):
## when the party makes camp, a member who can cast one as a ritual raises it
## for free and the camp can't be ambushed that night. Ritual only, so making
## camp never spends a spell slot without asking.
##   "camp_shelter": {"hours": 8}
class_name CampShelterRules
extends RefCounted


static func content_error(spell: Dictionary) -> String:
	var shelter: Variant = spell.get("camp_shelter")
	if not shelter is Dictionary or shelter.keys().any(func(k): return str(k) != "hours") or not ResourcePoolRules._integer(shelter.get("hours"), 8, 24):
		return "camp_shelter needs hours (8-24) to cover a Long Rest."
	if not bool(spell.get("ritual", false)): return "A camp shelter must be castable as a ritual."
	return ""


## {"character", "spell"} for the first party member who can raise a shelter, else {}.
static func find(party: Array) -> Dictionary:
	for character in party:
		if not character is Character or not character.is_alive or character.is_dead() or CombatAction.is_incapacitated(character): continue
		var ids: Array = SpellPermissionRules.spell_ids(character)
		for book_id in character.wizard_spellbook: # Ritual Adept casts from the book
			if book_id not in ids: ids.append(book_id)
		for spell_id in ids:
			var spell := DataLoader.get_spell(str(spell_id))
			if not spell.has("camp_shelter") or not content_error(spell).is_empty(): continue
			if SpellPermissionRules.ritual_permissions(character, spell).is_empty(): continue
			if not DruidRules.can_cast_spells(character) or not character.inventory.has_required_spell_component(spell, character.class_id): continue
			return {"character": character, "spell": spell}
	return {}

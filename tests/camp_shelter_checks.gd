## Camp shelters (2026-12-07): a party member who can ritual-cast a spell with a
## `camp_shelter` block (Leomund's Tiny Hut) raises it when the party camps, and
## the overworld skips the ambush roll. Ritual only; a renamed copy works.
class_name CampShelterChecks
extends RefCounted

const P := "Camp shelter: "


static func run(check: Callable) -> void:
	var hut := DataLoader.get_spell("leomunds_tiny_hut")
	check.call(CampShelterRules.content_error(hut).is_empty() and SpellSupport.is_available(hut), P + "Tiny Hut is an available camp shelter (%s)" % CampShelterRules.content_error(hut))
	var wizard := ConversionBatch002Checks.actor("shelter_wizard", "wizard", 5)
	wizard.inventory.add_item("component_pouch")
	if "leomunds_tiny_hut" not in wizard.wizard_spellbook: wizard.wizard_spellbook.append("leomunds_tiny_hut")
	var fighter := ConversionBatch002Checks.actor("shelter_fighter", "fighter", 5)
	var found := CampShelterRules.find([fighter, wizard])
	check.call(not found.is_empty() and found.character == wizard and str(found.spell.id) == "leomunds_tiny_hut", P + "a level-5 Wizard with Tiny Hut in the spellbook raises it at camp")
	check.call(CampShelterRules.find([fighter]).is_empty(), P + "a party with no shelter caster gets no shelter")
	var low := ConversionBatch002Checks.actor("shelter_low_wizard", "wizard", 3)
	low.inventory.add_item("component_pouch")
	low.wizard_spellbook.append("leomunds_tiny_hut")
	check.call(CampShelterRules.find([low]).is_empty(), P + "a Wizard who can't cast level-3 spells can't raise it")
	var short := hut.duplicate(true)
	short["camp_shelter"] = {"hours": 1}
	var no_ritual := hut.duplicate(true)
	no_ritual["ritual"] = false
	check.call(not CampShelterRules.content_error(short).is_empty() and not CampShelterRules.content_error(no_ritual).is_empty(), P + "a shelter must last a Long Rest and be a ritual")
	var copy := hut.duplicate(true)
	copy["id"] = "shelter_renamed_dome"
	copy["name"] = "Quiet Dome"
	DataLoader.spells[copy.id] = copy
	var other := ConversionBatch002Checks.actor("shelter_other_wizard", "wizard", 5)
	other.inventory.add_item("component_pouch")
	other.wizard_spellbook.erase("leomunds_tiny_hut")
	other.known_spells.erase("leomunds_tiny_hut")
	other.wizard_spellbook.append(copy.id)
	var renamed := CampShelterRules.find([other])
	check.call(not renamed.is_empty() and str(renamed.spell.id) == copy.id, P + "a renamed shelter works the same")
	DataLoader.spells.erase(copy.id)

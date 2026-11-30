## CXM-10 checks: spell materials, hands and focus roles read from item and
## spell data. Focus compatibility comes from `spellcasting_focus_kind` on the
## item and `spellcasting_focus_kinds` on the class; pouches carry
## `component_pouch`. Priced, consumed or exact materials need the exact copy.
class_name Cxm10Checks
extends RefCounted

static func _caster(klass: String) -> Character:
	var c := Character.new()
	c.initialize("CXM10 " + klass, "human", klass, AbilityScores.new(), "gold", {})
	c.inventory.backpack.clear()
	return c

static func run(check: Callable) -> void:
	_focus_from_data(check)
	_pouch_and_exact(check)
	_worth_and_any_of(check)
	_worn_material(check)
	_dual_role_staff(check)

static func _focus_from_data(check: Callable) -> void:
	var mage_armor := DataLoader.get_spell("mage_armor")
	var pairs := [["wizard", "arcane_orb"], ["sorcerer", "arcane_wand"], ["warlock", "arcane_crystal"], ["cleric", "holy_symbol"], ["paladin", "amulet"], ["cleric", "reliquary"], ["bard", "lute"], ["bard", "flute"], ["druid", "yew_wand"], ["ranger", "sprig_of_mistletoe"], ["druid", "wooden_staff"]]
	for pair in pairs:
		var c := _caster(str(pair[0]))
		c.inventory.add_item(str(pair[1]))
		check.call(c.inventory.has_spellcasting_focus(str(pair[0])) and c.inventory.has_required_spell_component(mage_armor, str(pair[0])), "CXM-10 %s can use a carried %s as its focus (item data, not an ID list)" % pair)
	var wrong := _caster("cleric")
	wrong.inventory.add_item("arcane_orb")
	check.call(not wrong.inventory.has_spellcasting_focus("cleric") and not wrong.inventory.has_required_spell_component(mage_armor, "cleric"), "CXM-10 a Cleric can't use an Arcane Focus")
	var bard_symbol := _caster("bard")
	bard_symbol.inventory.add_item("holy_symbol")
	check.call(not bard_symbol.inventory.has_spellcasting_focus("bard"), "CXM-10 a Bard can't use a Holy Symbol")
	# Renamed focus: a neutral item with the same declaration works, and
	# taking the declaration away makes it an ordinary item.
	var renamed := DataLoader.get_item("arcane_orb").duplicate(true)
	renamed["id"] = "cxm10_renamed_orb"
	renamed["name"] = "CXM10 Renamed Orb"
	DataLoader.items["cxm10_renamed_orb"] = renamed
	var wizard := _caster("wizard")
	wizard.inventory.add_item("cxm10_renamed_orb")
	check.call(wizard.inventory.has_spellcasting_focus("wizard"), "CXM-10 a renamed arcane focus works through its declared kind")
	renamed.erase("spellcasting_focus_kind")
	check.call(not wizard.inventory.has_spellcasting_focus("wizard"), "CXM-10 without the declared kind the renamed orb is not a focus")
	DataLoader.items.erase("cxm10_renamed_orb")
	var pouch := _caster("fighter")
	pouch.inventory.add_item("component_pouch")
	check.call(pouch.inventory.has_spellcasting_focus("fighter") and pouch.inventory.has_spellcasting_focus("wizard"), "CXM-10 a Component Pouch serves any casting source")

static func _pouch_and_exact(check: Callable) -> void:
	var wizard := _caster("wizard")
	wizard.inventory.add_item("component_pouch")
	check.call(wizard.inventory.has_required_spell_component(DataLoader.get_spell("mage_armor"), "wizard"), "CXM-10 the pouch covers an unpriced, unconsumed material")
	for id in ["chromatic_orb", "identify", "augury", "detect_thoughts", "arcane_lock", "clairvoyance", "glyph_of_warding", "magic_circle", "nondetection", "illusory_script", "find_familiar", "revivify", "gentle_repose", "warding_bond"]:
		var spell := DataLoader.get_spell(id)
		check.call(not Inventory.material_is_substitutable(spell) and not wizard.inventory.has_required_spell_component(spell, "wizard"), "CXM-10 a pouch can't stand in for %s's exact material" % id)
	# Detect Thoughts' 1 CP must not round down to "no cost".
	var copper := DataLoader.get_spell("detect_thoughts")
	wizard.inventory.add_item("copper_piece")
	check.call(wizard.inventory.has_required_spell_component(copper, "wizard") and wizard.inventory.required_spell_component_item_id(copper, wizard.inventory.required_spell_component_instance(copper)) == "copper_piece", "CXM-10 Detect Thoughts accepts the exact Copper Piece")
	for id in ["gold_dust_25gp", "ruby_dust_50gp", "jade_dust_10gp", "diamond_dust_25gp", "diamond_dust_200gp", "salt_silver_100gp", "divinatory_tokens_25gp", "platinum_ring_50gp", "clairvoyance_glass_eye_100gp", "clairvoyance_jeweled_horn_100gp"]:
		check.call(not DataLoader.get_item(id).is_empty(), "CXM-10 material item %s is loaded" % id)
	# Wild Shape and Subtle Spell read the same substitutable rule.
	check.call(SorcererRules.apply_subtle_spell(DataLoader.get_spell("chromatic_orb")).get("components", []).has("M"), "CXM-10 Subtle Spell keeps Chromatic Orb's priced diamond")
	# Bless accepts any Holy Symbol form worth 5+ GP, and only those.
	var bless := DataLoader.get_spell("bless")
	var paladin := _caster("paladin")
	paladin.inventory.add_item("component_pouch")
	check.call(not paladin.inventory.has_required_spell_component(bless, "paladin"), "CXM-10 Bless needs a real Holy Symbol, not a pouch")
	paladin.inventory.add_item("emblem")
	check.call(paladin.inventory.has_required_spell_component(bless, "paladin"), "CXM-10 an Emblem is a Holy Symbol for Bless")

static func _worth_and_any_of(check: Callable) -> void:
	var clairvoyance := DataLoader.get_spell("clairvoyance")
	var wizard := _caster("wizard")
	check.call(not wizard.inventory.has_required_spell_component(clairvoyance, "wizard"), "CXM-10 Clairvoyance refuses without its horn or eye")
	wizard.inventory.add_item("clairvoyance_glass_eye_100gp")
	var eye := wizard.inventory.required_spell_component_instance(clairvoyance)
	check.call(wizard.inventory.has_required_spell_component(clairvoyance, "wizard") and wizard.inventory.required_spell_component_item_id(clairvoyance, eye) == "clairvoyance_glass_eye_100gp", "CXM-10 Clairvoyance accepts the glass eye and names that exact copy")
	# Worth is not price: an item whose authored worth is below the cost fails
	# even when its shop value is high.
	var fake := DataLoader.get_item("diamond_50gp").duplicate(true)
	fake["id"] = "cxm10_paste_diamond"
	fake["value"] = 500
	fake["material_worth_gp"] = 5
	DataLoader.items["cxm10_paste_diamond"] = fake
	var spell := {"id": "cxm10_priced", "components": ["V", "S", "M"], "material_component_item_ids": ["cxm10_paste_diamond"], "material_component_cost": 50}
	var holder := _caster("wizard")
	holder.inventory.add_item("cxm10_paste_diamond")
	check.call(not holder.inventory.has_required_spell_component(spell, "wizard"), "CXM-10 material worth, not shop price, decides a priced material")
	fake["material_worth_gp"] = 50
	check.call(holder.inventory.has_required_spell_component(spell, "wizard"), "CXM-10 the same copy qualifies once its worth meets the cost")
	DataLoader.items.erase("cxm10_paste_diamond")

static func _worn_material(check: Callable) -> void:
	var bond := DataLoader.get_spell("warding_bond")
	var cleric := _caster("cleric")
	cleric.inventory.add_item("platinum_ring_50gp")
	check.call(not cleric.inventory.has_required_spell_component(bond, "cleric"), "CXM-10 a carried platinum ring doesn't satisfy a worn material")
	cleric.inventory.equip(Inventory.Slot.RING_1, "platinum_ring_50gp")
	check.call(cleric.inventory.has_required_spell_component(bond, "cleric"), "CXM-10 the worn platinum ring satisfies Warding Bond's caster ring")
	cleric.inventory.add_item("shield")
	cleric.inventory.add_item("mace")
	cleric.inventory.equip(Inventory.Slot.WEAPON, "mace")
	cleric.inventory.equip(Inventory.Slot.SHIELD, "shield")
	check.call(cleric.inventory.available_spellcasting_hands() == 0 and not cleric.inventory.has_required_spell_component(bond, "cleric"), "CXM-10 Warding Bond's Somatic part still needs a free hand")
	var verbal_worn := {"id": "cxm10_worn", "components": ["V", "M"], "material_component_item_id": "platinum_ring_50gp", "material_component_cost": 50, "material_component_role": "worn"}
	check.call(cleric.inventory.has_required_spell_component(verbal_worn, "cleric"), "CXM-10 a worn material itself needs no hand")

static func _dual_role_staff(check: Callable) -> void:
	var shillelagh := DataLoader.get_spell("shillelagh")
	var true_strike := DataLoader.get_spell("true_strike")
	var renamed := DataLoader.get_item("druidic_focus_quarterstaff").duplicate(true)
	renamed["id"] = "cxm10_oak_staff"
	renamed["name"] = "CXM10 Oak Staff"
	DataLoader.items["cxm10_oak_staff"] = renamed
	var druid := _caster("druid")
	druid.inventory.add_item("cxm10_oak_staff")
	druid.inventory.equip(Inventory.Slot.WEAPON, "cxm10_oak_staff")
	var staff_cast := CombatAction.validate_spell_target(druid, druid, shillelagh)
	check.call(not str(staff_cast.get("message", "")).contains("needs a"), "CXM-10 Shillelagh accepts a renamed Quarterstaff-kind focus: %s" % str(staff_cast))
	check.call(druid.inventory.held_spellcasting_focus("druid") == "cxm10_oak_staff" and druid.inventory.has_required_spell_component(true_strike, "druid") and FighterRules.weapon_mastery_property(renamed) == "topple", "CXM-10 the renamed staff is the held focus, True Strike's weapon and a Topple weapon")
	druid.inventory.add_item("sickle")
	druid.inventory.equip(Inventory.Slot.WEAPON, "sickle")
	var sickle_cast := CombatAction.validate_spell_target(druid, druid, shillelagh)
	check.call(not sickle_cast.get("success", true) and str(sickle_cast.get("message", "")).contains("needs a"), "CXM-10 Shillelagh refuses a Sickle: %s" % str(sickle_cast))
	DataLoader.items.erase("cxm10_oak_staff")

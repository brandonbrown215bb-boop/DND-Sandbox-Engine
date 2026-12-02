## CXM-60 checks: Fighting Style feats.
class_name Cxm60Checks
extends RefCounted

static func _hero(klass: String) -> Character:
	var c := Character.new()
	c.initialize("CXM60 " + klass, "human", klass, AbilityScores.new(), "gold", {})
	while c.level < 4: c.level_up()
	return c


static func run(check: Callable) -> void:
	run_kits(check)
	run_replacements(check)
	for id in ["archery", "defense", "great_weapon_fighting", "two_weapon_fighting"]:
		check.call(FeatRules.definition_error(DataLoader.get_feat(id)).is_empty() and DataLoader.get_feat(id).category == "fighting_style", "CXM-60 %s loads as a valid Fighting Style feat" % id)
	var bad := DataLoader.get_feat("archery").duplicate(true)
	bad["fighting_style"] = "nonsense"
	check.call(not FeatRules.definition_error(bad).is_empty(), "CXM-60 a Fighting Style feat must name a supported style")
	var fighter := _hero("fighter")
	var style := ""
	for candidate in ["archery", "defense", "great_weapon_fighting", "two_weapon_fighting"]:
		if not FighterRules.has_style(fighter, candidate): style = candidate; break
	check.call(not style.is_empty(), "CXM-60 the test Fighter lacks at least one style")
	var picked := FeatRules.choose_level_feat(fighter, style)
	check.call(picked.success and FighterRules.has_style(fighter, style), "CXM-60 a Fighter's level-4 improvement can be a Fighting Style feat and counts as the style: %s %s" % [style, str(fighter.fighter_training)])
	var restored := Character.new()
	restored.from_dict(fighter.to_dict())
	check.call(FeatRules.saved_error(fighter.to_dict()).is_empty() and FighterRules.has_style(restored, style), "CXM-60 the feat-granted style survives save and load")
	var barbarian := _hero("barbarian")
	check.call(not FeatRules.choose_level_feat(barbarian, "archery").success and not FighterRules.has_style(barbarian, "archery"), "CXM-60 a Barbarian has no Fighting Style feature, so the feat is refused")
	var forged := barbarian.to_dict()
	forged["feature_choices"] = {"barbarian_ability_score_improvement": ["feat:archery"]}
	check.call(not FeatRules.saved_error(forged).is_empty(), "CXM-60 a forged Fighting Style feat on a Barbarian fails save preflight")
	# Fighter style swap: a style already held as a feat can't be picked again, and vice versa.
	var swapper := _hero("fighter")
	swapper.fighter_training["style_swap"] = true
	var native_style: String = str(swapper.fighter_training.styles[0])
	var other := ""
	for candidate in ["archery", "defense", "great_weapon_fighting", "two_weapon_fighting"]:
		if candidate != native_style: other = candidate; break
	check.call(not FeatRules.choose_level_feat(swapper, native_style).success, "CXM-60 a feat can't duplicate the Fighter's native style")
	check.call(FeatRules.choose_level_feat(swapper, other).success and not FighterRules.choose_style(swapper, other, 0) and swapper.fighter_training.style_swap, "CXM-60 the swap refuses a style already held as a feat without spending the swap")
	var third := ""
	for candidate in ["archery", "defense", "great_weapon_fighting", "two_weapon_fighting"]:
		if candidate != native_style and candidate != other: third = candidate; break
	check.call(FighterRules.choose_style(swapper, third, 0) and FighterRules.has_style(swapper, third) and FighterRules.has_style(swapper, other) and not FighterRules.has_style(swapper, native_style) and not swapper.fighter_training.style_swap, "CXM-60 the level-up swap replaces only the native style and keeps the feat style")


static func run_replacements(check: Callable) -> void:
	var warlock := Character.new()
	warlock.initialize("CXM60 warlock", "human", "warlock", AbilityScores.new(), "gold", {})
	while warlock.level < 5: warlock.level_up()
	var capacity := WarlockRules.invocation_capacity(5)
	check.call(capacity >= 3, "CXM-60 a level-5 Warlock holds at least three invocations")
	var held: Array[String] = ["pact_of_the_blade", "thirsting_blade", "eldritch_smite"]
	warlock.warlock_invocations.assign(held)
	warlock.warlock_invocation_pending = maxi(0, capacity - held.size())
	var fill: Array[String] = held.duplicate()
	for option in WarlockRules.available_invocation_selections(warlock):
		if fill.size() >= capacity: break
		if option not in fill and not option.contains(":"): fill.append(option)
	check.call(WarlockRules.choose_invocations(warlock, fill), "CXM-60 a Warlock can fill all invocation slots")
	var base: Array[String] = fill.duplicate()
	warlock.warlock_invocation_replacement_available = false
	var swapped: Array[String] = base.duplicate()
	swapped.erase(base[base.size() - 1])
	var spare := ""
	for option in WarlockRules.available_invocation_selections(warlock, swapped):
		if option not in base and not option.contains(":"): spare = option; break
	swapped.append(spare)
	check.call(not spare.is_empty() and not WarlockRules.choose_invocations(warlock, swapped) and warlock.warlock_invocations == base, "CXM-60 no invocation can be replaced without a replacement opportunity")
	warlock.warlock_invocation_replacement_available = true
	var without_pact: Array[String] = base.duplicate()
	without_pact.erase("pact_of_the_blade")
	without_pact.append(spare)
	check.call(not WarlockRules.choose_invocations(warlock, without_pact) and warlock.warlock_invocations == base and warlock.warlock_invocation_replacement_available, "CXM-60 replacing Pact of the Blade is refused while Thirsting Blade or Eldritch Smite still need it, and the opportunity is kept")
	var two: Array[String] = ["pact_of_the_blade"]
	two.append_array(base.filter(func(id): return id != "thirsting_blade" and id != "eldritch_smite" and id != "pact_of_the_blade"))
	for option in WarlockRules.available_invocation_selections(warlock, two):
		if two.size() >= capacity: break
		if option not in two and not option.contains(":"): two.append(option)
	check.call(not WarlockRules.choose_invocations(warlock, two) and warlock.warlock_invocations == base, "CXM-60 replacing two invocations at once is refused")
	var one: Array[String] = base.duplicate()
	one.erase("eldritch_smite")
	one.append(spare)
	check.call(WarlockRules.choose_invocations(warlock, one) and not warlock.warlock_invocation_replacement_available and not "eldritch_smite" in warlock.warlock_invocations, "CXM-60 one non-dependent invocation can be replaced once")
	var dto := warlock.to_dict()
	check.call(ClassProgression.saved_choices_error(dto).is_empty(), "CXM-60 the replaced Warlock saves cleanly")
	var forged := dto.duplicate(true)
	forged["warlock_invocations"] = (forged["warlock_invocations"] as Array).filter(func(id): return str(id) != "pact_of_the_blade")
	check.call(not ClassProgression.saved_choices_error(forged).is_empty(), "CXM-60 a saved Warlock holding Thirsting Blade without Pact of the Blade fails preflight")

	var sorcerer := Character.new()
	sorcerer.initialize("CXM60 sorcerer", "human", "sorcerer", AbilityScores.new(), "gold", {})
	while sorcerer.level < 3: sorcerer.level_up()
	sorcerer.sorcerer_metamagic_choices.assign(["careful_spell", "quickened_spell"])
	sorcerer.sorcerer_metamagic_pending = 0
	sorcerer.sorcerer_metamagic_replacement_available = false
	check.call(not ClassProgression.replace_sorcerer_metamagic(sorcerer, "careful_spell", "heightened_spell"), "CXM-60 Metamagic can't be replaced without a level-up opportunity")
	sorcerer.sorcerer_metamagic_replacement_available = true
	check.call(not ClassProgression.replace_sorcerer_metamagic(sorcerer, "careful_spell", "quickened_spell") and not ClassProgression.replace_sorcerer_metamagic(sorcerer, "subtle_spell", "heightened_spell") and not ClassProgression.replace_sorcerer_metamagic(sorcerer, "careful_spell", "nonsense") and sorcerer.sorcerer_metamagic_replacement_available, "CXM-60 Metamagic replacement refuses duplicates, unknown old options and unknown new options without spending the opportunity")
	check.call(ClassProgression.replace_sorcerer_metamagic(sorcerer, "careful_spell", "heightened_spell") and sorcerer.sorcerer_metamagic_choices == ["heightened_spell", "quickened_spell"] and not sorcerer.sorcerer_metamagic_replacement_available, "CXM-60 one Metamagic option is replaced once per level-up")
	var level_before := sorcerer.level
	sorcerer.level_up()
	check.call(sorcerer.sorcerer_metamagic_replacement_available and sorcerer.level == level_before + 1, "CXM-60 the next Sorcerer level-up restores one replacement")
	var saved := Character.new()
	saved.from_dict(sorcerer.to_dict())
	check.call(saved.sorcerer_metamagic_choices == sorcerer.sorcerer_metamagic_choices and saved.sorcerer_metamagic_replacement_available, "CXM-60 Metamagic choices and the replacement opportunity survive save and load")


static func run_kits(check: Callable) -> void:
	for klass in ["cleric", "paladin"]:
		var choices := ClassProgression.default_creation_choices(klass, "human")
		check.call(choices.get("holy_symbol_form", "") == "amulet", "CXM-03 %s defaults the Holy Symbol form to the first listed form" % klass)
		choices["holy_symbol_form"] = "reliquary"
		var hero := Character.new()
		hero.initialize("CXM03 " + klass, "human", klass, AbilityScores.new(), "equipment", choices)
		check.call(hero.inventory.count_item("reliquary") == 1 and hero.inventory.count_item("holy_symbol") == 0 and hero.inventory.count_item("amulet") == 0, "CXM-03 a %s who picks the Reliquary gets one and no other symbol" % klass)
		check.call(hero.inventory.has_focus_form("holy_symbol") and hero.inventory.has_spellcasting_focus(klass), "CXM-03 the chosen form counts as the Holy Symbol and as the spellcasting focus")
		var gold := Character.new()
		gold.initialize("CXM03 gold " + klass, "human", klass, AbilityScores.new(), "gold", choices)
		check.call(not gold.inventory.has_focus_form("holy_symbol"), "CXM-03 the gold option grants no Holy Symbol")
		choices["holy_symbol_form"] = "mace"
		check.call(ClassProgression.creation_choices_error(klass, "human", choices) == "Choose a starting Holy Symbol.", "CXM-03 a %s can't pick a non-symbol as the Holy Symbol" % klass)
	var cleric := Character.new()
	var cleric_choices := ClassProgression.default_creation_choices("cleric", "human")
	cleric_choices["holy_symbol_form"] = "emblem"
	cleric.initialize("CXM03 emblem", "human", "cleric", AbilityScores.new(), "equipment", cleric_choices)
	check.call(ClericRules.channel_divinity_error(cleric).is_empty() or ClericRules.channel_divinity_error(cleric) != "Channel Divinity requires a Holy Symbol.", "CXM-03 an Emblem satisfies Channel Divinity's Holy Symbol requirement")
	cleric.inventory.backpack.erase("emblem")
	check.call(ClericRules.channel_divinity_error(cleric) == "Channel Divinity requires a Holy Symbol.", "CXM-03 without any symbol form Channel Divinity is refused")

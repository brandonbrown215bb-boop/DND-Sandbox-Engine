## Shared progression UI. Choice state lives on Character, never in this panel.
class_name ClassTraining
extends VBoxContainer

signal ritual_completed(message: String)

static func has_spellbook_casting(c: Character) -> bool:
	if c == null:
		return false
	if not c.wizard_spellbook.is_empty() or c.wizard_spellbook_pending > 0:
		return true
	if c.has_feature_effect("wizard_ritual_casting") or c.has_feature_effect("wizard_memorize_spell") or c.has_feature_effect("wizard_spell_mastery") or c.has_feature_effect("wizard_signature_spells") or c.has_feature_effect("spellbook_casting"):
		return true
	var class_data := DataLoader.get_character_class(c.class_id)
	if "spellbook" in class_data.get("starting_equipment", []):
		return true
	for alt in class_data.get("starting_equipment_alternatives", []):
		if alt is Dictionary and "spellbook" in alt.get("items", []):
			return true
	return false


static func has_wild_shape(c: Character) -> bool:
	if c == null:
		return false
	if c.has_feature_effect("wild_shape"):
		return true
	for feature in c.features:
		if str(feature.get("resolver", "")) == "druid_rules" and str(feature.get("type", "")) == "active" and str(feature.get("action_cost", "")) == "bonus_action" and not str(feature.get("resource_id", "")).is_empty():
			return true
	var class_data := DataLoader.get_character_class(c.class_id)
	return not class_data.get("wild_shape_forms", []).is_empty() and DruidRules.known_form_capacity(c) > 0


static func has_relentless_rage(c: Character) -> bool:
	if c == null:
		return false
	if c.has_feature_effect("relentless_rage"):
		return true
	for feature in c.features:
		if str(feature.get("resolver", "")) == "barbarian_rules" and str(feature.get("name", "")).to_lower() == "relentless rage":
			return true
	return false


static func has_fighter_training(c: Character) -> bool:
	if c == null:
		return false
	if not c.fighter_training.is_empty():
		return true
	for feature in c.features:
		if str(feature.get("resolver", "")) == "fighter_rules":
			return true
	return false


static func has_invocations(c: Character) -> bool:
	return c != null and (c.has_feature_effect("warlock_invocations") or not c.warlock_invocations.is_empty())


static func has_mystic_arcanum(c: Character) -> bool:
	return c != null and (c.has_feature_effect("warlock_mystic_arcanum") or not c.warlock_arcanum_pending_levels.is_empty() or not c.warlock_mystic_arcanum.is_empty())


static func has_font_of_magic(c: Character) -> bool:
	return c != null and c.has_feature_effect("sorcerer_font_of_magic")


static func has_metamagic_choices(c: Character) -> bool:
	return c != null and (c.has_feature_effect("metamagic") or c.has_feature_effect("metamagic_choices")) and (c.sorcerer_metamagic_pending > 0 or c.sorcerer_metamagic_replacement_available)


static func setup_hint(c: Character) -> String:
	if c == null:
		return ""
	if has_spellbook_casting(c):
		if c.wizard_spellbook.is_empty():
			return "Record your starter spells in the spellbook, then choose your cantrips and prepared spells under Class Progression."
		if c.spell_choices_pending:
			return "Choose your cantrips and prepared spells from your recorded spellbook under Class Progression."
	if has_wild_shape(c) and DruidRules.known_form_ids(c).is_empty():
		return "Learn an eligible Beast form under Class Progression before using Wild Shape."
	return ""

func configure(c: Character, refresh: Callable, ritual_message: String = "") -> void:
	add_theme_constant_override("separation", 8)
	var title := Label.new()
	title.text = "Class Progression"
	add_child(title)
	var guidance := setup_hint(c)
	if not guidance.is_empty():
		var note := Label.new()
		note.text = guidance + (" Set this up outside combat." if GameManager.current_state == GameManager.GameState.COMBAT else "")
		note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		add_child(note)
	if has_relentless_rage(c):
		var relentless := CheckBox.new()
		relentless.text = "Use Relentless Rage when dropped to 0 HP"
		relentless.tooltip_text = "Choose before taking damage. Each attempt raises the next save DC by 5 until a rest. Turning this off skips the attempt and leaves its DC unchanged."
		relentless.button_pressed = c.barbarian_relentless_rage_enabled
		relentless.toggled.connect(func(enabled: bool): c.barbarian_relentless_rage_enabled = enabled)
		add_child(relentless)
	var subclass := DataLoader.get_subclass(c.subclass_id)
	if not subclass.is_empty():
		var label := Label.new()
		label.text = "Subclass: %s" % subclass["name"]
		add_child(label)
	if GameManager.current_state == GameManager.GameState.COMBAT:
		return
	_build_permanent_level(c, refresh)
	_build_multiclass_panel(c, refresh)
	_build_species_summary(c)
	_build_source_equipment(c, refresh)
	_build_wild_shape_form_choices(c, refresh)
	var available := DataLoader.get_subclasses_for_class(c.class_id)
	if c.subclass_id.is_empty() and c.get_class_level(c.class_id) >= int(DataLoader.get_character_class(c.class_id).get("subclass_level", 3)) and not available.is_empty():
		var row := HBoxContainer.new()
		add_child(row)
		var options := OptionButton.new()
		for choice in available:
			options.add_item(str(choice["name"]))
		row.add_child(options)
		var button := Button.new()
		button.text = "Choose subclass"
		button.pressed.connect(func():
			if ClassProgression.choose_subclass(c, str(available[options.selected]["id"])):
				refresh.call()
		)
		row.add_child(button)
	if not has_fighter_training(c) and c.has_feature_effect("weapon_mastery"):
		_build_weapon_mastery(c, refresh)
	for feature_id in ClassProgression.pending_feature_choices(c):
		_build_feature_choice(c, feature_id, refresh)
	for feature_id in ClassProgression.feature_choice_ids(c):
		if c.feature_choices.has(feature_id):
			_build_feature_choice_replacement(c, feature_id, refresh)
	for feature_id in ClassProgression.pending_skill_choices(c):
		_build_skill_choice(c, feature_id, refresh)
	for feature_id in ClassProgression.pending_skill_expertise_choices(c):
		_build_skill_expertise_choice(c, feature_id, refresh)
	for feature_id in ClassProgression.pending_epic_boon_choices(c):
		_build_epic_boon_choice(c, feature_id, refresh)
	if has_spellbook_casting(c):
		_build_wizard_spellbook(c, refresh)
		_build_school_spellbook(c, refresh)
		_build_wizard_mastery_choices(c, refresh)
		_build_wizard_signature_choices(c, refresh)
		_build_wizard_spell_copy(c, refresh)
	for feature in c.features:
		if not feature.has("activation_seconds"):
			continue
		var timed_feature: Dictionary = feature
		var activate := Button.new()
		activate.text = "%s (%d seconds)" % [str(feature.name), int(feature.activation_seconds)]
		var availability := ClassFeature.availability(c, feature)
		activate.disabled = not availability.available
		activate.tooltip_text = str(feature.get("description", "")) if availability.available else str(availability.reason)
		activate.pressed.connect(func():
			var result := ClassFeature.execute(c, timed_feature)
			if result.get("success", false):
				var results: Array = result.get("results", [])
				ritual_completed.emit(str(results[0].get("message", result.message)) if not results.is_empty() else str(result.message))
				refresh.call()
		)
		add_child(activate)
	_build_rituals(c, refresh, ritual_message)
	if has_invocations(c):
		_build_warlock_invocations(c, refresh)
	if WarlockRules.has_invocation(c, "pact_of_the_tome"):
		_build_book_of_shadows(c, refresh)
	if has_mystic_arcanum(c):
		_build_warlock_arcanum(c, refresh)
	if has_font_of_magic(c):
		_build_sorcerer_font_of_magic(c, refresh)
	if has_metamagic_choices(c):
		_build_sorcerer_metamagic(c, refresh)
	for source in SpellRepertoireRules.sources(c):
		_build_repertoire(c, source, refresh)
	if not c.get_spellcasting_feature_id().is_empty() and not SpellRepertoireRules.owns_feature(c, c.get_spellcasting_feature_id()):
		_build_spell_selection(c, refresh)
	_build_feat_spell_replacements(c, refresh)
	var pending := ClassProgression.pending_improvements(c)
	if pending.is_empty():
		return
	var status := Label.new()
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(status)
	var row := HBoxContainer.new()
	add_child(row)
	var first := OptionButton.new()
	var second := OptionButton.new()
	for ability in AbilityScores.ABILITIES:
		first.add_item(ability)
		second.add_item(ability)
	first.tooltip_text = "Same ability twice gives +2. Different abilities give +1 each. Maximum 20."
	row.add_child(first)
	row.add_child(second)
	var button := Button.new()
	button.text = "Apply +1 each (%d pending)" % pending.size()
	button.pressed.connect(func():
		if ClassProgression.improve_scores(c, AbilityScores.ABILITIES[first.selected], AbilityScores.ABILITIES[second.selected]):
			refresh.call()
		else:
			status.text = "Choose abilities that will stay at 20 or below. Your improvement is still available."
	)
	row.add_child(button)
	_build_level_feat_choice(c, status, refresh)


## Batch 051: an Ability Score Improvement can be taken as a feat you qualify for
## (SRD 5.2.1 class ASI features; prerequisites and categories per p.87).
func _build_level_feat_choice(c: Character, status: Label, refresh: Callable) -> void:
	var options := FeatRules.options(c, "")
	if options.is_empty():
		return
	var row := HBoxContainer.new()
	row.name = "LevelFeatRow"
	add_child(row)
	var picker := OptionButton.new()
	picker.name = "LevelFeatPicker"
	for id in options:
		picker.add_item(FeatRules.label(id))
		picker.set_item_metadata(picker.item_count - 1, id)
	row.add_child(picker)
	# G4 / CXM-60: a feat with proficiency_choices or spell_choices shows pickers.
	var picks_box := VBoxContainer.new()
	picks_box.name = "LevelFeatProficiencies"
	add_child(picks_box)
	var build_picks := func():
		for child in picks_box.get_children():
			picks_box.remove_child(child)
			child.queue_free()
		var sel := FeatRules.selection(str(picker.get_item_metadata(picker.selected)))
		var feat_data := DataLoader.get_feat(str(sel.feat_id))
		var choice: Dictionary = feat_data.get("proficiency_choices", {})
		for index in int(choice.get("pick", 0)):
			var selector := OptionButton.new()
			selector.name = "LevelFeatProficiency%d" % (index + 1)
			selector.add_item("Choose a skill or tool")
			selector.set_item_metadata(0, "")
			for value in choice.get("skills", []) + choice.get("tools", []):
				var is_skill: bool = value in choice.get("skills", [])
				selector.add_item(str(value) if is_skill else str(DataLoader.get_item(str(value)).get("name", value)))
				selector.set_item_metadata(selector.item_count - 1, str(value))
				if str(value) in (c.skill_proficiencies if is_skill else c.tool_proficiencies): selector.set_item_disabled(selector.item_count - 1, true)
			picks_box.add_child(selector)
		var spell_choice: Dictionary = feat_data.get("spell_choices", {})
		if not spell_choice.is_empty():
			var ability_sel := OptionButton.new()
			ability_sel.name = "LevelFeatAbility"
			ability_sel.add_item("Choose spellcasting ability")
			ability_sel.set_item_metadata(0, "")
			for ability in spell_choice.get("abilities", []):
				ability_sel.add_item(str(ability))
				ability_sel.set_item_metadata(ability_sel.item_count - 1, str(ability))
			picks_box.add_child(ability_sel)
			var c_opts := FeatRules.spell_options(str(sel.feat_id), str(sel.parameter), true, true)
			for index in int(spell_choice.get("cantrips", 0)):
				var selector := OptionButton.new()
				selector.name = "LevelFeatCantrip%d" % (index + 1)
				selector.add_item("Choose cantrip %d" % (index + 1))
				selector.set_item_metadata(0, "")
				for sid in c_opts:
					selector.add_item(str(DataLoader.get_spell(sid).get("name", sid)))
					selector.set_item_metadata(selector.item_count - 1, sid)
				picks_box.add_child(selector)
			var s_opts := FeatRules.spell_options(str(sel.feat_id), str(sel.parameter), false, true)
			var max_lvl := int(spell_choice.get("maximum_spell_level", 1))
			for index in int(spell_choice.get("spells", 0)):
				var selector := OptionButton.new()
				selector.name = "LevelFeatSpell%d" % (index + 1)
				selector.add_item("Choose level-%d spell %d" % [max_lvl, index + 1])
				selector.set_item_metadata(0, "")
				for sid in s_opts:
					selector.add_item(str(DataLoader.get_spell(sid).get("name", sid)))
					selector.set_item_metadata(selector.item_count - 1, sid)
				picks_box.add_child(selector)
	build_picks.call()
	picker.item_selected.connect(func(_index: int): build_picks.call())
	var take := Button.new()
	take.name = "LevelFeatTake"
	take.text = "Take feat instead"
	take.pressed.connect(func():
		var chosen := str(picker.get_item_metadata(picker.selected))
		var sel := FeatRules.selection(chosen)
		var feat_data := DataLoader.get_feat(str(sel.feat_id))
		var choice: Dictionary = feat_data.get("proficiency_choices", {})
		var spell_choice: Dictionary = feat_data.get("spell_choices", {})
		var picks := {}
		if not choice.is_empty():
			picks["skills"] = []
			picks["tools"] = []
			for index in int(choice.get("pick", 0)):
				var selector := picks_box.get_node_or_null("LevelFeatProficiency%d" % (index + 1)) as OptionButton
				var value := str(selector.get_item_metadata(selector.selected)) if selector != null and selector.selected >= 0 else ""
				if value.is_empty():
					status.text = "Choose %d skills or tools for %s. Your improvement is still available." % [int(choice.pick), FeatRules.label(chosen)]
					return
				picks["skills" if value in choice.get("skills", []) else "tools"].append(value)
		if not spell_choice.is_empty():
			var ability_sel := picks_box.get_node_or_null("LevelFeatAbility") as OptionButton
			picks["ability"] = str(ability_sel.get_item_metadata(ability_sel.selected)) if ability_sel != null and ability_sel.selected >= 0 else ""
			var cantrips: Array = []
			for index in int(spell_choice.get("cantrips", 0)):
				var selector := picks_box.get_node_or_null("LevelFeatCantrip%d" % (index + 1)) as OptionButton
				cantrips.append(str(selector.get_item_metadata(selector.selected)) if selector != null and selector.selected >= 0 else "")
			var spells: Array = []
			for index in int(spell_choice.get("spells", 0)):
				var selector := picks_box.get_node_or_null("LevelFeatSpell%d" % (index + 1)) as OptionButton
				spells.append(str(selector.get_item_metadata(selector.selected)) if selector != null and selector.selected >= 0 else "")
			picks["cantrips"] = cantrips
			picks["spells"] = spells
		var result := FeatRules.choose_level_feat(c, chosen, picks)
		if result.success:
			refresh.call()
		else:
			status.text = "%s Your improvement is still available." % result.message
	)
	row.add_child(take)


func _build_feat_spell_replacements(c: Character, refresh: Callable) -> void:
	if c == null or c.feat_spell_choices.is_empty():
		return
	for instance in c.feat_spell_choices:
		var inst_key := str(instance)
		var record: Variant = c.feat_spell_choices[instance]
		if not record is Dictionary: continue
		var feat_id := str(record.get("feat_id", ""))
		var parameter := str(record.get("parameter", ""))
		var feat_label := FeatRules.label(feat_id + ("|" + parameter if not parameter.is_empty() else ""))
		var spell_names: Array[String] = []
		var owned_ids: Array[String] = []
		for sid in record.get("cantrips", []) + record.get("spells", []):
			owned_ids.append(str(sid))
			spell_names.append(str(DataLoader.get_spell(str(sid)).get("name", sid)))
		var summary := Label.new()
		summary.name = "FeatSpellSummary_%s" % inst_key
		summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		summary.text = "%s (%s): %s" % [feat_label, str(record.get("ability", "")), ", ".join(spell_names)]
		add_child(summary)
		if not FeatRules.can_replace_spell(c, inst_key) or owned_ids.is_empty():
			continue
		var row := HBoxContainer.new()
		row.name = "FeatSpellReplaceRow_%s" % inst_key
		add_child(row)
		var old_sel := OptionButton.new()
		old_sel.name = "FeatSpellReplaceOld_%s" % inst_key
		for sid in owned_ids:
			old_sel.add_item(str(DataLoader.get_spell(sid).get("name", sid)))
			old_sel.set_item_metadata(old_sel.item_count - 1, sid)
		row.add_child(old_sel)
		var new_sel := OptionButton.new()
		new_sel.name = "FeatSpellReplaceNew_%s" % inst_key
		row.add_child(new_sel)
		var fill_new := func(old_idx: int) -> void:
			new_sel.clear()
			if old_idx < 0 or old_idx >= old_sel.item_count: return
			var old_id := str(old_sel.get_item_metadata(old_idx))
			var is_cantrip: bool = old_id in record.get("cantrips", [])
			for candidate_id in FeatRules.spell_options(feat_id, parameter, is_cantrip, true):
				if candidate_id in owned_ids: continue
				new_sel.add_item(str(DataLoader.get_spell(candidate_id).get("name", candidate_id)))
				new_sel.set_item_metadata(new_sel.item_count - 1, candidate_id)
		old_sel.item_selected.connect(fill_new)
		fill_new.call(old_sel.selected)
		var replace_btn := Button.new()
		replace_btn.name = "FeatSpellReplaceBtn_%s" % inst_key
		replace_btn.text = "Replace %s spell" % feat_label
		replace_btn.disabled = new_sel.item_count == 0
		replace_btn.pressed.connect(func():
			if old_sel.selected < 0 or new_sel.selected < 0: return
			var old_id := str(old_sel.get_item_metadata(old_sel.selected))
			var new_id := str(new_sel.get_item_metadata(new_sel.selected))
			if FeatRules.replace_spell(c, inst_key, old_id, new_id):
				refresh.call()
		)
		row.add_child(replace_btn)


func _build_wild_shape_form_choices(c: Character, refresh: Callable) -> void:
	if not has_wild_shape(c):
		return
	var known := DruidRules.known_form_ids(c)
	var capacity := DruidRules.known_form_capacity(c)
	var heading := Label.new()
	heading.text = "Wild Shape Forms: %d/%d known" % [known.size(), capacity]
	add_child(heading)
	var eligible := DruidRules.eligible_form_options(c)
	if DruidRules.pending_known_form_count(c) > 0:
		var learn_row := HBoxContainer.new()
		add_child(learn_row)
		var form_selector := OptionButton.new()
		for form in eligible:
			var id := str(form.get("id", ""))
			if id in known:
				continue
			form_selector.add_item(str(form.get("name", id)))
			form_selector.set_item_metadata(form_selector.item_count - 1, id)
		learn_row.add_child(form_selector)
		var learn_button := Button.new()
		learn_button.text = "Learn Beast form (%d remaining)" % DruidRules.pending_known_form_count(c)
		learn_button.pressed.connect(func():
			if form_selector.selected >= 0 and DruidRules.learn_form(c, str(form_selector.get_item_metadata(form_selector.selected))):
				refresh.call()
		)
		learn_row.add_child(learn_button)
	if int(c.feature_uses.get(DruidRules.FORM_REPLACEMENT_RESOURCE_ID, 0)) <= 0 or known.is_empty():
		return
	var replace_row := HBoxContainer.new()
	add_child(replace_row)
	var old_selector := OptionButton.new()
	for id in known:
		var form := DruidRules.form_data(id)
		old_selector.add_item(str(form.get("name", id)))
		old_selector.set_item_metadata(old_selector.item_count - 1, id)
	replace_row.add_child(old_selector)
	var new_selector := OptionButton.new()
	for form in eligible:
		var id := str(form.get("id", ""))
		if id in known:
			continue
		new_selector.add_item(str(form.get("name", id)))
		new_selector.set_item_metadata(new_selector.item_count - 1, id)
	replace_row.add_child(new_selector)
	var replace_button := Button.new()
	replace_button.text = "Replace one form after Long Rest"
	replace_button.pressed.connect(func():
		if old_selector.selected < 0 or new_selector.selected < 0:
			return
		var old_id := str(old_selector.get_item_metadata(old_selector.selected))
		var new_id := str(new_selector.get_item_metadata(new_selector.selected))
		if DruidRules.replace_known_form(c, old_id, new_id):
			refresh.call()
	)
	replace_row.add_child(replace_button)


func _build_skill_choice(c: Character, feature_id: String, refresh: Callable) -> void:
	var feature := c.get_feature(feature_id)
	var effect: Dictionary = {}
	for candidate in feature.get("effects", []):
		if candidate.get("type", "") == "skill_proficiency_choice":
			effect = candidate
	var options: Array = effect.get("options", [])
	var count := int(effect.get("count", 1))
	var title := Label.new()
	title.text = "%s: choose %d skill%s" % [feature.get("name", "Skill Proficiency"), count, "s" if count != 1 else ""]
	add_child(title)
	var row := HBoxContainer.new()
	add_child(row)
	var selectors: Array[OptionButton] = []	
	for index in count:
		var selected := OptionButton.new()
		for skill in options:
			if skill not in c.skill_proficiencies:
				selected.add_item(str(skill))
		row.add_child(selected)
		selectors.append(selected)
	var button := Button.new()
	button.text = "Choose skill"
	button.pressed.connect(func():
		var skills: Array[String] = []
		for selected in selectors:
			if selected.selected < 0:
				return
			skills.append(selected.get_item_text(selected.selected))
		if ClassProgression.choose_skill_proficiency(c, feature_id, skills):
			refresh.call()
	)
	row.add_child(button)


func _build_skill_expertise_choice(c: Character, feature_id: String, refresh: Callable) -> void:
	var feature := c.get_feature(feature_id)
	var count := 2
	var allowed_skills: Array = []
	for effect in feature.get("effects", []):
		if effect.get("type", "") == "skill_expertise_choice":
			count = int(effect.get("count", 2))
			allowed_skills = effect.get("allowed_skills", [])
	var title := Label.new()
	title.text = "%s: choose %d proficient skill%s" % [feature.get("name", "Expertise"), count, "s" if count != 1 else ""]
	add_child(title)
	var already_expert: Array = []
	for choice_id in ClassProgression.skill_expertise_choice_ids(c):
		already_expert.append_array(c.feature_choices.get(choice_id, []))
	var available: Array[String] = []
	for skill in c.skill_proficiencies:
		if skill not in already_expert and (allowed_skills.is_empty() or skill in allowed_skills):
			available.append(skill)
	var row := HBoxContainer.new()
	add_child(row)
	var selectors: Array[OptionButton] = []
	for index in count:
		var selected := OptionButton.new()
		for skill in available:
			selected.add_item(skill)
		row.add_child(selected)
		selectors.append(selected)
	var button := Button.new()
	button.text = "Choose expertise"
	button.pressed.connect(func():
		var skills: Array[String] = []
		for selected in selectors:
			if selected.selected < 0:
				return
			skills.append(selected.get_item_text(selected.selected))
		if ClassProgression.choose_skill_expertise(c, feature_id, skills):
			refresh.call()
	)
	row.add_child(button)


func _build_epic_boon_choice(c: Character, feature_id: String, refresh: Callable) -> void:
	var feature := c.get_feature(feature_id)
	var options: Array = []
	var abilities_by_option: Dictionary = {}
	for effect in feature.get("effects", []):
		if effect.get("type", "") == "epic_boon_choice":
			options = effect.get("options", [])
			abilities_by_option = effect.get("ability_scores_by_option", {})
	var row := HBoxContainer.new()
	add_child(row)
	var boon := OptionButton.new()
	var labels := {"combat_prowess": "Boon of Combat Prowess", "irresistible_offense": "Boon of Irresistible Offense", "spell_recall": "Boon of Spell Recall"}
	for option in options:
		boon.add_item(str(labels.get(option, option)))
		boon.set_item_metadata(boon.item_count - 1, option)
	row.add_child(boon)
	var ability := OptionButton.new()
	var add_ability_options := func(selected_boon: String) -> void:
		ability.clear()
		var required: Array = abilities_by_option.get(selected_boon, [])
		for score in AbilityScores.ABILITIES:
			if c.ability_scores.get_permanent_score(score) < 30 and (required.is_empty() or score in required):
				ability.add_item(score)
	add_ability_options.call(str(boon.get_item_metadata(boon.selected)) if boon.selected >= 0 else "")
	boon.item_selected.connect(func(index: int): add_ability_options.call(str(boon.get_item_metadata(index))))
	row.add_child(ability)
	var button := Button.new()
	button.text = "%s: choose a boon" % feature.get("name", "Epic Boon")
	button.pressed.connect(func():
		if boon.selected < 0 or ability.selected < 0:
			return
		if ClassProgression.choose_epic_boon(c, feature_id, str(boon.get_item_metadata(boon.selected)), ability.get_item_text(ability.selected)):
			refresh.call()
	)
	row.add_child(button)


func _build_weapon_mastery(c: Character, refresh: Callable) -> void:
	var choices: Array = c.weapon_masteries
	var weapons := FighterRules.eligible_mastery_weapons(c)
	var capacity := c.get_weapon_mastery_capacity()
	var summary := Label.new()
	summary.text = "Weapon Mastery: %d/%d selected%s" % [choices.size(), capacity, " — " + ", ".join(choices) if not choices.is_empty() else ""]
	summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(summary)
	var swap_count := int(c.feature_uses.get("weapon_mastery_swaps", 0))
	if swap_count > 0:
		for index in choices.size():
			var row := HBoxContainer.new()
			add_child(row)
			var selected := OptionButton.new()
			for weapon_id in weapons:
				selected.add_item(str(DataLoader.get_item(weapon_id).get("name", weapon_id)))
				selected.set_item_metadata(selected.item_count - 1, weapon_id)
			selected.select(maxi(0, weapons.find(str(choices[index]))))
			row.add_child(selected)
			var button := Button.new()
			button.text = "Replace mastery"
			button.pressed.connect(func():
				var weapon_id := str(selected.get_item_metadata(selected.selected))
				if FighterRules.choose_mastery(c, weapon_id, index):
					refresh.call()
			)
			row.add_child(button)
	if choices.size() < capacity:
		var row := HBoxContainer.new()
		add_child(row)
		var selected := OptionButton.new()
		for weapon_id in weapons:
			if weapon_id in choices:
				continue
			selected.add_item(str(DataLoader.get_item(weapon_id).get("name", weapon_id)))
			selected.set_item_metadata(selected.item_count - 1, weapon_id)
		row.add_child(selected)
		var button := Button.new()
		button.text = "Train a weapon"
		button.pressed.connect(func():
			if selected.selected >= 0 and FighterRules.choose_mastery(c, str(selected.get_item_metadata(selected.selected))):
				refresh.call()
		)
		row.add_child(button)


func _build_repertoire(c: Character, source: Dictionary, refresh: Callable) -> void:
	var heading := Label.new()
	heading.text = "%s spells (%s): %d cantrips, %d prepared" % [source.name, source.get("ability", ""), SpellRepertoireRules.capacity(source, "cantrips"), SpellRepertoireRules.capacity(source, "prepared_spells")]
	add_child(heading)
	if not SpellRepertoireRules.can_edit(c, source): return
	var selectors: Array[OptionButton] = []
	for cantrips in [true, false]:
		var options := SpellRepertoireRules.options(source, cantrips)
		var count := mini(SpellRepertoireRules.capacity(source, "cantrips" if cantrips else "prepared_spells"), options.size())
		var old: Array = c.feature_choices.get(source.id, []).filter(func(id): return id in options)
		var used: Array[String] = []
		for id in old:
			used.append(str(id))
		for index in count:
			var selector := OptionButton.new()
			selector.set_meta("repertoire_source", source.id)
			for id in options:
				selector.add_item(str(DataLoader.get_spell(id).get("name", id)))
				selector.set_item_metadata(selector.item_count - 1, id)
			var default_idx := 0
			if index < old.size():
				default_idx = options.find(old[index])
			else:
				for opt_i in options.size():
					if options[opt_i] not in used:
						default_idx = opt_i
						used.append(options[opt_i])
						break
			selector.select(default_idx)
			add_child(selector)
			selectors.append(selector)
	var status := Label.new()
	add_child(status)
	var button := Button.new()
	button.text = "Choose %s spells" % source.name
	button.set_meta("repertoire_source", source.id)
	button.pressed.connect(func():
		var ids: Array[String] = []
		for selector in selectors:
			if selector.selected < 0: return
			ids.append(str(selector.get_item_metadata(selector.selected)))
		if SpellRepertoireRules.choose(c, str(source.id), ids, source): refresh.call()
		else: status.text = "These spells are unavailable or outside this source's replacement allowance."
	)
	add_child(button)


func _build_spell_selection(c: Character, refresh: Callable) -> void:
	var feature_id := c.get_spellcasting_feature_id()
	var old_choices: Array = c.feature_choices.get(feature_id, [])
	var cantrip_options := c.get_spell_option_ids(true)
	var spell_options := c.get_spell_option_ids(false)
	var cantrip_count := c.get_spellcasting_capacity("cantrips")
	var prepared_count := c.get_spellcasting_capacity("prepared_spells")
	var heading := Label.new()
	heading.text = "Spells: %d/%d cantrips, %d/%d prepared" % [
		old_choices.filter(func(id): return int(DataLoader.get_spell(str(id)).get("level", -1)) == 0).size(),
		cantrip_count,
		old_choices.size() - old_choices.filter(func(id): return int(DataLoader.get_spell(str(id)).get("level", -1)) == 0).size(),
		prepared_count,
	]
	add_child(heading)
	if not c.spell_choices_pending:
		return
	var selected_ids: Array[String] = []
	var selectors: Array[OptionButton] = []
	for slot_kind in ["Cantrip", "Prepared"]:
		var count := cantrip_count if slot_kind == "Cantrip" else prepared_count
		var options: Array[String] = cantrip_options if slot_kind == "Cantrip" else spell_options
		if options.size() < count:
			var note := Label.new()
			note.text = "%d %s choice(s) remain pending until more eligible spells are available." % [count - options.size(), slot_kind.to_lower()]
			note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			add_child(note)
		for index in mini(count, options.size()):
			var row := HBoxContainer.new()
			add_child(row)
			var label := Label.new()
			label.text = "%s %d" % [slot_kind, index + 1]
			label.custom_minimum_size.x = 92
			row.add_child(label)
			var selector := OptionButton.new()
			selector.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			for spell_id in options:
				var spell: Dictionary = DataLoader.get_spell(spell_id)
				var available := SpellSupport.is_available(spell)
				selector.add_item(str(spell.get("name", spell_id)) + ("" if available else " [Unavailable]"))
				selector.set_item_metadata(selector.item_count - 1, spell_id)
				selector.set_item_disabled(selector.item_count - 1, not available)
				if not available:
					selector.get_popup().set_item_tooltip(selector.item_count - 1, SpellSupport.availability(spell)["reason"])
			row.add_child(selector)
			var previous_spell := ""
			for spell_id in old_choices:
				var spell: Dictionary = DataLoader.get_spell(str(spell_id))
				var is_cantrip := int(spell.get("level", -1)) == 0
				if is_cantrip != (slot_kind == "Cantrip") or spell_id in selected_ids or spell_id not in options:
					continue
				previous_spell = str(spell_id)
				break
			if previous_spell.is_empty():
				for spell_id in options:
					if spell_id not in selected_ids and SpellSupport.is_available(DataLoader.get_spell(spell_id)):
						previous_spell = spell_id
						break
			if not previous_spell.is_empty():
				selector.select(options.find(previous_spell))
				selected_ids.append(previous_spell)
			selectors.append(selector)
	var status := Label.new()
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(status)
	var button := Button.new()
	button.text = "Memorize one spell after Short Rest" if (c.has_feature_effect("wizard_memorize_spell") or has_spellbook_casting(c)) and c.wizard_memorize_spell_pending else (("Prepare spells after Long Rest" if int(c.get_feature_effect("spellcasting").get("replacement_count", 1)) > 1 else "Replace one spell after Long Rest") if c.spell_preparation_rest_open else "Choose spells")
	button.pressed.connect(func():
		var choices: Array[String] = []
		for selector in selectors:
			if selector.selected < 0:
				status.text = "Select a spell in every row."
				return
			choices.append(str(selector.get_item_metadata(selector.selected)))
		if ClassProgression.choose_spell_selection(c, choices):
			refresh.call()
		else:
			status.text = "The selected spell list is invalid or changes too many existing spells."
	)
	add_child(button)


func _build_wizard_spellbook(c: Character, refresh: Callable) -> void:
	var known := Label.new()
	var names: Array[String] = []
	for spell_id in c.wizard_spellbook:
		names.append(str(DataLoader.get_spell(spell_id).get("name", spell_id)))
	known.text = "Spellbook: %d recorded%s" % [c.wizard_spellbook.size(), " — " + ", ".join(names) if not names.is_empty() else ""]
	known.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(known)
	if c.wizard_spellbook_pending <= 0:
		return
	var eligible: Array[String] = []
	for spell in DataLoader.get_castable_spell_list_options(c.get_spell_list_ids()):
		var id := str(spell.get("id", ""))
		var spell_level := int(spell.get("level", -1))
		if spell_level > 0 and spell_level <= c.get_max_spell_slot_level() and id not in c.wizard_spellbook:
			eligible.append(id)
	var selectors: Array[OptionButton] = []
	if eligible.size() < c.wizard_spellbook_pending:
		var note := Label.new()
		note.text = "%d spellbook choices remain pending until more eligible Wizard spells are available. You can prepare recorded spells now." % (c.wizard_spellbook_pending - eligible.size())
		note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		add_child(note)
	for index in mini(c.wizard_spellbook_pending, eligible.size()):
		var row := HBoxContainer.new()
		add_child(row)
		var label := Label.new()
		label.text = "Learn Wizard spell %d" % (index + 1)
		label.custom_minimum_size.x = 150
		row.add_child(label)
		var selector := OptionButton.new()
		selector.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		for id in eligible:
			selector.add_item(str(DataLoader.get_spell(id).get("name", id)))
			selector.set_item_metadata(selector.item_count - 1, id)
		selector.select(index)
		row.add_child(selector)
		selectors.append(selector)
	var status := Label.new()
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(status)
	var learn := Button.new()
	learn.text = "Record %d spell%s in spellbook" % [selectors.size(), "s" if selectors.size() != 1 else ""]
	learn.disabled = selectors.is_empty()
	learn.pressed.connect(func():
		var choices: Array[String] = []
		for selector in selectors:
			if selector.selected < 0:
				status.text = "Select a spell in each row."
				return
			choices.append(str(selector.get_item_metadata(selector.selected)))
		if ClassProgression.choose_wizard_spellbook(c, choices):
			refresh.call()
		else:
			status.text = "Choose distinct Wizard spells no higher than your current spell level."
	)
	add_child(learn)


## spellbook_school_grant picks (Abjuration/Divination/Evocation Savant).
func _build_school_spellbook(c: Character, refresh: Callable) -> void:
	var owed := ClassProgression.school_spellbook_pending(c)
	if owed.is_empty() or int(owed.pending) <= 0:
		return
	var eligible := ClassProgression.school_spellbook_options(c)
	var school := str(owed.school).capitalize()
	var note := Label.new()
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.text = "%d free %s spell%s for your spellbook (first picks up to level %d)." % [int(owed.pending), school, "s" if int(owed.pending) != 1 else "", int(owed.initial_max_level)]
	if eligible.is_empty():
		note.text += " No eligible %s spells are available yet." % school
	add_child(note)
	var selectors: Array[OptionButton] = []
	for index in mini(int(owed.pending), eligible.size()):
		var row := HBoxContainer.new()
		add_child(row)
		var label := Label.new()
		label.text = "Free %s spell %d" % [school, index + 1]
		label.custom_minimum_size.x = 150
		row.add_child(label)
		var selector := OptionButton.new()
		selector.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		for id in eligible:
			var spell := DataLoader.get_spell(id)
			selector.add_item("%s (level %d)" % [str(spell.get("name", id)), int(spell.get("level", 0))])
			selector.set_item_metadata(selector.item_count - 1, id)
		selector.select(index)
		row.add_child(selector)
		selectors.append(selector)
	var status := Label.new()
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(status)
	var learn := Button.new()
	learn.text = "Record free %s spell%s" % [school, "s" if selectors.size() != 1 else ""]
	learn.disabled = selectors.is_empty()
	learn.pressed.connect(func():
		var choices: Array[String] = []
		for selector in selectors:
			choices.append(str(selector.get_item_metadata(selector.selected)))
		if ClassProgression.choose_school_spellbook(c, choices):
			refresh.call()
		else:
			status.text = "Choose distinct %s spells; only spells from your newest slot levels may go above level %d." % [school, int(owed.initial_max_level)]
	)
	add_child(learn)


func _build_wizard_mastery_choices(c: Character, refresh: Callable) -> void:
	if not c.has_feature_effect("wizard_spell_mastery"):
		return
	for spell_level in [1, 2]:
		var selected_spell_level: int = int(spell_level)
		var key := str(spell_level)
		var replacing := c.wizard_spell_mastery.has(key)
		if replacing and not c.wizard_mastery_replacement_available:
			continue
		var options := ClassProgression.wizard_spellbook_feature_options(c, spell_level)
		if replacing:
			options.erase(str(c.wizard_spell_mastery[key]))
		if options.is_empty():
			continue
		var row := HBoxContainer.new()
		add_child(row)
		var selector := OptionButton.new()
		for spell_id in options:
			selector.add_item(str(DataLoader.get_spell(spell_id).get("name", spell_id)))
			selector.set_item_metadata(selector.item_count - 1, spell_id)
		row.add_child(selector)
		var status := Label.new()
		row.add_child(status)
		var button := Button.new()
		button.text = ("Replace level %d Spell Mastery after Long Rest" if replacing else "Choose level %d Spell Mastery") % selected_spell_level
		button.pressed.connect(func():
			if selector.selected >= 0 and ClassProgression.choose_wizard_spell_mastery(c, selected_spell_level, str(selector.get_item_metadata(selector.selected))):
				refresh.call()
			else:
				status.text = "Choose an eligible spell from the spellbook."
		)
		row.add_child(button)


func _build_wizard_signature_choices(c: Character, refresh: Callable) -> void:
	if not c.has_feature_effect("wizard_signature_spells") or not c.wizard_signature_spells.is_empty():
		return
	var options := ClassProgression.wizard_spellbook_feature_options(c, 3, false)
	if options.size() < 2:
		return
	var selectors: Array[OptionButton] = []
	for index in 2:
		var row := HBoxContainer.new()
		add_child(row)
		var label := Label.new()
		label.text = "Signature Spell %d" % (index + 1)
		row.add_child(label)
		var selector := OptionButton.new()
		for spell_id in options:
			selector.add_item(str(DataLoader.get_spell(spell_id).get("name", spell_id)))
			selector.set_item_metadata(selector.item_count - 1, spell_id)
		row.add_child(selector)
		selectors.append(selector)
	var status := Label.new()
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(status)
	var button := Button.new()
	button.text = "Choose Signature Spells"
	button.pressed.connect(func():
		if selectors.any(func(selector): return selector.selected < 0):
			status.text = "Choose two level 3 action spells from your spellbook."
			return
		var selected: Array[String] = []
		for selector in selectors:
			selected.append(str(selector.get_item_metadata(selector.selected)))
		if ClassProgression.choose_wizard_signature_spells(c, selected):
			refresh.call()
		else:
			status.text = "Choose two distinct level 3 action spells from your spellbook."
	)
	add_child(button)


func _build_wizard_spell_copy(c: Character, refresh: Callable) -> void:
	if not has_spellbook_casting(c) or not ClassProgression.can_read_wizard_spellbook(c) or GameManager.current_state == GameManager.GameState.COMBAT:
		return
	var sources: Array[Character] = []
	for member in PartyManager.get_active_party_members():
		var source: Character = member.get("character")
		if source != null and source != c and has_spellbook_casting(source) and ClassProgression.can_read_wizard_spellbook(source):
			sources.append(source)
	if sources.is_empty():
		return
	var row := HBoxContainer.new()
	add_child(row)
	var source_selector := OptionButton.new()
	for source in sources:
		source_selector.add_item(source.character_name)
		source_selector.set_item_metadata(source_selector.item_count - 1, source.character_id)
	row.add_child(source_selector)
	var spell_selector := OptionButton.new()
	spell_selector.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spell_selector)
	var fill_spells := func(source_index: int) -> void:
		spell_selector.clear()
		if source_index < 0 or source_index >= sources.size():
			return
		var source: Character = sources[source_index]
		for id in source.wizard_spellbook:
			var spell := DataLoader.get_spell(id)
			if id in c.wizard_spellbook or int(spell.get("level", 0)) < 1 or int(spell.get("level", 0)) > c.get_max_spell_slot_level() or id not in c.get_spell_list_ids():
				continue
			spell_selector.add_item("%s (%d gp, %d hours)" % [spell.get("name", id), 50 * int(spell.get("level", 0)), 2 * int(spell.get("level", 0))])
			spell_selector.set_item_metadata(spell_selector.item_count - 1, id)
	source_selector.item_selected.connect(fill_spells)
	fill_spells.call(source_selector.selected)
	var status := Label.new()
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(status)
	var copy := Button.new()
	copy.text = "Copy spell from party spellbook (spends GP & hours)"
	copy.tooltip_text = "Transcribes the selected spell into your spellbook for 50 gp and 2 campaign hours per spell level."
	copy.pressed.connect(func():
		if source_selector.selected < 0 or spell_selector.selected < 0:
			status.text = "Choose a source Wizard and a spell you do not know."
			return
		var source: Character = sources[source_selector.selected]
		var result := ClassProgression.copy_wizard_spell(c, source, str(spell_selector.get_item_metadata(spell_selector.selected)))
		status.text = str(result.get("message", "Spell copy failed."))
		if result.get("success", false):
			refresh.call()
	)
	add_child(copy)


func _build_rituals(c: Character, _refresh: Callable, ritual_message: String = "") -> void:
	var rituals: Array = []
	for choice in SpellPermissionRules.ritual_choices(c):
		var perm: Dictionary = choice.get("permission", {})
		if str(perm.get("source_id", "")) == "wizard_ritual_adept" and not ClassProgression.can_read_wizard_spellbook(c):
			continue
		rituals.append(choice)
	for spell_id in ClassProgression.book_of_shadows_rituals(c):
		var perm := ClassProgression.book_of_shadows_permission(c, spell_id)
		if not perm.is_empty():
			rituals.append({"spell_id": spell_id, "permission": perm})
	if rituals.is_empty():
		return
	var title := Label.new()
	title.text = "Rituals (10 extra minutes; no spell slot)"
	add_child(title)
	var status := Label.new()
	status.name = "RitualStatus"
	status.text = ritual_message
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(status)
	for choice in rituals:
		var spell_id := str(choice.spell_id)
		var permission: Dictionary = choice.permission.duplicate(true)
		var row := HBoxContainer.new()
		add_child(row)
		var name := Label.new()
		name.text = "%s · %s (%s)" % [DataLoader.get_spell(spell_id).get("name", spell_id), permission.label, permission.ability]
		name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(name)
		var cast := Button.new()
		cast.text = "Cast ritual"
		cast.tooltip_text = ClassProgression.ritual_host_error(DataLoader.get_spell(spell_id))
		cast.disabled = not cast.tooltip_text.is_empty()
		cast.set_meta("ritual_choice", choice.duplicate(true))
		cast.pressed.connect(func():
			var result := ClassProgression.cast_ritual(c, spell_id, str(permission.id), permission)
			status.text = str(result.get("message", ""))
			if bool(result.get("success", false)): ritual_completed.emit(status.text)
		)
		row.add_child(cast)


func _build_book_of_shadows(c: Character, refresh: Callable) -> void:
	var header := Label.new()
	var active := ClassProgression.has_book_of_shadows(c)
	header.text = "Book of Shadows (Pact of the Tome): %s" % ("Active on person" if active else "Not conjured")
	add_child(header)
	var status := Label.new()
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(status)
	var cantrip_options := ClassProgression.book_of_shadows_eligible_cantrips()
	var ritual_options := ClassProgression.book_of_shadows_eligible_rituals()
	if cantrip_options.size() < 3 or ritual_options.size() < 2:
		return
	var current_cantrips := ClassProgression.book_of_shadows_cantrips(c)
	var current_rituals := ClassProgression.book_of_shadows_rituals(c)
	var cantrip_selectors: Array[OptionButton] = []
	for idx in 3:
		var sel := OptionButton.new()
		for id in cantrip_options:
			sel.add_item(str(DataLoader.get_spell(id).get("name", id)))
			sel.set_item_metadata(sel.item_count - 1, id)
		var preset := current_cantrips[idx] if idx < current_cantrips.size() else cantrip_options[idx]
		for i in sel.item_count:
			if str(sel.get_item_metadata(i)) == preset:
				sel.select(i)
				break
		cantrip_selectors.append(sel)
		add_child(sel)
	var ritual_selectors: Array[OptionButton] = []
	for idx in 2:
		var sel := OptionButton.new()
		for id in ritual_options:
			sel.add_item(str(DataLoader.get_spell(id).get("name", id)) + " (Ritual)")
			sel.set_item_metadata(sel.item_count - 1, id)
		var preset := current_rituals[idx] if idx < current_rituals.size() else ritual_options[idx]
		for i in sel.item_count:
			if str(sel.get_item_metadata(i)) == preset:
				sel.select(i)
				break
		ritual_selectors.append(sel)
		add_child(sel)
	var row := HBoxContainer.new()
	add_child(row)
	var conjure := Button.new()
	conjure.text = "Replace Book of Shadows (Rest)" if active else "Conjure Book of Shadows (Rest)"
	conjure.pressed.connect(func():
		var chosen_c: Array[String] = []
		for sel in cantrip_selectors:
			chosen_c.append(str(sel.get_item_metadata(sel.selected)))
		var chosen_r: Array[String] = []
		for sel in ritual_selectors:
			chosen_r.append(str(sel.get_item_metadata(sel.selected)))
		var res := ClassProgression.conjure_book_of_shadows(c, chosen_c, chosen_r, "short_rest")
		status.text = str(res.get("message", ""))
		if bool(res.get("success", false)):
			refresh.call()
	)
	row.add_child(conjure)
	if active:
		var dismiss := Button.new()
		dismiss.text = "End Book of Shadows"
		dismiss.pressed.connect(func():
			ClassProgression.end_book_of_shadows(c)
			refresh.call()
		)
		row.add_child(dismiss)


func _build_sorcerer_font_of_magic(c: Character, refresh: Callable) -> void:
	var points := Label.new()
	points.text = "Sorcery Points: %d/%d" % [c.get_sorcery_points(), c.get_max_sorcery_points()]
	add_child(points)
	var conversion_row := HBoxContainer.new()
	add_child(conversion_row)
	var slot_selector := OptionButton.new()
	for slot in SorcererRules.available_slot_conversions(c):
		slot_selector.add_item("%s level %d (%d remaining)" % ["Pact" if slot.pool_id == "pact" else "Ordinary", int(slot.level), int(slot.remaining)])
		slot_selector.set_item_metadata(slot_selector.item_count - 1, slot)
	conversion_row.add_child(slot_selector)
	var convert := Button.new()
	convert.text = "Convert slot to points"
	convert.disabled = slot_selector.item_count == 0 or c.get_sorcery_points() >= c.get_max_sorcery_points()
	convert.pressed.connect(func():
		if slot_selector.selected >= 0:
			var slot: Dictionary = slot_selector.get_item_metadata(slot_selector.selected)
			var result := SorcererRules.convert_slot_to_points(c, int(slot.level), str(slot.pool_id))
			if result.get("success", false):
				refresh.call()
	)
	conversion_row.add_child(convert)
	var creation_row := HBoxContainer.new()
	add_child(creation_row)
	var create_selector := OptionButton.new()
	for slot_level in SorcererRules.available_created_slot_levels(c):
		create_selector.add_item("Level %d slot (%d points)" % [slot_level, int(SorcererRules.SLOT_POINT_COSTS[slot_level])])
		create_selector.set_item_metadata(create_selector.item_count - 1, slot_level)
	creation_row.add_child(create_selector)
	var create := Button.new()
	create.text = "Create spell slot"
	create.disabled = create_selector.item_count == 0
	create.tooltip_text = "Creating a slot takes a Bonus Action and it disappears after a Long Rest."
	create.pressed.connect(func():
		if create_selector.selected >= 0:
			var result := SorcererRules.create_spell_slot(c, int(create_selector.get_item_metadata(create_selector.selected)))
			if result.get("success", false):
				refresh.call()
	)
	creation_row.add_child(create)


func _build_sorcerer_metamagic(c: Character, refresh: Callable) -> void:
	var options := SorcererRules.metamagic_options()
	if c.sorcerer_metamagic_pending > 0:
		var title := Label.new()
		title.text = "Choose %d Metamagic options" % c.sorcerer_metamagic_pending
		add_child(title)
		var selectors: Array[OptionButton] = []
		for index in c.sorcerer_metamagic_pending:
			var row := HBoxContainer.new()
			add_child(row)
			var selector := OptionButton.new()
			for option_id in options:
				if option_id in c.sorcerer_metamagic_choices:
					continue
				selector.add_item(options[option_id])
				selector.set_item_metadata(selector.item_count - 1, option_id)
			row.add_child(selector)
			selectors.append(selector)
		var status := Label.new()
		add_child(status)
		var choose := Button.new()
		choose.text = "Save Metamagic choices"
		choose.pressed.connect(func():
			var chosen: Array[String] = []
			for selector in selectors:
				if selector.selected < 0:
					status.text = "Choose a different Metamagic option in every row."
					return
				chosen.append(str(selector.get_item_metadata(selector.selected)))
			if ClassProgression.choose_sorcerer_metamagic(c, chosen):
				refresh.call()
			else:
				status.text = "Those Metamagic options are not available."
		)
		add_child(choose)
	if c.sorcerer_metamagic_replacement_available and not c.sorcerer_metamagic_choices.is_empty():
		var replace_row := HBoxContainer.new()
		add_child(replace_row)
		var old_choice := OptionButton.new()
		for option_id in c.sorcerer_metamagic_choices:
			old_choice.add_item(str(options.get(option_id, option_id)))
			old_choice.set_item_metadata(old_choice.item_count - 1, option_id)
		replace_row.add_child(old_choice)
		var new_choice := OptionButton.new()
		for option_id in options:
			if option_id in c.sorcerer_metamagic_choices:
				continue
			new_choice.add_item(str(options[option_id]))
			new_choice.set_item_metadata(new_choice.item_count - 1, option_id)
		replace_row.add_child(new_choice)
		var replace := Button.new()
		replace.text = "Replace one Metamagic option"
		replace.pressed.connect(func():
			if old_choice.selected >= 0 and new_choice.selected >= 0 and ClassProgression.replace_sorcerer_metamagic(c, str(old_choice.get_item_metadata(old_choice.selected)), str(new_choice.get_item_metadata(new_choice.selected))):
				refresh.call()
		)
		replace_row.add_child(replace)


func _build_warlock_invocations(c: Character, refresh: Callable) -> void:
	var capacity := WarlockRules.invocation_capacity(c.level)
	var title := Label.new()
	title.text = "Eldritch Invocations: %d/%d selected" % [c.warlock_invocations.size(), capacity]
	add_child(title)
	if capacity <= 0:
		return
	var available := WarlockRules.available_invocation_selections(c)
	var selectors: Array[OptionButton] = []
	for index in capacity:
		var row := HBoxContainer.new()
		add_child(row)
		var label := Label.new()
		label.text = "Invocation %d" % (index + 1)
		label.custom_minimum_size.x = 100
		row.add_child(label)
		var selector := OptionButton.new()
		selector.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		for selection_id in available:
			var option_id := selection_id.split(":")[0]
			var display := selection_id
			for option in WarlockRules.invocation_options(c):
				if str(option.get("id", "")) == option_id:
					display = "%s — %s" % [option.get("name", option_id), DataLoader.get_spell(selection_id.split(":")[1]).get("name", "") if selection_id.contains(":") else ""]
					if not selection_id.contains(":"):
						display = str(option.get("name", option_id))
					break
			selector.add_item(display)
			selector.set_item_metadata(selector.item_count - 1, selection_id)
		row.add_child(selector)
		selectors.append(selector)
		if index < c.warlock_invocations.size():
			var old_choice := c.warlock_invocations[index]
			for item_index in selector.item_count:
				if str(selector.get_item_metadata(item_index)) == old_choice:
					selector.select(item_index)
					break
	var status := Label.new()
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(status)
	if c.warlock_invocations.size() != capacity:
		status.text = "Choose the new invocations. On a Warlock level-up, you may replace one prior choice."
	else:
		status.text = "You may replace one invocation after gaining a Warlock level."
	var choose := Button.new()
	choose.text = "Save invocation choices"
	choose.disabled = available.is_empty()
	choose.pressed.connect(func():
		var choices: Array[String] = []
		for selector in selectors:
			if selector.selected < 0:
				status.text = "Select an invocation in every row."
				return
			choices.append(str(selector.get_item_metadata(selector.selected)))
		if WarlockRules.choose_invocations(c, choices):
			refresh.call()
		else:
			status.text = "Check the level/cantrip prerequisites, avoid duplicates, and replace no more than one old option."
	)
	add_child(choose)


func _build_warlock_arcanum(c: Character, refresh: Callable) -> void:
	if c.warlock_arcanum_pending_levels.is_empty() and not c.warlock_arcanum_replacement_available:
		return
	var arcanum_levels := c.warlock_arcanum_pending_levels.duplicate()
	if c.warlock_arcanum_replacement_available:
		for key in c.warlock_mystic_arcanum:
			if int(key) not in arcanum_levels:
				arcanum_levels.append(int(key))
	arcanum_levels.sort()
	for spell_level in arcanum_levels:
		var row := HBoxContainer.new()
		add_child(row)
		var label := Label.new()
		label.text = "Mystic Arcanum level %d%s" % [spell_level, " (replace)" if c.warlock_mystic_arcanum.has(str(spell_level)) else ""]
		label.custom_minimum_size.x = 170
		row.add_child(label)
		var options := WarlockRules.arcanum_spells(c, spell_level)
		var selector := OptionButton.new()
		selector.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		for spell_id in options:
			selector.add_item(str(DataLoader.get_spell(spell_id).get("name", spell_id)))
			selector.set_item_metadata(selector.item_count - 1, spell_id)
		row.add_child(selector)
		var choose := Button.new()
		choose.text = "Choose / replace"
		choose.disabled = options.is_empty()
		choose.tooltip_text = "Choose a Warlock spell of this level. It has a separate once-per-Long-Rest cast."
		choose.pressed.connect(func():
			if selector.selected >= 0 and WarlockRules.choose_mystic_arcanum(c, spell_level, str(selector.get_item_metadata(selector.selected))):
				refresh.call()
		)
		row.add_child(choose)
		if options.is_empty():
			var unavailable := Label.new()
			unavailable.text = "No supported catalog spell exists at this Arcanum level."
			add_child(unavailable)


func _build_feature_choice(c: Character, feature_id: String, refresh: Callable) -> void:
	var feature := c.get_feature(feature_id)
	var effect := ClassProgression.feature_choice_effect(c, feature_id)
	var expected_count := int(effect.get("count", effect.get("pick", 1)))
	var row := HBoxContainer.new()
	add_child(row)
	var pick_buttons: Array[OptionButton] = []
	for i in expected_count:
		var sel := OptionButton.new()
		row.add_child(sel)
		pick_buttons.append(sel)
	for sel in pick_buttons:
		sel.item_selected.connect(func(_index: int): _refresh_feature_choice_options(c, feature_id, pick_buttons))
	_refresh_feature_choice_options(c, feature_id, pick_buttons)
	var button := Button.new()
	button.text = ("%s: choose %d options" % [feature.get("name", "Class Feature"), expected_count]) if expected_count > 1 else ("%s: choose an option" % feature.get("name", "Class Feature"))
	button.pressed.connect(func():
		var chosen: Array[String] = []
		for sel in pick_buttons:
			if sel.selected >= 0:
				chosen.append(str(sel.get_item_metadata(sel.selected)))
		if ClassProgression.choose_feature_options(c, feature_id, chosen):
			refresh.call()
	)
	row.add_child(button)


func _refresh_feature_choice_options(c: Character, feature_id: String, selectors: Array[OptionButton]) -> void:
	# Removing a prerequisite clears its dependent selection too, including chains.
	for _pass in selectors.size() + 1:
		var changed := false
		for index in selectors.size():
			var selector := selectors[index]
			var previous := str(selector.get_item_metadata(selector.selected)) if selector.selected >= 0 else ""
			var candidates: Array[String] = []
			for other in selectors:
				if other != selector and other.selected >= 0:
					var candidate := str(other.get_item_metadata(other.selected))
					if not candidate.is_empty(): candidates.append(candidate)
			selector.clear()
			if selectors.size() > 1:
				selector.add_item("Choose an option")
				selector.set_item_metadata(0, "")
			var selected_index := 0
			for option in ClassProgression.available_feature_options(c, feature_id, candidates):
				selector.add_item(str(option.get("name", option.id)))
				selector.set_item_metadata(selector.item_count - 1, str(option.id))
				if str(option.id) == previous: selected_index = selector.item_count - 1
			if selector.item_count > 0:
				selector.select(selected_index)
				if str(selector.get_item_metadata(selected_index)) != previous: changed = true
		if not changed: break


func _build_feature_choice_replacement(c: Character, feature_id: String, refresh: Callable) -> void:
	var effect := ClassProgression.feature_choice_effect(c, feature_id)
	if effect.is_empty() or not bool(effect.get("allow_replacement", false)):
		return
	var feature := c.get_feature(feature_id)
	var current_choices: Array = c.feature_choices.get(feature_id, [])
	var all_options: Array = effect.get("options", [])
	var options_by_id: Dictionary = {}
	for opt in all_options:
		options_by_id[str(opt.get("id", ""))] = opt

	for old_id in current_choices:
		var old_name := str(options_by_id.get(old_id, {}).get("name", old_id))
		var replacements: Array[Dictionary] = []
		for opt in all_options:
			var new_id := str(opt.get("id", ""))
			if new_id != old_id and ClassProgression.can_replace_feature_option(c, feature_id, old_id, new_id).get("allowed", false):
				replacements.append(opt)
		if replacements.is_empty():
			continue
		var row := HBoxContainer.new()
		add_child(row)
		var label := Label.new()
		label.text = "%s: replace %s with" % [feature.get("name", "Feature"), old_name]
		row.add_child(label)
		var new_sel := OptionButton.new()
		for opt in replacements:
			new_sel.add_item(str(opt.get("name", opt.get("id", "Option"))))
			new_sel.set_item_metadata(new_sel.item_count - 1, str(opt.get("id", "")))
		row.add_child(new_sel)
		var btn := Button.new()
		btn.text = "Replace"
		btn.pressed.connect(func():
			if new_sel.selected >= 0:
				var chosen_new := str(new_sel.get_item_metadata(new_sel.selected))
				if ClassProgression.replace_feature_option(c, feature_id, old_id, chosen_new):
					refresh.call()
		)
		row.add_child(btn)


func _build_source_equipment(c: Character, refresh: Callable) -> void:
	# Exact copies stay visible even when their catalog names are identical.
	for copy in c.inventory.backpack_instances():
		var item := DataLoader.get_item(str(copy.definition_id))
		if not item.has("source_benefits"): continue
		var row := HBoxContainer.new()
		add_child(row)
		var label := Label.new()
		label.text = "%s (%s)" % [item.name, copy.instance_id]
		row.add_child(label)
		for slot in Inventory.Slot.values():
			if not c.inventory.can_equip(slot, str(item.id)): continue
			var button := Button.new()
			button.text = "Equip %s" % str(Inventory.Slot.keys()[slot]).capitalize()
			button.pressed.connect(func():
				if GameManager.current_state != GameManager.GameState.COMBAT:
					var result := c.inventory.equipment_control_equip(slot, str(copy.instance_id))
					if not result.get("success", false): return
					if int(result.get("seconds", 0)) > 0: GameManager.advance_campaign_time(int(result.seconds))
					c._recalculate_ac()
					refresh.call()
			)
			row.add_child(button)
	for slot in Inventory.Slot.values():
		var copy_id := c.inventory.equipped_instance_id(slot)
		var item := DataLoader.get_item(c.inventory.get_equipped(slot))
		if not item.has("source_benefits"): continue
		var button := Button.new()
		button.text = "Stow %s (%s)" % [item.name, copy_id]
		button.pressed.connect(func():
			if GameManager.current_state != GameManager.GameState.COMBAT and c.inventory.equipped_instance_id(slot) == copy_id:
				var result := c.inventory.equipment_control_unequip(slot)
				if result.get("success", false):
					if int(result.get("seconds", 0)) > 0: GameManager.advance_campaign_time(int(result.seconds))
					c._recalculate_ac()
					refresh.call()
		)
		add_child(button)


func _build_permanent_level(c: Character, refresh: Callable) -> void:
	if not PermanentProgressionRules.enabled(c.class_id) or int(c.permanent_progression.get("pending_levels", 0)) <= 0: return
	var choices := PermanentProgressionRules.available_classes(c)
	var captured := c.permanent_progression.duplicate(true)
	var row := HBoxContainer.new()
	add_child(row)
	var options := OptionButton.new()
	options.name = "ProgressionClass"
	for id in choices:
		options.add_item(str(DataLoader.get_character_class(id).get("name", id)))
	row.add_child(options)
	var button := Button.new()
	button.name = "AcquireClassLevel"
	button.text = "Gain class level (%d pending)" % int(c.permanent_progression.pending_levels)
	button.disabled = choices.is_empty()
	var refusal := Label.new()
	refusal.name = "ProgressionRefusal"
	button.pressed.connect(func():
		if options.selected < 0 or options.selected >= choices.size(): return
		var class_id := choices[options.selected]
		if PermanentProgressionRules.advance(c, class_id, captured): refresh.call()
		else:
			refusal.text = PermanentProgressionRules.multiclass_prerequisite_error(c, class_id)
	)
	row.add_child(button)
	row.add_child(refusal)


func _build_multiclass_panel(c: Character, refresh: Callable) -> void:
	if c == null or c.class_id.is_empty() or PermanentProgressionRules.enabled(c.class_id):
		return
	var alloc := MulticlassRules.class_allocation(c)
	if alloc.size() > 1:
		var summary := Label.new()
		summary.name = "MulticlassSummary"
		summary.text = "Classes: %s (Total Level %d)" % [MulticlassRules.class_summary(c), c.level]
		add_child(summary)
	# Offer secondary subclass choices once a secondary class reaches its subclass_level.
	for raw_cid in alloc:
		var cid := str(raw_cid)
		if cid == c.class_id:
			continue
		var cls_data := DataLoader.get_character_class(cid)
		var sub_lvl := int(cls_data.get("subclass_level", 3))
		var subs := DataLoader.get_subclasses_for_class(cid)
		if int(alloc[raw_cid]) >= sub_lvl and MulticlassRules.secondary_subclass_id(c, cid).is_empty() and not subs.is_empty():
			var sub_row := HBoxContainer.new()
			sub_row.name = "SecondarySubclassRow_%s" % cid
			add_child(sub_row)
			var sub_sel := OptionButton.new()
			sub_sel.name = "SecondarySubclassPicker_%s" % cid
			for s in subs:
				sub_sel.add_item(str(s.get("name", s.get("id", ""))))
				sub_sel.set_item_metadata(sub_sel.item_count - 1, str(s.get("id", "")))
			sub_row.add_child(sub_sel)
			var sub_btn := Button.new()
			sub_btn.name = "SecondarySubclassBtn_%s" % cid
			sub_btn.text = "Choose %s subclass" % str(cls_data.get("name", cid))
			sub_btn.pressed.connect(func():
				if sub_sel.selected >= 0 and MulticlassRules.choose_subclass(c, cid, str(sub_sel.get_item_metadata(sub_sel.selected))):
					refresh.call()
			)
			sub_row.add_child(sub_btn)
	if c.level >= MulticlassRules.MAX_TOTAL_LEVEL:
		return
	if c.pending_level_ups <= 0:
		var locked := Label.new()
		locked.name = "MulticlassStatus"
		locked.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		locked.text = "Next class level unlocks at your next campaign milestone."
		add_child(locked)
		return
	var eligible := MulticlassRules.available_classes(c)
	var all_classes: Array[String] = []
	for raw_id in DataLoader.classes:
		var cid := str(raw_id)
		if cid in ["familiar", "created_actor", "created_creature"] or PermanentProgressionRules.enabled(cid):
			continue
		all_classes.append(cid)
	all_classes.sort()
	if all_classes.is_empty():
		return
	var earned := Label.new()
	earned.name = "MulticlassEarnedLabel"
	earned.text = "Earned level-ups available: %d" % c.pending_level_ups
	add_child(earned)
	var row := HBoxContainer.new()
	row.name = "MulticlassRow"
	add_child(row)
	var picker := OptionButton.new()
	picker.name = "MulticlassClassPicker"
	for cid in all_classes:
		var cname := str(DataLoader.get_character_class(cid).get("name", cid))
		var tag := "" if cid in eligible else " (prereq unmet)"
		picker.add_item("%s%s" % [cname, tag])
		picker.set_item_metadata(picker.item_count - 1, cid)
		if cid == c.class_id:
			picker.select(picker.item_count - 1)  # Default to the current class, not alphabetical first.
	row.add_child(picker)
	var status := Label.new()
	status.name = "MulticlassStatus"
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var btn := Button.new()
	btn.name = "MulticlassAdvanceButton"
	btn.text = "Advance class level"
	btn.pressed.connect(func():
		if picker.selected < 0:
			return
		var chosen_id := str(picker.get_item_metadata(picker.selected))
		var res := MulticlassRules.advance_level(c, chosen_id, {"require_earned_opportunity": true})
		if bool(res.get("success", false)):
			refresh.call()
		else:
			status.text = str(res.get("message", "Could not gain level."))
	)
	row.add_child(btn)
	add_child(status)


func _build_species_summary(c: Character) -> void:
	if c == null or not SpeciesRules.has_species_state(c):
		return
	var state := SpeciesRules.get_state(c)
	var parts: Array[String] = []
	var sz := SpeciesRules.effective_size(c)
	if not sz.is_empty():
		parts.append("Size: %s" % sz.capitalize())
	if not str(state.get("lineage", "")).is_empty():
		parts.append("Lineage: %s" % str(state["lineage"]).replace("_", " ").capitalize())
	var res := SpeciesRules.species_resistances(c)
	if not res.is_empty():
		parts.append("Resist: %s" % ", ".join(res))
	if not parts.is_empty():
		var lbl := Label.new()
		lbl.name = "SpeciesTraitsSummary"
		lbl.text = "Species: %s" % " · ".join(parts)
		add_child(lbl)

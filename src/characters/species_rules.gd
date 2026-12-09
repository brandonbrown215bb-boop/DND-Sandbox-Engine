## CXM-62 / S-232: data-driven 2024 SRD species choices, total-level grants,
## species pools/spells, and per-level HP. Zero species-ID branches.
class_name SpeciesRules
extends RefCounted

const STATE_KEY := "species_state"
const SPELL_POOL_PREFIX := "species_spell:"


static func is_2024_species(race_id: String) -> bool:
	var data := DataLoader.get_race(race_id)
	return not data.is_empty() and str(data.get("rules_edition", "")) == "2024" and not bool(data.get("legacy", false))


static func srd_2024_species_ids() -> Array[String]:
	var ids: Array[String] = []
	for race in DataLoader.get_all_races():
		var id := str(race.get("id", ""))
		if is_2024_species(id):
			ids.append(id)
	ids.sort()
	return ids


static func choice_schema(race_id: String) -> Dictionary:
	return DataLoader.get_race(race_id).get("species_choices", {})


static func size_options(race_id: String) -> Array[String]:
	var data := DataLoader.get_race(race_id)
	var out: Array[String] = []
	var raw: Variant = data.get("size_options", [])
	if raw is Array and not raw.is_empty():
		for item in raw:
			out.append(str(item).to_lower())
	else:
		var fallback := str(data.get("size", "medium")).to_lower()
		if not fallback.is_empty():
			out.append(fallback)
	return out


static func skill_options(race_id: String) -> Array[String]:
	var schema := choice_schema(race_id)
	var skill_spec: Variant = schema.get("skill", {})
	if not skill_spec is Dictionary or skill_spec.is_empty():
		return []
	var from_spec: Variant = skill_spec.get("from", [])
	var out: Array[String] = []
	if from_spec is String and str(from_spec) == "any":
		for s in DataLoader.VALID_SKILLS:
			out.append(str(s))
	elif from_spec is Array:
		for s in from_spec:
			if str(s) in DataLoader.VALID_SKILLS:
				out.append(str(s))
	return out


static func lineage_options(race_id: String) -> Dictionary:
	var lineage_spec: Variant = choice_schema(race_id).get("lineage", {})
	if lineage_spec is Dictionary:
		var opts: Variant = lineage_spec.get("options", {})
		if opts is Dictionary:
			return opts
	return {}


static func spellcasting_ability_options(race_id: String) -> Array[String]:
	var lineage_spec: Variant = choice_schema(race_id).get("lineage", {})
	var out: Array[String] = []
	if lineage_spec is Dictionary:
		var raw: Variant = lineage_spec.get("spellcasting_ability_options", [])
		if raw is Array:
			for a in raw:
				out.append(str(a))
	return out


static func origin_feat_options(race_id: String, exclude_feat: String = "") -> Array[String]:
	var schema := choice_schema(race_id)
	var feat_spec: Variant = schema.get("origin_feat", {})
	if not feat_spec is Dictionary or feat_spec.is_empty():
		return []
	var category := str(feat_spec.get("category", "origin"))
	var probe := Character.new()
	probe.level = 1
	var out: Array[String] = []
	for opt in FeatRules.options(probe, category):
		var opt_str := str(opt)
		if not exclude_feat.is_empty() and opt_str == exclude_feat:
			var sel := FeatRules.selection(opt_str)
			if not bool(DataLoader.get_feat(str(sel.feat_id)).get("repeatable", false)):
				continue
		out.append(opt_str)
	return out


static func default_choices(race_id: String, taken_skills: Array = [], exclude_origin_feat: String = "") -> Dictionary:
	var choices := {}
	var sizes := size_options(race_id)
	if not sizes.is_empty():
		choices["size"] = sizes[0]
	var lineages := lineage_options(race_id)
	if not lineages.is_empty():
		var keys: Array = lineages.keys()
		keys.sort()
		choices["lineage"] = str(keys[0])
	var abilities := spellcasting_ability_options(race_id)
	if not abilities.is_empty():
		choices["spellcasting_ability"] = abilities[0]
	var skills := skill_options(race_id)
	if not skills.is_empty():
		var picked := ""
		for s in skills:
			if s not in taken_skills:
				picked = s
				break
		choices["skill"] = picked if not picked.is_empty() else skills[0]
	var feats := origin_feat_options(race_id, exclude_origin_feat)
	if not feats.is_empty():
		# Prefer a simple non-pick feat by default so default choices need no extra sub-picks.
		var picked_feat := ""
		for f in feats:
			var sel := FeatRules.selection(f)
			var fdata := DataLoader.get_feat(str(sel.feat_id))
			if not fdata.has("proficiency_choices") and not fdata.has("spell_choices"):
				picked_feat = f
				break
		choices["origin_feat"] = picked_feat if not picked_feat.is_empty() else feats[0]
	return choices


static func choices_error(race_id: String, choices: Dictionary, taken_skills: Array = [], existing_origin_feat: String = "") -> String:
	var data := DataLoader.get_race(race_id)
	if data.is_empty():
		return "Unknown species '%s'." % race_id
	var sizes := size_options(race_id)
	var chosen_size := str(choices.get("size", sizes[0] if not sizes.is_empty() else "medium")).to_lower()
	if not sizes.is_empty() and chosen_size not in sizes:
		return "Choose a valid size (%s)." % ", ".join(sizes)
	var lineages := lineage_options(race_id)
	if not lineages.is_empty():
		var chosen_lineage := str(choices.get("lineage", ""))
		if not lineages.has(chosen_lineage):
			return "Choose a valid %s." % str(choice_schema(race_id).get("lineage", {}).get("label", "lineage"))
	var abilities := spellcasting_ability_options(race_id)
	if not abilities.is_empty():
		var chosen_ability := str(choices.get("spellcasting_ability", ""))
		if chosen_ability not in abilities:
			return "Choose a valid spellcasting ability (%s)." % ", ".join(abilities)
	var skills := skill_options(race_id)
	if not skills.is_empty():
		var chosen_skill := str(choices.get("skill", ""))
		if chosen_skill not in skills:
			return "Choose a valid species skill."
		if chosen_skill in taken_skills:
			return "Species skill '%s' is already held." % chosen_skill
	var feat_spec: Variant = choice_schema(race_id).get("origin_feat", {})
	if feat_spec is Dictionary and not feat_spec.is_empty():
		var chosen_feat := str(choices.get("origin_feat", ""))
		if chosen_feat.is_empty():
			return "Choose a species Origin feat."
		var allowed := origin_feat_options(race_id, existing_origin_feat)
		if chosen_feat not in allowed:
			return "Species Origin feat '%s' is unavailable." % chosen_feat
	return ""


static func has_species_state(c: Character) -> bool:
	return c != null and c.creation_choices.get(STATE_KEY) is Dictionary and bool(c.creation_choices[STATE_KEY].get("applied", false))


static func get_state(c: Character) -> Dictionary:
	if c == null or not c.creation_choices.get(STATE_KEY) is Dictionary:
		return {}
	return c.creation_choices[STATE_KEY]


static func max_hp_per_level(c: Character) -> int:
	if c == null or c.race_id.is_empty():
		return 0
	var data := DataLoader.get_race(c.race_id)
	var total := int(data.get("max_hp_per_level", 0))
	return maxi(0, total)


static func effective_size(c: Character) -> String:
	if c == null:
		return "medium"
	var state := get_state(c)
	var active_forms: Variant = state.get("active_forms", {})
	if active_forms is Dictionary:
		for form in active_forms.values():
			if form is Dictionary and not str(form.get("size", "")).is_empty():
				return str(form["size"]).to_lower()
	if not str(state.get("size", "")).is_empty():
		return str(state["size"]).to_lower()
	return str(DataLoader.get_race(c.race_id).get("size", "medium")).to_lower()


static func species_resistances(c: Character) -> Array[String]:
	var out: Array[String] = []
	var state := get_state(c)
	for r in state.get("resistances", []):
		var s := str(r).to_lower()
		if not s.is_empty() and s not in out:
			out.append(s)
	return out


static func has_species_origin_feat(c: Character, feat_spec: String) -> bool:
	var state := get_state(c)
	var held := str(state.get("origin_feat", ""))
	if held.is_empty():
		return false
	if held == feat_spec:
		return true
	return str(FeatRules.selection(held).feat_id) == feat_spec


static func apply_creation(c: Character, choices: Dictionary = {}, extra_feat_picks: Dictionary = {}) -> Dictionary:
	if c == null or c.race_id.is_empty():
		return {"success": false, "message": "Character has no species."}
	if has_species_state(c):
		return {"success": false, "message": "Species creation grants were already applied."}
	var data := DataLoader.get_race(c.race_id)
	if data.is_empty():
		return {"success": false, "message": "Unknown species '%s'." % c.race_id}
	var resolved := choices.duplicate(true)
	if resolved.is_empty():
		resolved = default_choices(c.race_id, c.skill_proficiencies, c.origin_feat)
	var err := choices_error(c.race_id, resolved, [], c.origin_feat)
	if not err.is_empty():
		return {"success": false, "message": err}
	var sizes := size_options(c.race_id)
	var chosen_size := str(resolved.get("size", sizes[0] if not sizes.is_empty() else "medium")).to_lower()
	var chosen_lineage := str(resolved.get("lineage", ""))
	var chosen_ability := str(resolved.get("spellcasting_ability", ""))
	var chosen_skill := str(resolved.get("skill", ""))
	var chosen_origin_feat := str(resolved.get("origin_feat", ""))

	var state := {
		"applied": true,
		"race_id": c.race_id,
		"size": chosen_size,
		"lineage": chosen_lineage,
		"spellcasting_ability": chosen_ability,
		"skill": chosen_skill,
		"origin_feat": chosen_origin_feat,
		"extra_feat_picks": extra_feat_picks.duplicate(true),
		"hp_granted_level": 0,
		"last_pb": c.proficiency_bonus,
		"granted_levels": [],
		"granted_lineage_feature": false,
		"granted_spells": {},
		"resistances": [],
		"active_forms": {},
		"clockwork_devices": [],
	}
	c.creation_choices[STATE_KEY] = state

	# Apply species skill choice (once).
	if not chosen_skill.is_empty() and chosen_skill not in c.skill_proficiencies:
		c.skill_proficiencies.append(chosen_skill)

	# Apply lineage creation overrides (speed, darkvision, damage resistance).
	var lineage_data := _lineage_data(data, chosen_lineage)
	if not lineage_data.is_empty():
		if lineage_data.has("speed"):
			c.speed = maxi(c.speed, int(lineage_data["speed"]))
		if lineage_data.has("darkvision_feet"):
			var dv := int(lineage_data["darkvision_feet"])
			if dv > c.darkvision_feet:
				c.darkvision = true
				c.darkvision_feet = dv
		var res := str(lineage_data.get("damage_resistance", "")).to_lower()
		if not res.is_empty() and res not in state["resistances"]:
			state["resistances"].append(res)

	# Apply species extra Origin feat (e.g. Human Versatile) without overwriting background origin_feat.
	if not chosen_origin_feat.is_empty():
		_apply_extra_origin_feat(c, chosen_origin_feat, extra_feat_picks)

	# Sync total-level 1 features, spells, pools, and per-level HP.
	sync_for_level(c)
	return {"success": true, "state": state.duplicate(true)}


static func sync_for_level(c: Character) -> Dictionary:
	if c == null or c.race_id.is_empty():
		return {"success": false, "granted_features": [], "granted_spells": []}
	var data := DataLoader.get_race(c.race_id)
	if data.is_empty():
		return {"success": false, "granted_features": [], "granted_spells": []}
	if not has_species_state(c):
		# Auto-initialize default state if a character was created via legacy path and then leveled.
		var init := apply_creation(c, default_choices(c.race_id, c.skill_proficiencies, c.origin_feat))
		return {"success": bool(init.get("success", false)), "granted_features": [], "granted_spells": []}

	var state: Dictionary = c.creation_choices[STATE_KEY]
	var granted_features: Array[String] = []
	var granted_spells: Array[String] = []

	# 1. Scale existing PB-based pools if PB grew (e.g. level 4 -> 5).
	var old_pb := int(state.get("last_pb", c.proficiency_bonus))
	var pb_delta := maxi(0, c.proficiency_bonus - old_pb)
	if pb_delta > 0:
		for feature in c.features:
			if str(feature.get("uses_expression", "")) == "proficiency_bonus":
				var pool_id := str(feature.get("resource_id", feature.get("id", "")))
				if not pool_id.is_empty() and c.feature_uses.has(pool_id):
					c.feature_uses[pool_id] = mini(c.proficiency_bonus, int(c.feature_uses[pool_id]) + pb_delta)
		var gspells: Dictionary = state.get("granted_spells", {})
		for sid in gspells:
			var rec: Variant = gspells[sid]
			if rec is Dictionary and str(rec.get("free_uses", "")) == "proficiency_bonus":
				var sp_pool := SPELL_POOL_PREFIX + str(sid)
				if c.feature_uses.has(sp_pool):
					c.feature_uses[sp_pool] = mini(c.proficiency_bonus, int(c.feature_uses[sp_pool]) + pb_delta)
		state["last_pb"] = c.proficiency_bonus

	# 2. Grant total-character-level species features (level 1, 3, 5, ...).
	var by_level: Variant = data.get("species_features_by_level", {})
	if by_level is Dictionary:
		var levels_list: Array[int] = []
		for key in by_level:
			var lvl := int(key)
			if lvl <= c.level:
				levels_list.append(lvl)
		levels_list.sort()
		var recorded_levels: Array = state.get("granted_levels", [])
		for lvl in levels_list:
			if lvl in recorded_levels:
				continue
			for raw_feat in by_level.get(str(lvl), []):
				if raw_feat is Dictionary:
					_install_species_feature(c, raw_feat, state, true)
					granted_features.append(str(raw_feat.get("id", "")))
			recorded_levels.append(lvl)
		state["granted_levels"] = recorded_levels

	# 3. Grant lineage feature (once at level 1) and lineage cantrips / total-level spells.
	var lineage_data := _lineage_data(data, str(state.get("lineage", "")))
	if not lineage_data.is_empty():
		if not bool(state.get("granted_lineage_feature", false)) and lineage_data.get("granted_feature") is Dictionary:
			var lf: Dictionary = lineage_data["granted_feature"]
			_install_species_feature(c, lf, state, true)
			granted_features.append(str(lf.get("id", "")))
			state["granted_lineage_feature"] = true
		for cantrip_id in lineage_data.get("cantrips", []):
			var cid := str(cantrip_id)
			if not state["granted_spells"].has(cid):
				_grant_species_spell(c, cid, 0, "at_will", "", state)
				granted_spells.append(cid)
		var level_spells: Variant = lineage_data.get("level_spells", {})
		if level_spells is Dictionary:
			for lvl_key in level_spells:
				if int(lvl_key) > c.level:
					continue
				for entry in level_spells[lvl_key]:
					if not entry is Dictionary:
						continue
					var sid := str(entry.get("spell_id", ""))
					if sid.is_empty() or state["granted_spells"].has(sid):
						continue
					_grant_species_spell(c, sid, int(lvl_key), entry.get("free_uses", 1), str(entry.get("uses_per", "long_rest")), state)
					granted_spells.append(sid)

	# 4. Grant per-level species max HP (e.g. Dwarf +1 max HP per total level across mixed classes).
	var hp_per := max_hp_per_level(c)
	var already_hp := int(state.get("hp_granted_level", 0))
	if hp_per > 0 and c.level > already_hp:
		var delta := (c.level - already_hp) * hp_per
		c.max_hp += delta
		if c.is_alive and not c.is_dead():
			c.current_hp += delta
		state["hp_granted_level"] = c.level

	return {"success": true, "granted_features": granted_features, "granted_spells": granted_spells}


static func feature_max_uses(c: Character, feature: Dictionary) -> int:
	if str(feature.get("uses_expression", "")) == "proficiency_bonus":
		return c.proficiency_bonus
	return int(feature.get("uses", 0))


static func activate_feature(c: Character, feature_id: String, options: Dictionary = {}) -> Dictionary:
	if c == null or feature_id.is_empty():
		return {"success": false, "message": "Missing character or feature."}
	var feature := c.get_feature(feature_id)
	if feature.is_empty():
		return {"success": false, "message": "Feature '%s' is not owned." % feature_id}
	var state := get_state(c)
	var pool_id := str(feature.get("resource_id", feature_id))
	var max_uses := feature_max_uses(c, feature)
	var effects: Array = feature.get("effects", [])
	var primary: Dictionary = effects[0] if not effects.is_empty() and effects[0] is Dictionary else {}
	var etype := str(primary.get("type", ""))

	# Pre-checks before spending any use.
	if etype == "size_form_shift" and not bool(options.get("has_space", true)):
		return {"success": false, "message": "Not enough space to change size."}
	if etype == "tremorsense" and not bool(options.get("on_stone", true)):
		return {"success": false, "message": "Must be on or touching a stone surface."}
	if etype == "clockwork_device":
		var now_sec := int(options.get("now_seconds", GameManager.campaign_elapsed_seconds))
		prune_expired_clockwork_devices(c, now_sec)
		var devices: Array = state.get("clockwork_devices", [])
		var max_dev := int(primary.get("max_devices", 3))
		if devices.size() >= max_dev:
			return {"success": false, "message": "Maximum of %d clockwork devices already active." % max_dev}
		var presets: Dictionary = primary.get("device_presets", {}) if primary.get("device_presets") is Dictionary else {}
		var requested_type := str(options.get("device_type", "")).strip_edges()
		var requested_effect := str(options.get("effect", "")).strip_edges()
		var preset: Dictionary = {}
		if not requested_type.is_empty():
			if not presets.has(requested_type):
				return {"success": false, "message": "Unsupported clockwork device type '%s'." % requested_type}
			preset = presets[requested_type]
		elif not requested_effect.is_empty() and presets.has(requested_effect):
			requested_type = requested_effect
			preset = presets[requested_effect]
		var fixed_effect := requested_effect if not requested_effect.is_empty() else str(preset.get("effect", "light"))
		if not preset.is_empty() and requested_effect == requested_type:
			fixed_effect = str(preset.get("effect", fixed_effect))
		var seq := int(state.get("clockwork_device_seq", 0)) + 1
		state["clockwork_device_seq"] = seq
		var duration := int(primary.get("duration_seconds", 28800))
		var device := {
			"device_id": "%s:clockwork:%d" % [c.character_id, seq],
			"feature_id": feature_id,
			"device_type": requested_type if not requested_type.is_empty() else "custom",
			"name": str(preset.get("name", requested_type.capitalize() if not requested_type.is_empty() else "Clockwork Device")),
			"effect": fixed_effect,
			"description": str(preset.get("description", "A Tiny clockwork device that produces %s." % fixed_effect)),
			"action_cost": str(primary.get("toucher_action_cost", "bonus_action")),
			"ac": int(primary.get("ac", 5)),
			"hp": int(primary.get("hp", 1)),
			"duration_seconds": duration,
			"created_at_seconds": now_sec,
			"expires_at_seconds": now_sec + maxi(1, duration),
			"activations": 0,
		}
		devices.append(device)
		state["clockwork_devices"] = devices
		c.creation_choices[STATE_KEY] = state
		return {"success": true, "device": device, "device_id": device["device_id"], "active_devices": devices.size()}

	if max_uses > 0:
		var remaining := int(c.feature_uses.get(pool_id, 0))
		if remaining <= 0:
			return {"success": false, "message": "No remaining uses of %s." % str(feature.get("name", feature_id))}
		c.feature_uses[pool_id] = remaining - 1

	var result := {
		"success": true,
		"feature_id": feature_id,
		"remaining_uses": int(c.feature_uses.get(pool_id, 0)),
		"effect_type": etype,
	}
	match etype:
		"dash_with_temp_hp":
			var thp := c.proficiency_bonus if str(primary.get("temp_hp_expression", "")) == "proficiency_bonus" else int(primary.get("temp_hp", 0))
			if thp > c.temp_hp:
				c.temp_hp = thp
			result["dashed"] = true
			result["temp_hp_granted"] = thp
			result["current_temp_hp"] = c.temp_hp
		"breath_weapon":
			var shape := str(options.get("shape", "cone_15"))
			var shapes: Array = primary.get("shapes", ["cone_15"])
			if shape not in shapes:
				shape = str(shapes[0])
			var dc_ability := str(primary.get("dc_ability", "CON"))
			var dc := 8 + c.ability_scores.get_ability_modifier(dc_ability) + c.proficiency_bonus
			var dmg_dice := _scale_by_level(primary.get("damage_by_character_level", {"1": "1d10"}), c.level)
			var race_data := DataLoader.get_race(c.race_id)
			var lineage := _lineage_data(race_data, str(state.get("lineage", "")))
			var dmg_type := str(lineage.get("breath_damage_type", lineage.get("damage_resistance", "fire")))
			result["shape"] = shape
			result["save_ability"] = str(primary.get("save_ability", "DEX"))
			result["save_dc"] = dc
			result["damage"] = dmg_dice
			result["damage_type"] = dmg_type
		"temporary_flight":
			var fly_feet := c.movement_speed_feet(str(primary.get("speed_equals", "walk")))
			c.set_movement_speed_feet("fly", fly_feet)
			state["active_forms"][feature_id] = {"fly_feet": fly_feet, "duration_seconds": int(primary.get("duration_seconds", 600))}
			result["fly_speed_feet"] = fly_feet
		"size_form_shift":
			var target_size := str(primary.get("target_size", "large")).to_lower()
			var bonus_tiles := int(floor(float(primary.get("speed_bonus_feet", 10)) / 5.0))
			state["active_forms"][feature_id] = {
				"size": target_size,
				"speed_bonus_tiles": bonus_tiles,
				"check_advantage_ability": str(primary.get("check_advantage_ability", "STR")),
				"duration_seconds": int(primary.get("duration_seconds", 600)),
			}
			if bonus_tiles > 0:
				c.add_modifier("stat", "speed", bonus_tiles, 100)
			result["size"] = target_size
			result["speed_bonus_feet"] = int(primary.get("speed_bonus_feet", 10))
			result["check_advantage_ability"] = str(primary.get("check_advantage_ability", "STR"))
		"tremorsense":
			state["active_forms"][feature_id] = {"tremorsense_feet": int(primary.get("range_feet", 60)), "duration_seconds": int(primary.get("duration_seconds", 600))}
			result["tremorsense_feet"] = int(primary.get("range_feet", 60))
		"species_teleport":
			result["range_feet"] = int(primary.get("range_feet", 30))
		"bonus_damage_on_hit":
			result["damage"] = str(primary.get("damage", ""))
			result["damage_type"] = str(primary.get("damage_type", ""))
			if primary.has("speed_reduction_feet"):
				result["speed_reduction_feet"] = int(primary["speed_reduction_feet"])
		"apply_condition_on_hit":
			result["condition"] = str(primary.get("condition", ""))
			result["max_target_size"] = str(primary.get("max_target_size", "large"))
		"damage_reduction_reaction":
			result["dice"] = str(primary.get("dice", "1d12"))
			result["ability"] = str(primary.get("ability", "CON"))
		"retaliation_damage_reaction":
			result["damage"] = str(primary.get("damage", "1d8"))
			result["damage_type"] = str(primary.get("damage_type", "thunder"))
			result["range_feet"] = int(primary.get("range_feet", 60))
	return result


static func prune_expired_clockwork_devices(c: Character, now: int = -1) -> int:
	var state := get_state(c)
	var devices: Variant = state.get("clockwork_devices", [])
	if not devices is Array or devices.is_empty():
		return 0
	var clock := int(GameManager.campaign_elapsed_seconds) if now < 0 else now
	var kept: Array = []
	var removed := 0
	for dev in devices:
		if not dev is Dictionary:
			removed += 1
			continue
		if int(dev.get("hp", 1)) <= 0:
			removed += 1
			continue
		if dev.has("expires_at_seconds") and clock >= int(dev["expires_at_seconds"]):
			removed += 1
			continue
		kept.append(dev)
	state["clockwork_devices"] = kept
	return removed


static func _find_clockwork_device_index(devices: Array, device_ref) -> int:
	if device_ref is int:
		return device_ref if device_ref >= 0 and device_ref < devices.size() else -1
	var target_id := str(device_ref)
	for i in devices.size():
		if devices[i] is Dictionary and str(devices[i].get("device_id", "")) == target_id:
			return i
	return -1


## Any creature touching the clockwork device may spend a Bonus Action to fire its fixed effect.
static func activate_clockwork_device(owner: Character, device_ref, toucher = null, now: int = -1) -> Dictionary:
	if owner == null:
		return {"success": false, "message": "No device owner is available."}
	var clock := int(GameManager.campaign_elapsed_seconds) if now < 0 else now
	prune_expired_clockwork_devices(owner, clock)
	var state := get_state(owner)
	var devices: Variant = state.get("clockwork_devices", [])
	if not devices is Array:
		return {"success": false, "message": "No active clockwork devices."}
	var idx := _find_clockwork_device_index(devices, device_ref)
	if idx < 0:
		return {"success": false, "message": "That clockwork device is not active or has expired."}
	var dev: Dictionary = devices[idx]
	if int(dev.get("hp", 1)) <= 0:
		return {"success": false, "message": "That clockwork device is destroyed."}
	var toucher_id := owner.character_id
	if toucher is Character:
		toucher_id = toucher.character_id
	elif toucher is Dictionary:
		toucher_id = str(toucher.get("id", toucher.get("combat_id", owner.character_id)))
	elif toucher is String and not str(toucher).is_empty():
		toucher_id = str(toucher)
	dev["activations"] = int(dev.get("activations", 0)) + 1
	dev["last_activated_by"] = toucher_id
	devices[idx] = dev
	state["clockwork_devices"] = devices
	return {
		"success": true,
		"device_id": str(dev.get("device_id", "")),
		"device_type": str(dev.get("device_type", "custom")),
		"effect": str(dev.get("effect", "")),
		"action_cost": str(dev.get("action_cost", "bonus_action")),
		"toucher_id": toucher_id,
		"activations": int(dev["activations"]),
		"message": "%s activates (%s)." % [str(dev.get("name", "Clockwork Device")), str(dev.get("effect", ""))],
	}


static func dismantle_clockwork_device(c: Character, index_or_id = 0) -> bool:
	var state := get_state(c)
	var devices: Variant = state.get("clockwork_devices", [])
	if not devices is Array:
		return false
	var idx := _find_clockwork_device_index(devices, index_or_id)
	if idx < 0:
		return false
	devices.remove_at(idx)
	state["clockwork_devices"] = devices
	return true


static func cast_species_spell(c: Character, spell_id: String, use_slot: bool = false, slot_level: int = 0) -> Dictionary:
	var state := get_state(c)
	var gspells: Dictionary = state.get("granted_spells", {})
	if not gspells.has(spell_id):
		return {"success": false, "message": "Spell '%s' is not a granted species spell." % spell_id}
	var rec: Dictionary = gspells[spell_id]
	var ability := str(state.get("spellcasting_ability", "INT"))
	if str(rec.get("free_uses", "")) == "at_will":
		return {"success": true, "spell_id": spell_id, "ability": ability, "used_slot": false, "free_remaining": -1}
	var pool_id := SPELL_POOL_PREFIX + spell_id
	if use_slot:
		var spell_lvl := maxi(1, int(DataLoader.get_spell(spell_id).get("level", 1)))
		var chosen_lvl := slot_level if slot_level >= spell_lvl else spell_lvl
		var pool_kind := "ordinary"
		if SpellSlotRules.remaining(c, "ordinary", chosen_lvl) > 0:
			pool_kind = "ordinary"
		elif SpellSlotRules.remaining(c, "pact", chosen_lvl) > 0:
			pool_kind = "pact"
		else:
			return {"success": false, "message": "No spell slot of level %d available." % chosen_lvl}
		if not SpellSlotRules.spend(c, pool_kind, chosen_lvl):
			return {"success": false, "message": "Could not spend spell slot."}
		return {"success": true, "spell_id": spell_id, "ability": ability, "used_slot": true, "slot_level": chosen_lvl, "free_remaining": int(c.feature_uses.get(pool_id, 0))}
	var rem := int(c.feature_uses.get(pool_id, 0))
	if rem <= 0:
		return {"success": false, "message": "No free uses remaining for %s." % spell_id}
	c.feature_uses[pool_id] = rem - 1
	return {"success": true, "spell_id": spell_id, "ability": ability, "used_slot": false, "free_remaining": rem - 1}


static func on_short_rest(c: Character) -> void:
	if c == null or not has_species_state(c):
		return
	for feature in c.features:
		if str(feature.get("uses_per", "")) == "short_or_long_rest":
			var max_uses := feature_max_uses(c, feature)
			if max_uses > 0:
				var pool_id := str(feature.get("resource_id", feature.get("id", "")))
				c.feature_uses[pool_id] = max_uses


static func on_long_rest(c: Character) -> void:
	if c == null or not has_species_state(c):
		return
	var data := DataLoader.get_race(c.race_id)
	var state := get_state(c)
	for feature in c.features:
		if str(feature.get("uses_per", "")) in ["short_or_long_rest", "long_rest"]:
			var max_uses := feature_max_uses(c, feature)
			if max_uses > 0:
				var pool_id := str(feature.get("resource_id", feature.get("id", "")))
				c.feature_uses[pool_id] = max_uses
	var gspells: Dictionary = state.get("granted_spells", {})
	for sid in gspells:
		var rec: Variant = gspells[sid]
		if not rec is Dictionary or str(rec.get("free_uses", "")) == "at_will":
			continue
		var max_free := c.proficiency_bonus if str(rec.get("free_uses", "")) == "proficiency_bonus" else int(rec.get("free_uses", 1))
		c.feature_uses[SPELL_POOL_PREFIX + str(sid)] = max_free
	# Recover any ResourcePoolRules-backed species pools (e.g. Relentless Endurance).
	var by_level: Variant = data.get("species_features_by_level", {})
	if by_level is Dictionary:
		for lvl_key in by_level:
			if int(lvl_key) > c.level:
				continue
			for raw_feat in by_level[lvl_key]:
				if raw_feat is Dictionary and raw_feat.get("resource_pool") is Dictionary:
					var src_id := str(raw_feat.get("source_instance_id", "species:" + str(raw_feat.get("id", ""))))
					if c.numeric_resource_pools.has(src_id):
						ResourcePoolRules.recover(c, {"resource_pool": raw_feat["resource_pool"]}, src_id, "long_rest_completed")
	# Resourceful (or any species declaring long_rest_heroic_inspiration).
	if bool(data.get("long_rest_heroic_inspiration", false)):
		c.heroic_inspiration = true


static func restore_state(c: Character) -> void:
	if c == null or not has_species_state(c):
		return
	var data := DataLoader.get_race(c.race_id)
	if data.is_empty():
		return
	var state: Dictionary = c.creation_choices[STATE_KEY]
	var by_level: Variant = data.get("species_features_by_level", {})
	if by_level is Dictionary:
		for lvl_key in by_level:
			if int(lvl_key) <= c.level:
				for raw_feat in by_level[lvl_key]:
					if raw_feat is Dictionary:
						_install_species_feature(c, raw_feat, state, false)
	var lineage_data := _lineage_data(data, str(state.get("lineage", "")))
	if not lineage_data.is_empty() and lineage_data.get("granted_feature") is Dictionary:
		_install_species_feature(c, lineage_data["granted_feature"], state, false)


static func saved_error(dto: Dictionary) -> String:
	var fc: Variant = dto.get("creation_choices", {})
	if not fc is Dictionary or not fc.has(STATE_KEY):
		return ""
	var state: Variant = fc[STATE_KEY]
	if not state is Dictionary:
		return "Species state must be an object."
	var rid := str(state.get("race_id", ""))
	if rid != str(dto.get("race_id", "")) or DataLoader.get_race(rid).is_empty():
		return "Species state race_id does not match character."
	return choices_error(rid, state, [], str(dto.get("origin_feat", "")))


static func _lineage_data(race_data: Dictionary, lineage_id: String) -> Dictionary:
	if lineage_id.is_empty():
		return {}
	var opts: Variant = race_data.get("species_choices", {}).get("lineage", {}).get("options", {})
	if opts is Dictionary and opts.get(lineage_id) is Dictionary:
		return opts[lineage_id]
	return {}


static func _install_species_feature(c: Character, raw_feat: Dictionary, state: Dictionary, acquiring: bool) -> void:
	var fid := str(raw_feat.get("id", ""))
	if fid.is_empty():
		return
	if not c.has_feature(fid):
		var copy: Dictionary = raw_feat.duplicate(true)
		# Strip resource_pool from zero_hp_replacement rule object so SharedStepExecutor.validate_zero_hp_replacement_rule accepts it cleanly!
		var pool_def: Dictionary = {}
		if copy.get("type", "") == "zero_hp_replacement" and copy.has("resource_pool"):
			pool_def = {"resource_pool": copy["resource_pool"].duplicate(true)}
			copy.erase("resource_pool")
		c.features.append(copy)
		if acquiring and not pool_def.is_empty():
			if c.character_id.strip_edges().is_empty():
				c.character_id = "pc_%s_%d" % [c.race_id, c.get_instance_id()]
			var src_id := str(copy.get("source_instance_id", "species:" + fid))
			if not c.numeric_resource_pools.has(src_id):
				ResourcePoolRules.acquire(c, pool_def, src_id)
	if acquiring:
		var max_uses := feature_max_uses(c, raw_feat)
		if max_uses > 0:
			var pool_id := str(raw_feat.get("resource_id", fid))
			if not c.feature_uses.has(pool_id):
				c.feature_uses[pool_id] = max_uses
		for eff in raw_feat.get("effects", []):
			if not eff is Dictionary:
				continue
			match str(eff.get("type", "")):
				"damage_resistance":
					var dt := str(eff.get("damage_type", "")).to_lower()
					if not dt.is_empty() and dt not in state["resistances"]:
						state["resistances"].append(dt)
				"species_cantrip_grant":
					for cid in eff.get("cantrips", []):
						var s := str(cid)
						if not state["granted_spells"].has(s):
							_grant_species_spell(c, s, 1, "at_will", "", state)


static func _grant_species_spell(c: Character, spell_id: String, granted_at: int, free_uses: Variant, uses_per: String, state: Dictionary) -> void:
	if spell_id.is_empty() or DataLoader.get_spell(spell_id).is_empty():
		return
	if spell_id not in c.known_spells:
		c.known_spells.append(spell_id)
	state["granted_spells"][spell_id] = {
		"granted_at_level": granted_at,
		"free_uses": free_uses,
		"uses_per": uses_per,
		"ability": str(state.get("spellcasting_ability", "INT")),
	}
	if str(free_uses) != "at_will":
		var pool_id := SPELL_POOL_PREFIX + spell_id
		var count := c.proficiency_bonus if str(free_uses) == "proficiency_bonus" else int(free_uses)
		if not c.feature_uses.has(pool_id):
			c.feature_uses[pool_id] = maxi(1, count)


static func _apply_extra_origin_feat(c: Character, feat_spec: String, picks: Dictionary) -> void:
	var sel := FeatRules.selection(feat_spec)
	var feat_id := str(sel.feat_id)
	var fdata := DataLoader.get_feat(feat_id)
	if fdata.is_empty():
		return
	# Apply proficiency choices (e.g. Skilled) if provided.
	if fdata.has("proficiency_choices") and not picks.is_empty():
		for skill in picks.get("skills", []):
			if str(skill) in DataLoader.VALID_SKILLS and str(skill) not in c.skill_proficiencies:
				c.skill_proficiencies.append(str(skill))
		for tool_id in picks.get("tools", []):
			if not str(tool_id).is_empty():
				ClassProgression.grant_tool_proficiency(c, str(tool_id), "species:feat_%s" % feat_id)
	# Apply spell choices (e.g. Magic Initiate) if provided.
	if fdata.has("spell_choices") and not picks.is_empty():
		for sid in picks.get("cantrips", []) + picks.get("spells", []):
			if not str(sid).is_empty() and str(sid) not in c.known_spells and not DataLoader.get_spell(str(sid)).is_empty():
				c.known_spells.append(str(sid))


static func _scale_by_level(table: Variant, char_level: int) -> String:
	if not table is Dictionary or table.is_empty():
		return "1d10"
	var best_lvl := -1
	var best_val := "1d10"
	for k in table:
		var lvl := int(k)
		if lvl <= char_level and lvl > best_lvl:
			best_lvl = lvl
			best_val = str(table[k])
	return best_val

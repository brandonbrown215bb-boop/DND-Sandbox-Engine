class_name CombatVerbs
extends RefCounted

## Builds the rows for the combat verb list (VerbList, docs/planning/ui-direction.md).
## Rows only point at paths the engine already has: the HUD's spell and feature
## projections, the ordinary-action entries, and CombatState's own action and
## click handlers. Nothing here decides a rule.

## Lets logic checks open lists in a headless run.
static var open_in_tests := false

const COST_LABELS := {"action": "Action", "magic_action": "Action", "bonus_action": "Bonus", "reaction": "Reaction", "free": "Free", "none": "Free"}
const TARGET_KINDS := {
	"enemy": ["single", "multi", "area", "cone", "point"],
	"ally": ["single", "single_ally", "multi", "area", "point"],
	"self": ["self"],
}


static func cost_group(cost: String) -> String:
	match cost:
		"bonus_action":
			return "bonus"
		"reaction":
			return "reaction"
		"free", "none":
			return "free"
	return "action"


static func ordinal(level: int) -> String:
	if level <= 0:
		return "cantrip"
	var suffix := "th"
	if level == 1: suffix = "st"
	elif level == 2: suffix = "nd"
	elif level == 3: suffix = "rd"
	return "%d%s" % [level, suffix]


static func spell_detail(spell: Dictionary) -> String:
	var parts: Array[String] = []
	if str(spell.get("casting_time", "action")) == "bonus_action":
		parts.append("Bonus")
	var level := int(spell.get("level", 0))
	match str(spell.get("_spell_payment_kind", "")):
		"slot":
			parts.append("%s %s" % [ordinal(level), "Pact slot" if str(spell.get("_spell_slot_pool_id", "")) == "pact" else "slot"])
		"free_cast":
			parts.append("%s · free cast" % ordinal(level))
		"points":
			parts.append("%s · points" % ordinal(level))
		"item_charges":
			parts.append("%s · charges" % ordinal(level))
		_:
			parts.append(ordinal(level))
	return " · ".join(parts)


## The text in an old list row's last [brackets], used as the reason a row
## can't be used ("Reaction only", "Move first").
static func bracket_reason(text: String) -> String:
	var open := text.rfind("[")
	var close := text.rfind("]")
	if open < 0 or close < open:
		return ""
	var reason := text.substr(open + 1, close - open - 1)
	return "" if reason == "Unavailable" else reason


## "Extinguish Torch [copy_7] (Action) [Unavailable]" → "Extinguish Torch".
static func clean_label(text: String) -> String:
	var cleaned := RegEx.create_from_string("\\s*\\[[^\\]]*\\]").sub(text, "", true)
	cleaned = RegEx.create_from_string("\\s*\\((Action|Bonus Action|Magic Action|Reaction|Free|free|Utilize)\\)\\s*$").sub(cleaned, "")
	return cleaned.strip_edges()


static func _cost_from_text(text: String) -> String:
	if "Bonus Action" in text: return "bonus_action"
	if "Reaction" in text: return "reaction"
	if "(Free)" in text or "(free)" in text: return "free"
	return "action"


## A spell you aim at enemies: it makes an attack roll, forces a save or deals
## damage, read from its data. Bless, Guidance and Cure Wounds have none of
## these, so they stay off enemy lists and Sacred Flame stays off ally lists.
static func is_hostile(spell: Variant) -> bool:
	if spell is Dictionary:
		if str(spell.get("attack_type", "none")) not in ["", "none"]:
			return true
		for key in spell:
			if str(key) in ["save", "damage", "damage_type"] and spell[key] != null and str(spell[key]) != "":
				return true
			if (spell[key] is Dictionary or spell[key] is Array) and is_hostile(spell[key]):
				return true
	elif spell is Array:
		for entry in spell:
			if is_hostile(entry):
				return true
	return false


static func _player_position(state) -> Vector2i:
	return state.player_entities[state.current_player_idx].get("hex_position", Vector2i.ZERO)


# --- Row sources -----------------------------------------------------------

static func spell_rows(state, target_kind: String = "", target: Variant = null) -> Array[Dictionary]:
	var hud = state.hud
	var rows: Array[Dictionary] = []
	if hud == null or hud.spell_list == null:
		return rows
	hud.build_spell_list()
	var origin := _player_position(state)
	var registered: Array[Dictionary] = hud.spells_registered.duplicate()
	for index in registered.size():
		var spell: Dictionary = registered[index]
		var target_type := str(spell.get("target", "single"))
		if not target_kind.is_empty() and target_type not in TARGET_KINDS.get(target_kind, []):
			continue
		if target_kind == "enemy" and not is_hostile(spell):
			continue
		if target_kind == "ally" and is_hostile(spell):
			continue
		var text: String = hud.spell_list.get_item_text(index)
		var disabled: bool = hud.spell_list.is_item_disabled(index)
		var reason := str(hud.spell_list.get_item_tooltip(index)) if disabled else ""
		if disabled and reason.is_empty():
			reason = bracket_reason(text)
		if not disabled and target is Vector2i:
			var reach: int = state._spell_target_range(spell)
			if reach >= 0 and HexUtils.get_distance(origin, target) > reach:
				disabled = true
				reason = "out of range · %d ft" % (reach * 5)
		var cost := "reaction" if str(spell.get("casting_time", "")) == "reaction" else "bonus_action" if str(spell.get("casting_time", "")) == "bonus_action" else "action"
		var label := str(spell.get("name", spell.get("id", "Spell")))
		var detail := spell_detail(spell)
		# Two sources granting the same spell paid the same way (Ranger list and
		# Favored Enemy, both "1st slot") are one verb to the player.
		if rows.any(func(row): return row.label == label and row.detail == detail and row.disabled == disabled):
			continue
		rows.append({
			"label": label,
			"detail": detail,
			"disabled": disabled,
			"reason": reason,
			"cost": cost_group(cost),
			"run": state.verb_cast_spell.bind(spell, target),
			"preview": state.verb_preview_spell.bind(spell, target),
			"unpreview": state.verb_clear_preview,
		})
	return rows


static func feature_rows(state) -> Array[Dictionary]:
	var hud = state.hud
	var rows: Array[Dictionary] = []
	if hud == null or hud.feature_list == null:
		return rows
	hud.build_feature_list()
	var registered: Array[Dictionary] = hud.features_registered.duplicate()
	for index in registered.size():
		var feature: Dictionary = registered[index]
		var text: String = hud.feature_list.get_item_text(index)
		var cost := str(feature.get("action_cost", feature.get("cost", "")))
		if cost.is_empty():
			cost = _cost_from_text(text)
		var disabled: bool = hud.feature_list.is_item_disabled(index)
		var reason := str(hud.feature_list.get_item_tooltip(index)) if disabled else ""
		if disabled and reason.is_empty():
			reason = bracket_reason(text)
		rows.append({
			"label": clean_label(text),
			"detail": str(COST_LABELS.get(cost, "")),
			"disabled": disabled,
			"reason": reason,
			"tooltip": str(hud.feature_list.get_item_tooltip(index)),
			"cost": cost_group(cost),
			"run": hud.run_feature.bind(feature),
		})
	return rows


static func ordinary_rows(state) -> Array[Dictionary]:
	var hud = state.hud
	var owner: Character = state.active_character
	var rows: Array[Dictionary] = []
	if hud == null or owner == null:
		return rows
	var turn := CombatAction.active_turn_serial
	for action in OrdinaryActionRules.ACTIONS:
		for cost in ["action"] + OrdinaryActionRules.substitute_costs(owner, action):
			var disabled: bool = state.turn_budget != null and not state.turn_budget.can_spend(cost)
			var reason := "no %s left" % str(COST_LABELS.get(cost, cost)).to_lower() if disabled else ""
			if action == "help_check" and CheckHelpRules.options(owner).is_empty():
				disabled = true
				reason = "nothing to lend"
			rows.append({
				"label": str(OrdinaryActionRules.LABELS[action]),
				"detail": str(OrdinaryActionRules.COST_LABELS.get(cost, cost)),
				"disabled": disabled,
				"reason": reason,
				"cost": cost_group(cost),
				"run": hud.run_ordinary_action.bind({"action": action, "cost": cost}, owner, turn),
			})
	return rows


## What a plain d20 needs to hit: the weapon's ability and proficiency, Fighting
## Style, flat attack modifiers, Magic Weapon and +N weapons, against the
## target's AC. A natural 1 always misses; a crit always hits. Advantage, Bless,
## cover and reactions aren't counted (they're decided during the roll).
static func hit_estimate(actor: Character, weapon: Dictionary, target) -> Dictionary:
	var weapon_id := str(weapon.get("id", ""))
	var ability := str(weapon.get("ability", "STR"))
	var properties: Array = weapon.get("properties", [])
	var stronger_dex := actor.ability_scores.get_score("DEX") > actor.ability_scores.get_score("STR")
	if "finesse" in properties:
		ability = "DEX" if stronger_dex else "STR"
	if actor.can_use_martial_arts() and (actor.is_monk_weapon(weapon) or weapon_id == "unarmed_strike") and stronger_dex:
		ability = "DEX"
	if WarlockRules.is_pact_weapon(actor, weapon):
		ability = str(WarlockRules.granted(actor, "pact_weapon").get("attack_ability", "CHA"))
	if actor.has_condition("shillelagh") and weapon_id == actor.shillelagh_weapon_id:
		ability = actor.get_spellcasting_ability()
	var bonus := int(weapon.get("attack_bonus_override", actor.ability_scores.get_ability_modifier(ability) + actor.proficiency_bonus))
	bonus -= actor.exhaustion_level * 2
	bonus += actor.get_attack_style_bonus(weapon) + actor.get_modifier("roll", "attack") + actor.get_modifier("roll", "attack:%s" % ability.to_upper())
	bonus += SpellEffects.magic_weapon_bonus(actor, weapon_id)
	bonus += int(MagicPropertyRules.weapon_copy_bonus(actor, weapon_id).get("attack", 0))
	var armor := 10
	if target is Character:
		armor = target.get_ac()
	elif target is Dictionary:
		armor = SpellEffects.effective_ac(target, int(target.get("armor_class", 10)) + (2 if CombatAction.has_condition(target, "shield_of_faith") else 0))
	var crit := clampi(actor.crit_range, 2, 20)
	var hits := 0
	for natural in range(1, 21):
		if natural >= crit or (natural != 1 and natural + bonus >= armor):
			hits += 1
	return {"bonus": bonus, "ac": armor, "need": clampi(armor - bonus, 2, crit), "chance": hits * 5}


static func odds_text(odds: Dictionary) -> String:
	return "hits on %d+ (%d%%)" % [int(odds.need), int(odds.chance)]


static func attack_row(state, monster: Dictionary, coord: Vector2i) -> Dictionary:
	var actor: Character = state.active_character
	var weapon: Dictionary = DruidRules.current_attack_profile(actor) if DruidRules.is_shaped(actor) else DataLoader.get_item(actor.inventory.get_weapon())
	if weapon.is_empty():
		weapon = CombatAction.unarmed_attack_profile(actor)
	var reach := maxi(1, CombatAction.weapon_range_hexes(weapon))
	var damage := ("%s %s" % [str(weapon.get("damage", "")).split("+")[0], str(weapon.get("damage_type", ""))]).strip_edges()
	var odds := hit_estimate(actor, weapon, monster)
	var row := {
		"label": "Attack · %s" % str(weapon.get("name", "Unarmed strike")),
		"detail": ("Action · %s" % damage if not damage.is_empty() else "Action") + " · " + odds_text(odds),
		"tooltip": "Plain d20 roll: Advantage, Bless, cover and reactions aren't counted.",
		"disabled": false,
		"reason": "",
		"cost": "action",
		"run": state.verb_attack.bind(coord),
		"preview": state.verb_preview_attack.bind(coord),
		"unpreview": state.verb_clear_preview,
	}
	if state.remaining_attack_swings <= 0 and state._attack_action_cost(actor).is_empty():
		row.disabled = true
		row.reason = "no attack left"
	elif not Targeting.is_in_range(_player_position(state), coord, reach):
		row.disabled = true
		row.reason = "out of reach · move closer" if reach <= 1 else "out of range · %d ft" % (reach * 5)
	elif CombatAction.is_charmed_by(actor, monster):
		row.disabled = true
		row.reason = "you are charmed by it"
	return row


static func self_rows(state) -> Array[Dictionary]:
	var hud = state.hud
	var rows: Array[Dictionary] = []
	rows.append_array(ordinary_rows(state))
	if hud.shield_equipment_button != null and hud.shield_equipment_button.visible:
		rows.append({"label": str(hud.shield_equipment_button.text), "detail": "Action", "cost": "action",
			"disabled": hud.shield_equipment_button.disabled, "reason": "can't right now",
			"run": func(): hud.action_selected.emit("toggle_shield", {})})
	var picker: OptionButton = hud.movement_mode_picker
	if picker != null and picker.visible:
		for index in picker.item_count:
			var mode := str(picker.get_item_metadata(index))
			rows.append({"label": "Move: %s" % picker.get_item_text(index), "detail": "current" if index == picker.selected else "", "cost": "free",
				"disabled": index == picker.selected, "reason": "current",
				"run": func(): hud.movement_mode_selected.emit(mode)})
	for button in [hud.flight_up_button, hud.flight_down_button]:
		if button != null and button.visible:
			var delta := 5 if button == hud.flight_up_button else -5
			var altitude := str(hud.flight_altitude_label.text) if hud.flight_altitude_label != null and hud.flight_altitude_label.visible else ""
			rows.append({"label": str(button.text), "detail": "5 ft of movement" + (" · " + altitude if not altitude.is_empty() else ""), "cost": "free", "disabled": button.disabled, "reason": "not now",
				"run": func(): hud.flight_altitude_delta.emit(delta)})
	rows.append_array(spell_rows(state, "self"))
	for row in feature_rows(state):
		if row.cost == "free":
			rows.append(row)
	return rows


## Everything that spends one coin. Attack here starts the classic
## "now click a target" flow, for players who think resource-first.
static func coin_rows(state, kind: String) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	if kind == "action" and state.active_character.class_id != "familiar":
		var can_attack: bool = state.remaining_attack_swings > 0 or not state._attack_action_cost(state.active_character).is_empty()
		rows.append({"label": "Attack…", "detail": "then click a target", "cost": "action", "disabled": not can_attack, "reason": "no attack left",
			"run": func(): state._on_hud_action("attack", {})})
	for row in spell_rows(state):
		if row.cost == kind:
			rows.append(row)
	for row in feature_rows(state):
		if row.cost == kind:
			rows.append(row)
	for row in ordinary_rows(state):
		if row.cost == kind:
			rows.append(row)
	if kind == "reaction" and rows.is_empty():
		rows.append({"label": "Ready" if state.active_character.reaction_available else "Spent", "detail": "", "disabled": true,
			"reason": "the game asks when a reaction can trigger" if state.active_character.reaction_available else "back at the start of your turn"})
	return rows


# --- Opening ---------------------------------------------------------------

static func _can_open(state) -> bool:
	if GameManager.test_mode and not open_in_tests:
		return false
	return state.hud != null and state.hud.has_method("verb_host") and state.hud.verb_host() != null


## Board click with nothing pending: a visible enemy, an ally or yourself
## opens its list. Returns false (the click carries on as before) otherwise.
static func open_for_hex(state, coord: Vector2i, at := Vector2(NAN, NAN)) -> bool:
	if not _can_open(state):
		return false
	var actor: Character = state.active_character
	var origin := _player_position(state)
	var anchor: Vector2 = state.hud.verb_anchor() if is_nan(at.x) else at
	if coord == origin:
		VerbList.open(state.hud.verb_host(), actor.character_name, "your turn", self_rows(state), anchor)
		return true
	for monster in state.monster_entities:
		if not monster.get("is_alive", false) or monster.get("hex_position", Vector2i(-999, -999)) != coord:
			continue
		if not CombatPerception.can_locate_target(actor, monster, origin, coord, state.hex_grid):
			return false
		var rows: Array[Dictionary] = []
		if actor.class_id != "familiar":
			rows.append(attack_row(state, monster, coord))
		rows.append_array(spell_rows(state, "enemy", coord))
		var subtitle := "%d ft away · AC %d" % [HexUtils.get_distance(origin, coord) * 5, int(monster.get("armor_class", 10))]
		VerbList.open(state.hud.verb_host(), str(monster.get("name", "Enemy")), subtitle, rows, anchor)
		return true
	for entry in state.player_entities:
		var ally: Character = entry.get("character")
		if ally == null or ally == actor or entry.get("hex_position", Vector2i(-999, -999)) != coord:
			continue
		var subtitle := "%d ft away · HP %d / %d" % [HexUtils.get_distance(origin, coord) * 5, ally.current_hp, ally.max_hp]
		VerbList.open(state.hud.verb_host(), ally.character_name, subtitle, spell_rows(state, "ally", coord), anchor)
		return true
	return false


static var _tab_target_id := ""

## Tab: the next enemy you can locate, nearest first, with its list opened
## beside it as if clicked. Shift+Tab: show the next party member on the card.
static func cycle(state, step: int, party: bool) -> bool:
	var actor: Character = state.active_character
	if actor == null:
		return false
	if party:
		var shell := state.hud.verb_host() as VttShell
		if shell == null:
			return false
		var members: Array[Character] = []
		for entry in state.player_entities:
			if entry.get("character") is Character:
				members.append(entry.get("character"))
		if members.is_empty():
			return false
		var shown: Character = shell.card.character if shell.card != null else actor
		var next: Character = members[posmod(members.find(shown) + step, members.size())]
		shell.inspect(null if next == actor else next)
		return true
	var origin := _player_position(state)
	var targets: Array = state.monster_entities.filter(func(monster): return monster.get("is_alive", false) and CombatPerception.can_locate_target(actor, monster, origin, monster.get("hex_position", Vector2i(-999, -999)), state.hex_grid))
	if targets.is_empty():
		return false
	targets.sort_custom(func(a, b):
		var da := HexUtils.get_distance(origin, a.get("hex_position"))
		var db := HexUtils.get_distance(origin, b.get("hex_position"))
		return da < db if da != db else str(a.get("id", "")) < str(b.get("id", "")))
	var index := -1
	for i in targets.size():
		if str(targets[i].get("id", "")) == _tab_target_id:
			index = i
	var target: Dictionary = targets[posmod(index + step, targets.size()) if index >= 0 else (0 if step > 0 else targets.size() - 1)]
	_tab_target_id = str(target.get("id", ""))
	VerbList.close_live()
	var coord: Vector2i = target.get("hex_position")
	return open_for_hex(state, coord, hex_anchor(state, coord))


## Where a hex sits on screen, in the verb host's coordinates.
static func hex_anchor(state, coord: Vector2i) -> Vector2:
	var screen := Vector2.ZERO
	var box := state.get_node_or_null("Board3DLayer/Board3DViewportContainer") as SubViewportContainer
	var board := state.get_node_or_null("Board3DLayer/Board3DViewportContainer/Board3DViewport/CombatBoard3D") as CombatBoard3D
	if box != null and board != null and box.is_visible_in_tree():
		var view := board.get_viewport().get_visible_rect().size
		var point := board.project_world_point(CombatBoard3D.hex_world(coord) + Vector3(0, board.top_y(coord) + 0.6, 0))
		screen = box.global_position + point * (box.size / view if view.x > 1.0 else Vector2.ONE)
	else:
		screen = state.hex_grid.get_global_transform_with_canvas() * state.hex_grid.map_to_local(coord)
	var host: Control = state.hud.verb_host()
	return screen - host.global_position if host != null else screen


static func open_for_coin(state, kind: String, anchor: Vector2) -> void:
	if not _can_open(state) or state.active_character == null:
		return
	if kind == "self":
		VerbList.open(state.hud.verb_host(), state.active_character.character_name, "your turn", self_rows(state), anchor, true)
		return
	var title: String = {"action": "Action", "bonus": "Bonus action", "reaction": "Reaction"}.get(kind, kind)
	VerbList.open(state.hud.verb_host(), title, state.active_character.character_name, coin_rows(state, kind), anchor, true)

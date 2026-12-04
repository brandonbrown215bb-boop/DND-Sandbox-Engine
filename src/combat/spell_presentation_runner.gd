## Data-driven VFX & procedural audio presentation runner (visual twin to ADR-0018).
## Purely driven by declarative `definition["presentation"]` or automatic fallbacks
## from `damage_type`, `school`, `shape`, `steps`, and `SharedStepExecutor` outcomes.
## Contains zero spell-ID or feature-ID branches.
class_name SpellPresentationRunner
extends Node2D

signal shake_requested(intensity: float)

const VFX_SHADER_PATH := "res://src/combat/vfx_spell.gdshader"
const RECT_POOL_LIMIT := 16
const PARTICLE_POOL_LIMIT := 6
const AUDIO_POOL_SIZE := 3
const AUDIO_MIX_RATE := 22050.0
const MAX_RECORDED_CUES := 32

const MODE_RUNE_CIRCLE := 0
const MODE_BOLT := 1
const MODE_BURST := 2
const MODE_EMANATION := 3

const VALID_PRIMITIVES := ["rune_circle", "bolt", "burst", "emanation"]
const AREA_SHAPES := ["sphere", "cone", "cube", "cylinder", "emanation", "line", "aura"]
const AREA_TARGET_TYPES := ["area", "aoe", "cone", "sphere", "cube", "emanation", "self_area", "cylinder", "line"]

## Grimoire-harmonized damage_type palettes: [primary, accent, audio_profile, base_shake]
const DAMAGE_PALETTES := {
	"fire": [Color(0.95, 0.36, 0.14, 1.0), Color(1.0, 0.78, 0.32, 1.0), "fire_whoosh", 5.5],
	"radiant": [Color(0.96, 0.80, 0.36, 1.0), Color(1.0, 0.96, 0.76, 1.0), "radiant_chime", 4.5],
	"necrotic": [Color(0.42, 0.68, 0.36, 1.0), Color(0.70, 0.92, 0.56, 1.0), "necrotic_drone", 4.5],
	"cold": [Color(0.36, 0.74, 0.96, 1.0), Color(0.84, 0.96, 1.0, 1.0), "cold_shimmer", 4.0],
	"force": [Color(0.58, 0.46, 0.96, 1.0), Color(0.86, 0.78, 1.0, 1.0), "force_pulse", 5.5],
	"lightning": [Color(0.38, 0.72, 1.0, 1.0), Color(0.92, 0.97, 1.0, 1.0), "lightning_snap", 6.0],
	"acid": [Color(0.54, 0.86, 0.22, 1.0), Color(0.84, 0.98, 0.54, 1.0), "acid_hiss", 4.0],
	"poison": [Color(0.46, 0.76, 0.30, 1.0), Color(0.76, 0.92, 0.46, 1.0), "poison_hiss", 3.5],
	"psychic": [Color(0.84, 0.38, 0.76, 1.0), Color(0.98, 0.74, 0.94, 1.0), "psychic_resonance", 4.0],
	"thunder": [Color(0.54, 0.66, 0.86, 1.0), Color(0.86, 0.92, 1.0, 1.0), "thunder_boom", 7.0],
	"bludgeoning": [Color(0.78, 0.64, 0.42, 1.0), Color(0.94, 0.84, 0.64, 1.0), "impact_thud", 5.0],
	"piercing": [Color(0.82, 0.74, 0.58, 1.0), Color(0.96, 0.92, 0.80, 1.0), "impact_snap", 4.0],
	"slashing": [Color(0.88, 0.48, 0.44, 1.0), Color(0.98, 0.80, 0.72, 1.0), "impact_snap", 4.5],
}

## Emerald/gold healing palette (aligned with grimoire success + focus gold)
const HEAL_PALETTE := [Color(0.36, 0.80, 0.52, 1.0), Color(0.94, 0.82, 0.44, 1.0), "heal_chime", 0.0]

## School fallback palettes (aligned with grimoire brass/arcane/crimson tones)
const SCHOOL_PALETTES := {
	"evocation": [Color(0.89, 0.51, 0.38, 1.0), Color(0.96, 0.80, 0.44, 1.0), "arcane_burst", 4.5],
	"abjuration": [Color(0.44, 0.64, 0.84, 1.0), Color(0.82, 0.90, 0.98, 1.0), "arcane_ward", 2.0],
	"conjuration": [Color(0.78, 0.60, 0.29, 1.0), Color(0.94, 0.79, 0.43, 1.0), "arcane_chime", 3.0],
	"divination": [Color(0.68, 0.78, 0.90, 1.0), Color(0.94, 0.88, 0.64, 1.0), "radiant_chime", 1.5],
	"enchantment": [Color(0.82, 0.48, 0.72, 1.0), Color(0.96, 0.78, 0.90, 1.0), "psychic_resonance", 2.0],
	"illusion": [Color(0.56, 0.50, 0.82, 1.0), Color(0.84, 0.80, 0.98, 1.0), "cold_shimmer", 1.5],
	"necromancy": [Color(0.48, 0.64, 0.42, 1.0), Color(0.78, 0.88, 0.64, 1.0), "necrotic_drone", 3.5],
	"transmutation": [Color(0.76, 0.58, 0.32, 1.0), Color(0.92, 0.82, 0.54, 1.0), "arcane_chime", 3.0],
}

## Grimoire default: brass primary + focus gold accent
const DEFAULT_PALETTE := [Color(0.776, 0.604, 0.290, 1.0), Color(0.941, 0.788, 0.427, 1.0), "arcane_chime", 3.0]

## Audio synthesis profiles: [base_hz, harmonic_ratio, duration_sec, noise_mix, pitch_slide]
const AUDIO_PROFILES := {
	"arcane_chime": [523.25, 1.5, 0.18, 0.08, 1.04],
	"arcane_burst": [330.0, 1.498, 0.20, 0.22, 0.85],
	"arcane_ward": [440.0, 1.25, 0.22, 0.05, 1.12],
	"fire_whoosh": [196.0, 1.5, 0.22, 0.45, 0.72],
	"radiant_chime": [659.25, 1.5, 0.22, 0.04, 1.06],
	"necrotic_drone": [164.81, 1.189, 0.24, 0.18, 0.82],
	"cold_shimmer": [880.0, 1.335, 0.19, 0.12, 1.10],
	"force_pulse": [261.63, 2.0, 0.17, 0.16, 0.78],
	"lightning_snap": [740.0, 1.414, 0.15, 0.42, 0.60],
	"acid_hiss": [311.13, 1.122, 0.20, 0.48, 0.90],
	"poison_hiss": [246.94, 1.189, 0.20, 0.36, 0.86],
	"psychic_resonance": [466.16, 1.06, 0.23, 0.06, 1.08],
	"thunder_boom": [110.0, 1.5, 0.24, 0.35, 0.55],
	"heal_chime": [587.33, 1.5, 0.24, 0.02, 1.15],
	"impact_thud": [130.81, 1.5, 0.14, 0.28, 0.65],
	"impact_snap": [392.0, 1.414, 0.12, 0.30, 0.70],
	"fizzle": [220.0, 1.12, 0.12, 0.25, 0.72],
}

var last_plan: Dictionary = {}
var recorded_cues: Array[Dictionary] = []

var _shader: Shader = null
var _rect_pool: Array[Dictionary] = []
var _particle_pool: Array[Dictionary] = []
var _audio_pool: Array[AudioStreamPlayer] = []
var _active_tweens: Array[Tween] = []
var _audio_cursor := 0


func _exit_tree() -> void:
	clear_active_effects()


## Stop all running tweens and reset pooled visuals cleanly.
func clear_active_effects() -> void:
	for tween in _active_tweens:
		if tween != null and tween.is_valid():
			tween.kill()
	_active_tweens.clear()
	for slot in _rect_pool:
		var node: ColorRect = slot.get("node")
		if is_instance_valid(node):
			node.visible = false
		slot["busy"] = false
	for slot in _particle_pool:
		var particles: GPUParticles2D = slot.get("node")
		if is_instance_valid(particles):
			particles.emitting = false
			particles.visible = false
		slot["busy"] = false
	for player in _audio_pool:
		if is_instance_valid(player):
			player.stop()


## Pure data-driven presentation resolver. Zero spell-ID or feature-ID branches.
static func resolve_plan(definition: Dictionary, events: Array = []) -> Dictionary:
	var pres: Dictionary = definition.get("presentation", {}) if definition.get("presentation") is Dictionary else {}
	var damage_type := _extract_damage_type(definition, events)
	var school := str(definition.get("school", "")).strip_edges().to_lower()
	var is_heal := _is_healing_definition(definition, events, damage_type)
	var is_area := _is_area_definition(definition)
	var is_self_only := _is_self_only_definition(definition) and not is_area

	# 1. Resolve palette + base audio + base shake
	var primary_color: Color = DEFAULT_PALETTE[0]
	var accent_color: Color = DEFAULT_PALETTE[1]
	var audio_profile: String = DEFAULT_PALETTE[2]
	var shake: float = float(DEFAULT_PALETTE[3])
	var palette_source := "default"

	if not damage_type.is_empty() and DAMAGE_PALETTES.has(damage_type):
		var pal: Array = DAMAGE_PALETTES[damage_type]
		primary_color = pal[0]
		accent_color = pal[1]
		audio_profile = str(pal[2])
		shake = float(pal[3])
		palette_source = "damage_type:%s" % damage_type
	elif is_heal:
		primary_color = HEAL_PALETTE[0]
		accent_color = HEAL_PALETTE[1]
		audio_profile = str(HEAL_PALETTE[2])
		shake = float(HEAL_PALETTE[3])
		palette_source = "heal"
	elif not school.is_empty() and SCHOOL_PALETTES.has(school):
		var pal: Array = SCHOOL_PALETTES[school]
		primary_color = pal[0]
		accent_color = pal[1]
		audio_profile = str(pal[2])
		shake = float(pal[3])
		palette_source = "school:%s" % school

	# Explicit declarative overrides in definition["presentation"]
	if pres.has("color"):
		var parsed := _parse_color(pres["color"], primary_color)
		primary_color = parsed
		palette_source = "presentation"
		if not pres.has("accent_color"):
			accent_color = primary_color.lightened(0.32)
	if pres.has("accent_color"):
		accent_color = _parse_color(pres["accent_color"], accent_color)
	if pres.has("audio_profile") and str(pres["audio_profile"]).strip_edges() != "":
		audio_profile = str(pres["audio_profile"]).strip_edges().to_lower()
	if pres.has("shake") and (pres["shake"] is int or pres["shake"] is float):
		shake = clampf(float(pres["shake"]), 0.0, 16.0)
	var hitstop := 0.0
	if pres.has("hitstop") and (pres["hitstop"] is int or pres["hitstop"] is float):
		hitstop = clampf(float(pres["hitstop"]), 0.0, 0.12)

	# 2. Resolve primitives sequence
	var primitives: Array[String] = []
	if pres.has("primitive"):
		primitives = _resolve_explicit_primitives(pres["primitive"])
	if primitives.is_empty():
		if is_area:
			primitives = ["rune_circle", "emanation", "burst"]
		elif is_self_only:
			primitives = ["rune_circle", "emanation"]
		else:
			primitives = ["rune_circle", "bolt", "burst"]

	var delivery_primitive := "rune_circle"
	if "bolt" in primitives:
		delivery_primitive = "bolt"
	elif "emanation" in primitives:
		delivery_primitive = "emanation"
	elif "burst" in primitives:
		delivery_primitive = "burst"

	var impact_primitive := ""
	if "burst" in primitives:
		impact_primitive = "burst"
	elif "emanation" in primitives:
		impact_primitive = "emanation"

	# 3. Analyze SharedStepExecutor presentation_events for impact intensity
	var any_hit_or_failed := false
	var any_miss_or_saved := false
	var normalized_events: Array[Dictionary] = []
	for ev in events:
		if not ev is Dictionary:
			continue
		var copy: Dictionary = ev.duplicate(true)
		normalized_events.append(copy)
		var outcome := str(copy.get("outcome", "")).to_lower()
		if outcome in ["hit", "failed_save", "damage", "heal", "condition"]:
			any_hit_or_failed = true
		elif outcome in ["miss", "successful_save"]:
			any_miss_or_saved = true

	var all_missed_or_saved := (not normalized_events.is_empty()) and any_miss_or_saved and not any_hit_or_failed
	var impact_intensity := 0.45 if all_missed_or_saved else 1.0
	if all_missed_or_saved:
		shake *= 0.25
		hitstop = 0.0

	return {
		"palette_source": palette_source,
		"damage_type": damage_type,
		"school": school,
		"primary_color": primary_color,
		"accent_color": accent_color,
		"primitives": primitives,
		"delivery_primitive": delivery_primitive,
		"impact_primitive": impact_primitive,
		"audio_profile": audio_profile,
		"shake": shake,
		"hitstop": hitstop,
		"impact_intensity": impact_intensity,
		"any_hit_or_failed_save": any_hit_or_failed,
		"all_missed_or_saved": all_missed_or_saved,
		"is_area": is_area,
		"is_heal": is_heal,
		"events": normalized_events,
	}


## Play visual + procedural audio presentation for a cast or feature activation.
## Headless-safe: records the resolved plan deterministically and skips GPU/audio work.
func play_cast(caster_hex: Vector2i, target_hexes: Array, definition: Dictionary, events: Array = []) -> Dictionary:
	var plan := resolve_plan(definition, events)
	var normalized_targets: Array[Vector2i] = []
	for t in target_hexes:
		if t is Vector2i:
			normalized_targets.append(t)
	if normalized_targets.is_empty():
		normalized_targets.append(caster_hex)

	last_plan = plan
	recorded_cues.append({
		"caster_hex": caster_hex,
		"target_hexes": normalized_targets.duplicate(),
		"plan": plan,
	})
	if recorded_cues.size() > MAX_RECORDED_CUES:
		recorded_cues.remove_at(0)

	if _is_headless() or not is_inside_tree():
		return plan

	var reduce_motion := _reduce_motion_enabled()
	var dur_scale := 0.55 if reduce_motion else 1.0
	var caster_pos := HexUtils.hex_to_pixel(caster_hex)
	var primary_color: Color = plan["primary_color"]
	var accent_color: Color = plan["accent_color"]
	var primitives: Array = plan["primitives"]

	# Build per-hex outcome intensity map from presentation_events
	var hex_intensity: Dictionary = {}
	for ev in plan["events"]:
		var coord: Variant = ev.get("target_coord", null)
		if not coord is Vector2i:
			continue
		var outcome := str(ev.get("outcome", "")).to_lower()
		var score := 1.0 if outcome in ["hit", "failed_save", "damage", "heal", "condition"] else 0.45
		hex_intensity[coord] = maxf(float(hex_intensity.get(coord, 0.0)), score)

	# 1. Caster rune circle
	if "rune_circle" in primitives:
		_spawn_shader_fx(
			MODE_RUNE_CIRCLE,
			caster_pos,
			Vector2(104.0, 104.0),
			0.0,
			primary_color,
			accent_color,
			0.95,
			0.38 * dur_scale,
			0.0
		)

	# 2. Delivery: bolt or emanation
	var impact_delay := 0.08 * dur_scale
	if "bolt" in primitives:
		impact_delay = 0.22 * dur_scale
		for target_hex in normalized_targets:
			var target_pos := HexUtils.hex_to_pixel(target_hex)
			var delta := target_pos - caster_pos
			if delta.length() < 4.0:
				continue
			_spawn_bolt_fx(caster_pos, target_pos, primary_color, accent_color, 0.22 * dur_scale)
	elif "emanation" in primitives:
		var center_pos := _average_hex_pixel(normalized_targets)
		var radius_px := 156.0 if bool(plan["is_area"]) else 112.0
		_spawn_shader_fx(
			MODE_EMANATION,
			center_pos,
			Vector2(radius_px, radius_px),
			0.0,
			primary_color,
			accent_color,
			0.90,
			0.52 * dur_scale,
			0.06 * dur_scale
		)

	# 3. Impact bursts + particles
	if "burst" in primitives:
		for target_hex in normalized_targets:
			var target_pos := HexUtils.hex_to_pixel(target_hex)
			var intensity := float(hex_intensity.get(target_hex, plan["impact_intensity"]))
			var size_px := 112.0 if intensity >= 0.8 else 72.0
			_spawn_shader_fx(
				MODE_BURST,
				target_pos,
				Vector2(size_px, size_px),
				0.0,
				primary_color,
				accent_color,
				intensity,
				0.36 * dur_scale,
				impact_delay
			)
			if not reduce_motion and intensity >= 0.75:
				_spawn_particle_burst(target_pos, primary_color, accent_color, impact_delay)

	# 4. Procedural audio
	var sound_profile := "fizzle" if bool(plan["all_missed_or_saved"]) else str(plan["audio_profile"])
	_play_procedural_audio(sound_profile, 0.65 if bool(plan["all_missed_or_saved"]) else 1.0)

	# 5. Optional screen shake notification
	var shake_val := float(plan["shake"])
	if shake_val > 0.05 and not reduce_motion:
		shake_requested.emit(shake_val)

	return plan


# --- Internal resolution helpers ---

static func _extract_damage_type(definition: Dictionary, events: Array) -> String:
	var direct := str(definition.get("damage_type", "")).strip_edges().to_lower()
	if not direct.is_empty():
		return direct
	var components: Variant = definition.get("damage_components", null)
	if components is Array:
		for comp in components:
			if comp is Dictionary:
				var dt := str(comp.get("damage_type", "")).strip_edges().to_lower()
				if not dt.is_empty():
					return dt
	var steps: Variant = definition.get("steps", null)
	if steps is Array:
		for step in steps:
			if not step is Dictionary:
				continue
			var dt := str(step.get("damage_type", "")).strip_edges().to_lower()
			if not dt.is_empty():
				return dt
			var step_comps: Variant = step.get("damage_components", null)
			if step_comps is Array:
				for comp in step_comps:
					if comp is Dictionary:
						var cdt := str(comp.get("damage_type", "")).strip_edges().to_lower()
						if not cdt.is_empty():
							return cdt
	for ev in events:
		if ev is Dictionary:
			var edt := str(ev.get("damage_type", "")).strip_edges().to_lower()
			if not edt.is_empty():
				return edt
	return ""


static func _is_healing_definition(definition: Dictionary, events: Array, damage_type: String) -> bool:
	if not damage_type.is_empty():
		return false
	for ev in events:
		if ev is Dictionary and str(ev.get("outcome", "")).to_lower() == "heal":
			return true
	var effects: Variant = definition.get("effects", null)
	if effects is Array:
		for eff in effects:
			if eff is Dictionary and str(eff.get("type", "")).to_lower() in ["heal", "heal_self", "temp_hp"]:
				return true
	var steps: Variant = definition.get("steps", null)
	if steps is Array:
		for step in steps:
			if not step is Dictionary:
				continue
			var step_effects: Variant = step.get("effects", null)
			if step_effects is Array:
				for eff in step_effects:
					if eff is Dictionary and str(eff.get("type", "")).to_lower() in ["heal", "heal_self", "temp_hp"]:
						return true
	return false


static func _is_area_definition(definition: Dictionary) -> bool:
	var shape := str(definition.get("shape", "")).strip_edges().to_lower()
	if shape in AREA_SHAPES:
		return true
	var target_type := str(definition.get("target_type", definition.get("target", ""))).strip_edges().to_lower()
	if target_type in AREA_TARGET_TYPES:
		return true
	if definition.has("area") and definition["area"] is Dictionary and not definition["area"].is_empty():
		return true
	var steps: Variant = definition.get("steps", null)
	if steps is Array:
		for step in steps:
			if not step is Dictionary:
				continue
			if str(step.get("target", "")).strip_edges().to_lower() == "area":
				return true
			if str(step.get("shape", "")).strip_edges().to_lower() in AREA_SHAPES:
				return true
	return false


static func _is_self_only_definition(definition: Dictionary) -> bool:
	var target_type := str(definition.get("target_type", definition.get("target", ""))).strip_edges().to_lower()
	if target_type == "self":
		return true
	var steps: Variant = definition.get("steps", null)
	if steps is Array and not steps.is_empty():
		for step in steps:
			if step is Dictionary and str(step.get("target", "target")).strip_edges().to_lower() != "self":
				return false
		return true
	return false


static func _resolve_explicit_primitives(raw: Variant) -> Array[String]:
	var result: Array[String] = []
	if raw is String:
		var key: String = str(raw).strip_edges().to_lower()
		match key:
			"bolt":
				return ["rune_circle", "bolt", "burst"]
			"emanation":
				return ["rune_circle", "emanation", "burst"]
			"burst":
				return ["rune_circle", "burst"]
			"rune_circle":
				return ["rune_circle"]
		return result
	if raw is Array:
		for item in raw:
			var key: String = str(item).strip_edges().to_lower()
			if key in VALID_PRIMITIVES and key not in result:
				result.append(key)
	return result


static func _parse_color(raw: Variant, fallback: Color) -> Color:
	if raw is Color:
		return raw
	if raw is String:
		var s: String = str(raw).strip_edges()
		if Color.html_is_valid(s):
			return Color.html(s)
		return Color.from_string(s, fallback)
	if raw is Array and raw.size() >= 3:
		var a := float(raw[3]) if raw.size() >= 4 else 1.0
		return Color(float(raw[0]), float(raw[1]), float(raw[2]), a)
	return fallback


static func _is_headless() -> bool:
	return DisplayServer.get_name() == "headless"


static func _reduce_motion_enabled() -> bool:
	return Settings != null and bool(Settings.reduce_ui_motion)


static func _average_hex_pixel(hexes: Array[Vector2i]) -> Vector2:
	if hexes.is_empty():
		return Vector2.ZERO
	var total := Vector2.ZERO
	for h in hexes:
		total += HexUtils.hex_to_pixel(h)
	return total / float(hexes.size())


# --- Pooled visual primitives ---

func _ensure_shader() -> Shader:
	if _shader == null and ResourceLoader.exists(VFX_SHADER_PATH):
		_shader = load(VFX_SHADER_PATH) as Shader
	return _shader


func _acquire_rect_slot() -> Dictionary:
	for slot in _rect_pool:
		if not bool(slot["busy"]):
			slot["busy"] = true
			return slot
	if _rect_pool.size() < RECT_POOL_LIMIT:
		var rect := ColorRect.new()
		rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rect.visible = false
		rect.z_index = 90
		var mat := ShaderMaterial.new()
		mat.shader = _ensure_shader()
		rect.material = mat
		add_child(rect)
		var slot := {"node": rect, "material": mat, "busy": true}
		_rect_pool.append(slot)
		return slot
	# Reuse oldest slot if pool is saturated
	var fallback: Dictionary = _rect_pool[0]
	fallback["busy"] = true
	return fallback


func _spawn_shader_fx(mode: int, world_pos: Vector2, rect_size: Vector2, rot: float, primary_color: Color, accent_color: Color, intensity: float, duration: float, delay: float) -> void:
	var slot := _acquire_rect_slot()
	var rect: ColorRect = slot["node"]
	var mat: ShaderMaterial = slot["material"]
	if not is_instance_valid(rect) or mat == null:
		slot["busy"] = false
		return

	rect.size = rect_size
	rect.pivot_offset = rect_size * 0.5
	rect.position = world_pos - rect_size * 0.5
	rect.rotation = rot
	mat.set_shader_parameter("mode", mode)
	mat.set_shader_parameter("progress", 0.0)
	mat.set_shader_parameter("primary_color", primary_color)
	mat.set_shader_parameter("accent_color", accent_color)
	mat.set_shader_parameter("intensity", intensity)

	var tween := create_tween()
	_track_tween(tween)
	if delay > 0.0:
		rect.visible = false
		tween.tween_interval(delay)
		tween.tween_callback(func():
			if is_instance_valid(rect):
				rect.visible = true
		)
	else:
		rect.visible = true
	tween.tween_method(func(val: float):
		if is_instance_valid(rect) and mat != null:
			mat.set_shader_parameter("progress", val)
	, 0.0, 1.0, maxf(duration, 0.05))
	tween.tween_callback(func():
		if is_instance_valid(rect):
			rect.visible = false
		slot["busy"] = false
		_active_tweens.erase(tween)
	)


func _spawn_bolt_fx(from_pos: Vector2, to_pos: Vector2, primary_color: Color, accent_color: Color, duration: float) -> void:
	var slot := _acquire_rect_slot()
	var rect: ColorRect = slot["node"]
	var mat: ShaderMaterial = slot["material"]
	if not is_instance_valid(rect) or mat == null:
		slot["busy"] = false
		return

	var delta := to_pos - from_pos
	var angle := delta.angle()
	var bolt_len := clampf(delta.length() * 0.55, 52.0, 128.0)
	var rect_size := Vector2(bolt_len, 38.0)

	rect.size = rect_size
	rect.pivot_offset = rect_size * 0.5
	rect.rotation = angle
	rect.position = from_pos - rect_size * 0.5
	rect.visible = true
	mat.set_shader_parameter("mode", MODE_BOLT)
	mat.set_shader_parameter("progress", 0.0)
	mat.set_shader_parameter("primary_color", primary_color)
	mat.set_shader_parameter("accent_color", accent_color)
	mat.set_shader_parameter("intensity", 1.15)

	var tween := create_tween()
	_track_tween(tween)
	tween.set_parallel(true)
	tween.tween_property(rect, "position", to_pos - rect_size * 0.5, maxf(duration, 0.06)).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tween.tween_method(func(val: float):
		if is_instance_valid(rect) and mat != null:
			mat.set_shader_parameter("progress", val)
	, 0.0, 1.0, maxf(duration, 0.06))
	tween.chain().tween_callback(func():
		if is_instance_valid(rect):
			rect.visible = false
		slot["busy"] = false
		_active_tweens.erase(tween)
	)


func _acquire_particle_slot() -> Dictionary:
	for slot in _particle_pool:
		if not bool(slot["busy"]):
			slot["busy"] = true
			return slot
	if _particle_pool.size() < PARTICLE_POOL_LIMIT:
		var particles := GPUParticles2D.new()
		particles.one_shot = true
		particles.explosiveness = 0.92
		particles.amount = 18
		particles.lifetime = 0.36
		particles.emitting = false
		particles.visible = false
		particles.z_index = 95
		var pmat := ParticleProcessMaterial.new()
		pmat.direction = Vector3(0.0, 0.0, 0.0)
		pmat.spread = 180.0
		pmat.gravity = Vector3.ZERO
		pmat.initial_velocity_min = 48.0
		pmat.initial_velocity_max = 132.0
		pmat.damping_min = 120.0
		pmat.damping_max = 200.0
		pmat.scale_min = 2.5
		pmat.scale_max = 5.5
		particles.process_material = pmat
		add_child(particles)
		var slot := {"node": particles, "material": pmat, "busy": true}
		_particle_pool.append(slot)
		return slot
	var fallback: Dictionary = _particle_pool[0]
	fallback["busy"] = true
	return fallback


func _spawn_particle_burst(world_pos: Vector2, primary_color: Color, accent_color: Color, delay: float) -> void:
	var slot := _acquire_particle_slot()
	var particles: GPUParticles2D = slot["node"]
	var pmat: ParticleProcessMaterial = slot["material"]
	if not is_instance_valid(particles) or pmat == null:
		slot["busy"] = false
		return

	particles.position = world_pos
	pmat.color = primary_color.lerp(accent_color, 0.45)

	var tween := create_tween()
	_track_tween(tween)
	if delay > 0.0:
		tween.tween_interval(delay)
	tween.tween_callback(func():
		if is_instance_valid(particles):
			particles.visible = true
			particles.restart()
			particles.emitting = true
	)
	tween.tween_interval(particles.lifetime + 0.08)
	tween.tween_callback(func():
		if is_instance_valid(particles):
			particles.emitting = false
			particles.visible = false
		slot["busy"] = false
		_active_tweens.erase(tween)
	)


func _track_tween(tween: Tween) -> void:
	if tween != null:
		_active_tweens.append(tween)


# --- Procedural AudioStreamGenerator synth ---

func _ensure_audio_pool() -> void:
	if not _audio_pool.is_empty():
		return
	var bus_name := "SFX" if AudioServer.get_bus_index("SFX") >= 0 else "Master"
	for i in AUDIO_POOL_SIZE:
		var player := AudioStreamPlayer.new()
		player.bus = bus_name
		var gen := AudioStreamGenerator.new()
		gen.mix_rate = AUDIO_MIX_RATE
		gen.buffer_length = 0.30
		player.stream = gen
		add_child(player)
		_audio_pool.append(player)


func _play_procedural_audio(profile_name: String, gain_scale: float = 1.0) -> void:
	if _is_headless() or not is_inside_tree():
		return
	var master_vol := float(Settings.master_volume) if Settings != null else 1.0
	var sfx_vol := float(Settings.sfx_volume) if Settings != null else 1.0
	if master_vol <= 0.001 or sfx_vol <= 0.001:
		return
	var bus_idx := AudioServer.get_bus_index("SFX")
	if bus_idx < 0:
		bus_idx = AudioServer.get_bus_index("Master")
	if bus_idx >= 0 and AudioServer.is_bus_mute(bus_idx):
		return

	_ensure_audio_pool()
	if _audio_pool.is_empty():
		return

	var player: AudioStreamPlayer = _audio_pool[_audio_cursor % _audio_pool.size()]
	_audio_cursor = (_audio_cursor + 1) % _audio_pool.size()
	if not is_instance_valid(player):
		return

	var params: Array = AUDIO_PROFILES.get(profile_name, AUDIO_PROFILES["arcane_chime"])
	var base_hz := float(params[0])
	var harmonic_ratio := float(params[1])
	var duration := float(params[2])
	var noise_mix := float(params[3])
	var pitch_slide := float(params[4])

	player.volume_db = linear_to_db(clampf(0.28 * gain_scale, 0.001, 1.0))
	player.play()
	var playback := player.get_stream_playback() as AudioStreamGeneratorPlayback
	if playback == null:
		return

	var total_frames := mini(int(AUDIO_MIX_RATE * duration), playback.get_frames_available())
	var phase_a := 0.0
	var phase_b := 0.0
	var noise_state := 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(profile_name) ^ int(Time.get_ticks_usec() & 0xFFFF)

	for idx in total_frames:
		var t := float(idx) / maxf(float(total_frames), 1.0)
		var env := minf(t / 0.06, 1.0) * pow(1.0 - t, 1.65)
		var freq := lerpf(base_hz, base_hz * pitch_slide, t)
		phase_a += TAU * freq / AUDIO_MIX_RATE
		phase_b += TAU * (freq * harmonic_ratio) / AUDIO_MIX_RATE
		var tone := sin(phase_a) * 0.65 + sin(phase_b) * 0.35
		# Simple one-pole low-pass noise for whoosh/crackle texture
		noise_state = lerpf(noise_state, rng.randf_range(-1.0, 1.0), 0.25)
		var sample := (tone * (1.0 - noise_mix) + noise_state * noise_mix) * env
		playback.push_frame(Vector2(sample, sample))

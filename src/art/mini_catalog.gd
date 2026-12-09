## Cached catalog and runtime loader for sculpted Species × Class 3D miniatures.
## Reads res://assets/minis/manifest.json and caches parsed GLB meshes + linear mipmapped textures.
class_name MiniCatalog
extends RefCounted

const MANIFEST_PATH := "res://assets/minis/manifest.json"
const MINIS_DIR := "res://assets/minis/"
const SHADER_PATH := "res://src/art/mini_sculpt.gdshader"
const STAT_SCULPT_OVERRIDE := "stat_sculpt"
const FINISH_OPTIONS := ["sundrop_tinted", "sundrop_ivory", "pewter_bronze"]

static var _manifest_loaded := false
static var _entries: Dictionary = {} # model_id -> Dictionary
static var _ordered_ids: Array[String] = []
static var _cache: Dictionary = {} # model_id -> {mesh, aabb, norm_tex, detail_tex, meta}
static var _shader_cache: Shader = null


static func _ensure_manifest() -> void:
	if _manifest_loaded:
		return
	_manifest_loaded = true
	_entries.clear()
	_ordered_ids.clear()
	if not FileAccess.file_exists(MANIFEST_PATH):
		return
	var raw := FileAccess.get_file_as_string(MANIFEST_PATH)
	var parsed: Variant = JSON.parse_string(raw)
	if not (parsed is Dictionary):
		return
	var models: Variant = parsed.get("models", [])
	if not (models is Array):
		return
	for item in models:
		if not (item is Dictionary):
			continue
		var model_id := str(item.get("name", "")).strip_edges()
		if model_id.is_empty():
			continue
		_entries[model_id] = item
		_ordered_ids.append(model_id)


static func has_model(model_id: String) -> bool:
	_ensure_manifest()
	return _entries.has(model_id)


static func model_meta(model_id: String) -> Dictionary:
	_ensure_manifest()
	return _entries.get(model_id, {})


static func normalize_slug(raw: String) -> String:
	return raw.strip_edges().to_lower().replace("-", "_").replace(" ", "_")


static func _primary_class_id(ch: Character) -> String:
	if ch == null:
		return ""
	var cid := normalize_slug(str(ch.class_id))
	if not cid.is_empty():
		return cid
	if ch.class_levels is Dictionary and not ch.class_levels.is_empty():
		var best_cls := ""
		var best_lvl := -1
		for k in ch.class_levels.keys():
			var lvl := int(ch.class_levels[k])
			if lvl > best_lvl:
				best_lvl = lvl
				best_cls = normalize_slug(str(k))
		return best_cls
	return ""


## Resolve the auto-matched miniature ID for a race_id + class_id pair (ignoring overrides).
static func auto_id_for(race_id: String, class_id: String) -> String:
	_ensure_manifest()
	var r := normalize_slug(race_id)
	var c := normalize_slug(class_id)
	if r.is_empty() or c.is_empty():
		return ""
	var candidate := "whole_%s_%s" % [r, c]
	return candidate if _entries.has(candidate) else ""


## Resolve the active sculpted miniature ID for a Character.
## Returns "" when the character should fall back to procedural StatSculpt (e.g., Wild Shape,
## explicit "stat_sculpt" override, or unmapped species/class like Artificer/Mystic).
static func resolve_id(ch: Character) -> String:
	_ensure_manifest()
	if ch == null:
		return ""
	if DruidRules.is_shaped(ch):
		return ""
	var ov := str(ch.mini_override).strip_edges()
	if not ov.is_empty():
		if ov == STAT_SCULPT_OVERRIDE:
			return ""
		return ov if _entries.has(ov) else ""
	return auto_id_for(str(ch.race_id), _primary_class_id(ch))


static func _pretty_token(slug: String) -> String:
	var parts := slug.replace("_", " ").split(" ", false)
	for i in range(parts.size()):
		parts[i] = parts[i].capitalize()
	return " ".join(parts)


static func display_label(model_id: String) -> String:
	if model_id.is_empty():
		return "Auto — Match Species & Class"
	if model_id == STAT_SCULPT_OVERRIDE:
		return "Classic StatSculpt Pawn"
	_ensure_manifest()
	var meta: Dictionary = _entries.get(model_id, {})
	if not meta.is_empty():
		return "%s · %s" % [_pretty_token(str(meta.get("race", ""))), _pretty_token(str(meta.get("class", "")))]
	return _pretty_token(model_id.trim_prefix("whole_"))


## Ordered picker options: [{id, label, race, class}] for all available sculpted figures.
static func list_options() -> Array[Dictionary]:
	_ensure_manifest()
	var out: Array[Dictionary] = []
	for model_id in _ordered_ids:
		var meta: Dictionary = _entries[model_id]
		out.append({
			"id": model_id,
			"label": display_label(model_id),
			"race": str(meta.get("race", "")),
			"class": str(meta.get("class", "")),
		})
	return out


static func _get_shader() -> Shader:
	if _shader_cache == null:
		_shader_cache = load(SHADER_PATH) as Shader
	return _shader_cache


static func _find_first_mesh_instance(node: Node) -> MeshInstance3D:
	if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
		return node as MeshInstance3D
	for child in node.get_children():
		var found := _find_first_mesh_instance(child)
		if found != null:
			return found
	return null


static func _make_linear_mip_tex(src: Texture2D) -> ImageTexture:
	if src == null:
		return null
	var img := src.get_image()
	if img == null or img.is_empty():
		return null
	var copy := img.duplicate() as Image
	copy.generate_mipmaps()
	return ImageTexture.create_from_image(copy)


## Load and cache a sculpted miniature GLB by model_id.
## Returns {mesh, aabb, norm_tex, detail_tex, meta} or {} on failure.
static func load_mini(model_id: String) -> Dictionary:
	_ensure_manifest()
	if model_id.is_empty() or not _entries.has(model_id):
		return {}
	if _cache.has(model_id):
		return _cache[model_id]
	var res_path := MINIS_DIR + model_id + ".glb"
	var abs_path := ProjectSettings.globalize_path(res_path)
	if not FileAccess.file_exists(res_path) and not FileAccess.file_exists(abs_path):
		return {}
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	var err := doc.append_from_file(abs_path, state)
	if err != OK:
		push_warning("MiniCatalog: failed to load %s (err=%d)" % [res_path, err])
		return {}
	var scene := doc.generate_scene(state)
	if scene == null:
		return {}
	var mi := _find_first_mesh_instance(scene)
	if mi == null or mi.mesh == null:
		scene.free()
		return {}
	var mesh: Mesh = mi.mesh
	var aabb: AABB = mesh.get_aabb()
	var norm_tex: Texture2D = null
	var detail_tex: Texture2D = null
	var src_mat := mi.get_active_material(0)
	if src_mat == null and mesh.get_surface_count() > 0:
		src_mat = mesh.surface_get_material(0)
	if src_mat is StandardMaterial3D:
		var sm := src_mat as StandardMaterial3D
		norm_tex = _make_linear_mip_tex(sm.emission_texture)
		detail_tex = _make_linear_mip_tex(sm.albedo_texture)
	scene.free()
	var entry := {
		"mesh": mesh,
		"aabb": aabb,
		"norm_tex": norm_tex,
		"detail_tex": detail_tex,
		"meta": _entries[model_id],
	}
	_cache[model_id] = entry
	return entry


## Build a ShaderMaterial configured for one of the tabletop finishes.
static func make_material(loaded: Dictionary, finish: String = "sundrop_tinted") -> ShaderMaterial:
	var shader := _get_shader()
	if shader == null or loaded.is_empty():
		return null
	var mat := ShaderMaterial.new()
	mat.shader = shader
	if loaded.get("norm_tex") != null:
		mat.set_shader_parameter("normal_os", loaded["norm_tex"])
	if loaded.get("detail_tex") != null:
		mat.set_shader_parameter("detail_map", loaded["detail_tex"])
	apply_finish(mat, loaded.get("meta", {}), finish)
	return mat


static func apply_finish(mat: ShaderMaterial, meta: Dictionary, finish: String) -> void:
	if mat == null:
		return
	var tint_arr: Array = meta.get("tint", [0.56, 0.56, 0.58])
	var metal_arr: Array = meta.get("metal", [0.76, 0.66, 0.42])
	var tint := Color(float(tint_arr[0]), float(tint_arr[1]), float(tint_arr[2])) if tint_arr.size() >= 3 else Color(0.56, 0.56, 0.58)
	var metal := Color(float(metal_arr[0]), float(metal_arr[1]), float(metal_arr[2])) if metal_arr.size() >= 3 else Color(0.76, 0.66, 0.42)
	match finish:
		"sundrop_ivory":
			mat.set_shader_parameter("base_color", Color(0.78, 0.74, 0.66))
			mat.set_shader_parameter("wash_color", Color(0.14, 0.09, 0.06))
			mat.set_shader_parameter("drybrush_color", Color(0.97, 0.94, 0.87))
			mat.set_shader_parameter("under_color", Color(0.24, 0.22, 0.20))
			mat.set_shader_parameter("metallic_base", 0.0)
			mat.set_shader_parameter("metallic_edge", 0.0)
			mat.set_shader_parameter("rough_base", 0.54)
			mat.set_shader_parameter("rough_recess", 0.92)
			mat.set_shader_parameter("rough_edge", 0.34)
			mat.set_shader_parameter("wash_strength", 0.82)
			mat.set_shader_parameter("ao_strength", 0.78)
			mat.set_shader_parameter("drybrush_strength", 0.44)
			mat.set_shader_parameter("zenithal_strength", 0.36)
			mat.set_shader_parameter("fresnel_sheen", 0.14)
		"pewter_bronze":
			var dark := Color(metal.r * 0.22, metal.g * 0.20, metal.b * 0.18)
			var hi := Color(minf(metal.r * 1.24, 1.0), minf(metal.g * 1.22, 1.0), minf(metal.b * 1.18, 1.0))
			mat.set_shader_parameter("base_color", metal)
			mat.set_shader_parameter("wash_color", dark)
			mat.set_shader_parameter("drybrush_color", hi)
			mat.set_shader_parameter("under_color", dark * 1.35)
			mat.set_shader_parameter("metallic_base", 0.72)
			mat.set_shader_parameter("metallic_edge", 0.90)
			mat.set_shader_parameter("rough_base", 0.38)
			mat.set_shader_parameter("rough_recess", 0.78)
			mat.set_shader_parameter("rough_edge", 0.22)
			mat.set_shader_parameter("wash_strength", 0.86)
			mat.set_shader_parameter("ao_strength", 0.82)
			mat.set_shader_parameter("drybrush_strength", 0.48)
			mat.set_shader_parameter("zenithal_strength", 0.28)
			mat.set_shader_parameter("fresnel_sheen", 0.20)
		_: # "sundrop_tinted" (default)
			var base := tint.lerp(Color(0.84, 0.81, 0.75), 0.38)
			var wash := Color(tint.r * 0.20, tint.g * 0.18, tint.b * 0.17).lerp(Color(0.11, 0.08, 0.06), 0.50)
			var under := base.lerp(Color(0.18, 0.17, 0.20), 0.62)
			mat.set_shader_parameter("base_color", base)
			mat.set_shader_parameter("wash_color", wash)
			mat.set_shader_parameter("drybrush_color", Color(0.96, 0.93, 0.87))
			mat.set_shader_parameter("under_color", under)
			mat.set_shader_parameter("metallic_base", 0.04)
			mat.set_shader_parameter("metallic_edge", 0.10)
			mat.set_shader_parameter("rough_base", 0.54)
			mat.set_shader_parameter("rough_recess", 0.92)
			mat.set_shader_parameter("rough_edge", 0.32)
			mat.set_shader_parameter("wash_strength", 0.84)
			mat.set_shader_parameter("ao_strength", 0.78)
			mat.set_shader_parameter("drybrush_strength", 0.44)
			mat.set_shader_parameter("zenithal_strength", 0.36)
			mat.set_shader_parameter("fresnel_sheen", 0.15)


## Compute the uniform scale and bottom Y offset to ground a sculpted mini to target_height.
static func compute_fit(loaded: Dictionary) -> Dictionary:
	var aabb: AABB = loaded.get("aabb", AABB(Vector3(-0.2, 0.0, -0.2), Vector3(0.4, 0.8, 0.4)))
	var meta: Dictionary = loaded.get("meta", {})
	var target_h := clampf(float(meta.get("height", 0.82)), 0.55, 1.15)
	var src_h := maxf(aabb.size.y, 0.001)
	var s := target_h / src_h
	var cx := aabb.position.x + aabb.size.x * 0.5
	var cz := aabb.position.z + aabb.size.z * 0.5
	return {
		"scale": s,
		"offset": Vector3(-cx * s, -aabb.position.y * s, -cz * s),
		"height": target_h,
		"base_r": clampf(float(meta.get("base_r", 0.30)), 0.24, 0.42),
	}


static func clear_cache() -> void:
	_cache.clear()

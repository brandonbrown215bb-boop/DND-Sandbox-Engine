## StatSculpt: stat block -> recipe.
## Reads only inline `look` (body, hide, kit, optional recipe path), `size`,
## STR/DEX/CON ability scores, `creature_type` (hide fallback), and normalized
## character equipment fields (`equipment` / `equipped_items`).
## NEVER reads id, name, attack names, ability ids, or external sidecars,
## so a renamed copy compiles to the identical recipe and shares the cached mesh.
class_name StatSculpt
extends RefCounted

const SIZE := {
	"tiny": 0.55,
	"small": 0.78,
	"medium": 1.0,
	"large": 1.55,
	"huge": 2.1,
	"gargantuan": 2.7,
}

const BODIES := ["biped", "hero", "construct", "quadruped", "dragon", "arachnid", "cube", "flame"]
const KITS := ["plate", "helm", "jerkin", "mantle", "sword", "shield", "bow", "club", "staff", "robe", "hat", "hood", "crown", "bare"]

## One pigment table (style guide palette + hides).
## COLOR.a = 1 marks bare metal; COLOR.a = 0.5 marks translucent glass/ooze.
const PIGMENTS := {
	"team": Color(1, 0, 1, 0), # sentinel: replaced by the instance's faction colour
	"pewter": Color(0.55, 0.57, 0.60, 1),
	"brass": Color(0.80, 0.60, 0.26, 1),
	"steel": Color(0.62, 0.64, 0.68, 1),
	"iron": Color(0.36, 0.35, 0.36, 1),
	"ink": Color(0.17, 0.10, 0.06, 0),
	"wood": Color(0.42, 0.28, 0.16, 0),
	"skin": Color(0.78, 0.58, 0.45, 0),
	"goblin": Color(0.42, 0.55, 0.25, 0),
	"bone": Color(0.86, 0.80, 0.66, 0),
	"fur": Color(0.45, 0.42, 0.38, 0),
	"chitin": Color(0.20, 0.15, 0.14, 0),
	"ogre": Color(0.62, 0.53, 0.36, 0),
	"jelly": Color(0.36, 0.72, 0.50, 0.5),
	"red_scale": Color(0.62, 0.14, 0.10, 0),
	"flame": Color(0.95, 0.40, 0.10, 0),
	"flame_core": Color(1.0, 0.72, 0.30, 0),
	"cloth": Color(0.30, 0.33, 0.42, 0),
	"robe": Color(0.28, 0.20, 0.42, 0),
	"leather": Color(0.36, 0.24, 0.14, 0),
	"rag": Color(0.38, 0.32, 0.26, 0),
	"belly": Color(0.80, 0.62, 0.36, 0),
	# hero minis (party): skin, scale, hair, face and cloth pigments
	"skin_fair": Color(0.87, 0.70, 0.58, 0),
	"skin_rose": Color(0.80, 0.58, 0.50, 0),
	"skin_tan": Color(0.70, 0.50, 0.34, 0),
	"skin_umber": Color(0.50, 0.33, 0.22, 0),
	"skin_deep": Color(0.34, 0.22, 0.15, 0),
	"orc_grey": Color(0.52, 0.56, 0.48, 0),
	"orc_green": Color(0.45, 0.56, 0.36, 0),
	"tiefling_red": Color(0.66, 0.30, 0.26, 0),
	"tiefling_violet": Color(0.48, 0.36, 0.52, 0),
	"stone_grey": Color(0.58, 0.58, 0.56, 0),
	"scale_brass": Color(0.70, 0.55, 0.28, 0),
	"scale_copper": Color(0.66, 0.38, 0.22, 0),
	"scale_blue": Color(0.28, 0.40, 0.58, 0),
	"scale_green": Color(0.30, 0.46, 0.30, 0),
	"scale_silver": Color(0.70, 0.72, 0.74, 0),
	"hair_black": Color(0.12, 0.10, 0.09, 0),
	"hair_brown": Color(0.32, 0.21, 0.13, 0),
	"hair_auburn": Color(0.50, 0.22, 0.12, 0),
	"hair_blond": Color(0.82, 0.68, 0.42, 0),
	"hair_grey": Color(0.58, 0.57, 0.55, 0),
	"hair_white": Color(0.88, 0.86, 0.80, 0),
	"eye": Color(0.92, 0.89, 0.82, 0),
	"lip": Color(0.58, 0.30, 0.28, 0),
	"horn": Color(0.30, 0.24, 0.20, 0),
	"cloth_madder": Color(0.55, 0.20, 0.16, 0),
	"cloth_ochre": Color(0.70, 0.52, 0.24, 0),
	"cloth_moss": Color(0.34, 0.42, 0.26, 0),
	"cloth_slate": Color(0.30, 0.38, 0.48, 0),
}

## Hero (party) defaults when the species look gives no list.
const HERO_SKINS := ["skin_fair", "skin_rose", "skin_tan", "skin_umber", "skin_deep"]
const HERO_HAIRS := ["hair_black", "hair_brown", "hair_auburn", "hair_blond", "hair_grey"]
const HERO_CLOTHS := ["cloth", "cloth_madder", "cloth_ochre", "cloth_moss", "cloth_slate", "robe"]
const HERO_HAIR_STYLES := ["crop", "long", "tail", "crop", "long", "bald"]

## hide -> [main, secondary]; creature_type gives a hide when look.hide is missing.
const HIDES := {
	"human": ["skin", "cloth"],
	"goblin": ["goblin", "leather"],
	"bone": ["bone", "rag"],
	"fur": ["fur", "fur"],
	"chitin": ["chitin", "red_scale"],
	"ogre": ["ogre", "leather"],
	"jelly": ["jelly", "jelly"],
	"red_scale": ["red_scale", "belly"],
	"flame": ["flame", "flame_core"],
	"iron": ["iron", "iron"],
	"pewter": ["pewter", "pewter"],
}

const TYPE_HIDE := {
	"undead": "bone",
	"beast": "fur",
	"ooze": "jelly",
	"humanoid": "human",
	"construct": "iron",
	"fey": "goblin",
}


## Derives visual kit tokens from normalized equipped item dictionaries.
## Reads only item type, armor_type, properties, damage_type, material, is_metal, and range.
## Never reads item id or name.
static func kit_from_equipment(equipment: Variant) -> Array[String]:
	var items: Array = []
	if equipment is Array:
		items = equipment
	elif equipment is Dictionary:
		for val in (equipment as Dictionary).values():
			if val is Dictionary:
				items.append(val)
			elif val is Array:
				for sub in val:
					if sub is Dictionary:
						items.append(sub)
	var out: Array[String] = []
	for item in items:
		if not (item is Dictionary):
			continue
		var item_type := str(item.get("type", "")).to_lower()
		var armor_type := str(item.get("armor_type", "")).to_lower()
		var material := str(item.get("material", "")).to_lower()
		var is_metal := bool(item.get("is_metal", material == "metal"))
		if item_type == "shield" or armor_type == "shield":
			_append_unique(out, "shield")
		elif item_type == "armor":
			if armor_type == "heavy":
				_append_unique(out, "plate")
				_append_unique(out, "helm")
			elif armor_type == "medium" and is_metal:
				_append_unique(out, "plate")
			elif armor_type == "medium":
				_append_unique(out, "mantle")
			elif armor_type == "light":
				_append_unique(out, "jerkin")
		elif item_type == "weapon":
			var props_raw: Variant = item.get("properties", [])
			var props: Array[String] = []
			if props_raw is Array:
				for pr in props_raw:
					props.append(str(pr).to_lower())
			var item_range := int(item.get("range", 1))
			var is_ranged := props.has("ranged") or props.has("ammunition") or (item_range > 1 and not props.has("thrown"))
			if is_ranged:
				_append_unique(out, "bow")
			else:
				var dmg_type := str(item.get("damage_type", "")).to_lower()
				if dmg_type == "bludgeoning":
					var is_pole := material == "wood" and (props.has("versatile") or props.has("two_handed") or props.has("reach"))
					_append_unique(out, "staff" if is_pole else "club")
				else:
					_append_unique(out, "sword")
	return out


## Builds a compiler input dictionary from a runtime Character object and an
## item lookup Callable (item_id: String -> Dictionary). Reads only size,
## ability scores, optional inline look, and equipped items (never id or name).
## species_lookup (race_id: String -> Dictionary) supplies the species definition;
## only its `size` and inline `look` block are read. Party pieces use the "hero" body.
static func def_from_character(character: Object, item_lookup: Callable = Callable(), species_lookup: Callable = Callable()) -> Dictionary:
	var scores := {"STR": 10, "DEX": 10, "CON": 10, "INT": 10, "WIS": 10, "CHA": 10}
	if character != null:
		var ab: Variant = character.get("ability_scores")
		if ab is Dictionary:
			for k in scores:
				scores[k] = int(ab.get(k, 10))
		elif ab != null and ab is Object:
			# Permanent scores, so a belt or spell doesn't restyle the mini mid-fight.
			var getter := "get_permanent_score" if ab.has_method("get_permanent_score") else "get_score"
			if ab.has_method(getter):
				for k in scores:
					scores[k] = int(ab.call(getter, k))
	var species: Dictionary = {}
	if character != null and species_lookup.is_valid():
		var sp: Variant = species_lookup.call(str(character.get("race_id") if character.get("race_id") != null else ""))
		if sp is Dictionary:
			species = sp
	var size_str := "medium"
	var raw_size := ""
	if character != null and character.get("size") != null:
		raw_size = str(character.get("size")).to_lower()
	elif species.has("size"):
		raw_size = str(species.get("size")).to_lower()
	if SIZE.has(raw_size):
		size_str = raw_size
	var look_dict := {"body": "hero", "hide": "human"}
	var species_look: Variant = species.get("look", {})
	if species_look is Dictionary:
		for k in species_look:
			look_dict[k] = species_look[k]
	if character != null and character.get("look") is Dictionary:
		var custom_look: Dictionary = character.get("look")
		for k in custom_look:
			look_dict[k] = custom_look[k]
	var equipped_items: Array = []
	if character != null and item_lookup.is_valid():
		var inv: Variant = character.get("inventory")
		if inv != null and inv is Object:
			var ids: Array[String] = []
			if inv.has_method("get_weapon"):
				var wid := str(inv.call("get_weapon"))
				if not wid.is_empty():
					ids.append(wid)
			if inv.has_method("get_armor"):
				var aid := str(inv.call("get_armor"))
				if not aid.is_empty():
					ids.append(aid)
			if inv.has_method("get_equipped"):
				var sid := str(inv.call("get_equipped", 2)) # Inventory.Slot.SHIELD
				if not sid.is_empty() and not ids.has(sid):
					ids.append(sid)
			for item_id in ids:
				var item_data: Variant = item_lookup.call(item_id)
				if item_data is Dictionary and not (item_data as Dictionary).is_empty():
					equipped_items.append(item_data)
	return {
		"size": size_str,
		"ability_scores": scores,
		"look": look_dict,
		"equipped_items": equipped_items,
	}


static func _append_unique(arr: Array[String], value: String) -> void:
	if not value.is_empty() and not arr.has(value):
		arr.append(value)


## Stable seed from the six ability scores (never id or name).
static func look_seed(scores: Dictionary) -> int:
	var h := 7
	for k in ["STR", "DEX", "CON", "INT", "WIS", "CHA"]:
		h = (h * 131 + int(scores.get(k, 10)) * 7 + 3) % 1000003
	return h


## Picks from a look value: a string is used as is, a list is chosen by seed.
static func _pick(value: Variant, fallback: Array, sd: int, salt: int) -> String:
	var options: Array = fallback
	if value is String and not str(value).is_empty():
		return str(value)
	if value is Array and not (value as Array).is_empty():
		options = value
	var i := ((sd >> salt) * 17 + salt * 31) % options.size()
	return str(options[i])


## Resolves hero face/body features from look (species block merged with any
## character look) and the ability-score seed. Unknown pigments fall back.
static func hero_features(look: Dictionary, scores: Dictionary) -> Dictionary:
	var sd := look_seed(scores)
	var f := {
		"head": str(look.get("head", "face")),
		"ears": str(look.get("ears", "round")),
		"horns": str(look.get("horns", "none")),
		"tusks": bool(look.get("tusks", false)),
		"tail": str(look.get("tail", "none")),
		"crest": bool(look.get("crest", false)),
		"stature": clampf(float(look.get("stature", 1.0)), 0.6, 1.4),
		"build": clampf(float(look.get("build", 0.0)), -0.6, 0.8),
		"jaw": clampf(float(look.get("jaw", 1.0)), 0.7, 1.5),
		"nose": clampf(float(look.get("nose", 1.0)), 0.6, 1.6),
		"skin": _pick(look.get("skin"), HERO_SKINS, sd, 3),
		"hair": _pick(look.get("hair"), HERO_HAIRS, sd, 7),
		"hair_style": _pick(look.get("hair_style"), HERO_HAIR_STYLES, sd, 11),
		"cloth": _pick(look.get("cloth"), HERO_CLOTHS, sd, 13),
		"beard": false,
		# seeded face variation so two characters of one species differ
		"eye_gap": 0.27 + 0.02 * float((sd >> 2) % 4),
		"brow": -0.03 + 0.02 * float((sd >> 4) % 4),
		"lip": 0.8 + 0.2 * float((sd >> 6) % 3),
		"cheek": 0.85 + 0.15 * float((sd >> 8) % 3),
	}
	f.nose *= 0.88 + 0.08 * float((sd >> 9) % 4)
	f.jaw *= 0.92 + 0.06 * float((sd >> 10) % 3)
	var beard: Variant = look.get("beard", "sometimes")
	if beard is bool:
		f.beard = beard
	else:
		f.beard = str(beard) == "sometimes" and (sd >> 5) % 3 == 0
	for k in ["skin", "hair", "cloth"]:
		if not PIGMENTS.has(f[k]) and f[k] != "none":
			f[k] = {"skin": "skin_tan", "hair": "hair_brown", "cloth": "cloth"}[k]
	if f.hair == "none":
		f.hair_style = "bald"
		f.beard = false
	return f


static func compile(def: Dictionary) -> Dictionary:
	var why: PackedStringArray = []
	var look_raw: Variant = def.get("look", {})
	var look: Dictionary = look_raw if look_raw is Dictionary else {}
	var a_raw: Variant = def.get("ability_scores", {})
	var a: Dictionary = a_raw if a_raw is Dictionary else {}
	var STR := int(a.get("STR", 10))
	var DEX := int(a.get("DEX", 10))
	var CON := int(a.get("CON", 10))
	var size := str(def.get("size", "")).to_lower()
	if size == "" or size == "<null>" or not SIZE.has(size):
		why.append("size missing -> medium")
		size = "medium"
	var s: float = SIZE.get(size, 1.0)
	var bulk := clampf(((STR + CON) / 2.0 - 11.0) / 8.0, -0.6, 1.0)
	var lean := clampf((DEX - 10.0) / 8.0, -0.5, 1.0)
	why.append("size %s x%.2f; bulk %.2f <- STR %d CON %d; lean %.2f <- DEX %d" % [size, s, bulk, STR, CON, lean, DEX])

	# Optional hand-authored recipe override (inline look.recipe path).
	var recipe_path := str(look.get("recipe", ""))
	if not recipe_path.is_empty():
		why.append("authored recipe <- %s" % recipe_path)
		var authored := MeshForge.load_recipe(recipe_path)
		if not authored.has("scale"):
			authored["scale"] = s
		authored["why"] = why
		return authored

	var hide := str(look.get("hide", "")).to_lower()
	if hide == "":
		var ctype := str(def.get("creature_type", "")).to_lower()
		hide = str(TYPE_HIDE.get(ctype, "pewter"))
		why.append("hide %s <- %s" % [hide, "creature_type" if def.has("creature_type") else "default"])
	var h: Array = HIDES.get(hide, HIDES.pewter)

	var kit: Array[String] = []
	var raw_kit: Variant = look.get("kit", [])
	if raw_kit is Array:
		for k in raw_kit:
			_append_unique(kit, str(k).to_lower())
	if def.has("equipment"):
		for k in kit_from_equipment(def["equipment"]):
			_append_unique(kit, k)
	if def.has("equipped_items"):
		for k in kit_from_equipment(def["equipped_items"]):
			_append_unique(kit, k)

	var body := str(look.get("body", "")).to_lower()
	var r := {"name": "compiled", "scale": s, "parts": []}
	if body == "":
		why.append("NO look.body -> fallback figure")
		r = MeshForge.fallback_recipe(s)
		r["fallback"] = "missing look.body"
		r["why"] = why
		return r
	var B := Builder.new(s, bulk, lean, h[0], h[1], hide)
	match body:
		"biped":
			B.biped(kit, false)
		"hero":
			var f := hero_features(look, a)
			why.append("hero skin %s hair %s/%s cloth %s" % [f.skin, f.hair, f.hair_style, f.cloth])
			B.bulk = clampf(bulk + float(f.build), -0.6, 1.2)
			B.hero(kit, f)
		"construct":
			B.biped(kit, true)
		"quadruped":
			B.quadruped(false)
		"dragon":
			B.quadruped(true)
		"arachnid":
			B.arachnid()
		"cube":
			B.cube()
		"flame":
			B.flame()
		_:
			why.append("unknown body %s -> fallback" % body)
			r = MeshForge.fallback_recipe(s)
			r["fallback"] = "unknown look.body '%s'" % body
			r["why"] = why
			return r
	r.parts = B.parts
	if not B.head.is_empty():
		r["head"] = B.head
	r["why"] = why
	return r


class Builder:
	var parts: Array = []
	var head := [] # [x, y, z, radius] of the head, for portrait framing (hero only)
	var s: float
	var bulk: float
	var lean: float
	var skin: String
	var cloth: String
	var hide: String

	func _init(s_: float, bulk_: float, lean_: float, skin_: String, cloth_: String, hide_: String) -> void:
		s = s_
		bulk = bulk_
		lean = lean_
		skin = skin_
		cloth = cloth_
		hide = hide_

	func P(d: Dictionary) -> Dictionary:
		parts.append(d)
		return d

	func base() -> float:
		P({
			"op": "slab",
			"mat": "team",
			"sides": 3,
			"outline": MeshForge.circle(24, 0.43 * s),
			"levels": [[0, 1.0], [0.055 * s, 1.0], [0.07 * s, 0.95]],
		})
		return 0.07 * s

	func E(mat: String, at: Vector3, size: Vector3, extra: Dictionary = {}) -> Dictionary:
		var d := {"op": "ellipsoid", "mat": mat, "at": [at.x, at.y, at.z], "size": [size.x, size.y, size.z]}
		d.merge(extra)
		return P(d)

	func T(mat: String, pts: Array, sides: int = 9, extra: Dictionary = {}) -> Dictionary:
		var path: Array = []
		for p in pts:
			path.append([p.x, p.y, p.z, p.w])
		var d := {"op": "sweep", "mat": mat, "sides": sides, "subdivisions": 3, "path": path}
		d.merge(extra)
		return P(d)

	func box(mat: String, at: Vector3, half: Vector3, extra: Dictionary = {}) -> Dictionary:
		var d := {
			"op": "slab",
			"mat": mat,
			"sides": 4,
			"at": [at.x, at.y - half.y, at.z],
			"outline": [[-half.x, -half.z], [half.x, -half.z], [half.x, half.z], [-half.x, half.z]],
			"levels": [[0, 1.0], [half.y * 2.0, 1.0]],
		}
		d.merge(extra)
		return P(d)

	# ------------------------------------------------------------ biped
	func biped(kit: Array, blocky: bool) -> void:
		var y0 := base()
		var H := 1.12 * s
		var bony := hide == "bone"
		var w := 0.15 * s * (1.0 + 0.45 * bulk)
		var limb := 0.05 * s * (1.0 + 0.6 * bulk) * (0.5 if bony else 1.0)
		var sides := 4 if blocky else (7 if bony else 9)
		var hip := y0 + 0.46 * H
		var sh := y0 + 0.8 * H
		var hr := 0.09 * H * (1.25 if s < 0.9 else 1.0) * (0.85 if blocky else 1.0)
		var head := sh + hr * 1.25
		var tilt := {"rot": [lean * 12.0, 0, 0], "pivot": [0, hip, 0]}
		var robe := kit.has("robe")
		var plate := kit.has("plate") or blocky
		var body_mat := ("iron" if blocky else "steel") if plate else cloth
		# legs (hidden under a robe)
		if not robe:
			T(skin if bony else (body_mat if plate else "leather"), [
				Vector4(w * 0.5, hip, 0, limb * 1.3),
				Vector4(w * 0.55, y0 + 0.25 * H, 0.03 * s, limb),
				Vector4(w * 0.55, y0 + 0.04 * H, 0, limb * 0.8),
			], sides, {"mirror_x": 0.0})
			E("leather" if not plate else body_mat, Vector3(w * 0.55, y0 + 0.03 * s, 0.035 * s), Vector3(0.055, 0.035, 0.085) * s * (1.0 + 0.3 * bulk), {"mirror_x": 0.0})
		else:
			P({
				"op": "slab",
				"mat": cloth,
				"sides": 3,
				"at": [0, y0, 0],
				"outline": MeshForge.circle(14, w * 1.25),
				"levels": [[0, 1.0], [hip - y0 + 0.05 * H, 0.62]],
			})
		# torso
		if bony:
			for i in 4:
				var t := float(i) / 3.0
				E(skin, Vector3(0, lerpf(hip + 0.06 * H, sh - 0.02 * H, t), 0), Vector3(w * lerpf(0.55, 0.85, t), 0.032 * H, w * 0.55), tilt)
			T(skin, [Vector4(0, hip, -0.03 * s, 0.022 * s), Vector4(0, sh, -0.035 * s, 0.02 * s)], 6, tilt)
			E(skin, Vector3(0, hip, 0), Vector3(w * 0.7, 0.05 * H, w * 0.45))
		elif blocky:
			P({
				"op": "slab",
				"mat": body_mat,
				"sides": 4,
				"at": [0, hip, 0],
				"rot": tilt.rot,
				"pivot": tilt.pivot,
				"outline": [[-w * 0.8, -w * 0.5], [w * 0.8, -w * 0.5], [w * 0.8, w * 0.5], [-w * 0.8, w * 0.5]],
				"levels": [[0, 0.8], [(sh - hip) * 0.6, 1.0], [(sh - hip) * 1.05, 1.0], [(sh - hip) * 1.12, 0.85]],
			})
			box("ink", Vector3(0, (hip + sh) * 0.55, w * 0.5), Vector3(w * 0.5, 0.008 * s, 0.006 * s), tilt)
			box("ink", Vector3(0, (hip + sh) * 0.47, w * 0.5), Vector3(w * 0.42, 0.008 * s, 0.006 * s), tilt)
			box(body_mat, Vector3(0, hip, 0), Vector3(w * 0.75, 0.05 * H, w * 0.5))
		else:
			var torso_mat := skin if kit.has("bare") else body_mat
			E(torso_mat, Vector3(0, (hip + sh) * 0.5 + 0.02 * H, 0.01 * s * bulk), Vector3(w, (sh - hip) * 0.62, w * 0.68 * (1.0 + 0.2 * maxf(bulk, 0.0))), tilt)
			E(cloth if plate else "leather", Vector3(0, hip, 0), Vector3(w * 0.9, 0.07 * H, w * 0.62), tilt)
		# arms: shoulder -> elbow -> hand
		var arm_mat := skin if (bony or (not plate and not robe)) else body_mat
		if blocky:
			arm_mat = body_mat
		if robe:
			arm_mat = cloth
		var hand_r := Vector3(w * 1.3, hip + 0.02 * H, 0.1 * s)
		T(arm_mat, [
			Vector4(w * 1.02, sh - 0.02 * H, 0, limb * 1.15),
			Vector4(w * 1.28, sh - 0.2 * H, -0.01 * s, limb),
			Vector4(hand_r.x, hand_r.y, hand_r.z, limb * 0.8),
		], sides, {"mirror_x": 0.0}.merged(tilt))
		E(skin, hand_r, Vector3(0.04, 0.045, 0.04) * s * (1.0 + 0.4 * bulk), {"mirror_x": 0.0}.merged(tilt))
		if plate:
			E(body_mat, Vector3(w * 1.02, sh - 0.01 * H, 0), Vector3(w * 0.42, w * 0.32, w * 0.42), {"mirror_x": 0.0}.merged(tilt))
		# head
		T(skin, [Vector4(0, sh - 0.02 * H, 0, 0.035 * s), Vector4(0, head - hr * 0.6, 0.005, 0.03 * s)], 7, tilt)
		if blocky:
			box(body_mat, Vector3(0, head, 0.01 * s), Vector3(hr * 0.85, hr * 0.85, hr * 0.85), tilt)
			E("ink", Vector3(0, head + 0.01 * s, hr * 0.85 + 0.012 * s), Vector3(hr * 0.6, 0.012 * s, 0.01 * s), tilt)
		else:
			E(skin, Vector3(0, head, 0.01 * s), Vector3(hr * 0.92, hr * 1.05, hr), tilt)
			if bony:
				E("ink", Vector3(hr * 0.38, head + hr * 0.12, hr * 0.78), Vector3(hr * 0.24, hr * 0.26, hr * 0.15), {"mirror_x": 0.0}.merged(tilt))
			if hide == "goblin":
				P({
					"op": "sweep",
					"mat": skin,
					"sides": 5,
					"subdivisions": 2,
					"mirror_x": 0.0,
					"rot": tilt.rot,
					"pivot": tilt.pivot,
					"path": [[hr * 0.8, head + hr * 0.2, 0, 0.035 * s], [hr * 1.6, head + hr * 0.55, -0.02 * s, 0.004]],
				})
		# kit
		var hand_l := Vector3(-hand_r.x, hand_r.y, hand_r.z)
		if kit.has("helm"):
			E(body_mat, Vector3(0, head + hr * 0.15, 0.0), Vector3(hr * 1.08, hr * 0.95, hr * 1.08), tilt)
			box("ink", Vector3(0, head + 0.0, hr * 1.02), Vector3(hr * 0.6, hr * 0.07, 0.01 * s), tilt)
			T(body_mat, [Vector4(0, head + hr * 0.9, -0.02 * s, 0.018 * s), Vector4(0, head + hr * 1.3, -0.08 * s, 0.004)], 5, tilt)
		if kit.has("hood"):
			E(cloth, Vector3(0, head + hr * 0.15, -hr * 0.42), Vector3(hr * 1.18, hr * 1.22, hr * 1.0), tilt)
		if kit.has("hat"):
			P({
				"op": "slab",
				"mat": cloth,
				"sides": 3,
				"at": [0, head + hr * 0.55, 0],
				"outline": MeshForge.circle(16, hr * 2.0),
				"levels": [[0, 1.0], [0.02 * s, 1.0], [0.025 * s, 0.5], [0.3 * H, 0.03]],
				"rot": [lean * 12.0 - 8.0, 0, 6.0],
				"pivot": [0, head, 0],
			})
		if kit.has("crown"):
			for i in 5:
				var ang := TAU * float(i) / 5.0
				P({
					"op": "slab",
					"mat": "brass",
					"sides": 3,
					"at": [cos(ang) * hr * 0.75, head + hr * 0.7, sin(ang) * hr * 0.75],
					"outline": MeshForge.circle(4, 0.025 * s),
					"levels": [[0, 1.0], [0.08 * s, 0.05]],
					"rot": tilt.rot,
					"pivot": tilt.pivot,
				})
			P({
				"op": "slab",
				"mat": "brass",
				"sides": 3,
				"at": [0, head + hr * 0.62, 0],
				"outline": MeshForge.circle(12, hr * 0.85),
				"levels": [[0, 1.0], [0.035 * s, 1.0]],
				"rot": tilt.rot,
				"pivot": tilt.pivot,
			})
		if kit.has("sword"):
			var blade := 0.42 * H if s >= 0.9 else 0.3 * H
			box("brass", hand_r + Vector3(0, 0.04 * s, 0), Vector3(0.012, 0.02, 0.06) * s, tilt)
			P({
				"op": "slab",
				"mat": "steel",
				"sides": 4,
				"at": [hand_r.x, hand_r.y + 0.06 * s, hand_r.z],
				"outline": [[-0.006 * s, -0.022 * s], [0.006 * s, -0.022 * s], [0.006 * s, 0.022 * s], [-0.006 * s, 0.022 * s]],
				"levels": [[0, 1.0], [blade, 0.8], [blade + 0.06 * s, 0.05]],
				"rot": [lean * 12.0 + 25.0, 0, -8.0],
				"pivot": [hand_r.x, hand_r.y, hand_r.z],
			})
		if kit.has("club"):
			T("wood", [
				Vector4(hand_r.x, hand_r.y - 0.04 * s, hand_r.z, 0.03 * s),
				Vector4(hand_r.x + 0.04 * s, hand_r.y + 0.25 * H, hand_r.z + 0.08 * s, 0.07 * s),
				Vector4(hand_r.x + 0.05 * s, hand_r.y + 0.4 * H, hand_r.z + 0.1 * s, 0.05 * s),
			], 7)
		if kit.has("staff"):
			T("wood", [
				Vector4(hand_r.x + 0.02 * s, y0 + 0.01, hand_r.z + 0.02 * s, 0.018 * s),
				Vector4(hand_r.x + 0.02 * s, head + 0.25 * H, hand_r.z, 0.016 * s),
				Vector4(hand_r.x - 0.02 * s, head + 0.33 * H, hand_r.z, 0.03 * s),
			], 6)
			E("brass", Vector3(hand_r.x - 0.015 * s, head + 0.35 * H, hand_r.z), Vector3(0.04, 0.04, 0.04) * s)
		if kit.has("shield"):
			P({
				"op": "slab",
				"mat": cloth,
				"sides": 3,
				"outline": MeshForge.circle(12, 0.2 * s),
				"levels": [[0, 1.0], [0.03 * s, 1.0], [0.04 * s, 0.85]],
				"rot": [90.0, -25.0, 0],
				"at_after": [hand_l.x - 0.03 * s, hand_l.y + 0.1 * H, hand_l.z + 0.04 * s],
			})
			P({
				"op": "slab",
				"mat": "brass",
				"sides": 3,
				"outline": MeshForge.circle(12, 0.21 * s),
				"levels": [[-0.002, 1.0], [0.02 * s, 1.0]],
				"rot": [90.0, -25.0, 0],
				"at_after": [hand_l.x - 0.035 * s, hand_l.y + 0.1 * H, hand_l.z + 0.035 * s],
			})
		if kit.has("bow"):
			T("wood", [
				Vector4(hand_l.x, hand_l.y + 0.3 * H, hand_l.z + 0.02, 0.008 * s),
				Vector4(hand_l.x, hand_l.y, hand_l.z + 0.09 * s, 0.014 * s),
				Vector4(hand_l.x, hand_l.y - 0.3 * H, hand_l.z + 0.02, 0.008 * s),
			], 5)

	# ------------------------------------------------------------ hero (party)
	## Close-up quality biped for party pieces: sculpted face (brow, lidded eyes,
	## nose, lips, cheeks, jaw, ears), hair, clothes and kit. Features come from
	## hero_features() (species look + ability-score seed), never id or name.
	func ell(n: int, rx: float, rz: float) -> Array:
		var out: Array = []
		for i in n:
			var a := TAU * float(i) / float(n)
			out.append([cos(a) * rx, sin(a) * rz])
		return out

	func hero(kit: Array, f: Dictionary) -> void:
		var y0 := base()
		var st: float = f.stature
		var b := bulk
		var H := 1.12 * s * st
		var hr := 0.092 * s * (1.12 if s < 0.9 else 1.0) # head radius (vertical)
		var top := y0 + H
		var hy := top - hr
		var chin := hy - hr
		var nb := chin - 0.03 * s
		var B := nb - y0
		var knee := y0 + 0.29 * B
		var hip := y0 + 0.52 * B
		var waist := y0 + 0.67 * B
		var sh := y0 + 0.95 * B
		var sw := 0.15 * s * (1.0 + 0.32 * b) * (1.0 - 0.12 * lean)
		var hipw := sw * 0.68
		var lx := hipw * 0.52
		var skin_m: String = f.skin
		var hair_m: String = f.hair
		var cloth_m: String = f.cloth
		var robe := kit.has("robe") or (kit.has("staff") and not kit.has("plate") and not kit.has("jerkin") and not kit.has("mantle"))
		var plate := kit.has("plate")
		var metal := "steel"
		var torso_m := metal if plate else ("leather" if kit.has("jerkin") else cloth_m)
		var sleeve_m := metal if plate else cloth_m
		var leg_m := metal if plate else ("cloth" if cloth_m != "cloth" else "leather")
		var snout := str(f.head) == "snout"

		# ---- legs and boots: a relaxed stance, left foot forward
		for side: float in [1.0, -1.0]:
			var fz := (0.05 if side < 0.0 else -0.025) * s
			var kz := (0.035 if side < 0.0 else 0.0) * s
			var fx := side * lx * (1.22 if side < 0.0 else 1.32)
			if not robe:
				T(leg_m, [
					Vector4(side * lx, hip + 0.02 * B, 0, 0.056 * s * (1.0 + 0.35 * b)),
					Vector4(side * lx * 1.1, knee, kz + 0.012 * s, 0.04 * s * (1.0 + 0.25 * b)),
					Vector4(fx, y0 + 0.1 * B, fz, 0.032 * s),
				], 10)
				T("leather", [
					Vector4(lerpf(side * lx * 1.1, fx, 0.1), knee - 0.02 * B, kz + 0.01 * s, 0.043 * s * (1.0 + 0.2 * b)),
					Vector4(fx, y0 + 0.05 * B, fz + 0.004 * s, 0.037 * s),
					Vector4(fx, y0 + 0.012 * s, fz + 0.01 * s, 0.035 * s),
				], 10)
			E("leather", Vector3(fx * 1.02, y0 + 0.022 * s, fz + 0.035 * s), Vector3(0.04, 0.026, 0.072) * s, {"rot": [0, side * 8.0, 0], "pivot": [fx, y0, fz]})

		# ---- hips, waist, chest
		E(leg_m if not robe else cloth_m, Vector3(0, hip + 0.03 * B, -0.005 * s), Vector3(hipw, 0.075 * B, sw * 0.5))
		E(torso_m, Vector3(0, waist, 0), Vector3(sw * 0.66, (waist - hip) * 0.75, sw * 0.48))
		T(torso_m, [
			Vector4(0, waist - 0.02 * B, 0.0, sw * 0.64),
			Vector4(0, (waist + sh) * 0.5 + 0.03 * B, 0.01 * s, sw * 0.84),
			Vector4(0, sh - 0.01 * B, 0.0, sw * 0.74),
			Vector4(0, sh + 0.03 * B, -0.005 * s, sw * 0.4),
		], 16, {"flatten": 0.66 * (1.0 + 0.12 * maxf(b, 0.0)), "subdivisions": 4})
		if plate:
			# breastplate keel and pauldrons
			T(metal, [
				Vector4(0, waist + 0.02 * B, sw * 0.5, 0.012 * s),
				Vector4(0, sh - 0.05 * B, sw * 0.56, 0.012 * s),
			], 6)
			E(metal, Vector3(sw * 0.9, sh - 0.005 * B, 0), Vector3(sw * 0.34, sw * 0.22, sw * 0.38), {"mirror_x": 0.0, "rot": [0, 0, -18.0], "pivot": [sw * 0.9, sh, 0]})
		elif kit.has("jerkin"):
			# laced front
			T("ink", [
				Vector4(0, waist + 0.04 * B, sw * 0.5, 0.005 * s),
				Vector4(0, sh - 0.06 * B, sw * 0.55, 0.005 * s),
			], 4)
		# skirt / tunic hem, or a floor-length robe
		var hem := y0 + 0.012 * s if robe else knee + 0.1 * B
		P({
			"op": "slab",
			"mat": cloth_m if (robe or plate) else torso_m,
			"sides": 3,
			"at": [0, hem, -0.004 * s],
			"outline": ell(18, hipw * 1.06, sw * 0.56),
			"levels": [[0, 1.55 if robe else 1.22], [waist - 0.02 * B - hem, 1.0]],
		})
		# belt + buckle
		P({
			"op": "slab",
			"mat": "leather",
			"sides": 3,
			"at": [0, waist - 0.035 * B, 0],
			"outline": ell(18, sw * 0.7, sw * 0.52),
			"levels": [[0, 1.0], [0.045 * B, 1.0]],
		})
		box("brass", Vector3(0, waist - 0.012 * B, sw * 0.52), Vector3(0.018, 0.016, 0.006) * s)
		# collar / mantle
		if kit.has("mantle"):
			E("fur", Vector3(0, sh + 0.005 * B, -0.01 * s), Vector3(sw * 1.02, 0.05 * B, sw * 0.62))
		else:
			E(cloth_m if not plate else "leather", Vector3(0, sh + 0.01 * B, -0.012 * s), Vector3(sw * 0.62, 0.032 * B, sw * 0.46))
		# cloak: a D-shaped drape behind the shoulders, flaring to the calves
		if not kit.has("bow") or robe:
			var cloak_out: Array = []
			for i in 13:
				var a := PI + PI * float(i) / 12.0
				cloak_out.append([cos(a) * sw * 1.02, sin(a) * sw * 0.66 - 0.04 * s])
			P({
				"op": "slab",
				"mat": cloth_m if not robe else "leather",
				"sides": 3,
				"at": [0, y0 + 0.16 * B, -0.01 * s],
				"outline": cloak_out,
				"levels": [[0, 1.38], [(sh - y0 - 0.16 * B) * 0.6, 1.12], [sh - y0 - 0.16 * B, 0.92]],
			})

		# ---- arms and hands, posed by what each hand holds (right +x, left -x)
		var shoulder := Vector3(sw * 0.94, sh - 0.025 * B, 0)
		var armed_r := kit.has("sword") or kit.has("club") or kit.has("staff")
		var hand := Vector3.ZERO
		var hand_l := Vector3.ZERO
		for side: float in [1.0, -1.0]:
			var sh_p := Vector3(side * shoulder.x, shoulder.y, shoulder.z)
			var elbow := Vector3(side * sw * 1.1, waist + 0.02 * B, -0.03 * s)
			var wrist := Vector3(side * sw * 1.02, hip + 0.1 * B, 0.07 * s)
			if side > 0.0 and armed_r:
				elbow = Vector3(sw * 1.16, waist + 0.03 * B, 0.0)
				wrist = Vector3(sw * 1.04, hip + 0.16 * B, 0.14 * s)
			elif side < 0.0 and kit.has("shield"):
				elbow = Vector3(-sw * 1.18, waist + 0.04 * B, 0.02 * s)
				wrist = Vector3(-sw * 0.78, waist + 0.02 * B, 0.15 * s)
			elif side < 0.0 and kit.has("bow"):
				elbow = Vector3(-sw * 1.14, waist + 0.06 * B, 0.06 * s)
				wrist = Vector3(-sw * 0.98, hip + 0.18 * B, 0.18 * s)
			E(sleeve_m, sh_p + Vector3(-side * 0.004 * s, 0.004 * B, 0), Vector3(0.044, 0.042, 0.044) * s * (1.0 + 0.25 * b))
			T(sleeve_m, [
				Vector4(sh_p.x, sh_p.y, sh_p.z, 0.042 * s * (1.0 + 0.3 * b)),
				Vector4(elbow.x, elbow.y, elbow.z, 0.033 * s * (1.0 + 0.25 * b)),
				Vector4(wrist.x, wrist.y, wrist.z, 0.027 * s * (1.0 + 0.2 * b)),
			], 9)
			var fore := (wrist - elbow).normalized()
			E("leather" if not plate else metal, wrist - fore * 0.02 * s, Vector3(0.034, 0.034, 0.034) * s * (1.0 + 0.2 * b))
			var hp := wrist + fore * 0.03 * s + Vector3(0, -0.006 * s, 0)
			E(skin_m, hp, Vector3(0.026, 0.032, 0.032) * s * (1.0 + 0.2 * b))
			T(skin_m, [
				Vector4(hp.x - side * 0.016 * s, hp.y + 0.012 * s, hp.z + 0.012 * s, 0.01 * s),
				Vector4(hp.x - side * 0.02 * s, hp.y - 0.004 * s, hp.z + 0.028 * s, 0.008 * s),
			], 6)
			if side > 0.0:
				hand = hp
			else:
				hand_l = hp

		# ---- neck and head
		T(skin_m, [
			Vector4(0, nb - 0.02 * B, -0.008 * s, 0.036 * s * (1.0 + 0.35 * b) * (1.25 if snout else 1.0)),
			Vector4(0, chin + 0.3 * hr, 0.0, 0.032 * s * (1.0 + 0.3 * b) * (1.2 if snout else 1.0)),
		], 10)
		var hz := 0.01 * s
		var c := Vector3(0, hy, hz)
		head = [c.x, c.y, c.z, hr]
		var hx := hr * 0.84
		var hzr := hr * 0.92
		var jaw: float = f.jaw
		var nose: float = f.nose
		var eg: float = f.eye_gap # eye spacing
		var bro: float = f.brow # brow height offset
		var lip: float = f.lip
		var cheek: float = f.cheek
		var face_start := parts.size()
		if snout:
			_hero_snout(c, hr, skin_m, f)
		else:
			# cranium, jaw, cheekbones
			E(skin_m, c, Vector3(hx, hr, hzr), {"sides": 22, "levels": 14, "wash": false})
			face_start = parts.size()
			E(skin_m, c + Vector3(0, -hr * 0.46, hr * 0.24), Vector3(hr * 0.6 * jaw, hr * 0.5, hr * 0.66), {"sides": 16, "levels": 10})
			E(skin_m, c + Vector3(hr * 0.42, -hr * 0.12, hr * 0.52), Vector3(hr * 0.26, hr * 0.19 * cheek, hr * 0.28), {"mirror_x": 0.0})
			# brow ridge
			T(skin_m, [
				Vector4(-hr * 0.56, c.y + hr * (0.2 + bro), c.z + hr * 0.66, hr * 0.09),
				Vector4(0, c.y + hr * (0.21 + bro), c.z + hr * 0.87, hr * 0.1),
				Vector4(hr * 0.56, c.y + hr * (0.2 + bro), c.z + hr * 0.66, hr * 0.09),
			], 8)
			# eyes: white, pupil, upper lid
			var ey := c.y + hr * 0.04
			var ez := c.z + hr * (0.8 - (eg - 0.3) * 0.6)
			E("eye", Vector3(hr * eg, ey, ez), Vector3(hr * 0.15, hr * 0.085, hr * 0.09), {"mirror_x": 0.0, "sides": 10, "levels": 6})
			E("ink", Vector3(hr * eg, ey - hr * 0.005, ez + hr * 0.07), Vector3(hr * 0.068, hr * 0.075, hr * 0.035), {"mirror_x": 0.0, "sides": 8, "levels": 5})
			T(skin_m, [
				Vector4(hr * (eg - 0.17), ey + hr * 0.06, ez + hr * 0.06, hr * 0.035),
				Vector4(hr * eg, ey + hr * 0.095, ez + hr * 0.1, hr * 0.045),
				Vector4(hr * (eg + 0.17), ey + hr * 0.05, ez - hr * 0.02, hr * 0.03),
			], 6, {"mirror_x": 0.0})
			# brows
			if hair_m != "none":
				T(hair_m, [
					Vector4(hr * 0.12, c.y + hr * (0.27 + bro), c.z + hr * 0.9, hr * 0.036),
					Vector4(hr * 0.32, c.y + hr * (0.31 + bro * 1.4), c.z + hr * 0.86, hr * 0.04),
					Vector4(hr * 0.52, c.y + hr * (0.26 + bro), c.z + hr * 0.72, hr * 0.026),
				], 6, {"mirror_x": 0.0})
			# nose: bridge to tip, then the tip and wings
			T(skin_m, [
				Vector4(0, c.y + hr * 0.14, c.z + hr * 0.88, hr * 0.06),
				Vector4(0, c.y - hr * 0.16, c.z + hr * (0.98 + 0.12 * nose), hr * 0.085 * nose),
			], 8)
			E(skin_m, Vector3(0, c.y - hr * 0.2, c.z + hr * (0.95 + 0.1 * nose)), Vector3(hr * 0.15, hr * 0.1, hr * 0.11) * nose)
			# mouth (hidden by a beard)
			if not f.beard:
				E(skin_m, Vector3(0, c.y - hr * 0.45, c.z + hr * 0.85), Vector3(hr * 0.24, hr * 0.065 * lip, hr * 0.08))
				T("ink", [
					Vector4(-hr * 0.21, c.y - hr * 0.44, c.z + hr * 0.84, hr * 0.016),
					Vector4(0, c.y - hr * 0.425, c.z + hr * (0.92 + 0.01 * lip), hr * 0.018),
					Vector4(hr * 0.21, c.y - hr * 0.44, c.z + hr * 0.84, hr * 0.016),
				], 5)
			if f.tusks:
				T("bone", [
					Vector4(hr * 0.19, c.y - hr * 0.5, c.z + hr * 0.86, hr * 0.06),
					Vector4(hr * 0.25, c.y - hr * 0.22, c.z + hr * 0.92, hr * 0.012),
				], 6, {"mirror_x": 0.0})
		# ears
		match str(f.ears):
			"long":
				T(skin_m, [
					Vector4(hx * 0.92, c.y + hr * 0.02, c.z - hr * 0.05, hr * 0.13),
					Vector4(hx * 1.22, c.y + hr * 0.36, c.z - hr * 0.2, hr * 0.08),
					Vector4(hx * 1.5, c.y + hr * 0.7, c.z - hr * 0.38, hr * 0.01),
				], 6, {"mirror_x": 0.0, "flatten": 0.45})
			"pointed":
				T(skin_m, [
					Vector4(hx * 0.92, c.y, c.z - hr * 0.05, hr * 0.14),
					Vector4(hx * 1.16, c.y + hr * 0.3, c.z - hr * 0.16, hr * 0.01),
				], 6, {"mirror_x": 0.0, "flatten": 0.5})
			"round":
				E(skin_m, Vector3(hx * 0.98, c.y - hr * 0.02, c.z - hr * 0.06), Vector3(hr * 0.1, hr * 0.24, hr * 0.17), {"mirror_x": 0.0})
		# face details: no ink hull and no cavity wash onto the face
		for i in range(face_start, parts.size()):
			parts[i]["ink"] = 0.0
			parts[i]["shade"] = false
			parts[i]["wash"] = false
		# hair: a cap plus sculpted locks over the crown
		var helm := kit.has("helm")
		var style := str(f.hair_style)
		var hair_start := parts.size()
		if hair_m != "none" and style != "bald" and not snout:
			if not helm:
				E(hair_m, c + Vector3(0, hr * 0.2, -hr * 0.12), Vector3(hx * 1.07, hr * 0.9, hzr * 1.03), {"sides": 20, "levels": 12})
				for lx_i in [0.0, 0.34, 0.64]:
					var lock := {"flatten": 0.38}
					if lx_i > 0.0:
						lock["mirror_x"] = 0.0
					var dome := sqrt(maxf(0.0, 1.0 - lx_i * lx_i))
					T(hair_m, [
						Vector4(hr * lx_i * 0.92, c.y + hr * (0.42 + 0.3 * dome), c.z + hr * 0.62 * dome, hr * 0.17),
						Vector4(hr * lx_i * 1.02, c.y + hr * (0.18 + 0.9 * dome), c.z + hr * 0.0, hr * 0.21),
						Vector4(hr * lx_i * 1.04, c.y + hr * (0.1 + 0.72 * dome), c.z - hr * 0.8, hr * 0.17),
					], 8, lock)
			if style == "long":
				T(hair_m, [
					Vector4(0, c.y + hr * 0.45, c.z - hr * 0.5, hr * 0.74),
					Vector4(0, c.y - hr * 0.55, c.z - hr * 0.62, hr * 0.7),
					Vector4(0, c.y - hr * 1.45, c.z - hr * 0.66, hr * 0.48),
				], 12, {"flatten": 0.62})
			elif style == "tail":
				T(hair_m, [
					Vector4(0, c.y + hr * 0.42, c.z - hr * 0.85, hr * 0.22),
					Vector4(0, c.y - hr * 0.25, c.z - hr * 1.12, hr * 0.19),
					Vector4(0, c.y - hr * 1.35, c.z - hr * 1.0, hr * 0.06),
				], 8)
		if f.beard and not snout:
			E(hair_m, c + Vector3(0, -hr * 0.6, hr * 0.42), Vector3(hr * 0.72 * jaw, hr * 0.6, hr * 0.6))
			T(hair_m, [
				Vector4(0, c.y - hr * 0.95, c.z + hr * 0.62, hr * 0.46 * jaw),
				Vector4(0, c.y - hr * 1.55, c.z + hr * 0.78, hr * 0.32),
				Vector4(0, c.y - hr * 2.1, c.z + hr * 0.84, hr * 0.06),
			], 10, {"flatten": 0.7})
			T(hair_m, [
				Vector4(hr * 0.04, c.y - hr * 0.3, c.z + hr * 1.0, hr * 0.07),
				Vector4(hr * 0.3, c.y - hr * 0.42, c.z + hr * 0.92, hr * 0.06),
				Vector4(hr * 0.38, c.y - hr * 0.72, c.z + hr * 0.84, hr * 0.03),
			], 6, {"mirror_x": 0.0, "ink": 0.0})
		# hair shells don't wash the face
		for i in range(hair_start, parts.size()):
			parts[i]["shade"] = false
			if i > hair_start:
				parts[i]["ink"] = 0.0
		# horns
		match str(f.horns):
			"ram":
				T("horn", [
					Vector4(hr * 0.42, c.y + hr * 0.66, c.z + hr * 0.12, hr * 0.17),
					Vector4(hr * 0.88, c.y + hr * 0.92, c.z - hr * 0.32, hr * 0.13),
					Vector4(hr * 1.08, c.y + hr * 0.42, c.z - hr * 0.62, hr * 0.09),
					Vector4(hr * 0.98, c.y + hr * 0.0, c.z - hr * 0.2, hr * 0.02),
				], 8, {"mirror_x": 0.0})
			"swept":
				T("horn", [
					Vector4(hr * 0.36, c.y + hr * 0.7, c.z + hr * 0.25, hr * 0.15),
					Vector4(hr * 0.55, c.y + hr * 1.15, c.z - hr * 0.3, hr * 0.09),
					Vector4(hr * 0.62, c.y + hr * 1.35, c.z - hr * 1.0, hr * 0.015),
				], 8, {"mirror_x": 0.0})
		if str(f.tail) != "none":
			T(skin_m, [
				Vector4(0, hip, -sw * 0.45, 0.026 * s),
				Vector4(0.06 * s, y0 + 0.2 * B, -sw * 1.1, 0.02 * s),
				Vector4(0.16 * s, y0 + 0.02 * s, -sw * 1.3, 0.014 * s),
				Vector4(0.24 * s, y0 + 0.04 * s, -sw * 1.05, 0.004),
			], 7)

		# ---- headgear
		if helm and not snout:
			E(metal, c + Vector3(0, hr * 0.36, -hr * 0.06), Vector3(hx * 1.14, hr * 0.76, hzr * 1.1), {"sides": 22, "levels": 12})
			T(metal, [
				Vector4(0, c.y + hr * 1.05, c.z + hr * 0.5, hr * 0.06),
				Vector4(0, c.y + hr * 1.13, c.z - hr * 0.1, hr * 0.07),
				Vector4(0, c.y + hr * 0.9, c.z - hr * 0.85, hr * 0.05),
			], 6)
			if not snout:
				box(metal, Vector3(0, c.y + hr * 0.12, c.z + hzr * 1.04), Vector3(hr * 0.06, hr * 0.2, hr * 0.03))
				box(metal, Vector3(hx * 0.98, c.y - hr * 0.1, c.z + hr * 0.15), Vector3(hr * 0.06, hr * 0.38, hr * 0.32), {"mirror_x": 0.0})
		if kit.has("hood"):
			E(cloth_m, c + Vector3(0, hr * 0.15, -hr * 0.3), Vector3(hx * 1.3, hr * 1.18, hzr * 1.05))
		if kit.has("hat"):
			P({
				"op": "slab",
				"mat": cloth_m,
				"sides": 3,
				"at": [0, c.y + hr * 0.5, c.z],
				"outline": MeshForge.circle(18, hr * 1.9),
				"levels": [[0, 1.0], [0.018 * s, 1.0], [0.024 * s, 0.48], [hr * 2.6, 0.04]],
				"rot": [-8.0, 0, 6.0],
				"pivot": [0, c.y, c.z],
			})
		if kit.has("crown"):
			P({
				"op": "slab",
				"mat": "brass",
				"sides": 3,
				"at": [0, c.y + hr * 0.55, c.z - hr * 0.05],
				"outline": ell(16, hx * 1.05, hzr * 1.05),
				"levels": [[0, 1.0], [hr * 0.28, 1.05]],
			})

		# ---- weapons and shield (right hand +x, left hand -x)
		if kit.has("sword"):
			var blade := 0.4 * H
			var piv := [hand.x, hand.y, hand.z]
			var rot := [28.0, 0, -6.0]
			box("leather", hand + Vector3(0, 0.0, 0), Vector3(0.011, 0.04, 0.011) * s, {"rot": rot, "pivot": piv})
			box("brass", hand + Vector3(0, 0.045 * s, 0), Vector3(0.06, 0.01, 0.012) * s, {"rot": rot, "pivot": piv})
			E("brass", hand + Vector3(0, -0.05 * s, 0), Vector3(0.016, 0.016, 0.016) * s, {"rot": rot, "pivot": piv})
			P({
				"op": "slab",
				"mat": metal,
				"sides": 4,
				"at": [hand.x, hand.y + 0.055 * s, hand.z],
				"outline": [[-0.02 * s, -0.004 * s], [0.0, -0.006 * s], [0.02 * s, -0.004 * s], [0.02 * s, 0.004 * s], [0.0, 0.006 * s], [-0.02 * s, 0.004 * s]],
				"levels": [[0, 1.0], [blade, 0.8], [blade + 0.05 * s, 0.05]],
				"rot": rot,
				"pivot": piv,
			})
		if kit.has("club"):
			T("wood", [
				Vector4(hand.x, hand.y - 0.04 * s, hand.z, 0.022 * s),
				Vector4(hand.x + 0.02 * s, hand.y + 0.2 * H, hand.z + 0.08 * s, 0.05 * s),
				Vector4(hand.x + 0.025 * s, hand.y + 0.32 * H, hand.z + 0.1 * s, 0.04 * s),
			], 8)
		if kit.has("staff"):
			T("wood", [
				Vector4(hand.x + 0.01 * s, y0 + 0.01, hand.z + 0.01 * s, 0.014 * s),
				Vector4(hand.x + 0.01 * s, top + 0.1 * H, hand.z, 0.013 * s),
				Vector4(hand.x - 0.02 * s, top + 0.18 * H, hand.z, 0.024 * s),
			], 7)
			E("brass", Vector3(hand.x - 0.012 * s, top + 0.2 * H, hand.z), Vector3(0.034, 0.034, 0.034) * s)
		if kit.has("shield"):
			var sp := [hand_l.x - 0.05 * s, hand_l.y + 0.02 * B, hand_l.z + 0.035 * s]
			P({
				"op": "slab",
				"mat": cloth_m,
				"sides": 3,
				"outline": MeshForge.circle(20, 0.19 * s),
				"levels": [[0, 1.0], [0.022 * s, 1.0], [0.036 * s, 0.82]],
				"rot": [90.0, -18.0, 0],
				"at_after": sp,
			})
			P({
				"op": "slab",
				"mat": "brass",
				"sides": 3,
				"outline": MeshForge.circle(20, 0.2 * s),
				"levels": [[-0.003 * s, 1.0], [0.014 * s, 1.0]],
				"rot": [90.0, -18.0, 0],
				"at_after": sp,
			})
			E("brass", Vector3(0, 0.04 * s, 0), Vector3(0.035, 0.022, 0.035) * s, {"rot": [90.0, -18.0, 0], "at_after": sp})
		if kit.has("bow"):
			T("wood", [
				Vector4(hand_l.x, hand_l.y + 0.3 * H, hand_l.z + 0.0, 0.007 * s),
				Vector4(hand_l.x, hand_l.y + 0.15 * H, hand_l.z + 0.06 * s, 0.011 * s),
				Vector4(hand_l.x, hand_l.y, hand_l.z + 0.085 * s, 0.014 * s),
				Vector4(hand_l.x, hand_l.y - 0.15 * H, hand_l.z + 0.06 * s, 0.011 * s),
				Vector4(hand_l.x, hand_l.y - 0.28 * H, hand_l.z + 0.0, 0.007 * s),
			], 6)
			T("bone", [
				Vector4(hand_l.x, hand_l.y + 0.3 * H, hand_l.z - 0.002 * s, 0.003 * s),
				Vector4(hand_l.x, hand_l.y - 0.28 * H, hand_l.z - 0.002 * s, 0.003 * s),
			], 4)
			# quiver on the back
			T("leather", [
				Vector4(sw * 0.4, waist, -sw * 0.62, 0.035 * s),
				Vector4(sw * 0.62, sh + 0.06 * B, -sw * 0.7, 0.038 * s),
			], 8)
			for i in 3:
				T("wood", [
					Vector4(sw * (0.58 + 0.03 * i), sh + 0.06 * B, -sw * (0.66 + 0.04 * i), 0.006 * s),
					Vector4(sw * (0.64 + 0.03 * i), sh + 0.14 * B, -sw * (0.68 + 0.04 * i), 0.006 * s),
				], 4)

	## Dragon-like head for look.head = "snout": cranium, muzzle, jaw, nostrils, eyes and crest.
	func _hero_snout(c: Vector3, hr: float, skin_m: String, f: Dictionary) -> void:
		# long skull flowing straight into the muzzle (profile reads as a wedge)
		E(skin_m, c + Vector3(0, hr * 0.12, -hr * 0.12), Vector3(hr * 0.72, hr * 0.74, hr * 0.92), {"sides": 20, "levels": 12, "wash": false})
		var d0 := parts.size()
		T(skin_m, [
			Vector4(0, c.y + hr * 0.08, c.z + hr * 0.2, hr * 0.6),
			Vector4(0, c.y - hr * 0.06, c.z + hr * 0.85, hr * 0.42),
			Vector4(0, c.y - hr * 0.12, c.z + hr * 1.35, hr * 0.28),
			Vector4(0, c.y - hr * 0.14, c.z + hr * 1.55, hr * 0.16),
		], 14, {"flatten": 0.62})
		# lower jaw, pale throat scales
		T("belly", [
			Vector4(0, c.y - hr * 0.48, c.z - hr * 0.05, hr * 0.46),
			Vector4(0, c.y - hr * 0.42, c.z + hr * 0.75, hr * 0.28),
			Vector4(0, c.y - hr * 0.34, c.z + hr * 1.3, hr * 0.13),
		], 10, {"flatten": 0.5})
		# mouth line along the muzzle
		T("ink", [
			Vector4(hr * 0.36, c.y - hr * 0.3, c.z + hr * 0.25, hr * 0.018),
			Vector4(hr * 0.26, c.y - hr * 0.3, c.z + hr * 0.95, hr * 0.016),
			Vector4(hr * 0.12, c.y - hr * 0.26, c.z + hr * 1.5, hr * 0.012),
		], 5, {"mirror_x": 0.0})
		# slit nostrils on top of the tip
		E("ink", Vector3(hr * 0.09, c.y - hr * 0.02, c.z + hr * 1.55), Vector3(hr * 0.03, hr * 0.02, hr * 0.06), {"mirror_x": 0.0})
		# eyes set to the side under a heavy, swept brow; slit pupils
		E("eye", Vector3(hr * 0.42, c.y + hr * 0.2, c.z + hr * 0.5), Vector3(hr * 0.11, hr * 0.09, hr * 0.13), {"mirror_x": 0.0, "sides": 10, "levels": 6})
		E("ink", Vector3(hr * 0.47, c.y + hr * 0.2, c.z + hr * 0.56), Vector3(hr * 0.03, hr * 0.08, hr * 0.05), {"mirror_x": 0.0})
		T(skin_m, [
			Vector4(hr * 0.14, c.y + hr * 0.36, c.z + hr * 0.78, hr * 0.07),
			Vector4(hr * 0.46, c.y + hr * 0.38, c.z + hr * 0.5, hr * 0.11),
			Vector4(hr * 0.66, c.y + hr * 0.5, c.z + hr * 0.0, hr * 0.06),
			Vector4(hr * 0.7, c.y + hr * 0.6, c.z - hr * 0.5, hr * 0.015),
		], 7, {"mirror_x": 0.0})
		# scale ridges down the snout
		for i in 3:
			E(skin_m, Vector3(0, c.y + hr * (0.16 - 0.08 * i), c.z + hr * (0.55 + 0.32 * i)), Vector3(hr * 0.12, hr * 0.06, hr * 0.12))
		# cheek frills
		T(skin_m, [
			Vector4(hr * 0.58, c.y - hr * 0.22, c.z - hr * 0.12, hr * 0.13),
			Vector4(hr * 0.98, c.y - hr * 0.12, c.z - hr * 0.5, hr * 0.012),
		], 6, {"mirror_x": 0.0, "flatten": 0.4})
		for i in range(d0, parts.size()):
			parts[i]["shade"] = false
			parts[i]["wash"] = false
			if parts[i].mat == "ink" or parts[i].mat == "eye":
				parts[i]["ink"] = 0.0
		if f.crest:
			for i in 2:
				T("horn", [
					Vector4(hr * (0.32 + 0.2 * i), c.y + hr * (0.62 - 0.3 * i), c.z - hr * 0.25, hr * 0.13),
					Vector4(hr * (0.42 + 0.24 * i), c.y + hr * (0.85 - 0.32 * i), c.z - hr * 0.8, hr * 0.08),
					Vector4(hr * (0.46 + 0.26 * i), c.y + hr * (0.8 - 0.36 * i), c.z - hr * 1.35, hr * 0.012),
				], 7, {"mirror_x": 0.0})

	# ------------------------------------------------------------ four legs
	func quadruped(dragon: bool) -> void:
		var y0 := base()
		var L := 0.4 * s * (1.2 if dragon else 1.0) # half body length (z)
		var bh := (0.26 if dragon else 0.32) * s # body centre height
		var bw := 0.14 * s * (1.0 + 0.35 * bulk)
		var limb := 0.042 * s * (1.0 + 0.5 * bulk)
		var sides := 8
		E(skin, Vector3(0, y0 + bh, -0.02 * s), Vector3(bw, bh * 0.45 if dragon else bh * 0.42, L * 0.62))
		E(cloth, Vector3(0, y0 + bh * 0.8, 0.02 * s), Vector3(bw * 0.8, bh * 0.3, L * 0.5))
		for zf in [L * 0.42, -L * 0.4]:
			var knee := (0.06 if zf > 0 else -0.07) * s
			T(skin, [
				Vector4(bw * 0.8, y0 + bh, zf, limb * 1.6),
				Vector4(bw * (1.25 if dragon else 0.95), y0 + bh * 0.5, zf + knee, limb),
				Vector4(bw * (1.1 if dragon else 0.9), y0 + 0.025 * s, zf + 0.03 * s, limb * 0.75),
			], sides, {"mirror_x": 0.0})
			if dragon:
				E("bone", Vector3(bw * 1.1, y0 + 0.02 * s, zf + 0.07 * s), Vector3(0.05, 0.02, 0.05) * s, {"mirror_x": 0.0})
		var nz := L * 0.5
		var hy := y0 + bh * (2.6 if dragon else 1.45)
		var hz := nz + (0.38 if dragon else 0.2) * s
		var head_r := bw * (0.5 if dragon else 0.55)
		var neck: Array = [Vector4(0, y0 + bh * 1.05, nz, bw * 0.7)]
		if dragon:
			neck.append(Vector4(0, y0 + bh * 1.7, nz + 0.12 * s, bw * 0.42))
			neck.append(Vector4(0, y0 + bh * 2.3, nz + 0.12 * s, bw * 0.34))
		neck.append(Vector4(0, hy, hz - head_r * 0.6, head_r * 0.8))
		T(skin, neck, sides)
		E(skin, Vector3(0, hy, hz), Vector3(head_r, head_r * 0.85, head_r * 1.15))
		E(skin, Vector3(0, hy - head_r * 0.15, hz + head_r * 1.3), Vector3(head_r * 0.6, head_r * 0.42, head_r * 1.0))
		E("ink", Vector3(head_r * 0.55, hy + head_r * 0.3, hz + head_r * 0.6), Vector3(0.014, 0.014, 0.014) * s, {"mirror_x": 0.0})
		if dragon:
			E("belly", Vector3(0, hy - head_r * 0.45, hz + head_r * 1.1), Vector3(head_r * 0.5, head_r * 0.18, head_r * 0.9))
			P({
				"op": "sweep",
				"mat": "bone",
				"sides": 5,
				"subdivisions": 2,
				"mirror_x": 0.0,
				"path": [
					[head_r * 0.5, hy + head_r * 0.6, hz - head_r * 0.3, 0.025 * s],
					[head_r * 0.8, hy + head_r * 1.1, hz - head_r * 1.2, 0.014 * s],
					[head_r * 0.7, hy + head_r * 1.0, hz - head_r * 2.0, 0.002],
				],
			})
			# wings: arm spar + three finger bones, membrane between them
			var root := Vector3(bw * 0.75, y0 + bh * 1.35, L * 0.25)
			var elbow := root + Vector3(0.28 * s, 0.32 * s, -0.08 * s)
			var wrist := elbow + Vector3(0.22 * s, 0.12 * s, -0.12 * s)
			T(skin, [
				Vector4(root.x, root.y, root.z, 0.035 * s),
				Vector4(elbow.x, elbow.y, elbow.z, 0.025 * s),
				Vector4(wrist.x, wrist.y, wrist.z, 0.018 * s),
			], 6, {"mirror_x": 0.0})
			var tips := [
				wrist + Vector3(0.18 * s, -0.08 * s, -0.12 * s),
				wrist + Vector3(0.05 * s, -0.22 * s, -0.3 * s),
				wrist + Vector3(-0.15 * s, -0.3 * s, -0.38 * s),
			]
			for t in tips:
				T(skin, [Vector4(wrist.x, wrist.y, wrist.z, 0.014 * s), Vector4(t.x, t.y, t.z, 0.004)], 5, {"mirror_x": 0.0})
			var edge := [root, elbow, wrist, tips[0], tips[1], tips[2], Vector3(root.x, root.y - 0.02 * s, -L * 0.45)]
			var hub := Vector3(lerpf(root.x, wrist.x, 0.5), lerpf(root.y, wrist.y, 0.3) - 0.08 * s, lerpf(root.z, -L * 0.3, 0.5))
			var rings: Array = []
			for e in [2, 3, 4, 5, 6]:
				var p0: Vector3 = edge[e - 1]
				var p1: Vector3 = edge[e]
				rings.append([[hub.x, hub.y, hub.z], [p0.x, p0.y, p0.z], [p1.x, p1.y, p1.z]])
			for r in rings:
				P({
					"op": "loft",
					"mat": "belly",
					"sides": 3,
					"mirror_x": 0.0,
					"rings": [r, [[r[0][0], r[0][1] + 0.004, r[0][2]], [r[1][0], r[1][1] + 0.004, r[1][2]], [r[2][0], r[2][1] + 0.004, r[2][2]]]],
				})
			T(skin, [
				Vector4(0, y0 + bh, -L * 0.55, bw * 0.6),
				Vector4(0.08 * s, y0 + bh * 0.6, -L * 0.95, bw * 0.38),
				Vector4(-0.06 * s, y0 + 0.05 * s, -L * 1.3, bw * 0.2),
				Vector4(-0.22 * s, y0 + 0.04 * s, -L * 1.5, 0.004),
			], sides)
		else:
			for side in [1.0, -1.0]:
				P({
					"op": "slab",
					"mat": skin,
					"sides": 3,
					"at": [side * head_r * 0.55, hy + head_r * 0.55, hz - head_r * 0.3],
					"outline": MeshForge.circle(3, 0.03 * s),
					"levels": [[0, 1.0], [0.09 * s, 0.05]],
				})
			T(skin, [
				Vector4(0, y0 + bh * 1.1, -L * 0.55, bw * 0.3),
				Vector4(0, y0 + bh * 1.0, -L * 0.85, bw * 0.3),
				Vector4(0, y0 + bh * 0.55, -L * 1.1, bw * 0.12),
			], sides)

	# ------------------------------------------------------------ eight legs
	func arachnid() -> void:
		var y0 := base()
		var bh := 0.2 * s
		E(skin, Vector3(0, y0 + bh, 0.1 * s), Vector3(0.15, 0.1, 0.16) * s)
		E(skin, Vector3(0, y0 + bh * 1.35, -0.2 * s), Vector3(0.22, 0.18, 0.26) * s)
		E(cloth, Vector3(0, y0 + bh * 1.95, -0.22 * s), Vector3(0.09, 0.03, 0.12) * s)
		for i in 4:
			var z := lerpf(0.2, -0.05, float(i) / 3.0) * s
			var spread := lerpf(0.35, -0.25, float(i) / 3.0)
			var foot := Vector3(0.44 * s, y0 + 0.01, z + spread * 0.4 * s)
			T(skin, [
				Vector4(0.1 * s, y0 + bh, z, 0.035 * s),
				Vector4(0.26 * s, y0 + bh * 2.1, z + spread * 0.15 * s, 0.028 * s),
				Vector4(foot.x, foot.y, foot.z, 0.012 * s),
			], 6, {"mirror_x": 0.0})
		for side: float in [1.0, -1.0]:
			T("ink", [
				Vector4(side * 0.05 * s, y0 + bh * 0.9, 0.24 * s, 0.022 * s),
				Vector4(side * 0.04 * s, y0 + bh * 0.4, 0.3 * s, 0.004),
			], 5)

	# ------------------------------------------------------------ ooze cube
	func cube() -> void:
		var y0 := base()
		var hw := 0.4 * s
		P({
			"op": "slab",
			"mat": skin,
			"sides": 4,
			"at": [0, y0, 0],
			"outline": [[-hw, -hw], [hw, -hw], [hw, hw], [-hw, hw]],
			"levels": [[0, 0.95], [0.03 * s, 1.0], [hw * 1.9, 1.0], [hw * 1.95, 0.94]],
		})
		# things it swallowed sit proud of the surface so they read without transparency
		E("bone", Vector3(0.12 * s, y0 + hw * 1.3, hw * 0.98), Vector3(0.07, 0.08, 0.04) * s)
		E("ink", Vector3(0.09 * s, y0 + hw * 1.32, hw * 1.02), Vector3(0.018, 0.02, 0.01) * s)
		E("ink", Vector3(0.15 * s, y0 + hw * 1.32, hw * 1.02), Vector3(0.018, 0.02, 0.01) * s)
		T("steel", [Vector4(-0.25 * s, y0 + hw * 0.6, hw * 0.98, 0.012 * s), Vector4(-0.05 * s, y0 + hw * 0.9, hw * 1.0, 0.01 * s)], 4)

	# ------------------------------------------------------------ flame
	func flame() -> void:
		var y0 := base()
		var H := 1.25 * s
		E("ink", Vector3(0, y0 + 0.02 * s, 0), Vector3(0.3, 0.03, 0.3) * s)
		for i in 5:
			var a := TAU * float(i) / 5.0
			var r := 0.13 * s
			var pts: Array = []
			for k in 6:
				var t := float(k) / 5.0
				var aa := a + t * 2.2
				var rr := r * (1.0 - t * 0.6) + 0.05 * s * sin(t * 6.0 + float(i))
				pts.append(Vector4(cos(aa) * rr, y0 + t * H * (0.75 + 0.06 * float(i)), sin(aa) * rr, lerpf(0.11, 0.008, t) * s))
			T("flame", pts, 7, {"glow": 0.45})
		E("flame_core", Vector3(0, y0 + 0.55 * H, 0.02 * s), Vector3(0.1, 0.16, 0.08) * s, {"glow": 0.6})
		E("ink", Vector3(0.04 * s, y0 + 0.62 * H, 0.11 * s), Vector3(0.016, 0.026, 0.01) * s, {"mirror_x": 0.0})

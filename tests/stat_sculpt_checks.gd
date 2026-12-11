## Phase 0 & Phase 1 verification checks for ADR-0035 / PLAN-stat-sculpt.md:
## - Phase 0: inline `look` coverage across all 232 SRD + 10 core monsters; `imported_monsters.json` ignored.
## - Phase 1: renamed-copy recipe/mesh cache identity, broken override fallback naming the file,
##   no sidecar lookup, outward-facing normals on mirrored & lofted parts, translucent surface split,
##   and 15-figure cold build under 250 ms.
class_name StatSculptChecks
extends RefCounted

const SRD_MONSTERS_PATH := "res://data/core/monsters/srd_monsters.json"
const CORE_MONSTERS_PATH := "res://data/core/monsters/core_monsters.json"
const IMPORTED_MONSTERS_PATH := "res://data/core/monsters/imported_monsters.json"

## Explicit allowlist of in-scope monster IDs intentionally left on the fallback pawn.
const INTENTIONAL_FALLBACK_IDS: Array[String] = []


static func _load_json_array(path: String) -> Array:
	if not FileAccess.file_exists(path):
		return []
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return parsed if parsed is Array else []


static func run_phase0(_assert: Callable) -> void:
	var srd := _load_json_array(SRD_MONSTERS_PATH)
	var core := _load_json_array(CORE_MONSTERS_PATH)
	_assert.call(srd.size() == 232, "Phase 0: srd_monsters.json has 232 monsters (got %d)" % srd.size())
	_assert.call(core.size() == 10, "Phase 0: core_monsters.json has 10 monsters (got %d)" % core.size())

	var missing_look: Array[String] = []
	var invalid_vocab: Array[String] = []
	var unexpected_fallback: Array[String] = []
	var invalid_recipe: Array[String] = []
	var anatomy_issues: Array[String] = []

	for group in [["srd", srd], ["core", core]]:
		var label: String = group[0]
		var list: Array = group[1]
		for entry in list:
			if not (entry is Dictionary):
				invalid_vocab.append("%s:<non-dict>" % label)
				continue
			var m: Dictionary = entry
			var mid := str(m.get("id", "<missing-id>"))
			var look_val: Variant = m.get("look", null)
			if not (look_val is Dictionary):
				if not INTENTIONAL_FALLBACK_IDS.has(mid):
					missing_look.append("%s:%s" % [label, mid])
				continue
			var look: Dictionary = look_val
			var body := str(look.get("body", ""))
			var hide := str(look.get("hide", ""))
			var kit_val: Variant = look.get("kit", [])
			if not StatSculpt.BODIES.has(body):
				invalid_vocab.append("%s:%s(body=%s)" % [label, mid, body])
			if not hide.is_empty() and not StatSculpt.HIDES.has(hide):
				invalid_vocab.append("%s:%s(hide=%s)" % [label, mid, hide])
			if not (kit_val is Array):
				invalid_vocab.append("%s:%s(kit-not-array)" % [label, mid])
			else:
				for k in kit_val:
					if not StatSculpt.KITS.has(str(k)):
						invalid_vocab.append("%s:%s(kit=%s)" % [label, mid, str(k)])
			for problem in StatSculpt.anatomy_problems(look):
				anatomy_issues.append("%s:%s(%s)" % [label, mid, problem])
			var recipe := StatSculpt.compile(m)
			if recipe.has("fallback") and not INTENTIONAL_FALLBACK_IDS.has(mid):
				unexpected_fallback.append("%s:%s(%s)" % [label, mid, str(recipe.get("fallback", ""))])
			var verr := MeshForge.validate(recipe, StatSculpt.PIGMENTS)
			if not verr.is_empty():
				invalid_recipe.append("%s:%s(%s)" % [label, mid, verr])

	_assert.call(missing_look.is_empty(), "Phase 0: every SRD/core monster has inline look (missing: %s)" % ", ".join(missing_look.slice(0, 10)))
	_assert.call(invalid_vocab.is_empty(), "Phase 0: all inline look fields use valid StatSculpt vocabulary (invalid: %s)" % ", ".join(invalid_vocab.slice(0, 10)))
	_assert.call(unexpected_fallback.is_empty(), "Phase 0: no in-scope monster unexpectedly hits fallback (hits: %s)" % ", ".join(unexpected_fallback.slice(0, 10)))
	_assert.call(invalid_recipe.is_empty(), "Phase 0: all 242 in-scope monster recipes pass MeshForge.validate (bad: %s)" % ", ".join(invalid_recipe.slice(0, 10)))
	_assert.call(anatomy_issues.is_empty(), "Phase 0: every monster's anatomy words are valid and used by its body plan (issues: %s)" % ", ".join(anatomy_issues.slice(0, 10)))

	# imported_monsters.json is out of scope and ignored by art.
	var imported := _load_json_array(IMPORTED_MONSTERS_PATH)
	var unlooked_imported: Dictionary = {}
	for entry in imported:
		if entry is Dictionary and not (entry as Dictionary).has("look"):
			unlooked_imported = entry
			break
	if not unlooked_imported.is_empty():
		var imp_recipe := StatSculpt.compile(unlooked_imported)
		_assert.call(imp_recipe.has("fallback"), "Phase 0: imported_monsters.json entry without inline look compiles to fallback (ignored by art)")


static func run_phase2(host: Node, _assert: Callable) -> void:
	var campaign: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/core/campaigns/the_lost_crown.json"))
	_assert.call(campaign is Dictionary, "Phase 2: the_lost_crown.json loads")
	if not (campaign is Dictionary):
		return
	var room: Dictionary = campaign.get("dungeons", {}).get("ruins_of_ashvale", {}).get("tactical_rooms", {}).get("1", {})
	_assert.call(not room.is_empty(), "Phase 2: Ashvale tactical room 1 exists")
	if room.is_empty():
		return
	var def_pool := _load_json_array(CORE_MONSTERS_PATH)
	var mdef: Dictionary = def_pool[0] if not def_pool.is_empty() else {}
	var party_defs: Array = [mdef, mdef, mdef, mdef]
	var monster_defs: Array = [mdef]
	_assert.call(host != null and host.is_inside_tree(), "Phase 2: host node is in the scene tree")
	if host == null or not host.is_inside_tree():
		return
	var board := CombatBoard3D.new()
	host.add_child(board)
	board.load_from_room(room, party_defs, monster_defs)
	_assert.call(board.cells.size() > 0 and board.pieces.size() == 5, "Phase 2: Ashvale board has cells and 5 pieces (cells %d, pieces %d)" % [board.cells.size(), board.pieces.size()])
	var vp := Vector2(1280, 720)
	var margins := CombatBoard3D.DEFAULT_RAIL_MARGINS
	var free := Rect2(margins.x, margins.y, vp.x - margins.x - margins.z, vp.y - margins.y - margins.w).grow(1.0)
	for pitch in [55.0, 35.0]:
		board.fit_camera_to_rails(vp, pitch, margins)
		var b := board.get_visible_cell_bounds_2d(vp)
		_assert.call(free.encloses(b), "Phase 2: pitch %.0f cell bounds %s fit rail gap %s" % [pitch, str(b), str(free)])
		var bad: Array[String] = []
		for h in board.cells:
			var sp := board.project_world_point(CombatBoard3D.hex_world(h) + Vector3(0, board.top_y(h), 0), vp)
			var got := board.pick_cell(sp, true, vp)
			if got != h:
				bad.append("%s->%s" % [str(h), str(got)])
		_assert.call(bad.is_empty(), "Phase 2: pitch %.0f pick_cell round-trips all %d cells (misses: %s)" % [pitch, board.cells.size(), ", ".join(bad.slice(0, 8))])
		# Piece-first picking.
		var piece_ok := true
		var covered_found := 0
		var covered_ok := true
		var behind_valid := true
		for pc in board.pieces:
			var head: Vector3 = pc.pos + Vector3(0, float(pc.h) * 0.6, 0)
			var hsp := board.project_world_point(head, vp)
			var r := board.pick_at_screen(hsp, false, vp)
			if not (bool(r.hit) and str(r.kind) == "piece" and r.cell == pc.cell):
				piece_ok = false
			var r2 := board.pick_at_screen(hsp, true, vp)
			if not bool(r2.hit) or str(r2.kind) != "cell" or not board.cells.has(r2.cell):
				behind_valid = false
			elif r2.cell != pc.cell:
				pass
			# Cells whose centre is hidden behind this mini: piece-first picks the mini, ignore_pieces reaches the cell.
			for h in board.cells:
				if h == pc.cell:
					continue
				var csp := board.project_world_point(CombatBoard3D.hex_world(h) + Vector3(0, board.top_y(h), 0), vp)
				var cr := board.pick_at_screen(csp, false, vp)
				if bool(cr.hit) and str(cr.kind) == "piece" and cr.cell == pc.cell:
					covered_found += 1
					if board.pick_cell(csp, true, vp) != h:
						covered_ok = false
		_assert.call(piece_ok, "Phase 2: pitch %.0f clicking a mini picks that mini's cell first" % pitch)
		_assert.call(behind_valid, "Phase 2: pitch %.0f ignore_pieces=true still picks a real cell" % pitch)
		_assert.call(covered_ok, "Phase 2: pitch %.0f ignore_pieces=true targets every cell covered by a mini (%d covered)" % [pitch, covered_found])
		if pitch == 55.0:
			_assert.call(covered_found > 0, "Phase 2: at 55 degrees at least one cell is covered by a mini, so the covered-cell check is exercised")

	# Object recipes ignore id/name.
	var objs: Array = room.get("objects", [])
	var obj_ok := not objs.is_empty()
	for o in objs:
		var base := CombatBoard3D.object_recipe(o)
		var ren: Dictionary = (o as Dictionary).duplicate(true)
		ren["id"] = "renamed_%s" % str(o.get("id", ""))
		ren["name"] = "Totally other name"
		var r3 := CombatBoard3D.object_recipe(ren)
		if base.get("parts") != r3.get("parts") or base.get("name") != r3.get("name"):
			obj_ok = false
	_assert.call(obj_ok, "Phase 2: renamed room object produces the same recipe")
	var kinds_ok := true
	for o in objs:
		if str(o.get("kind", "")) in ["door", "container", "loose", "remains"] and CombatBoard3D.object_recipe(o).is_empty():
			kinds_ok = false
	_assert.call(kinds_ok, "Phase 2: door/container/loose/remains objects all build a recipe")
	board.get_parent().remove_child(board)
	board.free()


static func run_phase34(_assert: Callable) -> void:
	var healthy := CombatBoard3D.damage_state(11, 20)
	var edge := CombatBoard3D.damage_state(10, 20)
	var down := CombatBoard3D.damage_state(0, 20)
	_assert.call(healthy.state == "healthy" and float(healthy.hurt) == 0.0 and not bool(healthy.toppled), "Phase 4: above 50% HP is healthy")
	_assert.call(edge.state == "bloodied" and float(edge.hunch_deg) == 12.0 and not bool(edge.toppled), "Phase 4: 50% HP is bloodied with a 12 degree hunch")
	_assert.call(down.state == "defeated" and bool(down.toppled) and float(down.hurt) > float(edge.hurt), "Phase 4: 0 HP topples the mini")
	_assert.call(CombatBoard3D.damage_state(-5, 0).state == "defeated", "Phase 4: negative HP with bad max HP is still defeated")
	var a := {"id": "torch_goblin", "name": "A", "emits_light": {"bright": 2, "dim": 4}}
	var b := {"id": "other", "name": "B", "emits_light": {"bright": 2, "dim": 4}}
	_assert.call(CombatPerception.emits_light_hexes(a) == CombatPerception.emits_light_hexes(b) and int(CombatPerception.emits_light_hexes(a).get("bright", 0)) == 2, "Phase 3: emits_light ignores id and name")
	_assert.call(CombatPerception.emits_light_hexes({"id": "x"}).is_empty() and CombatPerception.emits_light_hexes({"emits_light": false}).is_empty(), "Phase 3: no emits_light means no light")


## Phase 5: hero (party) minis. Every species, fully kitted, builds a real
## figure under the part cap; a renamed species copy draws the same.
static func run_phase5(_assert: Callable) -> void:
	MeshForge.clear_cache()
	var all_kit := ["plate", "helm", "jerkin", "mantle", "sword", "shield", "bow", "club", "staff", "hood", "hat", "crown"]
	var dir := DirAccess.open("res://data/core/races/")
	var species_count := 0
	var failures: Array[String] = []
	for file in dir.get_files():
		if not file.ends_with(".json"):
			continue
		var race: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/core/races/" + file))
		if not (race is Dictionary):
			continue
		species_count += 1
		var look := {"body": "hero", "kit": all_kit}
		var race_look: Variant = race.get("look", {})
		if race_look is Dictionary:
			look.merge(race_look, true)
		for scores in [{"STR": 8, "DEX": 8, "CON": 8, "INT": 8, "WIS": 8, "CHA": 8}, {"STR": 20, "DEX": 20, "CON": 20, "INT": 20, "WIS": 20, "CHA": 20}]:
			var recipe := StatSculpt.compile({"size": race.get("size", "medium"), "ability_scores": scores, "look": look})
			var built := MeshForge.build(recipe, StatSculpt.PIGMENTS)
			if recipe.has("fallback") or built.error != "" or recipe.parts.size() > MeshForge.MAX_PARTS or not recipe.has("head"):
				failures.append("%s: parts %d err '%s'" % [file, recipe.get("parts", []).size(), built.error])
	_assert.call(species_count >= 11 and failures.is_empty(), "Phase 5: every species builds a fully kitted hero mini under the part cap %s" % [failures])

	var bad := StatSculpt.compile({"size": "medium", "look": {"body": "hero", "skin": "neon_pink", "hair": ["not_a_pigment"], "cloth": "nope"}})
	_assert.call(MeshForge.build(bad, StatSculpt.PIGMENTS).error == "", "Phase 5: unknown hero pigments fall back instead of breaking the build")

	var elf: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/core/races/elf.json"))
	var copy := elf.duplicate(true)
	copy["id"] = "homebrew_moon_folk"
	copy["name"] = "Moon Folk"
	var ch := Character.new()
	ch.race_id = "elf"
	ch.ability_scores.from_dict({"STR": 10, "DEX": 16, "CON": 12, "INT": 14, "WIS": 12, "CHA": 8})
	var d1 := StatSculpt.def_from_character(ch, Callable(), func(_id): return elf)
	var d2 := StatSculpt.def_from_character(ch, Callable(), func(_id): return copy)
	var r1 := StatSculpt.compile(d1)
	var r2 := StatSculpt.compile(d2)
	_assert.call(d1.look.get("body") == "hero" and d1.look.get("ears") == "long", "Phase 5: party pieces use the hero body and read species look from data")
	_assert.call(r1.parts == r2.parts and MeshForge.cache_key(r1, StatSculpt.PIGMENTS) == MeshForge.cache_key(r2, StatSculpt.PIGMENTS), "Phase 5: renamed species copy draws an identical hero mini")
	_check_mini_catalog(_assert)


static func _check_mini_catalog(_assert: Callable) -> void:
	var opts := MiniCatalog.list_options()
	_assert.call(opts.size() == 132, "MiniCatalog: 132 Species x Class figures listed (got %d)" % opts.size())
	var races := ["dwarf", "orc", "elf", "halfling", "dragonborn", "human", "gnome", "goliath", "tiefling", "half-elf", "half-orc"]
	var classes := ["barbarian", "bard", "cleric", "druid", "fighter", "monk", "paladin", "ranger", "rogue", "sorcerer", "warlock", "wizard"]
	var missing: Array[String] = []
	for r in races:
		for cls in classes:
			var mid := MiniCatalog.auto_id_for(r, cls)
			if mid.is_empty():
				missing.append("%s/%s" % [r, cls])
	_assert.call(missing.is_empty(), "MiniCatalog: every core species x class auto-resolves (missing: %s)" % [missing])

	var hero := Character.new()
	hero.character_name = "Bram"
	hero.race_id = "half-elf"
	hero.class_id = "paladin"
	_assert.call(MiniCatalog.resolve_id(hero) == "whole_half_elf_paladin", "MiniCatalog: hyphenated species normalizes to whole_half_elf_paladin")
	hero.mini_override = "whole_dragonborn_wizard"
	_assert.call(MiniCatalog.resolve_id(hero) == "whole_dragonborn_wizard", "MiniCatalog: explicit mini_override takes precedence over species/class")
	hero.mini_override = MiniCatalog.STAT_SCULPT_OVERRIDE
	_assert.call(MiniCatalog.resolve_id(hero) == "", "MiniCatalog: stat_sculpt override falls back to procedural pawn")
	hero.mini_override = "whole_dwarf_fighter"
	hero.wild_shape_state = {"active": true, "form_id": "wolf"}
	_assert.call(MiniCatalog.resolve_id(hero) == "", "MiniCatalog: Wild Shape falls back to beast StatSculpt even when mini_override is set")
	hero.wild_shape_state = {}
	hero.mini_override = ""
	hero.class_id = "artificer"
	_assert.call(MiniCatalog.resolve_id(hero) == "", "MiniCatalog: unmapped class falls back cleanly to StatSculpt")

	# Save/load persistence + legacy save compatibility
	hero.class_id = "paladin"
	hero.mini_override = ""
	var default_snap := hero.to_dict()
	_assert.call(not default_snap.has("mini_override"), "Character.to_dict: omits mini_override when empty to preserve legacy snapshots")
	hero.mini_override = "whole_orc_barbarian"
	var override_snap := hero.to_dict()
	_assert.call(str(override_snap.get("mini_override", "")) == "whole_orc_barbarian", "Character.to_dict: writes mini_override when set")
	var restored := Character.new()
	restored.from_dict(override_snap)
	_assert.call(restored.mini_override == "whole_orc_barbarian", "Character.from_dict: restores mini_override")
	var legacy := Character.new()
	legacy.from_dict(default_snap)
	_assert.call(legacy.mini_override == "", "Character.from_dict: legacy save without mini_override defaults to empty auto-match")

	# GLB load + cache hit
	MiniCatalog.clear_cache()
	var first := MiniCatalog.load_mini("whole_dwarf_fighter")
	var second := MiniCatalog.load_mini("whole_dwarf_fighter")
	_assert.call(not first.is_empty() and first.get("mesh") != null and first.get("norm_tex") != null and first.get("detail_tex") != null, "MiniCatalog: loads GLB mesh and embedded linear textures")
	_assert.call(first.get("mesh") == second.get("mesh"), "MiniCatalog: second load returns cached Mesh instance")
	MiniCatalog.clear_cache()


static func run_phase1(_assert: Callable) -> void:
	_check_night_amount(_assert)
	_check_renamed_copy_and_cache(_assert)
	_check_broken_override_recipe(_assert)
	_check_sidecar_not_read(_assert)
	_check_mirrored_and_lofted_normals(_assert)
	_check_translucent_surface_split(_assert)
	_check_cold_build_budget(_assert)
	_check_anatomy_words(_assert)
	_check_flat_coil_frame(_assert)


## Optional look anatomy words (heads, wings, tentacles...): defaults change nothing,
## every supported word changes the figure, bad words are reported, and monsters that
## used to share one mesh no longer do.
static func _check_anatomy_words(_assert: Callable) -> void:
	MeshForge.clear_cache()
	var stats := {"STR": 14, "DEX": 12, "CON": 14, "INT": 10, "WIS": 10, "CHA": 10}
	var dragon := {"size": "large", "ability_scores": stats, "look": {"body": "dragon", "hide": "red_scale", "kit": []}}
	var explicit := dragon.duplicate(true)
	explicit.look.merge({"heads": 1, "legs": 4, "wings": "bat", "tail": "long", "horns": "none", "torso": "none", "beak": false, "float": false, "shell": false})
	_assert.call(StatSculpt.compile(dragon).parts == StatSculpt.compile(explicit).parts, "Anatomy: naming a body plan's own defaults compiles to the same parts")

	var samples := {"heads": 3, "legs": 6, "tentacles": 4, "eyes": 3, "wings": "feather", "tail": "stinger", "horns": "long", "torso": "humanoid", "beak": true, "float": true, "shell": true, "maw": true, "cap": true}
	var ignored: Array[String] = []
	var broken: Array[String] = []
	for body in StatSculpt.ANATOMY_SUPPORT:
		if body == "hero":
			continue
		var plain := {"size": "medium", "ability_scores": stats, "look": {"body": body, "hide": "fur", "kit": []}}
		var plain_parts: Variant = StatSculpt.compile(plain).parts
		var plain_built := MeshForge.build(StatSculpt.compile(plain), StatSculpt.PIGMENTS)
		if plain_built.error != "":
			broken.append("%s(%s)" % [body, plain_built.error])
		for word in StatSculpt.ANATOMY_SUPPORT[body]:
			var d := plain.duplicate(true)
			d.look[word] = samples[word]
			var r := StatSculpt.compile(d)
			if r.parts == plain_parts:
				ignored.append("%s.%s" % [body, word])
			var b := MeshForge.build(r, StatSculpt.PIGMENTS)
			if b.error != "" or b.mesh == null or not _all_triangles_match_normals(b.mesh):
				broken.append("%s.%s(%s)" % [body, word, b.error])
	_assert.call(ignored.is_empty(), "Anatomy: every supported word changes the figure on every body plan that lists it (ignored: %s)" % ", ".join(ignored))
	_assert.call(broken.is_empty(), "Anatomy: every body plan and supported word builds cleanly with outward normals (broken: %s)" % ", ".join(broken))

	var probs := StatSculpt.anatomy_problems({"body": "cube", "wings": "bat", "heads": 99, "tail": "curly"})
	var joined := " | ".join(probs)
	_assert.call(joined.contains("wings ignored by body cube") and joined.contains("heads=99") and joined.contains("tail=curly"), "Anatomy: unsupported words and bad values are reported (%s)" % joined)
	_assert.call(" ".join(StatSculpt.anatomy_problems({"body": "quadruped", "legs": 3})).contains("must be even"), "Anatomy: odd leg counts are reported on two-sided bodies")
	_assert.call(StatSculpt.anatomy_problems({"body": "serpent", "legs": 3}).is_empty(), "Anatomy: serpents may have any leg count")
	var bad_heads := dragon.duplicate(true)
	bad_heads.look["heads"] = 99
	_assert.call(StatSculpt.compile(bad_heads).parts == StatSculpt.compile(dragon).parts, "Anatomy: an out-of-range value falls back to the default instead of guessing")

	var by_id: Dictionary = {}
	for m in _load_json_array(CORE_MONSTERS_PATH) + _load_json_array(SRD_MONSTERS_PATH):
		if m is Dictionary:
			by_id[str(m.get("id", ""))] = m
	var still_twins: Array[String] = []
	for pair in [["young_red_dragon", "chimera"], ["phase_spider", "roper"], ["gelatinous_cube", "water_elemental"], ["animated_armor", "treant"], ["brown_bear", "hydra"]]:
		if not (by_id.has(pair[0]) and by_id.has(pair[1])):
			still_twins.append("%s/%s(missing)" % pair)
			continue
		var k0 := MeshForge.cache_key(StatSculpt.compile(by_id[pair[0]]), StatSculpt.PIGMENTS)
		var k1 := MeshForge.cache_key(StatSculpt.compile(by_id[pair[1]]), StatSculpt.PIGMENTS)
		var p0: Variant = StatSculpt.compile(by_id[pair[0]]).parts
		var p1: Variant = StatSculpt.compile(by_id[pair[1]]).parts
		if k0 == k1 or p0 == p1:
			still_twins.append("%s/%s" % pair)
	_assert.call(still_twins.is_empty(), "Anatomy: monsters that shared one body plan now differ in parts (still alike: %s)" % ", ".join(still_twins))


## A flat coil swept with "ref": [0, 1, 0] keeps its frame; the default frame flips 180 degrees
## where the path turns through the reference axis, which pinches the tube.
static func _check_flat_coil_frame(_assert: Callable) -> void:
	var coil := {"op": "sweep", "mat": "pewter", "sides": 8, "ref": [0, 1, 0], "path": [[0.3, 0.1, 0, 0.05], [0, 0.1, 0.3, 0.05], [-0.3, 0.1, 0, 0.05], [0, 0.1, -0.3, 0.05], [0.25, 0.1, -0.05, 0.05]]}
	var plain := coil.duplicate(true)
	plain.erase("ref")
	var with_ref := _max_ring_twist(coil, 8)
	var without := _max_ring_twist(plain, 8)
	_assert.call(with_ref < 120.0, "MeshForge: a flat coil with ref [0,1,0] has no frame flip (worst ring step %.1f deg)" % with_ref)
	_assert.call(without > 150.0, "MeshForge: the default frame still flips on a flat coil, so ref is needed (worst ring step %.1f deg)" % without)
	var bad := {"name": "bad_ref", "parts": [coil.duplicate(true)]}
	bad.parts[0]["ref"] = [0, 0, 0]
	_assert.call(MeshForge.validate(bad, StatSculpt.PIGMENTS).contains("ref"), "MeshForge: a zero sweep ref is rejected by validate")


static func _max_ring_twist(part: Dictionary, sides: int) -> float:
	var f := MeshForge.new()
	f._part(part, StatSculpt.PIGMENTS)
	# the tube is rows * sides vertices; each thick end adds a cap of 1 + sides after it
	var rows := (f.pos.size() - 2 * (1 + sides)) / sides
	var centers: Array = []
	for r in rows:
		var c := Vector3.ZERO
		for k in sides:
			c += f.pos[r * sides + k]
		centers.append(c / float(sides))
	var worst := 0.0
	for r in range(1, rows):
		var a: Vector3 = f.pos[(r - 1) * sides] - centers[r - 1]
		var b: Vector3 = f.pos[r * sides] - centers[r]
		if a.length() > 1e-5 and b.length() > 1e-5:
			worst = maxf(worst, rad_to_deg(a.angle_to(b)))
	return worst


static func _check_night_amount(_assert: Callable) -> void:
	_assert.call(TableMapView.night_amount(0) == 0.0, "World map: 08:00 start is full day")
	_assert.call(TableMapView.night_amount(12 * 3600) > 0.0 and TableMapView.night_amount(12 * 3600) < 1.0, "World map: 20:00 is dusk (partial night)")
	_assert.call(TableMapView.night_amount(15 * 3600) == 1.0, "World map: 23:00 is full night")
	_assert.call(TableMapView.night_amount(22 * 3600) > 0.0 and TableMapView.night_amount(22 * 3600) < 1.0, "World map: 06:00 is dawn (partial night)")
	_assert.call(TableMapView.night_amount(23 * 3600) == 0.0, "World map: 07:00 is full day")


static func _check_renamed_copy_and_cache(_assert: Callable) -> void:
	MeshForge.clear_cache()
	var orig := {
		"id": "goblin",
		"name": "Goblin Warrior",
		"description": "A sneaky goblin.",
		"size": "small",
		"ability_scores": {"STR": 8, "DEX": 15, "CON": 10, "INT": 10, "WIS": 8, "CHA": 8},
		"attacks": [{"id": "scimitar", "name": "Scimitar", "damage": "1d6 + 2"}],
		"special_abilities": [{"id": "nimble_escape", "name": "Nimble Escape"}],
		"look": {"body": "biped", "hide": "goblin", "kit": ["sword", "bow"]},
	}
	var renamed := orig.duplicate(true)
	renamed["id"] = "homebrew_cave_raider_99"
	renamed["name"] = "Totally Different Monster Name"
	renamed["description"] = "Changed lore."
	renamed["attacks"] = [{"id": "greatclub_of_doom", "name": "Fireball Greataxe", "damage": "9d12"}]
	renamed["special_abilities"] = [{"id": "spider_climb", "name": "Fly and Burn"}]

	var r1 := StatSculpt.compile(orig)
	var r2 := StatSculpt.compile(renamed)
	_assert.call(r1.get("parts") == r2.get("parts"), "Phase 1: renamed monster copy compiles to identical recipe parts")

	var k1 := MeshForge.cache_key(r1, StatSculpt.PIGMENTS)
	var k2 := MeshForge.cache_key(r2, StatSculpt.PIGMENTS)
	_assert.call(k1 == k2 and not k1.is_empty(), "Phase 1: renamed monster copy produces identical stable cache key")

	var b1 := MeshForge.build(r1, StatSculpt.PIGMENTS)
	var b2 := MeshForge.build(r2, StatSculpt.PIGMENTS)
	_assert.call(b1.error == "" and b2.error == "", "Phase 1: renamed monster pair builds without error")
	_assert.call(b1.mesh != null and b1.mesh == b2.mesh, "Phase 1: renamed monster copy shares the exact same cached ArrayMesh")

	# Character equipment fields also ignore item id/name.
	var hero1 := {
		"id": "hero_a",
		"name": "Aldric",
		"size": "medium",
		"ability_scores": {"STR": 16, "DEX": 12, "CON": 14},
		"look": {"body": "biped", "hide": "human"},
		"equipped_items": [
			{"id": "plate_armor", "name": "Plate Armor", "type": "armor", "armor_type": "heavy", "is_metal": true},
			{"id": "longsword", "name": "Longsword", "type": "weapon", "damage_type": "slashing", "range": 1},
			{"id": "shield", "name": "Shield", "type": "shield"},
		],
	}
	var hero2 := hero1.duplicate(true)
	hero2["id"] = "hero_b"
	hero2["name"] = "Renamed Paladin"
	hero2["equipped_items"][0]["id"] = "sun_plate_copy"
	hero2["equipped_items"][0]["name"] = "Sun Plate"
	hero2["equipped_items"][1]["id"] = "blade_copy"
	hero2["equipped_items"][1]["name"] = "Renamed Blade"
	hero2["equipped_items"][2]["id"] = "aegis_copy"
	hero2["equipped_items"][2]["name"] = "Renamed Aegis"
	var hr1 := StatSculpt.compile(hero1)
	var hr2 := StatSculpt.compile(hero2)
	var hb1 := MeshForge.build(hr1, StatSculpt.PIGMENTS)
	var hb2 := MeshForge.build(hr2, StatSculpt.PIGMENTS)
	_assert.call(hr1.get("parts") == hr2.get("parts") and hb1.mesh == hb2.mesh, "Phase 1: renamed character & equipment copy shares recipe and cached ArrayMesh")


static func _check_broken_override_recipe(_assert: Callable) -> void:
	MeshForge.clear_cache()
	var fallback_ref := MeshForge.build(MeshForge.fallback_recipe(1.0), StatSculpt.PIGMENTS)

	var broken_path := "user://stat_sculpt_broken_override_test.json"
	var f := FileAccess.open(broken_path, FileAccess.WRITE)
	_assert.call(f != null, "Phase 1: test can write temporary broken override recipe")
	if f != null:
		f.store_string(JSON.stringify({
			"parts": [
				{"op": "ellipsoid", "mat": "unobtainium", "at": [0, 0.5, 0], "size": [0.2, 0.2, 0.2]}
			]
		}))
		f.close()

	var def := {
		"size": "medium",
		"ability_scores": {"STR": 10, "DEX": 10, "CON": 10},
		"look": {"body": "dragon", "hide": "red_scale", "recipe": broken_path},
	}
	var compiled := StatSculpt.compile(def)
	var built := MeshForge.build(compiled, StatSculpt.PIGMENTS)
	_assert.call(not str(built.error).is_empty(), "Phase 1: broken override recipe reports a validation error")
	_assert.call(str(built.error).contains("stat_sculpt_broken_override_test.json"), "Phase 1: broken override error names the broken file (got: %s)" % str(built.error))
	_assert.call(built.mesh == fallback_ref.mesh and int(built.verts) > 0, "Phase 1: broken override recipe returns the fallback pawn mesh")

	if FileAccess.file_exists(broken_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(broken_path))

	var missing_path := "user://stat_sculpt_missing_override_test.json"
	var missing_def := {
		"size": "medium",
		"ability_scores": {"STR": 10, "DEX": 10, "CON": 10},
		"look": {"body": "biped", "hide": "human", "recipe": missing_path},
	}
	var missing_built := MeshForge.build(StatSculpt.compile(missing_def), StatSculpt.PIGMENTS)
	_assert.call(str(missing_built.error).contains("stat_sculpt_missing_override_test.json"), "Phase 1: missing override recipe error names the missing file (got: %s)" % str(missing_built.error))
	_assert.call(missing_built.mesh == fallback_ref.mesh, "Phase 1: missing override recipe returns the fallback pawn mesh")


static func _check_sidecar_not_read(_assert: Callable) -> void:
	# "goblin" exists in core_monsters.json and in the old spike sidecar looks.json.
	# Stripping inline `look` must fall back to the pawn, never read a sidecar by id.
	var stripped := {
		"id": "goblin",
		"name": "Goblin Warrior",
		"size": "small",
		"ability_scores": {"STR": 8, "DEX": 15, "CON": 10},
		"attacks": [{"id": "scimitar", "name": "Scimitar"}],
	}
	var recipe := StatSculpt.compile(stripped)
	_assert.call(recipe.has("fallback") and str(recipe.get("name", "")) == "fallback", "Phase 1: monster without inline look falls back and never reads a sidecar by id")


static func _check_mirrored_and_lofted_normals(_assert: Callable) -> void:
	MeshForge.clear_cache()
	# 1. Mirrored ellipsoid: verify both winding agreement AND outward normal direction from both centers.
	var mirror_recipe := {
		"name": "mirror_test",
		"parts": [
			{"op": "ellipsoid", "mat": "pewter", "at": [0.35, 0.5, 0.0], "size": [0.15, 0.15, 0.15], "mirror_x": 0.0},
		],
	}
	var mirror_res := MeshForge.build(mirror_recipe, StatSculpt.PIGMENTS)
	_assert.call(mirror_res.error == "" and mirror_res.mesh != null, "Phase 1: mirrored ellipsoid builds cleanly")
	var mirror_winding_ok := _all_triangles_match_normals(mirror_res.mesh)
	_assert.call(mirror_winding_ok, "Phase 1: mirrored ellipsoid triangles are oriented CW to their vertex normals")

	var mirror_outward_ok := true
	var m_mesh: ArrayMesh = mirror_res.mesh
	var m_arr: Array = m_mesh.surface_get_arrays(0)
	var m_pos: PackedVector3Array = m_arr[Mesh.ARRAY_VERTEX]
	var m_nrm: PackedVector3Array = m_arr[Mesh.ARRAY_NORMAL]
	for i in m_pos.size():
		var v := m_pos[i]
		var center := Vector3(0.35 if v.x >= 0.0 else -0.35, 0.5, 0.0)
		var radial := v - center
		if radial.length() > 1e-4 and m_nrm[i].dot(radial) <= 0.0:
			mirror_outward_ok = false
			break
	_assert.call(mirror_outward_ok, "Phase 1: mirrored ellipsoid vertex normals point outward on both original and mirrored halves")

	# 2. Convex lofted tube + mirrored loft: verify winding agreement AND outward radial/cap normals.
	var ring0: Array = []
	var ring1: Array = []
	for k in 8:
		var ang := TAU * float(k) / 8.0
		ring0.append([0.3 + cos(ang) * 0.12, 0.2, sin(ang) * 0.12])
		ring1.append([0.3 + cos(ang) * 0.12, 0.7, sin(ang) * 0.12])
	var loft_recipe := {
		"name": "loft_test",
		"parts": [
			{"op": "loft", "mat": "pewter", "sides": 8, "rings": [ring0, ring1], "mirror_x": 0.0},
		],
	}
	var loft_res := MeshForge.build(loft_recipe, StatSculpt.PIGMENTS)
	_assert.call(loft_res.error == "" and loft_res.mesh != null, "Phase 1: mirrored loft builds cleanly")
	_assert.call(_all_triangles_match_normals(loft_res.mesh), "Phase 1: mirrored loft triangles are oriented CW to their vertex normals")

	var loft_outward_ok := true
	var l_mesh: ArrayMesh = loft_res.mesh
	var l_arr: Array = l_mesh.surface_get_arrays(0)
	var l_pos: PackedVector3Array = l_arr[Mesh.ARRAY_VERTEX]
	var l_nrm: PackedVector3Array = l_arr[Mesh.ARRAY_NORMAL]
	for i in l_pos.size():
		var v := l_pos[i]
		var axis_x := 0.3 if v.x >= 0.0 else -0.3
		var center := Vector3(axis_x, 0.45, 0.0)
		var out_vec := v - center
		if out_vec.length() > 1e-4 and l_nrm[i].dot(out_vec) <= 0.0:
			loft_outward_ok = false
			break
	_assert.call(loft_outward_ok, "Phase 1: lofted and mirrored-lofted part normals point outward")


static func _all_triangles_match_normals(mesh: ArrayMesh) -> bool:
	if mesh == null or mesh.get_surface_count() == 0:
		return false
	for s in mesh.get_surface_count():
		var arr := mesh.surface_get_arrays(s)
		var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var norms: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		var indices: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		if indices.size() < 3:
			return false
		for t in range(0, indices.size(), 3):
			var ia := indices[t]
			var ib := indices[t + 1]
			var ic := indices[t + 2]
			var a := verts[ia]
			var b := verts[ib]
			var c := verts[ic]
			var geo := (c - a).cross(b - a)
			if geo.length_squared() < 1e-12:
				continue
			var avg_n := norms[ia] + norms[ib] + norms[ic]
			if geo.dot(avg_n) < -1e-6:
				return false
	return true


static func _check_translucent_surface_split(_assert: Callable) -> void:
	MeshForge.clear_cache()
	var ooze_def := {
		"size": "large",
		"ability_scores": {"STR": 14, "DEX": 3, "CON": 20},
		"look": {"body": "cube", "hide": "jelly", "kit": []},
	}
	var ooze_res := MeshForge.build(StatSculpt.compile(ooze_def), StatSculpt.PIGMENTS)
	var mesh: ArrayMesh = ooze_res.mesh
	_assert.call(ooze_res.error == "" and mesh != null, "Phase 1: translucent ooze builds cleanly")
	_assert.call(mesh.get_surface_count() == 2, "Phase 1: translucent pigment splits into 2 surfaces (got %d)" % mesh.get_surface_count())
	if mesh.get_surface_count() == 2:
		_assert.call(mesh.surface_get_name(0) == "paint" and mesh.surface_get_name(1) == "glass", "Phase 1: surface 0 is 'paint' and surface 1 is 'glass'")
		var arr0 := mesh.surface_get_arrays(0)
		var col0: PackedColorArray = arr0[Mesh.ARRAY_COLOR]
		var idx0: PackedInt32Array = arr0[Mesh.ARRAY_INDEX]
		var opaque_ok := idx0.size() > 0
		for i in idx0:
			var a := col0[i].a
			if a > 0.05 and a < 0.95:
				opaque_ok = false
				break
		var arr1 := mesh.surface_get_arrays(1)
		var col1: PackedColorArray = arr1[Mesh.ARRAY_COLOR]
		var idx1: PackedInt32Array = arr1[Mesh.ARRAY_INDEX]
		var glass_ok := idx1.size() > 0
		for i in idx1:
			var a := col1[i].a
			if a <= 0.05 or a >= 0.95:
				glass_ok = false
				break
		_assert.call(opaque_ok and glass_ok, "Phase 1: 'paint' surface has only opaque/metal triangles and 'glass' surface has only translucent triangles")

	# Opaque-only figure produces only the single 'paint' surface.
	var solid_def := {
		"size": "medium",
		"ability_scores": {"STR": 12, "DEX": 12, "CON": 12},
		"look": {"body": "biped", "hide": "human", "kit": ["sword", "shield"]},
	}
	var solid_res := MeshForge.build(StatSculpt.compile(solid_def), StatSculpt.PIGMENTS)
	_assert.call(solid_res.mesh != null and solid_res.mesh.get_surface_count() == 1 and solid_res.mesh.surface_get_name(0) == "paint", "Phase 1: opaque-only figure uses a single 'paint' surface")


static func _check_cold_build_budget(_assert: Callable) -> void:
	var srd := _load_json_array(SRD_MONSTERS_PATH)
	var core := _load_json_array(CORE_MONSTERS_PATH)
	var by_id: Dictionary = {}
	for m in core + srd:
		if m is Dictionary:
			by_id[str(m.get("id", ""))] = m

	# 15 distinct in-scope monsters covering all 7 body plans + varied kits/sizes.
	var lineup_ids := [
		"goblin",
		"skeleton",
		"orc",
		"ogre",
		"iron_golem",
		"dire_wolf",
		"adult_red_dragon",
		"giant_spider",
		"gelatinous_cube",
		"fire_elemental",
		"bandit",
		"knight",
		"mage",
		"lich",
		"owlbear",
	]
	var lineup: Array[Dictionary] = []
	for mid in lineup_ids:
		if by_id.has(mid):
			lineup.append(by_id[mid])
	# Backfill from SRD if any ID differs so we always time 15 distinct monsters.
	for m in srd:
		if lineup.size() >= 15:
			break
		if m is Dictionary and not lineup.has(m):
			lineup.append(m)

	_assert.call(lineup.size() == 15, "Phase 1: cold-build benchmark assembled 15 distinct monsters")
	MeshForge.clear_cache()
	var t0 := Time.get_ticks_usec()
	var ok_count := 0
	for m in lineup:
		var r := StatSculpt.compile(m)
		var b := MeshForge.build(r, StatSculpt.PIGMENTS)
		if b.error == "" and b.mesh != null and int(b.verts) > 0:
			ok_count += 1
	var elapsed_ms := float(Time.get_ticks_usec() - t0) / 1000.0
	print("[StatSculptChecks] 15-figure cold compile+build: %.2f ms (%d/15 ok)" % [elapsed_ms, ok_count])
	_assert.call(ok_count == 15, "Phase 1: all 15 cold-build lineup monsters built cleanly (%d/15)" % ok_count)
	_assert.call(elapsed_ms < 250.0, "Phase 1: 15-figure cold build runs under 250 ms (measured %.2f ms)" % elapsed_ms)

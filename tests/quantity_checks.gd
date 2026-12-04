## S-197 / CXM-09 logic checks: measured units vs purchase lots, partial/full/clamped/refused
## transfers, finite room stock, empty vessel survival, container/carry mass, and active fuel.
class_name QuantityChecks
extends RefCounted


static func load_fixtures() -> void:
	DataLoader._load_json_file("res://data/fixtures/batch_cxm_09/items.json", "item")


static func _fresh_actor(id: String) -> Character:
	var c := Character.new()
	c.initialize(id, "human", "fighter", AbilityScores.new())
	c.character_id = id
	c.inventory = Inventory.new()
	c.inventory.owner_character_ref = weakref(c)
	return c


static func run(check: Callable) -> void:
	load_fixtures()
	check.call(DataLoader.get_load_errors().is_empty(), "CXM-09 measured and light_source fixture definitions pass DataLoader validation")
	_schema_and_lots(check)
	_portions_and_independence(check)
	_transfers_and_room_stock(check)
	_mass_and_containers(check)
	_cumulative_active_fuel(check)
	_review_regressions(check)


static func _schema_and_lots(check: Callable) -> void:
	var bad_unit := {"id": "bad:unit", "name": "Bad", "type": "tool", "measured": {"unit": "servings", "capacity": 3}}
	var bad_lot := {"id": "bad:lot", "name": "Bad Lot", "type": "tool", "purchase_quantity": 0}
	var bad_whole := {"id": "bad:whole", "name": "Bad Uses", "type": "tool", "measured": {"unit": "uses", "capacity": 2.5}}
	var bad_fuel := {"id": "bad:fuel", "name": "Bad Fuel", "type": "tool", "measured": {"unit": "pints", "capacity": 2, "fuel_kind": "oil"}}
	var bad_basis := {"id": "bad:basis", "name": "Bad Basis", "type": "tool", "measured": {"unit": "pints", "capacity": 4, "weight_basis": "full"}}
	var bad_light := {"id": "bad:light", "name": "Bad Light", "type": "tool", "light_source": {"bright_radius_feet": 20, "dim_radius_feet": 10, "duration_seconds": 60}}
	check.call(
		not QuantityRules.definition_error(bad_unit).is_empty()
		and not QuantityRules.definition_error(bad_lot).is_empty()
		and not QuantityRules.definition_error(bad_whole).is_empty()
		and not QuantityRules.definition_error(bad_fuel).is_empty()
		and not QuantityRules.definition_error(bad_basis).is_empty()
		and not LightSourceRules.definition_error(bad_light).is_empty(),
		"CXM-09 schema validation rejects unsupported units, non-whole discrete capacities, unpaired fuel fields, weightless full-basis items, and inverted light radii"
	)
	var actor := _fresh_actor("cxm09_lots")
	var sheet_copy := Batch041Checks.add_copy(actor, "fixture:parchment_bundle")
	var flask_copy := Batch041Checks.add_copy(actor, "fixture:oil_flask_lot")
	var parchment_def := DataLoader.get_item("fixture:parchment_bundle")
	var flask_def := DataLoader.get_item("fixture:oil_flask_lot")
	check.call(
		int(parchment_def.get("purchase_quantity", 0)) == 10
		and is_equal_approx(QuantityRules.amount(actor.inventory.get_instance(sheet_copy)), 5.0)
		and int(flask_def.get("purchase_quantity", 0)) == 2
		and is_equal_approx(QuantityRules.amount(actor.inventory.get_instance(flask_copy)), 1.0),
		"CXM-09 purchase_quantity lot counts stay distinct from per-copy measured capacities"
	)


static func _portions_and_independence(check: Callable) -> void:
	var medic := _fresh_actor("cxm09_medic")
	var kit_a := Batch041Checks.add_copy(medic, "fixture:field_kit")
	var kit_b := Batch041Checks.add_copy(medic, "fixture:field_kit")
	var bad_half := QuantityRules.consume(medic.inventory, kit_a, 0.5)
	var spend_three := QuantityRules.consume(medic.inventory, kit_a, 3.0)
	var over_spend := QuantityRules.consume(medic.inventory, kit_a, 8.0)
	check.call(
		not bool(bad_half.get("success", true))
		and bool(spend_three.get("success", false))
		and not bool(over_spend.get("success", true))
		and is_equal_approx(QuantityRules.amount(medic.inventory.get_instance(kit_a)), 7.0)
		and is_equal_approx(QuantityRules.amount(medic.inventory.get_instance(kit_b)), 10.0),
		"CXM-09 discrete uses reject fractional/excess requests and keep equal copies independent"
	)
	var finish_kit := QuantityRules.consume(medic.inventory, kit_a, 7.0)
	check.call(
		bool(finish_kit.get("success", false))
		and medic.inventory.get_instance(kit_a).is_empty()
		and is_equal_approx(QuantityRules.amount(medic.inventory.get_instance(kit_b)), 10.0),
		"CXM-09 exhausting a non-vessel 10-use kit removes only that exhausted copy once"
	)
	var scribe := _fresh_actor("cxm09_scribe")
	var sheets := Batch041Checks.add_copy(scribe, "fixture:parchment_bundle")
	var used_sheets := QuantityRules.consume(scribe.inventory, sheets, 2.0)
	var rations := Batch041Checks.add_copy(scribe, "fixture:travel_rations")
	var half_day := QuantityRules.consume(scribe.inventory, rations, 0.5, scribe)
	check.call(
		bool(used_sheets.get("success", false))
		and is_equal_approx(QuantityRules.amount(scribe.inventory.get_instance(sheets)), 3.0)
		and bool(half_day.get("success", false))
		and is_equal_approx(QuantityRules.amount(scribe.inventory.get_instance(rations)), 0.5)
		and is_equal_approx(scribe.food_eaten_today_pounds, 0.5),
		"CXM-09 sheets and days track independent remaining portions and record size-scaled food intake"
	)


static func _transfers_and_room_stock(check: Callable) -> void:
	var carrier := _fresh_actor("cxm09_transfer")
	var skin_a := Batch041Checks.add_copy(carrier, "fixture:waterskin_full")
	var skin_b := Batch041Checks.add_copy(carrier, "fixture:waterskin_full")
	var cask := Batch041Checks.add_copy(carrier, "fixture:water_cask")
	var oil := Batch041Checks.add_copy(carrier, "fixture:oil_jug")
	var wrong_sub := QuantityRules.transfer(carrier.inventory, oil, carrier.inventory, cask, 1.0)
	check.call(not bool(wrong_sub.get("success", true)), "CXM-09 incompatible substances refuse transfer before mutating either vessel")
	var partial := QuantityRules.transfer(carrier.inventory, skin_a, carrier.inventory, cask, 2.0)
	var full_empty := QuantityRules.transfer(carrier.inventory, skin_a, carrier.inventory, cask)
	check.call(
		bool(partial.get("success", false))
		and bool(full_empty.get("success", false))
		and not carrier.inventory.get_instance(skin_a).is_empty()
		and is_equal_approx(QuantityRules.amount(carrier.inventory.get_instance(skin_a)), 0.0)
		and is_equal_approx(QuantityRules.amount(carrier.inventory.get_instance(skin_b)), 4.0)
		and is_equal_approx(QuantityRules.amount(carrier.inventory.get_instance(cask)), 0.5),
		"CXM-09 partial and full pint-to-gallon transfers conserve exact volume and retain the empty waterskin"
	)
	var back := QuantityRules.transfer(carrier.inventory, cask, carrier.inventory, skin_a, 0.375)
	var refused_over := QuantityRules.transfer(carrier.inventory, skin_b, carrier.inventory, skin_a, 4.0, "refuse")
	var clamped_over := QuantityRules.transfer(carrier.inventory, skin_b, carrier.inventory, skin_a, 4.0, "clamp")
	var full_again := QuantityRules.transfer(carrier.inventory, skin_b, carrier.inventory, skin_a, 1.0, "clamp")
	var total_pints := QuantityRules.amount(carrier.inventory.get_instance(skin_a)) + QuantityRules.amount(carrier.inventory.get_instance(skin_b)) + QuantityRules.convert_units(QuantityRules.amount(carrier.inventory.get_instance(cask)), "gallons", "pints")
	check.call(
		bool(back.get("success", false))
		and not bool(refused_over.get("success", true))
		and bool(clamped_over.get("success", false))
		and is_equal_approx(float(clamped_over.get("moved_source", 0.0)), 1.0)
		and is_equal_approx(float(clamped_over.get("overflow_source", 0.0)), 3.0)
		and not bool(full_again.get("success", true))
		and is_equal_approx(QuantityRules.amount(carrier.inventory.get_instance(skin_a)), 4.0)
		and is_equal_approx(QuantityRules.amount(carrier.inventory.get_instance(skin_b)), 3.0)
		and is_equal_approx(total_pints, 8.0),
		"CXM-09 overcapacity refuse and clamp modes neither lose nor duplicate a single pint"
	)
	var room := {
		"id": "cxm09_room",
		"plane": "material",
		"cells": [[0, 0], [1, 0], [0, 1]],
		"party_positions": {carrier.character_id: [0, 0]},
		"objects": [
			{"id": "cistern", "name": "Stone Cistern", "kind": "container", "open": true, "position": [1, 0], "contents": [], "food_or_drink": true, "water_gallons": 0.25, "capacity_gallons": 1.0, "contamination": ["poison"]},
			{"id": "food_basket", "name": "Food Basket", "kind": "container", "open": true, "position": [0, 1], "contents": [], "food_or_drink": true, "food_servings": 3}
		]
	}
	var loaf := Batch041Checks.add_copy(carrier, "fixture:created_loaf")
	var dirty_fill := QuantityRules.fill_from_room(room, "cistern", carrier, cask)
	LocalRoomRules.get_object(room, "cistern")["contamination"] = []
	var exhaust_cistern := QuantityRules.fill_from_room(room, "cistern", carrier, cask, 1.0, "clamp")
	var cistern_after_exhaust := float(LocalRoomRules.get_object(room, "cistern").get("water_gallons", -1.0))
	var empty_cistern_retry := QuantityRules.fill_from_room(room, "cistern", carrier, cask)
	var servings_refused := QuantityRules.fill_from_room(room, "food_basket", carrier, loaf)
	var pour_clamp_room := QuantityRules.pour_into_room(room, "cistern", carrier, skin_a, 4.0, "clamp")
	var pour_more_room := QuantityRules.pour_into_room(room, "cistern", carrier, skin_b, 3.0, "clamp")
	var pour_over_room := QuantityRules.pour_into_room(room, "cistern", carrier, cask, 0.375, "clamp")
	check.call(
		not bool(dirty_fill.get("success", true))
		and bool(exhaust_cistern.get("success", false))
		and is_equal_approx(cistern_after_exhaust, 0.0)
		and not bool(empty_cistern_retry.get("success", true))
		and not bool(servings_refused.get("success", true))
		and int(LocalRoomRules.get_object(room, "food_basket").get("food_servings", 0)) == 3
		and bool(pour_clamp_room.get("success", false))
		and bool(pour_more_room.get("success", false))
		and bool(pour_over_room.get("success", false))
		and is_equal_approx(float(LocalRoomRules.get_object(room, "cistern").get("water_gallons", 0.0)), 1.0)
		and is_equal_approx(QuantityRules.amount(carrier.inventory.get_instance(cask)), 0.25),
		"CXM-09 room stock refuses contaminated water and unmeasured food_servings, exhausts finite gallons once, and clamps pours at capacity"
	)


static func _mass_and_containers(check: Callable) -> void:
	var packer := _fresh_actor("cxm09_packer")
	var pack := Batch041Checks.add_copy(packer, "backpack")
	var skin := Batch041Checks.add_copy(packer, "fixture:waterskin_full")
	var full_load := CarryingRules.inventory_load(packer)
	var drink_pint := QuantityRules.consume(packer.inventory, skin, 1.0, packer)
	var partial_load := CarryingRules.inventory_load(packer)
	var partial_stow := ContainerRules.put(packer.inventory, pack, skin, "main")
	var loaf := Batch041Checks.add_copy(packer, "fixture:created_loaf")
	var heavy_stow := ContainerRules.put(packer.inventory, pack, loaf, "main")
	var eat_fifteen := QuantityRules.consume(packer.inventory, loaf, 15.0, packer)
	var light_stow := ContainerRules.put(packer.inventory, pack, loaf, "main")
	check.call(
		full_load == {"known_lb": 10.0, "unknown": 0}
		and bool(drink_pint.get("success", false))
		and partial_load == {"known_lb": 5.0, "unknown": 1}
		and not bool(partial_stow.get("success", true))
		and not bool(heavy_stow.get("success", true))
		and bool(eat_fifteen.get("success", false))
		and bool(light_stow.get("success", false))
		and CarryingRules.inventory_load(packer) == {"known_lb": 25.0, "unknown": 1},
		"CXM-09 full-basis Waterskin becomes unknown weight when partially emptied, and measured pound batches obey container max_weight"
	)


static func _cumulative_active_fuel(check: Callable) -> void:
	var scout := _fresh_actor("cxm09_fuel")
	var cat_lantern := Batch041Checks.add_copy(scout, "lantern_hooded")
	var cat_oil_1 := Batch041Checks.add_copy(scout, "oil_flask")
	var cat_oil_2 := Batch041Checks.add_copy(scout, "oil_flask")
	var lit_1 := scout.inventory.consume_instance(cat_lantern, scout)
	LightSourceRules.advance_inventory(scout.inventory, 3600)
	var ext_1 := LightSourceRules.extinguish(scout.inventory, cat_lantern)
	LightSourceRules.advance_inventory(scout.inventory, 28800)
	var whole_refuel_blocked := LightSourceRules.refuel(scout.inventory, cat_lantern, cat_oil_2)
	var rekindled := scout.inventory.consume_instance(cat_lantern, scout)
	LightSourceRules.advance_inventory(scout.inventory, 18000)
	var empty_lantern := scout.inventory.get_instance(cat_lantern)
	check.call(
		bool(lit_1.get("success", false))
		and scout.inventory.get_instance(cat_oil_1).is_empty()
		and not scout.inventory.get_instance(cat_oil_2).is_empty()
		and bool(ext_1.get("success", false))
		and not bool(whole_refuel_blocked.get("success", true))
		and bool(rekindled.get("success", false))
		and not scout.inventory.get_instance(cat_oil_2).is_empty()
		and int(rekindled.get("remaining_seconds", 0)) == 18000
		and not empty_lantern.is_empty()
		and not LightSourceRules.is_lit(empty_lantern)
		and LightSourceRules.remaining_seconds(empty_lantern) == 0,
		"CXM-09 extinguishing, waiting, and rekindling spend only active fuel time without eating another flask, and the empty lantern survives"
	)
	var gen_lantern := Batch041Checks.add_copy(scout, "fixture:fuel_lantern")
	var oil_jug := Batch041Checks.add_copy(scout, "fixture:oil_jug")
	var gen_lit := scout.inventory.consume_instance(gen_lantern, scout)
	LightSourceRules.advance_inventory(scout.inventory, 5400)
	var gen_ext := LightSourceRules.extinguish(scout.inventory, gen_lantern)
	var top_off := LightSourceRules.refuel(scout.inventory, gen_lantern, oil_jug)
	check.call(
		bool(gen_lit.get("success", false))
		and bool(gen_ext.get("success", false))
		and bool(top_off.get("success", false))
		and LightSourceRules.remaining_seconds(scout.inventory.get_instance(gen_lantern)) == 21600
		and is_equal_approx(QuantityRules.amount(scout.inventory.get_instance(oil_jug)), 0.75),
		"CXM-09 fractional oil jug fuels and tops up a generic lantern using only the exact oil needed"
	)
	var taper := Batch041Checks.add_copy(scout, "fixture:wax_taper")
	var taper_lit := scout.inventory.consume_instance(taper, scout)
	LightSourceRules.advance_inventory(scout.inventory, 1200)
	LightSourceRules.extinguish(scout.inventory, taper)
	LightSourceRules.advance_inventory(scout.inventory, 7200)
	var taper_rekindled := scout.inventory.consume_instance(taper, scout)
	LightSourceRules.advance_inventory(scout.inventory, 2400)
	var taper_dead := scout.inventory.consume_instance(taper, scout)
	check.call(
		bool(taper_lit.get("success", false))
		and bool(taper_rekindled.get("success", false))
		and int(taper_rekindled.get("remaining_seconds", 0)) == 2400
		and not bool(taper_dead.get("success", true)),
		"CXM-09 self-fueled light preserves remaining seconds while unlit and refuses relighting once exhausted"
	)


static func _review_regressions(check: Callable) -> void:
	# 1. Cursed non-vessel exhaustion in transfer destroys cleanly without duplicating liquid.
	DataLoader.items["fixture:cursed_oil_ampoule"] = {
		"id": "fixture:cursed_oil_ampoule", "name": "Cursed Oil Ampoule", "type": "tool",
		"cursed": true, "requires_attunement": true,
		"measured": {"unit": "pints", "capacity": 1, "initial": 1, "retain_empty": false, "substance": "oil", "fuel_kind": "oil", "fuel_seconds_per_unit": 21600}
	}
	DataLoader.items["fixture:oil_vial_oz"] = {
		"id": "fixture:oil_vial_oz", "name": "Oil Vial", "type": "tool",
		"measured": {"unit": "ounces", "capacity": 12, "initial": 2, "retain_empty": true, "substance": "oil"}
	}
	DataLoader.items["fixture:oil_can_gal"] = {
		"id": "fixture:oil_can_gal", "name": "Oil Can", "type": "tool",
		"measured": {"unit": "gallons", "capacity": 1, "initial": 1, "retain_empty": true, "substance": "oil"}
	}
	var tester := _fresh_actor("cxm09_reg")
	var ampoule := Batch041Checks.add_copy(tester, "fixture:cursed_oil_ampoule")
	var amp_rec := tester.inventory.get_instance(ampoule)
	amp_rec.state["attuned_to"] = tester.character_id
	amp_rec.state["cursed_attunement"] = true
	tester.inventory.update_instance(amp_rec)
	var oil_jug := Batch041Checks.add_copy(tester, "fixture:oil_jug")
	QuantityRules.consume(tester.inventory, oil_jug, 1.5)
	var cursed_pour := QuantityRules.transfer(tester.inventory, ampoule, tester.inventory, oil_jug, 1.0, "clamp")
	check.call(
		bool(cursed_pour.get("success", false))
		and tester.inventory.get_instance(ampoule).is_empty()
		and is_equal_approx(QuantityRules.amount(tester.inventory.get_instance(oil_jug)), 1.5),
		"CXM-09 exhausting a cursed non-vessel source destroys the source copy cleanly without duplicating liquid"
	)

	# 2. Sub-sixteenth gallons <-> ounces / 0.25-pint round-trip and clamped gallons -> ounces transfer.
	var vial := Batch041Checks.add_copy(tester, "fixture:oil_vial_oz")
	var can := Batch041Checks.add_copy(tester, "fixture:oil_can_gal")
	var clamp_gal_oz := QuantityRules.transfer(tester.inventory, can, tester.inventory, vial, 0.25, "clamp")
	var pour_back_oz := QuantityRules.transfer(tester.inventory, vial, tester.inventory, can, 3.0, "clamp")
	check.call(
		bool(clamp_gal_oz.get("success", false))
		and is_equal_approx(float(clamp_gal_oz.get("destination_amount", 0.0)), 12.0)
		and is_equal_approx(float(clamp_gal_oz.get("source_remaining", 0.0)), 1.0 - 10.0 / 128.0)
		and bool(pour_back_oz.get("success", false))
		and is_equal_approx(QuantityRules.amount(tester.inventory.get_instance(vial)), 9.0)
		and is_equal_approx(QuantityRules.amount(tester.inventory.get_instance(can)), 1.0 - 7.0 / 128.0),
		"CXM-09 gallons, pints, and ounces conserve exact fluid ounces across clamped and odd-ounce transfers"
	)

	# 3. Place + Take round-trip on partial full-basis Waterskin preserves unknown mass; self-pour checks carry_lb.
	var weak_actor := _fresh_actor("cxm09_weak")
	weak_actor.ability_scores.set_score("STR", 1) # carry_lb = 15.0 lb
	var skin := Batch041Checks.add_copy(weak_actor, "fixture:waterskin_full")
	QuantityRules.consume(weak_actor.inventory, skin, 1.0, weak_actor) # now 3/4 pints -> unknown weight
	var room := {
		"id": "cxm09_drop_room", "plane": "material",
		"cells": [[0, 0], [1, 0]], "party_positions": {weak_actor.character_id: [0, 0]},
		"objects": [{"id": "spring", "name": "Spring", "kind": "container", "open": true, "position": [1, 0], "contents": [], "food_or_drink": true, "water_gallons": 2.0, "capacity_gallons": 2.0}]
	}
	var placed_res := LocalRoomRules.place(room, weak_actor, skin)
	var loose_obj := LocalRoomRules.get_object(room, "placed:" + skin)
	var loose_no_weight := not loose_obj.has("weight_lb") and CarryingRules.object_load(loose_obj) == {"known_lb": 0.0, "unknown": 1}
	var taken_res := LocalRoomRules.interact(room, "placed:" + skin, "take", weak_actor, skin)
	var after_take_load := CarryingRules.inventory_load(weak_actor)
	var cask := Batch041Checks.add_copy(weak_actor, "fixture:water_cask") # empty = 2 lb known
	var skin_extra := Batch041Checks.add_copy(weak_actor, "fixture:waterskin_full") # 5 lb known
	var skin_extra_2 := Batch041Checks.add_copy(weak_actor, "fixture:waterskin_full") # +5 lb -> 12 lb known
	QuantityRules.consume(weak_actor.inventory, skin_extra_2, 0.5, weak_actor) # 7 lb known (cask 2 + skin_extra 5), skin=3pt, skin_extra_2=3.5pt
	var anvil_loaf := Batch041Checks.add_copy(weak_actor, "fixture:created_loaf")
	QuantityRules.consume(weak_actor.inventory, anvil_loaf, 38.0, weak_actor) # 7 lb left -> 2 + 5 + 7 = 14 lb known (1 lb under 15 lb limit)
	# Pouring 3 pints (0.375 gal * 8 = +3 lb known) from unknown-weight `skin` into `cask` would reach 17 lb > 15 lb!
	var over_self_pour := QuantityRules.transfer(weak_actor.inventory, skin, weak_actor.inventory, cask, 3.0, "clamp")
	check.call(
		bool(placed_res.get("success", false))
		and loose_no_weight
		and bool(taken_res.get("success", false))
		and after_take_load == {"known_lb": 0.0, "unknown": 1}
		and not bool(over_self_pour.get("success", true)),
		"CXM-09 placing/taking a partial Waterskin never invents weight, and self-pouring into a known-weight cask enforces carrying capacity"
	)

	# 4. Lit light sources refuse stowing, burn on the floor across room time and combat drops, and incapacitation blocks controls.
	var bearer := _fresh_actor("cxm09_light_reg")
	var pack := Batch041Checks.add_copy(bearer, "backpack")
	var torch := Batch041Checks.add_copy(bearer, "torch")
	bearer.inventory.consume_instance(torch, bearer)
	var stow_lit := ContainerRules.put(bearer.inventory, pack, torch, "main")
	var chest_room := {
		"id": "cxm09_torch_room", "plane": "material",
		"cells": [[0, 0], [1, 0]], "party_positions": {bearer.character_id: [0, 0]},
		"objects": [{"id": "chest", "name": "Chest", "kind": "container", "open": true, "position": [1, 0], "contents": []}]
	}
	var put_chest_lit := LocalRoomRules.interact(chest_room, "chest", "put", bearer, torch)
	var place_floor_lit := LocalRoomRules.place(chest_room, bearer, torch)
	LightSourceRules.advance_rooms([chest_room], 600)
	var floor_torch: Dictionary = LocalRoomRules.get_object(chest_room, "placed:" + torch).get("contents", [{}])[0]
	var dropped_wrap := CombatObjectRules.make_dropped_item(floor_torch, Vector2i.ZERO, bearer.character_id)
	var ticked_wrap := LightSourceRules.tick_dropped_object(dropped_wrap, 6)
	var kit := Batch041Checks.add_copy(bearer, "fixture:field_kit")
	CombatAction.apply_condition(bearer, "stunned", 2)
	var stunned_use := QuantityRules.consume(bearer.inventory, kit, 1.0, bearer)
	var stunned_light := bearer.inventory.consume_instance(Batch041Checks.add_copy(bearer, "torch"), bearer)
	check.call(
		not bool(stow_lit.get("success", true))
		and not bool(put_chest_lit.get("success", true))
		and bool(place_floor_lit.get("success", false))
		and LightSourceRules.remaining_seconds(floor_torch) == 3000
		and LightSourceRules.remaining_seconds(LightSourceRules.dropped_record(ticked_wrap)) == 2994
		and not bool(stunned_use.get("success", true))
		and not bool(stunned_light.get("success", true)),
		"CXM-09 lit lights refuse container stowing, burn active fuel when dropped on room or combat floors, and refuse incapacitated actors"
	)
	DataLoader.items.erase("fixture:cursed_oil_ampoule")
	DataLoader.items.erase("fixture:oil_vial_oz")
	DataLoader.items.erase("fixture:oil_can_gal")

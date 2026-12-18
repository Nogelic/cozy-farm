extends GutTest

const MAIN_SCENE := preload("res://scenes/main/Main.tscn")

func before_each() -> void:
	SaveManager.reset_all_managers()

func after_each() -> void:
	SaveManager.delete_slot(3)
	SaveManager.reset_all_managers()

func _find_recipe(recipe_id: String) -> Dictionary:
	for r in GameData.recipes:
		if str(r.get("id", "")) == recipe_id:
			return r
	return {}

func test_v140_item_icons_and_recipes_coverage() -> void:
	var new_ids: Array[String] = [
		"artisan_preserves_jar",
		"artisan_cheese_press",
		"sprinkler_lv2",
		"artisan_berry_jam",
		"artisan_pickles",
		"artisan_aged_cheese",
		"artisan_golden_cheese",
		"trophy_ancient_tree"
	]
	for iid in new_ids:
		assert_false(GameData.get_item(iid).is_empty(), "%s must exist in items.json" % iid)
		var icon: AtlasTexture = ItemIconAtlas.get_icon(iid)
		assert_not_null(icon, "%s must resolve in ItemIconAtlas" % iid)
		assert_not_null(icon.atlas, "%s AtlasTexture.atlas must be valid" % iid)
		var bounds := Rect2(Vector2.ZERO, icon.atlas.get_size())
		assert_true(bounds.encloses(icon.region), "%s icon region must fit inside atlas bounds" % iid)
		assert_eq(icon.region.size, Vector2(16, 16), "%s icon region must be 16x16" % iid)

	for rid in ["recipe_preserves_jar", "recipe_cheese_press", "recipe_sprinkler_lv2"]:
		var rec := _find_recipe(rid)
		assert_false(rec.is_empty(), "%s must exist in recipes.json" % rid)
		assert_eq(str(rec.get("type", "")), "craft", "%s must have type=craft" % rid)

func test_artisan_machines_placement_processing_collect_and_persistence() -> void:
	var main := MAIN_SCENE.instantiate() as Node2D
	add_child_autofree(main)
	await get_tree().process_frame

	var ft: Node2D = main.farm_tiles
	var ysort: Node2D = main.get_node_or_null("YSortRoot") as Node2D
	assert_not_null(ysort, "Main must have YSortRoot")
	ft.reset_state(false)

	InventoryManager.add_item("artisan_preserves_jar", 1)
	InventoryManager.add_item("artisan_cheese_press", 1)
	InventoryManager.add_item("crop_strawberry", 1)
	InventoryManager.add_item("crop_parsnip", 1)
	InventoryManager.add_item("prod_milk", 1)
	InventoryManager.add_item("prod_golden_milk", 1)

	var jar_pos := Vector2i(2, 2)
	var press_pos := Vector2i(3, 2)

	# Place both machines
	ft._on_tile_interacted(jar_pos, "artisan_preserves_jar")
	ft._on_tile_interacted(press_pos, "artisan_cheese_press")
	assert_true(ft.machines.has("2,2"), "Preserves Jar must be stored in machines dict")
	assert_true(ft.machines.has("3,2"), "Cheese Press must be stored in machines dict")

	# Anti-stacking: cannot place another machine or till on occupied machine tile
	InventoryManager.add_item("artisan_preserves_jar", 1)
	ft._on_tile_interacted(jar_pos, "artisan_preserves_jar")
	assert_eq(InventoryManager.count_item("artisan_preserves_jar"), 1, "Anti-stacking must prevent placing machine on occupied tile")
	assert_false(ft.is_valid_farm_spawn_tile(jar_pos), "Machine tile must not be valid farm spawn/till tile")

	# YSortRoot parenting & FarmPathfinder solidity
	var jar_node: Node2D = ft._machine_sprites.get("2,2", null) as Node2D
	assert_not_null(jar_node, "Preserves Jar visual node must exist")
	assert_eq(jar_node.get_parent(), ysort, "Machine visual node must be parented under YSortRoot")
	assert_true(main.pathfinder.is_cell_solid(jar_pos), "Preserves Jar cell must be solid in FarmPathfinder")
	assert_true(main.pathfinder.is_cell_solid(press_pos), "Cheese Press cell must be solid in FarmPathfinder")

	# Verify 0 PointLight2D in machine subtree
	var pl_count: int = 0
	for ch in jar_node.get_children():
		if ch is PointLight2D:
			pl_count += 1
	assert_eq(pl_count, 0, "Machine node must have 0 PointLight2D")

	# Insert strawberry -> 6h -> artisan_berry_jam
	ft._on_tile_interacted(jar_pos, "crop_strawberry")
	assert_eq(str(ft.machines["2,2"]["output_item"]), "artisan_berry_jam")
	assert_eq(int(ft.machines["2,2"]["hours_remaining"]), 6)

	# Insert prod_milk -> 4h -> artisan_aged_cheese
	ft._on_tile_interacted(press_pos, "prod_milk")
	assert_eq(str(ft.machines["3,2"]["output_item"]), "artisan_aged_cheese")
	assert_eq(int(ft.machines["3,2"]["hours_remaining"]), 4)

	# Advance 4 hours -> Cheese Press finishes, Preserves Jar still has 2h
	TimeManager.advance_minutes(240)
	assert_eq(int(ft.machines["3,2"]["hours_remaining"]), 0, "Cheese Press must finish after 4 in-game hours")
	assert_eq(int(ft.machines["2,2"]["hours_remaining"]), 2, "Preserves Jar must have 2h remaining after 4h")

	var press_node: Node2D = ft._machine_sprites.get("3,2", null) as Node2D
	var press_bubble: Sprite2D = press_node.get_node_or_null("ReadyBubble") as Sprite2D
	assert_not_null(press_bubble, "Machine must have ReadyBubble Sprite2D")
	assert_true(press_bubble.visible, "ReadyBubble must be visible when Cheese Press finishes")

	# Advance 2 more hours -> Preserves Jar finishes
	TimeManager.advance_minutes(120)
	assert_eq(int(ft.machines["2,2"]["hours_remaining"]), 0, "Preserves Jar must finish after 6 in-game hours")

	# Full-bag guard on collection
	var saved_slots: Array[Dictionary] = InventoryManager.slots.duplicate(true)
	for i in range(InventoryManager.slots.size()):
		if InventoryManager.slots[i].is_empty():
			InventoryManager.slots[i] = { "item_id": "res_stone", "qty": 1, "quality": 0 }
	ft._on_tile_interacted(jar_pos, "")
	assert_eq(str(ft.machines["2,2"]["output_item"]), "artisan_berry_jam", "Full-bag guard must keep output in machine")
	InventoryManager.slots = saved_slots

	# Collect outputs + record_almanac
	ft._on_tile_interacted(jar_pos, "")
	ft._on_tile_interacted(press_pos, "")
	assert_eq(InventoryManager.count_item("artisan_berry_jam"), 1)
	assert_eq(InventoryManager.count_item("artisan_aged_cheese"), 1)
	assert_eq(InventoryManager.get_almanac_count("artisan_berry_jam"), 1)
	assert_eq(InventoryManager.get_almanac_count("artisan_aged_cheese"), 1)

	# Vegetable & golden milk recipes + overnight completion on sleep
	ft._on_tile_interacted(jar_pos, "crop_parsnip")
	ft._on_tile_interacted(press_pos, "prod_golden_milk")
	assert_eq(str(ft.machines["2,2"]["output_item"]), "artisan_pickles")
	assert_eq(str(ft.machines["3,2"]["output_item"]), "artisan_golden_cheese")

	# Save & reload before sleep -> persistence check
	SaveManager.active_slot = 3
	assert_true(SaveManager.save_game(ft.tiles, main.shipping_bin.queued_items, main._get_save_extra(), 3))
	ft.reset_state(false)
	assert_true(ft.machines.is_empty())
	var loaded: Dictionary = SaveManager.load_game(3)
	main._apply_loaded_state(loaded)
	assert_true(ft.machines.has("2,2"), "Preserves Jar must persist across save/load")
	assert_eq(str(ft.machines["2,2"]["output_item"]), "artisan_pickles")
	assert_eq(int(ft.machines["2,2"]["hours_remaining"]), 6)

	# Overnight sleep finishes remaining hours
	TimeManager.advance_day(false)
	assert_eq(int(ft.machines["2,2"]["hours_remaining"]), 0, "Overnight sleep must finish Preserves Jar")
	assert_eq(int(ft.machines["3,2"]["hours_remaining"]), 0, "Overnight sleep must finish Cheese Press")
	ft._on_tile_interacted(jar_pos, "")
	ft._on_tile_interacted(press_pos, "")
	assert_eq(InventoryManager.count_item("artisan_pickles"), 1)
	assert_eq(InventoryManager.count_item("artisan_golden_cheese"), 1)

	# Reclaim empty machines with Pickaxe/Axe
	ft._on_tile_interacted(jar_pos, "tool_pickaxe")
	ft._on_tile_interacted(press_pos, "tool_axe")
	assert_false(ft.machines.has("2,2"), "Empty Preserves Jar must be reclaimable with tool_pickaxe")
	assert_false(ft.machines.has("3,2"), "Empty Cheese Press must be reclaimable with tool_axe")
	assert_eq(InventoryManager.count_item("artisan_preserves_jar"), 2)
	assert_eq(InventoryManager.count_item("artisan_cheese_press"), 1)

	# Backward compatibility with v1.3.0 save missing machines & seen_heart_events
	ft.set_machines_data({})
	main._apply_loaded_state({ "farm_tiles": {}, "decorations": {} })
	assert_true(ft.machines.is_empty())
	await get_tree().process_frame

func test_sprinkler_lv2_5x5_morning_watering_and_anti_stacking() -> void:
	var main := MAIN_SCENE.instantiate() as Node2D
	add_child_autofree(main)
	await get_tree().process_frame

	var ft: Node2D = main.farm_tiles
	ft.reset_state(false)
	InventoryManager.add_item("sprinkler_lv2", 1)

	# Create a 7x7 tilled grid centered at (3, 3) (tiles 0..6, 0..6)
	var center := Vector2i(3, 3)
	for x in range(0, 7):
		for y in range(0, 7):
			if x == center.x and y == center.y:
				continue
			ft.tiles["%d,%d" % [x, y]] = {
				"tilled": true,
				"watered": false,
				"crop_id": "",
				"days_grown": 0,
				"withered": false,
				"ready": false
			}

	ft._on_tile_interacted(center, "sprinkler_lv2")
	assert_true(ft.tiles.get("3,3", {}).get("sprinkler_lv2", false), "Sprinkler Lv2 must be placed on center tile")

	# Anti-stacking: cannot plant seed or place crop on Sprinkler Lv2 tile
	InventoryManager.add_item("seed_parsnip", 1)
	ft._on_tile_interacted(center, "seed_parsnip")
	assert_eq(str(ft.tiles["3,3"].get("crop_id", "")), "", "Cannot stack crop on Sprinkler Lv2")

	# Trigger morning new-day with sunny weather
	TimeManager.weather_tomorrow = "sunny"
	TimeManager.advance_day(false)

	var watered_in_5x5: int = 0
	for dx in range(-2, 3):
		for dy in range(-2, 3):
			if dx == 0 and dy == 0:
				continue
			var tk := "%d,%d" % [center.x + dx, center.y + dy]
			assert_true(ft.tiles[tk].get("watered", false), "Sprinkler Lv2 must water tile %s in 5x5" % tk)
			watered_in_5x5 += 1
	assert_eq(watered_in_5x5, 24, "Sprinkler Lv2 must water all 24 surrounding 5x5 tiles")
	assert_false(ft.tiles["0,0"].get("watered", false), "Tiles outside 5x5 range must stay dry on sunny morning")

	# Reclaim Sprinkler Lv2
	ft._on_tile_interacted(center, "tool_axe")
	assert_false(ft.tiles.has("3,3"), "Reclaimed Sprinkler Lv2 tile must clear")
	assert_eq(InventoryManager.count_item("sprinkler_lv2"), 1)

func test_aria_bima_heart_events_modal_choices_and_idempotency() -> void:
	var main := MAIN_SCENE.instantiate() as Node2D
	add_child_autofree(main)
	await get_tree().process_frame

	# Verify 6 heart events defined in npcs.json
	assert_eq((GameData.get_npc("npc_aria").get("heart_events", []) as Array).size(), 3, "Aria must have 2/5/8 heart events")
	assert_eq((GameData.get_npc("npc_bima").get("heart_events", []) as Array).size(), 3, "Bima must have 2/5/8 heart events")

	# Reach 2 hearts with Aria (500 points)
	FriendshipManager.add_points("npc_aria", 500)
	main.npc_aria.interact()

	assert_true(main.hud.is_modal_open(), "HeartEventPanel must register in HUD.is_modal_open()")
	var he_panel: PanelContainer = main.hud.get("_heart_event_panel") as PanelContainer
	assert_not_null(he_panel)
	assert_true(he_panel.visible, "HeartEventPanel must open on Aria 2-heart talk")
	assert_true(he_panel in main.hud.get_interactive_controls(), "HeartEventPanel must be in HUD.get_interactive_controls()")

	var btn0 := he_panel.find_child("ChoiceButton0", true, false) as Button
	var btn1 := he_panel.find_child("ChoiceButton1", true, false) as Button
	assert_not_null(btn0)
	assert_not_null(btn1)
	assert_gte(btn0.custom_minimum_size.y, 36.0, "Choice buttons must be >= 36px tall")
	assert_gte(btn1.custom_minimum_size.y, 36.0, "Choice buttons must be >= 36px tall")

	# Back button closes modal cleanly without marking seen
	assert_true(main.hud.handle_back_request(), "HUD.handle_back_request() must close HeartEventPanel")
	assert_false(main.hud.is_modal_open())
	assert_false(FriendshipManager.has_seen_heart_event("aria_2"))

	# Re-open and pick choice 0 (+25 points + keepsake seed_moonberry)
	var pts_before: int = FriendshipManager.relations["npc_aria"]["points"]
	main.npc_aria.interact()
	assert_true(he_panel.visible)
	btn0 = he_panel.find_child("ChoiceButton0", true, false) as Button
	btn0.pressed.emit()

	assert_false(main.hud.is_modal_open(), "Modal must close after selecting choice")
	assert_true(FriendshipManager.has_seen_heart_event("aria_2"), "aria_2 must be marked seen")
	assert_eq(FriendshipManager.relations["npc_aria"]["points"], pts_before + 25, "Choice 0 must grant +25 friendship points")
	assert_eq(InventoryManager.count_item("seed_moonberry"), 1, "Aria 2-heart keepsake seed_moonberry must be granted")

	# Talking again at 2 hearts must NOT replay aria_2
	main.npc_aria.interact()
	assert_false(he_panel.visible, "aria_2 must be idempotent and never replay twice")

	# Close dialog UI opened by regular talk
	if main.hud.is_modal_open():
		main.hud.handle_back_request()

	# Test Bima 5-heart & 8-heart events
	FriendshipManager.mark_heart_event_seen("bima_2")
	FriendshipManager.add_points("npc_bima", 2000) # 8 hearts
	main.npc_bima.interact()
	assert_true(he_panel.visible, "Bima 5-heart event must trigger first when unseen")
	var bima_btn1 := he_panel.find_child("ChoiceButton1", true, false) as Button
	var bima_pts_before: int = FriendshipManager.relations["npc_bima"]["points"]
	bima_btn1.pressed.emit()
	assert_true(FriendshipManager.has_seen_heart_event("bima_5"))
	assert_eq(FriendshipManager.relations["npc_bima"]["points"], bima_pts_before + 10, "Choice 1 must grant +10 friendship points")
	assert_eq(InventoryManager.count_item("bar_iron"), 2, "Bima 5-heart keepsake bar_iron x2 must be granted")

	# Save & reload preserves seen_heart_events; reset clears across slots
	SaveManager.active_slot = 3
	assert_true(SaveManager.save_game(main.farm_tiles.tiles, main.shipping_bin.queued_items, main._get_save_extra(), 3))
	FriendshipManager.reset_state()
	assert_true(FriendshipManager.seen_heart_events.is_empty(), "reset_state must clear seen_heart_events")
	SaveManager.load_game(3)
	assert_true(FriendshipManager.has_seen_heart_event("aria_2"), "seen_heart_events must persist across save/load")
	assert_true(FriendshipManager.has_seen_heart_event("bima_5"), "seen_heart_events must persist across save/load")
	await get_tree().process_frame

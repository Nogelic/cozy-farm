extends GutTest

const MAIN_SCENE := preload("res://scenes/main/Main.tscn")
const TITLE_SCENE := preload("res://scenes/ui/TitleScreen.tscn")
const InteractionHandler := preload("res://scenes/main/InteractionHandler.gd")

func before_each() -> void:
	SaveManager.reset_all_managers()

func after_each() -> void:
	SaveManager.reset_all_managers()

func test_colliders_world_bounds_and_zero_point_lights() -> void:
	var main := MAIN_SCENE.instantiate()
	add_child_autofree(main)
	await get_tree().process_frame

	var point_lights: Array = []
	var stack: Array[Node] = [main]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is PointLight2D:
			point_lights.append(n)
		for ch in n.get_children():
			stack.append(ch)
	assert_eq(point_lights.size(), 0, "Main.tscn must contain 0 PointLight2D nodes")

	for path in ["YSortRoot/Bed/BedBody", "YSortRoot/ShippingBin/BinBody", "YSortRoot/ShopCounter/ShopBody", "PondSpot/PondBody", "YSortRoot/CoopSpot/CoopBody", "YSortRoot/FestivalStand/StandBody", "YSortRoot/MineSpot/MineBody", "WorldBounds"]:
		var body: StaticBody2D = main.get_node_or_null(path) as StaticBody2D
		assert_not_null(body, "Missing StaticBody2D collider at %s" % path)

func test_farm_spawn_exclusion_and_hoe_placement_guard() -> void:
	var main := MAIN_SCENE.instantiate()
	add_child_autofree(main)
	await get_tree().process_frame

	var ft = main.farm_tiles
	assert_false(ft.is_valid_farm_spawn_tile(Vector2i.ZERO), "(0,0) must be excluded")
	assert_false(ft.is_valid_farm_spawn_tile(Vector2i(-7, 3)), "Pond basin must be excluded")
	assert_false(ft.is_valid_farm_spawn_tile(Vector2i(7, 3)), "ShopCounter must be excluded")
	assert_false(ft.is_valid_farm_spawn_tile(Vector2i(1, 4)), "FestivalStand must be excluded")
	assert_false(ft.is_valid_farm_spawn_tile(Vector2i(5, 3)), "NPCAria must be excluded")
	assert_false(ft.is_valid_farm_spawn_tile(Vector2i(18, 6)), "NPCBima must be excluded")
	assert_true(ft.is_valid_farm_spawn_tile(Vector2i(6, 5)), "Normal farm tile (6,5) must be valid")

	# Hoe on blocked path/landmark must not till
	InventoryManager.set_active_slot(0)
	var stamina_before: int = InventoryManager.stamina
	ft._on_tile_interacted(Vector2i(7, 3), "tool_hoe")
	assert_false(ft.tiles.has("7,3"), "Blocked landmark tile must not be tilled")
	assert_eq(InventoryManager.stamina, stamina_before, "Blocked hoe must not consume stamina")

func test_daily_orders_npc_ids_and_winter_seasonal_filter() -> void:
	TimeManager.season_index = 3 # winter
	for d in range(1, 10):
		TimeManager.day = d
		InventoryManager.generate_daily_orders(d)
		for o in InventoryManager.daily_orders:
			var nid: String = str(o.get("npc_id", ""))
			var iid: String = str(o.get("item_id", ""))
			assert_true(nid in ["npc_aria", "npc_bima"], "Daily order npc_id must be npc_aria or npc_bima, got %s" % nid)
			assert_ne(iid, "crop_strawberry", "Winter daily orders must never request crop_strawberry")
			assert_ne(iid, "crop_parsnip", "Winter daily orders must never request crop_parsnip")

func test_weekly_quest_turn_in_via_npc_interact() -> void:
	var main := MAIN_SCENE.instantiate()
	add_child_autofree(main)
	await get_tree().process_frame

	TimeManager.season_index = 0 # spring
	var wq: Dictionary = FriendshipManager.get_weekly_quest("npc_aria", "spring")
	var q_item: String = str(wq.get("item_id", "crop_parsnip"))
	var q_qty: int = int(wq.get("qty", 2))
	InventoryManager.slots[5] = { "item_id": q_item, "qty": q_qty, "quality": 0 }
	InventoryManager.set_active_slot(5)
	var gold_before: int = InventoryManager.gold
	main.npc_aria.interact()
	assert_true(bool(FriendshipManager.get_weekly_quest("npc_aria").get("completed", false)), "Weekly quest must complete on NPCBase.interact()")
	assert_eq(InventoryManager.gold, gold_before + int(wq.get("gold", 0)), "Weekly quest reward gold must be credited")

func test_spirit_fox_slime_entities_and_coop_lv2_cap() -> void:
	var main := MAIN_SCENE.instantiate()
	add_child_autofree(main)
	await get_tree().process_frame

	InventoryManager.set_meta("coop_lv2", true)
	var am = main.animal_manager
	assert_eq(am.get_max_chickens(), 6, "coop_lv2 must scale chicken cap to 6")
	assert_eq(am.get_max_cows(), 4, "coop_lv2 must scale cow cap to 4")

	assert_true(am.add_animal("spirit_fox", "Foxy"))
	assert_true(am.add_animal("slime", "Slimy"))
	await get_tree().process_frame

	var types_spawned: Array[String] = []
	for e in am._entities:
		if is_instance_valid(e):
			types_spawned.append(str(e.animal_type))
	assert_has(types_spawned, "spirit_fox", "AnimalManager must spawn AnimalEntity for spirit_fox")
	assert_has(types_spawned, "slime", "AnimalManager must spawn AnimalEntity for slime")

func test_coop_rainy_day_hay_consumption_guard() -> void:
	var main := MAIN_SCENE.instantiate()
	add_child_autofree(main)
	await get_tree().process_frame

	TimeManager.weather_today = "rain"
	var am = main.animal_manager
	if am.animals.is_empty():
		am.add_animal("chicken", "Chicky")
		am.add_animal("cow", "Moomoo")
	am.trough_hay = 0
	for a in am.animals:
		a["fed_today"] = false
		a["petted_today"] = false

	InteractionHandler._handle_coop(main)
	assert_false(bool(am.animals[0].get("fed_today", false)), "Rainy day with 0 trough_hay must NOT mark fed_today=true")

	am.trough_hay = 2
	InteractionHandler._handle_coop(main)
	assert_true(bool(am.animals[0].get("fed_today", false)), "Rainy day with trough_hay > 0 must mark fed_today=true")
	assert_eq(am.trough_hay, 0, "Rainy day coop interaction must deduct 1 hay per unfed animal")

func test_festival_modal_lock_and_exact_slot_deduction() -> void:
	var main := MAIN_SCENE.instantiate()
	add_child_autofree(main)
	await get_tree().process_frame

	InventoryManager.slots[2] = { "item_id": "crop_parsnip", "qty": 1, "quality": 0 }
	InventoryManager.slots[3] = { "item_id": "crop_parsnip", "qty": 1, "quality": 2 }
	var res: Dictionary = InventoryManager.submit_festival_entry("crop_parsnip", 2, 3)
	assert_true(bool(res.get("ok", false)))
	assert_eq(str(InventoryManager.slots[2].get("item_id", "")), "crop_parsnip", "Lower-quality slot 2 must remain untouched")
	assert_true(InventoryManager.slots[3].is_empty(), "Selected high-quality slot 3 must be deducted")

	main.hud.show_festival_modal()
	assert_true(main.hud.is_modal_open(), "HUD.is_modal_open() must return true when _festival_panel is visible")
	assert_has(main.hud.get_interactive_controls(), main.hud._festival_panel, "HUD.get_interactive_controls() must include _festival_panel")
	assert_true(main.hud.handle_back_request(), "HUD.handle_back_request() must close _festival_panel")
	assert_false(main.hud.is_modal_open())

func test_full_bag_milestone_guard_and_almanac_recording() -> void:
	for i in range(InventoryManager.slots.size()):
		InventoryManager.slots[i] = { "item_id": "item_wood", "qty": 99, "quality": 0 }
	FriendshipManager.add_points("npc_aria", 500) # 2 hearts
	var res: Dictionary = FriendshipManager.check_and_grant_milestone("npc_aria")
	assert_true(res.is_empty(), "Full bag must block 2-heart milestone grant")
	assert_false(bool(FriendshipManager.npc_milestones.get("npc_aria_2", false)), "Full bag must NOT lock npc_aria_2 milestone")

	InventoryManager.slots[0] = {}
	var res_ok: Dictionary = FriendshipManager.check_and_grant_milestone("npc_aria")
	assert_false(res_ok.is_empty(), "Milestone must grant once bag has space")
	assert_true(bool(FriendshipManager.npc_milestones.get("npc_aria_2", false)))

	var main := MAIN_SCENE.instantiate()
	add_child_autofree(main)
	await get_tree().process_frame
	InventoryManager.slots[1] = {}
	main.farm_tiles._harvest_tile({ "crop_id": "crop_parsnip", "ready": true }, Vector2i(6, 6), true, false)
	assert_gt(InventoryManager.get_almanac_count("crop_parsnip"), 0, "Crop harvest must record almanac count")

	var fish_logic = main.fishing_logic
	InventoryManager.slots[2] = {}
	fish_logic.target_fish_id = "fish_carp"
	fish_logic._finish(true)
	assert_gt(InventoryManager.get_almanac_count("fish_carp"), 0, "Fishing catch must record almanac count")

func test_npcs_json_and_title_screen_version() -> void:
	var aria_loved: Array = GameData.get_npc("npc_aria").get("gifts", {}).get("loved", [])
	assert_false("food_cake" in aria_loved, "npc_aria loved gifts must not reference non-existent food_cake")
	assert_true("food_moonberry_pie" in aria_loved, "npc_aria loved gifts must include food_moonberry_pie")

	var title := TITLE_SCENE.instantiate()
	add_child_autofree(title)
	await get_tree().process_frame
	var ver: String = str(ProjectSettings.get_setting("application/config/version", ""))
	assert_ne(ver, "", "project.godot must define application/config/version")
	assert_true(ver in title.subtitle_label.text, "TitleScreen subtitle must display dynamic version")

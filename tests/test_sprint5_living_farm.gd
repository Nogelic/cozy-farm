extends GutTest

func before_each() -> void:
	InventoryManager.gold = 1000
	InventoryManager.stamina = 270
	InventoryManager.slots.resize(InventoryManager.MAX_SLOTS)
	for i in range(InventoryManager.slots.size()):
		InventoryManager.slots[i] = {}
	InventoryManager.festival_trophies.clear()
	InventoryManager.festival_entered_season = ""
	FriendshipManager.relations.clear()
	FriendshipManager.npc_gifted_today.clear()
	FriendshipManager.npc_milestones.clear()
	TimeManager.year = 1
	TimeManager.season_index = 0
	TimeManager.day = 1
	TimeManager.minute_of_day = 360
	TimeManager.weather_today = "sunny"

func test_livestock_cap_petting_rainy_trough_and_golden_produce() -> void:
	var holder := Node2D.new()
	add_child(holder)
	var am_script := load("res://scenes/farm/AnimalManager.gd")
	var am = am_script.new()
	holder.add_child(am)
	# Cap: 4 chickens, 2 cows
	for i in range(4):
		assert_true(am.add_animal("chicken", "Chicky %d" % i))
	assert_false(am.add_animal("chicken", "Extra Chicken"))
	for j in range(2):
		assert_true(am.add_animal("cow", "Cow %d" % j))
	assert_false(am.add_animal("cow", "Extra Cow"))

	# Petting costs 0 stamina and only once per day
	var stam_before: int = InventoryManager.stamina
	assert_true(am.pet_animal(0))
	assert_eq(InventoryManager.stamina, stam_before)
	assert_false(am.pet_animal(0))
	assert_eq(int(am.animals[0]["friendship"]), 50)

	# Rainy day without hay in trough -> no egg/milk
	am.animals[0]["fed_today"] = false
	am._on_day_started(1, "spring", 2, "rain")
	assert_eq(InventoryManager.count_item("prod_egg"), 0)

	# Rainy day with 1 hay in trough -> consumes 1 hay, produces egg
	am.trough_hay = 1
	am.animals[0]["friendship"] = 0
	am.golden_chance_override = 0.0
	am._on_day_started(1, "spring", 3, "rain")
	assert_eq(am.trough_hay, 0)
	assert_eq(InventoryManager.count_item("prod_egg"), 1)

	# High hearts (>= 3♥ = 300+) produces Golden Egg & Golden Milk
	am.animals[0]["friendship"] = 350
	am.animals[4]["friendship"] = 350
	am.golden_chance_override = 1.0
	am._on_day_started(1, "spring", 4, "sunny")
	assert_gte(InventoryManager.count_item("prod_golden_egg"), 1)
	assert_gte(InventoryManager.count_item("prod_golden_milk"), 1)
	holder.free()

func test_decorations_place_reclaim_invalid_guards_and_lantern_glow() -> void:
	var ft_script := load("res://scenes/farm/FarmTileManager.gd")
	var ft = ft_script.new()
	add_child(ft)
	ft.tiles.erase("8,8")
	ft.tiles.erase("9,8")
	ft.mark_dirty()
	InventoryManager.add_item("deco_lantern", 2)
	InventoryManager.add_item("deco_stone_path", 1)

	# Invalid tiles: player spawn (0,0), pasture (-7,-3), occupied crop tile
	assert_false(ft.place_decoration(Vector2i(0, 0), "deco_lantern", true))
	assert_false(ft.place_decoration(Vector2i(-7, -3), "deco_lantern", true))
	ft.tiles["10,10"] = { "tilled": true, "watered": false, "crop_id": "crop_parsnip", "days_grown": 0, "withered": false, "ready": false }
	assert_false(ft.place_decoration(Vector2i(10, 10), "deco_lantern", true))

	# Valid placement & zero PointLight2D spawned
	assert_true(ft.place_decoration(Vector2i(8, 8), "deco_lantern", true))
	assert_true(ft.place_decoration(Vector2i(9, 8), "deco_stone_path", true))
	assert_eq(ft.decorations.get("8,8", ""), "deco_lantern")
	var point_lights: int = 0
	for c in ft.get_children():
		if c is PointLight2D:
			point_lights += 1
		for gc in c.get_children():
			if gc is PointLight2D:
				point_lights += 1
	assert_eq(point_lights, 0)

	# Night glow alpha curve
	assert_eq(ft.get_lantern_glow_alpha(720), 0.0)
	assert_gt(ft.get_lantern_glow_alpha(1050), 0.0)
	assert_gt(ft.get_lantern_glow_alpha(1260), ft.get_lantern_glow_alpha(1050))

	# Reclaim returns item without loss
	assert_true(ft.reclaim_decoration(Vector2i(8, 8)))
	assert_false(ft.decorations.has("8,8"))
	assert_eq(InventoryManager.count_item("deco_lantern"), 2)
	ft.free()

func test_npc_gifting_milestones_and_schedule_waypoints() -> void:
	var npc_def: Dictionary = GameData.npcs.get("npc_aria", {})
	assert_false(npc_def.is_empty())

	# Loved (+45) vs Liked (+20) vs Neutral (+10)
	assert_true(FriendshipManager.give_gift("npc_aria", "crop_strawberry", npc_def))
	assert_eq(int(FriendshipManager.relations["npc_aria"]["points"]), 45)
	FriendshipManager.mark_gifted_today("npc_aria")
	assert_true(FriendshipManager.has_gifted_today("npc_aria"))

	# Reset weekly count on new day clears daily gift lock
	FriendshipManager._on_day_started(1, "spring", 2, "sunny")
	assert_false(FriendshipManager.has_gifted_today("npc_aria"))
	assert_true(FriendshipManager.give_gift("npc_aria", "crop_parsnip", npc_def))
	assert_eq(int(FriendshipManager.relations["npc_aria"]["points"]), 65)

	# Milestones at 2♥ (500) and 4♥ (1000) trigger once
	FriendshipManager.relations["npc_aria"]["points"] = 500
	var m2: Dictionary = FriendshipManager.check_and_grant_milestone("npc_aria")
	assert_false(m2.is_empty())
	assert_true(FriendshipManager.check_and_grant_milestone("npc_aria").is_empty())
	var gold_before: int = InventoryManager.gold
	FriendshipManager.relations["npc_aria"]["points"] = 1000
	var m4: Dictionary = FriendshipManager.check_and_grant_milestone("npc_aria")
	assert_false(m4.is_empty())
	assert_eq(InventoryManager.gold, gold_before + 150)
	assert_true(FriendshipManager.check_and_grant_milestone("npc_aria").is_empty())

	# Schedule waypoint transition by hour
	var holder := Node2D.new()
	add_child(holder)
	var npc_scene := load("res://scenes/npc/NPCBase.tscn") as PackedScene
	var npc = npc_scene.instantiate()
	npc.npc_id = "npc_aria"
	holder.add_child(npc)
	npc.apply_schedule_for_minute(660)
	assert_true(npc.has_target)
	assert_eq(npc.target_pos, Vector2(2 * 16.0, 2 * 16.0))
	holder.free()

func test_end_of_season_festival_trigger_submission_and_trophy() -> void:
	TimeManager.day = TimeManager.DAYS_PER_SEASON - 1
	assert_false(TimeManager.is_end_of_season_festival())
	TimeManager.day = TimeManager.DAYS_PER_SEASON
	assert_true(TimeManager.is_end_of_season_festival())
	assert_ne(TimeManager.get_today_festival(), "")

	InventoryManager.add_item("crop_pumpkin", 2, 2)
	var gold_before: int = InventoryManager.gold
	var res: Dictionary = InventoryManager.submit_festival_entry("crop_pumpkin", 2)
	assert_true(bool(res.get("ok", false)))
	assert_eq(str(res.get("rank", "")), "Gold")
	assert_eq(InventoryManager.gold, gold_before + 250)
	assert_true(InventoryManager.festival_trophies.has("spring_1"))

	# Second submission in same season rejected
	var res2: Dictionary = InventoryManager.submit_festival_entry("crop_pumpkin", 0)
	assert_false(bool(res2.get("ok", false)))
	assert_eq(str(res2.get("reason", "")), "already_entered")

func test_sprint5_save_roundtrip_and_v040_legacy_migration() -> void:
	FriendshipManager.npc_gifted_today = { "npc_aria": true }
	FriendshipManager.npc_milestones = { "npc_aria_2": true }
	InventoryManager.festival_trophies = { "spring_1": { "rank": "Gold", "season": "spring", "year": 1, "item_name": "Labu" } }
	InventoryManager.festival_entered_season = "spring_1"
	var extra: Dictionary = {
		"animals": [{ "id": "chicken_1", "type": "chicken", "name": "Chicky", "fed_today": true, "petted_today": true, "friendship": 150 }],
		"trough_hay": 5,
		"decorations": { "8,8": "deco_lantern", "9,8": "deco_stone_path" }
	}
	assert_true(SaveManager.save_game({}, [], extra, 97))

	FriendshipManager.npc_gifted_today.clear()
	FriendshipManager.npc_milestones.clear()
	InventoryManager.festival_trophies.clear()
	InventoryManager.festival_entered_season = ""

	var loaded: Dictionary = SaveManager.load_game(97)
	assert_false(loaded.is_empty())
	assert_eq(int(loaded.get("trough_hay", 0)), 5)
	assert_eq(str(loaded.get("decorations", {}).get("8,8", "")), "deco_lantern")
	assert_true(bool(FriendshipManager.npc_gifted_today.get("npc_aria", false)))
	assert_true(bool(FriendshipManager.npc_milestones.get("npc_aria_2", false)))
	assert_eq(InventoryManager.festival_entered_season, "spring_1")
	assert_true(InventoryManager.festival_trophies.has("spring_1"))

	# Legacy v0.4.0 save payload migration (missing Sprint 5 keys)
	var legacy_path: String = SaveManager.get_save_path(96)
	var f := FileAccess.open(legacy_path, FileAccess.WRITE)
	f.store_string(JSON.stringify({
		"schema_version": 2,
		"clock": { "year": 1, "season": "spring", "day": 5, "minute_of_day": 420 },
		"player": { "gold": 777, "inventory": [] },
		"farm_tiles": {},
		"shipping_bin": []
	}))
	f.close()
	var legacy_loaded: Dictionary = SaveManager.load_game(96)
	assert_false(legacy_loaded.is_empty())
	assert_eq(InventoryManager.gold, 777)
	assert_true(InventoryManager.festival_trophies.is_empty())
	assert_eq(InventoryManager.festival_entered_season, "")
	assert_true(FriendshipManager.npc_gifted_today.is_empty())
	assert_true(FriendshipManager.npc_milestones.is_empty())

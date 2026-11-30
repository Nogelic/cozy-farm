extends GutTest

func test_inventory_bag_lv2_remove_beyond_24() -> void:
	InventoryManager.slots.resize(36)
	for i in range(36):
		InventoryManager.slots[i] = {}
	InventoryManager.slots[25] = { "item_id": "crop_parsnip", "qty": 3, "quality": 0 }
	var ok: bool = InventoryManager.remove_item_at(25, 2)
	assert_true(ok)
	assert_eq(InventoryManager.slots[25].get("qty", 0), 1)

func test_shipping_bin_groups_identical_items() -> void:
	var bin_script := load("res://scenes/objects/ShippingBin.gd")
	var bin = bin_script.new()
	bin.queued_items.append({ "item_id": "crop_parsnip", "qty": 2, "quality": 0 })
	bin.queued_items.append({ "item_id": "crop_parsnip", "qty": 3, "quality": 0 })
	var recap: Dictionary = bin.process_overnight_sales_detailed()
	assert_eq(recap["items"].size(), 1)
	assert_eq(recap["items"][0]["qty"], 5)
	bin.free()

func test_friendship_weekly_gift_limit() -> void:
	var npc_def := { "birthday": { "season": "winter", "day": 28 }, "gifts": { "loved": ["crop_parsnip"] } }
	assert_true(FriendshipManager.give_gift("npc_test", "crop_parsnip", npc_def))
	assert_true(FriendshipManager.give_gift("npc_test", "crop_parsnip", npc_def))
	assert_false(FriendshipManager.give_gift("npc_test", "crop_parsnip", npc_def))

func test_farm_sprinkler_waters_3x3() -> void:
	var ft_script := load("res://scenes/farm/FarmTileManager.gd")
	var ft = ft_script.new()
	ft.tiles["5,5"] = { "tilled": true, "watered": false, "crop_id": "", "days_grown": 0, "withered": false, "ready": false, "sprinkler": true }
	ft.tiles["6,6"] = { "tilled": true, "watered": false, "crop_id": "", "days_grown": 0, "withered": false, "ready": false }
	ft._on_day_started(1, "spring", 2, "sunny")
	assert_true(ft.tiles["6,6"]["watered"])
	ft.free()

func test_mine_generator_layout_and_save_slots() -> void:
	var mine_script := load("res://scenes/mine/MineGenerator.gd")
	var mine = mine_script.new()
	var layout: Dictionary = mine.generate_floor(10)
	assert_true(layout.size() >= 12)
	var res: Dictionary = mine.mine_from_layout(layout, 10)
	assert_true(res.has("item_id") and res.has("found_ladder"))
	mine.free()
	assert_eq(SaveManager.get_save_path(2), "user://saves/slot_2.json")

func test_batch4_items_and_buff_expiration() -> void:
	assert_true(not GameData.get_item("tool_rod").is_empty(), "tool_rod must exist in items.json")
	assert_eq(int(GameData.get_item("prod_mana_dew").get("mana_restore", 0)), 40)
	assert_true(not GameData.get_item("fish_legend_spring").is_empty())
	InventoryManager.set_meta("active_buff", {"type": "speed", "label": "+Speed"})
	EventBus.day_started.emit(2, "spring", 1, "sunny")
	assert_true(not InventoryManager.has_meta("active_buff"), "active_buff should expire on day_started")

func test_weekly_npc_quest() -> void:
	FriendshipManager.weekly_quests.clear()
	InventoryManager.slots.resize(24)
	for i in range(24):
		InventoryManager.slots[i] = {}
	InventoryManager.set_active_slot(0)
	var q: Dictionary = FriendshipManager.get_weekly_quest("npc_aria", "spring")
	assert_eq(q.get("item_id", ""), "crop_parsnip")
	assert_eq(bool(q.get("completed", true)), false)
	InventoryManager.add_item("crop_parsnip", 2)
	for i in range(InventoryManager.slots.size()):
		if InventoryManager.slots[i].get("item_id", "") == "crop_parsnip" and int(InventoryManager.slots[i].get("qty", 0)) >= 2:
			InventoryManager.set_active_slot(i)
			break
	var gold_before: int = InventoryManager.gold
	assert_true(FriendshipManager.try_complete_weekly_quest("npc_aria"))
	assert_true(InventoryManager.gold > gold_before)
	EventBus.day_started.emit(1, "spring", 7, "sunny")
	assert_true(FriendshipManager.weekly_quests.is_empty())

class DummyMain extends Node2D:
	var player: Node2D = null
	var bed: Node2D = null
	var npc_aria: Node2D = null
	var npc_bima: Node2D = null
	var shop_counter: Node2D = null
	var pond_spot: Node2D = null
	var coop_spot: Node2D = null
	var mine_spot: Node2D = null
	var shipping_bin: Node2D = null
	var fishing_logic: Node = null
	var mine_generator: Node = null
	var current_mine_floor: int = 1
	var max_mine_floor: int = 1
	var _cached_mine_floor: int = -1
	var _cached_floor_layout: Dictionary = {}

class DummyGridPlayer extends Node2D:
	var grid_pos: Vector2i = Vector2i(5, 5)
	func get_target_grid_pos() -> Vector2i:
		return grid_pos

func test_interaction_handler_context_labels() -> void:
	var handler := load("res://scenes/main/InteractionHandler.gd")
	var dummy_main := DummyMain.new()
	var p := Node2D.new()
	p.position = Vector2.ZERO
	dummy_main.player = p
	dummy_main.add_child(p)
	assert_eq(handler.get_context_action_label(dummy_main), "Pakai")
	var bed := Node2D.new()
	bed.position = Vector2(10, 0)
	dummy_main.bed = bed
	dummy_main.add_child(bed)
	assert_eq(handler.get_context_action_label(dummy_main), "Tidur")
	dummy_main.free()

func test_inventory_full_bag_returns_false() -> void:
	InventoryManager.slots.resize(24)
	for i in range(24):
		InventoryManager.slots[i] = { "item_id": "crop_parsnip", "qty": 99, "quality": 0 }
	assert_false(InventoryManager.add_item("ore_copper", 1), "Adding new item to full bag must return false")

func test_save_manager_roundtrip_slot_99() -> void:
	InventoryManager.gold = 777
	InventoryManager.set_meta("hoe_lv3", true)
	InventoryManager.set_meta("watering_lv3", true)
	InventoryManager.set_meta("pickaxe_lv3", true)
	InventoryManager.set_meta("rod_lv3", true)
	InventoryManager.set_meta("catalog_claimed_25", true)
	assert_true(SaveManager.save_game({}, [], {}, 99))
	InventoryManager.gold = 0
	InventoryManager.set_meta("hoe_lv3", false)
	InventoryManager.set_meta("catalog_claimed_25", false)
	var loaded: Dictionary = SaveManager.load_game(99)
	assert_false(loaded.is_empty())
	assert_eq(InventoryManager.gold, 777)
	assert_true(InventoryManager.get_meta("hoe_lv3", false))
	assert_true(InventoryManager.get_meta("watering_lv3", false))
	assert_true(InventoryManager.get_meta("pickaxe_lv3", false))
	assert_true(InventoryManager.get_meta("rod_lv3", false))
	assert_true(InventoryManager.get_meta("catalog_claimed_25", false))

func test_new_elixir_and_pie_items() -> void:
	assert_false(GameData.get_item("food_mana_elixir").is_empty())
	assert_false(GameData.get_item("food_moonberry_pie").is_empty())
	assert_false(GameData.get_item("food_slime_candy").is_empty())
	assert_eq(int(GameData.get_item("food_mana_elixir").get("mana_restore", 0)), 80)

func test_festival_flags_save_roundtrip_and_slime_bonus() -> void:
	InventoryManager.set_meta("fest_gift_1_spring_13", true)
	InventoryManager.set_meta("fest_contest_1_spring_13", true)
	assert_true(SaveManager.save_game({}, [], {}, 98))
	InventoryManager.set_meta("fest_gift_1_spring_13", false)
	InventoryManager.set_meta("fest_contest_1_spring_13", false)
	assert_false(SaveManager.load_game(98).is_empty())
	assert_true(InventoryManager.get_meta("fest_gift_1_spring_13", false))
	assert_true(InventoryManager.get_meta("fest_contest_1_spring_13", false))

	var am_script := load("res://scenes/farm/AnimalManager.gd")
	var am = am_script.new()
	am.add_animal("slime", "Slimey")
	am.animals[0]["friendship"] = 200
	am.animals[0]["fed_today"] = true
	InventoryManager.stamina = 100
	am._on_day_started(1, "spring", 2, "sunny")
	assert_eq(InventoryManager.stamina, 110)
	am.free()

func test_inventory_count_remove_and_craft_full_bag_safety() -> void:
	InventoryManager.slots.resize(24)
	for i in range(24):
		InventoryManager.slots[i] = {}
	InventoryManager.slots[0] = { "item_id": "bar_copper", "qty": 1, "quality": 2 }
	InventoryManager.slots[1] = { "item_id": "bar_copper", "qty": 2, "quality": 0 }
	assert_eq(InventoryManager.count_item("bar_copper"), 3)
	assert_true(InventoryManager.remove_item("bar_copper", 2))
	# Lowest quality (0) must be consumed first, preserving starred item in slot 0
	assert_eq(InventoryManager.count_item("bar_copper"), 1)
	assert_eq(int(InventoryManager.slots[0].get("quality", 0)), 2)

	# Full bag craft rollback safety: ingredients must NOT vanish when output cannot fit
	for i in range(24):
		InventoryManager.slots[i] = { "item_id": "crop_parsnip", "qty": 99, "quality": 0 }
	InventoryManager.slots[0] = { "item_id": "res_wood", "qty": 10, "quality": 0 }
	var crafter = load("res://scenes/ui/CraftingSystem.gd").new()
	var fake_recipe := {
		"output_item_id": "craft_scarecrow",
		"output_qty": 1,
		"ingredients": [{ "item_id": "res_wood", "qty": 5 }]
	}
	assert_false(crafter.craft(fake_recipe))
	assert_eq(InventoryManager.count_item("res_wood"), 10, "Wood must not be lost if bag is full")
	crafter.free()

func test_hoe_and_water_no_stamina_drain_on_duplicate_click() -> void:
	InventoryManager.set_meta("hoe_lv2", false)
	InventoryManager.set_meta("hoe_lv3", false)
	InventoryManager.set_meta("watering_lv2", false)
	InventoryManager.set_meta("watering_lv3", false)
	InventoryManager.stamina = 100
	var ft = load("res://scenes/farm/FarmTileManager.gd").new()
	ft.tiles.clear()
	ft._on_tile_interacted(Vector2i(3, 3), "tool_hoe")
	assert_eq(InventoryManager.stamina, 98)
	# Duplicate hoe on already-tilled tile should NOT drain stamina
	ft._on_tile_interacted(Vector2i(3, 3), "tool_hoe")
	assert_eq(InventoryManager.stamina, 98)

	ft._on_tile_interacted(Vector2i(3, 3), "tool_watering_can")
	assert_eq(InventoryManager.stamina, 96)
	# Duplicate watering on already-watered tile should NOT drain stamina
	ft._on_tile_interacted(Vector2i(3, 3), "tool_watering_can")
	assert_eq(InventoryManager.stamina, 96)
	ft.free()

func test_harvest_all_ready_and_tile_status_tooltip() -> void:
	InventoryManager.slots.resize(24)
	for i in range(24):
		InventoryManager.slots[i] = {}
	var ft = load("res://scenes/farm/FarmTileManager.gd").new()
	ft.tiles.clear()
	ft.tiles["2,2"] = { "tilled": true, "watered": true, "crop_id": "crop_parsnip", "days_grown": 4, "withered": false, "ready": true }
	ft.tiles["3,2"] = { "tilled": true, "watered": false, "crop_id": "crop_strawberry", "days_grown": 5, "withered": false, "ready": true }
	ft.tiles["4,2"] = { "tilled": true, "watered": false, "crop_id": "crop_parsnip", "days_grown": 2, "withered": false, "ready": false }
	assert_eq(ft.count_ready_crops(), 2)
	assert_true(ft.get_tile_status_text(Vector2i(4, 2)).find("2/4") != -1)

	var res: Dictionary = ft.harvest_all_ready()
	assert_eq(int(res.get("plots", 0)), 2)
	assert_true(int(res.get("items", 0)) >= 2)
	assert_eq(ft.count_ready_crops(), 0)
	# Strawberry has regrow_days=3 (total_days=5 -> resets to 2 days_grown)
	assert_eq(str(ft.tiles["3,2"].get("crop_id", "")), "crop_strawberry")
	assert_eq(int(ft.tiles["3,2"].get("days_grown", 0)), 2)
	assert_false(bool(ft.tiles["3,2"].get("ready", true)))
	assert_eq(str(ft.tiles["2,2"].get("crop_id", "")), "")
	ft.free()

func test_full_bag_mine_and_pond_preserve_stamina_and_rocks() -> void:
	var handler := load("res://scenes/main/InteractionHandler.gd")
	TimeManager.is_paused = false
	InventoryManager.set_meta("pickaxe_lv2", true)
	InventoryManager.set_meta("pickaxe_lv3", false)
	InventoryManager.set_meta("rod_lv2", false)
	InventoryManager.set_meta("rod_lv3", false)
	InventoryManager.slots.resize(24)
	for i in range(24):
		InventoryManager.slots[i] = { "item_id": "crop_parsnip", "qty": 99, "quality": 0 }
	InventoryManager.active_slot = 0
	InventoryManager.stamina = 100

	var dummy_main := DummyMain.new()
	var p := Node2D.new()
	p.position = Vector2.ZERO
	dummy_main.player = p
	dummy_main.add_child(p)

	var mine_spot := Node2D.new()
	mine_spot.position = Vector2(8, 0)
	dummy_main.mine_spot = mine_spot
	dummy_main.add_child(mine_spot)

	var mine_gen = load("res://scenes/mine/MineGenerator.gd").new()
	dummy_main.mine_generator = mine_gen
	dummy_main.add_child(mine_gen)
	dummy_main.current_mine_floor = 1
	dummy_main._cached_mine_floor = 1
	dummy_main._cached_floor_layout = {
		"3,3": { "type": "copper", "hp": 2 },
		"4,4": { "type": "rock", "hp": 1 }
	}

	var toasts: Array[String] = []
	var on_toast := func(msg: String): toasts.append(msg)
	EventBus.toast_requested.connect(on_toast)

	handler.handle_action_pressed(dummy_main)
	assert_eq(InventoryManager.stamina, 100, "Full bag mining must not drain stamina")
	assert_eq(dummy_main._cached_floor_layout.size(), 2, "Full bag mining must not remove rock node")
	assert_true(toasts.size() >= 1)

	# Stack overflow check: 998/999 copper cannot fit qty=2 from pickaxe_lv2
	InventoryManager.slots[0] = { "item_id": "ore_copper", "qty": 998, "quality": 0 }
	dummy_main._cached_floor_layout = { "3,3": { "type": "copper", "hp": 2 } }
	handler.handle_action_pressed(dummy_main)
	assert_eq(InventoryManager.stamina, 100, "Overflowing stack mining must not drain stamina")
	assert_eq(dummy_main._cached_floor_layout.size(), 1, "Overflowing stack mining must not remove rock node")

	# Pond full-bag check
	InventoryManager.slots[0] = { "item_id": "crop_parsnip", "qty": 99, "quality": 0 }
	dummy_main.mine_spot = null
	var pond_spot := Node2D.new()
	pond_spot.position = Vector2(8, 0)
	dummy_main.pond_spot = pond_spot
	dummy_main.add_child(pond_spot)

	var fishing_logic = load("res://scenes/minigames/FishingMinigame.gd").new()
	dummy_main.fishing_logic = fishing_logic
	dummy_main.add_child(fishing_logic)

	toasts.clear()
	handler.handle_action_pressed(dummy_main)
	assert_eq(InventoryManager.stamina, 100, "Full bag fishing must not drain stamina")
	assert_false(fishing_logic.is_active, "Full bag fishing must not start minigame")
	assert_true(toasts.size() >= 1)

	EventBus.toast_requested.disconnect(on_toast)
	TimeManager.is_paused = false
	dummy_main.free()

func test_magic_chants_empty_area_preserves_mana() -> void:
	TimeManager.is_paused = false
	InventoryManager.mana = 80
	var root := Node2D.new()
	add_child(root)

	var player := DummyGridPlayer.new()
	player.name = "Player"
	player.grid_pos = Vector2i(5, 5)
	root.add_child(player)

	var ft = load("res://scenes/farm/FarmTileManager.gd").new()
	ft.name = "FarmTileManager"
	root.add_child(ft)
	ft.tiles.clear()

	var chants = load("res://scenes/ui/MagicChants.gd").new()
	root.add_child(chants)

	# Untilled empty area -> 0 valid tiles -> mana stays 80
	chants.cast_rain_chant()
	assert_eq(InventoryManager.mana, 80, "Rain chant on empty area must not drain mana")
	chants.cast_bloom_song()
	assert_eq(InventoryManager.mana, 80, "Bloom song on empty area must not drain mana")

	# Already-watered tilled tile and already-ready crop -> 0 valid tiles -> mana stays 80
	ft.tiles["5,5"] = { "tilled": true, "watered": true, "crop_id": "crop_parsnip", "days_grown": 4, "withered": false, "ready": true }
	chants.cast_rain_chant()
	assert_eq(InventoryManager.mana, 80, "Rain chant on already watered tile must not drain mana")
	chants.cast_bloom_song()
	assert_eq(InventoryManager.mana, 80, "Bloom song on already ready crop must not drain mana")

	# Valid dry tilled growing crop -> consumes 20 + 30 mana and applies effects
	ft.tiles["5,5"] = { "tilled": true, "watered": false, "crop_id": "crop_parsnip", "days_grown": 1, "withered": false, "ready": false }
	chants.cast_rain_chant()
	assert_eq(InventoryManager.mana, 60)
	assert_true(bool(ft.tiles["5,5"]["watered"]))
	chants.cast_bloom_song()
	assert_eq(InventoryManager.mana, 30)
	assert_eq(int(ft.tiles["5,5"]["days_grown"]), 2)

	root.free()

func test_touch_controls_single_fire_and_pause_resets_hold() -> void:
	TimeManager.is_paused = false
	var tc_scene := load("res://scenes/ui/TouchControls.tscn") as PackedScene
	var tc = tc_scene.instantiate()
	add_child(tc)

	var tracker := { "count": 0 }
	var on_act := func(): tracker["count"] = int(tracker["count"]) + 1
	EventBus.action_button_pressed.connect(on_act)

	# Tap down -> fires once immediately; releasing (pressed + button_up) must not double-fire
	tc.action_btn.button_down.emit()
	assert_eq(int(tracker["count"]), 1, "button_down must trigger action exactly once")
	assert_true(tc._action_held)
	tc._process(0.20)
	tc.action_btn.pressed.emit()
	tc.action_btn.button_up.emit()
	assert_eq(int(tracker["count"]), 1, "Releasing/pressed must not double-fire action")
	assert_false(tc._action_held)

	# Hold -> repeats after 0.28s, then pausing resets _action_held even without button_up
	tc.action_btn.button_down.emit()
	assert_eq(int(tracker["count"]), 2)
	tc._process(0.30)
	assert_eq(int(tracker["count"]), 3, "Holding >=0.28s must hold-repeat")
	TimeManager.is_paused = true
	tc._process(0.016)
	assert_false(tc._action_held, "Pausing must force _action_held = false")
	assert_eq(tc._action_repeat_timer, 0.0)
	TimeManager.is_paused = false
	tc._process(0.50)
	assert_eq(int(tracker["count"]), 3, "Must not repeat after unpausing when button_up was swallowed")

	EventBus.action_button_pressed.disconnect(on_act)
	TimeManager.is_paused = false
	tc.free()

func test_save_roundtrip_daily_meta_weekly_quests_slot_isolation_and_player_pos() -> void:
	var slot1_had_save: bool = FileAccess.file_exists(SaveManager.get_save_path(1))
	var slot2_had_save: bool = FileAccess.file_exists(SaveManager.get_save_path(2))

	var root: Node2D = Node2D.new()
	add_child(root)
	var main_inst = load("res://scenes/main/Main.gd").new()
	var p: CharacterBody2D = CharacterBody2D.new()
	root.add_child(p)
	main_inst.player = p
	var ft = load("res://scenes/farm/FarmTileManager.gd").new()
	root.add_child(ft)
	main_inst.farm_tiles = ft
	var sb: Node2D = Node2D.new()
	sb.set_script(load("res://scenes/objects/ShippingBin.gd"))
	root.add_child(sb)
	main_inst.shipping_bin = sb

	# Slot 1: active_buff, daily_action_done=true, fest_talk_*, completed weekly quest, player_pos (184.5, -36.25)
	InventoryManager.set_meta("active_buff", { "type": "speed", "label": "+Speed" })
	InventoryManager.set_meta("daily_action_done", true)
	InventoryManager.set_meta("fest_talk_npc_aria_1_spring_13", true)
	if InventoryManager.has_meta("fest_talk_npc_bima_1_summer_11"):
		InventoryManager.remove_meta("fest_talk_npc_bima_1_summer_11")
	FriendshipManager.weekly_quests = {
		"npc_aria": { "item_id": "crop_parsnip", "qty": 2, "gold": 120, "points": 100, "completed": true }
	}
	p.global_position = Vector2(184.5, -36.25)
	assert_true(SaveManager.save_game(ft.tiles, sb.queued_items, main_inst._get_save_extra(), 1))

	# Slot 2: no buff, daily_action_done=false, different fest_talk_*, uncompleted bima quest, player_pos (-48.0, 92.0)
	InventoryManager.remove_meta("active_buff")
	InventoryManager.set_meta("daily_action_done", false)
	InventoryManager.remove_meta("fest_talk_npc_aria_1_spring_13")
	InventoryManager.set_meta("fest_talk_npc_bima_1_summer_11", true)
	FriendshipManager.weekly_quests = {
		"npc_bima": { "item_id": "fish_tuna", "qty": 1, "gold": 160, "points": 120, "completed": false }
	}
	p.global_position = Vector2(-48.0, 92.0)
	assert_true(SaveManager.save_game(ft.tiles, sb.queued_items, main_inst._get_save_extra(), 2))

	# Mutate runtime state before reloading Slot 1
	FriendshipManager.weekly_quests["npc_bima"]["completed"] = true
	p.global_position = Vector2.ZERO
	main_inst._last_tile_rev = 42

	var loaded_1: Dictionary = SaveManager.load_game(1)
	assert_false(loaded_1.is_empty())
	main_inst._apply_loaded_state(loaded_1)
	assert_eq(main_inst._last_tile_rev, -1, "_apply_loaded_state must reset _last_tile_rev to -1")
	assert_true(InventoryManager.has_meta("active_buff"), "Slot 1 active_buff must be restored")
	var buff_1: Dictionary = InventoryManager.get_meta("active_buff", {})
	assert_eq(str(buff_1.get("type", "")), "speed")
	assert_true(bool(InventoryManager.get_meta("daily_action_done", false)))
	assert_true(bool(InventoryManager.get_meta("fest_talk_npc_aria_1_spring_13", false)))
	assert_false(bool(InventoryManager.get_meta("fest_talk_npc_bima_1_summer_11", false)), "Slot 2 fest_talk must not leak into Slot 1")
	assert_true(FriendshipManager.weekly_quests.has("npc_aria"))
	assert_false(FriendshipManager.weekly_quests.has("npc_bima"), "Slot 2 weekly_quests must not leak into Slot 1")
	assert_true(bool(FriendshipManager.weekly_quests["npc_aria"].get("completed", false)))
	assert_almost_eq(p.global_position.x, 184.5, 0.01)
	assert_almost_eq(p.global_position.y, -36.25, 0.01)

	# Mutate Slot 1 dictionary in memory, then load Slot 2 -> isolated & uncorrupted
	FriendshipManager.weekly_quests["npc_aria"]["completed"] = false
	var loaded_2: Dictionary = SaveManager.load_game(2)
	assert_false(loaded_2.is_empty())
	main_inst._apply_loaded_state(loaded_2)
	assert_false(InventoryManager.has_meta("active_buff"), "Slot 1 active_buff must clear when loading Slot 2")
	assert_false(bool(InventoryManager.get_meta("daily_action_done", false)))
	assert_false(bool(InventoryManager.get_meta("fest_talk_npc_aria_1_spring_13", false)))
	assert_true(bool(InventoryManager.get_meta("fest_talk_npc_bima_1_summer_11", false)))
	assert_false(FriendshipManager.weekly_quests.has("npc_aria"))
	assert_true(FriendshipManager.weekly_quests.has("npc_bima"))
	assert_false(bool(FriendshipManager.weekly_quests["npc_bima"].get("completed", true)), "Deep copy must isolate saved weekly_quests")
	assert_almost_eq(p.global_position.x, -48.0, 0.01)
	assert_almost_eq(p.global_position.y, 92.0, 0.01)

	# Legacy save fallback without player_pos or weekly_quests
	p.global_position = Vector2(77.0, 88.0)
	main_inst._apply_loaded_state({ "farm_tiles": {} })
	assert_almost_eq(p.global_position.x, 77.0, 0.01, "Missing player_pos must safely keep current position")
	assert_true(FriendshipManager.weekly_quests.is_empty(), "Missing weekly_quests must cleanly reset to empty")

	if not slot1_had_save:
		DirAccess.remove_absolute(SaveManager.get_save_path(1))
		DirAccess.remove_absolute(SaveManager.get_bak_path(1))
	if not slot2_had_save:
		DirAccess.remove_absolute(SaveManager.get_save_path(2))
		DirAccess.remove_absolute(SaveManager.get_bak_path(2))
	main_inst.free()
	root.free()

func test_modal_pause_sync_shop_and_fishing_with_hud_panels() -> void:
	var prev_day: int = TimeManager.day
	TimeManager.day = 2
	TimeManager.is_paused = false

	var root: Node2D = Node2D.new()
	add_child(root)

	var hud_scene: PackedScene = load("res://scenes/ui/HUD.tscn") as PackedScene
	var hud = hud_scene.instantiate()
	hud.name = "HUD"
	root.add_child(hud)

	var shop_scene: PackedScene = load("res://scenes/ui/ShopUI.tscn") as PackedScene
	var shop_ui = shop_scene.instantiate()
	shop_ui.name = "ShopUI"
	root.add_child(shop_ui)

	var fish_logic = load("res://scenes/minigames/FishingMinigame.gd").new()
	fish_logic.name = "FishingMinigame"
	root.add_child(fish_logic)

	# 1) Opening ShopUI closes existing HUD panel and pauses; closing ShopUI with no HUD panel unpauses
	hud._toggle_bag()
	assert_true(hud._bag_panel.visible)
	assert_true(TimeManager.is_paused)
	shop_ui._on_shop_requested("general")
	assert_false(hud._bag_panel.visible, "ShopUI open must close HUD panels")
	assert_true(shop_ui.panel.visible)
	assert_true(TimeManager.is_paused)
	shop_ui.close_shop()
	assert_false(shop_ui.panel.visible)
	assert_false(TimeManager.is_paused, "Closing ShopUI with all HUD panels closed must unpause")

	# 2) Closing ShopUI while HUD panel is still open keeps game paused (and vice versa)
	shop_ui._on_shop_requested("general")
	hud._toggle_bag()
	assert_true(hud._bag_panel.visible)
	assert_true(TimeManager.is_paused)
	hud._toggle_bag()
	assert_false(hud._bag_panel.visible)
	assert_true(TimeManager.is_paused, "Closing HUD panel while ShopUI is still open must stay paused")
	hud._toggle_bag()
	shop_ui.close_shop()
	assert_true(hud._bag_panel.visible)
	assert_true(TimeManager.is_paused, "Closing ShopUI while HUD panel is open must stay paused")
	hud._toggle_bag()
	assert_false(TimeManager.is_paused)

	# 3) FishingMinigame._finish() keeps pause when HUD panel open, unpauses when HUD panels closed
	fish_logic.start_minigame("fish_carp")
	assert_true(fish_logic.is_active)
	assert_true(TimeManager.is_paused)
	hud._toggle_craft()
	assert_true(hud._craft_panel.visible)
	hud._toggle_craft()
	assert_true(TimeManager.is_paused, "Closing HUD panel while FishingMinigame active must stay paused")
	hud._toggle_craft()
	fish_logic._finish(false)
	assert_false(fish_logic.is_active)
	assert_true(hud._craft_panel.visible)
	assert_true(TimeManager.is_paused, "Finishing FishingMinigame while HUD panel is open must stay paused")
	hud._toggle_craft()
	assert_false(TimeManager.is_paused)

	fish_logic.start_minigame("fish_carp")
	assert_true(TimeManager.is_paused)
	fish_logic._finish(false)
	assert_false(TimeManager.is_paused, "Finishing FishingMinigame with no HUD panels open must unpause")

	# 4) Fallback without HUD in tree
	root.remove_child(hud)
	hud.free()
	shop_ui._on_shop_requested("general")
	assert_true(TimeManager.is_paused)
	shop_ui.close_shop()
	assert_false(TimeManager.is_paused)
	fish_logic.start_minigame("fish_carp")
	assert_true(TimeManager.is_paused)
	fish_logic._finish(false)
	assert_false(TimeManager.is_paused)

	TimeManager.day = prev_day
	TimeManager.is_paused = false
	await get_tree().process_frame
	root.free()

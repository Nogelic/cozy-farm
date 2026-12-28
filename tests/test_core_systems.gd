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

class MockDrawCanvas extends RefCounted:
	var anchor: Node2D = null
	var drawn_rects: Array[Rect2] = []
	func get_viewport() -> Viewport:
		return anchor.get_viewport() if anchor != null else null
	func get_global_transform() -> Transform2D:
		return anchor.get_global_transform() if anchor != null else Transform2D.IDENTITY
	func draw_rect(rect: Rect2, _color: Color, _filled: bool = true, _width: float = -1.0, _antialiased: bool = false) -> void:
		drawn_rects.append(rect)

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

	# Withered crops cannot benefit from watering -> no mana cost and no state change
	ft.tiles["5,5"] = { "tilled": true, "watered": false, "crop_id": "crop_parsnip", "days_grown": 1, "withered": true, "ready": false }
	chants.cast_rain_chant()
	assert_eq(InventoryManager.mana, 80, "Rain chant on withered crop must not drain mana")
	assert_false(bool(ft.tiles["5,5"]["watered"]), "Rain chant must not water withered crop")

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

func test_npc_single_name_label_craft_gift_guard_and_rain_schedule() -> void:
	var prev_weather: String = TimeManager.weather_today
	var prev_day: int = TimeManager.day
	TimeManager.day = 2
	TimeManager.weather_today = "sunny"

	var npc_scene: PackedScene = load("res://scenes/npc/NPCBase.tscn") as PackedScene
	var npc: CharacterBody2D = npc_scene.instantiate() as CharacterBody2D
	npc.set("npc_id", "npc_bima")
	add_child(npc)

	var label_count: int = 0
	for ch in npc.get_children():
		if ch is Label:
			label_count += 1
	assert_eq(label_count, 1, "NPCBase must have exactly 1 NameLabel without duplicate Label")
	var name_lbl: Label = npc.get_node_or_null("NameLabel") as Label
	assert_not_null(name_lbl)
	assert_eq(name_lbl.text, "Bima (Dwarf)")

	# Holding craft_sprinkler must NOT gift/consume it on interact()
	InventoryManager.slots.resize(24)
	for i in range(24):
		InventoryManager.slots[i] = {}
	InventoryManager.slots[0] = { "item_id": "craft_sprinkler", "qty": 2, "quality": 0 }
	InventoryManager.set_active_slot(0)
	FriendshipManager.relations.erase("npc_bima")

	npc.call("interact")
	assert_eq(InventoryManager.count_item("craft_sprinkler"), 2, "craft_sprinkler must not be consumed when talking to NPC")

	# Rain/storm schedule check (fixes legacy 'rainy' weather mismatch)
	var custom_def: Dictionary = (npc.get("npc_def") as Dictionary).duplicate(true)
	custom_def["schedules"] = {
		"default": [{ "minute": 420, "x": 2, "y": 3 }],
		"rainy": [{ "minute": 420, "x": 10, "y": 5 }]
	}
	npc.set("npc_def", custom_def)
	TimeManager.weather_today = "rain"
	npc.call("_on_minute_changed", 1, "spring", 2, 420)
	assert_true(bool(npc.get("has_target")))
	assert_eq(npc.get("target_pos"), Vector2(160, 80), "Weather 'rain' must match rainy/rain NPC schedule")

	TimeManager.weather_today = prev_weather
	TimeManager.day = prev_day
	npc.free()

func test_mining_buff_increases_yield_and_guards_full_bag() -> void:
	var handler: GDScript = load("res://scenes/main/InteractionHandler.gd") as GDScript
	TimeManager.is_paused = false
	InventoryManager.remove_meta("active_buff")
	InventoryManager.set_meta("pickaxe_lv2", false)
	InventoryManager.set_meta("pickaxe_lv3", false)
	InventoryManager.slots.resize(24)
	for i in range(24):
		InventoryManager.slots[i] = {}
	InventoryManager.slots[0] = { "item_id": "tool_hoe", "qty": 1, "quality": 0 }
	InventoryManager.slots[1] = { "item_id": "food_cheese", "qty": 1, "quality": 0 }
	InventoryManager.set_active_slot(0)
	InventoryManager.stamina = 100

	var dummy_main: DummyMain = DummyMain.new()
	var p: Node2D = Node2D.new()
	p.position = Vector2.ZERO
	dummy_main.player = p
	dummy_main.add_child(p)

	var mine_spot: Node2D = Node2D.new()
	mine_spot.position = Vector2(8, 0)
	dummy_main.mine_spot = mine_spot
	dummy_main.add_child(mine_spot)

	var mine_gen: Node = load("res://scenes/mine/MineGenerator.gd").new()
	dummy_main.mine_generator = mine_gen
	dummy_main.add_child(mine_gen)
	dummy_main.current_mine_floor = 1
	dummy_main._cached_mine_floor = 1
	dummy_main._cached_floor_layout = {
		"1,1": { "type": "copper", "hp": 2 },
		"2,2": { "type": "copper", "hp": 2 }
	}

	# Base mine without pickaxe/buff -> 1 copper
	handler.handle_action_pressed(dummy_main)
	assert_eq(InventoryManager.count_item("ore_copper"), 1, "Base mining without buff yields 1 ore")

	# Eat food_cheese -> activates +Mining buff -> next mine yields 1 + 1 = 2 copper (total 3)
	assert_true(InventoryManager.eat_item_at(1))
	var active_buff: Dictionary = InventoryManager.get_meta("active_buff", {})
	assert_eq(str(active_buff.get("type", "")), "mining")
	dummy_main.current_mine_floor = 1
	dummy_main._cached_mine_floor = 1
	dummy_main._cached_floor_layout = {
		"2,2": { "type": "copper", "hp": 2 },
		"3,3": { "type": "copper", "hp": 2 }
	}
	handler.handle_action_pressed(dummy_main)
	assert_eq(InventoryManager.count_item("ore_copper"), 3, "Mining with +Mining buff must add +1 ore yield")

	# Full-bag stack overflow check: 998/999 copper has space for 1, NOT qty=2 (1 base + 1 mining buff)
	for i in range(24):
		InventoryManager.slots[i] = { "item_id": "crop_parsnip", "qty": 99, "quality": 0 }
	InventoryManager.slots[0] = { "item_id": "ore_copper", "qty": 998, "quality": 0 }
	InventoryManager.set_active_slot(0)
	InventoryManager.stamina = 100
	dummy_main.current_mine_floor = 1
	dummy_main._cached_mine_floor = 1
	dummy_main._cached_floor_layout = { "4,4": { "type": "copper", "hp": 2 } }
	handler.handle_action_pressed(dummy_main)
	assert_eq(InventoryManager.stamina, 100, "+Mining qty must be checked before consuming stamina on full bag")
	assert_eq(dummy_main._cached_floor_layout.size(), 1, "+Mining full bag guard must preserve mine rock")

	InventoryManager.remove_meta("active_buff")
	dummy_main.free()

func test_hud_topbar_fit_buff_badge_and_desktop_keyboard_controls() -> void:
	var prev_day: int = TimeManager.day
	var prev_season_idx: int = TimeManager.season_index
	TimeManager.day = 2
	TimeManager.season_index = 0
	TimeManager.is_paused = false
	InventoryManager.remove_meta("active_buff")

	var root: Node2D = Node2D.new()
	add_child(root)

	var hud_scene: PackedScene = load("res://scenes/ui/HUD.tscn") as PackedScene
	var hud: CanvasLayer = hud_scene.instantiate() as CanvasLayer
	hud.name = "HUD"
	root.add_child(hud)
	await get_tree().process_frame

	# TopBar width, TopBarHBox parent ownership, non-overlapping rects, and fit < 616px (normal & festival day)
	var top_bar: Control = hud.get_node("TopBar") as Control
	var top_hbox: HBoxContainer = hud.get_node("TopBar/TopBarHBox") as HBoxContainer
	assert_not_null(top_hbox, "TopBar/TopBarHBox must exist")
	var dyn_btns: Array[Button] = [
		hud.get("_mute_btn") as Button,
		hud.get("_bag_btn") as Button,
		hud.get("_craft_btn") as Button,
		hud.get("_catalog_btn") as Button,
		hud.get("_tree_btn") as Button,
		hud.get("_save_btn") as Button,
		hud.get("_cal_btn") as Button
	]
	var prev_right: float = -1.0
	for b in dyn_btns:
		assert_not_null(b, "TopBar dynamic button must exist")
		assert_eq(b.get_parent(), top_hbox, "TopBar dynamic button must be parented to TopBarHBox, not TopBar")
		var r: Rect2 = b.get_rect()
		assert_gt(r.size.x, 0.0, "TopBar button must have non-zero width")
		if prev_right >= 0.0:
			assert_gte(r.position.x, prev_right - 0.5, "TopBar buttons must not overlap horizontally")
		prev_right = r.position.x + r.size.x
	assert_lt(top_bar.get_combined_minimum_size().x, 616.0, "TopBar combined minimum width must be < 616px")
	assert_lt(top_bar.size.x, 616.0, "TopBar width must be < 616px inside 640px viewport")
	TimeManager.season_index = 3
	TimeManager.day = 25
	hud.call("_on_minute_changed", 1, "winter", 25, 360)
	assert_lt(top_bar.get_combined_minimum_size().x, 616.0, "TopBar combined minimum width on Winter Star festival must stay < 616px")
	TimeManager.season_index = 0
	TimeManager.day = 2
	hud.call("_on_minute_changed", 1, "spring", 2, 360)
	var rain_btn: Button = hud.get("_rain_btn") as Button
	var chant_bar: Control = hud.get("_chant_bar") as Control
	assert_not_null(chant_bar)
	assert_eq(rain_btn.get_parent(), chant_bar, "Spell buttons must live in ChantBar below Mana bar, not TopBar")

	# Buff badge auto-updates on eat, save/load, and day_started
	var slot3_had_save: bool = FileAccess.file_exists(SaveManager.get_save_path(3))
	var buff_lbl: Label = hud.get("_buff_label") as Label
	assert_not_null(buff_lbl)
	assert_false(buff_lbl.visible, "Buff badge hidden when no active_buff")
	InventoryManager.slots.resize(24)
	for i in range(24):
		InventoryManager.slots[i] = {}
	InventoryManager.slots[0] = { "item_id": "food_cheese", "qty": 1, "quality": 0 }
	assert_true(InventoryManager.eat_item_at(0))
	assert_true(buff_lbl.visible, "Buff badge visible after eating buff food")
	assert_true(buff_lbl.text.find("+Mining") != -1)
	assert_true(SaveManager.save_game({}, [], {}, 3))
	EventBus.day_started.emit(1, "spring", 3, "sunny")
	assert_false(buff_lbl.visible, "Buff badge hides when buff expires on day_started")
	assert_false(SaveManager.load_game(3).is_empty())
	assert_true(buff_lbl.visible, "Buff badge restores automatically on SaveManager.load_game")
	assert_true(buff_lbl.text.find("+Mining") != -1)
	EventBus.day_started.emit(1, "spring", 3, "sunny")
	assert_false(buff_lbl.visible)
	if not slot3_had_save:
		DirAccess.remove_absolute(SaveManager.get_save_path(3))
		DirAccess.remove_absolute(SaveManager.get_bak_path(3))

	# HotbarUI keyboard number keys & mouse wheel shortcuts
	var hotbar_scene: PackedScene = load("res://scenes/ui/HotbarUI.tscn") as PackedScene
	var hotbar: CanvasLayer = hotbar_scene.instantiate() as CanvasLayer
	root.add_child(hotbar)
	InventoryManager.set_active_slot(0)

	var ev5: InputEventKey = InputEventKey.new()
	ev5.keycode = KEY_5
	ev5.pressed = true
	hotbar._unhandled_input(ev5)
	assert_eq(InventoryManager.active_slot, 4, "KEY_5 must select slot 4")

	var ev0: InputEventKey = InputEventKey.new()
	ev0.keycode = KEY_0
	ev0.pressed = true
	hotbar._unhandled_input(ev0)
	assert_eq(InventoryManager.active_slot, 9, "KEY_0 must select slot 9")

	var ev_eq: InputEventKey = InputEventKey.new()
	ev_eq.keycode = KEY_EQUAL
	ev_eq.pressed = true
	hotbar._unhandled_input(ev_eq)
	assert_eq(InventoryManager.active_slot, 11, "KEY_EQUAL must select slot 11")

	var wheel_down: InputEventMouseButton = InputEventMouseButton.new()
	wheel_down.button_index = MOUSE_BUTTON_WHEEL_DOWN
	wheel_down.pressed = true
	hotbar._unhandled_input(wheel_down)
	assert_eq(InventoryManager.active_slot, 0, "Wheel down from slot 11 wraps to slot 0")

	var wheel_up: InputEventMouseButton = InputEventMouseButton.new()
	wheel_up.button_index = MOUSE_BUTTON_WHEEL_UP
	wheel_up.pressed = true
	hotbar._unhandled_input(wheel_up)
	assert_eq(InventoryManager.active_slot, 11, "Wheel up from slot 0 wraps to slot 11")

	TimeManager.is_paused = true
	var ev1: InputEventKey = InputEventKey.new()
	ev1.keycode = KEY_1
	ev1.pressed = true
	hotbar._unhandled_input(ev1)
	assert_eq(InventoryManager.active_slot, 11, "Hotbar shortcuts must be ignored while game is paused")
	TimeManager.is_paused = false

	# DialogUI keyboard accept (ignores echo) & cancel
	var dlg_scene: PackedScene = load("res://scenes/ui/DialogUI.tscn") as PackedScene
	var dlg: CanvasLayer = dlg_scene.instantiate() as CanvasLayer
	dlg.name = "DialogUI"
	root.add_child(dlg)
	dlg.call("_on_dialog_requested", "npc_aria", ["Baris 1", "Baris 2"])
	assert_true((dlg.get_node("Panel") as Control).visible)
	var echo_space: InputEventKey = InputEventKey.new()
	echo_space.keycode = KEY_SPACE
	echo_space.pressed = true
	echo_space.echo = true
	dlg._input(echo_space)
	assert_eq(int(dlg.get("_index")), 0, "DialogUI must ignore key echo on ui_accept")
	var press_space: InputEventKey = InputEventKey.new()
	press_space.keycode = KEY_SPACE
	press_space.pressed = true
	dlg._input(press_space)
	assert_eq(int(dlg.get("_index")), 1, "ui_accept must advance dialog line")
	var press_esc: InputEventKey = InputEventKey.new()
	press_esc.keycode = KEY_ESCAPE
	press_esc.pressed = true
	dlg._input(press_esc)
	assert_false((dlg.get_node("Panel") as Control).visible, "ui_cancel must close dialog")

	# FishingMinigame keyboard hold/release (ignores echo)
	var fish: Node = load("res://scenes/minigames/FishingMinigame.gd").new()
	fish.name = "FishingMinigame"
	root.add_child(fish)
	fish.call("start_minigame", "fish_carp")
	fish._input(echo_space)
	assert_false(bool(fish.get("_is_holding")), "FishingMinigame must ignore echo press")
	fish._input(press_space)
	assert_true(bool(fish.get("_is_holding")), "FishingMinigame ui_accept press holds bar")
	var rel_space: InputEventKey = InputEventKey.new()
	rel_space.keycode = KEY_SPACE
	rel_space.pressed = false
	fish._input(rel_space)
	assert_false(bool(fish.get("_is_holding")), "FishingMinigame ui_accept release drops bar")
	fish.call("_finish", false)

	TimeManager.day = prev_day
	TimeManager.season_index = prev_season_idx
	TimeManager.is_paused = false
	await get_tree().process_frame
	root.free()

func test_shipping_bin_panel_full_stack_and_quality_preview() -> void:
	var panel_script: GDScript = load("res://scenes/ui/panels/ShippingBinPanel.gd")
	assert_eq(int(panel_script.unit_price("crop_parsnip", 0)), 35)
	assert_eq(int(panel_script.unit_price("crop_parsnip", 1)), 43)
	assert_eq(int(panel_script.unit_price("crop_parsnip", 2)), 52)

	InventoryManager.slots.resize(36)
	for i in range(36):
		InventoryManager.slots[i] = {}
	InventoryManager.slots[0] = { "item_id": "crop_parsnip", "qty": 4, "quality": 1 }
	InventoryManager.slots[1] = { "item_id": "crop_parsnip", "qty": 2, "quality": 2 }
	var bin: Node = load("res://scenes/objects/ShippingBin.gd").new()
	add_child(bin)
	var panel: PanelContainer = panel_script.new()
	add_child(panel)
	panel.open(bin)
	panel._ship_from_slot(0, "crop_parsnip", 1, 43, true)
	panel._ship_from_slot(1, "crop_parsnip", 2, 52, true)
	assert_eq(bin.queued_items.size(), 2)
	assert_eq(int(panel._estimate_queued_value()), 43 * 4 + 52 * 2)
	assert_eq(InventoryManager.count_item("crop_parsnip"), 0)
	panel.free()
	bin.free()

func test_shipping_bin_take_back_returns_item() -> void:
	InventoryManager.set_meta("quest_done", false)
	InventoryManager.set_meta("quest_progress", 0)
	InventoryManager.slots.resize(24)
	for i in range(24):
		InventoryManager.slots[i] = {}
	InventoryManager.slots[0] = { "item_id": "crop_parsnip", "qty": 3, "quality": 0 }
	var bin: Node = load("res://scenes/objects/ShippingBin.gd").new()
	add_child(bin)
	var panel: PanelContainer = load("res://scenes/ui/panels/ShippingBinPanel.gd").new()
	add_child(panel)
	panel.open(bin)
	panel._ship_from_slot(0, "crop_parsnip", 0, 35, false)
	assert_eq(bin.queued_items.size(), 1)
	assert_eq(InventoryManager.count_item("crop_parsnip"), 2)
	panel._take_back(0)
	assert_eq(bin.queued_items.size(), 0)
	assert_eq(InventoryManager.count_item("crop_parsnip"), 3, "Ambil Kembali must restore item to bag")
	panel.free()
	bin.free()
	InventoryManager.set_meta("quest_done", false)
	InventoryManager.set_meta("quest_progress", 0)

func test_shipping_bin_take_back_guard_when_quest_done() -> void:
	InventoryManager.set_meta("quest_done", true)
	InventoryManager.set_meta("quest_progress", 2)
	InventoryManager.slots.resize(24)
	for i in range(24):
		InventoryManager.slots[i] = {}
	InventoryManager.slots[0] = { "item_id": "crop_parsnip", "qty": 5, "quality": 0 }
	InventoryManager.slots[1] = { "item_id": "craft_sprinkler", "qty": 1, "quality": 0 }
	var bin: Node = load("res://scenes/objects/ShippingBin.gd").new()
	add_child(bin)
	var panel: PanelContainer = load("res://scenes/ui/panels/ShippingBinPanel.gd").new()
	add_child(panel)
	panel.open(bin)
	panel._ship_from_slot(0, "crop_parsnip", 0, 35, false)
	assert_eq(bin.queued_items.size(), 1)
	assert_eq(InventoryManager.count_item("crop_parsnip"), 4)
	panel._take_back(0)
	assert_eq(bin.queued_items.size(), 1, "Undo must be blocked when <=2 quest quota items in bin")
	assert_eq(InventoryManager.count_item("crop_parsnip"), 4, "Item must not be returned when <=2 quest quota")

	# Ship remaining 4 parsnips + 1 accidental sprinkler (total queued = 6) -> sprinkler undo allowed, parsnip partial undo keeps 2
	panel._ship_from_slot(0, "crop_parsnip", 0, 35, true)
	panel._ship_from_slot(1, "craft_sprinkler", 0, 60, false)
	assert_eq(InventoryManager.count_item("craft_sprinkler"), 0)
	panel._take_back(2)
	assert_eq(InventoryManager.count_item("craft_sprinkler"), 1, "Excess item beyond 2-item quest quota can be taken back")
	panel._take_back(1)
	assert_eq(InventoryManager.count_item("crop_parsnip"), 3, "Partial undo returns excess while keeping 2-item quest quota locked")
	var remaining_total: int = 0
	for e in bin.queued_items:
		remaining_total += int(e.get("qty", 0))
	assert_eq(remaining_total, 2, "Exactly 2 items must remain locked in bin for cashed daily quest")
	panel.free()
	bin.free()
	InventoryManager.set_meta("quest_done", false)
	InventoryManager.set_meta("quest_progress", 0)

func test_bag_panel_move_to_hotbar_swaps_slot_12_plus() -> void:
	InventoryManager.slots.resize(36)
	for i in range(36):
		InventoryManager.slots[i] = {}
	InventoryManager.slots[0] = { "item_id": "tool_hoe", "qty": 1, "quality": 0 }
	InventoryManager.slots[13] = { "item_id": "crop_parsnip", "qty": 5, "quality": 0 }
	InventoryManager.active_slot = 0
	var bag: PanelContainer = load("res://scenes/ui/panels/BagPanel.gd").new()
	add_child(bag)
	bag._move_to_hotbar(13)
	assert_eq(str(InventoryManager.slots[0].get("item_id", "")), "crop_parsnip")
	assert_eq(str(InventoryManager.slots[13].get("item_id", "")), "tool_hoe")
	# Verify tool_hoe in slot 13 still renders a 'Ke Hotbar' button in BagPanel UI and swaps back cleanly
	var found_tool_hb_btn: Button = null
	for row in bag._list.get_children():
		if row is HBoxContainer:
			for ch in row.get_children():
				if ch is Button and (ch as Button).text == "Ke Hotbar":
					found_tool_hb_btn = ch as Button
	assert_not_null(found_tool_hb_btn, "Tool swapped into slot 12+ must still render a 'Ke Hotbar' button")
	found_tool_hb_btn.pressed.emit()
	assert_eq(str(InventoryManager.slots[0].get("item_id", "")), "tool_hoe", "Clicking Ke Hotbar on tool in slot 13 restores it to Hotbar")
	assert_eq(str(InventoryManager.slots[13].get("item_id", "")), "crop_parsnip")
	bag.free()

func test_harvest_all_ready_mass_caps_vfx_and_keeps_totals() -> void:
	InventoryManager.slots.resize(36)
	for i in range(36):
		InventoryManager.slots[i] = {}
	var root := Node2D.new()
	add_child(root)
	var ft = load("res://scenes/farm/FarmTileManager.gd").new()
	ft.name = "FarmTileManager"
	root.add_child(ft)
	ft.tiles.clear()
	for i in range(40):
		ft.tiles["%d,%d" % [i, 0]] = { "tilled": true, "watered": true, "crop_id": "crop_parsnip", "days_grown": 4, "withered": false, "ready": true }
	var res: Dictionary = ft.harvest_all_ready()
	assert_eq(int(res.get("plots", 0)), 40)
	assert_eq(int(res.get("items", 0)), 40)
	assert_eq(ft.count_ready_crops(), 0)
	var burst_count: int = 0
	var text_count: int = 0
	for c in ft.get_children():
		if c is CPUParticles2D:
			burst_count += 1
		elif c is Label:
			text_count += 1
	assert_eq(burst_count, 6, "mass harvest must cap particle bursts at 6")
	assert_eq(text_count, 6, "mass harvest must cap floating text at 6")
	root.free()

func test_minimap_caches_player_pause_and_landmarks() -> void:
	var root := Node2D.new()
	add_child(root)
	var scene := Node2D.new()
	scene.name = "Main"
	root.add_child(scene)
	var player := Node2D.new()
	player.name = "Player"
	player.global_position = Vector2(64, -48)
	scene.add_child(player)
	for n in ["Bed", "ShopCounter", "PondSpot", "CoopSpot", "MineSpot"]:
		var marker := Node2D.new()
		marker.name = n
		marker.position = Vector2(64, -48)
		scene.add_child(marker)
	var mini = load("res://scenes/ui/panels/MinimapPanel.gd").new()
	scene.add_child(mini)
	var bg: Node = mini.get_child(0)
	var landmarks: Array[Node] = []
	for c in bg.get_children():
		if c.has_meta("landmark"):
			landmarks.append(c)
	assert_eq(landmarks.size(), 5, "minimap must mark Bed, Shop, Pond, Coop and Mine")
	TimeManager.is_paused = false
	mini._process(0.016)
	assert_eq(mini._player, player, "player reference must be cached")
	var p0: Vector2 = mini._player_dot.position
	assert_true(p0.x > 0.0 and p0.y > 0.0)
	player.global_position = Vector2(200, 120)
	TimeManager.is_paused = true
	mini._process(0.016)
	assert_eq(mini._player_dot.position, p0, "paused minimap must not move")
	TimeManager.is_paused = false
	mini._process(0.016)
	assert_ne(mini._player_dot.position, p0, "unpaused minimap must follow player")
	root.free()

func test_farm_tile_renderer_coord_seed_cache_and_cull_draw() -> void:
	var renderer_script: GDScript = load("res://scenes/farm/FarmTileRenderer.gd") as GDScript
	renderer_script._coord_cache.clear()
	renderer_script._seed_crop_cache.clear()
	renderer_script._seed_cache_size = -1

	InventoryManager.slots.resize(24)
	for i in range(24):
		InventoryManager.slots[i] = {}
	InventoryManager.slots[0] = { "item_id": "seed_parsnip", "qty": 5, "quality": 0 }
	InventoryManager.set_active_slot(0)

	var root := Node2D.new()
	add_child(root)
	var canvas := MockDrawCanvas.new()
	canvas.anchor = root
	var tiles: Dictionary = {
		"1,1": { "tilled": true, "watered": false, "crop_id": "", "days_grown": 0, "withered": false, "ready": false },
		"200,200": { "tilled": true, "watered": true, "crop_id": "crop_parsnip", "days_grown": 2, "withered": false, "ready": false }
	}
	renderer_script.draw_tiles(canvas, tiles, Vector2i(1, 1), 16)

	assert_eq(renderer_script._coord_cache.get("1,1"), Vector2i(1, 1), "Renderer must cache parsed grid coordinates")
	assert_eq(renderer_script._coord_cache.get("200,200"), Vector2i(200, 200), "Off-screen tile coords must also be cached")
	assert_eq(str(renderer_script._seed_crop_cache.get("seed_parsnip", "")), "crop_parsnip", "Renderer must cache seed -> crop_id lookup")
	var drew_near: bool = false
	var drew_far: bool = false
	for r in canvas.drawn_rects:
		if r.position.distance_to(Vector2(16, 16)) < 4.0:
			drew_near = true
		if r.position.distance_to(Vector2(3200, 3200)) < 32.0:
			drew_far = true
	assert_true(drew_near, "On-screen tile (1,1) must be drawn")
	assert_false(drew_far, "Off-screen tile (200,200) must be culled by viewport rect")
	root.free()

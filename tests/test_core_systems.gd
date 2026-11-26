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
	var crafter := load("res://scenes/ui/CraftingSystem.gd").new()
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
	var ft := load("res://scenes/farm/FarmTileManager.gd").new()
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
	var ft := load("res://scenes/farm/FarmTileManager.gd").new()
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
